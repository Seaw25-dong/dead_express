extends Node

# Versioned persistent local save system with atomic safe writing & migration for DEAD EXPRESS V0.5.3.
# Schema v5 extends v4 with permanent 8-unit mobile base customization:
# custom carriage names, placed/constructed furniture instances (type, level, durability, production timers),
# and camera framing state — while seamlessly migrating v3 (V0.4.x) and v4 (V0.5.0-V0.5.2) saves!

signal state_changed

const SAVE_PATH := "user://dead_express_save.json"
const SAVE_TMP_PATH := "user://dead_express_save.json.tmp"
const QA_SAVE_PATH := "user://dead_express_qa_tmp.json"
const QA_SAVE_TMP_PATH := "user://dead_express_qa_tmp.json.tmp"
const SAVE_SCHEMA_VERSION := 8

var qa_isolated_mode: bool = false

const FutureModules := preload("res://systems/future_modules.gd")
const RosterData := preload("res://data/character_roster_data.gd")

var has_save_file: bool = false
var selected_character_id: String = "tomasz_kowalski"
var unselected_character_id: String = "elena_markovic"

var saved_day: int = 1
var saved_hour: float = 6.5
var saved_survivor: Dictionary = {}
var saved_inventory: Dictionary = {}
var saved_locomotive: Dictionary = {}
var saved_objectives: Dictionary = {}
var saved_dialogue: Dictionary = {}
var saved_journal: Dictionary = {}
var saved_railway_network: Dictionary = {}
var saved_scavenging: Dictionary = {}
var saved_narrative_events: Dictionary = {}
var saved_settlement: Dictionary = {}
var saved_night_cycle: Dictionary = {}
var saved_custom_carriage_names: Dictionary = {}
var saved_construction: Dictionary = {}
var saved_camera_state: Dictionary = {}
var saved_environment_state: Dictionary = {}
var saved_party: Dictionary = {}
var saved_utilities: Dictionary = {}
var saved_trading: Dictionary = {}
var saved_threat: Dictionary = {}
var saved_breach: Dictionary = {}
var saved_endgame: Dictionary = {}
var saved_cities: Dictionary = {}
var saved_large_train_stations: Dictionary = {}
var story_progression: Dictionary = {"intro_completed": false, "act": 1}

var train_cars: Array[Dictionary] = []
var station_schedule: Dictionary = {}
var settlement_tech: Dictionary = {}
var threat_state: Dictionary = {}

var _raw_save: Dictionary = {}


func _ready() -> void:
	_reset_defaults()
	load_game()


func _reset_defaults() -> void:
	selected_character_id = "tomasz_kowalski"
	unselected_character_id = "elena_markovic"
	saved_day = 1
	saved_hour = 6.5
	saved_survivor = {}
	saved_inventory = {}
	saved_locomotive = {}
	saved_objectives = {}
	saved_dialogue = {}
	saved_journal = {}
	saved_railway_network = {}
	saved_scavenging = {}
	saved_narrative_events = {}
	saved_settlement = {}
	saved_night_cycle = {}
	saved_custom_carriage_names = {}
	saved_construction = {}
	saved_camera_state = {}
	saved_environment_state = {}
	saved_party = {}
	saved_utilities = {}
	saved_trading = {}
	saved_threat = {}
	saved_breach = {}
	saved_endgame = {}
	saved_cities = {}
	saved_large_train_stations = {}
	story_progression = {"intro_completed": false, "act": 1}
	train_cars = FutureModules.create_default_train_layout()
	station_schedule = FutureModules.create_default_station_schedule()
	settlement_tech = FutureModules.create_default_tech_and_settlement()
	threat_state = FutureModules.create_default_threat_state()


func _active_save_path() -> String:
	return QA_SAVE_PATH if (qa_isolated_mode and OS.is_debug_build()) else SAVE_PATH


func _active_tmp_path() -> String:
	return QA_SAVE_TMP_PATH if (qa_isolated_mode and OS.is_debug_build()) else SAVE_TMP_PATH


func set_qa_isolated_mode(enabled: bool) -> void:
	qa_isolated_mode = enabled and OS.is_debug_build()


func has_valid_save() -> bool:
	return has_save_file and FileAccess.file_exists(_active_save_path()) and not saved_survivor.is_empty()


func get_save_summary() -> Dictionary:
	var prof := RosterData.get_profile_by_id(selected_character_id)
	var total_min := int(floor(saved_hour * 60.0)) % 1440
	var h24 := total_min / 60
	var m := total_min % 60
	var clock_str := "%02d:%02d" % [h24, m]
	if not TranslationServer.get_locale().begins_with("vi"):
		var suffix := "AM" if h24 < 12 else "PM"
		var h12 := h24 % 12
		if h12 == 0:
			h12 = 12
		clock_str = "%02d:%02d %s" % [h12, m, suffix]
	return {
		"survivor_id": selected_character_id,
		"survivor_name": str(prof.display_name),
		"day": saved_day,
		"clock": clock_str,
		"health": float(saved_survivor.get("health", 100.0)),
		"fuel_liters": float(saved_locomotive.get("fuel_liters", 160.0)),
		"current_location_id": str(saved_railway_network.get("current_location_id", "starting_siding")),
		"app_version": str(_raw_save.get("app_version", "0.5.0")),
		"schema_version": int(_raw_save.get("schema_version", SAVE_SCHEMA_VERSION)),
	}


func clear_save_for_new_game(chosen_char_id: String) -> void:
	_reset_defaults()
	selected_character_id = chosen_char_id
	unselected_character_id = "elena_markovic" if chosen_char_id == "tomasz_kowalski" else "tomasz_kowalski"
	_raw_save = {}
	has_save_file = false
	state_changed.emit()


func save_full_session(
	day: int,
	hour: float,
	char_id: String,
	survivor_data: Dictionary,
	inventory_data: Dictionary,
	loco_data: Dictionary,
	objectives_data: Dictionary,
	dialogue_data: Dictionary,
	journal_data: Dictionary,
	intro_done: bool = true,
	v05_systems: Dictionary = {}
) -> bool:
	selected_character_id = char_id
	unselected_character_id = "elena_markovic" if char_id == "tomasz_kowalski" else "tomasz_kowalski"
	saved_day = day
	saved_hour = hour
	saved_survivor = survivor_data.duplicate(true)
	saved_inventory = inventory_data.duplicate(true)
	saved_locomotive = loco_data.duplicate(true)
	saved_objectives = objectives_data.duplicate(true)
	saved_dialogue = dialogue_data.duplicate(true)
	saved_journal = journal_data.duplicate(true)
	if v05_systems.has("railway_network"):
		saved_railway_network = (v05_systems["railway_network"] as Dictionary).duplicate(true)
	if v05_systems.has("scavenging"):
		saved_scavenging = (v05_systems["scavenging"] as Dictionary).duplicate(true)
	if v05_systems.has("narrative_events"):
		saved_narrative_events = (v05_systems["narrative_events"] as Dictionary).duplicate(true)
	if v05_systems.has("settlement"):
		saved_settlement = (v05_systems["settlement"] as Dictionary).duplicate(true)
	if v05_systems.has("night_cycle"):
		saved_night_cycle = (v05_systems["night_cycle"] as Dictionary).duplicate(true)
	if v05_systems.has("custom_carriage_names"):
		saved_custom_carriage_names = (v05_systems["custom_carriage_names"] as Dictionary).duplicate(true)
	if v05_systems.has("construction"):
		saved_construction = (v05_systems["construction"] as Dictionary).duplicate(true)
	if v05_systems.has("camera_state"):
		saved_camera_state = (v05_systems["camera_state"] as Dictionary).duplicate(true)
	if v05_systems.has("environment_state"):
		saved_environment_state = (v05_systems["environment_state"] as Dictionary).duplicate(true)
	if v05_systems.has("party"):
		saved_party = (v05_systems["party"] as Dictionary).duplicate(true)
	if v05_systems.has("utilities"):
		saved_utilities = (v05_systems["utilities"] as Dictionary).duplicate(true)
	if v05_systems.has("trading"):
		saved_trading = (v05_systems["trading"] as Dictionary).duplicate(true)
	if v05_systems.has("threat"):
		saved_threat = (v05_systems["threat"] as Dictionary).duplicate(true)
	if v05_systems.has("breach"):
		saved_breach = (v05_systems["breach"] as Dictionary).duplicate(true)
	if v05_systems.has("endgame"):
		saved_endgame = (v05_systems["endgame"] as Dictionary).duplicate(true)
	if v05_systems.has("cities"):
		saved_cities = (v05_systems["cities"] as Dictionary).duplicate(true)
	if v05_systems.has("large_train_stations"):
		saved_large_train_stations = (v05_systems["large_train_stations"] as Dictionary).duplicate(true)
	story_progression["intro_completed"] = intro_done

	var payload: Dictionary = _raw_save.duplicate(true)
	payload["schema_version"] = SAVE_SCHEMA_VERSION
	payload["app_version"] = str(ProjectSettings.get_setting("application/config/version", "0.5.3"))
	payload["selected_character_id"] = selected_character_id
	payload["unselected_character_id"] = unselected_character_id
	payload["day"] = saved_day
	payload["hour"] = saved_hour
	payload["survivor"] = saved_survivor
	payload["inventory"] = saved_inventory
	payload["locomotive"] = saved_locomotive
	payload["objectives"] = saved_objectives
	payload["dialogue"] = saved_dialogue
	payload["journal"] = saved_journal
	payload["railway_network"] = saved_railway_network
	payload["scavenging"] = saved_scavenging
	payload["narrative_events"] = saved_narrative_events
	payload["settlement"] = saved_settlement
	payload["night_cycle"] = saved_night_cycle
	payload["custom_carriage_names"] = saved_custom_carriage_names
	payload["construction"] = saved_construction
	payload["camera_state"] = saved_camera_state
	payload["environment_state"] = saved_environment_state
	payload["party"] = saved_party
	payload["utilities"] = saved_utilities
	payload["trading"] = saved_trading
	payload["threat"] = saved_threat
	payload["breach"] = saved_breach
	payload["endgame"] = saved_endgame
	payload["cities"] = saved_cities
	payload["large_train_stations"] = saved_large_train_stations
	payload["story_progression"] = story_progression
	payload["train_cars"] = train_cars
	payload["station_schedule"] = station_schedule
	payload["settlement_tech"] = settlement_tech
	payload["threat_state"] = threat_state
	_raw_save = payload

	# Atomic safe save writing (write temp file -> flush -> replace main save)
	var sp := _active_save_path()
	var tp := _active_tmp_path()
	var tmp := FileAccess.open(tp, FileAccess.WRITE)
	if tmp == null:
		push_warning("GameState: Could not open temp save file %s" % tp)
		return false
	tmp.store_string(JSON.stringify(payload, "  "))
	tmp.flush()
	tmp.close()

	var abs_tmp := ProjectSettings.globalize_path(tp)
	var abs_dst := ProjectSettings.globalize_path(sp)
	var err := DirAccess.rename_absolute(abs_tmp, abs_dst)
	if err != OK:
		var direct := FileAccess.open(sp, FileAccess.WRITE)
		if direct == null:
			return false
		direct.store_string(JSON.stringify(payload, "  "))
		direct.close()

	has_save_file = true
	state_changed.emit()
	return true


func _migrate_save_payload(parsed: Dictionary) -> Dictionary:
	var ver := int(parsed.get("schema_version", 0))
	var out := parsed.duplicate(true)
	if ver == 3:
		# Clean migration from V0.4.x (schema v3) -> V0.5.0 (schema v4)
		out["schema_version"] = SAVE_SCHEMA_VERSION
		out["migrated_from_schema"] = 3
		if not out.has("railway_network"):
			out["railway_network"] = {"current_location_id": "starting_siding"}
		if not out.has("scavenging"):
			out["scavenging"] = {}
		if not out.has("narrative_events"):
			out["narrative_events"] = {}
		if not out.has("settlement"):
			out["settlement"] = {}
		if not out.has("night_cycle"):
			out["night_cycle"] = {}
		# Ensure v0.4.x locomotive stops safely at starting siding if no route was saved
		if typeof(out.get("locomotive")) == TYPE_DICTIONARY:
			var loco: Dictionary = out["locomotive"]
			if not loco.has("selected_destination_id"):
				loco["selected_destination_id"] = ""
				loco["active_route_path"] = []
				loco["active_segments"] = []
				loco["travel_state"] = "Stationary"
				loco["current_speed_kmh"] = 0.0
				loco["current_speed_mps"] = 0.0
				loco["brake_engaged"] = true
	if ver <= 4:
		# Seamless migration from V0.5.0-V0.5.2 (schema v4) -> V0.5.3 (schema v5):
		# Existing saves gain immediate access to Carriages 2..7 empty & customizable with zero progress loss!
		out["schema_version"] = SAVE_SCHEMA_VERSION
		if not out.has("migrated_from_schema"):
			out["migrated_from_schema"] = ver
		if not out.has("custom_carriage_names"):
			out["custom_carriage_names"] = {}
		if not out.has("construction"):
			out["construction"] = {"next_uid_num": 1, "instances": {}}
		if not out.has("camera_state"):
			out["camera_state"] = {}
	if ver <= 6:
		# Seamless migration from V0.5.3.x / v5-v6 -> V0.6.0 (schema v7):
		# Upgrades single-survivor payload into 1..4 PartyManager state + initializes utilities, trading, threat, breach & endgame!
		out["schema_version"] = SAVE_SCHEMA_VERSION
		if not out.has("migrated_from_schema"):
			out["migrated_from_schema"] = ver
		var sel_id := str(out.get("selected_character_id", "tomasz_kowalski"))
		var surv_dict: Dictionary = (out.get("survivor", {}) as Dictionary).duplicate(true) if typeof(out.get("survivor")) == TYPE_DICTIONARY else {}
		if not out.has("party") or typeof(out.get("party")) != TYPE_DICTIONARY or (out["party"] as Dictionary).is_empty():
			out["party"] = {
				"active_ids": [sel_id],
				"selected_id": sel_id,
				"members": {sel_id: surv_dict},
				"dead_ids": [],
				"recruited_count": 0,
				"lost_count": 0,
			}
		if not out.has("utilities"):
			out["utilities"] = {"heating_mode": "eco", "generators_on": true, "generator_overrides": {}, "cabin_temp_c": 16.5}
		if not out.has("trading"):
			out["trading"] = {"trades_completed": 0, "station_stocks": {}}
		if not out.has("threat"):
			out["threat"] = {"threat_value": 12.0, "silent_running": false, "bulkhead_locks": {}, "breaches_survived": 0}
		if not out.has("breach"):
			out["breach"] = {"breaches_repelled": 0, "breaches_escaped": 0}
		if not out.has("endgame"):
			out["endgame"] = {"endless_mode": false, "victory_achieved": false, "stats": {}}
	if ver <= 7:
		# Seamless migration from V0.6.0 (schema v7) -> V0.6.1 (schema v8 — City-by-City Base Loop):
		# Initializes persistent City/District state and places legacy saves safely parked at their current City!
		out["schema_version"] = SAVE_SCHEMA_VERSION
		if not out.has("migrated_from_schema"):
			out["migrated_from_schema"] = ver
		if not out.has("cities") or typeof(out.get("cities")) != TYPE_DICTIONARY:
			out["cities"] = {}
		if typeof(out.get("railway_network")) != TYPE_DICTIONARY:
			out["railway_network"] = {"current_location_id": "starting_siding"}
		elif str((out["railway_network"] as Dictionary).get("current_location_id", "")) == "":
			out["railway_network"]["current_location_id"] = "starting_siding"
		if typeof(out.get("locomotive")) == TYPE_DICTIONARY:
			var loco_mig: Dictionary = out["locomotive"]
			loco_mig["travel_state"] = "Stationary"
			loco_mig["station_state"] = "Docked"
			loco_mig["current_speed_kmh"] = 0.0
			loco_mig["current_speed_mps"] = 0.0
			loco_mig["brake_engaged"] = true
			loco_mig["supervised_cruise_active"] = false
			loco_mig["active_route_path"] = []
			loco_mig["active_segments"] = []
			loco_mig["current_segment_idx"] = 0
			loco_mig["segment_progress_km"] = 0.0
			loco_mig["selected_destination_id"] = ""
	return out


func load_game() -> bool:
	has_save_file = false
	var sp := _active_save_path()
	if not FileAccess.file_exists(sp):
		return false
	var file := FileAccess.open(sp, FileAccess.READ)
	if file == null:
		return false
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return false

	# Accept schema v3 (migrated) and v4 saves
	var schema_ver := int(parsed.get("schema_version", 0))
	if schema_ver < 3 or typeof(parsed.get("survivor")) != TYPE_DICTIONARY or (parsed["survivor"] as Dictionary).is_empty():
		return false

	_raw_save = _migrate_save_payload(parsed)
	selected_character_id = str(_raw_save.get("selected_character_id", "tomasz_kowalski"))
	unselected_character_id = str(_raw_save.get("unselected_character_id", "elena_markovic"))
	saved_day = clampi(int(_raw_save.get("day", 1)), 1, 9999)
	saved_hour = fposmod(float(_raw_save.get("hour", 6.5)), 24.0)
	saved_survivor = (_raw_save.get("survivor", {}) as Dictionary).duplicate(true)
	saved_inventory = (_raw_save.get("inventory", {}) as Dictionary).duplicate(true)
	saved_locomotive = (_raw_save.get("locomotive", {}) as Dictionary).duplicate(true)
	saved_objectives = (_raw_save.get("objectives", {}) as Dictionary).duplicate(true)
	saved_dialogue = (_raw_save.get("dialogue", {}) as Dictionary).duplicate(true)
	saved_journal = (_raw_save.get("journal", {}) as Dictionary).duplicate(true)
	saved_railway_network = (_raw_save.get("railway_network", {}) as Dictionary).duplicate(true) if typeof(_raw_save.get("railway_network")) == TYPE_DICTIONARY else {}
	saved_scavenging = (_raw_save.get("scavenging", {}) as Dictionary).duplicate(true) if typeof(_raw_save.get("scavenging")) == TYPE_DICTIONARY else {}
	saved_narrative_events = (_raw_save.get("narrative_events", {}) as Dictionary).duplicate(true) if typeof(_raw_save.get("narrative_events")) == TYPE_DICTIONARY else {}
	saved_settlement = (_raw_save.get("settlement", {}) as Dictionary).duplicate(true) if typeof(_raw_save.get("settlement")) == TYPE_DICTIONARY else {}
	saved_night_cycle = (_raw_save.get("night_cycle", {}) as Dictionary).duplicate(true) if typeof(_raw_save.get("night_cycle")) == TYPE_DICTIONARY else {}
	saved_custom_carriage_names = (_raw_save.get("custom_carriage_names", {}) as Dictionary).duplicate(true) if typeof(_raw_save.get("custom_carriage_names")) == TYPE_DICTIONARY else {}
	saved_construction = (_raw_save.get("construction", {}) as Dictionary).duplicate(true) if typeof(_raw_save.get("construction")) == TYPE_DICTIONARY else {}
	saved_camera_state = (_raw_save.get("camera_state", {}) as Dictionary).duplicate(true) if typeof(_raw_save.get("camera_state")) == TYPE_DICTIONARY else {}
	saved_environment_state = (_raw_save.get("environment_state", {}) as Dictionary).duplicate(true) if typeof(_raw_save.get("environment_state")) == TYPE_DICTIONARY else {}
	saved_party = (_raw_save.get("party", {}) as Dictionary).duplicate(true) if typeof(_raw_save.get("party")) == TYPE_DICTIONARY else {}
	saved_utilities = (_raw_save.get("utilities", {}) as Dictionary).duplicate(true) if typeof(_raw_save.get("utilities")) == TYPE_DICTIONARY else {}
	saved_trading = (_raw_save.get("trading", {}) as Dictionary).duplicate(true) if typeof(_raw_save.get("trading")) == TYPE_DICTIONARY else {}
	saved_threat = (_raw_save.get("threat", {}) as Dictionary).duplicate(true) if typeof(_raw_save.get("threat")) == TYPE_DICTIONARY else {}
	saved_breach = (_raw_save.get("breach", {}) as Dictionary).duplicate(true) if typeof(_raw_save.get("breach")) == TYPE_DICTIONARY else {}
	saved_endgame = (_raw_save.get("endgame", {}) as Dictionary).duplicate(true) if typeof(_raw_save.get("endgame")) == TYPE_DICTIONARY else {}
	saved_cities = (_raw_save.get("cities", {}) as Dictionary).duplicate(true) if typeof(_raw_save.get("cities")) == TYPE_DICTIONARY else {}
	saved_large_train_stations = (_raw_save.get("large_train_stations", {}) as Dictionary).duplicate(true) if typeof(_raw_save.get("large_train_stations")) == TYPE_DICTIONARY else {}
	if typeof(_raw_save.get("story_progression")) == TYPE_DICTIONARY:
		story_progression.merge(_raw_save["story_progression"], true)

	has_save_file = true
	state_changed.emit()
	return true
