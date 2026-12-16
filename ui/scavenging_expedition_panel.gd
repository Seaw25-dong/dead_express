extends Control

# V0.6.1 Interactive Room-by-Room Tactical Scavenging & TWOM Backpack Management Modal.
# Steps through 3–5 Rooms/Zones inside a City District, advancing the continuous 24/7 clock
# by ~15–45 minutes per room action, resolving dark/noise ambushes, and letting the player
# pick which items to take vs leave behind based on remaining kg capacity.

signal room_action_requested(action_id: String)
signal ambush_choice_requested(choice_id: String)
signal take_item_requested(item_id: String, qty: int)
signal take_all_requested
signal leave_item_requested(item_id: String, qty: int)
signal retreat_requested
signal minimize_to_train_requested
signal report_closed

const ItemDB := preload("res://data/item_database.gd")
const ScavMgrScript := preload("res://systems/scavenging_manager.gd")

var _mode: String = "expedition"  # "expedition" or "report"
var _scav_mgr: Node
var _city_mgr: Node
var _network: Node
var _inv: Node
var _day_night: Node
var _party_mgr: Node
var _last_report: Dictionary = {}

# Header
var _title_lbl: Label
var _sub_lbl: Label
var _inspect_train_btn: Button

# Expedition container
var _exp_box: VBoxContainer
var _room_hdr_lbl: Label
var _room_desc_lbl: Label
var _room_badges_lbl: Label

# Noise & Backpack Weight Bars
var _noise_lbl: Label
var _noise_bar: ProgressBar
var _pack_lbl: Label
var _pack_bar: ProgressBar

# Ambush Box
var _ambush_panel: PanelContainer
var _ambush_lbl: Label
var _fight_btn: Button
var _flee_btn: Button

# Room Action Buttons
var _actions_row: HBoxContainer
var _quiet_btn: Button
var _fast_pry_btn: Button
var _contacts_btn: Button
var _medkit_btn: Button
var _next_room_btn: Button
var _retreat_btn: Button

# Split Loot vs Backpack Columns
var _ground_hdr_lbl: Label
var _take_all_btn: Button
var _ground_list: VBoxContainer
var _pack_hdr_lbl: Label
var _pack_list: VBoxContainer
var _log_lbl: Label

# Report container
var _report_box: VBoxContainer
var _rep_hdr_lbl: Label
var _rep_body_lbl: Label
var _rep_ok_btn: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build_ui()


func open_expedition(
	scav_mgr: Node,
	city_mgr: Node,
	network: Node,
	inv: Node,
	day_night: Node,
	party_mgr: Node
) -> void:
	_scav_mgr = scav_mgr
	_city_mgr = city_mgr
	_network = network
	_inv = inv
	_day_night = day_night
	_party_mgr = party_mgr
	_mode = "expedition"
	refresh_ui()
	visible = true


func show_expedition_report(
	report: Dictionary,
	city_mgr: Node,
	network: Node,
	inv: Node
) -> void:
	_last_report = report.duplicate(true)
	_city_mgr = city_mgr
	_network = network
	_inv = inv
	_mode = "report"
	refresh_ui()
	visible = true


func refresh_ui() -> void:
	_exp_box.visible = (_mode == "expedition")
	_report_box.visible = (_mode == "report")
	_inspect_train_btn.visible = (_mode == "expedition")

	if _mode == "report":
		_refresh_report_view()
	else:
		_refresh_expedition_view()


func _refresh_expedition_view() -> void:
	if _scav_mgr == null or not _scav_mgr.is_tactical_expedition_active():
		visible = false
		return

	var is_vi := TranslationServer.get_locale().begins_with("vi")
	var exp: Dictionary = _scav_mgr.get_active_expedition()
	var city_id := str(exp.get("city_id", ""))
	var dist_id := str(exp.get("district_id", ""))
	var cname: String = _city_mgr.get_city_name(city_id, _network) if _city_mgr != null else city_id
	var dname: String = _city_mgr.get_district_name(city_id, dist_id) if _city_mgr != null else dist_id
	var rooms: Array = exp.get("rooms", [])
	var ridx := clampi(int(exp.get("current_room_idx", 0)), 0, maxi(0, rooms.size() - 1))
	var room: Dictionary = rooms[ridx] if ridx < rooms.size() else {}

	var clk: String = str(_day_night.get_formatted_clock()) if _day_night != null else "12:00"
	var cur_h: float = float(_day_night.current_hour) if _day_night != null else 12.0
	var has_flash: bool = _scav_mgr.has_flashlight_in_pack()
	var room_dark := bool(room.get("dark_interior", false))
	var tod: Dictionary = ScavMgrScript.get_time_of_day_modifiers(cur_h, room_dark, has_flash)

	var lead_id := str(exp.get("survivor_id", ""))
	var lead: Node = _party_mgr.get_survivor(lead_id) if _party_mgr != null else null
	var team_names: Array = exp.get("survivor_names", [])
	var team_txt := ", ".join(team_names) if not team_names.is_empty() else "Survivor"
	var hp_txt := "HP %.0f%% • EN %.0f%% • %.1f°C" % [
		float(lead.health) if lead != null else 100.0,
		float(lead.energy) if lead != null else 100.0,
		float(lead.body_temp_c) if lead != null else 36.6,
	]

	_title_lbl.text = "%s — %s" % [dname, cname]
	var tod_tag := tr("HUD_PHASE_NIGHT") if bool(tod["is_night"]) else tr("HUD_PHASE_DAY")
	_sub_lbl.text = "🕒 %s (%s)  •  %s: %s  •  %s" % [
		clk, tod_tag, tr("SCAV_TEAM_LBL"), team_txt, hp_txt
	]
	_inspect_train_btn.text = tr("SCAV_MINIMIZE_TRAIN_BTN")

	var rname := str(room.get("name_vi" if is_vi else "name_en", ""))
	var rdesc := str(room.get("desc_vi" if is_vi else "desc_en", ""))
	var searched := bool(room.get("searched", false))
	_room_hdr_lbl.text = "%s %d / %d: %s %s" % [
		tr("SCAV_ZONE_HDR"),
		ridx + 1,
		rooms.size(),
		rname,
		("[" + tr("SCAV_ROOM_DONE_TAG") + "]") if searched else "",
	]
	_room_desc_lbl.text = rdesc

	var badges: Array[String] = []
	if bool(tod["dark_active"]):
		badges.append(tr("SCAV_BADGE_FLASH_OK") if has_flash else tr("SCAV_BADGE_DARK_WARN"))
	var has_lock := bool(room.get("has_locked_container", false)) and not bool(room.get("locked_opened", false))
	if has_lock:
		var ptool: String = _scav_mgr.has_pry_tool_in_pack()
		badges.append((tr("SCAV_BADGE_LOCK_READY") % ItemDB.get_localized_name(ptool)) if ptool != "" else tr("SCAV_BADGE_LOCK_NEED"))
	elif bool(room.get("locked_opened", false)):
		badges.append(tr("SCAV_BADGE_LOCK_OPENED"))
	if bool(room.get("has_fuel_siphon", false)):
		var packed_g: Dictionary = exp.get("packed_gear", {})
		if int(packed_g.get("empty_jerrycan", 0)) > 0:
			badges.append(tr("SCAV_BADGE_SIPHON_READY"))
	if bool(room.get("holds_blocker_key", false)) and not bool(exp.get("found_blocker_key", false)):
		badges.append("🗝 " + tr("DIST_TAG_BLOCKER_KEY"))
	_room_badges_lbl.text = "  •  ".join(badges)
	_room_badges_lbl.visible = not badges.is_empty()

	var noise := float(exp.get("noise_level", 12.0))
	_noise_lbl.text = tr("SCAV_NOISE_FMT") % noise
	_noise_lbl.add_theme_color_override(
		"font_color",
		Color(0.98, 0.42, 0.34) if noise >= 60.0 else (Color(0.95, 0.80, 0.44) if noise >= 35.0 else Color(0.76, 0.88, 0.78))
	)
	_noise_bar.value = noise

	var wb: Dictionary = _scav_mgr.get_backpack_weight_breakdown()
	_pack_lbl.text = tr("SCAV_PACK_WEIGHT_FMT") % [float(wb["used_kg"]), float(wb["max_kg"]), float(wb["free_kg"])]
	_pack_bar.max_value = maxf(1.0, float(wb["max_kg"]))
	_pack_bar.value = minf(float(wb["max_kg"]), float(wb["used_kg"]))

	# Ambush check vs Room Actions
	var ambush: Dictionary = exp.get("active_ambush", {})
	var in_ambush := (not ambush.is_empty() and bool(ambush.get("active", false)))
	_ambush_panel.visible = in_ambush
	_actions_row.visible = not in_ambush

	if in_ambush:
		_ambush_lbl.text = str(ambush.get("description", ""))
		var wpn: Dictionary = _scav_mgr.get_best_melee_weapon_in_pack()
		_fight_btn.text = tr("SCAV_AMBUSH_FIGHT_FMT") % str(wpn.get("name", ""))
		_flee_btn.text = tr("SCAV_AMBUSH_FLEE_BTN")
	else:
		var unlit_extra := int(round(float(tod["extra_minutes_unlit"])))
		_quiet_btn.text = tr("SCAV_ACT_QUIET_FMT") % (35 + unlit_extra)
		_quiet_btn.disabled = searched

		var pry_tool2: String = _scav_mgr.has_pry_tool_in_pack()
		if has_lock:
			_fast_pry_btn.text = tr("SCAV_ACT_PRY_FMT") % (ItemDB.get_localized_name(pry_tool2) if pry_tool2 != "" else tr("SCAV_NEED_CROWBAR_SHORT"))
			_fast_pry_btn.disabled = searched and (pry_tool2 == "")
		else:
			_fast_pry_btn.text = tr("SCAV_ACT_FAST_FMT")
			_fast_pry_btn.disabled = searched

		_contacts_btn.text = tr("SCAV_ACT_CONTACTS_BTN")
		_contacts_btn.disabled = bool(room.get("contacts_checked", false))

		var packed_meds := int((exp.get("packed_gear", {}) as Dictionary).get("field_medkit", 0))
		var need_heal := (lead != null and (float(lead.health) < 86.0 or float(lead.infection) > 5.0))
		_medkit_btn.visible = (packed_meds > 0 and need_heal)
		_medkit_btn.text = tr("SCAV_ACT_MEDKIT_FMT") % packed_meds

		_next_room_btn.text = tr("SCAV_ACT_NEXT_ROOM_FMT") % [mini(ridx + 2, rooms.size()), rooms.size()]
		_next_room_btn.disabled = (ridx >= rooms.size() - 1)

		_retreat_btn.text = tr("SCAV_ACT_RETREAT_BTN")

	_rebuild_loot_columns(room, exp)

	var logs: Array = exp.get("log_entries", [])
	var tail_logs: Array[String] = []
	var start_l := maxi(0, logs.size() - 3)
	for li in range(start_l, logs.size()):
		tail_logs.append("• " + str(logs[li]))
	_log_lbl.text = "\n".join(tail_logs)


func _rebuild_loot_columns(room: Dictionary, exp: Dictionary) -> void:
	for c in _ground_list.get_children():
		_ground_list.remove_child(c)
		c.free()
	for c in _pack_list.get_children():
		_pack_list.remove_child(c)
		c.free()

	_ground_hdr_lbl.text = tr("SCAV_FOUND_IN_ROOM_HDR")
	_take_all_btn.text = tr("SCAV_TAKE_ALL_BTN")
	_pack_hdr_lbl.text = tr("SCAV_IN_BACKPACK_HDR")

	var gl: Dictionary = room.get("ground_loot", {})
	_take_all_btn.disabled = gl.is_empty()
	if gl.is_empty():
		var empty_l := Label.new()
		empty_l.text = tr("SCAV_ROOM_NO_LOOT_YET") if not bool(room.get("searched", false)) else tr("SCAV_ROOM_EMPTY")
		empty_l.add_theme_font_size_override("font_size", 10)
		empty_l.add_theme_color_override("font_color", Color(0.60, 0.62, 0.64))
		_ground_list.add_child(empty_l)
	else:
		var wb: Dictionary = _scav_mgr.get_backpack_weight_breakdown()
		var free_kg := float(wb["free_kg"])
		for iid_raw in gl.keys():
			var iid := str(iid_raw)
			var q := int(gl[iid])
			if q <= 0:
				continue
			var def: Dictionary = ItemDB.get_item(iid)
			var uw := float(def.get("weight", 0.5))
			var fits_one := (uw <= free_kg + 0.005)

			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 6)
			_ground_list.add_child(row)

			var lbl := Label.new()
			lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			lbl.text = "%s x%d (%.1fkg)" % [str(def.get("name", iid)), q, uw * float(q)]
			lbl.add_theme_font_size_override("font_size", 10)
			lbl.add_theme_color_override("font_color", Color(0.92, 0.90, 0.82) if fits_one else Color(0.92, 0.54, 0.44))
			row.add_child(lbl)

			var b1 := Button.new()
			b1.text = "+1"
			b1.custom_minimum_size = Vector2(36, 24)
			b1.add_theme_font_size_override("font_size", 10)
			b1.disabled = not fits_one
			b1.pressed.connect(func() -> void:
				take_item_requested.emit(iid, 1)
			)
			row.add_child(b1)

			if q > 1:
				var ball := Button.new()
				ball.text = tr("SCAV_TAKE_MAX_SHORT")
				ball.custom_minimum_size = Vector2(44, 24)
				ball.add_theme_font_size_override("font_size", 10)
				ball.disabled = not fits_one
				ball.pressed.connect(func() -> void:
					take_item_requested.emit(iid, q)
				)
				row.add_child(ball)

	# Right column: Packed Gear (equipped) + Looted Items (droppable)
	var packed: Dictionary = exp.get("packed_gear", {})
	for gid_raw in packed.keys():
		var gid := str(gid_raw)
		var gq := int(packed[gid])
		if gq <= 0:
			continue
		var gdef: Dictionary = ItemDB.get_item(gid)
		var gw := float(gdef.get("weight", 0.5)) * float(gq)
		var glbl := Label.new()
		glbl.text = "🎒 %s x%d (%.1fkg • %s)" % [str(gdef.get("name", gid)), gq, gw, tr("SCAV_GEAR_TAG")]
		glbl.add_theme_font_size_override("font_size", 10)
		glbl.add_theme_color_override("font_color", Color(0.74, 0.84, 0.94))
		_pack_list.add_child(glbl)

	var carried: Dictionary = exp.get("carried_loot", {})
	if carried.is_empty() and packed.is_empty():
		var el := Label.new()
		el.text = tr("STATION_NONE_YET")
		el.add_theme_font_size_override("font_size", 10)
		el.add_theme_color_override("font_color", Color(0.60, 0.62, 0.64))
		_pack_list.add_child(el)
	else:
		for cid_raw in carried.keys():
			var cid := str(cid_raw)
			var cq := int(carried[cid])
			if cq <= 0:
				continue
			var cdef: Dictionary = ItemDB.get_item(cid)
			var cw := float(cdef.get("weight", 0.5)) * float(cq)

			var crow := HBoxContainer.new()
			crow.add_theme_constant_override("separation", 6)
			_pack_list.add_child(crow)

			var clbl := Label.new()
			clbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			clbl.text = "%s x%d (%.1fkg)" % [str(cdef.get("name", cid)), cq, cw]
			clbl.add_theme_font_size_override("font_size", 10)
			clbl.add_theme_color_override("font_color", Color(0.86, 0.94, 0.80))
			crow.add_child(clbl)

			var drop_b := Button.new()
			drop_b.text = "-1"
			drop_b.custom_minimum_size = Vector2(36, 24)
			drop_b.add_theme_font_size_override("font_size", 10)
			drop_b.pressed.connect(func() -> void:
				leave_item_requested.emit(cid, 1)
			)
			crow.add_child(drop_b)


func _refresh_report_view() -> void:
	var r := _last_report
	var city_id := str(r.get("city_id", r.get("location_id", "")))
	var dist_id := str(r.get("district_id", r.get("area_id", "")))
	var cname: String = _city_mgr.get_city_name(city_id, _network) if _city_mgr != null else city_id
	var dname: String = _city_mgr.get_district_name(city_id, dist_id) if _city_mgr != null else dist_id

	_title_lbl.text = tr("EXP_REPORT_TITLE")
	_sub_lbl.text = "%s — %s" % [dname, cname]

	var rem_pct := float(r.get("district_remaining_pct", 0.0))
	var pct_tag := tr("DIST_CLEARED_TAG") if bool(r.get("district_cleared", false)) else ("%.0f%%" % rem_pct)
	_rep_hdr_lbl.text = "%s  •  %.1fh  •  %s: %d/%d  •  %s: %s" % [
		tr("EXP_OUT_" + str(r.get("outcome", "successful")).to_upper()),
		float(r.get("time_spent_hours", 0.5)),
		tr("SCAV_ZONES_SEARCHED_LBL"),
		int(r.get("rooms_searched", 0)),
		int(r.get("rooms_total", 1)),
		tr("CITY_LOOT_LEFT_LBL"),
		pct_tag,
	]

	var lines: Array[String] = []
	lines.append("— %s —" % tr("SCAV_RECEIPT_HDR"))
	var rec: Dictionary = r.get("recovered_items", {})
	if rec.is_empty():
		lines.append("  • %s" % tr("STATION_NONE_YET"))
	else:
		for iid in rec.keys():
			var q := int(rec[iid])
			var nm := ItemDB.get_localized_name(str(iid))
			var stock := int(_inv.get_train_qty(str(iid))) if _inv != null else q
			lines.append("  • %s: +%d  →  %s (%d)" % [nm, q, tr("INV_POOL_SHARED"), stock])

	var ret_g: Dictionary = r.get("returned_equipment", {})
	if not ret_g.is_empty():
		var gp: Array[String] = []
		for gid in ret_g.keys():
			gp.append("%s x%d" % [ItemDB.get_localized_name(str(gid)), int(ret_g[gid])])
		lines.append("%s: %s" % [tr("SCAV_GEAR_RETURNED"), ", ".join(gp)])

	var cons_g: Dictionary = r.get("consumed_equipment", {})
	if not cons_g.is_empty():
		var cp: Array[String] = []
		for cid in cons_g.keys():
			cp.append("%s x%d" % [ItemDB.get_localized_name(str(cid)), int(cons_g[cid])])
		lines.append("%s: %s" % [tr("SCAV_GEAR_CONSUMED"), ", ".join(cp)])

	var discs: Array = r.get("discoveries", [])
	if not discs.is_empty():
		lines.append("%s: %s" % [tr("EXP_REP_DISCOVERIES"), " | ".join(discs)])

	_rep_body_lbl.text = "\n".join(lines)
	_rep_ok_btn.text = tr("BTN_CONFIRM")


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.015, 0.018, 0.024, 0.88)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	add_child(margin)

	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.055, 0.060, 0.068, 0.98)
	st.border_color = Color(0.68, 0.58, 0.42, 0.90)
	st.set_border_width_all(1)
	st.border_width_left = 3
	st.set_corner_radius_all(3)
	st.set_content_margin_all(14)
	panel.add_theme_stylebox_override("panel", st)
	margin.add_child(panel)

	var root_v := VBoxContainer.new()
	root_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_v.add_theme_constant_override("separation", 6)
	panel.add_child(root_v)

	# Header
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	root_v.add_child(hdr)

	var hcol := VBoxContainer.new()
	hcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hcol.add_theme_constant_override("separation", 2)
	hdr.add_child(hcol)

	_title_lbl = Label.new()
	_title_lbl.add_theme_font_size_override("font_size", 17)
	_title_lbl.add_theme_color_override("font_color", Color(0.94, 0.86, 0.66))
	hcol.add_child(_title_lbl)

	_sub_lbl = Label.new()
	_sub_lbl.add_theme_font_size_override("font_size", 11)
	_sub_lbl.add_theme_color_override("font_color", Color(0.78, 0.84, 0.88))
	hcol.add_child(_sub_lbl)

	_inspect_train_btn = Button.new()
	_inspect_train_btn.custom_minimum_size = Vector2(150, 30)
	_inspect_train_btn.add_theme_font_size_override("font_size", 11)
	_inspect_train_btn.pressed.connect(func() -> void:
		visible = false
		minimize_to_train_requested.emit()
	)
	hdr.add_child(_inspect_train_btn)

	root_v.add_child(HSeparator.new())

	# --- EXPEDITION BOX ---
	_exp_box = VBoxContainer.new()
	_exp_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_exp_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_exp_box.add_theme_constant_override("separation", 6)
	root_v.add_child(_exp_box)

	_room_hdr_lbl = Label.new()
	_room_hdr_lbl.add_theme_font_size_override("font_size", 14)
	_room_hdr_lbl.add_theme_color_override("font_color", Color(0.96, 0.92, 0.80))
	_exp_box.add_child(_room_hdr_lbl)

	_room_desc_lbl = Label.new()
	_room_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_room_desc_lbl.add_theme_font_size_override("font_size", 11)
	_room_desc_lbl.add_theme_color_override("font_color", Color(0.82, 0.84, 0.84))
	_exp_box.add_child(_room_desc_lbl)

	_room_badges_lbl = Label.new()
	_room_badges_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_room_badges_lbl.add_theme_font_size_override("font_size", 10)
	_room_badges_lbl.add_theme_color_override("font_color", Color(0.95, 0.80, 0.48))
	_exp_box.add_child(_room_badges_lbl)

	# Meters Row (Noise | Backpack Weight)
	var meters := HBoxContainer.new()
	meters.add_theme_constant_override("separation", 14)
	_exp_box.add_child(meters)

	var ncol := VBoxContainer.new()
	ncol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ncol.add_theme_constant_override("separation", 2)
	meters.add_child(ncol)
	_noise_lbl = Label.new()
	_noise_lbl.add_theme_font_size_override("font_size", 10)
	ncol.add_child(_noise_lbl)
	_noise_bar = ProgressBar.new()
	_noise_bar.max_value = 100.0
	_noise_bar.show_percentage = false
	_noise_bar.custom_minimum_size = Vector2(0, 7)
	ncol.add_child(_noise_bar)

	var pcol := VBoxContainer.new()
	pcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pcol.add_theme_constant_override("separation", 2)
	meters.add_child(pcol)
	_pack_lbl = Label.new()
	_pack_lbl.add_theme_font_size_override("font_size", 10)
	_pack_lbl.add_theme_color_override("font_color", Color(0.82, 0.90, 0.78))
	pcol.add_child(_pack_lbl)
	_pack_bar = ProgressBar.new()
	_pack_bar.show_percentage = false
	_pack_bar.custom_minimum_size = Vector2(0, 7)
	pcol.add_child(_pack_bar)

	# Ambush Alert Box
	_ambush_panel = PanelContainer.new()
	_ambush_panel.visible = false
	var ast := StyleBoxFlat.new()
	ast.bg_color = Color(0.24, 0.06, 0.06, 0.96)
	ast.border_color = Color(0.96, 0.36, 0.28, 0.96)
	ast.set_border_width_all(2)
	ast.set_content_margin_all(8)
	_ambush_panel.add_theme_stylebox_override("panel", ast)
	_exp_box.add_child(_ambush_panel)

	var av := VBoxContainer.new()
	av.add_theme_constant_override("separation", 6)
	_ambush_panel.add_child(av)
	_ambush_lbl = Label.new()
	_ambush_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_ambush_lbl.add_theme_font_size_override("font_size", 11)
	_ambush_lbl.add_theme_color_override("font_color", Color(0.98, 0.88, 0.82))
	av.add_child(_ambush_lbl)

	var arow := HBoxContainer.new()
	arow.add_theme_constant_override("separation", 10)
	av.add_child(arow)
	_fight_btn = Button.new()
	_fight_btn.name = "AmbushFightButton"
	_fight_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_fight_btn.custom_minimum_size = Vector2(0, 32)
	_fight_btn.pressed.connect(func() -> void: ambush_choice_requested.emit("fight"))
	arow.add_child(_fight_btn)
	_flee_btn = Button.new()
	_flee_btn.name = "AmbushFleeButton"
	_flee_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_flee_btn.custom_minimum_size = Vector2(0, 32)
	_flee_btn.pressed.connect(func() -> void: ambush_choice_requested.emit("flee"))
	arow.add_child(_flee_btn)

	# Room Actions Row
	_actions_row = HBoxContainer.new()
	_actions_row.add_theme_constant_override("separation", 6)
	_exp_box.add_child(_actions_row)

	_quiet_btn = _mk_act_btn("SearchQuietButton", "search_quiet")
	_fast_pry_btn = _mk_act_btn("LootFastPryButton", "loot_fast_pry")
	_contacts_btn = _mk_act_btn("CheckContactsButton", "check_contacts")
	_medkit_btn = _mk_act_btn("UseFieldMedkitButton", "use_medkit")
	_next_room_btn = _mk_act_btn("NextRoomButton", "next_room")

	_retreat_btn = Button.new()
	_retreat_btn.name = "RetreatToTrainButton"
	_retreat_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_retreat_btn.custom_minimum_size = Vector2(0, 34)
	_retreat_btn.add_theme_font_size_override("font_size", 10)
	_retreat_btn.modulate = Color(1.0, 0.84, 0.62)
	_retreat_btn.pressed.connect(func() -> void: retreat_requested.emit())
	_actions_row.add_child(_retreat_btn)

	# Split Ground Loot vs Backpack Columns
	var cols := HBoxContainer.new()
	cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 10)
	_exp_box.add_child(cols)

	# Left: Found in Room
	var gbox := PanelContainer.new()
	gbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var gst := StyleBoxFlat.new()
	gst.bg_color = Color(0.075, 0.080, 0.088, 0.95)
	gst.border_color = Color(0.42, 0.40, 0.36, 0.70)
	gst.set_border_width_all(1)
	gst.set_content_margin_all(8)
	gbox.add_theme_stylebox_override("panel", gst)
	cols.add_child(gbox)

	var gv := VBoxContainer.new()
	gv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gv.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gv.add_theme_constant_override("separation", 4)
	gbox.add_child(gv)

	var ghdr := HBoxContainer.new()
	gv.add_child(ghdr)
	_ground_hdr_lbl = Label.new()
	_ground_hdr_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ground_hdr_lbl.add_theme_font_size_override("font_size", 11)
	_ground_hdr_lbl.add_theme_color_override("font_color", Color(0.92, 0.84, 0.62))
	ghdr.add_child(_ground_hdr_lbl)

	_take_all_btn = Button.new()
	_take_all_btn.custom_minimum_size = Vector2(96, 24)
	_take_all_btn.add_theme_font_size_override("font_size", 10)
	_take_all_btn.pressed.connect(func() -> void: take_all_requested.emit())
	ghdr.add_child(_take_all_btn)

	var gscr := ScrollContainer.new()
	gscr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gscr.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gv.add_child(gscr)
	_ground_list = VBoxContainer.new()
	_ground_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ground_list.add_theme_constant_override("separation", 3)
	gscr.add_child(_ground_list)

	# Right: In Backpack
	var pbox := PanelContainer.new()
	pbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pbox.add_theme_stylebox_override("panel", gst)
	cols.add_child(pbox)

	var pv := VBoxContainer.new()
	pv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pv.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pv.add_theme_constant_override("separation", 4)
	pbox.add_child(pv)

	_pack_hdr_lbl = Label.new()
	_pack_hdr_lbl.add_theme_font_size_override("font_size", 11)
	_pack_hdr_lbl.add_theme_color_override("font_color", Color(0.78, 0.90, 0.78))
	pv.add_child(_pack_hdr_lbl)

	var pscr := ScrollContainer.new()
	pscr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pscr.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pv.add_child(pscr)
	_pack_list = VBoxContainer.new()
	_pack_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pack_list.add_theme_constant_override("separation", 3)
	pscr.add_child(_pack_list)

	_log_lbl = Label.new()
	_log_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_log_lbl.add_theme_font_size_override("font_size", 10)
	_log_lbl.add_theme_color_override("font_color", Color(0.76, 0.78, 0.82))
	_exp_box.add_child(_log_lbl)

	# --- REPORT BOX ---
	_report_box = VBoxContainer.new()
	_report_box.visible = false
	_report_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_report_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_report_box.add_theme_constant_override("separation", 10)
	root_v.add_child(_report_box)

	_rep_hdr_lbl = Label.new()
	_rep_hdr_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_rep_hdr_lbl.add_theme_font_size_override("font_size", 13)
	_rep_hdr_lbl.add_theme_color_override("font_color", Color(0.94, 0.80, 0.48))
	_report_box.add_child(_rep_hdr_lbl)

	var rscr := ScrollContainer.new()
	rscr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rscr.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_report_box.add_child(rscr)

	_rep_body_lbl = Label.new()
	_rep_body_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rep_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_rep_body_lbl.add_theme_font_size_override("font_size", 12)
	_rep_body_lbl.add_theme_color_override("font_color", Color(0.86, 0.88, 0.86))
	rscr.add_child(_rep_body_lbl)

	_rep_ok_btn = Button.new()
	_rep_ok_btn.name = "ExpeditionReportConfirmButton"
	_rep_ok_btn.custom_minimum_size = Vector2(0, 38)
	_rep_ok_btn.pressed.connect(func() -> void:
		visible = false
		report_closed.emit()
	)
	_report_box.add_child(_rep_ok_btn)


func _mk_act_btn(btn_name: String, action_id: String) -> Button:
	var b := Button.new()
	b.name = btn_name
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(0, 34)
	b.add_theme_font_size_override("font_size", 10)
	b.pressed.connect(func() -> void: room_action_requested.emit(action_id))
	_actions_row.add_child(b)
	return b
