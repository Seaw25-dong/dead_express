extends Node3D

# Functional Mobile-Base Construction, Translucent 3D Placement Preview & Furniture Lifecycle Manager (V0.5.3).
# Supports:
# - Free placement of all 9 craftable items on ANY valid floor across Carriages 1..7 (NO forced carriage roles).
# - Strict placement validation: floor bounds, doorway clearances, staircase landing protection,
#   overlap checks against existing furniture & permanent obstacles, and resource checks.
# - Translucent green (valid) / red (invalid) 3D placement preview before confirmation.
# - Real gameplay construction, moving, dismantling (50% material refund), repairing, and off-screen timed production.
# - Stable UIDs and full Save/Load persistence with zero duplication.

signal furniture_changed
signal station_created(station_node: Node3D)
signal station_removed(station_id: String)
signal production_ready(uid: String, item_id: String, qty: int)

const Catalog := preload("res://data/construction_catalog.gd")
const StationScript := preload("res://systems/interactable_station.gd")

const DOORWAY_CLEARANCE_M := 0.72
const FURNITURE_GAP_M := 0.22

var train_assembly: Node
var navigation: Node
var inventory: Node

# Persistent constructed furniture registry: uid -> Dictionary
var instances: Dictionary = {}
var _next_uid_num: int = 1
var _furniture_nodes: Dictionary = {}  # uid -> Node3D
var _station_nodes: Dictionary = {}    # uid -> InteractableStation

# Active translucent placement / move preview state
var preview_active: bool = false
var preview_item_id: String = ""
var preview_moving_uid: String = ""  # Non-empty when moving an existing built piece
var preview_car_id: String = "carriage_2"
var preview_floor: int = 0
var preview_x: float = 0.0
var preview_valid: bool = false
var preview_reason: String = ""
var _preview_root: Node3D
var _mat_valid: StandardMaterial3D
var _mat_invalid: StandardMaterial3D
var _mat_scaffold: StandardMaterial3D


func _ready() -> void:
	_mat_valid = StandardMaterial3D.new()
	_mat_valid.albedo_color = Color(0.28, 0.85, 0.44, 0.52)
	_mat_valid.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_valid.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	_mat_invalid = StandardMaterial3D.new()
	_mat_invalid.albedo_color = Color(0.92, 0.26, 0.22, 0.56)
	_mat_invalid.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_invalid.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	_mat_scaffold = StandardMaterial3D.new()
	_mat_scaffold.albedo_color = Color(0.84, 0.70, 0.36, 0.45)
	_mat_scaffold.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_scaffold.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED


func bind_systems(train_ref: Node, nav_ref: Node, inv_ref: Node) -> void:
	train_assembly = train_ref
	navigation = nav_ref
	inventory = inv_ref


func reset_for_new_game() -> void:
	cancel_preview()
	for uid in _furniture_nodes.keys():
		var n: Node = _furniture_nodes[uid]
		if is_instance_valid(n):
			n.queue_free()
	for uid in _station_nodes.keys():
		var st: Node = _station_nodes[uid]
		if is_instance_valid(st):
			station_removed.emit(str(st.station_id))
			st.queue_free()
	_furniture_nodes.clear()
	_station_nodes.clear()
	instances.clear()
	_next_uid_num = 1
	_sync_all_dynamic_obstacles()
	furniture_changed.emit()


# =============================================================================
# PLACEMENT VALIDATION & TRANSLUCENT 3D PREVIEW
# =============================================================================

func can_afford(item_id: String) -> bool:
	if inventory == null:
		return false
	var def: Dictionary = Catalog.get_item(item_id)
	if def.is_empty():
		return false
	var mats: Dictionary = def.get("materials", {})
	for mid in mats.keys():
		if int(inventory.get_total_qty(str(mid))) < int(mats[mid]):
			return false
	return true


func validate_placement(item_id: String, car_id: String, floor_idx: int, world_x: float, ignore_uid: String = "", check_resources: bool = true) -> Dictionary:
	var def: Dictionary = Catalog.get_item(item_id)
	if def.is_empty():
		return {"valid": false, "reason": tr("BUILD_ERR_UNKNOWN")}
	if train_assembly == null or navigation == null:
		return {"valid": false, "reason": tr("BUILD_ERR_INVALID_LOC")}

	var cinfo: Dictionary = train_assembly.get_car_info(car_id)
	if cinfo.is_empty() or not bool(cinfo.get("customizable", false)):
		return {"valid": false, "reason": tr("BUILD_ERR_NO_LOCO")}

	var rid: String = navigation.get_region_id_for_car_floor(car_id, floor_idx)
	var reg: Dictionary = navigation.get_region(rid)
	if reg.is_empty():
		return {"valid": false, "reason": tr("BUILD_ERR_INVALID_LOC")}

	var fp: Vector3 = def["footprint"]
	var half_w := fp.x * 0.5
	var x_left := world_x - half_w
	var x_right := world_x + half_w

	# 1. Floor bounds & doorway clearances
	var min_allowed := float(reg["min_x"]) + DOORWAY_CLEARANCE_M
	var max_allowed := float(reg["max_x"]) - DOORWAY_CLEARANCE_M
	if x_left < min_allowed or x_right > max_allowed:
		return {"valid": false, "reason": tr("BUILD_ERR_DOORWAY_BOUNDS")}

	# 2. Protect staircase landing zone (never permanently block vertical navigation!)
	if reg.has("stair_zone_min_x") and reg.has("stair_zone_max_x"):
		var smin := float(reg["stair_zone_min_x"])
		var smax := float(reg["stair_zone_max_x"])
		if x_right > smin and x_left < smax:
			return {"valid": false, "reason": tr("BUILD_ERR_STAIR_BLOCKED")}

	# 3. Check permanent Car 1 furniture obstacles so new builds don't clip baked furniture
	for obs in reg.get("obstacles", []):
		if x_right > float(obs["min_x"]) - 0.12 and x_left < float(obs["max_x"]) + 0.12:
			return {"valid": false, "reason": tr("BUILD_ERR_OCCUPIED")}

	# 4. Check existing constructed furniture on the same region
	for uid in instances.keys():
		if str(uid) == ignore_uid:
			continue
		var inst: Dictionary = instances[uid]
		if str(inst["region_id"]) != rid:
			continue
		var other_def: Dictionary = Catalog.get_item(str(inst["item_id"]))
		var other_hw := (other_def["footprint"] as Vector3).x * 0.5 if not other_def.is_empty() else 0.75
		var ox := float(inst["pos_x"])
		if x_right + FURNITURE_GAP_M > ox - other_hw and x_left - FURNITURE_GAP_M < ox + other_hw:
			return {"valid": false, "reason": tr("BUILD_ERR_OCCUPIED")}

	# 5. Material availability check (skipped when moving already-owned furniture)
	if check_resources and not can_afford(item_id):
		return {"valid": false, "reason": tr("BUILD_ERR_NO_MATERIALS")}

	return {"valid": true, "reason": tr("BUILD_PLACEMENT_VALID"), "region_id": rid, "floor_y": float(reg["floor_y"]), "walk_z": float(reg["walk_z"])}


func find_first_valid_x(item_id: String, car_id: String, floor_idx: int, ignore_uid: String = "") -> float:
	if navigation == null:
		return 0.0
	var rid: String = navigation.get_region_id_for_car_floor(car_id, floor_idx)
	var reg: Dictionary = navigation.get_region(rid)
	if reg.is_empty():
		return 0.0
	var min_x := float(reg["min_x"]) + DOORWAY_CLEARANCE_M + 1.0
	var max_x := float(reg["max_x"]) - DOORWAY_CLEARANCE_M - 1.0
	var x := min_x
	while x <= max_x:
		var chk := validate_placement(item_id, car_id, floor_idx, x, ignore_uid, false)
		if bool(chk["valid"]):
			return x
		x += 0.65
	return (min_x + max_x) * 0.5


func start_preview(item_id: String, car_id: String, floor_idx: int, moving_uid: String = "") -> bool:
	var def: Dictionary = Catalog.get_item(item_id)
	if def.is_empty() or navigation == null:
		return false
	cancel_preview()
	var target_car := car_id
	if target_car == "locomotive" or target_car == "":
		target_car = "carriage_2"
	preview_active = true
	preview_item_id = item_id
	preview_moving_uid = moving_uid
	preview_car_id = target_car
	preview_floor = clampi(floor_idx, 0, 1)
	preview_x = find_first_valid_x(item_id, preview_car_id, preview_floor, moving_uid)
	_rebuild_preview_mesh()
	_refresh_preview_transform()
	return true


func set_preview_target(car_id: String, floor_idx: int, world_x: float) -> void:
	if not preview_active:
		return
	if car_id != "" and car_id != "locomotive":
		preview_car_id = car_id
	preview_floor = clampi(floor_idx, 0, 1)
	preview_x = world_x
	_refresh_preview_transform()


func nudge_preview_x(delta_x: float) -> void:
	if not preview_active or navigation == null:
		return
	var rid: String = navigation.get_region_id_for_car_floor(preview_car_id, preview_floor)
	var reg: Dictionary = navigation.get_region(rid)
	if reg.is_empty():
		return
	preview_x = clampf(preview_x + delta_x, float(reg["min_x"]) + 0.4, float(reg["max_x"]) - 0.4)
	_refresh_preview_transform()


func cancel_preview() -> void:
	preview_active = false
	preview_item_id = ""
	preview_moving_uid = ""
	if _preview_root != null and is_instance_valid(_preview_root):
		_preview_root.queue_free()
	_preview_root = null


func _rebuild_preview_mesh() -> void:
	if _preview_root != null and is_instance_valid(_preview_root):
		_preview_root.queue_free()
	_preview_root = _build_furniture_prototype_mesh(preview_item_id, true)
	_preview_root.name = "BuildPreviewMesh"
	add_child(_preview_root)


func _refresh_preview_transform() -> void:
	if not preview_active or _preview_root == null:
		return
	var check := validate_placement(preview_item_id, preview_car_id, preview_floor, preview_x, preview_moving_uid, preview_moving_uid == "")
	preview_valid = bool(check["valid"])
	preview_reason = str(check["reason"])
	var rid: String = navigation.get_region_id_for_car_floor(preview_car_id, preview_floor)
	var reg: Dictionary = navigation.get_region(rid)
	if not reg.is_empty():
		var fy := float(reg["floor_y"])
		var wz := float(reg["walk_z"]) - 0.62  # Snug against rear interior wall leaving foreground walking aisle clear!
		_preview_root.position = Vector3(preview_x, fy, wz)
	var mat := _mat_valid if preview_valid else _mat_invalid
	_apply_override_recursive(_preview_root, mat)


# =============================================================================
# CONSTRUCTION, MOVE, DISMANTLE, REPAIR & TIMED PRODUCTION
# =============================================================================

func confirm_preview_and_begin_build() -> Dictionary:
	if not preview_active:
		return {"ok": false, "reason": "No active preview"}
	var is_move := (preview_moving_uid != "")
	var check := validate_placement(preview_item_id, preview_car_id, preview_floor, preview_x, preview_moving_uid, not is_move)
	if not bool(check["valid"]):
		return {"ok": false, "reason": str(check["reason"])}

	var rid := str(check["region_id"])
	var fy := float(check["floor_y"])
	var wz := float(check["walk_z"])
	var item_id := preview_item_id
	var px := preview_x
	var car_id := preview_car_id
	var fl := preview_floor

	if is_move:
		var uid := preview_moving_uid
		cancel_preview()
		return _relocate_existing_furniture(uid, car_id, fl, rid, px, fy, wz)

	# Consume exact materials ONCE on build confirmation (refunded if cancelled before completion!)
	var def: Dictionary = Catalog.get_item(item_id)
	var mats: Dictionary = def.get("materials", {})
	var reserved: Dictionary = {}
	for mid in mats.keys():
		var need := int(mats[mid])
		if not inventory.consume_any(str(mid), need):
			# Rollback any partial deduction
			for rk in reserved.keys():
				inventory.add_train_item(str(rk), int(reserved[rk]))
			return {"ok": false, "reason": tr("BUILD_ERR_NO_MATERIALS")}
		reserved[str(mid)] = need

	var uid := "furn_%d" % _next_uid_num
	_next_uid_num += 1
	var rec := {
		"uid": uid,
		"item_id": item_id,
		"car_id": car_id,
		"floor": fl,
		"region_id": rid,
		"pos_x": px,
		"floor_y": fy,
		"walk_z": wz,
		"status": "building",  # "building" -> "completed"
		"upgrade_level": 1,
		"generator_on": true,
		"durability": float(def.get("max_durability", 100.0)),
		"reserved_materials": reserved,
		"prod_hours": 0.0,
		"prod_buffered": 0,
	}
	instances[uid] = rec
	_spawn_furniture_visual(uid)
	cancel_preview()
	_sync_all_dynamic_obstacles()
	furniture_changed.emit()
	return {"ok": true, "mode": "build", "uid": uid, "record": rec}


func complete_build(uid: String) -> Dictionary:
	if not instances.has(uid):
		return {"ok": false}
	var rec: Dictionary = instances[uid]
	if str(rec["status"]) == "completed":
		return {"ok": false}  # Never double-complete
	rec["status"] = "completed"
	rec["reserved_materials"] = {}
	_spawn_furniture_visual(uid)
	_spawn_furniture_station(uid)
	_sync_all_dynamic_obstacles()
	furniture_changed.emit()
	return {"ok": true, "uid": uid, "record": rec}


func cancel_build(uid: String) -> bool:
	if not instances.has(uid):
		return false
	var rec: Dictionary = instances[uid]
	if str(rec["status"]) != "building":
		return false
	# Refund reserved materials exactly once
	var res: Dictionary = rec.get("reserved_materials", {})
	if inventory != null:
		for mid in res.keys():
			inventory.add_train_item(str(mid), int(res[mid]))
	rec["reserved_materials"] = {}
	_remove_furniture_nodes(uid)
	instances.erase(uid)
	_sync_all_dynamic_obstacles()
	furniture_changed.emit()
	return true


func _relocate_existing_furniture(uid: String, car_id: String, fl: int, rid: String, px: float, fy: float, wz: float) -> Dictionary:
	if not instances.has(uid):
		return {"ok": false, "reason": "Missing object"}
	var rec: Dictionary = instances[uid]
	rec["car_id"] = car_id
	rec["floor"] = fl
	rec["region_id"] = rid
	rec["pos_x"] = px
	rec["floor_y"] = fy
	rec["walk_z"] = wz
	_spawn_furniture_visual(uid)
	if str(rec["status"]) == "completed":
		_spawn_furniture_station(uid)
	_sync_all_dynamic_obstacles()
	furniture_changed.emit()
	return {"ok": true, "mode": "move", "uid": uid, "record": rec}


func dismantle_furniture(uid: String) -> Dictionary:
	if not instances.has(uid):
		return {"ok": false, "recovered": {}}
	var rec: Dictionary = instances[uid]
	var def: Dictionary = Catalog.get_item(str(rec["item_id"]))
	var recovered: Dictionary = {}
	var mats: Dictionary = def.get("materials", {})
	for mid in mats.keys():
		var back := maxi(1, int(ceil(float(mats[mid]) * 0.5)))
		if inventory != null:
			inventory.add_train_item(str(mid), back)
		recovered[str(mid)] = back
	_remove_furniture_nodes(uid)
	instances.erase(uid)
	_sync_all_dynamic_obstacles()
	furniture_changed.emit()
	return {"ok": true, "item_id": str(rec["item_id"]), "recovered": recovered}


func repair_furniture(uid: String) -> bool:
	if not instances.has(uid):
		return false
	var rec: Dictionary = instances[uid]
	var def: Dictionary = Catalog.get_item(str(rec["item_id"]))
	var lv := int(rec.get("upgrade_level", 1))
	var max_d := float(def.get("max_durability_lv2", 150.0)) if lv >= 2 else float(def.get("max_durability", 100.0))
	rec["durability"] = max_d
	furniture_changed.emit()
	return true


func can_upgrade_furniture(uid: String) -> Dictionary:
	if not instances.has(uid):
		return {"ok": false, "reason": tr("BUILD_ERR_UNKNOWN")}
	var rec: Dictionary = instances[uid]
	if str(rec.get("status", "")) != "completed":
		return {"ok": false, "reason": tr("BUILD_PROD_GROWING")}
	var def: Dictionary = Catalog.get_item(str(rec["item_id"]))
	var max_lv := int(def.get("max_level", 2))
	if int(rec.get("upgrade_level", 1)) >= max_lv:
		return {"ok": false, "reason": tr("BUILD_ERR_MAX_LEVEL")}
	var mats: Dictionary = def.get("upgrade_materials", {"scrap_materials": 2, "mechanical_parts": 1})
	if inventory != null:
		for mid in mats.keys():
			if int(inventory.get_total_qty(str(mid))) < int(mats[mid]):
				return {"ok": false, "reason": tr("BUILD_ERR_NO_MATERIALS")}
	return {"ok": true, "materials": mats}


func upgrade_furniture(uid: String) -> Dictionary:
	var chk := can_upgrade_furniture(uid)
	if not bool(chk.get("ok", false)):
		return chk
	var rec: Dictionary = instances[uid]
	var def: Dictionary = Catalog.get_item(str(rec["item_id"]))
	var mats: Dictionary = chk.get("materials", {})
	var spent: Dictionary = {}
	if inventory != null:
		for mid in mats.keys():
			var need := int(mats[mid])
			if not inventory.consume_any(str(mid), need):
				for rk in spent.keys():
					inventory.add_train_item(str(rk), int(spent[rk]))
				return {"ok": false, "reason": tr("BUILD_ERR_NO_MATERIALS")}
			spent[str(mid)] = need
	rec["upgrade_level"] = 2
	rec["durability"] = float(def.get("max_durability_lv2", 150.0))
	_spawn_furniture_visual(uid)
	_spawn_furniture_station(uid)
	furniture_changed.emit()
	return {"ok": true, "uid": uid, "level": 2, "item_id": str(rec["item_id"])}


func toggle_generator(uid: String) -> bool:
	if not instances.has(uid):
		return false
	var rec: Dictionary = instances[uid]
	var next_on := not bool(rec.get("generator_on", true))
	rec["generator_on"] = next_on
	furniture_changed.emit()
	return next_on


func set_all_generators_enabled(enabled: bool) -> void:
	var changed := false
	for uid in instances.keys():
		var rec: Dictionary = instances[uid]
		if str(rec.get("item_id", "")) == "generator":
			if bool(rec.get("generator_on", true)) != enabled:
				rec["generator_on"] = enabled
				changed = true
	if changed:
		furniture_changed.emit()


func get_carriage_barricade_hp(car_id: String) -> float:
	var hp := 0.0
	for uid in instances.keys():
		var rec: Dictionary = instances[uid]
		if str(rec.get("car_id", "")) == car_id and str(rec.get("item_id", "")) == "window_barricade" and str(rec.get("status", "")) == "completed":
			hp += maxf(0.0, float(rec.get("durability", 0.0)))
	return hp


func damage_carriage_barricades(car_id: String, dmg: float) -> float:
	# Absorbs zombie breach damage across built window_barricade units in car_id; returns remaining unabsorbed damage.
	var rem := maxf(0.0, dmg)
	var changed := false
	for uid in instances.keys():
		if rem <= 0.01:
			break
		var rec: Dictionary = instances[uid]
		if str(rec.get("car_id", "")) == car_id and str(rec.get("item_id", "")) == "window_barricade" and str(rec.get("status", "")) == "completed":
			var cur := float(rec.get("durability", 0.0))
			if cur > 0.0:
				var take := minf(cur, rem)
				rec["durability"] = maxf(0.0, cur - take)
				rem -= take
				changed = true
	if changed:
		furniture_changed.emit()
	return rem


func collect_production(uid: String) -> Dictionary:
	if not instances.has(uid) or inventory == null:
		return {"ok": false, "qty": 0}
	var rec: Dictionary = instances[uid]
	var buffered := int(rec.get("prod_buffered", 0))
	if buffered <= 0:
		return {"ok": false, "qty": 0}
	var def: Dictionary = Catalog.get_item(str(rec["item_id"]))
	var prod: Dictionary = def.get("production", {})
	var out_item := str(prod.get("item_id", ""))
	if out_item == "":
		return {"ok": false, "qty": 0}
	rec["prod_buffered"] = 0
	inventory.add_train_item(out_item, buffered)
	furniture_changed.emit()
	return {"ok": true, "item_id": out_item, "qty": buffered}


func step_production(game_hours: float, efficiency_mult: float = 1.0, planter_bonus_qty: int = 0) -> void:
	# Runs continuously for ALL carriages including off-screen ones (Section 20 + V0.6.0 Lv.2 & Overload scaling!)
	if game_hours <= 0.0:
		return
	var eff_hours := game_hours * clampf(efficiency_mult, 0.1, 2.0)
	for uid in instances.keys():
		var rec: Dictionary = instances[uid]
		if str(rec["status"]) != "completed":
			continue
		var item_id := str(rec["item_id"])
		var lv := int(rec.get("upgrade_level", 1))
		var def: Dictionary = Catalog.get_item(item_id)
		var prod: Dictionary = def.get("production", {})
		if prod.is_empty():
			continue
		var max_buf := int(prod.get("max_buffered_lv2", prod.get("max_buffered", 3))) if lv >= 2 else int(prod.get("max_buffered", 3))
		if int(rec.get("prod_buffered", 0)) >= max_buf:
			continue
		var interval := maxf(0.5, float(prod.get("interval_lv2", prod.get("interval_hours", 6.0))) if lv >= 2 else float(prod.get("interval_hours", 6.0)))
		var acc := float(rec.get("prod_hours", 0.0)) + eff_hours
		while acc >= interval and int(rec.get("prod_buffered", 0)) < max_buf:
			acc -= interval
			var base_q := int(prod.get("qty_lv2", prod.get("qty", 1))) if lv >= 2 else int(prod.get("qty", 1))
			var bonus_q := planter_bonus_qty if item_id == "vegetable_planter" else 0
			var add_q := base_q + bonus_q
			rec["prod_buffered"] = mini(max_buf, int(rec.get("prod_buffered", 0)) + add_q)
			production_ready.emit(str(uid), str(prod["item_id"]), int(rec["prod_buffered"]))
		rec["prod_hours"] = acc


func get_total_storage_bonus() -> int:
	var bonus := 0
	for uid in instances.keys():
		var rec: Dictionary = instances[uid]
		if str(rec["status"]) == "completed":
			var def: Dictionary = Catalog.get_item(str(rec["item_id"]))
			var lv := int(rec.get("upgrade_level", 1))
			if lv >= 2 and def.has("storage_bonus_lv2"):
				bonus += int(def["storage_bonus_lv2"])
			else:
				bonus += int(def.get("storage_bonus", 0))
	return bonus


func get_active_tasks_by_car() -> Dictionary:
	var counts: Dictionary = {}
	for uid in instances.keys():
		var rec: Dictionary = instances[uid]
		var cid := str(rec["car_id"])
		if str(rec["status"]) == "building" or int(rec.get("prod_buffered", 0)) > 0:
			counts[cid] = int(counts.get(cid, 0)) + 1
	return counts


func get_furniture_by_station_id(station_id: String) -> Dictionary:
	if not station_id.begins_with("built_"):
		return {}
	var uid := station_id.substr(6)
	return instances.get(uid, {})


# =============================================================================
# VISUAL PROTOTYPE BUILDER (TEMPORARY 3D GEOMETRY MATCHING REFERENCES/)
# =============================================================================

func _spawn_furniture_visual(uid: String) -> void:
	if _furniture_nodes.has(uid):
		var old: Node = _furniture_nodes[uid]
		if is_instance_valid(old):
			old.queue_free()
	var rec: Dictionary = instances[uid]
	var is_building := (str(rec["status"]) == "building")
	var node := _build_furniture_prototype_mesh(str(rec["item_id"]), is_building)
	node.name = "Built_%s_%s" % [str(rec["item_id"]), uid]
	node.set_meta("is_temporary_prototype", true)
	node.position = Vector3(float(rec["pos_x"]), float(rec["floor_y"]), float(rec["walk_z"]) - 0.62)
	if is_building:
		_apply_override_recursive(node, _mat_scaffold)
	add_child(node)
	_furniture_nodes[uid] = node


func _spawn_furniture_station(uid: String) -> void:
	if _station_nodes.has(uid):
		var old_st: Node = _station_nodes[uid]
		if is_instance_valid(old_st):
			station_removed.emit(str(old_st.station_id))
			old_st.queue_free()
	var rec: Dictionary = instances[uid]
	var item_id := str(rec["item_id"])
	var def: Dictionary = Catalog.get_item(item_id)
	var fp: Vector3 = def["footprint"]
	var px := float(rec["pos_x"])
	var fy := float(rec["floor_y"])
	var wz := float(rec["walk_z"])

	var acts: Array = (def.get("actions", []) as Array).duplicate()
	if int(rec.get("upgrade_level", 1)) < int(def.get("max_level", 2)):
		acts.append("Upgrade Furniture")
	acts.append("Move Furniture")
	acts.append("Repair Furniture")
	acts.append("Dismantle Furniture")

	var st := StationScript.new()
	var cfg := {
		"id": "built_" + uid,
		"name": "FURN_" + item_id.to_upper(),
		"short_label": "FURN_" + item_id.to_upper(),
		"icon": str(def.get("icon", "craft")),
		"car_id": str(rec["car_id"]),
		"region_id": str(rec["region_id"]),
		"floor": int(rec["floor"]),
		"category": str(def.get("category", "utility")),
		"description": "FURN_DESC_" + item_id.to_upper(),
		"actions": acts,
		"position": Vector3(px, fy + fp.y * 0.5, wz - 0.62),
		"hitbox_size": Vector3(fp.x, fp.y, fp.z + 0.35),
		"marker_offset": Vector3(0.0, fp.y * 0.55 + 0.25, 0.55),
		"approach_point": Vector3(px, fy, wz),
		"action_point": Vector3(px, fy, wz - 0.08),
		"exit_point": Vector3(px, fy, wz),
		"facing_yaw": PI * 0.92,
	}
	if item_id == "bed":
		cfg["sleep_point"] = Vector3(px, fy + 0.42, wz - 0.58)
		cfg["facing_yaw"] = PI * 0.5
	st.setup(cfg)
	st.set_meta("built_uid", uid)
	st.set_meta("built_item_id", item_id)
	add_child(st)
	_station_nodes[uid] = st
	if navigation != null:
		navigation.register_station_waypoint(str(st.station_id), st.approach_point, str(rec["region_id"]))
	station_created.emit(st)


func _remove_furniture_nodes(uid: String) -> void:
	if _furniture_nodes.has(uid):
		var n: Node = _furniture_nodes[uid]
		if is_instance_valid(n):
			n.queue_free()
		_furniture_nodes.erase(uid)
	if _station_nodes.has(uid):
		var st: Node = _station_nodes[uid]
		if is_instance_valid(st):
			station_removed.emit(str(st.station_id))
			st.queue_free()
		_station_nodes.erase(uid)


func _sync_all_dynamic_obstacles() -> void:
	if navigation == null:
		return
	var by_reg: Dictionary = {}
	for uid in instances.keys():
		var rec: Dictionary = instances[uid]
		var rid := str(rec["region_id"])
		if not by_reg.has(rid):
			by_reg[rid] = []
		var def: Dictionary = Catalog.get_item(str(rec["item_id"]))
		var hw := (def["footprint"] as Vector3).x * 0.5 if not def.is_empty() else 0.75
		var wz := float(rec["walk_z"])
		(by_reg[rid] as Array).append({
			"min_x": float(rec["pos_x"]) - hw,
			"max_x": float(rec["pos_x"]) + hw,
			"avoid_z": wz + 0.16,
		})
	for rid in navigation.regions.keys():
		navigation.set_dynamic_obstacles(str(rid), by_reg.get(str(rid), []))


func _build_furniture_prototype_mesh(item_id: String, _is_preview: bool) -> Node3D:
	var r := Node3D.new()
	var def: Dictionary = Catalog.get_item(item_id)
	var fp: Vector3 = def.get("footprint", Vector3(1.5, 1.1, 0.7))

	var m_rust := _mk_mat(Color(0.42, 0.30, 0.22), 0.45, 0.84)
	var m_dark := _mk_mat(Color(0.20, 0.21, 0.22), 0.55, 0.78)
	var m_wood := _mk_mat(Color(0.40, 0.31, 0.22), 0.05, 0.90)
	var m_white := _mk_mat(Color(0.66, 0.65, 0.62), 0.18, 0.82)
	var m_red := _mk_mat(Color(0.56, 0.18, 0.16), 0.35, 0.80)
	var m_blue := _mk_mat(Color(0.18, 0.38, 0.58), 0.25, 0.78)
	var m_green := _mk_mat(Color(0.22, 0.44, 0.24), 0.08, 0.88)
	var m_teal := _mk_mat(Color(0.24, 0.46, 0.40), 0.40, 0.80)
	var m_cloth := _mk_mat(Color(0.44, 0.39, 0.34), 0.02, 0.96)

	match item_id:
		"bed":
			_box(r, Vector3(fp.x, 0.10, fp.z), Vector3(0, 0.30, 0), m_dark)
			_box(r, Vector3(fp.x - 0.12, 0.22, fp.z - 0.08), Vector3(0, 0.46, 0), m_cloth)
			_box(r, Vector3(0.08, 0.82, fp.z), Vector3(-fp.x * 0.46, 0.41, 0), m_dark)
			_box(r, Vector3(0.08, 0.58, fp.z), Vector3(fp.x * 0.46, 0.29, 0), m_dark)
		"water_purifier":
			_cyl(r, 0.28, 0.86, Vector3(-0.34, 0.43, 0.08), m_dark)
			_cyl(r, 0.28, 0.86, Vector3(0.34, 0.43, 0.08), m_blue)
			_box(r, Vector3(1.15, 0.46, 0.34), Vector3(0, 1.05, -0.14), m_white)
		"vegetable_planter":
			_box(r, Vector3(fp.x, 0.44, fp.z), Vector3(0, 0.22, 0), m_wood)
			_box(r, Vector3(fp.x - 0.12, 0.08, fp.z - 0.12), Vector3(0, 0.46, 0), m_blue)
			for gx in [-0.55, -0.18, 0.18, 0.55]:
				_box(r, Vector3(0.18, 0.38, 0.18), Vector3(gx, 0.68, 0), m_green)
		"storage_shelf":
			for px in [-fp.x * 0.45, fp.x * 0.45]:
				for pz in [-fp.z * 0.42, fp.z * 0.42]:
					_box(r, Vector3(0.06, fp.y, 0.06), Vector3(px, fp.y * 0.5, pz), m_red)
			for sy in [0.16, 0.56, 1.00, 1.44]:
				_box(r, Vector3(fp.x, 0.05, fp.z), Vector3(0, sy, 0), m_wood)
			_box(r, Vector3(0.86, 0.30, 0.48), Vector3(0, 0.74, 0), m_wood)
			_box(r, Vector3(0.62, 0.26, 0.42), Vector3(0.12, 1.16, 0), m_wood)
		"cooking_stove":
			_box(r, Vector3(0.86, 0.90, 0.66), Vector3(0.20, 0.45, 0), m_white)
			_box(r, Vector3(0.58, 0.32, 0.04), Vector3(0.20, 0.48, 0.33), m_dark)
			_cyl(r, 0.20, 0.64, Vector3(-0.46, 0.32, 0.04), m_rust)
			_cyl(r, 0.14, 0.16, Vector3(0.16, 0.98, 0.0), m_dark)
		"generator":
			_box(r, Vector3(1.18, 0.76, 0.62), Vector3(0, 0.52, 0), m_dark)
			_box(r, Vector3(1.12, 0.16, 0.58), Vector3(0, 0.92, 0), m_red)
			_cyl(r, 0.22, 0.14, Vector3(-0.48, 0.22, 0.32), m_dark)
		"medical_station":
			_box(r, Vector3(fp.x, 0.82, fp.z), Vector3(0, 0.41, 0), m_dark)
			_box(r, Vector3(0.42, 0.32, 0.30), Vector3(-0.42, 0.98, 0), m_green)
			_box(r, Vector3(0.54, 0.36, 0.32), Vector3(0.22, 1.00, 0), m_white)
		"mechanical_workbench":
			_box(r, Vector3(fp.x, 0.84, fp.z), Vector3(0, 0.42, 0), m_teal)
			_box(r, Vector3(fp.x, 0.08, fp.z), Vector3(0, 0.86, 0), m_wood)
			_box(r, Vector3(fp.x, 0.56, 0.18), Vector3(0, 1.18, -fp.z * 0.36), m_teal)
			_cyl(r, 0.14, 0.72, Vector3(-fp.x * 0.46, 0.36, 0.12), m_rust)
		"window_barricade":
			for py in [0.38, 0.74, 1.10]:
				_box(r, Vector3(fp.x, 0.16, 0.08), Vector3(0, py, -0.06), m_wood)
			_box(r, Vector3(0.14, fp.y, 0.10), Vector3(-fp.x * 0.34, fp.y * 0.5, 0.02), m_dark)
			_box(r, Vector3(0.14, fp.y, 0.10), Vector3(fp.x * 0.34, fp.y * 0.5, 0.02), m_dark)
		_:
			# basic_workbench
			_box(r, Vector3(fp.x, 0.10, fp.z), Vector3(0, 0.82, 0), m_rust)
			for lx in [-fp.x * 0.44, fp.x * 0.44]:
				_box(r, Vector3(0.10, 0.82, fp.z * 0.86), Vector3(lx, 0.41, 0), m_rust)
			_box(r, Vector3(fp.x * 0.92, 0.46, 0.10), Vector3(0, 1.08, -fp.z * 0.42), m_rust)
	return r


func _mk_mat(col: Color, met: float, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.metallic = met
	m.roughness = rough
	return m


func _box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


func _cyl(parent: Node3D, rad: float, h: float, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = rad
	cm.bottom_radius = rad
	cm.height = h
	cm.radial_segments = 10
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


func _apply_override_recursive(node: Node, mat: Material) -> void:
	if node is MeshInstance3D:
		(node as MeshInstance3D).material_override = mat
	for c in node.get_children():
		_apply_override_recursive(c, mat)


# =============================================================================
# SAVE & LOAD PERSISTENCE (STABLE UIDS — ZERO DUPLICATION)
# =============================================================================

func export_save_data() -> Dictionary:
	return {
		"next_uid_num": _next_uid_num,
		"instances": instances.duplicate(true),
	}


func import_save_data(data: Dictionary) -> void:
	reset_for_new_game()
	if data.is_empty():
		return
	_next_uid_num = maxi(1, int(data.get("next_uid_num", 1)))
	var saved_inst: Dictionary = data.get("instances", {})
	for uid in saved_inst.keys():
		var rec: Dictionary = (saved_inst[uid] as Dictionary).duplicate(true)
		var item_id := str(rec.get("item_id", ""))
		if Catalog.get_item(item_id).is_empty():
			continue
		# Auto-reconcile any interrupted build safely so reload never leaves an orphaned unreachable scaffold
		if str(rec.get("status", "completed")) == "building":
			rec["status"] = "completed"
			rec["reserved_materials"] = {}
		instances[str(uid)] = rec
		_spawn_furniture_visual(str(uid))
		_spawn_furniture_station(str(uid))
	_sync_all_dynamic_obstacles()
	furniture_changed.emit()
