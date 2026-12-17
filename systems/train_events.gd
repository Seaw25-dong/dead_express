extends Node

# V0.9.0 Pillar 5A — Onboard Train Electrical Failures (`systems/train_events.gd`).
# - Periodically checks for electrical short-circuits (higher probability during QUÁ TẢI ĐIỆN or worn wiring < 55%).
# - Dims & flickers interior carriage OmniLight3Ds, shuts down electric cabin heating/stations until repaired,
#   plays electrical spark/short-circuit SFX, pulses `loco_electrical` station marker, and displays a stark monochrome
#   alert banner: `⚡ SỰ CỐ ĐIỆN TRÊN TÀU — Kiểm tra & sửa tủ điện ngay!`.
# - Tapping the banner or pulsing electrical box triggers physical Walk-to-Interact to `loco_electrical` and repairs the fault
#   (consuming 1 `electrical_components` if available for full grid restoration, or mechanic repair time).

signal electrical_fault_triggered
signal electrical_fault_repaired(used_component: bool)

const UITheme := preload("res://ui/ui_theme.gd")

var main: Node
var coordinator: Node
var rng: RandomNumberGenerator

var fault_active: bool = false
var faults_triggered_count: int = 0
var faults_repaired_count: int = 0
var _check_hours_accum: float = 0.0
var _cooldown_hours: float = 2.5
var _flicker_phase: float = 0.0

var alert_banner: PanelContainer
var _alert_lbl: Label
var _repair_walk_btn: Button

var _cached_carriage_lights: Array[Dictionary] = []  # [{light: Light3D, base_energy: float}]


func _ready() -> void:
	rng = RandomNumberGenerator.new()
	rng.seed = 909101


func initialize_for_main(main_ref: Node, coord_ref: Node) -> void:
	main = main_ref
	coordinator = coord_ref
	_build_monochrome_alert_banner()
	_cache_train_interior_lights()


func reset_for_new_game(seed_val: int = 909101) -> void:
	if rng == null:
		rng = RandomNumberGenerator.new()
	rng.seed = seed_val
	_restore_carriage_lights()
	fault_active = false
	faults_triggered_count = 0
	faults_repaired_count = 0
	_check_hours_accum = 0.0
	_cooldown_hours = 3.0
	_sync_utilities_fault_flag()
	_refresh_banner_ui()


func _build_monochrome_alert_banner() -> void:
	if main == null or main.get("gameplay_hud_root") == null:
		return
	alert_banner = PanelContainer.new()
	alert_banner.name = "ElectricalFaultAlertBanner"
	alert_banner.visible = false
	alert_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	alert_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	alert_banner.position = Vector2(-290, 56)
	alert_banner.custom_minimum_size = Vector2(580, 44)
	alert_banner.add_theme_stylebox_override("panel", UITheme.make_monochrome_panel(14, 8, 2, UITheme.COLOR_BORDER_ACTIVE, Color(0.03, 0.03, 0.03, 0.96)))
	main.gameplay_hud_root.add_child(alert_banner)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	alert_banner.add_child(hb)

	_alert_lbl = Label.new()
	_alert_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.style_label(_alert_lbl, UITheme.FONT_SMALL, UITheme.COLOR_TEXT_PRIMARY, true)
	hb.add_child(_alert_lbl)

	_repair_walk_btn = Button.new()
	_repair_walk_btn.name = "ElectricalFaultWalkRepairButton"
	_repair_walk_btn.custom_minimum_size = Vector2(156, 30)
	UITheme.style_primary_cta(_repair_walk_btn, UITheme.FONT_TINY, 10, 4)
	_repair_walk_btn.pressed.connect(_on_alert_banner_tapped)
	hb.add_child(_repair_walk_btn)


func _cache_train_interior_lights() -> void:
	_cached_carriage_lights.clear()
	if main == null or main.get("train_assembly") == null:
		return
	_collect_lights_recursive(main.train_assembly)


func _collect_lights_recursive(node: Node) -> void:
	if node is OmniLight3D or node is SpotLight3D:
		var l := node as Light3D
		# Exclude locomotive exterior forward headlight beam
		if not str(l.name).to_lower().contains("headlight"):
			_cached_carriage_lights.append({
				"light": l,
				"base_energy": maxf(0.15, l.light_energy),
			})
	for c in node.get_children():
		_collect_lights_recursive(c)


func _restore_carriage_lights() -> void:
	for entry in _cached_carriage_lights:
		var l: Light3D = entry.get("light")
		if l != null and is_instance_valid(l):
			l.light_energy = float(entry.get("base_energy", 1.0))


func _sync_utilities_fault_flag() -> void:
	if coordinator != null and coordinator.utilities_manager != null:
		coordinator.utilities_manager.electrical_fault_active = fault_active


func _refresh_banner_ui() -> void:
	if alert_banner == null:
		return
	var in_scav: bool = (coordinator != null and bool(coordinator.is_playable_scavenge_active()))
	alert_banner.visible = fault_active and (not in_scav)
	if not fault_active:
		return
	var is_vi := TranslationServer.get_locale().begins_with("vi")
	_alert_lbl.text = (
		"⚡ SỰ CỐ ĐIỆN TRÊN TÀU — Kiểm tra & sửa tủ điện ngay!"
		if is_vi else
		"⚡ TRAIN ELECTRICAL FAULT — Inspect & repair the breaker box now!"
	)
	_repair_walk_btn.text = "ĐI SỬA TỦ ĐIỆN ▶" if is_vi else "REPAIR BREAKER ▶"


func _on_alert_banner_tapped() -> void:
	if main == null or not fault_active:
		return
	if main.has_method("_on_station_icon_tapped") and main.stations.has("loco_electrical"):
		main._on_station_icon_tapped("loco_electrical", true)


func step_events(delta: float, game_hours: float) -> void:
	if main == null:
		return
	if fault_active:
		_flicker_phase += delta * 14.0
		var flicker_mult := 0.14 + 0.22 * maxf(0.0, sin(_flicker_phase) * cos(_flicker_phase * 2.3))
		if _cached_carriage_lights.is_empty():
			_cache_train_interior_lights()
		for entry in _cached_carriage_lights:
			var l: Light3D = entry.get("light")
			if l != null and is_instance_valid(l):
				l.light_energy = float(entry.get("base_energy", 1.0)) * flicker_mult
		# Pulse `loco_electrical` HUD station button while fault is active
		if main.get("station_buttons") != null and (main.station_buttons as Dictionary).has("loco_electrical"):
			var sb: Control = main.station_buttons["loco_electrical"]
			if sb != null and is_instance_valid(sb):
				var p := 0.75 + 0.25 * sin(_flicker_phase * 0.5)
				sb.modulate = Color(1.0, 1.0, 1.0, p)
		_refresh_banner_ui()
		return

	if game_hours <= 0.0:
		return
	if _cooldown_hours > 0.0:
		_cooldown_hours = maxf(0.0, _cooldown_hours - game_hours)
		return

	_check_hours_accum += game_hours
	if _check_hours_accum < 4.2:
		return
	_check_hours_accum = 0.0

	var overloaded := false
	if coordinator != null and coordinator.utilities_manager != null:
		overloaded = bool(coordinator.utilities_manager.is_overloaded)
	var elec_hp := 90.0
	if main.get("locomotive_system") != null:
		elec_hp = float(main.locomotive_system.electrical_health)

	var chance := 0.07
	if overloaded:
		chance += 0.28
	if elec_hp < 55.0:
		chance += 0.20
	if rng.randf() < chance:
		trigger_electrical_fault()


func trigger_electrical_fault() -> Dictionary:
	if fault_active:
		return {"ok": true, "already_active": true}
	if _cached_carriage_lights.is_empty():
		_cache_train_interior_lights()
	fault_active = true
	faults_triggered_count += 1
	_flicker_phase = 0.0
	_sync_utilities_fault_flag()
	if main != null and main.get("locomotive_system") != null:
		main.locomotive_system.electrical_health = maxf(12.0, float(main.locomotive_system.electrical_health) - 14.0)
	if main != null and main.get("ambient_audio") != null and main.ambient_audio.has_method("play_sfx"):
		main.ambient_audio.play_sfx("interact")
	var is_vi := TranslationServer.get_locale().begins_with("vi")
	var msg := (
		"⚡ SỰ CỐ ĐIỆN TRÊN TÀU — Chập mạch tủ điện đầu máy! Sưởi & đèn toa đang chập chờn!"
		if is_vi else
		"⚡ TRAIN ELECTRICAL FAULT — Short-circuit in the breaker cabinet! Cabin lights & heating flickering!"
	)
	if main != null and main.has_method("_show_notification"):
		main._show_notification(msg)
	if main != null and main.get("journal_system") != null and main.get("day_night") != null:
		main.journal_system.record_event(int(main.day_night.current_day), str(main.day_night.get_formatted_clock()), msg)
	_refresh_banner_ui()
	electrical_fault_triggered.emit()
	return {"ok": true, "fault_active": true}


func repair_electrical_fault(surv: Node = null) -> Dictionary:
	if not fault_active:
		return {"ok": false, "reason": "no_fault"}
	var used_comp := false
	if main != null and main.get("inventory_system") != null:
		if int(main.inventory_system.get_total_qty("electrical_components")) > 0:
			used_comp = bool(main.inventory_system.consume_any("electrical_components", 1))
	fault_active = false
	faults_repaired_count += 1
	_cooldown_hours = 8.0
	_restore_carriage_lights()
	_sync_utilities_fault_flag()
	if main != null and main.get("station_buttons") != null and (main.station_buttons as Dictionary).has("loco_electrical"):
		var sb: Control = main.station_buttons["loco_electrical"]
		if sb != null and is_instance_valid(sb):
			sb.modulate = Color(1.0, 1.0, 1.0, 1.0)

	if main != null and main.get("locomotive_system") != null:
		var mech_bonus := 8.0 if (surv != null and "profile" in surv and surv.profile != null and int(surv.profile.skill_mechanics) >= 75) else 0.0
		var gain := (28.0 if used_comp else 16.0) + mech_bonus
		main.locomotive_system.stabilize_electrical(gain)

	if main != null and main.get("ambient_audio") != null and main.ambient_audio.has_method("play_sfx"):
		main.ambient_audio.play_sfx("repair")

	var is_vi := TranslationServer.get_locale().begins_with("vi")
	var ok_msg := (
		"✓ Đã khắc phục Sự cố điện trên tàu%s — Đèn & hệ thống sưởi hoạt động bình thường." % [" (-1 Linh kiện điện tử)" if used_comp else ""]
		if is_vi else
		"✓ Repaired onboard electrical fault%s — Cabin lighting & heating restored." % [" (-1 Electrical Component)" if used_comp else ""]
	)
	if main != null and main.has_method("_show_notification"):
		main._show_notification(ok_msg)
	if main != null and main.get("journal_system") != null and main.get("day_night") != null:
		main.journal_system.record_event(int(main.day_night.current_day), str(main.day_night.get_formatted_clock()), ok_msg)
	_refresh_banner_ui()
	electrical_fault_repaired.emit(used_comp)
	return {"ok": true, "used_component": used_comp, "fault_active": false}


func export_save_data() -> Dictionary:
	return {
		"fault_active": fault_active,
		"faults_triggered_count": faults_triggered_count,
		"faults_repaired_count": faults_repaired_count,
		"cooldown_hours": _cooldown_hours,
	}


func import_save_data(data: Dictionary) -> void:
	_restore_carriage_lights()
	fault_active = bool(data.get("fault_active", false))
	faults_triggered_count = int(data.get("faults_triggered_count", 0))
	faults_repaired_count = int(data.get("faults_repaired_count", 0))
	_cooldown_hours = float(data.get("cooldown_hours", 3.0))
	_sync_utilities_fault_flag()
	_refresh_banner_ui()
