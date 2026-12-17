extends Node

# Persistent 24/7 Loadout & Tactical Room-by-Room District Scavenging System for DEAD EXPRESS V0.6.1
# (preserving 100% backward compatibility with V0.5.0–V0.6.0 timed expedition calls & regression tests).
# Handles:
# - TWOM-style backpack loadout packing from Train Storage bounded by survivor carry weight (kg)
# - Continuous 24/7 hourly/minute time progression (00:00–23:59) with Day (06:00–18:00) vs Night (18:00–06:00) modifiers
# - Interactive 3–5 Room District exploration (Search Quietly, Loot Fast / Pry Lock, Check Contacts, Retreat)
# - Room-to-Backpack item management (take vs leave behind by remaining kg)
# - Dynamic Zombie & Bandit Ambushes (Fight with equipped weapon/tool vs Flee)
# - Direct Train Storage deposit & District loot_remaining_pct depletion upon return.

signal expedition_started(exp_data: Dictionary)
signal expedition_progressed(exp_data: Dictionary)
signal expedition_radio_trigger(exp_data: Dictionary)
signal expedition_completed(report: Dictionary)
signal tactical_session_updated(exp_data: Dictionary)
signal tactical_time_advanced(hours_delta: float, action_id: String)
signal tactical_contact_discovered(contact_type: String, details: Dictionary)

const BalanceScript := preload("res://data/journey_balance.gd")
const ItemDB := preload("res://data/item_database.gd")
const CityData := preload("res://data/city_districts_data.gd")

const LOADOUT_GEAR_ORDER: Array[String] = [
	"hunting_rifle",
	"ammo_rifle",
	"pistol_9mm",
	"ammo_9mm",
	"fire_axe",
	"machete",
	"combat_knife",
	"kitchen_knife",
	"crowbar",
	"flashlight",
	"railway_wrench",
	"mechanical_tools",
	"lockpick",
	"field_medkit",
	"empty_jerrycan",
	"clean_water_bottle",
	"backpack",
]

var rng: RandomNumberGenerator
var rng_seed: int = 808080

var active_expedition: Dictionary = {}
var completed_reports: Array[Dictionary] = []


func _ready() -> void:
	rng = RandomNumberGenerator.new()
	reset_for_new_game(808080)


func reset_for_new_game(seed_val: int = 808080) -> void:
	if rng == null:
		rng = RandomNumberGenerator.new()
	rng_seed = seed_val
	rng.seed = rng_seed
	active_expedition.clear()
	completed_reports.clear()


func is_expedition_active() -> bool:
	return not active_expedition.is_empty() and bool(active_expedition.get("active", false))


func is_tactical_expedition_active() -> bool:
	return is_expedition_active() and str(active_expedition.get("mode", "timed")) == "tactical"


func is_survivor_away() -> bool:
	return is_expedition_active()


func is_specific_survivor_away(profile_id: String) -> bool:
	if not is_expedition_active():
		return false
	var ids: Array = active_expedition.get("survivor_ids", [str(active_expedition.get("survivor_id", ""))])
	return ids.has(profile_id)


func get_away_survivor_ids() -> Array[String]:
	var out: Array[String] = []
	if not is_expedition_active():
		return out
	var ids: Array = active_expedition.get("survivor_ids", [str(active_expedition.get("survivor_id", ""))])
	for raw in ids:
		var s := str(raw)
		if s != "" and not out.has(s):
			out.append(s)
	return out


func get_active_expedition() -> Dictionary:
	return active_expedition.duplicate(true)


func get_reserved_equipment() -> Dictionary:
	if not is_expedition_active():
		return {}
	if is_tactical_expedition_active():
		return (active_expedition.get("packed_gear", {}) as Dictionary).duplicate()
	return (active_expedition.get("reserved_equipment", {}) as Dictionary).duplicate()


func get_progress_01() -> float:
	if not is_expedition_active():
		return 0.0
	if is_tactical_expedition_active():
		var rooms: Array = active_expedition.get("rooms", [])
		if rooms.is_empty():
			return 0.0
		return clampf(float(int(active_expedition.get("current_room_idx", 0)) + 1) / float(rooms.size()), 0.0, 1.0)
	var dur := maxf(0.1, float(active_expedition.get("duration_hours", 1.0)))
	return clampf(float(active_expedition.get("elapsed_hours", 0.0)) / dur, 0.0, 1.0)


func get_remaining_hours() -> float:
	if not is_expedition_active():
		return 0.0
	if is_tactical_expedition_active():
		var rooms: Array = active_expedition.get("rooms", [])
		var rem_rooms := maxi(1, rooms.size() - int(active_expedition.get("current_room_idx", 0)))
		return float(rem_rooms) * 0.5
	return maxf(0.0, float(active_expedition.get("duration_hours", 1.0)) - float(active_expedition.get("elapsed_hours", 0.0)))


# =============================================================================
# V0.6.1: 24/7 TIME-OF-DAY MODIFIERS & TWOM BACKPACK LOADOUT WEIGHT MATH
# =============================================================================

static func is_daytime_hour(hour: float) -> bool:
	var h := fposmod(hour, 24.0)
	return h >= 6.0 and h < 18.0


static func get_time_of_day_modifiers(hour: float, dark_interior: bool = false, has_flashlight: bool = false) -> Dictionary:
	var daytime := is_daytime_hour(hour)
	var dark_active := (not daytime) or dark_interior
	var dark_unlit := dark_active and (not has_flashlight)
	if daytime:
		return {
			"period": "day",
			"is_night": false,
			"dark_active": dark_active,
			"dark_unlit": dark_unlit,
			"visibility_penalty": 0.22 if dark_unlit else 0.0,
			"ambush_dark_bonus": 0.14 if dark_unlit else 0.0,
			"extra_minutes_unlit": 10.0 if dark_unlit else 0.0,
			"zombie_aggression_mult": 0.80,
			"noise_sensitivity_mult": 0.85,
			"bandit_encounter_chance": 0.22,
			"stealth_rare_loot_mult": 1.00,
			"warmth_drop_c_per_hour": 0.12,
			"tr_summary_key": "CITY_TOD_DAY_MOD",
		}
	return {
		"period": "night",
		"is_night": true,
		"dark_active": true,
		"dark_unlit": dark_unlit,
		"visibility_penalty": 0.35 if dark_unlit else 0.0,
		"ambush_dark_bonus": 0.28 if dark_unlit else 0.02,
		"extra_minutes_unlit": 15.0 if dark_unlit else 0.0,
		"zombie_aggression_mult": 1.35,
		"noise_sensitivity_mult": 1.45,
		"bandit_encounter_chance": 0.07,
		"stealth_rare_loot_mult": 1.38,
		"warmth_drop_c_per_hour": 0.68,
		"tr_summary_key": "CITY_TOD_NIGHT_MOD",
	}


static func calculate_loadout_capacity(lead_survivor: Node, partner_survivor: Node, gear_counts: Dictionary) -> Dictionary:
	var base_kg := 20.0
	if lead_survivor != null and lead_survivor.get("profile") != null:
		base_kg = float(lead_survivor.profile.carrying_capacity_kg)
	if partner_survivor != null and partner_survivor != lead_survivor and partner_survivor.get("profile") != null:
		base_kg += float(partner_survivor.profile.carrying_capacity_kg)
	var pack_bonus_kg := 6.0 if int(gear_counts.get("backpack", 0)) > 0 else 0.0
	var max_kg := base_kg + pack_bonus_kg

	var gear_kg := 0.0
	for gid in gear_counts.keys():
		var q := maxi(0, int(gear_counts[gid]))
		if q <= 0:
			continue
		var def: Dictionary = ItemDB.get_item(str(gid))
		gear_kg += float(def.get("weight", 0.5)) * float(q)

	var free_kg := max_kg - gear_kg
	return {
		"base_capacity_kg": base_kg,
		"backpack_bonus_kg": pack_bonus_kg,
		"max_capacity_kg": max_kg,
		"gear_weight_kg": gear_kg,
		"free_loot_capacity_kg": maxf(0.0, free_kg),
		"within_limit": gear_kg <= max_kg + 0.005,
	}


func can_start_district_expedition(
	city_id: String,
	district_id: String,
	gear_counts: Dictionary,
	city_mgr: Node,
	loco: Node,
	inv: Node,
	lead_survivor: Node,
	partner_survivor: Node = null
) -> Dictionary:
	if is_expedition_active():
		return {"ok": false, "reason": tr("EXP_ERR_ALREADY_AWAY")}
	if lead_survivor == null or lead_survivor.profile == null:
		return {"ok": false, "reason": tr("EXP_ERR_NO_SURVIVOR")}
	if loco != null and not bool(loco.is_stationary()):
		return {"ok": false, "reason": tr("EXP_ERR_TRAIN_MOVING")}
	if float(lead_survivor.health) < 18.0:
		return {"ok": false, "reason": tr("EXP_ERR_TOO_INJURED")}
	if partner_survivor != null and partner_survivor != lead_survivor and float(partner_survivor.health) < 18.0:
		return {"ok": false, "reason": tr("EXP_ERR_TOO_INJURED")}
	if city_mgr == null:
		return {"ok": false, "reason": "No CityManager"}
	var dist: Dictionary = city_mgr.get_district(city_id, district_id)
	if dist.is_empty() or str(dist.get("id", "")) != district_id:
		return {"ok": false, "reason": "Invalid district"}
	if bool(dist.get("is_cleared", false)) or float(dist.get("loot_remaining_pct", 0.0)) <= 0.05:
		return {"ok": false, "reason": tr("EXP_ERR_AREA_EMPTY")}

	for raw_id in gear_counts.keys():
		var eid := str(raw_id)
		var q := int(gear_counts[raw_id])
		if q <= 0:
			continue
		if not ItemDB.ITEMS.has(eid) or not bool(ItemDB.ITEMS[eid].get("equipable_expedition", false)):
			return {"ok": false, "reason": tr("EXP_ERR_INVALID_GEAR")}
		if inv == null or int(inv.get_total_qty(eid)) < q:
			return {"ok": false, "reason": tr("EXP_ERR_MISSING_GEAR")}

	var cap := calculate_loadout_capacity(lead_survivor, partner_survivor, gear_counts)
	if not bool(cap["within_limit"]):
		return {"ok": false, "reason": tr("SCAV_ERR_LOADOUT_OVERWEIGHT")}

	return {"ok": true, "reason": "", "capacity": cap}


func start_district_expedition(
	city_id: String,
	district_id: String,
	gear_counts: Dictionary,
	city_mgr: Node,
	loco: Node,
	inv: Node,
	lead_survivor: Node,
	day_night: Node,
	partner_survivor: Node = null
) -> Dictionary:
	var check := can_start_district_expedition(city_id, district_id, gear_counts, city_mgr, loco, inv, lead_survivor, partner_survivor)
	if not bool(check["ok"]):
		return check

	var reserved: Dictionary = {}
	for raw_id in gear_counts.keys():
		var eid := str(raw_id)
		var q := maxi(0, int(gear_counts[raw_id]))
		if q <= 0:
			continue
		if inv.consume_any(eid, q):
			reserved[eid] = q

	if lead_survivor.has_method("cancel_current_action"):
		lead_survivor.cancel_current_action(false)

	var team_ids: Array[String] = [str(lead_survivor.profile.id)]
	var team_names: Array[String] = [str(lead_survivor.profile.short_name)]
	var partner_cap := 0.0
	if partner_survivor != null and partner_survivor != lead_survivor and partner_survivor.profile != null:
		if partner_survivor.has_method("cancel_current_action"):
			partner_survivor.cancel_current_action(false)
		team_ids.append(str(partner_survivor.profile.id))
		team_names.append(str(partner_survivor.profile.short_name))
		partner_cap = float(partner_survivor.profile.carrying_capacity_kg)

	var cap := calculate_loadout_capacity(lead_survivor, partner_survivor, reserved)
	var dist: Dictionary = city_mgr.get_district(city_id, district_id)
	var rem_locks := int(dist.get("locked_containers", 0))
	var rooms: Array[Dictionary] = CityData.build_rooms_for_district(dist, rem_locks)
	var start_day := int(day_night.current_day) if day_night != null else 1
	var start_hour := float(day_night.current_hour) if day_night != null else 6.5

	var is_vi := TranslationServer.get_locale().begins_with("vi")
	var open_log := (
		"Đã tiến vào %s (%d khu vực • Rác/vật tư còn %.0f%%)." % [str(dist.get("name_vi", district_id)), rooms.size(), float(dist.get("loot_remaining_pct", 100.0))]
		if is_vi else
		"Entered %s (%d zones • %.0f%% salvage remaining)." % [str(dist.get("name_en", district_id)), rooms.size(), float(dist.get("loot_remaining_pct", 100.0))]
	)

	active_expedition = {
		"id": "dexp_%d_%s_%d" % [start_day, district_id, completed_reports.size() + 1],
		"mode": "tactical",
		"active": true,
		"outcome_applied": false,
		"survivor_id": str(lead_survivor.profile.id),
		"survivor_ids": team_ids,
		"survivor_names": team_names,
		"partner_carry_kg": partner_cap,
		"city_id": city_id,
		"location_id": city_id,
		"district_id": district_id,
		"area_id": district_id,
		"duration_id": "standard",
		"duration_hours": float(rooms.size()) * 0.5,
		"elapsed_hours": 0.0,
		"start_day": start_day,
		"start_hour": start_hour,
		"max_capacity_kg": float(cap["max_capacity_kg"]),
		"packed_gear": reserved,
		"reserved_equipment": reserved.duplicate(),
		"consumed_gear": {},
		"carried_loot": {},
		"rooms": rooms,
		"current_room_idx": 0,
		"rooms_searched": 0,
		"locks_opened": 0,
		"noise_level": 12.0,
		"active_ambush": {},
		"found_blocker_key": false,
		"found_trader": false,
		"recruited_survivor_name": "",
		"suffered_injury": false,
		"accum_health_delta": 0.0,
		"accum_energy_delta": 0.0,
		"accum_satiety_delta": 0.0,
		"accum_hydration_delta": 0.0,
		"accum_morale_delta": 0.0,
		"accum_infection_delta": 0.0,
		"accum_temp_delta": 0.0,
		"log_entries": [open_log],
	}

	expedition_started.emit(get_active_expedition())
	tactical_session_updated.emit(get_active_expedition())
	return {"ok": true, "expedition": get_active_expedition()}


func get_current_room() -> Dictionary:
	if not is_tactical_expedition_active():
		return {}
	var rooms: Array = active_expedition.get("rooms", [])
	var idx := clampi(int(active_expedition.get("current_room_idx", 0)), 0, maxi(0, rooms.size() - 1))
	return (rooms[idx] as Dictionary).duplicate(true) if idx < rooms.size() else {}


func get_backpack_weight_breakdown() -> Dictionary:
	if not is_tactical_expedition_active():
		return {"gear_kg": 0.0, "loot_kg": 0.0, "used_kg": 0.0, "max_kg": 20.0, "free_kg": 20.0}
	var packed: Dictionary = active_expedition.get("packed_gear", {})
	var loot: Dictionary = active_expedition.get("carried_loot", {})
	var base_max := float(active_expedition.get("max_capacity_kg", 20.0))
	# If backpack was somehow dropped, recalculate dynamic bonus cleanly
	var gear_kg := 0.0
	for gid in packed.keys():
		var q := maxi(0, int(packed[gid]))
		if q > 0:
			gear_kg += float(ItemDB.get_item(str(gid)).get("weight", 0.5)) * float(q)
	var loot_kg := 0.0
	for lid in loot.keys():
		var q := maxi(0, int(loot[lid]))
		if q > 0:
			loot_kg += float(ItemDB.get_item(str(lid)).get("weight", 0.5)) * float(q)
	var used_kg := gear_kg + loot_kg
	return {
		"gear_kg": gear_kg,
		"loot_kg": loot_kg,
		"used_kg": used_kg,
		"max_kg": base_max,
		"free_kg": maxf(0.0, base_max - used_kg),
	}


func has_flashlight_in_pack() -> bool:
	if not is_tactical_expedition_active():
		return false
	var packed: Dictionary = active_expedition.get("packed_gear", {})
	var loot: Dictionary = active_expedition.get("carried_loot", {})
	return int(packed.get("flashlight", 0)) > 0 or int(loot.get("flashlight", 0)) > 0


func has_pry_tool_in_pack() -> String:
	if not is_tactical_expedition_active():
		return ""
	var packed: Dictionary = active_expedition.get("packed_gear", {})
	var loot: Dictionary = active_expedition.get("carried_loot", {})
	for tid in ["crowbar", "fire_axe", "lockpick", "mechanical_tools"]:
		if int(packed.get(tid, 0)) > 0 or int(loot.get(tid, 0)) > 0:
			return tid
	return ""


func get_best_melee_weapon_in_pack() -> Dictionary:
	if not is_tactical_expedition_active():
		return {"id": "", "damage": 12.0}
	var packed: Dictionary = active_expedition.get("packed_gear", {})
	var loot: Dictionary = active_expedition.get("carried_loot", {})
	for pair in [
		["fire_axe", 44.0],
		["crowbar", 36.0],
		["machete", 34.0],
		["police_baton", 34.0],
		["railway_wrench", 32.0],
		["combat_knife", 26.0],
		["mechanical_tools", 24.0],
		["kitchen_knife", 18.0],
	]:
		var wid := str(pair[0])
		if int(packed.get(wid, 0)) > 0 or int(loot.get(wid, 0)) > 0:
			return {"id": wid, "damage": float(pair[1]), "name": ItemDB.get_localized_name(wid)}
	return {"id": "", "damage": 12.0, "name": tr("SCAV_UNARMED")}


func _append_tactical_log(msg: String) -> void:
	if not is_tactical_expedition_active() or msg == "":
		return
	var logs: Array = active_expedition.get("log_entries", [])
	logs.append(msg)
	if logs.size() > 14:
		logs.pop_front()
	active_expedition["log_entries"] = logs


func _advance_tactical_minutes(minutes: float, action_id: String, day_night: Node) -> float:
	var hrs := maxf(0.05, minutes / 60.0)
	var cur_h := float(day_night.current_hour) if day_night != null else 12.0
	var tod := get_time_of_day_modifiers(cur_h, false, has_flashlight_in_pack())
	active_expedition["elapsed_hours"] = float(active_expedition.get("elapsed_hours", 0.0)) + hrs

	# Per-hour expedition exertion & temperature effects (Nighttime drops body warmth faster!)
	var packed: Dictionary = active_expedition.get("packed_gear", {})
	var has_water := int(packed.get("clean_water_bottle", 0)) > 0
	var thirst_mult := 0.55 if has_water else 1.0
	active_expedition["accum_energy_delta"] = float(active_expedition.get("accum_energy_delta", 0.0)) - (7.5 * hrs)
	active_expedition["accum_satiety_delta"] = float(active_expedition.get("accum_satiety_delta", 0.0)) - (4.2 * hrs)
	active_expedition["accum_hydration_delta"] = float(active_expedition.get("accum_hydration_delta", 0.0)) - (5.6 * hrs * thirst_mult)
	active_expedition["accum_temp_delta"] = float(active_expedition.get("accum_temp_delta", 0.0)) - (float(tod["warmth_drop_c_per_hour"]) * hrs)

	tactical_time_advanced.emit(hrs, action_id)
	return hrs


func execute_room_action(
	action_id: String,
	city_mgr: Node,
	day_night: Node,
	lead_survivor: Node = null,
	party_mgr: Node = null,
	trading_mgr: Node = null,
	network: Node = null,
	threat_mgr: Node = null
) -> Dictionary:
	if not is_tactical_expedition_active():
		return {"ok": false, "reason": "No active tactical expedition"}
	var ambush: Dictionary = active_expedition.get("active_ambush", {})
	if not ambush.is_empty() and bool(ambush.get("active", false)):
		return {"ok": false, "reason": tr("SCAV_ERR_RESOLVE_AMBUSH")}

	var city_id := str(active_expedition.get("city_id", ""))
	var dist_id := str(active_expedition.get("district_id", ""))
	var dist: Dictionary = city_mgr.get_district(city_id, dist_id) if city_mgr != null else {}
	var rooms: Array = active_expedition.get("rooms", [])
	var ridx := clampi(int(active_expedition.get("current_room_idx", 0)), 0, maxi(0, rooms.size() - 1))
	if ridx >= rooms.size():
		return {"ok": false, "reason": "No room"}
	var room: Dictionary = rooms[ridx]

	var cur_hour := float(day_night.current_hour) if day_night != null else 12.0
	var has_flash := has_flashlight_in_pack()
	var room_dark := bool(room.get("dark_interior", false))
	var tod := get_time_of_day_modifiers(cur_hour, room_dark, has_flash)
	var is_vi := TranslationServer.get_locale().begins_with("vi")

	var prof: Resource = lead_survivor.profile if (lead_survivor != null and lead_survivor.get("profile") != null) else null
	var mech_sk := float(prof.skill_mechanics) if prof != null else 55.0
	var med_sk := float(prof.skill_medicine) if prof != null else 55.0
	var surv_sk := float(prof.skill_survival) if prof != null else 75.0
	var salvage_b := float(prof.salvage_efficiency_bonus) if prof != null else 0.0

	match action_id:
		"search_quiet":
			if bool(room.get("searched", false)):
				return {"ok": false, "reason": tr("SCAV_ERR_ROOM_SEARCHED")}
			var mins := 35.0 + float(tod["extra_minutes_unlit"])
			_advance_tactical_minutes(mins, "search_quiet", day_night)
			room["searched"] = true
			active_expedition["rooms_searched"] = int(active_expedition.get("rooms_searched", 0)) + 1

			var noise_add := 7.5 * float(tod["noise_sensitivity_mult"])
			active_expedition["noise_level"] = clampf(float(active_expedition.get("noise_level", 10.0)) + noise_add, 0.0, 100.0)
			if threat_mgr != null:
				threat_mgr.add_threat(1.2 * float(tod["noise_sensitivity_mult"]))

			var yield_mult := lerpf(0.88, 1.26, surv_sk / 100.0) + salvage_b * 0.35
			yield_mult *= (1.0 - float(tod["visibility_penalty"]))
			yield_mult *= float(tod["stealth_rare_loot_mult"])
			if has_flash and bool(tod["dark_active"]):
				yield_mult *= 1.15
			var spawned := _roll_room_loot_into_ground(room, dist, false, yield_mult, mech_sk, med_sk)
			var siphon_msg := _try_siphon_room_fuel(room, is_vi)
			_append_tactical_log(
				("Lục soát êm (%0.f phút): tìm thấy %d món." % [mins, spawned] if is_vi else "Quiet search (%.0fm): uncovered %d items." % [mins, spawned])
				+ ((" " + siphon_msg) if siphon_msg != "" else "")
			)
			_maybe_trigger_room_ambush(dist, tod, 0.06, is_vi)

		"loot_fast_pry":
			var has_lock := bool(room.get("has_locked_container", false)) and (not bool(room.get("locked_opened", false)))
			var pry_tool := has_pry_tool_in_pack()
			if bool(room.get("searched", false)) and not has_lock:
				return {"ok": false, "reason": tr("SCAV_ERR_ROOM_SEARCHED")}
			if bool(room.get("searched", false)) and has_lock and pry_tool == "":
				return {"ok": false, "reason": tr("SCAV_ERR_NEED_PRY")}

			var mins := 22.0 + (4.0 if has_lock else 0.0)
			_advance_tactical_minutes(mins, "loot_fast_pry", day_night)

			var spawned := 0
			if not bool(room.get("searched", false)):
				room["searched"] = true
				active_expedition["rooms_searched"] = int(active_expedition.get("rooms_searched", 0)) + 1
				var fast_mult := (1.28 + salvage_b * 0.35) * (1.0 - float(tod["visibility_penalty"]) * 0.7)
				spawned += _roll_room_loot_into_ground(room, dist, false, fast_mult, mech_sk, med_sk)
				var siphon_msg2 := _try_siphon_room_fuel(room, is_vi)
				if siphon_msg2 != "":
					_append_tactical_log(siphon_msg2)

			var lock_cracked := false
			var raw_noise := 19.0
			if has_lock:
				if pry_tool != "":
					room["locked_opened"] = true
					lock_cracked = true
					active_expedition["locks_opened"] = int(active_expedition.get("locks_opened", 0)) + 1
					var lock_mult := 1.25 * float(tod["stealth_rare_loot_mult"])
					spawned += _roll_room_loot_into_ground(room, dist, true, lock_mult, mech_sk, med_sk)
					if pry_tool == "lockpick":
						raw_noise = 11.0
						if rng.randf() < 0.30:
							_consume_one_packed_gear("lockpick")
							_append_tactical_log("Gãy 1 chiếc móc khóa sau khi mở chốt tủ." if is_vi else "A lockpick snapped after opening the lock.")
					else:
						raw_noise = 25.0
					if bool(room.get("holds_blocker_key", false)):
						active_expedition["found_blocker_key"] = true
						if city_mgr != null:
							city_mgr.clear_city_blocker(city_id, network)
						_append_tactical_log(
							"🗝 Đã thu giữ Chìa mở khóa / Dụng cụ thông tuyến đường sắt rời thành phố!" if is_vi else "🗝 Recovered the Rail Clearance Key — City departure blocker cleared!"
						)
				else:
					_append_tactical_log(
						"🔒 Có tủ khóa thép tại đây — cần Xà beng hoặc Bộ móc khóa để cạy!" if is_vi else "🔒 Locked container present — bring a Crowbar or Lockpick to open it!"
					)

			var noise_add := raw_noise * float(tod["noise_sensitivity_mult"])
			active_expedition["noise_level"] = clampf(float(active_expedition.get("noise_level", 10.0)) + noise_add, 0.0, 100.0)
			if threat_mgr != null:
				threat_mgr.add_threat((3.6 if pry_tool != "lockpick" else 1.8) * float(tod["noise_sensitivity_mult"]))

			if lock_cracked:
				_append_tactical_log(
					"Cạy khóa nhanh (%s • %.0f phút): thu được %d vật tư giá trị cao! (+Tiếng ồn)" % [ItemDB.get_localized_name(pry_tool), mins, spawned]
					if is_vi else
					"Pried lock (%s • %.0fm): uncovered %d high-value items! (+Noise)" % [ItemDB.get_localized_name(pry_tool), mins, spawned]
				)
			else:
				_append_tactical_log(
					"Lục soát nhanh (%.0f phút): tìm thấy %d món (+Tiếng ồn)." % [mins, spawned]
					if is_vi else
					"Fast search (%.0fm): uncovered %d items (+Noise)." % [mins, spawned]
				)
			_maybe_trigger_room_ambush(dist, tod, 0.22, is_vi)

		"check_contacts":
			if bool(room.get("contacts_checked", false)):
				return {"ok": false, "reason": tr("SCAV_ERR_CONTACTS_DONE")}
			_advance_tactical_minutes(30.0, "check_contacts", day_night)
			room["contacts_checked"] = true
			active_expedition["noise_level"] = clampf(float(active_expedition.get("noise_level", 10.0)) + 9.0, 0.0, 100.0)

			var trader_c := float(dist.get("trader_chance", 0.20))
			var recruit_c := float(dist.get("recruit_chance", 0.15))
			var bandit_c := float(tod["bandit_encounter_chance"])
			var roll := rng.randf()

			if party_mgr != null and int(party_mgr.get_living_count()) < 4 and roll < recruit_c:
				var rec_out: Dictionary = party_mgr.recruit_survivor("")
				if bool(rec_out.get("ok", false)):
					var rname := str(rec_out.get("display_name", "Survivor"))
					active_expedition["recruited_survivor_name"] = rname
					active_expedition["accum_morale_delta"] = float(active_expedition.get("accum_morale_delta", 0.0)) + 8.0
					_append_tactical_log(
						"🤝 Giải cứu & chiêu mộ thành công %s! Họ đã rút về đoàn tàu an toàn." % rname
						if is_vi else
						"🤝 Rescued and recruited %s! They headed safely back to the parked train." % rname
					)
					tactical_contact_discovered.emit("recruit", rec_out)
				else:
					_grant_friendly_contact_gift(room, is_vi)
			elif trading_mgr != null and rng.randf() < trader_c:
				var cur_d := int(day_night.current_day) if day_night != null else 1
				trading_mgr.ensure_station_trader(city_id, cur_d, network, true)
				active_expedition["found_trader"] = true
				_grant_friendly_contact_gift(room, is_vi)
				var tname: String = trading_mgr.get_trader_display_name(city_id)
				_append_tactical_log(
					"⚖ Bắt gặp thương nhân %s! Đã mở giao dịch trao đổi vật tư tại thành phố này." % tname
					if is_vi else
					"⚖ Met local trader %s! Barter trading is now active at this City." % tname
				)
				tactical_contact_discovered.emit("trader", {"city_id": city_id, "trader_name": tname})
			elif rng.randf() < bandit_c:
				_trigger_ambush("bandit", is_vi)
			else:
				_append_tactical_log(
					"Không có người sống sót quanh khu vực này, nhưng phát hiện một gói đồ nhỏ bỏ lại." if is_vi else "No survivors answered your call, though you spotted a small cache left behind."
				)
				var gl: Dictionary = room.get("ground_loot", {})
				gl["clean_water_bottle"] = int(gl.get("clean_water_bottle", 0)) + 1
				room["ground_loot"] = gl

		"use_medkit":
			var packed: Dictionary = active_expedition.get("packed_gear", {})
			if int(packed.get("field_medkit", 0)) <= 0:
				return {"ok": false, "reason": tr("EXP_ERR_MISSING_GEAR")}
			_consume_one_packed_gear("field_medkit")
			_advance_tactical_minutes(10.0, "use_medkit", day_night)
			active_expedition["accum_health_delta"] = float(active_expedition.get("accum_health_delta", 0.0)) + 24.0
			active_expedition["accum_infection_delta"] = float(active_expedition.get("accum_infection_delta", 0.0)) - 25.0
			if lead_survivor != null:
				lead_survivor.apply_stat_delta({"health": 24.0, "infection": -25.0})
			_append_tactical_log(
				"Đã băng bó vết thương bằng Băng gạc & Kháng sinh (+24 Máu, -25 Nhiễm trùng)." if is_vi else "Applied Field Medkit (+24 HP, -25 Infection)."
			)

		"next_room":
			if ridx >= rooms.size() - 1:
				return {"ok": false, "reason": tr("SCAV_ERR_LAST_ROOM")}
			_advance_tactical_minutes(15.0, "next_room", day_night)
			active_expedition["current_room_idx"] = ridx + 1
			active_expedition["noise_level"] = maxf(8.0, float(active_expedition.get("noise_level", 12.0)) - 8.0)
			var next_r: Dictionary = rooms[ridx + 1]
			var nr_name := str(next_r.get("name_vi" if is_vi else "name_en", ""))
			_append_tactical_log(
				"Tiến sang khu vực %d/%d: %s." % [ridx + 2, rooms.size(), nr_name]
				if is_vi else
				"Moved into zone %d/%d: %s." % [ridx + 2, rooms.size(), nr_name]
			)

		_:
			return {"ok": false, "reason": "Unknown action"}

	rooms[ridx] = room
	active_expedition["rooms"] = rooms
	tactical_session_updated.emit(get_active_expedition())
	return {"ok": true, "expedition": get_active_expedition()}


func resolve_ambush_choice(
	choice_id: String,
	day_night: Node,
	lead_survivor: Node = null,
	threat_mgr: Node = null
) -> Dictionary:
	if not is_tactical_expedition_active():
		return {"ok": false}
	var ambush: Dictionary = active_expedition.get("active_ambush", {})
	if ambush.is_empty() or not bool(ambush.get("active", false)):
		return {"ok": false}

	var is_vi := TranslationServer.get_locale().begins_with("vi")
	var kind := str(ambush.get("type", "zombie"))
	_advance_tactical_minutes(15.0, "ambush_" + choice_id, day_night)

	var weapon := get_best_melee_weapon_in_pack()
	var w_dmg := float(weapon.get("damage", 12.0))
	var combat_b := 0.0
	if lead_survivor != null and lead_survivor.get("profile") != null:
		combat_b = float(lead_survivor.profile.combat_defense_bonus)
	var is_duo := ((active_expedition.get("survivor_ids", []) as Array).size() >= 2)
	if is_duo:
		combat_b += 0.20

	if choice_id == "fight":
		var mitigation := clampf((w_dmg - 12.0) / 36.0 + combat_b * 0.65, 0.0, 0.80)
		var base_hp_loss := rng.randf_range(13.0, 22.0) * (1.0 - mitigation)
		var inf_gain := 0.0
		if kind == "zombie" and rng.randf() < (0.38 * (1.0 - mitigation)):
			inf_gain = rng.randf_range(5.0, 12.0)
		if base_hp_loss >= 7.0:
			active_expedition["suffered_injury"] = true
		active_expedition["accum_health_delta"] = float(active_expedition.get("accum_health_delta", 0.0)) - base_hp_loss
		active_expedition["accum_infection_delta"] = float(active_expedition.get("accum_infection_delta", 0.0)) + inf_gain
		active_expedition["noise_level"] = clampf(float(active_expedition.get("noise_level", 40.0)) + 10.0, 0.0, 100.0)
		if threat_mgr != null:
			threat_mgr.add_threat(2.5)
		if lead_survivor != null:
			lead_survivor.apply_stat_delta({"health": -base_hp_loss, "infection": inf_gain})

		# Bandits drop extra supplies when fought off
		if kind == "bandit":
			var rooms: Array = active_expedition.get("rooms", [])
			var ridx := clampi(int(active_expedition.get("current_room_idx", 0)), 0, maxi(0, rooms.size() - 1))
			if ridx < rooms.size():
				var gl: Dictionary = rooms[ridx].get("ground_loot", {})
				gl["canned_ration"] = int(gl.get("canned_ration", 0)) + 1
				gl["lockpick"] = int(gl.get("lockpick", 0)) + 1
				rooms[ridx]["ground_loot"] = gl
				active_expedition["rooms"] = rooms

		_append_tactical_log(
			"⚔ Đánh bật kẻ phục kích bằng %s! (Mất %.0f Máu%s)" % [str(weapon["name"]), base_hp_loss, (", +%.0f Nhiễm trùng" % inf_gain) if inf_gain > 0.5 else ""]
			if is_vi else
			"⚔ Fought off the ambush using %s! (-%.0f HP%s)" % [str(weapon["name"]), base_hp_loss, (", +%.0f Infection" % inf_gain) if inf_gain > 0.5 else ""]
		)
		active_expedition["active_ambush"] = {}
	else:
		# Flee room
		var scrape := rng.randf_range(2.0, 5.5)
		active_expedition["accum_health_delta"] = float(active_expedition.get("accum_health_delta", 0.0)) - scrape
		active_expedition["accum_energy_delta"] = float(active_expedition.get("accum_energy_delta", 0.0)) - 7.0
		active_expedition["noise_level"] = maxf(12.0, float(active_expedition.get("noise_level", 40.0)) - 18.0)
		if lead_survivor != null:
			lead_survivor.apply_stat_delta({"health": -scrape, "energy": -7.0})
		active_expedition["active_ambush"] = {}
		var rooms2: Array = active_expedition.get("rooms", [])
		var ridx2 := int(active_expedition.get("current_room_idx", 0))
		if ridx2 < rooms2.size() - 1:
			active_expedition["current_room_idx"] = ridx2 + 1
		_append_tactical_log(
			"🏃 Đã rút chạy thoát khỏi ổ phục kích (-%.0f Máu, -7 Thể lực)." % scrape
			if is_vi else
			"🏃 Fled the ambush zone (-%.0f HP, -7 Energy)." % scrape
		)

	tactical_session_updated.emit(get_active_expedition())
	return {"ok": true, "expedition": get_active_expedition()}


func take_ground_item(item_id: String, qty: int = 1) -> Dictionary:
	if not is_tactical_expedition_active() or qty <= 0:
		return {"ok": false, "reason": ""}
	var rooms: Array = active_expedition.get("rooms", [])
	var ridx := clampi(int(active_expedition.get("current_room_idx", 0)), 0, maxi(0, rooms.size() - 1))
	if ridx >= rooms.size():
		return {"ok": false, "reason": ""}
	var room: Dictionary = rooms[ridx]
	var gl: Dictionary = room.get("ground_loot", {})
	var avail := int(gl.get(item_id, 0))
	if avail <= 0:
		return {"ok": false, "reason": ""}

	var wb := get_backpack_weight_breakdown()
	var unit_w := maxf(0.05, float(ItemDB.get_item(item_id).get("weight", 0.5)))
	var max_fit := int(floor((float(wb["free_kg"]) + 0.005) / unit_w))
	if max_fit <= 0:
		return {"ok": false, "reason": tr("SCAV_ERR_BACKPACK_FULL")}

	var take := mini(mini(qty, avail), max_fit)
	gl[item_id] = avail - take
	if int(gl[item_id]) <= 0:
		gl.erase(item_id)
	room["ground_loot"] = gl
	rooms[ridx] = room
	active_expedition["rooms"] = rooms

	var carried: Dictionary = active_expedition.get("carried_loot", {})
	carried[item_id] = int(carried.get(item_id, 0)) + take
	active_expedition["carried_loot"] = carried

	# Picking up a Field Backpack mid-run expands max carry capacity by +6kg if none was packed!
	if item_id == "backpack":
		var packed: Dictionary = active_expedition.get("packed_gear", {})
		if int(packed.get("backpack", 0)) == 0 and int(carried.get("backpack", 0)) == take:
			active_expedition["max_capacity_kg"] = float(active_expedition.get("max_capacity_kg", 20.0)) + 6.0

	tactical_session_updated.emit(get_active_expedition())
	return {"ok": true, "taken": take}


func take_all_fitting_ground_items() -> int:
	if not is_tactical_expedition_active():
		return 0
	var room := get_current_room()
	var gl: Dictionary = room.get("ground_loot", {})
	var keys := gl.keys()
	var total_taken := 0
	for k in keys:
		var iid := str(k)
		var q := int(gl.get(iid, 0))
		if q > 0:
			var res := take_ground_item(iid, q)
			if bool(res.get("ok", false)):
				total_taken += int(res.get("taken", 0))
	return total_taken


func leave_backpack_item(item_id: String, qty: int = 1) -> Dictionary:
	if not is_tactical_expedition_active() or qty <= 0:
		return {"ok": false}
	var carried: Dictionary = active_expedition.get("carried_loot", {})
	var have := int(carried.get(item_id, 0))
	if have <= 0:
		return {"ok": false}
	var drop := mini(qty, have)
	carried[item_id] = have - drop
	if int(carried[item_id]) <= 0:
		carried.erase(item_id)
	active_expedition["carried_loot"] = carried

	var rooms: Array = active_expedition.get("rooms", [])
	var ridx := clampi(int(active_expedition.get("current_room_idx", 0)), 0, maxi(0, rooms.size() - 1))
	if ridx < rooms.size():
		var gl: Dictionary = rooms[ridx].get("ground_loot", {})
		gl[item_id] = int(gl.get(item_id, 0)) + drop
		rooms[ridx]["ground_loot"] = gl
		active_expedition["rooms"] = rooms

	tactical_session_updated.emit(get_active_expedition())
	return {"ok": true, "dropped": drop}


func retreat_to_train(
	city_mgr: Node,
	network: Node,
	inv: Node,
	lead_survivor: Node,
	day_night: Node = null,
	partner_survivor: Node = null
) -> Dictionary:
	if not is_tactical_expedition_active() or bool(active_expedition.get("outcome_applied", false)):
		return {}

	_advance_tactical_minutes(15.0, "retreat_to_train", day_night)
	active_expedition["outcome_applied"] = true
	active_expedition["active"] = false

	var city_id := str(active_expedition.get("city_id", ""))
	var dist_id := str(active_expedition.get("district_id", ""))
	var packed: Dictionary = (active_expedition.get("packed_gear", {}) as Dictionary).duplicate()
	var consumed: Dictionary = (active_expedition.get("consumed_gear", {}) as Dictionary).duplicate()
	var carried: Dictionary = (active_expedition.get("carried_loot", {}) as Dictionary).duplicate()
	var rooms: Array = active_expedition.get("rooms", [])
	var rooms_searched := int(active_expedition.get("rooms_searched", 0))
	var locks_opened := int(active_expedition.get("locks_opened", 0))
	var elapsed := maxf(0.25, float(active_expedition.get("elapsed_hours", 0.5)))

	# Consume 1 packed clean_water_bottle if expedition lasted >= 1.0h to refresh crew
	if int(packed.get("clean_water_bottle", 0)) > 0 and elapsed >= 0.95:
		packed["clean_water_bottle"] = int(packed["clean_water_bottle"]) - 1
		if int(packed["clean_water_bottle"]) <= 0:
			packed.erase("clean_water_bottle")
		consumed["clean_water_bottle"] = int(consumed.get("clean_water_bottle", 0)) + 1

	# Deposit remaining packed gear + all looted items directly into Train Storage
	if inv != null:
		for gid in packed.keys():
			var q := int(packed[gid])
			if q > 0:
				inv.add_train_item(str(gid), q)
		for lid in carried.keys():
			var q := int(carried[lid])
			if q > 0:
				inv.add_train_item(str(lid), q)

	# Update District loot_remaining_pct proportionally to rooms searched
	var room_total := maxi(1, rooms.size())
	var pct_delta := (float(rooms_searched) / float(room_total)) * 100.0
	if rooms_searched >= room_total:
		pct_delta = 100.0
	var noise_z_delta := (float(active_expedition.get("noise_level", 15.0)) - 25.0) * 0.12
	var dist_res: Dictionary = {}
	if city_mgr != null:
		dist_res = city_mgr.apply_district_expedition_result(
			city_id,
			dist_id,
			pct_delta,
			locks_opened,
			noise_z_delta,
			bool(active_expedition.get("found_blocker_key", false)),
			bool(active_expedition.get("found_trader", false)),
			network
		)

	# Sync collected items history into RailwayNetworkManager for StationPanel / Map inspection
	if network != null and network.location_state.has(city_id):
		var col: Dictionary = network.location_state[city_id].get("collected", {})
		for iid in carried.keys():
			col[iid] = int(col.get(iid, 0)) + int(carried[iid])
		network.location_state[city_id]["collected"] = col

	# Apply accumulated physical/warmth/morale deltas (note: combat HP/infection was applied live; apply exertion/warmth/morale now!)
	var loot_units := 0
	for k in carried.keys():
		loot_units += int(carried[k])
	var morale_gain := (5.0 if loot_units >= 3 else (2.0 if loot_units >= 1 else -2.0)) + float(active_expedition.get("accum_morale_delta", 0.0))
	var exertion_deltas := {
		"energy": float(active_expedition.get("accum_energy_delta", -6.0)),
		"satiety": float(active_expedition.get("accum_satiety_delta", -3.0)),
		"hydration": float(active_expedition.get("accum_hydration_delta", -4.0)),
		"morale": morale_gain,
	}
	var temp_drop := float(active_expedition.get("accum_temp_delta", 0.0))
	for member in [lead_survivor, partner_survivor]:
		if member != null:
			member.apply_stat_delta(exertion_deltas)
			if "body_temp_c" in member:
				member.body_temp_c = clampf(float(member.body_temp_c) + temp_drop, 34.2, 37.2)

	var total_stat_deltas := {
		"health": float(active_expedition.get("accum_health_delta", 0.0)),
		"energy": float(exertion_deltas["energy"]),
		"satiety": float(exertion_deltas["satiety"]),
		"hydration": float(exertion_deltas["hydration"]),
		"morale": morale_gain,
		"infection": float(active_expedition.get("accum_infection_delta", 0.0)),
		"body_temp_c": temp_drop,
	}

	var outcome_type := "successful" if (loot_units > 0 or rooms_searched > 0) else "aborted"
	if bool(active_expedition.get("suffered_injury", false)) and loot_units > 0:
		outcome_type = "partially_successful"

	var discoveries: Array[String] = []
	if bool(active_expedition.get("found_blocker_key", false)):
		discoveries.append(tr("CITY_DISC_BLOCKER_KEY"))
	if bool(active_expedition.get("found_trader", false)):
		discoveries.append(tr("CITY_DISC_TRADER"))
	if str(active_expedition.get("recruited_survivor_name", "")) != "":
		discoveries.append(str(active_expedition["recruited_survivor_name"]))

	var report := {
		"expedition_id": str(active_expedition.get("id", "")),
		"mode": "tactical",
		"survivor_id": str(active_expedition.get("survivor_id", "")),
		"survivor_ids": (active_expedition.get("survivor_ids", []) as Array).duplicate(),
		"survivor_names": (active_expedition.get("survivor_names", []) as Array).duplicate(),
		"location_id": city_id,
		"city_id": city_id,
		"area_id": dist_id,
		"district_id": dist_id,
		"outcome": outcome_type,
		"time_spent_hours": elapsed,
		"rooms_searched": rooms_searched,
		"rooms_total": room_total,
		"locks_opened": locks_opened,
		"district_remaining_pct": float(dist_res.get("loot_remaining_pct", 0.0)),
		"district_cleared": bool(dist_res.get("is_cleared", false)),
		"recovered_items": carried,
		"returned_equipment": packed,
		"consumed_equipment": consumed,
		"suffered_injury": bool(active_expedition.get("suffered_injury", false)),
		"stat_deltas": total_stat_deltas,
		"decisions_made": [],
		"discoveries": discoveries,
		"condition_after": lead_survivor.get_condition_summary() if lead_survivor != null else "",
	}

	completed_reports.append(report)
	if completed_reports.size() > 50:
		completed_reports.pop_front()

	active_expedition.clear()
	expedition_completed.emit(report)
	return report


# =============================================================================
# V0.7.0: REAL-TIME 2.5D PLAYABLE SCAVENGING BACKPACK & EXTRACTION HELPERS
# =============================================================================

func transfer_container_item_to_backpack(container_loot: Dictionary, item_id: String, qty: int = 1) -> Dictionary:
	if not is_tactical_expedition_active() or qty <= 0:
		return {"ok": false, "reason": ""}
	var avail := int(container_loot.get(item_id, 0))
	if avail <= 0:
		return {"ok": false, "reason": ""}
	var wb := get_backpack_weight_breakdown()
	var unit_w := maxf(0.05, float(ItemDB.get_item(item_id).get("weight", 0.5)))
	var max_fit := int(floor((float(wb["free_kg"]) + 0.005) / unit_w))
	if max_fit <= 0:
		return {"ok": false, "reason": tr("SCAV_ERR_BACKPACK_FULL")}
	var take := mini(mini(qty, avail), max_fit)
	container_loot[item_id] = avail - take
	if int(container_loot[item_id]) <= 0:
		container_loot.erase(item_id)

	var carried: Dictionary = active_expedition.get("carried_loot", {})
	carried[item_id] = int(carried.get(item_id, 0)) + take
	active_expedition["carried_loot"] = carried

	if item_id == "backpack":
		var packed: Dictionary = active_expedition.get("packed_gear", {})
		if int(packed.get("backpack", 0)) == 0 and int(carried.get("backpack", 0)) == take:
			active_expedition["max_capacity_kg"] = float(active_expedition.get("max_capacity_kg", 20.0)) + 6.0

	tactical_session_updated.emit(get_active_expedition())
	return {"ok": true, "taken": take}


func drop_backpack_item_to_container(container_loot: Dictionary, item_id: String, qty: int = 1) -> Dictionary:
	if not is_tactical_expedition_active() or qty <= 0:
		return {"ok": false}
	var carried: Dictionary = active_expedition.get("carried_loot", {})
	var have := int(carried.get(item_id, 0))
	if have <= 0:
		return {"ok": false}
	var drop := mini(qty, have)
	carried[item_id] = have - drop
	if int(carried[item_id]) <= 0:
		carried.erase(item_id)
	active_expedition["carried_loot"] = carried

	container_loot[item_id] = int(container_loot.get(item_id, 0)) + drop
	tactical_session_updated.emit(get_active_expedition())
	return {"ok": true, "dropped": drop}


func consume_packed_or_carried_item(item_id: String) -> bool:
	if not is_tactical_expedition_active():
		return false
	if _consume_one_packed_gear(item_id):
		tactical_session_updated.emit(get_active_expedition())
		return true
	var carried: Dictionary = active_expedition.get("carried_loot", {})
	var have := int(carried.get(item_id, 0))
	if have <= 0:
		return false
	carried[item_id] = have - 1
	if int(carried[item_id]) <= 0:
		carried.erase(item_id)
	active_expedition["carried_loot"] = carried
	tactical_session_updated.emit(get_active_expedition())
	return true


func count_packed_and_carried_item(item_id: String) -> int:
	if not is_tactical_expedition_active():
		return 0
	var packed: Dictionary = active_expedition.get("packed_gear", {})
	var carried: Dictionary = active_expedition.get("carried_loot", {})
	return int(packed.get(item_id, 0)) + int(carried.get(item_id, 0))


func count_ammo_in_pack(ammo_id: String) -> int:
	var cnt := count_packed_and_carried_item(ammo_id)
	if ammo_id == "ammo_9mm":
		cnt += count_packed_and_carried_item("pistol_ammo")
	return cnt


func consume_ammo_in_pack(ammo_id: String) -> bool:
	if consume_packed_or_carried_item(ammo_id):
		return true
	if ammo_id == "ammo_9mm":
		return consume_packed_or_carried_item("pistol_ammo")
	return false


func complete_playable_district_return(
	city_mgr: Node,
	network: Node,
	inv: Node,
	lead_survivor: Node,
	partner_survivor: Node,
	containers_searched: int,
	containers_total: int,
	locks_opened: int,
	elapsed_hours: float,
	noise_peak: float,
	found_blocker_key: bool,
	found_trader: bool,
	suffered_injury: bool,
	stat_deltas: Dictionary
) -> Dictionary:
	if not is_tactical_expedition_active() or bool(active_expedition.get("outcome_applied", false)):
		return {}

	active_expedition["outcome_applied"] = true
	active_expedition["active"] = false

	var city_id := str(active_expedition.get("city_id", ""))
	var dist_id := str(active_expedition.get("district_id", ""))
	var packed: Dictionary = (active_expedition.get("packed_gear", {}) as Dictionary).duplicate()
	var consumed: Dictionary = (active_expedition.get("consumed_gear", {}) as Dictionary).duplicate()
	var carried: Dictionary = (active_expedition.get("carried_loot", {}) as Dictionary).duplicate()
	var elapsed := maxf(0.10, elapsed_hours)

	if int(packed.get("clean_water_bottle", 0)) > 0 and elapsed >= 0.95:
		packed["clean_water_bottle"] = int(packed["clean_water_bottle"]) - 1
		if int(packed["clean_water_bottle"]) <= 0:
			packed.erase("clean_water_bottle")
		consumed["clean_water_bottle"] = int(consumed.get("clean_water_bottle", 0)) + 1

	if inv != null:
		for gid in packed.keys():
			var q := int(packed[gid])
			if q > 0:
				inv.add_train_item(str(gid), q)
		for lid in carried.keys():
			var q := int(carried[lid])
			if q > 0:
				inv.add_train_item(str(lid), q)

	var total_c := maxi(1, containers_total)
	var pct_delta := (float(containers_searched) / float(total_c)) * 100.0
	if containers_searched >= total_c:
		pct_delta = 100.0
	var noise_z_delta := (noise_peak - 25.0) * 0.12
	var dist_res: Dictionary = {}
	if city_mgr != null:
		dist_res = city_mgr.apply_district_expedition_result(
			city_id,
			dist_id,
			pct_delta,
			locks_opened,
			noise_z_delta,
			found_blocker_key,
			found_trader,
			network
		)

	if network != null and network.location_state.has(city_id):
		var col: Dictionary = network.location_state[city_id].get("collected", {})
		for iid in carried.keys():
			col[iid] = int(col.get(iid, 0)) + int(carried[iid])
		network.location_state[city_id]["collected"] = col

	var loot_units := 0
	for k in carried.keys():
		loot_units += int(carried[k])
	var morale_gain := 5.0 if loot_units >= 3 else (2.0 if loot_units >= 1 else -1.0)
	for member in [lead_survivor, partner_survivor]:
		if member != null:
			member.apply_stat_delta({"morale": morale_gain})

	var outcome_type := "successful" if (loot_units > 0 or containers_searched > 0) else "aborted"
	if suffered_injury and loot_units > 0:
		outcome_type = "partially_successful"

	var discoveries: Array[String] = []
	if found_blocker_key:
		discoveries.append(tr("CITY_DISC_BLOCKER_KEY"))
	if found_trader:
		discoveries.append(tr("CITY_DISC_TRADER"))

	var report := {
		"expedition_id": str(active_expedition.get("id", "")),
		"mode": "tactical",
		"playable_2_5d": true,
		"survivor_id": str(active_expedition.get("survivor_id", "")),
		"survivor_ids": (active_expedition.get("survivor_ids", []) as Array).duplicate(),
		"survivor_names": (active_expedition.get("survivor_names", []) as Array).duplicate(),
		"location_id": city_id,
		"city_id": city_id,
		"area_id": dist_id,
		"district_id": dist_id,
		"outcome": outcome_type,
		"time_spent_hours": elapsed,
		"rooms_searched": containers_searched,
		"rooms_total": total_c,
		"locks_opened": locks_opened,
		"district_remaining_pct": float(dist_res.get("loot_remaining_pct", 0.0)),
		"district_cleared": bool(dist_res.get("is_cleared", false)),
		"recovered_items": carried,
		"returned_equipment": packed,
		"consumed_equipment": consumed,
		"suffered_injury": suffered_injury,
		"stat_deltas": stat_deltas,
		"decisions_made": [],
		"discoveries": discoveries,
		"condition_after": lead_survivor.get_condition_summary() if lead_survivor != null else "",
	}

	completed_reports.append(report)
	if completed_reports.size() > 50:
		completed_reports.pop_front()

	active_expedition.clear()
	expedition_completed.emit(report)
	return report


func _consume_one_packed_gear(item_id: String) -> bool:
	var packed: Dictionary = active_expedition.get("packed_gear", {})
	var have := int(packed.get(item_id, 0))
	if have <= 0:
		return false
	packed[item_id] = have - 1
	if int(packed[item_id]) <= 0:
		packed.erase(item_id)
	active_expedition["packed_gear"] = packed
	var cons: Dictionary = active_expedition.get("consumed_gear", {})
	cons[item_id] = int(cons.get(item_id, 0)) + 1
	active_expedition["consumed_gear"] = cons
	return true


func _try_siphon_room_fuel(room: Dictionary, is_vi: bool) -> String:
	if not bool(room.get("has_fuel_siphon", false)):
		return ""
	var packed: Dictionary = active_expedition.get("packed_gear", {})
	if int(packed.get("empty_jerrycan", 0)) <= 0:
		return ""
	_consume_one_packed_gear("empty_jerrycan")
	var gl: Dictionary = room.get("ground_loot", {})
	gl["diesel_jerrycan"] = int(gl.get("diesel_jerrycan", 0)) + 1
	room["ground_loot"] = gl
	return (
		"⛽ Đã hút đầy 1 Can dầu Diesel (50L) từ bồn ngầm bằng Can nhựa rỗng!"
		if is_vi else
		"⛽ Siphoned 1 full Diesel Fuel Can (50L) using your Empty Fuel Can!"
	)


func _grant_friendly_contact_gift(room: Dictionary, _is_vi: bool) -> void:
	var gl: Dictionary = room.get("ground_loot", {})
	var gift := "canned_ration" if rng.randf() < 0.55 else "field_medkit"
	gl[gift] = int(gl.get(gift, 0)) + 1
	room["ground_loot"] = gl


func _roll_room_loot_into_ground(
	room: Dictionary,
	dist: Dictionary,
	use_locked_pool: bool,
	yield_mult: float,
	mech_bias: float,
	med_bias: float
) -> int:
	var pool_key := "locked_loot_pool" if use_locked_pool else "loot_pool"
	var pool: Array = dist.get(pool_key, dist.get("loot_pool", []))
	if pool.is_empty():
		return 0
	var rem_scale := clampf(float(dist.get("loot_remaining_pct", 100.0)) / 100.0, 0.35, 1.0)
	var rolls := 2 if not use_locked_pool else 2
	if yield_mult >= 1.25:
		rolls += 1
	var gl: Dictionary = room.get("ground_loot", {})
	var total_spawned := 0
	for _i in range(rolls):
		var entry := _pick_weighted_loot(pool, mech_bias, med_bias)
		if entry.is_empty():
			continue
		var iid := str(entry["id"])
		var raw_q := rng.randi_range(int(entry.get("min", 1)), int(entry.get("max", 2)))
		var final_q := maxi(1, int(round(float(raw_q) * yield_mult * rem_scale)))
		# Keep heavy fuel cans & tools sensible per roll
		if iid in ["diesel_jerrycan", "crowbar", "railway_wrench", "mechanical_tools", "backpack"]:
			final_q = clampi(final_q, 1, 2)
		gl[iid] = int(gl.get(iid, 0)) + final_q
		total_spawned += final_q
	room["ground_loot"] = gl
	return total_spawned


func _maybe_trigger_room_ambush(dist: Dictionary, tod: Dictionary, base_action_risk: float, is_vi: bool) -> void:
	var z_pres := float(dist.get("zombie_presence", 30.0)) / 100.0
	var noise := float(active_expedition.get("noise_level", 12.0)) / 100.0
	var chance := (base_action_risk + z_pres * 0.22 + noise * 0.28) * float(tod["zombie_aggression_mult"]) + float(tod["ambush_dark_bonus"])
	chance = clampf(chance, 0.04, 0.78)
	if rng.randf() < chance:
		var kind := "zombie"
		if not bool(tod["is_night"]) and rng.randf() < float(tod["bandit_encounter_chance"]):
			kind = "bandit"
		_trigger_ambush(kind, is_vi)


func _trigger_ambush(kind: String, is_vi: bool) -> void:
	var desc := ""
	if kind == "bandit":
		desc = (
			"⚠ PHỤC KÍCH: Một toán cướp nhặt đồ vũ trang bất ngờ chặn cửa phòng đòi cướp ba lô!"
			if is_vi else
			"⚠ AMBUSH: Armed rival scavengers corner your team in the doorway demanding your pack!"
		)
	else:
		desc = (
			"🚨 XÁC SỐNG TẬP KÍCH: Tiếng động và bóng tối kéo 2 xác sống lao ra từ góc khuất!"
			if is_vi else
			"🚨 ZOMBIE AMBUSH: Noise and shadows draw lunging infected out of the dark!"
		)
	active_expedition["active_ambush"] = {
		"active": true,
		"type": kind,
		"description": desc,
	}
	_append_tactical_log(desc)


# =============================================================================
# LEGACY V0.5.0–V0.6.0 TIMED EXPEDITION API (100% PRESERVED FOR COMPATIBILITY)
# =============================================================================

func can_start_expedition(location_id: String, area_id: String, duration_id: String, equipment_ids: Array, network: Node, loco: Node, inv: Node, survivor: Node) -> Dictionary:
	if is_expedition_active():
		return {"ok": false, "reason": tr("EXP_ERR_ALREADY_AWAY")}
	if survivor == null or survivor.profile == null:
		return {"ok": false, "reason": tr("EXP_ERR_NO_SURVIVOR")}
	if loco != null and not loco.is_stationary():
		return {"ok": false, "reason": tr("EXP_ERR_TRAIN_MOVING")}
	if network == null:
		return {"ok": false, "reason": "No network"}
	var rem := int(network.get_remaining_searches(location_id, area_id))
	if rem <= 0:
		return {"ok": false, "reason": tr("EXP_ERR_AREA_EMPTY")}
	if not BalanceScript.EXPEDITION_DURATIONS.has(duration_id):
		return {"ok": false, "reason": "Invalid duration"}
	if float(survivor.health) < 18.0:
		return {"ok": false, "reason": tr("EXP_ERR_TOO_INJURED")}

	# Validate every requested equipment item exists in real inventory (no nonexistent items!)
	var counts: Dictionary = {}
	for raw_id in equipment_ids:
		var eid := str(raw_id)
		if not ItemDB.ITEMS.has(eid) or not bool(ItemDB.ITEMS[eid].get("equipable_expedition", false)):
			return {"ok": false, "reason": tr("EXP_ERR_INVALID_GEAR")}
		counts[eid] = int(counts.get(eid, 0)) + 1
	for eid in counts.keys():
		if inv == null or int(inv.get_total_qty(eid)) < int(counts[eid]):
			return {"ok": false, "reason": tr("EXP_ERR_MISSING_GEAR")}

	return {"ok": true, "reason": ""}


func start_expedition(
	location_id: String,
	area_id: String,
	duration_id: String,
	equipment_ids: Array,
	network: Node,
	loco: Node,
	inv: Node,
	survivor: Node,
	day_night: Node,
	partner_survivor: Node = null
) -> Dictionary:
	var check := can_start_expedition(location_id, area_id, duration_id, equipment_ids, network, loco, inv, survivor)
	if not bool(check["ok"]):
		return check
	if partner_survivor != null and partner_survivor != survivor:
		if float(partner_survivor.health) < 18.0:
			return {"ok": false, "reason": tr("EXP_ERR_TOO_INJURED")}

	# Reserve equipment from real inventory immediately so it cannot be duplicated or used onboard
	var reserved: Dictionary = {}
	for raw_id in equipment_ids:
		var eid := str(raw_id)
		if inv.consume_any(eid, 1):
			reserved[eid] = int(reserved.get(eid, 0)) + 1

	var dur_cfg: Dictionary = BalanceScript.EXPEDITION_DURATIONS[duration_id]
	var dur_hours := float(dur_cfg["hours"])
	var start_day := int(day_night.current_day) if day_night != null else 1
	var start_hour := float(day_night.current_hour) if day_night != null else 6.5
	var end_total := start_hour + dur_hours
	var ret_day := start_day + int(floor(end_total / 24.0))
	var ret_hour := fposmod(end_total, 24.0)

	# Cancel any onboard survivor action cleanly before departing
	if survivor.has_method("cancel_current_action"):
		survivor.cancel_current_action(false)
	var team_ids: Array[String] = [str(survivor.profile.id)]
	var partner_cap_kg := 0.0
	if partner_survivor != null and partner_survivor != survivor and partner_survivor.profile != null:
		if partner_survivor.has_method("cancel_current_action"):
			partner_survivor.cancel_current_action(false)
		team_ids.append(str(partner_survivor.profile.id))
		partner_cap_kg = float(partner_survivor.profile.carrying_capacity_kg)

	active_expedition = {
		"id": "exp_%d_%s_%d" % [start_day, area_id, completed_reports.size() + 1],
		"mode": "timed",
		"active": true,
		"outcome_applied": false,
		"survivor_id": str(survivor.profile.id),
		"survivor_ids": team_ids,
		"partner_carry_kg": partner_cap_kg,
		"location_id": location_id,
		"area_id": area_id,
		"duration_id": duration_id,
		"duration_hours": dur_hours,
		"elapsed_hours": 0.0,
		"start_day": start_day,
		"start_hour": start_hour,
		"expected_return_day": ret_day,
		"expected_return_hour": ret_hour,
		"reserved_equipment": reserved,
		"radio_event_fired": false,
		"radio_event_threshold": rng.randf_range(0.38, 0.62),
		"aborted": false,
		"decisions_made": [],
		"discoveries": [],
		"event_loot": {},
		"event_health_delta": 0.0,
		"event_energy_delta": 0.0,
		"event_morale_delta": 0.0,
		"event_infection_delta": 0.0,
	}

	expedition_started.emit(get_active_expedition())
	return {"ok": true, "expedition": get_active_expedition()}


func record_radio_decision_effect(resolution: Dictionary) -> void:
	if not is_expedition_active():
		return
	if is_tactical_expedition_active():
		var loot_t: Dictionary = resolution.get("loot", {})
		var rooms_t: Array = active_expedition.get("rooms", [])
		var ridx_t := clampi(int(active_expedition.get("current_room_idx", 0)), 0, maxi(0, rooms_t.size() - 1))
		if ridx_t < rooms_t.size() and not loot_t.is_empty():
			var gl: Dictionary = rooms_t[ridx_t].get("ground_loot", {})
			for iid in loot_t.keys():
				gl[iid] = int(gl.get(iid, 0)) + int(loot_t[iid])
			rooms_t[ridx_t]["ground_loot"] = gl
			active_expedition["rooms"] = rooms_t
		active_expedition["accum_morale_delta"] = float(active_expedition.get("accum_morale_delta", 0.0)) + float(resolution.get("morale", 0.0))
		tactical_session_updated.emit(get_active_expedition())
		return

	var decs: Array = active_expedition.get("decisions_made", [])
	decs.append("%s → %s" % [str(resolution.get("title", "")), str(resolution.get("choice_label", ""))])
	active_expedition["decisions_made"] = decs

	var disc_txt := str(resolution.get("discovery_text", ""))
	if disc_txt != "":
		var discs: Array = active_expedition.get("discoveries", [])
		discs.append(disc_txt)
		active_expedition["discoveries"] = discs

	var ev_loot: Dictionary = active_expedition.get("event_loot", {})
	var loot: Dictionary = resolution.get("loot", {})
	for iid in loot.keys():
		ev_loot[iid] = int(ev_loot.get(iid, 0)) + int(loot[iid])
	active_expedition["event_loot"] = ev_loot

	active_expedition["event_health_delta"] = float(active_expedition.get("event_health_delta", 0.0)) + float(resolution.get("health", 0.0))
	active_expedition["event_energy_delta"] = float(active_expedition.get("event_energy_delta", 0.0)) + float(resolution.get("energy", 0.0))
	active_expedition["event_morale_delta"] = float(active_expedition.get("event_morale_delta", 0.0)) + float(resolution.get("morale", 0.0))
	active_expedition["event_infection_delta"] = float(active_expedition.get("event_infection_delta", 0.0)) + float(resolution.get("infection", 0.0))

	if bool(resolution.get("abort_expedition", false)):
		active_expedition["aborted"] = true


func abort_expedition(network: Node, inv: Node, survivor: Node, city_mgr: Node = null, day_night: Node = null) -> Dictionary:
	if not is_expedition_active():
		return {}
	if is_tactical_expedition_active():
		return retreat_to_train(city_mgr, network, inv, survivor, day_night)
	active_expedition["aborted"] = true
	return _resolve_expedition(network, inv, survivor)


func step_expedition(game_hours_delta: float, has_pending_radio: bool, network: Node, inv: Node, survivor: Node) -> void:
	if not is_expedition_active() or game_hours_delta <= 0.0:
		return
	# Interactive V0.6.1 tactical room-by-room expeditions advance room-by-room via player actions!
	if is_tactical_expedition_active():
		return
	# Pause expedition clock advance while an urgent radio event awaits player decision
	if has_pending_radio:
		return

	if bool(active_expedition.get("aborted", false)):
		_resolve_expedition(network, inv, survivor)
		return

	var prev_elapsed := float(active_expedition["elapsed_hours"])
	var dur := float(active_expedition["duration_hours"])
	var new_elapsed := minf(dur, prev_elapsed + game_hours_delta)
	active_expedition["elapsed_hours"] = new_elapsed
	expedition_progressed.emit(get_active_expedition())

	# Trigger mid-expedition radio event once
	var prog := new_elapsed / maxf(0.1, dur)
	if not bool(active_expedition.get("radio_event_fired", false)) and prog >= float(active_expedition.get("radio_event_threshold", 0.5)):
		active_expedition["radio_event_fired"] = true
		expedition_radio_trigger.emit(get_active_expedition())
		return

	if new_elapsed >= dur - 0.001:
		_resolve_expedition(network, inv, survivor)


func _resolve_expedition(network: Node, inv: Node, survivor: Node) -> Dictionary:
	if active_expedition.is_empty() or bool(active_expedition.get("outcome_applied", false)):
		return {}

	# Mark applied immediately to guarantee single application
	active_expedition["outcome_applied"] = true
	active_expedition["active"] = false

	var lid := str(active_expedition["location_id"])
	var aid := str(active_expedition["area_id"])
	var dur_id := str(active_expedition["duration_id"])
	var dur_cfg: Dictionary = BalanceScript.EXPEDITION_DURATIONS.get(dur_id, BalanceScript.EXPEDITION_DURATIONS["standard"])
	var aborted := bool(active_expedition.get("aborted", false))
	var elapsed := maxf(0.25, float(active_expedition.get("elapsed_hours", 0.5)))
	var full_dur := maxf(0.5, float(active_expedition.get("duration_hours", 2.0)))
	var time_ratio := clampf(elapsed / full_dur, 0.2, 1.0)

	var loc: Dictionary = network.get_location(lid) if network != null else {}
	var area: Dictionary = network.get_area_def(lid, aid) if network != null else {}
	var prev_searches: int = network.get_search_count(lid, aid) if network != null else 0
	var base_danger := float(loc.get("danger", 2)) + float(area.get("danger_mod", 0.0))

	var prof: Resource = survivor.profile if survivor != null else null
	var surv_skill := float(prof.skill_survival) if prof != null else 75.0
	var mech_skill := float(prof.skill_mechanics) if prof != null else 50.0
	var med_skill := float(prof.skill_medicine) if prof != null else 50.0
	var mov_skill := float(prof.skill_movement_speed) if prof != null else 70.0
	var carry_cap_kg := (float(prof.carrying_capacity_kg) if prof != null else 20.0) + float(active_expedition.get("partner_carry_kg", 0.0))
	var is_duo := ((active_expedition.get("survivor_ids", []) as Array).size() >= 2)
	var salvage_bonus := (float(prof.salvage_efficiency_bonus) if prof != null else 0.0) + (0.18 if is_duo else 0.0)
	var supply_bonus := (float(prof.supply_management_multiplier) - 1.0) if prof != null else 0.0

	# Equipment modifiers
	var reserved: Dictionary = (active_expedition.get("reserved_equipment", {}) as Dictionary).duplicate()
	var yield_bonus := 0.0
	var danger_red := 0.10 if is_duo else 0.0
	var fatigue_red := 0.0
	var thirst_red := 0.0
	var injury_red := 0.0
	var mech_loot_bonus := 0.0
	var gear_weight_kg := 0.0
	for eid in reserved.keys():
		var eb: Dictionary = BalanceScript.EXPEDITION_EQUIPMENT_BONUSES.get(str(eid), {})
		carry_cap_kg += float(eb.get("carry_kg", 0.0))
		yield_bonus += float(eb.get("yield_bonus", 0.0))
		danger_red += float(eb.get("danger_reduction", 0.0))
		fatigue_red += float(eb.get("fatigue_reduction", 0.0))
		thirst_red += float(eb.get("thirst_reduction", 0.0))
		injury_red += float(eb.get("injury_reduction", 0.0))
		mech_loot_bonus += float(eb.get("mech_loot_bonus", 0.0))
		gear_weight_kg += float(ItemDB.get_item(str(eid)).get("weight", 0.4)) * float(reserved[eid])

	# Condition modifiers (health, energy, hunger, hydration, morale)
	var cond_score := 1.0
	if survivor != null:
		if float(survivor.energy) < 35.0: cond_score -= 0.16
		if float(survivor.satiety) < 30.0: cond_score -= 0.10
		if float(survivor.hydration) < 30.0: cond_score -= 0.12
		if float(survivor.health) < 50.0: cond_score -= 0.18
		if float(survivor.morale) < 35.0: cond_score -= 0.10
	cond_score = clampf(cond_score, 0.45, 1.05)

	# Controlled randomness + diminishing returns from prior searches
	var depletion_mult := pow(0.76, float(prev_searches))
	var skill_yield_mult := lerpf(0.82, 1.28, surv_skill / 100.0) + salvage_bonus * 0.4 + supply_bonus * 0.4 + yield_bonus
	var luck_roll := rng.randf_range(0.68, 1.32)

	# Danger & injury roll
	var effective_danger := clampf((base_danger * 0.11 * float(dur_cfg["risk_mult"]) * time_ratio) - danger_red - ((mov_skill - 60.0) / 400.0), 0.03, 0.72)
	var danger_roll := rng.randf()
	var suffered_injury := (not aborted) and (danger_roll < effective_danger)
	var failed_exp := (not aborted) and (danger_roll < effective_danger * 0.22) and (cond_score < 0.78 or base_danger >= 4.0)

	# Determine outcome tier: successful, partially_successful, aborted, failed
	var outcome_type := "successful"
	if aborted:
		outcome_type = "aborted"
	elif failed_exp:
		outcome_type = "failed"
	elif suffered_injury or luck_roll < 0.86 or cond_score < 0.80:
		outcome_type = "partially_successful"

	# Calculate loot rolls respecting carrying capacity (accounting for packed gear weight!)
	var recovered: Dictionary = {}
	var ev_loot: Dictionary = active_expedition.get("event_loot", {})
	for iid in ev_loot.keys():
		recovered[iid] = int(recovered.get(iid, 0)) + int(ev_loot[iid])

	var loot_pool: Array = area.get("loot_pool", [])
	var roll_count := 0
	if outcome_type == "successful":
		roll_count = int(round(3.0 * float(dur_cfg["yield_mult"]) * depletion_mult * luck_roll))
		roll_count = clampi(roll_count, 2, 6)
	elif outcome_type == "partially_successful":
		roll_count = clampi(int(round(2.0 * float(dur_cfg["yield_mult"]) * depletion_mult * luck_roll)), 1, 4)
	elif outcome_type == "aborted":
		roll_count = clampi(int(floor(2.0 * time_ratio * depletion_mult)), 0, 2)
	else:
		roll_count = 0

	var current_weight := gear_weight_kg
	for iid in recovered.keys():
		current_weight += float(ItemDB.get_item(str(iid)).get("weight", 0.5)) * float(recovered[iid])

	for _r in range(roll_count):
		if loot_pool.is_empty():
			break
		var entry := _pick_weighted_loot(loot_pool, mech_skill + mech_loot_bonus * 40.0, med_skill)
		if entry.is_empty():
			continue
		var iid := str(entry["id"])
		var min_q := int(entry.get("min", 1))
		var max_q := int(entry.get("max", 2))
		var raw_qty := rng.randi_range(min_q, max_q)
		var scaled_qty := maxi(1, int(round(float(raw_qty) * skill_yield_mult * cond_score * (0.85 if outcome_type == "partially_successful" else 1.0))))
		var unit_w := maxf(0.1, float(ItemDB.get_item(iid).get("weight", 0.5)))
		var fit := int(floor((carry_cap_kg - current_weight) / unit_w))
		if fit <= 0:
			continue
		var take := mini(scaled_qty, fit)
		recovered[iid] = int(recovered.get(iid, 0)) + take
		current_weight += float(take) * unit_w

	# Equipment consumption & return (prevents duplication!)
	var consumed_gear: Dictionary = {}
	var returned_gear: Dictionary = {}
	for eid in reserved.keys():
		var qty := int(reserved[eid])
		var eb: Dictionary = BalanceScript.EXPEDITION_EQUIPMENT_BONUSES.get(str(eid), {})
		var consumed := 0
		if bool(eb.get("consume_on_injury", false)) and suffered_injury and qty > 0:
			consumed = 1
		elif float(eb.get("consume_chance", 0.0)) > 0.0 and qty > 0:
			if rng.randf() < float(eb["consume_chance"]) * time_ratio:
				consumed = 1
		if consumed > 0:
			consumed_gear[eid] = consumed
		var rem_q := qty - consumed
		if rem_q > 0:
			returned_gear[eid] = rem_q

	# Survivor physical & mental condition changes
	var fatigue_loss := float(dur_cfg["fatigue_cost"]) * time_ratio * (1.0 - fatigue_red)
	var hunger_loss := float(dur_cfg["hunger_cost"]) * time_ratio
	var thirst_loss := float(dur_cfg["thirst_cost"]) * time_ratio * (1.0 - thirst_red)
	var health_loss := 0.0
	var infection_gain := 0.0
	var morale_delta := 5.0 if outcome_type == "successful" else (-2.0 if outcome_type == "partially_successful" else (-6.0 if outcome_type == "aborted" else -12.0))

	if suffered_injury:
		var base_dmg := rng.randf_range(9.0, 18.0) * (1.0 - injury_red)
		if prof != null and float(prof.medicine_effectiveness_multiplier) > 1.2:
			base_dmg *= 0.82
		health_loss = base_dmg
		if base_danger >= 3.5 and rng.randf() < 0.35:
			infection_gain = rng.randf_range(5.0, 12.0) * (1.0 - injury_red)
	if failed_exp:
		health_loss += 10.0 * (1.0 - injury_red)
		fatigue_loss += 10.0

	var stat_deltas := {
		"health": -health_loss + float(active_expedition.get("event_health_delta", 0.0)),
		"energy": -fatigue_loss + float(active_expedition.get("event_energy_delta", 0.0)),
		"satiety": -hunger_loss,
		"hydration": -thirst_loss,
		"morale": morale_delta + float(active_expedition.get("event_morale_delta", 0.0)),
		"infection": infection_gain + float(active_expedition.get("event_infection_delta", 0.0)),
	}

	# Apply EVERY reported outcome to actual gameplay state EXACTLY ONCE
	if inv != null:
		for eid in returned_gear.keys():
			inv.add_train_item(str(eid), int(returned_gear[eid]))
		for iid in recovered.keys():
			inv.add_train_item(str(iid), int(recovered[iid]))
	if survivor != null:
		survivor.apply_stat_delta(stat_deltas)
	if network != null:
		network.consume_search_opportunity(lid, aid, recovered)

	var report := {
		"expedition_id": str(active_expedition["id"]),
		"mode": "timed",
		"survivor_id": str(active_expedition["survivor_id"]),
		"survivor_ids": (active_expedition.get("survivor_ids", [str(active_expedition["survivor_id"])]) as Array).duplicate(),
		"location_id": lid,
		"area_id": aid,
		"outcome": outcome_type,
		"time_spent_hours": elapsed,
		"recovered_items": recovered,
		"returned_equipment": returned_gear,
		"consumed_equipment": consumed_gear,
		"suffered_injury": suffered_injury,
		"stat_deltas": stat_deltas,
		"decisions_made": (active_expedition.get("decisions_made", []) as Array).duplicate(),
		"discoveries": (active_expedition.get("discoveries", []) as Array).duplicate(),
		"condition_after": survivor.get_condition_summary() if survivor != null else "",
	}

	completed_reports.append(report)
	if completed_reports.size() > 50:
		completed_reports.pop_front()

	active_expedition.clear()
	expedition_completed.emit(report)
	return report


func _pick_weighted_loot(pool: Array, mech_bias: float, med_bias: float) -> Dictionary:
	var total := 0.0
	var weights: Array[float] = []
	for e in pool:
		var w := float(e.get("weight", 10.0))
		var iid := str(e.get("id", ""))
		if iid in ["mechanical_parts", "mechanical_tools", "diesel_jerrycan", "electrical_components"]:
			w *= lerpf(0.9, 1.35, clampf(mech_bias / 100.0, 0.0, 1.2))
		elif iid in ["field_medkit", "clean_water_bottle", "raw_ingredients", "seeds"]:
			w *= lerpf(0.9, 1.35, clampf(med_bias / 100.0, 0.0, 1.2))
		weights.append(w)
		total += w
	if total <= 0.0:
		return {}
	var r := rng.randf_range(0.0, total)
	var acc := 0.0
	for i in range(pool.size()):
		acc += weights[i]
		if r <= acc:
			return pool[i]
	return pool[0]


func export_save_data() -> Dictionary:
	return {
		"rng_seed": rng_seed,
		"rng_state": rng.state if rng != null else 0,
		"active_expedition": active_expedition.duplicate(true),
		"completed_reports": completed_reports.duplicate(true),
	}


func import_save_data(data: Dictionary) -> void:
	reset_for_new_game(int(data.get("rng_seed", 808080)))
	if data.is_empty():
		return
	if data.has("rng_state") and rng != null:
		rng.state = int(data["rng_state"])
	if typeof(data.get("active_expedition")) == TYPE_DICTIONARY:
		active_expedition = (data["active_expedition"] as Dictionary).duplicate(true)
	if typeof(data.get("completed_reports")) == TYPE_ARRAY:
		completed_reports.clear()
		for r in data["completed_reports"]:
			if typeof(r) == TYPE_DICTIONARY:
				completed_reports.append(r.duplicate(true))
