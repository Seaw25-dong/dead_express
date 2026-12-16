extends RefCounted

# 18 Original Playable Narrative & Radio Decision Events for DEAD EXPRESS V0.5.0.
# Distributed across travel, station stops, and scavenging expeditions.
# Supports unique IDs, location/context requirements, skill & personality modifiers,
# item requirements, resource costs, distinct outcomes, follow-up chains, and VI/EN localization.

const EVENTS: Array[Dictionary] = [
	# 1. Strange noises behind a warehouse door (Scavenging)
	{
		"id": "ev_warehouse_noises",
		"context": "scavenging",
		"location_types": ["industrial_depot", "fuel_storage", "abandoned_station", "urban_outskirts"],
		"one_time": false,
		"priority": 2,
		"freq": "148.4 MHz",
		"title_vi": "Tiếng động lạ sau cánh cửa kho",
		"title_en": "Strange Noises Behind a Warehouse Door",
		"body_vi": "Qua bộ đàm, tiếng gõ kim loại nặng nề vang lên phía sau cánh cửa sắt khóa chốt. Dưới khe cửa có mùi dầu diesel và hộp vật tư còn nguyên niêm phong — nhưng không rõ thứ gì đang chuyển động bên trong.",
		"body_en": "Over the radio, heavy metallic scraping echoes behind a bolted warehouse door. Sealed supply crates and diesel fumes leak under the gap—but something is pacing inside.",
		"tomasz_note_vi": "Tomasz: \"Chốt cửa rỉ rồi. Nếu mở khẽ, tôi có thể kiểm tra góc khuất trước.\"",
		"tomasz_note_en": "Tomasz: \"Rusted latch. If I ease it open quietly, I can check the blind corner first.\"",
		"elena_note_vi": "Elena: \"Tiếng bước chân đó không giống người tỉnh táo... nhưng bên trong có thể có thuốc.\"",
		"elena_note_en": "Elena: \"Those footsteps aren't steady... still, there could be supplies inside.\"",
		"choices": [
			{
				"id": "pry_quietly",
				"label_vi": "Cạy cửa thận trọng (Ưu thế Cơ khí / Dụng cụ)",
				"label_en": "Pry door quietly (Mechanics / Tools bonus)",
				"skill_key": "mechanics",
				"bonus_item": "mechanical_tools",
				"outcomes": [
					{
						"weight": 62, "skill_scale": 0.45,
						"result_vi": "Mở khóa êm gọn — tiếng động chỉ là cánh quạt gió đập vào cửa chớp! Thu được phụ tùng và vật tư.",
						"result_en": "Clean entry—the noise was a loose roof louver banging in the wind! Valuable parts recovered.",
						"loot": {"mechanical_parts": 2, "construction_materials": 2, "diesel_jerrycan": 1},
						"morale": 5.0,
					},
					{
						"weight": 38, "skill_scale": -0.35,
						"result_vi": "Bản lề gãy rầm, đánh động hai xác sống trong góc tối. Phải rút vội qua cửa sổ và bị trầy xước nhẹ.",
						"result_en": "A hinge snaps loud, alerting two infected in the shadows. Forced to flee through a window with minor wounds.",
						"loot": {"scrap_materials": 2},
						"health": -11.0, "energy": -8.0, "morale": -5.0,
					},
				],
			},
			{
				"id": "distract_side_entry",
				"label_vi": "Đánh lạc hướng rồi luồn cửa phụ (Ưu thế Sinh tồn)",
				"label_en": "Create distraction & flank side door (Survival bonus)",
				"skill_key": "survival",
				"outcomes": [
					{
						"weight": 72, "skill_scale": 0.35,
						"result_vi": "Ném mảnh sắt kéo sự chú ý sang đầu kho bên kia, lấy nhanh một thùng hàng rồi rút an toàn.",
						"result_en": "A thrown bolt draws the noise away, letting you grab a supply crate cleanly.",
						"loot": {"canned_ration": 2, "mechanical_parts": 1},
						"energy": -5.0,
					},
					{
						"weight": 28, "skill_scale": -0.25,
						"result_vi": "Cửa phụ kẹt cứng khiến mất nhiều thời gian và kiệt sức hơn dự tính.",
						"result_en": "The side hatch jammed halfway, costing extra stamina and leaving little time to loot.",
						"loot": {"scrap_materials": 1},
						"energy": -12.0,
					},
				],
			},
			{
				"id": "leave_locked",
				"label_vi": "Giữ nguyên khóa và rời đi an toàn",
				"label_en": "Leave it sealed and move on safely",
				"outcomes": [
					{
						"weight": 100,
						"result_vi": "Không mạo hiểm với ẩn số trong bóng tối. Tiếp tục lục tìm khu vực ngoài an toàn.",
						"result_en": "No sense gambling in the dark. You bypass the sealed room safely.",
						"morale": 1.0,
					},
				],
			},
		],
	},

	# 2. An abandoned emergency supply cache (Scavenging)
	{
		"id": "ev_emergency_cache",
		"context": "scavenging",
		"location_types": ["abandoned_station", "urban_outskirts", "evacuation_center", "rural_settlement"],
		"one_time": false,
		"priority": 2,
		"freq": "148.4 MHz",
		"title_vi": "Kho tiếp tế khẩn cấp bị bỏ lại",
		"title_en": "An Abandoned Emergency Supply Cache",
		"body_vi": "Dưới tấm bạt rách gần phòng điều độ là thùng tiếp tế dân phòng còn khóa kẹp chì. Bên trên có vết bùn mới — có thể khu vực này vẫn có người hoặc mối nguy quanh quẩn.",
		"body_en": "Beneath a torn tarp near the dispatch booth sits a sealed civil-defense crate. Fresh muddy bootprints circle it—someone or something was here recently.",
		"tomasz_note_vi": "Tomasz: \"Khóa thép mỏng thôi, cho tôi vài phút là mở sạch.\"",
		"tomasz_note_en": "Tomasz: \"Thin steel clasp—give me two minutes and it's open.\"",
		"elena_note_vi": "Elena: \"Nhãn thùng này là hàng cứu trợ y tế của Khu 9.\"",
		"elena_note_en": "Elena: \"Those stencils are Sector 9 relief markings—medicine and rations.\"",
		"choices": [
			{
				"id": "open_all",
				"label_vi": "Phá khóa lấy toàn bộ thùng hàng",
				"label_en": "Break seal and take the entire cache",
				"skill_key": "survival",
				"outcomes": [
					{
						"weight": 68, "skill_scale": 0.30,
						"result_vi": "Thùng còn đầy lương thực hộp, nước sạch và băng gạc vô trùng!",
						"result_en": "The cache holds intact rations, clean water, and sterile bandages!",
						"loot": {"canned_ration": 2, "clean_water_bottle": 2, "field_medkit": 1},
						"morale": 6.0,
					},
					{
						"weight": 32, "skill_scale": -0.25,
						"result_vi": "Tiếng phá khóa kéo đám xác sống từ hành lang tới. Mang được một phần hàng nhưng phải chạy bán sống bán chết.",
						"result_en": "The snap echoes down the concourse. You grab half the stash while sprinting past shambling shadows.",
						"loot": {"canned_ration": 1, "clean_water_bottle": 1},
						"energy": -14.0, "health": -7.0,
					},
				],
			},
			{
				"id": "take_essentials",
				"label_vi": "Chỉ lấy phần thiết yếu và xóa dấu vết (Ưu thế Y tế / Sinh tồn)",
				"label_en": "Take essentials quietly and leave no trail",
				"skill_key": "medicine",
				"outcomes": [
					{
						"weight": 85, "skill_scale": 0.25,
						"result_vi": "Chọn nhanh thuốc men và nước sạch gọn nhẹ, không gây tiếng động.",
						"result_en": "Quietly extracted the best medical kits and water without drawing attention.",
						"loot": {"field_medkit": 1, "clean_water_bottle": 2},
						"morale": 3.0,
					},
					{
						"weight": 15, "skill_scale": -0.20,
						"result_vi": "Phần lớn bên trong đã bị ẩm mốc, chỉ giữ lại được ít đồ hộp.",
						"result_en": "Moisture ruined half the box; only sealed tins remained usable.",
						"loot": {"canned_ration": 1},
					},
				],
			},
		],
	},

	# 3. A blocked railway segment (Travel)
	{
		"id": "ev_blocked_railway",
		"context": "travel",
		"one_time": false,
		"priority": 3,
		"freq": "CAB-ALERT",
		"title_vi": "Đoạn đường ray bị chướng ngại vật chắn ngang",
		"title_en": "A Blocked Railway Segment",
		"body_vi": "Phía trước cách mũi tàu 300 mét, một thân cây đổ cùng mảnh thùng xe tải chắn ngang đường ray. Cần xử lý ngay trước khi đoàn tàu va chạm.",
		"body_en": "Three hundred meters ahead, a fallen pine and rusted truck bed lie sprawled across the rails. Immediate action is required.",
		"tomasz_note_vi": "Tomasz: \"Nếu hãm tàu rồi dùng tời kéo, đầu máy sẽ không sứt mẻ gì.\"",
		"tomasz_note_en": "Tomasz: \"Brake early and winch it clear—no need to wreck the plow.\"",
		"elena_note_vi": "Elena: \"Dừng chậm thôi, va mạnh sẽ hỏng động cơ giữa đồng không mông quạnh.\"",
		"elena_note_en": "Elena: \"Slow down carefully—damaging the engine out here would be fatal.\"",
		"choices": [
			{
				"id": "brake_and_clear",
				"label_vi": "Giảm tốc, dừng tàu và dọn chướng ngại vật (Tốn thể lực & thời gian)",
				"label_en": "Brake safely and clear the track manually (Costs stamina)",
				"skill_key": "mechanics",
				"outcomes": [
					{
						"weight": 85, "skill_scale": 0.20,
						"result_vi": "Dọn sạch đường ray an toàn, còn nhặt thêm ít phế liệu thép và gỗ.",
						"result_en": "Cleared the rails cleanly and salvaged steel scrap from the wreck.",
						"loot": {"scrap_materials": 2, "construction_materials": 1},
						"energy": -10.0,
					},
					{
						"weight": 15, "skill_scale": -0.15,
						"result_vi": "Khúc gỗ nặng làm trầy xước tay khi kéo, nhưng đường ray đã thông.",
						"result_en": "Heavy timber bruised your shoulder while dragging it clear, but the line is open.",
						"energy": -14.0, "health": -6.0,
					},
				],
			},
			{
				"id": "push_slowly",
				"label_vi": "Giữ ga thấp húc gạt chướng ngại vật (Hại động cơ & tốn dầu)",
				"label_en": "Push through at low throttle (Engine wear & extra fuel)",
				"cost_fuel": 8.0,
				"outcomes": [
					{
						"weight": 60,
						"result_vi": "Mũi tàu đẩy bật đống đổ nát khỏi ray, nhưng khung gầm rung lắc và động cơ bị hao mòn.",
						"result_en": "The locomotive shoves the debris off the ballast, straining the drive train.",
						"engine_delta": -9.0, "fuel_delta": -8.0,
					},
					{
						"weight": 40,
						"result_vi": "Thanh sắt mắc vào trục kéo khiến tàu buộc phải dừng khẩn cấp kiểm tra!",
						"result_en": "Rebar snags the undercarriage, forcing an emergency halt!",
						"engine_delta": -15.0, "fuel_delta": -8.0, "emergency_stop": true,
					},
				],
			},
		],
	},

	# 4. An unstable railway bridge (Travel)
	{
		"id": "ev_unstable_bridge",
		"context": "travel",
		"one_time": true,
		"priority": 3,
		"freq": "CAB-ALERT",
		"title_vi": "Cây cầu đường sắt rung lắc mất ổn định",
		"title_en": "An Unstable Railway Bridge",
		"body_vi": "Cầu thép bắc qua khe suối phía trước bị xói mòn trụ bê tông sau nhiều tháng mưa lũ. Dầm cầu phát ra tiếng rên xiết mỗi khi gió giật.",
		"body_en": "Flooding has undercut the concrete piers of the steel trestle ahead. The girders groan with every gust of wind.",
		"choices": [
			{
				"id": "crawl_across",
				"label_vi": "Giảm xuống tốc độ Tiết kiệm bò qua cầu cẩn thận",
				"label_en": "Drop to Economy speed and crawl across carefully",
				"skill_key": "mechanics",
				"outcomes": [
					{
						"weight": 82, "skill_scale": 0.25,
						"result_vi": "Đoàn tàu lăn bánh chậm rãi qua từng nhịp dầm an toàn sang bờ bên kia.",
						"result_en": "The train creeps smoothly across the creaking spans to solid embankment.",
						"set_speed_tier": "economy",
						"morale": 4.0,
					},
					{
						"weight": 18, "skill_scale": -0.20,
						"result_vi": "Một thanh tà vẹt gãy làm xóc mạnh hệ thống điện đầu máy, nhưng vẫn vượt qua được.",
						"result_en": "A rotten tie snaps under the bogie, jolting the electrical bus, though you make it across.",
						"set_speed_tier": "economy",
						"elec_delta": -10.0,
					},
				],
			},
			{
				"id": "brace_with_parts",
				"label_vi": "Dùng 1 Phụ tùng cơ khí gia cố tạm mối nối cầu",
				"label_en": "Use 1 Mechanical Part to wedge the loose bridge joint",
				"req_item": "mechanical_parts",
				"cost_items": {"mechanical_parts": 1},
				"outcomes": [
					{
						"weight": 100,
						"result_vi": "Gia cố chắc chắn bản lề dầm cầu! Vượt cầu an toàn tuyệt đối và đánh dấu tuyến an toàn trên bản đồ.",
						"result_en": "Wedged the expansion joint tight! Crossed safely and reinforced the route.",
						"morale": 6.0,
						"discovery_vi": "Cầu đường sắt khu vực đã được gia cố tạm thời.",
						"discovery_en": "Regional steel trestle temporarily shored up for safe passage.",
					},
				],
			},
		],
	},

	# 5. A damaged fuel container (Scavenging / Station)
	{
		"id": "ev_damaged_fuel_tank",
		"context": "scavenging",
		"location_types": ["fuel_storage", "industrial_depot", "rural_settlement"],
		"one_time": false,
		"priority": 2,
		"freq": "148.4 MHz",
		"title_vi": "Bồn chứa dầu diesel bị rò rỉ",
		"title_en": "A Damaged Fuel Container",
		"body_vi": "Một bồn dầu công nghiệp bị thủng van xả đang rỉ dầu chậm ra nền xi măng. Vẫn còn đủ dầu để rút đầy ít nhất 2 can nếu bịt áp suất kịp thời.",
		"body_en": "A corroded industrial diesel cistern is weeping fuel from a cracked valve. There is enough left to fill two jerrycans if you control the pressure.",
		"choices": [
			{
				"id": "siphon_carefully",
				"label_vi": "Khóa van áp và rút dầu cẩn thận (Ưu thế Cơ khí)",
				"label_en": "Bleed valve pressure & siphon carefully (Mechanics bonus)",
				"skill_key": "mechanics",
				"bonus_item": "railway_wrench",
				"outcomes": [
					{
						"weight": 74, "skill_scale": 0.40,
						"result_vi": "Bịt rò rỉ thành công! Rút gọn 2 can dầu diesel sạch mang về tàu.",
						"result_en": "Sealed the valve cleanly! Recovered 2 full jerrycans of diesel.",
						"loot": {"diesel_jerrycan": 2},
						"morale": 4.0,
					},
					{
						"weight": 26, "skill_scale": -0.30,
						"result_vi": "Van vỡ phun dầu dính quần áo, chỉ hứng kịp 1 can và phải rửa mắt vội.",
						"result_en": "The gasket blew mid-siphon—salvaged 1 can while choking on harsh fumes.",
						"loot": {"diesel_jerrycan": 1},
						"health": -5.0, "energy": -6.0,
					},
				],
			},
			{
				"id": "quick_fill_one",
				"label_vi": "Hứng nhanh 1 can rồi rút ngay",
				"label_en": "Quickly fill 1 can and pull back",
				"outcomes": [
					{
						"weight": 100,
						"result_vi": "Lấy nhanh 1 can dầu diesel an toàn mà không tốn nhiều sức.",
						"result_en": "Filled 1 diesel can safely with minimal exposure.",
						"loot": {"diesel_jerrycan": 1},
					},
				],
			},
		],
	},

	# 6. A mysterious radio transmission (Station)
	{
		"id": "ev_mysterious_radio",
		"context": "station",
		"one_time": true,
		"priority": 3,
		"freq": "156.2 MHz",
		"title_vi": "Tín hiệu radio bí ẩn lặp lại trên băng sóng ngắn",
		"title_en": "A Mysterious Radio Transmission",
		"body_vi": "Giữa tiếng nhiễu mưa, một giọng đọc mã số lặp đi lặp lại tọa độ tuyến ray phía đông: '...Trạm Khu 9... hồ sơ định cư còn nguyên... đường ray nam bị toa bồn chặn...'",
		"body_en": "Through rain static, an automated voice repeats eastern rail coordinates: '...Sector 9 terminal... settlement archives intact... south viaduct blocked by derailed tankers...'",
		"choices": [
			{
				"id": "decode_coordinates",
				"label_vi": "Ghi chép và giải mã tọa độ tuyến ray",
				"label_en": "Transcribe and triangulate the railway coordinates",
				"outcomes": [
					{
						"weight": 100,
						"result_vi": "Giải mã thành công! Đã đánh dấu thêm vị trí Kho dầu Korsakov và Trung tâm sơ tán Khu 9 trên bản đồ đường sắt.",
						"result_en": "Decoded! Marked Korsakov Diesel Reserve and Sector 9 Evacuation Center on the railway map.",
						"discover_locations": ["diesel_fuel_depot", "evacuation_center"],
						"morale": 6.0,
						"discovery_vi": "Tín hiệu Khu 9 xác nhận tài liệu định cư vẫn còn ở cuối tuyến đông.",
						"discovery_en": "Sector 9 relay confirms settlement blueprints remain at the eastern terminal.",
					},
				],
			},
			{
				"id": "reply_on_band",
				"label_vi": "Phát tín hiệu phản hồi tìm người còn sống",
				"label_en": "Broadcast a reply asking for live survivors",
				"outcomes": [
					{
						"weight": 60,
						"result_vi": "Một giọng khàn đáp lại ngắn ngủi trước khi mất sóng — hẹn gặp trên băng tần khẩn cấp sắp tới!",
						"result_en": "A hoarse voice replies briefly before fading—promising a follow-up transmission soon!",
						"discover_locations": ["industrial_freight_depot", "rural_farming_settlement"],
						"queue_followup": "ev_convoy_followup",
						"morale": 8.0,
					},
					{
						"weight": 40,
						"result_vi": "Chỉ có tiếng lặp tự động. Tuy nhiên đã xác định thêm vị trí hai ga kế tiếp.",
						"result_en": "Only an automated loop answers, though the signal pinpointed the next two stations.",
						"discover_locations": ["industrial_freight_depot", "rural_farming_settlement"],
						"morale": -2.0,
					},
				],
			},
		],
	},

	# 7. A distant survivor distress signal (Station / Travel)
	{
		"id": "ev_distress_signal",
		"context": "station",
		"one_time": true,
		"priority": 3,
		"freq": "121.5 MHz",
		"title_vi": "Tín hiệu cầu cứu từ xa",
		"title_en": "A Distant Survivor Distress Signal",
		"body_vi": "Một nhóm người sống sót bị mắc kẹt ở thị trấn lân cận phát tín hiệu cầu cứu yếu ớt, xin hướng dẫn tuyến đường thoát khỏi vòng vây xác sống và xin tọa độ kho thuốc.",
		"body_en": "A trapped group in a nearby town broadcasts a weak distress call, pleading for safe rail landmarks and medical guidance.",
		"choices": [
			{
				"id": "guide_over_radio",
				"label_vi": "Dành thời gian dẫn đường và hướng dẫn sơ cứu qua radio (Ưu thế Y tế)",
				"label_en": "Stay on radio to guide them & give medical instructions (Medicine bonus)",
				"skill_key": "medicine",
				"outcomes": [
					{
						"weight": 78, "skill_scale": 0.35,
						"result_vi": "Họ thoát khỏi khu bị vây và để lại mã khóa kho tiếp tế cho đoàn tàu của bạn để cảm ơn!",
						"result_en": "They escaped the perimeter and shared coordinates to a hidden supply stash in gratitude!",
						"discover_locations": ["abandoned_hospital", "blackwood_town"],
						"queue_followup": "ev_convoy_followup",
						"morale": 12.0, "energy": -6.0,
					},
					{
						"weight": 22, "skill_scale": -0.25,
						"result_vi": "Sóng đột ngột tắt lịm giữa tiếng la hét. Bạn chỉ còn biết đánh dấu khu vực nguy hiểm trên bản đồ.",
						"result_en": "The signal cuts dead amid shouting. You mark the hazard zone in grim silence.",
						"discover_locations": ["blackwood_town"],
						"morale": -8.0, "energy": -4.0,
					},
				],
			},
			{
				"id": "stay_silent_listen",
				"label_vi": "Giữ im lặng vô tuyến, chỉ ghi nhận vị trí nguy hiểm",
				"label_en": "Maintain radio silence and log the danger coordinates",
				"outcomes": [
					{
						"weight": 100,
						"result_vi": "Không để lộ tần số đoàn tàu. Đánh dấu Bệnh viện St. Jude và Blackwood trên bản đồ.",
						"result_en": "Kept the train's frequency concealed while logging St. Jude Hospital and Blackwood.",
						"discover_locations": ["abandoned_hospital", "blackwood_town"],
						"morale": -4.0,
					},
				],
			},
		],
	},

	# 8. A locked medical storage room (Scavenging)
	{
		"id": "ev_locked_med_room",
		"context": "scavenging",
		"location_types": ["hospital_district", "evacuation_center"],
		"one_time": false,
		"priority": 3,
		"freq": "148.4 MHz",
		"title_vi": "Phòng kho dược bị khóa chốt thép",
		"title_en": "A Locked Medical Storage Room",
		"body_vi": "Qua ô kính mờ của phòng dược, nhiều hộp kháng sinh và túi nước muối vẫn nằm gọn trên kệ. Nhưng cửa dùng khóa chốt cơ điện hạng nặng.",
		"body_en": "Through reinforced dispensary glass, sealed antibiotic cartons line the shelves—but the door is secured by a heavy steel deadbolt.",
		"choices": [
			{
				"id": "bypass_lock",
				"label_vi": "Tháo bản lề / bẻ chốt bằng dụng cụ (Ưu thế Cơ khí)",
				"label_en": "Bypass latch with tools (Mechanics bonus)",
				"skill_key": "mechanics",
				"bonus_item": "mechanical_tools",
				"outcomes": [
					{
						"weight": 70, "skill_scale": 0.45,
						"result_vi": "Bật chốt thành công! Thu về nhiều bộ y tế và tài liệu kỹ thuật y tế.",
						"result_en": "Latch gave way cleanly! Recovered multiple medical kits and technical notes.",
						"loot": {"field_medkit": 2, "clean_water_bottle": 1, "settlement_tech": 1},
						"morale": 6.0,
					},
					{
						"weight": 30, "skill_scale": -0.35,
						"result_vi": "Chuông báo động dự phòng hú ngắn khi cạy cửa! Chỉ kịp lấy 1 bộ thuốc rồi thoát khẩn.",
						"result_en": "A backup buzzer shrieks briefly! You snatch 1 medkit and sprint clear.",
						"loot": {"field_medkit": 1},
						"energy": -12.0, "health": -8.0,
					},
				],
			},
			{
				"id": "reach_through_vent",
				"label_vi": "Luồn qua cửa thông gió nhỏ (Ưu thế Y tế / Khéo léo)",
				"label_en": "Reach through upper service hatch (Medicine / Survival bonus)",
				"skill_key": "medicine",
				"outcomes": [
					{
						"weight": 76, "skill_scale": 0.35,
						"result_vi": "Xác định đúng hộp kháng sinh quý giá nhất và kéo ra an toàn.",
						"result_en": "Identified the highest-grade antibiotics and extracted them safely.",
						"loot": {"field_medkit": 2},
						"energy": -6.0,
					},
					{
						"weight": 24, "skill_scale": -0.25,
						"result_vi": "Mảnh kính vỡ cứa vào tay khi với đồ, nhưng vẫn lấy được 1 bộ sơ cứu.",
						"result_en": "Broken glass nicked your forearm, though you still grabbed a first-aid kit.",
						"loot": {"field_medkit": 1},
						"health": -9.0, "infection": 6.0,
					},
				],
			},
		],
	},

	# 9. Mechanical failure during travel (Travel)
	{
		"id": "ev_travel_mech_fault",
		"context": "travel",
		"one_time": false,
		"priority": 3,
		"freq": "ENG-WARN",
		"title_vi": "Sự cố áp suất động cơ giữa hành trình",
		"title_en": "Mechanical Failure During Travel",
		"body_vi": "Còi cảnh báo buồng máy ré lên: áp suất dầu bôi trơn tụt mạnh và đường ống làm mát phì hơi nóng. Nếu không xử lý ngay, động cơ có thể bó cứng.",
		"body_en": "Engine-room alarm shrieks: oil pressure is plummeting and a coolant line hisses steam. Ignoring it risks seizing the prime mover.",
		"choices": [
			{
				"id": "emergency_patch",
				"label_vi": "Dùng 1 Phụ tùng cơ khí thay gioăng ngay (Ưu thế Cơ khí)",
				"label_en": "Spend 1 Mechanical Part to clamp the line (Mechanics bonus)",
				"req_item": "mechanical_parts",
				"cost_items": {"mechanical_parts": 1},
				"skill_key": "mechanics",
				"outcomes": [
					{
						"weight": 85, "skill_scale": 0.25,
						"result_vi": "Khắc phục triệt để rò rỉ áp suất! Động cơ ổn định trở lại và chạy êm hơn.",
						"result_en": "Clamped and re-sealed the line! Engine pressure stabilizes cleanly.",
						"engine_delta": 10.0, "energy": -6.0, "morale": 4.0,
					},
					{
						"weight": 15, "skill_scale": -0.15,
						"result_vi": "Bị bỏng hơi nhẹ ở tay nhưng đã chặn được sự cố trước khi hỏng nặng.",
						"result_en": "Steam scalded your wrist slightly, but the fault was contained.",
						"engine_delta": 4.0, "health": -6.0, "energy": -8.0,
					},
				],
			},
			{
				"id": "coast_and_cool",
				"label_vi": "Kéo phanh dừng tạm để động cơ hạ nhiệt (Không tốn phụ tùng)",
				"label_en": "Halt the train to let the engine cool down (No parts spent)",
				"outcomes": [
					{
						"weight": 100,
						"result_vi": "Dừng tàu kịp thời trước khi cháy máy, nhưng động cơ vẫn hao mòn thêm.",
						"result_en": "Stopped in time to avoid seizure, though engine wear increased.",
						"engine_delta": -10.0, "emergency_stop": true,
					},
				],
			},
		],
	},

	# 10. A missing evacuation convoy (Station / Scavenging)
	{
		"id": "ev_missing_convoy",
		"context": "station",
		"location_types": ["rural_settlement", "urban_outskirts", "evacuation_center", "abandoned_station"],
		"one_time": true,
		"priority": 2,
		"freq": "152.0 MHz",
		"title_vi": "Dấu vết đoàn xe sơ tán mất tích",
		"title_en": "A Missing Evacuation Convoy",
		"body_vi": "Bên rìa sân ga có ba xe tải sơ tán nằm chỏng chơ cùng nhật ký hành trình ướt mưa. Nhật ký ghi đoàn xe từng chở hạt giống và tài liệu định cư về phía đông.",
		"body_en": "Three stalled evacuation trucks line the station yard beside a rain-soaked manifest. They carried agricultural seeds and settlement plans heading east.",
		"choices": [
			{
				"id": "search_manifest_cab",
				"label_vi": "Lần theo nhật ký kiểm tra thùng xe đầu đoàn",
				"label_en": "Follow the manifest and inspect the lead truck",
				"skill_key": "survival",
				"outcomes": [
					{
						"weight": 78, "skill_scale": 0.25,
						"result_vi": "Tìm thấy hộp hạt giống chống ẩm và bản ghi lộ trình của đoàn sơ tán!",
						"result_en": "Found vacuum-sealed seed packs and the convoy's eastern route log!",
						"loot": {"seeds": 2, "canned_ration": 1},
						"queue_followup": "ev_convoy_followup",
						"discovery_vi": "Nhật ký đoàn sơ tán chỉ ra một kho dự trữ gần tuyến đông.",
						"discovery_en": "Evacuation convoy manifest points to a supply cache along the eastern line.",
						"morale": 5.0,
					},
					{
						"weight": 22, "skill_scale": -0.20,
						"result_vi": "Thùng xe đã bị lục tung, chỉ còn ít lương thực khô và dấu máu cũ.",
						"result_en": "The cargo bed was picked over; only dried provisions and grim traces remain.",
						"loot": {"raw_ingredients": 2},
						"morale": -4.0,
					},
				],
			},
			{
				"id": "salvage_truck_parts",
				"label_vi": "Tháo phụ tùng và linh kiện điện từ xe tải",
				"label_en": "Strip mechanical and electrical parts from the trucks",
				"skill_key": "mechanics",
				"outcomes": [
					{
						"weight": 100,
						"result_vi": "Tháo được bộ rơ-le điện và phụ tùng cơ khí còn dùng tốt.",
						"result_en": "Recovered intact alternator relays and mechanical fittings.",
						"loot": {"mechanical_parts": 2, "electrical_components": 2},
						"energy": -5.0,
					},
				],
			},
		],
	},

	# 11. A dangerous approaching storm (Travel)
	{
		"id": "ev_approaching_storm",
		"context": "travel",
		"one_time": false,
		"priority": 2,
		"freq": "WX-ALERT",
		"title_vi": "Cơn bão lạnh nguy hiểm đang ập tới",
		"title_en": "A Dangerous Approaching Storm",
		"body_vi": "Mây đen đặc quánh cuộn xuống đường ray, gió giật mạnh và mưa đá bắt đầu gõ dữ dội lên kính buồng lái. Tầm nhìn giảm nhanh.",
		"body_en": "Black storm clouds drop over the rails as freezing squalls lash the cab windows. Visibility is collapsing fast.",
		"choices": [
			{
				"id": "slow_steady_storm",
				"label_vi": "Hạ tốc độ, bật đèn pha tối đa và đi xuyên bão",
				"label_en": "Reduce speed, run headlights, and push carefully through",
				"outcomes": [
					{
						"weight": 100,
						"result_vi": "Đoàn tàu giữ vững cân bằng trong bão lớn. Tốn thêm ít dầu nhưng mọi thứ an toàn.",
						"result_en": "The train holds steady in the squall. Slightly higher fuel burn, zero damage.",
						"set_speed_tier": "economy",
						"fuel_delta": -5.0,
						"temp_boost": -0.2,
					},
				],
			},
			{
				"id": "outrun_storm",
				"label_vi": "Đẩy ga vượt nhanh khỏi tâm bão (Rủi ro hệ thống điện)",
				"label_en": "Push speed to outrun the storm front (Electrical risk)",
				"skill_key": "mechanics",
				"outcomes": [
					{
						"weight": 58, "skill_scale": 0.30,
						"result_vi": "Vượt khỏi vùng mưa đá nhanh chóng! Tiết kiệm thời gian nhưng tốn thêm nhiên liệu.",
						"result_en": "Cleared the worst of the squall ahead of schedule at higher fuel cost.",
						"fuel_delta": -10.0, "morale": 3.0,
					},
					{
						"weight": 42, "skill_scale": -0.25,
						"result_vi": "Sét đánh gần đường dây làm chập nhẹ tủ phân phối điện đầu máy!",
						"result_en": "A nearby lightning strike surges the locomotive electrical bus!",
						"fuel_delta": -8.0, "elec_delta": -14.0, "morale": -4.0,
					},
				],
			},
		],
	},

	# 12. An unexpected supply discovery (Scavenging)
	{
		"id": "ev_unexpected_supply",
		"context": "scavenging",
		"one_time": false,
		"priority": 1,
		"freq": "148.4 MHz",
		"title_vi": "Phát hiện kho vật tư giấu kín bất ngờ",
		"title_en": "An Unexpected Supply Discovery",
		"body_vi": "Dưới tấm ván sàn lỏng lẻo có một hầm chứa nhỏ của cư dân trước đây: đồ hộp, bình nước, và một hộp hạt giống cùng kỷ vật gia đình.",
		"body_en": "Beneath loose floorboards lies a hidden pre-collapse cellar: preserved tins, water jugs, seed packets, and a tin of family letters.",
		"choices": [
			{
				"id": "pack_carefully",
				"label_vi": "Đóng gói kỹ toàn bộ nhu yếu phẩm (Ưu thế Sinh tồn)",
				"label_en": "Pack the cache methodically (Survival bonus)",
				"skill_key": "survival",
				"outcomes": [
					{
						"weight": 100,
						"result_vi": "Thu hồi trọn vẹn kho giấu kín mà không làm hỏng đồ nào!",
						"result_en": "Recovered the entire hidden cache intact!",
						"loot": {"raw_ingredients": 2, "clean_water_bottle": 2, "seeds": 1, "personal_keepsakes": 1},
						"morale": 7.0,
					},
				],
			},
			{
				"id": "prioritize_building_parts",
				"label_vi": "Ưu tiên tìm thêm vật liệu & dụng cụ quanh hầm",
				"label_en": "Search the surrounding cellar for tools and construction supplies",
				"outcomes": [
					{
						"weight": 100,
						"result_vi": "Tìm thêm được vật liệu xây dựng và phụ tùng cơ khí chất lượng tốt.",
						"result_en": "Found solid construction materials and mechanical fittings tucked beside the crates.",
						"loot": {"construction_materials": 2, "mechanical_parts": 2, "canned_ration": 1},
						"morale": 4.0,
					},
				],
			},
		],
	},

	# 13. Collapsed pharmacy shelf (Scavenging — Elena shines)
	{
		"id": "ev_collapsed_pharmacy",
		"context": "scavenging",
		"location_types": ["hospital_district", "urban_outskirts", "evacuation_center"],
		"one_time": false,
		"priority": 2,
		"freq": "148.4 MHz",
		"title_vi": "Kệ thuốc đổ sập trong phòng khám",
		"title_en": "Collapsed Pharmacy Shelving",
		"body_vi": "Nhiều lọ thuốc vỡ trộn lẫn với ống tiêm vô trùng và kháng sinh dưới giá sắt sập. Cần kiến thức y tế để phân loại thuốc còn hạn sử dụng.",
		"body_en": "Shattered glass mixes with intact ampoules and antibiotics beneath toppled shelving. Sorting safe vials requires medical training.",
		"choices": [
			{
				"id": "triage_meds",
				"label_vi": "Phân loại cẩn thận thuốc còn hạn (Ưu thế lớn cho Y tế)",
				"label_en": "Carefully triage viable medication (Strong Medicine bonus)",
				"skill_key": "medicine",
				"outcomes": [
					{
						"weight": 60, "skill_scale": 0.55,
						"result_vi": "Phân loại chính xác 2 bộ băng gạc & kháng sinh đạt chuẩn vô trùng!",
						"result_en": "Accurately salvaged 2 sterile antibiotic and dressing kits!",
						"loot": {"field_medkit": 2},
						"morale": 5.0,
					},
					{
						"weight": 40, "skill_scale": -0.45,
						"result_vi": "Không phân biệt chắc chắn được phần lớn nhãn mờ, chỉ lấy được 1 bộ cơ bản và bị trầy tay.",
						"result_en": "Faded labels forced caution; only 1 basic kit recovered with a minor cut.",
						"loot": {"field_medkit": 1},
						"health": -5.0,
					},
				],
			},
			{
				"id": "grab_water_bandages",
				"label_vi": "Chỉ lấy băng cuộn và nước tinh khiết bên ngoài",
				"label_en": "Take only clean water and outer bandages safely",
				"outcomes": [
					{
						"weight": 100,
						"result_vi": "An toàn lấy được nước sạch và một phần băng gạc.",
						"result_en": "Safely collected clean water canisters and outer dressings.",
						"loot": {"clean_water_bottle": 2, "field_medkit": 1},
					},
				],
			},
		],
	},

	# 14. Derelict signal box (Station — Tomasz shines, can clear blocked route!)
	{
		"id": "ev_signal_box_salvage",
		"context": "station",
		"location_types": ["forest_siding", "industrial_depot", "fuel_storage", "abandoned_station"],
		"one_time": true,
		"priority": 2,
		"freq": "RAIL-BOX",
		"title_vi": "Trạm ghi tín hiệu đường sắt bỏ hoang",
		"title_en": "Derelict Railway Signal Box",
		"body_vi": "Bên cạnh đường ray có trạm gác ghi điện cũ vẫn còn cần gạt chuyển nhánh và bảng mạch rơ-le. Nếu sửa được bộ ghi, có thể chuyển hướng vượt qua đoạn ray bị toa bồn chặn phía nam.",
		"body_en": "Beside the siding stands an old electrical signal tower with intact switch levers and relays. Restoring it could route a bypass around the blocked southern viaduct.",
		"choices": [
			{
				"id": "restore_switchgear",
				"label_vi": "Nối lại rơ-le mở tuyến nhánh phụ phía nam (Ưu thế Cơ khí)",
				"label_en": "Rewire relays to unlock the southern bypass track (Mechanics bonus)",
				"skill_key": "mechanics",
				"outcomes": [
					{
						"weight": 72, "skill_scale": 0.40,
						"result_vi": "Bộ chuyển ghi hoạt động! Đã mở được tuyến nhánh giữa Kho dầu Korsakov và Trung tâm sơ tán Khu 9!",
						"result_en": "Switchgear engaged! Cleared the bypass route between Korsakov Diesel Reserve and Sector 9!",
						"unblock_edge": ["diesel_fuel_depot", "evacuation_center"],
						"loot": {"electrical_components": 1},
						"morale": 8.0,
						"discovery_vi": "Tuyến nhánh phụ từ Kho dầu Korsakov tới Khu 9 đã được thông tuyến.",
						"discovery_en": "Southern bypass track from Korsakov Diesel Reserve to Sector 9 is now passable.",
					},
					{
						"weight": 28, "skill_scale": -0.30,
						"result_vi": "Bảng mạch cháy khét không kích hoạt được cần ghi, nhưng vẫn thu hồi được linh kiện điện.",
						"result_en": "The main relay fused out before switching, though usable electrical parts were salvaged.",
						"loot": {"electrical_components": 2},
						"energy": -6.0,
					},
				],
			},
			{
				"id": "strip_relays",
				"label_vi": "Tháo toàn bộ linh kiện điện & phụ tùng mang lên tàu",
				"label_en": "Strip all electrical relays and mechanical parts for the train",
				"outcomes": [
					{
						"weight": 100,
						"result_vi": "Thu hồi được linh kiện điện và phụ tùng cơ khí cho tàu.",
						"result_en": "Stripped useful electrical components and mechanical fittings.",
						"loot": {"electrical_components": 2, "mechanical_parts": 1},
					},
				],
			},
		],
	},

	# 15. Infected perimeter shifting (Scavenging — tense radio decision)
	{
		"id": "ev_infected_perimeter",
		"context": "scavenging",
		"location_types": ["hospital_district", "urban_outskirts", "fuel_storage", "evacuation_center"],
		"one_time": false,
		"priority": 3,
		"freq": "148.4 MHz",
		"title_vi": "Bầy xác sống di chuyển về phía lối ra",
		"title_en": "Infected Perimeter Shifting Toward Exit",
		"body_vi": "Giọng thở gấp qua bộ đàm: một nhóm xác sống đang lang thang từ phố chính cắt ngang con đường quay lại đoàn tàu. Nếu nán lại tìm đồ thêm sẽ rất khó rút ra.",
		"body_en": "Harsh whispers over the radio: a wandering cluster of infected is drifting across the return path to the train. Lingering risks being cut off.",
		"choices": [
			{
				"id": "push_quiet_loot",
				"label_vi": "Nấp chờ rồi vòng lối sau gom thêm đồ (Ưu thế Tốc độ / Đèn pin)",
				"label_en": "Hide, flank the alley, and grab extra supplies (Speed / Flashlight bonus)",
				"skill_key": "movement_speed",
				"bonus_item": "flashlight",
				"outcomes": [
					{
						"weight": 62, "skill_scale": 0.42,
						"result_vi": "Lách qua con hẻm tối gọn gàng, gom thêm được kiện hàng giá trị mà không bị phát hiện!",
						"result_en": "Slipped down the service alley unseen and secured an extra supply bundle!",
						"loot": {"canned_ration": 2, "field_medkit": 1, "mechanical_parts": 1},
						"energy": -8.0,
					},
					{
						"weight": 38, "skill_scale": -0.35,
						"result_vi": "Bị phát hiện khi băng qua hàng rào! Chạy thoát về phía đường ray nhưng bị thương và mất sức.",
						"result_en": "Spotted crossing the fence! Broke free toward the tracks, injured and winded.",
						"health": -16.0, "energy": -14.0, "morale": -8.0, "infection": 8.0,
					},
				],
			},
			{
				"id": "retreat_early",
				"label_vi": "Ra lệnh rút ngay về tàu (Hủy phần tìm kiếm còn lại để bảo toàn tính mạng)",
				"label_en": "Order immediate retreat to the train (Abort remaining search safely)",
				"outcomes": [
					{
						"weight": 100,
						"result_vi": "Rút lui kịp thời trước khi lối về bị chặn kín. Bảo toàn an toàn tính mạng!",
						"result_en": "Pulled out before the exit closed. Returned safely with what was already packed.",
						"abort_expedition": true,
						"energy": -4.0,
					},
				],
			},
		],
	},

	# 16. Frozen/rusting station water tower (Station)
	{
		"id": "ev_frozen_water_tower",
		"context": "station",
		"location_types": ["abandoned_station", "forest_siding", "rural_settlement"],
		"one_time": false,
		"priority": 1,
		"freq": "LOCAL",
		"title_vi": "Tháp nước đường sắt cũ bên sân ga",
		"title_en": "Weathered Station Water Tower",
		"body_vi": "Tháp nước cấp hơi cũ của nhà ga vẫn đọng nước mưa trong bồn lắng. Nếu mở van xả đáy có thể hứng thêm nhiều bình nước dự trữ.",
		"body_en": "The old locomotive water tower still holds collected rainwater in its settling tank. Opening the drain valve could replenish your canisters.",
		"choices": [
			{
				"id": "collect_water",
				"label_vi": "Mở van xả hứng nước mưa dự trữ",
				"label_en": "Open the drain valve and fill rainwater canisters",
				"outcomes": [
					{
						"weight": 100,
						"result_vi": "Hứng đầy 3 bình nước mưa và 1 bình nước lọc sạch mang lên tàu.",
						"result_en": "Collected 3 rainwater canisters and 1 clean water reserve for the galley.",
						"loot": {"rainwater_canister": 3, "clean_water_bottle": 1},
						"energy": -4.0,
					},
				],
			},
			{
				"id": "skip_tower",
				"label_vi": "Bỏ qua để tiết kiệm thể lực",
				"label_en": "Leave it to conserve stamina",
				"outcomes": [
					{
						"weight": 100,
						"result_vi": "Giữ sức cho những công việc cấp bách hơn trên tàu.",
						"result_en": "Conserved energy for higher-priority duties onboard.",
					},
				],
			},
		],
	},

	# 17. Hostile static chatter on railway band (Travel)
	{
		"id": "ev_bandit_static",
		"context": "travel",
		"one_time": false,
		"priority": 2,
		"freq": "154.9 MHz",
		"title_vi": "Nhiễu đàm thoại đáng ngờ dọc tuyến ray",
		"title_en": "Suspicious Chatter on Railway Frequency",
		"body_vi": "Đài sóng ngắn bắt được đoạn trao đổi đứt quãng của nhóm cướp đường sắt nhắc tới tiếng động cơ diesel phía tây. Chúng có thể đang gài bẫy quanh ga kế tiếp.",
		"body_en": "Shortwave picks up fragmented chatter from rail scavengers noting a diesel engine approaching from the west.",
		"choices": [
			{
				"id": "run_dark",
				"label_vi": "Tắt đèn pha và hạ tốc độ lướt êm qua đoạn đèo",
				"label_en": "Kill headlights and glide past at Economy speed",
				"outcomes": [
					{
						"weight": 100,
						"result_vi": "Tắt đèn pha giảm tiếng ồn động cơ, lặng lẽ vượt qua khu vực đáng ngờ an toàn.",
						"result_en": "Ran dark and quiet past the ridge without drawing attention.",
						"set_speed_tier": "economy",
						"headlights_off": true,
						"morale": 2.0,
					},
				],
			},
			{
				"id": "full_steam_ahead",
				"label_vi": "Tăng tốc vượt nhanh không cho chúng kịp chặn đường",
				"label_en": "Push to Fast speed before anyone can block the line",
				"outcomes": [
					{
						"weight": 100,
						"result_vi": "Đoàn tàu rầm rầm phóng qua đoạn hẹp, bỏ lại vùng nghi vấn phía sau (tốn thêm dầu).",
						"result_en": "Barrelled through the cut at high speed, leaving the hazard behind (extra fuel used).",
						"set_speed_tier": "fast",
						"fuel_delta": -7.0,
						"engine_delta": -3.0,
					},
				],
			},
		],
	},

	# 18. Follow-up Event: Convoy Relay Coordinates (Station / Travel)
	{
		"id": "ev_convoy_followup",
		"context": "station",
		"one_time": true,
		"followup_only": true,
		"priority": 4,
		"freq": "156.2 MHz",
		"title_vi": "Tín hiệu phản hồi: Kho dự trữ của đoàn sơ tán",
		"title_en": "Follow-Up Signal: Convoy Reserve Cache",
		"body_vi": "Đúng như manh mối trước đó, tín hiệu vô tuyến xác nhận vị trí một container kỹ thuật giấu cạnh đường ray chứa bản vẽ công nghệ định cư và can dầu diesel dự phòng.",
		"body_en": "Just as the earlier lead promised, a radio beacon pinpoints a hidden rail container holding settlement blueprints and emergency diesel.",
		"choices": [
			{
				"id": "recover_convoy_cache",
				"label_vi": "Thu hồi container dự trữ ngay bên đường ray",
				"label_en": "Recover the trackside reserve container",
				"outcomes": [
					{
						"weight": 100,
						"result_vi": "Thu được Tài liệu công nghệ định cư, 2 can dầu diesel và 1 túi hạt giống!",
						"result_en": "Recovered Settlement Tech Blueprints, 2 diesel jerrycans, and agricultural seeds!",
						"loot": {"settlement_tech": 1, "diesel_jerrycan": 2, "seeds": 1},
						"morale": 10.0,
						"discovery_vi": "Thu hồi thành công container kỹ thuật của đoàn sơ tán.",
						"discovery_en": "Recovered technical archive container from the lost evacuation convoy.",
					},
				],
			},
		],
	},

	# =========================================================================
	# V0.6.0: +10 HIGH-STAKES MORAL DILEMMAS, RECRUITMENT & THREAT EVENTS (19..28)
	# =========================================================================

	# 19. Refugee family begging for medicine at station
	{
		"id": "ev_refugee_family_meds",
		"context": "station",
		"location_types": ["abandoned_station", "rural_settlement", "urban_outskirts", "hospital_district"],
		"one_time": true,
		"priority": 4,
		"freq": "149.1 MHz",
		"title_vi": "Gia đình tị nạn cầu xin thuốc hạ sốt",
		"title_en": "Refugee Family Begging for Medicine",
		"body_vi": "Một người mẹ bế đứa trẻ sốt cao gõ vào cửa toa dưới màn mưa lạnh. Họ không có vũ khí, chỉ xin một bộ băng gạc kháng sinh hoặc bình nước sạch để cầm cự qua đêm.",
		"body_en": "A shivering mother cradling a feverish boy taps on the lower carriage door in the freezing rain. Unarmed, she pleads for antibiotics or clean water to survive the night.",
		"tomasz_note_vi": "Tomasz: \"Thuốc của chúng ta cũng chẳng dư dả, nhưng bỏ mặc đứa nhỏ thì nặng lòng lắm.\"",
		"tomasz_note_en": "Tomasz: \"Our own medkits are thin, though turning away a sick kid sits heavy.\"",
		"elena_note_vi": "Elena: \"Cơn sốt đó là nhiễm trùng phổi, không phải vết cắn. Một liều kháng sinh sẽ cứu mạng thằng bé!\"",
		"elena_note_en": "Elena: \"That fever is chest infection, not a bite. One dose of antibiotics will save his life!\"",
		"choices": [
			{
				"id": "share_medkit",
				"label_vi": "Đưa 1 Băng gạc & Kháng sinh cho đứa trẻ",
				"label_en": "Give 1 Medical Bandages & Antibiotics",
				"cost_items": {"field_medkit": 1},
				"outcomes": [
					{
						"weight": 100,
						"result_vi": "Người mẹ bật khóc cảm tạ và chỉ dấu phấn dẫn tới kho dự phòng ở ngầm đường ray phía trước.",
						"result_en": "The mother weeps in gratitude and sketches chalk markers leading to a hidden culvert cache ahead.",
						"moral_kindness": 1.25,
						"morale": 4.0,
						"queue_followup": "ev_refugee_gratitude_cache",
					},
				],
			},
			{
				"id": "share_water_only",
				"label_vi": "Chỉ chia sẻ 1 bình Nước sạch",
				"label_en": "Spare 1 Clean Water bottle only",
				"cost_items": {"clean_water_bottle": 1},
				"outcomes": [
					{
						"weight": 100,
						"result_vi": "Ít nhất đứa bé cũng có nước sạch hạ nhiệt trước khi họ rời sân ga.",
						"result_en": "At least the child has clean water before they slip back into the fog.",
						"moral_kindness": 0.45,
					},
				],
			},
			{
				"id": "refuse_bolt_door",
				"label_vi": "Khóa chặt cửa toa và từ chối",
				"label_en": "Bolt the carriage door and refuse",
				"outcomes": [
					{
						"weight": 100,
						"result_vi": "Tiếng ho của đứa trẻ xa dần trong mưa lạnh. Sự im lặng trong toa nặng nề như chì.",
						"result_en": "The boy's coughing fades into the freezing rain. Inside the carriage, the silence feels like lead.",
						"moral_kindness": -1.30,
					},
				],
			},
		],
	},

	# 20. Delayed Follow-up: Refugee family's chalk-marked cache
	{
		"id": "ev_refugee_gratitude_cache",
		"context": "travel",
		"location_types": [],
		"one_time": true,
		"followup_only": true,
		"priority": 4,
		"freq": "149.1 MHz",
		"title_vi": "Dấu phấn bên cống ngầm: Món quà đáp lễ",
		"title_en": "Chalk Marks by the Culvert: A Debt Repaid",
		"body_vi": "Đúng như lời người mẹ ở ga trước, ba vạch phấn trắng dưới chân cầu dẫn tới hòm sắt bọc vải dầu chưa ai đụng tới.",
		"body_en": "Just as the refugee mother promised, three white chalk marks beneath an overpass point to an untouched tarpaulin chest.",
		"choices": [
			{
				"id": "collect_gratitude_cache",
				"label_vi": "Dừng ngắn thu hồi hòm vật tư",
				"label_en": "Pause briefly to recover the chest",
				"outcomes": [
					{
						"weight": 100,
						"result_vi": "Bên trong có 1 can dầu Diesel 50L, 2 túi hạt giống và phụ tùng cơ khí khô ráo!",
						"result_en": "Inside lie a 50L diesel jerrycan, 2 seed packets, and dry mechanical parts!",
						"loot": {"diesel_jerrycan": 1, "seeds": 2, "mechanical_parts": 2},
						"moral_kindness": 0.5,
						"morale": 6.0,
					},
				],
			},
		],
	},

	# 21. Desperate survivor recruitment at station platform
	{
		"id": "ev_recruit_watchman_platform",
		"context": "station",
		"location_types": ["abandoned_station", "industrial_depot", "fuel_storage", "forest_siding"],
		"one_time": false,
		"priority": 4,
		"freq": "151.8 MHz",
		"title_vi": "Người sống sót đơn độc xin lên tàu",
		"title_en": "Lone Survivor Asking to Board the Train",
		"body_vi": "Một người sống sót cầm đèn pin đứng trên bậc ke ga bị bao vây bởi sương mù: \"Tôi biết canh đêm, biết trồng trọt và sửa việc vặt. Cho tôi đi cùng — tôi sẽ gánh việc cho cả đoàn!\"",
		"body_en": "A lone survivor signals from the misty platform edge: \"I can pull night watch, tend crops, or patch gear. Let me board—I'll earn every ration I eat!\"",
		"choices": [
			{
				"id": "accept_recruit_aboard",
				"label_vi": "Mở cửa nhận vào đội (Chia 1 Đồ hộp & 1 Nước sạch)",
				"label_en": "Welcome aboard (Share 1 Canned Ration & 1 Clean Water)",
				"cost_items": {"canned_ration": 1, "clean_water_bottle": 1},
				"outcomes": [
					{
						"weight": 100,
						"result_vi": "Thêm một đôi tay đáng tin cậy gia nhập đoàn tàu trên chặng đường sinh tử.",
						"result_en": "Another capable pair of hands joins the crew for the long road ahead.",
						"recruit_survivor": true,
						"moral_kindness": 0.85,
						"morale": 5.0,
					},
				],
			},
			{
				"id": "refuse_recruit",
				"label_vi": "Từ chối — kho lương thực không đủ nuôi thêm người",
				"label_en": "Refuse boarding — rations are too tight",
				"outcomes": [
					{
						"weight": 100,
						"result_vi": "Người đó lặng lẽ hạ đèn pin xuống khi bạn chốt khóa cửa sắt.",
						"result_en": "They lower their flashlight in silence as you slide the iron bolt shut.",
						"moral_kindness": -0.95,
					},
				],
			},
		],
	},

	# 22. Hidden sick/injured traveler recruitment dilemma
	{
		"id": "ev_recruit_hidden_sick_traveler",
		"context": "station",
		"location_types": ["hospital_district", "urban_outskirts", "rural_settlement", "abandoned_station"],
		"one_time": true,
		"priority": 4,
		"freq": "152.4 MHz",
		"title_vi": "Người lữ hành giấu vết thương run rẩy",
		"title_en": "Shivering Traveler Hiding a Bandaged Arm",
		"body_vi": "Một người sống sót kiệt sức cầu xin lên tàu trước khi trời tối, nhưng tay áo trái rớm máu và hơi thở gấp gáp vì sốt nhiễm trùng.",
		"body_en": "An exhausted traveler begs to board before dark, clutching a blood-soaked left sleeve and breathing shallowly with fever.",
		"choices": [
			{
				"id": "board_and_quarantine",
				"label_vi": "Đưa lên tàu cứu chữa ngay (Chấp nhận rủi ro nhiễm trùng)",
				"label_en": "Bring them aboard for treatment (Accept medical risk)",
				"outcomes": [
					{
						"weight": 100,
						"result_vi": "Vết thương là do mảnh kính cắt sâu chứ không phải vết cắn! Cần thuốc kháng sinh sớm để họ hồi phục.",
						"result_en": "It's a deep glass laceration, not a bite! They join the crew weak and feverish, needing medicine soon.",
						"recruit_survivor": true,
						"recruit_stats": {"health": 54.0, "infection": 30.0, "energy": 45.0},
						"moral_kindness": 1.20,
					},
				],
			},
			{
				"id": "leave_supplies_turn_away",
				"label_vi": "Để lại 1 Nước sạch dưới bậc ga rồi đóng cửa",
				"label_en": "Leave 1 Clean Water on the steps and seal the door",
				"cost_items": {"clean_water_bottle": 1},
				"outcomes": [
					{
						"weight": 100,
						"result_vi": "Một sự thỏa hiệp cay đắng giữa lòng trắc ẩn và sự an toàn của đoàn tàu.",
						"result_en": "A grim compromise between mercy and keeping the train crew safe.",
						"moral_kindness": -0.35,
					},
				],
			},
			{
				"id": "drive_away_harshly",
				"label_vi": "Xua đuổi thẳng thừng để tránh lây bệnh",
				"label_en": "Drive them back from the coupling steps",
				"outcomes": [
					{
						"weight": 100,
						"result_vi": "Đoàn tàu an toàn tuyệt đối, nhưng ánh mắt tuyệt vọng kia khiến những người giàu lòng trắc ẩn day dứt.",
						"result_en": "The carriages stay clean, though empathetic crewmates struggle to look each other in the eye.",
						"moral_kindness": -1.35,
					},
				],
			},
		],
	},

	# 23. Sabotaged tracks / Bandit toll vs ramming through
	{
		"id": "ev_bandit_sabotaged_toll",
		"context": "travel",
		"location_types": [],
		"one_time": false,
		"priority": 3,
		"freq": "154.0 MHz",
		"title_vi": "Đường ray bị khóa xích: Trạm thu phí của toán cướp",
		"title_en": "Sabotaged Rails: Scavenger Bandit Toll",
		"body_vi": "Một xe goòng chất tà-vẹt sắt chắn ngang hẻm ray. Giọng nói khàn đặc trên sóng ngắn đòi nộp 25L dầu diesel hoặc đồ hộp, nếu không chúng sẽ nổ pháo sáng gọi bầy xác sống!",
		"body_en": "A chained handcar piled with iron ties blocks a narrow cutting. A voice on shortwave demands 25L of diesel—or they fire signal flares to draw the infected!",
		"choices": [
			{
				"id": "pay_diesel_toll",
				"label_vi": "Nộp 25L dầu Diesel để qua êm xuôi",
				"label_en": "Pay 25L Diesel toll for safe passage",
				"cost_fuel": 25.0,
				"outcomes": [
					{
						"weight": 100,
						"result_vi": "Toán cướp kéo xe goòng khỏi ray. Mất dầu nhưng thân tàu nguyên vẹn và không gây tiếng ồn.",
						"result_en": "They winch the handcar clear. Expensive in fuel, but the hull stays intact and quiet.",
						"fuel_delta": -25.0,
						"threat_delta": -5.0,
					},
				],
			},
			{
				"id": "ram_barricade",
				"label_vi": "Tăng hết ga húc tung chướng ngại vật!",
				"label_en": "Full throttle—ram straight through the barricade!",
				"skill_key": "mechanics",
				"outcomes": [
					{
						"weight": 65, "skill_scale": 0.35,
						"result_vi": "Lưỡi cày thép đầu máy hất văng xe goòng! Tiếng va chạm vang dội khắp thung lũng làm tăng mức đe dọa.",
						"result_en": "The locomotive cowcatcher shatters the handcar! The thunderous crash echoes for miles, raising threat.",
						"engine_delta": -7.0,
						"threat_delta": 20.0,
						"morale": 4.0,
					},
					{
						"weight": 35, "skill_scale": -0.30,
						"result_vi": "Phá được rào chắn nhưng mảnh sắt làm móp lưới tản nhiệt và vang động cả vùng!",
						"result_en": "Smashed clear, though flying iron dents the radiator grille and alerts nearby hordes!",
						"engine_delta": -14.0,
						"elec_delta": -8.0,
						"threat_delta": 28.0,
					},
				],
			},
		],
	},

	# 24. Stranded elderly couple begging for generator diesel vs siphoning
	{
		"id": "ev_freezing_fuel_plea",
		"context": "station",
		"location_types": ["rural_settlement", "forest_siding", "fuel_storage", "urban_outskirts"],
		"one_time": true,
		"priority": 3,
		"freq": "147.6 MHz",
		"title_vi": "Trạm gác chắn đóng băng: Lời cầu cứu nhiên liệu",
		"title_en": "Freezing Crossing Hut: Plea for Heating Fuel",
		"body_vi": "Hai ông bà cụ gác chắn cũ co ro bên lò sưởi dầu sắp tắt cạnh đường ray. Bình dự trữ ngoài sân của họ vẫn còn khoảng 20L dầu cặn mà họ không đủ sức mở van bị đóng băng.",
		"body_en": "An elderly crossing keeper and his wife huddle beside a dying oil heater. Outside their hut sits a frozen drum with ~20L of diesel they are too weak to unbolt.",
		"choices": [
			{
				"id": "unbolt_and_gift_food",
				"label_vi": "Mở giúp van dầu cho họ và tặng thêm 1 Đồ hộp",
				"label_en": "Unbolt their drum for them and leave 1 Canned Ration",
				"cost_items": {"canned_ration": 1},
				"outcomes": [
					{
						"weight": 100,
						"result_vi": "Ông cụ cảm kích trao lại bộ Tài liệu kỹ thuật đường sắt và 2 linh kiện điện tử cũ!",
						"result_en": "Grateful, the old keeper hands over railway technical blueprints and 2 electrical relays!",
						"loot": {"settlement_tech": 1, "electrical_components": 2},
						"moral_kindness": 1.15,
						"morale": 6.0,
					},
				],
			},
			{
				"id": "siphon_for_train",
				"label_vi": "Rút toàn bộ 25L dầu từ thùng ngoài sân về đầu máy",
				"label_en": "Siphon all 25L from their drum into our locomotive",
				"outcomes": [
					{
						"weight": 100,
						"result_vi": "Thu được +25L dầu Diesel cho đầu máy, để lại căn chòi chìm dần vào giá lạnh.",
						"result_en": "Pumped +25L of diesel into our tank, leaving the crossing hut to the frost.",
						"fuel_delta": 25.0,
						"moral_kindness": -1.45,
					},
				],
			},
		],
	},

	# 25. Massive Zombie Horde sighting along misty viaduct
	{
		"id": "ev_horde_crossing_tracks",
		"context": "travel",
		"location_types": [],
		"one_time": false,
		"priority": 3,
		"freq": "155.5 MHz",
		"title_vi": "Đàn xác sống đông đặc băng qua cầu cạn",
		"title_en": "Massive Infected Horde Crossing the Viaduct",
		"body_vi": "Cách mũi tàu 300 mét, hàng trăm bóng đen lê bước qua cầu đường sắt trong sương mù. Nếu giữ nguyên đèn pha và tốc độ cao, cả bầy sẽ đuổi theo đuôi tàu!",
		"body_en": "Three hundred meters ahead, dozens of shambling silhouettes spill across a fog-shrouded viaduct. Bright headlights and high RPM will draw the entire pack!",
		"choices": [
			{
				"id": "coast_dark_silent",
				"label_vi": "Tắt đèn pha, giảm về Tốc độ tiết kiệm và trượt êm qua",
				"label_en": "Cut headlights, drop to Economy speed, and coast quietly",
				"outcomes": [
					{
						"weight": 100,
						"result_vi": "Đoàn tàu lướt qua trong bóng tối như một bóng ma thép. Đàn xác sống không hề nhận ra!",
						"result_en": "The consist glides past in darkness like an iron ghost. Threat drops sharply!",
						"headlights_off": true,
						"set_speed_tier": "economy",
						"threat_delta": -16.0,
					},
				],
			},
			{
				"id": "plow_through_fast",
				"label_vi": "Giữ nguyên tốc độ húc thẳng qua đám xác sống!",
				"label_en": "Maintain speed and plow straight through!",
				"outcomes": [
					{
						"weight": 100,
						"result_vi": "Đầu máy vượt qua cầu nhưng tiếng gầm động cơ kéo cả bầy xác sống bám theo dọc tuyến ray!",
						"result_en": "The locomotive clears the span, but roaring diesel draws packs howling down the ballast!",
						"engine_delta": -5.0,
						"threat_delta": 26.0,
					},
				],
			},
		],
	},

	# 26. Eerie rear-carriage scratching noises at dusk/night
	{
		"id": "ev_eerie_rear_carriage_noises",
		"context": "station",
		"location_types": [],
		"one_time": false,
		"priority": 3,
		"freq": "148.0 MHz",
		"title_vi": "Tiếng cào kim loại dưới gầm Toa 7 cuối tàu",
		"title_en": "Eerie Scraping Under Rear Carriage 7",
		"body_vi": "Từ cuối đoàn tàu vọng lại tiếng móng tay cào ken két lên sàn thép và tiếng bản lề cửa hậu rung lắc trong bóng tối.",
		"body_en": "From the tail of Carriage 7 comes rhythmic scraping against the steel underframe and a rattling rear vestibule latch.",
		"choices": [
			{
				"id": "clear_rear_perimeter",
				"label_vi": "Cầm vũ khí / đèn pin ra toa cuối dọn sạch ngay",
				"label_en": "Take prybar/flashlight to Carriage 7 and clear the lurkers",
				"skill_key": "survival",
				"bonus_item": "crowbar",
				"outcomes": [
					{
						"weight": 78, "skill_scale": 0.35,
						"result_vi": "Hạ gọn hai xác sống mắc kẹt ở bậc thang hậu và thu thêm thép phế liệu gia cố cửa!",
						"result_en": "Dispatched two lurkers tangled on the tail steps and salvaged scrap steel for barricades!",
						"loot": {"scrap_materials": 3},
						"threat_delta": -18.0,
						"morale": 4.0,
					},
					{
						"weight": 22, "skill_scale": -0.25,
						"result_vi": "Đẩy lùi được kẻ đột nhập khỏi bậc toa nhưng bị trầy xước nhẹ trong lúc giằng co.",
						"result_en": "Forced the lurker off the coupling steps, taking a minor scrape in the dark.",
						"health": -8.0,
						"threat_delta": -12.0,
					},
				],
			},
			{
				"id": "ignore_and_stay_forward",
				"label_vi": "Chốt cửa toa trước và mặc kệ tiếng động phía sau",
				"label_en": "Bolt forward doors and ignore the rear cars",
				"outcomes": [
					{
						"weight": 100,
						"result_vi": "Tiếng cào lắng xuống lúc nửa đêm... nhưng chốt cửa hậu đã bị cạy lỏng cho đợt tập kích sau.",
						"result_en": "The scraping stops around midnight... leaving the rear tail latch dangerously weakened.",
						"threat_delta": 22.0,
						"queue_followup": "ev_rear_latch_compromised",
					},
				],
			},
		],
	},

	# 27. Delayed Follow-up: Weakened rear latch gives way
	{
		"id": "ev_rear_latch_compromised",
		"context": "station",
		"location_types": [],
		"one_time": true,
		"followup_only": true,
		"priority": 4,
		"freq": "148.0 MHz",
		"title_vi": "Hậu quả: Chốt cửa hậu Toa 7 bung gãy!",
		"title_en": "Consequence: Carriage 7 Tail Latch Gives Way!",
		"body_vi": "Chốt cửa hậu bị bỏ mặc mấy hôm trước bất ngờ gãy tung trong gió, phát ra tiếng sập kim loại chát chúa thu hút xác sống quanh vùng!",
		"body_en": "The weakened Carriage 7 tail door slams open with an ear-splitting metallic bang, drawing every infected in earshot!",
		"choices": [
			{
				"id": "weld_shut_fast",
				"label_vi": "Dùng 2 Phế liệu gia cố khẩn cấp chốt cửa",
				"label_en": "Spend 2 Crafting Materials to bolt the tail door shut",
				"cost_items": {"scrap_materials": 2},
				"outcomes": [
					{
						"weight": 100,
						"result_vi": "Hàn khóa lại kịp thời, dù tiếng động đã làm tăng mức đe dọa quanh ga.",
						"result_en": "Bolted shut in time, though the racket elevated local horde activity.",
						"threat_delta": 14.0,
					},
				],
			},
			{
				"id": "brace_empty_handed",
				"label_vi": "Chèn tạm thanh gỗ không tốn vật liệu",
				"label_en": "Wedge a loose plank without spending scrap",
				"outcomes": [
					{
						"weight": 100,
						"result_vi": "Cánh cửa vẫn kêu cọt kẹt liên hồi — nguy cơ bị xác sống đột nhập tăng vọt!",
						"result_en": "The loose door bangs in the wind—zombie breach risk spikes dangerously!",
						"threat_delta": 32.0,
						"morale": -5.0,
					},
				],
			},
		],
	},

	# 28. Abandoned clinic triage moral dilemma (Scavenging)
	{
		"id": "ev_abandoned_clinic_triage",
		"context": "scavenging",
		"location_types": ["hospital_district", "urban_outskirts", "abandoned_station", "rural_settlement"],
		"one_time": true,
		"priority": 4,
		"freq": "153.2 MHz",
		"title_vi": "Phòng cấp cứu bị bao vây: Cứu người hay lấy tủ thuốc?",
		"title_en": "Besieged Triage Room: Save Trapped Civilians or Loot the Vault?",
		"body_vi": "Trong trạm xá tối đen, hai người dân bị kẹt dưới kệ sắt khi xác sống đập cửa cầu thang. Ngay cạnh đó là tủ kháng sinh chưa khóa — chỉ kịp chọn một trong hai trước khi cửa sập!",
		"body_en": "Inside a dark clinic, two civilians are pinned under a fallen rack as infected batter the stairwell door. Beside you sits an unlocked antibiotic cabinet—there is only time for one!",
		"choices": [
			{
				"id": "free_trapped_civilians",
				"label_vi": "Nâng kệ sắt cứu hai người dân thoát ra ngoài",
				"label_en": "Lift the fallen rack and pull both civilians to safety",
				"outcomes": [
					{
						"weight": 100,
						"result_vi": "Cứu sống cả hai người! Trước khi chia tay, họ chia cho bạn 1 túi thuốc và 1 túi hạt giống họ giữ trong áo.",
						"result_en": "Both civilians escape alive! Gratefully they press 1 medkit and 1 seed packet into your hands.",
						"loot": {"field_medkit": 1, "seeds": 1},
						"moral_kindness": 1.35,
						"morale": 8.0,
						"energy": -8.0,
					},
				],
			},
			{
				"id": "sweep_antibiotic_cabinet",
				"label_vi": "Vét sạch tủ kháng sinh rồi rút qua cửa sổ",
				"label_en": "Sweep the entire antibiotic cabinet and vault out the window",
				"outcomes": [
					{
						"weight": 100,
						"result_vi": "Thu được tới 3 Băng gạc & Kháng sinh quý giá... nhưng tiếng kêu cứu phía sau tắt lịm khi cánh cửa gãy.",
						"result_en": "Recovered 3 full Medical Kits... as the stairwell door splinters behind you and the cries stop.",
						"loot": {"field_medkit": 3, "clean_water_bottle": 1},
						"moral_kindness": -1.55,
					},
				],
			},
		],
	},
]


static func get_event_by_id(event_id: String) -> Dictionary:
	for ev in EVENTS:
		if str(ev["id"]) == event_id:
			return ev
	return {}
