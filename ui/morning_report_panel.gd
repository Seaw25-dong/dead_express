extends Control

# V0.9.0 Pillar 6 — Stark Monochrome 2-Column "This War of Mine" Morning Overnight Report (`ui/morning_report_panel.gd`).
# - Header: `NHẬT KÝ SÁNG — NGÀY %02d • 06:30`
# - Left 52% (`SỰ KIỆN ĐÊM QUA`):
#   * Framed 16:9 monochrome event illustration (`morning_event_bandits.png` | `morning_event_zombies.png` | `morning_event_calm.png`)
#   * Scrollable bordered monochrome event cards (overnight security outcome, returned expedition summary, Trader Marek odd-day arrival)
# - Right 48% (`THÀNH VIÊN ĐOÀN TÀU` & `SẢN XUẤT & HỆ THỐNG QUA ĐÊM`):
#   * Crew monochrome portrait status cards (HP progress bar, wound badge, fatigue/madness status)
#   * Overnight rainwater / vegetable garden / electrical system summary
#   * Prominent stark distressed off-white CTA button: `BẮT ĐẦU NGÀY MỚI ▶`

signal continue_pressed

const UITheme := preload("res://ui/ui_theme.gd")

const BANNER_PATHS: Dictionary = {
	"bandits": "res://assets/ui/morning_event_bandits.png",
	"zombies": "res://assets/ui/morning_event_zombies.png",
	"calm": "res://assets/ui/morning_event_calm.png",
}

var current_event_type: String = "calm"
var last_report_data: Dictionary = {}

var _title_lbl: Label
var _sub_hdr_lbl: Label
var _left_hdr_lbl: Label
var _banner_rect: TextureRect
var _events_box: VBoxContainer
var _body_lbl: Label

var _right_crew_hdr_lbl: Label
var _crew_box: VBoxContainer
var _cond_lbl: Label
var _right_sys_hdr_lbl: Label
var _systems_box: VBoxContainer
var _btn: Button

static var _banner_cache: Dictionary = {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build_ui()


static func load_event_banner(event_type: String) -> Texture2D:
	var key := event_type if BANNER_PATHS.has(event_type) else "calm"
	var res_path := str(BANNER_PATHS[key])
	if _banner_cache.has(res_path):
		return _banner_cache[res_path] as Texture2D
	var tex: Texture2D = null
	if ResourceLoader.exists(res_path):
		tex = load(res_path) as Texture2D
	if tex == null and FileAccess.file_exists(res_path):
		var img := Image.load_from_file(ProjectSettings.globalize_path(res_path))
		if img != null and not img.is_empty():
			tex = ImageTexture.create_from_image(img)
	if tex != null:
		_banner_cache[res_path] = tex
	return tex


func get_active_banner_texture() -> Texture2D:
	return _banner_rect.texture if _banner_rect != null else null


func show_report(report: Dictionary) -> void:
	last_report_data = report.duplicate(true)
	var is_vi := TranslationServer.get_locale().begins_with("vi")
	var new_day := maxi(1, int(report.get("new_day", 2)))
	current_event_type = str(report.get("event_type", "calm"))
	if not BANNER_PATHS.has(current_event_type):
		current_event_type = "calm"

	_title_lbl.text = (
		"NHẬT KÝ SÁNG — NGÀY %02d • 06:30" % new_day
		if is_vi else
		"MORNING LOG — DAY %02d • 06:30" % new_day
	)
	var city_txt := str(report.get("city_name", ""))
	_sub_hdr_lbl.text = city_txt if city_txt != "" else ("Đoàn tàu đang đỗ tại ga" if is_vi else "Train Parked at Station")
	_left_hdr_lbl.text = "SỰ KIỆN ĐÊM QUA" if is_vi else "OVERNIGHT SECURITY & EVENTS"
	_right_crew_hdr_lbl.text = "THÀNH VIÊN ĐOÀN TÀU" if is_vi else "TRAIN CREW STATUS"
	_right_sys_hdr_lbl.text = "SẢN XUẤT & HỆ THỐNG QUA ĐÊM" if is_vi else "OVERNIGHT PRODUCTION & SYSTEMS"
	_btn.text = "BẮT ĐẦU NGÀY MỚI ▶" if is_vi else "START NEW DAY ▶"

	_banner_rect.texture = load_event_banner(current_event_type)

	for c in _events_box.get_children():
		_events_box.remove_child(c)
		c.free()
	for c in _crew_box.get_children():
		_crew_box.remove_child(c)
		c.free()
	for c in _systems_box.get_children():
		_systems_box.remove_child(c)
		c.free()

	# 1. Populate Left Event Cards
	var event_cards: Array = report.get("event_cards", [])
	var body_lines_acc: Array[String] = []
	if not event_cards.is_empty():
		for card_v in event_cards:
			if typeof(card_v) == TYPE_DICTIONARY:
				var cd: Dictionary = card_v
				var txt := str(cd.get("text_vi" if is_vi else "text_en", cd.get("text", "")))
				var highlight := bool(cd.get("highlight", false))
				if txt != "":
					_add_monochrome_card(_events_box, txt, highlight)
					body_lines_acc.append(txt)
	else:
		var lines: Array = report.get("lines", [])
		if lines.is_empty():
			var calm_default := "Đêm qua đoàn tàu yên tĩnh, không có sự cố xâm nhập." if is_vi else "The train remained quiet overnight with no security incidents."
			_add_monochrome_card(_events_box, calm_default, false)
			body_lines_acc.append(calm_default)
		else:
			for idx in range(lines.size()):
				var l_txt := str(lines[idx])
				_add_monochrome_card(_events_box, l_txt, idx == 0)
				body_lines_acc.append(l_txt)

	_body_lbl.text = "\n".join(body_lines_acc)

	# 2. Populate Right Crew Status Cards
	var crew_snaps: Array = report.get("crew_snapshots", [])
	if not crew_snaps.is_empty():
		for snap_v in crew_snaps:
			if typeof(snap_v) == TYPE_DICTIONARY:
				_add_crew_row_card(snap_v as Dictionary, is_vi)
	var cond_fallback := str(report.get("condition", ""))
	_cond_lbl.text = cond_fallback
	_cond_lbl.visible = crew_snaps.is_empty() and cond_fallback != ""

	# 3. Populate Right Overnight Systems & Production Summary
	var sys_lines: Array = report.get("system_lines", [])
	if sys_lines.is_empty():
		var default_sys := (
			"• Lưới điện & hệ thống sưởi toa hoạt động ổn định qua đêm."
			if is_vi else
			"• Carriage electrical bus and cabin heaters ran steadily overnight."
		)
		_add_monochrome_card(_systems_box, default_sys, false)
	else:
		for sl_v in sys_lines:
			var sl_txt := ""
			var sl_hi := false
			if typeof(sl_v) == TYPE_DICTIONARY:
				var sd: Dictionary = sl_v
				sl_txt = str(sd.get("text_vi" if is_vi else "text_en", sd.get("text", "")))
				sl_hi = bool(sd.get("highlight", false))
			else:
				sl_txt = str(sl_v)
			if sl_txt != "":
				_add_monochrome_card(_systems_box, sl_txt, sl_hi)

	visible = true


func _add_monochrome_card(parent_box: VBoxContainer, text_str: String, highlight: bool) -> void:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UITheme.make_slot_card_style(highlight, false, 11, 8, 2))
	var lbl := Label.new()
	lbl.text = text_str
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.style_label(lbl, UITheme.FONT_SMALL, UITheme.COLOR_TEXT_PRIMARY if highlight else UITheme.COLOR_TEXT_SECONDARY, highlight)
	card.add_child(lbl)
	parent_box.add_child(card)


func _add_crew_row_card(snap: Dictionary, is_vi: bool) -> void:
	var psych := str(snap.get("psych_state", "normal"))
	var wound := str(snap.get("wound_state", "none"))
	var urgent := (psych in ["madness", "exhausted"]) or (wound == "bleeding") or float(snap.get("infection", 0.0)) > 10.0

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UITheme.make_slot_card_style(urgent, false, 10, 8, 2))
	_crew_box.add_child(card)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	card.add_child(hb)

	var p_path := str(snap.get("portrait_path", ""))
	if p_path != "" and ResourceLoader.exists(p_path):
		var p_frame := PanelContainer.new()
		p_frame.custom_minimum_size = Vector2(46, 46)
		p_frame.add_theme_stylebox_override("panel", UITheme.make_monochrome_panel(2, 2, 2, UITheme.COLOR_BORDER_ASH, Color(0.05, 0.05, 0.05, 1.0)))
		var p_tex := TextureRect.new()
		p_tex.texture = load(p_path) as Texture2D
		p_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		p_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		p_tex.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		p_tex.size_flags_vertical = Control.SIZE_EXPAND_FILL
		p_frame.add_child(p_tex)
		hb.add_child(p_frame)

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 4)
	hb.add_child(vb)

	var top_r := HBoxContainer.new()
	top_r.add_theme_constant_override("separation", 8)
	vb.add_child(top_r)

	var nm := Label.new()
	nm.text = str(snap.get("name", "Survivor"))
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.style_label(nm, UITheme.FONT_LABEL, UITheme.COLOR_TEXT_PRIMARY, true)
	top_r.add_child(nm)

	var hp_val := clampf(float(snap.get("health", 100.0)), 0.0, 100.0)
	var hp_txt := Label.new()
	hp_txt.text = "HP %.0f / 100" % hp_val
	UITheme.style_label(hp_txt, UITheme.FONT_TINY, UITheme.COLOR_TEXT_PRIMARY, true)
	top_r.add_child(hp_txt)

	var hp_bar := ProgressBar.new()
	UITheme.style_slim_progress_bar(hp_bar, UITheme.COLOR_BAR_FILL_PRIMARY, Vector2(0, 6))
	hp_bar.value = hp_val
	vb.add_child(hp_bar)

	var wound_txt := "Khỏe mạnh" if is_vi else "Healthy"
	if wound == "bleeding":
		wound_txt = "⚠ Chảy máu" if is_vi else "⚠ Bleeding"
	elif wound == "bandaged" and hp_val < 99.5:
		wound_txt = "Đã băng bó" if is_vi else "Bandaged"
	elif wound == "light_wound" or hp_val < 95.0:
		wound_txt = "Có vết thương" if is_vi else "Wounded"
	if float(snap.get("infection", 0.0)) > 10.0:
		wound_txt += (" • Nhiễm trùng %.0f%%" if is_vi else " • Infected %.0f%%") % float(snap["infection"])

	var psych_txt := "Tỉnh táo" if is_vi else "Rested"
	match psych:
		"tired":
			psych_txt = "Mệt mỏi" if is_vi else "Tired"
		"exhausted":
			psych_txt = "⚠ Kiệt sức" if is_vi else "⚠ Exhausted"
		"madness":
			psych_txt = "⚠ ĐIÊN LOẠN (Nguy hiểm!)" if is_vi else "⚠ MADNESS (Critical!)"

	var st_lbl := Label.new()
	st_lbl.text = "%s  •  %s  •  %s %.0f%%" % [
		wound_txt,
		psych_txt,
		"Thể lực" if is_vi else "Stamina",
		clampf(float(snap.get("energy", 80.0)), 0.0, 100.0),
	]
	UITheme.style_label(st_lbl, UITheme.FONT_TINY, UITheme.COLOR_TEXT_PRIMARY if urgent else UITheme.COLOR_TEXT_MUTED, urgent)
	vb.add_child(st_lbl)


func _build_ui() -> void:
	UITheme.make_modal_backdrop(self)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 32)
	margin.add_theme_constant_override("margin_right", 32)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_bottom", 22)
	add_child(margin)

	var panel := PanelContainer.new()
	panel.name = "MonochromeMorningReportModal"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", UITheme.make_monochrome_panel(20, 16, 2, UITheme.COLOR_BORDER_ASH))
	margin.add_child(panel)
	UITheme.attach_graphite_grain_overlay(panel)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 10)
	panel.add_child(root_v)

	# Top Bar
	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 12)
	root_v.add_child(top_bar)

	_title_lbl = Label.new()
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.style_label(_title_lbl, UITheme.FONT_TITLE + 1, UITheme.COLOR_TEXT_PRIMARY, true)
	top_bar.add_child(_title_lbl)

	_sub_hdr_lbl = Label.new()
	UITheme.style_label(_sub_hdr_lbl, UITheme.FONT_SMALL, UITheme.COLOR_TEXT_MUTED)
	top_bar.add_child(_sub_hdr_lbl)

	var sep := ColorRect.new()
	sep.custom_minimum_size = Vector2(0, 1)
	sep.color = UITheme.COLOR_BORDER_ASH
	root_v.add_child(sep)

	# 2-Column Split (Left 52% / Right 48%)
	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 16)
	root_v.add_child(cols)

	# LEFT 52%: Framed 16:9 Monochrome Event Banner + Event Log Cards
	var left_col := PanelContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_col.size_flags_stretch_ratio = 1.08
	left_col.add_theme_stylebox_override("panel", UITheme.make_monochrome_panel(12, 10, 2, UITheme.COLOR_BORDER_ASH, Color(0.045, 0.045, 0.045, 0.96)))
	cols.add_child(left_col)

	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 8)
	left_col.add_child(lv)

	_left_hdr_lbl = Label.new()
	UITheme.style_label(_left_hdr_lbl, UITheme.FONT_SUBTITLE, UITheme.COLOR_TEXT_PRIMARY, true)
	lv.add_child(_left_hdr_lbl)

	var banner_frame := PanelContainer.new()
	banner_frame.custom_minimum_size = Vector2(0, 196)
	banner_frame.add_theme_stylebox_override("panel", UITheme.make_monochrome_panel(3, 3, 2, UITheme.COLOR_BORDER_ACTIVE, Color(0.02, 0.02, 0.02, 1.0)))
	lv.add_child(banner_frame)

	_banner_rect = TextureRect.new()
	_banner_rect.name = "OvernightEventIllustrationBanner"
	_banner_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_banner_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_banner_rect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_banner_rect.size_flags_vertical = Control.SIZE_EXPAND_FILL
	banner_frame.add_child(_banner_rect)

	var ev_scroll := ScrollContainer.new()
	ev_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ev_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ev_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	lv.add_child(ev_scroll)

	_events_box = VBoxContainer.new()
	_events_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_events_box.add_theme_constant_override("separation", 6)
	ev_scroll.add_child(_events_box)

	# Hidden legacy text mirror for backward compatibility
	_body_lbl = Label.new()
	_body_lbl.visible = false
	lv.add_child(_body_lbl)

	# RIGHT 48%: Crew Status Cards + Overnight Systems/Production + Start New Day CTA
	var right_col := PanelContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_col.size_flags_stretch_ratio = 1.0
	right_col.add_theme_stylebox_override("panel", UITheme.make_monochrome_panel(12, 10, 2, UITheme.COLOR_BORDER_ASH, Color(0.045, 0.045, 0.045, 0.96)))
	cols.add_child(right_col)

	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 8)
	right_col.add_child(rv)

	_right_crew_hdr_lbl = Label.new()
	UITheme.style_label(_right_crew_hdr_lbl, UITheme.FONT_SUBTITLE, UITheme.COLOR_TEXT_PRIMARY, true)
	rv.add_child(_right_crew_hdr_lbl)

	var crew_scroll := ScrollContainer.new()
	crew_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	crew_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	crew_scroll.size_flags_stretch_ratio = 1.05
	crew_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rv.add_child(crew_scroll)

	_crew_box = VBoxContainer.new()
	_crew_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_crew_box.add_theme_constant_override("separation", 6)
	crew_scroll.add_child(_crew_box)

	_cond_lbl = Label.new()
	_cond_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.style_label(_cond_lbl, UITheme.FONT_SMALL, UITheme.COLOR_TEXT_SECONDARY)
	rv.add_child(_cond_lbl)

	var sys_sep := ColorRect.new()
	sys_sep.custom_minimum_size = Vector2(0, 1)
	sys_sep.color = UITheme.COLOR_BORDER_ASH
	rv.add_child(sys_sep)

	_right_sys_hdr_lbl = Label.new()
	UITheme.style_label(_right_sys_hdr_lbl, UITheme.FONT_SUBTITLE, UITheme.COLOR_TEXT_PRIMARY, true)
	rv.add_child(_right_sys_hdr_lbl)

	var sys_scroll := ScrollContainer.new()
	sys_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sys_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sys_scroll.size_flags_stretch_ratio = 0.85
	sys_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rv.add_child(sys_scroll)

	_systems_box = VBoxContainer.new()
	_systems_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_systems_box.add_theme_constant_override("separation", 6)
	sys_scroll.add_child(_systems_box)

	_btn = Button.new()
	_btn.name = "StartNewDayButton"
	_btn.custom_minimum_size = Vector2(0, 44)
	UITheme.style_primary_cta(_btn, UITheme.FONT_LABEL, 16, 8)
	_btn.pressed.connect(func() -> void:
		visible = false
		continue_pressed.emit()
	)
	rv.add_child(_btn)
