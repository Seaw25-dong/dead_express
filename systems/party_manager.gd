extends Node

# Multi-Survivor Party, Recruitment, Simultaneous Execution & Daytime Autonomous Needs AI (DEAD EXPRESS V0.6.0).
# Supports 1..4 active survivors aboard the 8-unit train, individual mortality with crew morale shock,
# personality-driven moral dilemma reactions, and non-intrusive autonomous recovery for unselected crew.

signal active_survivor_switched(survivor: CharacterBody3D, focus_camera: bool)
signal party_changed
signal survivor_recruited(profile_id: String, survivor: CharacterBody3D)
signal survivor_lost(profile_id: String, display_name: String, cause: String, remaining_alive: int)
signal all_survivors_dead(last_cause: String)
signal member_action_completed(survivor: CharacterBody3D, action_info: Dictionary)
signal member_action_cancelled(survivor: CharacterBody3D, action_label: String)
signal member_region_changed(survivor: CharacterBody3D, region_id: String, car_id: String)
signal member_hypothermia_warning(survivor: CharacterBody3D)
signal member_sleep_time_tick(survivor: CharacterBody3D, extra_hours: float)

const MAX_PARTY_SIZE := 4
const RosterData := preload("res://data/character_roster_data.gd")
const SurvivorControllerScript := preload("res://scripts/survivor_controller.gd")

var train_pivot: Node3D
var navigation: Node
var inventory_system: Node
var ambient_audio: Node
var settlement_manager: Node

var members: Dictionary = {}          # profile_id -> SurvivorController
var member_order: Array[String] = []  # Ordered roster of recruited party IDs
var selected_id: String = ""
var dead_ids: Array[String] = []
var recruited_count: int = 0
var lost_count: int = 0

var autonomous_ai_enabled: bool = true
var _ai_accum: float = 0.0


func bind_context(pivot_ref: Node3D, nav_ref: Node, inv_ref: Node, audio_ref: Node, settle_ref: Node) -> void:
	train_pivot = pivot_ref
	navigation = nav_ref
	inventory_system = inv_ref
	ambient_audio = audio_ref
	settlement_manager = settle_ref


func clear_party() -> void:
	for pid in members.keys():
		var s: Node = members[pid]
		if is_instance_valid(s):
			s.queue_free()
	members.clear()
	member_order.clear()
	dead_ids.clear()
	selected_id = ""
	recruited_count = 0
	lost_count = 0
	_ai_accum = 0.0
	_sync_settlement_count()


func setup_new_party(starting_ids: Array, start_region: String = "dd_lower") -> CharacterBody3D:
	clear_party()
	if starting_ids.is_empty():
		starting_ids = ["tomasz_kowalski"]
	var lower: Dictionary = navigation.get_region(start_region) if navigation != null else {}
	var base_x := (float(lower.get("min_x", -10.0)) + float(lower.get("max_x", -2.0))) * 0.5 - 1.4
	var fy := float(lower.get("floor_y", 1.24))
	var wz := float(lower.get("walk_z", 1.17))

	for i in range(mini(starting_ids.size(), MAX_PARTY_SIZE)):
		var pid := str(starting_ids[i])
		var prof := RosterData.get_profile_by_id(pid)
		var pos := Vector3(base_x + float(i) * 1.15, fy, wz)
		var surv := _spawn_member(prof, start_region, pos)
		if i > 0 and inventory_system != null:
			# Add partner's starting personal gear to train storage
			for entry in prof.starting_personal_items:
				inventory_system.add_train_item(str(entry["id"]), int(entry["qty"]))
		if i == 0:
			selected_id = pid
			surv.set_selected(true)
		else:
			surv.set_selected(false)

	_sync_settlement_count()
	party_changed.emit()
	return get_selected_survivor()


func _spawn_member(profile: Resource, start_region: String, start_pos: Vector3) -> CharacterBody3D:
	var pid := str(profile.id)
	if members.has(pid) and is_instance_valid(members[pid]):
		members[pid].queue_free()
	var surv: CharacterBody3D = SurvivorControllerScript.new()
	if train_pivot != null:
		train_pivot.add_child(surv)
	else:
		add_child(surv)
	surv.initialize_survivor(profile, navigation, start_region, start_pos)
	surv.stats_changed.connect(func() -> void: party_changed.emit())
	surv.activity_state_changed.connect(func(_st: int) -> void: party_changed.emit())
	surv.action_completed.connect(func(act: Dictionary) -> void: member_action_completed.emit(surv, act))
	surv.action_cancelled.connect(func(lbl: String) -> void: member_action_cancelled.emit(surv, lbl))
	surv.region_changed.connect(func(rid: String, cid: String) -> void: member_region_changed.emit(surv, rid, cid))
	surv.hypothermia_warning.connect(func(s: CharacterBody3D) -> void: member_hypothermia_warning.emit(s))
	surv.sleep_time_tick.connect(func(hrs: float) -> void: member_sleep_time_tick.emit(surv, hrs))
	surv.survivor_died.connect(_on_member_died)
	if ambient_audio != null:
		surv.sfx_requested.connect(ambient_audio.play_sfx)
		if ambient_audio.has_method("play_footstep"):
			surv.footstep_triggered.connect(ambient_audio.play_footstep)
		if ambient_audio.has_method("play_action_phase"):
			surv.action_audio_phase.connect(ambient_audio.play_action_phase)
	members[pid] = surv
	if not member_order.has(pid):
		member_order.append(pid)
	return surv


func get_selected_survivor() -> CharacterBody3D:
	if selected_id != "" and members.has(selected_id):
		var s: CharacterBody3D = members[selected_id]
		if is_instance_valid(s) and not s.is_dead:
			return s
	for pid in member_order:
		var cand: CharacterBody3D = members.get(pid)
		if cand != null and is_instance_valid(cand) and not cand.is_dead:
			selected_id = pid
			cand.set_selected(true)
			return cand
	return null


func get_survivor(profile_id: String) -> CharacterBody3D:
	return members.get(profile_id, null)


func get_living_survivors() -> Array[CharacterBody3D]:
	var out: Array[CharacterBody3D] = []
	for pid in member_order:
		var s: CharacterBody3D = members.get(pid)
		if s != null and is_instance_valid(s) and not s.is_dead:
			out.append(s)
	return out


func get_onboard_living_survivors() -> Array[CharacterBody3D]:
	var out: Array[CharacterBody3D] = []
	for s in get_living_survivors():
		if not s.is_away():
			out.append(s)
	return out


func get_living_count() -> int:
	return get_living_survivors().size()


func is_all_onboard_crew_away() -> bool:
	var living := get_living_survivors()
	if living.is_empty():
		return false
	for s in living:
		if not s.is_away():
			return false
	return true


func select_survivor(profile_id: String, focus_camera: bool = true) -> CharacterBody3D:
	if not members.has(profile_id):
		return get_selected_survivor()
	var target: CharacterBody3D = members[profile_id]
	if target == null or not is_instance_valid(target) or target.is_dead:
		return get_selected_survivor()
	selected_id = profile_id
	for pid in members.keys():
		var s: CharacterBody3D = members[pid]
		if s != null and is_instance_valid(s):
			s.set_selected(pid == profile_id)
	party_changed.emit()
	active_survivor_switched.emit(target, focus_camera)
	return target


func can_recruit(profile_id: String = "") -> bool:
	if get_living_count() >= MAX_PARTY_SIZE:
		return false
	if profile_id != "":
		return (not members.has(profile_id)) and (not dead_ids.has(profile_id))
	return get_next_available_recruit_id() != ""


func get_next_available_recruit_id() -> String:
	# Prioritize new V0.6.0 specialists Viktor & Maja first, then any unrecruited starter
	var priority := ["viktor_novak", "maja_zielinska", "elena_markovic", "tomasz_kowalski"]
	for pid in priority:
		if not members.has(pid) and not dead_ids.has(pid):
			return pid
	for p in RosterData.get_all_profiles():
		var pid := str(p.id)
		if not members.has(pid) and not dead_ids.has(pid):
			return pid
	return ""


func recruit_survivor(profile_id: String = "", stat_overrides: Dictionary = {}) -> Dictionary:
	var pid := profile_id if profile_id != "" else get_next_available_recruit_id()
	if pid == "" or not can_recruit(pid):
		return {"ok": false, "reason": tr("PARTY_FULL_NOTE")}
	var prof := RosterData.get_profile_by_id(pid)
	var lower: Dictionary = navigation.get_region("dd_lower") if navigation != null else {}
	var offset_x := float(get_living_count()) * 0.95
	var min_x := float(lower.get("min_x", -11.0)) + 1.0
	var max_x := float(lower.get("max_x", -2.0)) - 1.0
	var spawn_x := clampf(min_x + 1.4 + offset_x, min_x, max_x)
	var pos := Vector3(spawn_x, float(lower.get("floor_y", 1.24)), float(lower.get("walk_z", 1.17)))
	var surv := _spawn_member(prof, "dd_lower", pos)
	surv.set_selected(false)

	for k in stat_overrides.keys():
		match str(k):
			"health": surv.health = clampf(float(stat_overrides[k]), 10.0, 100.0)
			"satiety": surv.satiety = clampf(float(stat_overrides[k]), 10.0, 100.0)
			"hydration": surv.hydration = clampf(float(stat_overrides[k]), 10.0, 100.0)
			"energy": surv.energy = clampf(float(stat_overrides[k]), 10.0, 100.0)
			"morale": surv.morale = clampf(float(stat_overrides[k]), 10.0, 100.0)
			"infection": surv.infection = clampf(float(stat_overrides[k]), 0.0, 95.0)
			"body_temp_c": surv.body_temp_c = clampf(float(stat_overrides[k]), 34.5, 38.5)

	if inventory_system != null:
		for entry in prof.starting_personal_items:
			inventory_system.add_train_item(str(entry["id"]), int(entry["qty"]))

	recruited_count += 1
	_sync_settlement_count()
	survivor_recruited.emit(pid, surv)
	party_changed.emit()
	return {"ok": true, "profile_id": pid, "survivor": surv, "display_name": str(prof.display_name)}


func _on_member_died(surv: CharacterBody3D, cause: String) -> void:
	if surv == null or surv.profile == null:
		return
	var pid := str(surv.profile.id)
	var dname := str(surv.profile.display_name)
	if not dead_ids.has(pid):
		dead_ids.append(pid)
		lost_count += 1
	# Apply heavy crew morale shock to remaining survivors
	var remaining := get_living_survivors()
	for other in remaining:
		var shock := -18.0 * (1.2 if str(other.profile.personality_archetype) == "empathetic" else 0.85)
		other.apply_stat_delta({"morale": shock})

	if selected_id == pid and not remaining.is_empty():
		select_survivor(str(remaining[0].profile.id), false)

	_sync_settlement_count()
	survivor_lost.emit(pid, dname, cause, remaining.size())
	party_changed.emit()
	if remaining.is_empty():
		all_survivors_dead.emit(cause)


func apply_moral_choice_impact(kindness_score: float) -> Dictionary:
	# Positive kindness_score = compassionate/altruistic; Negative = cruel/ruthless
	var deltas_by_id: Dictionary = {}
	if absf(kindness_score) < 0.01:
		return deltas_by_id
	for s in get_living_survivors():
		var pid := str(s.profile.id)
		var arch := str(s.profile.personality_archetype)
		var sens := float(s.profile.morale_cruel_sensitivity)
		var dm := 0.0
		if kindness_score > 0.0:
			dm = (8.5 if arch == "empathetic" else 3.0) * kindness_score
		else:
			dm = (9.5 * sens if arch == "empathetic" else 3.0 * sens) * kindness_score
		s.apply_stat_delta({"morale": dm})
		deltas_by_id[pid] = dm
	party_changed.emit()
	return deltas_by_id


func get_botanist_planter_bonus() -> int:
	var bonus := 0
	for s in get_living_survivors():
		if s.profile != null and "planter_yield_bonus" in s.profile:
			bonus += int(s.profile.planter_yield_bonus)
	return bonus


func get_medical_station_bonus() -> float:
	var best := 0.0
	for s in get_living_survivors():
		if not s.is_away() and s.profile != null and "medical_station_bonus" in s.profile:
			best = maxf(best, float(s.profile.medical_station_bonus))
	return best


func step_party(
	delta: float,
	time_scale: float,
	is_raining: bool,
	is_night: bool,
	cabin_temp_c: float,
	stations: Dictionary,
	inv: Node,
	breach_active: bool = false
) -> void:
	for s in get_living_survivors():
		if not s.is_away():
			s.step_controller(delta, time_scale, is_raining, is_night, cabin_temp_c)

	if not autonomous_ai_enabled or breach_active or time_scale <= 0.001:
		return
	_ai_accum += delta * time_scale
	if _ai_accum < 1.6:
		return
	_ai_accum = 0.0
	_evaluate_autonomous_needs(stations, inv, cabin_temp_c)


func _evaluate_autonomous_needs(stations: Dictionary, inv: Node, cabin_temp_c: float) -> void:
	var occupied_stations: Dictionary = {}
	for s in get_onboard_living_survivors():
		var act_sid: String = str(s.get_active_station_id())
		if act_sid != "":
			occupied_stations[act_sid] = true

	for s in get_onboard_living_survivors():
		var pid := str(s.profile.id)
		# Light Daytime Autonomous AI applies ONLY to unselected survivors with an empty queue and no manual cooldown!
		if pid == selected_id or s.is_busy() or s.manual_override_cooldown > 0.0:
			continue

		# 1. Critical cold (< 35.5 C): move to bed or warm living carriage
		if s.body_temp_c < 35.5:
			var warm_st := _find_free_bed_station(stations, occupied_stations)
			if warm_st != null:
				_dispatch_autonomous_station(s, warm_st, "Sleep (Restore Energy)", tr("PARTY_AUTO_WARM"), "sleep", 4.0, "rest")
				occupied_stations[str(warm_st.station_id)] = true
				continue
			elif s.current_car_id != "living_double_decker" and stations.has("dd_resting"):
				var sofa: Node3D = stations["dd_resting"]
				s.command_move_to("dd_upper", sofa.approach_point, false, false)
				continue

		# 2. Critical thirst (< 25%)
		if s.hydration < 25.0 and inv != null and int(inv.get_total_qty("clean_water_bottle")) > 0 and stations.has("dd_dining"):
			var dst: Node3D = stations["dd_dining"]
			_dispatch_autonomous_station(s, dst, "Drink Water", tr("PARTY_AUTO_DRINK"), "drink", 2.8, "dining")
			continue

		# 3. Critical hunger (< 25%)
		if s.satiety < 25.0 and inv != null and (int(inv.get_total_qty("cooked_meal")) > 0 or int(inv.get_total_qty("canned_ration")) > 0) and stations.has("dd_dining"):
			var est: Node3D = stations["dd_dining"]
			_dispatch_autonomous_station(s, est, "Eat Meal", tr("PARTY_AUTO_EAT"), "eat", 3.2, "dining")
			continue

		# 4. Critical exhaustion (< 25%)
		if s.energy < 25.0:
			var bed_st := _find_free_bed_station(stations, occupied_stations)
			if bed_st != null:
				_dispatch_autonomous_station(s, bed_st, "Sleep (Restore Energy)", tr("PARTY_AUTO_REST"), "sleep", 5.0, "rest")
				occupied_stations[str(bed_st.station_id)] = true
				continue
			elif stations.has("dd_resting") and not occupied_stations.has("dd_resting"):
				_dispatch_autonomous_station(s, stations["dd_resting"], "Rest on Sofa", tr("PARTY_AUTO_REST"), "sit", 4.0, "morale")
				occupied_stations["dd_resting"] = true
				continue


func _find_free_bed_station(stations: Dictionary, occupied: Dictionary) -> Node3D:
	if stations.has("dd_sleeping") and not occupied.has("dd_sleeping"):
		return stations["dd_sleeping"]
	for sid in stations.keys():
		var s_id := str(sid)
		if s_id.begins_with("built_") and not occupied.has(s_id):
			var st: Node3D = stations[sid]
			if st != null and st.has_meta("built_item_id") and str(st.get_meta("built_item_id")) == "bed":
				return st
	return null


func _dispatch_autonomous_station(surv: CharacterBody3D, st: Node3D, action_name: String, display_lbl: String, anim: String, dur: float, cat: String) -> void:
	if surv == null or st == null:
		return
	surv.queue_station_action({
		"station_id": str(st.station_id),
		"label": action_name,
		"display_label": display_lbl,
		"anim": anim,
		"duration": dur,
		"category": cat,
		"region_id": str(st.region_id),
		"stand_pos": st.approach_point,
		"anchors": st.get_anchors(),
		"autonomous": true,
	}, false, true, false)


func _sync_settlement_count() -> void:
	if settlement_manager != null:
		settlement_manager.active_survivor_count = maxi(1, get_living_count())
		settlement_manager.settlement_changed.emit()


func export_save_data() -> Dictionary:
	var member_states: Dictionary = {}
	for pid in member_order:
		var s: CharacterBody3D = members.get(pid)
		if s != null and is_instance_valid(s):
			member_states[pid] = s.export_save_data()
	return {
		"active_ids": member_order.duplicate(),
		"selected_id": selected_id,
		"members": member_states,
		"dead_ids": dead_ids.duplicate(),
		"recruited_count": recruited_count,
		"lost_count": lost_count,
	}


func import_save_data(data: Dictionary, fallback_char_id: String = "tomasz_kowalski", fallback_surv_data: Dictionary = {}) -> CharacterBody3D:
	clear_party()
	var lower: Dictionary = navigation.get_region("dd_lower") if navigation != null else {}
	var fallback_pos := Vector3((float(lower.get("min_x", -10.0)) + float(lower.get("max_x", -2.0))) * 0.5, float(lower.get("floor_y", 1.24)), float(lower.get("walk_z", 1.17)))

	if data.is_empty() or not data.has("members"):
		var prof := RosterData.get_profile_by_id(fallback_char_id)
		var surv := _spawn_member(prof, str(fallback_surv_data.get("region_id", "dd_lower")), fallback_pos)
		surv.import_save_data(fallback_surv_data)
		selected_id = fallback_char_id
		surv.set_selected(true)
		_sync_settlement_count()
		party_changed.emit()
		return surv

	for did in data.get("dead_ids", []):
		dead_ids.append(str(did))
	recruited_count = int(data.get("recruited_count", 0))
	lost_count = int(data.get("lost_count", 0))

	var saved_members: Dictionary = data.get("members", {})
	var ids: Array = data.get("active_ids", saved_members.keys())
	var idx := 0
	for pid_v in ids:
		var pid := str(pid_v)
		var mdata: Dictionary = saved_members.get(pid, {})
		var prof := RosterData.get_profile_by_id(pid)
		var surv := _spawn_member(prof, str(mdata.get("region_id", "dd_lower")), fallback_pos + Vector3(float(idx) * 0.85, 0.0, 0.0))
		surv.import_save_data(mdata)
		if surv.is_dead:
			surv.visible = false
			if not dead_ids.has(pid):
				dead_ids.append(pid)
		idx += 1

	var want_sel := str(data.get("selected_id", fallback_char_id))
	if members.has(want_sel) and not (members[want_sel] as CharacterBody3D).is_dead:
		select_survivor(want_sel, false)
	else:
		var first_alive := get_selected_survivor()
		if first_alive != null:
			select_survivor(str(first_alive.profile.id), false)

	_sync_settlement_count()
	party_changed.emit()
	return get_selected_survivor()
