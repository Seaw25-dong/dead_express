extends Control

# Location Arrival & Station Gameplay Panel for DEAD EXPRESS V0.5.0.
# Unlocked whenever the train is stopped at a railway location.
# Exterior remains strictly non-explorable; all external activities occur via timed
# expeditions, observation, radio monitoring, waiting, and departure.

signal observe_requested
signal check_radio_requested
signal prepare_expedition_requested
signal trade_requested
signal wait_hour_requested
signal depart_requested
signal closed

const ItemDB := preload("res://data/item_database.gd")

var _network: Node
var _loco: Node
var _day_night: Node
var _exterior: Node
var _trading_mgr: Node
var _city_mgr: Node
var _survivor_away: bool = false
var _show_full_info: bool = false

var _title_lbl: Label
var _meta_lbl: Label
var _desc_lbl: Label
var _areas_lbl: Label
var _collected_lbl: Label
var _info_box: Label
var _observe_btn: Button
var _radio_btn: Button
var _scavenge_btn: Button
var _review_btn: Button
var _wait_btn: Button
var _depart_btn: Button
var _trade_btn: Button
var _close_btn: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build_ui()


func open_station(network: Node, loco: Node, day_night: Node, exterior: Node, survivor_away: bool, trading_mgr: Node = null, city_mgr: Node = null) -> void:
	_network = network
	_loco = loco
	_day_night = day_night
	_exterior = exterior
	_survivor_away = survivor_away
	_trading_mgr = trading_mgr
	_city_mgr = city_mgr
	_show_full_info = false
	refresh_ui()
	visible = true


func close_panel() -> void:
	visible = false
	closed.emit()


func refresh_ui() -> void:
	if _network == null:
		return
	var is_vi := TranslationServer.get_locale().begins_with("vi")
	var lid := str(_network.current_location_id)
	var loc: Dictionary = _network.get_location(lid)
	if loc.is_empty():
		return

	var type_key := "LOC_TYPE_" + str(loc.get("type", "abandoned_station")).to_upper()
	var danger := int(loc.get("danger", 1))
	var danger_txt := tr("DANGER_%d" % clampi(danger, 1, 5))
	var weather_txt := tr("HUD_WEATHER_RAIN") if (_exterior != null and bool(_exterior.rain_enabled)) else tr("HUD_WEATHER_OVERCAST")
	var arrival_txt: String = str(_day_night.get_formatted_clock()) if _day_night != null else "06:30"
	for i in range(_network.visit_history.size() - 1, -1, -1):
		var vh: Dictionary = _network.visit_history[i]
		if str(vh.get("location_id")) == lid:
			arrival_txt = "%s %d (%s)" % [tr("HUD_DAY_SHORT") % int(vh.get("day", 1)), int(vh.get("day", 1)), str(vh.get("clock", "06:30"))]
			arrival_txt = "%s • %s" % [tr("HUD_DAY_SHORT") % int(vh.get("day", 1)), str(vh.get("clock", "06:30"))]
			break

	_title_lbl.text = "%s — %s" % [tr("STATION_TITLE"), _network.get_location_name(lid)]
	_meta_lbl.text = "%s • %s: %s • %s: %s • %s: %s" % [
		tr(type_key),
		tr("STATION_ARRIVAL"), arrival_txt,
		tr("STATION_WEATHER"), weather_txt,
		tr("MAP_DANGER"), danger_txt,
	]
	_desc_lbl.text = _network.get_location_desc(lid)

	# Known resources + search areas
	var res_names: Array[String] = []
	for rid in loc.get("resource_tags", []):
		var def: Dictionary = ItemDB.get_item(str(rid))
		res_names.append(str(def.get("name", rid)))

	var area_lines: Array[String] = []
	area_lines.append("%s: %s" % [tr("MAP_KNOWN_RES"), ", ".join(res_names)])
	var total_rem := 0
	if _city_mgr != null:
		var counts: Dictionary = _city_mgr.get_districts_cleared_counts(lid)
		area_lines.append(tr("CITY_DISTRICTS_HDR") % [int(counts["cleared"]), int(counts["total"])])
		for d in _city_mgr.get_city_districts(lid):
			var d_clr := bool(d.get("is_cleared", false))
			var pct := float(d.get("loot_remaining_pct", 100.0))
			if not d_clr:
				total_rem += 1
			var tag := tr("DIST_CLEARED_TAG") if d_clr else ("%.0f%%" % pct)
			area_lines.append("  • %s (%s)" % [str(d.get("name", "")), tag])
	else:
		area_lines.append(tr("STATION_SEARCH_AREAS") + ":")
		for area in loc.get("search_areas", []):
			var aid := str(area["id"])
			var aname: String = _network.get_area_name(lid, aid)
			var rem: int = _network.get_remaining_searches(lid, aid)
			var max_s := int(area.get("max_searches", 2))
			total_rem += rem
			var rem_tag := tr("STATION_DEPLETED") if rem <= 0 else ("%d/%d" % [rem, max_s])
			area_lines.append("  • %s (%s)" % [aname, rem_tag])
	_areas_lbl.text = "\n".join(area_lines)

	# Previously collected supplies
	var collected: Dictionary = _network.get_collected_supplies(lid)
	if collected.is_empty():
		_collected_lbl.text = "%s: %s" % [tr("STATION_COLLECTED"), tr("STATION_NONE_YET")]
	else:
		var cparts: Array[String] = []
		for iid in collected.keys():
			var def: Dictionary = ItemDB.get_item(str(iid))
			cparts.append("%s x%d" % [str(def.get("name", iid)), int(collected[iid])])
		_collected_lbl.text = "%s: %s" % [tr("STATION_COLLECTED"), ", ".join(cparts)]

	# Expanded location review info
	_info_box.visible = _show_full_info
	if _show_full_info:
		var obs_txt := tr("STATION_OBSERVED_YES") if _network.is_location_observed(lid) else tr("STATION_OBSERVED_NO")
		var ev_count := (loc.get("events", []) as Array).size()
		var visits := 0
		for vh in _network.visit_history:
			if str(vh.get("location_id")) == lid:
				visits += 1
		if is_vi:
			_info_box.text = "Trinh sát: %s • Số lần ghé thăm: %d • Tín hiệu/sự kiện địa phương: %d • Vùng còn tìm được: %d" % [obs_txt, visits, ev_count, total_rem]
		else:
			_info_box.text = "Recon: %s • Visits: %d • Local signals/events: %d • Remaining searches: %d" % [obs_txt, visits, ev_count, total_rem]

	var is_stopped: bool = (_loco == null or bool(_loco.is_stationary()))
	_observe_btn.text = tr("STATION_ACT_OBSERVE")
	_observe_btn.disabled = _survivor_away
	_radio_btn.text = tr("STATION_ACT_RADIO")
	_radio_btn.disabled = _survivor_away
	_scavenge_btn.text = tr("CITY_OPEN_DISTRICTS_BTN") if _city_mgr != null else (tr("STATION_ACT_SCAVENGE") if total_rem > 0 else ("%s (%s)" % [tr("STATION_ACT_SCAVENGE"), tr("STATION_DEPLETED")]))
	_scavenge_btn.disabled = (not is_stopped) if _city_mgr != null else (_survivor_away or (not is_stopped) or total_rem <= 0)
	_review_btn.text = tr("STATION_ACT_REVIEW")
	_wait_btn.text = tr("STATION_ACT_WAIT")
	_wait_btn.disabled = _survivor_away
	_depart_btn.text = tr("STATION_ACT_DEPART")
	_depart_btn.disabled = _survivor_away
	if _trade_btn != null:
		var cur_d := int(_day_night.current_day) if _day_night != null else 1
		var is_vi_st := TranslationServer.get_locale().begins_with("vi")
		var has_trader: bool = (_trading_mgr != null and _trading_mgr.has_trader_at(lid, cur_d, _network))
		if has_trader:
			_trade_btn.text = "%s — %s" % [tr("STATION_ACT_TRADE"), _trading_mgr.get_trader_display_name(lid)]
			_trade_btn.tooltip_text = _trading_mgr.get_trader_schedule_hint(cur_d, is_vi_st) if _trading_mgr.has_method("get_trader_schedule_hint") else ""
			_trade_btn.disabled = _survivor_away or (not is_stopped)
		else:
			var next_td := int(_trading_mgr.get_next_expected_trader_day(cur_d + 1)) if (_trading_mgr != null and _trading_mgr.has_method("get_next_expected_trader_day")) else (cur_d + 2)
			_trade_btn.text = ("%s (Dự kiến: Ngày %02d)" % [tr("STATION_NO_TRADER"), next_td]) if is_vi_st else ("%s (Next: Day %02d)" % [tr("STATION_NO_TRADER"), next_td])
			_trade_btn.tooltip_text = _trading_mgr.get_trader_schedule_hint(cur_d, is_vi_st) if (_trading_mgr != null and _trading_mgr.has_method("get_trader_schedule_hint")) else ""
			_trade_btn.disabled = true
	_close_btn.text = tr("BTN_CLOSE")


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.02, 0.024, 0.03, 0.82)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(620, 0)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.06, 0.064, 0.070, 0.97)
	st.border_color = Color(0.64, 0.56, 0.44, 0.84)
	st.set_border_width_all(1)
	st.border_width_left = 3
	st.set_corner_radius_all(3)
	st.content_margin_left = 18
	st.content_margin_right = 18
	st.content_margin_top = 14
	st.content_margin_bottom = 14
	panel.add_theme_stylebox_override("panel", st)
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	panel.add_child(vbox)

	var hdr := HBoxContainer.new()
	vbox.add_child(hdr)
	_title_lbl = Label.new()
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_lbl.add_theme_font_size_override("font_size", 17)
	_title_lbl.add_theme_color_override("font_color", Color(0.92, 0.84, 0.66))
	hdr.add_child(_title_lbl)

	var xbtn := Button.new()
	xbtn.text = "X"
	xbtn.custom_minimum_size = Vector2(34, 28)
	xbtn.pressed.connect(close_panel)
	hdr.add_child(xbtn)

	_meta_lbl = Label.new()
	_meta_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_meta_lbl.add_theme_font_size_override("font_size", 11)
	_meta_lbl.add_theme_color_override("font_color", Color(0.86, 0.68, 0.44))
	vbox.add_child(_meta_lbl)

	_desc_lbl = Label.new()
	_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc_lbl.add_theme_font_size_override("font_size", 12)
	_desc_lbl.add_theme_color_override("font_color", Color(0.84, 0.85, 0.84))
	vbox.add_child(_desc_lbl)

	vbox.add_child(HSeparator.new())

	_areas_lbl = Label.new()
	_areas_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_areas_lbl.add_theme_font_size_override("font_size", 12)
	_areas_lbl.add_theme_color_override("font_color", Color(0.82, 0.88, 0.82))
	vbox.add_child(_areas_lbl)

	_collected_lbl = Label.new()
	_collected_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_collected_lbl.add_theme_font_size_override("font_size", 11)
	_collected_lbl.add_theme_color_override("font_color", Color(0.76, 0.78, 0.80))
	vbox.add_child(_collected_lbl)

	_info_box = Label.new()
	_info_box.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info_box.visible = false
	_info_box.add_theme_font_size_override("font_size", 11)
	_info_box.add_theme_color_override("font_color", Color(0.90, 0.82, 0.62))
	vbox.add_child(_info_box)

	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	vbox.add_child(grid)

	_observe_btn = _mk_btn(grid, func() -> void:
		observe_requested.emit()
		refresh_ui()
	)
	_radio_btn = _mk_btn(grid, func() -> void:
		close_panel()
		check_radio_requested.emit()
	)
	_scavenge_btn = _mk_btn(grid, func() -> void:
		visible = false
		prepare_expedition_requested.emit()
	)
	_review_btn = _mk_btn(grid, func() -> void:
		_show_full_info = not _show_full_info
		refresh_ui()
	)
	_wait_btn = _mk_btn(grid, func() -> void:
		wait_hour_requested.emit()
		refresh_ui()
	)
	_depart_btn = _mk_btn(grid, func() -> void:
		visible = false
		depart_requested.emit()
	)

	_trade_btn = Button.new()
	_trade_btn.custom_minimum_size = Vector2(0, 36)
	_trade_btn.pressed.connect(func() -> void:
		visible = false
		trade_requested.emit()
	)
	vbox.add_child(_trade_btn)

	_close_btn = Button.new()
	_close_btn.custom_minimum_size = Vector2(0, 32)
	_close_btn.pressed.connect(close_panel)
	vbox.add_child(_close_btn)


func _mk_btn(parent: Container, cb: Callable) -> Button:
	var b := Button.new()
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(0, 36)
	b.pressed.connect(cb)
	parent.add_child(b)
	return b
