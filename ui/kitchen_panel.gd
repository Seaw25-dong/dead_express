extends Control

# V0.8.7 Stark Monochrome "This War of Mine" Galley Kitchen & Provisions UI (`ui/kitchen_panel.gd`).
# - Top Live Stock Summary Bar (Explicit Raw vs. Cooked visibility):
#   6 icon-badged pills: Đồ sống: X | Đồ chín: X | Đồ hộp: X | Nước mưa: X | Nước sạch: X | Nhiên liệu: X
# - Left (CÔNG THỨC CHẾ BIẾN): 4 clickable illustrated recipe cards:
#   Nấu bữa ăn nóng, Hầm súp dinh dưỡng, Đun sôi nước mưa, Sấy khô thịt ([✓ Đủ nguyên liệu] / [Thiếu nguyên liệu])
# - Right (CHI TIẾT MÓN ĂN): Large dish icon, visual ingredient flow ([icon] have/need + ... -> [icon] output),
#   effect preview, batch stepper `- [1] +`, cook duration, and stark off-white `NẤU NGAY` CTA button.

signal closed
signal recipe_cooked(recipe_id: String, batches: int, report: Dictionary)

const ItemDB := preload("res://data/item_database.gd")
const IconDB := preload("res://data/item_icon_db.gd")
const UITheme := preload("res://ui/ui_theme.gd")

const KITCHEN_RECIPES: Array[Dictionary] = [
	{
		"id": "cook_hot_meal",
		"icon_id": "cooked_meal",
		"out_id": "cooked_meal",
		"out_qty": 2,
		"minutes": 30,
		"title_vi": "Nấu bữa ăn nóng",
		"title_en": "Cook Hot Meal",
		"desc_vi": "Chế biến thịt/nguyên liệu sống với nước sạch và lửa bếp thành bữa hầm nóng.",
		"desc_en": "Cook raw provisions with clean water over stove fuel into hot stew.",
		"effect_vi": "+45% No • +15% Tinh thần • Ấm người",
		"effect_en": "+45% Satiety • +15% Morale • Warming",
		"inputs": {"raw_ingredients": 1, "clean_water_bottle": 1, "firewood_fuel": 1},
	},
	{
		"id": "simmer_nutritious_soup",
		"icon_id": "cooked_meal",
		"out_id": "nutritious_soup",
		"out_qty": 2,
		"minutes": 45,
		"title_vi": "Hầm súp dinh dưỡng",
		"title_en": "Simmer Nutritious Soup",
		"desc_vi": "Hầm kỹ nguyên liệu sống và nhiều nước sạch để bồi bổ cả độ no lẫn nước uống.",
		"desc_en": "Slow-simmer raw food and extra clean water into hearty restorative soup.",
		"effect_vi": "+52% No • +18% Nước • +15% Tinh thần • Ấm người",
		"effect_en": "+52% Satiety • +18% Water • +15% Morale • Warming",
		"inputs": {"raw_ingredients": 2, "clean_water_bottle": 2, "firewood_fuel": 1},
	},
	{
		"id": "boil_water",
		"icon_id": "clean_water",
		"out_id": "clean_water_bottle",
		"out_qty": 2,
		"minutes": 20,
		"title_vi": "Đun sôi nước mưa",
		"title_en": "Boil Rainwater",
		"desc_vi": "Đun sôi khử khuẩn nước mưa thu gom thành bình nước uống sạch an toàn.",
		"desc_en": "Boil collected rainwater over stove fuel into safe drinking canisters.",
		"effect_vi": "Tạo +2 Nước sạch (+36% Nước mỗi bình)",
		"effect_en": "Produces +2 Clean Water (+36% Hydration each)",
		"inputs": {"rainwater_canister": 1, "firewood_fuel": 1},
	},
	{
		"id": "cure_dried_meat",
		"icon_id": "raw_food",
		"out_id": "dried_meat",
		"out_qty": 2,
		"minutes": 40,
		"title_vi": "Sấy khô thịt",
		"title_en": "Smoke Dried Meat",
		"desc_vi": "Hun khói sấy khô nguyên liệu sống thành lương khô gọn nhẹ (0.25 kg) mang đi xa.",
		"desc_en": "Smoke raw provisions into compact 0.25 kg field rations for long expeditions.",
		"effect_vi": "+30% No • +5 Tinh thần • Siêu nhẹ 0.25 kg",
		"effect_en": "+30% Satiety • +5 Morale • Ultra-light 0.25 kg",
		"inputs": {"raw_ingredients": 2, "firewood_fuel": 1},
	},
]

var inventory_system: Node
var active_survivor: Node
var day_night: Node
var journal_system: Node
var ambient_audio: Node
var train_stations_manager: Node

var selected_recipe_id: String = "cook_hot_meal"
var batch_count: int = 1
var last_status_text: String = ""

var _title_lbl: Label
var _close_btn: Button
var _stock_pills_row: HBoxContainer
var _stock_pill_labels: Dictionary = {}

var _left_hdr_lbl: Label
var _recipe_list: VBoxContainer

var _right_hdr_lbl: Label
var _detail_icon: TextureRect
var _detail_title_lbl: Label
var _detail_perk_lbl: Label
var _flow_box: HFlowContainer
var _effect_lbl: Label
var _batch_minus_btn: Button
var _batch_val_lbl: Label
var _batch_plus_btn: Button
var _duration_lbl: Label
var _status_lbl: Label
var _cook_cta_btn: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build_ui()


func open_kitchen(
	inv_sys: Node,
	surv_ref: Node = null,
	day_night_ref: Node = null,
	journal_ref: Node = null,
	audio_ref: Node = null,
	stations_mgr_ref: Node = null
) -> void:
	inventory_system = inv_sys
	active_survivor = surv_ref
	day_night = day_night_ref
	journal_system = journal_ref
	ambient_audio = audio_ref
	train_stations_manager = stations_mgr_ref
	batch_count = 1
	last_status_text = ""
	refresh_ui()
	visible = true


func close_panel() -> void:
	visible = false
	closed.emit()


func get_live_stock_counts() -> Dictionary:
	if inventory_system == null:
		return {"raw": 0, "cooked": 0, "canned": 0, "rainwater": 0, "clean_water": 0, "fuel": 0}
	var raw_q: int = int(inventory_system.get_total_qty("raw_ingredients"))
	var cooked_q: int = (
		int(inventory_system.get_total_qty("cooked_meal"))
		+ int(inventory_system.get_total_qty("nutritious_soup"))
		+ int(inventory_system.get_total_qty("dried_meat"))
	)
	var canned_q: int = int(inventory_system.get_total_qty("canned_ration"))
	var rain_q: int = int(inventory_system.get_total_qty("rainwater_canister"))
	var clean_q: int = int(inventory_system.get_total_qty("clean_water_bottle"))
	var fuel_q: int = int(inventory_system.get_total_qty("firewood_fuel"))
	return {
		"raw": raw_q,
		"cooked": cooked_q,
		"canned": canned_q,
		"rainwater": rain_q,
		"clean_water": clean_q,
		"fuel": fuel_q,
	}


func select_recipe(recipe_id: String) -> void:
	selected_recipe_id = recipe_id
	batch_count = 1
	last_status_text = ""
	refresh_ui()


func adjust_batch(delta: int) -> void:
	var rec := _get_recipe_def(selected_recipe_id)
	var max_b := maxi(1, _max_affordable_batches(rec))
	batch_count = clampi(batch_count + delta, 1, maxi(1, mini(9, max_b)))
	refresh_ui()


func _get_recipe_def(rec_id: String) -> Dictionary:
	for r in KITCHEN_RECIPES:
		if str(r["id"]) == rec_id:
			return r
	return KITCHEN_RECIPES[0]


func _effective_inputs_for_one_batch(rec: Dictionary) -> Dictionary:
	var raw_in: Dictionary = rec.get("inputs", {})
	var out: Dictionary = {}
	var prof: Resource = active_survivor.profile if (active_survivor != null and "profile" in active_survivor) else null
	for iid in raw_in.keys():
		var need := int(raw_in[iid])
		if str(iid) == "raw_ingredients" and need >= 2 and prof != null and float(prof.cook_ingredient_multiplier) <= 0.80:
			need = maxi(1, need - 1)
		out[str(iid)] = need
	return out


func _compute_needed_qty(iid: String, per_batch_need: int, batches: int, consume_stove_credit: bool = false) -> int:
	if iid == "firewood_fuel" and train_stations_manager != null and train_stations_manager.has_method("compute_stove_firewood_needed"):
		var discounted: int = int(train_stations_manager.compute_stove_firewood_needed(per_batch_need, batches, consume_stove_credit))
		return discounted
	return per_batch_need * batches


func _max_affordable_batches(rec: Dictionary) -> int:
	if inventory_system == null:
		return 0
	var inputs := _effective_inputs_for_one_batch(rec)
	var max_b := 0
	for test_b in range(1, 20):
		var ok: bool = true
		for iid in inputs.keys():
			var need_tot: int = _compute_needed_qty(str(iid), int(inputs[iid]), test_b, false)
			if need_tot > 0 and int(inventory_system.get_total_qty(str(iid))) < need_tot:
				ok = false
				break
		if ok:
			max_b = test_b
		else:
			break
	return max_b


func cook_selected_now() -> Dictionary:
	if inventory_system == null:
		return {"ok": false}
	var rec := _get_recipe_def(selected_recipe_id)
	var max_b := _max_affordable_batches(rec)
	if max_b < 1:
		return {"ok": false}
	var batches := clampi(batch_count, 1, max_b)
	var eff_in := _effective_inputs_for_one_batch(rec)
	for iid in eff_in.keys():
		var consume_q: int = _compute_needed_qty(str(iid), int(eff_in[iid]), batches, true)
		if consume_q > 0:
			inventory_system.consume_any(str(iid), consume_q)

	var out_id := str(rec["out_id"])
	var out_qty := int(rec["out_qty"]) * batches
	inventory_system.add_train_item(out_id, out_qty)

	var total_mins := int(rec["minutes"]) * batches
	if day_night != null and day_night.has_method("advance_hours"):
		day_night.advance_hours(float(total_mins) / 60.0)
	elif day_night != null and "current_hour" in day_night:
		day_night.current_hour += float(total_mins) / 60.0
		while day_night.current_hour >= 24.0:
			day_night.current_hour -= 24.0
			day_night.current_day += 1

	var is_vi := TranslationServer.get_locale().begins_with("vi")
	var out_name := ItemDB.get_localized_name(out_id)
	last_status_text = ("Đã chế biến +%d %s (%d phút)." % [out_qty, out_name, total_mins]) if is_vi else ("Prepared +%d %s (%d min)." % [out_qty, out_name, total_mins])

	if journal_system != null and day_night != null and journal_system.has_method("record_event"):
		journal_system.record_event(int(day_night.current_day), str(day_night.get_formatted_clock()), last_status_text)
	if ambient_audio != null:
		if ambient_audio.has_method("play_sfx"):
			ambient_audio.play_sfx("cook")
		elif ambient_audio.has_method("play_ui_sfx"):
			ambient_audio.play_ui_sfx("confirm")

	batch_count = 1
	refresh_ui()
	var rep := {"ok": true, "recipe_id": selected_recipe_id, "batches": batches, "output_id": out_id, "output_qty": out_qty, "minutes": total_mins}
	recipe_cooked.emit(selected_recipe_id, batches, rep)
	return rep


func refresh_ui() -> void:
	if _recipe_list == null:
		return
	var is_vi := TranslationServer.get_locale().begins_with("vi")
	_title_lbl.text = "BẾP NẤU ĂN & LƯƠNG THỰC" if is_vi else "GALLEY STOVE & PROVISIONS"
	_left_hdr_lbl.text = "CÔNG THỨC CHẾ BIẾN" if is_vi else "COOKING RECIPES"
	_right_hdr_lbl.text = "CHI TIẾT MÓN ĂN" if is_vi else "RECIPE DETAILS"

	# 1. Refresh Top Live Stock Summary Bar (Explicit Raw vs. Cooked visibility)
	var counts := get_live_stock_counts()
	var pill_defs := [
		["raw", "Đồ sống: %d" if is_vi else "Raw Food: %d"],
		["cooked", "Đồ chín: %d" if is_vi else "Cooked: %d"],
		["canned", "Đồ hộp: %d" if is_vi else "Canned: %d"],
		["rainwater", "Nước mưa: %d" if is_vi else "Rainwater: %d"],
		["clean_water", "Nước sạch: %d" if is_vi else "Clean Water: %d"],
		["fuel", "Nhiên liệu: %d" if is_vi else "Fuel: %d"],
	]
	for pd in pill_defs:
		var k: String = pd[0]
		var fmt: String = pd[1]
		var lbl: Label = _stock_pill_labels.get(k)
		if lbl != null:
			lbl.text = fmt % int(counts.get(k, 0))

	# 2. Populate Left Recipe Cards
	for c in _recipe_list.get_children():
		_recipe_list.remove_child(c)
		c.queue_free()

	for rec in KITCHEN_RECIPES:
		var rid := str(rec["id"])
		var is_sel := (rid == selected_recipe_id)
		var can_make := (_max_affordable_batches(rec) >= 1)

		var card := PanelContainer.new()
		card.name = "RecipeCard_%s" % rid
		card.add_theme_stylebox_override("panel", UITheme.make_slot_card_style(is_sel, false, 10, 9, 2))
		_recipe_list.add_child(card)

		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(h)

		var ic := IconDB.make_icon_rect(str(rec["icon_id"]), 54.0)
		h.add_child(ic)

		var vb := VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_theme_constant_override("separation", 3)
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(vb)

		var tr_row := HBoxContainer.new()
		tr_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(tr_row)

		var tl := Label.new()
		tl.text = str(rec["title_vi" if is_vi else "title_en"])
		tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tl.add_theme_font_size_override("font_size", UITheme.FONT_BODY)
		tl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_PRIMARY)
		tr_row.add_child(tl)

		var tag_l := Label.new()
		tag_l.text = ("[✓ Đủ nguyên liệu]" if can_make else "[Thiếu nguyên liệu]") if is_vi else ("[✓ Ready]" if can_make else "[Missing]")
		tag_l.add_theme_font_size_override("font_size", 12)
		tag_l.add_theme_color_override("font_color", UITheme.COLOR_TEXT_PRIMARY if can_make else UITheme.COLOR_TEXT_MUTED)
		tr_row.add_child(tag_l)

		var dl := Label.new()
		dl.text = str(rec["desc_vi" if is_vi else "desc_en"])
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dl.add_theme_font_size_override("font_size", 12)
		dl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_MUTED)
		vb.add_child(dl)

		var hit := Button.new()
		hit.flat = true
		hit.focus_mode = Control.FOCUS_NONE
		hit.pressed.connect(func() -> void: select_recipe(rid))
		card.add_child(hit)

	# 3. Populate Right Detail & Visual Ingredient Flow
	var sel_rec := _get_recipe_def(selected_recipe_id)
	var max_aff := _max_affordable_batches(sel_rec)
	if max_aff >= 1:
		batch_count = clampi(batch_count, 1, mini(9, max_aff))
	else:
		batch_count = 1

	_detail_icon.texture = IconDB.get_icon(str(sel_rec["icon_id"]))
	_detail_title_lbl.text = str(sel_rec["title_vi" if is_vi else "title_en"])

	var prof: Resource = active_survivor.profile if (active_survivor != null and "profile" in active_survivor) else null
	var stove_tag: String = ""
	if train_stations_manager != null and bool(train_stations_manager.is_station_built("improved_stove")):
		stove_tag = " • Bếp lò cải tiến (-50% củi • +4°C)" if is_vi else " • Improved Stove (-50% fuel • +4°C)"
	if prof != null and float(prof.cook_ingredient_multiplier) <= 0.80:
		_detail_perk_lbl.text = (("Đầu bếp: %s (-25%% nguyên liệu sống)" % str(prof.short_name)) if is_vi else ("Cook: %s (-25%% raw provisions)" % str(prof.short_name))) + stove_tag
	elif prof != null:
		_detail_perk_lbl.text = (("Người nấu: %s (Kỹ năng nấu ăn %d/100)" % [str(prof.short_name), int(prof.skill_cooking)]) if is_vi else ("Cook: %s (Cooking %d/100)" % [str(prof.short_name), int(prof.skill_cooking)])) + stove_tag
	else:
		_detail_perk_lbl.text = stove_tag.trim_prefix(" • ")

	for c in _flow_box.get_children():
		_flow_box.remove_child(c)
		c.queue_free()

	var eff_in := _effective_inputs_for_one_batch(sel_rec)
	var in_keys := eff_in.keys()
	for idx in range(in_keys.size()):
		var iid := str(in_keys[idx])
		var need_tot := _compute_needed_qty(iid, int(eff_in[iid]), batch_count, false)
		var have_tot := int(inventory_system.get_total_qty(iid)) if inventory_system != null else 0
		_flow_box.add_child(_make_flow_chip(iid, "%s %d/%d" % [_short_kitchen_item_name(iid, is_vi), have_tot, need_tot], have_tot >= need_tot))
		if idx < in_keys.size() - 1:
			_flow_box.add_child(_make_flow_symbol("+"))

	_flow_box.add_child(_make_flow_symbol("→"))
	var out_id := str(sel_rec["out_id"])
	var out_tot := int(sel_rec["out_qty"]) * batch_count
	_flow_box.add_child(_make_flow_chip(out_id, "%s x%d" % [ItemDB.get_localized_name(out_id), out_tot], true, true))

	_effect_lbl.text = str(sel_rec["effect_vi" if is_vi else "effect_en"])
	_batch_val_lbl.text = str(batch_count)
	_batch_minus_btn.disabled = (batch_count <= 1)
	_batch_plus_btn.disabled = (max_aff <= batch_count or batch_count >= 9)

	var total_mins := int(sel_rec["minutes"]) * batch_count
	_duration_lbl.text = ("Thời gian chế biến: %d phút" % total_mins) if is_vi else ("Cook duration: %d min" % total_mins)
	_status_lbl.text = last_status_text
	_status_lbl.visible = (last_status_text != "")

	_cook_cta_btn.text = "NẤU NGAY" if is_vi else "COOK NOW"
	_cook_cta_btn.disabled = (max_aff < 1)


func _short_kitchen_item_name(iid: String, is_vi: bool) -> String:
	match iid:
		"raw_ingredients": return "Đồ sống" if is_vi else "Raw Food"
		"clean_water_bottle": return "Nước sạch" if is_vi else "Clean Water"
		"rainwater_canister": return "Nước mưa" if is_vi else "Rainwater"
		"firewood_fuel": return "Nhiên liệu" if is_vi else "Fuel"
	return ItemDB.get_localized_name(iid)


func _make_flow_chip(item_id: String, txt: String, enough: bool, is_output: bool = false) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", UITheme.make_slot_card_style(is_output, not enough, 8, 5, 2))
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 5)
	pc.add_child(hb)
	hb.add_child(IconDB.make_icon_rect(item_id, 28.0))
	var lb := Label.new()
	lb.text = txt
	lb.add_theme_font_size_override("font_size", 12)
	lb.add_theme_color_override("font_color", UITheme.COLOR_TEXT_PRIMARY if enough else UITheme.COLOR_TEXT_MUTED)
	hb.add_child(lb)
	return pc


func _make_flow_symbol(sym: String) -> Label:
	var lb := Label.new()
	lb.text = " %s " % sym
	lb.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lb.add_theme_font_size_override("font_size", UITheme.FONT_BODY)
	lb.add_theme_color_override("font_color", UITheme.COLOR_TEXT_MUTED)
	return lb


func _build_ui() -> void:
	UITheme.make_modal_backdrop(self)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 20)
	add_child(margin)

	var panel := PanelContainer.new()
	panel.name = "MonochromeKitchenModal"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", UITheme.make_monochrome_panel(18, 14, 2))
	margin.add_child(panel)

	UITheme.attach_graphite_grain_overlay(panel)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 10)
	panel.add_child(root_v)

	# Header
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

	# Top Live Stock Summary Bar (6 icon-badged monochrome pills)
	_stock_pills_row = HBoxContainer.new()
	_stock_pills_row.name = "KitchenLiveStockBar"
	_stock_pills_row.add_theme_constant_override("separation", 8)
	root_v.add_child(_stock_pills_row)

	var pill_icons := [
		["raw", "raw_food"],
		["cooked", "cooked_meal"],
		["canned", "canned_food"],
		["rainwater", "rainwater"],
		["clean_water", "clean_water"],
		["fuel", "firewood_fuel"],
	]
	for pi in pill_icons:
		var k: String = pi[0]
		var ic_id: String = pi[1]
		var pill := PanelContainer.new()
		pill.name = "StockPill_%s" % k
		pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pill.add_theme_stylebox_override("panel", UITheme.make_slot_card_style(k == "raw" or k == "cooked", false, 8, 5, 2))
		_stock_pills_row.add_child(pill)

		var ph := HBoxContainer.new()
		ph.alignment = BoxContainer.ALIGNMENT_CENTER
		ph.add_theme_constant_override("separation", 6)
		pill.add_child(ph)

		ph.add_child(IconDB.make_icon_rect(ic_id, 24.0))
		var pl := Label.new()
		pl.add_theme_font_size_override("font_size", 13)
		pl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_PRIMARY)
		ph.add_child(pl)
		_stock_pill_labels[k] = pl

	var sep := ColorRect.new()
	sep.custom_minimum_size = Vector2(0, 1)
	sep.color = UITheme.COLOR_BORDER_ASH
	root_v.add_child(sep)

	# Split Body: Left (Recipes) | Right (Dish Details)
	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 14)
	root_v.add_child(cols)

	var left_panel := PanelContainer.new()
	left_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_panel.size_flags_stretch_ratio = 1.05
	left_panel.add_theme_stylebox_override("panel", UITheme.make_monochrome_panel(12, 10, 2, UITheme.COLOR_BORDER_ASH, Color(0.045, 0.045, 0.045, 0.96)))
	cols.add_child(left_panel)

	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 8)
	left_panel.add_child(lv)

	_left_hdr_lbl = Label.new()
	_left_hdr_lbl.add_theme_font_size_override("font_size", UITheme.FONT_LABEL)
	_left_hdr_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_MUTED)
	lv.add_child(_left_hdr_lbl)

	var l_scroll := ScrollContainer.new()
	l_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	l_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	lv.add_child(l_scroll)

	_recipe_list = VBoxContainer.new()
	_recipe_list.name = "KitchenRecipesList"
	_recipe_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_recipe_list.add_theme_constant_override("separation", 8)
	l_scroll.add_child(_recipe_list)

	# Right Column: Dish Details
	var right_panel := PanelContainer.new()
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_panel.size_flags_stretch_ratio = 1.05
	right_panel.add_theme_stylebox_override("panel", UITheme.make_monochrome_panel(16, 12, 2, UITheme.COLOR_BORDER_ASH, Color(0.052, 0.052, 0.052, 0.98)))
	cols.add_child(right_panel)

	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 10)
	right_panel.add_child(rv)

	_right_hdr_lbl = Label.new()
	_right_hdr_lbl.add_theme_font_size_override("font_size", UITheme.FONT_LABEL)
	_right_hdr_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_MUTED)
	rv.add_child(_right_hdr_lbl)

	var top_dish := HBoxContainer.new()
	top_dish.add_theme_constant_override("separation", 14)
	rv.add_child(top_dish)

	var icon_box := PanelContainer.new()
	icon_box.add_theme_stylebox_override("panel", UITheme.make_monochrome_panel(8, 8, 2, UITheme.COLOR_BORDER_ASH, UITheme.COLOR_BAR_TRACK))
	top_dish.add_child(icon_box)

	_detail_icon = TextureRect.new()
	_detail_icon.custom_minimum_size = Vector2(84, 84)
	_detail_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_detail_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_box.add_child(_detail_icon)

	var dish_titles := VBoxContainer.new()
	dish_titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dish_titles.alignment = BoxContainer.ALIGNMENT_CENTER
	dish_titles.add_theme_constant_override("separation", 4)
	top_dish.add_child(dish_titles)

	_detail_title_lbl = Label.new()
	_detail_title_lbl.add_theme_font_size_override("font_size", UITheme.FONT_TITLE)
	_detail_title_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_PRIMARY)
	dish_titles.add_child(_detail_title_lbl)

	_detail_perk_lbl = Label.new()
	_detail_perk_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_perk_lbl.add_theme_font_size_override("font_size", UITheme.FONT_SMALL)
	_detail_perk_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_MUTED)
	dish_titles.add_child(_detail_perk_lbl)

	# Visual Ingredient Flow
	_flow_box = HFlowContainer.new()
	_flow_box.name = "IngredientFlowContainer"
	_flow_box.add_theme_constant_override("h_separation", 4)
	_flow_box.add_theme_constant_override("v_separation", 6)
	rv.add_child(_flow_box)

	var eff_box := PanelContainer.new()
	eff_box.add_theme_stylebox_override("panel", UITheme.make_slot_card_style(false, false, 10, 8, 2))
	rv.add_child(eff_box)

	_effect_lbl = Label.new()
	_effect_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_effect_lbl.add_theme_font_size_override("font_size", UITheme.FONT_BODY)
	_effect_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_PRIMARY)
	eff_box.add_child(_effect_lbl)

	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rv.add_child(sp)

	# Batch Stepper & Cook Duration Row
	var batch_row := HBoxContainer.new()
	batch_row.add_theme_constant_override("separation", 10)
	rv.add_child(batch_row)

	_batch_minus_btn = Button.new()
	_batch_minus_btn.text = "−"
	_batch_minus_btn.custom_minimum_size = Vector2(40, 38)
	UITheme.style_secondary_button(_batch_minus_btn, UITheme.FONT_SUBTITLE, false, 10, 4)
	_batch_minus_btn.pressed.connect(func() -> void: adjust_batch(-1))
	batch_row.add_child(_batch_minus_btn)

	var b_pill := PanelContainer.new()
	b_pill.custom_minimum_size = Vector2(54, 38)
	b_pill.add_theme_stylebox_override("panel", UITheme.make_slot_card_style(true, false, 8, 4, 2))
	batch_row.add_child(b_pill)

	_batch_val_lbl = Label.new()
	_batch_val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_batch_val_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_batch_val_lbl.add_theme_font_size_override("font_size", UITheme.FONT_SUBTITLE)
	_batch_val_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_PRIMARY)
	b_pill.add_child(_batch_val_lbl)

	_batch_plus_btn = Button.new()
	_batch_plus_btn.text = "+"
	_batch_plus_btn.custom_minimum_size = Vector2(40, 38)
	UITheme.style_secondary_button(_batch_plus_btn, UITheme.FONT_SUBTITLE, false, 10, 4)
	_batch_plus_btn.pressed.connect(func() -> void: adjust_batch(1))
	batch_row.add_child(_batch_plus_btn)

	_duration_lbl = Label.new()
	_duration_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_duration_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_duration_lbl.add_theme_font_size_override("font_size", UITheme.FONT_LABEL)
	_duration_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_SECONDARY)
	batch_row.add_child(_duration_lbl)

	_status_lbl = Label.new()
	_status_lbl.visible = false
	_status_lbl.add_theme_font_size_override("font_size", UITheme.FONT_SMALL)
	_status_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_PRIMARY)
	rv.add_child(_status_lbl)

	_cook_cta_btn = Button.new()
	_cook_cta_btn.name = "CookNowButton"
	_cook_cta_btn.custom_minimum_size = Vector2(0, 46)
	UITheme.style_primary_cta(_cook_cta_btn, UITheme.FONT_SUBTITLE, 16, 10)
	_cook_cta_btn.pressed.connect(cook_selected_now)
	rv.add_child(_cook_cta_btn)
