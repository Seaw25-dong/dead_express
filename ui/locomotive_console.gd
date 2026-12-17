extends Control

# V0.8.8 Tactile Monochrome Mechanical Cockpit Console (`ui/locomotive_console.gd` — `BUỒNG LÁI ĐẦU MÁY DIESEL V-12`).
# Replaces the legacy text-only locomotive panel with physical custom-drawn (`_draw()`) controls:
# - Left Column (`ĐỒNG HỒ ĐO & TRẠNG THÁI`): 4 scratched-glass circular analog dial gauges with animated stark white needles:
#     1. TỐC ĐỘ (0–80 km/h)
#     2. DẦU DIESEL (X / 400 L) + Tầm chạy: ~XX km
#     3. ĐỘNG CƠ (XX%)
#     4. TẢI ĐIỆN (X.X / X.X kW • XX%) + cabin/outside temperature
# - Center Column (`ĐIỀU KHIỂN HÀNH TRÌNH`):
#     * Vertical 5-detent Notched Throttle Lever (`CẦN GA`: DỪNG, 25, 40, 60, 80 km/h)
#     * Heavy Pull-Down Emergency Brake Lever (`PHANH KHẨN CẤP`)
#     * Round Ignition Push-Button (`KHỞI ĐỘNG MÁY`)
#     * 3 Physical Metal Flip Toggle Switches (`MÁY PHÁT PHỤ`, `CHẠY TĨNH LẶNG`, 3-pos `SƯỞI`)
# - Right Column (`HÀNH TRÌNH & BẢO TRÌ`):
#     * Monochrome clipboard route card (`ĐÍCH ĐẾN`, `Khoảng cách`, `Nhiên liệu cần: XX L (Hiện có: XXX L ✓ / ⚠ Thiếu dầu)`)
#     * Tactile steel buttons: `CHỌN ĐÍCH ĐẾN`, `TIẾP NHIÊN LIỆU (+50L)`, `SỬA ĐỘNG CƠ`
#     * Stark off-white CTA: `KÉO GA KHỞI HÀNH ▶` (validates engine ON, destination selected, sufficient fuel)

signal action_requested(action_id: String, payload: Dictionary)
signal select_destination_requested
signal walk_to_loco_requested
signal closed

const BalanceScript := preload("res://data/journey_balance.gd")
const UITheme := preload("res://ui/ui_theme.gd")

const NOTCH_TIERS: Array[String] = ["stop", "economy", "normal", "fast", "max"]
const NOTCH_KMH: Array[int] = [0, 25, 40, 60, 80]


class AnalogDialGauge extends Control:
	var gauge_title: String = ""
	var primary_readout: String = "0"
	var sub_readout: String = ""
	var target_ratio: float = 0.0
	var display_ratio: float = 0.0
	var max_scale_text: String = "100"
	var warning_active: bool = false

	func _init() -> void:
		custom_minimum_size = Vector2(142, 146)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_gauge_state(title_txt: String, ratio: float, main_txt: String, sub_txt: String, warn: bool = false) -> void:
		gauge_title = title_txt
		target_ratio = clampf(ratio, 0.0, 1.0)
		if not is_inside_tree() or not is_visible_in_tree():
			display_ratio = target_ratio
		primary_readout = main_txt
		sub_readout = sub_txt
		warning_active = warn
		queue_redraw()

	func step_needle(delta: float) -> void:
		if absf(display_ratio - target_ratio) > 0.002:
			display_ratio = lerpf(display_ratio, target_ratio, clampf(delta * 10.0, 0.0, 1.0))
			queue_redraw()
		elif display_ratio != target_ratio:
			display_ratio = target_ratio
			queue_redraw()

	func _draw() -> void:
		var fnt: Font = get_theme_default_font()
		var w: float = size.x
		var h: float = size.y
		var dial_r: float = minf(w * 0.44, (h - 38.0) * 0.47)
		dial_r = maxf(34.0, dial_r)
		var c := Vector2(w * 0.5, dial_r + 6.0)

		# Corner rivets on steel backing plate
		draw_rect(Rect2(Vector2(2, 2), Vector2(w - 4, h - 4)), Color(0.055, 0.055, 0.055, 0.96), true)
		draw_rect(Rect2(Vector2(2, 2), Vector2(w - 4, h - 4)), Color(0.24, 0.24, 0.24, 1.0), false, 1.0)
		for rx in [8.0, w - 8.0]:
			for ry in [8.0, h - 8.0]:
				draw_circle(Vector2(float(rx), float(ry)), 2.0, Color(0.30, 0.30, 0.30, 0.9))

		# Outer iron bezel & recessed pitch-black dial face
		draw_circle(c, dial_r + 3.0, Color(0.20, 0.20, 0.20, 1.0))
		draw_circle(c, dial_r, Color(0.03, 0.03, 0.03, 1.0))
		draw_arc(c, dial_r, 0.0, TAU, 40, Color(0.88, 0.88, 0.88, 0.92) if warning_active else Color(0.34, 0.34, 0.34, 1.0), 1.6, true)

		# Graduated ticks (135 deg -> 405 deg = 270 deg sweep)
		var start_a: float = deg_to_rad(135.0)
		var sweep_a: float = deg_to_rad(270.0)
		for i in range(21):
			var frac: float = float(i) / 20.0
			var ang: float = start_a + sweep_a * frac
			var dir := Vector2(cos(ang), sin(ang))
			var is_major: bool = (i % 5 == 0)
			var inner_r: float = dial_r - (8.5 if is_major else 4.8)
			var col := Color(0.88, 0.88, 0.88, 0.92) if is_major else Color(0.48, 0.48, 0.48, 0.78)
			draw_line(c + dir * inner_r, c + dir * (dial_r - 1.8), col, 1.7 if is_major else 1.0, true)

		# Dial title inside lower face
		if fnt != null:
			draw_string(fnt, Vector2(4.0, c.y + dial_r * 0.56), gauge_title, HORIZONTAL_ALIGNMENT_CENTER, w - 8.0, 10, Color(0.68, 0.68, 0.68, 0.95))

		# Animated stark white mechanical needle
		var needle_ang: float = start_a + sweep_a * display_ratio
		var ndir := Vector2(cos(needle_ang), sin(needle_ang))
		var nperp := Vector2(-ndir.y, ndir.x)
		var tip: Vector2 = c + ndir * (dial_r - 6.0)
		var tail: Vector2 = c - ndir * 7.0
		var poly := PackedVector2Array([
			tail - nperp * 1.8,
			tip,
			tail + nperp * 1.8,
		])
		draw_colored_polygon(poly, Color(0.95, 0.95, 0.95, 1.0))
		draw_circle(c, 4.4, Color(0.28, 0.28, 0.28, 1.0))
		draw_circle(c, 2.2, Color(0.92, 0.92, 0.92, 1.0))

		# Scratched glass diagonal highlights
		draw_line(c + Vector2(-dial_r * 0.58, -dial_r * 0.32), c + Vector2(-dial_r * 0.10, -dial_r * 0.70), Color(0.92, 0.92, 0.92, 0.11), 1.4, true)
		draw_line(c + Vector2(-dial_r * 0.36, dial_r * 0.46), c + Vector2(dial_r * 0.48, -dial_r * 0.36), Color(0.90, 0.90, 0.90, 0.07), 1.0, true)

		# Crisp numeric readouts underneath dial
		if fnt != null:
			var y_main: float = c.y + dial_r + 16.0
			draw_string(fnt, Vector2(3.0, y_main), primary_readout, HORIZONTAL_ALIGNMENT_CENTER, w - 6.0, 12, Color(0.95, 0.95, 0.95, 1.0))
			if sub_readout != "":
				draw_string(fnt, Vector2(3.0, y_main + 13.0), sub_readout, HORIZONTAL_ALIGNMENT_CENTER, w - 6.0, 10, Color(0.66, 0.66, 0.66, 0.95))


class NotchedThrottleLever extends Control:
	signal notch_changed(new_notch: int)

	var current_notch: int = 0  # 0..4 (bottom=0 DỪNG -> top=4 80 km/h)
	var visual_pos: float = 0.0
	var is_dragging: bool = false
	var is_vi: bool = true

	func _init() -> void:
		custom_minimum_size = Vector2(154, 198)
		mouse_filter = Control.MOUSE_FILTER_STOP

	func set_notch(n: int, immediate: bool = false) -> void:
		current_notch = clampi(n, 0, 4)
		if immediate:
			visual_pos = float(current_notch) / 4.0
		queue_redraw()

	func step_visual(delta: float) -> void:
		if not is_dragging:
			var target_p: float = float(current_notch) / 4.0
			if absf(visual_pos - target_p) > 0.003:
				visual_pos = lerpf(visual_pos, target_p, clampf(delta * 14.0, 0.0, 1.0))
				queue_redraw()
			elif visual_pos != target_p:
				visual_pos = target_p
				queue_redraw()

	func _y_to_ratio(local_y: float) -> float:
		var top_y: float = 28.0
		var bot_y: float = maxf(top_y + 40.0, size.y - 22.0)
		return clampf(1.0 - ((local_y - top_y) / (bot_y - top_y)), 0.0, 1.0)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				is_dragging = true
				visual_pos = _y_to_ratio(event.position.y)
				var snapped: int = clampi(int(round(visual_pos * 4.0)), 0, 4)
				if snapped != current_notch:
					current_notch = snapped
					notch_changed.emit(current_notch)
				queue_redraw()
				accept_event()
			else:
				if is_dragging:
					is_dragging = false
					var snapped_up: int = clampi(int(round(visual_pos * 4.0)), 0, 4)
					if snapped_up != current_notch:
						current_notch = snapped_up
						notch_changed.emit(current_notch)
					queue_redraw()
					accept_event()
		elif event is InputEventMouseMotion and is_dragging:
			visual_pos = _y_to_ratio(event.position.y)
			var live_n: int = clampi(int(round(visual_pos * 4.0)), 0, 4)
			if live_n != current_notch:
				current_notch = live_n
				notch_changed.emit(current_notch)
			queue_redraw()
			accept_event()

	func _draw() -> void:
		var fnt: Font = get_theme_default_font()
		var w: float = size.x
		var h: float = size.y
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.05, 0.05, 0.96), true)
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.25, 0.25, 0.25, 1.0), false, 1.0)

		if fnt != null:
			var hdr: String = "CẦN GA (5 NẤC)" if is_vi else "THROTTLE (5 DETENTS)"
			draw_string(fnt, Vector2(4.0, 16.0), hdr, HORIZONTAL_ALIGNMENT_CENTER, w - 8.0, 11, Color(0.90, 0.90, 0.90, 1.0))

		var track_x: float = w * 0.34
		var top_y: float = 30.0
		var bot_y: float = maxf(top_y + 50.0, h - 20.0)
		draw_rect(Rect2(Vector2(track_x - 7.0, top_y - 6.0), Vector2(14.0, (bot_y - top_y) + 12.0)), Color(0.02, 0.02, 0.02, 1.0), true)
		draw_rect(Rect2(Vector2(track_x - 7.0, top_y - 6.0), Vector2(14.0, (bot_y - top_y) + 12.0)), Color(0.32, 0.32, 0.32, 1.0), false, 1.0)

		var labels_vi := ["DỪNG", "25 km/h", "40 km/h", "60 km/h", "80 km/h"]
		var labels_en := ["STOP", "25 km/h", "40 km/h", "60 km/h", "80 km/h"]
		for idx in range(5):
			var frac: float = float(idx) / 4.0
			var ny: float = lerpf(bot_y, top_y, frac)
			var active_n: bool = (idx == current_notch)
			draw_rect(Rect2(Vector2(track_x + 7.0, ny - 2.0), Vector2(11.0, 4.0)), Color(0.92, 0.92, 0.92, 1.0) if active_n else Color(0.38, 0.38, 0.38, 0.9), true)
			if fnt != null:
				var ltxt: String = str(labels_vi[idx] if is_vi else labels_en[idx])
				draw_string(fnt, Vector2(track_x + 22.0, ny + 4.0), ltxt, HORIZONTAL_ALIGNMENT_LEFT, w - track_x - 24.0, 11, Color(0.96, 0.96, 0.96, 1.0) if active_n else Color(0.60, 0.60, 0.60, 0.92))

		# Heavy Industrial T-Bar Throttle Handle
		var hy: float = lerpf(bot_y, top_y, visual_pos)
		draw_rect(Rect2(Vector2(track_x - 4.0, hy - 3.0), Vector2(20.0, 6.0)), Color(0.62, 0.62, 0.62, 1.0), true)
		var grip_rect := Rect2(Vector2(track_x - 26.0, hy - 10.0), Vector2(44.0, 20.0))
		draw_rect(grip_rect, Color(0.88, 0.88, 0.88, 1.0), true)
		draw_rect(grip_rect, Color(0.10, 0.10, 0.10, 1.0), false, 2.0)
		draw_line(Vector2(grip_rect.position.x + 6.0, hy), Vector2(grip_rect.end.x - 6.0, hy), Color(0.18, 0.18, 0.18, 0.9), 2.0)


class EmergencyBrakeLever extends Control:
	signal brake_pulled

	var pull_ratio: float = 0.0
	var is_dragging: bool = false
	var is_vi: bool = true
	var latched_flash: float = 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(116, 198)
		mouse_filter = Control.MOUSE_FILTER_STOP

	func step_visual(delta: float) -> void:
		var dirty: bool = false
		if not is_dragging and pull_ratio > 0.002:
			pull_ratio = move_toward(pull_ratio, 0.0, delta * 3.2)
			dirty = true
		if latched_flash > 0.0:
			latched_flash = maxf(0.0, latched_flash - delta * 2.0)
			dirty = true
		if dirty:
			queue_redraw()

	func trigger_pull() -> void:
		pull_ratio = 1.0
		latched_flash = 1.0
		queue_redraw()
		brake_pulled.emit()

	func _gui_input(event: InputEvent) -> void:
		var top_y: float = 34.0
		var bot_y: float = maxf(top_y + 50.0, size.y - 24.0)
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				is_dragging = true
				pull_ratio = clampf((event.position.y - top_y) / (bot_y - top_y), 0.0, 1.0)
				if pull_ratio >= 0.52:
					is_dragging = false
					trigger_pull()
				else:
					queue_redraw()
				accept_event()
			else:
				if is_dragging:
					is_dragging = false
					if pull_ratio >= 0.35:
						trigger_pull()
					queue_redraw()
					accept_event()
		elif event is InputEventMouseMotion and is_dragging:
			pull_ratio = clampf((event.position.y - top_y) / (bot_y - top_y), 0.0, 1.0)
			if pull_ratio >= 0.65:
				is_dragging = false
				trigger_pull()
			else:
				queue_redraw()
			accept_event()

	func _draw() -> void:
		var fnt: Font = get_theme_default_font()
		var w: float = size.x
		var h: float = size.y
		var border_c := Color(0.94, 0.94, 0.94, 1.0) if latched_flash > 0.05 else Color(0.28, 0.28, 0.28, 1.0)
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.05, 0.05, 0.96), true)
		draw_rect(Rect2(Vector2.ZERO, size), border_c, false, 1.5 if latched_flash > 0.05 else 1.0)

		if fnt != null:
			draw_string(fnt, Vector2(3.0, 15.0), "PHANH KHẨN" if is_vi else "EMERG. BRAKE", HORIZONTAL_ALIGNMENT_CENTER, w - 6.0, 11, Color(0.92, 0.92, 0.92, 1.0))
			draw_string(fnt, Vector2(3.0, h - 6.0), "▼ KÉO XUỐNG" if is_vi else "▼ PULL DOWN", HORIZONTAL_ALIGNMENT_CENTER, w - 6.0, 10, Color(0.68, 0.68, 0.68, 0.95))

		var cx: float = w * 0.5
		var top_y: float = 36.0
		var bot_y: float = maxf(top_y + 50.0, h - 26.0)
		draw_rect(Rect2(Vector2(cx - 5.0, top_y - 4.0), Vector2(10.0, (bot_y - top_y) + 8.0)), Color(0.02, 0.02, 0.02, 1.0), true)
		draw_rect(Rect2(Vector2(cx - 5.0, top_y - 4.0), Vector2(10.0, (bot_y - top_y) + 8.0)), Color(0.32, 0.32, 0.32, 1.0), false, 1.0)

		var hy: float = lerpf(top_y, bot_y, pull_ratio)
		draw_line(Vector2(cx, top_y), Vector2(cx, hy), Color(0.58, 0.58, 0.58, 1.0), 4.0)
		var handle_r := Rect2(Vector2(cx - 28.0, hy - 11.0), Vector2(56.0, 22.0))
		draw_rect(handle_r, Color(0.84, 0.84, 0.84, 1.0), true)
		# Monochrome diagonal hazard stripes across handle
		for sx in range(-18, 24, 10):
			draw_line(Vector2(cx + float(sx) - 4.0, handle_r.end.y - 2.0), Vector2(cx + float(sx) + 4.0, handle_r.position.y + 2.0), Color(0.10, 0.10, 0.10, 0.92), 2.5)
		draw_rect(handle_r, Color(0.08, 0.08, 0.08, 1.0), false, 2.0)


class IgnitionPushButton extends Control:
	signal ignition_pressed

	var engine_on: bool = false
	var pressed_down: bool = false
	var is_vi: bool = true

	func _init() -> void:
		custom_minimum_size = Vector2(118, 86)
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				pressed_down = true
				queue_redraw()
				accept_event()
			else:
				if pressed_down:
					pressed_down = false
					queue_redraw()
					ignition_pressed.emit()
					accept_event()

	func _draw() -> void:
		var fnt: Font = get_theme_default_font()
		var w: float = size.x
		var h: float = size.y
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.055, 0.055, 0.055, 0.96), true)
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.90, 0.90, 0.90, 1.0) if engine_on else Color(0.28, 0.28, 0.28, 1.0), false, 1.5 if engine_on else 1.0)

		var c := Vector2(w * 0.5, 31.0)
		draw_circle(c, 21.0, Color(0.24, 0.24, 0.24, 1.0))
		draw_circle(c, 17.0, Color(0.88, 0.88, 0.88, 1.0) if engine_on else Color(0.14, 0.14, 0.14, 1.0))
		var inner_r: float = 12.5 if pressed_down else 14.0
		draw_circle(c, inner_r, Color(0.76, 0.76, 0.76, 1.0) if engine_on else Color(0.22, 0.22, 0.22, 1.0))
		draw_arc(c, 21.0, 0.0, TAU, 28, Color(0.92, 0.92, 0.92, 0.95) if engine_on else Color(0.42, 0.42, 0.42, 0.9), 1.4, true)

		if fnt != null:
			var lbl: String = ("ĐỘNG CƠ: BẬT" if engine_on else "KHỞI ĐỘNG MÁY") if is_vi else ("ENGINE: ON" if engine_on else "IGNITION START")
			draw_string(fnt, Vector2(3.0, h - 18.0), lbl, HORIZONTAL_ALIGNMENT_CENTER, w - 6.0, 10, Color(0.95, 0.95, 0.95, 1.0) if engine_on else Color(0.72, 0.72, 0.72, 0.95))
			var sub: String = "(Nhấn để tắt)" if (engine_on and is_vi) else ("(Nhấn đề nổ)" if is_vi else ("(Press to stop)" if engine_on else "(Press to crank)"))
			draw_string(fnt, Vector2(3.0, h - 6.0), sub, HORIZONTAL_ALIGNMENT_CENTER, w - 6.0, 9, Color(0.58, 0.58, 0.58, 0.95))


class MetalFlipSwitch extends Control:
	signal switch_toggled(new_state_idx: int)

	var title_text: String = ""
	var state_labels: Array = ["TẮT", "BẬT"]
	var state_idx: int = 0

	func _init() -> void:
		custom_minimum_size = Vector2(88, 86)
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			state_idx = (state_idx + 1) % maxi(2, state_labels.size())
			queue_redraw()
			switch_toggled.emit(state_idx)
			accept_event()

	func _draw() -> void:
		var fnt: Font = get_theme_default_font()
		var w: float = size.x
		var h: float = size.y
		var is_active: bool = (state_idx > 0)
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.055, 0.055, 0.055, 0.96), true)
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.84, 0.84, 0.84, 0.95) if is_active else Color(0.26, 0.26, 0.26, 1.0), false, 1.0)

		if fnt != null:
			draw_string(fnt, Vector2(2.0, 13.0), title_text, HORIZONTAL_ALIGNMENT_CENTER, w - 4.0, 9, Color(0.76, 0.76, 0.76, 0.96))

		var pivot := Vector2(w * 0.5, 42.0)
		draw_rect(Rect2(pivot - Vector2(7.0, 14.0), Vector2(14.0, 28.0)), Color(0.14, 0.14, 0.14, 1.0), true)
		draw_circle(pivot, 6.5, Color(0.38, 0.38, 0.38, 1.0))

		# Bat-handle position: down (0), middle (1 of 3), or up (max)
		var max_idx: int = maxi(1, state_labels.size() - 1)
		var norm: float = float(state_idx) / float(max_idx)  # 0 = down, 0.5 = mid, 1.0 = up
		var tip_y: float = lerpf(pivot.y + 13.0, pivot.y - 14.0, norm)
		draw_line(pivot, Vector2(pivot.x, tip_y), Color(0.86, 0.86, 0.86, 1.0), 4.2, true)
		draw_circle(Vector2(pivot.x, tip_y), 4.2, Color(0.95, 0.95, 0.95, 1.0))

		if fnt != null and state_idx >= 0 and state_idx < state_labels.size():
			draw_string(fnt, Vector2(2.0, h - 7.0), str(state_labels[state_idx]), HORIZONTAL_ALIGNMENT_CENTER, w - 4.0, 10, Color(0.95, 0.95, 0.95, 1.0) if is_active else Color(0.58, 0.58, 0.58, 0.95))


var _loco: Node
var _network: Node
var _inv: Node
var _survivor: Node
var _day_night: Node
var _utilities: Node
var _threat: Node
var _city_mgr: Node
var _audio: Node
var _survivor_away: bool = false

# Preserved fields for full compatibility with existing tests & callers
var _ebrake_armed: bool = false
var _telemetry_lbl: Label
var _repair_eng_btn: Button
var _refuel_btn: Button
var _map_btn: Button
var _depart_btn: Button
var _walk_loco_btn: Button

var _title_lbl: Label
var _close_btn: Button
var _presence_banner: PanelContainer
var _presence_lbl: Label

var _left_hdr_lbl: Label
var _gauge_speed: AnalogDialGauge
var _gauge_fuel: AnalogDialGauge
var _gauge_engine: AnalogDialGauge
var _gauge_power: AnalogDialGauge

var _center_hdr_lbl: Label
var _throttle_lever: NotchedThrottleLever
var _ebrake_lever: EmergencyBrakeLever
var _ignition_btn: IgnitionPushButton
var _sw_generator: MetalFlipSwitch
var _sw_silent: MetalFlipSwitch
var _sw_heating: MetalFlipSwitch

var _right_hdr_lbl: Label
var _clip_dest_lbl: Label
var _clip_dist_lbl: Label
var _clip_fuel_lbl: Label
var _clip_gate_lbl: Label
var _status_alert_lbl: Label
var _last_alert_text: String = ""
var _selected_notch: int = -1


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build_ui()


func _process(delta: float) -> void:
	if not visible:
		return
	if _gauge_speed != null: _gauge_speed.step_needle(delta)
	if _gauge_fuel != null: _gauge_fuel.step_needle(delta)
	if _gauge_engine != null: _gauge_engine.step_needle(delta)
	if _gauge_power != null: _gauge_power.step_needle(delta)
	if _throttle_lever != null: _throttle_lever.step_visual(delta)
	if _ebrake_lever != null: _ebrake_lever.step_visual(delta)


func open_panel(
	loco: Node,
	network: Node,
	inv: Node,
	survivor: Node,
	survivor_away: bool,
	day_night: Node = null,
	utilities: Node = null,
	threat: Node = null,
	city_mgr: Node = null,
	audio_ref: Node = null
) -> void:
	_loco = loco
	_network = network
	_inv = inv
	_survivor = survivor
	_survivor_away = survivor_away
	_day_night = day_night
	_utilities = utilities
	_threat = threat
	_city_mgr = city_mgr
	_audio = audio_ref
	_ebrake_armed = false
	_last_alert_text = ""
	_selected_notch = -1
	visible = true
	refresh_ui()


func close_panel() -> void:
	_ebrake_armed = false
	if not visible:
		return
	visible = false
	closed.emit()


func _is_vi() -> bool:
	return TranslationServer.get_locale().begins_with("vi")


func _play_clunk_sfx(kind: String = "clunk") -> void:
	if _audio == null:
		return
	if kind == "ignition" and _audio.has_method("play_loco_event"):
		_audio.play_loco_event("ignition")
	elif kind == "ebrake" and _audio.has_method("play_loco_event"):
		_audio.play_loco_event("emergency_brake")
	elif _audio.has_method("play_action_phase"):
		_audio.play_action_phase("loco_operate", "enter")
	elif _audio.has_method("play_ui_sfx"):
		_audio.play_ui_sfx("confirm")


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = UITheme.COLOR_MODAL_DIM
	dim.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			close_panel()
	)
	add_child(dim)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	add_child(margin)

	var outer := PanelContainer.new()
	outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_theme_stylebox_override("panel", UITheme.make_monochrome_panel(14, 10, 2, UITheme.COLOR_BORDER_ASH))
	margin.add_child(outer)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 8)
	outer.add_child(root_v)

	# Cockpit Header Row
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 12)
	root_v.add_child(hdr)

	_title_lbl = Label.new()
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.style_header(_title_lbl, UITheme.FONT_TITLE, true)
	hdr.add_child(_title_lbl)

	_telemetry_lbl = Label.new()
	UITheme.style_label(_telemetry_lbl, UITheme.FONT_SMALL, UITheme.COLOR_TEXT_SECONDARY)
	hdr.add_child(_telemetry_lbl)

	_close_btn = Button.new()
	_close_btn.text = "✕"
	_close_btn.custom_minimum_size = Vector2(42, 36)
	UITheme.style_secondary_button(_close_btn, UITheme.FONT_SUBHEADER)
	_close_btn.pressed.connect(close_panel)
	hdr.add_child(_close_btn)

	# Optional Walk-to-Locomotive banner if opened remotely via Management menu
	_presence_banner = PanelContainer.new()
	_presence_banner.visible = false
	_presence_banner.add_theme_stylebox_override("panel", UITheme.make_slot_card(true, false, 10, 6))
	root_v.add_child(_presence_banner)

	var pb_h := HBoxContainer.new()
	pb_h.add_theme_constant_override("separation", 10)
	_presence_banner.add_child(pb_h)

	_presence_lbl = Label.new()
	_presence_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.style_label(_presence_lbl, UITheme.FONT_SMALL, UITheme.COLOR_TEXT_PRIMARY)
	pb_h.add_child(_presence_lbl)

	_walk_loco_btn = Button.new()
	_walk_loco_btn.custom_minimum_size = Vector2(170, 32)
	UITheme.style_primary_cta(_walk_loco_btn, UITheme.FONT_SMALL, 12, 4)
	_walk_loco_btn.pressed.connect(func() -> void:
		close_panel()
		walk_to_loco_requested.emit()
	)
	pb_h.add_child(_walk_loco_btn)

	root_v.add_child(UITheme.make_etch_divider())

	# 3-Column Mechanical Cockpit Body
	var cols := HBoxContainer.new()
	cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 12)
	root_v.add_child(cols)

	# =========================================================================
	# LEFT COLUMN: ĐỒNG HỒ ĐO & TRẠNG THÁI (2x2 Scratched-Glass Analog Gauges)
	# =========================================================================
	var left_col := PanelContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_col.size_flags_stretch_ratio = 1.05
	left_col.add_theme_stylebox_override("panel", UITheme.make_inset_box(10, 8))
	cols.add_child(left_col)

	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 8)
	left_col.add_child(lv)

	_left_hdr_lbl = Label.new()
	UITheme.style_label(_left_hdr_lbl, UITheme.FONT_LABEL, UITheme.COLOR_TEXT_PRIMARY, true)
	lv.add_child(_left_hdr_lbl)

	var gauge_grid := GridContainer.new()
	gauge_grid.columns = 2
	gauge_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gauge_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gauge_grid.add_theme_constant_override("h_separation", 8)
	gauge_grid.add_theme_constant_override("v_separation", 8)
	lv.add_child(gauge_grid)

	_gauge_speed = AnalogDialGauge.new()
	_gauge_speed.name = "GaugeSpeed"
	_gauge_speed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_gauge_speed.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gauge_grid.add_child(_gauge_speed)

	_gauge_fuel = AnalogDialGauge.new()
	_gauge_fuel.name = "GaugeDieselFuel"
	_gauge_fuel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_gauge_fuel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gauge_grid.add_child(_gauge_fuel)

	_gauge_engine = AnalogDialGauge.new()
	_gauge_engine.name = "GaugeEngineCondition"
	_gauge_engine.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_gauge_engine.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gauge_grid.add_child(_gauge_engine)

	_gauge_power = AnalogDialGauge.new()
	_gauge_power.name = "GaugeElectricalLoad"
	_gauge_power.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_gauge_power.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gauge_grid.add_child(_gauge_power)

	# =========================================================================
	# CENTER COLUMN: ĐIỀU KHIỂN HÀNH TRÌNH (Throttle, E-Brake, Ignition, Switches)
	# =========================================================================
	var center_col := PanelContainer.new()
	center_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center_col.size_flags_stretch_ratio = 1.02
	center_col.add_theme_stylebox_override("panel", UITheme.make_inset_box(10, 8))
	cols.add_child(center_col)

	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 8)
	center_col.add_child(cv)

	_center_hdr_lbl = Label.new()
	UITheme.style_label(_center_hdr_lbl, UITheme.FONT_LABEL, UITheme.COLOR_TEXT_PRIMARY, true)
	cv.add_child(_center_hdr_lbl)

	var levers_row := HBoxContainer.new()
	levers_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	levers_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	levers_row.add_theme_constant_override("separation", 8)
	cv.add_child(levers_row)

	_throttle_lever = NotchedThrottleLever.new()
	_throttle_lever.name = "NotchedThrottleLever"
	_throttle_lever.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_throttle_lever.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_throttle_lever.notch_changed.connect(func(n: int) -> void: set_throttle_notch_interactive(n, true))
	levers_row.add_child(_throttle_lever)

	_ebrake_lever = EmergencyBrakeLever.new()
	_ebrake_lever.name = "EmergencyBrakePullLever"
	_ebrake_lever.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_ebrake_lever.brake_pulled.connect(pull_emergency_brake)
	levers_row.add_child(_ebrake_lever)

	var switches_row := HBoxContainer.new()
	switches_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	switches_row.add_theme_constant_override("separation", 6)
	cv.add_child(switches_row)

	_ignition_btn = IgnitionPushButton.new()
	_ignition_btn.name = "IgnitionPushButton"
	_ignition_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ignition_btn.ignition_pressed.connect(press_ignition_button)
	switches_row.add_child(_ignition_btn)

	_sw_generator = MetalFlipSwitch.new()
	_sw_generator.name = "SwitchAuxGenerator"
	_sw_generator.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sw_generator.switch_toggled.connect(func(_idx: int) -> void: flip_generator_switch())
	switches_row.add_child(_sw_generator)

	_sw_silent = MetalFlipSwitch.new()
	_sw_silent.name = "SwitchSilentRunning"
	_sw_silent.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sw_silent.switch_toggled.connect(func(_idx: int) -> void: flip_silent_switch())
	switches_row.add_child(_sw_silent)

	_sw_heating = MetalFlipSwitch.new()
	_sw_heating.name = "SwitchCabinHeating"
	_sw_heating.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sw_heating.switch_toggled.connect(func(idx: int) -> void: _on_heating_switch_idx(idx))
	switches_row.add_child(_sw_heating)

	# =========================================================================
	# RIGHT COLUMN: HÀNH TRÌNH & BẢO TRÌ (Monochrome Clipboard + Maintenance + CTA)
	# =========================================================================
	var right_col := PanelContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_col.size_flags_stretch_ratio = 0.96
	right_col.add_theme_stylebox_override("panel", UITheme.make_inset_box(10, 8))
	cols.add_child(right_col)

	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 7)
	right_col.add_child(rv)

	_right_hdr_lbl = Label.new()
	UITheme.style_label(_right_hdr_lbl, UITheme.FONT_LABEL, UITheme.COLOR_TEXT_PRIMARY, true)
	rv.add_child(_right_hdr_lbl)

	# Monochrome Clipboard Route Card
	var clipboard := PanelContainer.new()
	clipboard.name = "MonochromeRouteClipboard"
	clipboard.add_theme_stylebox_override("panel", UITheme.make_slot_card(true, false, 12, 10))
	rv.add_child(clipboard)

	var clip_v := VBoxContainer.new()
	clip_v.add_theme_constant_override("separation", 5)
	clipboard.add_child(clip_v)

	_clip_dest_lbl = Label.new()
	_clip_dest_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.style_label(_clip_dest_lbl, UITheme.FONT_BODY, UITheme.COLOR_TEXT_PRIMARY, true)
	clip_v.add_child(_clip_dest_lbl)

	_clip_dist_lbl = Label.new()
	UITheme.style_label(_clip_dist_lbl, UITheme.FONT_SMALL, UITheme.COLOR_TEXT_SECONDARY)
	clip_v.add_child(_clip_dist_lbl)

	_clip_fuel_lbl = Label.new()
	_clip_fuel_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.style_label(_clip_fuel_lbl, UITheme.FONT_SMALL, UITheme.COLOR_TEXT_PRIMARY, true)
	clip_v.add_child(_clip_fuel_lbl)

	_clip_gate_lbl = Label.new()
	_clip_gate_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.style_label(_clip_gate_lbl, UITheme.FONT_TINY, UITheme.COLOR_TEXT_MUTED)
	clip_v.add_child(_clip_gate_lbl)

	_map_btn = Button.new()
	_map_btn.name = "LocoSelectDestinationButton"
	_map_btn.custom_minimum_size = Vector2(0, 36)
	UITheme.style_secondary_button(_map_btn, UITheme.FONT_SMALL, false, 10, 5)
	_map_btn.pressed.connect(func() -> void:
		close_panel()
		select_destination_requested.emit()
	)
	rv.add_child(_map_btn)

	_refuel_btn = Button.new()
	_refuel_btn.name = "LocoRefuelButton"
	_refuel_btn.custom_minimum_size = Vector2(0, 36)
	UITheme.style_secondary_button(_refuel_btn, UITheme.FONT_SMALL, false, 10, 5)
	_refuel_btn.pressed.connect(func() -> void:
		_play_clunk_sfx()
		action_requested.emit("refuel", {"immediate": true})
		refresh_ui()
	)
	rv.add_child(_refuel_btn)

	_repair_eng_btn = Button.new()
	_repair_eng_btn.name = "LocoRepairEngineButton"
	_repair_eng_btn.custom_minimum_size = Vector2(0, 36)
	UITheme.style_secondary_button(_repair_eng_btn, UITheme.FONT_SMALL, false, 10, 5)
	_repair_eng_btn.pressed.connect(func() -> void:
		_play_clunk_sfx()
		action_requested.emit("repair_engine", {"immediate": true})
		refresh_ui()
	)
	rv.add_child(_repair_eng_btn)

	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rv.add_child(sp)

	_status_alert_lbl = Label.new()
	_status_alert_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.style_label(_status_alert_lbl, UITheme.FONT_TINY, UITheme.COLOR_TEXT_PRIMARY, true)
	rv.add_child(_status_alert_lbl)

	_depart_btn = Button.new()
	_depart_btn.name = "LocoPullThrottleDepartCTA"
	_depart_btn.custom_minimum_size = Vector2(0, 48)
	UITheme.style_primary_cta_button(_depart_btn, UITheme.FONT_SECTION, 14, 9)
	_depart_btn.pressed.connect(func() -> void: press_depart_cta())
	rv.add_child(_depart_btn)


func _current_notch_from_loco() -> int:
	if _selected_notch >= 0:
		return _selected_notch
	if _loco == null:
		return 0
	if int(_loco.throttle_notch) > 0:
		return clampi(int(_loco.throttle_notch), 0, 4)
	if not bool(_loco.is_moving()) and bool(_loco.brake_engaged):
		return 0
	var tier: String = str(_loco.speed_tier)
	match tier:
		"economy": return 1
		"normal": return 2
		"fast": return 3
		"max": return 4
	return 0


func set_throttle_notch_interactive(notch: int, from_user: bool = true) -> void:
	var n: int = clampi(notch, 0, 4)
	if from_user:
		_selected_notch = n
	if _throttle_lever != null:
		_throttle_lever.set_notch(n, not from_user)
	if not from_user or _loco == null:
		return
	_play_clunk_sfx()
	if n == 0:
		_loco.throttle_notch = 0
		action_requested.emit("stop", {})
	else:
		var tier: String = NOTCH_TIERS[n]
		action_requested.emit("set_speed_tier", {"tier": tier, "notch": n})
		_loco.throttle_notch = n
	refresh_ui()


func pull_emergency_brake() -> void:
	_ebrake_armed = false
	_selected_notch = 0
	_play_clunk_sfx("ebrake")
	if _throttle_lever != null:
		_throttle_lever.set_notch(0, false)
	action_requested.emit("emergency_brake", {})
	_last_alert_text = "⚠ ĐÃ KÉO PHANH KHẨN CẤP — ĐOÀN TÀU HÃM DỪNG!" if _is_vi() else "⚠ EMERGENCY BRAKE PULLED — HALTING TRAIN!"
	refresh_ui()


func press_ignition_button() -> void:
	_play_clunk_sfx("ignition")
	action_requested.emit("toggle_engine", {})
	_last_alert_text = ""
	refresh_ui()


func flip_generator_switch() -> void:
	_play_clunk_sfx()
	action_requested.emit("toggle_generators", {})
	refresh_ui()


func flip_silent_switch() -> void:
	_play_clunk_sfx()
	action_requested.emit("toggle_silent_running", {})
	refresh_ui()


func _on_heating_switch_idx(idx: int) -> void:
	var modes: Array[String] = ["off", "eco", "high"]
	var m: String = modes[clampi(idx, 0, 2)]
	set_heating_switch(m)


func set_heating_switch(mode: String) -> void:
	_play_clunk_sfx()
	action_requested.emit("set_heating_mode", {"mode": mode})
	refresh_ui()


func _compute_route_clipboard_info(mech_skill: int) -> Dictionary:
	var cur_city_id: String = str(_network.current_location_id) if _network != null else "starting_siding"
	var dest_id: String = str(_loco.selected_destination_id) if _loco != null else ""
	var dist_km: float = 0.0
	var has_explicit_dest: bool = (_loco != null and bool(_loco.has_active_route()))

	if has_explicit_dest:
		dist_km = float(_loco.get_remaining_route_km())
	elif _network != null:
		# Preview next forward city on clipboard even before route lock-in
		var best_unvisited_km: float = 1e9
		var best_any_km: float = 1e9
		var pick_unvisited: String = ""
		var pick_any: String = ""
		for adj in _network.adjacency.get(cur_city_id, []):
			var tid: String = str(adj.get("to", ""))
			if tid == "":
				continue
			var d: float = float(adj.get("distance_km", 20.0))
			if d < best_any_km:
				best_any_km = d
				pick_any = tid
			if not bool(_network.is_visited(tid)) and not bool(_network.is_edge_blocked(cur_city_id, tid)) and d < best_unvisited_km:
				best_unvisited_km = d
				pick_unvisited = tid
		dest_id = pick_unvisited if pick_unvisited != "" else pick_any
		dist_km = best_unvisited_km if pick_unvisited != "" else (best_any_km if pick_any != "" else 0.0)

	var eng_cond: float = float(_loco.engine_condition) if _loco != null else 86.0
	var cur_fuel: float = float(_loco.fuel_liters) if _loco != null else 0.0
	var tier: String = str(_loco.speed_tier) if _loco != null else "normal"
	var req_fuel: float = BalanceScript.estimate_fuel_for_distance(dist_km, tier, maxf(eng_cond, 40.0), mech_skill) if dist_km > 0.01 else 15.0
	var fuel_ok: bool = (cur_fuel + 0.05 >= req_fuel) and cur_fuel > 0.5
	var dest_name: String = _network.get_location_name(dest_id) if (_network != null and dest_id != "") else ""
	return {
		"has_explicit_dest": has_explicit_dest,
		"dest_id": dest_id,
		"dest_name": dest_name,
		"distance_km": dist_km,
		"required_fuel_l": req_fuel,
		"current_fuel_l": cur_fuel,
		"fuel_ok": fuel_ok,
	}


func press_depart_cta() -> Dictionary:
	var vi: bool = _is_vi()
	if _loco == null:
		return {"ok": false, "reason": "no_loco"}
	if not bool(_loco.engine_started):
		_last_alert_text = "⚠ Động cơ đang TẮT — Hãy nhấn nút KHỞI ĐỘNG MÁY trước!" if vi else "⚠ Engine is OFF — Press IGNITION START first!"
		refresh_ui()
		return {"ok": false, "reason": "engine_off"}
	if not bool(_loco.has_active_route()):
		_last_alert_text = "⚠ Chưa khóa tuyến đường — Hãy nhấn CHỌN ĐÍCH ĐẾN!" if vi else "⚠ No destination locked — Click SELECT DESTINATION!"
		refresh_ui()
		return {"ok": false, "reason": "no_destination"}

	var mech_skill: int = int(_survivor.profile.skill_mechanics) if (_survivor != null and _survivor.profile != null) else 50
	var clip: Dictionary = _compute_route_clipboard_info(mech_skill)
	if not bool(clip["fuel_ok"]):
		_last_alert_text = ("⚠ Thiếu dầu Diesel (Cần %.0f L / Hiện có %.0f L)!" % [float(clip["required_fuel_l"]), float(clip["current_fuel_l"])]) if vi else ("⚠ Insufficient Diesel (Need %.0f L / Have %.0f L)!" % [float(clip["required_fuel_l"]), float(clip["current_fuel_l"])])
		refresh_ui()
		return {"ok": false, "reason": "low_fuel"}

	# Engage throttle notch (>= 2 / 40 km/h if currently at 0) and depart!
	if _throttle_lever != null and _throttle_lever.current_notch <= 0:
		_selected_notch = 2
		_throttle_lever.set_notch(2, false)
		action_requested.emit("set_speed_tier", {"tier": "normal", "notch": 2})
		_loco.throttle_notch = 2
	_play_clunk_sfx()
	_last_alert_text = "✓ Đã kéo cần ga — Đoàn tàu bắt đầu lăn bánh!" if vi else "✓ Throttle engaged — Train departing!"
	action_requested.emit("depart", {})
	refresh_ui()
	return {"ok": true, "reason": ""}


func refresh_ui() -> void:
	if _loco == null or _title_lbl == null:
		return
	var vi: bool = _is_vi()
	var mech_skill: int = int(_survivor.profile.skill_mechanics) if (_survivor != null and _survivor.profile != null) else 50
	var spd: float = float(_loco.current_speed_kmh)
	var tgt_spd: float = float(_loco.target_speed_kmh)
	var fuel: float = float(_loco.fuel_liters)
	var fuel_cap: float = maxf(1.0, float(_loco.fuel_capacity))
	var range_km: float = float(_loco.get_estimated_range_km(mech_skill))
	var eng_cond: float = float(_loco.engine_condition)
	var elec_cond: float = float(_loco.electrical_health)
	var eng_on: bool = bool(_loco.engine_started)
	var moving: bool = bool(_loco.is_moving())

	var sup_kw: float = float(_utilities.supply_kw) if _utilities != null else 3.2
	var dem_kw: float = float(_utilities.demand_kw) if _utilities != null else 1.6
	var load_pct: float = float(_utilities.electrical_load_pct) if _utilities != null else float(_loco.electrical_load_pct)
	var cab_t: float = float(_utilities.cabin_temp_c) if _utilities != null else 16.5
	var ext_t: float = float(_utilities.exterior_temp_c) if _utilities != null else 5.0

	_title_lbl.text = "BUỒNG LÁI ĐẦU MÁY DIESEL V-12" if vi else "DIESEL V-12 LOCOMOTIVE COCKPIT"
	_telemetry_lbl.text = "%.0f / %.0f km/h  •  %.0f / %.0f L  •  %s %.0f%%  •  %s %.0f%%" % [
		spd, tgt_spd, fuel, fuel_cap,
		"Máy" if vi else "Eng", eng_cond,
		"Điện" if vi else "Elec", elec_cond,
	]

	var in_loco: bool = (not _survivor_away) and _survivor != null and str(_survivor.current_car_id) == "locomotive"
	_presence_banner.visible = not in_loco
	if not in_loco:
		_presence_lbl.text = "Người điều khiển chưa đứng trong Buồng lái Đầu máy." if vi else "Operator is not currently inside the Locomotive Cab."
		_walk_loco_btn.text = "ĐI TỚI ĐẦU MÁY ▶" if vi else "WALK TO CAB ▶"

	_left_hdr_lbl.text = "ĐỒNG HỒ ĐO & TRẠNG THÁI" if vi else "ANALOG GAUGES & TELEMETRY"
	_center_hdr_lbl.text = "ĐIỀU KHIỂN HÀNH TRÌNH" if vi else "MECHANICAL DRIVE CONTROLS"
	_right_hdr_lbl.text = "HÀNH TRÌNH & BẢO TRÌ" if vi else "ROUTE CLIPBOARD & SERVICE"

	# 1. Update 4 Scratched-Glass Analog Dial Gauges
	_gauge_speed.set_gauge_state(
		"TỐC ĐỘ" if vi else "SPEED",
		spd / 80.0,
		"%.0f km/h" % spd,
		("Mục tiêu: %.0f km/h" % tgt_spd) if vi else ("Target: %.0f km/h" % tgt_spd),
		false
	)
	_gauge_fuel.set_gauge_state(
		"DẦU DIESEL" if vi else "DIESEL",
		fuel / fuel_cap,
		"%.0f / %.0f L" % [fuel, fuel_cap],
		("Tầm chạy: ~%.0f km" % range_km) if vi else ("Range: ~%.0f km" % range_km),
		fuel < 40.0
	)
	_gauge_engine.set_gauge_state(
		"ĐỘNG CƠ" if vi else "ENGINE",
		eng_cond / 100.0,
		"%.0f%%" % eng_cond,
		("Đạt chuẩn (>=40%)" if eng_cond >= 40.0 else "⚠ Hư hỏng (<40%)") if vi else ("Serviceable" if eng_cond >= 40.0 else "⚠ Damaged (<40%)"),
		eng_cond < 40.0
	)
	_gauge_power.set_gauge_state(
		"TẢI ĐIỆN" if vi else "POWER",
		clampf(load_pct / 100.0, 0.0, 1.0),
		"%.1f / %.1f kW • %.0f%%" % [dem_kw, sup_kw, load_pct],
		("Khoang %+.0f°C | Ngoài %+.0f°C" % [cab_t, ext_t]) if vi else ("Cabin %+.0f°C | Out %+.0f°C" % [cab_t, ext_t]),
		load_pct > 100.0
	)

	# 2. Update Mechanical Levers, Ignition & Flip Switches
	_throttle_lever.is_vi = vi
	if not _throttle_lever.is_dragging:
		_throttle_lever.set_notch(_current_notch_from_loco(), false)
	_ebrake_lever.is_vi = vi
	_ignition_btn.is_vi = vi
	_ignition_btn.engine_on = eng_on
	_ignition_btn.queue_redraw()

	var gen_on: bool = (_utilities == null or bool(_utilities.generators_master_on))
	_sw_generator.title_text = "MÁY PHÁT PHỤ" if vi else "AUX GEN"
	_sw_generator.state_labels = ["TẮT", "BẬT"] if vi else ["OFF", "ON"]
	_sw_generator.state_idx = 1 if gen_on else 0
	_sw_generator.queue_redraw()

	var silent_on: bool = (_threat != null and bool(_threat.silent_running))
	_sw_silent.title_text = "TĨNH LẶNG" if vi else "SILENT"
	_sw_silent.state_labels = ["TẮT", "BẬT"] if vi else ["OFF", "ON"]
	_sw_silent.state_idx = 1 if silent_on else 0
	_sw_silent.queue_redraw()

	var hmode: String = str(_utilities.heating_mode) if _utilities != null else "eco"
	_sw_heating.title_text = "SƯỞI KHOANG" if vi else "HEATING"
	_sw_heating.state_labels = ["TẮT", "TIẾT KIỆM", "CAO"] if vi else ["OFF", "ECO", "HIGH"]
	_sw_heating.state_idx = 0 if hmode == "off" else (2 if hmode == "high" else 1)
	_sw_heating.queue_redraw()

	# 3. Update Right Clipboard & Service Buttons
	var clip: Dictionary = _compute_route_clipboard_info(mech_skill)
	var has_dest: bool = bool(clip["has_explicit_dest"])
	var dest_nm: String = str(clip["dest_name"])
	if has_dest:
		_clip_dest_lbl.text = ("ĐÍCH ĐẾN: %s" % dest_nm) if vi else ("DESTINATION: %s" % dest_nm)
	elif dest_nm != "":
		_clip_dest_lbl.text = ("ĐÍCH ĐẾN GỢI Ý: %s (Chưa khóa)" % dest_nm) if vi else ("NEXT TOWN: %s (Unlocked)" % dest_nm)
	else:
		_clip_dest_lbl.text = "ĐÍCH ĐẾN: Chưa chọn" if vi else "DESTINATION: None selected"

	_clip_dist_lbl.text = ("Khoảng cách: %.0f km" % float(clip["distance_km"])) if vi else ("Distance: %.0f km" % float(clip["distance_km"]))

	var req_f: float = float(clip["required_fuel_l"])
	var fuel_ok: bool = bool(clip["fuel_ok"])
	var fuel_mark: String = "✓" if fuel_ok else ("⚠ Thiếu dầu" if vi else "⚠ Low fuel")
	_clip_fuel_lbl.text = ("Nhiên liệu cần: %.0f L (Hiện có: %.0f L %s)" % [req_f, fuel, fuel_mark]) if vi else ("Fuel required: %.0f L (Have: %.0f L %s)" % [req_f, fuel, fuel_mark])

	var gate_notes: Array[String] = []
	gate_notes.append(("Động cơ: %s" % (("ĐÃ NỔ MÁY ✓" if eng_on else "ĐANG TẮT") if vi else ("RUNNING ✓" if eng_on else "OFF"))))
	if _city_mgr != null and _network != null:
		var cur_cid: String = str(_network.current_location_id)
		if not bool(_city_mgr.is_city_blocker_cleared(cur_cid)):
			var bi: Dictionary = _city_mgr.get_city_blocker_info(cur_cid)
			gate_notes.append(("⚠ Chướng ngại ray: %s" % str(bi.get("name", ""))) if vi else ("⚠ Rail blocker: %s" % str(bi.get("name", ""))))
	_clip_gate_lbl.text = "  •  ".join(gate_notes)

	var cans_q: int = int(_inv.get_total_qty("diesel_jerrycan")) if _inv != null else 0
	var parts_q: int = int(_inv.get_total_qty("mechanical_parts")) if _inv != null else 0

	_map_btn.text = "CHỌN ĐÍCH ĐẾN (BẢN ĐỒ ĐƯỜNG SẮT)" if vi else "SELECT DESTINATION (RAILWAY MAP)"
	_refuel_btn.text = ("TIẾP NHIÊN LIỆU (+50L — Cần: 1 Can dầu Diesel [%d])" % cans_q) if vi else ("REFUEL (+50L — Needs: 1 Diesel Can [%d])" % cans_q)
	_refuel_btn.disabled = (cans_q <= 0 or fuel >= fuel_cap - 0.5 or not in_loco)

	_repair_eng_btn.text = ("SỬA ĐỘNG CƠ (Cần: 1 Phụ tùng cơ khí [%d])" % parts_q) if vi else ("REPAIR ENGINE (Needs: 1 Mechanical Parts [%d])" % parts_q)
	_repair_eng_btn.disabled = (parts_q <= 0 or eng_cond >= 99.5 or not in_loco)

	_status_alert_lbl.text = _last_alert_text
	_status_alert_lbl.visible = (_last_alert_text != "")

	if moving:
		_depart_btn.text = "ĐANG HÀNH TRÌNH ▶" if vi else "EN ROUTE ▶"
		_depart_btn.disabled = true
	else:
		_depart_btn.text = "KÉO GA KHỞI HÀNH ▶" if vi else "PULL THROTTLE & DEPART ▶"
		_depart_btn.disabled = not in_loco
