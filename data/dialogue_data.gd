extends RefCounted

# Bilingual Vietnamese (default) & English character-specific dialogue & thought entries for DEAD EXPRESS V0.4.2.
# Zero external AI APIs; 100% offline with distinct voices for Tomasz Kowalski and Elena Markovic.

const LINES_VI: Dictionary = {
	"tomasz_kowalski": {
		"start_morning": [
			"Lại một ngày nữa... Không biết gia đình mình còn sống không.",
			"Mưa lại gõ lên vỏ sắt. Phải kiểm tra vật tư còn lại trước khi tàu lăn bánh.",
			"Động cơ vẫn hoạt động. Ít nhất mình còn có thể đi tiếp.",
		],
		"morning_thought": [
			"Lại một ngày nữa... Không biết gia đình mình còn sống không.",
			"Trời lại xám xịt. Kiểm tra dầu, kiểm tra máy, rồi đi tiếp.",
		],
		"idle_thought": [
			"Lại một ngày nữa... Không biết gia đình mình còn sống không.",
			"Động cơ vẫn hoạt động. Ít nhất mình còn có thể đi tiếp.",
			"Thức ăn sắp hết rồi. Mình cần tìm một nhà ga.",
			"Chỉ cần bánh xe còn lăn, vẫn chưa đến đường cùng.",
		],
		"inspect_food_water": [
			"Thức ăn sắp hết rồi. Mình cần tìm một nhà ga.",
			"Lương thực và nước sạch không cầm cự được mãi. Phải tính toán từng bữa.",
		],
		"radio_checked": [
			"Toàn tiếng nhiễu... nhưng có tín hiệu mờ từ tuyến đường sắt phía Đông. Vẫn còn ai đó đang phát sóng.",
			"Thời tiết xấu đang tràn qua thung lũng. Phải di chuyển trước khi đường ray ngập.",
		],
		"loco_entered": [
			"Đầu máy diesel V-12 cũ. Nó bền hơn cả những người tạo ra nó.",
		],
		"engine_checked": [
			"Động cơ vẫn hoạt động. Ít nhất mình còn có thể đi tiếp.",
			"Van hơi kêu, gioăng khô dầu — nhưng vẫn cầm cự tốt nếu bảo dưỡng đều.",
		],
		"mechanical_issue": [
			"Động cơ có tiếng gõ lạ. Không thể để nó hỏng giữa đường ray chết này được.",
		],
		"train_started": [
			"Tàu lăn bánh rồi. Thêm một dặm nữa tiến gần tới nơi an toàn.",
		],
		"low_energy": [
			"Mắt cay xè rồi. Mình cần ngủ một giấc trước khi đánh rơi cờ-lê vào khoang máy.",
		],
		"low_satiety": [
			"Thức ăn sắp hết rồi. Mình cần tìm một nhà ga.",
			"Bụng đói cồn cào. Chẳng thể vặn ốc nổi nếu không ăn gì.",
		],
		"low_hydration": [
			"Cổ họng khô như sắt gỉ. Cần uống nước sạch ngay.",
		],
		"low_morale": [
			"Lại một ngày nữa... Không biết gia đình mình còn sống không.",
		],
		"low_fuel": [
			"Bình dầu diesel xuống thấp quá rồi. Sớm muộn phải tìm trạm tiếp nhiên liệu.",
		],
		"action_success_repair": [
			"Khá chắc tay rồi. Khối máy sẽ chạy êm thêm hàng trăm cây số nữa.",
		],
		"action_success_cook": [
			"Không ngon lành gì, nhưng ít nhất là thức ăn nóng.",
		],
		"action_success_meal": [
			"Ấm bụng rồi. Quay lại làm việc thôi.",
		],
		"action_success_sleep": [
			"Đỡ mệt hơn nhiều rồi. Lại tiếp tục thôi.",
		],
		"action_failed": [
			"Thiếu vật tư rồi. Phải xoay xở hoặc tìm thêm ở chặng tới.",
		],
		"weather_rain": [
			"Mưa lạnh thấm qua cả khe cửa thép.",
		],
		"nightfall": [
			"Trời tối nhanh thật. Nhớ bật đèn pha và chốt kỹ cửa toa.",
		],
	},
	"elena_markovic": {
		"start_morning": [
			"06:30 sáng. Ngoài kia vẫn im ắng — mình cần kiểm tra thức ăn, nước sạch và đầu máy trước khi khởi hành.",
			"Một buổi sáng xám xịt nữa. Nếu chăm sóc tốt con tàu này, nó có thể cứu thêm nhiều người nữa.",
		],
		"morning_thought": [
			"Thêm một ngày mới trên đường ray. Mình nên tiết kiệm thức ăn cho ngày mai.",
		],
		"idle_thought": [
			"Mình hy vọng ngoài kia vẫn còn những người sống sót khác.",
			"Chúng ta nên để dành một ít thức ăn cho ngày mai.",
			"Sống sót chẳng còn ý nghĩa gì nếu ta bỏ lại tất cả phía sau.",
			"Ít nhất đêm nay mình vẫn có một chỗ khô ráo để ngả lưng.",
		],
		"inspect_food_water": [
			"Chúng ta nên để dành một ít thức ăn cho ngày mai.",
			"Chia khẩu phần cẩn thận là cách duy nhất để cầm cự qua những đoạn đường hoang.",
		],
		"radio_checked": [
			"Mình hy vọng ngoài kia vẫn còn những người sống sót khác. Cứ giữ đài mở sẵn.",
			"Chỉ có vài bản tin thời tiết đứt quãng... nhưng biết đâu sẽ có người hồi đáp.",
		],
		"loco_entered": [
			"Mình là bác sĩ chứ không phải thợ máy... nhưng đầu máy dừng thì mọi thứ cũng chấm hết.",
		],
		"engine_checked": [
			"Động cơ vẫn ấm. Phải kiểm tra lượng dầu diesel trước khi cho tàu chạy.",
		],
		"mechanical_issue": [
			"Tiếng máy nghe không ổn lắm. Phải sửa sớm trước khi mất điện toàn toa.",
		],
		"train_started": [
			"Tàu chạy rồi. Đâu đó cuối tuyến ray này nhất định sẽ có nơi để làm lại từ đầu.",
		],
		"low_energy": [
			"Tay mình bắt đầu run rồi. Mình cần nghỉ ngơi kẻo sơ suất.",
		],
		"low_satiety": [
			"Mình đã bỏ quá nhiều bữa rồi. Nên hâm nóng chút gì đó ở bếp.",
		],
		"low_hydration": [
			"Mất nước nguy hiểm hơn nhiều người nghĩ. Mình cần uống nước sạch.",
		],
		"low_morale": [
			"Quá nhiều thị trấn bỏ hoang phía sau... nhưng mình không được bỏ cuộc.",
		],
		"low_fuel": [
			"Kim dầu tụt nhanh quá. Không có nhiên liệu, con tàu này sẽ thành cái bẫy.",
		],
		"action_success_repair": [
			"Mất thời gian hơn thợ chuyên nghiệp, nhưng ít ra nó đã chạy ổn lại.",
		],
		"action_success_cook": [
			"Tiết kiệm được kha khá nguyên liệu. Bữa ăn nóng luôn giúp giữ vững tinh thần.",
		],
		"action_success_meal": [
			"Một bữa ăn tử tế. Dù vậy vẫn nên để dành phần cho ngày mai.",
		],
		"action_success_medicine": [
			"Không có thuốc men thì chẳng thể xây dựng tương lai. Vậy là đã ổn định hơn.",
		],
		"action_success_sleep": [
			"Ít nhất đêm nay mình vẫn có nơi an toàn để ngủ.",
		],
		"action_failed": [
			"Hiện tại không đủ vật tư để làm việc này.",
		],
		"weather_rain": [
			"Ít ra cơn mưa này còn cho chúng ta nước để đun sôi dùng sau.",
		],
		"nightfall": [
			"Đêm xuống trên đường ray chết. Giữ ấm bếp và lắng nghe động tĩnh bên ngoài.",
		],
	},
	"viktor_novak": {
		"start_morning": ["Kiểm tra chốt cửa các toa cuối trước, rồi mới tính chuyện lăn bánh."],
		"morning_thought": ["Sương mù dày đấy. Giữ chắc xà beng và quan sát hai bên đường ray."],
		"idle_thought": ["Hai mươi năm trực đêm dạy tôi một điều: tiếng động nhỏ nhất ở toa sau mới là thứ đáng sợ."],
		"low_energy": ["Ca trực kéo dài quá rồi. Tôi cần chợp mắt một lát."],
		"low_satiety": ["Dạ dày trống rỗng thì chẳng vung nổi xà beng."],
		"low_hydration": ["Cần vài ngụm nước sạch để tỉnh táo canh gác."],
		"low_morale": ["Đêm nào cũng nghe tiếng cào bên ngoài vỏ thép..."],
		"nightfall": ["Ca trực đêm bắt đầu. Đóng vách ngăn các toa trống lại."],
	},
	"maja_zielinska": {
		"start_morning": ["Hạt giống vẫn khô ráo. Chỉ cần giữ ấm toa tàu, mầm xanh sẽ mọc lên."],
		"morning_thought": ["Thêm một buổi sáng bình yên. Phải kiểm tra nước và thuốc men cho mọi người."],
		"idle_thought": ["Ngoài kia chỉ toàn tro bụi, nhưng trong toa này sự sống vẫn chưa tắt."],
		"low_energy": ["Tay run hết rồi... mình cần nằm nghỉ một chút."],
		"low_satiety": ["Đói lả đi mất. Phải chia một ít khẩu phần thôi."],
		"low_hydration": ["Khát khô cả cổ. Cần lọc thêm nước sạch."],
		"low_morale": ["Những gương mặt cầu cứu bên đường ray cứ ám ảnh mình mãi..."],
		"nightfall": ["Trời lạnh buốt rồi. Mong hệ thống sưởi đủ giữ ấm cho cả đội."],
	},
}

const LINES_EN: Dictionary = {
	"tomasz_kowalski": {
		"start_morning": [
			"Another day... I wonder if my family is still alive.",
			"Rain on the iron again. Let's check what's left aboard before we roll.",
			"The engine is still running. At least I can keep going.",
		],
		"morning_thought": [
			"Another day... I wonder if my family is still alive.",
			"Grey sky again. Check the seals, check the fuel, keep moving.",
		],
		"idle_thought": [
			"Another day... I wonder if my family is still alive.",
			"The engine is still running. At least I can keep going.",
			"We're running out of food. I need to find a station.",
			"As long as the wheels keep turning, we still have a chance.",
		],
		"inspect_food_water": [
			"We're running out of food. I need to find a station.",
			"Rations and water won't last forever. Keep track of every canister.",
		],
		"radio_checked": [
			"Mostly static... faint relay ping up the eastern line. Someone is still broadcasting.",
			"Bad weather rolling down the valley. We need to keep moving before the tracks wash out.",
		],
		"loco_entered": [
			"Old V-12 diesel. Built to outlast the people who made it.",
		],
		"engine_checked": [
			"The engine is still running. At least I can keep going.",
			"Valves are noisy, seals are dry—nothing a wrench and spare parts can't hold together.",
		],
		"mechanical_issue": [
			"The engine needs attention. We cannot afford a breakdown out here.",
		],
		"train_started": [
			"That should keep us moving. One mile closer to somewhere safe.",
		],
		"low_energy": [
			"I need to get some sleep before I drop a wrench into the pistons.",
		],
		"low_satiety": [
			"We're running out of food. I need to find a station.",
		],
		"low_hydration": [
			"Throat feels like rust. Need clean water soon.",
		],
		"low_morale": [
			"Another day... I wonder if my family is still alive.",
		],
		"low_fuel": [
			"Diesel tank is getting dangerously low. We'll need a depot stop soon.",
		],
		"action_success_repair": [
			"Solid fix. The locomotive sounds steadier already.",
		],
		"action_success_cook": [
			"Not pretty, not great... but it's hot food.",
		],
		"action_success_meal": [
			"Warm enough to keep my hands steady. Back to work.",
		],
		"action_success_sleep": [
			"Better. Back to work.",
		],
		"action_failed": [
			"Missing the supplies for that. Have to improvise or scavenge.",
		],
		"weather_rain": [
			"Cold rain cuts straight through the bulkhead seals.",
		],
		"nightfall": [
			"Darkness comes fast out here. Keep the headlights on and the doors locked.",
		],
	},
	"elena_markovic": {
		"start_morning": [
			"06:30 AM. Quiet for now—I should inspect our food, water, and the locomotive before leaving.",
			"Another grey morning. If we take care of this train, it can carry more than just one person.",
		],
		"morning_thought": [
			"Another day on the rails. We should save some food for tomorrow.",
		],
		"idle_thought": [
			"I hope there are other survivors out there.",
			"We should save some food for tomorrow.",
			"Surviving means nothing if we leave everyone behind.",
			"At least we have somewhere dry to sleep tonight.",
		],
		"inspect_food_water": [
			"We should save some food for tomorrow.",
			"Careful rationing keeps people alive when the next depot is empty.",
		],
		"radio_checked": [
			"I hope there are other survivors out there. Keep the receiver tuned.",
			"Only broken weather warnings on this band... still, someone might answer.",
		],
		"loco_entered": [
			"I'm a medic, not an engineer... but if this locomotive stops, we stop.",
		],
		"engine_checked": [
			"The diesel block is still warm. Checking fuel reserves before we depart.",
		],
		"mechanical_issue": [
			"The engine sounds rough. I need to stabilize it before we lose power.",
		],
		"train_started": [
			"We're moving. Somewhere down these rails there has to be a place to rebuild.",
		],
		"low_energy": [
			"My hands are starting to shake. I need proper rest before I make a mistake.",
		],
		"low_satiety": [
			"I've skipped too many meals. I should heat something at the galley stove.",
		],
		"low_hydration": [
			"Dehydration sets in faster than people realize. I need clean water.",
		],
		"low_morale": [
			"So many empty towns behind us... we can't give up now.",
		],
		"low_fuel": [
			"Fuel gauges are dropping. Without diesel, this shelter becomes a trap.",
		],
		"action_success_repair": [
			"Took longer than a mechanic would need, but it's holding together.",
		],
		"action_success_cook": [
			"Stretched the ingredients neatly. Warm food makes all the difference.",
		],
		"action_success_meal": [
			"A proper meal. We should still save some food for tomorrow.",
		],
		"action_success_medicine": [
			"We cannot build a future without medicine. That should stabilize things.",
		],
		"action_success_sleep": [
			"At least we have somewhere to sleep tonight.",
		],
		"action_failed": [
			"We don't have enough supplies for that right now.",
		],
		"weather_rain": [
			"At least the rain gives us water we can boil later.",
		],
		"nightfall": [
			"At least we have somewhere to sleep tonight.",
		],
	},
	"viktor_novak": {
		"start_morning": ["Check the rear bulkhead latches first, then we roll."],
		"morning_thought": ["Heavy mist on the ballast. Keep a prybar handy and watch the tree line."],
		"idle_thought": ["Twenty years on night watch taught me one thing: it's the quiet scrape in the rear car that kills you."],
		"low_energy": ["Double shift is catching up. Need an hour on a bunk."],
		"low_satiety": ["Can't swing steel on an empty stomach."],
		"low_hydration": ["Need clean water to stay sharp on watch."],
		"low_morale": ["Every night, another station gone dark..."],
		"nightfall": ["Night shift starts now. Seal the empty rear carriages."],
	},
	"maja_zielinska": {
		"start_morning": ["The seed packets stayed dry. Keep the cars warm and green shoots will take root."],
		"morning_thought": ["Another quiet dawn. Let's check everyone's bandages and water."],
		"idle_thought": ["Ash and rust outside, yet something living still grows inside these steel walls."],
		"low_energy": ["My hands are trembling... I need to lie down soon."],
		"low_satiety": ["Feeling lightheaded from hunger. We need a warm meal."],
		"low_hydration": ["So thirsty. We should check the water purifier."],
		"low_morale": ["I keep seeing the people we passed along the tracks..."],
		"nightfall": ["Freezing dark outside. I hope the cabin heaters hold tonight."],
	},
}


static func get_pool(character_id: String, event_key: String) -> Array:
	var locale := TranslationServer.get_locale().substr(0, 2)
	var src := LINES_VI if locale == "vi" else LINES_EN
	var char_map: Dictionary = src.get(character_id, src["tomasz_kowalski"])
	return char_map.get(event_key, [])
