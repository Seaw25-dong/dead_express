extends Node

# Dynamic Power Grid, Auxiliary Generators, Cabin Heating & Cold Weather Manager (DEAD EXPRESS V0.6.0).
# Replaces static electrical_load_pct (58%) and unused generator.power_kw (2.5) with live supply/demand simulation,
# overload consequences (>100% -> faster electrical wear & -50% non-essential station efficiency),
# and biome/weather/night interior cabin temperature driving survivor hypothermia risk.

signal utilities_changed
signal overload_changed(is_overloaded: bool, load_pct: float)

const Catalog := preload("res://data/construction_catalog.gd")

const HEATING_DRAW_KW := {
	"off": 0.0,
	"eco": 1.10,
	"high": 2.40,
}

const HEATING_TEMP_GAIN_C := {
	"off": 0.0,
	"eco": 12.0,
	"high": 27.5,
}

var heating_mode: String = "eco"       # "off" | "eco" | "high"
var generators_master_on: bool = true

var supply_kw: float = 3.2
var demand_kw: float = 1.6
var electrical_load_pct: float = 50.0
var is_overloaded: bool = false
var active_generator_count: int = 0

var exterior_temp_c: float = 5.0
var cabin_temp_c: float = 16.5
var large_stove_heat_bonus_c: float = 0.0
var electrical_fault_active: bool = false


func reset_for_new_game() -> void:
	heating_mode = "eco"
	generators_master_on = true
	supply_kw = 3.2
	demand_kw = 1.6
	electrical_load_pct = 50.0
	is_overloaded = false
	active_generator_count = 0
	exterior_temp_c = 5.0
	cabin_temp_c = 16.5
	electrical_fault_active = false
	utilities_changed.emit()


func set_heating_mode(mode: String, immediate_temp_sync: bool = false) -> void:
	if not HEATING_DRAW_KW.has(mode):
		return
	heating_mode = mode
	if immediate_temp_sync:
		cabin_temp_c = _compute_target_cabin_temp(false, false, 1.0)
	utilities_changed.emit()


func set_generators_master(enabled: bool, constr_mgr: Node = null) -> void:
	generators_master_on = enabled
	if constr_mgr != null and constr_mgr.has_method("set_all_generators_enabled"):
		constr_mgr.set_all_generators_enabled(enabled)
	utilities_changed.emit()


func get_station_efficiency_mult() -> float:
	if electrical_fault_active:
		return 0.0
	return 0.50 if is_overloaded else 1.0


func compute_exterior_temp(biome_env_id: String, weather_mode: String, phase_name: String) -> float:
	var base := 6.0
	match biome_env_id:
		"winter_landscape": base = -11.0
		"forest_railway", "flooded_railway_yard": base = 3.5
		"industrial_district", "fuel_depot": base = 5.0
		"ruined_city", "abandoned_station": base = 5.5
		"countryside": base = 7.0
	match weather_mode:
		"snow": base -= 6.5
		"storm": base -= 4.0
		"rain": base -= 2.5
		"fog": base -= 1.5
	match phase_name:
		"Night": base -= 6.0
		"Dawn", "Dusk": base -= 2.5
	return base


func step_utilities(
	game_hours: float,
	loco: Node,
	constr_mgr: Node,
	exterior_world: Node,
	day_night: Node,
	silent_running: bool = false,
	instant_temp: bool = false
) -> void:
	var eng_on: bool = (loco != null and bool(loco.engine_started) and float(loco.fuel_liters) > 0.05)
	var moving: bool = (loco != null and bool(loco.is_moving()))
	var elec_health: float = float(loco.electrical_health) if loco != null else 90.0

	# 1. Power Supply (kW)
	var loco_kw := 0.35 if silent_running else 1.15
	if eng_on and not silent_running:
		loco_kw = 3.20 * clampf(elec_health / 100.0, 0.35, 1.0)

	var gen_kw := 0.0
	var gen_fuel_burn_per_h := 0.0
	var active_gens := 0
	var stove_heat_bonus := large_stove_heat_bonus_c

	if constr_mgr != null:
		for uid in constr_mgr.instances.keys():
			var rec: Dictionary = constr_mgr.instances[uid]
			if str(rec.get("status", "")) != "completed" or float(rec.get("durability", 100.0)) <= 5.0:
				continue
			var iid := str(rec.get("item_id", ""))
			var lv := int(rec.get("upgrade_level", 1))
			if iid == "generator":
				var g_on := generators_master_on and bool(rec.get("generator_on", true)) and (not silent_running)
				if g_on and loco != null and float(loco.fuel_liters) > 0.05:
					active_gens += 1
					gen_kw += (4.0 if lv >= 2 else 2.5)
					gen_fuel_burn_per_h += (0.42 if lv >= 2 else 0.55)
			elif iid == "cooking_stove":
				stove_heat_bonus += (1.8 if lv >= 2 else 1.0)

	if game_hours > 0.0 and gen_fuel_burn_per_h > 0.0 and loco != null:
		loco.fuel_liters = maxf(0.0, float(loco.fuel_liters) - gen_fuel_burn_per_h * game_hours)

	active_generator_count = active_gens
	supply_kw = maxf(0.25, loco_kw + gen_kw)
	if electrical_fault_active:
		supply_kw = maxf(0.15, supply_kw * 0.35)

	# 2. Power Demand (kW)
	var draw := 0.45  # Living carriage baseline circuits
	if loco != null and bool(loco.headlights_on) and not silent_running:
		draw += 0.45
	draw += float(HEATING_DRAW_KW.get(heating_mode, 1.10)) if not silent_running else 0.0

	if constr_mgr != null:
		for uid in constr_mgr.instances.keys():
			var rec: Dictionary = constr_mgr.instances[uid]
			if str(rec.get("status", "")) != "completed" or float(rec.get("durability", 100.0)) <= 5.0:
				continue
			var def: Dictionary = Catalog.get_item(str(rec.get("item_id", "")))
			draw += float(def.get("power_draw_kw", 0.0))

	demand_kw = draw
	electrical_load_pct = (demand_kw / maxf(supply_kw, 0.1)) * 100.0
	if loco != null:
		loco.electrical_load_pct = clampf(electrical_load_pct, 0.0, 250.0)

	var prev_overload := is_overloaded
	is_overloaded = (electrical_load_pct > 100.0)
	if is_overloaded != prev_overload:
		overload_changed.emit(is_overloaded, electrical_load_pct)

	# Overload accelerates electrical wear
	if is_overloaded and game_hours > 0.0 and loco != null:
		var wear := 2.4 * (electrical_load_pct / 100.0) * game_hours
		loco.electrical_health = maxf(5.0, float(loco.electrical_health) - wear)

	# 3. Exterior & Interior Cabin Temperature
	var env_id := str(exterior_world.current_environment_id) if (exterior_world != null and "current_environment_id" in exterior_world) else "forest_railway"
	var wmode := str(exterior_world.weather_mode) if (exterior_world != null and "weather_mode" in exterior_world) else "rain"
	var ph := str(day_night.get_phase_name()) if day_night != null else "Overcast Day"
	exterior_temp_c = compute_exterior_temp(env_id, wmode, ph)

	var heat_power_eff := 0.50 if is_overloaded else (0.25 if silent_running else 1.0)
	if electrical_fault_active:
		heat_power_eff = 0.0
	elif elec_health < 20.0:
		heat_power_eff *= 0.55
	var target_cabin := _compute_target_cabin_temp(eng_on, moving, heat_power_eff) + stove_heat_bonus

	if instant_temp or game_hours <= 0.0:
		if instant_temp:
			cabin_temp_c = target_cabin
	else:
		var alpha := clampf(game_hours * 1.85, 0.0, 1.0)
		cabin_temp_c = lerpf(cabin_temp_c, target_cabin, alpha)


func _compute_target_cabin_temp(eng_on: bool, moving: bool, heat_power_eff: float) -> float:
	var insulation := 7.5
	var waste_heat := 7.5 if moving else (5.5 if eng_on else 0.0)
	var heater_gain := float(HEATING_TEMP_GAIN_C.get(heating_mode, 12.0)) * heat_power_eff
	return clampf(exterior_temp_c + insulation + waste_heat + heater_gain, -12.0, 26.0)


func export_save_data() -> Dictionary:
	return {
		"heating_mode": heating_mode,
		"generators_on": generators_master_on,
		"supply_kw": supply_kw,
		"demand_kw": demand_kw,
		"electrical_load_pct": electrical_load_pct,
		"exterior_temp_c": exterior_temp_c,
		"cabin_temp_c": cabin_temp_c,
	}


func import_save_data(data: Dictionary) -> void:
	reset_for_new_game()
	if data.is_empty():
		return
	var hm := str(data.get("heating_mode", "eco"))
	if HEATING_DRAW_KW.has(hm):
		heating_mode = hm
	generators_master_on = bool(data.get("generators_on", true))
	cabin_temp_c = float(data.get("cabin_temp_c", 16.5))
	exterior_temp_c = float(data.get("exterior_temp_c", 5.0))
	utilities_changed.emit()
