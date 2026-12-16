extends Button

# Minimalist monochrome circular interaction button with live radial progress ring,
# remaining action duration readout, and long-press tooltip (V0.4.3).
# Optimization: _process is OFF by default and only enabled while actively pressed (saves 21 _process calls/frame).

signal long_pressed(station_id: String, global_pos: Vector2)

var station_id: String = ""
var action_progress: float = 0.0
var remaining_sec: float = 0.0

var _press_elapsed: float = 0.0
var _long_fired: bool = false


func _ready() -> void:
	custom_minimum_size = Vector2(38, 38)
	expand_icon = true
	icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	set_process(false)
	button_down.connect(_on_down)
	button_up.connect(_on_up)


func set_action_progress(prog_01: float, rem_sec: float) -> void:
	var p := clampf(prog_01, 0.0, 1.0)
	var r := maxf(0.0, rem_sec)
	if absf(p - action_progress) > 0.01 or absf(r - remaining_sec) > 0.15 or (p <= 0.005 and action_progress > 0.005):
		action_progress = p
		remaining_sec = r
		queue_redraw()


func _process(delta: float) -> void:
	if not _long_fired:
		_press_elapsed += delta
		if _press_elapsed >= 0.45:
			_long_fired = true
			set_process(false)
			long_pressed.emit(station_id, global_position + size * 0.5)


func _on_down() -> void:
	_press_elapsed = 0.0
	_long_fired = false
	set_process(true)


func _on_up() -> void:
	set_process(false)


func _draw() -> void:
	if action_progress <= 0.005:
		return
	var center := size * 0.5
	var radius := minf(size.x, size.y) * 0.5 + 4.0
	draw_arc(center, radius, 0.0, TAU, 32, Color(0.05, 0.06, 0.08, 0.92), 4.2, true)
	draw_arc(center, radius, -PI * 0.5, -PI * 0.5 + TAU * action_progress, 32, Color(0.98, 0.88, 0.64, 1.0), 4.0, true)
	if remaining_sec > 0.05:
		var fnt := get_theme_default_font()
		if fnt != null:
			var txt := "%.1fs" % remaining_sec
			draw_rect(Rect2(Vector2(center.x - 16.0, size.y + 3.0), Vector2(32.0, 14.0)), Color(0.04, 0.045, 0.055, 0.88), true)
			draw_string(fnt, Vector2(center.x - 14.0, size.y + 13.5), txt, HORIZONTAL_ALIGNMENT_CENTER, 30, 10, Color(0.98, 0.92, 0.80))
