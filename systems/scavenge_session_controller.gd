extends Node3D

# V0.7.0 Real-Time 2.5D Playable Scavenging Session Controller.
# Orchestrates:
# - Procedural 2.5D cutaway building generation (ScavengeLevelBuilder + ScavengeNavigation)
# - Room Fog of War, 24/7 Hourly Lighting & Directional Flashlight Cone (ScavengeLighting)
# - Visible 2.5D Sound Ripples, Shadow Hiding Spots & Patrolling 3D Zombies (ScavengeAIManager)
# - Tap-to-walk / Double-tap-to-run SurvivorController reuse + Physical Prop radial searching
# - Compact Side-by-Side Loot & Backpack Transfer Overlay + Physical Exit Zone extraction back to Train.

signal session_started(city_id: String, district_id: String)
signal session_completed(report: Dictionary)
signal notification_requested(msg: String)

const ScavengeNavScript := preload("res://systems/scavenge_navigation.gd")
const ScavengeBuilderScript := preload("res://systems/scavenge_level_builder.gd")
const ScavengeLightingScript := preload("res://systems/scavenge_lighting.gd")
const ScavengeAIScript := preload("res://systems/scavenge_ai_manager.gd")
const SurvivorControllerScript := preload("res://scripts/survivor_controller.gd")
const ItemDB := preload("res://data/item_database.gd")

const WEAPON_PRIORITY: Array[Array] = [
	["hunting_rifle", 78.0],
	["pistol_9mm", 48.0],
	["fire_axe", 44.0],
	["crowbar", 36.0],
	["machete", 34.0],
	["police_baton", 34.0],
	["railway_wrench", 32.0],
	["combat_knife", 26.0],
	["mechanical_tools", 24.0],
	["kitchen_knife", 18.0],
]

var main: Node
var coordinator: Node
var hud: Control

var nav: Node
var level_builder: Node3D
var lighting: Node3D
var ai_manager: Node3D
var scavenge_survivor: CharacterBody3D

var dest_ring: MeshInstance3D
var exit_guide_strip: MeshInstance3D
var hiding_veil_particles: CPUParticles3D
var _dest_ring_timer: float = 0.0
var _exit_guide_timer: float = 0.0

var session_active: bool = false
var active_city_id: String = ""
var active_district_id: String = ""
var active_district_def: Dictionary = {}
var lead_train_survivor: CharacterBody3D
var partner_train_survivor: CharacterBody3D

var _start_stats: Dictionary = {}
var _elapsed_game_hours: float = 0.0
var _containers_searched_count: int = 0
var _locks_opened_count: int = 0
var _noise_peak: float = 12.0
var _found_blocker_key: bool = false
var _found_trader: bool = false
var _suffered_injury: bool = false
var _explored_building_once: bool = false
var _wants_exit: bool = false
var _death_collapse_active: bool = false
var _death_collapse_timer: float = 0.0
var _death_collapse_cause: String = ""
var _last_attack_was_zombie: bool = false

var _selected_weapon_idx: int = 0
var last_dry_fire_blocked: bool = false
var dry_fire_count: int = 0
var _pending_prop_interaction: Dictionary = {}  # {prop_id, action, approach_pos, room_id}
var _searching_prop_id: String = ""
var _ground_drop_loot: Dictionary = {}
var _hud_refresh_accum: float = 0.0


func _ready() -> void:
	visible = false

	nav = ScavengeNavScript.new()
	nav.name = "ScavengeNavigation"
	add_child(nav)

	level_builder = ScavengeBuilderScript.new()
	level_builder.name = "ScavengeLevelBuilder"
	add_child(level_builder)

	lighting = ScavengeLightingScript.new()
	lighting.name = "ScavengeLighting"
	add_child(lighting)

	ai_manager = ScavengeAIScript.new()
	ai_manager.name = "ScavengeAIManager"
	add_child(ai_manager)
	ai_manager.survivor_attacked_by_zombie.connect(_on_survivor_attacked_by_zombie)
	ai_manager.zombie_eliminated.connect(_on_zombie_eliminated)
	ai_manager.combat_impact_feedback.connect(_on_combat_impact_feedback)

	_build_feedback_meshes()


func _build_feedback_meshes() -> void:
	dest_ring = MeshInstance3D.new()
	dest_ring.name = "ScavengeDestRing"
	var dt := TorusMesh.new()
	dt.inner_radius = 0.16
	dt.outer_radius = 0.22
	dt.rings = 18
	dt.ring_segments = 6
	dest_ring.mesh = dt
	var dmat := StandardMaterial3D.new()
	dmat.albedo_color = Color(0.94, 0.90, 0.80, 0.86)
	dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dest_ring.material_override = dmat
	dest_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dest_ring.visible = false
	add_child(dest_ring)

	exit_guide_strip = MeshInstance3D.new()
	exit_guide_strip.name = "ExitGuideBeaconStrip"
	var bm := BoxMesh.new()
	bm.size = Vector3(5.6, 0.04, 0.22)
	exit_guide_strip.mesh = bm
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(0.46, 0.96, 0.60, 0.72)
	gmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	exit_guide_strip.material_override = gmat
	exit_guide_strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	exit_guide_strip.visible = false
	add_child(exit_guide_strip)

	hiding_veil_particles = CPUParticles3D.new()
	hiding_veil_particles.name = "HidingShadowVeilParticles"
	hiding_veil_particles.amount = 18
	hiding_veil_particles.lifetime = 1.25
	hiding_veil_particles.preprocess = 0.3
	hiding_veil_particles.local_coords = true
	hiding_veil_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	hiding_veil_particles.emission_box_extents = Vector3(0.44, 0.76, 0.26)
	hiding_veil_particles.direction = Vector3(0.0, 1.0, 0.0)
	hiding_veil_particles.spread = 110.0
	hiding_veil_particles.gravity = Vector3(0.0, 0.05, 0.0)
	hiding_veil_particles.initial_velocity_min = 0.03
	hiding_veil_particles.initial_velocity_max = 0.11
	var veil_q := QuadMesh.new()
	veil_q.size = Vector2(0.20, 0.20)
	var veil_mat := StandardMaterial3D.new()
	veil_mat.albedo_color = Color(0.024, 0.030, 0.042, 0.48)
	veil_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	veil_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	veil_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	veil_mat.render_priority = 11
	veil_q.material = veil_mat
	hiding_veil_particles.mesh = veil_q
	hiding_veil_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hiding_veil_particles.emitting = false
	hiding_veil_particles.visible = false
	add_child(hiding_veil_particles)


func bind_context(main_ref: Node, coord_ref: Node, hud_ref: Control) -> void:
	main = main_ref
	coordinator = coord_ref
	hud = hud_ref
	if hud != null:
		hud.prop_marker_tapped.connect(_on_prop_marker_tapped)
		hud.door_action_selected.connect(execute_door_action)
		hud.sneak_toggled.connect(toggle_sneak_mode)
		hud.flashlight_toggled.connect(toggle_flashlight)
		hud.return_to_train_guided.connect(command_return_to_exit_zone)
		hud.pause_toggled.connect(_on_pause_toggled)
		hud.weapon_cycled.connect(cycle_equipped_weapon)
		hud.medkit_used.connect(use_field_medkit)
		hud.backpack_toggled.connect(open_backpack_overlay)
		hud.loot_take_requested.connect(_on_loot_take_requested)
		hud.loot_take_all_requested.connect(_on_loot_take_all_requested)
		hud.loot_drop_requested.connect(_on_loot_drop_requested)
		notification_requested.connect(func(m: String) -> void: hud.show_toast(m))


func is_active() -> bool:
	return session_active


func get_time_scale_modifier() -> float:
	if session_active and hud != null and bool(hud.is_loot_overlay_open()):
		return 0.15
	return 1.0


func start_playable_session(
	city_id: String,
	district_id: String,
	gear_counts: Dictionary,
	lead_surv: CharacterBody3D,
	partner_surv: CharacterBody3D = null
) -> Dictionary:
	if session_active or main == null or main.scavenging_manager == null:
		return {"ok": false, "reason": tr("EXP_ERR_ALREADY_AWAY")}

	var start_res: Dictionary = main.scavenging_manager.start_district_expedition(
		city_id,
		district_id,
		gear_counts,
		coordinator.city_manager,
		main.locomotive_system,
		main.inventory_system,
		lead_surv,
		main.day_night,
		partner_surv
	)
	if not bool(start_res.get("ok", false)):
		return start_res

	active_city_id = city_id
	active_district_id = district_id
	active_district_def = coordinator.city_manager.get_district(city_id, district_id)
	active_district_def["city_id"] = city_id
	lead_train_survivor = lead_surv
	partner_train_survivor = partner_surv

	_elapsed_game_hours = 0.0
	_containers_searched_count = 0
	_locks_opened_count = 0
	_noise_peak = 12.0
	_found_blocker_key = false
	_found_trader = false
	_suffered_injury = false
	_explored_building_once = false
	_wants_exit = false
	_death_collapse_active = false
	_death_collapse_timer = 0.0
	_death_collapse_cause = ""
	_last_attack_was_zombie = false
	_selected_weapon_idx = 0
	_pending_prop_interaction.clear()
	_searching_prop_id = ""
	_ground_drop_loot.clear()

	_start_stats = {
		"health": lead_surv.health,
		"energy": lead_surv.energy,
		"satiety": lead_surv.satiety,
		"hydration": lead_surv.hydration,
		"morale": lead_surv.morale,
		"infection": lead_surv.infection,
		"body_temp_c": lead_surv.body_temp_c,
	}

	# 1. Build 2.5D Procedural Cutaway Level & Multi-Floor Navigation Graph
	var rng: RandomNumberGenerator = main.scavenging_manager.rng
	var build_info: Dictionary = level_builder.build_district_level(active_district_def, nav, rng)

	# 2. Configure Fog of War, 24/7 Hourly Lighting, Flickering Amber Lamps & Dusty Flashlight Cone
	#    V0.8.5: Every scavenging survivor carries a working tactical/dynamo torch on expedition start!
	var cur_h: float = float(main.day_night.current_hour) if main.day_night != null else 12.0
	var has_flash := has_working_flashlight()
	lighting.setup_for_level(level_builder.rooms_meta, nav, has_flash, cur_h, level_builder.amber_lamp_anchors)

	# 3. Spawn Real 3D Patrolling Zombies & Sound Ripple Pool
	ai_manager.setup_for_level(level_builder, nav, lighting, rng, lighting.is_night_hour)

	# 4. Spawn Playable 2.5D Scavenge Survivor reusing exact SurvivorController + tap/double-tap controls!
	if scavenge_survivor != null and is_instance_valid(scavenge_survivor):
		remove_child(scavenge_survivor)
		scavenge_survivor.free()
		scavenge_survivor = null

	scavenge_survivor = SurvivorControllerScript.new()
	scavenge_survivor.name = "ScavengePlayableSurvivor"
	add_child(scavenge_survivor)
	var sp_pos: Vector3 = build_info["spawn_pos"]
	scavenge_survivor.initialize_survivor(lead_surv.profile, nav, "room_yard", sp_pos)
	scavenge_survivor.health = lead_surv.health
	scavenge_survivor.energy = lead_surv.energy
	scavenge_survivor.satiety = lead_surv.satiety
	scavenge_survivor.hydration = lead_surv.hydration
	scavenge_survivor.morale = lead_surv.morale
	scavenge_survivor.infection = lead_surv.infection
	scavenge_survivor.body_temp_c = lead_surv.body_temp_c
	scavenge_survivor.wound_state = str(lead_surv.wound_state) if "wound_state" in lead_surv else "none"
	scavenge_survivor.zombie_bite_count = int(lead_surv.zombie_bite_count) if "zombie_bite_count" in lead_surv else 0
	if "hours_without_sleep" in lead_surv and "hours_without_sleep" in scavenge_survivor:
		scavenge_survivor.hours_without_sleep = float(lead_surv.hours_without_sleep)
		scavenge_survivor.madness_hours = float(lead_surv.madness_hours)
		scavenge_survivor.update_psych_state()
	scavenge_survivor.set_selected(true)
	scavenge_survivor.action_completed.connect(_on_survivor_search_action_completed)
	scavenge_survivor.action_cancelled.connect(func(_lbl: String) -> void:
		_searching_prop_id = ""
	)
	scavenge_survivor.survivor_died.connect(_on_scavenge_survivor_died)
	if main.ambient_audio != null:
		scavenge_survivor.sfx_requested.connect(main.ambient_audio.play_sfx)
		if main.ambient_audio.has_method("play_footstep"):
			scavenge_survivor.footstep_triggered.connect(main.ambient_audio.play_footstep)

	visible = true
	session_active = true

	# V0.8.6 Pillar 2: Normalize every spawned Tripo zombie to exact 0.98 * survivor_world_height
	# via live global_transform visual AABB (evaluated AFTER scene tree attachment & standing idle pose) + Z-plane lock!
	scavenge_survivor.get_visual_world_height(true)
	ai_manager.sync_zombie_heights_to_survivor(scavenge_survivor)
	_sync_survivor_hand_equipment()

	# 5. Switch View from Parked 8-Unit Train to 2.5D Playable District & Frame Wide Diorama CameraRig!
	_apply_scene_mode_visibility(true)
	if main.camera_rig != null:
		if level_builder.is_diorama_level and main.camera_rig.has_method("configure_for_scavenge_diorama"):
			main.camera_rig.configure_for_scavenge_diorama(
				level_builder.active_backdrop_rect,
				level_builder.active_building_rect,
				sp_pos.x + 5.2,
				level_builder.active_num_stories,
				level_builder.active_backdrop_native_aspect
			)
		else:
			var lbounds: AABB = build_info["bounds"]
			main.camera_rig.configure_for_train(lbounds, sp_pos.x + 3.0)
			main.camera_rig.focus_world_position(sp_pos + Vector3(2.2, 0.8, 0.0), true)
		main.camera_rig.input_enabled = true

	# 6. Initialize TWOM Scavenge HUD & Floating Prop Markers
	if hud != null:
		hud.visible = true
		hud.rebuild_prop_markers(level_builder.props)
		_refresh_hud_now()

	lighting.step_lighting_and_fog(0.05, cur_h, scavenge_survivor.position, scavenge_survivor.current_region_id, 1.0, false)
	session_started.emit(city_id, district_id)
	return {"ok": true, "expedition": main.scavenging_manager.get_active_expedition()}


func _apply_scene_mode_visibility(in_scavenge: bool) -> void:
	if main == null:
		return
	if main.train_pivot != null:
		main.train_pivot.visible = not in_scavenge
	if main.exterior_world != null:
		main.exterior_world.visible = not in_scavenge
	if main.gameplay_hud_root != null:
		main.gameplay_hud_root.visible = not in_scavenge
	if main.marker_container != null:
		main.marker_container.visible = not in_scavenge
	if hud != null:
		hud.visible = in_scavenge


func step_session(delta: float, time_scale: float, game_hours_delta: float, is_raining: bool) -> void:
	if not session_active or scavenge_survivor == null:
		return

	# V0.7.1: Handle 0.8s collapse feedback cleanly when scavenging survivor dies (HP <= 0 / Infection >= 100 / Body Temp <= 34.0)
	if _death_collapse_active:
		_death_collapse_timer -= maxf(delta, 0.016)
		if scavenge_survivor != null and is_instance_valid(scavenge_survivor) and scavenge_survivor.model_pivot != null:
			var t_col := clampf(1.0 - (_death_collapse_timer / 0.80), 0.0, 1.0)
			scavenge_survivor.visible = true
			scavenge_survivor.model_pivot.rotation.z = lerpf(0.0, 1.48, t_col)
			scavenge_survivor.model_pivot.position.y = lerpf(0.0, 0.14, t_col)
		if _death_collapse_timer <= 0.0:
			finalize_scavenge_death_now()
		return

	var eff_scale := time_scale * get_time_scale_modifier()
	_elapsed_game_hours += game_hours_delta

	var cur_h: float = float(main.day_night.current_hour) if (main != null and main.day_night != null) else 12.0
	var is_night := (cur_h < 6.0 or cur_h >= 18.0)

	if level_builder != null and level_builder.has_method("step_diorama_parallax"):
		var cam_px := float(main.camera_rig.get_current_pan_x()) if (main != null and main.camera_rig != null and main.camera_rig.has_method("get_current_pan_x")) else 0.0
		level_builder.step_diorama_parallax(cam_px, is_night)

	# Outdoor / unheated ruined building ambient temperature (colder at night!)
	var env_temp_c := 7.0 if is_night else 14.5
	if coordinator != null and coordinator.utilities_manager != null:
		env_temp_c = float(coordinator.utilities_manager.exterior_temp_c) + (2.5 if is_night else 5.5)

	# 1. Step Playable Survivor Movement, Animations & Vitals (pauses briefly during 0.04s melee hit-stop!)
	_sync_survivor_hand_equipment()
	scavenge_survivor.set_night_readability_factor(0.75 if is_night else 0.25)
	if float(ai_manager.combat_hitstop_timer) <= 0.0:
		scavenge_survivor.step_controller(delta, eff_scale, is_raining and scavenge_survivor.current_region_id == "room_yard", is_night, env_temp_c)
	if not session_active or _death_collapse_active:
		return
	if _check_and_intercept_fatal_vitals():
		return

	if scavenge_survivor.current_region_id != "room_yard":
		_explored_building_once = true

	# 2. Auto-open unlocked closed doors when survivor walks across threshold
	_check_survivor_door_threshold(is_night)

	# 3. Track melee pursuit if player tapped a moving zombie
	_step_combat_pursuit()

	# 4. Trigger pending prop interaction once survivor arrives at prop approach_pos
	_check_pending_prop_arrival(is_night)

	# 5. Update Fog of War, Line of Sight & Directional 2.5D Flashlight Cone
	var facing_x := sin(scavenge_survivor._facing_yaw)
	if absf(facing_x) < 0.08:
		facing_x = 1.0
	lighting.set_flashlight_available(has_working_flashlight())
	lighting.step_lighting_and_fog(
		delta,
		cur_h,
		scavenge_survivor.position,
		scavenge_survivor.current_region_id,
		facing_x,
		scavenge_survivor.is_hidden_in_spot
	)
	_sync_hiding_veil_visual()

	# 6. Step Sound Ripples & Patrolling 3D Zombies
	var weapon_info := get_equipped_weapon_info()
	ai_manager.step_ai_and_ripples(
		delta,
		eff_scale,
		scavenge_survivor,
		weapon_info,
		is_night,
		main.ambient_audio if main != null else null
	)
	if not session_active or _death_collapse_active:
		return
	if _check_and_intercept_fatal_vitals():
		return

	# 7. Check Physical Exit Zone Extraction (Survivor MUST physically reach Exit Zone!)
	if (_wants_exit or _explored_building_once) and int(scavenge_survivor.current_floor) == 0:
		if scavenge_survivor.position.x <= level_builder.exit_max_x + 0.15 and scavenge_survivor.current_region_id == "room_yard":
			complete_exit_to_train()
			return

	# 8. Feedback Rings & Projected TWOM World Markers
	if _dest_ring_timer > 0.0:
		_dest_ring_timer -= delta
		if _dest_ring_timer <= 0.0 and dest_ring != null:
			dest_ring.visible = false

	if _exit_guide_timer > 0.0:
		_exit_guide_timer -= delta
		if exit_guide_strip != null:
			exit_guide_strip.visible = (_exit_guide_timer > 0.0)
			exit_guide_strip.position = Vector3(
				lerpf(level_builder.exit_pos.x + 2.8, minf(scavenge_survivor.position.x, -11.5), 0.35),
				level_builder.BASE_FLOOR_Y + 0.04,
				level_builder.WALK_Z + 0.25
			)

	if hud != null and main != null and main.camera_rig != null and main.camera_rig.camera != null:
		var combat_suppress: bool = bool(ai_manager.close_combat_threat_active)
		if combat_suppress and bool(hud.is_loot_overlay_open()):
			hud.close_loot_overlay()
		var prog := 0.0
		var rem_s := 0.0
		if _searching_prop_id != "" and str(scavenge_survivor.get_active_station_id()) != "":
			prog = float(scavenge_survivor.get_current_action_progress())
			rem_s = float(scavenge_survivor.get_current_action_remaining_sec())
		hud.update_projected_markers(
			main.camera_rig.camera,
			level_builder.props,
			nav,
			lighting,
			scavenge_survivor,
			_searching_prop_id,
			prog,
			rem_s,
			combat_suppress
		)

	if hud != null:
		hud.step_toast(delta)
	_hud_refresh_accum += delta
	if _hud_refresh_accum >= 0.20:
		_hud_refresh_accum = 0.0
		_refresh_hud_now()


func handle_viewport_tap(screen_pos: Vector2, is_double_tap: bool) -> void:
	if not session_active or _death_collapse_active or scavenge_survivor == null or main == null or main.camera_rig == null or main.camera_rig.camera == null:
		return
	if hud != null:
		if bool(hud.is_loot_overlay_open()):
			return
		hud.close_door_popover()

	var cam: Camera3D = main.camera_rig.camera
	var ray_origin := cam.project_ray_origin(screen_pos)
	var ray_dir := cam.project_ray_normal(screen_pos)
	var space := get_world_3d().direct_space_state
	var walk_plane := Plane(Vector3(0.0, 0.0, 1.0), level_builder.WALK_Z)
	var plane_hit_v: Variant = walk_plane.intersects_ray(ray_origin, ray_dir)
	var has_plane_pt := (plane_hit_v != null)
	var plane_pt: Vector3 = (plane_hit_v as Vector3) if has_plane_pt else Vector3.ZERO
	var in_close_combat: bool = bool(ai_manager.has_nearby_combat_threat(scavenge_survivor, 3.5))

	# 0. Clean Disengage / Flee Ergonomics: Double-tapping empty floor away from zombies immediately breaks melee lock & sprints away!
	if is_double_tap and has_plane_pt:
		var z_near_dt: String = str(ai_manager.find_priority_threat_zombie_near_point(plane_pt, scavenge_survivor, 0.62))
		if z_near_dt == "":
			var proj_flee: Dictionary = nav.project_screen_point_to_floor(cam, screen_pos)
			if bool(proj_flee.get("hit", false)):
				disengage_combat_and_flee(str(proj_flee["region_id"]), proj_flee["position"] as Vector3)
				return

	# 1. Layer 8 Raycast + Priority Close-Combat Snap: Tap a Patrolling/Alert/Chasing 3D Zombie to Engage Melee!
	var z_q := PhysicsRayQueryParameters3D.create(ray_origin, ray_origin + ray_dir * 80.0, 8)
	z_q.collide_with_areas = true
	z_q.collide_with_bodies = false
	var z_hit := space.intersect_ray(z_q)
	if not z_hit.is_empty():
		var zcol: Object = z_hit.get("collider")
		if zcol != null and zcol.has_meta("scavenge_zombie_id"):
			var zid := str(zcol.get_meta("scavenge_zombie_id"))
			command_attack_zombie(zid, is_double_tap)
			return
	if in_close_combat and has_plane_pt:
		var snap_zid: String = str(ai_manager.find_priority_threat_zombie_near_point(plane_pt, scavenge_survivor, 0.92))
		if snap_zid != "":
			command_attack_zombie(snap_zid, is_double_tap)
			return

	# 2. Layer 2 Raycast: Tap Physical Prop (Suppress background loot containers when a threat zombie is within 3.5m!)
	var p_q := PhysicsRayQueryParameters3D.create(ray_origin, ray_origin + ray_dir * 80.0, 2)
	p_q.collide_with_areas = true
	p_q.collide_with_bodies = false
	var p_hit := space.intersect_ray(p_q)
	if not p_hit.is_empty():
		var pcol: Object = p_hit.get("collider")
		if pcol != null and pcol.has_meta("scavenge_prop_id"):
			var pid := str(pcol.get_meta("scavenge_prop_id"))
			var p_rec: Dictionary = level_builder.props.get(pid, {})
			var is_suppressed_loot := in_close_combat and str(p_rec.get("type", "")) == "loot_container"
			if not is_suppressed_loot:
				interact_with_prop(pid, is_double_tap, screen_pos)
				return

	# 3. Floor Projection: Tap-to-Walk / Double-Tap-to-Run across rooms, doors & stairs!
	var proj: Dictionary = nav.project_screen_point_to_floor(cam, screen_pos)
	if bool(proj.get("hit", false)):
		var dest_reg := str(proj["region_id"])
		var dest_pos: Vector3 = proj["position"]
		if is_double_tap:
			disengage_combat_and_flee(dest_reg, dest_pos)
		else:
			command_move_survivor(dest_reg, dest_pos, false)


func disengage_combat_and_flee(dest_reg: String, dest_pos: Vector3) -> bool:
	if not session_active or _death_collapse_active or scavenge_survivor == null:
		return false
	ai_manager.target_combat_zombie_id = ""
	_pending_prop_interaction.clear()
	_searching_prop_id = ""
	if hud != null:
		hud.close_loot_overlay()
		hud.close_door_popover()
	scavenge_survivor.cancel_current_action(false)
	return command_move_survivor(dest_reg, dest_pos, true)


func command_move_survivor(dest_reg: String, dest_pos: Vector3, run_mode: bool) -> bool:
	if not session_active or scavenge_survivor == null:
		return false
	_exit_hiding_if_needed()
	_pending_prop_interaction.clear()
	_searching_prop_id = ""
	ai_manager.target_combat_zombie_id = ""

	if dest_reg == "room_yard" and dest_pos.x <= level_builder.exit_max_x + 0.25:
		_wants_exit = true

	var test_path: Array = nav.compute_path(scavenge_survivor.current_region_id, scavenge_survivor.position, dest_reg, dest_pos)
	if test_path.is_empty() and scavenge_survivor.current_region_id != dest_reg:
		_notify(tr("SCAV_NOTIF_PATH_LOCKED"))
		return false

	if run_mode and scavenge_survivor.sneak_mode:
		scavenge_survivor.set_sneak_mode(false)
	scavenge_survivor.command_move_to(dest_reg, dest_pos, run_mode, true)
	_show_dest_ring(dest_pos)
	_refresh_hud_now()
	return true


func command_attack_zombie(zombie_id: String, run_mode: bool = true) -> bool:
	var zrec: Dictionary = ai_manager.get_zombie_record(zombie_id)
	if zrec.is_empty():
		return false
	var u: Node3D = zrec["unit"]
	if u == null or not is_instance_valid(u):
		return false
	_exit_hiding_if_needed()
	_pending_prop_interaction.clear()
	_searching_prop_id = ""

	var w_info := get_equipped_weapon_info()
	if bool(w_info.get("is_firearm", false)):
		var ammo_cnt := int(w_info.get("ammo_count", 0))
		if ammo_cnt <= 0:
			try_fire_equipped_firearm_at_zombie(zombie_id)
			# Allow fallback to close-quarters melee/fists ONLY if already in melee reach; otherwise hold position on dry-fire!
			var dist_x := absf(u.position.x - scavenge_survivor.position.x)
			if int(zrec["floor"]) == int(scavenge_survivor.current_floor) and dist_x <= 1.45:
				ai_manager.target_combat_zombie_id = zombie_id
			else:
				ai_manager.target_combat_zombie_id = ""
				scavenge_survivor.cancel_current_action(false)
			return false
		var shot_res := try_fire_equipped_firearm_at_zombie(zombie_id)
		if bool(shot_res.get("fired", false)):
			ai_manager.target_combat_zombie_id = "" if bool(shot_res.get("killed", false)) else zombie_id
			scavenge_survivor.cancel_current_action(false)
			return true

	ai_manager.target_combat_zombie_id = zombie_id
	scavenge_survivor.command_move_to(str(zrec["room_id"]), u.position, run_mode, true)
	return true


func try_fire_equipped_firearm_at_zombie(zombie_id: String) -> Dictionary:
	if not session_active or scavenge_survivor == null or main == null or main.scavenging_manager == null:
		return {"ok": false, "fired": false, "reason": "inactive"}
	var w_info := get_equipped_weapon_info()
	if not bool(w_info.get("is_firearm", false)):
		return {"ok": false, "fired": false, "reason": "not_firearm"}
	var ammo_id := str(w_info.get("ammo_type", "ammo_9mm"))
	var ammo_cnt: int = int(main.scavenging_manager.count_ammo_in_pack(ammo_id))
	if ammo_cnt <= 0:
		last_dry_fire_blocked = true
		dry_fire_count += 1
		if main.ambient_audio != null and main.ambient_audio.has_method("play_ui_sfx"):
			main.ambient_audio.play_ui_sfx("cancel")
		var is_vi := TranslationServer.get_locale().begins_with("vi")
		_notify("Hết đạn!" if is_vi else "Out of ammo!")
		_refresh_hud_now()
		return {"ok": false, "fired": false, "reason": "out_of_ammo"}

	var zrec: Dictionary = ai_manager.get_zombie_record(zombie_id)
	if zrec.is_empty():
		return {"ok": false, "fired": false, "reason": "invalid_target"}
	var u: Node3D = zrec["unit"]
	if u == null or not is_instance_valid(u) or int(u.state) == ai_manager.ZombieUnitScript.State.DEAD:
		return {"ok": false, "fired": false, "reason": "target_dead"}

	var open_los: bool = (
		int(zrec["floor"]) == int(scavenge_survivor.current_floor)
		and (nav == null or bool(nav.are_positions_in_open_melee_contact(str(zrec["room_id"]), u.position, scavenge_survivor.current_region_id, scavenge_survivor.position)))
	)
	var dist_x := absf(u.position.x - scavenge_survivor.position.x)
	var max_range := float(w_info.get("range_m", 7.8))
	if not open_los or dist_x > max_range:
		return {"ok": false, "fired": false, "reason": "out_of_range_or_los"}
	if scavenge_survivor.combat_cooldown > 0.0:
		return {"ok": false, "fired": false, "reason": "cooldown"}

	if not bool(main.scavenging_manager.consume_ammo_in_pack(ammo_id)):
		last_dry_fire_blocked = true
		dry_fire_count += 1
		return {"ok": false, "fired": false, "reason": "out_of_ammo"}

	last_dry_fire_blocked = false
	var is_night_now: bool = (lighting != null and bool(lighting.is_night_hour))
	var shot_out: Dictionary = ai_manager.execute_survivor_firearm_shot(scavenge_survivor, zrec, w_info, is_night_now, main.ambient_audio)
	_record_noise(94.0)
	if coordinator != null and coordinator.threat_manager != null:
		coordinator.threat_manager.add_threat(4.2)
	if main.camera_rig != null and main.camera_rig.has_method("trigger_camera_shake"):
		main.camera_rig.trigger_camera_shake(0.11, 0.10)
	_refresh_hud_now()
	return {
		"ok": true,
		"fired": true,
		"weapon_id": str(w_info["id"]),
		"ammo_type": ammo_id,
		"ammo_left": int(main.scavenging_manager.count_ammo_in_pack(ammo_id)),
		"damage": float(shot_out.get("damage", 48.0)),
		"killed": bool(shot_out.get("killed", false)),
		"ripple_m": float(shot_out.get("ripple_m", 14.0)),
	}


func _on_prop_marker_tapped(prop_id: String) -> void:
	var spos := Vector2(360, 220)
	if hud != null and hud.prop_markers.has(prop_id):
		var b: Control = hud.prop_markers[prop_id]
		spos = b.global_position
	interact_with_prop(prop_id, false, spos)


func interact_with_prop(prop_id: String, run_mode: bool = false, screen_pos: Vector2 = Vector2(360, 220)) -> bool:
	if not session_active or not level_builder.props.has(prop_id) or scavenge_survivor == null:
		return false
	var p: Dictionary = level_builder.props[prop_id]
	var ptype := str(p.get("type", ""))

	if ptype == "exit_zone":
		command_return_to_exit_zone(run_mode)
		return true

	if ptype == "door":
		var did := str(p.get("door_id", ""))
		var dst: String = nav.get_door_state(did)
		var has_crow: bool = (
			main.scavenging_manager.count_packed_and_carried_item("crowbar") > 0
			or main.scavenging_manager.count_packed_and_carried_item("fire_axe") > 0
			or main.scavenging_manager.count_packed_and_carried_item("mechanical_tools") > 0
		)
		var has_pick: bool = main.scavenging_manager.count_packed_and_carried_item("lockpick") > 0
		if hud != null:
			hud.open_door_popover(did, dst, screen_pos, has_crow, has_pick)
		return true

	if ptype == "hiding_spot":
		if scavenge_survivor.is_hidden_in_spot and str(scavenge_survivor.active_hiding_spot_id) == prop_id:
			_exit_hiding_if_needed()
			_refresh_hud_now()
			return true
		return _queue_walk_to_prop(prop_id, "hide", str(p["room_id"]), p["approach_pos"] as Vector3, run_mode)

	if ptype == "loot_container":
		if bool(ai_manager.has_nearby_combat_threat(scavenge_survivor, 3.5)):
			_notify(tr("SCAV_NOTIF_COMBAT_SUPPRESS_LOOT"))
			return false
		return _queue_walk_to_prop(prop_id, "search", str(p["room_id"]), p["approach_pos"] as Vector3, run_mode)

	return false


func execute_door_action(door_id: String, action_id: String) -> bool:
	var prop_id := "prop_" + door_id
	if not level_builder.props.has(prop_id) or not nav.doors.has(door_id) or scavenge_survivor == null:
		return false
	var d: Dictionary = nav.doors[door_id]
	var p: Dictionary = level_builder.props[prop_id]
	var ra := str(d["room_a"])
	var rb := str(d["room_b"])

	# Pick whichever side of the door is reachable from survivor's current position!
	var side_room := ra
	var side_pos: Vector3 = p["approach_pos"]
	if scavenge_survivor.current_region_id == rb:
		side_room = rb
		side_pos = p["approach_pos_right"]
	elif scavenge_survivor.current_region_id != ra:
		var path_a: Array = nav.compute_path(scavenge_survivor.current_region_id, scavenge_survivor.position, ra, p["approach_pos"])
		if path_a.is_empty():
			var path_b: Array = nav.compute_path(scavenge_survivor.current_region_id, scavenge_survivor.position, rb, p["approach_pos_right"])
			if not path_b.is_empty():
				side_room = rb
				side_pos = p["approach_pos_right"]

	return _queue_walk_to_prop(prop_id, "door_" + action_id, side_room, side_pos, false)


func _queue_walk_to_prop(prop_id: String, action_kind: String, target_room: String, approach_pos: Vector3, run_mode: bool) -> bool:
	_exit_hiding_if_needed()
	ai_manager.target_combat_zombie_id = ""
	_searching_prop_id = ""

	if scavenge_survivor.current_region_id == target_room and absf(scavenge_survivor.position.x - approach_pos.x) <= 0.62:
		scavenge_survivor.cancel_current_action(false)
		_pending_prop_interaction = {
			"prop_id": prop_id,
			"action": action_kind,
			"room_id": target_room,
			"approach_pos": approach_pos,
		}
		var is_night: bool = (lighting != null and bool(lighting.is_night_hour))
		_execute_arrived_prop_interaction(_pending_prop_interaction.duplicate(), is_night)
		_pending_prop_interaction.clear()
		return true

	var tpath: Array = nav.compute_path(scavenge_survivor.current_region_id, scavenge_survivor.position, target_room, approach_pos)
	if tpath.is_empty():
		_notify(tr("SCAV_NOTIF_PATH_LOCKED"))
		return false

	_pending_prop_interaction = {
		"prop_id": prop_id,
		"action": action_kind,
		"room_id": target_room,
		"approach_pos": approach_pos,
	}
	scavenge_survivor.command_move_to(target_room, approach_pos, run_mode, true)
	_show_dest_ring(approach_pos)
	return true


func _check_pending_prop_arrival(is_night: bool) -> void:
	if _pending_prop_interaction.is_empty() or scavenge_survivor == null:
		return
	var target_room := str(_pending_prop_interaction["room_id"])
	var app_pos: Vector3 = _pending_prop_interaction["approach_pos"]
	if scavenge_survivor.current_region_id == target_room and absf(scavenge_survivor.position.x - app_pos.x) <= 0.55 and scavenge_survivor._path.is_empty():
		var info := _pending_prop_interaction.duplicate()
		_pending_prop_interaction.clear()
		_execute_arrived_prop_interaction(info, is_night)


func _execute_arrived_prop_interaction(info: Dictionary, is_night: bool) -> void:
	var prop_id := str(info["prop_id"])
	var act := str(info["action"])
	if not level_builder.props.has(prop_id):
		return
	var p: Dictionary = level_builder.props[prop_id]

	if act == "hide":
		scavenge_survivor.set_hidden_in_spot(true, prop_id)
		_sync_hiding_veil_visual()
		ai_manager.notify_survivor_entered_hiding(scavenge_survivor)
		_notify(tr("SCAV_NOTIF_HIDDEN"))
		_refresh_hud_now()
		return

	if act.begins_with("door_"):
		var did := str(p.get("door_id", ""))
		var d_act := act.trim_prefix("door_")
		if d_act in ["pry", "lockpick"]:
			if d_act == "pry":
				if main.scavenging_manager.count_packed_and_carried_item("crowbar") <= 0 and main.scavenging_manager.count_packed_and_carried_item("fire_axe") <= 0 and main.scavenging_manager.count_packed_and_carried_item("lockpick") <= 0 and main.scavenging_manager.count_packed_and_carried_item("mechanical_tools") <= 0:
					_notify(tr("SCAV_ERR_NEED_PRY"))
					return
			elif d_act == "lockpick":
				if main.scavenging_manager.count_packed_and_carried_item("lockpick") <= 0:
					_notify(tr("SCAV_ERR_NEED_PRY"))
					return
			# V0.8.5: 4.0s real-time door-prying progress bar on the door marker!
			_searching_prop_id = prop_id
			var stand_door_pt := scavenge_survivor.position
			scavenge_survivor.queue_station_action({
				"station_id": prop_id,
				"scavenge_prop_id": prop_id,
				"scavenge_door_id": did,
				"scavenge_door_op": d_act,
				"label": "Pry Door",
				"display_label": tr("SCAV_ACT_DOOR_PRY") if d_act == "pry" else tr("SCAV_ACT_DOOR_LOCKPICK"),
				"anim": "repair",
				"duration": 4.0,
				"category": "scavenging",
				"region_id": scavenge_survivor.current_region_id,
				"stand_pos": stand_door_pt,
				"anchors": {
					"ApproachPoint": stand_door_pt,
					"ActionPoint": stand_door_pt,
					"ExitPoint": stand_door_pt,
					"FacingDirection": PI * 0.5 if float(p["pos"].x) >= stand_door_pt.x else -PI * 0.5,
				},
			}, false, true)
			return
		_perform_door_operation_at_threshold(did, d_act, is_night)
		return

	if act == "search":
		var is_locked := bool(p.get("locked", false))
		if is_locked:
			var tool_id: String = str(main.scavenging_manager.has_pry_tool_in_pack())
			if tool_id == "":
				_notify(tr("SCAV_ERR_NEED_PRY"))
				return
			p["locked"] = false
			_locks_opened_count += 1
			if tool_id == "lockpick":
				ai_manager.emit_sound_ripple(scavenge_survivor.position, 1.8, "lockpick", is_night)
			else:
				_record_noise(68.0)
				ai_manager.emit_sound_ripple(scavenge_survivor.position, 9.8, "pry", is_night)
				if coordinator != null and coordinator.threat_manager != null:
					coordinator.threat_manager.add_threat(2.4)

		# Already searched container -> open compact Loot & Backpack Transfer Overlay immediately!
		if bool(p.get("searched", false)):
			_open_loot_overlay_for_prop(prop_id)
			return

		# Real-time kneeling/searching action with live circular radial progress ring!
		_searching_prop_id = prop_id
		var dur := 1.85
		if is_night and not (lighting.flashlight_available and lighting.flashlight_on):
			dur = 2.65
		var stand_pt: Vector3 = p["approach_pos"]
		scavenge_survivor.queue_station_action({
			"station_id": prop_id,
			"scavenge_prop_id": prop_id,
			"label": "Search Container",
			"display_label": tr(str(p.get("name_key", "SCAV_PROP_CABINET"))),
			"anim": "interact",
			"duration": dur,
			"category": "scavenging",
			"region_id": str(p["room_id"]),
			"stand_pos": stand_pt,
			"anchors": {
				"ApproachPoint": stand_pt,
				"ActionPoint": stand_pt + Vector3(0.0, 0.0, -0.08),
				"ExitPoint": stand_pt,
				"FacingDirection": PI * 0.92,
			},
		}, false, true)
		if not scavenge_survivor.sneak_mode:
			ai_manager.emit_sound_ripple(scavenge_survivor.position, 2.2, "search", is_night)


func _on_survivor_search_action_completed(act: Dictionary) -> void:
	var door_id_done := str(act.get("scavenge_door_id", ""))
	if door_id_done != "":
		_searching_prop_id = ""
		var door_op := str(act.get("scavenge_door_op", "pry"))
		var is_night_now: bool = (lighting != null and bool(lighting.is_night_hour))
		_perform_door_operation_at_threshold(door_id_done, door_op, is_night_now)
		return

	var prop_id := str(act.get("scavenge_prop_id", ""))
	_searching_prop_id = ""
	if prop_id == "" or not level_builder.props.has(prop_id):
		return
	var p: Dictionary = level_builder.props[prop_id]
	if not bool(p.get("searched", false)):
		p["searched"] = true
		_containers_searched_count += 1

		# Fuel Pump siphoning bonus if survivor packed an Empty Jerrycan!
		if bool(p.get("is_fuel_pump", false)) and main.scavenging_manager.count_packed_and_carried_item("empty_jerrycan") > 0:
			if main.scavenging_manager.consume_packed_or_carried_item("empty_jerrycan"):
				var ploot: Dictionary = p.get("loot", {})
				ploot["diesel_jerrycan"] = int(ploot.get("diesel_jerrycan", 0)) + 1
				p["loot"] = ploot
				_notify(tr("SCAV_NOTIF_SIPHONED_FUEL"))

		# City Departure Blocker Key recovery!
		if bool(p.get("holds_blocker_key", false)) and not _found_blocker_key:
			_found_blocker_key = true
			if coordinator != null and coordinator.city_manager != null:
				coordinator.city_manager.clear_city_blocker(active_city_id, main.railway_network)
			_notify(tr("SCAV_NOTIF_FOUND_CITY_KEY"))

	_open_loot_overlay_for_prop(prop_id)
	_refresh_hud_now()


func _perform_door_operation_at_threshold(door_id: String, d_act: String, is_night: bool) -> void:
	if not nav.doors.has(door_id):
		return
	var d: Dictionary = nav.doors[door_id]
	var ra := str(d["room_a"])
	var rb := str(d["room_b"])
	var other_room := rb if scavenge_survivor.current_region_id == ra else ra

	match d_act:
		"peek":
			var door_pos := Vector3(float(d["x"]), float(d["floor_y"]), level_builder.WALK_Z)
			var peek_dir := 1.0 if (scavenge_survivor == null or door_pos.x >= scavenge_survivor.position.x) else -1.0
			lighting.peek_room(other_room, 2.5, door_pos, peek_dir)
			_notify(tr("SCAV_NOTIF_PEEKED"))
		"open_quiet":
			_set_door_state_and_visual(door_id, "open")
			ai_manager.emit_sound_ripple(Vector3(float(d["x"]), float(d["floor_y"]), level_builder.WALK_Z), 1.4, "door", is_night)
		"shut":
			_set_door_state_and_visual(door_id, "closed")
			ai_manager.emit_sound_ripple(Vector3(float(d["x"]), float(d["floor_y"]), level_builder.WALK_Z), 1.4, "door", is_night)
		"pry":
			if main.scavenging_manager.count_packed_and_carried_item("crowbar") <= 0 and main.scavenging_manager.count_packed_and_carried_item("fire_axe") <= 0 and main.scavenging_manager.count_packed_and_carried_item("lockpick") <= 0 and main.scavenging_manager.count_packed_and_carried_item("mechanical_tools") <= 0:
				_notify(tr("SCAV_ERR_NEED_PRY"))
				return
			_locks_opened_count += 1
			_record_noise(64.0)
			_set_door_state_and_visual(door_id, "open")
			ai_manager.emit_sound_ripple(Vector3(float(d["x"]), float(d["floor_y"]), level_builder.WALK_Z), 5.5, "pry", is_night)
			if coordinator != null and coordinator.threat_manager != null:
				coordinator.threat_manager.add_threat(2.4)
			_notify(tr("SCAV_NOTIF_DOOR_PRIED"))
		"lockpick":
			if main.scavenging_manager.count_packed_and_carried_item("lockpick") <= 0:
				_notify(tr("SCAV_ERR_NEED_PRY"))
				return
			_locks_opened_count += 1
			_set_door_state_and_visual(door_id, "open")
			ai_manager.emit_sound_ripple(Vector3(float(d["x"]), float(d["floor_y"]), 1.05), 1.6, "lockpick", is_night)
			if main.scavenging_manager.rng.randf() < 0.25:
				main.scavenging_manager.consume_packed_or_carried_item("lockpick")
		"clear_rubble":
			_record_noise(48.0)
			_set_door_state_and_visual(door_id, "open")
			ai_manager.emit_sound_ripple(Vector3(float(d["x"]), float(d["floor_y"]), 1.05), 5.6, "pry", is_night)
			scavenge_survivor.apply_stat_delta({"energy": -4.0})
			_notify(tr("SCAV_NOTIF_RUBBLE_CLEARED"))

	_refresh_hud_now()


func _set_door_state_and_visual(door_id: String, new_state: String) -> void:
	nav.set_door_state(door_id, new_state)
	level_builder.update_door_visual(door_id, new_state)


func _check_survivor_door_threshold(is_night: bool) -> void:
	if scavenge_survivor == null or scavenge_survivor._path.is_empty():
		return
	var next_wp: Dictionary = scavenge_survivor._path[0]
	var did := str(next_wp.get("door_id", ""))
	if did == "":
		return
	if nav.get_door_state(did) == "closed":
		var wp_pos: Vector3 = next_wp["pos"]
		if absf(scavenge_survivor.position.x - wp_pos.x) <= 0.62 and absf(scavenge_survivor.position.y - wp_pos.y) <= 0.40:
			_set_door_state_and_visual(did, "open")
			var rad := 0.9 if scavenge_survivor.sneak_mode else (3.6 if scavenge_survivor._is_running else 1.8)
			ai_manager.emit_sound_ripple(wp_pos, rad, "door", is_night)


func _step_combat_pursuit() -> void:
	if ai_manager.target_combat_zombie_id == "" or scavenge_survivor == null:
		return
	var zrec: Dictionary = ai_manager.get_zombie_record(ai_manager.target_combat_zombie_id)
	if zrec.is_empty():
		ai_manager.target_combat_zombie_id = ""
		return
	var u: Node3D = zrec["unit"]
	if u == null or not is_instance_valid(u):
		ai_manager.target_combat_zombie_id = ""
		return
	var w_info := get_equipped_weapon_info()
	var dist_x := absf(u.position.x - scavenge_survivor.position.x)
	if bool(w_info.get("is_firearm", false)) and int(w_info.get("ammo_count", 0)) > 0:
		var max_r := float(w_info.get("range_m", 7.8))
		var open_los: bool = (
			int(zrec["floor"]) == int(scavenge_survivor.current_floor)
			and (nav == null or bool(nav.are_positions_in_open_melee_contact(str(zrec["room_id"]), u.position, scavenge_survivor.current_region_id, scavenge_survivor.position)))
		)
		if open_los and dist_x <= max_r:
			if not scavenge_survivor._path.is_empty():
				scavenge_survivor.cancel_current_action(false)
			if scavenge_survivor.combat_cooldown <= 0.0:
				try_fire_equipped_firearm_at_zombie(ai_manager.target_combat_zombie_id)
			return
		elif scavenge_survivor._path.is_empty():
			scavenge_survivor.command_move_to(str(zrec["room_id"]), u.position, scavenge_survivor._is_running, false)
		return
	if int(zrec["floor"]) == int(scavenge_survivor.current_floor) and dist_x <= 1.05:
		if not scavenge_survivor._path.is_empty():
			scavenge_survivor.cancel_current_action(false)
	elif scavenge_survivor._path.is_empty():
		scavenge_survivor.command_move_to(str(zrec["room_id"]), u.position, scavenge_survivor._is_running, false)


func _exit_hiding_if_needed() -> void:
	if scavenge_survivor != null and scavenge_survivor.is_hidden_in_spot:
		scavenge_survivor.set_hidden_in_spot(false, "")
		_sync_hiding_veil_visual()
		ai_manager.notify_survivor_exited_hiding()


func _sync_hiding_veil_visual() -> void:
	if hiding_veil_particles == null:
		return
	var active_hide: bool = (
		session_active
		and scavenge_survivor != null
		and is_instance_valid(scavenge_survivor)
		and bool(scavenge_survivor.is_hidden_in_spot)
		and not _death_collapse_active
	)
	hiding_veil_particles.visible = active_hide
	hiding_veil_particles.emitting = active_hide
	if active_hide:
		hiding_veil_particles.position = scavenge_survivor.position + Vector3(0.0, 0.88, 0.22)


func toggle_sneak_mode() -> bool:
	if scavenge_survivor == null:
		return false
	scavenge_survivor.set_sneak_mode(not scavenge_survivor.sneak_mode)
	_refresh_hud_now()
	return scavenge_survivor.sneak_mode


func has_working_flashlight() -> bool:
	return true


func toggle_flashlight() -> bool:
	if lighting == null:
		return false
	lighting.set_flashlight_available(has_working_flashlight())
	var on_now: bool = lighting.toggle_flashlight()
	_refresh_hud_now()
	return on_now


func command_return_to_exit_zone(run_mode: bool = true) -> void:
	if not session_active or scavenge_survivor == null:
		return
	_wants_exit = true
	_exit_guide_timer = 6.0
	if exit_guide_strip != null:
		exit_guide_strip.visible = true
	command_move_survivor("room_yard", level_builder.exit_pos, run_mode)
	_notify(tr("SCAV_NOTIF_HEADING_EXIT"))


func _on_pause_toggled() -> void:
	if main != null and main.day_night != null:
		main.day_night.paused = not bool(main.day_night.paused)
	_refresh_hud_now()


func get_available_weapons() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	if main != null and main.scavenging_manager != null:
		for pair in WEAPON_PRIORITY:
			var wid := str(pair[0])
			if main.scavenging_manager.count_packed_and_carried_item(wid) > 0:
				var def: Dictionary = ItemDB.ITEMS.get(wid, {})
				var is_gun := bool(def.get("is_firearm", false))
				var ammo_id := str(def.get("ammo_type", ""))
				var ammo_cnt := int(main.scavenging_manager.count_ammo_in_pack(ammo_id)) if (is_gun and ammo_id != "") else 0
				list.append({
					"id": wid,
					"damage": float(pair[1]),
					"name": ItemDB.get_localized_name(wid),
					"is_firearm": is_gun,
					"ammo_type": ammo_id,
					"ammo_count": ammo_cnt,
					"range_m": float(def.get("firearm_range", 1.24)),
					"gunshot_ripple_m": float(def.get("gunshot_ripple_m", 14.0)),
					"noise_radius": float(def.get("noise_radius", 6.5)),
					"stamina_cost": float(def.get("stamina_cost", 3.0)),
				})
	list.append({
		"id": "",
		"damage": 12.0,
		"name": tr("SCAV_UNARMED"),
		"is_firearm": false,
		"ammo_type": "",
		"ammo_count": 0,
		"range_m": 1.24,
		"noise_radius": 6.5,
		"stamina_cost": 3.0,
	})
	return list


func get_equipped_weapon_info() -> Dictionary:
	var avail := get_available_weapons()
	if _selected_weapon_idx < 0 or _selected_weapon_idx >= avail.size():
		_selected_weapon_idx = 0
	return avail[_selected_weapon_idx]


func cycle_equipped_weapon() -> void:
	var avail := get_available_weapons()
	if avail.size() <= 1:
		_selected_weapon_idx = 0
	else:
		_selected_weapon_idx = (_selected_weapon_idx + 1) % avail.size()
	_refresh_hud_now()


func use_field_medkit() -> bool:
	if not session_active or scavenge_survivor == null or main == null:
		return false
	if main.scavenging_manager.count_packed_and_carried_item("field_medkit") <= 0:
		return false
	if main.scavenging_manager.consume_packed_or_carried_item("field_medkit"):
		var eff_m: float = float(scavenge_survivor.profile.medicine_effectiveness_multiplier) if scavenge_survivor.profile != null else 1.0
		if scavenge_survivor.has_method("apply_medical_item"):
			scavenge_survivor.apply_medical_item("field_medkit", eff_m)
		else:
			scavenge_survivor.apply_stat_delta({"health": 60.0, "infection": -30.0})
		_notify(tr("SCAV_NOTIF_MEDKIT_USED"))
		_refresh_hud_now()
		return true
	return false


func open_backpack_overlay() -> void:
	if not session_active or hud == null:
		return
	if hud.is_loot_overlay_open():
		hud.close_loot_overlay()
		return
	# If standing right beside a searched container, open that container; otherwise open Ground Drop / Backpack view
	for pid_raw in level_builder.props.keys():
		var pid := str(pid_raw)
		var p: Dictionary = level_builder.props[pid]
		if str(p.get("type", "")) == "loot_container" and bool(p.get("searched", false)):
			if str(p["room_id"]) == scavenge_survivor.current_region_id and absf((p["pos"] as Vector3).x - scavenge_survivor.position.x) <= 1.1:
				_open_loot_overlay_for_prop(pid)
				return
	_open_loot_overlay_for_prop("__ground__")


func _open_loot_overlay_for_prop(prop_id: String) -> void:
	if hud == null or main == null or main.scavenging_manager == null:
		return
	var cloot := _get_container_dict_ref(prop_id)
	var title := _get_container_title(prop_id)
	var exp: Dictionary = main.scavenging_manager.get_active_expedition()
	var wb: Dictionary = main.scavenging_manager.get_backpack_weight_breakdown()
	hud.open_loot_transfer_overlay(
		prop_id,
		title,
		cloot,
		exp.get("carried_loot", {}),
		exp.get("packed_gear", {}),
		wb
	)


func _get_container_dict_ref(prop_id: String) -> Dictionary:
	if prop_id == "__ground__" or not level_builder.props.has(prop_id):
		return _ground_drop_loot
	var p: Dictionary = level_builder.props[prop_id]
	if not p.has("loot") or typeof(p["loot"]) != TYPE_DICTIONARY:
		p["loot"] = {}
	return p["loot"]


func _get_container_title(prop_id: String) -> String:
	if prop_id == "__ground__" or not level_builder.props.has(prop_id):
		return tr("SCAV_PROP_GROUND")
	var p: Dictionary = level_builder.props[prop_id]
	return tr(str(p.get("name_key", "SCAV_PROP_CABINET")))


func _on_loot_take_requested(prop_id: String, item_id: String, qty: int) -> void:
	var cloot := _get_container_dict_ref(prop_id)
	var res: Dictionary = main.scavenging_manager.transfer_container_item_to_backpack(cloot, item_id, qty)
	if not bool(res.get("ok", false)) and str(res.get("reason", "")) != "":
		_notify(str(res["reason"]))
	_refresh_open_loot_overlay(prop_id)
	_refresh_hud_now()


func _on_loot_take_all_requested(prop_id: String) -> void:
	var cloot := _get_container_dict_ref(prop_id)
	var keys := cloot.keys()
	var blocked_weight := false
	for k in keys:
		var iid := str(k)
		var q := int(cloot.get(iid, 0))
		if q > 0:
			var res: Dictionary = main.scavenging_manager.transfer_container_item_to_backpack(cloot, iid, q)
			if not bool(res.get("ok", false)):
				blocked_weight = true
	if blocked_weight:
		_notify(tr("SCAV_ERR_BACKPACK_FULL"))
	_refresh_open_loot_overlay(prop_id)
	_refresh_hud_now()


func _on_loot_drop_requested(prop_id: String, item_id: String, qty: int) -> void:
	var cloot := _get_container_dict_ref(prop_id)
	main.scavenging_manager.drop_backpack_item_to_container(cloot, item_id, qty)
	_refresh_open_loot_overlay(prop_id)
	_refresh_hud_now()


func _refresh_open_loot_overlay(prop_id: String) -> void:
	if hud == null or not hud.is_loot_overlay_open():
		return
	var cloot := _get_container_dict_ref(prop_id)
	var title := _get_container_title(prop_id)
	var exp: Dictionary = main.scavenging_manager.get_active_expedition()
	var wb: Dictionary = main.scavenging_manager.get_backpack_weight_breakdown()
	hud.refresh_loot_transfer_overlay(
		title,
		cloot,
		exp.get("carried_loot", {}),
		exp.get("packed_gear", {}),
		wb
	)


func _on_combat_impact_feedback(_world_pos: Vector3, heavy_weapon: bool) -> void:
	if main != null and main.camera_rig != null and main.camera_rig.has_method("trigger_camera_shake"):
		main.camera_rig.trigger_camera_shake(0.068 if heavy_weapon else 0.048, 0.07)


func _sync_survivor_hand_equipment() -> void:
	if scavenge_survivor == null or not scavenge_survivor.has_method("set_scavenge_hand_equipment"):
		return
	var w_info := get_equipped_weapon_info()
	var wid := str(w_info.get("id", ""))
	var fl_lit: bool = (lighting != null and bool(lighting.flashlight_available) and bool(lighting.flashlight_on) and not bool(scavenge_survivor.is_hidden_in_spot))
	scavenge_survivor.set_scavenge_hand_equipment(wid, fl_lit)


func _on_survivor_attacked_by_zombie(_dmg: float, _inf: float) -> void:
	_suffered_injury = true
	_last_attack_was_zombie = true
	_record_noise(70.0)
	if hud != null and hud.has_method("trigger_damage_blood_flash"):
		hud.trigger_damage_blood_flash(0.22)
	if main != null and main.camera_rig != null and main.camera_rig.has_method("trigger_camera_shake"):
		main.camera_rig.trigger_camera_shake(0.14, 0.14)
	if main != null and main.ambient_audio != null and main.ambient_audio.has_method("play_sfx"):
		main.ambient_audio.play_sfx("hurt")
	_refresh_hud_now()
	_check_and_intercept_fatal_vitals()


func _on_zombie_eliminated(_zid: String, _drop_pos: Vector3, _room_id: String) -> void:
	_record_noise(75.0)
	_ground_drop_loot["scrap_materials"] = int(_ground_drop_loot.get("scrap_materials", 0)) + 1
	_refresh_hud_now()


func _check_and_intercept_fatal_vitals() -> bool:
	if not session_active or _death_collapse_active or scavenge_survivor == null:
		return false
	if scavenge_survivor.is_dead:
		_begin_scavenge_death_collapse(str(scavenge_survivor.death_cause) if str(scavenge_survivor.death_cause) != "" else "health")
		return true
	if float(scavenge_survivor.health) <= 0.0:
		_begin_scavenge_death_collapse("health")
		return true
	if float(scavenge_survivor.infection) >= 100.0:
		_begin_scavenge_death_collapse("infection")
		return true
	if float(scavenge_survivor.body_temp_c) <= 34.0:
		_begin_scavenge_death_collapse("hypothermia")
		return true
	return false


func _on_scavenge_survivor_died(_surv: CharacterBody3D, cause: String) -> void:
	if not session_active or _death_collapse_active:
		return
	_begin_scavenge_death_collapse(cause)


func _begin_scavenge_death_collapse(cause: String) -> void:
	if not session_active or _death_collapse_active:
		return
	_death_collapse_active = true
	_death_collapse_timer = 0.80
	_death_collapse_cause = cause if cause != "" else "health"
	_pending_prop_interaction.clear()
	_searching_prop_id = ""
	ai_manager.target_combat_zombie_id = ""
	if hud != null:
		hud.close_loot_overlay()
		hud.close_door_popover()
		hud.show_toast(tr("SCAV_NOTIF_FALLEN_COLLAPSE"), 2.0)
	if scavenge_survivor != null and is_instance_valid(scavenge_survivor):
		scavenge_survivor.is_dead = true
		scavenge_survivor.health = 0.0
		scavenge_survivor.cancel_current_action(false)
		scavenge_survivor.visible = true


func finalize_scavenge_death_now() -> void:
	if not session_active:
		return
	var cause := _death_collapse_cause if _death_collapse_cause != "" else "health"
	_death_collapse_active = false
	_death_collapse_timer = 0.0

	var is_vi := TranslationServer.get_locale().begins_with("vi")
	var dist_name := str(active_district_def.get("name_vi" if is_vi else "name_en", active_district_id))
	var fallen_name := str(lead_train_survivor.profile.display_name) if (lead_train_survivor != null and lead_train_survivor.profile != null) else "Survivor"

	var cause_detail := ""
	if cause == "infection":
		cause_detail = tr("SCAV_DEATH_CAUSE_INF_AT_FMT") % dist_name
	elif cause == "hypothermia":
		cause_detail = tr("SCAV_DEATH_CAUSE_COLD_AT_FMT") % dist_name
	elif cause == "madness":
		cause_detail = tr("CAUSE_MADNESS") + " — " + dist_name
	elif _last_attack_was_zombie:
		cause_detail = tr("SCAV_DEATH_CAUSE_ZOMBIE_AT_FMT") % dist_name
	else:
		cause_detail = tr("SCAV_DEATH_CAUSE_WOUNDS_AT_FMT") % dist_name

	# 1. Forfeit all backpack loot & packed gear carried by the fallen survivor
	if main != null and main.scavenging_manager != null:
		main.scavenging_manager.active_expedition.clear()

	# 2. Cleanly exit 2.5D scavenge level and restore 3D train world
	var lead_ref := lead_train_survivor
	_teardown_session_world()
	if coordinator != null:
		coordinator.sync_away_team_state(false)
		coordinator._pending_scavenge_death_detail = cause_detail

	# 3. Mark fallen survivor dead on PartyManager (applies morale shock & triggers Game Over if 0 remain!)
	if lead_ref != null and not lead_ref.is_dead:
		lead_ref.mark_dead(cause)

	if coordinator != null:
		coordinator._pending_scavenge_death_detail = ""
		var rem_alive: int = int(coordinator.party_manager.get_living_count())
		if rem_alive > 0:
			var rem_list: Array = coordinator.party_manager.get_living_survivors()
			if not rem_list.is_empty():
				coordinator.party_manager.select_survivor(str(rem_list[0].profile.id), true)
			coordinator.show_survivor_lost_on_expedition_dossier(fallen_name, dist_name, cause_detail, rem_alive)
		main._refresh_survivor_card_ui()
		main._refresh_contextual_journey_hud()
		coordinator.refresh_hud()
		if rem_alive > 0:
			main._save_current_session()


func complete_exit_to_train() -> Dictionary:
	if not session_active or main == null or main.scavenging_manager == null:
		return {}

	# Sync live physical vitals from 2.5D scavenge survivor back onto the parked train crew member!
	var stat_deltas := {}
	if scavenge_survivor != null and lead_train_survivor != null:
		stat_deltas = {
			"health": scavenge_survivor.health - float(_start_stats.get("health", scavenge_survivor.health)),
			"energy": scavenge_survivor.energy - float(_start_stats.get("energy", scavenge_survivor.energy)),
			"satiety": scavenge_survivor.satiety - float(_start_stats.get("satiety", scavenge_survivor.satiety)),
			"hydration": scavenge_survivor.hydration - float(_start_stats.get("hydration", scavenge_survivor.hydration)),
			"morale": scavenge_survivor.morale - float(_start_stats.get("morale", scavenge_survivor.morale)),
			"infection": scavenge_survivor.infection - float(_start_stats.get("infection", scavenge_survivor.infection)),
			"body_temp_c": scavenge_survivor.body_temp_c - float(_start_stats.get("body_temp_c", scavenge_survivor.body_temp_c)),
		}
		lead_train_survivor.health = scavenge_survivor.health
		lead_train_survivor.energy = scavenge_survivor.energy
		lead_train_survivor.satiety = scavenge_survivor.satiety
		lead_train_survivor.hydration = scavenge_survivor.hydration
		lead_train_survivor.morale = scavenge_survivor.morale
		lead_train_survivor.infection = scavenge_survivor.infection
		lead_train_survivor.body_temp_c = scavenge_survivor.body_temp_c
		if "wound_state" in lead_train_survivor and "wound_state" in scavenge_survivor:
			lead_train_survivor.wound_state = str(scavenge_survivor.wound_state)
			lead_train_survivor.zombie_bite_count = int(scavenge_survivor.zombie_bite_count)
		if "hours_without_sleep" in lead_train_survivor and "hours_without_sleep" in scavenge_survivor:
			lead_train_survivor.hours_without_sleep = float(scavenge_survivor.hours_without_sleep)
			lead_train_survivor.madness_hours = float(scavenge_survivor.madness_hours)
			lead_train_survivor.update_psych_state()

	var total_c := maxi(1, level_builder.total_loot_containers)
	var searched_c := _containers_searched_count
	var locks_c := _locks_opened_count
	var elapsed_h := maxf(0.15, _elapsed_game_hours)
	var peak_n := _noise_peak
	var key_found := _found_blocker_key
	var trd_found := _found_trader
	var injured := _suffered_injury
	var lead_ref := lead_train_survivor
	var part_ref := partner_train_survivor

	# Tear down 2.5D District level & restore parked 8-unit Train scene BEFORE emitting expedition_completed
	# so CameraRig & Train HUD are already restored when the post-return report card appears!
	_teardown_session_world()

	var report: Dictionary = main.scavenging_manager.complete_playable_district_return(
		coordinator.city_manager if coordinator != null else null,
		main.railway_network,
		main.inventory_system,
		lead_ref,
		part_ref,
		searched_c,
		total_c,
		locks_c,
		elapsed_h,
		peak_n,
		key_found,
		trd_found,
		injured,
		stat_deltas
	)
	if coordinator != null and coordinator.party_manager != null and lead_ref != null and lead_ref.profile != null:
		coordinator.party_manager.select_survivor(str(lead_ref.profile.id), true)
	session_completed.emit(report)
	return report


func _teardown_session_world() -> void:
	session_active = false
	visible = false
	_pending_prop_interaction.clear()
	_searching_prop_id = ""
	if dest_ring != null:
		dest_ring.visible = false
	if exit_guide_strip != null:
		exit_guide_strip.visible = false
	if hiding_veil_particles != null:
		hiding_veil_particles.emitting = false
		hiding_veil_particles.visible = false

	if hud != null:
		hud.close_loot_overlay()
		hud.close_door_popover()
		hud.rebuild_prop_markers({})
		hud.visible = false

	if scavenge_survivor != null and is_instance_valid(scavenge_survivor):
		remove_child(scavenge_survivor)
		scavenge_survivor.free()
		scavenge_survivor = null

	for sub in [level_builder, lighting, ai_manager]:
		if sub != null:
			for c in sub.get_children():
				sub.remove_child(c)
				c.free()
	if ai_manager != null:
		ai_manager.zombies.clear()
		ai_manager._ripple_pool.clear()
		ai_manager._impact_particles = null
		ai_manager._muzzle_flash_light = null
	if lighting != null:
		lighting.fog_shrouds.clear()
		lighting.peek_timers.clear()
	nav.clear_graph()

	_apply_scene_mode_visibility(false)
	if main != null and main.camera_rig != null and main.train_assembly != null:
		var focus_x: float = main.active_survivor.position.x if main.active_survivor != null else 0.0
		main.camera_rig.configure_for_train(main.train_assembly.get_combined_bounds(), focus_x)
		if main.active_survivor != null:
			main.camera_rig.focus_world_position(main.active_survivor.position, true)
		main.camera_rig.input_enabled = true


func _refresh_hud_now() -> void:
	if not session_active or hud == null or scavenge_survivor == null or main == null:
		return
	var is_vi := TranslationServer.get_locale().begins_with("vi")
	var d_name := str(active_district_def.get("name_vi" if is_vi else "name_en", active_district_id))
	var r_meta: Dictionary = level_builder.rooms_meta.get(scavenge_survivor.current_region_id, {})
	var r_name := str(r_meta.get("name_vi" if is_vi else "name_en", ""))
	var d_num := int(main.day_night.current_day) if main.day_night != null else 1
	var clk: String = str(main.day_night.get_formatted_clock()) if main.day_night != null else "12:00"
	var cur_h := float(main.day_night.current_hour) if main.day_night != null else 12.0
	var h24 := int(floor(fposmod(cur_h, 24.0) * 60.0)) % 1440 / 60
	var is_night := (h24 < 6 or h24 >= 18)
	var is_paused := bool(main.day_night.paused) if main.day_night != null else false
	var wb: Dictionary = main.scavenging_manager.get_backpack_weight_breakdown()
	var flash_avail := has_working_flashlight()
	var flash_on: bool = lighting.flashlight_on if lighting != null else false
	var w_info := get_equipped_weapon_info()
	var med_cnt: int = int(main.scavenging_manager.count_packed_and_carried_item("field_medkit"))

	hud.refresh_hud_state(
		d_name,
		r_name,
		d_num,
		clk,
		is_night,
		is_paused,
		scavenge_survivor,
		wb,
		flash_avail,
		flash_on,
		w_info,
		med_cnt
	)


func _record_noise(val: float) -> void:
	_noise_peak = maxf(_noise_peak, val)


func _show_dest_ring(pos: Vector3) -> void:
	if dest_ring == null:
		return
	dest_ring.position = pos + Vector3(0.0, 0.03, 0.0)
	dest_ring.visible = true
	_dest_ring_timer = 1.1


func _notify(msg: String) -> void:
	if msg == "":
		return
	notification_requested.emit(msg)
	if main != null and main.has_method("_show_notification"):
		main._show_notification(msg)
