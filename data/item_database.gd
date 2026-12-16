extends RefCounted

# Reusable localized item and cooking recipe definitions for DEAD EXPRESS V0.5.0 (Vietnamese + English).
# Includes survival supplies, expedition equipment, and long-term settlement materials.

const ITEMS: Dictionary = {
	"raw_ingredients": {
		"id": "raw_ingredients", "name": "Raw Provisions", "name_vi": "Nguyên liệu thô", "category": "food", "weight": 0.6,
		"description": "Dried grains, root vegetables, and salted meat. Best cooked into hot meals on the galley stove.",
		"description_vi": "Ngũ cốc khô, củ quả và thịt muối. Nên nấu thành bữa ăn nóng tại bếp toa.",
		"consumable": false,
	},
	"cooked_meal": {
		"id": "cooked_meal", "name": "Hot Cooked Meal", "name_vi": "Bữa ăn nóng", "category": "food", "weight": 0.5,
		"description": "Warm stew prepared on the living car stove. Strongly restores satiety and lifts morale.",
		"description_vi": "Món hầm ấm nấu tại bếp toa sinh hoạt. Hồi độ no tốt và nâng tinh thần.",
		"consumable": true, "satiety": 38.0, "morale": 9.0, "temp_boost": 0.4,
	},
	"canned_ration": {
		"id": "canned_ration", "name": "Canned Ration", "name_vi": "Đồ hộp dự trữ", "category": "food", "weight": 0.4,
		"description": "Cold military-surplus tin. Edible immediately without cooking or reserved for the settlement.",
		"description_vi": "Đồ hộp quân nhu ăn liền không cần nấu, có thể dự trữ cho khu định cư.",
		"consumable": true, "satiety": 22.0, "morale": 2.0,
	},
	"clean_water_bottle": {
		"id": "clean_water_bottle", "name": "Clean Water", "name_vi": "Nước sạch", "category": "water", "weight": 0.5,
		"description": "Boiled, filtered drinking water in sealed canisters. Restores hydration or supports expeditions.",
		"description_vi": "Nước uống đã đun sôi và lọc sạch, đựng trong bình kín. Dùng uống hoặc mang đi tìm đồ.",
		"consumable": true, "hydration": 36.0, "equipable_expedition": true,
	},
	"rainwater_canister": {
		"id": "rainwater_canister", "name": "Unboiled Rainwater", "name_vi": "Nước mưa chưa đun", "category": "water", "weight": 0.5,
		"description": "Collected runoff water. Boil at the kitchen stove before drinking.",
		"description_vi": "Nước mưa hứng từ mái tàu. Cần đun sôi tại bếp trước khi uống.",
		"consumable": false,
	},
	"field_medkit": {
		"id": "field_medkit", "name": "Medical Bandages & Antibiotics", "name_vi": "Băng gạc & Kháng sinh", "category": "medicine", "weight": 0.35,
		"description": "Sterile dressings and broad-spectrum antibiotics. Restores health, reduces infection, and mitigates expedition injuries.",
		"description_vi": "Băng vô trùng và kháng sinh phổ rộng giúp hồi máu, giảm nhiễm trùng và giảm chấn thương khi đi tìm đồ.",
		"consumable": true, "health": 26.0, "infection": -30.0, "equipable_expedition": true,
	},
	"diesel_jerrycan": {
		"id": "diesel_jerrycan", "name": "Diesel Fuel Can (50L)", "name_vi": "Can dầu Diesel (50L)", "category": "fuel", "weight": 3.5,
		"description": "Refined diesel reserve for the locomotive prime mover.",
		"description_vi": "Nhiên liệu diesel dự trữ tiếp cho đầu máy kéo.",
		"consumable": false,
	},
	"empty_jerrycan": {
		"id": "empty_jerrycan", "name": "Empty Fuel Can (50L)", "name_vi": "Can nhựa rỗng (50L)", "category": "tools", "weight": 0.8,
		"description": "Empty 50L jerrycan. Pack into your expedition loadout to siphon diesel from Gas Stations and fuel depots.",
		"description_vi": "Can chứa 50L rỗng. Mang theo trong ba lô thám hiểm để hút dầu diesel từ Trạm xăng hoặc kho nhiên liệu.",
		"consumable": false, "equipable_expedition": true, "barter_value": 8,
	},
	"lockpick": {
		"id": "lockpick", "name": "Lockpick Set", "name_vi": "Bộ móc khóa", "category": "tools", "weight": 0.2,
		"description": "Tempered steel picks for quietly opening locked district cabinets without the noise of a crowbar.",
		"description_vi": "Bộ dụng cụ mở khóa nhẹ giúp cạy tủ khóa trong khu phố êm hơn xà beng.",
		"consumable": false, "equipable_expedition": true, "barter_value": 12,
	},
	"mechanical_parts": {
		"id": "mechanical_parts", "name": "Mechanical Parts", "name_vi": "Phụ tùng cơ khí", "category": "mechanical_parts", "weight": 0.8,
		"description": "Bearings, gaskets, spark relays, and valve fittings used to repair the engine and build settlement machinery.",
		"description_vi": "Vòng bi, gioăng cao su, rơ-le và van dùng sửa động cơ hoặc dự trữ cơ khí cho khu định cư.",
		"consumable": false,
	},
	"scrap_materials": {
		"id": "scrap_materials", "name": "Crafting Materials", "name_vi": "Vật liệu phế liệu", "category": "crafting_materials", "weight": 0.7,
		"description": "Sheet steel, copper wire, and timber planks for workbench fabrication and reinforcement.",
		"description_vi": "Thép tấm, dây đồng và ván gỗ dùng chế tạo tại bàn sửa chữa.",
		"consumable": false,
	},
	"construction_materials": {
		"id": "construction_materials", "name": "Construction Materials", "name_vi": "Vật liệu xây dựng", "category": "construction", "weight": 1.2,
		"description": "Structural steel beams, waterproof tarps, cement sacks, and bolts essential for future settlement shelters.",
		"description_vi": "Thép kết cấu, bạt chống thấm, xi măng và bu-lông thiết yếu để dựng khu định cư tương lai.",
		"consumable": false,
	},
	"seeds": {
		"id": "seeds", "name": "Agricultural Seeds", "name_vi": "Hạt giống nông nghiệp", "category": "seeds", "weight": 0.2,
		"description": "Vacuum-sealed cold-hardy potato, wheat, and bean seeds for sustaining a future settlement.",
		"description_vi": "Hạt giống khoai, lúa mì và đậu chịu lạnh đóng kín chân không cho khu định cư tương lai.",
		"consumable": false,
	},
	"electrical_components": {
		"id": "electrical_components", "name": "Electrical Components", "name_vi": "Linh kiện điện tử", "category": "electrical", "weight": 0.45,
		"description": "Insulated copper relays, capacitors, and alternator modules for locomotive grids and settlement power.",
		"description_vi": "Rơ-le đồng cách điện, tụ điện và mô-đun máy phát dùng sửa lưới điện đầu máy và cấp điện định cư.",
		"consumable": false,
	},
	"backpack": {
		"id": "backpack", "name": "Field Backpack", "name_vi": "Ba lô dã chiến", "category": "tools", "weight": 0.9,
		"description": "Reinforced canvas pack that increases scavenging carrying capacity by +6 kg.",
		"description_vi": "Ba lô vải bạt gia cố giúp tăng thêm +6 kg sức mang vác khi đi tìm nhu yếu phẩm.",
		"consumable": false, "equipable_expedition": true,
	},
	"flashlight": {
		"id": "flashlight", "name": "Heavy Flashlight", "name_vi": "Đèn pin chiến thuật", "category": "tools", "weight": 0.4,
		"description": "Waterproof dynamo torch. Lowers ambush risk and improves discovery rate in dark interiors.",
		"description_vi": "Đèn pin chống nước dùng tay quay. Giảm nguy hiểm và tăng tỷ lệ tìm thấy vật tư trong khu vực tối.",
		"consumable": false, "equipable_expedition": true,
	},
	"mechanical_tools": {
		"id": "mechanical_tools", "name": "Mechanical Tool Kit", "name_vi": "Bộ dụng cụ cơ khí", "category": "tools", "weight": 1.6,
		"description": "Prybar, socket set, and bolt cutters. Opens locked caches and boosts salvage yields.",
		"description_vi": "Xà beng, bộ tuýp và kìm cộng lực. Giúp mở kho bị khóa và tăng lượng phụ tùng thu hồi.",
		"consumable": false, "equipable_expedition": true,
	},
	"settlement_tech": {
		"id": "settlement_tech", "name": "Settlement Tech Blueprints", "name_vi": "Tài liệu công nghệ định cư", "category": "technology", "weight": 0.3,
		"description": "Technical manuals for water purification, micro-grids, and greenhouse heating.",
		"description_vi": "Tài liệu kỹ thuật lọc nước, điện lưới nhỏ và sưởi nhà kính cần thiết để dựng khu định cư.",
		"consumable": false,
	},
	"personal_keepsakes": {
		"id": "personal_keepsakes", "name": "Survivor Keepsakes", "name_vi": "Kỷ vật người sống sót", "category": "personal_belongings", "weight": 0.15,
		"description": "Letters, photographs, and small mementos left behind along the railway.",
		"description_vi": "Thư tay, ảnh cũ và kỷ vật bị bỏ lại dọc tuyến đường sắt.",
		"consumable": false,
	},
	"railway_wrench": {
		"id": "railway_wrench", "name": "Heavy Railway Wrench", "name_vi": "Cờ-lê đường sắt hạng nặng", "category": "personal_belongings", "weight": 1.4,
		"description": "Tomasz's worn depot wrench. Keeps rusted bolts moving and doubles as a sturdy expedition and melee defense tool.",
		"description_vi": "Chiếc cờ-lê cũ của Tomasz. Mở được cả ốc rỉ cứng nhất, hữu ích khi đi tìm đồ và cận chiến chống xác sống.",
		"consumable": false, "equipable_expedition": true, "melee_damage": 32.0, "barter_value": 18,
	},
	"crowbar": {
		"id": "crowbar", "name": "Heavy Steel Crowbar", "name_vi": "Xà beng thép hạng nặng", "category": "tools", "weight": 1.5,
		"description": "Forged railway prybar carried by watchmen. Effective for prying crates and defending carriages against infected breaches.",
		"description_vi": "Xà beng thép rèn của đội bảo vệ ga. Cạy thùng hàng tốt và là vũ khí cận chiến đắc lực khi xác sống đột nhập toa.",
		"consumable": false, "equipable_expedition": true, "melee_damage": 36.0, "barter_value": 20,
	},
	"family_watch": {
		"id": "family_watch", "name": "Cracked Pocket Watch", "name_vi": "Đồng hồ bỏ túi nứt mặt", "category": "personal_belongings", "weight": 0.1,
		"description": "Stopped on the night the rails went dark. A quiet reminder of home.",
		"description_vi": "Đứng kim vào đêm tuyến đường sắt mất điện. Kỷ vật duy nhất về gia đình.",
		"consumable": false,
	},
	"evacuation_notebook": {
		"id": "evacuation_notebook", "name": "Evacuation Triage Log", "name_vi": "Sổ ghi chép sơ tán", "category": "personal_belongings", "weight": 0.2,
		"description": "Elena's weathered medical notebook filled with settlement plans and survivor names.",
		"description_vi": "Cuốn sổ y tế cũ của Elena ghi kế hoạch dựng khu định cư và tên những người sống sót.",
		"consumable": false,
	},
}

const RECIPES: Dictionary = {
	"cook_hot_meal": {
		"id": "cook_hot_meal",
		"name": "Cook Hot Meal",
		"inputs": {"raw_ingredients": 2, "clean_water_bottle": 1},
		"outputs": {"cooked_meal": 2},
		"duration": 5.5,
	},
	"boil_water": {
		"id": "boil_water",
		"name": "Boil Rainwater",
		"inputs": {"rainwater_canister": 1},
		"outputs": {"clean_water_bottle": 2},
		"duration": 4.0,
	},
	"craft_parts": {
		"id": "craft_parts",
		"name": "Fabricate Mechanical Parts",
		"inputs": {"scrap_materials": 2},
		"outputs": {"mechanical_parts": 2},
		"duration": 6.0,
	},
}


static func get_item(item_id: String) -> Dictionary:
	var raw: Dictionary = ITEMS.get(item_id, {})
	if raw.is_empty():
		return raw
	var is_vi := TranslationServer.get_locale().begins_with("vi")
	var out := raw.duplicate()
	if is_vi:
		out["name"] = str(raw.get("name_vi", raw.get("name", item_id)))
		out["description"] = str(raw.get("description_vi", raw.get("description", "")))
	return out


static func get_localized_name(item_id: String) -> String:
	var def: Dictionary = get_item(item_id)
	return str(def.get("name", item_id))


static func get_expedition_equipment_ids() -> Array[String]:
	var ids: Array[String] = []
	for k in ITEMS.keys():
		if bool(ITEMS[k].get("equipable_expedition", false)):
			ids.append(str(k))
	return ids


static func get_recipe(recipe_id: String) -> Dictionary:
	return RECIPES.get(recipe_id, {})
