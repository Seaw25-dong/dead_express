extends RefCounted

# Photorealistic 2.5D Modular Environment Prop Library (DEAD EXPRESS V0.5.3.2 Final Phase 4).
# Replaces Phase 3 procedural box buildings, blocky poles & drawn cards with halo-free photorealistic
# alpha-cutout 2.5D layers processed from BACKGROUNDS/LAYERS/.
#
# Mobile Performance Design (Galaxy Z Fold 6, GL Compatibility, 60 FPS):
# - Shared unshaded fog-tinted ShaderMaterials (2 depth bands: near-mid & far-mid) per prop texture.
# - Zero dynamic per-pixel light evaluation on midground cutouts (>70% lower fragment cost vs PBR).
# - Every cutout quad's origin is strictly at (0, 0, 0) along its flat bottom center edge so
#   scale variation (+/-15%) and horizontal flip (scale.x = -sc) always stay flush on the ground plane!
# - Zero physics bodies, zero collision shapes, zero navigation nodes.

const CutoutShader := preload("res://shaders/photoreal_25d_cutout.gdshader")

# Photorealistic Layer 2 Modular Prop Catalog (width_m, height_m, allow_flip, category, texture_path)
const PROP_SPECS: Dictionary = {
	"warehouse_compound": {
		"tex": "res://assets/textures/p4_prop_warehouse_compound.png",
		"w": 23.5, "h": 7.85, "allow_flip": true, "category": "structure", "cutout": 0.30,
	},
	"water_tower_rust": {
		"tex": "res://assets/textures/p4_prop_water_tower.png",
		"w": 6.6, "h": 9.25, "allow_flip": true, "category": "structure", "cutout": 0.28,
	},
	"boxcar_wreck": {
		"tex": "res://assets/textures/p4_prop_boxcar_wreck.png",
		"w": 11.4, "h": 4.25, "allow_flip": true, "category": "structure", "cutout": 0.30,
	},
	"rail_signal_s3": {
		"tex": "res://assets/textures/p4_prop_rail_signal.png",
		"w": 2.45, "h": 5.70, "allow_flip": false, "category": "infra", "cutout": 0.28,
	},
	"utility_pole_fence": {
		"tex": "res://assets/textures/p4_prop_utility_pole_fence.png",
		"w": 4.85, "h": 6.05, "allow_flip": true, "category": "infra", "cutout": 0.26,
	},
	"dead_oak_cluster": {
		"tex": "res://assets/textures/p4_prop_dead_oak.png",
		"w": 5.9, "h": 10.2, "allow_flip": true, "category": "nature", "cutout": 0.24,
	},
	"spruce_cluster": {
		"tex": "res://assets/textures/p4_prop_spruce_cluster.png",
		"w": 5.7, "h": 9.9, "allow_flip": true, "category": "nature", "cutout": 0.24,
	},
	"pine_snag_cluster": {
		"tex": "res://assets/textures/p4_prop_pine_snag.png",
		"w": 9.4, "h": 8.05, "allow_flip": true, "category": "nature", "cutout": 0.24,
	},
}

# Meshes keyed by prop_id (for near-mid) and "<prop_id>_far" (for far-mid stronger distance fog!)
var _meshes: Dictionary = {}
var _near_materials: Array[ShaderMaterial] = []
var _far_materials: Array[ShaderMaterial] = []
var _marsh_mat: StandardMaterial3D
var _platform_mat: StandardMaterial3D


func build_library() -> void:
	_meshes.clear()
	_near_materials.clear()
	_far_materials.clear()

	for pid in PROP_SPECS.keys():
		var spec: Dictionary = PROP_SPECS[pid]
		var tex := load(str(spec["tex"])) as Texture2D
		var w := float(spec["w"])
		var h := float(spec["h"])
		var cut := float(spec.get("cutout", 0.28))

		# Near-Midground depth band material (z ~ -4.6 .. -7.0, light haze)
		var mat_near := ShaderMaterial.new()
		mat_near.shader = CutoutShader
		if tex != null:
			mat_near.set_shader_parameter("albedo_tex", tex)
		mat_near.set_shader_parameter("tint_color", Color(0.92, 0.92, 0.92, 1.0))
		mat_near.set_shader_parameter("fog_color", Color(0.24, 0.27, 0.30, 1.0))
		mat_near.set_shader_parameter("fog_blend", 0.14)
		mat_near.set_shader_parameter("alpha_cutout", cut)
		mat_near.set_shader_parameter("ground_contact_darken", 0.18)
		mat_near.set_shader_parameter("white_matte_guard", 0.0)
		_near_materials.append(mat_near)
		_meshes[str(pid)] = _build_bottom_anchored_quad(w, h, mat_near)

		# Far-Midground depth band material (z ~ -8.8 .. -15.5, stronger atmospheric distance fog!)
		var mat_far := ShaderMaterial.new()
		mat_far.shader = CutoutShader
		if tex != null:
			mat_far.set_shader_parameter("albedo_tex", tex)
		mat_far.set_shader_parameter("tint_color", Color(0.84, 0.86, 0.90, 1.0))
		mat_far.set_shader_parameter("fog_color", Color(0.24, 0.27, 0.30, 1.0))
		mat_far.set_shader_parameter("fog_blend", 0.38)
		mat_far.set_shader_parameter("alpha_cutout", cut)
		mat_far.set_shader_parameter("ground_contact_darken", 0.22)
		mat_far.set_shader_parameter("white_matte_guard", 0.0)
		_far_materials.append(mat_far)
		_meshes[str(pid) + "_far"] = _build_bottom_anchored_quad(w, h, mat_far)

	# Flooded railway yard dark reflective marsh puddle patch (grounded flat at y = -0.02m)
	_marsh_mat = StandardMaterial3D.new()
	_marsh_mat.albedo_color = Color(0.14, 0.19, 0.22, 0.78)
	_marsh_mat.roughness = 0.20
	_marsh_mat.metallic = 0.14
	_marsh_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_marsh_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_meshes["marsh_water_patch"] = _build_flat_water_patch(6.8, 3.4, _marsh_mat)

	# Low weathered concrete station platform edge (only spawned when docked at stations)
	_platform_mat = StandardMaterial3D.new()
	var gnd_tex := load("res://assets/textures/p4_layer3_ground_embankment.png") as Texture2D
	if gnd_tex != null:
		_platform_mat.albedo_texture = gnd_tex
	_platform_mat.albedo_color = Color(0.54, 0.53, 0.50)
	_platform_mat.roughness = 0.94
	_platform_mat.metallic = 0.0
	_platform_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	_meshes["station_platform"] = _build_low_station_platform(18.0, 0.42, 2.4, _platform_mat)


func get_mesh(prop_id: String) -> ArrayMesh:
	return _meshes.get(prop_id, null) as ArrayMesh


func get_prop_count() -> int:
	return _meshes.size()


func get_prop_ids() -> Array[String]:
	return get_photoreal_prop_ids()


func get_photoreal_prop_ids() -> Array[String]:
	var ids: Array[String] = []
	for k in PROP_SPECS.keys():
		ids.append(str(k))
	return ids


func is_flip_allowed(prop_id: String) -> bool:
	var base_id := prop_id.trim_suffix("_far")
	if PROP_SPECS.has(base_id):
		return bool(PROP_SPECS[base_id].get("allow_flip", true))
	return true


func update_atmosphere(tint: Color, fog_col: Color, fog_density_scale: float) -> void:
	var near_fog := clampf(0.12 * fog_density_scale, 0.06, 0.42)
	var far_fog := clampf(0.36 * fog_density_scale, 0.18, 0.68)
	var far_tint := Color(tint.r * 0.91, tint.g * 0.93, tint.b * 0.97, 1.0)
	for m in _near_materials:
		m.set_shader_parameter("tint_color", tint)
		m.set_shader_parameter("fog_color", fog_col)
		m.set_shader_parameter("fog_blend", near_fog)
	for m in _far_materials:
		m.set_shader_parameter("tint_color", far_tint)
		m.set_shader_parameter("fog_color", fog_col)
		m.set_shader_parameter("fog_blend", far_fog)
	if _marsh_mat != null:
		_marsh_mat.albedo_color = Color(
			clampf(fog_col.r * 0.55, 0.06, 0.42),
			clampf(fog_col.g * 0.62, 0.08, 0.46),
			clampf(fog_col.b * 0.68, 0.10, 0.52),
			0.74
		)


func _build_bottom_anchored_quad(w: float, h: float, mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw := w * 0.5
	# Flat bottom strictly at y = 0.0, top at y = h, centered at x = 0.0
	st.set_normal(Vector3.BACK)
	st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(Vector3(-hw, 0.0, 0.0))
	st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(Vector3(hw, h, 0.0))
	st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(Vector3(hw, 0.0, 0.0))
	st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(Vector3(-hw, 0.0, 0.0))
	st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(Vector3(-hw, h, 0.0))
	st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(Vector3(hw, h, 0.0))
	var mesh := st.commit()
	if mesh.get_surface_count() > 0:
		mesh.surface_set_material(0, mat)
	return mesh


func _build_flat_water_patch(w: float, d: float, mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw := w * 0.5
	var hd := d * 0.5
	st.set_normal(Vector3.UP)
	st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(Vector3(-hw, 0.02, hd))
	st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(Vector3(hw, 0.02, -hd))
	st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(Vector3(hw, 0.02, hd))
	st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(Vector3(-hw, 0.02, hd))
	st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(Vector3(-hw, 0.02, -hd))
	st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(Vector3(hw, 0.02, -hd))
	var mesh := st.commit()
	if mesh.get_surface_count() > 0:
		mesh.surface_set_material(0, mat)
	return mesh


func _build_low_station_platform(w: float, h: float, d: float, mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw := w * 0.5
	var hd := d * 0.5
	# Front face (+Z)
	st.set_normal(Vector3.BACK)
	st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(Vector3(-hw, 0.0, hd))
	st.set_uv(Vector2(4.0, 0.0)); st.add_vertex(Vector3(hw, h, hd))
	st.set_uv(Vector2(4.0, 1.0)); st.add_vertex(Vector3(hw, 0.0, hd))
	st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(Vector3(-hw, 0.0, hd))
	st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(Vector3(-hw, h, hd))
	st.set_uv(Vector2(4.0, 0.0)); st.add_vertex(Vector3(hw, h, hd))
	# Top face (+Y)
	st.set_normal(Vector3.UP)
	st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(Vector3(-hw, h, hd))
	st.set_uv(Vector2(4.0, 0.0)); st.add_vertex(Vector3(hw, h, -hd))
	st.set_uv(Vector2(4.0, 1.0)); st.add_vertex(Vector3(hw, h, hd))
	st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(Vector3(-hw, h, hd))
	st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(Vector3(-hw, h, -hd))
	st.set_uv(Vector2(4.0, 0.0)); st.add_vertex(Vector3(hw, h, -hd))
	var mesh := st.commit()
	if mesh.get_surface_count() > 0:
		mesh.surface_set_material(0, mat)
	return mesh
