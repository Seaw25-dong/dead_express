extends Control

# Extended Tabbed Personal & Railway Journey Journal for DEAD EXPRESS V0.5.0.
# Tabs: Journey Log (chronological railway records), Profile & Stats, Dialogue History.

signal closed

var _survivor: Node
var _journal_sys: Node
var _dialogue_sys: Node
var _active_tab: String = "journey"

var _portrait: TextureRect
var _name_lbl: Label
var _cond_lbl: Label
var _objective_lbl: Label
var _tab_btns: Dictionary = {}
var _content_lbl: Label
var _close_btn: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build_ui()


func open_journal(survivor: Node, journal_sys: Node, dialogue_sys: Node, default_tab: String = "journey") -> void:
	if survivor == null or survivor.profile == null:
		return
	_survivor = survivor
	_journal_sys = journal_sys
	_dialogue_sys = dialogue_sys
	_active_tab = default_tab
	_refresh_view()
	visible = true


func close_journal() -> void:
	visible = false
	closed.emit()


func _select_tab(tab_id: String) -> void:
	_active_tab = tab_id
	_refresh_view()


func _refresh_view() -> void:
	if _survivor == null or _survivor.profile == null:
		return
	var p: Resource = _survivor.profile
	var is_vi := TranslationServer.get_locale().begins_with("vi")
	var pre := "TOMASZ_" if str(p.id) == "tomasz_kowalski" else "ELENA_"

	_name_lbl.text = "%s — %s" % [str(p.display_name), tr(pre + "OCC")]
	if ResourceLoader.exists(str(p.portrait_path)):
		_portrait.texture = load(str(p.portrait_path)) as Texture2D

	if is_vi:
		_cond_lbl.text = (
			"Thể chất: Máu %.0f%% • No %.0f%% • Nước %.0f%% • Thể lực %.0f%% • Thân nhiệt %.1f°C • Nhiễm trùng %.0f%%\n" % [
				float(_survivor.health), float(_survivor.satiety), float(_survivor.hydration),
				float(_survivor.energy), float(_survivor.body_temp_c), float(_survivor.infection),
			]
			+ "Tinh thần: %.0f%%  •  Trạng thái: %s" % [float(_survivor.morale), str(_survivor.get_condition_summary())]
		)
	else:
		_cond_lbl.text = (
			"Physical: Health %.0f%% • Satiety %.0f%% • Hydration %.0f%% • Energy %.0f%% • Temp %.1f°C • Infection %.0f%%\n" % [
				float(_survivor.health), float(_survivor.satiety), float(_survivor.hydration),
				float(_survivor.energy), float(_survivor.body_temp_c), float(_survivor.infection),
			]
			+ "Mental: Morale %.0f%%  •  Condition: %s" % [float(_survivor.morale), str(_survivor.get_condition_summary())]
		)
	_objective_lbl.text = tr("OBJ_100_DAYS")

	var tab_labels := {
		"journey": tr("JOURNAL_TAB_JOURNEY"),
		"bio": tr("JOURNAL_TAB_BIO"),
		"dialogue": tr("JOURNAL_TAB_DLG"),
	}
	for tid in _tab_btns.keys():
		var b: Button = _tab_btns[tid]
		b.text = str(tab_labels[tid])
		b.modulate = Color(1.0, 0.86, 0.58) if tid == _active_tab else Color(0.80, 0.82, 0.86)

	var text := ""
	match _active_tab:
		"journey":
			text += "%s\n\n" % tr("JOURNAL_JOURNEY_HDR")
			if _journal_sys != null and _journal_sys.has_method("get_localized_journey_logs"):
				var logs: Array = _journal_sys.get_localized_journey_logs()
				if logs.is_empty():
					text += "• %s\n" % tr("JOURNAL_JOURNEY_EMPTY")
				else:
					for entry in logs:
						var cat := str(entry.get("category", "narrative")).to_upper()
						var cat_lbl := tr("JCAT_" + cat)
						text += "[%s %02d • %s] (%s) %s\n" % [
							tr("HUD_DAY_WORD"),
							int(entry.get("day", 1)),
							str(entry.get("clock", "06:30")),
							cat_lbl,
							str(entry.get("text", "")),
						]
			if _journal_sys != null:
				var disc_list: Array = _journal_sys.get_localized_discoveries() if _journal_sys.has_method("get_localized_discoveries") else _journal_sys.discoveries
				if not disc_list.is_empty():
					text += "\n%s\n" % ("KHÁM PHÁ CỐT TRUYỆN" if is_vi else "STORY DISCOVERIES")
					for d in disc_list:
						text += "• %s\n" % str(d)
		"bio":
			text += "%s\n%s\n\n" % ["TIỂU SỬ" if is_vi else "BIOGRAPHY", tr(pre + "BIO")]
			text += "%s\n" % ("KỸ NĂNG & ĐẶC ĐIỂM" if is_vi else "TRAITS & SKILLS")
			text += "%s %d | %s %d | %s %d | %s %d | %s %d | %s %d\n" % [
				tr("SKILL_MOV"), int(p.skill_movement_speed), tr("SKILL_SURV"), int(p.skill_survival),
				tr("SKILL_MECH"), int(p.skill_mechanics), tr("SKILL_COOK"), int(p.skill_cooking),
				tr("SKILL_MED"), int(p.skill_medicine), tr("SKILL_MIND"), int(p.skill_mental_resilience),
			]
			text += "%s: %s, %s, %s\n" % [tr("CHAR_ABILITIES"), tr(pre + "AB_1"), tr(pre + "AB_2"), tr(pre + "AB_3")]
			text += "%s: %s, %s, %s\n\n" % [tr("CHAR_WEAKNESSES"), tr(pre + "WK_1"), tr(pre + "WK_2"), tr(pre + "WK_3")]
			if _journal_sys != null:
				text += "%s\n" % ("NHẬT KÝ MỖI NGÀY" if is_vi else "DAILY REFLECTIONS")
				for r in _journal_sys.reflections:
					text += "• [%02d] %s\n" % [int(r["day"]), str(r["text"])]
		"dialogue":
			text += "%s\n\n" % ("SUY NGHĨ & HỘI THOẠI GẦN ĐÂY" if is_vi else "RECENT THOUGHTS & DIALOGUE")
			if _dialogue_sys != null and not _dialogue_sys.history.is_empty():
				var start_i := maxi(0, _dialogue_sys.history.size() - 20)
				for i in range(start_i, _dialogue_sys.history.size()):
					var h: Dictionary = _dialogue_sys.history[i]
					text += "• [%s] %s: \"%s\"\n" % [str(h.get("clock", "")), str(h.get("speaker", "")), str(h.get("text", ""))]
			else:
				text += "• %s\n" % tr("STATION_NONE_YET")

	_content_lbl.text = text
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
	panel.custom_minimum_size = Vector2(660, 0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.064, 0.072, 0.97)
	style.border_color = Color(0.64, 0.56, 0.44, 0.84)
	style.set_border_width_all(1)
	style.border_width_left = 3
	style.set_corner_radius_all(3)
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 14
	style.content_margin_bottom = 14
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	panel.add_child(vbox)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	vbox.add_child(hdr)

	_portrait = TextureRect.new()
	_portrait.custom_minimum_size = Vector2(54, 54)
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hdr.add_child(_portrait)

	var hcol := VBoxContainer.new()
	hcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(hcol)

	_name_lbl = Label.new()
	_name_lbl.add_theme_font_size_override("font_size", 16)
	_name_lbl.add_theme_color_override("font_color", Color(0.92, 0.84, 0.66))
	hcol.add_child(_name_lbl)

	_cond_lbl = Label.new()
	_cond_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_cond_lbl.add_theme_font_size_override("font_size", 11)
	_cond_lbl.add_theme_color_override("font_color", Color(0.82, 0.84, 0.86))
	hcol.add_child(_cond_lbl)

	var xbtn := Button.new()
	xbtn.text = "X"
	xbtn.custom_minimum_size = Vector2(34, 28)
	xbtn.pressed.connect(close_journal)
	hdr.add_child(xbtn)

	_objective_lbl = Label.new()
	_objective_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_objective_lbl.add_theme_font_size_override("font_size", 11)
	_objective_lbl.add_theme_color_override("font_color", Color(0.88, 0.76, 0.54))
	vbox.add_child(_objective_lbl)

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	vbox.add_child(tabs)
	for tid in ["journey", "bio", "dialogue"]:
		var tb := Button.new()
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.custom_minimum_size = Vector2(0, 30)
		tb.pressed.connect(func() -> void: _select_tab(tid))
		tabs.add_child(tb)
		_tab_btns[tid] = tb

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(610, 225)
	vbox.add_child(scroll)

	_content_lbl = Label.new()
	_content_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_content_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_lbl.add_theme_font_size_override("font_size", 12)
	_content_lbl.add_theme_color_override("font_color", Color(0.85, 0.85, 0.84))
	scroll.add_child(_content_lbl)

	_close_btn = Button.new()
	_close_btn.custom_minimum_size = Vector2(0, 32)
	_close_btn.pressed.connect(close_journal)
	vbox.add_child(_close_btn)
