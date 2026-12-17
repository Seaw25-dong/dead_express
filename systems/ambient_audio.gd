extends Node

# Complete Multi-Bus Procedural Audio Engine for DEAD EXPRESS V0.5.2 (100% Offline, Original PCM Synthesis).
# AudioServer Bus Topology:
#   Master
#     ├── Music            (somber restrained survival pad)
#     ├── Ambience         (rain on steel roof, wind, storm, forest/industrial/station/night atmosphere)
#     ├── CharacterFoley   (animation-synced surface-aware footsteps: wood, metal_loco, stairs_metal, gangway_plate)
#     ├── InteractionSFX   (bed fabric, sofa creak, cook sizzle, eat, drink, storage, medical, wrench repair, refuel, breaker, throttle)
#     ├── Locomotive       (ignition, startup, smooth idle/economy/normal/fast/max diesel, rail clacks, brakes, emergency hiss, fault, shutdown)
#     ├── Radio            (power on, static, signal lock, incoming transmission, warning, decision confirm, completion)
#     └── UI               (restrained tactile paper/switch select, open, close, confirm, cancel, consume, objective, warning)
#
# All transient samples are pre-synthesized into cached 16-bit mono AudioStreamWAV buffers at startup
# using filtered noise, physical resonance decay, and impulse envelopes (zero raw sine beeps, zero GC stutter).
# Voice-pooled AudioStreamPlayers prevent stacking and allow clean cancellation on interrupt/load/away.

const SAMPLE_RATE := 22050
const BUS_NAMES := ["Music", "Ambience", "CharacterFoley", "InteractionSFX", "Locomotive", "Radio", "UI"]

# Live state parameters synchronized from gameplay systems
var rain_intensity: float = 0.7
var storm_intensity: float = 0.0
var is_night: bool = false
var biome_id: String = "dead_forest"
var train_speed_mps: float = 0.0
var target_speed_mps: float = 0.0
var throttle_notch: int = 0
var engine_running: bool = false
var engine_condition: float = 100.0
var simulation_paused: bool = false
var muted: bool = false

# Player-facing mixer volumes (synced from SettingsManager)
var master_vol: float = 0.85
var music_vol: float = 0.60
var env_vol: float = 0.80
var sfx_vol: float = 0.85
var voice_vol: float = 0.80

# Continuous streaming layers on separate buses
var _amb_player: AudioStreamPlayer
var _amb_pb: AudioStreamGeneratorPlayback
var _loco_player: AudioStreamPlayer
var _loco_pb: AudioStreamGeneratorPlayback
var _music_player: AudioStreamPlayer
var _music_pb: AudioStreamGeneratorPlayback

# Pooled one-shot / action AudioStreamPlayers
var _foley_pool: Array[AudioStreamPlayer] = []
var _action_pool: Array[AudioStreamPlayer] = []
var _loco_sfx_pool: Array[AudioStreamPlayer] = []
var _radio_pool: Array[AudioStreamPlayer] = []
var _ui_pool: Array[AudioStreamPlayer] = []

# Pre-baked WAV bank: key -> Array[AudioStreamWAV]
var _wav_bank: Dictionary = {}
var _last_ui_ms: int = 0
var _last_action_ms: int = 0
var _rng := RandomNumberGenerator.new()

# Continuous synth oscillators / filters
var _lp_rain: float = 0.0
var _lp_wind: float = 0.0
var _wind_lfo: float = 0.0
var _clack_phase: float = 0.0
var _eng_phase: float = 0.0
var _eng_harm: float = 0.0
var _eng_sub: float = 0.0
var _eng_level: float = 0.0
var _drone_p1: float = 0.0
var _drone_p2: float = 0.0
var _drone_p3: float = 0.0
var _drone_lfo: float = 0.0

# Diagnostic counters for deterministic automated testing
var debug_event_counts: Dictionary = {}


func _ready() -> void:
	_rng.seed = 5022026
	_setup_audio_buses()
	_build_wav_bank()
	_setup_players()

	var sm := get_node_or_null("/root/SettingsManager")
	if sm != null:
		sm.audio_settings_changed.connect(_sync_volumes)
		_sync_volumes()


func _exit_tree() -> void:
	stop_all_transient_audio()
	_amb_pb = null
	_loco_pb = null
	_music_pb = null
	for p in [_amb_player, _loco_player, _music_player]:
		if p != null:
			p.stop()
			p.stream = null


func _setup_audio_buses() -> void:
	for bname in BUS_NAMES:
		if AudioServer.get_bus_index(bname) == -1:
			var idx := AudioServer.bus_count
			AudioServer.add_bus(idx)
			AudioServer.set_bus_name(idx, bname)
			AudioServer.set_bus_send(idx, "Master")


func _setup_players() -> void:
	_amb_player = _make_gen_player("AmbienceGen", "Ambience", -10.0)
	_amb_pb = _amb_player.get_stream_playback() as AudioStreamGeneratorPlayback

	_loco_player = _make_gen_player("LocomotiveGen", "Locomotive", -9.0)
	_loco_pb = _loco_player.get_stream_playback() as AudioStreamGeneratorPlayback

	_music_player = _make_gen_player("MusicGen", "Music", -14.0)
	_music_pb = _music_player.get_stream_playback() as AudioStreamGeneratorPlayback

	for i in range(4): _foley_pool.append(_make_sfx_player("Foley_%d" % i, "CharacterFoley"))
	for i in range(4): _action_pool.append(_make_sfx_player("Action_%d" % i, "InteractionSFX"))
	for i in range(3): _loco_sfx_pool.append(_make_sfx_player("LocoSFX_%d" % i, "Locomotive"))
	for i in range(3): _radio_pool.append(_make_sfx_player("RadioSFX_%d" % i, "Radio"))
	for i in range(3): _ui_pool.append(_make_sfx_player("UISFX_%d" % i, "UI"))


func _make_gen_player(pname: String, bus_name: String, vol_db: float) -> AudioStreamPlayer:
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = float(SAMPLE_RATE)
	gen.buffer_length = 0.14
	var p := AudioStreamPlayer.new()
	p.name = pname
	p.bus = bus_name
	p.stream = gen
	p.volume_db = vol_db
	add_child(p)
	p.play()
	return p


func _make_sfx_player(pname: String, bus_name: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.name = pname
	p.bus = bus_name
	add_child(p)
	return p


func _sync_volumes() -> void:
	var sm := get_node_or_null("/root/SettingsManager")
	if sm == null:
		return
	master_vol = clampf(float(sm.audio_master), 0.0, 1.0)
	music_vol = clampf(float(sm.audio_music), 0.0, 1.0)
	env_vol = clampf(float(sm.audio_environment), 0.0, 1.0)
	sfx_vol = clampf(float(sm.audio_sfx), 0.0, 1.0)
	voice_vol = clampf(float(sm.audio_voice), 0.0, 1.0)
	_apply_bus_volumes()


func _apply_bus_volumes() -> void:
	_set_bus_linear("Master", 0.0 if muted else master_vol)
	_set_bus_linear("Music", music_vol)
	_set_bus_linear("Ambience", env_vol)
	_set_bus_linear("Locomotive", clampf(env_vol * 0.72 + sfx_vol * 0.28, 0.0, 1.0))
	_set_bus_linear("CharacterFoley", sfx_vol)
	_set_bus_linear("InteractionSFX", sfx_vol)
	_set_bus_linear("Radio", sfx_vol)
	_set_bus_linear("UI", sfx_vol * 0.85)


func _set_bus_linear(bus_name: String, linear: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return
	var is_silent := linear <= 0.005
	AudioServer.set_bus_mute(idx, is_silent)
	if not is_silent:
		AudioServer.set_bus_volume_db(idx, linear_to_db(linear))


func get_bus_status() -> Dictionary:
	var res := {}
	for b in ["Master"] + BUS_NAMES:
		var idx := AudioServer.get_bus_index(b)
		res[b] = {
			"exists": idx >= 0,
			"muted": AudioServer.is_bus_mute(idx) if idx >= 0 else true,
			"volume_db": AudioServer.get_bus_volume_db(idx) if idx >= 0 else -80.0,
		}
	return res


func stop_all_transient_audio() -> void:
	for pool in [_foley_pool, _action_pool, _radio_pool]:
		for p in pool:
			if p != null and p.playing:
				p.stop()


func stop_action_audio() -> void:
	for p in _action_pool:
		if p != null and p.playing:
			p.stop()


func _bump_stat(key: String) -> void:
	debug_event_counts[key] = int(debug_event_counts.get(key, 0)) + 1


# =============================================================================
# PUBLIC GAMEPLAY AUDIO TRIGGERS
# =============================================================================

func play_footstep(surface: String, is_running: bool = false, _foot_side: String = "L") -> void:
	if muted or simulation_paused or master_vol <= 0.01 or sfx_vol <= 0.01:
		return
	var key := "foot_" + surface
	if not _wav_bank.has(key):
		key = "foot_wood_living"
	var db := -8.5 if is_running else -12.5
	var pitch := _rng.randf_range(0.92, 1.09) * (1.06 if is_running else 1.0)
	_play_from_pool(_foley_pool, key, db, pitch)
	_bump_stat(key)


func play_action_phase(action_anim: String, phase: String) -> void:
	if phase == "cancel":
		stop_action_audio()
		_bump_stat("action_cancel")
		return
	if muted or master_vol <= 0.01 or sfx_vol <= 0.01:
		return
	var now := Time.get_ticks_msec()
	if phase == "loop" and now - _last_action_ms < 450:
		return
	_last_action_ms = now
	var key := "act_" + action_anim
	match action_anim:
		"sleep", "lie_down", "get_up": key = "act_fabric"
		"seated_idle", "sit", "sit_down", "stand_up": key = "act_sofa"
		"cook": key = "act_cook"
		"eat": key = "act_eat"
		"drink": key = "act_drink"
		"storage_reach": key = "act_storage"
		"medical_treat": key = "act_medical"
		"radio":
			play_radio_event("power_on" if phase == "enter" else ("complete" if phase == "complete" else "static"))
			return
		"repair": key = "act_repair"
		"refuel": key = "act_refuel"
		"electrical_check": key = "act_electrical"
		"loco_operate": key = "act_loco_lever"
		_: key = "act_storage"
	var db := -9.5 if phase == "enter" else (-11.0 if phase == "loop" else -8.0)
	_play_from_pool(_action_pool, key, db, _rng.randf_range(0.95, 1.06))
	_bump_stat(key)


func play_loco_event(ev_name: String) -> void:
	if muted or master_vol <= 0.01:
		return
	var key := "loco_" + ev_name
	if not _wav_bank.has(key):
		return
	var db := -6.0 if ev_name == "emergency_brake" or ev_name == "fault" else -8.5
	_play_from_pool(_loco_sfx_pool, key, db, _rng.randf_range(0.97, 1.03))
	_bump_stat(key)


func play_radio_event(ev_name: String) -> void:
	if muted or master_vol <= 0.01 or sfx_vol <= 0.01:
		return
	var key := "rad_" + ev_name
	if not _wav_bank.has(key):
		key = "rad_static"
	var db := -9.0 if ev_name == "incoming" or ev_name == "warning" else -11.5
	_play_from_pool(_radio_pool, key, db, _rng.randf_range(0.98, 1.03))
	_bump_stat(key)


func play_ui_sfx(ev_name: String) -> void:
	if muted or master_vol <= 0.01 or sfx_vol <= 0.01:
		return
	var now := Time.get_ticks_msec()
	if now - _last_ui_ms < 65:
		return
	_last_ui_ms = now
	var key := "ui_" + ev_name
	if not _wav_bank.has(key):
		key = "ui_select"
	_play_from_pool(_ui_pool, key, -13.0, _rng.randf_range(0.97, 1.03))
	_bump_stat(key)


# Legacy compatibility wrapper for existing callers
func play_sfx(sfx_name: String) -> void:
	match sfx_name:
		"footstep": play_footstep("wood_living", false)
		"stair_step": play_footstep("stairs_metal", false)
		"door": _play_from_pool(_foley_pool, "act_door", -9.0, _rng.randf_range(0.96, 1.04)); _bump_stat("act_door")
		"hurt":
			_play_from_pool(_action_pool, "act_door", -6.2, _rng.randf_range(0.70, 0.82))
			_bump_stat("hurt")
		"radio": play_radio_event("static")
		"repair": play_action_phase("repair", "loop")
		"cook": play_action_phase("cook", "loop")
		_: play_ui_sfx("select")


func _play_from_pool(pool: Array[AudioStreamPlayer], bank_key: String, vol_db: float, pitch: float) -> void:
	if not _wav_bank.has(bank_key):
		return
	var list: Array = _wav_bank[bank_key]
	if list.is_empty():
		return
	var stream: AudioStreamWAV = list[_rng.randi() % list.size()]
	var chosen: AudioStreamPlayer = null
	for p in pool:
		if not p.playing:
			chosen = p
			break
	if chosen == null:
		chosen = pool[0]
	chosen.stream = stream
	chosen.volume_db = vol_db
	chosen.pitch_scale = pitch
	chosen.play()


# =============================================================================
# CONTINUOUS REAL-TIME AMBIENCE, LOCOMOTIVE & MUSIC STREAMING
# =============================================================================

func _process(delta: float) -> void:
	if muted or master_vol <= 0.005:
		return
	var target_eng_lvl := 0.0
	if engine_running:
		target_eng_lvl = 0.42 + clampf(train_speed_mps / 18.0, 0.0, 0.58)
	elif train_speed_mps > 0.35:
		target_eng_lvl = 0.16
	_eng_level = move_toward(_eng_level, target_eng_lvl, delta * 1.4)

	_fill_ambience_buffer()
	_fill_locomotive_buffer()
	_fill_music_buffer()


func _fill_ambience_buffer() -> void:
	if _amb_pb == null or env_vol <= 0.005:
		return
	var avail := _amb_pb.get_frames_available()
	if avail <= 0:
		return
	var dt := 1.0 / float(SAMPLE_RATE)
	var rain_lvl := clampf(rain_intensity + storm_intensity * 0.45, 0.0, 1.35)
	var wind_lvl := 0.06 + storm_intensity * 0.16 + (0.04 if biome_id == "dead_forest" else 0.02)
	var night_att := 0.78 if is_night else 1.0
	for _i in range(mini(avail, 384)):
		var w := _rng.randf_range(-1.0, 1.0)
		_lp_rain = lerpf(_lp_rain, w, 0.16)
		_lp_wind = lerpf(_lp_wind, w, 0.025)
		_wind_lfo = fmod(_wind_lfo + 0.18 * dt * TAU, TAU)
		var wind_mod := 0.65 + 0.35 * sin(_wind_lfo)
		var sample := (_lp_rain * 0.15 * rain_lvl + _lp_wind * wind_lvl * wind_mod) * night_att
		sample = clampf(sample, -0.65, 0.65)
		_amb_pb.push_frame(Vector2(sample, sample))


func _fill_locomotive_buffer() -> void:
	if _loco_pb == null:
		return
	var avail := _loco_pb.get_frames_available()
	if avail <= 0:
		return
	var dt := 1.0 / float(SAMPLE_RATE)
	var moving := train_speed_mps > 0.35 and not simulation_paused
	var spd_ratio := clampf(train_speed_mps / 18.0, 0.0, 1.25)
	# Pitch stays natural regardless of game clock acceleration (no chipmunk distortion!)
	var base_hz := 31.0 + spd_ratio * 24.0 + float(clampi(throttle_notch, 0, 4)) * 3.8
	var clack_hz := clampf(train_speed_mps * 0.17, 0.45, 2.8) if moving else 0.0
	var fault_flutter := 0.14 if (engine_running and engine_condition < 50.0) else 0.0

	for _i in range(mini(avail, 384)):
		var mix := 0.0
		if _eng_level > 0.005:
			_eng_phase = fmod(_eng_phase + base_hz * dt * TAU, TAU)
			_eng_harm = fmod(_eng_harm + (base_hz * 2.01) * dt * TAU, TAU)
			_eng_sub = fmod(_eng_sub + (base_hz * 0.50) * dt * TAU, TAU)
			var chug := 1.0 - fault_flutter * maxf(0.0, sin(_eng_sub * 3.0))
			var diesel := (sin(_eng_phase) * 0.56 + sin(_eng_harm) * 0.24 + sin(_eng_sub) * 0.20)
			mix += diesel * 0.11 * _eng_level * chug
		if moving:
			_clack_phase = fmod(_clack_phase + clack_hz * dt, 1.0)
			if _clack_phase < 0.022 or (_clack_phase > 0.105 and _clack_phase < 0.127):
				var noise := _rng.randf_range(-1.0, 1.0)
				mix += noise * 0.13 * clampf(spd_ratio, 0.28, 1.0)
		mix = clampf(mix, -0.70, 0.70)
		_loco_pb.push_frame(Vector2(mix, mix))


func _fill_music_buffer() -> void:
	if _music_pb == null or music_vol <= 0.005:
		return
	var avail := _music_pb.get_frames_available()
	if avail <= 0:
		return
	var dt := 1.0 / float(SAMPLE_RATE)
	# Restrained D-minor somber atmospheric strings/drone pad
	for _i in range(mini(avail, 256)):
		_drone_lfo = fmod(_drone_lfo + 0.07 * dt * TAU, TAU)
		_drone_p1 = fmod(_drone_p1 + 73.42 * dt * TAU, TAU)    # D2
		_drone_p2 = fmod(_drone_p2 + 110.00 * dt * TAU, TAU)   # A2
		_drone_p3 = fmod(_drone_p3 + 174.61 * dt * TAU, TAU)   # F3 (minor 3rd)
		var swell := 0.55 + 0.45 * sin(_drone_lfo)
		var pad := (sin(_drone_p1) * 0.50 + sin(_drone_p2) * 0.34 + sin(_drone_p3) * 0.16 * swell) * 0.042
		_music_pb.push_frame(Vector2(pad, pad))


# =============================================================================
# PRE-BAKED PROCEDURAL PCM WAV BANK (REALISTIC FILTERED TRANSIENTS — NO BEEPS)
# =============================================================================

func _build_wav_bank() -> void:
	_wav_bank.clear()
	# 4 variations per footstep surface
	_wav_bank["foot_wood_living"] = [
		_synth_footstep(0.085, 118.0, 0.22, 0.18), _synth_footstep(0.082, 128.0, 0.25, 0.16),
		_synth_footstep(0.090, 110.0, 0.20, 0.20), _synth_footstep(0.084, 122.0, 0.24, 0.17),
	]
	_wav_bank["foot_metal_loco"] = [
		_synth_footstep(0.105, 210.0, 0.48, 0.26), _synth_footstep(0.098, 228.0, 0.44, 0.24),
		_synth_footstep(0.112, 195.0, 0.50, 0.28), _synth_footstep(0.102, 218.0, 0.46, 0.25),
	]
	_wav_bank["foot_stairs_metal"] = [
		_synth_footstep(0.125, 295.0, 0.55, 0.30), _synth_footstep(0.120, 315.0, 0.52, 0.28),
		_synth_footstep(0.130, 275.0, 0.58, 0.32), _synth_footstep(0.122, 305.0, 0.54, 0.29),
	]
	_wav_bank["foot_gangway_plate"] = [
		_synth_footstep(0.135, 145.0, 0.52, 0.34), _synth_footstep(0.128, 158.0, 0.48, 0.32),
		_synth_footstep(0.140, 138.0, 0.55, 0.35),
	]

	# Action-specific physical foley
	_wav_bank["act_door"] = [_synth_clunk(0.24, 92.0, 210.0, 0.45)]
	_wav_bank["act_fabric"] = [_synth_noise_envelope(0.28, 0.22, 0.08, 0.25), _synth_noise_envelope(0.25, 0.26, 0.06, 0.22)]
	_wav_bank["act_sofa"] = [_synth_clunk(0.22, 78.0, 132.0, 0.28)]
	_wav_bank["act_cook"] = [_synth_noise_envelope(0.42, 0.55, 0.05, 0.26), _synth_noise_envelope(0.36, 0.62, 0.04, 0.22)]
	_wav_bank["act_eat"] = [_synth_noise_envelope(0.16, 0.48, 0.02, 0.20)]
	_wav_bank["act_drink"] = [_synth_liquid_glug(0.28, 220.0, 390.0)]
	_wav_bank["act_storage"] = [_synth_clunk(0.18, 125.0, 260.0, 0.32)]
	_wav_bank["act_medical"] = [_synth_noise_envelope(0.24, 0.42, 0.04, 0.22)]
	_wav_bank["act_repair"] = [_synth_metal_clank(0.22, 520.0, 810.0), _synth_metal_clank(0.20, 470.0, 740.0)]
	_wav_bank["act_refuel"] = [_synth_liquid_glug(0.36, 150.0, 270.0)]
	_wav_bank["act_electrical"] = [_synth_clunk(0.14, 185.0, 460.0, 0.40)]
	_wav_bank["act_loco_lever"] = [_synth_clunk(0.20, 110.0, 310.0, 0.48)]

	# Locomotive state transition cues
	_wav_bank["loco_ignition"] = [_synth_diesel_crank(0.62)]
	_wav_bank["loco_startup"] = [_synth_diesel_crank(0.55)]
	_wav_bank["loco_brake"] = [_synth_air_hiss(0.45, 0.32)]
	_wav_bank["loco_emergency_brake"] = [_synth_air_hiss(0.75, 0.58)]
	_wav_bank["loco_fault"] = [_synth_metal_clank(0.35, 190.0, 430.0)]
	_wav_bank["loco_shutdown"] = [_synth_air_hiss(0.48, 0.24)]
	_wav_bank["loco_arrival"] = [_synth_air_hiss(0.40, 0.26)]

	# Radio shortwave cues
	_wav_bank["rad_power_on"] = [_synth_radio_burst(0.18, 0.65, 920.0)]
	_wav_bank["rad_static"] = [_synth_radio_burst(0.34, 0.85, 1150.0)]
	_wav_bank["rad_lock"] = [_synth_radio_burst(0.22, 0.40, 840.0)]
	_wav_bank["rad_incoming"] = [_synth_radio_burst(0.32, 0.55, 760.0)]
	_wav_bank["rad_warning"] = [_synth_radio_burst(0.36, 0.45, 620.0)]
	_wav_bank["rad_confirm"] = [_synth_radio_burst(0.14, 0.50, 980.0)]
	_wav_bank["rad_complete"] = [_synth_radio_burst(0.16, 0.60, 720.0)]

	# Restrained tactile UI cues (soft paper/switch clicks)
	_wav_bank["ui_select"] = [_synth_ui_click(0.045, 290.0, 0.24)]
	_wav_bank["ui_open"] = [_synth_noise_envelope(0.10, 0.36, 0.015, 0.16)]
	_wav_bank["ui_close"] = [_synth_noise_envelope(0.08, 0.28, 0.012, 0.14)]
	_wav_bank["ui_confirm"] = [_synth_ui_click(0.065, 360.0, 0.28)]
	_wav_bank["ui_cancel"] = [_synth_ui_click(0.060, 210.0, 0.24)]
	_wav_bank["ui_consume"] = [_synth_liquid_glug(0.18, 250.0, 380.0)]
	_wav_bank["ui_objective"] = [_synth_ui_click(0.11, 440.0, 0.26)]
	_wav_bank["ui_warning"] = [_synth_clunk(0.16, 170.0, 340.0, 0.32)]


func _pack_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in range(samples.size()):
		var v := clampi(int(roundf(samples[i] * 32767.0)), -32768, 32767)
		bytes[i * 2] = v & 0xFF
		bytes[i * 2 + 1] = (v >> 8) & 0xFF
	wav.data = bytes
	return wav


func _synth_footstep(dur: float, body_hz: float, metal_mix: float, gain: float) -> AudioStreamWAV:
	var n := int(dur * float(SAMPLE_RATE))
	var s := PackedFloat32Array()
	s.resize(n)
	var lp := 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var env := exp(-t * (28.0 if metal_mix < 0.35 else 20.0))
		var noise := _rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, noise, 0.25 + metal_mix * 0.25)
		var thud := sin(TAU * body_hz * t * (1.0 - t * 2.2)) * (1.0 - metal_mix * 0.4)
		var ring := sin(TAU * body_hz * 2.45 * t) * metal_mix * 0.45
		s[i] = clampf((thud * 0.55 + lp * 0.45 + ring) * env * gain, -0.9, 0.9)
	return _pack_wav(s)


func _synth_clunk(dur: float, f1: float, f2: float, gain: float) -> AudioStreamWAV:
	var n := int(dur * float(SAMPLE_RATE))
	var s := PackedFloat32Array()
	s.resize(n)
	var lp := 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var env := exp(-t * 16.0)
		lp = lerpf(lp, _rng.randf_range(-1.0, 1.0), 0.30)
		var body := sin(TAU * f1 * t) * 0.55 + sin(TAU * f2 * t) * 0.25 + lp * 0.35
		s[i] = clampf(body * env * gain, -0.9, 0.9)
	return _pack_wav(s)


func _synth_metal_clank(dur: float, f1: float, f2: float) -> AudioStreamWAV:
	var n := int(dur * float(SAMPLE_RATE))
	var s := PackedFloat32Array()
	s.resize(n)
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var env := exp(-t * 18.0)
		var hit := sin(TAU * f1 * t) * 0.45 + sin(TAU * f2 * t) * 0.35 + sin(TAU * (f2 * 1.41) * t) * 0.20
		var grit := _rng.randf_range(-1.0, 1.0) * exp(-t * 45.0) * 0.35
		s[i] = clampf((hit + grit) * env * 0.38, -0.9, 0.9)
	return _pack_wav(s)


func _synth_noise_envelope(dur: float, cutoff: float, attack: float, gain: float) -> AudioStreamWAV:
	var n := int(dur * float(SAMPLE_RATE))
	var s := PackedFloat32Array()
	s.resize(n)
	var lp := 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var a_env := clampf(t / maxf(0.005, attack), 0.0, 1.0)
		var d_env := maxf(0.0, 1.0 - (t / dur))
		lp = lerpf(lp, _rng.randf_range(-1.0, 1.0), cutoff)
		s[i] = clampf(lp * a_env * d_env * gain, -0.9, 0.9)
	return _pack_wav(s)


func _synth_liquid_glug(dur: float, f_start: float, f_end: float) -> AudioStreamWAV:
	var n := int(dur * float(SAMPLE_RATE))
	var s := PackedFloat32Array()
	s.resize(n)
	var ph := 0.0
	var lp := 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var u := t / dur
		var freq := lerpf(f_start, f_end, u) + sin(u * TAU * 3.0) * 45.0
		ph += freq / float(SAMPLE_RATE) * TAU
		lp = lerpf(lp, _rng.randf_range(-1.0, 1.0), 0.22)
		var env := sin(u * PI)
		s[i] = clampf((sin(ph) * 0.45 + lp * 0.55) * env * 0.26, -0.9, 0.9)
	return _pack_wav(s)


func _synth_diesel_crank(dur: float) -> AudioStreamWAV:
	var n := int(dur * float(SAMPLE_RATE))
	var s := PackedFloat32Array()
	s.resize(n)
	var ph := 0.0
	var lp := 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var u := t / dur
		var hz := lerpf(24.0, 54.0, u * u)
		ph += hz / float(SAMPLE_RATE) * TAU
		var pulse := 0.5 + 0.5 * sin(TAU * 6.5 * t)
		lp = lerpf(lp, _rng.randf_range(-1.0, 1.0), 0.14)
		var env := clampf(u * 4.0, 0.0, 1.0) * (1.0 - maxf(0.0, (u - 0.75) * 4.0))
		s[i] = clampf((sin(ph) * 0.55 + sin(ph * 2.0) * 0.25 + lp * 0.35) * pulse * env * 0.42, -0.9, 0.9)
	return _pack_wav(s)


func _synth_air_hiss(dur: float, gain: float) -> AudioStreamWAV:
	var n := int(dur * float(SAMPLE_RATE))
	var s := PackedFloat32Array()
	s.resize(n)
	var lp := 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var u := t / dur
		var env := clampf(u * 8.0, 0.0, 1.0) * pow(maxf(0.0, 1.0 - u), 1.4)
		lp = lerpf(lp, _rng.randf_range(-1.0, 1.0), 0.45)
		var squeal := sin(TAU * lerpf(620.0, 410.0, u) * t) * 0.12 if gain > 0.4 else 0.0
		s[i] = clampf((lp * 0.85 + squeal) * env * gain, -0.9, 0.9)
	return _pack_wav(s)


func _synth_radio_burst(dur: float, static_mix: float, carrier_hz: float) -> AudioStreamWAV:
	var n := int(dur * float(SAMPLE_RATE))
	var s := PackedFloat32Array()
	s.resize(n)
	var lp := 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var u := t / dur
		var env := clampf(u * 12.0, 0.0, 1.0) * maxf(0.0, 1.0 - maxf(0.0, (u - 0.72) / 0.28))
		lp = lerpf(lp, _rng.randf_range(-1.0, 1.0), 0.52)
		var tone := sin(TAU * carrier_hz * t) * (1.0 - static_mix) * 0.45
		s[i] = clampf((lp * static_mix * 0.55 + tone) * env * 0.32, -0.9, 0.9)
	return _pack_wav(s)


func _synth_ui_click(dur: float, f_hz: float, gain: float) -> AudioStreamWAV:
	var n := int(dur * float(SAMPLE_RATE))
	var s := PackedFloat32Array()
	s.resize(n)
	var lp := 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var env := exp(-t * 58.0)
		lp = lerpf(lp, _rng.randf_range(-1.0, 1.0), 0.35)
		s[i] = clampf((sin(TAU * f_hz * t) * 0.45 + lp * 0.55) * env * gain, -0.9, 0.9)
	return _pack_wav(s)
