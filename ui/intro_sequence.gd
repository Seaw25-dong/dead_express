extends Control

# Localized skippable character-specific opening sequence for DEAD EXPRESS V0.4.2.

signal intro_finished

var _slides: Array[String] = []
var _idx: int = 0
var _title_lbl: Label
var _body_lbl: Label
var _next_btn: Button
var _skip_btn: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build_ui()


func start_intro(profile: Resource) -> void:
	_slides.clear()
	var pid := str(profile.id) if profile != null else "tomasz_kowalski"
	var pre_map := {
		"tomasz_kowalski": "INTRO_TOMASZ_",
		"elena_markovic": "INTRO_ELENA_",
		"viktor_novak": "INTRO_VIKTOR_",
		"maja_zielinska": "INTRO_MAJA_",
	}
	var pre: String = str(pre_map.get(pid, "INTRO_TOMASZ_"))
	for k in [1, 2, 3, 4]:
		_slides.append(tr("%s%d" % [pre, k]))
	_idx = 0
	_title_lbl.text = "%s  —  %s" % [str(profile.display_name) if profile else "Survivor", tr("HUD_DAY_FMT") % [1, 100]]
	_skip_btn.text = tr("BTN_SKIP")
	_refresh_slide()
	visible = true


func skip_intro() -> void:
	visible = false
	intro_finished.emit()


func _refresh_slide() -> void:
	if _idx >= _slides.size():
		skip_intro()
		return
	_body_lbl.text = _slides[_idx]
	_next_btn.text = tr("CHAR_BEGIN_EXPEDITION") if _idx == _slides.size() - 1 else tr("BTN_NEXT")


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.02, 0.024, 0.03, 0.92)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(560, 0)
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.065, 0.068, 0.074, 0.96)
	s.border_color = Color(0.66, 0.58, 0.46, 0.78)
	s.set_border_width_all(1)
	s.set_corner_radius_all(4)
	s.content_margin_left = 24
	s.content_margin_right = 24
	s.content_margin_top = 20
	s.content_margin_bottom = 20
	panel.add_theme_stylebox_override("panel", s)
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	panel.add_child(vbox)

	_title_lbl = Label.new()
	_title_lbl.add_theme_font_size_override("font_size", 16)
	_title_lbl.add_theme_color_override("font_color", Color(0.90, 0.80, 0.62))
	vbox.add_child(_title_lbl)

	_body_lbl = Label.new()
	_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_lbl.custom_minimum_size = Vector2(0, 86)
	_body_lbl.add_theme_font_size_override("font_size", 14)
	_body_lbl.add_theme_color_override("font_color", Color(0.88, 0.88, 0.86))
	vbox.add_child(_body_lbl)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	vbox.add_child(row)

	_skip_btn = Button.new()
	_skip_btn.custom_minimum_size = Vector2(120, 36)
	_skip_btn.pressed.connect(skip_intro)
	row.add_child(_skip_btn)

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(sp)

	_next_btn = Button.new()
	_next_btn.custom_minimum_size = Vector2(180, 36)
	_next_btn.pressed.connect(func() -> void:
		_idx += 1
		_refresh_slide()
	)
	row.add_child(_next_btn)
