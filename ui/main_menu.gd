extends Control

# Cinematic Main Menu over live rainy train for DEAD EXPRESS V0.4.2 (Vietnamese default + English).

signal new_game_requested
signal continue_requested
signal load_game_requested
signal settings_requested

var _continue_btn: Button
var _new_btn: Button
var _load_btn: Button
var _settings_btn: Button
var _credits_btn: Button
var _sub_lbl: Label
var _save_hint_lbl: Label
var _credits_panel: PanelContainer
var _credits_title: Label
var _credits_body: Label
var _credits_close: Button
var _foot_lbl: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()
	refresh_localization()
	refresh_save_state()

	var lm := get_node_or_null("/root/LocalizationManager")
	if lm != null:
		lm.language_changed.connect(func(_loc: String) -> void:
			refresh_localization()
			refresh_save_state()
		)


func refresh_localization() -> void:
	var ver := str(ProjectSettings.get_setting("application/config/version", "0.4.2"))
	if _sub_lbl: _sub_lbl.text = tr("MENU_SUBTITLE") % ver
	if _continue_btn: _continue_btn.text = tr("MENU_CONTINUE")
	if _new_btn: _new_btn.text = tr("MENU_NEW_GAME")
	if _load_btn: _load_btn.text = tr("MENU_LOAD_GAME")
	if _settings_btn: _settings_btn.text = tr("MENU_SETTINGS")
	if _credits_btn: _credits_btn.text = tr("MENU_CREDITS")
	if _foot_lbl: _foot_lbl.text = tr("MENU_OFFLINE_TAG")
	if _credits_title: _credits_title.text = tr("MENU_CREDITS_TITLE")
	if _credits_body: _credits_body.text = tr("MENU_CREDITS_BODY")
	if _credits_close: _credits_close.text = tr("BTN_CLOSE")


func refresh_save_state() -> void:
	var gs := get_node_or_null("/root/GameState")
	var valid_save: bool = (gs != null and bool(gs.has_valid_save()))
	if _continue_btn != null:
		_continue_btn.disabled = not valid_save
		_continue_btn.modulate = Color(1.0, 0.96, 0.90, 1.0) if valid_save else Color(0.55, 0.58, 0.62, 0.65)
	if _load_btn != null:
		_load_btn.disabled = not valid_save
		_load_btn.modulate = Color(0.95, 0.96, 0.98, 1.0) if valid_save else Color(0.55, 0.58, 0.62, 0.65)
	if _save_hint_lbl != null:
		if valid_save and gs != null:
			var nm := "Tomasz Kowalski" if str(gs.selected_character_id) == "tomasz_kowalski" else "Elena Markovic"
			_save_hint_lbl.text = "%s • %s" % [nm, tr("HUD_DAY_FMT") % [int(gs.saved_day), 100]]
		else:
			_save_hint_lbl.text = tr("MENU_NO_SAVE")


func _build_ui() -> void:
	var tint := ColorRect.new()
	tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tint.color = Color(0.025, 0.032, 0.042, 0.44)
	tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tint)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 40)
	margin.add_theme_constant_override("margin_right", 40)
	margin.add_theme_constant_override("margin_top", 26)
	margin.add_theme_constant_override("margin_bottom", 24)
	add_child(margin)

	var hbox := HBoxContainer.new()
	hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_child(hbox)

	var menu_panel := PanelContainer.new()
	menu_panel.custom_minimum_size = Vector2(320, 0)
	menu_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var pstyle := StyleBoxFlat.new()
	pstyle.bg_color = Color(0.055, 0.058, 0.062, 0.88)
	pstyle.border_color = Color(0.66, 0.58, 0.46, 0.72)
	pstyle.set_border_width_all(1)
	pstyle.border_width_left = 3
	pstyle.set_corner_radius_all(3)
	pstyle.content_margin_left = 22
	pstyle.content_margin_right = 22
	pstyle.content_margin_top = 18
	pstyle.content_margin_bottom = 16
	menu_panel.add_theme_stylebox_override("panel", pstyle)
	hbox.add_child(menu_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	menu_panel.add_child(vbox)

	var title := Label.new()
	title.text = "DEAD EXPRESS"
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color(0.92, 0.86, 0.74))
	vbox.add_child(title)

	_sub_lbl = Label.new()
	_sub_lbl.add_theme_font_size_override("font_size", 11)
	_sub_lbl.add_theme_color_override("font_color", Color(0.68, 0.70, 0.74))
	vbox.add_child(_sub_lbl)

	_save_hint_lbl = Label.new()
	_save_hint_lbl.add_theme_font_size_override("font_size", 10)
	_save_hint_lbl.add_theme_color_override("font_color", Color(0.84, 0.74, 0.56))
	vbox.add_child(_save_hint_lbl)

	vbox.add_child(HSeparator.new())

	_continue_btn = _make_btn(func() -> void: continue_requested.emit())
	vbox.add_child(_continue_btn)
	_new_btn = _make_btn(func() -> void: new_game_requested.emit())
	vbox.add_child(_new_btn)
	_load_btn = _make_btn(func() -> void: load_game_requested.emit())
	vbox.add_child(_load_btn)
	_settings_btn = _make_btn(func() -> void: settings_requested.emit())
	vbox.add_child(_settings_btn)
	_credits_btn = _make_btn(func() -> void:
		if _credits_panel != null:
			_credits_panel.visible = not _credits_panel.visible
	)
	vbox.add_child(_credits_btn)

	_foot_lbl = Label.new()
	_foot_lbl.add_theme_font_size_override("font_size", 10)
	_foot_lbl.add_theme_color_override("font_color", Color(0.56, 0.60, 0.64))
	vbox.add_child(_foot_lbl)

	# Credits popup
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_child(sp)

	_credits_panel = PanelContainer.new()
	_credits_panel.custom_minimum_size = Vector2(330, 0)
	_credits_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_credits_panel.visible = false
	_credits_panel.add_theme_stylebox_override("panel", pstyle)
	hbox.add_child(_credits_panel)

	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 8)
	_credits_panel.add_child(cv)

	_credits_title = Label.new()
	_credits_title.add_theme_font_size_override("font_size", 14)
	_credits_title.add_theme_color_override("font_color", Color(0.90, 0.82, 0.66))
	cv.add_child(_credits_title)

	_credits_body = Label.new()
	_credits_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_credits_body.add_theme_font_size_override("font_size", 12)
	_credits_body.add_theme_color_override("font_color", Color(0.84, 0.84, 0.82))
	cv.add_child(_credits_body)

	_credits_close = _make_btn(func() -> void: _credits_panel.visible = false)
	cv.add_child(_credits_close)


func _make_btn(cb: Callable) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, 36)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", 13)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.08, 0.085, 0.092, 0.86)
	st.border_color = Color(0.48, 0.46, 0.42, 0.56)
	st.set_border_width_all(1)
	st.set_corner_radius_all(3)
	st.content_margin_left = 12
	b.add_theme_stylebox_override("normal", st)
	var hv := st.duplicate()
	hv.bg_color = Color(0.16, 0.145, 0.125, 0.95)
	hv.border_color = Color(0.88, 0.74, 0.52, 0.90)
	b.add_theme_stylebox_override("hover", hv)
	b.add_theme_stylebox_override("pressed", hv)
	b.pressed.connect(cb)
	return b
