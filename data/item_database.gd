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
		"id": "field_medkit", "name": "First Aid Kit", "name_vi": "Hộp sơ cứu", "category": "medicine", "weight": 0.35,
		"description": "Sterile trauma kit and broad-spectrum dressings. Stops bleeding, bandages wounds, restores +60 HP, and reduces infection by -30%.",
		"description_vi": "Hộp sơ cứu dã chiến vô trùng giúp cầm máu, băng bó vết thương, hồi +60 Máu và giảm -30% nhiễm trùng.",
		"consumable": true, "health": 60.0, "infection": -30.0, "bandages_wound": true, "equipable_expedition": true, "barter_value": 20,
	},
	"bandage": {
		"id": "bandage", "name": "Clean Bandage", "name_vi": "Băng gạc sạch", "category": "medicine", "weight": 0.15,
		"description": "Sterile gauze roll for stopping bleeding, bandaging wounds, and restoring +25 HP.",
		"description_vi": "Cuộn băng gạc sạch giúp cầm máu, chuyển sang trạng thái Đã băng bó và hồi ngay +25 Máu.",
		"consumable": true, "health": 25.0, "infection": -5.0, "bandages_wound": true, "equipable_expedition": true, "barter_value": 12,
	},
	"antibiotics": {
		"id": "antibiotics", "name": "Antibiotics", "name_vi": "Kháng sinh", "category": "medicine", "weight": 0.12,
		"description": "Broad-spectrum antibiotic capsules that cure zombie bite infection and fever.",
		"description_vi": "Vỉ kháng sinh phổ rộng đặc trị dứt điểm sốt và nhiễm trùng vết cắn.",
		"consumable": true, "health": 0.0, "infection": -100.0, "cures_infection": true, "barter_value": 22,
	},
	"herbal_tea": {
		"id": "herbal_tea", "name": "Herbal Tea", "name_vi": "Trà thảo mộc", "category": "medicine", "weight": 0.20,
		"description": "Dried warming herbs brewed hot to restore body warmth, stamina, and morale (+12 Morale, +15 Stamina, +0.8°C).",
		"description_vi": "Trà thảo mộc ấm giúp hồi phục thân nhiệt, giảm mệt mỏi và trấn an tinh thần (+12 Tinh thần, +15 Thể lực, +0.8°C).",
		"consumable": true, "health": 0.0, "energy": 15.0, "morale": 12.0, "temp_boost": 0.8, "barter_value": 10,
	},
	"firewood_fuel": {
		"id": "firewood_fuel", "name": "Firewood & Stove Fuel", "name_vi": "Gỗ & Nhiên liệu đốt", "category": "fuel", "weight": 0.50,
		"description": "Dry split timber and briquettes burned in the galley stove to cook hot meals and boil rainwater.",
		"description_vi": "Bó củi khô và nhiên liệu đốt dùng nhóm bếp nấu ăn, hầm súp và đun sôi nước mưa.",
		"consumable": false, "barter_value": 6,
	},
	"nutritious_soup": {
		"id": "nutritious_soup", "name": "Hearty Nutritious Soup", "name_vi": "Súp hầm dinh dưỡng", "category": "food", "weight": 0.55,
		"description": "Rich slow-simmered broth that deeply restores satiety, hydration, warmth, and crew morale.",
		"description_vi": "Nồi súp hầm đặc nóng hổi giúp hồi mạnh độ no, nước, giữ ấm và nâng cao tinh thần.",
		"consumable": true, "satiety": 52.0, "hydration": 18.0, "morale": 15.0, "temp_boost": 0.6, "barter_value": 16,
	},
	"dried_meat": {
		"id": "dried_meat", "name": "Smoked Dried Meat", "name_vi": "Thịt sấy khô", "category": "food", "weight": 0.25,
		"description": "Lightweight smoked meat strips cured over the stove. Ideal compact ration for long scavenging runs.",
		"description_vi": "Thịt sấy khô hun khói nhẹ gọn, bảo quản lâu và rất tiện mang theo khi đi tìm nhu yếu phẩm.",
		"consumable": true, "satiety": 30.0, "morale": 5.0, "barter_value": 13,
	},
	"radio_parts": {
		"id": "radio_parts", "name": "Shortwave Radio Parts", "name_vi": "Phụ tùng Radio", "category": "electrical", "weight": 0.40,
		"description": "Vacuum tubes and copper tuning coils used to maintain and upgrade the shortwave transceiver.",
		"description_vi": "Bóng đèn chân không và cuộn cảm đồng dùng bảo dưỡng, nâng cấp đài thu sóng ngắn.",
		"consumable": false, "barter_value": 18,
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
	"surgical_alcohol": {
		"id": "surgical_alcohol", "name": "Surgical Antiseptic", "name_vi": "Cồn sát trùng y tế", "category": "medicine", "weight": 0.3,
		"description": "High-proof hospital antiseptic bottle. Disinfects bite wounds (-60% Infection) and trades at high value.",
		"description_vi": "Chai cồn sát trùng bệnh viện nồng độ cao. Rửa sạch và diệt khuẩn vết thương (-60% Nhiễm trùng).",
		"consumable": true, "health": 0.0, "infection": -60.0, "cures_infection": true, "barter_value": 16,
	},
	"painkillers": {
		"id": "painkillers", "name": "Clinical Painkillers", "name_vi": "Thuốc giảm đau", "category": "medicine", "weight": 0.15,
		"description": "Blister pack of emergency analgesics. Relieves pain fatigue (+12 Stamina, +10 Morale).",
		"description_vi": "Vỉ thuốc giảm đau cấp cứu giúp giảm kiệt sức và trấn tĩnh tinh thần (+12 Thể lực, +10 Tinh thần).",
		"consumable": true, "health": 0.0, "energy": 12.0, "morale": 10.0, "barter_value": 14,
	},
	"warm_coat": {
		"id": "warm_coat", "name": "Quilted Winter Coat", "name_vi": "Áo khoác bông giữ ấm", "category": "personal_belongings", "weight": 0.85,
		"description": "Heavy padded tenement jacket salvaged from wardrobes. Warms chilled survivors.",
		"description_vi": "Áo khoác chần bông dày tìm thấy trong tủ chung cư, giúp giữ ấm chống hạ thân nhiệt.",
		"consumable": true, "temp_boost": 1.4, "morale": 5.0, "barter_value": 15,
	},
	"flashlight_battery": {
		"id": "flashlight_battery", "name": "Industrial Battery Pack", "name_vi": "Pin công nghiệp & Diêm", "category": "electrical", "weight": 0.25,
		"description": "Dry-cell batteries and waterproof storm matches from supermarket shelves.",
		"description_vi": "Pin khô và hộp diêm chống ẩm thu nhặt từ kệ siêu thị.",
		"consumable": false, "barter_value": 11,
	},
	"police_baton": {
		"id": "police_baton", "name": "Reinforced Police Baton", "name_vi": "Dùi cui cảnh sát thép", "category": "tools", "weight": 1.1,
		"description": "Weighted precinct riot baton. Fast, reliable close-quarters weapon against infected.",
		"description_vi": "Dùi cui thép của đồn cảnh sát quận. Vũ khí cận chiến nhanh và mạnh khi đối đầu xác sống.",
		"consumable": false, "equipable_expedition": true, "melee_damage": 34.0, "barter_value": 22,
	},
	"tactical_vest": {
		"id": "tactical_vest", "name": "Tactical Patrol Vest", "name_vi": "Áo giáp tuần tra", "category": "tools", "weight": 1.8,
		"description": "Padded precinct Kevlar carrier from the armory lockers. High barter & defense value.",
		"description_vi": "Áo giáp bảo hộ kho vũ khí cảnh sát. Giá trị phòng vệ và trao đổi rất cao.",
		"consumable": false, "equipable_expedition": true, "barter_value": 28,
	},
	"pistol_ammo": {
		"id": "pistol_ammo", "name": "9mm Service Ammo Box", "name_vi": "Hộp đạn 9mm niêm phong", "category": "ammo", "weight": 0.35,
		"description": "Sealed precinct ammunition box. Prime currency with armed railway traders and usable in 9mm pistols.",
		"description_vi": "Hộp đạn 9mm từ tủ niêm phong đồn cảnh sát. Dùng cho Súng ngắn 9mm hoặc trao đổi cực quý hiếm.",
		"consumable": false, "equipable_expedition": true, "barter_value": 24,
	},
	"kitchen_knife": {
		"id": "kitchen_knife", "name": "Kitchen Knife", "name_vi": "Dao làm bếp", "category": "weapons", "weight": 0.3,
		"description": "Light, sharp household blade. Fast and silent in close-quarters stealth combat (DMG 18).",
		"description_vi": "Dao bếp lưỡi sắc, gọn nhẹ (0.3 kg). Đâm cận chiến nhanh và êm, không gây tiếng ồn lớn (Sát thương 18).",
		"consumable": false, "equipable_expedition": true, "melee_damage": 18.0, "noise_radius": 0.6, "stamina_cost": 2.0, "is_firearm": false, "barter_value": 12,
	},
	"combat_knife": {
		"id": "combat_knife", "name": "Military Combat Knife", "name_vi": "Dao găm quân đội", "category": "weapons", "weight": 0.4,
		"description": "Tempered tactical combat blade. Fast, durable, and whisper-quiet against infected (DMG 26).",
		"description_vi": "Dao găm chiến thuật thép tôi bền bỉ (0.4 kg). Ra đòn cực nhanh, êm ái khi hạ xác sống (Sát thương 26).",
		"consumable": false, "equipable_expedition": true, "melee_damage": 26.0, "noise_radius": 0.8, "stamina_cost": 2.5, "is_firearm": false, "barter_value": 20,
	},
	"machete": {
		"id": "machete", "name": "Heavy Machete", "name_vi": "Dao rựa", "category": "weapons", "weight": 0.9,
		"description": "Weighted bush blade delivering heavy cleaving slashes at moderate stamina cost (DMG 34).",
		"description_vi": "Dao rựa bản rộng chém mạnh (0.9 kg), tiêu hao thể lực vừa phải (Sát thương 34).",
		"consumable": false, "equipable_expedition": true, "melee_damage": 34.0, "noise_radius": 1.8, "stamina_cost": 4.5, "is_firearm": false, "barter_value": 25,
	},
	"fire_axe": {
		"id": "fire_axe", "name": "Fire Axe", "name_vi": "Rìu cứu hỏa", "category": "weapons", "weight": 2.2,
		"description": "Heavy depot rescue axe. Devastating melee cleave (DMG 44) and chops wooden barricades or locked doors.",
		"description_vi": "Rìu cứu hỏa hạng nặng (2.2 kg). Bổ cận chiến uy lực (Sát thương 44), phá được ván chắn gỗ và cửa khóa.",
		"consumable": false, "equipable_expedition": true, "melee_damage": 44.0, "noise_radius": 4.2, "stamina_cost": 6.5, "chops_barricades": true, "is_firearm": false, "barter_value": 32,
	},
	"pistol_9mm": {
		"id": "pistol_9mm", "name": "9mm Service Pistol", "name_vi": "Súng ngắn 9mm", "category": "weapons", "weight": 1.1,
		"description": "Semi-automatic 9mm sidearm (DMG 48). Strictly requires 9mm Rounds to fire; emits a loud 14m gunshot ripple.",
		"description_vi": "Súng ngắn bán tự động (1.1 kg, Sát thương 48). Bắt buộc cần Đạn 9mm mới bắn được; tiếng nổ vang 14m báo động xác sống!",
		"consumable": false, "equipable_expedition": true, "firearm_damage": 48.0, "ammo_type": "ammo_9mm", "firearm_range": 7.8, "gunshot_ripple_m": 14.0, "is_firearm": true, "barter_value": 44,
	},
	"hunting_rifle": {
		"id": "hunting_rifle", "name": "Bolt-Action Rifle", "name_vi": "Súng trường", "category": "weapons", "weight": 3.4,
		"description": "High-powered long-range rifle (DMG 78). Strictly requires Rifle Cartridges to fire; emits an 18m gunshot shockwave.",
		"description_vi": "Súng trường tầm xa uy lực cực cao (3.4 kg, Sát thương 78). Bắt buộc có Đạn súng trường; tiếng súng vang xa 18m!",
		"consumable": false, "equipable_expedition": true, "firearm_damage": 78.0, "ammo_type": "ammo_rifle", "firearm_range": 11.5, "gunshot_ripple_m": 18.0, "is_firearm": true, "barter_value": 60,
	},
	"ammo_9mm": {
		"id": "ammo_9mm", "name": "9mm Rounds", "name_vi": "Đạn 9mm", "category": "ammo", "weight": 0.08,
		"description": "Brass-cased 9x19mm pistol cartridges. Each shot from a 9mm Pistol consumes 1 round.",
		"description_vi": "Đạn 9x19mm dùng cho Súng ngắn 9mm. Mỗi phát bắn tiêu hao 1 viên.",
		"consumable": false, "equipable_expedition": true, "barter_value": 8,
	},
	"ammo_rifle": {
		"id": "ammo_rifle", "name": "Rifle Cartridges", "name_vi": "Đạn súng trường", "category": "ammo", "weight": 0.12,
		"description": "Full-power rifle cartridges. Each shot from a Rifle consumes 1 round.",
		"description_vi": "Đạn cỡ lớn dùng cho Súng trường tầm xa. Mỗi phát bắn tiêu hao 1 viên.",
		"consumable": false, "equipable_expedition": true, "barter_value": 12,
	},
	"gunpowder_casings": {
		"id": "gunpowder_casings", "name": "Gunpowder & Casings", "name_vi": "Thuốc súng & Vỏ đạn", "category": "crafting_materials", "weight": 0.25,
		"description": "Smokeless propellant tin and spent brass casings for hand-loading 9mm and rifle ammunition at the Workbench.",
		"description_vi": "Hộp thuốc súng không khói và vỏ đồng thu hồi dùng nhồi chế tạo Đạn 9mm và Đạn súng trường tại Bàn sửa chữa.",
		"consumable": false, "barter_value": 14,
	},
}

const RECIPES: Dictionary = {
	"cook_hot_meal": {
		"id": "cook_hot_meal",
		"name": "Cook Hot Meal",
		"name_vi": "Nấu bữa ăn nóng",
		"desc_vi": "Chế biến thịt/nguyên liệu sống với nước sạch thành bữa ăn nóng ấm bụng.",
		"desc_en": "Cook raw provisions with clean water into a hot, morale-lifting meal.",
		"effect_vi": "+45% No • +15% Tinh thần • Ấm người",
		"effect_en": "+45% Satiety • +15% Morale • Warming",
		"minutes": 30,
		"inputs": {"raw_ingredients": 2, "clean_water_bottle": 1},
		"fuel_optional": {"firewood_fuel": 1},
		"outputs": {"cooked_meal": 2},
		"duration": 5.5,
	},
	"simmer_nutritious_soup": {
		"id": "simmer_nutritious_soup",
		"name": "Simmer Nutritious Soup",
		"name_vi": "Hầm súp dinh dưỡng",
		"desc_vi": "Hầm kỹ nguyên liệu sống, nước sạch và củi đốt thành súp đặc hồi cả độ no lẫn nước.",
		"desc_en": "Slow-simmer raw food, clean water, and stove fuel into rich restorative soup.",
		"effect_vi": "+52% No • +18% Nước • +15% Tinh thần • Ấm người",
		"effect_en": "+52% Satiety • +18% Hydration • +15% Morale • Warming",
		"minutes": 45,
		"inputs": {"raw_ingredients": 2, "clean_water_bottle": 2, "firewood_fuel": 1},
		"outputs": {"nutritious_soup": 2},
		"duration": 6.0,
	},
	"boil_water": {
		"id": "boil_water",
		"name": "Boil Rainwater",
		"name_vi": "Đun sôi nước mưa",
		"desc_vi": "Đun sôi và lọc nước mưa thu gom thành bình nước uống an toàn.",
		"desc_en": "Boil and filter collected rainwater into safe drinking canisters.",
		"effect_vi": "Tạo +2 Nước sạch uống ngay hoặc mang đi thám hiểm",
		"effect_en": "Produces +2 Clean Water safe for drinking or expeditions",
		"minutes": 20,
		"inputs": {"rainwater_canister": 1},
		"fuel_optional": {"firewood_fuel": 1},
		"outputs": {"clean_water_bottle": 2},
		"duration": 4.0,
	},
	"cure_dried_meat": {
		"id": "cure_dried_meat",
		"name": "Smoke Dried Meat",
		"name_vi": "Sấy khô thịt",
		"desc_vi": "Hun khói sấy khô thịt sống bằng củi đốt để làm lương khô nhẹ gọn mang đi xa.",
		"desc_en": "Cure raw meat over firewood smoke into compact, lightweight field rations.",
		"effect_vi": "+30% No • Siêu nhẹ (0.25 kg) • Tiện mang thám hiểm",
		"effect_en": "+30% Satiety • Ultra-light (0.25 kg) • Expedition ration",
		"minutes": 40,
		"inputs": {"raw_ingredients": 2, "firewood_fuel": 1},
		"outputs": {"dried_meat": 2},
		"duration": 5.0,
	},
	"craft_parts": {
		"id": "craft_parts",
		"name": "Fabricate Mechanical Parts",
		"name_vi": "Gia công phụ tùng cơ khí",
		"inputs": {"scrap_materials": 2},
		"outputs": {"mechanical_parts": 2},
		"duration": 6.0,
	},
	"craft_crowbar": {
		"id": "craft_crowbar",
		"name": "Forge Steel Crowbar",
		"name_vi": "Rèn Xà beng thép nặng",
		"inputs": {"scrap_materials": 3, "mechanical_parts": 1},
		"outputs": {"crowbar": 1},
		"duration": 6.5,
	},
	"craft_lockpick": {
		"id": "craft_lockpick",
		"name": "Shape Lockpick Set",
		"name_vi": "Chế tạo Bộ móc khóa",
		"inputs": {"scrap_materials": 2, "mechanical_parts": 1},
		"outputs": {"lockpick": 2},
		"duration": 4.5,
	},
	"craft_flashlight": {
		"id": "craft_flashlight",
		"name": "Assemble Tactical Flashlight",
		"name_vi": "Lắp Đèn pin chiến thuật",
		"inputs": {"scrap_materials": 1, "electrical_components": 1},
		"outputs": {"flashlight": 1},
		"duration": 5.0,
	},
	"craft_tool_kit": {
		"id": "craft_tool_kit",
		"name": "Assemble Mechanical Tool Kit",
		"name_vi": "Ghép Bộ dụng cụ cơ khí",
		"inputs": {"scrap_materials": 3, "mechanical_parts": 2},
		"outputs": {"mechanical_tools": 1},
		"duration": 7.0,
	},
	"craft_bandage": {
		"id": "craft_bandage",
		"name": "Sterilize Clean Bandages",
		"name_vi": "Khử trùng Băng gạc sạch",
		"inputs": {"scrap_materials": 1, "clean_water_bottle": 1},
		"outputs": {"bandage": 2},
		"duration": 3.5,
	},
	"craft_firewood": {
		"id": "craft_firewood",
		"name": "Split Firewood Fuel",
		"name_vi": "Chẻ củi & Nhiên liệu đốt",
		"inputs": {"scrap_materials": 1},
		"outputs": {"firewood_fuel": 3},
		"duration": 3.0,
	},
	"craft_empty_jug": {
		"id": "craft_empty_jug",
		"name": "Mold Empty Fuel Jug",
		"name_vi": "Gia cố Can nhựa rỗng",
		"inputs": {"scrap_materials": 2},
		"outputs": {"empty_jerrycan": 1},
		"duration": 4.0,
	},
	"craft_tactical_vest": {
		"id": "craft_tactical_vest",
		"name": "Reinforce Improvised Vest",
		"name_vi": "Gia cố Áo giáp tự chế",
		"inputs": {"scrap_materials": 4, "mechanical_parts": 2},
		"outputs": {"tactical_vest": 1},
		"duration": 7.5,
	},
	"craft_radio_parts": {
		"id": "craft_radio_parts",
		"name": "Solder Radio Coil Module",
		"name_vi": "Hàn Phụ tùng Radio",
		"inputs": {"electrical_components": 1, "scrap_materials": 1},
		"outputs": {"radio_parts": 1},
		"duration": 5.0,
	},
	"craft_ammo_9mm": {
		"id": "craft_ammo_9mm",
		"name": "Hand-Load 9mm Rounds (x4)",
		"name_vi": "Chế tạo Đạn 9mm (x4)",
		"inputs": {"gunpowder_casings": 1, "scrap_materials": 1},
		"outputs": {"ammo_9mm": 4},
		"duration": 4.0,
	},
	"craft_ammo_rifle": {
		"id": "craft_ammo_rifle",
		"name": "Hand-Load Rifle Cartridges (x3)",
		"name_vi": "Chế tạo Đạn súng trường (x3)",
		"inputs": {"gunpowder_casings": 2, "scrap_materials": 1},
		"outputs": {"ammo_rifle": 3},
		"duration": 4.5,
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
