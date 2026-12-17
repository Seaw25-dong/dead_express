extends Node3D

# V0.8.8 Complete Onboard Large Station Crafting, Physical Placement & Passive Utility System (`systems/train_stations.gd`).
# Manages the 6 functional Large Onboard Stations in Toa 1 (`living_double_decker`) & Toa 2 (`carriage_2`):
#   1. bed_extra         — Giường nghỉ (6 Nguyên liệu thô + 2 Phụ tùng) -> Extra bed slot, Stamina + bandaged HP heal
#   2. workbench_tier2   — Bàn chế tạo cơ khí (8 Nguyên liệu thô + 4 Phụ tùng + 2 Linh kiện điện) -> Tier-2 tools/armor + -25% craft time
#   3. vegetable_garden  — Thảm trồng rau (6 Nguyên liệu thô + 4 Nước sạch + 2 Phụ tùng) -> Toa 2, +2 Đồ sống every 48h when watered
#   4. water_filter      — Máy lọc nước (5 Nguyên liệu thô + 3 Phụ tùng + 1 Can nhựa rỗng) -> Nước mưa -> Nước sạch (0 firewood)
#   5. rain_collector    — Bộ hứng nước mưa (6 Nguyên liệu thô + 2 Phụ tùng + 1 Can nhựa rỗng) -> +2..4 Nước mưa in rain/overcast
#   6. improved_stove    — Bếp lò cải tiến (7 Nguyên liệu thô + 3 Phụ tùng + 2 Gỗ/Nhiên liệu) -> -50% cooking firewood + +4°C cabin warmth

signal station_created(station_node: Node3D)
signal station_removed(station_id: String)
signal large_stations_changed
signal station_notification(msg_vi: String, msg_en: String)

const InteractableStationScript := preload("res://systems/interactable_station.gd")
const IconDB := preload("res://data/item_icon_db.gd")

const STATION_ORDER: Array[String] = [
	"bed_extra",
	"workbench_tier2",
	"vegetable_garden",
	"water_filter",
	"rain_collector",
	"improved_stove",
]

const LARGE_STATION_DEFS: Dictionary = {
	"bed_extra": {
		"type": "bed_extra",
		"station_id": "large_bed_extra",
		"icon_key": "station_bed",
		"car_id": "living_double_decker",
		"floor": 1,
		"cx_offset_frac": -0.40,
		"minutes": 45,
		"walk_build_sec": 2.8,
		"name_vi": "Giường nghỉ",
		"name_en": "Extra Crew Bunk",
		"short_vi": "Giường tầng bổ sung • Hồi Thể lực & Vết thương",
		"short_en": "Extra Bunk Slot • Restores Stamina & Bandaged Wounds",
		"slot_vi": "Toa 1 (Sinh hoạt) • Tầng 2 — Khoang ngủ phụ",
		"slot_en": "Carriage 1 (Living) • Upper Deck — Aux Bunk",
		"func_vi": "Bổ sung 1 giường nằm trên tàu. Nghỉ ngơi/ngủ giúp hồi nhanh Thể lực (+55%) và cho phép hồi phục từ từ HP khi vết thương đã được băng bó và không nhiễm trùng nặng.",
		"func_en": "Adds an onboard bunk slot. Resting/sleeping restores +55% Stamina and slowly heals remaining HP once wounds are bandaged without severe infection.",
		"inputs": {
			"scrap_materials": 6,
			"mechanical_parts": 2,
		},
		"actions": ["Sleep (Restore Energy)"],
		"category": "rest",
	},
	"workbench_tier2": {
		"type": "workbench_tier2",
		"station_id": "large_workbench_tier2",
		"icon_key": "station_workbench",
		"car_id": "carriage_2",
		"floor": 0,
		"cx_offset_frac": 0.10,
		"minutes": 60,
		"walk_build_sec": 3.4,
		"name_vi": "Bàn chế tạo cơ khí",
		"name_en": "Advanced Mechanical Workbench",
		"short_vi": "Mở khóa Giáp, Công cụ cao cấp & -25% thời gian",
		"short_en": "Unlocks Armor, Advanced Tools & -25% Craft Time",
		"slot_vi": "Toa 2 • Tầng 1 — Khoang xưởng cơ khí",
		"slot_en": "Carriage 2 • Lower Deck — Mechanical Bay",
		"func_vi": "Mở khóa chế tạo dụng cụ cao cấp, Cờ-lê đường sắt gia cố, Áo giáp chiến thuật, Cụm phụ tùng động cơ và giảm -25% thời gian chế tạo trên toàn đoàn tàu.",
		"func_en": "Unlocks advanced tools, reinforced railway wrench, tactical armor vest, engine overhaul parts, and reduces all crafting times by -25%.",
		"inputs": {
			"scrap_materials": 8,
			"mechanical_parts": 4,
			"electrical_components": 2,
		},
		"actions": ["Open Advanced Workbench"],
		"category": "crafting",
	},
	"vegetable_garden": {
		"type": "vegetable_garden",
		"station_id": "large_vegetable_garden",
		"icon_key": "station_garden",
		"car_id": "carriage_2",
		"floor": 0,
		"cx_offset_frac": 0.28,
		"minutes": 50,
		"walk_build_sec": 3.2,
		"name_vi": "Thảm trồng rau",
		"name_en": "Onboard Vegetable Planter",
		"short_vi": "Toa 2 • Thu hoạch +2 Đồ sống mỗi 48 giờ",
		"short_en": "Carriage 2 • Grows +2 Raw Food Every 48h",
		"slot_vi": "Toa 2 • Tầng 1 — Khoang trồng trọt",
		"slot_en": "Carriage 2 • Lower Deck — Planter Bay",
		"func_vi": "Lắp đặt tại Toa 2. Khi được tưới nước, thảm rau tự động sinh trưởng và cho thu hoạch +2 Đồ sống sau mỗi 48 giờ trong game.",
		"func_en": "Installed in Carriage 2. Passively grows fresh produce (+2 Raw Food every 48 in-game hours when watered) with an interactive harvest station.",
		"inputs": {
			"scrap_materials": 6,
			"clean_water_bottle": 4,
			"mechanical_parts": 2,
		},
		"actions": ["Tend / Harvest Garden"],
		"category": "cooking",
	},
	"water_filter": {
		"type": "water_filter",
		"station_id": "large_water_filter",
		"icon_key": "station_water_filter",
		"car_id": "carriage_2",
		"floor": 1,
		"cx_offset_frac": 0.10,
		"minutes": 45,
		"walk_build_sec": 3.0,
		"name_vi": "Máy lọc nước",
		"name_en": "Gravity Water Filter",
		"short_vi": "Lọc Nước mưa -> Nước sạch (Không tốn củi)",
		"short_en": "Filters Rainwater -> Clean Water (Zero Fuel)",
		"slot_vi": "Toa 2 • Tầng 2 — Khoang lọc nước sạch",
		"slot_en": "Carriage 2 • Upper Deck — Filtration Rack",
		"func_vi": "Lọc trực tiếp Nước mưa chưa đun thành Nước sạch uống được qua tầng than hoạt tính mà KHÔNG cần đốt gỗ hay nhiên liệu bếp.",
		"func_en": "Purifies unboiled Rainwater directly into safe Clean Water through charcoal/sand layers without burning firewood or stove fuel.",
		"inputs": {
			"scrap_materials": 5,
			"mechanical_parts": 3,
			"empty_jerrycan": 1,
		},
		"actions": ["Filter Rainwater (No Fuel)"],
		"category": "cooking",
	},
	"rain_collector": {
		"type": "rain_collector",
		"station_id": "large_rain_collector",
		"icon_key": "station_rain_collector",
		"car_id": "carriage_2",
		"floor": 1,
		"cx_offset_frac": 0.28,
		"minutes": 45,
		"walk_build_sec": 3.0,
		"name_vi": "Bộ hứng nước mưa",
		"name_en": "Roof Rainwater Collector",
		"short_vi": "Tự động hứng +2–4 Nước mưa khi trời mưa/âm u",
		"short_en": "Auto-Collects +2–4 Rainwater in Rain/Overcast",
		"slot_vi": "Toa 2 • Tầng 2 — Phễu thu nước mái tàu",
		"slot_en": "Carriage 2 • Upper Deck — Roof Funnel Tank",
		"func_vi": "Đấu nối phễu hứng qua mái Toa 2. Tự động thu gom +2 đến +4 bình Nước mưa chưa đun trong các đợt thời tiết mưa hoặc âm u.",
		"func_en": "Roof-mounted funnel drum in Carriage 2. Automatically collects +2–4 Rainwater canisters during rainy or overcast weather intervals.",
		"inputs": {
			"scrap_materials": 6,
			"mechanical_parts": 2,
			"empty_jerrycan": 1,
		},
		"actions": ["Collect Rainwater Tank"],
		"category": "cooking",
	},
	"improved_stove": {
		"type": "improved_stove",
		"station_id": "large_improved_stove",
		"icon_key": "station_stove",
		"car_id": "living_double_decker",
		"floor": 0,
		"cx_offset_frac": -0.21,
		"minutes": 55,
		"walk_build_sec": 3.2,
		"name_vi": "Bếp lò cải tiến",
		"name_en": "Improved Cast-Iron Stove",
		"short_vi": "Giảm 50% củi nấu ăn • Sưởi ấm khoang +4°C",
		"short_en": "-50% Cooking Fuel • +4°C Cabin Heating",
		"slot_vi": "Toa 1 (Sinh hoạt) • Tầng 1 — Khoang bếp sưởi",
		"slot_en": "Carriage 1 (Living) • Lower Deck — Galley Hearth",
		"func_vi": "Giảm một nửa (-50%) lượng gỗ/nhiên liệu tiêu thụ khi nấu ăn hoặc đun nước, đồng thời tỏa nhiệt tăng +4°C nhiệt độ sưởi ấm toàn khoang tàu.",
		"func_en": "Cuts cooking firewood/fuel consumption in half (-50%) and radiates +4°C ambient warmth into the train cabins.",
		"inputs": {
			"scrap_materials": 7,
			"mechanical_parts": 3,
			"firewood_fuel": 2,
		},
		"actions": ["Cook Hot Meal"],
		"category": "cooking",
	},
}

var train_assembly: Node
var navigation: Node
var inventory_system: Node

# station_type -> {
#   "status": "pending" | "built",
#   "watered": bool,
#   "growth_hours": float,
#   "harvest_ready_qty": int,
#   "rain_accum_hours": float,
#   "rain_buffered_qty": int,
#   "stove_fuel_credit": int,
# }
var station_states: Dictionary = {}
var _visual_nodes: Dictionary = {}      # station_type -> Node3D
var _station_nodes: Dictionary = {}     # station_type -> InteractableStation
var _mat_dark_iron: StandardMaterial3D
var _mat_ash_wood: StandardMaterial3D
var _mat_steel_trim: StandardMaterial3D
var _mat_ghost: StandardMaterial3D
var _rain_rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rain_rng.seed = 88088
	_init_shared_materials()


func _init_shared_materials() -> void:
	_mat_dark_iron = StandardMaterial3D.new()
	_mat_dark_iron.albedo_color = Color(0.16, 0.17, 0.18)
	_mat_dark_iron.metallic = 0.45
	_mat_dark_iron.roughness = 0.72

	_mat_ash_wood = StandardMaterial3D.new()
	_mat_ash_wood.albedo_color = Color(0.28, 0.25, 0.22)
	_mat_ash_wood.roughness = 0.86

	_mat_steel_trim = StandardMaterial3D.new()
	_mat_steel_trim.albedo_color = Color(0.46, 0.48, 0.50)
	_mat_steel_trim.metallic = 0.55
	_mat_steel_trim.roughness = 0.58

	_mat_ghost = StandardMaterial3D.new()
	_mat_ghost.albedo_color = Color(0.86, 0.86, 0.86, 0.34)
	_mat_ghost.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_ghost.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED


func bind_systems(assembly_ref: Node, nav_ref: Node, inv_ref: Node) -> void:
	train_assembly = assembly_ref
	navigation = nav_ref
	inventory_system = inv_ref


func reset_for_new_game() -> void:
	for st_type in _station_nodes.keys():
		var st_n: Node3D = _station_nodes[st_type]
		if is_instance_valid(st_n):
			var sid := str(st_n.station_id)
			if navigation != null and navigation.waypoints.has(sid):
				navigation.waypoints.erase(sid)
			station_removed.emit(sid)
			st_n.queue_free()
	_station_nodes.clear()
	for st_type in _visual_nodes.keys():
		var vn: Node3D = _visual_nodes[st_type]
		if is_instance_valid(vn):
			vn.queue_free()
	_visual_nodes.clear()
	station_states.clear()
	large_stations_changed.emit()


func get_station_def(station_type: String) -> Dictionary:
	return LARGE_STATION_DEFS.get(station_type, {})


func is_station_built(station_type: String) -> bool:
	if not station_states.has(station_type):
		return false
	return str(station_states[station_type].get("status", "")) == "built"


func is_station_pending(station_type: String) -> bool:
	if not station_states.has(station_type):
		return false
	return str(station_states[station_type].get("status", "")) == "pending"


func get_built_count() -> int:
	var c: int = 0
	for k in station_states.keys():
		if str(station_states[k].get("status", "")) == "built":
			c += 1
	return c


func get_craft_time_multiplier() -> float:
	return 0.75 if is_station_built("workbench_tier2") else 1.0


func get_cabin_heat_bonus_c() -> float:
	return 4.0 if is_station_built("improved_stove") else 0.0


func compute_stove_firewood_needed(base_firewood_per_batch: int, batches: int, consume_credit: bool = false) -> int:
	var raw_need: int = maxi(0, base_firewood_per_batch * batches)
	if raw_need <= 0 or not is_station_built("improved_stove"):
		return raw_need
	# Exact 50% fuel consumption: each firewood covers 2 units; odd single batches alternate 1 -> 0 using ember credit!
	var st_rec: Dictionary = station_states.get("improved_stove", {})
	var credit: int = int(st_rec.get("stove_fuel_credit", 0))
	var net_units: int = maxi(0, raw_need - credit)
	var wood_to_burn: int = int(ceil(float(net_units) * 0.5))
	if consume_credit and station_states.has("improved_stove"):
		var supplied_units: int = credit + wood_to_burn * 2
		station_states["improved_stove"]["stove_fuel_credit"] = maxi(0, supplied_units - raw_need)
	return wood_to_burn


func can_build_station(station_type: String) -> Dictionary:
	if not LARGE_STATION_DEFS.has(station_type):
		return {"ok": false, "reason_vi": "Trạm không hợp lệ.", "reason_en": "Invalid station."}
	if is_station_built(station_type):
		return {"ok": false, "reason_vi": "Đã lắp đặt trên tàu.", "reason_en": "Already installed onboard."}
	if is_station_pending(station_type):
		return {"ok": false, "reason_vi": "Đang trên đường lắp đặt.", "reason_en": "Installation in progress."}
	if inventory_system == null:
		return {"ok": false, "reason_vi": "Kho chưa sẵn sàng.", "reason_en": "Storage unavailable."}
	var def: Dictionary = LARGE_STATION_DEFS[station_type]
	var inputs: Dictionary = def["inputs"]
	for iid in inputs.keys():
		var need: int = int(inputs[iid])
		var have: int = int(inventory_system.get_total_qty(str(iid)))
		if have < need:
			return {
				"ok": false,
				"reason_vi": "Thiếu vật tư chế tạo.",
				"reason_en": "Insufficient crafting materials.",
			}
	return {"ok": true, "reason_vi": "", "reason_en": ""}


func get_slot_placement(station_type: String) -> Dictionary:
	var def: Dictionary = LARGE_STATION_DEFS.get(station_type, {})
	var car_id: String = str(def.get("car_id", "living_double_decker"))
	var floor_idx: int = int(def.get("floor", 0))
	var reg_id: String = navigation.get_region_id_for_car_floor(car_id, floor_idx) if navigation != null else ("dd_upper" if floor_idx == 1 else "dd_lower")
	var reg: Dictionary = navigation.get_region(reg_id) if navigation != null else {}
	var bounds: AABB = train_assembly.get_car_bounds(car_id) if train_assembly != null else AABB(Vector3(-15, 0, -1.5), Vector3(15, 4.8, 3.0))
	var cx: float = bounds.get_center().x
	var clen: float = maxf(8.0, bounds.size.x)
	var floor_y: float = float(reg.get("floor_y", 2.90 if floor_idx == 1 else 1.24))
	var walk_z: float = float(reg.get("walk_z", 1.12))
	var min_x: float = float(reg.get("min_x", bounds.position.x + 1.0))
	var max_x: float = float(reg.get("max_x", bounds.end.x - 1.0))
	var target_x: float = clampf(cx + clen * float(def.get("cx_offset_frac", 0.12)), min_x + 0.35, max_x - 0.35)
	return {
		"car_id": car_id,
		"floor": floor_idx,
		"region_id": reg_id,
		"floor_y": floor_y,
		"walk_z": walk_z,
		"pos": Vector3(target_x, floor_y, 0.42),
		"approach_point": Vector3(target_x, floor_y, walk_z),
	}


func start_physical_station_build(station_type: String) -> Dictionary:
	var chk: Dictionary = can_build_station(station_type)
	if not bool(chk.get("ok", false)):
		return chk
	var def: Dictionary = LARGE_STATION_DEFS[station_type]
	var inputs: Dictionary = def["inputs"]
	for iid in inputs.keys():
		inventory_system.consume_any(str(iid), int(inputs[iid]))
	station_states[station_type] = {
		"status": "pending",
		"watered": true,
		"growth_hours": 0.0,
		"harvest_ready_qty": 0,
		"rain_accum_hours": 0.0,
		"rain_buffered_qty": 0,
		"stove_fuel_credit": 0,
	}
	var slot: Dictionary = get_slot_placement(station_type)
	_spawn_visual_prop(station_type, slot["pos"], true)
	large_stations_changed.emit()
	return {
		"ok": true,
		"station_type": station_type,
		"slot": slot,
		"duration_sec": float(def.get("walk_build_sec", 3.0)) * get_craft_time_multiplier(),
		"minutes": int(round(float(def.get("minutes", 45)) * get_craft_time_multiplier())),
	}


func cancel_pending_station_build(station_type: String, refund: bool = true) -> void:
	if not is_station_pending(station_type):
		return
	if refund and inventory_system != null and LARGE_STATION_DEFS.has(station_type):
		var inputs: Dictionary = LARGE_STATION_DEFS[station_type]["inputs"]
		for iid in inputs.keys():
			inventory_system.add_train_item(str(iid), int(inputs[iid]))
	station_states.erase(station_type)
	if _visual_nodes.has(station_type):
		var vn: Node3D = _visual_nodes[station_type]
		if is_instance_valid(vn):
			vn.queue_free()
		_visual_nodes.erase(station_type)
	large_stations_changed.emit()


func complete_station_build(station_type: String) -> Dictionary:
	if not LARGE_STATION_DEFS.has(station_type):
		return {"ok": false}
	if not station_states.has(station_type):
		station_states[station_type] = {
			"status": "built",
			"watered": true,
			"growth_hours": 0.0,
			"harvest_ready_qty": 0,
			"rain_accum_hours": 0.0,
			"rain_buffered_qty": 0,
			"stove_fuel_credit": 0,
		}
	else:
		station_states[station_type]["status"] = "built"
	_spawn_completed_station_nodes(station_type)
	large_stations_changed.emit()
	return {"ok": true, "station_type": station_type, "station_id": str(LARGE_STATION_DEFS[station_type]["station_id"])}


func craft_and_place_immediately(station_type: String) -> Dictionary:
	var start_res: Dictionary = start_physical_station_build(station_type)
	if not bool(start_res.get("ok", false)):
		return start_res
	return complete_station_build(station_type)


func _spawn_completed_station_nodes(station_type: String) -> void:
	if not LARGE_STATION_DEFS.has(station_type):
		return
	var def: Dictionary = LARGE_STATION_DEFS[station_type]
	var slot: Dictionary = get_slot_placement(station_type)
	var base_pos: Vector3 = slot["pos"]
	var ap: Vector3 = slot["approach_point"]
	_spawn_visual_prop(station_type, base_pos, false)

	var sid: String = str(def["station_id"])
	if _station_nodes.has(station_type):
		var old_st: Node3D = _station_nodes[station_type]
		if is_instance_valid(old_st):
			station_removed.emit(sid)
			old_st.queue_free()

	var is_vi: bool = TranslationServer.get_locale().begins_with("vi")
	var cfg: Dictionary = {
		"id": sid,
		"name": str(def["name_vi"] if is_vi else def["name_en"]),
		"description": str(def["func_vi"] if is_vi else def["func_en"]),
		"icon": str(def["icon_key"]),
		"car_id": str(slot["car_id"]),
		"region_id": str(slot["region_id"]),
		"floor": int(slot["floor"]),
		"category": str(def.get("category", "crafting")),
		"actions": (def["actions"] as Array).duplicate(),
		"position": base_pos + Vector3(0.0, 0.58, 0.0),
		"approach_point": ap,
		"action_point": ap - Vector3(0.0, 0.0, 0.12),
		"exit_point": ap,
		"facing_yaw": PI * 0.94,
		"hitbox_size": Vector3(1.45, 1.35, 1.5),
		"marker_offset": Vector3(0.0, 0.48, 0.80),
	}
	if station_type == "bed_extra":
		cfg["sleep_point"] = Vector3(base_pos.x, float(slot["floor_y"]) + 0.28, 0.56)
		cfg["facing_yaw"] = PI * 0.5

	var st: Node3D = InteractableStationScript.new()
	st.setup(cfg)
	st.set_meta("large_station_type", station_type)
	add_child(st)
	_station_nodes[station_type] = st
	if navigation != null:
		navigation.register_station_waypoint(sid, ap, str(slot["region_id"]))
	station_created.emit(st)


func _spawn_visual_prop(station_type: String, base_pos: Vector3, is_ghost: bool) -> void:
	if _visual_nodes.has(station_type):
		var old_v: Node3D = _visual_nodes[station_type]
		if is_instance_valid(old_v):
			old_v.queue_free()
		_visual_nodes.erase(station_type)
	if _mat_dark_iron == null:
		_init_shared_materials()

	var root := Node3D.new()
	root.name = "LargeStationProp_%s" % station_type
	root.position = base_pos
	var m_main: Material = _mat_ghost if is_ghost else _mat_dark_iron
	var m_wood: Material = _mat_ghost if is_ghost else _mat_ash_wood
	var m_trim: Material = _mat_ghost if is_ghost else _mat_steel_trim

	match station_type:
		"bed_extra":
			_add_box(root, Vector3(1.55, 0.12, 0.72), Vector3(0.0, 0.28, 0.0), m_wood)
			_add_box(root, Vector3(1.55, 0.12, 0.72), Vector3(0.0, 0.96, 0.0), m_wood)
			for sx in [-0.74, 0.74]:
				for sz in [-0.32, 0.32]:
					_add_box(root, Vector3(0.06, 1.26, 0.06), Vector3(float(sx), 0.63, float(sz)), m_trim)
		"workbench_tier2":
			_add_box(root, Vector3(1.48, 0.08, 0.68), Vector3(0.0, 0.82, 0.0), m_wood)
			_add_box(root, Vector3(1.44, 0.56, 0.05), Vector3(0.0, 1.14, -0.31), m_wood)
			_add_box(root, Vector3(0.24, 0.16, 0.22), Vector3(-0.38, 0.92, 0.18), m_trim)
			for sx in [-0.66, 0.66]:
				for sz in [-0.28, 0.28]:
					_add_box(root, Vector3(0.07, 0.82, 0.07), Vector3(float(sx), 0.41, float(sz)), m_main)
		"vegetable_garden":
			_add_box(root, Vector3(1.36, 0.36, 0.68), Vector3(0.0, 0.18, 0.0), m_wood)
			_add_box(root, Vector3(1.26, 0.08, 0.58), Vector3(0.0, 0.34, 0.0), m_main)
			for ix in [-0.42, -0.14, 0.14, 0.42]:
				_add_box(root, Vector3(0.12, 0.22, 0.12), Vector3(float(ix), 0.46, 0.0), m_trim)
		"water_filter":
			_add_box(root, Vector3(0.72, 0.38, 0.56), Vector3(0.0, 0.19, 0.0), m_wood)
			_add_cyl(root, 0.24, 0.74, Vector3(-0.08, 0.75, 0.0), m_trim)
			_add_cyl(root, 0.14, 0.32, Vector3(0.24, 0.16, 0.12), m_main)
		"rain_collector":
			_add_cyl(root, 0.28, 0.86, Vector3(0.0, 0.43, 0.0), m_main)
			_add_cyl(root, 0.05, 0.48, Vector3(0.0, 1.06, 0.0), m_trim)
			_add_box(root, Vector3(0.56, 0.14, 0.48), Vector3(0.0, 1.32, 0.0), m_trim)
		"improved_stove":
			_add_box(root, Vector3(0.92, 0.72, 0.62), Vector3(0.0, 0.38, 0.0), m_main)
			_add_cyl(root, 0.08, 0.76, Vector3(0.24, 1.10, -0.16), m_trim)
			_add_box(root, Vector3(0.28, 0.14, 0.22), Vector3(0.52, 0.08, 0.14), m_wood)

	add_child(root)
	_visual_nodes[station_type] = root


func _add_box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)


func _add_cyl(parent: Node3D, rad: float, h: float, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = rad
	cm.bottom_radius = rad
	cm.height = h
	cm.radial_segments = 12
	mi.mesh = cm
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)


func step_large_stations(game_hours: float, is_raining_or_overcast: bool) -> void:
	if game_hours <= 0.0:
		return
	# 1. Thảm trồng rau (`vegetable_garden`): +2 Đồ sống (`raw_ingredients`) every 48 in-game hours when watered!
	if is_station_built("vegetable_garden"):
		var rec: Dictionary = station_states["vegetable_garden"]
		if bool(rec.get("watered", true)):
			var gh: float = float(rec.get("growth_hours", 0.0)) + game_hours
			while gh >= 48.0:
				gh -= 48.0
				var cur_buf: int = int(rec.get("harvest_ready_qty", 0))
				rec["harvest_ready_qty"] = mini(8, cur_buf + 2)
				rec["watered"] = false
				station_notification.emit(
					"Thảm trồng rau (Toa 2) đã đến kỳ thu hoạch (+2 Đồ sống)!",
					"Carriage 2 Vegetable Planter is ready to harvest (+2 Raw Food)!"
				)
			rec["growth_hours"] = gh

	# 2. Bộ hứng nước mưa (`rain_collector`): Automatically collects +2..4 Nước mưa (`rainwater_canister`) in overcast/rainy intervals!
	if is_station_built("rain_collector") and is_raining_or_overcast:
		var rrec: Dictionary = station_states["rain_collector"]
		var rh: float = float(rrec.get("rain_accum_hours", 0.0)) + game_hours
		if rh >= 6.0:
			var intervals: int = int(floor(rh / 6.0))
			rh -= float(intervals) * 6.0
			var total_added: int = 0
			for _i in range(intervals):
				total_added += _rain_rng.randi_range(2, 4)
			if inventory_system != null and total_added > 0:
				inventory_system.add_train_item("rainwater_canister", total_added)
				station_notification.emit(
					"Bộ hứng nước mưa tự động thu gom +%d Nước mưa vào kho tàu." % total_added,
					"Rainwater Collector gathered +%d Rainwater into train storage." % total_added
				)
			else:
				rrec["rain_buffered_qty"] = int(rrec.get("rain_buffered_qty", 0)) + total_added
		rrec["rain_accum_hours"] = rh


func execute_station_utility_action(station_type: String) -> Dictionary:
	if inventory_system == null or not is_station_built(station_type):
		return {"ok": false, "msg_vi": "Trạm chưa sẵn sàng.", "msg_en": "Station not ready."}
	match station_type:
		"vegetable_garden":
			var rec: Dictionary = station_states["vegetable_garden"]
			var ready_q: int = int(rec.get("harvest_ready_qty", 0))
			if ready_q > 0:
				inventory_system.add_train_item("raw_ingredients", ready_q)
				rec["harvest_ready_qty"] = 0
				# Auto-rewater if water is on hand
				if not bool(rec.get("watered", false)):
					if inventory_system.consume_any("rainwater_canister", 1) or inventory_system.consume_any("clean_water_bottle", 1):
						rec["watered"] = true
				large_stations_changed.emit()
				return {
					"ok": true,
					"msg_vi": "Đã thu hoạch +%d Đồ sống từ Thảm trồng rau Toa 2." % ready_q,
					"msg_en": "Harvested +%d Raw Food from Carriage 2 Vegetable Planter." % ready_q,
				}
			if not bool(rec.get("watered", false)):
				if inventory_system.consume_any("rainwater_canister", 1) or inventory_system.consume_any("clean_water_bottle", 1):
					rec["watered"] = true
					large_stations_changed.emit()
					return {
						"ok": true,
						"msg_vi": "Đã tưới nước cho Thảm trồng rau (Chu kỳ 48 giờ).",
						"msg_en": "Watered Vegetable Planter (48h growth cycle active).",
					}
				return {
					"ok": false,
					"msg_vi": "Cần 1 Nước mưa hoặc Nước sạch để tưới rau.",
					"msg_en": "Need 1 Rainwater or Clean Water to water planter.",
				}
			var rem_h: int = maxi(1, int(ceil(48.0 - float(rec.get("growth_hours", 0.0)))))
			return {
				"ok": true,
				"msg_vi": "Thảm trồng rau đang phát triển tốt (còn ~%d giờ để thu hoạch +2 Đồ sống)." % rem_h,
				"msg_en": "Vegetable Planter growing (~%dh until +2 Raw Food harvest)." % rem_h,
			}

		"water_filter":
			if inventory_system.consume_any("rainwater_canister", 1):
				inventory_system.add_train_item("clean_water_bottle", 1)
				large_stations_changed.emit()
				return {
					"ok": true,
					"msg_vi": "Máy lọc nước: Đã lọc 1 Nước mưa -> +1 Nước sạch (0 nhiên liệu).",
					"msg_en": "Water Filter: Purified 1 Rainwater -> +1 Clean Water (0 fuel burned).",
				}
			return {
				"ok": false,
				"msg_vi": "Không có Nước mưa chưa đun trong kho để lọc.",
				"msg_en": "No unboiled Rainwater in storage to filter.",
			}

		"rain_collector":
			var rrec: Dictionary = station_states["rain_collector"]
			var buf: int = int(rrec.get("rain_buffered_qty", 0))
			if buf > 0:
				inventory_system.add_train_item("rainwater_canister", buf)
				rrec["rain_buffered_qty"] = 0
				large_stations_changed.emit()
				return {
					"ok": true,
					"msg_vi": "Đã rút +%d Nước mưa từ Bộ hứng nước mưa." % buf,
					"msg_en": "Drained +%d Rainwater from Roof Rainwater Collector." % buf,
				}
			return {
				"ok": true,
				"msg_vi": "Bộ hứng nước mưa đang hoạt động (Tự động hứng +2–4 Nước mưa mỗi đợt mưa/âm u).",
				"msg_en": "Rainwater Collector active (Auto-collects +2–4 Rainwater during rain/overcast).",
			}
	return {"ok": false, "msg_vi": "", "msg_en": ""}


func get_station_status_summary(station_type: String, is_vi: bool = true) -> String:
	if not is_station_built(station_type):
		return ""
	match station_type:
		"vegetable_garden":
			var rec: Dictionary = station_states["vegetable_garden"]
			var q: int = int(rec.get("harvest_ready_qty", 0))
			if q > 0:
				return ("Sẵn sàng thu hoạch: +%d Đồ sống" % q) if is_vi else ("Harvest ready: +%d Raw Food" % q)
			if not bool(rec.get("watered", true)):
				return "Cần tưới nước (1 Nước)" if is_vi else "Needs watering (1 Water)"
			var rem: int = maxi(1, int(ceil(48.0 - float(rec.get("growth_hours", 0.0)))))
			return ("Đang mọc (~%d giờ nữa)" % rem) if is_vi else ("Growing (~%dh left)" % rem)
		"water_filter":
			var rw: int = int(inventory_system.get_total_qty("rainwater_canister")) if inventory_system != null else 0
			return ("Nước mưa có thể lọc: %d bình" % rw) if is_vi else ("Filterable rainwater: %d" % rw)
		"rain_collector":
			return "Tự động thu +2–4 Nước mưa khi mưa/âm u" if is_vi else "Auto +2–4 Rainwater in rain/overcast"
		"improved_stove":
			return "-50% củi đốt • +4°C nhiệt độ khoang" if is_vi else "-50% firewood • +4°C cabin heat"
		"workbench_tier2":
			return "Đã mở khóa đồ cấp 2 • -25% thời gian chế tạo" if is_vi else "Tier-2 unlocked • -25% craft time"
		"bed_extra":
			return "Giường phụ sẵn sàng • Hồi Thể lực & Vết thương băng bó" if is_vi else "Extra bunk active • Restores Stamina & Bandaged HP"
	return ""


func refresh_localized_labels() -> void:
	var is_vi: bool = TranslationServer.get_locale().begins_with("vi")
	for st_type in _station_nodes.keys():
		var st_n: Node3D = _station_nodes[st_type]
		if is_instance_valid(st_n) and LARGE_STATION_DEFS.has(st_type):
			var def: Dictionary = LARGE_STATION_DEFS[st_type]
			st_n.display_name = str(def["name_vi"] if is_vi else def["name_en"])
			st_n.description = str(def["func_vi"] if is_vi else def["func_en"])


func export_save_data() -> Dictionary:
	var saved_states: Dictionary = {}
	for st_type in station_states.keys():
		var rec: Dictionary = (station_states[st_type] as Dictionary).duplicate(true)
		# Any in-flight build when saving is finalized cleanly or skipped if not built; persist built ones cleanly
		if str(rec.get("status", "")) == "built":
			saved_states[st_type] = rec
	return {
		"version": 1,
		"stations": saved_states,
	}


func import_save_data(data: Dictionary) -> void:
	reset_for_new_game()
	if data.is_empty():
		return
	var saved_map: Dictionary = data.get("stations", {})
	for st_type_v in saved_map.keys():
		var st_type: String = str(st_type_v)
		if not LARGE_STATION_DEFS.has(st_type):
			continue
		var rec: Dictionary = (saved_map[st_type] as Dictionary).duplicate(true)
		rec["status"] = "built"
		station_states[st_type] = rec
		_spawn_completed_station_nodes(st_type)
	large_stations_changed.emit()
