extends RefCounted

# V0.8.7 Global Stark Monochrome "This War of Mine" UI Theme (`ui/ui_theme.gd`).
# Unifies ALL modals, panels, cards, tabs, progress bars, and HUD chrome across DEAD EXPRESS
# into a grim, ultra-dark, strictly black-and-white charcoal-and-ink aesthetic:
# - Zero bright amber, orange, blue, or green UI glow
# - Modal Backdrop Dim: #000000CC
# - Primary Panel Fill: #070707F2 with subtle procedural dark graphite / scratched-grain feel
# - Inner Card / Slot Fill: #111111 (hover #1A1A1A, disabled #0B0B0B)
# - Borders: 1px weathered ash-grey #3E3E3E; active/selected card border 2px stark chalk-white #EAEAEA
# - Primary CTA Buttons: stark distressed off-white #E2E2E2 with pitch-black #0B0B0B text
# - Secondary Buttons: #141414 fill, 1px #4A4A4A border, #DCDCDC text
# - Progress Bars: recessed #0C0C0C track with 1px #3A3A3A border, #D8D8D8 primary fill, #8C8C8C secondary fill

const COLOR_MODAL_DIM := Color(0.0, 0.0, 0.0, 0.80)                # #000000CC
const COLOR_PANEL_CHARCOAL := Color(0.0275, 0.0275, 0.0275, 0.95)  # #070707F2
const COLOR_SLOT_FILL := Color(0.0667, 0.0667, 0.0667, 1.0)        # #111111
const COLOR_SLOT_HOVER := Color(0.102, 0.102, 0.102, 1.0)          # #1A1A1A
const COLOR_SLOT_DISABLED := Color(0.0431, 0.0431, 0.0431, 1.0)    # #0B0B0B

const COLOR_BORDER_ASH := Color(0.2431, 0.2431, 0.2431, 1.0)       # #3E3E3E (1px weathered ash-grey)
const COLOR_BORDER_ACTIVE := Color(0.9176, 0.9176, 0.9176, 1.0)    # #EAEAEA (2px stark chalk-white)
const COLOR_BORDER_SECONDARY := Color(0.2902, 0.2902, 0.2902, 1.0) # #4A4A4A

const COLOR_CTA_FILL := Color(0.8863, 0.8863, 0.8863, 1.0)         # #E2E2E2 stark distressed off-white
const COLOR_CTA_HOVER := Color(0.945, 0.945, 0.945, 1.0)           # #F1F1F1
const COLOR_CTA_PRESSED := Color(0.765, 0.765, 0.765, 1.0)         # #C3C3C3
const COLOR_CTA_TEXT := Color(0.0431, 0.0431, 0.0431, 1.0)         # #0B0B0B bold pitch-black

const COLOR_SEC_BTN_FILL := Color(0.0784, 0.0784, 0.0784, 1.0)     # #141414
const COLOR_SEC_BTN_TEXT := Color(0.8627, 0.8627, 0.8627, 1.0)     # #DCDCDC

const COLOR_BAR_TRACK := Color(0.0471, 0.0471, 0.0471, 1.0)        # #0C0C0C pitch-black recessed track
const COLOR_BAR_BORDER := Color(0.2275, 0.2275, 0.2275, 1.0)       # #3A3A3A
const COLOR_BAR_FILL_PRIMARY := Color(0.8471, 0.8471, 0.8471, 1.0) # #D8D8D8 crisp off-white/light-grey
const COLOR_BAR_FILL_SECOND := Color(0.5490, 0.5490, 0.5490, 1.0)  # #8C8C8C mid-grey secondary bar

const COLOR_TEXT_PRIMARY := Color(0.9176, 0.9176, 0.9176, 1.0)     # #EAEAEA stark off-white
const COLOR_TEXT_SECONDARY := Color(0.780, 0.780, 0.780, 1.0)      # #C7C7C7
const COLOR_TEXT_MUTED := Color(0.6353, 0.6353, 0.6353, 1.0)       # #A2A2A2 muted ash

# Remapped legacy aliases so all V0.8.6 HUD/CityMap/Dossier components render strictly monochrome
const COLOR_GUNMETAL_BG := COLOR_PANEL_CHARCOAL
const COLOR_GUNMETAL_HEADER := Color(0.035, 0.035, 0.035, 0.94)
const COLOR_GUNMETAL_CARD := COLOR_SLOT_FILL
const COLOR_GUNMETAL_TRANSLUCENT := Color(0.045, 0.045, 0.045, 0.84)
const COLOR_BAR_BACKING := COLOR_BAR_TRACK
const COLOR_STEEL_BORDER := COLOR_BORDER_ASH
const COLOR_STEEL_BORDER_SUBTLE := Color(0.22, 0.22, 0.22, 0.78)

const COLOR_AMBER := COLOR_BORDER_ACTIVE
const COLOR_AMBER_GOLD := COLOR_BAR_FILL_PRIMARY
const COLOR_AMBER_GLOW := Color(0.92, 0.92, 0.92, 0.95)
const COLOR_CRIMSON := Color(0.82, 0.82, 0.82, 1.0)
const COLOR_CRIMSON_PULSE := Color(0.96, 0.96, 0.96, 1.0)
const COLOR_OCHRE := COLOR_BAR_FILL_SECOND
const COLOR_ORANGE_WARN := Color(0.74, 0.74, 0.74, 1.0)
const COLOR_SAFE_GREEN := Color(0.80, 0.80, 0.80, 1.0)

# Desaturated Monochrome Paper / Ink Dossier Tones (zero warm yellow/sepia tint)
const COLOR_PAPER_BG := Color(0.835, 0.835, 0.835, 1.0)
const COLOR_PAPER_CARD_ALT := Color(0.775, 0.775, 0.775, 1.0)
const COLOR_PAPER_BORDER := Color(0.46, 0.46, 0.46, 0.96)
const COLOR_PAPER_INK := Color(0.055, 0.055, 0.055, 1.0)
const COLOR_PAPER_INK_MUTED := Color(0.24, 0.24, 0.24, 1.0)

# Generous Mobile-Readable Vietnamese Typography Scale (Galaxy Z Fold 6 Cover & Unfolded)
const FONT_HERO := 22
const FONT_TITLE := 19
const FONT_HEADER := 18
const FONT_SUBTITLE := 16
const FONT_SUBHEADER := 16
const FONT_SECTION := 15
const FONT_BODY := 15
const FONT_LABEL := 14
const FONT_SMALL := 13
const FONT_TINY := 12

static var _graphite_grain_tex: Texture2D = null


static func get_graphite_grain_texture() -> Texture2D:
	if _graphite_grain_tex != null:
		return _graphite_grain_tex
	var w := 96
	var h := 96
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 87087
	for y in range(h):
		for x in range(w):
			var n := rng.randf()
			var scratch := 0.0
			# Subtle horizontal charcoal/pencil scratch streaks characteristic of This War of Mine
			if (y * 17 + x) % 29 == 0 or (y % 11 == 0 and n > 0.35):
				scratch = 0.055
			var v := clampf(0.12 + (n - 0.5) * 0.14 + scratch, 0.0, 0.32)
			var a := 0.045 + scratch * 0.40
			img.set_pixel(x, y, Color(v, v, v, a))
	_graphite_grain_tex = ImageTexture.create_from_image(img)
	return _graphite_grain_tex


static func attach_graphite_grain_overlay(panel: Control) -> TextureRect:
	var tr_grain := TextureRect.new()
	tr_grain.name = "MonochromeGraphiteGrain"
	tr_grain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tr_grain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr_grain.texture = get_graphite_grain_texture()
	tr_grain.stretch_mode = TextureRect.STRETCH_TILE
	panel.add_child(tr_grain)
	return tr_grain


static func make_modal_backdrop(parent: Control = null) -> ColorRect:
	var bg := ColorRect.new()
	bg.name = "MonochromeModalBackdrop"
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = COLOR_MODAL_DIM
	if parent != null:
		parent.add_child(bg)
	return bg


static func make_monochrome_panel(
	pad_x: int = 16,
	pad_y: int = 14,
	corner_radius: int = 2,
	border_col: Color = COLOR_BORDER_ASH,
	bg_col: Color = COLOR_PANEL_CHARCOAL,
	border_w: int = 1
) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg_col
	s.border_color = border_col
	s.set_border_width_all(border_w)
	s.set_corner_radius_all(corner_radius)
	s.shadow_color = Color(0.0, 0.0, 0.0, 0.62)
	s.shadow_size = 8
	s.content_margin_left = pad_x
	s.content_margin_right = pad_x
	s.content_margin_top = pad_y
	s.content_margin_bottom = pad_y
	return s


static func make_slot_card_style(
	is_selected: bool = false,
	is_disabled: bool = false,
	pad_x: int = 10,
	pad_y: int = 8,
	corner_radius: int = 2
) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	if is_disabled:
		s.bg_color = COLOR_SLOT_DISABLED
		s.border_color = Color(0.18, 0.18, 0.18, 1.0)
		s.set_border_width_all(1)
	elif is_selected:
		s.bg_color = Color(0.105, 0.105, 0.105, 1.0)
		s.border_color = COLOR_BORDER_ACTIVE
		s.set_border_width_all(2)
	else:
		s.bg_color = COLOR_SLOT_FILL
		s.border_color = COLOR_BORDER_ASH
		s.set_border_width_all(1)
	s.set_corner_radius_all(corner_radius)
	s.content_margin_left = pad_x
	s.content_margin_right = pad_x
	s.content_margin_top = pad_y
	s.content_margin_bottom = pad_y
	return s


static func make_gunmetal_panel(
	border_col: Color = COLOR_BORDER_ASH,
	corner_radius: int = 2,
	pad_x: int = 12,
	pad_y: int = 9,
	bg_col: Color = COLOR_PANEL_CHARCOAL,
	border_w: int = 1
) -> StyleBoxFlat:
	var gray_border := _to_monochrome(border_col)
	var gray_bg := _to_monochrome_alpha(bg_col)
	return make_monochrome_panel(pad_x, pad_y, mini(corner_radius, 3), gray_border, gray_bg, border_w)


static func make_weathered_paper_panel(
	corner_radius: int = 2,
	pad_x: int = 18,
	pad_y: int = 15,
	bg_col: Color = COLOR_PAPER_BG
) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = _to_monochrome_alpha(bg_col)
	s.border_color = COLOR_PAPER_BORDER
	s.set_border_width_all(2)
	s.set_corner_radius_all(mini(corner_radius, 3))
	s.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
	s.shadow_size = 7
	s.content_margin_left = pad_x
	s.content_margin_right = pad_x
	s.content_margin_top = pad_y
	s.content_margin_bottom = pad_y
	return s


static func make_pill_style(
	bg_col: Color = COLOR_SLOT_FILL,
	border_col: Color = COLOR_BORDER_ASH,
	corner_radius: int = 2,
	pad_x: int = 9,
	pad_y: int = 4
) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = _to_monochrome_alpha(bg_col)
	s.border_color = _to_monochrome(border_col)
	s.set_border_width_all(1)
	s.set_corner_radius_all(mini(corner_radius, 3))
	s.content_margin_left = pad_x
	s.content_margin_right = pad_x
	s.content_margin_top = pad_y
	s.content_margin_bottom = pad_y
	return s


static func style_primary_cta(
	btn: Button,
	font_size: int = FONT_BODY,
	pad_x: int = 16,
	pad_y: int = 9
) -> void:
	style_tactile_button(btn, font_size, true, false, 2, pad_x, pad_y)


static func style_primary_cta_button(
	btn: Button,
	font_size: int = FONT_BODY,
	pad_x: int = 16,
	pad_y: int = 9
) -> void:
	style_primary_cta(btn, font_size, pad_x, pad_y)


static func make_slot_card(
	is_selected: bool = false,
	is_disabled: bool = false,
	pad_x: int = 10,
	pad_y: int = 8,
	corner_radius: int = 2
) -> StyleBoxFlat:
	return make_slot_card_style(is_selected, is_disabled, pad_x, pad_y, corner_radius)


static func make_inset_box(pad_x: int = 10, pad_y: int = 8) -> StyleBoxFlat:
	return make_monochrome_panel(pad_x, pad_y, 2, COLOR_BORDER_ASH, Color(0.045, 0.045, 0.045, 0.97), 1)


static func make_etch_divider() -> ColorRect:
	var sep := ColorRect.new()
	sep.custom_minimum_size = Vector2(0.0, 1.0)
	sep.color = COLOR_BORDER_ASH
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return sep


static func style_header(lbl: Label, font_size: int = FONT_TITLE, bold_shadow: bool = true) -> void:
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", COLOR_TEXT_PRIMARY)
	if bold_shadow:
		lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.92))
		lbl.add_theme_constant_override("shadow_offset_x", 1)
		lbl.add_theme_constant_override("shadow_offset_y", 1)


static func style_label(lbl: Label, font_size: int = FONT_BODY, col: Color = COLOR_TEXT_PRIMARY, bold_shadow: bool = false) -> void:
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", _to_monochrome_alpha(col))
	if bold_shadow:
		lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.85))
		lbl.add_theme_constant_override("shadow_offset_x", 1)
		lbl.add_theme_constant_override("shadow_offset_y", 1)


static func style_secondary_button(
	btn: Button,
	font_size: int = FONT_LABEL,
	is_active: bool = false,
	pad_x: int = 12,
	pad_y: int = 6
) -> void:
	style_tactile_button(btn, font_size, false, is_active, 2, pad_x, pad_y)


static func style_tactile_button(
	btn: Button,
	font_size: int = FONT_LABEL,
	is_primary_cta: bool = false,
	is_active_toggle: bool = false,
	corner_radius: int = 2,
	pad_x: int = 12,
	pad_y: int = 6
) -> void:
	btn.add_theme_font_size_override("font_size", font_size)
	var rad := mini(corner_radius, 3)
	var norm := StyleBoxFlat.new()
	norm.set_corner_radius_all(rad)
	norm.content_margin_left = pad_x
	norm.content_margin_right = pad_x
	norm.content_margin_top = pad_y
	norm.content_margin_bottom = pad_y

	var hov := norm.duplicate() as StyleBoxFlat
	var prs := norm.duplicate() as StyleBoxFlat
	var dis := norm.duplicate() as StyleBoxFlat

	if is_primary_cta:
		# Primary CTA: stark distressed off-white fill #E2E2E2 with bold pitch-black text #0B0B0B
		norm.bg_color = COLOR_CTA_FILL
		norm.border_color = Color(0.98, 0.98, 0.98, 1.0)
		norm.set_border_width_all(1)

		hov.bg_color = COLOR_CTA_HOVER
		hov.border_color = Color(1.0, 1.0, 1.0, 1.0)
		hov.set_border_width_all(1)

		prs.bg_color = COLOR_CTA_PRESSED
		prs.border_color = COLOR_BORDER_ACTIVE
		prs.set_border_width_all(1)

		dis.bg_color = Color(0.14, 0.14, 0.14, 0.88)
		dis.border_color = Color(0.24, 0.24, 0.24, 0.72)
		dis.set_border_width_all(1)

		btn.add_theme_color_override("font_color", COLOR_CTA_TEXT)
		btn.add_theme_color_override("font_hover_color", COLOR_CTA_TEXT)
		btn.add_theme_color_override("font_pressed_color", COLOR_CTA_TEXT)
		btn.add_theme_color_override("font_disabled_color", Color(0.46, 0.46, 0.46, 0.85))
	elif is_active_toggle:
		# Active tab / selected toggle: dark graphite fill with 2px stark chalk-white border #EAEAEA
		norm.bg_color = Color(0.125, 0.125, 0.125, 1.0)
		norm.border_color = COLOR_BORDER_ACTIVE
		norm.set_border_width_all(2)

		hov.bg_color = Color(0.16, 0.16, 0.16, 1.0)
		hov.border_color = Color(1.0, 1.0, 1.0, 1.0)
		hov.set_border_width_all(2)

		prs.bg_color = Color(0.09, 0.09, 0.09, 1.0)
		prs.border_color = COLOR_BORDER_ACTIVE
		prs.set_border_width_all(2)

		dis.bg_color = COLOR_SLOT_DISABLED
		dis.border_color = Color(0.20, 0.20, 0.20, 0.70)
		dis.set_border_width_all(1)

		btn.add_theme_color_override("font_color", COLOR_TEXT_PRIMARY)
		btn.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 1.0, 1.0))
		btn.add_theme_color_override("font_pressed_color", COLOR_TEXT_PRIMARY)
		btn.add_theme_color_override("font_disabled_color", Color(0.45, 0.45, 0.45, 0.75))
	else:
		# Secondary button: #141414 fill, 1px #4A4A4A border, crisp #DCDCDC text
		norm.bg_color = COLOR_SEC_BTN_FILL
		norm.border_color = COLOR_BORDER_SECONDARY
		norm.set_border_width_all(1)

		hov.bg_color = COLOR_SLOT_HOVER
		hov.border_color = COLOR_BORDER_ACTIVE
		hov.set_border_width_all(1)

		prs.bg_color = Color(0.13, 0.13, 0.13, 1.0)
		prs.border_color = COLOR_BORDER_ACTIVE
		prs.set_border_width_all(1)

		dis.bg_color = COLOR_SLOT_DISABLED
		dis.border_color = Color(0.19, 0.19, 0.19, 0.72)
		dis.set_border_width_all(1)

		btn.add_theme_color_override("font_color", COLOR_SEC_BTN_TEXT)
		btn.add_theme_color_override("font_hover_color", COLOR_TEXT_PRIMARY)
		btn.add_theme_color_override("font_pressed_color", COLOR_TEXT_PRIMARY)
		btn.add_theme_color_override("font_disabled_color", Color(0.42, 0.42, 0.42, 0.75))

	btn.add_theme_stylebox_override("normal", norm)
	btn.add_theme_stylebox_override("hover", hov)
	btn.add_theme_stylebox_override("pressed", prs)
	btn.add_theme_stylebox_override("disabled", dis)


static func style_monochrome_progress_bar(
	bar: ProgressBar,
	is_primary: bool = true,
	min_size: Vector2 = Vector2(210.0, 7.0)
) -> StyleBoxFlat:
	var fill_c := COLOR_BAR_FILL_PRIMARY if is_primary else COLOR_BAR_FILL_SECOND
	return style_slim_progress_bar(bar, fill_c, min_size, COLOR_BAR_TRACK, 1)


static func style_slim_progress_bar(
	bar: ProgressBar,
	fill_col: Color,
	min_size: Vector2 = Vector2(210.0, 7.0),
	bg_col: Color = COLOR_BAR_TRACK,
	corner_radius: int = 1
) -> StyleBoxFlat:
	bar.custom_minimum_size = min_size
	bar.show_percentage = false
	# Enforce tiny <= 1px corner radius on slim bars so low values (< 3%) NEVER render a floating dot below the track!
	var safe_rad := mini(corner_radius, 1) if min_size.y <= 10.0 else mini(corner_radius, 2)

	var bg := StyleBoxFlat.new()
	bg.bg_color = _to_monochrome_alpha(bg_col)
	bg.border_color = COLOR_BAR_BORDER
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(safe_rad)

	var fill := StyleBoxFlat.new()
	fill.bg_color = _to_monochrome(fill_col)
	fill.set_corner_radius_all(0 if min_size.y <= 8.0 else safe_rad)

	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)
	return fill


static func apply_drop_shadow_label(lbl: Label, font_size: int = FONT_BODY, col: Color = COLOR_TEXT_PRIMARY) -> void:
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", _to_monochrome(col))
	lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.94))
	lbl.add_theme_constant_override("shadow_offset_x", 1)
	lbl.add_theme_constant_override("shadow_offset_y", 2)
	lbl.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.80))
	lbl.add_theme_constant_override("outline_size", 3)


static func danger_color(danger_level: String) -> Color:
	match danger_level.to_lower():
		"low":
			return Color(0.68, 0.68, 0.68, 1.0)
		"medium":
			return Color(0.84, 0.84, 0.84, 1.0)
		"high", "extreme":
			return COLOR_BORDER_ACTIVE
		_:
			return Color(0.80, 0.80, 0.80, 1.0)


static func apply_monochrome_modal_sweep(root: Node) -> void:
	if root == null:
		return
	if root is ColorRect:
		var cr := root as ColorRect
		var lum := cr.color.r * 0.299 + cr.color.g * 0.587 + cr.color.b * 0.114
		cr.color = Color(lum, lum, lum, cr.color.a)
	elif root is Label:
		var lb := root as Label
		if lb.has_theme_color_override("font_color"):
			lb.add_theme_color_override("font_color", _to_monochrome(lb.get_theme_color("font_color")))
	elif root is Button:
		var bt := root as Button
		var txt_u := bt.text.to_upper()
		var is_cta := (
			txt_u.contains("SỬ DỤNG") or txt_u.contains("NẤU NGAY") or txt_u.contains("CHẾ TẠO")
			or txt_u.contains("ĐIỀU TRỊ") or txt_u.contains("NHẬT KÝ") or txt_u.contains("TIẾN VÀO")
			or txt_u.contains("XÁC NHẬN") or txt_u.contains("BẮT ĐẦU") or txt_u.contains("KHỞI HÀNH")
			or txt_u.contains("CONFIRM") or txt_u.contains("START") or txt_u.contains("DEPART")
		)
		var fsz := bt.get_theme_font_size("font_size") if bt.has_theme_font_size_override("font_size") else FONT_LABEL
		style_tactile_button(bt, maxi(fsz, 13), is_cta, false, 2, 12, 6)
	elif root is ProgressBar:
		var pb := root as ProgressBar
		style_monochrome_progress_bar(pb, true, pb.custom_minimum_size if pb.custom_minimum_size.y > 0 else Vector2(120, 8))
	elif root is PanelContainer:
		var pc := root as PanelContainer
		if pc.has_theme_stylebox_override("panel"):
			var st := pc.get_theme_stylebox("panel")
			if st is StyleBoxFlat:
				var sf := (st as StyleBoxFlat).duplicate() as StyleBoxFlat
				sf.bg_color = _to_monochrome_alpha(sf.bg_color)
				sf.border_color = _to_monochrome(sf.border_color)
				sf.set_corner_radius_all(mini(sf.corner_radius_top_left, 3))
				pc.add_theme_stylebox_override("panel", sf)
	for ch in root.get_children():
		apply_monochrome_modal_sweep(ch)


static func _to_monochrome(c: Color) -> Color:
	var lum := clampf(c.r * 0.299 + c.g * 0.587 + c.b * 0.114, 0.0, 1.0)
	return Color(lum, lum, lum, c.a)


static func _to_monochrome_alpha(c: Color) -> Color:
	var lum := clampf(c.r * 0.299 + c.g * 0.587 + c.b * 0.114, 0.0, 1.0)
	return Color(lum, lum, lum, c.a)
