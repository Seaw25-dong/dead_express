extends Control

# V0.8.7 Stark Monochrome "This War of Mine" Shortwave Radio Transceiver UI (`ui/radio_panel.gd`).
# - Left (MÁY THU SÓNG NGẮN):
#   * Interactive horizontal frequency dial (88 — 92 — 96 — 100 — 104 — 108 MHz) with draggable tuning needle + live MHz readout
#   * Live animated procedural white-on-black oscilloscope waveform (_draw() sine + static noise that sharpens near active channels)
#     paired with a vertical segmented signal-strength LED bar
#   * 4 quick-tune channel buttons:
#     - 88.5 MHz • Thời tiết
#     - 94.2 MHz • Tín hiệu & Thương nhân
#     - 101.8 MHz • Cảnh báo Khu phố
#     - 106.4 MHz • Nhạc cổ điển (+Tinh thần)
# - Right (BẢN TIN THU ĐƯỢC):
#   * Signal clarity header (`TÍN HIỆU RÕ (94%)` or `NHIỄU SÓNG`), channel headline, timestamped live Vietnamese/English transcript
#   * `DÒ KÊNH KHÁC` + stark off-white `LƯU THÔNG TIN VÀO NHẬT KÝ >` CTA button.

signal closed
signal intel_saved(channel_id: String, freq_mhz: float, headline: String)

const UITheme := preload("res://ui/ui_theme.gd")

const CHANNELS: Array[Dictionary] = [
	{
		"id": "weather",
		"freq": 88.5,
		"btn_vi": "88.5 MHz • Thời tiết",
		"btn_en": "88.5 MHz • Weather",
		"head_vi": "ĐÀI KHÍ TƯỢNG ĐƯỜNG SẮT PHÍA ĐÔNG",
		"head_en": "EASTERN RAIL METEOROLOGICAL RELAY",
	},
	{
		"id": "trader",
		"freq": 94.2,
		"btn_vi": "94.2 MHz • Tín hiệu & Thương nhân",
		"btn_en": "94.2 MHz • Signals & Trader",
		"head_vi": "TẦN SỐ TRAO ĐỔI THƯƠNG NHÂN MAREK",
		"head_en": "TRADER MAREK BARTER FREQUENCY",
	},
	{
		"id": "district_alert",
		"freq": 101.8,
		"btn_vi": "101.8 MHz • Cảnh báo Khu phố",
		"btn_en": "101.8 MHz • District Alerts",
		"head_vi": "CẢNH BÁO AN NINH & XÁC SỐNG KHU PHỐ",
		"head_en": "CITY DISTRICT THREAT & INFECTED ADVISORY",
	},
	{
		"id": "classical_music",
		"freq": 106.4,
		"btn_vi": "106.4 MHz • Nhạc cổ điển (+Tinh thần)",
		"btn_en": "106.4 MHz • Classical (+Morale)",
		"head_vi": "BĂNG PHÁT THANH PIANO & VĨ CẦM CŨ",
		"head_en": "ARCHIVAL PIANO & VIOLIN BROADCAST",
	},
]


class OscilloscopeWidget extends Control:
	var phase: float = 0.0
	var signal_clarity: float = 0.92
	var freq_mhz: float = 94.2
	var _rng := RandomNumberGenerator.new()

	func _init() -> void:
		_rng.seed = 94200

	func _draw() -> void:
		var sz := size
		if sz.x < 10.0 or sz.y < 10.0:
			return
		draw_rect(Rect2(Vector2.ZERO, sz), Color(0.03, 0.03, 0.03, 1.0), true)
		# Subtle dark oscilloscope graticule lines
		for gx in range(1, 8):
			var x := sz.x * float(gx) / 8.0
			draw_line(Vector2(x, 0), Vector2(x, sz.y), Color(0.14, 0.14, 0.14, 0.85), 1.0)
		for gy in range(1, 4):
			var y := sz.y * float(gy) / 4.0
			draw_line(Vector2(0, y), Vector2(sz.x, y), Color(0.14, 0.14, 0.14, 0.85), 1.0)

		var mid_y := sz.y * 0.5
		var amp := sz.y * 0.34
		var pts := PackedVector2Array()
		var steps := 96
		var carrier_k := 0.12 + ((freq_mhz - 88.0) / 20.0) * 0.10
		var noise_amt := (1.0 - signal_clarity) * 0.88 + 0.04
		for i in range(steps + 1):
			var t := float(i) / float(steps)
			var px := t * sz.x
			var env := sin(t * PI)
			var clean_wave := (
				sin(t * 26.0 * carrier_k * 6.0 + phase * 5.2) * 0.68
				+ sin(t * 54.0 * carrier_k * 5.0 - phase * 3.1) * 0.32
			) * env
			var static_jit := (_rng.randf_range(-1.0, 1.0)) * noise_amt
			var py := clampf(mid_y + (clean_wave * signal_clarity + static_jit) * amp, 4.0, sz.y - 4.0)
			pts.append(Vector2(px, py))
		var line_col := Color(0.92, 0.92, 0.92, 0.55 + 0.43 * signal_clarity)
		draw_polyline(pts, line_col, 2.0, true)
		draw_rect(Rect2(Vector2.ZERO, sz), Color(0.24, 0.24, 0.24, 1.0), false, 1.0)


class SignalStrengthBar extends Control:
	var signal_clarity: float = 0.92

	func _draw() -> void:
		var sz := size
		if sz.x < 6.0 or sz.y < 12.0:
			return
		draw_rect(Rect2(Vector2.ZERO, sz), Color(0.03, 0.03, 0.03, 1.0), true)
		var segs := 8
		var pad := 3.0
		var gap := 3.0
		var seg_h := (sz.y - pad * 2.0 - gap * float(segs - 1)) / float(segs)
		var lit_count := int(round(signal_clarity * float(segs)))
		for s in range(segs):
			var inv_idx := (segs - 1) - s
			var ry := pad + float(s) * (seg_h + gap)
			var is_lit := (inv_idx < lit_count)
			var lum := 0.88 if is_lit else 0.14
			draw_rect(Rect2(Vector2(pad, ry), Vector2(sz.x - pad * 2.0, seg_h)), Color(lum, lum, lum, 1.0), true)
		draw_rect(Rect2(Vector2.ZERO, sz), Color(0.24, 0.24, 0.24, 1.0), false, 1.0)


class FrequencyScaleDial extends Control:
	var freq_mhz: float = 94.2

	func _draw() -> void:
		var sz := size
		if sz.x < 20.0 or sz.y < 16.0:
			return
		draw_rect(Rect2(Vector2.ZERO, sz), Color(0.04, 0.04, 0.04, 1.0), true)
		var pad_x := 14.0
		var usable_w := maxf(10.0, sz.x - pad_x * 2.0)
		# Tick marks every 1 MHz from 88 to 108
		for m in range(88, 109):
			var t := float(m - 88) / 20.0
			var tx := pad_x + t * usable_w
			var major := (m % 4 == 0)
			var th := sz.y * (0.48 if major else 0.26)
			var col := Color(0.82, 0.82, 0.82, 0.90) if major else Color(0.42, 0.42, 0.42, 0.75)
			draw_line(Vector2(tx, sz.y - th), Vector2(tx, sz.y - 2.0), col, 1.5 if major else 1.0)
		# Active channel beacon dots along top rail
		for ch_f in [88.5, 94.2, 101.8, 106.4]:
			var ct := (float(ch_f) - 88.0) / 20.0
			var cx := pad_x + ct * usable_w
			draw_circle(Vector2(cx, 7.0), 2.5, Color(0.75, 0.75, 0.75, 0.85))
		# Stark chalk-white vertical tuning needle
		var nt := clampf((freq_mhz - 88.0) / 20.0, 0.0, 1.0)
		var nx := pad_x + nt * usable_w
		draw_line(Vector2(nx, 2.0), Vector2(nx, sz.y - 2.0), Color(0.95, 0.95, 0.95, 1.0), 2.5)
		draw_rect(Rect2(Vector2(nx - 3.5, 1.0), Vector2(7.0, 5.0)), Color(0.95, 0.95, 0.95, 1.0), true)
		draw_rect(Rect2(Vector2.ZERO, sz), Color(0.25, 0.25, 0.25, 1.0), false, 1.0)


var main_ref: Node
var day_night: Node
var railway_network: Node
var city_manager: Node
var party_manager: Node
var journal_system: Node
var objective_tracker: Node
var ambient_audio: Node

var current_freq_mhz: float = 94.2
var _music_morale_awarded_day: int = -1
var saved_intel_count: int = 0
var last_saved_note: String = ""

var _title_lbl: Label
var _close_btn: Button
var _left_hdr_lbl: Label
var _freq_readout_lbl: Label
var _dial_scale: FrequencyScaleDial
var _freq_slider: HSlider
var _osc_widget: OscilloscopeWidget
var _sig_bar: SignalStrengthBar
var _channel_btns: Dictionary = {}

var _right_hdr_lbl: Label
var _clarity_badge_lbl: Label
var _headline_lbl: Label
var _transcript_lbl: Label
var _saved_feedback_lbl: Label
var _scan_next_btn: Button
var _save_journal_btn: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build_ui()


func _process(delta: float) -> void:
	if not visible or _osc_widget == null:
		return
	_osc_widget.phase += delta
	_osc_widget.queue_redraw()


func open_radio(
	main_node: Node = null,
	day_night_ref: Node = null,
	network_ref: Node = null,
	city_mgr_ref: Node = null,
	party_mgr_ref: Node = null,
	journal_ref: Node = null,
	obj_ref: Node = null,
	audio_ref: Node = null
) -> void:
	main_ref = main_node
	day_night = day_night_ref
	railway_network = network_ref
	city_manager = city_mgr_ref
	party_manager = party_mgr_ref
	journal_system = journal_ref
	objective_tracker = obj_ref
	ambient_audio = audio_ref
	last_saved_note = ""
	_play_radio_sfx("select")
	refresh_ui()
	visible = true


func close_panel() -> void:
	visible = false
	closed.emit()


func tune_to_frequency(mhz: float, play_audio: bool = true) -> void:
	current_freq_mhz = snappedf(clampf(mhz, 88.0, 108.0), 0.1)
	last_saved_note = ""
	if _freq_slider != null and not is_equal_approx(_freq_slider.value, current_freq_mhz):
		_freq_slider.set_value_no_signal(current_freq_mhz)
	if play_audio:
		_play_radio_sfx("radio")
	refresh_ui()


func tune_to_channel(channel_id: String) -> void:
	for ch in CHANNELS:
		if str(ch["id"]) == channel_id:
			tune_to_frequency(float(ch["freq"]), true)
			return


func scan_next_channel() -> void:
	var best_idx := 0
	var min_d := 999.0
	for i in range(CHANNELS.size()):
		var d := absf(current_freq_mhz - float(CHANNELS[i]["freq"]))
		if d < min_d:
			min_d = d
			best_idx = i
	var next_idx := (best_idx + 1) % CHANNELS.size()
	if min_d > 0.45:
		next_idx = best_idx
	tune_to_frequency(float(CHANNELS[next_idx]["freq"]), true)


func get_nearest_channel_info() -> Dictionary:
	var best: Dictionary = CHANNELS[0]
	var min_d := 999.0
	for ch in CHANNELS:
		var d := absf(current_freq_mhz - float(ch["freq"]))
		if d < min_d:
			min_d = d
			best = ch
	var locked := (min_d <= 0.45)
	var clarity := clampf(1.0 - (min_d / 1.15), 0.12, 0.96)
	if locked:
		clarity = clampf(0.96 - min_d * 0.28, 0.82, 0.96)
	return {
		"channel": best,
		"distance": min_d,
		"locked": locked,
		"clarity": clarity,
	}


func save_current_intel_to_journal() -> Dictionary:
	var info := get_nearest_channel_info()
	if not bool(info["locked"]):
		return {"ok": false}
	var ch: Dictionary = info["channel"]
	var ch_id := str(ch["id"])
	var is_vi := TranslationServer.get_locale().begins_with("vi")
	var day := int(day_night.current_day) if day_night != null else 1
	var clk := str(day_night.get_formatted_clock()) if (day_night != null and day_night.has_method("get_formatted_clock")) else "08:00"
	var head := str(ch["head_vi" if is_vi else "head_en"])
	var summary_vi := "[%.1f MHz] %s — Đã ghi nhận bản tin Ngày %02d." % [current_freq_mhz, str(ch["head_vi"]), day]
	var summary_en := "[%.1f MHz] %s — Logged broadcast intel on Day %02d." % [current_freq_mhz, str(ch["head_en"]), day]

	if journal_system != null:
		if journal_system.has_method("record_discovery_localized"):
			journal_system.record_discovery_localized("radio_%s_d%02d" % [ch_id, day], summary_vi, summary_en)
		if journal_system.has_method("record_event"):
			journal_system.record_event(day, clk, summary_vi if is_vi else summary_en)
	if objective_tracker != null and objective_tracker.has_method("complete_step"):
		objective_tracker.complete_step("listen_radio")

	# Classical music broadcast boosts living crew morale once per day!
	var morale_boosted := false
	if ch_id == "classical_music" and _music_morale_awarded_day != day:
		_music_morale_awarded_day = day
		morale_boosted = true
		if party_manager != null and party_manager.has_method("get_living_survivors"):
			for s in party_manager.get_living_survivors():
				if s != null and s.has_method("apply_stat_delta"):
					s.apply_stat_delta({"morale": 6.0})
		elif main_ref != null and main_ref.get("active_survivor") != null:
			main_ref.active_survivor.apply_stat_delta({"morale": 6.0})

	saved_intel_count += 1
	if morale_boosted:
		last_saved_note = "✓ Đã lưu vào Nhật ký tàu • Toàn đội +6 Tinh thần nhờ bản nhạc cổ điển." if is_vi else "✓ Saved to Train Journal • Crew gained +6 Morale from classical broadcast."
	else:
		last_saved_note = "✓ Đã lưu bản tin vô tuyến vào Nhật ký tàu." if is_vi else "✓ Broadcast intelligence saved to Train Journal."

	_play_radio_sfx("confirm")
	refresh_ui()
	intel_saved.emit(ch_id, current_freq_mhz, head)
	return {"ok": true, "channel_id": ch_id, "freq": current_freq_mhz, "morale_boosted": morale_boosted}


func _play_radio_sfx(kind: String) -> void:
	if ambient_audio == null:
		return
	if kind == "radio" and ambient_audio.has_method("play_sfx"):
		ambient_audio.play_sfx("radio")
	elif ambient_audio.has_method("play_ui_sfx"):
		ambient_audio.play_ui_sfx(kind)


func _build_channel_transcript(ch_id: String, is_vi: bool) -> String:
	var day := int(day_night.current_day) if day_night != null else 1
	var clk := str(day_night.get_formatted_clock()) if (day_night != null and day_night.has_method("get_formatted_clock")) else "07:30"
	var city_id := str(railway_network.current_location_id) if railway_network != null else "starting_siding"
	var city_name := str(railway_network.get_location_name(city_id)) if (railway_network != null and railway_network.has_method("get_location_name")) else "Krasny"
	var ext_temp := 11.0
	if main_ref != null and main_ref.get("v060") != null and main_ref.v060.get("utilities_manager") != null:
		ext_temp = float(main_ref.v060.utilities_manager.exterior_temp_c)

	match ch_id:
		"weather":
			if is_vi:
				return "[NGÀY %02d • %s] Trạm khí tượng tự động vùng %s:\n• Nhiệt độ ngoài trời hiện tại: %+.0f°C. Đêm nay áp thấp lạnh tràn về, nhiệt độ giảm sâu thêm 5–7°C.\n• Khuyến cáo: Tắt động cơ Diesel khi đỗ tại ga để tiết kiệm dầu, kiểm tra lò sưởi toa sinh hoạt và mang áo ấm/đèn pin nếu rời tàu sau 18:00." % [day, clk, city_name, ext_temp]
			return "[DAY %02d • %s] Automated rail weather beacon near %s:\n• Current exterior temperature: %+.0f°C. Expect a sharp overnight cold front dropping 5–7°C after dusk.\n• Advisory: Shut down the Diesel prime mover while parked and pack warm gear/flashlights for night expeditions." % [day, clk, city_name, ext_temp]
		"trader":
			var tm_node: Node = null
			if main_ref != null and main_ref.get("trading_manager") != null:
				tm_node = main_ref.trading_manager
			elif main_ref != null and main_ref.get("v060") != null and main_ref.v060.get("trading_manager") != null:
				tm_node = main_ref.v060.trading_manager
			var trader_here := false
			var next_d := day + 2
			if tm_node != null:
				trader_here = bool(tm_node.has_trader_at(city_id, day, railway_network))
				next_d = int(tm_node.get_next_expected_trader_day(day if trader_here else (day + 1)))
			if is_vi:
				var sched_line := (
					"• Lịch trình: Thương nhân Marek ĐÃ CÓ MẶT tại ga %s hôm nay (Ngày lẻ %02d) — mở Bản đồ khu phố để giao dịch ngay!" % [city_name, day]
					if trader_here else
					"• Lịch trình: Marek chỉ ghé vào các Ngày lẻ (cách nhau ít nhất 3 ngày). Đợt ghé tiếp theo dự kiến: NGÀY %02d." % next_d
				)
				return "[NGÀY %02d • %s] \"...Alo, Marek đây. Đội buôn đường sắt đang tuần tra nhánh %s.\"\n%s\n• Hàng Marek mang theo: Dầu Diesel 50L, Đồ hộp, Nước sạch, Đạn 9mm, Thuốc súng & Vỏ đạn, Dao găm quân đội." % [day, clk, city_name, sched_line]
			var sched_en := (
				"• Schedule: Trader Marek IS PRESENT at %s today (Odd Day %02d) — open City Map to barter now!" % [city_name, day]
				if trader_here else
				"• Schedule: Marek visits strictly on odd days (>= 3-day cooldown). Next expected window: DAY %02d." % next_d
			)
			return "[DAY %02d • %s] \"...Come in, this is Marek on the %s spur.\"\n%s\n• Available stock: 50L Diesel Cans, Canned Rations, Clean Water, 9mm Ammo, Gunpowder & Casings, and Combat Knives." % [day, clk, city_name, sched_en]
		"district_alert":
			var hot_dist := "Bệnh viện & Đồn cảnh sát" if is_vi else "Hospital & Police Precinct"
			if city_manager != null and city_manager.has_method("get_city_districts"):
				var dists: Array = city_manager.get_city_districts(city_id)
				for d in dists:
					if str(d.get("danger_level", "low")) in ["high", "extreme", "medium"] and float(d.get("loot_remaining_pct", 100.0)) > 15.0:
						hot_dist = str(d.get("name_vi" if is_vi else "name_en", hot_dist))
						break
			if is_vi:
				return "[NGÀY %02d • %s] Tín hiệu cảnh giới khẩn cấp tại %s:\n• Phát hiện bầy xác sống tụ tập dày quanh [%s], đặc biệt nhạy với tiếng động lớn sau 18:00.\n• Chiến thuật: Mang theo Xà beng hoặc Bộ móc khóa để mở kho khóa, bật chế độ [Đi rón rén] và tận dụng các góc tối để tránh giao chiến trực diện." % [day, clk, city_name, hot_dist]
			return "[DAY %02d • %s] Urgent perimeter warning around %s:\n• Heavy infected patrols reported inside [%s], highly sensitive to loud footsteps and prying noise at night.\n• Advisory: Use Sneak gait, peek through keyholes before opening doors, and utilize shadow alcoves." % [day, clk, city_name, hot_dist]
		"classical_music":
			if is_vi:
				return "[NGÀY %02d • %s] Tiếng đàn dương cầm Chopin vang lên trầm lắng qua lớp nhiễu băng từ cũ...\n• Giữa tiếng mưa gõ trên mái toa thép, giai điệu quen thuộc giúp cả đội tàu vơi bớt nỗi ám ảnh ngoài kia.\n• Nhấn [LƯU THÔNG TIN VÀO NHẬT KÝ] để cả đoàn lắng nghe trọn bản nhạc (+6 Tinh thần trong ngày)." % [day, clk]
			return "[DAY %02d • %s] A weathered Chopin nocturne echoes softly through warm tape hiss...\n• Amidst the cold rain on the steel carriage roof, the melody steadies everyone's nerves.\n• Tap [SAVE INTEL TO JOURNAL] to let the crew listen (+6 Morale once per day)." % [day, clk]
	return ""


func refresh_ui() -> void:
	if _title_lbl == null:
		return
	var is_vi := TranslationServer.get_locale().begins_with("vi")
	_title_lbl.text = "ĐÀI RADIO SÓNG NGẮN — DÒ KÊNH PHÁT THANH" if is_vi else "SHORTWAVE TRANSCEIVER — FREQUENCY TUNER"
	_left_hdr_lbl.text = "MÁY THU SÓNG NGẮN" if is_vi else "SHORTWAVE RECEIVER"
	_right_hdr_lbl.text = "BẢN TIN THU ĐƯỢC" if is_vi else "INTERCEPTED BROADCAST"

	_freq_readout_lbl.text = "%.1f MHz" % current_freq_mhz
	var info := get_nearest_channel_info()
	var ch: Dictionary = info["channel"]
	var locked: bool = bool(info["locked"])
	var clarity: float = float(info["clarity"])
	var clarity_pct := int(round(clarity * 100.0))

	_dial_scale.freq_mhz = current_freq_mhz
	_dial_scale.queue_redraw()
	_osc_widget.freq_mhz = current_freq_mhz
	_osc_widget.signal_clarity = clarity
	_osc_widget.queue_redraw()
	_sig_bar.signal_clarity = clarity
	_sig_bar.queue_redraw()

	for cdef in CHANNELS:
		var cid := str(cdef["id"])
		var btn: Button = _channel_btns.get(cid)
		if btn != null:
			btn.text = str(cdef["btn_vi" if is_vi else "btn_en"])
			var is_act := locked and (str(ch["id"]) == cid)
			UITheme.style_secondary_button(btn, UITheme.FONT_SMALL, is_act, 10, 6)

	if locked:
		_clarity_badge_lbl.text = ("● TÍN HIỆU RÕ (%d%%)" % clarity_pct) if is_vi else ("● CLEAR SIGNAL (%d%%)" % clarity_pct)
		_clarity_badge_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_PRIMARY)
		_headline_lbl.text = str(ch["head_vi" if is_vi else "head_en"])
		_transcript_lbl.text = _build_channel_transcript(str(ch["id"]), is_vi)
	else:
		_clarity_badge_lbl.text = ("◌ NHIỄU SÓNG (%d%%)" % clarity_pct) if is_vi else ("◌ STATIC INTERFERENCE (%d%%)" % clarity_pct)
		_clarity_badge_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_MUTED)
		_headline_lbl.text = "ĐANG DÒ TẦN SỐ TRỐNG..." if is_vi else "SCANNING CARRIER STATIC..."
		_transcript_lbl.text = (
			"... [Tiếng sôi sóng trắng lạo xạo ở %.1f MHz] ...\nKéo kim dò tần số hoặc bấm một trong 4 kênh phát thanh bên trái (88.5 / 94.2 / 101.8 / 106.4 MHz) để bắt rõ tín hiệu." % current_freq_mhz
		) if is_vi else (
			"... [Heavy white-noise static at %.1f MHz] ...\nDrag the tuning needle or select one of the 4 active beacons (88.5 / 94.2 / 101.8 / 106.4 MHz) to lock signal." % current_freq_mhz
		)

	_saved_feedback_lbl.text = last_saved_note
	_saved_feedback_lbl.visible = (last_saved_note != "")

	_scan_next_btn.text = "DÒ KÊNH KHÁC" if is_vi else "SCAN NEXT CHANNEL"
	_save_journal_btn.text = "LƯU THÔNG TIN VÀO NHẬT KÝ >" if is_vi else "SAVE INTEL TO JOURNAL >"
	_save_journal_btn.disabled = not locked


func _build_ui() -> void:
	UITheme.make_modal_backdrop(self)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 30)
	margin.add_theme_constant_override("margin_right", 30)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_bottom", 22)
	add_child(margin)

	var panel := PanelContainer.new()
	panel.name = "MonochromeRadioModal"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", UITheme.make_monochrome_panel(18, 14, 2))
	margin.add_child(panel)

	UITheme.attach_graphite_grain_overlay(panel)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 10)
	panel.add_child(root_v)

	var hdr := HBoxContainer.new()
	root_v.add_child(hdr)

	_title_lbl = Label.new()
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_lbl.add_theme_font_size_override("font_size", UITheme.FONT_TITLE)
	_title_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_PRIMARY)
	hdr.add_child(_title_lbl)

	_close_btn = Button.new()
	_close_btn.text = "✕"
	_close_btn.custom_minimum_size = Vector2(40, 34)
	UITheme.style_secondary_button(_close_btn, UITheme.FONT_BODY, false, 10, 4)
	_close_btn.pressed.connect(close_panel)
	hdr.add_child(_close_btn)

	var sep := ColorRect.new()
	sep.custom_minimum_size = Vector2(0, 1)
	sep.color = UITheme.COLOR_BORDER_ASH
	root_v.add_child(sep)

	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 16)
	root_v.add_child(cols)

	# --- LEFT: MÁY THU SÓNG NGẮN (Tactile Military Tuner + Oscilloscope + 4 Quick Channels) ---
	var left_panel := PanelContainer.new()
	left_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_panel.size_flags_stretch_ratio = 1.0
	left_panel.add_theme_stylebox_override("panel", UITheme.make_monochrome_panel(14, 12, 2, UITheme.COLOR_BORDER_ASH, Color(0.045, 0.045, 0.045, 0.96)))
	cols.add_child(left_panel)

	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 9)
	left_panel.add_child(lv)

	var l_top := HBoxContainer.new()
	lv.add_child(l_top)

	_left_hdr_lbl = Label.new()
	_left_hdr_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_left_hdr_lbl.add_theme_font_size_override("font_size", UITheme.FONT_LABEL)
	_left_hdr_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_MUTED)
	l_top.add_child(_left_hdr_lbl)

	_freq_readout_lbl = Label.new()
	_freq_readout_lbl.name = "FrequencyReadoutLabel"
	_freq_readout_lbl.add_theme_font_size_override("font_size", UITheme.FONT_HERO)
	_freq_readout_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_PRIMARY)
	l_top.add_child(_freq_readout_lbl)

	# Band scale numbers: 88 — 92 — 96 — 100 — 104 — 108 MHz
	var scale_lbl_row := HBoxContainer.new()
	lv.add_child(scale_lbl_row)
	for m in [88, 92, 96, 100, 104, 108]:
		var ml := Label.new()
		ml.text = "%d" % m if m < 108 else "108 MHz"
		if m < 108:
			ml.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ml.add_theme_font_size_override("font_size", 11)
		ml.add_theme_color_override("font_color", UITheme.COLOR_TEXT_MUTED)
		scale_lbl_row.add_child(ml)

	_dial_scale = FrequencyScaleDial.new()
	_dial_scale.name = "FrequencyScaleDial"
	_dial_scale.custom_minimum_size = Vector2(0, 34)
	lv.add_child(_dial_scale)

	var slider_row := HBoxContainer.new()
	slider_row.add_theme_constant_override("separation", 8)
	lv.add_child(slider_row)

	var step_down := Button.new()
	step_down.text = "◀"
	step_down.custom_minimum_size = Vector2(36, 32)
	UITheme.style_secondary_button(step_down, 12, false, 8, 4)
	step_down.pressed.connect(func() -> void: tune_to_frequency(current_freq_mhz - 0.2, true))
	slider_row.add_child(step_down)

	_freq_slider = HSlider.new()
	_freq_slider.name = "FrequencyDialSlider"
	_freq_slider.min_value = 88.0
	_freq_slider.max_value = 108.0
	_freq_slider.step = 0.1
	_freq_slider.value = current_freq_mhz
	_freq_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_freq_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_freq_slider.value_changed.connect(func(v: float) -> void: tune_to_frequency(v, false))
	slider_row.add_child(_freq_slider)

	var step_up := Button.new()
	step_up.text = "▶"
	step_up.custom_minimum_size = Vector2(36, 32)
	UITheme.style_secondary_button(step_up, 12, false, 8, 4)
	step_up.pressed.connect(func() -> void: tune_to_frequency(current_freq_mhz + 0.2, true))
	slider_row.add_child(step_up)

	# Oscilloscope Waveform + Vertical Segmented Signal-Strength LED Bar
	var scope_row := HBoxContainer.new()
	scope_row.add_theme_constant_override("separation", 10)
	scope_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lv.add_child(scope_row)

	_osc_widget = OscilloscopeWidget.new()
	_osc_widget.name = "OscilloscopeWaveform"
	_osc_widget.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_osc_widget.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_osc_widget.custom_minimum_size = Vector2(0, 96)
	scope_row.add_child(_osc_widget)

	_sig_bar = SignalStrengthBar.new()
	_sig_bar.name = "SignalStrengthLEDBar"
	_sig_bar.custom_minimum_size = Vector2(26, 96)
	scope_row.add_child(_sig_bar)

	# 4 Quick-Tune Channel Buttons (2x2 clean grid)
	var ch_grid := GridContainer.new()
	ch_grid.name = "QuickChannelsGrid"
	ch_grid.columns = 2
	ch_grid.add_theme_constant_override("h_separation", 8)
	ch_grid.add_theme_constant_override("v_separation", 8)
	lv.add_child(ch_grid)

	for cdef in CHANNELS:
		var cid := str(cdef["id"])
		var fq := float(cdef["freq"])
		var cb := Button.new()
		cb.name = "ChannelBtn_%s" % cid
		cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cb.custom_minimum_size = Vector2(0, 38)
		cb.clip_text = true
		UITheme.style_secondary_button(cb, UITheme.FONT_SMALL, false, 10, 6)
		cb.pressed.connect(func() -> void: tune_to_frequency(fq, true))
		ch_grid.add_child(cb)
		_channel_btns[cid] = cb

	# --- RIGHT: BẢN TIN THU ĐƯỢC ---
	var right_panel := PanelContainer.new()
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_panel.size_flags_stretch_ratio = 1.08
	right_panel.add_theme_stylebox_override("panel", UITheme.make_monochrome_panel(16, 12, 2, UITheme.COLOR_BORDER_ASH, Color(0.052, 0.052, 0.052, 0.98)))
	cols.add_child(right_panel)

	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 10)
	right_panel.add_child(rv)

	var r_top := HBoxContainer.new()
	rv.add_child(r_top)

	_right_hdr_lbl = Label.new()
	_right_hdr_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_right_hdr_lbl.add_theme_font_size_override("font_size", UITheme.FONT_LABEL)
	_right_hdr_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_MUTED)
	r_top.add_child(_right_hdr_lbl)

	var clar_pill := PanelContainer.new()
	clar_pill.add_theme_stylebox_override("panel", UITheme.make_slot_card_style(false, false, 10, 4, 2))
	r_top.add_child(clar_pill)

	_clarity_badge_lbl = Label.new()
	_clarity_badge_lbl.name = "SignalClarityLabel"
	_clarity_badge_lbl.add_theme_font_size_override("font_size", 12)
	clar_pill.add_child(_clarity_badge_lbl)

	_headline_lbl = Label.new()
	_headline_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_headline_lbl.add_theme_font_size_override("font_size", UITheme.FONT_SUBTITLE)
	_headline_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_PRIMARY)
	rv.add_child(_headline_lbl)

	var log_box := PanelContainer.new()
	log_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	log_box.add_theme_stylebox_override("panel", UITheme.make_monochrome_panel(12, 10, 2, UITheme.COLOR_BORDER_ASH, UITheme.COLOR_BAR_TRACK))
	rv.add_child(log_box)

	var log_scroll := ScrollContainer.new()
	log_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	log_box.add_child(log_scroll)

	_transcript_lbl = Label.new()
	_transcript_lbl.name = "BroadcastTranscriptLabel"
	_transcript_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_transcript_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_transcript_lbl.add_theme_font_size_override("font_size", UITheme.FONT_BODY)
	_transcript_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_SECONDARY)
	log_scroll.add_child(_transcript_lbl)

	_saved_feedback_lbl = Label.new()
	_saved_feedback_lbl.visible = false
	_saved_feedback_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_saved_feedback_lbl.add_theme_font_size_override("font_size", UITheme.FONT_SMALL)
	_saved_feedback_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_PRIMARY)
	rv.add_child(_saved_feedback_lbl)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 10)
	rv.add_child(btn_row)

	_scan_next_btn = Button.new()
	_scan_next_btn.name = "ScanNextChannelButton"
	_scan_next_btn.custom_minimum_size = Vector2(150, 44)
	UITheme.style_secondary_button(_scan_next_btn, UITheme.FONT_LABEL, false, 12, 8)
	_scan_next_btn.pressed.connect(scan_next_channel)
	btn_row.add_child(_scan_next_btn)

	_save_journal_btn = Button.new()
	_save_journal_btn.name = "SaveIntelToJournalButton"
	_save_journal_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_save_journal_btn.custom_minimum_size = Vector2(0, 44)
	UITheme.style_primary_cta(_save_journal_btn, UITheme.FONT_BODY, 14, 8)
	_save_journal_btn.pressed.connect(save_current_intel_to_journal)
	btn_row.add_child(_save_journal_btn)
