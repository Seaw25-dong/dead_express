extends Node

# Modular V0.6.0 ("THE LIVING EXPRESS") Systems & UI Coordinator.
# Keeps scripts/main.gd clean and unbloated by owning and wiring:
# - PartyManager + PartyPortraitStrip (1..4 survivors, recruitment, switching, autonomous AI, mortality)
# - TrainUtilitiesManager (Power Grid kW/load/overload, Aux Generators, Cabin Heating, Hypothermia)
# - TradingManager + TradingPanel (TWOM-style barter, dynamic location multipliers, Fairness Meter)
# - ThreatManager + BreachManager (0..100 Threat Meter, Bulkhead Locks, 3..6 3D Zombie Breach Defense)
# - EndgameManager + EndgamePanel (Victory Day 100 / Settlement, Defeat All Dead / Stranded, Endless Mode)

const PartyManagerScript := preload("res://systems/party_manager.gd")
const UtilitiesManagerScript := preload("res://systems/train_utilities_manager.gd")
const TradingManagerScript := preload("res://systems/trading_manager.gd")
const ThreatManagerScript := preload("res://systems/threat_manager.gd")
const BreachManagerScript := preload("res://systems/breach_manager.gd")
const EndgameManagerScript := preload("res://systems/endgame_manager.gd")
const CityManagerScript := preload("res://systems/city_manager.gd")
const StationScript := preload("res://systems/interactable_station.gd")

const PartyHudStripScript := preload("res://ui/party_hud_strip.gd")
const TradingPanelScript := preload("res://ui/trading_panel.gd")
const EndgamePanelScript := preload("res://ui/endgame_panel.gd")
const CityMapPanelScript := preload("res://ui/city_map_panel.gd")
const ScavengingExpeditionPanelScript := preload("res://ui/scavenging_expedition_panel.gd")
const ScavengeSessionScript := preload("res://systems/scavenge_session_controller.gd")
const ScavengeHudScript := preload("res://ui/scavenge_hud.gd")
const TrainEventsScript := preload("res://systems/train_events.gd")
const TrainRaidSystemScript := preload("res://systems/train_raid_system.gd")

var main: Node
var party_manager: Node
var utilities_manager: Node
var trading_manager: Node
var threat_manager: Node
var breach_manager: Node3D
var endgame_manager: Node
var city_manager: Node
var scavenge_session: Node3D
var train_events: Node
var train_raid_system: Node

var party_hud_strip: HBoxContainer
var trading_panel: Control
var endgame_panel: Control
var city_map_panel: Control
var scavenging_expedition_panel: Control
var scavenge_hud: Control
var survivor_lost_modal: Control
var _sol_title_lbl: Label
var _sol_body_lbl: Label
var _sol_confirm_btn: Button
var _pending_scavenge_death_detail: String = ""

# Compact V0.6.0 / V0.6.1 HUD Status Indicators
var top_status_row: HBoxContainer
var city_hud_btn: Button
var threat_chip_btn: Button
var power_alert_btn: Button
var cold_alert_btn: Button
var breach_alarm_panel: PanelContainer
var breach_alarm_lbl: Label
var breach_intercept_btn: Button
var breach_escape_btn: Button
var stranded_btn: Button

var _hud_accum: float = 0.0


func initialize_for_main(main_ref: Node) -> void:
	main = main_ref

	party_manager = PartyManagerScript.new()
	party_manager.name = "PartyManager"
	add_child(party_manager)
	party_manager.bind_context(main.train_pivot, main.navigation, main.inventory_system, main.ambient_audio, main.settlement_manager)
	party_manager.active_survivor_switched.connect(_on_active_survivor_switched)
	party_manager.party_changed.connect(_on_party_changed)
	party_manager.survivor_recruited.connect(_on_survivor_recruited)
	party_manager.survivor_lost.connect(_on_survivor_lost)
	party_manager.all_survivors_dead.connect(_on_all_survivors_dead)
	party_manager.member_action_completed.connect(_on_member_action_completed)
	party_manager.member_action_cancelled.connect(_on_member_action_cancelled)
	party_manager.member_region_changed.connect(_on_member_region_changed)
	party_manager.member_hypothermia_warning.connect(_on_member_hypothermia_warning)
	party_manager.member_sleep_time_tick.connect(func(surv: CharacterBody3D, hrs: float) -> void:
		if surv == main.active_survivor:
			main._on_sleep_time_tick(hrs)
	)

	utilities_manager = UtilitiesManagerScript.new()
	utilities_manager.name = "TrainUtilitiesManager"
	add_child(utilities_manager)

	trading_manager = TradingManagerScript.new()
	trading_manager.name = "TradingManager"
	add_child(trading_manager)

	threat_manager = ThreatManagerScript.new()
	threat_manager.name = "ThreatManager"
	add_child(threat_manager)
	threat_manager.swarm_threshold_reached.connect(_on_swarm_threshold_reached)

	breach_manager = BreachManagerScript.new()
	breach_manager.name = "BreachManager"
	main.train_pivot.add_child(breach_manager)
	breach_manager.bind_systems(
		main.train_assembly,
		main.navigation,
		threat_manager,
		main.construction_manager,
		party_manager,
		main.inventory_system,
		main.journal_system,
		main.day_night,
		main.ambient_audio
	)
	breach_manager.breach_started.connect(_on_breach_started)
	breach_manager.breach_resolved.connect(_on_breach_resolved)

	endgame_manager = EndgameManagerScript.new()
	endgame_manager.name = "EndgameManager"
	add_child(endgame_manager)
	endgame_manager.endgame_triggered.connect(_on_endgame_triggered)
	endgame_manager.stranded_state_changed.connect(_on_stranded_state_changed)

	city_manager = CityManagerScript.new()
	city_manager.name = "CityManager"
	add_child(city_manager)
	city_manager.city_state_changed.connect(func(_cid: String) -> void: refresh_hud())
	if main.locomotive_system != null and main.locomotive_system.has_method("bind_city_departure_context"):
		main.locomotive_system.bind_city_departure_context(city_manager, main.railway_network, main.scavenging_manager)
	if main.scavenging_manager != null and main.scavenging_manager.has_signal("tactical_time_advanced"):
		main.scavenging_manager.tactical_time_advanced.connect(_on_tactical_time_advanced)

	_build_bulkhead_lock_stations()
	_build_v060_ui()

	# V0.7.0 Real-Time 2.5D Playable Scavenging Session & Atmospheric TWOM HUD
	scavenge_session = ScavengeSessionScript.new()
	scavenge_session.name = "ScavengeSessionController"
	main.add_child(scavenge_session)

	scavenge_hud = ScavengeHudScript.new()
	scavenge_hud.name = "ScavengeHud"
	main.hud_layer.add_child(scavenge_hud)
	main.hud_layer.move_child(scavenge_hud, mini(2, main.hud_layer.get_child_count() - 1))
	scavenge_session.bind_context(main, self, scavenge_hud)
	_build_survivor_lost_expedition_modal()

	# V0.9.0 Pillar 5: Train Electrical Failures & Sudden External Attacks
	train_events = TrainEventsScript.new()
	train_events.name = "TrainEventsManager"
	add_child(train_events)
	train_events.initialize_for_main(main, self)

	train_raid_system = TrainRaidSystemScript.new()
	train_raid_system.name = "TrainRaidSystem"
	add_child(train_raid_system)
	train_raid_system.initialize_for_main(main, self)


func _build_bulkhead_lock_stations() -> void:
	if main.train_assembly == null or main.navigation == null:
		return
	var g_specs: Array = main.train_assembly.get_gangway_specs() if main.train_assembly.has_method("get_gangway_specs") else []
	var order: Array = main.train_assembly.get_car_order()
	for i in range(mini(g_specs.size(), order.size() - 1)):
		var sp: Dictionary = g_specs[i]
		var left_cid := str(order[i])
		var l_rid: String = main.navigation.get_region_id_for_car_floor(left_cid, 0)
		var l_reg: Dictionary = main.navigation.get_region(l_rid)
		if l_reg.is_empty():
			continue
		var lx := float(sp["left_x"]) - 0.25
		var fy := float(l_reg["floor_y"])
		var wz := float(l_reg["walk_z"])
		var st := StationScript.new()
		var sid := "gangway_lock_%d" % i
		st.setup({
			"id": sid,
			"name": "ST_GANGWAY",
			"short_label": "ST_GANGWAY",
			"icon": "door",
			"car_id": left_cid,
			"region_id": l_rid,
			"floor": 0,
			"category": "door",
			"description": "ST_GANGWAY_DESC",
			"actions": ["Lock / Unlock Gangway Bulkhead"],
			"position": Vector3(float(sp["mid_x"]), float(sp["mid_y"]) + 0.95, 0.45),
			"hitbox_size": Vector3(0.95, 1.55, 1.4),
			"marker_offset": Vector3(0.0, 0.45, 0.85),
			"approach_point": Vector3(clampf(lx, float(l_reg["min_x"]), float(l_reg["max_x"])), fy, wz),
			"exit_point": Vector3(clampf(lx, float(l_reg["min_x"]), float(l_reg["max_x"])), fy, wz),
			"facing_yaw": PI * 0.5,
		})
		st.set_meta("gangway_idx", i)
		main.train_pivot.add_child(st)
		main.stations[sid] = st
		main.navigation.register_station_waypoint(sid, st.approach_point, l_rid)
		main._create_station_marker_button(sid, st)


func _build_v060_ui() -> void:
	# 1. Party Portrait Strip placed alongside main SurvivorPhotoCard
	party_hud_strip = PartyHudStripScript.new()
	party_hud_strip.survivor_card_tapped.connect(func(pid: String) -> void:
		party_manager.select_survivor(pid, true)
	)
	if main.survivor_roster_box != null:
		main.survivor_roster_box.add_child(party_hud_strip)
		main.survivor_roster_box.move_child(party_hud_strip, 0)

	# 2. Compact Top Status Row (Threat Indicator, Overload Alert, Hypothermia Alert, Stranded CTA)
	top_status_row = HBoxContainer.new()
	top_status_row.name = "V060TopStatusRow"
	top_status_row.add_theme_constant_override("separation", 6)
	if main.top_left_paper_strip != null and main.top_left_paper_strip.get_parent() != null:
		var left_col: Node = main.top_left_paper_strip.get_parent()
		left_col.add_child(top_status_row)
		left_col.move_child(top_status_row, 1)

	city_hud_btn = main._make_minimal_btn("City: Krasny", Vector2(220, 28))
	city_hud_btn.name = "CityStatusHudButton"
	city_hud_btn.visible = false
	city_hud_btn.add_theme_font_size_override("font_size", 12)
	city_hud_btn.pressed.connect(func() -> void:
		if main.scavenging_manager != null and main.scavenging_manager.is_tactical_expedition_active():
			open_tactical_expedition_modal()
		elif main.locomotive_system != null and not bool(main.locomotive_system.is_stationary()):
			main._open_railway_map()
		else:
			open_city_map()
	)
	top_status_row.add_child(city_hud_btn)

	var UIThemeRef := preload("res://ui/ui_theme.gd")
	threat_chip_btn = main._make_minimal_btn("Đe dọa: 12%", Vector2(126, 28))
	threat_chip_btn.name = "ThreatIndicatorButton"
	threat_chip_btn.add_theme_font_size_override("font_size", 13)
	threat_chip_btn.add_theme_stylebox_override("normal", UIThemeRef.make_pill_style(Color(0.20, 0.14, 0.05, 0.88), UIThemeRef.COLOR_AMBER, 5, 10, 3))
	threat_chip_btn.add_theme_stylebox_override("hover", UIThemeRef.make_pill_style(Color(0.28, 0.20, 0.08, 0.94), UIThemeRef.COLOR_AMBER, 5, 10, 3))
	threat_chip_btn.pressed.connect(func() -> void:
		main._show_notification(threat_manager.get_breakdown_tooltip())
	)
	top_status_row.add_child(threat_chip_btn)

	power_alert_btn = main._make_minimal_btn("", Vector2(138, 28))
	power_alert_btn.name = "PowerOverloadAlertButton"
	power_alert_btn.visible = false
	power_alert_btn.add_theme_font_size_override("font_size", 13)
	power_alert_btn.add_theme_color_override("font_color", Color(1.0, 0.88, 0.86))
	power_alert_btn.add_theme_stylebox_override("normal", UIThemeRef.make_pill_style(Color(0.36, 0.08, 0.08, 0.92), UIThemeRef.COLOR_CRIMSON, 5, 10, 3))
	power_alert_btn.add_theme_stylebox_override("hover", UIThemeRef.make_pill_style(Color(0.48, 0.11, 0.11, 0.96), UIThemeRef.COLOR_CRIMSON, 5, 10, 3))
	power_alert_btn.pressed.connect(func() -> void: main._open_locomotive_panel())
	top_status_row.add_child(power_alert_btn)

	cold_alert_btn = main._make_minimal_btn("", Vector2(160, 26))
	cold_alert_btn.name = "HypothermiaAlertButton"
	cold_alert_btn.visible = false
	cold_alert_btn.add_theme_font_size_override("font_size", 11)
	cold_alert_btn.add_theme_color_override("font_color", Color(0.56, 0.86, 0.98))
	cold_alert_btn.pressed.connect(func() -> void: main._open_locomotive_panel())
	top_status_row.add_child(cold_alert_btn)

	stranded_btn = main._make_minimal_btn("", Vector2(210, 28))
	stranded_btn.name = "StrandedAbandonButton"
	stranded_btn.visible = false
	stranded_btn.add_theme_font_size_override("font_size", 11)
	stranded_btn.add_theme_color_override("font_color", Color(0.98, 0.44, 0.38))
	stranded_btn.pressed.connect(func() -> void:
		endgame_manager.trigger_stranded_abandon(
			main.day_night, main.locomotive_system, party_manager,
			main.scavenging_manager, trading_manager, threat_manager, main.construction_manager
		)
	)
	top_status_row.add_child(stranded_btn)

	# 3. Tactical Zombie Breach Alarm Banner (top-center during active breach)
	breach_alarm_panel = PanelContainer.new()
	breach_alarm_panel.name = "BreachAlarmBanner"
	breach_alarm_panel.visible = false
	breach_alarm_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	breach_alarm_panel.position = Vector2(-280, 12)
	var bst := StyleBoxFlat.new()
	bst.bg_color = Color(0.22, 0.05, 0.05, 0.95)
	bst.border_color = Color(0.95, 0.36, 0.28, 0.96)
	bst.set_border_width_all(2)
	bst.set_corner_radius_all(4)
	bst.set_content_margin_all(8)
	breach_alarm_panel.add_theme_stylebox_override("panel", bst)
	main.gameplay_hud_root.add_child(breach_alarm_panel)

	var bvb := VBoxContainer.new()
	bvb.add_theme_constant_override("separation", 5)
	breach_alarm_panel.add_child(bvb)

	breach_alarm_lbl = Label.new()
	breach_alarm_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	breach_alarm_lbl.add_theme_font_size_override("font_size", 12)
	breach_alarm_lbl.add_theme_color_override("font_color", Color(0.98, 0.86, 0.80))
	bvb.add_child(breach_alarm_lbl)

	var brow := HBoxContainer.new()
	brow.alignment = BoxContainer.ALIGNMENT_CENTER
	brow.add_theme_constant_override("separation", 8)
	bvb.add_child(brow)

	breach_intercept_btn = Button.new()
	breach_intercept_btn.custom_minimum_size = Vector2(210, 30)
	breach_intercept_btn.add_theme_font_size_override("font_size", 11)
	breach_intercept_btn.pressed.connect(func() -> void:
		breach_manager.command_survivors_intercept(false)
		var lead_car: String = str(breach_manager.get_lead_zombie_car_id())
		main._on_minimap_carriage_selected(lead_car)
	)
	brow.add_child(breach_intercept_btn)

	breach_escape_btn = Button.new()
	breach_escape_btn.custom_minimum_size = Vector2(230, 30)
	breach_escape_btn.add_theme_font_size_override("font_size", 11)
	breach_escape_btn.pressed.connect(func() -> void:
		var eres: Dictionary = breach_manager.escape_breach_via_departure(main.locomotive_system)
		if not bool(eres.get("ok", false)):
			main._show_notification(str(eres.get("reason", "")))
	)
	brow.add_child(breach_escape_btn)

	# 4. Trading Panel & Endgame Dossier Modal
	trading_panel = TradingPanelScript.new()
	trading_panel.name = "TradingPanel"
	trading_panel.trade_executed.connect(func(_rep: Dictionary) -> void:
		var tname: String = trading_manager.get_trader_display_name(str(main.railway_network.current_location_id))
		main._show_notification(tr("TRADE_DONE_NOTIF") % tname)
		main._save_current_session()
	)
	trading_panel.closed.connect(main._on_modal_closed)
	main.hud_layer.add_child(trading_panel)

	if main.station_panel != null and main.station_panel.has_signal("trade_requested"):
		main.station_panel.trade_requested.connect(open_station_trading)
	if main.scavenging_panel != null and main.scavenging_panel.has_signal("team_launch_requested"):
		main.scavenging_panel.team_launch_requested.connect(_on_team_expedition_launch)
	if main.night_prep_panel != null and main.night_prep_panel.has_signal("party_night_confirmed"):
		main.night_prep_panel.party_night_confirmed.connect(_on_party_night_confirmed)

	endgame_panel = EndgamePanelScript.new()
	endgame_panel.name = "EndgamePanel"
	endgame_panel.new_journey_requested.connect(func() -> void:
		endgame_manager.reset_for_new_game()
		main._on_new_game_requested()
	)
	endgame_panel.main_menu_requested.connect(func() -> void:
		endgame_manager.reset_for_new_game()
		main._enter_main_menu()
	)
	endgame_panel.continue_endless_requested.connect(func() -> void:
		endgame_manager.enable_endless_mode()
		if main.day_night != null:
			main.day_night.endless_mode = true
		main._on_modal_closed()
		main._save_current_session()
	)
	main.hud_layer.add_child(endgame_panel)

	# 5. V0.6.1 24/7 City Map & Tactical Room-by-Room Scavenging Modals
	city_map_panel = CityMapPanelScript.new()
	city_map_panel.name = "CityMapPanel"
	city_map_panel.district_expedition_requested.connect(launch_district_expedition)
	city_map_panel.resume_expedition_requested.connect(open_tactical_expedition_modal)
	city_map_panel.depart_next_city_requested.connect(func(target_id: String) -> void:
		depart_to_next_city(target_id)
	)
	city_map_panel.open_railway_map_requested.connect(func() -> void: main._open_railway_map())
	city_map_panel.open_trading_requested.connect(open_station_trading)
	city_map_panel.clear_blocker_requested.connect(_on_clear_city_blocker_requested)
	city_map_panel.wait_hour_requested.connect(func() -> void: main._on_station_wait_hour())
	city_map_panel.closed.connect(main._on_modal_closed)
	main.hud_layer.add_child(city_map_panel)

	scavenging_expedition_panel = ScavengingExpeditionPanelScript.new()
	scavenging_expedition_panel.name = "ScavengingExpeditionPanel"
	scavenging_expedition_panel.room_action_requested.connect(_on_tactical_room_action)
	scavenging_expedition_panel.ambush_choice_requested.connect(_on_tactical_ambush_choice)
	scavenging_expedition_panel.take_item_requested.connect(func(iid: String, q: int) -> void:
		var r: Dictionary = main.scavenging_manager.take_ground_item(iid, q)
		if not bool(r.get("ok", false)) and str(r.get("reason", "")) != "":
			main._show_notification(str(r["reason"]))
		scavenging_expedition_panel.refresh_ui()
	)
	scavenging_expedition_panel.take_all_requested.connect(func() -> void:
		main.scavenging_manager.take_all_fitting_ground_items()
		scavenging_expedition_panel.refresh_ui()
	)
	scavenging_expedition_panel.leave_item_requested.connect(func(iid: String, q: int) -> void:
		main.scavenging_manager.leave_backpack_item(iid, q)
		scavenging_expedition_panel.refresh_ui()
	)
	scavenging_expedition_panel.retreat_requested.connect(_on_tactical_retreat_requested)
	scavenging_expedition_panel.minimize_to_train_requested.connect(func() -> void:
		main._on_modal_closed()
		main._refresh_contextual_journey_hud()
	)
	scavenging_expedition_panel.report_closed.connect(func() -> void:
		main._on_modal_closed()
		refresh_hud()
	)
	main.hud_layer.add_child(scavenging_expedition_panel)

	if main.railway_map_panel != null and main.railway_map_panel.has_signal("depart_to_city_requested"):
		main.railway_map_panel.depart_to_city_requested.connect(func(dest_id: String) -> void:
			depart_to_next_city(dest_id)
		)


func reset_for_new_game(starting_ids: Array) -> CharacterBody3D:
	if scavenge_session != null and bool(scavenge_session.is_active()):
		scavenge_session._teardown_session_world()
	city_manager.reset_for_new_game()
	utilities_manager.reset_for_new_game()
	trading_manager.reset_for_new_game(404040)
	threat_manager.reset_for_new_game()
	threat_manager.sync_all_bulkhead_locks(main.train_assembly, main.navigation)
	breach_manager.reset_for_new_game()
	endgame_manager.reset_for_new_game()
	if train_events != null:
		train_events.reset_for_new_game()
	if train_raid_system != null:
		train_raid_system.reset_for_new_game()
	if breach_alarm_panel != null:
		breach_alarm_panel.visible = false
	if stranded_btn != null:
		stranded_btn.visible = false
	var sel: CharacterBody3D = party_manager.setup_new_party(starting_ids, "dd_lower")
	utilities_manager.step_utilities(0.0, main.locomotive_system, main.construction_manager, main.exterior_world, main.day_night, threat_manager.silent_running, true)
	refresh_hud()
	return sel


func close_v060_modals() -> void:
	if trading_panel != null:
		trading_panel.visible = false
	if endgame_panel != null:
		endgame_panel.visible = false
	if city_map_panel != null:
		city_map_panel.visible = false
	if scavenging_expedition_panel != null:
		scavenging_expedition_panel.visible = false
	if survivor_lost_modal != null:
		survivor_lost_modal.visible = false
	if train_raid_system != null and train_raid_system.raid_modal != null:
		train_raid_system.raid_modal.visible = false
	if main != null and main.get("morning_report_panel") != null:
		main.morning_report_panel.visible = false


func is_any_v060_modal_open() -> bool:
	return (
		(trading_panel != null and trading_panel.visible)
		or (endgame_panel != null and endgame_panel.visible)
		or (city_map_panel != null and city_map_panel.visible)
		or (scavenging_expedition_panel != null and scavenging_expedition_panel.visible)
		or (survivor_lost_modal != null and survivor_lost_modal.visible)
		or (train_raid_system != null and train_raid_system.raid_modal != null and train_raid_system.raid_modal.visible)
	)


func is_tactical_expedition_modal_open() -> bool:
	return (
		scavenging_expedition_panel != null
		and scavenging_expedition_panel.visible
		and str(scavenging_expedition_panel._mode) == "expedition"
	)


func is_playable_scavenge_active() -> bool:
	return scavenge_session != null and bool(scavenge_session.is_active())


func open_city_map() -> void:
	if main.app_mode != main.AppMode.GAMEPLAY or city_map_panel == null or main.railway_network == null:
		return
	if main.locomotive_system != null and not bool(main.locomotive_system.is_stationary()):
		main._show_notification(tr("EXP_ERR_TRAIN_MOVING"))
		return
	close_v060_modals()
	main._close_station_card()
	if main.camera_rig != null:
		main.camera_rig.input_enabled = false
	city_map_panel.open_city_map(
		city_manager,
		main.railway_network,
		main.locomotive_system,
		main.inventory_system,
		main.scavenging_manager,
		main.day_night,
		party_manager,
		trading_manager
	)


func open_tactical_expedition_modal() -> void:
	if is_playable_scavenge_active():
		return
	if main.app_mode != main.AppMode.GAMEPLAY or scavenging_expedition_panel == null or main.scavenging_manager == null:
		return
	if not main.scavenging_manager.is_tactical_expedition_active():
		return
	main._close_station_card()
	if main.camera_rig != null:
		main.camera_rig.input_enabled = false
	scavenging_expedition_panel.open_expedition(
		main.scavenging_manager,
		city_manager,
		main.railway_network,
		main.inventory_system,
		main.day_night,
		party_manager
	)


func launch_district_expedition(city_id: String, district_id: String, gear_counts: Dictionary, team_ids: Array) -> Dictionary:
	if main.scavenging_manager == null or main.scavenging_manager.is_expedition_active():
		return {"ok": false}
	var lead: CharacterBody3D = main.active_survivor
	var partner: CharacterBody3D = null
	if not team_ids.is_empty():
		var s0: CharacterBody3D = party_manager.get_survivor(str(team_ids[0]))
		if s0 != null:
			lead = s0
		if team_ids.size() >= 2:
			partner = party_manager.get_survivor(str(team_ids[1]))
	close_v060_modals()
	var res: Dictionary = scavenge_session.start_playable_session(
		city_id,
		district_id,
		gear_counts,
		lead,
		partner
	)
	if not bool(res.get("ok", false)):
		main._show_notification(str(res.get("reason", "")))
		main._on_modal_closed()
		return res
	return res


func _on_tactical_room_action(action_id: String) -> void:
	if main.scavenging_manager == null or not main.scavenging_manager.is_tactical_expedition_active():
		return
	var exp: Dictionary = main.scavenging_manager.get_active_expedition()
	var lead: Node = party_manager.get_survivor(str(exp.get("survivor_id", "")))
	var res: Dictionary = main.scavenging_manager.execute_room_action(
		action_id,
		city_manager,
		main.day_night,
		lead,
		party_manager,
		trading_manager,
		main.railway_network,
		threat_manager
	)
	if not bool(res.get("ok", false)) and str(res.get("reason", "")) != "":
		main._show_notification(str(res["reason"]))
	if scavenging_expedition_panel != null:
		scavenging_expedition_panel.refresh_ui()
	refresh_hud()
	main._save_current_session()


func _on_tactical_ambush_choice(choice_id: String) -> void:
	if main.scavenging_manager == null or not main.scavenging_manager.is_tactical_expedition_active():
		return
	var exp: Dictionary = main.scavenging_manager.get_active_expedition()
	var lead: Node = party_manager.get_survivor(str(exp.get("survivor_id", "")))
	main.scavenging_manager.resolve_ambush_choice(choice_id, main.day_night, lead, threat_manager)
	if lead != null and lead.has_method("check_vital_death"):
		lead.check_vital_death()
	if scavenging_expedition_panel != null and not endgame_manager.endgame_active:
		scavenging_expedition_panel.refresh_ui()
	refresh_hud()
	main._save_current_session()


func _on_tactical_retreat_requested() -> void:
	if main.scavenging_manager == null or not main.scavenging_manager.is_tactical_expedition_active():
		return
	var exp: Dictionary = main.scavenging_manager.get_active_expedition()
	var ids: Array = exp.get("survivor_ids", [str(exp.get("survivor_id", ""))])
	var lead: Node = party_manager.get_survivor(str(ids[0])) if not ids.is_empty() else main.active_survivor
	var partner: Node = party_manager.get_survivor(str(ids[1])) if ids.size() >= 2 else null
	main.scavenging_manager.retreat_to_train(
		city_manager,
		main.railway_network,
		main.inventory_system,
		lead,
		main.day_night,
		partner
	)


func _on_tactical_time_advanced(hours_delta: float, _action_id: String) -> void:
	if hours_delta <= 0.0 or main == null or main.day_night == null:
		return
	# Advance 24/7 game clock continuously across midnight boundaries
	main.day_night.current_hour += hours_delta
	while main.day_night.current_hour >= 24.0:
		main.day_night.current_hour -= 24.0
		var max_cap := 9999 if bool(main.day_night.endless_mode) else int(main.day_night.TARGET_SURVIVAL_DAYS)
		main.day_night.current_day = mini(main.day_night.current_day + 1, max_cap)
		main.day_night.day_changed.emit(main.day_night.current_day)
	main.day_night._emit_if_changed(true)

	var raining: bool = (main.exterior_world != null and bool(main.exterior_world.rain_enabled))
	var is_night: bool = (main.day_night.get_phase_name() == "Night")
	if main.exterior_world != null:
		main.exterior_world.apply_day_night_lighting(main.day_night.get_lighting_state())

	# Sync parked train base systems (idle locomotive fuel, power/heating grid, station production, threat/breach & onboard crew)
	if main.locomotive_system != null and bool(main.locomotive_system.is_stationary()):
		var prof: Resource = main.active_survivor.profile if main.active_survivor != null else null
		main.locomotive_system.step_travel(0.05, hours_delta, prof, main.railway_network)

	utilities_manager.step_utilities(
		hours_delta,
		main.locomotive_system,
		main.construction_manager,
		main.exterior_world,
		main.day_night,
		threat_manager.silent_running,
		false
	)

	if main.construction_manager != null:
		main.construction_manager.step_production(
			hours_delta,
			utilities_manager.get_station_efficiency_mult(),
			party_manager.get_botanist_planter_bonus()
		)

	threat_manager.step_threat(
		hours_delta,
		main.locomotive_system,
		utilities_manager,
		main.railway_network,
		is_night,
		breach_manager.breach_active
	)

	# Step remaining onboard crew tasks, movement, autonomous AI & survival stats accurately
	var total_sim_sec := hours_delta * 30.0
	var sub_steps := clampi(int(ceil(total_sim_sec / 3.0)), 2, 10)
	var step_scale := (total_sim_sec / float(sub_steps)) / 0.25
	for _i in range(sub_steps):
		party_manager.step_party(
			0.25,
			step_scale,
			raining,
			is_night,
			utilities_manager.cabin_temp_c,
			main.stations,
			main.inventory_system,
			breach_manager.breach_active
		)

	main._refresh_clock_ui()
	main._refresh_survivor_card_ui()
	main._refresh_contextual_journey_hud()
	refresh_hud()


func _on_clear_city_blocker_requested(city_id: String) -> void:
	var res: Dictionary = city_manager.try_clear_city_blocker_with_supplies(city_id, main.inventory_system, main.railway_network)
	if bool(res.get("ok", false)):
		main._show_notification(tr("CITY_BLOCKER_CLEARED_NOTIF") % str(res.get("blocker_name", "")))
		refresh_hud()
		main._save_current_session()
	else:
		main._show_notification(str(res.get("reason", "")))


func depart_to_next_city(target_city_id: String) -> Dictionary:
	if main.railway_network == null or main.locomotive_system == null:
		return {"ok": false, "reason": "No locomotive"}
	var cur_id := str(main.railway_network.current_location_id)
	var mech_sk := int(main.active_survivor.profile.skill_mechanics) if (main.active_survivor != null and main.active_survivor.profile != null) else 50
	var gate: Dictionary = city_manager.evaluate_departure_gate(
		cur_id,
		target_city_id,
		main.railway_network,
		main.locomotive_system,
		main.inventory_system,
		main.scavenging_manager,
		mech_sk
	)
	if not bool(gate.get("ok", false)):
		main._show_notification(str(gate.get("reason", "")))
		return gate

	var route: Dictionary = gate.get("route", {})
	if not main.locomotive_system.has_active_route() or str(main.locomotive_system.selected_destination_id) != target_city_id:
		main.locomotive_system.set_route(route, target_city_id)

	var dep: Dictionary = main.locomotive_system.depart_route(true)
	if not bool(dep.get("ok", false)):
		main._show_notification(str(dep.get("reason", "")))
		return dep

	close_v060_modals()
	if main.railway_map_panel != null:
		main.railway_map_panel.visible = false
	if main.station_panel != null:
		main.station_panel.visible = false
	if main.locomotive_panel != null:
		main.locomotive_panel.visible = false
	main._on_modal_closed()

	main._on_train_departed_log()
	main.objective_tracker.complete_step("select_first_station")
	main.objective_tracker.complete_step("start_journey")
	if main.objective_tracker.is_completed("return_to_train"):
		main.objective_tracker.complete_step("select_next_destination")
	if main.exterior_world != null:
		main.exterior_world.motion_enabled = true
	if main.ambient_audio != null and main.ambient_audio.has_method("play_loco_event"):
		main.ambient_audio.play_loco_event("startup")
	refresh_hud()
	main._refresh_clock_ui()
	main._refresh_contextual_journey_hud()
	main._save_current_session()
	return {"ok": true, "target_city_id": target_city_id}


func open_station_trading() -> void:
	if main.app_mode != main.AppMode.GAMEPLAY or trading_panel == null or main.railway_network == null:
		return
	var lid := str(main.railway_network.current_location_id)
	var cur_d := int(main.day_night.current_day) if main.day_night != null else 1
	if not trading_manager.has_trader_at(lid, cur_d, main.railway_network):
		main._show_notification(tr("STATION_NO_TRADER"))
		main._on_modal_closed()
		return
	if main.camera_rig != null:
		main.camera_rig.input_enabled = false
	trading_panel.open_trading(trading_manager, main.inventory_system, main.railway_network, party_manager, lid, cur_d)


func step_v060(delta: float, tscale: float, game_hours_delta: float, raining: bool, is_night: bool) -> void:
	if endgame_manager.endgame_active:
		return

	utilities_manager.step_utilities(
		game_hours_delta,
		main.locomotive_system,
		main.construction_manager,
		main.exterior_world,
		main.day_night,
		threat_manager.silent_running,
		false
	)

	if game_hours_delta > 0.0:
		threat_manager.step_threat(
			game_hours_delta,
			main.locomotive_system,
			utilities_manager,
			main.railway_network,
			is_night,
			breach_manager.breach_active
		)

	party_manager.step_party(
		delta,
		tscale,
		raining,
		is_night,
		utilities_manager.cabin_temp_c,
		main.stations,
		main.inventory_system,
		breach_manager.breach_active
	)

	if breach_manager.breach_active and not is_playable_scavenge_active():
		breach_manager.step_breach(delta, tscale)

	if train_events != null:
		train_events.step_events(delta, game_hours_delta if not is_playable_scavenge_active() else 0.0)
	if train_raid_system != null and not is_playable_scavenge_active():
		train_raid_system.step_raids(game_hours_delta, is_night)

	if is_playable_scavenge_active():
		scavenge_session.step_session(delta, tscale, game_hours_delta, raining)

	endgame_manager.evaluate_stranded_state(main.locomotive_system, main.inventory_system)
	endgame_manager.check_victory(
		main.day_night, main.settlement_manager, main.inventory_system,
		main.locomotive_system, party_manager, main.scavenging_manager,
		trading_manager, threat_manager, main.construction_manager
	)

	_hud_accum += delta
	if _hud_accum >= 0.30:
		_hud_accum = 0.0
		refresh_hud()


func refresh_hud() -> void:
	if party_hud_strip != null:
		party_hud_strip.refresh_strip(party_manager)

	if city_hud_btn != null and city_manager != null and main.railway_network != null:
		var cid := str(main.railway_network.current_location_id)
		var cname: String = city_manager.get_city_name(cid, main.railway_network)
		var counts: Dictionary = city_manager.get_districts_cleared_counts(cid)
		var mech_sk := int(main.active_survivor.profile.skill_mechanics) if (main.active_survivor != null and main.active_survivor.profile != null) else 50
		var gate: Dictionary = city_manager.get_hud_departure_readiness(
			cid, main.railway_network, main.locomotive_system, main.inventory_system, main.scavenging_manager, mech_sk
		)
		var r_txt := tr(str(gate.get("status_key", "CITY_READY_YES")))
		if main.locomotive_system != null and bool(main.locomotive_system.is_moving()):
			var dest_n: String = str(city_manager.get_city_name(str(main.locomotive_system.selected_destination_id), main.railway_network))
			city_hud_btn.text = tr("CITY_HUD_TRAVEL_FMT") % [dest_n, float(main.locomotive_system.get_remaining_route_km())]
			city_hud_btn.add_theme_color_override("font_color", Color(0.96, 0.86, 0.56))
		else:
			city_hud_btn.text = tr("CITY_HUD_STATUS_FMT") % [cname, int(counts["cleared"]), int(counts["total"]), r_txt]
			var r_col := Color(0.74, 0.92, 0.76) if bool(gate.get("ready_for_next_city", false)) else Color(0.95, 0.76, 0.44)
			city_hud_btn.add_theme_color_override("font_color", r_col)
			if main.header_city_summary_label != null:
				main.header_city_summary_label.text = "%s • %s" % [cname, tr("HUD_CITY_CLEARED_SHORT_FMT") % [int(counts["cleared"]), int(counts["total"])]]
		city_hud_btn.tooltip_text = "%s (%d/%d)\n%s: %.0f / %.0f L • %s: %.0f%% (>=40%%)" % [
			cname, int(counts["cleared"]), int(counts["total"]),
			tr("CITY_GATE_FUEL"), float(gate.get("current_fuel_l", 0.0)), float(gate.get("required_fuel_l", 0.0)),
			tr("CITY_GATE_ENGINE"), float(gate.get("engine_condition", 86.0)),
		]

	if main.objective_label != null and main.objective_tracker != null and city_manager != null and main.railway_network != null:
		main.objective_label.text = main.objective_tracker.format_with_city_status(
			city_manager, main.railway_network, main.locomotive_system, main.inventory_system, main.scavenging_manager
		)

	if threat_chip_btn != null and threat_manager != null:
		var tier_id: String = threat_manager.get_tier_id()
		threat_chip_btn.text = tr("HUD_THREAT_PILL_FMT") % int(round(float(threat_manager.threat_value)))
		var tcol := Color(0.96, 0.78, 0.38)
		match tier_id:
			"hunted": tcol = Color(0.98, 0.58, 0.30)
			"swarm": tcol = Color(0.98, 0.34, 0.28)
		threat_chip_btn.add_theme_color_override("font_color", tcol)
		threat_chip_btn.tooltip_text = threat_manager.get_breakdown_tooltip()

	if power_alert_btn != null and utilities_manager != null:
		power_alert_btn.visible = utilities_manager.is_overloaded
		if utilities_manager.is_overloaded:
			power_alert_btn.text = tr("HUD_POWER_OVERLOAD_PILL")

	if cold_alert_btn != null and party_manager != null:
		var coldest: CharacterBody3D = null
		for s in party_manager.get_living_survivors():
			if s.body_temp_c < 35.0:
				coldest = s
				break
		cold_alert_btn.visible = (coldest != null)
		if coldest != null:
			cold_alert_btn.text = tr("UTIL_HYPOTHERMIA_WARN") % [str(coldest.profile.short_name), float(coldest.body_temp_c)]

	if stranded_btn != null and endgame_manager != null:
		stranded_btn.visible = endgame_manager.is_stranded
		if endgame_manager.is_stranded:
			stranded_btn.text = tr("STRANDED_ABANDON_BTN")

	if breach_alarm_panel != null and breach_manager != null:
		breach_alarm_panel.visible = breach_manager.breach_active
		if breach_manager.breach_active:
			var zc: int = int(breach_manager.get_living_zombie_count())
			var cname: String = str(main.train_assembly.get_carriage_display_name(breach_manager.get_lead_zombie_car_id()))
			breach_alarm_lbl.text = tr("BREACH_ALARM_BANNER") % [zc, cname]
			breach_intercept_btn.text = tr("A_INTERCEPT_BREACH")
			breach_escape_btn.text = tr("BREACH_EMERGENCY_DEPART_BTN")


func apply_radio_resolution_v060(res: Dictionary) -> void:
	var kindness := float(res.get("moral_kindness", 0.0))
	if absf(kindness) > 0.01:
		party_manager.apply_moral_choice_impact(kindness)

	var t_delta := float(res.get("threat_delta", 0.0))
	if absf(t_delta) > 0.01:
		threat_manager.add_threat(t_delta)

	var rec_val: Variant = res.get("recruit_survivor", false)
	var want_recruit := false
	var target_pid := ""
	if typeof(rec_val) == TYPE_BOOL and bool(rec_val):
		want_recruit = true
	elif typeof(rec_val) == TYPE_STRING and str(rec_val) != "":
		want_recruit = true
		target_pid = str(rec_val)
	if want_recruit:
		var r_stats: Dictionary = res.get("recruit_stats", {})
		var r_out: Dictionary = party_manager.recruit_survivor(target_pid, r_stats)
		if bool(r_out.get("ok", false)):
			main._show_notification(tr("PARTY_RECRUITED") % [str(r_out["display_name"]), party_manager.get_living_count()])
		else:
			main._show_notification(str(r_out.get("reason", "")))


func _on_team_expedition_launch(location_id: String, area_id: String, duration_id: String, equipment_ids: Array, team_ids: Array) -> void:
	if main.scavenging_manager == null or main.scavenging_manager.is_expedition_active():
		return
	var lead: CharacterBody3D = main.active_survivor
	var partner: CharacterBody3D = null
	if not team_ids.is_empty():
		var s0: CharacterBody3D = party_manager.get_survivor(str(team_ids[0]))
		if s0 != null:
			lead = s0
		if team_ids.size() >= 2:
			partner = party_manager.get_survivor(str(team_ids[1]))
	var res: Dictionary = main.scavenging_manager.start_expedition(
		location_id, area_id, duration_id, equipment_ids,
		main.railway_network, main.locomotive_system, main.inventory_system,
		lead, main.day_night, partner
	)
	if not bool(res.get("ok", false)):
		main._show_notification(str(res.get("reason", "")))
	main._on_modal_closed()


func sync_away_team_state(is_away: bool, exp_data: Dictionary = {}) -> void:
	if not is_away:
		for s in party_manager.get_living_survivors():
			if s.is_away():
				s.set_away_on_expedition(false)
	else:
		var exp_id := str(exp_data.get("id", ""))
		var away_ids: Array = exp_data.get("survivor_ids", [str(exp_data.get("survivor_id", ""))])
		for s in party_manager.get_living_survivors():
			var pid := str(s.profile.id)
			s.set_away_on_expedition(away_ids.has(pid), exp_id if away_ids.has(pid) else "")
		# If selected survivor went away while another crew member stayed aboard, switch control to onboard crew!
		if main.active_survivor != null and main.active_survivor.is_away():
			var onboard: Array = party_manager.get_onboard_living_survivors()
			if not onboard.is_empty():
				party_manager.select_survivor(str(onboard[0].profile.id), false)
	refresh_hud()


func _on_party_night_confirmed(role_map: Dictionary) -> void:
	if party_manager.get_living_count() <= 1:
		return  # Handled by legacy single-survivor _on_night_confirmed signal!
	main._execute_party_overnight(role_map)


func _on_active_survivor_switched(surv: CharacterBody3D, focus_cam: bool) -> void:
	if surv == null:
		return
	main.active_survivor = surv
	main.dialogue_system.configure_character(surv.profile)
	if main.survivor_name_tag != null:
		main.survivor_name_tag.text = str(surv.profile.short_name)
	main._last_float_head_wp = Vector3(1e9, 1e9, 1e9)
	if focus_cam:
		main.focus_selected_survivor()
	main._refresh_survivor_card_ui()
	main._refresh_survivor_action_ui(true)
	refresh_hud()


func _on_party_changed() -> void:
	main.active_survivor = party_manager.get_selected_survivor()
	main._refresh_survivor_card_ui()
	refresh_hud()


func _on_survivor_recruited(_pid: String, surv: CharacterBody3D) -> void:
	if main.journal_system != null and main.day_night != null and surv != null and surv.profile != null:
		main.journal_system.record_journey_entry(
			"recruit_%s_%d" % [str(surv.profile.id), int(main.day_night.current_day)],
			int(main.day_night.current_day), str(main.day_night.get_formatted_clock()), "decision",
			"%s đã gia nhập đoàn tàu (Đội hiện có %d thành viên)." % [str(surv.profile.display_name), party_manager.get_living_count()],
			"%s joined the train crew (Party now %d members)." % [str(surv.profile.display_name), party_manager.get_living_count()]
		)
	refresh_hud()


func _on_survivor_lost(_pid: String, display_name: String, cause: String, remaining_alive: int) -> void:
	var cause_key := "CAUSE_HEALTH"
	if cause == "infection":
		cause_key = "CAUSE_INFECTION"
	elif cause == "hypothermia":
		cause_key = "CAUSE_HYPOTHERMIA"
	elif cause == "madness":
		cause_key = "CAUSE_MADNESS"
	if remaining_alive > 0:
		main._show_notification(tr("NOTIF_SURVIVOR_LOST") % [display_name, tr(cause_key)])
	if main.journal_system != null and main.day_night != null:
		main.journal_system.record_journey_entry(
			"death_%s_%d" % [_pid, int(main.day_night.current_day)],
			int(main.day_night.current_day), str(main.day_night.get_formatted_clock()), "injury",
			"%s đã hy sinh trên hành trình (%s)." % [display_name, tr(cause_key)],
			"%s perished aboard the train (%s)." % [display_name, tr(cause_key)]
		)
	refresh_hud()


func _on_all_survivors_dead(last_cause: String) -> void:
	var custom_detail := _pending_scavenge_death_detail
	_pending_scavenge_death_detail = ""
	endgame_manager.trigger_all_crew_dead(
		last_cause, main.day_night, main.locomotive_system, party_manager,
		main.scavenging_manager, trading_manager, threat_manager, main.construction_manager,
		custom_detail
	)


func _build_survivor_lost_expedition_modal() -> void:
	survivor_lost_modal = Control.new()
	survivor_lost_modal.name = "SurvivorLostExpeditionModal"
	survivor_lost_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	survivor_lost_modal.mouse_filter = Control.MOUSE_FILTER_STOP
	survivor_lost_modal.visible = false
	main.hud_layer.add_child(survivor_lost_modal)

	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.015, 0.015, 0.020, 0.88)
	survivor_lost_modal.add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	survivor_lost_modal.add_child(center)

	var card := PanelContainer.new()
	card.name = "SurvivorLostDossierCard"
	card.custom_minimum_size = Vector2(560, 0)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.06, 0.055, 0.060, 0.98)
	st.border_color = Color(0.82, 0.32, 0.26, 0.94)
	st.set_border_width_all(2)
	st.set_corner_radius_all(4)
	st.set_content_margin_all(20)
	card.add_theme_stylebox_override("panel", st)
	center.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	card.add_child(vb)

	_sol_title_lbl = Label.new()
	_sol_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sol_title_lbl.add_theme_font_size_override("font_size", 17)
	_sol_title_lbl.add_theme_color_override("font_color", Color(0.95, 0.46, 0.38))
	vb.add_child(_sol_title_lbl)

	vb.add_child(HSeparator.new())

	_sol_body_lbl = Label.new()
	_sol_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sol_body_lbl.add_theme_font_size_override("font_size", 13)
	_sol_body_lbl.add_theme_color_override("font_color", Color(0.88, 0.86, 0.84))
	vb.add_child(_sol_body_lbl)

	_sol_confirm_btn = Button.new()
	_sol_confirm_btn.name = "ConfirmSurvivorLostButton"
	_sol_confirm_btn.custom_minimum_size = Vector2(220, 40)
	_sol_confirm_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_sol_confirm_btn.pressed.connect(func() -> void:
		survivor_lost_modal.visible = false
		main._on_modal_closed()
		var rem: Array = party_manager.get_living_survivors()
		if not rem.is_empty():
			party_manager.select_survivor(str(rem[0].profile.id), true)
		refresh_hud()
		main._save_current_session()
	)
	vb.add_child(_sol_confirm_btn)


func show_survivor_lost_on_expedition_dossier(survivor_name: String, district_name: String, cause_detail: String, remaining_count: int) -> void:
	if survivor_lost_modal == null:
		return
	if main.camera_rig != null:
		main.camera_rig.input_enabled = false
	_sol_title_lbl.text = tr("SCAV_LOST_DOSSIER_TITLE")
	_sol_body_lbl.text = tr("SCAV_LOST_DOSSIER_BODY_FMT") % [survivor_name, district_name, cause_detail, remaining_count]
	_sol_confirm_btn.text = tr("SCAV_LOST_DOSSIER_BTN")
	survivor_lost_modal.visible = true


func _on_member_action_completed(surv: CharacterBody3D, act: Dictionary) -> void:
	main._handle_member_action_completed(surv, act)


func _on_member_action_cancelled(surv: CharacterBody3D, lbl: String) -> void:
	if surv == main.active_survivor:
		main._on_survivor_action_cancelled(lbl)


func _on_member_region_changed(surv: CharacterBody3D, rid: String, cid: String) -> void:
	if surv == main.active_survivor:
		main._on_survivor_region_changed(rid, cid)
	else:
		main._refresh_train_minimap()


func _on_member_hypothermia_warning(surv: CharacterBody3D) -> void:
	if surv != null and surv.profile != null:
		main._show_notification(tr("UTIL_HYPOTHERMIA_WARN") % [str(surv.profile.short_name), float(surv.body_temp_c)])
	refresh_hud()


func _on_swarm_threshold_reached() -> void:
	if is_playable_scavenge_active():
		if scavenge_hud != null:
			scavenge_hud.show_toast(tr("SCAV_NOTIF_TRAIN_THREAT_HIGH"), 4.2)
		return
	if main.app_mode == main.AppMode.GAMEPLAY and main.locomotive_system != null and bool(main.locomotive_system.is_stationary()):
		if not breach_manager.breach_active:
			breach_manager.start_breach(-1, "carriage_7")


func _on_breach_started(zcount: int, spawn_car: String) -> void:
	var cname: String = str(main.train_assembly.get_carriage_display_name(spawn_car))
	main._show_notification(tr("BREACH_ALARM_BANNER") % [zcount, cname])
	refresh_hud()


func _on_breach_resolved(outcome: String, _drop: float) -> void:
	main._show_notification(tr("BREACH_REPELLED_NOTIF" if outcome == "repelled" else "BREACH_ESCAPED_NOTIF"))
	refresh_hud()
	main._save_current_session()


func _on_endgame_triggered(summary: Dictionary) -> void:
	main._close_all_gameplay_modals()
	if main.day_night != null:
		main.day_night.paused = true
	if main.camera_rig != null:
		main.camera_rig.input_enabled = false
	if endgame_panel != null:
		endgame_panel.show_dossier(summary)


func _on_stranded_state_changed(_stranded: bool) -> void:
	refresh_hud()


func export_v060_save_dict() -> Dictionary:
	var util_save: Dictionary = utilities_manager.export_save_data()
	if train_events != null:
		util_save["train_events"] = train_events.export_save_data()
	if train_raid_system != null:
		util_save["train_raids"] = train_raid_system.export_save_data()
	return {
		"party": party_manager.export_save_data(),
		"utilities": util_save,
		"trading": trading_manager.export_save_data(),
		"threat": threat_manager.export_save_data(),
		"breach": breach_manager.export_save_data(),
		"endgame": endgame_manager.export_save_data(),
		"cities": city_manager.export_save_data(),
	}


func import_v060_save_dict(gs: Node) -> CharacterBody3D:
	if scavenge_session != null and bool(scavenge_session.is_active()):
		scavenge_session._teardown_session_world()
	city_manager.import_save_data(gs.saved_cities if "saved_cities" in gs else {}, main.railway_network)
	utilities_manager.import_save_data(gs.saved_utilities)
	if train_events != null:
		train_events.import_save_data(gs.saved_utilities.get("train_events", {}) if typeof(gs.saved_utilities) == TYPE_DICTIONARY else {})
	if train_raid_system != null:
		train_raid_system.import_save_data(gs.saved_utilities.get("train_raids", {}) if typeof(gs.saved_utilities) == TYPE_DICTIONARY else {})
	trading_manager.import_save_data(gs.saved_trading)
	threat_manager.import_save_data(gs.saved_threat, main.train_assembly, main.navigation)
	breach_manager.import_save_data(gs.saved_breach)
	endgame_manager.import_save_data(gs.saved_endgame)
	if main.day_night != null:
		main.day_night.endless_mode = bool(endgame_manager.endless_mode)
	var sel: CharacterBody3D = party_manager.import_save_data(gs.saved_party, gs.selected_character_id, gs.saved_survivor)
	# Cleanly migrate any mid-scavenge V0.6.1/V0.7.0 save back onto the parked train with 0 lost gear/loot!
	if main.scavenging_manager != null and bool(main.scavenging_manager.is_tactical_expedition_active()):
		var exp: Dictionary = main.scavenging_manager.get_active_expedition()
		var pgear: Dictionary = exp.get("packed_gear", {})
		var cloot: Dictionary = exp.get("carried_loot", {})
		for gid in pgear.keys():
			if int(pgear[gid]) > 0:
				main.inventory_system.add_train_item(str(gid), int(pgear[gid]))
		for lid in cloot.keys():
			if int(cloot[lid]) > 0:
				main.inventory_system.add_train_item(str(lid), int(cloot[lid]))
		main.scavenging_manager.active_expedition.clear()
		sync_away_team_state(false)
	utilities_manager.step_utilities(0.0, main.locomotive_system, main.construction_manager, main.exterior_world, main.day_night, threat_manager.silent_running, false)
	refresh_hud()
	return sel
