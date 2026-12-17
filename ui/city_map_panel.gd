extends Control

# V0.8.6 Screen B — Tactical City Map & 2-Column Visual Backpack Loadout Panel (58% / 42% Split Layout).
# Accessible 24/7 whenever the 8-unit train base is parked at a City:
# - Left 58%: Weathered dark-steel framed `city_tactical_map.png` (with procedural railway map fallback),
#   6 clickable Location Pin Cards anchored to map pin dots, drawn category icons, clearance bars,
#   color-coded danger badges (Thấp / Vừa / Cao), glowing warm-amber active border, pulsing pin ring,
#   and horizontal connector line toward the right panel.
# - Right 42%: Live cropped preview thumbnail from `res://assets/scavenge_art/<location_id>/backdrop.png`,
#   bold title & description, danger/crew/darkness pills, loot icon tags, bold `BA LÔ DÃ CHIẾN` amber bar,
#   2-Column Tactile Gear Card Grid with icons & large `- [qty] +` buttons, prominent warm-amber
#   `TIẾN VÀO KHU PHỐ (Khám phá 2.5D thời gian thực) ▶` CTA, and compact departure gate strip below.

signal district_expedition_requested(city_id: String, district_id: String, gear_counts: Dictionary, team_ids: Array)
signal resume_expedition_requested
signal depart_next_city_requested(target_city_id: String)
signal open_railway_map_requested
signal open_trading_requested
signal clear_blocker_requested(city_id: String)
signal wait_hour_requested
signal closed

const ItemDB := preload("res://data/item_database.gd")
const IconDB := preload("res://data/item_icon_db.gd")
const ScavMgrScript := preload("res://systems/scavenging_manager.gd")
const ScavBuilderScript := preload("res://systems/scavenge_level_builder.gd")
const UITheme := preload("res://ui/ui_theme.gd")
const TacticalIconWidget := preload("res://ui/tactical_icon_widget.gd")

const CITY_TACTICAL_MAP_RES := "res://assets/ui/city_tactical_map.png"
const EXTERNAL_MAP_CANDIDATES: Array[String] = [
	"/storage/emulated/0/Download/Dead Express/BACLGROUNDS/UI/city_tactical_map.png",
	"/storage/emulated/0/Download/Dead Express/BACLGROUNDS/UI/City_tactical_map.png",
	"/storage/emulated/0/Download/Dead Express/BACKGROUNDS/UI/City_tactical_map.png",
	"/storage/emulated/0/Download/Dead Express/BACKGROUNDS/UI/city_tactical_map.png",
]

# Non-overlapping landmark pin anchors (nx, ny) across the city tactical map
const LOCATION_PIN_ANCHORS: Dictionary = {
	"apartment": Vector2(0.24, 0.21),
	"hospital": Vector2(0.66, 0.21),
	"gas_station": Vector2(0.21, 0.56),
	"supermarket": Vector2(0.53, 0.52),
	"police_station": Vector2(0.81, 0.48),
	"workshop": Vector2(0.70, 0.80),
}

const FALLBACK_SLOT_ANCHORS: Array[Vector2] = [
	Vector2(0.21, 0.56),
	Vector2(0.66, 0.21),
	Vector2(0.24, 0.21),
	Vector2(0.53, 0.52),
	Vector2(0.81, 0.48),
	Vector2(0.70, 0.80),
]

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


class TacticalMapOverlayCanvas extends Control:
	var has_map_texture: bool = true
	var pin_entries: Array[Dictionary] = []  # [{id, anchor_uv: Vector2, card_rect: Rect2, selected: bool, danger_col: Color}]
	var pulse_phase: float = 0.0

	func _draw() -> void:
		var sz := size
		if sz.x < 10.0 or sz.y < 10.0:
			return

		# Clean stylized procedural railway tactical map fallback if texture is ever absent
		if not has_map_texture:
			draw_rect(Rect2(Vector2.ZERO, sz), Color(0.08, 0.095, 0.105, 1.0), true)
			var grid_col := Color(0.20, 0.24, 0.27, 0.35)
			for gx in range(1, 10):
				var x := sz.x * (float(gx) / 10.0)
				draw_line(Vector2(x, 0.0), Vector2(x, sz.y), grid_col, 1.0)
			for gy in range(1, 8):
				var y := sz.y * (float(gy) / 8.0)
				draw_line(Vector2(0.0, y), Vector2(sz.x, y), grid_col, 1.0)
			# Stylized river & railway artery
			draw_polyline(PackedVector2Array([
				Vector2(0.0, sz.y * 0.72),
				Vector2(sz.x * 0.28, sz.y * 0.68),
				Vector2(sz.x * 0.62, sz.y * 0.84),
				Vector2(sz.x, sz.y * 0.88),
			]), Color(0.14, 0.22, 0.28, 0.85), 14.0, true)
			draw_line(Vector2(0.0, sz.y * 0.90), Vector2(sz.x, sz.y * 0.82), Color(0.58, 0.48, 0.30, 0.75), 3.0)

		# Subtle tactical dark vignette edge tint & compass grid ticks
		draw_rect(Rect2(Vector2.ZERO, sz), Color(0.04, 0.05, 0.06, 0.18), true)

		# Draw pin dots, leader lines to cards, pulsing active pin ring & horizontal connector toward right panel
		for entry in pin_entries:
			var uv: Vector2 = entry.get("anchor_uv", Vector2(0.5, 0.5))
			var pin_pt := Vector2(uv.x * sz.x, uv.y * sz.y)
			var crect: Rect2 = entry.get("card_rect", Rect2())
			var is_sel := bool(entry.get("selected", false))
			var dcol: Color = entry.get("danger_col", UITheme.COLOR_AMBER)

			if crect.size.x > 4.0:
				var card_anchor := Vector2(
					clampf(pin_pt.x, crect.position.x + 12.0, crect.end.x - 12.0),
					crect.position.y if pin_pt.y < crect.get_center().y else crect.end.y
				)
				var lcol := Color(0.92, 0.92, 0.92, 0.90) if is_sel else Color(0.42, 0.42, 0.42, 0.55)
				draw_line(pin_pt, card_anchor, lcol, 2.0 if is_sel else 1.2, true)

			if is_sel:
				var pulse_01 := 0.5 + 0.5 * sin(pulse_phase * 4.2)
				var ring_r := lerpf(11.0, 21.0, pulse_01)
				var ring_a := lerpf(0.88, 0.18, pulse_01)
				draw_arc(pin_pt, ring_r, 0.0, TAU, 28, Color(0.92, 0.92, 0.92, ring_a), 2.2, true)
				draw_arc(pin_pt, 8.5, 0.0, TAU, 22, UITheme.COLOR_BORDER_ACTIVE, 2.0, true)
				draw_circle(pin_pt, 5.2, Color(0.94, 0.94, 0.94, 1.0))

				# Horizontal connector line extending from active card/pin right edge toward right loadout panel
				var conn_start_x := crect.end.x if crect.size.x > 4.0 else (pin_pt.x + 10.0)
				var conn_y := crect.get_center().y if crect.size.x > 4.0 else pin_pt.y
				if conn_start_x < sz.x - 4.0:
					draw_line(
						Vector2(conn_start_x, conn_y),
						Vector2(sz.x, conn_y),
						Color(0.92, 0.92, 0.92, 0.90),
						2.0,
						true
					)
					draw_circle(Vector2(sz.x - 3.0, conn_y), 3.6, UITheme.COLOR_BORDER_ACTIVE)
			else:
				draw_circle(pin_pt, 6.2, Color(0.05, 0.06, 0.07, 0.92))
				draw_arc(pin_pt, 6.2, 0.0, TAU, 18, dcol, 1.8, true)
				draw_circle(pin_pt, 3.2, dcol)


static var _cached_tactical_map_tex: Texture2D
static var _map_tex_checked: bool = false
static var _backdrop_thumb_cache: Dictionary = {}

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
var _gear_counts: Dictionary = {}

# Header widgets
var _title_lbl: Label
var _tod_lbl: Label
var _wait_btn: Button
var _trade_btn: Button
var _map_btn: Button
var _close_btn: Button

# Left 58% Interactive Visual City Map
var _districts_hdr_lbl: Label
var _map_frame_panel: PanelContainer
var _map_stage: Control
var _tactical_map_tex_rect: TextureRect
var _map_overlay_canvas: TacticalMapOverlayCanvas
var _districts_list: Control  # Holds all 6 clickable Location Pin Cards (_districts_list.get_child_count() == 6)
var _pin_card_specs: Array[Dictionary] = []

# Right 42% Location Preview + 2-Column Visual Gear Grid + Departure Strip
var _preview_thumb: TextureRect
var _dist_title_lbl: Label
var _dist_desc_lbl: Label
var _dist_pills_row: HBoxContainer
var _dist_loot_tags_row: HBoxContainer
var _dist_tags_lbl: Label
var _team_row: HBoxContainer
var _weight_lbl: Label
var _weight_free_lbl: Label
var _weight_bar: ProgressBar
var _weight_bar_fill: StyleBoxFlat
var _gear_grid: GridContainer
var _gear_list: Control  # Backward-compatible alias to _gear_grid
var _err_lbl: Label
var _launch_btn: Button

# Compact Departure Gate Strip
var _dep_hdr_lbl: Label
var _dep_checks_lbl: Label
var _clear_blocker_btn: Button
var _depart_city_btn: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build_ui()


func _process(delta: float) -> void:
	if not visible or _map_overlay_canvas == null:
		return
	_map_overlay_canvas.pulse_phase += delta
	_map_overlay_canvas.queue_redraw()


static func get_tactical_map_texture() -> Texture2D:
	if _map_tex_checked:
		return _cached_tactical_map_tex
	_map_tex_checked = true
	if ResourceLoader.exists(CITY_TACTICAL_MAP_RES):
		_cached_tactical_map_tex = load(CITY_TACTICAL_MAP_RES) as Texture2D
		if _cached_tactical_map_tex != null:
			return _cached_tactical_map_tex
	for ext_path in EXTERNAL_MAP_CANDIDATES:
		if FileAccess.file_exists(ext_path):
			var img := Image.load_from_file(ext_path)
			if img != null and not img.is_empty():
				_cached_tactical_map_tex = ImageTexture.create_from_image(img)
				return _cached_tactical_map_tex
	return null


static func _get_location_backdrop_thumb(location_id: String) -> Texture2D:
	if _backdrop_thumb_cache.has(location_id):
		return _backdrop_thumb_cache[location_id]
	var path := "res://assets/scavenge_art/%s/backdrop.png" % location_id
	if not ResourceLoader.exists(path):
		path = "res://assets/scavenge_art/gas_station/backdrop.png"
	var tex: Texture2D = load(path) as Texture2D if ResourceLoader.exists(path) else null
	_backdrop_thumb_cache[location_id] = tex
	return tex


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

	if _inv != null and int(_inv.get_total_qty("flashlight")) > 0:
		_gear_counts["flashlight"] = 1

	visible = true
	refresh_ui()
	call_deferred("_layout_pin_cards")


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
	_tod_lbl.text = "%s  •  %s" % [clk, tr(str(tod["tr_summary_key"]))]
	_tod_lbl.add_theme_color_override(
		"font_color",
		Color(0.72, 0.86, 0.96) if bool(tod["is_night"]) else UITheme.COLOR_AMBER
	)

	_wait_btn.text = tr("STATION_ACT_WAIT")
	_wait_btn.disabled = (_scav_mgr != null and _scav_mgr.is_expedition_active())
	_map_btn.text = tr("HUD_RAILWAY_MAP")
	_close_btn.text = tr("BTN_CLOSE")

	var cur_d := int(_day_night.current_day) if _day_night != null else 1
	var is_vi_trd := TranslationServer.get_locale().begins_with("vi")
	var has_trader: bool = (_trading_mgr != null and _trading_mgr.has_trader_at(_city_id, cur_d, _network))
	if has_trader:
		_trade_btn.text = "⚖ %s" % _trading_mgr.get_trader_display_name(_city_id)
		_trade_btn.tooltip_text = _trading_mgr.get_trader_schedule_hint(cur_d, is_vi_trd) if _trading_mgr.has_method("get_trader_schedule_hint") else ""
		_trade_btn.disabled = false
	else:
		var next_td := int(_trading_mgr.get_next_expected_trader_day(cur_d + 1)) if (_trading_mgr != null and _trading_mgr.has_method("get_next_expected_trader_day")) else (cur_d + 2)
		_trade_btn.text = ("%s (Ngày %02d)" % [tr("CITY_NO_TRADER_SHORT"), next_td]) if is_vi_trd else ("%s (Day %02d)" % [tr("CITY_NO_TRADER_SHORT"), next_td])
		_trade_btn.tooltip_text = _trading_mgr.get_trader_schedule_hint(cur_d, is_vi_trd) if (_trading_mgr != null and _trading_mgr.has_method("get_trader_schedule_hint")) else ""
		_trade_btn.disabled = true

	_districts_hdr_lbl.text = tr("CITY_DISTRICTS_HDR") % [int(counts["cleared"]), int(counts["total"])]
	_rebuild_location_pin_cards()
	_refresh_loadout_inspector(sel_dist)
	_refresh_departure_gate_box()


func _short_danger_text(danger_level: String) -> String:
	match danger_level.to_lower():
		"low":
			return tr("CITY_DANGER_SHORT_LOW")
		"medium":
			return tr("CITY_DANGER_SHORT_MEDIUM")
		"high":
			return tr("CITY_DANGER_SHORT_HIGH")
		"extreme":
			return tr("CITY_DANGER_SHORT_EXTREME")
		_:
			return tr("CITY_DANGER_SHORT_MEDIUM")


func _rebuild_location_pin_cards() -> void:
	for c in _districts_list.get_children():
		_districts_list.remove_child(c)
		c.free()
	_pin_card_specs.clear()

	var dists: Array[Dictionary] = _city_mgr.get_city_districts(_city_id)
	var used_anchors: Dictionary = {}

	for idx in range(dists.size()):
		var d: Dictionary = dists[idx]
		var did := str(d["id"])
		var loc_id := ScavBuilderScript.resolve_location_id_for_district(d)
		var is_sel := (did == _selected_district_id)
		var cleared := bool(d.get("is_cleared", false))
		var rem_pct := clampf(float(d.get("loot_remaining_pct", 100.0)), 0.0, 100.0)
		var dng_lvl := str(d.get("danger_level", "medium")).to_lower()
		var dng_col := UITheme.danger_color(dng_lvl)

		var anchor_uv: Vector2 = LOCATION_PIN_ANCHORS.get(loc_id, FALLBACK_SLOT_ANCHORS[idx % FALLBACK_SLOT_ANCHORS.size()])
		if used_anchors.has(loc_id):
			anchor_uv = FALLBACK_SLOT_ANCHORS[idx % FALLBACK_SLOT_ANCHORS.size()]
		used_anchors[loc_id] = true

		var card := PanelContainer.new()
		card.name = "PinCard_" + did
		card.custom_minimum_size = Vector2(188, 74)
		var cst := UITheme.make_slot_card_style(is_sel, false, 9, 7, 2)
		card.add_theme_stylebox_override("panel", cst)
		_districts_list.add_child(card)

		var vb := VBoxContainer.new()
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_theme_constant_override("separation", 4)
		card.add_child(vb)

		var top_r := HBoxContainer.new()
		top_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_r.add_theme_constant_override("separation", 6)
		vb.add_child(top_r)

		var ic := TacticalIconWidget.new()
		ic.setup_icon(loc_id, UITheme.COLOR_TEXT_PRIMARY if is_sel else UITheme.COLOR_TEXT_SECONDARY, Vector2(20, 20))
		top_r.add_child(ic)

		var title_l := Label.new()
		title_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title_l.clip_text = true
		title_l.text = str(d.get("name", did))
		title_l.add_theme_font_size_override("font_size", UITheme.FONT_LABEL)
		title_l.add_theme_color_override("font_color", UITheme.COLOR_TEXT_PRIMARY)
		top_r.add_child(title_l)

		var dng_badge := Label.new()
		dng_badge.text = _short_danger_text(dng_lvl)
		dng_badge.add_theme_font_size_override("font_size", 12)
		var is_high_dng := dng_lvl in ["high", "extreme"]
		dng_badge.add_theme_color_override("font_color", UITheme.COLOR_CTA_TEXT if is_high_dng else UITheme.COLOR_TEXT_PRIMARY)
		dng_badge.add_theme_stylebox_override("normal", UITheme.make_pill_style(
			UITheme.COLOR_CTA_FILL if is_high_dng else Color(0.16, 0.16, 0.16, 0.96),
			UITheme.COLOR_BORDER_ACTIVE if is_high_dng else UITheme.COLOR_BORDER_ASH,
			2, 6, 1
		))
		top_r.add_child(dng_badge)

		# Clearance progress bar + percentage
		var bar_r := HBoxContainer.new()
		bar_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar_r.add_theme_constant_override("separation", 6)
		vb.add_child(bar_r)

		var pbar := ProgressBar.new()
		pbar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pbar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pbar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pbar.max_value = 100.0
		pbar.value = rem_pct
		UITheme.style_slim_progress_bar(
			pbar,
			UITheme.COLOR_SAFE_GREEN if cleared else (UITheme.COLOR_AMBER if is_sel else Color(0.72, 0.62, 0.38)),
			Vector2(110.0, 6.0)
		)
		bar_r.add_child(pbar)

		var pct_l := Label.new()
		pct_l.text = "0%" if cleared else ("%.0f%%" % rem_pct)
		pct_l.add_theme_font_size_override("font_size", 12)
		pct_l.add_theme_color_override("font_color", UITheme.COLOR_SAFE_GREEN if cleared else UITheme.COLOR_TEXT_SECONDARY)
		bar_r.add_child(pct_l)

		var rtags: Array[String] = []
		for rt in d.get("resource_tags", []):
			rtags.append(tr(str(RES_TAG_TR.get(str(rt), "DIST_RES_SCRAP"))))
		var loot_l := Label.new()
		loot_l.clip_text = true
		loot_l.text = ", ".join(rtags)
		loot_l.add_theme_font_size_override("font_size", 12)
		loot_l.add_theme_color_override("font_color", UITheme.COLOR_TEXT_SECONDARY)
		vb.add_child(loot_l)

		# Full-card transparent click target
		var hit_btn := Button.new()
		hit_btn.name = "SelectPinBtn_" + did
		hit_btn.flat = true
		hit_btn.text = ""
		hit_btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var empty_sb := StyleBoxEmpty.new()
		hit_btn.add_theme_stylebox_override("normal", empty_sb)
		hit_btn.add_theme_stylebox_override("hover", empty_sb)
		hit_btn.add_theme_stylebox_override("pressed", empty_sb)
		hit_btn.add_theme_stylebox_override("focus", empty_sb)
		hit_btn.pressed.connect(func() -> void:
			_selected_district_id = did
			refresh_ui()
		)
		card.add_child(hit_btn)

		_pin_card_specs.append({
			"id": did,
			"card": card,
			"anchor_uv": anchor_uv,
			"selected": is_sel,
			"danger_col": dng_col,
		})

	_layout_pin_cards()


func _layout_pin_cards() -> void:
	if _districts_list == null or _map_overlay_canvas == null:
		return
	var stage_sz := _districts_list.size
	if stage_sz.x < 60.0 or stage_sz.y < 60.0:
		stage_sz = Vector2(680.0, 520.0)

	var card_w := clampf(stage_sz.x * 0.30, 174.0, 224.0)
	var card_h := 76.0
	var entries: Array[Dictionary] = []

	for sp in _pin_card_specs:
		var card: PanelContainer = sp["card"]
		var uv: Vector2 = sp["anchor_uv"]
		card.custom_minimum_size = Vector2(card_w, card_h)
		card.size = Vector2(card_w, card_h)

		var pin_px := Vector2(uv.x * stage_sz.x, uv.y * stage_sz.y)
		var y_offset := 14.0 if uv.y < 0.70 else -(card_h + 14.0)
		var cx := clampf(pin_px.x - card_w * 0.5, 10.0, maxf(12.0, stage_sz.x - card_w - 14.0))
		var cy := clampf(pin_px.y + y_offset, 10.0, maxf(12.0, stage_sz.y - card_h - 10.0))
		card.position = Vector2(cx, cy)

		entries.append({
			"id": sp["id"],
			"anchor_uv": uv,
			"card_rect": Rect2(card.position, card.size),
			"selected": sp["selected"],
			"danger_col": sp["danger_col"],
		})

	_map_overlay_canvas.pin_entries = entries
	_map_overlay_canvas.queue_redraw()


func _refresh_loadout_inspector(dist: Dictionary) -> void:
	if dist.is_empty():
		_dist_title_lbl.text = ""
		_dist_desc_lbl.text = ""
		_launch_btn.disabled = true
		return

	var loc_id := ScavBuilderScript.resolve_location_id_for_district(dist)
	_preview_thumb.texture = _get_location_backdrop_thumb(loc_id)

	_dist_title_lbl.text = str(dist.get("name", ""))
	_dist_desc_lbl.text = str(dist.get("description", ""))

	# Rebuild Danger / Crew / Darkness / Lock pills
	for c in _dist_pills_row.get_children():
		_dist_pills_row.remove_child(c)
		c.free()

	var dng_lvl := str(dist.get("danger_level", "medium")).to_lower()
	var dng_col := UITheme.danger_color(dng_lvl)
	_add_info_pill(_dist_pills_row, tr("DIST_DANGER_" + dng_lvl.to_upper()), Color(dng_col.r, dng_col.g, dng_col.b, 0.22), dng_col)

	var locks := int(dist.get("locked_containers", 0))
	if locks > 0:
		_add_info_pill(_dist_pills_row, "🔒 x%d" % locks, UITheme.COLOR_SLOT_FILL, UITheme.COLOR_BORDER_ASH)
	if bool(dist.get("dark_interior", false)):
		_add_info_pill(_dist_pills_row, "🔦 " + tr("CITY_TOD_NIGHT_SHORT"), UITheme.COLOR_SLOT_FILL, UITheme.COLOR_BORDER_ASH)

	# Clean Loot Icon Tags (Real 28-icon monochrome illustrations via ItemIconDB)
	for c in _dist_loot_tags_row.get_children():
		_dist_loot_tags_row.remove_child(c)
		c.free()

	var tag_icon_map := {
		"fuel": "diesel_can",
		"meds": "first_aid_kit",
		"food": "canned_food",
		"water": "clean_water",
		"parts": "mechanical_parts",
		"elec": "electronics",
		"scrap": "raw_materials",
		"weapons": "crowbar",
	}
	for rt_raw in dist.get("resource_tags", []):
		var rt := str(rt_raw)
		var tag_chip := PanelContainer.new()
		tag_chip.add_theme_stylebox_override("panel", UITheme.make_slot_card_style(false, false, 8, 3, 2))
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 5)
		tag_chip.add_child(hb)
		hb.add_child(IconDB.make_icon_rect(str(tag_icon_map.get(rt, "raw_materials")), 20.0))
		var tl := Label.new()
		tl.text = tr(str(RES_TAG_TR.get(rt, "DIST_RES_SCRAP")))
		tl.add_theme_font_size_override("font_size", 12)
		tl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_PRIMARY)
		hb.add_child(tl)
		_dist_loot_tags_row.add_child(tag_chip)

	var key_need: bool = bool(dist.get("clears_city_blocker", false)) and not bool(_city_mgr.is_city_blocker_cleared(_city_id))
	_dist_tags_lbl.visible = key_need
	_dist_tags_lbl.text = ("🗝 " + tr("DIST_BLOCKER_KEY_HINT")) if key_need else ""

	# Rebuild 1–2 Survivor Team Selector Row
	for c in _team_row.get_children():
		_team_row.remove_child(c)
		c.free()

	var onboard: Array = _party_mgr.get_onboard_living_survivors() if _party_mgr != null else []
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
	team_lbl.add_theme_font_size_override("font_size", UITheme.FONT_SMALL)
	team_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_SECONDARY)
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
		tb.custom_minimum_size = Vector2(0, 32)
		UITheme.style_tactile_button(tb, UITheme.FONT_SMALL, false, in_team, 5, 10, 4)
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

	for gid in _gear_counts.keys():
		var have_q: int = _inv.get_total_qty(str(gid)) if _inv != null else 0
		if int(_gear_counts[gid]) > have_q:
			_gear_counts[gid] = have_q
		if int(_gear_counts[gid]) <= 0:
			_gear_counts.erase(gid)

	var cap: Dictionary = ScavMgrScript.calculate_loadout_capacity(lead, partner, _gear_counts)
	var gear_kg := float(cap["gear_weight_kg"])
	var max_kg := maxf(1.0, float(cap["max_capacity_kg"]))
	var free_kg := float(cap["free_loot_capacity_kg"])

	_weight_lbl.text = tr("CITY_FIELD_PACK_HDR_FMT") % [gear_kg, max_kg]
	_weight_lbl.add_theme_color_override(
		"font_color",
		UITheme.COLOR_CRIMSON if not bool(cap["within_limit"]) else UITheme.COLOR_AMBER
	)
	_weight_free_lbl.text = tr("CITY_FIELD_PACK_FREE_FMT") % free_kg
	_weight_bar.max_value = max_kg
	_weight_bar.value = clampf(gear_kg, 0.0, max_kg)
	if _weight_bar_fill != null:
		_weight_bar_fill.bg_color = UITheme.COLOR_CRIMSON if not bool(cap["within_limit"]) else UITheme.COLOR_AMBER

	# Rebuild 2-Column Tactile Gear Card Grid
	for c in _gear_grid.get_children():
		_gear_grid.remove_child(c)
		c.free()

	for gid in ScavMgrScript.LOADOUT_GEAR_ORDER:
		var have: int = _inv.get_total_qty(gid) if _inv != null else 0
		var packed_q := int(_gear_counts.get(gid, 0))
		var def: Dictionary = ItemDB.get_item(gid)
		var unit_w := float(def.get("weight", 0.5))
		var is_packed := (packed_q > 0)

		var gcard := PanelContainer.new()
		gcard.name = "GearCard_" + gid
		gcard.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		gcard.add_theme_stylebox_override("panel", UITheme.make_slot_card_style(is_packed, have <= 0 and not is_packed, 8, 6, 2))
		_gear_grid.add_child(gcard)

		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 4)
		gcard.add_child(cv)

		var hdr_r := HBoxContainer.new()
		hdr_r.add_theme_constant_override("separation", 7)
		cv.add_child(hdr_r)

		var gic := IconDB.make_icon_rect(gid, 38.0)
		gic.modulate = Color.WHITE if (have > 0 or is_packed) else Color(0.45, 0.45, 0.45, 0.78)
		hdr_r.add_child(gic)

		var title_v := VBoxContainer.new()
		title_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title_v.add_theme_constant_override("separation", 1)
		hdr_r.add_child(title_v)

		var gname := Label.new()
		gname.clip_text = true
		var bonus_tag := " (+6kg)" if gid == "backpack" else ""
		gname.text = ItemDB.get_localized_name(gid) + bonus_tag
		gname.add_theme_font_size_override("font_size", UITheme.FONT_SMALL)
		gname.add_theme_color_override("font_color", UITheme.COLOR_TEXT_PRIMARY if (have > 0 or is_packed) else UITheme.COLOR_TEXT_MUTED)
		title_v.add_child(gname)

		var gmeta := Label.new()
		gmeta.text = "%.1fkg • [%s: %d]" % [unit_w, tr("CITY_STOCK_CARD_SHORT"), have]
		gmeta.add_theme_font_size_override("font_size", 12)
		gmeta.add_theme_color_override("font_color", UITheme.COLOR_TEXT_SECONDARY if have > 0 else UITheme.COLOR_TEXT_MUTED)
		title_v.add_child(gmeta)

		var ctrl_r := HBoxContainer.new()
		ctrl_r.alignment = BoxContainer.ALIGNMENT_END
		ctrl_r.add_theme_constant_override("separation", 6)
		cv.add_child(ctrl_r)

		var minus_b := Button.new()
		minus_b.text = "−"
		minus_b.custom_minimum_size = Vector2(34, 30)
		minus_b.disabled = (packed_q <= 0)
		UITheme.style_tactile_button(minus_b, UITheme.FONT_BODY, false, is_packed, 5, 8, 2)
		minus_b.pressed.connect(func() -> void:
			var nq := maxi(0, int(_gear_counts.get(gid, 0)) - 1)
			if nq <= 0:
				_gear_counts.erase(gid)
			else:
				_gear_counts[gid] = nq
			refresh_ui()
		)
		ctrl_r.add_child(minus_b)

		var qlbl := Label.new()
		qlbl.custom_minimum_size = Vector2(26, 0)
		qlbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		qlbl.text = str(packed_q)
		qlbl.add_theme_font_size_override("font_size", UITheme.FONT_BODY)
		qlbl.add_theme_color_override("font_color", UITheme.COLOR_AMBER if is_packed else UITheme.COLOR_TEXT_PRIMARY)
		ctrl_r.add_child(qlbl)

		var max_per_gear := 1 if gid in ["backpack", "flashlight", "crowbar", "railway_wrench", "mechanical_tools"] else 3
		var test_counts := _gear_counts.duplicate()
		test_counts[gid] = packed_q + 1
		var next_cap := ScavMgrScript.calculate_loadout_capacity(lead, partner, test_counts)
		var can_add := (packed_q < mini(have, max_per_gear)) and bool(next_cap["within_limit"])

		var plus_b := Button.new()
		plus_b.text = "+"
		plus_b.custom_minimum_size = Vector2(34, 30)
		plus_b.disabled = not can_add
		UITheme.style_tactile_button(plus_b, UITheme.FONT_BODY, is_packed and can_add, is_packed, 5, 8, 2)
		plus_b.pressed.connect(func() -> void:
			_gear_counts[gid] = int(_gear_counts.get(gid, 0)) + 1
			refresh_ui()
		)
		ctrl_r.add_child(plus_b)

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
		_launch_btn.text = tr("CITY_LAUNCH_CTA_V086")
		_launch_btn.disabled = not bool(check.get("ok", false))


func _add_info_pill(parent: BoxContainer, txt: String, bg_col: Color, border_col: Color) -> void:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", 12)
	l.add_theme_color_override("font_color", UITheme.COLOR_TEXT_PRIMARY)
	l.add_theme_stylebox_override("normal", UITheme.make_pill_style(bg_col, border_col, 5, 8, 3))
	parent.add_child(l)


func _refresh_departure_gate_box() -> void:
	var lead: Node = _party_mgr.get_selected_survivor() if _party_mgr != null else null
	var mech_sk := int(lead.profile.skill_mechanics) if (lead != null and lead.profile != null) else 50
	var gate: Dictionary = _city_mgr.get_hud_departure_readiness(_city_id, _network, _loco, _inv, _scav_mgr, mech_sk)
	var dest_id := str(gate.get("target_city_id", ""))
	var dest_name: String = str(_city_mgr.get_city_name(dest_id, _network)) if dest_id != "" else tr("CITY_SELECT_DEST_HINT")

	_dep_hdr_lbl.text = "%s → %s" % [tr("CITY_DEPART_STRIP_HDR"), dest_name]

	var fuel_mark := "✓" if bool(gate["fuel_ok"]) else "✗"
	var eng_mark := "✓" if bool(gate["engine_ok"]) else "✗"
	var blk_mark := "✓" if bool(gate["blocker_ok"]) else "✗"
	var blk_txt := tr("CITY_BLOCKER_CLEAR_TXT") if bool(gate["blocker_ok"]) else str(gate["blocker_name"])
	_dep_checks_lbl.text = "%s %.0f/%.0fL  •  %s %.0f%%  •  %s %s" % [
		fuel_mark, float(gate["current_fuel_l"]), float(gate["required_fuel_l"]),
		eng_mark, float(gate["engine_condition"]),
		blk_mark, blk_txt,
	]

	var b_info: Dictionary = _city_mgr.get_city_blocker_info(_city_id)
	_clear_blocker_btn.visible = bool(b_info.get("has_blocker", false)) and not bool(b_info.get("cleared", true))
	if _clear_blocker_btn.visible:
		var cost: Dictionary = b_info.get("clear_cost", {})
		var cparts: Array[String] = []
		for cid in cost.keys():
			cparts.append("%s x%d" % [ItemDB.get_localized_name(str(cid)), int(cost[cid])])
		_clear_blocker_btn.text = "%s (%s)" % [tr("CITY_CLEAR_BLOCKER_BTN"), ", ".join(cparts)]

	if dest_id != "":
		_depart_city_btn.text = tr("CITY_DEPART_BTN_SHORT")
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
	bg.color = Color(0.025, 0.030, 0.038, 0.90)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	add_child(margin)

	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", UITheme.make_gunmetal_panel(UITheme.COLOR_STEEL_BORDER, 8, 14, 12, Color(0.068, 0.080, 0.094, 0.97)))
	margin.add_child(panel)

	var root_v := VBoxContainer.new()
	root_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_v.add_theme_constant_override("separation", 8)
	panel.add_child(root_v)

	# Top Header Bar
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 8)
	root_v.add_child(hdr)

	var htitles := VBoxContainer.new()
	htitles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	htitles.add_theme_constant_override("separation", 1)
	hdr.add_child(htitles)

	_title_lbl = Label.new()
	_title_lbl.add_theme_font_size_override("font_size", UITheme.FONT_TITLE)
	_title_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_PRIMARY)
	htitles.add_child(_title_lbl)

	_tod_lbl = Label.new()
	_tod_lbl.add_theme_font_size_override("font_size", UITheme.FONT_SMALL)
	htitles.add_child(_tod_lbl)

	_wait_btn = Button.new()
	_wait_btn.custom_minimum_size = Vector2(112, 36)
	UITheme.style_tactile_button(_wait_btn, UITheme.FONT_SMALL)
	_wait_btn.pressed.connect(func() -> void:
		wait_hour_requested.emit()
		refresh_ui()
	)
	hdr.add_child(_wait_btn)

	_trade_btn = Button.new()
	_trade_btn.custom_minimum_size = Vector2(148, 36)
	UITheme.style_tactile_button(_trade_btn, UITheme.FONT_SMALL)
	_trade_btn.pressed.connect(func() -> void:
		visible = false
		open_trading_requested.emit()
	)
	hdr.add_child(_trade_btn)

	_map_btn = Button.new()
	_map_btn.custom_minimum_size = Vector2(132, 36)
	UITheme.style_tactile_button(_map_btn, UITheme.FONT_SMALL)
	_map_btn.pressed.connect(func() -> void:
		visible = false
		open_railway_map_requested.emit()
	)
	hdr.add_child(_map_btn)

	_close_btn = Button.new()
	_close_btn.custom_minimum_size = Vector2(86, 36)
	UITheme.style_tactile_button(_close_btn, UITheme.FONT_SMALL)
	_close_btn.pressed.connect(close_panel)
	hdr.add_child(_close_btn)

	# 58% / 42% Tactical Split Body
	var body := HBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	root_v.add_child(body)

	# --- LEFT 58%: INTERACTIVE VISUAL CITY MAP ---
	_map_frame_panel = PanelContainer.new()
	_map_frame_panel.name = "TacticalCityMapFrame"
	_map_frame_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_map_frame_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_map_frame_panel.size_flags_stretch_ratio = 1.38  # 58% / 42% ratio (1.38 : 1.00)
	_map_frame_panel.add_theme_stylebox_override("panel", UITheme.make_gunmetal_panel(UITheme.COLOR_STEEL_BORDER, 6, 4, 4, Color(0.055, 0.065, 0.075, 0.98), 2))
	body.add_child(_map_frame_panel)

	_map_stage = Control.new()
	_map_stage.name = "TacticalMapStage"
	_map_stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_map_stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_map_stage.clip_contents = true
	_map_stage.resized.connect(_layout_pin_cards)
	_map_frame_panel.add_child(_map_stage)

	var map_tex := get_tactical_map_texture()
	_tactical_map_tex_rect = TextureRect.new()
	_tactical_map_tex_rect.name = "CityTacticalMapTexture"
	_tactical_map_tex_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_tactical_map_tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_tactical_map_tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_tactical_map_tex_rect.texture = map_tex
	_tactical_map_tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_stage.add_child(_tactical_map_tex_rect)

	_map_overlay_canvas = TacticalMapOverlayCanvas.new()
	_map_overlay_canvas.name = "TacticalMapPinOverlayCanvas"
	_map_overlay_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_map_overlay_canvas.has_map_texture = (map_tex != null)
	_map_overlay_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_stage.add_child(_map_overlay_canvas)

	_districts_hdr_lbl = Label.new()
	_districts_hdr_lbl.position = Vector2(12.0, 8.0)
	_districts_hdr_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UITheme.apply_drop_shadow_label(_districts_hdr_lbl, UITheme.FONT_SMALL, UITheme.COLOR_AMBER)
	_map_stage.add_child(_districts_hdr_lbl)

	_districts_list = Control.new()
	_districts_list.name = "TacticalPinCardsLayer"
	_districts_list.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_districts_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_stage.add_child(_districts_list)

	# --- RIGHT 42%: LOCATION PREVIEW, 2-COLUMN GEAR GRID & COMPACT DEPARTURE STRIP ---
	var right_col := VBoxContainer.new()
	right_col.name = "TacticalLoadoutRightColumn"
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_col.size_flags_stretch_ratio = 1.00
	right_col.add_theme_constant_override("separation", 8)
	body.add_child(right_col)

	var load_panel := PanelContainer.new()
	load_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	load_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	load_panel.add_theme_stylebox_override("panel", UITheme.make_gunmetal_panel(UITheme.COLOR_STEEL_BORDER, 6, 12, 10, UITheme.COLOR_GUNMETAL_BG))
	right_col.add_child(load_panel)

	var lv := VBoxContainer.new()
	lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lv.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lv.add_theme_constant_override("separation", 7)
	load_panel.add_child(lv)

	# 1. Top Summary Card with Live Cropped Backdrop Preview Thumbnail
	var preview_row := HBoxContainer.new()
	preview_row.add_theme_constant_override("separation", 10)
	lv.add_child(preview_row)

	var thumb_frame := PanelContainer.new()
	thumb_frame.custom_minimum_size = Vector2(142, 86)
	thumb_frame.add_theme_stylebox_override("panel", UITheme.make_gunmetal_panel(UITheme.COLOR_AMBER, 5, 2, 2, Color(0.04, 0.05, 0.06, 1.0)))
	preview_row.add_child(thumb_frame)

	_preview_thumb = TextureRect.new()
	_preview_thumb.name = "DistrictBackdropThumbnail"
	_preview_thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview_thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_preview_thumb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_preview_thumb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	thumb_frame.add_child(_preview_thumb)

	var info_v := VBoxContainer.new()
	info_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_v.add_theme_constant_override("separation", 4)
	preview_row.add_child(info_v)

	_dist_title_lbl = Label.new()
	_dist_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dist_title_lbl.add_theme_font_size_override("font_size", UITheme.FONT_SUBTITLE + 1)
	_dist_title_lbl.add_theme_color_override("font_color", Color(0.98, 0.92, 0.76))
	info_v.add_child(_dist_title_lbl)

	_dist_desc_lbl = Label.new()
	_dist_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dist_desc_lbl.max_lines_visible = 2
	_dist_desc_lbl.add_theme_font_size_override("font_size", UITheme.FONT_SMALL)
	_dist_desc_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_SECONDARY)
	info_v.add_child(_dist_desc_lbl)

	_dist_pills_row = HBoxContainer.new()
	_dist_pills_row.add_theme_constant_override("separation", 6)
	info_v.add_child(_dist_pills_row)

	_dist_loot_tags_row = HBoxContainer.new()
	_dist_loot_tags_row.add_theme_constant_override("separation", 6)
	lv.add_child(_dist_loot_tags_row)

	_dist_tags_lbl = Label.new()
	_dist_tags_lbl.visible = false
	_dist_tags_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dist_tags_lbl.add_theme_font_size_override("font_size", 12)
	_dist_tags_lbl.add_theme_color_override("font_color", UITheme.COLOR_AMBER)
	lv.add_child(_dist_tags_lbl)

	_team_row = HBoxContainer.new()
	_team_row.add_theme_constant_override("separation", 6)
	lv.add_child(_team_row)

	# 2. Bold Field Backpack Weight Header + Amber Bar
	var w_hdr_row := HBoxContainer.new()
	w_hdr_row.add_theme_constant_override("separation", 8)
	lv.add_child(w_hdr_row)

	_weight_lbl = Label.new()
	_weight_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_weight_lbl.add_theme_font_size_override("font_size", UITheme.FONT_LABEL)
	w_hdr_row.add_child(_weight_lbl)

	_weight_free_lbl = Label.new()
	_weight_free_lbl.add_theme_font_size_override("font_size", UITheme.FONT_SMALL)
	_weight_free_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_SECONDARY)
	w_hdr_row.add_child(_weight_free_lbl)

	_weight_bar = ProgressBar.new()
	_weight_bar_fill = UITheme.style_slim_progress_bar(_weight_bar, UITheme.COLOR_AMBER, Vector2(0.0, 9.0))
	lv.add_child(_weight_bar)

	# 3. 2-Column Tactile Gear Card Grid
	var gscroll := ScrollContainer.new()
	gscroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gscroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gscroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	lv.add_child(gscroll)

	_gear_grid = GridContainer.new()
	_gear_grid.name = "TacticalGearCardGrid"
	_gear_grid.columns = 2
	_gear_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_gear_grid.add_theme_constant_override("h_separation", 8)
	_gear_grid.add_theme_constant_override("v_separation", 8)
	gscroll.add_child(_gear_grid)
	_gear_list = _gear_grid

	_err_lbl = Label.new()
	_err_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_err_lbl.visible = false
	_err_lbl.add_theme_font_size_override("font_size", UITheme.FONT_SMALL)
	_err_lbl.add_theme_color_override("font_color", UITheme.COLOR_CRIMSON)
	lv.add_child(_err_lbl)

	# 4. Prominent Warm-Amber Primary CTA Button
	_launch_btn = Button.new()
	_launch_btn.name = "LaunchDistrictExpeditionButton"
	_launch_btn.custom_minimum_size = Vector2(0, 44)
	UITheme.style_tactile_button(_launch_btn, UITheme.FONT_LABEL, true, false, 6, 14, 8)
	_launch_btn.pressed.connect(_on_launch_pressed)
	lv.add_child(_launch_btn)

	# 5. Compact Departure Status Strip Anchored Neatly Below
	var dep_box := PanelContainer.new()
	dep_box.name = "CompactDepartureGateStrip"
	dep_box.add_theme_stylebox_override("panel", UITheme.make_gunmetal_panel(UITheme.COLOR_STEEL_BORDER, 6, 10, 8, Color(0.062, 0.078, 0.088, 0.96)))
	right_col.add_child(dep_box)

	var dep_row := HBoxContainer.new()
	dep_row.add_theme_constant_override("separation", 10)
	dep_box.add_child(dep_row)

	var dep_info_v := VBoxContainer.new()
	dep_info_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dep_info_v.add_theme_constant_override("separation", 2)
	dep_row.add_child(dep_info_v)

	_dep_hdr_lbl = Label.new()
	_dep_hdr_lbl.add_theme_font_size_override("font_size", UITheme.FONT_SMALL)
	_dep_hdr_lbl.add_theme_color_override("font_color", UITheme.COLOR_AMBER)
	dep_info_v.add_child(_dep_hdr_lbl)

	_dep_checks_lbl = Label.new()
	_dep_checks_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dep_checks_lbl.add_theme_font_size_override("font_size", 12)
	_dep_checks_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_SECONDARY)
	dep_info_v.add_child(_dep_checks_lbl)

	_clear_blocker_btn = Button.new()
	_clear_blocker_btn.name = "ClearCityBlockerButton"
	_clear_blocker_btn.custom_minimum_size = Vector2(124, 36)
	UITheme.style_tactile_button(_clear_blocker_btn, 12)
	_clear_blocker_btn.pressed.connect(func() -> void:
		clear_blocker_requested.emit(_city_id)
		refresh_ui()
	)
	dep_row.add_child(_clear_blocker_btn)

	_depart_city_btn = Button.new()
	_depart_city_btn.name = "DepartNextCityButton"
	_depart_city_btn.custom_minimum_size = Vector2(128, 38)
	UITheme.style_tactile_button(_depart_city_btn, UITheme.FONT_SMALL, false, true, 6, 12, 6)
	_depart_city_btn.pressed.connect(_on_depart_city_pressed)
	dep_row.add_child(_depart_city_btn)
