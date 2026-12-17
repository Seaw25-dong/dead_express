extends Control

# V0.8.8 Cinematic Monochrome "This War of Mine" New-Game Intro Dialogue (`ui/intro_dialogue.gd`).
# Replaces the legacy bare text popup on New Game with a full-screen storytelling sequence:
# - Full-bleed `res://assets/ui/intro_train_bg.png` with subtle slow Ken Burns zoom/pan,
#   animated procedural falling rain overlay (`_draw()`), and heavy dark vignette.
# - Minimal top-left chapter header: `CHƯƠNG I • NGÀY 01 / 100` + subtitle `BÃI RAY NGẬP NƯỚC KRASNY`.
# - Pitch-black translucent bottom narrative bar (`34%` height) separated by a thin distressed white rule:
#     * Left: Crisp monochrome framed portrait of selected survivor (e.g. `Tomasz Kowalski`).
#     * Center: Bold speaker header (`TOMASZ KOWALSKI — Cựu thợ máy đường sắt`) + large Vietnamese/English story text
#       with smooth typewriter reveal (tap anywhere to finish current line immediately).
#     * Right: Page progress indicator (`1 / 4  ● ○ ○ ○`), dark steel `[Bỏ qua]`, and stark off-white
#       `[TIẾP THEO ▶]` (switching to `[BẮT ĐẦU SINH TỒN ▶]` on the final slide).

signal intro_finished

const IconDB := preload("res://data/item_icon_db.gd")
const UITheme := preload("res://ui/ui_theme.gd")

const INTRO_BG_PATH := "res://assets/ui/intro_train_bg.png"
const TYPEWRITER_CHARS_PER_SEC := 52.0


class RainAndVignetteOverlay extends Control:
	var rain_time: float = 0.0
	var drops: Array[Vector3] = []  # x_norm, y_norm, speed_mult

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var rng := RandomNumberGenerator.new()
		rng.seed = 19088
		for _i in range(68):
			drops.append(Vector3(rng.randf(), rng.randf(), rng.randf_range(0.75, 1.38)))

	func step_rain(delta: float) -> void:
		rain_time += delta
		for i in range(drops.size()):
			var d: Vector3 = drops[i]
			d.y += delta * 0.68 * d.z
			d.x -= delta * 0.11 * d.z
			if d.y > 1.08:
				d.y -= 1.16
			if d.x < -0.08:
				d.x += 1.16
			drops[i] = d
		queue_redraw()

	func _draw() -> void:
		var sz: Vector2 = size
		if sz.x <= 4.0 or sz.y <= 4.0:
			return
		# Light slanting monochrome rain streaks across upper 72%
		for d in drops:
			var p0 := Vector2(d.x * sz.x, d.y * sz.y)
			var p1 := p0 + Vector2(-7.0 * d.z, 26.0 * d.z)
			draw_line(p0, p1, Color(0.86, 0.86, 0.86, 0.16), 1.1, true)

		# Heavy dark top/bottom/edge vignette bands
		var band_top: float = sz.y * 0.16
		draw_rect(Rect2(Vector2.ZERO, Vector2(sz.x, band_top * 0.45)), Color(0.0, 0.0, 0.0, 0.64), true)
		draw_rect(Rect2(Vector2(0.0, band_top * 0.45), Vector2(sz.x, band_top * 0.55)), Color(0.0, 0.0, 0.0, 0.28), true)
		draw_rect(Rect2(Vector2.ZERO, Vector2(36.0, sz.y)), Color(0.0, 0.0, 0.0, 0.44), true)
		draw_rect(Rect2(Vector2(sz.x - 36.0, 0.0), Vector2(36.0, sz.y)), Color(0.0, 0.0, 0.0, 0.44), true)


var _slides: Array[String] = []
var _idx: int = 0
var _active_profile: Resource
var _ken_burns_elapsed: float = 0.0
var _typewriter_chars_f: float = 0.0
var _typewriter_total_chars: int = 0

var _bg_holder: Control
var _bg_tex_rect: TextureRect
var _rain_overlay: RainAndVignetteOverlay

var _chapter_lbl: Label
var _chapter_sub_lbl: Label

var _bottom_bar: PanelContainer
var _portrait_rect: TextureRect
var _speaker_lbl: Label
var _body_lbl: Label
var _page_lbl: Label
var _skip_btn: Button
var _next_btn: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	visible = false
	_build_ui()


func _process(delta: float) -> void:
	if not visible:
		return
	_ken_burns_elapsed += delta
	_update_ken_burns_transform()
	if _rain_overlay != null:
		_rain_overlay.step_rain(delta)
	if _typewriter_total_chars > 0 and _typewriter_chars_f < float(_typewriter_total_chars):
		_typewriter_chars_f = minf(float(_typewriter_total_chars), _typewriter_chars_f + delta * TYPEWRITER_CHARS_PER_SEC)
		if _body_lbl != null:
			_body_lbl.visible_characters = int(floor(_typewriter_chars_f))


func _update_ken_burns_transform() -> void:
	if _bg_tex_rect == null:
		return
	var vp_sz: Vector2 = size if size.x > 10.0 else Vector2(1280.0, 720.0)
	# Slow Ken Burns zoom (1.02 -> 1.10) + gentle horizontal drift
	var phase: float = 0.5 - 0.5 * cos(_ken_burns_elapsed * 0.085)
	var zoom: float = lerpf(1.02, 1.10, phase)
	var pan_x: float = sin(_ken_burns_elapsed * 0.055) * 18.0
	var pan_y: float = cos(_ken_burns_elapsed * 0.045) * 8.0
	var target_sz: Vector2 = vp_sz * zoom
	_bg_tex_rect.size = target_sz
	_bg_tex_rect.position = (vp_sz - target_sz) * 0.5 + Vector2(pan_x, pan_y - vp_sz.y * 0.04)


func _is_vi() -> bool:
	return TranslationServer.get_locale().begins_with("vi")


func start_intro(profile: Resource) -> void:
	_active_profile = profile
	_slides.clear()
	var pid: String = str(profile.id) if profile != null else "tomasz_kowalski"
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
	_ken_burns_elapsed = 0.0

	if _bg_tex_rect != null:
		_bg_tex_rect.texture = IconDB.get_texture_from_res(INTRO_BG_PATH)

	_apply_profile_header_and_portrait(profile)
	_refresh_slide()
	visible = true
	_update_ken_burns_transform()


func _apply_profile_header_and_portrait(profile: Resource) -> void:
	var vi: bool = _is_vi()
	_chapter_lbl.text = "CHƯƠNG I • NGÀY 01 / 100" if vi else "CHAPTER I • DAY 01 / 100"
	_chapter_sub_lbl.text = "BÃI RAY NGẬP NƯỚC KRASNY" if vi else "KRASNY FLOODED RAIL SIDING"
	_skip_btn.text = "Bỏ qua" if vi else "Skip"

	var disp_name: String = "TOMASZ KOWALSKI"
	var role_txt: String = "Cựu thợ máy đường sắt" if vi else "Former Railway Mechanic"
	if profile != null:
		disp_name = str(profile.display_name).to_upper()
		var occ_key: String = str(profile.occupation)
		var tr_occ: String = tr(occ_key)
		if tr_occ != "" and tr_occ != occ_key:
			role_txt = tr_occ
		elif str(profile.id) == "tomasz_kowalski":
			role_txt = "Cựu thợ máy đường sắt" if vi else "Former Railway Mechanic"
		elif occ_key != "":
			role_txt = occ_key

		var p_path: String = str(profile.portrait_path) if "portrait_path" in profile else ""
		if p_path != "":
			_portrait_rect.texture = IconDB.get_texture_from_res(p_path)
	if _portrait_rect.texture == null:
		_portrait_rect.texture = IconDB.get_texture_from_res("res://assets/portraits/tomasz_portrait_mono.png")

	_speaker_lbl.text = "%s — %s" % [disp_name, role_txt]


func is_typewriter_revealing() -> bool:
	return _typewriter_total_chars > 0 and int(floor(_typewriter_chars_f)) < _typewriter_total_chars


func finish_typewriter_immediately() -> void:
	_typewriter_chars_f = float(_typewriter_total_chars)
	if _body_lbl != null:
		_body_lbl.visible_characters = -1


func advance_slide() -> void:
	_idx += 1
	if _idx >= _slides.size():
		skip_intro()
	else:
		_refresh_slide()


func skip_intro() -> void:
	if not visible:
		intro_finished.emit()
		return
	visible = false
	intro_finished.emit()


func get_current_slide_index() -> int:
	return _idx


func get_slide_count() -> int:
	return _slides.size()


func _refresh_slide() -> void:
	if _idx >= _slides.size():
		skip_intro()
		return
	var vi: bool = _is_vi()
	var line: String = _slides[_idx]
	_body_lbl.text = line
	_typewriter_total_chars = line.length()
	_typewriter_chars_f = 0.0
	_body_lbl.visible_characters = 0

	var dots: Array[String] = []
	for i in range(_slides.size()):
		dots.append("●" if i == _idx else "○")
	_page_lbl.text = "%d / %d  %s" % [_idx + 1, _slides.size(), " ".join(dots)]

	var is_last: bool = (_idx == _slides.size() - 1)
	if is_last:
		_next_btn.text = "BẮT ĐẦU SINH TỒN ▶" if vi else "BEGIN SURVIVAL ▶"
	else:
		_next_btn.text = "TIẾP THEO ▶" if vi else "NEXT ▶"


func _on_screen_tapped(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if is_typewriter_revealing():
			finish_typewriter_immediately()
		else:
			advance_slide()


func _build_ui() -> void:
	var solid_black := ColorRect.new()
	solid_black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	solid_black.color = Color(0.02, 0.02, 0.02, 1.0)
	solid_black.gui_input.connect(_on_screen_tapped)
	add_child(solid_black)

	_bg_holder = Control.new()
	_bg_holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg_holder.clip_contents = true
	add_child(_bg_holder)

	_bg_tex_rect = TextureRect.new()
	_bg_tex_rect.name = "IntroTrainBackdrop"
	_bg_tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg_tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_bg_tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg_tex_rect.modulate = Color(0.86, 0.86, 0.86, 1.0)
	_bg_holder.add_child(_bg_tex_rect)

	_rain_overlay = RainAndVignetteOverlay.new()
	_rain_overlay.name = "IntroRainAndVignette"
	_rain_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_rain_overlay)

	# Minimal Top-Left Chapter Header
	var top_margin := MarginContainer.new()
	top_margin.set_anchors_preset(Control.PRESET_TOP_LEFT)
	top_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_margin.add_theme_constant_override("margin_left", 28)
	top_margin.add_theme_constant_override("margin_top", 22)
	add_child(top_margin)

	var top_v := VBoxContainer.new()
	top_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_v.add_theme_constant_override("separation", 3)
	top_margin.add_child(top_v)

	_chapter_lbl = Label.new()
	_chapter_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UITheme.apply_drop_shadow_label(_chapter_lbl, UITheme.FONT_TITLE, UITheme.COLOR_TEXT_PRIMARY)
	top_v.add_child(_chapter_lbl)

	_chapter_sub_lbl = Label.new()
	_chapter_sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UITheme.apply_drop_shadow_label(_chapter_sub_lbl, UITheme.FONT_LABEL, UITheme.COLOR_TEXT_SECONDARY)
	top_v.add_child(_chapter_sub_lbl)

	# Pitch-Black Translucent Bottom Narrative Bar (34% screen height)
	var bot_root := VBoxContainer.new()
	bot_root.anchor_left = 0.0
	bot_root.anchor_right = 1.0
	bot_root.anchor_top = 0.66
	bot_root.anchor_bottom = 1.0
	bot_root.offset_left = 0.0
	bot_root.offset_right = 0.0
	bot_root.offset_top = 0.0
	bot_root.offset_bottom = 0.0
	bot_root.add_theme_constant_override("separation", 0)
	add_child(bot_root)

	# Thin Distressed White Top Rule
	var top_rule := ColorRect.new()
	top_rule.custom_minimum_size = Vector2(0.0, 2.0)
	top_rule.color = Color(0.88, 0.88, 0.88, 0.82)
	top_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bot_root.add_child(top_rule)

	_bottom_bar = PanelContainer.new()
	_bottom_bar.name = "IntroNarrativeBottomBar"
	_bottom_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bottom_bar.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var bar_style := UITheme.make_monochrome_panel(26, 16, 0, Color(0, 0, 0, 0), Color(0.025, 0.025, 0.025, 0.94), 0)
	_bottom_bar.add_theme_stylebox_override("panel", bar_style)
	_bottom_bar.gui_input.connect(_on_screen_tapped)
	bot_root.add_child(_bottom_bar)

	var bar_h := HBoxContainer.new()
	bar_h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar_h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bar_h.add_theme_constant_override("separation", 20)
	_bottom_bar.add_child(bar_h)

	# Left: Crisp Monochrome Framed Survivor Portrait
	var port_frame := PanelContainer.new()
	port_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	port_frame.add_theme_stylebox_override("panel", UITheme.make_slot_card(true, false, 4, 4, 2))
	port_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_h.add_child(port_frame)

	_portrait_rect = TextureRect.new()
	_portrait_rect.name = "IntroSpeakerPortrait"
	_portrait_rect.custom_minimum_size = Vector2(106, 106)
	_portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_portrait_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	port_frame.add_child(_portrait_rect)

	# Center: Speaker Header + Large Story Text with Typewriter Reveal
	var center_v := VBoxContainer.new()
	center_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	center_v.add_theme_constant_override("separation", 8)
	center_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_h.add_child(center_v)

	_speaker_lbl = Label.new()
	_speaker_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UITheme.style_header(_speaker_lbl, UITheme.FONT_SUBTITLE, true)
	center_v.add_child(_speaker_lbl)

	_body_lbl = Label.new()
	_body_lbl.name = "IntroStoryBodyLabel"
	_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_lbl.custom_minimum_size = Vector2(0, 72)
	_body_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UITheme.style_label(_body_lbl, UITheme.FONT_SUBTITLE, UITheme.COLOR_TEXT_PRIMARY)
	center_v.add_child(_body_lbl)

	# Right: Page Progress Indicator + [Bỏ qua] + Stark Off-White [TIẾP THEO ▶] / [BẮT ĐẦU SINH TỒN ▶]
	var right_v := VBoxContainer.new()
	right_v.alignment = BoxContainer.ALIGNMENT_END
	right_v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_v.add_theme_constant_override("separation", 8)
	bar_h.add_child(right_v)

	_page_lbl = Label.new()
	_page_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	UITheme.style_label(_page_lbl, UITheme.FONT_SMALL, UITheme.COLOR_TEXT_SECONDARY, true)
	right_v.add_child(_page_lbl)

	var btns_row := HBoxContainer.new()
	btns_row.alignment = BoxContainer.ALIGNMENT_END
	btns_row.add_theme_constant_override("separation", 8)
	right_v.add_child(btns_row)

	_skip_btn = Button.new()
	_skip_btn.name = "IntroSkipButton"
	_skip_btn.custom_minimum_size = Vector2(98, 42)
	UITheme.style_secondary_button(_skip_btn, UITheme.FONT_LABEL, false, 12, 6)
	_skip_btn.pressed.connect(skip_intro)
	btns_row.add_child(_skip_btn)

	_next_btn = Button.new()
	_next_btn.name = "IntroNextCTAButton"
	_next_btn.custom_minimum_size = Vector2(188, 42)
	UITheme.style_primary_cta_button(_next_btn, UITheme.FONT_LABEL, 16, 6)
	_next_btn.pressed.connect(advance_slide)
	btns_row.add_child(_next_btn)
