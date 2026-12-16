extends Control

# V0.6.1 24/7 City Districts, TWOM Backpack Loadout & City Departure Gate Panel.
# Accessible at ANY hour (00:00–23:59) whenever the 8-unit train base is parked at a City.

signal district_expedition_requested(city_id: String, district_id: String, gear_counts: Dictionary, team_ids: Array)
signal resume_expedition_requested
signal depart_next_city_requested(target_city_id: String)
signal open_railway_map_requested
signal open_trading_requested
signal clear_blocker_requested(city_id: String)
signal wait_hour_requested
signal closed

const ItemDB := preload("res://data/item_database.gd")
const ScavMgrScript := preload("res://systems/scavenging_manager.gd")

const CAT_BADGE_KEYS: Dictionary = {
	"gas_station": "DIST_CAT_GAS",
	"hospital": "DIST_CAT_HOSP",
	"apartments": "DIST_CAT_APT",
	"supermarket": "DIST_CAT_MARKET",
	"mechanic_yard": "DIST_CAT_MECH",
	"police_checkpoint": "DIST_CAT_POLICE",
}

const CAT_ACCENT_COLORS: Dictionary = {
	"gas_station": Color(0.95, 0.72, 0.34),
	"hospital": Color(0.92, 0.44, 0.44),
	"apartments": Color(0.68, 0.84, 0.72),
	"supermarket": Color(0.72, 0.88, 0.58),
	"mechanic_yard": Color(0.64, 0.78, 0.94),
	"police_checkpoint": Color(0.92, 0.54, 0.36),
}

const RES_TAG_TR: Dictionary = {
	"fuel": "DIST_RES_FUEL",
	"meds": "DIST_RES_MEDS",
	"food": "DIST_RES_FOOD",
	"water": "DIST_RES_WATER",
	"parts": "DIST_RES_PARTS",
	"elec": "DIST_RES_ELEC",
	"scrap": "DIST_RES_SCRAP",
	"weapons": "DIST_RES_WEAPONS",
}

var _city_mgr: Node
var _network: Node
var _loco: Node
var _inv: Node
var _scav_mgr: Node
var _day_night: Node
var _party_mgr: Node
var _trading_mgr: Node

var _city_id: String = ""
var _selected_district_id: String = ""
var _selected_team_ids: Array[String] = []
var _gear_counts: Dictionary = {}  # item_id -> int

# Header widgets
var _title_lbl: Label
var _tod_lbl: Label
var _wait_btn: Button
var _trade_btn: Button
var _map_btn: Button
var _close_btn: Button

# Left column (District cards)
var _districts_hdr_lbl: Label
var _districts_list: VBoxContainer

# Right column (Briefing + Team + TWOM Loadout + Departure Gate)
var _dist_title_lbl: Label
var _dist_desc_lbl: Label
var _dist_tags_lbl: Label
var _team_row: HBoxContainer
var _weight_lbl: Label
var _weight_bar: ProgressBar
var _gear_list: VBoxContainer
var _err_lbl: Label
var _launch_btn: Button

# Departure Gate Box
var _dep_hdr_lbl: Label
var _dep_checks_lbl: Label
var _clear_blocker_btn: Button
var _depart_city_btn: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build_ui()


func open_city_map(
	city_mgr: Node,
	network: Node,
	loco: Node,
	inv: Node,
	scav_mgr: Node,
	day_night: Node,
	party_mgr: Node,
	trading_mgr: Node = null
) -> void:
	_city_mgr = city_mgr
	_network = network
	_loco = loco
	_inv = inv
	_scav_mgr = scav_mgr
	_day_night = day_night
	_party_mgr = party_mgr
	_trading_mgr = trading_mgr

	_city_id = str(_network.current_location_id) if _network != null else "starting_siding"
	_gear_counts.clear()
	_selected_team_ids.clear()
	if _party_mgr != null:
		var sel: Node = _party_mgr.get_selected_survivor()
		if sel != null and not sel.is_away() and not sel.is_dead:
			_selected_team_ids.append(str(sel.profile.id))
		else:
			var onb: Array = _party_mgr.get_onboard_living_survivors()
			if not onb.is_empty():
				_selected_team_ids.append(str(onb[0].profile.id))

	if _city_mgr != null:
		var dists: Array[Dictionary] = _city_mgr.get_city_districts(_city_id)
		var keep_sel := false
		for d in dists:
			if str(d["id"]) == _selected_district_id:
				keep_sel = true
				break
		if not keep_sel:
			_selected_district_id = ""
			for d in dists:
				if not bool(d.get("is_cleared", false)):
					_selected_district_id = str(d["id"])
					break
			if _selected_district_id == "" and not dists.is_empty():
				_selected_district_id = str(dists[0]["id"])

	# Smart default flashlight suggestion at night if available
	if _day_night != null and not ScavMgrScript.is_daytime_hour(float(_day_night.current_hour)):
		if _inv != null and int(_inv.get_total_qty("flashlight")) > 0:
			_gear_counts["flashlight"] = 1

	refresh_ui()
	visible = true


func close_panel() -> void:
	visible = false
	closed.emit()


func refresh_ui() -> void:
	if _city_mgr == null or _network == null:
		return
	_city_id = str(_network.current_location_id)
	var counts: Dictionary = _city_mgr.get_districts_cleared_counts(_city_id)
	var cname: String = _city_mgr.get_city_name(_city_id, _network)
	var clk: String = str(_day_night.get_formatted_clock()) if _day_night != null else "06:30"
	var cur_h: float = float(_day_night.current_hour) if _day_night != null else 6.5
	var has_flash := int(_gear_counts.get("flashlight", 0)) > 0
	var sel_dist: Dictionary = _city_mgr.get_district(_city_id, _selected_district_id)
	var tod: Dictionary = ScavMgrScript.get_time_of_day_modifiers(cur_h, bool(sel_dist.get("dark_interior", false)), has_flash)

	_title_lbl.text = "%s — %s (%s: %d/%d)" % [
		tr("CITY_PANEL_TITLE"),
		cname,
		tr("CITY_CLEARED_COUNT_LBL"),
		int(counts["cleared"]),
		int(counts["total"]),
	]
	_tod_lbl.text = "🕒 %s  •  %s" % [clk, tr(str(tod["tr_summary_key"]))]
	_tod_lbl.add_theme_color_override(
		"font_color",
		Color(0.68, 0.84, 0.96) if bool(tod["is_night"]) else Color(0.94, 0.84, 0.56)
	)

	_wait_btn.text = tr("STATION_ACT_WAIT")
	_wait_btn.disabled = (_scav_mgr != null and _scav_mgr.is_expedition_active())
	_map_btn.text = tr("HUD_RAILWAY_MAP")
	_close_btn.text = tr("BTN_CLOSE")

	var cur_d := int(_day_night.current_day) if _day_night != null else 1
	var has_trader: bool = (_trading_mgr != null and _trading_mgr.has_trader_at(_city_id, cur_d, _network))
	if has_trader:
		_trade_btn.text = "⚖ %s" % _trading_mgr.get_trader_display_name(_city_id)
		_trade_btn.disabled = false
	else:
		_trade_btn.text = tr("CITY_NO_TRADER_SHORT")
		_trade_btn.disabled = true

	_districts_hdr_lbl.text = tr("CITY_DISTRICTS_HDR") % [int(counts["cleared"]), int(counts["total"])]
	_rebuild_district_cards()
	_refresh_loadout_inspector(sel_dist)
	_refresh_departure_gate_box()


func _rebuild_district_cards() -> void:
	for c in _districts_list.get_children():
		_districts_list.remove_child(c)
		c.free()

	var dists: Array[Dictionary] = _city_mgr.get_city_districts(_city_id)
	for d in dists:
		var did := str(d["id"])
		var is_sel := (did == _selected_district_id)
		var cleared := bool(d.get("is_cleared", false))
		var rem_pct := float(d.get("loot_remaining_pct", 100.0))
		var cat := str(d.get("category", "apartments"))

		var card := PanelContainer.new()
		var cst := StyleBoxFlat.new()
		cst.bg_color = Color(0.12, 0.13, 0.14, 0.96) if is_sel else Color(0.075, 0.080, 0.088, 0.94)
		var accent: Color = CAT_ACCENT_COLORS.get(cat, Color(0.75, 0.72, 0.64))
		cst.border_color = Color(0.96, 0.86, 0.56, 0.96) if is_sel else Color(accent.r, accent.g, accent.b, 0.45)
		cst.set_border_width_all(1)
		cst.border_width_left = 4
		cst.set_corner_radius_all(3)
		cst.set_content_margin_all(8)
		card.add_theme_stylebox_override("panel", cst)
		_districts_list.add_child(card)

		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 4)
		card.add_child(vb)

		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 6)
		vb.add_child(top)

		var badge_lbl := Label.new()
		badge_lbl.text = "[%s]" % tr(str(CAT_BADGE_KEYS.get(cat, "DIST_CAT_APT")))
		badge_lbl.add_theme_font_size_override("font_size", 10)
		badge_lbl.add_theme_color_override("font_color", accent)
		top.add_child(badge_lbl)

		var name_btn := Button.new()
		name_btn.flat = true
		name_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		name_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_btn.text = str(d.get("name", did))
		name_btn.add_theme_font_size_override("font_size", 12)
		name_btn.add_theme_color_override("font_color", Color(0.96, 0.94, 0.86) if not cleared else Color(0.62, 0.78, 0.64))
		name_btn.pressed.connect(func() -> void:
			_selected_district_id = did
			refresh_ui()
		)
		top.add_child(name_btn)

		var pct_lbl := Label.new()
		pct_lbl.text = tr("DIST_CLEARED_TAG") if cleared else ("%.0f%%" % rem_pct)
		pct_lbl.add_theme_font_size_override("font_size", 11)
		pct_lbl.add_theme_color_override("font_color", Color(0.52, 0.92, 0.58) if cleared else Color(0.92, 0.84, 0.62))
		top.add_child(pct_lbl)

		var bar := ProgressBar.new()
		bar.max_value = 100.0
		bar.value = rem_pct
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0, 6)
		vb.add_child(bar)

		var rtags: Array[String] = []
		for rt in d.get("resource_tags", []):
			rtags.append(tr(str(RES_TAG_TR.get(str(rt), "DIST_RES_SCRAP"))))
		var dng_lvl := str(d.get("danger_level", "medium")).to_upper()
		var dng_txt := tr("DIST_DANGER_" + dng_lvl)
		var locks := int(d.get("locked_containers", 0))
		var dark := bool(d.get("dark_interior", false))
		var key_d: bool = bool(d.get("clears_city_blocker", false)) and not bool(_city_mgr.is_city_blocker_cleared(_city_id))

		var meta_parts: Array[String] = [
			", ".join(rtags),
			"%s (🧟 %.0f%%)" % [dng_txt, float(d.get("zombie_presence", 30.0))],
		]
		if locks > 0:
			meta_parts.append("🔒x%d" % locks)
		if dark:
			meta_parts.append("🔦")
		if key_d:
			meta_parts.append("🗝 " + tr("DIST_TAG_BLOCKER_KEY"))

		var meta_btn := Button.new()
		meta_btn.flat = true
		meta_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		meta_btn.text = " • ".join(meta_parts)
		meta_btn.add_theme_font_size_override("font_size", 10)
		meta_btn.add_theme_color_override("font_color", Color(0.76, 0.78, 0.80))
		meta_btn.pressed.connect(func() -> void:
			_selected_district_id = did
			refresh_ui()
		)
		vb.add_child(meta_btn)


func _refresh_loadout_inspector(dist: Dictionary) -> void:
	if dist.is_empty():
		_dist_title_lbl.text = ""
		_dist_desc_lbl.text = ""
		_launch_btn.disabled = true
		return

	_dist_title_lbl.text = "%s (%d %s)" % [
		str(dist.get("name", "")),
		int(dist.get("rooms_count", 4)),
		tr("SCAV_ZONES_WORD"),
	]
	_dist_desc_lbl.text = str(dist.get("description", ""))

	var hazard_notes: Array[String] = []
	var locks := int(dist.get("locked_containers", 0))
	if locks > 0:
		hazard_notes.append(tr("DIST_LOCK_HINT_FMT") % locks)
	if bool(dist.get("dark_interior", false)):
		hazard_notes.append(tr("DIST_DARK_HINT"))
	if bool(dist.get("has_fuel_pump", false)):
		hazard_notes.append(tr("DIST_PUMP_HINT"))
	if bool(dist.get("clears_city_blocker", false)) and not _city_mgr.is_city_blocker_cleared(_city_id):
		hazard_notes.append("🗝 " + tr("DIST_BLOCKER_KEY_HINT"))
	_dist_tags_lbl.text = "  •  ".join(hazard_notes)
	_dist_tags_lbl.visible = not hazard_notes.is_empty()

	# Rebuild 1–2 Survivor Team Row
	for c in _team_row.get_children():
		_team_row.remove_child(c)
		c.free()

	var onboard: Array = _party_mgr.get_onboard_living_survivors() if _party_mgr != null else []
	# Ensure selected team only references onboard living crew
	var clean_team: Array[String] = []
	for tid in _selected_team_ids:
		for ms in onboard:
			if str(ms.profile.id) == tid:
				clean_team.append(tid)
				break
	if clean_team.is_empty() and not onboard.is_empty():
		clean_team.append(str(onboard[0].profile.id))
	_selected_team_ids = clean_team

	var team_lbl := Label.new()
	team_lbl.text = tr("CITY_LOADOUT_TEAM_LBL")
	team_lbl.add_theme_font_size_override("font_size", 11)
	team_lbl.add_theme_color_override("font_color", Color(0.88, 0.82, 0.66))
	_team_row.add_child(team_lbl)

	for ms in onboard:
		var mpid := str(ms.profile.id)
		var in_team := _selected_team_ids.has(mpid)
		var tb := Button.new()
		tb.text = ("%s " % ("✓" if in_team else "+")) + "%s (%.0fkg • HP %.0f%%)" % [
			str(ms.profile.short_name),
			float(ms.profile.carrying_capacity_kg),
			float(ms.health),
		]
		tb.custom_minimum_size = Vector2(0, 28)
		tb.add_theme_font_size_override("font_size", 10)
		tb.modulate = Color(1.0, 0.90, 0.58) if in_team else Color(0.78, 0.80, 0.84)
		tb.pressed.connect(func() -> void:
			if _selected_team_ids.has(mpid):
				if _selected_team_ids.size() > 1:
					_selected_team_ids.erase(mpid)
			elif _selected_team_ids.size() < 2:
				_selected_team_ids.append(mpid)
			else:
				_selected_team_ids[1] = mpid
			refresh_ui()
		)
		_team_row.add_child(tb)

	var lead: Node = _party_mgr.get_survivor(_selected_team_ids[0]) if (_party_mgr != null and not _selected_team_ids.is_empty()) else null
	var partner: Node = _party_mgr.get_survivor(_selected_team_ids[1]) if (_party_mgr != null and _selected_team_ids.size() >= 2) else null

	# Clamp packed gear counts to actual inventory
	for gid in _gear_counts.keys():
		var have_q: int = _inv.get_total_qty(str(gid)) if _inv != null else 0
		if int(_gear_counts[gid]) > have_q:
			_gear_counts[gid] = have_q
		if int(_gear_counts[gid]) <= 0:
			_gear_counts.erase(gid)

	var cap: Dictionary = ScavMgrScript.calculate_loadout_capacity(lead, partner, _gear_counts)
	var gear_kg := float(cap["gear_weight_kg"])
	var max_kg := float(cap["max_capacity_kg"])
	var free_kg := float(cap["free_loot_capacity_kg"])

	_weight_lbl.text = tr("CITY_LOADOUT_WEIGHT_FMT") % [gear_kg, max_kg, free_kg]
	_weight_lbl.add_theme_color_override(
		"font_color",
		Color(0.96, 0.48, 0.38) if not bool(cap["within_limit"]) else Color(0.82, 0.90, 0.78)
	)
	_weight_bar.max_value = maxf(1.0, max_kg)
	_weight_bar.value = minf(max_kg, gear_kg)

	# Rebuild TWOM Backpack Gear Packer list
	for c in _gear_list.get_children():
		_gear_list.remove_child(c)
		c.free()

	for gid in ScavMgrScript.LOADOUT_GEAR_ORDER:
		var have: int = _inv.get_total_qty(gid) if _inv != null else 0
		var packed_q := int(_gear_counts.get(gid, 0))
		var def: Dictionary = ItemDB.get_item(gid)
		var unit_w := float(def.get("weight", 0.5))

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		_gear_list.add_child(row)

		var ilbl := Label.new()
		ilbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var bonus_tag := " (+6kg)" if gid == "backpack" else ""
		ilbl.text = "%s%s (%.1fkg)  [%s: %d]" % [
			str(def.get("name", gid)),
			bonus_tag,
			unit_w,
			tr("CITY_STOCK_SHORT"),
			have,
		]
		ilbl.add_theme_font_size_override("font_size", 10)
		ilbl.add_theme_color_override(
			"font_color",
			Color(0.96, 0.90, 0.68) if packed_q > 0 else (Color(0.82, 0.84, 0.86) if have > 0 else Color(0.46, 0.48, 0.50))
		)
		row.add_child(ilbl)

		var minus_b := Button.new()
		minus_b.text = "-"
		minus_b.custom_minimum_size = Vector2(26, 24)
		minus_b.disabled = (packed_q <= 0)
		minus_b.pressed.connect(func() -> void:
			var nq := maxi(0, int(_gear_counts.get(gid, 0)) - 1)
			if nq <= 0:
				_gear_counts.erase(gid)
			else:
				_gear_counts[gid] = nq
			refresh_ui()
		)
		row.add_child(minus_b)

		var qlbl := Label.new()
		qlbl.custom_minimum_size = Vector2(24, 0)
		qlbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		qlbl.text = str(packed_q)
		qlbl.add_theme_font_size_override("font_size", 11)
		row.add_child(qlbl)

		var max_per_gear := 1 if gid in ["backpack", "flashlight", "crowbar", "railway_wrench", "mechanical_tools"] else 3
		var test_counts := _gear_counts.duplicate()
		test_counts[gid] = packed_q + 1
		var next_cap := ScavMgrScript.calculate_loadout_capacity(lead, partner, test_counts)
		var can_add := (packed_q < mini(have, max_per_gear)) and bool(next_cap["within_limit"])

		var plus_b := Button.new()
		plus_b.text = "+"
		plus_b.custom_minimum_size = Vector2(26, 24)
		plus_b.disabled = not can_add
		plus_b.pressed.connect(func() -> void:
			_gear_counts[gid] = int(_gear_counts.get(gid, 0)) + 1
			refresh_ui()
		)
		row.add_child(plus_b)

	if _scav_mgr != null and _scav_mgr.is_expedition_active():
		_err_lbl.visible = false
		_launch_btn.text = tr("CITY_RESUME_EXP_BTN")
		_launch_btn.disabled = false
	else:
		var check: Dictionary = _scav_mgr.can_start_district_expedition(
			_city_id, _selected_district_id, _gear_counts, _city_mgr, _loco, _inv, lead, partner
		) if _scav_mgr != null else {"ok": false, "reason": ""}
		_err_lbl.visible = not bool(check.get("ok", false))
		_err_lbl.text = str(check.get("reason", ""))
		_launch_btn.text = tr("CITY_LAUNCH_EXP_BTN")
		_launch_btn.disabled = not bool(check.get("ok", false))


func _refresh_departure_gate_box() -> void:
	var lead: Node = _party_mgr.get_selected_survivor() if _party_mgr != null else null
	var mech_sk := int(lead.profile.skill_mechanics) if (lead != null and lead.profile != null) else 50
	var gate: Dictionary = _city_mgr.get_hud_departure_readiness(_city_id, _network, _loco, _inv, _scav_mgr, mech_sk)
	var dest_id := str(gate.get("target_city_id", ""))
	var dest_name: String = str(_city_mgr.get_city_name(dest_id, _network)) if dest_id != "" else tr("CITY_SELECT_DEST_HINT")

	_dep_hdr_lbl.text = "%s → %s" % [tr("CITY_DEP_GATE_HDR"), dest_name]

	var fuel_mark := "✓" if bool(gate["fuel_ok"]) else "✗"
	var eng_mark := "✓" if bool(gate["engine_ok"]) else "✗"
	var blk_mark := "✓" if bool(gate["blocker_ok"]) else "✗"
	var cans_note := (" (+%d %s)" % [int(gate["jerrycans_in_storage"]), tr("CITY_JERRYCANS_SHORT")]) if int(gate["jerrycans_in_storage"]) > 0 else ""

	var blk_txt := tr("CITY_BLOCKER_CLEAR_TXT") if bool(gate["blocker_ok"]) else str(gate["blocker_name"])
	_dep_checks_lbl.text = (
		"%s %s: %.0f / %.0f L%s\n" % [fuel_mark, tr("CITY_GATE_FUEL"), float(gate["current_fuel_l"]), float(gate["required_fuel_l"]), cans_note]
		+ "%s %s: %.0f%% (>= 40%%)\n" % [eng_mark, tr("CITY_GATE_ENGINE"), float(gate["engine_condition"])]
		+ "%s %s: %s" % [blk_mark, tr("CITY_GATE_BLOCKER"), blk_txt]
	)

	var b_info: Dictionary = _city_mgr.get_city_blocker_info(_city_id)
	_clear_blocker_btn.visible = bool(b_info.get("has_blocker", false)) and not bool(b_info.get("cleared", true))
	if _clear_blocker_btn.visible:
		var cost: Dictionary = b_info.get("clear_cost", {})
		var cparts: Array[String] = []
		for cid in cost.keys():
			cparts.append("%s x%d" % [ItemDB.get_localized_name(str(cid)), int(cost[cid])])
		_clear_blocker_btn.text = "%s (%s)" % [tr("CITY_CLEAR_BLOCKER_BTN"), ", ".join(cparts)]

	var has_explicit_dest := (_loco != null and str(_loco.selected_destination_id) != "")
	if not has_explicit_dest and dest_id != "":
		_depart_city_btn.text = tr("CITY_DEPART_TO_FMT") % dest_name
	elif has_explicit_dest:
		_depart_city_btn.text = tr("CITY_DEPART_TO_FMT") % dest_name
	else:
		_depart_city_btn.text = tr("CITY_CHOOSE_NEXT_CITY_BTN")
	_depart_city_btn.disabled = (_scav_mgr != null and _scav_mgr.is_expedition_active())


func _on_launch_pressed() -> void:
	if _scav_mgr != null and _scav_mgr.is_expedition_active():
		visible = false
		resume_expedition_requested.emit()
		return
	visible = false
	district_expedition_requested.emit(_city_id, _selected_district_id, _gear_counts.duplicate(), _selected_team_ids.duplicate())


func _on_depart_city_pressed() -> void:
	var lead: Node = _party_mgr.get_selected_survivor() if _party_mgr != null else null
	var mech_sk := int(lead.profile.skill_mechanics) if (lead != null and lead.profile != null) else 50
	var gate: Dictionary = _city_mgr.get_hud_departure_readiness(_city_id, _network, _loco, _inv, _scav_mgr, mech_sk)
	var dest_id := str(gate.get("target_city_id", ""))
	if dest_id == "":
		visible = false
		open_railway_map_requested.emit()
		return
	depart_next_city_requested.emit(dest_id)


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.02, 0.024, 0.03, 0.86)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	add_child(margin)

	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.055, 0.058, 0.066, 0.98)
	st.border_color = Color(0.66, 0.58, 0.44, 0.88)
	st.set_border_width_all(1)
	st.border_width_left = 3
	st.set_corner_radius_all(3)
	st.set_content_margin_all(14)
	panel.add_theme_stylebox_override("panel", st)
	margin.add_child(panel)

	var root_v := VBoxContainer.new()
	root_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_v.add_theme_constant_override("separation", 7)
	panel.add_child(root_v)

	# Header
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 8)
	root_v.add_child(hdr)

	var htitles := VBoxContainer.new()
	htitles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	htitles.add_theme_constant_override("separation", 2)
	hdr.add_child(htitles)

	_title_lbl = Label.new()
	_title_lbl.add_theme_font_size_override("font_size", 17)
	_title_lbl.add_theme_color_override("font_color", Color(0.94, 0.86, 0.68))
	htitles.add_child(_title_lbl)

	_tod_lbl = Label.new()
	_tod_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tod_lbl.add_theme_font_size_override("font_size", 11)
	htitles.add_child(_tod_lbl)

	_wait_btn = Button.new()
	_wait_btn.custom_minimum_size = Vector2(105, 30)
	_wait_btn.add_theme_font_size_override("font_size", 11)
	_wait_btn.pressed.connect(func() -> void:
		wait_hour_requested.emit()
		refresh_ui()
	)
	hdr.add_child(_wait_btn)

	_trade_btn = Button.new()
	_trade_btn.custom_minimum_size = Vector2(145, 30)
	_trade_btn.add_theme_font_size_override("font_size", 11)
	_trade_btn.pressed.connect(func() -> void:
		visible = false
		open_trading_requested.emit()
	)
	hdr.add_child(_trade_btn)

	_map_btn = Button.new()
	_map_btn.custom_minimum_size = Vector2(125, 30)
	_map_btn.add_theme_font_size_override("font_size", 11)
	_map_btn.pressed.connect(func() -> void:
		visible = false
		open_railway_map_requested.emit()
	)
	hdr.add_child(_map_btn)

	_close_btn = Button.new()
	_close_btn.custom_minimum_size = Vector2(74, 30)
	_close_btn.add_theme_font_size_override("font_size", 11)
	_close_btn.pressed.connect(close_panel)
	hdr.add_child(_close_btn)

	root_v.add_child(HSeparator.new())

	# 2-Column Body
	var body := HBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	root_v.add_child(body)

	# LEFT: Districts Column
	var left_col := VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_col.size_flags_stretch_ratio = 1.05
	left_col.add_theme_constant_override("separation", 6)
	body.add_child(left_col)

	_districts_hdr_lbl = Label.new()
	_districts_hdr_lbl.add_theme_font_size_override("font_size", 12)
	_districts_hdr_lbl.add_theme_color_override("font_color", Color(0.88, 0.80, 0.62))
	left_col.add_child(_districts_hdr_lbl)

	var dscroll := ScrollContainer.new()
	dscroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dscroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_col.add_child(dscroll)

	_districts_list = VBoxContainer.new()
	_districts_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_districts_list.add_theme_constant_override("separation", 6)
	dscroll.add_child(_districts_list)

	# RIGHT: Loadout Preparation + City Departure Gate
	var right_col := VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_col.size_flags_stretch_ratio = 1.15
	right_col.add_theme_constant_override("separation", 6)
	body.add_child(right_col)

	var load_panel := PanelContainer.new()
	load_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	load_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var lst := StyleBoxFlat.new()
	lst.bg_color = Color(0.075, 0.080, 0.088, 0.96)
	lst.border_color = Color(0.45, 0.42, 0.36, 0.72)
	lst.set_border_width_all(1)
	lst.set_content_margin_all(10)
	load_panel.add_theme_stylebox_override("panel", lst)
	right_col.add_child(load_panel)

	var lv := VBoxContainer.new()
	lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lv.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lv.add_theme_constant_override("separation", 5)
	load_panel.add_child(lv)

	_dist_title_lbl = Label.new()
	_dist_title_lbl.add_theme_font_size_override("font_size", 14)
	_dist_title_lbl.add_theme_color_override("font_color", Color(0.96, 0.90, 0.76))
	lv.add_child(_dist_title_lbl)

	_dist_desc_lbl = Label.new()
	_dist_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dist_desc_lbl.add_theme_font_size_override("font_size", 10)
	_dist_desc_lbl.add_theme_color_override("font_color", Color(0.80, 0.82, 0.82))
	lv.add_child(_dist_desc_lbl)

	_dist_tags_lbl = Label.new()
	_dist_tags_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dist_tags_lbl.add_theme_font_size_override("font_size", 10)
	_dist_tags_lbl.add_theme_color_override("font_color", Color(0.92, 0.78, 0.48))
	lv.add_child(_dist_tags_lbl)

	_team_row = HBoxContainer.new()
	_team_row.add_theme_constant_override("separation", 6)
	lv.add_child(_team_row)

	_weight_lbl = Label.new()
	_weight_lbl.add_theme_font_size_override("font_size", 11)
	lv.add_child(_weight_lbl)

	_weight_bar = ProgressBar.new()
	_weight_bar.show_percentage = false
	_weight_bar.custom_minimum_size = Vector2(0, 7)
	lv.add_child(_weight_bar)

	var gscroll := ScrollContainer.new()
	gscroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gscroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lv.add_child(gscroll)

	_gear_list = VBoxContainer.new()
	_gear_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_gear_list.add_theme_constant_override("separation", 3)
	gscroll.add_child(_gear_list)

	_err_lbl = Label.new()
	_err_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_err_lbl.visible = false
	_err_lbl.add_theme_font_size_override("font_size", 10)
	_err_lbl.add_theme_color_override("font_color", Color(0.96, 0.50, 0.40))
	lv.add_child(_err_lbl)

	_launch_btn = Button.new()
	_launch_btn.name = "LaunchDistrictExpeditionButton"
	_launch_btn.custom_minimum_size = Vector2(0, 36)
	_launch_btn.modulate = Color(1.0, 0.92, 0.68)
	_launch_btn.pressed.connect(_on_launch_pressed)
	lv.add_child(_launch_btn)

	# Bottom Departure Gate Box
	var dep_box := PanelContainer.new()
	var dst := StyleBoxFlat.new()
	dst.bg_color = Color(0.075, 0.095, 0.085, 0.96)
	dst.border_color = Color(0.54, 0.66, 0.52, 0.80)
	dst.set_border_width_all(1)
	dst.border_width_left = 3
	dst.set_content_margin_all(8)
	dep_box.add_theme_stylebox_override("panel", dst)
	right_col.add_child(dep_box)

	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 4)
	dep_box.add_child(dv)

	_dep_hdr_lbl = Label.new()
	_dep_hdr_lbl.add_theme_font_size_override("font_size", 12)
	_dep_hdr_lbl.add_theme_color_override("font_color", Color(0.92, 0.86, 0.64))
	dv.add_child(_dep_hdr_lbl)

	_dep_checks_lbl = Label.new()
	_dep_checks_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dep_checks_lbl.add_theme_font_size_override("font_size", 10)
	_dep_checks_lbl.add_theme_color_override("font_color", Color(0.84, 0.88, 0.84))
	dv.add_child(_dep_checks_lbl)

	var dbtns := HBoxContainer.new()
	dbtns.add_theme_constant_override("separation", 8)
	dv.add_child(dbtns)

	_clear_blocker_btn = Button.new()
	_clear_blocker_btn.name = "ClearCityBlockerButton"
	_clear_blocker_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_clear_blocker_btn.custom_minimum_size = Vector2(0, 32)
	_clear_blocker_btn.add_theme_font_size_override("font_size", 10)
	_clear_blocker_btn.pressed.connect(func() -> void:
		clear_blocker_requested.emit(_city_id)
		refresh_ui()
	)
	dbtns.add_child(_clear_blocker_btn)

	_depart_city_btn = Button.new()
	_depart_city_btn.name = "DepartNextCityButton"
	_depart_city_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_depart_city_btn.custom_minimum_size = Vector2(0, 32)
	_depart_city_btn.add_theme_font_size_override("font_size", 11)
	_depart_city_btn.pressed.connect(_on_depart_city_pressed)
	dbtns.add_child(_depart_city_btn)
