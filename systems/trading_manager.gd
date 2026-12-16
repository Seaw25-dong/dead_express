extends Node

# TWOM-Style Post-Apocalyptic Barter Trading Manager (DEAD EXPRESS V0.6.0 — Zero Currency).
# Generates deterministic/probabilistic station traders (guaranteed at major hubs/settlements),
# computes dynamic location-based scarcity multipliers (e.g., 1.5x medicine/water at flooded/hospital stops,
# 1.45x parts/fuel at industrial depots), evaluates live Offer Fairness, and executes atomic barter swaps.

signal trade_completed(location_id: String, given: Dictionary, received: Dictionary)

const ItemDB := preload("res://data/item_database.gd")

const BASE_VALUES := {
	"raw_ingredients": 8,
	"cooked_meal": 14,
	"canned_ration": 11,
	"clean_water_bottle": 11,
	"rainwater_canister": 4,
	"field_medkit": 22,
	"diesel_jerrycan": 28,
	"mechanical_parts": 14,
	"scrap_materials": 6,
	"construction_materials": 12,
	"seeds": 15,
	"electrical_components": 16,
	"backpack": 24,
	"flashlight": 18,
	"mechanical_tools": 26,
	"crowbar": 20,
	"railway_wrench": 18,
	"settlement_tech": 32,
	"personal_keepsakes": 10,
	"family_watch": 14,
	"evacuation_notebook": 14,
}

const HUB_LOCATIONS := [
	"rural_farming_settlement",
	"blackwood_town",
	"evacuation_center",
]

const STATION_SPAWN_CHANCE := {
	"starting_siding": 0.65,
	"ashford_station": 0.75,
	"pinecrest_overpass": 0.60,
	"industrial_freight_depot": 0.80,
	"rural_farming_settlement": 1.00,
	"abandoned_hospital": 0.72,
	"diesel_fuel_depot": 0.80,
	"blackwood_town": 1.00,
	"evacuation_center": 1.00,
}

var rng: RandomNumberGenerator
var trades_completed: int = 0
var station_stocks: Dictionary = {}  # key "location_id:day" or "location_id" -> Dictionary{present, name_vi, name_en, stock}


func _ready() -> void:
	rng = RandomNumberGenerator.new()
	reset_for_new_game(404040)


func reset_for_new_game(seed_val: int = 404040) -> void:
	if rng == null:
		rng = RandomNumberGenerator.new()
	rng.seed = seed_val
	trades_completed = 0
	station_stocks.clear()


func ensure_station_trader(location_id: String, day: int, network: Node = null, force_present: bool = false) -> Dictionary:
	if location_id == "":
		return {"present": false}
	if station_stocks.has(location_id):
		var existing: Dictionary = station_stocks[location_id]
		if int(existing.get("generated_day", 0)) == day or force_present:
			if force_present and not bool(existing.get("present", false)):
				existing["present"] = true
				existing["stock"] = _build_stock_for_location(location_id, network)
			return existing

	var is_hub := HUB_LOCATIONS.has(location_id)
	var chance := 1.0 if (is_hub or force_present) else float(STATION_SPAWN_CHANCE.get(location_id, 0.70))
	var present := (rng.randf() <= chance)
	var trader_names := _get_trader_identity(location_id)
	var rec := {
		"present": present,
		"generated_day": day,
		"location_id": location_id,
		"name_vi": trader_names["vi"],
		"name_en": trader_names["en"],
		"stock": _build_stock_for_location(location_id, network) if present else {},
	}
	station_stocks[location_id] = rec
	return rec


func has_trader_at(location_id: String, day: int = 1, network: Node = null) -> bool:
	var rec := ensure_station_trader(location_id, day, network, false)
	return bool(rec.get("present", false)) and not (rec.get("stock", {}) as Dictionary).is_empty()


func get_trader_display_name(location_id: String) -> String:
	var rec: Dictionary = station_stocks.get(location_id, _get_trader_identity(location_id))
	var is_vi := TranslationServer.get_locale().begins_with("vi")
	return str(rec.get("name_vi" if is_vi else "name_en", "Trader"))


func get_location_multiplier(item_id: String, location_id: String, network: Node = null) -> float:
	var loc_type := ""
	if network != null:
		var loc: Dictionary = network.get_location(location_id)
		loc_type = str(loc.get("type", ""))
	if location_id == "starting_siding" or location_id == "abandoned_hospital" or loc_type == "hospital_district":
		if item_id == "field_medkit" or item_id == "clean_water_bottle":
			return 1.50
		if item_id == "cooked_meal":
			return 1.25
	elif location_id == "industrial_freight_depot" or location_id == "diesel_fuel_depot" or loc_type in ["industrial_depot", "fuel_storage"]:
		if item_id in ["mechanical_parts", "electrical_components", "diesel_jerrycan"]:
			return 1.45
		if item_id in ["cooked_meal", "canned_ration", "clean_water_bottle"]:
			return 1.25
	elif location_id == "rural_farming_settlement" or loc_type == "rural_settlement":
		if item_id in ["mechanical_parts", "mechanical_tools", "electrical_components", "diesel_jerrycan"]:
			return 1.40
		if item_id in ["raw_ingredients", "seeds"]:
			return 0.80
	elif location_id in ["blackwood_town", "evacuation_center"]:
		if item_id in ["field_medkit", "clean_water_bottle", "cooked_meal", "seeds", "settlement_tech"]:
			return 1.35
	return 1.00


func get_item_barter_value(item_id: String, location_id: String, network: Node = null) -> int:
	var base := int(BASE_VALUES.get(item_id, 10))
	var mult := get_location_multiplier(item_id, location_id, network)
	return maxi(1, int(round(float(base) * mult)))


func evaluate_barter(player_offer: Dictionary, trader_request: Dictionary, location_id: String, network: Node = null, social_discount: float = 0.0) -> Dictionary:
	var offer_val := 0
	for iid in player_offer.keys():
		var q := int(player_offer[iid])
		if q > 0:
			offer_val += get_item_barter_value(str(iid), location_id, network) * q

	var raw_req_val := 0
	for iid in trader_request.keys():
		var q := int(trader_request[iid])
		if q > 0:
			raw_req_val += get_item_barter_value(str(iid), location_id, network) * q

	var margin := clampf(1.06 - social_discount, 0.96, 1.12)
	var req_val := int(ceil(float(raw_req_val) * margin)) if raw_req_val > 0 else 0

	if req_val <= 0 or offer_val <= 0:
		return {
			"tier": "empty",
			"tr_key": "TRADE_FAIR_EMPTY",
			"offer_value": offer_val,
			"request_value": req_val,
			"ratio": 0.0,
			"can_confirm": false,
		}

	var ratio := float(offer_val) / float(req_val)
	if ratio < 0.78:
		return {
			"tier": "unacceptable",
			"tr_key": "TRADE_FAIR_UNACCEPTABLE",
			"offer_value": offer_val,
			"request_value": req_val,
			"ratio": ratio,
			"can_confirm": false,
		}
	elif ratio < 1.00:
		return {
			"tier": "slightly_low",
			"tr_key": "TRADE_FAIR_SLIGHTLY_LOW",
			"offer_value": offer_val,
			"request_value": req_val,
			"ratio": ratio,
			"can_confirm": false,
		}
	elif ratio < 1.25:
		return {
			"tier": "fair",
			"tr_key": "TRADE_FAIR_DEAL",
			"offer_value": offer_val,
			"request_value": req_val,
			"ratio": ratio,
			"can_confirm": true,
		}
	return {
		"tier": "generous",
		"tr_key": "TRADE_FAIR_GENEROUS",
		"offer_value": offer_val,
		"request_value": req_val,
		"ratio": ratio,
		"can_confirm": true,
	}


func execute_barter(
	player_offer: Dictionary,
	trader_request: Dictionary,
	location_id: String,
	inv: Node,
	network: Node = null,
	party_mgr: Node = null
) -> Dictionary:
	if inv == null or not station_stocks.has(location_id):
		return {"ok": false, "reason": tr("STATION_NO_TRADER")}
	var rec: Dictionary = station_stocks[location_id]
	if not bool(rec.get("present", false)):
		return {"ok": false, "reason": tr("STATION_NO_TRADER")}
	var stock: Dictionary = rec.get("stock", {})

	var social_disc := 0.0
	if party_mgr != null:
		for s in party_mgr.get_living_survivors():
			if s.profile != null and float(s.profile.supply_management_multiplier) > 1.1:
				social_disc = maxf(social_disc, 0.06)

	var eval := evaluate_barter(player_offer, trader_request, location_id, network, social_disc)
	if not bool(eval.get("can_confirm", false)):
		return {"ok": false, "reason": tr(str(eval.get("tr_key", "TRADE_FAIR_UNACCEPTABLE")))}

	# Verify stock on both sides
	for iid in player_offer.keys():
		var q := int(player_offer[iid])
		if q > 0 and int(inv.get_total_qty(str(iid))) < q:
			return {"ok": false, "reason": tr("BUILD_ERR_NO_MATERIALS")}
	for iid in trader_request.keys():
		var q := int(trader_request[iid])
		if q > 0 and int(stock.get(str(iid), 0)) < q:
			return {"ok": false, "reason": tr("STATION_NO_TRADER")}

	# Atomic swap
	var given_clean: Dictionary = {}
	var recv_clean: Dictionary = {}
	for iid in player_offer.keys():
		var q := int(player_offer[iid])
		if q > 0:
			inv.consume_any(str(iid), q)
			stock[str(iid)] = int(stock.get(str(iid), 0)) + q
			given_clean[str(iid)] = q
	for iid in trader_request.keys():
		var q := int(trader_request[iid])
		if q > 0:
			stock[str(iid)] = maxi(0, int(stock.get(str(iid), 0)) - q)
			if int(stock[str(iid)]) <= 0:
				stock.erase(str(iid))
			inv.add_train_item(str(iid), q)
			recv_clean[str(iid)] = q

	rec["stock"] = stock
	trades_completed += 1
	if str(eval.get("tier", "")) == "generous" and party_mgr != null:
		for s in party_mgr.get_living_survivors():
			s.apply_stat_delta({"morale": 3.0})

	trade_completed.emit(location_id, given_clean, recv_clean)
	return {"ok": true, "given": given_clean, "received": recv_clean, "fairness": eval}


func _get_trader_identity(location_id: String) -> Dictionary:
	match location_id:
		"rural_farming_settlement":
			return {"vi": "Hợp tác xã Nông trại Oakhaven", "en": "Oakhaven Co-op Quartermaster"}
		"industrial_freight_depot", "diesel_fuel_depot":
			return {"vi": "Thợ buôn phế liệu đường sắt Pavel", "en": "Pavel — Rail Yard Salvage Broker"}
		"abandoned_hospital":
			return {"vi": "Dược sĩ lưu động Katya", "en": "Katya — Traveling Triage Pharmacist"}
		"blackwood_town", "evacuation_center":
			return {"vi": "Đoàn buôn hàng rào Khu 9", "en": "Sector 9 Perimeter Caravan"}
		_:
			return {"vi": "Thương nhân độc hành Marek", "en": "Marek — Lone Trackside Trader"}


func _build_stock_for_location(location_id: String, _network: Node = null) -> Dictionary:
	match location_id:
		"rural_farming_settlement":
			return {"raw_ingredients": 6, "seeds": 3, "clean_water_bottle": 5, "canned_ration": 3, "scrap_materials": 4}
		"industrial_freight_depot":
			return {"mechanical_parts": 5, "scrap_materials": 8, "construction_materials": 5, "electrical_components": 3, "crowbar": 1}
		"diesel_fuel_depot":
			return {"diesel_jerrycan": 3, "mechanical_parts": 4, "scrap_materials": 6, "flashlight": 1}
		"abandoned_hospital":
			return {"field_medkit": 4, "clean_water_bottle": 4, "canned_ration": 2, "electrical_components": 2}
		"blackwood_town", "evacuation_center":
			return {"field_medkit": 3, "diesel_jerrycan": 2, "canned_ration": 5, "clean_water_bottle": 5, "settlement_tech": 1, "construction_materials": 4, "seeds": 2}
		_:
			return {"canned_ration": 3, "clean_water_bottle": 3, "scrap_materials": 5, "mechanical_parts": 2, "field_medkit": 1, "diesel_jerrycan": 1}


func export_save_data() -> Dictionary:
	return {
		"rng_state": rng.state if rng != null else 0,
		"trades_completed": trades_completed,
		"station_stocks": station_stocks.duplicate(true),
	}


func import_save_data(data: Dictionary) -> void:
	reset_for_new_game(404040)
	if data.is_empty():
		return
	if data.has("rng_state") and rng != null:
		rng.state = int(data["rng_state"])
	trades_completed = maxi(0, int(data.get("trades_completed", 0)))
	if typeof(data.get("station_stocks")) == TYPE_DICTIONARY:
		station_stocks = (data["station_stocks"] as Dictionary).duplicate(true)
