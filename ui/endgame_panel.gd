extends Control

# TWOM-Style Run Summary & Endgame Dossier Modal (DEAD EXPRESS V0.6.0).
# Displays Victory / Defeat cause, Days Survived, km Traveled, Survivors Saved/Lost,
# Expeditions, Trades, Breaches Survived, and Stations Built.
# Actions: New Journey, Main Menu, and Continue Endless (on Victory).

signal new_journey_requested
signal main_menu_requested
signal continue_endless_requested

var _summary: Dictionary = {}

var _title_lbl: Label
var _sub_lbl: Label
var _cause_lbl: Label
var _stats_grid: GridContainer
var _new_btn: Button
var _menu_btn: Button
var _endless_btn: Button
var _panel_style: StyleBoxFlat


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build_ui()


func show_dossier(summary: Dictionary) -> void:
	_summary = summary.duplicate(true)
	_refresh_ui()
	visible = true


func close_panel() -> void:
	visible = false


func _refresh_ui() -> void:
	var is_vi := TranslationServer.get_locale().begins_with("vi")
	var is_vic := bool(_summary.get("is_victory", false))
	_title_lbl.text = tr(str(_summary.get("title_key", "ENDGAME_VICTORY_DAY100")))
	_title_lbl.add_theme_color_override("font_color", Color(0.95, 0.85, 0.56) if is_vic else Color(0.92, 0.44, 0.36))
	_panel_style.border_color = Color(0.84, 0.72, 0.46, 0.92) if is_vic else Color(0.76, 0.34, 0.28, 0.92)

	_sub_lbl.text = tr(str(_summary.get("sub_key", "ENDGAME_SUB_VICTORY")))
	var cause_txt := str(_summary.get("cause_detail", ""))
	_cause_lbl.visible = (cause_txt != "")
	_cause_lbl.text = ("%s: %s" % ["Nguyên nhân" if is_vi else "Cause", cause_txt]) if cause_txt != "" else ""

	for c in _stats_grid.get_children():
		_stats_grid.remove_child(c)
		c.queue_free()

	var rows := [
		["Số ngày sống sót" if is_vi else "Days Survived", "%d" % int(_summary.get("days_survived", 1))],
		["Quãng đường hành trình" if is_vi else "Distance Traveled", "%.1f km" % float(_summary.get("km_traveled", 0.0))],
		["Thành viên sống sót / Hy sinh" if is_vi else "Survivors Saved / Lost", "%d / %d" % [int(_summary.get("survivors_saved", 0)), int(_summary.get("survivors_lost", 0))]],
		["Chuyến đi tìm nhu yếu phẩm" if is_vi else "Scavenging Expeditions", "%d" % int(_summary.get("expeditions_completed", 0))],
		["Giao dịch trao đổi vật tư" if is_vi else "Barter Trades Completed", "%d" % int(_summary.get("trades_completed", 0))],
		["Đợt xác sống đột nhập vượt qua" if is_vi else "Zombie Breaches Survived", "%d" % int(_summary.get("breaches_survived", 0))],
		["Hạng mục xây dựng trên tàu" if is_vi else "Carriage Stations Built", "%d" % int(_summary.get("stations_built", 0))],
		["Người sống sót chiêu mộ" if is_vi else "Survivors Recruited", "%d" % int(_summary.get("survivors_recruited", 0))],
	]

	for pair in rows:
		var cell := PanelContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var cs := StyleBoxFlat.new()
		cs.bg_color = Color(0.095, 0.098, 0.105, 0.94)
		cs.border_color = Color(0.36, 0.34, 0.30, 0.65)
		cs.set_border_width_all(1)
		cs.set_corner_radius_all(3)
		cs.set_content_margin_all(8)
		cell.add_theme_stylebox_override("panel", cs)
		_stats_grid.add_child(cell)

		var hb := HBoxContainer.new()
		cell.add_child(hb)
		var kl := Label.new()
		kl.text = str(pair[0])
		kl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		kl.add_theme_font_size_override("font_size", 12)
		kl.add_theme_color_override("font_color", Color(0.80, 0.80, 0.78))
		hb.add_child(kl)

		var vl := Label.new()
		vl.text = str(pair[1])
		vl.add_theme_font_size_override("font_size", 13)
		vl.add_theme_color_override("font_color", Color(0.96, 0.90, 0.74))
		hb.add_child(vl)

	_new_btn.text = tr("ENDGAME_BTN_NEW_RUN")
	_menu_btn.text = tr("ENDGAME_BTN_MAIN_MENU")
	_endless_btn.text = tr("ENDGAME_BTN_ENDLESS")
	_endless_btn.visible = is_vic


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.015, 0.018, 0.022, 0.92)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.name = "EndgameDossierPanel"
	panel.custom_minimum_size = Vector2(720, 0)
	_panel_style = StyleBoxFlat.new()
	_panel_style.bg_color = Color(0.062, 0.064, 0.070, 0.98)
	_panel_style.border_color = Color(0.84, 0.72, 0.46, 0.92)
	_panel_style.set_border_width_all(2)
	_panel_style.set_corner_radius_all(4)
	_panel_style.set_content_margin_all(22)
	panel.add_theme_stylebox_override("panel", _panel_style)
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	panel.add_child(vbox)

	_title_lbl = Label.new()
	_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_lbl.add_theme_font_size_override("font_size", 18)
	vbox.add_child(_title_lbl)

	_sub_lbl = Label.new()
	_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sub_lbl.add_theme_font_size_override("font_size", 12)
	_sub_lbl.add_theme_color_override("font_color", Color(0.80, 0.81, 0.83))
	vbox.add_child(_sub_lbl)

	_cause_lbl = Label.new()
	_cause_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cause_lbl.add_theme_font_size_override("font_size", 13)
	_cause_lbl.add_theme_color_override("font_color", Color(0.94, 0.56, 0.44))
	vbox.add_child(_cause_lbl)

	vbox.add_child(HSeparator.new())

	_stats_grid = GridContainer.new()
	_stats_grid.columns = 2
	_stats_grid.add_theme_constant_override("h_separation", 10)
	_stats_grid.add_theme_constant_override("v_separation", 8)
	vbox.add_child(_stats_grid)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 12)
	vbox.add_child(btn_row)

	_menu_btn = Button.new()
	_menu_btn.custom_minimum_size = Vector2(160, 40)
	_menu_btn.pressed.connect(func() -> void:
		visible = false
		main_menu_requested.emit()
	)
	btn_row.add_child(_menu_btn)

	_new_btn = Button.new()
	_new_btn.custom_minimum_size = Vector2(180, 40)
	_new_btn.pressed.connect(func() -> void:
		visible = false
		new_journey_requested.emit()
	)
	btn_row.add_child(_new_btn)

	_endless_btn = Button.new()
	_endless_btn.name = "ContinueEndlessButton"
	_endless_btn.custom_minimum_size = Vector2(210, 40)
	_endless_btn.pressed.connect(func() -> void:
		visible = false
		continue_endless_requested.emit()
	)
	btn_row.add_child(_endless_btn)
