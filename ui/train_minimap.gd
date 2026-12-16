extends PanelContainer

# Polished Collapsible 8-Unit Interactive Train Minimap for DEAD EXPRESS V0.5.3.1 (Section 12).
# Displays all 8 railway units in exact Left -> Right order:
#   [T7] [T6] [T5] [T4] [T3] [T2] [T1] [ĐM ->]
# - Tapping a carriage smoothly pans camera to that carriage (NEVER teleports the survivor!).
# - Clearly distinguishes Viewed Carriage, Selected Carriage, Survivor Location + Floor, and Active Tasks
#   using distinct styleboxes & high-contrast typography without overlapping labels.

signal carriage_selected(car_id: String)
signal focus_survivor_requested
signal overview_requested
signal previous_cam_requested
signal rename_carriage_requested(car_id: String, new_name: String)

var _expanded: bool = false
var _toggle_btn: Button
var _body_box: VBoxContainer
var _units_row: HBoxContainer
var _info_lbl: Label
var _surv_lbl: Label
var _legend_lbl: Label
var _rename_row: HBoxContainer
var _rename_edit: LineEdit
var _rename_btn: Button
var _prev_cam_btn: Button
var _car_btns: Dictionary = {}  # car_id -> Button
var _selected_car_id: String = "living_double_decker"

var _st_default: StyleBoxFlat
var _st_viewed: StyleBoxFlat
var _st_selected: StyleBoxFlat
var _st_survivor: StyleBoxFlat


func _ready() -> void:
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.04, 0.046, 0.056, 0.92)
	st.border_color = Color(0.64, 0.56, 0.42, 0.78)
	st.set_border_width_all(1)
	st.border_width_left = 3
	st.set_corner_radius_all(4)
	st.set_content_margin_all(8)
	add_theme_stylebox_override("panel", st)
	_init_unit_styles()
	_build_ui()


func _init_unit_styles() -> void:
	_st_default = StyleBoxFlat.new()
	_st_default.bg_color = Color(0.08, 0.09, 0.105, 0.94)
	_st_default.border_color = Color(0.42, 0.45, 0.48, 0.65)
	_st_default.set_border_width_all(1)
	_st_default.set_corner_radius_all(3)
	_st_default.content_margin_left = 6
	_st_default.content_margin_right = 6

	_st_viewed = _st_default.duplicate()
	_st_viewed.bg_color = Color(0.22, 0.17, 0.08, 0.96)
	_st_viewed.border_color = Color(0.96, 0.78, 0.40, 0.98)
	_st_viewed.set_border_width_all(2)

	_st_selected = _st_default.duplicate()
	_st_selected.bg_color = Color(0.14, 0.135, 0.12, 0.96)
	_st_selected.border_color = Color(0.88, 0.86, 0.78, 0.90)
	_st_selected.set_border_width_all(2)

	_st_survivor = _st_default.duplicate()
	_st_survivor.bg_color = Color(0.08, 0.18, 0.12, 0.96)
	_st_survivor.border_color = Color(0.46, 0.88, 0.58, 0.96)
	_st_survivor.set_border_width_all(2)


func set_expanded(exp: bool) -> void:
	_expanded = exp
	if _body_box != null:
		_body_box.visible = _expanded
	if _toggle_btn != null:
		_toggle_btn.text = tr("MINIMAP_HIDE") if _expanded else tr("MINIMAP_SHOW")


func is_expanded() -> bool:
	return _expanded


func refresh_minimap(
	train_assembly: Node,
	viewed_car_id: String,
	survivor_car_id: String,
	survivor_floor: int,
	survivor_away: bool,
	active_tasks_by_car: Dictionary = {},
	selected_car_id_override: String = ""
) -> void:
	if train_assembly == null:
		return
	var sel_id := selected_car_id_override if selected_car_id_override != "" else viewed_car_id
	_selected_car_id = viewed_car_id
	if _toggle_btn != null:
		_toggle_btn.text = tr("MINIMAP_HIDE") if _expanded else tr("MINIMAP_SHOW")
	if _prev_cam_btn != null:
		_prev_cam_btn.text = tr("MINIMAP_PREV_CAM")
	if _rename_btn != null:
		_rename_btn.text = tr("MINIMAP_RENAME_SAVE")
	if _legend_lbl != null:
		_legend_lbl.text = tr("MINIMAP_LEGEND")

	var order: Array = train_assembly.get_car_order()
	if _car_btns.is_empty():
		for cid in order:
			var car_id := str(cid)
			var b := Button.new()
			b.name = "MinimapBtn_%s" % car_id
			b.custom_minimum_size = Vector2(62, 42)
			b.add_theme_font_size_override("font_size", 12)
			b.pressed.connect(func() -> void:
				carriage_selected.emit(car_id)
			)
			_units_row.add_child(b)
			_car_btns[car_id] = b

	for cid in order:
		var car_id := str(cid)
		var b: Button = _car_btns[car_id]
		var code: String = str(train_assembly.get_carriage_short_code(car_id))
		var is_surv_here := (not survivor_away) and car_id == survivor_car_id
		var has_task := int(active_tasks_by_car.get(car_id, 0)) > 0
		var fl_tag := ""
		if is_surv_here:
			fl_tag = "●2F" if (car_id != "locomotive" and survivor_floor == 1) else ("●1F" if car_id != "locomotive" else "●")
		var task_tag := "⚙" if has_task else ""
		if car_id == "locomotive":
			b.text = "%s%s→" % [code, fl_tag]
		else:
			var suffix := (fl_tag + task_tag)
			b.text = (code + "\n" + suffix) if suffix != "" else code

		if car_id == viewed_car_id:
			b.add_theme_stylebox_override("normal", _st_viewed)
			b.add_theme_color_override("font_color", Color(1.0, 0.90, 0.62))
		elif is_surv_here:
			b.add_theme_stylebox_override("normal", _st_survivor)
			b.add_theme_color_override("font_color", Color(0.76, 0.98, 0.82))
		elif car_id == sel_id:
			b.add_theme_stylebox_override("normal", _st_selected)
			b.add_theme_color_override("font_color", Color(0.95, 0.94, 0.90))
		else:
			b.add_theme_stylebox_override("normal", _st_default)
			b.add_theme_color_override("font_color", Color(0.84, 0.86, 0.88))

	var disp_name: String = str(train_assembly.get_carriage_display_name(viewed_car_id))
	var info: Dictionary = train_assembly.get_car_info(viewed_car_id)
	var ph_note := (" [%s]" % tr("MINIMAP_PLACEHOLDER_TAG")) if bool(info.get("is_placeholder", false)) else ""
	_info_lbl.text = (tr("MINIMAP_VIEWING") % disp_name) + ph_note

	if _surv_lbl != null:
		if survivor_away:
			_surv_lbl.text = tr("MINIMAP_SURV_AT") % tr("HUD_SURVIVOR_AWAY")
		else:
			var s_car_name: String = str(train_assembly.get_carriage_display_name(survivor_car_id))
			var s_loc := s_car_name if survivor_car_id == "locomotive" else ("%s · %s" % [s_car_name, tr("HUD_FLOOR_2F_LONG") if survivor_floor == 1 else tr("HUD_FLOOR_1F_LONG")])
			_surv_lbl.text = tr("MINIMAP_SURV_AT") % s_loc

	var can_rename := bool(info.get("customizable", false))
	_rename_row.visible = can_rename
	if can_rename and not _rename_edit.has_focus():
		_rename_edit.placeholder_text = disp_name


func _build_ui() -> void:
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	add_child(vb)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 6)
	vb.add_child(top)

	_toggle_btn = Button.new()
	_toggle_btn.name = "TrainMinimapToggle"
	_toggle_btn.custom_minimum_size = Vector2(142, 40)
	_toggle_btn.add_theme_font_size_override("font_size", 12)
	_toggle_btn.pressed.connect(func() -> void:
		set_expanded(not _expanded)
	)
	top.add_child(_toggle_btn)

	_prev_cam_btn = Button.new()
	_prev_cam_btn.custom_minimum_size = Vector2(96, 40)
	_prev_cam_btn.add_theme_font_size_override("font_size", 12)
	_prev_cam_btn.pressed.connect(func() -> void: previous_cam_requested.emit())
	top.add_child(_prev_cam_btn)

	_body_box = VBoxContainer.new()
	_body_box.visible = false
	_body_box.add_theme_constant_override("separation", 6)
	vb.add_child(_body_box)

	_units_row = HBoxContainer.new()
	_units_row.add_theme_constant_override("separation", 5)
	_body_box.add_child(_units_row)

	var status_row := HBoxContainer.new()
	status_row.add_theme_constant_override("separation", 12)
	_body_box.add_child(status_row)

	_info_lbl = Label.new()
	_info_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_info_lbl.add_theme_font_size_override("font_size", 12)
	_info_lbl.add_theme_color_override("font_color", Color(0.96, 0.86, 0.62))
	status_row.add_child(_info_lbl)

	_surv_lbl = Label.new()
	_surv_lbl.add_theme_font_size_override("font_size", 12)
	_surv_lbl.add_theme_color_override("font_color", Color(0.68, 0.94, 0.76))
	status_row.add_child(_surv_lbl)

	var meta_row := HBoxContainer.new()
	meta_row.add_theme_constant_override("separation", 8)
	_body_box.add_child(meta_row)

	_legend_lbl = Label.new()
	_legend_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_legend_lbl.add_theme_font_size_override("font_size", 11)
	_legend_lbl.add_theme_color_override("font_color", Color(0.74, 0.77, 0.80))
	meta_row.add_child(_legend_lbl)

	_rename_row = HBoxContainer.new()
	_rename_row.add_theme_constant_override("separation", 5)
	meta_row.add_child(_rename_row)

	_rename_edit = LineEdit.new()
	_rename_edit.custom_minimum_size = Vector2(150, 34)
	_rename_edit.add_theme_font_size_override("font_size", 12)
	_rename_edit.max_length = 26
	_rename_row.add_child(_rename_edit)

	_rename_btn = Button.new()
	_rename_btn.custom_minimum_size = Vector2(72, 34)
	_rename_btn.add_theme_font_size_override("font_size", 12)
	_rename_btn.pressed.connect(func() -> void:
		if _selected_car_id != "":
			rename_carriage_requested.emit(_selected_car_id, _rename_edit.text)
			_rename_edit.text = ""
	)
	_rename_row.add_child(_rename_btn)
