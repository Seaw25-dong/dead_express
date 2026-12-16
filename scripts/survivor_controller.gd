extends CharacterBody3D

# Reusable realistic 3D survivor controller for DEAD EXPRESS V0.4.2.
# Highlights:
# - Uniform 12% character scale reduction (Tomasz 1.36m, Elena 1.29m) synchronized across visual mesh,
#   collision capsule, NavigationAgent3D, and pick volume for natural furniture/ceiling proportions.
# - Subtle off-white inverted-hull silhouette outline (no yellow ground ring) visible only when selected.
# - Matte PBR material tuning + anisotropic filtering for crisp close-up character readability.
# - Full Interaction Anchor alignment (ApproachPoint, ActionPoint, SitPoint, SleepPoint, FacingDirection, ExitPoint)
#   so survivors physically lie on the mattress when sleeping and sit on the sofa when resting, and always
#   return to valid walkable floor coordinates upon completion or cancellation.
# - 22 skeletal animation states with velocity-synchronized playback and footstep/action SFX cues.

signal stats_changed
signal activity_state_changed(new_state: int)
signal action_started(action_label: String, duration: float)
signal action_progressed(action_label: String, progress_01: float)
signal action_completed(action_info: Dictionary)
signal action_cancelled(action_label: String)
signal region_changed(new_region_id: String, new_car_id: String)
signal sleep_time_tick(extra_hours: float)
signal sfx_requested(sfx_name: String)
signal footstep_triggered(surface: String, is_running: bool, foot_side: String)
signal action_audio_phase(action_anim: String, phase: String)  # phase: "enter", "loop", "complete", "cancel"
signal hypothermia_warning(survivor: CharacterBody3D)
signal survivor_died(survivor: CharacterBody3D, cause: String)

const ItemDB := preload("res://data/item_database.gd")

const HumanoidAnims := preload("res://systems/humanoid_animations.gd")
const SurvivalBalanceScript := preload("res://data/survival_balance.gd")
const OutlineShader := preload("res://shaders/survivor_outline.gdshader")

const MODEL_SCALE_FACTOR := 0.88  # ~12% reduction from source 1.54m/1.46m GLBs to fit 1.66m deck naturally

enum ActivityState {
	IDLE = 0,
	MOVING = 1,
	ONBOARD_ACTION = 2,
	AWAY_SCAVENGING = 3,
}

enum InteractionPhase {
	NONE = 0,
	APPROACH = 1,
	ALIGN = 2,
	ENTER_POSE = 3,
	ACTION_LOOP = 4,
	EXIT_POSE = 5,
}

var activity_state: int = ActivityState.IDLE
var interaction_phase: int = InteractionPhase.NONE
var away_expedition_id: String = ""
var nameplate_anchor: Node3D

var profile: Resource  # SurvivorProfile
var balance: Resource  # SurvivalBalance
var navigation: Node   # TrainNavigation

var nav_agent: NavigationAgent3D
var model_pivot: Node3D
var model_instance: Node3D
var skeleton: Skeleton3D
var anim_player: AnimationPlayer
var anim_tree: AnimationTree
var anim_playback: AnimationNodeStateMachinePlayback
var _time_scale_param: String = "parameters/TimeScale/scale"
var _anim_time_scale: float = 1.0
var contact_shadow: MeshInstance3D
var survivor_key_light: OmniLight3D
var pick_area: Area3D

var is_selected: bool = true
var outline_material: ShaderMaterial
var _skinned_materials: Array[Material] = []

# Current location & active destination state (strictly distinguishes where survivor IS vs where they are GOING)
var current_region_id: String = "dd_lower"
var current_car_id: String = "living_double_decker"
var current_floor: int = 0
var target_region_id: String = ""
var target_car_id: String = ""
var target_floor: int = -1

# Movement state
var _path: Array[Dictionary] = []
var _is_running: bool = false
var _current_speed: float = 0.0
var _facing_yaw: float = PI * 0.5
var _target_yaw: float = PI * 0.5
var _current_anim: String = "idle"
var _turn_timer: float = 0.0
var _idle_var_timer: float = 5.0
var _current_surface: String = "wood_living"
var _work_sfx_accum: float = 0.0

# Action Queue, standardized 9-stage interaction lifecycle & safe anchor return point
var _action_queue: Array[Dictionary] = []
var _active_action: Dictionary = {}
var _has_return_exit: bool = false
var _return_exit_pos: Vector3 = Vector3.ZERO
var _anchor_blend_active: bool = false
var _anchor_blend_from: Vector3 = Vector3.ZERO
var _anchor_blend_to: Vector3 = Vector3.ZERO
var _anchor_blend_elapsed: float = 0.0
var _anchor_blend_duration: float = 0.28
var _action_intro_timer: float = 0.0
var _action_exit_timer: float = 0.0
var _action_exit_anim: String = ""
var _action_main_anim: String = "interact"
var _night_contrast_weight: float = 0.0

# Persistent Survival Statistics
var health: float = 100.0
var satiety: float = 85.0
var hydration: float = 84.0
var energy: float = 86.0
var morale: float = 72.0
var infection: float = 0.0
var body_temp_c: float = 36.6

var is_dead: bool = false
var death_cause: String = ""
var hypothermia_fatal_hours: float = 0.0
var _hypo_warned: bool = false
var is_autonomous_task: bool = false
var manual_override_cooldown: float = 0.0
var combat_cooldown: float = 0.0

var _stat_emit_accum: float = 0.0


func initialize_survivor(survivor_profile: Resource, nav_ref: Node, start_region: String = "dd_lower", start_pos: Vector3 = Vector3(-9.0, 1.24, 1.17)) -> bool:
	profile = survivor_profile
	balance = SurvivalBalanceScript.new()
	navigation = nav_ref
	name = "Survivor_%s" % str(profile.id)

	health = float(profile.start_health)
	satiety = float(profile.start_satiety)
	hydration = float(profile.start_hydration)
	energy = float(profile.start_energy)
	morale = float(profile.start_morale)
	infection = float(profile.start_infection)
	body_temp_c = float(profile.start_body_temp_c)

	var h := float(profile.target_height_m)

	# Synchronized capsule collision matching reduced human scale
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.19
	cap.height = h
	col.shape = cap
	col.position = Vector3(0.0, h * 0.5, 0.0)
	add_child(col)

	# Tap-to-select hitbox on layer 4
	pick_area = Area3D.new()
	pick_area.name = "SurvivorPickArea"
	pick_area.collision_layer = 4
	pick_area.collision_mask = 0
	pick_area.set_meta("survivor_node", self)
	add_child(pick_area)
	var pcol := CollisionShape3D.new()
	var pbox := BoxShape3D.new()
	pbox.size = Vector3(0.58, h + 0.08, 0.58)
	pcol.shape = pbox
	pcol.position = Vector3(0.0, h * 0.5, 0.0)
	pick_area.add_child(pcol)

	nav_agent = NavigationAgent3D.new()
	nav_agent.name = "NavigationAgent3D"
	nav_agent.path_desired_distance = 0.20
	nav_agent.target_desired_distance = 0.20
	nav_agent.radius = 0.20
	nav_agent.height = h
	add_child(nav_agent)

	_build_visibility_aids(h)

	nameplate_anchor = Node3D.new()
	nameplate_anchor.name = "NameplateAnchor"
	nameplate_anchor.position = Vector3(0.0, h + 0.14, 0.0)
	add_child(nameplate_anchor)

	model_pivot = Node3D.new()
	model_pivot.name = "ModelPivot"
	add_child(model_pivot)

	var packed: PackedScene = load(str(profile.model_path)) as PackedScene
	if packed == null:
		push_error("SurvivorController: Failed to load character model %s" % str(profile.model_path))
		return false

	model_instance = packed.instantiate() as Node3D
	model_instance.name = "CharacterRigModel"
	model_instance.scale = Vector3.ONE * MODEL_SCALE_FACTOR
	model_pivot.add_child(model_instance)

	_skinned_materials.clear()
	_configure_character_materials(model_instance)
	set_selected(true)

	skeleton = _find_skeleton(model_instance)
	if skeleton != null:
		var anim_res: Dictionary = HumanoidAnims.attach_animation_system(model_pivot, skeleton, self)
		anim_player = anim_res["player"]
		anim_tree = anim_res["tree"]
		anim_playback = anim_res["playback"]
		_time_scale_param = str(anim_res.get("time_scale_param", "parameters/TimeScale/scale"))
		_set_anim_time_scale(1.0)
		_set_anim_state("idle")

	current_region_id = start_region
	var reg: Dictionary = navigation.get_region(start_region) if navigation != null else {}
	current_car_id = str(reg.get("car_id", "living_double_decker"))
	current_floor = int(reg.get("floor", 0))
	position = start_pos
	_facing_yaw = PI * 0.35
	_target_yaw = _facing_yaw
	model_pivot.rotation.y = _facing_yaw
	return true


func _configure_character_materials(node: Node) -> void:
	# Single-pass matte PBR + clean grazing-edge off-white silhouette shader (ZERO duplicate 99K-tri next_pass!)
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for s in range(mi.mesh.get_surface_count()):
				var mat: Material = mi.get_active_material(s)
				if mat is StandardMaterial3D:
					var sm := mat as StandardMaterial3D
					var sh := ShaderMaterial.new()
					sh.shader = OutlineShader
					if sm.albedo_texture != null:
						sh.set_shader_parameter("albedo_tex", sm.albedo_texture)
					var vtint: Color = profile.visual_tint if (profile != null and "visual_tint" in profile) else Color.WHITE
					sh.set_shader_parameter("albedo_tint", sm.albedo_color * vtint)
					if sm.roughness_texture != null:
						sh.set_shader_parameter("mr_tex", sm.roughness_texture)
						sh.set_shader_parameter("has_mr_tex", true)
					elif sm.metallic_texture != null:
						sh.set_shader_parameter("mr_tex", sm.metallic_texture)
						sh.set_shader_parameter("has_mr_tex", true)
					else:
						sh.set_shader_parameter("has_mr_tex", false)
					if sm.normal_texture != null:
						sh.set_shader_parameter("normal_tex", sm.normal_texture)
						sh.set_shader_parameter("has_normal_tex", true)
					else:
						sh.set_shader_parameter("has_normal_tex", false)
					sh.set_shader_parameter("metallic_cap", 0.06)
					sh.set_shader_parameter("roughness_min", 0.90)
					sh.set_shader_parameter("normal_strength", 0.65)
					sh.set_shader_parameter("outline_color", Color(0.95, 0.93, 0.88, 1.0))
					sh.set_shader_parameter("outline_strength", 0.78 if is_selected else 0.0)
					mi.set_surface_override_material(s, sh)
					_skinned_materials.append(sh)
					outline_material = sh
	for child in node.get_children():
		_configure_character_materials(child)


func set_selected(selected: bool) -> void:
	is_selected = selected
	for mat in _skinned_materials:
		if mat is ShaderMaterial:
			(mat as ShaderMaterial).set_shader_parameter("outline_strength", 0.82 if selected else 0.0)


func set_night_readability_factor(factor: float) -> void:
	# Restrained local contrast boost preventing dark silhouettes inside shadowed compartments or locomotive
	var f := clampf(factor, 0.0, 1.0)
	if absf(f - _night_contrast_weight) < 0.02:
		return
	_night_contrast_weight = f
	for mat in _skinned_materials:
		if mat is ShaderMaterial:
			(mat as ShaderMaterial).set_shader_parameter("night_rim_boost", f)
	if survivor_key_light != null:
		survivor_key_light.light_energy = lerpf(1.45, 2.08, f)
		survivor_key_light.omni_range = lerpf(2.45, 2.85, f)


func set_mesh_lod_bias(bias: float) -> void:
	if model_instance != null:
		_apply_lod_bias_recursive(model_instance, clampf(bias, 0.20, 1.0))


func _apply_lod_bias_recursive(node: Node, bias: float) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).lod_bias = bias
	for c in node.get_children():
		_apply_lod_bias_recursive(c, bias)


func _set_destination_region(reg_id: String) -> void:
	if reg_id == "" or navigation == null:
		target_region_id = ""
		target_car_id = ""
		target_floor = -1
		return
	var reg: Dictionary = navigation.get_region(reg_id)
	if reg.is_empty():
		target_region_id = ""
		target_car_id = ""
		target_floor = -1
		return
	target_region_id = reg_id
	target_car_id = str(reg.get("car_id", current_car_id))
	target_floor = int(reg.get("floor", current_floor))


func get_destination_info() -> Dictionary:
	return {
		"has_target": target_region_id != "" and not _path.is_empty(),
		"region_id": target_region_id,
		"car_id": target_car_id,
		"floor": target_floor,
	}


func _on_anim_footstep(foot_side: String) -> void:
	# Invoked directly by AnimationPlayer heel-strike method tracks; strictly silent if stationary/away/interacting
	if is_away() or _path.is_empty() or _current_speed < 0.18:
		return
	if interaction_phase == InteractionPhase.ENTER_POSE or interaction_phase == InteractionPhase.ACTION_LOOP or interaction_phase == InteractionPhase.EXIT_POSE:
		return
	footstep_triggered.emit(_current_surface, _is_running and energy > 15.0 and health >= 45.0, foot_side)
	sfx_requested.emit("stair_step" if _current_surface == "stairs_metal" else "footstep")


func _build_visibility_aids(char_height: float) -> void:
	# 1. Soft radial contact shadow disc grounding boots on floor (NO yellow selection ring)
	contact_shadow = MeshInstance3D.new()
	contact_shadow.name = "ContactShadow"
	var sh_quad := QuadMesh.new()
	sh_quad.size = Vector2(0.74, 0.74)
	contact_shadow.mesh = sh_quad
	contact_shadow.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	contact_shadow.position = Vector3(0.0, 0.014, 0.0)
	contact_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sh_mat := StandardMaterial3D.new()
	sh_mat.albedo_texture = load("res://assets/textures/contact_shadow.png") as Texture2D
	sh_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sh_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	contact_shadow.material_override = sh_mat
	add_child(contact_shadow)

	# 2. Localized soft character readability light slightly in front (+Z)
	survivor_key_light = OmniLight3D.new()
	survivor_key_light.name = "SurvivorReadabilityLight"
	survivor_key_light.light_color = Color(0.97, 0.91, 0.82)
	survivor_key_light.light_energy = 1.32
	survivor_key_light.omni_range = 2.75
	survivor_key_light.omni_attenuation = 1.85
	survivor_key_light.shadow_enabled = false
	survivor_key_light.position = Vector3(0.0, char_height * 0.80, 0.90)
	add_child(survivor_key_light)


func get_nameplate_world_pos() -> Vector3:
	if nameplate_anchor != null and is_instance_valid(nameplate_anchor):
		return nameplate_anchor.global_position
	var h := float(profile.target_height_m) if profile != null else 1.36
	return global_position + Vector3(0.0, h + 0.14, 0.0)


func is_away() -> bool:
	return activity_state == ActivityState.AWAY_SCAVENGING


func _sync_onboard_activity_state() -> void:
	if activity_state == ActivityState.AWAY_SCAVENGING:
		return
	var next_st := ActivityState.IDLE
	if not _active_action.is_empty():
		next_st = ActivityState.ONBOARD_ACTION
	elif not _path.is_empty():
		next_st = ActivityState.MOVING
	if activity_state != next_st:
		activity_state = next_st
		activity_state_changed.emit(activity_state)


func set_away_on_expedition(away: bool, exp_id: String = "") -> void:
	if away:
		cancel_current_action(false)
		_action_queue.clear()
		activity_state = ActivityState.AWAY_SCAVENGING
		away_expedition_id = exp_id
		visible = false
	else:
		away_expedition_id = ""
		_restore_from_anchor_pose(true)
		_active_action.clear()
		_path.clear()
		_action_queue.clear()
		_current_speed = 0.0
		# Ensure survivor sits on a valid walkable floor coordinate inside current region
		if navigation != null:
			var reg: Dictionary = navigation.get_region(current_region_id)
			if not reg.is_empty():
				position = Vector3(
					clampf(position.x, float(reg["min_x"]), float(reg["max_x"])),
					float(reg["floor_y"]),
					float(reg["walk_z"])
				)
		activity_state = ActivityState.IDLE
		visible = true
		_set_anim_state(_get_idle_anim())
		_set_anim_time_scale(1.0)
	activity_state_changed.emit(activity_state)
	stats_changed.emit()


func command_move_to(target_region: String, target_pos: Vector3, run_mode: bool = false, is_manual: bool = true) -> bool:
	if navigation == null or is_away() or is_dead:
		return false
	if is_manual:
		is_autonomous_task = false
		manual_override_cooldown = 12.0
	var was_anchored := _has_return_exit
	var exit_pt := _return_exit_pos
	cancel_current_action(false)
	_action_queue.clear()
	_is_running = run_mode
	var start_from := exit_pt if was_anchored else position
	_path = navigation.compute_path(current_region_id, start_from, target_region, target_pos)
	if was_anchored and position.distance_to(exit_pt) > 0.04:
		# Smoothly step out of sofa/bed/station onto walkable floor before continuing path (ZERO teleport snap!)
		_anchor_blend_active = false
		_path.push_front({
			"pos": exit_pt,
			"region_id": current_region_id,
			"is_stair": false,
			"is_gangway": false,
			"surface": navigation.get_region_surface(current_region_id),
		})
	if not _path.is_empty():
		_set_destination_region(target_region)
		nav_agent.target_position = _path[_path.size() - 1]["pos"]
		_check_turn_pulse(_path[0]["pos"])
	else:
		_set_destination_region("")
	_sync_onboard_activity_state()
	return true


func queue_station_action(action_info: Dictionary, run_mode: bool = false, replace_queue: bool = true, is_manual: bool = true) -> void:
	if is_away() or is_dead:
		return
	if is_manual:
		is_autonomous_task = false
		manual_override_cooldown = 12.0
	else:
		is_autonomous_task = true
	if replace_queue:
		cancel_current_action(false)
		_action_queue.clear()
	_action_queue.append(action_info)
	if _active_action.is_empty() and _path.is_empty():
		_start_next_queued_action(run_mode)
	_sync_onboard_activity_state()


func cancel_current_action(emit_signal: bool = true) -> void:
	var cancelled_anim := _action_main_anim
	if not _active_action.is_empty() or _action_exit_timer > 0.0:
		var lbl := str(_active_action.get("display_label", _active_action.get("label", "Action")))
		_action_exit_timer = 0.0
		_action_exit_anim = ""
		_action_intro_timer = 0.0
		_restore_from_anchor_pose(false)
		_active_action.clear()
		interaction_phase = InteractionPhase.NONE
		_set_anim_state(_get_idle_anim())
		_set_anim_time_scale(1.0)
		action_audio_phase.emit(cancelled_anim, "cancel")
		if emit_signal:
			action_cancelled.emit(lbl)
	_path.clear()
	_set_destination_region("")
	_current_speed = 0.0
	interaction_phase = InteractionPhase.NONE
	_sync_onboard_activity_state()


func _start_anchor_blend(target_pos: Vector3, duration: float = 0.28) -> void:
	if position.distance_to(target_pos) < 0.004:
		position = target_pos
		_anchor_blend_active = false
		return
	_anchor_blend_from = position
	_anchor_blend_to = target_pos
	_anchor_blend_elapsed = 0.0
	_anchor_blend_duration = clampf(duration, 0.18, 0.36)
	_anchor_blend_active = true


func _step_anchor_blend(delta: float) -> void:
	if not _anchor_blend_active:
		return
	_anchor_blend_elapsed += delta
	var t := clampf(_anchor_blend_elapsed / maxf(0.05, _anchor_blend_duration), 0.0, 1.0)
	# Cubic smoothstep ease-in-out for natural weight settling
	var eased := t * t * (3.0 - 2.0 * t)
	position = _anchor_blend_from.lerp(_anchor_blend_to, eased)
	if t >= 1.0:
		position = _anchor_blend_to
		_anchor_blend_active = false


func _restore_from_anchor_pose(immediate: bool = false) -> void:
	if _has_return_exit:
		if immediate:
			position = _return_exit_pos
			_anchor_blend_active = false
		else:
			_start_anchor_blend(_return_exit_pos, 0.24)
		_has_return_exit = false
	if contact_shadow != null:
		contact_shadow.visible = true


func _start_next_queued_action(run_mode: bool = false) -> void:
	if _action_queue.is_empty():
		return
	var next_act: Dictionary = _action_queue[0]
	var target_reg := str(next_act.get("region_id", current_region_id))
	var anchors: Dictionary = next_act.get("anchors", {})
	var approach_pos: Vector3 = anchors.get("ApproachPoint", next_act.get("stand_pos", position))
	_is_running = run_mode
	_path = navigation.compute_path(current_region_id, position, target_reg, approach_pos)
	if _path.is_empty():
		_set_destination_region("")
		_begin_active_action(_action_queue.pop_front())
	else:
		_set_destination_region(target_reg)
		interaction_phase = InteractionPhase.APPROACH
		nav_agent.target_position = approach_pos
		_check_turn_pulse(_path[0]["pos"])


func _check_turn_pulse(next_pt: Vector3) -> void:
	var to_next := next_pt - position
	if absf(to_next.x) > 0.1 or absf(to_next.z) > 0.1:
		var desired := atan2(to_next.x, to_next.z)
		var diff := absf(angle_difference(_facing_yaw, desired))
		if diff > 1.75:
			_turn_timer = 0.28
			_target_yaw = desired


func _begin_active_action(act: Dictionary) -> void:
	_active_action = act.duplicate(true)
	_active_action["completed"] = false
	var base_dur := float(_active_action.get("duration", 3.5))
	var cat := str(_active_action.get("category", "general"))
	var eff_dur: float = profile.get_effective_action_duration(base_dur, cat, energy, satiety, morale) if profile != null else base_dur
	_active_action["duration"] = eff_dur
	_active_action["elapsed"] = 0.0
	_work_sfx_accum = 0.0

	var anchors: Dictionary = _active_action.get("anchors", {})
	_return_exit_pos = anchors.get("ExitPoint", position)
	_has_return_exit = true

	var anim_name := str(_active_action.get("anim", "interact"))
	_action_main_anim = anim_name
	_action_intro_timer = 0.0
	_action_exit_timer = 0.0
	_action_exit_anim = ""

	if anim_name == "sleep" and bool(anchors.get("has_sleep_anchor", false)):
		_start_anchor_blend(anchors["SleepPoint"], 0.30)
		_target_yaw = float(anchors.get("FacingDirection", PI * 0.5))
		if contact_shadow != null:
			contact_shadow.visible = false
		_action_intro_timer = 0.58
		_action_exit_anim = "get_up"
		interaction_phase = InteractionPhase.ENTER_POSE
		_set_anim_state("lie_down")
	elif (anim_name == "sit" or anim_name == "seated_idle") and bool(anchors.get("has_sit_anchor", false)):
		_start_anchor_blend(anchors["SitPoint"], 0.28)
		_target_yaw = float(anchors.get("FacingDirection", 0.22))
		_action_main_anim = "seated_idle"
		_action_intro_timer = 0.48
		_action_exit_anim = "stand_up"
		interaction_phase = InteractionPhase.ENTER_POSE
		_set_anim_state("sit_down")
	else:
		if anchors.has("ActionPoint"):
			_start_anchor_blend(anchors["ActionPoint"], 0.24)
		_target_yaw = float(anchors.get("FacingDirection", PI * 0.88))
		interaction_phase = InteractionPhase.ACTION_LOOP
		_set_anim_state(anim_name)

	_set_anim_time_scale(1.0)

	action_audio_phase.emit(_action_main_anim, "enter")
	match _action_main_anim:
		"cook": sfx_requested.emit("cook")
		"repair": sfx_requested.emit("repair")
		"radio": sfx_requested.emit("radio")
		_: sfx_requested.emit("interact")

	action_started.emit(str(_active_action.get("display_label", _active_action.get("label", "Working"))), eff_dur)


func step_controller(delta: float, time_scale: float, is_raining: bool, is_night: bool, cabin_temp_c: float = 16.5) -> void:
	if delta <= 0.0 or is_dead:
		return
	var sim_dt := delta * maxf(0.0, time_scale)
	if manual_override_cooldown > 0.0:
		manual_override_cooldown = maxf(0.0, manual_override_cooldown - sim_dt)
	if combat_cooldown > 0.0:
		combat_cooldown = maxf(0.0, combat_cooldown - maxf(delta, sim_dt))

	# Restrained local contrast boost ensuring clear character readability across all compartments & dark locomotive
	var dark_boost := 0.24
	if is_night:
		dark_boost += 0.56
	elif is_raining:
		dark_boost += 0.20
	if current_car_id == "locomotive":
		dark_boost += 0.36
	set_night_readability_factor(clampf(dark_boost, 0.0, 1.0))

	if _turn_timer > 0.0:
		_turn_timer = maxf(0.0, _turn_timer - delta)

	# Smooth eased position interpolation for furniture entry/exit (eliminates teleport snaps!)
	if _anchor_blend_active:
		_step_anchor_blend(delta * maxf(1.0, time_scale))

	if _action_exit_timer > 0.0:
		_action_exit_timer = maxf(0.0, _action_exit_timer - delta * maxf(1.0, time_scale))
		_set_anim_time_scale(clampf(maxf(1.0, time_scale), 1.0, 3.0))
		if _action_exit_timer <= 0.0:
			_action_exit_anim = ""
			_restore_from_anchor_pose(false)
			interaction_phase = InteractionPhase.NONE
			_set_anim_state(_get_idle_anim())
			_set_anim_time_scale(1.0)
	elif not _path.is_empty():
		_step_movement(delta, maxf(1.0, time_scale))
	elif not _active_action.is_empty():
		_set_anim_time_scale(clampf(maxf(1.0, time_scale), 1.0, 3.0))
		_step_active_action(sim_dt)
	elif not _action_queue.is_empty():
		_start_next_queued_action(false)
	else:
		_current_speed = move_toward(_current_speed, 0.0, delta * 8.0)
		interaction_phase = InteractionPhase.NONE
		_set_anim_time_scale(1.0)
		_idle_var_timer -= delta
		if _idle_var_timer <= 0.0:
			_idle_var_timer = 7.5 if _current_anim == "idle_glance" else 9.0
			if energy >= 25.0:
				_set_anim_state("idle_glance" if _current_anim == "idle" else "idle")
			else:
				_set_anim_state("exhausted_idle")
		elif _current_anim != "idle" and _current_anim != "idle_glance" and _current_anim != "exhausted_idle":
			_set_anim_state(_get_idle_anim())

	if model_pivot != null:
		var turn_rate := 13.5 if _turn_timer > 0.0 else 10.5
		_facing_yaw = lerp_angle(_facing_yaw, _target_yaw, clampf(delta * turn_rate, 0.0, 1.0))
		model_pivot.rotation.y = _facing_yaw

	if sim_dt > 0.0:
		var game_hours := sim_dt * (1.0 / 30.0)
		_step_survival_stats(game_hours, is_raining, is_night, cabin_temp_c)
	_sync_onboard_activity_state()


func _step_movement(delta: float, speed_scale: float) -> void:
	var node_info: Dictionary = _path[0]
	var next_pt: Vector3 = node_info["pos"]
	var next_reg: String = str(node_info["region_id"])
	var is_stair: bool = bool(node_info.get("is_stair", false))
	var is_gangway: bool = bool(node_info.get("is_gangway", false))
	_current_surface = str(node_info.get("surface", "metal_loco" if current_region_id == "loco_deck" else "wood_living"))

	var nom_walk: float = profile.get_walk_speed_mps()
	var nom_run: float = profile.get_run_speed_mps()
	var can_run: bool = _is_running and energy > 15.0 and health >= 45.0
	var is_injured_gait: bool = (health < 45.0 or energy < 18.0)
	var is_tired_gait: bool = (not is_injured_gait) and (not can_run) and (energy < 40.0)
	var is_sad_gait: bool = (not is_injured_gait) and (not can_run) and (not is_tired_gait) and (morale < 40.0)
	var desired_speed: float = nom_run if can_run else nom_walk

	if is_injured_gait:
		desired_speed *= 0.72
	elif is_tired_gait:
		desired_speed *= 0.80
	elif is_sad_gait:
		desired_speed *= 0.84
	if satiety < 20.0:
		desired_speed *= 0.86
	if is_stair:
		desired_speed *= 0.66
	elif is_gangway:
		desired_speed *= 0.86

	var to_next := next_pt - position
	var dist := to_next.length()
	if absf(to_next.x) > 0.02 or absf(to_next.z) > 0.02:
		_target_yaw = atan2(to_next.x, to_next.z)

	# Smooth 180-deg reversal pivot: decelerate into weight-shift turn before accelerating forward (no skating feet!)
	var yaw_err := absf(angle_difference(_facing_yaw, _target_yaw))
	var in_pivot := (_turn_timer > 0.0 and yaw_err > 0.45)
	if not in_pivot and _turn_timer > 0.0 and yaw_err <= 0.45:
		_turn_timer = 0.0

	var dist_to_final := position.distance_to(_path[_path.size() - 1]["pos"])
	if in_pivot:
		_current_speed = move_toward(_current_speed, 0.14, delta * 10.5)
	else:
		if _path.size() == 1 and dist_to_final < 0.65:
			desired_speed = maxf(0.46, desired_speed * (dist_to_final / 0.65))
		_current_speed = move_toward(_current_speed, desired_speed, delta * 5.4)

	var step_dist := _current_speed * delta * speed_scale

	var ref_speed := nom_walk
	if in_pivot:
		_set_anim_state("turn")
		_set_anim_time_scale(clampf(speed_scale, 1.0, 2.4))
	elif is_stair:
		ref_speed = nom_walk * 0.66
		if next_pt.y > position.y + 0.04:
			_set_anim_state("walk_upstairs")
		else:
			_set_anim_state("walk_downstairs")
		_set_anim_time_scale((_current_speed / maxf(0.35, ref_speed)) * clampf(speed_scale, 1.0, 3.0))
	elif is_injured_gait:
		ref_speed = nom_walk * 0.72
		_set_anim_state("injured_walk")
		_set_anim_time_scale((_current_speed / maxf(0.35, ref_speed)) * clampf(speed_scale, 1.0, 3.0))
	elif can_run:
		ref_speed = nom_run
		_set_anim_state("run")
		_set_anim_time_scale((_current_speed / maxf(0.35, ref_speed)) * clampf(speed_scale, 1.0, 3.0))
	elif is_tired_gait:
		ref_speed = nom_walk * 0.80
		_set_anim_state("tired_walk")
		_set_anim_time_scale((_current_speed / maxf(0.35, ref_speed)) * clampf(speed_scale, 1.0, 3.0))
	elif is_sad_gait:
		ref_speed = nom_walk * 0.84
		_set_anim_state("sad_walk")
		_set_anim_time_scale((_current_speed / maxf(0.35, ref_speed)) * clampf(speed_scale, 1.0, 3.0))
	else:
		_set_anim_state("walk")
		_set_anim_time_scale((_current_speed / maxf(0.35, ref_speed)) * clampf(speed_scale, 1.0, 3.0))

	if dist <= step_dist + 0.02:
		position = next_pt
		_path.remove_at(0)
		if current_region_id != next_reg:
			current_region_id = next_reg
			var reg: Dictionary = navigation.get_region(next_reg)
			if not reg.is_empty():
				current_car_id = str(reg["car_id"])
				current_floor = int(reg["floor"])
			if is_gangway:
				sfx_requested.emit("door")
			region_changed.emit(current_region_id, current_car_id)
		if _path.is_empty():
			_set_destination_region("")
			_current_speed = 0.0
			_is_running = false
			_set_anim_time_scale(1.0)
			if not _action_queue.is_empty():
				_begin_active_action(_action_queue.pop_front())
			else:
				interaction_phase = InteractionPhase.NONE
				_set_anim_state(_get_idle_anim())
	else:
		position = position.move_toward(next_pt, step_dist)


func _step_active_action(sim_dt: float) -> void:
	if bool(_active_action.get("completed", false)):
		return
	if _action_intro_timer > 0.0:
		_action_intro_timer = maxf(0.0, _action_intro_timer - maxf(sim_dt, 0.016))
		if _action_intro_timer <= 0.0:
			interaction_phase = InteractionPhase.ACTION_LOOP
			_set_anim_state(_action_main_anim)
			action_audio_phase.emit(_action_main_anim, "loop")

	var dur := maxf(0.1, float(_active_action["duration"]))
	var elapsed := float(_active_action["elapsed"]) + sim_dt
	_active_action["elapsed"] = elapsed

	# Synchronized periodic action-loop audio cues
	_work_sfx_accum += sim_dt
	if _work_sfx_accum >= 1.65:
		_work_sfx_accum = 0.0
		action_audio_phase.emit(_action_main_anim, "loop")

	if _action_main_anim == "sleep" and sim_dt > 0.0:
		var extra_h := (2.4 / dur) * sim_dt
		sleep_time_tick.emit(extra_h)

	var prog := clampf(elapsed / dur, 0.0, 1.0)
	action_progressed.emit(str(_active_action.get("display_label", _active_action.get("label", "Working"))), prog)
	if elapsed >= dur:
		_active_action["completed"] = true
		var finished := _active_action.duplicate(true)
		var exit_anim := _action_exit_anim
		var finished_anim := _action_main_anim
		_active_action.clear()
		action_audio_phase.emit(finished_anim, "complete")
		if exit_anim != "":
			interaction_phase = InteractionPhase.EXIT_POSE
			_action_exit_timer = 0.52
			_set_anim_state(exit_anim)
			# Begin smooth eased return to walkable floor simultaneously with stand_up / get_up!
			_restore_from_anchor_pose(false)
		else:
			_restore_from_anchor_pose(false)
			interaction_phase = InteractionPhase.NONE
			_set_anim_state(_get_idle_anim())
		action_completed.emit(finished)


func _step_survival_stats(game_hours: float, is_raining: bool, is_night: bool, cabin_temp_c: float = 16.5) -> void:
	if balance == null or is_dead:
		return
	var run_fatigue := 1.45 if (_is_running and not _path.is_empty()) else 1.0
	var cold_fatigue := 1.28 if body_temp_c < 35.8 else 1.0
	var resilience_factor := lerpf(1.15, 0.72, float(profile.skill_mental_resilience) / 100.0)

	satiety = clampf(satiety - float(balance.satiety_decay_per_hour) * game_hours, 0.0, 100.0)
	hydration = clampf(hydration - float(balance.hydration_decay_per_hour) * game_hours, 0.0, 100.0)
	energy = clampf(energy - float(balance.energy_decay_per_hour) * run_fatigue * cold_fatigue * game_hours, 0.0, 100.0)

	var morale_loss := 0.0
	if is_raining:
		morale_loss += float(balance.morale_rain_decay_per_hour)
	if is_night:
		morale_loss += float(balance.morale_night_decay_per_hour)
	if satiety < 25.0 or hydration < 25.0 or energy < 20.0:
		morale_loss += 1.2
	if body_temp_c < 35.8:
		morale_loss += 0.85
	morale = clampf(morale - morale_loss * resilience_factor * game_hours, 0.0, 100.0)

	# V0.6.0 Cabin Temperature & Hypothermia Physics
	var in_bed := (_current_anim == "sleep" or _current_anim == "lie_down")
	if cabin_temp_c < 10.0 and not in_bed:
		var drop_rate := float(balance.cold_temp_drop_per_hour) + (10.0 - cabin_temp_c) * 0.095
		body_temp_c = maxf(33.2, body_temp_c - drop_rate * game_hours)
	elif cabin_temp_c >= 16.0 or in_bed:
		var rec_rate := float(balance.warm_temp_recovery_per_hour) + (0.45 if in_bed else 0.0)
		if body_temp_c > 36.6:
			body_temp_c = maxf(36.6, body_temp_c - 0.25 * game_hours)
		else:
			body_temp_c = minf(36.6, body_temp_c + rec_rate * game_hours)
	else:
		var target_temp := lerpf(35.6, 36.5, clampf((cabin_temp_c - 10.0) / 6.0, 0.0, 1.0))
		if is_raining and is_night and cabin_temp_c >= 15.0:
			target_temp = 36.2
		if body_temp_c > target_temp:
			body_temp_c = maxf(target_temp, body_temp_c - float(balance.cold_temp_drop_per_hour) * game_hours)
		else:
			body_temp_c = minf(target_temp, body_temp_c + float(balance.warm_temp_recovery_per_hour) * game_hours)

	if body_temp_c < 35.0:
		if not _hypo_warned:
			_hypo_warned = true
			hypothermia_warning.emit(self)
	elif body_temp_c >= 35.4:
		_hypo_warned = false

	var hp_loss := 0.0
	if satiety <= 0.1:
		hp_loss += float(balance.starvation_health_loss_per_hour)
	if hydration <= 0.1:
		hp_loss += float(balance.dehydration_health_loss_per_hour)
	if infection > 10.0:
		hp_loss += float(balance.infection_health_loss_per_hour) * (infection / 50.0)
	if body_temp_c < 35.0:
		hp_loss += (35.2 - body_temp_c) * 5.2
	if hp_loss > 0.0:
		health = clampf(health - hp_loss * game_hours, 0.0, 100.0)

	check_vital_death(game_hours)

	_stat_emit_accum += game_hours
	if _stat_emit_accum >= 0.02:
		_stat_emit_accum = 0.0
		stats_changed.emit()


func check_vital_death(game_hours: float = 0.0) -> bool:
	if is_dead:
		return true
	if body_temp_c <= 34.0:
		hypothermia_fatal_hours += maxf(game_hours, 0.05)
	elif body_temp_c > 34.2:
		hypothermia_fatal_hours = maxf(0.0, hypothermia_fatal_hours - game_hours)
	if health <= 0.0:
		mark_dead("health")
		return true
	if infection >= 100.0:
		mark_dead("infection")
		return true
	if body_temp_c <= 34.0 and hypothermia_fatal_hours >= 0.20:
		mark_dead("hypothermia")
		return true
	return false


func mark_dead(cause: String) -> void:
	if is_dead:
		return
	is_dead = true
	death_cause = cause
	health = 0.0
	cancel_current_action(false)
	_action_queue.clear()
	visible = false
	stats_changed.emit()
	survivor_died.emit(self, cause)


func get_combat_power(inv: Node = null) -> float:
	var base_dmg := 16.0
	if inv != null:
		if int(inv.get_total_qty("crowbar")) > 0:
			base_dmg = 36.0
		elif int(inv.get_total_qty("railway_wrench")) > 0:
			base_dmg = 32.0
		elif int(inv.get_total_qty("mechanical_tools")) > 0:
			base_dmg = 24.0
	var trait_bonus: float = float(profile.combat_defense_bonus) if (profile != null and "combat_defense_bonus" in profile) else 0.0
	var stamina_mult := lerpf(0.65, 1.0, clampf(energy / 45.0, 0.0, 1.0))
	return maxf(8.0, base_dmg * (1.0 + trait_bonus) * stamina_mult)


func apply_stat_delta(deltas: Dictionary) -> void:
	if deltas.has("health"):
		health = clampf(health + float(deltas["health"]), 0.0, 100.0)
	if deltas.has("satiety"):
		satiety = clampf(satiety + float(deltas["satiety"]), 0.0, 100.0)
	if deltas.has("hydration"):
		hydration = clampf(hydration + float(deltas["hydration"]), 0.0, 100.0)
	if deltas.has("energy"):
		energy = clampf(energy + float(deltas["energy"]), 0.0, 100.0)
	if deltas.has("morale"):
		morale = clampf(morale + float(deltas["morale"]), 0.0, 100.0)
	if deltas.has("infection"):
		infection = clampf(infection + float(deltas["infection"]), 0.0, 100.0)
	if deltas.has("temp_boost"):
		body_temp_c = clampf(body_temp_c + float(deltas["temp_boost"]), 34.5, 39.5)
	stats_changed.emit()


func get_physical_condition() -> String:
	var tags: Array[String] = []
	if health < 45.0: tags.append(tr("COND_INJURED"))
	if infection > 15.0: tags.append(tr("COND_SICK"))
	if hydration < 30.0: tags.append(tr("COND_THIRSTY"))
	if satiety < 30.0: tags.append(tr("COND_HUNGRY"))
	if energy < 25.0: tags.append(tr("COND_EXHAUSTED"))
	elif energy < 58.0: tags.append(tr("COND_TIRED"))
	elif energy >= 88.0 and tags.is_empty(): tags.append(tr("COND_WELL_RESTED"))
	if body_temp_c < 35.0: tags.append(tr("COND_HYPOTHERMIA"))
	elif body_temp_c < 35.8: tags.append(tr("COND_CHILLED"))
	return ", ".join(tags) if not tags.is_empty() else tr("COND_STABLE")


func get_mental_condition() -> String:
	if morale >= 75.0:
		return tr("MENTAL_RESOLVED")
	elif morale >= 50.0:
		return tr("MENTAL_STEADY")
	elif morale >= 30.0:
		return tr("MENTAL_SAD")
	return tr("MENTAL_DEPRESSED")


func get_condition_summary() -> String:
	return "%s • %s" % [get_physical_condition(), get_mental_condition()]


func get_current_action_label() -> String:
	if is_dead:
		return tr("PARTY_DEAD_TAG")
	if activity_state == ActivityState.AWAY_SCAVENGING:
		return tr("HUD_SURVIVOR_AWAY")
	if not _active_action.is_empty():
		return str(_active_action.get("display_label", _active_action.get("label", tr("ACT_WORKING"))))
	if not _path.is_empty():
		return tr("ACT_RUNNING") if _is_running else tr("ACT_WALKING")
	return tr("ACT_IDLE")


func get_active_station_id() -> String:
	return str(_active_action.get("station_id", ""))


func get_current_action_progress() -> float:
	if _active_action.is_empty():
		return 0.0
	return clampf(float(_active_action.get("elapsed", 0.0)) / maxf(0.1, float(_active_action.get("duration", 1.0))), 0.0, 1.0)


func get_current_action_remaining_sec() -> float:
	if _active_action.is_empty():
		return 0.0
	return maxf(0.0, float(_active_action.get("duration", 0.0)) - float(_active_action.get("elapsed", 0.0)))


func is_busy() -> bool:
	return not _active_action.is_empty() or not _path.is_empty()


func _get_idle_anim() -> String:
	return "exhausted_idle" if energy < 25.0 else "idle"


func _set_anim_time_scale(ts: float) -> void:
	var clamped := clampf(ts, 0.35, 3.60)
	_anim_time_scale = clamped
	if anim_tree != null:
		anim_tree.set(_time_scale_param, clamped)
	if anim_player != null and anim_player.speed_scale != 1.0:
		anim_player.speed_scale = 1.0


func get_anim_time_scale() -> float:
	return _anim_time_scale


func _set_anim_state(state_name: String) -> void:
	if _current_anim == state_name:
		return
	_current_anim = state_name
	if anim_playback != null:
		anim_playback.travel(state_name)
	elif anim_player != null and anim_player.has_animation(state_name):
		anim_player.play(state_name)


func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for c in node.get_children():
		var found := _find_skeleton(c)
		if found != null:
			return found
	return null


func export_save_data() -> Dictionary:
	var save_pos := _return_exit_pos if _has_return_exit else position
	return {
		"profile_id": str(profile.id) if profile != null else "tomasz_kowalski",
		"region_id": current_region_id,
		"car_id": current_car_id,
		"floor": current_floor,
		"pos": [save_pos.x, save_pos.y, save_pos.z],
		"activity_state": activity_state,
		"away_expedition_id": away_expedition_id,
		"health": health,
		"satiety": satiety,
		"hydration": hydration,
		"energy": energy,
		"morale": morale,
		"infection": infection,
		"body_temp_c": body_temp_c,
		"is_dead": is_dead,
		"death_cause": death_cause,
		"hypothermia_fatal_hours": hypothermia_fatal_hours,
	}


func import_save_data(data: Dictionary) -> void:
	if data.is_empty():
		return
	health = clampf(float(data.get("health", health)), 0.0, 100.0)
	satiety = clampf(float(data.get("satiety", satiety)), 0.0, 100.0)
	hydration = clampf(float(data.get("hydration", hydration)), 0.0, 100.0)
	energy = clampf(float(data.get("energy", energy)), 0.0, 100.0)
	morale = clampf(float(data.get("morale", morale)), 0.0, 100.0)
	infection = clampf(float(data.get("infection", infection)), 0.0, 100.0)
	body_temp_c = clampf(float(data.get("body_temp_c", body_temp_c)), 33.2, 40.0)
	is_dead = bool(data.get("is_dead", false))
	death_cause = str(data.get("death_cause", ""))
	hypothermia_fatal_hours = float(data.get("hypothermia_fatal_hours", 0.0))
	activity_state = clampi(int(data.get("activity_state", ActivityState.IDLE)), 0, ActivityState.AWAY_SCAVENGING)
	away_expedition_id = str(data.get("away_expedition_id", ""))
	_active_action.clear()
	_path.clear()
	_action_queue.clear()
	_action_intro_timer = 0.0
	_action_exit_timer = 0.0
	_action_exit_anim = ""
	_has_return_exit = false
	interaction_phase = InteractionPhase.NONE
	if activity_state != ActivityState.AWAY_SCAVENGING:
		activity_state = ActivityState.IDLE
	var rid := str(data.get("region_id", current_region_id))
	if navigation != null and not navigation.get_region(rid).is_empty():
		current_region_id = rid
		var reg: Dictionary = navigation.get_region(rid)
		current_car_id = str(reg["car_id"])
		current_floor = int(reg["floor"])
		var p_arr: Array = data.get("pos", [])
		if p_arr.size() >= 3:
			var px := clampf(float(p_arr[0]), float(reg["min_x"]), float(reg["max_x"]))
			position = Vector3(px, float(reg["floor_y"]), float(reg["walk_z"]))
	_set_anim_state(_get_idle_anim())
	_anchor_blend_active = false
	_set_anim_time_scale(1.0)
	stats_changed.emit()
