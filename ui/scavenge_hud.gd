extends Control

# V0.7.0 Atmospheric "This War of Mine"-Style Real-Time 2.5D Scavenge HUD.
# Provides:
# - Top-Left: District & Room Name, Live 24/7 Hourly Clock, Survivor HP/Energy/Warmth + Stealth Badge, Backpack Weight (kg)
# - Top-Right: Quick Sneak/Walk toggle, Flashlight ON/OFF, Return to Train (guides path to Exit Zone), Pause
# - Bottom-Right: Quick Field Medkit, Equipped Tool/Weapon slot, Backpack button
# - Floating Circular World Prop Icons with real-time radial search progress rings
# - Contextual Door Action Popover (Open Quietly, Shut, Pry with Crowbar, Pick Lock, Peek Doorway, Clear Rubble)
# - Compact Side-by-Side Loot & Backpack Transfer Overlay (enforcing survivor carry kg capacity)

signal prop_marker_tapped(prop_id: String)
signal door_action_selected(door_id: String, action_id: String)
signal sneak_toggled()
signal flashlight_toggled()
signal return_to_train_guided()
signal pause_toggled()
signal weapon_cycled()
signal medkit_used()
signal backpack_toggled()
signal loot_take_requested(prop_id: String, item_id: String, qty: int)
signal loot_take_all_requested(prop_id: String)
signal loot_drop_requested(prop_id: String, item_id: String, qty: int)
signal loot_overlay_closed()

const ItemDB := preload("res://data/item_database.gd")
const IconDB := preload("res://data/item_icon_db.gd")
const CircularStationBtnScript := preload("res://ui/circular_station_button.gd")
const VignetteLightShader := preload("res://shaders/atmospheric_vignette_light.gdshader")
const UITheme := preload("res://ui/ui_theme.gd")

const OVERHEAD_BAR_WIDTH_PX := 56.0
const OVERHEAD_HP_HEIGHT_PX := 5.0
const OVERHEAD_BAR_GAP_PX := 1.5
const OVERHEAD_STAMINA_HEIGHT_PX := 3.5

var _icon_cache: Dictionary = {}

var vignette_grade_rect: ColorRect
var vignette_grade_mat: ShaderMaterial
var damage_blood_vignette: Panel
var _blood_flash_timer: float = 0.0
var _blood_flash_duration: float = 0.22
var marker_layer: Control
var prop_markers: Dictionary = {}  # prop_id -> Button (CircularStationButton)
var exit_badge_lbl: Label
var survivor_tag_lbl: Label
var overhead_dual_bar_root: Control
var overhead_hp_bg: Panel
var overhead_hp_fill: Panel
var overhead_stamina_bg: Panel
var overhead_stamina_fill: Panel
var _overhead_hp_fill_style: StyleBoxFlat
var _overhead_stamina_fill_style: StyleBoxFlat

# Top-Left Borderless Status Panel + 3 Slim Progress Bars (HP, Stamina, Backpack Weight)
var top_left_panel: PanelContainer
var district_lbl: Label
var clock_lbl: Label
var hp_lbl: Label
var hp_bar: ProgressBar
var _hp_bar_fill_style: StyleBoxFlat
var vitals_lbl: Label
var stamina_bar: ProgressBar
var _stamina_bar_fill_style: StyleBoxFlat
var stealth_badge_lbl: Label
var weight_lbl: Label
var weight_bar: ProgressBar
var _weight_bar_fill_style: StyleBoxFlat
var _low_hp_pulse_active: bool = false
var _hud_pulse_clock: float = 0.0

# Top-Right Controls
var sneak_btn: Button
var flashlight_btn: Button
var return_guide_btn: Button
var pause_btn: Button

# Bottom-Right Equipment & Backpack
var medkit_btn: Button
var weapon_btn: Button
var backpack_btn: Button

# Door Action Popover
var door_popover: PanelContainer
var door_popover_title: Label
var door_popover_actions: VBoxContainer
var _active_popover_door_id: String = ""

# Compact Side-by-Side Loot & Backpack Transfer Overlay
var loot_overlay: PanelContainer
var loot_container_title_lbl: Label
var loot_weight_hdr_lbl: Label
var loot_left_box: VBoxContainer
var loot_right_box: VBoxContainer
var loot_take_all_btn: Button
var _active_loot_prop_id: String = ""

# Scavenge Toast Notification
var toast_panel: PanelContainer
var toast_lbl: Label
var _toast_timer: float = 0.0

# Styles for floating circular markers & sleek translucent HUD buttons
var _style_marker_norm: StyleBoxFlat
var _style_marker_hover: StyleBoxFlat
var _style_marker_locked: StyleBoxFlat
var _style_marker_empty: StyleBoxFlat
var _style_marker_exit: StyleBoxFlat
var _style_marker_hide_active: StyleBoxFlat
var _style_sleek_btn_norm: StyleBoxFlat
var _style_sleek_btn_hover: StyleBoxFlat
var _style_sleek_btn_active: StyleBoxFlat
var _style_sleek_btn_disabled: StyleBoxFlat


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_build_styles()
	_build_hud_hierarchy()


func _get_icon(icon_name: String) -> Texture2D:
	if _icon_cache.has(icon_name):
		return _icon_cache[icon_name]
	var path := "res://assets/icons/interactions/icon_%s.png" % icon_name
	var tex: Texture2D = load(path) as Texture2D if ResourceLoader.exists(path) else null
	_icon_cache[icon_name] = tex
	return tex


func _build_styles() -> void:
	_style_marker_norm = StyleBoxFlat.new()
	_style_marker_norm.bg_color = Color(0.04, 0.04, 0.04, 0.92)
	_style_marker_norm.border_color = UITheme.COLOR_BORDER_ACTIVE
	_style_marker_norm.set_border_width_all(2)
	_style_marker_norm.set_corner_radius_all(19)
	_style_marker_norm.set_content_margin_all(6)

	_style_marker_hover = _style_marker_norm.duplicate()
	_style_marker_hover.bg_color = Color(0.16, 0.16, 0.16, 0.98)
	_style_marker_hover.border_color = Color(1.0, 1.0, 1.0, 1.0)

	_style_marker_locked = _style_marker_norm.duplicate()
	_style_marker_locked.border_color = Color(0.66, 0.66, 0.66, 0.96)

	_style_marker_empty = _style_marker_norm.duplicate()
	_style_marker_empty.bg_color = Color(0.03, 0.03, 0.03, 0.60)
	_style_marker_empty.border_color = Color(0.36, 0.36, 0.36, 0.55)
	_style_marker_empty.set_border_width_all(1)

	_style_marker_exit = _style_marker_norm.duplicate()
	_style_marker_exit.bg_color = Color(0.08, 0.08, 0.08, 0.90)
	_style_marker_exit.border_color = UITheme.COLOR_BORDER_ACTIVE

	_style_marker_hide_active = _style_marker_norm.duplicate()
	_style_marker_hide_active.bg_color = Color(0.14, 0.14, 0.14, 0.96)
	_style_marker_hide_active.border_color = Color(1.0, 1.0, 1.0, 1.0)

	# Sleek semi-transparent stark monochrome charcoal HUD button styles (#070707 / #141414, 1px #3E3E3E border)
	_style_sleek_btn_norm = StyleBoxFlat.new()
	_style_sleek_btn_norm.bg_color = Color(0.055, 0.055, 0.055, 0.84)
	_style_sleek_btn_norm.border_color = UITheme.COLOR_BORDER_ASH
	_style_sleek_btn_norm.set_border_width_all(1)
	_style_sleek_btn_norm.set_corner_radius_all(2)
	_style_sleek_btn_norm.content_margin_left = 13
	_style_sleek_btn_norm.content_margin_right = 13
	_style_sleek_btn_norm.content_margin_top = 6
	_style_sleek_btn_norm.content_margin_bottom = 6

	_style_sleek_btn_hover = _style_sleek_btn_norm.duplicate()
	_style_sleek_btn_hover.bg_color = Color(0.12, 0.12, 0.12, 0.92)
	_style_sleek_btn_hover.border_color = UITheme.COLOR_BORDER_ACTIVE

	_style_sleek_btn_active = _style_sleek_btn_norm.duplicate()
	_style_sleek_btn_active.bg_color = Color(0.15, 0.15, 0.15, 0.94)
	_style_sleek_btn_active.border_color = UITheme.COLOR_BORDER_ACTIVE
	_style_sleek_btn_active.set_border_width_all(2)

	_style_sleek_btn_disabled = _style_sleek_btn_norm.duplicate()
	_style_sleek_btn_disabled.bg_color = Color(0.04, 0.04, 0.04, 0.52)
	_style_sleek_btn_disabled.border_color = Color(0.20, 0.20, 0.20, 0.45)


func _make_hud_panel_style(border_col: Color = Color(0.74, 0.60, 0.38, 0.82)) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.030, 0.033, 0.036, 0.92)
	s.border_color = border_col
	s.set_border_width_all(1)
	s.border_width_left = 3
	s.set_corner_radius_all(3)
	s.shadow_color = Color(0.0, 0.0, 0.0, 0.42)
	s.shadow_size = 4
	s.content_margin_left = 10
	s.content_margin_right = 10
	s.content_margin_top = 7
	s.content_margin_bottom = 7
	return s


func _make_hud_btn(txt: String, min_sz: Vector2, accent: Color = UITheme.COLOR_STEEL_BORDER) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = min_sz
	b.add_theme_font_size_override("font_size", UITheme.FONT_LABEL)
	b.add_theme_color_override("font_color", UITheme.COLOR_TEXT_PRIMARY)
	b.add_theme_color_override("font_disabled_color", Color(0.56, 0.58, 0.60, 0.72))
	var st := _style_sleek_btn_norm.duplicate()
	st.border_color = accent
	b.add_theme_stylebox_override("normal", st)
	b.add_theme_stylebox_override("hover", _style_sleek_btn_hover)
	b.add_theme_stylebox_override("pressed", _style_sleek_btn_active)
	b.add_theme_stylebox_override("disabled", _style_sleek_btn_disabled)
	return b


func _apply_drop_shadow_label(lbl: Label, fsize: int, col: Color) -> void:
	lbl.add_theme_font_size_override("font_size", fsize)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.90))
	lbl.add_theme_constant_override("shadow_offset_x", 1)
	lbl.add_theme_constant_override("shadow_offset_y", 2)
	lbl.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.72))
	lbl.add_theme_constant_override("outline_size", 3)


func _build_hud_hierarchy() -> void:
	# 0. Heavy Moody Vignette, Subtle Film Grain & Olive/Amber/Charcoal Atmospheric Grading Overlay (zero screen-copy)
	vignette_grade_mat = ShaderMaterial.new()
	vignette_grade_mat.shader = VignetteLightShader
	vignette_grade_mat.set_shader_parameter("vignette_strength", 0.54)
	vignette_grade_mat.set_shader_parameter("grain_strength", 0.022)
	vignette_grade_mat.set_shader_parameter("tint_wash", Color(0.065, 0.074, 0.060, 0.11))

	vignette_grade_rect = ColorRect.new()
	vignette_grade_rect.name = "ScavengeAtmosphericVignette"
	vignette_grade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vignette_grade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vignette_grade_rect.material = vignette_grade_mat
	add_child(vignette_grade_rect)

	# 0B. Full-Screen Crimson Blood Vignette Flash on Zombie Hit (0.22s visceral combat feedback)
	damage_blood_vignette = Panel.new()
	damage_blood_vignette.name = "DamageBloodVignette"
	damage_blood_vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	damage_blood_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var blood_st := StyleBoxFlat.new()
	blood_st.bg_color = Color(0.58, 0.03, 0.03, 0.24)
	blood_st.border_color = Color(0.86, 0.05, 0.04, 0.88)
	blood_st.set_border_width_all(44)
	blood_st.set_corner_radius_all(8)
	damage_blood_vignette.add_theme_stylebox_override("panel", blood_st)
	damage_blood_vignette.visible = false
	add_child(damage_blood_vignette)

	# 1. Projected World Marker Layer
	marker_layer = Control.new()
	marker_layer.name = "ScavengeProjectedMarkers"
	marker_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	marker_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(marker_layer)

	exit_badge_lbl = Label.new()
	exit_badge_lbl.name = "ExitZoneBadge"
	exit_badge_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	exit_badge_lbl.add_theme_font_size_override("font_size", UITheme.FONT_LABEL)
	exit_badge_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_PRIMARY)
	exit_badge_lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.92))
	exit_badge_lbl.add_theme_constant_override("shadow_offset_x", 1)
	exit_badge_lbl.add_theme_constant_override("shadow_offset_y", 2)
	var eb_st := UITheme.make_monochrome_panel(10, 4, 2, UITheme.COLOR_BORDER_ACTIVE, Color(0.05, 0.05, 0.05, 0.90))
	exit_badge_lbl.add_theme_stylebox_override("normal", eb_st)
	exit_badge_lbl.visible = false
	marker_layer.add_child(exit_badge_lbl)

	survivor_tag_lbl = Label.new()
	survivor_tag_lbl.name = "ScavengeSurvivorTag"
	survivor_tag_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	survivor_tag_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_drop_shadow_label(survivor_tag_lbl, UITheme.FONT_SMALL, Color(0.97, 0.95, 0.90))
	survivor_tag_lbl.visible = false
	marker_layer.add_child(survivor_tag_lbl)

	# Survivor World-Space Overhead Dual-Bar (5px Crimson HP + 1.5px gap + 3.5px Amber-Gold Stamina, matching zombie HP bar width)
	overhead_dual_bar_root = Control.new()
	overhead_dual_bar_root.name = "SurvivorOverheadDualBar"
	overhead_dual_bar_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overhead_dual_bar_root.size = Vector2(OVERHEAD_BAR_WIDTH_PX, OVERHEAD_HP_HEIGHT_PX + OVERHEAD_BAR_GAP_PX + OVERHEAD_STAMINA_HEIGHT_PX)
	overhead_dual_bar_root.visible = false
	marker_layer.add_child(overhead_dual_bar_root)

	var oh_bg_st := StyleBoxFlat.new()
	oh_bg_st.bg_color = Color(0.05, 0.065, 0.078, 0.86)
	oh_bg_st.border_color = Color(0.02, 0.025, 0.03, 0.90)
	oh_bg_st.set_border_width_all(1)
	oh_bg_st.set_corner_radius_all(1)

	overhead_hp_bg = Panel.new()
	overhead_hp_bg.name = "OverheadHPBg"
	overhead_hp_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overhead_hp_bg.position = Vector2(0.0, 0.0)
	overhead_hp_bg.size = Vector2(OVERHEAD_BAR_WIDTH_PX, OVERHEAD_HP_HEIGHT_PX)
	overhead_hp_bg.add_theme_stylebox_override("panel", oh_bg_st)
	overhead_dual_bar_root.add_child(overhead_hp_bg)

	_overhead_hp_fill_style = StyleBoxFlat.new()
	_overhead_hp_fill_style.bg_color = UITheme.COLOR_CRIMSON
	_overhead_hp_fill_style.set_corner_radius_all(1)

	overhead_hp_fill = Panel.new()
	overhead_hp_fill.name = "OverheadHPFill"
	overhead_hp_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overhead_hp_fill.position = Vector2(0.0, 0.0)
	overhead_hp_fill.size = Vector2(OVERHEAD_BAR_WIDTH_PX, OVERHEAD_HP_HEIGHT_PX)
	overhead_hp_fill.add_theme_stylebox_override("panel", _overhead_hp_fill_style)
	overhead_hp_bg.add_child(overhead_hp_fill)

	overhead_stamina_bg = Panel.new()
	overhead_stamina_bg.name = "OverheadStaminaBg"
	overhead_stamina_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overhead_stamina_bg.position = Vector2(0.0, OVERHEAD_HP_HEIGHT_PX + OVERHEAD_BAR_GAP_PX)
	overhead_stamina_bg.size = Vector2(OVERHEAD_BAR_WIDTH_PX, OVERHEAD_STAMINA_HEIGHT_PX)
	overhead_stamina_bg.add_theme_stylebox_override("panel", oh_bg_st)
	overhead_dual_bar_root.add_child(overhead_stamina_bg)

	_overhead_stamina_fill_style = StyleBoxFlat.new()
	_overhead_stamina_fill_style.bg_color = UITheme.COLOR_AMBER_GOLD
	_overhead_stamina_fill_style.set_corner_radius_all(1)

	overhead_stamina_fill = Panel.new()
	overhead_stamina_fill.name = "OverheadStaminaFill"
	overhead_stamina_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overhead_stamina_fill.position = Vector2(0.0, 0.0)
	overhead_stamina_fill.size = Vector2(OVERHEAD_BAR_WIDTH_PX, OVERHEAD_STAMINA_HEIGHT_PX)
	overhead_stamina_fill.add_theme_stylebox_override("panel", _overhead_stamina_fill_style)
	overhead_stamina_bg.add_child(overhead_stamina_fill)

	# 2. Safe-Margin Outer Layout
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	add_child(margin)

	var root_v := VBoxContainer.new()
	root_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(root_v)

	# --- TOP BAR ---
	var top_row := HBoxContainer.new()
	top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_theme_constant_override("separation", 10)
	root_v.add_child(top_row)

	# TOP-LEFT: Clean Borderless Info Overlay with Larger Drop-Shadow Typography + 3 Slim Vitals/Weight Progress Bars
	top_left_panel = PanelContainer.new()
	top_left_panel.name = "ScavengeTopLeftStrip"
	top_left_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_left_panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	top_row.add_child(top_left_panel)

	var tlv := VBoxContainer.new()
	tlv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tlv.add_theme_constant_override("separation", 4)
	top_left_panel.add_child(tlv)

	district_lbl = Label.new()
	_apply_drop_shadow_label(district_lbl, UITheme.FONT_TITLE, Color(0.98, 0.97, 0.94))
	tlv.add_child(district_lbl)

	var clk_row := HBoxContainer.new()
	clk_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clk_row.add_theme_constant_override("separation", 10)
	tlv.add_child(clk_row)

	clock_lbl = Label.new()
	_apply_drop_shadow_label(clock_lbl, UITheme.FONT_BODY, Color(0.91, 0.93, 0.96))
	clk_row.add_child(clock_lbl)

	stealth_badge_lbl = Label.new()
	stealth_badge_lbl.visible = false
	_apply_drop_shadow_label(stealth_badge_lbl, UITheme.FONT_LABEL, UITheme.COLOR_AMBER)
	clk_row.add_child(stealth_badge_lbl)

	# Bar 1: HP Bar (Crimson #C93B3B, pulses red below 25%)
	var hp_box := VBoxContainer.new()
	hp_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_box.add_theme_constant_override("separation", 2)
	tlv.add_child(hp_box)

	hp_lbl = Label.new()
	_apply_drop_shadow_label(hp_lbl, UITheme.FONT_LABEL, Color(0.95, 0.93, 0.92))
	hp_box.add_child(hp_lbl)

	hp_bar = ProgressBar.new()
	hp_bar.name = "ScavengeTopLeftHPBar"
	hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_bar.clip_contents = true
	_hp_bar_fill_style = UITheme.style_slim_progress_bar(hp_bar, UITheme.COLOR_BAR_FILL_PRIMARY, Vector2(228.0, 7.0), UITheme.COLOR_BAR_TRACK, 1)
	hp_bar.max_value = 100.0
	hp_bar.value = 100.0
	hp_box.add_child(hp_bar)

	# Bar 2: Stamina / Thể lực Bar (Monochrome mid-light grey + Body Temperature)
	var stam_box := VBoxContainer.new()
	stam_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stam_box.add_theme_constant_override("separation", 2)
	tlv.add_child(stam_box)

	vitals_lbl = Label.new()
	_apply_drop_shadow_label(vitals_lbl, UITheme.FONT_LABEL, UITheme.COLOR_TEXT_SECONDARY)
	stam_box.add_child(vitals_lbl)

	stamina_bar = ProgressBar.new()
	stamina_bar.name = "ScavengeTopLeftStaminaBar"
	stamina_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stamina_bar.clip_contents = true
	_stamina_bar_fill_style = UITheme.style_slim_progress_bar(stamina_bar, Color(0.70, 0.70, 0.70, 1.0), Vector2(228.0, 7.0), UITheme.COLOR_BAR_TRACK, 1)
	stamina_bar.max_value = 100.0
	stamina_bar.value = 100.0
	stam_box.add_child(stamina_bar)

	# Bar 3: Backpack Weight Bar (V0.8.7 Fix: corner_radius <= 1 + clip_contents = true -> ZERO floating dot below bar at < 3% fill!)
	var w_box := VBoxContainer.new()
	w_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	w_box.add_theme_constant_override("separation", 2)
	tlv.add_child(w_box)

	weight_lbl = Label.new()
	_apply_drop_shadow_label(weight_lbl, UITheme.FONT_LABEL, UITheme.COLOR_TEXT_SECONDARY)
	w_box.add_child(weight_lbl)

	weight_bar = ProgressBar.new()
	weight_bar.name = "ScavengeTopLeftWeightBar"
	weight_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	weight_bar.clip_contents = true
	_weight_bar_fill_style = UITheme.style_slim_progress_bar(weight_bar, UITheme.COLOR_BAR_FILL_SECOND, Vector2(228.0, 7.0), UITheme.COLOR_BAR_TRACK, 1)
	weight_bar.visible = true
	w_box.add_child(weight_bar)

	var top_spacer := Control.new()
	top_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_child(top_spacer)

	# TOP-RIGHT: Sleek Semi-Transparent Gunmetal Rounded Action Bar ([Đi rón rén], [Bật đèn]/[Tắt đèn], [← Rút về Đoàn tàu], [||])
	var top_right := HBoxContainer.new()
	top_right.add_theme_constant_override("separation", 8)
	top_right.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	top_row.add_child(top_right)

	sneak_btn = _make_hud_btn("Đi rón rén", Vector2(118, 40))
	sneak_btn.name = "ScavengeSneakToggleButton"
	sneak_btn.pressed.connect(func() -> void: sneak_toggled.emit())
	top_right.add_child(sneak_btn)

	flashlight_btn = _make_hud_btn("Bật đèn", Vector2(106, 40))
	flashlight_btn.name = "ScavengeFlashlightButton"
	flashlight_btn.pressed.connect(func() -> void: flashlight_toggled.emit())
	top_right.add_child(flashlight_btn)

	return_guide_btn = _make_hud_btn("← Rút về Đoàn tàu", Vector2(168, 40))
	return_guide_btn.name = "ScavengeReturnGuideButton"
	return_guide_btn.pressed.connect(func() -> void: return_to_train_guided.emit())
	top_right.add_child(return_guide_btn)

	pause_btn = _make_hud_btn("||", Vector2(44, 40))
	pause_btn.name = "ScavengePauseButton"
	pause_btn.pressed.connect(func() -> void: pause_toggled.emit())
	top_right.add_child(pause_btn)

	var mid_spacer := Control.new()
	mid_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_v.add_child(mid_spacer)

	# --- BOTTOM BAR ---
	var bot_row := HBoxContainer.new()
	bot_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_v.add_child(bot_row)

	var bot_spacer := Control.new()
	bot_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bot_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bot_row.add_child(bot_spacer)

	# BOTTOM-RIGHT: Sleek Translucent Gear Bar ([Tay không (12)] / Weapon + [Ba lô (<used>kg)])
	var bot_right := HBoxContainer.new()
	bot_right.add_theme_constant_override("separation", 8)
	bot_row.add_child(bot_right)

	medkit_btn = _make_hud_btn("+Băng bó", Vector2(120, 42), UITheme.COLOR_CRIMSON)
	medkit_btn.name = "ScavengeMedkitButton"
	medkit_btn.visible = false
	medkit_btn.pressed.connect(func() -> void: medkit_used.emit())
	bot_right.add_child(medkit_btn)

	weapon_btn = _make_hud_btn("Tay không (12)", Vector2(162, 42))
	weapon_btn.name = "ScavengeEquippedWeaponButton"
	weapon_btn.pressed.connect(func() -> void: weapon_cycled.emit())
	bot_right.add_child(weapon_btn)

	backpack_btn = _make_hud_btn("Ba lô (0.0kg)", Vector2(142, 42))
	backpack_btn.name = "ScavengeBackpackButton"
	backpack_btn.pressed.connect(func() -> void: backpack_toggled.emit())
	bot_right.add_child(backpack_btn)

	# 3. Contextual Door Action Popover
	_build_door_popover()

	# 4. Compact Side-by-Side Loot & Backpack Transfer Overlay
	_build_loot_transfer_overlay()

	# 5. Bottom-Center Scavenge Toast Strip
	toast_panel = PanelContainer.new()
	toast_panel.name = "ScavengeToastBanner"
	toast_panel.visible = false
	toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	toast_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	toast_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	toast_panel.offset_bottom = -20.0
	toast_panel.add_theme_stylebox_override("panel", _make_hud_panel_style(Color(0.92, 0.78, 0.50, 0.90)))
	add_child(toast_panel)

	toast_lbl = Label.new()
	toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_lbl.add_theme_font_size_override("font_size", 12)
	toast_lbl.add_theme_color_override("font_color", Color(0.96, 0.92, 0.82))
	toast_panel.add_child(toast_lbl)


func _build_door_popover() -> void:
	door_popover = PanelContainer.new()
	door_popover.name = "ScavengeDoorPopover"
	door_popover.visible = false
	door_popover.custom_minimum_size = Vector2(215, 0)
	door_popover.add_theme_stylebox_override("panel", _make_hud_panel_style(Color(0.92, 0.78, 0.52, 0.92)))
	add_child(door_popover)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	door_popover.add_child(vb)

	var hdr := HBoxContainer.new()
	vb.add_child(hdr)

	door_popover_title = Label.new()
	door_popover_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	door_popover_title.add_theme_font_size_override("font_size", 12)
	door_popover_title.add_theme_color_override("font_color", Color(0.95, 0.85, 0.64))
	hdr.add_child(door_popover_title)

	var close_b := _make_hud_btn("X", Vector2(26, 24))
	close_b.pressed.connect(close_door_popover)
	hdr.add_child(close_b)

	door_popover_actions = VBoxContainer.new()
	door_popover_actions.add_theme_constant_override("separation", 4)
	vb.add_child(door_popover_actions)


func _build_loot_transfer_overlay() -> void:
	loot_overlay = PanelContainer.new()
	loot_overlay.name = "ScavengeLootTransferOverlay"
	loot_overlay.visible = false
	loot_overlay.set_anchors_preset(Control.PRESET_CENTER)
	loot_overlay.grow_horizontal = Control.GROW_DIRECTION_BOTH
	loot_overlay.grow_vertical = Control.GROW_DIRECTION_BOTH
	loot_overlay.custom_minimum_size = Vector2(640, 340)
	var st := _make_hud_panel_style(Color(0.88, 0.76, 0.54, 0.94))
	st.bg_color = Color(0.04, 0.045, 0.054, 0.96)
	st.set_content_margin_all(12)
	loot_overlay.add_theme_stylebox_override("panel", st)
	add_child(loot_overlay)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 8)
	loot_overlay.add_child(root_v)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	root_v.add_child(hdr)

	loot_container_title_lbl = Label.new()
	loot_container_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	loot_container_title_lbl.add_theme_font_size_override("font_size", 14)
	loot_container_title_lbl.add_theme_color_override("font_color", Color(0.96, 0.86, 0.64))
	hdr.add_child(loot_container_title_lbl)

	loot_weight_hdr_lbl = Label.new()
	loot_weight_hdr_lbl.add_theme_font_size_override("font_size", 12)
	loot_weight_hdr_lbl.add_theme_color_override("font_color", Color(0.84, 0.90, 0.80))
	hdr.add_child(loot_weight_hdr_lbl)

	loot_take_all_btn = _make_hud_btn("", Vector2(148, 32), Color(0.48, 0.86, 0.58, 0.90))
	loot_take_all_btn.name = "ScavengeLootTakeAllButton"
	loot_take_all_btn.pressed.connect(func() -> void:
		if _active_loot_prop_id != "":
			loot_take_all_requested.emit(_active_loot_prop_id)
	)
	hdr.add_child(loot_take_all_btn)

	var close_b := _make_hud_btn("X", Vector2(34, 32))
	close_b.name = "ScavengeLootCloseButton"
	close_b.pressed.connect(func() -> void:
		close_loot_overlay()
		loot_overlay_closed.emit()
	)
	hdr.add_child(close_b)

	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 12)
	root_v.add_child(cols)

	# Left Column: Container / Ground Items
	var left_panel := PanelContainer.new()
	left_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_panel.add_theme_stylebox_override("panel", _make_hud_panel_style(Color(0.42, 0.44, 0.48, 0.60)))
	cols.add_child(left_panel)

	var left_scroll := ScrollContainer.new()
	left_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_panel.add_child(left_scroll)

	loot_left_box = VBoxContainer.new()
	loot_left_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	loot_left_box.add_theme_constant_override("separation", 5)
	left_scroll.add_child(loot_left_box)

	# Right Column: Survivor Backpack
	var right_panel := PanelContainer.new()
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_panel.add_theme_stylebox_override("panel", _make_hud_panel_style(Color(0.58, 0.52, 0.40, 0.68)))
	cols.add_child(right_panel)

	var right_scroll := ScrollContainer.new()
	right_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_panel.add_child(right_scroll)

	loot_right_box = VBoxContainer.new()
	loot_right_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	loot_right_box.add_theme_constant_override("separation", 5)
	right_scroll.add_child(loot_right_box)


func rebuild_prop_markers(props: Dictionary) -> void:
	for pid in prop_markers.keys():
		var old_b: Node = prop_markers[pid]
		if is_instance_valid(old_b):
			marker_layer.remove_child(old_b)
			old_b.free()
	prop_markers.clear()
	close_door_popover()
	close_loot_overlay()

	for pid_raw in props.keys():
		var pid := str(pid_raw)
		var p: Dictionary = props[pid]
		var btn: Button = CircularStationBtnScript.new()
		btn.name = "ScavIcon_" + pid
		btn.station_id = pid
		btn.text = ""
		btn.icon = _get_icon(str(p.get("icon", "storage")))
		btn.add_theme_stylebox_override("normal", _style_marker_norm)
		btn.add_theme_stylebox_override("hover", _style_marker_hover)
		btn.add_theme_stylebox_override("pressed", _style_marker_hover)
		btn.pressed.connect(func() -> void: prop_marker_tapped.emit(pid))
		btn.visible = false
		marker_layer.add_child(btn)
		prop_markers[pid] = btn


func update_projected_markers(
	camera: Camera3D,
	props: Dictionary,
	nav: Node,
	lighting: Node3D,
	survivor: CharacterBody3D,
	searching_prop_id: String,
	search_prog_01: float,
	search_rem_sec: float,
	suppress_nearby_loot_for_combat: bool = false
) -> void:
	if camera == null or not visible:
		return
	var vp_size := get_viewport_rect().size

	for pid_raw in prop_markers.keys():
		var pid := str(pid_raw)
		var btn: Button = prop_markers[pid]
		if not props.has(pid):
			btn.visible = false
			continue
		var p: Dictionary = props[pid]
		var ptype := str(p.get("type", ""))
		var rid := str(p.get("room_id", "room_yard"))

		var show_marker := false
		if ptype == "exit_zone":
			show_marker = true
		elif ptype == "door":
			var rb := str(p.get("room_b", ""))
			show_marker = (
				lighting == null
				or lighting.is_room_currently_visible(rid)
				or (rb != "" and lighting.is_room_currently_visible(rb))
			)
		else:
			show_marker = (lighting == null or lighting.is_room_currently_visible(rid))
			# V0.7.1: Suppress nearby background loot markers when an alert/chasing zombie is within 3.5m so combat/flee taps never misfire!
			if show_marker and suppress_nearby_loot_for_combat and ptype == "loot_container" and survivor != null:
				var p_pos: Vector3 = p.get("pos", Vector3.ZERO)
				if int(p.get("floor", 0)) == int(survivor.current_floor) and absf(p_pos.x - survivor.position.x) <= 4.2:
					show_marker = false

		if not show_marker:
			btn.visible = false
			continue

		var wp: Vector3 = p.get("marker_pos", p.get("pos", Vector3.ZERO))
		if camera.is_position_behind(wp):
			btn.visible = false
			continue
		var sp := camera.unproject_position(wp)
		if sp.x < -30.0 or sp.x > vp_size.x + 30.0 or sp.y < -30.0 or sp.y > vp_size.y + 30.0:
			btn.visible = false
			continue

		btn.visible = true
		btn.position = sp - Vector2(19.0, 19.0)

		# Style per prop state
		if ptype == "exit_zone":
			btn.add_theme_stylebox_override("normal", _style_marker_exit)
			exit_badge_lbl.visible = true
			exit_badge_lbl.text = "◀ " + tr("SCAV_PROP_EXIT")
			exit_badge_lbl.position = Vector2(maxf(14.0, sp.x - 44.0), sp.y - 44.0)
		elif ptype == "hiding_spot":
			var active_here: bool = (survivor != null and bool(survivor.is_hidden_in_spot) and str(survivor.active_hiding_spot_id) == pid)
			btn.add_theme_stylebox_override("normal", _style_marker_hide_active if active_here else _style_marker_norm)
		elif ptype == "door":
			var did := str(p.get("door_id", ""))
			var dst: String = nav.get_door_state(did) if nav != null else "closed"
			if dst in ["locked", "rubble"]:
				btn.add_theme_stylebox_override("normal", _style_marker_locked)
			elif dst == "open":
				btn.add_theme_stylebox_override("normal", _style_marker_empty)
			else:
				btn.add_theme_stylebox_override("normal", _style_marker_norm)
		elif ptype == "loot_container":
			var loot_d: Dictionary = p.get("loot", {})
			if bool(p.get("locked", false)):
				btn.add_theme_stylebox_override("normal", _style_marker_locked)
			elif bool(p.get("searched", false)) and loot_d.is_empty():
				btn.add_theme_stylebox_override("normal", _style_marker_empty)
			else:
				btn.add_theme_stylebox_override("normal", _style_marker_norm)

		if pid == searching_prop_id:
			btn.set_action_progress(search_prog_01, search_rem_sec)
		else:
			btn.set_action_progress(0.0, 0.0)

	# Floating Survivor Nameplate + World-Space Overhead Dual-Bar (5px Crimson HP + 1.5px gap + 3.5px Amber-Gold Stamina)
	# Strictly clipped below current room ceiling & NEVER floating over unopened upper-floor Fog of War!
	if survivor != null and is_instance_valid(survivor) and not survivor.is_dead:
		var own_room_vis := (lighting == null or bool(lighting.is_room_currently_visible(survivor.current_region_id)))
		if not own_room_vis:
			survivor_tag_lbl.visible = false
			overhead_dual_bar_root.visible = false
			return
		var head_wp: Vector3 = survivor.get_nameplate_world_pos()
		var upper_unrevealed := false
		var upper_fog_bot_y := 1e9
		if nav != null and nav.regions.has(survivor.current_region_id):
			var cur_r: Dictionary = nav.regions[survivor.current_region_id]
			head_wp.y = minf(head_wp.y, float(cur_r.get("ceiling_y", head_wp.y + 0.5)) - 0.26)
			if lighting != null:
				var next_fl := int(survivor.current_floor) + 1
				for urid_raw in nav.floor_rooms.get(next_fl, []):
					var urid := str(urid_raw)
					var ur: Dictionary = nav.regions.get(urid, {})
					if not ur.is_empty() and survivor.position.x >= float(ur["min_x"]) - 0.65 and survivor.position.x <= float(ur["max_x"]) + 0.65:
						if not bool(lighting.is_room_currently_visible(urid)):
							upper_unrevealed = true
							upper_fog_bot_y = minf(upper_fog_bot_y, float(ur.get("fog_y0", ur.get("floor_y", head_wp.y))))
							break
		if upper_unrevealed:
			head_wp.y = minf(head_wp.y, upper_fog_bot_y - 0.24)
		if not camera.is_position_behind(head_wp):
			var hsp := camera.unproject_position(head_wp)
			var hp_pct := clampf(survivor.health / 100.0, 0.0, 1.0)
			var st_pct := clampf(survivor.energy / 100.0, 0.0, 1.0)
			overhead_hp_fill.size = Vector2(OVERHEAD_BAR_WIDTH_PX * hp_pct, OVERHEAD_HP_HEIGHT_PX)
			overhead_stamina_fill.size = Vector2(OVERHEAD_BAR_WIDTH_PX * st_pct, OVERHEAD_STAMINA_HEIGHT_PX)
			overhead_dual_bar_root.visible = true
			overhead_dual_bar_root.position = hsp - Vector2(OVERHEAD_BAR_WIDTH_PX * 0.5, 11.0)

			survivor_tag_lbl.visible = true
			var sname := str(survivor.profile.short_name) if survivor.profile != null else "Survivor"
			if survivor.is_hidden_in_spot:
				survivor_tag_lbl.text = "%s [%s]" % [sname, tr("SCAV_BADGE_HIDDEN")]
			elif survivor.sneak_mode:
				survivor_tag_lbl.text = "%s [%s]" % [sname, tr("SCAV_BADGE_SNEAK")]
			else:
				survivor_tag_lbl.text = sname
			survivor_tag_lbl.reset_size()
			survivor_tag_lbl.position = Vector2(hsp.x - survivor_tag_lbl.size.x * 0.5, overhead_dual_bar_root.position.y - survivor_tag_lbl.size.y - 2.0)
		else:
			survivor_tag_lbl.visible = false
			overhead_dual_bar_root.visible = false
	else:
		survivor_tag_lbl.visible = false
		overhead_dual_bar_root.visible = false


static func resolve_is_night_for_clock(clock_str: String, fallback_is_night: bool) -> bool:
	var s := clock_str.strip_edges().to_upper()
	var colon := s.find(":")
	if colon > 0:
		var h_part := s.substr(0, colon).strip_edges()
		if h_part.is_valid_int():
			var h := h_part.to_int()
			if s.ends_with("PM") and h < 12:
				h += 12
			elif s.ends_with("AM") and h == 12:
				h = 0
			h = posmod(h, 24)
			# Strictly 06:00–17:59 = Ban ngày (false), 18:00–05:59 = Ban đêm (true)!
			return (h < 6 or h >= 18)
	return fallback_is_night


func refresh_hud_state(
	district_name: String,
	room_name: String,
	day_num: int,
	clock_str: String,
	is_night: bool,
	is_paused: bool,
	survivor: CharacterBody3D,
	weight_info: Dictionary,
	flashlight_avail: bool,
	flashlight_on: bool,
	weapon_info: Dictionary,
	medkit_count: int
) -> void:
	district_lbl.text = "%s • %s" % [district_name, room_name] if room_name != "" else district_name
	var auth_night := resolve_is_night_for_clock(clock_str, is_night)
	var period_txt := tr("CITY_TOD_NIGHT_SHORT") if auth_night else tr("CITY_TOD_DAY_SHORT")
	clock_lbl.text = "%s %d • %s (%s)" % [tr("HUD_DAY_WORD"), day_num, clock_str, period_txt]

	if survivor != null:
		var cur_hp := clampf(survivor.health, 0.0, 100.0)
		var cur_en := clampf(survivor.energy, 0.0, 100.0)
		hp_lbl.text = "HP %.0f / 100" % cur_hp
		hp_bar.value = cur_hp
		_low_hp_pulse_active = (cur_hp < 25.0)
		if not _low_hp_pulse_active and _hp_bar_fill_style != null:
			_hp_bar_fill_style.bg_color = UITheme.COLOR_CRIMSON
		if not _low_hp_pulse_active and _overhead_hp_fill_style != null:
			_overhead_hp_fill_style.bg_color = UITheme.COLOR_CRIMSON

		vitals_lbl.text = "%s %.0f / 100 | %.1f°C" % [
			tr("STAT_ENERGY"),
			cur_en,
			survivor.body_temp_c,
		]
		stamina_bar.value = cur_en
		if overhead_hp_fill != null:
			overhead_hp_fill.size = Vector2(OVERHEAD_BAR_WIDTH_PX * (cur_hp / 100.0), OVERHEAD_HP_HEIGHT_PX)
		if overhead_stamina_fill != null:
			overhead_stamina_fill.size = Vector2(OVERHEAD_BAR_WIDTH_PX * (cur_en / 100.0), OVERHEAD_STAMINA_HEIGHT_PX)

		if survivor.is_hidden_in_spot:
			stealth_badge_lbl.visible = true
			stealth_badge_lbl.text = "[%s]" % tr("SCAV_BADGE_HIDDEN")
		elif survivor.sneak_mode:
			stealth_badge_lbl.visible = true
			stealth_badge_lbl.text = "[%s]" % tr("SCAV_BADGE_SNEAK")
		else:
			stealth_badge_lbl.visible = false

		sneak_btn.text = tr("SCAV_HUD_BTN_SNEAK")
		sneak_btn.add_theme_stylebox_override("normal", _style_sleek_btn_active if survivor.sneak_mode else _style_sleek_btn_norm)
		sneak_btn.add_theme_color_override("font_color", UITheme.COLOR_TEXT_PRIMARY)
	else:
		_low_hp_pulse_active = false
		stealth_badge_lbl.visible = false

	var used_kg := float(weight_info.get("used_kg", 0.0))
	var max_kg := maxf(1.0, float(weight_info.get("max_kg", 20.0)))
	weight_lbl.text = tr("SCAV_HUD_WEIGHT_FMT") % [used_kg, max_kg]
	weight_bar.max_value = max_kg
	weight_bar.value = clampf(used_kg, 0.0, max_kg)
	if _weight_bar_fill_style != null:
		var w_ratio := clampf(used_kg / max_kg, 0.0, 1.0)
		_weight_bar_fill_style.set_corner_radius_all(0 if w_ratio < 0.05 else 1)
		if used_kg <= 0.001:
			_weight_bar_fill_style.bg_color = Color(0.55, 0.55, 0.55, 0.0)
		elif w_ratio >= 0.90:
			_weight_bar_fill_style.bg_color = UITheme.COLOR_BORDER_ACTIVE
		elif w_ratio >= 0.72:
			var t_warn := clampf((w_ratio - 0.72) / 0.18, 0.0, 1.0)
			_weight_bar_fill_style.bg_color = UITheme.COLOR_BAR_FILL_SECOND.lerp(UITheme.COLOR_BAR_FILL_PRIMARY, t_warn)
		else:
			_weight_bar_fill_style.bg_color = UITheme.COLOR_BAR_FILL_SECOND

	if not flashlight_avail:
		flashlight_btn.text = tr("SCAV_HUD_BTN_FLASH_NONE")
		flashlight_btn.disabled = true
		flashlight_btn.add_theme_stylebox_override("normal", _style_sleek_btn_disabled)
	else:
		flashlight_btn.disabled = false
		flashlight_btn.text = tr("SCAV_HUD_BTN_FLASH_TURN_OFF") if flashlight_on else tr("SCAV_HUD_BTN_FLASH_TURN_ON")
		flashlight_btn.add_theme_stylebox_override("normal", _style_sleek_btn_active if flashlight_on else _style_sleek_btn_norm)
		flashlight_btn.add_theme_color_override("font_color", UITheme.COLOR_TEXT_PRIMARY)

	return_guide_btn.text = tr("SCAV_HUD_EXIT_GUIDE")
	pause_btn.text = "▶" if is_paused else "||"

	medkit_btn.visible = (medkit_count > 0 and survivor != null and survivor.health < 92.0)
	if medkit_count > 0:
		medkit_btn.text = "+%s (%d)" % [tr("SCAV_HUD_USE_MEDKIT"), medkit_count]

	var wid_hud := str(weapon_info.get("id", ""))
	weapon_btn.icon = IconDB.get_icon(wid_hud) if wid_hud != "" else null
	weapon_btn.expand_icon = true
	if bool(weapon_info.get("is_firearm", false)):
		var acnt := int(weapon_info.get("ammo_count", 0))
		var is_vi_w := TranslationServer.get_locale().begins_with("vi")
		if acnt > 0:
			weapon_btn.text = "%s (%.0f) • %d%s" % [str(weapon_info.get("name", "")), float(weapon_info.get("damage", 48.0)), acnt, "v" if is_vi_w else "r"]
		else:
			weapon_btn.text = "%s (%.0f) • %s" % [str(weapon_info.get("name", "")), float(weapon_info.get("damage", 48.0)), "Hết đạn!" if is_vi_w else "0 Ammo"]
	else:
		weapon_btn.text = "%s (%.0f)" % [str(weapon_info.get("name", tr("SCAV_UNARMED"))), float(weapon_info.get("damage", 12.0))]
	backpack_btn.text = "%s (%.1fkg)" % [tr("SCAV_HUD_BACKPACK_BTN"), used_kg]


func open_door_popover(
	door_id: String,
	door_state: String,
	screen_pos: Vector2,
	has_crowbar: bool,
	has_lockpick: bool
) -> void:
	_active_popover_door_id = door_id
	for c in door_popover_actions.get_children():
		door_popover_actions.remove_child(c)
		c.free()

	door_popover_title.text = tr("SCAV_PROP_DOOR")
	var options: Array[Array] = []
	if door_state == "open":
		options.append(["shut", tr("SCAV_ACT_DOOR_SHUT")])
	elif door_state == "closed":
		options.append(["open_quiet", tr("SCAV_ACT_DOOR_OPEN_QUIET")])
		options.append(["peek", tr("SCAV_ACT_DOOR_PEEK")])
	elif door_state == "locked":
		if has_crowbar:
			options.append(["pry", tr("SCAV_ACT_DOOR_PRY")])
		if has_lockpick:
			options.append(["lockpick", tr("SCAV_ACT_DOOR_LOCKPICK")])
		if not has_crowbar and not has_lockpick:
			options.append(["pry_missing", tr("SCAV_ACT_DOOR_LOCKED_NEED_TOOL")])
		options.append(["peek", tr("SCAV_ACT_DOOR_PEEK")])
	elif door_state == "rubble":
		options.append(["clear_rubble", tr("SCAV_ACT_DOOR_RUBBLE")])

	for opt in options:
		var aid := str(opt[0])
		var lbl := str(opt[1])
		var b := _make_hud_btn(lbl, Vector2(195, 34))
		if aid == "pry_missing":
			b.disabled = true
		else:
			b.pressed.connect(func() -> void:
				var target_did := _active_popover_door_id
				close_door_popover()
				door_action_selected.emit(target_did, aid)
			)
		door_popover_actions.add_child(b)

	var vp_sz := get_viewport_rect().size
	door_popover.visible = true
	door_popover.position = Vector2(
		clampf(screen_pos.x + 22.0, 16.0, maxf(20.0, vp_sz.x - 245.0)),
		clampf(screen_pos.y - 30.0, 70.0, maxf(80.0, vp_sz.y - 190.0))
	)


func close_door_popover() -> void:
	_active_popover_door_id = ""
	if door_popover != null:
		door_popover.visible = false


func is_loot_overlay_open() -> bool:
	return loot_overlay != null and loot_overlay.visible


func get_active_loot_prop_id() -> String:
	return _active_loot_prop_id


func open_loot_transfer_overlay(
	prop_id: String,
	container_title: String,
	container_loot: Dictionary,
	carried_loot: Dictionary,
	packed_gear: Dictionary,
	weight_info: Dictionary
) -> void:
	close_door_popover()
	_active_loot_prop_id = prop_id
	loot_overlay.visible = true
	refresh_loot_transfer_overlay(container_title, container_loot, carried_loot, packed_gear, weight_info)


func refresh_loot_transfer_overlay(
	container_title: String,
	container_loot: Dictionary,
	carried_loot: Dictionary,
	packed_gear: Dictionary,
	weight_info: Dictionary
) -> void:
	if not is_loot_overlay_open():
		return
	loot_container_title_lbl.text = container_title
	var used_kg := float(weight_info.get("used_kg", 0.0))
	var max_kg := float(weight_info.get("max_kg", 20.0))
	var free_kg := float(weight_info.get("free_kg", 0.0))
	loot_weight_hdr_lbl.text = "%s (%.1f kg %s)" % [
		tr("SCAV_HUD_WEIGHT_FMT") % [used_kg, max_kg],
		free_kg,
		tr("SCAV_OVERLAY_FREE_KG"),
	]
	loot_take_all_btn.text = tr("SCAV_TAKE_ALL_BTN")
	loot_take_all_btn.disabled = container_loot.is_empty()

	for c in loot_left_box.get_children():
		loot_left_box.remove_child(c)
		c.free()
	for c in loot_right_box.get_children():
		loot_right_box.remove_child(c)
		c.free()

	# Left Column Header + Items
	var l_hdr := Label.new()
	l_hdr.text = tr("SCAV_OVERLAY_CONTAINER_HDR")
	l_hdr.add_theme_font_size_override("font_size", 12)
	l_hdr.add_theme_color_override("font_color", Color(0.92, 0.84, 0.66))
	loot_left_box.add_child(l_hdr)

	if container_loot.is_empty():
		var emp := Label.new()
		emp.text = tr("SCAV_OVERLAY_EMPTY")
		emp.add_theme_font_size_override("font_size", 11)
		emp.add_theme_color_override("font_color", Color(0.62, 0.64, 0.66))
		loot_left_box.add_child(emp)
	else:
		for iid_raw in container_loot.keys():
			var iid := str(iid_raw)
			var q := int(container_loot[iid])
			if q <= 0:
				continue
			var uw := float(ItemDB.get_item(iid).get("weight", 0.5))
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 6)
			loot_left_box.add_child(row)

			row.add_child(IconDB.make_icon_rect(iid, 28.0))

			var ilbl := Label.new()
			ilbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			ilbl.text = "%s x%d (%.1fkg)" % [ItemDB.get_localized_name(iid), q, uw]
			ilbl.add_theme_font_size_override("font_size", 12)
			ilbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_PRIMARY)
			row.add_child(ilbl)

			var take_b := _make_hud_btn("+1", Vector2(46, 28), UITheme.COLOR_BORDER_ACTIVE)
			take_b.disabled = (uw > free_kg + 0.005)
			take_b.pressed.connect(func() -> void:
				loot_take_requested.emit(_active_loot_prop_id, iid, 1)
			)
			row.add_child(take_b)

	# Right Column Header + Carried Loot + Packed Gear
	var r_hdr := Label.new()
	r_hdr.text = tr("SCAV_OVERLAY_BACKPACK_HDR")
	r_hdr.add_theme_font_size_override("font_size", 12)
	r_hdr.add_theme_color_override("font_color", UITheme.COLOR_TEXT_PRIMARY)
	loot_right_box.add_child(r_hdr)

	var any_pack := false
	for lid_raw in carried_loot.keys():
		var lid := str(lid_raw)
		var q2 := int(carried_loot[lid])
		if q2 <= 0:
			continue
		any_pack = true
		var uw2 := float(ItemDB.get_item(lid).get("weight", 0.5))
		var row2 := HBoxContainer.new()
		row2.add_theme_constant_override("separation", 6)
		loot_right_box.add_child(row2)

		row2.add_child(IconDB.make_icon_rect(lid, 28.0))

		var rlbl := Label.new()
		rlbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rlbl.text = "%s x%d (%.1fkg)" % [ItemDB.get_localized_name(lid), q2, uw2 * float(q2)]
		rlbl.add_theme_font_size_override("font_size", 12)
		rlbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_PRIMARY)
		row2.add_child(rlbl)

		var drop_b := _make_hud_btn("-1", Vector2(46, 28), UITheme.COLOR_BORDER_ASH)
		drop_b.pressed.connect(func() -> void:
			loot_drop_requested.emit(_active_loot_prop_id, lid, 1)
		)
		row2.add_child(drop_b)

	if not packed_gear.is_empty():
		var g_hdr := Label.new()
		g_hdr.text = tr("SCAV_OVERLAY_GEAR_HDR")
		g_hdr.add_theme_font_size_override("font_size", 11)
		g_hdr.add_theme_color_override("font_color", UITheme.COLOR_TEXT_MUTED)
		loot_right_box.add_child(g_hdr)
		for gid_raw in packed_gear.keys():
			var gid := str(gid_raw)
			var gq := int(packed_gear[gid])
			if gq <= 0:
				continue
			any_pack = true
			var guw := float(ItemDB.get_item(gid).get("weight", 0.5))
			var grow := HBoxContainer.new()
			grow.add_theme_constant_override("separation", 6)
			loot_right_box.add_child(grow)
			grow.add_child(IconDB.make_icon_rect(gid, 22.0))
			var glbl := Label.new()
			glbl.text = "%s x%d (%.1fkg)" % [ItemDB.get_localized_name(gid), gq, guw * float(gq)]
			glbl.add_theme_font_size_override("font_size", 11)
			glbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_SECONDARY)
			grow.add_child(glbl)

	if not any_pack:
		var emp2 := Label.new()
		emp2.text = tr("SCAV_OVERLAY_EMPTY")
		emp2.add_theme_font_size_override("font_size", 11)
		emp2.add_theme_color_override("font_color", Color(0.62, 0.64, 0.66))
		loot_right_box.add_child(emp2)


func close_loot_overlay() -> void:
	_active_loot_prop_id = ""
	if loot_overlay != null:
		loot_overlay.visible = false


func show_toast(msg: String, duration: float = 3.2) -> void:
	if toast_panel == null or msg == "":
		return
	toast_lbl.text = msg
	toast_panel.visible = true
	_toast_timer = duration


func trigger_damage_blood_flash(duration: float = 0.22) -> void:
	_blood_flash_duration = maxf(0.05, duration)
	_blood_flash_timer = _blood_flash_duration
	if damage_blood_vignette != null:
		damage_blood_vignette.modulate = Color(1.0, 1.0, 1.0, 1.0)
		damage_blood_vignette.visible = true


func is_damage_blood_flash_active() -> bool:
	return _blood_flash_timer > 0.0 and damage_blood_vignette != null and damage_blood_vignette.visible


func step_toast(delta: float) -> void:
	if _low_hp_pulse_active:
		_hud_pulse_clock += delta * 6.2
		var p := 0.5 + 0.5 * sin(_hud_pulse_clock)
		var pulse_col := UITheme.COLOR_CRIMSON.lerp(Color(1.0, 0.34, 0.28, 1.0), p)
		if _hp_bar_fill_style != null:
			_hp_bar_fill_style.bg_color = pulse_col
		if _overhead_hp_fill_style != null:
			_overhead_hp_fill_style.bg_color = pulse_col
	if _blood_flash_timer > 0.0:
		_blood_flash_timer = maxf(0.0, _blood_flash_timer - delta)
		if damage_blood_vignette != null:
			var a := clampf(_blood_flash_timer / maxf(0.01, _blood_flash_duration), 0.0, 1.0)
			damage_blood_vignette.modulate = Color(1.0, 1.0, 1.0, a)
			if _blood_flash_timer <= 0.0:
				damage_blood_vignette.visible = false
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0 and toast_panel != null:
			toast_panel.visible = false

