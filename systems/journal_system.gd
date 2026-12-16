extends Node

# Persistent Survivor & Railway Journey Journal for DEAD EXPRESS V0.5.2 (DX-01 fix).
# Stores structured bilingual (VI + EN) records + structured source/category IDs so
# live language switching (VI -> EN -> VI) renders ALL categories, source tags, and
# historical entries cleanly in the active locale.
# Intentional technical signal codes / frequencies are documented in SIGNAL_ALLOWLIST.

signal journal_updated

const SIGNAL_ALLOWLIST := [
	"WX-ALERT", "CAB-ALERT", "SOS",
	"148.4 MHz", "148.8 MHz", "149.2 MHz", "150.0 MHz", "151.6 MHz",
	"152.4 MHz", "153.2 MHz", "154.0 MHz", "155.8 MHz", "156.4 MHz",
	"157.2 MHz", "158.0 MHz", "159.4 MHz", "160.2 MHz", "161.0 MHz", "162.4 MHz",
]

var events: Array[Dictionary] = []
var discoveries: Array[String] = []  # Legacy mirror kept for compatibility
var discovery_records: Array[Dictionary] = []  # Authoritative bilingual [{id, text_vi, text_en}]
var reflections: Array[Dictionary] = []
var journey_logs: Array[Dictionary] = []
var _recorded_ids: Dictionary = {}
var _discovery_ids: Dictionary = {}


func reset_for_new_game(profile: Resource) -> void:
	events.clear()
	discoveries.clear()
	discovery_records.clear()
	reflections.clear()
	journey_logs.clear()
	_recorded_ids.clear()
	_discovery_ids.clear()
	if profile != null:
		record_journey_entry(
			"journey_start_day1",
			1,
			"06:30",
			"narrative",
			"%s tỉnh dậy trên Toa sinh hoạt 01 tại Bãi ray ngập nước Krasny. Đầu máy diesel đang chờ kiểm tra để khởi hành." % str(profile.display_name),
			"%s woke aboard Living Car 01 at Krasny Flooded Siding. The diesel locomotive awaits inspection before departure." % str(profile.display_name)
		)
		add_reflection(1, str(profile.personal_quote))


func record_journey_entry(entry_id: String, day: int, clock_str: String, category: String, text_vi: String, text_en: String, meta: Dictionary = {}) -> bool:
	var uid := entry_id
	if uid == "":
		uid = "%s_%d_%s_%d" % [category, day, clock_str, journey_logs.size() + 1]
	if _recorded_ids.has(uid):
		return false
	_recorded_ids[uid] = true
	journey_logs.append({
		"id": uid,
		"day": day,
		"clock": clock_str,
		"category": category,
		"text_vi": _migrate_vi_tokens(text_vi),
		"text_en": text_en,
		"meta": meta.duplicate(true),
	})
	if journey_logs.size() > 250:
		var removed: Dictionary = journey_logs.pop_front()
		_recorded_ids.erase(str(removed.get("id", "")))
	journal_updated.emit()
	return true


func get_localized_journey_logs() -> Array[Dictionary]:
	var is_vi := TranslationServer.get_locale().begins_with("vi")
	var out: Array[Dictionary] = []
	for entry in journey_logs:
		var item := entry.duplicate(true)
		var raw_text := _migrate_vi_tokens(str(entry.get("text_vi", ""))) if is_vi else str(entry.get("text_en", ""))
		var meta: Dictionary = entry.get("meta", {})
		var src := str(meta.get("source", ""))
		if src == "radio":
			# Avoid duplicating prefix if legacy entry already started with localized tag
			var tag := "[%s] " % tr("JSRC_RADIO")
			if not raw_text.begins_with(tag) and not raw_text.begins_with("[Radio] ") and not raw_text.begins_with("[Vô tuyến] "):
				raw_text = tag + raw_text
		item["text"] = raw_text
		out.append(item)
	return out


func record_discovery_localized(disc_id: String, text_vi: String, text_en: String) -> bool:
	if text_vi == "" and text_en == "":
		return false
	var uid := disc_id if disc_id != "" else text_en.to_lower().strip_edges()
	if _discovery_ids.has(uid):
		return false
	_discovery_ids[uid] = true
	discovery_records.append({
		"id": uid,
		"text_vi": text_vi if text_vi != "" else text_en,
		"text_en": text_en if text_en != "" else text_vi,
	})
	if not discoveries.has(text_vi):
		discoveries.append(text_vi)
	journal_updated.emit()
	return true


func record_discovery(text: String) -> void:
	if text == "":
		return
	var migrated := _migrate_legacy_discovery(text)
	record_discovery_localized(str(migrated["id"]), str(migrated["text_vi"]), str(migrated["text_en"]))


func get_localized_discoveries() -> Array[String]:
	var is_vi := TranslationServer.get_locale().begins_with("vi")
	var out: Array[String] = []
	for rec in discovery_records:
		out.append(str(rec.get("text_vi", "")) if is_vi else str(rec.get("text_en", "")))
	return out


func record_event(day: int, clock_str: String, text: String) -> void:
	events.append({
		"day": day,
		"clock": clock_str,
		"text": text,
	})
	if events.size() > 100:
		events.pop_front()
	journal_updated.emit()


func add_reflection(day: int, text: String) -> void:
	reflections.append({"day": day, "text": text})
	if reflections.size() > 100:
		reflections.pop_front()
	journal_updated.emit()


func _migrate_vi_tokens(txt: String) -> String:
	var out := txt
	out = out.replace("[Radio]", "[Vô tuyến]")
	out = out.replace("(Radio)", "(Vô tuyến)")
	out = out.replace("[Decision]", "[Quyết định]")
	out = out.replace("[Arrival]", "[Đến ga]")
	out = out.replace("[Departure]", "[Khởi hành]")
	out = out.replace("[Mechanical]", "[Cơ khí]")
	out = out.replace("[Overnight]", "[Qua đêm]")
	out = out.replace("(partially_successful)", "(Thành công một phần)")
	out = out.replace("(successful)", "(Thành công)")
	out = out.replace("(aborted)", "(Đã rút về sớm)")
	out = out.replace("(failed)", "(Thất bại)")
	return out


func _migrate_legacy_discovery(raw: String) -> Dictionary:
	# Cleanly migrates v0.5.0 hardcoded English discovery notes into bilingual records
	if raw.begins_with("Shortwave eastern rail relay detected (Day "):
		var day_part := raw.replace("Shortwave eastern rail relay detected (Day ", "").replace(").", "").strip_edges()
		var d_int := maxi(1, int(day_part))
		return {
			"id": "shortwave_relay_day_%02d" % d_int,
			"text_vi": "Phát hiện tín hiệu chuyển tiếp vô tuyến đường sắt phía Đông (Ngày %02d)." % d_int,
			"text_en": "Shortwave eastern rail relay detected (Day %02d)." % d_int,
		}
	return {
		"id": raw.to_lower().strip_edges(),
		"text_vi": _migrate_vi_tokens(raw),
		"text_en": raw,
	}


func export_save_data() -> Dictionary:
	return {
		"events": events.duplicate(true),
		"discoveries": discoveries.duplicate(),
		"discovery_records": discovery_records.duplicate(true),
		"reflections": reflections.duplicate(true),
		"journey_logs": journey_logs.duplicate(true),
	}


func import_save_data(data: Dictionary) -> void:
	events.clear()
	discoveries.clear()
	discovery_records.clear()
	reflections.clear()
	journey_logs.clear()
	_recorded_ids.clear()
	_discovery_ids.clear()
	if data.is_empty():
		return
	if typeof(data.get("events")) == TYPE_ARRAY:
		for e in data["events"]:
			if typeof(e) == TYPE_DICTIONARY:
				events.append(e.duplicate(true))
	if typeof(data.get("discovery_records")) == TYPE_ARRAY and not (data["discovery_records"] as Array).is_empty():
		for dr in data["discovery_records"]:
			if typeof(dr) == TYPE_DICTIONARY:
				record_discovery_localized(str(dr.get("id", "")), str(dr.get("text_vi", "")), str(dr.get("text_en", "")))
	elif typeof(data.get("discoveries")) == TYPE_ARRAY:
		for d in data["discoveries"]:
			record_discovery(str(d))
	if typeof(data.get("reflections")) == TYPE_ARRAY:
		for r in data["reflections"]:
			if typeof(r) == TYPE_DICTIONARY:
				reflections.append(r.duplicate(true))
	if typeof(data.get("journey_logs")) == TYPE_ARRAY:
		for jl in data["journey_logs"]:
			if typeof(jl) == TYPE_DICTIONARY:
				var jid := str(jl.get("id", ""))
				if jid != "" and _recorded_ids.has(jid):
					continue
				if jid != "":
					_recorded_ids[jid] = true
				var copy: Dictionary = jl.duplicate(true)
				copy["text_vi"] = _migrate_vi_tokens(str(copy.get("text_vi", "")))
				journey_logs.append(copy)
	journal_updated.emit()
