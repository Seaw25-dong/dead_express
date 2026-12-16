extends Node

# Persistent Railway Travel Simulation, Fuel Consumption, Mechanical Wear & Supervised Cruise Control
# for DEAD EXPRESS V0.5.0.
# Synchronizes distance, speed, fuel, and mechanical wear directly with the game clock (elapsed game hours)
# to ensure time acceleration scales consistently with zero double simulation.

signal telemetry_changed(state: Dictionary)
signal headlights_changed(enabled: bool)
signal travel_state_changed(new_state: String)
signal segment_entered(from_id: String, to_id: String, biome_id: String)
signal arrived_at_location(location_id: String, distance_km: float)
signal travel_incident(incident_id: String, details: Dictionary)
signal travel_distance_tick(delta_km: float, total_route_traveled_km: float)

const BalanceScript := preload("res://data/journey_balance.gd")

const STATE_STATIONARY := "Stationary"
const STATE_PREPARING := "PreparingDeparture"
const STATE_ACCELERATING := "Accelerating"
const STATE_TRAVELING := "Traveling"
const STATE_DECELERATING := "Decelerating"
const STATE_ARRIVING := "Arriving"
const STATE_EMERGENCY_STOP := "EmergencyStop"
const STATE_MECH_FAILURE := "MechanicalFailure"
const STATE_OUT_OF_FUEL := "OutOfFuel"

const MAX_SPEED_KMH := 80.0
const MAX_SPEED_MPS := 22.22

var balance: Resource

# Travel state & route
var travel_state: String = STATE_STATIONARY
var engine_started: bool = false
var supervised_cruise_active: bool = false
var speed_tier: String = "normal"  # "economy", "normal", "fast", "max"
var current_speed_kmh: float = 0.0
var target_speed_kmh: float = 0.0
var current_speed_mps: float = 0.0
var target_speed_mps: float = 0.0

var active_route_path: Array[String] = []
var active_segments: Array[Dictionary] = []
var current_segment_idx: int = 0
var segment_progress_km: float = 0.0
var selected_destination_id: String = ""
var current_route_traveled_km: float = 0.0
var total_distance_traveled_km: float = 0.0

# Resources & mechanical conditions
var fuel_liters: float = 160.0
var fuel_capacity: float = 400.0
var engine_condition: float = 86.0
var electrical_health: float = 92.0
var electrical_load_pct: float = 58.0
var headlights_on: bool = true
var maintenance_freshness_km: float = 0.0  # Reduced wear while > 0

# Backward-compatible fields synced automatically
var throttle_notch: int = 0
var brake_engaged: bool = true
var station_state: String = "Docked"

var _prep_timer: float = 0.0
var _emit_accum: float = 0.0
var _minor_fault_dist_accum: float = 0.0

# V0.6.1 City Departure Gate context bindings
var city_manager_ref: Node = null
var railway_network_ref: Node = null
var scavenging_manager_ref: Node = null


func bind_city_departure_context(city_mgr: Node, network_mgr: Node, scav_mgr: Node = null) -> void:
	city_manager_ref = city_mgr
	railway_network_ref = network_mgr
	scavenging_manager_ref = scav_mgr


func _ready() -> void:
	balance = BalanceScript.new()


func reset_for_new_game() -> void:
	if balance == null:
		balance = BalanceScript.new()
	travel_state = STATE_STATIONARY
	engine_started = false
	supervised_cruise_active = false
	speed_tier = "normal"
	current_speed_kmh = 0.0
	target_speed_kmh = 0.0
	current_speed_mps = 0.0
	target_speed_mps = 0.0
	active_route_path.clear()
	active_segments.clear()
	current_segment_idx = 0
	segment_progress_km = 0.0
	selected_destination_id = ""
	current_route_traveled_km = 0.0
	total_distance_traveled_km = 0.0
	fuel_liters = float(balance.starting_fuel_liters)
	fuel_capacity = float(balance.fuel_capacity_liters)
	engine_condition = 86.0
	electrical_health = 92.0
	headlights_on = true
	maintenance_freshness_km = 20.0
	throttle_notch = 0
	brake_engaged = true
	station_state = "Docked"
	_prep_timer = 0.0
	_minor_fault_dist_accum = 0.0
	telemetry_changed.emit(get_telemetry())


func get_mechanical_state() -> Dictionary:
	return BalanceScript.get_mechanical_state(engine_condition)


func is_moving() -> bool:
	return current_speed_kmh > 0.5 or travel_state in [STATE_PREPARING, STATE_ACCELERATING, STATE_TRAVELING, STATE_DECELERATING, STATE_ARRIVING]


func is_stationary() -> bool:
	return current_speed_kmh <= 0.5 and travel_state in [STATE_STATIONARY, STATE_EMERGENCY_STOP, STATE_MECH_FAILURE, STATE_OUT_OF_FUEL]


func has_active_route() -> bool:
	return not active_segments.is_empty() and selected_destination_id != ""


func get_current_segment() -> Dictionary:
	if active_segments.is_empty() or current_segment_idx < 0 or current_segment_idx >= active_segments.size():
		return {}
	return active_segments[current_segment_idx]


func get_remaining_route_km() -> float:
	if active_segments.is_empty():
		return 0.0
	var rem := 0.0
	for i in range(current_segment_idx, active_segments.size()):
		var seg_d := float(active_segments[i].get("distance_km", 0.0))
		if i == current_segment_idx:
			rem += maxf(0.0, seg_d - segment_progress_km)
		else:
			rem += seg_d
	return rem


func get_estimated_range_km(mech_skill: int = 50) -> float:
	if fuel_liters <= 0.01:
		return 0.0
	var per_km := BalanceScript.estimate_fuel_for_distance(1.0, speed_tier, engine_condition, mech_skill)
	if per_km <= 0.001:
		return 0.0
	return fuel_liters / per_km


func get_estimated_arrival_hours() -> float:
	var rem := get_remaining_route_km()
	if rem <= 0.01:
		return 0.0
	return BalanceScript.estimate_travel_hours(rem, speed_tier, engine_condition)


func can_enable_supervised_cruise() -> Dictionary:
	var mech := get_mechanical_state()
	if fuel_liters <= 0.5:
		return {"ok": false, "reason": tr("LOCO_WARN_NO_FUEL")}
	if not bool(mech["cruise_ok"]):
		return {"ok": false, "reason": tr("LOCO_WARN_CRUISE_ENGINE")}
	if electrical_health < float(balance.min_cruise_electrical_health if balance else 30.0):
		return {"ok": false, "reason": tr("LOCO_WARN_CRUISE_ELEC")}
	return {"ok": true, "reason": ""}


func get_active_warnings() -> Array[String]:
	var warns: Array[String] = []
	var mech := get_mechanical_state()
	if fuel_liters <= 0.5:
		warns.append(tr("LOCO_WARN_NO_FUEL"))
	elif fuel_liters < 35.0:
		warns.append(tr("LOCO_WARN_LOW_FUEL"))
	if str(mech["id"]) == "breakdown":
		warns.append(tr("LOCO_WARN_BREAKDOWN"))
	elif str(mech["id"]) == "serious_fault":
		warns.append(tr("LOCO_WARN_SERIOUS_FAULT"))
	elif str(mech["id"]) == "minor_fault":
		warns.append(tr("LOCO_WARN_MINOR_FAULT"))
	if electrical_health < 35.0:
		warns.append(tr("LOCO_WARN_LOW_ELEC"))
	if travel_state == STATE_EMERGENCY_STOP:
		warns.append(tr("LOCO_WARN_EMERG_STOP"))
	return warns


func set_route(route_dict: Dictionary, dest_id: String) -> bool:
	if not bool(route_dict.get("valid", false)):
		return false
	var segs: Array = route_dict.get("segments", [])
	var path: Array = route_dict.get("path", [])
	if segs.is_empty():
		return false
	active_route_path.clear()
	for p in path:
		active_route_path.append(str(p))
	active_segments.clear()
	for s in segs:
		active_segments.append((s as Dictionary).duplicate(true))
	current_segment_idx = 0
	segment_progress_km = 0.0
	current_route_traveled_km = 0.0
	selected_destination_id = dest_id
	telemetry_changed.emit(get_telemetry())
	return true


func clear_route() -> void:
	active_route_path.clear()
	active_segments.clear()
	current_segment_idx = 0
	segment_progress_km = 0.0
	selected_destination_id = ""
	telemetry_changed.emit(get_telemetry())


func start_engine() -> Dictionary:
	var mech := get_mechanical_state()
	if fuel_liters <= 0.5:
		_set_travel_state(STATE_OUT_OF_FUEL)
		return {"ok": false, "reason": tr("LOCO_WARN_NO_FUEL")}
	if not bool(mech["can_depart"]):
		_set_travel_state(STATE_MECH_FAILURE)
		return {"ok": false, "reason": tr("LOCO_WARN_BREAKDOWN")}
	engine_started = true
	if travel_state in [STATE_EMERGENCY_STOP, STATE_MECH_FAILURE, STATE_OUT_OF_FUEL]:
		_set_travel_state(STATE_STATIONARY)
	telemetry_changed.emit(get_telemetry())
	return {"ok": true, "reason": ""}


func shutdown_engine() -> void:
	engine_started = false
	supervised_cruise_active = false
	brake_engaged = true
	throttle_notch = 0
	target_speed_kmh = 0.0
	target_speed_mps = 0.0
	if current_speed_kmh > 0.5:
		_set_travel_state(STATE_DECELERATING)
	else:
		_set_travel_state(STATE_STATIONARY)
	telemetry_changed.emit(get_telemetry())


func set_speed_tier(tier_id: String) -> void:
	if not BalanceScript.SPEED_TIERS.has(tier_id):
		return
	speed_tier = tier_id
	_update_target_speed()
	telemetry_changed.emit(get_telemetry())


func depart_route(enable_supervised_cruise: bool = true) -> Dictionary:
	if not has_active_route():
		return {"ok": false, "reason": tr("LOCO_ERR_NO_DEST")}
	if scavenging_manager_ref != null and bool(scavenging_manager_ref.is_expedition_active()):
		return {"ok": false, "reason": tr("LOCO_ERR_SURVIVOR_AWAY")}
	if fuel_liters <= 0.5:
		_set_travel_state(STATE_OUT_OF_FUEL)
		return {"ok": false, "reason": tr("LOCO_WARN_NO_FUEL")}
	var mech := get_mechanical_state()
	if not bool(mech["can_depart"]):
		_set_travel_state(STATE_MECH_FAILURE)
		return {"ok": false, "reason": tr("LOCO_WARN_BREAKDOWN")}

	# V0.6.1 City Departure Gate when departing a parked City (minimum route fuel, Engine >= 40%, City blocker cleared)
	var at_city_origin := (current_segment_idx == 0 and segment_progress_km < 0.05)
	if at_city_origin and city_manager_ref != null and railway_network_ref != null:
		var cur_city_id := str(railway_network_ref.current_location_id)
		var gate: Dictionary = city_manager_ref.evaluate_departure_gate(
			cur_city_id, selected_destination_id, railway_network_ref, self, null, scavenging_manager_ref
		)
		if not bool(gate.get("ok", false)):
			return {"ok": false, "reason": str(gate.get("reason", tr("CITY_READY_BLOCKED")))}

	if enable_supervised_cruise:
		var cc := can_enable_supervised_cruise()
		if not bool(cc["ok"]):
			return cc
		supervised_cruise_active = true
	else:
		supervised_cruise_active = false

	engine_started = true
	brake_engaged = false
	_prep_timer = 0.35
	_set_travel_state(STATE_PREPARING)
	station_state = "Departing"
	_update_target_speed()
	var seg := get_current_segment()
	if not seg.is_empty():
		segment_entered.emit(str(seg["from"]), str(seg["to"]), str(seg.get("biome_id", "rail_infra")))
	telemetry_changed.emit(get_telemetry())
	return {"ok": true, "reason": ""}


func request_station_stop() -> void:
	brake_engaged = true
	supervised_cruise_active = false
	throttle_notch = 0
	target_speed_kmh = 0.0
	target_speed_mps = 0.0
	if current_speed_kmh > 0.5:
		_set_travel_state(STATE_DECELERATING)
		station_state = "BrakingForStation"
	else:
		current_speed_kmh = 0.0
		current_speed_mps = 0.0
		_set_travel_state(STATE_STATIONARY)
		station_state = "Docked"
	telemetry_changed.emit(get_telemetry())


func engage_emergency_brake() -> void:
	brake_engaged = true
	supervised_cruise_active = false
	throttle_notch = 0
	target_speed_kmh = 0.0
	target_speed_mps = 0.0
	if current_speed_kmh > 5.0:
		var pen := float(balance.emergency_brake_wear_penalty) if balance else 4.5
		engine_condition = maxf(0.0, engine_condition - pen)
	_set_travel_state(STATE_EMERGENCY_STOP)
	station_state = "BrakingForStation" if current_speed_kmh > 0.5 else "Docked"
	telemetry_changed.emit(get_telemetry())


func trigger_mechanical_failure(damage_amount: float = 12.0) -> void:
	engine_condition = clampf(engine_condition - damage_amount, 0.0, 100.0)
	brake_engaged = true
	supervised_cruise_active = false
	throttle_notch = 0
	target_speed_kmh = 0.0
	target_speed_mps = 0.0
	_set_travel_state(STATE_MECH_FAILURE)
	travel_incident.emit("mechanical_failure", {"engine_condition": engine_condition})
	telemetry_changed.emit(get_telemetry())


func set_headlights(enabled: bool) -> void:
	if headlights_on == enabled:
		return
	headlights_on = enabled
	headlights_changed.emit(headlights_on)
	telemetry_changed.emit(get_telemetry())


func toggle_headlights() -> void:
	set_headlights(not headlights_on)


func repair_engine(amount: float = 18.0) -> void:
	engine_condition = clampf(engine_condition + amount, 0.0, 100.0)
	if travel_state == STATE_MECH_FAILURE and engine_condition >= 20.0:
		_set_travel_state(STATE_STATIONARY)
	telemetry_changed.emit(get_telemetry())


func service_engine_maintenance(amount: float = 10.0) -> void:
	engine_condition = clampf(engine_condition + amount, 0.0, 100.0)
	maintenance_freshness_km = minf(120.0, maintenance_freshness_km + 55.0)
	if travel_state == STATE_MECH_FAILURE and engine_condition >= 20.0:
		_set_travel_state(STATE_STATIONARY)
	telemetry_changed.emit(get_telemetry())


func stabilize_electrical(amount: float = 18.0) -> void:
	electrical_health = clampf(electrical_health + amount, 0.0, 100.0)
	telemetry_changed.emit(get_telemetry())


func refuel(liters: float) -> float:
	if liters <= 0.0:
		return 0.0
	var before := fuel_liters
	fuel_liters = clampf(fuel_liters + liters, 0.0, fuel_capacity)
	if travel_state == STATE_OUT_OF_FUEL and fuel_liters > 1.0:
		_set_travel_state(STATE_STATIONARY)
	telemetry_changed.emit(get_telemetry())
	return fuel_liters - before


# Backward-compatible helpers for legacy stations/tests
func set_throttle_notch(notch: int) -> void:
	var n := clampi(notch, 0, 4)
	if n == 0:
		request_station_stop()
		return
	var tiers := ["economy", "normal", "fast", "max"]
	speed_tier = tiers[n - 1]
	if has_active_route():
		depart_route(true)
	else:
		# Allow engine warm-up / local throttle feedback if no route yet
		throttle_notch = n
		_update_target_speed()
		telemetry_changed.emit(get_telemetry())


func adjust_throttle(delta_notch: int) -> void:
	set_throttle_notch(throttle_notch + delta_notch)


func _set_travel_state(new_state: String) -> void:
	if travel_state == new_state:
		return
	travel_state = new_state
	travel_state_changed.emit(travel_state)


func _update_target_speed() -> void:
	var mech := get_mechanical_state()
	if brake_engaged or not engine_started or fuel_liters <= 0.05 or not bool(mech["can_depart"]) or not has_active_route():
		target_speed_kmh = 0.0
		throttle_notch = 0
	else:
		var tier: Dictionary = BalanceScript.get_speed_tier(speed_tier)
		var base_kmh := float(tier["kmh"])
		var capped := base_kmh * float(mech["speed_cap_mult"])
		var rem_km := get_remaining_route_km()
		var decel_d := float(balance.arrival_decel_distance_km) if balance else 1.2
		if rem_km <= decel_d:
			var frac := clampf(rem_km / maxf(0.1, decel_d), 0.12, 1.0)
			target_speed_kmh = capped * frac
		else:
			target_speed_kmh = capped
		throttle_notch = BalanceScript.SPEED_TIER_ORDER.find(speed_tier) + 1
	target_speed_mps = target_speed_kmh / 3.6


# Primary V0.5.0 clock-synchronized travel simulation step.
# Called ONCE per frame with actual elapsed game_hours_delta from DayNightCycle (zero double simulation!).
func step_travel(real_delta: float, game_hours_delta: float, survivor_profile: Resource = null, network_mgr: Node = null) -> void:
	if real_delta <= 0.0:
		return
	if balance == null:
		balance = BalanceScript.new()

	var mech_skill := int(survivor_profile.skill_mechanics) if survivor_profile != null else 50
	var mech := get_mechanical_state()

	# Preparing departure brief transition
	if travel_state == STATE_PREPARING:
		_prep_timer -= real_delta
		if _prep_timer <= 0.0:
			_set_travel_state(STATE_ACCELERATING)

	_update_target_speed()

	# Emergency braking uses fast real-time pneumatic deceleration
	if travel_state == STATE_EMERGENCY_STOP:
		current_speed_kmh = maxf(0.0, current_speed_kmh - float(balance.emergency_brake_kmh_per_sec) * real_delta)
		current_speed_mps = current_speed_kmh / 3.6
		if current_speed_kmh <= 0.05:
			current_speed_kmh = 0.0
			current_speed_mps = 0.0
			station_state = "Docked"
		_tick_emit(real_delta)
		return

	if game_hours_delta <= 0.0:
		_tick_emit(real_delta)
		return

	# Check fuel & breakdown failures while active
	if engine_started and fuel_liters <= 0.05:
		fuel_liters = 0.0
		engine_started = false
		supervised_cruise_active = false
		brake_engaged = true
		target_speed_kmh = 0.0
		if travel_state != STATE_OUT_OF_FUEL:
			_set_travel_state(STATE_OUT_OF_FUEL)
			travel_incident.emit("out_of_fuel", {"remaining_km": get_remaining_route_km()})
	elif engine_started and not bool(mech["can_depart"]):
		engine_started = false
		supervised_cruise_active = false
		brake_engaged = true
		target_speed_kmh = 0.0
		if travel_state != STATE_MECH_FAILURE:
			_set_travel_state(STATE_MECH_FAILURE)
			travel_incident.emit("mechanical_failure", {"engine_condition": engine_condition})
	elif supervised_cruise_active and not bool(can_enable_supervised_cruise()["ok"]):
		# Disengage cruise control automatically if condition drops below safe supervision threshold
		supervised_cruise_active = false
		brake_engaged = true
		target_speed_kmh = 0.0
		_set_travel_state(STATE_DECELERATING)
		travel_incident.emit("cruise_disengaged", {"engine_condition": engine_condition, "electrical_health": electrical_health})

	# Speed integration synchronized with game hours
	var accelerating := false
	if current_speed_kmh < target_speed_kmh:
		accelerating = true
		current_speed_kmh = minf(target_speed_kmh, current_speed_kmh + float(balance.accel_kmh_per_game_hour) * game_hours_delta)
	elif current_speed_kmh > target_speed_kmh:
		current_speed_kmh = maxf(target_speed_kmh, current_speed_kmh - float(balance.decel_kmh_per_game_hour) * game_hours_delta)
	current_speed_mps = current_speed_kmh / 3.6

	# Idle fuel consumption when engine is running at standstill
	if engine_started and current_speed_kmh <= 0.5 and fuel_liters > 0.0:
		var idle_burn := float(balance.idle_fuel_l_per_game_hour) * float(mech["fuel_mult"]) * game_hours_delta
		fuel_liters = maxf(0.0, fuel_liters - idle_burn)

	# Active route distance, fuel, wear, and segment progression
	if has_active_route() and current_speed_kmh > 0.1:
		var rem_before := get_remaining_route_km()
		var dist_km := minf(rem_before, current_speed_kmh * game_hours_delta)
		if dist_km > 0.0:
			# Fuel consumption depends on distance, speed tier, engine condition, acceleration, and mechanic skill
			var base_fuel := BalanceScript.estimate_fuel_for_distance(dist_km, speed_tier, engine_condition, mech_skill)
			if accelerating:
				base_fuel *= float(balance.accel_fuel_multiplier)
			fuel_liters = maxf(0.0, fuel_liters - base_fuel)

			# Mechanical & electrical wear
			var tier: Dictionary = BalanceScript.get_speed_tier(speed_tier)
			var maint_mult := float(balance.maintenance_wear_reduction) if maintenance_freshness_km > 0.0 else 1.0
			var wear_eng := dist_km * float(tier["wear_per_km"]) * float(mech["wear_mult"]) * maint_mult
			var wear_elec := dist_km * float(tier["elec_wear_per_km"]) * maint_mult
			engine_condition = maxf(0.0, engine_condition - wear_eng)
			electrical_health = maxf(0.0, electrical_health - wear_elec)
			maintenance_freshness_km = maxf(0.0, maintenance_freshness_km - dist_km)

			# Advance route progress cleanly without overshooting
			_advance_route_distance(dist_km, network_mgr)
			travel_distance_tick.emit(dist_km, current_route_traveled_km)

			# Minor/serious fault chance of temporary interruption
			if str(mech["id"]) == "minor_fault" or str(mech["id"]) == "serious_fault":
				_minor_fault_dist_accum += dist_km
				var thresh := 14.0 if str(mech["id"]) == "serious_fault" else 28.0
				if _minor_fault_dist_accum >= thresh:
					_minor_fault_dist_accum = 0.0
					trigger_mechanical_failure(4.0)
					_tick_emit(real_delta)
					return

		# State transitions during active motion
		var rem_after := get_remaining_route_km()
		if rem_after <= 0.02:
			_complete_arrival()
		elif rem_after <= float(balance.arrival_decel_distance_km):
			_set_travel_state(STATE_ARRIVING)
			station_state = "BrakingForStation"
		elif brake_engaged:
			_set_travel_state(STATE_DECELERATING)
			station_state = "BrakingForStation"
		elif accelerating and (target_speed_kmh - current_speed_kmh) > 2.5:
			_set_travel_state(STATE_ACCELERATING)
			station_state = "Departing"
		else:
			_set_travel_state(STATE_TRAVELING)
			station_state = "Cruising"
	else:
		if current_speed_kmh <= 0.05:
			current_speed_kmh = 0.0
			current_speed_mps = 0.0
			station_state = "Docked"
			if travel_state in [STATE_DECELERATING, STATE_ARRIVING, STATE_ACCELERATING, STATE_TRAVELING]:
				_set_travel_state(STATE_STATIONARY)

	_tick_emit(real_delta)


func _advance_route_distance(dist_km: float, network_mgr: Node) -> void:
	var rem := dist_km
	while rem > 0.0001 and current_segment_idx < active_segments.size():
		var seg: Dictionary = active_segments[current_segment_idx]
		var seg_len := float(seg.get("distance_km", 0.0))
		var left_in_seg := maxf(0.0, seg_len - segment_progress_km)
		if rem >= left_in_seg - 0.0001:
			rem -= left_in_seg
			current_route_traveled_km += left_in_seg
			total_distance_traveled_km += left_in_seg
			segment_progress_km = seg_len
			if current_segment_idx < active_segments.size() - 1:
				# Passing an intermediate junction along multi-hop route
				var next_seg: Dictionary = active_segments[current_segment_idx + 1]
				if network_mgr != null and network_mgr.is_edge_blocked(str(next_seg["from"]), str(next_seg["to"])):
					# Route ahead became blocked! Halt safely.
					brake_engaged = true
					supervised_cruise_active = false
					current_speed_kmh = 0.0
					current_speed_mps = 0.0
					_set_travel_state(STATE_EMERGENCY_STOP)
					travel_incident.emit("blocked_track", next_seg)
					return
				current_segment_idx += 1
				segment_progress_km = 0.0
				segment_entered.emit(str(next_seg["from"]), str(next_seg["to"]), str(next_seg.get("biome_id", "rail_infra")))
			else:
				break
		else:
			segment_progress_km += rem
			current_route_traveled_km += rem
			total_distance_traveled_km += rem
			rem = 0.0


func _complete_arrival() -> void:
	var dest := selected_destination_id
	var dist := current_route_traveled_km
	current_speed_kmh = 0.0
	current_speed_mps = 0.0
	target_speed_kmh = 0.0
	target_speed_mps = 0.0
	throttle_notch = 0
	brake_engaged = true
	supervised_cruise_active = false
	station_state = "Docked"
	active_route_path.clear()
	active_segments.clear()
	current_segment_idx = 0
	segment_progress_km = 0.0
	selected_destination_id = ""
	current_route_traveled_km = 0.0
	_set_travel_state(STATE_STATIONARY)
	telemetry_changed.emit(get_telemetry())
	if dest != "":
		arrived_at_location.emit(dest, dist)


# Legacy wrapper kept for safety
func step(delta: float, time_scale: float = 1.0) -> void:
	var gh := delta * (1.0 / 30.0) * maxf(0.0, time_scale)
	step_travel(delta, gh, null, null)


func _tick_emit(delta: float) -> void:
	_emit_accum += delta
	if _emit_accum >= 0.35:
		_emit_accum = 0.0
		telemetry_changed.emit(get_telemetry())


func get_telemetry(mech_skill: int = 50) -> Dictionary:
	var mech := get_mechanical_state()
	var seg := get_current_segment()
	return {
		"travel_state": travel_state,
		"engine_started": engine_started,
		"supervised_cruise": supervised_cruise_active,
		"speed_tier": speed_tier,
		"throttle_notch": throttle_notch,
		"brake_engaged": brake_engaged,
		"speed_mps": current_speed_mps,
		"speed_kmh": current_speed_kmh,
		"target_speed_mps": target_speed_mps,
		"target_speed_kmh": target_speed_kmh,
		"fuel_liters": fuel_liters,
		"fuel_capacity": fuel_capacity,
		"fuel_pct": (fuel_liters / maxf(1.0, fuel_capacity)) * 100.0,
		"estimated_range_km": get_estimated_range_km(mech_skill),
		"engine_condition": engine_condition,
		"mechanical_state_id": str(mech["id"]),
		"mechanical_state_tr": str(mech["tr_key"]),
		"electrical_health": electrical_health,
		"electrical_load_pct": electrical_load_pct,
		"headlights_on": headlights_on,
		"station_state": station_state,
		"destination_id": selected_destination_id,
		"remaining_route_km": get_remaining_route_km(),
		"eta_hours": get_estimated_arrival_hours(),
		"total_distance_km": total_distance_traveled_km,
		"current_segment": seg,
		"warnings": get_active_warnings(),
	}


func export_save_data() -> Dictionary:
	return {
		"travel_state": travel_state,
		"engine_started": engine_started,
		"supervised_cruise_active": supervised_cruise_active,
		"speed_tier": speed_tier,
		"throttle_notch": throttle_notch,
		"brake_engaged": brake_engaged,
		"current_speed_kmh": current_speed_kmh,
		"current_speed_mps": current_speed_mps,
		"fuel_liters": fuel_liters,
		"fuel_capacity": fuel_capacity,
		"engine_condition": engine_condition,
		"electrical_health": electrical_health,
		"headlights_on": headlights_on,
		"station_state": station_state,
		"maintenance_freshness_km": maintenance_freshness_km,
		"active_route_path": active_route_path.duplicate(),
		"active_segments": active_segments.duplicate(true),
		"current_segment_idx": current_segment_idx,
		"segment_progress_km": segment_progress_km,
		"selected_destination_id": selected_destination_id,
		"current_route_traveled_km": current_route_traveled_km,
		"total_distance_traveled_km": total_distance_traveled_km,
	}


func import_save_data(data: Dictionary) -> void:
	reset_for_new_game()
	if data.is_empty():
		return
	travel_state = str(data.get("travel_state", STATE_STATIONARY))
	engine_started = bool(data.get("engine_started", false))
	supervised_cruise_active = bool(data.get("supervised_cruise_active", false))
	speed_tier = str(data.get("speed_tier", "normal"))
	if not BalanceScript.SPEED_TIERS.has(speed_tier):
		speed_tier = "normal"
	brake_engaged = bool(data.get("brake_engaged", true))
	if data.has("current_speed_kmh"):
		current_speed_kmh = clampf(float(data.get("current_speed_kmh", 0.0)), 0.0, MAX_SPEED_KMH)
	else:
		# V0.4.3 migration from mps
		current_speed_kmh = clampf(float(data.get("current_speed_mps", 0.0)) * 3.6, 0.0, MAX_SPEED_KMH)
	current_speed_mps = current_speed_kmh / 3.6
	fuel_capacity = maxf(100.0, float(data.get("fuel_capacity", 400.0)))
	# Clamp migrated v0.4.3 650L saves safely into capacity or expand smoothly
	var raw_fuel := float(data.get("fuel_liters", 160.0))
	fuel_liters = clampf(raw_fuel, 0.0, fuel_capacity)
	engine_condition = clampf(float(data.get("engine_condition", 86.0)), 0.0, 100.0)
	electrical_health = clampf(float(data.get("electrical_health", 92.0)), 0.0, 100.0)
	headlights_on = bool(data.get("headlights_on", true))
	station_state = str(data.get("station_state", "Docked"))
	maintenance_freshness_km = maxf(0.0, float(data.get("maintenance_freshness_km", 0.0)))
	selected_destination_id = str(data.get("selected_destination_id", ""))
	current_segment_idx = maxi(0, int(data.get("current_segment_idx", 0)))
	segment_progress_km = maxf(0.0, float(data.get("segment_progress_km", 0.0)))
	current_route_traveled_km = maxf(0.0, float(data.get("current_route_traveled_km", 0.0)))
	total_distance_traveled_km = maxf(0.0, float(data.get("total_distance_traveled_km", 0.0)))

	active_route_path.clear()
	if typeof(data.get("active_route_path")) == TYPE_ARRAY:
		for p in data["active_route_path"]:
			active_route_path.append(str(p))
	active_segments.clear()
	if typeof(data.get("active_segments")) == TYPE_ARRAY:
		for s in data["active_segments"]:
			if typeof(s) == TYPE_DICTIONARY:
				active_segments.append((s as Dictionary).duplicate(true))
	if current_segment_idx >= active_segments.size():
		current_segment_idx = maxi(0, active_segments.size() - 1)
	if active_segments.is_empty():
		selected_destination_id = ""
		if travel_state in [STATE_ACCELERATING, STATE_TRAVELING, STATE_ARRIVING]:
			travel_state = STATE_STATIONARY
			current_speed_kmh = 0.0
			current_speed_mps = 0.0
	_update_target_speed()
	headlights_changed.emit(headlights_on)
	telemetry_changed.emit(get_telemetry())
