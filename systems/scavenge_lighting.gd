extends Node3D

# V0.8.0 Low-Key Atmospheric Lighting, Flickering Amber Lamps, Room Fog of War & Dusty Volumetric Flashlight.
# - Shrouds unopened / unexplored rooms behind closed doors in deep murky Fog of War (alpha = 0.95)
# - Daytime (06:00–18:00): Clear overcast morning/afternoon daylight + cutaway bounce fill + angled window light shafts
#   (09:31 reads unmistakably as overcast morning daylight, while dark inner rooms keep atmospheric contrast)
# - Nighttime (18:00–06:00): Pitch-dark, high-tension interiors pierced by warm flickering emergency amber ceiling lamps
#   and a dusty volumetric 2.5D Flashlight cone with drifting dust motes.

const DioramaFogShader := preload("res://shaders/diorama_fog_shroud.gdshader")

var nav: Node
var fog_shrouds: Dictionary = {}          # room_id -> {mesh, mat, alpha, has_window, is_dark_room, is_shader}
var window_shafts: Dictionary = {}        # room_id -> {mesh, mat}
var explored_rooms: Dictionary = {}       # room_id -> bool
var visible_rooms: Dictionary = {}        # room_id -> bool
var peek_timers: Dictionary = {}          # room_id -> float remaining seconds
var emergency_amber_lights: Array[Dictionary] = [] # [{room_id, light, halo_mesh, halo_mat, base_energy, phase}]

var dir_sun: DirectionalLight3D
var dir_cutaway_fill: DirectionalLight3D
var flashlight_pivot: Node3D
var flashlight_spot: SpotLight3D
var flashlight_cone_mesh: MeshInstance3D
var flashlight_cone_mat: StandardMaterial3D
var flashlight_outer_cone_mesh: MeshInstance3D
var flashlight_outer_cone_mat: StandardMaterial3D
var flashlight_dust_particles: CPUParticles3D
var peek_vision_cone_pivot: Node3D
var peek_vision_cone_mesh: MeshInstance3D
var peek_vision_cone_mat: StandardMaterial3D
var _active_peek_room_id: String = ""

var flashlight_available: bool = true
var flashlight_on: bool = false
var is_night_hour: bool = false
var unlit_ambient_day: float = 0.068
var unlit_ambient_night: float = 0.022
var _flicker_clock: float = 0.0


func setup_for_level(
	rooms_meta: Dictionary,
	nav_ref: Node,
	has_flashlight_gear: bool,
	current_hour: float,
	amber_anchors: Array = []
) -> void:
	for c in get_children():
		remove_child(c)
		c.free()
	fog_shrouds.clear()
	window_shafts.clear()
	explored_rooms.clear()
	visible_rooms.clear()
	peek_timers.clear()
	_active_peek_room_id = ""
	emergency_amber_lights.clear()
	_flicker_clock = 0.0

	nav = nav_ref
	flashlight_available = has_flashlight_gear
	var h := fposmod(current_hour, 24.0)
	is_night_hour = (h < 6.0 or h >= 18.0)
	flashlight_on = flashlight_available and is_night_hour

	# 1. Primary 2.5D Sky/Sun Directional Light + Frontal Cutaway Overcast Fill Light (zero-shadow for locked 60 FPS)
	dir_sun = DirectionalLight3D.new()
	dir_sun.name = "ScavengeSunMoonLight"
	dir_sun.shadow_enabled = false
	dir_sun.rotation_degrees = Vector3(-42.0, -22.0, 0.0)
	add_child(dir_sun)

	dir_cutaway_fill = DirectionalLight3D.new()
	dir_cutaway_fill.name = "ScavengeCutawayFillLight"
	dir_cutaway_fill.shadow_enabled = false
	dir_cutaway_fill.rotation_degrees = Vector3(-14.0, 14.0, 0.0)
	add_child(dir_cutaway_fill)

	# 2. Per-Room Cutaway Fog of War Shroud Quads + Slanted Overcast Window Daylight Shafts
	for rid_raw in rooms_meta.keys():
		var rid := str(rid_raw)
		var rdef: Dictionary = rooms_meta[rid]
		var is_ext := bool(rdef.get("is_exterior", false))
		if is_ext:
			explored_rooms[rid] = true
			visible_rooms[rid] = true
			continue

		var x0 := float(rdef.get("fog_x0", rdef.get("raw_x0", rdef["min_x"])))
		var x1 := float(rdef.get("fog_x1", rdef.get("raw_x1", rdef["max_x"])))
		var base_fy := minf(float(rdef.get("floor_y_left", rdef["floor_y"])), float(rdef.get("floor_y_right", rdef["floor_y"])))
		var fy := float(rdef.get("fog_y0", base_fy))
		var cy := float(rdef.get("fog_y1", rdef["ceiling_y"]))
		var is_dio := bool(rdef.get("is_diorama_room", false))

		# V0.8.6: Seamless Interior-Clipped Fog of War — fits flush against concrete floor slab & partition wall
		# centerlines with zero bright vertical/horizontal seam gaps while staying strictly inside outer walls!
		var ix0 := x0
		var ix1 := maxf(ix0 + 0.25, x1)
		var ify := fy
		var icy := maxf(ify + 0.25, cy)
		var w_room := ix1 - ix0
		var h_room := icy - ify
		var cx := (ix0 + ix1) * 0.5

		var q := QuadMesh.new()
		q.size = Vector2(w_room, h_room)
		var mat_res: Material
		if is_dio:
			var fsh := ShaderMaterial.new()
			fsh.shader = DioramaFogShader
			fsh.set_shader_parameter("fog_color", Color(0.012, 0.015, 0.021, 0.97))
			fsh.set_shader_parameter("edge_feather", 0.008)
			fsh.render_priority = 8
			mat_res = fsh
		else:
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color(0.016, 0.020, 0.026, 0.95)
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.render_priority = 12
			mat_res = mat

		var mi := MeshInstance3D.new()
		mi.name = "Fog_" + rid
		mi.mesh = q
		mi.material_override = mat_res
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(cx, ify + h_room * 0.5, 0.88 if is_dio else 0.96)
		add_child(mi)

		var has_win := bool(rdef.get("has_window", true))
		fog_shrouds[rid] = {
			"mesh": mi,
			"mat": mat_res,
			"alpha": 0.96,
			"bounds_min": Vector2(ix0, ify),
			"bounds_max": Vector2(ix1, icy),
			"raw_min": Vector2(x0, fy),
			"raw_max": Vector2(x1, cy),
			"has_window": has_win,
			"is_dark_room": bool(rdef.get("is_dark_room", false)),
			"is_shader": is_dio,
		}
		explored_rooms[rid] = false
		visible_rooms[rid] = false

		# Angled atmospheric daylight shaft streaming through broken exterior window during Daytime (06:00–18:00)
		if has_win:
			var sq := QuadMesh.new()
			sq.size = Vector2(2.35, 2.30)
			var smat := StandardMaterial3D.new()
			smat.albedo_color = Color(0.90, 0.94, 0.98, 0.11)
			smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			smat.cull_mode = BaseMaterial3D.CULL_DISABLED
			smat.render_priority = 6

			var smi := MeshInstance3D.new()
			smi.name = "DaylightShaft_" + rid
			smi.mesh = sq
			smi.material_override = smat
			smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			smi.position = Vector3(cx + 0.28, fy + 1.28, 0.12)
			smi.rotation_degrees = Vector3(18.0, 0.0, -16.0)
			smi.visible = false
			add_child(smi)

			window_shafts[rid] = {
				"mesh": smi,
				"mat": smat,
			}

	# 3. Warm Flickering Emergency Amber Ceiling Lights (behind counters & in upper corridors, TWOM horror contrast)
	var anchors_to_use: Array = amber_anchors.duplicate()
	if anchors_to_use.is_empty():
		for rid_raw2 in rooms_meta.keys():
			var rid2 := str(rid_raw2)
			var rd2: Dictionary = rooms_meta[rid2]
			if bool(rd2.get("is_exterior", false)):
				continue
			if rid2 == "room_f0_r0" or rid2 == "room_f1_r2" or anchors_to_use.size() < 2:
				var cx2 := (float(rd2.get("raw_x0", rd2["min_x"])) + float(rd2.get("raw_x1", rd2["max_x"]))) * 0.5
				var cy2 := float(rd2["ceiling_y"]) - 0.18
				anchors_to_use.append({
					"room_id": rid2,
					"pos": Vector3(cx2, cy2, 0.42),
					"intensity": 1.25,
				})
				if anchors_to_use.size() >= 2:
					break

	for idx in range(anchors_to_use.size()):
		var anc: Dictionary = anchors_to_use[idx]
		var arid := str(anc.get("room_id", "room_f0_r0"))
		var apos: Vector3 = anc.get("pos", Vector3(1.8, 2.75, 0.42))
		var base_e := float(anc.get("intensity", 1.25))

		var omni := OmniLight3D.new()
		omni.name = "AmberEmergencyLight_%d" % idx
		omni.light_color = Color(1.0, 0.56, 0.18)
		omni.light_energy = base_e
		omni.omni_range = 4.6
		omni.omni_attenuation = 1.45
		omni.shadow_enabled = false
		omni.position = apos
		omni.visible = false
		add_child(omni)

		var hq := QuadMesh.new()
		hq.size = Vector2(1.9, 1.55)
		var hmat := StandardMaterial3D.new()
		hmat.albedo_color = Color(1.0, 0.55, 0.18, 0.16)
		hmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		hmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		hmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		hmat.render_priority = 7

		var hmi := MeshInstance3D.new()
		hmi.name = "AmberGlowHalo_%d" % idx
		hmi.mesh = hq
		hmi.material_override = hmat
		hmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hmi.position = apos + Vector3(0.0, -0.45, 0.05)
		hmi.visible = false
		add_child(hmi)

		emergency_amber_lights.append({
			"room_id": arid,
			"light": omni,
			"halo_mesh": hmi,
			"halo_mat": hmat,
			"base_energy": base_e,
			"phase": float(idx) * 2.15 + 0.6,
		})

	# 4. Directional 2.5D Dusty Volumetric Flashlight Rig (SpotLight3D + Dual Volumetric Cones + Dust Motes)
	flashlight_pivot = Node3D.new()
	flashlight_pivot.name = "FlashlightPivot"
	add_child(flashlight_pivot)

	flashlight_spot = SpotLight3D.new()
	flashlight_spot.light_color = Color(0.99, 0.92, 0.74)
	flashlight_spot.light_energy = 3.65
	flashlight_spot.spot_range = 11.2
	flashlight_spot.spot_angle = 24.5
	flashlight_spot.shadow_enabled = false
	flashlight_pivot.add_child(flashlight_spot)

	var cone := CylinderMesh.new()
	cone.top_radius = 0.05
	cone.bottom_radius = 1.28
	cone.height = 5.8
	cone.radial_segments = 10
	cone.rings = 1

	flashlight_cone_mat = StandardMaterial3D.new()
	flashlight_cone_mat.albedo_color = Color(0.98, 0.94, 0.78, 0.16)
	flashlight_cone_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flashlight_cone_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flashlight_cone_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	flashlight_cone_mat.render_priority = 8

	flashlight_cone_mesh = MeshInstance3D.new()
	flashlight_cone_mesh.name = "FlashlightInnerBeam"
	flashlight_cone_mesh.mesh = cone
	flashlight_cone_mesh.material_override = flashlight_cone_mat
	flashlight_cone_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flashlight_cone_mesh.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	flashlight_cone_mesh.position = Vector3(0.0, 0.0, -2.95)
	flashlight_pivot.add_child(flashlight_cone_mesh)

	var outer_cone := CylinderMesh.new()
	outer_cone.top_radius = 0.10
	outer_cone.bottom_radius = 2.18
	outer_cone.height = 6.2
	outer_cone.radial_segments = 10
	outer_cone.rings = 1

	flashlight_outer_cone_mat = StandardMaterial3D.new()
	flashlight_outer_cone_mat.albedo_color = Color(0.92, 0.87, 0.70, 0.068)
	flashlight_outer_cone_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flashlight_outer_cone_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flashlight_outer_cone_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	flashlight_outer_cone_mat.render_priority = 7

	flashlight_outer_cone_mesh = MeshInstance3D.new()
	flashlight_outer_cone_mesh.name = "FlashlightOuterHaze"
	flashlight_outer_cone_mesh.mesh = outer_cone
	flashlight_outer_cone_mesh.material_override = flashlight_outer_cone_mat
	flashlight_outer_cone_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flashlight_outer_cone_mesh.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	flashlight_outer_cone_mesh.position = Vector3(0.0, 0.0, -3.15)
	flashlight_pivot.add_child(flashlight_outer_cone_mesh)

	flashlight_dust_particles = CPUParticles3D.new()
	flashlight_dust_particles.name = "FlashlightDustParticles"
	flashlight_dust_particles.amount = 22
	flashlight_dust_particles.lifetime = 1.65
	flashlight_dust_particles.preprocess = 0.5
	flashlight_dust_particles.local_coords = false
	flashlight_dust_particles.position = Vector3(0.0, 0.0, -2.55)
	flashlight_dust_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	flashlight_dust_particles.emission_box_extents = Vector3(0.62, 0.52, 2.25)
	flashlight_dust_particles.direction = Vector3(0.0, 1.0, 0.0)
	flashlight_dust_particles.spread = 180.0
	flashlight_dust_particles.gravity = Vector3(0.0, 0.025, 0.0)
	flashlight_dust_particles.initial_velocity_min = 0.04
	flashlight_dust_particles.initial_velocity_max = 0.14
	var dust_q := QuadMesh.new()
	dust_q.size = Vector2(0.034, 0.034)
	var dust_mat := StandardMaterial3D.new()
	dust_mat.albedo_color = Color(0.98, 0.93, 0.78, 0.44)
	dust_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dust_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dust_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	dust_mat.render_priority = 9
	dust_q.material = dust_mat
	flashlight_dust_particles.mesh = dust_q
	flashlight_dust_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flashlight_pivot.add_child(flashlight_dust_particles)

	# 5. Narrow 2.5D Door-Peek Keyhole Vision Cone (reveals adjacent room for 2.5s!)
	peek_vision_cone_pivot = Node3D.new()
	peek_vision_cone_pivot.name = "DoorPeekVisionConePivot"
	peek_vision_cone_pivot.visible = false
	add_child(peek_vision_cone_pivot)

	var pcone := CylinderMesh.new()
	pcone.top_radius = 0.04
	pcone.bottom_radius = 0.92
	pcone.height = 3.85
	pcone.radial_segments = 10
	pcone.rings = 1

	peek_vision_cone_mat = StandardMaterial3D.new()
	peek_vision_cone_mat.albedo_color = Color(0.96, 0.84, 0.58, 0.14)
	peek_vision_cone_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	peek_vision_cone_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	peek_vision_cone_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	peek_vision_cone_mat.render_priority = 9

	peek_vision_cone_mesh = MeshInstance3D.new()
	peek_vision_cone_mesh.name = "DoorPeekVisionConeMesh"
	peek_vision_cone_mesh.mesh = pcone
	peek_vision_cone_mesh.material_override = peek_vision_cone_mat
	peek_vision_cone_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	peek_vision_cone_mesh.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	peek_vision_cone_mesh.position = Vector3(0.0, 0.0, -1.95)
	peek_vision_cone_pivot.add_child(peek_vision_cone_mesh)

	_apply_hourly_directional_lights(h)
	_refresh_flashlight_nodes()


func _apply_hourly_directional_lights(h: float) -> void:
	is_night_hour = (h < 6.0 or h >= 18.0)
	if dir_sun == null or dir_cutaway_fill == null:
		return
	if is_night_hour:
		# Nighttime (18:00–06:00): Deep, murky, low-key charcoal horror darkness
		dir_sun.light_color = Color(0.42, 0.53, 0.74)
		dir_sun.light_energy = 0.23
		dir_cutaway_fill.light_color = Color(0.32, 0.39, 0.52)
		dir_cutaway_fill.light_energy = 0.09
	elif h < 7.5 or h >= 16.5:
		# Dawn / Late Afternoon Overcast Daylight
		dir_sun.light_color = Color(0.94, 0.85, 0.74)
		dir_sun.light_energy = 1.42
		dir_cutaway_fill.light_color = Color(0.86, 0.82, 0.76)
		dir_cutaway_fill.light_energy = 0.68
	else:
		# Crisp Overcast Morning / Midday Daylight (07:30–16:30, e.g. 09:31!)
		dir_sun.light_color = Color(0.92, 0.95, 0.98)
		dir_sun.light_energy = 1.88
		dir_cutaway_fill.light_color = Color(0.84, 0.88, 0.93)
		dir_cutaway_fill.light_energy = 0.92


func get_total_ambient_daylight_energy() -> float:
	var e := 0.0
	if dir_sun != null:
		e += dir_sun.light_energy
	if dir_cutaway_fill != null:
		e += dir_cutaway_fill.light_energy
	return e


func get_unlit_ambient_level() -> float:
	return unlit_ambient_night if is_night_hour else unlit_ambient_day


func set_flashlight_available(avail: bool) -> void:
	flashlight_available = avail
	if not flashlight_available:
		flashlight_on = false
	_refresh_flashlight_nodes()


func set_flashlight_enabled(enabled: bool) -> bool:
	if not flashlight_available:
		flashlight_on = false
	else:
		flashlight_on = enabled
	_refresh_flashlight_nodes()
	return flashlight_on


func toggle_flashlight() -> bool:
	return set_flashlight_enabled(not flashlight_on)


func _refresh_flashlight_nodes() -> void:
	var active := flashlight_available and flashlight_on
	if flashlight_pivot != null:
		flashlight_pivot.visible = active
	if flashlight_spot != null:
		flashlight_spot.visible = active
	if flashlight_dust_particles != null:
		flashlight_dust_particles.emitting = active


func peek_room(
	room_id: String,
	duration_sec: float = 2.5,
	door_world_pos: Vector3 = Vector3.ZERO,
	peek_dir_x: float = 1.0
) -> void:
	if room_id == "":
		return
	explored_rooms[room_id] = true
	visible_rooms[room_id] = true
	peek_timers[room_id] = maxf(float(peek_timers.get(room_id, 0.0)), duration_sec)
	_active_peek_room_id = room_id
	if peek_vision_cone_pivot != null:
		var origin := door_world_pos
		if origin.length_squared() < 0.001 and nav != null and nav.regions.has(room_id):
			var rr: Dictionary = nav.regions[room_id]
			var edge_x := float(rr["min_x"]) if peek_dir_x >= 0.0 else float(rr["max_x"])
			origin = Vector3(edge_x, float(rr["floor_y"]), float(rr["walk_z"]))
		peek_vision_cone_pivot.position = origin + Vector3(0.0, 1.05, 0.12)
		peek_vision_cone_pivot.rotation.y = -PI * 0.5 if peek_dir_x >= 0.0 else PI * 0.5
		peek_vision_cone_pivot.visible = true


func is_room_being_peeked(room_id: String) -> bool:
	return peek_timers.has(room_id) and float(peek_timers.get(room_id, 0.0)) > 0.0


func is_room_explored(room_id: String) -> bool:
	return bool(explored_rooms.get(room_id, room_id == "room_yard"))


func is_room_currently_visible(room_id: String) -> bool:
	return bool(visible_rooms.get(room_id, room_id == "room_yard"))


func get_effective_survivor_sight_range() -> float:
	if flashlight_available and flashlight_on:
		return 9.6
	return 4.0 if is_night_hour else 7.2


func get_zombie_detection_bonus_from_flashlight() -> float:
	return 2.6 if (flashlight_available and flashlight_on) else 0.0


func step_lighting_and_fog(
	delta: float,
	current_hour: float,
	survivor_pos: Vector3,
	survivor_room_id: String,
	survivor_facing_dir_x: float,
	is_hidden: bool = false
) -> void:
	_flicker_clock += delta
	var h := fposmod(current_hour, 24.0)
	_apply_hourly_directional_lights(h)

	# 2. Position & Aim 2.5D Directional Dusty Flashlight Cone
	if flashlight_pivot != null:
		var beam_active := flashlight_available and flashlight_on and (not is_hidden)
		flashlight_pivot.visible = beam_active
		if flashlight_dust_particles != null:
			flashlight_dust_particles.emitting = beam_active
		if beam_active:
			var dir_sign := 1.0 if survivor_facing_dir_x >= 0.0 else -1.0
			flashlight_pivot.position = survivor_pos + Vector3(dir_sign * 0.22, 0.96, 0.04)
			flashlight_pivot.rotation.y = -PI * 0.5 if dir_sign > 0.0 else PI * 0.5

	# 3. Tick Peek Timers
	var expired_peeks: Array[String] = []
	for prid in peek_timers.keys():
		var rem := float(peek_timers[prid]) - delta
		if rem <= 0.0:
			expired_peeks.append(str(prid))
		else:
			peek_timers[prid] = rem
	for e in expired_peeks:
		peek_timers.erase(e)
	if peek_timers.is_empty():
		_active_peek_room_id = ""
		if peek_vision_cone_pivot != null:
			peek_vision_cone_pivot.visible = false
	elif peek_vision_cone_pivot != null and _active_peek_room_id != "" and peek_timers.has(_active_peek_room_id):
		var rem_p := float(peek_timers[_active_peek_room_id])
		var fade := clampf(rem_p / 0.55, 0.0, 1.0)
		peek_vision_cone_mat.albedo_color = Color(0.96, 0.84, 0.58, 0.15 * fade)

	# 4. Update Room Line-of-Sight & Fog of War Shroud Alphas
	for rid in visible_rooms.keys():
		visible_rooms[rid] = (str(rid) == "room_yard")

	if survivor_room_id != "":
		explored_rooms[survivor_room_id] = true
		visible_rooms[survivor_room_id] = true

		if nav != null and nav.regions.has(survivor_room_id):
			var s_reg: Dictionary = nav.regions[survivor_room_id]
			var s_fl := int(s_reg["floor"])
			var max_sight := get_effective_survivor_sight_range()
			var dir_sign := 1.0 if survivor_facing_dir_x >= 0.0 else -1.0
			var beam_on := flashlight_available and flashlight_on and (not is_hidden)

			for rid2_raw in nav.regions.keys():
				var rid2 := str(rid2_raw)
				if rid2 == survivor_room_id:
					continue
				var r2: Dictionary = nav.regions[rid2]
				if int(r2["floor"]) != s_fl:
					continue
				var r2_center := Vector3((float(r2["min_x"]) + float(r2["max_x"])) * 0.5, float(r2["floor_y"]), float(r2["walk_z"]))
				var dx := r2_center.x - survivor_pos.x
				var eff_range := max_sight
				if beam_on and (dx * dir_sign) < -0.5:
					eff_range = 3.6
				if absf(dx) <= eff_range and bool(nav.has_unobstructed_same_floor_los(survivor_pos, r2_center, s_fl)):
					explored_rooms[rid2] = true
					visible_rooms[rid2] = true

	for prid in peek_timers.keys():
		visible_rooms[str(prid)] = true
		explored_rooms[str(prid)] = true

	# 5. Step Flickering Emergency Amber Ceiling Lamps (only active inside explored/currently visible rooms!)
	for al in emergency_amber_lights:
		var arid := str(al["room_id"])
		var rvis: bool = bool(visible_rooms.get(arid, false))
		var omni: OmniLight3D = al["light"]
		var hmi: MeshInstance3D = al["halo_mesh"]
		var hmat: StandardMaterial3D = al["halo_mat"]
		omni.visible = rvis
		hmi.visible = rvis
		if rvis:
			var ph := float(al["phase"])
			var wave := 0.88 + 0.09 * sin(_flicker_clock * 7.4 + ph) + 0.06 * sin(_flicker_clock * 19.3 + ph * 2.2)
			if sin(_flicker_clock * 3.1 + ph) > 0.945:
				wave *= 0.40
			var time_mult := 1.28 if is_night_hour else 0.72
			omni.light_energy = float(al["base_energy"]) * time_mult * wave
			hmat.albedo_color = Color(1.0, 0.55, 0.18, clampf(0.14 * time_mult * wave, 0.04, 0.24))

	var blend_w := clampf(delta * 8.5, 0.05, 1.0)
	var beam_lit := flashlight_available and flashlight_on and (not is_hidden)
	var shaft_alpha := 0.0 if is_night_hour else (0.08 if (h < 7.5 or h >= 16.5) else 0.12)
	var shaft_col := Color(0.95, 0.88, 0.76, shaft_alpha) if (h < 7.5 or h >= 16.5) else Color(0.90, 0.95, 1.0, shaft_alpha)

	for rid_raw in fog_shrouds.keys():
		var rid := str(rid_raw)
		var rec: Dictionary = fog_shrouds[rid]
		var is_vis := bool(visible_rooms.get(rid, false))
		var target_a := 0.95
		if is_vis:
			var is_peek_only := (rid != survivor_room_id) and peek_timers.has(rid)
			if is_peek_only:
				target_a = 0.24
			elif beam_lit:
				target_a = 0.02 if rid == survivor_room_id else 0.12
			elif is_night_hour:
				target_a = 0.48
			elif bool(rec["is_dark_room"]):
				target_a = 0.16
			else:
				target_a = 0.0
		elif bool(explored_rooms.get(rid, false)):
			target_a = 0.70 if is_night_hour else 0.52

		var next_a := lerpf(float(rec["alpha"]), target_a, blend_w)
		rec["alpha"] = next_a
		if bool(rec.get("is_shader", false)):
			var fsh_mat: ShaderMaterial = rec["mat"]
			fsh_mat.set_shader_parameter("fog_color", Color(0.012, 0.015, 0.021, next_a))
		else:
			var mat: StandardMaterial3D = rec["mat"]
			var c := mat.albedo_color
			c.a = next_a
			mat.albedo_color = c
		var mi: MeshInstance3D = rec["mesh"]
		mi.visible = (next_a > 0.012)

		if window_shafts.has(rid):
			var ws: Dictionary = window_shafts[rid]
			var ws_mesh: MeshInstance3D = ws["mesh"]
			var ws_mat: StandardMaterial3D = ws["mat"]
			var show_shaft := (not is_night_hour) and is_vis and next_a < 0.45
			ws_mesh.visible = show_shaft
			if show_shaft:
				ws_mat.albedo_color = shaft_col
