extends Node3D

# Permanent 8-Unit Mobile Survival Base Train Assembler (DEAD EXPRESS V0.5.3.1).
# Permanent Left-to-Right Order (Locomotive facing RIGHT / +X):
#   [Carriage 7] — [Carriage 6] — [Carriage 5] — [Carriage 4] — [Carriage 3] — [Carriage 2] — [Carriage 1 (Living)] — [Locomotive] ->
#
# V0.5.3.1 Structural Alignment, Material & Performance Upgrades:
# - Uniform measured normalization across all 8 units so wheel bottoms rest flush on RAIL_TOP_Y (0.24m),
#   lower-floor elevations align seamlessly (~1.24m..1.30m) across neighboring carriages, and architectural
#   differences between models are preserved without unnatural stretching or towering roofs.
# - Per-carriage measured structural anchors (lower/upper floor Y, staircase bottom/top X, interior margins,
#   and safe cutaway walk_z) shared directly with TrainNavigation for geometry-accurate pathing.
# - Improved gangways with sloped steel transition ramps, doorway jambs, handrails, ribbed bellows,
#   coupling hoses, and restrained warm emissive vestibule fixtures for clear visual connections.
# - Individual material inspection reducing overly reflective metal glare while keeping weathered PBR realism.
# - Tight per-carriage & coupler frustum culling + configurable mesh LOD bias for mobile GPU efficiency.

const CARRIAGE_DEFS: Array[Dictionary] = [
	{
		"id": "carriage_7", "slot": 0, "default_vi": "Toa 7", "default_en": "Carriage 7",
		"short_vi": "T7", "short_en": "C7", "model": "res://assets/models/carriage_7.glb",
		"is_placeholder": true, "is_double_deck": true, "customizable": true,
		"target_len": 13.60, "max_h": 4.82,
		"lower_y_frac": 0.212, "upper_y_frac": 0.548, "roof_y_frac": 0.875,
		"stair_bot_x_frac": 0.34, "stair_top_x_frac": 0.22,
		"min_x_frac": 0.06, "max_x_frac": 0.94, "walk_z_frac": 0.31,
	},
	{
		"id": "carriage_6", "slot": 1, "default_vi": "Toa 6", "default_en": "Carriage 6",
		"short_vi": "T6", "short_en": "C6", "model": "res://assets/models/carriage_6.glb",
		"is_placeholder": false, "is_double_deck": true, "customizable": true,
		"target_len": 14.60, "max_h": 4.86,
		# Measured from carriage_6.glb: lower=22%, upper=54%, staircase on LEFT ascending R->L (31%->19%), deep shell -> clamp walk_z
		"lower_y_frac": 0.220, "upper_y_frac": 0.542, "roof_y_frac": 0.860,
		"stair_bot_x_frac": 0.31, "stair_top_x_frac": 0.19,
		"min_x_frac": 0.08, "max_x_frac": 0.91, "walk_z_frac": 0.21,
	},
	{
		"id": "carriage_5", "slot": 2, "default_vi": "Toa 5", "default_en": "Carriage 5",
		"short_vi": "T5", "short_en": "C5", "model": "res://assets/models/carriage_5.glb",
		"is_placeholder": false, "is_double_deck": true, "customizable": true,
		"target_len": 14.60, "max_h": 4.86,
		# Measured from carriage_5.glb: lower=21.5%, upper=53.5%, staircase on LEFT ascending R->L (33%->21%)
		"lower_y_frac": 0.215, "upper_y_frac": 0.538, "roof_y_frac": 0.865,
		"stair_bot_x_frac": 0.33, "stair_top_x_frac": 0.21,
		"min_x_frac": 0.08, "max_x_frac": 0.90, "walk_z_frac": 0.31,
	},
	{
		"id": "carriage_4", "slot": 3, "default_vi": "Toa 4", "default_en": "Carriage 4",
		"short_vi": "T4", "short_en": "C4", "model": "res://assets/models/carriage_4.glb",
		"is_placeholder": false, "is_double_deck": true, "customizable": true,
		"target_len": 14.60, "max_h": 4.84,
		# Measured from carriage_4.glb: lower=19.8%, upper=54.5%, staircase on RIGHT ascending L->R (73%->85%)
		"lower_y_frac": 0.198, "upper_y_frac": 0.545, "roof_y_frac": 0.860,
		"stair_bot_x_frac": 0.73, "stair_top_x_frac": 0.85,
		"min_x_frac": 0.08, "max_x_frac": 0.91, "walk_z_frac": 0.31,
	},
	{
		"id": "carriage_3", "slot": 4, "default_vi": "Toa 3", "default_en": "Carriage 3",
		"short_vi": "T3", "short_en": "C3", "model": "res://assets/models/carriage_3.glb",
		"is_placeholder": false, "is_double_deck": true, "customizable": true,
		"target_len": 14.60, "max_h": 4.86,
		# Measured from carriage_3.glb: lower=21.5%, upper=53.5%, staircase on LEFT ascending R->L (29%->17%)
		"lower_y_frac": 0.215, "upper_y_frac": 0.538, "roof_y_frac": 0.855,
		"stair_bot_x_frac": 0.29, "stair_top_x_frac": 0.17,
		"min_x_frac": 0.08, "max_x_frac": 0.89, "walk_z_frac": 0.31,
	},
	{
		"id": "carriage_2", "slot": 5, "default_vi": "Toa 2", "default_en": "Carriage 2",
		"short_vi": "T2", "short_en": "C2", "model": "res://assets/models/carriage_2.glb",
		"is_placeholder": false, "is_double_deck": true, "customizable": true,
		"target_len": 14.60, "max_h": 4.86,
		# Measured from carriage_2.glb: lower=21.5%, upper=53.5%, staircase on LEFT ascending R->L (33%->20%)
		"lower_y_frac": 0.215, "upper_y_frac": 0.538, "roof_y_frac": 0.865,
		"stair_bot_x_frac": 0.33, "stair_top_x_frac": 0.20,
		"min_x_frac": 0.08, "max_x_frac": 0.90, "walk_z_frac": 0.31,
	},
	{
		"id": "living_double_decker", "slot": 6, "default_vi": "Toa 1 (Sinh hoạt)", "default_en": "Carriage 1 (Living)",
		"short_vi": "T1", "short_en": "C1", "model": "res://assets/models/double_decker_living_car.glb",
		"is_placeholder": false, "is_double_deck": true, "customizable": true,
		"target_len": 15.40, "max_h": 5.10,
		# Measured from double_decker_living_car.glb: lower=21%, upper=56.5%, staircase CENTER-RIGHT L->R (48%->60%)
		"lower_y_frac": 0.210, "upper_y_frac": 0.565, "roof_y_frac": 0.895,
		"stair_bot_x_frac": 0.49, "stair_top_x_frac": 0.60,
		"min_x_frac": 0.05, "max_x_frac": 0.955, "walk_z_frac": 0.325,
	},
	{
		"id": "locomotive", "slot": 7, "default_vi": "Đầu máy Diesel", "default_en": "Diesel Locomotive",
		"short_vi": "ĐM", "short_en": "LOCO", "model": "res://assets/models/locomotive.glb",
		"is_placeholder": false, "is_double_deck": false, "customizable": false,
		"target_len": 13.80, "max_h": 4.60,
		# Measured from locomotive.glb: main deck floor at 31.8%, cab on RIGHT
		"lower_y_frac": 0.318, "upper_y_frac": 0.318, "roof_y_frac": 0.875,
		"stair_bot_x_frac": 0.50, "stair_top_x_frac": 0.50,
		"min_x_frac": 0.06, "max_x_frac": 0.945, "walk_z_frac": 0.355,
	},
]

const COUPLER_GAP := 0.26
const RAIL_TOP_Y := 0.24

var cars: Dictionary = {}              # car_id -> Dictionary{id, slot_index, root, model, bounds, anchors, ...}
var car_order: Array[String] = []      # Ordered left -> right: carriage_7 .. living_double_decker, locomotive
var custom_names: Dictionary = {}      # car_id -> user-defined custom String
var combined_bounds: AABB = AABB()
var coupler_roots: Array[Node3D] = []
var gangway_specs: Array[Dictionary] = []
var _coupler_x_centers: Array[float] = []
var locomotive_headlight_pos: Vector3 = Vector3(14.95, 3.85, 0.0)
var _mesh_lod_bias: float = 0.55       # Mobile-friendly default LOD bias (Balanced)
var _last_cull_cam_x: float = 1e9
var _last_cull_half_w: float = -1.0
var _last_cull_overview: bool = false
var _last_visible_count: int = 8

# Shared lightweight materials for gangways & placeholder structure
var _mat_iron: StandardMaterial3D
var _mat_rust: StandardMaterial3D
var _mat_rubber: StandardMaterial3D
var _mat_walkplate: StandardMaterial3D
var _mat_vestibule_lamp: StandardMaterial3D
var _mat_wall_placeholder: StandardMaterial3D
var _mat_floor_placeholder: StandardMaterial3D


func assemble_default_train() -> bool:
	for child in get_children():
		child.queue_free()
	cars.clear()
	car_order.clear()
	coupler_roots.clear()
	gangway_specs.clear()
	_coupler_x_centers.clear()
	_last_cull_cam_x = 1e9
	_init_shared_materials()

	var mounted_nodes: Array[Dictionary] = []
	for cfg in CARRIAGE_DEFS:
		var mounted := _prepare_car_node(cfg)
		if mounted.is_empty():
			return false
		mounted_nodes.append(mounted)

	# Anchor Living Car (slot 6) & Locomotive (slot 7) around X = 0 for full save/test compatibility
	var c1_len: float = float(mounted_nodes[6]["length"])
	var loco_len: float = float(mounted_nodes[7]["length"])
	var pair_total := c1_len + COUPLER_GAP + loco_len
	var c1_cx := -(pair_total * 0.5) + (c1_len * 0.5)
	var loco_cx := (pair_total * 0.5) - (loco_len * 0.5)

	var centers_x: Array[float] = []
	centers_x.resize(CARRIAGE_DEFS.size())
	centers_x[6] = c1_cx
	centers_x[7] = loco_cx

	# Lay Carriages 2..7 sequentially to the left of Carriage 1 with consistent inter-carriage spacing
	var right_edge_x := c1_cx - (c1_len * 0.5)
	for slot in range(5, -1, -1):
		var ulen: float = float(mounted_nodes[slot]["length"])
		var cx := right_edge_x - COUPLER_GAP - (ulen * 0.5)
		centers_x[slot] = cx
		right_edge_x = cx - (ulen * 0.5)

	var first_bounds := true
	for i in range(mounted_nodes.size()):
		var cfg: Dictionary = CARRIAGE_DEFS[i]
		var cid := str(cfg["id"])
		var m: Dictionary = mounted_nodes[i]
		var car_root: Node3D = m["root"]
		var model_node: Node3D = m["model"]
		var raw_aligned: AABB = m["aligned_aabb"]
		var center := raw_aligned.get_center()
		# Place wheel bottoms flush on RAIL_TOP_Y = 0.24m
		model_node.position = Vector3(
			centers_x[i] - center.x,
			RAIL_TOP_Y - raw_aligned.position.y,
			-center.z
		)
		var final_bounds := _compute_mesh_aabb(model_node)
		var lower_y := final_bounds.position.y + final_bounds.size.y * float(cfg["lower_y_frac"])
		var upper_y := final_bounds.position.y + final_bounds.size.y * float(cfg["upper_y_frac"])
		var roof_y := final_bounds.position.y + final_bounds.size.y * float(cfg["roof_y_frac"])
		var walk_z := clampf(final_bounds.get_center().z + final_bounds.size.z * float(cfg["walk_z_frac"]), 0.72, 1.26)

		var rear_connector := Marker3D.new()
		rear_connector.name = "RearConnector"
		rear_connector.position = Vector3(final_bounds.position.x, lower_y, 0.0)
		car_root.add_child(rear_connector)

		var front_connector := Marker3D.new()
		front_connector.name = "FrontConnector"
		front_connector.position = Vector3(final_bounds.end.x, lower_y, 0.0)
		car_root.add_child(front_connector)

		cars[cid] = {
			"id": cid,
			"slot_index": i,
			"default_vi": str(cfg["default_vi"]),
			"default_en": str(cfg["default_en"]),
			"short_vi": str(cfg["short_vi"]),
			"short_en": str(cfg["short_en"]),
			"model_path": "" if bool(m["is_placeholder"]) else str(cfg["model"]),
			"is_placeholder": bool(m["is_placeholder"]),
			"is_double_deck": bool(cfg["is_double_deck"]),
			"customizable": bool(cfg["customizable"]),
			"root": car_root,
			"model": model_node,
			"bounds": final_bounds,
			"rear_connector": rear_connector,
			"front_connector": front_connector,
			"scale": float(m["scale"]),
			"anchors": {
				"lower_y": lower_y,
				"upper_y": upper_y,
				"roof_y": roof_y,
				"walk_z": walk_z,
				"stair_bot_x": final_bounds.position.x + final_bounds.size.x * float(cfg["stair_bot_x_frac"]),
				"stair_top_x": final_bounds.position.x + final_bounds.size.x * float(cfg["stair_top_x_frac"]),
				"min_x": final_bounds.position.x + final_bounds.size.x * float(cfg["min_x_frac"]),
				"max_x": final_bounds.position.x + final_bounds.size.x * float(cfg["max_x_frac"]),
			},
		}
		car_order.append(cid)
		if first_bounds:
			combined_bounds = final_bounds
			first_bounds = false
		else:
			combined_bounds = combined_bounds.merge(final_bounds)

	# Build 7 physical, floor-aligned, collider-backed gangways with handrails, stanchions & vestibule lamps
	for i in range(car_order.size() - 1):
		var left_cid := str(car_order[i])
		var right_cid := str(car_order[i + 1])
		var left_info: Dictionary = cars[left_cid]
		var right_info: Dictionary = cars[right_cid]
		var lf: Marker3D = left_info["front_connector"]
		var rr: Marker3D = right_info["rear_connector"]
		var ly: float = float(left_info["anchors"]["lower_y"])
		var ry: float = float(right_info["anchors"]["lower_y"])
		_build_mechanical_coupler_and_gangway(i, left_cid, right_cid, lf.position, rr.position, ly, ry)

	var loco_bounds: AABB = cars["locomotive"]["bounds"]
	locomotive_headlight_pos = Vector3(loco_bounds.end.x + 0.05, loco_bounds.position.y + loco_bounds.size.y * 0.84, 0.0)
	set_mesh_lod_bias(_mesh_lod_bias)
	return true


func _init_shared_materials() -> void:
	_mat_iron = StandardMaterial3D.new()
	_mat_iron.albedo_color = Color(0.24, 0.24, 0.235)
	_mat_iron.metallic = 0.24
	_mat_iron.roughness = 0.86
	_mat_iron.metallic_specular = 0.20

	_mat_rust = StandardMaterial3D.new()
	_mat_rust.albedo_color = Color(0.30, 0.23, 0.19)
	_mat_rust.metallic = 0.18
	_mat_rust.roughness = 0.89
	_mat_rust.metallic_specular = 0.18

	_mat_walkplate = StandardMaterial3D.new()
	_mat_walkplate.albedo_color = Color(0.34, 0.31, 0.27)
	_mat_walkplate.metallic = 0.22
	_mat_walkplate.roughness = 0.84
	_mat_walkplate.metallic_specular = 0.20

	_mat_rubber = StandardMaterial3D.new()
	_mat_rubber.albedo_color = Color(0.15, 0.155, 0.165)
	_mat_rubber.metallic = 0.02
	_mat_rubber.roughness = 0.95
	_mat_rubber.metallic_specular = 0.12

	# Restrained warm amber vestibule bulkhead fixture (unlit emissive strip — zero extra GPU light cost!)
	_mat_vestibule_lamp = StandardMaterial3D.new()
	_mat_vestibule_lamp.albedo_color = Color(0.95, 0.82, 0.56)
	_mat_vestibule_lamp.emission_enabled = true
	_mat_vestibule_lamp.emission = Color(0.96, 0.78, 0.48)
	_mat_vestibule_lamp.emission_energy_multiplier = 0.95
	_mat_vestibule_lamp.roughness = 0.65

	_mat_wall_placeholder = StandardMaterial3D.new()
	_mat_wall_placeholder.albedo_color = Color(0.26, 0.28, 0.27)
	_mat_wall_placeholder.metallic = 0.22
	_mat_wall_placeholder.roughness = 0.88

	_mat_floor_placeholder = StandardMaterial3D.new()
	_mat_floor_placeholder.albedo_color = Color(0.25, 0.22, 0.18)
	_mat_floor_placeholder.metallic = 0.10
	_mat_floor_placeholder.roughness = 0.92


func _prepare_car_node(cfg: Dictionary) -> Dictionary:
	var cid := str(cfg["id"])
	var model_path := str(cfg["model"])
	var target_len := float(cfg["target_len"])
	var max_h := float(cfg["max_h"])

	var car_root := Node3D.new()
	car_root.name = "Car_%s" % cid
	add_child(car_root)

	var model_node: Node3D = null
	var used_placeholder := false

	# Automatically load carriage_7.glb if provided; otherwise fall back to functional structural placeholder
	if model_path != "" and ResourceLoader.exists(model_path):
		var packed: PackedScene = load(model_path) as PackedScene
		if packed != null:
			var inst := packed.instantiate()
			if inst is Node3D:
				model_node = inst as Node3D
	if model_node == null:
		used_placeholder = true
		model_node = _build_empty_double_deck_placeholder(cid, target_len, max_h, 3.35, cfg)

	model_node.name = "MeshModel"
	car_root.add_child(model_node)

	var uniform_scale := 1.0
	if not used_placeholder:
		_enhance_carriage_materials(model_node, cid)
		var raw_aabb := _compute_mesh_aabb(model_node)
		if raw_aabb.size.length() < 0.001:
			push_error("TrainAssembly: Empty mesh AABB for %s" % model_path)
			return {}
		var longest := maxf(raw_aabb.size.x, maxf(raw_aabb.size.y, raw_aabb.size.z))
		# Strictly UNIFORM scale preserving authentic model proportions while normalizing height & rail contact
		var scale_by_len := target_len / longest
		var scale_by_h := max_h / maxf(0.01, raw_aabb.size.y)
		uniform_scale = minf(scale_by_len, scale_by_h)
		model_node.scale = Vector3.ONE * uniform_scale
		model_node.rotation_degrees = Vector3(0.0, -90.0, 0.0)

	var aligned_aabb := _compute_mesh_aabb(model_node)
	return {
		"root": car_root,
		"model": model_node,
		"aligned_aabb": aligned_aabb,
		"length": aligned_aabb.size.x,
		"scale": uniform_scale,
		"is_placeholder": used_placeholder,
	}


func _build_empty_double_deck_placeholder(cid: String, length_m: float, height_m: float, depth_m: float, cfg: Dictionary) -> Node3D:
	# Clearly identified development structural placeholder for Carriage 7 (while MODELS/toa_7.glb is absent).
	# Geometry matches measured structural anchors (staircase on left ascending R->L matching sister carriages).
	var root := Node3D.new()
	root.name = "PlaceholderDoubleDeck_%s" % cid
	root.set_meta("is_development_placeholder", true)

	var lower_y := height_m * float(cfg.get("lower_y_frac", 0.212))
	var upper_y := height_m * float(cfg.get("upper_y_frac", 0.548))

	# Undercarriage chassis & bogies resting flush at y = 0.0
	_add_box(root, "ChassisBeam", Vector3(length_m, 0.34, depth_m * 0.88), Vector3(0.0, lower_y - 0.22, 0.0), _mat_iron)
	for bx in [-length_m * 0.33, length_m * 0.33]:
		_add_box(root, "BogieFrame", Vector3(2.2, 0.40, 1.92), Vector3(bx, 0.38, 0.0), _mat_rust)
		for wx in [-0.70, 0.70]:
			for wz in [-0.78, 0.78]:
				var w := MeshInstance3D.new()
				var cm := CylinderMesh.new()
				cm.top_radius = 0.34
				cm.bottom_radius = 0.34
				cm.height = 0.14
				cm.radial_segments = 10
				w.mesh = cm
				w.material_override = _mat_iron
				w.rotation_degrees = Vector3(90.0, 0.0, 0.0)
				w.position = Vector3(bx + wx, 0.34, wz)
				w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				root.add_child(w)

	# Lower floor, upper floor & roof slabs (cutaway open on +Z side)
	_add_box(root, "LowerFloor", Vector3(length_m - 0.1, 0.14, depth_m), Vector3(0.0, lower_y - 0.07, 0.0), _mat_floor_placeholder)
	_add_box(root, "UpperFloor", Vector3(length_m - 0.4, 0.14, depth_m * 0.94), Vector3(0.0, upper_y - 0.07, -0.06), _mat_floor_placeholder)
	_add_box(root, "RoofShell", Vector3(length_m, 0.22, depth_m), Vector3(0.0, height_m - 0.11, 0.0), _mat_rust)

	# Rear wall (-Z) & end bulkheads with doorway openings
	_add_box(root, "RearWall", Vector3(length_m, height_m - lower_y, 0.18), Vector3(0.0, (height_m + lower_y) * 0.5, -depth_m * 0.5 + 0.09), _mat_wall_placeholder)
	for ex in [-length_m * 0.5 + 0.12, length_m * 0.5 - 0.12]:
		_add_box(root, "EndWall", Vector3(0.24, height_m - lower_y, depth_m * 0.52), Vector3(ex, (height_m + lower_y) * 0.5, -depth_m * 0.24), _mat_wall_placeholder)
		_add_box(root, "DoorHeader", Vector3(0.24, 0.88, depth_m * 0.48), Vector3(ex, upper_y + 0.65, depth_m * 0.24), _mat_iron)

	# Structural support ribs & upper deck safety railing
	for rx in [-length_m * 0.35, -length_m * 0.10, length_m * 0.16, length_m * 0.36]:
		_add_box(root, "SupportPillar", Vector3(0.16, height_m - lower_y, 0.16), Vector3(rx, (height_m + lower_y) * 0.5, -depth_m * 0.42), _mat_iron)
	_add_box(root, "UpperRailing", Vector3(length_m * 0.78, 0.07, 0.07), Vector3(0.0, upper_y + 0.72, depth_m * 0.44), _mat_iron)

	# Diagonal structural steel staircase aligned EXACTLY with cfg stair_bot_x_frac -> stair_top_x_frac
	var st_bot_x := -length_m * 0.5 + length_m * float(cfg.get("stair_bot_x_frac", 0.34))
	var st_top_x := -length_m * 0.5 + length_m * float(cfg.get("stair_top_x_frac", 0.22))
	var stair_dx := st_top_x - st_bot_x
	var stair_dy := upper_y - lower_y
	var stair_len := sqrt(stair_dx * stair_dx + stair_dy * stair_dy)
	var stair_ang := rad_to_deg(atan2(stair_dy, stair_dx))
	var ramp := _add_box(root, "StairStringer", Vector3(stair_len, 0.12, 0.78), Vector3((st_bot_x + st_top_x) * 0.5, (lower_y + upper_y) * 0.5, 0.45), _mat_rust)
	ramp.rotation_degrees = Vector3(0.0, 0.0, stair_ang)

	return root


func _add_box(parent: Node3D, bname: String, sz: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = bname
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _build_mechanical_coupler_and_gangway(idx: int, left_cid: String, right_cid: String, left_pt: Vector3, right_pt: Vector3, left_floor_y: float, right_floor_y: float) -> void:
	var croot := Node3D.new()
	croot.name = "MechanicalCouplerGangway_%d" % idx
	add_child(croot)
	coupler_roots.append(croot)

	var mid_x := (left_pt.x + right_pt.x) * 0.5
	_coupler_x_centers.append(mid_x)
	var gap := maxf(0.24, right_pt.x - left_pt.x)

	# 1. Central heavy knuckle coupler drawbar & buffers
	_add_box(croot, "CouplerDrawbar", Vector3(gap + 0.34, 0.18, 0.28), Vector3(mid_x, RAIL_TOP_Y + 0.68, 0.0), _mat_iron)
	_add_box(croot, "CouplerKnuckle", Vector3(0.32, 0.26, 0.36), Vector3(mid_x, RAIL_TOP_Y + 0.70, 0.0), _mat_rust)

	# 2. Continuous floor-aligned weathered steel gangway walkway bridging flush between neighboring doorway thresholds
	var plate_thick := 0.12
	var walkway_z := 0.36
	var walkway_depth := 1.48  # spans z in [-0.38 .. +1.10]; safe navigable centerline at z = 0.68 (0.40m behind front rail)
	var rail_z := 1.08
	var walk_nav_z := 0.68
	var left_thresh_x := left_pt.x - 0.52
	var right_thresh_x := right_pt.x + 0.52
	var bridge_span := right_thresh_x - left_thresh_x
	var mid_top_y := (left_floor_y + right_floor_y) * 0.5
	var bridge_center_y := mid_top_y - (plate_thick * 0.5)
	var dy := right_floor_y - left_floor_y
	var ramp_deg := rad_to_deg(atan2(dy, bridge_span))
	var bridge := _add_box(croot, "GangwayWalkwayPlate", Vector3(bridge_span, plate_thick, walkway_depth), Vector3(mid_x, bridge_center_y, walkway_z), _mat_walkplate)
	bridge.rotation_degrees = Vector3(0.0, 0.0, ramp_deg)

	# Threshold entry lips flush with both adjacent carriage lower floors
	_add_box(croot, "GangwayThreshold_L", Vector3(0.20, 0.06, walkway_depth * 0.96), Vector3(left_thresh_x + 0.04, left_floor_y - 0.03, walkway_z), _mat_iron)
	_add_box(croot, "GangwayThreshold_R", Vector3(0.20, 0.06, walkway_depth * 0.96), Vector3(right_thresh_x - 0.04, right_floor_y - 0.03, walkway_z), _mat_iron)

	# Physical 3D Collision Body matching exact walkway ramp & protective gangway railings
	var cbody := StaticBody3D.new()
	cbody.name = "GangwayCollisionBody"
	cbody.collision_layer = 1
	cbody.collision_mask = 0
	cbody.position = Vector3(mid_x, bridge_center_y, walkway_z)
	cbody.rotation_degrees = Vector3(0.0, 0.0, ramp_deg)
	croot.add_child(cbody)

	var floor_col := CollisionShape3D.new()
	floor_col.name = "WalkwayFloorCollider"
	var floor_shape := BoxShape3D.new()
	floor_shape.size = Vector3(bridge_span, plate_thick + 0.02, walkway_depth)
	floor_col.shape = floor_shape
	cbody.add_child(floor_col)

	var rail_col := CollisionShape3D.new()
	rail_col.name = "ProtectiveRailCollider"
	var rail_shape := BoxShape3D.new()
	rail_shape.size = Vector3(bridge_span * 0.96, 0.96, 0.10)
	rail_col.shape = rail_shape
	rail_col.position = Vector3(0.0, 0.50, rail_z - walkway_z)
	cbody.add_child(rail_col)

	# Protective steel handrail, mid-rail & vertical stanchions at z = 1.08 (0.40m in front of survivor walk_z = 0.68)
	var rail_bar := _add_box(croot, "GangwayHandrail", Vector3(bridge_span * 0.96, 0.06, 0.06), Vector3(mid_x, mid_top_y + 0.92, rail_z), _mat_rust)
	rail_bar.rotation_degrees = Vector3(0.0, 0.0, ramp_deg)
	var mid_rail := _add_box(croot, "GangwayMidRail", Vector3(bridge_span * 0.96, 0.04, 0.04), Vector3(mid_x, mid_top_y + 0.48, rail_z), _mat_iron)
	mid_rail.rotation_degrees = Vector3(0.0, 0.0, ramp_deg)
	for side_s in [-1.0, 1.0]:
		var s_f: float = float(side_s)
		var sx: float = mid_x + s_f * (bridge_span * 0.44)
		var base_sy: float = mid_top_y + s_f * (dy * 0.44)
		_add_box(croot, "GangwayStanchion_%s" % ("L" if s_f < 0.0 else "R"), Vector3(0.06, 0.94, 0.06), Vector3(sx, base_sy + 0.46, rail_z), _mat_iron)

	# Rear vestibule bulkhead, doorway frame jambs, weather canopy & restrained warm overhead vestibule lamp
	_add_box(croot, "GangwayRearWall", Vector3(gap + 0.66, 2.28, 0.16), Vector3(mid_x, mid_top_y + 1.12, -0.46), _mat_iron)
	_add_box(croot, "GangwayDoorJamb_L", Vector3(0.10, 2.22, 0.12), Vector3(left_pt.x - 0.06, left_floor_y + 1.10, rail_z - 0.04), _mat_iron)
	_add_box(croot, "GangwayDoorJamb_R", Vector3(0.10, 2.22, 0.12), Vector3(right_pt.x + 0.06, right_floor_y + 1.10, rail_z - 0.04), _mat_iron)
	_add_box(croot, "GangwayRoofCanopy", Vector3(gap + 0.76, 0.15, 1.66), Vector3(mid_x, mid_top_y + 2.24, 0.24), _mat_iron)
	_add_box(croot, "GangwayVestibuleLamp", Vector3(0.30, 0.07, 0.16), Vector3(mid_x, mid_top_y + 2.12, 0.62), _mat_vestibule_lamp)

	# 3. Ribbed rubber accordion gangway bellows spanning flush between carriage end bulkheads
	for r_i in range(4):
		var t := float(r_i) / 3.0
		var rx := lerpf(left_pt.x - 0.08, right_pt.x + 0.08, t)
		var bulge := 1.0 if (r_i % 2 == 0) else 0.93
		_add_box(croot, "AccordionRib_%d" % r_i, Vector3(0.11, 2.20 * bulge, 1.48 * bulge), Vector3(rx, mid_top_y + 1.08, -0.04), _mat_rubber)

	# 4. Twin pneumatic/power coupling hoses
	var hose_mesh := CylinderMesh.new()
	hose_mesh.top_radius = 0.032
	hose_mesh.bottom_radius = 0.032
	hose_mesh.height = gap + 0.34
	hose_mesh.radial_segments = 6
	for h_pair in [[mid_top_y + 0.58, 0.86], [RAIL_TOP_Y + 0.46, 0.28], [RAIL_TOP_Y + 0.46, -0.28]]:
		var hose := MeshInstance3D.new()
		hose.mesh = hose_mesh
		hose.material_override = _mat_rubber
		hose.position = Vector3(mid_x, float(h_pair[0]), float(h_pair[1]))
		hose.rotation_degrees = Vector3(0.0, 0.0, 90.0)
		hose.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		croot.add_child(hose)

	gangway_specs.append({
		"index": idx,
		"left_car_id": left_cid,
		"right_car_id": right_cid,
		"left_x": left_thresh_x,
		"right_x": right_thresh_x,
		"mid_x": mid_x,
		"left_y": left_floor_y,
		"right_y": right_floor_y,
		"mid_y": mid_top_y,
		"walk_z": walk_nav_z,
		"rail_z": rail_z,
		"walkway_min_z": walkway_z - walkway_depth * 0.5,
		"walkway_max_z": walkway_z + walkway_depth * 0.5,
		"span": bridge_span,
		"ramp_deg": ramp_deg,
	})


func get_gangway_specs() -> Array[Dictionary]:
	return gangway_specs


func get_gangway_surface_y(idx: int, world_x: float) -> float:
	if idx < 0 or idx >= gangway_specs.size():
		return 0.0
	var sp: Dictionary = gangway_specs[idx]
	var lx: float = float(sp["left_x"])
	var rx: float = float(sp["right_x"])
	var t := clampf((world_x - lx) / maxf(0.01, rx - lx), 0.0, 1.0)
	return lerpf(float(sp["left_y"]), float(sp["right_y"]), t)


func get_car_order() -> Array[String]:
	return car_order.duplicate()


func get_carriage_display_name(car_id: String) -> String:
	if custom_names.has(car_id) and str(custom_names[car_id]).strip_edges() != "":
		return str(custom_names[car_id])
	if not cars.has(car_id):
		return car_id
	var info: Dictionary = cars[car_id]
	var is_vi := TranslationServer.get_locale().begins_with("vi")
	return str(info["default_vi" if is_vi else "default_en"])


func get_carriage_short_code(car_id: String) -> String:
	if not cars.has(car_id):
		return "?"
	var info: Dictionary = cars[car_id]
	var is_vi := TranslationServer.get_locale().begins_with("vi")
	return str(info["short_vi" if is_vi else "short_en"])


func set_carriage_custom_name(car_id: String, new_name: String) -> void:
	if not cars.has(car_id):
		return
	var clean := new_name.strip_edges().substr(0, 28)
	if clean == "":
		custom_names.erase(car_id)
	else:
		custom_names[car_id] = clean


func export_custom_names() -> Dictionary:
	return custom_names.duplicate(true)


func import_custom_names(data: Dictionary) -> void:
	custom_names.clear()
	for k in data.keys():
		if cars.has(str(k)):
			set_carriage_custom_name(str(k), str(data[k]))


func update_carriage_culling(cam_x: float, visible_half_w: float, force_show_all: bool = false) -> int:
	# Tight per-carriage & coupler frustum culling for mobile GPU efficiency (off-screen simulation never pauses!)
	if absf(cam_x - _last_cull_cam_x) < 0.05 and absf(visible_half_w - _last_cull_half_w) < 0.05 and force_show_all == _last_cull_overview:
		return _last_visible_count
	_last_cull_cam_x = cam_x
	_last_cull_half_w = visible_half_w
	_last_cull_overview = force_show_all

	# Tight 3.2m margin renders only visible carriages + immediate adjacent gangways (typically 2-3 units instead of 5!)
	var margin := 3.2
	var vis_min := cam_x - visible_half_w - margin
	var vis_max := cam_x + visible_half_w + margin
	var visible_count := 0
	for cid in car_order:
		var info: Dictionary = cars[cid]
		var b: AABB = info["bounds"]
		var root_node: Node3D = info["root"]
		var should_show := force_show_all or (b.end.x >= vis_min and b.position.x <= vis_max)
		if root_node.visible != should_show:
			root_node.visible = should_show
		if should_show:
			visible_count += 1

	for i in range(coupler_roots.size()):
		var cx := _coupler_x_centers[i] if i < _coupler_x_centers.size() else 0.0
		var show_c := force_show_all or (cx >= vis_min - 1.0 and cx <= vis_max + 1.0)
		if coupler_roots[i].visible != show_c:
			coupler_roots[i].visible = show_c

	_last_visible_count = visible_count
	return visible_count


func set_mesh_lod_bias(bias: float) -> void:
	# Controls Godot's meshoptimizer LOD selection across high-poly carriage shells (0.25..1.0)
	_mesh_lod_bias = clampf(bias, 0.15, 1.0)
	for cid in cars.keys():
		var model: Node = cars[cid].get("model")
		if model != null:
			_apply_lod_bias_recursive(model, _mesh_lod_bias)


func _apply_lod_bias_recursive(node: Node, bias: float) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).lod_bias = bias
	for c in node.get_children():
		_apply_lod_bias_recursive(c, bias)


func _enhance_carriage_materials(node: Node, car_id: String = "") -> void:
	# Inspect each imported GLB surface material individually per unit to reduce glossy plastic glare
	# while preserving original albedo weathering, AO, ORM variation, and architectural differences.
	var max_metal := 0.20
	var max_spec := 0.20
	var min_rough_tex := 0.95
	var min_rough_flat := 0.86
	match car_id:
		"locomotive":
			# Heavy diesel machinery keeps restrained weathered steel sheen (still zero plastic glare)
			max_metal = 0.28
			max_spec = 0.24
			min_rough_tex = 0.95
			min_rough_flat = 0.84
		"living_double_decker":
			# Warm lived-in timber, fabric & painted iron interior/exterior
			max_metal = 0.16
			max_spec = 0.18
			min_rough_tex = 0.97
			min_rough_flat = 0.88
		_:
			# Empty double-deck steel/rust carriages (carriages 2..6)
			max_metal = 0.20
			max_spec = 0.20
			min_rough_tex = 0.96
			min_rough_flat = 0.86

	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.lod_bias = _mesh_lod_bias
		if mi.mesh != null:
			for s in range(mi.mesh.get_surface_count()):
				var mat: Material = mi.get_active_material(s)
				if mat is StandardMaterial3D:
					var sm := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
					if sm.roughness_texture != null:
						sm.roughness = clampf(maxf(sm.roughness, min_rough_tex), min_rough_tex, 1.0)
					else:
						sm.roughness = clampf(maxf(sm.roughness, min_rough_flat), min_rough_flat, 0.96)
					sm.metallic = minf(sm.metallic, max_metal if sm.metallic_texture != null else (max_metal * 0.75))
					sm.metallic_specular = minf(sm.metallic_specular, max_spec)
					if sm.normal_enabled:
						sm.normal_scale = minf(sm.normal_scale, 0.62)
					sm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
					mi.set_surface_override_material(s, sm)
	for child in node.get_children():
		_enhance_carriage_materials(child, car_id)


func set_texture_filtering_anisotropic(enabled: bool) -> void:
	var filt := BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC if enabled else BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for cid in cars.keys():
		var model: Node = cars[cid].get("model")
		if model != null:
			_apply_filter_recursive(model, filt)


func _apply_filter_recursive(node: Node, filt: BaseMaterial3D.TextureFilter) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for s in range(mi.mesh.get_surface_count()):
				var mat := mi.get_surface_override_material(s)
				if mat is StandardMaterial3D:
					(mat as StandardMaterial3D).texture_filter = filt
	for c in node.get_children():
		_apply_filter_recursive(c, filt)


func get_car_bounds(car_id: String) -> AABB:
	if cars.has(car_id):
		return cars[car_id]["bounds"]
	return AABB()


func get_car_info(car_id: String) -> Dictionary:
	return cars.get(car_id, {})


func get_combined_bounds() -> AABB:
	return combined_bounds


func _compute_mesh_aabb(node: Node) -> AABB:
	var result := AABB()
	var has_any := false
	var stack: Array = [node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if mi.mesh != null:
				var local_aabb := mi.mesh.get_aabb()
				var rel_xform := _get_relative_transform(node, mi)
				var transformed := _transform_aabb(local_aabb, rel_xform)
				if not has_any:
					result = transformed
					has_any = true
				else:
					result = result.merge(transformed)
		for c in cur.get_children():
			stack.append(c)
	return result


func _get_relative_transform(ancestor: Node, descendant: Node) -> Transform3D:
	var xform := Transform3D.IDENTITY
	var cur: Node = descendant
	while cur != null and cur != ancestor:
		if cur is Node3D:
			xform = (cur as Node3D).transform * xform
		cur = cur.get_parent()
	if ancestor is Node3D:
		xform = (ancestor as Node3D).transform * xform
	return xform


func _transform_aabb(aabb: AABB, xform: Transform3D) -> AABB:
	var corners: Array[Vector3] = [
		aabb.position,
		aabb.position + Vector3(aabb.size.x, 0.0, 0.0),
		aabb.position + Vector3(0.0, aabb.size.y, 0.0),
		aabb.position + Vector3(0.0, 0.0, aabb.size.z),
		aabb.position + Vector3(aabb.size.x, aabb.size.y, 0.0),
		aabb.position + Vector3(aabb.size.x, 0.0, aabb.size.z),
		aabb.position + Vector3(0.0, aabb.size.y, aabb.size.z),
		aabb.position + aabb.size,
	]
	var out := AABB(xform * corners[0], Vector3.ZERO)
	for i in range(1, corners.size()):
		out = out.expand(xform * corners[i])
	return out
