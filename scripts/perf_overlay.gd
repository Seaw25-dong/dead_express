extends PanelContainer

const REFRESH_INTERVAL := 0.25

var _title_label: Label
var _metrics_label: Label
var _accum_time: float = 0.0
var _frame_time_ms: float = 16.67
var _renderer_label: String = ""
var _last_snapshot: Dictionary = {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# V0.8.6 Screen D: Strictly hidden by default during normal gameplay (toggleable in Settings -> Developer/Debug)
	visible = false

	if not OS.is_debug_build():
		set_process(false)
		return

	_build_ui()
	_renderer_label = _detect_renderer_string()
	_refresh_metrics()
	set_process(false)

	var vp := get_viewport()
	if vp:
		vp.size_changed.connect(_refresh_metrics)


func _build_ui() -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.055, 0.062, 0.072, 0.78)
	style.border_color = Color(0.42, 0.46, 0.50, 0.55)
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	add_theme_stylebox_override("panel", style)

	var vbox := VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 2)
	add_child(vbox)

	_title_label = Label.new()
	_title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_label.text = "DEV PERF"
	_title_label.add_theme_font_size_override("font_size", 10)
	_title_label.add_theme_color_override("font_color", Color(0.84, 0.62, 0.40))
	vbox.add_child(_title_label)

	_metrics_label = Label.new()
	_metrics_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_metrics_label.add_theme_font_size_override("font_size", 11)
	_metrics_label.add_theme_color_override("font_color", Color(0.84, 0.87, 0.90))
	vbox.add_child(_metrics_label)


func set_overlay_visible(should_show: bool) -> void:
	if not OS.is_debug_build():
		visible = false
		set_process(false)
		return
	visible = should_show
	set_process(should_show)
	if visible:
		_refresh_metrics()


func _process(delta: float) -> void:
	var inst_ms := delta * 1000.0
	_frame_time_ms = lerpf(_frame_time_ms, inst_ms, 0.18)
	_accum_time += delta
	if _accum_time >= REFRESH_INTERVAL:
		_accum_time = 0.0
		_refresh_metrics()


func _detect_renderer_string() -> String:
	var method := str(RenderingServer.get_current_rendering_method())
	if method.is_empty():
		method = str(ProjectSettings.get_setting("rendering/renderer/rendering_method", "gl_compatibility"))
	var adapter := str(RenderingServer.get_video_adapter_name()).strip_edges()
	if adapter.is_empty():
		return method
	if adapter.length() > 24:
		adapter = adapter.substr(0, 24) + "..."
	return "%s (%s)" % [method, adapter]


func _refresh_metrics() -> void:
	var fps := Engine.get_frames_per_second()
	var proc_ms := Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	var display_ms := _frame_time_ms if _frame_time_ms > 0.01 else proc_ms
	var mem_static_mb := Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0
	var mem_peak_mb := Performance.get_monitor(Performance.MEMORY_STATIC_MAX) / 1048576.0
	var draw_calls := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var rendered_objects := int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))

	var win_size := DisplayServer.window_get_size()
	if win_size.x <= 0 or win_size.y <= 0:
		var vp := get_viewport()
		if vp:
			win_size = Vector2i(vp.get_visible_rect().size)
	var aspect := float(win_size.x) / maxf(1.0, float(win_size.y))
	var form_hint := "Folded" if aspect >= 1.95 else ("Unfolded" if aspect <= 1.45 else "Landscape")
	var res_str := "%dx%d (%s %.2f:1)" % [win_size.x, win_size.y, form_hint, aspect]
	var sm := get_node_or_null("/root/SettingsManager")
	var preset_str := str(sm.get_graphics_preset_name()) if (sm != null and sm.has_method("get_graphics_preset_name")) else "Balanced"
	var scale_pct := int(round(float(sm.render_resolution_scale) * 100.0)) if sm != null else 100
	var cap_fps := int(sm.fps_limit) if sm != null else 60

	_last_snapshot = {
		"fps": fps,
		"frame_time_ms": display_ms,
		"memory_static_mb": mem_static_mb,
		"memory_peak_mb": mem_peak_mb,
		"draw_calls": draw_calls,
		"rendered_objects": rendered_objects,
		"renderer": _renderer_label,
		"resolution": res_str,
		"window_size": win_size,
		"preset": preset_str,
		"render_scale_pct": scale_pct,
		"fps_limit": cap_fps,
	}

	if _metrics_label != null:
		_metrics_label.text = (
			"FPS: %d/%d  |  Frame: %.2f ms\n" % [fps, cap_fps, display_ms]
			+ "Preset: %s (3D %d%%)  |  Mem: %.1f MB\n" % [preset_str, scale_pct, mem_static_mb]
			+ "Draws: %d  |  Objects: %d\n" % [draw_calls, rendered_objects]
			+ "Renderer: %s\n" % _renderer_label
			+ "Viewport: %s" % res_str
		)


func get_metrics_snapshot() -> Dictionary:
	_refresh_metrics()
	return _last_snapshot.duplicate(true)
