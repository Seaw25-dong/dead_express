extends Control

# 7-Tab Functional Settings Menu for DEAD EXPRESS V0.4.2:
# General | Language | Camera | Graphics | Audio | Controls | Developer
# Fully localized in Vietnamese (default) and English with immediate live application.

signal closed
signal reset_camera_requested
signal save_requested
signal qa_panel_requested

const TAB_KEYS := ["general", "language", "camera", "graphics", "audio", "controls", "developer"]

var _panel: PanelContainer
var _title_lbl: Label
var _tab_buttons: Dictionary = {}
var _tab_boxes: Dictionary = {}
var _active_tab: String = "general"

# General
var _motion_toggle: CheckButton
var _nametag_toggle: CheckButton
var _dlg_dur_option: OptionButton
var _dlg_size_option: OptionButton

# Language
var _lang_option: OptionButton

# Camera
var _cam_dist_slider: HSlider
var _cam_dist_label: Label
var _preset_buttons: Dictionary = {}
var _pan_speed_slider: HSlider
var _pan_speed_label: Label
var _pinch_sens_slider: HSlider
var _pinch_sens_label: Label
var _smooth_toggle: CheckButton

# Graphics
var _quality_option: OptionButton
var _fps_option: OptionButton
var _scale_option: OptionButton
var _msaa_option: OptionButton
var _shadow_option: OptionButton
var _aniso_toggle: CheckButton
var _bright_slider: HSlider
var _bright_label: Label
var _grain_toggle: CheckButton
var _rain_toggle: CheckButton
var _weather_option: OptionButton

# Audio
var _aud_sliders: Dictionary = {}
var _aud_labels: Dictionary = {}

# Developer
var _perf_toggle: CheckButton


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_rebuild_all()

	var sm := get_node_or_null("/root/SettingsManager")
	if sm != null:
		sm.settings_changed.connect(_sync_from_manager)
	var lm := get_node_or_null("/root/LocalizationManager")
	if lm != null:
		lm.language_changed.connect(func(_loc: String) -> void: _rebuild_all())


func open_menu(initial_tab: String = "general") -> void:
	_sync_from_manager()
	select_tab(initial_tab)
	visible = true


func close_menu() -> void:
	visible = false
	closed.emit()


func select_tab(tab_name: String) -> void:
	_active_tab = tab_name if TAB_KEYS.has(tab_name) else "general"
	for k in _tab_boxes.keys():
		(_tab_boxes[k] as Control).visible = (k == _active_tab)
	for k in _tab_buttons.keys():
		(_tab_buttons[k] as Button).modulate = Color(1.0, 0.84, 0.60) if k == _active_tab else Color(0.82, 0.85, 0.88)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			if _panel and not _panel.get_global_rect().has_point(mb.global_position):
				close_menu()
				accept_event()


func _rebuild_all() -> void:
	for c in get_children():
		c.queue_free()
	_tab_buttons.clear()
	_tab_boxes.clear()
	_preset_buttons.clear()
	_aud_sliders.clear()
	_aud_labels.clear()
	_build_ui()
	_sync_from_manager()
	select_tab(_active_tab)


func _build_ui() -> void:
	var backdrop := ColorRect.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.02, 0.024, 0.03, 0.80)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(560, 0)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.065, 0.072, 0.080, 0.97)
	style.border_color = Color(0.60, 0.52, 0.40, 0.82)
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	_panel.add_theme_stylebox_override("panel", style)
	center.add_child(_panel)

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 8)
	_panel.add_child(outer)

	var hdr := HBoxContainer.new()
	outer.add_child(hdr)
	_title_lbl = Label.new()
	_title_lbl.text = tr("SET_TITLE")
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_lbl.add_theme_font_size_override("font_size", 15)
	_title_lbl.add_theme_color_override("font_color", Color(0.90, 0.78, 0.60))
	hdr.add_child(_title_lbl)

	var close_x := Button.new()
	close_x.text = "X"
	close_x.custom_minimum_size = Vector2(34, 28)
	close_x.pressed.connect(close_menu)
	hdr.add_child(close_x)

	# 7 Organized Tabs
	var tabs_row := HBoxContainer.new()
	tabs_row.add_theme_constant_override("separation", 4)
	outer.add_child(tabs_row)
	var tab_labels := {
		"general": tr("SET_TAB_GENERAL"),
		"language": tr("SET_TAB_LANGUAGE"),
		"camera": tr("SET_TAB_CAMERA"),
		"graphics": tr("SET_TAB_GRAPHICS"),
		"audio": tr("SET_TAB_AUDIO"),
		"controls": tr("SET_TAB_CONTROLS"),
		"developer": tr("SET_TAB_DEV"),
	}
	for k in TAB_KEYS:
		var b := Button.new()
		b.name = "Tab_%s" % k
		b.text = str(tab_labels[k])
		b.custom_minimum_size = Vector2(0, 30)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 11)
		b.pressed.connect(func() -> void: select_tab(k))
		tabs_row.add_child(b)
		_tab_buttons[k] = b

	outer.add_child(HSeparator.new())

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(526, 224)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(scroll)

	var holder := VBoxContainer.new()
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(holder)

	_build_general_tab(holder)
	_build_language_tab(holder)
	_build_camera_tab(holder)
	_build_graphics_tab(holder)
	_build_audio_tab(holder)
	_build_controls_tab(holder)
	_build_developer_tab(holder)

	outer.add_child(HSeparator.new())

	var footer_btns := HBoxContainer.new()
	footer_btns.add_theme_constant_override("separation", 8)
	outer.add_child(footer_btns)

	var save_btn := Button.new()
	save_btn.text = tr("BTN_SAVE_NOW")
	save_btn.custom_minimum_size = Vector2(0, 32)
	save_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save_btn.pressed.connect(func() -> void:
		save_requested.emit()
		close_menu()
	)
	footer_btns.add_child(save_btn)

	var done_btn := Button.new()
	done_btn.text = tr("BTN_CLOSE")
	done_btn.custom_minimum_size = Vector2(0, 32)
	done_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	done_btn.pressed.connect(close_menu)
	footer_btns.add_child(done_btn)

	var ver := str(ProjectSettings.get_setting("application/config/version", "0.4.2"))
	var foot := Label.new()
	foot.text = "DEAD EXPRESS v%s  •  com.seaw.deadexpress" % ver
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	foot.add_theme_font_size_override("font_size", 10)
	foot.add_theme_color_override("font_color", Color(0.56, 0.60, 0.66))
	outer.add_child(foot)


func _make_tab_box(parent: VBoxContainer, key: String) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 8)
	parent.add_child(box)
	_tab_boxes[key] = box
	return box


func _build_general_tab(parent: VBoxContainer) -> void:
	var box := _make_tab_box(parent, "general")
	_motion_toggle = _add_toggle(box, tr("SET_TRAIN_MOTION"), func(v: bool) -> void:
		var sm := get_node_or_null("/root/SettingsManager")
		if sm: sm.set_train_motion_enabled(v)
	)
	_nametag_toggle = _add_toggle(box, tr("SET_NAMETAG"), func(v: bool) -> void:
		var sm := get_node_or_null("/root/SettingsManager")
		if sm: sm.set_character_name_tag_enabled(v)
	)
	_dlg_dur_option = _add_option(box, tr("SET_DLG_DUR"), ["5s", "7.5s", "11s"], func(idx: int) -> void:
		var sm := get_node_or_null("/root/SettingsManager")
		if sm: sm.set_dialogue_duration([5.0, 7.5, 11.0][clampi(idx, 0, 2)])
	)
	_dlg_size_option = _add_option(box, tr("SET_DLG_SIZE"), ["11px", "13px", "16px"], func(idx: int) -> void:
		var sm := get_node_or_null("/root/SettingsManager")
		if sm: sm.set_dialogue_text_size([11, 13, 16][clampi(idx, 0, 2)])
	)


func _build_language_tab(parent: VBoxContainer) -> void:
	var box := _make_tab_box(parent, "language")
	_lang_option = _add_option(box, tr("SET_LANG_LABEL"), [tr("SET_LANG_VI"), tr("SET_LANG_EN")], func(idx: int) -> void:
		var sm := get_node_or_null("/root/SettingsManager")
		if sm: sm.set_language("vi" if idx == 0 else "en")
	)
	var note := Label.new()
	note.text = tr("SET_LANG_NOTE")
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.add_theme_font_size_override("font_size", 11)
	note.add_theme_color_override("font_color", Color(0.68, 0.72, 0.76))
	box.add_child(note)


func _build_camera_tab(parent: VBoxContainer) -> void:
	var box := _make_tab_box(parent, "camera")
	var dp := _add_slider(box, tr("SET_CAM_DIST"), 4.8, 15.8, 0.2, func(v: float) -> void:
		var sm := get_node_or_null("/root/SettingsManager")
		if sm: sm.set_camera_distance(v, true)
	)
	_cam_dist_slider = dp[0]; _cam_dist_label = dp[1]

	var prow := HBoxContainer.new()
	prow.add_theme_constant_override("separation", 6)
	box.add_child(prow)
	for pair in [["near", tr("SET_CAM_NEAR")], ["normal", tr("SET_CAM_NORMAL")], ["far", tr("SET_CAM_FAR")], ["custom", tr("SET_CAM_CUSTOM")]]:
		var k: String = pair[0]
		var b := Button.new()
		b.text = str(pair[1])
		b.custom_minimum_size = Vector2(0, 28)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func() -> void:
			var sm := get_node_or_null("/root/SettingsManager")
			if sm: sm.set_camera_preset(k)
		)
		prow.add_child(b)
		_preset_buttons[k] = b

	var pp := _add_slider(box, tr("SET_CAM_PAN"), 0.4, 2.5, 0.1, func(v: float) -> void:
		var sm := get_node_or_null("/root/SettingsManager")
		if sm: sm.set_camera_pan_speed(v)
	)
	_pan_speed_slider = pp[0]; _pan_speed_label = pp[1]

	var zp := _add_slider(box, tr("SET_CAM_PINCH"), 0.4, 2.5, 0.1, func(v: float) -> void:
		var sm := get_node_or_null("/root/SettingsManager")
		if sm: sm.set_camera_pinch_sensitivity(v)
	)
	_pinch_sens_slider = zp[0]; _pinch_sens_label = zp[1]

	_smooth_toggle = _add_toggle(box, tr("SET_CAM_SMOOTH"), func(v: bool) -> void:
		var sm := get_node_or_null("/root/SettingsManager")
		if sm: sm.set_camera_smooth_enabled(v)
	)

	var rbtn := Button.new()
	rbtn.text = tr("SET_CAM_RESET")
	rbtn.custom_minimum_size = Vector2(0, 30)
	rbtn.pressed.connect(func() -> void:
		var sm := get_node_or_null("/root/SettingsManager")
		if sm: sm.reset_camera_settings_to_default()
		reset_camera_requested.emit()
	)
	box.add_child(rbtn)


func _build_graphics_tab(parent: VBoxContainer) -> void:
	var box := _make_tab_box(parent, "graphics")
	_quality_option = _add_option(box, tr("SET_GFX_QUALITY"), [tr("OPT_GFX_PERF"), tr("OPT_GFX_BALANCED"), tr("OPT_GFX_QUALITY")], func(i: int) -> void:
		var sm := get_node_or_null("/root/SettingsManager")
		if sm: sm.set_graphics_quality(i)
	)
	_fps_option = _add_option(box, tr("SET_GFX_FPS"), ["30 FPS", "60 FPS"], func(i: int) -> void:
		var sm := get_node_or_null("/root/SettingsManager")
		if sm: sm.set_fps_limit(30 if i == 0 else 60)
	)
	_scale_option = _add_option(box, tr("SET_GFX_SCALE"), ["75%", "85%", "100%"], func(i: int) -> void:
		var sm := get_node_or_null("/root/SettingsManager")
		if sm: sm.set_render_resolution_scale([0.75, 0.85, 1.0][clampi(i, 0, 2)])
	)
	_msaa_option = _add_option(box, tr("SET_GFX_AA"), [tr("OPT_OFF"), "2x MSAA", "4x MSAA"], func(i: int) -> void:
		var sm := get_node_or_null("/root/SettingsManager")
		if sm: sm.set_msaa_level(i)
	)
	_shadow_option = _add_option(box, tr("SET_GFX_SHADOW"), [tr("OPT_OFF"), tr("OPT_MED"), tr("OPT_HIGH")], func(i: int) -> void:
		var sm := get_node_or_null("/root/SettingsManager")
		if sm: sm.set_shadow_quality(i)
	)
	_aniso_toggle = _add_toggle(box, tr("SET_GFX_ANISO"), func(v: bool) -> void:
		var sm := get_node_or_null("/root/SettingsManager")
		if sm: sm.set_anisotropic_filtering(v)
	)
	var bp := _add_slider(box, tr("SET_GFX_BRIGHT"), 0.80, 1.35, 0.05, func(v: float) -> void:
		var sm := get_node_or_null("/root/SettingsManager")
		if sm: sm.set_brightness(v)
	)
	_bright_slider = bp[0]; _bright_label = bp[1]
	_grain_toggle = _add_toggle(box, tr("SET_GFX_GRAIN"), func(v: bool) -> void:
		var sm := get_node_or_null("/root/SettingsManager")
		if sm: sm.set_film_grain_enabled(v)
	)
	_rain_toggle = _add_toggle(box, tr("HUD_WEATHER_RAIN"), func(v: bool) -> void:
		var sm := get_node_or_null("/root/SettingsManager")
		if sm: sm.set_rain_enabled(v)
	)
	_weather_option = _add_option(box, tr("SET_GFX_WEATHER"), [tr("OPT_LOW"), tr("OPT_MED"), tr("OPT_HIGH")], func(i: int) -> void:
		var sm := get_node_or_null("/root/SettingsManager")
		if sm: sm.set_weather_quality(i)
	)


func _build_audio_tab(parent: VBoxContainer) -> void:
	var box := _make_tab_box(parent, "audio")
	for pair in [
		["master", tr("SET_AUD_MASTER")],
		["music", tr("SET_AUD_MUSIC")],
		["environment", tr("SET_AUD_ENV")],
		["sfx", tr("SET_AUD_SFX")],
		["voice", tr("SET_AUD_VOICE")],
	]:
		var ch: String = pair[0]
		var sp := _add_slider(box, str(pair[1]), 0.0, 1.0, 0.05, func(v: float) -> void:
			var sm := get_node_or_null("/root/SettingsManager")
			if sm: sm.set_audio_volume(ch, v)
		)
		_aud_sliders[ch] = sp[0]
		_aud_labels[ch] = sp[1]


func _build_controls_tab(parent: VBoxContainer) -> void:
	var box := _make_tab_box(parent, "controls")
	var lbl := Label.new()
	lbl.text = tr("SET_CTRL_BODY")
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.add_theme_color_override("font_color", Color(0.84, 0.85, 0.86))
	box.add_child(lbl)


func _build_developer_tab(parent: VBoxContainer) -> void:
	var box := _make_tab_box(parent, "developer")
	_perf_toggle = _add_toggle(box, tr("SET_DEV_PERF"), func(v: bool) -> void:
		var sm := get_node_or_null("/root/SettingsManager")
		if sm: sm.set_perf_overlay_enabled(v)
	)
	var note := Label.new()
	note.text = tr("SET_DEV_NOTE")
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.add_theme_font_size_override("font_size", 11)
	note.add_theme_color_override("font_color", Color(0.68, 0.72, 0.76))
	box.add_child(note)
	if OS.is_debug_build():
		var qa_btn := Button.new()
		qa_btn.name = "DebugQALauncherButton"
		qa_btn.text = tr("SET_DEV_QA_BTN")
		qa_btn.custom_minimum_size = Vector2(0, 32)
		qa_btn.pressed.connect(func() -> void:
			close_menu()
			qa_panel_requested.emit()
		)
		box.add_child(qa_btn)


func _add_toggle(parent: VBoxContainer, text: String, cb: Callable) -> CheckButton:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var l := Label.new()
	l.text = text
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_font_size_override("font_size", 13)
	row.add_child(l)
	var btn := CheckButton.new()
	btn.toggled.connect(cb)
	row.add_child(btn)
	return btn


func _add_option(parent: VBoxContainer, text: String, items: Array, cb: Callable) -> OptionButton:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var l := Label.new()
	l.text = text
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_font_size_override("font_size", 13)
	row.add_child(l)
	var opt := OptionButton.new()
	opt.custom_minimum_size = Vector2(180, 30)
	for i in range(items.size()):
		opt.add_item(str(items[i]), i)
	opt.item_selected.connect(cb)
	row.add_child(opt)
	return opt


func _add_slider(parent: VBoxContainer, text: String, mn: float, mx: float, st: float, cb: Callable) -> Array:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	parent.add_child(col)
	var hdr := HBoxContainer.new()
	col.add_child(hdr)
	var l := Label.new()
	l.text = text
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_font_size_override("font_size", 12)
	hdr.add_child(l)
	var vl := Label.new()
	vl.add_theme_font_size_override("font_size", 12)
	vl.add_theme_color_override("font_color", Color(0.86, 0.76, 0.58))
	hdr.add_child(vl)
	var sl := HSlider.new()
	sl.min_value = mn
	sl.max_value = mx
	sl.step = st
	sl.value_changed.connect(cb)
	col.add_child(sl)
	return [sl, vl]


func _sync_from_manager() -> void:
	var sm := get_node_or_null("/root/SettingsManager")
	if sm == null:
		return
	if _motion_toggle: _motion_toggle.set_pressed_no_signal(sm.train_motion_enabled)
	if _nametag_toggle: _nametag_toggle.set_pressed_no_signal(sm.show_character_name_tag)
	if _dlg_dur_option:
		_dlg_dur_option.select(0 if sm.dialogue_duration_sec <= 6.0 else (2 if sm.dialogue_duration_sec >= 9.5 else 1))
	if _dlg_size_option:
		_dlg_size_option.select(0 if sm.dialogue_text_size <= 11 else (2 if sm.dialogue_text_size >= 15 else 1))
	if _lang_option:
		_lang_option.select(0 if str(sm.language) == "vi" else 1)

	if _cam_dist_slider: _cam_dist_slider.set_value_no_signal(sm.camera_distance)
	if _cam_dist_label: _cam_dist_label.text = "%.1fm" % sm.camera_distance
	for k in _preset_buttons.keys():
		(_preset_buttons[k] as Button).modulate = Color(1.0, 0.84, 0.60) if k == sm.camera_preset else Color(0.80, 0.84, 0.88)
	if _pan_speed_slider: _pan_speed_slider.set_value_no_signal(sm.camera_pan_speed)
	if _pan_speed_label: _pan_speed_label.text = "%.1fx" % sm.camera_pan_speed
	if _pinch_sens_slider: _pinch_sens_slider.set_value_no_signal(sm.camera_pinch_sensitivity)
	if _pinch_sens_label: _pinch_sens_label.text = "%.1fx" % sm.camera_pinch_sensitivity
	if _smooth_toggle: _smooth_toggle.set_pressed_no_signal(sm.camera_smooth_enabled)

	if _quality_option: _quality_option.select(sm.graphics_quality)
	if _fps_option: _fps_option.select(0 if int(sm.fps_limit) <= 35 else 1)
	if _scale_option:
		_scale_option.select(0 if sm.render_resolution_scale <= 0.78 else (1 if sm.render_resolution_scale <= 0.90 else 2))
	if _msaa_option: _msaa_option.select(sm.msaa_level)
	if _shadow_option: _shadow_option.select(sm.shadow_quality)
	if _aniso_toggle: _aniso_toggle.set_pressed_no_signal(sm.anisotropic_filtering)
	if _bright_slider: _bright_slider.set_value_no_signal(sm.brightness)
	if _bright_label: _bright_label.text = "%d%%" % int(round(sm.brightness * 100.0))
	if _grain_toggle: _grain_toggle.set_pressed_no_signal(sm.film_grain_enabled)
	if _rain_toggle: _rain_toggle.set_pressed_no_signal(sm.rain_enabled)
	if _weather_option: _weather_option.select(sm.weather_quality)

	var vols := {
		"master": sm.audio_master,
		"music": sm.audio_music,
		"environment": sm.audio_environment,
		"sfx": sm.audio_sfx,
		"voice": sm.audio_voice,
	}
	for ch in vols.keys():
		if _aud_sliders.has(ch):
			(_aud_sliders[ch] as HSlider).set_value_no_signal(float(vols[ch]))
		if _aud_labels.has(ch):
			(_aud_labels[ch] as Label).text = "%d%%" % int(round(float(vols[ch]) * 100.0))

	if _perf_toggle:
		_perf_toggle.disabled = not sm.is_perf_overlay_available()
		_perf_toggle.set_pressed_no_signal(sm.is_perf_overlay_enabled())
