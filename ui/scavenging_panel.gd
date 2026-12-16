extends Control

# Scavenging Expedition Preparation, Active Progress & Return Report UI for DEAD EXPRESS V0.5.0.
# All selectable equipment comes strictly from real inventory data.

signal launch_requested(location_id: String, area_id: String, duration_id: String, equipment_ids: Array)
signal team_launch_requested(location_id: String, area_id: String, duration_id: String, equipment_ids: Array, team_ids: Array)
signal abort_requested
signal report_acknowledged
signal closed

const BalanceScript := preload("res://data/journey_balance.gd")
const ItemDB := preload("res://data/item_database.gd")

var _mode: String = "prep"  # "prep", "active", "report"
var _network: Node
var _loco: Node
var _inv: Node
var _survivor: Node
var _party_mgr: Node
var _scav_mgr: Node
var _day_night: Node

var _location_id: String = ""
var _selected_area_id: String = ""
var _selected_dur_id: String = "standard"
var _selected_gear: Dictionary = {}  # item_id -> bool
var _selected_team_ids: Array[String] = []
var _team_row: HBoxContainer
var _last_report: Dictionary = {}

# UI Widgets
var _title_lbl: Label
var _body_box: VBoxContainer
var _prep_box: VBoxContainer
var _active_box: VBoxContainer
var _report_box: VBoxContainer

# Prep widgets
var _surv_portrait: TextureRect
var _surv_info_lbl: Label
var _loc_info_lbl: Label
var _area_row: HBoxContainer
var _dur_row: HBoxContainer
var _gear_grid: GridContainer
var _eta_lbl: Label
var _err_lbl: Label
var _launch_btn: Button

# Active widgets
var _act_summary_lbl: Label
var _act_bar: ProgressBar
var _act_gear_lbl: Label
var _abort_btn: Button

# Report widgets
var _rep_header_lbl: Label
var _rep_body_lbl: Label
var _rep_ok_btn: Button
var _close_btn: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build_ui()


func open_prep(network: Node, loco: Node, inv: Node, survivor: Node, scav_mgr: Node, day_night: Node, party_mgr: Node = null) -> void:
	_network = network
	_loco = loco
	_inv = inv
	_survivor = survivor
	_party_mgr = party_mgr
	_scav_mgr = scav_mgr
	_day_night = day_night
	_mode = "prep"
	_location_id = str(_network.current_location_id) if _network != null else ""
	_selected_dur_id = "standard"
	_selected_gear.clear()
	_selected_team_ids.clear()
	if _survivor != null and _survivor.profile != null:
		_selected_team_ids.append(str(_survivor.profile.id))
	_selected_area_id = ""
	if _network != null:
		var loc: Dictionary = _network.get_location(_location_id)
		for a in loc.get("search_areas", []):
			var aid := str(a["id"])
			if _network.get_remaining_searches(_location_id, aid) > 0:
				_selected_area_id = aid
				break
		if _selected_area_id == "" and not (loc.get("search_areas", []) as Array).is_empty():
			_selected_area_id = str(loc["search_areas"][0]["id"])
	_refresh_ui()
	visible = true


func open_active(network: Node, scav_mgr: Node, survivor: Node) -> void:
	_network = network
	_scav_mgr = scav_mgr
	_survivor = survivor
	_mode = "active"
	_refresh_ui()
	visible = true


func show_report(report: Dictionary, network: Node) -> void:
	_network = network
	_last_report = report.duplicate(true)
	_mode = "report"
	_refresh_ui()
	visible = true


func close_panel() -> void:
	visible = false
	closed.emit()


func refresh_live() -> void:
	if visible and _mode == "active":
		_refresh_active_view()


func _refresh_ui() -> void:
	_prep_box.visible = (_mode == "prep")
	_active_box.visible = (_mode == "active")
	_report_box.visible = (_mode == "report")
	_close_btn.text = tr("BTN_CLOSE")
	_close_btn.visible = (_mode != "report")

	match _mode:
		"prep": _refresh_prep_view()
		"active": _refresh_active_view()
		"report": _refresh_report_view()


func _refresh_prep_view() -> void:
	if _network == null or _survivor == null or _survivor.profile == null:
		return
	var is_vi := TranslationServer.get_locale().begins_with("vi")
	var p: Resource = _survivor.profile
	_title_lbl.text = "%s — %s" % [tr("EXP_PREP_TITLE"), _network.get_location_name(_location_id)]

	if ResourceLoader.exists(str(p.portrait_path)):
		_surv_portrait.texture = load(str(p.portrait_path)) as Texture2D

	var extra_kg := 6.0 if bool(_selected_gear.get("backpack", false)) else 0.0
	var total_cap := float(p.carrying_capacity_kg) + extra_kg
	if _party_mgr != null and _selected_team_ids.size() >= 2:
		for tid in _selected_team_ids:
			if tid != str(p.id):
				var ps: Node = _party_mgr.get_survivor(tid)
				if ps != null and ps.profile != null:
					total_cap += float(ps.profile.carrying_capacity_kg)

	if _team_row != null:
		for c in _team_row.get_children():
			_team_row.remove_child(c)
			c.queue_free()
		var onboard: Array = _party_mgr.get_onboard_living_survivors() if _party_mgr != null else []
		_team_row.visible = (onboard.size() >= 2)
		if onboard.size() >= 2:
			var tl := Label.new()
			tl.text = tr("EXP_CREW_PICKER")
			tl.add_theme_font_size_override("font_size", 10)
			tl.add_theme_color_override("font_color", Color(0.86, 0.80, 0.62))
			_team_row.add_child(tl)
			for ms in onboard:
				var mpid := str(ms.profile.id)
				var active_in := _selected_team_ids.has(mpid)
				var tb := Button.new()
				tb.text = ("✓ " if active_in else "") + "%s (%.0fkg)" % [str(ms.profile.short_name), float(ms.profile.carrying_capacity_kg)]
				tb.custom_minimum_size = Vector2(105, 28)
				tb.add_theme_font_size_override("font_size", 11)
				tb.modulate = Color(1.0, 0.88, 0.58) if active_in else Color(0.78, 0.80, 0.84)
				tb.pressed.connect(func() -> void:
					if _selected_team_ids.has(mpid):
						if _selected_team_ids.size() > 1:
							_selected_team_ids.erase(mpid)
					elif _selected_team_ids.size() < 2:
						_selected_team_ids.append(mpid)
					_refresh_prep_view()
				)
				_team_row.add_child(tb)
	if is_vi:
		_surv_info_lbl.text = (
			"%s  •  Kỹ năng Sinh tồn: %d  •  Sức mang: %.0f kg\n" % [str(p.display_name), int(p.skill_survival), total_cap]
			+ "Thể chất: %s (Máu %.0f%%, Thể lực %.0f%%)  •  Tinh thần: %s" % [_survivor.get_physical_condition(), float(_survivor.health), float(_survivor.energy), _survivor.get_mental_condition()]
		)
	else:
		_surv_info_lbl.text = (
			"%s  •  Survival Skill: %d  •  Carrying Capacity: %.0f kg\n" % [str(p.display_name), int(p.skill_survival), total_cap]
			+ "Physical: %s (HP %.0f%%, Energy %.0f%%)  •  Mental: %s" % [_survivor.get_physical_condition(), float(_survivor.health), float(_survivor.energy), _survivor.get_mental_condition()]
		)

	var loc: Dictionary = _network.get_location(_location_id)
	var danger := int(loc.get("danger", 1))
	var res_names: Array[String] = []
	for rid in loc.get("resource_tags", []):
		res_names.append(str(ItemDB.get_item(str(rid)).get("name", rid)))
	_loc_info_lbl.text = "%s: %s  •  %s: %s" % [
		tr("MAP_DANGER"), tr("DANGER_%d" % clampi(danger, 1, 5)),
		tr("MAP_KNOWN_RES"), ", ".join(res_names),
	]

	# Area buttons
	for c in _area_row.get_children():
		c.queue_free()
	for a in loc.get("search_areas", []):
		var aid := str(a["id"])
		var rem: int = _network.get_remaining_searches(_location_id, aid)
		var b := Button.new()
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 34)
		b.text = "%s (%d)" % [_network.get_area_name(_location_id, aid), rem]
		b.disabled = (rem <= 0)
		b.modulate = Color(1.0, 0.86, 0.58) if aid == _selected_area_id else Color(0.82, 0.84, 0.88)
		b.pressed.connect(func() -> void:
			_selected_area_id = aid
			_refresh_prep_view()
		)
		_area_row.add_child(b)

	# Duration buttons
	for c in _dur_row.get_children():
		c.queue_free()
	for did in ["quick", "standard", "extended"]:
		var dcfg: Dictionary = BalanceScript.EXPEDITION_DURATIONS[did]
		var b := Button.new()
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 34)
		b.text = tr(str(dcfg["tr_key"]))
		b.modulate = Color(1.0, 0.86, 0.58) if did == _selected_dur_id else Color(0.82, 0.84, 0.88)
		b.pressed.connect(func() -> void:
			_selected_dur_id = did
			_refresh_prep_view()
		)
		_dur_row.add_child(b)

	# Real inventory equipment checkboxes
	for c in _gear_grid.get_children():
		c.queue_free()
	for eid in ItemDB.get_expedition_equipment_ids():
		var have: int = _inv.get_total_qty(eid) if _inv != null else 0
		if have <= 0:
			_selected_gear.erase(eid)
		var def: Dictionary = ItemDB.get_item(eid)
		var cb := CheckBox.new()
		cb.text = "%s (x%d)" % [str(def.get("name", eid)), have]
		cb.disabled = (have <= 0)
		cb.button_pressed = bool(_selected_gear.get(eid, false)) and have > 0
		cb.toggled.connect(func(on: bool) -> void:
			if on:
				_selected_gear[eid] = true
			else:
				_selected_gear.erase(eid)
			_refresh_prep_view()
		)
		_gear_grid.add_child(cb)

	# Expected return time & validation
	var dcfg_sel: Dictionary = BalanceScript.EXPEDITION_DURATIONS[_selected_dur_id]
	var dur_h := float(dcfg_sel["hours"])
	var ret_txt := "+%.0fh" % dur_h
	if _day_night != null:
		var tot := float(_day_night.current_hour) + dur_h
		var h := fposmod(tot, 24.0)
		ret_txt = "%02d:%02d" % [int(floor(h)), int(floor((h - floor(h)) * 60.0))]
	_eta_lbl.text = tr("EXP_RETURN_ETA_FMT") % [dur_h, ret_txt]

	var chosen_ids: Array[String] = []
	for k in _selected_gear.keys():
		if bool(_selected_gear[k]):
			chosen_ids.append(str(k))
	var valid: Dictionary = _scav_mgr.can_start_expedition(_location_id, _selected_area_id, _selected_dur_id, chosen_ids, _network, _loco, _inv, _survivor) if _scav_mgr != null else {"ok": false, "reason": ""}
	_err_lbl.visible = not bool(valid["ok"])
	_err_lbl.text = str(valid.get("reason", ""))
	_launch_btn.text = tr("EXP_LAUNCH_BTN")
	_launch_btn.disabled = not bool(valid["ok"])


func _refresh_active_view() -> void:
	if _scav_mgr == null or not _scav_mgr.is_expedition_active():
		close_panel()
		return
	var exp: Dictionary = _scav_mgr.get_active_expedition()
	var lid := str(exp["location_id"])
	var aid := str(exp["area_id"])
	var lname: String = str(_network.get_location_name(lid)) if _network != null else lid
	var aname: String = str(_network.get_area_name(lid, aid)) if _network != null else aid
	var sname := str(_survivor.profile.display_name) if (_survivor != null and _survivor.profile != null) else "Survivor"

	_title_lbl.text = tr("EXP_ACTIVE_TITLE")
	_act_summary_lbl.text = tr("EXP_ACTIVE_FMT") % [
		sname, lname, aname,
		float(exp["elapsed_hours"]), float(exp["duration_hours"]),
		_scav_mgr.get_remaining_hours(),
	]
	_act_bar.value = _scav_mgr.get_progress_01()

	var gear: Dictionary = exp.get("reserved_equipment", {})
	var gparts: Array[String] = []
	for gid in gear.keys():
		gparts.append("%s x%d" % [str(ItemDB.get_item(str(gid)).get("name", gid)), int(gear[gid])])
	_act_gear_lbl.text = "%s: %s" % [tr("EXP_RESERVED_GEAR"), ", ".join(gparts) if not gparts.is_empty() else tr("STATION_NONE_YET")]
	_abort_btn.text = tr("EXP_ABORT_BTN")


func _refresh_report_view() -> void:
	var is_vi := TranslationServer.get_locale().begins_with("vi")
	var r := _last_report
	var outcome := str(r.get("outcome", "successful"))
	var out_tr := tr("EXP_OUT_" + outcome.to_upper())
	var lid := str(r.get("location_id", ""))
	var aid := str(r.get("area_id", ""))
	var lname: String = str(_network.get_location_name(lid)) if _network != null else lid
	var aname: String = str(_network.get_area_name(lid, aid)) if _network != null else aid

	_title_lbl.text = tr("EXP_REPORT_TITLE")
	_rep_header_lbl.text = "%s  •  %s (%s)  •  %.1fh" % [out_tr, lname, aname, float(r.get("time_spent_hours", 0.0))]

	var lines: Array[String] = []
	var rec: Dictionary = r.get("recovered_items", {})
	lines.append("— %s —" % tr("SCAV_RECEIPT_HDR"))
	if rec.is_empty():
		lines.append("  • %s" % tr("STATION_NONE_YET"))
	else:
		var pool_lbl := tr("INV_POOL_SHARED")
		for iid in rec.keys():
			var qty := int(rec[iid])
			var name_i := str(ItemDB.get_item(str(iid)).get("name", iid))
			var now_stock: int = _inv.get_train_qty(str(iid)) if _inv != null else -1
			if now_stock >= 0:
				var prev_stock := maxi(0, now_stock - qty)
				lines.append("  • %s: +%d  →  %s (%d → %d)" % [name_i, qty, pool_lbl, prev_stock, now_stock])
			else:
				lines.append("  • %s: +%d  →  %s" % [name_i, qty, pool_lbl])

	var ret_gear: Dictionary = r.get("returned_equipment", {})
	if not ret_gear.is_empty():
		var gparts: Array[String] = []
		for gid in ret_gear.keys():
			gparts.append("%s ×%d" % [str(ItemDB.get_item(str(gid)).get("name", gid)), int(ret_gear[gid])])
		lines.append("%s: %s" % [tr("SCAV_GEAR_RETURNED"), ", ".join(gparts)])

	var cons: Dictionary = r.get("consumed_equipment", {})
	if not cons.is_empty():
		var cparts: Array[String] = []
		for cid in cons.keys():
			cparts.append("%s ×%d" % [str(ItemDB.get_item(str(cid)).get("name", cid)), int(cons[cid])])
		lines.append("%s: %s" % [tr("SCAV_GEAR_CONSUMED"), ", ".join(cparts)])

	var deltas: Dictionary = r.get("stat_deltas", {})
	if is_vi:
		lines.append("Thay đổi thể trạng: Máu %+.0f • Thể lực %+.0f • No %+.0f • Nước %+.0f • Tinh thần %+.0f" % [
			float(deltas.get("health", 0.0)), float(deltas.get("energy", 0.0)),
			float(deltas.get("satiety", 0.0)), float(deltas.get("hydration", 0.0)), float(deltas.get("morale", 0.0))
		])
	else:
		lines.append("Condition Changes: Health %+.0f • Energy %+.0f • Satiety %+.0f • Hydration %+.0f • Morale %+.0f" % [
			float(deltas.get("health", 0.0)), float(deltas.get("energy", 0.0)),
			float(deltas.get("satiety", 0.0)), float(deltas.get("hydration", 0.0)), float(deltas.get("morale", 0.0))
		])
	if bool(r.get("suffered_injury", false)):
		lines.append("⚠ " + tr("EXP_REP_INJURY_WARN"))

	var decs: Array = r.get("decisions_made", [])
	if not decs.is_empty():
		lines.append(tr("EXP_REP_DECISIONS") + ": " + " | ".join(decs))
	var discs: Array = r.get("discoveries", [])
	if not discs.is_empty():
		lines.append(tr("EXP_REP_DISCOVERIES") + ": " + " | ".join(discs))
	lines.append("%s: %s" % [tr("EXP_REP_COND_AFTER"), str(r.get("condition_after", ""))])

	_rep_body_lbl.text = "\n".join(lines)
	_rep_ok_btn.text = tr("BTN_CONFIRM")


func _on_launch_pressed() -> void:
	var chosen_ids: Array[String] = []
	for k in _selected_gear.keys():
		if bool(_selected_gear[k]):
			chosen_ids.append(str(k))
	visible = false
	team_launch_requested.emit(_location_id, _selected_area_id, _selected_dur_id, chosen_ids, _selected_team_ids.duplicate())
	launch_requested.emit(_location_id, _selected_area_id, _selected_dur_id, chosen_ids)


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.02, 0.024, 0.03, 0.84)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(640, 0)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.06, 0.064, 0.072, 0.97)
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

	_body_box = VBoxContainer.new()
	_body_box.add_theme_constant_override("separation", 8)
	panel.add_child(_body_box)

	var hdr := HBoxContainer.new()
	_body_box.add_child(hdr)
	_title_lbl = Label.new()
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_lbl.add_theme_font_size_override("font_size", 17)
	_title_lbl.add_theme_color_override("font_color", Color(0.92, 0.84, 0.66))
	hdr.add_child(_title_lbl)

	# --- PREP BOX ---
	_prep_box = VBoxContainer.new()
	_prep_box.add_theme_constant_override("separation", 8)
	_body_box.add_child(_prep_box)

	var srow := HBoxContainer.new()
	srow.add_theme_constant_override("separation", 10)
	_prep_box.add_child(srow)

	_surv_portrait = TextureRect.new()
	_surv_portrait.custom_minimum_size = Vector2(54, 54)
	_surv_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_surv_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	srow.add_child(_surv_portrait)

	_surv_info_lbl = Label.new()
	_surv_info_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_surv_info_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_surv_info_lbl.add_theme_font_size_override("font_size", 11)
	_surv_info_lbl.add_theme_color_override("font_color", Color(0.86, 0.88, 0.88))
	srow.add_child(_surv_info_lbl)

	_team_row = HBoxContainer.new()
	_team_row.add_theme_constant_override("separation", 6)
	_team_row.visible = false
	_prep_box.add_child(_team_row)

	_loc_info_lbl = Label.new()
	_loc_info_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_loc_info_lbl.add_theme_font_size_override("font_size", 11)
	_loc_info_lbl.add_theme_color_override("font_color", Color(0.86, 0.70, 0.46))
	_prep_box.add_child(_loc_info_lbl)

	_area_row = HBoxContainer.new()
	_area_row.add_theme_constant_override("separation", 6)
	_prep_box.add_child(_area_row)

	_dur_row = HBoxContainer.new()
	_dur_row.add_theme_constant_override("separation", 6)
	_prep_box.add_child(_dur_row)

	_gear_grid = GridContainer.new()
	_gear_grid.columns = 2
	_gear_grid.add_theme_constant_override("h_separation", 10)
	_gear_grid.add_theme_constant_override("v_separation", 4)
	_prep_box.add_child(_gear_grid)

	_eta_lbl = Label.new()
	_eta_lbl.add_theme_font_size_override("font_size", 11)
	_eta_lbl.add_theme_color_override("font_color", Color(0.80, 0.86, 0.78))
	_prep_box.add_child(_eta_lbl)

	_err_lbl = Label.new()
	_err_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_err_lbl.add_theme_font_size_override("font_size", 11)
	_err_lbl.add_theme_color_override("font_color", Color(0.94, 0.54, 0.42))
	_prep_box.add_child(_err_lbl)

	_launch_btn = Button.new()
	_launch_btn.name = "LaunchExpeditionButton"
	_launch_btn.custom_minimum_size = Vector2(0, 38)
	_launch_btn.pressed.connect(_on_launch_pressed)
	_prep_box.add_child(_launch_btn)

	# --- ACTIVE BOX ---
	_active_box = VBoxContainer.new()
	_active_box.add_theme_constant_override("separation", 10)
	_body_box.add_child(_active_box)

	_act_summary_lbl = Label.new()
	_act_summary_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_act_summary_lbl.add_theme_font_size_override("font_size", 12)
	_active_box.add_child(_act_summary_lbl)

	_act_bar = ProgressBar.new()
	_act_bar.max_value = 1.0
	_act_bar.custom_minimum_size = Vector2(0, 14)
	_active_box.add_child(_act_bar)

	_act_gear_lbl = Label.new()
	_act_gear_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_act_gear_lbl.add_theme_font_size_override("font_size", 11)
	_act_gear_lbl.add_theme_color_override("font_color", Color(0.76, 0.78, 0.80))
	_active_box.add_child(_act_gear_lbl)

	_abort_btn = Button.new()
	_abort_btn.custom_minimum_size = Vector2(0, 36)
	_abort_btn.pressed.connect(func() -> void:
		visible = false
		abort_requested.emit()
	)
	_active_box.add_child(_abort_btn)

	# --- REPORT BOX ---
	_report_box = VBoxContainer.new()
	_report_box.add_theme_constant_override("separation", 10)
	_body_box.add_child(_report_box)

	_rep_header_lbl = Label.new()
	_rep_header_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_rep_header_lbl.add_theme_font_size_override("font_size", 14)
	_rep_header_lbl.add_theme_color_override("font_color", Color(0.92, 0.76, 0.46))
	_report_box.add_child(_rep_header_lbl)

	_rep_body_lbl = Label.new()
	_rep_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_rep_body_lbl.add_theme_font_size_override("font_size", 12)
	_rep_body_lbl.add_theme_color_override("font_color", Color(0.86, 0.87, 0.86))
	_report_box.add_child(_rep_body_lbl)

	_rep_ok_btn = Button.new()
	_rep_ok_btn.custom_minimum_size = Vector2(0, 36)
	_rep_ok_btn.pressed.connect(func() -> void:
		visible = false
		report_acknowledged.emit()
		closed.emit()
	)
	_report_box.add_child(_rep_ok_btn)

	_close_btn = Button.new()
	_close_btn.custom_minimum_size = Vector2(0, 32)
	_close_btn.pressed.connect(close_panel)
	_body_box.add_child(_close_btn)
