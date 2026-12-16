extends Control

# Redesigned Localized Inventory Modal with Aligned Quantities & Resource Transaction Receipts (V0.5.2 / Q-03).
# Clearly separates Shared Storage vs Personal Pack, displays aligned item/qty/action columns,
# echoes exact before->after resource changes, and distinguishes quick inventory consumption.

signal closed
signal item_used(item_id: String)

const ItemDB := preload("res://data/item_database.gd")

var inventory_system: Node
var survivor_profile: Resource
var _last_changed_item_id: String = ""
var _last_receipt_text: String = ""

var _title_lbl: Label
var _train_hdr: Label
var _weight_lbl: Label
var _train_list: VBoxContainer
var _personal_list: VBoxContainer
var _receipt_box: PanelContainer
var _receipt_lbl: Label
var _desc_lbl: Label
var _close_btn: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build_ui()


func open_inventory(inv_sys: Node, profile: Resource) -> void:
	inventory_system = inv_sys
	survivor_profile = profile
	refresh_lists()
	visible = true


func show_transaction_receipt(item_id: String, receipt_line: String) -> void:
	_last_changed_item_id = item_id
	_last_receipt_text = receipt_line
	if _receipt_box != null and _receipt_lbl != null:
		_receipt_lbl.text = "%s: %s" % [tr("INV_RECEIPT_HDR"), receipt_line]
		_receipt_box.visible = (receipt_line != "")
	refresh_lists()


func close_inventory() -> void:
	visible = false
	closed.emit()


func refresh_lists() -> void:
	if inventory_system == null or _train_list == null:
		return
	var is_vi := TranslationServer.get_locale().begins_with("vi")
	_title_lbl.text = tr("INV_TITLE")
	_train_hdr.text = "%s  (%s)" % [tr("INV_SHARED_TAB"), tr("INV_COL_QTY")]
	_close_btn.text = tr("BTN_CLOSE")
	if _receipt_box != null:
		_receipt_box.visible = (_last_receipt_text != "")
		if _last_receipt_text != "":
			_receipt_lbl.text = "%s: %s" % [tr("INV_RECEIPT_HDR"), _last_receipt_text]

	for c in _train_list.get_children():
		c.queue_free()
	for c in _personal_list.get_children():
		c.queue_free()

	var max_kg := float(survivor_profile.carrying_capacity_kg) if survivor_profile != null else 20.0
	_weight_lbl.text = "%s (%.1f / %.1f kg)" % [tr("INV_PERSONAL_TAB"), inventory_system.get_personal_weight_kg(), max_kg]

	for iid in inventory_system.train_storage.keys():
		var qty := int(inventory_system.train_storage[iid])
		if qty <= 0:
			continue
		_add_item_row(_train_list, str(iid), qty, false, max_kg, is_vi)

	for iid in inventory_system.personal_inventory.keys():
		var qty := int(inventory_system.personal_inventory[iid])
		if qty <= 0:
			continue
		_add_item_row(_personal_list, str(iid), qty, true, max_kg, is_vi)


func _add_item_row(parent: VBoxContainer, item_id: String, qty: int, is_personal: bool, max_kg: float, is_vi: bool) -> void:
	var def: Dictionary = ItemDB.get_item(item_id)
	var row_panel := PanelContainer.new()
	var rst := StyleBoxFlat.new()
	var is_recent := (item_id == _last_changed_item_id)
	rst.bg_color = Color(0.14, 0.13, 0.09, 0.90) if is_recent else Color(0.08, 0.085, 0.095, 0.65)
	rst.border_color = Color(0.84, 0.72, 0.42, 0.85) if is_recent else Color(0.24, 0.25, 0.28, 0.40)
	rst.set_border_width_all(1)
	rst.set_corner_radius_all(2)
	rst.content_margin_left = 8
	rst.content_margin_right = 6
	rst.content_margin_top = 4
	rst.content_margin_bottom = 4
	row_panel.add_theme_stylebox_override("panel", rst)
	parent.add_child(row_panel)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row_panel.add_child(row)

	var name_lbl := Label.new()
	name_lbl.text = str(def.get("name", item_id))
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lbl.add_theme_font_size_override("font_size", 12)
	name_lbl.add_theme_color_override("font_color", Color(0.96, 0.92, 0.78) if is_recent else Color(0.88, 0.89, 0.90))
	row.add_child(name_lbl)

	# Aligned fixed-width quantity column (Q-03)
	var qty_lbl := Label.new()
	qty_lbl.text = "×%d" % qty
	qty_lbl.custom_minimum_size = Vector2(38, 0)
	qty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	qty_lbl.add_theme_font_size_override("font_size", 12)
	qty_lbl.add_theme_color_override("font_color", Color(0.95, 0.82, 0.52))
	row.add_child(qty_lbl)

	var info_btn := Button.new()
	info_btn.text = "?"
	info_btn.custom_minimum_size = Vector2(30, 30)
	info_btn.pressed.connect(func() -> void:
		_desc_lbl.text = "%s (%.1f kg): %s" % [str(def.get("name", item_id)), float(def.get("weight", 0.5)), str(def.get("description", ""))]
	)
	row.add_child(info_btn)

	if bool(def.get("consumable", false)):
		var use_btn := Button.new()
		use_btn.text = tr("INV_USE_BTN")
		use_btn.custom_minimum_size = Vector2(62, 30)
		use_btn.pressed.connect(func() -> void:
			var before_s: int = inventory_system.get_train_qty(item_id)
			var before_p: int = inventory_system.get_personal_qty(item_id)
			item_used.emit(item_id)
			var after_s: int = inventory_system.get_train_qty(item_id)
			var after_p: int = inventory_system.get_personal_qty(item_id)
			var pool_lbl := tr("INV_POOL_PERSONAL") if after_p < before_p else tr("INV_POOL_SHARED")
			var bq := before_p if after_p < before_p else before_s
			var aq := after_p if after_p < before_p else after_s
			if aq != bq:
				show_transaction_receipt(item_id, "%s: -1  •  %s: %d → %d (%s)" % [str(def.get("name", item_id)), pool_lbl, bq, aq, tr("INV_QUICK_TAG")])
			else:
				refresh_lists()
		)
		row.add_child(use_btn)

	var xfer_btn := Button.new()
	xfer_btn.text = ("Cất" if is_personal else "Mang") if is_vi else ("Store" if is_personal else "Take")
	xfer_btn.custom_minimum_size = Vector2(54, 30)
	xfer_btn.pressed.connect(func() -> void:
		var bs: int = inventory_system.get_train_qty(item_id)
		var bp: int = inventory_system.get_personal_qty(item_id)
		if is_personal:
			inventory_system.transfer_to_train(item_id, 1)
			show_transaction_receipt(item_id, "%s: %s %d→%d, %s %d→%d" % [
				str(def.get("name", item_id)), tr("INV_POOL_PERSONAL"), bp, inventory_system.get_personal_qty(item_id),
				tr("INV_POOL_SHARED"), bs, inventory_system.get_train_qty(item_id),
			])
		else:
			if inventory_system.transfer_to_personal(item_id, 1, max_kg):
				show_transaction_receipt(item_id, "%s: %s %d→%d, %s %d→%d" % [
					str(def.get("name", item_id)), tr("INV_POOL_SHARED"), bs, inventory_system.get_train_qty(item_id),
					tr("INV_POOL_PERSONAL"), bp, inventory_system.get_personal_qty(item_id),
				])
			else:
				_desc_lbl.text = ("Vượt quá sức mang %.1f kg." % max_kg) if is_vi else ("Exceeds %.1f kg carrying capacity." % max_kg)
				refresh_lists()
	)
	row.add_child(xfer_btn)


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.02, 0.024, 0.03, 0.82)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(680, 0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.065, 0.070, 0.078, 0.98)
	style.border_color = Color(0.64, 0.56, 0.44, 0.84)
	style.set_border_width_all(1)
	style.border_width_left = 3
	style.set_corner_radius_all(3)
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 14
	style.content_margin_bottom = 14
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	panel.add_child(vbox)

	var hdr := HBoxContainer.new()
	vbox.add_child(hdr)
	_title_lbl = Label.new()
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_lbl.add_theme_font_size_override("font_size", 16)
	_title_lbl.add_theme_color_override("font_color", Color(0.92, 0.84, 0.66))
	hdr.add_child(_title_lbl)

	var xbtn := Button.new()
	xbtn.text = "X"
	xbtn.custom_minimum_size = Vector2(40, 32)
	xbtn.pressed.connect(close_inventory)
	hdr.add_child(xbtn)

	# Concise Before->After Transaction Receipt Banner (Q-03)
	_receipt_box = PanelContainer.new()
	_receipt_box.visible = false
	var rbs := StyleBoxFlat.new()
	rbs.bg_color = Color(0.08, 0.11, 0.09, 0.94)
	rbs.border_color = Color(0.66, 0.78, 0.52, 0.85)
	rbs.set_border_width_all(1)
	rbs.border_width_left = 3
	rbs.set_content_margin_all(7)
	_receipt_box.add_theme_stylebox_override("panel", rbs)
	vbox.add_child(_receipt_box)

	_receipt_lbl = Label.new()
	_receipt_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_receipt_lbl.add_theme_font_size_override("font_size", 11)
	_receipt_lbl.add_theme_color_override("font_color", Color(0.84, 0.94, 0.78))
	_receipt_box.add_child(_receipt_lbl)

	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 14)
	vbox.add_child(cols)

	# Left: Shared Train Storage
	var lc := VBoxContainer.new()
	lc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(lc)
	_train_hdr = Label.new()
	_train_hdr.add_theme_font_size_override("font_size", 12)
	_train_hdr.add_theme_color_override("font_color", Color(0.84, 0.76, 0.62))
	lc.add_child(_train_hdr)
	var ls := ScrollContainer.new()
	ls.custom_minimum_size = Vector2(310, 210)
	lc.add_child(ls)
	_train_list = VBoxContainer.new()
	_train_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_train_list.add_theme_constant_override("separation", 4)
	ls.add_child(_train_list)

	# Right: Personal Pack
	var rc := VBoxContainer.new()
	rc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(rc)
	_weight_lbl = Label.new()
	_weight_lbl.add_theme_font_size_override("font_size", 12)
	_weight_lbl.add_theme_color_override("font_color", Color(0.84, 0.76, 0.62))
	rc.add_child(_weight_lbl)
	var rs := ScrollContainer.new()
	rs.custom_minimum_size = Vector2(310, 210)
	rc.add_child(rs)
	_personal_list = VBoxContainer.new()
	_personal_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_personal_list.add_theme_constant_override("separation", 4)
	rs.add_child(_personal_list)

	_desc_lbl = Label.new()
	_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc_lbl.add_theme_font_size_override("font_size", 11)
	_desc_lbl.add_theme_color_override("font_color", Color(0.76, 0.78, 0.80))
	vbox.add_child(_desc_lbl)

	_close_btn = Button.new()
	_close_btn.custom_minimum_size = Vector2(0, 36)
	_close_btn.pressed.connect(close_inventory)
	vbox.add_child(_close_btn)
