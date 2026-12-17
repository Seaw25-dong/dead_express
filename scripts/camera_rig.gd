extends Node3D

# Fixed realistic side-view cutaway orthographic camera for DEAD EXPRESS V0.4.2.
# Dedicated Gesture State Machine eliminating the Android single-finger-zoom bug:
# - Global touch release/cancel tracking in _input() ensures lifted touches are ALWAYS erased even over UI.
# - Only touches starting in _unhandled_input() enter _world_touches; UI-originated drags stay in UI_INTERACTION.
# - Single-finger PAN strictly preserves orthographic size (_target_size never changes during 1-finger drag).
# - Two-finger PINCH uses real 2-point distance with stable midpoint, jump clamping, baseline reset on touch-count
#   changes, and post-pinch tap lockout so lifting fingers never triggers accidental survivor movement.
# - Double-tapping a survivor portrait focuses on them without altering zoom.

signal viewport_tapped(screen_pos: Vector2, is_double_tap: bool)
signal camera_zoom_changed(ortho_size: float)
signal gesture_state_changed(new_state: int)

enum GestureState {
	IDLE,
	TAP,
	DOUBLE_TAP,
	PAN,
	PINCH,
	UI_INTERACTION,
}

const MIN_ORTHO_SIZE := 4.8  # Sensible close-up limit matching carriage texel density
const MAX_ORTHO_SIZE := 15.8  # Prevents excessive zoom-out during normal gameplay (use dedicated Full Train Overview for all 8 units)
const OVERVIEW_MAX_ORTHO_SIZE := 102.0  # Full 8-unit train overview framing across both folded (23:9) & unfolded (2160x1856) displays
const DEFAULT_ORTHO_SIZE := 9.4
const ScavengeCameraHelper := preload("res://systems/scavenge_camera.gd")
const CAMERA_DEPTH_Z := 24.0
const CAMERA_ELEVATION_OFFSET_Y := 1.95  # Subtle ~4.6 deg elevated side-view cutaway angle
const TAP_MAX_MOVE_PX := 18.0
const DOUBLE_TAP_MAX_MS := 320
const DOUBLE_TAP_MAX_DIST := 52.0
const GESTURE_COOLDOWN_MS := 260
const MIN_PINCH_DIST_PX := 24.0

@export var smoothing: float = 11.0

var camera: Camera3D
var input_enabled: bool = true:
	set(v):
		input_enabled = v
		if not input_enabled:
			reset_gesture_state()

var gesture_state: int = GestureState.IDLE

var _target_pan_x: float = 0.0
var _target_pan_y: float = 2.60
var _target_size: float = DEFAULT_ORTHO_SIZE

var _pan_x: float = 0.0
var _pan_y: float = 2.60
var _ortho_size: float = DEFAULT_ORTHO_SIZE

var _train_bounds: AABB = AABB(Vector3(-15.0, 0.24, -1.8), Vector3(30.0, 4.75, 3.6))
var _default_focus_x: float = 0.0
var _base_center_x: float = 0.0
var _base_center_y: float = 2.60
var _is_overview_active: bool = false
var _has_prev_camera: bool = false
var _prev_pan_x: float = 0.0
var _prev_pan_y: float = 2.60
var _prev_size: float = DEFAULT_ORTHO_SIZE

# V0.8.6 Story-Aware Wide Scavenge Diorama Framing & Strict Backdrop Clamp Mode
var _scavenge_diorama_mode: bool = false
var _diorama_backdrop_rect: Rect2 = Rect2(-20.0, -2.0, 40.0, 16.0)
var _diorama_building_rect: Rect2 = Rect2(-16.0, 0.0, 32.0, 11.5)
var _diorama_default_ortho: float = 12.03
var _diorama_max_ortho: float = 18.5
var _diorama_num_stories: int = 2
var _diorama_backdrop_aspect: float = 2.33

# Strictly separated world vs UI touch tracking
var _world_touches: Dictionary = {}  # index -> Vector2
var _ui_touches: Dictionary = {}     # index -> true
var _primary_touch_idx: int = -1
var _tap_start_pos: Vector2 = Vector2.ZERO
var _tap_moved: bool = false
var _had_pinch_this_sequence: bool = false
var _prev_pinch_dist: float = 0.0
var _prev_pinch_mid: Vector2 = Vector2.ZERO
var _gesture_block_until_ms: int = 0
var _last_tap_time_ms: int = 0
var _last_tap_pos: Vector2 = Vector2.ZERO

# Desktop mouse support (strictly ignored when emulated from touch)
var _mouse_dragging: bool = false
var _mouse_start_pos: Vector2 = Vector2.ZERO
var _mouse_moved: bool = false

var _syncing_from_settings: bool = false
var _shake_timer: float = 0.0
var _shake_duration: float = 0.07
var _shake_intensity: float = 0.0
var _shake_phase: float = 0.0


func _ready() -> void:
	camera = Camera3D.new()
	camera.name = "CutawayOrthoCamera"
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = DEFAULT_ORTHO_SIZE
	camera.near = 0.1
	camera.far = 200.0
	camera.current = true
	add_child(camera)

	var sm := get_node_or_null("/root/SettingsManager")
	if sm != null:
		sm.camera_settings_changed.connect(_on_camera_settings_changed)
		_target_size = clampf(float(sm.camera_distance), MIN_ORTHO_SIZE, MAX_ORTHO_SIZE)

	_apply_immediate()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		reset_gesture_state()


func reset_gesture_state() -> void:
	_world_touches.clear()
	_ui_touches.clear()
	_primary_touch_idx = -1
	_tap_moved = false
	_had_pinch_this_sequence = false
	_prev_pinch_dist = 0.0
	_prev_pinch_mid = Vector2.ZERO
	_mouse_dragging = false
	_mouse_moved = false
	_set_gesture_state(GestureState.IDLE)


func _set_gesture_state(new_state: int) -> void:
	if gesture_state != new_state:
		gesture_state = new_state
		gesture_state_changed.emit(gesture_state)


func get_gesture_state() -> int:
	return gesture_state


func get_active_touch_count() -> int:
	return _world_touches.size()


func configure_for_train(bounds: AABB, initial_focus_x: float = 0.0) -> void:
	if bounds.size.length() < 0.1:
		return
	_scavenge_diorama_mode = false
	_train_bounds = bounds
	_base_center_x = bounds.get_center().x
	_default_focus_x = initial_focus_x
	_base_center_y = bounds.position.y + bounds.size.y * 0.52

	var sm := get_node_or_null("/root/SettingsManager")
	if sm != null:
		_target_size = clampf(float(sm.camera_distance), MIN_ORTHO_SIZE, MAX_ORTHO_SIZE)
	else:
		_target_size = DEFAULT_ORTHO_SIZE

	_is_overview_active = false
	_target_pan_x = _default_focus_x
	_target_pan_y = _base_center_y
	_clamp_targets()
	_apply_immediate()


func configure_for_scavenge_diorama(
	backdrop_rect: Rect2,
	building_rect: Rect2,
	initial_focus_x: float = 0.0,
	num_stories: int = 2,
	backdrop_native_aspect: float = 2.33
) -> Dictionary:
	_scavenge_diorama_mode = true
	_is_overview_active = false
	_diorama_backdrop_rect = backdrop_rect
	_diorama_building_rect = building_rect
	_diorama_num_stories = maxi(1, num_stories)
	_diorama_backdrop_aspect = maxf(1.0, backdrop_native_aspect)

	var aspect := ScavengeCameraHelper.compute_viewport_aspect(get_viewport())
	var sm := get_node_or_null("/root/SettingsManager")
	var base_ortho := clampf(float(sm.camera_distance) if sm != null else DEFAULT_ORTHO_SIZE, 8.2, 11.2)
	var framing: Dictionary = ScavengeCameraHelper.compute_initial_diorama_framing(
		backdrop_rect,
		building_rect,
		aspect,
		base_ortho,
		initial_focus_x,
		_diorama_num_stories,
		_diorama_backdrop_aspect
	)
	_diorama_default_ortho = float(framing["ortho_size"])
	_diorama_max_ortho = float(framing["max_ortho_size"])
	_default_focus_x = float(framing["pan_x"])
	_base_center_x = backdrop_rect.get_center().x
	_base_center_y = float(framing["pan_y"])

	_target_size = _diorama_default_ortho
	_target_pan_x = _default_focus_x
	_target_pan_y = _base_center_y
	_clamp_targets()
	_apply_immediate()
	return get_scavenge_clamp_bounds()


func is_scavenge_diorama_mode() -> bool:
	return _scavenge_diorama_mode


func get_scavenge_clamp_bounds() -> Dictionary:
	var aspect := ScavengeCameraHelper.compute_viewport_aspect(get_viewport())
	return ScavengeCameraHelper.compute_strict_pan_clamp(_diorama_backdrop_rect, _target_size, aspect)


func _push_prev_camera() -> void:
	_prev_pan_x = _target_pan_x
	_prev_pan_y = _target_pan_y
	_prev_size = _target_size
	_has_prev_camera = true


func snap_to_target() -> void:
	_apply_immediate()


func return_to_previous_position(immediate: bool = false) -> bool:
	if not _has_prev_camera:
		return false
	var px := _prev_pan_x
	var py := _prev_pan_y
	var ps := _prev_size
	_push_prev_camera()
	_is_overview_active = ps > MAX_ORTHO_SIZE + 0.5
	_target_pan_x = px
	_target_pan_y = py
	_target_size = clampf(ps, MIN_ORTHO_SIZE, OVERVIEW_MAX_ORTHO_SIZE)
	_clamp_targets()
	if immediate or not _is_smooth_enabled():
		_apply_immediate()
	camera_zoom_changed.emit(_target_size)
	return true


func focus_carriage(car_bounds: AABB, immediate: bool = false) -> void:
	if car_bounds.size.length() < 0.1:
		return
	_push_prev_camera()
	_is_overview_active = false
	_target_pan_x = car_bounds.get_center().x
	_target_pan_y = car_bounds.position.y + car_bounds.size.y * 0.52
	# Keep comfortable playable framing; only pull in from Full Train Overview (never jarring zoom jumps)
	if _target_size > MAX_ORTHO_SIZE:
		_target_size = clampf(DEFAULT_ORTHO_SIZE, MIN_ORTHO_SIZE, MAX_ORTHO_SIZE)
	_clamp_targets()
	if immediate or not _is_smooth_enabled():
		_apply_immediate()
	camera_zoom_changed.emit(_target_size)


func reset_camera(immediate: bool = false) -> void:
	_push_prev_camera()
	_is_overview_active = false
	var sm := get_node_or_null("/root/SettingsManager")
	_target_pan_x = _default_focus_x
	_target_pan_y = _base_center_y
	_target_size = clampf(float(sm.camera_distance) if sm != null else DEFAULT_ORTHO_SIZE, MIN_ORTHO_SIZE, MAX_ORTHO_SIZE)
	_clamp_targets()
	if immediate or not _is_smooth_enabled():
		_apply_immediate()
	camera_zoom_changed.emit(_target_size)


func apply_distance_immediately(new_size: float, immediate: bool = false) -> void:
	_target_size = clampf(new_size, MIN_ORTHO_SIZE, MAX_ORTHO_SIZE)
	_clamp_targets()
	if immediate or not _is_smooth_enabled():
		_apply_immediate()
	camera_zoom_changed.emit(_target_size)


func pan_by(delta_world_x: float, delta_world_y: float = 0.0) -> void:
	_target_pan_x += delta_world_x
	_target_pan_y += delta_world_y
	_clamp_targets()
	if not _is_smooth_enabled():
		_apply_immediate()


func zoom_by(factor: float, persist_custom: bool = true) -> void:
	var min_lim := ScavengeCameraHelper.MIN_SCAVENGE_ORTHO_SIZE if _scavenge_diorama_mode else MIN_ORTHO_SIZE
	var max_lim := OVERVIEW_MAX_ORTHO_SIZE if _is_overview_active else MAX_ORTHO_SIZE
	if _scavenge_diorama_mode:
		max_lim = ScavengeCameraHelper.compute_max_safe_ortho_size(_diorama_backdrop_rect, ScavengeCameraHelper.compute_viewport_aspect(get_viewport()))
	var new_size := clampf(_target_size * factor, min_lim, max_lim)
	if is_equal_approx(new_size, _target_size):
		return
	if new_size <= MAX_ORTHO_SIZE:
		_is_overview_active = false
	_target_size = new_size
	_clamp_targets()
	if not _is_smooth_enabled():
		_apply_immediate()
	camera_zoom_changed.emit(_target_size)
	if persist_custom and not _scavenge_diorama_mode and not _syncing_from_settings and new_size <= MAX_ORTHO_SIZE:
		var sm := get_node_or_null("/root/SettingsManager")
		if sm != null:
			_syncing_from_settings = true
			sm.set_camera_distance(_target_size, true)
			_syncing_from_settings = false


func focus_world_x(world_x: float, optional_size: float = -1.0, immediate: bool = false) -> void:
	_push_prev_camera()
	_target_pan_x = world_x
	if optional_size > 0.0:
		_is_overview_active = optional_size > MAX_ORTHO_SIZE
		_target_size = clampf(optional_size, MIN_ORTHO_SIZE, OVERVIEW_MAX_ORTHO_SIZE)
	_clamp_targets()
	if immediate or not _is_smooth_enabled():
		_apply_immediate()


func focus_world_position(world_pos: Vector3, immediate: bool = false) -> void:
	# Focuses camera on a survivor/point WITHOUT ever changing the player's current zoom level
	_push_prev_camera()
	_target_pan_x = world_pos.x
	if _scavenge_diorama_mode:
		_target_pan_y = maxf(_base_center_y, world_pos.y + 1.45)
	else:
		_target_pan_y = world_pos.y + 0.85
	_clamp_targets()
	if immediate or not _is_smooth_enabled():
		_apply_immediate()


func view_entire_train(immediate: bool = false) -> void:
	# Frames ALL 8 railway units cleanly using live screen aspect ratio
	_push_prev_camera()
	_is_overview_active = true
	var aspect := 16.0 / 9.0
	var vp := get_viewport()
	if vp != null:
		var vs := vp.get_visible_rect().size
		if vs.y > 1.0:
			aspect = vs.x / vs.y
	var req_for_width := (_train_bounds.size.x + 4.0) / maxf(0.5, aspect)
	var req_for_height := _train_bounds.size.y + 3.0
	_target_size = clampf(maxf(req_for_width, req_for_height), MIN_ORTHO_SIZE, OVERVIEW_MAX_ORTHO_SIZE)
	_target_pan_x = _base_center_x
	_target_pan_y = _base_center_y
	_clamp_targets()
	if immediate or not _is_smooth_enabled():
		_apply_immediate()
	camera_zoom_changed.emit(_target_size)


func _on_camera_settings_changed() -> void:
	if _syncing_from_settings:
		return
	var sm := get_node_or_null("/root/SettingsManager")
	if sm == null:
		return
	apply_distance_immediately(float(sm.camera_distance), not bool(sm.camera_smooth_enabled))


func trigger_camera_shake(intensity_m: float = 0.065, duration_sec: float = 0.07) -> void:
	_shake_intensity = clampf(intensity_m, 0.0, 0.35)
	_shake_duration = maxf(0.02, duration_sec)
	_shake_timer = _shake_duration
	_shake_phase = 0.0


func get_current_pan_x() -> float:
	return _pan_x


func _process(delta: float) -> void:
	if _shake_timer > 0.0:
		_shake_timer = maxf(0.0, _shake_timer - delta)
		_shake_phase += delta * 92.0
	if not _is_smooth_enabled():
		_apply_immediate()
		return
	var w := clampf(1.0 - exp(-smoothing * delta), 0.0, 1.0)
	_pan_x = lerpf(_pan_x, _target_pan_x, w)
	_pan_y = lerpf(_pan_y, _target_pan_y, w)
	_ortho_size = lerpf(_ortho_size, _target_size, w)
	_update_camera_transform()


# Global _input() runs BEFORE Controls so touch releases/cancels are ALWAYS caught and never leak stale points!
func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if not st.pressed or st.canceled:
			_handle_global_touch_release(st)
		elif not input_enabled:
			_ui_touches[st.index] = true
			_set_gesture_state(GestureState.UI_INTERACTION)


func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled:
		return

	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed and not st.canceled:
			_handle_world_touch_press(st)
		return
	if event is InputEventScreenDrag:
		_handle_world_touch_drag(event as InputEventScreenDrag)
		return

	# Never process mouse events while any physical touch is active
	if not _world_touches.is_empty() or not _ui_touches.is_empty():
		return

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_mouse_dragging = true
				_mouse_start_pos = mb.position
				_mouse_moved = false
				if mb.double_click:
					_set_gesture_state(GestureState.DOUBLE_TAP)
					viewport_tapped.emit(mb.position, true)
					_mouse_dragging = false
					_set_gesture_state(GestureState.IDLE)
				else:
					_set_gesture_state(GestureState.TAP)
			else:
				if _mouse_dragging and not _mouse_moved and Time.get_ticks_msec() >= _gesture_block_until_ms:
					viewport_tapped.emit(mb.position, false)
				_mouse_dragging = false
				_mouse_moved = false
				_set_gesture_state(GestureState.IDLE)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			var sens := _get_pinch_sensitivity()
			zoom_by(clampf(1.0 - 0.10 * sens, 0.78, 0.96), true)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			var sens := _get_pinch_sensitivity()
			zoom_by(clampf(1.0 + 0.11 * sens, 1.04, 1.28), true)
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if mm.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if _mouse_dragging:
			if mm.position.distance_to(_mouse_start_pos) > TAP_MAX_MOVE_PX:
				_mouse_moved = true
				_set_gesture_state(GestureState.PAN)
			if _mouse_moved:
				_pan_from_screen_delta(mm.relative)


func notify_ui_touch_started(touch_index: int = 0) -> void:
	_ui_touches[touch_index] = true
	_world_touches.erase(touch_index)
	_set_gesture_state(GestureState.UI_INTERACTION)


func _handle_world_touch_press(ev: InputEventScreenTouch) -> void:
	_ui_touches.erase(ev.index)
	_world_touches[ev.index] = ev.position

	if _world_touches.size() == 1:
		_primary_touch_idx = ev.index
		_tap_start_pos = ev.position
		_tap_moved = false
		_had_pinch_this_sequence = false
		_prev_pinch_dist = 0.0
		_set_gesture_state(GestureState.TAP)
	elif _world_touches.size() >= 2:
		_tap_moved = true
		_had_pinch_this_sequence = true
		_gesture_block_until_ms = Time.get_ticks_msec() + GESTURE_COOLDOWN_MS
		_sync_pinch_baseline()
		_set_gesture_state(GestureState.PINCH)


func _handle_global_touch_release(ev: InputEventScreenTouch) -> void:
	var was_world := _world_touches.has(ev.index)
	var was_ui := _ui_touches.has(ev.index)
	_ui_touches.erase(ev.index)

	if not was_world:
		if was_ui and _ui_touches.is_empty() and _world_touches.is_empty():
			_set_gesture_state(GestureState.IDLE)
		return

	var now := Time.get_ticks_msec()
	var remaining_before_erase := _world_touches.size()

	# Emit Tap / Double Tap ONLY if this was a clean single-finger non-dragged release outside cooldown
	if input_enabled and not ev.canceled and remaining_before_erase == 1 and not _tap_moved and not _had_pinch_this_sequence and now >= _gesture_block_until_ms:
		if now - _last_tap_time_ms <= DOUBLE_TAP_MAX_MS and ev.position.distance_to(_last_tap_pos) <= DOUBLE_TAP_MAX_DIST:
			_set_gesture_state(GestureState.DOUBLE_TAP)
			viewport_tapped.emit(ev.position, true)
			_last_tap_time_ms = 0
		else:
			_last_tap_time_ms = now
			_last_tap_pos = ev.position
			_set_gesture_state(GestureState.TAP)
			viewport_tapped.emit(ev.position, false)
	elif _tap_moved or _had_pinch_this_sequence:
		_gesture_block_until_ms = now + GESTURE_COOLDOWN_MS

	_world_touches.erase(ev.index)

	# Reset gesture baselines whenever active touch count changes so transitions NEVER jump!
	if _world_touches.size() >= 2:
		_sync_pinch_baseline()
		_set_gesture_state(GestureState.PINCH)
	elif _world_touches.size() == 1:
		_prev_pinch_dist = 0.0
		_prev_pinch_mid = Vector2.ZERO
		var rem_key: int = int(_world_touches.keys()[0])
		_primary_touch_idx = rem_key
		_tap_start_pos = _world_touches[rem_key]
		# If coming down from a pinch, keep _tap_moved = true so lifting the last finger never fires a tap
		if _had_pinch_this_sequence:
			_tap_moved = true
		_set_gesture_state(GestureState.PAN if _tap_moved else GestureState.TAP)
	else:
		_primary_touch_idx = -1
		_prev_pinch_dist = 0.0
		_prev_pinch_mid = Vector2.ZERO
		_had_pinch_this_sequence = false
		_tap_moved = false
		_set_gesture_state(GestureState.IDLE)


func _handle_world_touch_drag(ev: InputEventScreenDrag) -> void:
	# CRITICAL GUARD: Ignore drag events whose touch press did NOT originate on the 3D world (e.g. started on UI)
	if not _world_touches.has(ev.index):
		return

	var prev_pos: Vector2 = _world_touches[ev.index]
	_world_touches[ev.index] = ev.position

	if _world_touches.size() == 1:
		# STRICT SINGLE-FINGER PAN: NEVER modifies _target_size or zoom!
		if _had_pinch_this_sequence:
			# Still cooling down after a 2->1 finger lift: allow smooth pan without zoom and without firing taps
			_set_gesture_state(GestureState.PAN)
			var delta_1 := ev.position - prev_pos
			if delta_1.length_squared() > 0.01:
				_pan_from_screen_delta(delta_1)
			return

		if not _tap_moved and ev.position.distance_to(_tap_start_pos) > TAP_MAX_MOVE_PX:
			_tap_moved = true
			_set_gesture_state(GestureState.PAN)
		if _tap_moved:
			var step_delta := ev.relative if ev.relative.length_squared() > 0.0001 else (ev.position - prev_pos)
			_pan_from_screen_delta(step_delta)

	elif _world_touches.size() >= 2:
		# INTENTIONAL TWO-FINGER PINCH ZOOM using actual Euclidean distance between the two active touches
		_tap_moved = true
		_had_pinch_this_sequence = true
		_gesture_block_until_ms = Time.get_ticks_msec() + GESTURE_COOLDOWN_MS
		_set_gesture_state(GestureState.PINCH)

		var keys := _world_touches.keys()
		var p0: Vector2 = _world_touches[keys[0]]
		var p1: Vector2 = _world_touches[keys[1]]
		var dist := p0.distance_to(p1)
		var mid := (p0 + p1) * 0.5

		if _prev_pinch_dist >= MIN_PINCH_DIST_PX and dist >= MIN_PINCH_DIST_PX:
			var raw_ratio := _prev_pinch_dist / dist  # < 1.0 when spreading apart (zoom in), > 1.0 when pinching inward (zoom out)
			var pinch_sens := _get_pinch_sensitivity()
			var adjusted := pow(raw_ratio, pinch_sens)
			zoom_by(clampf(adjusted, 0.88, 1.14), true)
			# Stable pinch midpoint panning
			var mid_delta := mid - _prev_pinch_mid
			if mid_delta.length_squared() > 0.01:
				_pan_from_screen_delta(mid_delta * 0.72)

		_prev_pinch_dist = dist
		_prev_pinch_mid = mid


func _sync_pinch_baseline() -> void:
	var keys := _world_touches.keys()
	if keys.size() < 2:
		_prev_pinch_dist = 0.0
		_prev_pinch_mid = Vector2.ZERO
		return
	var p0: Vector2 = _world_touches[keys[0]]
	var p1: Vector2 = _world_touches[keys[1]]
	_prev_pinch_dist = p0.distance_to(p1)
	_prev_pinch_mid = (p0 + p1) * 0.5


func _pan_from_screen_delta(screen_delta: Vector2) -> void:
	var vp := get_viewport()
	var vh := 720.0
	if vp != null:
		vh = maxf(240.0, vp.get_visible_rect().size.y)
	var pan_spd := _get_pan_speed()
	var units_per_px := (_target_size / vh) * pan_spd
	# Swipe left (-X) moves camera right (+X) so world moves left on screen; swipe up/down pans vertically
	_target_pan_x -= screen_delta.x * units_per_px * 1.12
	_target_pan_y += screen_delta.y * units_per_px * 1.00
	_clamp_targets()
	if not _is_smooth_enabled():
		_apply_immediate()


func _clamp_targets() -> void:
	if _scavenge_diorama_mode:
		var aspect := ScavengeCameraHelper.compute_viewport_aspect(get_viewport())
		var dc: Dictionary = ScavengeCameraHelper.compute_strict_pan_clamp(_diorama_backdrop_rect, _target_size, aspect)
		_target_size = float(dc["ortho_size"])
		_target_pan_x = clampf(_target_pan_x, float(dc["min_x"]), float(dc["max_x"]))
		_target_pan_y = clampf(_target_pan_y, float(dc["min_y"]), float(dc["max_y"]))
		return

	var max_lim := OVERVIEW_MAX_ORTHO_SIZE if _is_overview_active else MAX_ORTHO_SIZE
	_target_size = clampf(_target_size, MIN_ORTHO_SIZE, max_lim)
	var half_vis_w := get_visible_half_width(_target_size)
	var half_vis_h := _target_size * 0.5

	var margin_x := clampf(_target_size * 0.22, 1.5, 4.0)
	var world_min_x := _train_bounds.position.x - margin_x
	var world_max_x := _train_bounds.end.x + margin_x
	var span_half_x := (world_max_x - world_min_x) * 0.5
	var center_x := (world_min_x + world_max_x) * 0.5
	var allowed_pan_x := maxf(0.0, span_half_x - half_vis_w * 0.82)
	_target_pan_x = clampf(_target_pan_x, center_x - allowed_pan_x, center_x + allowed_pan_x)

	var min_y := maxf(1.55, _train_bounds.position.y + 1.15)
	var max_y := _train_bounds.end.y + clampf(half_vis_h * 0.14, 0.35, 1.85)
	_target_pan_y = clampf(_target_pan_y, min_y, max_y)


func is_overview_active() -> bool:
	return _is_overview_active or _ortho_size > MAX_ORTHO_SIZE + 1.0


func export_camera_state() -> Dictionary:
	return {"pan_x": _target_pan_x, "pan_y": _target_pan_y, "ortho_size": _target_size, "overview": _is_overview_active}


func import_camera_state(data: Dictionary) -> void:
	if data.is_empty():
		return
	_is_overview_active = bool(data.get("overview", false))
	_target_pan_x = float(data.get("pan_x", _default_focus_x))
	_target_pan_y = float(data.get("pan_y", _base_center_y))
	_target_size = clampf(float(data.get("ortho_size", DEFAULT_ORTHO_SIZE)), MIN_ORTHO_SIZE, OVERVIEW_MAX_ORTHO_SIZE if _is_overview_active else MAX_ORTHO_SIZE)
	_clamp_targets()
	_apply_immediate()


func get_visible_half_width(for_size: float = -1.0) -> float:
	var sz := _ortho_size if for_size <= 0.0 else for_size
	var aspect := 16.0 / 9.0
	var vp := get_viewport()
	if vp != null:
		var vs := vp.get_visible_rect().size
		if vs.y > 1.0:
			aspect = vs.x / vs.y
	return (sz * aspect) * 0.5


func _apply_immediate() -> void:
	_pan_x = _target_pan_x
	_pan_y = _target_pan_y
	_ortho_size = _target_size
	_update_camera_transform()


func _update_camera_transform() -> void:
	if camera == null:
		return
	camera.size = _ortho_size
	var sx := 0.0
	var sy := 0.0
	if _shake_timer > 0.0 and _shake_duration > 0.001:
		var env := _shake_timer / _shake_duration
		sx = sin(_shake_phase) * _shake_intensity * env
		sy = cos(_shake_phase * 1.37) * _shake_intensity * 0.65 * env
	var look_target := Vector3(_pan_x + sx, _pan_y + sy, 0.0)
	camera.position = Vector3(_pan_x + sx, _pan_y + sy + CAMERA_ELEVATION_OFFSET_Y, CAMERA_DEPTH_Z)
	camera.look_at_from_position(camera.position, look_target, Vector3.UP)


func _get_pan_speed() -> float:
	var sm := get_node_or_null("/root/SettingsManager")
	return float(sm.camera_pan_speed) if sm != null else 1.0


func _get_pinch_sensitivity() -> float:
	var sm := get_node_or_null("/root/SettingsManager")
	return float(sm.camera_pinch_sensitivity) if sm != null else 1.0


func _is_smooth_enabled() -> bool:
	var sm := get_node_or_null("/root/SettingsManager")
	return bool(sm.camera_smooth_enabled) if sm != null else true


func get_camera_state() -> Dictionary:
	return {
		"projection": camera.projection if camera else -1,
		"pan_x": _target_pan_x,
		"pan_y": _target_pan_y,
		"ortho_size": _target_size,
		"camera_pos": camera.position if camera else Vector3.ZERO,
		"gesture_state": gesture_state,
		"active_touches": _world_touches.size(),
	}


# Deterministic test helper feeding touch events through the real state machine
func process_test_touch_event(ev: InputEvent, consumed_by_ui: bool = false) -> void:
	_input(ev)
	if not consumed_by_ui:
		_unhandled_input(ev)
	elif ev is InputEventScreenTouch and (ev as InputEventScreenTouch).pressed:
		notify_ui_touch_started((ev as InputEventScreenTouch).index)
