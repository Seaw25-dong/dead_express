extends Node

# V0.8.3 Pixel-Accurate 2.5D Multi-Floor Scavenge & Diorama Navigation Graph.
# Supports both painted perspective cutaway dioramas (`Tram_xang` Gas Station with smooth piecewise
# floor-slope tracking `get_floor_y_at(region_id, x)`) and modular multi-floor District buildings.

const WALK_Z := 0.45

var regions: Dictionary = {}        # room_id -> {id, car_id, floor, min_x, max_x, floor_y, floor_y_left, floor_y_right, ceiling_y, walk_z, surface, is_exterior, is_dark_room, has_window, obstacles, dynamic_obstacles}
var graph_edges: Dictionary = {}    # room_id -> Array[{to, type ("door"|"stair"), door_id, start_pos, end_pos, mid_pos}]
var doors: Dictionary = {}          # door_id -> {id, room_a, room_b, floor, x, floor_y, state ("open"|"closed"|"locked"|"rubble"), initial_state}
var stairs: Array[Dictionary] = []  # [{id, lower_room, upper_room, bot_pos, top_pos, kind ("stair"|"ladder")}]
var floor_rooms: Dictionary = {}    # floor_idx -> Array[String] ordered left-to-right

var allow_closed_unlocked_doors_in_path: bool = true


func clear_graph() -> void:
	regions.clear()
	graph_edges.clear()
	doors.clear()
	stairs.clear()
	floor_rooms.clear()


func register_room(room_def: Dictionary) -> void:
	var rid := str(room_def["id"])
	var fl := int(room_def.get("floor", 0))
	var fy := float(room_def.get("floor_y", 0.24))
	var fy_l := float(room_def.get("floor_y_left", fy))
	var fy_r := float(room_def.get("floor_y_right", fy))
	var cy := float(room_def.get("ceiling_y", maxf(fy_l, fy_r) + 2.45))
	var wz := float(room_def.get("walk_z", WALK_Z))
	regions[rid] = {
		"id": rid,
		"car_id": rid,
		"floor": fl,
		"min_x": float(room_def["min_x"]),
		"max_x": float(room_def["max_x"]),
		"floor_y": (fy_l + fy_r) * 0.5 if (room_def.has("floor_y_left") or room_def.has("floor_y_right")) else fy,
		"floor_y_left": fy_l,
		"floor_y_right": fy_r,
		"ceiling_y": cy,
		"walk_z": wz,
		"surface": str(room_def.get("surface", "wood_living")),
		"is_exterior": bool(room_def.get("is_exterior", false)),
		"is_dark_room": bool(room_def.get("is_dark_room", false)),
		"has_window": bool(room_def.get("has_window", true)),
		"name_vi": str(room_def.get("name_vi", rid)),
		"name_en": str(room_def.get("name_en", rid)),
		"obstacles": [],
		"dynamic_obstacles": [],
	}
	if not floor_rooms.has(fl):
		floor_rooms[fl] = []
	(floor_rooms[fl] as Array).append(rid)


func get_floor_y_at(region_id: String, x: float) -> float:
	if not regions.has(region_id):
		return 0.24
	var r: Dictionary = regions[region_id]
	var min_x := float(r["min_x"])
	var max_x := float(r["max_x"])
	var fy_l := float(r.get("floor_y_left", r["floor_y"]))
	var fy_r := float(r.get("floor_y_right", r["floor_y"]))
	var t := clampf((x - min_x) / maxf(0.1, max_x - min_x), 0.0, 1.0)
	return lerpf(fy_l, fy_r, t)


func register_door(door_id: String, room_left: String, room_right: String, floor_idx: int, door_x: float, floor_y: float, initial_state: String = "closed") -> void:
	if not regions.has(room_left) or not regions.has(room_right):
		return
	var wz := float((regions[room_left] as Dictionary).get("walk_z", WALK_Z))
	var ly := get_floor_y_at(room_left, door_x - 0.34)
	var ry := get_floor_y_at(room_right, door_x + 0.34)
	doors[door_id] = {
		"id": door_id,
		"room_a": room_left,
		"room_b": room_right,
		"floor": floor_idx,
		"x": door_x,
		"floor_y": floor_y,
		"state": initial_state,
		"initial_state": initial_state,
	}
	var l_pt := Vector3(door_x - 0.34, ly, wz)
	var r_pt := Vector3(door_x + 0.34, ry, wz)
	var m_pt := Vector3(door_x, floor_y, wz)
	_add_edge(room_left, room_right, "door", l_pt, r_pt, m_pt, door_id)
	_add_edge(room_right, room_left, "door", r_pt, l_pt, m_pt, door_id)


func register_stair(stair_id: String, lower_room: String, upper_room: String, bot_pos: Vector3, top_pos: Vector3, kind: String = "stair") -> void:
	if not regions.has(lower_room) or not regions.has(upper_room):
		return
	var rec := {
		"id": stair_id,
		"lower_room": lower_room,
		"upper_room": upper_room,
		"bot_pos": bot_pos,
		"top_pos": top_pos,
		"kind": kind,
	}
	stairs.append(rec)
	var mid := (bot_pos + top_pos) * 0.5
	_add_edge(lower_room, upper_room, "stair", bot_pos, top_pos, mid, "")
	_add_edge(upper_room, lower_room, "stair", top_pos, bot_pos, mid, "")


func _add_edge(from_rid: String, to_rid: String, edge_type: String, start_pos: Vector3, end_pos: Vector3, mid_pos: Vector3, door_id: String = "") -> void:
	if not graph_edges.has(from_rid):
		graph_edges[from_rid] = []
	(graph_edges[from_rid] as Array).append({
		"to": to_rid,
		"type": edge_type,
		"door_id": door_id,
		"start_pos": start_pos,
		"end_pos": end_pos,
		"mid_pos": mid_pos,
	})


func set_door_state(door_id: String, new_state: String) -> void:
	if doors.has(door_id):
		doors[door_id]["state"] = new_state


func get_door_state(door_id: String) -> String:
	if not doors.has(door_id):
		return "open"
	return str(doors[door_id].get("state", "open"))


func is_door_passable(door_id: String, allow_closed_unlocked: bool = false) -> bool:
	if door_id == "" or not doors.has(door_id):
		return true
	var st := get_door_state(door_id)
	if st == "open":
		return true
	if st == "closed" and allow_closed_unlocked:
		return true
	return false


func is_door_sight_transparent(door_id: String) -> bool:
	return get_door_state(door_id) == "open"


func get_door_between(room_a: String, room_b: String) -> Dictionary:
	for did in doors.keys():
		var d: Dictionary = doors[did]
		var ra := str(d["room_a"])
		var rb := str(d["room_b"])
		if (ra == room_a and rb == room_b) or (ra == room_b and rb == room_a):
			return d
	return {}


func has_unobstructed_same_floor_los(from_pos: Vector3, to_pos: Vector3, floor_idx: int) -> bool:
	if absf(from_pos.y - to_pos.y) > 1.55:
		return false
	var min_x := minf(from_pos.x, to_pos.x)
	var max_x := maxf(from_pos.x, to_pos.x)
	for did in doors.keys():
		var d: Dictionary = doors[did]
		if int(d["floor"]) != floor_idx:
			continue
		var dx := float(d["x"])
		if dx >= min_x - 0.02 and dx <= max_x + 0.02:
			if str(d["state"]) != "open":
				return false
	return true


func are_positions_in_open_melee_contact(room_a: String, pos_a: Vector3, room_b: String, pos_b: Vector3) -> bool:
	if not regions.has(room_a) or not regions.has(room_b):
		return false
	var ra: Dictionary = regions[room_a]
	var rb: Dictionary = regions[room_b]
	var fl_a := int(ra["floor"])
	var fl_b := int(rb["floor"])
	if fl_a != fl_b or absf(pos_a.y - pos_b.y) > 0.85:
		return false
	if not has_unobstructed_same_floor_los(pos_a, pos_b, fl_a):
		return false
	if room_a == room_b:
		return true
	# Across two different room IDs on the same floor: require an unbroken chain of OPEN doors (never closed/locked or solid walls!)
	var open_path := compute_path(room_a, pos_a, room_b, pos_b, true)
	if open_path.is_empty():
		return false
	for wp in open_path:
		if bool(wp.get("is_stair", false)):
			return false
	return true


func get_region(region_id: String) -> Dictionary:
	return regions.get(region_id, {})


func get_region_surface(region_id: String) -> String:
	var r: Dictionary = regions.get(region_id, {})
	return str(r.get("surface", "wood_living"))


func resolve_region_for_world_pos(world_pos: Vector3) -> Dictionary:
	var best_rid := ""
	var best_score := 1e9
	for rid_raw in regions.keys():
		var rid := str(rid_raw)
		var r: Dictionary = regions[rid]
		var min_x := float(r["min_x"])
		var max_x := float(r["max_x"])
		var dx := 0.0
		if world_pos.x < min_x:
			dx = min_x - world_pos.x
		elif world_pos.x > max_x:
			dx = world_pos.x - max_x
		var expected_y := get_floor_y_at(rid, world_pos.x)
		var dy := absf(world_pos.y - expected_y)
		var score := dx * 2.0 + dy * 3.5
		if score < best_score:
			best_score = score
			best_rid = rid
	if best_rid == "":
		return {}
	return regions[best_rid]


func pick_destination(local_pt: Vector3, floor_filter: int = -1) -> Dictionary:
	var best_rid := ""
	var best_dist := 1e9
	for rid_raw in regions.keys():
		var rid := str(rid_raw)
		var r: Dictionary = regions[rid]
		var fl := int(r["floor"])
		if floor_filter != -1 and fl != floor_filter:
			continue
		if local_pt.x >= float(r["min_x"]) - 0.45 and local_pt.x <= float(r["max_x"]) + 0.45:
			var fy_here := get_floor_y_at(rid, local_pt.x)
			if local_pt.y >= fy_here - 0.42 and local_pt.y <= float(r["ceiling_y"]) + 0.25:
				var dy := absf(local_pt.y - (fy_here + 0.80))
				if dy < best_dist:
					best_dist = dy
					best_rid = rid
	if best_rid == "":
		return {"valid": false}
	var rr: Dictionary = regions[best_rid]
	var cx := clampf(local_pt.x, float(rr["min_x"]) + 0.18, float(rr["max_x"]) - 0.18)
	var cy_floor := get_floor_y_at(best_rid, cx)
	return {
		"valid": true,
		"region_id": best_rid,
		"car_id": best_rid,
		"floor": int(rr["floor"]),
		"pos": Vector3(cx, cy_floor, float(rr["walk_z"])),
	}


func project_screen_point_to_floor(camera: Camera3D, screen_pos: Vector2) -> Dictionary:
	if camera == null or regions.is_empty():
		return {"hit": false}
	var ray_origin := camera.project_ray_origin(screen_pos)
	var ray_dir := camera.project_ray_normal(screen_pos)
	var test_plane := Plane(Vector3(0.0, 0.0, 1.0), WALK_Z)
	var hit_v: Variant = test_plane.intersects_ray(ray_origin, ray_dir)
	if hit_v == null:
		return {"hit": false}
	var res := pick_destination(hit_v as Vector3, -1)
	if not bool(res.get("valid", false)):
		return {"hit": false}
	return {
		"hit": true,
		"region_id": res["region_id"],
		"car_id": res["car_id"],
		"floor": res["floor"],
		"position": res["pos"],
	}


func compute_path(from_region: String, from_pos: Vector3, to_region: String, to_pos: Vector3, strict_open_only: bool = false) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not regions.has(from_region) or not regions.has(to_region):
		return result

	var dest_r: Dictionary = regions[to_region]
	var goal_x := clampf(to_pos.x, float(dest_r["min_x"]) + 0.12, float(dest_r["max_x"]) - 0.12)
	var goal_pos := Vector3(goal_x, get_floor_y_at(to_region, goal_x), float(dest_r["walk_z"]))

	if from_region == to_region:
		_append_room_walk(result, from_region, from_pos, goal_pos)
		return result

	var allow_closed := allow_closed_unlocked_doors_in_path and (not strict_open_only)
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
			var did := str(edge.get("door_id", ""))
			if did != "" and not is_door_passable(did, allow_closed):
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

		_append_room_walk(result, cur_reg, cur_pos, s_pt)
		if etype == "stair":
			var steps := 6
			for i in range(1, steps + 1):
				var t := float(i) / float(steps)
				result.append({
					"pos": s_pt.lerp(e_pt, t),
					"region_id": nxt_reg if i >= 4 else cur_reg,
					"is_stair": true,
					"is_gangway": false,
					"surface": "stairs_metal",
				})
		else:
			var did2 := str(e.get("door_id", ""))
			result.append({
				"pos": m_pt,
				"region_id": nxt_reg,
				"is_stair": false,
				"is_gangway": true,
				"door_id": did2,
				"surface": get_region_surface(nxt_reg),
			})
			result.append({
				"pos": e_pt,
				"region_id": nxt_reg,
				"is_stair": false,
				"is_gangway": false,
				"door_id": did2,
				"surface": get_region_surface(nxt_reg),
			})
		cur_pos = e_pt
		cur_reg = nxt_reg

	_append_room_walk(result, to_region, cur_pos, goal_pos)
	return result


func _append_room_walk(out: Array[Dictionary], region_id: String, start_pos: Vector3, end_pos: Vector3) -> void:
	var r: Dictionary = regions[region_id]
	var wz := float(r["walk_z"])
	var surf := get_region_surface(region_id)
	var sx := clampf(start_pos.x, float(r["min_x"]) + 0.08, float(r["max_x"]) - 0.08)
	var ex := clampf(end_pos.x, float(r["min_x"]) + 0.08, float(r["max_x"]) - 0.08)
	if absf(ex - sx) < 0.04:
		return
	var ey := get_floor_y_at(region_id, ex)
	out.append({
		"pos": Vector3(ex, ey, wz),
		"region_id": region_id,
		"is_stair": false,
		"is_gangway": false,
		"surface": surf,
	})
