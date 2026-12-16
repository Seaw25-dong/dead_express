extends Control

# Original Survival Construction Catalog & Placement Control UI for DEAD EXPRESS V0.5.3 (Section 14).
# Inspired qualitatively by serious survival workshop layouts (left category/object grid,
# right preview image + function + material costs vs available stock + duration + footprint + Place CTA).
# Switches seamlessly into unobtrusive Bottom Placement Mode HUD (Carriage/Floor picker, Nudge Left/Right, Confirm/Cancel).

signal place_preview_requested(item_id: String, car_id: String, floor_idx: int)
signal preview_target_changed(car_id: String, floor_idx: int)
signal preview_nudge_requested(delta_x: float)
signal placement_confirmed
signal placement_cancelled
signal closed

const Catalog := preload("res://data/construction_catalog.gd")
const ItemDB := preload("res://data/item_database.gd")

var _inv: Node
var _train_assembly: Node
var _construction_mgr: Node
var _selected_cat: String = "all"
var _selected_item_id: String = "basic_workbench"
var _selected_car_id: String = "carriage_2"
var _selected_floor: int = 0
var _placement_mode: bool = false

# Catalog modal widgets
var _catalog_backdrop: ColorRect
var _catalog_center: CenterContainer
var _title_lbl: Label
var _cat_row: HBoxContainer
var _item_grid: GridContainer
var _preview_img: TextureRect
var _item_name_lbl: Label
var _item_desc_lbl: Label
var _item_meta_lbl: Label
var _item_mats_lbl: Label
var _car_picker_row: HBoxContainer
var _floor_1_btn: Button
var _floor_2_btn: Button
var _place_btn: Button
var _close_btn: Button

# Active 3D Placement Bar (non-blocking bottom bar while previewing translucent 3D model in train!)
var _place_bar: PanelContainer
var _place_status_lbl: Label
var _place_car_row: HBoxContainer
var _place_f1_btn: Button
var _place_f2_btn: Button
var _nudge_left_btn: Button
var _nudge_right_btn: Button
var _confirm_place_btn: Button
var _cancel_place_btn: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_build_ui()


func open_catalog(inv: Node, train_asm: Node, constr_mgr: Node, initial_car_id: String = "carriage_2", initial_floor: int = 0) -> void:
	_inv = inv
	_train_assembly = train_asm
	_construction_mgr = constr_mgr
	_selected_car_id = initial_car_id if (initial_car_id != "" and initial_car_id != "locomotive") else "carriage_2"
	_selected_floor = clampi(initial_floor, 0, 1)
	_placement_mode = false
	_catalog_backdrop.visible = true
	_catalog_center.visible = true
	_place_bar.visible = false
	_refresh_catalog()
	visible = true


func enter_placement_hud(item_id: String, car_id: String, floor_idx: int) -> void:
	_selected_item_id = item_id
	_selected_car_id = car_id
	_selected_floor = clampi(floor_idx, 0, 1)
	_placement_mode = true
	_catalog_backdrop.visible = false
	_catalog_center.visible = false
	_place_bar.visible = true
	visible = true
	refresh_placement_hud()


func close_panel() -> void:
	_placement_mode = false
	_catalog_backdrop.visible = false
	_catalog_center.visible = false
	_place_bar.visible = false
	visible = false
	closed.emit()


func is_in_placement_mode() -> bool:
	return visible and _placement_mode


func refresh_placement_hud() -> void:
	if not _placement_mode or _construction_mgr == null:
		return
	var iname := Catalog.get_localized_name(_selected_item_id)
	var cname: String = str(_train_assembly.get_carriage_display_name(_selected_car_id)) if _train_assembly != null else _selected_car_id
	var fl_txt := tr("HUD_FLOOR_2F_LONG") if _selected_floor == 1 else tr("HUD_FLOOR_1F_LONG")
	var valid := bool(_construction_mgr.preview_valid)
	var reason := str(_construction_mgr.preview_reason)
	_place_status_lbl.text = "%s  •  %s (%s)  —  %s" % [iname, cname, fl_txt, reason]
	_place_status_lbl.add_theme_color_override("font_color", Color(0.54, 0.94, 0.62) if valid else Color(0.98, 0.50, 0.42))
	_confirm_place_btn.text = tr("BUILD_CONFIRM_BTN")
	_confirm_place_btn.disabled = not valid
	_cancel_place_btn.text = tr("HUD_CTX_CANCEL")
	_place_f1_btn.text = tr("HUD_FLOOR_1F_LONG")
	_place_f2_btn.text = tr("HUD_FLOOR_2F_LONG")
	_place_f1_btn.modulate = Color(1.0, 0.88, 0.56) if _selected_floor == 0 else Color(0.80, 0.82, 0.86)
	_place_f2_btn.modulate = Color(1.0, 0.88, 0.56) if _selected_floor == 1 else Color(0.80, 0.82, 0.86)
	_rebuild_car_buttons(_place_car_row, true)


func _refresh_catalog() -> void:
	_title_lbl.text = tr("BUILD_TITLE")
	_close_btn.text = tr("BTN_CLOSE")

	for c in _cat_row.get_children():
		c.queue_free()
	for cat in Catalog.CATEGORIES:
		var cid := str(cat["id"])
		var b := Button.new()
		b.text = tr(str(cat["tr_key"]))
		b.custom_minimum_size = Vector2(0, 32)
		b.modulate = Color(1.0, 0.86, 0.56) if cid == _selected_cat else Color(0.82, 0.84, 0.88)
		b.pressed.connect(func() -> void:
			_selected_cat = cid
			_refresh_catalog()
		)
		_cat_row.add_child(b)

	for c in _item_grid.get_children():
		c.queue_free()
	var items := Catalog.get_items_by_category(_selected_cat)
	var sel_in_cat := false
	for d in items:
		if str(d["id"]) == _selected_item_id:
			sel_in_cat = true
			break
	if not sel_in_cat and not items.is_empty():
		_selected_item_id = str(items[0]["id"])

	for d in items:
		var oid := str(d["id"])
		var afford: bool = _construction_mgr.can_afford(oid) if _construction_mgr != null else true
		var b := Button.new()
		b.text = Catalog.get_localized_name(oid)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(180, 38)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.modulate = Color(1.0, 0.88, 0.56) if oid == _selected_item_id else (Color(0.86, 0.90, 0.86) if afford else Color(0.62, 0.60, 0.60))
		b.pressed.connect(func() -> void:
			_selected_item_id = oid
			_refresh_catalog()
		)
		_item_grid.add_child(b)

	_refresh_selected_detail()


func _refresh_selected_detail() -> void:
	var def: Dictionary = Catalog.get_item(_selected_item_id)
	if def.is_empty():
		return
	var is_vi := TranslationServer.get_locale().begins_with("vi")
	_item_name_lbl.text = Catalog.get_localized_name(_selected_item_id)
	_item_desc_lbl.text = Catalog.get_localized_desc(_selected_item_id)
	var tp := str(def.get("thumb", ""))
	if tp != "" and ResourceLoader.exists(tp):
		_preview_img.texture = load(tp) as Texture2D

	var fp: Vector3 = def["footprint"]
	var dur := float(def.get("build_sec", 5.0))
	var max_lv := int(def.get("max_level", 2))
	if is_vi:
		_item_meta_lbl.text = "Kích thước: %.1fm × %.1fm  •  Thời gian xây: %.1fs  •  Cấp nâng tối đa: %d (Mô hình thử nghiệm tạm thời)" % [fp.x, fp.y, dur, max_lv]
	else:
		_item_meta_lbl.text = "Footprint: %.1fm × %.1fm  •  Build Time: %.1fs  •  Max Upgrade Lv: %d (Temporary 3D Prototype)" % [fp.x, fp.y, dur, max_lv]

	var mlines: Array[String] = [tr("BUILD_MATERIALS_HDR") + ":"]
	var mats: Dictionary = def.get("materials", {})
	var afford := true
	for mid in mats.keys():
		var need := int(mats[mid])
		var have: int = int(_inv.get_total_qty(str(mid))) if _inv != null else 0
		if have < need:
			afford = false
		var mname := str(ItemDB.get_item(str(mid)).get("name", mid))
		var mark := "✓" if have >= need else "✗"
		mlines.append("  %s %s: %d / %d" % [mark, mname, have, need])
	_item_mats_lbl.text = "\n".join(mlines)
	_item_mats_lbl.add_theme_color_override("font_color", Color(0.78, 0.92, 0.78) if afford else Color(0.95, 0.62, 0.48))

	_rebuild_car_buttons(_car_picker_row, false)
	_floor_1_btn.text = tr("HUD_FLOOR_1F_LONG")
	_floor_2_btn.text = tr("HUD_FLOOR_2F_LONG")
	_floor_1_btn.modulate = Color(1.0, 0.88, 0.56) if _selected_floor == 0 else Color(0.80, 0.82, 0.86)
	_floor_2_btn.modulate = Color(1.0, 0.88, 0.56) if _selected_floor == 1 else Color(0.80, 0.82, 0.86)

	_place_btn.text = tr("BUILD_PREVIEW_BTN")
	_place_btn.disabled = not afford


func _rebuild_car_buttons(row: HBoxContainer, live_preview: bool) -> void:
	for c in row.get_children():
		c.queue_free()
	if _train_assembly == null:
		return
	for cid in _train_assembly.get_car_order():
		var car_id := str(cid)
		var info: Dictionary = _train_assembly.get_car_info(car_id)
		if not bool(info.get("customizable", false)):
			continue
		var b := Button.new()
		b.text = str(_train_assembly.get_carriage_short_code(car_id))
		b.custom_minimum_size = Vector2(44, 34)
		b.modulate = Color(1.0, 0.88, 0.56) if car_id == _selected_car_id else Color(0.82, 0.84, 0.86)
		b.pressed.connect(func() -> void:
			_selected_car_id = car_id
			if live_preview:
				preview_target_changed.emit(_selected_car_id, _selected_floor)
				refresh_placement_hud()
			else:
				_refresh_selected_detail()
		)
		row.add_child(b)


func _build_ui() -> void:
	# 1. Modal Catalog View
	_catalog_backdrop = ColorRect.new()
	_catalog_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_catalog_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_catalog_backdrop.color = Color(0.02, 0.024, 0.03, 0.84)
	_catalog_backdrop.visible = false
	add_child(_catalog_backdrop)

	_catalog_center = CenterContainer.new()
	_catalog_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_catalog_center.visible = false
	add_child(_catalog_center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(760, 440)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.055, 0.058, 0.064, 0.98)
	st.border_color = Color(0.68, 0.58, 0.42, 0.86)
	st.set_border_width_all(1)
	st.border_width_left = 4
	st.set_corner_radius_all(3)
	st.set_content_margin_all(14)
	panel.add_theme_stylebox_override("panel", st)
	_catalog_center.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	panel.add_child(vb)

	var hdr := HBoxContainer.new()
	vb.add_child(hdr)
	_title_lbl = Label.new()
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_lbl.add_theme_font_size_override("font_size", 17)
	_title_lbl.add_theme_color_override("font_color", Color(0.95, 0.86, 0.64))
	hdr.add_child(_title_lbl)
	var xb := Button.new()
	xb.text = "X"
	xb.custom_minimum_size = Vector2(40, 32)
	xb.pressed.connect(close_panel)
	hdr.add_child(xb)

	var cat_scroll := ScrollContainer.new()
	cat_scroll.custom_minimum_size = Vector2(0, 38)
	cat_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(cat_scroll)
	_cat_row = HBoxContainer.new()
	_cat_row.add_theme_constant_override("separation", 6)
	cat_scroll.add_child(_cat_row)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	vb.add_child(body)

	# Left: Object Grid
	var lscroll := ScrollContainer.new()
	lscroll.custom_minimum_size = Vector2(360, 260)
	lscroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(lscroll)
	_item_grid = GridContainer.new()
	_item_grid.columns = 2
	_item_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_item_grid.add_theme_constant_override("h_separation", 6)
	_item_grid.add_theme_constant_override("v_separation", 6)
	lscroll.add_child(_item_grid)

	# Right: Preview + Details + Carriage/Floor target + Place CTA
	var rcol := VBoxContainer.new()
	rcol.custom_minimum_size = Vector2(340, 0)
	rcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rcol.add_theme_constant_override("separation", 6)
	body.add_child(rcol)

	var top_d := HBoxContainer.new()
	top_d.add_theme_constant_override("separation", 10)
	rcol.add_child(top_d)

	_preview_img = TextureRect.new()
	_preview_img.custom_minimum_size = Vector2(88, 88)
	_preview_img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview_img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	top_d.add_child(_preview_img)

	var dtxt := VBoxContainer.new()
	dtxt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_d.add_child(dtxt)
	_item_name_lbl = Label.new()
	_item_name_lbl.add_theme_font_size_override("font_size", 15)
	_item_name_lbl.add_theme_color_override("font_color", Color(0.96, 0.92, 0.80))
	dtxt.add_child(_item_name_lbl)
	_item_desc_lbl = Label.new()
	_item_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_item_desc_lbl.add_theme_font_size_override("font_size", 11)
	_item_desc_lbl.add_theme_color_override("font_color", Color(0.82, 0.84, 0.84))
	dtxt.add_child(_item_desc_lbl)

	_item_meta_lbl = Label.new()
	_item_meta_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_item_meta_lbl.add_theme_font_size_override("font_size", 10)
	_item_meta_lbl.add_theme_color_override("font_color", Color(0.76, 0.78, 0.80))
	rcol.add_child(_item_meta_lbl)

	_item_mats_lbl = Label.new()
	_item_mats_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_item_mats_lbl.add_theme_font_size_override("font_size", 11)
	rcol.add_child(_item_mats_lbl)

	_car_picker_row = HBoxContainer.new()
	_car_picker_row.add_theme_constant_override("separation", 4)
	rcol.add_child(_car_picker_row)

	var fl_row := HBoxContainer.new()
	fl_row.add_theme_constant_override("separation", 6)
	rcol.add_child(fl_row)
	_floor_1_btn = Button.new()
	_floor_1_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_floor_1_btn.custom_minimum_size = Vector2(0, 34)
	_floor_1_btn.pressed.connect(func() -> void: _selected_floor = 0; _refresh_selected_detail())
	fl_row.add_child(_floor_1_btn)
	_floor_2_btn = Button.new()
	_floor_2_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_floor_2_btn.custom_minimum_size = Vector2(0, 34)
	_floor_2_btn.pressed.connect(func() -> void: _selected_floor = 1; _refresh_selected_detail())
	fl_row.add_child(_floor_2_btn)

	var act_row := HBoxContainer.new()
	act_row.add_theme_constant_override("separation", 8)
	rcol.add_child(act_row)
	_place_btn = Button.new()
	_place_btn.name = "PreviewPlacementButton"
	_place_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_place_btn.custom_minimum_size = Vector2(0, 40)
	_place_btn.modulate = Color(1.0, 0.92, 0.66)
	_place_btn.pressed.connect(func() -> void:
		place_preview_requested.emit(_selected_item_id, _selected_car_id, _selected_floor)
	)
	act_row.add_child(_place_btn)

	_close_btn = Button.new()
	_close_btn.custom_minimum_size = Vector2(96, 40)
	_close_btn.pressed.connect(close_panel)
	act_row.add_child(_close_btn)

	# 2. Dedicated Non-Blocking Bottom 3D Placement Control Bar (Section 14)
	_place_bar = PanelContainer.new()
	_place_bar.name = "PlacementControlBar"
	_place_bar.visible = false
	_place_bar.mouse_filter = Control.MOUSE_FILTER_STOP
	_place_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_place_bar.offset_left = 40
	_place_bar.offset_right = -40
	_place_bar.offset_top = -126
	_place_bar.offset_bottom = -12
	var pst := StyleBoxFlat.new()
	pst.bg_color = Color(0.045, 0.050, 0.058, 0.94)
	pst.border_color = Color(0.84, 0.72, 0.44, 0.90)
	pst.set_border_width_all(1)
	pst.border_width_top = 3
	pst.set_corner_radius_all(4)
	pst.set_content_margin_all(10)
	_place_bar.add_theme_stylebox_override("panel", pst)
	add_child(_place_bar)

	var pvb := VBoxContainer.new()
	pvb.add_theme_constant_override("separation", 6)
	_place_bar.add_child(pvb)

	_place_status_lbl = Label.new()
	_place_status_lbl.add_theme_font_size_override("font_size", 12)
	pvb.add_child(_place_status_lbl)

	var prow1 := HBoxContainer.new()
	prow1.add_theme_constant_override("separation", 8)
	pvb.add_child(prow1)
	_place_car_row = HBoxContainer.new()
	_place_car_row.add_theme_constant_override("separation", 4)
	prow1.add_child(_place_car_row)
	_place_f1_btn = Button.new()
	_place_f1_btn.custom_minimum_size = Vector2(68, 36)
	_place_f1_btn.pressed.connect(func() -> void: _selected_floor = 0; preview_target_changed.emit(_selected_car_id, 0); refresh_placement_hud())
	prow1.add_child(_place_f1_btn)
	_place_f2_btn = Button.new()
	_place_f2_btn.custom_minimum_size = Vector2(68, 36)
	_place_f2_btn.pressed.connect(func() -> void: _selected_floor = 1; preview_target_changed.emit(_selected_car_id, 1); refresh_placement_hud())
	prow1.add_child(_place_f2_btn)

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prow1.add_child(sp)

	_nudge_left_btn = Button.new()
	_nudge_left_btn.text = "◀ -0.8m"
	_nudge_left_btn.custom_minimum_size = Vector2(78, 38)
	_nudge_left_btn.pressed.connect(func() -> void: preview_nudge_requested.emit(-0.80); refresh_placement_hud())
	prow1.add_child(_nudge_left_btn)

	_nudge_right_btn = Button.new()
	_nudge_right_btn.text = "+0.8m ▶"
	_nudge_right_btn.custom_minimum_size = Vector2(78, 38)
	_nudge_right_btn.pressed.connect(func() -> void: preview_nudge_requested.emit(0.80); refresh_placement_hud())
	prow1.add_child(_nudge_right_btn)

	_confirm_place_btn = Button.new()
	_confirm_place_btn.name = "ConfirmPlacementButton"
	_confirm_place_btn.custom_minimum_size = Vector2(130, 38)
	_confirm_place_btn.modulate = Color(0.68, 0.96, 0.72)
	_confirm_place_btn.pressed.connect(func() -> void: placement_confirmed.emit())
	prow1.add_child(_confirm_place_btn)

	_cancel_place_btn = Button.new()
	_cancel_place_btn.custom_minimum_size = Vector2(80, 38)
	_cancel_place_btn.pressed.connect(func() -> void: placement_cancelled.emit())
	prow1.add_child(_cancel_place_btn)
