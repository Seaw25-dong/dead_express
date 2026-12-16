extends Control

# Distressed Morning Report screen displaying actual overnight simulation results (V0.4.2).

signal continue_pressed

var _title_lbl: Label
var _body_lbl: Label
var _cond_lbl: Label
var _btn: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build_ui()


func show_report(report: Dictionary) -> void:
	_title_lbl.text = tr("MORNING_TITLE") % int(report.get("new_day", 2))
	var lines: Array = report.get("lines", [])
	var joined := ""
	for l in lines:
		joined += "• %s\n" % str(l)
	_body_lbl.text = joined.strip_edges()
	_cond_lbl.text = str(report.get("condition", ""))
	_btn.text = tr("MORNING_CONTINUE")
	visible = true


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.02, 0.024, 0.03, 0.88)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(500, 0)
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.075, 0.072, 0.066, 0.97)
	s.border_color = Color(0.72, 0.64, 0.50, 0.85)
	s.set_border_width_all(1)
	s.set_corner_radius_all(4)
	s.content_margin_left = 20
	s.content_margin_right = 20
	s.content_margin_top = 16
	s.content_margin_bottom = 16
	panel.add_theme_stylebox_override("panel", s)
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	panel.add_child(vbox)

	_title_lbl = Label.new()
	_title_lbl.add_theme_font_size_override("font_size", 18)
	_title_lbl.add_theme_color_override("font_color", Color(0.92, 0.84, 0.68))
	vbox.add_child(_title_lbl)

	vbox.add_child(HSeparator.new())

	_body_lbl = Label.new()
	_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_lbl.add_theme_font_size_override("font_size", 13)
	_body_lbl.add_theme_color_override("font_color", Color(0.88, 0.88, 0.86))
	vbox.add_child(_body_lbl)

	_cond_lbl = Label.new()
	_cond_lbl.add_theme_font_size_override("font_size", 12)
	_cond_lbl.add_theme_color_override("font_color", Color(0.86, 0.72, 0.52))
	vbox.add_child(_cond_lbl)

	_btn = Button.new()
	_btn.custom_minimum_size = Vector2(0, 38)
	_btn.pressed.connect(func() -> void:
		visible = false
		continue_pressed.emit()
	)
	vbox.add_child(_btn)
