extends RefCounted

# V0.8.0 Tripo-Style Organic Horror Zombie ArrayMesh Sculptor.
# Generates cached, vertex-displaced organic low-poly horror body parts with smooth SurfaceTool normals:
# - Emaciated, asymmetric hunched winter coat & ribcage with protruding spine/shoulder blades
# - Gaunt hollowed skull with sunken temples, prominent cheekbones & slack asymmetric jaw
# - Alpha-masked ragged torn winter coat skirts & frayed sleeve shreds
# - Knobby emaciated limbs & hooked gnarled claws
# Total triangle count per sculpted ZombieUnit3D: ~720 triangles (strictly < 1,100 & < 1,400 tris,
# and 4 zombies = ~2,880 <= 3,000 tris for locked 60 FPS on Galaxy Z Fold 6).

static var _cache: Dictionary = {}


static func get_meshes() -> Dictionary:
	if not _cache.is_empty():
		return _cache

	_cache["pelvis"] = _build_sculpted_tube(
		7, 2, 0.18,
		[0.125, 0.138, 0.118],
		[Vector3(0.0, -0.08, 0.0), Vector3(0.008, 0.0, -0.01), Vector3(0.0, 0.08, 0.0)],
		Vector3(1.06, 1.0, 0.76),
		0.012
	)

	# Asymmetric hunched twisted spine & tattered winter coat torso
	_cache["torso_coat"] = _build_sculpted_tube(
		8, 4, 0.46,
		[0.132, 0.158, 0.176, 0.168, 0.118],
		[
			Vector3(0.0, 0.0, 0.0),
			Vector3(0.014, 0.11, -0.018),
			Vector3(-0.012, 0.24, -0.032), # Protruding hunched upper spine/scapula
			Vector3(0.010, 0.36, -0.012),
			Vector3(0.0, 0.46, 0.018),
		],
		Vector3(1.16, 1.0, 0.80),
		0.018
	)

	# Inner emaciated chest / ribs visible through torn front opening
	_cache["inner_ribs"] = _build_sculpted_tube(
		6, 3, 0.38,
		[0.105, 0.122, 0.134, 0.095],
		[
			Vector3(0.0, 0.03, 0.015),
			Vector3(0.0, 0.15, 0.022),
			Vector3(0.0, 0.28, 0.020),
			Vector3(0.0, 0.39, 0.015),
		],
		Vector3(1.04, 1.0, 0.72),
		0.014
	)

	# Alpha-scissored ragged torn winter coat skirt flaring around hips/thighs
	_cache["ragged_skirt"] = _build_open_skirt_cone(8, 0.145, 0.205, 0.28)

	# Asymmetric gnarled neck
	_cache["neck"] = _build_sculpted_tube(
		6, 2, 0.12,
		[0.056, 0.046, 0.052],
		[Vector3(0.0, 0.0, 0.0), Vector3(0.010, 0.06, 0.016), Vector3(-0.005, 0.12, 0.028)],
		Vector3(0.94, 1.0, 0.94),
		0.006
	)

	# Gaunt horror skull: sunken jaw -> hollow cheeks -> wide cheekbones -> domed cranium
	_cache["skull"] = _build_sculpted_tube(
		8, 4, 0.23,
		[0.044, 0.072, 0.098, 0.102, 0.052],
		[
			Vector3(0.004, -0.02, 0.030),  # Slack asymmetric chin/jaw
			Vector3(0.0, 0.04, 0.018),     # Hollowed lower cheek
			Vector3(-0.004, 0.10, 0.008),  # Prominent gauntzygomatic cheekbones
			Vector3(0.0, 0.16, -0.012),    # Cranial vault
			Vector3(0.0, 0.21, -0.018),    # Crown
		],
		Vector3(0.90, 1.0, 1.04),
		0.009
	)

	# Upper arm in tattered winter sleeve
	_cache["upper_arm_coat"] = _build_sculpted_tube(
		6, 2, 0.26,
		[0.062, 0.054, 0.046],
		[Vector3(0.0, 0.0, 0.0), Vector3(0.006, -0.13, -0.008), Vector3(0.0, -0.26, 0.0)],
		Vector3.ONE,
		0.008
	)

	# Alpha-scissored frayed sleeve shred
	_cache["ragged_cuff"] = _build_open_skirt_cone(6, 0.044, 0.068, 0.11)

	# Knobby emaciated forearm tapering to bony wrist
	_cache["forearm_skin"] = _build_sculpted_tube(
		6, 2, 0.25,
		[0.044, 0.035, 0.027],
		[Vector3(0.0, 0.0, 0.0), Vector3(-0.004, -0.12, 0.006), Vector3(0.0, -0.25, 0.0)],
		Vector3(0.92, 1.0, 1.05),
		0.005
	)

	# Gnarled clawed hand (bony palm + 3 hooked claws + thumb claw merged into 1 single drawcall mesh!)
	_cache["claw_hand"] = _build_gnarled_claw_hand()

	# Tattered thigh
	_cache["thigh"] = _build_sculpted_tube(
		6, 2, 0.36,
		[0.072, 0.060, 0.052],
		[Vector3(0.0, 0.0, 0.0), Vector3(0.005, -0.18, 0.006), Vector3(0.0, -0.36, 0.0)],
		Vector3.ONE,
		0.008
	)

	# Gaunt shin / calf
	_cache["shin"] = _build_sculpted_tube(
		6, 2, 0.34,
		[0.054, 0.044, 0.038],
		[Vector3(0.0, 0.0, 0.0), Vector3(-0.004, -0.17, -0.006), Vector3(0.0, -0.34, 0.0)],
		Vector3.ONE,
		0.006
	)

	# Mud-caked heavy boot (merged 1-mesh ankle + sole)
	_cache["boot"] = _build_sculpted_boot()

	return _cache


static func _build_sculpted_tube(
	radial_segs: int,
	height_segs: int,
	_total_h: float,
	radii: Array,
	centers: Array,
	axis_scale: Vector3,
	 lump_amp: float
) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var rings: Array = []
	var r_count := radii.size()
	for ri in range(r_count):
		var r_base := float(radii[ri])
		var c_pos: Vector3 = centers[ri]
		var v_coord := float(ri) / float(maxi(1, r_count - 1))
		var ring_pts: Array = []
		var ring_uvs: Array = []
		for si in range(radial_segs):
			var ang := (float(si) / float(radial_segs)) * TAU
			# Deterministic organic gnarl displacement so silhouette isn't a smooth cylinder!
			var gnarl := sin(ang * 3.0 + float(ri) * 1.9) * lump_amp + cos(ang * 2.0 - float(ri) * 2.4) * (lump_amp * 0.6)
			var rr := maxf(0.012, r_base + gnarl)
			var px := cos(ang) * rr * axis_scale.x
			var pz := sin(ang) * rr * axis_scale.z
			ring_pts.append(c_pos + Vector3(px, 0.0, pz))
			ring_uvs.append(Vector2(float(si) / float(radial_segs), v_coord))
		rings.append({"pts": ring_pts, "uvs": ring_uvs, "center": c_pos})

	var flip_winding := (centers[r_count - 1] as Vector3).y < (centers[0] as Vector3).y

	for ri in range(min(height_segs, r_count - 1)):
		var r0: Dictionary = rings[ri]
		var r1: Dictionary = rings[ri + 1]
		var pts0: Array = r0["pts"]
		var pts1: Array = r1["pts"]
		var uvs0: Array = r0["uvs"]
		var uvs1: Array = r1["uvs"]
		for si in range(radial_segs):
			var nxt := (si + 1) % radial_segs
			var p00: Vector3 = pts0[si]
			var p01: Vector3 = pts0[nxt]
			var p10: Vector3 = pts1[si]
			var p11: Vector3 = pts1[nxt]
			var u00: Vector2 = uvs0[si]
			var u01: Vector2 = uvs0[nxt]
			var u10: Vector2 = uvs1[si]
			var u11: Vector2 = uvs1[nxt]

			if not flip_winding:
				_add_tri(st, p00, p10, p11, u00, u10, u11)
				_add_tri(st, p00, p11, p01, u00, u11, u01)
			else:
				_add_tri(st, p00, p11, p10, u00, u11, u10)
				_add_tri(st, p00, p01, p11, u00, u01, u11)

	# Cap ends cleanly
	var bot_r: Dictionary = rings[0]
	var top_r: Dictionary = rings[r_count - 1]
	var b_pts: Array = bot_r["pts"]
	var t_pts: Array = top_r["pts"]
	var bc: Vector3 = bot_r["center"]
	var tc: Vector3 = top_r["center"]
	for si in range(radial_segs):
		var nxt := (si + 1) % radial_segs
		if not flip_winding:
			_add_tri(st, bc, b_pts[si], b_pts[nxt], Vector2(0.5, 0.0), Vector2(0.0, 0.0), Vector2(1.0, 0.0))
			_add_tri(st, tc, t_pts[nxt], t_pts[si], Vector2(0.5, 1.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0))
		else:
			_add_tri(st, bc, b_pts[nxt], b_pts[si], Vector2(0.5, 0.0), Vector2(1.0, 0.0), Vector2(0.0, 0.0))
			_add_tri(st, tc, t_pts[si], t_pts[nxt], Vector2(0.5, 1.0), Vector2(0.0, 1.0), Vector2(1.0, 1.0))

	st.generate_normals()
	return st.commit()


static func _build_open_skirt_cone(radial_segs: int, top_r: float, bot_r: float, h: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top_pts: Array = []
	var bot_pts: Array = []
	for si in range(radial_segs):
		var ang := (float(si) / float(radial_segs)) * TAU
		var jag := sin(ang * 3.0) * 0.035 + cos(ang * 5.0) * 0.025
		top_pts.append(Vector3(cos(ang) * top_r * 1.12, 0.0, sin(ang) * top_r * 0.84))
		bot_pts.append(Vector3(cos(ang) * (bot_r + jag * 0.4) * 1.16, -(h + jag), sin(ang) * (bot_r + jag * 0.4) * 0.88))

	for si in range(radial_segs):
		var nxt := (si + 1) % radial_segs
		var u0 := float(si) / float(radial_segs)
		var u1 := float(si + 1) / float(radial_segs)
		_add_tri(st, top_pts[si], top_pts[nxt], bot_pts[nxt], Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, 1.0))
		_add_tri(st, top_pts[si], bot_pts[nxt], bot_pts[si], Vector2(u0, 0.0), Vector2(u1, 1.0), Vector2(u0, 1.0))

	st.generate_normals()
	return st.commit()


static func _build_gnarled_claw_hand() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Bony palm wedge
	_append_box_to_st(st, Vector3(0.044, 0.062, 0.024), Vector3(0.0, -0.030, 0.004))
	# 3 long hooked claw fingers + 1 splayed thumb claw
	for fi in range(-1, 2):
		var fx := float(fi) * 0.015
		_append_tapered_claw_to_st(
			st,
			Vector3(fx, -0.056, 0.008),
			Vector3(fx * 1.25, -0.102, 0.026),
			Vector3(fx * 1.15, -0.132, 0.012),
			0.0065
		)
	# Splayed inner thumb claw
	_append_tapered_claw_to_st(
		st,
		Vector3(0.022, -0.032, 0.012),
		Vector3(0.038, -0.064, 0.028),
		Vector3(0.030, -0.084, 0.022),
		0.0060
	)
	st.generate_normals()
	return st.commit()


static func _build_sculpted_boot() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append_box_to_st(st, Vector3(0.088, 0.092, 0.105), Vector3(0.0, 0.025, 0.0))
	_append_box_to_st(st, Vector3(0.086, 0.056, 0.165), Vector3(0.0, 0.0, 0.042))
	st.generate_normals()
	return st.commit()


static func _append_tapered_claw_to_st(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, half_w: float) -> void:
	# 2-segment hooked triangular prism claw (6 + 4 = 10 tris per claw!)
	var r0 := Vector3(half_w, 0.0, 0.0)
	var b0 := Vector3(0.0, 0.0, -half_w)
	var f0 := Vector3(0.0, 0.0, half_w)
	var r1 := r0 * 0.65
	var b1 := b0 * 0.65
	var f1 := f0 * 0.65

	var a0 := p0 - r0 + b0
	var a1 := p0 + r0 + b0
	var a2 := p0 + f0
	var m0 := p1 - r1 + b1
	var m1 := p1 + r1 + b1
	var m2 := p1 + f1

	_add_tri(st, a0, a1, m1, Vector2.ZERO, Vector2.RIGHT, Vector2.ONE)
	_add_tri(st, a0, m1, m0, Vector2.ZERO, Vector2.ONE, Vector2.UP)
	_add_tri(st, a1, a2, m2, Vector2.ZERO, Vector2.RIGHT, Vector2.ONE)
	_add_tri(st, a1, m2, m1, Vector2.ZERO, Vector2.ONE, Vector2.UP)
	_add_tri(st, a2, a0, m0, Vector2.ZERO, Vector2.RIGHT, Vector2.ONE)
	_add_tri(st, a2, m0, m2, Vector2.ZERO, Vector2.ONE, Vector2.UP)

	# Sharp claw tip cone to p2
	_add_tri(st, m0, m1, p2, Vector2.ZERO, Vector2.RIGHT, Vector2.UP)
	_add_tri(st, m1, m2, p2, Vector2.ZERO, Vector2.RIGHT, Vector2.UP)
	_add_tri(st, m2, m0, p2, Vector2.ZERO, Vector2.RIGHT, Vector2.UP)


static func _append_box_to_st(st: SurfaceTool, sz: Vector3, center: Vector3) -> void:
	var hx := sz.x * 0.5
	var hy := sz.y * 0.5
	var hz := sz.z * 0.5
	var v000 := center + Vector3(-hx, -hy, -hz)
	var v100 := center + Vector3(hx, -hy, -hz)
	var v110 := center + Vector3(hx, hy, -hz)
	var v010 := center + Vector3(-hx, hy, -hz)
	var v001 := center + Vector3(-hx, -hy, hz)
	var v101 := center + Vector3(hx, -hy, hz)
	var v111 := center + Vector3(hx, hy, hz)
	var v011 := center + Vector3(-hx, hy, hz)

	# Front (+Z), Back (-Z), Right (+X), Left (-X), Top (+Y), Bottom (-Y)
	_add_quad(st, v001, v101, v111, v011)
	_add_quad(st, v100, v000, v010, v110)
	_add_quad(st, v101, v100, v110, v111)
	_add_quad(st, v000, v001, v011, v010)
	_add_quad(st, v011, v111, v110, v010)
	_add_quad(st, v000, v100, v101, v001)


static func _add_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	_add_tri(st, a, b, c, Vector2(0.0, 1.0), Vector2(1.0, 1.0), Vector2(1.0, 0.0))
	_add_tri(st, a, c, d, Vector2(0.0, 1.0), Vector2(1.0, 0.0), Vector2(0.0, 0.0))


static func _add_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ua: Vector2, ub: Vector2, uc: Vector2) -> void:
	st.set_uv(ua)
	st.add_vertex(a)
	st.set_uv(ub)
	st.add_vertex(b)
	st.set_uv(uc)
	st.add_vertex(c)
