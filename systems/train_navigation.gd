extends Node

# Geometry-Accurate 8-Unit (15-Region) Connected Train Navigation Graph (DEAD EXPRESS V0.5.3.1).
# Connects ALL 14 functional floors across Carriages 7..1 plus the Locomotive deck into one unified graph.
#
# V0.5.3.1 Accuracy Improvements:
# - Reads per-carriage measured structural anchors directly from TrainAssembly (lower/upper floor Y,
#   exact staircase bottom/top X matching visible left-to-right or right-to-left staircases per GLB,
#   measured interior margins, and safe cutaway walk_z).
# - Uses min/max staircase landing bounds so stair protection works for BOTH L->R and R->L staircases.
# - Updates region/floor transition cleanly at stair mid-flight and gangway threshold for accurate HUD/minimap sync.
# - Provides resolve_region_for_world_pos() to cross-check physical survivor coordinates against reported floor/car.

const REGION_DD_LOWER := "dd_lower"
const REGION_DD_UPPER := "dd_upper"
const REGION_LOCO_DECK := "loco_deck"

var regions: Dictionary = {}        # region_id -> {id, car_id, floor, min_x, max_x, floor_y, walk_z, ceiling_y, obstacles, dynamic_obstacles, stair_bottom, stair_top, stair_zone_min_x, stair_zone_max_x}
var graph_edges: Dictionary = {}    # region_id -> Array[{to, type ("stair"|"gangway"), start_pos, end_pos, mid_pos}]
var car_regions: Dictionary = {}    # car_id -> {0: lower_rid, 1: upper_rid}
var waypoints: Dictionary = {}      # station_id -> {pos, region_id, car_id, floor}
var blocked_gangway_pairs: Dictionary = {}  # "rid_a|rid_b" -> true when Bulkhead Lock is engaged

# Legacy Convenience Anchors (Carriage 1 <-> Locomotive)
var stair_bottom: Vector3 = Vector3.ZERO
var stair_top: Vector3 = Vector3.ZERO
var gangway_left: Vector3 = Vector3.ZERO
var gangway_mid: Vector3 = Vector3.ZERO
var gangway_right: Vector3 = Vector3.ZERO


func configure_from_train_assembly(train_assembly: Node) -> void:
	regions.clear()
	graph_edges.clear()
	car_regions.clear()
	waypoints.clear()
	blocked_gangway_pairs.clear()

	var order: Array = train_assembly.get_car_order()
	for cid in order:
		var info: Dictionary = train_assembly.get_car_info(str(cid))
		if info.is_empty():
			continue
		var b: AABB = info["bounds"]
		var anchors: Dictionary = info.get("anchors", {})
		var is_dd := bool(info.get("is_double_deck", true))
		if str(cid) == "locomotive" or not is_dd:
			_register_locomotive_region(str(cid), b, anchors)
		else:
			_register_double_deck_regions(str(cid), b, anchors)

	# Connect neighboring carriages via lower-floor gangways left -> right aligned EXACTLY to TrainAssembly walkway specs
	var g_specs: Array = train_assembly.get_gangway_specs() if train_assembly.has_method("get_gangway_specs") else []
	for i in range(order.size() - 1):
		var left_cid := str(order[i])
		var right_cid := str(order[i + 1])
		var left_rid: String = str(car_regions.get(left_cid, {}).get(0, ""))
		var right_rid: String = str(car_regions.get(right_cid, {}).get(0, ""))
		if left_rid == "" or right_rid == "":
			continue
		var lr: Dictionary = regions[left_rid]
		var rr: Dictionary = regions[right_rid]
		var l_pt: Vector3
		var r_pt: Vector3
		var m_pt: Vector3
		if i < g_specs.size():
			var sp: Dictionary = g_specs[i]
			var gz := float(sp.get("walk_z", 0.68))
			l_pt = Vector3(float(sp["left_x"]), float(sp["left_y"]), gz)
			r_pt = Vector3(float(sp["right_x"]), float(sp["right_y"]), gz)
			m_pt = Vector3(float(sp["mid_x"]), float(sp["mid_y"]), gz)
		else:
			l_pt = Vector3(float(lr["max_x"]), float(lr["floor_y"]), clampf(float(lr["walk_z"]) * 0.72, 0.55, 0.78))
			r_pt = Vector3(float(rr["min_x"]), float(rr["floor_y"]), clampf(float(rr["walk_z"]) * 0.72, 0.55, 0.78))
			m_pt = (l_pt + r_pt) * 0.5
		_add_edge(left_rid, right_rid, "gangway", l_pt, r_pt, m_pt)
		_add_edge(right_rid, left_rid, "gangway", r_pt, l_pt, m_pt)
		if left_cid == "living_double_decker" and right_cid == "locomotive":
			gangway_left = l_pt
			gangway_mid = m_pt
			gangway_right = r_pt


# Legacy 2-car wrapper preserved for compatibility
func configure_from_train(dd_bounds: AABB, loco_bounds: AABB) -> void:
	regions.clear()
	graph_edges.clear()
	car_regions.clear()
	waypoints.clear()
	blocked_gangway_pairs.clear()
	_register_double_deck_regions("living_double_decker", dd_bounds, {})
	_register_locomotive_region("locomotive", loco_bounds, {})
	var lr: Dictionary = regions[REGION_DD_LOWER]
	var rr: Dictionary = regions[REGION_LOCO_DECK]
	gangway_left = Vector3(float(lr["max_x"]), float(lr["floor_y"]), float(lr["walk_z"]) * 0.74)
	gangway_right = Vector3(float(rr["min_x"]), float(rr["floor_y"]), float(rr["walk_z"]) * 0.78)
	gangway_mid = (gangway_left + gangway_right) * 0.5
	_add_edge(REGION_DD_LOWER, REGION_LOCO_DECK, "gangway", gangway_left, gangway_right, gangway_mid)
	_add_edge(REGION_LOCO_DECK, REGION_DD_LOWER, "gangway", gangway_right, gangway_left, gangway_mid)


func get_region_id_for_car_floor(car_id: String, floor_idx: int) -> String:
	if car_id == "locomotive":
		return REGION_LOCO_DECK
	if car_id == "living_double_decker":
		return REGION_DD_UPPER if floor_idx == 1 else REGION_DD_LOWER
	return "%s_%s" % [car_id, "upper" if floor_idx == 1 else "lower"]


func _register_double_deck_regions(car_id: String, b: AABB, anchors: Dictionary = {}) -> void:
	var x0 := b.position.x
	var x1 := b.end.x
	var clen := b.size.x
	var y0 := b.position.y
	var ch := b.size.y

	var walk_z: float = float(anchors.get("walk_z", clampf(b.get_center().z + b.size.z * 0.315, 0.72, 1.24)))
	var lower_y: float = float(anchors.get("lower_y", y0 + ch * 0.21))
	var upper_y: float = float(anchors.get("upper_y", y0 + ch * 0.55))
	var roof_y: float = float(anchors.get("roof_y", y0 + ch * 0.88))
	var min_x_low: float = float(anchors.get("min_x", x0 + 0.78))
	var max_x_low: float = float(anchors.get("max_x", x1 - 0.74))
	var min_x_up: float = min_x_low + 0.42
	var max_x_up: float = max_x_low - 0.42

	var low_id := get_region_id_for_car_floor(car_id, 0)
	var up_id := get_region_id_for_car_floor(car_id, 1)

	var low_obs: Array = []
	var up_obs: Array = []
	if car_id == "living_double_decker":
		low_obs = [
			{"min_x": x0 + clen * 0.14, "max_x": x0 + clen * 0.27, "avoid_z": walk_z + 0.24},
			{"min_x": x0 + clen * 0.34, "max_x": x0 + clen * 0.45, "avoid_z": walk_z + 0.26},
			{"min_x": x0 + clen * 0.69, "max_x": x0 + clen * 0.84, "avoid_z": walk_z + 0.22},
		]
		up_obs = [
			{"min_x": x0 + clen * 0.14, "max_x": x0 + clen * 0.29, "avoid_z": walk_z + 0.22},
			{"min_x": x0 + clen * 0.66, "max_x": x0 + clen * 0.79, "avoid_z": walk_z + 0.20},
		]

	# Use exact measured staircase X endpoints per carriage GLB (supporting both L->R and R->L flights!)
	var cx := b.get_center().x
	var st_bot_x: float = clampf(float(anchors.get("stair_bot_x", cx)), min_x_low + 0.35, max_x_low - 0.35)
	var st_top_x: float = clampf(float(anchors.get("stair_top_x", cx + clen * 0.10)), min_x_up + 0.20, max_x_up - 0.20)
	var st_bot := Vector3(st_bot_x, lower_y, walk_z - 0.06)
	var st_top := Vector3(st_top_x, upper_y, walk_z - 0.06)
	var st_zone_min := minf(st_bot.x, st_top.x) - 0.72
	var st_zone_max := maxf(st_bot.x, st_top.x) + 0.72

	if car_id == "living_double_decker":
		stair_bottom = st_bot
		stair_top = st_top

	regions[low_id] = {
		"id": low_id, "car_id": car_id, "floor": 0,
		"min_x": min_x_low, "max_x": max_x_low,
		"floor_y": lower_y, "ceiling_y": upper_y - 0.12, "walk_z": walk_z,
		"obstacles": low_obs, "dynamic_obstacles": [],
		"stair_bottom": st_bot, "stair_top": st_top,
		"stair_zone_min_x": st_zone_min, "stair_zone_max_x": st_zone_max,
	}
	regions[up_id] = {
		"id": up_id, "car_id": car_id, "floor": 1,
		"min_x": min_x_up, "max_x": max_x_up,
		"floor_y": upper_y, "ceiling_y": roof_y, "walk_z": walk_z,
		"obstacles": up_obs, "dynamic_obstacles": [],
		"stair_bottom": st_bot, "stair_top": st_top,
		"stair_zone_min_x": st_zone_min, "stair_zone_max_x": st_zone_max,
	}
	car_regions[car_id] = {0: low_id, 1: up_id}
	_add_edge(low_id, up_id, "stair", st_bot, st_top, (st_bot + st_top) * 0.5)
	_add_edge(up_id, low_id, "stair", st_top, st_bot, (st_bot + st_top) * 0.5)


func _register_locomotive_region(car_id: String, b: AABB, anchors: Dictionary = {}) -> void:
	var x0 := b.position.x
	var x1 := b.end.x
	var y0 := b.position.y
	var ch := b.size.y
	var loco_y: float = float(anchors.get("lower_y", y0 + ch * 0.318))
	var loco_z: float = float(anchors.get("walk_z", clampf(b.get_center().z + b.size.z * 0.355, 0.72, 1.18)))
	var min_x: float = float(anchors.get("min_x", x0 + 0.85))
	var max_x: float = float(anchors.get("max_x", x1 - 0.72))
	regions[REGION_LOCO_DECK] = {
		"id": REGION_LOCO_DECK, "car_id": car_id, "floor": 0,
		"min_x": min_x, "max_x": max_x,
		"floor_y": loco_y, "ceiling_y": float(anchors.get("roof_y", y0 + ch * 0.875)), "walk_z": loco_z,
		"obstacles": [
			{"min_x": x0 + b.size.x * 0.36, "max_x": x0 + b.size.x * 0.56, "avoid_z": loco_z + 0.22},
		],
		"dynamic_obstacles": [],
	}
	car_regions[car_id] = {0: REGION_LOCO_DECK}


func _add_edge(from_rid: String, to_rid: String, edge_type: String, start_pos: Vector3, end_pos: Vector3, mid_pos: Vector3) -> void:
	if not graph_edges.has(from_rid):
		graph_edges[from_rid] = []
	(graph_edges[from_rid] as Array).append({
		"to": to_rid,
		"type": edge_type,
		"start_pos": start_pos,
		"end_pos": end_pos,
		"mid_pos": mid_pos,
	})


func set_dynamic_obstacles(region_id: String, obs_list: Array) -> void:
	if regions.has(region_id):
		regions[region_id]["dynamic_obstacles"] = obs_list.duplicate(true)


func set_gangway_edge_locked(left_car_id: String, right_car_id: String, locked: bool) -> void:
	var l_rid := get_region_id_for_car_floor(left_car_id, 0)
	var r_rid := get_region_id_for_car_floor(right_car_id, 0)
	var k1 := "%s|%s" % [l_rid, r_rid]
	var k2 := "%s|%s" % [r_rid, l_rid]
	if locked:
		blocked_gangway_pairs[k1] = true
		blocked_gangway_pairs[k2] = true
	else:
		blocked_gangway_pairs.erase(k1)
		blocked_gangway_pairs.erase(k2)


func is_gangway_edge_locked(from_rid: String, to_rid: String) -> bool:
	return bool(blocked_gangway_pairs.get("%s|%s" % [from_rid, to_rid], false))


func register_station_waypoint(station_id: String, world_pos: Vector3, region_id: String) -> void:
	if not regions.has(region_id):
		return
	var r: Dictionary = regions[region_id]
	var clamped_x := clampf(world_pos.x, float(r["min_x"]), float(r["max_x"]))
	var z := _resolve_obstacle_avoidance_z(region_id, clamped_x)
	waypoints[station_id] = {
		"pos": Vector3(clamped_x, float(r["floor_y"]), z),
		"region_id": region_id,
		"car_id": str(r["car_id"]),
		"floor": int(r["floor"]),
	}


func get_station_waypoint(station_id: String) -> Dictionary:
	return waypoints.get(station_id, {})


func get_region(region_id: String) -> Dictionary:
	return regions.get(region_id, {})


func get_region_surface(region_id: String) -> String:
	return "metal_loco" if region_id == REGION_LOCO_DECK else "wood_living"


func resolve_region_for_world_pos(world_pos: Vector3) -> Dictionary:
	# Maps any physical survivor coordinate to the closest authoritative carriage/floor region.
	var best_rid := ""
	var best_score := 1e9
	for rid in regions.keys():
		var r: Dictionary = regions[rid]
		var min_x := float(r["min_x"])
		var max_x := float(r["max_x"])
		var dx := 0.0
		if world_pos.x < min_x:
			dx = min_x - world_pos.x
		elif world_pos.x > max_x:
			dx = world_pos.x - max_x
		var dy := absf(world_pos.y - float(r["floor_y"]))
		var score := dx * 2.0 + dy * 3.0
		if score < best_score:
			best_score = score
			best_rid = str(rid)
	if best_rid == "":
		return {}
	return regions[best_rid]


func is_point_inside_train(world_pos: Vector3, region_id: String) -> bool:
	if not regions.has(region_id):
		return false
	var r: Dictionary = regions[region_id]
	return (
		world_pos.x >= float(r["min_x"]) - 0.05
		and world_pos.x <= float(r["max_x"]) + 0.05
		and absf(world_pos.y - float(r["floor_y"])) <= 0.35
	)


func pick_destination(local_pt: Vector3, floor_filter: int = -1) -> Dictionary:
	var best_rid := ""
	var best_dist := 1e9
	for rid in regions.keys():
		var r: Dictionary = regions[rid]
		var fl := int(r["floor"])
		if floor_filter != -1 and str(r["car_id"]) != "locomotive" and fl != floor_filter:
			continue
		if local_pt.x >= float(r["min_x"]) - 0.55 and local_pt.x <= float(r["max_x"]) + 0.55:
			if local_pt.y >= float(r["floor_y"]) - 0.25 and local_pt.y <= float(r["ceiling_y"]) + 0.20:
				var dy := absf(local_pt.y - (float(r["floor_y"]) + 0.72))
				if dy < best_dist:
					best_dist = dy
					best_rid = str(rid)
	if best_rid == "":
		return {"valid": false}
	var rr: Dictionary = regions[best_rid]
	var cx := clampf(local_pt.x, float(rr["min_x"]), float(rr["max_x"]))
	var cz := _resolve_obstacle_avoidance_z(best_rid, cx)
	return {
		"valid": true,
		"region_id": best_rid,
		"car_id": str(rr["car_id"]),
		"floor": int(rr["floor"]),
		"pos": Vector3(cx, float(rr["floor_y"]), cz),
	}


func project_screen_point_to_floor(camera: Camera3D, screen_pos: Vector2) -> Dictionary:
	if camera == null or regions.is_empty():
		return {"hit": false}
	var ray_origin := camera.project_ray_origin(screen_pos)
	var ray_dir := camera.project_ray_normal(screen_pos)
	var test_plane := Plane(Vector3(0.0, 0.0, 1.0), 1.10)
	var hit_v: Variant = test_plane.intersects_ray(ray_origin, ray_dir)
	if hit_v == null:
		return {"hit": false}
	var p: Vector3 = hit_v
	var res := pick_destination(p, -1)
	if not bool(res.get("valid", false)):
		return {"hit": false}
	return {
		"hit": true,
		"region_id": res["region_id"],
		"car_id": res["car_id"],
		"floor": res["floor"],
		"position": res["pos"],
	}


func compute_path(from_region: String, from_pos: Vector3, to_region: String, to_pos: Vector3) -> Array[Dictionary]:
	# Unified BFS pathfinder over all 15 connected regions across the 8-unit train!
	var result: Array[Dictionary] = []
	if not regions.has(from_region) or not regions.has(to_region):
		return result

	var dest_r: Dictionary = regions[to_region]
	var goal_x := clampf(to_pos.x, float(dest_r["min_x"]), float(dest_r["max_x"]))
	var goal_pos := Vector3(goal_x, float(dest_r["floor_y"]), _resolve_obstacle_avoidance_z(to_region, goal_x))

	if from_region == to_region:
		_append_region_walk(result, from_region, from_pos, goal_pos)
		return result

	var queue: Array[String] = [from_region]
	var visited: Dictionary = {from_region: true}
	var parent_edge: Dictionary = {}

	var found := false
	while not queue.is_empty():
		var cur: String = queue.pop_front()
		if cur == to_region:
			found = true
			break
		for edge in graph_edges.get(cur, []):
			var nxt := str(edge["to"])
			if str(edge.get("type", "")) == "gangway" and is_gangway_edge_locked(cur, nxt):
				continue
			if not visited.has(nxt):
				visited[nxt] = true
				parent_edge[nxt] = {"prev": cur, "edge": edge}
				queue.append(nxt)

	if not found:
		return result

	var edge_chain: Array[Dictionary] = []
	var trace := to_region
	while trace != from_region:
		var pe: Dictionary = parent_edge[trace]
		edge_chain.append({"from": str(pe["prev"]), "edge": pe["edge"]})
		trace = str(pe["prev"])
	edge_chain.reverse()

	var cur_pos := from_pos
	var cur_reg := from_region
	for step in edge_chain:
		var e: Dictionary = step["edge"]
		var s_pt: Vector3 = e["start_pos"]
		var e_pt: Vector3 = e["end_pos"]
		var m_pt: Vector3 = e["mid_pos"]
		var nxt_reg := str(e["to"])
		var etype := str(e["type"])

		_append_region_walk(result, cur_reg, cur_pos, s_pt)
		if etype == "stair":
			_append_stair_traverse(result, s_pt, e_pt, cur_reg, nxt_reg)
		else:
			_append_gangway_traverse(result, s_pt, m_pt, e_pt, cur_reg, nxt_reg)
		cur_pos = e_pt
		cur_reg = nxt_reg

	_append_region_walk(result, to_region, cur_pos, goal_pos)
	return result


func _append_stair_traverse(out: Array[Dictionary], start_pt: Vector3, end_pt: Vector3, start_reg: String, end_reg: String) -> void:
	# Multi-step diagonal flight following exact measured staircase geometry; transitions region at mid-flight!
	var steps := 4
	for i in range(1, steps + 1):
		var t := float(i) / float(steps)
		out.append({
			"pos": start_pt.lerp(end_pt, t),
			"region_id": end_reg if i >= 3 else start_reg,
			"is_stair": true,
			"is_gangway": false,
			"surface": "stairs_metal",
		})


func _append_gangway_traverse(out: Array[Dictionary], s_pt: Vector3, m_pt: Vector3, e_pt: Vector3, start_reg: String, end_reg: String) -> void:
	# Approach threshold horizontally on start_reg floor -> cross physical sloped walkway flush -> land on end_reg floor!
	out.append({"pos": s_pt, "region_id": start_reg, "is_stair": false, "is_gangway": true, "surface": "gangway_plate"})
	out.append({"pos": s_pt.lerp(m_pt, 0.50), "region_id": start_reg, "is_stair": false, "is_gangway": true, "surface": "gangway_plate"})
	out.append({"pos": m_pt, "region_id": end_reg, "is_stair": false, "is_gangway": true, "surface": "gangway_plate"})
	out.append({"pos": m_pt.lerp(e_pt, 0.50), "region_id": end_reg, "is_stair": false, "is_gangway": true, "surface": "gangway_plate"})
	out.append({"pos": e_pt, "region_id": end_reg, "is_stair": false, "is_gangway": true, "surface": "gangway_plate"})


func _append_region_walk(out: Array[Dictionary], region_id: String, start_pos: Vector3, end_pos: Vector3) -> void:
	var r: Dictionary = regions[region_id]
	var fy := float(r["floor_y"])
	var surf := get_region_surface(region_id)
	var sx := clampf(start_pos.x, float(r["min_x"]), float(r["max_x"]))
	var ex := clampf(end_pos.x, float(r["min_x"]), float(r["max_x"]))
	if absf(ex - sx) < 0.05 and absf(end_pos.z - start_pos.z) < 0.05:
		return

	var dir := 1.0 if ex >= sx else -1.0
	var all_obs: Array = []
	all_obs.append_array(r.get("obstacles", []))
	all_obs.append_array(r.get("dynamic_obstacles", []))
	var mid_xs: Array[float] = []
	for obs in all_obs:
		var ox0 := float(obs["min_x"])
		var ox1 := float(obs["max_x"])
		if (dir > 0.0 and ox1 > sx and ox0 < ex) or (dir < 0.0 and ox0 < sx and ox1 > ex):
			mid_xs.append(clampf((ox0 + ox1) * 0.5, minf(sx, ex), maxf(sx, ex)))
	mid_xs.sort()
	if dir < 0.0:
		mid_xs.reverse()

	for mx in mid_xs:
		out.append({"pos": Vector3(mx, fy, _resolve_obstacle_avoidance_z(region_id, mx)), "region_id": region_id, "is_stair": false, "is_gangway": false, "surface": surf})

	out.append({"pos": Vector3(ex, fy, _resolve_obstacle_avoidance_z(region_id, ex)), "region_id": region_id, "is_stair": false, "is_gangway": false, "surface": surf})


func _resolve_obstacle_avoidance_z(region_id: String, world_x: float) -> float:
	var r: Dictionary = regions[region_id]
	var base_z := float(r["walk_z"])
	for obs in r.get("obstacles", []):
		if world_x >= float(obs["min_x"]) and world_x <= float(obs["max_x"]):
			return float(obs["avoid_z"])
	for obs in r.get("dynamic_obstacles", []):
		if world_x >= float(obs["min_x"]) and world_x <= float(obs["max_x"]):
			return float(obs["avoid_z"])
	return base_z
