extends RefCounted

# Reusable factory for DEAD EXPRESS selectable survivor data resources.
# Keeps all character definitions centralized outside gameplay scripts.

const SurvivorProfileScript := preload("res://data/survivor_profile.gd")


static func get_all_profiles() -> Array[SurvivorProfile]:
	return [
		create_tomasz_kowalski(),
		create_elena_markovic(),
		create_viktor_novak(),
		create_maja_zielinska(),
	]


static func get_profile_by_id(profile_id: String) -> SurvivorProfile:
	for p in get_all_profiles():
		if p.id == profile_id:
			return p
	return create_tomasz_kowalski()


static func create_tomasz_kowalski() -> SurvivorProfile:
	var p: SurvivorProfile = SurvivorProfileScript.new()
	p.id = "tomasz_kowalski"
	p.display_name = "Tomasz Kowalski"
	p.short_name = "Tomasz"
	p.gender = "Male"
	p.age = 34
	p.occupation = "Former Railway Mechanic"
	p.personality = "Reserved, practical, resourceful"
	p.biography = "Tomasz maintained railway infrastructure before the outbreak. After losing contact with his family, he survived alone by repairing abandoned machinery and scavenging railway depots. He believes the train is humanity's last reliable lifeline."
	p.personal_quote = "\"As long as the engine keeps running, we still have a chance.\""
	p.personal_objective = "Keep the diesel locomotive running, gather supplies and survivors, and reach a safe settlement within 100 days."

	p.model_path = "res://assets/characters/tomasz_kowalski.glb"
	p.portrait_path = "res://assets/portraits/tomasz_portrait_mono.png"
	p.target_height_m = 1.36  # 12% scale reduction for realistic headroom & furniture proportion inside 1.66m deck
	p.model_facing_yaw_deg = 90.0

	p.skill_movement_speed = 90
	p.skill_survival = 85
	p.skill_mechanics = 95
	p.skill_cooking = 30
	p.skill_medicine = 40
	p.skill_mental_resilience = 70

	p.special_abilities = PackedStringArray([
		"Fast Runner: +20% running speed",
		"Experienced Mechanic: -30% repair duration",
		"Resourceful: Improved mechanical salvage efficiency",
	])
	p.weaknesses = PackedStringArray([
		"Poor cooking efficiency (+25% meal prep time, less nutrition)",
		"Lower social effectiveness",
		"Starts slightly fatigued (Energy 70%)",
	])
	p.starting_conditions = PackedStringArray([
		"Slightly Fatigued (Energy 70%)",
		"Carries Railway Wrench & Family Watch",
	])

	p.run_speed_multiplier = 1.20
	p.repair_duration_multiplier = 0.70
	p.salvage_efficiency_bonus = 0.30
	p.cook_ingredient_multiplier = 1.15
	p.medicine_effectiveness_multiplier = 0.88
	p.supply_management_multiplier = 1.00
	p.carrying_capacity_kg = 24.0
	p.personality_archetype = "pragmatic"
	p.morale_cruel_sensitivity = 0.85
	p.combat_defense_bonus = 0.20

	p.start_health = 96.0
	p.start_satiety = 84.0
	p.start_hydration = 82.0
	p.start_energy = 70.0  # Starts slightly fatigued
	p.start_morale = 68.0
	p.start_infection = 0.0
	p.start_body_temp_c = 36.6

	p.starting_personal_items = [
		{"id": "railway_wrench", "qty": 1},
		{"id": "family_watch", "qty": 1},
		{"id": "canned_ration", "qty": 1},
	]

	p.intro_slides = PackedStringArray([
		"Six months after the collapse, the cities fell silent and the highways turned into graveyards.",
		"Tomasz spent weeks rewiring an abandoned diesel locomotive and coupling a double-decker living car in a flooded railyard. Cold rain beats against the steel hull at 06:30 AM.",
		"The engine is idle. Before pulling out onto the dead rails, inspect the living carriage, check food and water, listen to the shortwave radio, and inspect the locomotive engine and fuel.",
		"Survive up to 100 days. Gather resources, rescue other survivors, and build a safe settlement at the end of the line.",
	])
	return p


static func create_elena_markovic() -> SurvivorProfile:
	var p: SurvivorProfile = SurvivorProfileScript.new()
	p.id = "elena_markovic"
	p.display_name = "Elena Markovic"
	p.short_name = "Elena"
	p.gender = "Female"
	p.age = 29
	p.occupation = "Former Field Medic"
	p.personality = "Compassionate, observant, resilient"
	p.biography = "Elena worked in emergency evacuation centers during the outbreak. She witnessed entire communities collapse because of shortages of food, medicine, and clean water. She wants to establish a settlement where survivors can live without fear."
	p.personal_quote = "\"Surviving means nothing if we leave everyone behind.\""
	p.personal_objective = "Preserve food, water, and medicine aboard the train, find other survivors, and build a lasting settlement within 100 days."

	p.model_path = "res://assets/characters/elena_markovic.glb"
	p.portrait_path = "res://assets/portraits/elena_portrait_mono.png"
	p.target_height_m = 1.29  # 12% scale reduction preserving realistic female proportions vs furniture & ceilings
	p.model_facing_yaw_deg = 90.0

	p.skill_movement_speed = 60
	p.skill_survival = 90
	p.skill_mechanics = 35
	p.skill_cooking = 95
	p.skill_medicine = 95
	p.skill_mental_resilience = 80

	p.special_abilities = PackedStringArray([
		"Experienced Cook: -25% meal ingredient consumption",
		"Field Medic: +35% medical treatment effectiveness",
		"Resource Manager: Improved supply management efficiency",
	])
	p.weaknesses = PackedStringArray([
		"Lower carrying capacity (16 kg)",
		"Slower mechanical repairs (+30% duration)",
		"Starts slightly hungry (Satiety 68%)",
	])
	p.starting_conditions = PackedStringArray([
		"Slightly Hungry (Satiety 68%)",
		"Carries Field Medkit & Evacuation Notes",
	])

	p.run_speed_multiplier = 1.00
	p.repair_duration_multiplier = 1.30
	p.salvage_efficiency_bonus = 0.0
	p.cook_ingredient_multiplier = 0.75
	p.medicine_effectiveness_multiplier = 1.35
	p.supply_management_multiplier = 1.25
	p.carrying_capacity_kg = 16.0
	p.personality_archetype = "empathetic"
	p.morale_cruel_sensitivity = 1.30
	p.combat_defense_bonus = 0.0
	p.medical_station_bonus = 0.15

	p.start_health = 98.0
	p.start_satiety = 68.0  # Starts slightly hungry
	p.start_hydration = 82.0
	p.start_energy = 84.0
	p.start_morale = 74.0
	p.start_infection = 0.0
	p.start_body_temp_c = 36.6

	p.starting_personal_items = [
		{"id": "field_medkit", "qty": 1},
		{"id": "evacuation_notebook", "qty": 1},
		{"id": "clean_water_bottle", "qty": 1},
	]

	p.intro_slides = PackedStringArray([
		"When the evacuation centers ran out of antibiotics and clean water, Elena watched entire districts fall apart in silence.",
		"She found shelter inside an abandoned two-level rail carriage coupled to an idling diesel locomotive. At 06:30 AM, rain drums against the iron roof.",
		"The train is still stationary. Check the living car's food and water reserves, tune the shortwave radio, inspect the locomotive's engine and fuel, and get moving.",
		"Survive up to 100 days. Stretch every ration, save whoever is still out there, and build a safe settlement.",
	])
	return p


static func create_viktor_novak() -> SurvivorProfile:
	var p: SurvivorProfile = SurvivorProfileScript.new()
	p.id = "viktor_novak"
	p.display_name = "Viktor Novak"
	p.short_name = "Viktor"
	p.gender = "Male"
	p.age = 46
	p.occupation = "Former Night Watchman"
	p.personality = "Stoic, vigilant, pragmatic"
	p.biography = "Viktor spent twenty years patrolling eastern freight yards on the graveyard shift. When the infection swept through the depots, he held the perimeter gates long enough for the last commuter cars to escape. Cold nights and howling hordes do not rattle him easily."
	p.personal_quote = "\"Lock the bulkheads first. We can argue about mercy in the morning.\""
	p.personal_objective = "Fortify the carriages against infected breaches, stand night watch, and keep the crew alive to Day 100."

	p.model_path = "res://assets/characters/tomasz_kowalski.glb"
	p.portrait_path = "res://assets/portraits/tomasz_portrait_mono.png"
	p.target_height_m = 1.39
	p.model_facing_yaw_deg = 90.0
	p.visual_tint = Color(0.74, 0.79, 0.85, 1.0)

	p.skill_movement_speed = 76
	p.skill_survival = 88
	p.skill_mechanics = 42
	p.skill_cooking = 26
	p.skill_medicine = 44
	p.skill_mental_resilience = 92

	p.special_abilities = PackedStringArray([
		"Veteran Watchman: +45% breach defense & night guard efficiency",
		"Iron Nerves: High morale resilience against storms & grim choices",
		"Heavy Prybar: Starts with Steel Crowbar for defense & scavenging",
	])
	p.weaknesses = PackedStringArray([
		"Slow Mechanic: +25% mechanical repair duration",
		"Poor Cook: +20% meal ingredient use & slower cooking",
		"Starts slightly bruised from holding a station gate (HP 88%)",
	])
	p.starting_conditions = PackedStringArray([
		"Lightly Bruised (Health 88%)",
		"Carries Steel Crowbar & Heavy Flashlight",
	])

	p.run_speed_multiplier = 1.05
	p.repair_duration_multiplier = 1.25
	p.salvage_efficiency_bonus = 0.10
	p.cook_ingredient_multiplier = 1.20
	p.medicine_effectiveness_multiplier = 0.92
	p.supply_management_multiplier = 1.00
	p.carrying_capacity_kg = 22.0
	p.personality_archetype = "pragmatic"
	p.morale_cruel_sensitivity = 0.65
	p.combat_defense_bonus = 0.45

	p.start_health = 88.0
	p.start_satiety = 82.0
	p.start_hydration = 80.0
	p.start_energy = 80.0
	p.start_morale = 78.0
	p.start_infection = 0.0
	p.start_body_temp_c = 36.5

	p.starting_personal_items = [
		{"id": "crowbar", "qty": 1},
		{"id": "flashlight", "qty": 1},
		{"id": "canned_ration", "qty": 1},
	]

	p.intro_slides = PackedStringArray([
		"For twenty winters Viktor walked the dark perimeter fences of eastern freight yards with a flashlight and steel prybar.",
		"When the infected overran the marshalling yards, he bolted himself inside an idling diesel consist at 06:30 AM as freezing rain lashed the windows.",
		"Check the food, water, and shortwave radio, inspect the locomotive fuel and grid, and reinforce the rear carriages before nightfall.",
		"Survive 100 days. Guard the crew through every breach and reach a defensible settlement.",
	])
	return p


static func create_maja_zielinska() -> SurvivorProfile:
	var p: SurvivorProfile = SurvivorProfileScript.new()
	p.id = "maja_zielinska"
	p.display_name = "Maja Zielinska"
	p.short_name = "Maja"
	p.gender = "Female"
	p.age = 26
	p.occupation = "Botanist & Field Nurse"
	p.personality = "Gentle, idealistic, nurturing"
	p.biography = "Maja tended cold-hardy seed banks and volunteered as an auxiliary nurse when rural clinics were overwhelmed. She knows how to coax green shoots out of scrap-wood planters and stitch wounds clean, though turning desperate refugees away weighs heavily on her conscience."
	p.personal_quote = "\"If we keep one green sprout alive on these iron cars, tomorrow still belongs to us.\""
	p.personal_objective = "Cultivate fresh food aboard the carriages, heal injured crewmates, and carry viable seeds to a 100-day settlement."

	p.model_path = "res://assets/characters/elena_markovic.glb"
	p.portrait_path = "res://assets/portraits/elena_portrait_mono.png"
	p.target_height_m = 1.27
	p.model_facing_yaw_deg = 90.0
	p.visual_tint = Color(0.83, 0.90, 0.81, 1.0)

	p.skill_movement_speed = 72
	p.skill_survival = 84
	p.skill_mechanics = 38
	p.skill_cooking = 84
	p.skill_medicine = 88
	p.skill_mental_resilience = 56

	p.special_abilities = PackedStringArray([
		"Greenhouse Botanist: +1 bonus Raw Provisions on Vegetable Planter harvests",
		"Auxiliary Nurse: +30% Field Medical Station healing & infection cure",
		"Seed Keeper: Starts with Agricultural Seeds & Field Medkit",
	])
	p.weaknesses = PackedStringArray([
		"Light Frame: Lower carrying capacity (15 kg)",
		"Tender Conscience: Heavy morale loss from cruel or selfish choices",
		"Lower melee combat strength (-10% breach defense)",
	])
	p.starting_conditions = PackedStringArray([
		"Cold Hands, Hopeful Spirit (Carry Cap 15 kg)",
		"Carries Agricultural Seeds (x2) & Field Medkit",
	])

	p.run_speed_multiplier = 1.04
	p.repair_duration_multiplier = 1.22
	p.salvage_efficiency_bonus = 0.05
	p.cook_ingredient_multiplier = 0.85
	p.medicine_effectiveness_multiplier = 1.25
	p.supply_management_multiplier = 1.15
	p.carrying_capacity_kg = 15.0
	p.personality_archetype = "empathetic"
	p.morale_cruel_sensitivity = 1.65
	p.combat_defense_bonus = -0.10
	p.planter_yield_bonus = 1
	p.medical_station_bonus = 0.30

	p.start_health = 96.0
	p.start_satiety = 80.0
	p.start_hydration = 84.0
	p.start_energy = 84.0
	p.start_morale = 76.0
	p.start_infection = 0.0
	p.start_body_temp_c = 36.5

	p.starting_personal_items = [
		{"id": "seeds", "qty": 2},
		{"id": "field_medkit", "qty": 1},
		{"id": "clean_water_bottle", "qty": 1},
	]

	p.intro_slides = PackedStringArray([
		"When the quarantine zones collapsed, Maja packed the last cold-hardy seed packets and clinic bandages into a worn satchel.",
		"She sheltered aboard a two-deck railway carriage coupled behind an old diesel engine at 06:30 AM as mist rolled over the flooded tracks.",
		"Inspect the galley supplies, tune the shortwave radio, check the locomotive engine and fuel, and build planters to feed the journey ahead.",
		"Survive 100 days. Grow life inside steel walls, protect every soul aboard, and plant a new settlement.",
	])
	return p
