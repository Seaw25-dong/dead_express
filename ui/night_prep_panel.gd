extends Control

# Authoritative Night Preparation screen for DEAD EXPRESS V0.5.1 (DE-01 fix).
# Derives current day, clock, and target morning day directly from DayNightCycle
# (never stores a stale day snapshot), explains post-midnight sleep behavior clearly,
# and prevents repeated confirmation taps.

signal night_confirmed(role: String)
signal party_night_confirmed(role_map: Dictionary)
signal stop_train_requested
signal closed

var _day_night: Node
var _survivor: CharacterBody3D
var _party_mgr: Node
var _loco: Node
var _inv: Node
var _night_mgr: Node
var _remaining_objectives: int = 0
var _survivor_away: bool = false
var _pending_radio: bool = false
var _selected_role: String = "sleep"
var _crew_roles: Dictionary = {}  # profile_id -> role
var _crew_box: VBoxContainer
var _confirm_locked: bool = false

var _title_lbl: Label
var _sub_lbl: Label
var _surv_lbl: Label
var _obj_note_lbl: Label
var _midnight_note_lbl: Label
var _role_buttons: Dictionary = {}
var _status_lbl: Label
var _stop_btn: Button
var _begin_btn: Button
var _back_btn: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build_ui()


func open_night_prep(
	day_night_ref: Node,
	survivor: CharacterBody3D,
	loco: Node,
	inv: Node,
	night_mgr: Node,
	remaining_objectives: int = 0,
	survivor_away: bool = false,
	pending_radio: bool = false,
	party_mgr: Node = null
) -> void:
	_day_night = day_night_ref
	_survivor = survivor
	_party_mgr = party_mgr
	_loco = loco
	_inv = inv
	_night_mgr = night_mgr
	_remaining_objectives = remaining_objectives
	_survivor_away = survivor_away
	_pending_radio = pending_radio
	_selected_role = "sleep"
	_crew_roles.clear()
	if _party_mgr != null:
		for s in _party_mgr.get_living_survivors():
			var pid := str(s.profile.id)
			_crew_roles[pid] = "rest_heal" if float(s.health) < 60.0 else "sleep"
	elif _survivor != null and _survivor.profile != null:
		_crew_roles[str(_survivor.profile.id)] = "sleep"
	_confirm_locked = false
	_refresh_ui()
	visible = true


func get_role_assignments() -> Dictionary:
	if _crew_roles.is_empty() and _survivor != null and _survivor.profile != null:
		return {str(_survivor.profile.id): _selected_role}
	return _crew_roles.duplicate()


func close_panel() -> void:
	_confirm_locked = false
	visible = false
	closed.emit()


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.02, 0.025, 0.035, 0.86)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(540, 0)
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.065, 0.072, 0.082, 0.97)
	s.border_color = Color(0.64, 0.56, 0.44, 0.82)
	s.set_border_width_all(1)
	s.set_corner_radius_all(4)
	s.content_margin_left = 18
	s.content_margin_right = 18
	s.content_margin_top = 14
	s.content_margin_bottom = 14
	panel.add_theme_stylebox_override("panel", s)
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 9)
	panel.add_child(vbox)

	_title_lbl = Label.new()
	_title_lbl.add_theme_font_size_override("font_size", 16)
	_title_lbl.add_theme_color_override("font_color", Color(0.92, 0.82, 0.64))
	vbox.add_child(_title_lbl)

	_sub_lbl = Label.new()
	_sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sub_lbl.add_theme_font_size_override("font_size", 12)
	_sub_lbl.add_theme_color_override("font_color", Color(0.74, 0.76, 0.80))
	vbox.add_child(_sub_lbl)

	_midnight_note_lbl = Label.new()
	_midnight_note_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_midnight_note_lbl.add_theme_font_size_override("font_size", 11)
	_midnight_note_lbl.add_theme_color_override("font_color", Color(0.76, 0.86, 0.92))
	_midnight_note_lbl.visible = false
	vbox.add_child(_midnight_note_lbl)

	_surv_lbl = Label.new()
	_surv_lbl.add_theme_font_size_override("font_size", 13)
	_surv_lbl.add_theme_color_override("font_color", Color(0.88, 0.86, 0.80))
	vbox.add_child(_surv_lbl)

	_obj_note_lbl = Label.new()
	_obj_note_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_obj_note_lbl.add_theme_font_size_override("font_size", 11)
	_obj_note_lbl.add_theme_color_override("font_color", Color(0.86, 0.76, 0.56))
	_obj_note_lbl.visible = false
	vbox.add_child(_obj_note_lbl)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	vbox.add_child(grid)

	for r in ["sleep", "guard", "drive", "repair", "rest_heal"]:
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(210, 36)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(func() -> void: select_role(r))
		grid.add_child(btn)
		_role_buttons[r] = btn

	_crew_box = VBoxContainer.new()
	_crew_box.add_theme_constant_override("separation", 5)
	_crew_box.visible = false
	vbox.add_child(_crew_box)

	_status_lbl = Label.new()
	_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_lbl.add_theme_font_size_override("font_size", 12)
	_status_lbl.add_theme_color_override("font_color", Color(0.92, 0.56, 0.42))
	vbox.add_child(_status_lbl)

	_stop_btn = Button.new()
	_stop_btn.custom_minimum_size = Vector2(0, 32)
	_stop_btn.visible = false
	_stop_btn.pressed.connect(func() -> void:
		stop_train_requested.emit()
		_refresh_ui()
	)
	vbox.add_child(_stop_btn)

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 10)
	vbox.add_child(actions)

	_back_btn = Button.new()
	_back_btn.custom_minimum_size = Vector2(120, 36)
	_back_btn.pressed.connect(close_panel)
	actions.add_child(_back_btn)

	_begin_btn = Button.new()
	_begin_btn.custom_minimum_size = Vector2(0, 36)
	_begin_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_begin_btn.pressed.connect(_on_begin_pressed)
	actions.add_child(_begin_btn)


func _on_begin_pressed() -> void:
	if _confirm_locked:
		return
	_confirm_locked = true
	_begin_btn.disabled = true
	visible = false
	if _survivor != null and _survivor.profile != null and _crew_roles.size() <= 1:
		_crew_roles[str(_survivor.profile.id)] = _selected_role
	party_night_confirmed.emit(get_role_assignments())
	night_confirmed.emit(_selected_role)


func select_role(role: String) -> void:
	_selected_role = role
	if _survivor != null and _survivor.profile != null:
		_crew_roles[str(_survivor.profile.id)] = role
	_refresh_ui()


func _refresh_ui() -> void:
	var cur_day := int(_day_night.current_day) if _day_night != null else 1
	var target_day := int(_day_night.get_overnight_target_day()) if _day_night != null else mini(cur_day + 1, 100)
	var cur_clk := str(_day_night.get_formatted_clock()) if _day_night != null else "22:00"
	var after_mid := bool(_day_night.is_after_midnight_pre_dawn()) if _day_night != null else false

	_title_lbl.text = tr("NIGHT_PREP_CAL_TITLE") % [cur_day, cur_clk, target_day]
	_sub_lbl.text = tr("NIGHT_PREP_SUB")

	if _midnight_note_lbl != null:
		_midnight_note_lbl.visible = after_mid
		if after_mid:
			_midnight_note_lbl.text = tr("NIGHT_AFTER_MIDNIGHT_NOTE") % target_day

	if _survivor != null and _survivor.profile != null:
		_surv_lbl.text = "%s  —  %s" % [str(_survivor.profile.display_name), _survivor.get_condition_summary()]
	if _obj_note_lbl != null:
		_obj_note_lbl.visible = (_remaining_objectives > 0)
		if _remaining_objectives > 0:
			_obj_note_lbl.text = tr("NIGHT_TUTORIAL_NOTE") % _remaining_objectives
	var labels := {
		"sleep": tr("NIGHT_ROLE_SLEEP"),
		"guard": tr("NIGHT_ROLE_GUARD"),
		"drive": tr("NIGHT_ROLE_DRIVE"),
		"repair": tr("NIGHT_ROLE_REPAIR"),
		"rest_heal": tr("NIGHT_ROLE_REST_HEAL"),
	}
	for r in _role_buttons.keys():
		var b: Button = _role_buttons[r]
		b.text = ("● " if r == _selected_role else "") + str(labels[r])
		b.modulate = Color(1.0, 0.86, 0.62) if r == _selected_role else Color(0.82, 0.84, 0.88)

	# Multi-survivor individual role matrix
	if _crew_box != null:
		for c in _crew_box.get_children():
			_crew_box.remove_child(c)
			c.queue_free()
		var living: Array = _party_mgr.get_living_survivors() if _party_mgr != null else []
		_crew_box.visible = (living.size() >= 2)
		if living.size() >= 2:
			var hdr := Label.new()
			hdr.text = tr("NIGHT_CREW_HEADER") % living.size()
			hdr.add_theme_font_size_override("font_size", 11)
			hdr.add_theme_color_override("font_color", Color(0.90, 0.80, 0.58))
			_crew_box.add_child(hdr)
			for s in living:
				var pid := str(s.profile.id)
				var cur_r := str(_crew_roles.get(pid, "sleep"))
				var row := HBoxContainer.new()
				row.add_theme_constant_override("separation", 4)
				_crew_box.add_child(row)
				var nl := Label.new()
				nl.text = "%s (%.0f%% EN)" % [str(s.profile.short_name), float(s.energy)]
				nl.custom_minimum_size = Vector2(108, 0)
				nl.add_theme_font_size_override("font_size", 11)
				row.add_child(nl)
				for rk in ["sleep", "guard", "repair", "drive", "rest_heal"]:
					var rb := Button.new()
					rb.text = str(labels[rk])
					rb.custom_minimum_size = Vector2(0, 26)
					rb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
					rb.add_theme_font_size_override("font_size", 10)
					rb.modulate = Color(1.0, 0.86, 0.58) if rk == cur_r else Color(0.76, 0.78, 0.82)
					rb.pressed.connect(func() -> void:
						_crew_roles[pid] = rk
						if _survivor != null and str(_survivor.profile.id) == pid:
							_selected_role = rk
						_refresh_ui()
					)
					row.add_child(rb)

	_back_btn.text = tr("BTN_BACK")
	_begin_btn.text = tr("NIGHT_BEGIN_BTN")
	_stop_btn.text = tr("NIGHT_STOP_TRAIN_BTN")

	if _night_mgr != null:
		var v: Dictionary = _night_mgr.validate_assignment(_selected_role, _survivor, _loco, _inv, _survivor_away, _pending_radio, _day_night)
		var is_valid := bool(v.get("valid", false)) and not _confirm_locked
		_begin_btn.disabled = not is_valid
		_stop_btn.visible = bool(v.get("needs_stop", false))
		if not is_valid:
			_status_lbl.text = str(v.get("reason", ""))
			_status_lbl.visible = true
		elif str(v.get("warning", "")) != "":
			_status_lbl.text = str(v.get("warning", ""))
			_status_lbl.visible = true
		else:
			_status_lbl.visible = false
