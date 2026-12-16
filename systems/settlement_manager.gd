extends Node

# Early Long-Term Settlement Preparation System for DEAD EXPRESS V0.5.0.
# Tracks all 10 configurable settlement requirements and strictly distinguishes
# resources available for immediate survival (InventorySystem) from resources
# explicitly reserved for future settlement construction (reserved_items).
# Viewing progress NEVER consumes any resources.

signal settlement_changed

const BalanceScript := preload("res://data/journey_balance.gd")
const ItemDB := preload("res://data/item_database.gd")

var reserved_items: Dictionary = {}  # item_id -> int qty reserved for settlement
var active_survivor_count: int = 1
var suitable_site_found: bool = false


func reset_for_new_game() -> void:
	reserved_items.clear()
	active_survivor_count = 1
	suitable_site_found = false
	settlement_changed.emit()


func get_days_remaining(current_day: int) -> int:
	return maxi(0, 100 - current_day)


func get_reserved_qty(item_id: String) -> int:
	return maxi(0, int(reserved_items.get(item_id, 0)))


func reserve_from_inventory(item_id: String, qty: int, inv: Node) -> bool:
	if qty <= 0 or inv == null or not ItemDB.ITEMS.has(item_id):
		return false
	if int(inv.get_total_qty(item_id)) < qty:
		return false
	if not inv.consume_any(item_id, qty):
		return false
	reserved_items[item_id] = int(reserved_items.get(item_id, 0)) + qty
	settlement_changed.emit()
	return true


func unreserve_to_inventory(item_id: String, qty: int, inv: Node) -> bool:
	if qty <= 0 or inv == null:
		return false
	var have := get_reserved_qty(item_id)
	if have < qty:
		return false
	reserved_items[item_id] = have - qty
	if int(reserved_items[item_id]) <= 0:
		reserved_items.erase(item_id)
	inv.add_train_item(item_id, qty)
	settlement_changed.emit()
	return true


func get_requirement_progress(inv: Node) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for req in BalanceScript.SETTLEMENT_REQUIREMENTS:
		var rid := str(req["id"])
		var target := int(req["target"])
		var planned := bool(req.get("planned_future", false))
		var item_ids: Array = req.get("item_ids", [])
		var reserved_total := 0
		var available_onboard := 0

		if rid == "survivors":
			reserved_total = active_survivor_count
			available_onboard = active_survivor_count
		elif rid == "settlement_site":
			reserved_total = 1 if suitable_site_found else 0
			available_onboard = reserved_total
		else:
			for iid in item_ids:
				var sid := str(iid)
				reserved_total += get_reserved_qty(sid)
				if inv != null:
					available_onboard += int(inv.get_total_qty(sid))

		out.append({
			"id": rid,
			"tr_key": str(req["tr_key"]),
			"target": target,
			"reserved": reserved_total,
			"available_onboard": available_onboard,
			"item_ids": item_ids,
			"planned_future": planned,
			"note_key": str(req.get("note_key", "")),
			"pct": clampf(float(reserved_total) / maxf(1.0, float(target)), 0.0, 1.0),
		})
	return out


func get_overall_readiness_pct(inv: Node) -> float:
	var rows := get_requirement_progress(inv)
	if rows.is_empty():
		return 0.0
	var acc := 0.0
	for r in rows:
		acc += float(r["pct"])
	return (acc / float(rows.size())) * 100.0


func export_save_data() -> Dictionary:
	return {
		"reserved_items": reserved_items.duplicate(true),
		"active_survivor_count": active_survivor_count,
		"suitable_site_found": suitable_site_found,
	}


func import_save_data(data: Dictionary) -> void:
	reset_for_new_game()
	if data.is_empty():
		return
	if typeof(data.get("reserved_items")) == TYPE_DICTIONARY:
		reserved_items = (data["reserved_items"] as Dictionary).duplicate(true)
	active_survivor_count = maxi(1, int(data.get("active_survivor_count", 1)))
	suitable_site_found = bool(data.get("suitable_site_found", false))
	settlement_changed.emit()
