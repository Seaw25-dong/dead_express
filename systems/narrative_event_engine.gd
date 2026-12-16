extends Node

# Reusable Persistent Narrative & Radio Decision Event Engine for DEAD EXPRESS V0.5.0.
# Supports 18+ localized events across travel, station stops, and scavenging, with
# skill/item requirements, personality notes, weighted skill-modified outcomes,
# follow-up chains, deterministic saved RNG, and strict single-resolution protection.

signal event_triggered(event_payload: Dictionary)
signal event_resolved(resolution: Dictionary)

const EventsData := preload("res://data/narrative_events_data.gd")

var rng: RandomNumberGenerator
var rng_seed: int = 505050

var pending_event: Dictionary = {}       # Empty when no decision awaits player
var one_time_done: Dictionary = {}       # event_id -> bool
var queued_followups: Array[String] = [] # Follow-up event IDs ready to trigger
var event_history: Array[Dictionary] = []
var _last_event_ids: Array[String] = []  # Cooldown window to avoid immediate repeats


func _ready() -> void:
	rng = RandomNumberGenerator.new()
	reset_for_new_game(505050)


func reset_for_new_game(seed_val: int = 505050) -> void:
	if rng == null:
		rng = RandomNumberGenerator.new()
	rng_seed = seed_val
	rng.seed = rng_seed
	pending_event.clear()
	one_time_done.clear()
	queued_followups.clear()
	event_history.clear()
	_last_event_ids.clear()


func has_pending_event() -> bool:
	return not pending_event.is_empty() and not bool(pending_event.get("resolved", false))


func get_total_defined_events() -> int:
	return EventsData.EVENTS.size()


func try_trigger_event(context: String, location_type: String = "", location_event_pool: Array = [], forced_id: String = "") -> Dictionary:
	if has_pending_event():
		return pending_event

	var chosen: Dictionary = {}
	if forced_id != "":
		chosen = EventsData.get_event_by_id(forced_id)
	else:
		# Check queued follow-up events first
		for i in range(queued_followups.size()):
			var fid: String = queued_followups[i]
			var fev: Dictionary = EventsData.get_event_by_id(fid)
			if not fev.is_empty() and str(fev.get("context", "")) == context and not bool(one_time_done.get(fid, false)):
				chosen = fev
				queued_followups.remove_at(i)
				break

		if chosen.is_empty():
			var candidates: Array[Dictionary] = []
			for ev in EventsData.EVENTS:
				var eid := str(ev["id"])
				if bool(ev.get("followup_only", false)):
					continue
				if str(ev.get("context", "")) != context:
					continue
				if bool(ev.get("one_time", false)) and bool(one_time_done.get(eid, false)):
					continue
				if _last_event_ids.has(eid):
					continue
				var req_types: Array = ev.get("location_types", [])
				if not req_types.is_empty() and location_type != "" and not req_types.has(location_type):
					continue
				candidates.append(ev)

			# Prefer location-associated events when available
			var preferred: Array[Dictionary] = []
			for c in candidates:
				if location_event_pool.has(str(c["id"])):
					preferred.append(c)
			var pool := preferred if not preferred.is_empty() else candidates
			if pool.is_empty():
				# Relax recent-repeat filter if all repeatable events were seen recently
				for ev in EventsData.EVENTS:
					if bool(ev.get("followup_only", false)) or str(ev.get("context", "")) != context:
						continue
					if bool(ev.get("one_time", false)) and bool(one_time_done.get(str(ev["id"]), false)):
						continue
					pool.append(ev)
			if not pool.is_empty():
				var idx := rng.randi_range(0, pool.size() - 1)
				chosen = pool[idx]

	if chosen.is_empty():
		return {}

	pending_event = {
		"event_id": str(chosen["id"]),
		"context": context,
		"location_type": location_type,
		"resolved": false,
		"instance_uid": "%s_%d" % [str(chosen["id"]), event_history.size() + 1],
	}
	event_triggered.emit(get_localized_pending_event())
	return pending_event


func get_localized_pending_event(survivor_profile: Resource = null, inv: Node = null, loco: Node = null, reserved_gear: Dictionary = {}) -> Dictionary:
	if not has_pending_event():
		return {}
	var ev := EventsData.get_event_by_id(str(pending_event["event_id"]))
	if ev.is_empty():
		return {}
	var is_vi := TranslationServer.get_locale().begins_with("vi")
	var surv_note := ""
	if survivor_profile != null:
		var is_tom := str(survivor_profile.id) == "tomasz_kowalski"
		if is_tom:
			surv_note = str(ev.get("tomasz_note_vi" if is_vi else "tomasz_note_en", ""))
		else:
			surv_note = str(ev.get("elena_note_vi" if is_vi else "elena_note_en", ""))

	var choices_out: Array[Dictionary] = []
	for ch in ev.get("choices", []):
		var avail := _check_choice_available(ch, inv, loco, reserved_gear)
		choices_out.append({
			"id": str(ch["id"]),
			"label": str(ch.get("label_vi" if is_vi else "label_en", ch["id"])),
			"available": bool(avail["ok"]),
			"reason": str(avail["reason"]),
			"skill_key": str(ch.get("skill_key", "")),
			"req_item": str(ch.get("req_item", "")),
			"cost_fuel": float(ch.get("cost_fuel", 0.0)),
		})

	return {
		"event_id": str(ev["id"]),
		"instance_uid": str(pending_event.get("instance_uid", "")),
		"context": str(pending_event.get("context", "")),
		"freq": str(ev.get("freq", "148.4 MHz")),
		"title": str(ev.get("title_vi" if is_vi else "title_en", ev["id"])),
		"body": str(ev.get("body_vi" if is_vi else "body_en", "")),
		"survivor_note": surv_note,
		"choices": choices_out,
	}


func _check_choice_available(ch: Dictionary, inv: Node, loco: Node, reserved_gear: Dictionary) -> Dictionary:
	var req_item := str(ch.get("req_item", ""))
	if req_item != "":
		var have := int(reserved_gear.get(req_item, 0))
		if inv != null:
			have += int(inv.get_total_qty(req_item))
		if have < 1:
			return {"ok": false, "reason": tr("EVENT_ERR_MISSING_ITEM")}
	var cost_items: Dictionary = ch.get("cost_items", {})
	if not cost_items.is_empty():
		if inv == null:
			return {"ok": false, "reason": tr("EVENT_ERR_MISSING_ITEM")}
		for cid in cost_items.keys():
			if int(inv.get_total_qty(str(cid))) < int(cost_items[cid]):
				return {"ok": false, "reason": tr("EVENT_ERR_MISSING_ITEM")}
	var cost_fuel := float(ch.get("cost_fuel", 0.0))
	if cost_fuel > 0.0 and loco != null and float(loco.fuel_liters) < cost_fuel:
		return {"ok": false, "reason": tr("EVENT_ERR_LOW_FUEL")}
	return {"ok": true, "reason": ""}


func resolve_choice(choice_id: String, survivor_profile: Resource, inv: Node, loco: Node, reserved_gear: Dictionary = {}) -> Dictionary:
	if not has_pending_event():
		return {"ok": false, "reason": "no_pending_event"}
	var eid := str(pending_event["event_id"])
	var ev := EventsData.get_event_by_id(eid)
	if ev.is_empty():
		pending_event.clear()
		return {"ok": false, "reason": "unknown_event"}

	var chosen_choice: Dictionary = {}
	for ch in ev.get("choices", []):
		if str(ch["id"]) == choice_id:
			chosen_choice = ch
			break
	if chosen_choice.is_empty():
		return {"ok": false, "reason": "invalid_choice"}

	var avail := _check_choice_available(chosen_choice, inv, loco, reserved_gear)
	if not bool(avail["ok"]):
		return {"ok": false, "reason": str(avail["reason"])}

	# Mark resolved immediately to guarantee single application!
	var inst_uid := str(pending_event.get("instance_uid", eid))
	var ctx := str(pending_event.get("context", ""))
	pending_event["resolved"] = true
	pending_event.clear()

	if bool(ev.get("one_time", false)):
		one_time_done[eid] = true
	_last_event_ids.append(eid)
	if _last_event_ids.size() > 5:
		_last_event_ids.pop_front()

	# Deduct item costs from train/personal inventory
	var cost_items: Dictionary = chosen_choice.get("cost_items", {})
	if inv != null:
		for cid in cost_items.keys():
			inv.consume_any(str(cid), int(cost_items[cid]))

	# Compute skill-modified weighted outcome roll
	var skill_val := 50.0
	var skill_key := str(chosen_choice.get("skill_key", ""))
	if survivor_profile != null and skill_key != "":
		var sk_dict: Dictionary = survivor_profile.get_skills_dict()
		skill_val = float(sk_dict.get(skill_key, 50))
	var bonus_item := str(chosen_choice.get("bonus_item", ""))
	var has_bonus_item := false
	if bonus_item != "":
		if int(reserved_gear.get(bonus_item, 0)) > 0:
			has_bonus_item = true
		elif inv != null and int(inv.get_total_qty(bonus_item)) > 0:
			has_bonus_item = true

	var skill_norm := (skill_val - 50.0) / 50.0  # -1..+1
	if has_bonus_item:
		skill_norm = minf(1.25, skill_norm + 0.35)

	var outcomes: Array = chosen_choice.get("outcomes", [])
	var weights: Array[float] = []
	var total_w := 0.0
	for out in outcomes:
		var base_w := float(out.get("weight", 50.0))
		var sc := float(out.get("skill_scale", 0.0))
		var w := maxf(5.0, base_w * (1.0 + sc * skill_norm))
		weights.append(w)
		total_w += w

	var roll := rng.randf_range(0.0, maxf(0.01, total_w))
	var picked: Dictionary = outcomes[0] if not outcomes.is_empty() else {}
	var acc := 0.0
	for i in range(outcomes.size()):
		acc += weights[i]
		if roll <= acc:
			picked = outcomes[i]
			break

	if picked.has("queue_followup"):
		var fup := str(picked["queue_followup"])
		if not queued_followups.has(fup) and not bool(one_time_done.get(fup, false)):
			queued_followups.append(fup)

	var is_vi := TranslationServer.get_locale().begins_with("vi")
	var title_vi := str(ev.get("title_vi", eid))
	var title_en := str(ev.get("title_en", eid))
	var ch_vi := str(chosen_choice.get("label_vi", choice_id))
	var ch_en := str(chosen_choice.get("label_en", choice_id))
	var res_vi := str(picked.get("result_vi", ""))
	var res_en := str(picked.get("result_en", ""))
	var disc_vi := str(picked.get("discovery_vi", ""))
	var disc_en := str(picked.get("discovery_en", ""))
	var resolution := {
		"ok": true,
		"event_id": eid,
		"instance_uid": inst_uid,
		"context": ctx,
		"choice_id": choice_id,
		"title": title_vi if is_vi else title_en,
		"title_vi": title_vi,
		"title_en": title_en,
		"choice_label": ch_vi if is_vi else ch_en,
		"choice_label_vi": ch_vi,
		"choice_label_en": ch_en,
		"result_text": res_vi if is_vi else res_en,
		"result_text_vi": res_vi,
		"result_text_en": res_en,
		"discovery_text": disc_vi if is_vi else disc_en,
		"discovery_vi": disc_vi,
		"discovery_en": disc_en,
		"loot": (picked.get("loot", {}) as Dictionary).duplicate(true),
		"health": float(picked.get("health", 0.0)),
		"energy": float(picked.get("energy", 0.0)),
		"morale": float(picked.get("morale", 0.0)),
		"infection": float(picked.get("infection", 0.0)),
		"temp_boost": float(picked.get("temp_boost", 0.0)),
		"fuel_delta": float(picked.get("fuel_delta", 0.0)),
		"engine_delta": float(picked.get("engine_delta", 0.0)),
		"elec_delta": float(picked.get("elec_delta", 0.0)),
		"emergency_stop": bool(picked.get("emergency_stop", false)),
		"set_speed_tier": str(picked.get("set_speed_tier", "")),
		"headlights_off": bool(picked.get("headlights_off", false)),
		"discover_locations": (picked.get("discover_locations", []) as Array).duplicate(),
		"unblock_edge": (picked.get("unblock_edge", []) as Array).duplicate(),
		"abort_expedition": bool(picked.get("abort_expedition", false)),
		"moral_kindness": float(picked.get("moral_kindness", 0.0)),
		"recruit_survivor": picked.get("recruit_survivor", false),
		"recruit_stats": (picked.get("recruit_stats", {}) as Dictionary).duplicate(true),
		"threat_delta": float(picked.get("threat_delta", 0.0)),
	}

	event_history.append({
		"event_id": eid,
		"instance_uid": inst_uid,
		"choice_id": choice_id,
		"context": ctx,
	})
	if event_history.size() > 100:
		event_history.pop_front()

	event_resolved.emit(resolution)
	return resolution


func export_save_data() -> Dictionary:
	return {
		"rng_seed": rng_seed,
		"rng_state": rng.state if rng != null else 0,
		"pending_event": pending_event.duplicate(true),
		"one_time_done": one_time_done.duplicate(true),
		"queued_followups": queued_followups.duplicate(),
		"event_history": event_history.duplicate(true),
		"last_event_ids": _last_event_ids.duplicate(),
	}


func import_save_data(data: Dictionary) -> void:
	reset_for_new_game(int(data.get("rng_seed", 505050)))
	if data.is_empty():
		return
	if data.has("rng_state") and rng != null:
		rng.state = int(data["rng_state"])
	if typeof(data.get("pending_event")) == TYPE_DICTIONARY:
		pending_event = (data["pending_event"] as Dictionary).duplicate(true)
	if typeof(data.get("one_time_done")) == TYPE_DICTIONARY:
		one_time_done = (data["one_time_done"] as Dictionary).duplicate(true)
	if typeof(data.get("queued_followups")) == TYPE_ARRAY:
		queued_followups.clear()
		for q in data["queued_followups"]:
			queued_followups.append(str(q))
	if typeof(data.get("event_history")) == TYPE_ARRAY:
		event_history.clear()
		for h in data["event_history"]:
			if typeof(h) == TYPE_DICTIONARY:
				event_history.append(h.duplicate(true))
	if typeof(data.get("last_event_ids")) == TYPE_ARRAY:
		_last_event_ids.clear()
		for l in data["last_event_ids"]:
			_last_event_ids.append(str(l))
