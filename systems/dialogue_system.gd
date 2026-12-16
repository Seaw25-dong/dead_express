extends Node

# Offline contextual dialogue & thought manager for DEAD EXPRESS V0.4.0.
# Supports character-specific lines, cooldowns, priorities, one-time triggers,
# bottom dialogue panel, speech bubble above survivor, and history log.

signal dialogue_displayed(entry: Dictionary)

const DialogueData := preload("res://data/dialogue_data.gd")

var character_id: String = "tomasz_kowalski"
var character_name: String = "Tomasz Kowalski"
var portrait_path: String = ""

var history: Array[Dictionary] = []
var one_time_triggered: Dictionary = {}  # event_key -> true
var _cooldowns: Dictionary = {}          # event_key -> next_allowed_msec
var _last_global_msec: int = 0
var _last_priority: int = 0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()


func configure_character(profile: Resource) -> void:
	if profile == null:
		return
	character_id = str(profile.id)
	character_name = str(profile.display_name)
	portrait_path = str(profile.portrait_path)


func trigger_event(event_key: String, priority: int = 1, cooldown_sec: float = 45.0, one_time: bool = false, day: int = 1, clock_str: String = "06:30 AM") -> bool:
	if one_time and one_time_triggered.has(event_key):
		return false
	var now := Time.get_ticks_msec()
	if _cooldowns.has(event_key) and now < int(_cooldowns[event_key]):
		return false
	# Respect priority spacing so lower-priority ambient thoughts never spam over story beats
	if now - _last_global_msec < 5500 and priority <= _last_priority:
		return false

	var pool: Array = DialogueData.get_pool(character_id, event_key)
	if pool.is_empty():
		return false

	var text: String = str(pool[_rng.randi_range(0, pool.size() - 1)])
	if one_time:
		one_time_triggered[event_key] = true
	_cooldowns[event_key] = now + int(cooldown_sec * 1000.0)
	_last_global_msec = now
	_last_priority = priority

	var entry := {
		"character_id": character_id,
		"speaker": character_name,
		"portrait_path": portrait_path,
		"text": text,
		"event_key": event_key,
		"day": day,
		"clock": clock_str,
		"priority": priority,
	}
	history.append(entry)
	if history.size() > 60:
		history.pop_front()
	dialogue_displayed.emit(entry)
	return true


func export_save_data() -> Dictionary:
	return {
		"history": history.duplicate(true),
		"one_time_triggered": one_time_triggered.duplicate(true),
	}


func import_save_data(data: Dictionary) -> void:
	if data.is_empty():
		return
	history.clear()
	if typeof(data.get("history")) == TYPE_ARRAY:
		for h in data["history"]:
			if typeof(h) == TYPE_DICTIONARY:
				history.append(h)
	if typeof(data.get("one_time_triggered")) == TYPE_DICTIONARY:
		one_time_triggered = data["one_time_triggered"].duplicate(true)
