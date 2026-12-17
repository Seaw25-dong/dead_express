extends Control

# V0.8.6 Screen C — Weathered Paper + Dark Steel Survivor Dossier ("HỒ SƠ NGƯỜI SỐNG SÓT").
# Approved Layout & Generous Mobile Typography:
# - Top Bar: Bold `HỒ SƠ NGƯỜI SỐNG SÓT`, `[4 NGƯỜI SỐNG SÓT]` badge, and 4 wide horizontal portrait tabs
#   (`Tomasz`, `Elena`, `Viktor`, `Maja`) with crisp portraits & warm-amber active frame.
# - Left Panel — Weathered Paper Dossier Card (`#DDD2BE` aged paper tone, dark ink text `#1A1917`):
#   * Tilted Polaroid portrait (`PolaroidPortraitFrame`) on top-left with metallic paperclip accent & name caption.
#   * Bold name, role/age/carry weight, concise trait line, 5 clean stat icon pills (`Máu`, `No`, `Nước`, `Thể lực`, `Tinh thần`),
#     visual starting gear chips with icons (`Cờ-lê`, `Đồng hồ`, `Đồ hộp`), quote strip (`JournalQuoteCallout`), and legible bio.
# - Right Panel — Dark Steel Skills & Traits Board:
#   * 2-column bold `KỸ NĂNG SINH TỒN` bars (`SketchedSkillsGrid` + `SketchedSkillBar`) with large `XX / 100` labels
#     (`TỐC ĐỘ`, `CƠ KHÍ`, `Y TẾ`, `SINH TỒN`, `NẤU ĂN`, `TINH THẦN`).
#   * Tinted olive-amber `KỸ NĂNG ĐẶC BIỆT` card and muted crimson `ĐIỂM YẾU` card with crisp icons & larger readable text.
# - Bottom Bar: Dark steel `QUAY LẠI`, mode pill `Khởi hành đơn độc (1 người)`, and warm-amber `BẮT ĐẦU HÀNH TRÌNH >` CTA.

signal character_confirmed(profile_id: String)
signal back_requested

const RosterData := preload("res://data/character_roster_data.gd")
const ItemDB := preload("res://data/item_database.gd")
const IconDB := preload("res://data/item_icon_db.gd")
const UITheme := preload("res://ui/ui_theme.gd")
const TacticalIconWidget := preload("res://ui/tactical_icon_widget.gd")


class PaperclipAccentCanvas extends Control:
	func _draw() -> void:
		# Metallic steel paperclip gripping the top-left edge of the tilted Polaroid
		var metal_hi := Color(0.76, 0.79, 0.82, 0.96)
		var metal_sh := Color(0.22, 0.24, 0.27, 0.72)
		var pts := PackedVector2Array([
			Vector2(14, 24),
			Vector2(14, 6),
			Vector2(26, 6),
			Vector2(26, 30),
			Vector2(10, 30),
			Vector2(10, 10),
		])
		for i in range(pts.size() - 1):
			draw_line(pts[i] + Vector2(1.0, 1.2), pts[i + 1] + Vector2(1.0, 1.2), metal_sh, 2.6, true)
		draw_polyline(pts, metal_hi, 2.2, true)


var _profiles: Array = []
var _selected_idx: int = 0
var _partner_id: String = ""
var _partner_btn: Button

var _portrait_scroll: ScrollContainer
var _portrait_row: HBoxContainer
var _portrait_tiles: Array[PanelContainer] = []
var _portrait_border_styles: Array[StyleBoxFlat] = []

# Dossier widgets
var _title_lbl: Label
var _roster_count_lbl: Label
var _dossier_portrait: TextureRect
var _polaroid_caption_lbl: Label
var _name_lbl: Label
var _meta_lbl: Label
var _personality_lbl: Label
var _stat_pills_flow: HFlowContainer
var _gear_chips_flow: HFlowContainer
var _quote_lbl: Label
var _bio_lbl: Label
var _abilities_box: VBoxContainer
var _weaknesses_box: VBoxContainer
var _skills_grid: GridContainer
var _back_btn: Button
var _start_btn: Button

var _tex_paper_bg: Texture2D


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	if ResourceLoader.exists("res://assets/textures/dossier_paper_bg.png"):
		_tex_paper_bg = load("res://assets/textures/dossier_paper_bg.png") as Texture2D
	_profiles = RosterData.get_all_profiles()
	_rebuild_all()

	var lm := get_node_or_null("/root/LocalizationManager")
	if lm != null:
		lm.language_changed.connect(func(_loc: String) -> void: _rebuild_all())


func set_roster_profiles(profiles: Array) -> void:
	_profiles = profiles.duplicate()
	_selected_idx = clampi(_selected_idx, 0, maxi(0, _profiles.size() - 1))
	_rebuild_all()


func get_portrait_tile_count() -> int:
	return _portrait_tiles.size()


func get_selected_profile_id() -> String:
	if _profiles.is_empty():
		return "tomasz_kowalski"
	return str(_profiles[_selected_idx].id)


func set_starting_partner(partner_id: String) -> void:
	var primary := get_selected_profile_id()
	_partner_id = "" if partner_id == primary else partner_id
	_refresh_partner_button()


func get_starting_party_ids() -> Array[String]:
	var primary := get_selected_profile_id()
	var ids: Array[String] = [primary]
	if _partner_id != "" and _partner_id != primary:
		ids.append(_partner_id)
	return ids


func _cycle_starting_partner() -> void:
	var primary := get_selected_profile_id()
	var options: Array[String] = [""]
	for p in _profiles:
		var pid := str(p.id)
		if pid != primary:
			options.append(pid)
	var idx := options.find(_partner_id)
	var next_idx := (idx + 1) % options.size() if idx >= 0 else 1
	_partner_id = options[next_idx]
	_refresh_partner_button()


func _refresh_partner_button() -> void:
	if _partner_btn == null:
		return
	var primary := get_selected_profile_id()
	if _partner_id == primary:
		_partner_id = ""
	if _partner_id == "":
		_partner_btn.text = tr("DOSSIER_SOLO_MODE_PILL")
		UITheme.style_tactile_button(_partner_btn, UITheme.FONT_SMALL, false, false, 14, 14, 6)
	else:
		var prof := RosterData.get_profile_by_id(_partner_id)
		_partner_btn.text = tr("DOSSIER_DUO_MODE_PILL_FMT") % str(prof.short_name)
		UITheme.style_tactile_button(_partner_btn, UITheme.FONT_SMALL, false, true, 14, 14, 6)


func select_character(idx: int) -> void:
	if _profiles.is_empty():
		return
	_selected_idx = clampi(idx, 0, _profiles.size() - 1)
	for i in range(_portrait_tiles.size()):
		var active := (i == _selected_idx)
		var st: StyleBoxFlat = _portrait_border_styles[i]
		if active:
			st.bg_color = Color(0.125, 0.125, 0.125, 1.0)
			st.border_color = UITheme.COLOR_BORDER_ACTIVE
			st.set_border_width_all(2)
			st.shadow_color = Color(0.0, 0.0, 0.0, 0.50)
			st.shadow_size = 5
			_portrait_tiles[i].modulate = Color(1.0, 1.0, 1.0, 1.0)
		else:
			st.bg_color = UITheme.COLOR_SLOT_FILL
			st.border_color = UITheme.COLOR_BORDER_ASH
			st.set_border_width_all(1)
			st.shadow_size = 0
			_portrait_tiles[i].modulate = Color(0.80, 0.80, 0.80, 0.94)
	_populate_dossier(_profiles[_selected_idx])
	_refresh_partner_button()


func _rebuild_all() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_portrait_tiles.clear()
	_portrait_border_styles.clear()
	_build_ui()
	select_character(_selected_idx)


func _loc_profile(p: Resource) -> Dictionary:
	var pid := str(p.id)
	var prefix_map := {
		"tomasz_kowalski": "TOMASZ_",
		"elena_markovic": "ELENA_",
		"viktor_novak": "VIKTOR_",
		"maja_zielinska": "MAJA_",
	}
	if prefix_map.has(pid):
		var pre: String = str(prefix_map[pid])
		return {
			"occ": tr(pre + "OCC"),
			"pers": tr(pre + "PERS"),
			"bio": tr(pre + "BIO"),
			"quote": tr(pre + "QUOTE"),
			"abilities": [tr(pre + "AB_1"), tr(pre + "AB_2"), tr(pre + "AB_3")],
			"weaknesses": [tr(pre + "WK_1"), tr(pre + "WK_2"), tr(pre + "WK_3")],
			"conditions": [tr(pre + "COND_1"), tr(pre + "COND_2")],
		}
	var abs_arr: Array[String] = []
	for a in p.special_abilities:
		abs_arr.append(str(a))
	var wk_arr: Array[String] = []
	for w in p.weaknesses:
		wk_arr.append(str(w))
	var cd_arr: Array[String] = []
	for c in p.starting_conditions:
		cd_arr.append(str(c))
	return {
		"occ": str(p.occupation),
		"pers": str(p.personality),
		"bio": str(p.biography),
		"quote": str(p.personal_quote),
		"abilities": abs_arr,
		"weaknesses": wk_arr,
		"conditions": cd_arr,
	}


func _resolve_gear_icon_symbol(item_id: String) -> String:
	var low := item_id.to_lower()
	if low.contains("watch"):
		return "watch"
	if low.contains("wrench") or low.contains("tool") or low.contains("mech"):
		return "railway_wrench"
	if low.contains("crowbar") or low.contains("lock"):
		return "crowbar"
	if low.contains("med") or low.contains("bandage") or low.contains("alcohol") or low.contains("pain"):
		return "field_medkit"
	if low.contains("water"):
		return "clean_water_bottle"
	if low.contains("ration") or low.contains("food") or low.contains("meal") or low.contains("can"):
		return "canned_food"
	if low.contains("flash") or low.contains("battery"):
		return "flashlight"
	if low.contains("baton") or low.contains("vest") or low.contains("ammo"):
		return "police_baton"
	return "backpack"


func _build_ui() -> void:
	# 1. Dark Gunmetal & Subtle Charcoal Texture Backdrop
	var base_scrim := ColorRect.new()
	base_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	base_scrim.color = Color(0.045, 0.054, 0.064, 0.96)
	add_child(base_scrim)

	var paper_tr := TextureRect.new()
	paper_tr.name = "DossierCharcoalBackdrop"
	paper_tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	paper_tr.texture = _tex_paper_bg
	paper_tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	paper_tr.stretch_mode = TextureRect.STRETCH_TILE
	paper_tr.modulate = Color(0.62, 0.66, 0.70, 0.36)
	paper_tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(paper_tr)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	add_child(margin)

	var root_vbox := VBoxContainer.new()
	root_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.add_theme_constant_override("separation", 8)
	margin.add_child(root_vbox)

	# 2. TOP BAR: Bold `HỒ SƠ NGƯỜI SỐNG SÓT` + `[4 NGƯỜI SỐNG SÓT]` Badge + 4 Wide Horizontal Portrait Tabs
	var top_bar := PanelContainer.new()
	top_bar.name = "DossierTopBar"
	top_bar.add_theme_stylebox_override("panel", UITheme.make_gunmetal_panel(UITheme.COLOR_STEEL_BORDER, 6, 12, 7, UITheme.COLOR_GUNMETAL_HEADER))
	root_vbox.add_child(top_bar)

	var top_hbox := HBoxContainer.new()
	top_hbox.add_theme_constant_override("separation", 12)
	top_bar.add_child(top_hbox)

	var title_box := VBoxContainer.new()
	title_box.alignment = BoxContainer.ALIGNMENT_CENTER
	title_box.add_theme_constant_override("separation", 3)
	top_hbox.add_child(title_box)

	_title_lbl = Label.new()
	_title_lbl.text = tr("DOSSIER_TITLE_V086")
	_title_lbl.add_theme_font_size_override("font_size", UITheme.FONT_TITLE + 1)
	_title_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_PRIMARY)
	title_box.add_child(_title_lbl)

	_roster_count_lbl = Label.new()
	_roster_count_lbl.text = tr("DOSSIER_COUNT_BADGE_FMT") % _profiles.size()
	_roster_count_lbl.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_roster_count_lbl.add_theme_font_size_override("font_size", 12)
	_roster_count_lbl.add_theme_color_override("font_color", UITheme.COLOR_AMBER)
	_roster_count_lbl.add_theme_stylebox_override("normal", UITheme.make_pill_style(
		Color(0.20, 0.15, 0.06, 0.85),
		UITheme.COLOR_AMBER,
		4, 8, 2
	))
	title_box.add_child(_roster_count_lbl)

	_portrait_scroll = ScrollContainer.new()
	_portrait_scroll.name = "PortraitRosterScroll"
	_portrait_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_portrait_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_portrait_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_portrait_scroll.custom_minimum_size = Vector2(0, 58)
	top_hbox.add_child(_portrait_scroll)

	_portrait_row = HBoxContainer.new()
	_portrait_row.name = "PortraitRosterRow"
	_portrait_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_portrait_row.alignment = BoxContainer.ALIGNMENT_END
	_portrait_row.add_theme_constant_override("separation", 8)
	_portrait_scroll.add_child(_portrait_row)

	for i in range(_profiles.size()):
		_portrait_row.add_child(_build_portrait_tile(i, _profiles[i]))

	# 3. SPLIT BODY: Left Weathered Paper Dossier Card (#DDD2BE) + Right Dark Steel Skills & Traits Board
	var split_row := HBoxContainer.new()
	split_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split_row.add_theme_constant_override("separation", 12)
	root_vbox.add_child(split_row)

	# --- LEFT PANEL: Weathered Paper Dossier Card (#DDD2BE aged paper tone, dark ink #1A1917) ---
	var paper_card := PanelContainer.new()
	paper_card.name = "SelectedSurvivorDossier"
	paper_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	paper_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	paper_card.size_flags_stretch_ratio = 1.10
	paper_card.add_theme_stylebox_override("panel", UITheme.make_weathered_paper_panel(6, 16, 14, UITheme.COLOR_PAPER_BG))
	split_row.add_child(paper_card)

	var left_scroll := ScrollContainer.new()
	left_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	paper_card.add_child(left_scroll)

	var left_v := VBoxContainer.new()
	left_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_v.add_theme_constant_override("separation", 10)
	left_scroll.add_child(left_v)

	var id_row := HBoxContainer.new()
	id_row.add_theme_constant_override("separation", 16)
	left_v.add_child(id_row)

	# Tilted Polaroid Portrait with Metallic Paperclip Accent & Name Caption
	var polaroid_slot := Control.new()
	polaroid_slot.custom_minimum_size = Vector2(138, 160)
	polaroid_slot.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	id_row.add_child(polaroid_slot)

	var polaroid_card := Panel.new()
	polaroid_card.name = "PolaroidPortraitFrame"
	polaroid_card.position = Vector2(6, 6)
	polaroid_card.size = Vector2(126, 148)
	polaroid_card.pivot_offset = Vector2(63, 74)
	polaroid_card.rotation_degrees = -2.6
	var pol_st := StyleBoxFlat.new()
	pol_st.bg_color = Color(0.965, 0.945, 0.905, 1.0)
	pol_st.border_color = Color(0.55, 0.50, 0.43, 0.85)
	pol_st.set_border_width_all(1)
	pol_st.set_corner_radius_all(2)
	pol_st.shadow_color = Color(0.08, 0.07, 0.06, 0.36)
	pol_st.shadow_size = 6
	polaroid_card.add_theme_stylebox_override("panel", pol_st)
	polaroid_slot.add_child(polaroid_card)

	var photo_well := ColorRect.new()
	photo_well.position = Vector2(9, 10)
	photo_well.size = Vector2(108, 108)
	photo_well.color = Color(0.12, 0.12, 0.115, 1.0)
	polaroid_card.add_child(photo_well)

	_dossier_portrait = TextureRect.new()
	_dossier_portrait.name = "EnlargedSurvivorPortrait"
	_dossier_portrait.position = Vector2(9, 10)
	_dossier_portrait.size = Vector2(108, 108)
	_dossier_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_dossier_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	polaroid_card.add_child(_dossier_portrait)

	_polaroid_caption_lbl = Label.new()
	_polaroid_caption_lbl.position = Vector2(6, 121)
	_polaroid_caption_lbl.size = Vector2(114, 22)
	_polaroid_caption_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_polaroid_caption_lbl.add_theme_font_size_override("font_size", UITheme.FONT_SMALL)
	_polaroid_caption_lbl.add_theme_color_override("font_color", UITheme.COLOR_PAPER_INK)
	polaroid_card.add_child(_polaroid_caption_lbl)

	var clip_accent := PaperclipAccentCanvas.new()
	clip_accent.name = "MetallicPaperclipAccent"
	clip_accent.position = Vector2(10, -2)
	clip_accent.size = Vector2(36, 38)
	clip_accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	polaroid_slot.add_child(clip_accent)

	# Character Name, Role/Age/Weight, Trait Line & 5 Stat Icon Pills
	var id_col := VBoxContainer.new()
	id_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	id_col.add_theme_constant_override("separation", 5)
	id_row.add_child(id_col)

	_name_lbl = Label.new()
	_name_lbl.add_theme_font_size_override("font_size", UITheme.FONT_HERO + 1)
	_name_lbl.add_theme_color_override("font_color", UITheme.COLOR_PAPER_INK)
	id_col.add_child(_name_lbl)

	_meta_lbl = Label.new()
	_meta_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_meta_lbl.add_theme_font_size_override("font_size", UITheme.FONT_LABEL)
	_meta_lbl.add_theme_color_override("font_color", Color(0.36, 0.24, 0.08, 1.0))
	id_col.add_child(_meta_lbl)

	_personality_lbl = Label.new()
	_personality_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_personality_lbl.add_theme_font_size_override("font_size", UITheme.FONT_SMALL)
	_personality_lbl.add_theme_color_override("font_color", UITheme.COLOR_PAPER_INK_MUTED)
	id_col.add_child(_personality_lbl)

	_stat_pills_flow = HFlowContainer.new()
	_stat_pills_flow.name = "DossierStatPillsFlow"
	_stat_pills_flow.add_theme_constant_override("h_separation", 6)
	_stat_pills_flow.add_theme_constant_override("v_separation", 5)
	id_col.add_child(_stat_pills_flow)

	# Visual Starting Gear Chips with Icons
	var gear_hdr := Label.new()
	gear_hdr.text = tr("DOSSIER_START_GEAR_HDR")
	gear_hdr.add_theme_font_size_override("font_size", 12)
	gear_hdr.add_theme_color_override("font_color", Color(0.34, 0.28, 0.20, 1.0))
	left_v.add_child(gear_hdr)

	_gear_chips_flow = HFlowContainer.new()
	_gear_chips_flow.name = "StartingGearChipsFlow"
	_gear_chips_flow.add_theme_constant_override("h_separation", 6)
	_gear_chips_flow.add_theme_constant_override("v_separation", 6)
	left_v.add_child(_gear_chips_flow)

	# Quote Strip (Aged Ink Callout)
	var quote_box := PanelContainer.new()
	quote_box.name = "JournalQuoteCallout"
	var q_st := StyleBoxFlat.new()
	q_st.bg_color = UITheme.COLOR_PAPER_CARD_ALT
	q_st.border_color = Color(0.56, 0.39, 0.14, 0.92)
	q_st.border_width_left = 4
	q_st.set_corner_radius_all(4)
	q_st.content_margin_left = 12
	q_st.content_margin_right = 12
	q_st.content_margin_top = 7
	q_st.content_margin_bottom = 7
	quote_box.add_theme_stylebox_override("panel", q_st)
	left_v.add_child(quote_box)

	_quote_lbl = Label.new()
	_quote_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_quote_lbl.add_theme_font_size_override("font_size", UITheme.FONT_LABEL)
	_quote_lbl.add_theme_color_override("font_color", UITheme.COLOR_PAPER_INK)
	quote_box.add_child(_quote_lbl)

	# Legible Character Bio in Dark Ink
	_bio_lbl = Label.new()
	_bio_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bio_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bio_lbl.add_theme_font_size_override("font_size", UITheme.FONT_LABEL)
	_bio_lbl.add_theme_color_override("font_color", Color(0.14, 0.13, 0.12, 1.0))
	left_v.add_child(_bio_lbl)

	# --- RIGHT PANEL: Dark Steel Skills & Traits Board ---
	var steel_board := PanelContainer.new()
	steel_board.name = "DarkSteelSkillsBoard"
	steel_board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	steel_board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	steel_board.size_flags_stretch_ratio = 1.00
	steel_board.add_theme_stylebox_override("panel", UITheme.make_gunmetal_panel(UITheme.COLOR_STEEL_BORDER, 6, 14, 12, UITheme.COLOR_GUNMETAL_BG))
	split_row.add_child(steel_board)

	var right_scroll := ScrollContainer.new()
	right_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	steel_board.add_child(right_scroll)

	var right_v := VBoxContainer.new()
	right_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_v.add_theme_constant_override("separation", 10)
	right_scroll.add_child(right_v)

	var sk_hdr := Label.new()
	sk_hdr.text = tr("DOSSIER_SKILLS_HDR_V086")
	sk_hdr.add_theme_font_size_override("font_size", UITheme.FONT_SUBTITLE)
	sk_hdr.add_theme_color_override("font_color", UITheme.COLOR_AMBER)
	right_v.add_child(sk_hdr)

	_skills_grid = GridContainer.new()
	_skills_grid.name = "SketchedSkillsGrid"
	_skills_grid.columns = 2
	_skills_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_skills_grid.add_theme_constant_override("h_separation", 14)
	_skills_grid.add_theme_constant_override("v_separation", 10)
	right_v.add_child(_skills_grid)

	# Tinted Olive-Amber `KỸ NĂNG ĐẶC BIỆT` Card
	var special_card := PanelContainer.new()
	special_card.name = "SpecialTraitCard"
	special_card.add_theme_stylebox_override("panel", UITheme.make_gunmetal_panel(
		Color(0.76, 0.63, 0.24, 0.90), 6, 12, 10, Color(0.14, 0.15, 0.08, 0.92)
	))
	right_v.add_child(special_card)

	var sp_v := VBoxContainer.new()
	sp_v.add_theme_constant_override("separation", 6)
	special_card.add_child(sp_v)

	var sp_hdr := HBoxContainer.new()
	sp_hdr.add_theme_constant_override("separation", 7)
	sp_v.add_child(sp_hdr)
	var sp_ico := TacticalIconWidget.new()
	sp_ico.setup_icon("trait_star", UITheme.COLOR_AMBER, Vector2(18, 18))
	sp_hdr.add_child(sp_ico)
	var sp_lbl := Label.new()
	sp_lbl.text = tr("DOSSIER_SPECIAL_TRAIT_HDR")
	sp_lbl.add_theme_font_size_override("font_size", UITheme.FONT_LABEL)
	sp_lbl.add_theme_color_override("font_color", Color(0.96, 0.84, 0.46))
	sp_hdr.add_child(sp_lbl)

	_abilities_box = VBoxContainer.new()
	_abilities_box.add_theme_constant_override("separation", 5)
	sp_v.add_child(_abilities_box)

	# Muted Crimson `ĐIỂM YẾU` Card
	var weak_card := PanelContainer.new()
	weak_card.name = "WeaknessCard"
	weak_card.add_theme_stylebox_override("panel", UITheme.make_gunmetal_panel(
		UITheme.COLOR_CRIMSON, 6, 12, 10, Color(0.18, 0.08, 0.08, 0.92)
	))
	right_v.add_child(weak_card)

	var wk_v := VBoxContainer.new()
	wk_v.add_theme_constant_override("separation", 6)
	weak_card.add_child(wk_v)

	var wk_hdr := HBoxContainer.new()
	wk_hdr.add_theme_constant_override("separation", 7)
	wk_v.add_child(wk_hdr)
	var wk_ico := TacticalIconWidget.new()
	wk_ico.setup_icon("weakness_warn", UITheme.COLOR_CRIMSON, Vector2(18, 18))
	wk_hdr.add_child(wk_ico)
	var wk_lbl := Label.new()
	wk_lbl.text = tr("DOSSIER_WEAKNESS_HDR")
	wk_lbl.add_theme_font_size_override("font_size", UITheme.FONT_LABEL)
	wk_lbl.add_theme_color_override("font_color", Color(0.96, 0.56, 0.52))
	wk_hdr.add_child(wk_lbl)

	_weaknesses_box = VBoxContainer.new()
	_weaknesses_box.add_theme_constant_override("separation", 5)
	wk_v.add_child(_weaknesses_box)

	# 4. BOTTOM BAR: Dark Steel `QUAY LẠI`, Mode Pill `Khởi hành đơn độc (1 người)`, Warm-Amber `BẮT ĐẦU HÀNH TRÌNH >`
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 12)
	root_vbox.add_child(footer)

	_back_btn = Button.new()
	_back_btn.name = "BackButton"
	_back_btn.text = tr("DOSSIER_BACK_BTN_V086")
	_back_btn.custom_minimum_size = Vector2(138, 40)
	UITheme.style_tactile_button(_back_btn, UITheme.FONT_LABEL)
	_back_btn.pressed.connect(func() -> void: back_requested.emit())
	footer.add_child(_back_btn)

	var sp_left := Control.new()
	sp_left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(sp_left)

	_partner_btn = Button.new()
	_partner_btn.name = "PartnerToggleButton"
	_partner_btn.custom_minimum_size = Vector2(210, 40)
	_partner_btn.pressed.connect(_cycle_starting_partner)
	footer.add_child(_partner_btn)

	var sp_right := Control.new()
	sp_right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(sp_right)

	_start_btn = Button.new()
	_start_btn.name = "BeginExpeditionButton"
	_start_btn.text = tr("DOSSIER_START_JOURNEY_CTA")
	_start_btn.custom_minimum_size = Vector2(246, 42)
	UITheme.style_tactile_button(_start_btn, UITheme.FONT_BODY, true, false, 6, 16, 8)
	_start_btn.pressed.connect(func() -> void: character_confirmed.emit(get_selected_profile_id()))
	footer.add_child(_start_btn)


func _build_portrait_tile(idx: int, p: Resource) -> PanelContainer:
	var tile := PanelContainer.new()
	tile.name = "PortraitTile_%s" % str(p.id)
	tile.custom_minimum_size = Vector2(142, 54)
	tile.mouse_filter = Control.MOUSE_FILTER_STOP
	tile.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
			select_character(idx)
	)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.082, 0.098, 0.114, 0.90)
	st.border_color = UITheme.COLOR_STEEL_BORDER
	st.set_border_width_all(1)
	st.set_corner_radius_all(6)
	st.content_margin_left = 8
	st.content_margin_right = 10
	st.content_margin_top = 4
	st.content_margin_bottom = 4
	tile.add_theme_stylebox_override("panel", st)
	_portrait_tiles.append(tile)
	_portrait_border_styles.append(st)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(hb)

	var tex_rect := TextureRect.new()
	tex_rect.custom_minimum_size = Vector2(42, 42)
	tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists(str(p.portrait_path)):
		tex_rect.texture = load(str(p.portrait_path)) as Texture2D
	hb.add_child(tex_rect)

	var tv := VBoxContainer.new()
	tv.alignment = BoxContainer.ALIGNMENT_CENTER
	tv.add_theme_constant_override("separation", 1)
	tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(tv)

	var nm := Label.new()
	nm.text = str(p.short_name if str(p.short_name) != "" else p.display_name)
	nm.add_theme_font_size_override("font_size", UITheme.FONT_LABEL)
	nm.add_theme_color_override("font_color", UITheme.COLOR_TEXT_PRIMARY)
	tv.add_child(nm)

	var lf := _loc_profile(p)
	var sub := Label.new()
	sub.text = str(lf["occ"])
	sub.clip_text = true
	sub.custom_minimum_size = Vector2(78, 0)
	sub.add_theme_font_size_override("font_size", 11)
	sub.add_theme_color_override("font_color", UITheme.COLOR_TEXT_SECONDARY)
	tv.add_child(sub)

	return tile


func _populate_dossier(p: Resource) -> void:
	if p == null:
		return
	var lf := _loc_profile(p)

	if ResourceLoader.exists(str(p.portrait_path)):
		_dossier_portrait.texture = load(str(p.portrait_path)) as Texture2D
	else:
		_dossier_portrait.texture = null

	_polaroid_caption_lbl.text = str(p.short_name if str(p.short_name) != "" else p.display_name).to_upper()
	_name_lbl.text = str(p.display_name)
	_meta_lbl.text = "%s  •  %s  •  %.0f kg" % [str(lf["occ"]), tr("CHAR_AGE_LABEL") % int(p.age), float(p.carrying_capacity_kg)]

	var cond_parts: Array[String] = []
	for c in lf["conditions"]:
		cond_parts.append(str(c))
	_personality_lbl.text = "%s  •  %s" % [str(lf["pers"]), " • ".join(cond_parts)]

	# 5 Clean Stat Icon Pills (`Máu`, `No`, `Nước`, `Thể lực`, `Tinh thần`)
	for c in _stat_pills_flow.get_children():
		_stat_pills_flow.remove_child(c)
		c.queue_free()

	var stat_specs := [
		["hp", tr("DOSSIER_STAT_HP"), int(round(float(p.start_health))), Color(0.68, 0.18, 0.18)],
		["hunger", tr("DOSSIER_STAT_HUNGER"), int(round(float(p.start_satiety))), Color(0.58, 0.36, 0.12)],
		["thirst", tr("DOSSIER_STAT_THIRST"), int(round(float(p.start_hydration))), Color(0.16, 0.42, 0.62)],
		["stamina", tr("DOSSIER_STAT_STAMINA"), int(round(float(p.start_energy))), Color(0.62, 0.42, 0.10)],
		["morale", tr("DOSSIER_STAT_MORALE"), int(round(float(p.start_morale))), Color(0.24, 0.48, 0.28)],
	]
	for sp in stat_specs:
		var pill := PanelContainer.new()
		pill.add_theme_stylebox_override("panel", UITheme.make_pill_style(
			Color(0.81, 0.76, 0.66, 0.96),
			Color(0.54, 0.48, 0.39, 0.90),
			5, 8, 3
		))
		var phb := HBoxContainer.new()
		phb.add_theme_constant_override("separation", 4)
		pill.add_child(phb)
		var sic := TacticalIconWidget.new()
		sic.setup_icon(str(sp[0]), sp[3] as Color, Vector2(14, 14))
		phb.add_child(sic)
		var slb := Label.new()
		slb.text = "%s %d" % [str(sp[1]), int(sp[2])]
		slb.add_theme_font_size_override("font_size", 12)
		slb.add_theme_color_override("font_color", UITheme.COLOR_PAPER_INK)
		phb.add_child(slb)
		_stat_pills_flow.add_child(pill)

	# Visual Starting Gear Chips with Icons
	for c in _gear_chips_flow.get_children():
		_gear_chips_flow.remove_child(c)
		c.queue_free()

	for entry in p.starting_personal_items:
		var iid := str(entry["id"])
		var qty := int(entry["qty"])
		var gchip := PanelContainer.new()
		gchip.add_theme_stylebox_override("panel", UITheme.make_slot_card_style(false, false, 9, 4, 2))
		var ghb := HBoxContainer.new()
		ghb.add_theme_constant_override("separation", 6)
		gchip.add_child(ghb)
		ghb.add_child(IconDB.make_icon_rect(iid, 24.0))
		var glb := Label.new()
		var iname := ItemDB.get_localized_name(iid)
		glb.text = ("%s x%d" % [iname, qty]) if qty > 1 else iname
		glb.add_theme_font_size_override("font_size", UITheme.FONT_SMALL)
		glb.add_theme_color_override("font_color", UITheme.COLOR_TEXT_PRIMARY)
		ghb.add_child(glb)
		_gear_chips_flow.add_child(gchip)

	var raw_q := str(lf["quote"]).strip_edges()
	_quote_lbl.text = raw_q if raw_q.begins_with("\"") else ("\"%s\"" % raw_q)
	_bio_lbl.text = str(lf["bio"])

	# 2-Column Bold `KỸ NĂNG SINH TỒN` Bars with Large `XX / 100` Labels
	for c in _skills_grid.get_children():
		_skills_grid.remove_child(c)
		c.queue_free()

	var skill_defs := [
		[tr("DOSSIER_SKILL_SPEED"), int(p.skill_movement_speed)],
		[tr("DOSSIER_SKILL_MECH"), int(p.skill_mechanics)],
		[tr("DOSSIER_SKILL_MED"), int(p.skill_medicine)],
		[tr("DOSSIER_SKILL_SURV"), int(p.skill_survival)],
		[tr("DOSSIER_SKILL_COOK"), int(p.skill_cooking)],
		[tr("DOSSIER_SKILL_MORALE"), int(p.skill_mental_resilience)],
	]
	for sk in skill_defs:
		var cell := VBoxContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.add_theme_constant_override("separation", 4)
		_skills_grid.add_child(cell)

		var row := HBoxContainer.new()
		cell.add_child(row)
		var sl := Label.new()
		sl.text = str(sk[0])
		sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sl.add_theme_font_size_override("font_size", UITheme.FONT_SMALL)
		sl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_SECONDARY)
		row.add_child(sl)

		var vl := Label.new()
		vl.text = "%d / 100" % int(sk[1])
		vl.add_theme_font_size_override("font_size", UITheme.FONT_LABEL)
		vl.add_theme_color_override("font_color", UITheme.COLOR_AMBER)
		row.add_child(vl)

		var bar := ProgressBar.new()
		bar.name = "SketchedSkillBar"
		bar.max_value = 100.0
		bar.value = float(sk[1])
		UITheme.style_slim_progress_bar(bar, UITheme.COLOR_AMBER_GOLD, Vector2(0.0, 9.0))
		cell.add_child(bar)

	# Special Traits
	for c in _abilities_box.get_children():
		_abilities_box.remove_child(c)
		c.queue_free()
	for ab in lf["abilities"]:
		var lbl := Label.new()
		lbl.text = "• %s" % str(ab)
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.add_theme_font_size_override("font_size", UITheme.FONT_SMALL)
		lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_PRIMARY)
		_abilities_box.add_child(lbl)

	# Weaknesses
	for c in _weaknesses_box.get_children():
		_weaknesses_box.remove_child(c)
		c.queue_free()
	for w in lf["weaknesses"]:
		var wlbl := Label.new()
		wlbl.text = "• %s" % str(w)
		wlbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		wlbl.add_theme_font_size_override("font_size", UITheme.FONT_SMALL)
		wlbl.add_theme_color_override("font_color", Color(0.95, 0.80, 0.78))
		_weaknesses_box.add_child(wlbl)
