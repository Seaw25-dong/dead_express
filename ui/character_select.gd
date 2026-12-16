extends Control

# Gritty Tactile Post-Apocalyptic Survivor Dossier Menu ("HỒ SƠ NGƯỜI SỐNG SÓT" — DEAD EXPRESS V0.5.3.2-P3).
# Inspired by the tactile weathered-paper & charcoal dossier aesthetic of This War of Mine (100% original assets).
#
# Preserves 100% of survivor data, selection logic, stats, traits, equipment, bio, localization (EN & VI),
# scalable 10+ horizontal portrait roster strip, and navigation buttons ("QUAY LẠI", "BẮT ĐẦU HÀNH TRÌNH").
# Responsive across standard 16:9, folded Galaxy Z Fold 6 (23:9), and unfolded Galaxy Z Fold 6 (2160x1856).

signal character_confirmed(profile_id: String)
signal back_requested

const RosterData := preload("res://data/character_roster_data.gd")
const ItemDB := preload("res://data/item_database.gd")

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
var _hint_lbl: Label
var _roster_count_lbl: Label
var _dossier_portrait: TextureRect
var _polaroid_caption_lbl: Label
var _name_lbl: Label
var _meta_lbl: Label
var _personality_lbl: Label
var _quote_lbl: Label
var _bio_lbl: Label
var _abilities_box: VBoxContainer
var _weaknesses_box: VBoxContainer
var _skills_grid: GridContainer
var _conditions_lbl: Label
var _gear_lbl: Label
var _back_btn: Button
var _start_btn: Button

var _tex_paper_bg: Texture2D
var _tex_torn_hdr: Texture2D
var _tex_polaroid: Texture2D
var _tex_skill_bg: Texture2D
var _tex_skill_fill: Texture2D


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_load_dossier_textures()
	_profiles = RosterData.get_all_profiles()
	_rebuild_all()

	var lm := get_node_or_null("/root/LocalizationManager")
	if lm != null:
		lm.language_changed.connect(func(_loc: String) -> void: _rebuild_all())


func _load_dossier_textures() -> void:
	if ResourceLoader.exists("res://assets/textures/dossier_paper_bg.png"):
		_tex_paper_bg = load("res://assets/textures/dossier_paper_bg.png") as Texture2D
	if ResourceLoader.exists("res://assets/textures/torn_paper_top.png"):
		_tex_torn_hdr = load("res://assets/textures/torn_paper_top.png") as Texture2D
	if ResourceLoader.exists("res://assets/textures/dossier_polaroid_frame.png"):
		_tex_polaroid = load("res://assets/textures/dossier_polaroid_frame.png") as Texture2D
	if ResourceLoader.exists("res://assets/textures/dossier_skill_bg.png"):
		_tex_skill_bg = load("res://assets/textures/dossier_skill_bg.png") as Texture2D
	if ResourceLoader.exists("res://assets/textures/dossier_skill_fill.png"):
		_tex_skill_fill = load("res://assets/textures/dossier_skill_fill.png") as Texture2D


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
		_partner_btn.text = tr("CHAR_PARTNER_NONE")
	else:
		var prof := RosterData.get_profile_by_id(_partner_id)
		_partner_btn.text = tr("CHAR_PARTNER_WITH") % str(prof.short_name)


func select_character(idx: int) -> void:
	if _profiles.is_empty():
		return
	_selected_idx = clampi(idx, 0, _profiles.size() - 1)
	for i in range(_portrait_tiles.size()):
		var active := (i == _selected_idx)
		var st: StyleBoxFlat = _portrait_border_styles[i]
		if active:
			st.border_color = Color(0.92, 0.85, 0.70, 0.98)
			st.set_border_width_all(2)
			st.border_width_bottom = 3
			st.bg_color = Color(0.16, 0.15, 0.135, 0.96)
			_portrait_tiles[i].modulate = Color(1.0, 1.0, 1.0, 1.0)
		else:
			st.border_color = Color(0.36, 0.34, 0.31, 0.65)
			st.set_border_width_all(1)
			st.bg_color = Color(0.085, 0.085, 0.088, 0.88)
			_portrait_tiles[i].modulate = Color(0.74, 0.74, 0.72, 0.92)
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
		var icon_map := {
			"tomasz_kowalski": ["icon_ability_runner", "icon_ability_mechanic", "icon_ability_mechanic"],
			"elena_markovic": ["icon_ability_cook", "icon_ability_medic", "icon_ability_medic"],
			"viktor_novak": ["icon_ability_runner", "icon_ability_mechanic", "icon_ability_runner"],
			"maja_zielinska": ["icon_ability_cook", "icon_ability_medic", "icon_ability_cook"],
		}
		return {
			"occ": tr(pre + "OCC"),
			"pers": tr(pre + "PERS"),
			"bio": tr(pre + "BIO"),
			"quote": tr(pre + "QUOTE"),
			"abilities": [tr(pre + "AB_1"), tr(pre + "AB_2"), tr(pre + "AB_3")],
			"weaknesses": [tr(pre + "WK_1"), tr(pre + "WK_2"), tr(pre + "WK_3")],
			"conditions": [tr(pre + "COND_1"), tr(pre + "COND_2")],
			"icons": icon_map.get(pid, ["icon_ability_runner", "icon_ability_mechanic", "icon_ability_medic"]),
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
		"icons": ["icon_ability_runner", "icon_ability_mechanic", "icon_ability_medic"],
	}


func _build_ui() -> void:
	var is_vi := TranslationServer.get_locale().begins_with("vi")

	# 1. Tactile Weathered Charcoal Paper Backdrop (eliminates empty solid black voids!)
	var base_scrim := ColorRect.new()
	base_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	base_scrim.color = Color(0.055, 0.054, 0.052, 0.94)
	add_child(base_scrim)

	if _tex_paper_bg != null:
		var paper_tr := TextureRect.new()
		paper_tr.name = "DossierCharcoalBackdrop"
		paper_tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		paper_tr.texture = _tex_paper_bg
		paper_tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		paper_tr.stretch_mode = TextureRect.STRETCH_TILE
		paper_tr.modulate = Color(0.88, 0.86, 0.82, 0.72)
		paper_tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(paper_tr)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 22)
	margin.add_theme_constant_override("margin_right", 22)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	add_child(margin)

	var root_vbox := VBoxContainer.new()
	root_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.add_theme_constant_override("separation", 8)
	margin.add_child(root_vbox)

	# 2. Distressed Torn-Paper Header Banner (matches in-game HUD aesthetic!)
	var hdr_wrap := PanelContainer.new()
	hdr_wrap.name = "DossierHeaderBanner"
	var hdr_st := StyleBoxFlat.new()
	hdr_st.bg_color = Color(0.115, 0.112, 0.106, 0.92)
	hdr_st.border_color = Color(0.58, 0.52, 0.42, 0.72)
	hdr_st.border_width_bottom = 2
	hdr_st.border_width_left = 4
	hdr_st.content_margin_left = 14
	hdr_st.content_margin_right = 14
	hdr_st.content_margin_top = 8
	hdr_st.content_margin_bottom = 8
	hdr_wrap.add_theme_stylebox_override("panel", hdr_st)
	root_vbox.add_child(hdr_wrap)

	var hdr_vb := VBoxContainer.new()
	hdr_vb.add_theme_constant_override("separation", 2)
	hdr_wrap.add_child(hdr_vb)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 12)
	hdr_vb.add_child(hdr)

	_title_lbl = Label.new()
	_title_lbl.text = tr("CHAR_SELECT_TITLE").to_upper()
	_title_lbl.add_theme_font_size_override("font_size", 21)
	_title_lbl.add_theme_color_override("font_color", Color(0.95, 0.91, 0.82))
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(_title_lbl)

	_roster_count_lbl = Label.new()
	_roster_count_lbl.text = ("[%d NGƯỜI SỐNG SÓT]" % _profiles.size()) if is_vi else ("[%d SURVIVORS]" % _profiles.size())
	_roster_count_lbl.add_theme_font_size_override("font_size", 11)
	_roster_count_lbl.add_theme_color_override("font_color", Color(0.84, 0.74, 0.56))
	hdr.add_child(_roster_count_lbl)

	_hint_lbl = Label.new()
	_hint_lbl.text = tr("CHAR_SELECT_HINT")
	_hint_lbl.add_theme_font_size_override("font_size", 11)
	_hint_lbl.add_theme_color_override("font_color", Color(0.72, 0.71, 0.68))
	hdr_vb.add_child(_hint_lbl)

	# 3. Tactile Top Survivor Selector Strip (Clean, highlighted cards; scales to 10+ survivors)
	var strip_panel := PanelContainer.new()
	var sp_st := StyleBoxFlat.new()
	sp_st.bg_color = Color(0.085, 0.084, 0.082, 0.86)
	sp_st.border_color = Color(0.42, 0.39, 0.34, 0.60)
	sp_st.border_width_top = 1
	sp_st.border_width_bottom = 1
	sp_st.content_margin_left = 10
	sp_st.content_margin_right = 10
	sp_st.content_margin_top = 7
	sp_st.content_margin_bottom = 7
	strip_panel.add_theme_stylebox_override("panel", sp_st)
	root_vbox.add_child(strip_panel)

	_portrait_scroll = ScrollContainer.new()
	_portrait_scroll.name = "PortraitRosterScroll"
	_portrait_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_portrait_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_portrait_scroll.custom_minimum_size = Vector2(0, 102)
	_portrait_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	strip_panel.add_child(_portrait_scroll)

	_portrait_row = HBoxContainer.new()
	_portrait_row.name = "PortraitRosterRow"
	_portrait_row.add_theme_constant_override("separation", 10)
	_portrait_scroll.add_child(_portrait_row)

	for i in range(_profiles.size()):
		_portrait_row.add_child(_build_portrait_tile(i, _profiles[i]))

	# 4. Textured Weathered Paper Survivor Dossier Sheet
	var dossier_panel := PanelContainer.new()
	dossier_panel.name = "SelectedSurvivorDossier"
	dossier_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dossier_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var dp_st := StyleBoxFlat.new()
	dp_st.bg_color = Color(0.105, 0.103, 0.098, 0.90)
	dp_st.border_color = Color(0.54, 0.49, 0.41, 0.78)
	dp_st.set_border_width_all(1)
	dp_st.border_width_left = 4
	dp_st.set_corner_radius_all(2)
	dp_st.content_margin_left = 18
	dp_st.content_margin_right = 18
	dp_st.content_margin_top = 14
	dp_st.content_margin_bottom = 14
	dossier_panel.add_theme_stylebox_override("panel", dp_st)
	root_vbox.add_child(dossier_panel)

	var dossier_scroll := ScrollContainer.new()
	dossier_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dossier_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dossier_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	dossier_panel.add_child(dossier_scroll)

	var d_hbox := HBoxContainer.new()
	d_hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d_hbox.add_theme_constant_override("separation", 22)
	dossier_scroll.add_child(d_hbox)

	# --- LEFT COLUMN: Enlarged Taped Polaroid Portrait + Identity + Personal Journal Quote & Bio ---
	var left_col := VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.size_flags_stretch_ratio = 1.18
	left_col.add_theme_constant_override("separation", 9)
	d_hbox.add_child(left_col)

	var id_row := HBoxContainer.new()
	id_row.add_theme_constant_override("separation", 16)
	left_col.add_child(id_row)

	# Dramatic Weathered Polaroid Photo Frame with Masking Tape Corners
	var polaroid_holder := Control.new()
	polaroid_holder.name = "PolaroidPortraitFrame"
	polaroid_holder.custom_minimum_size = Vector2(146, 170)
	polaroid_holder.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	id_row.add_child(polaroid_holder)

	var photo_backdrop := ColorRect.new()
	photo_backdrop.position = Vector2(12, 14)
	photo_backdrop.size = Vector2(122, 122)
	photo_backdrop.color = Color(0.11, 0.11, 0.105, 1.0)
	polaroid_holder.add_child(photo_backdrop)

	_dossier_portrait = TextureRect.new()
	_dossier_portrait.name = "EnlargedSurvivorPortrait"
	_dossier_portrait.position = Vector2(14, 16)
	_dossier_portrait.size = Vector2(118, 118)
	_dossier_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_dossier_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_dossier_portrait.modulate = Color(0.95, 0.93, 0.89, 1.0)
	polaroid_holder.add_child(_dossier_portrait)

	if _tex_polaroid != null:
		var pol_overlay := TextureRect.new()
		pol_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		pol_overlay.texture = _tex_polaroid
		pol_overlay.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pol_overlay.stretch_mode = TextureRect.STRETCH_SCALE
		pol_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		polaroid_holder.add_child(pol_overlay)

	_polaroid_caption_lbl = Label.new()
	_polaroid_caption_lbl.position = Vector2(12, 140)
	_polaroid_caption_lbl.size = Vector2(122, 22)
	_polaroid_caption_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_polaroid_caption_lbl.add_theme_font_size_override("font_size", 11)
	_polaroid_caption_lbl.add_theme_color_override("font_color", Color(0.18, 0.16, 0.14, 0.92))
	polaroid_holder.add_child(_polaroid_caption_lbl)

	# Identity & Key Gameplay Conditions/Gear right beside Polaroid
	var id_text := VBoxContainer.new()
	id_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	id_text.add_theme_constant_override("separation", 4)
	id_row.add_child(id_text)

	_name_lbl = Label.new()
	_name_lbl.add_theme_font_size_override("font_size", 23)
	_name_lbl.add_theme_color_override("font_color", Color(0.96, 0.93, 0.86))
	id_text.add_child(_name_lbl)

	_meta_lbl = Label.new()
	_meta_lbl.add_theme_font_size_override("font_size", 13)
	_meta_lbl.add_theme_color_override("font_color", Color(0.88, 0.72, 0.48))
	id_text.add_child(_meta_lbl)

	_personality_lbl = Label.new()
	_personality_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_personality_lbl.add_theme_font_size_override("font_size", 11)
	_personality_lbl.add_theme_color_override("font_color", Color(0.76, 0.76, 0.74))
	id_text.add_child(_personality_lbl)

	id_text.add_child(_make_section_label(tr("CHAR_KEY_TRAITS_HDR")))
	_conditions_lbl = Label.new()
	_conditions_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_conditions_lbl.add_theme_font_size_override("font_size", 11)
	_conditions_lbl.add_theme_color_override("font_color", Color(0.90, 0.80, 0.60))
	id_text.add_child(_conditions_lbl)

	id_text.add_child(_make_section_label(tr("CHAR_START_GEAR").to_upper()))
	_gear_lbl = Label.new()
	_gear_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_gear_lbl.add_theme_font_size_override("font_size", 11)
	_gear_lbl.add_theme_color_override("font_color", Color(0.80, 0.85, 0.78))
	id_text.add_child(_gear_lbl)

	# Personal Journal Entry Quote Callout (typewriter/diary contrast)
	var quote_box := PanelContainer.new()
	quote_box.name = "JournalQuoteCallout"
	var q_st := StyleBoxFlat.new()
	q_st.bg_color = Color(0.145, 0.138, 0.122, 0.88)
	q_st.border_color = Color(0.78, 0.64, 0.44, 0.82)
	q_st.border_width_left = 3
	q_st.content_margin_left = 12
	q_st.content_margin_right = 12
	q_st.content_margin_top = 7
	q_st.content_margin_bottom = 7
	quote_box.add_theme_stylebox_override("panel", q_st)
	left_col.add_child(quote_box)

	_quote_lbl = Label.new()
	_quote_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_quote_lbl.add_theme_font_size_override("font_size", 12)
	_quote_lbl.add_theme_color_override("font_color", Color(0.94, 0.86, 0.70))
	quote_box.add_child(_quote_lbl)

	# Journal Biography Entry
	left_col.add_child(_make_section_label(tr("CHAR_BIO_HDR")))
	var bio_panel := PanelContainer.new()
	var b_st := StyleBoxFlat.new()
	b_st.bg_color = Color(0.082, 0.082, 0.080, 0.76)
	b_st.border_color = Color(0.36, 0.34, 0.30, 0.55)
	b_st.set_border_width_all(1)
	b_st.content_margin_left = 10
	b_st.content_margin_right = 10
	b_st.content_margin_top = 8
	b_st.content_margin_bottom = 8
	bio_panel.add_theme_stylebox_override("panel", b_st)
	bio_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_col.add_child(bio_panel)

	var bio_scroll := ScrollContainer.new()
	bio_scroll.custom_minimum_size = Vector2(0, 72)
	bio_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bio_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	bio_panel.add_child(bio_scroll)

	_bio_lbl = Label.new()
	_bio_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bio_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bio_lbl.add_theme_font_size_override("font_size", 11)
	_bio_lbl.add_theme_color_override("font_color", Color(0.84, 0.83, 0.79))
	bio_scroll.add_child(_bio_lbl)

	# --- RIGHT COLUMN: Distressed Sketched Survival Skills + Abilities + Weaknesses ---
	var right_col := VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.size_flags_stretch_ratio = 1.0
	right_col.add_theme_constant_override("separation", 9)
	d_hbox.add_child(right_col)

	right_col.add_child(_make_section_label("KỸ NĂNG SINH TỒN" if is_vi else "SURVIVAL SKILLS"))
	var skills_panel := PanelContainer.new()
	var sk_st := StyleBoxFlat.new()
	sk_st.bg_color = Color(0.082, 0.081, 0.078, 0.78)
	sk_st.border_color = Color(0.38, 0.35, 0.30, 0.58)
	sk_st.set_border_width_all(1)
	sk_st.content_margin_left = 12
	sk_st.content_margin_right = 12
	sk_st.content_margin_top = 10
	sk_st.content_margin_bottom = 10
	skills_panel.add_theme_stylebox_override("panel", sk_st)
	right_col.add_child(skills_panel)

	_skills_grid = GridContainer.new()
	_skills_grid.name = "SketchedSkillsGrid"
	_skills_grid.columns = 2
	_skills_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_skills_grid.add_theme_constant_override("h_separation", 14)
	_skills_grid.add_theme_constant_override("v_separation", 8)
	skills_panel.add_child(_skills_grid)

	right_col.add_child(_make_section_label(tr("CHAR_ABILITIES").to_upper()))
	_abilities_box = VBoxContainer.new()
	_abilities_box.add_theme_constant_override("separation", 5)
	right_col.add_child(_abilities_box)

	right_col.add_child(_make_section_label(tr("CHAR_WEAKNESSES").to_upper()))
	_weaknesses_box = VBoxContainer.new()
	_weaknesses_box.add_theme_constant_override("separation", 4)
	right_col.add_child(_weaknesses_box)

	# 5. Footer Navigation Buttons ("QUAY LẠI" / "BẮT ĐẦU HÀNH TRÌNH")
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 12)
	root_vbox.add_child(footer)

	_back_btn = _make_action_btn(tr("BTN_BACK"), Vector2(138, 40), false)
	_back_btn.name = "BackButton"
	_back_btn.pressed.connect(func() -> void: back_requested.emit())
	footer.add_child(_back_btn)

	_partner_btn = _make_action_btn(tr("CHAR_PARTNER_NONE"), Vector2(180, 40), false)
	_partner_btn.name = "PartnerToggleButton"
	_partner_btn.pressed.connect(_cycle_starting_partner)
	footer.add_child(_partner_btn)

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(sp)

	_start_btn = _make_action_btn(tr("CHAR_BEGIN_EXPEDITION"), Vector2(246, 42), true)
	_start_btn.name = "BeginExpeditionButton"
	_start_btn.pressed.connect(func() -> void: character_confirmed.emit(get_selected_profile_id()))
	footer.add_child(_start_btn)


func _build_portrait_tile(idx: int, p: Resource) -> PanelContainer:
	var tile := PanelContainer.new()
	tile.name = "PortraitTile_%s" % str(p.id)
	tile.custom_minimum_size = Vector2(126, 92)
	tile.mouse_filter = Control.MOUSE_FILTER_STOP
	tile.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
			select_character(idx)
	)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.085, 0.085, 0.088, 0.88)
	st.border_color = Color(0.36, 0.34, 0.31, 0.65)
	st.set_border_width_all(1)
	st.set_corner_radius_all(2)
	st.content_margin_left = 6
	st.content_margin_right = 6
	st.content_margin_top = 5
	st.content_margin_bottom = 5
	tile.add_theme_stylebox_override("panel", st)
	_portrait_tiles.append(tile)
	_portrait_border_styles.append(st)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 3)
	tile.add_child(vb)

	var tex_rect := TextureRect.new()
	tex_rect.custom_minimum_size = Vector2(60, 60)
	tex_rect.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if ResourceLoader.exists(str(p.portrait_path)):
		tex_rect.texture = load(str(p.portrait_path)) as Texture2D
	vb.add_child(tex_rect)

	var nm := Label.new()
	nm.text = str(p.short_name if str(p.short_name) != "" else p.display_name)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.add_theme_font_size_override("font_size", 11)
	nm.add_theme_color_override("font_color", Color(0.93, 0.90, 0.84))
	vb.add_child(nm)

	return tile


func _populate_dossier(p: Resource) -> void:
	if p == null:
		return
	var is_vi := TranslationServer.get_locale().begins_with("vi")
	var lf := _loc_profile(p)

	if ResourceLoader.exists(str(p.portrait_path)):
		_dossier_portrait.texture = load(str(p.portrait_path)) as Texture2D
	else:
		_dossier_portrait.texture = null

	_polaroid_caption_lbl.text = str(p.short_name if str(p.short_name) != "" else p.display_name).to_upper()
	_name_lbl.text = str(p.display_name)
	_meta_lbl.text = "%s  •  %s  •  %.0f kg" % [str(lf["occ"]), tr("CHAR_AGE_LABEL") % int(p.age), float(p.carrying_capacity_kg)]
	_personality_lbl.text = "%s: %s" % ["Tính cách" if is_vi else "Personality", str(lf["pers"])]
	var raw_q := str(lf["quote"]).strip_edges()
	_quote_lbl.text = raw_q if raw_q.begins_with("\"") else ("\"%s\"" % raw_q)
	_bio_lbl.text = str(lf["bio"])

	var cond_parts: Array[String] = []
	for c in lf["conditions"]:
		cond_parts.append(str(c))
	var stats_line: String
	if is_vi:
		stats_line = "Máu %.0f%% • No %.0f%% • Nước %.0f%% • Thể lực %.0f%% • Tinh thần %.0f%%" % [
			float(p.start_health), float(p.start_satiety), float(p.start_hydration), float(p.start_energy), float(p.start_morale)
		]
	else:
		stats_line = "Health %.0f%% • Satiety %.0f%% • Hydration %.0f%% • Energy %.0f%% • Morale %.0f%%" % [
			float(p.start_health), float(p.start_satiety), float(p.start_hydration), float(p.start_energy), float(p.start_morale)
		]
	_conditions_lbl.text = "%s\n%s" % [" • ".join(cond_parts), stats_line]

	var gear_names: Array[String] = []
	for entry in p.starting_personal_items:
		var def: Dictionary = ItemDB.get_item(str(entry["id"]))
		gear_names.append("%s x%d" % [str(def.get("name", entry["id"])), int(entry["qty"])])
	_gear_lbl.text = ", ".join(gear_names) if not gear_names.is_empty() else ("Không có" if is_vi else "None")

	for c in _abilities_box.get_children():
		_abilities_box.remove_child(c)
		c.queue_free()
	var ab_icons: Array = lf["icons"]
	var abilities: Array = lf["abilities"]
	for i in range(abilities.size()):
		var arow := HBoxContainer.new()
		arow.add_theme_constant_override("separation", 7)
		_abilities_box.add_child(arow)
		var ipath := "res://assets/icons/hud/%s.png" % str(ab_icons[mini(i, ab_icons.size() - 1)])
		if ResourceLoader.exists(ipath):
			var ico := TextureRect.new()
			ico.texture = load(ipath) as Texture2D
			ico.custom_minimum_size = Vector2(16, 16)
			ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			arow.add_child(ico)
		var lbl := Label.new()
		lbl.text = "+ %s" % str(abilities[i])
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.add_theme_font_size_override("font_size", 11)
		lbl.add_theme_color_override("font_color", Color(0.84, 0.90, 0.78))
		arow.add_child(lbl)

	for c in _weaknesses_box.get_children():
		_weaknesses_box.remove_child(c)
		c.queue_free()
	for w in lf["weaknesses"]:
		var wlbl := Label.new()
		wlbl.text = "− %s" % str(w)
		wlbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		wlbl.add_theme_font_size_override("font_size", 11)
		wlbl.add_theme_color_override("font_color", Color(0.88, 0.58, 0.46))
		_weaknesses_box.add_child(wlbl)

	# 6 Distressed Sketched Charcoal Survival Skill Bars
	for c in _skills_grid.get_children():
		_skills_grid.remove_child(c)
		c.queue_free()
	var skill_defs := [
		[tr("SKILL_MOV"), int(p.skill_movement_speed)],
		[tr("SKILL_SURV"), int(p.skill_survival)],
		[tr("SKILL_MECH"), int(p.skill_mechanics)],
		[tr("SKILL_COOK"), int(p.skill_cooking)],
		[tr("SKILL_MED"), int(p.skill_medicine)],
		[tr("SKILL_MIND"), int(p.skill_mental_resilience)],
	]
	for sk in skill_defs:
		var cell := VBoxContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.add_theme_constant_override("separation", 3)
		_skills_grid.add_child(cell)

		var row := HBoxContainer.new()
		cell.add_child(row)
		var sl := Label.new()
		sl.text = str(sk[0])
		sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sl.add_theme_font_size_override("font_size", 11)
		sl.add_theme_color_override("font_color", Color(0.82, 0.81, 0.78))
		row.add_child(sl)

		var vl := Label.new()
		vl.text = "%d" % int(sk[1])
		vl.add_theme_font_size_override("font_size", 11)
		vl.add_theme_color_override("font_color", Color(0.94, 0.86, 0.70))
		row.add_child(vl)

		if _tex_skill_bg != null and _tex_skill_fill != null:
			var tbar := TextureProgressBar.new()
			tbar.name = "SketchedSkillBar"
			tbar.custom_minimum_size = Vector2(0, 12)
			tbar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			tbar.nine_patch_stretch = true
			tbar.max_value = 100.0
			tbar.value = float(sk[1])
			tbar.texture_under = _tex_skill_bg
			tbar.texture_progress = _tex_skill_fill
			cell.add_child(tbar)
		else:
			var bar := ProgressBar.new()
			bar.custom_minimum_size = Vector2(0, 10)
			bar.max_value = 100.0
			bar.value = float(sk[1])
			bar.show_percentage = false
			cell.add_child(bar)


func _make_section_label(text: String) -> Control:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	var rule := ColorRect.new()
	rule.custom_minimum_size = Vector2(3, 12)
	rule.color = Color(0.76, 0.62, 0.42, 0.88)
	hb.add_child(rule)
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 10)
	l.add_theme_color_override("font_color", Color(0.82, 0.74, 0.58))
	hb.add_child(l)
	return hb


func _make_action_btn(text: String, min_sz: Vector2, primary: bool) -> Button:
	var b := Button.new()
	b.text = text.to_upper()
	b.custom_minimum_size = min_sz
	b.add_theme_font_size_override("font_size", 13 if primary else 12)
	var st := StyleBoxFlat.new()
	if primary:
		st.bg_color = Color(0.85, 0.79, 0.68, 0.96)
		st.border_color = Color(0.96, 0.92, 0.82, 1.0)
		b.add_theme_color_override("font_color", Color(0.08, 0.08, 0.07))
		b.add_theme_color_override("font_hover_color", Color(0.04, 0.04, 0.04))
	else:
		st.bg_color = Color(0.11, 0.108, 0.105, 0.92)
		st.border_color = Color(0.50, 0.46, 0.40, 0.76)
		b.add_theme_color_override("font_color", Color(0.90, 0.88, 0.84))
	st.set_border_width_all(1)
	st.border_width_bottom = 2
	st.set_corner_radius_all(2)
	st.content_margin_left = 16
	st.content_margin_right = 16
	b.add_theme_stylebox_override("normal", st)
	var hv := st.duplicate()
	hv.bg_color = Color(0.94, 0.88, 0.76, 1.0) if primary else Color(0.19, 0.175, 0.155, 0.96)
	b.add_theme_stylebox_override("hover", hv)
	b.add_theme_stylebox_override("pressed", hv)
	return b
