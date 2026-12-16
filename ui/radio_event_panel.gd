extends Control

# Radio Communication & Narrative Decision Event Panel for DEAD EXPRESS V0.5.0.
# Presents travel, station, and scavenging events as gritty shortwave transmissions
# with meaningful choices, skill/item indicators, and clear outcome resolution.

signal choice_selected(choice_id: String)
signal closed

const ItemDB := preload("res://data/item_database.gd")
const INPUT_DEBOUNCE_MS := 280  # Prevents a prior touch/confirm from accidentally advancing a new queued event (Q-04)

var _freq_lbl: Label
var _queue_lbl: Label
var _title_lbl: Label
var _portrait: TextureRect
var _body_lbl: Label
var _note_lbl: Label
var _choices_box: VBoxContainer
var _result_lbl: Label
var _continue_btn: Button
var _unlock_input_ms: int = 0
var _choice_locked: bool = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build_ui()


func is_input_ready() -> bool:
	return Time.get_ticks_msec() >= _unlock_input_ms


func set_queued_count(pending_more: int) -> void:
	if _queue_lbl == null:
		return
	_queue_lbl.visible = pending_more > 0
	if pending_more > 0:
		_queue_lbl.text = tr("RADIO_QUEUE_BADGE") % pending_more


func open_event(event_payload: Dictionary, survivor_profile: Resource = null, queued_more: int = 0) -> void:
	if event_payload.is_empty():
		return
	_unlock_input_ms = Time.get_ticks_msec() + INPUT_DEBOUNCE_MS
	_choice_locked = false
	_freq_lbl.text = "● %s  [%s]" % [tr("RADIO_SIGNAL_HDR"), str(event_payload.get("freq", "148.4 MHz"))]
	set_queued_count(queued_more)
	_title_lbl.text = str(event_payload.get("title", ""))
	_body_lbl.text = str(event_payload.get("body", ""))

	if survivor_profile != null and ResourceLoader.exists(str(survivor_profile.portrait_path)):
		_portrait.texture = load(str(survivor_profile.portrait_path)) as Texture2D
		_portrait.visible = true
	else:
		_portrait.visible = false

	var snote := str(event_payload.get("survivor_note", ""))
	_note_lbl.text = snote
	_note_lbl.visible = (snote != "")

	_result_lbl.visible = false
	_continue_btn.visible = false
	_choices_box.visible = true

	for c in _choices_box.get_children():
		c.queue_free()

	for ch in event_payload.get("choices", []):
		var cid := str(ch["id"])
		var avail := bool(ch.get("available", true))
		var lbl := str(ch.get("label", cid))
		if not avail and str(ch.get("reason", "")) != "":
			lbl += " (%s)" % str(ch["reason"])
		var btn := Button.new()
		btn.text = lbl
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.custom_minimum_size = Vector2(0, 42)
		btn.disabled = not avail
		btn.pressed.connect(func() -> void:
			if _choice_locked or not is_input_ready():
				return
			_choice_locked = true
			choice_selected.emit(cid)
		)
		_choices_box.add_child(btn)

	visible = true


func show_resolution(resolution: Dictionary) -> void:
	_unlock_input_ms = Time.get_ticks_msec() + INPUT_DEBOUNCE_MS
	_choices_box.visible = false
	var lines: Array[String] = [str(resolution.get("result_text", ""))]
	var loot: Dictionary = resolution.get("loot", {})
	if not loot.is_empty():
		var lp: Array[String] = []
		for iid in loot.keys():
			lp.append("+%d %s" % [int(loot[iid]), str(ItemDB.get_item(str(iid)).get("name", iid))])
		lines.append(tr("RADIO_RES_LOOT") + ": " + ", ".join(lp))
	var is_vi := TranslationServer.get_locale().begins_with("vi")
	var effs: Array[String] = []
	if absf(float(resolution.get("health", 0.0))) > 0.1: effs.append("%s %+.0f" % ["Máu" if is_vi else "HP", float(resolution["health"])])
	if absf(float(resolution.get("energy", 0.0))) > 0.1: effs.append("%s %+.0f" % ["Thể lực" if is_vi else "Energy", float(resolution["energy"])])
	if absf(float(resolution.get("morale", 0.0))) > 0.1: effs.append("%s %+.0f" % ["Tinh thần" if is_vi else "Morale", float(resolution["morale"])])
	if absf(float(resolution.get("fuel_delta", 0.0))) > 0.1: effs.append("%s %+.0fL" % ["Dầu" if is_vi else "Fuel", float(resolution["fuel_delta"])])
	if absf(float(resolution.get("engine_delta", 0.0))) > 0.1: effs.append("%s %+.0f%%" % ["Động cơ" if is_vi else "Engine", float(resolution["engine_delta"])])
	if absf(float(resolution.get("elec_delta", 0.0))) > 0.1: effs.append("%s %+.0f%%" % ["Điện" if is_vi else "Elec", float(resolution["elec_delta"])])
	if not effs.is_empty():
		lines.append(" • ".join(effs))

	_result_lbl.text = "\n".join(lines)
	_result_lbl.visible = true
	_continue_btn.text = tr("BTN_CONFIRM")
	_continue_btn.visible = true


func close_panel() -> void:
	visible = false
	closed.emit()


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.015, 0.020, 0.028, 0.84)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(600, 0)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.055, 0.060, 0.068, 0.98)
	st.border_color = Color(0.84, 0.66, 0.36, 0.88)
	st.set_border_width_all(1)
	st.border_width_left = 4
	st.set_corner_radius_all(3)
	st.content_margin_left = 20
	st.content_margin_right = 20
	st.content_margin_top = 16
	st.content_margin_bottom = 16
	panel.add_theme_stylebox_override("panel", st)
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)

	var frow := HBoxContainer.new()
	frow.add_theme_constant_override("separation", 8)
	vbox.add_child(frow)

	_freq_lbl = Label.new()
	_freq_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_freq_lbl.add_theme_font_size_override("font_size", 11)
	_freq_lbl.add_theme_color_override("font_color", Color(0.92, 0.72, 0.38))
	frow.add_child(_freq_lbl)

	_queue_lbl = Label.new()
	_queue_lbl.visible = false
	_queue_lbl.add_theme_font_size_override("font_size", 10)
	_queue_lbl.add_theme_color_override("font_color", Color(0.95, 0.64, 0.40))
	frow.add_child(_queue_lbl)

	_title_lbl = Label.new()
	_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title_lbl.add_theme_font_size_override("font_size", 18)
	_title_lbl.add_theme_color_override("font_color", Color(0.96, 0.92, 0.82))
	vbox.add_child(_title_lbl)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 12)
	vbox.add_child(top_row)

	_portrait = TextureRect.new()
	_portrait.custom_minimum_size = Vector2(64, 64)
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	top_row.add_child(_portrait)

	_body_lbl = Label.new()
	_body_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_lbl.add_theme_font_size_override("font_size", 12)
	_body_lbl.add_theme_color_override("font_color", Color(0.86, 0.87, 0.86))
	top_row.add_child(_body_lbl)

	_note_lbl = Label.new()
	_note_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note_lbl.add_theme_font_size_override("font_size", 11)
	_note_lbl.add_theme_color_override("font_color", Color(0.90, 0.80, 0.60))
	vbox.add_child(_note_lbl)

	vbox.add_child(HSeparator.new())

	_choices_box = VBoxContainer.new()
	_choices_box.add_theme_constant_override("separation", 7)
	vbox.add_child(_choices_box)

	_result_lbl = Label.new()
	_result_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_result_lbl.visible = false
	_result_lbl.add_theme_font_size_override("font_size", 12)
	_result_lbl.add_theme_color_override("font_color", Color(0.84, 0.92, 0.80))
	vbox.add_child(_result_lbl)

	_continue_btn = Button.new()
	_continue_btn.custom_minimum_size = Vector2(0, 40)
	_continue_btn.visible = false
	_continue_btn.pressed.connect(func() -> void:
		if not is_input_ready():
			return
		close_panel()
	)
	vbox.add_child(_continue_btn)
