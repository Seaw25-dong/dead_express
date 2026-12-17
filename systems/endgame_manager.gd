extends Node

# Win / Loss Stakes, Stranded Detection & Run Summary Dossier Builder (DEAD EXPRESS V0.6.0).
# Victory: Survive to Day 100 OR complete all Settlement Reserve milestones.
# Defeat: All active survivors dead OR stranded mid-route (0L fuel + 0 jerrycans) and player abandons train.

signal endgame_triggered(summary: Dictionary)
signal stranded_state_changed(is_stranded: bool)

var endgame_active: bool = false
var endless_mode: bool = false
var victory_achieved: bool = false
var is_stranded: bool = false
var last_summary: Dictionary = {}


func reset_for_new_game() -> void:
	endgame_active = false
	endless_mode = false
	victory_achieved = false
	is_stranded = false
	last_summary.clear()


func enable_endless_mode() -> void:
	endless_mode = true
	endgame_active = false


func evaluate_stranded_state(loco: Node, inv: Node) -> bool:
	if loco == null or inv == null:
		return false
	var no_fuel := (float(loco.fuel_liters) <= 0.1)
	var no_cans := (int(inv.get_total_qty("diesel_jerrycan")) <= 0)
	var halted_mid_route := (
		(not bool(loco.is_moving()))
		and bool(loco.has_active_route())
		and (float(loco.segment_progress_km) > 0.05 or int(loco.current_segment_idx) > 0)
		and float(loco.get_remaining_route_km()) > 0.1
	)
	var next_stranded := (no_fuel and no_cans and halted_mid_route)
	if next_stranded != is_stranded:
		is_stranded = next_stranded
		stranded_state_changed.emit(is_stranded)
	return is_stranded


func are_settlement_reserves_complete(settle_mgr: Node, inv: Node) -> bool:
	if settle_mgr == null:
		return false
	var rows: Array = settle_mgr.get_requirement_progress(inv)
	if rows.is_empty():
		return false
	var item_goals_checked := 0
	for r in rows:
		var rid := str(r.get("id", ""))
		if rid == "survivors" or rid == "settlement_site":
			continue
		item_goals_checked += 1
		if int(r.get("reserved", 0)) < int(r.get("target", 1)):
			return false
	return item_goals_checked >= 8


func check_victory(
	day_night: Node,
	settle_mgr: Node,
	inv: Node,
	loco: Node,
	party_mgr: Node,
	scav_mgr: Node,
	trading_mgr: Node,
	threat_mgr: Node,
	constr_mgr: Node
) -> bool:
	if endgame_active or endless_mode or victory_achieved:
		return false
	if party_mgr != null and party_mgr.get_living_count() <= 0:
		return false

	if settle_mgr != null and are_settlement_reserves_complete(settle_mgr, inv):
		victory_achieved = true
		return _fire_endgame(true, "victory_settlement", "ENDGAME_VICTORY_SETTLEMENT", "", day_night, loco, party_mgr, scav_mgr, trading_mgr, threat_mgr, constr_mgr)

	if day_night != null and int(day_night.current_day) >= 100:
		victory_achieved = true
		return _fire_endgame(true, "victory_day100", "ENDGAME_VICTORY_DAY100", "", day_night, loco, party_mgr, scav_mgr, trading_mgr, threat_mgr, constr_mgr)

	return false


func trigger_all_crew_dead(
	last_cause: String,
	day_night: Node,
	loco: Node,
	party_mgr: Node,
	scav_mgr: Node,
	trading_mgr: Node,
	threat_mgr: Node,
	constr_mgr: Node,
	custom_cause_detail: String = ""
) -> void:
	if endgame_active:
		return
	var cause_txt := custom_cause_detail
	if cause_txt == "":
		var cause_key := "CAUSE_HEALTH"
		if last_cause == "infection":
			cause_key = "CAUSE_INFECTION"
		elif last_cause == "hypothermia":
			cause_key = "CAUSE_HYPOTHERMIA"
		elif last_cause == "madness":
			cause_key = "CAUSE_MADNESS"
		cause_txt = tr(cause_key)
	_fire_endgame(false, "defeat_all_dead", "ENDGAME_DEFEAT_ALL_DEAD", cause_txt, day_night, loco, party_mgr, scav_mgr, trading_mgr, threat_mgr, constr_mgr)


func trigger_stranded_abandon(
	day_night: Node,
	loco: Node,
	party_mgr: Node,
	scav_mgr: Node,
	trading_mgr: Node,
	threat_mgr: Node,
	constr_mgr: Node
) -> void:
	if endgame_active:
		return
	_fire_endgame(false, "defeat_stranded", "ENDGAME_DEFEAT_STRANDED", tr("NOTIF_OUT_OF_FUEL"), day_night, loco, party_mgr, scav_mgr, trading_mgr, threat_mgr, constr_mgr)


func _fire_endgame(
	is_victory: bool,
	outcome_id: String,
	title_key: String,
	cause_txt: String,
	day_night: Node,
	loco: Node,
	party_mgr: Node,
	scav_mgr: Node,
	trading_mgr: Node,
	threat_mgr: Node,
	constr_mgr: Node
) -> bool:
	endgame_active = true
	var summary := {
		"is_victory": is_victory,
		"outcome_id": outcome_id,
		"title_key": title_key,
		"sub_key": "ENDGAME_SUB_VICTORY" if is_victory else "ENDGAME_SUB_DEFEAT",
		"cause_detail": cause_txt,
		"days_survived": int(day_night.current_day) if day_night != null else 1,
		"km_traveled": float(loco.total_distance_traveled_km) if loco != null else 0.0,
		"survivors_saved": int(party_mgr.get_living_count()) if party_mgr != null else 0,
		"survivors_lost": int(party_mgr.lost_count) if party_mgr != null else 0,
		"survivors_recruited": int(party_mgr.recruited_count) if party_mgr != null else 0,
		"expeditions_completed": (scav_mgr.completed_reports as Array).size() if scav_mgr != null else 0,
		"trades_completed": int(trading_mgr.trades_completed) if trading_mgr != null else 0,
		"breaches_survived": int(threat_mgr.breaches_survived) if threat_mgr != null else 0,
		"stations_built": (constr_mgr.instances as Dictionary).size() if constr_mgr != null else 0,
	}
	last_summary = summary
	endgame_triggered.emit(summary)
	return true


func export_save_data() -> Dictionary:
	return {
		"endless_mode": endless_mode,
		"victory_achieved": victory_achieved,
		"is_stranded": is_stranded,
	}


func import_save_data(data: Dictionary) -> void:
	reset_for_new_game()
	if data.is_empty():
		return
	endless_mode = bool(data.get("endless_mode", false))
	victory_achieved = bool(data.get("victory_achieved", false))
	is_stranded = bool(data.get("is_stranded", false))
