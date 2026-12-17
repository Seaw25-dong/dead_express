extends Node

# Comprehensive persistent SettingsManager for DEAD EXPRESS V0.4.2.
# Organizes and genuinely applies: General, Language (default Vietnamese), Camera,
# Graphics (quality, render scale, MSAA, shadows, anisotropic, brightness, grain, weather),
# Audio (master, music, environment, sfx, voice), and Developer (perf overlay off by default).

signal settings_changed
signal perf_overlay_toggled(enabled: bool)
signal camera_settings_changed
signal audio_settings_changed
signal graphics_settings_changed

const SETTINGS_PATH := "user://dead_express_settings.json"
const SCHEMA_VERSION := 5

enum GraphicsQuality {
	LOW = 0,       # Performance preset
	MEDIUM = 1,    # Balanced preset (default for mobile)
	HIGH = 2,      # Quality preset
}

const CAM_DIST_MIN := 4.8
const CAM_DIST_MAX := 15.8
const CAM_PRESET_NEAR := 5.8
const CAM_PRESET_NORMAL := 9.4
const CAM_PRESET_FAR := 14.2

# General & Language
var language: String = "vi"  # Default: Vietnamese
var train_motion_enabled: bool = true
var train_speed_mps: float = 14.0
var show_character_name_tag: bool = true
var dialogue_duration_sec: float = 7.5
var dialogue_text_size: int = 13

# Developer (disabled by default)
var show_perf_overlay: bool = false

# Graphics (Balanced mobile preset default; 3D render scale never blurs native UI/text)
var graphics_quality: int = GraphicsQuality.MEDIUM
var render_resolution_scale: float = 0.85
var msaa_level: int = 0  # 0=Off, 1=2x, 2=4x
var shadow_quality: int = 1  # 0=Off, 1=Balanced (contact shadows), 2=High (directional shadow map)
var anisotropic_filtering: bool = true
var brightness: float = 1.06
var film_grain_enabled: bool = false
var rain_enabled: bool = true
var weather_quality: int = 1  # 0=Low, 1=Medium, 2=High
var fps_limit: int = 60       # 30 or 60 FPS cap (persisted)
var mesh_lod_bias: float = 0.50

# Audio (0.0 .. 1.0)
var audio_master: float = 0.85
var audio_music: float = 0.60
var audio_environment: float = 0.80
var audio_sfx: float = 0.85
var audio_voice: float = 0.80  # Reserved for future voice/dialogue audio

# Camera
var camera_distance: float = CAM_PRESET_NORMAL
var camera_preset: String = "normal"
var camera_pan_speed: float = 1.0
var camera_pinch_sensitivity: float = 1.0
var camera_smooth_enabled: bool = true

var _raw_persisted: Dictionary = {}


func _ready() -> void:
	show_perf_overlay = false
	load_settings()
	_apply_language()
	apply_graphics_settings()


func is_perf_overlay_available() -> bool:
	return OS.is_debug_build()


func is_perf_overlay_enabled() -> bool:
	return is_perf_overlay_available() and show_perf_overlay


func set_perf_overlay_enabled(enabled: bool) -> void:
	var effective := enabled and is_perf_overlay_available()
	if show_perf_overlay == effective:
		return
	show_perf_overlay = effective
	save_settings()
	perf_overlay_toggled.emit(show_perf_overlay)
	settings_changed.emit()


func set_language(locale: String) -> void:
	var norm := "en" if locale.to_lower().begins_with("en") else "vi"
	if language == norm:
		_apply_language()
		return
	language = norm
	_apply_language()
	save_settings()
	settings_changed.emit()


func _apply_language() -> void:
	var lm := get_node_or_null("/root/LocalizationManager")
	if lm != null:
		lm.set_language(language, true)
	else:
		TranslationServer.set_locale(language)


func set_graphics_quality(quality: int) -> void:
	var clamped := clampi(quality, GraphicsQuality.LOW, GraphicsQuality.HIGH)
	graphics_quality = clamped
	match clamped:
		GraphicsQuality.LOW:
			# Performance preset: reduced 3D render scale, no MSAA, no shadow map, low weather, aggressive LODs, no screen-copy post pass
			render_resolution_scale = 0.75
			msaa_level = 0
			shadow_quality = 0
			weather_quality = 0
			film_grain_enabled = false
			mesh_lod_bias = 0.30
		GraphicsQuality.MEDIUM:
			# Balanced preset (preferred mobile default): crisp 85% 3D + 100% native UI, balanced lighting & LODs
			render_resolution_scale = 0.85
			msaa_level = 0
			shadow_quality = 1
			weather_quality = 1
			film_grain_enabled = false
			mesh_lod_bias = 0.50
		GraphicsQuality.HIGH:
			# Quality preset: 100% 3D resolution, 2x MSAA, directional shadows, high weather & full visual detail
			render_resolution_scale = 1.0
			msaa_level = 1
			shadow_quality = 2
			weather_quality = 2
			film_grain_enabled = true
			mesh_lod_bias = 0.85
	apply_graphics_settings()
	save_settings()
	graphics_settings_changed.emit()
	settings_changed.emit()


func set_fps_limit(limit: int) -> void:
	fps_limit = 30 if limit <= 35 else 60
	apply_graphics_settings()
	save_settings()
	graphics_settings_changed.emit()
	settings_changed.emit()


func get_graphics_preset_name() -> String:
	match graphics_quality:
		GraphicsQuality.LOW:
			return "Performance"
		GraphicsQuality.HIGH:
			return "Quality"
		_:
			return "Balanced"


func set_render_resolution_scale(scale_v: float) -> void:
	render_resolution_scale = clampf(scale_v, 0.70, 1.0)
	apply_graphics_settings()
	save_settings()
	graphics_settings_changed.emit()
	settings_changed.emit()


func set_msaa_level(level: int) -> void:
	msaa_level = clampi(level, 0, 2)
	apply_graphics_settings()
	save_settings()
	graphics_settings_changed.emit()
	settings_changed.emit()


func set_shadow_quality(level: int) -> void:
	shadow_quality = clampi(level, 0, 2)
	save_settings()
	graphics_settings_changed.emit()
	settings_changed.emit()


func set_anisotropic_filtering(enabled: bool) -> void:
	anisotropic_filtering = enabled
	save_settings()
	graphics_settings_changed.emit()
	settings_changed.emit()


func set_brightness(val: float) -> void:
	brightness = clampf(val, 0.75, 1.40)
	save_settings()
	graphics_settings_changed.emit()
	settings_changed.emit()


func set_weather_quality(level: int) -> void:
	weather_quality = clampi(level, 0, 2)
	save_settings()
	graphics_settings_changed.emit()
	settings_changed.emit()


func set_train_motion_enabled(enabled: bool) -> void:
	train_motion_enabled = enabled
	save_settings()
	settings_changed.emit()


func set_film_grain_enabled(enabled: bool) -> void:
	film_grain_enabled = enabled
	save_settings()
	graphics_settings_changed.emit()
	settings_changed.emit()


func set_rain_enabled(enabled: bool) -> void:
	rain_enabled = enabled
	save_settings()
	graphics_settings_changed.emit()
	settings_changed.emit()


func set_character_name_tag_enabled(enabled: bool) -> void:
	show_character_name_tag = enabled
	save_settings()
	settings_changed.emit()


func set_dialogue_duration(sec: float) -> void:
	dialogue_duration_sec = clampf(sec, 4.0, 14.0)
	save_settings()
	settings_changed.emit()


func set_dialogue_text_size(px: int) -> void:
	dialogue_text_size = clampi(px, 11, 18)
	save_settings()
	settings_changed.emit()


func set_audio_volume(channel: String, value: float) -> void:
	var v := clampf(value, 0.0, 1.0)
	match channel:
		"master": audio_master = v
		"music": audio_music = v
		"environment": audio_environment = v
		"sfx": audio_sfx = v
		"voice": audio_voice = v
	save_settings()
	audio_settings_changed.emit()
	settings_changed.emit()


func set_camera_distance(dist: float, mark_custom: bool = true) -> void:
	var clamped := clampf(dist, CAM_DIST_MIN, CAM_DIST_MAX)
	var new_preset := camera_preset
	if mark_custom:
		if absf(clamped - CAM_PRESET_NEAR) < 0.08:
			new_preset = "near"
		elif absf(clamped - CAM_PRESET_NORMAL) < 0.08:
			new_preset = "normal"
		elif absf(clamped - CAM_PRESET_FAR) < 0.08:
			new_preset = "far"
		else:
			new_preset = "custom"
	if is_equal_approx(camera_distance, clamped) and camera_preset == new_preset:
		return
	camera_distance = clamped
	camera_preset = new_preset
	save_settings()
	camera_settings_changed.emit()
	settings_changed.emit()


func set_camera_preset(preset: String) -> void:
	var key := preset.to_lower()
	match key:
		"near":
			camera_preset = "near"
			camera_distance = CAM_PRESET_NEAR
		"normal":
			camera_preset = "normal"
			camera_distance = CAM_PRESET_NORMAL
		"far":
			camera_preset = "far"
			camera_distance = CAM_PRESET_FAR
		_:
			camera_preset = "custom"
	save_settings()
	camera_settings_changed.emit()
	settings_changed.emit()


func set_camera_pan_speed(speed: float) -> void:
	camera_pan_speed = clampf(speed, 0.4, 2.5)
	save_settings()
	camera_settings_changed.emit()
	settings_changed.emit()


func set_camera_pinch_sensitivity(sens: float) -> void:
	camera_pinch_sensitivity = clampf(sens, 0.4, 2.5)
	save_settings()
	camera_settings_changed.emit()
	settings_changed.emit()


func set_camera_smooth_enabled(enabled: bool) -> void:
	camera_smooth_enabled = enabled
	save_settings()
	camera_settings_changed.emit()
	settings_changed.emit()


func reset_camera_settings_to_default() -> void:
	camera_distance = CAM_PRESET_NORMAL
	camera_preset = "normal"
	camera_pan_speed = 1.0
	camera_pinch_sensitivity = 1.0
	camera_smooth_enabled = true
	save_settings()
	camera_settings_changed.emit()
	settings_changed.emit()


func apply_graphics_settings() -> void:
	var vp := get_viewport()
	Engine.max_fps = 30 if fps_limit <= 35 else 60
	if vp != null:
		# scaling_3d_scale scales ONLY 3D rendering while keeping all 2D HUD/UI/text rendered at crisp native resolution!
		vp.scaling_3d_scale = render_resolution_scale
		vp.mesh_lod_threshold = 5.0 if graphics_quality == GraphicsQuality.LOW else (1.6 if graphics_quality == GraphicsQuality.HIGH else 3.2)
		match msaa_level:
			0: vp.msaa_3d = Viewport.MSAA_DISABLED
			1: vp.msaa_3d = Viewport.MSAA_2X
			_: vp.msaa_3d = Viewport.MSAA_4X


func load_settings() -> void:
	if not FileAccess.file_exists(SETTINGS_PATH):
		save_settings()
		return
	var file := FileAccess.open(SETTINGS_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	_raw_persisted = parsed.duplicate(true)

	if _raw_persisted.has("language"):
		var lang := str(_raw_persisted["language"])
		language = "en" if lang.begins_with("en") else "vi"
	else:
		language = "vi"

	var prev_schema := int(_raw_persisted.get("schema_version", 3))
	# V0.8.6 Screen D: Keep DEV PERF hidden by default on startup so the stormy sky & pine forest stay completely clean
	show_perf_overlay = false
	graphics_quality = clampi(int(_raw_persisted.get("graphics_quality", GraphicsQuality.MEDIUM)), 0, 2)
	if prev_schema < SCHEMA_VERSION:
		# Migrate pre-V0.5.3.1 settings smoothly onto optimized Balanced mobile defaults
		fps_limit = 60
		match graphics_quality:
			GraphicsQuality.LOW:
				render_resolution_scale = 0.75; msaa_level = 0; shadow_quality = 0; weather_quality = 0; film_grain_enabled = false; mesh_lod_bias = 0.30
			GraphicsQuality.HIGH:
				render_resolution_scale = 1.0; msaa_level = 1; shadow_quality = 2; weather_quality = 2; film_grain_enabled = true; mesh_lod_bias = 0.85
			_:
				render_resolution_scale = 0.85; msaa_level = 0; shadow_quality = 1; weather_quality = 1; film_grain_enabled = false; mesh_lod_bias = 0.50
	else:
		render_resolution_scale = clampf(float(_raw_persisted.get("render_resolution_scale", 0.85)), 0.70, 1.0)
		msaa_level = clampi(int(_raw_persisted.get("msaa_level", 0)), 0, 2)
		shadow_quality = clampi(int(_raw_persisted.get("shadow_quality", 1)), 0, 2)
		weather_quality = clampi(int(_raw_persisted.get("weather_quality", 1)), 0, 2)
		film_grain_enabled = bool(_raw_persisted.get("film_grain_enabled", false))
		fps_limit = 30 if int(_raw_persisted.get("fps_limit", 60)) <= 35 else 60
		mesh_lod_bias = clampf(float(_raw_persisted.get("mesh_lod_bias", 0.50)), 0.20, 1.0)
	anisotropic_filtering = bool(_raw_persisted.get("anisotropic_filtering", true))
	brightness = clampf(float(_raw_persisted.get("brightness", 1.06)), 0.75, 1.40)

	train_motion_enabled = bool(_raw_persisted.get("train_motion_enabled", true))
	train_speed_mps = clampf(float(_raw_persisted.get("train_speed_mps", 14.0)), 0.0, 35.0)
	rain_enabled = bool(_raw_persisted.get("rain_enabled", true))
	show_character_name_tag = bool(_raw_persisted.get("show_character_name_tag", true))
	dialogue_duration_sec = clampf(float(_raw_persisted.get("dialogue_duration_sec", 7.5)), 4.0, 14.0)
	dialogue_text_size = clampi(int(_raw_persisted.get("dialogue_text_size", 13)), 11, 18)

	audio_master = clampf(float(_raw_persisted.get("audio_master", 0.85)), 0.0, 1.0)
	audio_music = clampf(float(_raw_persisted.get("audio_music", 0.60)), 0.0, 1.0)
	audio_environment = clampf(float(_raw_persisted.get("audio_environment", 0.80)), 0.0, 1.0)
	audio_sfx = clampf(float(_raw_persisted.get("audio_sfx", 0.85)), 0.0, 1.0)
	audio_voice = clampf(float(_raw_persisted.get("audio_voice", 0.80)), 0.0, 1.0)

	camera_distance = clampf(float(_raw_persisted.get("camera_distance", CAM_PRESET_NORMAL)), CAM_DIST_MIN, CAM_DIST_MAX)
	camera_preset = str(_raw_persisted.get("camera_preset", "normal"))
	camera_pan_speed = clampf(float(_raw_persisted.get("camera_pan_speed", 1.0)), 0.4, 2.5)
	camera_pinch_sensitivity = clampf(float(_raw_persisted.get("camera_pinch_sensitivity", 1.0)), 0.4, 2.5)
	camera_smooth_enabled = bool(_raw_persisted.get("camera_smooth_enabled", true))


func save_settings() -> void:
	var data: Dictionary = _raw_persisted.duplicate(true)
	data["schema_version"] = SCHEMA_VERSION
	data["app_version"] = str(ProjectSettings.get_setting("application/config/version", "0.5.3.1"))
	data["language"] = language
	data["show_perf_overlay"] = show_perf_overlay
	data["graphics_quality"] = graphics_quality
	data["render_resolution_scale"] = render_resolution_scale
	data["msaa_level"] = msaa_level
	data["shadow_quality"] = shadow_quality
	data["anisotropic_filtering"] = anisotropic_filtering
	data["brightness"] = brightness
	data["weather_quality"] = weather_quality
	data["fps_limit"] = fps_limit
	data["mesh_lod_bias"] = mesh_lod_bias
	data["train_motion_enabled"] = train_motion_enabled
	data["train_speed_mps"] = train_speed_mps
	data["film_grain_enabled"] = film_grain_enabled
	data["rain_enabled"] = rain_enabled
	data["show_character_name_tag"] = show_character_name_tag
	data["dialogue_duration_sec"] = dialogue_duration_sec
	data["dialogue_text_size"] = dialogue_text_size
	data["audio_master"] = audio_master
	data["audio_music"] = audio_music
	data["audio_environment"] = audio_environment
	data["audio_sfx"] = audio_sfx
	data["audio_voice"] = audio_voice
	data["camera_distance"] = camera_distance
	data["camera_preset"] = camera_preset
	data["camera_pan_speed"] = camera_pan_speed
	data["camera_pinch_sensitivity"] = camera_pinch_sensitivity
	data["camera_smooth_enabled"] = camera_smooth_enabled
	_raw_persisted = data

	var file := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify(data, "  "))
	file.close()
