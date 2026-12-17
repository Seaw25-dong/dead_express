extends Node3D

# DEAD EXPRESS V0.4.2 — Immersive Survival Overhaul Master Controller
# Integrates:
# - Dedicated Camera Gesture State Machine (zero single-finger zoom bug)
# - 12% reduced character scale + subtle off-white inverted-hull silhouette outline (no yellow ring)
# - 22 skeletal animation states + physical Interaction Anchors (mattress sleep, seated sofa rest, exit return)
# - Anisotropic 16x filtering, +20% interior lighting, readable blue-gray night, exterior-only rain
# - Aged-paper distressed HUD (Top-Left paper strip + Our Supplies / Objectives / End Day, Lower-Right photo card)
# - Circular interaction icons with radial progress rings, remaining duration, and long-press tooltips
# - Full Vietnamese (default) & English localization via TranslationServer + 7-Tab functional Settings
# - End Day / Night Preparation / Morning Report + Multi-channel procedural audio

const ExteriorWorldScript := preload("res://scripts/exterior_world.gd")
const CameraRigScript := preload("res://scripts/camera_rig.gd")
const PerfOverlayScript := preload("res://scripts/perf_overlay.gd")
const SettingsMenuScript := preload("res://scripts/settings_menu.gd")
const SurvivorControllerScript := preload("res://scripts/survivor_controller.gd")

const RosterData := preload("res://data/character_roster_data.gd")
const ItemDB := preload("res://data/item_database.gd")
const JourneyBalanceScript := preload("res://data/journey_balance.gd")
const ConstructionCatalog := preload("res://data/construction_catalog.gd")
const IconDB := preload("res://data/item_icon_db.gd")
const DayNightCycleScript := preload("res://systems/day_night_cycle.gd")
const TrainAssemblyScript := preload("res://systems/train_assembly.gd")
const TrainNavigationScript := preload("res://systems/train_navigation.gd")
const LocomotiveSystemScript := preload("res://systems/locomotive_system.gd")
const InteractableStationScript := preload("res://systems/interactable_station.gd")
const InventorySystemScript := preload("res://systems/inventory_system.gd")
const DialogueSystemScript := preload("res://systems/dialogue_system.gd")
const JournalSystemScript := preload("res://systems/journal_system.gd")
const ObjectiveTrackerScript := preload("res://systems/objective_tracker.gd")
const AmbientAudioScript := preload("res://systems/ambient_audio.gd")
const NightCycleManagerScript := preload("res://systems/night_cycle_manager.gd")
const RailwayNetworkManagerScript := preload("res://systems/railway_network_manager.gd")
const ScavengingManagerScript := preload("res://systems/scavenging_manager.gd")
const NarrativeEventEngineScript := preload("res://systems/narrative_event_engine.gd")
const SettlementManagerScript := preload("res://systems/settlement_manager.gd")
const ConstructionManagerScript := preload("res://systems/construction_manager.gd")
const TrainStationsManagerScript := preload("res://systems/train_stations.gd")
const LivingExpressCoordinatorScript := preload("res://systems/living_express_coordinator.gd")

const MainMenuScript := preload("res://ui/main_menu.gd")
const CharacterSelectScript := preload("res://ui/character_select.gd")
const IntroSequenceScript := preload("res://ui/intro_dialogue.gd")
const InventoryPanelScript := preload("res://ui/inventory_panel.gd")
const KitchenPanelScript := preload("res://ui/kitchen_panel.gd")
const RadioPanelScript := preload("res://ui/radio_panel.gd")
const WorkbenchPanelScript := preload("res://ui/workbench_panel.gd")
const MedicalPanelScript := preload("res://ui/medical_panel.gd")
const JournalPanelScript := preload("res://ui/journal_panel.gd")
const NightPrepPanelScript := preload("res://ui/night_prep_panel.gd")
const MorningReportPanelScript := preload("res://ui/morning_report_panel.gd")
const RailwayMapPanelScript := preload("res://ui/railway_map_panel.gd")
const LocomotivePanelScript := preload("res://ui/locomotive_console.gd")
const StationPanelScript := preload("res://ui/station_panel.gd")
const ScavengingPanelScript := preload("res://ui/scavenging_panel.gd")
const RadioEventPanelScript := preload("res://ui/radio_event_panel.gd")
const SettlementPanelScript := preload("res://ui/settlement_panel.gd")
const ConstructionPanelScript := preload("res://ui/construction_panel.gd")
const StationBuildPanelScript := preload("res://ui/station_build_panel.gd")
const TrainMinimapScript := preload("res://ui/train_minimap.gd")
const QADebugPanelScript := preload("res://ui/qa_debug_panel.gd")
const CircularStationBtnScript := preload("res://ui/circular_station_button.gd")
const UITheme := preload("res://ui/ui_theme.gd")
const TacticalIconWidget := preload("res://ui/tactical_icon_widget.gd")
const AtmosphericPostShader := preload("res://shaders/atmospheric_post.gdshader")
const AtmosphericVignetteLightShader := preload("res://shaders/atmospheric_vignette_light.gdshader")

const ZOOM_HIDE_ROOM_MARKERS_THRESHOLD := 12.8

enum AppMode {
	MAIN_MENU,
	CHARACTER_SELECT,
	INTRO,
	GAMEPLAY,
}

var app_mode: int = AppMode.MAIN_MENU

var exterior_world: Node3D
var train_pivot: Node3D
var train_assembly: Node3D
var camera_rig: Node3D
var active_survivor: CharacterBody3D
var destination_ring: MeshInstance3D
var _dest_pulse_time: float = 0.0

var day_night: Node
var navigation: Node
var locomotive_system: Node
var inventory_system: Node
var dialogue_system: Node
var journal_system: Node
var objective_tracker: Node
var ambient_audio: Node
var night_cycle_manager: Node
var railway_network: Node
var scavenging_manager: Node
var narrative_events: Node
var settlement_manager: Node
var construction_manager: Node3D
var train_stations_manager: Node3D
var _active_build_uid: String = ""
var _active_large_station_build_type: String = ""

# V0.6.0 ("The Living Express") modular systems & panels owned by LivingExpressCoordinator
var v060: Node
var party_manager: Node
var utilities_manager: Node
var trading_manager: Node
var threat_manager: Node
var breach_manager: Node3D
var endgame_manager: Node
var trading_panel: Control
var endgame_panel: Control
var city_manager: Node
var city_map_panel: Control
var scavenging_expedition_panel: Control
var train_events: Node
var train_raid_system: Node
var _route_travel_events_fired: int = 0
var _skip_clock_frames_after_load: int = 0

var stations: Dictionary = {}
var selected_car_id: String = ""
var selected_floor_filter: int = -1
var selected_station_id: String = ""

var post_layer: CanvasLayer
var post_rect: ColorRect
var post_material: ShaderMaterial
var vignette_light_rect: ColorRect
var vignette_light_material: ShaderMaterial
var _last_bubble_visible: bool = false
var _last_bubble_size: Vector2 = Vector2.ZERO

var hud_layer: CanvasLayer
var gameplay_hud_root: Control
var marker_container: Control
var hud_margin: MarginContainer
var perf_overlay: PanelContainer

# Screens & Modals
var main_menu: Control
var character_select: Control
var intro_sequence: Control
var settings_menu: Control
var inventory_panel: Control
var kitchen_panel: Control
var radio_panel: Control
var workbench_panel: Control
var medical_panel: Control
var journal_panel: Control
var night_prep_panel: Control
var morning_report_panel: Control
var railway_map_panel: Control
var locomotive_panel: Control
var station_panel: Control
var scavenging_panel: Control
var radio_event_panel: Control
var settlement_panel: Control
var construction_panel: Control
var station_build_panel: Control
var train_minimap: PanelContainer
var qa_debug_panel: Control

# Top-Left Unified Gunmetal Steel Header & Collapsible Management Drawer (V0.8.6 Screen D)
var top_left_paper_strip: PanelContainer
var hud_fuel_strip_panel: PanelContainer
var hud_fuel_bar: ProgressBar
var hud_fuel_label: Label
var header_city_summary_label: Label
var quick_city_map_btn: Button
var quick_build_station_btn: Button
var right_top_bar_panel: PanelContainer
var floor_switcher_panel: PanelContainer
var floor_switcher_title_lbl: Label
var floor_switcher_toggle_btn: Button
var prev_cam_view_btn: Button
var surv_status_dot: Panel
var surv_status_dot_style: StyleBoxFlat
var surv_hp_bar: ProgressBar
var surv_hp_pct_lbl: Label
var surv_stamina_bar: ProgressBar
var surv_stamina_pct_lbl: Label
var surv_hunger_lbl: Label
var surv_thirst_lbl: Label
var surv_morale_lbl: Label
var surv_wound_badge_panel: PanelContainer
var surv_wound_badge_lbl: Label
var manage_drawer_btn: Button
var manage_drawer_box: VBoxContainer
var day_short_label: Label
var day_clock_label: Label
var temp_label: Label
var weather_temp_label: Label
var engine_idle_warn_btn: Button
var supplies_btn: Button
var build_btn: Button
var map_btn: Button
var loco_btn: Button
var station_btn: Button
var expedition_btn: Button
var settlement_btn: Button
var objectives_btn: Button
var end_day_btn: Button
var objective_panel: PanelContainer
var objective_label: Label
var expedition_banner_btn: Button

# Top-Right Controls + Camera Shortcuts
var right_top_bar: HBoxContainer
var speed_buttons: Dictionary = {}
var cam_focus_btn: Button
var cam_train_btn: Button
var cam_reset_btn: Button
var settings_btn: Button
var menu_btn: Button

# Bottom-Center Contextual Action & Progress Bar (auto-hidden when idle)
var ctx_action_panel: PanelContainer
var ctx_action_title_lbl: Label
var ctx_action_meta_lbl: Label
var ctx_action_bar: ProgressBar
var ctx_action_cancel_btn: Button
var _open_loco_on_arrival: bool = false
var _modal_event_queue: Array[Dictionary] = []
var _previous_modal_before_radio: String = ""

# Projected Markers & Floating Elements
var carriage_badges: Dictionary = {}
var station_markers: Dictionary = {}  # sid -> CircularStationButton
var tooltip_panel: PanelContainer
var tooltip_lbl: Label
var _tooltip_timer: float = 0.0
var survivor_name_tag: Label
var speech_bubble_panel: PanelContainer
var speech_bubble_lbl: Label
var _bubble_hide_timer: float = 0.0

# Lower-Right Photographic Survivor Card (extensible for multiple survivors)
var survivor_roster_box: HBoxContainer
var surv_portrait_btn: TextureButton
var surv_name_lbl: Label
var surv_occ_lbl: Label
var surv_cond_lbl: Label
var surv_action_lbl: Label
var surv_action_bar: ProgressBar
var surv_cancel_btn: Button
var _last_portrait_tap_ms: int = 0

var inv_btn: Button
var journal_btn: Button
var cam_btn: Button
var floor_filter_bar: HBoxContainer
var floor_filter_buttons: Dictionary = {}

# Bottom-Left / Center: Station Card & Dialogue Panel
var station_card: PanelContainer
var station_icon_rect: TextureRect
var station_title_lbl: Label
var station_desc_lbl: Label
var station_actions_box: VBoxContainer

var dialogue_panel: PanelContainer
var dlg_portrait: TextureRect
var dlg_speaker_lbl: Label
var dlg_text_lbl: Label
var _dialogue_hide_timer: float = 0.0

# Internal state & dirty-check caches
var _low_stat_check_accum: float = 0.0
var _idle_thought_accum: float = 0.0
var _lighting_accum: float = 0.0
var _ui_live_accum: float = 0.0
var _travel_event_km_accum: float = 0.0
var _journey_balance: Resource
var _last_phase_name: String = "Dawn"
var _last_action_lbl: String = ""
var _last_action_prog: float = -1.0
var _last_action_busy: bool = false
var _last_action_loc_sig: String = ""
var _last_marker_cam_pos: Vector3 = Vector3(9999, 9999, 9999)
var _last_marker_cam_size: float = -1.0
var _last_marker_sel_sig: String = ""
var _marker_sway_accum: float = 0.0
var _last_cull_light_cam_x: float = 1e9
var _last_cull_light_half_w: float = -1.0
var _last_float_head_wp: Vector3 = Vector3(9999, 9999, 9999)
var _last_float_cam_pos: Vector3 = Vector3(9999, 9999, 9999)
var _last_float_cam_size: float = -1.0
var _last_float_vp_size: Vector2 = Vector2.ZERO
var _station_day_style: StyleBoxFlat
var _station_night_style: StyleBoxFlat
var _station_circle_hover: StyleBoxFlat
var _last_station_night_contrast: bool = false
var _icon_cache: Dictionary = {}

# V0.8.8 Pillar 2: Physical Walk-to-Interact state
const STATION_INTERACT_ARRIVAL_DIST: float = 0.88
var _pending_walk_station_id: String = ""
var _pending_walk_expected_dest: Vector3 = Vector3.ZERO
var _pending_walk_expected_region: String = ""
var _pending_walk_survivor: CharacterBody3D = null

# Action ID -> translation key mapping
const ACTION_TR_KEYS: Dictionary = {
	"Sleep (Restore Energy)": "A_SLEEP",
	"Rest on Sofa": "A_REST_SOFA",
	"Cook Hot Meal": "A_COOK_MEAL",
	"Boil Rainwater": "A_BOIL_WATER",
	"Eat Meal": "A_EAT_MEAL",
	"Drink Water": "A_DRINK_WATER",
	"Open Inventory": "A_OPEN_INV",
	"Audit Food & Water": "A_AUDIT_SUPPLIES",
	"Receive Transmissions": "A_LISTEN_RADIO",
	"Observe Exterior": "A_OBSERVE_EXT",
	"Craft Mechanical Parts": "A_CRAFT_PARTS",
	"Maintain Tools": "A_MAINTAIN_TOOLS",
	"Use Medicine": "A_USE_MED",
	"Inspect Door Security": "A_DOOR_SEC",
	"Go to Upper Floor (2F)": "A_GO_2F",
	"Go to Lower Floor (1F)": "A_GO_1F",
	"Cross to Locomotive": "A_CROSS_LOCO",
	"Inspect Power": "A_INSPECT_POWER",
	"Inspect Electrical": "A_INSPECT_ELEC",
	"Stabilize Grid": "A_STABILIZE_GRID",
	"Inspect Engine": "A_INSPECT_ENGINE",
	"Repair Engine": "A_REPAIR_ENGINE",
	"Service Engine": "A_SERVICE_ENGINE",
	"Check Fuel": "A_CHECK_FUEL",
	"Refuel (+50L)": "A_REFUEL",
	"Start Train": "A_START_TRAIN",
	"Stop Train": "A_STOP_TRAIN",
	"Start / Throttle +": "A_THROTTLE_UP",
	"Throttle -": "A_THROTTLE_DOWN",
	"Apply Brakes": "A_APPLY_BRAKES",
	"Toggle Headlights": "A_TOGGLE_HEADLIGHTS",
	"Open Railway Map": "A_OPEN_MAP",
	"Locomotive Controls": "A_OPEN_LOCO_PANEL",
	"Construct Furniture": "A_CONSTRUCT_FURN",
	"Collect Purified Water": "A_COLLECT_WATER",
	"Harvest Vegetables": "A_HARVEST_VEG",
	"Enhanced Medical Treatment": "A_ENHANCED_MED",
	"Fabricate Heavy Parts": "A_FAB_HEAVY_PARTS",
	"Inspect Generator": "A_INSPECT_GEN",
	"Move Furniture": "A_MOVE_FURN",
	"Repair Furniture": "A_REPAIR_FURN",
	"Dismantle Furniture": "A_DISMANTLE_FURN",
	"Upgrade Furniture": "A_UPGRADE_FURN",
	"Toggle Generator ON/OFF": "A_TOGGLE_GEN",
	"Lock / Unlock Gangway Bulkhead": "A_TOGGLE_BULKHEAD",
	"Build Large Station": "A_CONSTRUCT_FURN",
	"Tend / Harvest Garden": "A_HARVEST_VEG",
	"Filter Rainwater (No Fuel)": "A_COLLECT_WATER",
	"Collect Rainwater Tank": "A_COLLECT_WATER",
	"Open Advanced Workbench": "A_CRAFT_PARTS",
}


func _ready() -> void:
	_build_core_systems()
	_build_3d_scene()
	_build_interaction_points()
	_build_post_process_layer()
	_build_ui_layers()
	v060 = LivingExpressCoordinatorScript.new()
	v060.name = "LivingExpressCoordinator"
	add_child(v060)
	v060.initialize_for_main(self)
	party_manager = v060.party_manager
	utilities_manager = v060.utilities_manager
	trading_manager = v060.trading_manager
	threat_manager = v060.threat_manager
	breach_manager = v060.breach_manager
	endgame_manager = v060.endgame_manager
	trading_panel = v060.trading_panel
	endgame_panel = v060.endgame_panel
	city_manager = v060.city_manager
	city_map_panel = v060.city_map_panel
	scavenging_expedition_panel = v060.scavenging_expedition_panel
	train_events = v060.train_events
	train_raid_system = v060.train_raid_system
	_sync_from_settings()
	_refresh_all_localized_ui()
	_update_safe_area_and_layout()

	var sm := get_node_or_null("/root/SettingsManager")
	if sm != null:
		sm.settings_changed.connect(_sync_from_settings)
		sm.perf_overlay_toggled.connect(_on_perf_overlay_toggled)
	var lm := get_node_or_null("/root/LocalizationManager")
	if lm != null:
		lm.language_changed.connect(func(_loc: String) -> void: _refresh_all_localized_ui())

	var vp := get_viewport()
	if vp:
		vp.size_changed.connect(_update_safe_area_and_layout)

	_enter_main_menu()


func _exit_tree() -> void:
	if app_mode == AppMode.GAMEPLAY and active_survivor != null:
		_save_current_session()


func _process(delta: float) -> void:
	var is_gameplay := (app_mode == AppMode.GAMEPLAY)
	var tscale := 0.0
	var game_hours_delta := 0.0

	if is_gameplay and day_night != null:
		var prev_abs_h := float(day_night.get_absolute_hours())
		var radio_blocking: bool = (narrative_events != null and bool(narrative_events.has_pending_event()) and radio_event_panel != null and radio_event_panel.visible)
		var overnight_blocking: bool = (night_prep_panel != null and night_prep_panel.visible) or (morning_report_panel != null and morning_report_panel.visible) or (train_raid_system != null and bool(train_raid_system.raid_active))
		var endgame_blocking: bool = (endgame_manager != null and bool(endgame_manager.endgame_active))
		var in_playable_scav: bool = (v060 != null and bool(v060.is_playable_scavenge_active()))
		var tactical_blocking: bool = (v060 != null and bool(v060.is_tactical_expedition_modal_open()) and not in_playable_scav)
		var scav_clock_mult := float(v060.scavenge_session.get_time_scale_modifier()) if in_playable_scav else 1.0
		if _skip_clock_frames_after_load > 0:
			_skip_clock_frames_after_load -= 1
		elif not radio_blocking and not overnight_blocking and not endgame_blocking and not tactical_blocking:
			day_night.advance(minf(delta, 0.12) * scav_clock_mult)
		var new_abs_h := float(day_night.get_absolute_hours())
		game_hours_delta = maxf(0.0, new_abs_h - prev_abs_h)
		tscale = 0.0 if (day_night.paused or radio_blocking or overnight_blocking or endgame_blocking or tactical_blocking) else float(day_night.time_scale)
		var ph: String = day_night.get_phase_name()
		if ph != _last_phase_name:
			_last_phase_name = ph
			if ph == "Night":
				_fire_dialogue("nightfall", 2, 120.0, false)
			elif ph == "Dawn":
				_fire_dialogue("morning_thought", 2, 120.0, false)
			_apply_night_station_icon_contrast()
	if exterior_world != null and day_night != null:
		_lighting_accum += delta
		if _lighting_accum >= 0.08:
			_lighting_accum = 0.0
			exterior_world.apply_day_night_lighting(day_night.get_lighting_state())

	if locomotive_system != null:
		if is_gameplay:
			var prof: Resource = active_survivor.profile if active_survivor != null else null
			locomotive_system.step_travel(delta, game_hours_delta, prof, railway_network)
			if exterior_world != null:
				exterior_world.set_synced_speed(locomotive_system.current_speed_mps)
		elif exterior_world != null:
			exterior_world.set_synced_speed(7.5)

	if is_gameplay and scavenging_manager != null and game_hours_delta > 0.0:
		var has_radio: bool = (narrative_events != null and bool(narrative_events.has_pending_event()))
		scavenging_manager.step_expedition(game_hours_delta, has_radio, railway_network, inventory_system, active_survivor)
	if is_gameplay and construction_manager != null and game_hours_delta > 0.0:
		var eff_m := float(utilities_manager.get_station_efficiency_mult()) if utilities_manager != null else 1.0
		var bot_b := int(party_manager.get_botanist_planter_bonus()) if party_manager != null else 0
		construction_manager.step_production(game_hours_delta, eff_m, bot_b)
	if is_gameplay and train_stations_manager != null:
		if utilities_manager != null:
			utilities_manager.large_stove_heat_bonus_c = float(train_stations_manager.get_cabin_heat_bonus_c())
		if game_hours_delta > 0.0:
			var rain_or_overcast: bool = (exterior_world == null or bool(exterior_world.rain_enabled) or str(exterior_world.weather_mode) in ["rain", "storm", "overcast", "fog"])
			train_stations_manager.step_large_stations(game_hours_delta, rain_or_overcast)

	if ambient_audio != null and exterior_world != null:
		ambient_audio.train_speed_mps = exterior_world.speed_mps if exterior_world.motion_enabled else 0.0
		ambient_audio.target_speed_mps = float(locomotive_system.target_speed_kmh) / 3.6 if locomotive_system != null else 0.0
		ambient_audio.throttle_notch = int(locomotive_system.throttle_notch) if locomotive_system != null else 0
		ambient_audio.engine_running = bool(locomotive_system.engine_started) if (is_gameplay and locomotive_system != null) else (not is_gameplay)
		ambient_audio.engine_condition = float(locomotive_system.engine_condition) if locomotive_system != null else 100.0
		var wmode: String = str(exterior_world.weather_mode)
		ambient_audio.rain_intensity = (0.95 if wmode == "storm" else (0.14 if wmode == "snow" else 0.75)) if exterior_world.rain_enabled else 0.0
		ambient_audio.storm_intensity = (0.85 if wmode == "storm" else (0.30 if wmode == "snow" else 0.0)) if exterior_world.rain_enabled else 0.0
		ambient_audio.is_night = (day_night != null and day_night.get_phase_name() == "Night")
		ambient_audio.simulation_paused = (day_night != null and bool(day_night.paused))
		if railway_network != null:
			var cloc: Dictionary = railway_network.get_location(railway_network.current_location_id)
			ambient_audio.biome_id = str(cloc.get("biome_id", "dead_forest"))

	var is_away: bool = _is_active_survivor_away()
	if is_gameplay and active_survivor != null:
		var raining: bool = (exterior_world != null and exterior_world.rain_enabled)
		var night: bool = (day_night != null and day_night.get_phase_name() == "Night")
		if v060 != null:
			v060.step_v060(delta, tscale, game_hours_delta, raining, night)
		elif not is_away:
			active_survivor.step_controller(delta, tscale, raining, night)
		if not is_away:
			_update_pending_station_walk()
			_update_active_station_progress_ring()
			_check_contextual_stat_dialogue(delta)
			_update_destination_ring(delta)
		_refresh_survivor_action_ui()
		_ui_live_accum += delta
		if _ui_live_accum >= 0.35:
			_ui_live_accum = 0.0
			_refresh_contextual_journey_hud()
			_refresh_train_minimap()
			if locomotive_panel != null and locomotive_panel.visible:
				locomotive_panel.refresh_ui()
			if scavenging_panel != null and scavenging_panel.visible:
				scavenging_panel.refresh_live()
			if trading_panel != null and trading_panel.visible:
				trading_panel.refresh_ui()

	var in_25d_scavenge: bool = (v060 != null and bool(v060.is_playable_scavenge_active()))
	if not in_25d_scavenge:
		if train_pivot != null and exterior_world != null:
			var sway: Dictionary = exterior_world.get_carriage_sway()
			train_pivot.position = sway["offset"]
			train_pivot.rotation = sway["rot"]

		if camera_rig != null and camera_rig.camera != null:
			var cam_x: float = camera_rig.camera.position.x
			var half_w: float = camera_rig.get_visible_half_width()
			if exterior_world != null:
				if absf(cam_x - _last_cull_light_cam_x) > 0.08 or absf(half_w - _last_cull_light_half_w) > 0.08:
					_last_cull_light_cam_x = cam_x
					_last_cull_light_half_w = half_w
					exterior_world.cull_lights_for_camera(cam_x, half_w)
				exterior_world.set_camera_view(cam_x, half_w)
			if train_assembly != null:
				train_assembly.update_carriage_culling(cam_x, half_w, camera_rig.is_overview_active())

	if _dialogue_hide_timer > 0.0:
		_dialogue_hide_timer -= delta
		if _dialogue_hide_timer <= 0.0 and dialogue_panel != null:
			dialogue_panel.visible = false
	if _bubble_hide_timer > 0.0:
		_bubble_hide_timer -= delta
		if _bubble_hide_timer <= 0.0 and speech_bubble_panel != null:
			speech_bubble_panel.visible = false
	if _tooltip_timer > 0.0:
		_tooltip_timer -= delta
		if _tooltip_timer <= 0.0 and tooltip_panel != null:
			tooltip_panel.visible = false

	if is_gameplay and not in_25d_scavenge:
		_update_projected_markers()
		_update_survivor_floating_elements()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if radio_event_panel != null and radio_event_panel.visible:
			if narrative_events == null or not narrative_events.has_pending_event():
				radio_event_panel.close_panel()
		elif settings_menu != null and settings_menu.visible:
			settings_menu.close_menu()
		elif railway_map_panel != null and railway_map_panel.visible:
			railway_map_panel.close_map()
		elif locomotive_panel != null and locomotive_panel.visible:
			locomotive_panel.close_panel()
		elif station_panel != null and station_panel.visible:
			station_panel.close_panel()
		elif city_map_panel != null and city_map_panel.visible:
			city_map_panel.close_panel()
		elif scavenging_expedition_panel != null and scavenging_expedition_panel.visible:
			scavenging_expedition_panel.visible = false
			_on_modal_closed()
		elif trading_panel != null and trading_panel.visible:
			trading_panel.close_panel()
		elif scavenging_panel != null and scavenging_panel.visible:
			scavenging_panel.close_panel()
		elif settlement_panel != null and settlement_panel.visible:
			settlement_panel.close_panel()
		elif station_build_panel != null and station_build_panel.visible:
			station_build_panel.close_panel()
		elif construction_panel != null and construction_panel.visible:
			_on_build_placement_cancelled()
		elif night_prep_panel != null and night_prep_panel.visible:
			night_prep_panel.close_panel()
		elif inventory_panel != null and inventory_panel.visible:
			inventory_panel.close_inventory()
		elif journal_panel != null and journal_panel.visible:
			journal_panel.close_journal()
		elif v060 != null and bool(v060.is_playable_scavenge_active()):
			if v060.scavenge_hud != null and bool(v060.scavenge_hud.is_loot_overlay_open()):
				v060.scavenge_hud.close_loot_overlay()
			elif v060.scavenge_hud != null and v060.scavenge_hud.door_popover != null and v060.scavenge_hud.door_popover.visible:
				v060.scavenge_hud.close_door_popover()
			elif settings_menu != null:
				_open_settings("general")
		elif app_mode == AppMode.GAMEPLAY and not selected_station_id.is_empty():
			_close_station_card()
		elif app_mode == AppMode.GAMEPLAY and settings_menu != null:
			_open_settings("general")
		get_viewport().set_input_as_handled()


# =============================================================================
# MODE FLOW
# =============================================================================

func _enter_main_menu() -> void:
	app_mode = AppMode.MAIN_MENU
	if camera_rig != null:
		camera_rig.input_enabled = false
		camera_rig.reset_camera(true)
	if destination_ring != null: destination_ring.visible = false
	if gameplay_hud_root != null: gameplay_hud_root.visible = false
	if marker_container != null: marker_container.visible = false
	if character_select != null: character_select.visible = false
	if intro_sequence != null: intro_sequence.visible = false
	if night_prep_panel != null: night_prep_panel.visible = false
	if morning_report_panel != null: morning_report_panel.visible = false
	if railway_map_panel != null: railway_map_panel.visible = false
	if locomotive_panel != null: locomotive_panel.visible = false
	if station_panel != null: station_panel.visible = false
	if scavenging_panel != null: scavenging_panel.visible = false
	if radio_event_panel != null: radio_event_panel.visible = false
	if settlement_panel != null: settlement_panel.visible = false
	if station_build_panel != null: station_build_panel.visible = false
	if construction_panel != null: construction_panel.close_panel()
	if construction_manager != null: construction_manager.cancel_preview()
	if v060 != null:
		if bool(v060.is_playable_scavenge_active()):
			v060.scavenge_session._teardown_session_world()
		v060.close_v060_modals()
	if main_menu != null:
		main_menu.refresh_save_state()
		main_menu.visible = true
	if exterior_world != null:
		exterior_world.motion_enabled = true
		exterior_world.lock_biome_to_route = false
		exterior_world.set_station_environment("forest_siding", "dead_forest", false)
		exterior_world.lock_biome_to_route = false


func _on_new_game_requested() -> void:
	app_mode = AppMode.CHARACTER_SELECT
	main_menu.visible = false
	character_select.visible = true


func _on_character_confirmed(profile_id: String) -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		gs.set_qa_isolated_mode(false)
		gs.clear_save_for_new_game(profile_id)
	var profile := RosterData.get_profile_by_id(profile_id)
	var start_ids: Array = [profile_id]
	if character_select != null and "_partner_id" in character_select:
		var part_id := str(character_select._partner_id)
		if part_id != "" and part_id != profile_id:
			start_ids.append(part_id)
	_prepare_new_game_world(profile, start_ids)

	app_mode = AppMode.INTRO
	main_menu.visible = false
	character_select.visible = false
	intro_sequence.start_intro(profile)


func _close_all_gameplay_modals() -> void:
	_modal_event_queue.clear()
	_previous_modal_before_radio = ""
	_open_loco_on_arrival = false
	cancel_pending_station_walk(false)
	if manage_drawer_box != null: manage_drawer_box.visible = false
	if settings_menu != null: settings_menu.visible = false
	if inventory_panel != null: inventory_panel.visible = false
	if kitchen_panel != null: kitchen_panel.visible = false
	if radio_panel != null: radio_panel.visible = false
	if workbench_panel != null: workbench_panel.visible = false
	if medical_panel != null: medical_panel.visible = false
	if journal_panel != null: journal_panel.visible = false
	if night_prep_panel != null: night_prep_panel.visible = false
	if morning_report_panel != null: morning_report_panel.visible = false
	if railway_map_panel != null: railway_map_panel.visible = false
	if locomotive_panel != null: locomotive_panel.visible = false
	if station_panel != null: station_panel.visible = false
	if scavenging_panel != null: scavenging_panel.visible = false
	if radio_event_panel != null: radio_event_panel.visible = false
	if settlement_panel != null: settlement_panel.visible = false
	if station_build_panel != null: station_build_panel.visible = false
	if construction_panel != null: construction_panel.close_panel()
	if construction_manager != null: construction_manager.cancel_preview()
	if qa_debug_panel != null: qa_debug_panel.visible = false
	if v060 != null: v060.close_v060_modals()
	if ambient_audio != null and ambient_audio.has_method("stop_all_transient_audio"):
		ambient_audio.stop_all_transient_audio()


func _prepare_new_game_world(profile: Resource, starting_ids: Array = []) -> void:
	_close_all_gameplay_modals()
	day_night.reset_to_start()
	_last_phase_name = "Dawn"
	_travel_event_km_accum = 0.0
	inventory_system.reset_for_new_game(profile)
	journal_system.reset_for_new_game(profile)
	objective_tracker.reset()
	dialogue_system.configure_character(profile)
	dialogue_system.history.clear()
	dialogue_system.one_time_triggered.clear()
	railway_network.reset_for_new_game()
	scavenging_manager.reset_for_new_game(808080 if str(profile.id) == "tomasz_kowalski" else 909090)
	narrative_events.reset_for_new_game(505050 if str(profile.id) == "tomasz_kowalski" else 606060)
	settlement_manager.reset_for_new_game()
	night_cycle_manager.reset_for_new_game()
	_active_build_uid = ""
	_active_large_station_build_type = ""
	if train_assembly != null:
		train_assembly.import_custom_names({})
	if construction_manager != null:
		construction_manager.reset_for_new_game()
	if train_stations_manager != null:
		train_stations_manager.reset_for_new_game()
	if inventory_system != null:
		inventory_system.set_bonus_storage_capacity(0)

	locomotive_system.reset_for_new_game()
	exterior_world.set_synced_speed(0.0)
	exterior_world.set_headlights_enabled(true)
	var start_loc: Dictionary = railway_network.get_location(railway_network.current_location_id)
	exterior_world.set_station_environment(str(start_loc.get("type", "forest_siding")), str(start_loc.get("biome_id", "rail_infra")), true, str(railway_network.current_location_id))

	var party_ids := starting_ids if not starting_ids.is_empty() else [str(profile.id)]
	if v060 != null:
		active_survivor = v060.reset_for_new_game(party_ids)
		if active_survivor != null and survivor_name_tag != null:
			survivor_name_tag.text = str(active_survivor.profile.short_name)
	else:
		var lower: Dictionary = navigation.get_region("dd_lower")
		var start_x := (float(lower["min_x"]) + float(lower["max_x"])) * 0.5 - 1.4
		var start_pos := Vector3(start_x, float(lower["floor_y"]), float(lower["walk_z"]))
		_spawn_single_survivor(profile, "dd_lower", start_pos)
	if trading_manager != null:
		trading_manager.ensure_station_trader(str(railway_network.current_location_id), 1, railway_network, false)
	selected_car_id = "living_double_decker"
	if camera_rig != null:
		camera_rig.reset_camera(true)


func _on_intro_finished() -> void:
	intro_sequence.visible = false
	_enter_gameplay()
	_fire_dialogue("start_morning", 3, 20.0, true)
	_save_current_session()


func _on_continue_or_load_requested() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs == null or not gs.has_valid_save():
		return
	_close_all_gameplay_modals()
	var profile := RosterData.get_profile_by_id(gs.selected_character_id)
	day_night.set_time_state(gs.saved_day, gs.saved_hour)
	_skip_clock_frames_after_load = 1
	_last_phase_name = day_night.get_phase_name()
	_travel_event_km_accum = 0.0
	inventory_system.import_save_data(gs.saved_inventory)
	railway_network.import_save_data(gs.saved_railway_network)
	locomotive_system.import_save_data(gs.saved_locomotive)
	scavenging_manager.import_save_data(gs.saved_scavenging)
	narrative_events.import_save_data(gs.saved_narrative_events)
	settlement_manager.import_save_data(gs.saved_settlement)
	night_cycle_manager.import_save_data(gs.saved_night_cycle)
	objective_tracker.import_save_data(gs.saved_objectives)
	dialogue_system.configure_character(profile)
	dialogue_system.import_save_data(gs.saved_dialogue)
	journal_system.import_save_data(gs.saved_journal)
	_active_build_uid = ""
	_active_large_station_build_type = ""
	if train_assembly != null:
		train_assembly.import_custom_names(gs.saved_custom_carriage_names)
	if construction_manager != null:
		construction_manager.import_save_data(gs.saved_construction)
		inventory_system.set_bonus_storage_capacity(construction_manager.get_total_storage_bonus())
	if train_stations_manager != null:
		train_stations_manager.import_save_data(gs.saved_large_train_stations)
	if camera_rig != null and not gs.saved_camera_state.is_empty():
		camera_rig.import_camera_state(gs.saved_camera_state)

	if v060 != null:
		active_survivor = v060.import_v060_save_dict(gs)
		if active_survivor != null:
			dialogue_system.configure_character(active_survivor.profile)
			if survivor_name_tag != null:
				survivor_name_tag.text = str(active_survivor.profile.short_name)
			selected_car_id = active_survivor.current_car_id
		v060.sync_away_team_state(scavenging_manager.is_expedition_active(), scavenging_manager.active_expedition)
	else:
		var lower: Dictionary = navigation.get_region("dd_lower")
		var fallback := Vector3((float(lower["min_x"]) + float(lower["max_x"])) * 0.5, float(lower["floor_y"]), float(lower["walk_z"]))
		_spawn_single_survivor(profile, str(gs.saved_survivor.get("region_id", "dd_lower")), fallback)
		active_survivor.import_save_data(gs.saved_survivor)
		selected_car_id = active_survivor.current_car_id
		var away: bool = scavenging_manager.is_survivor_away()
		var exp_id := str(scavenging_manager.active_expedition.get("id", "")) if away else ""
		active_survivor.set_away_on_expedition(away, exp_id)
	var cur_loc: Dictionary = railway_network.get_location(railway_network.current_location_id)
	if locomotive_system.is_moving():
		var seg: Dictionary = locomotive_system.get_current_segment()
		exterior_world.set_station_environment("", str(seg.get("biome_id", cur_loc.get("biome_id", "rail_infra"))), false, "")
	else:
		exterior_world.set_station_environment(str(cur_loc.get("type", "forest_siding")), str(cur_loc.get("biome_id", "rail_infra")), true, str(railway_network.current_location_id))
	if exterior_world != null and exterior_world.has_method("import_travel_state") and not gs.saved_environment_state.is_empty():
		exterior_world.import_travel_state(gs.saved_environment_state)

	_enter_gameplay()
	_refresh_survivor_action_ui(true)
	if narrative_events.has_pending_event():
		_open_pending_radio_event()


func _enter_gameplay() -> void:
	app_mode = AppMode.GAMEPLAY
	if main_menu != null: main_menu.visible = false
	if character_select != null: character_select.visible = false
	if intro_sequence != null: intro_sequence.visible = false
	gameplay_hud_root.visible = true
	marker_container.visible = true
	if camera_rig != null:
		camera_rig.input_enabled = true
	if exterior_world != null:
		exterior_world.apply_day_night_lighting(day_night.get_lighting_state())
		exterior_world.set_synced_speed(locomotive_system.current_speed_mps)
		exterior_world.set_headlights_enabled(locomotive_system.headlights_on)
	_refresh_all_localized_ui()
	_refresh_clock_ui()
	_refresh_survivor_card_ui()
	_refresh_floor_filter_ui()
	_refresh_contextual_journey_hud()
	_apply_night_station_icon_contrast()


func _spawn_single_survivor(profile: Resource, start_region: String, start_pos: Vector3) -> void:
	if active_survivor != null and is_instance_valid(active_survivor):
		active_survivor.queue_free()
		active_survivor = null

	active_survivor = SurvivorControllerScript.new()
	train_pivot.add_child(active_survivor)
	active_survivor.initialize_survivor(profile, navigation, start_region, start_pos)
	active_survivor.stats_changed.connect(_refresh_survivor_card_ui)
	active_survivor.activity_state_changed.connect(func(_st: int) -> void: _refresh_survivor_action_ui(true))
	active_survivor.action_completed.connect(_on_survivor_action_completed)
	active_survivor.action_cancelled.connect(_on_survivor_action_cancelled)
	active_survivor.region_changed.connect(_on_survivor_region_changed)
	active_survivor.sleep_time_tick.connect(_on_sleep_time_tick)
	if ambient_audio != null:
		active_survivor.sfx_requested.connect(ambient_audio.play_sfx)
		if ambient_audio.has_method("play_footstep"):
			active_survivor.footstep_triggered.connect(ambient_audio.play_footstep)
		if ambient_audio.has_method("play_action_phase"):
			active_survivor.action_audio_phase.connect(ambient_audio.play_action_phase)
	if survivor_name_tag != null:
		survivor_name_tag.text = str(profile.short_name)


# =============================================================================
# CORE SYSTEMS & 3D SCENE
# =============================================================================

func _build_core_systems() -> void:
	day_night = DayNightCycleScript.new()
	day_night.name = "DayNightCycle"
	add_child(day_night)
	day_night.time_updated.connect(func(_d: int, _h: float, _p: String) -> void: _refresh_clock_ui())
	day_night.day_changed.connect(_on_new_day_started)

	locomotive_system = LocomotiveSystemScript.new()
	locomotive_system.name = "LocomotiveSystem"
	add_child(locomotive_system)
	locomotive_system.telemetry_changed.connect(func(_st: Dictionary) -> void: _refresh_clock_ui())
	locomotive_system.headlights_changed.connect(func(enabled: bool) -> void:
		if exterior_world != null:
			exterior_world.set_headlights_enabled(enabled)
	)
	locomotive_system.arrived_at_location.connect(_on_loco_arrived)
	locomotive_system.segment_entered.connect(_on_loco_segment_entered)
	locomotive_system.travel_incident.connect(_on_loco_incident)
	locomotive_system.travel_distance_tick.connect(_on_loco_distance_tick)

	railway_network = RailwayNetworkManagerScript.new()
	railway_network.name = "RailwayNetworkManager"
	add_child(railway_network)

	scavenging_manager = ScavengingManagerScript.new()
	scavenging_manager.name = "ScavengingManager"
	add_child(scavenging_manager)
	scavenging_manager.expedition_started.connect(_on_expedition_started)
	scavenging_manager.expedition_radio_trigger.connect(_on_expedition_radio_trigger)
	scavenging_manager.expedition_completed.connect(_on_expedition_completed)

	narrative_events = NarrativeEventEngineScript.new()
	narrative_events.name = "NarrativeEventEngine"
	add_child(narrative_events)

	settlement_manager = SettlementManagerScript.new()
	settlement_manager.name = "SettlementManager"
	add_child(settlement_manager)

	_journey_balance = JourneyBalanceScript.new()

	navigation = TrainNavigationScript.new()
	navigation.name = "TrainNavigation"
	add_child(navigation)

	inventory_system = InventorySystemScript.new()
	inventory_system.name = "InventorySystem"
	add_child(inventory_system)

	dialogue_system = DialogueSystemScript.new()
	dialogue_system.name = "DialogueSystem"
	add_child(dialogue_system)
	dialogue_system.dialogue_displayed.connect(_on_dialogue_displayed)

	journal_system = JournalSystemScript.new()
	journal_system.name = "JournalSystem"
	add_child(journal_system)

	objective_tracker = ObjectiveTrackerScript.new()
	objective_tracker.name = "ObjectiveTracker"
	add_child(objective_tracker)
	objective_tracker.objectives_changed.connect(func(txt: String) -> void:
		if objective_label != null:
			if city_manager != null and railway_network != null:
				objective_label.text = objective_tracker.format_with_city_status(city_manager, railway_network, locomotive_system, inventory_system, scavenging_manager)
			else:
				objective_label.text = txt
	)

	night_cycle_manager = NightCycleManagerScript.new()
	night_cycle_manager.name = "NightCycleManager"
	add_child(night_cycle_manager)

	ambient_audio = AmbientAudioScript.new()
	ambient_audio.name = "AmbientAudio"
	add_child(ambient_audio)


func _build_3d_scene() -> void:
	exterior_world = ExteriorWorldScript.new()
	exterior_world.name = "ExteriorWorld"
	add_child(exterior_world)

	train_pivot = Node3D.new()
	train_pivot.name = "TrainPivot"
	add_child(train_pivot)

	train_assembly = TrainAssemblyScript.new()
	train_assembly.name = "TrainAssembly"
	train_pivot.add_child(train_assembly)
	train_assembly.assemble_default_train()

	exterior_world.configure_for_train_assembly(train_assembly)
	navigation.configure_from_train_assembly(train_assembly)

	construction_manager = ConstructionManagerScript.new()
	construction_manager.name = "ConstructionManager"
	train_pivot.add_child(construction_manager)
	construction_manager.bind_systems(train_assembly, navigation, inventory_system)
	construction_manager.station_created.connect(_on_dynamic_station_created)
	construction_manager.station_removed.connect(_on_dynamic_station_removed)
	construction_manager.furniture_changed.connect(_on_furniture_changed)
	construction_manager.production_ready.connect(_on_furniture_production_ready)

	train_stations_manager = TrainStationsManagerScript.new()
	train_stations_manager.name = "TrainStationsManager"
	train_pivot.add_child(train_stations_manager)
	train_stations_manager.bind_systems(train_assembly, navigation, inventory_system)
	train_stations_manager.station_created.connect(_on_dynamic_station_created)
	train_stations_manager.station_removed.connect(_on_dynamic_station_removed)
	train_stations_manager.large_stations_changed.connect(func() -> void:
		if utilities_manager != null:
			utilities_manager.large_stove_heat_bonus_c = float(train_stations_manager.get_cabin_heat_bonus_c())
	)
	train_stations_manager.station_notification.connect(func(m_vi: String, m_en: String) -> void:
		var is_vi := TranslationServer.get_locale().begins_with("vi")
		_show_notification(m_vi if is_vi else m_en)
	)

	# Grounded destination feedback ring on floor tap
	destination_ring = MeshInstance3D.new()
	destination_ring.name = "DestinationRing"
	var dt := TorusMesh.new()
	dt.inner_radius = 0.16
	dt.outer_radius = 0.21
	dt.rings = 18
	dt.ring_segments = 8
	destination_ring.mesh = dt
	var dmat := StandardMaterial3D.new()
	dmat.albedo_color = Color(0.92, 0.90, 0.84, 0.85)
	dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	destination_ring.material_override = dmat
	destination_ring.visible = false
	train_pivot.add_child(destination_ring)

	camera_rig = CameraRigScript.new()
	camera_rig.name = "CameraRig"
	add_child(camera_rig)
	var living_cx: float = train_assembly.get_car_bounds("living_double_decker").get_center().x
	camera_rig.configure_for_train(train_assembly.get_combined_bounds(), living_cx)
	camera_rig.viewport_tapped.connect(_on_viewport_tapped)


# =============================================================================
# 21 INTERACTION POINTS WITH PHYSICAL ANCHORS
# =============================================================================

func _build_interaction_points() -> void:
	var dd_bounds: AABB = train_assembly.get_car_bounds("living_double_decker")
	var loco_bounds: AABB = train_assembly.get_car_bounds("locomotive")

	var dd_cx := dd_bounds.get_center().x
	var dd_len := dd_bounds.size.x
	var lower_y := float(navigation.get_region("dd_lower").get("floor_y", 1.24))
	var upper_y := float(navigation.get_region("dd_upper").get("floor_y", 2.90))
	var dd_walk_z := float(navigation.get_region("dd_lower").get("walk_z", 1.17))

	var loco_cx := loco_bounds.get_center().x
	var loco_len := loco_bounds.size.x
	var loco_y := float(navigation.get_region("loco_deck").get("floor_y", 1.64))
	var loco_walk_z := float(navigation.get_region("loco_deck").get("walk_z", 0.99))

	var defs: Array[Dictionary] = [
		# --- UPPER FLOOR (2F) ---
		{
			"id": "dd_sleeping", "name_key": "ST_SLEEPING", "desc_key": "ST_SLEEPING_DESC", "icon": "sleep",
			"car_id": "living_double_decker", "region_id": "dd_upper", "floor": 1, "category": "rest",
			"actions": ["Sleep (Restore Energy)"],
			"position": Vector3(dd_cx - dd_len * 0.32, upper_y + 0.55, 0.35),
			"approach_point": Vector3(dd_cx - dd_len * 0.32, upper_y, dd_walk_z),
			"exit_point": Vector3(dd_cx - dd_len * 0.32, upper_y, dd_walk_z),
			# Directly on top of the visible lower bunk mattress (horizontal supine orientation)
			"sleep_point": Vector3(dd_cx - dd_len * 0.32, upper_y + 0.28, 0.56),
			"facing_yaw": PI * 0.5,
			"hitbox_size": Vector3(1.85, 1.35, 1.6), "marker_offset": Vector3(0.0, 0.45, 0.85),
		},
		{
			"id": "dd_personal_storage", "name_key": "ST_LOCKERS", "desc_key": "ST_LOCKERS_DESC", "icon": "inventory",
			"car_id": "living_double_decker", "region_id": "dd_upper", "floor": 1, "category": "storage",
			"actions": ["Open Inventory"],
			"position": Vector3(dd_cx - dd_len * 0.19, upper_y + 0.60, 0.35),
			"approach_point": Vector3(dd_cx - dd_len * 0.19, upper_y, dd_walk_z),
			"action_point": Vector3(dd_cx - dd_len * 0.19, upper_y, dd_walk_z - 0.12),
			"exit_point": Vector3(dd_cx - dd_len * 0.19, upper_y, dd_walk_z),
			"facing_yaw": PI * 0.95,
			"hitbox_size": Vector3(1.15, 1.35, 1.6), "marker_offset": Vector3(0.0, 0.48, 0.85),
		},
		{
			"id": "dd_resting", "name_key": "ST_SOFA", "desc_key": "ST_SOFA_DESC", "icon": "rest",
			"car_id": "living_double_decker", "region_id": "dd_upper", "floor": 1, "category": "morale",
			"actions": ["Rest on Sofa"],
			"position": Vector3(dd_cx - dd_len * 0.01, upper_y + 0.52, 0.35),
			"approach_point": Vector3(dd_cx - dd_len * 0.01, upper_y, dd_walk_z),
			"exit_point": Vector3(dd_cx - dd_len * 0.01, upper_y, dd_walk_z),
			# Physically seated on the visible sofa cushion facing slightly toward the camera
			"sit_point": Vector3(dd_cx - dd_len * 0.01, upper_y + 0.02, 0.64),
			"facing_yaw": 0.22,
			"hitbox_size": Vector3(2.25, 1.25, 1.6), "marker_offset": Vector3(0.0, 0.48, 0.85),
		},
		{
			"id": "dd_radio", "name_key": "ST_RADIO", "desc_key": "ST_RADIO_DESC", "icon": "radio",
			"car_id": "living_double_decker", "region_id": "dd_upper", "floor": 1, "category": "comms",
			"actions": ["Receive Transmissions"],
			"position": Vector3(dd_cx + dd_len * 0.22, upper_y + 0.58, 0.35),
			"approach_point": Vector3(dd_cx + dd_len * 0.22, upper_y, dd_walk_z),
			"action_point": Vector3(dd_cx + dd_len * 0.22, upper_y, dd_walk_z - 0.14),
			"exit_point": Vector3(dd_cx + dd_len * 0.22, upper_y, dd_walk_z),
			"facing_yaw": PI * 0.92,
			"hitbox_size": Vector3(1.55, 1.30, 1.6), "marker_offset": Vector3(0.0, 0.50, 0.85),
		},
		{
			"id": "dd_observation", "name_key": "ST_LOOKOUT", "desc_key": "ST_LOOKOUT_DESC", "icon": "observe",
			"car_id": "living_double_decker", "region_id": "dd_upper", "floor": 1, "category": "recon",
			"actions": ["Observe Exterior"],
			"position": Vector3(dd_cx + dd_len * 0.36, upper_y + 0.58, 0.35),
			"approach_point": Vector3(dd_cx + dd_len * 0.36, upper_y, dd_walk_z),
			"exit_point": Vector3(dd_cx + dd_len * 0.36, upper_y, dd_walk_z),
			"facing_yaw": PI * 0.72,
			"hitbox_size": Vector3(1.40, 1.30, 1.6), "marker_offset": Vector3(0.0, 0.48, 0.85),
		},

		# --- LOWER FLOOR (1F) ---
		{
			"id": "dd_door_rear", "name_key": "ST_DOOR_REAR", "desc_key": "ST_DOOR_REAR_DESC", "icon": "door",
			"car_id": "living_double_decker", "region_id": "dd_lower", "floor": 0, "category": "door",
			"actions": ["Inspect Door Security"],
			"position": Vector3(dd_cx - dd_len * 0.45, lower_y + 0.72, 0.45),
			"approach_point": Vector3(dd_cx - dd_len * 0.43, lower_y, dd_walk_z),
			"exit_point": Vector3(dd_cx - dd_len * 0.43, lower_y, dd_walk_z),
			"facing_yaw": -PI * 0.5,
			"hitbox_size": Vector3(1.05, 1.65, 1.6), "marker_offset": Vector3(0.0, 0.42, 0.85),
		},
		{
			"id": "dd_kitchen", "name_key": "ST_KITCHEN", "desc_key": "ST_KITCHEN_DESC", "icon": "cook",
			"car_id": "living_double_decker", "region_id": "dd_lower", "floor": 0, "category": "cooking",
			"actions": ["Cook Hot Meal", "Boil Rainwater"],
			"position": Vector3(dd_cx - dd_len * 0.31, lower_y + 0.62, 0.35),
			"approach_point": Vector3(dd_cx - dd_len * 0.31, lower_y, dd_walk_z),
			"action_point": Vector3(dd_cx - dd_len * 0.31, lower_y, dd_walk_z - 0.16),
			"exit_point": Vector3(dd_cx - dd_len * 0.31, lower_y, dd_walk_z),
			"facing_yaw": PI * 0.94,
			"hitbox_size": Vector3(1.75, 1.35, 1.6), "marker_offset": Vector3(0.0, 0.42, 0.85),
		},
		{
			"id": "dd_dining", "name_key": "ST_DINING", "desc_key": "ST_DINING_DESC", "icon": "eat",
			"car_id": "living_double_decker", "region_id": "dd_lower", "floor": 0, "category": "dining",
			"actions": ["Eat Meal", "Drink Water"],
			"position": Vector3(dd_cx - dd_len * 0.12, lower_y + 0.58, 0.35),
			"approach_point": Vector3(dd_cx - dd_len * 0.12, lower_y, dd_walk_z),
			"action_point": Vector3(dd_cx - dd_len * 0.12, lower_y, dd_walk_z - 0.10),
			"exit_point": Vector3(dd_cx - dd_len * 0.12, lower_y, dd_walk_z),
			"facing_yaw": PI * 0.82,
			"hitbox_size": Vector3(1.85, 1.30, 1.6), "marker_offset": Vector3(0.0, 0.44, 0.85),
		},
		{
			"id": "dd_staircase", "name_key": "ST_STAIRS", "desc_key": "ST_STAIRS_DESC", "icon": "stairs",
			"car_id": "living_double_decker", "region_id": "dd_lower", "floor": 0, "category": "stairs",
			"actions": ["Go to Upper Floor (2F)", "Go to Lower Floor (1F)"],
			"position": Vector3(dd_cx + dd_len * 0.03, lower_y + 0.95, 0.35),
			"approach_point": Vector3(dd_cx + dd_len * 0.03, lower_y, dd_walk_z),
			"exit_point": Vector3(dd_cx + dd_len * 0.03, lower_y, dd_walk_z),
			"hitbox_size": Vector3(1.15, 1.75, 1.5), "marker_offset": Vector3(0.0, 0.55, 0.85),
		},
		{
			"id": "dd_resource_storage", "name_key": "ST_STORAGE", "desc_key": "ST_STORAGE_DESC", "icon": "storage",
			"car_id": "living_double_decker", "region_id": "dd_lower", "floor": 0, "category": "storage",
			"actions": ["Open Inventory", "Audit Food & Water"],
			"position": Vector3(dd_cx + dd_len * 0.14, lower_y + 0.65, 0.35),
			"approach_point": Vector3(dd_cx + dd_len * 0.14, lower_y, dd_walk_z),
			"exit_point": Vector3(dd_cx + dd_len * 0.14, lower_y, dd_walk_z),
			"facing_yaw": PI * 0.94,
			"hitbox_size": Vector3(1.15, 1.40, 1.6), "marker_offset": Vector3(0.0, 0.45, 0.85),
		},
		{
			"id": "dd_workbench", "name_key": "ST_WORKBENCH", "desc_key": "ST_WORKBENCH_DESC", "icon": "craft",
			"car_id": "living_double_decker", "region_id": "dd_lower", "floor": 0, "category": "crafting",
			"actions": ["Craft Mechanical Parts", "Maintain Tools"],
			"position": Vector3(dd_cx + dd_len * 0.27, lower_y + 0.65, 0.35),
			"approach_point": Vector3(dd_cx + dd_len * 0.27, lower_y, dd_walk_z),
			"action_point": Vector3(dd_cx + dd_len * 0.27, lower_y, dd_walk_z - 0.16),
			"exit_point": Vector3(dd_cx + dd_len * 0.27, lower_y, dd_walk_z),
			"facing_yaw": PI * 0.95,
			"hitbox_size": Vector3(1.85, 1.40, 1.6), "marker_offset": Vector3(0.0, 0.45, 0.85),
		},
		{
			"id": "dd_medical", "name_key": "ST_MEDICAL", "desc_key": "ST_MEDICAL_DESC", "icon": "medical",
			"car_id": "living_double_decker", "region_id": "dd_lower", "floor": 0, "category": "medical",
			"actions": ["Use Medicine"],
			"position": Vector3(dd_cx + dd_len * 0.39, lower_y + 0.65, 0.35),
			"approach_point": Vector3(dd_cx + dd_len * 0.39, lower_y, dd_walk_z),
			"exit_point": Vector3(dd_cx + dd_len * 0.39, lower_y, dd_walk_z),
			"facing_yaw": PI * 0.92,
			"hitbox_size": Vector3(1.10, 1.40, 1.6), "marker_offset": Vector3(0.0, 0.45, 0.85),
		},
		{
			"id": "dd_door_front", "name_key": "ST_GANGWAY", "desc_key": "ST_GANGWAY_DESC", "icon": "door",
			"car_id": "living_double_decker", "region_id": "dd_lower", "floor": 0, "category": "door",
			"actions": ["Cross to Locomotive"],
			"position": Vector3(dd_cx + dd_len * 0.46, lower_y + 0.72, 0.45),
			"approach_point": Vector3(dd_cx + dd_len * 0.44, lower_y, dd_walk_z),
			"exit_point": Vector3(dd_cx + dd_len * 0.44, lower_y, dd_walk_z),
			"facing_yaw": PI * 0.5,
			"hitbox_size": Vector3(0.95, 1.65, 1.6), "marker_offset": Vector3(0.0, 0.42, 0.85),
		},

		# --- DIESEL LOCOMOTIVE ---
		{
			"id": "loco_power_dist", "name_key": "ST_POWER", "desc_key": "ST_POWER_DESC", "icon": "electric",
			"car_id": "locomotive", "region_id": "loco_deck", "floor": 0, "category": "electrical",
			"actions": ["Inspect Power"],
			"position": Vector3(loco_cx - loco_len * 0.36, loco_y + 0.72, 0.35),
			"approach_point": Vector3(loco_cx - loco_len * 0.36, loco_y, loco_walk_z),
			"exit_point": Vector3(loco_cx - loco_len * 0.36, loco_y, loco_walk_z),
			"hitbox_size": Vector3(1.30, 1.50, 1.5), "marker_offset": Vector3(0.0, 0.55, 0.75),
		},
		{
			"id": "loco_electrical", "name_key": "ST_ELECTRICAL", "desc_key": "ST_ELECTRICAL_DESC", "icon": "electric",
			"car_id": "locomotive", "region_id": "loco_deck", "floor": 0, "category": "electrical",
			"actions": ["Inspect Electrical", "Stabilize Grid"],
			"position": Vector3(loco_cx - loco_len * 0.24, loco_y + 0.72, 0.35),
			"approach_point": Vector3(loco_cx - loco_len * 0.24, loco_y, loco_walk_z),
			"exit_point": Vector3(loco_cx - loco_len * 0.24, loco_y, loco_walk_z),
			"hitbox_size": Vector3(1.40, 1.50, 1.5), "marker_offset": Vector3(0.0, 0.55, 0.75),
		},
		{
			"id": "loco_diesel_engine", "name_key": "ST_ENGINE", "desc_key": "ST_ENGINE_DESC", "icon": "repair",
			"car_id": "locomotive", "region_id": "loco_deck", "floor": 0, "category": "engine",
			"actions": ["Inspect Engine", "Repair Engine"],
			"position": Vector3(loco_cx - loco_len * 0.04, loco_y + 0.72, 0.35),
			"approach_point": Vector3(loco_cx - loco_len * 0.04, loco_y, loco_walk_z),
			"action_point": Vector3(loco_cx - loco_len * 0.04, loco_y, loco_walk_z - 0.12),
			"exit_point": Vector3(loco_cx - loco_len * 0.04, loco_y, loco_walk_z),
			"facing_yaw": PI * 0.94,
			"hitbox_size": Vector3(2.35, 1.55, 1.5), "marker_offset": Vector3(0.0, 0.62, 0.75),
		},
		{
			"id": "loco_maintenance", "name_key": "ST_MAINT", "desc_key": "ST_MAINT_DESC", "icon": "repair",
			"car_id": "locomotive", "region_id": "loco_deck", "floor": 0, "category": "maintenance",
			"actions": ["Service Engine"],
			"position": Vector3(loco_cx + loco_len * 0.09, loco_y + 0.70, 0.35),
			"approach_point": Vector3(loco_cx + loco_len * 0.09, loco_y, loco_walk_z),
			"exit_point": Vector3(loco_cx + loco_len * 0.09, loco_y, loco_walk_z),
			"hitbox_size": Vector3(1.25, 1.45, 1.5), "marker_offset": Vector3(0.0, 0.55, 0.75),
		},
		{
			"id": "loco_fuel_monitor", "name_key": "ST_FUEL", "desc_key": "ST_FUEL_DESC", "icon": "fuel",
			"car_id": "locomotive", "region_id": "loco_deck", "floor": 0, "category": "fuel",
			"actions": ["Check Fuel", "Refuel (+50L)"],
			"position": Vector3(loco_cx + loco_len * 0.20, loco_y + 0.72, 0.35),
			"approach_point": Vector3(loco_cx + loco_len * 0.20, loco_y, loco_walk_z),
			"exit_point": Vector3(loco_cx + loco_len * 0.20, loco_y, loco_walk_z),
			"hitbox_size": Vector3(1.30, 1.50, 1.5), "marker_offset": Vector3(0.0, 0.55, 0.75),
		},
		{
			"id": "loco_driver_cabin", "name_key": "ST_CABIN", "desc_key": "ST_CABIN_DESC", "icon": "engine",
			"car_id": "locomotive", "region_id": "loco_deck", "floor": 0, "category": "cabin",
			"actions": ["Locomotive Controls", "Open Railway Map", "Start Train", "Stop Train"],
			"position": Vector3(loco_cx + loco_len * 0.31, loco_y + 0.70, 0.35),
			"approach_point": Vector3(loco_cx + loco_len * 0.31, loco_y, loco_walk_z),
			"exit_point": Vector3(loco_cx + loco_len * 0.31, loco_y, loco_walk_z),
			"facing_yaw": PI * 0.5,
			"hitbox_size": Vector3(1.25, 1.55, 1.5), "marker_offset": Vector3(0.0, 0.58, 0.75),
		},
		{
			"id": "loco_train_controls", "name_key": "ST_CONTROLS", "desc_key": "ST_CONTROLS_DESC", "icon": "engine",
			"car_id": "locomotive", "region_id": "loco_deck", "floor": 0, "category": "controls",
			"actions": ["Locomotive Controls", "Open Railway Map", "Start / Throttle +", "Apply Brakes"],
			"position": Vector3(loco_cx + loco_len * 0.38, loco_y + 0.72, 0.35),
			"approach_point": Vector3(loco_cx + loco_len * 0.36, loco_y, loco_walk_z),
			"exit_point": Vector3(loco_cx + loco_len * 0.36, loco_y, loco_walk_z),
			"facing_yaw": PI * 0.5,
			"hitbox_size": Vector3(1.00, 1.45, 1.5), "marker_offset": Vector3(0.0, 0.50, 0.75),
		},
		{
			"id": "loco_headlights", "name_key": "ST_HEADLIGHTS", "desc_key": "ST_HEADLIGHTS_DESC", "icon": "observe",
			"car_id": "locomotive", "region_id": "loco_deck", "floor": 0, "category": "headlights",
			"actions": ["Toggle Headlights"],
			"position": Vector3(loco_cx + loco_len * 0.44, loco_y + 1.05, 0.35),
			"approach_point": Vector3(loco_cx + loco_len * 0.38, loco_y, loco_walk_z),
			"exit_point": Vector3(loco_cx + loco_len * 0.38, loco_y, loco_walk_z),
			"facing_yaw": PI * 0.5,
			"hitbox_size": Vector3(0.85, 1.25, 1.5), "marker_offset": Vector3(0.0, 0.45, 0.75),
		},
	]

	for cfg in defs:
		cfg["name"] = str(cfg["name_key"])
		cfg["description"] = str(cfg["desc_key"])
		var st: Node3D = InteractableStationScript.new()
		st.setup(cfg)
		train_pivot.add_child(st)
		stations[st.station_id] = st
		navigation.register_station_waypoint(st.station_id, st.approach_point, st.region_id)


func _build_post_process_layer() -> void:
	post_layer = CanvasLayer.new()
	post_layer.name = "AtmosphericPostLayer"
	post_layer.layer = 5
	add_child(post_layer)

	post_rect = ColorRect.new()
	post_rect.name = "PostGradeRect"
	post_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	post_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	post_material = ShaderMaterial.new()
	post_material.shader = AtmosphericPostShader
	post_rect.material = post_material
	post_layer.add_child(post_rect)

	vignette_light_rect = ColorRect.new()
	vignette_light_rect.name = "AtmosphericVignetteOverlay"
	vignette_light_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vignette_light_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vignette_light_material = ShaderMaterial.new()
	vignette_light_material.shader = AtmosphericVignetteLightShader
	vignette_light_rect.material = vignette_light_material
	vignette_light_rect.visible = true
	post_layer.add_child(vignette_light_rect)


func _get_icon(icon_name: String) -> Texture2D:
	if _icon_cache.has(icon_name):
		return _icon_cache[icon_name]
	if IconDB.has_station_icon(icon_name):
		var st_tex: Texture2D = IconDB.get_station_icon(icon_name)
		_icon_cache[icon_name] = st_tex
		return st_tex
	var path := "res://assets/icons/interactions/icon_%s.png" % icon_name
	var tex: Texture2D = load(path) as Texture2D if ResourceLoader.exists(path) else null
	_icon_cache[icon_name] = tex
	return tex


func _get_hud_icon(icon_name: String) -> Texture2D:
	var k := "hud_" + icon_name
	if _icon_cache.has(k):
		return _icon_cache[k]
	var path := "res://assets/icons/hud/%s.png" % icon_name
	var tex: Texture2D = load(path) as Texture2D if ResourceLoader.exists(path) else null
	_icon_cache[k] = tex
	return tex


# =============================================================================
# REFERENCE-INSPIRED DISTRESSED SURVIVAL HUD (V0.4.3)
# =============================================================================

func _build_ui_layers() -> void:
	hud_layer = CanvasLayer.new()
	hud_layer.name = "HUDLayer"
	hud_layer.layer = 10
	add_child(hud_layer)

	marker_container = Control.new()
	marker_container.name = "ProjectedMarkers"
	marker_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	marker_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_layer.add_child(marker_container)

	_build_carriage_badges()
	_build_circular_station_markers()
	_build_survivor_floating_elements()

	gameplay_hud_root = Control.new()
	gameplay_hud_root.name = "GameplayHUDRoot"
	gameplay_hud_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	gameplay_hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_layer.add_child(gameplay_hud_root)

	hud_margin = MarginContainer.new()
	hud_margin.name = "HUDMargin"
	hud_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gameplay_hud_root.add_child(hud_margin)

	var root_vbox := VBoxContainer.new()
	root_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_margin.add_child(root_vbox)

	# --- TOP ROW: Top-Left Aged Paper Strip + Controls | Top-Right Speed & Settings ---
	var top_bar := HBoxContainer.new()
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_theme_constant_override("separation", 10)
	root_vbox.add_child(top_bar)

	# TOP-LEFT: Unified Dark Gunmetal Steel Header (`NGÀY 1 • 06:38 • +12°C • Bãi Ray Krasny • Dọn 0/6` + subtitle)
	var left_col := VBoxContainer.new()
	left_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_col.add_theme_constant_override("separation", 5)
	top_bar.add_child(left_col)

	top_left_paper_strip = _make_torn_paper_top_strip()
	top_left_paper_strip.name = "GunmetalTopHeaderStrip"
	top_left_paper_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_col.add_child(top_left_paper_strip)

	var pv := VBoxContainer.new()
	pv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pv.add_theme_constant_override("separation", 2)
	top_left_paper_strip.add_child(pv)

	var paper_row := HBoxContainer.new()
	paper_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paper_row.add_theme_constant_override("separation", 7)
	pv.add_child(paper_row)

	day_short_label = Label.new()
	day_short_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	day_short_label.add_theme_font_size_override("font_size", UITheme.FONT_BODY)
	day_short_label.add_theme_color_override("font_color", UITheme.COLOR_TEXT_PRIMARY)
	paper_row.add_child(day_short_label)

	var dot1 := Label.new()
	dot1.text = "•"
	dot1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dot1.add_theme_font_size_override("font_size", UITheme.FONT_LABEL)
	dot1.add_theme_color_override("font_color", UITheme.COLOR_TEXT_MUTED)
	paper_row.add_child(dot1)

	day_clock_label = Label.new()
	day_clock_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	day_clock_label.add_theme_font_size_override("font_size", UITheme.FONT_SUBTITLE)
	day_clock_label.add_theme_color_override("font_color", Color(1.0, 0.90, 0.66))
	paper_row.add_child(day_clock_label)

	var dot2 := Label.new()
	dot2.text = "•"
	dot2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dot2.add_theme_font_size_override("font_size", UITheme.FONT_LABEL)
	dot2.add_theme_color_override("font_color", UITheme.COLOR_TEXT_MUTED)
	paper_row.add_child(dot2)

	temp_label = Label.new()
	temp_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	temp_label.add_theme_font_size_override("font_size", UITheme.FONT_BODY)
	temp_label.add_theme_color_override("font_color", UITheme.COLOR_AMBER)
	paper_row.add_child(temp_label)

	var dot3 := Label.new()
	dot3.text = "•"
	dot3.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dot3.add_theme_font_size_override("font_size", UITheme.FONT_LABEL)
	dot3.add_theme_color_override("font_color", UITheme.COLOR_TEXT_MUTED)
	paper_row.add_child(dot3)

	header_city_summary_label = Label.new()
	header_city_summary_label.name = "HeaderCitySummaryLabel"
	header_city_summary_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header_city_summary_label.add_theme_font_size_override("font_size", UITheme.FONT_BODY)
	header_city_summary_label.add_theme_color_override("font_color", UITheme.COLOR_TEXT_PRIMARY)
	paper_row.add_child(header_city_summary_label)

	weather_temp_label = Label.new()
	weather_temp_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	weather_temp_label.add_theme_font_size_override("font_size", UITheme.FONT_SMALL)
	weather_temp_label.add_theme_color_override("font_color", UITheme.COLOR_TEXT_SECONDARY)
	pv.add_child(weather_temp_label)

	# V0.8.8 Pillar 6.1: Crisp Monochrome Diesel Fuel & Next-City Route Requirement Bar
	hud_fuel_strip_panel = PanelContainer.new()
	hud_fuel_strip_panel.name = "TrainHUDFuelRouteStrip"
	hud_fuel_strip_panel.add_theme_stylebox_override("panel", UITheme.make_monochrome_panel(10, 6, 2, UITheme.COLOR_BORDER_ASH, UITheme.COLOR_GUNMETAL_HEADER))
	hud_fuel_strip_panel.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			_open_locomotive_panel()
	)
	left_col.add_child(hud_fuel_strip_panel)

	var fuel_h := HBoxContainer.new()
	fuel_h.add_theme_constant_override("separation", 8)
	fuel_h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_fuel_strip_panel.add_child(fuel_h)

	fuel_h.add_child(IconDB.make_icon_rect("diesel_can", 24.0))

	var fuel_v := VBoxContainer.new()
	fuel_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fuel_v.add_theme_constant_override("separation", 3)
	fuel_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fuel_h.add_child(fuel_v)

	hud_fuel_label = Label.new()
	hud_fuel_label.name = "TrainHUDFuelRouteLabel"
	hud_fuel_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UITheme.style_label(hud_fuel_label, UITheme.FONT_TINY, UITheme.COLOR_TEXT_PRIMARY, true)
	fuel_v.add_child(hud_fuel_label)

	hud_fuel_bar = ProgressBar.new()
	hud_fuel_bar.name = "TrainHUDFuelRouteBar"
	hud_fuel_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_fuel_bar.max_value = 400.0
	hud_fuel_bar.value = 160.0
	UITheme.style_monochrome_progress_bar(hud_fuel_bar, true, Vector2(280.0, 6.0))
	fuel_v.add_child(hud_fuel_bar)

	# Restrained contextual Engine Idling Warning chip (shown only when stopped + engine running + burning fuel)
	engine_idle_warn_btn = _make_minimal_btn("", Vector2(210, 30))
	engine_idle_warn_btn.name = "EngineIdleWarningButton"
	engine_idle_warn_btn.visible = false
	engine_idle_warn_btn.add_theme_color_override("font_color", UITheme.COLOR_AMBER)
	engine_idle_warn_btn.pressed.connect(_open_locomotive_panel)
	left_col.add_child(engine_idle_warn_btn)

	# Quick Icon-Button Row: [Bản đồ khu phố], [Quản lý], [Mục tiêu]
	var quick_left_row := HBoxContainer.new()
	quick_left_row.name = "QuickLeftActionRow"
	quick_left_row.add_theme_constant_override("separation", 6)
	left_col.add_child(quick_left_row)

	quick_city_map_btn = _make_minimal_btn(tr("HUD_QUICK_CITY_MAP"), Vector2(142, 38))
	quick_city_map_btn.name = "QuickCityMapButton"
	quick_city_map_btn.icon = _get_icon("observe")
	quick_city_map_btn.expand_icon = true
	UITheme.style_tactile_button(quick_city_map_btn, UITheme.FONT_SMALL, false, true, 6, 10, 5)
	quick_city_map_btn.pressed.connect(func() -> void:
		if v060 != null:
			if locomotive_system != null and not bool(locomotive_system.is_stationary()):
				_open_railway_map()
			else:
				v060.open_city_map()
	)
	quick_left_row.add_child(quick_city_map_btn)

	quick_build_station_btn = _make_minimal_btn("Xây trạm" if TranslationServer.get_locale().begins_with("vi") else "Build Station", Vector2(106, 38))
	quick_build_station_btn.name = "QuickBuildStationButton"
	quick_build_station_btn.icon = _get_icon("craft")
	quick_build_station_btn.expand_icon = true
	UITheme.style_tactile_button(quick_build_station_btn, UITheme.FONT_SMALL, false, false, 6, 10, 5)
	quick_build_station_btn.pressed.connect(func() -> void: _open_station_build_panel("large_stations"))
	quick_left_row.add_child(quick_build_station_btn)

	manage_drawer_btn = _make_minimal_btn(tr("HUD_QUICK_MANAGE"), Vector2(108, 38))
	manage_drawer_btn.name = "ManageDrawerToggleButton"
	manage_drawer_btn.icon = _get_hud_icon("icon_supplies_box")
	manage_drawer_btn.expand_icon = true
	UITheme.style_tactile_button(manage_drawer_btn, UITheme.FONT_SMALL, false, false, 6, 10, 5)
	manage_drawer_btn.pressed.connect(func() -> void:
		if manage_drawer_box != null:
			manage_drawer_box.visible = not manage_drawer_box.visible
			UITheme.style_tactile_button(manage_drawer_btn, UITheme.FONT_SMALL, false, manage_drawer_box.visible, 6, 10, 5)
			_last_marker_sel_sig = ""
			if ambient_audio != null and ambient_audio.has_method("play_ui_sfx"):
				ambient_audio.play_ui_sfx("open" if manage_drawer_box.visible else "close")
	)
	quick_left_row.add_child(manage_drawer_btn)

	objectives_btn = _make_minimal_btn(tr("HUD_QUICK_OBJECTIVES"), Vector2(106, 38))
	objectives_btn.name = "ObjectivesToggleButton"
	objectives_btn.icon = _get_icon("radio")
	objectives_btn.expand_icon = true
	UITheme.style_tactile_button(objectives_btn, UITheme.FONT_SMALL, false, false, 6, 10, 5)
	objectives_btn.pressed.connect(func() -> void:
		if objective_panel != null:
			objective_panel.visible = not objective_panel.visible
			UITheme.style_tactile_button(objectives_btn, UITheme.FONT_SMALL, false, objective_panel.visible, 6, 10, 5)
			_last_marker_sel_sig = ""
			if ambient_audio != null and ambient_audio.has_method("play_ui_sfx"):
				ambient_audio.play_ui_sfx("select")
	)
	quick_left_row.add_child(objectives_btn)

	# Collapsible Management Drawer (starts hidden -> ZERO permanent left-side occlusion over Living Car!)
	manage_drawer_box = VBoxContainer.new()
	manage_drawer_box.name = "ManagementDrawer"
	manage_drawer_box.visible = false
	manage_drawer_box.add_theme_constant_override("separation", 4)
	left_col.add_child(manage_drawer_box)

	supplies_btn = _make_ribbon_btn("", _get_hud_icon("icon_supplies_box"), Vector2(216, 36))
	supplies_btn.name = "OurSuppliesButton"
	supplies_btn.pressed.connect(func() -> void:
		_collapse_manage_drawer()
		objective_tracker.complete_step("inspect_supplies")
		if objective_tracker.is_completed("return_to_train"):
			objective_tracker.complete_step("review_supplies")
		_open_inventory()
	)
	manage_drawer_box.add_child(supplies_btn)

	build_btn = _make_ribbon_btn("", _get_icon("craft"), Vector2(216, 36))
	build_btn.name = "BuildModeButton"
	build_btn.pressed.connect(func() -> void:
		_collapse_manage_drawer()
		_open_construction_catalog()
	)
	manage_drawer_box.add_child(build_btn)

	map_btn = _make_ribbon_btn("", _get_icon("observe"), Vector2(216, 36))
	map_btn.name = "RailwayMapButton"
	map_btn.pressed.connect(func() -> void:
		_collapse_manage_drawer()
		_open_railway_map()
	)
	manage_drawer_box.add_child(map_btn)

	loco_btn = _make_ribbon_btn("", _get_icon("engine"), Vector2(216, 36))
	loco_btn.name = "LocomotiveButton"
	loco_btn.pressed.connect(func() -> void:
		_collapse_manage_drawer()
		_open_locomotive_panel()
	)
	manage_drawer_box.add_child(loco_btn)

	station_btn = _make_ribbon_btn("", _get_icon("door"), Vector2(216, 36))
	station_btn.name = "StationActivitiesButton"
	station_btn.pressed.connect(func() -> void:
		_collapse_manage_drawer()
		_open_station_panel()
	)
	manage_drawer_box.add_child(station_btn)

	expedition_btn = _make_ribbon_btn("", _get_icon("radio"), Vector2(216, 36))
	expedition_btn.name = "ActiveExpeditionButton"
	expedition_btn.visible = false
	expedition_btn.pressed.connect(func() -> void:
		_collapse_manage_drawer()
		_open_active_expedition_panel()
	)
	manage_drawer_box.add_child(expedition_btn)

	settlement_btn = _make_ribbon_btn("", _get_icon("craft"), Vector2(216, 36))
	settlement_btn.name = "SettlementButton"
	settlement_btn.pressed.connect(func() -> void:
		_collapse_manage_drawer()
		_open_settlement_panel()
	)
	manage_drawer_box.add_child(settlement_btn)

	end_day_btn = _make_ribbon_btn("", _get_hud_icon("icon_end_day"), Vector2(216, 36))
	end_day_btn.name = "EndDayButton"
	end_day_btn.pressed.connect(func() -> void:
		_collapse_manage_drawer()
		_open_night_prep()
	)
	manage_drawer_box.add_child(end_day_btn)

	# Compact Objective Strip (also hidden by default until user toggles Goals or shown tightly at top — never slices upper-deck icons!)
	objective_panel = _make_subtle_strip()
	objective_panel.name = "ObjectiveStripPanel"
	objective_panel.visible = false
	objective_panel.custom_minimum_size = Vector2(220, 0)
	objective_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_col.add_child(objective_panel)
	objective_label = Label.new()
	objective_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	objective_label.custom_minimum_size = Vector2(210, 0)
	objective_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	objective_label.add_theme_font_size_override("font_size", 11)
	objective_label.add_theme_color_override("font_color", Color(0.92, 0.80, 0.56))
	objective_panel.add_child(objective_label)

	perf_overlay = PerfOverlayScript.new()
	perf_overlay.name = "PerfOverlay"
	left_col.add_child(perf_overlay)

	# Top-center compact contextual banner shown only while survivor is away on an expedition
	var top_sp := Control.new()
	top_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_child(top_sp)

	expedition_banner_btn = _make_minimal_btn("", Vector2(260, 32))
	expedition_banner_btn.name = "ExpeditionStatusBanner"
	expedition_banner_btn.visible = false
	expedition_banner_btn.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	expedition_banner_btn.add_theme_color_override("font_color", Color(0.96, 0.82, 0.48))
	expedition_banner_btn.pressed.connect(_open_active_expedition_panel)
	top_bar.add_child(expedition_banner_btn)

	var top_sp2 := Control.new()
	top_sp2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_sp2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_child(top_sp2)

	# TOP-RIGHT: Unified Single Dark Steel Control Strip ([Nhân vật], [Toàn cảnh], | [||] [1x] [3x] |, [Cài đặt], [Menu])
	right_top_bar_panel = PanelContainer.new()
	right_top_bar_panel.name = "UnifiedTopRightControlStrip"
	right_top_bar_panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	right_top_bar_panel.add_theme_stylebox_override("panel", UITheme.make_gunmetal_panel(UITheme.COLOR_STEEL_BORDER, 6, 8, 5, UITheme.COLOR_GUNMETAL_HEADER))
	top_bar.add_child(right_top_bar_panel)

	right_top_bar = HBoxContainer.new()
	right_top_bar.add_theme_constant_override("separation", 6)
	right_top_bar.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	right_top_bar_panel.add_child(right_top_bar)

	cam_focus_btn = _make_minimal_btn(tr("HUD_STRIP_CHARACTER"), Vector2(96, 36))
	cam_focus_btn.icon = _get_hud_icon("icon_cam_focus")
	cam_focus_btn.expand_icon = true
	cam_focus_btn.name = "CamFocusSurvivorButton"
	UITheme.style_tactile_button(cam_focus_btn, UITheme.FONT_SMALL, false, false, 5, 9, 4)
	cam_focus_btn.pressed.connect(focus_selected_survivor)
	right_top_bar.add_child(cam_focus_btn)

	cam_train_btn = _make_minimal_btn(tr("HUD_STRIP_OVERVIEW"), Vector2(98, 36))
	cam_train_btn.icon = _get_hud_icon("icon_cam_train")
	cam_train_btn.expand_icon = true
	cam_train_btn.name = "CamViewTrainButton"
	UITheme.style_tactile_button(cam_train_btn, UITheme.FONT_SMALL, false, false, 5, 9, 4)
	cam_train_btn.pressed.connect(view_entire_train)
	right_top_bar.add_child(cam_train_btn)

	cam_reset_btn = _make_minimal_btn(tr("HUD_CAM_RESET"), Vector2(72, 36))
	cam_reset_btn.name = "CamResetButton"
	cam_reset_btn.visible = false
	cam_reset_btn.pressed.connect(reset_camera_position)
	right_top_bar.add_child(cam_reset_btn)

	var vsep1 := VSeparator.new()
	right_top_bar.add_child(vsep1)

	for pair in [["pause", "||", 0.0], ["1x", "1x", 1.0], ["3x", "3x", 3.0]]:
		var key: String = pair[0]
		var txt: String = pair[1]
		var spd: float = pair[2]
		var b := _make_minimal_btn(txt, Vector2(40, 36))
		UITheme.style_tactile_button(b, UITheme.FONT_SMALL, false, false, 5, 8, 4)
		b.pressed.connect(func() -> void: _set_time_speed(key, spd))
		right_top_bar.add_child(b)
		speed_buttons[key] = b
	_highlight_speed_button("1x")

	var vsep2 := VSeparator.new()
	right_top_bar.add_child(vsep2)

	settings_btn = _make_minimal_btn(tr("HUD_STRIP_SETTINGS"), Vector2(78, 36))
	settings_btn.name = "SettingsButton"
	UITheme.style_tactile_button(settings_btn, UITheme.FONT_SMALL, false, false, 5, 10, 4)
	settings_btn.pressed.connect(func() -> void: _open_settings("general"))
	right_top_bar.add_child(settings_btn)

	menu_btn = _make_minimal_btn(tr("HUD_STRIP_MENU"), Vector2(68, 36))
	UITheme.style_tactile_button(menu_btn, UITheme.FONT_SMALL, false, false, 5, 10, 4)
	menu_btn.pressed.connect(func() -> void:
		_save_current_session()
		_enter_main_menu()
	)
	right_top_bar.add_child(menu_btn)

	# Open 3D Cutaway Space
	var mid_sp := Control.new()
	mid_sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_vbox.add_child(mid_sp)

	# --- BOTTOM ROW: Left (Contextual Station Card) | Center (Compact Dialogue) | Right (Photographic Survivor Card + Tools) ---
	var bottom_bar := HBoxContainer.new()
	bottom_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_bar.add_theme_constant_override("separation", 10)
	root_vbox.add_child(bottom_bar)

	# BOTTOM-LEFT: Contextual Station Card + Floor Filter
	var left_bot := VBoxContainer.new()
	left_bot.size_flags_vertical = Control.SIZE_SHRINK_END
	left_bot.add_theme_constant_override("separation", 6)
	left_bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_bar.add_child(left_bot)

	station_card = _make_subtle_strip()
	station_card.name = "StationCard"
	station_card.custom_minimum_size = Vector2(262, 0)
	station_card.visible = false
	left_bot.add_child(station_card)

	var sc_v := VBoxContainer.new()
	sc_v.add_theme_constant_override("separation", 5)
	station_card.add_child(sc_v)

	var sc_hdr := HBoxContainer.new()
	sc_hdr.add_theme_constant_override("separation", 6)
	sc_v.add_child(sc_hdr)

	station_icon_rect = TextureRect.new()
	station_icon_rect.custom_minimum_size = Vector2(20, 20)
	station_icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	station_icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sc_hdr.add_child(station_icon_rect)

	station_title_lbl = Label.new()
	station_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	station_title_lbl.add_theme_font_size_override("font_size", 13)
	station_title_lbl.add_theme_color_override("font_color", Color(0.92, 0.82, 0.64))
	sc_hdr.add_child(station_title_lbl)

	var sc_close := _make_minimal_btn("X", Vector2(26, 24))
	sc_close.pressed.connect(_close_station_card)
	sc_hdr.add_child(sc_close)

	station_desc_lbl = Label.new()
	station_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	station_desc_lbl.add_theme_font_size_override("font_size", 11)
	station_desc_lbl.add_theme_color_override("font_color", Color(0.80, 0.82, 0.84))
	sc_v.add_child(station_desc_lbl)

	station_actions_box = VBoxContainer.new()
	station_actions_box.add_theme_constant_override("separation", 4)
	sc_v.add_child(station_actions_box)

	# V0.8.7 Pillar 4.3: Single Unified Collapsible Bottom-Left `Sơ đồ tàu` Control Block!
	# Eliminates the duplicate stacked `Sơ đồ tàu` panel and duplicate `← Góc nhìn trước` button.
	floor_switcher_panel = PanelContainer.new()
	floor_switcher_panel.name = "TranslucentFloorSwitcherBox"
	floor_switcher_panel.add_theme_stylebox_override("panel", UITheme.make_monochrome_panel(10, 7, 2, UITheme.COLOR_BORDER_ASH, UITheme.COLOR_GUNMETAL_TRANSLUCENT))
	left_bot.add_child(floor_switcher_panel)

	var fs_v := VBoxContainer.new()
	fs_v.add_theme_constant_override("separation", 6)
	floor_switcher_panel.add_child(fs_v)

	train_minimap = TrainMinimapScript.new()
	train_minimap.name = "TrainMinimap"
	train_minimap.carriage_selected.connect(_on_minimap_carriage_selected)
	train_minimap.focus_survivor_requested.connect(focus_selected_survivor)
	train_minimap.overview_requested.connect(view_entire_train)
	train_minimap.previous_cam_requested.connect(func() -> void:
		if camera_rig != null:
			camera_rig.return_to_previous_position(false)
			_last_float_cam_size = -1.0
	)
	train_minimap.rename_carriage_requested.connect(_on_carriage_renamed)
	fs_v.add_child(train_minimap)
	train_minimap.set_embedded_in_floor_switcher(true)

	floor_switcher_title_lbl = Label.new()
	floor_switcher_title_lbl.text = tr("HUD_FLOOR_MAP_HDR")
	floor_switcher_title_lbl.visible = false
	fs_v.add_child(floor_switcher_title_lbl)

	var fs_ctrl_row := HBoxContainer.new()
	fs_ctrl_row.add_theme_constant_override("separation", 6)
	fs_v.add_child(fs_ctrl_row)

	floor_switcher_toggle_btn = _make_minimal_btn(tr("HUD_FLOOR_MAP_HDR") + " ▾", Vector2(104, 34))
	floor_switcher_toggle_btn.name = "UnifiedTrainLayoutToggleBtn"
	UITheme.style_secondary_button(floor_switcher_toggle_btn, 12, false, 10, 4)
	floor_switcher_toggle_btn.pressed.connect(func() -> void:
		var next_exp: bool = not bool(train_minimap.is_expanded())
		train_minimap.set_expanded(next_exp)
		var arrow: String = " ▴" if next_exp else " ▾"
		floor_switcher_toggle_btn.text = tr("HUD_FLOOR_MAP_HDR") + arrow
		UITheme.style_secondary_button(floor_switcher_toggle_btn, 12, next_exp, 10, 4)
	)
	fs_ctrl_row.add_child(floor_switcher_toggle_btn)

	floor_filter_bar = HBoxContainer.new()
	floor_filter_bar.add_theme_constant_override("separation", 6)
	fs_ctrl_row.add_child(floor_filter_bar)
	for fpair in [[-1, "HUD_FLOOR_ALL"], [1, "HUD_FLOOR_2"], [0, "HUD_FLOOR_1"]]:
		var fidx: int = int(fpair[0])
		var fb := _make_minimal_btn(tr(str(fpair[1])), Vector2(68, 34))
		fb.set_meta("tr_key", str(fpair[1]))
		fb.pressed.connect(func() -> void: _set_floor_filter(fidx))
		floor_filter_bar.add_child(fb)
		floor_filter_buttons[fidx] = fb

	prev_cam_view_btn = _make_minimal_btn(tr("HUD_PREV_CAM_VIEW"), Vector2(126, 34))
	prev_cam_view_btn.name = "FloorSwitcherPrevCamButton"
	UITheme.style_secondary_button(prev_cam_view_btn, 12, false, 9, 4)
	prev_cam_view_btn.pressed.connect(func() -> void:
		if camera_rig != null:
			camera_rig.return_to_previous_position(false)
			_last_float_cam_size = -1.0
	)
	fs_ctrl_row.add_child(prev_cam_view_btn)

	# BOTTOM-CENTER: Contextual Selected / Active Action & Progress Bar (auto-hidden when idle — Section 16 & 18!)
	var center_bot := VBoxContainer.new()
	center_bot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_bot.size_flags_vertical = Control.SIZE_SHRINK_END
	center_bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_bar.add_child(center_bot)

	ctx_action_panel = _make_subtle_strip()
	ctx_action_panel.name = "ContextualActionBar"
	ctx_action_panel.visible = false
	ctx_action_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ctx_action_panel.custom_minimum_size = Vector2(300, 0)
	center_bot.add_child(ctx_action_panel)

	var ctx_h := HBoxContainer.new()
	ctx_h.add_theme_constant_override("separation", 10)
	ctx_action_panel.add_child(ctx_h)

	var ctx_v := VBoxContainer.new()
	ctx_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ctx_v.add_theme_constant_override("separation", 3)
	ctx_h.add_child(ctx_v)

	ctx_action_title_lbl = Label.new()
	ctx_action_title_lbl.add_theme_font_size_override("font_size", 12)
	ctx_action_title_lbl.add_theme_color_override("font_color", Color(0.96, 0.88, 0.66))
	ctx_v.add_child(ctx_action_title_lbl)

	ctx_action_meta_lbl = Label.new()
	ctx_action_meta_lbl.add_theme_font_size_override("font_size", 10)
	ctx_action_meta_lbl.add_theme_color_override("font_color", Color(0.78, 0.82, 0.84))
	ctx_v.add_child(ctx_action_meta_lbl)

	ctx_action_bar = ProgressBar.new()
	ctx_action_bar.custom_minimum_size = Vector2(180, 7)
	ctx_action_bar.max_value = 1.0
	ctx_action_bar.show_percentage = false
	ctx_v.add_child(ctx_action_bar)

	ctx_action_cancel_btn = _make_minimal_btn(tr("HUD_CTX_CANCEL"), Vector2(64, 38))
	ctx_action_cancel_btn.name = "ContextCancelButton"
	ctx_action_cancel_btn.add_theme_color_override("font_color", Color(0.96, 0.66, 0.56))
	ctx_action_cancel_btn.pressed.connect(func() -> void:
		cancel_pending_station_walk(false)
		if active_survivor != null:
			active_survivor.cancel_current_action(true)
			if ambient_audio != null and ambient_audio.has_method("play_ui_sfx"):
				ambient_audio.play_ui_sfx("cancel")
	)
	ctx_h.add_child(ctx_action_cancel_btn)

	# BOTTOM-RIGHT: Compact Notifications anchored directly above Photographic Survivor Card (Q-04 / HUD 2.0)
	var right_bot := VBoxContainer.new()
	right_bot.size_flags_vertical = Control.SIZE_SHRINK_END
	right_bot.add_theme_constant_override("separation", 5)
	right_bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_bar.add_child(right_bot)

	dialogue_panel = _make_subtle_strip()
	dialogue_panel.name = "DialoguePanel"
	dialogue_panel.custom_minimum_size = Vector2(292, 0)
	dialogue_panel.visible = false
	right_bot.add_child(dialogue_panel)

	var d_hbox := HBoxContainer.new()
	d_hbox.add_theme_constant_override("separation", 8)
	dialogue_panel.add_child(d_hbox)

	dlg_portrait = TextureRect.new()
	dlg_portrait.custom_minimum_size = Vector2(32, 32)
	dlg_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	dlg_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	d_hbox.add_child(dlg_portrait)

	var d_col := VBoxContainer.new()
	d_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d_hbox.add_child(d_col)

	dlg_speaker_lbl = Label.new()
	dlg_speaker_lbl.add_theme_font_size_override("font_size", 10)
	dlg_speaker_lbl.add_theme_color_override("font_color", Color(0.90, 0.78, 0.56))
	d_col.add_child(dlg_speaker_lbl)

	dlg_text_lbl = Label.new()
	dlg_text_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dlg_text_lbl.add_theme_font_size_override("font_size", 12)
	dlg_text_lbl.add_theme_color_override("font_color", Color(0.90, 0.91, 0.92))
	d_col.add_child(dlg_text_lbl)

	survivor_roster_box = HBoxContainer.new()
	survivor_roster_box.alignment = BoxContainer.ALIGNMENT_END
	survivor_roster_box.add_theme_constant_override("separation", 8)
	right_bot.add_child(survivor_roster_box)
	_build_photographic_survivor_card(survivor_roster_box)

	# Full-screen Modals & Screens
	main_menu = MainMenuScript.new()
	main_menu.name = "MainMenu"
	main_menu.new_game_requested.connect(_on_new_game_requested)
	main_menu.continue_requested.connect(_on_continue_or_load_requested)
	main_menu.load_game_requested.connect(_on_continue_or_load_requested)
	main_menu.settings_requested.connect(func() -> void: _open_settings("general"))
	hud_layer.add_child(main_menu)

	character_select = CharacterSelectScript.new()
	character_select.name = "CharacterSelect"
	character_select.visible = false
	character_select.character_confirmed.connect(_on_character_confirmed)
	character_select.back_requested.connect(_enter_main_menu)
	hud_layer.add_child(character_select)

	intro_sequence = IntroSequenceScript.new()
	intro_sequence.name = "IntroSequence"
	intro_sequence.visible = false
	intro_sequence.intro_finished.connect(_on_intro_finished)
	hud_layer.add_child(intro_sequence)

	inventory_panel = InventoryPanelScript.new()
	inventory_panel.name = "InventoryPanel"
	inventory_panel.closed.connect(_on_modal_closed)
	inventory_panel.item_used.connect(_on_inventory_item_used)
	hud_layer.add_child(inventory_panel)

	kitchen_panel = KitchenPanelScript.new()
	kitchen_panel.name = "KitchenPanel"
	kitchen_panel.closed.connect(_on_modal_closed)
	kitchen_panel.recipe_cooked.connect(func(_rid: String, _b: int, _rep: Dictionary) -> void:
		if objective_tracker != null:
			objective_tracker.complete_step("inspect_supplies")
			objective_tracker.complete_step("check_food_water")
		_refresh_clock_ui()
		_refresh_survivor_card_ui()
		_save_current_session()
	)
	hud_layer.add_child(kitchen_panel)

	radio_panel = RadioPanelScript.new()
	radio_panel.name = "RadioPanel"
	radio_panel.closed.connect(_on_modal_closed)
	radio_panel.intel_saved.connect(func(_cid: String, _fq: float, _hl: String) -> void:
		_refresh_survivor_card_ui()
		_save_current_session()
	)
	hud_layer.add_child(radio_panel)

	workbench_panel = WorkbenchPanelScript.new()
	workbench_panel.name = "WorkbenchPanel"
	workbench_panel.closed.connect(_on_modal_closed)
	workbench_panel.open_station_build_requested.connect(func() -> void: _open_station_build_panel("large_stations"))
	workbench_panel.blueprint_crafted.connect(func(_bid: String, _rep: Dictionary) -> void:
		_refresh_clock_ui()
		_refresh_survivor_card_ui()
		if v060 != null:
			v060.refresh_hud()
		_save_current_session()
	)
	hud_layer.add_child(workbench_panel)

	station_build_panel = StationBuildPanelScript.new()
	station_build_panel.name = "StationBuildPanel"
	station_build_panel.closed.connect(_on_modal_closed)
	station_build_panel.station_build_requested.connect(_on_large_station_build_requested)
	station_build_panel.aux_blueprint_crafted.connect(func(_bid: String, _rep: Dictionary) -> void:
		_refresh_clock_ui()
		_refresh_survivor_card_ui()
		if v060 != null:
			v060.refresh_hud()
		_save_current_session()
	)
	hud_layer.add_child(station_build_panel)

	medical_panel = MedicalPanelScript.new()
	medical_panel.name = "MedicalPanel"
	medical_panel.closed.connect(_on_modal_closed)
	medical_panel.treatment_applied.connect(func(_pid: String, _iid: String, _rep: Dictionary) -> void:
		_refresh_survivor_card_ui()
		if v060 != null:
			v060.refresh_hud()
		_save_current_session()
	)
	hud_layer.add_child(medical_panel)

	journal_panel = JournalPanelScript.new()
	journal_panel.name = "JournalPanel"
	journal_panel.closed.connect(_on_modal_closed)
	hud_layer.add_child(journal_panel)

	night_prep_panel = NightPrepPanelScript.new()
	night_prep_panel.name = "NightPrepPanel"
	night_prep_panel.night_confirmed.connect(_on_night_confirmed)
	night_prep_panel.stop_train_requested.connect(_on_stop_train_for_night)
	night_prep_panel.closed.connect(_on_modal_closed)
	hud_layer.add_child(night_prep_panel)

	morning_report_panel = MorningReportPanelScript.new()
	morning_report_panel.name = "MorningReportPanel"
	morning_report_panel.continue_pressed.connect(_on_modal_closed)
	hud_layer.add_child(morning_report_panel)

	railway_map_panel = RailwayMapPanelScript.new()
	railway_map_panel.name = "RailwayMapPanel"
	railway_map_panel.destination_confirmed.connect(_on_destination_confirmed)
	railway_map_panel.open_locomotive_requested.connect(_open_locomotive_panel)
	railway_map_panel.go_to_locomotive_requested.connect(_on_map_go_to_locomotive)
	railway_map_panel.closed.connect(_on_modal_closed)
	hud_layer.add_child(railway_map_panel)

	locomotive_panel = LocomotivePanelScript.new()
	locomotive_panel.name = "LocomotivePanel"
	locomotive_panel.action_requested.connect(_on_loco_panel_action)
	locomotive_panel.select_destination_requested.connect(_open_railway_map)
	locomotive_panel.walk_to_loco_requested.connect(_on_walk_to_loco_requested)
	locomotive_panel.closed.connect(_on_modal_closed)
	hud_layer.add_child(locomotive_panel)

	station_panel = StationPanelScript.new()
	station_panel.name = "StationPanel"
	station_panel.observe_requested.connect(_on_station_observe)
	station_panel.check_radio_requested.connect(_on_station_check_radio)
	station_panel.prepare_expedition_requested.connect(_on_station_prepare_expedition)
	station_panel.wait_hour_requested.connect(_on_station_wait_hour)
	station_panel.depart_requested.connect(_open_railway_map)
	station_panel.closed.connect(_on_modal_closed)
	hud_layer.add_child(station_panel)

	scavenging_panel = ScavengingPanelScript.new()
	scavenging_panel.name = "ScavengingPanel"
	scavenging_panel.launch_requested.connect(_on_expedition_launch)
	scavenging_panel.abort_requested.connect(_on_expedition_abort)
	scavenging_panel.report_acknowledged.connect(func() -> void:
		_refresh_survivor_card_ui()
		_refresh_survivor_action_ui(true)
		_refresh_contextual_journey_hud()
		_on_modal_closed()
	)
	scavenging_panel.closed.connect(_on_modal_closed)
	hud_layer.add_child(scavenging_panel)

	radio_event_panel = RadioEventPanelScript.new()
	radio_event_panel.name = "RadioEventPanel"
	radio_event_panel.choice_selected.connect(_on_radio_choice_selected)
	radio_event_panel.closed.connect(_on_radio_panel_closed)
	hud_layer.add_child(radio_event_panel)

	settlement_panel = SettlementPanelScript.new()
	settlement_panel.name = "SettlementPanel"
	settlement_panel.closed.connect(_on_modal_closed)
	hud_layer.add_child(settlement_panel)

	construction_panel = ConstructionPanelScript.new()
	construction_panel.name = "ConstructionPanel"
	construction_panel.place_preview_requested.connect(_on_build_preview_requested)
	construction_panel.preview_target_changed.connect(_on_build_preview_target_changed)
	construction_panel.preview_nudge_requested.connect(_on_build_preview_nudge)
	construction_panel.placement_confirmed.connect(_on_build_placement_confirmed)
	construction_panel.placement_cancelled.connect(_on_build_placement_cancelled)
	construction_panel.closed.connect(_on_modal_closed)
	hud_layer.add_child(construction_panel)

	if OS.is_debug_build():
		qa_debug_panel = QADebugPanelScript.new()
		qa_debug_panel.name = "QADebugPanel"
		qa_debug_panel.scenario_requested.connect(launch_qa_scenario)
		qa_debug_panel.closed.connect(_on_modal_closed)
		hud_layer.add_child(qa_debug_panel)

	settings_menu = SettingsMenuScript.new()
	settings_menu.name = "SettingsMenu"
	settings_menu.closed.connect(_on_modal_closed)
	settings_menu.save_requested.connect(_save_current_session)
	settings_menu.qa_panel_requested.connect(_open_qa_debug_panel)
	settings_menu.reset_camera_requested.connect(func() -> void:
		if camera_rig != null:
			camera_rig.reset_camera(false)
	)
	hud_layer.add_child(settings_menu)

	for legacy_modal in [
		main_menu, journal_panel, night_prep_panel, morning_report_panel,
		railway_map_panel, locomotive_panel, station_panel, scavenging_panel,
		radio_event_panel, settlement_panel, construction_panel, settings_menu,
	]:
		if legacy_modal != null:
			UITheme.apply_monochrome_modal_sweep(legacy_modal)


func _build_photographic_survivor_card(parent: HBoxContainer) -> void:
	# V0.8.6 Screen D — Bottom-Right Polished Survivor Card:
	# - Crisp square portrait with online/status green dot
	# - Bold Name + role + status (`Ổn định • Đang nghỉ`)
	# - Clear horizontal crimson `Máu` bar + amber `Thể lực` bar with `%` readouts
	# - Compact bottom icon row for hunger / thirst / morale
	var card := PanelContainer.new()
	card.name = "SurvivorPhotoCard"
	card.custom_minimum_size = Vector2(318, 114)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
			_on_survivor_portrait_pressed()
	)
	card.add_theme_stylebox_override("panel", UITheme.make_gunmetal_panel(UITheme.COLOR_STEEL_BORDER, 6, 11, 9, UITheme.COLOR_GUNMETAL_BG))
	parent.add_child(card)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 10)
	card.add_child(hbox)

	# Crisp Square Portrait Frame + Status Green Dot
	var port_holder := Control.new()
	port_holder.custom_minimum_size = Vector2(72, 72)
	port_holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hbox.add_child(port_holder)

	var port_frame := Panel.new()
	port_frame.position = Vector2.ZERO
	port_frame.size = Vector2(72, 72)
	port_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	port_frame.add_theme_stylebox_override("panel", UITheme.make_gunmetal_panel(UITheme.COLOR_STEEL_BORDER, 5, 2, 2, Color(0.05, 0.06, 0.07, 1.0)))
	port_holder.add_child(port_frame)

	surv_portrait_btn = TextureButton.new()
	surv_portrait_btn.name = "SurvivorPortraitButton"
	surv_portrait_btn.position = Vector2(2, 2)
	surv_portrait_btn.size = Vector2(68, 68)
	surv_portrait_btn.custom_minimum_size = Vector2(68, 68)
	surv_portrait_btn.ignore_texture_size = true
	surv_portrait_btn.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_COVERED
	surv_portrait_btn.pressed.connect(_on_survivor_portrait_pressed)
	port_holder.add_child(surv_portrait_btn)

	surv_status_dot = Panel.new()
	surv_status_dot.name = "SurvivorOnlineStatusDot"
	surv_status_dot.position = Vector2(59, 59)
	surv_status_dot.size = Vector2(11, 11)
	surv_status_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	surv_status_dot_style = StyleBoxFlat.new()
	surv_status_dot_style.bg_color = UITheme.COLOR_SAFE_GREEN
	surv_status_dot_style.border_color = Color(0.05, 0.06, 0.07, 0.96)
	surv_status_dot_style.set_border_width_all(2)
	surv_status_dot_style.set_corner_radius_all(6)
	surv_status_dot.add_theme_stylebox_override("panel", surv_status_dot_style)
	port_holder.add_child(surv_status_dot)

	var info_col := VBoxContainer.new()
	info_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_col.add_theme_constant_override("separation", 3)
	hbox.add_child(info_col)

	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 6)
	info_col.add_child(name_row)

	surv_name_lbl = Label.new()
	surv_name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	surv_name_lbl.add_theme_font_size_override("font_size", UITheme.FONT_SUBTITLE)
	surv_name_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_PRIMARY)
	name_row.add_child(surv_name_lbl)

	surv_cancel_btn = _make_minimal_btn("X", Vector2(24, 22))
	surv_cancel_btn.visible = false
	surv_cancel_btn.pressed.connect(func() -> void:
		if active_survivor != null:
			active_survivor.cancel_current_action(true)
	)
	name_row.add_child(surv_cancel_btn)

	var role_status_row := HBoxContainer.new()
	role_status_row.add_theme_constant_override("separation", 5)
	info_col.add_child(role_status_row)

	surv_occ_lbl = Label.new()
	surv_occ_lbl.add_theme_font_size_override("font_size", 12)
	surv_occ_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_SECONDARY)
	role_status_row.add_child(surv_occ_lbl)

	var sep_dot := Label.new()
	sep_dot.text = "•"
	sep_dot.add_theme_font_size_override("font_size", 12)
	sep_dot.add_theme_color_override("font_color", UITheme.COLOR_TEXT_MUTED)
	role_status_row.add_child(sep_dot)

	surv_cond_lbl = Label.new()
	surv_cond_lbl.visible = false
	info_col.add_child(surv_cond_lbl)

	surv_action_lbl = Label.new()
	surv_action_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	surv_action_lbl.clip_text = true
	surv_action_lbl.add_theme_font_size_override("font_size", 12)
	surv_action_lbl.add_theme_color_override("font_color", UITheme.COLOR_AMBER)
	role_status_row.add_child(surv_action_lbl)

	surv_action_bar = ProgressBar.new()
	surv_action_bar.custom_minimum_size = Vector2(0, 4)
	surv_action_bar.max_value = 1.0
	surv_action_bar.show_percentage = false
	surv_action_bar.visible = false
	UITheme.style_slim_progress_bar(surv_action_bar, UITheme.COLOR_AMBER, Vector2(0, 4))
	info_col.add_child(surv_action_bar)

	# V0.8.8 Pillar 6.2: Stark Monochrome No-Auto-Heal Wound Status Badge
	surv_wound_badge_panel = PanelContainer.new()
	surv_wound_badge_panel.name = "SurvivorWoundStatusBadge"
	surv_wound_badge_panel.visible = false
	surv_wound_badge_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	surv_wound_badge_panel.add_theme_stylebox_override("panel", UITheme.make_slot_card(true, false, 6, 2, 2))
	info_col.add_child(surv_wound_badge_panel)

	surv_wound_badge_lbl = Label.new()
	surv_wound_badge_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	surv_wound_badge_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UITheme.style_label(surv_wound_badge_lbl, 11, UITheme.COLOR_TEXT_PRIMARY, true)
	surv_wound_badge_panel.add_child(surv_wound_badge_lbl)

	# Horizontal Crimson `Máu` Bar + `%` Readout
	var hp_row := HBoxContainer.new()
	hp_row.add_theme_constant_override("separation", 6)
	info_col.add_child(hp_row)

	var hp_tag := Label.new()
	hp_tag.custom_minimum_size = Vector2(46, 0)
	hp_tag.text = tr("DOSSIER_STAT_HP")
	hp_tag.add_theme_font_size_override("font_size", 12)
	hp_tag.add_theme_color_override("font_color", UITheme.COLOR_TEXT_SECONDARY)
	hp_row.add_child(hp_tag)

	surv_hp_bar = ProgressBar.new()
	surv_hp_bar.name = "SurvivorCardHPBar"
	surv_hp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	surv_hp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	surv_hp_bar.max_value = 100.0
	surv_hp_bar.value = 100.0
	UITheme.style_slim_progress_bar(surv_hp_bar, UITheme.COLOR_CRIMSON, Vector2(96, 6))
	hp_row.add_child(surv_hp_bar)

	surv_hp_pct_lbl = Label.new()
	surv_hp_pct_lbl.custom_minimum_size = Vector2(36, 0)
	surv_hp_pct_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	surv_hp_pct_lbl.add_theme_font_size_override("font_size", 12)
	surv_hp_pct_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_PRIMARY)
	hp_row.add_child(surv_hp_pct_lbl)

	# Horizontal Amber `Thể lực` Bar + `%` Readout
	var st_row := HBoxContainer.new()
	st_row.add_theme_constant_override("separation", 6)
	info_col.add_child(st_row)

	var st_tag := Label.new()
	st_tag.custom_minimum_size = Vector2(46, 0)
	st_tag.text = tr("DOSSIER_STAT_STAMINA")
	st_tag.add_theme_font_size_override("font_size", 12)
	st_tag.add_theme_color_override("font_color", UITheme.COLOR_TEXT_SECONDARY)
	st_row.add_child(st_tag)

	surv_stamina_bar = ProgressBar.new()
	surv_stamina_bar.name = "SurvivorCardStaminaBar"
	surv_stamina_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	surv_stamina_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	surv_stamina_bar.max_value = 100.0
	surv_stamina_bar.value = 86.0
	UITheme.style_slim_progress_bar(surv_stamina_bar, UITheme.COLOR_AMBER_GOLD, Vector2(96, 6))
	st_row.add_child(surv_stamina_bar)

	surv_stamina_pct_lbl = Label.new()
	surv_stamina_pct_lbl.custom_minimum_size = Vector2(36, 0)
	surv_stamina_pct_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	surv_stamina_pct_lbl.add_theme_font_size_override("font_size", 12)
	surv_stamina_pct_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_PRIMARY)
	st_row.add_child(surv_stamina_pct_lbl)

	# Compact Bottom Icon Row for Hunger / Thirst / Morale
	var sub_icons_row := HBoxContainer.new()
	sub_icons_row.name = "SurvivorCardSecondaryVitalsRow"
	sub_icons_row.add_theme_constant_override("separation", 10)
	info_col.add_child(sub_icons_row)

	var h_ic := TacticalIconWidget.new()
	h_ic.setup_icon("hunger", Color(0.88, 0.66, 0.34), Vector2(13, 13))
	sub_icons_row.add_child(h_ic)
	surv_hunger_lbl = Label.new()
	surv_hunger_lbl.add_theme_font_size_override("font_size", 11)
	surv_hunger_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_SECONDARY)
	sub_icons_row.add_child(surv_hunger_lbl)

	var t_ic := TacticalIconWidget.new()
	t_ic.setup_icon("thirst", Color(0.46, 0.78, 0.96), Vector2(13, 13))
	sub_icons_row.add_child(t_ic)
	surv_thirst_lbl = Label.new()
	surv_thirst_lbl.add_theme_font_size_override("font_size", 11)
	surv_thirst_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_SECONDARY)
	sub_icons_row.add_child(surv_thirst_lbl)

	var m_ic := TacticalIconWidget.new()
	m_ic.setup_icon("morale", Color(0.56, 0.84, 0.62), Vector2(13, 13))
	sub_icons_row.add_child(m_ic)
	surv_morale_lbl = Label.new()
	surv_morale_lbl.add_theme_font_size_override("font_size", 11)
	surv_morale_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_SECONDARY)
	sub_icons_row.add_child(surv_morale_lbl)


func _on_survivor_portrait_pressed() -> void:
	if active_survivor == null:
		return
	var now := Time.get_ticks_msec()
	# Double-tap portrait: focus camera on survivor WITHOUT changing zoom (Section 5!)
	if now - _last_portrait_tap_ms <= 360:
		_last_portrait_tap_ms = 0
		if journal_panel != null and journal_panel.visible:
			journal_panel.close_journal()
		focus_selected_survivor()
	else:
		_last_portrait_tap_ms = now
		active_survivor.set_selected(true)
		selected_car_id = active_survivor.current_car_id
		_refresh_floor_filter_ui()
		_open_journal()


func focus_selected_survivor() -> void:
	if active_survivor == null or camera_rig == null:
		return
	active_survivor.set_selected(true)
	selected_car_id = active_survivor.current_car_id
	camera_rig.focus_world_position(active_survivor.position, false)
	_last_float_cam_size = -1.0


func view_entire_train() -> void:
	if camera_rig != null:
		camera_rig.view_entire_train(false)
		_last_float_cam_size = -1.0


func reset_camera_position() -> void:
	if camera_rig != null:
		camera_rig.reset_camera(false)
		_last_float_cam_size = -1.0


func _build_carriage_badges() -> void:
	if train_assembly == null:
		return
	for cid in train_assembly.get_car_order():
		var car_id := str(cid)
		var badge := _make_minimal_btn(train_assembly.get_carriage_display_name(car_id), Vector2(110, 26))
		badge.name = "CarriageBadge_%s" % car_id
		badge.pressed.connect(func() -> void: _on_minimap_carriage_selected(car_id))
		marker_container.add_child(badge)
		carriage_badges[car_id] = badge


func _build_circular_station_markers() -> void:
	_station_day_style = StyleBoxFlat.new()
	_station_day_style.bg_color = Color(0.06, 0.066, 0.074, 0.88)
	_station_day_style.border_color = Color(0.88, 0.86, 0.80, 0.86)
	_station_day_style.set_border_width_all(1)
	_station_day_style.set_corner_radius_all(19)
	_station_day_style.set_content_margin_all(6)

	# Higher-contrast nighttime/rain rim & darker backing (no bloom/neon; preserves dark mood)
	_station_night_style = StyleBoxFlat.new()
	_station_night_style.bg_color = Color(0.04, 0.046, 0.056, 0.94)
	_station_night_style.border_color = Color(0.96, 0.92, 0.82, 0.98)
	_station_night_style.set_border_width_all(2)
	_station_night_style.set_corner_radius_all(19)
	_station_night_style.set_content_margin_all(6)

	_station_circle_hover = _station_night_style.duplicate()
	_station_circle_hover.bg_color = Color(0.18, 0.16, 0.13, 0.98)
	_station_circle_hover.border_color = Color(0.98, 0.86, 0.60, 1.0)
	_station_circle_hover.set_border_width_all(2)

	for sid in stations.keys():
		_create_station_marker_button(str(sid), stations[sid])


func _create_station_marker_button(sid: String, st: Node3D) -> void:
	if marker_container == null or st == null:
		return
	if station_markers.has(sid):
		var old_btn: Node = station_markers[sid]
		if is_instance_valid(old_btn):
			old_btn.queue_free()
	var btn: Button = CircularStationBtnScript.new()
	btn.name = "Icon_%s" % sid
	btn.station_id = sid
	btn.text = ""
	btn.icon = _get_icon(str(st.icon_name))
	var norm_st := _station_night_style if _last_station_night_contrast else _station_day_style
	btn.add_theme_stylebox_override("normal", norm_st)
	btn.add_theme_stylebox_override("hover", _station_circle_hover)
	btn.add_theme_stylebox_override("pressed", _station_circle_hover)
	btn.pressed.connect(func() -> void: _on_station_icon_tapped(sid))
	btn.long_pressed.connect(_on_station_long_pressed)
	btn.visible = false
	marker_container.add_child(btn)
	station_markers[sid] = btn


func _on_dynamic_station_created(st: Node3D) -> void:
	if st == null:
		return
	var sid := str(st.station_id)
	stations[sid] = st
	_create_station_marker_button(sid, st)
	_last_marker_sel_sig = ""


func _on_dynamic_station_removed(sid: String) -> void:
	stations.erase(sid)
	if station_markers.has(sid):
		var b: Node = station_markers[sid]
		if is_instance_valid(b):
			b.queue_free()
		station_markers.erase(sid)
	if selected_station_id == sid:
		_close_station_card()
	_last_marker_sel_sig = ""


func _apply_night_station_icon_contrast() -> void:
	if _station_day_style == null or _station_night_style == null:
		return
	var ph: String = day_night.get_phase_name() if day_night != null else "Dawn"
	var use_night := (ph == "Night" or ph == "Dusk") or (exterior_world != null and bool(exterior_world.rain_enabled))
	if use_night == _last_station_night_contrast:
		return
	_last_station_night_contrast = use_night
	var target_style := _station_night_style if use_night else _station_day_style
	for sid in station_markers.keys():
		var btn: Button = station_markers[sid]
		btn.add_theme_stylebox_override("normal", target_style)


func _build_survivor_floating_elements() -> void:
	survivor_name_tag = Label.new()
	survivor_name_tag.name = "SurvivorNameTag"
	survivor_name_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	survivor_name_tag.add_theme_font_size_override("font_size", 11)
	survivor_name_tag.add_theme_color_override("font_color", Color(0.97, 0.94, 0.86, 0.98))
	survivor_name_tag.add_theme_color_override("font_outline_color", Color(0.03, 0.03, 0.04, 0.95))
	survivor_name_tag.add_theme_constant_override("outline_size", 2)
	# Local dark semi-opaque backplate directly on nameplate for night & HUD readability (DX-02 / Q-05)
	var np_st := StyleBoxFlat.new()
	np_st.bg_color = Color(0.035, 0.040, 0.048, 0.86)
	np_st.border_color = Color(0.82, 0.76, 0.62, 0.72)
	np_st.set_border_width_all(1)
	np_st.set_corner_radius_all(3)
	np_st.content_margin_left = 6
	np_st.content_margin_right = 6
	np_st.content_margin_top = 1
	np_st.content_margin_bottom = 2
	survivor_name_tag.add_theme_stylebox_override("normal", np_st)
	survivor_name_tag.visible = false
	marker_container.add_child(survivor_name_tag)

	speech_bubble_panel = PanelContainer.new()
	speech_bubble_panel.name = "SurvivorSpeechBubble"
	speech_bubble_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.05, 0.056, 0.064, 0.90)
	s.border_color = Color(0.76, 0.68, 0.56, 0.72)
	s.set_border_width_all(1)
	s.set_corner_radius_all(3)
	s.content_margin_left = 8
	s.content_margin_right = 8
	s.content_margin_top = 4
	s.content_margin_bottom = 4
	speech_bubble_panel.add_theme_stylebox_override("panel", s)
	speech_bubble_panel.visible = false
	marker_container.add_child(speech_bubble_panel)

	speech_bubble_lbl = Label.new()
	speech_bubble_lbl.add_theme_font_size_override("font_size", 11)
	speech_bubble_lbl.add_theme_color_override("font_color", Color(0.92, 0.92, 0.90))
	speech_bubble_panel.add_child(speech_bubble_lbl)

	tooltip_panel = PanelContainer.new()
	tooltip_panel.name = "LongPressTooltip"
	tooltip_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tooltip_panel.add_theme_stylebox_override("panel", s)
	tooltip_panel.visible = false
	marker_container.add_child(tooltip_panel)

	tooltip_lbl = Label.new()
	tooltip_lbl.add_theme_font_size_override("font_size", 11)
	tooltip_lbl.add_theme_color_override("font_color", Color(0.94, 0.86, 0.68))
	tooltip_panel.add_child(tooltip_lbl)


func _on_station_long_pressed(sid: String, gpos: Vector2) -> void:
	if not stations.has(sid) or tooltip_panel == null:
		return
	var st: Node3D = stations[sid]
	tooltip_lbl.text = "%s\n%s" % [tr(str(st.display_name)), tr(str(st.description))]
	tooltip_panel.position = gpos + Vector2(18.0, -34.0)
	tooltip_panel.visible = true
	_tooltip_timer = 3.2


# =============================================================================
# POINT-AND-CLICK INPUT & STRICT PHYSICAL INTERACTION WORKFLOW
# =============================================================================

func _is_active_survivor_away() -> bool:
	if active_survivor == null or active_survivor.profile == null:
		return false
	if active_survivor.is_away():
		return true
	return scavenging_manager != null and scavenging_manager.is_specific_survivor_away(str(active_survivor.profile.id))


func _on_viewport_tapped(screen_pos: Vector2, is_double_tap: bool) -> void:
	if app_mode != AppMode.GAMEPLAY or camera_rig == null or camera_rig.camera == null:
		return
	if _is_any_modal_open():
		return
	if v060 != null and bool(v060.is_playable_scavenge_active()):
		v060.scavenge_session.handle_viewport_tap(screen_pos, is_double_tap)
		return
	# When the selected survivor is away scavenging, disable direct onboard movement/station commands for them
	if _is_active_survivor_away():
		_show_notification(tr("HUD_SURVIVOR_AWAY"))
		return

	var cam: Camera3D = camera_rig.camera
	var ray_origin := cam.project_ray_origin(screen_pos)
	var ray_dir := cam.project_ray_normal(screen_pos)

	# 0. In Building Placement Mode: tapping anywhere on a carriage floor repositions the translucent 3D preview!
	if construction_manager != null and bool(construction_manager.preview_active):
		if absf(ray_dir.z) > 0.0001:
			var t_b := (1.15 - ray_origin.z) / ray_dir.z
			if t_b > 0.0:
				var world_pt_b := ray_origin + ray_dir * t_b
				var local_pt_b := train_pivot.to_local(world_pt_b)
				var target_b: Dictionary = navigation.pick_destination(local_pt_b, -1)
				if bool(target_b.get("valid", false)):
					var reg_b: Dictionary = navigation.get_region(str(target_b["region_id"]))
					var car_b := str(reg_b.get("car_id", ""))
					var fl_b := int(reg_b.get("floor", 0))
					if car_b != "" and car_b != "locomotive":
						var pt_b: Vector3 = target_b["pos"]
						construction_manager.set_preview_target(car_b, fl_b, pt_b.x)
						selected_car_id = car_b
						if construction_panel != null:
							construction_panel.enter_placement_hud(str(construction_manager.preview_item_id), car_b, fl_b)
		return

	var space := get_world_3d().direct_space_state

	# 1. Tap survivor directly to select (without zooming!)
	var surv_q := PhysicsRayQueryParameters3D.create(ray_origin, ray_origin + ray_dir * 80.0, 4)
	surv_q.collide_with_areas = true
	surv_q.collide_with_bodies = false
	var surv_hit := space.intersect_ray(surv_q)
	if not surv_hit.is_empty():
		var col: Object = surv_hit.get("collider")
		if col != null and col.has_meta("survivor_node") and active_survivor != null:
			var tapped_s: CharacterBody3D = col.get_meta("survivor_node")
			if tapped_s != active_survivor:
				cancel_pending_station_walk(false)
			if party_manager != null and tapped_s != null and tapped_s.profile != null:
				party_manager.select_survivor(str(tapped_s.profile.id), false)
			else:
				active_survivor.set_selected(true)
			selected_car_id = active_survivor.current_car_id
			_refresh_floor_filter_ui()
			return

	# 2. Tap 3D station hitbox -> obey V0.8.8 Physical Walk-to-Interact
	var query := PhysicsRayQueryParameters3D.create(ray_origin, ray_origin + ray_dir * 80.0, 2)
	query.collide_with_areas = true
	query.collide_with_bodies = false
	var hit := space.intersect_ray(query)
	if not hit.is_empty():
		var collider: Object = hit.get("collider")
		if collider != null and collider.has_meta("station_node"):
			var st: Node3D = collider.get_meta("station_node")
			_on_station_icon_tapped(str(st.station_id), is_double_tap)
			return

	# 3. Tap floor to Walk (single) or Run (double) -> immediately cancels any pending walk-to-station UI open!
	if absf(ray_dir.z) > 0.0001 and active_survivor != null:
		var t := (1.15 - ray_origin.z) / ray_dir.z
		if t > 0.0:
			var world_pt := ray_origin + ray_dir * t
			var local_pt := train_pivot.to_local(world_pt)
			var target: Dictionary = navigation.pick_destination(local_pt, selected_floor_filter)
			if bool(target.get("valid", false)):
				var dest_pos: Vector3 = target["pos"]
				cancel_pending_station_walk(false)
				active_survivor.command_move_to(str(target["region_id"]), dest_pos, is_double_tap)
				_show_destination_ring(dest_pos)
				selected_car_id = str(navigation.get_region(str(target["region_id"])).get("car_id", selected_car_id))
				_close_station_card()
				_refresh_floor_filter_ui()
				return

	_close_station_card()


func _show_destination_ring(local_pos: Vector3) -> void:
	if destination_ring == null:
		return
	destination_ring.position = Vector3(local_pos.x, local_pos.y + 0.025, local_pos.z)
	destination_ring.scale = Vector3.ONE
	destination_ring.visible = true
	_dest_pulse_time = 0.85


func _update_destination_ring(delta: float) -> void:
	if destination_ring == null or not destination_ring.visible:
		return
	_dest_pulse_time -= delta
	if _dest_pulse_time <= 0.0:
		destination_ring.visible = false
	else:
		var t := 1.0 - (_dest_pulse_time / 0.85)
		var sc := lerpf(0.72, 1.35, t)
		destination_ring.scale = Vector3(sc, 1.0, sc)


func _select_carriage(car_id: String) -> void:
	selected_car_id = car_id
	_close_station_card()
	_refresh_floor_filter_ui()
	_last_marker_sel_sig = ""


func _set_floor_filter(floor_idx: int) -> void:
	selected_floor_filter = floor_idx
	_refresh_floor_filter_ui()
	_last_marker_sel_sig = ""


func _refresh_floor_filter_ui() -> void:
	if floor_filter_bar == null:
		return
	var show_fl := (selected_car_id != "locomotive" and selected_car_id != "")
	floor_filter_bar.visible = show_fl
	if floor_switcher_panel != null:
		floor_switcher_panel.visible = true
	if floor_switcher_title_lbl != null:
		floor_switcher_title_lbl.text = tr("HUD_FLOOR_MAP_HDR")
	if floor_switcher_toggle_btn != null:
		var arrow := " ▴" if (train_minimap != null and train_minimap.is_expanded()) else " ▾"
		floor_switcher_toggle_btn.text = tr("HUD_FLOOR_MAP_HDR") + arrow
	if prev_cam_view_btn != null:
		prev_cam_view_btn.text = tr("HUD_PREV_CAM_VIEW")
	if prev_cam_view_btn != null:
		prev_cam_view_btn.text = tr("HUD_PREV_CAM_VIEW")
	for fidx in floor_filter_buttons.keys():
		var b: Button = floor_filter_buttons[fidx]
		var tk := str(b.get_meta("tr_key", "HUD_FLOOR_ALL"))
		b.text = tr(tk)
		var is_act := (int(fidx) == selected_floor_filter)
		UITheme.style_tactile_button(b, 12, false, is_act, 5, 9, 4)
		b.modulate = Color.WHITE


func _check_action_availability(action_name: String, station_id: String = "") -> Dictionary:
	if inventory_system == null:
		return {"available": true, "reason": ""}
	var complex_actions := [
		"Craft Mechanical Parts", "Fabricate Heavy Parts", "Maintain Tools",
		"Repair Engine", "Service Engine", "Stabilize Grid", "Repair Furniture",
		"Upgrade Furniture", "Receive Transmissions",
	]
	if active_survivor != null and active_survivor.has_method("can_perform_complex_tasks") and not bool(active_survivor.can_perform_complex_tasks()):
		if complex_actions.has(action_name):
			var is_vi_m := TranslationServer.get_locale().begins_with("vi")
			return {"available": false, "reason": "Đang Điên loạn — Cần ngủ nghỉ!" if is_vi_m else "Madness breakdown — Must sleep!"}
	match action_name:
		"Cook Hot Meal":
			if inventory_system.get_total_qty("raw_ingredients") < 1 or inventory_system.get_total_qty("clean_water_bottle") < 1:
				return {"available": false, "reason": tr("ERR_NO_COOK_MATS")}
		"Boil Rainwater":
			if inventory_system.get_total_qty("rainwater_canister") < 1:
				return {"available": false, "reason": tr("ERR_NO_RAINWATER")}
		"Eat Meal":
			if inventory_system.get_total_qty("cooked_meal") <= 0 and inventory_system.get_total_qty("canned_ration") <= 0:
				return {"available": false, "reason": tr("ERR_NO_FOOD")}
		"Drink Water":
			if inventory_system.get_total_qty("clean_water_bottle") <= 0:
				return {"available": false, "reason": tr("ERR_NO_WATER")}
		"Craft Mechanical Parts":
			if inventory_system.get_total_qty("scrap_materials") < 2:
				return {"available": false, "reason": tr("ERR_NO_SCRAP")}
		"Fabricate Heavy Parts":
			if inventory_system.get_total_qty("scrap_materials") < 1:
				return {"available": false, "reason": tr("ERR_NO_SCRAP")}
		"Use Medicine", "Enhanced Medical Treatment":
			if inventory_system.get_total_qty("field_medkit") <= 0:
				return {"available": false, "reason": tr("ERR_NO_MEDS")}
		"Repair Engine", "Service Engine":
			if inventory_system.get_total_qty("mechanical_parts") <= 0:
				return {"available": false, "reason": tr("ERR_NO_PARTS")}
		"Refuel (+50L)":
			if inventory_system.get_total_qty("diesel_jerrycan") <= 0:
				return {"available": false, "reason": tr("ERR_NO_FUEL_CAN")}
		"Collect Purified Water", "Harvest Vegetables":
			if construction_manager != null and station_id != "":
				var frec: Dictionary = construction_manager.get_furniture_by_station_id(station_id)
				if int(frec.get("prod_buffered", 0)) <= 0:
					return {"available": false, "reason": tr("BUILD_PROD_GROWING")}
		"Repair Furniture":
			if construction_manager != null and station_id != "":
				var frec: Dictionary = construction_manager.get_furniture_by_station_id(station_id)
				if float(frec.get("durability", 100.0)) >= 99.0:
					return {"available": false, "reason": tr("BUILD_ERR_FULL_DURABILITY")}
			if inventory_system.get_total_qty("scrap_materials") < 1:
				return {"available": false, "reason": tr("ERR_NO_SCRAP")}
		"Upgrade Furniture":
			if construction_manager != null and station_id.begins_with("built_"):
				var uchk: Dictionary = construction_manager.can_upgrade_furniture(station_id.substr(6))
				if not bool(uchk.get("ok", false)):
					return {"available": false, "reason": str(uchk.get("reason", ""))}
	return {"available": true, "reason": ""}


func _tr_action(action_name: String) -> String:
	return tr(str(ACTION_TR_KEYS.get(action_name, action_name)))


func _try_open_dedicated_station_modal(station_id: String) -> bool:
	match station_id:
		"dd_resource_storage", "dd_personal_storage":
			_close_station_card()
			_open_inventory()
			return true
		"dd_kitchen":
			_close_station_card()
			_open_kitchen_panel()
			return true
		"dd_radio":
			_close_station_card()
			_open_radio_panel()
			return true
		"dd_workbench":
			_close_station_card()
			_open_workbench_panel()
			return true
		"dd_medical":
			_close_station_card()
			_open_medical_panel()
			return true
		"loco_driver_cabin", "loco_train_controls":
			_close_station_card()
			_open_locomotive_panel()
			return true
	if stations.has(station_id):
		var st_n: Node3D = stations[station_id]
		var built_iid := str(st_n.get_meta("built_item_id", ""))
		var large_type := str(st_n.get_meta("large_station_type", ""))
		if built_iid == "storage_shelf":
			_close_station_card()
			_open_inventory()
			return true
		elif built_iid == "cooking_stove" or large_type == "improved_stove":
			_close_station_card()
			_open_kitchen_panel()
			return true
		elif built_iid == "workbench" or large_type == "workbench_tier2":
			_close_station_card()
			_open_workbench_panel()
			return true
		elif built_iid == "medical_bed":
			_close_station_card()
			_open_medical_panel()
			return true
	return false


func is_survivor_at_station(station_id: String, surv: CharacterBody3D = null) -> bool:
	var s: CharacterBody3D = surv if surv != null else active_survivor
	if s == null or not stations.has(station_id):
		return false
	var st: Node3D = stations[station_id]
	if String(s.current_region_id) != String(st.region_id):
		return false
	var ap: Vector3 = st.approach_point
	return absf(s.position.x - ap.x) <= STATION_INTERACT_ARRIVAL_DIST and absf(s.position.y - ap.y) <= 0.55


func get_pending_walk_station_id() -> String:
	return _pending_walk_station_id


func cancel_pending_station_walk(stop_movement: bool = false) -> void:
	if _pending_walk_station_id != "":
		if station_markers.has(_pending_walk_station_id):
			var old_btn: Node = station_markers[_pending_walk_station_id]
			if is_instance_valid(old_btn) and old_btn.has_method("set_pending_walk_target"):
				old_btn.set_pending_walk_target(false)
		_pending_walk_station_id = ""
		_pending_walk_expected_dest = Vector3.ZERO
		_pending_walk_expected_region = ""
		_pending_walk_survivor = null
	if stop_movement and active_survivor != null:
		active_survivor.cancel_current_action(false)


func _set_pending_station_walk(station_id: String, run_mode: bool = false) -> void:
	if active_survivor == null or not stations.has(station_id):
		return
	cancel_pending_station_walk(false)
	_close_station_card()
	var st: Node3D = stations[station_id]
	var reg_id: String = str(st.region_id)
	var ap: Vector3 = st.approach_point
	_pending_walk_station_id = station_id
	_pending_walk_expected_region = reg_id
	_pending_walk_survivor = active_survivor
	if station_markers.has(station_id):
		var m_btn: Node = station_markers[station_id]
		if is_instance_valid(m_btn) and m_btn.has_method("set_pending_walk_target"):
			m_btn.set_pending_walk_target(true)
	active_survivor.command_move_to(reg_id, ap, run_mode)
	if active_survivor.nav_agent != null and not active_survivor._path.is_empty():
		_pending_walk_expected_dest = active_survivor.nav_agent.target_position
	else:
		_pending_walk_expected_dest = ap
	_show_destination_ring(ap)
	selected_car_id = str(st.car_id)
	_refresh_floor_filter_ui()


func _update_pending_station_walk() -> void:
	if _pending_walk_station_id == "":
		return
	if active_survivor == null or active_survivor != _pending_walk_survivor or _is_active_survivor_away() or not stations.has(_pending_walk_station_id) or _is_any_modal_open():
		cancel_pending_station_walk(false)
		return
	# Detect external mid-walk redirection (e.g. command_move_to elsewhere)
	if not active_survivor._path.is_empty():
		if active_survivor.target_region_id != "" and active_survivor.target_region_id != _pending_walk_expected_region:
			cancel_pending_station_walk(false)
			return
		if active_survivor.nav_agent != null and active_survivor.nav_agent.target_position.distance_to(_pending_walk_expected_dest) > 0.22:
			cancel_pending_station_walk(false)
			return
	if is_survivor_at_station(_pending_walk_station_id, active_survivor) and active_survivor._path.is_empty():
		var arrived_sid: String = _pending_walk_station_id
		cancel_pending_station_walk(false)
		active_survivor.cancel_current_action(false)
		_execute_station_arrival_interaction(arrived_sid)
		return
	if active_survivor._path.is_empty() and not is_survivor_at_station(_pending_walk_station_id, active_survivor):
		cancel_pending_station_walk(false)


func _execute_station_arrival_interaction(station_id: String) -> void:
	if not stations.has(station_id):
		return
	if station_id == "loco_electrical" and train_events != null and bool(train_events.fault_active):
		_dispatch_station_action("loco_electrical", "Stabilize Grid")
		return
	if _try_open_dedicated_station_modal(station_id):
		return
	var st: Node3D = stations[station_id]
	if st.actions.size() == 1:
		var act_name: String = str(st.actions[0])
		var avail: Dictionary = _check_action_availability(act_name, station_id)
		if bool(avail["available"]):
			if str(st.car_id) == "living_double_decker":
				objective_tracker.complete_step("inspect_supplies")
			_dispatch_station_action(station_id, act_name)
			return
	select_station(station_id)


func _on_station_icon_tapped(station_id: String, run_mode: bool = false) -> void:
	if _is_active_survivor_away():
		_show_notification(tr("HUD_SURVIVOR_AWAY"))
		return
	if active_survivor == null or not stations.has(station_id):
		return
	# V0.8.8 Pillar 2: Strict Physical Walk-to-Interact!
	# Do NOT open station UI modals remotely; walk survivor to the station's approach_point first.
	if not is_survivor_at_station(station_id, active_survivor):
		_set_pending_station_walk(station_id, run_mode)
		return
	cancel_pending_station_walk(false)
	_execute_station_arrival_interaction(station_id)


func select_station(station_id: String) -> void:
	if not stations.has(station_id):
		return
	selected_station_id = station_id
	var st: Node3D = stations[station_id]
	selected_car_id = str(st.car_id)
	_refresh_floor_filter_ui()

	station_icon_rect.texture = _get_icon(str(st.icon_name))
	station_title_lbl.text = tr(str(st.display_name))
	station_desc_lbl.text = _format_station_description(st)
	for child in station_actions_box.get_children():
		child.queue_free()

	for act in st.actions:
		var action_name: String = str(act)
		var avail: Dictionary = _check_action_availability(action_name, station_id)
		var is_ok: bool = bool(avail["available"])
		var loc_name := _tr_action(action_name)
		var btn_label := loc_name if is_ok else "%s (%s)" % [loc_name, str(avail["reason"])]
		var act_btn := _make_minimal_btn(btn_label, Vector2(0, 30))
		act_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		act_btn.disabled = not is_ok
		if not is_ok:
			act_btn.modulate = Color(0.62, 0.64, 0.68, 0.72)
		act_btn.pressed.connect(func() -> void: _dispatch_station_action(station_id, action_name))
		station_actions_box.add_child(act_btn)

	station_card.visible = true
	if str(st.car_id) == "living_double_decker":
		objective_tracker.complete_step("inspect_supplies")


func _dispatch_station_action(station_id: String, action_name: String) -> void:
	if active_survivor == null or not stations.has(station_id):
		return
	var avail: Dictionary = _check_action_availability(action_name, station_id)
	if not bool(avail["available"]):
		_show_notification(str(avail["reason"]))
		return

	var st: Node3D = stations[station_id]
	var anchors: Dictionary = st.get_anchors()
	var reg_id: String = str(st.region_id)

	if action_name == "Move Furniture":
		var uid := str(st.get_meta("built_uid", ""))
		var item_id := str(st.get_meta("built_item_id", ""))
		if uid != "" and item_id != "" and construction_manager != null and construction_panel != null:
			_close_station_card()
			if construction_manager.start_preview(item_id, str(st.car_id), int(st.floor_index), uid):
				if camera_rig != null:
					camera_rig.input_enabled = true
				construction_panel.enter_placement_hud(item_id, str(construction_manager.preview_car_id), int(construction_manager.preview_floor))
		return

	if action_name == "Open Inventory":
		_open_inventory()
		objective_tracker.complete_step("inspect_supplies")
		if objective_tracker.is_completed("return_to_train"):
			objective_tracker.complete_step("review_supplies")
		return
	if action_name == "Open Railway Map":
		_close_station_card()
		_open_railway_map()
		return
	if action_name == "Locomotive Controls":
		_close_station_card()
		_open_locomotive_panel()
		return
	if action_name == "Go to Upper Floor (2F)":
		active_survivor.command_move_to("dd_upper", navigation.stair_top, false)
		_show_destination_ring(navigation.stair_top)
		_close_station_card()
		return
	if action_name == "Go to Lower Floor (1F)":
		active_survivor.command_move_to("dd_lower", navigation.stair_bottom, false)
		_show_destination_ring(navigation.stair_bottom)
		_close_station_card()
		return
	if action_name == "Cross to Locomotive":
		var dest: Vector3 = navigation.gangway_right + Vector3(1.2, 0.0, 0.0)
		active_survivor.command_move_to("loco_deck", dest, false)
		_show_destination_ring(dest)
		_close_station_card()
		return

	var anim_name := "interact"
	var duration := 3.5
	var cat := str(st.category)
	match action_name:
		"Sleep (Restore Energy)":
			anim_name = "sleep"; duration = 6.5
		"Rest on Sofa":
			anim_name = "seated_idle"; duration = 4.5
		"Cook Hot Meal":
			anim_name = "cook"; duration = 5.5; cat = "cooking"
		"Boil Rainwater":
			anim_name = "cook"; duration = 4.0; cat = "cooking"
		"Eat Meal":
			anim_name = "eat"; duration = 3.0
		"Drink Water":
			anim_name = "drink"; duration = 2.5
		"Receive Transmissions":
			anim_name = "radio"; duration = 4.5
		"Craft Mechanical Parts", "Maintain Tools", "Repair Engine", "Service Engine":
			anim_name = "repair"; duration = 5.5; cat = "mechanics"
		"Inspect Engine":
			anim_name = "repair"; duration = 2.8; cat = "mechanics"
		"Check Power", "Stabilize Grid":
			anim_name = "electrical_check"; duration = 3.6; cat = "mechanics"
		"Refuel Engine", "Check Fuel":
			anim_name = "refuel"; duration = 3.2; cat = "mechanics"
		"Use Medicine", "Enhanced Medical Treatment":
			anim_name = "medical_treat"; duration = 3.8; cat = "medical"
		"Collect Purified Water", "Harvest Vegetables", "Tend / Harvest Garden", "Filter Rainwater (No Fuel)", "Collect Rainwater Tank":
			anim_name = "storage_reach"; duration = 2.2; cat = "cooking"
		"Fabricate Heavy Parts", "Repair Furniture", "Dismantle Furniture", "Upgrade Furniture":
			anim_name = "repair"; duration = 4.2; cat = "mechanics"
		"Inspect Generator", "Toggle Generator ON/OFF":
			anim_name = "electrical_check"; duration = 2.0; cat = "mechanics"
		"Lock / Unlock Gangway Bulkhead":
			anim_name = "interact"; duration = 1.4; cat = "door"
		"Inspect Supplies", "Check Lockers", "Sort Supplies":
			anim_name = "storage_reach"; duration = 2.6
		"Start Train", "Start / Throttle +", "Throttle -", "Apply Brakes", "Stop Train", "Toggle Headlights":
			anim_name = "loco_operate"; duration = 1.6

	active_survivor.queue_station_action({
		"station_id": station_id,
		"label": action_name,
		"display_label": _tr_action(action_name),
		"anim": anim_name,
		"duration": duration,
		"category": cat,
		"region_id": reg_id,
		"stand_pos": anchors["ApproachPoint"],
		"anchors": anchors,
	}, false, true)
	_show_destination_ring(anchors["ApproachPoint"])
	_close_station_card()


func _on_sleep_time_tick(extra_hours: float) -> void:
	if day_night != null and extra_hours > 0.0:
		day_night.current_hour += extra_hours
		while day_night.current_hour >= 24.0:
			day_night.current_hour -= 24.0
			day_night.current_day = mini(day_night.current_day + 1, day_night.TARGET_SURVIVAL_DAYS)
			day_night.day_changed.emit(day_night.current_day)
		if train_stations_manager != null:
			var rain_or_overcast: bool = (exterior_world == null or bool(exterior_world.rain_enabled) or str(exterior_world.weather_mode) in ["rain", "storm", "overcast", "fog"])
			train_stations_manager.step_large_stations(extra_hours, rain_or_overcast)
		if construction_manager != null:
			var eff_m := float(utilities_manager.get_station_efficiency_mult()) if utilities_manager != null else 1.0
			var bot_b := int(party_manager.get_botanist_planter_bonus()) if party_manager != null else 0
			construction_manager.step_production(extra_hours, eff_m, bot_b)
		_refresh_clock_ui()


func sleep_half_day(surv: CharacterBody3D = null, hours_advance: float = 11.0) -> Dictionary:
	var target_surv: CharacterBody3D = surv if surv != null else active_survivor
	if target_surv == null or target_surv.is_dead:
		return {"ok": false}
	var hrs := clampf(hours_advance, 10.0, 12.0)
	var day_before := int(day_night.current_day) if day_night != null else 1
	var hour_before := float(day_night.current_hour) if day_night != null else 7.5
	_on_sleep_time_tick(hrs)
	var is_extra_bed: bool = (train_stations_manager != null and bool(train_stations_manager.is_station_built("bed_extra")))
	var e_gain := 82.0 if is_extra_bed else 74.0
	var m_gain := 18.0 if is_extra_bed else 14.0
	var hp_heal := 26.0 if is_extra_bed else 20.0
	var rec: Dictionary = target_surv.apply_bed_rest_recovery(e_gain, m_gain, hp_heal, true) if target_surv.has_method("apply_bed_rest_recovery") else {}
	_refresh_survivor_card_ui()
	_refresh_clock_ui()
	return {
		"ok": true,
		"hours_slept": hrs,
		"day_before": day_before,
		"hour_before": hour_before,
		"day_after": int(day_night.current_day) if day_night != null else day_before,
		"hour_after": float(day_night.current_hour) if day_night != null else hour_before,
		"recovery": rec,
	}


func _on_survivor_action_completed(act: Dictionary) -> void:
	_handle_member_action_completed(active_survivor, act)


func _handle_member_action_completed(surv: CharacterBody3D, act: Dictionary) -> void:
	if surv == null or surv.profile == null:
		return
	var action_name := str(act.get("label", ""))
	var sid := str(act.get("station_id", ""))
	var prof: Resource = surv.profile
	var day: int = day_night.current_day
	var clk: String = day_night.get_formatted_clock()
	var built_rec: Dictionary = construction_manager.get_furniture_by_station_id(sid) if (construction_manager != null and sid.begins_with("built_")) else {}
	var station_lv := int(built_rec.get("upgrade_level", 1))

	match action_name:
		"Sleep (Restore Energy)":
			var is_extra_bed: bool = (sid == "large_bed_extra" or (train_stations_manager != null and bool(train_stations_manager.is_station_built("bed_extra"))))
			var e_gain := 82.0 if (station_lv >= 2 or is_extra_bed) else 74.0
			var m_gain := 18.0 if (station_lv >= 2 or is_extra_bed) else 14.0
			var hp_heal := 26.0 if (station_lv >= 2 or is_extra_bed) else 20.0
			if surv.has_method("apply_bed_rest_recovery"):
				surv.apply_bed_rest_recovery(e_gain, m_gain, hp_heal, true)
			else:
				surv.apply_stat_delta({"energy": e_gain, "morale": m_gain, "temp_boost": 0.45})
			journal_system.record_event(day, clk, tr("NOTIF_SLEPT") % str(prof.short_name))
			_show_notification(tr("NOTIF_SLEPT") % str(prof.short_name))
			if surv == active_survivor:
				_fire_dialogue("action_success_sleep", 2, 30.0)
		"Rest on Sofa":
			surv.apply_stat_delta({"energy": 18.0, "morale": 12.0})
			journal_system.record_event(day, clk, tr("NOTIF_SOFA") % str(prof.short_name))
			_show_notification(tr("NOTIF_SOFA") % str(prof.short_name))
		"Cook Hot Meal":
			var res: Dictionary = inventory_system.execute_recipe("cook_hot_meal", prof)
			if bool(res["ok"]):
				if station_lv >= 2:
					inventory_system.add_train_item("cooked_meal", 1)
				objective_tracker.complete_step("inspect_supplies")
				objective_tracker.complete_step("check_food_water")
				journal_system.record_event(day, clk, tr("NOTIF_COOKED"))
				_show_notification(tr("NOTIF_COOKED"))
				if surv == active_survivor:
					_fire_dialogue("action_success_cook", 2, 30.0)
			elif surv == active_survivor:
				_fire_dialogue("action_failed", 2, 15.0)
		"Boil Rainwater":
			var res: Dictionary = inventory_system.execute_recipe("boil_water", prof)
			if bool(res["ok"]):
				if station_lv >= 2:
					inventory_system.add_train_item("clean_water_bottle", 1)
				objective_tracker.complete_step("inspect_supplies")
				objective_tracker.complete_step("check_food_water")
				journal_system.record_event(day, clk, tr("NOTIF_BOILED"))
				_show_notification(tr("NOTIF_BOILED"))
			elif surv == active_survivor:
				_fire_dialogue("action_failed", 2, 15.0)
		"Eat Meal":
			if inventory_system.consume_any("cooked_meal", 1):
				var bonus := 1.0 if int(prof.skill_cooking) >= 50 else 0.90
				surv.apply_stat_delta({"satiety": 38.0 * bonus, "morale": 9.0, "temp_boost": 0.4})
				objective_tracker.complete_step("inspect_supplies")
				objective_tracker.complete_step("check_food_water")
				_show_notification(tr("NOTIF_ATE_HOT") % str(prof.short_name))
				if surv == active_survivor:
					_fire_dialogue("action_success_meal", 2, 35.0)
			elif inventory_system.consume_any("canned_ration", 1):
				surv.apply_stat_delta({"satiety": 22.0, "morale": 2.0})
				objective_tracker.complete_step("inspect_supplies")
				objective_tracker.complete_step("check_food_water")
				_show_notification(tr("NOTIF_ATE_CAN") % str(prof.short_name))
				if surv == active_survivor:
					_fire_dialogue("action_success_meal", 2, 35.0)
			elif surv == active_survivor:
				_fire_dialogue("action_failed", 2, 15.0)
		"Drink Water":
			if inventory_system.consume_any("clean_water_bottle", 1):
				surv.apply_stat_delta({"hydration": 36.0})
				objective_tracker.complete_step("inspect_supplies")
				objective_tracker.complete_step("check_food_water")
				_show_notification(tr("NOTIF_DRANK") % str(prof.short_name))
			elif surv == active_survivor:
				_fire_dialogue("action_failed", 2, 15.0)
		"Audit Food & Water":
			objective_tracker.complete_step("inspect_supplies")
			objective_tracker.complete_step("check_food_water")
			_fire_dialogue("inspect_food_water", 3, 25.0, true)
			_open_inventory()
		"Inspect Door Security":
			objective_tracker.complete_step("inspect_supplies")
			surv.apply_stat_delta({"morale": 3.0})
			journal_system.record_event(day, clk, tr("NOTIF_DOOR_OK"))
			_show_notification(tr("NOTIF_DOOR_OK"))
		"Receive Transmissions":
			objective_tracker.complete_step("listen_radio")
			journal_system.record_discovery_localized(
				"shortwave_relay_day_%02d" % day,
				"Phát hiện tín hiệu chuyển tiếp vô tuyến đường sắt phía Đông (Ngày %02d)." % day,
				"Shortwave eastern rail relay detected (Day %02d)." % day
			)
			journal_system.record_event(day, clk, "%s: %s" % [str(prof.short_name), tr("A_LISTEN_RADIO")])
			_fire_dialogue("radio_checked", 3, 25.0)
			_trigger_radio_scan("station" if locomotive_system.is_stationary() else "travel")
		"Observe Exterior":
			_fire_dialogue("weather_rain", 2, 40.0)
			if railway_network != null and locomotive_system.is_stationary():
				railway_network.mark_location_observed(railway_network.current_location_id)
				_show_notification(tr("NOTIF_OBSERVED") % railway_network.get_location_name(railway_network.current_location_id))
		"Craft Mechanical Parts":
			var res: Dictionary = inventory_system.execute_recipe("craft_parts", prof)
			if bool(res["ok"]):
				journal_system.record_event(day, clk, tr("NOTIF_CRAFTED"))
				_show_notification(tr("NOTIF_CRAFTED"))
				if surv == active_survivor:
					_fire_dialogue("action_success_repair", 2, 30.0)
			elif surv == active_survivor:
				_fire_dialogue("action_failed", 2, 15.0)
		"Maintain Tools":
			surv.apply_stat_delta({"morale": 4.0})
			_show_notification(tr("NOTIF_TOOLS_OK"))
		"Use Medicine":
			if inventory_system.consume_any("field_medkit", 1):
				var eff := float(prof.medicine_effectiveness_multiplier) + float(prof.medical_station_bonus) * 0.5
				if surv.has_method("apply_medical_item"):
					surv.apply_medical_item("field_medkit", eff)
				else:
					surv.apply_stat_delta({"health": 60.0 * eff, "infection": -30.0 * eff, "morale": 5.0})
				journal_system.record_event(day, clk, tr("NOTIF_MED_USED"))
				_show_notification(tr("NOTIF_MED_USED"))
				if surv == active_survivor:
					_fire_dialogue("action_success_medicine", 2, 25.0)
			elif surv == active_survivor:
				_fire_dialogue("action_failed", 2, 15.0)
		"Inspect Engine":
			objective_tracker.complete_step("inspect_locomotive")
			objective_tracker.complete_step("inspect_engine_fuel")
			_show_notification(tr("NOTIF_ENGINE_COND") % locomotive_system.engine_condition)
			_fire_dialogue("engine_checked", 3, 25.0)
		"Check Fuel":
			objective_tracker.complete_step("inspect_locomotive")
			objective_tracker.complete_step("inspect_engine_fuel")
			_show_notification(tr("NOTIF_FUEL_LVL") % locomotive_system.fuel_liters)
			_fire_dialogue("engine_checked", 2, 30.0)
		"Repair Engine", "Service Engine":
			objective_tracker.complete_step("inspect_locomotive")
			objective_tracker.complete_step("inspect_engine_fuel")
			if inventory_system.consume_any("mechanical_parts", 1):
				var base_g := float(_journey_balance.base_engine_repair_gain) if _journey_balance != null else 18.0
				var mult := float(_journey_balance.tomasz_repair_efficiency_mult) if (_journey_balance != null and int(prof.skill_mechanics) >= 80) else 1.0
				var gain := base_g * mult
				if action_name == "Service Engine":
					locomotive_system.service_engine_maintenance(gain * 0.7)
				else:
					locomotive_system.repair_engine(gain)
				journal_system.record_event(day, clk, tr("NOTIF_ENGINE_FIXED") % locomotive_system.engine_condition)
				journal_system.record_journey_entry(
					"repair_%d_%s_%d" % [day, clk, int(locomotive_system.engine_condition)],
					day, clk, "mechanical",
					"%s sửa chữa động cơ Diesel (độ bền hiện tại: %.0f%%)." % [str(prof.short_name), locomotive_system.engine_condition],
					"%s repaired the Diesel Engine (condition now %.0f%%)." % [str(prof.short_name), locomotive_system.engine_condition]
				)
				_show_notification(tr("NOTIF_ENGINE_FIXED") % locomotive_system.engine_condition)
				if surv == active_survivor:
					_fire_dialogue("action_success_repair", 2, 25.0)
			elif surv == active_survivor:
				_fire_dialogue("action_failed", 2, 15.0)
		"Refuel (+50L)":
			objective_tracker.complete_step("inspect_locomotive")
			objective_tracker.complete_step("inspect_engine_fuel")
			if inventory_system.consume_any("diesel_jerrycan", 1):
				locomotive_system.refuel(50.0)
				_show_notification(tr("NOTIF_REFUELED"))
			elif surv == active_survivor:
				_fire_dialogue("action_failed", 2, 15.0)
		"Inspect Power", "Inspect Electrical", "Stabilize Grid":
			objective_tracker.complete_step("inspect_locomotive")
			objective_tracker.complete_step("inspect_engine_fuel")
			if train_events != null and bool(train_events.fault_active):
				train_events.repair_electrical_fault(surv)
			else:
				var egain := 22.0 if int(prof.skill_mechanics) >= 80 else 15.0
				locomotive_system.stabilize_electrical(egain)
				_show_notification(tr("NOTIF_ELEC_OK") % locomotive_system.electrical_health)
		"Start Train", "Start / Throttle +":
			objective_tracker.complete_step("inspect_locomotive")
			if not locomotive_system.has_active_route():
				_show_notification(tr("NOTIF_OPEN_MAP"))
				_open_railway_map()
			else:
				var dep_res: Dictionary = locomotive_system.depart_route(true)
				if bool(dep_res.get("ok", false)):
					_on_train_departed_log()
					objective_tracker.complete_step("start_journey")
					exterior_world.motion_enabled = true
					_fire_dialogue("train_started", 4, 20.0, true)
				else:
					_show_notification(str(dep_res.get("reason", "")))
		"Throttle -":
			locomotive_system.adjust_throttle(-1)
		"Apply Brakes", "Stop Train":
			locomotive_system.request_station_stop()
			_show_notification(tr("NOTIF_BRAKING"))
		"Toggle Headlights":
			locomotive_system.toggle_headlights()
			_show_notification(tr("NOTIF_HEADLIGHTS") % (tr("STATE_ON") if locomotive_system.headlights_on else tr("STATE_OFF")))
		"Construct Furniture":
			var b_uid := str(act.get("built_uid", _active_build_uid))
			_active_build_uid = ""
			if construction_manager != null and b_uid != "":
				var bres: Dictionary = construction_manager.complete_build(b_uid)
				if bool(bres.get("ok", false)):
					var brec: Dictionary = bres["record"]
					var iname := ConstructionCatalog.get_localized_name(str(brec["item_id"]))
					var cname: String = str(train_assembly.get_carriage_display_name(str(brec["car_id"])))
					journal_system.record_event(day, clk, tr("NOTIF_BUILD_DONE") % [iname, cname])
					_show_notification(tr("NOTIF_BUILD_DONE") % [iname, cname])
					if surv == active_survivor:
						_fire_dialogue("action_success_repair", 2, 25.0)
		"Build Large Station":
			var st_type: String = str(act.get("large_station_type", _active_large_station_build_type))
			_active_large_station_build_type = ""
			if train_stations_manager != null and st_type != "":
				var c_res: Dictionary = train_stations_manager.complete_station_build(st_type)
				if bool(c_res.get("ok", false)):
					var def_d: Dictionary = train_stations_manager.get_station_def(st_type)
					var is_vi_l: bool = TranslationServer.get_locale().begins_with("vi")
					var st_nm: String = str(def_d.get("name_vi" if is_vi_l else "name_en", st_type))
					var car_nm: String = str(train_assembly.get_carriage_display_name(str(def_d.get("car_id", "living_double_decker"))))
					if day_night != null:
						day_night.current_hour += float(act.get("build_minutes", 45)) / 60.0
						while day_night.current_hour >= 24.0:
							day_night.current_hour -= 24.0
							day_night.current_day = mini(day_night.current_day + 1, day_night.TARGET_SURVIVAL_DAYS)
							day_night.day_changed.emit(day_night.current_day)
					journal_system.record_event(day, clk, tr("NOTIF_BUILD_DONE") % [st_nm, car_nm])
					_show_notification(tr("NOTIF_BUILD_DONE") % [st_nm, car_nm])
					if utilities_manager != null:
						utilities_manager.large_stove_heat_bonus_c = float(train_stations_manager.get_cabin_heat_bonus_c())
		"Tend / Harvest Garden", "Filter Rainwater (No Fuel)", "Collect Rainwater Tank":
			if train_stations_manager != null and stations.has(sid):
				var l_type: String = str(stations[sid].get_meta("large_station_type", ""))
				if l_type != "":
					var u_res: Dictionary = train_stations_manager.execute_station_utility_action(l_type)
					var is_vi_u: bool = TranslationServer.get_locale().begins_with("vi")
					var u_msg: String = str(u_res.get("msg_vi" if is_vi_u else "msg_en", ""))
					if u_msg != "":
						_show_notification(u_msg)
						if bool(u_res.get("ok", false)):
							journal_system.record_event(day, clk, u_msg)
		"Collect Purified Water", "Harvest Vegetables":
			if construction_manager != null and sid.begins_with("built_"):
				var uid := sid.substr(6)
				var cres: Dictionary = construction_manager.collect_production(uid)
				if bool(cres.get("ok", false)):
					var qty := int(cres["qty"])
					var out_id := str(cres["item_id"])
					var iname := ItemDB.get_localized_name(out_id)
					_show_notification(tr("NOTIF_COLLECTED_PROD") % [iname, qty, inventory_system.get_train_qty(out_id)])
					journal_system.record_event(day, clk, tr("NOTIF_COLLECTED_PROD") % [iname, qty, inventory_system.get_train_qty(out_id)])
		"Enhanced Medical Treatment":
			if inventory_system.consume_any("field_medkit", 1):
				var station_mult := (1.35 if station_lv >= 2 else 1.15) + float(prof.medical_station_bonus)
				if party_manager != null:
					station_mult += float(party_manager.get_nurse_medical_bonus()) * 0.5
				var eff := float(prof.medicine_effectiveness_multiplier) * station_mult
				if surv.has_method("apply_medical_item"):
					surv.apply_medical_item("field_medkit", eff)
				else:
					surv.apply_stat_delta({"health": 60.0 * eff, "infection": -45.0 * eff, "morale": 8.0})
				journal_system.record_event(day, clk, tr("NOTIF_MED_USED"))
				_show_notification(tr("NOTIF_MED_USED"))
				if surv == active_survivor:
					_fire_dialogue("action_success_medicine", 2, 25.0)
		"Fabricate Heavy Parts":
			if inventory_system.consume_any("scrap_materials", 1):
				var out_parts := 3 if station_lv >= 2 else 2
				inventory_system.add_train_item("mechanical_parts", out_parts)
				_show_notification(tr("NOTIF_FAB_HEAVY") % inventory_system.get_train_qty("mechanical_parts"))
				journal_system.record_event(day, clk, tr("NOTIF_FAB_HEAVY") % inventory_system.get_train_qty("mechanical_parts"))
		"Inspect Generator":
			_show_notification(tr("NOTIF_GEN_READY"))
		"Toggle Generator ON/OFF":
			if construction_manager != null and sid.begins_with("built_"):
				var gen_on: bool = construction_manager.toggle_generator(sid.substr(6))
				_show_notification("%s: %s" % [tr("FURN_GENERATOR"), tr("STATE_ON") if gen_on else tr("STATE_OFF")])
		"Upgrade Furniture":
			if construction_manager != null and sid.begins_with("built_"):
				var ures: Dictionary = construction_manager.upgrade_furniture(sid.substr(6))
				if bool(ures.get("ok", false)):
					var uiname := ConstructionCatalog.get_localized_name(str(ures["item_id"]))
					_show_notification(tr("BUILD_UPGRADED_NOTIF") % uiname)
					journal_system.record_event(day, clk, tr("BUILD_UPGRADED_NOTIF") % uiname)
		"Lock / Unlock Gangway Bulkhead":
			if stations.has(sid) and threat_manager != null:
				var g_idx := int(stations[sid].get_meta("gangway_idx", -1))
				if g_idx >= 0:
					var locked: bool = threat_manager.toggle_bulkhead_lock(g_idx, train_assembly, navigation)
					_show_notification(tr("BULKHEAD_LOCKED_NOTIF" if locked else "BULKHEAD_UNLOCKED_NOTIF") % (g_idx + 1))
		"Repair Furniture":
			if construction_manager != null and sid.begins_with("built_") and inventory_system.consume_any("scrap_materials", 1):
				var uid := sid.substr(6)
				if construction_manager.repair_furniture(uid):
					_show_notification(tr("NOTIF_FURN_REPAIRED"))
		"Dismantle Furniture":
			if construction_manager != null and sid.begins_with("built_"):
				var uid := sid.substr(6)
				var dres: Dictionary = construction_manager.dismantle_furniture(uid)
				if bool(dres.get("ok", false)):
					var iname := ConstructionCatalog.get_localized_name(str(dres["item_id"]))
					_show_notification(tr("NOTIF_FURN_DISMANTLED") % iname)
					journal_system.record_event(day, clk, tr("NOTIF_FURN_DISMANTLED") % iname)

	_clear_all_station_progress_rings()
	if selected_station_id == sid and stations.has(sid):
		station_desc_lbl.text = _format_station_description(stations[sid])
	_refresh_survivor_card_ui()
	_save_current_session()


func _on_survivor_action_cancelled(lbl: String) -> void:
	if lbl == "Construct Furniture" and _active_build_uid != "" and construction_manager != null:
		construction_manager.cancel_build(_active_build_uid)
		_active_build_uid = ""
	if _active_large_station_build_type != "" and train_stations_manager != null:
		train_stations_manager.cancel_pending_station_build(_active_large_station_build_type, true)
		_active_large_station_build_type = ""
	_clear_all_station_progress_rings()
	_show_notification(tr("NOTIF_CANCELLED") % _tr_action(lbl))
	_refresh_survivor_action_ui()


func _on_survivor_region_changed(_reg_id: String, car_id: String) -> void:
	# Immediately synchronize HUD floor readout and minimap whenever survivor crosses floors or gangways
	_refresh_survivor_action_ui(true)
	_refresh_train_minimap()
	if car_id == "locomotive":
		objective_tracker.complete_step("inspect_locomotive")
		_fire_dialogue("loco_entered", 3, 60.0, true)
		if _open_loco_on_arrival:
			_open_loco_on_arrival = false
			_open_locomotive_panel()


func _on_inventory_item_used(item_id: String) -> void:
	if active_survivor == null:
		return
	var def: Dictionary = ItemDB.get_item(item_id)
	if not bool(def.get("consumable", false)):
		return
	if not inventory_system.consume_any(item_id, 1):
		return
	if ambient_audio != null and ambient_audio.has_method("play_ui_sfx"):
		ambient_audio.play_ui_sfx("consume")
	if str(def.get("category", "")) == "medicine" and active_survivor.has_method("apply_medical_item"):
		var m_eff: float = float(active_survivor.profile.medicine_effectiveness_multiplier) if active_survivor.profile != null else 1.0
		active_survivor.apply_medical_item(item_id, m_eff)
	else:
		var deltas: Dictionary = {}
		if def.has("satiety"): deltas["satiety"] = float(def["satiety"])
		if def.has("hydration"): deltas["hydration"] = float(def["hydration"])
		if def.has("energy"): deltas["energy"] = float(def["energy"])
		if def.has("morale"): deltas["morale"] = float(def["morale"])
		if def.has("temp_boost"): deltas["temp_boost"] = float(def["temp_boost"])
		if def.has("health"):
			deltas["health"] = float(def["health"]) * float(active_survivor.profile.medicine_effectiveness_multiplier)
		if def.has("infection"):
			deltas["infection"] = float(def["infection"]) * float(active_survivor.profile.medicine_effectiveness_multiplier)
		active_survivor.apply_stat_delta(deltas)
	objective_tracker.complete_step("inspect_supplies")
	objective_tracker.complete_step("check_food_water")
	_refresh_survivor_card_ui()
	_save_current_session()


# =============================================================================
# END DAY, NIGHT PREPARATION & MORNING REPORT
# =============================================================================

func _open_night_prep() -> void:
	if app_mode != AppMode.GAMEPLAY or active_survivor == null or night_prep_panel == null:
		return
	if camera_rig != null:
		camera_rig.input_enabled = false
	var rem_obj := maxi(0, objective_tracker.STEPS.size() - objective_tracker.get_completed_count()) if objective_tracker != null else 0
	var away: bool = (scavenging_manager != null and bool(scavenging_manager.is_expedition_active()))
	var pending_rad: bool = (narrative_events != null and bool(narrative_events.has_pending_event()))
	night_prep_panel.open_night_prep(day_night, active_survivor, locomotive_system, inventory_system, night_cycle_manager, rem_obj, away, pending_rad, party_manager)


func _on_stop_train_for_night() -> void:
	if locomotive_system != null:
		locomotive_system.request_station_stop()
		locomotive_system.current_speed_kmh = 0.0
		locomotive_system.current_speed_mps = 0.0
		locomotive_system.target_speed_kmh = 0.0
		locomotive_system.target_speed_mps = 0.0
		locomotive_system.throttle_notch = 0
	if exterior_world != null:
		exterior_world.set_synced_speed(0.0)


func _on_night_confirmed(role: String) -> void:
	if night_prep_panel != null:
		night_prep_panel.visible = false
	if active_survivor == null or night_cycle_manager == null:
		return
	var raining: bool = (exterior_world != null and exterior_world.rain_enabled)
	var away: bool = (scavenging_manager != null and bool(scavenging_manager.is_survivor_away()))
	var pending_rad: bool = (narrative_events != null and bool(narrative_events.has_pending_event()))
	var report: Dictionary = night_cycle_manager.simulate_night(role, active_survivor, day_night, locomotive_system, inventory_system, raining, away, pending_rad, railway_network)
	if not bool(report.get("ok", false)):
		_show_notification(str(report.get("reason", "")))
		_on_modal_closed()
		return

	var new_day := int(report.get("new_day", day_night.current_day))
	for l in report.get("lines", []):
		journal_system.record_event(new_day, "06:30", str(l))
	var f_used := int(report.get("food_used", 0))
	var w_used := int(report.get("water_used", 0))
	var fuel_u := float(report.get("fuel_used", 0.0))
	var sname := str(active_survivor.profile.short_name) if (active_survivor != null and active_survivor.profile != null) else "Survivor"
	var role_vi_map := {"sleep": "ngủ trên giường", "guard": "canh gác", "drive": "lái tàu xuyên đêm", "repair": "sửa chữa ban đêm"}
	var role_en_map := {"sleep": "slept in bed", "guard": "stood guard", "drive": "drove overnight", "repair": "repaired equipment"}
	var fuel_vi := (" • Dầu tiêu hao: %.1f L" % fuel_u) if fuel_u > 0.05 else ""
	var fuel_en := (" • Fuel used: %.1f L" % fuel_u) if fuel_u > 0.05 else ""
	journal_system.record_journey_entry(
		"overnight_day_%02d" % new_day, new_day, "06:30", "overnight",
		"%s %s qua đêm → Sáng Ngày %02d (Khẩu phần: -%d thức ăn, -%d nước sạch%s)." % [sname, str(role_vi_map.get(role, "nghỉ qua đêm")), new_day, f_used, w_used, fuel_vi],
		"%s %s overnight → Day %02d Morning (Rations: -%d food, -%d clean water%s)." % [sname, str(role_en_map.get(role, "rested")), new_day, f_used, w_used, fuel_en],
		{"source": "overnight"}
	)
	journal_system.add_reflection(new_day, "%s — %s" % [tr("HUD_DAY_FMT") % [new_day, 100], str(report.get("condition", ""))])
	if threat_manager != null:
		threat_manager.on_night_completed(1 if role == "guard" else 0, not bool(locomotive_system.engine_started))
	_refresh_clock_ui()
	_refresh_survivor_card_ui()
	_refresh_survivor_action_ui(true)
	_refresh_contextual_journey_hud()
	_save_current_session()
	if morning_report_panel != null:
		morning_report_panel.show_report(report)


func _execute_party_overnight(role_map: Dictionary) -> void:
	if night_prep_panel != null:
		night_prep_panel.visible = false
	if party_manager == null or night_cycle_manager == null:
		return
	var raining: bool = (exterior_world != null and exterior_world.rain_enabled)
	var away: bool = (scavenging_manager != null and bool(scavenging_manager.is_expedition_active()))
	var pending_rad: bool = (narrative_events != null and bool(narrative_events.has_pending_event()))
	var report: Dictionary = night_cycle_manager.simulate_party_night(role_map, party_manager, day_night, locomotive_system, inventory_system, raining, away, pending_rad, railway_network)
	if not bool(report.get("ok", false)):
		_show_notification(str(report.get("reason", "")))
		_on_modal_closed()
		return
	var new_day := int(report.get("new_day", day_night.current_day))
	for l in report.get("lines", []):
		journal_system.record_event(new_day, "06:30", str(l))
	var f_used := int(report.get("food_used", 0))
	var w_used := int(report.get("water_used", 0))
	journal_system.record_journey_entry(
		"overnight_day_%02d" % new_day, new_day, "06:30", "overnight",
		"Đoàn tàu hoàn tất phân công đêm → Sáng Ngày %02d (Khẩu phần: -%d thức ăn, -%d nước sạch)." % [new_day, f_used, w_used],
		"Train crew completed overnight shifts → Day %02d Morning (Rations: -%d food, -%d clean water)." % [new_day, f_used, w_used],
		{"source": "overnight"}
	)
	if threat_manager != null:
		threat_manager.on_night_completed(int(report.get("guards_count", 0)), not bool(locomotive_system.engine_started))
	_refresh_clock_ui()
	_refresh_survivor_card_ui()
	_refresh_survivor_action_ui(true)
	_refresh_contextual_journey_hud()
	if v060 != null:
		v060.refresh_hud()
	_save_current_session()
	if morning_report_panel != null:
		morning_report_panel.show_report(report)


func _on_new_day_started(new_day: int) -> void:
	if night_cycle_manager != null and int(night_cycle_manager._last_completed_morning_day) == new_day:
		return
	if active_survivor != null and active_survivor.profile != null:
		journal_system.add_reflection(new_day, "%s: %s" % [tr("HUD_DAY_FMT") % [new_day, 100], active_survivor.get_condition_summary()])
	_save_current_session()


# =============================================================================
# DIALOGUE, PROGRESS RINGS & FLOATING MARKERS
# =============================================================================

func _check_contextual_stat_dialogue(delta: float) -> void:
	if active_survivor == null:
		return
	if vignette_light_material != null and active_survivor.has_method("get_exhaustion_vignette_boost"):
		var v_boost: float = float(active_survivor.get_exhaustion_vignette_boost())
		vignette_light_material.set_shader_parameter("vignette_strength", clampf(0.44 + v_boost, 0.40, 0.84))
		if v_boost > 0.10 and vignette_light_rect != null:
			vignette_light_rect.visible = true
	_low_stat_check_accum += delta
	_idle_thought_accum += delta
	if _low_stat_check_accum >= 4.5:
		_low_stat_check_accum = 0.0
		if "psych_state" in active_survivor and str(active_survivor.psych_state) == "madness":
			var is_vi_h := TranslationServer.get_locale().begins_with("vi")
			var w_line: String = active_survivor.get_random_hallucination_whisper(is_vi_h) if active_survivor.has_method("get_random_hallucination_whisper") else "...Ai đang gõ ngoài cửa sổ?..."
			_on_dialogue_displayed({"text": w_line})
			return
		if active_survivor.hydration < 30.0:
			_fire_dialogue("low_hydration", 3, 75.0)
		elif active_survivor.satiety < 30.0:
			_fire_dialogue("low_satiety", 3, 75.0)
		elif active_survivor.energy < 28.0:
			_fire_dialogue("low_energy", 2, 75.0)
		elif active_survivor.morale < 32.0:
			_fire_dialogue("low_morale", 2, 90.0)
		elif locomotive_system != null and locomotive_system.fuel_liters < 120.0:
			_fire_dialogue("low_fuel", 3, 90.0)
		elif locomotive_system != null and locomotive_system.engine_condition < 65.0:
			_fire_dialogue("mechanical_issue", 2, 95.0)

	if _idle_thought_accum >= 32.0:
		_idle_thought_accum = 0.0
		if _dialogue_hide_timer <= 0.0 and _bubble_hide_timer <= 0.0:
			if exterior_world != null and exterior_world.rain_enabled and (Time.get_ticks_msec() % 3 == 0):
				_fire_dialogue("weather_rain", 1, 90.0)
			else:
				_fire_dialogue("idle_thought", 1, 65.0)


func _fire_dialogue(event_key: String, priority: int = 1, cooldown: float = 45.0, one_time: bool = false) -> void:
	if dialogue_system != null and day_night != null:
		dialogue_system.trigger_event(event_key, priority, cooldown, one_time, day_night.current_day, day_night.get_formatted_clock())


func _show_notification(msg: String) -> void:
	if dialogue_panel == null:
		return
	dlg_speaker_lbl.text = tr("HUD_TRAIN_LOG")
	dlg_text_lbl.text = msg
	dlg_portrait.visible = false
	dialogue_panel.visible = true
	_dialogue_hide_timer = 4.2


func _on_dialogue_displayed(entry: Dictionary) -> void:
	# Reference-inspired overhead smoky speech bubble directly near the survivor (Section 12!):
	# Avoids permanently occupying the bottom of the screen and prevents duplicate display.
	var sm := get_node_or_null("/root/SettingsManager")
	var dur: float = float(sm.dialogue_duration_sec) if sm != null else 7.5
	var txt_px: int = int(sm.dialogue_text_size) if sm != null else 13
	var full_txt := str(entry.get("text", ""))
	if speech_bubble_panel != null:
		speech_bubble_lbl.add_theme_font_size_override("font_size", clampi(txt_px, 11, 15))
		speech_bubble_lbl.text = full_txt
		speech_bubble_panel.reset_size()
		speech_bubble_panel.visible = true
		_bubble_hide_timer = dur
		# Force immediate screen-space re-projection so bubble snaps cleanly above nameplate on frame 0
		_last_float_head_wp = Vector3(1e9, 1e9, 1e9)
		_update_survivor_floating_elements()
	if dialogue_panel != null:
		dialogue_panel.visible = false
		_dialogue_hide_timer = 0.0


func _update_active_station_progress_ring() -> void:
	if active_survivor == null:
		return
	var act_sid: String = active_survivor.get_active_station_id()
	var prog: float = active_survivor.get_current_action_progress()
	var rem: float = active_survivor.get_current_action_remaining_sec()
	for sid in station_markers.keys():
		var btn: Button = station_markers[sid]
		if str(sid) == act_sid and prog > 0.005:
			btn.set_action_progress(prog, rem)
		elif btn.action_progress > 0.0:
			btn.set_action_progress(0.0, 0.0)


func _clear_all_station_progress_rings() -> void:
	for sid in station_markers.keys():
		var btn: Button = station_markers[sid]
		btn.set_action_progress(0.0, 0.0)


func _update_survivor_floating_elements() -> void:
	if active_survivor == null or camera_rig == null or camera_rig.camera == null:
		return
	if _is_active_survivor_away():
		if survivor_name_tag != null: survivor_name_tag.visible = false
		if speech_bubble_panel != null: speech_bubble_panel.visible = false
		return
	var cam: Camera3D = camera_rig.camera
	var sm := get_node_or_null("/root/SettingsManager")
	var show_name: bool = (sm == null or bool(sm.show_character_name_tag))
	var head_wp: Vector3 = active_survivor.get_nameplate_world_pos()
	var vp := get_viewport()
	var vp_size := vp.get_visible_rect().size if vp != null else Vector2(1280.0, 720.0)
	# DE-03 Fix: Include cam.size (orthographic zoom) and viewport size in cache check so Overview/Reset/Zoom ALWAYS re-project!
	var bubble_vis: bool = (speech_bubble_panel != null and speech_bubble_panel.visible)
	var bubble_cur_sz: Vector2 = speech_bubble_panel.size if bubble_vis else Vector2.ZERO
	var same_head := head_wp.distance_squared_to(_last_float_head_wp) < 0.00002
	var same_cam := cam.global_position.distance_squared_to(_last_float_cam_pos) < 0.00002
	var same_zoom := absf(cam.size - _last_float_cam_size) < 0.001
	var same_vp := vp_size.distance_squared_to(_last_float_vp_size) < 0.5
	var same_bubble := (bubble_vis == _last_bubble_visible) and (bubble_cur_sz.distance_squared_to(_last_bubble_size) < 0.5)
	if same_head and same_cam and same_zoom and same_vp and same_bubble:
		if survivor_name_tag != null:
			survivor_name_tag.visible = show_name and not cam.is_position_behind(head_wp)
		return
	_last_float_head_wp = head_wp
	_last_float_cam_pos = cam.global_position
	_last_float_cam_size = cam.size
	_last_float_vp_size = vp_size
	_last_bubble_visible = bubble_vis

	var head_sp := cam.unproject_position(head_wp)
	var head_behind := cam.is_position_behind(head_wp)
	var name_top_y := head_sp.y - 6.0

	if survivor_name_tag != null:
		if show_name and not head_behind:
			survivor_name_tag.visible = true
			var tag_sz := survivor_name_tag.get_combined_minimum_size()
			var w := maxf(survivor_name_tag.size.x, tag_sz.x)
			var h := maxf(survivor_name_tag.size.y, tag_sz.y)
			survivor_name_tag.position = Vector2(head_sp.x - w * 0.5, head_sp.y - h - 2.0)
			name_top_y = survivor_name_tag.position.y
		else:
			survivor_name_tag.visible = false

	if speech_bubble_panel != null and speech_bubble_panel.visible:
		if head_behind:
			speech_bubble_panel.visible = false
			_last_bubble_visible = false
		else:
			var bmin := speech_bubble_panel.get_combined_minimum_size()
			var bw := maxf(speech_bubble_panel.size.x, bmin.x)
			var bh := maxf(speech_bubble_panel.size.y, bmin.y)
			_last_bubble_size = Vector2(bw, bh)
			var clamped_x := clampf(head_sp.x - bw * 0.5, 16.0, maxf(16.0, vp_size.x - bw - 16.0))
			# Strict screen-space clearance (12px gap) ABOVE survivor_name_tag so speech bubble NEVER overlaps name tag!
			var target_y := name_top_y - bh - 12.0
			if target_y < 12.0:
				target_y = 12.0
			speech_bubble_panel.position = Vector2(clamped_x, target_y)


func _collapse_manage_drawer() -> void:
	if manage_drawer_box != null and manage_drawer_box.visible:
		manage_drawer_box.visible = false
		if manage_drawer_btn != null:
			manage_drawer_btn.text = tr("HUD_QUICK_MANAGE")
			UITheme.style_tactile_button(manage_drawer_btn, UITheme.FONT_SMALL, false, false, 6, 10, 5)
		_last_marker_sel_sig = ""


func get_active_hud_exclusion_rects() -> Array[Rect2]:
	# Responsive HUD safe-area rectangles excluding all visible active HUD panels (DX-02)
	var rects: Array[Rect2] = []
	var candidates: Array[Control] = [
		top_left_paper_strip, hud_fuel_strip_panel, quick_city_map_btn, quick_build_station_btn, manage_drawer_btn, objectives_btn,
		engine_idle_warn_btn, manage_drawer_box, objective_panel,
		right_top_bar_panel, right_top_bar, train_minimap, floor_switcher_panel, floor_filter_bar, station_card,
		ctx_action_panel, dialogue_panel, survivor_roster_box,
	]
	if v060 != null:
		if v060.top_status_row != null:
			candidates.append(v060.top_status_row)
		if v060.breach_alarm_panel != null:
			candidates.append(v060.breach_alarm_panel)
	for ctrl in candidates:
		if ctrl != null and ctrl.visible:
			var r := ctrl.get_global_rect()
			if r.size.x > 2.0 and r.size.y > 2.0:
				rects.append(r.grow(4.0))
	return rects


func _push_rect_outside_hud(rect: Rect2, hud_rects: Array[Rect2], vp_size: Vector2) -> Vector2:
	var cur := rect
	for _pass in range(3):
		var moved := false
		for hr in hud_rects:
			if cur.intersects(hr):
				# Prefer nudging below top HUD elements or rightward away from left drawer
				if hr.position.y < vp_size.y * 0.45:
					var try_below := hr.end.y + 4.0
					if try_below + cur.size.y <= vp_size.y - 60.0:
						cur.position.y = try_below
						moved = true
					elif hr.end.x + 6.0 + cur.size.x <= vp_size.x - 12.0:
						cur.position.x = hr.end.x + 6.0
						moved = true
				else:
					var try_above := hr.position.y - cur.size.y - 4.0
					if try_above >= 48.0:
						cur.position.y = try_above
						moved = true
		if not moved:
			break
	cur.position.x = clampf(cur.position.x, 8.0, maxf(8.0, vp_size.x - cur.size.x - 8.0))
	cur.position.y = clampf(cur.position.y, 8.0, maxf(8.0, vp_size.y - cur.size.y - 8.0))
	return cur.position


func _update_projected_markers() -> void:
	if camera_rig == null or camera_rig.camera == null:
		return
	var cam: Camera3D = camera_rig.camera
	var vp_size := get_viewport().get_visible_rect().size
	var is_overview: bool = camera_rig.is_overview_active()
	var drawer_vis := (manage_drawer_box != null and manage_drawer_box.visible)
	var obj_vis := (objective_panel != null and objective_panel.visible)
	var surv_car_sig := str(active_survivor.current_car_id) if active_survivor != null else ""
	var custom_name_sig := str(train_assembly.custom_names.hash()) if train_assembly != null else "0"
	var sel_sig := "%s|%s|%d|%dx%d|%s|%s|%s|%s|%s|%s" % [selected_car_id, selected_station_id, selected_floor_filter, int(vp_size.x), int(vp_size.y), str(drawer_vis), str(obj_vis), str(is_overview), surv_car_sig, TranslationServer.get_locale(), custom_name_sig]
	var cam_moved := cam.global_position.distance_squared_to(_last_marker_cam_pos) > 0.00001 or absf(cam.size - _last_marker_cam_size) > 0.001
	var train_swaying: bool = (exterior_world != null and bool(exterior_world.motion_enabled) and float(exterior_world.speed_mps) > 0.05)
	if not cam_moved and sel_sig == _last_marker_sel_sig:
		if not train_swaying:
			return
		_marker_sway_accum += get_process_delta_time()
		if _marker_sway_accum < 0.066:
			return
		_marker_sway_accum = 0.0
	_last_marker_cam_pos = cam.global_position
	_last_marker_cam_size = cam.size
	_last_marker_sel_sig = sel_sig
	var zoomed_out_far := is_overview or (cam.size > ZOOM_HIDE_ROOM_MARKERS_THRESHOLD)
	var hud_rects := get_active_hud_exclusion_rects()

	# Strictly hide off-screen carriage badges (ZERO edge clamping/stacking) & enforce zero HUD/badge overlap!
	var placed_badges: Array[Rect2] = []
	var surv_away := (scavenging_manager != null and bool(scavenging_manager.is_survivor_away()))
	var order: Array = train_assembly.get_car_order() if train_assembly != null else carriage_badges.keys()
	for cid_v in order:
		var cid := str(cid_v)
		if not carriage_badges.has(cid):
			continue
		var badge: Button = carriage_badges[cid]
		var bounds: AABB = train_assembly.get_car_bounds(cid)
		var roof_pos := Vector3(bounds.get_center().x, bounds.end.y + 0.50, 0.0)
		if cam.size < 5.6 or cam.is_position_behind(roof_pos):
			badge.visible = false
			continue
		var sp := cam.unproject_position(roof_pos)
		# Compact short codes in Full Train Overview; detailed custom/localized names when focusing individual carriages
		if is_overview:
			var code: String = train_assembly.get_carriage_short_code(cid)
			var has_surv := (not surv_away) and (cid == surv_car_sig)
			badge.text = (code + "●") if has_surv else code
			badge.custom_minimum_size = Vector2(46, 28)
		else:
			badge.text = train_assembly.get_carriage_display_name(cid)
			badge.custom_minimum_size = Vector2(106, 28)
		var bsz := Vector2(maxf(badge.custom_minimum_size.x, badge.get_combined_minimum_size().x), maxf(badge.custom_minimum_size.y, badge.get_combined_minimum_size().y))
		# Strict in-viewport anchor guard: hide off-screen carriages completely rather than clamping to screen edges!
		var edge_pad_x := 20.0 if is_overview else maxf(28.0, bsz.x * 0.45)
		if sp.x < edge_pad_x or sp.x > vp_size.x - edge_pad_x or sp.y < 16.0 or sp.y > vp_size.y - 28.0:
			badge.visible = false
			continue
		var raw_rect := Rect2(Vector2(sp.x - bsz.x * 0.5, maxf(54.0, sp.y - bsz.y * 0.5)), bsz)
		var bpos := _push_rect_outside_hud(raw_rect, hud_rects, vp_size)
		var brect := Rect2(bpos, bsz)
		var overlaps_badge := false
		for _nudge_pass in range(3):
			var nudged := false
			for pb in placed_badges:
				if brect.intersects(pb.grow(3.0)):
					if pb.end.x + 4.0 + bsz.x <= vp_size.x - 8.0:
						bpos.x = pb.end.x + 4.0
						brect.position = bpos
						nudged = true
					else:
						overlaps_badge = true
						break
			if overlaps_badge or not nudged:
				break
		for pb in placed_badges:
			if brect.intersects(pb.grow(2.0)):
				overlaps_badge = true
				break
		if overlaps_badge:
			badge.visible = false
			continue
		badge.visible = true
		badge.size = bsz
		badge.position = bpos
		placed_badges.append(Rect2(bpos, bsz))
		badge.modulate = Color(1.0, 0.88, 0.58, 1.0) if cid == selected_car_id else Color(0.88, 0.91, 0.94, 0.90)

	var placed_rects: Array[Rect2] = []
	var act_sid: String = active_survivor.get_active_station_id() if active_survivor != null else ""
	for sid in stations.keys():
		var st: Node3D = stations[sid]
		var btn: Button = station_markers.get(sid)
		if btn == null:
			continue
		# During Full Train Overview, hide unnecessary individual station markers for a clean train composition
		if is_overview:
			btn.visible = false
			continue
		var is_sel_st: bool = (str(sid) == selected_station_id)
		var is_act_st: bool = (str(sid) == act_sid)
		var matches_car: bool = (not selected_car_id.is_empty() and str(st.car_id) == selected_car_id)
		var matches_floor: bool = (selected_floor_filter == -1 or str(st.car_id) == "locomotive" or int(st.floor_index) == selected_floor_filter)
		if not (is_sel_st or is_act_st or (matches_car and matches_floor and not zoomed_out_far)):
			btn.visible = false
			continue
		var wp: Vector3 = st.get_marker_world_pos()
		if is_act_st:
			wp.y += 0.42
		if cam.is_position_behind(wp):
			btn.visible = false
			continue
		var bsz := Vector2(maxf(btn.size.x, 38.0), maxf(btn.size.y, 38.0))
		var raw_sp := cam.unproject_position(wp)
		if raw_sp.x < -16.0 or raw_sp.x > vp_size.x + 16.0:
			btn.visible = false
			continue
		btn.visible = true
		var pos := raw_sp - (bsz * 0.5)
		pos = _push_rect_outside_hud(Rect2(pos, bsz), hud_rects, vp_size)
		var rect := Rect2(pos, bsz + Vector2(6.0, 6.0))
		for _try in range(4):
			var hit := false
			for other in placed_rects:
				if rect.intersects(other):
					pos.y -= (bsz.y + 6.0)
					rect.position = pos
					hit = true
					break
			if not hit:
				break
		pos = _push_rect_outside_hud(Rect2(pos, bsz), hud_rects, vp_size)
		placed_rects.append(Rect2(pos, bsz + Vector2(4.0, 4.0)))
		btn.position = pos
		btn.modulate = Color(1.0, 0.88, 0.64, 1.0) if (is_sel_st or is_act_st) else Color(0.94, 0.94, 0.92, 0.92)


# =============================================================================
# HUD REFRESH & LOCALIZATION
# =============================================================================

func _refresh_all_localized_ui() -> void:
	if quick_city_map_btn:
		quick_city_map_btn.text = tr("HUD_QUICK_CITY_MAP")
	if quick_build_station_btn:
		quick_build_station_btn.text = "Xây trạm" if TranslationServer.get_locale().begins_with("vi") else "Build Station"
	if train_stations_manager != null:
		train_stations_manager.refresh_localized_labels()
	if station_build_panel != null and station_build_panel.visible:
		station_build_panel.refresh_ui()
	if manage_drawer_btn:
		manage_drawer_btn.text = tr("HUD_QUICK_MANAGE")
	if cam_focus_btn: cam_focus_btn.text = tr("HUD_STRIP_CHARACTER")
	if cam_train_btn: cam_train_btn.text = tr("HUD_STRIP_OVERVIEW")
	if cam_reset_btn: cam_reset_btn.text = tr("HUD_CAM_RESET")
	if ctx_action_cancel_btn: ctx_action_cancel_btn.text = tr("HUD_CTX_CANCEL")
	if supplies_btn: supplies_btn.text = tr("HUD_OUR_SUPPLIES")
	if build_btn: build_btn.text = tr("HUD_BUILD_MODE")
	if map_btn: map_btn.text = tr("HUD_RAILWAY_MAP")
	if loco_btn: loco_btn.text = tr("HUD_LOCOMOTIVE")
	if station_btn: station_btn.text = tr("HUD_STATION")
	if expedition_btn: expedition_btn.text = tr("HUD_EXPEDITION")
	if settlement_btn: settlement_btn.text = tr("HUD_SETTLEMENT")
	if objectives_btn: objectives_btn.text = tr("HUD_QUICK_OBJECTIVES")
	if end_day_btn: end_day_btn.text = tr("HUD_END_DAY")
	if settings_btn: settings_btn.text = tr("HUD_STRIP_SETTINGS")
	if menu_btn: menu_btn.text = tr("HUD_STRIP_MENU")
	if inv_btn: inv_btn.text = tr("HUD_INVENTORY")
	if journal_btn: journal_btn.text = tr("HUD_JOURNAL")
	if cam_btn: cam_btn.text = tr("HUD_CAMERA")
	for cid in carriage_badges.keys():
		var b: Button = carriage_badges[cid]
		if train_assembly != null:
			b.text = train_assembly.get_carriage_display_name(str(cid))
	_refresh_train_minimap()
	if objective_label != null and objective_tracker != null:
		objective_label.text = objective_tracker.get_current_objective_text()
	_refresh_clock_ui()
	_refresh_survivor_card_ui()
	_refresh_floor_filter_ui()
	_refresh_contextual_journey_hud()
	_apply_night_station_icon_contrast()
	if v060 != null:
		v060.refresh_hud()
	if not selected_station_id.is_empty():
		select_station(selected_station_id)


func _refresh_survivor_card_ui() -> void:
	if active_survivor == null or active_survivor.profile == null:
		return
	var p: Resource = active_survivor.profile
	var pre := "TOMASZ_"
	match str(p.id):
		"elena_markovic": pre = "ELENA_"
		"viktor_novak": pre = "VIKTOR_"
		"maja_zielinska": pre = "MAJA_"
	surv_name_lbl.text = str(p.display_name)
	surv_occ_lbl.text = tr(pre + "OCC")
	surv_cond_lbl.text = "%s • %s" % [str(active_survivor.get_physical_condition()), str(active_survivor.get_mental_condition())]
	if ResourceLoader.exists(str(p.portrait_path)):
		surv_portrait_btn.texture_normal = load(str(p.portrait_path)) as Texture2D

	var hp_val := clampf(float(active_survivor.health), 0.0, 100.0)
	var en_val := clampf(float(active_survivor.energy), 0.0, 100.0)
	if surv_hp_bar != null:
		surv_hp_bar.value = hp_val
	if surv_hp_pct_lbl != null:
		surv_hp_pct_lbl.text = "%.0f%%" % hp_val
	if surv_stamina_bar != null:
		surv_stamina_bar.value = en_val
	if surv_stamina_pct_lbl != null:
		surv_stamina_pct_lbl.text = "%.0f%%" % en_val
	if surv_hunger_lbl != null:
		surv_hunger_lbl.text = "%s %.0f%%" % [tr("DOSSIER_STAT_HUNGER"), clampf(float(active_survivor.satiety), 0.0, 100.0)]
	if surv_thirst_lbl != null:
		surv_thirst_lbl.text = "%s %.0f%%" % [tr("DOSSIER_STAT_THIRST"), clampf(float(active_survivor.hydration), 0.0, 100.0)]
	if surv_morale_lbl != null:
		surv_morale_lbl.text = "%s %.0f%%" % [tr("DOSSIER_STAT_MORALE"), clampf(float(active_survivor.morale), 0.0, 100.0)]
	if surv_wound_badge_panel != null and surv_wound_badge_lbl != null:
		var wb_txt: String = active_survivor.get_wound_badge_text() if active_survivor.has_method("get_wound_badge_text") else ""
		surv_wound_badge_panel.visible = (wb_txt != "")
		if wb_txt != "":
			surv_wound_badge_lbl.text = wb_txt
	if surv_status_dot_style != null:
		if _is_active_survivor_away():
			surv_status_dot_style.bg_color = UITheme.COLOR_AMBER
		elif hp_val < 35.0:
			surv_status_dot_style.bg_color = UITheme.COLOR_CRIMSON
		else:
			surv_status_dot_style.bg_color = UITheme.COLOR_SAFE_GREEN

	_refresh_survivor_action_ui()


func _format_car_floor_label(car_id: String, floor_idx: int) -> String:
	var cname: String = str(train_assembly.get_carriage_display_name(car_id)) if train_assembly != null else car_id
	if car_id == "locomotive":
		return cname
	var fl := tr("HUD_FLOOR_2F_LONG") if floor_idx == 1 else tr("HUD_FLOOR_1F_LONG")
	return "%s · %s" % [cname, fl]


func _refresh_survivor_action_ui(force: bool = false) -> void:
	if active_survivor == null or surv_action_lbl == null:
		return
	# Single authoritative owner of survivor card activity label, progress bar & cancel button (DE-02 + V0.5.3.1 floor sync!)
	var is_away: bool = _is_active_survivor_away()
	var act_lbl: String = tr("HUD_SURVIVOR_AWAY") if is_away else active_survivor.get_current_action_label()
	var prog: float = float(scavenging_manager.get_progress_01()) if (is_away and scavenging_manager != null) else active_survivor.get_current_action_progress()
	var rem: float = 0.0 if is_away else active_survivor.get_current_action_remaining_sec()
	var busy: bool = false if is_away else active_survivor.is_busy()
	var cur_car := str(active_survivor.current_car_id)
	var cur_fl := int(active_survivor.current_floor)
	var dest_info: Dictionary = active_survivor.get_destination_info() if active_survivor.has_method("get_destination_info") else {}
	var has_dest := bool(dest_info.get("has_target", false))
	var dst_car := str(dest_info.get("car_id", ""))
	var dst_fl := int(dest_info.get("floor", -1))
	var loc_sig := "%s:%d>%s:%d:%s" % [cur_car, cur_fl, dst_car, dst_fl, str(has_dest)]
	var full_lbl := ("%s (%.1fs)" % [act_lbl, rem]) if (not is_away and prog > 0.005 and rem > 0.05) else act_lbl
	if not force and full_lbl == _last_action_lbl and absf(prog - _last_action_prog) < 0.005 and busy == _last_action_busy and loc_sig == _last_action_loc_sig:
		return
	_last_action_lbl = full_lbl
	_last_action_prog = prog
	_last_action_busy = busy
	_last_action_loc_sig = loc_sig
	surv_action_lbl.text = full_lbl
	surv_action_bar.visible = (is_away or prog > 0.001)
	surv_action_bar.value = prog
	surv_cancel_btn.visible = busy

	# Bottom-Center Contextual Action & Progress Bar: strictly distinguishes Current Floor vs Destination Floor!
	if ctx_action_panel != null:
		var show_ctx := (not is_away) and busy
		ctx_action_panel.visible = show_ctx
		if show_ctx:
			ctx_action_title_lbl.text = act_lbl
			var cur_txt := _format_car_floor_label(cur_car, cur_fl)
			var loc_txt := cur_txt
			if has_dest and (dst_car != cur_car or dst_fl != cur_fl):
				var dst_txt := _format_car_floor_label(dst_car, dst_fl) if dst_car != cur_car else (tr("HUD_FLOOR_2F_LONG") if dst_fl == 1 else tr("HUD_FLOOR_1F_LONG"))
				loc_txt = tr("HUD_FLOOR_MOVE_FMT") % [cur_txt, dst_txt]
			if prog > 0.005 and rem > 0.05:
				ctx_action_meta_lbl.text = "%s  •  %.1fs" % [loc_txt, rem]
				ctx_action_bar.visible = true
				ctx_action_bar.value = prog
			else:
				ctx_action_meta_lbl.text = loc_txt
				ctx_action_bar.visible = false


func _refresh_clock_ui() -> void:
	if day_night == null:
		return
	if day_short_label != null:
		day_short_label.text = tr("HUD_DAY_SHORT") % day_night.current_day
	if day_clock_label != null:
		day_clock_label.text = day_night.get_formatted_clock()
	var phase_raw: String = day_night.get_phase_name()
	var ext_temp_c := 2 if phase_raw == "Night" else (6 if phase_raw == "Dawn" else (9 if phase_raw == "Overcast Day" else 5))
	if utilities_manager != null:
		ext_temp_c = int(round(utilities_manager.cabin_temp_c))
	if temp_label != null:
		temp_label.text = "%+d°C" % ext_temp_c
	if weather_temp_label != null:
		var phase_tr := tr("HUD_PHASE_DAWN" if phase_raw == "Dawn" else ("HUD_PHASE_DAY" if phase_raw == "Overcast Day" else ("HUD_PHASE_DUSK" if phase_raw == "Dusk" else "HUD_PHASE_NIGHT")))
		var rain_txt := tr("HUD_WEATHER_RAIN") if (exterior_world != null and exterior_world.rain_enabled) else tr("HUD_WEATHER_OVERCAST")
		# Section 10: Clearly distinguish Paused Clock vs Stopped Train vs Engine Idling vs Engine Off!
		var kmh: float = float(locomotive_system.current_speed_kmh) if locomotive_system != null else 0.0
		var tstate: String = str(locomotive_system.travel_state) if locomotive_system != null else "Stationary"
		var eng_on: bool = bool(locomotive_system.engine_started) if locomotive_system != null else false
		var state_txt := ""
		if tstate == "EmergencyStop":
			state_txt = tr("HUD_TRAIN_EMERG")
		elif tstate == "Decelerating" or tstate == "Arriving":
			state_txt = "%s (%.0f km/h)" % [tr("HUD_TRAIN_DECEL"), kmh]
		elif kmh >= 0.5:
			state_txt = "%s %.0f km/h" % [tr("HUD_TRAIN_MOVING"), kmh]
		elif eng_on:
			state_txt = "%s • %s" % [tr("HUD_TRAIN_STOPPED"), tr("HUD_ENGINE_IDLING")]
		else:
			state_txt = "%s • %s" % [tr("HUD_TRAIN_STOPPED"), tr("HUD_ENGINE_OFF")]

		var loc_txt := ""
		var cleared_txt := ""
		if locomotive_system != null and locomotive_system.has_active_route() and railway_network != null and not bool(locomotive_system.is_stationary()):
			loc_txt = "→ %s (%.1fkm)" % [railway_network.get_location_name(locomotive_system.selected_destination_id), locomotive_system.get_remaining_route_km()]
		elif railway_network != null:
			var cid_cur := str(railway_network.current_location_id)
			loc_txt = city_manager.get_city_name(cid_cur, railway_network) if city_manager != null else railway_network.get_location_name(cid_cur)
			if city_manager != null:
				var c_counts: Dictionary = city_manager.get_districts_cleared_counts(cid_cur)
				cleared_txt = tr("HUD_CITY_CLEARED_SHORT_FMT") % [int(c_counts["cleared"]), int(c_counts["total"])]
		if header_city_summary_label != null:
			header_city_summary_label.text = ("%s • %s" % [loc_txt, cleared_txt]) if cleared_txt != "" else loc_txt
		var pause_prefix := ("[%s] " % tr("HUD_TIME_PAUSED")) if bool(day_night.paused) else ""
		weather_temp_label.text = "%s%s • %s • %s" % [pause_prefix, phase_tr, rain_txt, state_txt]

	# Section 11: Contextual Engine Idling Warning chip
	if engine_idle_warn_btn != null and locomotive_system != null:
		var idling: bool = bool(locomotive_system.is_stationary()) and bool(locomotive_system.engine_started) and float(locomotive_system.fuel_liters) > 0.05
		engine_idle_warn_btn.visible = idling
		if idling:
			engine_idle_warn_btn.text = tr("HUD_IDLE_WARNING")

	_refresh_hud_fuel_route_bar()


func get_hud_fuel_route_status() -> Dictionary:
	var cur_f: float = float(locomotive_system.fuel_liters) if locomotive_system != null else 0.0
	var max_f: float = maxf(1.0, float(locomotive_system.fuel_capacity)) if locomotive_system != null else 400.0
	var mech_sk: int = int(active_survivor.profile.skill_mechanics) if (active_survivor != null and active_survivor.profile != null) else 50
	var next_city_id: String = ""
	var req_f: float = 15.0
	var fuel_ok: bool = (cur_f >= req_f)

	if locomotive_system != null and bool(locomotive_system.has_active_route()):
		next_city_id = str(locomotive_system.selected_destination_id)
		var rem_km: float = float(locomotive_system.get_remaining_route_km())
		req_f = JourneyBalanceScript.estimate_fuel_for_distance(rem_km, str(locomotive_system.speed_tier), maxf(float(locomotive_system.engine_condition), 40.0), mech_sk)
		fuel_ok = (cur_f + 0.05 >= req_f) and cur_f > 0.5
	elif city_manager != null and railway_network != null:
		var cur_cid: String = str(railway_network.current_location_id)
		# Prefer forward unvisited neighbor so HUD always shows next city requirement clearly
		var best_unvisited_km: float = 1e9
		var pick_unvisited: String = ""
		for adj in railway_network.adjacency.get(cur_cid, []):
			var tid: String = str(adj.get("to", ""))
			if tid != "" and not bool(railway_network.is_visited(tid)):
				var dkm: float = float(adj.get("distance_km", 20.0))
				if dkm < best_unvisited_km:
					best_unvisited_km = dkm
					pick_unvisited = tid
		if pick_unvisited != "":
			var gate_u: Dictionary = city_manager.evaluate_departure_gate(cur_cid, pick_unvisited, railway_network, locomotive_system, inventory_system, scavenging_manager, mech_sk)
			next_city_id = pick_unvisited
			req_f = float(gate_u.get("required_fuel_l", 15.0))
			fuel_ok = bool(gate_u.get("fuel_ok", cur_f >= req_f))
		else:
			var ready_d: Dictionary = city_manager.get_hud_departure_readiness(cur_cid, railway_network, locomotive_system, inventory_system, scavenging_manager, mech_sk)
			next_city_id = str(ready_d.get("target_city_id", ""))
			req_f = float(ready_d.get("required_fuel_l", 15.0))
			fuel_ok = bool(ready_d.get("fuel_ok", cur_f >= req_f))

	var next_city_name: String = ""
	if next_city_id != "" and railway_network != null:
		next_city_name = city_manager.get_city_name(next_city_id, railway_network) if city_manager != null else railway_network.get_location_name(next_city_id)
	return {
		"current_fuel_l": cur_f,
		"max_fuel_l": max_f,
		"next_city_id": next_city_id,
		"next_city_name": next_city_name,
		"required_fuel_l": req_f,
		"fuel_ok": fuel_ok,
	}


func _refresh_hud_fuel_route_bar() -> void:
	if hud_fuel_bar == null or hud_fuel_label == null:
		return
	var st: Dictionary = get_hud_fuel_route_status()
	var cur_f: float = float(st["current_fuel_l"])
	var max_f: float = float(st["max_fuel_l"])
	var req_f: float = float(st["required_fuel_l"])
	var next_nm: String = str(st["next_city_name"])
	var ok: bool = bool(st["fuel_ok"])
	var vi: bool = TranslationServer.get_locale().begins_with("vi")

	hud_fuel_bar.max_value = max_f
	hud_fuel_bar.value = clampf(cur_f, 0.0, max_f)
	var mark: String = "✓" if ok else ("⚠ Thiếu dầu" if vi else "⚠ Low fuel")
	if next_nm != "":
		hud_fuel_label.text = ("Dầu Diesel: %.0f / %.0fL • Tới %s: cần %.0fL (%s)" % [cur_f, max_f, next_nm, req_f, mark]) if vi else ("Diesel Fuel: %.0f / %.0fL • To %s: need %.0fL (%s)" % [cur_f, max_f, next_nm, req_f, mark])
	else:
		hud_fuel_label.text = ("Dầu Diesel: %.0f / %.0fL (%s)" % [cur_f, max_f, mark]) if vi else ("Diesel Fuel: %.0f / %.0fL (%s)" % [cur_f, max_f, mark])


func _format_station_description(st: Node3D) -> String:
	var base := tr(str(st.description))
	if str(st.car_id) == "locomotive" and locomotive_system != null:
		var t: Dictionary = locomotive_system.get_telemetry()
		match str(st.station_id):
			"loco_train_controls", "loco_driver_cabin":
				return "%s\n%s" % [base, tr("LOCO_NOTCH_FMT") % [int(t["throttle_notch"]), float(t["speed_kmh"])]]
			"loco_diesel_engine", "loco_maintenance":
				return "%s\n%s" % [base, tr("NOTIF_ENGINE_COND") % float(t["engine_condition"])]
			"loco_fuel_monitor":
				return "%s\n%s (%.0f%%)" % [base, tr("NOTIF_FUEL_LVL") % float(t["fuel_liters"]), float(t["fuel_pct"])]
			"loco_electrical", "loco_power_dist":
				return "%s\n%s" % [base, tr("NOTIF_ELEC_OK") % float(t["electrical_health"])]
			"loco_headlights":
				return "%s\n%s" % [base, tr("NOTIF_HEADLIGHTS") % (tr("STATE_ON") if bool(t["headlights_on"]) else tr("STATE_OFF"))]
	if str(st.station_id).begins_with("gangway_lock_") and threat_manager != null:
		var gidx := int(st.get_meta("gangway_idx", -1))
		if gidx >= 0:
			var l_txt := tr("STATE_ON") if threat_manager.is_bulkhead_locked(gidx) else tr("STATE_OFF")
			return "%s\n%s" % [base, tr("BULKHEAD_DESC_STATE") % [l_txt, threat_manager.get_bulkhead_hp(gidx)]]
	if str(st.station_id).begins_with("built_") and construction_manager != null:
		var frec: Dictionary = construction_manager.get_furniture_by_station_id(str(st.station_id))
		if not frec.is_empty():
			var dur := float(frec.get("durability", 100.0))
			var lv := int(frec.get("upgrade_level", 1))
			var buf := int(frec.get("prod_buffered", 0))
			var extra := "Lv.%d  •  %s: %.0f%%" % [lv, tr("BUILD_DURABILITY"), dur]
			if str(frec.get("item_id", "")) == "generator":
				var g_on := bool(frec.get("generator_on", true))
				extra += "  •  %s (+%.1f kW)" % [tr("STATE_ON") if g_on else tr("STATE_OFF"), 4.0 if lv >= 2 else 2.5]
			if buf > 0:
				extra += "  •  %s: +%d" % [tr("BUILD_PROD_READY"), buf]
			return "%s\n%s" % [base, extra]
	return base


func _set_time_speed(key: String, spd: float) -> void:
	if day_night == null:
		return
	day_night.paused = (spd <= 0.0)
	if spd > 0.0:
		day_night.time_scale = spd
	_highlight_speed_button(key)
	_refresh_clock_ui()


func _highlight_speed_button(active_key: String) -> void:
	for k in speed_buttons.keys():
		var b: Button = speed_buttons[k]
		var is_act := (str(k) == active_key)
		UITheme.style_tactile_button(b, UITheme.FONT_SMALL, false, is_act, 5, 8, 4)
		b.modulate = Color.WHITE


func _is_any_modal_open() -> bool:
	return (
		(settings_menu != null and settings_menu.visible)
		or (inventory_panel != null and inventory_panel.visible)
		or (kitchen_panel != null and kitchen_panel.visible)
		or (radio_panel != null and radio_panel.visible)
		or (workbench_panel != null and workbench_panel.visible)
		or (medical_panel != null and medical_panel.visible)
		or (journal_panel != null and journal_panel.visible)
		or (night_prep_panel != null and night_prep_panel.visible)
		or (morning_report_panel != null and morning_report_panel.visible)
		or (railway_map_panel != null and railway_map_panel.visible)
		or (locomotive_panel != null and locomotive_panel.visible)
		or (station_panel != null and station_panel.visible)
		or (scavenging_panel != null and scavenging_panel.visible)
		or (radio_event_panel != null and radio_event_panel.visible)
		or (settlement_panel != null and settlement_panel.visible)
		or (station_build_panel != null and station_build_panel.visible)
		or (construction_panel != null and construction_panel.visible and not construction_panel.is_in_placement_mode())
		or (qa_debug_panel != null and qa_debug_panel.visible)
		or (v060 != null and v060.is_any_v060_modal_open())
	)


func _open_settings(tab_name: String = "general") -> void:
	if camera_rig != null: camera_rig.input_enabled = false
	if settings_menu != null: settings_menu.open_menu(tab_name)


func _open_inventory() -> void:
	if active_survivor == null or inventory_panel == null: return
	if objective_tracker != null:
		objective_tracker.complete_step("inspect_supplies")
		if objective_tracker.is_completed("return_to_train"):
			objective_tracker.complete_step("review_supplies")
	if camera_rig != null: camera_rig.input_enabled = false
	inventory_panel.open_inventory(inventory_system, active_survivor.profile)


func _open_kitchen_panel() -> void:
	if active_survivor == null or kitchen_panel == null: return
	if objective_tracker != null:
		objective_tracker.complete_step("inspect_supplies")
	if camera_rig != null: camera_rig.input_enabled = false
	kitchen_panel.open_kitchen(inventory_system, active_survivor, day_night, journal_system, ambient_audio, train_stations_manager)


func _open_radio_panel() -> void:
	if radio_panel == null: return
	if camera_rig != null: camera_rig.input_enabled = false
	radio_panel.open_radio(self, day_night, railway_network, city_manager, party_manager, journal_system, objective_tracker, ambient_audio)


func _open_workbench_panel() -> void:
	if workbench_panel == null: return
	if camera_rig != null: camera_rig.input_enabled = false
	workbench_panel.open_workbench(inventory_system, active_survivor, locomotive_system, v060, day_night, journal_system, ambient_audio, train_stations_manager)


func _open_station_build_panel(initial_tab: String = "large_stations") -> void:
	if station_build_panel == null:
		return
	_close_station_card()
	if camera_rig != null:
		camera_rig.input_enabled = false
	station_build_panel.open_panel(train_stations_manager, inventory_system, locomotive_system, threat_manager, active_survivor, day_night, journal_system, ambient_audio, initial_tab)


func _on_large_station_build_requested(station_type: String) -> void:
	if train_stations_manager == null or active_survivor == null:
		return
	if _is_active_survivor_away():
		_show_notification(tr("HUD_SURVIVOR_AWAY"))
		return
	var start_res: Dictionary = train_stations_manager.start_physical_station_build(station_type)
	if not bool(start_res.get("ok", false)):
		var is_vi_err: bool = TranslationServer.get_locale().begins_with("vi")
		_show_notification(str(start_res.get("reason_vi" if is_vi_err else "reason_en", "")))
		if station_build_panel != null and station_build_panel.visible:
			station_build_panel.refresh_ui()
		return
	if station_build_panel != null:
		station_build_panel.close_panel()
	cancel_pending_station_walk(false)
	_active_large_station_build_type = station_type
	var slot: Dictionary = start_res["slot"]
	var ap: Vector3 = slot["approach_point"]
	var reg_id: String = str(slot["region_id"])
	var def_d: Dictionary = train_stations_manager.get_station_def(station_type)
	var is_vi_b: bool = TranslationServer.get_locale().begins_with("vi")
	var st_nm: String = str(def_d.get("name_vi" if is_vi_b else "name_en", station_type))
	selected_car_id = str(slot["car_id"])
	_refresh_floor_filter_ui()
	if camera_rig != null:
		camera_rig.focus_world_position(ap, false)
	active_survivor.queue_station_action({
		"station_id": str(def_d.get("station_id", "")),
		"large_station_type": station_type,
		"build_minutes": int(start_res.get("minutes", 45)),
		"label": "Build Large Station",
		"display_label": ("Lắp đặt %s" if is_vi_b else "Installing %s") % st_nm,
		"anim": "repair",
		"duration": float(start_res.get("duration_sec", 3.0)),
		"category": "mechanics",
		"region_id": reg_id,
		"stand_pos": ap,
		"anchors": {
			"ApproachPoint": ap,
			"ActionPoint": ap - Vector3(0.0, 0.0, 0.12),
			"ExitPoint": ap,
			"FacingDirection": PI * 0.94,
		},
	}, false, true)
	_show_destination_ring(ap)


func _open_medical_panel() -> void:
	if medical_panel == null: return
	if camera_rig != null: camera_rig.input_enabled = false
	medical_panel.open_medical(inventory_system, party_manager, active_survivor, day_night, journal_system, ambient_audio)


func _open_journal() -> void:
	if active_survivor == null or journal_panel == null: return
	if camera_rig != null: camera_rig.input_enabled = false
	journal_panel.open_journal(active_survivor, journal_system, dialogue_system)


func _on_modal_closed() -> void:
	if app_mode == AppMode.GAMEPLAY and camera_rig != null and not _is_any_modal_open():
		camera_rig.input_enabled = true


func _close_station_card() -> void:
	selected_station_id = ""
	if station_card != null:
		station_card.visible = false


func _save_current_session() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs == null or active_survivor == null or active_survivor.profile == null:
		return
	var v05 := {
		"railway_network": railway_network.export_save_data() if railway_network != null else {},
		"scavenging": scavenging_manager.export_save_data() if scavenging_manager != null else {},
		"narrative_events": narrative_events.export_save_data() if narrative_events != null else {},
		"settlement": settlement_manager.export_save_data() if settlement_manager != null else {},
		"night_cycle": night_cycle_manager.export_save_data() if night_cycle_manager != null else {},
		"custom_carriage_names": train_assembly.export_custom_names() if train_assembly != null else {},
		"construction": construction_manager.export_save_data() if construction_manager != null else {},
		"large_train_stations": train_stations_manager.export_save_data() if train_stations_manager != null else {},
		"camera_state": camera_rig.export_camera_state() if camera_rig != null else {},
		"environment_state": exterior_world.export_travel_state() if (exterior_world != null and exterior_world.has_method("export_travel_state")) else {},
	}
	if v060 != null:
		v05.merge(v060.export_v060_save_dict(), true)
	gs.save_full_session(
		day_night.current_day,
		day_night.current_hour,
		str(active_survivor.profile.id),
		active_survivor.export_save_data(),
		inventory_system.export_save_data(),
		locomotive_system.export_save_data(),
		objective_tracker.export_save_data(),
		dialogue_system.export_save_data(),
		journal_system.export_save_data(),
		true,
		v05
	)


# =============================================================================
# V0.5.0: RAILWAY MAP, TRAVEL, STATION, SCAVENGING, RADIO & SETTLEMENT HANDLERS
# =============================================================================

func _refresh_contextual_journey_hud() -> void:
	if app_mode != AppMode.GAMEPLAY:
		return
	var exp_active: bool = (scavenging_manager != null and bool(scavenging_manager.is_expedition_active()))
	var all_away: bool = (bool(party_manager.is_all_onboard_crew_away()) if party_manager != null else exp_active)
	var is_stopped: bool = (locomotive_system != null and bool(locomotive_system.is_stationary()))
	if station_btn != null:
		station_btn.visible = is_stopped and not all_away
	if expedition_btn != null:
		expedition_btn.visible = exp_active
	if expedition_banner_btn != null:
		expedition_banner_btn.visible = exp_active
		if exp_active and active_survivor != null and active_survivor.profile != null and railway_network != null:
			var exp: Dictionary = scavenging_manager.get_active_expedition()
			var snames: Array = exp.get("survivor_names", [])
			var team_lbl := ", ".join(snames) if not snames.is_empty() else str(active_survivor.profile.short_name)
			expedition_banner_btn.text = tr("HUD_AWAY_BANNER") % [
				team_lbl,
				railway_network.get_location_name(str(exp.get("location_id", ""))),
				scavenging_manager.get_remaining_hours(),
			]
	_refresh_clock_ui()
	_refresh_survivor_action_ui()


func _open_railway_map() -> void:
	if app_mode != AppMode.GAMEPLAY or railway_map_panel == null:
		return
	_close_station_card()
	if camera_rig != null: camera_rig.input_enabled = false
	objective_tracker.complete_step("open_railway_map")
	railway_map_panel.open_map(railway_network, locomotive_system, day_night, active_survivor, city_manager)


func _on_destination_confirmed(dest_id: String, route: Dictionary) -> void:
	if locomotive_system == null or railway_network == null:
		return
	if locomotive_system.set_route(route, dest_id):
		objective_tracker.complete_step("select_first_station")
		if objective_tracker.is_completed("return_to_train"):
			objective_tracker.complete_step("select_next_destination")
		var dname: String = railway_network.get_location_name(dest_id)
		_show_notification(tr("NOTIF_ROUTE_SET") % [dname, float(route.get("total_distance_km", 0.0))])
		_refresh_clock_ui()
		_save_current_session()


func _open_locomotive_panel() -> void:
	if app_mode != AppMode.GAMEPLAY or locomotive_panel == null:
		return
	_close_station_card()
	if camera_rig != null: camera_rig.input_enabled = false
	var away: bool = _is_active_survivor_away()
	locomotive_panel.open_panel(locomotive_system, railway_network, inventory_system, active_survivor, away, day_night, utilities_manager, threat_manager, city_manager, ambient_audio)
	if ambient_audio != null and ambient_audio.has_method("play_ui_sfx"):
		ambient_audio.play_ui_sfx("open")


func _on_map_go_to_locomotive() -> void:
	# Q-01 Handoff: Navigate survivor directly to locomotive operating deck and open controls on arrival (NEVER auto-starts train!)
	if active_survivor == null:
		_on_modal_closed()
		return
	if _is_active_survivor_away():
		_show_notification(tr("LOCO_ERR_SURVIVOR_AWAY"))
		_on_modal_closed()
		return
	if str(active_survivor.current_car_id) == "locomotive":
		_open_locomotive_panel()
		return
	_open_loco_on_arrival = true
	_on_modal_closed()
	_on_walk_to_loco_requested()


func _on_walk_to_loco_requested() -> void:
	if active_survivor == null or _is_active_survivor_away():
		return
	if stations.has("loco_driver_cabin"):
		var st: Node3D = stations["loco_driver_cabin"]
		active_survivor.command_move_to("loco_deck", st.approach_point, false)
		_show_destination_ring(st.approach_point)


func _on_loco_panel_action(action_id: String, payload: Dictionary) -> void:
	if locomotive_system == null or active_survivor == null:
		return
	var all_away: bool = (bool(party_manager.is_all_onboard_crew_away()) if party_manager != null else _is_active_survivor_away())
	if all_away:
		_show_notification(tr("LOCO_ERR_SURVIVOR_AWAY"))
		return
	# Remote train utility quick-toggles (Aux Generators, Cabin Heating, Silent Running) work whenever crew is onboard
	match action_id:
		"toggle_generators":
			if utilities_manager != null:
				utilities_manager.set_generators_master(not utilities_manager.generators_master_on, construction_manager)
				utilities_manager.step_utilities(0.0, locomotive_system, construction_manager, exterior_world, day_night, threat_manager.silent_running if threat_manager != null else false, false)
				if v060 != null: v060.refresh_hud()
				_save_current_session()
			return
		"set_heating_mode":
			if utilities_manager != null:
				utilities_manager.set_heating_mode(str(payload.get("mode", "eco")))
				utilities_manager.step_utilities(0.0, locomotive_system, construction_manager, exterior_world, day_night, threat_manager.silent_running if threat_manager != null else false, false)
				if v060 != null: v060.refresh_hud()
				_refresh_clock_ui()
				_save_current_session()
			return
		"toggle_silent_running":
			if threat_manager != null:
				threat_manager.set_silent_running(not threat_manager.silent_running, locomotive_system, utilities_manager, construction_manager)
				if utilities_manager != null:
					utilities_manager.step_utilities(0.0, locomotive_system, construction_manager, exterior_world, day_night, threat_manager.silent_running, false)
				if v060 != null: v060.refresh_hud()
				_refresh_clock_ui()
				_save_current_session()
			return
	if _is_active_survivor_away():
		_show_notification(tr("LOCO_ERR_SURVIVOR_AWAY"))
		return
	if str(active_survivor.current_car_id) != "locomotive":
		_show_notification(tr("LOCO_ERR_NOT_IN_LOCO"))
		return
	if action_id == "depart" and scavenging_manager != null and scavenging_manager.is_expedition_active():
		_show_notification(tr("LOCO_ERR_SURVIVOR_AWAY"))
		return
	match action_id:
		"set_speed_tier":
			locomotive_system.set_speed_tier(str(payload.get("tier", "normal")))
			if ambient_audio != null and ambient_audio.has_method("play_action_phase"):
				ambient_audio.play_action_phase("loco_operate", "enter")
		"toggle_engine":
			if locomotive_system.engine_started:
				locomotive_system.shutdown_engine()
				if ambient_audio != null and ambient_audio.has_method("play_loco_event"):
					ambient_audio.play_loco_event("shutdown")
			else:
				var res: Dictionary = locomotive_system.start_engine()
				if bool(res["ok"]):
					if ambient_audio != null and ambient_audio.has_method("play_loco_event"):
						ambient_audio.play_loco_event("ignition")
				else:
					_show_notification(str(res["reason"]))
		"depart":
			var res: Dictionary = locomotive_system.depart_route(true)
			if bool(res["ok"]):
				_on_train_departed_log()
				objective_tracker.complete_step("start_journey")
				if exterior_world != null:
					exterior_world.motion_enabled = true
				if ambient_audio != null and ambient_audio.has_method("play_loco_event"):
					ambient_audio.play_loco_event("startup")
				_fire_dialogue("train_started", 4, 20.0, true)
			else:
				_show_notification(str(res["reason"]))
		"stop":
			locomotive_system.request_station_stop()
			if ambient_audio != null and ambient_audio.has_method("play_loco_event"):
				ambient_audio.play_loco_event("brake")
			_show_notification(tr("NOTIF_BRAKING"))
		"emergency_brake":
			locomotive_system.engage_emergency_brake()
			if ambient_audio != null and ambient_audio.has_method("play_loco_event"):
				ambient_audio.play_loco_event("emergency_brake")
			_show_notification(tr("LOCO_WARN_EMERG_STOP"))
			journal_system.record_journey_entry(
				"ebrake_%d_%s" % [day_night.current_day, day_night.get_formatted_clock()],
				day_night.current_day, day_night.get_formatted_clock(), "mechanical",
				"Đã kéo phanh khẩn cấp! Độ bền động cơ còn %.0f%%." % locomotive_system.engine_condition,
				"Emergency brake engaged! Engine condition now %.0f%%." % locomotive_system.engine_condition
			)
		"inspect_engine":
			_dispatch_station_action("loco_diesel_engine", "Inspect Engine")
		"repair_engine":
			if bool(payload.get("immediate", false)) and inventory_system != null:
				if inventory_system.consume_any("mechanical_parts", 1):
					var base_g: float = float(_journey_balance.base_engine_repair_gain) if _journey_balance != null else 18.0
					var mult: float = float(_journey_balance.tomasz_repair_efficiency_mult) if (_journey_balance != null and active_survivor.profile != null and int(active_survivor.profile.skill_mechanics) >= 80) else 1.0
					locomotive_system.repair_engine(base_g * mult)
					_show_notification(tr("NOTIF_ENGINE_FIXED") % locomotive_system.engine_condition)
			else:
				_dispatch_station_action("loco_diesel_engine", "Repair Engine")
		"inspect_electrical":
			_dispatch_station_action("loco_electrical", "Stabilize Grid")
		"refuel":
			if bool(payload.get("immediate", false)) and inventory_system != null:
				if inventory_system.consume_any("diesel_jerrycan", 1):
					locomotive_system.refuel(50.0)
					_show_notification(tr("NOTIF_REFUELED"))
			else:
				_dispatch_station_action("loco_fuel_monitor", "Refuel (+50L)")
	_refresh_clock_ui()
	_refresh_contextual_journey_hud()
	_save_current_session()


func _on_train_departed_log() -> void:
	_route_travel_events_fired = 0
	_travel_event_km_accum = 0.0
	if threat_manager != null:
		threat_manager.on_departed_station()
	if railway_network == null or locomotive_system == null or journal_system == null:
		return
	var from_id := str(railway_network.current_location_id)
	var to_id := str(locomotive_system.selected_destination_id)
	var from_vi := str(railway_network.get_location(from_id).get("name_vi", from_id))
	var from_en := str(railway_network.get_location(from_id).get("name_en", from_id))
	var to_vi := str(railway_network.get_location(to_id).get("name_vi", to_id))
	var to_en := str(railway_network.get_location(to_id).get("name_en", to_id))
	var rem: float = float(locomotive_system.get_remaining_route_km())
	journal_system.record_journey_entry(
		"dep_%d_%s_%s_%s" % [day_night.current_day, day_night.get_formatted_clock(), from_id, to_id],
		day_night.current_day, day_night.get_formatted_clock(), "departure",
		"Khởi hành từ %s hướng tới %s (%.1f km)." % [from_vi, to_vi, rem],
		"Departed %s bound for %s (%.1f km)." % [from_en, to_en, rem]
	)
	_show_notification(tr("NOTIF_DEPARTED") % [railway_network.get_location_name(from_id), railway_network.get_location_name(to_id)])


func _on_loco_segment_entered(_from_id: String, _to_id: String, biome_id: String) -> void:
	if exterior_world != null:
		exterior_world.set_station_environment("", biome_id, false, "")


func _on_loco_arrived(dest_id: String, dist_km: float) -> void:
	_route_travel_events_fired = 0
	_travel_event_km_accum = 0.0
	if railway_network == null:
		return
	var clk: String = day_night.get_formatted_clock()
	var d := int(day_night.current_day)
	railway_network.mark_arrived(dest_id, d, clk)
	if dest_id == "evacuation_center" and settlement_manager != null:
		settlement_manager.suitable_site_found = true
	if trading_manager != null:
		trading_manager.notify_city_arrival(dest_id, d)
		trading_manager.ensure_station_trader(dest_id, d, railway_network, false)
	var loc: Dictionary = railway_network.get_location(dest_id)
	if exterior_world != null:
		exterior_world.set_synced_speed(0.0)
		exterior_world.set_station_environment(str(loc.get("type", "abandoned_station")), str(loc.get("biome_id", "rail_infra")), true, dest_id)
	objective_tracker.complete_step("arrive_station")
	var name_vi := str(loc.get("name_vi", dest_id))
	var name_en := str(loc.get("name_en", dest_id))
	journal_system.record_journey_entry(
		"arr_%d_%s_%s" % [d, clk, dest_id],
		d, clk, "arrival",
		"Đã dừng tàu an toàn tại %s (quãng đường %.1f km)." % [name_vi, dist_km],
		"Arrived and stopped safely at %s (%.1f km traveled)." % [name_en, dist_km]
	)
	_show_notification(tr("NOTIF_ARRIVED") % railway_network.get_location_name(dest_id))
	if ambient_audio != null and ambient_audio.has_method("play_loco_event"):
		ambient_audio.play_loco_event("arrival")
	_refresh_clock_ui()
	_refresh_contextual_journey_hud()
	_save_current_session()


func _on_loco_incident(incident_id: String, _details: Dictionary) -> void:
	var clk: String = day_night.get_formatted_clock()
	var d := int(day_night.current_day)
	match incident_id:
		"out_of_fuel":
			_show_notification(tr("NOTIF_OUT_OF_FUEL"))
			journal_system.record_journey_entry(
				"oof_%d_%s" % [d, clk], d, clk, "mechanical",
				"Đầu máy hết dầu Diesel và dừng giữa tuyến ray!",
				"Locomotive ran out of Diesel fuel and halted on the tracks!"
			)
		"mechanical_failure":
			_show_notification(tr("NOTIF_MECH_FAIL"))
			if ambient_audio != null and ambient_audio.has_method("play_loco_event"):
				ambient_audio.play_loco_event("fault")
			journal_system.record_journey_entry(
				"mfail_%d_%s" % [d, clk], d, clk, "mechanical",
				"Động cơ Diesel gặp sự cố cơ khí (độ bền %.0f%%) buộc tàu dừng khẩn cấp!" % locomotive_system.engine_condition,
				"Diesel engine mechanical failure (%.0f%% condition) forced a halt!" % locomotive_system.engine_condition
			)
		"cruise_disengaged":
			_show_notification(tr("LOCO_WARN_SERIOUS_FAULT"))
	_refresh_clock_ui()
	_refresh_contextual_journey_hud()
	_save_current_session()


func _on_loco_distance_tick(delta_km: float, route_km: float) -> void:
	if narrative_events == null or narrative_events.has_pending_event() or _journey_balance == null:
		return
	if _route_travel_events_fired >= 2:
		return
	_travel_event_km_accum += delta_km
	var guarantee_first := (_route_travel_events_fired == 0 and route_km >= 8.5)
	if guarantee_first or _travel_event_km_accum >= float(_journey_balance.travel_event_min_km):
		if guarantee_first or narrative_events.rng.randf() < float(_journey_balance.travel_event_chance_per_km) * _travel_event_km_accum:
			_travel_event_km_accum = 0.0
			if _trigger_radio_scan("travel"):
				_route_travel_events_fired += 1


func _open_station_panel() -> void:
	if app_mode != AppMode.GAMEPLAY or station_panel == null:
		return
	if locomotive_system != null and not locomotive_system.is_stationary():
		return
	_close_station_card()
	if camera_rig != null: camera_rig.input_enabled = false
	var all_away: bool = (bool(party_manager.is_all_onboard_crew_away()) if party_manager != null else (scavenging_manager != null and bool(scavenging_manager.is_survivor_away())))
	station_panel.open_station(railway_network, locomotive_system, day_night, exterior_world, all_away, trading_manager, city_manager)


func _on_station_observe() -> void:
	if railway_network == null:
		return
	var lid := str(railway_network.current_location_id)
	railway_network.mark_location_observed(lid)
	if active_survivor != null:
		active_survivor.apply_stat_delta({"morale": 2.0})
	_show_notification(tr("NOTIF_OBSERVED") % railway_network.get_location_name(lid))
	_save_current_session()


func _on_station_check_radio() -> void:
	objective_tracker.complete_step("listen_radio")
	_trigger_radio_scan("station")


func _on_station_prepare_expedition() -> void:
	if v060 != null and city_map_panel != null:
		v060.open_city_map()
		return
	if scavenging_panel == null:
		return
	if camera_rig != null: camera_rig.input_enabled = false
	scavenging_panel.open_prep(railway_network, locomotive_system, inventory_system, active_survivor, scavenging_manager, day_night, party_manager)


func _on_station_wait_hour() -> void:
	if day_night == null or active_survivor == null:
		return
	if v060 != null:
		v060._on_tactical_time_advanced(1.0, "wait_hour")
	else:
		var raining: bool = (exterior_world != null and exterior_world.rain_enabled)
		var night: bool = (day_night.get_phase_name() == "Night")
		day_night.current_hour += 1.0
		while day_night.current_hour >= 24.0:
			day_night.current_hour -= 24.0
			day_night.current_day = mini(day_night.current_day + 1, day_night.TARGET_SURVIVAL_DAYS)
			day_night.day_changed.emit(day_night.current_day)
		active_survivor._step_survival_stats(1.0, raining, night)
	_show_notification(tr("NOTIF_WAITED"))
	_refresh_clock_ui()
	_refresh_survivor_card_ui()
	_save_current_session()


func _open_active_expedition_panel() -> void:
	if scavenging_manager == null or not scavenging_manager.is_expedition_active():
		return
	if scavenging_manager.is_tactical_expedition_active() and v060 != null:
		v060.open_tactical_expedition_modal()
		return
	if scavenging_panel == null:
		return
	if camera_rig != null: camera_rig.input_enabled = false
	scavenging_panel.open_active(railway_network, scavenging_manager, active_survivor)


func _on_expedition_launch(location_id: String, area_id: String, duration_id: String, equipment_ids: Array) -> void:
	if scavenging_manager == null:
		return
	var res: Dictionary = scavenging_manager.start_expedition(location_id, area_id, duration_id, equipment_ids, railway_network, locomotive_system, inventory_system, active_survivor, day_night)
	if not bool(res.get("ok", false)):
		_show_notification(str(res.get("reason", "")))
	_on_modal_closed()


func _on_expedition_started(exp_data: Dictionary) -> void:
	if v060 != null:
		v060.sync_away_team_state(true, exp_data)
	elif active_survivor != null:
		active_survivor.set_away_on_expedition(true, str(exp_data.get("id", "")))
	if threat_manager != null:
		var eq: Dictionary = exp_data.get("reserved_equipment", {})
		threat_manager.add_scavenging_noise(str(exp_data.get("duration_id", "standard")), eq.has("flashlight"))
	_close_station_card()
	objective_tracker.complete_step("prepare_expedition")
	var lid := str(exp_data.get("location_id", ""))
	var loc: Dictionary = railway_network.get_location(lid)
	var snames: Array = exp_data.get("survivor_names", [])
	var sname := ", ".join(snames) if not snames.is_empty() else (str(active_survivor.profile.short_name) if (active_survivor != null and active_survivor.profile != null) else "Survivor")
	journal_system.record_journey_entry(
		"exp_start_%s" % str(exp_data.get("id", "")),
		day_night.current_day, day_night.get_formatted_clock(), "scavenging",
		"%s rời tàu đi tìm nhu yếu phẩm tại %s (%.0f giờ)." % [sname, str(loc.get("name_vi", lid)), float(exp_data.get("duration_hours", 2.0))],
		"%s departed on a scavenging expedition at %s (%.0fh)." % [sname, str(loc.get("name_en", lid)), float(exp_data.get("duration_hours", 2.0))]
	)
	_refresh_survivor_action_ui(true)
	_refresh_contextual_journey_hud()
	_save_current_session()


func _on_expedition_radio_trigger(exp_data: Dictionary) -> void:
	if narrative_events == null or railway_network == null:
		return
	var lid := str(exp_data.get("location_id", ""))
	var loc: Dictionary = railway_network.get_location(lid)
	var ev: Dictionary = narrative_events.try_trigger_event("scavenging", str(loc.get("type", "")), loc.get("events", []))
	if not ev.is_empty():
		_open_pending_radio_event()
		_save_current_session()


func _on_expedition_abort() -> void:
	if scavenging_manager != null and scavenging_manager.is_expedition_active():
		scavenging_manager.abort_expedition(railway_network, inventory_system, active_survivor)


func _on_expedition_completed(report: Dictionary) -> void:
	if v060 != null:
		v060.sync_away_team_state(false)
	elif active_survivor != null:
		active_survivor.set_away_on_expedition(false)
	objective_tracker.complete_step("return_to_train")
	var lid := str(report.get("location_id", ""))
	var loc: Dictionary = railway_network.get_location(lid)
	var snames: Array = report.get("survivor_names", [])
	var sname := ", ".join(snames) if not snames.is_empty() else (str(active_survivor.profile.short_name) if (active_survivor != null and active_survivor.profile != null) else "Survivor")
	var rec: Dictionary = report.get("recovered_items", {})
	var loot_count := 0
	for k in rec.keys():
		loot_count += int(rec[k])
	var outcome := str(report.get("outcome", "successful"))
	var out_vi_map := {
		"successful": "Thành công",
		"partially_successful": "Thành công một phần",
		"aborted": "Đã rút về sớm",
		"failed": "Thất bại",
	}
	var out_en_map := {
		"successful": "Successful",
		"partially_successful": "Partially Successful",
		"aborted": "Aborted",
		"failed": "Failed",
	}
	var out_vi := str(out_vi_map.get(outcome, "Thành công"))
	var out_en := str(out_en_map.get(outcome, "Successful"))
	var d := int(day_night.current_day)
	var clk: String = str(day_night.get_formatted_clock())
	journal_system.record_journey_entry(
		"exp_done_%s" % str(report.get("expedition_id", "")),
		d, clk, "scavenging",
		"%s trở về tàu từ %s (%s) — thu hồi %d vật phẩm." % [sname, str(loc.get("name_vi", lid)), out_vi, loot_count],
		"%s returned from %s (%s) — recovered %d items." % [sname, str(loc.get("name_en", lid)), out_en, loot_count]
	)
	if bool(report.get("suffered_injury", false)):
		journal_system.record_journey_entry(
			"exp_inj_%s" % str(report.get("expedition_id", "")),
			d, clk, "injury",
			"%s bị thương trong chuyến tìm đồ tại %s." % [sname, str(loc.get("name_vi", lid))],
			"%s suffered an injury while scavenging at %s." % [sname, str(loc.get("name_en", lid))]
		)
	_refresh_survivor_card_ui()
	_refresh_survivor_action_ui(true)
	_refresh_contextual_journey_hud()
	if bool(report.get("playable_2_5d", false)):
		trigger_post_scavenge_morning_transition(report)
		_save_current_session()
		return
	_save_current_session()
	if str(report.get("mode", "")) == "tactical" and scavenging_expedition_panel != null:
		if camera_rig != null: camera_rig.input_enabled = false
		scavenging_expedition_panel.show_expedition_report(report, city_manager, railway_network, inventory_system)
	elif scavenging_panel != null:
		if camera_rig != null: camera_rig.input_enabled = false
		scavenging_panel.show_report(report, railway_network)


func trigger_post_scavenge_morning_transition(scavenge_report: Dictionary = {}, forced_event_type: String = "") -> Dictionary:
	if day_night == null:
		return {}
	var prev_day := int(day_night.current_day)
	var prev_h := float(day_night.current_hour)
	var max_cap := 9999 if bool(day_night.endless_mode) else int(day_night.TARGET_SURVIVAL_DAYS)
	var new_day := mini(prev_day + 1, max_cap)
	var overnight_h := clampf((24.0 - prev_h) + 6.5, 4.0, 16.0)

	day_night.set_time_state(new_day, 6.5)
	day_night.day_changed.emit(new_day)
	if exterior_world != null:
		exterior_world.apply_day_night_lighting(day_night.get_lighting_state())

	# 1. Step Overnight Onboard Production (Rainwater Collector & Vegetable Garden)
	var rain_before := int(inventory_system.get_train_qty("rainwater_canister")) if inventory_system != null else 0
	var garden_ready := 0
	if train_stations_manager != null:
		var rain_or_overcast: bool = (exterior_world == null or bool(exterior_world.rain_enabled) or str(exterior_world.weather_mode) in ["rain", "storm", "overcast", "fog"])
		train_stations_manager.step_large_stations(overnight_h, rain_or_overcast)
		if "garden_ready_food" in train_stations_manager:
			garden_ready = int(train_stations_manager.garden_ready_food)
	if construction_manager != null:
		var eff_m := float(utilities_manager.get_station_efficiency_mult()) if utilities_manager != null else 1.0
		var bot_b := int(party_manager.get_botanist_planter_bonus()) if party_manager != null else 0
		construction_manager.step_production(overnight_h, eff_m, bot_b)
	var rain_collected := maxi(0, (int(inventory_system.get_train_qty("rainwater_canister")) if inventory_system != null else 0) - rain_before)

	# 2. Overnight Electrical Fault Check
	if train_events != null and not bool(train_events.fault_active):
		var ov := bool(utilities_manager.is_overloaded) if utilities_manager != null else false
		var e_hp := float(locomotive_system.electrical_health) if locomotive_system != null else 90.0
		if (ov or e_hp < 48.0) and scavenging_manager != null and scavenging_manager.rng.randf() < 0.28:
			train_events.trigger_electrical_fault()

	# 3. Check Odd-Day Trader Marek Schedule for New Day
	var cur_city := str(railway_network.current_location_id) if railway_network != null else "starting_siding"
	var city_name := str(city_manager.get_city_name(cur_city, railway_network)) if city_manager != null else cur_city
	var trader_arrived_today := false
	var next_trader_day := new_day + 2
	if trading_manager != null:
		trader_arrived_today = bool(trading_manager.has_trader_at(cur_city, new_day, railway_network))
		next_trader_day = int(trading_manager.get_next_expected_trader_day(new_day if trader_arrived_today else (new_day + 1)))

	# 4. Roll Overnight Security Event (calm | zombies | bandits)
	var rng: RandomNumberGenerator = scavenging_manager.rng if (scavenging_manager != null and scavenging_manager.rng != null) else RandomNumberGenerator.new()
	var threat_v := float(threat_manager.threat_value) if threat_manager != null else 20.0
	var doors_reinforced := bool(train_raid_system.has_reinforced_carriage_doors()) if train_raid_system != null else false

	var ev_type := forced_event_type
	if ev_type == "":
		var roll := rng.randf()
		var incident_prob := clampf(0.18 + (threat_v / 100.0) * 0.42, 0.18, 0.65)
		if roll < incident_prob * 0.58:
			ev_type = "zombies"
		elif roll < incident_prob:
			ev_type = "bandits"
		else:
			ev_type = "calm"

	var event_cards: Array[Dictionary] = []
	if ev_type == "bandits":
		if doors_reinforced:
			event_cards.append({
				"highlight": true,
				"text_vi": "🛡 Đêm qua kẻ cướp áp sát định cậy toa kho, nhưng cửa chớp gia cố thép đã chặn đứng và buộc chúng rút lui.",
				"text_en": "🛡 Raiders attempted to pry into the storage car overnight, but the reinforced steel shutters held firm.",
			})
		else:
			var stolen_parts_vi: Array[String] = []
			var stolen_parts_en: Array[String] = []
			if inventory_system != null:
				if int(inventory_system.get_train_qty("canned_ration")) > 1:
					var t1 := mini(2, int(inventory_system.get_train_qty("canned_ration")) - 1)
					inventory_system.remove_train_item("canned_ration", t1)
					stolen_parts_vi.append("%d Đồ hộp dự trữ" % t1)
					stolen_parts_en.append("%d Canned Ration" % t1)
				if int(inventory_system.get_train_qty("clean_water_bottle")) > 1:
					inventory_system.remove_train_item("clean_water_bottle", 1)
					stolen_parts_vi.append("1 Nước sạch")
					stolen_parts_en.append("1 Clean Water")
			if not stolen_parts_vi.is_empty():
				event_cards.append({
					"highlight": true,
					"text_vi": "⚠ Đêm qua kẻ cướp đã đột nhập vào toa kho — mất %s." % ", ".join(stolen_parts_vi),
					"text_en": "⚠ Raiders broke into the storage car overnight — lost %s." % ", ".join(stolen_parts_en),
				})
			else:
				event_cards.append({
					"highlight": true,
					"text_vi": "⚠ Đêm qua kẻ cướp mò vào lục khoang ngoài nhưng không vơ vét được gì đáng kể rồi bỏ đi.",
					"text_en": "⚠ Raiders rummaged the outer bay overnight but left empty-handed.",
				})
	elif ev_type == "zombies":
		if doors_reinforced:
			event_cards.append({
				"highlight": true,
				"text_vi": "🛡 Xác sống mò vào quanh tàu lúc nửa đêm nhưng cửa gia cố đã chặn lại và chúng bỏ đi.",
				"text_en": "🛡 Infected prowled around the train at midnight, but reinforced carriage doors blocked them until they wandered off.",
			})
		else:
			if threat_manager != null:
				threat_manager.add_threat(5.0)
			event_cards.append({
				"highlight": true,
				"text_vi": "⚠ Một con xác sống lọt vào khoang ngoài rồi bỏ đi sau khi làm hỏng 1 phần chốt cửa (+5% Đe dọa).",
				"text_en": "⚠ A lone infected slipped into the outer vestibule and damaged a door latch before leaving (+5% Threat).",
			})
	else:
		event_cards.append({
			"highlight": false,
			"text_vi": "✓ Đêm qua đoàn tàu yên tĩnh, không có sự cố xâm nhập.",
			"text_en": "✓ The train remained quiet overnight with no security incidents.",
		})

	# Scavenging extraction loot card
	var rec_items: Dictionary = scavenge_report.get("recovered_items", {})
	var loot_tot := 0
	for k in rec_items.keys():
		loot_tot += int(rec_items[k])
	if not scavenge_report.is_empty():
		var snames: Array = scavenge_report.get("survivor_names", [])
		var s_lead := ", ".join(snames) if not snames.is_empty() else (str(active_survivor.profile.short_name) if (active_survivor != null and active_survivor.profile != null) else "Survivor")
		event_cards.append({
			"highlight": loot_tot > 0,
			"text_vi": "🎒 %s đã rút về tàu trước bình minh, cất an toàn %d vật phẩm vào Kho tàu." % [s_lead, loot_tot],
			"text_en": "🎒 %s extracted before dawn, depositing %d scavenged items into Train Storage." % [s_lead, loot_tot],
		})

	# Trader Marek Odd-Day Arrival Card
	if trader_arrived_today:
		event_cards.append({
			"highlight": true,
			"text_vi": "⚖ Thương nhân Marek đã ghé ga %s sáng nay (Ngày lẻ %02d) — mở Bản đồ khu phố để trao đổi hàng!" % [city_name, new_day],
			"text_en": "⚖ Trader Marek arrived at %s this morning (Odd Day %02d) — open City Map to barter!" % [city_name, new_day],
		})
	else:
		event_cards.append({
			"highlight": false,
			"text_vi": "• Lịch thương nhân: Marek chưa tới hôm nay (Dự kiến Ngày lẻ kế tiếp: Ngày %02d)." % next_trader_day,
			"text_en": "• Trader Schedule: Marek is away today (Next expected odd-day stop: Day %02d)." % next_trader_day,
		})

	# 5. Crew Status Snapshots
	var crew_snaps: Array[Dictionary] = []
	var living_list: Array = party_manager.get_living_survivors() if party_manager != null else ([active_survivor] if active_survivor != null else [])
	for member in living_list:
		if member == null or member.profile == null:
			continue
		if member.has_method("update_psych_state"):
			member.update_psych_state()
		crew_snaps.append({
			"id": str(member.profile.id),
			"name": str(member.profile.display_name),
			"portrait_path": str(member.profile.portrait_path),
			"health": float(member.health),
			"energy": float(member.energy),
			"satiety": float(member.satiety),
			"hydration": float(member.hydration),
			"morale": float(member.morale),
			"infection": float(member.infection),
			"wound_state": str(member.wound_state) if "wound_state" in member else "none",
			"psych_state": str(member.psych_state) if "psych_state" in member else "normal",
		})

	# 6. Overnight Production & Systems Summary
	var sys_lines: Array[Dictionary] = []
	if rain_collected > 0:
		sys_lines.append({
			"highlight": true,
			"text_vi": "💧 Bộ hứng nước mưa thu được +%d Nước mưa chưa đun qua đêm." % rain_collected,
			"text_en": "💧 Rainwater Collector gathered +%d Unboiled Rainwater overnight." % rain_collected,
		})
	if garden_ready > 0:
		sys_lines.append({
			"highlight": true,
			"text_vi": "🌱 Thảm trồng rau Toa 2 đã lớn — sẵn sàng thu hoạch +%d Nguyên liệu tươi!" % garden_ready,
			"text_en": "🌱 Carriage 2 Vegetable Garden is ready to harvest (+%d Raw Provisions)!" % garden_ready,
		})
	if train_events != null and bool(train_events.fault_active):
		sys_lines.append({
			"highlight": true,
			"text_vi": "⚡ CẢNH BÁO: Tủ điện đầu máy đang gặp Sự cố điện — cần kiểm tra & sửa ngay!",
			"text_en": "⚡ WARNING: Onboard Electrical Fault active — inspect & repair the breaker box!",
		})
	else:
		sys_lines.append({
			"highlight": false,
			"text_vi": "✓ Hệ thống điện & lò sưởi toa hoạt động ổn định lúc 06:30 sáng.",
			"text_en": "✓ Train electrical grid & cabin heating stable at 06:30.",
		})

	var morning_dict := {
		"new_day": new_day,
		"event_type": ev_type,
		"city_name": city_name,
		"trader_arrived_today": trader_arrived_today,
		"next_trader_day": next_trader_day,
		"event_cards": event_cards,
		"crew_snapshots": crew_snaps,
		"system_lines": sys_lines,
		"rain_collected": rain_collected,
	}

	_refresh_clock_ui()
	_refresh_survivor_card_ui()
	_refresh_contextual_journey_hud()
	if v060 != null:
		v060.refresh_hud()
	if morning_report_panel != null:
		if camera_rig != null:
			camera_rig.input_enabled = false
		morning_report_panel.show_report(morning_dict)
	return morning_dict


func _trigger_radio_scan(context: String, forced_id: String = "") -> bool:
	if narrative_events == null or railway_network == null:
		return false
	# Modal Event Queue (Q-04): If a radio event is already active/visible, queue follow-up cleanly instead of overwriting!
	if narrative_events.has_pending_event() or (radio_event_panel != null and radio_event_panel.visible):
		if forced_id != "":
			_modal_event_queue.append({"context": context, "forced_id": forced_id})
			if radio_event_panel != null and radio_event_panel.visible:
				radio_event_panel.set_queued_count(_modal_event_queue.size())
			return true
		if narrative_events.has_pending_event() and (radio_event_panel == null or not radio_event_panel.visible):
			_open_pending_radio_event()
		return true
	var loc: Dictionary = railway_network.get_location(railway_network.current_location_id)
	var ev: Dictionary = narrative_events.try_trigger_event(context, str(loc.get("type", "")), loc.get("events", []), forced_id)
	if not ev.is_empty():
		_open_pending_radio_event()
		_save_current_session()
		return true
	_show_notification(tr("NOTIF_RADIO_QUIET"))
	return false


func _open_pending_radio_event() -> void:
	if narrative_events == null or not narrative_events.has_pending_event() or radio_event_panel == null:
		return
	var prof: Resource = active_survivor.profile if active_survivor != null else null
	var gear: Dictionary = scavenging_manager.get_reserved_equipment() if scavenging_manager != null else {}
	var payload: Dictionary = narrative_events.get_localized_pending_event(prof, inventory_system, locomotive_system, gear)
	if payload.is_empty():
		return
	# Remember which non-radio modal was open so closing restores previous screen cleanly (Q-04)
	if _previous_modal_before_radio == "":
		if locomotive_panel != null and locomotive_panel.visible:
			_previous_modal_before_radio = "locomotive"
			locomotive_panel.visible = false
		elif station_panel != null and station_panel.visible:
			_previous_modal_before_radio = "station"
			station_panel.visible = false
		elif inventory_panel != null and inventory_panel.visible:
			_previous_modal_before_radio = "inventory"
			inventory_panel.visible = false
	if camera_rig != null: camera_rig.input_enabled = false
	radio_event_panel.open_event(payload, prof, _modal_event_queue.size())
	if ambient_audio != null and ambient_audio.has_method("play_radio_event"):
		ambient_audio.play_radio_event("incoming")


func _on_radio_panel_closed() -> void:
	if ambient_audio != null and ambient_audio.has_method("play_radio_event"):
		ambient_audio.play_radio_event("complete")
	# Dequeue next waiting event deliberately (with fresh 280 ms touch debounce!) before restoring previous screen
	if not _modal_event_queue.is_empty() and narrative_events != null and not narrative_events.has_pending_event():
		var nxt: Dictionary = _modal_event_queue.pop_front()
		if _trigger_radio_scan(str(nxt.get("context", "travel")), str(nxt.get("forced_id", ""))):
			return
	var prev := _previous_modal_before_radio
	_previous_modal_before_radio = ""
	if prev == "locomotive" and locomotive_panel != null:
		_open_locomotive_panel()
		return
	elif prev == "station" and station_panel != null and locomotive_system != null and locomotive_system.is_stationary():
		_open_station_panel()
		return
	elif prev == "inventory" and inventory_panel != null:
		_open_inventory()
		return
	_on_modal_closed()


func _on_radio_choice_selected(choice_id: String) -> void:
	if narrative_events == null or not narrative_events.has_pending_event():
		return
	var prof: Resource = active_survivor.profile if active_survivor != null else null
	var gear: Dictionary = scavenging_manager.get_reserved_equipment() if scavenging_manager != null else {}
	var res: Dictionary = narrative_events.resolve_choice(choice_id, prof, inventory_system, locomotive_system, gear)
	if not bool(res.get("ok", false)):
		_show_notification(str(res.get("reason", "")))
		return

	objective_tracker.complete_step("respond_radio_event")
	var ctx := str(res.get("context", ""))
	if ctx == "scavenging" and scavenging_manager != null and scavenging_manager.is_expedition_active():
		scavenging_manager.record_radio_decision_effect(res)
	else:
		# Apply consequences immediately for travel/station events
		var loot: Dictionary = res.get("loot", {})
		for iid in loot.keys():
			inventory_system.add_train_item(str(iid), int(loot[iid]))
		if active_survivor != null:
			active_survivor.apply_stat_delta({
				"health": float(res.get("health", 0.0)),
				"energy": float(res.get("energy", 0.0)),
				"morale": float(res.get("morale", 0.0)),
				"infection": float(res.get("infection", 0.0)),
				"temp_boost": float(res.get("temp_boost", 0.0)),
			})
		if locomotive_system != null:
			var f_d := float(res.get("fuel_delta", 0.0))
			if f_d < 0.0:
				locomotive_system.fuel_liters = maxf(0.0, locomotive_system.fuel_liters + f_d)
			elif f_d > 0.0:
				locomotive_system.refuel(f_d)
			var e_d := float(res.get("engine_delta", 0.0))
			if absf(e_d) > 0.01:
				locomotive_system.engine_condition = clampf(locomotive_system.engine_condition + e_d, 0.0, 100.0)
			var el_d := float(res.get("elec_delta", 0.0))
			if absf(el_d) > 0.01:
				locomotive_system.electrical_health = clampf(locomotive_system.electrical_health + el_d, 0.0, 100.0)
			if bool(res.get("emergency_stop", false)):
				locomotive_system.engage_emergency_brake()
			var stier := str(res.get("set_speed_tier", ""))
			if stier != "":
				locomotive_system.set_speed_tier(stier)
			if bool(res.get("headlights_off", false)):
				locomotive_system.set_headlights(false)

	# Discover locations / unblock routes / record discoveries
	if railway_network != null:
		for dlid in res.get("discover_locations", []):
			railway_network.discover_location(str(dlid))
		var ub: Array = res.get("unblock_edge", [])
		if ub.size() >= 2:
			railway_network.set_edge_blocked(str(ub[0]), str(ub[1]), false)

	var disc_vi := str(res.get("discovery_vi", res.get("discovery_text", "")))
	var disc_en := str(res.get("discovery_en", res.get("discovery_text", "")))
	if disc_vi != "" or disc_en != "":
		journal_system.record_discovery_localized("disc_%s" % str(res.get("event_id", "")), disc_vi, disc_en)

	var d := int(day_night.current_day)
	var clk: String = str(day_night.get_formatted_clock())
	journal_system.record_journey_entry(
		"ev_%s" % str(res.get("instance_uid", "")),
		d, clk, "decision" if ctx != "station" else "radio",
		"%s → %s. %s" % [str(res.get("title_vi", res["title"])), str(res.get("choice_label_vi", res["choice_label"])), str(res.get("result_text_vi", res["result_text"]))],
		"%s → %s. %s" % [str(res.get("title_en", res["title"])), str(res.get("choice_label_en", res["choice_label"])), str(res.get("result_text_en", res["result_text"]))],
		{"source": "radio"}
	)

	if v060 != null:
		v060.apply_radio_resolution_v060(res)
	if radio_event_panel != null:
		radio_event_panel.show_resolution(res)
	if ambient_audio != null and ambient_audio.has_method("play_radio_event"):
		ambient_audio.play_radio_event("confirm")
	_refresh_survivor_card_ui()
	_refresh_clock_ui()
	_save_current_session()


func _open_settlement_panel() -> void:
	if app_mode != AppMode.GAMEPLAY or settlement_panel == null:
		return
	_close_station_card()
	if camera_rig != null: camera_rig.input_enabled = false
	settlement_panel.open_panel(settlement_manager, inventory_system, day_night)


# =============================================================================
# V0.5.3: MOBILE BASE MINIMAP, CARRIAGE NAMING & CONSTRUCTION HANDLERS
# =============================================================================

func _refresh_train_minimap() -> void:
	if train_minimap == null or train_assembly == null:
		return
	var viewed_car := selected_car_id
	if camera_rig != null and camera_rig.camera != null:
		var best_cid := viewed_car
		var best_dist := 1e9
		var cx: float = camera_rig.camera.position.x
		for cid in train_assembly.get_car_order():
			var d := absf(train_assembly.get_car_bounds(str(cid)).get_center().x - cx)
			if d < best_dist:
				best_dist = d
				best_cid = str(cid)
		viewed_car = best_cid
	var surv_car := str(active_survivor.current_car_id) if active_survivor != null else "living_double_decker"
	var surv_fl := int(active_survivor.current_floor) if active_survivor != null else 0
	var away := _is_active_survivor_away()
	var tasks: Dictionary = construction_manager.get_active_tasks_by_car() if construction_manager != null else {}
	train_minimap.refresh_minimap(train_assembly, viewed_car, surv_car, surv_fl, away, tasks, selected_car_id)


func _on_minimap_carriage_selected(car_id: String) -> void:
	# Tapping a carriage in the minimap moves CAMERA ONLY — NEVER teleports the survivor! (Section 8)
	if train_assembly == null or camera_rig == null:
		return
	selected_car_id = car_id
	camera_rig.focus_carriage(train_assembly.get_car_bounds(car_id), false)
	_close_station_card()
	_refresh_floor_filter_ui()
	_refresh_train_minimap()
	_last_marker_sel_sig = ""
	_last_float_cam_size = -1.0


func _on_carriage_renamed(car_id: String, new_name: String) -> void:
	if train_assembly == null:
		return
	train_assembly.set_carriage_custom_name(car_id, new_name)
	if carriage_badges.has(car_id):
		(carriage_badges[car_id] as Button).text = train_assembly.get_carriage_display_name(car_id)
	_refresh_train_minimap()
	_show_notification(tr("NOTIF_CAR_RENAMED") % train_assembly.get_carriage_display_name(car_id))
	_save_current_session()


func _open_construction_catalog() -> void:
	if app_mode != AppMode.GAMEPLAY or construction_panel == null or construction_manager == null:
		return
	if _is_active_survivor_away():
		_show_notification(tr("HUD_SURVIVOR_AWAY"))
		return
	_close_station_card()
	if camera_rig != null:
		camera_rig.input_enabled = false
	var init_car := selected_car_id if (selected_car_id != "" and selected_car_id != "locomotive") else "carriage_2"
	var init_fl := 0 if selected_floor_filter < 0 else selected_floor_filter
	construction_panel.open_catalog(inventory_system, train_assembly, construction_manager, init_car, init_fl)


func _on_build_preview_requested(item_id: String, car_id: String, floor_idx: int) -> void:
	if construction_manager == null or construction_panel == null:
		return
	if construction_manager.start_preview(item_id, car_id, floor_idx):
		selected_car_id = str(construction_manager.preview_car_id)
		if camera_rig != null and train_assembly != null:
			camera_rig.input_enabled = true
			camera_rig.focus_carriage(train_assembly.get_car_bounds(selected_car_id), false)
		construction_panel.enter_placement_hud(item_id, selected_car_id, int(construction_manager.preview_floor))


func _on_build_preview_target_changed(car_id: String, floor_idx: int) -> void:
	if construction_manager == null or not bool(construction_manager.preview_active):
		return
	var target_x: float = construction_manager.find_first_valid_x(str(construction_manager.preview_item_id), car_id, floor_idx, str(construction_manager.preview_moving_uid))
	construction_manager.set_preview_target(car_id, floor_idx, target_x)
	selected_car_id = car_id
	if camera_rig != null and train_assembly != null:
		camera_rig.focus_carriage(train_assembly.get_car_bounds(car_id), false)
	if construction_panel != null:
		construction_panel.refresh_placement_hud()


func _on_build_preview_nudge(delta_x: float) -> void:
	if construction_manager == null or not bool(construction_manager.preview_active):
		return
	construction_manager.nudge_preview_x(delta_x)
	if construction_panel != null:
		construction_panel.refresh_placement_hud()


func _on_build_placement_confirmed() -> void:
	if construction_manager == null or not bool(construction_manager.preview_active):
		return
	var res: Dictionary = construction_manager.confirm_preview_and_begin_build()
	if not bool(res.get("ok", false)):
		_show_notification(str(res.get("reason", "")))
		if construction_panel != null:
			construction_panel.refresh_placement_hud()
		return
	if construction_panel != null:
		construction_panel.close_panel()
	if str(res.get("mode", "")) == "move":
		_show_notification(tr("NOTIF_FURN_MOVED"))
		_save_current_session()
		return
	# Dispatch survivor physically to construct the object!
	var rec: Dictionary = res["record"]
	var uid := str(res["uid"])
	var def: Dictionary = ConstructionCatalog.get_item(str(rec["item_id"]))
	var stand_pt := Vector3(float(rec["pos_x"]), float(rec["floor_y"]), float(rec["walk_z"]))
	_active_build_uid = uid
	if active_survivor != null:
		active_survivor.queue_station_action({
			"station_id": "built_" + uid,
			"built_uid": uid,
			"label": "Construct Furniture",
			"display_label": tr("A_CONSTRUCT_FURN"),
			"anim": "repair",
			"duration": float(def.get("build_sec", 4.5)),
			"category": "mechanics",
			"region_id": str(rec["region_id"]),
			"stand_pos": stand_pt,
			"anchors": {
				"ApproachPoint": stand_pt,
				"ActionPoint": stand_pt + Vector3(0.0, 0.0, -0.10),
				"ExitPoint": stand_pt,
				"facing_yaw": PI * 0.92,
			},
		}, false, true)
		_show_destination_ring(stand_pt)
	_refresh_train_minimap()
	_save_current_session()


func _on_build_placement_cancelled() -> void:
	if construction_manager != null:
		construction_manager.cancel_preview()
	if construction_panel != null:
		construction_panel.close_panel()
	_on_modal_closed()


func _on_furniture_changed() -> void:
	if inventory_system != null and construction_manager != null:
		inventory_system.set_bonus_storage_capacity(construction_manager.get_total_storage_bonus())
	_refresh_train_minimap()


func _on_furniture_production_ready(_uid: String, item_id: String, qty: int) -> void:
	var iname := ItemDB.get_localized_name(item_id)
	_show_notification(tr("NOTIF_PROD_READY") % [iname, qty])
	_refresh_train_minimap()


func _open_qa_debug_panel() -> void:
	if not OS.is_debug_build() or qa_debug_panel == null:
		return
	if camera_rig != null: camera_rig.input_enabled = false
	qa_debug_panel.open_panel()


# Debug-Only QA Scenario Launcher (Section 20) — isolated from normal player saves!
func launch_qa_scenario(scenario_id: String) -> bool:
	if not OS.is_debug_build():
		return false
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		gs.set_qa_isolated_mode(true)
	var char_id := "elena_markovic" if scenario_id == "new_elena" else "tomasz_kowalski"
	var profile := RosterData.get_profile_by_id(char_id)
	_prepare_new_game_world(profile)
	_enter_gameplay()

	match scenario_id:
		"new_tomasz", "new_elena":
			pass
		"day1_2359":
			railway_network.mark_arrived("rural_farming_settlement", 1, "22:20")
			day_night.set_time_state(1, 23.0 + 59.0 / 60.0)
			locomotive_system.shutdown_engine()
		"day2_0001":
			railway_network.mark_arrived("rural_farming_settlement", 1, "22:20")
			day_night.set_time_state(2, 1.0 / 60.0)
			locomotive_system.shutdown_engine()
		"at_ashford":
			railway_network.mark_arrived("ashford_station", 1, "11:00")
			day_night.set_time_state(1, 11.0)
		"at_oakhaven":
			railway_network.mark_arrived("rural_farming_settlement", 1, "21:00")
			day_night.set_time_state(1, 21.0)
		"active_travel":
			railway_network.mark_arrived("ashford_station", 1, "11:00")
			day_night.set_time_state(1, 14.0)
			var r: Dictionary = railway_network.find_route("ashford_station", "rural_farming_settlement", true)
			locomotive_system.set_route(r, "rural_farming_settlement")
			locomotive_system.depart_route(true)
			locomotive_system.step_travel(0.2, 0.15, profile, railway_network)
		"active_scavenge":
			railway_network.mark_arrived("ashford_station", 1, "11:00")
			day_night.set_time_state(1, 11.5)
			scavenging_manager.start_expedition("ashford_station", "ashford_ticket_hall", "standard", ["flashlight"], railway_network, locomotive_system, inventory_system, active_survivor, day_night)
		"expedition_return":
			railway_network.mark_arrived("ashford_station", 1, "11:00")
			day_night.set_time_state(1, 11.5)
			scavenging_manager.start_expedition("ashford_station", "ashford_ticket_hall", "quick", ["flashlight"], railway_network, locomotive_system, inventory_system, active_survivor, day_night)
			scavenging_manager.active_expedition["radio_event_fired"] = true
			scavenging_manager.step_expedition(1.2, false, railway_network, inventory_system, active_survivor)
		"pending_radio":
			railway_network.mark_arrived("ashford_station", 1, "11:00")
			day_night.set_time_state(1, 12.0)
			_trigger_radio_scan("station", "ev_mysterious_radio")
			# Queue a second deliberate radio signal to test Modal Event Queue handoff (Q-04)
			_trigger_radio_scan("travel", "ev_unstable_bridge")
		"low_fuel":
			railway_network.mark_arrived("ashford_station", 1, "11:00")
			locomotive_system.fuel_liters = 12.0
			active_survivor.current_region_id = "loco_deck"
			active_survivor.current_car_id = "locomotive"
			active_survivor.position = stations["loco_fuel_monitor"].approach_point
		"mech_failure":
			railway_network.mark_arrived("ashford_station", 1, "11:00")
			locomotive_system.trigger_mechanical_failure(74.0)
			active_survivor.current_region_id = "loco_deck"
			active_survivor.current_car_id = "locomotive"
			active_survivor.position = stations["loco_diesel_engine"].approach_point
		"test_walk_run":
			day_night.set_time_state(1, 10.0)
			selected_car_id = "living_double_decker"
			selected_floor_filter = -1
			if stations.has("dd_radio"):
				active_survivor.command_move_to("dd_upper", stations["dd_radio"].approach_point, true)
		"test_gangway":
			day_night.set_time_state(1, 10.5)
			selected_car_id = "locomotive"
			if stations.has("loco_driver_cabin"):
				active_survivor.command_move_to("loco_deck", stations["loco_driver_cabin"].approach_point, false)
		"test_bed_sofa":
			day_night.set_time_state(1, 14.0)
			selected_car_id = "living_double_decker"
			active_survivor.energy = 42.0
			_dispatch_station_action("dd_resting", "Rest on Sofa")
		"test_cook_dine":
			day_night.set_time_state(1, 12.5)
			selected_car_id = "living_double_decker"
			_dispatch_station_action("dd_kitchen", "Cook Hot Meal")
		"test_radio_bench":
			day_night.set_time_state(1, 15.0)
			selected_car_id = "living_double_decker"
			_dispatch_station_action("dd_radio", "Receive Transmissions")
		"test_night_ui":
			day_night.set_time_state(1, 22.5)
			exterior_world.rain_enabled = true
			selected_car_id = "locomotive"
			active_survivor.current_region_id = "loco_deck"
			active_survivor.current_car_id = "locomotive"
			active_survivor.position = stations["loco_electrical"].approach_point
			_apply_night_station_icon_contrast()

	var cur_loc: Dictionary = railway_network.get_location(railway_network.current_location_id)
	exterior_world.set_station_environment(str(cur_loc.get("type", "abandoned_station")), str(cur_loc.get("biome_id", "rail_infra")), locomotive_system.is_stationary())
	_refresh_clock_ui()
	_refresh_survivor_card_ui()
	_refresh_survivor_action_ui(true)
	_refresh_contextual_journey_hud()
	_save_current_session()
	return true


func _on_perf_overlay_toggled(enabled: bool) -> void:
	if perf_overlay != null:
		perf_overlay.set_overlay_visible(enabled)


func _sync_from_settings() -> void:
	var sm := get_node_or_null("/root/SettingsManager")
	if sm == null:
		return
	if exterior_world != null:
		exterior_world.rain_enabled = sm.rain_enabled
		exterior_world.set_brightness_exposure(sm.brightness)
		exterior_world.set_shadow_quality(sm.shadow_quality)
		exterior_world.set_weather_quality(sm.weather_quality)
		if exterior_world.has_method("set_graphics_preset"):
			exterior_world.set_graphics_preset(sm.graphics_quality)
		if app_mode == AppMode.GAMEPLAY:
			exterior_world.motion_enabled = sm.train_motion_enabled
	if train_assembly != null:
		train_assembly.set_texture_filtering_anisotropic(sm.anisotropic_filtering)
		if train_assembly.has_method("set_mesh_lod_bias"):
			train_assembly.set_mesh_lod_bias(sm.mesh_lod_bias)
	if active_survivor != null and active_survivor.has_method("set_mesh_lod_bias"):
		active_survivor.set_mesh_lod_bias(sm.mesh_lod_bias)
	if post_rect != null:
		# Skip costly full-screen hint_screen_texture GPU copy on Performance & Balanced presets unless Film Grain is explicitly enabled!
		post_rect.visible = bool(sm.film_grain_enabled)
	if vignette_light_rect != null:
		# Balanced preset uses zero-copy alpha vignette + subtle grain (paired with WorldEnvironment adjustment) for locked 60 FPS!
		vignette_light_rect.visible = (sm.graphics_quality >= sm.GraphicsQuality.MEDIUM) and (not bool(sm.film_grain_enabled))
	if post_material != null:
		post_material.set_shader_parameter("grain_strength", 0.024 if sm.film_grain_enabled else 0.0)
		post_material.set_shader_parameter("desaturation", 0.28 if sm.film_grain_enabled else 0.10)
	if perf_overlay != null:
		perf_overlay.set_overlay_visible(sm.is_perf_overlay_enabled())
	if dlg_text_lbl != null:
		dlg_text_lbl.add_theme_font_size_override("font_size", int(sm.dialogue_text_size))
	_apply_night_station_icon_contrast()
	_refresh_clock_ui()


func _make_torn_paper_top_strip() -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UITheme.make_gunmetal_panel(UITheme.COLOR_STEEL_BORDER, 6, 14, 9, UITheme.COLOR_GUNMETAL_HEADER))
	return p


func _make_ribbon_btn(text: String, ico: Texture2D, min_size: Vector2) -> Button:
	# Sleek smoky dark translucent horizontal ribbon button with right-aligned monochrome icon (no boxy outline)
	var btn := Button.new()
	btn.text = text
	btn.icon = ico
	btn.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.expand_icon = true
	btn.custom_minimum_size = min_size
	btn.add_theme_font_size_override("font_size", 12)
	btn.add_theme_color_override("font_color", Color(0.92, 0.90, 0.86))
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.03, 0.035, 0.042, 0.78)
	normal.border_width_left = 3
	normal.border_color = Color(0.74, 0.66, 0.52, 0.75)
	normal.content_margin_left = 10
	normal.content_margin_right = 10
	normal.content_margin_top = 3
	normal.content_margin_bottom = 3
	btn.add_theme_stylebox_override("normal", normal)
	var hover := normal.duplicate()
	hover.bg_color = Color(0.14, 0.125, 0.105, 0.92)
	hover.border_color = Color(0.95, 0.78, 0.48, 0.95)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", hover)
	return btn


func _make_icon_btn(ico: Texture2D, min_size: Vector2) -> Button:
	var btn := Button.new()
	btn.icon = ico
	btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	btn.expand_icon = true
	btn.custom_minimum_size = min_size
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.05, 0.055, 0.064, 0.82)
	normal.border_color = Color(0.54, 0.52, 0.48, 0.58)
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(3)
	normal.set_content_margin_all(6)
	btn.add_theme_stylebox_override("normal", normal)
	var hover := normal.duplicate()
	hover.bg_color = Color(0.16, 0.14, 0.12, 0.95)
	hover.border_color = Color(0.90, 0.76, 0.52, 0.95)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", hover)
	return btn


func _make_subtle_strip() -> PanelContainer:
	var p := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.045, 0.050, 0.058, 0.82)
	s.border_color = Color(0.58, 0.50, 0.40, 0.48)
	s.border_width_bottom = 1
	s.border_width_left = 2
	s.set_corner_radius_all(3)
	s.content_margin_left = 10
	s.content_margin_right = 10
	s.content_margin_top = 6
	s.content_margin_bottom = 6
	p.add_theme_stylebox_override("panel", s)
	return p


func _make_minimal_btn(text: String, min_size: Vector2) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = min_size
	btn.add_theme_font_size_override("font_size", 12)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.065, 0.072, 0.080, 0.88)
	normal.border_color = Color(0.54, 0.52, 0.48, 0.62)
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(3)
	normal.content_margin_left = 9
	normal.content_margin_right = 9
	normal.content_margin_top = 4
	normal.content_margin_bottom = 4
	btn.add_theme_stylebox_override("normal", normal)
	var hover := normal.duplicate()
	hover.bg_color = Color(0.15, 0.14, 0.125, 0.95)
	hover.border_color = Color(0.88, 0.74, 0.52, 0.92)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", hover)
	return btn


func _update_safe_area_and_layout() -> void:
	if hud_margin == null:
		return
	var base_pad := 10
	var left_pad := base_pad
	var right_pad := base_pad
	var top_pad := base_pad
	var bottom_pad := base_pad

	var win_size := DisplayServer.window_get_size()
	var safe := DisplayServer.get_display_safe_area()
	var vp := get_viewport()
	if vp != null and win_size.x > 0 and win_size.y > 0 and safe.size.x > 0 and safe.size.y > 0:
		var vp_size := vp.get_visible_rect().size
		var sx := vp_size.x / float(win_size.x)
		var sy := vp_size.y / float(win_size.y)
		left_pad = maxi(base_pad, int(ceil(float(safe.position.x) * sx)) + 8)
		top_pad = maxi(base_pad, int(ceil(float(safe.position.y) * sy)) + 8)
		right_pad = maxi(base_pad, int(ceil(float(win_size.x - safe.end.x) * sx)) + 8)
		bottom_pad = maxi(base_pad, int(ceil(float(win_size.y - safe.end.y) * sy)) + 8)

	hud_margin.add_theme_constant_override("margin_left", left_pad)
	hud_margin.add_theme_constant_override("margin_right", right_pad)
	hud_margin.add_theme_constant_override("margin_top", top_pad)
	hud_margin.add_theme_constant_override("margin_bottom", bottom_pad)
	_last_float_cam_size = -1.0
	_last_float_vp_size = Vector2.ZERO
