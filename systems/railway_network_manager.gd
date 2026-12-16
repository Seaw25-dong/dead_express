extends Node

# Persistent Node-and-Edge Railway Network Manager for DEAD EXPRESS V0.5.0.
# Provides actual Dijkstra shortest-path route calculation, discovery & visit history,
# blocked railway track tracking, and per-location finite scavenging depletion.

signal network_changed
signal location_discovered(location_id: String)

const NetworkData := preload("res://data/railway_network_data.gd")

var locations_by_id: Dictionary = {}   # loc_id -> static definition
var adjacency: Dictionary = {}         # loc_id -> Array[Dictionary {to, distance_km, biome_id, edge_key}]
var edges_by_key: Dictionary = {}      # edge_key -> static edge def

var current_location_id: String = NetworkData.START_LOCATION_ID
var discovered_locations: Dictionary = {}   # loc_id -> bool
var visited_locations: Dictionary = {}      # loc_id -> bool
var visit_history: Array[Dictionary] = []   # [{location_id, day, clock}]
var blocked_edges: Dictionary = {}          # edge_key -> bool
var location_state: Dictionary = {}         # loc_id -> {search_remaining: {area_id: int}, search_count: {area_id: int}, collected: {item_id: int}, observed: bool, local_events_done: Array}


func _ready() -> void:
	_build_static_graph()
	reset_for_new_game()


func _build_static_graph() -> void:
	locations_by_id.clear()
	adjacency.clear()
	edges_by_key.clear()

	for loc in NetworkData.LOCATIONS:
		var lid := str(loc["id"])
		locations_by_id[lid] = loc
		adjacency[lid] = []

	for edge in NetworkData.EDGES:
		var a := str(edge["from"])
		var b := str(edge["to"])
		var ekey := NetworkData.get_edge_key(a, b)
		edges_by_key[ekey] = edge
		if adjacency.has(a):
			adjacency[a].append({
				"to": b,
				"distance_km": float(edge["distance_km"]),
				"biome_id": str(edge["biome_id"]),
				"edge_key": ekey,
			})
		if adjacency.has(b):
			adjacency[b].append({
				"to": a,
				"distance_km": float(edge["distance_km"]),
				"biome_id": str(edge["biome_id"]),
				"edge_key": ekey,
			})


func reset_for_new_game() -> void:
	if locations_by_id.is_empty():
		_build_static_graph()
	current_location_id = NetworkData.START_LOCATION_ID
	discovered_locations.clear()
	visited_locations.clear()
	visit_history.clear()
	blocked_edges.clear()
	location_state.clear()

	for loc in NetworkData.LOCATIONS:
		var lid := str(loc["id"])
		if bool(loc.get("initial_discovered", false)):
			discovered_locations[lid] = true
		if bool(loc.get("initial_visited", false)):
			visited_locations[lid] = true
		var rem_map: Dictionary = {}
		var cnt_map: Dictionary = {}
		for area in loc.get("search_areas", []):
			var aid := str(area["id"])
			rem_map[aid] = int(area.get("max_searches", 2))
			cnt_map[aid] = 0
		location_state[lid] = {
			"search_remaining": rem_map,
			"search_count": cnt_map,
			"collected": {},
			"observed": false,
			"local_events_done": [],
		}

	for ekey in edges_by_key.keys():
		if bool(edges_by_key[ekey].get("blocked", false)):
			blocked_edges[ekey] = true

	visit_history.append({
		"location_id": current_location_id,
		"day": 1,
		"clock": "06:30",
	})
	_discover_neighbors(current_location_id)
	network_changed.emit()


func get_location(loc_id: String) -> Dictionary:
	return locations_by_id.get(loc_id, {})


func get_all_locations() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for loc in NetworkData.LOCATIONS:
		out.append(loc)
	return out


func get_all_edges() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e in NetworkData.EDGES:
		out.append(e)
	return out


func get_location_name(loc_id: String) -> String:
	var loc := get_location(loc_id)
	if loc.is_empty():
		return loc_id
	var is_vi := TranslationServer.get_locale().begins_with("vi")
	return str(loc.get("name_vi", loc.get("name_en", loc_id))) if is_vi else str(loc.get("name_en", loc_id))


func get_location_desc(loc_id: String) -> String:
	var loc := get_location(loc_id)
	if loc.is_empty():
		return ""
	var is_vi := TranslationServer.get_locale().begins_with("vi")
	return str(loc.get("desc_vi", loc.get("desc_en", ""))) if is_vi else str(loc.get("desc_en", ""))


func get_area_name(loc_id: String, area_id: String) -> String:
	var loc := get_location(loc_id)
	var is_vi := TranslationServer.get_locale().begins_with("vi")
	for a in loc.get("search_areas", []):
		if str(a["id"]) == area_id:
			return str(a.get("name_vi", a.get("name_en", area_id))) if is_vi else str(a.get("name_en", area_id))
	return area_id


func get_area_def(loc_id: String, area_id: String) -> Dictionary:
	var loc := get_location(loc_id)
	for a in loc.get("search_areas", []):
		if str(a["id"]) == area_id:
			return a
	return {}


func is_discovered(loc_id: String) -> bool:
	return bool(discovered_locations.get(loc_id, false))


func is_visited(loc_id: String) -> bool:
	return bool(visited_locations.get(loc_id, false))


func is_edge_blocked(a: String, b: String) -> bool:
	return bool(blocked_edges.get(NetworkData.get_edge_key(a, b), false))


func set_edge_blocked(a: String, b: String, blocked: bool) -> void:
	var ekey := NetworkData.get_edge_key(a, b)
	if not edges_by_key.has(ekey):
		return
	if blocked:
		blocked_edges[ekey] = true
	else:
		blocked_edges.erase(ekey)
	network_changed.emit()


func get_edge_block_reason(a: String, b: String) -> String:
	var ekey := NetworkData.get_edge_key(a, b)
	var edge: Dictionary = edges_by_key.get(ekey, {})
	if edge.is_empty():
		return ""
	var is_vi := TranslationServer.get_locale().begins_with("vi")
	if is_vi:
		return str(edge.get("block_reason_vi", tr("MAP_BLOCKED_DEFAULT")))
	return str(edge.get("block_reason_en", tr("MAP_BLOCKED_DEFAULT")))


func get_direct_edge(a: String, b: String) -> Dictionary:
	for adj in adjacency.get(a, []):
		if str(adj["to"]) == b:
			return adj
	return {}


func discover_location(loc_id: String) -> bool:
	if not locations_by_id.has(loc_id) or is_discovered(loc_id):
		return false
	discovered_locations[loc_id] = true
	location_discovered.emit(loc_id)
	network_changed.emit()
	return true


func _discover_neighbors(loc_id: String) -> void:
	for adj in adjacency.get(loc_id, []):
		discover_location(str(adj["to"]))


func mark_arrived(loc_id: String, day: int, clock_str: String) -> void:
	if not locations_by_id.has(loc_id):
		return
	current_location_id = loc_id
	discovered_locations[loc_id] = true
	visited_locations[loc_id] = true
	visit_history.append({
		"location_id": loc_id,
		"day": day,
		"clock": clock_str,
	})
	if visit_history.size() > 80:
		visit_history.pop_front()
	_discover_neighbors(loc_id)
	network_changed.emit()


func get_remaining_searches(loc_id: String, area_id: String) -> int:
	var st: Dictionary = location_state.get(loc_id, {})
	var rem: Dictionary = st.get("search_remaining", {})
	return maxi(0, int(rem.get(area_id, 0)))


func get_search_count(loc_id: String, area_id: String) -> int:
	var st: Dictionary = location_state.get(loc_id, {})
	var cnt: Dictionary = st.get("search_count", {})
	return maxi(0, int(cnt.get(area_id, 0)))


func get_total_remaining_searches(loc_id: String) -> int:
	var st: Dictionary = location_state.get(loc_id, {})
	var rem: Dictionary = st.get("search_remaining", {})
	var total := 0
	for k in rem.keys():
		total += maxi(0, int(rem[k]))
	return total


func consume_search_opportunity(loc_id: String, area_id: String, recovered_items: Dictionary) -> void:
	if not location_state.has(loc_id):
		return
	var st: Dictionary = location_state[loc_id]
	var rem: Dictionary = st["search_remaining"]
	var cnt: Dictionary = st["search_count"]
	var col: Dictionary = st["collected"]
	if rem.has(area_id):
		rem[area_id] = maxi(0, int(rem[area_id]) - 1)
	cnt[area_id] = int(cnt.get(area_id, 0)) + 1
	for iid in recovered_items.keys():
		col[iid] = int(col.get(iid, 0)) + int(recovered_items[iid])
	network_changed.emit()


func get_collected_supplies(loc_id: String) -> Dictionary:
	var st: Dictionary = location_state.get(loc_id, {})
	return (st.get("collected", {}) as Dictionary).duplicate()


func mark_location_observed(loc_id: String) -> void:
	if location_state.has(loc_id):
		location_state[loc_id]["observed"] = true
		_discover_neighbors(loc_id)
		network_changed.emit()


func is_location_observed(loc_id: String) -> bool:
	return bool(location_state.get(loc_id, {}).get("observed", false))


# Actual Dijkstra graph shortest-path calculation (never permits nonexistent or blocked tracks!)
func find_route(from_id: String, to_id: String, respect_blocked: bool = true) -> Dictionary:
	if not locations_by_id.has(from_id) or not locations_by_id.has(to_id):
		return {"valid": false, "reason": "unknown_location", "path": [], "segments": [], "total_distance_km": 0.0}
	if from_id == to_id:
		return {"valid": false, "reason": "same_location", "path": [from_id], "segments": [], "total_distance_km": 0.0}

	var dist: Dictionary = {}
	var prev: Dictionary = {}
	var unvisited: Array[String] = []
	for lid in locations_by_id.keys():
		dist[lid] = INF
		unvisited.append(str(lid))
	dist[from_id] = 0.0

	while not unvisited.is_empty():
		var best_idx := 0
		var best_d := INF
		for i in range(unvisited.size()):
			var cand: String = unvisited[i]
			if float(dist[cand]) < best_d:
				best_d = float(dist[cand])
				best_idx = i
		var u: String = unvisited[best_idx]
		unvisited.remove_at(best_idx)
		if best_d == INF:
			break
		if u == to_id:
			break
		for edge in adjacency.get(u, []):
			var v: String = str(edge["to"])
			if respect_blocked and bool(blocked_edges.get(str(edge["edge_key"]), false)):
				continue
			var alt := best_d + float(edge["distance_km"])
			if alt < float(dist[v]):
				dist[v] = alt
				prev[v] = u

	if float(dist[to_id]) == INF:
		# Check if an unblocked route would exist to distinguish blocked vs disconnected
		var reason := "unreachable"
		if respect_blocked:
			var unblocked_check := find_route(from_id, to_id, false)
			if bool(unblocked_check.get("valid", false)):
				reason = "blocked"
		return {"valid": false, "reason": reason, "path": [], "segments": [], "total_distance_km": 0.0}

	var path: Array[String] = []
	var cur := to_id
	while cur != "":
		path.push_front(cur)
		if cur == from_id:
			break
		cur = str(prev.get(cur, ""))

	var segments: Array[Dictionary] = []
	var total_km := 0.0
	for i in range(path.size() - 1):
		var seg_from := path[i]
		var seg_to := path[i + 1]
		var e := get_direct_edge(seg_from, seg_to)
		var dkm := float(e.get("distance_km", 20.0))
		total_km += dkm
		segments.append({
			"from": seg_from,
			"to": seg_to,
			"distance_km": dkm,
			"biome_id": str(e.get("biome_id", "rail_infra")),
			"edge_key": str(e.get("edge_key", "")),
		})

	return {
		"valid": true,
		"reason": "",
		"path": path,
		"segments": segments,
		"total_distance_km": total_km,
	}


func export_save_data() -> Dictionary:
	return {
		"current_location_id": current_location_id,
		"discovered_locations": discovered_locations.duplicate(true),
		"visited_locations": visited_locations.duplicate(true),
		"visit_history": visit_history.duplicate(true),
		"blocked_edges": blocked_edges.duplicate(true),
		"location_state": location_state.duplicate(true),
	}


func import_save_data(data: Dictionary) -> void:
	reset_for_new_game()
	if data.is_empty():
		return
	var saved_cur := str(data.get("current_location_id", NetworkData.START_LOCATION_ID))
	if locations_by_id.has(saved_cur):
		current_location_id = saved_cur
	if typeof(data.get("discovered_locations")) == TYPE_DICTIONARY:
		discovered_locations = (data["discovered_locations"] as Dictionary).duplicate(true)
	discovered_locations[current_location_id] = true
	if typeof(data.get("visited_locations")) == TYPE_DICTIONARY:
		visited_locations = (data["visited_locations"] as Dictionary).duplicate(true)
	visited_locations[current_location_id] = true
	if typeof(data.get("visit_history")) == TYPE_ARRAY:
		visit_history.clear()
		for vh in data["visit_history"]:
			if typeof(vh) == TYPE_DICTIONARY:
				visit_history.append(vh.duplicate(true))
	if typeof(data.get("blocked_edges")) == TYPE_DICTIONARY:
		blocked_edges = (data["blocked_edges"] as Dictionary).duplicate(true)
	if typeof(data.get("location_state")) == TYPE_DICTIONARY:
		var saved_ls: Dictionary = data["location_state"]
		for lid in location_state.keys():
			if saved_ls.has(lid) and typeof(saved_ls[lid]) == TYPE_DICTIONARY:
				location_state[lid].merge((saved_ls[lid] as Dictionary).duplicate(true), true)
	network_changed.emit()
