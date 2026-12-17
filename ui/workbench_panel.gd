extends Control

# V0.8.7 Stark Monochrome "This War of Mine" Mechanical Workbench & Train Repair UI (`ui/workbench_panel.gd`).
# - Top category tabs: [Dụng cụ & Vũ khí], [Sửa chữa Tàu], [Vật tư sinh tồn], [Nâng cấp Trạm]
# - Left (VẬT PHẨM CHẾ TẠO): 2-column grid of tactile monochrome cards with real ItemIconDB icons, role/weight subtitle,
#   and [SẴN SÀNG CHẾ TẠO] / [Đủ nguyên liệu] / [Thiếu nguyên liệu] status.
# - Right (CHI TIẾT VẬT PHẨM): Dark monochrome drafting-grid header displaying large item icon, bold title, stats,
#   active survivor mechanic perk badge (e.g. Tomasz Thợ máy lão luyện: -30% thời gian), visual ingredient tiles with
#   icons & have/need counts, craft time, and stark off-white `CHẾ TẠO NGAY` CTA button.

signal closed
signal blueprint_crafted(blueprint_id: String, report: Dictionary)
signal open_station_build_requested

const ItemDB := preload("res://data/item_database.gd")
const IconDB := preload("res://data/item_icon_db.gd")
const UITheme := preload("res://ui/ui_theme.gd")

const TAB_KEYS := ["tools_weapons", "train_repairs", "survival_supplies", "station_upgrades"]

const BLUEPRINTS: Array[Dictionary] = [
	# 1. Dụng cụ & Vũ khí
	{
		"id": "bp_crowbar",
		"tab": "tools_weapons",
		"icon_id": "crowbar",
		"output_item": "crowbar",
		"output_qty": 1,
		"minutes": 40,
		"title_vi": "Xà beng thép nặng",
		"title_en": "Heavy Steel Crowbar",
		"sub_vi": "Vũ khí cận chiến & Cạy khóa • 1.5 kg",
		"sub_en": "Melee & Pry Tool • 1.5 kg",
		"stats_vi": "Sát thương: 36  •  Hiệu suất cạy: Cao  •  Khối lượng: 1.5 kg",
		"stats_en": "Damage: 36  •  Pry Efficiency: High  •  Weight: 1.5 kg",
		"inputs": {"scrap_materials": 3, "mechanical_parts": 1},
	},
	{
		"id": "bp_lockpick",
		"tab": "tools_weapons",
		"icon_id": "lockpick_set",
		"output_item": "lockpick",
		"output_qty": 2,
		"minutes": 25,
		"title_vi": "Bộ móc khóa (x2)",
		"title_en": "Lockpick Set (x2)",
		"sub_vi": "Mở khóa êm không gây tiếng động • 0.2 kg",
		"sub_en": "Silent Lock Entry • 0.2 kg",
		"stats_vi": "Độ ồn mở khóa: 0m (Êm tuyệt đối)  •  Khối lượng: 0.2 kg",
		"stats_en": "Unlock Noise: 0m (Silent)  •  Weight: 0.2 kg",
		"inputs": {"scrap_materials": 2, "mechanical_parts": 1},
	},
	{
		"id": "bp_flashlight",
		"tab": "tools_weapons",
		"icon_id": "flashlight",
		"output_item": "flashlight",
		"output_qty": 1,
		"minutes": 30,
		"title_vi": "Đèn pin chiến thuật",
		"title_en": "Tactical Flashlight",
		"sub_vi": "Chiếu sáng chóp nón ban đêm • 0.4 kg",
		"sub_en": "Night Volumetric Torch • 0.4 kg",
		"stats_vi": "Tầm rọi đêm: 9.6m  •  Khối lượng: 0.4 kg",
		"stats_en": "Night Beam: 9.6m  •  Weight: 0.4 kg",
		"inputs": {"scrap_materials": 1, "electrical_components": 1},
	},
	{
		"id": "bp_tool_kit",
		"tab": "tools_weapons",
		"icon_id": "tool_kit",
		"output_item": "mechanical_tools",
		"output_qty": 1,
		"minutes": 45,
		"title_vi": "Bộ dụng cụ cơ khí",
		"title_en": "Mechanical Tool Kit",
		"sub_vi": "Tăng thu hồi phụ tùng & Cạy tủ • 1.6 kg",
		"sub_en": "Salvage & Repair Kit • 1.6 kg",
		"stats_vi": "Thu hồi phụ tùng: +25%  •  Khối lượng: 1.6 kg",
		"stats_en": "Salvage Yield: +25%  •  Weight: 1.6 kg",
		"inputs": {"scrap_materials": 3, "mechanical_parts": 2},
	},
	{
		"id": "bp_ammo_9mm",
		"tab": "tools_weapons",
		"icon_id": "ammo_9mm",
		"output_item": "ammo_9mm",
		"output_qty": 4,
		"minutes": 25,
		"title_vi": "Chế tạo Đạn 9mm (x4)",
		"title_en": "Craft 9mm Rounds (x4)",
		"sub_vi": "[Đạn dược] Đạn cho Súng ngắn 9mm • 0.08 kg/viên",
		"sub_en": "[Ammunition] For 9mm Pistol • 0.08 kg/rnd",
		"stats_vi": "Sản lượng: +4 viên Đạn 9mm  •  Dùng cho Súng ngắn 9mm (DMG 48)",
		"stats_en": "Output: +4 9mm Rounds  •  Used by 9mm Service Pistol (DMG 48)",
		"inputs": {"gunpowder_casings": 1, "scrap_materials": 1},
	},
	{
		"id": "bp_ammo_rifle",
		"tab": "tools_weapons",
		"icon_id": "ammo_rifle",
		"output_item": "ammo_rifle",
		"output_qty": 3,
		"minutes": 30,
		"title_vi": "Chế tạo Đạn súng trường (x3)",
		"title_en": "Craft Rifle Cartridges (x3)",
		"sub_vi": "[Đạn dược] Đạn cỡ lớn cho Súng trường • 0.12 kg/viên",
		"sub_en": "[Ammunition] For Bolt-Action Rifle • 0.12 kg/rnd",
		"stats_vi": "Sản lượng: +3 viên Đạn súng trường  •  Dùng cho Súng trường (DMG 78)",
		"stats_en": "Output: +3 Rifle Cartridges  •  Used by Bolt-Action Rifle (DMG 78)",
		"inputs": {"gunpowder_casings": 2, "scrap_materials": 1},
	},
	# 2. Sửa chữa Tàu
	{
		"id": "bp_craft_parts",
		"tab": "train_repairs",
		"icon_id": "mechanical_parts",
		"output_item": "mechanical_parts",
		"output_qty": 2,
		"minutes": 30,
		"title_vi": "Phụ tùng cơ khí (x2)",
		"title_en": "Mechanical Parts (x2)",
		"sub_vi": "Vòng bi, gioăng & van đầu máy • 0.8 kg",
		"sub_en": "Engine Bearings & Valves • 0.8 kg",
		"stats_vi": "Sản lượng: +2 Phụ tùng (+1 nếu có Thợ máy)  •  0.8 kg",
		"stats_en": "Output: +2 Parts (+1 with Mechanic perk)  •  0.8 kg",
		"inputs": {"scrap_materials": 2},
	},
	{
		"id": "bp_overhaul_engine",
		"tab": "train_repairs",
		"icon_id": "railway_wrench",
		"special_action": "repair_engine",
		"output_qty": 1,
		"minutes": 45,
		"title_vi": "Đại tu Động cơ Diesel",
		"title_en": "Diesel Engine Overhaul",
		"sub_vi": "Phục hồi +22% độ bền đầu máy kéo",
		"sub_en": "Restores +22% Locomotive Engine Health",
		"stats_vi": "Độ bền động cơ: +22% (Yêu cầu >= 40% để rời thành phố)",
		"stats_en": "Engine Condition: +22% (>= 40% required to depart city)",
		"inputs": {"mechanical_parts": 2, "scrap_materials": 1},
	},
	{
		"id": "bp_stabilize_grid",
		"tab": "train_repairs",
		"icon_id": "electronics",
		"special_action": "repair_electrical",
		"output_qty": 1,
		"minutes": 35,
		"title_vi": "Ổn định Lưới điện Tàu",
		"title_en": "Stabilize Train Power Grid",
		"sub_vi": "Phục hồi +25% hệ thống điện & chống quá tải",
		"sub_en": "Restores +25% Electrical Grid Health",
		"stats_vi": "Độ ổn định điện: +25%  •  Giảm nguy cơ sập nguồn sưởi",
		"stats_en": "Electrical Health: +25%  •  Prevents heater brownouts",
		"inputs": {"electrical_components": 1, "scrap_materials": 1},
	},
	# 3. Vật tư sinh tồn
	{
		"id": "bp_bandage",
		"tab": "survival_supplies",
		"icon_id": "bandage",
		"output_item": "bandage",
		"output_qty": 2,
		"minutes": 20,
		"title_vi": "Băng gạc sạch (x2)",
		"title_en": "Clean Bandages (x2)",
		"sub_vi": "Cầm máu & Băng vết thương • 0.15 kg",
		"sub_en": "Sterile Wound Dressing • 0.15 kg",
		"stats_vi": "Hiệu quả: +18 Máu, -10% Nhiễm trùng  •  0.15 kg",
		"stats_en": "Effect: +18 HP, -10% Infection  •  0.15 kg",
		"inputs": {"scrap_materials": 1, "clean_water_bottle": 1},
	},
	{
		"id": "bp_firewood",
		"tab": "survival_supplies",
		"icon_id": "firewood_fuel",
		"output_item": "firewood_fuel",
		"output_qty": 3,
		"minutes": 15,
		"title_vi": "Củi & Nhiên liệu đốt (x3)",
		"title_en": "Stove Firewood Fuel (x3)",
		"sub_vi": "Nhiên liệu cho bếp nấu ăn & đun nước • 0.5 kg",
		"sub_en": "Galley Stove Cooking Fuel • 0.5 kg",
		"stats_vi": "Sản lượng: +3 Nhiên liệu đốt  •  0.5 kg",
		"stats_en": "Output: +3 Stove Fuel  •  0.5 kg",
		"inputs": {"scrap_materials": 1},
	},
	{
		"id": "bp_tactical_vest",
		"tab": "survival_supplies",
		"icon_id": "tactical_vest",
		"output_item": "tactical_vest",
		"output_qty": 1,
		"minutes": 50,
		"title_vi": "Áo giáp tự chế gia cố",
		"title_en": "Reinforced Protective Vest",
		"sub_vi": "Giảm sát thương xác sống & Trao đổi giá cao • 1.8 kg",
		"sub_en": "Bite Protection & High Barter • 1.8 kg",
		"stats_vi": "Phòng vệ & Giá trị trao đổi: 28  •  Khối lượng: 1.8 kg",
		"stats_en": "Protection & Barter Value: 28  •  Weight: 1.8 kg",
		"inputs": {"scrap_materials": 4, "mechanical_parts": 2},
	},
	{
		"id": "bp_empty_jug",
		"tab": "survival_supplies",
		"icon_id": "empty_jug",
		"output_item": "empty_jerrycan",
		"output_qty": 1,
		"minutes": 25,
		"title_vi": "Can nhựa rỗng (50L)",
		"title_en": "Empty Fuel Jug (50L)",
		"sub_vi": "Mang đi hút dầu Diesel tại Trạm xăng • 0.8 kg",
		"sub_en": "Siphon Diesel at Gas Stations • 0.8 kg",
		"stats_vi": "Dung tích hút dầu: 50L Diesel  •  Khối lượng: 0.8 kg",
		"stats_en": "Siphon Capacity: 50L Diesel  •  Weight: 0.8 kg",
		"inputs": {"scrap_materials": 2},
	},
	# 4. Nâng cấp Trạm
	{
		"id": "bp_radio_parts",
		"tab": "station_upgrades",
		"icon_id": "radio_parts",
		"output_item": "radio_parts",
		"output_qty": 1,
		"minutes": 35,
		"title_vi": "Phụ tùng Radio sóng ngắn",
		"title_en": "Shortwave Radio Module",
		"sub_vi": "Bóng đèn chân không & Cuộn cảm đồng • 0.4 kg",
		"sub_en": "Vacuum Tubes & Copper Coil • 0.4 kg",
		"stats_vi": "Dùng nâng cấp trạm vô tuyến & trao đổi (Giá trị: 18)",
		"stats_en": "Transceiver upgrade & high-value trade component",
		"inputs": {"electrical_components": 1, "scrap_materials": 1},
	},
	{
		"id": "bp_storage_rack",
		"tab": "station_upgrades",
		"icon_id": "field_backpack",
		"special_action": "expand_storage",
		"output_qty": 1,
		"minutes": 50,
		"title_vi": "Giá Kệ Kho Toa Tàu (+15 Ô)",
		"title_en": "Reinforced Storage Rack (+15 Cap)",
		"sub_vi": "Tăng vĩnh viễn +15 sức chứa Kho chung trên tàu",
		"sub_en": "Permanently adds +15 Shared Train Storage capacity",
		"stats_vi": "Sức chứa Kho tàu: +15 đơn vị vật tư vĩnh viễn",
		"stats_en": "Shared Train Storage: +15 permanent capacity",
		"inputs": {"scrap_materials": 3, "construction_materials": 1},
	},
	{
		"id": "bp_barricade_seal",
		"tab": "station_upgrades",
		"icon_id": "railway_wrench",
		"special_action": "reinforce_hull",
		"output_qty": 1,
		"minutes": 40,
		"title_vi": "Gia cố Chốt Cửa Chắn Toa",
		"title_en": "Reinforce Carriage Bulkheads",
		"sub_vi": "Giảm ngay -18% Mức Đe dọa xác sống quanh tàu",
		"sub_en": "Reduces station Zombie Threat around train by -18%",
		"stats_vi": "An ninh đoàn tàu: -18% Đe dọa đột nhập ban đêm",
		"stats_en": "Perimeter Security: -18% Night Breach Threat",
		"inputs": {"scrap_materials": 2, "mechanical_parts": 1},
	},
]


class DraftingHeaderGrid extends PanelContainer:
	func _draw() -> void:
		var sz := size
		draw_rect(Rect2(Vector2.ZERO, sz), Color(0.038, 0.038, 0.038, 1.0), true)
		var step := 18.0
		var x := step
		while x < sz.x:
			draw_line(Vector2(x, 0), Vector2(x, sz.y), Color(0.12, 0.12, 0.12, 0.80), 1.0)
			x += step
		var y := step
		while y < sz.y:
			draw_line(Vector2(0, y), Vector2(sz.x, y), Color(0.12, 0.12, 0.12, 0.80), 1.0)
			y += step
		draw_rect(Rect2(Vector2.ZERO, sz), Color(0.24, 0.24, 0.24, 1.0), false, 1.0)


var inventory_system: Node
var active_survivor: Node
var locomotive_system: Node
var coordinator_ref: Node
var day_night: Node
var journal_system: Node
var ambient_audio: Node
var train_stations_manager: Node
var _open_build_stations_btn: Button

var active_tab: String = "tools_weapons"
var selected_bp_id: String = "bp_crowbar"
var last_craft_feedback: String = ""

var _title_lbl: Label
var _close_btn: Button
var _tab_btns: Dictionary = {}
var _left_hdr_lbl: Label
var _bp_grid: GridContainer

var _right_hdr_lbl: Label
var _detail_icon: TextureRect
var _detail_title_lbl: Label
var _detail_stats_lbl: Label
var _perk_badge_lbl: Label
var _ingredients_flow: HFlowContainer
var _craft_time_lbl: Label
var _feedback_lbl: Label
var _craft_cta_btn: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build_ui()


func open_workbench(
	inv_sys: Node,
	surv_ref: Node = null,
	loco_ref: Node = null,
	coord_ref: Node = null,
	day_night_ref: Node = null,
	journal_ref: Node = null,
	audio_ref: Node = null,
	stations_mgr_ref: Node = null
) -> void:
	inventory_system = inv_sys
	active_survivor = surv_ref
	locomotive_system = loco_ref
	coordinator_ref = coord_ref
	day_night = day_night_ref
	journal_system = journal_ref
	ambient_audio = audio_ref
	train_stations_manager = stations_mgr_ref
	last_craft_feedback = ""
	_ensure_tab_selection()
	refresh_ui()
	visible = true


func close_panel() -> void:
	visible = false
	closed.emit()


func set_active_tab(tab_id: String) -> void:
	if not TAB_KEYS.has(tab_id):
		tab_id = "tools_weapons"
	active_tab = tab_id
	last_craft_feedback = ""
	_ensure_tab_selection()
	refresh_ui()


func select_blueprint(bp_id: String) -> void:
	selected_bp_id = bp_id
	last_craft_feedback = ""
	refresh_ui()


func _ensure_tab_selection() -> void:
	for bp in BLUEPRINTS:
		if str(bp["id"]) == selected_bp_id and str(bp["tab"]) == active_tab:
			return
	for bp in BLUEPRINTS:
		if str(bp["tab"]) == active_tab:
			selected_bp_id = str(bp["id"])
			return


func _get_bp(bp_id: String) -> Dictionary:
	for bp in BLUEPRINTS:
		if str(bp["id"]) == bp_id:
			return bp
	return BLUEPRINTS[0]


func _can_craft_bp(bp: Dictionary) -> bool:
	if inventory_system == null:
		return false
	var inputs: Dictionary = bp.get("inputs", {})
	for iid in inputs.keys():
		if int(inventory_system.get_total_qty(str(iid))) < int(inputs[iid]):
			return false
	return true


func _get_mechanic_time_mult() -> float:
	var m: float = 1.0
	var prof: Resource = active_survivor.profile if (active_survivor != null and "profile" in active_survivor) else null
	if prof != null and (int(prof.skill_mechanics) >= 75 or float(prof.salvage_efficiency_bonus) >= 0.25):
		m *= 0.70
	if train_stations_manager != null and train_stations_manager.has_method("get_craft_time_multiplier"):
		m *= float(train_stations_manager.get_craft_time_multiplier())
	return m


func craft_blueprint_by_id(bp_id: String) -> Dictionary:
	selected_bp_id = bp_id
	var bp := _get_bp(bp_id)
	if str(bp.get("tab", "")) != "":
		active_tab = str(bp["tab"])
	return craft_selected_now()


func craft_selected_now() -> Dictionary:
	var is_vi := TranslationServer.get_locale().begins_with("vi")
	if active_survivor != null and active_survivor.has_method("can_perform_complex_tasks") and not bool(active_survivor.can_perform_complex_tasks()):
		last_craft_feedback = "⚠ Thành viên đang Điên loạn — Từ chối gia công phức tạp! Cần ngủ nghỉ ngay!" if is_vi else "⚠ Survivor is in Madness breakdown — refuses complex crafting! Must sleep!"
		refresh_ui()
		return {"ok": false, "reason": "madness"}
	var bp := _get_bp(selected_bp_id)
	if not _can_craft_bp(bp):
		return {"ok": false}
	var inputs: Dictionary = bp.get("inputs", {})
	for iid in inputs.keys():
		inventory_system.consume_any(str(iid), int(inputs[iid]))

	var prof: Resource = active_survivor.profile if (active_survivor != null and "profile" in active_survivor) else null
	var mins := maxi(10, int(round(float(bp["minutes"]) * _get_mechanic_time_mult())))
	var spec := str(bp.get("special_action", ""))
	var out_item := str(bp.get("output_item", ""))
	var out_qty := int(bp.get("output_qty", 1))

	if spec == "repair_engine":
		if locomotive_system != null:
			locomotive_system.engine_condition = clampf(float(locomotive_system.engine_condition) + 22.0, 0.0, 100.0)
		last_craft_feedback = "✓ Đã đại tu Động cơ Diesel (+22% độ bền)." if is_vi else "✓ Overhauled Diesel Engine (+22% condition)."
	elif spec == "repair_electrical":
		if locomotive_system != null:
			locomotive_system.electrical_health = clampf(float(locomotive_system.electrical_health) + 25.0, 0.0, 100.0)
		if coordinator_ref != null and coordinator_ref.get("train_events") != null and bool(coordinator_ref.train_events.fault_active):
			coordinator_ref.train_events.repair_electrical_fault(active_survivor)
		last_craft_feedback = "✓ Đã ổn định Lưới điện tàu (+25% độ bền)." if is_vi else "✓ Stabilized Train Power Grid (+25% health)."
	elif spec == "expand_storage":
		inventory_system.set_bonus_storage_capacity(int(inventory_system.bonus_storage_capacity) + 15)
		last_craft_feedback = "✓ Đã lắp Giá kệ kho (+15 sức chứa Kho tàu)." if is_vi else "✓ Installed Storage Rack (+15 Train Storage capacity)."
	elif spec == "reinforce_hull":
		if coordinator_ref != null and coordinator_ref.get("threat_manager") != null:
			coordinator_ref.threat_manager.add_threat(-18.0)
		if coordinator_ref != null and coordinator_ref.get("train_raid_system") != null:
			coordinator_ref.train_raid_system.add_hull_reinforcement(1)
		last_craft_feedback = "✓ Đã gia cố chốt cửa toa (-18% Đe dọa)." if is_vi else "✓ Reinforced carriage bulkheads (-18% Threat)."
	else:
		if out_item == "mechanical_parts" and prof != null and float(prof.salvage_efficiency_bonus) >= 0.25:
			out_qty += 1
		inventory_system.add_train_item(out_item, out_qty)
		last_craft_feedback = ("✓ Đã chế tạo +%d %s (%d phút)." % [out_qty, ItemDB.get_localized_name(out_item), mins]) if is_vi else ("✓ Crafted +%d %s (%d min)." % [out_qty, ItemDB.get_localized_name(out_item), mins])

	if day_night != null and "current_hour" in day_night:
		day_night.current_hour += float(mins) / 60.0
		while day_night.current_hour >= 24.0:
			day_night.current_hour -= 24.0
			day_night.current_day += 1
	if journal_system != null and day_night != null and journal_system.has_method("record_event"):
		journal_system.record_event(int(day_night.current_day), str(day_night.get_formatted_clock()), last_craft_feedback)
	if ambient_audio != null:
		if ambient_audio.has_method("play_sfx"):
			ambient_audio.play_sfx("repair")
		elif ambient_audio.has_method("play_ui_sfx"):
			ambient_audio.play_ui_sfx("confirm")

	refresh_ui()
	var rep := {"ok": true, "blueprint_id": selected_bp_id, "output_item": out_item, "output_qty": out_qty, "special_action": spec, "minutes": mins}
	blueprint_crafted.emit(selected_bp_id, rep)
	return rep


func refresh_ui() -> void:
	if _bp_grid == null:
		return
	var is_vi := TranslationServer.get_locale().begins_with("vi")
	_title_lbl.text = "BÀN SỬA CHỮA & CHẾ TẠO CƠ KHÍ" if is_vi else "MECHANICAL WORKBENCH & FABRICATION"
	_left_hdr_lbl.text = "VẬT PHẨM CHẾ TẠO" if is_vi else "FABRICATION BLUEPRINTS"
	_right_hdr_lbl.text = "CHI TIẾT VẬT PHẨM" if is_vi else "BLUEPRINT SPECIFICATION"

	var tab_titles := {
		"tools_weapons": "Dụng cụ & Vũ khí" if is_vi else "Tools & Weapons",
		"train_repairs": "Sửa chữa Tàu" if is_vi else "Train Repairs",
		"survival_supplies": "Vật tư sinh tồn" if is_vi else "Survival Supplies",
		"station_upgrades": "Nâng cấp Trạm" if is_vi else "Station Upgrades",
	}
	for tk in TAB_KEYS:
		var tb: Button = _tab_btns.get(tk)
		if tb != null:
			tb.text = str(tab_titles[tk])
			UITheme.style_secondary_button(tb, UITheme.FONT_SMALL, tk == active_tab, 12, 6)

	for c in _bp_grid.get_children():
		_bp_grid.remove_child(c)
		c.queue_free()

	for bp in BLUEPRINTS:
		if str(bp["tab"]) != active_tab:
			continue
		var bid := str(bp["id"])
		var is_sel := (bid == selected_bp_id)
		var ready_ok := _can_craft_bp(bp)

		var card := PanelContainer.new()
		card.name = "WorkbenchCard_%s" % bid
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.custom_minimum_size = Vector2(180, 112)
		card.add_theme_stylebox_override("panel", UITheme.make_slot_card_style(is_sel, false, 10, 8, 2))
		_bp_grid.add_child(card)

		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 5)
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(vb)

		var top_r := HBoxContainer.new()
		top_r.add_theme_constant_override("separation", 8)
		top_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(top_r)

		top_r.add_child(IconDB.make_icon_rect(str(bp["icon_id"]), 52.0))

		var title_v := VBoxContainer.new()
		title_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title_v.add_theme_constant_override("separation", 2)
		title_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_r.add_child(title_v)

		var tl := Label.new()
		tl.text = str(bp["title_vi" if is_vi else "title_en"])
		tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tl.add_theme_font_size_override("font_size", UITheme.FONT_LABEL)
		tl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_PRIMARY)
		title_v.add_child(tl)

		var sl := Label.new()
		sl.text = str(bp["sub_vi" if is_vi else "sub_en"])
		sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sl.add_theme_font_size_override("font_size", 11)
		sl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_MUTED)
		title_v.add_child(sl)

		var st_lbl := Label.new()
		if ready_ok:
			st_lbl.text = ("[SẴN SÀNG CHẾ TẠO]" if is_sel else "[Đủ nguyên liệu]") if is_vi else ("[READY TO CRAFT]" if is_sel else "[Materials Ready]")
			st_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_PRIMARY)
		else:
			st_lbl.text = "[Thiếu nguyên liệu]" if is_vi else "[Insufficient Materials]"
			st_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_MUTED)
		st_lbl.add_theme_font_size_override("font_size", 11)
		vb.add_child(st_lbl)

		var hit := Button.new()
		hit.flat = true
		hit.focus_mode = Control.FOCUS_NONE
		hit.pressed.connect(func() -> void: select_blueprint(bid))
		card.add_child(hit)

	# Right Drafting Detail Pane
	var sel_bp := _get_bp(selected_bp_id)
	var can_make := _can_craft_bp(sel_bp)
	_detail_icon.texture = IconDB.get_icon(str(sel_bp["icon_id"]))
	_detail_title_lbl.text = str(sel_bp["title_vi" if is_vi else "title_en"])
	_detail_stats_lbl.text = str(sel_bp["stats_vi" if is_vi else "stats_en"])

	var prof: Resource = active_survivor.profile if (active_survivor != null and "profile" in active_survivor) else null
	var mult := _get_mechanic_time_mult()
	if prof != null and mult < 0.99:
		_perk_badge_lbl.text = ("⚙ %s — Thợ máy lão luyện: -30%% thời gian gia công" % str(prof.short_name)) if is_vi else ("⚙ %s — Veteran Mechanic: -30%% fabrication time" % str(prof.short_name))
	elif prof != null:
		_perk_badge_lbl.text = ("⚙ Người chế tạo: %s (Cơ khí %d/100)" % [str(prof.short_name), int(prof.skill_mechanics)]) if is_vi else ("⚙ Operator: %s (Mechanics %d/100)" % [str(prof.short_name), int(prof.skill_mechanics)])
	else:
		_perk_badge_lbl.text = "⚙ Bàn nguội cơ khí Toa 1" if is_vi else "⚙ Car 1 Mechanical Workbench"

	for c in _ingredients_flow.get_children():
		_ingredients_flow.remove_child(c)
		c.queue_free()

	var inputs: Dictionary = sel_bp.get("inputs", {})
	for iid_v in inputs.keys():
		var iid := str(iid_v)
		var need := int(inputs[iid_v])
		var have := int(inventory_system.get_total_qty(iid)) if inventory_system != null else 0
		var tile := PanelContainer.new()
		tile.add_theme_stylebox_override("panel", UITheme.make_slot_card_style(have >= need, have < need, 10, 7, 2))
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 8)
		tile.add_child(hb)
		hb.add_child(IconDB.make_icon_rect(iid, 36.0))
		var tv := VBoxContainer.new()
		hb.add_child(tv)
		var nl := Label.new()
		nl.text = ItemDB.get_localized_name(iid)
		nl.add_theme_font_size_override("font_size", 12)
		nl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_PRIMARY if have >= need else UITheme.COLOR_TEXT_MUTED)
		tv.add_child(nl)
		var cl := Label.new()
		cl.text = "%d / %d" % [have, need]
		cl.add_theme_font_size_override("font_size", 13)
		cl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_PRIMARY if have >= need else UITheme.COLOR_TEXT_MUTED)
		tv.add_child(cl)
		_ingredients_flow.add_child(tile)

	var adj_mins := maxi(10, int(round(float(sel_bp["minutes"]) * mult)))
	_craft_time_lbl.text = ("Thời gian chế tạo: %d phút" % adj_mins) if is_vi else ("Fabrication time: %d min" % adj_mins)
	_feedback_lbl.text = last_craft_feedback
	_feedback_lbl.visible = (last_craft_feedback != "")

	_craft_cta_btn.text = "CHẾ TẠO NGAY" if is_vi else "CRAFT NOW"
	_craft_cta_btn.disabled = not can_make


func _build_ui() -> void:
	UITheme.make_modal_backdrop(self)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 26)
	margin.add_theme_constant_override("margin_right", 26)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 18)
	add_child(margin)

	var panel := PanelContainer.new()
	panel.name = "MonochromeWorkbenchModal"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", UITheme.make_monochrome_panel(18, 14, 2))
	margin.add_child(panel)

	UITheme.attach_graphite_grain_overlay(panel)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 10)
	panel.add_child(root_v)

	# Top Bar: Title + 4 Category Tabs + Close X
	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 8)
	root_v.add_child(top_bar)

	_title_lbl = Label.new()
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_lbl.add_theme_font_size_override("font_size", UITheme.FONT_TITLE)
	_title_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_PRIMARY)
	top_bar.add_child(_title_lbl)

	var tabs_h := HBoxContainer.new()
	tabs_h.add_theme_constant_override("separation", 6)
	top_bar.add_child(tabs_h)
	for tk in TAB_KEYS:
		var t_id := str(tk)
		var tb := Button.new()
		tb.name = "WorkbenchTab_%s" % t_id
		tb.custom_minimum_size = Vector2(118, 34)
		UITheme.style_secondary_button(tb, UITheme.FONT_SMALL, t_id == active_tab, 10, 5)
		tb.pressed.connect(func() -> void: set_active_tab(t_id))
		tabs_h.add_child(tb)
		_tab_btns[t_id] = tb

	_open_build_stations_btn = Button.new()
	_open_build_stations_btn.name = "WorkbenchOpenStationBuildButton"
	_open_build_stations_btn.text = "[XÂY TRẠM LỚN ▶]"
	_open_build_stations_btn.custom_minimum_size = Vector2(142, 34)
	UITheme.style_primary_cta(_open_build_stations_btn, UITheme.FONT_SMALL, 10, 5)
	_open_build_stations_btn.pressed.connect(func() -> void:
		close_panel()
		open_station_build_requested.emit()
	)
	top_bar.add_child(_open_build_stations_btn)

	_close_btn = Button.new()
	_close_btn.text = "✕"
	_close_btn.custom_minimum_size = Vector2(40, 34)
	UITheme.style_secondary_button(_close_btn, UITheme.FONT_BODY, false, 10, 4)
	_close_btn.pressed.connect(close_panel)
	top_bar.add_child(_close_btn)

	var sep := ColorRect.new()
	sep.custom_minimum_size = Vector2(0, 1)
	sep.color = UITheme.COLOR_BORDER_ASH
	root_v.add_child(sep)

	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 14)
	root_v.add_child(cols)

	# Left: 2-Column Blueprint Card Grid
	var left_panel := PanelContainer.new()
	left_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_panel.size_flags_stretch_ratio = 1.12
	left_panel.add_theme_stylebox_override("panel", UITheme.make_monochrome_panel(12, 10, 2, UITheme.COLOR_BORDER_ASH, Color(0.045, 0.045, 0.045, 0.96)))
	cols.add_child(left_panel)

	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 8)
	left_panel.add_child(lv)

	_left_hdr_lbl = Label.new()
	_left_hdr_lbl.add_theme_font_size_override("font_size", UITheme.FONT_LABEL)
	_left_hdr_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_MUTED)
	lv.add_child(_left_hdr_lbl)

	var l_scroll := ScrollContainer.new()
	l_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	l_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	lv.add_child(l_scroll)

	_bp_grid = GridContainer.new()
	_bp_grid.name = "WorkbenchBlueprintsGrid"
	_bp_grid.columns = 2
	_bp_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bp_grid.add_theme_constant_override("h_separation", 8)
	_bp_grid.add_theme_constant_override("v_separation", 8)
	l_scroll.add_child(_bp_grid)

	# Right: Monochrome Drafting-Grid Specification Card
	var right_panel := PanelContainer.new()
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_panel.size_flags_stretch_ratio = 0.96
	right_panel.add_theme_stylebox_override("panel", UITheme.make_monochrome_panel(16, 12, 2, UITheme.COLOR_BORDER_ASH, Color(0.052, 0.052, 0.052, 0.98)))
	cols.add_child(right_panel)

	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 10)
	right_panel.add_child(rv)

	_right_hdr_lbl = Label.new()
	_right_hdr_lbl.add_theme_font_size_override("font_size", UITheme.FONT_LABEL)
	_right_hdr_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_MUTED)
	rv.add_child(_right_hdr_lbl)

	var draft_hdr := DraftingHeaderGrid.new()
	draft_hdr.name = "MonochromeDraftingHeader"
	draft_hdr.add_theme_stylebox_override("panel", UITheme.make_monochrome_panel(12, 10, 2, UITheme.COLOR_BORDER_ASH, Color(0.0, 0.0, 0.0, 0.0)))
	rv.add_child(draft_hdr)

	var dh_row := HBoxContainer.new()
	dh_row.add_theme_constant_override("separation", 14)
	draft_hdr.add_child(dh_row)

	_detail_icon = TextureRect.new()
	_detail_icon.custom_minimum_size = Vector2(86, 86)
	_detail_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_detail_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	dh_row.add_child(_detail_icon)

	var dh_text := VBoxContainer.new()
	dh_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dh_text.alignment = BoxContainer.ALIGNMENT_CENTER
	dh_text.add_theme_constant_override("separation", 5)
	dh_row.add_child(dh_text)

	_detail_title_lbl = Label.new()
	_detail_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_title_lbl.add_theme_font_size_override("font_size", UITheme.FONT_TITLE)
	_detail_title_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_PRIMARY)
	dh_text.add_child(_detail_title_lbl)

	_detail_stats_lbl = Label.new()
	_detail_stats_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_stats_lbl.add_theme_font_size_override("font_size", UITheme.FONT_SMALL)
	_detail_stats_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_SECONDARY)
	dh_text.add_child(_detail_stats_lbl)

	var perk_pill := PanelContainer.new()
	perk_pill.add_theme_stylebox_override("panel", UITheme.make_slot_card_style(false, false, 10, 6, 2))
	rv.add_child(perk_pill)

	_perk_badge_lbl = Label.new()
	_perk_badge_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_perk_badge_lbl.add_theme_font_size_override("font_size", UITheme.FONT_SMALL)
	_perk_badge_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_PRIMARY)
	perk_pill.add_child(_perk_badge_lbl)

	_ingredients_flow = HFlowContainer.new()
	_ingredients_flow.name = "WorkbenchIngredientTiles"
	_ingredients_flow.add_theme_constant_override("h_separation", 8)
	_ingredients_flow.add_theme_constant_override("v_separation", 8)
	rv.add_child(_ingredients_flow)

	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rv.add_child(sp)

	_craft_time_lbl = Label.new()
	_craft_time_lbl.add_theme_font_size_override("font_size", UITheme.FONT_LABEL)
	_craft_time_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_MUTED)
	rv.add_child(_craft_time_lbl)

	_feedback_lbl = Label.new()
	_feedback_lbl.visible = false
	_feedback_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feedback_lbl.add_theme_font_size_override("font_size", UITheme.FONT_SMALL)
	_feedback_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_PRIMARY)
	rv.add_child(_feedback_lbl)

	_craft_cta_btn = Button.new()
	_craft_cta_btn.name = "CraftNowButton"
	_craft_cta_btn.custom_minimum_size = Vector2(0, 46)
	UITheme.style_primary_cta(_craft_cta_btn, UITheme.FONT_SUBTITLE, 16, 10)
	_craft_cta_btn.pressed.connect(craft_selected_now)
	rv.add_child(_craft_cta_btn)
