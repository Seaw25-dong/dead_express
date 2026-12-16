class_name SurvivorProfile
extends Resource

@export var id: String = ""
@export var display_name: String = ""
@export var short_name: String = ""
@export var gender: String = ""
@export var age: int = 30
@export var occupation: String = ""
@export var personality: String = ""
@export var biography: String = ""
@export var personal_quote: String = ""
@export var personal_objective: String = ""

@export var model_path: String = ""
@export var portrait_path: String = ""
@export var target_height_m: float = 1.74
@export var model_facing_yaw_deg: float = 90.0  # Rotates raw GLB so character faces +Z in local rig space

# Survival Skill Ratings (0..100) — all functionally drive gameplay efficiency
@export var skill_movement_speed: int = 75
@export var skill_survival: int = 80
@export var skill_mechanics: int = 50
@export var skill_cooking: int = 50
@export var skill_medicine: int = 50
@export var skill_mental_resilience: int = 70

# Display lists for UI & Journal
@export var special_abilities: PackedStringArray = PackedStringArray()
@export var weaknesses: PackedStringArray = PackedStringArray()
@export var starting_conditions: PackedStringArray = PackedStringArray()
@export var intro_slides: PackedStringArray = PackedStringArray()

# Functional gameplay modifiers
@export var run_speed_multiplier: float = 1.0
@export var repair_duration_multiplier: float = 1.0
@export var salvage_efficiency_bonus: float = 0.0
@export var cook_ingredient_multiplier: float = 1.0
@export var medicine_effectiveness_multiplier: float = 1.0
@export var supply_management_multiplier: float = 1.0
@export var carrying_capacity_kg: float = 20.0

# V0.6.0 Party, Moral Archetype, Combat/Guard & Specialization Modifiers
@export var personality_archetype: String = "pragmatic"  # "pragmatic" | "empathetic"
@export var morale_cruel_sensitivity: float = 1.0        # >1.0 suffers heavier morale penalty on cruel choices
@export var combat_defense_bonus: float = 0.0            # +0.0..+0.50 melee defense & guard effectiveness
@export var planter_yield_bonus: int = 0                 # Extra raw_ingredients yielded by vegetable_planter
@export var medical_station_bonus: float = 0.0           # Extra healing multiplier on medical_station
@export var visual_tint: Color = Color(1.0, 1.0, 1.0, 1.0)

# Starting survival stats (0..100 where higher = healthier/better, except infection 0=clean)
@export var start_health: float = 100.0
@export var start_satiety: float = 85.0
@export var start_hydration: float = 84.0
@export var start_energy: float = 86.0
@export var start_morale: float = 72.0
@export var start_infection: float = 0.0
@export var start_body_temp_c: float = 36.6

@export var starting_personal_items: Array[Dictionary] = []


func get_skills_dict() -> Dictionary:
	return {
		"movement_speed": skill_movement_speed,
		"survival": skill_survival,
		"mechanics": skill_mechanics,
		"cooking": skill_cooking,
		"medicine": skill_medicine,
		"mental_resilience": skill_mental_resilience,
	}


func get_walk_speed_mps() -> float:
	# 60/100 -> ~1.52 m/s, 90/100 -> ~1.88 m/s
	return 0.92 + (float(skill_movement_speed) / 100.0) * 1.06


func get_run_speed_mps() -> float:
	return get_walk_speed_mps() * 1.62 * run_speed_multiplier


func get_effective_action_duration(base_duration: float, action_category: String, energy_pct: float, satiety_pct: float, morale_pct: float) -> float:
	var mult := 1.0
	match action_category:
		"mechanics", "crafting", "engine", "electrical", "maintenance":
			mult *= repair_duration_multiplier
			mult *= lerpf(1.28, 0.78, float(skill_mechanics) / 100.0)
		"kitchen", "cooking":
			mult *= lerpf(1.30, 0.72, float(skill_cooking) / 100.0)
		"medical", "medicine":
			mult *= lerpf(1.25, 0.70, float(skill_medicine) / 100.0)
		"radio", "recon", "storage":
			mult *= lerpf(1.18, 0.80, float(skill_survival) / 100.0)

	# Low energy, low satiety, or low morale measurably slows down work
	if energy_pct < 35.0:
		mult *= lerpf(1.45, 1.0, clampf(energy_pct / 35.0, 0.0, 1.0))
	if satiety_pct < 30.0:
		mult *= lerpf(1.28, 1.0, clampf(satiety_pct / 30.0, 0.0, 1.0))
	if morale_pct < 35.0:
		mult *= lerpf(1.22, 1.0, clampf(morale_pct / 35.0, 0.0, 1.0))

	return maxf(1.2, base_duration * mult)
