extends Control

# V0.8.7 Stark Monochrome "This War of Mine" Medical Cabinet & Triage Station UI (`ui/medical_panel.gd`).
# - Left (TÌNH TRẠNG THÀNH VIÊN): Active patient card with crisp monochrome survivor portrait, role, body temp,
#   monochrome HP & Stamina bars, status pills (Vết thương nhẹ, Hơi mệt mỏi, Không nhiễm trùng / Nhiễm trùng),
#   plus clickable `CÁC THÀNH VIÊN KHÁC` list below to switch patient with one tap.
# - Right (VẬT TƯ Y TẾ TRONG TỦ): 2x3 visual card grid (`Băng gạc sạch`, `Kháng sinh`, `Hộp sơ cứu`,
#   `Cồn sát trùng`, `Thuốc giảm đau`, `Trà thảo mộc`) showing real icons, `[xQty]`, and exact healing effects,
#   plus full-width stark off-white `ĐIỀU TRỊ CHO <NAME> (Dùng <Item> x1) ▶` CTA button.

signal closed
signal treatment_applied(patient_id: String, item_id: String, report: Dictionary)

const ItemDB := preload("res://data/item_database.gd")
const IconDB := preload("res://data/item_icon_db.gd")
const UITheme := preload("res://ui/ui_theme.gd")

const MEDICAL_ITEMS: Array[Dictionary] = [
	{
		"id": "bandage",
		"effect_vi": "+25 Máu • Cầm máu & Đã băng bó",
		"effect_en": "+25 HP • Stops Bleeding & Bandages",
	},
	{
		"id": "antibiotics",
		"effect_vi": "Trị dứt Nhiễm trùng (-100%) & Hạ sốt",
		"effect_en": "Cures Infection (-100%) & Clears Fever",
	},
	{
		"id": "field_medkit",
		"effect_vi": "+60 Máu • Đã băng bó • -30% Nhiễm trùng",
		"effect_en": "+60 HP • Bandages • -30% Infection",
	},
	{
		"id": "surgical_alcohol",
		"effect_vi": "-60% Nhiễm trùng • Sát khuẩn vết cắn",
		"effect_en": "-60% Infection • Disinfects Bite",
	},
	{
		"id": "painkillers",
		"effect_vi": "+12 Thể lực • +10 Tinh thần",
		"effect_en": "+12 Stamina • +10 Morale",
	},
	{
		"id": "herbal_tea",
		"effect_vi": "+15 Thể lực • +12 Tinh thần • +0.8°C",
		"effect_en": "+15 Stamina • +12 Morale • +0.8°C",
	},
]

var inventory_system: Node
var party_manager: Node
var fallback_survivor: Node
var day_night: Node
var journal_system: Node
var ambient_audio: Node

var selected_patient_id: String = ""
var selected_med_id: String = "field_medkit"
var last_treat_feedback: String = ""
var _mono_portrait_cache: Dictionary = {}

var _title_lbl: Label
var _close_btn: Button

var _left_hdr_lbl: Label
var _patient_portrait: TextureRect
var _patient_name_lbl: Label
var _patient_role_lbl: Label
var _patient_temp_lbl: Label
var _patient_hp_lbl: Label
var _patient_hp_bar: ProgressBar
var _patient_stam_lbl: Label
var _patient_stam_bar: ProgressBar
var _status_pills_flow: HFlowContainer
var _other_hdr_lbl: Label
var _other_members_list: VBoxContainer

var _right_hdr_lbl: Label
var _med_grid: GridContainer
var _feedback_lbl: Label
var _treat_cta_btn: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build_ui()


func open_medical(
	inv_sys: Node,
	party_mgr_ref: Node = null,
	active_surv_ref: Node = null,
	day_night_ref: Node = null,
	journal_ref: Node = null,
	audio_ref: Node = null
) -> void:
	inventory_system = inv_sys
	party_manager = party_mgr_ref
	fallback_survivor = active_surv_ref
	day_night = day_night_ref
	journal_system = journal_ref
	ambient_audio = audio_ref
	last_treat_feedback = ""
	if active_surv_ref != null and "profile" in active_surv_ref and active_surv_ref.profile != null:
		selected_patient_id = str(active_surv_ref.profile.id)
	_ensure_valid_patient_and_med()
	refresh_ui()
	visible = true


func close_panel() -> void:
	visible = false
	closed.emit()


func select_patient(surv_id: String) -> void:
	selected_patient_id = surv_id
	last_treat_feedback = ""
	refresh_ui()


func select_medicine(item_id: String) -> void:
	selected_med_id = item_id
	last_treat_feedback = ""
	refresh_ui()


func _get_crew_list() -> Array:
	if party_manager != null and party_manager.has_method("get_living_survivors"):
		var ls: Array = party_manager.get_living_survivors()
		if not ls.is_empty():
			return ls
	if fallback_survivor != null:
		return [fallback_survivor]
	return []


func _get_selected_patient() -> Node:
	var crew := _get_crew_list()
	for s in crew:
		if s != null and s.profile != null and str(s.profile.id) == selected_patient_id:
			return s
	return crew[0] if not crew.is_empty() else null


func _ensure_valid_patient_and_med() -> void:
	var p := _get_selected_patient()
	if p != null and p.profile != null:
		selected_patient_id = str(p.profile.id)
	if inventory_system != null and int(inventory_system.get_total_qty(selected_med_id)) <= 0:
		for m in MEDICAL_ITEMS:
			var mid := str(m["id"])
			if int(inventory_system.get_total_qty(mid)) > 0:
				selected_med_id = mid
				break


func _get_monochrome_portrait(profile: Resource) -> Texture2D:
	if profile == null:
		return null
	var pid := str(profile.id)
	if _mono_portrait_cache.has(pid):
		return _mono_portrait_cache[pid] as Texture2D
	var ppath := str(profile.portrait_path)
	if ppath == "" or not ResourceLoader.exists(ppath):
		return null
	var src_tex := load(ppath) as Texture2D
	if src_tex == null:
		return null
	var img := src_tex.get_image()
	if img == null or img.is_empty():
		return src_tex
	var copy_im := img.duplicate() as Image
	copy_im.decompress()
	copy_im.convert(Image.FORMAT_RGBA8)
	for y in range(copy_im.get_height()):
		for x in range(copy_im.get_width()):
			var c := copy_im.get_pixel(x, y)
			var lum := clampf((c.r * 0.299 + c.g * 0.587 + c.b * 0.114) * 1.06, 0.0, 1.0)
			copy_im.set_pixel(x, y, Color(lum, lum, lum, c.a))
	var mtex := ImageTexture.create_from_image(copy_im)
	_mono_portrait_cache[pid] = mtex
	return mtex


func _get_best_medical_bonus_mult() -> float:
	var mult: float = 1.0
	for s in _get_crew_list():
		if s != null and s.profile != null:
			mult = maxf(mult, float(s.profile.medicine_effectiveness_multiplier))
			if int(s.profile.skill_medicine) >= 75:
				mult = maxf(mult, 1.20)
	return mult


func treat_selected_patient_now() -> Dictionary:
	var patient := _get_selected_patient()
	if patient == null or inventory_system == null:
		return {"ok": false}
	if int(inventory_system.get_total_qty(selected_med_id)) <= 0:
		return {"ok": false}
	if not inventory_system.consume_any(selected_med_id, 1):
		return {"ok": false}

	var med_mult := _get_best_medical_bonus_mult()
	var hp_before := float(patient.health)
	var inf_before := float(patient.infection)
	if patient.has_method("apply_medical_item"):
		patient.apply_medical_item(selected_med_id, med_mult)
	else:
		var def: Dictionary = ItemDB.get_item(selected_med_id)
		var delta := {
			"health": float(def.get("health", 0.0)) * med_mult,
			"infection": float(def.get("infection", 0.0)) * med_mult,
			"energy": float(def.get("energy", 0.0)),
			"morale": float(def.get("morale", 0.0)),
			"temp_boost": float(def.get("temp_boost", 0.0)),
		}
		patient.apply_stat_delta(delta)

	var is_vi := TranslationServer.get_locale().begins_with("vi")
	var pname := str(patient.profile.short_name) if patient.profile != null else "Survivor"
	var mname := ItemDB.get_localized_name(selected_med_id)
	last_treat_feedback = (
		"✓ Đã điều trị cho %s bằng %s (Máu %.0f → %.0f)." % [pname, mname, hp_before, float(patient.health)]
	) if is_vi else (
		"✓ Treated %s with %s (HP %.0f → %.0f)." % [pname, mname, hp_before, float(patient.health)]
	)

	if journal_system != null and day_night != null and journal_system.has_method("record_event"):
		journal_system.record_event(int(day_night.current_day), str(day_night.get_formatted_clock()), last_treat_feedback)
	if ambient_audio != null:
		if ambient_audio.has_method("play_sfx"):
			ambient_audio.play_sfx("heal")
		elif ambient_audio.has_method("play_ui_sfx"):
			ambient_audio.play_ui_sfx("confirm")

	refresh_ui()
	var rep := {
		"ok": true,
		"patient_id": selected_patient_id,
		"item_id": selected_med_id,
		"hp_before": hp_before,
		"hp_after": float(patient.health),
		"inf_before": inf_before,
		"inf_after": float(patient.infection),
	}
	treatment_applied.emit(selected_patient_id, selected_med_id, rep)
	return rep


func refresh_ui() -> void:
	if _med_grid == null:
		return
	var is_vi := TranslationServer.get_locale().begins_with("vi")
	_ensure_valid_patient_and_med()

	_title_lbl.text = "TỦ THUỐC & TRẠM Y TẾ" if is_vi else "MEDICAL CABINET & INFIRMARY"
	_left_hdr_lbl.text = "TÌNH TRẠNG THÀNH VIÊN" if is_vi else "PATIENT CONDITION"
	_other_hdr_lbl.text = "CÁC THÀNH VIÊN KHÁC" if is_vi else "CREW ROSTER"
	_right_hdr_lbl.text = "VẬT TƯ Y TẾ TRONG TỦ" if is_vi else "MEDICAL CABINET SUPPLIES"

	var patient := _get_selected_patient()
	var pname_short := "—"
	if patient != null and patient.profile != null:
		var prof: Resource = patient.profile
		pname_short = str(prof.short_name)
		_patient_portrait.texture = _get_monochrome_portrait(prof)
		_patient_name_lbl.text = str(prof.display_name)
		var occ_key_map := {
			"tomasz_kowalski": "TOMASZ_OCC",
			"elena_markovic": "ELENA_OCC",
			"viktor_novak": "VIKTOR_OCC",
			"maja_zielinska": "MAJA_OCC",
		}
		var occ_key: String = str(occ_key_map.get(str(prof.id), ""))
		_patient_role_lbl.text = tr(occ_key) if occ_key != "" else str(prof.occupation)
		_patient_temp_lbl.text = ("Thân nhiệt: %.1f°C" % float(patient.body_temp_c)) if is_vi else ("Body Temp: %.1f°C" % float(patient.body_temp_c))

		var hp_v := float(patient.health)
		var st_v := float(patient.energy)
		_patient_hp_lbl.text = ("Máu: %d / 100" % int(round(hp_v))) if is_vi else ("Health: %d / 100" % int(round(hp_v)))
		_patient_hp_bar.value = hp_v
		_patient_stam_lbl.text = ("Thể lực: %d%%" % int(round(st_v))) if is_vi else ("Stamina: %d%%" % int(round(st_v)))
		_patient_stam_bar.value = st_v

		for c in _status_pills_flow.get_children():
			_status_pills_flow.remove_child(c)
			c.queue_free()

		var wst: String = str(patient.wound_state) if "wound_state" in patient else "none"
		var wound_txt := ""
		if wst == "bleeding":
			wound_txt = "⚠ Chảy máu (Cần băng gạc!)" if is_vi else "⚠ Bleeding (Needs Bandage!)"
		elif wst == "bandaged" and hp_v < 99.5:
			wound_txt = "Đã băng bó (Nghỉ giường hồi HP)" if is_vi else "Bandaged (Rest in Bed)"
		elif wst == "light_wound" or hp_v < 99.5:
			wound_txt = ("Vết thương nhẹ (Không tự hồi)" if hp_v >= 50.0 else "Trọng thương (Không tự hồi)") if is_vi else ("Minor Wound (No auto-heal)" if hp_v >= 50.0 else "Severe Wound (No auto-heal)")
		else:
			wound_txt = "Khỏe mạnh" if is_vi else "Healthy"
		var fat_txt := ("Tỉnh táo" if st_v >= 65.0 else ("Hơi mệt mỏi" if st_v >= 35.0 else "Kiệt sức")) if is_vi else ("Rested" if st_v >= 65.0 else ("Slightly Tired" if st_v >= 35.0 else "Exhausted"))
		var inf_v := float(patient.infection)
		var inf_txt := ("Không nhiễm trùng" if inf_v < 5.0 else ("Nhiễm trùng %d%%" % int(round(inf_v)))) if is_vi else ("No Infection" if inf_v < 5.0 else ("Infection %d%%" % int(round(inf_v))))

		for pill_t in [wound_txt, fat_txt, inf_txt]:
			var pp := PanelContainer.new()
			pp.add_theme_stylebox_override("panel", UITheme.make_slot_card_style(false, false, 9, 4, 2))
			var pl := Label.new()
			pl.text = pill_t
			pl.add_theme_font_size_override("font_size", 12)
			pl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_PRIMARY)
			pp.add_child(pl)
			_status_pills_flow.add_child(pp)

	# Populate crew switcher list
	for c in _other_members_list.get_children():
		_other_members_list.remove_child(c)
		c.queue_free()

	var crew := _get_crew_list()
	for s in crew:
		if s == null or s.profile == null:
			continue
		var sid := str(s.profile.id)
		var is_cur := (sid == selected_patient_id)
		var mb := Button.new()
		mb.name = "CrewPatientBtn_%s" % sid
		mb.custom_minimum_size = Vector2(0, 36)
		mb.text = "%s  —  HP %d/100  •  %.1f°C" % [str(s.profile.display_name), int(round(float(s.health))), float(s.body_temp_c)]
		UITheme.style_secondary_button(mb, 12, is_cur, 10, 5)
		mb.pressed.connect(func() -> void: select_patient(sid))
		_other_members_list.add_child(mb)

	# Populate Right 2x3 Visual Medical Supply Cards
	for c in _med_grid.get_children():
		_med_grid.remove_child(c)
		c.queue_free()

	for m in MEDICAL_ITEMS:
		var mid := str(m["id"])
		var qty := int(inventory_system.get_total_qty(mid)) if inventory_system != null else 0
		var is_sel := (mid == selected_med_id)

		var card := PanelContainer.new()
		card.name = "MedSupplyCard_%s" % mid
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		card.custom_minimum_size = Vector2(180, 106)
		card.add_theme_stylebox_override("panel", UITheme.make_slot_card_style(is_sel, qty <= 0, 10, 8, 2))
		_med_grid.add_child(card)

		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 5)
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(vb)

		var top_r := HBoxContainer.new()
		top_r.add_theme_constant_override("separation", 8)
		top_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(top_r)

		top_r.add_child(IconDB.make_icon_rect(mid, 52.0))

		var tv := VBoxContainer.new()
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.add_theme_constant_override("separation", 2)
		tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_r.add_child(tv)

		var hdr_r := HBoxContainer.new()
		hdr_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tv.add_child(hdr_r)

		var nl := Label.new()
		nl.text = ItemDB.get_localized_name(mid)
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		nl.add_theme_font_size_override("font_size", UITheme.FONT_LABEL)
		nl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_PRIMARY if qty > 0 else UITheme.COLOR_TEXT_MUTED)
		hdr_r.add_child(nl)

		var ql := Label.new()
		ql.text = "[x%d]" % qty
		ql.add_theme_font_size_override("font_size", 13)
		ql.add_theme_color_override("font_color", UITheme.COLOR_TEXT_PRIMARY if qty > 0 else UITheme.COLOR_TEXT_MUTED)
		hdr_r.add_child(ql)

		var el := Label.new()
		el.text = str(m["effect_vi" if is_vi else "effect_en"])
		el.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		el.add_theme_font_size_override("font_size", 11)
		el.add_theme_color_override("font_color", UITheme.COLOR_TEXT_SECONDARY if qty > 0 else UITheme.COLOR_TEXT_MUTED)
		tv.add_child(el)

		var hit := Button.new()
		hit.flat = true
		hit.focus_mode = Control.FOCUS_NONE
		hit.pressed.connect(func() -> void: select_medicine(mid))
		card.add_child(hit)

	_feedback_lbl.text = last_treat_feedback
	_feedback_lbl.visible = (last_treat_feedback != "")

	var sel_med_name := ItemDB.get_localized_name(selected_med_id)
	var sel_qty := int(inventory_system.get_total_qty(selected_med_id)) if inventory_system != null else 0
	_treat_cta_btn.text = (
		"ĐIỀU TRỊ CHO %s (Dùng %s x1) ▶" % [pname_short.to_upper(), sel_med_name]
	) if is_vi else (
		"TREAT %s (Use %s x1) ▶" % [pname_short.to_upper(), sel_med_name]
	)
	_treat_cta_btn.disabled = (patient == null or sel_qty <= 0)


func _build_ui() -> void:
	UITheme.make_modal_backdrop(self)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 20)
	add_child(margin)

	var panel := PanelContainer.new()
	panel.name = "MonochromeMedicalModal"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", UITheme.make_monochrome_panel(18, 14, 2))
	margin.add_child(panel)

	UITheme.attach_graphite_grain_overlay(panel)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 10)
	panel.add_child(root_v)

	var hdr := HBoxContainer.new()
	root_v.add_child(hdr)

	_title_lbl = Label.new()
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_lbl.add_theme_font_size_override("font_size", UITheme.FONT_TITLE)
	_title_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_PRIMARY)
	hdr.add_child(_title_lbl)

	_close_btn = Button.new()
	_close_btn.text = "✕"
	_close_btn.custom_minimum_size = Vector2(40, 34)
	UITheme.style_secondary_button(_close_btn, UITheme.FONT_BODY, false, 10, 4)
	_close_btn.pressed.connect(close_panel)
	hdr.add_child(_close_btn)

	var sep := ColorRect.new()
	sep.custom_minimum_size = Vector2(0, 1)
	sep.color = UITheme.COLOR_BORDER_ASH
	root_v.add_child(sep)

	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 16)
	root_v.add_child(cols)

	# --- LEFT: TÌNH TRẠNG THÀNH VIÊN ---
	var left_panel := PanelContainer.new()
	left_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_panel.size_flags_stretch_ratio = 0.92
	left_panel.add_theme_stylebox_override("panel", UITheme.make_monochrome_panel(14, 12, 2, UITheme.COLOR_BORDER_ASH, Color(0.045, 0.045, 0.045, 0.96)))
	cols.add_child(left_panel)

	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 9)
	left_panel.add_child(lv)

	_left_hdr_lbl = Label.new()
	_left_hdr_lbl.add_theme_font_size_override("font_size", UITheme.FONT_LABEL)
	_left_hdr_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_MUTED)
	lv.add_child(_left_hdr_lbl)

	var p_card := PanelContainer.new()
	p_card.add_theme_stylebox_override("panel", UITheme.make_slot_card_style(true, false, 12, 10, 2))
	lv.add_child(p_card)

	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 8)
	p_card.add_child(pv)

	var p_top := HBoxContainer.new()
	p_top.add_theme_constant_override("separation", 12)
	pv.add_child(p_top)

	var port_frame := PanelContainer.new()
	port_frame.add_theme_stylebox_override("panel", UITheme.make_monochrome_panel(2, 2, 2, UITheme.COLOR_BORDER_ASH, UITheme.COLOR_BAR_TRACK))
	p_top.add_child(port_frame)

	_patient_portrait = TextureRect.new()
	_patient_portrait.custom_minimum_size = Vector2(68, 68)
	_patient_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_patient_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	port_frame.add_child(_patient_portrait)

	var p_info := VBoxContainer.new()
	p_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p_info.alignment = BoxContainer.ALIGNMENT_CENTER
	p_info.add_theme_constant_override("separation", 2)
	p_top.add_child(p_info)

	_patient_name_lbl = Label.new()
	_patient_name_lbl.add_theme_font_size_override("font_size", UITheme.FONT_SUBTITLE)
	_patient_name_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_PRIMARY)
	p_info.add_child(_patient_name_lbl)

	_patient_role_lbl = Label.new()
	_patient_role_lbl.add_theme_font_size_override("font_size", UITheme.FONT_SMALL)
	_patient_role_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_MUTED)
	p_info.add_child(_patient_role_lbl)

	_patient_temp_lbl = Label.new()
	_patient_temp_lbl.add_theme_font_size_override("font_size", UITheme.FONT_SMALL)
	_patient_temp_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_SECONDARY)
	p_info.add_child(_patient_temp_lbl)

	_patient_hp_lbl = Label.new()
	_patient_hp_lbl.add_theme_font_size_override("font_size", 12)
	_patient_hp_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_PRIMARY)
	pv.add_child(_patient_hp_lbl)

	_patient_hp_bar = ProgressBar.new()
	UITheme.style_monochrome_progress_bar(_patient_hp_bar, true, Vector2(0, 8))
	pv.add_child(_patient_hp_bar)

	_patient_stam_lbl = Label.new()
	_patient_stam_lbl.add_theme_font_size_override("font_size", 12)
	_patient_stam_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_SECONDARY)
	pv.add_child(_patient_stam_lbl)

	_patient_stam_bar = ProgressBar.new()
	UITheme.style_monochrome_progress_bar(_patient_stam_bar, false, Vector2(0, 7))
	pv.add_child(_patient_stam_bar)

	_status_pills_flow = HFlowContainer.new()
	_status_pills_flow.name = "PatientStatusPills"
	_status_pills_flow.add_theme_constant_override("h_separation", 6)
	_status_pills_flow.add_theme_constant_override("v_separation", 6)
	pv.add_child(_status_pills_flow)

	_other_hdr_lbl = Label.new()
	_other_hdr_lbl.add_theme_font_size_override("font_size", UITheme.FONT_SMALL)
	_other_hdr_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_MUTED)
	lv.add_child(_other_hdr_lbl)

	var o_scroll := ScrollContainer.new()
	o_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	o_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	lv.add_child(o_scroll)

	_other_members_list = VBoxContainer.new()
	_other_members_list.name = "CrewPatientSwitchList"
	_other_members_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_other_members_list.add_theme_constant_override("separation", 6)
	o_scroll.add_child(_other_members_list)

	# --- RIGHT: VẬT TƯ Y TẾ TRONG TỦ (2x3 Visual Card Grid + Treat CTA) ---
	var right_panel := PanelContainer.new()
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_panel.size_flags_stretch_ratio = 1.16
	right_panel.add_theme_stylebox_override("panel", UITheme.make_monochrome_panel(16, 12, 2, UITheme.COLOR_BORDER_ASH, Color(0.052, 0.052, 0.052, 0.98)))
	cols.add_child(right_panel)

	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 10)
	right_panel.add_child(rv)

	_right_hdr_lbl = Label.new()
	_right_hdr_lbl.add_theme_font_size_override("font_size", UITheme.FONT_LABEL)
	_right_hdr_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_MUTED)
	rv.add_child(_right_hdr_lbl)

	var r_scroll := ScrollContainer.new()
	r_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	r_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rv.add_child(r_scroll)

	_med_grid = GridContainer.new()
	_med_grid.name = "MedicalCabinetGrid"
	_med_grid.columns = 2
	_med_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_med_grid.add_theme_constant_override("h_separation", 10)
	_med_grid.add_theme_constant_override("v_separation", 10)
	r_scroll.add_child(_med_grid)

	_feedback_lbl = Label.new()
	_feedback_lbl.visible = false
	_feedback_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feedback_lbl.add_theme_font_size_override("font_size", UITheme.FONT_SMALL)
	_feedback_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_PRIMARY)
	rv.add_child(_feedback_lbl)

	_treat_cta_btn = Button.new()
	_treat_cta_btn.name = "TreatPatientButton"
	_treat_cta_btn.custom_minimum_size = Vector2(0, 46)
	UITheme.style_primary_cta(_treat_cta_btn, UITheme.FONT_BODY, 14, 10)
	_treat_cta_btn.pressed.connect(treat_selected_patient_now)
	rv.add_child(_treat_cta_btn)
