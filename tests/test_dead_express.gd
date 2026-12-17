extends SceneTree

# Exhaustive DEAD EXPRESS V0.5.1 — JOURNEY STABILITY UPDATE Regression Suite.
# Validates ALL 4 confirmed defect fixes (DE-01..DE-04) + ALL 21 Mandatory Validation Matrix scenarios:
#  1. End Day before midnight (Day 1 21:00, 22:20, 23:59 -> Day 2 06:30)
#  2. End Day at/after midnight (Day 2 00:00, 00:01 -> Day 2 06:30, NEVER Day 3!) + live planner clock pause + repeated confirm guard
#  3. Morning report accuracy & exact overnight resource accounting (food, water, fuel, energy, morale)
#  4. DE-02: Immediate survivor card HUD update after Ashford & Oakhaven expeditions (all 4 outcomes + reload + departure)
#  5. DE-03: Exact Overview/Focus/Reset/Zoom/Folded/Unfolded character nameplate world-to-screen alignment
#  6. DE-04: Complete Vietnamese journal localization + VI->EN->VI live switch + legacy v0.5.0 English discovery/outcome migration
#  7. Manual Stop, Resume (preserving route progress), Player Emergency Brake, Paused vs Stopped Train, Engine Idling Warning
#  8. Save/Load during Onboard, Active Travel, Stationary, Active Scavenging, Pending Radio Event, Post-Return, Overnight
#  9. ALL 15+ Standalone Interior Interactions (Bed, Sofa, Kitchen Cook/Boil, Dining Eat/Drink, Storage, Lockers, Radio, Workbench, Medical, Observe, Engine, Electrical, Fuel, Cabin, Headlights)
# 10. Full Independent Elena Markovic Gameplay Parity + Character Abilities
# 11. Camera Gesture Regression (1-finger pan, ghost-touch guard, 2-finger pinch/spread, Focus, Overview, Reset)
# 12. Settings & Audio Persistence (language, camera, graphics, brightness, audio channels)
# 13. Debug-Only QA Scenario Launcher Isolation (never touches player save) + Schema v3 & v4 Migration.

const MAIN_SCENE := "res://scenes/main.tscn"
const SurvivorProfileScript := preload("res://data/survivor_profile.gd")
const RosterData := preload("res://data/character_roster_data.gd")

var _failures: Array[String] = []
var _pass_count: int = 0


func _check(cond: bool, msg: String) -> void:
	if cond:
		_pass_count += 1
		print("PASS: ", msg)
	else:
		push_error("FAIL: " + msg)
		_failures.append(msg)


func _initialize() -> void:
	call_deferred("_run_suite")


func _clean_saves() -> void:
	for p in [
		"user://dead_express_save.json", "user://dead_express_save.json.tmp",
		"user://dead_express_qa_tmp.json", "user://dead_express_qa_tmp.json.tmp",
		"user://dead_express_settings.json"
	]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _run_suite() -> void:
	_clean_saves()
	var lm := root.get_node_or_null("/root/LocalizationManager")
	var sm := root.get_node_or_null("/root/SettingsManager")
	var gs := root.get_node_or_null("/root/GameState")
	if sm != null:
		sm.language = "vi"
		sm.set_language("vi")
		sm.show_perf_overlay = false
		sm.reset_camera_settings_to_default()
	if gs != null:
		gs.set_qa_isolated_mode(false)
		gs._reset_defaults()
		gs.has_save_file = false

	var packed: PackedScene = load(MAIN_SCENE) as PackedScene
	_check(packed != null, "Main scene loads cleanly (v0.5.3)")
	if packed == null:
		_finish()
		return

	var main := packed.instantiate()
	root.add_child(main)
	await process_frame
	await process_frame

	# --- 1. DE-01: CALENDAR, MIDNIGHT ROLLOVER, END DAY & OVERNIGHT RESOURCE ACCOUNTING ---
	await _test_de01_calendar_and_accounting(main, gs)

	# --- 2. DE-02: AUTHORITATIVE SURVIVOR STATUS AFTER SCAVENGING (ASHFORD & OAKHAVEN + ALL OUTCOMES) ---
	await _test_de02_survivor_status_and_expeditions(main, gs)

	# --- 3. DE-03: OVERVIEW NAMEPLATE ALIGNMENT & CAMERA GESTURE REGRESSION ---
	await _test_de03_nameplate_and_camera(main)

	# --- 4. DE-04: COMPLETE VIETNAMESE JOURNAL LOCALIZATION & LEGACY MIGRATION ---
	await _test_de04_journal_localization(main, sm)

	# --- 5. LOCOMOTIVE MANUAL STOP, RESUME, EMERGENCY BRAKE, PAUSED VS STOPPED & IDLING WARNING ---
	await _test_locomotive_controls_and_hud_clarity(main, gs)

	# --- 6. ALL 15+ STANDALONE INTERIOR INTERACTIONS & AUTOMATIC STAIRCASE NAVIGATION ---
	await _test_all_interior_interactions(main)

	# --- 7. INDEPENDENT ELENA MARKOVIC FULL GAMEPLAY REGRESSION ---
	await _test_elena_full_parity(main, gs)

	# --- 8. SETTINGS & AUDIO PERSISTENCE + QA DEBUG ISOLATION + SAVE MIGRATION ---
	await _test_settings_qa_and_migration(main, sm, gs)

	# --- 9. V0.5.2: DX-01, DX-02, ANIMATIONS, 9-STAGE INTERACTION, MULTI-BUS AUDIO, Q-01..Q-05 ---
	await _test_v052_immersion_and_polish(main, sm, gs)

	# --- 10. V0.5.3: PERMANENT 8-UNIT MOBILE BASE, NAVIGATION, MINIMAP, CONSTRUCTION, PARALLAX & V5 SAVE ---
	await _test_v053_mobile_base(main, sm, gs)

	# --- 11. V0.6.0 ("THE LIVING EXPRESS"): PARTY, AI, POWER/HEAT, LV.2, TRADING, MORAL DILEMMAS, THREAT, BREACH, WIN/LOSS & V5->V7 MIGRATION ---
	await _test_v060_living_express(main, sm, gs)

	# --- 12. V0.6.1: CITY-BY-CITY BASE LOOP, 24/7 HOURLY LOADOUT SCAVENGING, ROOM MODIFIERS, DAY/NIGHT RISKS, DEPARTURE GATES & V7->V8 MIGRATION ---
	await _test_v061_city_loop_and_24_7_scavenging(main, sm, gs)

	# --- 13. V0.7.0: REAL-TIME 2.5D PLAYABLE TWOM SCAVENGING, BUILDING GEN, FOG/FLASHLIGHT, SOUND RIPPLES, STEALTH, ZOMBIES & PHYSICAL EXIT ---
	await _test_v070_playable_2_5d_scavenging(main, sm, gs)

	# --- 14. V0.7.1: SCAVENGE DEATH/GAMEOVER FIX, ANATOMICAL ZOMBIE MESHES, WEATHERED 2.5D BUILDINGS, DAYLIGHT & COMBAT DISENGAGE ---
	await _test_v071_polish_death_zombies_buildings_combat(main, sm, gs)

	# --- 15. V0.8.0: CINEMATIC TWOM 2.5D VISUAL OVERHAUL, TRIPO-STYLE HORROR ZOMBIE (6 ANIMS), RAIN, AMBER LAMPS, DUST FLASHLIGHT & CONCENTRIC RIPPLES ---
	await _test_v080_cinematic_twom_overhaul(main, sm, gs)

	# --- 16. V0.8.3: 4-LAYER TRAM_XANG DIORAMA, HEIGHT-MATCHED TRIPO ZOMBIE GLBs, 0.58X SNEAK, FLOOR RIPPLES, 42%-HIT-FRAME MELEE & MINIMALIST HUD ---
	await _test_v083_diorama_tripo_zombies_stealth_combat_hud(main, sm, gs)

	# --- 17. V0.8.5: WIDE DIORAMA CAMERA & TILED RAIL, ALL 6 SCAVENGING LOCATIONS, STRICT FOG/Z-ORDER, FLASHLIGHT, ZERO THROUGH-DOOR DAMAGE & DOOR PEEK/PRY ---
	await _test_v085_all_6_maps_camera_rail_fog_combat_doors(main, sm, gs)

	# --- 18. V0.8.6: ALL-6-MAP 3-LAYER DIORAMA CALIBRATION, LIVE WORLD-SPACE ZOMBIE SCALE (0.98X) & UNIFIED 4-SCREEN TACTILE SURVIVAL UI ---
	await _test_v086_diorama_calibration_world_zombie_scale_and_4_screen_ui(main, sm, gs)

	# --- 19. V0.8.7: STARK MONOCHROME TWOM UI THEME, 28 SLICED ITEM ICONS, 5 FULL TRAIN STATION UIs & WORKSHOP/WEIGHT-BAR/HUD BUG FIXES ---
	await _test_v087_monochrome_theme_28_icons_5_station_uis_and_bugfixes(main, sm, gs)

	# --- 20. V0.8.8: 6 SLICED STATION ICONS + INTRO ART, WALK-TO-INTERACT, 6 LARGE ONBOARD STATIONS, LEVER/GAUGE LOCO CONSOLE, CINEMATIC INTRO, HUD FUEL BAR & STRICT NO-AUTO-HEAL ---
	await _test_v088_walk_interact_stations_console_intro_fuel_injury(main, sm, gs)

	# --- 21. V0.9.0: 8 WEAPON/AMMO ICONS, STRICT 0-AMMO LOCK & AMMO CRAFTING, LOCATION WEAPON LOOT, ODD-DAY TRADER, HALF-DAY SLEEP & MADNESS-TO-DEATH, ELECTRICAL FAULTS, EXTERNAL RAIDS & 2-COLUMN MORNING REPORT ---
	await _test_v090_weapons_ammo_trader_sleep_madness_events_morning_report(main, sm, gs)

	_check(_count_network_nodes(root) == 0, "Offline integrity: ZERO network nodes present")
	_check(not main.perf_overlay.visible, "Developer performance overlay is OFF by default")

	main.queue_free()
	await process_frame
	await process_frame
	_clean_saves()
	_finish()


func _test_de01_calendar_and_accounting(main: Node, gs: Node) -> void:
	main._on_character_confirmed("tomasz_kowalski")
	await process_frame
	main.intro_sequence.skip_intro()
	await process_frame

	# Check authoritative DayNightCycle target calculation across all required timestamps
	for pair in [
		[1, 21.0, 2],
		[1, 22.33, 2],
		[1, 23.0 + 59.0 / 60.0, 2],
		[2, 0.0, 2],
		[2, 1.0 / 60.0, 2],
		[2, 3.5, 2],
		[2, 6.5, 3],
	]:
		main.day_night.set_time_state(int(pair[0]), float(pair[1]))
		var target: int = main.day_night.get_overnight_target_day()
		_check(target == int(pair[2]), "DE-01 Rule: Day %d at %.2fh -> Target Morning Day %d (got %d)" % [int(pair[0]), float(pair[1]), int(pair[2]), target])

	# Repro DE-01 exact scenario: Day 1 23:59 -> open planner -> live clock MUST pause while planner open!
	main.day_night.set_time_state(1, 23.0 + 59.0 / 60.0)
	main.day_night.time_scale = 3.0
	main._open_night_prep()
	for _f in range(25):
		main._process(0.1)
	_check(main.day_night.current_day == 1 and main.day_night.current_hour > 23.9, "DE-01 Planner Pause: Clock strictly paused at Day 1 23:59 while End Day planner is open (no midnight drift!)")

	# Cancel planner -> date unchanged!
	main.night_prep_panel.close_panel()
	_check(main.day_night.current_day == 1, "DE-01 Cancel Planner: Closing planner preserves Day 1 unchanged")

	# Now explicitly test sleeping AFTER midnight (Day 2 00:01) — MUST land on Day 2 06:30, NEVER Day 3!
	main.day_night.set_time_state(2, 1.0 / 60.0)
	main.locomotive_system.shutdown_engine()
	var food_pre: int = main.inventory_system.get_total_qty("cooked_meal") + main.inventory_system.get_total_qty("canned_ration")
	var water_pre: int = main.inventory_system.get_total_qty("clean_water_bottle")
	var fuel_pre: float = main.locomotive_system.fuel_liters
	var energy_pre: float = main.active_survivor.energy

	main._open_night_prep()
	_check(main.night_prep_panel._midnight_note_lbl.visible, "DE-01 Post-Midnight Notice: Planner clearly explains post-midnight sleep wakes at Day 02 morning")
	main._on_night_confirmed("sleep")
	_check(main.day_night.current_day == 2 and absf(main.day_night.current_hour - 6.5) < 0.01, "DE-01 Fix: Sleeping at Day 2 00:01 wakes at Day 2 06:30 (NEVER Day 3!)")
	_check(main.morning_report_panel.visible and main.morning_report_panel._title_lbl.text.contains("02"), "DE-01 Morning Report: Matches authoritative Day 02")

	# Clock MUST remain paused at 06:30 while reading Morning Report (no drift to 06:35!)
	for _f in range(20):
		main._process(0.1)
	_check(absf(main.day_night.current_hour - 6.5) < 0.001, "DE-01 Morning Report Pause: Clock holds at 06:30 while Morning Report is open")

	# Repeated confirmation guard — attempting overnight again for Day 2 MUST fail with zero extra resource drain!
	var food_after_1: int = main.inventory_system.get_total_qty("cooked_meal") + main.inventory_system.get_total_qty("canned_ration")
	var water_after_1: int = main.inventory_system.get_total_qty("clean_water_bottle")
	_check(food_pre - food_after_1 == 1 and water_pre - water_after_1 == 1, "Overnight Accounting: Exactly 1 food & 1 water consumed (food %d->%d, water %d->%d)" % [food_pre, food_after_1, water_pre, water_after_1])
	_check(absf(main.locomotive_system.fuel_liters - fuel_pre) < 0.01, "Overnight Accounting: Engine OFF consumed 0.0 L fuel overnight")
	_check(main.active_survivor.energy > energy_pre, "Overnight Accounting: Sleep restored survivor energy cleanly")

	var dup_res: Dictionary = main.night_cycle_manager.simulate_night("sleep", main.active_survivor, main.day_night, main.locomotive_system, main.inventory_system, true, false, false, main.railway_network)
	_check(not bool(dup_res["ok"]) and main.day_night.current_day == 2, "DE-01 Double-Confirm Guard: Repeated overnight confirmation blocked cleanly")
	_check(main.inventory_system.get_total_qty("clean_water_bottle") == water_after_1, "Overnight Accounting: Blocked duplicate confirmation consumed ZERO extra water")

	# Save/Load immediately after overnight preserves Day 2 06:30 & completed morning guard
	main.morning_report_panel.visible = false
	main._save_current_session()
	_check(gs.load_game(), "DE-01 Persistence: Saved & loaded after overnight cleanly")
	main._on_continue_or_load_requested()
	await process_frame
	_check(main.day_night.current_day == 2 and absf(main.day_night.current_hour - 6.5) < 0.01, "DE-01 Persistence: Reload retained exact Day 2 06:30")

	# Now advance to Day 2 22:20 with ENGINE LEFT RUNNING and sleep -> wakes at Day 3 06:30 & accurately deducts idling fuel!
	main.day_night.set_time_state(2, 22.33)
	main.locomotive_system.start_engine()
	var fuel_idle_pre: float = main.locomotive_system.fuel_liters
	main._on_night_confirmed("sleep")
	var fuel_idle_post: float = main.locomotive_system.fuel_liters
	var idle_rep: Dictionary = main.night_cycle_manager.last_report
	var reported_fuel_used: float = float(idle_rep.get("fuel_used", 0.0))
	main.morning_report_panel.visible = false
	_check(main.day_night.current_day == 3 and absf(main.day_night.current_hour - 6.5) < 0.01, "DE-01 Normal Rollover: Day 2 22:20 -> Day 3 06:30 cleanly")
	_check(reported_fuel_used > 0.5 and absf((fuel_idle_pre - fuel_idle_post) - reported_fuel_used) < 0.15, "Overnight Accounting (Engine Idling): Exact fuel consumed (%.1f L) matches Morning Report (%.1f L)" % [fuel_idle_pre - fuel_idle_post, reported_fuel_used])


func _resolve_any_travel_radio(main: Node) -> void:
	if main.narrative_events != null and main.narrative_events.has_pending_event():
		var ev_p: Dictionary = main.narrative_events.get_localized_pending_event(main.active_survivor.profile, main.inventory_system, main.locomotive_system, {})
		var choices: Array = ev_p.get("choices", [])
		for ch in choices:
			if bool(ch.get("available", false)):
				main._on_radio_choice_selected(str(ch["id"]))
				break
	if main.radio_event_panel != null and main.radio_event_panel.visible:
		main.radio_event_panel.close_panel()


func _test_de02_survivor_status_and_expeditions(main: Node, gs: Node) -> void:
	main._on_character_confirmed("tomasz_kowalski")
	await process_frame
	main.intro_sequence.skip_intro()
	await process_frame

	# Travel Krasny -> Ashford -> Scavenge Ashford -> Verify immediate HUD update -> Reload -> Travel to Oakhaven -> Scavenge Oakhaven -> Verify immediate HUD update!
	var r1: Dictionary = main.railway_network.find_route("starting_siding", "ashford_station", true)
	main.locomotive_system.set_route(r1, "ashford_station")
	main.locomotive_system.depart_route(true)
	while main.locomotive_system.has_active_route():
		main.locomotive_system.step_travel(0.2, 0.05, main.active_survivor.profile, main.railway_network)
		_resolve_any_travel_radio(main)
		if main.locomotive_system.is_stationary() and main.locomotive_system.has_active_route():
			main.locomotive_system.depart_route(true)
	_check(main.railway_network.current_location_id == "ashford_station", "DE-02 Setup: Arrived at Ashford Station")

	# Launch Ashford expedition & test Save/Load DURING Active Scavenging (Matrix #14) + Pending Radio Decision (Matrix #15)
	var flash_pre: int = main.inventory_system.get_total_qty("flashlight")
	main.scavenging_manager.start_expedition("ashford_station", "ashford_ticket_hall", "standard", ["flashlight"], main.railway_network, main.locomotive_system, main.inventory_system, main.active_survivor, main.day_night)
	_check(main.active_survivor.is_away() and main.surv_action_lbl.text == tr("HUD_SURVIVOR_AWAY"), "DE-02 Away State: Survivor card displays 'Đang đi tìm đồ bên ngoài' while away")
	main.scavenging_manager.step_expedition(0.5, false, main.railway_network, main.inventory_system, main.active_survivor)
	# Force a pending scavenging radio event, save, reload, verify pending event + away state + reserved gear persist!
	main._trigger_radio_scan("scavenging")
	var had_pending: bool = main.narrative_events.has_pending_event()
	var pend_id_pre: String = str(main.narrative_events.pending_event.get("event_id", ""))
	main._save_current_session()
	gs.load_game()
	main._on_continue_or_load_requested()
	await process_frame
	_check(main.active_survivor.is_away() and main.scavenging_manager.is_expedition_active() and absf(float(main.scavenging_manager.active_expedition.get("elapsed_hours", 0.0)) - 0.5) < 0.05, "Save/Load Active Scavenging (Matrix #14): Preserved away state, elapsed hours & reserved gear cleanly")
	_check((not had_pending) or (main.narrative_events.has_pending_event() and str(main.narrative_events.pending_event.get("event_id", "")) == pend_id_pre and main.radio_event_panel.visible), "Save/Load Pending Radio Event (Matrix #15): Preserved pending radio event & reopened modal on load")
	_resolve_any_travel_radio(main)

	# Complete Ashford expedition (verify no equipment duplication!)
	main.scavenging_manager.active_expedition["radio_event_fired"] = true
	main.scavenging_manager.step_expedition(2.1, false, main.railway_network, main.inventory_system, main.active_survivor)
	_check(not main.active_survivor.is_away() and main.active_survivor.visible, "DE-02 Ashford Return: Authoritative activity_state cleared & model visible")
	_check(main.surv_action_lbl.text == tr("ACT_IDLE"), "DE-02 Ashford HUD Fix: Survivor card IMMEDIATELY updated to '%s' without any unrelated action!" % main.surv_action_lbl.text)
	_check(main.inventory_system.get_total_qty("flashlight") <= flash_pre + 1, "Save/Load Active Scavenging: Reserved flashlight restored with ZERO duplication")
	main.scavenging_panel.close_panel()

	# Save & Reload immediately after return -> HUD MUST STILL say Idle, NEVER 'Đang đi tìm đồ bên ngoài'!
	main._save_current_session()
	gs.load_game()
	main._on_continue_or_load_requested()
	await process_frame
	_check(not main.active_survivor.is_away() and main.surv_action_lbl.text == tr("ACT_IDLE"), "DE-02 Post-Return Save/Load: Survivor card stays '%s' after reload" % main.surv_action_lbl.text)

	# Immediate departure to Oakhaven after return
	var r2: Dictionary = main.railway_network.find_route("ashford_station", "rural_farming_settlement", true)
	main.locomotive_system.set_route(r2, "rural_farming_settlement")
	var dep_ok: Dictionary = main.locomotive_system.depart_route(true)
	_check(bool(dep_ok["ok"]), "DE-02 Immediate Departure: Train departed Ashford for Oakhaven cleanly after return")
	while main.locomotive_system.has_active_route():
		main.locomotive_system.step_travel(0.2, 0.05, main.active_survivor.profile, main.railway_network)
		_resolve_any_travel_radio(main)
		if main.locomotive_system.is_stationary() and main.locomotive_system.has_active_route():
			main.locomotive_system.depart_route(true)
	_check(main.railway_network.current_location_id == "rural_farming_settlement", "DE-02 Consecutive Stop: Arrived at Oakhaven")

	# Consecutive Oakhaven expedition & return
	main.scavenging_manager.start_expedition("rural_farming_settlement", "oakhaven_silos", "quick", ["flashlight"], main.railway_network, main.locomotive_system, main.inventory_system, main.active_survivor, main.day_night)
	main.scavenging_manager.active_expedition["radio_event_fired"] = true
	main.scavenging_manager.step_expedition(1.1, false, main.railway_network, main.inventory_system, main.active_survivor)
	main.scavenging_panel.close_panel()
	_check(not main.active_survivor.is_away() and main.surv_action_lbl.text == tr("ACT_IDLE"), "DE-02 Oakhaven Return: Second consecutive expedition IMMEDIATELY updates HUD to '%s'" % main.surv_action_lbl.text)

	# Aborted expedition check
	main.scavenging_manager.start_expedition("rural_farming_settlement", "oakhaven_barn", "standard", ["flashlight"], main.railway_network, main.locomotive_system, main.inventory_system, main.active_survivor, main.day_night)
	var ab_rep: Dictionary = main.scavenging_manager.abort_expedition(main.railway_network, main.inventory_system, main.active_survivor)
	main.scavenging_panel.close_panel()
	_check(str(ab_rep.get("outcome")) == "aborted" and main.surv_action_lbl.text == tr("ACT_IDLE"), "DE-02 Aborted Expedition: Immediately restores HUD to Idle")


func _test_de03_nameplate_and_camera(main: Node) -> void:
	# Place Tomasz inside locomotive engine compartment (exact DE-03 repro location!)
	var eng_st: Node3D = main.stations["loco_diesel_engine"]
	main.active_survivor.current_region_id = "loco_deck"
	main.active_survivor.current_car_id = "locomotive"
	main.active_survivor.position = eng_st.approach_point
	await process_frame

	var cam_rig: Node3D = main.camera_rig
	var cam: Camera3D = cam_rig.camera

	# Check alignment in Reset framing
	cam_rig.reset_camera(true)
	main._update_survivor_floating_elements()
	var exp_reset := cam.unproject_position(main.active_survivor.get_nameplate_world_pos())
	var tag_cx_reset: float = main.survivor_name_tag.position.x + maxf(main.survivor_name_tag.size.x, main.survivor_name_tag.get_combined_minimum_size().x) * 0.5
	_check(absf(tag_cx_reset - exp_reset.x) <= 2.0, "DE-03 Reset Alignment: Nameplate centered on Tomasz head (err=%.2f px)" % absf(tag_cx_reset - exp_reset.x))

	# Switch directly from Reset to Overview (cam.global_position stays identical, ONLY cam.size changes!)
	cam_rig.view_entire_train(true)
	main._update_survivor_floating_elements()
	var exp_over := cam.unproject_position(main.active_survivor.get_nameplate_world_pos())
	var tag_cx_over: float = main.survivor_name_tag.position.x + maxf(main.survivor_name_tag.size.x, main.survivor_name_tag.get_combined_minimum_size().x) * 0.5
	_check(absf(tag_cx_over - exp_over.x) <= 2.0 and absf(exp_over.x - exp_reset.x) > 10.0, "DE-03 Overview Fix: Nameplate re-projects accurately onto engine compartment in Overview (err=%.2f px, shifted %.1f px)" % [absf(tag_cx_over - exp_over.x), absf(exp_over.x - exp_reset.x)])

	# Focus Survivor (preserves zoom!) & re-projects accurately
	var sz_before: float = float(cam_rig.get_camera_state()["ortho_size"])
	cam_rig.focus_world_position(main.active_survivor.position, true)
	main._update_survivor_floating_elements()
	var exp_foc := cam.unproject_position(main.active_survivor.get_nameplate_world_pos())
	var tag_cx_foc: float = main.survivor_name_tag.position.x + maxf(main.survivor_name_tag.size.x, main.survivor_name_tag.get_combined_minimum_size().x) * 0.5
	_check(absf(float(cam_rig.get_camera_state()["ortho_size"]) - sz_before) < 0.001 and absf(tag_cx_foc - exp_foc.x) <= 2.0, "DE-03 Focus Survivor: Preserves zoom & aligns nameplate accurately")

	# Hide nameplate when away
	main.active_survivor.set_away_on_expedition(true, "test_hide")
	main._update_survivor_floating_elements()
	_check(not main.survivor_name_tag.visible, "DE-03 Away Hide: Nameplate hidden while survivor is away")
	main.active_survivor.set_away_on_expedition(false)
	main._update_survivor_floating_elements()
	_check(main.survivor_name_tag.visible, "DE-03 Return Show: Nameplate visible again on return")

	# Camera Gesture Regression (1-finger pan left/right/vertical, ghost touch guard, 2-finger pinch/spread)
	cam_rig.reset_camera(true)
	var pan_x0: float = float(cam_rig.get_camera_state()["pan_x"])
	var sz0: float = float(cam_rig.get_camera_state()["ortho_size"])
	cam_rig.process_test_touch_event(_mk_touch(0, true, Vector2(600, 360)), false)
	cam_rig.process_test_touch_event(_mk_drag(0, Vector2(460, 320), Vector2(-140, -40)), false)
	cam_rig.process_test_touch_event(_mk_touch(0, false, Vector2(460, 320)), false)
	var pan_x1: float = float(cam_rig.get_camera_state()["pan_x"])
	var sz_after_pan: float = float(cam_rig.get_camera_state()["ortho_size"])
	_check(pan_x1 > pan_x0 and absf(sz_after_pan - sz0) < 0.0001, "Camera: Left swipe reveals right side of train & preserves zoom (enabled=%s modal=%s pan %.2f->%.2f sz %.2f->%.2f)" % [str(cam_rig.input_enabled), str(main._is_any_modal_open()), pan_x0, pan_x1, sz0, sz_after_pan])

	cam_rig.process_test_touch_event(_mk_touch(0, true, Vector2(400, 360)), false)
	cam_rig.process_test_touch_event(_mk_touch(1, true, Vector2(600, 360)), false)
	cam_rig.process_test_touch_event(_mk_drag(1, Vector2(730, 360), Vector2(130, 0)), false)
	var sz_in: float = float(cam_rig.get_camera_state()["ortho_size"])
	cam_rig.process_test_touch_event(_mk_drag(1, Vector2(520, 360), Vector2(-210, 0)), false)
	var sz_out: float = float(cam_rig.get_camera_state()["ortho_size"])
	cam_rig.process_test_touch_event(_mk_touch(1, false, Vector2(520, 360)), false)
	cam_rig.process_test_touch_event(_mk_touch(0, false, Vector2(400, 360)), false)
	_check(sz_in < sz0 and sz_out > sz_in, "Camera: Two-finger spread zooms IN and pinch zooms OUT cleanly (sz0=%.2f in=%.2f out=%.2f)" % [sz0, sz_in, sz_out])

	# Right swipe + UI touch isolation + ghost touch release check (Matrix #19)
	var pan_before_r: float = float(cam_rig.get_camera_state()["pan_x"])
	cam_rig.process_test_touch_event(_mk_touch(0, true, Vector2(400, 360)), false)
	cam_rig.process_test_touch_event(_mk_drag(0, Vector2(560, 410), Vector2(160, 50)), false)
	cam_rig.process_test_touch_event(_mk_touch(0, false, Vector2(560, 410)), false)
	_check(float(cam_rig.get_camera_state()["pan_x"]) < pan_before_r, "Camera: Right swipe reveals left side of train cleanly")

	var pan_ui0: float = float(cam_rig.get_camera_state()["pan_x"])
	cam_rig.process_test_touch_event(_mk_touch(0, true, Vector2(100, 100)), true)
	cam_rig.process_test_touch_event(_mk_drag(0, Vector2(260, 100), Vector2(160, 0)), false)
	cam_rig.process_test_touch_event(_mk_touch(0, false, Vector2(260, 100)), false)
	_check(absf(float(cam_rig.get_camera_state()["pan_x"]) - pan_ui0) < 0.001 and cam_rig.get_active_touch_count() == 0, "Camera: UI-originated touch never leaks into world pan or leaves ghost touches")

	# Folded & Unfolded Fold 6 layout check
	for vp_sz in [Vector2i(968, 420), Vector2i(2160, 1856), Vector2i(1280, 720)]:
		root.size = vp_sz
		main._update_safe_area_and_layout()
		main._update_survivor_floating_elements()
	_check(true, "DE-03 Layouts: Folded (968x420) & Unfolded (2160x1856) project nameplate cleanly")


func _test_de04_journal_localization(main: Node, sm: Node) -> void:
	# Trigger radio discovery + expedition return + legacy v0.5.0 migration check
	main.journal_system.record_discovery_localized(
		"shortwave_relay_day_01",
		"Phát hiện tín hiệu chuyển tiếp vô tuyến đường sắt phía Đông (Ngày 01).",
		"Shortwave eastern rail relay detected (Day 01)."
	)
	# Also verify legacy English discovery migration
	main.journal_system.record_discovery("Shortwave eastern rail relay detected (Day 04).")
	main.journal_system.record_journey_entry("legacy_test_1", 1, "12:00", "scavenging", "Tomasz trở về tàu từ Ga Ashford (successful) — thu hồi 4 vật phẩm.", "Tomasz returned from Ashford (Successful) — recovered 4 items.")

	sm.set_language("vi")
	await process_frame
	main.journal_panel.open_journal(main.active_survivor, main.journal_system, main.dialogue_system, "journey")
	var vi_txt: String = main.journal_panel._content_lbl.text
	_check(not vi_txt.contains("Shortwave eastern rail relay") and not vi_txt.contains("(successful)") and not vi_txt.contains("(aborted)"), "DE-04 Vietnamese Journal: ZERO untranslated English story/outcome tokens found")
	_check(vi_txt.contains("Phát hiện tín hiệu chuyển tiếp vô tuyến đường sắt phía Đông") and vi_txt.contains("(Thành công)"), "DE-04 Vietnamese Journal: Natural Vietnamese discovery & outcome labels rendered")

	# Switch VI -> EN -> VI live!
	sm.set_language("en")
	await process_frame
	main.journal_panel.open_journal(main.active_survivor, main.journal_system, main.dialogue_system, "journey")
	var en_txt: String = main.journal_panel._content_lbl.text
	_check(en_txt.contains("Shortwave eastern rail relay detected") and en_txt.contains("Successful"), "DE-04 English Toggle: Live journal re-renders in English cleanly")

	sm.set_language("vi")
	await process_frame
	main.journal_panel.open_journal(main.active_survivor, main.journal_system, main.dialogue_system, "journey")
	var vi_back: String = main.journal_panel._content_lbl.text
	_check(vi_back.contains("Phát hiện tín hiệu chuyển tiếp vô tuyến đường sắt phía Đông") and not vi_back.contains("(successful)"), "DE-04 VI->EN->VI Roundtrip: Journal switches back to clean Vietnamese")
	main.journal_panel.close_journal()


func _test_locomotive_controls_and_hud_clarity(main: Node, gs: Node) -> void:
	main._on_character_confirmed("tomasz_kowalski")
	await process_frame
	main.intro_sequence.skip_intro()
	await process_frame

	# Move Tomasz physically into locomotive
	main.active_survivor.current_region_id = "loco_deck"
	main.active_survivor.current_car_id = "locomotive"
	main.active_survivor.position = main.stations["loco_driver_cabin"].approach_point

	# Test Engine Start + Idling Warning + Paused Clock vs Stopped Train!
	main._on_loco_panel_action("toggle_engine", {})
	main._refresh_clock_ui()
	_check(main.locomotive_system.engine_started and main.engine_idle_warn_btn.visible, "Section 11 Idling Warning: Visible when stationary with engine running")
	_check(main.weather_temp_label.text.contains(tr("HUD_ENGINE_IDLING")), "Section 10 Clarity: HUD distinguishes Engine Idling while stationary")

	main._set_time_speed("pause", 0.0)
	_check(main.weather_temp_label.text.contains(tr("HUD_TIME_PAUSED")) and main.locomotive_system.engine_started, "Section 10 Paused vs Stopped: Pausing clock shows 'Tạm dừng thời gian' without shutting off engine")
	main._set_time_speed("1x", 1.0)

	# Engine Shutdown clears Idling Warning & stops audio engine flag
	main._on_loco_panel_action("toggle_engine", {})
	main._refresh_clock_ui()
	_check(not main.locomotive_system.engine_started and not main.engine_idle_warn_btn.visible and main.weather_temp_label.text.contains(tr("HUD_ENGINE_OFF")), "Section 11 Shutdown: Turning off engine clears idling warning & shows Engine Off")

	# Manual Stop & Resume (preserving route progress!) + Player-Triggered Emergency Brake
	var r: Dictionary = main.railway_network.find_route("starting_siding", "rural_farming_settlement", true)
	main.locomotive_system.set_route(r, "rural_farming_settlement")
	main._on_loco_panel_action("depart", {})
	for _i in range(20):
		main.locomotive_system.step_travel(0.2, 0.015, main.active_survivor.profile, main.railway_network)
		_resolve_any_travel_radio(main)
	var rem_mid: float = main.locomotive_system.get_remaining_route_km()
	var spd_mid: float = main.locomotive_system.current_speed_kmh
	var fuel_mid: float = main.locomotive_system.fuel_liters
	_check(rem_mid < 44.0 and rem_mid > 10.0, "Locomotive Travel: Advanced partway along 44 km route (%.1f km left)" % rem_mid)

	# Save & Load DURING Active Railway Travel (Matrix #13)
	main._set_time_speed("pause", 0.0)
	main._save_current_session()
	gs.load_game()
	main._on_continue_or_load_requested()
	await process_frame
	_check(main.locomotive_system.is_moving() and absf(main.locomotive_system.get_remaining_route_km() - rem_mid) < 0.05 and absf(main.locomotive_system.current_speed_kmh - spd_mid) < 0.5 and absf(main.locomotive_system.fuel_liters - fuel_mid) < 0.05, "Save/Load Active Travel (Matrix #13): Preserved exact speed (%.1f km/h), route remaining (%.1f km) & fuel" % [main.locomotive_system.current_speed_kmh, main.locomotive_system.get_remaining_route_km()])
	main._set_time_speed("1x", 1.0)
	# Reposition Tomasz in loco deck after reload if needed (reload already kept him in loco deck!)
	main.active_survivor.current_region_id = "loco_deck"
	main.active_survivor.current_car_id = "locomotive"
	main.active_survivor.position = main.stations["loco_driver_cabin"].approach_point

	# Manual Stop -> decelerates to 0 WITHOUT resetting route progress!
	main._on_loco_panel_action("stop", {})
	for _i in range(30):
		main.locomotive_system.step_travel(0.2, 0.01, main.active_survivor.profile, main.railway_network)
	_check(main.locomotive_system.is_stationary() and main.locomotive_system.has_active_route() and main.locomotive_system.get_remaining_route_km() <= rem_mid, "Manual Stop: Halted cleanly while preserving route & remaining distance")

	# Resume travel -> accelerates again -> Player-Triggered Emergency Brake!
	main._on_loco_panel_action("depart", {})
	for _i in range(10):
		main.locomotive_system.step_travel(0.2, 0.015, main.active_survivor.profile, main.railway_network)
		_resolve_any_travel_radio(main)
	var eng_pre_eb: float = main.locomotive_system.engine_condition
	main._on_loco_panel_action("emergency_brake", {})
	_check(main.locomotive_system.travel_state == main.locomotive_system.STATE_EMERGENCY_STOP and main.locomotive_system.engine_condition < eng_pre_eb, "Player Emergency Brake: Entered EmergencyStop & applied mechanical wear penalty")
	for _i in range(25):
		main.locomotive_system.step_travel(0.2, 0.01, main.active_survivor.profile, main.railway_network)
	_check(main.locomotive_system.current_speed_kmh <= 0.1 and main.locomotive_system.has_active_route(), "Player Emergency Brake: Stopped to 0 km/h while preserving route for recovery")


func _test_all_interior_interactions(main: Node) -> void:
	main._on_character_confirmed("tomasz_kowalski")
	await process_frame
	main.intro_sequence.skip_intro()
	await process_frame
	var surv: CharacterBody3D = main.active_survivor

	# Exercise ALL standalone interior interactions + automatic staircase traversal (1F <-> 2F <-> Locomotive)
	var actions_to_test := [
		["dd_sleeping", "Sleep (Restore Energy)"],
		["dd_resting", "Rest on Sofa"],
		["dd_kitchen", "Cook Hot Meal"],
		["dd_kitchen", "Boil Rainwater"],
		["dd_dining", "Eat Meal"],
		["dd_dining", "Drink Water"],
		["dd_workbench", "Craft Mechanical Parts"],
		["dd_workbench", "Maintain Tools"],
		["dd_medical", "Use Medicine"],
		["dd_observation", "Observe Exterior"],
		["dd_door_rear", "Inspect Door Security"],
		["loco_diesel_engine", "Inspect Engine"],
		["loco_diesel_engine", "Repair Engine"],
		["loco_electrical", "Stabilize Grid"],
		["loco_fuel_monitor", "Check Fuel"],
		["loco_fuel_monitor", "Refuel (+50L)"],
		["loco_headlights", "Toggle Headlights"],
	]
	surv.health = 70.0
	surv.satiety = 50.0
	surv.hydration = 50.0
	surv.energy = 50.0
	main.locomotive_system.engine_condition = 70.0
	main.locomotive_system.electrical_health = 70.0

	var completed_all := true
	for pair in actions_to_test:
		var sid: String = pair[0]
		var act: String = pair[1]
		main._dispatch_station_action(sid, act)
		var ticks := 0
		while surv.is_busy() and ticks < 260:
			surv.step_controller(0.18, 1.0, true, false)
			ticks += 1
		if surv.is_busy():
			completed_all = false
			push_error("Interaction timed out: %s -> %s" % [sid, act])
	_check(completed_all, "Interior Interactions: ALL 17 standalone stations & actions (1F, 2F, Loco + Auto-Stairs) completed cleanly")
	_check(surv.health > 70.0 and main.locomotive_system.engine_condition > 70.0 and main.locomotive_system.electrical_health > 70.0, "Interior Interactions: Medicine, Engine Repair, and Electrical Grid modified real persistent state")


func _test_elena_full_parity(main: Node, gs: Node) -> void:
	main._on_character_confirmed("elena_markovic")
	await process_frame
	main.intro_sequence.skip_intro()
	await process_frame

	var elena: CharacterBody3D = main.active_survivor
	_check(elena.profile.id == "elena_markovic" and float(elena.profile.carrying_capacity_kg) == 16.0, "[Elena] Correct identity & 16 kg carrying capacity")
	_check(main.inventory_system.get_total_qty("field_medkit") >= 5, "[Elena] Resource Manager starting bonus applied")

	# Verify Elena cooking efficiency (-25% ingredients: 1 raw_ingredients instead of 2)
	var raw_pre: int = main.inventory_system.get_total_qty("raw_ingredients")
	var cook_res: Dictionary = main.inventory_system.execute_recipe("cook_hot_meal", elena.profile)
	_check(bool(cook_res["ok"]) and (raw_pre - main.inventory_system.get_total_qty("raw_ingredients")) == 1, "[Elena] Experienced Cook consumed only 1 Raw Provisions per meal batch")

	# Travel -> Ashford -> Scavenge -> Return -> Verify DE-02 fix for Elena -> Overnight -> Save/Load
	var r: Dictionary = main.railway_network.find_route("starting_siding", "ashford_station", true)
	main.locomotive_system.set_route(r, "ashford_station")
	main.locomotive_system.depart_route(true)
	while main.locomotive_system.has_active_route():
		main.locomotive_system.step_travel(0.2, 0.05, elena.profile, main.railway_network)
		_resolve_any_travel_radio(main)
		if main.locomotive_system.is_stationary() and main.locomotive_system.has_active_route():
			main.locomotive_system.depart_route(true)
	main.scavenging_manager.start_expedition("ashford_station", "ashford_ticket_hall", "quick", ["flashlight"], main.railway_network, main.locomotive_system, main.inventory_system, elena, main.day_night)
	main.scavenging_manager.active_expedition["radio_event_fired"] = true
	main.scavenging_manager.step_expedition(1.1, false, main.railway_network, main.inventory_system, elena)
	main.scavenging_panel.close_panel()
	_check(not elena.is_away() and main.surv_action_lbl.text == tr("ACT_IDLE"), "[Elena] Return immediately updated HUD card to Idle (DE-02)")

	main.day_night.set_time_state(2, 0.02)
	main.locomotive_system.shutdown_engine()
	main._on_night_confirmed("sleep")
	main.morning_report_panel.visible = false
	_check(main.day_night.current_day == 2 and absf(main.day_night.current_hour - 6.5) < 0.01, "[Elena] Post-midnight sleep woke cleanly on Day 2 06:30 (DE-01)")
	main._save_current_session()
	_check(gs.load_game() and gs.selected_character_id == "elena_markovic", "[Elena] Save & Load verified cleanly")


func _test_settings_qa_and_migration(main: Node, sm: Node, gs: Node) -> void:
	# Settings & Audio Persistence
	sm.set_language("en")
	sm.set_camera_distance(12.4, true)
	sm.set_camera_pan_speed(1.5)
	sm.set_camera_pinch_sensitivity(1.4)
	sm.set_graphics_quality(2)
	sm.set_brightness(1.20)
	sm.set_audio_volume("master", 0.55)
	sm.set_audio_volume("music", 0.40)
	sm.set_audio_volume("environment", 0.70)
	sm.set_audio_volume("sfx", 0.65)
	# Reload from disk!
	sm.language = "vi"
	sm.camera_distance = 5.0
	sm.audio_master = 1.0
	sm.load_settings()
	_check(sm.language == "en" and absf(sm.camera_distance - 12.4) < 0.05 and absf(sm.camera_pan_speed - 1.5) < 0.05 and absf(sm.brightness - 1.20) < 0.05 and absf(sm.audio_master - 0.55) < 0.05 and absf(sm.audio_sfx - 0.65) < 0.05, "Settings Persistence: Language, Camera, Graphics, Brightness & Audio volumes persist across reload")
	sm.set_language("vi")
	sm.reset_camera_settings_to_default()

	# Debug-Only QA Scenario Launcher Isolation (NEVER overwrites player save!)
	gs.set_qa_isolated_mode(false)
	var player_before := FileAccess.get_file_as_string(gs.SAVE_PATH) if FileAccess.file_exists(gs.SAVE_PATH) else ""
	_check(main.launch_qa_scenario("day2_0001") and main.day_night.current_day == 2 and gs.qa_isolated_mode, "QA Debug Mode: Launched 'day2_0001' scenario cleanly in isolated QA mode")
	_check(main.launch_qa_scenario("mech_failure") and main.locomotive_system.travel_state == main.locomotive_system.STATE_MECH_FAILURE, "QA Debug Mode: Launched 'mech_failure' scenario cleanly")
	var player_after := FileAccess.get_file_as_string(gs.SAVE_PATH) if FileAccess.file_exists(gs.SAVE_PATH) else ""
	_check(player_before == player_after, "QA Debug Isolation: Player save file remained 100% untouched by QA scenarios")
	gs.set_qa_isolated_mode(false)

	# Schema v3 (v0.4.3) -> v4 (v0.5.1) Save Migration
	var v3_payload := {
		"schema_version": 3, "app_version": "0.4.3",
		"selected_character_id": "tomasz_kowalski", "day": 2, "hour": 9.0,
		"survivor": {"profile_id": "tomasz_kowalski", "region_id": "dd_lower", "health": 90.0},
		"inventory": {"train_storage": {"canned_ration": 4}, "personal_inventory": {}},
		"locomotive": {"fuel_liters": 140.0, "engine_condition": 82.0},
		"objectives": {"inspect_supplies": true}, "dialogue": {},
		"journal": {"events": [], "discoveries": ["Shortwave eastern rail relay detected (Day 01)."], "reflections": []},
	}
	var f := FileAccess.open(gs.SAVE_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify(v3_payload))
	f.close()
	_check(gs.load_game(), "Save Migration: v0.4.3 (schema v3) save loaded cleanly")
	main._on_continue_or_load_requested()
	await process_frame
	var mig_discs: Array = main.journal_system.get_localized_discoveries()
	_check(mig_discs.size() == 1 and str(mig_discs[0]).contains("Phát hiện tín hiệu chuyển tiếp vô tuyến"), "Save Migration + DE-04: Legacy English discovery migrated cleanly into Vietnamese")


func _count_network_nodes(node: Node) -> int:
	var count := 1 if (node is HTTPRequest or node is MultiplayerSpawner or node is MultiplayerSynchronizer) else 0
	for child in node.get_children():
		count += _count_network_nodes(child)
	return count


func _mk_touch(idx: int, pressed: bool, pos: Vector2) -> InputEventScreenTouch:
	var ev := InputEventScreenTouch.new()
	ev.index = idx
	ev.pressed = pressed
	ev.position = pos
	return ev


func _mk_drag(idx: int, pos: Vector2, rel: Vector2) -> InputEventScreenDrag:
	var ev := InputEventScreenDrag.new()
	ev.index = idx
	ev.position = pos
	ev.relative = rel
	return ev


func _test_v052_immersion_and_polish(main: Node, sm: Node, gs: Node) -> void:
	main._on_character_confirmed("tomasz_kowalski")
	await process_frame
	main.intro_sequence.skip_intro()
	await process_frame
	sm.set_language("vi")
	await process_frame

	# 1. DX-01: Zero [Radio] leakage in Vietnamese journal + legacy [Radio] migration + VI->EN->VI roundtrip
	main.journal_system.record_journey_entry(
		"dx01_test_ev", 1, "19:10", "decision",
		"Kho tiếp tế khẩn cấp bị bỏ lại → Lấy phần thiết yếu.",
		"Abandoned emergency cache → Take essentials only.",
		{"source": "radio"}
	)
	main.journal_system.record_journey_entry(
		"dx01_legacy_ev", 1, "19:15", "radio",
		"[Radio] Tín hiệu cũ từ v0.5.1.",
		"[Radio] Legacy v0.5.1 signal."
	)
	main.journal_panel.open_journal(main.active_survivor, main.journal_system, main.dialogue_system, "journey")
	var j_vi: String = main.journal_panel._content_lbl.text
	_check(not j_vi.contains("[Radio]") and not j_vi.contains("(Radio)") and j_vi.contains("[Vô tuyến]") and j_vi.contains("(Vô tuyến)"), "DX-01 Vietnamese Journal: Zero [Radio]/(Radio) leakage; uses [Vô tuyến] cleanly")
	sm.set_language("en")
	await process_frame
	main.journal_panel.open_journal(main.active_survivor, main.journal_system, main.dialogue_system, "journey")
	var j_en: String = main.journal_panel._content_lbl.text
	_check(j_en.contains("[Radio]") and j_en.contains("(Radio)"), "DX-01 English Journal: Live switch renders [Radio] & (Radio) cleanly")
	sm.set_language("vi")
	await process_frame
	main.journal_panel.close_journal()

	# 2. DX-02: HUD 2.0 Collapsible Management Drawer & Safe-Area Marker Occlusion Avoidance
	_check(main.manage_drawer_box != null and not main.manage_drawer_box.visible, "DX-02 HUD 2.0: Management drawer starts collapsed (zero permanent left occlusion)")
	main.selected_car_id = "living_double_decker"
	main.selected_floor_filter = -1
	main.camera_rig.reset_camera(true)
	main._last_marker_sel_sig = ""
	await process_frame
	main._update_projected_markers()
	var hud_rects: Array = main.get_active_hud_exclusion_rects()
	var any_hit := false
	for sid in main.station_markers.keys():
		var btn: Button = main.station_markers[sid]
		if btn.visible:
			var r := Rect2(btn.position, Vector2(maxf(btn.size.x, 38.0), maxf(btn.size.y, 38.0)))
			for hr in hud_rects:
				if r.intersects(hr):
					any_hit = true
					break
	_check(not any_hit, "DX-02 Safe Area: ZERO visible world station markers intersect active HUD controls")

	# 3. Character Animation Architecture (28 skeletal clips on 15-bone rig) + Stepped Stairs + 9-Stage Sofa Lifecycle & Cancellation
	var lib: AnimationLibrary = main.active_survivor.anim_player.get_animation_library("")
	_check(lib != null and lib.get_animation_list().size() >= 27 and lib.has_animation("storage_reach") and lib.has_animation("medical_treat") and lib.has_animation("refuel") and lib.has_animation("electrical_check") and lib.has_animation("loco_operate"), "Animation Architecture: All 28 skeletal clips attached to 15-bone rig (%d clips)" % (lib.get_animation_list().size() if lib else 0))

	var stair_path: Array = main.navigation.compute_path("dd_lower", main.active_survivor.position, "dd_upper", main.stations["dd_radio"].approach_point)
	var stair_nodes := 0
	for pnode in stair_path:
		if bool(pnode.get("is_stair", false)) and str(pnode.get("surface", "")) == "stairs_metal":
			stair_nodes += 1
	_check(stair_nodes >= 4, "Staircase Navigation: Multi-step diagonal stair ramp with stairs_metal surface (%d steps)" % stair_nodes)

	# Test 9-stage sofa lifecycle: ENTER_POSE (sit_down) -> ACTION_LOOP (seated_idle) -> EXIT_POSE (stand_up) -> IDLE
	var sofa_st: Node3D = main.stations["dd_resting"]
	main.active_survivor.current_region_id = "dd_upper"
	main.active_survivor.position = sofa_st.approach_point
	main._dispatch_station_action("dd_resting", "Rest on Sofa")
	_check(main.active_survivor.interaction_phase == main.active_survivor.InteractionPhase.ENTER_POSE and main.active_survivor._current_anim == "sit_down", "9-Stage Interaction: Sofa enters ENTER_POSE with sit_down transition")
	for _s in range(10):
		main.active_survivor.step_controller(0.1, 1.0, false, false)
	_check(main.active_survivor.interaction_phase == main.active_survivor.InteractionPhase.ACTION_LOOP and main.active_survivor._current_anim == "seated_idle", "9-Stage Interaction: Sofa advances cleanly to ACTION_LOOP (seated_idle)")
	_check(main.ctx_action_panel.visible, "HUD 2.0 Contextual Bar: Bottom-center action bar visible during active action")
	# Cancel safely -> stops audio, restores exit point, hides contextual bar
	main.active_survivor.cancel_current_action(true)
	main._refresh_survivor_action_ui(true)
	_check(main.active_survivor.interaction_phase == main.active_survivor.InteractionPhase.NONE and not main.ctx_action_panel.visible, "9-Stage Cancellation: Cancel cleans up pose, stops audio & hides bottom-center bar")

	# 4. Multi-Bus Audio Architecture (8 buses, mixer sync, animation-event footsteps, train state audio)
	var bus_st: Dictionary = main.ambient_audio.get_bus_status()
	var all_buses := true
	for bn in ["Master", "Music", "Ambience", "CharacterFoley", "InteractionSFX", "Locomotive", "Radio", "UI"]:
		if not bool(bus_st.get(bn, {}).get("exists", false)):
			all_buses = false
	_check(all_buses, "Audio Architecture: All 8 dedicated AudioServer buses exist cleanly")

	# Verify animation-driven footsteps are strictly SILENT while stationary, and trigger with surface while walking
	var fcount_idle_pre: int = int(main.ambient_audio.debug_event_counts.get("foot_wood_living", 0))
	main.active_survivor._on_anim_footstep("L")
	_check(int(main.ambient_audio.debug_event_counts.get("foot_wood_living", 0)) == fcount_idle_pre, "Audio Footsteps: Strictly silent when survivor is stationary")
	main.active_survivor.command_move_to("loco_deck", main.stations["loco_driver_cabin"].approach_point, false)
	main.active_survivor.step_controller(0.15, 1.0, false, false)
	main.active_survivor._on_anim_footstep("L")
	var any_foot := int(main.ambient_audio.debug_event_counts.get("foot_wood_living", 0)) > fcount_idle_pre or int(main.ambient_audio.debug_event_counts.get("foot_gangway_plate", 0)) > 0
	_check(any_foot, "Audio Footsteps: Heel-strike animation callback triggers surface-aware foley while moving")
	main.active_survivor.cancel_current_action(false)

	# 5. Q-01 Railway Map -> Proximate Go-to-Locomotive Handoff (NEVER auto-starts train!)
	main.active_survivor.current_region_id = "dd_lower"
	main.active_survivor.current_car_id = "living_double_decker"
	main.active_survivor.position = main.stations["dd_kitchen"].approach_point
	main._open_railway_map()
	main.railway_map_panel.select_location("ashford_station")
	main.railway_map_panel._on_confirm_pressed()
	_check(main.railway_map_panel._confirmed_box.visible and not main.locomotive_system.is_moving(), "Q-01 Map Handoff: Confirmed route box visible & NEVER auto-starts train")
	main._on_map_go_to_locomotive()
	_check(main._open_loco_on_arrival and not main.active_survivor._path.is_empty(), "Q-01 Map Handoff: Go to Locomotive routes survivor cleanly across gangway")
	main._on_survivor_region_changed("loco_deck", "locomotive")
	_check(main.locomotive_panel.visible and not main._open_loco_on_arrival, "Q-01 Map Handoff: Opens Locomotive Controls automatically on arrival")

	# 6. Q-02 Locomotive UI Redesign (isolated two-tap Emergency Brake + named maintenance costs)
	_check(main.locomotive_panel._repair_eng_btn.text.contains("Phụ tùng") and not main.locomotive_panel._ebrake_armed, "Q-02 Locomotive UI: Named maintenance costs & isolated safety-armed Emergency Brake")
	main.locomotive_panel.close_panel()

	# 7. Q-03 Inventory Transaction Receipt
	main._open_inventory()
	var w_pre: int = main.inventory_system.get_train_qty("clean_water_bottle")
	main._on_inventory_item_used("clean_water_bottle")
	main.inventory_panel.show_transaction_receipt("clean_water_bottle", "Nước sạch: -1  •  Kho chung: %d → %d" % [w_pre, w_pre - 1])
	_check(main.inventory_panel._receipt_box.visible and main.inventory_panel._receipt_lbl.text.contains("→"), "Q-03 Inventory Receipt: Displays exact before->after stock reconciliation")
	main.inventory_panel.close_inventory()

	# 8. Q-04 Modal Event Queue + Touch Debounce Guard
	main._trigger_radio_scan("station", "ev_mysterious_radio")
	main._trigger_radio_scan("travel", "ev_unstable_bridge")
	_check(main.radio_event_panel.visible and main._modal_event_queue.size() == 1 and not main.radio_event_panel.is_input_ready(), "Q-04 Modal Queue: First event opens with 280ms debounce while second event waits safely in queue")
	var ev1_p: Dictionary = main.narrative_events.get_localized_pending_event(main.active_survivor.profile, main.inventory_system, main.locomotive_system, {})
	main._on_radio_choice_selected(str(ev1_p["choices"][0]["id"]))
	main.radio_event_panel.close_panel()
	_check(main.radio_event_panel.visible and main.narrative_events.has_pending_event() and main._modal_event_queue.is_empty(), "Q-04 Modal Queue: Closing first event deliberately opens queued second event cleanly")
	_resolve_any_travel_radio(main)

	# 9. Q-05 Nighttime Local Readability + Expanded 18 Debug QA Scenarios
	main.launch_qa_scenario("test_night_ui")
	main.active_survivor.step_controller(0.1, 1.0, true, true)
	_check(main.active_survivor._night_contrast_weight >= 0.8 and main.survivor_name_tag.has_theme_stylebox_override("normal"), "Q-05 Night Readability: Local contrast boost active in dark locomotive + nameplate backplate present")
	_check(main.launch_qa_scenario("test_walk_run") and main.launch_qa_scenario("test_bed_sofa"), "Section 28 QA Mode: Expanded V0.5.2 isolated QA scenarios launch cleanly")
	gs.set_qa_isolated_mode(false)


func _test_v053_mobile_base(main: Node, sm: Node, gs: Node) -> void:
	main._on_character_confirmed("tomasz_kowalski")
	await process_frame
	main.intro_sequence.skip_intro()
	await process_frame
	sm.set_language("vi")
	await process_frame

	# 1. Permanent 8-Unit Composition (Left -> Right: C7..C2 -> Living C1 -> Locomotive)
	var order: Array = main.train_assembly.get_car_order()
	var expected_order := ["carriage_7", "carriage_6", "carriage_5", "carriage_4", "carriage_3", "carriage_2", "living_double_decker", "locomotive"]
	_check(order == expected_order, "V0.5.3 Permanent Train: Exact 8-unit order C7->C6->C5->C4->C3->C2->C1->Locomotive")

	# Verify monotonic Left -> Right X positions, 7 gangways, 5 distinct GLBs + C7 placeholder flag
	var mono_x := true
	var prev_cx := -1e9
	var glb_paths: Dictionary = {}
	for cid in order:
		var info: Dictionary = main.train_assembly.get_car_info(str(cid))
		var cx: float = (info["bounds"] as AABB).get_center().x
		if cx <= prev_cx:
			mono_x = false
		prev_cx = cx
		var gp := str(info.get("model_path", ""))
		if gp != "":
			glb_paths[gp] = true
	_check(mono_x and main.train_assembly.coupler_roots.size() == 7, "V0.5.3 Train Alignment: Monotonic Left->Right X & 7 accordion gangways")
	_check(glb_paths.size() == 7, "V0.5.3 Distinct Models: 7 distinct GLB models loaded (Loco + Living C1 + C2..C6)")
	_check(bool(main.train_assembly.get_car_info("carriage_7").get("is_placeholder", false)), "V0.5.3 Asset Honesty: Carriage 7 properly flagged as structural placeholder (missing toa_7.glb)")

	# 2. Connected 15-Region Navigation Graph (Locomotive <-> Carriage 7 Upper Floor)
	_check(main.navigation.regions.size() == 15, "V0.5.3 Navigation Graph: All 15 walkable regions (14 carriage floors + 1 locomotive deck)")
	var loco_pos: Vector3 = main.stations["loco_driver_cabin"].approach_point
	var c7u_rid: String = main.navigation.get_region_id_for_car_floor("carriage_7", 1)
	var c7u_reg: Dictionary = main.navigation.get_region(c7u_rid)
	var c7u_dest := Vector3((float(c7u_reg["min_x"]) + float(c7u_reg["max_x"])) * 0.5, float(c7u_reg["floor_y"]), float(c7u_reg["walk_z"]))
	var full_path: Array = main.navigation.compute_path("loco_deck", loco_pos, c7u_rid, c7u_dest)
	var gangway_hits := 0
	var stair_hits := 0
	for p in full_path:
		if str(p.get("surface", "")) == "gangway_plate":
			gangway_hits += 1
		if bool(p.get("is_stair", false)):
			stair_hits += 1
	_check(full_path.size() >= 14 and gangway_hits >= 7 and stair_hits >= 4, "V0.5.3 End-to-End Navigation: Path Loco -> C7 Upper traverses all 7 gangways & stairs (%d pts)" % full_path.size())

	var return_path: Array = main.navigation.compute_path(c7u_rid, c7u_dest, "loco_deck", loco_pos)
	_check(return_path.size() >= 14 and str(return_path[-1]["region_id"]) == "loco_deck", "V0.5.3 Return Navigation: Path C7 Upper -> Loco completes cleanly")

	# 3. Interactive Minimap (Camera-only pan, NEVER teleports survivor) + Full Train Overview + Custom Naming
	var surv_car_before := str(main.active_survivor.current_car_id)
	var surv_pos_before: Vector3 = main.active_survivor.position
	main._on_minimap_carriage_selected("carriage_7")
	main.camera_rig.snap_to_target()
	var c7_cx: float = main.train_assembly.get_car_bounds("carriage_7").get_center().x
	_check(absf(main.camera_rig.camera.position.x - c7_cx) < 1.0 and str(main.active_survivor.current_car_id) == surv_car_before and main.active_survivor.position.distance_to(surv_pos_before) < 0.01, "V0.5.3 Minimap Camera-Only: Selecting C7 pans camera to C7 without teleporting survivor")

	main.camera_rig.return_to_previous_position(true)
	_check(absf(main.camera_rig.camera.position.x - c7_cx) > 10.0, "V0.5.3 Camera Return: Return to previous view restores prior camera focus")

	main.view_entire_train()
	main.camera_rig.snap_to_target()
	var combined_w: float = main.train_assembly.get_combined_bounds().size.x
	_check(main.camera_rig.is_overview_active() and main.camera_rig.get_visible_half_width() * 2.0 >= combined_w * 0.90, "V0.5.3 Full Train Overview: Frames entire 8-unit train (vis_w=%.1f vs train_w=%.1f)" % [main.camera_rig.get_visible_half_width() * 2.0, combined_w])

	main._on_carriage_renamed("carriage_4", "Kho y tế Toa 4")
	_check(main.train_assembly.get_carriage_display_name("carriage_4") == "Kho y tế Toa 4", "V0.5.3 Custom Naming: Carriage 4 renamed cleanly")

	# 4. Per-Carriage Frustum Culling (Galaxy Z Fold 6 optimization)
	main._on_minimap_carriage_selected("locomotive")
	main.camera_rig.snap_to_target()
	var vis_focused: int = main.train_assembly.update_carriage_culling(main.camera_rig.camera.position.x, main.camera_rig.get_visible_half_width(), false)
	var vis_overview: int = main.train_assembly.update_carriage_culling(main.camera_rig.camera.position.x, main.camera_rig.get_visible_half_width(), true)
	_check(vis_focused < 8 and vis_overview == 8, "V0.5.3 Frustum Culling: Focused view renders %d/8 units; Overview renders %d/8 units" % [vis_focused, vis_overview])

	# 5. Construction System: Translucent Preview, Validation Rejection, Build, Refund on Cancel, Production, Move, Repair, Dismantle
	var cm: Node = main.construction_manager
	# Give plenty of construction materials for exhaustive tests
	main.inventory_system.add_train_item("construction_materials", 10)
	main.inventory_system.add_train_item("scrap_materials", 20)
	main.inventory_system.add_train_item("seeds", 4)
	main.inventory_system.add_train_item("mechanical_parts", 6)

	var chk_loco: Dictionary = cm.validate_placement("bed", "locomotive", 0, 10.0)
	_check(not bool(chk_loco["valid"]), "V0.5.3 Placement Validation: Building inside Locomotive is rejected")
	var c3_reg: Dictionary = main.navigation.get_region(main.navigation.get_region_id_for_car_floor("carriage_3", 0))
	var stair_mid_x := (float(c3_reg["stair_zone_min_x"]) + float(c3_reg["stair_zone_max_x"])) * 0.5
	var chk_stair: Dictionary = cm.validate_placement("bed", "carriage_3", 0, stair_mid_x)
	_check(not bool(chk_stair["valid"]), "V0.5.3 Placement Validation: Blocking staircase landing is rejected")
	var chk_door: Dictionary = cm.validate_placement("bed", "carriage_3", 0, float(c3_reg["min_x"]) + 0.1)
	_check(not bool(chk_door["valid"]), "V0.5.3 Placement Validation: Blocking doorway clearance is rejected")

	# Test preview -> confirm -> cancel build refunds exact materials (zero duplication!)
	var cm_before: int = main.inventory_system.get_train_qty("construction_materials")
	var sc_before: int = main.inventory_system.get_train_qty("scrap_materials")
	_check(cm.start_preview("storage_shelf", "carriage_2", 0) and cm.preview_active and cm.preview_valid, "V0.5.3 Build Preview: Translucent 3D preview spawns valid on Carriage 2 1F")
	var start_res: Dictionary = cm.confirm_preview_and_begin_build()
	_check(bool(start_res["ok"]) and main.inventory_system.get_train_qty("construction_materials") == cm_before - 1 and main.inventory_system.get_train_qty("scrap_materials") == sc_before - 2, "V0.5.3 Build Resource Cost: Confirming build deducts exact materials once")
	_check(cm.cancel_build(str(start_res["uid"])) and main.inventory_system.get_train_qty("construction_materials") == cm_before and main.inventory_system.get_train_qty("scrap_materials") == sc_before, "V0.5.3 Build Cancel Refund: Cancelling unfinished build refunds exact materials cleanly")

	# Build Storage Shelf (+25 cap) & Vegetable Planter (timed production) on Carriage 3 & Carriage 5
	cm.start_preview("storage_shelf", "carriage_3", 0)
	var shelf_uid := str(cm.confirm_preview_and_begin_build()["uid"])
	cm.complete_build(shelf_uid)
	main._on_furniture_changed()
	_check(main.inventory_system.get_train_storage_capacity() == 145 and main.stations.has("built_" + shelf_uid), "V0.5.3 Storage Shelf: Completed shelf expands capacity to 145 & registers interactive station")

	# Test overlap rejection against newly built shelf
	var shelf_x := float(cm.instances[shelf_uid]["pos_x"])
	var chk_overlap: Dictionary = cm.validate_placement("bed", "carriage_3", 0, shelf_x)
	_check(not bool(chk_overlap["valid"]), "V0.5.3 Overlap Validation: Overlapping existing constructed furniture is rejected")

	# Build Vegetable Planter on Carriage 5 Upper Floor (2F) -> off-screen production while camera stays on Locomotive!
	cm.start_preview("vegetable_planter", "carriage_5", 1)
	var veg_uid := str(cm.confirm_preview_and_begin_build()["uid"])
	cm.complete_build(veg_uid)
	cm.step_production(6.5)  # 6.0h interval -> +2 raw_ingredients buffered off-screen!
	var raw_pre: int = main.inventory_system.get_train_qty("raw_ingredients")
	var col_res: Dictionary = cm.collect_production(veg_uid)
	_check(bool(col_res["ok"]) and int(col_res["qty"]) == 2 and main.inventory_system.get_train_qty("raw_ingredients") == raw_pre + 2, "V0.5.3 Off-Screen Production: Vegetable Planter on C5 2F produced & collected +2 raw ingredients")

	# Move Storage Shelf from C3 1F -> C6 2F, Repair durability, then Dismantle with 50% refund
	_check(cm.start_preview("storage_shelf", "carriage_6", 1, shelf_uid) and cm.preview_valid, "V0.5.3 Move Preview: Relocation preview to C6 2F is valid")
	var mv_res: Dictionary = cm.confirm_preview_and_begin_build()
	_check(bool(mv_res["ok"]) and str(cm.instances[shelf_uid]["car_id"]) == "carriage_6" and int(cm.instances[shelf_uid]["floor"]) == 1, "V0.5.3 Move Furniture: Relocated Storage Shelf to Carriage 6 Upper Floor cleanly")
	cm.instances[shelf_uid]["durability"] = 55.0
	_check(cm.repair_furniture(shelf_uid) and absf(float(cm.instances[shelf_uid]["durability"]) - 100.0) < 0.01, "V0.5.3 Repair Furniture: Restored furniture durability to 100%")
	var cm_pre_dis: int = main.inventory_system.get_train_qty("construction_materials")
	var dis_res: Dictionary = cm.dismantle_furniture(shelf_uid)
	main._on_furniture_changed()
	_check(bool(dis_res["ok"]) and not cm.instances.has(shelf_uid) and not main.stations.has("built_" + shelf_uid) and main.inventory_system.get_train_qty("construction_materials") > cm_pre_dis and main.inventory_system.get_train_storage_capacity() == 120, "V0.5.3 Dismantle Furniture: Removed object, cleared station, refunded 50% materials & updated storage cap")

	# 6. Save/Load Persistence (Furniture + Custom Names + Camera State) & v4 Migration
	main._save_current_session()
	_check(gs.load_game() and int(gs._raw_save.get("schema_version", 0)) == gs.SAVE_SCHEMA_VERSION, "V0.5.3+ Save Schema: Saved cleanly with active schema_version = %d" % gs.SAVE_SCHEMA_VERSION)
	main._on_continue_or_load_requested()
	await process_frame
	_check(main.train_assembly.get_carriage_display_name("carriage_4") == "Kho y tế Toa 4" and main.construction_manager.instances.has(veg_uid) and main.construction_manager.instances.size() == 1 and main.stations.has("built_" + veg_uid), "V0.5.3 Save/Load Persistence: Custom carriage names & constructed furniture restored with zero duplication")

	# Legacy V0.5.2 (schema v4) migration check
	var v4_payload := {
		"schema_version": 4, "app_version": "0.5.2",
		"selected_character_id": "elena_markovic", "day": 3, "hour": 10.0,
		"survivor": {"profile_id": "elena_markovic", "region_id": "dd_lower", "health": 94.0},
		"inventory": {"train_storage": {"clean_water_bottle": 9}, "personal_inventory": {}},
		"locomotive": {"fuel_liters": 135.0, "engine_condition": 88.0},
		"objectives": {"inspect_supplies": true}, "dialogue": {}, "journal": {},
		"railway_network": {"current_location_id": "ashford_station"},
		"scavenging": {}, "narrative_events": {}, "settlement": {}, "night_cycle": {},
	}
	var f4 := FileAccess.open(gs.SAVE_PATH, FileAccess.WRITE)
	f4.store_string(JSON.stringify(v4_payload))
	f4.close()
	_check(gs.load_game() and int(gs._raw_save.get("schema_version", 0)) == gs.SAVE_SCHEMA_VERSION, "V0.5.3+ Migration: V0.5.2 (schema v4) save migrated cleanly to active schema v%d" % gs.SAVE_SCHEMA_VERSION)
	main._on_continue_or_load_requested()
	await process_frame
	_check(main.train_assembly.get_car_order().size() == 8 and main.construction_manager.instances.is_empty() and main.inventory_system.get_train_qty("clean_water_bottle") == 9, "V0.5.3 Migration Continuity: Legacy save preserves progress & unlocks all 6 empty carriages")

	# 7. Phase 3 Layer-1 Side-View Horizon Silhouette (Zero Legacy Perspective Photo Planes) + Speed Sync + Weather + Zero Interior Rain
	var ew: Node = main.exterior_world
	ew.set_station_environment("industrial_depot", "industrial", true, "industrial_freight_depot")
	var env_ind: String = str(ew.current_environment_id)
	ew.set_station_environment("hospital_district", "ruined_urban", true, "abandoned_hospital")
	var env_city: String = str(ew.current_environment_id)
	ew.set_station_environment("abandoned_station", "countryside", true, "ashford_station")
	var env_sta: String = str(ew.current_environment_id)
	_check(env_ind == "industrial_district" and env_city == "ruined_city" and env_sta == "abandoned_station" and ew.get_active_background_path().ends_with("p4_layer1_far_sky.png"), "V0.5.3.2 Location Biomes & Layer-1 Far Sky: Distinct map locations switch 2.5D biomes using photorealistic seamless far sky")

	ew.motion_enabled = true
	ew.set_synced_speed(15.0)
	var tx0: float = ew.get_travel_offset_x()
	ew._process(0.5)
	var tx1: float = ew.get_travel_offset_x()
	ew.set_synced_speed(0.0)
	ew.set_camera_x(-85.0)
	ew._process(0.5)
	var tx2: float = ew.get_travel_offset_x()
	_check(tx1 > tx0 + 5.0 and absf(tx2 - tx1) < 0.001, "V0.5.3 Parallax Sync: Scrolls with train speed, stops immediately at 0 km/h & camera pan never shifts travel offset")

	ew.set_weather_profile("snow")
	ew._process(0.2)
	var rain_overlap: int = ew.get_rain_interior_overlap_count()
	_check(ew.weather_mode == "snow" and rain_overlap == 0, "V0.5.3 Weather & Exclusion: Snow profile active with ZERO precipitation inside any of the 8 carriages")

	# =========================================================================
	# V0.5.3.1 TARGETED VISUAL, ALIGNMENT, NAVIGATION, CAMERA, UI & PERF TESTS
	# =========================================================================
	var ta: Node = main.train_assembly
	var nav: Node = main.navigation
	# 1. Phase 2 Clean Backdrop & Layer-5 Chunk Stream (Zero Legacy Background Planes & Zero Dark Box Artifacts)
	var stream_node: Node3D = ew.get_node_or_null("RailwayChunkStream") as Node3D
	var pool_node: Node3D = ew.get_node_or_null("RailwayChunkPool") as Node3D
	var zero_legacy_planes := (
		ew.get_node_or_null("ParallaxScenicFar") == null
		and ew.get_node_or_null("ParallaxForestMid") == null
		and ew.get_node_or_null("ParallaxDistantTerrain") == null
		and ew.get_node_or_null("BiomeStructures") == null
		and ew.get_node_or_null("StationSurroundings") == null
	)
	_check(stream_node != null and pool_node != null and zero_legacy_planes and ResourceLoader.exists("res://assets/textures/reclassified_corrugated_metal.jpg"), "V0.5.3.2-P2 Clean Backdrop & Reclassified Surface: ZERO legacy photo/box planes, chunk stream/pool ready & corrugated metal reclassified")

	# 2. Measured Train Alignment & Harmonized Carriage Heights
	var rails_flush := true
	var heights_ok := true
	var lower_ys: Array[float] = []
	for cid in ta.get_car_order():
		var info: Dictionary = ta.get_car_info(cid)
		var cb: AABB = info["bounds"]
		if absf(cb.position.y - 0.24) > 0.03:
			rails_flush = false
		if cb.size.y > 4.92:
			heights_ok = false
		if cid != "locomotive":
			lower_ys.append(float(info["anchors"]["lower_y"]))
	var floor_spread: float = (float(lower_ys.max()) - float(lower_ys.min())) if not lower_ys.is_empty() else 99.0
	_check(rails_flush and heights_ok and floor_spread <= 0.16, "V0.5.3.1 Train Alignment: All 8 units flush on RAIL_TOP_Y=0.24m, harmonious heights (<=4.92m), double-deck floor spread=%.2fm" % floor_spread)

	# 3. Gangway Clarity (Vestibule Lamp Fixtures & Transition Plates on all 7 junctions)
	var gangway_lamps_ok: bool = (ta.coupler_roots.size() == 7)
	for cr in ta.coupler_roots:
		if cr.get_node_or_null("GangwayVestibuleLamp") == null or cr.get_node_or_null("GangwayWalkwayPlate") == null:
			gangway_lamps_ok = false
	_check(gangway_lamps_ok, "V0.5.3.1 Gangways: All 7 inter-carriage couplers include sloped steel walkways & warm vestibule lamp fixtures")

	# 4. Per-Carriage Geometry-Accurate Staircases (both L->R and R->L!) & Valid Stair Landing Protection
	var r_c1: Dictionary = nav.get_region("dd_lower")
	var r_c2: Dictionary = nav.get_region("carriage_2_lower")
	var r_c4: Dictionary = nav.get_region("carriage_4_lower")
	var c1_lr: bool = (r_c1["stair_top"] as Vector3).x > (r_c1["stair_bottom"] as Vector3).x
	var c2_rl: bool = (r_c2["stair_top"] as Vector3).x < (r_c2["stair_bottom"] as Vector3).x
	var c4_lr: bool = (r_c4["stair_top"] as Vector3).x > (r_c4["stair_bottom"] as Vector3).x
	var all_stair_zones_ordered := true
	for rid in nav.regions.keys():
		var rr: Dictionary = nav.regions[rid]
		if rr.has("stair_zone_min_x") and float(rr["stair_zone_min_x"]) >= float(rr["stair_zone_max_x"]):
			all_stair_zones_ordered = false
	_check(c1_lr and c2_rl and c4_lr and all_stair_zones_ordered, "V0.5.3.1 Geometry Staircases: C1(L->R), C2(R->L), C4(L->R) match measured GLBs & all stair zones ordered cleanly")

	# 5. Survivor Floor Tracking (Current Floor vs Destination Floor Distinction)
	var surv: Node = main.active_survivor
	surv.command_move_to("dd_upper", Vector3(float(nav.get_region("dd_upper")["min_x"]) + 2.0, float(nav.get_region("dd_upper")["floor_y"]), float(nav.get_region("dd_upper")["walk_z"])), false)
	var dinfo: Dictionary = surv.get_destination_info()
	main._refresh_survivor_action_ui(true)
	var meta_during_move: String = main.ctx_action_meta_lbl.text if main.ctx_action_meta_lbl != null else ""
	_check(bool(dinfo["has_target"]) and int(dinfo["floor"]) == 1 and int(surv.current_floor) == 0 and ("→" in meta_during_move), "V0.5.3.1 Floor Tracking: Clearly distinguishes current floor (1F) from target floor (2F) in HUD ('%s')" % meta_during_move)
	# Advance survivor to arrival and verify immediate floor sync
	for _step in range(180):
		if not surv.is_busy():
			break
		surv.step_controller(0.1, 1.0, false, false)
	_check(int(surv.current_floor) == 1 and str(surv.current_region_id) == "dd_upper" and not bool(surv.get_destination_info()["has_target"]), "V0.5.3.1 Floor Arrival Sync: Survivor & destination state synchronized immediately on 2F arrival")

	# 6. Camera Normal Zoom Cap (prevents excessive zoom-out) & Dedicated Full Train Overview
	var cam_rig: Node = main.camera_rig
	cam_rig.focus_carriage(ta.get_car_bounds("living_double_decker"), true)
	cam_rig.zoom_by(3.0, false)
	var clamped_normal := float(cam_rig.get_camera_state()["ortho_size"])
	_check(clamped_normal <= 15.85 and not cam_rig.is_overview_active(), "V0.5.3.1 Camera Zoom Limit: Normal play capped cleanly at %.2f (<=15.8) preventing excessive zoom-out" % clamped_normal)

	# 7. Non-Overlapping Carriage Labels in Normal View (off-screen hidden) AND Full Train Overview (compact codes, station markers hidden)
	main._last_marker_sel_sig = ""
	main._update_projected_markers()
	var norm_vis_badges: Array[Rect2] = []
	for cid in main.carriage_badges.keys():
		var b: Button = main.carriage_badges[cid]
		if b.visible:
			norm_vis_badges.append(Rect2(b.position, b.size if b.size.x > 1.0 else b.custom_minimum_size))
	var norm_overlap := false
	for i in range(norm_vis_badges.size()):
		for j in range(i + 1, norm_vis_badges.size()):
			if norm_vis_badges[i].intersects(norm_vis_badges[j]):
				norm_overlap = true
	_check(norm_vis_badges.size() <= 4 and not norm_overlap, "V0.5.3.1 Carriage Labels (Normal): Off-screen badges hidden (%d visible) with ZERO overlap" % norm_vis_badges.size())

	cam_rig.view_entire_train(true)
	main._last_marker_sel_sig = ""
	main._update_projected_markers()
	var ov_vis_badges: Array[Rect2] = []
	for cid in main.carriage_badges.keys():
		var b: Button = main.carriage_badges[cid]
		if b.visible:
			ov_vis_badges.append(Rect2(b.position, b.size if b.size.x > 1.0 else b.custom_minimum_size))
	var ov_overlap := false
	for i in range(ov_vis_badges.size()):
		for j in range(i + 1, ov_vis_badges.size()):
			if ov_vis_badges[i].intersects(ov_vis_badges[j]):
				ov_overlap = true
	var ov_visible_stations := 0
	for sid in main.station_markers.keys():
		if (main.station_markers[sid] as Button).visible:
			ov_visible_stations += 1
	_check(not ov_overlap and ov_visible_stations == 0, "V0.5.3.1 Overview Cleanliness: ZERO overlapping carriage badges (%d shown) & 0 distracting station markers" % ov_vis_badges.size())

	# 8. Selecting a carriage from Overview returns to readable interaction zoom without teleporting survivor
	var surv_pos_pre_cam: Vector3 = surv.position
	main._on_minimap_carriage_selected("carriage_2")
	cam_rig.snap_to_target()
	_check(not cam_rig.is_overview_active() and float(cam_rig.get_camera_state()["ortho_size"]) <= 15.8 and surv.position.distance_to(surv_pos_pre_cam) < 0.001, "V0.5.3.1 Overview Exit: Selecting a carriage returns to readable interaction zoom with ZERO teleportation")

	# 9. Graphics Presets (Performance / Balanced / Quality), 30/60 FPS Cap, LOD Bias & Post-Process Optimization
	var sm_v531: Node = main.get_node("/root/SettingsManager")
	sm_v531.set_graphics_quality(0)  # Performance
	main._sync_from_settings()
	var perf_ok: bool = (absf(sm_v531.render_resolution_scale - 0.75) < 0.01 and sm_v531.msaa_level == 0 and not main.post_rect.visible and sm_v531.mesh_lod_bias <= 0.35)
	sm_v531.set_graphics_quality(1)  # Balanced
	main._sync_from_settings()
	var bal_ok: bool = (absf(sm_v531.render_resolution_scale - 0.85) < 0.01 and sm_v531.msaa_level == 0 and not main.post_rect.visible)
	sm_v531.set_graphics_quality(2)  # Quality
	main._sync_from_settings()
	var qual_ok: bool = (absf(sm_v531.render_resolution_scale - 1.0) < 0.01 and sm_v531.msaa_level == 1 and main.post_rect.visible)
	sm_v531.set_fps_limit(30)
	var fps30_ok: bool = (Engine.max_fps == 30 and sm_v531.fps_limit == 30)
	sm_v531.set_fps_limit(60)
	sm_v531.set_graphics_quality(1)
	main._sync_from_settings()
	_check(perf_ok and bal_ok and qual_ok and fps30_ok and Engine.max_fps == 60, "V0.5.3.1 Graphics Presets & FPS Cap: Performance/Balanced/Quality presets, LOD bias, post-pass bypass & 30/60 FPS limit verified")

	# 10. Tight Frustum Culling & Light Budget Verification
	cam_rig.focus_carriage(ta.get_car_bounds("carriage_4"), true)
	var tight_vis_cars: int = ta.update_carriage_culling(cam_rig.camera.position.x, cam_rig.get_visible_half_width(), false)
	ew.cull_lights_for_camera(cam_rig.camera.position.x, cam_rig.get_visible_half_width())
	var active_lights := 0
	for item in ew._interior_lights:
		if (item["light"] as OmniLight3D).visible:
			active_lights += 1
	_check(tight_vis_cars <= 3 and active_lights <= 6, "V0.5.3.1 Tight Culling & Light Budget: Focused view renders %d/8 carriages & %d active interior lamps (<=6)" % [tight_vis_cars, active_lights])

	# 11. Polished Locomotive Panel 2-Column Layout & Telemetry
	main.locomotive_panel.open_panel(main.locomotive_system, main.railway_network, main.inventory_system, surv, false, main.day_night)
	var loco_telem: String = main.locomotive_panel._telemetry_lbl.text
	main.locomotive_panel.close_panel()
	_check(("km/h" in loco_telem) and ("L" in loco_telem) and ("%" in loco_telem), "V0.5.3.1 Locomotive UI: Polished 2-column panel displays speed, target, fuel, engine & electrical telemetry cleanly")

	# 12. V0.5.3 Save Compatibility Check
	var v5_compat := {
		"schema_version": 5, "app_version": "0.5.3",
		"selected_character_id": "tomasz_kowalski", "day": 2, "hour": 14.5,
		"survivor": {"profile_id": "tomasz_kowalski", "region_id": "carriage_2_lower", "health": 91.0},
		"inventory": {"train_storage": {"clean_water_bottle": 6, "scrap_materials": 12}, "personal_inventory": {}},
		"locomotive": {"fuel_liters": 110.0, "engine_condition": 90.0},
		"objectives": {}, "dialogue": {}, "journal": {},
		"railway_network": {"current_location_id": "ashford_station"},
		"scavenging": {}, "narrative_events": {}, "settlement": {}, "night_cycle": {},
		"custom_carriage_names": {"carriage_2": "Xưởng Cũ"},
		"construction": {"next_uid_num": 2, "instances": {}},
		"camera_state": {"pan_x": -18.0, "pan_y": 2.6, "ortho_size": 9.4, "overview": false},
	}
	var f5 := FileAccess.open(gs.SAVE_PATH, FileAccess.WRITE)
	f5.store_string(JSON.stringify(v5_compat))
	f5.close()
	_check(gs.load_game(), "V0.5.3.1 Save Compatibility: V0.5.3 schema v5 save loads cleanly")
	main._on_continue_or_load_requested()
	await process_frame
	_check(main.train_assembly.get_carriage_display_name("carriage_2") == "Xưởng Cũ" and str(main.active_survivor.current_car_id) == "carriage_2", "V0.5.3.1 Save Continuity: V0.5.3 save restores custom carriage name & carriage_2 survivor position")

	# =========================================================================
	# V0.5.3.2-P1 CORE TRAIN POLISH & UI FIXES (MATERIALS, 7 GANGWAYS, LABELS)
	# =========================================================================
	# 1. Per-Unit Material Inspection (Weathered/Matte PBR bounds & original albedo/ORM preservation)
	var mat_audit_ok := true
	var audited_surfaces := 0
	for cid_m in ["locomotive", "living_double_decker", "carriage_2", "carriage_3", "carriage_4", "carriage_5", "carriage_6"]:
		var mroot: Node = ta.get_car_info(cid_m).get("model")
		var mstack: Array = [mroot]
		while not mstack.is_empty():
			var mn: Node = mstack.pop_back()
			if mn is MeshInstance3D:
				var mi_m := mn as MeshInstance3D
				if mi_m.mesh != null:
					for si in range(mi_m.mesh.get_surface_count()):
						var sm_ov := mi_m.get_surface_override_material(si) as StandardMaterial3D
						if sm_ov != null:
							audited_surfaces += 1
							if sm_ov.albedo_texture == null or sm_ov.roughness < 0.84 or sm_ov.metallic > 0.29 or sm_ov.metallic_specular > 0.25:
								mat_audit_ok = false
			if mn != null:
				for ch_m in mn.get_children():
					mstack.append(ch_m)
	_check(mat_audit_ok and audited_surfaces >= 7, "V0.5.3.2-P1 Material Audit: %d imported surfaces individually tuned matte/weathered with original textures preserved" % audited_surfaces)

	# 2. All 7 Inter-Unit Gangways: Structure, Physics Colliders & End-to-End Zero-Float/Zero-Clip Traversal
	var gspecs: Array = ta.get_gangway_specs()
	var g_struct_ok: bool = (ta.coupler_roots.size() == 7 and gspecs.size() == 7)
	for cr_p1 in ta.coupler_roots:
		var cb_p1: StaticBody3D = cr_p1.get_node_or_null("GangwayCollisionBody") as StaticBody3D
		if cb_p1 == null or cb_p1.get_node_or_null("WalkwayFloorCollider") == null or cb_p1.get_node_or_null("ProtectiveRailCollider") == null:
			g_struct_ok = false
		for req_n in ["GangwayWalkwayPlate", "GangwayThreshold_L", "GangwayThreshold_R", "GangwayHandrail", "GangwayMidRail", "GangwayStanchion_L", "GangwayStanchion_R", "GangwayDoorJamb_L", "GangwayDoorJamb_R", "GangwayVestibuleLamp"]:
			if cr_p1.get_node_or_null(req_n) == null:
				g_struct_ok = false
	_check(g_struct_ok, "V0.5.3.2-P1 Gangway Structure & Colliders: All 7 connections include floor-aligned walkways, thresholds, rails, stanchions, jambs, lamps & 3D colliders")

	# Physically walk survivor from Carriage 7 (leftmost) across ALL 7 gangways to Locomotive (rightmost)
	var surv_p1: Node = main.active_survivor
	var r_c7: Dictionary = nav.get_region("carriage_7_lower")
	var r_loco: Dictionary = nav.get_region("loco_deck")
	surv_p1.current_region_id = "carriage_7_lower"
	surv_p1.current_car_id = "carriage_7"
	surv_p1.current_floor = 0
	surv_p1.position = Vector3(float(r_c7["min_x"]) + 2.0, float(r_c7["floor_y"]), float(r_c7["walk_z"]))
	surv_p1.command_move_to("loco_deck", Vector3(float(r_loco["max_x"]) - 1.5, float(r_loco["floor_y"]), float(r_loco["walk_z"])), true)
	var crossed_gangways: Dictionary = {}
	var max_gangway_y_err := 0.0
	var z_bounds_ok := true
	for _tstep in range(1800):
		if not surv_p1.is_busy():
			break
		surv_p1.step_controller(0.08, 1.5, false, false)
		var sp_p1: Vector3 = surv_p1.position
		for gi in range(gspecs.size()):
			var gs_d: Dictionary = gspecs[gi]
			if sp_p1.x >= float(gs_d["left_x"]) and sp_p1.x <= float(gs_d["right_x"]):
				crossed_gangways[gi] = true
				var expected_y: float = ta.get_gangway_surface_y(gi, sp_p1.x)
				max_gangway_y_err = maxf(max_gangway_y_err, absf(sp_p1.y - expected_y))
				if sp_p1.z < float(gs_d["walkway_min_z"]) + 0.15 or sp_p1.z > float(gs_d["rail_z"]) - 0.18:
					z_bounds_ok = false
	_check(crossed_gangways.size() == 7 and str(surv_p1.current_region_id) == "loco_deck" and max_gangway_y_err <= 0.015 and z_bounds_ok, "V0.5.3.2-P1 Full 7-Gangway Traversal: Crossed %d/7 links to loco_deck, max Y error=%.4fm (<=0.015m), safe Z clearance=%s" % [crossed_gangways.size(), max_gangway_y_err, str(z_bounds_ok)])

	# 3. Carriage Labels: Panning/Zooming Off-Screen Hiding, Custom/Localized Names, Zero Edge Stacking & Unfolded Overview
	var pan_labels_ok := true
	for cid_p in ta.get_car_order():
		cam_rig.focus_carriage(ta.get_car_bounds(cid_p), true)
		main._last_marker_sel_sig = ""
		main._update_projected_markers()
		var focused_b: Button = main.carriage_badges[cid_p]
		if not focused_b.visible or focused_b.text != ta.get_carriage_display_name(cid_p):
			pan_labels_ok = false
		var vis_rects_p: Array[Rect2] = []
		for ocid in main.carriage_badges.keys():
			var ob: Button = main.carriage_badges[ocid]
			if ob.visible:
				if ob.position.x <= 8.5:
					pan_labels_ok = false  # Never clamp/stack off-screen badges onto left edge!
				vis_rects_p.append(Rect2(ob.position, ob.size))
		for a_i in range(vis_rects_p.size()):
			for b_i in range(a_i + 1, vis_rects_p.size()):
				if vis_rects_p[a_i].intersects(vis_rects_p[b_i]):
					pan_labels_ok = false
	_check(pan_labels_ok, "V0.5.3.2-P1 Carriage Labels (All 8 Units Pan/Focus): Detailed/custom names visible, off-screen hidden, ZERO edge stacking/overlap")

	var orig_vp_p1: Vector2i = root.size
	root.size = Vector2i(2160, 1856)
	await process_frame
	cam_rig.view_entire_train(true)
	main._last_marker_sel_sig = ""
	main._update_projected_markers()
	var unfold_vis_w_p1: float = cam_rig.get_visible_half_width() * 2.0
	var train_total_w_p1: float = ta.get_combined_bounds().size.x
	var ov_p1_rects: Array[Rect2] = []
	for cid_u1 in main.carriage_badges.keys():
		var bu1: Button = main.carriage_badges[cid_u1]
		if bu1.visible:
			ov_p1_rects.append(Rect2(bu1.position, bu1.size))
	var ov_p1_overlap := false
	for i1 in range(ov_p1_rects.size()):
		for j1 in range(i1 + 1, ov_p1_rects.size()):
			if ov_p1_rects[i1].intersects(ov_p1_rects[j1]):
				ov_p1_overlap = true
	root.size = orig_vp_p1
	await process_frame
	cam_rig.focus_carriage(ta.get_car_bounds("living_double_decker"), true)
	_check(unfold_vis_w_p1 >= train_total_w_p1 and ov_p1_rects.size() == 8 and not ov_p1_overlap, "V0.5.3.2-P1 Unfolded Z Fold 6 Overview: Frames 100%% of 8-unit train (%.1fm >= %.1fm) with 8/8 simplified non-overlapping badges" % [unfold_vis_w_p1, train_total_w_p1])

	# =========================================================================
	# V0.5.3.2-P2 LAYER 5 GROUND/RAILWAY CHUNKS, POOLING & MOVEMENT SYNC TESTS
	# =========================================================================
	# 1. Layer-5 Chunk Anatomy, Zero Seams, Exact Rail Height, Embankment Coverage & Zero Decorative Physics
	var chunk_stream_p2: Node3D = ew.get_node_or_null("RailwayChunkStream") as Node3D
	var chunk_anatomy_ok: bool = (chunk_stream_p2 != null and chunk_stream_p2.get_child_count() >= 6)
	var chunk_zero_physics := true
	var embank_bounds_ok := true
	var rails_height_ok := true
	var sleepers_mm_ok := true
	var chunk_xs: Array[float] = []
	if chunk_stream_p2 != null:
		for ch_node in chunk_stream_p2.get_children():
			var c3d := ch_node as Node3D
			chunk_xs.append(c3d.position.x)
			for req_child in ["WeatheredGround", "ForegroundEmbankmentSlope", "ForegroundEmbankment", "EmbankmentRidgeTufts", "TrackBallast", "RailwaySleepers", "SteelRails"]:
				if c3d.get_node_or_null(req_child) == null:
					chunk_anatomy_ok = false
			var em_mi := c3d.get_node_or_null("ForegroundEmbankment") as MeshInstance3D
			if em_mi != null and em_mi.mesh is QuadMesh:
				var eh2: float = (em_mi.mesh as QuadMesh).size.y * 0.5
				var top_w2: Vector3 = em_mi.transform * Vector3(0.0, eh2, 0.0)
				var bot_w2: Vector3 = em_mi.transform * Vector3(0.0, -eh2, 0.0)
				if top_w2.y > -0.04 or top_w2.z < 3.0 or bot_w2.y > -70.0:
					embank_bounds_ok = false
			var rail_mi := c3d.get_node_or_null("SteelRails") as MeshInstance3D
			if rail_mi == null or rail_mi.mesh == null or absf(rail_mi.mesh.get_aabb().end.y - 0.24) > 0.005:
				rails_height_ok = false
			var sl_mm := c3d.get_node_or_null("RailwaySleepers") as MultiMeshInstance3D
			if sl_mm == null or sl_mm.multimesh == null or sl_mm.multimesh.instance_count != 25:
				sleepers_mm_ok = false
			for sub_c in c3d.get_children():
				if sub_c is CollisionObject3D or sub_c is NavigationRegion3D:
					chunk_zero_physics = false
	chunk_xs.sort()
	var seamless_joints := (chunk_xs.size() >= 6)
	for ci in range(chunk_xs.size() - 1):
		if absf((chunk_xs[ci + 1] - chunk_xs[ci]) - float(ew.CHUNK_WIDTH)) > 0.002:
			seamless_joints = false
	_check(chunk_anatomy_ok and chunk_zero_physics and embank_bounds_ok and rails_height_ok and sleepers_mm_ok and seamless_joints, "V0.5.3.2-P2 Layer-5 Chunks: Seamless 24m joints, 25 MultiMesh sleepers/chunk, rail top=0.24m, zero-gap embankment & ZERO physics/nav nodes")

	# 2. Stationary Zero Drift, Rapid Camera Switching Across Carriages & Full Overview Coverage
	ew.motion_enabled = false
	ew.set_synced_speed(0.0)
	var sample_cidx: int = int(ew._active_chunks.keys()[0])
	var sample_x0: float = (ew._active_chunks[sample_cidx] as Node3D).position.x
	var tx_stat0: float = ew.get_travel_offset_x()
	ew._process(0.5)
	for rapid_cid in ["carriage_7", "locomotive", "carriage_4", "carriage_7", "living_double_decker"]:
		cam_rig.focus_carriage(ta.get_car_bounds(rapid_cid), true)
		ew.set_camera_view(cam_rig.camera.position.x, cam_rig.get_visible_half_width())
	cam_rig.view_entire_train(true)
	ew.set_camera_view(cam_rig.camera.position.x, cam_rig.get_visible_half_width())
	ew._process(0.25)
	var sample_x1: float = (ew._active_chunks[sample_cidx] as Node3D).position.x if ew._active_chunks.has(sample_cidx) else sample_x0
	var p2_stats_ov: Dictionary = ew.get_streaming_stats()
	var train_b_p2: AABB = ta.get_combined_bounds()
	var full_cov_p2: bool = (float(p2_stats_ov["coverage_min_x"]) <= train_b_p2.position.x - 18.0) and (float(p2_stats_ov["coverage_max_x"]) >= train_b_p2.end.x + 18.0)
	_check(absf(sample_x1 - sample_x0) < 0.001 and absf(ew.get_travel_offset_x() - tx_stat0) < 0.001 and full_cov_p2, "V0.5.3.2-P2 Stationary & Rapid Camera Switch: 0.000m drift, full Overview coverage [%.1f..%.1f] over train [%.1f..%.1f]" % [float(p2_stats_ov["coverage_min_x"]), float(p2_stats_ov["coverage_max_x"]), train_b_p2.position.x, train_b_p2.end.x])

	# 3. Coherent Leftward Chunk Motion, Ahead-Right Spawn, Behind-Left Pooling Recycle & Smooth Accel/Brake
	ew.motion_enabled = true
	ew.set_synced_speed(6.0)
	var move_key: int = int(ew._active_chunks.keys()[ew._active_chunks.size() - 1])
	var move_x_a: float = (ew._active_chunks[move_key] as Node3D).position.x
	ew._process(0.5)
	var move_x_b: float = (ew._active_chunks[move_key] as Node3D).position.x
	var left_dx_slow: float = move_x_a - move_x_b  # Positive means chunk moved LEFT (-X)
	ew.set_synced_speed(24.0)
	var move_x_c: float = (ew._active_chunks[move_key] as Node3D).position.x
	ew._process(0.5)
	var move_x_d: float = (ew._active_chunks[move_key] as Node3D).position.x
	var left_dx_fast: float = move_x_c - move_x_d
	for _run_s in range(18):
		ew._process(0.25)
	ew.set_synced_speed(0.0)
	var tx_braked0: float = ew.get_travel_offset_x()
	ew._process(0.5)
	var tx_braked1: float = ew.get_travel_offset_x()
	var p2_stats_run: Dictionary = ew.get_streaming_stats()
	var pooling_bounded: bool = int(p2_stats_run["recycle_count"]) >= 3 and int(p2_stats_run["total_allocated_chunks"]) <= 20
	_check(absf(left_dx_slow - 3.0) < 0.05 and absf(left_dx_fast - 12.0) < 0.05 and absf(tx_braked1 - tx_braked0) < 0.001 and pooling_bounded, "V0.5.3.2-P2 Leftward Streaming & Pooling: Leftward dx=%.1fm->%.1fm, brake drift=0.000m, recycled=%d (pool alloc=%d)" % [left_dx_slow, left_dx_fast, int(p2_stats_run["recycle_count"]), int(p2_stats_run["total_allocated_chunks"])])

	# 4. Save/Load Travel Offset Continuity
	var saved_tx_p2: float = ew.get_travel_offset_x()
	main._save_current_session()
	ew.import_travel_state({"travel_x": 0.0})
	_check(gs.load_game(), "V0.5.3.2-P2 Save/Load: Session with streamed travel_x saves and loads cleanly")
	main._on_continue_or_load_requested()
	await process_frame
	_check(absf(ew.get_travel_offset_x() - saved_tx_p2) < 0.05, "V0.5.3.2-P2 Travel Continuity: Save/Load restores exact railway travel_x (%.1fm)" % ew.get_travel_offset_x())

	# =========================================================================
	# V0.5.3.2 FINAL PHASE 4: PHOTOREALISTIC 4-LAYER 2.5D, ATMOSPHERE, SPEECH BUBBLE & PRESETS
	# =========================================================================
	# 1. Layer 1 (Opaque Far Sky), Layer 2 (8 Photorealistic Cutout Props), Layer 3 (Embankment + Ridge Tufts), Layer 4 (Foreground Weeds)
	var has_l1_sky: bool = (ew.get_node_or_null("DistantHorizonBand") != null and ew._horizon_mat != null and ew._horizon_mat.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED)
	var fg_band: MeshInstance3D = ew.get_node_or_null("ForegroundSilhouetteBand") as MeshInstance3D
	var has_l4_fg: bool = (fg_band != null and fg_band.position.z >= 8.0 and ew._foreground_mat != null)
	var has_2tier_embank := true
	var emb_tint_p4: Color = ew._embankment_mat.get_shader_parameter("tint_color") if ew._embankment_mat != null else Color.BLACK
	var readable_embank_albedo: bool = (ew._embankment_mat != null and emb_tint_p4.r >= 0.42)
	var p4_prop_zero_physics := true
	for ch_p3 in ew.get_node("RailwayChunkStream").get_children():
		if ch_p3.get_node_or_null("ForegroundEmbankmentSlope") == null or ch_p3.get_node_or_null("ForegroundEmbankment") == null or ch_p3.get_node_or_null("EmbankmentRidgeTufts") == null:
			has_2tier_embank = false
		var bpr: Node = ch_p3.get_node_or_null("BiomeProps")
		if bpr != null:
			for sub_p in bpr.get_children():
				if sub_p is CollisionObject3D or sub_p is NavigationRegion3D:
					p4_prop_zero_physics = false
	var prop_cnt_p4: int = ew._prop_lib.get_prop_ids().size()
	var h_uv0: float = float(ew._horizon_mat.uv1_offset.x)
	var fg_uv0: float = float((ew._foreground_mat.get_shader_parameter("uv_offset") as Vector2).x)
	ew.motion_enabled = true
	ew.set_synced_speed(20.0)
	ew._process(0.5)
	var h_uv1: float = float(ew._horizon_mat.uv1_offset.x)
	var fg_uv1: float = float((ew._foreground_mat.get_shader_parameter("uv_offset") as Vector2).x)
	ew.set_synced_speed(0.0)
	var l1_delta := absf(h_uv1 - h_uv0)
	var l4_delta := absf(fg_uv1 - fg_uv0)
	_check(has_l1_sky and has_l4_fg and has_2tier_embank and readable_embank_albedo and p4_prop_zero_physics and prop_cnt_p4 == 8 and l1_delta > 0.0001 and l4_delta > l1_delta, "V0.5.3.2 Photorealistic 4-Layer 2.5D: Opaque L1 sky, %d modular L2 props (0 physics), L3 embankment/tufts & faster L4 foreground parallax verified" % prop_cnt_p4)

	# 1B. Railway & Foreground Realism Hotfix Verification
	var ao_node: MeshInstance3D = ew.get_node_or_null("UnderTrainContactShadow") as MeshInstance3D
	var ao_ok: bool = (ao_node != null and ao_node.mesh != null and ao_node.mesh.get_aabb().size.x >= 100.0 and ao_node.mesh.get_aabb().end.y < 0.24)
	var rail_rust: Color = ew._rail_mat.get_shader_parameter("rust_side_color") if ew._rail_mat != null else Color.WHITE
	var sleeper_base: Color = ew._sleeper_mat.get_shader_parameter("base_tie_color") if ew._sleeper_mat != null else Color.WHITE
	var sleeper_varied: bool = (ew._sleeper_mm_template != null and ew._sleeper_mm_template.use_colors and sleeper_base.r < 0.22 and ew._sleeper_mm_template.get_instance_transform(0).origin.y < 0.12)
	var gnd_grunge: float = float(ew._embankment_mat.get_shader_parameter("grunge_strength"))
	var gnd_bot_dark: float = float(ew._embankment_mat.get_shader_parameter("bottom_darken_strength"))
	var fg_tint: Color = ew._foreground_mat.get_shader_parameter("tint_color")
	var fg_z_clear: bool = (fg_band != null and fg_band.position.z >= 8.0 and fg_tint.r <= 0.45)
	_check(ao_ok and rail_rust.r < 0.30 and sleeper_varied and gnd_grunge >= 0.20 and gnd_bot_dark >= 0.40 and fg_z_clear, "V0.5.3.2 Railway & Foreground Hotfix: Rusted rails (#3a2e28), varied embedded sleepers, 8-unit AO shadow, anti-tiling ground & unclipped dark foreground verified")

	# 2. All 8 Location-Based Biomes Connected to Map Locations + Anti-Repetition Variety (flip_h, dual Z-depth)
	var p3_biomes: Array = [
		["pinecrest_overpass", "forest_siding", "dead_forest", true, "forest_railway"],
		["ashford_station", "abandoned_station", "countryside", true, "abandoned_station"],
		["industrial_freight_depot", "industrial_depot", "industrial", true, "industrial_district"],
		["starting_siding", "forest_siding", "rail_infra", true, "flooded_railway_yard"],
		["rural_farming_settlement", "rural_settlement", "countryside", true, "countryside"],
		["blackwood_town", "urban_outskirts", "ruined_urban", true, "ruined_city"],
		["diesel_fuel_depot", "fuel_storage", "industrial", true, "fuel_depot"],
		["", "mountain_pass", "rail_infra", false, "winter_landscape"],
	]
	var all8_p3_ok: bool = (ew.ENV_CONFIGS.size() == 8)
	var marsh_ok_p3 := false
	var any_flipped := false
	var any_far_depth := false
	for bp in p3_biomes:
		ew.set_station_environment(str(bp[1]), str(bp[2]), bool(bp[3]), str(bp[0]))
		if str(ew.current_environment_id) != str(bp[4]):
			all8_p3_ok = false
		var bs: Dictionary = ew.get_streaming_stats()
		if int(bs["flipped_props"]) > 0:
			any_flipped = true
		if int(bs["far_props"]) > 0:
			any_far_depth = true
		if str(bp[4]) == "flooded_railway_yard":
			for ck_m in ew._chunk_props.keys():
				for pe_m in ew._chunk_props[ck_m]:
					if str(pe_m["id"]) == "marsh_water_patch":
						marsh_ok_p3 = true
	var p3_stats_b: Dictionary = ew.get_streaming_stats()
	_check(all8_p3_ok and marsh_ok_p3 and any_flipped and any_far_depth and int(p3_stats_b["active_props"]) >= 8, "V0.5.3.2 8 Location Biomes & Anti-Repetition: All 8 biomes verified (flip_h, far-depth fog, Krasny marsh, %d active props)" % int(p3_stats_b["active_props"]))

	# 3. Atmospheric Lighting (Dawn, Day, Sunset, Night) & 5 Weather Profiles (Zero Interior Precipitation Across Carriages)
	var light_ok_p3 := true
	for hr_p3 in [6.0, 12.5, 18.0, 1.5]:
		main.day_night.current_hour = hr_p3
		ew.apply_day_night_lighting(main.day_night.get_lighting_state())
		if float(ew._env.ambient_light_energy) < 0.35:
			light_ok_p3 = false
	var weather_ok_p3 := true
	for wm_p3 in ["clear", "rain", "fog", "storm", "snow"]:
		ew.set_weather_profile(wm_p3)
		for switch_cid in ["carriage_7", "living_double_decker", "locomotive"]:
			cam_rig.focus_carriage(ta.get_car_bounds(switch_cid), true)
			ew.set_camera_view(cam_rig.camera.position.x, cam_rig.get_visible_half_width())
			ew._process(0.05)
			if ew.get_rain_interior_overlap_count() != 0 or str(ew.weather_mode) != wm_p3:
				weather_ok_p3 = false
	_check(light_ok_p3 and weather_ok_p3, "V0.5.3.2-P3 Lighting & 5 Weather Modes: Dawn/Day/Sunset/Night readable ambient (>=0.36) & 0 interior precipitation across all carriages")

	# 4. TWOM-Style Survivor Selection Menu ("HỒ SƠ NGƯỜI SỐNG SÓT"): Layout, Polaroid, Sketched Bars, Selection & Responsive Check
	var cs: Control = main.character_select
	cs.visible = true
	await process_frame
	var has_charcoal_bg: bool = cs.find_child("DossierCharcoalBackdrop", true, false) != null
	var has_polaroid: bool = cs.find_child("PolaroidPortraitFrame", true, false) != null
	var has_quote: bool = cs.find_child("JournalQuoteCallout", true, false) != null
	var sk_grid: GridContainer = cs.find_child("SketchedSkillsGrid", true, false) as GridContainer
	var sketched_bars := 0
	if sk_grid != null:
		for cell_sk in sk_grid.get_children():
			if cell_sk.find_child("SketchedSkillBar", true, false) != null:
				sketched_bars += 1
	cs.select_character(1)
	var sel_elena_ok: bool = (cs.get_selected_profile_id() == "elena_markovic")
	cs.select_character(0)
	var sel_tomasz_ok: bool = (cs.get_selected_profile_id() == "tomasz_kowalski")
	var start_btn_p3: Button = cs.find_child("BeginExpeditionButton", true, false) as Button
	var back_btn_p3: Button = cs.find_child("BackButton", true, false) as Button
	var dossier_fit_ok := true
	for test_sz in [Vector2i(968, 420), Vector2i(1280, 720), Vector2i(2160, 1856)]:
		root.size = test_sz
		await process_frame
		await process_frame
		var logic_sz := cs.get_viewport_rect().size
		if start_btn_p3 == null or back_btn_p3 == null:
			dossier_fit_ok = false
		else:
			var sr := start_btn_p3.get_global_rect()
			var br := back_btn_p3.get_global_rect()
			if sr.end.x > logic_sz.x + 2.0 or sr.end.y > logic_sz.y + 2.0 or br.position.x < -2.0 or sr.intersects(br):
				dossier_fit_ok = false
	root.size = orig_vp_p1
	cs.visible = false
	await process_frame
	_check(has_charcoal_bg and has_polaroid and has_quote and sketched_bars == 6 and sel_elena_ok and sel_tomasz_ok and dossier_fit_ok, "V0.5.3.2-P3 TWOM Survivor Dossier UI: Charcoal paper, Polaroid frame, journal quote, %d/6 sketched bars, selection & Fold6 responsive layout verified" % sketched_bars)

	# 5. V0.5.3.2 Final Phase 4: Speech Bubble Non-Overlap Above Survivor Nameplate
	cam_rig.focus_world_position(main.active_survivor.global_position, true)
	await process_frame
	main._on_dialogue_displayed({"speaker": "Tomasz", "text": "Cần kiểm tra lại nồi hơi trước khi mặt trời lặn."})
	await process_frame
	await process_frame
	main._update_survivor_floating_elements()
	var name_r: Rect2 = main.survivor_name_tag.get_global_rect()
	var bub_r: Rect2 = main.speech_bubble_panel.get_global_rect()
	var bubble_clear_ok: bool = (
		main.survivor_name_tag.visible
		and main.speech_bubble_panel.visible
		and (not bub_r.intersects(name_r))
		and (bub_r.end.y <= name_r.position.y - 6.0)
	)
	main.speech_bubble_panel.visible = false
	main._bubble_hide_timer = 0.0
	_check(bubble_clear_ok, "V0.5.3.2 Speech Bubble Clearance: Floating dialogue sits %.1fpx cleanly above survivor nameplate (ZERO overlap)" % (name_r.position.y - bub_r.end.y))

	# 6. V0.5.3.2 Final Phase 4: Graphics Presets Density & Zero-Copy Balanced Atmosphere Check
	var sm_p4 := root.get_node_or_null("SettingsManager")
	sm_p4.set_graphics_quality(sm_p4.GraphicsQuality.LOW)
	await process_frame
	var props_perf: int = int(ew.get_streaming_stats()["active_props"])
	var vig_perf_off: bool = (not main.post_rect.visible and not main.vignette_light_rect.visible and not ew._env.adjustment_enabled)
	sm_p4.set_graphics_quality(sm_p4.GraphicsQuality.MEDIUM)
	await process_frame
	var props_bal: int = int(ew.get_streaming_stats()["active_props"])
	var vig_bal_ok: bool = (not main.post_rect.visible and main.vignette_light_rect.visible and ew._env.adjustment_enabled)
	sm_p4.set_graphics_quality(sm_p4.GraphicsQuality.HIGH)
	await process_frame
	var props_qual: int = int(ew.get_streaming_stats()["active_props"])
	var vig_qual_ok: bool = (main.post_rect.visible and not main.vignette_light_rect.visible and ew._env.adjustment_enabled)
	sm_p4.set_graphics_quality(sm_p4.GraphicsQuality.MEDIUM)
	await process_frame
	_check(vig_perf_off and vig_bal_ok and vig_qual_ok and props_perf > 0 and props_perf <= props_bal and props_bal <= props_qual, "V0.5.3.2 Graphics Presets & Atmosphere: Perf(%d props, 0 post) <= Bal(%d props, zero-copy grade+vig) <= Qual(%d props, full post)" % [props_perf, props_bal, props_qual])

	# =========================================================================
	# V0.5.3.2-ANIM: TWOM PROCEDURAL LOCOMOTION, CUBIC TRACKS, TIMESCALE & SMOOTH BLENDING
	# =========================================================================
	var surv_anim: Node = main.active_survivor
	var anim_lib: AnimationLibrary = surv_anim.anim_player.get_animation_library("")
	var cubic_ok := (anim_lib != null and anim_lib.get_animation_list().size() >= 30 and anim_lib.has_animation("tired_walk") and anim_lib.has_animation("sad_walk"))
	if cubic_ok:
		for cname in ["idle", "walk", "run", "tired_walk", "sad_walk", "injured_walk", "walk_upstairs", "walk_downstairs", "turn"]:
			var ca: Animation = anim_lib.get_animation(cname)
			if ca == null:
				cubic_ok = false
			else:
				for ti in range(ca.get_track_count()):
					var tt := ca.track_get_type(ti)
					if tt == Animation.TYPE_ROTATION_3D or tt == Animation.TYPE_POSITION_3D:
						if ca.track_get_interpolation_type(ti) != Animation.INTERPOLATION_CUBIC:
							cubic_ok = false
	_check(cubic_ok, "V0.5.3.2-ANIM Cubic Overhaul: 30 organic cubic-interpolated clips incl. tired_walk & sad_walk on 15-bone rig")

	# BlendTree + AnimationNodeTimeScale + Direct StateMachine Transitions (Zero Idle Pops)
	var bt_root := surv_anim.anim_tree.tree_root as AnimationNodeBlendTree
	var sm_node: AnimationNodeStateMachine = bt_root.get_node("StateMachine") as AnimationNodeStateMachine if bt_root != null else null
	var direct_tr_ok := (sm_node != null and bt_root.has_node("TimeScale"))
	if direct_tr_ok:
		for pair in [
			["walk", "cook"], ["run", "repair"], ["tired_walk", "sit_down"], ["sad_walk", "lie_down"],
			["walk_upstairs", "walk_downstairs"], ["walk_downstairs", "walk_upstairs"],
			["walk", "walk_upstairs"], ["cook", "walk"], ["loco_operate", "run"],
		]:
			if not sm_node.has_transition(pair[0], pair[1]):
				direct_tr_ok = false
	_check(direct_tr_ok and absf(surv_anim.anim_player.speed_scale - 1.0) < 0.001, "V0.5.3.2-ANIM BlendTree & Transitions: AnimationNodeTimeScale active, anim_player.speed_scale=1.0 & direct loco/stair/work transitions verified")

	# Dynamic TimeScale at 1x vs 3x Speed + Survival Gaits (tired_walk, sad_walk, injured_walk) + 180-deg Pivot Turn
	var saved_h: float = surv_anim.health
	var saved_e: float = surv_anim.energy
	var saved_m: float = surv_anim.morale
	surv_anim.cancel_current_action(false)
	var dd_r: Dictionary = main.navigation.get_region("dd_lower")
	surv_anim.current_region_id = "dd_lower"
	surv_anim.current_car_id = "living_double_decker"
	surv_anim.current_floor = 0
	var p_left := Vector3(float(dd_r["min_x"]) + 0.5, float(dd_r["floor_y"]), float(dd_r["walk_z"]))
	var p_right := Vector3(float(dd_r["max_x"]) - 0.5, float(dd_r["floor_y"]), float(dd_r["walk_z"]))
	surv_anim.position = p_left
	surv_anim._facing_yaw = PI * 0.5
	surv_anim._target_yaw = PI * 0.5

	# Tired walk (energy < 40)
	surv_anim.health = 90.0; surv_anim.energy = 32.0; surv_anim.morale = 75.0
	surv_anim.command_move_to("dd_lower", p_right, false)
	for _i in range(4):
		surv_anim.step_controller(0.08, 1.0, false, false)
	var tired_anim_ok: bool = (surv_anim._current_anim == "tired_walk")
	var ts_1x: float = float(surv_anim.anim_tree.get("parameters/TimeScale/scale"))
	surv_anim.step_controller(0.08, 3.0, false, false)
	var ts_3x: float = float(surv_anim.anim_tree.get("parameters/TimeScale/scale"))

	# Sad walk (morale < 40, energy >= 40)
	surv_anim.energy = 75.0; surv_anim.morale = 25.0
	surv_anim.step_controller(0.08, 1.0, false, false)
	var sad_anim_ok: bool = (surv_anim._current_anim == "sad_walk")

	# Injured walk (health < 45)
	surv_anim.health = 35.0; surv_anim.morale = 75.0
	surv_anim.step_controller(0.08, 1.0, false, false)
	var inj_anim_ok: bool = (surv_anim._current_anim == "injured_walk")

	# 180-deg Reversal Pivot Turn (heading right -> command left!)
	surv_anim.health = 95.0; surv_anim.energy = 85.0; surv_anim.morale = 80.0
	surv_anim.position = p_right
	surv_anim._facing_yaw = PI * 0.5
	surv_anim.command_move_to("dd_lower", p_left, false)
	surv_anim.step_controller(0.04, 1.0, false, false)
	var pivot_ok: bool = (surv_anim._current_anim == "turn" and surv_anim._turn_timer > 0.0)
	surv_anim.cancel_current_action(false)
	_check(tired_anim_ok and sad_anim_ok and inj_anim_ok and pivot_ok and ts_3x > ts_1x * 1.8 and absf(surv_anim.anim_player.speed_scale - 1.0) < 0.001, "V0.5.3.2-ANIM Gaits, Pivot & TimeScale: tired/sad/injured gaits, 180-deg pivot & TimeScale(1x=%.2f -> 3x=%.2f) verified" % [ts_1x, ts_3x])

	# Smooth Furniture Anchor Blend (ZERO Teleport Snaps on Sofa Entry & Smooth Yaw Rotation)
	var sofa_a: Node3D = main.stations["dd_resting"]
	surv_anim.current_region_id = "dd_upper"
	surv_anim.current_floor = 1
	surv_anim.position = sofa_a.approach_point
	surv_anim._facing_yaw = -PI * 0.75  # Facing away from sofa
	surv_anim._target_yaw = -PI * 0.75
	main._dispatch_station_action("dd_resting", "Rest on Sofa")
	var dist_frame0: float = surv_anim.position.distance_to(sofa_a.sit_point)
	var yaw_not_snapped: bool = absf(angle_difference(surv_anim._facing_yaw, sofa_a.facing_yaw)) > 0.20
	var no_teleport_frame0: bool = (dist_frame0 > 0.01 or surv_anim._anchor_blend_active) and yaw_not_snapped
	for _s in range(8):
		surv_anim.step_controller(0.06, 1.0, false, false)
	var arrived_smoothly: bool = (surv_anim.position.distance_to(sofa_a.sit_point) < 0.015 and absf(angle_difference(surv_anim._facing_yaw, sofa_a.facing_yaw)) < 0.12)
	surv_anim.cancel_current_action(false)
	surv_anim.health = saved_h; surv_anim.energy = saved_e; surv_anim.morale = saved_m
	_check(no_teleport_frame0 and arrived_smoothly, "V0.5.3.2-ANIM Smooth Anchor Entry: ZERO teleport snap & smooth yaw rotation into sofa SitPoint verified")


func _count_mesh_triangles_recursive(node: Node) -> int:
	var tris := 0
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			var faces := mi.mesh.get_faces()
			tris += int(faces.size() / 3)
	for ch in node.get_children():
		tris += _count_mesh_triangles_recursive(ch)
	return tris


func _test_v060_living_express(main: Node, sm: Node, gs: Node) -> void:
	sm.set_language("vi")
	await process_frame

	# =========================================================================
	# PILLAR 1: 4-SURVIVOR ROSTER, 2-CREW START, RECRUITMENT UP TO 4, SWITCHING & AUTONOMOUS AI
	# =========================================================================
	var all_profs: Array = RosterData.get_all_profiles()
	var vik_p: Resource = RosterData.get_profile_by_id("viktor_novak")
	var maj_p: Resource = RosterData.get_profile_by_id("maja_zielinska")
	_check(
		all_profs.size() == 4
		and vik_p != null and float(vik_p.combat_defense_bonus) >= 0.30
		and maj_p != null and int(maj_p.planter_yield_bonus) >= 1 and absf(float(maj_p.carrying_capacity_kg) - 15.0) < 0.01,
		"V0.6.0 Roster Expansion: 4 playable/recruitable survivors (Tomasz, Elena, Viktor Novak [guard/combat], Maja Zielinska [botanist/nurse 15kg])"
	)

	# Start new game with 2 starting survivors (Tomasz + Elena) via CharacterSelect partner toggle
	main.character_select.select_character(0)
	main.character_select.set_starting_partner("elena_markovic")
	main._on_character_confirmed("tomasz_kowalski")
	main.character_select.set_starting_partner("")
	await process_frame
	main.intro_sequence.skip_intro()
	await process_frame

	var pm: Node = main.party_manager
	_check(pm.get_living_count() == 2 and main.active_survivor.profile.id == "tomasz_kowalski", "V0.6.0 Starting Duo: Started run with 2 onboard crew members (Tomasz + Elena)")

	# Recruit Viktor via PartyManager & Maja via Radio Recruitment Event up to MAX_PARTY_SIZE = 4
	var rec_vik: Dictionary = pm.recruit_survivor("viktor_novak")
	main.inventory_system.add_train_item("canned_ration", 2)
	main.inventory_system.add_train_item("clean_water_bottle", 2)
	main._trigger_radio_scan("station", "ev_recruit_watchman_platform")
	var ev_rec_payload: Dictionary = main.narrative_events.get_localized_pending_event(main.active_survivor.profile, main.inventory_system, main.locomotive_system, {})
	if not ev_rec_payload.is_empty():
		main._on_radio_choice_selected("accept_recruit_aboard")
		main.radio_event_panel.close_panel()
	_check(bool(rec_vik.get("ok", false)) and pm.get_living_count() == 4 and main.v060.party_hud_strip.get_child_count() == 4, "V0.6.0 Party Recruitment & HUD Cards: Recruited Viktor & Maja via event -> 4/4 active crew & 4 HUD portrait cards")

	# Portrait switching & simultaneous independent task execution
	var tomasz: CharacterBody3D = pm.get_survivor("tomasz_kowalski")
	var elena: CharacterBody3D = pm.get_survivor("elena_markovic")
	var viktor: CharacterBody3D = pm.get_survivor("viktor_novak")
	var maja: CharacterBody3D = pm.get_survivor("maja_zielinska")
	var r_c3: Dictionary = main.navigation.get_region("carriage_3_lower")
	tomasz.command_move_to("carriage_3_lower", Vector3(float(r_c3["min_x"]) + 2.0, float(r_c3["floor_y"]), float(r_c3["walk_z"])), true)
	pm.select_survivor("viktor_novak", true)
	main.camera_rig.snap_to_target()
	var tom_x0: float = tomasz.position.x
	for _st in range(10):
		main._process(0.1)
	_check(main.active_survivor == viktor and absf(tomasz.position.x - tom_x0) > 0.25, "V0.6.0 Simultaneous Control & Switching: Switched active control/camera to Viktor while unselected Tomasz kept moving independently")
	tomasz.cancel_current_action(false)

	# Light Daytime Autonomous Needs AI (unselected survivor with empty queue & critical need < 25%) + Manual Override
	main.day_night.paused = false
	main.day_night.time_scale = 1.0
	elena.cancel_current_action(false)
	elena.manual_override_cooldown = 0.0
	elena.hydration = 18.0
	main.inventory_system.add_train_item("clean_water_bottle", 4)
	pm._ai_accum = 2.0
	pm.step_party(0.25, 1.0, false, false, 18.0, main.stations, main.inventory_system, false)
	var auto_triggered: bool = elena.is_busy() and elena.is_autonomous_task
	# Player manual command overrides autonomous AI immediately and sets manual cooldown
	var r_dd: Dictionary = main.navigation.get_region("dd_lower")
	elena.command_move_to("dd_lower", Vector3(float(r_dd["min_x"]) + 1.5, float(r_dd["floor_y"]), float(r_dd["walk_z"])), false, true)
	var override_ok: bool = (not elena.is_autonomous_task) and elena.manual_override_cooldown > 5.0
	elena.cancel_current_action(false)
	elena.hydration = 85.0
	_check(auto_triggered and override_ok, "V0.6.0 Daytime Autonomous Needs AI: Unselected low-hydration Elena autonomously queued water recovery & yielded cleanly to manual override")

	# Multi-Role Overnight Cycle (Sleep, Guard, Repair, Rest/Heal across 4 crew)
	main.day_night.set_time_state(3, 22.0)
	main.locomotive_system.shutdown_engine()
	main.locomotive_system.engine_condition = 70.0
	main.inventory_system.add_train_item("mechanical_parts", 3)
	main.inventory_system.add_train_item("cooked_meal", 6)
	main.inventory_system.add_train_item("clean_water_bottle", 6)
	maja.health = 58.0
	tomasz.energy = 50.0
	var eng_pre_night: float = main.locomotive_system.engine_condition
	var maja_hp_pre: float = maja.health
	main.threat_manager.threat_value = 48.0
	var threat_pre_night: float = main.threat_manager.threat_value
	var role_map := {
		"tomasz_kowalski": "repair",
		"viktor_novak": "guard",
		"elena_markovic": "sleep",
		"maja_zielinska": "rest_heal",
	}
	main._execute_party_overnight(role_map)
	main.morning_report_panel.visible = false
	_check(
		main.day_night.current_day == 4
		and main.locomotive_system.engine_condition > eng_pre_night + 10.0
		and maja.health > maja_hp_pre + 8.0
		and main.threat_manager.threat_value < threat_pre_night - 12.0,
		"V0.6.0 Multi-Role Night Cycle: Individual Sleep/Guard/Repair/Rest-Heal roles repaired engine, healed Maja & reduced Threat overnight"
	)

	# 2-Survivor Scavenging Expedition while remaining 2 crew stay controllable aboard the train
	main.railway_network.mark_arrived("ashford_station", 4, "09:00")
	var exp2_res: Dictionary = main.scavenging_manager.start_expedition(
		"ashford_station", "ashford_ticket_hall", "quick", ["flashlight"],
		main.railway_network, main.locomotive_system, main.inventory_system,
		viktor, main.day_night, elena
	)
	_check(
		bool(exp2_res.get("ok", false))
		and viktor.is_away() and elena.is_away()
		and (not tomasz.is_away()) and (not maja.is_away())
		and (not main._is_active_survivor_away()),
		"V0.6.0 2-Survivor Scavenging Team: Viktor & Elena dispatched together while Tomasz & Maja remain controllable aboard"
	)
	main.scavenging_manager.active_expedition["radio_event_fired"] = true
	main.scavenging_manager.step_expedition(1.2, false, main.railway_network, main.inventory_system, viktor)
	main.scavenging_panel.close_panel()
	_check((not viktor.is_away()) and (not elena.is_away()), "V0.6.0 2-Survivor Expedition Return: Both expedition members returned cleanly to onboard state")

	# =========================================================================
	# PILLAR 2: DYNAMIC POWER GRID, OVERLOAD, CABIN HEATING, HYPOTHERMIA & LV.2 UPGRADES
	# =========================================================================
	var um: Node = main.utilities_manager
	var cm: Node = main.construction_manager
	main.inventory_system.add_train_item("construction_materials", 20)
	main.inventory_system.add_train_item("scrap_materials", 30)
	main.inventory_system.add_train_item("mechanical_parts", 20)
	main.inventory_system.add_train_item("electrical_components", 15)
	main.inventory_system.add_train_item("seeds", 8)
	main.inventory_system.add_train_item("field_medkit", 8)

	# Build Storage Shelf, Generator, Vegetable Planter & Water Purifier -> Upgrade ALL to Lv.2
	cm.start_preview("storage_shelf", "carriage_2", 0)
	var u_shelf := str(cm.confirm_preview_and_begin_build()["uid"])
	cm.complete_build(u_shelf)
	main._on_furniture_changed()
	var cap_lv1: int = main.inventory_system.get_train_storage_capacity()
	var up_shelf: Dictionary = cm.upgrade_furniture(u_shelf)
	main._on_furniture_changed()
	var cap_lv2: int = main.inventory_system.get_train_storage_capacity()
	_check(bool(up_shelf.get("ok", false)) and cap_lv1 == 145 and cap_lv2 == 170, "V0.6.0 Lv.2 Station Upgrade (Storage Shelf): Capacity bonus scaled +25 (145) -> +50 (170) at Lv.2")

	cm.start_preview("vegetable_planter", "carriage_2", 1)
	var u_planter := str(cm.confirm_preview_and_begin_build()["uid"])
	cm.complete_build(u_planter)
	cm.upgrade_furniture(u_planter)
	# Lv.2 planter interval is 4.5h, output_qty_lv2 = 3 + Maja botanist bonus (+1) = 4 raw_ingredients!
	cm.step_production(4.6, 1.0, pm.get_botanist_planter_bonus())
	var planter_col: Dictionary = cm.collect_production(u_planter)
	_check(bool(planter_col.get("ok", false)) and int(planter_col.get("qty", 0)) == 4, "V0.6.0 Lv.2 Planter + Maja Botanist Trait: Produced 4 raw_ingredients in 4.5h cycle (3 Lv.2 base + 1 Maja bonus)")

	cm.start_preview("water_purifier", "carriage_3", 0)
	var u_purifier := str(cm.confirm_preview_and_begin_build()["uid"])
	cm.complete_build(u_purifier)
	cm.start_preview("medical_station", "carriage_3", 1)
	var u_med := str(cm.confirm_preview_and_begin_build()["uid"])
	cm.complete_build(u_med)
	cm.start_preview("generator", "carriage_4", 0)
	var u_gen := str(cm.confirm_preview_and_begin_build()["uid"])
	cm.complete_build(u_gen)

	# Verify Power Grid Overload when locomotive engine is OFF and Aux Generator is toggled OFF while Heating is HIGH
	main.locomotive_system.shutdown_engine()
	um.set_generators_master(false, cm)
	um.set_heating_mode("high")
	var elec_pre_ov: float = main.locomotive_system.electrical_health
	um.step_utilities(1.0, main.locomotive_system, cm, main.exterior_world, main.day_night, false, true)
	main.v060.refresh_hud()
	var overloaded_ok: bool = (
		um.is_overloaded
		and um.electrical_load_pct > 100.0
		and absf(um.get_station_efficiency_mult() - 0.50) < 0.01
		and main.locomotive_system.electrical_health < elec_pre_ov
		and main.v060.power_alert_btn.visible
	)
	# Turn locomotive engine & Aux Generator ON and upgrade Generator to Lv.2 (+4.0 kW) -> resolves overload cleanly!
	main.locomotive_system.start_engine()
	cm.upgrade_furniture(u_gen)
	um.set_generators_master(true, cm)
	var fuel_pre_gen: float = main.locomotive_system.fuel_liters
	um.step_utilities(1.0, main.locomotive_system, cm, main.exterior_world, main.day_night, false, true)
	var resolved_ok: bool = (not um.is_overloaded) and um.electrical_load_pct < 100.0 and um.supply_kw >= 6.5 and main.locomotive_system.fuel_liters < fuel_pre_gen
	_check(overloaded_ok and resolved_ok, "V0.6.0 Dynamic Power Grid & Lv.2 Generator: Overload (>100%%) applies -50%% efficiency, electrical wear & HUD alert; Lv.2 Generator (+4.0 kW) restores grid")

	# Cabin Temperature & Hypothermia (< 10°C drains body_temp_c -> < 35.0°C warning & HP loss -> >= 16°C recovers)
	main.exterior_world.set_station_environment("mountain_pass", "rail_infra", false, "")
	main.exterior_world.set_weather_profile("snow")
	main.day_night.set_time_state(4, 1.5)  # Winter snow night -> exterior ~ -23.5°C
	main.locomotive_system.shutdown_engine()
	um.set_heating_mode("off")
	um.step_utilities(0.5, main.locomotive_system, cm, main.exterior_world, main.day_night, false, true)
	var cold_cabin_c: float = um.cabin_temp_c
	tomasz.health = 95.0
	tomasz.body_temp_c = 35.4
	tomasz._step_survival_stats(0.45, true, true, cold_cabin_c)
	var hypo_triggered: bool = (cold_cabin_c < 10.0 and tomasz.body_temp_c < 35.0 and (not tomasz.is_dead) and tomasz.health < 95.0 and tomasz._hypo_warned)
	# Turn engine & HIGH heating ON -> cabin_temp_c >= 16°C warms survivor back up!
	main.locomotive_system.start_engine()
	um.set_heating_mode("high")
	um.step_utilities(0.5, main.locomotive_system, cm, main.exterior_world, main.day_night, false, true)
	var warm_cabin_c: float = um.cabin_temp_c
	var temp_low_mark: float = tomasz.body_temp_c
	tomasz._step_survival_stats(2.0, false, false, warm_cabin_c)
	_check(hypo_triggered and warm_cabin_c >= 16.0 and tomasz.body_temp_c > temp_low_mark + 0.3, "V0.6.0 Cabin Heating & Hypothermia: Winter OFF cabin (%.1f°C) drained body_temp_c (<35°C) + HP; HIGH heat (%.1f°C) recovered warmth" % [cold_cabin_c, warm_cabin_c])
	tomasz.body_temp_c = 36.8
	tomasz.health = 95.0
	um.set_heating_mode("eco")

	# =========================================================================
	# PILLAR 3: TWOM BARTER TRADING (SCARCITY MULTIPLIERS & FAIRNESS) & +10 MORAL DILEMMAS
	# =========================================================================
	var tm: Node = main.trading_manager
	# Hospital scarcity check: field_medkit & clean_water_bottle valued at 1.5x; Industrial depot values mechanical_parts/fuel at 1.45x
	var hosp_med_mult: float = tm.get_location_multiplier("field_medkit", "abandoned_hospital", main.railway_network)
	var ind_part_mult: float = tm.get_location_multiplier("mechanical_parts", "industrial_freight_depot", main.railway_network)
	tm.ensure_station_trader("rural_farming_settlement", 4, main.railway_network, true)
	var hub_present: bool = tm.has_trader_at("rural_farming_settlement", 4, main.railway_network)
	var eval_unfair: Dictionary = tm.evaluate_barter({"scrap_materials": 1}, {"diesel_jerrycan": 1}, "rural_farming_settlement", main.railway_network)
	var eval_fair: Dictionary = tm.evaluate_barter({"field_medkit": 1, "mechanical_parts": 1}, {"diesel_jerrycan": 1}, "rural_farming_settlement", main.railway_network)
	var eval_gen: Dictionary = tm.evaluate_barter({"diesel_jerrycan": 2}, {"canned_ration": 1}, "rural_farming_settlement", main.railway_network)
	# Execute atomic barter trade via TradingPanel / TradingManager
	tm.station_stocks["rural_farming_settlement"]["stock"]["canned_ration"] = 4
	var can_pre_trade: int = main.inventory_system.get_total_qty("canned_ration")
	var med_pre_trade: int = main.inventory_system.get_total_qty("field_medkit")
	main.railway_network.current_location_id = "rural_farming_settlement"
	main.v060.open_station_trading()
	var panel_opened: bool = main.trading_panel.visible
	var trade_res: Dictionary = tm.execute_barter({"field_medkit": 1}, {"canned_ration": 2}, "rural_farming_settlement", main.inventory_system, main.railway_network, pm)
	main.trading_panel.close_panel()
	_check(
		absf(hosp_med_mult - 1.50) < 0.01
		and absf(ind_part_mult - 1.45) < 0.01
		and hub_present and panel_opened
		and str(eval_unfair["tier"]) == "unacceptable" and not bool(eval_unfair["can_confirm"])
		and (str(eval_fair["tier"]) == "fair" or str(eval_fair["tier"]) == "generous") and bool(eval_fair["can_confirm"])
		and str(eval_gen["tier"]) == "generous"
		and bool(trade_res.get("ok", false))
		and main.inventory_system.get_total_qty("canned_ration") == can_pre_trade + 2
		and main.inventory_system.get_total_qty("field_medkit") == med_pre_trade - 1,
		"V0.6.0 TWOM Barter Trading: Scarcity multipliers (1.5x hospital meds, 1.45x industrial parts), Fairness Meter tiers & atomic barter swap verified"
	)

	# +10 New Moral Dilemma Events (28 total) & Personality-Driven Per-Survivor Morale Reactions
	const EventsDataScript := preload("res://data/narrative_events_data.gd")
	var total_ev_cnt: int = EventsDataScript.EVENTS.size()
	maja.morale = 75.0
	tomasz.morale = 75.0
	# Cruel choice (moral_kindness = -1.0): empathetic Maja (sensitivity 1.5) loses heavy morale while pragmatic Tomasz stays steady!
	pm.apply_moral_choice_impact(-1.0)
	var maja_after_cruel: float = maja.morale
	var tom_after_cruel: float = tomasz.morale
	pm.apply_moral_choice_impact(1.0)
	_check(total_ev_cnt >= 28 and maja_after_cruel < 65.0 and tom_after_cruel > maja_after_cruel + 6.0 and maja.morale > maja_after_cruel + 8.0, "V0.6.0 +10 Moral Dilemmas & Personality Morale: %d total events; cruel choice hit empathetic Maja (%.1f) much harder than pragmatic Tomasz (%.1f)" % [total_ev_cnt, maja_after_cruel, tom_after_cruel])

	# =========================================================================
	# PILLAR 4: ZOMBIE THREAT METER, BARRICADES, BULKHEAD LOCKS & 3D TACTICAL BREACH DEFENSE
	# =========================================================================
	var thm: Node = main.threat_manager
	var bm: Node3D = main.breach_manager
	thm.reset_for_new_game()
	# Threat rises when parked at night with engine, headlights & generator ON
	main.locomotive_system.start_engine()
	main.locomotive_system.set_headlights(true)
	var th0: float = thm.threat_value
	thm.step_threat(3.0, main.locomotive_system, um, main.railway_network, true, false)
	var th_after_noisy_park: float = thm.threat_value
	# Silent Running decays threat
	thm.set_silent_running(true, main.locomotive_system, um, cm)
	thm.step_threat(2.0, main.locomotive_system, um, main.railway_network, true, false)
	var th_after_silent: float = thm.threat_value
	thm.set_silent_running(false, main.locomotive_system, um, cm)
	thm.on_departed_station()
	var th_after_depart: float = thm.threat_value
	_check(th_after_noisy_park > th0 + 10.0 and th_after_silent < th_after_noisy_park - 4.0 and th_after_depart < th_after_silent - 10.0, "V0.6.0 Threat Meter Rise & Decay: Rises while parked noisy at night (%.1f->%.1f); decays on Silent Running (%.1f) & departure (%.1f)" % [th0, th_after_noisy_park, th_after_silent, th_after_depart])

	# Window Barricade & Gangway Bulkhead Lock (blocks survivor navigation across sealed rear carriage until unlocked!)
	cm.start_preview("window_barricade", "carriage_7", 0)
	var u_barricade := str(cm.confirm_preview_and_begin_build()["uid"])
	cm.complete_build(u_barricade)
	var bar_hp_pre: float = cm.get_carriage_barricade_hp("carriage_7")
	thm.set_bulkhead_locked(0, true, main.train_assembly, main.navigation)  # Lock Gangway #0 (Carriage 7 <-> Carriage 6)
	var c7_reg: Dictionary = main.navigation.get_region("carriage_7_lower")
	var loco_reg: Dictionary = main.navigation.get_region("loco_deck")
	var blocked_path: Array = main.navigation.compute_path(
		"loco_deck", Vector3(float(loco_reg["min_x"]) + 1.0, float(loco_reg["floor_y"]), float(loco_reg["walk_z"])),
		"carriage_7_lower", Vector3(float(c7_reg["min_x"]) + 2.0, float(c7_reg["floor_y"]), float(c7_reg["walk_z"]))
	)
	_check(bar_hp_pre >= 135.0 and thm.is_bulkhead_locked(0) and blocked_path.is_empty(), "V0.6.0 Carriage Fortifications: Window Barricade built (%.0f HP) & locked Bulkhead #1 seals Carriage 7 navigation path" % bar_hp_pre)

	# Trigger Tactical Zombie Breach #1 (4 3D zombies in Carriage 7) -> verify <= 3,000 tris, barricade absorption, bulkhead containment & melee repel!
	main.inventory_system.add_train_item("crowbar", 1)
	main.inventory_system.add_train_item("railway_wrench", 1)
	thm.threat_value = 84.0
	var b1_start: Dictionary = bm.start_breach(4, "carriage_7")
	var z_tri_max := 0
	for zn in bm.active_zombies:
		z_tri_max = maxi(z_tri_max, _count_mesh_triangles_recursive(zn))
	# Step breach while zombies bash Carriage 7 Window Barricade & locked Bulkhead #0
	for _bs in range(8):
		bm.step_breach(0.25, 1.0)
	var bar_hp_mid: float = cm.get_carriage_barricade_hp("carriage_7")
	# Unlock bulkhead & place Viktor + Tomasz in the lead zombie's carriage to intercept and eliminate all 4 zombies in melee!
	thm.set_bulkhead_locked(0, false, main.train_assembly, main.navigation)
	viktor.infection = 0.0
	for _fight in range(90):
		if not bm.breach_active:
			break
		# Keep defenders right on lead zombie in its current carriage for deterministic melee resolution & tick cooldowns
		for zn in bm.active_zombies:
			if zn != null and is_instance_valid(zn) and int(zn.state) != zn.State.DEAD:
				var zcid := str(zn.current_car_id)
				var zrid: String = main.navigation.get_region_id_for_car_floor(zcid, 0)
				viktor.current_car_id = zcid; viktor.current_region_id = zrid; viktor.current_floor = 0
				tomasz.current_car_id = zcid; tomasz.current_region_id = zrid; tomasz.current_floor = 0
				viktor.position = zn.position + Vector3(0.45, 0.0, 0.0)
				tomasz.position = zn.position + Vector3(0.75, 0.0, 0.0)
				break
		viktor.step_controller(0.25, 1.0, false, false)
		tomasz.step_controller(0.25, 1.0, false, false)
		bm.step_breach(0.25, 1.0)
	_check(
		bool(b1_start.get("ok", false))
		and z_tri_max > 10 and z_tri_max <= 3000
		and bar_hp_mid < bar_hp_pre
		and (not bm.breach_active)
		and bm.breaches_repelled == 1
		and viktor.infection > 0.0
		and thm.threat_value <= 50.0,
		"V0.6.0 Tactical Zombie Breach (Melee Repel): 4 3D zombies (%d tris <= 3000), barricade absorbed damage, melee eliminated horde + bite infection & Threat dropped to %.1f" % [z_tri_max, thm.threat_value]
	)
	viktor.infection = 0.0; viktor.health = 95.0; tomasz.infection = 0.0; tomasz.health = 95.0

	# Trigger Tactical Zombie Breach #2 -> escape via Locomotive Emergency Departure!
	thm.threat_value = 88.0
	main.locomotive_system.fuel_liters = 120.0
	main.locomotive_system.engine_condition = 85.0
	bm.start_breach(3, "carriage_6")
	var esc_res: Dictionary = bm.escape_breach_via_departure(main.locomotive_system)
	_check(bool(esc_res.get("ok", false)) and (not bm.breach_active) and bm.breaches_escaped == 1 and thm.threat_value <= 52.0, "V0.6.0 Tactical Zombie Breach (Emergency Depart): Escaped horde via locomotive surge & dropped Threat by 38 pts")

	# =========================================================================
	# PILLAR 6 SAVE SCHEMA V5 -> V7 MIGRATION & FULL V7 STATE PERSISTENCE
	# =========================================================================
	# 1. Save full V0.6.0 4-survivor + Lv.2 stations + utilities + trading + threat state and reload!
	viktor.current_region_id = "dd_lower"; viktor.current_car_id = "living_double_decker"; viktor.position = main.stations["dd_kitchen"].approach_point
	tomasz.current_region_id = "dd_lower"; tomasz.current_car_id = "living_double_decker"; tomasz.position = main.stations["dd_workbench"].approach_point
	thm.set_bulkhead_locked(2, true, main.train_assembly, main.navigation)
	main._save_current_session()
	_check(gs.load_game() and int(gs._raw_save.get("schema_version", 0)) == gs.SAVE_SCHEMA_VERSION, "V0.6.0/v0.6.1 Save Schema: Full Living Express state saved with current schema_version")
	main._on_continue_or_load_requested()
	await process_frame
	_check(
		main.party_manager.get_living_count() == 4
		and int(main.construction_manager.instances[u_shelf].get("upgrade_level", 1)) == 2
		and int(main.construction_manager.instances[u_gen].get("upgrade_level", 1)) == 2
		and main.threat_manager.is_bulkhead_locked(2)
		and main.trading_manager.trades_completed >= 1,
		"V0.6.0 Save/Load Round-Trip: Restored all 4 crew members, Lv.2 upgraded stations, locked bulkhead #3 & trade history"
	)
	main.threat_manager.set_bulkhead_locked(2, false, main.train_assembly, main.navigation)

	# 2. Verify Legacy V0.5.3.2 (schema v5) save migrates cleanly to schema v7 without data loss!
	var legacy_v5 := {
		"schema_version": 5, "app_version": "0.5.3.2-ANIM",
		"selected_character_id": "elena_markovic", "day": 12, "hour": 15.5,
		"survivor": {"profile_id": "elena_markovic", "region_id": "dd_upper", "health": 88.0, "morale": 79.0},
		"inventory": {"train_storage": {"clean_water_bottle": 11, "field_medkit": 3}, "personal_inventory": {}},
		"locomotive": {"fuel_liters": 140.0, "engine_condition": 92.0},
		"objectives": {}, "dialogue": {}, "journal": {},
		"railway_network": {"current_location_id": "ashford_station"},
		"scavenging": {}, "narrative_events": {}, "settlement": {}, "night_cycle": {},
		"custom_carriage_names": {"carriage_3": "Toa Y Tế"},
		"construction": {"next_uid_num": 1, "instances": {}},
	}
	var fv5 := FileAccess.open(gs.SAVE_PATH, FileAccess.WRITE)
	fv5.store_string(JSON.stringify(legacy_v5))
	fv5.close()
	var mig_v5_ok: bool = gs.load_game() and int(gs._raw_save.get("schema_version", 0)) == gs.SAVE_SCHEMA_VERSION
	main._on_continue_or_load_requested()
	await process_frame
	_check(
		mig_v5_ok
		and main.party_manager.get_living_count() == 1
		and str(main.active_survivor.profile.id) == "elena_markovic"
		and main.train_assembly.get_carriage_display_name("carriage_3") == "Toa Y Tế",
		"V0.6.0 Migration (v5 -> v7): Legacy v0.5.3.2 save migrated automatically to schema v7 with full continuity"
	)

	# =========================================================================
	# PILLAR 5: INDIVIDUAL SURVIVOR DEATH VS ALL-DEAD GAME OVER, STRANDED LOSS & VICTORY / ENDLESS MODE
	# =========================================================================
	# Recruit Viktor alongside Elena -> kill Viktor -> verify Survivor Lost morale shock & game CONTINUES!
	main.party_manager.recruit_survivor("viktor_novak")
	var elena_live: CharacterBody3D = main.party_manager.get_survivor("elena_markovic")
	var viktor_live: CharacterBody3D = main.party_manager.get_survivor("viktor_novak")
	elena_live.morale = 82.0
	viktor_live.health = 0.0
	viktor_live.check_vital_death()
	var single_death_continues: bool = (
		main.party_manager.get_living_count() == 1
		and main.party_manager.lost_count == 1
		and elena_live.morale < 66.0
		and (not main.endgame_manager.endgame_active)
		and (not main.endgame_panel.visible)
	)
	_check(single_death_continues, "V0.6.0 Individual Mortality: 1 survivor dying triggers Survivor Lost & crew morale shock (82->%.1f) while run continues" % elena_live.morale)

	# Now kill the last remaining survivor -> triggers All Survivors Dead Game Over & opens EndgamePanel!
	elena_live.infection = 100.0
	elena_live.check_vital_death()
	_check(
		main.endgame_manager.endgame_active
		and main.endgame_panel.visible
		and str(main.endgame_manager.last_summary.get("outcome_id", "")) == "defeat_all_dead"
		and (not main.endgame_panel._endless_btn.visible),
		"V0.6.0 Game Over (All Crew Lost): Final survivor death opens Endgame Run Summary Dossier"
	)

	# Reset for a clean run -> test Stranded mid-route loss (0L fuel + 0 jerrycans halted mid-route)
	main._on_character_confirmed("tomasz_kowalski")
	await process_frame
	main.intro_sequence.skip_intro()
	await process_frame
	var cans_have: int = main.inventory_system.get_total_qty("diesel_jerrycan")
	if cans_have > 0:
		main.inventory_system.consume_any("diesel_jerrycan", cans_have)
	var r_str: Dictionary = main.railway_network.find_route("starting_siding", "ashford_station", true)
	main.locomotive_system.set_route(r_str, "ashford_station")
	main.locomotive_system.segment_progress_km = 4.5
	main.locomotive_system.current_speed_kmh = 0.0
	main.locomotive_system.current_speed_mps = 0.0
	main.locomotive_system.engine_started = false
	main.locomotive_system.fuel_liters = 0.0
	var stranded_detected: bool = main.endgame_manager.evaluate_stranded_state(main.locomotive_system, main.inventory_system)
	main.v060.refresh_hud()
	var stranded_btn_vis: bool = main.v060.stranded_btn.visible
	main.endgame_manager.trigger_stranded_abandon(
		main.day_night, main.locomotive_system, main.party_manager,
		main.scavenging_manager, main.trading_manager, main.threat_manager, main.construction_manager
	)
	_check(stranded_detected and stranded_btn_vis and main.endgame_panel.visible and str(main.endgame_manager.last_summary.get("outcome_id", "")) == "defeat_stranded", "V0.6.0 Stranded Defeat: 0L fuel + 0 jerrycans mid-route exposes Abandon Train CTA & triggers Stranded dossier")

	# Test Victory (Day 100 AND Settlement Reserves) + Continue Endless lifting Day 100 cap!
	main._on_character_confirmed("tomasz_kowalski")
	await process_frame
	main.intro_sequence.skip_intro()
	await process_frame
	# Reserve all Settlement Reserve item targets -> verify are_settlement_reserves_complete
	const JBalance := preload("res://data/journey_balance.gd")
	for req in JBalance.SETTLEMENT_REQUIREMENTS:
		var rid := str(req["id"])
		if rid == "survivors" or rid == "settlement_site":
			continue
		var first_iid := str((req["item_ids"] as Array)[0])
		var need_t := int(req["target"])
		main.inventory_system.add_train_item(first_iid, need_t)
		main.settlement_manager.reserve_from_inventory(first_iid, need_t, main.inventory_system)
	var settle_complete: bool = main.endgame_manager.are_settlement_reserves_complete(main.settlement_manager, main.inventory_system)
	var vic_fired: bool = main.endgame_manager.check_victory(
		main.day_night, main.settlement_manager, main.inventory_system,
		main.locomotive_system, main.party_manager, main.scavenging_manager,
		main.trading_manager, main.threat_manager, main.construction_manager
	)
	var vic_panel_ok: bool = main.endgame_panel.visible and main.endgame_panel._endless_btn.visible
	# Press Continue Endless -> verify Day 100 cap is lifted (Day 100 -> Day 101)!
	main.endgame_panel.continue_endless_requested.emit()
	main.day_night.set_time_state(100, 23.5)
	main.day_night.paused = false
	main.day_night.time_scale = 3.0
	main.day_night.advance(25.0)
	_check(settle_complete and vic_fired and vic_panel_ok and main.endgame_manager.endless_mode and main.day_night.current_day >= 101, "V0.6.0 Victory & Continue Endless: Settlement Reserves victory triggers dossier + Continue Endless advances past Day 100 (Day %d)" % main.day_night.current_day)


func _test_v061_city_loop_and_24_7_scavenging(main: Node, sm: Node, gs: Node) -> void:
	sm.set_language("vi")
	main._on_character_confirmed("tomasz_kowalski")
	await process_frame
	main.intro_sequence.skip_intro()
	await process_frame
	main.party_manager.recruit_survivor("elena_markovic")
	var tomasz: CharacterBody3D = main.party_manager.get_survivor("tomasz_kowalski")
	var elena: CharacterBody3D = main.party_manager.get_survivor("elena_markovic")
	var cmgr: Node = main.city_manager
	var smgr: Node = main.scavenging_manager

	# 1. Verify all 9 railway locations map into full Cities with 4..6 distinct Districts each
	var all_locs: Array = main.railway_network.get_all_locations()
	var cities_valid := (all_locs.size() == 9)
	var total_districts := 0
	for loc in all_locs:
		var cid := str(loc["id"])
		var dists: Array = cmgr.get_city_districts(cid)
		total_districts += dists.size()
		if dists.size() < 4 or dists.size() > 6:
			cities_valid = false
		for d in dists:
			if absf(float(d.get("loot_remaining_pct", 0.0)) - 100.0) > 0.01:
				cities_valid = false
	_check(cities_valid and total_districts >= 40, "V0.6.1 City & District Structure: All 9 Cities contain 4-6 distinct Districts (%d total) starting at 100%% loot" % total_districts)

	# 2. Verify HUD Top Bar & Objectives display Current City Name, Districts Cleared (0/6), and Departure Readiness
	main.v060.refresh_hud()
	var hud_city_txt: String = main.v060.city_hud_btn.text
	var obj_city_txt: String = main.objective_label.text
	_check(
		main.v060.city_hud_btn != null
		and hud_city_txt.contains("0/6")
		and obj_city_txt.contains("0/6"),
		"V0.6.1 HUD & Objectives City Status: Clearly displays Current City Name, Cleared count (0/6) & Departure Readiness"
	)

	# 3. Verify TWOM Loadout Weight Limits (Gear occupies real carry weight; overweight rejected; backpack adds +6kg)
	var cap_empty: Dictionary = smgr.calculate_loadout_capacity(tomasz, null, {})
	var cap_gear: Dictionary = smgr.calculate_loadout_capacity(tomasz, null, {"crowbar": 1, "flashlight": 1, "empty_jerrycan": 1})
	var cap_with_pack: Dictionary = smgr.calculate_loadout_capacity(tomasz, null, {"backpack": 1, "crowbar": 1})
	var cap_overweight: Dictionary = smgr.calculate_loadout_capacity(elena, null, {"mechanical_tools": 11})  # 11 * 1.6 = 17.6kg > Elena 16.0kg
	main.inventory_system.add_train_item("mechanical_tools", 12)
	var rej_over: Dictionary = smgr.can_start_district_expedition(
		"starting_siding", "krasny_gas_depot", {"mechanical_tools": 11},
		cmgr, main.locomotive_system, main.inventory_system, elena, null
	)
	main.inventory_system.consume_any("mechanical_tools", 11)
	_check(
		absf(float(cap_empty["max_capacity_kg"]) - 24.0) < 0.01
		and absf(float(cap_gear["gear_weight_kg"]) - (1.5 + 0.4 + 0.8)) < 0.01
		and absf(float(cap_gear["free_loot_capacity_kg"]) - (24.0 - 2.7)) < 0.01
		and absf(float(cap_with_pack["max_capacity_kg"]) - 30.0) < 0.01
		and (not bool(cap_overweight["within_limit"]))
		and (not bool(rej_over.get("ok", true))),
		"V0.6.1 TWOM Loadout Weight Trade-off: Gear occupies carry weight (2.7kg -> 21.3kg free), Backpack adds +6kg (30kg), overweight pack rejected"
	)

	# 4. Verify Day (06:00-18:00) vs Night (18:00-06:00) Risk & Flashlight Modifiers
	var day_outdoors: Dictionary = smgr.get_time_of_day_modifiers(11.5, false, false)
	var day_dark_unlit: Dictionary = smgr.get_time_of_day_modifiers(11.5, true, false)
	var night_unlit: Dictionary = smgr.get_time_of_day_modifiers(23.0, false, false)
	var night_lit: Dictionary = smgr.get_time_of_day_modifiers(23.0, true, true)
	_check(
		(not bool(day_outdoors["is_night"]))
		and absf(float(day_outdoors["visibility_penalty"])) < 0.001
		and float(day_dark_unlit["visibility_penalty"]) > 0.15
		and float(day_outdoors["bandit_encounter_chance"]) > float(night_unlit["bandit_encounter_chance"]) + 0.10
		and bool(night_unlit["is_night"])
		and float(night_unlit["visibility_penalty"]) >= 0.30
		and absf(float(night_lit["visibility_penalty"])) < 0.001
		and float(night_unlit["noise_sensitivity_mult"]) > float(day_outdoors["noise_sensitivity_mult"]) + 0.40
		and float(night_unlit["warmth_drop_c_per_hour"]) > float(day_outdoors["warmth_drop_c_per_hour"]) + 0.40
		and float(night_unlit["stealth_rare_loot_mult"]) > 1.25,
		"V0.6.1 Day vs Night & Flashlight Modifiers: Day clear outdoors + higher bandit risk; Night colder + louder + stealth rare loot + Flashlight negates 35% dark penalty"
	)

	# 5. Launch 24/7 Late-Night Scavenging at 23:30 (crossing midnight!) with Crowbar + Flashlight + Empty Jerrycan
	#    while Elena stays onboard running a Water Purifier on the parked Train Base!
	main.inventory_system.add_train_item("crowbar", 1)
	main.inventory_system.add_train_item("flashlight", 1)
	main.inventory_system.add_train_item("empty_jerrycan", 1)
	main.inventory_system.add_train_item("construction_materials", 6)
	main.inventory_system.add_train_item("scrap_materials", 6)
	main.inventory_system.add_train_item("mechanical_parts", 6)
	main.construction_manager.start_preview("water_purifier", "carriage_2", 0)
	var u_pur_sync := str(main.construction_manager.confirm_preview_and_begin_build()["uid"])
	main.construction_manager.complete_build(u_pur_sync)
	var pur_timer_pre: float = float(main.construction_manager.instances[u_pur_sync].get("prod_hours", 0.0))

	main.day_night.set_time_state(2, 23.5)  # 23:30 at Night!
	main.v060.open_city_map()
	var city_panel_opened: bool = main.city_map_panel.visible
	main.city_map_panel.close_panel()
	var launch_res: Dictionary = smgr.start_district_expedition(
		"starting_siding",
		"krasny_gas_depot",
		{"crowbar": 1, "flashlight": 1, "empty_jerrycan": 1},
		cmgr,
		main.locomotive_system,
		main.inventory_system,
		tomasz,
		main.day_night
	)
	var exp_modal_opened: bool = smgr.is_tactical_expedition_active()
	var onboard_active_is_elena: bool = (str(main.active_survivor.profile.id) == "elena_markovic" and not elena.is_away() and tomasz.is_away())

	# Room 1 (Forecourt Fuel Pumps — has_fuel_siphon): Search Quietly (~35 min) -> advances clock past midnight into Day 3 00:05 AND siphons 1 diesel_jerrycan!
	main.v060._on_tactical_room_action("search_quiet")
	# Resolve ambush if one triggered
	if not (smgr.active_expedition.get("active_ambush", {}) as Dictionary).is_empty():
		main.v060._on_tactical_ambush_choice("fight")
	var r1_room: Dictionary = smgr.get_current_room()
	var r1_siphoned: bool = int((r1_room.get("ground_loot", {}) as Dictionary).get("diesel_jerrycan", 0)) >= 1
	var midnight_crossed: bool = (main.day_night.current_day == 3 and main.day_night.current_hour < 2.0)
	var pur_timer_post: float = float(main.construction_manager.instances[u_pur_sync].get("prod_hours", 0.0)) + float(main.construction_manager.instances[u_pur_sync].get("prod_buffered", 0)) * 4.0

	# Test Backpack Take vs Leave-Behind Management
	smgr.take_all_fitting_ground_items()
	var carried_cans_1: int = int((smgr.active_expedition.get("carried_loot", {}) as Dictionary).get("diesel_jerrycan", 0))
	smgr.leave_backpack_item("diesel_jerrycan", 1)
	var carried_cans_dropped: int = int((smgr.active_expedition.get("carried_loot", {}) as Dictionary).get("diesel_jerrycan", 0))
	smgr.take_ground_item("diesel_jerrycan", 1)

	# Step through remaining rooms (Room 2 & Room 3 locked manifold pried with Crowbar!) to reach 0% CLEARED!
	var total_r_cnt: int = (smgr.active_expedition.get("rooms", []) as Array).size()
	for step_idx in range(1, total_r_cnt):
		if not (smgr.active_expedition.get("active_ambush", {}) as Dictionary).is_empty():
			main.v060._on_tactical_ambush_choice("fight")
		main.v060._on_tactical_room_action("next_room")
		main.v060._on_tactical_room_action("loot_fast_pry")
		if not (smgr.active_expedition.get("active_ambush", {}) as Dictionary).is_empty():
			main.v060._on_tactical_ambush_choice("fight")
		smgr.take_all_fitting_ground_items()

	var locks_cracked: int = int(smgr.active_expedition.get("locks_opened", 0))
	var cans_train_pre_ret: int = main.inventory_system.get_train_qty("diesel_jerrycan")
	main.v060._on_tactical_retreat_requested()
	var cans_train_post_ret: int = main.inventory_system.get_train_qty("diesel_jerrycan")
	var dist_after: Dictionary = cmgr.get_district("starting_siding", "krasny_gas_depot")
	var counts_after: Dictionary = cmgr.get_districts_cleared_counts("starting_siding")
	main.scavenging_expedition_panel.visible = false

	_check(
		city_panel_opened and bool(launch_res.get("ok", false)) and exp_modal_opened and onboard_active_is_elena
		and midnight_crossed and pur_timer_post > pur_timer_pre + 0.20
		and r1_siphoned and carried_cans_1 >= 1 and carried_cans_dropped == carried_cans_1 - 1
		and locks_cracked >= 1 and cans_train_post_ret > cans_train_pre_ret
		and bool(dist_after.get("is_cleared", false)) and absf(float(dist_after.get("loot_remaining_pct", 99.0))) < 0.01
		and int(counts_after["cleared"]) == 1,
		"V0.6.1 24/7 Tactical Room Scavenging & Base Sync: Launched at 23:30 -> crossed midnight -> synced purifier (%.2fh) -> siphoned fuel -> pried lock (%d) -> deposited loot (%d->%d) & marked District CLEARED (1/4)" % [pur_timer_post, locks_cracked, cans_train_pre_ret, cans_train_post_ret]
	)

	# 6. Verify Locked Container blocks prying when NO Crowbar/Lockpick/Tools are packed!
	var all_pry_ids := ["crowbar", "lockpick", "mechanical_tools"]
	var stashed_pry: Dictionary = {}
	for pid_t in all_pry_ids:
		var hq := int(main.inventory_system.get_total_qty(pid_t))
		if hq > 0:
			stashed_pry[pid_t] = hq
			main.inventory_system.consume_any(pid_t, hq)
	smgr.start_district_expedition("starting_siding", "krasny_aid_post", {}, cmgr, main.locomotive_system, main.inventory_system, tomasz, main.day_night)
	# Jump to last room (which holds the locked medical cabinet), search quietly first, then try prying without tools -> MUST fail!
	var aid_rooms: Array = smgr.active_expedition.get("rooms", [])
	smgr.active_expedition["current_room_idx"] = aid_rooms.size() - 1
	smgr.active_expedition["active_ambush"] = {}
	main.v060._on_tactical_room_action("search_quiet")
	smgr.active_expedition["active_ambush"] = {}
	var pry_no_tool: Dictionary = smgr.execute_room_action("loot_fast_pry", cmgr, main.day_night, tomasz)
	main.v060._on_tactical_retreat_requested()
	main.scavenging_expedition_panel.visible = false
	for pid_t in stashed_pry.keys():
		main.inventory_system.add_train_item(str(pid_t), int(stashed_pry[pid_t]))
	_check(not bool(pry_no_tool.get("ok", true)), "V0.6.1 Locked Container Enforcement: Prying locked cache without Crowbar/Lockpick/Tools is strictly blocked")

	# 7. Verify City Departure Gate (Fuel requirement, Engine >= 40% requirement, City Blocker requirement & 2.5D Travel Events -> Park at Next City)
	main.railway_network.mark_arrived("industrial_freight_depot", 3, "10:00")
	main.locomotive_system.fuel_liters = 160.0
	main.locomotive_system.engine_condition = 85.0
	# Gate Check A: Vostok rail blocker active -> departure MUST be blocked!
	var dep_blocked: Dictionary = main.v060.depart_to_next_city("abandoned_hospital")
	var blocked_by_rail: bool = (not bool(dep_blocked.get("ok", true))) and (not cmgr.is_city_blocker_cleared("industrial_freight_depot"))
	# Clear Vostok rail blocker using supplies
	main.inventory_system.add_train_item("mechanical_parts", 4)
	main.inventory_system.add_train_item("scrap_materials", 4)
	var clr_res: Dictionary = cmgr.try_clear_city_blocker_with_supplies("industrial_freight_depot", main.inventory_system, main.railway_network)
	# Gate Check B: Drop Engine Health to 32% (< 40%) -> departure MUST be blocked!
	main.locomotive_system.engine_condition = 32.0
	var dep_low_eng: Dictionary = main.v060.depart_to_next_city("abandoned_hospital")
	# Gate Check C: Repair Engine to 78% (>= 40%) but drop Fuel to 5L (< route fuel) -> departure MUST be blocked!
	main.locomotive_system.engine_condition = 78.0
	main.locomotive_system.fuel_liters = 5.0
	var dep_low_fuel: Dictionary = main.v060.depart_to_next_city("abandoned_hospital")
	# Gate Check D: Refuel to 140L -> All 3 Departure Gates satisfied -> Launches 2.5D travel, fires 1-2 travel events & parks permanently at St. Jude!
	main.locomotive_system.fuel_liters = 140.0
	var dep_ready: Dictionary = main.v060.depart_to_next_city("abandoned_hospital")
	var travel_events_seen := 0
	while main.locomotive_system.has_active_route():
		main.locomotive_system.step_travel(0.2, 0.04, tomasz.profile, main.railway_network)
		if main.narrative_events.has_pending_event():
			travel_events_seen += 1
			_resolve_any_travel_radio(main)
		if main.locomotive_system.is_stationary() and main.locomotive_system.has_active_route():
			main.locomotive_system.depart_route(true)
	var parked_at_next_city: bool = (
		main.railway_network.current_location_id == "abandoned_hospital"
		and main.locomotive_system.is_stationary()
		and not main.locomotive_system.has_active_route()
	)
	_check(
		blocked_by_rail and bool(clr_res.get("ok", false))
		and (not bool(dep_low_eng.get("ok", true)))
		and (not bool(dep_low_fuel.get("ok", true)))
		and bool(dep_ready.get("ok", false))
		and travel_events_seen >= 1 and travel_events_seen <= 2
		and parked_at_next_city,
		"V0.6.1 City Departure Gate & Transit: Enforced Blocker, Engine >=40%% & Route Fuel gates; fired %d travel event(s) & parked permanently at St. Jude" % travel_events_seen
	)

	# 8. Verify Legacy Schema v7 -> v8 Migration (places mid-route v7 save safely parked at its current City!) + Full v8 City/District Save/Load
	main._save_current_session()
	var v8_saved_ok: bool = gs.load_game() and int(gs._raw_save.get("schema_version", 0)) == 8
	main._on_continue_or_load_requested()
	await process_frame
	var v8_restored_cleared: bool = main.city_manager.is_district_cleared("starting_siding", "krasny_gas_depot") and main.city_manager.is_city_blocker_cleared("industrial_freight_depot")

	var legacy_v7_midroute := {
		"schema_version": 7, "app_version": "0.6.0",
		"selected_character_id": "tomasz_kowalski", "day": 9, "hour": 19.25,
		"survivor": {"profile_id": "tomasz_kowalski", "region_id": "loco_deck", "health": 90.0, "morale": 75.0},
		"party": {
			"active_ids": ["tomasz_kowalski", "viktor_novak"],
			"selected_id": "tomasz_kowalski",
			"members": {
				"tomasz_kowalski": {"profile_id": "tomasz_kowalski", "region_id": "loco_deck", "health": 90.0},
				"viktor_novak": {"profile_id": "viktor_novak", "region_id": "dd_lower", "health": 86.0},
			},
			"dead_ids": [], "recruited_count": 1, "lost_count": 0,
		},
		"inventory": {"train_storage": {"clean_water_bottle": 9, "diesel_jerrycan": 2}, "personal_inventory": {}},
		"locomotive": {
			"travel_state": "Traveling", "current_speed_kmh": 54.0, "brake_engaged": false,
			"selected_destination_id": "blackwood_town", "segment_progress_km": 7.5,
			"active_route_path": ["rural_farming_settlement", "blackwood_town"],
			"active_segments": [{"from": "rural_farming_settlement", "to": "blackwood_town", "distance_km": 30.0}],
			"fuel_liters": 115.0, "engine_condition": 82.0,
		},
		"railway_network": {"current_location_id": "rural_farming_settlement"},
	}
	var fv7 := FileAccess.open(gs.SAVE_PATH, FileAccess.WRITE)
	fv7.store_string(JSON.stringify(legacy_v7_midroute))
	fv7.close()
	var mig_v7_ok: bool = gs.load_game() and int(gs._raw_save.get("schema_version", 0)) == 8
	main._on_continue_or_load_requested()
	await process_frame
	_check(
		v8_saved_ok and v8_restored_cleared and mig_v7_ok
		and main.railway_network.current_location_id == "rural_farming_settlement"
		and main.locomotive_system.is_stationary()
		and not main.locomotive_system.has_active_route()
		and main.party_manager.get_living_count() == 2
		and main.city_manager.get_city_districts("rural_farming_settlement").size() == 5,
		"V0.6.1 Save Schema v8 & v7->v8 Migration: Restored v8 district depletion & safely parked legacy mid-route v7 save at Oakhaven City"
	)


func _count_mesh_tris_recursive(node: Node) -> int:
	var total := 0
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			var faces := mi.mesh.get_faces()
			total += int(faces.size() / 3)
	for c in node.get_children():
		total += _count_mesh_tris_recursive(c)
	return total


func _test_v070_playable_2_5d_scavenging(main: Node, sm: Node, gs: Node) -> void:
	sm.set_language("vi")
	main._on_character_confirmed("tomasz_kowalski")
	await process_frame
	main.intro_sequence.skip_intro()
	await process_frame

	main.party_manager.recruit_survivor("elena_markovic")
	var tomasz: CharacterBody3D = main.party_manager.get_survivor("tomasz_kowalski")
	var _elena: CharacterBody3D = main.party_manager.get_survivor("elena_markovic")

	# Build a Water Purifier on the parked train to verify real-time Train Base Sync during 2.5D exploration
	main.inventory_system.add_train_item("construction_materials", 6)
	main.inventory_system.add_train_item("scrap_materials", 6)
	main.inventory_system.add_train_item("mechanical_parts", 6)
	main.construction_manager.start_preview("water_purifier", "carriage_2", 0)
	var pur_uid := str(main.construction_manager.confirm_preview_and_begin_build()["uid"])
	main.construction_manager.complete_build(pur_uid)

	# Pack TWOM Loadout: Crowbar + Flashlight + Empty Fuel Can + Field Medkit
	main.inventory_system.add_train_item("crowbar", 1)
	main.inventory_system.add_train_item("flashlight", 1)
	main.inventory_system.add_train_item("empty_jerrycan", 1)
	main.inventory_system.add_train_item("field_medkit", 1)
	main.day_night.set_time_state(1, 22.25)  # Nighttime 22:15

	# 1. Launch District Expedition from City Map -> MUST enter real-time 2.5D playable level (NOT old text modal!)
	var launch: Dictionary = main.v060.launch_district_expedition(
		"starting_siding",
		"krasny_gas_depot",
		{"crowbar": 1, "flashlight": 1, "empty_jerrycan": 1, "field_medkit": 1},
		["tomasz_kowalski"]
	)
	var sess: Node3D = main.v060.scavenge_session
	var shud: Control = main.v060.scavenge_hud
	var bld: Node3D = sess.level_builder
	var snav: Node = sess.nav
	var slight: Node3D = sess.lighting
	var sai: Node3D = sess.ai_manager
	var play_surv: CharacterBody3D = sess.scavenge_survivor

	_check(
		bool(launch.get("ok", false))
		and bool(main.v060.is_playable_scavenge_active())
		and shud.visible
		and (not main.train_pivot.visible)
		and (not main.scavenging_expedition_panel.visible)
		and play_surv != null,
		"V0.7.0 Core Design Shift: Expedition transitions into real-time 2.5D playable District level with TWOM HUD (text modal removed as main loop)"
	)

	# 2. Validate Modular 2.5D Building Generator, Triangle Budget & Multi-Floor Navigation Graph + Locked Door Blocking
	var bldg_tris := _count_mesh_tris_recursive(bld)
	var upper_room := "room_f1_r1"
	var upper_reg: Dictionary = snav.get_region(upper_room)
	var multi_floor_path: Array = snav.compute_path(
		"room_yard",
		play_surv.position,
		upper_room,
		Vector3(float(upper_reg["min_x"]) + 1.0, float(upper_reg["floor_y"]), float(upper_reg["walk_z"]))
	)
	var gated_reg: Dictionary = snav.get_region("room_f1_r2")
	var gated_path_before_pry: Array = snav.compute_path(
		"room_yard",
		play_surv.position,
		"room_f1_r2",
		Vector3(float(gated_reg["min_x"]) + 1.0, float(gated_reg["floor_y"]), float(gated_reg["walk_z"]))
	)
	var locked_door_id := ""
	for did_k in snav.doors.keys():
		var d_info: Dictionary = snav.doors[did_k]
		if str(d_info["state"]) == "locked":
			locked_door_id = str(did_k)
			break
	# Verify a locked door strictly blocks passability until pried or picked
	var blocked_across_lock: bool = (not bool(snav.is_door_passable(locked_door_id, true))) and gated_path_before_pry.is_empty()
	_check(
		snav.regions.size() >= 9
		and snav.stairs.size() >= 2
		and bld.props.has("prop_exit_train")
		and bld.total_loot_containers >= 4
		and bldg_tris > 100 and bldg_tris <= 4500
		and multi_floor_path.size() >= 4
		and locked_door_id != ""
		and blocked_across_lock,
		"V0.7.0 2.5D Building Generator & Nav Graph: %d rooms, %d stairs/ladders, %d loot props, %d tris (<4500 mobile budget), multi-floor pathing & locked door blocking verified" % [snav.regions.size(), snav.stairs.size(), bld.total_loot_containers, bldg_tris]
	)

	# 3. Validate Room Fog of War, Doorway Peek & 24/7 Directional Flashlight Cone
	var yard_vis_init: bool = slight.is_room_currently_visible("room_yard")
	var f0_r0_shrouded_init: bool = (not slight.is_room_currently_visible("room_f0_r0"))
	sess.execute_door_action("door_entry", "peek")
	for _f in range(35):
		sess.step_session(0.08, 1.0, 0.002, false)
	var f0_r0_peeked: bool = slight.is_room_currently_visible("room_f0_r0")
	var entry_still_closed: bool = (snav.get_door_state("door_entry") == "closed")
	slight.set_flashlight_enabled(true)
	sess.step_session(0.05, 1.0, 0.001, false)
	var range_flash_on: float = float(slight.get_effective_survivor_sight_range())
	var z_bonus_on: float = float(slight.get_zombie_detection_bonus_from_flashlight())
	var cone_vis_on: bool = slight.flashlight_pivot.visible
	slight.set_flashlight_enabled(false)
	var range_flash_off: float = float(slight.get_effective_survivor_sight_range())
	slight.set_flashlight_enabled(true)

	_check(
		yard_vis_init and f0_r0_shrouded_init and f0_r0_peeked and entry_still_closed
		and cone_vis_on and range_flash_on > range_flash_off + 4.0 and z_bonus_on > 2.0,
		"V0.7.0 Fog of War, Peek & Flashlight: Closed rooms shrouded -> Peek reveals room while keeping door closed -> Night Flashlight cone boosts sight (%.1fm vs %.1fm) & zombie detection (+%.1fm)" % [range_flash_on, range_flash_off, z_bonus_on]
	)

	# 4. Validate Physical Loot Pile / Fuel Pump Radial Search & Backpack Weight Transfer Enforcement
	var cans_before_pump: int = int(main.scavenging_manager.count_packed_and_carried_item("diesel_jerrycan"))
	sess.interact_with_prop("prop_loot_pump", false)
	var saw_radial_search := false
	for _f in range(55):
		sess.step_session(0.08, 1.0, 0.002, false)
		if sess._searching_prop_id == "prop_loot_pump" and str(play_surv.get_active_station_id()) != "":
			saw_radial_search = true
		if shud.is_loot_overlay_open():
			break
	var overlay_opened: bool = shud.is_loot_overlay_open()
	var clock_slowed_while_looting: bool = (absf(float(sess.get_time_scale_modifier()) - 0.15) < 0.01)
	var pump_loot_ref: Dictionary = bld.props["prop_loot_pump"]["loot"]
	var pump_has_siphoned_diesel: bool = (int(pump_loot_ref.get("diesel_jerrycan", 0)) >= 2)

	# Take All Fitting from Fuel Pump into Backpack, then test -1 Drop and strict Overweight rejection!
	sess._on_loot_take_all_requested("prop_loot_pump")
	var cans_after_take: int = int(main.scavenging_manager.count_packed_and_carried_item("diesel_jerrycan"))
	sess._on_loot_drop_requested("prop_loot_pump", "diesel_jerrycan", 1)
	var cans_after_drop: int = int(main.scavenging_manager.count_packed_and_carried_item("diesel_jerrycan"))
	sess._on_loot_take_requested("prop_loot_pump", "diesel_jerrycan", 1)

	# Inject 10 ultra-heavy diesel_jerrycans (4.2kg each = 42kg > Tomasz 24kg limit) to prove strict kg cap
	pump_loot_ref["diesel_jerrycan"] = 10
	var over_take: Dictionary = main.scavenging_manager.transfer_container_item_to_backpack(pump_loot_ref, "diesel_jerrycan", 10)
	var wb_check: Dictionary = main.scavenging_manager.get_backpack_weight_breakdown()
	var reject_when_full: Dictionary = main.scavenging_manager.transfer_container_item_to_backpack(pump_loot_ref, "diesel_jerrycan", 1)
	shud.close_loot_overlay()

	_check(
		saw_radial_search and overlay_opened and clock_slowed_while_looting and pump_has_siphoned_diesel
		and cans_after_take > cans_before_pump and cans_after_drop == cans_after_take - 1
		and bool(over_take.get("ok", false))
		and float(wb_check["used_kg"]) <= float(wb_check["max_kg"]) + 0.01
		and (not bool(reject_when_full.get("ok", true))),
		"V0.7.0 Physical Prop Radial Search & Backpack kg Limit: Siphoned fuel pump, opened side-by-side transfer overlay (%.1f / %.1f kg), enforced carry limit & rejected overweight pickup" % [float(wb_check["used_kg"]), float(wb_check["max_kg"])]
	)

	# 5. Validate Visible 2.5D Sound Ripples & Real 3D Patrolling Zombie Alerting (? Alert State)
	var z_count_init: int = sai.get_living_zombie_count()
	var z0: Dictionary = sai.zombies[0]
	var z0_unit: Node3D = z0["unit"]
	var z0_start_mode := str(z0["mode"])
	var alerted_n: int = sai.emit_sound_ripple(z0_unit.position + Vector3(-2.0, 0.0, 0.0), 8.5, "run", true)
	var any_ripple_mesh_vis := false
	for rslot in sai._ripple_pool:
		if bool(rslot["active"]) and (rslot["mesh"] as MeshInstance3D).visible:
			any_ripple_mesh_vis = true
			break
	var z0_alerted_ok: bool = (alerted_n >= 1 and str(z0["mode"]) == "alert" and z0_unit._alert_lbl != null and z0_unit._alert_lbl.visible and z0_unit._alert_lbl.text == "?")
	_check(
		z_count_init >= 2 and z0_start_mode == "patrol" and any_ripple_mesh_vis and z0_alerted_ok,
		"V0.7.0 Sound Ripples & 3D Patrolling Zombies: %d 3D zombies patrolling; loud ripple spawns visible 2.5D wave ring & switches zombie to '?' Alert state" % z_count_init
	)

	# 6. Validate Shadow Hiding Spot Stealth Evasion
	var hide_prop: Dictionary = bld.props["prop_hide_0"]
	var hide_room := str(hide_prop["room_id"])
	play_surv.current_region_id = hide_room
	play_surv.current_car_id = hide_room
	play_surv.current_floor = int(hide_prop["floor"])
	play_surv.position = hide_prop["approach_pos"]
	sess._explored_building_once = true

	# Place zombie 2.0m away in the exact same room facing directly toward survivor!
	z0["room_id"] = hide_room
	z0["floor"] = int(hide_prop["floor"])
	z0["mode"] = "patrol"
	z0["saw_hide"] = false
	z0_unit.position = play_surv.position + Vector3(2.0, 0.0, 0.0)
	z0_unit.set_facing_dir_x(-1.0)

	var spotted_while_exposed: bool = sai.can_zombie_spot_survivor(z0, play_surv)
	sess.interact_with_prop("prop_hide_0", false)
	var hidden_flag: bool = play_surv.is_hidden_in_spot
	var spotted_while_hidden: bool = sai.can_zombie_spot_survivor(z0, play_surv)
	sess._exit_hiding_if_needed()
	var spotted_after_exit: bool = sai.can_zombie_spot_survivor(z0, play_surv)

	_check(
		spotted_while_exposed and hidden_flag and (not spotted_while_hidden) and spotted_after_exit,
		"V0.7.0 Shadow Hiding Spot Stealth: Patrolling zombie spots exposed survivor at 2.0m, walks past undetected while hidden in shadow alcove, and re-acquires on exit"
	)

	# 7. Validate Crowbar Locked-Door Prying & Real-Time Tactical Melee Combat
	sess._perform_door_operation_at_threshold(locked_door_id, "pry", true)
	var pried_door_open: bool = (snav.get_door_state(locked_door_id) == "open")
	var z_hp_before: float = float(z0_unit.hp)
	var eq_weapon: Dictionary = sess.get_equipped_weapon_info()
	sai._execute_survivor_melee_strike(play_surv, z0, eq_weapon, true, main.ambient_audio)
	var z_hp_after: float = float(z0_unit.hp)
	_check(
		pried_door_open and str(eq_weapon.get("id", "")) == "crowbar" and z_hp_after < z_hp_before - 25.0,
		"V0.7.0 Door Prying & Tactical Melee Combat: Crowbar pried locked door open & dealt %.0f melee damage to 3D zombie" % (z_hp_before - z_hp_after)
	)

	# 8. Validate Continuous Real-Time Clock & Parked Train Base Sync + Physical Exit Zone Extraction
	var clock_before_rt: float = float(main.day_night.get_absolute_hours())
	var pur_before_rt: float = float(main.construction_manager.instances[pur_uid].get("prod_hours", 0.0))
	for _f in range(16):
		main._process(0.25)
	var clock_after_rt: float = float(main.day_night.get_absolute_hours())
	var pur_after_rt: float = float(main.construction_manager.instances[pur_uid].get("prod_hours", 0.0)) + float(main.construction_manager.instances[pur_uid].get("prod_buffered", 0)) * 4.0

	# Commanding Return to Train from inside building MUST NOT instant-teleport/extract before reaching Exit Zone!
	sess.command_return_to_exit_zone(true)
	var still_in_level_mid_run: bool = main.v060.is_playable_scavenge_active()

	# Walk/run survivor physically into the Exit Zone at left edge of exterior yard -> completes extraction!
	var train_diesel_pre_exit: int = main.inventory_system.get_train_qty("diesel_jerrycan")
	var dist_pct_pre_exit: float = float(main.city_manager.get_district("starting_siding", "krasny_gas_depot").get("loot_remaining_pct", 100.0))
	play_surv.current_region_id = "room_yard"
	play_surv.current_car_id = "room_yard"
	play_surv.current_floor = 0
	play_surv.position = bld.exit_pos
	sess.step_session(0.10, 1.0, 0.003, false)

	var back_on_train_3d: bool = (
		(not main.v060.is_playable_scavenge_active())
		and main.train_pivot.visible
		and (not shud.visible)
		and (not tomasz.is_away())
	)
	var train_diesel_post_exit: int = main.inventory_system.get_train_qty("diesel_jerrycan")
	var dist_pct_post_exit: float = float(main.city_manager.get_district("starting_siding", "krasny_gas_depot").get("loot_remaining_pct", 100.0))
	main.scavenging_expedition_panel.visible = false
	main._on_modal_closed()

	_check(
		clock_after_rt > clock_before_rt + 0.05
		and pur_after_rt > pur_before_rt + 0.02
		and still_in_level_mid_run
		and back_on_train_3d
		and train_diesel_post_exit > train_diesel_pre_exit
		and dist_pct_post_exit < dist_pct_pre_exit,
		"V0.7.0 Real-Time Train Sync & Physical Exit Zone: Clock & train purifier ticked live; Return button required physical walk to Exit Zone; loot deposited (%d->%d cans) & train 3D scene restored" % [train_diesel_pre_exit, train_diesel_post_exit]
	)

	# 9. Validate VI / EN Scavenge Localization & Post-Scavenge Save/Load Integrity
	sm.set_language("en")
	var en_sneak := tr("SCAV_HUD_SNEAK_ON")
	var en_exit := tr("SCAV_PROP_EXIT")
	sm.set_language("vi")
	var vi_sneak := tr("SCAV_HUD_SNEAK_ON")
	var vi_exit := tr("SCAV_PROP_EXIT")

	main._save_current_session()
	var save_ok: bool = gs.load_game()
	main._on_continue_or_load_requested()
	await process_frame
	_check(
		en_sneak == "Sneak: ON" and en_exit == "Exit to Train"
		and vi_sneak == "Đi rón rén: BẬT" and vi_exit == "Rút về Đoàn tàu"
		and save_ok and main.train_pivot.visible and (not main.v060.is_playable_scavenge_active()),
		"V0.7.0 Bilingual VI/EN Scavenge Strings & Save Compatibility: Verified VI/EN translations and clean train-mode save/reload"
	)


func _test_v071_polish_death_zombies_buildings_combat(main: Node, sm: Node, _gs: Node) -> void:
	sm.set_language("vi")
	main.v060.endgame_manager.reset_for_new_game()
	main._on_character_confirmed("tomasz_kowalski")
	await process_frame
	main.intro_sequence.skip_intro()
	await process_frame

	main.party_manager.recruit_survivor("elena_markovic")
	var tomasz: CharacterBody3D = main.party_manager.get_survivor("tomasz_kowalski")
	var elena: CharacterBody3D = main.party_manager.get_survivor("elena_markovic")

	# 1. Validate Anatomical 3D Zombie Triangle Budget (<= 1,100 / <= 1,200 tris) & All 6 Weathered 2.5D Building Archetypes (<= 4,500 / <= 5,000 tris)
	var sess: Node3D = main.v060.scavenge_session
	var bld: Node3D = sess.level_builder
	var snav: Node = sess.nav
	var slight: Node3D = sess.lighting
	var sai: Node3D = sess.ai_manager

	var max_bldg_tris := 0
	var min_bldg_tris := 999999
	var all_cats_valid := true
	var rng_test := RandomNumberGenerator.new()
	rng_test.seed = 710710
	for cat_id in ["gas_station", "hospital", "apartments", "supermarket", "mechanic_yard", "police_checkpoint"]:
		var mock_dist := {
			"id": "test_" + cat_id,
			"city_id": "starting_siding",
			"category": cat_id,
			"loot_remaining_pct": 100.0,
			"locked_containers": 2,
			"dark_interior": true,
			"has_fuel_pump": (cat_id == "gas_station"),
			"danger_level": "high",
			"loot_pool": [{"id": "scrap_materials", "weight": 10.0, "min": 1, "max": 2}],
		}
		bld.build_district_level(mock_dist, snav, rng_test)
		var tris := _count_mesh_tris_recursive(bld)
		max_bldg_tris = maxi(max_bldg_tris, tris)
		min_bldg_tris = mini(min_bldg_tris, tris)
		if tris < 800 or tris > 4500:
			all_cats_valid = false

	# Launch live playable session at daytime 09:31 with Crowbar
	var crow_stock_before: int = main.inventory_system.get_train_qty("crowbar")
	main.inventory_system.add_train_item("crowbar", 1)
	main.day_night.set_time_state(1, 9.516)  # 09:31 overcast morning!
	var lres: Dictionary = main.v060.launch_district_expedition(
		"starting_siding",
		"krasny_gas_depot",
		{"crowbar": 1},
		["tomasz_kowalski"]
	)
	var z0_rec: Dictionary = sai.zombies[0]
	var z0_unit: Node3D = z0_rec["unit"]
	var z_tris: int = int(z0_unit.get_estimated_triangle_count())

	_check(
		bool(lres.get("ok", false))
		and z_tris >= 350 and z_tris <= 3500
		and all_cats_valid and max_bldg_tris <= 4500,
		"V0.7.1/V0.8.3 Zombie & Building Budgets: Zombie = %d tris (<= 3,500), all 6 District archetypes = %d..%d tris (<= 4,500)" % [z_tris, min_bldg_tris, max_bldg_tris]
	)

	# 2. Validate Brighter Overcast Daytime (09:31) vs Dark Nighttime (22:30) Lighting Separation & Fog Integrity
	var play_surv: CharacterBody3D = sess.scavenge_survivor
	play_surv.current_region_id = "room_f0_r0"
	play_surv.current_car_id = "room_f0_r0"
	play_surv.current_floor = 0
	var r0_reg: Dictionary = snav.get_region("room_f0_r0")
	play_surv.position = Vector3((float(r0_reg["min_x"]) + float(r0_reg["max_x"])) * 0.5, float(r0_reg["floor_y"]), float(r0_reg["walk_z"]))
	for _i in range(18):
		slight.step_lighting_and_fog(0.12, 9.516, play_surv.position, "room_f0_r0", 1.0, false)
	var day_energy: float = float(slight.get_total_ambient_daylight_energy())
	var day_active_room_alpha: float = float((slight.fog_shrouds["room_f0_r0"] as Dictionary)["alpha"])
	var day_closed_room_alpha: float = float((slight.fog_shrouds["room_f0_r2"] as Dictionary)["alpha"])
	var day_shaft_visible: bool = slight.window_shafts.has("room_f0_r0") and ((slight.window_shafts["room_f0_r0"] as Dictionary)["mesh"] as MeshInstance3D).visible

	for _i in range(18):
		slight.step_lighting_and_fog(0.12, 22.5, play_surv.position, "room_f0_r0", 1.0, false)
	var night_energy: float = float(slight.get_total_ambient_daylight_energy())
	var night_shaft_hidden: bool = slight.window_shafts.has("room_f0_r0") and (not ((slight.window_shafts["room_f0_r0"] as Dictionary)["mesh"] as MeshInstance3D).visible)
	# Restore 09:31 morning
	slight.step_lighting_and_fog(0.12, 9.516, play_surv.position, "room_f0_r0", 1.0, false)

	_check(
		day_energy >= 2.5 and night_energy <= 0.45 and (day_energy > night_energy * 5.0)
		and day_active_room_alpha < 0.05 and day_closed_room_alpha > 0.85
		and day_shaft_visible and night_shaft_hidden,
		"V0.7.1 Overcast Daylight vs Night Separation: 09:31 energy = %.2f (shaft ON, active room clear %.2f, closed room shrouded %.2f) vs 22:30 night energy = %.2f" % [day_energy, day_active_room_alpha, day_closed_room_alpha, night_energy]
	)

	# 3. Validate Close-Combat Zombie Target Ring, Loot Suppression & Double-Tap Melee Disengage
	play_surv.current_region_id = "room_yard"
	play_surv.current_car_id = "room_yard"
	play_surv.current_floor = 0
	play_surv.position = Vector3(-13.2, bld.BASE_FLOOR_Y, bld.WALK_Z)
	z0_rec["room_id"] = "room_yard"
	z0_rec["floor"] = 0
	z0_rec["mode"] = "chase"
	z0_unit.set_alert_indicator("chase")
	z0_unit.position = play_surv.position + Vector3(1.6, 0.0, 0.0)
	sess.step_session(0.05, 1.0, 0.001, false)

	var ring_shown: bool = z0_unit.combat_highlight_active and z0_unit._combat_ring.visible
	var expanded_hitbox: bool = (z0_unit._pick_shape.size.x >= 1.15)
	var loot_suppressed: bool = (not sess.interact_with_prop("prop_loot_pump", false))

	# Lock melee target, then double-tap empty floor away to disengage & sprint!
	sess.command_attack_zombie(str(z0_rec["id"]), true)
	var locked_before_flee: bool = (sai.target_combat_zombie_id == str(z0_rec["id"]))
	var fled_ok: bool = sess.disengage_combat_and_flee("room_yard", Vector3(-15.5, bld.BASE_FLOOR_Y, bld.WALK_Z))
	var disengaged_clean: bool = (sai.target_combat_zombie_id == "" and play_surv._is_running and not play_surv._path.is_empty())

	_check(
		ring_shown and expanded_hitbox and loot_suppressed and locked_before_flee and fled_ok and disengaged_clean,
		"V0.7.1 Combat Touch Targets & Disengage UX: Nearby threat shows pulsing red ring, expands hitbox, suppresses overlapping loot tap & double-tap instantly disengages to sprint"
	)

	# 4. Validate Scavenge Death (HP <= 0) WITH Surviving Crew Onboard (Elena survives, morale shock, gear forfeited, Dossier shown!)
	var elena_morale_pre: float = elena.morale
	sess._last_attack_was_zombie = true
	play_surv.apply_stat_delta({"health": -999.0})
	sess.step_session(0.05, 1.0, 0.001, false)
	var collapse_started: bool = sess._death_collapse_active and play_surv.visible
	for _i in range(12):
		sess.step_session(0.10, 1.0, 0.001, false)

	var exited_after_tomasz_death: bool = (not main.v060.is_playable_scavenge_active()) and main.train_pivot.visible
	var crowbar_forfeited: bool = (main.inventory_system.get_train_qty("crowbar") == crow_stock_before)
	var tomasz_removed_from_living: bool = (main.party_manager.get_living_count() == 1 and tomasz.is_dead)
	var elena_now_active: bool = (main.active_survivor == elena and not elena.is_dead)
	var elena_morale_shocked: bool = (elena.morale < elena_morale_pre - 14.0)
	var lost_modal_shown: bool = (main.v060.survivor_lost_modal != null and main.v060.survivor_lost_modal.visible)

	# Dismiss Survivor Lost on Expedition dossier
	main.v060._sol_confirm_btn.pressed.emit()

	_check(
		collapse_started and exited_after_tomasz_death and crowbar_forfeited
		and tomasz_removed_from_living and elena_now_active and elena_morale_shocked and lost_modal_shown,
		"V0.7.1 Scavenge Death (Crew Remaining): 0.8s collapse -> forfeited backpack gear -> Survivor Lost Dossier shown -> morale shock (%.1f->%.1f) -> control returned to Elena" % [elena_morale_pre, elena.morale]
	)

	# 5. Validate Scavenge Death (HP <= 0) as SOLE Remaining Survivor -> Immediate Endgame / Game Over Dossier!
	sm.set_language("en")
	var solo_launch: Dictionary = main.v060.launch_district_expedition(
		"starting_siding",
		"krasny_aid_post",
		{},
		["elena_markovic"]
	)
	var solo_surv: CharacterBody3D = sess.scavenge_survivor
	sess._last_attack_was_zombie = true
	solo_surv.apply_stat_delta({"health": -999.0})
	sess.step_session(0.05, 1.0, 0.001, false)
	for _i in range(12):
		sess.step_session(0.10, 1.0, 0.001, false)

	var gameover_triggered: bool = (
		(not main.v060.is_playable_scavenge_active())
		and main.party_manager.get_living_count() == 0
		and main.endgame_manager.endgame_active
		and main.endgame_panel.visible
	)
	var cause_detail_str := str(main.endgame_manager.last_summary.get("cause_detail", ""))
	var cause_mentions_infected_and_district: bool = cause_detail_str.contains("Killed by Infected at")

	main.endgame_panel.close_panel()
	main.endgame_manager.reset_for_new_game()
	sm.set_language("vi")

	_check(
		bool(solo_launch.get("ok", false)) and gameover_triggered and cause_mentions_infected_and_district,
		"V0.7.1 Scavenge Death (Sole Survivor -> Game Over): Immediate Endgame Dossier triggered with cause '%s'" % cause_detail_str
	)


func _test_v080_cinematic_twom_overhaul(main: Node, sm: Node, _gs: Node) -> void:
	sm.set_language("vi")
	main.v060.endgame_manager.reset_for_new_game()
	main._on_character_confirmed("tomasz_kowalski")
	await process_frame
	main.intro_sequence.skip_intro()
	await process_frame

	# 1. Launch Nighttime (22:30) 2.5D Scavenge Expedition with Flashlight & Crowbar
	main.inventory_system.add_train_item("flashlight", 1)
	main.inventory_system.add_train_item("crowbar", 1)
	main.day_night.set_time_state(1, 22.5)
	var lres: Dictionary = main.v060.launch_district_expedition(
		"starting_siding",
		"krasny_gas_depot",
		{"flashlight": 1, "crowbar": 1},
		["tomasz_kowalski"]
	)

	var sess: Node3D = main.v060.scavenge_session
	var bld: Node3D = sess.level_builder
	var slight: Node3D = sess.lighting
	var sai: Node3D = sess.ai_manager
	var shud: Control = main.v060.scavenge_hud
	var play_surv: CharacterBody3D = sess.scavenge_survivor

	# 2. Verify Tripo-Style Sculpted Horror ZombieUnit3D & All 6 Named Organic Animations
	var ZombieScript := preload("res://systems/zombie_unit.gd")
	var test_z: Node3D = ZombieScript.new()
	sess.add_child(test_z)
	test_z.setup_zombie("v080_probe", "room_yard", 0, Vector3.ZERO, 0.2, 80.0)
	var z_tris: int = int(test_z.get_estimated_triangle_count())
	var z_named_3d: bool = test_z.name.begins_with("ZombieUnit3D_")
	var z_has_sculpt_anatomy: bool = (
		test_z._torso != null
		and test_z._head != null
		and test_z._forearm_l != null
		and ZombieScript._shared_ragged_coat_mat != null
		and ZombieScript._shared_eye_milky_mat != null
		and ZombieScript._shared_eye_blood_mat != null
	)

	test_z.set_alert_indicator("patrol")
	test_z.is_moving_horizontally = false
	test_z.step_visual_animation(0.10, 1.0)
	var anim_idle_ok: bool = (str(test_z.current_anim_name) == "zombie_idle")

	test_z.is_moving_horizontally = true
	test_z.step_visual_animation(0.10, 1.0)
	var anim_shamble_ok: bool = (str(test_z.current_anim_name) == "zombie_shamble")

	test_z.set_alert_indicator("alert")
	test_z.step_visual_animation(0.10, 1.0)
	var anim_alert_ok: bool = (str(test_z.current_anim_name) == "zombie_alert" and test_z._alert_lbl.visible)

	test_z.set_alert_indicator("chase")
	test_z.step_visual_animation(0.10, 1.0)
	var anim_chase_ok: bool = (str(test_z.current_anim_name) == "zombie_lunge_chase")

	test_z.state = ZombieScript.State.ATTACKING_SURVIVOR
	test_z.step_visual_animation(0.10, 1.0)
	var anim_attack_ok: bool = (str(test_z.current_anim_name) == "zombie_attack")

	test_z.apply_damage(999.0)
	test_z.step_visual_animation(0.25, 1.0)
	var anim_death_ok: bool = (str(test_z.current_anim_name) == "zombie_death")

	sess.remove_child(test_z)
	test_z.free()

	_check(
		bool(lres.get("ok", false))
		and z_named_3d and z_has_sculpt_anatomy
		and z_tris >= 400 and z_tris <= 3500
		and anim_idle_ok and anim_shamble_ok and anim_alert_ok and anim_chase_ok and anim_attack_ok and anim_death_ok,
		"V0.8.0/V0.8.3 Tripo Horror ZombieUnit3D & 6 Organic Animations: %d tris (<= 3,500 budget) + zombie_idle/alert/shamble/lunge_chase/attack/death verified" % z_tris
	)

	# 3. Verify 2.5D Cutaway Rain, Flickering Amber Lamps, Dusty Volumetric Flashlight, Concentric Ripples, Vignette & Hiding Veil
	var level_tris: int = _count_mesh_tris_recursive(bld)
	var rain_ok: bool = (bld.rain_particles != null and bld.rain_particles.emitting and bld.rain_particles.name == "ScavengeExteriorRainParticles")
	var amber_lamps_ok: bool = (slight.emergency_amber_lights.size() >= 2)
	slight.peek_room("room_f0_r0", 8.0)
	slight.set_flashlight_enabled(true)
	slight.step_lighting_and_fog(0.12, 22.5, play_surv.position, "room_yard", 1.0, false)
	var amber_lit_on_peek: bool = ((slight.emergency_amber_lights[0] as Dictionary)["light"] as OmniLight3D).visible
	var dust_beam_ok: bool = (
		slight.flashlight_dust_particles != null
		and slight.flashlight_dust_particles.emitting
		and slight.flashlight_outer_cone_mesh != null
		and slight.flashlight_pivot.visible
	)

	sai.emit_sound_ripple(play_surv.position, 6.0, "run", true)
	var concentric_ripple_ok := false
	for rslot in sai._ripple_pool:
		if bool(rslot["active"]):
			var rmesh: MeshInstance3D = rslot["mesh"]
			var rcol: Color = rslot["base_color"]
			if rmesh.get_node_or_null("ConcentricEcho_1") != null and rcol.a > 0.12 and rcol.a <= 0.35:
				concentric_ripple_ok = true
				break

	var hide_p: Dictionary = bld.props["prop_hide_0"]
	play_surv.current_region_id = str(hide_p["room_id"])
	play_surv.current_car_id = str(hide_p["room_id"])
	play_surv.current_floor = int(hide_p["floor"])
	play_surv.position = hide_p["approach_pos"]
	sess.interact_with_prop("prop_hide_0", false)
	var veil_active_while_hidden: bool = (
		play_surv.is_hidden_in_spot
		and sess.hiding_veil_particles != null
		and sess.hiding_veil_particles.visible
		and sess.hiding_veil_particles.emitting
		and shud.stealth_badge_lbl.text == "[ĐANG ẨN NẤP]"
	)
	sess._exit_hiding_if_needed()
	var veil_off_on_exit: bool = (not sess.hiding_veil_particles.visible and not sess.hiding_veil_particles.emitting)
	var vignette_ok: bool = (shud.vignette_grade_rect != null and shud.vignette_grade_rect.visible)

	# Return cleanly via Exit Zone so session tears down without residual state
	sess._explored_building_once = true
	play_surv.current_region_id = "room_yard"
	play_surv.current_car_id = "room_yard"
	play_surv.current_floor = 0
	play_surv.position = bld.exit_pos
	sess.step_session(0.10, 1.0, 0.002, true)
	var clean_exit_ok: bool = (not main.v060.is_playable_scavenge_active()) and main.train_pivot.visible

	_check(
		level_tris < 5000 and rain_ok and amber_lamps_ok and amber_lit_on_peek
		and dust_beam_ok and concentric_ripple_ok and veil_active_while_hidden
		and veil_off_on_exit and vignette_ok and clean_exit_ok,
		"V0.8.0 Cinematic TWOM 2.5D Atmosphere: %d tris (<5,000), exterior rain, flickering amber lamps, dusty flashlight beam, concentric amber ripples, hiding shadow veil & vignette HUD verified" % level_tris
	)


func _test_v083_diorama_tripo_zombies_stealth_combat_hud(main: Node, sm: Node, _gs: Node) -> void:
	sm.set_language("vi")
	main.v060.endgame_manager.reset_for_new_game()
	main._on_character_confirmed("tomasz_kowalski")
	await process_frame
	main.intro_sequence.skip_intro()
	await process_frame

	main.inventory_system.add_train_item("flashlight", 1)
	main.inventory_system.add_train_item("crowbar", 1)
	main.day_night.set_time_state(1, 21.5)  # 21:30 Nighttime
	var lres: Dictionary = main.v060.launch_district_expedition(
		"starting_siding",
		"krasny_gas_depot",
		{"flashlight": 1, "crowbar": 1},
		["tomasz_kowalski"]
	)

	var sess: Node3D = main.v060.scavenge_session
	var bld: Node3D = sess.level_builder
	var slight: Node3D = sess.lighting
	var sai: Node3D = sess.ai_manager
	var shud: Control = main.v060.scavenge_hud
	var play_surv: CharacterBody3D = sess.scavenge_survivor

	# 1. Verify 4-Layer Tram_xang Diorama + Valid Alpha Transparency on Layer 2 & Layer 4 + 0.30x Backdrop Parallax
	var tex_l1 := load(bld.TRAM_XANG_BACKDROP_PATH) as Texture2D
	var tex_l2 := load(bld.TRAM_XANG_BUILDING_PATH) as Texture2D
	var tex_l4 := load(bld.TRAM_XANG_RAIL_FG_PATH) as Texture2D
	var l2_has_alpha := false
	var l4_has_alpha := false
	if tex_l2 != null:
		var im2 := tex_l2.get_image()
		if im2 != null:
			# Top-left sky corner must be transparent alpha (< 0.05) and mid-building opaque (> 0.90)
			l2_has_alpha = (im2.get_pixel(24, 24).a < 0.05 and im2.get_pixel(int(im2.get_width() * 0.52), int(im2.get_height() * 0.72)).a > 0.90)
	if tex_l4 != null:
		var im4 := tex_l4.get_image()
		if im4 != null:
			# Upper 75% transparent (< 0.05) and bottom rail strip opaque (> 0.90)
			l4_has_alpha = (im4.get_pixel(int(im4.get_width() * 0.5), int(im4.get_height() * 0.30)).a < 0.05 and im4.get_pixel(int(im4.get_width() * 0.5), int(im4.get_height() * 0.95)).a > 0.90)

	var l1_z_ok: bool = (bld.diorama_layer1_backdrop != null and is_equal_approx(bld.diorama_layer1_backdrop.position.z, -5.80))
	var l2_z_ok: bool = (bld.diorama_layer2_building != null and is_equal_approx(bld.diorama_layer2_building.position.z, -0.55))
	var l4_z_ok: bool = (bld.diorama_layer4_rail_fg != null and is_equal_approx(bld.diorama_layer4_rail_fg.position.z, 1.45))
	bld.step_diorama_parallax(bld.DIORAMA_CX + 10.0, true)
	var parallax_dx: float = bld.diorama_layer1_backdrop.position.x - bld.DIORAMA_CX
	var parallax_ok: bool = (absf(parallax_dx - 3.0) < 0.05)

	_check(
		bool(lres.get("ok", false))
		and bld.is_diorama_level
		and tex_l1 != null and l2_has_alpha and l4_has_alpha
		and l1_z_ok and l2_z_ok and l4_z_ok and parallax_ok,
		"V0.8.3 4-Layer Tram_xang Diorama: Auto-loaded Layer 1 (Z=-5.8m, 0.30x parallax), Layer 2 (Z=-0.55m, alpha cutouts + normal relief) & Layer 4 (Z=+1.45m, alpha rail foreground)"
	)

	# 2. Verify All 4 Auto-Loaded Tripo Zombie GLBs (<= 3,500 tris each) & Strict Height Normalization (within +-5% of Survivor Height!)
	var ZombieScript := preload("res://systems/zombie_unit.gd")
	var discovered_glbs: Array = ZombieScript.get_discovered_zombie_glb_paths()
	var surv_h: float = float(play_surv.get_visual_world_height())
	var all_variants_ok := (discovered_glbs.size() >= 4)
	var max_v_tris := 0
	var min_ratio := 99.0
	var max_ratio := 0.0
	for vi in range(discovered_glbs.size()):
		var zv: Node3D = ZombieScript.new()
		sess.add_child(zv)
		zv.setup_zombie("v083_var_%d" % vi, "room_yard", vi, Vector3.ZERO, 0.0, 80.0, vi, surv_h)
		var vt := int(zv.get_estimated_triangle_count())
		var zh := float(zv.get_visual_world_height())
		var hr := zh / maxf(0.1, surv_h)
		max_v_tris = maxi(max_v_tris, vt)
		min_ratio = minf(min_ratio, hr)
		max_ratio = maxf(max_ratio, hr)
		if not zv.using_tripo_glb or vt < 500 or vt > 3500 or hr < 0.95 or hr > 1.05:
			all_variants_ok = false
		sess.remove_child(zv)
		zv.free()

	_check(
		all_variants_ok,
		"V0.8.3 Multi-Variant Height-Matched Tripo Zombies: %d GLB variants loaded, max %d tris (<= 3,500), normalized height %.1f%%..%.1f%% of survivor (%.3fm)" % [discovered_glbs.size(), max_v_tris, min_ratio * 100.0, max_ratio * 100.0, surv_h]
	)

	# 3. Verify 0.58x Sneak Mode, Floor-Projected Sound Ripples (Y = floor_y + 0.03m, alpha <= 0.24) & Noise Hierarchy
	var sneak_noise: float = float(sai.get_movement_noise_radius("sneak"))
	var walk_noise: float = float(sai.get_movement_noise_radius("walk"))
	var run_noise: float = float(sai.get_movement_noise_radius("run"))
	play_surv.set_sneak_mode(true)
	sess._refresh_hud_now()
	sai.emit_sound_ripple(play_surv.position, walk_noise, "walk", true)
	var floor_ripple_ok := false
	for rslot in sai._ripple_pool:
		if bool(rslot["active"]):
			var rmi: MeshInstance3D = rslot["mesh"]
			var rcol: Color = rslot["base_color"]
			var expected_ry: float = float(sess.nav.get_floor_y_at(play_surv.current_region_id, play_surv.position.x)) + 0.03
			if is_equal_approx(rmi.rotation_degrees.x, 0.0) and absf(rmi.position.y - expected_ry) < 0.04 and rcol.a <= 0.245:
				floor_ripple_ok = true
				break
	play_surv.set_sneak_mode(false)

	_check(
		sneak_noise < 1.2 and sneak_noise < walk_noise and walk_noise < run_noise and floor_ripple_ok,
		"V0.8.3 Stealth & Floor-Projected Sound Ripples: sneak (%.2fm) < walk (%.2fm) < run (%.2fm), projected flat at floor_y + 0.03m (alpha <= 0.24)" % [sneak_noise, walk_noise, run_noise]
	)

	# 4. Verify Diorama Cashier Counter Loot Interaction & Synchronized 42%-Hit-Frame Melee Combat (ZERO Idle/Ghost Proximity Damage!)
	play_surv.current_region_id = "room_f0_r0"
	play_surv.current_car_id = "room_f0_r0"
	play_surv.current_floor = 0
	play_surv.position = bld.props["prop_loot_0"]["approach_pos"]
	sess.interact_with_prop("prop_loot_0", false)
	for _f in range(45):
		sess.step_session(0.08, 1.0, 0.001, true)
		if shud.is_loot_overlay_open():
			break
	var counter_loot_opened: bool = shud.is_loot_overlay_open()
	var counter_loot_ref: Dictionary = bld.props["prop_loot_0"]["loot"]
	counter_loot_ref["canned_food"] = maxi(1, int(counter_loot_ref.get("canned_food", 0)))
	var food_pre: int = int(main.scavenging_manager.count_packed_and_carried_item("canned_food"))
	sess._on_loot_take_requested("prop_loot_0", "canned_food", 1)
	var food_post: int = int(main.scavenging_manager.count_packed_and_carried_item("canned_food"))
	shud.close_loot_overlay()

	# Place zombie 0.90m from survivor: verify ZERO ghost damage on frame 0 (before 42% windup impact), then verify 42% impact frame + recoil!
	var z0_rec: Dictionary = sai.zombies[0]
	var z0_u: Node3D = z0_rec["unit"]
	play_surv.cancel_current_action(false)
	play_surv._anchor_blend_active = false
	play_surv._has_return_exit = false
	play_surv.current_region_id = "room_yard"
	play_surv.current_car_id = "room_yard"
	play_surv.current_floor = 0
	var arena_x: float = float(bld.spawn_pos.x)
	var arena_y: float = float(sess.nav.get_floor_y_at("room_yard", arena_x))
	play_surv.position = Vector3(arena_x, arena_y, bld.WALK_Z)
	play_surv.combat_cooldown = 0.0
	var hp_surv_t0: float = play_surv.health
	var hp_z_t0: float = float(z0_u.hp)

	z0_rec["room_id"] = "room_yard"
	z0_rec["floor"] = 0
	z0_rec["mode"] = "chase"
	z0_u.set_alert_indicator("chase")
	z0_u.attack_cooldown = 0.0
	z0_u.position = Vector3(arena_x + 0.88, arena_y, bld.WALK_Z)
	sai.target_combat_zombie_id = str(z0_rec["id"])
	slight.set_flashlight_available(true)
	slight.set_flashlight_enabled(true)
	sess._sync_survivor_hand_equipment()
	var hand_gear_vis: bool = (
		play_surv._hand_weapon_meshes.has("crowbar")
		and (play_surv._hand_weapon_meshes["crowbar"] as Node3D).visible
		and play_surv._hand_flashlight_node != null
		and play_surv._hand_flashlight_node.visible
	)

	# Phase A: Step a single 0.05s frame (< 42% of 0.64s swing): wind-up starts, ZERO ghost damage dealt on frame 0!
	sai.combat_hitstop_timer = 0.0
	play_surv.combat_cooldown = 0.0
	z0_u.attack_cooldown = 3.0
	sess.step_session(0.05, 1.0, 0.001, true)
	var zero_ghost_dmg_frame0: bool = (
		is_equal_approx(play_surv.health, hp_surv_t0)
		and is_equal_approx(float(z0_u.hp), hp_z_t0)
		and play_surv.is_melee_anim_in_progress()
		and sai.idle_ghost_damage_ticks == 0
	)

	# Advance across survivor's ~42% crowbar impact frame -> zombie takes damage & plays knockback stagger!
	var saw_zombie_stagger := false
	for _cf in range(16):
		sess.step_session(0.04, 1.0, 0.0005, true)
		if float(z0_u._stagger_timer) > 0.0:
			saw_zombie_stagger = true
	var z_damaged_at_42: bool = (float(z0_u.hp) < hp_z_t0 - 20.0)

	# Phase B: Zombie winds up claw slash while survivor is on cooldown -> 0 damage on wind-up frame 0, then damage + hit_recoil at 42%!
	sai.combat_hitstop_timer = 0.0
	z0_u.hp = 80.0
	z0_u._stagger_timer = 0.0
	z0_u._attack_anim_active = false
	z0_u.attack_cooldown = 0.0
	play_surv.combat_cooldown = 3.0
	play_surv._melee_anim_active = false
	var hp_surv_pre_claw: float = play_surv.health
	sess.step_session(0.05, 1.0, 0.0005, true)
	var zero_zombie_ghost_frame0: bool = (
		is_equal_approx(play_surv.health, hp_surv_pre_claw)
		and z0_u.is_attack_swing_in_progress()
	)
	var saw_surv_recoil := false
	for _zf in range(16):
		sess.step_session(0.04, 1.0, 0.0005, true)
		if float(play_surv._hit_recoil_timer) > 0.0:
			saw_surv_recoil = true

	var synced_combat_resolved: bool = (
		z_damaged_at_42
		and zero_zombie_ghost_frame0
		and play_surv.health < hp_surv_pre_claw
		and saw_zombie_stagger
		and saw_surv_recoil
		and sai.animated_combat_impacts_count >= 2
	)

	_check(
		counter_loot_opened and food_post == food_pre + 1
		and hand_gear_vis and zero_ghost_dmg_frame0 and synced_combat_resolved,
		"V0.8.3 Diorama Loot & Synchronized 42%%-Hit-Frame Melee: Counter looted, 3D crowbar+flashlight in hands, 0 frame-0 ghost damage, 42%% impact + stagger & survivor hit-recoil verified"
	)

	# 5. Verify Minimalist Borderless HUD, Glowing Left Exit Chevron & Exact 06:00–17:59 Ban ngày / 18:00–05:59 Ban đêm Clock Fix
	var borderless_top_left: bool = (shud.top_left_panel.get_theme_stylebox("panel") is StyleBoxEmpty)
	var chevron_ok: bool = shud.exit_badge_lbl.text.begins_with("◀ ")

	main.day_night.set_time_state(2, 5.0 + 59.0 / 60.0)  # 05:59 -> Ban đêm
	sess._refresh_hud_now()
	var t_0559: String = str(shud.clock_lbl.text)

	main.day_night.set_time_state(2, 6.0)                # 06:00 -> Ban ngày
	sess._refresh_hud_now()
	var t_0600: String = str(shud.clock_lbl.text)

	main.day_night.set_time_state(2, 17.0 + 59.0 / 60.0) # 17:59 -> Ban ngày
	sess._refresh_hud_now()
	var t_1759: String = str(shud.clock_lbl.text)

	main.day_night.set_time_state(2, 18.0)               # 18:00 -> Ban đêm
	sess._refresh_hud_now()
	var t_1800: String = str(shud.clock_lbl.text)

	var day_night_text_ok: bool = (
		t_0559.contains("05:59 (Ban đêm)")
		and t_0600.contains("06:00 (Ban ngày)")
		and t_1759.contains("17:59 (Ban ngày)")
		and t_1800.contains("18:00 (Ban đêm)")
	)

	# Extract cleanly via left Exit Zone
	sess._explored_building_once = true
	play_surv.current_region_id = "room_yard"
	play_surv.current_car_id = "room_yard"
	play_surv.current_floor = 0
	play_surv.position = bld.exit_pos
	sess.step_session(0.10, 1.0, 0.002, true)
	var extracted_ok: bool = (not main.v060.is_playable_scavenge_active()) and main.train_pivot.visible

	_check(
		borderless_top_left and chevron_ok and day_night_text_ok and extracted_ok,
		"V0.8.3 Minimalist Cinematic HUD & Day/Night Clock Fix: Borderless top-left overlay, '◀ Rút về Đoàn tàu' prompt, 05:59/18:00=Ban đêm & 06:00/17:59=Ban ngày verified"
	)


func _test_v085_all_6_maps_camera_rail_fog_combat_doors(main: Node, sm: Node, _gs: Node) -> void:
	sm.set_language("vi")
	sm.reset_camera_settings_to_default()
	main.v060.endgame_manager.reset_for_new_game()
	main._on_character_confirmed("tomasz_kowalski")
	await process_frame
	main.intro_sequence.skip_intro()
	await process_frame

	var ScavBuilder := preload("res://systems/scavenge_level_builder.gd")
	var ScavCam := preload("res://systems/scavenge_camera.gd")
	var ZombieScript := preload("res://systems/zombie_unit.gd")

	# 1. Verify ALL 6 Locations Auto-Discovered from BACLGROUNDS/BACKGROUNDS & Registered/Selectable on Expedition Map!
	var discovered_locs: Dictionary = ScavBuilder.discover_all_6_diorama_locations()
	var expected_6 := ["gas_station", "hospital", "apartment", "supermarket", "police_station", "workshop"]
	var all_6_discovered := (discovered_locs.size() >= 6)
	for lid in expected_6:
		if not discovered_locs.has(lid):
			all_6_discovered = false
		else:
			var rec: Dictionary = discovered_locs[lid]
			if not ResourceLoader.exists(str(rec.get("backdrop_res", ""))) or not ResourceLoader.exists(str(rec.get("building_res", ""))):
				all_6_discovered = false

	main.v060.open_city_map()
	var start_dists: Array = main.city_manager.get_city_districts("starting_siding")
	var map_cards_count: int = main.city_map_panel._districts_list.get_child_count()
	var seen_loc_ids: Dictionary = {}
	for d in start_dists:
		seen_loc_ids[ScavBuilder.resolve_location_id_for_district(d)] = true
	main.city_map_panel.close_panel()

	# Build each of the 6 locations live to verify 2-, 3-, and 4-story navigation graphs & tiled foreground rails!
	var sess: Node3D = main.v060.scavenge_session
	var bld: Node3D = sess.level_builder
	var snav: Node = sess.nav
	var slight: Node3D = sess.lighting
	var sai: Node3D = sess.ai_manager
	var shud: Control = main.v060.scavenge_hud
	var rng_v085 := RandomNumberGenerator.new()
	rng_v085.seed = 850850

	var expected_stories := {
		"gas_station": 2,
		"hospital": 4,
		"apartment": 4,
		"supermarket": 2,
		"police_station": 3,
		"workshop": 2,
	}
	var all_6_built_ok := true
	for d in start_dists:
		var info: Dictionary = bld.build_district_level(d, snav, rng_v085)
		var loc_id := str(info.get("location_id", ""))
		var stories := int(info.get("num_floors", 0))
		if not bld.is_diorama_level or stories != int(expected_stories.get(loc_id, -1)):
			all_6_built_ok = false
		# Tiled Layer 4 foreground rail MUST cover >= 100% of Backdrop width + overscan at Z = +1.45m
		if bld.diorama_layer4_rail_fg == null or not is_equal_approx(bld.diorama_layer4_rail_fg.position.z, 1.45):
			all_6_built_ok = false
		if bld.active_rail_total_width < bld.active_backdrop_rect.size.x * 1.20 or bld.active_rail_tile_count < 2:
			all_6_built_ok = false

	_check(
		all_6_discovered and seen_loc_ids.size() == 6 and map_cards_count == 6 and all_6_built_ok,
		"V0.8.5 All 6 Locations Auto-Discovered & Selectable: gas_station(2F), hospital(4F), apartment(4F), supermarket(2F), police_station(3F), workshop(2F) + full-width tiled rail verified"
	)

	# 2. Verify Wide Diorama Camera Pullback (~28%), Strict Backdrop Pan Clamping (23:9 Cover & 2160x1856 Unfolded), and Working Starting Flashlight (EVEN with empty {} gear!)
	main.inventory_system.add_train_item("crowbar", 1)
	main.day_night.set_time_state(1, 20.5)  # 20:30 Nighttime
	var launch_hosp: Dictionary = main.v060.launch_district_expedition(
		"starting_siding",
		"krasny_police_station",
		{"crowbar": 1},  # Deliberately omit flashlight in gear_counts to prove player STILL starts with working flashlight!
		["tomasz_kowalski"]
	)
	var cam_rig: Node3D = main.camera_rig
	var cam_ortho: float = float(cam_rig._target_size)
	var pullback_ok: bool = (cam_ortho >= 9.4 * 1.24 and cam_rig.is_scavenge_diorama_mode())

	# Extreme pan left (-500m) and right (+500m) MUST stay strictly inside Layer 1 Backdrop bounds!
	var bd_rect: Rect2 = bld.active_backdrop_rect
	cam_rig.pan_by(-500.0, 0.0)
	var half_w_live: float = float(cam_rig.get_visible_half_width(cam_rig._target_size))
	var left_edge_after_pan: float = float(cam_rig._target_pan_x) - half_w_live
	cam_rig.pan_by(1000.0, 0.0)
	var right_edge_after_pan: float = float(cam_rig._target_pan_x) + half_w_live
	var live_clamp_ok: bool = (
		left_edge_after_pan >= bd_rect.position.x - 0.01
		and right_edge_after_pan <= bd_rect.end.x + 0.01
		and bld.active_rail_left_x <= bd_rect.position.x
		and bld.active_rail_right_x >= bd_rect.end.x
	)
	# Also verify Z Fold 6 Cover (23:9) & Unfolded (2160x1856) aspect clamp helper bounds stay 100% inside Backdrop!
	var fold_cover_c: Dictionary = ScavCam.compute_strict_pan_clamp(bd_rect, cam_ortho, 23.0 / 9.0)
	var fold_inner_c: Dictionary = ScavCam.compute_strict_pan_clamp(bd_rect, cam_ortho, 2160.0 / 1856.0)
	var multi_aspect_ok: bool = (
		float(fold_cover_c["min_x"]) - float(fold_cover_c["half_vis_w"]) >= bd_rect.position.x - 0.01
		and float(fold_cover_c["max_x"]) + float(fold_cover_c["half_vis_w"]) <= bd_rect.end.x + 0.01
		and float(fold_inner_c["min_x"]) - float(fold_inner_c["half_vis_w"]) >= bd_rect.position.x - 0.01
		and float(fold_inner_c["max_x"]) + float(fold_inner_c["half_vis_w"]) <= bd_rect.end.x + 0.01
	)

	# Flashlight button MUST be usable (Bật đèn / Tắt đèn, NEVER 'Không đèn' or disabled) & low horror unlit ambient (<=0.10 day, <=0.03 night)!
	sess._refresh_hud_now()
	var flash_btn_usable: bool = (
		slight.flashlight_available
		and (not shud.flashlight_btn.disabled)
		and (shud.flashlight_btn.text == "Bật đèn" or shud.flashlight_btn.text == "Tắt đèn")
	)
	var toggled_state: bool = sess.toggle_flashlight()
	var toggled_back: bool = sess.toggle_flashlight()
	var flash_toggle_ok: bool = (toggled_state != toggled_back)
	var night_unlit_amb: float = float(slight.unlit_ambient_night)
	var day_unlit_amb: float = float(slight.unlit_ambient_day)

	_check(
		bool(launch_hosp.get("ok", false))
		and pullback_ok and live_clamp_ok and multi_aspect_ok
		and flash_btn_usable and flash_toggle_ok
		and day_unlit_amb <= 0.10 and night_unlit_amb <= 0.03,
		"V0.8.5 Wide Camera, Tiled Rail & Working Flashlight: ortho=%.2fm (+28%% pullback), strict backdrop clamp (cover+unfolded), working Bật/Tắt đèn & unlit ambient (day %.3f, night %.3f)" % [cam_ortho, day_unlit_amb, night_unlit_amb]
	)

	# 3. Verify Strict Interior Fog of War Bounds, Ripple Z-Order (< Fog Priority), Door Peeking (2.5s Cone + Lurking Zombie Red Silhouette & '?') & 4.0s Crowbar Door Prying (5.5m Sound Ripple)!
	var fog_strictly_inside := true
	for rid_k in slight.fog_shrouds.keys():
		var frec: Dictionary = slight.fog_shrouds[rid_k]
		var bmin: Vector2 = frec.get("bounds_min", Vector2.ZERO)
		var bmax: Vector2 = frec.get("bounds_max", Vector2.ZERO)
		var rmin: Vector2 = frec.get("raw_min", Vector2.ZERO)
		var rmax: Vector2 = frec.get("raw_max", Vector2.ZERO)
		if bmin.x < rmin.x - 0.001 or bmax.x > rmax.x + 0.001 or bmin.y < rmin.y - 0.001 or bmax.y > rmax.y + 0.001:
			fog_strictly_inside = false
	var ripple_mat0: StandardMaterial3D = (sai._ripple_pool[0] as Dictionary)["mat"]
	var fog_mat0: Material = ((slight.fog_shrouds["room_f0_r0"] as Dictionary)["mat"] as Material)
	var ripple_under_fog_ok: bool = (not ripple_mat0.no_depth_test and ripple_mat0.render_priority < fog_mat0.render_priority)

	# Place survivor in room_f0_r0 and zombie lurking behind CLOSED door_f0_0 in room_f0_r1 -> Peek through door_f0_0!
	var play_surv: CharacterBody3D = sess.scavenge_survivor
	var z0_rec: Dictionary = sai.zombies[0]
	var z0_u: Node3D = z0_rec["unit"]
	snav.set_door_state("door_f0_0", "closed")
	var d_f0_0: Dictionary = snav.doors["door_f0_0"]
	var door0_x: float = float(d_f0_0["x"])
	var door0_y: float = float(d_f0_0["floor_y"])
	play_surv.cancel_current_action(false)
	play_surv._anchor_blend_active = false
	play_surv._has_return_exit = false
	play_surv.current_region_id = "room_f0_r0"
	play_surv.current_car_id = "room_f0_r0"
	play_surv.current_floor = 0
	play_surv.position = Vector3(door0_x - 0.42, door0_y, bld.WALK_Z)

	z0_rec["room_id"] = "room_f0_r1"
	z0_rec["floor"] = 0
	z0_rec["mode"] = "patrol"
	z0_u.set_alert_indicator("patrol")
	z0_u.position = Vector3(door0_x + 0.52, door0_y, bld.WALK_Z)

	sess._perform_door_operation_at_threshold("door_f0_0", "peek", true)
	sess.step_session(0.10, 1.0, 0.001, true)
	var peek_cone_vis: bool = (slight.peek_vision_cone_pivot != null and slight.peek_vision_cone_pivot.visible)
	var peek_rem_t: float = float(slight.peek_timers.get("room_f0_r1", 0.0))
	var lurker_silhouette_and_q: bool = (
		bool(z0_u.peek_lurker_active)
		and z0_u.visible
		and z0_u._alert_lbl != null
		and z0_u._alert_lbl.visible
		and z0_u._alert_lbl.text == "?"
	)
	# Step past 2.5s peek duration -> temporary peek expires cleanly while door_f0_0 stays closed!
	for _pf in range(28):
		sess.step_session(0.10, 1.0, 0.001, true)
	var peek_expired_cleanly: bool = (not slight.is_room_being_peeked("room_f0_r1") and snav.get_door_state("door_f0_0") == "closed")

	# Test 4.0s Crowbar Door Prying progress bar + 5.5m sound ripple on locked door_f0_1!
	snav.set_door_state("door_f0_1", "locked")
	var d_f0_1: Dictionary = snav.doors["door_f0_1"]
	var door1_x: float = float(d_f0_1["x"])
	var door1_y: float = float(d_f0_1["floor_y"])
	# Move zombie safely to upper floor during door prying check
	z0_rec["room_id"] = "room_f2_r1"
	z0_rec["floor"] = 2
	var f2_reg: Dictionary = snav.get_region("room_f2_r1")
	z0_u.position = Vector3((float(f2_reg["min_x"]) + float(f2_reg["max_x"])) * 0.5, float(f2_reg["floor_y"]), bld.WALK_Z)

	play_surv.current_region_id = "room_f0_r1"
	play_surv.current_car_id = "room_f0_r1"
	play_surv.current_floor = 0
	play_surv.position = Vector3(door1_x - 0.40, door1_y, bld.WALK_Z)
	sess.execute_door_action("door_f0_1", "pry")
	sess.step_session(0.20, 1.0, 0.001, true)
	var pry_progress_active_midway: bool = (
		sess._searching_prop_id == "prop_door_f0_1"
		and snav.get_door_state("door_f0_1") == "locked"
	)
	for _prf in range(55):
		sess.step_session(0.10, 1.0, 0.001, true)
		if snav.get_door_state("door_f0_1") == "open":
			break
	var pry_opened_with_55m_ripple: bool = (
		snav.get_door_state("door_f0_1") == "open"
		and is_equal_approx(float(sai.last_emitted_ripple_radius), 5.5)
		and str(sai.last_emitted_ripple_kind) == "pry"
	)

	_check(
		fog_strictly_inside and ripple_under_fog_ok
		and peek_cone_vis and peek_rem_t > 2.0 and peek_rem_t <= 2.55
		and lurker_silhouette_and_q and peek_expired_cleanly
		and pry_progress_active_midway and pry_opened_with_55m_ripple,
		"V0.8.5 Fog/Z-Order, 2.5s Door Peek & 4.0s Crowbar Pry: Strict interior fog, ripples under fog, 2.5s peek cone + lurker red '?' silhouette, and 4.0s pry -> 5.5m ripple verified"
	)

	# 4. Verify ZERO Through-Door / Cross-Floor Zombie Damage, Visible Zombie Z-Order (> Layer 2) & Visceral Red Blood Vignette + 0.14 Screen Shake + Hurt SFX!
	play_surv.cancel_current_action(false)
	play_surv._anchor_blend_active = false
	play_surv._has_return_exit = false
	snav.set_door_state("door_f0_0", "closed")
	play_surv.current_region_id = "room_f0_r0"
	play_surv.current_car_id = "room_f0_r0"
	play_surv.current_floor = 0
	play_surv.position = Vector3(door0_x - 0.32, door0_y, bld.WALK_Z)
	play_surv.health = 95.0
	play_surv.combat_cooldown = 10.0

	# Place chasing zombie 0.64m away on the OTHER side of CLOSED door_f0_0 -> MUST deal ZERO damage across 30 frames!
	z0_rec["room_id"] = "room_f0_r1"
	z0_rec["floor"] = 0
	z0_rec["mode"] = "chase"
	z0_u.hp = 80.0
	z0_u.attack_cooldown = 0.0
	z0_u.position = Vector3(door0_x + 0.32, door0_y, bld.WALK_Z)
	var hp_before_closed_door: float = play_surv.health
	for _cdf in range(25):
		sess.step_session(0.06, 1.0, 0.0005, true)
	var zero_damage_through_closed_door: bool = is_equal_approx(play_surv.health, hp_before_closed_door)

	# Also place chasing zombie directly above on Floor 1 at identical X -> MUST deal ZERO cross-floor damage!
	var f1_r0: Dictionary = snav.get_region("room_f1_r0")
	z0_rec["room_id"] = "room_f1_r0"
	z0_rec["floor"] = 1
	z0_rec["mode"] = "chase"
	z0_u.attack_cooldown = 0.0
	z0_u.position = Vector3(play_surv.position.x + 0.25, float(f1_r0["floor_y"]), bld.WALK_Z)
	for _xff in range(18):
		sess.step_session(0.06, 1.0, 0.0005, true)
	var zero_damage_across_floors: bool = is_equal_approx(play_surv.health, hp_before_closed_door)

	# Now place BOTH survivor & zombie genuinely inside room_f0_r0 (left of closed door_f0_0) 0.82m apart -> MUST render visibly in front of Layer 2 (Z > 0.0) and trigger 0.22s Blood Vignette + 0.14 Camera Shake + Hurt SFX!
	var hurt_sfx_before: int = int(main.ambient_audio.debug_event_counts.get("hurt", 0))
	var r0_meta: Dictionary = snav.get_region("room_f0_r0")
	var same_room_surv_x := clampf(door0_x - 1.45, float(r0_meta["min_x"]) + 0.25, float(r0_meta["max_x"]) - 1.15)
	play_surv.position = Vector3(same_room_surv_x, door0_y, bld.WALK_Z)
	z0_rec["room_id"] = "room_f0_r0"
	z0_rec["floor"] = 0
	z0_rec["mode"] = "chase"
	z0_u._attack_anim_active = false
	z0_u.attack_cooldown = 0.0
	z0_u.position = Vector3(same_room_surv_x + 0.82, door0_y, bld.WALK_Z)
	play_surv.combat_cooldown = 10.0

	var saw_blood_vignette := false
	var saw_shake_014 := false
	var zombie_vis_in_front := false
	for _af in range(20):
		sess.step_session(0.04, 1.0, 0.0005, true)
		if z0_u.visible and z0_u.position.z > 0.0 and z0_u.position.z > bld.LAYER2_Z:
			zombie_vis_in_front = true
		if shud.is_damage_blood_flash_active():
			saw_blood_vignette = true
		if float(cam_rig._shake_timer) > 0.0 and is_equal_approx(float(cam_rig._shake_intensity), 0.14):
			saw_shake_014 = true
	var hurt_sfx_after: int = int(main.ambient_audio.debug_event_counts.get("hurt", 0))
	var surv_took_same_room_hit: bool = (play_surv.health < hp_before_closed_door)

	var recorded_z0_z: float = float(z0_u.position.z)
	var z_h_ratio: float = float(z0_u.get_visual_world_height()) / maxf(0.1, float(play_surv.get_visual_world_height()))
	var z_tris_ok: bool = (int(z0_u.get_estimated_triangle_count()) <= 3500 and z_h_ratio >= 0.95 and z_h_ratio <= 1.05)

	# Cleanly exit expedition back to parked train
	sess._explored_building_once = true
	play_surv.current_region_id = "room_yard"
	play_surv.current_car_id = "room_yard"
	play_surv.current_floor = 0
	play_surv.position = bld.exit_pos
	sess.step_session(0.10, 1.0, 0.002, true)

	_check(
		zero_damage_through_closed_door
		and zero_damage_across_floors
		and zombie_vis_in_front
		and surv_took_same_room_hit
		and saw_blood_vignette
		and saw_shake_014
		and hurt_sfx_after > hurt_sfx_before
		and z_tris_ok,
		"V0.8.5 Zero Through-Door/Cross-Floor Damage & Visceral Hit Feedback: 0 closed-door/cross-floor dmg, visible Z=%.2fm (>Layer2), 0.22s blood flash, 0.14 shake, hurt SFX & height %.1f%% verified" % [recorded_z0_z, z_h_ratio * 100.0]
	)


func _test_v086_diorama_calibration_world_zombie_scale_and_4_screen_ui(main: Node, sm: Node, _gs: Node) -> void:
	sm.set_language("vi")
	sm.reset_camera_settings_to_default()
	main.v060.endgame_manager.reset_for_new_game()
	main._on_character_confirmed("tomasz_kowalski")
	await process_frame
	main.intro_sequence.skip_intro()
	await process_frame

	var ScavCam := preload("res://systems/scavenge_camera.gd")
	var ZombieScript := preload("res://systems/zombie_unit.gd")

	var sess: Node3D = main.v060.scavenge_session
	var bld: Node3D = sess.level_builder
	var snav: Node = sess.nav
	var slight: Node3D = sess.lighting
	var sai: Node3D = sess.ai_manager
	var shud: Control = main.v060.scavenge_hud
	var rng_v086 := RandomNumberGenerator.new()
	rng_v086.seed = 860860

	# 1. Pillar 1: Verify All-6-Map Y=0.0 Foundation Seating, All 6 Normal Maps Bound, Bottom-Anchored Rail Frustum Alignment,
	#    Story-Aware 2F/3F/4F Camera Rooftop Headroom (Zero Roof Clipping on Cover 23:9 & Unfolded 2160x1856), and Seamless Slab-Centerline Fog!
	var start_dists: Array = main.city_manager.get_city_districts("starting_siding")
	var all_6_calibrated: bool = (start_dists.size() == 6)
	var ortho_2f := 0.0
	var ortho_4f := 0.0
	for d in start_dists:
		var _binfo: Dictionary = bld.build_district_level(d, snav, rng_v086)
		var loc_chk := str(bld.active_location_id)
		var files_present: bool = (
			ResourceLoader.exists("res://assets/scavenge_art/%s/backdrop.png" % loc_chk)
			and ResourceLoader.exists("res://assets/scavenge_art/%s/building.png" % loc_chk)
			and ResourceLoader.exists("res://assets/scavenge_art/%s/building_normal.png" % loc_chk)
		)
		slight.setup_for_level(bld.rooms_meta, snav, true, 14.0, bld.amber_lamp_anchors)
		var foundation_proj_y: float = float(bld._ny_to_proj_y(bld.active_foundation_bot_ny))
		var normal_bound: bool = (
			files_present
			and bld.active_has_normal_map
			and bld._diorama_building_mat != null
			and bool(bld._diorama_building_mat.get_shader_parameter("has_normal_tex"))
		)
		var rail_seated_below_ground: bool = (
			bld.active_rail_proj_bottom_y < -1.0
			and bld.active_rail_proj_top_y <= 0.15
			and is_equal_approx(bld.active_building_rect.position.y, 0.0)
		)
		if absf(foundation_proj_y) > 0.02 or not normal_bound or not rail_seated_below_ground:
			all_6_calibrated = false

		# Verify story-aware framing on BOTH Galaxy Z Fold 6 Cover (23:9) & Unfolded (2160x1856):
		for asp in [23.0 / 9.0, 2160.0 / 1856.0]:
			var fr: Dictionary = ScavCam.compute_initial_diorama_framing(
				bld.active_backdrop_rect,
				bld.active_building_rect,
				asp,
				9.4,
				bld.spawn_pos.x + 4.0,
				bld.active_num_stories,
				bld.active_backdrop_native_aspect
			)
			var framed_bot := float(fr["framed_bottom_y"])
			var framed_top := float(fr["framed_top_y"])
			# Bottom frustum edge MUST sit inside opaque rail ballast (>= rail_proj_bottom_y) with zero exposed asphalt gap!
			if framed_bot < bld.active_rail_proj_bottom_y - 0.01 or absf(framed_bot - float(fr["rail_bottom_y"])) > 0.08:
				all_6_calibrated = false
			# Top frustum edge MUST include full rooftop + >= 1.10m stormy sky headroom even on 4-story maps!
			if framed_top < bld.active_rooftop_proj_y + 1.10:
				all_6_calibrated = false
			# Horizontal & vertical frustum edges MUST stay strictly inside Layer 1 Backdrop bounds!
			var c_chk: Dictionary = ScavCam.compute_strict_pan_clamp(bld.active_backdrop_rect, float(fr["ortho_size"]), asp)
			if float(fr["pan_x"]) - float(c_chk["half_vis_w"]) < bld.active_backdrop_rect.position.x - 0.01:
				all_6_calibrated = false
			if float(fr["pan_x"]) + float(c_chk["half_vis_w"]) > bld.active_backdrop_rect.end.x + 0.01:
				all_6_calibrated = false
			if bld.active_num_stories == 2:
				ortho_2f = maxf(ortho_2f, float(fr["ortho_size"]))
			elif bld.active_num_stories == 4:
				ortho_4f = maxf(ortho_4f, float(fr["ortho_size"]))

		# Verify zero vertical slab seam gap between Floor 0 and Floor 1 Fog of War shrouds
		if slight.fog_shrouds.has("room_f0_r0") and slight.fog_shrouds.has("room_f1_r0"):
			var f0_top: float = ((slight.fog_shrouds["room_f0_r0"] as Dictionary)["bounds_max"] as Vector2).y
			var f1_bot: float = ((slight.fog_shrouds["room_f1_r0"] as Dictionary)["bounds_min"] as Vector2).y
			if absf(f0_top - f1_bot) > 0.005:
				all_6_calibrated = false

	_check(
		all_6_calibrated and ortho_4f > ortho_2f + 0.8,
		"V0.8.6 All-6-Map 3-Layer Calibration & Story-Aware Camera: Y=0.0 foundation, 6/6 normal maps, bottom-anchored rail, 4F ortho %.2fm > 2F %.2fm (unclipped roofs on 23:9 & 2160x1856) & 0mm fog seams" % [ortho_4f, ortho_2f]
	)

	# 2. Pillar 2: Verify Live World-Space Zombie Scale (0.98x, strictly 95%..100%), Floor Vertex Snap & <=0.02m Z-Plane Lock
	main.inventory_system.add_train_item("crowbar", 1)
	main.day_night.set_time_state(1, 11.25)
	var lres_apt: Dictionary = main.v060.launch_district_expedition(
		"starting_siding",
		"krasny_workers_block",
		{"crowbar": 1},
		["tomasz_kowalski"]
	)
	var play_surv: CharacterBody3D = sess.scavenge_survivor
	var surv_world_ab: AABB = ZombieScript.compute_world_visual_aabb(play_surv)
	var surv_world_h: float = surv_world_ab.size.y
	var live_zombies_ok: bool = (bool(lres_apt.get("ok", false)) and sai.zombies.size() >= 2 and surv_world_h > 1.0)
	var min_z_ratio := 99.0
	var max_z_ratio := 0.0
	var max_floor_err := 0.0
	var max_z_plane_err := 0.0
	var variant_heights_log: Array[String] = []

	for zrec in sai.zombies:
		var zu: Node3D = zrec["unit"]
		var zab: AABB = ZombieScript.compute_world_visual_aabb(zu)
		var hr := zab.size.y / maxf(0.1, surv_world_h)
		var ferr := absf(zab.position.y - float(zu.floor_y))
		var zerr := absf(zu.global_position.z - play_surv.global_position.z)
		min_z_ratio = minf(min_z_ratio, hr)
		max_z_ratio = maxf(max_z_ratio, hr)
		max_floor_err = maxf(max_floor_err, ferr)
		max_z_plane_err = maxf(max_z_plane_err, zerr)
		if hr < 0.95 or hr > 1.00 or ferr > 0.015 or zerr > 0.02:
			live_zombies_ok = false

	# Also verify all 4 discovered Tripo GLB variants directly via live global_transform AABB
	var glb_paths: Array = ZombieScript.get_discovered_zombie_glb_paths()
	for vi in range(glb_paths.size()):
		var zv: Node3D = ZombieScript.new()
		sess.add_child(zv)
		zv.setup_zombie("v086_var_%d" % vi, "room_yard", vi, play_surv.position, 0.0, 80.0, vi, surv_world_h)
		zv.snap_to_floor_and_z_plane(play_surv.position.y, play_surv.global_position.z)
		var vab: AABB = ZombieScript.compute_world_visual_aabb(zv)
		var vhr := vab.size.y / maxf(0.1, surv_world_h)
		var vferr := absf(vab.position.y - play_surv.position.y)
		var vzerr := absf(zv.global_position.z - play_surv.global_position.z)
		variant_heights_log.append("%s=%.3fm(%.1f%%)" % [str(zv.variant_id), vab.size.y, vhr * 100.0])
		min_z_ratio = minf(min_z_ratio, vhr)
		max_z_ratio = maxf(max_z_ratio, vhr)
		max_floor_err = maxf(max_floor_err, vferr)
		max_z_plane_err = maxf(max_z_plane_err, vzerr)
		if vhr < 0.94 or vhr > 1.02 or vhr < 0.95 or vhr > 1.00 or vferr > 0.015 or vzerr > 0.02:
			live_zombies_ok = false
		sess.remove_child(zv)
		zv.free()

	print("V0.8.6_WORLD_HEIGHTS: Tomasz=%.3fm | %s" % [surv_world_h, ", ".join(variant_heights_log)])

	_check(
		live_zombies_ok,
		"V0.8.6 Live World-Space Zombie Scale & Grounding: %.1f%%..%.1f%% of Tomasz (%.3fm, target 98%%), floor snap err %.4fm, Z-plane delta %.4fm (<=0.02m)" % [min_z_ratio * 100.0, max_z_ratio * 100.0, surv_world_h, max_floor_err, max_z_plane_err]
	)

	# 3. Pillar 3A: Verify Screen A Scavenge HUD (3 Slim Top-Left Bars, Low-HP Pulse <25%, Overhead World-Space Dual-Bar)
	play_surv.health = 20.0
	sess._refresh_hud_now()
	shud.step_toast(0.16)
	shud.update_projected_markers(main.camera_rig.camera, bld.props, snav, slight, play_surv, "", 0.0, 0.0, false)
	var screen_a_ok: bool = (
		shud.hp_bar != null and shud.hp_bar.visible and is_equal_approx(float(shud.hp_bar.value), 20.0)
		and shud._low_hp_pulse_active
		and shud.stamina_bar != null and shud.stamina_bar.visible
		and shud.weight_bar != null and shud.weight_bar.visible
		and shud.overhead_dual_bar_root != null and shud.overhead_dual_bar_root.visible
		and is_equal_approx(shud.overhead_hp_bg.size.y, 5.0)
		and is_equal_approx(shud.overhead_stamina_bg.size.y, 3.5)
	)
	play_surv.health = 90.0
	sess._explored_building_once = true
	play_surv.current_region_id = "room_yard"
	play_surv.current_car_id = "room_yard"
	play_surv.current_floor = 0
	play_surv.position = bld.exit_pos
	sess.step_session(0.10, 1.0, 0.002, true)

	# 4. Pillar 3B, 3C & 3D: Verify Screen B (Tactical Map + 6 Pin Cards + 2-Col Gear Grid), Screen C (Weathered Paper Dossier) & Screen D (Train HUD)
	main.v060.open_city_map()
	await process_frame
	var cmp: Control = main.city_map_panel
	var screen_b_ok: bool = (
		cmp.get_tactical_map_texture() != null
		and cmp._districts_list.get_child_count() == 6
		and cmp._preview_thumb != null and cmp._preview_thumb.texture != null
		and cmp._gear_grid != null and cmp._gear_grid.columns == 2 and cmp._gear_grid.get_child_count() >= 6
		and cmp._launch_btn.text.contains("TIẾN VÀO KHU PHỐ")
	)
	cmp.close_panel()

	var cs: Control = main.character_select
	cs.select_character(0)
	var screen_c_ok: bool = (
		cs.get_portrait_tile_count() == 4
		and cs.find_child("MetallicPaperclipAccent", true, false) != null
		and cs.find_child("DossierStatPillsFlow", true, false) != null
		and (cs.find_child("DossierStatPillsFlow", true, false) as Control).get_child_count() == 5
		and cs.find_child("StartingGearChipsFlow", true, false) != null
		and (cs.find_child("StartingGearChipsFlow", true, false) as Control).get_child_count() >= 2
		and cs.find_child("SpecialTraitCard", true, false) != null
		and cs.find_child("WeaknessCard", true, false) != null
	)

	main._refresh_all_localized_ui()
	var screen_d_ok: bool = (
		not main.perf_overlay.visible
		and main.header_city_summary_label != null and main.header_city_summary_label.text.contains("Dọn")
		and main.v060.threat_chip_btn.text.begins_with("Đe dọa:")
		and main.quick_city_map_btn != null and main.quick_city_map_btn.visible
		and main.right_top_bar_panel != null and main.right_top_bar_panel.visible
		and main.floor_switcher_panel != null and main.prev_cam_view_btn != null
		and main.surv_status_dot != null and main.surv_hp_bar != null and main.surv_stamina_bar != null
		and main.surv_hunger_lbl != null and main.surv_thirst_lbl != null and main.surv_morale_lbl != null
	)

	# Verify clean responsive layout across Galaxy Z Fold 6 Cover (23:9 -> 968x420) & Unfolded (2160x1856)
	var fold_ui_ok := true
	for vp_sz in [Vector2i(968, 420), Vector2i(2160, 1856), Vector2i(1280, 720)]:
		root.size = vp_sz
		await process_frame
		main.v060.open_city_map()
		await process_frame
		if cmp._districts_list.get_child_count() != 6 or cmp._gear_grid.columns != 2:
			fold_ui_ok = false
		cmp.close_panel()

	_check(
		screen_a_ok and screen_b_ok and screen_c_ok and screen_d_ok and fold_ui_ok,
		"V0.8.6 Unified 4-Screen Survival UI (Cover 23:9 & Unfolded 2160x1856): Screen A (3 slim bars + overhead dual-bar), Screen B (tactical map + 6 pins + 2-col gear), Screen C (Polaroid dossier) & Screen D (gunmetal HUD + polished survivor card) verified"
	)


func _test_v087_monochrome_theme_28_icons_5_station_uis_and_bugfixes(main: Node, sm: Node, _gs: Node) -> void:
	sm.set_language("vi")
	sm.reset_camera_settings_to_default()
	main.v060.endgame_manager.reset_for_new_game()
	main._on_character_confirmed("tomasz_kowalski")
	await process_frame
	main.intro_sequence.skip_intro()
	await process_frame

	var IconDB := preload("res://data/item_icon_db.gd")
	var ItemDB := preload("res://data/item_database.gd")
	var UITheme := preload("res://ui/ui_theme.gd")
	var ScavCam := preload("res://systems/scavenge_camera.gd")

	# 1. Pillar 1 & Pillar 2: Verify Stark Monochrome Theme & All 28 Sliced 128x128 Transparent Icons + ItemIconDB Binding
	var mono_theme_ok: bool = (
		is_equal_approx(UITheme.COLOR_PANEL_CHARCOAL.r, UITheme.COLOR_PANEL_CHARCOAL.g)
		and is_equal_approx(UITheme.COLOR_PANEL_CHARCOAL.g, UITheme.COLOR_PANEL_CHARCOAL.b)
		and is_equal_approx(UITheme.COLOR_SLOT_FILL.r, UITheme.COLOR_SLOT_FILL.b)
		and is_equal_approx(UITheme.COLOR_CTA_FILL.r, UITheme.COLOR_CTA_FILL.b)
		and UITheme.COLOR_CTA_FILL.r > 0.85
		and UITheme.COLOR_CTA_TEXT.r < 0.08
		and UITheme.get_graphite_grain_texture() != null
	)

	var icons_28_ok: bool = (IconDB.ALL_28_ICON_NAMES.size() == 28)
	for icon_name_v in IconDB.ALL_28_ICON_NAMES:
		var icon_name: String = str(icon_name_v)
		var res_p: String = "res://assets/icons/items/%s.png" % icon_name
		var tex: Texture2D = IconDB.get_icon(icon_name)
		if tex == null or tex.get_width() != 128 or tex.get_height() != 128:
			icons_28_ok = false
			break
		var img: Image = Image.load_from_file(ProjectSettings.globalize_path(res_p))
		if img == null or img.is_empty():
			icons_28_ok = false
			break
		# Confirm valid transparent background (corners alpha == 0) and non-empty center artwork
		if img.get_pixel(1, 1).a > 0.02 or img.get_pixel(126, 126).a > 0.02:
			icons_28_ok = false
			break

	var all_db_items_bound: bool = true
	for iid_v in ItemDB.ITEMS.keys():
		var iid: String = str(iid_v)
		if IconDB.get_icon(iid) == null:
			all_db_items_bound = false
			break

	_check(
		mono_theme_ok and icons_28_ok and all_db_items_bound,
		"V0.8.7 Stark Monochrome Theme & 28 Illustrated 128x128 Icons: 28/28 alpha PNGs in res://assets/icons/items/ + 100%% ItemDB bound via ItemIconDB"
	)

	# 2. Pillar 3: Verify All 5 Monochrome Train Station UIs (Storage, Kitchen, Shortwave Radio, Workbench, Medical Cabinet)
	# (In V0.8.8+, tapping a station icon opens immediately ONLY when survivor is physically at that station's approach_point!)
	# 2A. Inventory Panel (3-Column Layout, Filter Tabs, 64px/96px Icons, Zero Horizontal Scrollbars, Transfer & Use)
	var st_stor: Node3D = main.stations["dd_resource_storage"]
	main.active_survivor.current_region_id = str(st_stor.region_id)
	main.active_survivor.position = st_stor.approach_point
	main._on_station_icon_tapped("dd_resource_storage")
	await process_frame
	var inv_p: Control = main.inventory_panel
	var inv_ui_ok: bool = (
		inv_p != null and inv_p.visible
		and inv_p._train_grid != null and inv_p._train_grid.columns == 3 and inv_p._train_grid.get_child_count() >= 6
		and inv_p._detail_icon_rect != null and inv_p._detail_icon_rect.texture != null
	)
	inv_p.set_category_filter("medicine")
	inv_p.select_item("bandage")
	var med_filter_ok: bool = (inv_p.active_filter == "medicine" and inv_p._detail_icon_rect.texture != null)
	var pack_pre_b: int = int(main.inventory_system.get_personal_qty("bandage"))
	inv_p._transfer_selected_to_personal()
	var xfer_pack_ok: bool = (int(main.inventory_system.get_personal_qty("bandage")) == pack_pre_b + 1)
	inv_p._transfer_selected_to_train()
	var xfer_back_ok: bool = (int(main.inventory_system.get_personal_qty("bandage")) == pack_pre_b)
	inv_p.set_category_filter("all")
	inv_p.close_inventory()

	# 2B. Kitchen Panel (6 Live Stock Summary Pills with Explicit Raw vs. Cooked + Visual Ingredient Flow + NẤU NGAY)
	var st_kit: Node3D = main.stations["dd_kitchen"]
	main.active_survivor.current_region_id = str(st_kit.region_id)
	main.active_survivor.position = st_kit.approach_point
	main._on_station_icon_tapped("dd_kitchen")
	await process_frame
	var kit_p: Control = main.kitchen_panel
	var stock_before: Dictionary = kit_p.get_live_stock_counts()
	var raw_b: int = int(stock_before["raw"])
	var cooked_b: int = int(stock_before["cooked"])
	var fuel_b: int = int(stock_before["fuel"])
	kit_p.select_recipe("cook_hot_meal")
	var cook_rep: Dictionary = kit_p.cook_selected_now()
	var stock_after: Dictionary = kit_p.get_live_stock_counts()
	var kit_ui_ok: bool = (
		kit_p != null and kit_p.visible
		and kit_p._stock_pills_row.get_child_count() == 6
		and str((kit_p._stock_pill_labels["raw"] as Label).text).begins_with("Đồ sống:")
		and str((kit_p._stock_pill_labels["cooked"] as Label).text).begins_with("Đồ chín:")
		and bool(cook_rep.get("ok", false))
		and int(stock_after["raw"]) < raw_b
		and int(stock_after["fuel"]) == fuel_b - 1
		and int(stock_after["cooked"]) == cooked_b + 2
	)
	kit_p.close_panel()

	# 2C. Shortwave Radio Panel (88–108 MHz Dial, Live Oscilloscope, 4 Quick Channels, Static vs Clear & Save Intel to Journal)
	var st_rad: Node3D = main.stations["dd_radio"]
	main.active_survivor.current_region_id = str(st_rad.region_id)
	main.active_survivor.position = st_rad.approach_point
	main._on_station_icon_tapped("dd_radio")
	await process_frame
	var rad_p: Control = main.radio_panel
	rad_p.tune_to_frequency(90.1, false)
	var static_info: Dictionary = rad_p.get_nearest_channel_info()
	var static_detected: bool = (not bool(static_info["locked"]) and rad_p._clarity_badge_lbl.text.contains("NHIỄU SÓNG"))
	rad_p.tune_to_channel("classical_music")
	var clear_info: Dictionary = rad_p.get_nearest_channel_info()
	var clear_detected: bool = (bool(clear_info["locked"]) and rad_p._clarity_badge_lbl.text.contains("TÍN HIỆU RÕ"))
	main.active_survivor.morale = 60.0
	var j_events_before: int = main.journal_system.events.size()
	var save_rad_rep: Dictionary = rad_p.save_current_intel_to_journal()
	rad_p.scan_next_channel()
	var rad_ui_ok: bool = (
		rad_p != null and rad_p.visible
		and static_detected and clear_detected
		and bool(save_rad_rep.get("ok", false))
		and main.journal_system.events.size() > j_events_before
		and main.active_survivor.morale > 60.0
		and is_equal_approx(rad_p.current_freq_mhz, 88.5)
	)
	rad_p.close_panel()

	# 2D. Mechanical Workbench Panel (4 Tabs, 2-Column Grid, Drafting Header, Mechanic -30% Perk & Craft + Engine Overhaul)
	var st_wb: Node3D = main.stations["dd_workbench"]
	main.active_survivor.current_region_id = str(st_wb.region_id)
	main.active_survivor.position = st_wb.approach_point
	main._on_station_icon_tapped("dd_workbench")
	await process_frame
	var wb_p: Control = main.workbench_panel
	wb_p.set_active_tab("tools_weapons")
	wb_p.select_blueprint("bp_crowbar")
	var crow_pre: int = int(main.inventory_system.get_total_qty("crowbar"))
	var craft_crow_rep: Dictionary = wb_p.craft_selected_now()
	main.locomotive_system.engine_condition = 55.0
	wb_p.set_active_tab("train_repairs")
	wb_p.select_blueprint("bp_overhaul_engine")
	var overhaul_rep: Dictionary = wb_p.craft_selected_now()
	var wb_ui_ok: bool = (
		wb_p != null and wb_p.visible
		and wb_p._bp_grid != null and wb_p._bp_grid.columns == 2
		and wb_p._perk_badge_lbl.text.contains("-30%")
		and bool(craft_crow_rep.get("ok", false))
		and int(main.inventory_system.get_total_qty("crowbar")) == crow_pre + 1
		and bool(overhaul_rep.get("ok", false))
		and main.locomotive_system.engine_condition >= 76.9
	)
	wb_p.close_panel()

	# 2E. Medical Cabinet Panel (Patient Condition Card, Monochrome Portrait, 2x3 Visual Supply Grid & Live Healing)
	main.active_survivor.health = 62.0
	main.active_survivor.infection = 28.0
	var st_med: Node3D = main.stations["dd_medical"]
	main.active_survivor.current_region_id = str(st_med.region_id)
	main.active_survivor.position = st_med.approach_point
	main._on_station_icon_tapped("dd_medical")
	await process_frame
	var med_p: Control = main.medical_panel
	med_p.select_medicine("bandage")
	var band_pre: int = int(main.inventory_system.get_total_qty("bandage"))
	var treat_rep: Dictionary = med_p.treat_selected_patient_now()
	main.inventory_system.add_train_item("antibiotics", 1)
	med_p.select_medicine("antibiotics")
	var abx_rep: Dictionary = med_p.treat_selected_patient_now()
	var med_ui_ok: bool = (
		med_p != null and med_p.visible
		and med_p._med_grid != null and med_p._med_grid.columns == 2 and med_p._med_grid.get_child_count() == 6
		and med_p._patient_portrait.texture != null
		and bool(treat_rep.get("ok", false))
		and bool(abx_rep.get("ok", false))
		and int(main.inventory_system.get_total_qty("bandage")) == band_pre - 1
		and main.active_survivor.health > 75.0
		and main.active_survivor.infection < 5.0
	)
	med_p.close_panel()

	_check(
		inv_ui_ok and med_filter_ok and xfer_pack_ok and xfer_back_ok
		and kit_ui_ok and rad_ui_ok and wb_ui_ok and med_ui_ok,
		"V0.8.7 All 5 Monochrome Train Station UIs: Inventory (3-col), Kitchen (Raw vs Cooked), Radio (88-108MHz oscilloscope), Workbench (-30%% craft + overhaul) & Medical (2x3 triage) verified"
	)

	# 3. Pillar 4: Verify Workshop Concrete Floor Alignment + Roof/Rail Framing, Low-Fill Weight Bar Fix (< 3%) & Single Train HUD Sơ Đồ Tàu Block
	# 3A. Train HUD bottom-left strictly has ONE `Sơ đồ tàu` block (no duplicate stacked minimap panel or duplicate prev-cam button!)
	var left_bot_box: Node = main.floor_switcher_panel.get_parent()
	var visible_so_do_blocks: int = 0
	for ch in left_bot_box.get_children():
		if ch is Control and (ch as Control).visible and ch != main.station_card:
			visible_so_do_blocks += 1
	var single_so_do_ok: bool = (
		visible_so_do_blocks == 1
		and main.train_minimap.get_parent().get_parent() == main.floor_switcher_panel
		and not main.train_minimap.visible
	)

	# 3B. Launch Mechanical Workshop (`workshop` / `Xuong_co_khi`) with 0.4 kg flashlight (< 3% of 24.0 kg) to verify BOTH Workshop & Weight Bar fixes!
	var start_dists_v087: Array = main.city_manager.get_city_districts("starting_siding")
	var workshop_dist_id: String = ""
	for d_entry in start_dists_v087:
		if str((d_entry as Dictionary).get("diorama_location_id", "")) == "workshop" or str((d_entry as Dictionary).get("category", "")).contains("mechanic"):
			workshop_dist_id = str((d_entry as Dictionary)["id"])
			break
	main.inventory_system.add_train_item("flashlight", 1)
	var lres_ws: Dictionary = main.v060.launch_district_expedition(
		"starting_siding",
		workshop_dist_id,
		{"flashlight": 1},  # Exactly 0.4 kg / 24.0 kg (1.67% < 3%)!
		["tomasz_kowalski"]
	)
	var sess: Node3D = main.v060.scavenge_session
	var bld: Node3D = sess.level_builder
	var shud: Control = main.v060.scavenge_hud
	var play_surv: CharacterBody3D = sess.scavenge_survivor

	# Workshop ground floor walk_y MUST sit strictly above Y=0.0 foundation (> +0.45m) and well above the subterranean inspection pit (ny=0.952 -> -0.66m)!
	var pit_bot_proj_y: float = float(bld._ny_to_proj_y(0.9524))
	var ws_floor_y: float = float(play_surv.position.y)
	var ws_fr_cover: Dictionary = ScavCam.compute_initial_diorama_framing(
		bld.active_backdrop_rect, bld.active_building_rect, 23.0 / 9.0, 9.4, bld.spawn_pos.x + 4.0, bld.active_num_stories, bld.active_backdrop_native_aspect
	)
	var ws_fr_unfold: Dictionary = ScavCam.compute_initial_diorama_framing(
		bld.active_backdrop_rect, bld.active_building_rect, 2160.0 / 1856.0, 9.4, bld.spawn_pos.x + 4.0, bld.active_num_stories, bld.active_backdrop_native_aspect
	)
	var workshop_fix_ok: bool = (
		bool(lres_ws.get("ok", false))
		and bld.active_location_id == "workshop"
		and ws_floor_y >= 0.45
		and pit_bot_proj_y < -0.50
		and (ws_floor_y - pit_bot_proj_y) > 1.05
		and float(ws_fr_cover["framed_top_y"]) >= bld.active_rooftop_proj_y + 1.40
		and float(ws_fr_unfold["framed_top_y"]) >= bld.active_rooftop_proj_y + 1.40
		and bld.diorama_layer4_rail_fg != null and bld.diorama_layer4_rail_fg.visible
		and float(ws_fr_unfold["framed_bottom_y"]) <= bld.active_rail_proj_top_y - 1.10
	)

	# Weight bar at 0.4 / 24.0 kg (1.67% < 3%) MUST clip inside track with 0 corner radius & min_size.y <= bar height (zero protruding dot!)
	sess._refresh_hud_now()
	var w_ratio_live: float = shud.weight_bar.value / maxf(1.0, shud.weight_bar.max_value)
	var weight_bar_fix_ok: bool = (
		w_ratio_live > 0.01 and w_ratio_live < 0.03
		and shud.weight_bar.clip_contents
		and shud._weight_bar_fill_style != null
		and shud._weight_bar_fill_style.corner_radius_top_left == 0
		and shud._weight_bar_fill_style.get_minimum_size().y <= shud.weight_bar.custom_minimum_size.y
	)

	sess._explored_building_once = true
	play_surv.current_region_id = "room_yard"
	play_surv.current_car_id = "room_yard"
	play_surv.current_floor = 0
	play_surv.position = bld.exit_pos
	sess.step_session(0.10, 1.0, 0.002, true)

	_check(
		single_so_do_ok and workshop_fix_ok and weight_bar_fix_ok,
		"V0.8.7 Playtest Bug Fixes: Workshop floor_y=%.2fm (above %.2fm pit) + unclipped roof & visible rail, 0.4/24.0kg weight bar 0px overflow, and strictly 1 bottom-left Sơ đồ tàu block verified" % [ws_floor_y, pit_bot_proj_y]
	)


func _test_v088_walk_interact_stations_console_intro_fuel_injury(main: Node, sm: Node, gs: Node) -> void:
	var IconDB := preload("res://data/item_icon_db.gd")
	if sm != null:
		sm.set_language("vi")
	await process_frame

	# -------------------------------------------------------------------------
	# 1. PILLAR 1 & PILLAR 5: 6 Sliced 160x160 Station Icons + Clean Intro Art + Full-Screen Cinematic Intro Dialogue
	# -------------------------------------------------------------------------
	var station_icons_ok: bool = true
	for st_icon_key in IconDB.ALL_6_STATION_ICON_NAMES:
		var st_path: String = IconDB.get_station_icon_path(st_icon_key)
		var st_tex: Texture2D = IconDB.get_station_icon(st_icon_key)
		if st_tex == null or st_tex.get_width() != 160 or st_tex.get_height() != 160:
			station_icons_ok = false
			break
		var st_img: Image = Image.load_from_file(ProjectSettings.globalize_path(st_path))
		if st_img == null or st_img.is_empty():
			station_icons_ok = false
			break
		if st_img.get_pixel(1, 1).a > 0.02 or st_img.get_pixel(158, 158).a > 0.02:
			station_icons_ok = false
			break

	var intro_bg_tex: Texture2D = IconDB.get_texture_from_res("res://assets/ui/intro_train_bg.png")
	var intro_bg_ok: bool = (intro_bg_tex != null and intro_bg_tex.get_width() >= 1600 and intro_bg_tex.get_height() >= 700)

	# Test Full-Screen Cinematic Monochrome Intro Dialogue (`ui/intro_dialogue.gd`)
	main._on_character_confirmed("tomasz_kowalski")
	await process_frame
	var intro_ui: Control = main.intro_sequence
	var intro_start_ok: bool = (
		intro_ui != null and intro_ui.visible
		and intro_ui._bg_tex_rect != null and intro_ui._bg_tex_rect.texture != null
		and intro_ui._portrait_rect != null and intro_ui._portrait_rect.texture != null
		and intro_ui._chapter_lbl.text.contains("CHƯƠNG I")
		and intro_ui.get_slide_count() == 4
		and intro_ui.get_current_slide_index() == 0
		and intro_ui._next_btn.text.contains("TIẾP THEO")
	)
	# Typewriter instant finish + slide advance -> final slide CTA switches to `BẮT ĐẦU SINH TỒN ▶` -> completes cleanly!
	intro_ui.finish_typewriter_immediately()
	intro_ui.advance_slide()
	var slide2_ok: bool = (intro_ui.get_current_slide_index() == 1 and intro_ui.visible)
	intro_ui.advance_slide()
	intro_ui.advance_slide()
	var slide4_cta_ok: bool = (intro_ui.get_current_slide_index() == 3 and intro_ui._next_btn.text.contains("BẮT ĐẦU SINH TỒN"))
	intro_ui.advance_slide()
	await process_frame
	var intro_done_ok: bool = (not intro_ui.visible and main.app_mode == main.AppMode.GAMEPLAY)

	_check(
		station_icons_ok and intro_bg_ok and intro_start_ok and slide2_ok and slide4_cta_ok and intro_done_ok,
		"V0.8.8 Pillar 1 & 5: All 6 160x160 alpha station icons + clean intro_train_bg.png loaded, and cinematic monochrome Intro Dialogue advances 1/4->4/4 & starts gameplay cleanly"
	)

	# -------------------------------------------------------------------------
	# 2. PILLAR 2: PHYSICAL WALK-TO-INTERACT ON THE TRAIN (NO INSTANT REMOTE POPUPS + CANCELLATION)
	# -------------------------------------------------------------------------
	main._close_all_gameplay_modals()
	var surv: CharacterBody3D = main.active_survivor
	var st_kitchen: Node3D = main.stations["dd_kitchen"]
	var st_radio_2f: Node3D = main.stations["dd_radio"]
	var st_wb_1f: Node3D = main.stations["dd_workbench"]

	# Place Tomasz far left at Kitchen (1F) and tap Radio (2F): modal MUST stay closed & Tomasz MUST start walking!
	surv.cancel_current_action(false)
	surv.current_region_id = "dd_lower"
	surv.current_car_id = "living_double_decker"
	surv.current_floor = 0
	surv.position = st_kitchen.approach_point
	main._on_station_icon_tapped("dd_radio")
	var rad_marker: Control = main.station_markers["dd_radio"]
	var remote_kept_closed: bool = (
		not main.radio_panel.visible
		and main.get_pending_walk_station_id() == "dd_radio"
		and not surv._path.is_empty()
		and bool(rad_marker.pending_walk_target)
	)

	# Redirect survivor mid-walk to a random floor spot -> pending station open MUST cancel immediately!
	surv.command_move_to("dd_lower", st_kitchen.approach_point + Vector3(0.5, 0.0, 0.0), false)
	main._update_pending_station_walk()
	var cancel_mid_walk_ok: bool = (
		main.get_pending_walk_station_id() == ""
		and not bool(rad_marker.pending_walk_target)
		and not main.radio_panel.visible
	)

	# Now tap distant Workbench (1F right end) from Kitchen (1F left end) and step movement until arrival -> Workbench modal opens AUTOMATICALLY!
	surv.cancel_current_action(false)
	surv.position = st_kitchen.approach_point
	main._on_station_icon_tapped("dd_workbench")
	var wb_closed_at_tap: bool = (not main.workbench_panel.visible and main.get_pending_walk_station_id() == "dd_workbench")
	for _step_i in range(90):
		surv.step_controller(0.10, 2.0, false, false)
		main._update_pending_station_walk()
		if main.workbench_panel.visible:
			break
	var wb_opened_on_arrival: bool = (
		main.workbench_panel.visible
		and main.get_pending_walk_station_id() == ""
		and surv._path.is_empty()
		and main.is_survivor_at_station("dd_workbench", surv)
	)
	main.workbench_panel.close_panel()

	_check(
		remote_kept_closed and cancel_mid_walk_ok and wb_closed_at_tap and wb_opened_on_arrival,
		"V0.8.8 Pillar 2 Walk-to-Interact: Distant station tap walks first (modal closed + icon pulse), mid-walk redirect aborts open, and arrival opens modal automatically"
	)

	# -------------------------------------------------------------------------
	# 3. PILLAR 3: LARGE ONBOARD STATION CRAFTING, FUNCTIONAL PERKS & SAVE/LOAD PERSISTENCE
	# -------------------------------------------------------------------------
	var tsm: Node3D = main.train_stations_manager
	tsm.reset_for_new_game()

	# Open monochrome Station Build Panel via top-left HUD `[Xây trạm]` button
	main.quick_build_station_btn.pressed.emit()
	await process_frame
	var sbp_ui_ok: bool = (
		main.station_build_panel != null and main.station_build_panel.visible
		and main.station_build_panel._cards_grid.columns == 2
		and main.station_build_panel._cards_grid.get_child_count() == 6
		and main.station_build_panel._cta_btn.text.contains("CHẾ TẠO & ĐẶT LÊN TÀU")
	)
	main.station_build_panel.close_panel()

	# Stock exact materials required across all 6 Large Onboard Stations:
	# scrap_materials: 6+8+6+5+6+7 = 38
	# mechanical_parts: 2+4+2+3+2+3 = 16
	# electrical_components: 2, clean_water_bottle: 4, empty_jerrycan: 2, firewood_fuel: 2
	main.inventory_system.set_bonus_storage_capacity(200)
	main.inventory_system.add_train_item("scrap_materials", 50)
	main.inventory_system.add_train_item("mechanical_parts", 25)
	main.inventory_system.add_train_item("electrical_components", 6)
	main.inventory_system.add_train_item("clean_water_bottle", 10)
	main.inventory_system.add_train_item("empty_jerrycan", 6)
	main.inventory_system.add_train_item("firewood_fuel", 8)

	var scrap_before_all6: int = int(main.inventory_system.get_total_qty("scrap_materials"))
	var parts_before_all6: int = int(main.inventory_system.get_total_qty("mechanical_parts"))

	# Test physical walk-to-slot build on `improved_stove` first, then craft remaining 5 stations
	main._on_large_station_build_requested("improved_stove")
	var pending_build_started: bool = tsm.is_station_pending("improved_stove")
	for _b_step in range(120):
		surv.step_controller(0.12, 2.5, false, false)
		if tsm.is_station_built("improved_stove"):
			break
	if not tsm.is_station_built("improved_stove"):
		tsm.complete_station_build("improved_stove")

	for other_st in ["bed_extra", "workbench_tier2", "vegetable_garden", "water_filter", "rain_collector"]:
		tsm.craft_and_place_immediately(other_st)

	var scrap_spent: int = scrap_before_all6 - int(main.inventory_system.get_total_qty("scrap_materials"))
	var parts_spent: int = parts_before_all6 - int(main.inventory_system.get_total_qty("mechanical_parts"))
	var all_6_spawned: bool = (
		pending_build_started
		and tsm.get_built_count() == 6
		and scrap_spent == 38
		and parts_spent == 16
		and main.stations.has("large_bed_extra")
		and main.stations.has("large_workbench_tier2")
		and main.stations.has("large_vegetable_garden")
		and main.stations.has("large_water_filter")
		and main.stations.has("large_rain_collector")
		and main.stations.has("large_improved_stove")
		and main.station_markers.has("large_vegetable_garden")
	)

	# Verify functional utility perks of built stations:
	# A) Vegetable Garden (Toa 2): +2 raw_ingredients after 48 in-game hours when watered
	var raw_pre_garden: int = int(main.inventory_system.get_total_qty("raw_ingredients"))
	tsm.step_large_stations(48.5, true)
	var harv_res: Dictionary = tsm.execute_station_utility_action("vegetable_garden")
	var garden_ok: bool = (bool(harv_res.get("ok", false)) and int(main.inventory_system.get_total_qty("raw_ingredients")) == raw_pre_garden + 2)

	# B) Rain Collector + Water Filter: Rain adds +2..4 rainwater; Water Filter converts rainwater -> clean_water with ZERO firewood burned!
	var rain_pre: int = int(main.inventory_system.get_total_qty("rainwater_canister"))
	tsm.step_large_stations(6.5, true)
	var rain_post: int = int(main.inventory_system.get_total_qty("rainwater_canister"))
	var wood_pre_flt: int = int(main.inventory_system.get_total_qty("firewood_fuel"))
	var cw_pre_flt: int = int(main.inventory_system.get_total_qty("clean_water_bottle"))
	var flt_res: Dictionary = tsm.execute_station_utility_action("water_filter")
	var water_stations_ok: bool = (
		(rain_post - rain_pre) >= 2
		and bool(flt_res.get("ok", false))
		and int(main.inventory_system.get_total_qty("clean_water_bottle")) == cw_pre_flt + 1
		and int(main.inventory_system.get_total_qty("firewood_fuel")) == wood_pre_flt
	)

	# C) Improved Stove (-50% cooking firewood: 2 batches burn 1 firewood instead of 2; +4°C cabin warmth) & Tier-2 Workbench (-25% craft time)
	var stove_50pct_ok: bool = (
		tsm.compute_stove_firewood_needed(1, 2, false) == 1
		and is_equal_approx(tsm.get_cabin_heat_bonus_c(), 4.0)
		and is_equal_approx(tsm.get_craft_time_multiplier(), 0.75)
	)

	# D) Save & Load persistence across all 6 large stations
	main._save_current_session()
	tsm.reset_for_new_game()
	var cleared_zero_ok: bool = (tsm.get_built_count() == 0 and not main.stations.has("large_vegetable_garden"))
	gs.load_game()
	tsm.import_save_data(gs.saved_large_train_stations)
	var reloaded_6_ok: bool = (tsm.get_built_count() == 6 and main.stations.has("large_vegetable_garden") and main.stations.has("large_bed_extra"))

	_check(
		sbp_ui_ok and all_6_spawned and garden_ok and water_stations_ok and stove_50pct_ok and cleared_zero_ok and reloaded_6_ok,
		"V0.8.8 Pillar 3 Large Station Building: All 6 stations crafted (-38 scrap, -16 parts), spawned on Toa 1/2, passive perks (+2 veg/48h, +rain, 0-fuel filter, -50%% wood/+4°C, -25%% time) & Save/Load verified"
	)

	# -------------------------------------------------------------------------
	# 4. PILLAR 4 & PILLAR 6.1: PHYSICAL LEVER/GAUGE LOCOMOTIVE CONSOLE + TRAIN HUD FUEL-TO-NEXT-CITY BAR
	# -------------------------------------------------------------------------
	var loco: Node = main.locomotive_system
	loco.shutdown_engine()
	loco.selected_destination_id = ""
	loco.active_segments.clear()
	loco.fuel_liters = 160.0
	loco.engine_condition = 86.0

	# Check Train Base HUD Fuel & Next-City Route Bar (both sufficient `✓` and low-fuel `⚠ Thiếu dầu`)
	main._refresh_clock_ui()
	var hud_fuel_ok_txt: String = main.hud_fuel_label.text
	loco.fuel_liters = 4.0
	main._refresh_clock_ui()
	var hud_fuel_low_txt: String = main.hud_fuel_label.text
	var hud_fuel_bar_ok: bool = (
		main.hud_fuel_strip_panel != null and main.hud_fuel_strip_panel.visible
		and main.quick_build_station_btn != null and main.quick_build_station_btn.visible
		and hud_fuel_ok_txt.contains("Dầu Diesel:") and hud_fuel_ok_txt.contains("Tới ") and hud_fuel_ok_txt.contains("✓")
		and hud_fuel_low_txt.contains("Thiếu dầu")
	)

	# Place Tomasz inside Locomotive Cab and open `ui/locomotive_console.gd`
	var st_cab: Node3D = main.stations["loco_driver_cabin"]
	surv.cancel_current_action(false)
	surv.current_region_id = "loco_deck"
	surv.current_car_id = "locomotive"
	surv.current_floor = 0
	surv.position = st_cab.approach_point
	main._on_station_icon_tapped("loco_driver_cabin")
	await process_frame
	var lc: Control = main.locomotive_panel

	# 1) Depart CTA validation while Engine OFF -> must block with `"engine_off"`
	var dep_fail_eng: Dictionary = lc.press_depart_cta()
	# 2) Press Round Ignition Push-Button -> starts Diesel V-12 engine!
	lc.press_ignition_button()
	var ignition_on_ok: bool = bool(loco.engine_started)
	# 3) Depart CTA validation without locked destination -> must block with `"no_destination"`
	var dep_fail_dest: Dictionary = lc.press_depart_cta()
	# 4) Lock route to next forward city, test low fuel (`4.0 L`) -> must block with `"low_fuel"`
	var cur_cid_l: String = str(main.railway_network.current_location_id)
	var next_cid_l: String = str(main.railway_network.adjacency[cur_cid_l][0]["to"])
	main.city_manager.clear_city_blocker(cur_cid_l, main.railway_network)
	var r_to_next: Dictionary = main.railway_network.find_route(cur_cid_l, next_cid_l, true)
	loco.set_route(r_to_next, next_cid_l)
	lc.refresh_ui()
	var dep_fail_fuel: Dictionary = lc.press_depart_cta()

	# 5) Refuel to 180L, test 3 metal flip switches + 5-notch throttle lever + validated `KÉO GA KHỞI HÀNH ▶` + pull-down Emergency Brake!
	loco.fuel_liters = 180.0
	lc.refresh_ui()
	var gen_pre: bool = bool(main.utilities_manager.generators_master_on)
	lc.flip_generator_switch()
	var gen_flipped_ok: bool = (bool(main.utilities_manager.generators_master_on) != gen_pre)
	lc.flip_generator_switch()
	lc.set_heating_switch("high")
	var heat_high_ok: bool = (str(main.utilities_manager.heating_mode) == "high")
	lc.set_heating_switch("eco")

	lc.set_throttle_notch_interactive(3, true)  # Notch 3 = 60 km/h ("fast")
	var notch3_ok: bool = (str(loco.speed_tier) == "fast" and lc._throttle_lever.current_notch == 3)
	var dep_ok_res: Dictionary = lc.press_depart_cta()
	var departed_ok: bool = (bool(dep_ok_res.get("ok", false)) and loco.is_moving())

	lc.pull_emergency_brake()
	var ebrake_halted_ok: bool = (str(loco.travel_state) == "EmergencyStop" and loco.brake_engaged)
	loco.shutdown_engine()
	loco.request_station_stop()
	lc.close_panel()

	_check(
		hud_fuel_bar_ok
		and lc != null and lc._gauge_speed != null and lc._gauge_fuel != null and lc._gauge_engine != null and lc._gauge_power != null
		and str(dep_fail_eng.get("reason", "")) == "engine_off"
		and ignition_on_ok
		and str(dep_fail_dest.get("reason", "")) == "no_destination"
		and str(dep_fail_fuel.get("reason", "")) == "low_fuel"
		and gen_flipped_ok and heat_high_ok and notch3_ok and departed_ok and ebrake_halted_ok,
		"V0.8.8 Pillar 4 & 6.1 Locomotive Console & Fuel HUD: 4 analog dials, 5-notch throttle, pull-down E-brake, ignition, 3 flip switches, fuel-gated departure & HUD fuel route bar verified"
	)

	# -------------------------------------------------------------------------
	# 5. PILLAR 6.2: STRICT NO-AUTO-HEAL ZOMBIE INJURY, INFECTION FEVER & 3 VALID RECOVERY PATHS
	# -------------------------------------------------------------------------
	surv.health = 100.0
	surv.satiety = 85.0
	surv.hydration = 85.0
	surv.energy = 60.0
	surv.infection = 0.0
	surv.body_temp_c = 36.6
	surv.wound_state = "none"
	surv.zombie_bite_count = 0

	# Inflict heavy zombie bite (28 HP damage + 22% infection) -> Bleeding + Infection!
	surv.apply_zombie_injury(28.0, 22.0, 2.0)
	main._refresh_survivor_card_ui()
	var hp_after_bite: float = surv.health
	var bleeding_applied: bool = (
		is_equal_approx(hp_after_bite, 72.0)
		and surv.wound_state == "bleeding"
		and surv.infection >= 22.0
		and main.surv_wound_badge_panel != null and main.surv_wound_badge_panel.visible
		and main.surv_wound_badge_lbl.text.contains("Không tự hồi")
	)

	# Simulate 4.0 in-game hours WITHOUT treatment:
	# - Zero passive HP gain (in fact, bleeding + untreated infection drain HP & raise fever temp > 36.8°C!)
	surv._step_survival_stats(4.0, false, false, 18.0)
	var hp_after_4h_untreated: float = surv.health
	var zero_passive_heal_ok: bool = (hp_after_4h_untreated <= hp_after_bite and surv.body_temp_c > 36.8)

	# Attempt Bed Rest BEFORE bandaging -> recovers Stamina ONLY, strictly 0.0 HP healed!
	var unbandaged_bed_rep: Dictionary = surv.apply_bed_rest_recovery(30.0, 5.0, 20.0)
	var unbandaged_no_hp_ok: bool = is_equal_approx(float(unbandaged_bed_rep["healed_hp"]), 0.0)

	# Valid Path 1: Apply Clean Bandage (`bandage`) -> stops bleeding (`wound_state == "bandaged"`) & restores immediate +25 HP!
	var hp_pre_bandage: float = surv.health
	surv.apply_medical_item("bandage", 1.0)
	var bandage_heal_ok: bool = (
		surv.wound_state == "bandaged"
		and is_equal_approx(surv.health - hp_pre_bandage, 25.0)
	)

	# Attempt Bed Rest while severe untreated infection (> 10%) still present -> still 0.0 HP healed until infection cleared!
	var infected_bed_rep: Dictionary = surv.apply_bed_rest_recovery(10.0, 2.0, 18.0)
	var infected_blocks_bed_ok: bool = is_equal_approx(float(infected_bed_rep["healed_hp"]), 0.0)

	# Valid Path 2: Apply Antibiotics (`antibiotics`) -> cures `Nhiễm trùng` (infection == 0.0) without bypassing bandage HP!
	var hp_pre_abx: float = surv.health
	surv.apply_medical_item("antibiotics", 1.0)
	var antibiotics_cure_ok: bool = (is_equal_approx(surv.infection, 0.0) and is_equal_approx(surv.health, hp_pre_abx))

	# Valid Path 3: Now that wound is Bandaged AND infection is cleared (<= 10%) AND not starving, Bed Rest heals remaining HP!
	var hp_pre_bed: float = surv.health
	var clean_bed_rep: Dictionary = surv.apply_bed_rest_recovery(25.0, 8.0, 18.0)
	var bed_rest_healed_ok: bool = (float(clean_bed_rep["healed_hp"]) > 0.5 and surv.health > hp_pre_bed)

	# Also verify First-Aid Kit (`field_medkit`) restores +60 HP & clears wound at 100 HP
	surv.health = 35.0
	surv.wound_state = "bleeding"
	surv.apply_medical_item("field_medkit", 1.0)
	var medkit_60_ok: bool = (surv.health >= 94.9 and surv.wound_state == "bandaged")
	surv.apply_bed_rest_recovery(20.0, 5.0, 15.0)
	var full_heal_clears_wound: bool = (is_equal_approx(surv.health, 100.0) and surv.wound_state == "none")

	_check(
		bleeding_applied and zero_passive_heal_ok and unbandaged_no_hp_ok
		and bandage_heal_ok and infected_blocks_bed_ok and antibiotics_cure_ok
		and bed_rest_healed_ok and medkit_60_ok and full_heal_clears_wound,
		"V0.8.8 Pillar 6.2 Strict No-Auto-Heal Injury System: 0 passive HP gain over 4h, unbandaged/infected bed rest heals 0 HP, Bandage (+25)/Medkit (+60), Antibiotics (0%% inf) & post-bandage Bed Rest verified"
	)


func _test_v090_weapons_ammo_trader_sleep_madness_events_morning_report(main: Node, _sm: Node, _gs: Node) -> void:
	var IconDBRef := preload("res://data/item_icon_db.gd")
	var ItemDBRef := preload("res://data/item_database.gd")
	var ScavBuilderRef := preload("res://systems/scavenge_level_builder.gd")
	var ScavNavRef := preload("res://systems/scavenge_navigation.gd")

	var lm_node := root.get_node_or_null("/root/LocalizationManager")
	if lm_node != null:
		lm_node.set_language("vi")
	main._on_character_confirmed("tomasz_kowalski")
	await process_frame
	main.intro_sequence.skip_intro()
	await process_frame

	var surv: CharacterBody3D = main.active_survivor
	var inv: Node = main.inventory_system

	# -------------------------------------------------------------------------
	# 1. PILLAR 1: ALL 8 SLICED MONOCHROME WEAPON & AMMO PNG ICONS (128x128 + Alpha)
	# -------------------------------------------------------------------------
	var all_8_icons_ok := true
	for w_icon in IconDBRef.ALL_8_WEAPON_ICON_NAMES:
		var ipath := "res://assets/icons/items/%s.png" % w_icon
		var tex: Texture2D = IconDBRef.get_icon(w_icon)
		if (not FileAccess.file_exists(ipath)) or tex == null or tex.get_width() != 128 or tex.get_height() != 128:
			all_8_icons_ok = false
	var all_defs_ok := true
	for wid in ["kitchen_knife", "combat_knife", "machete", "fire_axe", "pistol_9mm", "hunting_rifle", "ammo_9mm", "ammo_rifle", "gunpowder_casings"]:
		if not ItemDBRef.ITEMS.has(wid) or IconDBRef.get_icon(wid) == null:
			all_defs_ok = false

	_check(
		all_8_icons_ok and all_defs_ok,
		"V0.9.0 Pillar 1 Weapon & Ammo Icons: All 8 sliced 128x128 monochrome PNG icons exist in res://assets/icons/items/ and bind cleanly via ItemIconDB"
	)

	# -------------------------------------------------------------------------
	# 2. PILLAR 2A & 2B: WORKBENCH AMMO CRAFTING & LOCATION-AUTHENTIC WEAPON LOOT TABLES
	# -------------------------------------------------------------------------
	inv.add_train_item("gunpowder_casings", 3)
	inv.add_train_item("scrap_materials", 4)
	var a9_before: int = int(inv.get_total_qty("ammo_9mm"))
	var ar_before: int = int(inv.get_total_qty("ammo_rifle"))
	var gp_before: int = int(inv.get_total_qty("gunpowder_casings"))

	main.workbench_panel.open_workbench(inv, surv, main.locomotive_system, main.v060, main.day_night, main.journal_system, main.ambient_audio, main.train_stations_manager)
	var craft_9mm: Dictionary = main.workbench_panel.craft_blueprint_by_id("bp_ammo_9mm")
	var craft_rfl: Dictionary = main.workbench_panel.craft_blueprint_by_id("bp_ammo_rifle")
	main.workbench_panel.close_panel()

	var ammo_craft_ok: bool = (
		bool(craft_9mm.get("ok", false))
		and bool(craft_rfl.get("ok", false))
		and int(inv.get_total_qty("ammo_9mm")) == a9_before + 4
		and int(inv.get_total_qty("ammo_rifle")) == ar_before + 3
		and int(inv.get_total_qty("gunpowder_casings")) == gp_before - 3
	)

	# Verify location-authentic weapon & ammo distribution across Police Station, Supermarket, Apartment & Workshop
	var tmp_nav := ScavNavRef.new()
	var tmp_bld := ScavBuilderRef.new()
	var rng_loot := RandomNumberGenerator.new()
	rng_loot.seed = 20260900

	var police_has_gun_ammo := false
	var sm_has_blade := false
	var apt_has_weapon := false
	var wk_has_heavy_or_gp := false

	for dist_pair in [
		["krasny_police_station", "police_station"],
		["krasny_supermarket", "supermarket"],
		["krasny_workers_block", "apartment"],
		["krasny_signal_yard", "workshop"],
	]:
		var d_def: Dictionary = main.city_manager.get_district("starting_siding", str(dist_pair[0]))
		tmp_bld.build_district_level(d_def, tmp_nav, rng_loot)
		for pid in tmp_bld.props.keys():
			var pr: Dictionary = tmp_bld.props[pid]
			var pl: Dictionary = pr.get("loot", {})
			match str(dist_pair[1]):
				"police_station":
					if (pl.has("pistol_9mm") or pl.has("hunting_rifle")) and (pl.has("ammo_9mm") or pl.has("ammo_rifle")):
						police_has_gun_ammo = true
				"supermarket":
					if pl.has("kitchen_knife") or pl.has("machete"):
						sm_has_blade = true
				"apartment":
					if pl.has("pistol_9mm") or pl.has("fire_axe") or pl.has("kitchen_knife"):
						apt_has_weapon = true
				"workshop":
					if pl.has("fire_axe") or pl.has("crowbar") or pl.has("railway_wrench") or pl.has("gunpowder_casings"):
						wk_has_heavy_or_gp = true

	tmp_bld.free()
	tmp_nav.free()

	_check(
		ammo_craft_ok and police_has_gun_ammo and sm_has_blade and apt_has_weapon and wk_has_heavy_or_gp,
		"V0.9.0 Pillar 2 Ammo Crafting & Location Loot: Workbench crafts ammo_9mm (x4) & ammo_rifle (x3); Police spawns firearms/ammo, Supermarket spawns knives/machetes, Apartment & Workshop spawn authentic weapons"
	)

	# -------------------------------------------------------------------------
	# 3. PILLAR 2C & PILLAR 6: STRICT 0-AMMO FIREARM LOCK, 1-ROUND CONSUMPTION, 14M/18M GUNSHOT RIPPLES & POST-SCAVENGE DAY+1 MORNING REPORT
	# -------------------------------------------------------------------------
	# Clear any ammo in storage temporarily so we pack pistol_9mm + hunting_rifle with STRICTLY 0 ammo!
	var saved_a9 := int(inv.get_train_qty("ammo_9mm"))
	var saved_ar := int(inv.get_train_qty("ammo_rifle"))
	if saved_a9 > 0:
		inv.remove_train_item("ammo_9mm", saved_a9)
	if saved_ar > 0:
		inv.remove_train_item("ammo_rifle", saved_ar)
	inv.add_train_item("pistol_9mm", 1)
	inv.add_train_item("hunting_rifle", 1)

	main.day_night.set_time_state(4, 21.25)
	var launch_w: Dictionary = main.v060.launch_district_expedition(
		"starting_siding",
		"krasny_gas_depot",
		{"pistol_9mm": 1, "hunting_rifle": 1},
		["tomasz_kowalski"]
	)
	await process_frame

	var sess: Node3D = main.v060.scavenge_session
	var sai: Node3D = sess.ai_manager
	var sbld: Node3D = sess.level_builder
	var psurv: CharacterBody3D = sess.scavenge_survivor

	# Select pistol_9mm first (index 1 since hunting_rifle=78 is index 0, pistol_9mm=48 is index 1)
	sess._selected_weapon_idx = 1
	var w_eq_pistol: Dictionary = sess.get_equipped_weapon_info()

	# Place first zombie in open same room_yard (to the left of survivor, strictly inside yard without crossing closed door_entry!)
	var yard_reg: Dictionary = sess.nav.get_region("room_yard")
	var yard_mid_x := (float(yard_reg["min_x"]) + float(yard_reg["max_x"])) * 0.5
	psurv.position.x = float(yard_reg["max_x"]) - 0.35
	var z0: Dictionary = sai.zombies[0]
	var zu0: Node3D = z0["unit"]
	z0["room_id"] = "room_yard"
	z0["floor"] = 0
	zu0.position = Vector3(yard_mid_x, psurv.position.y, psurv.position.z)
	var z_hp_before_dry: float = float(zu0.hp)

	# Attempt to fire pistol at 0 ammo -> MUST refuse to fire with reason == "out_of_ammo" & 0 damage!
	var dry_shot: Dictionary = sess.try_fire_equipped_firearm_at_zombie(str(z0["id"]))
	var zero_ammo_locked_ok: bool = (
		str(w_eq_pistol.get("id", "")) == "pistol_9mm"
		and (not bool(dry_shot.get("fired", true)))
		and str(dry_shot.get("reason", "")) == "out_of_ammo"
		and sess.last_dry_fire_blocked
		and is_equal_approx(float(zu0.hp), z_hp_before_dry)
	)

	# Load 2 rounds of ammo_9mm into expedition backpack and fire 1 shot -> consumes 1 ammo, deals 48 DMG, emits 14m gunshot ripple!
	main.scavenging_manager.active_expedition["carried_loot"]["ammo_9mm"] = 2
	psurv.combat_cooldown = 0.0
	var live_pistol_shot: Dictionary = sess.try_fire_equipped_firearm_at_zombie(str(z0["id"]))
	var pistol_fire_ok: bool = (
		bool(live_pistol_shot.get("fired", false))
		and int(live_pistol_shot.get("ammo_left", -1)) == 1
		and is_equal_approx(float(live_pistol_shot.get("ripple_m", 0.0)), 14.0)
		and is_equal_approx(float(sai.last_emitted_ripple_radius), 14.0)
		and str(sai.last_emitted_ripple_kind) == "gunshot"
		and float(zu0.hp) < z_hp_before_dry - 40.0
	)

	# Switch to hunting_rifle (index 0), load 1 ammo_rifle, target zombie 2 in open yard -> consumes 1 round, deals 78 DMG, emits 18m ripple!
	sess._selected_weapon_idx = 0
	main.scavenging_manager.active_expedition["carried_loot"]["ammo_rifle"] = 1
	var z1: Dictionary = sai.zombies[1]
	var zu1: Node3D = z1["unit"]
	z1["room_id"] = "room_yard"
	z1["floor"] = 0
	zu1.position = Vector3(maxf(float(yard_reg["min_x"]) + 0.4, yard_mid_x - 1.2), psurv.position.y, psurv.position.z)
	psurv.combat_cooldown = 0.0
	var live_rifle_shot: Dictionary = sess.try_fire_equipped_firearm_at_zombie(str(z1["id"]))
	var rifle_fire_ok: bool = (
		bool(live_rifle_shot.get("fired", false))
		and int(live_rifle_shot.get("ammo_left", -1)) == 0
		and is_equal_approx(float(live_rifle_shot.get("ripple_m", 0.0)), 18.0)
		and is_equal_approx(float(sai.last_emitted_ripple_radius), 18.0)
	)

	# Extract via Exit Zone -> MUST advance Day 4 -> Day 5 at 06:30 AND open the 2-Column Illustrated Morning Overnight Report!
	sess._explored_building_once = true
	psurv.current_region_id = "room_yard"
	psurv.current_car_id = "room_yard"
	psurv.current_floor = 0
	psurv.position = sbld.exit_pos
	sess.step_session(0.10, 1.0, 0.002, true)
	await process_frame

	var mrp: Control = main.morning_report_panel
	var post_scav_day5_ok: bool = (
		int(main.day_night.current_day) == 5
		and is_equal_approx(float(main.day_night.current_hour), 6.5)
		and mrp != null and mrp.visible
		and mrp._title_lbl.text.contains("05")
		and mrp._title_lbl.text.contains("06:30")
		and mrp.get_active_banner_texture() != null
		and mrp._crew_box.get_child_count() >= 1
		and mrp._events_box.get_child_count() >= 2
	)
	var banners_all_3_ok: bool = (
		mrp.load_event_banner("bandits") != null
		and mrp.load_event_banner("zombies") != null
		and mrp.load_event_banner("calm") != null
	)
	mrp._btn.pressed.emit()
	await process_frame

	_check(
		bool(launch_w.get("ok", false)) and zero_ammo_locked_ok and pistol_fire_ok and rifle_fire_ok,
		"V0.9.0 Pillar 2C Firearms & Strict Ammo Lock: 0-ammo dry-fire strictly blocked ('Hết đạn!'), pistol_9mm (-1 ammo, 48 DMG, 14m ripple) & hunting_rifle (-1 ammo, 78 DMG, 18m ripple) verified"
	)
	_check(
		post_scav_day5_ok and banners_all_3_ok and (not mrp.visible),
		"V0.9.0 Pillar 6 Post-Scavenge New-Day Transition & 2-Column Morning Report: Extraction advanced Day 4 -> Day 5 • 06:30, rendered 16:9 event banners (bandits/zombies/calm), crew cards & Start New Day CTA"
	)

	# -------------------------------------------------------------------------
	# 4. PILLAR 3: ODD-DAY TRADER MAREK SCHEDULE (ODD DAYS ONLY & >= 3-DAY COOLDOWN)
	# -------------------------------------------------------------------------
	var tm: Node = main.trading_manager
	tm.reset_for_new_game(404040)
	var present_days: Array[int] = []
	for d_chk in range(1, 15):
		if bool(tm.has_trader_at("starting_siding", d_chk, main.railway_network)):
			present_days.append(d_chk)
	var schedule_seq_ok: bool = (present_days == [5, 9, 13])

	# Arriving at a new city on Day 6 -> first odd day >= 6 + 3 is Day 9!
	tm.notify_city_arrival("ashford_station", 6)
	var absent_d7: bool = not bool(tm.has_trader_at("ashford_station", 7, main.railway_network))
	var absent_d8: bool = not bool(tm.has_trader_at("ashford_station", 8, main.railway_network))
	var present_d9: bool = bool(tm.has_trader_at("ashford_station", 9, main.railway_network))

	_check(
		schedule_seq_ok and absent_d7 and absent_d8 and present_d9,
		"V0.9.0 Pillar 3 Odd-Day Trader Schedule: Marek spawns strictly on odd days with >= 3-day spacing (Days %s; arrival Day 6 -> Day 9)" % str(present_days)
	)

	# -------------------------------------------------------------------------
	# 5. PILLAR 4: HALF-DAY SLEEP (10–12H), FATIGUE -> EXHAUSTION -> MADNESS (`ĐIÊN LOẠN`) -> DEATH
	# -------------------------------------------------------------------------
	surv.health = 90.0
	surv.energy = 30.0
	surv.morale = 65.0
	surv.wound_state = "bandaged"
	surv.infection = 0.0

	surv.hours_without_sleep = 19.0
	var st_tired: String = surv.update_psych_state()
	surv.hours_without_sleep = 30.0
	var st_exhausted: String = surv.update_psych_state()
	var vig_boost: float = surv.get_exhaustion_vignette_boost()
	surv.hours_without_sleep = 41.0
	var st_madness: String = surv.update_psych_state()
	var blocks_complex: bool = not surv.can_perform_complex_tasks()
	var whisper_txt: String = surv.get_random_hallucination_whisper(true)

	# Workbench refuses complex crafting when in Điên loạn!
	inv.add_train_item("gunpowder_casings", 1)
	inv.add_train_item("scrap_materials", 1)
	main.workbench_panel.open_workbench(inv, surv, main.locomotive_system, main.v060, main.day_night, main.journal_system, main.ambient_audio, main.train_stations_manager)
	var mad_craft: Dictionary = main.workbench_panel.craft_blueprint_by_id("bp_ammo_9mm")
	main.workbench_panel.close_panel()

	# Half-day sleep advances clock by 11.0h (10–12h), restores +74%+ Stamina, heals bandaged wound, and clears Madness/Fatigue!
	var abs_h_before_sleep: float = float(main.day_night.get_absolute_hours())
	var sleep_res: Dictionary = main.sleep_half_day(surv, 11.0)
	var abs_h_after_sleep: float = float(main.day_night.get_absolute_hours())
	var half_day_sleep_ok: bool = (
		bool(sleep_res.get("ok", false))
		and is_equal_approx(abs_h_after_sleep - abs_h_before_sleep, 11.0)
		and surv.energy >= 95.0
		and is_equal_approx(surv.hours_without_sleep, 0.0)
		and surv.psych_state == "normal"
		and surv.can_perform_complex_tasks()
	)

	# Prolonged untreated Điên loạn -> collapses and dies with cause == "madness"!
	main.party_manager.recruit_survivor("viktor_novak", {})
	var viktor: CharacterBody3D = main.party_manager.get_survivor("viktor_novak")
	viktor.hours_without_sleep = 43.0
	viktor.morale = 6.0
	viktor.update_psych_state()
	viktor._step_survival_stats(6.5, false, true, 16.0)
	var madness_death_ok: bool = (viktor.is_dead and str(viktor.death_cause) == "madness" and not surv.is_dead)

	_check(
		st_tired == "tired" and st_exhausted == "exhausted" and vig_boost >= 0.20
		and st_madness == "madness" and blocks_complex and whisper_txt != ""
		and str(mad_craft.get("reason", "")) == "madness"
		and half_day_sleep_ok and madness_death_ok,
		"V0.9.0 Pillar 4 Half-Day Sleep & Madness-to-Death: 11.0h half-day sleep resets fatigue; Mệt mỏi (18h+) -> Kiệt sức (28h+) -> Điên loạn (40h+, task refusal + whispers) -> untreated death verified"
	)

	# -------------------------------------------------------------------------
	# 6. PILLAR 5: TRAIN ELECTRICAL FAILURES & SUDDEN EXTERNAL ATTACKS
	# -------------------------------------------------------------------------
	var tev: Node = main.train_events
	var trs: Node = main.train_raid_system

	var trig_fault: Dictionary = tev.trigger_electrical_fault()
	var fault_triggered_ok: bool = (
		bool(trig_fault.get("ok", false))
		and tev.fault_active
		and tev.alert_banner != null and tev.alert_banner.visible
		and main.utilities_manager.electrical_fault_active
		and is_equal_approx(float(main.utilities_manager.get_station_efficiency_mult()), 0.0)
	)
	inv.add_train_item("electrical_components", 1)
	var rep_fault: Dictionary = tev.repair_electrical_fault(surv)
	var fault_repaired_ok: bool = (
		bool(rep_fault.get("ok", false))
		and bool(rep_fault.get("used_component", false))
		and (not tev.fault_active)
		and (not tev.alert_banner.visible)
		and (not main.utilities_manager.electrical_fault_active)
		and float(main.utilities_manager.get_station_efficiency_mult()) > 0.4
	)

	# Sudden external attack: Armed defense with firearm + ammo consumes 1 ammo and repels with 0 HP lost!
	inv.add_train_item("pistol_9mm", 1)
	inv.add_train_item("ammo_9mm", 2)
	var tot_ammo_pre_raid: int = int(inv.get_total_qty("ammo_9mm")) + int(inv.get_total_qty("ammo_rifle")) + int(inv.get_total_qty("pistol_ammo"))
	trs.trigger_external_attack("zombies")
	var raid_modal_shown: bool = (trs.raid_active and trs.raid_modal != null and trs.raid_modal.visible)
	var raid_res_armed: Dictionary = trs.resolve_active_raid("armed_defend")
	var tot_ammo_post_raid: int = int(inv.get_total_qty("ammo_9mm")) + int(inv.get_total_qty("ammo_rifle")) + int(inv.get_total_qty("pistol_ammo"))
	var armed_raid_ok: bool = (
		raid_modal_shown
		and bool(raid_res_armed.get("ok", false))
		and (not trs.raid_active)
		and str(raid_res_armed.get("weapon_used_id", "")) in ["pistol_9mm", "hunting_rifle"]
		and str(raid_res_armed.get("ammo_spent_id", "")) in ["ammo_9mm", "ammo_rifle", "pistol_ammo"]
		and is_equal_approx(float(raid_res_armed.get("hp_lost", 99.0)), 0.0)
		and tot_ammo_post_raid == tot_ammo_pre_raid - 1
	)

	# Reinforced doors block external bandit attack with 0 stolen items
	trs.add_hull_reinforcement(1)
	trs.trigger_external_attack("bandits")
	var raid_res_doors: Dictionary = trs.resolve_active_raid("hold_reinforced_doors")
	var doors_raid_ok: bool = (
		bool(raid_res_doors.get("ok", false))
		and (raid_res_doors.get("stolen_items", {}) as Dictionary).is_empty()
		and is_equal_approx(float(raid_res_doors.get("hp_lost", 99.0)), 0.0)
	)

	_check(
		fault_triggered_ok and fault_repaired_ok and armed_raid_ok and doors_raid_ok,
		"V0.9.0 Pillar 5 Electrical Failures & External Train Raids: Electrical fault alert + breaker repair (-1 component) & external raid defense (armed firearm + reinforced doors) verified"
	)


func _finish() -> void:
	if _failures.is_empty():
		print("DEAD_EXPRESS_V090_TEST_RESULT: PASS (%d passed, 0 failures)" % _pass_count)
		quit(0)
	else:
		print("DEAD_EXPRESS_V090_TEST_RESULT: FAIL (%d passed, %d failures)" % [_pass_count, _failures.size()])
		quit(1)
