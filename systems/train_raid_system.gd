extends Node

# V0.9.0 Pillar 5B — Sudden External Train Attacks (`systems/train_raid_system.gd`).
# - Triggers sudden external assaults (`Xác sống` or `Kẻ cướp`) while parked at a city
#   (higher risk when Threat `Đe dọa` is high or at night).
# - Opens an urgent stark monochrome tactical defense modal:
#   `⚠ BỊ TẤN CÔNG NGOÀI TÀU — Xác sống / Kẻ cướp đang áp sát toa!`
# - Player chooses:
#   1) Armed Defense (uses best firearm + 1 ammo in storage/pack, or best melee weapon, or unarmed struggle)
#   2) Hold Reinforced Carriage Doors (`Gia cố Toa` / locked gangway bulkheads absorb the assault)
#   3) Turn Off Lights & Hide (risks breached shutters, minor injury, or stolen provisions).

signal external_raid_triggered(raid_info: Dictionary)
signal external_raid_resolved(outcome: Dictionary)

const UITheme := preload("res://ui/ui_theme.gd")
const ItemDB := preload("res://data/item_database.gd")
const IconDB := preload("res://data/item_icon_db.gd")

var main: Node
var coordinator: Node
var rng: RandomNumberGenerator

var raid_active: bool = false
var active_raid: Dictionary = {}
var hull_reinforcement_level: int = 0
var raids_repelled_count: int = 0
var last_raid_outcome: Dictionary = {}

var _raid_check_hours_accum: float = 0.0
var _raid_cooldown_hours: float = 5.0

var raid_modal: Control
var _title_lbl: Label
var _desc_lbl: Label
var _status_lbl: Label
var _btn_defend_armed: Button
var _btn_hold_doors: Button
var _btn_hide_wait: Button


func _ready() -> void:
	rng = RandomNumberGenerator.new()
	rng.seed = 909202


func initialize_for_main(main_ref: Node, coord_ref: Node) -> void:
	main = main_ref
	coordinator = coord_ref
	_build_raid_modal()


func reset_for_new_game(seed_val: int = 909202) -> void:
	if rng == null:
		rng = RandomNumberGenerator.new()
	rng.seed = seed_val
	raid_active = false
	active_raid.clear()
	hull_reinforcement_level = 0
	raids_repelled_count = 0
	last_raid_outcome.clear()
	_raid_check_hours_accum = 0.0
	_raid_cooldown_hours = 5.0
	if raid_modal != null:
		raid_modal.visible = false


func add_hull_reinforcement(levels: int = 1) -> void:
	hull_reinforcement_level = clampi(hull_reinforcement_level + levels, 0, 5)


func has_reinforced_carriage_doors() -> bool:
	if hull_reinforcement_level > 0:
		return true
	if coordinator != null and coordinator.threat_manager != null:
		var locked_cnt := 0
		for i in range(7):
			if bool(coordinator.threat_manager.is_bulkhead_locked(i)):
				locked_cnt += 1
		if locked_cnt >= 2:
			return true
	return false


func get_best_train_defense_weapon(inv: Node) -> Dictionary:
	if inv == null:
		return {"id": "", "is_firearm": false, "ammo_id": "", "damage": 12.0}
	if int(inv.get_total_qty("hunting_rifle")) > 0 and int(inv.get_total_qty("ammo_rifle")) > 0:
		return {"id": "hunting_rifle", "is_firearm": true, "ammo_id": "ammo_rifle", "damage": 78.0}
	if int(inv.get_total_qty("pistol_9mm")) > 0:
		if int(inv.get_total_qty("ammo_9mm")) > 0:
			return {"id": "pistol_9mm", "is_firearm": true, "ammo_id": "ammo_9mm", "damage": 48.0}
		if int(inv.get_total_qty("pistol_ammo")) > 0:
			return {"id": "pistol_9mm", "is_firearm": true, "ammo_id": "pistol_ammo", "damage": 48.0}
	for pair in [
		["fire_axe", 44.0],
		["crowbar", 36.0],
		["machete", 34.0],
		["police_baton", 34.0],
		["railway_wrench", 32.0],
		["combat_knife", 26.0],
		["mechanical_tools", 24.0],
		["kitchen_knife", 18.0],
	]:
		var wid := str(pair[0])
		if int(inv.get_total_qty(wid)) > 0:
			return {"id": wid, "is_firearm": false, "ammo_id": "", "damage": float(pair[1])}
	return {"id": "", "is_firearm": false, "ammo_id": "", "damage": 12.0}


func _build_raid_modal() -> void:
	if main == null or main.get("hud_layer") == null:
		return
	raid_modal = Control.new()
	raid_modal.name = "TrainExternalRaidModal"
	raid_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	raid_modal.mouse_filter = Control.MOUSE_FILTER_STOP
	raid_modal.visible = false
	main.hud_layer.add_child(raid_modal)

	UITheme.make_modal_backdrop(raid_modal)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	raid_modal.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(640, 0)
	panel.add_theme_stylebox_override("panel", UITheme.make_monochrome_panel(22, 18, 2, UITheme.COLOR_BORDER_ACTIVE))
	center.add_child(panel)
	UITheme.attach_graphite_grain_overlay(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	panel.add_child(vb)

	_title_lbl = Label.new()
	_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.style_label(_title_lbl, UITheme.FONT_TITLE, UITheme.COLOR_TEXT_PRIMARY, true)
	vb.add_child(_title_lbl)

	var sep := ColorRect.new()
	sep.custom_minimum_size = Vector2(0, 1)
	sep.color = UITheme.COLOR_BORDER_ASH
	vb.add_child(sep)

	_desc_lbl = Label.new()
	_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.style_label(_desc_lbl, UITheme.FONT_BODY, UITheme.COLOR_TEXT_SECONDARY)
	vb.add_child(_desc_lbl)

	var st_box := PanelContainer.new()
	st_box.add_theme_stylebox_override("panel", UITheme.make_slot_card_style(false, false, 12, 9, 2))
	vb.add_child(st_box)

	_status_lbl = Label.new()
	_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.style_label(_status_lbl, UITheme.FONT_SMALL, UITheme.COLOR_TEXT_PRIMARY)
	st_box.add_child(_status_lbl)

	_btn_defend_armed = Button.new()
	_btn_defend_armed.name = "RaidArmedDefendButton"
	_btn_defend_armed.custom_minimum_size = Vector2(0, 44)
	UITheme.style_primary_cta(_btn_defend_armed, UITheme.FONT_LABEL, 14, 8)
	_btn_defend_armed.pressed.connect(func() -> void: resolve_active_raid("armed_defend"))
	vb.add_child(_btn_defend_armed)

	_btn_hold_doors = Button.new()
	_btn_hold_doors.name = "RaidHoldReinforcedDoorsButton"
	_btn_hold_doors.custom_minimum_size = Vector2(0, 40)
	UITheme.style_secondary_button(_btn_hold_doors, UITheme.FONT_SMALL, false, 14, 7)
	_btn_hold_doors.pressed.connect(func() -> void: resolve_active_raid("hold_reinforced_doors"))
	vb.add_child(_btn_hold_doors)

	_btn_hide_wait = Button.new()
	_btn_hide_wait.name = "RaidHideWaitButton"
	_btn_hide_wait.custom_minimum_size = Vector2(0, 38)
	UITheme.style_secondary_button(_btn_hide_wait, UITheme.FONT_SMALL, false, 14, 6)
	_btn_hide_wait.pressed.connect(func() -> void: resolve_active_raid("hide_risk_breach"))
	vb.add_child(_btn_hide_wait)


func step_raids(game_hours: float, is_night: bool) -> void:
	if raid_active or main == null or game_hours <= 0.0:
		return
	if coordinator != null and (bool(coordinator.is_playable_scavenge_active()) or bool(coordinator.breach_manager.breach_active)):
		return
	if main.get("locomotive_system") != null and not bool(main.locomotive_system.is_stationary()):
		return
	if _raid_cooldown_hours > 0.0:
		_raid_cooldown_hours = maxf(0.0, _raid_cooldown_hours - game_hours)
		return

	_raid_check_hours_accum += game_hours
	if _raid_check_hours_accum < 5.2:
		return
	_raid_check_hours_accum = 0.0

	var threat_val := 20.0
	if coordinator != null and coordinator.threat_manager != null:
		threat_val = float(coordinator.threat_manager.threat_value)

	var chance := 0.05 + (threat_val / 100.0) * 0.22 + (0.14 if is_night else 0.0)
	if rng.randf() < chance:
		var kind := "zombies" if (is_night or rng.randf() < 0.62) else "bandits"
		trigger_external_attack(kind)


func trigger_external_attack(attacker_type: String = "") -> Dictionary:
	if raid_active:
		return active_raid
	var kind := attacker_type
	if kind == "":
		kind = "zombies" if rng.randf() < 0.60 else "bandits"
	raid_active = true
	active_raid = {
		"attacker_type": kind,
		"day": int(main.day_night.current_day) if (main != null and main.get("day_night") != null) else 1,
	}
	if main != null and main.get("ambient_audio") != null and main.ambient_audio.has_method("play_sfx"):
		main.ambient_audio.play_sfx("breach")
	if main != null and main.get("camera_rig") != null:
		main.camera_rig.input_enabled = false
		if main.camera_rig.has_method("trigger_camera_shake"):
			main.camera_rig.trigger_camera_shake(0.12, 0.16)
	_refresh_raid_modal_ui()
	if raid_modal != null:
		raid_modal.visible = true
	external_raid_triggered.emit(active_raid)
	return active_raid


func _refresh_raid_modal_ui() -> void:
	if raid_modal == null:
		return
	var is_vi := TranslationServer.get_locale().begins_with("vi")
	var is_zomb := (str(active_raid.get("attacker_type", "zombies")) == "zombies")
	var w_info := get_best_train_defense_weapon(main.inventory_system if main != null else null)
	var wid := str(w_info.get("id", ""))
	var w_name := ItemDB.get_localized_name(wid) if wid != "" else ("Tay không" if is_vi else "Unarmed")
	var reinf := has_reinforced_carriage_doors()

	if is_zomb:
		_title_lbl.text = "⚠ BỊ TẤN CÔNG NGOÀI TÀU — Xác sống đang áp sát toa!" if is_vi else "⚠ EXTERNAL TRAIN ATTACK — Infected Swarming Carriage Doors!"
		_desc_lbl.text = (
			"Tiếng cào cấu và đập ầm ầm vang lên dọc cửa chớp thép Toa 1! Bầy xác sống đánh hơi thấy đoàn tàu đang đỗ."
			if is_vi else
			"Frenzied pounding echoes along the outer carriage shutters! A pack of infected is trying to pry into the parked train."
		)
	else:
		_title_lbl.text = "⚠ BỊ TẤN CÔNG NGOÀI TÀU — Kẻ cướp đang áp sát toa!" if is_vi else "⚠ EXTERNAL TRAIN ATTACK — Raiders Breaching Outer Lockers!"
		_desc_lbl.text = (
			"Một toán cướp đường sắt có vũ trang đang rình cậy khoang hàng bên ngoài dưới màn sương lạnh!"
			if is_vi else
			"Armed trackside raiders are attempting to force open the exterior storage bay!"
		)

	var reinf_txt := (
		("Đã gia cố (Cấp %d)" % maxi(1, hull_reinforcement_level)) if reinf else "Chưa gia cố (Dễ bị cậy bung)"
	) if is_vi else (
		("Reinforced (Tier %d)" % maxi(1, hull_reinforcement_level)) if reinf else "Unreinforced (Breach risk)"
	)
	var ammo_note := (" • -1 viên đạn" if is_vi else " • -1 round") if bool(w_info.get("is_firearm", false)) else ""
	_status_lbl.text = (
		"• Vũ khí phòng thủ tốt nhất sẵn có: %s (Sát thương %.0f%s)\n• Trạng thái Cửa chớp & Vách toa: %s" % [w_name, float(w_info["damage"]), ammo_note, reinf_txt]
		if is_vi else
		"• Best Available Defense Weapon: %s (DMG %.0f%s)\n• Carriage Door Reinforcement: %s" % [w_name, float(w_info["damage"]), ammo_note, reinf_txt]
	)

	_btn_defend_armed.text = ("CỬ NGƯỜI RA PHÒNG THỦ (%s) ▶" % w_name) if is_vi else ("DISPATCH ARMED DEFENDER (%s) ▶" % w_name)
	_btn_hold_doors.text = ("DỰA VÀO CỬA GIA CỐ TOA (%s)" % ("An toàn cao" if reinf else "Nguy cơ bung cửa")) if is_vi else ("HOLD REINFORCED DOORS (%s)" % ("Secure" if reinf else "Breach Risk"))
	_btn_hide_wait.text = "TẮT ĐÈN ẨN NẤP (Chấp nhận rủi ro mất vật tư)" if is_vi else "DOUSE LIGHTS & HIDE (Risk stolen supplies)"


func resolve_active_raid(choice_id: String) -> Dictionary:
	if not raid_active:
		return {"ok": false}
	var is_vi := TranslationServer.get_locale().begins_with("vi")
	var kind := str(active_raid.get("attacker_type", "zombies"))
	var inv: Node = main.inventory_system if main != null else null
	var defender: Node = main.active_survivor if main != null else null
	if coordinator != null and coordinator.party_manager != null:
		var onboard: Array = coordinator.party_manager.get_onboard_living_survivors()
		if not onboard.is_empty():
			defender = onboard[0]

	var stolen: Dictionary = {}
	var hp_lost := 0.0
	var ammo_spent_id := ""
	var weapon_used_id := ""
	var summary_vi := ""
	var summary_en := ""

	match choice_id:
		"armed_defend":
			var w_info := get_best_train_defense_weapon(inv)
			weapon_used_id = str(w_info.get("id", ""))
			if bool(w_info.get("is_firearm", false)) and inv != null:
				ammo_spent_id = str(w_info["ammo_id"])
				inv.consume_any(ammo_spent_id, 1)
				summary_vi = "✓ Đã nổ súng (%s, -1 đạn) đẩy lùi cuộc tấn công ngoài tàu mà không ai bị thương!" % ItemDB.get_localized_name(weapon_used_id)
				summary_en = "✓ Fired %s (-1 round) and drove off the external attackers with zero casualties!" % ItemDB.get_localized_name(weapon_used_id)
				if defender != null and defender.has_method("apply_stat_delta"):
					defender.apply_stat_delta({"morale": 4.0})
			elif weapon_used_id != "":
				var dmg_val := float(w_info.get("damage", 24.0))
				hp_lost = 0.0 if dmg_val >= 34.0 else 5.0
				if hp_lost > 0.0 and defender != null:
					if kind == "zombies" and defender.has_method("apply_zombie_injury"):
						defender.apply_zombie_injury(hp_lost, 0.0, 1.0)
					elif defender.has_method("apply_stat_delta"):
						defender.apply_stat_delta({"health": -hp_lost})
				summary_vi = "✓ Đã dùng %s đánh bật kẻ địch áp sát toa tàu%s!" % [ItemDB.get_localized_name(weapon_used_id), (" (-%.0f HP)" % hp_lost) if hp_lost > 0.0 else ""]
				summary_en = "✓ Repelled the attackers at the carriage door using %s%s!" % [ItemDB.get_localized_name(weapon_used_id), (" (-%.0f HP)" % hp_lost) if hp_lost > 0.0 else ""]
			else:
				hp_lost = 15.0
				if defender != null:
					if kind == "zombies" and defender.has_method("apply_zombie_injury"):
						defender.apply_zombie_injury(hp_lost, 6.0, 3.0)
					elif defender.has_method("apply_stat_delta"):
						defender.apply_stat_delta({"health": -hp_lost, "morale": -4.0})
				summary_vi = "⚠ Đẩy lùi kẻ tấn công bằng tay không nhưng thành viên phòng thủ bị thương (-%.0f HP)!" % hp_lost
				summary_en = "⚠ Fought off the attackers unarmed, but the defender suffered wounds (-%.0f HP)!" % hp_lost

		"hold_reinforced_doors":
			if has_reinforced_carriage_doors():
				if hull_reinforcement_level > 0:
					hull_reinforcement_level = maxi(0, hull_reinforcement_level - 1)
				summary_vi = "✓ Cửa chớp gia cố thép đã chặn đứng cuộc đột nhập — kẻ tấn công đập cửa bất lực rồi bỏ đi!"
				summary_en = "✓ Reinforced carriage shutters held firm — the attackers battered the steel hull and gave up!"
			else:
				if kind == "bandits":
					stolen = _steal_small_provisions(inv, 1)
					summary_vi = "⚠ Cửa toa chưa gia cố bị cậy hé — kẻ cướp giật mất một ít nhu yếu phẩm ngoài kho!"
					summary_en = "⚠ Unreinforced shutter gave way — raiders snatched supplies from the outer locker!"
				else:
					hp_lost = 10.0
					if defender != null and defender.has_method("apply_zombie_injury"):
						defender.apply_zombie_injury(hp_lost, 4.0, 2.0)
					summary_vi = "⚠ Xác sống thò tay qua khe cửa chưa gia cố cào trúng thành viên giữ cửa (-10 HP)!"
					summary_en = "⚠ An infected clawed through an unreinforced shutter gap (-10 HP)!"

		_:
			if kind == "bandits":
				stolen = _steal_small_provisions(inv, 2)
				summary_vi = "⚠ Tắt đèn ẩn nấp — toán cướp cạy kho ngoài lấy mất vật tư rồi rút đi."
				summary_en = "⚠ Hid in the dark — raiders looted the outer supply locker before retreating."
			else:
				if has_reinforced_carriage_doors():
					summary_vi = "✓ Đoàn tàu tắt đèn nằm im; xác sống lảng vảng quanh cửa gia cố rồi bỏ đi."
					summary_en = "✓ Kept silent in the dark; infected prowled past the reinforced doors and wandered off."
				else:
					if coordinator != null and coordinator.threat_manager != null:
						coordinator.threat_manager.add_threat(8.0)
					summary_vi = "⚠ Xác sống đập hỏng một phần chốt cửa ngoài trước khi bỏ đi (+8% Đe dọa)."
					summary_en = "⚠ Infected damaged an outer door latch before wandering away (+8% Threat)."

	raid_active = false
	active_raid.clear()
	raids_repelled_count += 1
	_raid_cooldown_hours = 9.0
	if coordinator != null and coordinator.threat_manager != null and choice_id != "hide_risk_breach":
		coordinator.threat_manager.add_threat(-16.0)
	if raid_modal != null:
		raid_modal.visible = false
	if main != null and main.has_method("_on_modal_closed"):
		main._on_modal_closed()

	var msg := summary_vi if is_vi else summary_en
	if main != null and main.has_method("_show_notification"):
		main._show_notification(msg)
	if main != null and main.get("journal_system") != null and main.get("day_night") != null:
		main.journal_system.record_event(int(main.day_night.current_day), str(main.day_night.get_formatted_clock()), msg)
	if main != null and main.has_method("_refresh_survivor_card_ui"):
		main._refresh_survivor_card_ui()

	last_raid_outcome = {
		"ok": true,
		"choice_id": choice_id,
		"attacker_type": kind,
		"weapon_used_id": weapon_used_id,
		"ammo_spent_id": ammo_spent_id,
		"hp_lost": hp_lost,
		"stolen_items": stolen,
		"summary_vi": summary_vi,
		"summary_en": summary_en,
	}
	external_raid_resolved.emit(last_raid_outcome)
	return last_raid_outcome


func _steal_small_provisions(inv: Node, max_types: int = 2) -> Dictionary:
	var out: Dictionary = {}
	if inv == null:
		return out
	var types_taken := 0
	for cid in ["canned_ration", "clean_water_bottle", "raw_ingredients"]:
		if types_taken >= max_types:
			break
		var have := int(inv.get_train_qty(cid))
		if have > 0:
			var take := mini(have, 1 if types_taken > 0 else mini(2, have))
			inv.remove_train_item(cid, take)
			out[cid] = take
			types_taken += 1
	return out


func export_save_data() -> Dictionary:
	return {
		"hull_reinforcement_level": hull_reinforcement_level,
		"raids_repelled_count": raids_repelled_count,
		"cooldown_hours": _raid_cooldown_hours,
	}


func import_save_data(data: Dictionary) -> void:
	raid_active = false
	active_raid.clear()
	if raid_modal != null:
		raid_modal.visible = false
	hull_reinforcement_level = clampi(int(data.get("hull_reinforcement_level", 0)), 0, 5)
	raids_repelled_count = maxi(0, int(data.get("raids_repelled_count", 0)))
	_raid_cooldown_hours = float(data.get("cooldown_hours", 5.0))
