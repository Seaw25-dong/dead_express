extends Node

# Persistent shared train inventory & individual survivor inventory for DEAD EXPRESS V0.4.0.
# All displayed HUD resources come directly from this persistent data.

signal inventory_changed

const ItemDB := preload("res://data/item_database.gd")

var train_storage: Dictionary = {}       # item_id -> int qty
var personal_inventory: Dictionary = {}  # item_id -> int qty
var bonus_storage_capacity: int = 0      # Expanded by built Industrial Storage Shelves (+25 each)
const BASE_TRAIN_STORAGE_CAPACITY := 120


func get_train_storage_capacity() -> int:
	return BASE_TRAIN_STORAGE_CAPACITY + bonus_storage_capacity


func get_train_total_units() -> int:
	var tot := 0
	for k in train_storage.keys():
		tot += maxi(0, int(train_storage[k]))
	return tot


func set_bonus_storage_capacity(bonus: int) -> void:
	bonus_storage_capacity = maxi(0, bonus)
	inventory_changed.emit()


func reset_for_new_game(profile: Resource) -> void:
	train_storage = {
		"raw_ingredients": 10,
		"cooked_meal": 2,
		"canned_ration": 4,
		"clean_water_bottle": 8,
		"rainwater_canister": 6,
		"firewood_fuel": 8,
		"field_medkit": 4,
		"bandage": 3,
		"antibiotics": 2,
		"surgical_alcohol": 2,
		"painkillers": 2,
		"herbal_tea": 2,
		"diesel_jerrycan": 3,
		"mechanical_parts": 10,
		"scrap_materials": 12,
		"construction_materials": 4,
		"electrical_components": 3,
		"radio_parts": 1,
		"seeds": 2,
		"backpack": 1,
		"flashlight": 1,
		"empty_jerrycan": 1,
	}
	personal_inventory.clear()
	if profile != null:
		for item in profile.starting_personal_items:
			add_personal_item(str(item["id"]), int(item["qty"]), float(profile.carrying_capacity_kg))
		# Tomasz starts with an onboard mechanical tool kit; Elena starts with extra clean water & medkit
		if str(profile.id) == "tomasz_kowalski":
			train_storage["mechanical_tools"] = 1
		if float(profile.supply_management_multiplier) > 1.1:
			train_storage["clean_water_bottle"] += 2
			train_storage["field_medkit"] += 1
	inventory_changed.emit()


func get_train_qty(item_id: String) -> int:
	return int(train_storage.get(item_id, 0))


func get_personal_qty(item_id: String) -> int:
	return int(personal_inventory.get(item_id, 0))


func get_total_qty(item_id: String) -> int:
	return int(train_storage.get(item_id, 0)) + int(personal_inventory.get(item_id, 0))


func get_category_total(category: String) -> int:
	var total := 0
	for item_id in ItemDB.ITEMS.keys():
		var def: Dictionary = ItemDB.ITEMS[item_id]
		if str(def.get("category")) == category:
			total += get_total_qty(str(item_id))
	return total


func get_personal_weight_kg() -> float:
	var w := 0.0
	for item_id in personal_inventory.keys():
		var def: Dictionary = ItemDB.get_item(str(item_id))
		w += float(def.get("weight", 0.5)) * float(personal_inventory[item_id])
	return w


func add_train_item(item_id: String, qty: int) -> void:
	if qty <= 0 or not ItemDB.ITEMS.has(item_id):
		return
	train_storage[item_id] = int(train_storage.get(item_id, 0)) + qty
	inventory_changed.emit()


func remove_train_item(item_id: String, qty: int) -> bool:
	if qty <= 0:
		return false
	var have := int(train_storage.get(item_id, 0))
	if have <= 0:
		return false
	var take := mini(have, qty)
	train_storage[item_id] = have - take
	if int(train_storage[item_id]) <= 0:
		train_storage.erase(item_id)
	inventory_changed.emit()
	return true


func add_personal_item(item_id: String, qty: int, max_capacity_kg: float = 20.0) -> bool:
	if qty <= 0 or not ItemDB.ITEMS.has(item_id):
		return false
	var def: Dictionary = ItemDB.get_item(item_id)
	var add_w := float(def.get("weight", 0.5)) * float(qty)
	if get_personal_weight_kg() + add_w > max_capacity_kg + 0.01:
		return false
	personal_inventory[item_id] = int(personal_inventory.get(item_id, 0)) + qty
	inventory_changed.emit()
	return true


func transfer_to_personal(item_id: String, qty: int, max_capacity_kg: float) -> bool:
	if int(train_storage.get(item_id, 0)) < qty:
		return false
	if not add_personal_item(item_id, qty, max_capacity_kg):
		return false
	train_storage[item_id] = int(train_storage[item_id]) - qty
	if int(train_storage[item_id]) <= 0:
		train_storage.erase(item_id)
	inventory_changed.emit()
	return true


func transfer_to_train(item_id: String, qty: int) -> bool:
	if int(personal_inventory.get(item_id, 0)) < qty:
		return false
	personal_inventory[item_id] = int(personal_inventory[item_id]) - qty
	if int(personal_inventory[item_id]) <= 0:
		personal_inventory.erase(item_id)
	add_train_item(item_id, qty)
	return true


func consume_any(item_id: String, qty: int) -> bool:
	if get_total_qty(item_id) < qty:
		return false
	var rem := qty
	# Consume from personal inventory first, then shared train storage
	var p_have := int(personal_inventory.get(item_id, 0))
	if p_have > 0:
		var take := mini(p_have, rem)
		personal_inventory[item_id] = p_have - take
		if int(personal_inventory[item_id]) <= 0:
			personal_inventory.erase(item_id)
		rem -= take
	if rem > 0:
		var t_have := int(train_storage.get(item_id, 0))
		train_storage[item_id] = maxi(0, t_have - rem)
		if int(train_storage[item_id]) <= 0:
			train_storage.erase(item_id)
	inventory_changed.emit()
	return true


func can_craft_recipe(recipe_id: String, profile: Resource) -> bool:
	var rec: Dictionary = ItemDB.get_recipe(recipe_id)
	if rec.is_empty():
		return false
	var inputs: Dictionary = _scaled_recipe_inputs(rec, profile)
	for iid in inputs.keys():
		if get_total_qty(str(iid)) < int(inputs[iid]):
			return false
	return true


func execute_recipe(recipe_id: String, profile: Resource) -> Dictionary:
	var rec: Dictionary = ItemDB.get_recipe(recipe_id)
	if rec.is_empty() or not can_craft_recipe(recipe_id, profile):
		return {"ok": false, "message": "Insufficient materials."}
	var inputs: Dictionary = _scaled_recipe_inputs(rec, profile)
	for iid in inputs.keys():
		consume_any(str(iid), int(inputs[iid]))
	var outputs: Dictionary = rec.get("outputs", {})
	var bonus_added := 0
	for oid in outputs.keys():
		var qty := int(outputs[oid])
		# Tomasz's Resourceful trait yields extra mechanical parts on workbench fabrication
		if recipe_id == "craft_parts" and profile != null and float(profile.salvage_efficiency_bonus) >= 0.25:
			qty += 1
			bonus_added += 1
		add_train_item(str(oid), qty)
	return {
		"ok": true,
		"outputs": outputs,
		"bonus": bonus_added,
	}


func _scaled_recipe_inputs(rec: Dictionary, profile: Resource) -> Dictionary:
	var raw_inputs: Dictionary = rec.get("inputs", {})
	var out: Dictionary = {}
	for iid in raw_inputs.keys():
		var base_qty := int(raw_inputs[iid])
		# Elena's Experienced Cook trait (-25% meal ingredients): 2 raw_ingredients -> 1!
		if str(rec.get("id")) == "cook_hot_meal" and str(iid) == "raw_ingredients" and profile != null:
			var scaled := int(round(float(base_qty) * float(profile.cook_ingredient_multiplier)))
			if float(profile.cook_ingredient_multiplier) <= 0.80:
				scaled = maxi(1, base_qty - 1)
			out[iid] = maxi(1, scaled)
		else:
			out[iid] = base_qty
	return out


func export_save_data() -> Dictionary:
	return {
		"train_storage": train_storage.duplicate(true),
		"personal_inventory": personal_inventory.duplicate(true),
	}


func import_save_data(data: Dictionary) -> void:
	if data.is_empty():
		return
	if typeof(data.get("train_storage")) == TYPE_DICTIONARY:
		train_storage = data["train_storage"].duplicate(true)
	if typeof(data.get("personal_inventory")) == TYPE_DICTIONARY:
		personal_inventory = data["personal_inventory"].duplicate(true)
	inventory_changed.emit()
