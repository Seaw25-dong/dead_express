extends Control

# V0.8.7 Stark Monochrome "This War of Mine" Onboard Storage & Personal Pack UI (`ui/inventory_panel.gd`).
# - Top Bar: KHO VẬT TƯ & HÀNH TRANG, category filter tabs ([Tất cả], [Thực phẩm], [Y tế], [Dụng cụ], [Vật liệu]), Close X
# - 3-Column Responsive Layout (Zero horizontal scrollbars):
#   1) Left (KHO CHUNG TRÊN TÀU): 3-column square icon card grid (64px ItemIconDB icon, top-right xQty badge, legible name, 2px #EAEAEA selected border)
#   2) Middle (HÀNH TRANG CÁ NHÂN — X.X / 24.0 kg): Monochrome weight bar + Trống: XX.X kg, vertical carried item cards with icon, weight, xQty & quick Cất button
#   3) Right (CHI TIẾT VẬT PHẨM): Large 96px item illustration, bold name, weight, effect summary, description, and full-width touch buttons:
#      stark off-white SỬ DỤNG (#E2E2E2), dark steel LẤY VÀO BA LÔ, and CẤT VÀO KHO.

signal closed
signal item_used(item_id: String)

const ItemDB := preload("res://data/item_database.gd")
const IconDB := preload("res://data/item_icon_db.gd")
const UITheme := preload("res://ui/ui_theme.gd")

const FILTER_KEYS := ["all", "food", "medicine", "tools", "materials"]

var inventory_system: Node
var survivor_profile: Resource

var active_filter: String = "all"
var selected_item_id: String = ""
var _last_changed_item_id: String = ""
var _last_receipt_text: String = ""

var _main_panel: PanelContainer
var _title_lbl: Label
var _close_btn: Button
var _filter_btns: Dictionary = {}

var _receipt_box: PanelContainer
var _receipt_lbl: Label

var _train_hdr: Label
var _train_grid: GridContainer
var _train_empty_lbl: Label

var _weight_lbl: Label
var _free_kg_lbl: Label
var _weight_bar: ProgressBar
var _personal_list: VBoxContainer
var _personal_empty_lbl: Label

var _detail_hdr_lbl: Label
var _detail_icon_rect: TextureRect
var _detail_name_lbl: Label
var _detail_meta_lbl: Label
var _detail_effect_lbl: Label
var _detail_desc_lbl: Label
var _use_btn: Button
var _take_btn: Button
var _store_btn: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build_ui()


func open_inventory(inv_sys: Node, profile: Resource) -> void:
	inventory_system = inv_sys
	survivor_profile = profile
	_ensure_valid_selection()
	refresh_lists()
	visible = true


func close_inventory() -> void:
	visible = false
	closed.emit()


func close_panel() -> void:
	close_inventory()


func show_transaction_receipt(item_id: String, receipt_line: String) -> void:
	_last_changed_item_id = item_id
	_last_receipt_text = receipt_line
	if item_id != "" and ItemDB.ITEMS.has(item_id):
		selected_item_id = item_id
	if _receipt_box != null and _receipt_lbl != null:
		_receipt_lbl.text = "%s: %s" % [tr("INV_RECEIPT_HDR"), receipt_line]
		_receipt_box.visible = (receipt_line != "")
	refresh_lists()


func set_category_filter(filter_id: String) -> void:
	if not FILTER_KEYS.has(filter_id):
		filter_id = "all"
	active_filter = filter_id
	_ensure_valid_selection()
	refresh_lists()


func select_item(item_id: String) -> void:
	selected_item_id = item_id
	refresh_lists()


func _matches_filter(item_id: String, filter_id: String) -> bool:
	if filter_id == "all":
		return true
	var def: Dictionary = ItemDB.ITEMS.get(item_id, {})
	var cat := str(def.get("category", ""))
	match filter_id:
		"food":
			return cat in ["food", "water"]
		"medicine":
			return cat == "medicine"
		"tools":
			return cat in ["tools", "weapons", "ammo", "personal_belongings"] or bool(def.get("equipable_expedition", false))
		"materials":
			return cat in ["fuel", "mechanical_parts", "crafting_materials", "construction", "electrical", "seeds", "technology"]
	return true


func _ensure_valid_selection() -> void:
	if inventory_system == null:
		return
	if selected_item_id != "":
		var tot: int = int(inventory_system.get_total_qty(selected_item_id))
		if tot > 0 and _matches_filter(selected_item_id, active_filter):
			return
	for iid in inventory_system.train_storage.keys():
		var s_id := str(iid)
		if int(inventory_system.train_storage[iid]) > 0 and _matches_filter(s_id, active_filter):
			selected_item_id = s_id
			return
	for iid in inventory_system.personal_inventory.keys():
		var p_id := str(iid)
		if int(inventory_system.personal_inventory[iid]) > 0 and _matches_filter(p_id, active_filter):
			selected_item_id = p_id
			return
	selected_item_id = ""


func refresh_lists() -> void:
	if inventory_system == null or _train_grid == null:
		return
	var is_vi := TranslationServer.get_locale().begins_with("vi")
	_ensure_valid_selection()

	_title_lbl.text = "KHO VẬT TƯ & HÀNH TRANG" if is_vi else "STORAGE & PERSONAL PACK"
	_train_hdr.text = ("KHO CHUNG TRÊN TÀU (%d / %d)" % [inventory_system.get_train_total_units(), inventory_system.get_train_storage_capacity()]) if is_vi else ("SHARED TRAIN STORAGE (%d / %d)" % [inventory_system.get_train_total_units(), inventory_system.get_train_storage_capacity()])
	_detail_hdr_lbl.text = "CHI TIẾT VẬT PHẨM" if is_vi else "ITEM DETAILS"

	var tab_labels := {
		"all": "Tất cả" if is_vi else "All",
		"food": "Thực phẩm" if is_vi else "Food",
		"medicine": "Y tế" if is_vi else "Medical",
		"tools": "Dụng cụ" if is_vi else "Tools",
		"materials": "Vật liệu" if is_vi else "Materials",
	}
	for fk in FILTER_KEYS:
		var tb: Button = _filter_btns.get(fk)
		if tb != null:
			tb.text = str(tab_labels[fk])
			UITheme.style_secondary_button(tb, UITheme.FONT_SMALL, fk == active_filter, 11, 5)

	if _receipt_box != null:
		_receipt_box.visible = (_last_receipt_text != "")
		if _last_receipt_text != "":
			_receipt_lbl.text = "%s: %s" % [tr("INV_RECEIPT_HDR"), _last_receipt_text]

	var max_kg := float(survivor_profile.carrying_capacity_kg) if survivor_profile != null else 24.0
	var used_kg: float = float(inventory_system.get_personal_weight_kg())
	var free_kg := maxf(0.0, max_kg - used_kg)
	_weight_lbl.text = ("HÀNH TRANG CÁ NHÂN — %.1f / %.1f kg" % [used_kg, max_kg]) if is_vi else ("PERSONAL PACK — %.1f / %.1f kg" % [used_kg, max_kg])
	_free_kg_lbl.text = ("Trống: %.1f kg" % free_kg) if is_vi else ("Free: %.1f kg" % free_kg)
	_weight_bar.max_value = maxf(1.0, max_kg)
	_weight_bar.value = clampf(used_kg, 0.0, max_kg)

	for c in _train_grid.get_children():
		_train_grid.remove_child(c)
		c.queue_free()
	for c in _personal_list.get_children():
		_personal_list.remove_child(c)
		c.queue_free()

	var train_shown := 0
	for iid_v in inventory_system.train_storage.keys():
		var iid := str(iid_v)
		var qty := int(inventory_system.train_storage[iid_v])
		if qty <= 0 or not _matches_filter(iid, active_filter):
			continue
		_add_train_grid_tile(iid, qty)
		train_shown += 1
	_train_empty_lbl.visible = (train_shown == 0)
	_train_empty_lbl.text = "Không có vật tư trong mục này." if is_vi else "No supplies in this category."

	var personal_shown := 0
	for iid_v in inventory_system.personal_inventory.keys():
		var iid := str(iid_v)
		var qty := int(inventory_system.personal_inventory[iid_v])
		if qty <= 0:
			continue
		_add_personal_card(iid, qty, is_vi)
		personal_shown += 1
	_personal_empty_lbl.visible = (personal_shown == 0)
	_personal_empty_lbl.text = "Ba lô cá nhân đang trống." if is_vi else "Personal pack is empty."

	_refresh_detail_pane(max_kg, used_kg, is_vi)


func _add_train_grid_tile(item_id: String, qty: int) -> void:
	var def: Dictionary = ItemDB.get_item(item_id)
	var is_sel := (item_id == selected_item_id)

	var card := PanelContainer.new()
	card.name = "TrainTile_%s" % item_id
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size = Vector2(104, 114)
	card.add_theme_stylebox_override("panel", UITheme.make_slot_card_style(is_sel, false, 7, 7, 2))
	_train_grid.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(vbox)

	var icon_layer := Control.new()
	icon_layer.custom_minimum_size = Vector2(0, 66)
	icon_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(icon_layer)

	var ic := IconDB.make_icon_rect(item_id, 64.0)
	ic.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	ic.offset_left = -32
	ic.offset_top = -32
	ic.offset_right = 32
	ic.offset_bottom = 32
	icon_layer.add_child(ic)

	var badge := PanelContainer.new()
	badge.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	badge.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.add_theme_stylebox_override("panel", UITheme.make_pill_style(Color(0.03, 0.03, 0.03, 0.90), UITheme.COLOR_BORDER_ASH, 2, 5, 1))
	icon_layer.add_child(badge)

	var qty_lbl := Label.new()
	qty_lbl.text = "x%d" % qty
	qty_lbl.add_theme_font_size_override("font_size", 12)
	qty_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_PRIMARY)
	qty_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.add_child(qty_lbl)

	var name_lbl := Label.new()
	name_lbl.text = str(def.get("name", item_id))
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_lbl.max_lines_visible = 2
	name_lbl.add_theme_font_size_override("font_size", 12)
	name_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_PRIMARY if is_sel else UITheme.COLOR_SEC_BTN_TEXT)
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(name_lbl)

	var hit_btn := Button.new()
	hit_btn.flat = true
	hit_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	hit_btn.focus_mode = Control.FOCUS_NONE
	hit_btn.pressed.connect(func() -> void:
		select_item(item_id)
	)
	card.add_child(hit_btn)


func _add_personal_card(item_id: String, qty: int, is_vi: bool) -> void:
	var def: Dictionary = ItemDB.get_item(item_id)
	var is_sel := (item_id == selected_item_id)
	var unit_w := float(def.get("weight", 0.5))

	var card := PanelContainer.new()
	card.name = "PersonalRow_%s" % item_id
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", UITheme.make_slot_card_style(is_sel, false, 8, 6, 2))
	_personal_list.add_child(card)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	card.add_child(row)

	var sel_btn := Button.new()
	sel_btn.flat = true
	sel_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sel_btn.custom_minimum_size = Vector2(0, 46)
	sel_btn.focus_mode = Control.FOCUS_NONE
	sel_btn.pressed.connect(func() -> void: select_item(item_id))
	row.add_child(sel_btn)

	var inner := HBoxContainer.new()
	inner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	inner.add_theme_constant_override("separation", 8)
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sel_btn.add_child(inner)

	var ic := IconDB.make_icon_rect(item_id, 42.0)
	inner.add_child(ic)

	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.alignment = BoxContainer.ALIGNMENT_CENTER
	tv.add_theme_constant_override("separation", 1)
	tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(tv)

	var nl := Label.new()
	nl.text = str(def.get("name", item_id))
	nl.clip_text = true
	nl.add_theme_font_size_override("font_size", 13)
	nl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_PRIMARY)
	tv.add_child(nl)

	var wl := Label.new()
	wl.text = "x%d  •  %.2f kg" % [qty, unit_w * float(qty)]
	wl.add_theme_font_size_override("font_size", 12)
	wl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_MUTED)
	tv.add_child(wl)

	var store_b := Button.new()
	store_b.text = "Cất" if is_vi else "Store"
	store_b.custom_minimum_size = Vector2(56, 34)
	UITheme.style_secondary_button(store_b, 12, false, 8, 4)
	store_b.pressed.connect(func() -> void:
		selected_item_id = item_id
		_transfer_selected_to_train()
	)
	row.add_child(store_b)


func _format_item_effects(def: Dictionary, is_vi: bool) -> String:
	var parts: Array[String] = []
	if float(def.get("health", 0.0)) > 0.0:
		parts.append(("+%.0f Máu" if is_vi else "+%.0f HP") % float(def["health"]))
	if float(def.get("infection", 0.0)) < 0.0:
		parts.append(("%.0f%% Nhiễm trùng" if is_vi else "%.0f%% Infection") % float(def["infection"]))
	if float(def.get("satiety", 0.0)) > 0.0:
		parts.append(("+%.0f%% No" if is_vi else "+%.0f%% Satiety") % float(def["satiety"]))
	if float(def.get("hydration", 0.0)) > 0.0:
		parts.append(("+%.0f%% Nước" if is_vi else "+%.0f%% Water") % float(def["hydration"]))
	if float(def.get("energy", 0.0)) > 0.0:
		parts.append(("+%.0f%% Thể lực" if is_vi else "+%.0f%% Stamina") % float(def["energy"]))
	if float(def.get("morale", 0.0)) > 0.0:
		parts.append(("+%.0f Tinh thần" if is_vi else "+%.0f Morale") % float(def["morale"]))
	if float(def.get("temp_boost", 0.0)) > 0.0:
		parts.append(("+%.1f°C Thân nhiệt" if is_vi else "+%.1f°C Warmth") % float(def["temp_boost"]))
	if float(def.get("melee_damage", 0.0)) > 0.0:
		parts.append(("Cận chiến: %.0f sát thương" if is_vi else "Melee: %.0f DMG") % float(def["melee_damage"]))
	if float(def.get("firearm_damage", 0.0)) > 0.0:
		var req_ammo := ItemDB.get_localized_name(str(def.get("ammo_type", "ammo_9mm")))
		parts.append(("Hỏa lực: %.0f sát thương (Cần %s)" if is_vi else "Firearm: %.0f DMG (Uses %s)") % [float(def["firearm_damage"]), req_ammo])
	if bool(def.get("equipable_expedition", false)):
		parts.append("Trang bị thám hiểm" if is_vi else "Expedition Gear")
	if parts.is_empty():
		return "Vật tư dự trữ & Chế tạo trên tàu" if is_vi else "Train supply & crafting material"
	return " • ".join(parts)


func _refresh_detail_pane(max_kg: float, used_kg: float, is_vi: bool) -> void:
	_use_btn.text = "SỬ DỤNG" if is_vi else "USE ITEM"
	_take_btn.text = "LẤY VÀO BA LÔ" if is_vi else "TAKE TO PACK"
	_store_btn.text = "CẤT VÀO KHO" if is_vi else "STORE TO TRAIN"

	if selected_item_id == "" or not ItemDB.ITEMS.has(selected_item_id):
		_detail_icon_rect.texture = null
		_detail_name_lbl.text = "Chưa chọn vật phẩm" if is_vi else "No Item Selected"
		_detail_meta_lbl.text = "—"
		_detail_effect_lbl.text = ""
		_detail_desc_lbl.text = "Chạm vào một ô vật tư bên trái hoặc trong hành trang để xem chi tiết." if is_vi else "Tap any item tile to inspect its stats and transfer options."
		_use_btn.visible = true
		_use_btn.disabled = true
		_take_btn.disabled = true
		_store_btn.disabled = true
		return

	var def: Dictionary = ItemDB.get_item(selected_item_id)
	var t_qty: int = int(inventory_system.get_train_qty(selected_item_id))
	var p_qty: int = int(inventory_system.get_personal_qty(selected_item_id))
	var unit_w := float(def.get("weight", 0.5))
	var is_cons := bool(def.get("consumable", false))

	_detail_icon_rect.texture = IconDB.get_icon(selected_item_id)
	_detail_name_lbl.text = str(def.get("name", selected_item_id))
	_detail_meta_lbl.text = (
		"%.2f kg  |  Kho tàu: x%d  •  Ba lô: x%d" % [unit_w, t_qty, p_qty]
	) if is_vi else (
		"%.2f kg  |  Train: x%d  •  Pack: x%d" % [unit_w, t_qty, p_qty]
	)
	_detail_effect_lbl.text = _format_item_effects(def, is_vi)
	_detail_desc_lbl.text = str(def.get("description", ""))

	_use_btn.visible = is_cons
	_use_btn.disabled = (not is_cons) or ((t_qty + p_qty) <= 0)
	_take_btn.disabled = (t_qty <= 0) or (used_kg + unit_w > max_kg + 0.01)
	_store_btn.disabled = (p_qty <= 0)


func _use_selected_item() -> void:
	if inventory_system == null or selected_item_id == "":
		return
	var def: Dictionary = ItemDB.get_item(selected_item_id)
	if not bool(def.get("consumable", false)):
		return
	var before_s: int = inventory_system.get_train_qty(selected_item_id)
	var before_p: int = inventory_system.get_personal_qty(selected_item_id)
	item_used.emit(selected_item_id)
	var after_s: int = inventory_system.get_train_qty(selected_item_id)
	var after_p: int = inventory_system.get_personal_qty(selected_item_id)
	var pool_lbl := tr("INV_POOL_PERSONAL") if after_p < before_p else tr("INV_POOL_SHARED")
	var bq := before_p if after_p < before_p else before_s
	var aq := after_p if after_p < before_p else after_s
	if aq != bq:
		show_transaction_receipt(selected_item_id, "%s: -1  •  %s: %d → %d" % [str(def.get("name", selected_item_id)), pool_lbl, bq, aq])
	else:
		refresh_lists()


func _transfer_selected_to_personal() -> void:
	if inventory_system == null or selected_item_id == "":
		return
	var def: Dictionary = ItemDB.get_item(selected_item_id)
	var max_kg := float(survivor_profile.carrying_capacity_kg) if survivor_profile != null else 24.0
	var bs: int = inventory_system.get_train_qty(selected_item_id)
	var bp: int = inventory_system.get_personal_qty(selected_item_id)
	if inventory_system.transfer_to_personal(selected_item_id, 1, max_kg):
		show_transaction_receipt(selected_item_id, "%s: %s %d → %d, %s %d → %d" % [
			str(def.get("name", selected_item_id)),
			tr("INV_POOL_SHARED"), bs, inventory_system.get_train_qty(selected_item_id),
			tr("INV_POOL_PERSONAL"), bp, inventory_system.get_personal_qty(selected_item_id),
		])
	else:
		refresh_lists()


func _transfer_selected_to_train() -> void:
	if inventory_system == null or selected_item_id == "":
		return
	var def: Dictionary = ItemDB.get_item(selected_item_id)
	var bs: int = inventory_system.get_train_qty(selected_item_id)
	var bp: int = inventory_system.get_personal_qty(selected_item_id)
	if inventory_system.transfer_to_train(selected_item_id, 1):
		show_transaction_receipt(selected_item_id, "%s: %s %d → %d, %s %d → %d" % [
			str(def.get("name", selected_item_id)),
			tr("INV_POOL_PERSONAL"), bp, inventory_system.get_personal_qty(selected_item_id),
			tr("INV_POOL_SHARED"), bs, inventory_system.get_train_qty(selected_item_id),
		])
	else:
		refresh_lists()


func _build_ui() -> void:
	UITheme.make_modal_backdrop(self)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 18)
	add_child(margin)

	_main_panel = PanelContainer.new()
	_main_panel.name = "MonochromeInventoryModal"
	_main_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_main_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_main_panel.add_theme_stylebox_override("panel", UITheme.make_monochrome_panel(18, 14, 2))
	margin.add_child(_main_panel)

	UITheme.attach_graphite_grain_overlay(_main_panel)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 10)
	_main_panel.add_child(root_v)

	# Top Bar: Title + Filter Tabs + Close X
	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 8)
	root_v.add_child(top_bar)

	_title_lbl = Label.new()
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_lbl.add_theme_font_size_override("font_size", UITheme.FONT_TITLE)
	_title_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_PRIMARY)
	top_bar.add_child(_title_lbl)

	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 6)
	top_bar.add_child(tab_row)
	for fk in FILTER_KEYS:
		var f_id := str(fk)
		var tb := Button.new()
		tb.name = "FilterTab_%s" % f_id
		tb.custom_minimum_size = Vector2(84, 34)
		UITheme.style_secondary_button(tb, UITheme.FONT_SMALL, f_id == "all", 11, 5)
		tb.pressed.connect(func() -> void: set_category_filter(f_id))
		tab_row.add_child(tb)
		_filter_btns[f_id] = tb

	_close_btn = Button.new()
	_close_btn.text = "✕"
	_close_btn.custom_minimum_size = Vector2(40, 34)
	UITheme.style_secondary_button(_close_btn, UITheme.FONT_BODY, false, 10, 4)
	_close_btn.pressed.connect(close_inventory)
	top_bar.add_child(_close_btn)

	var sep := ColorRect.new()
	sep.custom_minimum_size = Vector2(0, 1)
	sep.color = UITheme.COLOR_BORDER_ASH
	root_v.add_child(sep)

	# Concise Before->After Transaction Receipt Strip (Monochrome)
	_receipt_box = PanelContainer.new()
	_receipt_box.visible = false
	_receipt_box.add_theme_stylebox_override("panel", UITheme.make_slot_card_style(false, false, 10, 6, 2))
	root_v.add_child(_receipt_box)

	_receipt_lbl = Label.new()
	_receipt_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_receipt_lbl.add_theme_font_size_override("font_size", UITheme.FONT_SMALL)
	_receipt_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_PRIMARY)
	_receipt_box.add_child(_receipt_lbl)

	# 3-Column Responsive Body (Zero Horizontal Scrollbars)
	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 14)
	root_v.add_child(cols)

	# --- COLUMN 1 (LEFT 42%): KHO CHUNG TRÊN TÀU (3-column square icon card grid) ---
	var left_panel := PanelContainer.new()
	left_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_panel.size_flags_stretch_ratio = 1.32
	left_panel.add_theme_stylebox_override("panel", UITheme.make_monochrome_panel(12, 10, 2, UITheme.COLOR_BORDER_ASH, Color(0.045, 0.045, 0.045, 0.96)))
	cols.add_child(left_panel)

	var left_v := VBoxContainer.new()
	left_v.add_theme_constant_override("separation", 8)
	left_panel.add_child(left_v)

	_train_hdr = Label.new()
	_train_hdr.add_theme_font_size_override("font_size", UITheme.FONT_LABEL)
	_train_hdr.add_theme_color_override("font_color", UITheme.COLOR_TEXT_PRIMARY)
	left_v.add_child(_train_hdr)

	var l_scroll := ScrollContainer.new()
	l_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	l_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left_v.add_child(l_scroll)

	var l_scroll_v := VBoxContainer.new()
	l_scroll_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l_scroll.add_child(l_scroll_v)

	_train_grid = GridContainer.new()
	_train_grid.name = "SharedStorageGrid"
	_train_grid.columns = 3
	_train_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_train_grid.add_theme_constant_override("h_separation", 8)
	_train_grid.add_theme_constant_override("v_separation", 8)
	l_scroll_v.add_child(_train_grid)

	_train_empty_lbl = Label.new()
	_train_empty_lbl.visible = false
	_train_empty_lbl.add_theme_font_size_override("font_size", UITheme.FONT_SMALL)
	_train_empty_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_MUTED)
	l_scroll_v.add_child(_train_empty_lbl)

	# --- COLUMN 2 (MIDDLE 30%): HÀNH TRANG CÁ NHÂN ---
	var mid_panel := PanelContainer.new()
	mid_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid_panel.size_flags_stretch_ratio = 0.96
	mid_panel.add_theme_stylebox_override("panel", UITheme.make_monochrome_panel(12, 10, 2, UITheme.COLOR_BORDER_ASH, Color(0.045, 0.045, 0.045, 0.96)))
	cols.add_child(mid_panel)

	var mid_v := VBoxContainer.new()
	mid_v.add_theme_constant_override("separation", 7)
	mid_panel.add_child(mid_v)

	var w_hdr_row := HBoxContainer.new()
	mid_v.add_child(w_hdr_row)

	_weight_lbl = Label.new()
	_weight_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_weight_lbl.add_theme_font_size_override("font_size", UITheme.FONT_LABEL)
	_weight_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_PRIMARY)
	w_hdr_row.add_child(_weight_lbl)

	_free_kg_lbl = Label.new()
	_free_kg_lbl.add_theme_font_size_override("font_size", UITheme.FONT_SMALL)
	_free_kg_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_MUTED)
	w_hdr_row.add_child(_free_kg_lbl)

	_weight_bar = ProgressBar.new()
	UITheme.style_monochrome_progress_bar(_weight_bar, false, Vector2(0, 8))
	mid_v.add_child(_weight_bar)

	var m_scroll := ScrollContainer.new()
	m_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	m_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	mid_v.add_child(m_scroll)

	_personal_list = VBoxContainer.new()
	_personal_list.name = "PersonalPackList"
	_personal_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_personal_list.add_theme_constant_override("separation", 6)
	m_scroll.add_child(_personal_list)

	_personal_empty_lbl = Label.new()
	_personal_empty_lbl.visible = false
	_personal_empty_lbl.add_theme_font_size_override("font_size", UITheme.FONT_SMALL)
	_personal_empty_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_MUTED)
	mid_v.add_child(_personal_empty_lbl)

	# --- COLUMN 3 (RIGHT 28%): CHI TIẾT VẬT PHẨM ---
	var right_panel := PanelContainer.new()
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_panel.size_flags_stretch_ratio = 0.88
	right_panel.add_theme_stylebox_override("panel", UITheme.make_monochrome_panel(14, 12, 2, UITheme.COLOR_BORDER_ASH, Color(0.052, 0.052, 0.052, 0.98)))
	cols.add_child(right_panel)

	var right_v := VBoxContainer.new()
	right_v.add_theme_constant_override("separation", 8)
	right_panel.add_child(right_v)

	_detail_hdr_lbl = Label.new()
	_detail_hdr_lbl.add_theme_font_size_override("font_size", UITheme.FONT_LABEL)
	_detail_hdr_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_MUTED)
	right_v.add_child(_detail_hdr_lbl)

	var art_frame := PanelContainer.new()
	art_frame.custom_minimum_size = Vector2(0, 114)
	art_frame.add_theme_stylebox_override("panel", UITheme.make_monochrome_panel(8, 8, 2, UITheme.COLOR_BORDER_ASH, UITheme.COLOR_BAR_TRACK))
	right_v.add_child(art_frame)

	var art_center := CenterContainer.new()
	art_frame.add_child(art_center)

	_detail_icon_rect = TextureRect.new()
	_detail_icon_rect.custom_minimum_size = Vector2(96, 96)
	_detail_icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_detail_icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art_center.add_child(_detail_icon_rect)

	_detail_name_lbl = Label.new()
	_detail_name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_name_lbl.add_theme_font_size_override("font_size", UITheme.FONT_SUBTITLE)
	_detail_name_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_PRIMARY)
	right_v.add_child(_detail_name_lbl)

	_detail_meta_lbl = Label.new()
	_detail_meta_lbl.add_theme_font_size_override("font_size", UITheme.FONT_SMALL)
	_detail_meta_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_MUTED)
	right_v.add_child(_detail_meta_lbl)

	_detail_effect_lbl = Label.new()
	_detail_effect_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_effect_lbl.add_theme_font_size_override("font_size", UITheme.FONT_SMALL)
	_detail_effect_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_PRIMARY)
	right_v.add_child(_detail_effect_lbl)

	_detail_desc_lbl = Label.new()
	_detail_desc_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_desc_lbl.add_theme_font_size_override("font_size", UITheme.FONT_SMALL)
	_detail_desc_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_SECONDARY)
	right_v.add_child(_detail_desc_lbl)

	_use_btn = Button.new()
	_use_btn.name = "UseConsumableButton"
	_use_btn.custom_minimum_size = Vector2(0, 42)
	UITheme.style_primary_cta(_use_btn, UITheme.FONT_BODY, 14, 8)
	_use_btn.pressed.connect(_use_selected_item)
	right_v.add_child(_use_btn)

	_take_btn = Button.new()
	_take_btn.name = "TakeToBackpackButton"
	_take_btn.custom_minimum_size = Vector2(0, 38)
	UITheme.style_secondary_button(_take_btn, UITheme.FONT_LABEL, false, 14, 7)
	_take_btn.pressed.connect(_transfer_selected_to_personal)
	right_v.add_child(_take_btn)

	_store_btn = Button.new()
	_store_btn.name = "StoreToTrainButton"
	_store_btn.custom_minimum_size = Vector2(0, 38)
	UITheme.style_secondary_button(_store_btn, UITheme.FONT_LABEL, false, 14, 7)
	_store_btn.pressed.connect(_transfer_selected_to_train)
	right_v.add_child(_store_btn)
