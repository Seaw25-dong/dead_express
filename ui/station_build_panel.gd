extends Control

# V0.8.8 Stark Monochrome "This War of Mine" Onboard Large Station Building & Crafting Modal (`ui/station_build_panel.gd`).
# - Modal Header: `CHẾ TẠO & LẮP ĐẶT TRẠM TRÊN TÀU`
# - 4 Top Tabs: `[Trạm lớn trên tàu]`, `[Dụng cụ & Vũ khí]`, `[Vật tư sinh tồn]`, `[Gia cố Toa]`
# - Left 50%: 2-column grid of tactile monochrome cards using the 6 sliced 160x160 station icons
#   (`res://assets/icons/stations/`) and 28 monochrome item icons, showing name, short purpose,
#   and `[Đủ nguyên liệu]` / `[Thiếu vật tư]` / `[Đã lắp đặt]`.
# - Right 50%: Pitch-black drafting-grid blueprint inspector showing large monochrome illustration,
#   exact gameplay function, onboard carriage placement slot, visual ingredient tiles with icons + `have / need`,
#   build time, and stark off-white `CHẾ TẠO & ĐẶT LÊN TÀU ▶` CTA.

signal closed
signal station_build_requested(station_type: String)
signal aux_blueprint_crafted(blueprint_id: String, report: Dictionary)

const ItemDB := preload("res://data/item_database.gd")
const IconDB := preload("res://data/item_icon_db.gd")
const UITheme := preload("res://ui/ui_theme.gd")

const TAB_IDS: Array[String] = [
	"large_stations",
	"tools_weapons",
	"survival_supplies",
	"car_reinforce",
]

const AUX_BLUEPRINTS: Array[Dictionary] = [
	# Tab 1: Dụng cụ & Vũ khí
	{
		"id": "aux_crowbar",
		"tab": "tools_weapons",
		"icon_id": "crowbar",
		"output_item": "crowbar",
		"output_qty": 1,
		"minutes": 40,
		"tier2_req": false,
		"name_vi": "Xà beng thép nặng",
		"name_en": "Heavy Steel Crowbar",
		"short_vi": "Cận chiến (36 ST) & Cạy cửa khóa",
		"short_en": "Melee (36 DMG) & Pry Locked Doors",
		"slot_vi": "Chế tạo tại Bàn cơ khí -> Kho vật tư tàu",
		"slot_en": "Crafted at Workbench -> Train Storage",
		"func_vi": "Thanh xà beng thép đúc nguyên khối. Dùng làm vũ khí cận chiến uy lực (36 sát thương) và cạy mở tủ/cửa khóa khi đi nhặt đồ.",
		"func_en": "Solid forged steel crowbar. High-impact melee weapon (36 DMG) and essential pry tool for locked doors and containers.",
		"inputs": {"scrap_materials": 3, "mechanical_parts": 1},
	},
	{
		"id": "aux_lockpick",
		"tab": "tools_weapons",
		"icon_id": "lockpick_set",
		"output_item": "lockpick",
		"output_qty": 2,
		"minutes": 25,
		"tier2_req": false,
		"name_vi": "Bộ móc khóa êm (x2)",
		"name_en": "Silent Lockpick Set (x2)",
		"short_vi": "Mở khóa 0m tiếng ồn • Siêu nhẹ 0.2 kg",
		"short_en": "0m Noise Lock Entry • 0.2 kg",
		"slot_vi": "Chế tạo tại Bàn cơ khí -> Kho vật tư tàu",
		"slot_en": "Crafted at Workbench -> Train Storage",
		"func_vi": "Mở cửa hoặc tủ khóa hoàn toàn êm ái mà không phát ra sóng âm thu hút xác sống xung quanh.",
		"func_en": "Unlocks locked doors and cabinets silently without emitting sound ripples that alert nearby infected.",
		"inputs": {"scrap_materials": 2, "mechanical_parts": 1},
	},
	{
		"id": "aux_railway_wrench",
		"tab": "tools_weapons",
		"icon_id": "railway_wrench",
		"output_item": "railway_wrench",
		"output_qty": 1,
		"minutes": 45,
		"tier2_req": true,
		"name_vi": "Cờ-lê đường sắt gia cố",
		"name_en": "Reinforced Railway Wrench",
		"short_vi": "[Cấp 2] Vũ khí cận chiến chuẩn & Sửa máy",
		"short_en": "[Tier 2] Balanced Melee & Engine Tool",
		"slot_vi": "Yêu cầu: Bàn chế tạo cơ khí (Toa 2)",
		"slot_en": "Requires: Advanced Workbench (Carriage 2)",
		"func_vi": "Cờ-lê hợp kim nặng chuyên dụng cho thợ máy đường sắt. Đánh cận chiến đầm tay và hỗ trợ sửa chữa thiết bị cơ khí.",
		"func_en": "Heavy alloy railway wrench built on the Tier-2 Workbench. Reliable melee weapon and mechanical service tool.",
		"inputs": {"scrap_materials": 4, "mechanical_parts": 2},
	},
	{
		"id": "aux_tactical_vest",
		"tab": "tools_weapons",
		"icon_id": "tactical_vest",
		"output_item": "warm_coat",
		"output_qty": 1,
		"minutes": 55,
		"tier2_req": true,
		"name_vi": "Áo giáp & Áo ấm dã chiến",
		"name_en": "Reinforced Field Coat & Vest",
		"short_vi": "[Cấp 2] Chống lạnh & Giảm sát thương cào cắn",
		"short_en": "[Tier 2] Cold Protection & Bite Mitigation",
		"slot_vi": "Yêu cầu: Bàn chế tạo cơ khí (Toa 2)",
		"slot_en": "Requires: Advanced Workbench (Carriage 2)",
		"func_vi": "Áo khoác dày lót tấm thép mỏng và vải bố nhiều lớp. Giữ nhiệt cơ thể ban đêm và giảm chấn thương khi giao chiến.",
		"func_en": "Layered canvas winter coat lined with light scrap plates. Preserves body warmth and reduces bite trauma.",
		"inputs": {"scrap_materials": 5, "mechanical_parts": 2},
	},
	{
		"id": "aux_ammo_9mm",
		"tab": "tools_weapons",
		"icon_id": "ammo_9mm",
		"output_item": "ammo_9mm",
		"output_qty": 4,
		"minutes": 25,
		"tier2_req": false,
		"name_vi": "Chế tạo Đạn 9mm (x4)",
		"name_en": "Craft 9mm Rounds (x4)",
		"short_vi": "[Đạn dược] +4 viên cho Súng ngắn 9mm (DMG 48)",
		"short_en": "[Ammunition] +4 Rounds for 9mm Pistol (DMG 48)",
		"slot_vi": "Nhồi đạn thủ công -> Kho vật tư tàu",
		"slot_en": "Hand-Loaded -> Train Storage",
		"func_vi": "Nhồi thuốc súng và dập đầu đạn đồng tạo thành 4 viên Đạn 9mm dùng cho Súng ngắn 9mm.",
		"func_en": "Hand-loads propellant and brass casings into 4 live 9mm pistol cartridges.",
		"inputs": {"gunpowder_casings": 1, "scrap_materials": 1},
	},
	{
		"id": "aux_ammo_rifle",
		"tab": "tools_weapons",
		"icon_id": "ammo_rifle",
		"output_item": "ammo_rifle",
		"output_qty": 3,
		"minutes": 30,
		"tier2_req": false,
		"name_vi": "Chế tạo Đạn súng trường (x3)",
		"name_en": "Craft Rifle Cartridges (x3)",
		"short_vi": "[Đạn dược] +3 viên cho Súng trường (DMG 78)",
		"short_en": "[Ammunition] +3 Cartridges for Rifle (DMG 78)",
		"slot_vi": "Nhồi đạn cỡ lớn -> Kho vật tư tàu",
		"slot_en": "Hand-Loaded -> Train Storage",
		"func_vi": "Nhồi thuốc súng liều cao và vỏ đồng dài tạo thành 3 viên Đạn súng trường tầm xa uy lực lớn.",
		"func_en": "Hand-loads full-charge propellant into 3 high-powered bolt-action rifle cartridges.",
		"inputs": {"gunpowder_casings": 2, "scrap_materials": 1},
	},
	# Tab 2: Vật tư sinh tồn
	{
		"id": "aux_bandage",
		"tab": "survival_supplies",
		"icon_id": "bandage",
		"output_item": "bandage",
		"output_qty": 2,
		"minutes": 20,
		"tier2_req": false,
		"name_vi": "Băng gạc sạch (x2)",
		"name_en": "Clean Bandages (x2)",
		"short_vi": "Cầm máu, băng vết thương (+25 HP)",
		"short_en": "Stops Bleeding & Bandages Wounds (+25 HP)",
		"slot_vi": "Đóng gói vô trùng -> Kho vật tư tàu",
		"slot_en": "Sterile Pack -> Train Storage",
		"func_vi": "Vải sạch khử trùng dùng để cầm máu, chuyển vết thương sang trạng thái Đã băng bó và hồi ngay +25 HP.",
		"func_en": "Sterilized cloth wraps that stop bleeding, mark wounds as Bandaged, and restore +25 HP immediately.",
		"inputs": {"scrap_materials": 2, "clean_water_bottle": 1},
	},
	{
		"id": "aux_firewood",
		"tab": "survival_supplies",
		"icon_id": "firewood_fuel",
		"output_item": "firewood_fuel",
		"output_qty": 2,
		"minutes": 20,
		"tier2_req": false,
		"name_vi": "Gỗ / Củi đốt ép (x2)",
		"name_en": "Pressed Firewood Fuel (x2)",
		"short_vi": "Nhiên liệu đốt cho Bếp nấu ăn",
		"short_en": "Stove Fuel for Galley Cooking",
		"slot_vi": "Xẻ & ép từ vật liệu -> Kho vật tư tàu",
		"slot_en": "Split & Pressed -> Train Storage",
		"func_vi": "Tận dụng mảnh gỗ vỡ từ vật liệu thô ép thành củi khô đun bếp nấu bữa ăn nóng và đun sôi nước mưa.",
		"func_en": "Reclaims dry timber scraps into stove fuel bricks for cooking hot meals and boiling rainwater.",
		"inputs": {"scrap_materials": 2},
	},
	{
		"id": "aux_parts",
		"tab": "survival_supplies",
		"icon_id": "mechanical_parts",
		"output_item": "mechanical_parts",
		"output_qty": 2,
		"minutes": 30,
		"tier2_req": false,
		"name_vi": "Phụ tùng cơ khí (x2)",
		"name_en": "Mechanical Parts (x2)",
		"short_vi": "Vòng bi, bu-lông lắp trạm & sửa đầu máy",
		"short_en": "Bolts & Bearings for Stations & Engine",
		"slot_vi": "Gia công cơ khí -> Kho vật tư tàu",
		"slot_en": "Machined -> Train Storage",
		"func_vi": "Gia công phế liệu kim loại thành phụ tùng tiêu chuẩn để xây trạm lớn trên tàu và bảo trì động cơ V-12.",
		"func_en": "Machines raw metal scrap into precision mechanical parts for large onboard stations and V-12 engine repair.",
		"inputs": {"scrap_materials": 3},
	},
	{
		"id": "aux_medkit",
		"tab": "survival_supplies",
		"icon_id": "first_aid_kit",
		"output_item": "field_medkit",
		"output_qty": 1,
		"minutes": 40,
		"tier2_req": true,
		"name_vi": "Hộp sơ cứu dã chiến",
		"name_en": "Field First-Aid Kit",
		"short_vi": "[Cấp 2] Cầm máu, +60 HP & -30% Nhiễm trùng",
		"short_en": "[Tier 2] Stops Bleeding, +60 HP & -30% Infection",
		"slot_vi": "Yêu cầu: Bàn chế tạo cơ khí (Toa 2)",
		"slot_en": "Requires: Advanced Workbench (Carriage 2)",
		"func_vi": "Tổng hợp băng gạc sạch và dung dịch sát trùng thành hộp cấp cứu hoàn chỉnh (+60 HP, cầm máu, giảm 30% nhiễm trùng).",
		"func_en": "Combines bandages and antiseptic alcohol into a full emergency kit (+60 HP, stops bleeding, -30% infection).",
		"inputs": {"bandage": 2, "surgical_alcohol": 1},
	},
	# Tab 3: Gia cố Toa
	{
		"id": "aux_reinforce_hull",
		"tab": "car_reinforce",
		"icon_id": "raw_materials",
		"special_action": "reinforce_hull",
		"output_qty": 1,
		"minutes": 35,
		"tier2_req": false,
		"name_vi": "Gia cố Cửa chớp & Vách Toa",
		"name_en": "Reinforce Carriage Shutters & Hull",
		"short_vi": "Giảm -22% mức Đe dọa xác sống quanh tàu",
		"short_en": "-22% Station Zombie Threat Level",
		"slot_vi": "Áp dụng trực tiếp lên khung vỏ Đoàn tàu",
		"slot_en": "Applied directly to Train Hull & Shutters",
		"func_vi": "Hàn thêm thanh thép chắn cửa sổ và chèn kín khe hở các toa, giảm ngay -22% nguy cơ xác sống phát hiện và đột nhập.",
		"func_en": "Bolts steel shutter bars across carriage windows and seals hull gaps, immediately reducing zombie breach threat by -22%.",
		"inputs": {"scrap_materials": 3, "mechanical_parts": 1},
	},
	{
		"id": "aux_engine_repair",
		"tab": "car_reinforce",
		"icon_id": "railway_wrench",
		"special_action": "repair_engine",
		"output_qty": 1,
		"minutes": 45,
		"tier2_req": false,
		"name_vi": "Đại tu Động cơ Diesel V-12",
		"name_en": "Overhaul V-12 Diesel Engine",
		"short_vi": "Phục hồi +22% Độ bền động cơ đầu máy",
		"short_en": "Restores +22% Locomotive Engine Condition",
		"slot_vi": "Áp dụng cho Đầu máy Diesel V-12",
		"slot_en": "Applied to V-12 Diesel Locomotive",
		"func_vi": "Thay mới gioăng áp suất và căn chỉnh kim phun, phục hồi +22% độ bền động cơ (cần >= 40% để rời thành phố).",
		"func_en": "Replaces pressure gaskets and calibrates injectors, restoring +22% engine health (>= 40% required to depart city).",
		"inputs": {"mechanical_parts": 2, "scrap_materials": 2},
	},
	{
		"id": "aux_grid_repair",
		"tab": "car_reinforce",
		"icon_id": "electronics",
		"special_action": "repair_electrical",
		"output_qty": 1,
		"minutes": 35,
		"tier2_req": false,
		"name_vi": "Ổn định Tủ điện & Máy phát",
		"name_en": "Stabilize Electrical Bus & Alternator",
		"short_vi": "Phục hồi +25% Độ bền hệ thống điện tàu",
		"short_en": "Restores +25% Train Electrical Health",
		"slot_vi": "Áp dụng cho Lưới điện & Sưởi Đoàn tàu",
		"slot_en": "Applied to Train Power & Heating Bus",
		"func_vi": "Thay cầu chì và mạch ổn áp, phục hồi +25% hiệu suất cấp điện cho đèn chiếu sáng và hệ thống sưởi ấm.",
		"func_en": "Replaces relays and voltage regulators, restoring +25% electrical bus health for cabin lighting and heating.",
		"inputs": {"electrical_components": 1, "scrap_materials": 2},
	},
]


class DraftingGridBox extends PanelContainer:
	func _draw() -> void:
		var sz := size
		var line_col := Color(0.20, 0.20, 0.20, 0.34)
		var major_col := Color(0.28, 0.28, 0.28, 0.44)
		var step := 22.0
		var idx := 0
		var x := step
		while x < sz.x:
			draw_line(Vector2(x, 2.0), Vector2(x, sz.y - 2.0), major_col if (idx % 4 == 0) else line_col, 1.0)
			x += step
			idx += 1
		idx = 0
		var y := step
		while y < sz.y:
			draw_line(Vector2(2.0, y), Vector2(sz.x - 2.0, y), major_col if (idx % 4 == 0) else line_col, 1.0)
			y += step
			idx += 1


var train_stations_manager: Node
var inventory_system: Node
var locomotive_system: Node
var threat_manager: Node
var active_survivor: Node
var day_night: Node
var journal_system: Node
var ambient_audio: Node

var active_tab: String = "large_stations"
var selected_entry_id: String = "bed_extra"
var last_feedback_text: String = ""

var _title_lbl: Label
var _close_btn: Button
var _tab_buttons: Dictionary = {}
var _left_hdr_lbl: Label
var _cards_grid: GridContainer

var _right_hdr_lbl: Label
var _bp_icon: TextureRect
var _bp_title_lbl: Label
var _bp_slot_lbl: Label
var _bp_func_lbl: Label
var _bp_perk_lbl: Label
var _ingredients_hdr_lbl: Label
var _ingredients_box: HFlowContainer
var _time_lbl: Label
var _feedback_lbl: Label
var _cta_btn: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build_ui()


func open_panel(
	stations_mgr: Node,
	inv_sys: Node,
	loco_sys: Node = null,
	threat_mgr: Node = null,
	surv_ref: Node = null,
	day_night_ref: Node = null,
	journal_ref: Node = null,
	audio_ref: Node = null,
	initial_tab: String = "large_stations"
) -> void:
	train_stations_manager = stations_mgr
	inventory_system = inv_sys
	locomotive_system = loco_sys
	threat_manager = threat_mgr
	active_survivor = surv_ref
	day_night = day_night_ref
	journal_system = journal_ref
	ambient_audio = audio_ref
	if TAB_IDS.has(initial_tab):
		active_tab = initial_tab
		_ensure_valid_selection_for_tab()
	last_feedback_text = ""
	visible = true
	refresh_ui()


func close_panel() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


func _is_vi() -> bool:
	return TranslationServer.get_locale().begins_with("vi")


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = UITheme.COLOR_MODAL_DIM
	dim.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			close_panel()
	)
	add_child(dim)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 16)
	add_child(margin)

	var outer := PanelContainer.new()
	outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_theme_stylebox_override("panel", UITheme.make_monochrome_panel(16, 12, 2, UITheme.COLOR_BORDER_ASH))
	margin.add_child(outer)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 10)
	outer.add_child(root_v)

	# Header Row
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 12)
	root_v.add_child(hdr)

	_title_lbl = Label.new()
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.style_header(_title_lbl, UITheme.FONT_TITLE, true)
	hdr.add_child(_title_lbl)

	_close_btn = Button.new()
	_close_btn.text = "✕"
	_close_btn.custom_minimum_size = Vector2(44, 40)
	UITheme.style_secondary_button(_close_btn, UITheme.FONT_SUBHEADER)
	_close_btn.pressed.connect(close_panel)
	hdr.add_child(_close_btn)

	# 4 Monochrome Category Tabs
	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 8)
	root_v.add_child(tab_row)
	for tid in TAB_IDS:
		var tb := Button.new()
		tb.custom_minimum_size = Vector2(156, 38)
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var captured_tid: String = tid
		tb.pressed.connect(func() -> void:
			active_tab = captured_tid
			last_feedback_text = ""
			_ensure_valid_selection_for_tab()
			refresh_ui()
		)
		tab_row.add_child(tb)
		_tab_buttons[tid] = tb

	root_v.add_child(UITheme.make_etch_divider())

	# 50% / 50% Split Columns
	var cols := HBoxContainer.new()
	cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 14)
	root_v.add_child(cols)

	# LEFT 50%: 2-Column Tactile Monochrome Card Grid
	var left_panel := PanelContainer.new()
	left_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_panel.size_flags_stretch_ratio = 1.0
	left_panel.add_theme_stylebox_override("panel", UITheme.make_inset_box(10, 8))
	cols.add_child(left_panel)

	var left_v := VBoxContainer.new()
	left_v.add_theme_constant_override("separation", 8)
	left_panel.add_child(left_v)

	_left_hdr_lbl = Label.new()
	UITheme.style_label(_left_hdr_lbl, UITheme.FONT_SECTION, UITheme.COLOR_TEXT_PRIMARY, true)
	left_v.add_child(_left_hdr_lbl)

	var sc := ScrollContainer.new()
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left_v.add_child(sc)

	_cards_grid = GridContainer.new()
	_cards_grid.columns = 2
	_cards_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cards_grid.add_theme_constant_override("h_separation", 8)
	_cards_grid.add_theme_constant_override("v_separation", 8)
	sc.add_child(_cards_grid)

	# RIGHT 50%: Pitch-Black Drafting-Grid Blueprint Inspector
	var right_panel := PanelContainer.new()
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_panel.size_flags_stretch_ratio = 1.0
	right_panel.add_theme_stylebox_override("panel", UITheme.make_inset_box(12, 10))
	cols.add_child(right_panel)

	var right_v := VBoxContainer.new()
	right_v.add_theme_constant_override("separation", 8)
	right_panel.add_child(right_v)

	_right_hdr_lbl = Label.new()
	UITheme.style_label(_right_hdr_lbl, UITheme.FONT_SECTION, UITheme.COLOR_TEXT_PRIMARY, true)
	right_v.add_child(_right_hdr_lbl)

	var draft_box := DraftingGridBox.new()
	draft_box.add_theme_stylebox_override("panel", UITheme.make_slot_card(false, false, 12, 10))
	right_v.add_child(draft_box)

	var draft_h := HBoxContainer.new()
	draft_h.add_theme_constant_override("separation", 14)
	draft_box.add_child(draft_h)

	_bp_icon = TextureRect.new()
	_bp_icon.custom_minimum_size = Vector2(112, 112)
	_bp_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bp_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	draft_h.add_child(_bp_icon)

	var draft_meta := VBoxContainer.new()
	draft_meta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	draft_meta.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	draft_meta.add_theme_constant_override("separation", 5)
	draft_h.add_child(draft_meta)

	_bp_title_lbl = Label.new()
	_bp_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.style_label(_bp_title_lbl, UITheme.FONT_HEADER, UITheme.COLOR_TEXT_PRIMARY, true)
	draft_meta.add_child(_bp_title_lbl)

	_bp_slot_lbl = Label.new()
	_bp_slot_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.style_label(_bp_slot_lbl, UITheme.FONT_SMALL, UITheme.COLOR_TEXT_SECONDARY)
	draft_meta.add_child(_bp_slot_lbl)

	_bp_perk_lbl = Label.new()
	_bp_perk_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.style_label(_bp_perk_lbl, UITheme.FONT_SMALL, UITheme.COLOR_TEXT_PRIMARY)
	draft_meta.add_child(_bp_perk_lbl)

	_bp_func_lbl = Label.new()
	_bp_func_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.style_label(_bp_func_lbl, UITheme.FONT_BODY, UITheme.COLOR_TEXT_PRIMARY)
	right_v.add_child(_bp_func_lbl)

	_ingredients_hdr_lbl = Label.new()
	UITheme.style_label(_ingredients_hdr_lbl, UITheme.FONT_SMALL, UITheme.COLOR_TEXT_SECONDARY, true)
	right_v.add_child(_ingredients_hdr_lbl)

	_ingredients_box = HFlowContainer.new()
	_ingredients_box.add_theme_constant_override("h_separation", 8)
	_ingredients_box.add_theme_constant_override("v_separation", 8)
	right_v.add_child(_ingredients_box)

	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_v.add_child(sp)

	_time_lbl = Label.new()
	UITheme.style_label(_time_lbl, UITheme.FONT_BODY, UITheme.COLOR_TEXT_SECONDARY)
	right_v.add_child(_time_lbl)

	_feedback_lbl = Label.new()
	_feedback_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.style_label(_feedback_lbl, UITheme.FONT_SMALL, UITheme.COLOR_TEXT_PRIMARY, true)
	right_v.add_child(_feedback_lbl)

	_cta_btn = Button.new()
	_cta_btn.name = "StationBuildPrimaryCTAButton"
	_cta_btn.custom_minimum_size = Vector2(0, 48)
	_cta_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.style_primary_cta_button(_cta_btn, UITheme.FONT_SECTION)
	_cta_btn.pressed.connect(_on_cta_pressed)
	right_v.add_child(_cta_btn)


func _get_tab_title(tab_id: String, vi: bool) -> String:
	match tab_id:
		"large_stations":
			return "Trạm lớn trên tàu" if vi else "Large Train Stations"
		"tools_weapons":
			return "Dụng cụ & Vũ khí" if vi else "Tools & Weapons"
		"survival_supplies":
			return "Vật tư sinh tồn" if vi else "Survival Supplies"
		"car_reinforce":
			return "Gia cố Toa" if vi else "Carriage Reinforce"
	return tab_id


func _get_entries_for_active_tab() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	if active_tab == "large_stations":
		if train_stations_manager != null:
			for st_type in train_stations_manager.STATION_ORDER:
				var d: Dictionary = (train_stations_manager.get_station_def(str(st_type)) as Dictionary).duplicate(true)
				d["is_large_station"] = true
				d["entry_id"] = str(st_type)
				list.append(d)
	else:
		for bp in AUX_BLUEPRINTS:
			if str(bp.get("tab", "")) == active_tab:
				var d2: Dictionary = bp.duplicate(true)
				d2["is_large_station"] = false
				d2["entry_id"] = str(bp["id"])
				list.append(d2)
	return list


func _ensure_valid_selection_for_tab() -> void:
	var entries: Array[Dictionary] = _get_entries_for_active_tab()
	for e in entries:
		if str(e["entry_id"]) == selected_entry_id:
			return
	if not entries.is_empty():
		selected_entry_id = str(entries[0]["entry_id"])


func _has_inputs(inputs: Dictionary) -> bool:
	if inventory_system == null:
		return false
	for iid in inputs.keys():
		if int(inventory_system.get_total_qty(str(iid))) < int(inputs[iid]):
			return false
	return true


func _compute_effective_minutes(base_min: int) -> int:
	var mult: float = 1.0
	if train_stations_manager != null:
		mult *= float(train_stations_manager.get_craft_time_multiplier())
	if active_survivor != null and active_survivor.profile != null and int(active_survivor.profile.skill_mechanics) >= 75:
		mult *= 0.70
	return maxi(10, int(round(float(base_min) * mult)))


func refresh_ui() -> void:
	if _title_lbl == null:
		return
	var vi: bool = _is_vi()
	_title_lbl.text = "CHẾ TẠO & LẮP ĐẶT TRẠM TRÊN TÀU" if vi else "ONBOARD STATION BUILDING & CRAFTING"
	_left_hdr_lbl.text = ("DANH MỤC: %s" if vi else "CATALOG: %s") % _get_tab_title(active_tab, vi).to_upper()
	_right_hdr_lbl.text = "BẢN VẼ KỸ THUẬT & VỊ TRÍ LẮP ĐẶT" if vi else "BLUEPRINT INSPECTOR & PLACEMENT"
	_ingredients_hdr_lbl.text = "VẬT TƯ YÊU CẦU (HIỆN CÓ / CẦN):" if vi else "REQUIRED MATERIALS (HAVE / NEED):"

	for tid in TAB_IDS:
		var tb: Button = _tab_buttons[tid]
		var is_sel: bool = (tid == active_tab)
		tb.text = "[%s]" % _get_tab_title(tid, vi) if is_sel else _get_tab_title(tid, vi)
		UITheme.style_secondary_button(tb, UITheme.FONT_SMALL, is_sel, 10, 6)

	_ensure_valid_selection_for_tab()
	var entries: Array[Dictionary] = _get_entries_for_active_tab()

	for ch in _cards_grid.get_children():
		ch.queue_free()

	var tier2_ready: bool = (train_stations_manager != null and bool(train_stations_manager.is_station_built("workbench_tier2")))
	var selected_entry: Dictionary = {}

	for entry in entries:
		var eid: String = str(entry["entry_id"])
		var is_sel_card: bool = (eid == selected_entry_id)
		if is_sel_card:
			selected_entry = entry

		var is_large: bool = bool(entry.get("is_large_station", false))
		var is_built: bool = is_large and train_stations_manager != null and bool(train_stations_manager.is_station_built(eid))
		var is_pending: bool = is_large and train_stations_manager != null and bool(train_stations_manager.is_station_pending(eid))
		var req_t2: bool = (not is_large) and bool(entry.get("tier2_req", false)) and (not tier2_ready)
		var enough_mats: bool = _has_inputs(entry.get("inputs", {}))

		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.custom_minimum_size = Vector2(180, 118)
		card.add_theme_stylebox_override("panel", UITheme.make_slot_card(is_sel_card, false, 10, 8))
		card.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
				selected_entry_id = eid
				last_feedback_text = ""
				refresh_ui()
		)
		_cards_grid.add_child(card)

		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 4)
		cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(cv)

		var top_h := HBoxContainer.new()
		top_h.add_theme_constant_override("separation", 8)
		top_h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cv.add_child(top_h)

		var ic_rect: TextureRect
		if is_large:
			ic_rect = IconDB.make_station_icon_rect(str(entry["icon_key"]), 54.0)
		else:
			ic_rect = IconDB.make_icon_rect(str(entry["icon_id"]), 46.0)
		top_h.add_child(ic_rect)

		var title_col := VBoxContainer.new()
		title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title_col.add_theme_constant_override("separation", 2)
		title_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_h.add_child(title_col)

		var nm := Label.new()
		nm.text = str(entry["name_vi"] if vi else entry["name_en"])
		nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UITheme.style_label(nm, UITheme.FONT_BODY, UITheme.COLOR_TEXT_PRIMARY, true)
		title_col.add_child(nm)

		var sub := Label.new()
		sub.text = str(entry["short_vi"] if vi else entry["short_en"])
		sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UITheme.style_label(sub, UITheme.FONT_TINY, UITheme.COLOR_TEXT_SECONDARY)
		title_col.add_child(sub)

		var tag_lbl := Label.new()
		tag_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var tag_txt: String = ""
		var tag_col: Color = UITheme.COLOR_TEXT_SECONDARY
		if is_built:
			tag_txt = "[Đã lắp đặt]" if vi else "[Installed]"
			tag_col = UITheme.COLOR_TEXT_PRIMARY
		elif is_pending:
			tag_txt = "[Đang lắp đặt...]" if vi else "[Installing...]"
			tag_col = UITheme.COLOR_TEXT_PRIMARY
		elif req_t2:
			tag_txt = "[Cần Bàn chế tạo cơ khí]" if vi else "[Needs Tier-2 Bench]"
			tag_col = UITheme.COLOR_TEXT_MUTED
		elif enough_mats:
			tag_txt = "[Đủ nguyên liệu]" if vi else "[Materials Ready]"
			tag_col = UITheme.COLOR_TEXT_PRIMARY
		else:
			tag_txt = "[Thiếu vật tư]" if vi else "[Missing Supplies]"
			tag_col = UITheme.COLOR_TEXT_MUTED
		tag_lbl.text = tag_txt
		UITheme.style_label(tag_lbl, UITheme.FONT_TINY, tag_col, enough_mats or is_built)
		cv.add_child(tag_lbl)

	if selected_entry.is_empty() and not entries.is_empty():
		selected_entry = entries[0]
	_populate_inspector(selected_entry, vi, tier2_ready)


func _populate_inspector(entry: Dictionary, vi: bool, tier2_ready: bool) -> void:
	for ch in _ingredients_box.get_children():
		ch.queue_free()
	if entry.is_empty():
		return

	var eid: String = str(entry["entry_id"])
	var is_large: bool = bool(entry.get("is_large_station", false))
	var is_built: bool = is_large and train_stations_manager != null and bool(train_stations_manager.is_station_built(eid))
	var is_pending: bool = is_large and train_stations_manager != null and bool(train_stations_manager.is_station_pending(eid))
	var req_t2: bool = (not is_large) and bool(entry.get("tier2_req", false)) and (not tier2_ready)
	var inputs: Dictionary = entry.get("inputs", {})
	var enough_mats: bool = _has_inputs(inputs)

	_bp_icon.texture = IconDB.get_station_icon(str(entry["icon_key"])) if is_large else IconDB.get_icon(str(entry["icon_id"]))
	_bp_title_lbl.text = str(entry["name_vi"] if vi else entry["name_en"])
	_bp_slot_lbl.text = ("%s: %s" % ["Vị trí" if vi else "Slot", str(entry["slot_vi"] if vi else entry["slot_en"])])
	_bp_func_lbl.text = str(entry["func_vi"] if vi else entry["func_en"])

	var perk_parts: Array[String] = []
	if tier2_ready:
		perk_parts.append("Bàn cơ khí Cấp 2: -25% thời gian" if vi else "Tier-2 Bench: -25% build time")
	if active_survivor != null and active_survivor.profile != null and int(active_survivor.profile.skill_mechanics) >= 75:
		perk_parts.append("%s (Thợ máy: -30%% thời gian)" % str(active_survivor.profile.short_name) if vi else "%s (Mechanic: -30%% time)" % str(active_survivor.profile.short_name))
	if is_built and train_stations_manager != null:
		var live_st: String = train_stations_manager.get_station_status_summary(eid, vi)
		if live_st != "":
			perk_parts.append(live_st)
	_bp_perk_lbl.text = "  •  ".join(perk_parts)
	_bp_perk_lbl.visible = not perk_parts.is_empty()

	for iid_v in inputs.keys():
		var iid: String = str(iid_v)
		var need: int = int(inputs[iid])
		var have: int = int(inventory_system.get_total_qty(iid)) if inventory_system != null else 0
		var ok: bool = (have >= need)

		var tile := PanelContainer.new()
		tile.add_theme_stylebox_override("panel", UITheme.make_slot_card(ok, not ok, 8, 6))
		_ingredients_box.add_child(tile)

		var th := HBoxContainer.new()
		th.add_theme_constant_override("separation", 6)
		tile.add_child(th)

		th.add_child(IconDB.make_icon_rect(iid, 34.0))

		var tv := VBoxContainer.new()
		tv.add_theme_constant_override("separation", 1)
		th.add_child(tv)

		var inm := Label.new()
		inm.text = ItemDB.get_localized_name(iid)
		UITheme.style_label(inm, UITheme.FONT_TINY, UITheme.COLOR_TEXT_PRIMARY if ok else UITheme.COLOR_TEXT_MUTED, true)
		tv.add_child(inm)

		var cnt := Label.new()
		cnt.text = "%d / %d" % [have, need]
		UITheme.style_label(cnt, UITheme.FONT_SMALL, UITheme.COLOR_TEXT_PRIMARY if ok else UITheme.COLOR_TEXT_MUTED, ok)
		tv.add_child(cnt)

	var eff_min: int = _compute_effective_minutes(int(entry.get("minutes", 40)))
	_time_lbl.text = ("Thời gian chế tạo & lắp đặt: ~%d phút" % eff_min) if vi else ("Build & Installation Time: ~%d min" % eff_min)
	_feedback_lbl.text = last_feedback_text
	_feedback_lbl.visible = (last_feedback_text != "")

	if is_large:
		if is_built:
			_cta_btn.text = "ĐÃ LẮP ĐẶT TRÊN TÀU ✓" if vi else "INSTALLED ONBOARD ✓"
			_cta_btn.disabled = true
		elif is_pending:
			_cta_btn.text = "ĐANG DI CHUYỂN TỚI VỊ TRÍ LẮP ĐẶT..." if vi else "WALKING TO SLOT TO INSTALL..."
			_cta_btn.disabled = true
		else:
			_cta_btn.text = "CHẾ TẠO & ĐẶT LÊN TÀU ▶" if vi else "CRAFT & INSTALL ON TRAIN ▶"
			_cta_btn.disabled = not enough_mats
	else:
		if req_t2:
			_cta_btn.text = "CẦN LẮP BÀN CHẾ TẠO CƠ KHÍ (TOA 2)" if vi else "REQUIRES ADVANCED WORKBENCH (CAR 2)"
			_cta_btn.disabled = true
		else:
			_cta_btn.text = "CHẾ TẠO NGAY ▶" if vi else "CRAFT NOW ▶"
			_cta_btn.disabled = not enough_mats


func _on_cta_pressed() -> void:
	var vi: bool = _is_vi()
	if active_survivor != null and active_survivor.has_method("can_perform_complex_tasks") and not bool(active_survivor.can_perform_complex_tasks()):
		last_feedback_text = "⚠ Thành viên đang Điên loạn — Từ chối lắp đặt & chế tạo phức tạp! Cần ngủ nghỉ ngay!" if vi else "⚠ Survivor is in Madness breakdown — refuses complex construction! Must sleep!"
		refresh_ui()
		return
	var entries: Array[Dictionary] = _get_entries_for_active_tab()
	var selected_entry: Dictionary = {}
	for e in entries:
		if str(e["entry_id"]) == selected_entry_id:
			selected_entry = e
			break
	if selected_entry.is_empty():
		return

	var eid: String = str(selected_entry["entry_id"])
	if bool(selected_entry.get("is_large_station", false)):
		station_build_requested.emit(eid)
		return

	# Aux crafting / reinforcement blueprint
	var inputs: Dictionary = selected_entry.get("inputs", {})
	if not _has_inputs(inputs) or inventory_system == null:
		last_feedback_text = "Thiếu vật tư trong kho." if vi else "Insufficient materials in storage."
		refresh_ui()
		return
	for iid in inputs.keys():
		inventory_system.consume_any(str(iid), int(inputs[iid]))

	var eff_min: int = _compute_effective_minutes(int(selected_entry.get("minutes", 30)))
	if day_night != null:
		day_night.current_hour += float(eff_min) / 60.0
		while day_night.current_hour >= 24.0:
			day_night.current_hour -= 24.0
			day_night.current_day = mini(day_night.current_day + 1, day_night.TARGET_SURVIVAL_DAYS)
			day_night.day_changed.emit(day_night.current_day)

	var special: String = str(selected_entry.get("special_action", ""))
	if special == "reinforce_hull":
		if threat_manager != null and threat_manager.has_method("add_threat"):
			threat_manager.add_threat(-22.0)
		if active_survivor != null and active_survivor.get_tree() != null:
			var main_n := active_survivor.get_tree().root.find_child("Main", true, false)
			if main_n != null and main_n.get("train_raid_system") != null:
				main_n.train_raid_system.add_hull_reinforcement(1)
		last_feedback_text = "Đã gia cố cửa chớp & vách toa (-22% Đe dọa)." if vi else "Reinforced carriage shutters (-22% Threat)."
	elif special == "repair_engine":
		if locomotive_system != null:
			locomotive_system.repair_engine(22.0)
		last_feedback_text = "Đã đại tu động cơ Diesel (+22% Độ bền)." if vi else "Overhauled V-12 Diesel Engine (+22% Health)."
	elif special == "repair_electrical":
		if locomotive_system != null:
			locomotive_system.stabilize_electrical(25.0)
		if active_survivor != null and active_survivor.get_tree() != null:
			var main_e := active_survivor.get_tree().root.find_child("Main", true, false)
			if main_e != null and main_e.get("train_events") != null and bool(main_e.train_events.fault_active):
				main_e.train_events.repair_electrical_fault(active_survivor)
		last_feedback_text = "Đã ổn định lưới điện tàu (+25% Điện)." if vi else "Stabilized train electrical bus (+25% Power)."
	else:
		var out_item: String = str(selected_entry.get("output_item", ""))
		var out_qty: int = int(selected_entry.get("output_qty", 1))
		if out_item != "":
			inventory_system.add_train_item(out_item, out_qty)
			last_feedback_text = ("Đã chế tạo +%d %s vào Kho tàu." % [out_qty, ItemDB.get_localized_name(out_item)]) if vi else ("Crafted +%d %s into Train Storage." % [out_qty, ItemDB.get_localized_name(out_item)])

	if ambient_audio != null and ambient_audio.has_method("play_sfx"):
		ambient_audio.play_sfx("repair")
	var rep: Dictionary = {"ok": true, "blueprint_id": eid, "minutes": eff_min}
	aux_blueprint_crafted.emit(eid, rep)
	refresh_ui()
