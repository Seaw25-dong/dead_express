extends Node3D

# V0.8.3 Real-Time Stealth, Floor-Projected Concentric Golden-Amber Sound Ripples,
# Multi-Variant Height-Matched Tripo Zombies & Synchronized 42%-Hit-Frame Melee Combat Manager.
# STRICTLY ZERO IDLE / GHOST PROXIMITY DAMAGE: damage ONLY occurs on animated 42% impact frames!

signal zombie_state_changed(zombie_id: String, new_mode: String)
signal survivor_attacked_by_zombie(damage: float, infection_gain: float)
signal zombie_eliminated(zombie_id: String, drop_pos: Vector3, room_id: String)
signal door_opened_by_zombie(door_id: String)
signal combat_impact_feedback(world_pos: Vector3, heavy_weapon: bool)

const ZombieUnitScript := preload("res://systems/zombie_unit.gd")

const RIPPLE_POOL_SIZE := 14
const NOISE_RADIUS_SNEAK := 0.95
const NOISE_RADIUS_WALK := 2.80
const NOISE_RADIUS_RUN := 8.40

var nav: Node
var level_builder: Node3D
var lighting: Node3D
var rng: RandomNumberGenerator

var zombies: Array[Dictionary] = []
var _ripple_pool: Array[Dictionary] = []
var _next_ripple_idx: int = 0
var _run_ripple_accum: float = 0.0
var _walk_ripple_accum: float = 0.0
var _sneak_ripple_accum: float = 0.0

var target_combat_zombie_id: String = ""
var _active_swing_target_zid: String = ""
var close_combat_threat_active: bool = false
var combat_hitstop_timer: float = 0.0
var last_emitted_ripple_radius: float = 0.0
var last_emitted_ripple_kind: String = ""
var animated_combat_impacts_count: int = 0
var idle_ghost_damage_ticks: int = 0
var firearm_shots_fired_count: int = 0

var _impact_particles: CPUParticles3D
var _muzzle_flash_light: OmniLight3D
var _muzzle_flash_timer: float = 0.0


func setup_for_level(
	builder_ref: Node3D,
	nav_ref: Node,
	lighting_ref: Node3D,
	rng_ref: RandomNumberGenerator,
	is_night: bool,
	survivor_height_m: float = 1.355
) -> void:
	for c in get_children():
		remove_child(c)
		c.free()
	zombies.clear()
	_ripple_pool.clear()
	_next_ripple_idx = 0
	target_combat_zombie_id = ""
	_active_swing_target_zid = ""
	close_combat_threat_active = false
	combat_hitstop_timer = 0.0
	last_emitted_ripple_radius = 0.0
	last_emitted_ripple_kind = ""
	animated_combat_impacts_count = 0
	idle_ghost_damage_ticks = 0
	firearm_shots_fired_count = 0
	_muzzle_flash_light = null
	_muzzle_flash_timer = 0.0

	level_builder = builder_ref
	nav = nav_ref
	lighting = lighting_ref
	rng = rng_ref if rng_ref != null else RandomNumberGenerator.new()

	_build_ripple_pool()
	_build_impact_spark_emitter()
	_spawn_patrolling_zombies(is_night, survivor_height_m)


func get_movement_noise_radius(mode: String) -> float:
	match mode:
		"sneak":
			return NOISE_RADIUS_SNEAK
		"run":
			return NOISE_RADIUS_RUN
		_:
			return NOISE_RADIUS_WALK


func _build_ripple_pool() -> void:
	# Crisp, thin concentric golden-amber rings projected FLAT onto the floor plane (Y = floor_y + 0.03m, alpha <= 0.24).
	var outer_torus := TorusMesh.new()
	outer_torus.inner_radius = 0.974
	outer_torus.outer_radius = 1.000
	outer_torus.rings = 30
	outer_torus.ring_segments = 5

	var inner_torus := TorusMesh.new()
	inner_torus.inner_radius = 0.968
	inner_torus.outer_radius = 0.996
	inner_torus.rings = 26
	inner_torus.ring_segments = 5

	for i in range(RIPPLE_POOL_SIZE):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.96, 0.70, 0.24, 0.0)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.no_depth_test = false
		mat.render_priority = 3

		var mi := MeshInstance3D.new()
		mi.name = "SoundRipple_%d" % i
		mi.mesh = outer_torus
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# TorusMesh lies flat in the X-Z floor plane with zero X-rotation!
		mi.rotation_degrees = Vector3.ZERO
		mi.visible = false
		add_child(mi)

		var inner_mat := StandardMaterial3D.new()
		inner_mat.albedo_color = Color(0.96, 0.70, 0.24, 0.0)
		inner_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		inner_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		inner_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		inner_mat.no_depth_test = false
		inner_mat.render_priority = 3

		var inner_mi := MeshInstance3D.new()
		inner_mi.name = "ConcentricEcho_1"
		inner_mi.mesh = inner_torus
		inner_mi.material_override = inner_mat
		inner_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		inner_mi.scale = Vector3(0.66, 1.0, 0.66)
		mi.add_child(inner_mi)

		var core_mi := MeshInstance3D.new()
		core_mi.name = "ConcentricEcho_2"
		core_mi.mesh = inner_torus
		core_mi.material_override = inner_mat
		core_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		core_mi.scale = Vector3(0.38, 1.0, 0.38)
		mi.add_child(core_mi)

		_ripple_pool.append({
			"mesh": mi,
			"mat": mat,
			"inner_mat": inner_mat,
			"active": false,
			"elapsed": 0.0,
			"duration": 0.85,
			"max_radius": 2.8,
			"base_color": Color(0.96, 0.70, 0.24, 0.22),
		})


func _build_impact_spark_emitter() -> void:
	_impact_particles = CPUParticles3D.new()
	_impact_particles.name = "MeleeImpactBloodSparks"
	_impact_particles.emitting = false
	_impact_particles.one_shot = true
	_impact_particles.amount = 14
	_impact_particles.lifetime = 0.32
	_impact_particles.explosiveness = 0.92
	_impact_particles.direction = Vector3(0.0, 0.6, 0.2)
	_impact_particles.spread = 115.0
	_impact_particles.gravity = Vector3(0.0, -7.8, 0.0)
	_impact_particles.initial_velocity_min = 1.6
	_impact_particles.initial_velocity_max = 3.4
	var sq := QuadMesh.new()
	sq.size = Vector2(0.055, 0.055)
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.92, 0.24, 0.16, 0.90)
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	smat.render_priority = 14
	sq.material = smat
	_impact_particles.mesh = sq
	_impact_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_impact_particles)


func _trigger_impact_spark_burst(world_pos: Vector3) -> void:
	if _impact_particles == null:
		return
	_impact_particles.position = world_pos
	_impact_particles.restart()
	_impact_particles.emitting = true


func _spawn_patrolling_zombies(is_night: bool, survivor_height_m: float) -> void:
	if level_builder == null:
		return
	var spawns: Array = level_builder.zombie_spawns
	var variant_count: int = maxi(1, ZombieUnitScript.get_discovered_zombie_glb_paths().size())
	var variant_offset: int = rng.randi_range(0, variant_count - 1) if rng != null else 0

	for i in range(spawns.size()):
		var sp: Dictionary = spawns[i]
		var zid := "scav_z_%d" % (i + 1)
		var z := ZombieUnitScript.new()
		add_child(z)
		var hp_val := 82.0 if is_night else 74.0
		var v_idx := (variant_offset + i) % variant_count
		z.setup_zombie(zid, str(sp["room_id"]), i, sp["pos"], float(i) * 1.1, hp_val, v_idx, survivor_height_m)
		z.enable_scavenge_hitbox()
		var pdir := 1.0 if (i % 2 == 0) else -1.0
		z.set_facing_dir_x(pdir)
		z.set_alert_indicator("patrol")

		zombies.append({
			"id": zid,
			"unit": z,
			"room_id": str(sp["room_id"]),
			"floor": int(sp["floor"]),
			"mode": "patrol",
			"patrol_min_x": float(sp["patrol_min_x"]),
			"patrol_max_x": float(sp["patrol_max_x"]),
			"patrol_dir": pdir,
			"pause_t": 0.0,
			"inv_pos": sp["pos"],
			"inv_room": str(sp["room_id"]),
			"alert_t": 0.0,
			"path": [],
			"door_push_t": 0.0,
			"saw_hide": false,
		})


func sync_zombie_heights_to_survivor(survivor: CharacterBody3D) -> void:
	if survivor == null:
		return
	var surv_ab: AABB = ZombieUnitScript.compute_world_visual_aabb(survivor)
	var surv_h: float = surv_ab.size.y
	if surv_h <= 0.25 and survivor.has_method("get_visual_world_height"):
		surv_h = float(survivor.get_visual_world_height(true))
	var surv_z: float = survivor.global_position.z if survivor.is_inside_tree() else survivor.position.z
	for idx in range(zombies.size()):
		var zrec: Dictionary = zombies[idx]
		var u: Node3D = zrec["unit"]
		if u != null and is_instance_valid(u):
			var fy := u.position.y
			if nav != null and nav.has_method("get_floor_y_at"):
				fy = float(nav.get_floor_y_at(str(zrec["room_id"]), u.position.x))
			if u.has_method("normalize_height_to_survivor"):
				u.normalize_height_to_survivor(surv_h, ZombieUnitScript.TARGET_SURVIVOR_HEIGHT_RATIO)
			if u.has_method("snap_to_floor_and_z_plane"):
				u.snap_to_floor_and_z_plane(fy, surv_z)
			else:
				u.position.y = fy
				u.position.z = surv_z


func get_living_zombie_count() -> int:
	var cnt := 0
	for zrec in zombies:
		var u: Node3D = zrec["unit"]
		if u != null and is_instance_valid(u) and int(u.state) != ZombieUnitScript.State.DEAD:
			cnt += 1
	return cnt


func get_zombie_record(zombie_id: String) -> Dictionary:
	for zrec in zombies:
		if str(zrec["id"]) == zombie_id:
			return zrec
	return {}


func has_nearby_combat_threat(survivor: CharacterBody3D, radius_m: float = 3.5) -> bool:
	if survivor == null or survivor.is_dead:
		return false
	for zrec in zombies:
		var u: Node3D = zrec["unit"]
		if u == null or not is_instance_valid(u) or int(u.state) == ZombieUnitScript.State.DEAD:
			continue
		if str(zrec["mode"]) in ["alert", "chase"] and int(zrec["floor"]) == int(survivor.current_floor):
			if absf(u.position.x - survivor.position.x) <= radius_m:
				if nav == null or bool(nav.are_positions_in_open_melee_contact(str(zrec["room_id"]), u.position, survivor.current_region_id, survivor.position)):
					return true
	return false


func find_priority_threat_zombie_near_point(world_pt: Vector3, survivor: CharacterBody3D, snap_x: float = 0.92) -> String:
	if survivor == null:
		return ""
	var best_id := ""
	var best_d := snap_x
	for zrec in zombies:
		var u: Node3D = zrec["unit"]
		if u == null or not is_instance_valid(u) or int(u.state) == ZombieUnitScript.State.DEAD:
			continue
		if not (str(zrec["mode"]) in ["alert", "chase"]):
			continue
		if absf(world_pt.y - (u.position.y + 0.72)) > 1.35:
			continue
		var dx := absf(world_pt.x - u.position.x)
		if dx <= best_d:
			best_d = dx
			best_id = str(zrec["id"])
	return best_id


func emit_sound_ripple(origin: Vector3, max_radius: float, kind: String = "walk", is_night: bool = false) -> int:
	if max_radius <= 0.15:
		return 0

	last_emitted_ripple_radius = max_radius
	last_emitted_ripple_kind = kind

	var src_reg: Dictionary = nav.resolve_region_for_world_pos(origin) if nav != null else {}
	var src_room := str(src_reg.get("id", "room_yard"))
	var src_floor := int(src_reg.get("floor", 0))
	var floor_y := float(nav.get_floor_y_at(src_room, origin.x)) if (nav != null and nav.has_method("get_floor_y_at") and not src_reg.is_empty()) else origin.y

	# 1. Spawn floor-projected concentric golden-amber rings flat at Y = floor_y + 0.03m (alpha <= 0.24!)
	if not _ripple_pool.is_empty():
		var slot: Dictionary = _ripple_pool[_next_ripple_idx]
		_next_ripple_idx = (_next_ripple_idx + 1) % _ripple_pool.size()
		var is_sneak := (kind == "sneak" or max_radius < 1.2)
		var loud := max_radius >= 4.2 or kind in ["run", "pry", "combat", "gunshot"]
		var col := Color(0.98, 0.66, 0.20, 0.24) if loud else (Color(0.92, 0.70, 0.30, 0.09) if is_sneak else Color(0.95, 0.72, 0.28, 0.19))
		slot["active"] = true
		slot["room_id"] = src_room
		slot["elapsed"] = 0.0
		slot["duration"] = clampf(0.45 + max_radius * 0.055, 0.45, 1.10)
		slot["max_radius"] = max_radius
		slot["base_color"] = col
		var mi: MeshInstance3D = slot["mesh"]
		mi.position = Vector3(origin.x, floor_y + 0.03, origin.z)
		mi.scale = Vector3(0.20, 1.0, 0.20)
		mi.visible = true
		var mat: StandardMaterial3D = slot["mat"]
		mat.albedo_color = col
		var imat: StandardMaterial3D = slot["inner_mat"]
		imat.albedo_color = Color(col.r, col.g, col.b, col.a * 0.72)

	# 2. Alert patrolling zombies within effective acoustic radius
	#    Sneaking (< 1.2m) NEVER alerts zombies in adjacent rooms or zombies facing away!
	var is_sneak_sound := (kind == "sneak" or max_radius < 1.2)
	var night_hearing_mult := 1.25 if (is_night and not is_sneak_sound) else 1.0
	var eff_radius := max_radius * night_hearing_mult
	var alerted_count := 0

	for zrec in zombies:
		var u: Node3D = zrec["unit"]
		if u == null or not is_instance_valid(u) or int(u.state) == ZombieUnitScript.State.DEAD:
			continue
		if is_sneak_sound:
			if str(zrec["room_id"]) != src_room:
				continue
			if (origin.x - u.position.x) * float(u.facing_dir_x) < 0.0:
				continue
		var zpos := u.position
		var dist_xy := Vector2(zpos.x - origin.x, (zpos.y - origin.y) * 1.35).length()
		var muffle := 1.0
		if int(zrec["floor"]) != src_floor:
			muffle = 1.35
		elif nav != null and not nav.has_unobstructed_same_floor_los(zpos, origin, src_floor):
			muffle = 1.25
		if dist_xy * muffle <= eff_radius:
			alerted_count += 1
			zrec["inv_pos"] = Vector3(origin.x, floor_y, float(src_reg.get("walk_z", origin.z)))
			zrec["inv_room"] = src_room
			zrec["alert_t"] = 7.5
			if str(zrec["mode"]) != "chase":
				_set_zombie_mode(zrec, "alert")
			_recompute_zombie_path(zrec, zrec["inv_room"], zrec["inv_pos"])

	return alerted_count


func notify_survivor_entered_hiding(survivor: CharacterBody3D) -> void:
	if survivor == null:
		return
	target_combat_zombie_id = ""
	_active_swing_target_zid = ""
	for zrec in zombies:
		var u: Node3D = zrec["unit"]
		if u == null or not is_instance_valid(u) or int(u.state) == ZombieUnitScript.State.DEAD:
			continue
		var sees_entry := false
		if str(zrec["mode"]) == "chase" and int(zrec["floor"]) == int(survivor.current_floor):
			var d := absf(u.position.x - survivor.position.x)
			if d <= 2.4 and nav != null and nav.has_unobstructed_same_floor_los(u.position, survivor.position, int(survivor.current_floor)):
				sees_entry = true
		zrec["saw_hide"] = sees_entry
		if not sees_entry and str(zrec["mode"]) == "chase":
			zrec["inv_pos"] = survivor.position
			zrec["inv_room"] = survivor.current_region_id
			zrec["alert_t"] = 5.0
			_set_zombie_mode(zrec, "alert")


func notify_survivor_exited_hiding() -> void:
	for zrec in zombies:
		zrec["saw_hide"] = false


func can_zombie_spot_survivor(zrec: Dictionary, survivor: CharacterBody3D) -> bool:
	if survivor == null or survivor.is_dead:
		return false
	var u: Node3D = zrec["unit"]
	if u == null or not is_instance_valid(u) or int(u.state) == ZombieUnitScript.State.DEAD:
		return false

	if survivor.is_hidden_in_spot and not bool(zrec.get("saw_hide", false)):
		return false

	if int(zrec["floor"]) != int(survivor.current_floor):
		return false
	if nav != null and not bool(nav.are_positions_in_open_melee_contact(str(zrec["room_id"]), u.position, survivor.current_region_id, survivor.position)):
		return false

	var dx := survivor.position.x - u.position.x
	var dist_x := absf(dx)
	# When sneaking behind a zombie's back, you can creep up to 0.72m without automatic rear bump-detection!
	var rear_bump_dist := 0.68 if survivor.sneak_mode else 1.15
	if dist_x <= rear_bump_dist:
		return true

	if dx * float(u.facing_dir_x) < -0.2:
		return false

	var is_night := (lighting != null and bool(lighting.is_night_hour))
	var base_sight := 3.7 if is_night else 5.4
	if survivor.sneak_mode:
		base_sight *= 0.68
	if lighting != null:
		base_sight += float(lighting.get_zombie_detection_bonus_from_flashlight())
	return dist_x <= base_sight


func step_ai_and_ripples(
	delta: float,
	time_scale: float,
	survivor: CharacterBody3D,
	equipped_weapon: Dictionary,
	is_night: bool,
	ambient_audio: Node = null
) -> void:
	_step_ripple_visuals(delta)
	if time_scale <= 0.001 or survivor == null:
		return

	# Brief 0.04s hit-stop freeze on melee impact for visceral weight!
	if combat_hitstop_timer > 0.0:
		combat_hitstop_timer = maxf(0.0, combat_hitstop_timer - delta)
		if combat_hitstop_timer > 0.0:
			return

	var sim_dt := delta * time_scale

	# 1. Floor-Projected Survivor Footstep Sound Ripples (Sneak < 1.2m, Walk ~2.8m, Run ~8.4m)
	if not bool(survivor.is_hidden_in_spot) and float(survivor._current_speed) > 0.20 and not (survivor._path as Array).is_empty():
		var sprinting: bool = bool(survivor._is_running) and float(survivor.energy) > 15.0 and float(survivor.health) >= 45.0
		if sprinting:
			_run_ripple_accum += sim_dt
			if _run_ripple_accum >= 0.46:
				_run_ripple_accum = 0.0
				emit_sound_ripple(survivor.position, NOISE_RADIUS_RUN, "run", is_night)
		elif survivor.sneak_mode:
			_sneak_ripple_accum += sim_dt
			if _sneak_ripple_accum >= 1.50:
				_sneak_ripple_accum = 0.0
				emit_sound_ripple(survivor.position, NOISE_RADIUS_SNEAK, "sneak", is_night)
		else:
			_walk_ripple_accum += sim_dt
			if _walk_ripple_accum >= 1.05:
				_walk_ripple_accum = 0.0
				emit_sound_ripple(survivor.position, NOISE_RADIUS_WALK, "walk", is_night)

	# 2. Check if Survivor's Synchronized Melee Swing / Punch Reached its 42% Impact Frame!
	if survivor.has_method("consume_pending_melee_impact") and bool(survivor.consume_pending_melee_impact()):
		var target_rec := get_zombie_record(_active_swing_target_zid if _active_swing_target_zid != "" else target_combat_zombie_id)
		if not target_rec.is_empty():
			var tu: Node3D = target_rec["unit"]
			if tu != null and is_instance_valid(tu) and int(tu.state) != ZombieUnitScript.State.DEAD:
				var surv_can_reach: bool = (
					int(target_rec["floor"]) == int(survivor.current_floor)
					and absf(tu.position.x - survivor.position.x) <= 1.55
					and (nav == null or bool(nav.are_positions_in_open_melee_contact(str(target_rec["room_id"]), tu.position, survivor.current_region_id, survivor.position)))
				)
				if surv_can_reach:
					_execute_survivor_melee_strike(survivor, target_rec, equipped_weapon, is_night, ambient_audio)

	# 3. Step Each Patrolling / Alert / Chasing Zombie + Synchronized Animated Melee Exchanges (ZERO Ghost or Through-Door Combat!)
	close_combat_threat_active = false
	for zrec in zombies:
		var u: Node3D = zrec["unit"]
		if u == null or not is_instance_valid(u):
			continue
		# Guarantee Z >= +0.45m strictly in front of Layer 2 building cutaway plate (Z = -0.55m)!
		if u.position.z < 0.40:
			u.position.z = 0.45
		if int(u.state) == ZombieUnitScript.State.DEAD:
			u.is_moving_horizontally = false
			u.visible = (lighting == null or lighting.is_room_currently_visible(str(zrec["room_id"])) or lighting.is_room_explored(str(zrec["room_id"])))
			if u.has_method("set_peek_lurker_reveal"):
				u.set_peek_lurker_reveal(false)
			u.step_visual_animation(delta, time_scale)
			continue

		if nav != null:
			var zreg: Dictionary = nav.resolve_region_for_world_pos(u.position)
			if not zreg.is_empty():
				zrec["room_id"] = str(zreg["id"])
				zrec["floor"] = int(zreg["floor"])

		var z_room_str := str(zrec["room_id"])
		var same_room_as_survivor: bool = (z_room_str == str(survivor.current_region_id))
		var room_revealed: bool = same_room_as_survivor or (lighting == null or bool(lighting.is_room_currently_visible(z_room_str)))
		u.visible = room_revealed

		# Door-Peeking Lurker Silhouette + '?' Warning Icon when peeking into an adjacent unopened room!
		var peek_lurking: bool = (
			not same_room_as_survivor
			and lighting != null
			and lighting.has_method("is_room_being_peeked")
			and bool(lighting.is_room_being_peeked(z_room_str))
		)
		if u.has_method("set_peek_lurker_reveal"):
			u.set_peek_lurker_reveal(peek_lurking)

		if u.attack_cooldown > 0.0:
			u.attack_cooldown = maxf(0.0, u.attack_cooldown - sim_dt)

		var spots_now := can_zombie_spot_survivor(zrec, survivor)
		if spots_now:
			if str(zrec["mode"]) != "chase":
				_set_zombie_mode(zrec, "chase")
			zrec["inv_pos"] = survivor.position
			zrec["inv_room"] = survivor.current_region_id
			zrec["alert_t"] = 6.5

		var mode := str(zrec["mode"])
		var zid_str := str(zrec["id"])
		var is_locked_melee: bool = (target_combat_zombie_id == zid_str)
		var open_melee_contact: bool = (
			(not bool(survivor.is_hidden_in_spot) or bool(zrec.get("saw_hide", false)))
			and int(zrec["floor"]) == int(survivor.current_floor)
			and (nav == null or bool(nav.are_positions_in_open_melee_contact(z_room_str, u.position, survivor.current_region_id, survivor.position)))
		)
		var is_nearby_threat: bool = (
			mode in ["alert", "chase"]
			and open_melee_contact
			and absf(u.position.x - survivor.position.x) <= 3.5
		)
		if is_nearby_threat:
			close_combat_threat_active = true
		if u.has_method("set_combat_target_highlight"):
			u.set_combat_target_highlight((is_nearby_threat or (is_locked_melee and open_melee_contact)) and u.visible, is_locked_melee)

		var dist_x := absf(u.position.x - survivor.position.x)
		var engaged_melee_range: bool = open_melee_contact and dist_x <= 1.24 and (mode == "chase" or is_locked_melee)

		# Immediately cancel any zombie wind-up if a door was shut between them or they are on different floors!
		if not open_melee_contact and bool(u.is_attack_swing_in_progress()):
			u._attack_anim_active = false
			u._pending_impact_hit = false
			u.state = ZombieUnitScript.State.SHAMBLING

		if engaged_melee_range or (open_melee_contact and bool(u.is_attack_swing_in_progress())):
			u.visible = true
			u.is_moving_horizontally = false
			u.set_facing_dir_x(survivor.position.x - u.position.x)
			if mode != "chase":
				_set_zombie_mode(zrec, "chase")

			# Start zombie wind-up -> claw slash animation (ZERO instant proximity or through-door damage!)
			if engaged_melee_range and u.attack_cooldown <= 0.0 and not bool(u.is_attack_swing_in_progress()):
				if bool(u.trigger_attack_swing()):
					u.attack_cooldown = 1.48

			# Start survivor wind-up -> melee_swing / melee_punch animation when targeting or defending in melee!
			var eq_is_firearm := bool(equipped_weapon.get("is_firearm", false))
			var eq_has_ammo := int(equipped_weapon.get("ammo_count", 0)) > 0
			var surv_wants_strike: bool = engaged_melee_range and (is_locked_melee or survivor._path.is_empty()) and (not eq_is_firearm or not eq_has_ammo)
			if surv_wants_strike and survivor.combat_cooldown <= 0.0 and not bool(survivor.is_melee_anim_in_progress()):
				var armed := (str(equipped_weapon.get("id", "")) != "") and (not eq_is_firearm)
				if bool(survivor.start_melee_attack_anim(armed, u.position.x)):
					_active_swing_target_zid = zid_str
					survivor.combat_cooldown = 0.86
		else:
			u.state = ZombieUnitScript.State.SHAMBLING
			if mode == "chase":
				if not spots_now:
					zrec["alert_t"] = float(zrec["alert_t"]) - sim_dt
					if float(zrec["alert_t"]) <= 0.0:
						_set_zombie_mode(zrec, "alert")
						zrec["alert_t"] = 4.0
				var chase_spd := 1.96 if is_night else 1.74
				_step_zombie_toward_goal(zrec, survivor.current_region_id if spots_now else str(zrec["inv_room"]), survivor.position if spots_now else (zrec["inv_pos"] as Vector3), chase_spd, sim_dt)
			elif mode == "alert":
				zrec["alert_t"] = float(zrec["alert_t"]) - sim_dt
				var arrived := _step_zombie_toward_goal(zrec, str(zrec["inv_room"]), zrec["inv_pos"] as Vector3, 1.18, sim_dt)
				if arrived or float(zrec["alert_t"]) <= 0.0:
					u.is_moving_horizontally = false
					if float(zrec["alert_t"]) <= 0.0:
						_set_zombie_mode(zrec, "patrol")
			else:
				_step_zombie_patrol(zrec, sim_dt)

		# Advance zombie skeletal / procedural animation (which advances _attack_anim_elapsed & fires 42% impact!)
		u.step_visual_animation(delta, time_scale)

		# Resolve zombie claw strike STRICTLY at its 42% impact frame ONLY if open melee contact & visible (ZERO through-door / invisible damage!)
		if u.has_method("consume_pending_attack_impact") and bool(u.consume_pending_attack_impact()):
			var hit_lands: bool = (
				not survivor.is_dead
				and u.visible
				and open_melee_contact
				and absf(u.position.x - survivor.position.x) <= 1.42
			)
			if hit_lands:
				animated_combat_impacts_count += 1
				var def_red := clampf(float(survivor.profile.combat_defense_bonus) * 0.55, -0.10, 0.38) if survivor.profile != null else 0.0
				var hp_dmg := rng.randf_range(6.5, 11.0) * (1.0 - def_red) * (1.15 if is_night else 1.0)
				var inf_gain := rng.randf_range(4.0, 9.5) * (1.0 - maxf(0.0, def_red)) if rng.randf() < 0.45 else 0.0
				if survivor.has_method("apply_zombie_injury"):
					survivor.apply_zombie_injury(hp_dmg, inf_gain, 2.0)
				else:
					survivor.apply_stat_delta({"health": -hp_dmg, "infection": inf_gain, "morale": -2.0})
				if survivor.has_method("play_hit_recoil_anim"):
					survivor.play_hit_recoil_anim()
				if ambient_audio != null and ambient_audio.has_method("play_sfx"):
					ambient_audio.play_sfx("interact")
				var hit_pt := survivor.position + Vector3(0.0, 0.88, 0.12)
				_trigger_impact_spark_burst(hit_pt)
				combat_hitstop_timer = 0.035
				combat_impact_feedback.emit(hit_pt, false)
				survivor_attacked_by_zombie.emit(hp_dmg, inf_gain)
				survivor.check_vital_death(0.05)

	if target_combat_zombie_id != "":
		var tz := get_zombie_record(target_combat_zombie_id)
		if tz.is_empty() or int((tz["unit"] as Node3D).state) == ZombieUnitScript.State.DEAD:
			target_combat_zombie_id = ""


func _execute_survivor_melee_strike(
	survivor: CharacterBody3D,
	zrec: Dictionary,
	equipped_weapon: Dictionary,
	is_night: bool,
	ambient_audio: Node
) -> void:
	var u: Node3D = zrec["unit"]
	if u == null or not is_instance_valid(u) or int(u.state) == ZombieUnitScript.State.DEAD:
		return
	animated_combat_impacts_count += 1
	survivor.combat_cooldown = maxf(survivor.combat_cooldown, 0.82)
	var is_fallback_unarmed := bool(equipped_weapon.get("is_firearm", false))
	var base_dmg := 12.0 if is_fallback_unarmed else float(equipped_weapon.get("damage", 12.0))
	var noise_rad := 6.5 if is_fallback_unarmed else float(equipped_weapon.get("noise_radius", 6.5))
	var stam_cost := 3.0 if is_fallback_unarmed else float(equipped_weapon.get("stamina_cost", 3.0))
	if stam_cost > 0.0:
		survivor.apply_stat_delta({"energy": -stam_cost})
	var bonus := 1.0 + (float(survivor.profile.combat_defense_bonus) if survivor.profile != null else 0.0)
	var final_dmg := base_dmg * maxf(0.85, bonus)
	var dir_to_z := 1.0 if (u.position.x >= survivor.position.x) else -1.0
	survivor._target_yaw = PI * 0.5 if dir_to_z >= 0.0 else -PI * 0.5
	if ambient_audio != null and ambient_audio.has_method("play_sfx"):
		ambient_audio.play_sfx("repair")
	emit_sound_ripple(survivor.position, noise_rad, "sneak" if noise_rad < 1.2 else "combat", is_night)
	if str(zrec["mode"]) != "chase":
		_set_zombie_mode(zrec, "chase")

	var hit_pt := u.position + Vector3(0.0, 0.92, 0.14)
	_trigger_impact_spark_burst(hit_pt)
	combat_hitstop_timer = 0.04
	combat_impact_feedback.emit(hit_pt, (not is_fallback_unarmed) and str(equipped_weapon.get("id", "")) != "")

	var died: bool = u.apply_damage(final_dmg, dir_to_z)
	if died:
		zrec["mode"] = "dead"
		u.is_moving_horizontally = false
		if target_combat_zombie_id == str(zrec["id"]):
			target_combat_zombie_id = ""
		zombie_eliminated.emit(str(zrec["id"]), u.position, str(zrec["room_id"]))


func execute_survivor_firearm_shot(
	survivor: CharacterBody3D,
	zrec: Dictionary,
	firearm_info: Dictionary,
	is_night: bool,
	ambient_audio: Node
) -> Dictionary:
	var u: Node3D = zrec.get("unit")
	if survivor == null or u == null or not is_instance_valid(u) or int(u.state) == ZombieUnitScript.State.DEAD:
		return {"ok": false}
	firearm_shots_fired_count += 1
	animated_combat_impacts_count += 1
	survivor.combat_cooldown = maxf(survivor.combat_cooldown, 0.68)
	var dir_to_z := 1.0 if (u.position.x >= survivor.position.x) else -1.0
	if survivor.has_method("play_firearm_shot_recoil"):
		survivor.play_firearm_shot_recoil(u.position.x)

	# Muzzle flash at barrel tip
	if _muzzle_flash_light == null or not is_instance_valid(_muzzle_flash_light):
		_muzzle_flash_light = OmniLight3D.new()
		_muzzle_flash_light.name = "FirearmMuzzleFlashLight"
		_muzzle_flash_light.light_color = Color(1.0, 0.88, 0.62)
		_muzzle_flash_light.omni_range = 5.2
		_muzzle_flash_light.shadow_enabled = false
		add_child(_muzzle_flash_light)
	_muzzle_flash_light.position = survivor.position + Vector3(dir_to_z * 0.56, 1.12, 0.22)
	_muzzle_flash_light.light_energy = 4.2
	_muzzle_flash_light.visible = true
	_muzzle_flash_timer = 0.09

	var base_dmg := float(firearm_info.get("damage", 48.0))
	var ripple_m := float(firearm_info.get("gunshot_ripple_m", 14.0))
	if ambient_audio != null:
		if ambient_audio.has_method("play_sfx"):
			ambient_audio.play_sfx("breach")
		elif ambient_audio.has_method("play_ui_sfx"):
			ambient_audio.play_ui_sfx("confirm")
	var alerted := emit_sound_ripple(survivor.position, ripple_m, "gunshot", is_night)
	if str(zrec["mode"]) != "chase":
		_set_zombie_mode(zrec, "chase")

	var hit_pt := u.position + Vector3(0.0, 1.02, 0.16)
	_trigger_impact_spark_burst(hit_pt)
	combat_hitstop_timer = 0.03
	combat_impact_feedback.emit(hit_pt, true)

	var died: bool = u.apply_damage(base_dmg, dir_to_z)
	if died:
		zrec["mode"] = "dead"
		u.is_moving_horizontally = false
		if target_combat_zombie_id == str(zrec["id"]):
			target_combat_zombie_id = ""
		zombie_eliminated.emit(str(zrec["id"]), u.position, str(zrec["room_id"]))
	return {"ok": true, "damage": base_dmg, "killed": died, "ripple_m": ripple_m, "alerted_count": alerted}


func _step_zombie_patrol(zrec: Dictionary, sim_dt: float) -> void:
	var u: Node3D = zrec["unit"]
	var pause_t := float(zrec.get("pause_t", 0.0))
	if pause_t > 0.0:
		u.is_moving_horizontally = false
		zrec["pause_t"] = maxf(0.0, pause_t - sim_dt)
		return
	var pmin := float(zrec["patrol_min_x"])
	var pmax := float(zrec["patrol_max_x"])
	var pdir := float(zrec["patrol_dir"])
	var goal_x := pmax if pdir > 0.0 else pmin
	u.is_moving_horizontally = true
	u.set_facing_dir_x(pdir)
	u.position.x = move_toward(u.position.x, goal_x, 0.72 * sim_dt)
	if nav != null and nav.has_method("get_floor_y_at"):
		u.position.y = float(nav.get_floor_y_at(str(zrec["room_id"]), u.position.x))
	u.position.z = float(u.walk_z)
	if absf(u.position.x - goal_x) <= 0.06:
		zrec["patrol_dir"] = -pdir
		zrec["pause_t"] = 1.4
		u.is_moving_horizontally = false


func _recompute_zombie_path(zrec: Dictionary, goal_room: String, goal_pos: Vector3) -> void:
	if nav == null:
		return
	var u: Node3D = zrec["unit"]
	zrec["path"] = nav.compute_path(str(zrec["room_id"]), u.position, goal_room, goal_pos, false)


func _step_zombie_toward_goal(zrec: Dictionary, goal_room: String, goal_pos: Vector3, speed_mps: float, sim_dt: float) -> bool:
	var u: Node3D = zrec["unit"]
	var path: Array = zrec.get("path", [])
	if path.is_empty() or (path[path.size() - 1]["pos"] as Vector3).distance_to(goal_pos) > 1.2:
		_recompute_zombie_path(zrec, goal_room, goal_pos)
		path = zrec.get("path", [])
	if path.is_empty():
		u.is_moving_horizontally = false
		if int(zrec["floor"]) == int(nav.get_region(goal_room).get("floor", -99)):
			var reg: Dictionary = nav.get_region(str(zrec["room_id"]))
			if not reg.is_empty():
				var edge_x := float(reg["max_x"]) if goal_pos.x > u.position.x else float(reg["min_x"])
				if absf(u.position.x - edge_x) > 0.08:
					u.is_moving_horizontally = true
					u.set_facing_dir_x(edge_x - u.position.x)
					u.position.x = move_toward(u.position.x, edge_x, speed_mps * sim_dt)
					if nav != null and nav.has_method("get_floor_y_at"):
						u.position.y = float(nav.get_floor_y_at(str(zrec["room_id"]), u.position.x))
		return absf(u.position.x - goal_pos.x) <= 0.35 and absf(u.position.y - goal_pos.y) <= 0.35

	var node_info: Dictionary = path[0]
	var next_pt: Vector3 = node_info["pos"]
	var did := str(node_info.get("door_id", ""))
	if did != "" and nav != null:
		var dst: String = nav.get_door_state(did)
		if dst == "closed":
			if u.position.distance_to(next_pt) <= 0.65:
				u.is_moving_horizontally = false
				zrec["door_push_t"] = float(zrec.get("door_push_t", 0.0)) + sim_dt
				if float(zrec["door_push_t"]) >= 0.65:
					zrec["door_push_t"] = 0.0
					nav.set_door_state(did, "open")
					if level_builder != null and level_builder.has_method("update_door_visual"):
						level_builder.update_door_visual(did, "open")
					door_opened_by_zombie.emit(did)
				return false
		elif dst in ["locked", "rubble"]:
			u.is_moving_horizontally = false
			zrec["path"] = []
			return false

	var dx := next_pt.x - u.position.x
	if absf(dx) > 0.02:
		u.set_facing_dir_x(dx)
	u.is_moving_horizontally = true
	u.position = u.position.move_toward(next_pt, speed_mps * sim_dt)
	u.position.z = float(u.walk_z)
	if u.position.distance_to(next_pt) <= 0.08:
		path.pop_front()
		zrec["path"] = path
	return path.is_empty()


func _set_zombie_mode(zrec: Dictionary, new_mode: String) -> void:
	var prev := str(zrec.get("mode", "patrol"))
	if prev == new_mode:
		return
	zrec["mode"] = new_mode
	var u: Node3D = zrec["unit"]
	if u != null and is_instance_valid(u) and u.has_method("set_alert_indicator"):
		u.set_alert_indicator(new_mode)
	zombie_state_changed.emit(str(zrec["id"]), new_mode)


func _step_ripple_visuals(delta: float) -> void:
	if _muzzle_flash_timer > 0.0:
		_muzzle_flash_timer = maxf(0.0, _muzzle_flash_timer - delta)
		if _muzzle_flash_light != null and is_instance_valid(_muzzle_flash_light):
			_muzzle_flash_light.light_energy = 4.2 * (_muzzle_flash_timer / 0.09)
			if _muzzle_flash_timer <= 0.0:
				_muzzle_flash_light.visible = false
	for slot in _ripple_pool:
		if not bool(slot["active"]):
			continue
		var el := float(slot["elapsed"]) + delta
		var dur := float(slot["duration"])
		if el >= dur:
			slot["active"] = false
			(slot["mesh"] as MeshInstance3D).visible = false
			continue
		slot["elapsed"] = el
		var t := clampf(el / maxf(0.1, dur), 0.0, 1.0)
		var eased := 1.0 - pow(1.0 - t, 2.2)
		var r := lerpf(0.22, float(slot["max_radius"]), eased)
		var mi: MeshInstance3D = slot["mesh"]
		mi.scale = Vector3(r, 1.0, r)
		var pulse := 1.0 + 0.08 * sin(el * 20.0)
		var fade := pow(1.0 - t, 1.15) * pulse
		var bc: Color = slot["base_color"]
		var mat: StandardMaterial3D = slot["mat"]
		mat.albedo_color = Color(bc.r, bc.g, bc.b, clampf(bc.a * fade, 0.0, 0.24))
		var imat: StandardMaterial3D = slot["inner_mat"]
		imat.albedo_color = Color(bc.r, bc.g, bc.b, clampf(bc.a * 0.72 * fade, 0.0, 0.19))
