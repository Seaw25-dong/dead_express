extends Node

# Autoload Localization Manager for DEAD EXPRESS V0.4.2.
# Registers complete Vietnamese (default) and English Translation resources into Godot's TranslationServer.
# Supports live immediate language switching across all screens and persists locale via SettingsManager.

signal language_changed(locale: String)

const TransData := preload("res://localization/translations_data.gd")

const SUPPORTED_LOCALES := ["vi", "en"]
const DEFAULT_LOCALE := "vi"

var current_locale: String = DEFAULT_LOCALE


func _enter_tree() -> void:
	_register_translations()
	set_language(DEFAULT_LOCALE, false)


func _register_translations() -> void:
	var t_vi := Translation.new()
	t_vi.locale = "vi"
	var t_en := Translation.new()
	t_en.locale = "en"

	for key in TransData.STRINGS.keys():
		var pair: Array = TransData.STRINGS[key]
		if pair.size() >= 2:
			t_vi.add_message(StringName(key), StringName(str(pair[0])))
			t_en.add_message(StringName(key), StringName(str(pair[1])))

	TranslationServer.add_translation(t_vi)
	TranslationServer.add_translation(t_en)


func set_language(locale: String, emit: bool = true) -> void:
	var norm := locale.to_lower().substr(0, 2)
	if not SUPPORTED_LOCALES.has(norm):
		norm = DEFAULT_LOCALE
	current_locale = norm
	TranslationServer.set_locale(current_locale)
	if emit:
		language_changed.emit(current_locale)


func get_language() -> String:
	return current_locale


func is_vietnamese() -> bool:
	return current_locale == "vi"
