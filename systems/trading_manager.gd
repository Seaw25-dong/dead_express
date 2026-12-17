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
	"kitchen_knife": 12,
	"combat_knife": 20,
	"machete": 25,
	"fire_axe": 32,
	"pistol_9mm": 44,
	"hunting_rifle": 60,
	"ammo_9mm": 8,
	"pistol_ammo": 24,
	"ammo_rifle": 12,
	"gunpowder_casings": 14,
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
var city_arrival_day: int = 1
var last_trader_visit_day: int = -99
var station_stocks: Dictionary = {}  # key "location_id" -> Dictionary{present, generated_day, forced_present, name_vi, name_en, stock}


func _ready() -> void:
	rng = RandomNumberGenerator.new()
	reset_for_new_game(404040)


func reset_for_new_game(seed_val: int = 404040) -> void:
	if rng == null:
		rng = RandomNumberGenerator.new()
	rng.seed = seed_val
	trades_completed = 0
	city_arrival_day = 1
	last_trader_visit_day = -99
	station_stocks.clear()


func notify_city_arrival(location_id: String, arrival_day: int) -> void:
	city_arrival_day = maxi(1, arrival_day)
	last_trader_visit_day = -99
	if location_id != "" and station_stocks.has(location_id):
		var ex: Dictionary = station_stocks[location_id]
		if not bool(ex.get("forced_present", false)):
			station_stocks.erase(location_id)


func is_trader_eligible_on_day(day: int) -> bool:
	if day < 1 or (day % 2) == 0:
		return false
	if (day - city_arrival_day) < 3:
		return false
	if last_trader_visit_day > 0 and (day - last_trader_visit_day) < 3 and last_trader_visit_day != day:
		return false
	return true


func get_next_expected_trader_day(from_day: int) -> int:
	var start_d := maxi(1, from_day)
	for d in range(start_d, start_d + 40):
		if is_trader_eligible_on_day(d):
			return d
	return start_d + (1 if (start_d % 2 == 0) else 2)


func get_trader_schedule_hint(from_day: int, is_vi: bool) -> String:
	if is_trader_eligible_on_day(from_day):
		return ("Thương nhân Marek đã có mặt tại ga hôm nay (Ngày %02d)." % from_day) if is_vi else ("Trader Marek is docked at the station today (Day %02d)." % from_day)
	var next_d := get_next_expected_trader_day(from_day + 1)
	return ("Thương nhân chỉ ghé Ngày lẻ (cách >= 3 ngày) • Dự kiến: Ngày %02d" % next_d) if is_vi else ("Trader visits on odd days (>= 3-day gap) • Next expected: Day %02d" % next_d)


func ensure_station_trader(location_id: String, day: int, network: Node = null, force_present: bool = false) -> Dictionary:
	if location_id == "":
		return {"present": false}
	if station_stocks.has(location_id):
		var existing: Dictionary = station_stocks[location_id]
		if force_present:
			existing["present"] = true
			existing["forced_present"] = true
			existing["generated_day"] = day
			if (existing.get("stock", {}) as Dictionary).is_empty():
				existing["stock"] = _build_stock_for_location(location_id, network)
			return existing
		if int(existing.get("generated_day", 0)) == day:
			if bool(existing.get("forced_present", false)):
				return existing
			var should_be_here := is_trader_eligible_on_day(day)
			if bool(existing.get("present", false)) == should_be_here:
				return existing

	var present := true if force_present else is_trader_eligible_on_day(day)
	if present and not force_present:
		last_trader_visit_day = day
	var trader_names := _get_trader_identity(location_id)
	var rec := {
		"present": present,
		"forced_present": force_present,
		"generated_day": day,
		"next_expected_day": day if present else get_next_expected_trader_day(day + 1),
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
	var item_def: Dictionary = ItemDB.ITEMS.get(item_id, {})
	var base := int(BASE_VALUES.get(item_id, int(item_def.get("barter_value", 10))))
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
			return {"raw_ingredients": 6, "seeds": 3, "clean_water_bottle": 5, "canned_ration": 3, "scrap_materials": 4, "ammo_rifle": 3, "gunpowder_casings": 2}
		"industrial_freight_depot":
			return {"mechanical_parts": 5, "scrap_materials": 8, "construction_materials": 5, "electrical_components": 3, "crowbar": 1, "fire_axe": 1, "gunpowder_casings": 3}
		"diesel_fuel_depot":
			return {"diesel_jerrycan": 3, "mechanical_parts": 4, "scrap_materials": 6, "flashlight": 1, "ammo_9mm": 4, "gunpowder_casings": 2}
		"abandoned_hospital":
			return {"field_medkit": 4, "antibiotics": 2, "clean_water_bottle": 4, "canned_ration": 2, "electrical_components": 2, "combat_knife": 1}
		"blackwood_town", "evacuation_center":
			return {"field_medkit": 3, "diesel_jerrycan": 2, "canned_ration": 5, "clean_water_bottle": 5, "settlement_tech": 1, "pistol_9mm": 1, "ammo_9mm": 6, "ammo_rifle": 4}
		_:
			return {"canned_ration": 3, "clean_water_bottle": 3, "scrap_materials": 5, "mechanical_parts": 2, "field_medkit": 1, "diesel_jerrycan": 1, "ammo_9mm": 4, "gunpowder_casings": 2, "combat_knife": 1}


func export_save_data() -> Dictionary:
	return {
		"rng_state": rng.state if rng != null else 0,
		"trades_completed": trades_completed,
		"city_arrival_day": city_arrival_day,
		"last_trader_visit_day": last_trader_visit_day,
		"station_stocks": station_stocks.duplicate(true),
	}


func import_save_data(data: Dictionary) -> void:
	reset_for_new_game(404040)
	if data.is_empty():
		return
	if data.has("rng_state") and rng != null:
		rng.state = int(data["rng_state"])
	trades_completed = maxi(0, int(data.get("trades_completed", 0)))
	city_arrival_day = maxi(1, int(data.get("city_arrival_day", 1)))
	last_trader_visit_day = int(data.get("last_trader_visit_day", -99))
	if typeof(data.get("station_stocks")) == TYPE_DICTIONARY:
		station_stocks = (data["station_stocks"] as Dictionary).duplicate(true)
