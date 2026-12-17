extends Control

# TWOM-Style Two-Column Barter Trading Interface (DEAD EXPRESS V0.6.0 — Zero Currency).
# Left: Player Offer (from real train/personal inventory) • Right: Trader Stock (with scarcity badges)
# Bottom: Live Fairness Meter ("Unacceptable" -> "Fair Deal" -> "Generous") & one-tap Confirm Barter.

signal trade_executed(report: Dictionary)
signal closed

const ItemDB := preload("res://data/item_database.gd")
const IconDB := preload("res://data/item_icon_db.gd")
const UITheme := preload("res://ui/ui_theme.gd")

var _trading_mgr: Node
var _inv: Node
var _network: Node
var _party_mgr: Node
var _location_id: String = ""

var _player_offer: Dictionary = {}   # item_id -> int
var _trader_request: Dictionary = {} # item_id -> int

var _title_lbl: Label
var _sub_lbl: Label
var _left_hdr_lbl: Label
var _right_hdr_lbl: Label
var _left_list: VBoxContainer
var _right_list: VBoxContainer
var _offer_val_lbl: Label
var _req_val_lbl: Label
var _fairness_bar: ProgressBar
var _fairness_lbl: Label
var _clear_btn: Button
var _confirm_btn: Button
var _close_btn: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build_ui()


func open_trading(trading_mgr: Node, inv: Node, network: Node, party_mgr: Node, location_id: String, day: int = 1) -> void:
	_trading_mgr = trading_mgr
	_inv = inv
	_network = network
	_party_mgr = party_mgr
	_location_id = location_id
	_player_offer.clear()
	_trader_request.clear()
	if _trading_mgr != null:
		_trading_mgr.ensure_station_trader(_location_id, day, _network, false)
	refresh_ui()
	visible = true


func close_panel() -> void:
	visible = false
	closed.emit()


func refresh_ui() -> void:
	if _trading_mgr == null or _inv == null:
		return
	var trader_name: String = _trading_mgr.get_trader_display_name(_location_id)
	var loc_name: String = _network.get_location_name(_location_id) if _network != null else _location_id
	_title_lbl.text = "%s — %s" % [tr("TRADE_TITLE"), trader_name]
	_sub_lbl.text = loc_name
	_left_hdr_lbl.text = tr("TRADE_PLAYER_STOCK")
	_right_hdr_lbl.text = tr("TRADE_TRADER_STOCK")
	_clear_btn.text = tr("TRADE_CLEAR_BTN")
	_confirm_btn.text = tr("TRADE_CONFIRM_BTN")
	_close_btn.text = tr("BTN_CLOSE")

	for c in _left_list.get_children():
		_left_list.remove_child(c)
		c.queue_free()
	for c in _right_list.get_children():
		_right_list.remove_child(c)
		c.queue_free()

	# Populate Player Stock rows
	for iid_v in ItemDB.ITEMS.keys():
		var iid := str(iid_v)
		var have: int = int(_inv.get_total_qty(iid))
		if have <= 0:
			_player_offer.erase(iid)
			continue
		var offered := mini(have, int(_player_offer.get(iid, 0)))
		if offered <= 0:
			_player_offer.erase(iid)
		else:
			_player_offer[iid] = offered
		_add_item_row(_left_list, iid, have, offered, true)

	# Populate Trader Stock rows
	var rec: Dictionary = _trading_mgr.station_stocks.get(_location_id, {})
	var stock: Dictionary = rec.get("stock", {})
	for iid_v in stock.keys():
		var iid := str(iid_v)
		var avail := int(stock[iid])
		if avail <= 0:
			_trader_request.erase(iid)
			continue
		var req := mini(avail, int(_trader_request.get(iid, 0)))
		if req <= 0:
			_trader_request.erase(iid)
		else:
			_trader_request[iid] = req
		_add_item_row(_right_list, iid, avail, req, false)

	_refresh_fairness_meter()


func _add_item_row(parent: VBoxContainer, item_id: String, max_qty: int, sel_qty: int, is_player_side: bool) -> void:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UITheme.make_slot_card_style(sel_qty > 0, false, 8, 5, 2))
	parent.add_child(card)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	card.add_child(row)

	row.add_child(IconDB.make_icon_rect(item_id, 34.0))

	var iname := ItemDB.get_localized_name(item_id)
	var val: int = _trading_mgr.get_item_barter_value(item_id, _location_id, _network)
	var mult: float = _trading_mgr.get_location_multiplier(item_id, _location_id, _network)
	var tag := (" ★x%.1f" % mult) if mult >= 1.25 else ""

	var lbl := Label.new()
	lbl.text = "%s (x%d) [⚖%d%s]" % [iname, max_qty, val, tag]
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.add_theme_font_size_override("font_size", UITheme.FONT_SMALL)
	lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_PRIMARY if sel_qty > 0 else UITheme.COLOR_SEC_BTN_TEXT)
	row.add_child(lbl)

	var minus_b := Button.new()
	minus_b.text = "−"
	minus_b.custom_minimum_size = Vector2(32, 30)
	minus_b.disabled = (sel_qty <= 0)
	UITheme.style_secondary_button(minus_b, UITheme.FONT_BODY, sel_qty > 0, 8, 2)
	minus_b.pressed.connect(func() -> void:
		_adjust_selection(item_id, -1, max_qty, is_player_side)
	)
	row.add_child(minus_b)

	var ql := Label.new()
	ql.text = str(sel_qty)
	ql.custom_minimum_size = Vector2(26, 0)
	ql.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ql.add_theme_font_size_override("font_size", UITheme.FONT_BODY)
	ql.add_theme_color_override("font_color", UITheme.COLOR_TEXT_PRIMARY)
	row.add_child(ql)

	var plus_b := Button.new()
	plus_b.text = "+"
	plus_b.custom_minimum_size = Vector2(32, 30)
	plus_b.disabled = (sel_qty >= max_qty)
	UITheme.style_secondary_button(plus_b, UITheme.FONT_BODY, sel_qty > 0, 8, 2)
	plus_b.pressed.connect(func() -> void:
		_adjust_selection(item_id, 1, max_qty, is_player_side)
	)
	row.add_child(plus_b)


func _adjust_selection(item_id: String, delta: int, max_qty: int, is_player_side: bool) -> void:
	var dict := _player_offer if is_player_side else _trader_request
	var next_q := clampi(int(dict.get(item_id, 0)) + delta, 0, max_qty)
	if next_q <= 0:
		dict.erase(item_id)
	else:
		dict[item_id] = next_q
	refresh_ui()


func _refresh_fairness_meter() -> void:
	var social_disc := 0.0
	if _party_mgr != null:
		for s in _party_mgr.get_living_survivors():
			if s.profile != null and float(s.profile.supply_management_multiplier) > 1.1:
				social_disc = maxf(social_disc, 0.06)
	var eval: Dictionary = _trading_mgr.evaluate_barter(_player_offer, _trader_request, _location_id, _network, social_disc)
	_offer_val_lbl.text = tr("TRADE_OFFER_VAL") % int(eval.get("offer_value", 0))
	_req_val_lbl.text = tr("TRADE_REQ_VAL") % int(eval.get("request_value", 0))
	_fairness_lbl.text = tr(str(eval.get("tr_key", "TRADE_FAIR_EMPTY")))
	var ratio := clampf(float(eval.get("ratio", 0.0)), 0.0, 1.5)
	_fairness_bar.value = (ratio / 1.5) * 100.0
	var ok := bool(eval.get("can_confirm", false))
	_confirm_btn.disabled = not ok
	var col := UITheme.COLOR_TEXT_PRIMARY if ok else UITheme.COLOR_TEXT_MUTED
	_fairness_lbl.add_theme_color_override("font_color", col)


func _on_confirm_pressed() -> void:
	if _trading_mgr == null:
		return
	var res: Dictionary = _trading_mgr.execute_barter(_player_offer, _trader_request, _location_id, _inv, _network, _party_mgr)
	if bool(res.get("ok", false)):
		_player_offer.clear()
		_trader_request.clear()
		refresh_ui()
		trade_executed.emit(res)


func _build_ui() -> void:
	UITheme.make_modal_backdrop(self)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(900, 520)
	panel.add_theme_stylebox_override("panel", UITheme.make_monochrome_panel(18, 14, 2))
	center.add_child(panel)
	UITheme.attach_graphite_grain_overlay(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	panel.add_child(vbox)

	_title_lbl = Label.new()
	_title_lbl.add_theme_font_size_override("font_size", UITheme.FONT_TITLE)
	_title_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_PRIMARY)
	vbox.add_child(_title_lbl)

	_sub_lbl = Label.new()
	_sub_lbl.add_theme_font_size_override("font_size", UITheme.FONT_SMALL)
	_sub_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_MUTED)
	vbox.add_child(_sub_lbl)

	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 14)
	vbox.add_child(cols)

	# Left column (Player)
	var lcol := VBoxContainer.new()
	lcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(lcol)
	_left_hdr_lbl = Label.new()
	_left_hdr_lbl.add_theme_font_size_override("font_size", 12)
	_left_hdr_lbl.add_theme_color_override("font_color", Color(0.88, 0.82, 0.68))
	lcol.add_child(_left_hdr_lbl)
	var lscroll := ScrollContainer.new()
	lscroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lscroll.custom_minimum_size = Vector2(0, 250)
	lcol.add_child(lscroll)
	_left_list = VBoxContainer.new()
	_left_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_left_list.add_theme_constant_override("separation", 4)
	lscroll.add_child(_left_list)
	_offer_val_lbl = Label.new()
	_offer_val_lbl.add_theme_font_size_override("font_size", 12)
	lcol.add_child(_offer_val_lbl)

	# Right column (Trader)
	var rcol := VBoxContainer.new()
	rcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(rcol)
	_right_hdr_lbl = Label.new()
	_right_hdr_lbl.add_theme_font_size_override("font_size", 12)
	_right_hdr_lbl.add_theme_color_override("font_color", Color(0.88, 0.82, 0.68))
	rcol.add_child(_right_hdr_lbl)
	var rscroll := ScrollContainer.new()
	rscroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rscroll.custom_minimum_size = Vector2(0, 250)
	rcol.add_child(rscroll)
	_right_list = VBoxContainer.new()
	_right_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_right_list.add_theme_constant_override("separation", 4)
	rscroll.add_child(_right_list)
	_req_val_lbl = Label.new()
	_req_val_lbl.add_theme_font_size_override("font_size", 12)
	rcol.add_child(_req_val_lbl)

	_fairness_bar = ProgressBar.new()
	_fairness_bar.max_value = 100.0
	UITheme.style_monochrome_progress_bar(_fairness_bar, true, Vector2(0, 10))
	vbox.add_child(_fairness_bar)

	_fairness_lbl = Label.new()
	_fairness_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_fairness_lbl.add_theme_font_size_override("font_size", UITheme.FONT_LABEL)
	vbox.add_child(_fairness_lbl)

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 10)
	vbox.add_child(footer)

	_close_btn = Button.new()
	_close_btn.custom_minimum_size = Vector2(120, 40)
	UITheme.style_secondary_button(_close_btn, UITheme.FONT_LABEL, false, 12, 6)
	_close_btn.pressed.connect(close_panel)
	footer.add_child(_close_btn)

	_clear_btn = Button.new()
	_clear_btn.custom_minimum_size = Vector2(120, 40)
	UITheme.style_secondary_button(_clear_btn, UITheme.FONT_LABEL, false, 12, 6)
	_clear_btn.pressed.connect(func() -> void:
		_player_offer.clear()
		_trader_request.clear()
		refresh_ui()
	)
	footer.add_child(_clear_btn)

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(sp)

	_confirm_btn = Button.new()
	_confirm_btn.custom_minimum_size = Vector2(228, 40)
	UITheme.style_primary_cta(_confirm_btn, UITheme.FONT_BODY, 14, 8)
	_confirm_btn.pressed.connect(_on_confirm_pressed)
	footer.add_child(_confirm_btn)
