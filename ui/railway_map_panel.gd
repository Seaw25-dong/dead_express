extends Control

# Interactive Distressed Railway World Map for DEAD EXPRESS V0.5.0.
# Renders the node-and-edge railway network using actual Dijkstra graph routing,
# showing current position, active route, visited/discovered/undiscovered nodes,
# blocked tracks, estimated fuel & arrival time, danger, and known resources.

signal destination_confirmed(dest_id: String, route: Dictionary)
signal depart_to_city_requested(dest_id: String)
signal open_locomotive_requested
signal go_to_locomotive_requested
signal closed

const BalanceScript := preload("res://data/journey_balance.gd")
const ItemDB := preload("res://data/item_database.gd")
const NetworkData := preload("res://data/railway_network_data.gd")

var _network: Node
var _loco: Node
var _day_night: Node
var _survivor: Node
var _city_mgr: Node
var _selected_id: String = ""
var _preview_route: Dictionary = {}

var _title_lbl: Label
var _sub_lbl: Label
var _map_canvas: Control
var _loc_name_lbl: Label
var _loc_type_lbl: Label
var _loc_desc_lbl: Label
var _loc_route_lbl: Label
var _loc_resources_lbl: Label
var _loc_status_lbl: Label
var _confirmed_box: PanelContainer
var _confirmed_hdr_lbl: Label
var _confirmed_body_lbl: Label
var _go_loco_btn: Button
var _depart_now_btn: Button
var _confirm_btn: Button
var _loco_btn: Button
var _close_btn: Button


class _RailwayMapCanvas extends Control:
	var owner_panel: Control
	var _node_rects: Dictionary = {}

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			var mp: Vector2 = (event as InputEventMouseButton).position
			for lid in _node_rects.keys():
				var center: Vector2 = _node_rects[lid]
				if mp.distance_to(center) <= 28.0:
					if owner_panel != null:
						owner_panel.select_location(str(lid))
					accept_event()
					return

	func _draw() -> void:
		if owner_panel == null or owner_panel._network == null:
			return
		var net: Node = owner_panel._network
		var loco: Node = owner_panel._loco
		var sz := size
		if sz.x < 40.0 or sz.y < 40.0:
			return

		# Distressed railway map aged slate-parchment backdrop
		draw_rect(Rect2(Vector2.ZERO, sz), Color(0.085, 0.082, 0.075, 1.0), true)
		# Subtle coordinate grid
		var grid_col := Color(0.24, 0.22, 0.19, 0.25)
		for gx in range(1, 8):
			var x := sz.x * (float(gx) / 8.0)
			draw_line(Vector2(x, 0.0), Vector2(x, sz.y), grid_col, 1.0)
		for gy in range(1, 5):
			var y := sz.y * (float(gy) / 5.0)
			draw_line(Vector2(0.0, y), Vector2(sz.x, y), grid_col, 1.0)
		draw_rect(Rect2(Vector2(2, 2), sz - Vector2(4, 4)), Color(0.45, 0.40, 0.32, 0.55), false, 1.5)

		var pad := Vector2(36.0, 32.0)
		var usable := sz - pad * 2.0
		_node_rects.clear()
		var locs: Array = net.get_all_locations()
		for loc in locs:
			var lid := str(loc["id"])
			var mp: Vector2 = loc["map_pos"]
			_node_rects[lid] = pad + Vector2(mp.x * usable.x, mp.y * usable.y)

		# Collect highlighted route edge keys
		var preview_keys: Dictionary = {}
		var preview_segs: Array = owner_panel._preview_route.get("segments", [])
		for s in preview_segs:
			preview_keys[str(s.get("edge_key", ""))] = true

		var active_keys: Dictionary = {}
		if loco != null and loco.has_active_route():
			for s in loco.active_segments:
				active_keys[str(s.get("edge_key", ""))] = true

		# Draw edges
		for edge in net.get_all_edges():
			var a := str(edge["from"])
			var b := str(edge["to"])
			if not _node_rects.has(a) or not _node_rects.has(b):
				continue
			var pa: Vector2 = _node_rects[a]
			var pb: Vector2 = _node_rects[b]
			var ekey := NetworkData.get_edge_key(a, b)
			var blocked: bool = net.is_edge_blocked(a, b)
			var is_active: bool = active_keys.has(ekey)
			var is_preview: bool = preview_keys.has(ekey)

			var col := Color(0.42, 0.40, 0.36, 0.72)
			var width := 2.5
			if blocked:
				col = Color(0.76, 0.24, 0.20, 0.85)
				width = 2.5
			elif is_active:
				col = Color(0.95, 0.76, 0.36, 0.96)
				width = 4.2
			elif is_preview:
				col = Color(0.92, 0.88, 0.72, 0.95)
				width = 3.8

			if blocked:
				draw_dashed_line(pa, pb, col, width, 7.0)
				var mid := (pa + pb) * 0.5
				draw_line(mid + Vector2(-6, -6), mid + Vector2(6, 6), col, 2.2)
				draw_line(mid + Vector2(6, -6), mid + Vector2(-6, 6), col, 2.2)
			else:
				draw_line(pa, pb, col, width, true)
				# Distance label along edge
				var mid := (pa + pb) * 0.5 + Vector2(-12.0, -5.0)
				var font := ThemeDB.fallback_font
				if font != null:
					draw_string(font, mid, "%.0fkm" % float(edge["distance_km"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.76, 0.73, 0.65, 0.85))

		# Draw moving train indicator along active segment
		if loco != null and loco.has_active_route():
			var seg: Dictionary = loco.get_current_segment()
			if not seg.is_empty():
				var sf := str(seg["from"])
				var st := str(seg["to"])
				if _node_rects.has(sf) and _node_rects.has(st):
					var t := clampf(float(loco.segment_progress_km) / maxf(0.1, float(seg["distance_km"])), 0.0, 1.0)
					var train_pt: Vector2 = (_node_rects[sf] as Vector2).lerp(_node_rects[st] as Vector2, t)
					draw_circle(train_pt, 7.5, Color(0.98, 0.78, 0.32, 1.0))
					draw_arc(train_pt, 10.5, 0.0, TAU, 18, Color(0.98, 0.92, 0.76, 0.90), 1.6)

		# Draw location nodes
		var font_n := ThemeDB.fallback_font
		for loc in locs:
			var lid := str(loc["id"])
			var pos: Vector2 = _node_rects[lid]
			var is_cur := (lid == str(net.current_location_id))
			var is_dest := (loco != null and lid == str(loco.selected_destination_id))
			var is_sel: bool = (lid == str(owner_panel._selected_id))
			var disc: bool = net.is_discovered(lid)
			var vis: bool = net.is_visited(lid)

			var fill := Color(0.18, 0.19, 0.21, 0.95)
			var ring := Color(0.55, 0.53, 0.48, 0.85)
			var rad := 9.0
			if is_cur:
				fill = Color(0.92, 0.72, 0.32, 1.0)
				ring = Color(0.98, 0.95, 0.86, 1.0)
				rad = 11.5
			elif is_dest:
				fill = Color(0.32, 0.64, 0.48, 1.0)
				ring = Color(0.92, 0.96, 0.88, 1.0)
				rad = 10.5
			elif vis:
				fill = Color(0.34, 0.40, 0.38, 1.0)
				ring = Color(0.80, 0.78, 0.70, 0.95)
			elif disc:
				fill = Color(0.24, 0.24, 0.26, 0.96)
				ring = Color(0.72, 0.68, 0.58, 0.90)
			else:
				fill = Color(0.11, 0.12, 0.13, 0.92)
				ring = Color(0.38, 0.38, 0.40, 0.65)
				rad = 7.5

			draw_circle(pos, rad, fill)
			draw_arc(pos, rad, 0.0, TAU, 20, ring, 2.0)
			if is_sel:
				draw_arc(pos, rad + 4.5, 0.0, TAU, 24, Color(0.96, 0.94, 0.88, 0.98), 2.0)

			if font_n != null:
				var full_txt: String = net.get_location_name(lid) if (disc or vis or is_cur) else tr("MAP_UNDISCOVERED")
				# Wrap long Vietnamese/English names cleanly into 2 lines instead of ugly ellipsis truncation (Q-01)
				var lines: Array[String] = []
				var words := full_txt.split(" ")
				var cur_line := ""
				var max_chars := 22 if is_sel else 16
				for w in words:
					if cur_line == "":
						cur_line = w
					elif cur_line.length() + 1 + w.length() <= max_chars:
						cur_line += " " + w
					else:
						lines.append(cur_line)
						cur_line = w
						if lines.size() >= 1:
							break
				if cur_line != "":
					if lines.size() == 0:
						lines.append(cur_line)
					else:
						# Append remaining words into line 2 if any
						var idx_rest := full_txt.find(cur_line)
						var tail := full_txt.substr(idx_rest) if idx_rest >= 0 else cur_line
						if tail.length() > max_chars + 4 and not is_sel:
							tail = tail.substr(0, max_chars + 3) + "…"
						lines.append(tail)

				var fsize := 11 if is_sel else 10
				var max_w := 0.0
				for ln in lines:
					max_w = maxf(max_w, font_n.get_string_size(ln, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x)
				var box_w := max_w + 10.0
				var box_h := float(lines.size()) * 13.0 + 4.0
				var bx := clampf(pos.x - box_w * 0.5, 4.0, sz.x - box_w - 4.0)
				var by := clampf(pos.y + rad + 4.0, 4.0, sz.y - box_h - 4.0)
				var bg_c := Color(0.10, 0.10, 0.09, 0.90) if is_sel else Color(0.05, 0.055, 0.06, 0.76)
				draw_rect(Rect2(Vector2(bx, by), Vector2(box_w, box_h)), bg_c, true)
				if is_sel:
					draw_rect(Rect2(Vector2(bx, by), Vector2(box_w, box_h)), Color(0.92, 0.84, 0.62, 0.85), false, 1.2)
				var tcol := Color(0.98, 0.95, 0.84, 1.0) if is_sel else (Color(0.92, 0.90, 0.84, 0.96) if (disc or is_cur) else Color(0.58, 0.60, 0.62, 0.84))
				for li in range(lines.size()):
					draw_string(font_n, Vector2(bx + 5.0, by + 12.0 + float(li) * 13.0), lines[li], HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, tcol)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build_ui()


func open_map(network_mgr: Node, loco_sys: Node, day_night_sys: Node, survivor_node: Node, city_mgr: Node = null) -> void:
	_network = network_mgr
	_loco = loco_sys
	_day_night = day_night_sys
	_survivor = survivor_node
	_city_mgr = city_mgr
	if _loco != null and str(_loco.selected_destination_id) != "":
		_selected_id = str(_loco.selected_destination_id)
	elif _network != null:
		# Default highlight to first reachable neighbor if currently at starting siding
		var cur := str(_network.current_location_id)
		var adjs: Array = _network.adjacency.get(cur, [])
		_selected_id = str(adjs[0]["to"]) if not adjs.is_empty() else cur
	_refresh_view()
	visible = true


func close_map() -> void:
	visible = false
	closed.emit()


func select_location(loc_id: String) -> void:
	if _network == null or _network.get_location(loc_id).is_empty():
		return
	_selected_id = loc_id
	_refresh_view()


func _refresh_view() -> void:
	if _network == null:
		return
	var is_vi := TranslationServer.get_locale().begins_with("vi")
	_title_lbl.text = tr("MAP_TITLE")
	_sub_lbl.text = tr("MAP_SUBTITLE") % _network.get_location_name(str(_network.current_location_id))
	_close_btn.text = tr("BTN_CLOSE")
	_loco_btn.text = tr("HUD_LOCOMOTIVE")

	var cur_id := str(_network.current_location_id)
	_preview_route = _network.find_route(cur_id, _selected_id, true) if _selected_id != "" else {}

	var loc: Dictionary = _network.get_location(_selected_id)
	var disc: bool = _network.is_discovered(_selected_id)
	var vis: bool = _network.is_visited(_selected_id)
	var is_cur := (_selected_id == cur_id)

	if loc.is_empty():
		_loc_name_lbl.text = ""
		_loc_desc_lbl.text = ""
		_confirm_btn.disabled = true
		if _map_canvas != null:
			_map_canvas.queue_redraw()
		return

	_loc_name_lbl.text = _network.get_location_name(_selected_id) if (disc or vis or is_cur) else tr("MAP_UNDISCOVERED")
	var type_key := "LOC_TYPE_" + str(loc.get("type", "abandoned_station")).to_upper()
	var danger := int(loc.get("danger", 1))
	var danger_txt := tr("DANGER_%d" % clampi(danger, 1, 5))
	var visit_tag := tr("MAP_TAG_CURRENT") if is_cur else (tr("MAP_TAG_VISITED") if vis else (tr("MAP_TAG_DISCOVERED") if disc else tr("MAP_TAG_UNDISCOVERED")))
	_loc_type_lbl.text = "%s • %s • %s: %s" % [tr(type_key), visit_tag, tr("MAP_DANGER"), danger_txt]
	_loc_desc_lbl.text = _network.get_location_desc(_selected_id) if (disc or vis or is_cur) else tr("MAP_UNDISCOVERED_DESC")

	# Known resource tags & remaining searches
	var res_names: Array[String] = []
	for rid in loc.get("resource_tags", []):
		var def: Dictionary = ItemDB.get_item(str(rid))
		res_names.append(str(def.get("name", rid)))
	var rem_searches: int = _network.get_total_remaining_searches(_selected_id)
	if disc or vis or is_cur:
		if _city_mgr != null:
			var d_counts: Dictionary = _city_mgr.get_districts_cleared_counts(_selected_id)
			_loc_resources_lbl.text = "%s: %s\n%s: %d/%d" % [
				tr("MAP_KNOWN_RES"),
				", ".join(res_names),
				tr("CITY_CLEARED_COUNT_LBL"),
				int(d_counts["cleared"]),
				int(d_counts["total"]),
			]
		else:
			_loc_resources_lbl.text = "%s: %s\n%s: %d" % [
				tr("MAP_KNOWN_RES"),
				", ".join(res_names),
				tr("MAP_REMAINING_SEARCHES"),
				rem_searches,
			]
	else:
		_loc_resources_lbl.text = tr("MAP_RES_UNKNOWN")

	# Route calculation readout
	var can_confirm := false
	var status_msg := ""
	if is_cur:
		_loc_route_lbl.text = tr("MAP_ALREADY_HERE")
		status_msg = tr("MAP_SELECT_OTHER")
	elif bool(_preview_route.get("valid", false)):
		var dist_km := float(_preview_route["total_distance_km"])
		var tier_id: String = str(_loco.speed_tier) if _loco != null else "normal"
		var eng_c: float = float(_loco.engine_condition) if _loco != null else 86.0
		var mech_sk: int = int(_survivor.profile.skill_mechanics) if (_survivor != null and _survivor.profile != null) else 50
		var est_fuel: float = BalanceScript.estimate_fuel_for_distance(dist_km, tier_id, eng_c, mech_sk)
		var est_hrs: float = BalanceScript.estimate_travel_hours(dist_km, tier_id, eng_c)
		var cur_fuel: float = float(_loco.fuel_liters) if _loco != null else 0.0
		var eta_txt := _format_eta(est_hrs)
		_loc_route_lbl.text = tr("MAP_ROUTE_FMT") % [dist_km, est_hrs, eta_txt, est_fuel, cur_fuel]

		if _loco != null and _loco.is_moving():
			status_msg = tr("MAP_STOP_TO_REROUTE")
		elif est_fuel > cur_fuel:
			status_msg = tr("MAP_WARN_LOW_FUEL")
			can_confirm = true  # Allow planning route even with low fuel warning; locomotive still enforces fuel!
		else:
			status_msg = tr("MAP_ROUTE_READY")
			can_confirm = true
	else:
		var reason := str(_preview_route.get("reason", "unreachable"))
		if reason == "blocked":
			_loc_route_lbl.text = tr("MAP_ROUTE_BLOCKED")
			status_msg = tr("MAP_ROUTE_BLOCKED_HINT")
		else:
			_loc_route_lbl.text = tr("MAP_ROUTE_UNREACHABLE")
			status_msg = ""

	_loc_status_lbl.text = status_msg
	_loc_status_lbl.add_theme_color_override("font_color", Color(0.88, 0.56, 0.40) if (not can_confirm or status_msg == tr("MAP_WARN_LOW_FUEL")) else Color(0.74, 0.88, 0.72))
	_confirm_btn.text = tr("MAP_CONFIRM_ROUTE")
	_confirm_btn.disabled = not can_confirm

	# Persistent Confirmed Route Summary + proximate "Go to Locomotive" handoff CTA (Q-01)
	var active_dest := str(_loco.selected_destination_id) if _loco != null else ""
	if active_dest != "" and _loco != null and _loco.has_active_route():
		var dest_loc: Dictionary = _network.get_location(active_dest)
		var d_name: String = _network.get_location_name(active_dest)
		var rem_km: float = float(_loco.get_remaining_route_km())
		var tier_id2: String = str(_loco.speed_tier)
		var eng_c2: float = float(_loco.engine_condition)
		var mech_sk2: int = int(_survivor.profile.skill_mechanics) if (_survivor != null and _survivor.profile != null) else 50
		var est_f2: float = BalanceScript.estimate_fuel_for_distance(rem_km, tier_id2, eng_c2, mech_sk2)
		var est_h2: float = BalanceScript.estimate_travel_hours(rem_km, tier_id2, eng_c2)
		var dng2 := tr("DANGER_%d" % clampi(int(dest_loc.get("danger", 1)), 1, 5))
		_confirmed_hdr_lbl.text = tr("MAP_CONFIRMED_HDR")
		_confirmed_body_lbl.text = (tr("MAP_CONFIRMED_FMT") % [d_name, rem_km, est_h2, est_f2, dng2]) + "\n" + tr("MAP_NOT_AUTO_START")
		var in_loco := _survivor != null and str(_survivor.current_car_id) == "locomotive"
		_go_loco_btn.text = tr("MAP_OPEN_LOCO_NOW") if in_loco else tr("MAP_GO_TO_LOCO")
		if _depart_now_btn != null:
			_depart_now_btn.text = tr("CITY_DEPART_TO_FMT") % d_name
			_depart_now_btn.visible = (_city_mgr != null)
		_confirmed_box.visible = true
	else:
		_confirmed_box.visible = false

	if _map_canvas != null:
		_map_canvas.queue_redraw()


func _format_eta(add_hours: float) -> String:
	if _day_night == null:
		return "+%.1fh" % add_hours
	var total_h := float(_day_night.current_hour) + add_hours
	var add_days := int(floor(total_h / 24.0))
	var h := fposmod(total_h, 24.0)
	var hh := int(floor(h))
	var mm := int(floor((h - float(hh)) * 60.0))
	var clk := "%02d:%02d" % [hh, mm]
	if add_days > 0:
		return "%s (+%dd)" % [clk, add_days]
	return clk


func _on_confirm_pressed() -> void:
	if not bool(_preview_route.get("valid", false)) or _selected_id == "":
		return
	destination_confirmed.emit(_selected_id, _preview_route.duplicate(true))
	_refresh_view()


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.02, 0.024, 0.03, 0.84)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 18)
	add_child(margin)

	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.055, 0.058, 0.064, 0.97)
	st.border_color = Color(0.64, 0.56, 0.44, 0.84)
	st.set_border_width_all(1)
	st.border_width_left = 3
	st.set_corner_radius_all(3)
	st.content_margin_left = 16
	st.content_margin_right = 16
	st.content_margin_top = 12
	st.content_margin_bottom = 12
	panel.add_theme_stylebox_override("panel", st)
	margin.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 8)
	panel.add_child(vbox)

	# Header
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	vbox.add_child(hdr)

	var hcol := VBoxContainer.new()
	hcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(hcol)

	_title_lbl = Label.new()
	_title_lbl.add_theme_font_size_override("font_size", 18)
	_title_lbl.add_theme_color_override("font_color", Color(0.92, 0.84, 0.66))
	hcol.add_child(_title_lbl)

	_sub_lbl = Label.new()
	_sub_lbl.add_theme_font_size_override("font_size", 11)
	_sub_lbl.add_theme_color_override("font_color", Color(0.74, 0.76, 0.78))
	hcol.add_child(_sub_lbl)

	var xbtn := Button.new()
	xbtn.text = "X"
	xbtn.custom_minimum_size = Vector2(34, 28)
	xbtn.pressed.connect(close_map)
	hdr.add_child(xbtn)

	# Body: Left Map Canvas | Right Details Inspector
	var body := HBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	vbox.add_child(body)

	var canvas := _RailwayMapCanvas.new()
	canvas.owner_panel = self
	canvas.name = "RailwayMapCanvas"
	canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	canvas.size_flags_stretch_ratio = 1.65
	canvas.custom_minimum_size = Vector2(360, 260)
	_map_canvas = canvas
	body.add_child(canvas)

	var side := PanelContainer.new()
	side.custom_minimum_size = Vector2(270, 0)
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side.size_flags_stretch_ratio = 0.95
	var sst := StyleBoxFlat.new()
	sst.bg_color = Color(0.075, 0.080, 0.088, 0.96)
	sst.border_color = Color(0.42, 0.40, 0.36, 0.65)
	sst.set_border_width_all(1)
	sst.set_content_margin_all(12)
	side.add_theme_stylebox_override("panel", sst)
	body.add_child(side)

	var scol := VBoxContainer.new()
	scol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scol.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scol.add_theme_constant_override("separation", 7)
	side.add_child(scol)

	_loc_name_lbl = Label.new()
	_loc_name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_loc_name_lbl.add_theme_font_size_override("font_size", 16)
	_loc_name_lbl.add_theme_color_override("font_color", Color(0.95, 0.90, 0.78))
	scol.add_child(_loc_name_lbl)

	_loc_type_lbl = Label.new()
	_loc_type_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_loc_type_lbl.add_theme_font_size_override("font_size", 11)
	_loc_type_lbl.add_theme_color_override("font_color", Color(0.86, 0.68, 0.44))
	scol.add_child(_loc_type_lbl)

	_loc_desc_lbl = Label.new()
	_loc_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_loc_desc_lbl.add_theme_font_size_override("font_size", 11)
	_loc_desc_lbl.add_theme_color_override("font_color", Color(0.82, 0.83, 0.82))
	scol.add_child(_loc_desc_lbl)

	scol.add_child(HSeparator.new())

	_loc_resources_lbl = Label.new()
	_loc_resources_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_loc_resources_lbl.add_theme_font_size_override("font_size", 11)
	_loc_resources_lbl.add_theme_color_override("font_color", Color(0.78, 0.84, 0.80))
	scol.add_child(_loc_resources_lbl)

	_loc_route_lbl = Label.new()
	_loc_route_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_loc_route_lbl.add_theme_font_size_override("font_size", 11)
	_loc_route_lbl.add_theme_color_override("font_color", Color(0.90, 0.86, 0.72))
	scol.add_child(_loc_route_lbl)

	_loc_status_lbl = Label.new()
	_loc_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_loc_status_lbl.add_theme_font_size_override("font_size", 11)
	scol.add_child(_loc_status_lbl)

	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scol.add_child(sp)

	_confirm_btn = Button.new()
	_confirm_btn.name = "ConfirmRouteButton"
	_confirm_btn.custom_minimum_size = Vector2(0, 40)
	_confirm_btn.pressed.connect(_on_confirm_pressed)
	scol.add_child(_confirm_btn)

	# Confirmed Route Summary + Proximate Go-to-Locomotive Handoff Box (Q-01)
	_confirmed_box = PanelContainer.new()
	_confirmed_box.visible = false
	var cbst := StyleBoxFlat.new()
	cbst.bg_color = Color(0.08, 0.11, 0.09, 0.96)
	cbst.border_color = Color(0.74, 0.68, 0.42, 0.90)
	cbst.set_border_width_all(1)
	cbst.border_width_left = 3
	cbst.set_corner_radius_all(3)
	cbst.set_content_margin_all(8)
	_confirmed_box.add_theme_stylebox_override("panel", cbst)
	scol.add_child(_confirmed_box)

	var cbv := VBoxContainer.new()
	cbv.add_theme_constant_override("separation", 5)
	_confirmed_box.add_child(cbv)

	_confirmed_hdr_lbl = Label.new()
	_confirmed_hdr_lbl.add_theme_font_size_override("font_size", 11)
	_confirmed_hdr_lbl.add_theme_color_override("font_color", Color(0.95, 0.84, 0.54))
	cbv.add_child(_confirmed_hdr_lbl)

	_confirmed_body_lbl = Label.new()
	_confirmed_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_confirmed_body_lbl.add_theme_font_size_override("font_size", 10)
	_confirmed_body_lbl.add_theme_color_override("font_color", Color(0.84, 0.88, 0.82))
	cbv.add_child(_confirmed_body_lbl)

	_go_loco_btn = Button.new()
	_go_loco_btn.name = "GoToLocomotiveButton"
	_go_loco_btn.custom_minimum_size = Vector2(0, 40)
	_go_loco_btn.modulate = Color(1.0, 0.92, 0.68)
	_go_loco_btn.pressed.connect(func() -> void:
		visible = false
		go_to_locomotive_requested.emit()
	)
	cbv.add_child(_go_loco_btn)

	_depart_now_btn = Button.new()
	_depart_now_btn.name = "DepartToSelectedCityButton"
	_depart_now_btn.custom_minimum_size = Vector2(0, 36)
	_depart_now_btn.visible = false
	_depart_now_btn.pressed.connect(func() -> void:
		if _loco != null and str(_loco.selected_destination_id) != "":
			depart_to_city_requested.emit(str(_loco.selected_destination_id))
	)
	cbv.add_child(_depart_now_btn)

	# Footer
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 10)
	vbox.add_child(foot)

	_loco_btn = Button.new()
	_loco_btn.custom_minimum_size = Vector2(160, 32)
	_loco_btn.pressed.connect(func() -> void:
		visible = false
		open_locomotive_requested.emit()
	)
	foot.add_child(_loco_btn)

	var fsp := Control.new()
	fsp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(fsp)

	_close_btn = Button.new()
	_close_btn.custom_minimum_size = Vector2(110, 32)
	_close_btn.pressed.connect(close_map)
	foot.add_child(_close_btn)
