extends Node

# End Day, Night Assignment Validation, and Authoritative Overnight Simulation for DEAD EXPRESS V0.5.1.
# DE-01 Fix:
# - Uses DayNightCycle.get_overnight_target_day() as the single authoritative calendar calculation.
#   * Sleeping before midnight (e.g., Day 1 at 21:00..23:59) advances to Day 2 06:30.
#   * Sleeping shortly after midnight (e.g., Day 2 at 00:00..06:29) completes the current night
#     and wakes at Day 2 06:30 (NEVER skipping an extra calendar day to Day 3!).
# - Deduplicates overnight execution by target_morning_day + re-entrancy lock so repeated
#   confirmations NEVER execute overnight twice or double-consume rations.
# - Returns exact verified resource accounting (before/after food, water, fuel, parts, stats)
#   so the Morning Report strictly matches real inventory and survivor state.

const ROLES := ["sleep", "guard", "drive", "repair", "rest_heal"]

var total_distance_km: float = 0.0
var _last_completed_morning_day: int = 0
var _is_simulating: bool = false
var last_report: Dictionary = {}


func reset_for_new_game() -> void:
	total_distance_km = 0.0
	_last_completed_morning_day = 0
	_is_simulating = false
	last_report.clear()


func validate_assignment(
	role: String,
	survivor: CharacterBody3D,
	loco: Node,
	inv: Node,
	survivor_away: bool = false,
	pending_radio: bool = false,
	day_night: Node = null
) -> Dictionary:
	if survivor == null or loco == null or inv == null:
		return {"valid": false, "reason": "System unavailable", "warning": ""}
	if _is_simulating:
		return {"valid": false, "reason": tr("NIGHT_WARN_ALREADY_RESTED"), "needs_stop": false, "warning": ""}
	if survivor_away:
		return {"valid": false, "reason": tr("NIGHT_WARN_AWAY"), "needs_stop": false, "warning": ""}
	if pending_radio:
		return {"valid": false, "reason": tr("NIGHT_WARN_PENDING_EVENT"), "needs_stop": false, "warning": ""}

	if day_night != null:
		var target_day: int = int(day_night.get_overnight_target_day())
		var just_woke_this_morning := (int(day_night.current_day) == _last_completed_morning_day and float(day_night.current_hour) < 7.0)
		if target_day <= _last_completed_morning_day or just_woke_this_morning:
			return {"valid": false, "reason": tr("NIGHT_WARN_ALREADY_RESTED"), "needs_stop": false, "warning": ""}
		if int(day_night.current_day) >= int(day_night.TARGET_SURVIVAL_DAYS) and float(day_night.current_hour) >= float(day_night.MORNING_HOUR):
			return {"valid": false, "reason": tr("NIGHT_WARN_CAMPAIGN_LIMIT"), "needs_stop": false, "warning": ""}

	var is_moving: bool = loco.is_moving() if loco.has_method("is_moving") else (float(loco.current_speed_mps) > 0.35)
	var warning := ""
	if float(survivor.energy) < 30.0 and role != "sleep" and role != "rest_heal":
		warning = tr("NIGHT_WARN_EXHAUSTED")

	match role:
		"sleep", "rest_heal":
			if is_moving:
				return {
					"valid": false,
					"reason": tr("NIGHT_WARN_MOVING_SLEEP"),
					"needs_stop": true,
					"warning": warning,
				}
			return {"valid": true, "reason": "", "needs_stop": false, "warning": ""}
		"guard":
			return {"valid": true, "reason": "", "needs_stop": false, "warning": warning}
		"drive":
			if float(loco.fuel_liters) < 25.0:
				return {
					"valid": false,
					"reason": tr("NIGHT_WARN_NO_FUEL_DRIVE"),
					"needs_stop": false,
					"warning": warning,
				}
			if float(loco.engine_condition) < 15.0:
				return {
					"valid": false,
					"reason": tr("LOCO_WARN_BREAKDOWN"),
					"needs_stop": false,
					"warning": warning,
				}
			return {"valid": true, "reason": "", "needs_stop": false, "warning": warning}
		"repair":
			if int(inv.get_total_qty("mechanical_parts")) < 1:
				return {
					"valid": false,
					"reason": tr("NIGHT_WARN_NO_PARTS_REPAIR"),
					"needs_stop": false,
					"warning": warning,
				}
			return {"valid": true, "reason": "", "needs_stop": false, "warning": warning}
	return {"valid": false, "reason": "Invalid role", "needs_stop": false, "warning": ""}


func simulate_night(
	role: String,
	survivor: CharacterBody3D,
	day_night: Node,
	loco: Node,
	inv: Node,
	is_raining: bool,
	survivor_away: bool = false,
	pending_radio: bool = false,
	network_mgr: Node = null
) -> Dictionary:
	if _is_simulating:
		return {"ok": false, "reason": tr("NIGHT_WARN_ALREADY_RESTED")}

	var check := validate_assignment(role, survivor, loco, inv, survivor_away, pending_radio, day_night)
	if not bool(check.get("valid", false)):
		return {"ok": false, "reason": str(check.get("reason", ""))}

	var target_morning_day: int = int(day_night.get_overnight_target_day())
	if target_morning_day <= _last_completed_morning_day:
		return {"ok": false, "reason": tr("NIGHT_WARN_ALREADY_RESTED")}

	_is_simulating = true
	var start_day := int(day_night.current_day)
	var start_hour := float(day_night.current_hour)
	var overnight_hours: float = float(day_night.get_overnight_duration_hours())

	# Snapshot exact pre-overnight state for verified resource accounting
	var food_before := int(inv.get_total_qty("cooked_meal")) + int(inv.get_total_qty("canned_ration"))
	var water_before := int(inv.get_total_qty("clean_water_bottle"))
	var parts_before := int(inv.get_total_qty("mechanical_parts"))
	var fuel_before := float(loco.fuel_liters)
	var eng_before := float(loco.engine_condition)

	var prof: Resource = survivor.profile
	var sname := str(prof.short_name) if prof != null else "Survivor"
	var lines: Array[String] = []
	var dist_added := 0.0
	var fuel_used := 0.0
	var parts_used := 0

	survivor.cancel_current_action(false)

	match role:
		"sleep":
			loco.request_station_stop()
			loco.current_speed_kmh = 0.0
			loco.current_speed_mps = 0.0
			loco.target_speed_kmh = 0.0
			loco.target_speed_mps = 0.0
			loco.throttle_notch = 0
			# Also account for legitimate idling fuel if player left engine running while sleeping
			if bool(loco.engine_started) and float(loco.fuel_liters) > 0.0:
				var idle_burn := minf(float(loco.fuel_liters), 2.8 * minf(overnight_hours, 8.0))
				loco.fuel_liters = maxf(0.0, float(loco.fuel_liters) - idle_burn)
				fuel_used = idle_burn
				if float(loco.fuel_liters) <= 0.05:
					loco.engine_started = false
			if survivor.has_method("apply_bed_rest_recovery"):
				survivor.apply_bed_rest_recovery(48.0, 10.0, 18.0)
			else:
				survivor.apply_stat_delta({"energy": 48.0, "morale": 10.0, "temp_boost": 0.3})
			lines.append(tr("MORNING_SUMMARY_SLEEP") % sname)
			if fuel_used > 0.5:
				lines.append(tr("MORNING_IDLE_FUEL_USED") % fuel_used)
		"guard":
			if bool(loco.engine_started) and float(loco.fuel_liters) > 0.0:
				var idle_burn := minf(float(loco.fuel_liters), 2.8 * minf(overnight_hours, 8.0))
				loco.fuel_liters = maxf(0.0, float(loco.fuel_liters) - idle_burn)
				fuel_used = idle_burn
			survivor.apply_stat_delta({"energy": -22.0, "morale": -5.0, "temp_boost": -0.25 if is_raining else 0.0})
			lines.append(tr("MORNING_SUMMARY_GUARD") % sname)
			if fuel_used > 0.5:
				lines.append(tr("MORNING_IDLE_FUEL_USED") % fuel_used)
		"drive":
			var dist_before := float(loco.total_distance_traveled_km)
			if loco.has_active_route():
				loco.depart_route(true)
				for _i in range(20):
					if not loco.has_active_route() or loco.fuel_liters <= 0.1 or loco.engine_condition < 15.0:
						break
					loco.step_travel(0.25, 0.10, prof, network_mgr)
				dist_added = maxf(0.0, float(loco.total_distance_traveled_km) - dist_before)
				fuel_used = maxf(0.0, fuel_before - float(loco.fuel_liters))
			else:
				var eff := clampf(float(loco.engine_condition) / 100.0, 0.55, 1.0)
				fuel_used = clampf(24.0 / eff, 18.0, float(loco.fuel_liters))
				dist_added = 18.0 * eff
				loco.fuel_liters = maxf(0.0, float(loco.fuel_liters) - fuel_used)
				loco.engine_condition = maxf(10.0, float(loco.engine_condition) - 3.5)
				loco.electrical_health = maxf(15.0, float(loco.electrical_health) - 2.0)
				loco.total_distance_traveled_km += dist_added
			total_distance_km += dist_added
			survivor.apply_stat_delta({"energy": -26.0, "morale": 4.0})
			lines.append(tr("MORNING_SUMMARY_DRIVE") % [sname, dist_added, fuel_used])
		"repair":
			if inv.consume_any("mechanical_parts", 1):
				parts_used = 1
				var mech_bonus := 26.0 if (prof != null and int(prof.skill_mechanics) >= 80) else 16.0
				loco.repair_engine(mech_bonus)
				loco.stabilize_electrical(14.0)
				survivor.apply_stat_delta({"energy": -20.0, "morale": 5.0})
				lines.append(tr("MORNING_SUMMARY_REPAIR") % [sname, float(loco.engine_condition)])
		"rest_heal":
			loco.request_station_stop()
			loco.current_speed_kmh = 0.0
			loco.current_speed_mps = 0.0
			loco.target_speed_kmh = 0.0
			loco.target_speed_mps = 0.0
			loco.throttle_notch = 0
			if survivor.has_method("apply_bed_rest_recovery"):
				survivor.apply_bed_rest_recovery(38.0, 8.0, 22.0)
			else:
				survivor.apply_stat_delta({"energy": 38.0, "morale": 8.0, "temp_boost": 0.4})
			lines.append("%s: %s" % [sname, tr("NIGHT_ROLE_REST_HEAL")])

	# Single deterministic overnight food & water consumption
	var food_used := 0
	var food_item_id := ""
	if inv.consume_any("cooked_meal", 1):
		survivor.apply_stat_delta({"satiety": 16.0})
		food_used = 1
		food_item_id = "cooked_meal"
	elif inv.consume_any("canned_ration", 1):
		survivor.apply_stat_delta({"satiety": 8.0})
		food_used = 1
		food_item_id = "canned_ration"
	else:
		survivor.apply_stat_delta({"satiety": -22.0, "health": -5.0, "morale": -8.0})
		lines.append(tr("MORNING_NO_FOOD"))

	var water_used := 0
	if inv.consume_any("clean_water_bottle", 1):
		survivor.apply_stat_delta({"hydration": 18.0})
		water_used = 1
	else:
		survivor.apply_stat_delta({"hydration": -24.0, "health": -6.0, "morale": -7.0})
		lines.append(tr("MORNING_NO_WATER"))

	if food_used > 0 and water_used > 0:
		lines.append(tr("MORNING_FOOD_USED"))
	elif food_used > 0:
		lines.append(tr("MORNING_ONLY_FOOD_USED"))
	elif water_used > 0:
		lines.append(tr("MORNING_ONLY_WATER_USED"))

	# Advance authoritative calendar to intended target morning (06:30) EXACTLY ONCE
	var new_day: int = int(day_night.advance_to_next_morning(false))
	_last_completed_morning_day = new_day
	_is_simulating = false

	var food_after := int(inv.get_total_qty("cooked_meal")) + int(inv.get_total_qty("canned_ration"))
	var water_after := int(inv.get_total_qty("clean_water_bottle"))
	var parts_after := int(inv.get_total_qty("mechanical_parts"))

	var out_rep := {
		"ok": true,
		"from_day": start_day,
		"from_hour": start_hour,
		"new_day": new_day,
		"role": role,
		"overnight_hours": overnight_hours,
		"distance_km": dist_added,
		"total_distance_km": total_distance_km,
		"fuel_used": fuel_before - float(loco.fuel_liters),
		"engine_delta": float(loco.engine_condition) - eng_before,
		"food_used": food_before - food_after,
		"food_item_id": food_item_id,
		"water_used": water_before - water_after,
		"parts_used": parts_before - parts_after,
		"lines": lines,
		"condition": survivor.get_condition_summary(),
	}
	last_report = out_rep
	return out_rep


func simulate_party_night(
	role_map: Dictionary,
	party_mgr: Node,
	day_night: Node,
	loco: Node,
	inv: Node,
	is_raining: bool,
	survivor_away: bool = false,
	pending_radio: bool = false,
	network_mgr: Node = null
) -> Dictionary:
	if party_mgr == null:
		return {"ok": false, "reason": "No party"}
	var living: Array = party_mgr.get_living_survivors()
	if living.is_empty():
		return {"ok": false, "reason": "No living crew"}
	if living.size() == 1:
		var only_s: CharacterBody3D = living[0]
		var pid0 := str(only_s.profile.id)
		var r0 := str(role_map.get(pid0, "sleep"))
		return simulate_night(r0, only_s, day_night, loco, inv, is_raining, survivor_away, pending_radio, network_mgr)

	# Multi-survivor (2..4 crew) overnight simulation with individual roles!
	var primary: CharacterBody3D = party_mgr.get_selected_survivor()
	if primary == null:
		primary = living[0]
	var primary_id := str(primary.profile.id)
	var primary_role := str(role_map.get(primary_id, "sleep"))

	# Validate each member's role (only 1 driver allowed; if no driver, sleeping stops train)
	var any_driver := false
	for s in living:
		var r := str(role_map.get(str(s.profile.id), "sleep"))
		if r == "drive":
			any_driver = true
	for s in living:
		var pid := str(s.profile.id)
		var r := str(role_map.get(pid, "sleep"))
		var chk_role := "guard" if (any_driver and (r == "sleep" or r == "rest_heal")) else r
		var v := validate_assignment(chk_role, s, loco, inv, survivor_away, pending_radio, day_night)
		if not bool(v.get("valid", false)):
			return {"ok": false, "reason": "%s: %s" % [str(s.profile.short_name), str(v.get("reason", ""))]}

	# Run base authoritative simulation on primary survivor (advances clock once & snapshots resources)
	var food_pre := int(inv.get_total_qty("cooked_meal")) + int(inv.get_total_qty("canned_ration"))
	var water_pre := int(inv.get_total_qty("clean_water_bottle"))
	var parts_pre := int(inv.get_total_qty("mechanical_parts"))

	var base_rep := simulate_night(primary_role, primary, day_night, loco, inv, is_raining, survivor_away, pending_radio, network_mgr)
	if not bool(base_rep.get("ok", false)):
		return base_rep

	var lines: Array = (base_rep.get("lines", []) as Array).duplicate()
	var guards_count := 1 if primary_role == "guard" else 0

	# Apply individual overnight roles & rations to all OTHER living crew members
	for s in living:
		var pid := str(s.profile.id)
		if pid == primary_id or s.is_away():
			continue
		s.cancel_current_action(false)
		var sname := str(s.profile.short_name)
		var r := str(role_map.get(pid, "sleep"))
		match r:
			"sleep":
				if s.has_method("apply_bed_rest_recovery"):
					s.apply_bed_rest_recovery(48.0, 10.0, 18.0)
				else:
					s.apply_stat_delta({"energy": 48.0, "morale": 10.0, "temp_boost": 0.3})
				lines.append(tr("MORNING_SUMMARY_SLEEP") % sname)
			"guard":
				guards_count += 1
				var guard_drain := -16.0 if float(s.profile.combat_defense_bonus) >= 0.3 else -22.0
				s.apply_stat_delta({"energy": guard_drain, "morale": -3.0})
				lines.append(tr("MORNING_SUMMARY_GUARD") % sname)
			"repair":
				if inv.consume_any("mechanical_parts", 1):
					var m_gain := 24.0 if int(s.profile.skill_mechanics) >= 80 else 15.0
					loco.repair_engine(m_gain)
					loco.stabilize_electrical(12.0)
					s.apply_stat_delta({"energy": -20.0, "morale": 5.0})
					lines.append(tr("MORNING_SUMMARY_REPAIR") % [sname, float(loco.engine_condition)])
				else:
					s.apply_stat_delta({"energy": 28.0, "morale": 4.0})
			"rest_heal":
				if s.has_method("apply_bed_rest_recovery"):
					s.apply_bed_rest_recovery(38.0, 8.0, 22.0)
				else:
					s.apply_stat_delta({"energy": 38.0, "morale": 8.0, "temp_boost": 0.4})
				lines.append("%s: %s" % [sname, tr("NIGHT_ROLE_REST_HEAL")])
			"drive":
				s.apply_stat_delta({"energy": -24.0, "morale": 4.0})

		if inv.consume_any("cooked_meal", 1):
			s.apply_stat_delta({"satiety": 16.0})
		elif inv.consume_any("canned_ration", 1):
			s.apply_stat_delta({"satiety": 8.0})
		else:
			s.apply_stat_delta({"satiety": -22.0, "health": -5.0, "morale": -8.0})

		if inv.consume_any("clean_water_bottle", 1):
			s.apply_stat_delta({"hydration": 18.0})
		else:
			s.apply_stat_delta({"hydration": -24.0, "health": -6.0, "morale": -7.0})
		s.check_vital_death(float(base_rep.get("overnight_hours", 7.0)))

	primary.check_vital_death(float(base_rep.get("overnight_hours", 7.0)))
	var food_post := int(inv.get_total_qty("cooked_meal")) + int(inv.get_total_qty("canned_ration"))
	var water_post := int(inv.get_total_qty("clean_water_bottle"))
	var parts_post := int(inv.get_total_qty("mechanical_parts"))

	base_rep["food_used"] = food_pre - food_post
	base_rep["water_used"] = water_pre - water_post
	base_rep["parts_used"] = parts_pre - parts_post
	base_rep["guards_count"] = guards_count
	base_rep["role_map"] = role_map.duplicate()
	base_rep["lines"] = lines
	last_report = base_rep
	return base_rep


func export_save_data() -> Dictionary:
	return {
		"total_distance_km": total_distance_km,
		"last_completed_morning_day": _last_completed_morning_day,
	}


func import_save_data(data: Dictionary) -> void:
	reset_for_new_game()
	if data.is_empty():
		return
	total_distance_km = maxf(0.0, float(data.get("total_distance_km", 0.0)))
	if data.has("last_completed_morning_day"):
		_last_completed_morning_day = maxi(0, int(data.get("last_completed_morning_day", 0)))
	elif data.has("last_simulated_day"):
		var legacy_d := int(data.get("last_simulated_day", -1))
		_last_completed_morning_day = (legacy_d + 1) if legacy_d >= 1 else 0
