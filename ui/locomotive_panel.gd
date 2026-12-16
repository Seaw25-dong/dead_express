extends Control

# Polished 2-Column Landscape Locomotive Control & Mechanical Management Panel (DEAD EXPRESS V0.5.3.1, Section 13).
# Uses wide mobile landscape space effectively with zero wasted empty margins, crisp text hierarchy,
# structured telemetry cards (Engine State, Actual Speed, Target Speed, Fuel, Engine %, Electrical %,
# Destination, Remaining Distance, ETA), distinct Driving vs Maintenance sections, and isolated two-tap Emergency Brake.

signal action_requested(action_id: String, payload: Dictionary)
signal select_destination_requested
signal walk_to_loco_requested
signal closed

const BalanceScript := preload("res://data/journey_balance.gd")

var _loco: Node
var _network: Node
var _inv: Node
var _survivor: Node
var _day_night: Node
var _utilities: Node
var _threat: Node
var _survivor_away: bool = false
var _ebrake_armed: bool = false

var _title_lbl: Label
var _sec_status_lbl: Label
var _state_lbl: Label
var _telemetry_lbl: Label
var _route_lbl: Label
var _cruise_lbl: Label
var _warnings_lbl: Label
var _presence_lbl: Label
var _walk_loco_btn: Button

var _sec_drive_lbl: Label
var _drive_hint_lbl: Label
var _start_btn: Button
var _depart_btn: Button
var _stop_btn: Button
var _map_btn: Button
var _speed_btns: Dictionary = {}

var _sec_emerg_lbl: Label
var _ebrake_btn: Button

var _sec_maint_lbl: Label
var _maint_hint_lbl: Label
var _inspect_eng_btn: Button
var _repair_eng_btn: Button
var _inspect_elec_btn: Button
var _refuel_btn: Button
var _gen_toggle_btn: Button
var _heat_btns: Dictionary = {}
var _silent_btn: Button
var _close_btn: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build_ui()


func open_panel(loco: Node, network: Node, inv: Node, survivor: Node, survivor_away: bool, day_night: Node = null, utilities: Node = null, threat: Node = null) -> void:
	_loco = loco
	_network = network
	_inv = inv
	_survivor = survivor
	_survivor_away = survivor_away
	_day_night = day_night
	_utilities = utilities
	_threat = threat
	_ebrake_armed = false
	refresh_ui()
	visible = true


func close_panel() -> void:
	_ebrake_armed = false
	visible = false
	closed.emit()


func refresh_ui() -> void:
	if _loco == null:
		return
	var is_vi := TranslationServer.get_locale().begins_with("vi")
	var mech_skill: int = int(_survivor.profile.skill_mechanics) if (_survivor != null and _survivor.profile != null) else 50
	var t: Dictionary = _loco.get_telemetry(mech_skill)
	var in_loco := (not _survivor_away) and _survivor != null and str(_survivor.current_car_id) == "locomotive"
	var sim_paused := (_day_night != null and float(_day_night.time_scale) <= 0.001)
	var eng_on := bool(t["engine_started"])
	var moving := bool(_loco.is_moving())
	var travel_st := str(t["travel_state"])

	_title_lbl.text = tr("LOCO_PANEL_TITLE")
	_sec_status_lbl.text = tr("LOCO_SEC_STATUS")
	_sec_drive_lbl.text = tr("LOCO_SEC_DRIVING")
	_sec_emerg_lbl.text = tr("LOCO_SEC_EMERGENCY")
	_sec_maint_lbl.text = tr("LOCO_SEC_MAINT")

	var status_badge := tr("HUD_ENGINE_OFF")
	if travel_st == "EmergencyStop":
		status_badge = tr("HUD_TRAIN_EMERG")
	elif travel_st == "Decelerating":
		status_badge = tr("HUD_TRAIN_DECEL")
	elif moving:
		status_badge = tr("HUD_TRAIN_MOVING")
	elif eng_on:
		status_badge = tr("HUD_ENGINE_IDLING")
	var pause_tag := (" • " + tr("HUD_TIME_PAUSED")) if sim_paused else ""
	_state_lbl.text = "%s%s  •  %s: %s" % [
		status_badge, pause_tag,
		tr("LOCO_ENGINE_LBL"), tr("STATE_ON") if eng_on else tr("STATE_OFF"),
	]

	var mech_label := tr(str(t["mechanical_state_tr"]))
	var util_line := ""
	if _utilities != null:
		util_line = "\n%s  •  %s" % [
			tr("UTIL_POWER_FMT") % [float(_utilities.demand_kw), float(_utilities.supply_kw), float(_utilities.electrical_load_pct)],
			tr("UTIL_CABIN_TEMP_FMT") % [float(_utilities.cabin_temp_c), float(_utilities.exterior_temp_c)],
		]
	if is_vi:
		_telemetry_lbl.text = (
			"Tốc độ thực tế: %.1f km/h  •  Mục tiêu: %.0f km/h\n" % [float(t["speed_kmh"]), float(t["target_speed_kmh"])]
			+ "Nhiên liệu: %.1f / %.0f L (%.0f%% • Tầm chạy ~%.0f km)\n" % [float(t["fuel_liters"]), float(t["fuel_capacity"]), float(t["fuel_pct"]), float(t["estimated_range_km"])]
			+ "Động cơ Diesel: %.0f%% (%s)\n" % [float(t["engine_condition"]), mech_label]
			+ "Hệ thống điện: %.0f%%" % float(t["electrical_health"])
			+ util_line
		)
	else:
		_telemetry_lbl.text = (
			"Actual Speed: %.1f km/h  •  Target: %.0f km/h\n" % [float(t["speed_kmh"]), float(t["target_speed_kmh"])]
			+ "Fuel: %.1f / %.0f L (%.0f%% • Range ~%.0f km)\n" % [float(t["fuel_liters"]), float(t["fuel_capacity"]), float(t["fuel_pct"]), float(t["estimated_range_km"])]
			+ "Diesel Engine: %.0f%% (%s)\n" % [float(t["engine_condition"]), mech_label]
			+ "Electrical System: %.0f%%" % float(t["electrical_health"])
			+ util_line
		)

	if _gen_toggle_btn != null and _utilities != null:
		_gen_toggle_btn.text = tr("UTIL_GEN_TOGGLE_ON") if bool(_utilities.generators_master_on) else tr("UTIL_GEN_TOGGLE_OFF")
	for hm in _heat_btns.keys():
		var hb: Button = _heat_btns[hm]
		hb.text = tr("HEAT_MODE_" + str(hm).to_upper())
		hb.modulate = Color(1.0, 0.86, 0.58) if (_utilities != null and str(_utilities.heating_mode) == str(hm)) else Color(0.80, 0.82, 0.86)
	if _silent_btn != null and _threat != null:
		_silent_btn.text = tr("SILENT_RUN_ON") if bool(_threat.silent_running) else tr("SILENT_RUN_OFF")

	var dest_id := str(t["destination_id"])
	if dest_id != "" and _network != null:
		var dest_name: String = _network.get_location_name(dest_id)
		_route_lbl.text = tr("LOCO_ROUTE_FMT") % [dest_name, float(t["remaining_route_km"]), float(t["eta_hours"])]
	else:
		_route_lbl.text = tr("LOCO_NO_DEST_SET")

	var cc_check: Dictionary = _loco.can_enable_supervised_cruise()
	var cc_status := tr("STATE_ON") if bool(t["supervised_cruise"]) else tr("STATE_OFF")
	_cruise_lbl.text = "%s (%s): %s" % [
		tr("LOCO_CRUISE_TITLE"),
		cc_status,
		tr("LOCO_CRUISE_DESC") if bool(cc_check["ok"]) else str(cc_check["reason"]),
	]

	var warns: Array = t.get("warnings", [])
	if warns.is_empty():
		_warnings_lbl.text = tr("LOCO_NO_WARNINGS")
		_warnings_lbl.add_theme_color_override("font_color", Color(0.68, 0.86, 0.72))
	else:
		_warnings_lbl.text = "⚠ " + " • ".join(warns)
		_warnings_lbl.add_theme_color_override("font_color", Color(0.96, 0.56, 0.40))

	if _survivor_away:
		_presence_lbl.text = tr("LOCO_ERR_SURVIVOR_AWAY")
		_presence_lbl.visible = true
		_walk_loco_btn.visible = false
	elif not in_loco:
		_presence_lbl.text = tr("LOCO_ERR_NOT_IN_LOCO")
		_presence_lbl.visible = true
		_walk_loco_btn.visible = true
		_walk_loco_btn.text = tr("LOCO_WALK_HERE_BTN")
	else:
		_presence_lbl.visible = false
		_walk_loco_btn.visible = false

	for tid in BalanceScript.SPEED_TIER_ORDER:
		var b: Button = _speed_btns[tid]
		var tdef: Dictionary = BalanceScript.get_speed_tier(tid)
		b.text = "%s\n%.0f km/h" % [tr(str(tdef["tr_key"])), float(tdef["kmh"])]
		b.modulate = Color(1.0, 0.86, 0.58) if str(t["speed_tier"]) == tid else Color(0.82, 0.84, 0.87)
		b.disabled = _survivor_away or (not in_loco)

	var parts_qty: int = _inv.get_total_qty("mechanical_parts") if _inv != null else 0
	var fuel_cans: int = _inv.get_total_qty("diesel_jerrycan") if _inv != null else 0
	var elec_qty: int = _inv.get_total_qty("electrical_components") if _inv != null else 0

	_start_btn.text = tr("LOCO_BTN_STOP_ENG") if eng_on else tr("LOCO_BTN_START_ENG")
	_start_btn.disabled = _survivor_away or (not in_loco)

	var paused_mid_route := (not moving) and bool(_loco.has_active_route()) and float(t["remaining_route_km"]) > 0.1
	_depart_btn.text = tr("LOCO_BTN_RESUME") if (paused_mid_route and float(_loco.segment_progress_km) > 0.05) else tr("LOCO_BTN_DEPART")
	_depart_btn.disabled = _survivor_away or (not in_loco) or (dest_id == "") or (not bool(cc_check["ok"])) or float(t["fuel_liters"]) <= 0.5

	_stop_btn.text = tr("A_STOP_TRAIN")
	_stop_btn.disabled = _survivor_away or (not in_loco) or (not moving)
	_map_btn.text = tr("LOCO_BTN_SELECT_DEST")

	var drive_block := ""
	if _survivor_away:
		drive_block = tr("LOCO_BLOCK_AWAY")
	elif not in_loco:
		drive_block = tr("LOCO_BLOCK_NEED_PRESENCE")
	elif dest_id == "":
		drive_block = tr("LOCO_BLOCK_NEED_ROUTE")
	elif float(t["fuel_liters"]) <= 0.5:
		drive_block = tr("LOCO_BLOCK_NO_FUEL")
	elif not bool(cc_check["ok"]):
		drive_block = str(cc_check["reason"])
	_drive_hint_lbl.text = ("ℹ " + drive_block) if drive_block != "" else ""
	_drive_hint_lbl.visible = (drive_block != "")

	if not moving:
		_ebrake_armed = false
	_ebrake_btn.text = tr("LOCO_EMERG_CONFIRM") if _ebrake_armed else tr("LOCO_EMERG_ARM")
	_ebrake_btn.modulate = Color(1.0, 0.42, 0.36) if _ebrake_armed else Color(0.92, 0.64, 0.56)
	_ebrake_btn.disabled = _survivor_away or (not moving)

	_inspect_eng_btn.text = tr("LOCO_COST_INSPECT")
	_inspect_eng_btn.disabled = _survivor_away or (not in_loco)

	_repair_eng_btn.text = tr("LOCO_COST_REPAIR") % parts_qty
	_repair_eng_btn.disabled = _survivor_away or (not in_loco) or parts_qty <= 0

	_inspect_elec_btn.text = tr("LOCO_COST_ELEC") % elec_qty
	_inspect_elec_btn.disabled = _survivor_away or (not in_loco)

	_refuel_btn.text = tr("LOCO_COST_REFUEL") % fuel_cans
	_refuel_btn.disabled = _survivor_away or (not in_loco) or fuel_cans <= 0 or float(t["fuel_liters"]) >= float(t["fuel_capacity"]) - 0.5

	var maint_block := ""
	if _survivor_away:
		maint_block = tr("LOCO_BLOCK_AWAY")
	elif not in_loco:
		maint_block = tr("LOCO_BLOCK_NEED_PRESENCE")
	elif parts_qty <= 0 or fuel_cans <= 0:
		maint_block = tr("LOCO_BLOCK_NEED_ITEM")
	_maint_hint_lbl.text = ("ℹ " + maint_block) if maint_block != "" else ""
	_maint_hint_lbl.visible = (maint_block != "")

	_close_btn.text = tr("BTN_CLOSE")


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.02, 0.024, 0.03, 0.86)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	add_child(margin)

	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.06, 0.064, 0.072, 0.98)
	st.border_color = Color(0.66, 0.58, 0.44, 0.86)
	st.set_border_width_all(1)
	st.border_width_left = 3
	st.set_corner_radius_all(4)
	st.content_margin_left = 16
	st.content_margin_right = 16
	st.content_margin_top = 12
	st.content_margin_bottom = 12
	panel.add_theme_stylebox_override("panel", st)
	margin.add_child(panel)

	var outer := VBoxContainer.new()
	outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_theme_constant_override("separation", 10)
	panel.add_child(outer)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	outer.add_child(hdr)
	_title_lbl = Label.new()
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_lbl.add_theme_font_size_override("font_size", 18)
	_title_lbl.add_theme_color_override("font_color", Color(0.94, 0.85, 0.66))
	hdr.add_child(_title_lbl)

	var xbtn := Button.new()
	xbtn.text = "X"
	xbtn.custom_minimum_size = Vector2(46, 38)
	xbtn.add_theme_font_size_override("font_size", 14)
	xbtn.pressed.connect(close_panel)
	hdr.add_child(xbtn)

	# 2-Column Landscape Workspace eliminating wasted screen space
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(scroll)

	var cols := HBoxContainer.new()
	cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 12)
	scroll.add_child(cols)

	# LEFT COLUMN: Status Telemetry + Route/ETA + Emergency Stop (isolated danger box)
	var left_col := VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.size_flags_stretch_ratio = 0.92
	left_col.add_theme_constant_override("separation", 10)
	cols.add_child(left_col)

	var sec_st := _make_section_box(left_col, Color(0.08, 0.086, 0.096, 0.94), Color(0.50, 0.45, 0.38, 0.72))
	_sec_status_lbl = _make_sec_header(sec_st, Color(0.92, 0.82, 0.58))

	_state_lbl = Label.new()
	_state_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_state_lbl.add_theme_font_size_override("font_size", 15)
	_state_lbl.add_theme_color_override("font_color", Color(0.98, 0.84, 0.52))
	sec_st.add_child(_state_lbl)

	_telemetry_lbl = Label.new()
	_telemetry_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_telemetry_lbl.add_theme_font_size_override("font_size", 13)
	_telemetry_lbl.add_theme_color_override("font_color", Color(0.90, 0.92, 0.94))
	sec_st.add_child(_telemetry_lbl)

	_route_lbl = Label.new()
	_route_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_route_lbl.add_theme_font_size_override("font_size", 13)
	_route_lbl.add_theme_color_override("font_color", Color(0.84, 0.92, 0.78))
	sec_st.add_child(_route_lbl)

	_cruise_lbl = Label.new()
	_cruise_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_cruise_lbl.add_theme_font_size_override("font_size", 12)
	_cruise_lbl.add_theme_color_override("font_color", Color(0.76, 0.80, 0.84))
	sec_st.add_child(_cruise_lbl)

	_warnings_lbl = Label.new()
	_warnings_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_warnings_lbl.add_theme_font_size_override("font_size", 12)
	sec_st.add_child(_warnings_lbl)

	var pres_row := HBoxContainer.new()
	pres_row.add_theme_constant_override("separation", 8)
	sec_st.add_child(pres_row)
	_presence_lbl = Label.new()
	_presence_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_presence_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_presence_lbl.add_theme_font_size_override("font_size", 12)
	_presence_lbl.add_theme_color_override("font_color", Color(0.96, 0.66, 0.44))
	pres_row.add_child(_presence_lbl)
	_walk_loco_btn = Button.new()
	_walk_loco_btn.custom_minimum_size = Vector2(180, 40)
	_walk_loco_btn.add_theme_font_size_override("font_size", 13)
	_walk_loco_btn.pressed.connect(func() -> void:
		close_panel()
		walk_to_loco_requested.emit()
	)
	pres_row.add_child(_walk_loco_btn)

	# Isolated Emergency Brake Box separated cleanly from routine driving & maintenance actions
	var sec_em := _make_section_box(left_col, Color(0.12, 0.06, 0.06, 0.94), Color(0.80, 0.30, 0.25, 0.86))
	_sec_emerg_lbl = _make_sec_header(sec_em, Color(0.98, 0.58, 0.48))
	_ebrake_btn = Button.new()
	_ebrake_btn.custom_minimum_size = Vector2(0, 44)
	_ebrake_btn.add_theme_font_size_override("font_size", 13)
	_ebrake_btn.pressed.connect(func() -> void:
		if not _ebrake_armed:
			_ebrake_armed = true
			refresh_ui()
		else:
			_ebrake_armed = false
			action_requested.emit("emergency_brake", {})
			refresh_ui()
	)
	sec_em.add_child(_ebrake_btn)

	# RIGHT COLUMN: Driving Controls + Maintenance & Refueling (visually distinct sections)
	var right_col := VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.size_flags_stretch_ratio = 1.08
	right_col.add_theme_constant_override("separation", 10)
	cols.add_child(right_col)

	var sec_drv := _make_section_box(right_col, Color(0.075, 0.088, 0.084, 0.94), Color(0.42, 0.56, 0.46, 0.72))
	_sec_drive_lbl = _make_sec_header(sec_drv, Color(0.78, 0.92, 0.78))

	var drive_grid := GridContainer.new()
	drive_grid.columns = 2
	drive_grid.add_theme_constant_override("h_separation", 8)
	drive_grid.add_theme_constant_override("v_separation", 8)
	sec_drv.add_child(drive_grid)

	_start_btn = _mk_btn(drive_grid, 44, func() -> void:
		action_requested.emit("toggle_engine", {})
		refresh_ui()
	)
	_depart_btn = _mk_btn(drive_grid, 44, func() -> void:
		action_requested.emit("depart", {})
		refresh_ui()
	)
	_stop_btn = _mk_btn(drive_grid, 44, func() -> void:
		action_requested.emit("stop", {})
		refresh_ui()
	)
	_map_btn = _mk_btn(drive_grid, 44, func() -> void:
		visible = false
		select_destination_requested.emit()
	)

	var spd_row := HBoxContainer.new()
	spd_row.add_theme_constant_override("separation", 6)
	sec_drv.add_child(spd_row)
	for tid in BalanceScript.SPEED_TIER_ORDER:
		var b := Button.new()
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 44)
		b.add_theme_font_size_override("font_size", 12)
		b.pressed.connect(func() -> void:
			action_requested.emit("set_speed_tier", {"tier": tid})
			refresh_ui()
		)
		spd_row.add_child(b)
		_speed_btns[tid] = b

	_drive_hint_lbl = Label.new()
	_drive_hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_drive_hint_lbl.add_theme_font_size_override("font_size", 12)
	_drive_hint_lbl.add_theme_color_override("font_color", Color(0.94, 0.78, 0.48))
	sec_drv.add_child(_drive_hint_lbl)

	var sec_mnt := _make_section_box(right_col, Color(0.082, 0.082, 0.088, 0.94), Color(0.54, 0.48, 0.38, 0.72))
	_sec_maint_lbl = _make_sec_header(sec_mnt, Color(0.92, 0.82, 0.62))

	var mgrid := GridContainer.new()
	mgrid.columns = 2
	mgrid.add_theme_constant_override("h_separation", 8)
	mgrid.add_theme_constant_override("v_separation", 8)
	sec_mnt.add_child(mgrid)

	_inspect_eng_btn = _mk_btn(mgrid, 42, func() -> void:
		close_panel()
		action_requested.emit("inspect_engine", {})
	)
	_repair_eng_btn = _mk_btn(mgrid, 42, func() -> void:
		close_panel()
		action_requested.emit("repair_engine", {})
	)
	_inspect_elec_btn = _mk_btn(mgrid, 42, func() -> void:
		close_panel()
		action_requested.emit("inspect_electrical", {})
	)
	_refuel_btn = _mk_btn(mgrid, 42, func() -> void:
		close_panel()
		action_requested.emit("refuel", {})
	)

	_maint_hint_lbl = Label.new()
	_maint_hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_maint_hint_lbl.add_theme_font_size_override("font_size", 12)
	_maint_hint_lbl.add_theme_color_override("font_color", Color(0.90, 0.74, 0.50))
	sec_mnt.add_child(_maint_hint_lbl)

	var util_row := HBoxContainer.new()
	util_row.add_theme_constant_override("separation", 6)
	sec_mnt.add_child(util_row)

	_gen_toggle_btn = _mk_btn(util_row, 34, func() -> void:
		action_requested.emit("toggle_generators", {})
		refresh_ui()
	)
	_silent_btn = _mk_btn(util_row, 34, func() -> void:
		action_requested.emit("toggle_silent_running", {})
		refresh_ui()
	)

	var heat_row := HBoxContainer.new()
	heat_row.add_theme_constant_override("separation", 6)
	sec_mnt.add_child(heat_row)
	for hm in ["off", "eco", "high"]:
		var hb := _mk_btn(heat_row, 34, func() -> void:
			action_requested.emit("set_heating_mode", {"mode": hm})
			refresh_ui()
		)
		_heat_btns[hm] = hb

	_close_btn = Button.new()
	_close_btn.custom_minimum_size = Vector2(0, 42)
	_close_btn.add_theme_font_size_override("font_size", 13)
	_close_btn.pressed.connect(close_panel)
	outer.add_child(_close_btn)


func _make_section_box(parent: Container, bg_col: Color, border_col: Color) -> VBoxContainer:
	var pc := PanelContainer.new()
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var s := StyleBoxFlat.new()
	s.bg_color = bg_col
	s.border_color = border_col
	s.set_border_width_all(1)
	s.border_width_left = 3
	s.set_corner_radius_all(4)
	s.set_content_margin_all(12)
	pc.add_theme_stylebox_override("panel", s)
	parent.add_child(pc)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 7)
	pc.add_child(vb)
	return vb


func _make_sec_header(parent: Container, col: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", col)
	parent.add_child(l)
	return l


func _mk_btn(parent: Container, min_h: int, cb: Callable) -> Button:
	var b := Button.new()
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(0, min_h)
	b.add_theme_font_size_override("font_size", 13)
	b.pressed.connect(cb)
	parent.add_child(b)
	return b
