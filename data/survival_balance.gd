class_name SurvivalBalance
extends Resource

# Configurable survival simulation balance resource (per in-game hour).
# Consistent value directions:
# - Health, Satiety, Hydration, Energy, Morale: 0 (critical) -> 100 (optimal)
# - Infection: 0 (clean) -> 100 (fatal)
# - Body Temperature: 34.0 C (hypothermia) .. 36.8 C (normal) .. 40.0 C (fever)

@export var satiety_decay_per_hour: float = 2.6
@export var hydration_decay_per_hour: float = 3.4
@export var energy_decay_per_hour: float = 2.9
@export var morale_rain_decay_per_hour: float = 0.45
@export var morale_night_decay_per_hour: float = 0.35

@export var starvation_health_loss_per_hour: float = 3.2
@export var dehydration_health_loss_per_hour: float = 4.5
@export var infection_health_loss_per_hour: float = 2.5
@export var cold_temp_drop_per_hour: float = 0.25
@export var warm_temp_recovery_per_hour: float = 0.45

@export var sleep_energy_gain: float = 36.0
@export var sleep_morale_gain: float = 8.0
@export var rest_energy_gain: float = 16.0
@export var rest_morale_gain: float = 10.0

@export var cooked_meal_satiety: float = 38.0
@export var cooked_meal_morale: float = 9.0
@export var raw_ration_satiety: float = 22.0
@export var clean_water_hydration: float = 36.0
@export var medicine_health_gain: float = 24.0
@export var medicine_infection_cure: float = 28.0
