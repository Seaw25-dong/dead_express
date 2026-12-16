extends Control

# Debug-Only QA Scenario Launcher for DEAD EXPRESS V0.5.1 (Section 20).
# Available ONLY when OS.is_debug_build() is true; completely hidden in release builds.
# Uses isolated temporary QA saves so normal player saves are NEVER overwritten.

signal scenario_requested(scenario_id: String)
signal closed

const SCENARIOS: Array[Dictionary] = [
	{"id": "new_tomasz", "label_vi": "1. Hành trình mới — Tomasz", "label_en": "1. New Game — Tomasz"},
	{"id": "new_elena", "label_vi": "2. Hành trình mới — Elena", "label_en": "2. New Game — Elena"},
	{"id": "day1_2359", "label_vi": "3. Qua đêm: Ngày 1 lúc 23:59", "label_en": "3. Overnight: Day 1 at 23:59"},
	{"id": "day2_0001", "label_vi": "4. Qua đêm: Ngày 2 lúc 00:01", "label_en": "4. Overnight: Day 2 at 00:01"},
	{"id": "at_ashford", "label_vi": "5. Đang dừng tại Ashford", "label_en": "5. Stationary at Ashford"},
	{"id": "at_oakhaven", "label_vi": "6. Đang dừng tại Oakhaven", "label_en": "6. Stationary at Oakhaven"},
	{"id": "active_travel", "label_vi": "7. Đang chạy tàu & Âm thanh ray", "label_en": "7. Active Travel & Rail Audio"},
	{"id": "active_scavenge", "label_vi": "8. Đang đi tìm đồ (Ashford)", "label_en": "8. Active Scavenging (Ashford)"},
	{"id": "expedition_return", "label_vi": "9. Trở về từ chuyến tìm đồ", "label_en": "9. Expedition Return Report"},
	{"id": "pending_radio", "label_vi": "10. Hàng đợi 2 sự kiện Vô tuyến", "label_en": "10. Queued Radio Event Pair"},
	{"id": "low_fuel", "label_vi": "11. Nhiên liệu thấp (12L) & Tiếp dầu", "label_en": "11. Low Fuel (12L) & Refuel"},
	{"id": "mech_failure", "label_vi": "12. Hỏng động cơ (12%) & Sửa máy", "label_en": "12. Engine Failure (12%) & Repair"},
	{"id": "test_walk_run", "label_vi": "13. Test Di chuyển: Đi bộ / Chạy / Cầu thang", "label_en": "13. Locomotion: Walk / Run / Stairs"},
	{"id": "test_gangway", "label_vi": "14. Test Khớp nối toa & Đầu máy", "label_en": "14. Gangway & Locomotive Crossing"},
	{"id": "test_bed_sofa", "label_vi": "15. Test Giường ngủ & Ghế sofa", "label_en": "15. Bed Sleep & Sofa Rest"},
	{"id": "test_cook_dine", "label_vi": "16. Test Nấu ăn & Bàn ăn", "label_en": "16. Cooking & Dining Interactions"},
	{"id": "test_radio_bench", "label_vi": "17. Test Vô tuyến & Bàn chế tạo", "label_en": "17. Radio & Workbench Actions"},
	{"id": "test_night_ui", "label_vi": "18. Test Ban đêm + Vùng an toàn HUD + Tủ điện", "label_en": "18. Night Contrast + HUD Safe Area + Electrical"},
]

var _title_lbl: Label
var _note_lbl: Label
var _grid: GridContainer
var _close_btn: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	if not OS.is_debug_build():
		return
	_build_ui()


func open_panel() -> void:
	if not OS.is_debug_build():
		return
	_refresh_labels()
	visible = true


func close_panel() -> void:
	visible = false
	closed.emit()


func _refresh_labels() -> void:
	if _title_lbl == null:
		return
	var is_vi := TranslationServer.get_locale().begins_with("vi")
	_title_lbl.text = tr("QA_TITLE")
	_note_lbl.text = tr("QA_NOTE")
	_close_btn.text = tr("BTN_CLOSE")
	for c in _grid.get_children():
		c.queue_free()
	for sc in SCENARIOS:
		var sid := str(sc["id"])
		var b := Button.new()
		b.text = str(sc["label_vi" if is_vi else "label_en"])
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(260, 34)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func() -> void:
			visible = false
			scenario_requested.emit(sid)
		)
		_grid.add_child(b)


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.02, 0.024, 0.03, 0.86)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(600, 0)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.06, 0.065, 0.075, 0.98)
	st.border_color = Color(0.76, 0.60, 0.36, 0.85)
	st.set_border_width_all(1)
	st.border_width_left = 3
	st.set_corner_radius_all(3)
	st.content_margin_left = 18
	st.content_margin_right = 18
	st.content_margin_top = 14
	st.content_margin_bottom = 14
	panel.add_theme_stylebox_override("panel", st)
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	panel.add_child(vbox)

	var hdr := HBoxContainer.new()
	vbox.add_child(hdr)
	_title_lbl = Label.new()
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_lbl.add_theme_font_size_override("font_size", 16)
	_title_lbl.add_theme_color_override("font_color", Color(0.92, 0.78, 0.52))
	hdr.add_child(_title_lbl)

	var xb := Button.new()
	xb.text = "X"
	xb.custom_minimum_size = Vector2(34, 28)
	xb.pressed.connect(close_panel)
	hdr.add_child(xb)

	_note_lbl = Label.new()
	_note_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note_lbl.add_theme_font_size_override("font_size", 11)
	_note_lbl.add_theme_color_override("font_color", Color(0.74, 0.78, 0.82))
	vbox.add_child(_note_lbl)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(560, 240)
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_child(scroll)

	_grid = GridContainer.new()
	_grid.columns = 2
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 6)
	scroll.add_child(_grid)

	_close_btn = Button.new()
	_close_btn.custom_minimum_size = Vector2(0, 32)
	_close_btn.pressed.connect(close_panel)
	vbox.add_child(_close_btn)
