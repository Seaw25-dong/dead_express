extends Node3D

# Tactical Real-Time Zombie Train Breach Defense Manager (DEAD EXPRESS V0.6.0).
# Spawns 3..6 lightweight 3D ZombieUnits (<200 tris each) breaching Carriage 7/6 -> advancing toward Carriage 1.
# Integrates Window Barricades, Bulkhead Locks, Survivor Melee Interception (with infection risk),
# and Locomotive Emergency Departure escape.

signal breach_started(zombie_count: int, spawn_car_id: String)
signal breach_updated(remaining_zombies: int, lead_car_id: String)
signal breach_resolved(outcome: String, threat_drop: float)
signal survivor_bitten(survivor: CharacterBody3D, hp_damage: float, infection_added: float)

const ZombieUnitScript := preload("res://systems/zombie_unit.gd")

var train_assembly: Node
var navigation: Node
var threat_manager: Node
var construction_manager: Node
var party_manager: Node
var inventory_system: Node
var journal_system: Node
var day_night: Node
var ambient_audio: Node

var breach_active: bool = false
var active_zombies: Array[Node3D] = []
var breaches_repelled: int = 0
var breaches_escaped: int = 0
var _rng := RandomNumberGenerator.new()
var _next_zid: int = 1


func _ready() -> void:
	_rng.seed = 606060


func bind_systems(
	train_ref: Node,
	nav_ref: Node,
	threat_ref: Node,
	constr_ref: Node,
	party_ref: Node,
	inv_ref: Node,
	journal_ref: Node,
	day_ref: Node,
	audio_ref: Node
) -> void:
	train_assembly = train_ref
	navigation = nav_ref
	threat_manager = threat_ref
	construction_manager = constr_ref
	party_manager = party_ref
	inventory_system = inv_ref
	journal_system = journal_ref
	day_night = day_ref
	ambient_audio = audio_ref


func reset_for_new_game() -> void:
	clear_active_zombies()
	breach_active = false
	breaches_repelled = 0
	breaches_escaped = 0
	_next_zid = 1


func clear_active_zombies() -> void:
	for z in active_zombies:
		if z != null and is_instance_valid(z):
			z.queue_free()
	active_zombies.clear()
	breach_active = false


func get_living_zombie_count() -> int:
	var c := 0
	for z in active_zombies:
		if z != null and is_instance_valid(z) and int(z.state) != ZombieUnitScript.State.DEAD:
			c += 1
	return c


func get_lead_zombie_car_id() -> String:
	var best_idx := -1
	var best_car := "carriage_7"
	for z in active_zombies:
		if z != null and is_instance_valid(z) and int(z.state) != ZombieUnitScript.State.DEAD:
			if int(z.current_car_idx) > best_idx:
				best_idx = int(z.current_car_idx)
				best_car = str(z.current_car_id)
	return best_car


func start_breach(requested_count: int = -1, spawn_car_id: String = "carriage_7") -> Dictionary:
	if breach_active or train_assembly == null or navigation == null:
		return {"ok": false, "reason": "Breach unavailable"}
	clear_active_zombies()
	var order: Array = train_assembly.get_car_order()
	var car_idx := maxi(0, order.find(spawn_car_id))
	if car_idx < 0 or car_idx >= order.size() - 1:
		car_idx = 0
		spawn_car_id = str(order[0])

	var count := clampi(requested_count if requested_count > 0 else _rng.randi_range(3, 6), 3, 6)
	var rid: String = navigation.get_region_id_for_car_floor(spawn_car_id, 0)
	var reg: Dictionary = navigation.get_region(rid)
	var min_x := float(reg.get("min_x", -90.0)) + 0.6
	var fy := float(reg.get("floor_y", 1.24))
	var wz := float(reg.get("walk_z", 1.12)) - 0.08

	for i in range(count):
		var z := ZombieUnitScript.new()
		var zid := "z_%d" % _next_zid
		_next_zid += 1
		var sx := min_x + float(i) * 1.05
		add_child(z)
		z.setup_zombie(zid, spawn_car_id, car_idx, Vector3(sx, fy, wz), float(i) * 0.9, 76.0)
		active_zombies.append(z)

	breach_active = true
	if ambient_audio != null and ambient_audio.has_method("play_radio_event"):
		ambient_audio.play_radio_event("warning")
	breach_started.emit(count, spawn_car_id)
	return {"ok": true, "count": count, "spawn_car_id": spawn_car_id}


func command_survivors_intercept(only_selected: bool = false) -> int:
	if not breach_active or party_manager == null or navigation == null:
		return 0
	var lead_car := get_lead_zombie_car_id()
	var target_rid: String = navigation.get_region_id_for_car_floor(lead_car, 0)
	var reg: Dictionary = navigation.get_region(target_rid)
	if reg.is_empty():
		return 0
	var target_x := (float(reg["min_x"]) + float(reg["max_x"])) * 0.5 + 1.2
	for z in active_zombies:
		if z != null and is_instance_valid(z) and int(z.state) != ZombieUnitScript.State.DEAD and str(z.current_car_id) == lead_car:
			target_x = clampf(z.position.x + 0.85, float(reg["min_x"]) + 0.5, float(reg["max_x"]) - 0.5)
			break

	var dispatched := 0
	var pool: Array = [party_manager.get_selected_survivor()] if only_selected else party_manager.get_onboard_living_survivors()
	for s in pool:
		if s != null and is_instance_valid(s) and not s.is_dead and not s.is_away():
			var pos := Vector3(target_x + float(dispatched) * 0.55, float(reg["floor_y"]), float(reg["walk_z"]))
			if s.command_move_to(target_rid, pos, true, true):
				dispatched += 1
	return dispatched


func escape_breach_via_departure(loco: Node) -> Dictionary:
	if not breach_active or loco == null:
		return {"ok": false, "reason": "No active breach"}
	if float(loco.fuel_liters) < 8.0 or float(loco.engine_condition) < 15.0:
		return {"ok": false, "reason": tr("LOCO_WARN_BREAKDOWN")}
	if not bool(loco.engine_started):
		var sres: Dictionary = loco.start_engine()
		if not bool(sres.get("ok", false)):
			return sres

	# Shake off the horde via emergency surge (burns burst fuel & adds engine wear)
	loco.fuel_liters = maxf(0.0, float(loco.fuel_liters) - 10.0)
	loco.engine_condition = maxf(10.0, float(loco.engine_condition) - 4.5)
	if loco.has_active_route():
		loco.depart_route(true)

	clear_active_zombies()
	breaches_escaped += 1
	var drop := 38.0
	if threat_manager != null:
		threat_manager.on_breach_ended(drop)
	_log_breach_journal("escaped", drop)
	breach_resolved.emit("escaped", drop)
	return {"ok": true, "outcome": "escaped", "threat_drop": drop}


func step_breach(delta: float, time_scale: float) -> void:
	if not breach_active or delta <= 0.0:
		return
	var sim_dt := delta * clampf(time_scale, 0.0, 3.0)
	for z in active_zombies:
		if z != null and is_instance_valid(z):
			z.step_visual_animation(delta, maxf(1.0, time_scale))
	if sim_dt <= 0.0001 or train_assembly == null or navigation == null:
		return

	var order: Array = train_assembly.get_car_order()
	var defenders: Array = party_manager.get_onboard_living_survivors() if party_manager != null else []

	# 1. Defenders engage nearby zombies in melee
	for s in defenders:
		if s.combat_cooldown > 0.0:
			continue
		var target_z: Node3D = null
		var best_d := 2.25
		for z in active_zombies:
			if z == null or not is_instance_valid(z) or int(z.state) == ZombieUnitScript.State.DEAD:
				continue
			if str(z.current_car_id) == str(s.current_car_id) and int(s.current_floor) == 0:
				var d := absf(s.position.x - z.position.x)
				if d <= best_d:
					best_d = d
					target_z = z
		if target_z != null:
			s.combat_cooldown = 0.95
			var dmg: float = s.get_combat_power(inventory_system)
			if ambient_audio != null:
				ambient_audio.play_sfx("repair")
			target_z.apply_damage(dmg)

	# 2. Step each living zombie (Barricade -> Defender Combat -> Bulkhead Lock -> Advance toward Carriage 1)
	var alive_count := 0
	for i in range(active_zombies.size() - 1, -1, -1):
		var z: Node3D = active_zombies[i]
		if z == null or not is_instance_valid(z) or int(z.state) == ZombieUnitScript.State.DEAD:
			if z != null and is_instance_valid(z):
				z.queue_free()
			active_zombies.remove_at(i)
			continue
		alive_count += 1
		if z.attack_cooldown > 0.0:
			z.attack_cooldown = maxf(0.0, z.attack_cooldown - sim_dt)

		var cid := str(z.current_car_id)
		var cidx := int(z.current_car_idx)

		# A. Check if a survivor is blocking/engaging in the same carriage (1F)
		var engaged_surv: CharacterBody3D = null
		var closest_dx := 1.85
		for s in defenders:
			if not s.is_dead and str(s.current_car_id) == cid and int(s.current_floor) == 0:
				var dx := absf(s.position.x - z.position.x)
				if dx <= closest_dx:
					closest_dx = dx
					engaged_surv = s
		if engaged_surv != null:
			z.state = ZombieUnitScript.State.ATTACKING_SURVIVOR
			if z.attack_cooldown <= 0.0:
				z.attack_cooldown = 1.35
				var def_red := clampf(float(engaged_surv.profile.combat_defense_bonus) * 0.55, -0.10, 0.35) if engaged_surv.profile != null else 0.0
				var hp_dmg := _rng.randf_range(7.0, 11.0) * (1.0 - def_red)
				var inf_gain := _rng.randf_range(4.5, 9.0) * (1.0 - maxf(0.0, def_red))
				if engaged_surv.has_method("apply_zombie_injury"):
					engaged_surv.apply_zombie_injury(hp_dmg, inf_gain, 3.0)
				else:
					engaged_surv.apply_stat_delta({"health": -hp_dmg, "infection": inf_gain, "morale": -3.0})
				engaged_surv.check_vital_death(0.05)
				survivor_bitten.emit(engaged_surv, hp_dmg, inf_gain)
			continue

		# B. Window Barricade absorption in current carriage when unopposed
		if construction_manager != null and construction_manager.get_carriage_barricade_hp(cid) > 0.1:
			z.state = ZombieUnitScript.State.BASHING_BARRICADE
			construction_manager.damage_carriage_barricades(cid, 14.5 * sim_dt)
			continue

		# C. Advance rightward (+X) toward Carriage 1 (living_double_decker, slot 6)
		var rid: String = navigation.get_region_id_for_car_floor(cid, 0)
		var reg: Dictionary = navigation.get_region(rid)
		var max_x := float(reg.get("max_x", z.position.x + 4.0))
		if z.position.x < max_x - 0.25:
			z.state = ZombieUnitScript.State.SHAMBLING
			z.position.x = move_toward(z.position.x, max_x - 0.15, z.move_speed_mps * sim_dt)
		else:
			# At +X gangway doorway leading into next carriage (up to living_double_decker index 6)
			if cidx >= 6 or cidx >= order.size() - 2:
				# Inside Living Car 1 with no defender blocking: patrol/raid supplies & morale
				z.state = ZombieUnitScript.State.BASHING_BARRICADE
				continue
			if threat_manager != null and threat_manager.is_bulkhead_locked(cidx):
				z.state = ZombieUnitScript.State.BASHING_BULKHEAD
				threat_manager.damage_bulkhead(cidx, 13.0 * sim_dt, train_assembly, navigation)
				continue
			# Cross gangway into next carriage rightward!
			var next_idx := cidx + 1
			var next_cid := str(order[next_idx])
			var next_rid: String = navigation.get_region_id_for_car_floor(next_cid, 0)
			var next_reg: Dictionary = navigation.get_region(next_rid)
			z.current_car_idx = next_idx
			z.current_car_id = next_cid
			z.floor_y = float(next_reg.get("floor_y", z.floor_y))
			z.walk_z = float(next_reg.get("walk_z", z.walk_z)) - 0.08
			z.position = Vector3(float(next_reg.get("min_x", z.position.x + 1.0)) + 0.35, z.floor_y, z.walk_z)
			z.state = ZombieUnitScript.State.SHAMBLING

	if active_zombies.is_empty() or alive_count <= 0:
		clear_active_zombies()
		breaches_repelled += 1
		var drop := 42.0
		if threat_manager != null:
			threat_manager.on_breach_ended(drop)
		if party_manager != null:
			for s in party_manager.get_living_survivors():
				s.apply_stat_delta({"morale": 5.0})
		_log_breach_journal("repelled", drop)
		breach_resolved.emit("repelled", drop)
	else:
		breach_updated.emit(active_zombies.size(), get_lead_zombie_car_id())


func _log_breach_journal(outcome: String, drop: float) -> void:
	if journal_system == null or day_night == null:
		return
	var d := int(day_night.current_day)
	var clk := str(day_night.get_formatted_clock())
	if outcome == "repelled":
		journal_system.record_journey_entry(
			"breach_rep_%d_%d" % [d, breaches_repelled], d, clk, "decision",
			"Đã đẩy lùi đợt xác sống đột nhập đoàn tàu! Mức đe dọa giảm %.0f%%." % drop,
			"Repelled an infected breach aboard the carriages! Threat dropped by %.0f%%." % drop
		)
	else:
		journal_system.record_journey_entry(
			"breach_esc_%d_%d" % [d, breaches_escaped], d, clk, "departure",
			"Khởi hành khẩn cấp cắt đuôi bầy xác sống đang tràn lên tàu (-%.0f%% Đe dọa)." % drop,
			"Emergency departure shook off a breaching infected horde (-%.0f%% Threat)." % drop
		)


func export_save_data() -> Dictionary:
	return {
		"breaches_repelled": breaches_repelled,
		"breaches_escaped": breaches_escaped,
	}


func import_save_data(data: Dictionary) -> void:
	reset_for_new_game()
	if data.is_empty():
		return
	breaches_repelled = maxi(0, int(data.get("breaches_repelled", 0)))
	breaches_escaped = maxi(0, int(data.get("breaches_escaped", 0)))
