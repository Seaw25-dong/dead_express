class_name JourneyBalance
extends Resource

# Centralized configurable gameplay balance resource for DEAD EXPRESS V0.5.0.
# All travel, fuel, mechanical wear, scavenging, event, and settlement balance
# constants live here rather than being scattered across gameplay scripts.

# --- Locomotive Speed Tiers (km/h) ---
const SPEED_TIER_ORDER: Array[String] = ["economy", "normal", "fast", "max"]
const SPEED_TIERS: Dictionary = {
	"economy": {
		"id": "economy",
		"kmh": 25.0,
		"min_kmh": 20.0,
		"max_kmh": 30.0,
		"fuel_l_per_km": 1.10,
		"wear_per_km": 0.08,
		"elec_wear_per_km": 0.04,
		"tr_key": "SPEED_ECONOMY",
	},
	"normal": {
		"id": "normal",
		"kmh": 40.0,
		"min_kmh": 35.0,
		"max_kmh": 45.0,
		"fuel_l_per_km": 1.45,
		"wear_per_km": 0.14,
		"elec_wear_per_km": 0.07,
		"tr_key": "SPEED_NORMAL",
	},
	"fast": {
		"id": "fast",
		"kmh": 60.0,
		"min_kmh": 55.0,
		"max_kmh": 65.0,
		"fuel_l_per_km": 2.05,
		"wear_per_km": 0.25,
		"elec_wear_per_km": 0.12,
		"tr_key": "SPEED_FAST",
	},
	"max": {
		"id": "max",
		"kmh": 80.0,
		"min_kmh": 75.0,
		"max_kmh": 80.0,
		"fuel_l_per_km": 2.85,
		"wear_per_km": 0.42,
		"elec_wear_per_km": 0.18,
		"tr_key": "SPEED_MAX",
	},
}

# --- Acceleration, Deceleration & Idle ---
@export var accel_kmh_per_game_hour: float = 280.0
@export var decel_kmh_per_game_hour: float = 340.0
@export var emergency_brake_kmh_per_sec: float = 26.0
@export var arrival_decel_distance_km: float = 1.2
@export var idle_fuel_l_per_game_hour: float = 2.8
@export var accel_fuel_multiplier: float = 1.35
@export var emergency_brake_wear_penalty: float = 4.5
@export var starting_fuel_liters: float = 160.0
@export var fuel_capacity_liters: float = 400.0
@export var jerrycan_fuel_liters: float = 50.0

# --- Mechanical Condition Thresholds (0..100%) ---
# normal: >= 80, reduced_efficiency: 60..79, minor_fault: 40..59, serious_fault: 15..39, breakdown: < 15
@export var mech_threshold_normal: float = 80.0
@export var mech_threshold_reduced: float = 60.0
@export var mech_threshold_minor: float = 40.0
@export var mech_threshold_serious: float = 15.0
@export var min_cruise_engine_condition: float = 40.0
@export var min_cruise_electrical_health: float = 30.0

# --- Repair Efficiency ---
@export var base_engine_repair_gain: float = 18.0
@export var tomasz_repair_efficiency_mult: float = 1.40
@export var base_electrical_repair_gain: float = 20.0
@export var maintenance_wear_reduction: float = 0.78  # After servicing engine

# --- Scavenging Expedition Balance ---
const EXPEDITION_DURATIONS: Dictionary = {
	"quick": {
		"id": "quick",
		"hours": 1.0,
		"yield_mult": 0.68,
		"risk_mult": 0.72,
		"fatigue_cost": 9.0,
		"hunger_cost": 4.5,
		"thirst_cost": 6.0,
		"tr_key": "EXP_DUR_QUICK",
	},
	"standard": {
		"id": "standard",
		"hours": 2.0,
		"yield_mult": 1.00,
		"risk_mult": 1.00,
		"fatigue_cost": 18.0,
		"hunger_cost": 9.5,
		"thirst_cost": 12.0,
		"tr_key": "EXP_DUR_STANDARD",
	},
	"extended": {
		"id": "extended",
		"hours": 4.0,
		"yield_mult": 1.48,
		"risk_mult": 1.55,
		"fatigue_cost": 34.0,
		"hunger_cost": 18.0,
		"thirst_cost": 22.0,
		"tr_key": "EXP_DUR_EXTENDED",
	},
}

const EXPEDITION_EQUIPMENT_BONUSES: Dictionary = {
	"backpack": {"carry_kg": 6.0, "yield_bonus": 0.12, "danger_reduction": 0.0, "consume_chance": 0.0},
	"flashlight": {"carry_kg": 0.0, "yield_bonus": 0.16, "danger_reduction": 0.14, "consume_chance": 0.0},
	"field_medkit": {"carry_kg": 0.0, "yield_bonus": 0.0, "danger_reduction": 0.18, "injury_reduction": 0.45, "consume_on_injury": true},
	"clean_water_bottle": {"carry_kg": 0.0, "yield_bonus": 0.04, "danger_reduction": 0.0, "fatigue_reduction": 0.25, "thirst_reduction": 0.65, "consume_chance": 0.85},
	"mechanical_tools": {"carry_kg": 0.0, "yield_bonus": 0.22, "danger_reduction": 0.04, "mech_loot_bonus": 0.35, "consume_chance": 0.0},
	"railway_wrench": {"carry_kg": 0.0, "yield_bonus": 0.14, "danger_reduction": 0.08, "mech_loot_bonus": 0.25, "consume_chance": 0.0},
	"crowbar": {"carry_kg": 0.0, "yield_bonus": 0.16, "danger_reduction": 0.14, "mech_loot_bonus": 0.15, "consume_chance": 0.0},
	"empty_jerrycan": {"carry_kg": 0.0, "yield_bonus": 0.10, "danger_reduction": 0.0, "mech_loot_bonus": 0.10, "consume_chance": 0.0},
	"lockpick": {"carry_kg": 0.0, "yield_bonus": 0.14, "danger_reduction": 0.05, "mech_loot_bonus": 0.05, "consume_chance": 0.35},
}

# --- Event Frequencies ---
@export var travel_event_min_km: float = 9.0
@export var travel_event_chance_per_km: float = 0.032
@export var scavenging_event_chance: float = 0.72
@export var station_radio_event_chance: float = 0.65

# --- Settlement Preparation Targets (100-Day Campaign) ---
@export var campaign_deadline_days: int = 100
const SETTLEMENT_REQUIREMENTS: Array[Dictionary] = [
	{"id": "survivors", "tr_key": "SETTLE_REQ_SURVIVORS", "target": 4, "item_ids": [], "planned_future": false, "note_key": ""},
	{"id": "construction_materials", "tr_key": "SETTLE_REQ_CONSTRUCT", "target": 40, "item_ids": ["construction_materials", "scrap_materials"], "planned_future": false},
	{"id": "mechanical_equipment", "tr_key": "SETTLE_REQ_MECH", "target": 25, "item_ids": ["mechanical_parts", "mechanical_tools"], "planned_future": false},
	{"id": "medical_supplies", "tr_key": "SETTLE_REQ_MED", "target": 15, "item_ids": ["field_medkit"], "planned_future": false},
	{"id": "food_reserves", "tr_key": "SETTLE_REQ_FOOD", "target": 30, "item_ids": ["canned_ration", "raw_ingredients"], "planned_future": false},
	{"id": "water_reserves", "tr_key": "SETTLE_REQ_WATER", "target": 30, "item_ids": ["clean_water_bottle"], "planned_future": false},
	{"id": "seeds", "tr_key": "SETTLE_REQ_SEEDS", "target": 12, "item_ids": ["seeds"], "planned_future": false},
	{"id": "electrical_equipment", "tr_key": "SETTLE_REQ_ELEC", "target": 16, "item_ids": ["electrical_components"], "planned_future": false},
	{"id": "essential_tech", "tr_key": "SETTLE_REQ_TECH", "target": 4, "item_ids": ["settlement_tech"], "planned_future": false},
	{"id": "settlement_site", "tr_key": "SETTLE_REQ_SITE", "target": 1, "item_ids": [], "planned_future": false, "note_key": ""},
]


static func get_speed_tier(tier_id: String) -> Dictionary:
	return SPEED_TIERS.get(tier_id, SPEED_TIERS["normal"])


static func get_mechanical_state(engine_condition: float) -> Dictionary:
	if engine_condition >= 80.0:
		return {"id": "normal", "tr_key": "MECH_NORMAL", "speed_cap_mult": 1.00, "fuel_mult": 1.00, "wear_mult": 1.00, "cruise_ok": true, "can_depart": true}
	elif engine_condition >= 60.0:
		return {"id": "reduced_efficiency", "tr_key": "MECH_REDUCED", "speed_cap_mult": 0.88, "fuel_mult": 1.18, "wear_mult": 1.18, "cruise_ok": true, "can_depart": true}
	elif engine_condition >= 40.0:
		return {"id": "minor_fault", "tr_key": "MECH_MINOR_FAULT", "speed_cap_mult": 0.72, "fuel_mult": 1.38, "wear_mult": 1.42, "cruise_ok": true, "can_depart": true}
	elif engine_condition >= 15.0:
		return {"id": "serious_fault", "tr_key": "MECH_SERIOUS_FAULT", "speed_cap_mult": 0.45, "fuel_mult": 1.68, "wear_mult": 1.85, "cruise_ok": false, "can_depart": true}
	return {"id": "breakdown", "tr_key": "MECH_BREAKDOWN", "speed_cap_mult": 0.0, "fuel_mult": 2.0, "wear_mult": 2.0, "cruise_ok": false, "can_depart": false}


static func estimate_fuel_for_distance(distance_km: float, tier_id: String, engine_condition: float, mech_skill: int = 50) -> float:
	if distance_km <= 0.0:
		return 0.0
	var tier: Dictionary = get_speed_tier(tier_id)
	var mech: Dictionary = get_mechanical_state(engine_condition)
	var skill_mult := lerpf(1.06, 0.86, clampf(float(mech_skill) / 100.0, 0.0, 1.0))
	return distance_km * float(tier["fuel_l_per_km"]) * float(mech["fuel_mult"]) * skill_mult


static func estimate_travel_hours(distance_km: float, tier_id: String, engine_condition: float) -> float:
	if distance_km <= 0.0:
		return 0.0
	var tier: Dictionary = get_speed_tier(tier_id)
	var mech: Dictionary = get_mechanical_state(engine_condition)
	var eff_speed := maxf(8.0, float(tier["kmh"]) * maxf(0.35, float(mech["speed_cap_mult"])))
	return distance_km / eff_speed
