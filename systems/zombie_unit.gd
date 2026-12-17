extends Node3D

# V0.8.3 Multi-Variant Height-Matched Tripo 3D Horror Zombie (`ZombieUnit3D`).
# - Auto-discovers all decimated (<= 3,500 tris) Tripo `.glb` variants in `res://assets/characters/zombies/`
#   (e.g., `zombie_character.glb`, `zombie_doctor.glb`, `zombie_man.glb`, `zombie_soldier.glb`), falling back
#   gracefully to `ZombieTripoSculptor` if none exist.
# - STRICT HEIGHT NORMALIZATION: Measures exact unscaled mesh AABB height and applies a uniform scale so every
#   zombie stands at `98%–103%` of the controlled survivor's exact world-space height (`feet grounded at Y = 0.0`).
# - Applies desaturated wet-grime PBR shader + subtle dark inverted-hull outline shader.
# - Inspects each `.glb` for an embedded `Skeleton3D`: drives 15 skeletal bones cleanly when rigged (or multi-axis
#   procedural horror motion when unrigged), including synchronized attack wind-up -> 42% impact frame -> recovery,
#   hit-stagger knockback recoil, and dramatic grounded floor death-topple into a lying corpse pose.

signal attack_impact_frame(zombie_unit: Node3D)

enum State {
	SHAMBLING = 0,
	BASHING_BARRICADE = 1,
	BASHING_BULKHEAD = 2,
	ATTACKING_SURVIVOR = 3,
	DEAD = 4,
}

const ZombieShader := preload("res://shaders/zombie_infected.gdshader")
const TripoZombiePBRShader := preload("res://shaders/tripo_zombie_pbr.gdshader")
const ZombieHullShader := preload("res://shaders/zombie_outline_hull.gdshader")
const ZombieSculptor := preload("res://assets/characters/zombie_tripo_sculptor.gd")

const ZOMBIE_GLB_DIR := "res://assets/characters/zombies"
const KNOWN_ZOMBIE_VARIANTS: Array[String] = [
	"res://assets/characters/zombies/zombie_character.glb",
	"res://assets/characters/zombies/zombie_doctor.glb",
	"res://assets/characters/zombies/zombie_man.glb",
	"res://assets/characters/zombies/zombie_soldier.glb",
]

const ATTACK_SWING_DURATION := 0.78
const ATTACK_IMPACT_RATIO := 0.42
const TARGET_SURVIVOR_HEIGHT_RATIO := 0.98

static var _discovered_glb_paths: Array[String] = []
static var _discovery_done: bool = false
static var _packed_cache: Dictionary = {}

static var _shared_hull_mat: ShaderMaterial
static var _shared_skin_mat: ShaderMaterial
static var _shared_coat_mat: ShaderMaterial
static var _shared_ragged_coat_mat: ShaderMaterial
static var _shared_ribs_mat: ShaderMaterial
static var _shared_pants_mat: ShaderMaterial
static var _shared_boot_mat: StandardMaterial3D
static var _shared_socket_mat: StandardMaterial3D
static var _shared_eye_milky_mat: StandardMaterial3D
static var _shared_eye_blood_mat: StandardMaterial3D
static var _shared_hp_bg_mat: StandardMaterial3D
static var _shared_hp_fg_mat: StandardMaterial3D

var zombie_id: String = ""
var variant_id: String = ""
var variant_res_path: String = ""
var current_car_id: String = "carriage_7"
var current_car_idx: int = 0
var floor_y: float = 0.24
var walk_z: float = 1.05

var max_hp: float = 78.0
var hp: float = 78.0
var move_speed_mps: float = 1.12
var attack_cooldown: float = 0.0
var state: int = State.SHAMBLING

var _anim_phase: float = 0.0
var _death_collapse_t: float = 0.0
var is_moving_horizontally: bool = true
var current_anim_name: String = "zombie_shamble"

# Synchronized Melee Attack & Stagger State (ZERO Ghost / Idle Proximity Damage!)
var _attack_anim_active: bool = false
var _attack_anim_elapsed: float = 0.0
var _attack_impact_fired: bool = false
var _pending_impact_hit: bool = false
var _stagger_timer: float = 0.0
var _stagger_dir_x: float = 0.0
var _hit_flash_amount: float = 0.0

# Height Normalization & Rig References
var has_embedded_skeleton: bool = false
var using_tripo_glb: bool = false
var raw_unscaled_height_m: float = 1.0
var raw_min_y_m: float = 0.0
var normalized_world_height_m: float = 1.36
var _height_ratio_seed: float = 1.0

var _root_yaw: Node3D
var _model_scale_pivot: Node3D
var _model_motion_pivot: Node3D
var _glb_instance: Node3D
var _skeleton: Skeleton3D
var _bone_idx: Dictionary = {}
var _bone_rest_pos: Dictionary = {}
var _tripo_materials: Array[ShaderMaterial] = []

# Procedural fallback & backward-compatible rig nodes
var _pelvis: Node3D
var _torso: Node3D
var _neck: Node3D
var _head: Node3D
var _arm_l: Node3D
var _forearm_l: Node3D
var _arm_r: Node3D
var _forearm_r: Node3D
var _leg_l: Node3D
var _shin_l: Node3D
var _leg_r: Node3D
var _shin_r: Node3D

var _hp_bg: MeshInstance3D
var _hp_fill: MeshInstance3D
var _alert_lbl: Label3D
var _combat_ring: MeshInstance3D
var _combat_ring_mat: StandardMaterial3D
var _pick_area: Area3D
var _pick_shape: BoxShape3D
var _cached_tri_count: int = 0

var facing_dir_x: float = 1.0
var ai_alert_mode: String = "patrol"
var combat_highlight_active: bool = false
var combat_locked_target: bool = false
var peek_lurker_active: bool = false


static func get_discovered_zombie_glb_paths() -> Array[String]:
	if _discovery_done:
		return _discovered_glb_paths
	_discovery_done = true
	_discovered_glb_paths.clear()

	# 1. Scan res://assets/characters/zombies/ dynamically (works both in editor/headless and exported PCK!)
	var dir := DirAccess.open(ZOMBIE_GLB_DIR)
	if dir != null:
		var files: PackedStringArray = dir.get_files()
		files.sort()
		for f in files:
			var clean := f.trim_suffix(".remap").trim_suffix(".import")
			if (clean.ends_with(".glb") or clean.ends_with(".gltf")) and clean.to_lower().contains("zombie"):
				var rp := ZOMBIE_GLB_DIR + "/" + clean
				if not _discovered_glb_paths.has(rp) and ResourceLoader.exists(rp):
					_discovered_glb_paths.append(rp)

	# 2. Ensure known imported variants are included even on Android APK virtual filesystem
	for kp in KNOWN_ZOMBIE_VARIANTS:
		if not _discovered_glb_paths.has(kp) and ResourceLoader.exists(kp):
			_discovered_glb_paths.append(kp)

	return _discovered_glb_paths


static func _make_infected_mat(
	base_col: Color,
	stain_col: Color,
	dirt_col: Color,
	stain_amt: float,
	wet_amt: float,
	g_scale: float,
	rough: float,
	rim_s: float,
	ragged_clip: bool = false
) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = ZombieShader
	sm.set_shader_parameter("base_color", base_col)
	sm.set_shader_parameter("stain_color", stain_col)
	sm.set_shader_parameter("dirt_color", dirt_col)
	sm.set_shader_parameter("rim_tint", Color(0.42, 0.46, 0.48, 1.0))
	sm.set_shader_parameter("grunge_scale", g_scale)
	sm.set_shader_parameter("stain_amount", stain_amt)
	sm.set_shader_parameter("wet_grime_amount", wet_amt)
	sm.set_shader_parameter("roughness_base", rough)
	sm.set_shader_parameter("rim_strength", rim_s)
	sm.set_shader_parameter("ragged_alpha_clip", 1.0 if ragged_clip else 0.0)
	if not ragged_clip:
		sm.next_pass = _shared_hull_mat
	return sm


static func _ensure_shared_materials() -> void:
	if _shared_hull_mat != null:
		return

	_shared_hull_mat = ShaderMaterial.new()
	_shared_hull_mat.shader = ZombieHullShader
	_shared_hull_mat.set_shader_parameter("hull_color", Color(0.020, 0.022, 0.026, 1.0))
	_shared_hull_mat.set_shader_parameter("hull_width", 0.0052)

	_shared_skin_mat = _make_infected_mat(Color(0.39, 0.40, 0.35), Color(0.16, 0.05, 0.04), Color(0.13, 0.12, 0.10), 0.52, 0.55, 11.5, 0.84, 0.20, false)
	_shared_coat_mat = _make_infected_mat(Color(0.18, 0.19, 0.16), Color(0.12, 0.04, 0.04), Color(0.08, 0.08, 0.07), 0.54, 0.42, 8.0, 0.94, 0.16, false)
	_shared_ragged_coat_mat = _make_infected_mat(Color(0.17, 0.18, 0.15), Color(0.12, 0.04, 0.04), Color(0.07, 0.07, 0.06), 0.58, 0.40, 9.5, 0.95, 0.12, true)
	_shared_ribs_mat = _make_infected_mat(Color(0.27, 0.24, 0.21), Color(0.18, 0.04, 0.03), Color(0.10, 0.09, 0.08), 0.68, 0.62, 12.0, 0.82, 0.14, false)
	_shared_pants_mat = _make_infected_mat(Color(0.13, 0.14, 0.15), Color(0.10, 0.04, 0.04), Color(0.07, 0.06, 0.06), 0.48, 0.38, 8.5, 0.94, 0.14, false)

	_shared_boot_mat = StandardMaterial3D.new()
	_shared_boot_mat.albedo_color = Color(0.075, 0.070, 0.065)
	_shared_boot_mat.roughness = 0.86

	_shared_socket_mat = StandardMaterial3D.new()
	_shared_socket_mat.albedo_color = Color(0.035, 0.025, 0.025)

	_shared_eye_milky_mat = StandardMaterial3D.new()
	_shared_eye_milky_mat.albedo_color = Color(0.76, 0.78, 0.72)
	_shared_eye_milky_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	_shared_eye_blood_mat = StandardMaterial3D.new()
	_shared_eye_blood_mat.albedo_color = Color(0.82, 0.36, 0.28)
	_shared_eye_blood_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	_shared_hp_bg_mat = StandardMaterial3D.new()
	_shared_hp_bg_mat.albedo_color = Color(0.07, 0.07, 0.08, 0.88)
	_shared_hp_bg_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shared_hp_bg_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	_shared_hp_fg_mat = StandardMaterial3D.new()
	_shared_hp_fg_mat.albedo_color = Color(0.84, 0.22, 0.16, 0.95)
	_shared_hp_fg_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shared_hp_fg_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED


func setup_zombie(
	zid: String,
	car_id: String,
	car_idx: int,
	spawn_pos: Vector3,
	phase_offset: float = 0.0,
	hp_val: float = 78.0,
	preferred_variant_idx: int = -1,
	target_survivor_height_m: float = 1.355
) -> void:
	_ensure_shared_materials()
	zombie_id = zid
	name = "ZombieUnit3D_%s" % zid
	current_car_id = car_id
	current_car_idx = car_idx
	floor_y = spawn_pos.y
	walk_z = spawn_pos.z
	position = spawn_pos
	max_hp = hp_val
	hp = hp_val
	_anim_phase = phase_offset
	_death_collapse_t = 0.0
	_attack_anim_active = false
	_attack_anim_elapsed = 0.0
	_attack_impact_fired = false
	_pending_impact_hit = false
	_stagger_timer = 0.0
	_hit_flash_amount = 0.0

	# V0.8.6 Pillar 2: Uniform live world-space height normalization strictly 0.98 * survivor_world_height (95%..100%)
	_height_ratio_seed = TARGET_SURVIVOR_HEIGHT_RATIO

	_build_zombie_hierarchy(preferred_variant_idx if preferred_variant_idx >= 0 else car_idx)
	normalize_height_to_survivor(target_survivor_height_m, _height_ratio_seed)


func _pick_variant_path(variant_idx: int) -> String:
	var paths := get_discovered_zombie_glb_paths()
	if paths.is_empty():
		return ""
	var idx := posmod(variant_idx, paths.size())
	return paths[idx]


func _build_zombie_hierarchy(variant_idx: int) -> void:
	for c in get_children():
		remove_child(c)
		c.free()
	_tripo_materials.clear()
	_bone_idx.clear()
	_bone_rest_pos.clear()
	_skeleton = null
	_glb_instance = null
	using_tripo_glb = false
	has_embedded_skeleton = false

	_root_yaw = Node3D.new()
	_root_yaw.name = "ZombieYawPivot"
	_root_yaw.rotation.y = PI * 0.5 if facing_dir_x >= 0.0 else -PI * 0.5
	add_child(_root_yaw)

	_model_scale_pivot = Node3D.new()
	_model_scale_pivot.name = "ZombieHeightNormPivot"
	_root_yaw.add_child(_model_scale_pivot)

	_model_motion_pivot = Node3D.new()
	_model_motion_pivot.name = "ZombieMotionPivot"
	_model_scale_pivot.add_child(_model_motion_pivot)

	# Keep dummy node references non-null for legacy property checks if using Tripo GLB
	_torso = _model_motion_pivot
	_head = _model_motion_pivot
	_forearm_l = _model_motion_pivot

	var chosen_path := _pick_variant_path(variant_idx)
	if chosen_path != "":
		if not _packed_cache.has(chosen_path):
			_packed_cache[chosen_path] = load(chosen_path) as PackedScene
		var packed: PackedScene = _packed_cache.get(chosen_path)
		if packed != null:
			var inst := packed.instantiate() as Node3D
			if inst != null:
				using_tripo_glb = true
				variant_res_path = chosen_path
				variant_id = chosen_path.get_file().get_basename()
				_glb_instance = inst
				_model_motion_pivot.add_child(_glb_instance)
				_apply_wet_grime_shader_recursive(_glb_instance)
				_skeleton = _find_skeleton_recursive(_glb_instance)
				if _skeleton != null:
					has_embedded_skeleton = true
					_cache_skeleton_bones()
				var bounds := _compute_local_mesh_y_bounds(_glb_instance, Transform3D.IDENTITY)
				raw_min_y_m = float(bounds.x)
				raw_unscaled_height_m = maxf(0.25, float(bounds.y) - float(bounds.x))

	if not using_tripo_glb:
		variant_id = "procedural_fallback"
		variant_res_path = ""
		_build_procedural_fallback_rig()
		raw_min_y_m = 0.0
		raw_unscaled_height_m = 1.48

	# Overhead HP Bar
	_hp_bg = MeshInstance3D.new()
	_hp_bg.name = "ZombieHPBg"
	var q_bg := QuadMesh.new()
	q_bg.size = Vector2(0.46, 0.052)
	_hp_bg.mesh = q_bg
	_hp_bg.material_override = _shared_hp_bg_mat
	_hp_bg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_hp_bg)

	_hp_fill = MeshInstance3D.new()
	_hp_fill.name = "ZombieHPFill"
	var q_fg := QuadMesh.new()
	q_fg.size = Vector2(0.42, 0.034)
	_hp_fill.mesh = q_fg
	_hp_fill.material_override = _shared_hp_fg_mat
	_hp_fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_hp_fill)

	# Pulsing Crimson Ground Target Ring
	_combat_ring = MeshInstance3D.new()
	_combat_ring.name = "ZombieCombatTargetRing"
	var torus := TorusMesh.new()
	torus.inner_radius = 0.34
	torus.outer_radius = 0.40
	torus.rings = 14
	torus.ring_segments = 4
	_combat_ring.mesh = torus
	_combat_ring_mat = StandardMaterial3D.new()
	_combat_ring_mat.albedo_color = Color(0.96, 0.22, 0.16, 0.85)
	_combat_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_combat_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_combat_ring_mat.no_depth_test = true
	_combat_ring.material_override = _combat_ring_mat
	_combat_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_combat_ring.position = Vector3(0.0, 0.025, 0.0)
	_combat_ring.visible = false
	add_child(_combat_ring)

	# Overhead Red/Amber Warning Indicator (? / !)
	_alert_lbl = Label3D.new()
	_alert_lbl.visible = false
	_alert_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_alert_lbl.no_depth_test = true
	_alert_lbl.font_size = 54
	_alert_lbl.outline_size = 12
	add_child(_alert_lbl)

	_cached_tri_count = _compute_own_mesh_triangles()


static func compute_world_visual_aabb(node: Node3D) -> AABB:
	if node == null:
		return AABB(Vector3.ZERO, Vector3(0.4, 1.33, 0.4))
	var min_v := Vector3(1e9, 1e9, 1e9)
	var max_v := Vector3(-1e9, -1e9, -1e9)
	var found := false
	var excluded_names := {
		"ContactShadow": true,
		"ZombieCombatTargetRing": true,
		"ZombieHPBg": true,
		"ZombieHPFill": true,
		"RightHandWeaponAttachment": true,
		"LeftHandFlashlightAttachment": true,
	}
	var stack: Array = [[node, node.global_transform if node.is_inside_tree() else node.transform]]
	while not stack.is_empty():
		var pair: Array = stack.pop_back()
		var cur: Node = pair[0]
		var acc_xf: Transform3D = pair[1]
		if cur != node and excluded_names.has(String(cur.name)):
			continue
		if cur != node and (cur is Node3D) and not (cur as Node3D).visible:
			continue
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if mi.mesh != null:
				var ab := mi.get_aabb()
				var xf: Transform3D = mi.global_transform if mi.is_inside_tree() else acc_xf
				for ix in range(2):
					for iy in range(2):
						for iz in range(2):
							var corner := ab.position + Vector3(
								ab.size.x * float(ix),
								ab.size.y * float(iy),
								ab.size.z * float(iz)
							)
							var wc: Vector3 = xf * corner
							min_v.x = minf(min_v.x, wc.x)
							min_v.y = minf(min_v.y, wc.y)
							min_v.z = minf(min_v.z, wc.z)
							max_v.x = maxf(max_v.x, wc.x)
							max_v.y = maxf(max_v.y, wc.y)
							max_v.z = maxf(max_v.z, wc.z)
							found = true
		for c in cur.get_children():
			var next_xf := acc_xf
			if c is Node3D:
				next_xf = (c as Node3D).global_transform if (c as Node3D).is_inside_tree() else (acc_xf * (c as Node3D).transform)
			stack.append([c, next_xf])
	if not found:
		var base_pos := node.global_position if node.is_inside_tree() else node.position
		return AABB(base_pos, Vector3(0.4, 1.33, 0.4))
	return AABB(min_v, max_v - min_v)


func apply_standing_idle_pose() -> void:
	if state == State.DEAD:
		return
	var prev_mov := is_moving_horizontally
	var prev_atk := _attack_anim_active
	var prev_mode := ai_alert_mode
	is_moving_horizontally = false
	_attack_anim_active = false
	ai_alert_mode = "patrol"
	if using_tripo_glb:
		_step_tripo_glb_animation(0.0)
	else:
		_step_fallback_sculpt_animation()
	is_moving_horizontally = prev_mov
	_attack_anim_active = prev_atk
	ai_alert_mode = prev_mode


func normalize_height_to_survivor(survivor_height_m: float, ratio: float = TARGET_SURVIVOR_HEIGHT_RATIO) -> float:
	var target_s_h := clampf(survivor_height_m, 0.85, 2.40)
	# Strictly 95%..100% of survivor's live rendered world height (default 0.98 * survivor_world_height)
	var clamped_ratio := clampf(ratio, 0.96, 0.995)
	var desired_h := target_s_h * clamped_ratio

	# 1. Evaluate 15-bone Skeleton3D standing idle pose & parent transforms first
	apply_standing_idle_pose()
	if _model_scale_pivot != null:
		_model_scale_pivot.scale = Vector3.ONE
		_model_scale_pivot.position = Vector3.ZERO

	# 2. Measure live unscaled world-space visual AABB via global_transform
	var unscaled_ab := compute_world_visual_aabb(self)
	raw_unscaled_height_m = maxf(0.20, unscaled_ab.size.y)
	var scale_f := desired_h / raw_unscaled_height_m
	if _model_scale_pivot != null:
		_model_scale_pivot.scale = Vector3.ONE * scale_f

	# 3. Re-evaluate scaled world-space AABB and snap lowest world vertex (min_y) flush to floor level (Y = floor_y)!
	var scaled_ab := compute_world_visual_aabb(self)
	var ref_floor_world_y := global_position.y if is_inside_tree() else position.y
	if _model_scale_pivot != null:
		_model_scale_pivot.position = Vector3(0.0, ref_floor_world_y - scaled_ab.position.y, 0.0)

	var final_ab := compute_world_visual_aabb(self)
	normalized_world_height_m = final_ab.size.y

	if _hp_bg != null:
		_hp_bg.position = Vector3(0.0, normalized_world_height_m + 0.14, 0.08)
	if _hp_fill != null:
		var pct := clampf(hp / maxf(1.0, max_hp), 0.0, 1.0)
		_hp_fill.position = Vector3(-0.21 * (1.0 - pct), normalized_world_height_m + 0.14, 0.09)
	if _alert_lbl != null:
		_alert_lbl.position = Vector3(0.0, normalized_world_height_m + 0.30, 0.12)
	if _pick_area != null:
		_pick_area.position = Vector3(0.0, normalized_world_height_m * 0.52, 0.0)
	return normalized_world_height_m


func snap_to_floor_and_z_plane(target_floor_y: float, target_z: float) -> void:
	floor_y = target_floor_y
	walk_z = target_z
	position.y = target_floor_y
	position.z = target_z
	if is_inside_tree():
		var gp := global_position
		gp.y = target_floor_y
		gp.z = target_z
		global_position = gp
	if _model_scale_pivot != null and state != State.DEAD:
		var live_ab := compute_world_visual_aabb(self)
		var ref_floor_world_y := global_position.y if is_inside_tree() else position.y
		var err_y := ref_floor_world_y - live_ab.position.y
		if absf(err_y) > 0.001:
			_model_scale_pivot.position.y += err_y


func get_visual_world_height() -> float:
	var live_ab := compute_world_visual_aabb(self)
	if live_ab.size.y > 0.20:
		return live_ab.size.y
	return normalized_world_height_m


func _compute_local_mesh_y_bounds(node: Node, acc_xf: Transform3D) -> Vector2:
	var cur_xf := acc_xf
	if node is Node3D and node != _glb_instance:
		cur_xf = acc_xf * (node as Node3D).transform
	var min_y := 1e9
	var max_y := -1e9
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			var aabb := mi.mesh.get_aabb()
			for ix in range(2):
				for iy in range(2):
					for iz in range(2):
						var corner := aabb.position + Vector3(
							aabb.size.x * float(ix),
							aabb.size.y * float(iy),
							aabb.size.z * float(iz)
						)
						var wy := (cur_xf * corner).y
						min_y = minf(min_y, wy)
						max_y = maxf(max_y, wy)
	for c in node.get_children():
		var cb := _compute_local_mesh_y_bounds(c, cur_xf)
		if cb.x < cb.y:
			min_y = minf(min_y, cb.x)
			max_y = maxf(max_y, cb.y)
	if min_y > max_y:
		return Vector2(0.0, 1.0)
	return Vector2(min_y, max_y)


func _apply_wet_grime_shader_recursive(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if mi.mesh != null:
			for s in range(mi.mesh.get_surface_count()):
				var orig: Material = mi.get_active_material(s)
				if orig is StandardMaterial3D:
					var sm := orig as StandardMaterial3D
					var sh := ShaderMaterial.new()
					sh.shader = TripoZombiePBRShader
					if sm.albedo_texture != null:
						sh.set_shader_parameter("albedo_tex", sm.albedo_texture)
					if sm.roughness_texture != null:
						sh.set_shader_parameter("mr_tex", sm.roughness_texture)
						sh.set_shader_parameter("has_mr_tex", true)
					elif sm.metallic_texture != null:
						sh.set_shader_parameter("mr_tex", sm.metallic_texture)
						sh.set_shader_parameter("has_mr_tex", true)
					if sm.normal_texture != null:
						sh.set_shader_parameter("normal_tex", sm.normal_texture)
						sh.set_shader_parameter("has_normal_tex", true)
					sh.set_shader_parameter("wet_grime_tint", Color(0.75, 0.77, 0.72, 1.0))
					sh.set_shader_parameter("desaturation", 0.34)
					sh.set_shader_parameter("wet_sheen", 0.24)
					sh.next_pass = _shared_hull_mat
					mi.set_surface_override_material(s, sh)
					_tripo_materials.append(sh)
	for c in node.get_children():
		_apply_wet_grime_shader_recursive(c)


func _find_skeleton_recursive(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for c in node.get_children():
		var f := _find_skeleton_recursive(c)
		if f != null:
			return f
	return null


func _cache_skeleton_bones() -> void:
	if _skeleton == null:
		return
	for bname in [
		"Root", "Hips", "Spine", "Chest", "Head",
		"UpperArmL", "LowerArmL", "UpperArmR", "LowerArmR",
		"ThighL", "ShinL", "FootL", "ThighR", "ShinR", "FootR"
	]:
		var idx := _skeleton.find_bone(bname)
		if idx >= 0:
			_bone_idx[bname] = idx
			_bone_rest_pos[bname] = _skeleton.get_bone_rest(idx).origin


func _set_bone_rot(bname: String, euler: Vector3) -> void:
	if _skeleton == null or not _bone_idx.has(bname):
		return
	_skeleton.set_bone_pose_rotation(int(_bone_idx[bname]), Quaternion.from_euler(euler))


func _set_bone_pos_offset(bname: String, offset: Vector3) -> void:
	if _skeleton == null or not _bone_idx.has(bname):
		return
	var rest_p: Vector3 = _bone_rest_pos.get(bname, Vector3.ZERO)
	_skeleton.set_bone_pose_position(int(_bone_idx[bname]), rest_p + offset)


func _build_procedural_fallback_rig() -> void:
	var meshes: Dictionary = ZombieSculptor.get_meshes()
	_pelvis = Node3D.new()
	_pelvis.position = Vector3(0.0, 0.77, 0.0)
	_model_motion_pivot.add_child(_pelvis)
	_add_mesh(_pelvis, meshes["pelvis"], Vector3.ZERO, _shared_pants_mat)

	_torso = Node3D.new()
	_torso.position = Vector3(0.0, 0.05, 0.0)
	_torso.rotation = Vector3(0.32, 0.06, 0.09)
	_pelvis.add_child(_torso)
	_add_mesh(_torso, meshes["inner_ribs"], Vector3(0.0, 0.0, 0.02), _shared_ribs_mat)
	_add_mesh(_torso, meshes["torso_coat"], Vector3.ZERO, _shared_coat_mat)
	_add_mesh(_torso, meshes["ragged_skirt"], Vector3(0.0, 0.09, -0.01), _shared_ragged_coat_mat)

	_neck = Node3D.new()
	_neck.position = Vector3(0.012, 0.44, 0.025)
	_torso.add_child(_neck)
	_add_mesh(_neck, meshes["neck"], Vector3.ZERO, _shared_skin_mat)

	_head = Node3D.new()
	_head.position = Vector3(-0.005, 0.11, 0.025)
	_neck.add_child(_head)
	_add_mesh(_head, meshes["skull"], Vector3.ZERO, _shared_skin_mat)

	var arm_l_pair := _build_sculpted_arm(true, meshes)
	_arm_l = arm_l_pair[0]; _forearm_l = arm_l_pair[1]
	var arm_r_pair := _build_sculpted_arm(false, meshes)
	_arm_r = arm_r_pair[0]; _forearm_r = arm_r_pair[1]
	var leg_l_pair := _build_sculpted_leg(true, meshes)
	_leg_l = leg_l_pair[0]; _shin_l = leg_l_pair[1]
	var leg_r_pair := _build_sculpted_leg(false, meshes)
	_leg_r = leg_r_pair[0]; _shin_r = leg_r_pair[1]


func _build_sculpted_arm(is_left: bool, meshes: Dictionary) -> Array[Node3D]:
	var sign_x := -1.0 if is_left else 1.0
	var shoulder := Node3D.new()
	shoulder.position = Vector3(sign_x * 0.20, 0.39, 0.015)
	_torso.add_child(shoulder)
	_add_mesh(shoulder, meshes["upper_arm_coat"], Vector3.ZERO, _shared_coat_mat)
	var elbow := Node3D.new()
	elbow.position = Vector3(0.0, -0.25, 0.0)
	shoulder.add_child(elbow)
	_add_mesh(elbow, meshes["forearm_skin"], Vector3.ZERO, _shared_skin_mat)
	var hand_mi := _add_mesh(elbow, meshes["claw_hand"], Vector3(0.0, -0.24, 0.0), _shared_skin_mat)
	if not is_left:
		hand_mi.scale.x = -1.0
	return [shoulder, elbow]


func _build_sculpted_leg(is_left: bool, meshes: Dictionary) -> Array[Node3D]:
	var sign_x := -1.0 if is_left else 1.0
	var hip := Node3D.new()
	hip.position = Vector3(sign_x * 0.095, -0.03, 0.0)
	_pelvis.add_child(hip)
	_add_mesh(hip, meshes["thigh"], Vector3.ZERO, _shared_pants_mat)
	var knee := Node3D.new()
	knee.position = Vector3(0.0, -0.35, 0.0)
	hip.add_child(knee)
	_add_mesh(knee, meshes["shin"], Vector3.ZERO, _shared_pants_mat)
	_add_mesh(knee, meshes["boot"], Vector3(0.0, -0.35, 0.0), _shared_boot_mat)
	return [hip, knee]


func set_facing_dir_x(dir_x: float) -> void:
	if absf(dir_x) < 0.01:
		return
	facing_dir_x = 1.0 if dir_x >= 0.0 else -1.0
	if _root_yaw != null and state != State.DEAD:
		_root_yaw.rotation.y = PI * 0.5 if facing_dir_x >= 0.0 else -PI * 0.5


func set_alert_indicator(mode: String) -> void:
	ai_alert_mode = mode
	if _alert_lbl == null:
		return
	if state == State.DEAD:
		_alert_lbl.visible = false
	elif mode == "chase":
		_alert_lbl.text = "!"
		_alert_lbl.modulate = Color(0.98, 0.18, 0.14, 0.98)
		_alert_lbl.visible = true
	elif mode == "alert" or peek_lurker_active:
		_alert_lbl.text = "?"
		_alert_lbl.modulate = Color(0.98, 0.34, 0.24, 0.96) if peek_lurker_active else Color(0.95, 0.52, 0.24, 0.92)
		_alert_lbl.visible = true
	else:
		_alert_lbl.visible = false


func set_peek_lurker_reveal(active: bool) -> void:
	var want := active and (state != State.DEAD)
	if peek_lurker_active == want:
		return
	peek_lurker_active = want
	if peek_lurker_active:
		_set_hit_flash_uniform(0.52)
	elif _hit_flash_amount <= 0.0:
		_set_hit_flash_uniform(0.0)
	set_alert_indicator(ai_alert_mode)


func set_combat_target_highlight(active: bool, is_locked: bool = false) -> void:
	combat_highlight_active = active and (state != State.DEAD)
	combat_locked_target = is_locked and combat_highlight_active
	if _combat_ring != null:
		_combat_ring.visible = combat_highlight_active
	if _pick_shape != null:
		_pick_shape.size = Vector3(1.24, maxf(1.45, normalized_world_height_m + 0.22), 1.35) if combat_highlight_active else Vector3(0.88, maxf(1.30, normalized_world_height_m + 0.08), 0.95)


func enable_scavenge_hitbox() -> void:
	_pick_area = Area3D.new()
	_pick_area.name = "ZombiePickArea"
	_pick_area.collision_layer = 8
	_pick_area.collision_mask = 0
	_pick_area.position = Vector3(0.0, normalized_world_height_m * 0.52, 0.0)
	_pick_area.set_meta("scavenge_zombie_node", self)
	_pick_area.set_meta("scavenge_zombie_id", zombie_id)
	add_child(_pick_area)

	var cs := CollisionShape3D.new()
	_pick_shape = BoxShape3D.new()
	_pick_shape.size = Vector3(0.88, maxf(1.30, normalized_world_height_m + 0.08), 0.95)
	cs.shape = _pick_shape
	_pick_area.add_child(cs)


func trigger_attack_swing() -> bool:
	if state == State.DEAD or _attack_anim_active or _stagger_timer > 0.12:
		return false
	state = State.ATTACKING_SURVIVOR
	_attack_anim_active = true
	_attack_anim_elapsed = 0.0
	_attack_impact_fired = false
	_pending_impact_hit = false
	current_anim_name = "zombie_attack"
	return true


func is_attack_swing_in_progress() -> bool:
	return _attack_anim_active and state != State.DEAD


func consume_pending_attack_impact() -> bool:
	if _pending_impact_hit:
		_pending_impact_hit = false
		return true
	return false


func trigger_hit_stagger(knockback_dir_x: float = 0.0) -> void:
	if state == State.DEAD:
		return
	_stagger_timer = 0.30
	_stagger_dir_x = signf(knockback_dir_x) if absf(knockback_dir_x) > 0.01 else -facing_dir_x
	_hit_flash_amount = 1.0
	_set_hit_flash_uniform(1.0)
	# Interrupt early wind-up if struck before claw impact!
	if _attack_anim_active and not _attack_impact_fired and _attack_anim_elapsed < ATTACK_SWING_DURATION * 0.34:
		_attack_anim_active = false
		_attack_anim_elapsed = 0.0


func _set_hit_flash_uniform(val: float) -> void:
	for sm in _tripo_materials:
		if sm != null:
			sm.set_shader_parameter("hit_flash", clampf(val, 0.0, 1.0))


func _add_mesh(parent: Node3D, mesh_res: Mesh, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh_res
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _compute_own_mesh_triangles() -> int:
	return _count_tris_in(self)


func _count_tris_in(node: Node) -> int:
	var total := 0
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null and mi != _combat_ring and mi != _hp_bg and mi != _hp_fill:
			total += int(mi.mesh.get_faces().size() / 3)
	for c in node.get_children():
		total += _count_tris_in(c)
	return total


func get_estimated_triangle_count() -> int:
	if _cached_tri_count <= 0:
		_cached_tri_count = _compute_own_mesh_triangles()
	return _cached_tri_count


func apply_damage(dmg: float, knockback_dir_x: float = 0.0) -> bool:
	if state == State.DEAD:
		return true
	hp = maxf(0.0, hp - maxf(0.0, dmg))
	if _hp_fill != null:
		var pct := clampf(hp / maxf(1.0, max_hp), 0.0, 1.0)
		_hp_fill.scale.x = maxf(0.01, pct)
		_hp_fill.position.x = -0.21 * (1.0 - pct)
	if hp <= 0.0:
		state = State.DEAD
		current_anim_name = "zombie_death"
		_attack_anim_active = false
		_pending_impact_hit = false
		_stagger_timer = 0.0
		_death_collapse_t = 0.0
		_set_hit_flash_uniform(0.0)
		set_combat_target_highlight(false, false)
		if _pick_area != null:
			_pick_area.collision_layer = 0
		if _alert_lbl != null:
			_alert_lbl.visible = false
		if _hp_bg != null:
			_hp_bg.visible = false
		if _hp_fill != null:
			_hp_fill.visible = false
		_apply_death_collapse_pose(0.35)
		return true
	trigger_hit_stagger(knockback_dir_x)
	return false


func _apply_death_collapse_pose(t01: float) -> void:
	var e := 1.0 - pow(1.0 - clampf(t01, 0.0, 1.0), 2.2)
	if using_tripo_glb:
		# Dramatic forward/sideways floor death-topple into a grounded corpse pose (NEVER dies standing!)
		if _root_yaw != null:
			_root_yaw.rotation.x = lerpf(0.18, 1.48, e)
			_root_yaw.rotation.z = lerpf(0.0, 0.24, e)
			_root_yaw.position.y = lerpf(0.0, 0.11, e)
			_root_yaw.position.x = lerpf(0.0, facing_dir_x * 0.22, e)
		if has_embedded_skeleton and _skeleton != null:
			_set_bone_pos_offset("Hips", Vector3(0.0, lerpf(0.0, -0.04, e), 0.0))
			_set_bone_rot("Spine", Vector3(lerpf(0.18, 0.34, e), 0.06, lerpf(0.0, 0.18, e)))
			_set_bone_rot("Chest", Vector3(lerpf(0.14, 0.26, e), 0.0, 0.10))
			_set_bone_rot("Head", Vector3(lerpf(0.10, -0.32, e), lerpf(0.0, 0.35, e), 0.16))
			_set_bone_rot("UpperArmL", Vector3(lerpf(-0.4, -1.15, e), 0.0, 0.22))
			_set_bone_rot("LowerArmL", Vector3(lerpf(-0.2, -0.55, e), 0.0, 0.0))
			_set_bone_rot("UpperArmR", Vector3(lerpf(-0.4, -0.82, e), 0.0, -0.25))
			_set_bone_rot("LowerArmR", Vector3(lerpf(-0.2, -0.45, e), 0.0, 0.0))
			_set_bone_rot("ThighL", Vector3(lerpf(-0.1, -0.48, e), 0.0, 0.06))
			_set_bone_rot("ShinL", Vector3(lerpf(0.15, 0.78, e), 0.0, 0.0))
			_set_bone_rot("ThighR", Vector3(lerpf(0.05, -0.22, e), 0.0, -0.05))
			_set_bone_rot("ShinR", Vector3(lerpf(0.15, 0.48, e), 0.0, 0.0))
		return

	if _root_yaw != null:
		_root_yaw.rotation.x = lerpf(0.15, 1.50, e)
		_root_yaw.position.y = lerpf(0.55, 0.13, e)
	if _pelvis != null:
		_pelvis.position.y = lerpf(0.74, 0.05, e)


func step_visual_animation(delta: float, time_scale: float) -> void:
	if _root_yaw == null:
		return

	if _hit_flash_amount > 0.0:
		_hit_flash_amount = maxf(0.0, _hit_flash_amount - delta * 4.8)
		_set_hit_flash_uniform(_hit_flash_amount)
	elif peek_lurker_active and state != State.DEAD:
		_set_hit_flash_uniform(0.44 + 0.14 * sin(_anim_phase * 2.2))

	# 1. Death floor-topple progression
	if state == State.DEAD:
		current_anim_name = "zombie_death"
		if _death_collapse_t < 1.0:
			_death_collapse_t = minf(1.0, _death_collapse_t + delta * 2.3)
			_apply_death_collapse_pose(_death_collapse_t)
		return

	var dt := delta * clampf(maxf(0.5, time_scale), 0.5, 3.0)

	# 2. Synchronized Attack Wind-Up -> 42% Impact Frame -> Recovery
	if _attack_anim_active:
		_attack_anim_elapsed += dt
		var p := clampf(_attack_anim_elapsed / ATTACK_SWING_DURATION, 0.0, 1.0)
		if not _attack_impact_fired and p >= ATTACK_IMPACT_RATIO:
			_attack_impact_fired = true
			_pending_impact_hit = true
			attack_impact_frame.emit(self)
		if p >= 1.0:
			_attack_anim_active = false
			_attack_anim_elapsed = 0.0
			if state == State.ATTACKING_SURVIVOR:
				state = State.SHAMBLING

	# 3. Knockback Hit-Stagger Timer
	var stagger_w := 0.0
	if _stagger_timer > 0.0:
		_stagger_timer = maxf(0.0, _stagger_timer - dt)
		stagger_w = sin(clampf(_stagger_timer / 0.30, 0.0, 1.0) * PI)
		position.x += _stagger_dir_x * stagger_w * 0.42 * dt

	var rate := 4.2
	if state != State.SHAMBLING or _attack_anim_active:
		rate = 7.0
	elif ai_alert_mode == "chase":
		rate = 6.8
	elif ai_alert_mode == "alert":
		rate = 5.0
	elif not is_moving_horizontally:
		rate = 2.5
	_anim_phase += dt * rate

	if combat_highlight_active and _combat_ring != null:
		var pulse := 0.5 + 0.5 * sin(_anim_phase * 1.4)
		var r_scale := lerpf(0.92, 1.14, pulse) if combat_locked_target else lerpf(0.88, 1.04, pulse)
		_combat_ring.scale = Vector3(r_scale, 1.0, r_scale)
		if _combat_ring_mat != null:
			_combat_ring_mat.albedo_color = (
				Color(1.0, 0.20, 0.14, lerpf(0.72, 0.96, pulse))
				if combat_locked_target else
				Color(0.92, 0.36, 0.18, lerpf(0.38, 0.68, pulse))
			)

	if using_tripo_glb:
		_step_tripo_glb_animation(stagger_w)
	else:
		_step_fallback_sculpt_animation()


func _step_tripo_glb_animation(stagger_w: float) -> void:
	var limp := sin(_anim_phase)
	var drag := cos(_anim_phase)
	var spasm := pow(maxf(0.0, sin(_anim_phase * 2.7)), 6.0)

	# Determine active named state
	if _attack_anim_active or state == State.ATTACKING_SURVIVOR or state == State.BASHING_BARRICADE or state == State.BASHING_BULKHEAD:
		current_anim_name = "zombie_attack"
	elif ai_alert_mode == "chase":
		current_anim_name = "zombie_lunge_chase"
	elif ai_alert_mode == "alert":
		current_anim_name = "zombie_alert"
	elif not is_moving_horizontally:
		current_anim_name = "zombie_idle"
	else:
		current_anim_name = "zombie_shamble"

	# Compute target limb & spine angles (shared across Skeleton3D bones AND unrigged motion fallback!)
	var spine_pitch := 0.20
	var spine_yaw := 0.0
	var spine_roll := 0.05
	var head_pitch := 0.10
	var head_yaw := 0.0
	var head_roll := -0.08
	var arm_l_x := -0.25
	var arm_r_x := -0.28
	var fore_l_x := -0.22
	var fore_r_x := -0.18
	var thigh_l_x := 0.0
	var shin_l_x := 0.10
	var thigh_r_x := 0.0
	var shin_r_x := 0.14
	var hip_bob_y := 0.0
	var lunge_z := 0.0

	match current_anim_name:
		"zombie_idle":
			var breath := sin(_anim_phase * 0.9)
			hip_bob_y = breath * 0.006
			spine_pitch = 0.22 + breath * 0.03 + spasm * 0.05
			spine_roll = 0.07 + spasm * 0.06
			head_pitch = 0.18 - spasm * 0.16
			head_yaw = spasm * 0.22
			head_roll = -0.10 + spasm * 0.14
			arm_l_x = -0.18 + breath * 0.04
			arm_r_x = -0.22 - breath * 0.03
			fore_l_x = -0.18 - spasm * 0.14
			fore_r_x = -0.15 - spasm * 0.10
			thigh_l_x = -0.05; shin_l_x = 0.12
			thigh_r_x = 0.08; shin_r_x = 0.16

		"zombie_alert":
			var snap_yaw := clampf(sin(_anim_phase * 0.95) * 1.35, -0.48, 0.48)
			var step_amp := 0.30 if is_moving_horizontally else 0.04
			hip_bob_y = absf(limp) * 0.012 - 0.015
			spine_pitch = 0.16 + spasm * 0.06
			spine_yaw = snap_yaw * 0.25
			spine_roll = 0.06 + limp * 0.04
			head_pitch = -0.08 - spasm * 0.10
			head_yaw = snap_yaw * 0.65
			head_roll = -0.10 + drag * 0.08
			arm_l_x = -0.46 + limp * 0.12
			arm_r_x = -0.52 - limp * 0.12
			fore_l_x = -0.35 - spasm * 0.12
			fore_r_x = -0.32 - spasm * 0.10
			thigh_l_x = limp * step_amp
			shin_l_x = 0.14 + maxf(0.0, -limp) * (step_amp * 0.8)
			thigh_r_x = -limp * (step_amp * 0.82)
			shin_r_x = 0.16 + maxf(0.0, limp) * (step_amp * 0.7)

		"zombie_shamble":
			var surge := maxf(0.0, limp)
			hip_bob_y = -surge * 0.024
			spine_pitch = 0.24 + surge * 0.07
			spine_yaw = limp * 0.06
			spine_roll = 0.08 + limp * 0.09
			head_pitch = 0.12 - spasm * 0.12
			head_yaw = sin(_anim_phase * 0.5) * 0.10
			head_roll = drag * 0.12
			arm_l_x = -0.42 + limp * 0.20
			arm_r_x = -0.48 - limp * 0.15
			fore_l_x = -0.26 + drag * 0.10
			fore_r_x = -0.22 - drag * 0.08
			thigh_l_x = limp * 0.44
			shin_l_x = 0.12 + maxf(0.0, -limp) * 0.42
			# Dragging stiff right leg trailing in asymmetric limp
			thigh_r_x = -limp * 0.24 + 0.12
			shin_r_x = 0.22 + maxf(0.0, limp) * 0.14

		"zombie_lunge_chase":
			hip_bob_y = absf(limp) * 0.032 - 0.012
			spine_pitch = 0.34 + sin(_anim_phase * 2.0) * 0.07
			spine_yaw = limp * 0.08
			spine_roll = 0.06 + limp * 0.07
			head_pitch = -0.18 + sin(_anim_phase * 2.0) * 0.06
			head_roll = limp * 0.10
			# Outstretched reaching arms (kept moderate so jacket sleeves look crisp and organic)
			arm_l_x = -0.92 + limp * 0.22
			arm_r_x = -0.98 - limp * 0.22
			fore_l_x = -0.28 - absf(limp) * 0.14
			fore_r_x = -0.25 - absf(drag) * 0.14
			thigh_l_x = limp * 0.58
			shin_l_x = 0.16 + maxf(0.0, -limp) * 0.52
			thigh_r_x = -limp * 0.54
			shin_r_x = 0.16 + maxf(0.0, limp) * 0.48

		"zombie_attack":
			var p := clampf(_attack_anim_elapsed / ATTACK_SWING_DURATION, 0.0, 1.0) if _attack_anim_active else fposmod(_anim_phase * 0.22, 1.0)
			if p < 0.36:
				# Wind-up: rear back & raise claws high!
				var wu := p / 0.36
				spine_pitch = lerpf(0.24, -0.14, wu)
				head_pitch = lerpf(0.0, -0.22, wu)
				arm_l_x = lerpf(-0.65, -1.28, wu)
				arm_r_x = lerpf(-0.65, -1.36, wu)
				fore_l_x = -0.38; fore_r_x = -0.42
				lunge_z = lerpf(0.0, -0.06, wu)
				thigh_l_x = -0.18; thigh_r_x = 0.22
			elif p < 0.62:
				# Impact lunge (~42%): ferocious downward claw slash + jaw bite forward!
				var st := (p - 0.36) / 0.26
				spine_pitch = lerpf(-0.14, 0.46, st)
				head_pitch = lerpf(-0.22, 0.24, st)
				arm_l_x = lerpf(-1.28, -0.32, st)
				arm_r_x = lerpf(-1.36, -0.24, st)
				fore_l_x = lerpf(-0.38, -0.12, st)
				fore_r_x = lerpf(-0.42, -0.10, st)
				lunge_z = lerpf(-0.06, 0.18, sin(st * PI))
				thigh_l_x = -0.32; shin_l_x = 0.28
				thigh_r_x = 0.28; shin_r_x = 0.16
			else:
				# Recovery back to predatory guard
				var rc := (p - 0.62) / 0.38
				spine_pitch = lerpf(0.46, 0.24, rc)
				head_pitch = lerpf(0.24, 0.04, rc)
				arm_l_x = lerpf(-0.32, -0.72, rc)
				arm_r_x = lerpf(-0.24, -0.76, rc)
				lunge_z = lerpf(0.10, 0.0, rc)
				thigh_l_x = lerpf(-0.32, -0.08, rc)
				thigh_r_x = lerpf(0.28, 0.08, rc)

	# Overlay knockback hit-stagger recoil when struck by survivor!
	if stagger_w > 0.001:
		spine_pitch -= stagger_w * 0.44
		spine_roll += stagger_w * 0.18
		head_pitch -= stagger_w * 0.38
		arm_l_x -= stagger_w * 0.30
		arm_r_x -= stagger_w * 0.25
		lunge_z -= stagger_w * 0.12

	if has_embedded_skeleton and _skeleton != null:
		_model_motion_pivot.position = Vector3(0.0, 0.0, lunge_z)
		_model_motion_pivot.rotation = Vector3.ZERO
		_set_bone_pos_offset("Hips", Vector3(0.0, hip_bob_y, 0.0))
		_set_bone_rot("Spine", Vector3(spine_pitch * 0.55, spine_yaw * 0.5, spine_roll * 0.5))
		_set_bone_rot("Chest", Vector3(spine_pitch * 0.55, spine_yaw * 0.5, spine_roll * 0.5))
		_set_bone_rot("Head", Vector3(head_pitch, head_yaw, head_roll))
		_set_bone_rot("UpperArmL", Vector3(arm_l_x, 0.0, 0.14))
		_set_bone_rot("LowerArmL", Vector3(fore_l_x, 0.0, 0.0))
		_set_bone_rot("UpperArmR", Vector3(arm_r_x, 0.0, -0.14))
		_set_bone_rot("LowerArmR", Vector3(fore_r_x, 0.0, 0.0))
		_set_bone_rot("ThighL", Vector3(thigh_l_x, 0.0, 0.0))
		_set_bone_rot("ShinL", Vector3(shin_l_x, 0.0, 0.0))
		_set_bone_rot("FootL", Vector3(-thigh_l_x * 0.35, 0.0, 0.0))
		_set_bone_rot("ThighR", Vector3(thigh_r_x, 0.0, 0.0))
		_set_bone_rot("ShinR", Vector3(shin_r_x, 0.0, 0.0))
		_set_bone_rot("FootR", Vector3(-thigh_r_x * 0.35, 0.0, 0.0))
	else:
		# Unrigged static mesh fallback: expressive multi-axis procedural horror motion (NEVER slides stiffly!)
		_model_motion_pivot.position = Vector3(0.0, maxf(0.0, hip_bob_y + absf(limp) * 0.018), lunge_z)
		_model_motion_pivot.rotation = Vector3(spine_pitch * 0.55, spine_yaw + head_yaw * 0.35, spine_roll * 0.85)


func _step_fallback_sculpt_animation() -> void:
	if _pelvis == null or _torso == null:
		return
	var limp := sin(_anim_phase)
	if state != State.SHAMBLING or _attack_anim_active:
		current_anim_name = "zombie_attack"
		_torso.rotation = Vector3(0.45, limp * 0.1, 0.08)
	elif ai_alert_mode == "chase":
		current_anim_name = "zombie_lunge_chase"
		_torso.rotation = Vector3(0.48, limp * 0.08, 0.09)
	elif ai_alert_mode == "alert":
		current_anim_name = "zombie_alert"
		_torso.rotation = Vector3(0.24, limp * 0.2, 0.10)
	elif not is_moving_horizontally:
		current_anim_name = "zombie_idle"
		_torso.rotation = Vector3(0.38, 0.06, 0.13)
	else:
		current_anim_name = "zombie_shamble"
		_torso.rotation = Vector3(0.34, limp * 0.06, 0.11)
