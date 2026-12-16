extends Node3D

# Lightweight Mobile-Optimized 3D Infected Unit for Tactical Train Breach Defense (DEAD EXPRESS V0.6.0).
# < 200 triangles total (well under 3,000-tri budget), shared static materials, cast_shadow = OFF,
# procedural shambling gait & clawing attack motion for locked 60 FPS on Galaxy Z Fold 6 (GL Compatibility).

enum State {
	SHAMBLING = 0,
	BASHING_BARRICADE = 1,
	BASHING_BULKHEAD = 2,
	ATTACKING_SURVIVOR = 3,
	DEAD = 4,
}

static var _shared_skin_mat: StandardMaterial3D
static var _shared_coat_mat: StandardMaterial3D
static var _shared_pants_mat: StandardMaterial3D
static var _shared_eye_mat: StandardMaterial3D
static var _shared_hp_bg_mat: StandardMaterial3D
static var _shared_hp_fg_mat: StandardMaterial3D

var zombie_id: String = ""
var current_car_id: String = "carriage_7"
var current_car_idx: int = 0
var floor_y: float = 1.24
var walk_z: float = 1.12

var max_hp: float = 78.0
var hp: float = 78.0
var move_speed_mps: float = 1.12
var attack_cooldown: float = 0.0
var state: int = State.SHAMBLING

var _anim_phase: float = 0.0
var _torso: Node3D
var _head: Node3D
var _arm_l: Node3D
var _arm_r: Node3D
var _leg_l: Node3D
var _leg_r: Node3D
var _hp_fill: MeshInstance3D


static func _ensure_shared_materials() -> void:
	if _shared_skin_mat != null:
		return
	_shared_skin_mat = StandardMaterial3D.new()
	_shared_skin_mat.albedo_color = Color(0.42, 0.45, 0.39)
	_shared_skin_mat.roughness = 0.92
	_shared_skin_mat.metallic = 0.02

	_shared_coat_mat = StandardMaterial3D.new()
	_shared_coat_mat.albedo_color = Color(0.20, 0.21, 0.19)
	_shared_coat_mat.roughness = 0.95
	_shared_coat_mat.metallic = 0.04

	_shared_pants_mat = StandardMaterial3D.new()
	_shared_pants_mat.albedo_color = Color(0.14, 0.15, 0.16)
	_shared_pants_mat.roughness = 0.95

	_shared_eye_mat = StandardMaterial3D.new()
	_shared_eye_mat.albedo_color = Color(0.86, 0.36, 0.24)
	_shared_eye_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	_shared_hp_bg_mat = StandardMaterial3D.new()
	_shared_hp_bg_mat.albedo_color = Color(0.10, 0.10, 0.11, 0.88)
	_shared_hp_bg_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shared_hp_bg_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	_shared_hp_fg_mat = StandardMaterial3D.new()
	_shared_hp_fg_mat.albedo_color = Color(0.84, 0.22, 0.18, 0.95)
	_shared_hp_fg_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shared_hp_fg_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED


func setup_zombie(zid: String, car_id: String, car_idx: int, spawn_pos: Vector3, phase_offset: float = 0.0, hp_val: float = 78.0) -> void:
	_ensure_shared_materials()
	zombie_id = zid
	name = "Zombie_%s" % zid
	current_car_id = car_id
	current_car_idx = car_idx
	floor_y = spawn_pos.y
	walk_z = spawn_pos.z
	position = spawn_pos
	max_hp = hp_val
	hp = hp_val
	_anim_phase = phase_offset
	_build_low_poly_rig()


func _build_low_poly_rig() -> void:
	for c in get_children():
		c.queue_free()

	var root_yaw := Node3D.new()
	root_yaw.rotation.y = PI * 0.5  # Facing +X toward Carriage 1 / Locomotive
	add_child(root_yaw)

	_torso = Node3D.new()
	_torso.position = Vector3(0.0, 0.76, 0.0)
	_torso.rotation.x = 0.24  # Hunched shambling lean
	root_yaw.add_child(_torso)
	_add_box(_torso, Vector3(0.36, 0.48, 0.22), Vector3(0.0, 0.16, 0.0), _shared_coat_mat)

	_head = Node3D.new()
	_head.position = Vector3(0.0, 0.46, 0.04)
	_torso.add_child(_head)
	_add_box(_head, Vector3(0.21, 0.23, 0.21), Vector3(0.0, 0.10, 0.0), _shared_skin_mat)
	_add_box(_head, Vector3(0.04, 0.03, 0.02), Vector3(-0.05, 0.12, 0.11), _shared_eye_mat)
	_add_box(_head, Vector3(0.04, 0.03, 0.02), Vector3(0.05, 0.12, 0.11), _shared_eye_mat)

	_arm_l = Node3D.new()
	_arm_l.position = Vector3(-0.23, 0.36, 0.02)
	_torso.add_child(_arm_l)
	_add_box(_arm_l, Vector3(0.10, 0.48, 0.10), Vector3(0.0, -0.20, 0.0), _shared_coat_mat)

	_arm_r = Node3D.new()
	_arm_r.position = Vector3(0.23, 0.36, 0.02)
	_torso.add_child(_arm_r)
	_add_box(_arm_r, Vector3(0.10, 0.48, 0.10), Vector3(0.0, -0.20, 0.0), _shared_skin_mat)

	_leg_l = Node3D.new()
	_leg_l.position = Vector3(-0.10, 0.72, 0.0)
	root_yaw.add_child(_leg_l)
	_add_box(_leg_l, Vector3(0.12, 0.68, 0.13), Vector3(0.0, -0.34, 0.0), _shared_pants_mat)

	_leg_r = Node3D.new()
	_leg_r.position = Vector3(0.10, 0.72, 0.0)
	root_yaw.add_child(_leg_r)
	_add_box(_leg_r, Vector3(0.12, 0.68, 0.13), Vector3(0.0, -0.34, 0.0), _shared_pants_mat)

	# Compact camera-facing overhead HP bar (2 quads = 4 triangles)
	var hp_bg := MeshInstance3D.new()
	var q_bg := QuadMesh.new()
	q_bg.size = Vector2(0.56, 0.07)
	hp_bg.mesh = q_bg
	hp_bg.material_override = _shared_hp_bg_mat
	hp_bg.position = Vector3(0.0, 1.56, 0.08)
	hp_bg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(hp_bg)

	_hp_fill = MeshInstance3D.new()
	var q_fg := QuadMesh.new()
	q_fg.size = Vector2(0.52, 0.045)
	_hp_fill.mesh = q_fg
	_hp_fill.material_override = _shared_hp_fg_mat
	_hp_fill.position = Vector3(0.0, 1.56, 0.09)
	_hp_fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_hp_fill)


func _add_box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


func get_estimated_triangle_count() -> int:
	# 8 boxes * 12 tris + 2 quads * 2 tris = 100 triangles (strictly <= 3,000 tris)
	return 100


func apply_damage(dmg: float) -> bool:
	if state == State.DEAD:
		return true
	hp = maxf(0.0, hp - maxf(0.0, dmg))
	if _hp_fill != null:
		var pct := clampf(hp / maxf(1.0, max_hp), 0.0, 1.0)
		_hp_fill.scale.x = maxf(0.01, pct)
		_hp_fill.position.x = -0.26 * (1.0 - pct)
	if hp <= 0.0:
		state = State.DEAD
		return true
	return false


func step_visual_animation(delta: float, time_scale: float) -> void:
	if state == State.DEAD or _torso == null:
		return
	var dt := delta * clampf(maxf(0.5, time_scale), 0.5, 3.0)
	_anim_phase += dt * (6.2 if state != State.SHAMBLING else 4.2)

	if state == State.SHAMBLING:
		var limp := sin(_anim_phase)
		_torso.rotation.x = 0.26 + sin(_anim_phase * 2.0) * 0.06
		_torso.rotation.z = limp * 0.09
		_arm_l.rotation.x = -1.05 + limp * 0.24
		_arm_r.rotation.x = -1.18 - limp * 0.20
		_leg_l.rotation.x = limp * 0.48
		_leg_r.rotation.x = -limp * 0.32
		_head.rotation.z = cos(_anim_phase) * 0.14
	else:
		# Aggressive clawing / bashing motion
		var slash := sin(_anim_phase * 1.45)
		_torso.rotation.x = 0.34 + absf(slash) * 0.14
		_arm_l.rotation.x = -1.55 + slash * 0.65
		_arm_r.rotation.x = -1.55 - slash * 0.65
		_leg_l.rotation.x = 0.12
		_leg_r.rotation.x = -0.14
		_head.rotation.x = 0.12 + slash * 0.10
