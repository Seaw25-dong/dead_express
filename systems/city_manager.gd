extends Node

# V0.6.1 City-by-City Base Loop & Departure Gate Manager.
# Tracks persistent District depletion (loot_remaining_pct 0..100% -> CLEARED),
# locked containers, dark interiors, zombie presence, and City-specific rail blockers,
# and enforces City Departure Gate requirements (route fuel, Engine >= 40%, blocker cleared).

signal city_state_changed(city_id: String)
signal district_updated(city_id: String, district_id: String)
signal city_blocker_cleared(city_id: String, blocker_id: String)

const CityData := preload("res://data/city_districts_data.gd")
const BalanceScript := preload("res://data/journey_balance.gd")
const ItemDB := preload("res://data/item_database.gd")

const MIN_DEPARTURE_ENGINE_CONDITION := 40.0

var cities_state: Dictionary = {}  # city_id -> {blocker_cleared: bool, districts: {dist_id: {...}}}


func _ready() -> void:
	reset_for_new_game()


func reset_for_new_game() -> void:
	cities_state.clear()
	for cid in CityData.CITIES.keys():
		var cdef: Dictionary = CityData.CITIES[cid]
		var blocker: Dictionary = cdef.get("blocker", {})
		var dist_map: Dictionary = {}
		for ddef in cdef.get("districts", []):
			var did := str(ddef["id"])
			dist_map[did] = {
				"loot_remaining_pct": 100.0,
				"locked_containers": int(ddef.get("locked_containers", 1)),
				"zombie_presence": float(ddef.get("zombie_presence", 30.0)),
				"visits": 0,
				"rooms_looted_total": 0,
				"trader_discovered": false,
				"recruit_checked": false,
			}
		cities_state[str(cid)] = {
			"blocker_cleared": blocker.is_empty(),
			"districts": dist_map,
		}


func _ensure_city_initialized(city_id: String) -> void:
	if cities_state.is_empty():
		reset_for_new_game()
	if not cities_state.has(city_id) and CityData.CITIES.has(city_id):
		var cdef: Dictionary = CityData.CITIES[city_id]
		var blocker: Dictionary = cdef.get("blocker", {})
		var dist_map: Dictionary = {}
		for ddef in cdef.get("districts", []):
			var did := str(ddef["id"])
			dist_map[did] = {
				"loot_remaining_pct": 100.0,
				"locked_containers": int(ddef.get("locked_containers", 1)),
				"zombie_presence": float(ddef.get("zombie_presence", 30.0)),
				"visits": 0,
				"rooms_looted_total": 0,
				"trader_discovered": false,
				"recruit_checked": false,
			}
		cities_state[city_id] = {
			"blocker_cleared": blocker.is_empty(),
			"districts": dist_map,
		}


func get_city_def(city_id: String) -> Dictionary:
	return CityData.get_city_def(city_id)


func get_city_name(city_id: String, network: Node = null) -> String:
	var cdef: Dictionary = CityData.CITIES.get(city_id, {})
	if not cdef.is_empty():
		var is_vi := TranslationServer.get_locale().begins_with("vi")
		return str(cdef.get("name_vi" if is_vi else "name_en", city_id))
	if network != null and network.has_method("get_location_name"):
		return str(network.get_location_name(city_id))
	return city_id


func get_city_districts(city_id: String) -> Array[Dictionary]:
	_ensure_city_initialized(city_id)
	var cdef: Dictionary = get_city_def(city_id)
	var cstate: Dictionary = cities_state.get(city_id, {})
	var dstates: Dictionary = cstate.get("districts", {})
	var is_vi := TranslationServer.get_locale().begins_with("vi")
	var out: Array[Dictionary] = []
	for ddef in cdef.get("districts", []):
		var did := str(ddef["id"])
		var st: Dictionary = dstates.get(did, {})
		var merged := (ddef as Dictionary).duplicate(true)
		var rem_pct := clampf(float(st.get("loot_remaining_pct", 100.0)), 0.0, 100.0)
		merged["city_id"] = city_id
		merged["name"] = str(ddef.get("name_vi" if is_vi else "name_en", did))
		merged["description"] = str(ddef.get("desc_vi" if is_vi else "desc_en", ""))
		merged["loot_remaining_pct"] = rem_pct
		merged["is_cleared"] = (rem_pct <= 0.05)
		merged["locked_containers"] = maxi(0, int(st.get("locked_containers", ddef.get("locked_containers", 0))))
		merged["zombie_presence"] = clampf(float(st.get("zombie_presence", ddef.get("zombie_presence", 30.0))), 0.0, 100.0)
		merged["visits"] = int(st.get("visits", 0))
		merged["trader_discovered"] = bool(st.get("trader_discovered", false))
		out.append(merged)
	return out


func get_district(city_id: String, district_id: String) -> Dictionary:
	for d in get_city_districts(city_id):
		if str(d["id"]) == district_id:
			return d
	var all_d := get_city_districts(city_id)
	return all_d[0] if not all_d.is_empty() else {}


func get_district_name(city_id: String, district_id: String) -> String:
	var d := get_district(city_id, district_id)
	return str(d.get("name", district_id))


func is_district_cleared(city_id: String, district_id: String) -> bool:
	var d := get_district(city_id, district_id)
	return bool(d.get("is_cleared", false))


func get_districts_cleared_counts(city_id: String) -> Dictionary:
	var dists := get_city_districts(city_id)
	var cleared := 0
	for d in dists:
		if bool(d.get("is_cleared", false)):
			cleared += 1
	return {
		"cleared": cleared,
		"total": dists.size(),
	}


func apply_district_expedition_result(
	city_id: String,
	district_id: String,
	depletion_pct_delta: float,
	locks_opened: int = 0,
	zombie_delta: float = 0.0,
	found_blocker_key: bool = false,
	found_trader: bool = false,
	network: Node = null
) -> Dictionary:
	_ensure_city_initialized(city_id)
	if not cities_state.has(city_id):
		return {}
	var dstates: Dictionary = cities_state[city_id]["districts"]
	if not dstates.has(district_id):
		return {}
	var st: Dictionary = dstates[district_id]
	var prev_pct := float(st.get("loot_remaining_pct", 100.0))
	var next_pct := clampf(prev_pct - maxf(0.0, depletion_pct_delta), 0.0, 100.0)
	if next_pct <= 4.0:
		next_pct = 0.0
	st["loot_remaining_pct"] = next_pct
	st["locked_containers"] = maxi(0, int(st.get("locked_containers", 0)) - maxi(0, locks_opened))
	st["zombie_presence"] = clampf(float(st.get("zombie_presence", 30.0)) + zombie_delta, 5.0, 100.0)
	st["visits"] = int(st.get("visits", 0)) + 1
	if found_trader:
		st["trader_discovered"] = true

	var blocker_now_cleared := false
	if found_blocker_key and not is_city_blocker_cleared(city_id):
		blocker_now_cleared = clear_city_blocker(city_id, network)

	district_updated.emit(city_id, district_id)
	city_state_changed.emit(city_id)
	return {
		"previous_pct": prev_pct,
		"loot_remaining_pct": next_pct,
		"is_cleared": next_pct <= 0.05,
		"blocker_cleared_now": blocker_now_cleared,
	}


func has_city_blocker(city_id: String) -> bool:
	var cdef: Dictionary = get_city_def(city_id)
	var b: Dictionary = cdef.get("blocker", {})
	return not b.is_empty()


func is_city_blocker_cleared(city_id: String) -> bool:
	_ensure_city_initialized(city_id)
	if not has_city_blocker(city_id):
		return true
	return bool(cities_state.get(city_id, {}).get("blocker_cleared", true))


func get_city_blocker_info(city_id: String) -> Dictionary:
	var cdef: Dictionary = get_city_def(city_id)
	var b: Dictionary = cdef.get("blocker", {})
	if b.is_empty():
		return {"has_blocker": false, "cleared": true}
	var is_vi := TranslationServer.get_locale().begins_with("vi")
	var key_did := str(b.get("key_district_id", ""))
	return {
		"has_blocker": true,
		"cleared": is_city_blocker_cleared(city_id),
		"id": str(b.get("id", "")),
		"name": str(b.get("name_vi" if is_vi else "name_en", "")),
		"description": str(b.get("desc_vi" if is_vi else "desc_en", "")),
		"key_district_id": key_did,
		"key_district_name": get_district_name(city_id, key_did) if key_did != "" else "",
		"clear_cost": (b.get("clear_cost", {}) as Dictionary).duplicate(),
	}


func clear_city_blocker(city_id: String, network: Node = null) -> bool:
	_ensure_city_initialized(city_id)
	if not cities_state.has(city_id):
		return false
	var was_cleared := bool(cities_state[city_id].get("blocker_cleared", true))
	cities_state[city_id]["blocker_cleared"] = true
	var cdef: Dictionary = get_city_def(city_id)
	var b: Dictionary = cdef.get("blocker", {})
	var unb: Array = b.get("unblocks_edge", [])
	if network != null and unb.size() == 2 and network.has_method("set_edge_blocked"):
		network.set_edge_blocked(str(unb[0]), str(unb[1]), false)
	if not was_cleared:
		city_blocker_cleared.emit(city_id, str(b.get("id", "")))
		city_state_changed.emit(city_id)
	return true


func try_clear_city_blocker_with_supplies(city_id: String, inv: Node, network: Node = null) -> Dictionary:
	if is_city_blocker_cleared(city_id):
		return {"ok": true, "already_cleared": true}
	if inv == null:
		return {"ok": false, "reason": tr("CITY_ERR_BLOCKER_SUPPLIES")}
	var info := get_city_blocker_info(city_id)
	var cost: Dictionary = info.get("clear_cost", {})
	var has_crowbar: bool = (int(inv.get_total_qty("crowbar")) > 0)
	for iid in cost.keys():
		var need := int(cost[iid])
		if has_crowbar and str(iid) == "scrap_materials":
			need = maxi(0, need - 1)
		if int(inv.get_total_qty(str(iid))) < need:
			return {"ok": false, "reason": tr("CITY_ERR_BLOCKER_SUPPLIES")}
	for iid in cost.keys():
		var need := int(cost[iid])
		if has_crowbar and str(iid) == "scrap_materials":
			need = maxi(0, need - 1)
		if need > 0:
			inv.consume_any(str(iid), need)
	clear_city_blocker(city_id, network)
	return {"ok": true, "blocker_name": str(info.get("name", ""))}


func evaluate_departure_gate(
	current_city_id: String,
	target_city_id: String,
	network: Node,
	loco: Node,
	inv: Node = null,
	scav_mgr: Node = null,
	mech_skill: int = 50
) -> Dictionary:
	var eng_cond: float = float(loco.engine_condition) if loco != null else 100.0
	var cur_fuel: float = float(loco.fuel_liters) if loco != null else 0.0
	var tier_id: String = str(loco.speed_tier) if loco != null else "normal"
	var jerrycans: int = int(inv.get_total_qty("diesel_jerrycan")) if inv != null else 0
	var exp_clear: bool = (scav_mgr == null or not bool(scav_mgr.is_expedition_active()))
	var engine_ok: bool = (eng_cond >= MIN_DEPARTURE_ENGINE_CONDITION - 0.01)
	var blocker_ok: bool = is_city_blocker_cleared(current_city_id)
	var b_info := get_city_blocker_info(current_city_id)
	var b_name := str(b_info.get("name", ""))

	var route: Dictionary = {}
	var dist_km := 0.0
	if loco != null and loco.has_active_route() and (target_city_id == "" or target_city_id == str(loco.selected_destination_id)):
		target_city_id = str(loco.selected_destination_id)
		dist_km = float(loco.get_remaining_route_km())
		route = {"valid": true, "total_distance_km": dist_km, "segments": loco.active_segments, "path": loco.active_route_path}
	elif network != null and target_city_id != "" and target_city_id != current_city_id:
		route = network.find_route(current_city_id, target_city_id, true)
		if bool(route.get("valid", false)):
			dist_km = float(route.get("total_distance_km", 0.0))

	var req_fuel := BalanceScript.estimate_fuel_for_distance(dist_km, tier_id, maxf(eng_cond, 40.0), mech_skill) if dist_km > 0.0 else 15.0
	var fuel_ok: bool = (cur_fuel + 0.05 >= req_fuel) and cur_fuel > 0.5

	var ok := true
	var reason := ""
	if not exp_clear:
		ok = false
		reason = tr("LOCO_ERR_SURVIVOR_AWAY")
	elif target_city_id == "" or target_city_id == current_city_id or not bool(route.get("valid", false)):
		ok = false
		reason = tr("MAP_ROUTE_BLOCKED") if str(route.get("reason", "")) == "blocked" else tr("LOCO_ERR_NO_DEST")
	elif not blocker_ok:
		ok = false
		reason = tr("CITY_ERR_BLOCKER_FMT") % b_name
	elif not engine_ok:
		ok = false
		reason = tr("CITY_ERR_ENGINE_GATE_FMT") % [eng_cond, MIN_DEPARTURE_ENGINE_CONDITION]
	elif not fuel_ok:
		ok = false
		reason = tr("CITY_ERR_FUEL_GATE_FMT") % [cur_fuel, req_fuel]

	return {
		"ok": ok,
		"reason": reason,
		"current_city_id": current_city_id,
		"target_city_id": target_city_id,
		"route": route,
		"distance_km": dist_km,
		"required_fuel_l": req_fuel,
		"current_fuel_l": cur_fuel,
		"fuel_ok": fuel_ok,
		"jerrycans_in_storage": jerrycans,
		"engine_condition": eng_cond,
		"min_engine_condition": MIN_DEPARTURE_ENGINE_CONDITION,
		"engine_ok": engine_ok,
		"blocker_ok": blocker_ok,
		"blocker_name": b_name,
		"expedition_clear": exp_clear,
	}


func get_hud_departure_readiness(
	current_city_id: String,
	network: Node,
	loco: Node,
	inv: Node = null,
	scav_mgr: Node = null,
	mech_skill: int = 50
) -> Dictionary:
	var target_id := ""
	if loco != null and str(loco.selected_destination_id) != "":
		target_id = str(loco.selected_destination_id)
	elif network != null:
		# Find nearest reachable neighbor city so HUD readiness always shows realistic minimum route fuel!
		var best_km := 1e9
		var adjs: Array = network.adjacency.get(current_city_id, [])
		for a in adjs:
			var to_id := str(a.get("to", ""))
			if to_id != "" and not network.is_edge_blocked(current_city_id, to_id):
				var d := float(a.get("distance_km", 20.0))
				if d < best_km:
					best_km = d
					target_id = to_id
	var gate := evaluate_departure_gate(current_city_id, target_id, network, loco, inv, scav_mgr, mech_skill)
	var status_key := "CITY_READY_YES"
	if not bool(gate["expedition_clear"]):
		status_key = "CITY_READY_TEAM_OUT"
	elif not bool(gate["blocker_ok"]):
		status_key = "CITY_READY_BLOCKED"
	elif not bool(gate["engine_ok"]):
		status_key = "CITY_READY_ENGINE_LOW"
	elif not bool(gate["fuel_ok"]):
		status_key = "CITY_READY_FUEL_LOW"
	gate["status_key"] = status_key
	gate["ready_for_next_city"] = bool(gate["blocker_ok"]) and bool(gate["engine_ok"]) and bool(gate["fuel_ok"]) and bool(gate["expedition_clear"])
	return gate


func export_save_data() -> Dictionary:
	return {
		"cities_state": cities_state.duplicate(true),
	}


func import_save_data(data: Dictionary, legacy_network: Node = null) -> void:
	reset_for_new_game()
	if not data.is_empty() and typeof(data.get("cities_state")) == TYPE_DICTIONARY:
		var saved_cities: Dictionary = data["cities_state"]
		for cid in saved_cities.keys():
			var sc := str(cid)
			_ensure_city_initialized(sc)
			if not cities_state.has(sc):
				continue
			var src_c: Dictionary = saved_cities[cid]
			if src_c.has("blocker_cleared"):
				cities_state[sc]["blocker_cleared"] = bool(src_c["blocker_cleared"])
			if typeof(src_c.get("districts")) == TYPE_DICTIONARY:
				var src_d: Dictionary = src_c["districts"]
				var dst_d: Dictionary = cities_state[sc]["districts"]
				for did in src_d.keys():
					var sd := str(did)
					if dst_d.has(sd) and typeof(src_d[did]) == TYPE_DICTIONARY:
						(dst_d[sd] as Dictionary).merge(src_d[did], true)
		return

	# Legacy save migration (v3..v7 -> v8): map legacy railway_network area search counts into District loot_remaining_pct!
	if legacy_network != null and typeof(legacy_network.get("location_state")) == TYPE_DICTIONARY:
		for cid in legacy_network.location_state.keys():
			var sc := str(cid)
			_ensure_city_initialized(sc)
			if not cities_state.has(sc):
				continue
			var lstate: Dictionary = legacy_network.location_state[cid]
			var s_cnt: Dictionary = lstate.get("search_count", {})
			var total_prior_searches := 0
			for aid in s_cnt.keys():
				total_prior_searches += int(s_cnt[aid])
			if total_prior_searches > 0:
				var dmap: Dictionary = cities_state[sc]["districts"]
				var dkeys := dmap.keys()
				for i in range(mini(total_prior_searches, dkeys.size())):
					var k := str(dkeys[i])
					dmap[k]["loot_remaining_pct"] = maxf(0.0, float(dmap[k]["loot_remaining_pct"]) - 50.0)
					dmap[k]["visits"] = int(dmap[k]["visits"]) + 1
