extends Node3D

# V0.8.0 Cinematic "This War of Mine" 2.5D Cutaway Architecture, Weathered Props & Exterior Rain Builder.
# Replicates the dark, grim, heavily atmospheric ruined 2.5D cutaway look (matching output_b767bd_7.jpg)
# while staying strictly < 5,000 triangles (< 4,700 tris across all 6 District archetypes) for locked 60 FPS on Galaxy Z Fold 6:
# - Triplanar grunge concrete/exposed-brick/mold walls, puddle-reflective stained floors & cutaway rust-stained I-beams
# - Dripping ceiling pipes, sagging wire conduits, fallen ceiling panels & overturned furniture/rubble piles
# - Connected diagonal steel stair stringers, dark treads & rusted iron safety railings + open upper-floor balcony railings
# - Jagged shattered window glass shards, driving exterior rain particles, low ground mist & abandoned rusted vehicle silhouettes.

const ItemDB := preload("res://data/item_database.gd")
const WeatheredSurfaceShader := preload("res://shaders/weathered_building_surface.gdshader")
const DioramaLitPlateShader := preload("res://shaders/diorama_lit_plate.gdshader")

const WALK_Z := 0.45
const BASE_FLOOR_Y := 0.24
const FLOOR_HEIGHT := 2.80
const ROOM_WIDTH := 5.20
const YARD_MIN_X := -18.20
const BUILDING_START_X := -10.40

const SCAVENGE_ART_DIR := "res://assets/scavenge_art"
const LOCATIONS_MANIFEST_PATH := "res://assets/scavenge_art/locations_manifest.json"
const SHARED_RAIL_FG_PATH := "res://assets/scavenge_art/shared/scavenge_rail_fg.png"

const TRAM_XANG_BACKDROP_PATH := "res://assets/scavenge_art/tram_xang/gas_station_backdrop.png"
const TRAM_XANG_BUILDING_PATH := "res://assets/scavenge_art/tram_xang/gas_station_building.png"
const TRAM_XANG_NORMAL_PATH := "res://assets/scavenge_art/tram_xang/gas_station_building_normal.png"
const TRAM_XANG_RAIL_FG_PATH := "res://assets/scavenge_art/tram_xang/scavenge_rail_fg.png"

const DIORAMA_SRC_W := 3141.0
const DIORAMA_SRC_H := 1280.0
const DIORAMA_WORLD_W := 26.70
const DIORAMA_WORLD_H := 10.88
const DIORAMA_LEFT_X := -17.00
const DIORAMA_BOT_Y := -1.64
const DIORAMA_CX := DIORAMA_LEFT_X + DIORAMA_WORLD_W * 0.5
const LAYER1_Z := -5.80
const LAYER2_Z := -0.55
const LAYER4_Z := 1.45
const CAM_ELEV_SLOPE := 1.95 / 24.0
const GROUND_BASELINE_Y := 0.0
const RAIL_UV_TOP := 0.792
const RAIL_UV_BOT := 1.000
const RAIL_RIBBON_WORLD_H := 1.38
const RAIL_TOP_SEAT_OVERLAP_M := 0.10

const ALL_SIX_LOCATION_IDS: Array[String] = [
	"gas_station",
	"hospital",
	"apartment",
	"supermarket",
	"police_station",
	"workshop",
]

const CATEGORY_TO_LOCATION_ID: Dictionary = {
	"gas_station": "gas_station",
	"hospital": "hospital",
	"apartments": "apartment",
	"apartment": "apartment",
	"supermarket": "supermarket",
	"police_checkpoint": "police_station",
	"police_station": "police_station",
	"mechanic_yard": "workshop",
	"workshop": "workshop",
}

const LOCATION_KEYWORD_MATCHERS: Dictionary = {
	"gas_station": ["tram_xang", "gas_station", "fuel"],
	"hospital": ["benh_vien", "hospital", "clinic"],
	"apartment": ["chung_cu", "apartment", "tenement"],
	"supermarket": ["sieu_thi", "supermarket", "market"],
	"police_station": ["don_canh_sat", "tram_canh_sat", "police"],
	"workshop": ["xuong_co_khi", "mechanic", "workshop"],
}

static var _mat_cache: Dictionary = {}
static var _discovered_locations_cache: Dictionary = {}

var nav: Node
var city_id: String = ""
var district_id: String = ""
var district_def: Dictionary = {}
var level_bounds: AABB = AABB(Vector3(-18.5, 0.0, -1.2), Vector3(35.0, 9.2, 3.0))
var spawn_pos: Vector3 = Vector3(-14.8, BASE_FLOOR_Y, WALK_Z)
var exit_pos: Vector3 = Vector3(-16.5, BASE_FLOOR_Y, WALK_Z)
var exit_min_x: float = -17.9
var exit_max_x: float = -14.9

var is_diorama_level: bool = false
var active_location_id: String = ""
var active_num_stories: int = 2
var active_lighting_theme: String = "overcast_day"
var active_diorama_left_x: float = DIORAMA_LEFT_X
var active_diorama_bot_y: float = DIORAMA_BOT_Y
var active_diorama_world_w: float = DIORAMA_WORLD_W
var active_diorama_world_h: float = DIORAMA_WORLD_H
var active_diorama_cx: float = DIORAMA_CX
var active_backdrop_rect: Rect2 = Rect2(-24.0, -1.32, 47.0, 17.2)
var active_building_rect: Rect2 = Rect2(-17.0, 0.0, 26.7, 9.32)
var active_rail_left_x: float = -30.0
var active_rail_right_x: float = 22.0
var active_rail_total_width: float = 52.0
var active_rail_tile_count: int = 3
var active_foundation_ground_y: float = GROUND_BASELINE_Y
var active_foundation_bot_ny: float = 0.935
var active_roof_top_ny: float = 0.078
var active_rooftop_proj_y: float = 9.32
var active_rail_proj_top_y: float = 0.10
var active_rail_proj_bottom_y: float = -1.28
var active_backdrop_native_aspect: float = 2.33
var active_has_normal_map: bool = false

var diorama_layer1_backdrop: MeshInstance3D
var diorama_layer1_ground_apron: MeshInstance3D
var diorama_layer2_building: MeshInstance3D
var diorama_layer4_rail_fg: MeshInstance3D
var _diorama_backdrop_mat: StandardMaterial3D
var _diorama_building_mat: ShaderMaterial
var _diorama_rail_fg_mat: StandardMaterial3D
var _rain_bg_particles: CPUParticles3D

var rooms_meta: Dictionary = {}
var props: Dictionary = {}
var door_visuals: Dictionary = {}
var zombie_spawns: Array[Dictionary] = []
var amber_lamp_anchors: Array[Dictionary] = []  # [{pos: Vector3, room_id: String, intensity: float}]
var rain_particles: CPUParticles3D
var total_loot_containers: int = 0


static func discover_all_6_diorama_locations() -> Dictionary:
	if not _discovered_locations_cache.is_empty():
		return _discovered_locations_cache

	var manifest_locs: Dictionary = {}
	if FileAccess.file_exists(LOCATIONS_MANIFEST_PATH):
		var raw_txt := FileAccess.get_file_as_string(LOCATIONS_MANIFEST_PATH)
		var parsed: Variant = JSON.parse_string(raw_txt)
		if typeof(parsed) == TYPE_DICTIONARY:
			manifest_locs = (parsed as Dictionary).get("locations", {})

	var shared_rail := SHARED_RAIL_FG_PATH if ResourceLoader.exists(SHARED_RAIL_FG_PATH) else TRAM_XANG_RAIL_FG_PATH

	for loc_id in ALL_SIX_LOCATION_IDS:
		var bd_path := "%s/%s/backdrop.png" % [SCAVENGE_ART_DIR, loc_id]
		var bl_path := "%s/%s/building.png" % [SCAVENGE_ART_DIR, loc_id]
		var nm_path := "%s/%s/building_normal.png" % [SCAVENGE_ART_DIR, loc_id]
		if loc_id == "gas_station" and not ResourceLoader.exists(bl_path):
			bd_path = TRAM_XANG_BACKDROP_PATH
			bl_path = TRAM_XANG_BUILDING_PATH
			nm_path = TRAM_XANG_NORMAL_PATH
		if ResourceLoader.exists(bd_path) and ResourceLoader.exists(bl_path):
			var m_entry: Dictionary = manifest_locs.get(loc_id, {})
			_discovered_locations_cache[loc_id] = {
				"location_id": loc_id,
				"source_folder": str(m_entry.get("source_folder", loc_id)),
				"backdrop_res": bd_path,
				"building_res": bl_path,
				"normal_res": nm_path if ResourceLoader.exists(nm_path) else "",
				"shared_rail_res": shared_rail,
				"discovered_files": m_entry.get("discovered_files", {}),
				"calibration": m_entry.get("calibration", {}),
				"processed_backdrop_size": m_entry.get("processed_backdrop_size", [2304, 988]),
			}
	return _discovered_locations_cache


static func resolve_location_id_for_district(district: Dictionary) -> String:
	var explicit_id := str(district.get("diorama_location_id", ""))
	if explicit_id != "" and ALL_SIX_LOCATION_IDS.has(explicit_id):
		return explicit_id
	var cat := str(district.get("category", "gas_station")).to_lower()
	if CATEGORY_TO_LOCATION_ID.has(cat):
		return str(CATEGORY_TO_LOCATION_ID[cat])
	for loc_id in LOCATION_KEYWORD_MATCHERS.keys():
		for kw in LOCATION_KEYWORD_MATCHERS[loc_id]:
			if cat.contains(str(kw)):
				return str(loc_id)
	return "gas_station"


static func _get_mat(key: String, col: Color, rough: float = 0.92, unshaded: bool = false, alpha: float = 1.0) -> StandardMaterial3D:
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(col.r, col.g, col.b, alpha)
	m.roughness = rough
	m.metallic = 0.05
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if alpha < 0.995:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_cache[key] = m
	return m


static func _get_weathered_mat(
	key: String,
	mode: int,
	base_col: Color,
	grime_col: Color,
	accent_col: Color,
	grime_str: float = 0.52,
	d_scale: float = 1.85,
	rough: float = 0.90
) -> ShaderMaterial:
	var full_k := "ws080_" + key
	if _mat_cache.has(full_k):
		return _mat_cache[full_k]
	var sm := ShaderMaterial.new()
	sm.shader = WeatheredSurfaceShader
	sm.set_shader_parameter("base_color", base_col)
	sm.set_shader_parameter("grime_color", grime_col)
	sm.set_shader_parameter("accent_color", accent_col)
	sm.set_shader_parameter("surface_mode", mode)
	sm.set_shader_parameter("detail_scale", d_scale)
	sm.set_shader_parameter("grime_strength", grime_str)
	sm.set_shader_parameter("roughness_base", rough)
	sm.set_shader_parameter("metallic_base", 0.30 if mode == 3 else 0.04)
	_mat_cache[full_k] = sm
	return sm


func build_district_level(
	district: Dictionary,
	nav_graph: Node,
	rng: RandomNumberGenerator
) -> Dictionary:
	for c in get_children():
		remove_child(c)
		c.free()
	rooms_meta.clear()
	props.clear()
	door_visuals.clear()
	zombie_spawns.clear()
	amber_lamp_anchors.clear()
	rain_particles = null
	_rain_bg_particles = null
	diorama_layer1_backdrop = null
	diorama_layer1_ground_apron = null
	diorama_layer2_building = null
	diorama_layer4_rail_fg = null
	is_diorama_level = false
	active_location_id = ""
	active_has_normal_map = false
	total_loot_containers = 0

	district_def = district.duplicate(true)
	city_id = str(district.get("city_id", "starting_siding"))
	district_id = str(district.get("id", "district"))
	nav = nav_graph
	nav.clear_graph()

	var discovered := discover_all_6_diorama_locations()
	var loc_id := resolve_location_id_for_district(district)
	if discovered.has(loc_id):
		return _build_multi_location_diorama(loc_id, discovered[loc_id], rng)

	var cat := str(district.get("category", "apartments"))
	var palette := _get_category_palette(cat)
	var num_floors := 2 if cat in ["gas_station", "supermarket"] else 3
	var rooms_per_floor := 4 if cat in ["gas_station", "hospital"] else 5
	var bldg_w := float(rooms_per_floor) * ROOM_WIDTH
	var bldg_end_x := BUILDING_START_X + bldg_w
	var bldg_cx := (BUILDING_START_X + bldg_end_x) * 0.5
	var top_roof_y := BASE_FLOOR_Y + float(num_floors) * FLOOR_HEIGHT

	level_bounds = AABB(
		Vector3(YARD_MIN_X - 0.6, 0.0, -1.0),
		Vector3((bldg_end_x + 1.4) - (YARD_MIN_X - 0.6), top_roof_y + 0.9, 2.8)
	)

	# 1. Exterior Yard, Abandoned Rusted Vehicles, Driving Rain & Mist + Physical Exit Zone
	_build_exterior_yard_and_rain(bldg_end_x, top_roof_y, palette, cat)

	# 2. Batched Floor-Wide Slabs, Cutaway Rust-Stained Steel I-Beams, Ceiling Pipes & Rooms
	var room_titles := _get_category_room_titles(cat)
	for fl in range(num_floors):
		var fy := BASE_FLOOR_Y + float(fl) * FLOOR_HEIGHT
		_add_box(self, Vector3(bldg_w, 0.20, 2.28), Vector3(bldg_cx, fy - 0.12, 0.55), palette["slab"])
		_add_box(self, Vector3(bldg_w - 0.16, 0.035, 2.14), Vector3(bldg_cx, fy - 0.012, 0.54), palette["floor"])
		_add_box(self, Vector3(bldg_w + 0.08, 0.15, 0.12), Vector3(bldg_cx, fy - 0.11, 1.68), palette["metal"])
		_add_box(self, Vector3(bldg_w - 0.20, 0.11, 0.04), Vector3(bldg_cx, fy + 0.055, -0.33), palette["trim"])
		_add_box(self, Vector3(bldg_w - 0.60, 0.055, 0.055), Vector3(bldg_cx, fy + FLOOR_HEIGHT - 0.26, 0.22), palette["metal"])

		for r_i in range(rooms_per_floor):
			var rx0 := BUILDING_START_X + float(r_i) * ROOM_WIDTH
			var rx1 := rx0 + ROOM_WIDTH
			var rid := "room_f%d_r%d" % [fl, r_i]
			var is_inner_dark := bool(district.get("dark_interior", false)) and (r_i >= 1 and r_i <= rooms_per_floor - 2)
			var has_win := (r_i == 0 or r_i == rooms_per_floor - 1 or (fl >= 1 and r_i % 2 == 0)) and not (fl == 0 and cat == "police_checkpoint" and r_i >= 2)
			var title_idx := (fl * rooms_per_floor + r_i) % room_titles.size()
			var tpair: Array = room_titles[title_idx]
			var rdef := {
				"id": rid,
				"floor": fl,
				"min_x": rx0 + 0.16,
				"max_x": rx1 - 0.16,
				"raw_x0": rx0,
				"raw_x1": rx1,
				"floor_y": fy,
				"ceiling_y": fy + FLOOR_HEIGHT - 0.16,
				"walk_z": WALK_Z,
				"surface": "metal_loco" if cat in ["mechanic_yard", "police_checkpoint"] else "wood_living",
				"is_exterior": false,
				"is_dark_room": is_inner_dark or (not has_win),
				"has_window": has_win,
				"name_vi": str(tpair[0]),
				"name_en": str(tpair[1]),
			}
			nav.register_room(rdef)
			rooms_meta[rid] = rdef
			_build_room_shell(rdef, palette, r_i == rooms_per_floor - 1, fl, r_i, cat)

	amber_lamp_anchors.append({
		"room_id": "room_f0_r0",
		"pos": Vector3(BUILDING_START_X + ROOM_WIDTH * 0.45, BASE_FLOOR_Y + FLOOR_HEIGHT - 0.34, 0.42),
		"intensity": 1.35,
	})
	var up_fl := mini(1, num_floors - 1)
	var up_col := mini(2, rooms_per_floor - 1)
	amber_lamp_anchors.append({
		"room_id": "room_f%d_r%d" % [up_fl, up_col],
		"pos": Vector3(BUILDING_START_X + (float(up_col) + 0.5) * ROOM_WIDTH, BASE_FLOOR_Y + float(up_fl + 1) * FLOOR_HEIGHT - 0.34, 0.42),
		"intensity": 1.15,
	})
	for al in amber_lamp_anchors:
		var lp: Vector3 = al["pos"]
		_add_box(self, Vector3(0.03, 0.18, 0.03), lp + Vector3(0.0, 0.10, 0.0), palette["metal"])
		_add_box(self, Vector3(0.24, 0.09, 0.14), lp, _get_mat("amber_bulb_fixture", Color(0.96, 0.62, 0.22), 0.35, true))

	var rem_locks := maxi(1, int(district.get("locked_containers", 1)))
	var door_locks_budget := mini(rem_locks, 2)
	var entry_did := "door_entry"
	nav.register_door(entry_did, "room_yard", "room_f0_r0", 0, BUILDING_START_X, BASE_FLOOR_Y, "closed")
	_build_door_assembly(entry_did, BUILDING_START_X, BASE_FLOOR_Y, "closed", palette)

	for fl in range(num_floors):
		var fy := BASE_FLOOR_Y + float(fl) * FLOOR_HEIGHT
		for r_i in range(rooms_per_floor - 1):
			var left_rid := "room_f%d_r%d" % [fl, r_i]
			var right_rid := "room_f%d_r%d" % [fl, r_i + 1]
			var dx := BUILDING_START_X + float(r_i + 1) * ROOM_WIDTH
			var did := "door_f%d_%d" % [fl, r_i]
			var st := "closed"
			if r_i == rooms_per_floor - 2 and fl == num_floors - 1 and door_locks_budget > 0:
				st = "locked"
				door_locks_budget -= 1
			elif fl == 0 and r_i == rooms_per_floor - 2 and door_locks_budget > 0:
				st = "locked"
				door_locks_budget -= 1
			elif fl == 1 and r_i == 1 and rooms_per_floor >= 4:
				st = "rubble"
			elif (fl + r_i) % 3 == 1:
				st = "open"
			nav.register_door(did, left_rid, right_rid, fl, dx, fy, st)
			_build_door_assembly(did, dx, fy, st, palette)

	for fl in range(num_floors - 1):
		var fy0 := BASE_FLOOR_Y + float(fl) * FLOOR_HEIGHT
		var fy1 := BASE_FLOOR_Y + float(fl + 1) * FLOOR_HEIGHT
		var st_col := 1 if (fl % 2 == 0) else 2
		st_col = mini(st_col, rooms_per_floor - 2)
		var low_rid := "room_f%d_r%d" % [fl, st_col]
		var up_rid := "room_f%d_r%d" % [fl + 1, st_col]
		var rx0 := BUILDING_START_X + float(st_col) * ROOM_WIDTH
		var bot_pt := Vector3(rx0 + 1.05, fy0, WALK_Z - 0.08)
		var top_pt := Vector3(rx0 + ROOM_WIDTH - 1.05, fy1, WALK_Z - 0.08)
		nav.register_stair("stair_f%d" % fl, low_rid, up_rid, bot_pt, top_pt, "stair")
		_build_connected_staircase_mesh(bot_pt, top_pt, palette)
		_build_upper_balcony_railing(rx0 + 0.35, rx0 + ROOM_WIDTH - 1.15, fy1, palette)

		var lad_col := rooms_per_floor - 1
		if lad_col != st_col:
			var l_low := "room_f%d_r%d" % [fl, lad_col]
			var l_up := "room_f%d_r%d" % [fl + 1, lad_col]
			var lx := BUILDING_START_X + float(lad_col) * ROOM_WIDTH + ROOM_WIDTH * 0.74
			var lbot := Vector3(lx, fy0, WALK_Z - 0.12)
			var ltop := Vector3(lx + 0.14, fy1, WALK_Z - 0.12)
			nav.register_stair("ladder_f%d" % fl, l_low, l_up, lbot, ltop, "ladder")
			_build_ladder_mesh(lbot, ltop, palette)
			_build_upper_balcony_railing(lx - 1.25, lx - 0.25, fy1, palette)

	_populate_hiding_spots_and_loot(num_floors, rooms_per_floor, cat, palette, rng)
	_plan_zombie_spawns(num_floors, rooms_per_floor, rng)

	return {
		"bounds": level_bounds,
		"spawn_pos": spawn_pos,
		"exit_pos": exit_pos,
		"num_floors": num_floors,
		"rooms_per_floor": rooms_per_floor,
		"total_loot_containers": total_loot_containers,
	}


func _nx_to_world_x(nx: float) -> float:
	return active_diorama_left_x + nx * active_diorama_world_w


func _ny_to_plate_y(ny: float) -> float:
	return active_diorama_bot_y + (1.0 - ny) * active_diorama_world_h


func _ny_to_proj_y(ny: float) -> float:
	return _ny_to_plate_y(ny) - LAYER2_Z * CAM_ELEV_SLOPE


func _ny_to_walk_y(ny: float) -> float:
	return _ny_to_plate_y(ny) + (WALK_Z - LAYER2_Z) * CAM_ELEV_SLOPE


func _diorama_px_to_x(px: float) -> float:
	return _nx_to_world_x(px / DIORAMA_SRC_W)


func _diorama_py_to_plate_y(py: float) -> float:
	return _ny_to_plate_y(py / DIORAMA_SRC_H)


func _diorama_py_to_walk_y(py: float) -> float:
	return _ny_to_walk_y(py / DIORAMA_SRC_H)


func step_diorama_parallax(camera_pan_x: float, is_night: bool = false) -> void:
	if not is_diorama_level:
		return
	var dark_theme := is_night or (active_lighting_theme == "dark_night")
	if diorama_layer1_backdrop != null:
		# 0.30x subtle horizontal camera parallax on Layer 1 rainy ruined city backdrop
		diorama_layer1_backdrop.position.x = active_diorama_cx + (camera_pan_x - active_diorama_cx) * 0.30
		if diorama_layer1_ground_apron != null:
			diorama_layer1_ground_apron.position.x = diorama_layer1_backdrop.position.x
	if _diorama_backdrop_mat != null:
		_diorama_backdrop_mat.albedo_color = Color(0.28, 0.34, 0.44, 1.0) if dark_theme else Color(0.86, 0.89, 0.92, 1.0)
	if _diorama_rail_fg_mat != null:
		_diorama_rail_fg_mat.albedo_color = Color(0.44, 0.47, 0.52, 1.0) if dark_theme else Color(0.82, 0.85, 0.88, 1.0)
	if _diorama_building_mat != null:
		# Pillar 3: Low unlit ambient (<= 0.10 day, <= 0.03 night) for rich TWOM horror contrast!
		_diorama_building_mat.set_shader_parameter("ambient_self_lift", 0.022 if is_night else 0.068)


func _create_tiled_rail_foreground_mesh(
	total_width: float,
	rail_height: float,
	single_tile_width: float,
	uv_top: float = RAIL_UV_TOP,
	uv_bot: float = RAIL_UV_BOT
) -> ArrayMesh:
	var tiles := maxi(2, int(ceil(total_width / maxf(4.0, single_tile_width))))
	active_rail_tile_count = tiles
	var tile_w := total_width / float(tiles)
	var half_total := total_width * 0.5
	var half_h := rail_height * 0.5

	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()

	for ti in range(tiles):
		var x0 := -half_total + float(ti) * tile_w
		var x1 := x0 + tile_w
		var base_vi := ti * 4
		verts.append(Vector3(x0, -half_h, 0.0))
		verts.append(Vector3(x1, -half_h, 0.0))
		verts.append(Vector3(x1, half_h, 0.0))
		verts.append(Vector3(x0, half_h, 0.0))
		for _n in range(4):
			norms.append(Vector3(0.0, 0.0, 1.0))
		uvs.append(Vector2(0.0, uv_bot))
		uvs.append(Vector2(1.0, uv_bot))
		uvs.append(Vector2(1.0, uv_top))
		uvs.append(Vector2(0.0, uv_top))
		indices.append_array([base_vi + 0, base_vi + 1, base_vi + 2, base_vi + 0, base_vi + 2, base_vi + 3])

	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = indices
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return am


func _get_location_diorama_blueprint(location_id: String) -> Dictionary:
	match location_id:
		"hospital":
			return {
				"stories": 4,
				"theme": "overcast_rain",
				"rain": true,
				"world_w": 25.40,
				"world_h": 14.28,
				"left_x": -16.40,
				"foundation_bot_ny": 0.8810,
				"roof_top_ny": 0.0926,
				"backdrop_w": 46.20,
				"backdrop_h": 19.60,
				"backdrop_aspect": 16.0 / 9.0,
				"exit_nx": 0.06,
				"exit_max_nx": 0.095,
				"spawn_nx": 0.195,
				"has_fuel_pump": false,
				"rooms": [
					{"id": "room_yard", "fl": 0, "nx0": 0.020, "nx1": 0.282, "ny_fl": 0.875, "ny_cl": 0.620, "ext": true, "dark": false, "win": true, "vi": "Sân xe cứu thương & Cổng cấp cứu", "en": "Ambulance Court & Emergency Entry"},
					{"id": "room_f0_r0", "fl": 0, "nx0": 0.284, "nx1": 0.412, "ny_fl": 0.875, "ny_cl": 0.720, "ext": false, "dark": false, "win": true, "vi": "Quầy tiếp nhận cấp cứu", "en": "Emergency Reception"},
					{"id": "room_f0_r1", "fl": 0, "nx0": 0.412, "nx1": 0.514, "ny_fl": 0.875, "ny_cl": 0.720, "ext": false, "dark": true, "win": false, "vi": "Phòng sơ cứu phân loại", "en": "Triage Exam Bay"},
					{"id": "room_f0_r2", "fl": 0, "nx0": 0.514, "nx1": 0.640, "ny_fl": 0.875, "ny_cl": 0.720, "ext": false, "dark": true, "win": false, "vi": "Trạm trực điều dưỡng", "en": "Nurses' Station"},
					{"id": "room_f0_r3", "fl": 0, "nx0": 0.640, "nx1": 0.778, "ny_fl": 0.875, "ny_cl": 0.720, "ext": false, "dark": true, "win": false, "vi": "Sảnh cầu thang tầng 1", "en": "Ground Stairwell"},
					{"id": "room_f0_r4", "fl": 0, "nx0": 0.778, "nx1": 0.946, "ny_fl": 0.875, "ny_cl": 0.720, "ext": false, "dark": true, "win": true, "vi": "Kho băng gạc vô trùng", "en": "Sterile Supply Room"},
					{"id": "room_f1_r0", "fl": 1, "nx0": 0.284, "nx1": 0.412, "ny_fl": 0.700, "ny_cl": 0.546, "ext": false, "dark": false, "win": true, "vi": "Buồng chấn thương Tây", "en": "West Trauma Ward"},
					{"id": "room_f1_r1", "fl": 1, "nx0": 0.412, "nx1": 0.640, "ny_fl": 0.700, "ny_cl": 0.546, "ext": false, "dark": true, "win": false, "vi": "Phòng bệnh nội trú", "en": "Inpatient Bed Ward"},
					{"id": "room_f1_r2", "fl": 1, "nx0": 0.640, "nx1": 0.778, "ny_fl": 0.700, "ny_cl": 0.546, "ext": false, "dark": true, "win": false, "vi": "Sảnh cầu thang tầng 2", "en": "2F Stairwell"},
					{"id": "room_f1_r3", "fl": 1, "nx0": 0.778, "nx1": 0.946, "ny_fl": 0.700, "ny_cl": 0.546, "ext": false, "dark": false, "win": true, "vi": "Phòng hồi sức cấp cứu", "en": "ICU Recovery Ward"},
					{"id": "room_f2_r0", "fl": 2, "nx0": 0.404, "nx1": 0.520, "ny_fl": 0.525, "ny_cl": 0.372, "ext": false, "dark": false, "win": true, "vi": "Phòng phẫu thuật", "en": "Surgical Theatre"},
					{"id": "room_f2_r1", "fl": 2, "nx0": 0.520, "nx1": 0.640, "ny_fl": 0.525, "ny_cl": 0.372, "ext": false, "dark": true, "win": false, "vi": "Phòng xét nghiệm", "en": "Pathology Lab"},
					{"id": "room_f2_r2", "fl": 2, "nx0": 0.640, "nx1": 0.778, "ny_fl": 0.525, "ny_cl": 0.372, "ext": false, "dark": true, "win": false, "vi": "Sảnh cầu thang tầng 3", "en": "3F Stairwell"},
					{"id": "room_f2_r3", "fl": 2, "nx0": 0.778, "nx1": 0.946, "ny_fl": 0.525, "ny_cl": 0.372, "ext": false, "dark": true, "win": true, "vi": "Kho dược kháng sinh khóa", "en": "Locked Pharmacy Dispensary"},
					{"id": "room_f3_r0", "fl": 3, "nx0": 0.404, "nx1": 0.520, "ny_fl": 0.352, "ny_cl": 0.208, "ext": false, "dark": false, "win": true, "vi": "Khu cách ly tầng 4", "en": "4F Isolation Ward"},
					{"id": "room_f3_r1", "fl": 3, "nx0": 0.520, "nx1": 0.640, "ny_fl": 0.352, "ny_cl": 0.208, "ext": false, "dark": true, "win": false, "vi": "Phòng hồ sơ bác sĩ", "en": "Chief Doctor's Office"},
					{"id": "room_f3_r2", "fl": 3, "nx0": 0.640, "nx1": 0.778, "ny_fl": 0.352, "ny_cl": 0.208, "ext": false, "dark": true, "win": false, "vi": "Sảnh cầu thang tầng 4", "en": "4F Top Stairwell"},
					{"id": "room_f3_r3", "fl": 3, "nx0": 0.778, "nx1": 0.946, "ny_fl": 0.352, "ny_cl": 0.208, "ext": false, "dark": true, "win": true, "vi": "Kho thuốc đặc trị niêm phong", "en": "Quarantine Medicine Vault"},
				],
				"doors": [
					{"id": "door_entry", "ra": "room_yard", "rb": "room_f0_r0", "fl": 0, "nx": 0.284, "ny": 0.875, "st": "closed"},
					{"id": "door_f0_0", "ra": "room_f0_r0", "rb": "room_f0_r1", "fl": 0, "nx": 0.412, "ny": 0.875, "st": "closed"},
					{"id": "door_f0_1", "ra": "room_f0_r1", "rb": "room_f0_r2", "fl": 0, "nx": 0.514, "ny": 0.875, "st": "open"},
					{"id": "door_f0_2", "ra": "room_f0_r2", "rb": "room_f0_r3", "fl": 0, "nx": 0.640, "ny": 0.875, "st": "closed"},
					{"id": "door_f0_3", "ra": "room_f0_r3", "rb": "room_f0_r4", "fl": 0, "nx": 0.778, "ny": 0.875, "st": "closed"},
					{"id": "door_f1_0", "ra": "room_f1_r0", "rb": "room_f1_r1", "fl": 1, "nx": 0.412, "ny": 0.700, "st": "closed"},
					{"id": "door_f1_1", "ra": "room_f1_r1", "rb": "room_f1_r2", "fl": 1, "nx": 0.640, "ny": 0.700, "st": "closed"},
					{"id": "door_f1_2", "ra": "room_f1_r2", "rb": "room_f1_r3", "fl": 1, "nx": 0.778, "ny": 0.700, "st": "closed"},
					{"id": "door_f2_0", "ra": "room_f2_r0", "rb": "room_f2_r1", "fl": 2, "nx": 0.520, "ny": 0.525, "st": "closed"},
					{"id": "door_f2_1", "ra": "room_f2_r1", "rb": "room_f2_r2", "fl": 2, "nx": 0.640, "ny": 0.525, "st": "closed"},
					{"id": "door_f2_2", "ra": "room_f2_r2", "rb": "room_f2_r3", "fl": 2, "nx": 0.778, "ny": 0.525, "st": "locked"},
					{"id": "door_f3_0", "ra": "room_f3_r0", "rb": "room_f3_r1", "fl": 3, "nx": 0.520, "ny": 0.352, "st": "closed"},
					{"id": "door_f3_1", "ra": "room_f3_r1", "rb": "room_f3_r2", "fl": 3, "nx": 0.640, "ny": 0.352, "st": "closed"},
					{"id": "door_f3_2", "ra": "room_f3_r2", "rb": "room_f3_r3", "fl": 3, "nx": 0.778, "ny": 0.352, "st": "locked"},
				],
				"stairs": [
					{"id": "stair_f0", "low": "room_f0_r3", "up": "room_f1_r2", "nx_bot": 0.658, "ny_bot": 0.875, "nx_top": 0.755, "ny_top": 0.700, "kind": "stair"},
					{"id": "stair_f1", "low": "room_f1_r2", "up": "room_f2_r2", "nx_bot": 0.658, "ny_bot": 0.700, "nx_top": 0.755, "ny_top": 0.525, "kind": "stair"},
					{"id": "stair_f2", "low": "room_f2_r2", "up": "room_f3_r2", "nx_bot": 0.658, "ny_bot": 0.525, "nx_top": 0.755, "ny_top": 0.352, "kind": "stair"},
				],
				"hides": [
					{"id": "prop_hide_0", "rid": "room_f0_r3", "fl": 0, "nx": 0.705},
					{"id": "prop_hide_1", "rid": "room_f1_r1", "fl": 1, "nx": 0.525},
					{"id": "prop_hide_2", "rid": "room_f2_r2", "fl": 2, "nx": 0.705},
				],
				"loots": [
					{"id": "prop_loot_0", "rid": "room_f0_r0", "fl": 0, "nx": 0.350, "icon": "medical", "name_key": "SCAV_PROP_MED_CABINET", "lock": false, "dy": 0.92},
					{"id": "prop_loot_1", "rid": "room_f0_r2", "fl": 0, "nx": 0.575, "icon": "medical", "name_key": "SCAV_PROP_MED_CABINET", "lock": false, "dy": 0.96},
					{"id": "prop_loot_2", "rid": "room_f0_r4", "fl": 0, "nx": 0.875, "icon": "storage", "name_key": "SCAV_PROP_CABINET", "lock": false, "dy": 1.05},
					{"id": "prop_loot_3", "rid": "room_f1_r1", "fl": 1, "nx": 0.485, "icon": "medical", "name_key": "SCAV_PROP_MED_CABINET", "lock": false, "dy": 0.92},
					{"id": "prop_loot_4", "rid": "room_f2_r0", "fl": 2, "nx": 0.460, "icon": "medical", "name_key": "SCAV_PROP_MED_CABINET", "lock": false, "dy": 0.96},
					{"id": "prop_loot_5", "rid": "room_f2_r3", "fl": 2, "nx": 0.880, "icon": "medical", "name_key": "SCAV_PROP_MED_CABINET", "lock": true, "dy": 0.98},
					{"id": "prop_loot_6", "rid": "room_f3_r3", "fl": 3, "nx": 0.885, "icon": "medical", "name_key": "SCAV_PROP_MED_CABINET", "lock": true, "dy": 0.96},
				],
				"lamps": [
					{"room_id": "room_f0_r0", "nx": 0.348, "ny": 0.742, "intensity": 1.55},
					{"room_id": "room_f1_r2", "nx": 0.710, "ny": 0.568, "intensity": 1.25},
					{"room_id": "room_f2_r1", "nx": 0.580, "ny": 0.392, "intensity": 1.20},
				],
				"zombie_rooms": ["room_f0_r2", "room_f1_r1", "room_f2_r1", "room_f3_r1", "room_f1_r3"],
				"theme_loot": [
					{"id": "field_medkit", "min": 1, "max": 2, "weight": 34},
					{"id": "surgical_alcohol", "min": 1, "max": 2, "weight": 26},
					{"id": "painkillers", "min": 1, "max": 2, "weight": 24},
					{"id": "clean_water_bottle", "min": 1, "max": 2, "weight": 16},
				],
			}
		"apartment":
			return {
				"stories": 4,
				"theme": "overcast_rain",
				"rain": true,
				"world_w": 30.50,
				"world_h": 13.08,
				"left_x": -18.20,
				"foundation_bot_ny": 0.9720,
				"roof_top_ny": 0.0668,
				"backdrop_w": 48.60,
				"backdrop_h": 18.80,
				"backdrop_aspect": 2304.0 / 988.0,
				"exit_nx": 0.038,
				"exit_max_nx": 0.068,
				"spawn_nx": 0.098,
				"has_fuel_pump": false,
				"rooms": [
					{"id": "room_yard", "fl": 0, "nx0": 0.012, "nx1": 0.130, "ny_fl": 0.908, "ny_cl": 0.680, "ext": true, "dark": false, "win": true, "vi": "Sân hiên khu chung cư", "en": "Tenement Forecourt"},
					{"id": "room_f0_r0", "fl": 0, "nx0": 0.132, "nx1": 0.285, "ny_fl": 0.908, "ny_cl": 0.738, "ext": false, "dark": false, "win": true, "vi": "Sảnh hộp thư tầng trệt", "en": "Ground Mailroom"},
					{"id": "room_f0_r1", "fl": 0, "nx0": 0.285, "nx1": 0.535, "ny_fl": 0.908, "ny_cl": 0.738, "ext": false, "dark": true, "win": false, "vi": "Căn hộ bếp tầng 1", "en": "Ground Kitchen Flat"},
					{"id": "room_f0_r2", "fl": 0, "nx0": 0.535, "nx1": 0.625, "ny_fl": 0.908, "ny_cl": 0.738, "ext": false, "dark": true, "win": false, "vi": "Kho thực phẩm khô", "en": "Resident Pantry"},
					{"id": "room_f0_r3", "fl": 0, "nx0": 0.625, "nx1": 0.775, "ny_fl": 0.908, "ny_cl": 0.738, "ext": false, "dark": true, "win": false, "vi": "Buồng thang bộ tầng 1", "en": "Ground Stairwell"},
					{"id": "room_f0_r4", "fl": 0, "nx0": 0.775, "nx1": 0.922, "ny_fl": 0.908, "ny_cl": 0.738, "ext": false, "dark": false, "win": true, "vi": "Căn hộ góc Đông tầng 1", "en": "East Ground Flat"},
					{"id": "room_f1_r0", "fl": 1, "nx0": 0.132, "nx1": 0.285, "ny_fl": 0.712, "ny_cl": 0.542, "ext": false, "dark": false, "win": true, "vi": "Phòng ngủ Tây tầng 2", "en": "2F West Bedroom"},
					{"id": "room_f1_r1", "fl": 1, "nx0": 0.285, "nx1": 0.435, "ny_fl": 0.712, "ny_cl": 0.542, "ext": false, "dark": true, "win": false, "vi": "Phòng khách tầng 2", "en": "2F Living Room"},
					{"id": "room_f1_r2", "fl": 1, "nx0": 0.435, "nx1": 0.625, "ny_fl": 0.712, "ny_cl": 0.542, "ext": false, "dark": true, "win": false, "vi": "Phòng ăn gia đình tầng 2", "en": "2F Dining Room"},
					{"id": "room_f1_r3", "fl": 1, "nx0": 0.625, "nx1": 0.775, "ny_fl": 0.712, "ny_cl": 0.542, "ext": false, "dark": true, "win": false, "vi": "Buồng thang bộ tầng 2", "en": "2F Stairwell"},
					{"id": "room_f1_r4", "fl": 1, "nx0": 0.775, "nx1": 0.922, "ny_fl": 0.712, "ny_cl": 0.542, "ext": false, "dark": false, "win": true, "vi": "Phòng tủ áo ấm tầng 2", "en": "2F Wardrobe Flat"},
					{"id": "room_f2_r0", "fl": 2, "nx0": 0.132, "nx1": 0.285, "ny_fl": 0.518, "ny_cl": 0.350, "ext": false, "dark": false, "win": true, "vi": "Căn hộ sập trần tầng 3", "en": "3F Crumbled Flat"},
					{"id": "room_f2_r1", "fl": 2, "nx0": 0.285, "nx1": 0.535, "ny_fl": 0.518, "ny_cl": 0.350, "ext": false, "dark": true, "win": false, "vi": "Bếp chung cư tầng 3", "en": "3F Kitchenette"},
					{"id": "room_f2_r2", "fl": 2, "nx0": 0.535, "nx1": 0.625, "ny_fl": 0.518, "ny_cl": 0.350, "ext": false, "dark": true, "win": false, "vi": "Hành lang chứa gỗ tầng 3", "en": "3F Timber Closet"},
					{"id": "room_f2_r3", "fl": 2, "nx0": 0.625, "nx1": 0.775, "ny_fl": 0.518, "ny_cl": 0.350, "ext": false, "dark": true, "win": false, "vi": "Buồng thang bộ tầng 3", "en": "3F Stairwell"},
					{"id": "room_f2_r4", "fl": 2, "nx0": 0.775, "nx1": 0.922, "ny_fl": 0.518, "ny_cl": 0.350, "ext": false, "dark": false, "win": true, "vi": "Phòng ngủ Đông tầng 3", "en": "3F East Bedroom"},
					{"id": "room_f3_r0", "fl": 3, "nx0": 0.132, "nx1": 0.435, "ny_fl": 0.326, "ny_cl": 0.158, "ext": false, "dark": false, "win": true, "vi": "Tầng áp mái sạt lở", "en": "4F Collapsed Attic"},
					{"id": "room_f3_r1", "fl": 3, "nx0": 0.435, "nx1": 0.625, "ny_fl": 0.326, "ny_cl": 0.158, "ext": false, "dark": true, "win": false, "vi": "Kho dự trữ tầng 4", "en": "4F Ration Cache"},
					{"id": "room_f3_r2", "fl": 3, "nx0": 0.625, "nx1": 0.775, "ny_fl": 0.326, "ny_cl": 0.158, "ext": false, "dark": true, "win": false, "vi": "Đỉnh thang bộ tầng 4", "en": "4F Top Stairwell"},
					{"id": "room_f3_r3", "fl": 3, "nx0": 0.775, "nx1": 0.922, "ny_fl": 0.326, "ny_cl": 0.158, "ext": false, "dark": true, "win": true, "vi": "Căn hộ chắn gỗ khóa kín", "en": "Barricaded Hideout Flat"},
				],
				"doors": [
					{"id": "door_entry", "ra": "room_yard", "rb": "room_f0_r0", "fl": 0, "nx": 0.132, "ny": 0.908, "st": "closed"},
					{"id": "door_f0_0", "ra": "room_f0_r0", "rb": "room_f0_r1", "fl": 0, "nx": 0.285, "ny": 0.908, "st": "closed"},
					{"id": "door_f0_1", "ra": "room_f0_r1", "rb": "room_f0_r2", "fl": 0, "nx": 0.535, "ny": 0.908, "st": "open"},
					{"id": "door_f0_2", "ra": "room_f0_r2", "rb": "room_f0_r3", "fl": 0, "nx": 0.625, "ny": 0.908, "st": "closed"},
					{"id": "door_f0_3", "ra": "room_f0_r3", "rb": "room_f0_r4", "fl": 0, "nx": 0.775, "ny": 0.908, "st": "closed"},
					{"id": "door_f1_0", "ra": "room_f1_r0", "rb": "room_f1_r1", "fl": 1, "nx": 0.285, "ny": 0.712, "st": "closed"},
					{"id": "door_f1_1", "ra": "room_f1_r1", "rb": "room_f1_r2", "fl": 1, "nx": 0.435, "ny": 0.712, "st": "open"},
					{"id": "door_f1_2", "ra": "room_f1_r2", "rb": "room_f1_r3", "fl": 1, "nx": 0.625, "ny": 0.712, "st": "closed"},
					{"id": "door_f1_3", "ra": "room_f1_r3", "rb": "room_f1_r4", "fl": 1, "nx": 0.775, "ny": 0.712, "st": "closed"},
					{"id": "door_f2_0", "ra": "room_f2_r0", "rb": "room_f2_r1", "fl": 2, "nx": 0.285, "ny": 0.518, "st": "closed"},
					{"id": "door_f2_1", "ra": "room_f2_r1", "rb": "room_f2_r2", "fl": 2, "nx": 0.535, "ny": 0.518, "st": "closed"},
					{"id": "door_f2_2", "ra": "room_f2_r2", "rb": "room_f2_r3", "fl": 2, "nx": 0.625, "ny": 0.518, "st": "closed"},
					{"id": "door_f2_3", "ra": "room_f2_r3", "rb": "room_f2_r4", "fl": 2, "nx": 0.775, "ny": 0.518, "st": "closed"},
					{"id": "door_f3_0", "ra": "room_f3_r0", "rb": "room_f3_r1", "fl": 3, "nx": 0.435, "ny": 0.326, "st": "closed"},
					{"id": "door_f3_1", "ra": "room_f3_r1", "rb": "room_f3_r2", "fl": 3, "nx": 0.625, "ny": 0.326, "st": "closed"},
					{"id": "door_f3_2", "ra": "room_f3_r2", "rb": "room_f3_r3", "fl": 3, "nx": 0.775, "ny": 0.326, "st": "locked"},
				],
				"stairs": [
					{"id": "stair_f0", "low": "room_f0_r3", "up": "room_f1_r3", "nx_bot": 0.650, "ny_bot": 0.908, "nx_top": 0.745, "ny_top": 0.712, "kind": "stair"},
					{"id": "stair_f1", "low": "room_f1_r3", "up": "room_f2_r3", "nx_bot": 0.650, "ny_bot": 0.712, "nx_top": 0.745, "ny_top": 0.518, "kind": "stair"},
					{"id": "stair_f2", "low": "room_f2_r3", "up": "room_f3_r2", "nx_bot": 0.650, "ny_bot": 0.518, "nx_top": 0.745, "ny_top": 0.326, "kind": "stair"},
				],
				"hides": [
					{"id": "prop_hide_0", "rid": "room_f0_r3", "fl": 0, "nx": 0.700},
					{"id": "prop_hide_1", "rid": "room_f1_r1", "fl": 1, "nx": 0.360},
					{"id": "prop_hide_2", "rid": "room_f2_r3", "fl": 2, "nx": 0.700},
				],
				"loots": [
					{"id": "prop_loot_0", "rid": "room_f0_r1", "fl": 0, "nx": 0.395, "icon": "eat", "name_key": "SCAV_PROP_CABINET", "lock": false, "dy": 0.92},
					{"id": "prop_loot_1", "rid": "room_f0_r4", "fl": 0, "nx": 0.855, "icon": "storage", "name_key": "SCAV_PROP_CABINET", "lock": false, "dy": 0.95},
					{"id": "prop_loot_2", "rid": "room_f1_r0", "fl": 1, "nx": 0.210, "icon": "storage", "name_key": "SCAV_PROP_CABINET", "lock": false, "dy": 0.92},
					{"id": "prop_loot_3", "rid": "room_f1_r4", "fl": 1, "nx": 0.855, "icon": "storage", "name_key": "SCAV_PROP_CABINET", "lock": false, "dy": 0.95},
					{"id": "prop_loot_4", "rid": "room_f2_r1", "fl": 2, "nx": 0.410, "icon": "eat", "name_key": "SCAV_PROP_GROCERY_RACK", "lock": false, "dy": 0.95},
					{"id": "prop_loot_5", "rid": "room_f3_r1", "fl": 3, "nx": 0.530, "icon": "craft", "name_key": "SCAV_PROP_CABINET", "lock": false, "dy": 0.92},
					{"id": "prop_loot_6", "rid": "room_f3_r3", "fl": 3, "nx": 0.855, "icon": "storage", "name_key": "SCAV_PROP_CABINET", "lock": true, "dy": 0.95},
				],
				"lamps": [
					{"room_id": "room_f0_r0", "nx": 0.210, "ny": 0.760, "intensity": 1.45},
					{"room_id": "room_f1_r3", "nx": 0.700, "ny": 0.566, "intensity": 1.22},
					{"room_id": "room_f3_r1", "nx": 0.530, "ny": 0.184, "intensity": 1.15},
				],
				"zombie_rooms": ["room_f0_r1", "room_f1_r2", "room_f2_r1", "room_f3_r0"],
				"theme_loot": [
					{"id": "canned_ration", "min": 1, "max": 2, "weight": 26},
					{"id": "clean_water_bottle", "min": 1, "max": 2, "weight": 24},
					{"id": "scrap_materials", "min": 1, "max": 3, "weight": 22},
					{"id": "warm_coat", "min": 1, "max": 1, "weight": 14},
					{"id": "kitchen_knife", "min": 1, "max": 1, "weight": 10},
					{"id": "fire_axe", "min": 1, "max": 1, "weight": 4},
				],
			}
		"supermarket":
			return {
				"stories": 2,
				"theme": "dark_night",
				"rain": false,
				"world_w": 27.60,
				"world_h": 11.83,
				"left_x": -17.30,
				"foundation_bot_ny": 0.9696,
				"roof_top_ny": 0.1296,
				"backdrop_w": 46.40,
				"backdrop_h": 17.40,
				"backdrop_aspect": 2304.0 / 988.0,
				"exit_nx": 0.048,
				"exit_max_nx": 0.082,
				"spawn_nx": 0.145,
				"has_fuel_pump": false,
				"rooms": [
					{"id": "room_yard", "fl": 0, "nx0": 0.015, "nx1": 0.205, "ny_fl": 0.892, "ny_cl": 0.585, "ext": true, "dark": false, "win": true, "vi": "Bãi đỗ & Mái hiên Siêu thị", "en": "Supermarket Entrance Apron"},
					{"id": "room_f0_r0", "fl": 0, "nx0": 0.207, "nx1": 0.445, "ny_fl": 0.892, "ny_cl": 0.585, "ext": false, "dark": true, "win": true, "vi": "Quầy thu ngân mặt tiền", "en": "Front Checkout Counters"},
					{"id": "room_f0_r1", "fl": 0, "nx0": 0.445, "nx1": 0.735, "ny_fl": 0.892, "ny_cl": 0.585, "ext": false, "dark": true, "win": false, "vi": "Dãy kệ thực phẩm & Tủ đông", "en": "Grocery Aisles & Freezers"},
					{"id": "room_f0_r2", "fl": 0, "nx0": 0.735, "nx1": 0.946, "ny_fl": 0.892, "ny_cl": 0.585, "ext": false, "dark": true, "win": false, "vi": "Kho nhập hàng & Cầu thang sau", "en": "Rear Loading & Stairwell"},
					{"id": "room_f1_r0", "fl": 1, "nx0": 0.207, "nx1": 0.345, "ny_fl": 0.556, "ny_cl": 0.238, "ext": false, "dark": true, "win": true, "vi": "Phòng nghỉ nhân viên", "en": "Staff Lounge"},
					{"id": "room_f1_r1", "fl": 1, "nx0": 0.345, "nx1": 0.592, "ny_fl": 0.556, "ny_cl": 0.238, "ext": false, "dark": true, "win": false, "vi": "Phòng quản lý & Tủ sắt khóa", "en": "Locked Manager's Office"},
					{"id": "room_f1_r2", "fl": 1, "nx0": 0.592, "nx1": 0.946, "ny_fl": 0.556, "ny_cl": 0.238, "ext": false, "dark": true, "win": true, "vi": "Kho thùng hàng tầng 2", "en": "Upper Carton Stockhouse"},
				],
				"doors": [
					{"id": "door_entry", "ra": "room_yard", "rb": "room_f0_r0", "fl": 0, "nx": 0.207, "ny": 0.892, "st": "closed"},
					{"id": "door_f0_0", "ra": "room_f0_r0", "rb": "room_f0_r1", "fl": 0, "nx": 0.445, "ny": 0.892, "st": "closed"},
					{"id": "door_f0_1", "ra": "room_f0_r1", "rb": "room_f0_r2", "fl": 0, "nx": 0.735, "ny": 0.892, "st": "closed"},
					{"id": "door_f1_0", "ra": "room_f1_r0", "rb": "room_f1_r1", "fl": 1, "nx": 0.345, "ny": 0.556, "st": "locked"},
					{"id": "door_f1_1", "ra": "room_f1_r1", "rb": "room_f1_r2", "fl": 1, "nx": 0.592, "ny": 0.556, "st": "closed"},
				],
				"stairs": [
					{"id": "stair_f0", "low": "room_f0_r2", "up": "room_f1_r2", "nx_bot": 0.765, "ny_bot": 0.892, "nx_top": 0.878, "ny_top": 0.556, "kind": "stair"},
				],
				"hides": [
					{"id": "prop_hide_0", "rid": "room_f0_r1", "fl": 0, "nx": 0.655},
					{"id": "prop_hide_1", "rid": "room_f1_r2", "fl": 1, "nx": 0.680},
				],
				"loots": [
					{"id": "prop_loot_0", "rid": "room_f0_r0", "fl": 0, "nx": 0.335, "icon": "eat", "name_key": "SCAV_PROP_CABINET", "lock": false, "dy": 0.92},
					{"id": "prop_loot_1", "rid": "room_f0_r1", "fl": 0, "nx": 0.535, "icon": "eat", "name_key": "SCAV_PROP_GROCERY_RACK", "lock": false, "dy": 1.15},
					{"id": "prop_loot_2", "rid": "room_f0_r1", "fl": 0, "nx": 0.685, "icon": "water", "name_key": "SCAV_PROP_GROCERY_RACK", "lock": false, "dy": 1.10},
					{"id": "prop_loot_3", "rid": "room_f1_r2", "fl": 1, "nx": 0.725, "icon": "storage", "name_key": "SCAV_PROP_CABINET", "lock": false, "dy": 1.05},
					{"id": "prop_loot_4", "rid": "room_f1_r1", "fl": 1, "nx": 0.470, "icon": "storage", "name_key": "SCAV_PROP_CABINET", "lock": true, "dy": 0.96},
					{"id": "prop_loot_5", "rid": "room_f1_r0", "fl": 1, "nx": 0.275, "icon": "eat", "name_key": "SCAV_PROP_CABINET", "lock": false, "dy": 0.92},
				],
				"lamps": [
					{"room_id": "room_f0_r0", "nx": 0.330, "ny": 0.618, "intensity": 1.50},
					{"room_id": "room_f1_r2", "nx": 0.740, "ny": 0.276, "intensity": 1.25},
				],
				"zombie_rooms": ["room_f0_r1", "room_f1_r2", "room_f1_r1", "room_f0_r2"],
				"theme_loot": [
					{"id": "canned_ration", "min": 1, "max": 3, "weight": 26},
					{"id": "raw_ingredients", "min": 1, "max": 3, "weight": 20},
					{"id": "clean_water_bottle", "min": 1, "max": 3, "weight": 22},
					{"id": "flashlight_battery", "min": 1, "max": 2, "weight": 14},
					{"id": "kitchen_knife", "min": 1, "max": 1, "weight": 11},
					{"id": "machete", "min": 1, "max": 1, "weight": 7},
				],
			}
		"police_station":
			return {
				"stories": 3,
				"theme": "overcast_rain",
				"rain": true,
				"world_w": 28.20,
				"world_h": 12.09,
				"left_x": -17.50,
				"foundation_bot_ny": 0.9000,
				"roof_top_ny": 0.0962,
				"backdrop_w": 46.80,
				"backdrop_h": 17.60,
				"backdrop_aspect": 2304.0 / 988.0,
				"exit_nx": 0.045,
				"exit_max_nx": 0.078,
				"spawn_nx": 0.145,
				"has_fuel_pump": false,
				"rooms": [
					{"id": "room_yard", "fl": 0, "nx0": 0.015, "nx1": 0.205, "ny_fl": 0.878, "ny_cl": 0.620, "ext": true, "dark": false, "win": true, "vi": "Chốt bao cát & Cổng Đồn cảnh sát", "en": "Sandbag Barricade & Precinct Entry"},
					{"id": "room_f0_r0", "fl": 0, "nx0": 0.207, "nx1": 0.435, "ny_fl": 0.878, "ny_cl": 0.652, "ext": false, "dark": false, "win": true, "vi": "Quầy trực ban tiếp dân", "en": "Precinct Duty Desk"},
					{"id": "room_f0_r1", "fl": 0, "nx0": 0.435, "nx1": 0.685, "ny_fl": 0.878, "ny_cl": 0.652, "ext": false, "dark": true, "win": false, "vi": "Cửa song sắt & Cầu thang tầng 1", "en": "Security Grille & F0 Stairwell"},
					{"id": "room_f0_r2", "fl": 0, "nx0": 0.685, "nx1": 0.946, "ny_fl": 0.878, "ny_cl": 0.652, "ext": false, "dark": true, "win": false, "vi": "Khu buồng giam khóa thép", "en": "Barred Holding Cells"},
					{"id": "room_f1_r0", "fl": 1, "nx0": 0.207, "nx1": 0.428, "ny_fl": 0.625, "ny_cl": 0.416, "ext": false, "dark": false, "win": true, "vi": "Phòng hồ sơ điều tra", "en": "Investigation Records"},
					{"id": "room_f1_r1", "fl": 1, "nx0": 0.428, "nx1": 0.562, "ny_fl": 0.625, "ny_cl": 0.416, "ext": false, "dark": true, "win": false, "vi": "Phòng tủ trang bị tuần tra", "en": "Officer Gear Lockers"},
					{"id": "room_f1_r2", "fl": 1, "nx0": 0.562, "nx1": 0.685, "ny_fl": 0.625, "ny_cl": 0.416, "ext": false, "dark": true, "win": false, "vi": "Sảnh cầu thang tầng 2", "en": "2F Stairwell"},
					{"id": "room_f1_r3", "fl": 1, "nx0": 0.685, "nx1": 0.946, "ny_fl": 0.625, "ny_cl": 0.416, "ext": false, "dark": true, "win": true, "vi": "Kho vũ khí & Áo giáp khóa kín", "en": "Locked Armory & Evidence Cage"},
					{"id": "room_f2_r0", "fl": 2, "nx0": 0.234, "nx1": 0.372, "ny_fl": 0.392, "ny_cl": 0.178, "ext": false, "dark": false, "win": true, "vi": "Phòng trưởng đồn tầng 3", "en": "Precinct Captain's Office"},
					{"id": "room_f2_r1", "fl": 2, "nx0": 0.372, "nx1": 0.538, "ny_fl": 0.392, "ny_cl": 0.178, "ext": false, "dark": true, "win": false, "vi": "Phòng trực bộ đàm chỉ huy", "en": "Radio Dispatch Command"},
					{"id": "room_f2_r2", "fl": 2, "nx0": 0.538, "nx1": 0.782, "ny_fl": 0.392, "ny_cl": 0.178, "ext": false, "dark": false, "win": true, "vi": "Sảnh thang tầng 3 sập mái", "en": "3F Breached Landing"},
				],
				"doors": [
					{"id": "door_entry", "ra": "room_yard", "rb": "room_f0_r0", "fl": 0, "nx": 0.207, "ny": 0.878, "st": "closed"},
					{"id": "door_f0_0", "ra": "room_f0_r0", "rb": "room_f0_r1", "fl": 0, "nx": 0.435, "ny": 0.878, "st": "closed"},
					{"id": "door_f0_1", "ra": "room_f0_r1", "rb": "room_f0_r2", "fl": 0, "nx": 0.685, "ny": 0.878, "st": "locked"},
					{"id": "door_f1_0", "ra": "room_f1_r0", "rb": "room_f1_r1", "fl": 1, "nx": 0.428, "ny": 0.625, "st": "closed"},
					{"id": "door_f1_1", "ra": "room_f1_r1", "rb": "room_f1_r2", "fl": 1, "nx": 0.562, "ny": 0.625, "st": "closed"},
					{"id": "door_f1_2", "ra": "room_f1_r2", "rb": "room_f1_r3", "fl": 1, "nx": 0.685, "ny": 0.625, "st": "locked"},
					{"id": "door_f2_0", "ra": "room_f2_r0", "rb": "room_f2_r1", "fl": 2, "nx": 0.372, "ny": 0.392, "st": "closed"},
					{"id": "door_f2_1", "ra": "room_f2_r1", "rb": "room_f2_r2", "fl": 2, "nx": 0.538, "ny": 0.392, "st": "closed"},
				],
				"stairs": [
					{"id": "stair_f0", "low": "room_f0_r1", "up": "room_f1_r2", "nx_bot": 0.578, "ny_bot": 0.878, "nx_top": 0.655, "ny_top": 0.625, "kind": "stair"},
					{"id": "stair_f1", "low": "room_f1_r2", "up": "room_f2_r2", "nx_bot": 0.578, "ny_bot": 0.625, "nx_top": 0.655, "ny_top": 0.392, "kind": "stair"},
				],
				"hides": [
					{"id": "prop_hide_0", "rid": "room_f0_r1", "fl": 0, "nx": 0.510},
					{"id": "prop_hide_1", "rid": "room_f1_r1", "fl": 1, "nx": 0.495},
				],
				"loots": [
					{"id": "prop_loot_0", "rid": "room_f0_r0", "fl": 0, "nx": 0.325, "icon": "storage", "name_key": "SCAV_PROP_CABINET", "lock": false, "dy": 0.92},
					{"id": "prop_loot_1", "rid": "room_f0_r2", "fl": 0, "nx": 0.835, "icon": "craft", "name_key": "SCAV_PROP_TOOL_CRIB", "lock": true, "dy": 0.98},
					{"id": "prop_loot_2", "rid": "room_f1_r0", "fl": 1, "nx": 0.320, "icon": "storage", "name_key": "SCAV_PROP_CABINET", "lock": false, "dy": 0.92},
					{"id": "prop_loot_3", "rid": "room_f1_r1", "fl": 1, "nx": 0.495, "icon": "craft", "name_key": "SCAV_PROP_CABINET", "lock": false, "dy": 0.98},
					{"id": "prop_loot_4", "rid": "room_f1_r3", "fl": 1, "nx": 0.845, "icon": "craft", "name_key": "SCAV_PROP_TOOL_CRIB", "lock": true, "dy": 1.02},
					{"id": "prop_loot_5", "rid": "room_f2_r1", "fl": 2, "nx": 0.455, "icon": "radio", "name_key": "SCAV_PROP_CABINET", "lock": false, "dy": 0.94},
				],
				"lamps": [
					{"room_id": "room_f0_r0", "nx": 0.320, "ny": 0.678, "intensity": 1.50},
					{"room_id": "room_f1_r2", "nx": 0.625, "ny": 0.442, "intensity": 1.25},
					{"room_id": "room_f2_r1", "nx": 0.455, "ny": 0.205, "intensity": 1.18},
				],
				"zombie_rooms": ["room_f0_r1", "room_f1_r1", "room_f2_r1", "room_f0_r2", "room_f1_r3"],
				"theme_loot": [
					{"id": "pistol_9mm", "min": 1, "max": 1, "weight": 18},
					{"id": "hunting_rifle", "min": 1, "max": 1, "weight": 12},
					{"id": "ammo_9mm", "min": 2, "max": 5, "weight": 22},
					{"id": "ammo_rifle", "min": 2, "max": 4, "weight": 18},
					{"id": "combat_knife", "min": 1, "max": 1, "weight": 16},
					{"id": "gunpowder_casings", "min": 1, "max": 2, "weight": 16},
					{"id": "tactical_vest", "min": 1, "max": 1, "weight": 12},
					{"id": "lockpick", "min": 1, "max": 2, "weight": 12},
				],
			}
		"workshop":
			return {
				"stories": 2,
				"theme": "dark_night",
				"rain": false,
				"world_w": 27.60,
				"world_h": 11.83,
				"left_x": -17.30,
				# V0.8.7 Fix: Anchor concrete slab foundation (0.8960) to Y=0.0 (recessed inspection pit 0.896..0.952 sits underground behind rail)
				# and raise ground walkable floor_y to 0.856 so survivor walks flush on concrete floor above the inspection pit!
				"foundation_bot_ny": 0.8960,
				"roof_top_ny": 0.0640,
				"backdrop_w": 46.80,
				"backdrop_h": 18.20,
				"backdrop_aspect": 2304.0 / 988.0,
				"exit_nx": 0.052,
				"exit_max_nx": 0.088,
				"spawn_nx": 0.185,
				"has_fuel_pump": false,
				"rooms": [
					{"id": "room_yard", "fl": 0, "nx0": 0.015, "nx1": 0.282, "ny_fl": 0.856, "ny_cl": 0.575, "ext": true, "dark": false, "win": true, "vi": "Sân đường ray & Cổng Xưởng cơ khí", "en": "Rail Siding & Workshop Gate"},
					{"id": "room_f0_r0", "fl": 0, "nx0": 0.284, "nx1": 0.565, "ny_fl": 0.856, "ny_cl": 0.575, "ext": false, "dark": true, "win": true, "vi": "Gian máy tiện & Bàn nguội", "en": "Heavy Lathe & Workbench Bay"},
					{"id": "room_f0_r1", "fl": 0, "nx0": 0.565, "nx1": 0.745, "ny_fl": 0.856, "ny_cl": 0.575, "ext": false, "dark": true, "win": false, "vi": "Gian cẩu động cơ Diesel", "en": "Diesel Engine Hoist Bay"},
					{"id": "room_f0_r2", "fl": 0, "nx0": 0.745, "nx1": 0.946, "ny_fl": 0.856, "ny_cl": 0.575, "ext": false, "dark": true, "win": false, "vi": "Góc rèn thép & Cầu thang sắt", "en": "Forge Corner & Iron Stairwell"},
					{"id": "room_f1_r0", "fl": 1, "nx0": 0.284, "nx1": 0.445, "ny_fl": 0.538, "ny_cl": 0.242, "ext": false, "dark": true, "win": true, "vi": "Phòng kỹ sư trưởng & Bản vẽ", "en": "Foreman's Blueprint Office"},
					{"id": "room_f1_r1", "fl": 1, "nx0": 0.445, "nx1": 0.745, "ny_fl": 0.538, "ny_cl": 0.242, "ext": false, "dark": true, "win": true, "vi": "Sàn gác lửng & Tủ rơ-le", "en": "Mezzanine Relay Catwalk"},
					{"id": "room_f1_r2", "fl": 1, "nx0": 0.745, "nx1": 0.946, "ny_fl": 0.538, "ny_cl": 0.242, "ext": false, "dark": true, "win": false, "vi": "Lồng phụ tùng & Cờ-lê khóa kín", "en": "Locked Parts & Wrench Crib"},
				],
				"doors": [
					{"id": "door_entry", "ra": "room_yard", "rb": "room_f0_r0", "fl": 0, "nx": 0.284, "ny": 0.856, "st": "closed"},
					{"id": "door_f0_0", "ra": "room_f0_r0", "rb": "room_f0_r1", "fl": 0, "nx": 0.565, "ny": 0.856, "st": "closed"},
					{"id": "door_f0_1", "ra": "room_f0_r1", "rb": "room_f0_r2", "fl": 0, "nx": 0.745, "ny": 0.856, "st": "closed"},
					{"id": "door_f1_0", "ra": "room_f1_r0", "rb": "room_f1_r1", "fl": 1, "nx": 0.445, "ny": 0.538, "st": "closed"},
					{"id": "door_f1_1", "ra": "room_f1_r1", "rb": "room_f1_r2", "fl": 1, "nx": 0.745, "ny": 0.538, "st": "locked"},
				],
				"stairs": [
					{"id": "stair_f0", "low": "room_f0_r2", "up": "room_f1_r2", "nx_bot": 0.792, "ny_bot": 0.856, "nx_top": 0.910, "ny_top": 0.538, "kind": "stair"},
				],
				"hides": [
					{"id": "prop_hide_0", "rid": "room_f0_r1", "fl": 0, "nx": 0.640},
					{"id": "prop_hide_1", "rid": "room_f1_r1", "fl": 1, "nx": 0.585},
				],
				"loots": [
					{"id": "prop_loot_0", "rid": "room_f0_r0", "fl": 0, "nx": 0.425, "icon": "craft", "name_key": "SCAV_PROP_TOOL_CRIB", "lock": false, "dy": 0.95},
					{"id": "prop_loot_1", "rid": "room_f0_r1", "fl": 0, "nx": 0.665, "icon": "fuel", "name_key": "SCAV_PROP_OIL_SHELF", "lock": false, "dy": 1.05},
					{"id": "prop_loot_2", "rid": "room_f0_r2", "fl": 0, "nx": 0.835, "icon": "craft", "name_key": "SCAV_PROP_CABINET", "lock": false, "dy": 0.95},
					{"id": "prop_loot_3", "rid": "room_f1_r0", "fl": 1, "nx": 0.365, "icon": "storage", "name_key": "SCAV_PROP_CABINET", "lock": false, "dy": 0.92},
					{"id": "prop_loot_4", "rid": "room_f1_r1", "fl": 1, "nx": 0.610, "icon": "craft", "name_key": "SCAV_PROP_CABINET", "lock": false, "dy": 0.96},
					{"id": "prop_loot_5", "rid": "room_f1_r2", "fl": 1, "nx": 0.855, "icon": "craft", "name_key": "SCAV_PROP_TOOL_CRIB", "lock": true, "dy": 0.98},
				],
				"lamps": [
					{"room_id": "room_f0_r0", "nx": 0.420, "ny": 0.615, "intensity": 1.55},
					{"room_id": "room_f1_r1", "nx": 0.595, "ny": 0.282, "intensity": 1.25},
				],
				"zombie_rooms": ["room_f0_r1", "room_f1_r1", "room_f0_r2", "room_f1_r0"],
				"theme_loot": [
					{"id": "scrap_materials", "min": 2, "max": 4, "weight": 24},
					{"id": "mechanical_parts", "min": 1, "max": 3, "weight": 24},
					{"id": "railway_wrench", "min": 1, "max": 1, "weight": 14},
					{"id": "crowbar", "min": 1, "max": 1, "weight": 13},
					{"id": "fire_axe", "min": 1, "max": 1, "weight": 12},
					{"id": "gunpowder_casings", "min": 1, "max": 2, "weight": 13},
				],
			}
		_:
			# Default: gas_station ("Trạm bơm dầu Bến phà Krasny", 2 stories, Overcast Day, updated orthographic 3061x1312 plate)
			return {
				"stories": 2,
				"theme": "overcast_day",
				"rain": true,
				"world_w": DIORAMA_WORLD_W,
				"world_h": DIORAMA_WORLD_H,
				"left_x": DIORAMA_LEFT_X,
				"foundation_bot_ny": 0.9342,
				"roof_top_ny": 0.0779,
				"backdrop_w": 45.80,
				"backdrop_h": 16.80,
				"backdrop_aspect": 2304.0 / 939.0,
				"exit_nx": 0.052,
				"exit_max_nx": 0.086,
				"spawn_nx": 0.235,
				"has_fuel_pump": true,
				"fuel_pump_nx": 0.200,
				"rooms": [
					{"id": "room_yard", "fl": 0, "nx0": 0.018, "nx1": 0.316, "ny_fl": 0.892, "ny_cl": 0.545, "ext": true, "dark": false, "win": true, "vi": "Bãi đỗ & Mái bơm xăng", "en": "Forecourt & Fuel Canopy"},
					{"id": "room_f0_r0", "fl": 0, "nx0": 0.318, "nx1": 0.580, "ny_fl": 0.892, "ny_cl": 0.585, "ext": false, "dark": false, "win": true, "vi": "Quầy thu ngân & Kệ hàng", "en": "Cashier Counter & Shelves"},
					{"id": "room_f0_r1", "fl": 0, "nx0": 0.580, "nx1": 0.795, "ny_fl": 0.892, "ny_cl": 0.585, "ext": false, "dark": true, "win": false, "vi": "Sảnh cầu thang sắt", "en": "Iron Stairwell Hall"},
					{"id": "room_f0_r2", "fl": 0, "nx0": 0.795, "nx1": 0.892, "ny_fl": 0.892, "ny_cl": 0.585, "ext": false, "dark": true, "win": false, "vi": "Kho vật tư trong", "en": "Inner Supply Storage"},
					{"id": "room_f0_r3", "fl": 0, "nx0": 0.892, "nx1": 0.985, "ny_fl": 0.892, "ny_cl": 0.585, "ext": false, "dark": true, "win": false, "vi": "Kệ kho sau cùng", "en": "Rear Stockroom"},
					{"id": "room_f1_r0", "fl": 1, "nx0": 0.318, "nx1": 0.580, "ny_fl": 0.556, "ny_cl": 0.220, "ext": false, "dark": false, "win": true, "vi": "Phòng trực tầng 2", "en": "Upper Office"},
					{"id": "room_f1_r1", "fl": 1, "nx0": 0.580, "nx1": 0.795, "ny_fl": 0.556, "ny_cl": 0.220, "ext": false, "dark": true, "win": false, "vi": "Hành lang lan can tầng 2", "en": "Upper Balcony Landing"},
					{"id": "room_f1_r2", "fl": 1, "nx0": 0.795, "nx1": 0.985, "ny_fl": 0.556, "ny_cl": 0.220, "ext": false, "dark": true, "win": true, "vi": "Phòng nghỉ & Tủ khóa tầng 2", "en": "Upstairs Quarters"},
					{"id": "room_rooftop", "fl": 2, "nx0": 0.440, "nx1": 0.820, "ny_fl": 0.186, "ny_cl": 0.060, "ext": true, "dark": false, "win": true, "vi": "Sân thượng trạm xăng", "en": "Station Rooftop"},
				],
				"doors": [
					{"id": "door_entry", "ra": "room_yard", "rb": "room_f0_r0", "fl": 0, "nx": 0.318, "ny": 0.892, "st": "closed"},
					{"id": "door_f0_0", "ra": "room_f0_r0", "rb": "room_f0_r1", "fl": 0, "nx": 0.580, "ny": 0.892, "st": "closed"},
					{"id": "door_f0_1", "ra": "room_f0_r1", "rb": "room_f0_r2", "fl": 0, "nx": 0.795, "ny": 0.892, "st": "closed"},
					{"id": "door_f0_2", "ra": "room_f0_r2", "rb": "room_f0_r3", "fl": 0, "nx": 0.892, "ny": 0.892, "st": "open"},
					{"id": "door_f1_0", "ra": "room_f1_r0", "rb": "room_f1_r1", "fl": 1, "nx": 0.580, "ny": 0.556, "st": "closed"},
					{"id": "door_f1_1", "ra": "room_f1_r1", "rb": "room_f1_r2", "fl": 1, "nx": 0.795, "ny": 0.556, "st": "locked"},
				],
				"stairs": [
					{"id": "stair_f0", "low": "room_f0_r1", "up": "room_f1_r1", "nx_bot": 0.650, "ny_bot": 0.892, "nx_top": 0.782, "ny_top": 0.556, "kind": "stair"},
					{"id": "stair_rooftop", "low": "room_f1_r0", "up": "room_rooftop", "nx_bot": 0.485, "ny_bot": 0.556, "nx_top": 0.515, "ny_top": 0.186, "kind": "ladder"},
				],
				"hides": [
					{"id": "prop_hide_0", "rid": "room_f0_r1", "fl": 0, "nx": 0.675},
					{"id": "prop_hide_1", "rid": "room_f1_r1", "fl": 1, "nx": 0.680},
				],
				"loots": [
					{"id": "prop_loot_0", "rid": "room_f0_r0", "fl": 0, "nx": 0.425, "icon": "storage", "name_key": "SCAV_PROP_CABINET", "lock": false, "dy": 0.92},
					{"id": "prop_loot_1", "rid": "room_f0_r0", "fl": 0, "nx": 0.505, "icon": "eat", "name_key": "SCAV_PROP_GROCERY_RACK", "lock": false, "dy": 1.16},
					{"id": "prop_loot_2", "rid": "room_f0_r2", "fl": 0, "nx": 0.845, "icon": "fuel", "name_key": "SCAV_PROP_OIL_SHELF", "lock": false, "dy": 1.10},
					{"id": "prop_loot_3", "rid": "room_f0_r3", "fl": 0, "nx": 0.940, "icon": "craft", "name_key": "SCAV_PROP_TOOL_CRIB", "lock": false, "dy": 1.10},
					{"id": "prop_loot_4", "rid": "room_f1_r0", "fl": 1, "nx": 0.465, "icon": "storage", "name_key": "SCAV_PROP_CABINET", "lock": false, "dy": 0.96},
					{"id": "prop_loot_5", "rid": "room_f1_r2", "fl": 1, "nx": 0.905, "icon": "medical", "name_key": "SCAV_PROP_CABINET", "lock": true, "dy": 0.90},
				],
				"lamps": [
					{"room_id": "room_f0_r0", "nx": 0.475, "ny": 0.620, "intensity": 1.62},
					{"room_id": "room_f1_r1", "nx": 0.685, "ny": 0.258, "intensity": 1.18},
				],
				"zombie_rooms": ["room_f0_r1", "room_f1_r1", "room_f0_r2", "room_f1_r0", "room_f1_r2"],
				"theme_loot": [
					{"id": "diesel_jerrycan", "min": 1, "max": 1, "weight": 26},
					{"id": "canned_ration", "min": 1, "max": 2, "weight": 20},
					{"id": "mechanical_parts", "min": 1, "max": 2, "weight": 18},
					{"id": "crowbar", "min": 1, "max": 1, "weight": 13},
					{"id": "fire_axe", "min": 1, "max": 1, "weight": 9},
					{"id": "railway_wrench", "min": 1, "max": 1, "weight": 8},
					{"id": "gunpowder_casings", "min": 1, "max": 2, "weight": 10},
				],
			}


func _build_multi_location_diorama(location_id: String, asset_info: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	is_diorama_level = true
	active_location_id = location_id

	var bp := _get_location_diorama_blueprint(location_id)
	var calib: Dictionary = asset_info.get("calibration", {})
	active_num_stories = int(bp.get("stories", 2))
	active_lighting_theme = str(bp.get("theme", "overcast_day"))
	active_diorama_world_w = float(bp.get("world_w", DIORAMA_WORLD_W))
	active_diorama_world_h = float(bp.get("world_h", DIORAMA_WORLD_H))
	active_diorama_left_x = float(bp.get("left_x", DIORAMA_LEFT_X))
	active_diorama_cx = active_diorama_left_x + active_diorama_world_w * 0.5
	active_backdrop_native_aspect = float(bp.get("backdrop_aspect", 2304.0 / 988.0))

	# V0.8.6 Pillar 1.2: Seat Layer 2 (`building.png`) strictly flush onto GROUND_BASELINE_Y (Y = 0.0) across ALL 6 maps!
	active_foundation_ground_y = GROUND_BASELINE_Y
	active_foundation_bot_ny = float(bp.get("foundation_bot_ny", calib.get("foundation_bot_ny", 0.9342)))
	active_roof_top_ny = float(bp.get("roof_top_ny", calib.get("roof_top_ny", 0.0779)))
	var proj_bldg_bot_y := GROUND_BASELINE_Y - (1.0 - active_foundation_bot_ny) * active_diorama_world_h
	active_diorama_bot_y = proj_bldg_bot_y + LAYER2_Z * CAM_ELEV_SLOPE
	var plate_cy := active_diorama_bot_y + active_diorama_world_h * 0.5
	active_rooftop_proj_y = (active_foundation_bot_ny - active_roof_top_ny) * active_diorama_world_h

	# V0.8.6 Pillar 1.1: Bottom-Anchored Foreground Rail (Layer 4) directly below ground-floor concrete foundation (Y = 0.0)
	active_rail_proj_top_y = GROUND_BASELINE_Y + RAIL_TOP_SEAT_OVERLAP_M
	active_rail_proj_bottom_y = active_rail_proj_top_y - RAIL_RIBBON_WORLD_H

	var bd_w := float(bp.get("backdrop_w", active_diorama_world_w * 1.62))
	var bd_sky_h := maxf(float(bp.get("backdrop_h", 17.2)) - 1.2, active_rooftop_proj_y + 4.20)
	var bd_quad_h := bd_sky_h / maxf(0.50, active_foundation_bot_ny)
	var bd_proj_cy := bd_sky_h - bd_quad_h * 0.5

	# Exact Z=0 projected building & backdrop rects for dynamic story-aware camera framing & strict frustum clamping
	# Bottom clamp edge (`backdrop_rect.position.y + 0.08`) aligns flush inside the bottom of the rail strip (`active_rail_proj_bottom_y + 0.035`)!
	var clamp_rect_bot_y := active_rail_proj_bottom_y - 0.045
	active_building_rect = Rect2(
		active_diorama_left_x,
		GROUND_BASELINE_Y,
		active_diorama_world_w,
		active_rooftop_proj_y
	)
	active_backdrop_rect = Rect2(
		active_diorama_cx - bd_w * 0.5,
		clamp_rect_bot_y,
		bd_w,
		bd_sky_h - clamp_rect_bot_y
	)
	level_bounds = AABB(
		Vector3(active_diorama_left_x + 0.15, -0.35, -1.2),
		Vector3(active_diorama_world_w - 0.30, active_rooftop_proj_y + 0.65, 2.8)
	)

	# 1. Layer 1 — Wide Opaque Backdrop (`backdrop.png`) at Z = -5.80m with 0.30x horizontal parallax
	#    Seated so its ground horizon (`ny = active_foundation_bot_ny`) aligns cleanly onto Y = 0.0 behind Layer 2!
	var bd_res := str(asset_info.get("backdrop_res", TRAM_XANG_BACKDROP_PATH))
	var tex_bg := load(bd_res) as Texture2D
	var q_bg := QuadMesh.new()
	q_bg.size = Vector2(bd_w, bd_quad_h)
	_diorama_backdrop_mat = StandardMaterial3D.new()
	_diorama_backdrop_mat.albedo_texture = tex_bg
	_diorama_backdrop_mat.albedo_color = Color(0.28, 0.34, 0.44, 1.0) if active_lighting_theme == "dark_night" else Color(0.86, 0.89, 0.92, 1.0)
	_diorama_backdrop_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_diorama_backdrop_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	diorama_layer1_backdrop = MeshInstance3D.new()
	diorama_layer1_backdrop.name = "DioramaLayer1_Backdrop"
	diorama_layer1_backdrop.mesh = q_bg
	diorama_layer1_backdrop.material_override = _diorama_backdrop_mat
	diorama_layer1_backdrop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	diorama_layer1_backdrop.position = Vector3(active_diorama_cx, bd_proj_cy + LAYER1_Z * CAM_ELEV_SLOPE, LAYER1_Z)
	add_child(diorama_layer1_backdrop)

	var q_apron := QuadMesh.new()
	q_apron.size = Vector2(bd_w * 1.15, 2.20)
	diorama_layer1_ground_apron = MeshInstance3D.new()
	diorama_layer1_ground_apron.name = "DioramaLayer1_GroundApron"
	diorama_layer1_ground_apron.mesh = q_apron
	diorama_layer1_ground_apron.material_override = _get_mat("dio_ground_apron", Color(0.08, 0.09, 0.10), 0.98, true)
	diorama_layer1_ground_apron.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	diorama_layer1_ground_apron.position = Vector3(active_diorama_cx, -1.00 + (LAYER1_Z - 0.02) * CAM_ELEV_SLOPE, LAYER1_Z - 0.02)
	add_child(diorama_layer1_ground_apron)

	# 2. Layer 2 — Lit Normal-Relief Building Cutaway Plate (`building.png` + `building_normal.png`) at Z = -0.55m
	#    Subdivided 32x14 planar mesh (896 tris) for smooth real-time OmniLight3D & SpotLight3D falloff on gl_compatibility!
	var bl_res := str(asset_info.get("building_res", TRAM_XANG_BUILDING_PATH))
	var nm_res := str(asset_info.get("normal_res", ""))
	if nm_res == "":
		var auto_nm := "%s/%s/building_normal.png" % [SCAVENGE_ART_DIR, location_id]
		if ResourceLoader.exists(auto_nm):
			nm_res = auto_nm
	var tex_bldg := load(bl_res) as Texture2D
	var tex_norm: Texture2D = load(nm_res) as Texture2D if (nm_res != "" and ResourceLoader.exists(nm_res)) else null
	active_has_normal_map = (tex_norm != null)
	var pm_bldg := PlaneMesh.new()
	pm_bldg.orientation = PlaneMesh.FACE_Z
	pm_bldg.size = Vector2(active_diorama_world_w, active_diorama_world_h)
	pm_bldg.subdivide_width = 31
	pm_bldg.subdivide_depth = 13

	_diorama_building_mat = ShaderMaterial.new()
	_diorama_building_mat.shader = DioramaLitPlateShader
	_diorama_building_mat.set_shader_parameter("albedo_tex", tex_bldg)
	if tex_norm != null:
		_diorama_building_mat.set_shader_parameter("normal_tex", tex_norm)
		_diorama_building_mat.set_shader_parameter("has_normal_tex", true)
	else:
		_diorama_building_mat.set_shader_parameter("has_normal_tex", false)
	_diorama_building_mat.set_shader_parameter("normal_depth", 1.18)
	_diorama_building_mat.set_shader_parameter("base_roughness", 0.84)
	_diorama_building_mat.set_shader_parameter("ambient_self_lift", 0.022 if active_lighting_theme == "dark_night" else 0.068)

	diorama_layer2_building = MeshInstance3D.new()
	diorama_layer2_building.name = "DioramaLayer2_BuildingCutaway"
	diorama_layer2_building.mesh = pm_bldg
	diorama_layer2_building.material_override = _diorama_building_mat
	diorama_layer2_building.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	diorama_layer2_building.position = Vector3(active_diorama_cx, plate_cy, LAYER2_Z)
	add_child(diorama_layer2_building)

	# 3. Layer 4 — Bottom-Anchored Full-Width Tiled Foreground Railway Ribbon (`scavenge_rail_fg.png`) at Z = +1.45m
	#    Spans 130% of full Layer 1 Backdrop width directly beneath Y = 0.0 ground foundation (zero floating rail / zero bottom gap!)
	var fg_res := str(asset_info.get("shared_rail_res", SHARED_RAIL_FG_PATH))
	if not ResourceLoader.exists(fg_res):
		fg_res = TRAM_XANG_RAIL_FG_PATH
	var tex_fg := load(fg_res) as Texture2D
	var rail_single_w := 18.60
	var rail_h := RAIL_RIBBON_WORLD_H
	var rail_total_w := bd_w * 1.30
	active_rail_total_width = rail_total_w
	active_rail_left_x = active_diorama_cx - rail_total_w * 0.5
	active_rail_right_x = active_diorama_cx + rail_total_w * 0.5
	var rail_mesh := _create_tiled_rail_foreground_mesh(rail_total_w, rail_h, rail_single_w, RAIL_UV_TOP, RAIL_UV_BOT)

	_diorama_rail_fg_mat = StandardMaterial3D.new()
	_diorama_rail_fg_mat.albedo_texture = tex_fg
	_diorama_rail_fg_mat.albedo_color = Color(0.44, 0.47, 0.52, 1.0) if active_lighting_theme == "dark_night" else Color(0.82, 0.85, 0.88, 1.0)
	_diorama_rail_fg_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_diorama_rail_fg_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_diorama_rail_fg_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_diorama_rail_fg_mat.render_priority = 10

	diorama_layer4_rail_fg = MeshInstance3D.new()
	diorama_layer4_rail_fg.name = "DioramaLayer4_RailForeground"
	diorama_layer4_rail_fg.mesh = rail_mesh
	diorama_layer4_rail_fg.material_override = _diorama_rail_fg_mat
	diorama_layer4_rail_fg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var rail_proj_cy := (active_rail_proj_top_y + active_rail_proj_bottom_y) * 0.5
	var rail_cy := rail_proj_cy + LAYER4_Z * CAM_ELEV_SLOPE
	diorama_layer4_rail_fg.position = Vector3(active_diorama_cx, rail_cy, LAYER4_Z)
	add_child(diorama_layer4_rail_fg)

	# 4. Slanting 2.5D Rain Streaks across Left Exterior Yard & Behind Shattered Windows
	if bool(bp.get("rain", true)):
		var rain_mat := StandardMaterial3D.new()
		rain_mat.albedo_color = Color(0.76, 0.84, 0.92, 0.28)
		rain_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		rain_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rain_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		var rq := QuadMesh.new()
		rq.size = Vector2(0.020, 0.56)
		rq.material = rain_mat

		rain_particles = CPUParticles3D.new()
		rain_particles.name = "ScavengeExteriorRainParticles"
		rain_particles.amount = 64
		rain_particles.lifetime = 0.72
		rain_particles.preprocess = 0.6
		rain_particles.position = Vector3(_nx_to_world_x(0.16), 6.8, WALK_Z + 0.22)
		rain_particles.rotation_degrees = Vector3(0.0, 0.0, -13.5)
		rain_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		rain_particles.emission_box_extents = Vector3(5.8, 0.4, 0.35)
		rain_particles.direction = Vector3(0.0, -1.0, 0.0)
		rain_particles.spread = 2.5
		rain_particles.gravity = Vector3(0.0, -9.5, 0.0)
		rain_particles.initial_velocity_min = 13.0
		rain_particles.initial_velocity_max = 16.0
		rain_particles.mesh = rq
		rain_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(rain_particles)

		_rain_bg_particles = CPUParticles3D.new()
		_rain_bg_particles.name = "ScavengeWindowBackdropRain"
		_rain_bg_particles.amount = 42
		_rain_bg_particles.lifetime = 0.78
		_rain_bg_particles.preprocess = 0.6
		_rain_bg_particles.position = Vector3(_nx_to_world_x(0.48), 7.2, -1.15)
		_rain_bg_particles.rotation_degrees = Vector3(0.0, 0.0, -13.5)
		_rain_bg_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		_rain_bg_particles.emission_box_extents = Vector3(6.2, 0.4, 0.25)
		_rain_bg_particles.direction = Vector3(0.0, -1.0, 0.0)
		_rain_bg_particles.spread = 2.5
		_rain_bg_particles.gravity = Vector3(0.0, -9.5, 0.0)
		_rain_bg_particles.initial_velocity_min = 12.5
		_rain_bg_particles.initial_velocity_max = 15.5
		_rain_bg_particles.mesh = rq
		_rain_bg_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_rain_bg_particles)

	# 5. Pixel-Accurate Multi-Story Room Navigation Graph (2, 3, or 4 Stories) with Seamless Slab-Centerline Fog Bounds
	var room_specs: Array = bp.get("rooms", [])
	var floor_ny_fl: Dictionary = {}
	var floor_ny_cl: Dictionary = {}
	var max_int_fl := 0
	for sp_chk_raw in room_specs:
		var sp_chk: Dictionary = sp_chk_raw
		if bool(sp_chk.get("ext", false)):
			continue
		var fl_c := int(sp_chk["fl"])
		max_int_fl = maxi(max_int_fl, fl_c)
		floor_ny_fl[fl_c] = float(sp_chk["ny_fl"])
		floor_ny_cl[fl_c] = float(sp_chk["ny_cl"])

	for sp_raw in room_specs:
		var sp: Dictionary = sp_raw
		var rx0 := _nx_to_world_x(float(sp["nx0"]))
		var rx1 := _nx_to_world_x(float(sp["nx1"]))
		var fy := _ny_to_walk_y(float(sp["ny_fl"]))
		var cy := _ny_to_walk_y(float(sp["ny_cl"]))
		var fl_i := int(sp["fl"])
		var is_ext_r := bool(sp["ext"])
		var fog_y0 := fy
		var fog_y1 := cy
		if not is_ext_r:
			if fl_i > 0 and floor_ny_cl.has(fl_i - 1) and floor_ny_fl.has(fl_i):
				fog_y0 = _ny_to_walk_y((float(floor_ny_cl[fl_i - 1]) + float(floor_ny_fl[fl_i])) * 0.5)
			if fl_i < max_int_fl and floor_ny_cl.has(fl_i) and floor_ny_fl.has(fl_i + 1):
				fog_y1 = _ny_to_walk_y((float(floor_ny_cl[fl_i]) + float(floor_ny_fl[fl_i + 1])) * 0.5)
		var rid := str(sp["id"])
		var rdef := {
			"id": rid,
			"floor": fl_i,
			"min_x": rx0 + 0.14,
			"max_x": rx1 - 0.14,
			"raw_x0": rx0,
			"raw_x1": rx1,
			"fog_x0": rx0,
			"fog_x1": rx1,
			"fog_y0": fog_y0,
			"fog_y1": fog_y1,
			"floor_y": fy,
			"floor_y_left": fy,
			"floor_y_right": fy,
			"ceiling_y": cy,
			"walk_z": WALK_Z,
			"surface": "metal_loco" if (is_ext_r or location_id in ["workshop", "police_station"]) else "wood_living",
			"is_exterior": is_ext_r,
			"is_dark_room": bool(sp["dark"]),
			"has_window": bool(sp["win"]),
			"is_diorama_room": true,
			"name_vi": str(sp["vi"]),
			"name_en": str(sp["en"]),
		}
		nav.register_room(rdef)
		rooms_meta[rid] = rdef

	# Spawn & Physical Left Exit Zone coordinates on the painted exterior courtyard
	exit_min_x = _nx_to_world_x(0.015)
	exit_max_x = _nx_to_world_x(float(bp.get("exit_max_nx", 0.085)))
	var exit_x := _nx_to_world_x(float(bp.get("exit_nx", 0.052)))
	exit_pos = Vector3(exit_x, nav.get_floor_y_at("room_yard", exit_x), WALK_Z)
	var sp_x := _nx_to_world_x(float(bp.get("spawn_nx", 0.185)))
	spawn_pos = Vector3(sp_x, nav.get_floor_y_at("room_yard", sp_x), WALK_Z)

	props["prop_exit_train"] = {
		"id": "prop_exit_train",
		"type": "exit_zone",
		"icon": "loco",
		"name_key": "SCAV_PROP_EXIT",
		"room_id": "room_yard",
		"floor": 0,
		"pos": exit_pos,
		"approach_pos": exit_pos,
		"marker_pos": exit_pos + Vector3(0.0, 1.32, 0.15),
		"locked": false,
		"searched": false,
		"loot": {},
	}
	_attach_prop_hitbox("prop_exit_train", exit_pos + Vector3(0.0, 0.85, 0.0), Vector3(1.6, 1.8, 1.2))

	# 6. Warm Flickering Overhead Bulbs in Key Corridors & Entry Rooms
	for lmp_raw in bp.get("lamps", []):
		var lmp: Dictionary = lmp_raw
		amber_lamp_anchors.append({
			"room_id": str(lmp["room_id"]),
			"pos": Vector3(_nx_to_world_x(float(lmp["nx"])), _ny_to_walk_y(float(lmp["ny"])), 0.28),
			"intensity": float(lmp.get("intensity", 1.35)),
		})

	# 7. Painted Doors (Open / Closed / Locked requiring Crowbar or Lockpick)
	for ds_raw in bp.get("doors", []):
		var ds: Dictionary = ds_raw
		var did := str(ds["id"])
		var dx := _nx_to_world_x(float(ds["nx"]))
		var dy := _ny_to_walk_y(float(ds["ny"]))
		var dst := str(ds["st"])
		var fl := int(ds["fl"])
		nav.register_door(did, str(ds["ra"]), str(ds["rb"]), fl, dx, dy, dst)
		if not (location_id == "gas_station" and did == "door_f0_2"):
			var pid := "prop_" + did
			props[pid] = {
				"id": pid,
				"type": "door",
				"door_id": did,
				"icon": "door",
				"name_key": "SCAV_PROP_DOOR",
				"room_id": str(ds["ra"]),
				"room_b": str(ds["rb"]),
				"floor": fl,
				"pos": Vector3(dx, dy, WALK_Z),
				"approach_pos": Vector3(dx - 0.42, nav.get_floor_y_at(str(ds["ra"]), dx - 0.42), WALK_Z),
				"approach_pos_right": Vector3(dx + 0.42, nav.get_floor_y_at(str(ds["rb"]), dx + 0.42), WALK_Z),
				"marker_pos": Vector3(dx, dy + 1.05, WALK_Z + 0.18),
				"locked": dst == "locked",
				"rubble": dst == "rubble",
			}
			_attach_prop_hitbox(pid, Vector3(dx, dy + 0.85, WALK_Z), Vector3(0.68, 1.7, 1.0))

	# 8. Painted Diagonal Staircases & Ladders Connecting All 2–4 Stories (locked to WALK_Z gameplay plane)
	for st_raw in bp.get("stairs", []):
		var st_spec: Dictionary = st_raw
		var sbot := Vector3(_nx_to_world_x(float(st_spec["nx_bot"])), _ny_to_walk_y(float(st_spec["ny_bot"])), WALK_Z)
		var stop := Vector3(_nx_to_world_x(float(st_spec["nx_top"])), _ny_to_walk_y(float(st_spec["ny_top"])), WALK_Z)
		nav.register_stair(str(st_spec["id"]), str(st_spec["low"]), str(st_spec["up"]), sbot, stop, str(st_spec.get("kind", "stair")))

	# 9. Shadow Hiding Spots
	for hs_raw in bp.get("hides", []):
		var hs: Dictionary = hs_raw
		var hid := str(hs["id"])
		var hrid := str(hs["rid"])
		var hx := _nx_to_world_x(float(hs["nx"]))
		var hy: float = float(nav.get_floor_y_at(hrid, hx))
		props[hid] = {
			"id": hid,
			"type": "hiding_spot",
			"icon": "rest",
			"name_key": "SCAV_PROP_HIDE",
			"room_id": hrid,
			"floor": int(hs["fl"]),
			"pos": Vector3(hx, hy, WALK_Z - 0.12),
			"approach_pos": Vector3(hx, hy, WALK_Z),
			"marker_pos": Vector3(hx, hy + 1.18, WALK_Z + 0.16),
			"locked": false,
			"searched": false,
			"loot": {},
		}
		_attach_prop_hitbox(hid, Vector3(hx, hy + 0.82, WALK_Z - 0.05), Vector3(0.92, 1.65, 0.95))

	# 10. Location-Authentic Interactive Loot Containers (+ Fuel Pump on Gas Station)
	var rem_pct := clampf(float(district_def.get("loot_remaining_pct", 100.0)), 0.0, 100.0)
	var rem_locks := maxi(0, int(district_def.get("locked_containers", 1)))
	var holds_city_key := bool(district_def.get("clears_city_blocker", false))
	var theme_pool: Array = bp.get("theme_loot", [])
	if (district_def.get("loot_pool", []) as Array).is_empty() and not theme_pool.is_empty():
		district_def["loot_pool"] = theme_pool

	if bool(bp.get("has_fuel_pump", false)) or bool(district_def.get("has_fuel_pump", false)):
		var px_pump := _nx_to_world_x(float(bp.get("fuel_pump_nx", 0.200)))
		var py_pump: float = float(nav.get_floor_y_at("room_yard", px_pump))
		var pump_loot := _generate_container_loot(false, rem_pct, rng)
		pump_loot["diesel_jerrycan"] = maxi(1, int(pump_loot.get("diesel_jerrycan", 0)))
		props["prop_loot_pump"] = {
			"id": "prop_loot_pump",
			"type": "loot_container",
			"icon": "fuel",
			"name_key": "SCAV_PROP_FUEL_PUMP",
			"room_id": "room_yard",
			"floor": 0,
			"pos": Vector3(px_pump, py_pump, WALK_Z - 0.15),
			"approach_pos": Vector3(px_pump, py_pump, WALK_Z),
			"marker_pos": Vector3(px_pump, py_pump + 1.24, WALK_Z + 0.16),
			"locked": false,
			"searched": rem_pct <= 1.0,
			"is_fuel_pump": true,
			"holds_blocker_key": false,
			"loot": {} if rem_pct <= 1.0 else pump_loot,
		}
		total_loot_containers += 1
		_attach_prop_hitbox("prop_loot_pump", Vector3(px_pump, py_pump + 0.78, WALK_Z - 0.08), Vector3(1.10, 1.55, 1.0))

	var loot_specs: Array = bp.get("loots", [])
	var locks_assigned := 0
	for idx in range(loot_specs.size()):
		var ls: Dictionary = loot_specs[idx]
		var lid := str(ls["id"])
		var lrid := str(ls["rid"])
		var lx := _nx_to_world_x(float(ls["nx"]))
		var ly: float = float(nav.get_floor_y_at(lrid, lx))
		var is_deepest := (idx == loot_specs.size() - 1)
		var wants_lock := bool(ls.get("lock", false))
		var is_locked := wants_lock and (locks_assigned < rem_locks)
		if is_locked:
			locks_assigned += 1
		var already_empty := (rem_pct <= 1.0) or (float(idx) / float(maxi(1, loot_specs.size())) >= (rem_pct / 100.0) + 0.08)
		var cloot := {} if already_empty else _generate_container_loot_with_theme(is_locked, rem_pct, theme_pool, rng)
		props[lid] = {
			"id": lid,
			"type": "loot_container",
			"icon": str(ls["icon"]),
			"name_key": str(ls["name_key"]),
			"room_id": lrid,
			"floor": int(ls["fl"]),
			"pos": Vector3(lx, ly, WALK_Z - 0.15),
			"approach_pos": Vector3(lx, ly, WALK_Z),
			"marker_pos": Vector3(lx, ly + float(ls.get("dy", 0.96)), WALK_Z + 0.16),
			"locked": is_locked,
			"searched": already_empty,
			"is_fuel_pump": false,
			"holds_blocker_key": holds_city_key and is_deepest,
			"loot": cloot,
		}
		total_loot_containers += 1
		_attach_prop_hitbox(lid, Vector3(lx, ly + 0.65, WALK_Z - 0.08), Vector3(0.92, 1.32, 0.95))

	# 11. Multi-Variant Height-Matched Tripo Zombie Patrol Spawns (placed at Z >= 0.42m strictly in front of Layer 2!)
	var dng := str(district_def.get("danger_level", "medium"))
	var z_target := 2
	match dng:
		"low": z_target = 2
		"medium": z_target = 3
		"high": z_target = 4
		"extreme": z_target = 5
	var z_rooms: Array = bp.get("zombie_rooms", ["room_f0_r1", "room_f1_r1"])
	for zi in range(mini(z_target, z_rooms.size())):
		var zrid := str(z_rooms[zi])
		if not rooms_meta.has(zrid):
			continue
		var zr: Dictionary = rooms_meta[zrid]
		var pmin := float(zr["min_x"]) + 0.28
		var pmax := float(zr["max_x"]) - 0.28
		var zx := lerpf(pmin, pmax, rng.randf_range(0.28, 0.72))
		var zy: float = float(nav.get_floor_y_at(zrid, zx))
		zombie_spawns.append({
			"room_id": zrid,
			"floor": int(zr["floor"]),
			"pos": Vector3(zx, zy, WALK_Z),
			"patrol_min_x": pmin,
			"patrol_max_x": pmax,
		})

	return {
		"bounds": level_bounds,
		"backdrop_rect": active_backdrop_rect,
		"building_rect": active_building_rect,
		"location_id": active_location_id,
		"lighting_theme": active_lighting_theme,
		"spawn_pos": spawn_pos,
		"exit_pos": exit_pos,
		"num_floors": active_num_stories,
		"rooms_per_floor": maxi(3, int(round(float(room_specs.size() - 1) / float(maxi(1, active_num_stories))))),
		"total_loot_containers": total_loot_containers,
	}


func _generate_container_loot_with_theme(
	is_locked: bool,
	rem_pct: float,
	theme_pool: Array,
	rng: RandomNumberGenerator
) -> Dictionary:
	var out := _generate_container_loot(is_locked, rem_pct, rng)
	if not theme_pool.is_empty():
		var pick: Dictionary = theme_pool[rng.randi_range(0, theme_pool.size() - 1)]
		var iid := str(pick.get("id", ""))
		if iid != "" and ItemDB.ITEMS.has(iid):
			var q := rng.randi_range(int(pick.get("min", 1)), maxi(1, int(pick.get("max", 2))))
			out[iid] = maxi(q, int(out.get(iid, 0)))

	# V0.9.0 Location-Authentic Weapon & Ammo Distribution guarantees:
	match active_location_id:
		"police_station":
			if is_locked:
				if rng.randf() < 0.52:
					out["hunting_rifle"] = 1
					out["ammo_rifle"] = maxi(int(out.get("ammo_rifle", 0)), rng.randi_range(2, 4))
				else:
					out["pistol_9mm"] = 1
					out["ammo_9mm"] = maxi(int(out.get("ammo_9mm", 0)), rng.randi_range(3, 5))
				out["gunpowder_casings"] = maxi(int(out.get("gunpowder_casings", 0)), 1)
			elif rng.randf() < 0.55:
				var p_choices: Array = ["ammo_9mm", "ammo_rifle", "combat_knife", "gunpowder_casings", "pistol_9mm"]
				var p_item: String = str(p_choices[rng.randi_range(0, 4)])
				out[p_item] = maxi(int(out.get(p_item, 0)), 2 if p_item.begins_with("ammo_") else 1)
		"supermarket":
			if is_locked:
				out["machete"] = 1
			elif rng.randf() < 0.42:
				var sm_blade: String = "machete" if rng.randf() < 0.38 else "kitchen_knife"
				out[sm_blade] = 1
		"apartment":
			if is_locked:
				if rng.randf() < 0.65:
					out["pistol_9mm"] = 1
					out["ammo_9mm"] = maxi(int(out.get("ammo_9mm", 0)), rng.randi_range(2, 4))
				else:
					out["fire_axe"] = 1
			elif rng.randf() < 0.28:
				var apt_w: String = "fire_axe" if rng.randf() < 0.22 else "kitchen_knife"
				out[apt_w] = 1
		"workshop", "gas_station":
			if is_locked:
				var wk_lock_choices: Array = ["fire_axe", "crowbar", "railway_wrench"]
				var wk_lock: String = str(wk_lock_choices[rng.randi_range(0, 2)])
				out[wk_lock] = 1
				out["gunpowder_casings"] = maxi(int(out.get("gunpowder_casings", 0)), 1)
			elif rng.randf() < 0.36:
				var wk_choices: Array = ["gunpowder_casings", "crowbar", "railway_wrench", "fire_axe"]
				var wk_item: String = str(wk_choices[rng.randi_range(0, 3)])
				out[wk_item] = maxi(int(out.get(wk_item, 0)), 1)
	return out


func _build_exterior_yard_and_rain(bldg_end_x: float, top_roof_y: float, palette: Dictionary, cat: String) -> void:
	var yard_def := {
		"id": "room_yard",
		"floor": 0,
		"min_x": YARD_MIN_X + 0.35,
		"max_x": BUILDING_START_X - 0.32,
		"raw_x0": YARD_MIN_X,
		"raw_x1": BUILDING_START_X,
		"floor_y": BASE_FLOOR_Y,
		"ceiling_y": BASE_FLOOR_Y + 4.5,
		"walk_z": WALK_Z,
		"surface": "gangway_plate",
		"is_exterior": true,
		"is_dark_room": false,
		"has_window": true,
		"name_vi": "Sân ngoài & Lối rút về Đoàn tàu",
		"name_en": "Exterior Yard & Train Exit",
	}
	nav.register_room(yard_def)
	rooms_meta["room_yard"] = yard_def

	var yard_w := BUILDING_START_X - YARD_MIN_X
	var asphalt_mat := _get_weathered_mat("yard_wet_asphalt", 1, Color(0.14, 0.15, 0.16), Color(0.06, 0.06, 0.07), Color(0.22, 0.20, 0.18), 0.58, 1.5, 0.84)
	_add_box(self, Vector3(yard_w + 1.4, 0.28, 3.2), Vector3((YARD_MIN_X + BUILDING_START_X) * 0.5 - 0.4, BASE_FLOOR_Y - 0.14, 0.55), asphalt_mat)

	# Distant ruined skyline & utility pole silhouettes behind the building (Z = -2.6)
	var sil_mat := _get_mat("city_silhouette", Color(0.065, 0.072, 0.084), 0.98)
	var span_w := (bldg_end_x - YARD_MIN_X) + 18.0
	_add_box(self, Vector3(span_w, 0.4, 6.0), Vector3((YARD_MIN_X + bldg_end_x) * 0.5, -0.08, -1.6), asphalt_mat)
	for si in range(6):
		var sx := YARD_MIN_X - 2.0 + float(si) * (span_w / 6.0)
		var sh := 5.5 + float((si * 7) % 5) * 1.4
		_add_box(self, Vector3(4.2, sh, 0.55), Vector3(sx, sh * 0.5, -2.7 - float(si % 2) * 0.8), sil_mat)

	# Dark Silhouettes of Abandoned Rusted Vehicles in the Forecourt / Street Background!
	_build_rusted_vehicle_wreck(Vector3(-15.4, BASE_FLOOR_Y, -0.78), 0.08)
	_build_rusted_vehicle_wreck(Vector3(BUILDING_START_X + 6.5, BASE_FLOOR_Y, -1.45), -0.05)

	# Low Drifting Exterior Mist Strip across wet asphalt & behind shattered ground windows
	var mist_mat := _get_mat("exterior_ground_mist", Color(0.46, 0.50, 0.54, 0.11), 0.9, true, 0.11)
	var mist_q := QuadMesh.new()
	mist_q.size = Vector2(span_w * 0.78, 1.85)
	var mist_mi := MeshInstance3D.new()
	mist_mi.mesh = mist_q
	mist_mi.material_override = mist_mat
	mist_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mist_mi.position = Vector3((YARD_MIN_X + bldg_end_x) * 0.5 - 2.0, BASE_FLOOR_Y + 0.86, -0.58)
	add_child(mist_mi)

	# Driving Exterior Rain Particles (seen outdoors in left entry yard AND through shattered window openings, NEVER inside solid rooms!)
	rain_particles = CPUParticles3D.new()
	rain_particles.name = "ScavengeExteriorRainParticles"
	rain_particles.amount = 64
	rain_particles.lifetime = 0.85
	rain_particles.preprocess = 0.6
	rain_particles.local_coords = true
	rain_particles.position = Vector3((YARD_MIN_X + bldg_end_x) * 0.5 - 1.5, top_roof_y + 1.8, -0.62)
	rain_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain_particles.emission_box_extents = Vector3(span_w * 0.42, 0.2, 0.45)
	rain_particles.direction = Vector3(-0.22, -1.0, 0.0)
	rain_particles.spread = 3.5
	rain_particles.gravity = Vector3(-1.4, -14.5, 0.0)
	rain_particles.initial_velocity_min = 9.5
	rain_particles.initial_velocity_max = 12.5
	var rain_q := QuadMesh.new()
	rain_q.size = Vector2(0.022, 0.52)
	var rain_m := StandardMaterial3D.new()
	rain_m.albedo_color = Color(0.68, 0.74, 0.80, 0.26)
	rain_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rain_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rain_m.cull_mode = BaseMaterial3D.CULL_DISABLED
	rain_q.material = rain_m
	rain_particles.mesh = rain_q
	add_child(rain_particles)

	# Physical Exit Zone at left edge of yard
	var exit_beacon_mat := _get_mat("exit_beacon", Color(0.42, 0.82, 0.50, 0.44), 0.5, true, 0.44)
	var rust_metal: Material = palette["metal"]
	_add_box(self, Vector3(2.4, 0.03, 1.45), Vector3(exit_pos.x, BASE_FLOOR_Y + 0.018, WALK_Z), exit_beacon_mat)
	_add_box(self, Vector3(0.13, 2.38, 0.13), Vector3(exit_pos.x - 0.85, BASE_FLOOR_Y + 1.19, WALK_Z - 0.45), rust_metal)
	_add_box(self, Vector3(0.42, 0.07, 0.10), Vector3(exit_pos.x - 0.68, BASE_FLOOR_Y + 2.30, WALK_Z - 0.45), rust_metal)
	var lantern_mat := _get_mat("exit_lantern", Color(0.95, 0.68, 0.30), 0.4, true)
	_add_box(self, Vector3(0.22, 0.26, 0.22), Vector3(exit_pos.x - 0.54, BASE_FLOOR_Y + 2.16, WALK_Z - 0.45), lantern_mat)

	props["prop_exit_train"] = {
		"id": "prop_exit_train",
		"type": "exit_zone",
		"icon": "door",
		"name_key": "SCAV_PROP_EXIT",
		"room_id": "room_yard",
		"floor": 0,
		"pos": exit_pos,
		"approach_pos": exit_pos,
		"marker_pos": exit_pos + Vector3(0.0, 1.55, 0.25),
		"locked": false,
		"searched": false,
		"loot": {},
	}
	_attach_prop_hitbox("prop_exit_train", exit_pos + Vector3(0.0, 0.95, 0.0), Vector3(2.2, 1.9, 1.4))

	if cat == "gas_station":
		var canopy_mat := _get_weathered_mat("gas_canopy", 3, Color(0.30, 0.22, 0.17), Color(0.10, 0.08, 0.07), Color(0.48, 0.24, 0.12), 0.52, 1.6, 0.86)
		var fascia_mat := _get_weathered_mat("gas_fascia", 3, Color(0.46, 0.25, 0.14), Color(0.14, 0.09, 0.07), Color(0.58, 0.30, 0.14), 0.48, 2.0, 0.84)
		_add_box(self, Vector3(5.8, 0.20, 2.45), Vector3(-13.2, BASE_FLOOR_Y + 3.12, 0.65), canopy_mat)
		_add_box(self, Vector3(5.86, 0.28, 0.08), Vector3(-13.2, BASE_FLOOR_Y + 3.16, 1.86), fascia_mat)
		_add_box(self, Vector3(0.18, 3.12, 0.18), Vector3(-15.1, BASE_FLOOR_Y + 1.56, 0.18), rust_metal)
		_add_box(self, Vector3(0.18, 3.12, 0.18), Vector3(-11.3, BASE_FLOOR_Y + 1.56, 0.18), rust_metal)
		_build_oil_drum(Vector3(-11.15, BASE_FLOOR_Y, 0.12), Color(0.20, 0.28, 0.22))
		_build_oil_drum(Vector3(-11.68, BASE_FLOOR_Y, 0.06), Color(0.42, 0.22, 0.14))
	elif cat == "police_checkpoint":
		_build_sandbag_barricade(Vector3(-11.4, BASE_FLOOR_Y, WALK_Z - 0.36), palette)
	elif cat == "mechanic_yard":
		_build_oil_drum(Vector3(-11.3, BASE_FLOOR_Y, 0.10), Color(0.28, 0.30, 0.32))

	var bldg_w := bldg_end_x - BUILDING_START_X
	var bldg_cx := (BUILDING_START_X + bldg_end_x) * 0.5
	_add_box(self, Vector3(bldg_w + 0.65, 0.28, 2.42), Vector3(bldg_cx, top_roof_y + 0.12, 0.55), palette["slab"])
	_add_box(self, Vector3(bldg_w + 0.78, 0.15, 0.16), Vector3(bldg_cx, top_roof_y + 0.30, 1.72), palette["metal"])


func _build_rusted_vehicle_wreck(base_pos: Vector3, yaw_tilt: float) -> void:
	var wreck := Node3D.new()
	wreck.position = base_pos
	wreck.rotation.y = yaw_tilt
	add_child(wreck)
	var car_mat := _get_weathered_mat("rusted_car_hulk", 3, Color(0.14, 0.15, 0.16), Color(0.05, 0.05, 0.06), Color(0.32, 0.16, 0.10), 0.62, 2.2, 0.88)
	var tire_mat := _get_mat("flat_tire_dark", Color(0.05, 0.05, 0.055), 0.96)
	_add_box(wreck, Vector3(3.35, 0.54, 1.38), Vector3(0.0, 0.40, 0.0), car_mat, Vector3(0.0, 0.0, -0.04))
	_add_box(wreck, Vector3(1.68, 0.52, 1.26), Vector3(-0.10, 0.90, 0.0), car_mat, Vector3(0.0, 0.0, -0.04))
	_add_box(wreck, Vector3(0.56, 0.42, 1.44), Vector3(-1.02, 0.22, 0.0), tire_mat)
	_add_box(wreck, Vector3(0.56, 0.42, 1.44), Vector3(1.04, 0.20, 0.0), tire_mat)


func _build_room_shell(rdef: Dictionary, palette: Dictionary, is_rightmost: bool, fl: int, r_i: int, cat: String) -> void:
	var x0 := float(rdef["raw_x0"])
	var x1 := float(rdef["raw_x1"])
	var cx := (x0 + x1) * 0.5
	var fy := float(rdef["floor_y"])

	# Back wall with peeling plaster, exposed brick shader & broken window with jagged glass shards
	if bool(rdef["has_window"]):
		_add_box(self, Vector3(ROOM_WIDTH, 0.86, 0.16), Vector3(cx, fy + 0.43, -0.42), palette["wall"])
		_add_box(self, Vector3(ROOM_WIDTH, 0.64, 0.16), Vector3(cx, fy + FLOOR_HEIGHT - 0.44, -0.42), palette["wall"])
		_add_box(self, Vector3(1.42, 1.30, 0.16), Vector3(x0 + 0.71, fy + 1.48, -0.42), palette["wall"])
		_add_box(self, Vector3(1.42, 1.30, 0.16), Vector3(x1 - 0.71, fy + 1.48, -0.42), palette["wall"])

		var win_w := ROOM_WIDTH - 2.84
		_add_box(self, Vector3(win_w + 0.16, 0.07, 0.22), Vector3(cx, fy + 0.86, -0.37), palette["trim"])
		_add_box(self, Vector3(0.055, 1.26, 0.08), Vector3(cx, fy + 1.48, -0.39), palette["metal"])
		# Jagged shattered glass shards in window corners (PrismMesh = only 8 tris each!)
		var shard_mat := _get_mat("shattered_glass_shard", Color(0.58, 0.68, 0.74, 0.30), 0.20, true, 0.30)
		_add_prism_shard(self, Vector3(0.46, 0.48, 0.025), Vector3(cx - win_w * 0.36, fy + 1.12, -0.40), shard_mat, 0.35)
		_add_prism_shard(self, Vector3(0.42, 0.52, 0.025), Vector3(cx + win_w * 0.35, fy + 1.86, -0.40), shard_mat, -2.65)
	else:
		_add_box(self, Vector3(ROOM_WIDTH, FLOOR_HEIGHT - 0.12, 0.16), Vector3(cx, fy + (FLOOR_HEIGHT - 0.12) * 0.5, -0.42), palette["wall_dark"])

	# Rotting ceiling joist + hanging wire conduit / fallen ceiling panel in alternating rooms
	if r_i % 2 == 1:
		_add_box(self, Vector3(0.15, 0.16, 2.16), Vector3(cx, fy + FLOOR_HEIGHT - 0.22, 0.55), palette["trim"])
		# Sagging hanging wire conduit
		_add_box(self, Vector3(1.35, 0.025, 0.025), Vector3(cx + 0.45, fy + FLOOR_HEIGHT - 0.42, 0.38), palette["metal"], Vector3(0.0, 0.0, -0.24))
	elif (fl + r_i) % 3 == 0:
		# Angled fallen ceiling panel & floor debris pile
		_add_box(self, Vector3(0.76, 0.04, 0.54), Vector3(cx + 0.75, fy + 0.16, 0.08), palette["slab"], Vector3(0.14, 0.25, -0.36))

	if is_rightmost:
		_add_box(self, Vector3(0.24, FLOOR_HEIGHT, 2.26), Vector3(x1, fy + FLOOR_HEIGHT * 0.5, 0.55), palette["slab"])

	_populate_room_set_dressing(cat, fl, r_i, cx, fy, palette)


func _populate_room_set_dressing(cat: String, fl: int, r_i: int, cx: float, fy: float, palette: Dictionary) -> void:
	if r_i == 1 or (r_i == 3 and fl <= 1) or (fl == 1 and r_i == 2):
		return

	match cat:
		"gas_station":
			if fl == 0 and r_i == 0:
				_add_box(self, Vector3(1.55, 0.88, 0.48), Vector3(cx - 0.55, fy + 0.44, 0.16), palette["trim"])
				_add_box(self, Vector3(1.64, 0.06, 0.54), Vector3(cx - 0.55, fy + 0.90, 0.16), palette["slab"])
				_add_box(self, Vector3(0.36, 0.28, 0.30), Vector3(cx - 0.35, fy + 1.07, 0.16), _get_mat("kiosk_register", Color(0.46, 0.48, 0.44), 0.76))
			elif r_i == 2:
				_build_stocked_metal_shelf(Vector3(cx - 0.65, fy, -0.06), palette, true)
				_build_oil_drum(Vector3(cx + 0.55, fy, 0.05), Color(0.42, 0.22, 0.14))
		"hospital":
			if (fl + r_i) % 2 == 1:
				# Crumbling tilted hospital bed + IV stand
				var bed_x := cx - 0.45
				var steel_m: Material = palette["metal"]
				var sheet_m := _get_weathered_mat("hosp_sheet", 0, Color(0.52, 0.54, 0.50), Color(0.20, 0.16, 0.14), Color(0.42, 0.18, 0.15), 0.55, 2.4, 0.92)
				_add_box(self, Vector3(1.68, 0.14, 0.68), Vector3(bed_x, fy + 0.44, 0.12), sheet_m, Vector3(0.0, 0.0, -0.05))
				_add_box(self, Vector3(0.06, 0.78, 0.68), Vector3(bed_x - 0.84, fy + 0.39, 0.12), steel_m)
				_add_box(self, Vector3(0.06, 0.58, 0.68), Vector3(bed_x + 0.84, fy + 0.29, 0.12), steel_m)
				_add_cyl(self, 0.018, 1.56, 6, Vector3(bed_x - 1.05, fy + 0.78, 0.08), steel_m)
		"apartments":
			if r_i % 2 == 0:
				var couch_m := _get_weathered_mat("apt_couch", 0, Color(0.30, 0.21, 0.17), Color(0.10, 0.08, 0.07), Color(0.38, 0.28, 0.20), 0.54, 2.2, 0.94)
				_add_box(self, Vector3(1.52, 0.34, 0.58), Vector3(cx - 0.45, fy + 0.20, 0.14), couch_m)
				_add_box(self, Vector3(1.52, 0.48, 0.16), Vector3(cx - 0.45, fy + 0.58, -0.06), couch_m)
				# Overturned wooden side table / chair beside couch
				_add_box(self, Vector3(0.58, 0.06, 0.48), Vector3(cx + 0.62, fy + 0.26, 0.18), palette["trim"], Vector3(0.22, 0.15, -1.12))
			else:
				_add_box(self, Vector3(0.96, 1.78, 0.44), Vector3(cx - 0.55, fy + 0.89, -0.04), palette["trim"], Vector3(0.0, 0.0, 0.03))
		"supermarket":
			if fl == 0 and r_i == 0:
				_add_box(self, Vector3(1.75, 0.82, 0.52), Vector3(cx - 0.45, fy + 0.41, 0.18), palette["trim"])
				_add_box(self, Vector3(0.34, 0.28, 0.30), Vector3(cx + 0.14, fy + 0.96, 0.18), _get_mat("kiosk_register", Color(0.46, 0.48, 0.44), 0.76))
			else:
				_build_stocked_metal_shelf(Vector3(cx - 0.55, fy, -0.04), palette, true)
		"mechanic_yard":
			_add_box(self, Vector3(1.56, 0.08, 0.54), Vector3(cx - 0.50, fy + 0.84, 0.10), palette["trim"])
			_add_box(self, Vector3(0.10, 0.82, 0.48), Vector3(cx - 1.20, fy + 0.41, 0.10), palette["metal"])
			_add_box(self, Vector3(0.10, 0.82, 0.48), Vector3(cx + 0.20, fy + 0.41, 0.10), palette["metal"])
			_add_box(self, Vector3(1.36, 0.64, 0.04), Vector3(cx - 0.50, fy + 1.38, -0.30), palette["trim"])
		"police_checkpoint":
			if fl == 0 and r_i == 2:
				for bi in range(4):
					_add_box(self, Vector3(0.04, 2.25, 0.04), Vector3(cx - 0.78 + float(bi) * 0.36, fy + 1.12, 0.12), palette["metal"])
				_add_box(self, Vector3(1.35, 0.06, 0.06), Vector3(cx - 0.24, fy + 1.95, 0.12), palette["metal"])
			elif r_i == 0:
				_build_sandbag_barricade(Vector3(cx - 0.55, fy, 0.16), palette)


func _build_stocked_metal_shelf(base_pos: Vector3, palette: Dictionary, broken_tilt: bool = false) -> void:
	var tilt := Vector3(0.0, 0.0, -0.06) if broken_tilt else Vector3.ZERO
	_add_box(self, Vector3(1.32, 1.64, 0.05), base_pos + Vector3(0.0, 0.82, -0.18), palette["metal"], tilt)
	for si in range(3):
		var sy := 0.38 + float(si) * 0.52
		var s_rot := Vector3(0.0, 0.0, -0.14) if (broken_tilt and si == 1) else Vector3.ZERO
		_add_box(self, Vector3(1.34, 0.05, 0.38), base_pos + Vector3(0.0, sy, 0.0), palette["metal"], s_rot)
	var crate_m := _get_mat("shelf_boxes", Color(0.38, 0.29, 0.20), 0.92)
	_add_box(self, Vector3(0.34, 0.22, 0.24), base_pos + Vector3(-0.34, 0.52, 0.02), crate_m)
	_add_box(self, Vector3(0.24, 0.18, 0.20), base_pos + Vector3(0.42, 0.09, 0.24), _get_mat("shelf_cans", Color(0.46, 0.22, 0.16), 0.86), Vector3(0.2, 0.4, 0.3))


func _build_oil_drum(base_pos: Vector3, col: Color) -> void:
	var dmat := _get_weathered_mat("drum_" + str(col.to_html(false)), 3, col, Color(0.07, 0.07, 0.06), Color(0.44, 0.22, 0.12), 0.54, 2.4, 0.84)
	_add_cyl(self, 0.25, 0.84, 8, base_pos + Vector3(0.0, 0.42, 0.0), dmat)


func _build_sandbag_barricade(base_pos: Vector3, _palette: Dictionary) -> void:
	var sb_mat := _get_weathered_mat("sandbag_burlap", 0, Color(0.36, 0.33, 0.26), Color(0.14, 0.12, 0.10), Color(0.28, 0.25, 0.19), 0.48, 3.0, 0.96)
	_add_box(self, Vector3(0.56, 0.22, 0.34), base_pos + Vector3(-0.30, 0.11, 0.0), sb_mat)
	_add_box(self, Vector3(0.56, 0.22, 0.34), base_pos + Vector3(0.30, 0.11, 0.0), sb_mat)
	_add_box(self, Vector3(0.58, 0.22, 0.32), base_pos + Vector3(0.0, 0.33, 0.0), sb_mat)


func _build_upper_balcony_railing(x_start: float, x_end: float, fy: float, palette: Dictionary) -> void:
	var span := x_end - x_start
	if span <= 0.45:
		return
	var cx := (x_start + x_end) * 0.5
	var rz := WALK_Z + 0.36
	var rail_h := 0.92
	_add_box(self, Vector3(span, 0.045, 0.045), Vector3(cx, fy + rail_h, rz), palette["metal"])
	_add_box(self, Vector3(span, 0.035, 0.035), Vector3(cx, fy + rail_h * 0.52, rz), palette["metal"])
	for pi in range(3):
		var px := lerpf(x_start + 0.06, x_end - 0.06, float(pi) / 2.0)
		_add_box(self, Vector3(0.04, rail_h, 0.04), Vector3(px, fy + rail_h * 0.5, rz), palette["metal"])


func _build_door_assembly(door_id: String, dx: float, fy: float, state: String, palette: Dictionary) -> void:
	var lintel_h := FLOOR_HEIGHT - 1.92
	_add_box(self, Vector3(0.22, lintel_h, 2.22), Vector3(dx, fy + 1.92 + lintel_h * 0.5, 0.55), palette["slab"])
	_add_box(self, Vector3(0.22, 1.92, 0.68), Vector3(dx, fy + 0.96, -0.08), palette["slab"])
	_add_box(self, Vector3(0.22, 1.92, 0.32), Vector3(dx, fy + 0.96, 1.48), palette["slab"])
	_add_box(self, Vector3(0.26, 0.09, 1.18), Vector3(dx, fy + 1.93, 0.80), palette["trim"])

	var hinge := Node3D.new()
	hinge.position = Vector3(dx, fy, 0.28)
	add_child(hinge)
	var door_mat := _get_weathered_mat("door_wood_panel", 1, Color(0.28, 0.21, 0.16), Color(0.10, 0.08, 0.06), Color(0.38, 0.26, 0.18), 0.52, 2.2, 0.90)
	_add_box(hinge, Vector3(0.085, 1.86, 1.02), Vector3(0.0, 0.93, 0.51), door_mat)
	_add_box(hinge, Vector3(0.12, 0.12, 0.06), Vector3(0.0, 0.92, 0.90), palette["metal"])

	var lock_node: Node3D = null
	if state == "locked":
		lock_node = Node3D.new()
		lock_node.position = Vector3(dx, fy + 1.02, WALK_Z)
		add_child(lock_node)
		_add_box(lock_node, Vector3(0.24, 0.12, 0.66), Vector3.ZERO, _get_mat("lock_red", Color(0.74, 0.22, 0.16), 0.72))

	var rub_node: Node3D = null
	if state == "rubble":
		rub_node = Node3D.new()
		rub_node.position = Vector3(dx, fy, WALK_Z)
		add_child(rub_node)
		_add_box(rub_node, Vector3(0.88, 0.54, 0.96), Vector3(0.0, 0.27, 0.0), palette["slab"])
		_add_box(rub_node, Vector3(0.60, 0.48, 0.72), Vector3(0.08, 0.64, -0.05), palette["wall_dark"])
		_add_box(rub_node, Vector3(0.95, 0.09, 0.12), Vector3(-0.04, 0.56, 0.22), palette["trim"], Vector3(0.15, 0.22, 0.48))

	door_visuals[door_id] = {
		"hinge": hinge,
		"lock_bar": lock_node,
		"rubble": rub_node,
	}
	update_door_visual(door_id, state)

	var d_rec: Dictionary = nav.doors[door_id]
	var prop_id := "prop_" + door_id
	props[prop_id] = {
		"id": prop_id,
		"type": "door",
		"door_id": door_id,
		"icon": "door",
		"name_key": "SCAV_PROP_DOOR",
		"room_id": str(d_rec["room_a"]),
		"room_b": str(d_rec["room_b"]),
		"floor": int(d_rec["floor"]),
		"pos": Vector3(dx, fy, WALK_Z),
		"approach_pos": Vector3(dx - 0.48, fy, WALK_Z),
		"approach_pos_right": Vector3(dx + 0.48, fy, WALK_Z),
		"marker_pos": Vector3(dx, fy + 1.26, WALK_Z + 0.35),
		"locked": (state == "locked"),
		"searched": false,
		"loot": {},
	}
	_attach_prop_hitbox(prop_id, Vector3(dx, fy + 0.96, WALK_Z), Vector3(0.75, 1.9, 1.2))


func update_door_visual(door_id: String, state: String) -> void:
	if not door_visuals.has(door_id):
		return
	var vis: Dictionary = door_visuals[door_id]
	var hinge: Node3D = vis["hinge"]
	var lock_bar: Node3D = vis.get("lock_bar")
	var rubble: Node3D = vis.get("rubble")

	if state == "rubble":
		hinge.visible = false
		if lock_bar != null:
			lock_bar.visible = false
		if rubble != null:
			rubble.visible = true
	elif state == "open":
		hinge.visible = true
		hinge.rotation.y = -1.28
		if lock_bar != null:
			lock_bar.visible = false
		if rubble != null:
			rubble.visible = false
	elif state == "locked":
		hinge.visible = true
		hinge.rotation.y = 0.0
		if lock_bar != null:
			lock_bar.visible = true
		if rubble != null:
			rubble.visible = false
	else:
		hinge.visible = true
		hinge.rotation.y = 0.0
		if lock_bar != null:
			lock_bar.visible = false
		if rubble != null:
			rubble.visible = false

	var prop_id := "prop_" + door_id
	if props.has(prop_id):
		props[prop_id]["locked"] = (state == "locked")


func _build_connected_staircase_mesh(bot: Vector3, top: Vector3, palette: Dictionary) -> void:
	var dx := top.x - bot.x
	var dy := top.y - bot.y
	var diag_len := sqrt(dx * dx + dy * dy)
	var angle_z := atan2(dy, dx)
	var mid_xy := (bot + top) * 0.5
	var stair_z := WALK_Z - 0.24

	_add_box(self, Vector3(diag_len + 0.24, 0.15, 0.07), Vector3(mid_xy.x, mid_xy.y - 0.07, stair_z - 0.30), palette["metal"], Vector3(0.0, 0.0, angle_z))
	_add_box(self, Vector3(diag_len + 0.24, 0.15, 0.07), Vector3(mid_xy.x, mid_xy.y - 0.07, stair_z + 0.30), palette["metal"], Vector3(0.0, 0.0, angle_z))

	var steps := 8
	var step_w := (absf(dx) / float(steps)) + 0.08
	for i in range(steps):
		var t := (float(i) + 0.5) / float(steps)
		var pt := bot.lerp(top, t)
		_add_box(self, Vector3(step_w, 0.065, 0.64), Vector3(pt.x, pt.y, stair_z), palette["trim"])

	var rail_h := 0.88
	_add_box(self, Vector3(diag_len + 0.16, 0.045, 0.045), Vector3(mid_xy.x, mid_xy.y + rail_h, stair_z + 0.31), palette["metal"], Vector3(0.0, 0.0, angle_z))
	for pi in range(3):
		var pt_p := bot.lerp(top, float(pi) / 2.0)
		_add_box(self, Vector3(0.04, rail_h, 0.04), Vector3(pt_p.x, pt_p.y + rail_h * 0.5, stair_z + 0.31), palette["metal"])


func _build_ladder_mesh(bot: Vector3, top: Vector3, palette: Dictionary) -> void:
	var h := (top.y - bot.y) + 0.42
	var mid_y := bot.y + h * 0.5
	var lx := (bot.x + top.x) * 0.5
	var lz := WALK_Z - 0.28
	_add_box(self, Vector3(0.055, h, 0.055), Vector3(lx - 0.19, mid_y, lz), palette["metal"])
	_add_box(self, Vector3(0.055, h, 0.055), Vector3(lx + 0.19, mid_y, lz), palette["metal"])
	_add_box(self, Vector3(0.44, 0.05, 0.16), Vector3(lx, bot.y + 0.35, lz - 0.06), palette["metal"])
	_add_box(self, Vector3(0.44, 0.05, 0.16), Vector3(lx, top.y - 0.25, lz - 0.06), palette["metal"])
	for ri in range(7):
		var ry := lerpf(bot.y + 0.28, top.y - 0.10, float(ri) / 6.0)
		_add_box(self, Vector3(0.40, 0.038, 0.045), Vector3(lx, ry, lz), palette["metal"])


func _populate_hiding_spots_and_loot(num_floors: int, rooms_per_floor: int, cat: String, palette: Dictionary, rng: RandomNumberGenerator) -> void:
	var rem_pct := clampf(float(district_def.get("loot_remaining_pct", 100.0)), 0.0, 100.0)
	var rem_locks := maxi(0, int(district_def.get("locked_containers", 1)))
	var holds_city_key := bool(district_def.get("clears_city_blocker", false))
	var has_pump := bool(district_def.get("has_fuel_pump", false))

	var hide_idx := 0
	for fl in range(num_floors):
		for r_i in range(rooms_per_floor):
			if (r_i == 1 or r_i == 3) and hide_idx < 5:
				var rid := "room_f%d_r%d" % [fl, r_i]
				var rdef: Dictionary = rooms_meta[rid]
				var hx := lerpf(float(rdef["min_x"]) + 0.9, float(rdef["max_x"]) - 0.9, 0.28)
				var hy := float(rdef["floor_y"])
				var hid := "prop_hide_%d" % hide_idx
				hide_idx += 1

				var shadow_mat := _get_mat("hide_alcove", Color(0.018, 0.020, 0.026), 0.98)
				_add_box(self, Vector3(0.96, 1.80, 0.34), Vector3(hx, hy + 0.90, -0.18), shadow_mat)
				_add_box(self, Vector3(0.10, 1.82, 0.22), Vector3(hx - 0.48, hy + 0.91, -0.08), palette["trim"])
				_add_box(self, Vector3(0.10, 1.82, 0.22), Vector3(hx + 0.48, hy + 0.91, -0.08), palette["trim"])
				_add_box(self, Vector3(1.06, 0.10, 0.24), Vector3(hx, hy + 1.82, -0.08), palette["trim"])

				props[hid] = {
					"id": hid,
					"type": "hiding_spot",
					"icon": "rest",
					"name_key": "SCAV_PROP_HIDE",
					"room_id": rid,
					"floor": fl,
					"pos": Vector3(hx, hy, WALK_Z - 0.16),
					"approach_pos": Vector3(hx, hy, WALK_Z),
					"marker_pos": Vector3(hx, hy + 1.38, WALK_Z + 0.18),
					"locked": false,
					"searched": false,
					"loot": {},
				}
				_attach_prop_hitbox(hid, Vector3(hx, hy + 0.86, WALK_Z - 0.05), Vector3(1.0, 1.75, 0.95))

	if has_pump:
		var px := -13.1
		var py := BASE_FLOOR_Y
		_build_twin_fuel_dispenser_mesh(Vector3(px, py, WALK_Z - 0.28), palette)
		var pump_loot := _generate_container_loot(false, rem_pct, rng)
		pump_loot["diesel_jerrycan"] = maxi(1, int(pump_loot.get("diesel_jerrycan", 0)))
		var pid_pump := "prop_loot_pump"
		props[pid_pump] = {
			"id": pid_pump,
			"type": "loot_container",
			"icon": "fuel",
			"name_key": "SCAV_PROP_FUEL_PUMP",
			"room_id": "room_yard",
			"floor": 0,
			"pos": Vector3(px, py, WALK_Z - 0.20),
			"approach_pos": Vector3(px, py, WALK_Z),
			"marker_pos": Vector3(px, py + 1.66, WALK_Z + 0.18),
			"locked": false,
			"searched": rem_pct <= 1.0,
			"is_fuel_pump": true,
			"holds_blocker_key": false,
			"loot": {} if rem_pct <= 1.0 else pump_loot,
		}
		total_loot_containers += 1
		_attach_prop_hitbox(pid_pump, Vector3(px, py + 0.82, WALK_Z - 0.12), Vector3(1.15, 1.65, 1.0))

	var container_slots: Array[Dictionary] = []
	for fl in range(num_floors):
		for r_i in range(rooms_per_floor):
			if (fl + r_i) % 2 == 0 or (fl == num_floors - 1 and r_i == rooms_per_floor - 1):
				container_slots.append({"fl": fl, "r_i": r_i})

	for idx in range(container_slots.size()):
		var sl: Dictionary = container_slots[idx]
		var fl := int(sl["fl"])
		var r_i := int(sl["r_i"])
		var rid := "room_f%d_r%d" % [fl, r_i]
		var rdef: Dictionary = rooms_meta[rid]
		var is_deepest := (idx == container_slots.size() - 1)
		var is_locked := (is_deepest and rem_locks > 0) or (idx == container_slots.size() - 2 and rem_locks >= 2)
		var lx := lerpf(float(rdef["min_x"]) + 0.85, float(rdef["max_x"]) - 0.85, 0.74)
		var ly := float(rdef["floor_y"])
		var lid := "prop_loot_%d" % idx

		_build_loot_prop_mesh(cat, is_locked, Vector3(lx, ly, WALK_Z - 0.28), palette)

		var already_empty := (rem_pct <= 1.0) or (float(idx) / float(maxi(1, container_slots.size())) >= (rem_pct / 100.0) + 0.08)
		var cloot := {} if already_empty else _generate_container_loot(is_locked, rem_pct, rng)
		var key_here := holds_city_key and is_deepest

		var name_k := "SCAV_PROP_CABINET"
		var icon_k := "storage"
		match cat:
			"hospital":
				name_k = "SCAV_PROP_MED_LOCKER"
				icon_k = "medical"
			"gas_station":
				name_k = "SCAV_PROP_OIL_SHELF"
				icon_k = "fuel"
			"mechanic_yard":
				name_k = "SCAV_PROP_TOOL_CRIB"
				icon_k = "craft"
			"police_checkpoint":
				name_k = "SCAV_PROP_ARMORY_BOX"
				icon_k = "storage"
			"supermarket":
				name_k = "SCAV_PROP_GROCERY_RACK"
				icon_k = "eat"

		props[lid] = {
			"id": lid,
			"type": "loot_container",
			"icon": icon_k,
			"name_key": name_k,
			"room_id": rid,
			"floor": fl,
			"pos": Vector3(lx, ly, WALK_Z - 0.20),
			"approach_pos": Vector3(lx, ly, WALK_Z),
			"marker_pos": Vector3(lx, ly + 1.32, WALK_Z + 0.18),
			"locked": is_locked,
			"searched": already_empty,
			"is_fuel_pump": false,
			"holds_blocker_key": key_here,
			"loot": cloot,
		}
		total_loot_containers += 1
		_attach_prop_hitbox(lid, Vector3(lx, ly + 0.68, WALK_Z - 0.12), Vector3(0.95, 1.38, 0.95))


func _build_twin_fuel_dispenser_mesh(base_pos: Vector3, palette: Dictionary) -> void:
	_add_box(self, Vector3(1.64, 0.12, 0.72), base_pos + Vector3(0.0, 0.06, 0.0), palette["slab"])
	var pump_body_m := _get_weathered_mat("fuel_dispenser_body", 3, Color(0.54, 0.25, 0.14), Color(0.12, 0.08, 0.07), Color(0.40, 0.19, 0.10), 0.56, 2.2, 0.84)
	_add_box(self, Vector3(0.96, 1.46, 0.44), base_pos + Vector3(0.0, 0.85, 0.0), pump_body_m)
	_add_box(self, Vector3(1.04, 0.12, 0.50), base_pos + Vector3(0.0, 1.60, 0.0), palette["metal"])
	var dial_m := _get_mat("pump_dial_face", Color(0.70, 0.68, 0.58), 0.6)
	_add_box(self, Vector3(0.32, 0.24, 0.04), base_pos + Vector3(-0.22, 1.24, 0.23), dial_m)
	_add_box(self, Vector3(0.32, 0.24, 0.04), base_pos + Vector3(0.22, 1.24, 0.23), dial_m)
	var hose_m := _get_mat("pump_hose_rubber", Color(0.06, 0.06, 0.07), 0.92)
	_add_box(self, Vector3(0.08, 0.22, 0.14), base_pos + Vector3(0.52, 1.04, 0.06), palette["metal"])
	_add_box(self, Vector3(0.045, 0.72, 0.045), base_pos + Vector3(0.55, 0.68, 0.10), hose_m, Vector3(0.0, 0.0, 0.12))
	_add_box(self, Vector3(0.08, 0.22, 0.14), base_pos + Vector3(-0.52, 1.04, 0.06), palette["metal"])
	_add_box(self, Vector3(0.045, 0.72, 0.045), base_pos + Vector3(-0.55, 0.68, 0.10), hose_m, Vector3(0.0, 0.0, -0.12))


func _build_loot_prop_mesh(cat: String, is_locked: bool, base_pos: Vector3, palette: Dictionary) -> void:
	var cmat: Material = palette["prop_mat"]
	if is_locked:
		var safe_m := _get_weathered_mat("locked_steel_safe", 3, Color(0.22, 0.25, 0.28), Color(0.08, 0.09, 0.10), Color(0.42, 0.22, 0.12), 0.50, 2.5, 0.78)
		_add_box(self, Vector3(0.86, 1.06, 0.48), base_pos + Vector3(0.0, 0.53, 0.0), safe_m)
		_add_box(self, Vector3(0.76, 0.94, 0.04), base_pos + Vector3(0.0, 0.53, 0.25), palette["metal"])
		_add_box(self, Vector3(0.18, 0.18, 0.06), base_pos + Vector3(0.22, 0.56, 0.28), _get_mat("lock_red", Color(0.74, 0.22, 0.16), 0.72))
	elif cat == "hospital":
		_add_box(self, Vector3(0.82, 1.38, 0.42), base_pos + Vector3(0.0, 0.69, 0.0), cmat)
		_add_box(self, Vector3(0.70, 0.54, 0.03), base_pos + Vector3(0.0, 1.02, 0.22), _get_mat("shattered_glass_shard", Color(0.58, 0.68, 0.74, 0.30), 0.20, true, 0.30))
		var cross_m := _get_mat("med_cross", Color(0.76, 0.20, 0.18), 0.7)
		_add_box(self, Vector3(0.24, 0.07, 0.03), base_pos + Vector3(0.0, 0.44, 0.22), cross_m)
		_add_box(self, Vector3(0.07, 0.24, 0.03), base_pos + Vector3(0.0, 0.44, 0.22), cross_m)
	elif cat in ["gas_station", "supermarket"]:
		_build_stocked_metal_shelf(base_pos, palette, false)
	elif cat == "mechanic_yard":
		var chest_m := _get_weathered_mat("mech_tool_chest", 3, Color(0.46, 0.19, 0.15), Color(0.11, 0.08, 0.07), Color(0.38, 0.20, 0.12), 0.56, 2.6, 0.82)
		_add_box(self, Vector3(0.92, 0.98, 0.46), base_pos + Vector3(0.0, 0.49, 0.0), chest_m)
		_add_box(self, Vector3(0.80, 0.06, 0.04), base_pos + Vector3(0.0, 0.76, 0.24), palette["metal"])
		_add_box(self, Vector3(0.80, 0.06, 0.04), base_pos + Vector3(0.0, 0.50, 0.24), palette["metal"])
	else:
		_add_box(self, Vector3(0.90, 1.18, 0.44), base_pos + Vector3(0.0, 0.59, 0.0), cmat)
		_add_box(self, Vector3(0.96, 0.07, 0.48), base_pos + Vector3(0.0, 1.20, 0.0), palette["trim"])
		_add_box(self, Vector3(0.04, 1.04, 0.04), base_pos + Vector3(0.0, 0.58, 0.23), palette["slab"])


func _generate_container_loot(use_locked_pool: bool, rem_pct: float, rng: RandomNumberGenerator) -> Dictionary:
	var pool: Array = district_def.get("locked_loot_pool" if use_locked_pool else "loot_pool", district_def.get("loot_pool", []))
	var out: Dictionary = {}
	if pool.is_empty():
		out["scrap_materials"] = 2
		return out
	var rolls := 3 if use_locked_pool else 2
	var scale := clampf(rem_pct / 100.0, 0.45, 1.0)
	var total_w := 0.0
	for e in pool:
		total_w += float(e.get("weight", 10.0))
	for _r in range(rolls):
		var pick_v := rng.randf_range(0.0, maxf(1.0, total_w))
		var acc := 0.0
		var chosen: Dictionary = pool[0]
		for e in pool:
			acc += float(e.get("weight", 10.0))
			if pick_v <= acc:
				chosen = e
				break
		var iid := str(chosen.get("id", "scrap_materials"))
		var q := maxi(1, int(round(float(rng.randi_range(int(chosen.get("min", 1)), int(chosen.get("max", 2)))) * scale)))
		if iid in ["diesel_jerrycan", "crowbar", "railway_wrench", "mechanical_tools", "backpack"]:
			q = clampi(q, 1, 2)
		out[iid] = int(out.get(iid, 0)) + q
	return out


func _plan_zombie_spawns(num_floors: int, rooms_per_floor: int, rng: RandomNumberGenerator) -> void:
	var dng := str(district_def.get("danger_level", "medium"))
	var target_count := 2
	match dng:
		"low": target_count = 2
		"medium": target_count = 3
		"high": target_count = 4
		"extreme": target_count = 5

	var candidate_rooms: Array[Dictionary] = []
	for fl in range(num_floors):
		for r_i in range(rooms_per_floor):
			if fl == 0 and r_i == 0:
				continue
			var rid := "room_f%d_r%d" % [fl, r_i]
			candidate_rooms.append(rooms_meta[rid])

	for zi in range(mini(target_count, candidate_rooms.size())):
		var idx := int((zi * 2 + 1) % candidate_rooms.size())
		var rdef: Dictionary = candidate_rooms[idx]
		var min_x := float(rdef["min_x"]) + 0.45
		var max_x := float(rdef["max_x"]) - 0.45
		var zx := lerpf(min_x, max_x, rng.randf_range(0.25, 0.75))
		zombie_spawns.append({
			"room_id": str(rdef["id"]),
			"floor": int(rdef["floor"]),
			"pos": Vector3(zx, float(rdef["floor_y"]), WALK_Z - 0.05),
			"patrol_min_x": min_x,
			"patrol_max_x": max_x,
		})


func _attach_prop_hitbox(prop_id: String, center_pos: Vector3, box_sz: Vector3) -> void:
	var area := Area3D.new()
	area.name = "Hit_" + prop_id
	area.collision_layer = 2
	area.collision_mask = 0
	area.position = center_pos
	area.set_meta("scavenge_prop_id", prop_id)
	add_child(area)

	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = box_sz
	cs.shape = bs
	area.add_child(cs)


func _add_box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _add_prism_shard(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material, rot_z: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.left_to_right = 0.25
	pm.size = sz
	mi.mesh = pm
	mi.material_override = mat
	mi.position = pos
	mi.rotation.z = rot_z
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _add_cyl(parent: Node3D, r: float, h: float, segs: int, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = h
	cm.radial_segments = segs
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _get_category_palette(cat: String) -> Dictionary:
	# Desaturated olive / amber / charcoal grim TWOM horror palettes matching output_b767bd_7.jpg
	var shared_metal := _get_weathered_mat("rust_iron_beam", 3, Color(0.24, 0.24, 0.25), Color(0.08, 0.075, 0.07), Color(0.42, 0.21, 0.11), 0.56, 2.2, 0.84)
	match cat:
		"hospital":
			return {
				"wall": _get_weathered_mat("hosp_wall", 0, Color(0.36, 0.40, 0.38), Color(0.11, 0.13, 0.12), Color(0.34, 0.22, 0.16), 0.50, 1.85, 0.90),
				"wall_dark": _get_weathered_mat("hosp_wall_d", 0, Color(0.25, 0.28, 0.27), Color(0.08, 0.09, 0.09), Color(0.26, 0.18, 0.14), 0.56, 1.85, 0.93),
				"floor": _get_weathered_mat("hosp_tile", 1, Color(0.33, 0.35, 0.34), Color(0.11, 0.12, 0.11), Color(0.26, 0.27, 0.26), 0.50, 2.2, 0.82),
				"slab": _get_weathered_mat("hosp_slab", 2, Color(0.20, 0.21, 0.22), Color(0.08, 0.08, 0.09), Color(0.30, 0.20, 0.14), 0.52, 1.6, 0.95),
				"trim": _get_weathered_mat("hosp_trim", 3, Color(0.24, 0.30, 0.29), Color(0.09, 0.11, 0.11), Color(0.38, 0.22, 0.13), 0.44, 2.0, 0.86),
				"metal": shared_metal,
				"prop_mat": _get_weathered_mat("hosp_prop", 0, Color(0.58, 0.62, 0.59), Color(0.20, 0.22, 0.20), Color(0.40, 0.32, 0.26), 0.44, 2.4, 0.84),
			}
		"gas_station":
			return {
				"wall": _get_weathered_mat("gas_wall", 0, Color(0.38, 0.36, 0.32), Color(0.11, 0.10, 0.09), Color(0.40, 0.22, 0.14), 0.54, 1.85, 0.91),
				"wall_dark": _get_weathered_mat("gas_wall_d", 0, Color(0.26, 0.25, 0.22), Color(0.08, 0.08, 0.07), Color(0.32, 0.19, 0.13), 0.58, 1.85, 0.94),
				"floor": _get_weathered_mat("gas_tile", 1, Color(0.28, 0.28, 0.26), Color(0.09, 0.09, 0.08), Color(0.24, 0.22, 0.20), 0.56, 2.0, 0.86),
				"slab": _get_weathered_mat("gas_slab", 2, Color(0.19, 0.19, 0.20), Color(0.07, 0.07, 0.08), Color(0.32, 0.20, 0.14), 0.54, 1.6, 0.95),
				"trim": _get_weathered_mat("gas_trim", 3, Color(0.40, 0.25, 0.15), Color(0.12, 0.09, 0.07), Color(0.48, 0.24, 0.11), 0.48, 2.0, 0.86),
				"metal": shared_metal,
				"prop_mat": _get_weathered_mat("gas_prop", 3, Color(0.36, 0.29, 0.22), Color(0.11, 0.09, 0.08), Color(0.44, 0.22, 0.12), 0.50, 2.2, 0.86),
			}
		"mechanic_yard":
			return {
				"wall": _get_weathered_mat("mech_wall", 0, Color(0.33, 0.31, 0.29), Color(0.10, 0.09, 0.08), Color(0.40, 0.22, 0.14), 0.58, 1.75, 0.93),
				"wall_dark": _get_weathered_mat("mech_wall_d", 0, Color(0.23, 0.22, 0.21), Color(0.07, 0.07, 0.07), Color(0.32, 0.18, 0.12), 0.62, 1.75, 0.95),
				"floor": _get_weathered_mat("mech_floor", 1, Color(0.24, 0.25, 0.25), Color(0.08, 0.08, 0.08), Color(0.32, 0.20, 0.14), 0.58, 2.0, 0.88),
				"slab": _get_weathered_mat("mech_slab", 2, Color(0.18, 0.19, 0.20), Color(0.07, 0.07, 0.08), Color(0.30, 0.19, 0.13), 0.56, 1.6, 0.95),
				"trim": _get_weathered_mat("mech_trim", 1, Color(0.33, 0.27, 0.21), Color(0.11, 0.09, 0.07), Color(0.42, 0.24, 0.14), 0.50, 2.2, 0.88),
				"metal": shared_metal,
				"prop_mat": _get_weathered_mat("mech_prop", 3, Color(0.28, 0.32, 0.36), Color(0.09, 0.10, 0.11), Color(0.42, 0.22, 0.12), 0.52, 2.2, 0.84),
			}
		"police_checkpoint":
			return {
				"wall": _get_weathered_mat("pol_wall", 0, Color(0.32, 0.34, 0.37), Color(0.10, 0.11, 0.12), Color(0.34, 0.21, 0.15), 0.52, 1.85, 0.92),
				"wall_dark": _get_weathered_mat("pol_wall_d", 0, Color(0.22, 0.23, 0.26), Color(0.07, 0.08, 0.09), Color(0.26, 0.18, 0.14), 0.56, 1.85, 0.95),
				"floor": _get_weathered_mat("pol_floor", 1, Color(0.26, 0.27, 0.29), Color(0.09, 0.09, 0.10), Color(0.24, 0.24, 0.25), 0.52, 2.1, 0.86),
				"slab": _get_weathered_mat("pol_slab", 2, Color(0.19, 0.20, 0.22), Color(0.07, 0.07, 0.08), Color(0.28, 0.20, 0.15), 0.52, 1.6, 0.95),
				"trim": _get_weathered_mat("pol_trim", 3, Color(0.26, 0.29, 0.34), Color(0.09, 0.10, 0.12), Color(0.38, 0.22, 0.13), 0.46, 2.0, 0.86),
				"metal": shared_metal,
				"prop_mat": _get_weathered_mat("pol_prop", 3, Color(0.24, 0.28, 0.24), Color(0.08, 0.10, 0.08), Color(0.38, 0.21, 0.12), 0.48, 2.2, 0.84),
			}
		"supermarket":
			return {
				"wall": _get_weathered_mat("mkt_wall", 0, Color(0.39, 0.38, 0.34), Color(0.12, 0.11, 0.10), Color(0.38, 0.23, 0.16), 0.50, 1.85, 0.91),
				"wall_dark": _get_weathered_mat("mkt_wall_d", 0, Color(0.27, 0.26, 0.24), Color(0.08, 0.08, 0.08), Color(0.30, 0.19, 0.14), 0.56, 1.85, 0.94),
				"floor": _get_weathered_mat("mkt_tile", 1, Color(0.34, 0.33, 0.30), Color(0.11, 0.11, 0.10), Color(0.28, 0.27, 0.24), 0.52, 2.4, 0.84),
				"slab": _get_weathered_mat("mkt_slab", 2, Color(0.20, 0.20, 0.21), Color(0.08, 0.08, 0.08), Color(0.32, 0.21, 0.14), 0.52, 1.6, 0.95),
				"trim": _get_weathered_mat("mkt_trim", 3, Color(0.28, 0.35, 0.27), Color(0.10, 0.12, 0.09), Color(0.42, 0.24, 0.13), 0.46, 2.0, 0.86),
				"metal": shared_metal,
				"prop_mat": _get_weathered_mat("mkt_prop", 1, Color(0.36, 0.32, 0.26), Color(0.12, 0.11, 0.09), Color(0.44, 0.30, 0.18), 0.48, 2.2, 0.88),
			}
		_:
			return {
				"wall": _get_weathered_mat("apt_wall", 0, Color(0.37, 0.33, 0.29), Color(0.11, 0.09, 0.08), Color(0.40, 0.22, 0.14), 0.54, 1.85, 0.92),
				"wall_dark": _get_weathered_mat("apt_wall_d", 0, Color(0.25, 0.23, 0.21), Color(0.08, 0.07, 0.07), Color(0.32, 0.18, 0.13), 0.58, 1.85, 0.95),
				"floor": _get_weathered_mat("apt_wood", 1, Color(0.29, 0.23, 0.18), Color(0.10, 0.08, 0.06), Color(0.36, 0.26, 0.18), 0.54, 2.4, 0.85),
				"slab": _get_weathered_mat("apt_slab", 2, Color(0.19, 0.18, 0.18), Color(0.07, 0.07, 0.07), Color(0.32, 0.20, 0.14), 0.54, 1.6, 0.95),
				"trim": _get_weathered_mat("apt_trim", 1, Color(0.31, 0.24, 0.18), Color(0.11, 0.08, 0.06), Color(0.38, 0.27, 0.18), 0.48, 2.2, 0.89),
				"metal": shared_metal,
				"prop_mat": _get_weathered_mat("apt_prop", 1, Color(0.33, 0.25, 0.18), Color(0.11, 0.08, 0.06), Color(0.40, 0.28, 0.18), 0.50, 2.2, 0.88),
			}


func _get_category_room_titles(cat: String) -> Array:
	match cat:
		"hospital":
			return [
				["Sảnh tiếp nhận cấp cứu", "Triage Reception"],
				["Hành lang bệnh phòng", "Ward Corridor"],
				["Phòng chấn thương", "Trauma Bay"],
				["Kho dược phẩm", "Pharmacy Dispensary"],
				["Phòng cách ly", "Quarantine Ward"],
			]
		"gas_station":
			return [
				["Quầy thu ngân trạm xăng", "Station Kiosk"],
				["Kho tạp hóa sau quầy", "Backstock Pantry"],
				["Khoang bảo dưỡng xe", "Service Garage Bay"],
				["Phòng van bồn dầu khóa", "Reserve Manifold Room"],
			]
		"mechanic_yard":
			return [
				["Sảnh xưởng đầu máy", "Depot Entry Bay"],
				["Xưởng tiện cơ khí", "Lathe & Tool Shop"],
				["Phòng tủ điện rơ-le", "Relay Substation"],
				["Kho phụ tùng hạng nặng", "Heavy Parts Crib"],
				["Phòng điều độ ghi ray", "Switchmaster Office"],
			]
		"police_checkpoint":
			return [
				["Trạm trực cổng gác", "Guardhouse Desk"],
				["Phòng tủ đồ tuần tra", "Squad Locker Room"],
				["Khu buồng giam tối", "Holding Cells"],
				["Hành lang chỉ huy", "Command Briefing Room"],
				["Kho vũ khí niêm phong", "Sealed Armory Cage"],
			]
		"supermarket":
			return [
				["Lối vào quầy thu ngân", "Checkout Front"],
				["Dãy kệ thực phẩm khô", "Dry Goods Aisles"],
				["Quầy hạt giống & nông sản", "Seed & Produce Section"],
				["Kho nhập hàng tối", "Dark Loading Stockroom"],
				["Phòng két sắt quản lý", "Manager's Office"],
			]
		_:
			return [
				["Sảnh hộp thư chung cư", "Tenement Lobby"],
				["Phòng khách căn hộ", "Living Room Flat"],
				["Gian bếp gia đình", "Apartment Kitchen"],
				["Phòng ngủ chắn gỗ", "Barricaded Bedroom"],
				["Kho chứa đồ cuối hành lang", "Hallway Storage Pantry"],
			]
