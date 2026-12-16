extends Node

# Contextual 13-Step Opening Journey Tutorial Tracker for DEAD EXPRESS V0.5.0.
# Advances ONLY when actual requirements are satisfied, preserves progress across
# days and saves, and migrates v0.4.3 completed objectives cleanly.

signal objectives_changed(current_text: String)

const STEPS: Array[Dictionary] = [
	{"id": "inspect_supplies", "tr_key": "OBJ_INSPECT_SUPPLIES"},
	{"id": "listen_radio", "tr_key": "OBJ_LISTEN_RADIO"},
	{"id": "inspect_locomotive", "tr_key": "OBJ_INSPECT_LOCO"},
	{"id": "inspect_engine_fuel", "tr_key": "OBJ_ENGINE_FUEL"},
	{"id": "open_railway_map", "tr_key": "OBJ_OPEN_MAP"},
	{"id": "select_first_station", "tr_key": "OBJ_SELECT_STATION"},
	{"id": "start_journey", "tr_key": "OBJ_START_JOURNEY"},
	{"id": "arrive_station", "tr_key": "OBJ_ARRIVE_STATION"},
	{"id": "prepare_expedition", "tr_key": "OBJ_PREPARE_EXP"},
	{"id": "respond_radio_event", "tr_key": "OBJ_RESPOND_RADIO"},
	{"id": "return_to_train", "tr_key": "OBJ_RETURN_TRAIN"},
	{"id": "review_supplies", "tr_key": "OBJ_REVIEW_SUPPLIES"},
	{"id": "select_next_destination", "tr_key": "OBJ_NEXT_DEST"},
]

var completed: Dictionary = {}


func reset() -> void:
	completed.clear()
	objectives_changed.emit(get_current_objective_text())


func complete_step(step_id: String) -> bool:
	var mapped := step_id
	match step_id:
		"inspect_train", "check_food_water":
			mapped = "inspect_supplies"
		"inspect_engine_electrical", "check_fuel", "check_engine_fuel":
			mapped = "inspect_engine_fuel"
		"start_train":
			mapped = "start_journey"
	if completed.has(mapped):
		return false
	completed[mapped] = true
	objectives_changed.emit(get_current_objective_text())
	return true


func is_completed(step_id: String) -> bool:
	match step_id:
		"inspect_train", "check_food_water":
			return completed.has("inspect_supplies")
		"inspect_engine_electrical", "check_fuel", "check_engine_fuel":
			return completed.has("inspect_engine_fuel")
		"start_train":
			return completed.has("start_journey")
	return completed.has(step_id)


func get_completed_count() -> int:
	var count := 0
	for step in STEPS:
		if completed.has(step["id"]):
			count += 1
	return count


func get_current_objective_text() -> String:
	for step in STEPS:
		if not completed.has(step["id"]):
			return tr("OBJ_FMT") % [get_completed_count() + 1, STEPS.size(), tr(str(step["tr_key"]))]
	return tr("OBJ_100_DAYS")


func format_with_city_status(city_mgr: Node, network: Node, loco: Node, inv: Node = null, scav_mgr: Node = null) -> String:
	var base_txt := get_current_objective_text()
	if city_mgr == null or network == null:
		return base_txt
	var cid := str(network.current_location_id)
	var cname: String = city_mgr.get_city_name(cid, network)
	var counts: Dictionary = city_mgr.get_districts_cleared_counts(cid)
	var gate: Dictionary = city_mgr.get_hud_departure_readiness(cid, network, loco, inv, scav_mgr)
	var ready_txt := tr(str(gate.get("status_key", "CITY_READY_YES")))
	return "%s\n%s" % [
		base_txt,
		tr("OBJ_CITY_STATUS_FMT") % [cname, int(counts["cleared"]), int(counts["total"]), ready_txt],
	]


func export_save_data() -> Dictionary:
	return completed.duplicate(true)


func import_save_data(data: Dictionary) -> void:
	completed = data.duplicate(true) if typeof(data) == TYPE_DICTIONARY else {}
	# Seamless v0.4.3 -> v0.5.0 objective migration
	if completed.has("inspect_train") or completed.has("check_food_water"):
		completed["inspect_supplies"] = true
	if completed.has("inspect_engine_electrical") or completed.has("check_fuel") or completed.has("check_engine_fuel"):
		completed["inspect_engine_fuel"] = true
	if completed.has("start_train"):
		completed["start_journey"] = true
	objectives_changed.emit(get_current_objective_text())
