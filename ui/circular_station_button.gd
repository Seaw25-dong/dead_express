extends Button

# Minimalist monochrome circular interaction button with live radial progress ring,
# subtle walk-to-interact target pulse ring (V0.8.8), remaining action duration readout,
# and long-press tooltip.
# Optimization: _process is OFF by default and only enabled while actively pressed or targeted for walk-to-interact.

signal long_pressed(station_id: String, global_pos: Vector2)

var station_id: String = ""
var action_progress: float = 0.0
var remaining_sec: float = 0.0
var pending_walk_target: bool = false

var _is_pressing: bool = false
var _press_elapsed: float = 0.0
var _long_fired: bool = false
var _walk_pulse_phase: float = 0.0


func _ready() -> void:
	custom_minimum_size = Vector2(38, 38)
	expand_icon = true
	icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	set_process(false)
	button_down.connect(_on_down)
	button_up.connect(_on_up)


func set_pending_walk_target(active: bool) -> void:
	if pending_walk_target == active:
		return
	pending_walk_target = active
	_walk_pulse_phase = 0.0
	set_process(pending_walk_target or (_is_pressing and not _long_fired))
	queue_redraw()


func set_action_progress(prog_01: float, rem_sec: float) -> void:
	var p := clampf(prog_01, 0.0, 1.0)
	var r := maxf(0.0, rem_sec)
	if absf(p - action_progress) > 0.01 or absf(r - remaining_sec) > 0.15 or (p <= 0.005 and action_progress > 0.005):
		action_progress = p
		remaining_sec = r
		queue_redraw()


func _process(delta: float) -> void:
	if _is_pressing and not _long_fired:
		_press_elapsed += delta
		if _press_elapsed >= 0.45:
			_long_fired = true
			if not pending_walk_target:
				set_process(false)
			long_pressed.emit(station_id, global_position + size * 0.5)
	if pending_walk_target:
		_walk_pulse_phase += delta * 4.4
		queue_redraw()


func _on_down() -> void:
	_is_pressing = true
	_press_elapsed = 0.0
	_long_fired = false
	set_process(true)


func _on_up() -> void:
	_is_pressing = false
	if not pending_walk_target:
		set_process(false)


func _draw() -> void:
	var center := size * 0.5
	var base_radius := minf(size.x, size.y) * 0.5
	if pending_walk_target and action_progress <= 0.005:
		var pulse_01 := 0.5 + 0.5 * sin(_walk_pulse_phase)
		var ring_r := base_radius + 3.0 + pulse_01 * 3.2
		var alpha := lerpf(0.32, 0.86, pulse_01)
		draw_arc(center, ring_r, 0.0, TAU, 32, Color(0.92, 0.92, 0.92, alpha), 2.0, true)
		draw_arc(center, base_radius + 1.2, 0.0, TAU, 28, Color(0.88, 0.88, 0.88, 0.52), 1.2, true)
	if action_progress <= 0.005:
		return
	var radius := base_radius + 4.0
	draw_arc(center, radius, 0.0, TAU, 32, Color(0.04, 0.04, 0.04, 0.94), 4.2, true)
	draw_arc(center, radius, -PI * 0.5, -PI * 0.5 + TAU * action_progress, 32, Color(0.92, 0.92, 0.92, 1.0), 3.8, true)
	if remaining_sec > 0.05:
		var fnt := get_theme_default_font()
		if fnt != null:
			var txt := "%.1fs" % remaining_sec
			draw_rect(Rect2(Vector2(center.x - 16.0, size.y + 3.0), Vector2(32.0, 14.0)), Color(0.04, 0.04, 0.04, 0.92), true)
			draw_string(fnt, Vector2(center.x - 14.0, size.y + 13.5), txt, HORIZONTAL_ALIGNMENT_CENTER, 30, 10, Color(0.92, 0.92, 0.92))
