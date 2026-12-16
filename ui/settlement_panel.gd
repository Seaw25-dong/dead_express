extends Control

# Settlement Preparation Interface for DEAD EXPRESS V0.5.0.
# Shows campaign deadline, all 10 long-term settlement requirements, clearly distinguishes
# Available Onboard Survival Supplies from Reserved Settlement Supplies, and labels
# future campaign objectives transparently without false completion claims.

signal closed

const ItemDB := preload("res://data/item_database.gd")

var _settlement: Node
var _inv: Node
var _day_night: Node

var _title_lbl: Label
var _deadline_lbl: Label
var _note_lbl: Label
var _list_box: VBoxContainer
var _close_btn: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build_ui()


func open_panel(settlement_mgr: Node, inv: Node, day_night: Node) -> void:
	_settlement = settlement_mgr
	_inv = inv
	_day_night = day_night
	refresh_ui()
	visible = true


func close_panel() -> void:
	visible = false
	closed.emit()


func refresh_ui() -> void:
	if _settlement == null:
		return
	var cur_day: int = int(_day_night.current_day) if _day_night != null else 1
	var rem_days: int = _settlement.get_days_remaining(cur_day)
	var pct: float = _settlement.get_overall_readiness_pct(_inv)

	_title_lbl.text = tr("SETTLE_TITLE")
	_deadline_lbl.text = tr("SETTLE_DEADLINE_FMT") % [cur_day, rem_days, pct]
	_note_lbl.text = tr("SETTLE_RESERVE_EXPLAIN")
	_close_btn.text = tr("BTN_CLOSE")

	for c in _list_box.get_children():
		c.queue_free()

	var rows: Array = _settlement.get_requirement_progress(_inv)
	for r in rows:
		var row_panel := PanelContainer.new()
		var rs := StyleBoxFlat.new()
		rs.bg_color = Color(0.075, 0.080, 0.088, 0.94)
		rs.border_color = Color(0.36, 0.35, 0.32, 0.55)
		rs.set_border_width_all(1)
		rs.set_content_margin_all(7)
		row_panel.add_theme_stylebox_override("panel", rs)
		_list_box.add_child(row_panel)

		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 4)
		row_panel.add_child(vb)

		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 8)
		vb.add_child(top)

		var name_lbl := Label.new()
		name_lbl.text = tr(str(r["tr_key"]))
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.add_theme_font_size_override("font_size", 12)
		name_lbl.add_theme_color_override("font_color", Color(0.92, 0.88, 0.78))
		top.add_child(name_lbl)

		var val_lbl := Label.new()
		if bool(r["planned_future"]):
			val_lbl.text = "%d / %d  •  [%s]" % [int(r["reserved"]), int(r["target"]), tr("SETTLE_PLANNED_TAG")]
			val_lbl.add_theme_color_override("font_color", Color(0.76, 0.74, 0.68))
		else:
			val_lbl.text = tr("SETTLE_ROW_FMT") % [int(r["reserved"]), int(r["target"]), int(r["available_onboard"])]
			val_lbl.add_theme_color_override("font_color", Color(0.76, 0.88, 0.76) if int(r["reserved"]) >= int(r["target"]) else Color(0.88, 0.76, 0.54))
		val_lbl.add_theme_font_size_override("font_size", 11)
		top.add_child(val_lbl)

		var bar := ProgressBar.new()
		bar.max_value = 1.0
		bar.value = float(r["pct"])
		bar.custom_minimum_size = Vector2(0, 6)
		bar.show_percentage = false
		vb.add_child(bar)

		if bool(r["planned_future"]):
			var nlbl := Label.new()
			nlbl.text = tr(str(r.get("note_key", "SETTLE_PLANNED_TAG")))
			nlbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			nlbl.add_theme_font_size_override("font_size", 10)
			nlbl.add_theme_color_override("font_color", Color(0.68, 0.70, 0.72))
			vb.add_child(nlbl)
		else:
			# Reserve / Unreserve explicit controls (never consumes on view!)
			var act_row := HBoxContainer.new()
			act_row.add_theme_constant_override("separation", 6)
			vb.add_child(act_row)
			for raw_id in r.get("item_ids", []):
				var iid := str(raw_id)
				var def: Dictionary = ItemDB.get_item(iid)
				var avail_q: int = _inv.get_total_qty(iid) if _inv != null else 0
				var res_q: int = _settlement.get_reserved_qty(iid)

				var add_b := Button.new()
				add_b.text = "+1 %s (%d)" % [str(def.get("name", iid)), avail_q]
				add_b.disabled = (avail_q <= 0)
				add_b.add_theme_font_size_override("font_size", 10)
				add_b.pressed.connect(func() -> void:
					_settlement.reserve_from_inventory(iid, 1, _inv)
					refresh_ui()
				)
				act_row.add_child(add_b)

				if res_q > 0:
					var rem_b := Button.new()
					rem_b.text = "−1 (%d)" % res_q
					rem_b.add_theme_font_size_override("font_size", 10)
					rem_b.pressed.connect(func() -> void:
						_settlement.unreserve_to_inventory(iid, 1, _inv)
						refresh_ui()
					)
					act_row.add_child(rem_b)


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.02, 0.024, 0.03, 0.84)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(680, 0)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.055, 0.060, 0.068, 0.97)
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

	_deadline_lbl = Label.new()
	_deadline_lbl.add_theme_font_size_override("font_size", 13)
	_deadline_lbl.add_theme_color_override("font_color", Color(0.90, 0.72, 0.42))
	vbox.add_child(_deadline_lbl)

	_note_lbl = Label.new()
	_note_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note_lbl.add_theme_font_size_override("font_size", 11)
	_note_lbl.add_theme_color_override("font_color", Color(0.76, 0.78, 0.80))
	vbox.add_child(_note_lbl)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(630, 265)
	vbox.add_child(scroll)

	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 6)
	scroll.add_child(_list_box)

	_close_btn = Button.new()
	_close_btn.custom_minimum_size = Vector2(0, 32)
	_close_btn.pressed.connect(close_panel)
	vbox.add_child(_close_btn)
