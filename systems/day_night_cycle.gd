extends Node

signal time_updated(day: int, hour: float, phase: String)
signal day_changed(new_day: int)

const START_DAY := 1
const START_HOUR := 6.5  # 06:30 AM
const MORNING_HOUR := 6.5
const TARGET_SURVIVAL_DAYS := 100
# 1 real second = 2 in-game minutes at 1x speed (12 min real-time per full 24h day)
const GAME_HOURS_PER_REAL_SECOND := 1.0 / 30.0

var current_day: int = START_DAY
var current_hour: float = START_HOUR
var time_scale: float = 1.0
var paused: bool = false
var endless_mode: bool = false

var _last_emitted_minute: int = -1


func _max_day_cap() -> int:
	return 9999 if endless_mode else TARGET_SURVIVAL_DAYS


func get_absolute_hours() -> float:
	return float(current_day - 1) * 24.0 + current_hour


func is_after_midnight_pre_dawn() -> bool:
	return current_hour < MORNING_HOUR


func get_overnight_target_day() -> int:
	# Authoritative overnight calendar rule (DE-01 fix):
	# - Before midnight (hour >= 06:30, e.g., Day 1 21:00..23:59): resting overnight advances
	#   to the upcoming morning -> Day (current_day + 1) at 06:30.
	# - Shortly after midnight before dawn (00:00 <= hour < 06:30, e.g., Day 2 00:01):
	#   calendar midnight already incremented current_day to Day 2, so resting overnight
	#   completes THAT night into Day 2 at 06:30 — NEVER skipping ahead to Day 3!
	if current_hour < MORNING_HOUR:
		return clampi(current_day, 1, _max_day_cap())
	return mini(current_day + 1, _max_day_cap())


func get_overnight_duration_hours() -> float:
	if current_hour < MORNING_HOUR:
		return maxf(0.5, MORNING_HOUR - current_hour)
	return maxf(0.5, (24.0 - current_hour) + MORNING_HOUR)


func advance_to_next_morning(emit_day_signal: bool = false) -> int:
	var prev_day := current_day
	var target_day := get_overnight_target_day()
	current_day = clampi(target_day, 1, _max_day_cap())
	current_hour = MORNING_HOUR
	_last_emitted_minute = -1
	if emit_day_signal and current_day > prev_day:
		day_changed.emit(current_day)
	_emit_if_changed(true)
	return current_day


func reset_to_start() -> void:
	current_day = START_DAY
	current_hour = START_HOUR
	time_scale = 1.0
	paused = false
	endless_mode = false
	_last_emitted_minute = -1
	_emit_if_changed(true)


func set_time_state(day: int, hour: float) -> void:
	current_day = clampi(day, 1, _max_day_cap())
	current_hour = fposmod(hour, 24.0)
	_emit_if_changed(true)


func advance(delta: float) -> void:
	if paused or time_scale <= 0.0:
		return
	current_hour += delta * GAME_HOURS_PER_REAL_SECOND * time_scale
	while current_hour >= 24.0:
		current_hour -= 24.0
		current_day = mini(current_day + 1, _max_day_cap())
		day_changed.emit(current_day)
	_emit_if_changed(false)


func _emit_if_changed(force: bool) -> void:
	var total_minutes := int(floor(current_hour * 60.0))
	if force or total_minutes != _last_emitted_minute:
		_last_emitted_minute = total_minutes
		time_updated.emit(current_day, current_hour, get_phase_name())


func get_formatted_day() -> String:
	return "DAY %02d / %d" % [current_day, TARGET_SURVIVAL_DAYS]


func get_formatted_clock() -> String:
	var total_min := int(floor(current_hour * 60.0)) % 1440
	var h24 := total_min / 60
	var m := total_min % 60
	# Use clean 24-hour time formatting in Vietnamese (07:00, 13:45, 22:30) and 12-hour in English
	if TranslationServer.get_locale().begins_with("vi"):
		return "%02d:%02d" % [h24, m]
	var suffix := "AM" if h24 < 12 else "PM"
	var h12 := h24 % 12
	if h12 == 0:
		h12 = 12
	return "%02d:%02d %s" % [h12, m, suffix]


func get_phase_name() -> String:
	if current_hour >= 5.5 and current_hour < 8.0:
		return "Dawn"
	elif current_hour >= 8.0 and current_hour < 16.5:
		return "Overcast Day"
	elif current_hour >= 16.5 and current_hour < 19.5:
		return "Dusk"
	return "Night"


func get_lighting_state() -> Dictionary:
	# Smooth 24-hour realistic post-apocalyptic overcast/rainy palette
	# Keyframes: 0:00 Night, 6:30 Dawn, 12:30 Overcast Noon, 18:00 Dusk, 21:00 Night
	var h := current_hour
	var sky_top: Color
	var sky_horizon: Color
	var fog_col: Color
	var sun_col: Color
	var sun_energy: float
	var ambient_energy: float
	var interior_lamp_scale: float
	var sun_pitch_deg: float

	if h < 5.5:
		# Atmospheric blue-gray overcast night: readable train silhouettes, tracks, and scenery (never pitch black!)
		var t := h / 5.5
		sky_top = Color(0.055, 0.075, 0.115)
		sky_horizon = Color(0.115, 0.145, 0.195).lerp(Color(0.145, 0.17, 0.215), t)
		fog_col = Color(0.095, 0.120, 0.160)
		sun_col = Color(0.60, 0.72, 0.90)
		sun_energy = 0.48
		ambient_energy = 0.48
		interior_lamp_scale = 1.38
		sun_pitch_deg = -32.0
	elif h < 8.5:
		# 06:30 AM somber cold misty dawn (+20% interior ambient readability while preserving mood)
		var t := (h - 5.5) / 3.0
		sky_top = Color(0.08, 0.105, 0.145).lerp(Color(0.16, 0.195, 0.235), t)
		sky_horizon = Color(0.24, 0.26, 0.285).lerp(Color(0.34, 0.355, 0.37), t)
		fog_col = Color(0.19, 0.21, 0.235).lerp(Color(0.27, 0.285, 0.30), t)
		sun_col = Color(0.82, 0.80, 0.76).lerp(Color(0.88, 0.90, 0.92), t)
		sun_energy = lerpf(0.70, 1.18, t)
		ambient_energy = lerpf(0.52, 0.68, t)
		interior_lamp_scale = lerpf(1.30, 1.02, t)
		sun_pitch_deg = lerpf(-16.0, -34.0, t)
	elif h < 16.5:
		# Bleak overcast rainy day — interior lamps remain independently active for deep interior clarity
		var mid := 1.0 - absf((h - 12.5) / 4.0)
		sky_top = Color(0.13, 0.155, 0.19).lerp(Color(0.16, 0.19, 0.225), mid)
		sky_horizon = Color(0.26, 0.275, 0.29).lerp(Color(0.31, 0.325, 0.34), mid)
		fog_col = Color(0.22, 0.235, 0.25)
		sun_col = Color(0.84, 0.87, 0.90)
		sun_energy = lerpf(1.04, 1.24, mid)
		ambient_energy = lerpf(0.60, 0.70, mid)
		interior_lamp_scale = lerpf(1.04, 0.95, mid)
		sun_pitch_deg = lerpf(-34.0, -48.0, mid)
	elif h < 20.0:
		# Somber dusk smoothly transitioning into readable blue-gray moonlight
		var t := (h - 16.5) / 3.5
		sky_top = Color(0.125, 0.145, 0.18).lerp(Color(0.055, 0.075, 0.115), t)
		sky_horizon = Color(0.27, 0.20, 0.17).lerp(Color(0.115, 0.145, 0.195), t)
		fog_col = Color(0.20, 0.17, 0.16).lerp(Color(0.095, 0.120, 0.160), t)
		sun_col = Color(0.88, 0.68, 0.54).lerp(Color(0.60, 0.72, 0.90), t)
		sun_energy = lerpf(0.92, 0.48, t)
		ambient_energy = lerpf(0.56, 0.48, t)
		interior_lamp_scale = lerpf(1.08, 1.38, t)
		sun_pitch_deg = lerpf(-22.0, -28.0, t)
	else:
		sky_top = Color(0.055, 0.075, 0.115)
		sky_horizon = Color(0.115, 0.145, 0.195)
		fog_col = Color(0.095, 0.120, 0.160)
		sun_col = Color(0.60, 0.72, 0.90)
		sun_energy = 0.48
		ambient_energy = 0.48
		interior_lamp_scale = 1.38
		sun_pitch_deg = -32.0

	return {
		"sky_top": sky_top,
		"sky_horizon": sky_horizon,
		"fog_color": fog_col,
		"sun_color": sun_col,
		"sun_energy": sun_energy,
		"ambient_energy": ambient_energy,
		"interior_lamp_scale": interior_lamp_scale,
		"sun_pitch_deg": sun_pitch_deg,
		"phase": get_phase_name(),
	}
