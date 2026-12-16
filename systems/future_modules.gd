extends RefCounted

# Modular architecture scaffolding for DEAD EXPRESS V0.3.0+ expansion systems.


static func create_default_train_layout() -> Array[Dictionary]:
	# Train order: [Future Left Cars...] — [Double-Decker Living Car (0)] — [Locomotive (1)] ->
	return [
		{
			"slot_index": -1,
			"car_id": "expansion_rear_01",
			"car_type": "unassigned_coupler_left",
			"model_path": "res://assets/models/railway_living_car.glb",  # Preserved original single-floor car ready for future expansion
			"integrity": 0.0,
			"locked": true,
		},
		{
			"slot_index": 0,
			"car_id": "living_double_decker",
			"car_type": "double_decker_living",
			"model_path": "res://assets/models/double_decker_living_car.glb",
			"integrity": 100.0,
			"locked": false,
		},
		{
			"slot_index": 1,
			"car_id": "locomotive",
			"car_type": "diesel_locomotive",
			"model_path": "res://assets/models/locomotive.glb",
			"integrity": 92.0,
			"locked": false,
		},
	]


static func create_default_station_schedule() -> Dictionary:
	return {
		"next_station_name": "Krasny Junction (Ruined Depot)",
		"distance_km": 42.0,
		"eta_days": 2,
		"scavenge_risk": "Moderate",
		"active_expeditions": [],
	}


static func create_default_tech_and_settlement() -> Dictionary:
	return {
		"target_days": 100,
		"unlocked_techs": ["basic_heating", "water_boiling", "diesel_maintenance"],
		"planned_techs": ["solar_array", "hydroponics_car", "armored_bulkheads", "settlement_beacon"],
		"settlement_readiness_pct": 6.0,
	}


static func create_default_threat_state() -> Dictionary:
	return {
		"alert_level": "Quiet",
		"rear_door_barricade": 100.0,
		"front_door_barricade": 100.0,
		"last_attack_day": 0,
	}
