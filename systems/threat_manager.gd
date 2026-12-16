extends Node

# Zombie Threat Meter (0..100, 4 Tiers), Silent Running & Gangway Bulkhead Lock Manager (DEAD EXPRESS V0.6.0).
# Tiers: Calm (0..24), Alert (25..54), Hunted (55..79), Swarm Imminent (80..100).

signal threat_changed(value: float, tier_id: String)
signal swarm_threshold_reached
signal bulkhead_lock_changed(gangway_idx: int, locked: bool)

const BULKHEAD_MAX_HP := 180.0

var threat_value: float = 12.0
var silent_running: bool = false
var breaches_survived: int = 0
var _breach_cooldown_hours: float = 0.0

# 7 Inter-unit gangway locks (0 = C7<->C6, 1 = C6<->C5, ..., 5 = C2<->C1, 6 = C1<->Loco)
var bulkhead_locks: Dictionary = {}  # int_idx_str -> bool
var bulkhead_hp: Dictionary = {}     # int_idx_str -> float

var last_rate_per_hour: float = 0.0
var _active_factors: Array[String] = []


func reset_for_new_game() -> void:
	threat_value = 12.0
	silent_running = false
	breaches_survived = 0
	_breach_cooldown_hours = 0.0
	bulkhead_locks.clear()
	bulkhead_hp.clear()
	for i in range(7):
		bulkhead_locks[str(i)] = false
		bulkhead_hp[str(i)] = BULKHEAD_MAX_HP
	last_rate_per_hour = 0.0
	_active_factors.clear()
	threat_changed.emit(threat_value, get_tier_id())


func get_tier_id() -> String:
	if threat_value >= 80.0:
		return "swarm"
	elif threat_value >= 55.0:
		return "hunted"
	elif threat_value >= 25.0:
		return "alert"
	return "calm"


func get_tier_tr_key() -> String:
	match get_tier_id():
		"swarm": return "THREAT_SWARM"
		"hunted": return "THREAT_HUNTED"
		"alert": return "THREAT_ALERT"
		_: return "THREAT_CALM"


func set_silent_running(enabled: bool, loco: Node = null, utilities: Node = null, constr_mgr: Node = null) -> void:
	silent_running = enabled
	if enabled:
		if loco != null:
			if bool(loco.is_stationary()) and bool(loco.engine_started):
				loco.shutdown_engine()
			loco.set_headlights(false)
		if utilities != null:
			utilities.set_generators_master(false, constr_mgr)
			utilities.set_heating_mode("off")
	threat_changed.emit(threat_value, get_tier_id())


func add_threat(delta_val: float) -> void:
	var prev_tier := get_tier_id()
	threat_value = clampf(threat_value + delta_val, 0.0, 100.0)
	var new_tier := get_tier_id()
	threat_changed.emit(threat_value, new_tier)
	if new_tier == "swarm" and prev_tier != "swarm" and _breach_cooldown_hours <= 0.0:
		swarm_threshold_reached.emit()


func on_departed_station() -> void:
	add_threat(-15.0)


func add_scavenging_noise(duration_id: String, used_flashlight: bool = false) -> void:
	var noise := 4.5
	if duration_id == "standard":
		noise = 7.0
	elif duration_id == "extended":
		noise = 10.5
	if used_flashlight:
		noise *= 0.80
	add_threat(noise)


func on_night_completed(guards_count: int, quiet_mode: bool) -> void:
	var drop := 10.0 + float(guards_count) * 7.5 + (6.0 if quiet_mode else 0.0)
	add_threat(-drop)


func on_breach_ended(drop_amount: float = 40.0) -> void:
	breaches_survived += 1
	_breach_cooldown_hours = 3.0
	add_threat(-absf(drop_amount))


func is_bulkhead_locked(gangway_idx: int) -> bool:
	return bool(bulkhead_locks.get(str(gangway_idx), false))


func get_bulkhead_hp(gangway_idx: int) -> float:
	return float(bulkhead_hp.get(str(gangway_idx), BULKHEAD_MAX_HP))


func set_bulkhead_locked(gangway_idx: int, locked: bool, train_assembly: Node = null, nav: Node = null) -> void:
	if gangway_idx < 0 or gangway_idx > 6:
		return
	var k := str(gangway_idx)
	bulkhead_locks[k] = locked
	if locked and float(bulkhead_hp.get(k, 0.0)) <= 1.0:
		bulkhead_hp[k] = BULKHEAD_MAX_HP * 0.5
	elif not bulkhead_hp.has(k):
		bulkhead_hp[k] = BULKHEAD_MAX_HP
	_sync_single_nav_lock(gangway_idx, locked, train_assembly, nav)
	bulkhead_lock_changed.emit(gangway_idx, locked)


func toggle_bulkhead_lock(gangway_idx: int, train_assembly: Node = null, nav: Node = null) -> bool:
	var next_locked := not is_bulkhead_locked(gangway_idx)
	set_bulkhead_locked(gangway_idx, next_locked, train_assembly, nav)
	return next_locked


func damage_bulkhead(gangway_idx: int, dmg: float, train_assembly: Node = null, nav: Node = null) -> bool:
	# Returns true once the bulkhead lock breaks open!
	var k := str(gangway_idx)
	if not is_bulkhead_locked(gangway_idx):
		return true
	var rem := maxf(0.0, float(bulkhead_hp.get(k, BULKHEAD_MAX_HP)) - maxf(0.0, dmg))
	bulkhead_hp[k] = rem
	if rem <= 0.0:
		set_bulkhead_locked(gangway_idx, false, train_assembly, nav)
		return true
	return false


func sync_all_bulkhead_locks(train_assembly: Node, nav: Node) -> void:
	for i in range(7):
		_sync_single_nav_lock(i, is_bulkhead_locked(i), train_assembly, nav)


func _sync_single_nav_lock(gangway_idx: int, locked: bool, train_assembly: Node, nav: Node) -> void:
	if train_assembly == null or nav == null or not nav.has_method("set_gangway_edge_locked"):
		return
	var order: Array = train_assembly.get_car_order()
	if gangway_idx >= 0 and gangway_idx < order.size() - 1:
		nav.set_gangway_edge_locked(str(order[gangway_idx]), str(order[gangway_idx + 1]), locked)


func step_threat(
	game_hours: float,
	loco: Node,
	utilities: Node,
	network: Node,
	is_night: bool,
	breach_active: bool = false
) -> void:
	if game_hours <= 0.0:
		return
	if _breach_cooldown_hours > 0.0:
		_breach_cooldown_hours = maxf(0.0, _breach_cooldown_hours - game_hours)
	if breach_active:
		return

	_active_factors.clear()
	var rate := 0.0
	var is_vi := TranslationServer.get_locale().begins_with("vi")

	var stopped: bool = (loco == null or bool(loco.is_stationary()))
	var eng_on: bool = (loco != null and bool(loco.engine_started))
	var lights_on: bool = (loco != null and bool(loco.headlights_on))
	var tier: String = str(loco.speed_tier) if loco != null else "normal"
	var danger := 2
	if network != null:
		danger = int(network.get_location(network.current_location_id).get("danger", 2))

	if silent_running and (not eng_on) and (not lights_on):
		rate -= 2.8
		_active_factors.append("Chạy tĩnh lặng (-2.8/h)" if is_vi else "Silent Running (-2.8/h)")
	else:
		if stopped:
			var park_rate := (1.2 + float(danger) * 0.45) * (1.75 if is_night else 1.0)
			if not eng_on and not lights_on:
				park_rate -= 2.2
			rate += park_rate
			_active_factors.append(("Đỗ tại ga (%+.1f/h)" if is_vi else "Parked at station (%+.1f/h)") % park_rate)
		else:
			if tier == "fast":
				rate += 2.0
				_active_factors.append("Tốc độ nhanh (+2.0/h)" if is_vi else "Fast speed (+2.0/h)")
			elif tier == "max":
				rate += 3.8
				_active_factors.append("Tốc độ tối đa (+3.8/h)" if is_vi else "Max speed (+3.8/h)")
			elif tier == "economy":
				rate -= 2.2
				_active_factors.append("Tốc độ tiết kiệm (-2.2/h)" if is_vi else "Economy cruise (-2.2/h)")
			else:
				rate -= 0.8

		if utilities != null and int(utilities.active_generator_count) > 0:
			var g_rate := float(utilities.active_generator_count) * 1.25
			rate += g_rate
			_active_factors.append(("Máy phát phụ (+%.1f/h)" if is_vi else "Aux generators (+%.1f/h)") % g_rate)

		if is_night and lights_on:
			rate += 1.35
			_active_factors.append("Đèn pha ban đêm (+1.4/h)" if is_vi else "Night headlights (+1.4/h)")

	last_rate_per_hour = rate
	if absf(rate * game_hours) > 0.0001:
		add_threat(rate * game_hours)
	elif threat_value >= 80.0 and stopped and _breach_cooldown_hours <= 0.0:
		swarm_threshold_reached.emit()


func get_breakdown_tooltip() -> String:
	var tier_txt := tr(get_tier_tr_key())
	var hdr := "%s (%.1f/h)" % [tr("THREAT_HUD_FMT") % [threat_value, tier_txt], last_rate_per_hour]
	if _active_factors.is_empty():
		return hdr
	return hdr + "\n• " + "\n• ".join(_active_factors)


func export_save_data() -> Dictionary:
	return {
		"threat_value": threat_value,
		"silent_running": silent_running,
		"breaches_survived": breaches_survived,
		"breach_cooldown_hours": _breach_cooldown_hours,
		"bulkhead_locks": bulkhead_locks.duplicate(),
		"bulkhead_hp": bulkhead_hp.duplicate(),
	}


func import_save_data(data: Dictionary, train_assembly: Node = null, nav: Node = null) -> void:
	reset_for_new_game()
	if not data.is_empty():
		threat_value = clampf(float(data.get("threat_value", 12.0)), 0.0, 100.0)
		silent_running = bool(data.get("silent_running", false))
		breaches_survived = maxi(0, int(data.get("breaches_survived", 0)))
		_breach_cooldown_hours = maxf(0.0, float(data.get("breach_cooldown_hours", 0.0)))
		if typeof(data.get("bulkhead_locks")) == TYPE_DICTIONARY:
			for k in (data["bulkhead_locks"] as Dictionary).keys():
				bulkhead_locks[str(k)] = bool(data["bulkhead_locks"][k])
		if typeof(data.get("bulkhead_hp")) == TYPE_DICTIONARY:
			for k in (data["bulkhead_hp"] as Dictionary).keys():
				bulkhead_hp[str(k)] = float(data["bulkhead_hp"][k])
	sync_all_bulkhead_locks(train_assembly, nav)
	threat_changed.emit(threat_value, get_tier_id())
