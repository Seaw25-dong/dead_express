class_name ItemIconDB
extends RefCounted

# V0.8.7 Centralized Illustrated Monochrome Item Icon Database.
# Maps all 28 sliced 128x128 transparent monochrome PNG icons (`res://assets/icons/items/*.png`)
# to every item ID across Inventory, Kitchen, Workbench, Medical Cabinet, City Map Loadout,
# Scavenge Loot Transfer, and Trading panels.

const ICON_DIR := "res://assets/icons/items"
const STATION_ICON_DIR := "res://assets/icons/stations"

const ALL_6_STATION_ICON_NAMES: Array[String] = [
	"station_bed",
	"station_workbench",
	"station_garden",
	"station_water_filter",
	"station_rain_collector",
	"station_stove",
]

const STATION_TO_ICON_NAME: Dictionary = {
	"station_bed": "station_bed",
	"bed_extra": "station_bed",
	"bed": "station_bed",
	"dd_sleeping": "station_bed",
	"station_workbench": "station_workbench",
	"workbench_tier2": "station_workbench",
	"dd_workbench": "station_workbench",
	"station_garden": "station_garden",
	"vegetable_garden": "station_garden",
	"vegetable_planter": "station_garden",
	"station_water_filter": "station_water_filter",
	"water_filter": "station_water_filter",
	"water_purifier": "station_water_filter",
	"station_rain_collector": "station_rain_collector",
	"rain_collector": "station_rain_collector",
	"rainwater_collector": "station_rain_collector",
	"station_stove": "station_stove",
	"improved_stove": "station_stove",
	"dd_kitchen": "station_stove",
}

const ALL_28_ICON_NAMES: Array[String] = [
	# 4x4 Consumables Sheet (1..16)
	"raw_food",
	"cooked_meal",
	"canned_food",
	"clean_water",
	"rainwater",
	"firewood_fuel",
	"raw_materials",
	"mechanical_parts",
	"bandage",
	"antibiotics",
	"first_aid_kit",
	"antiseptic_alcohol",
	"painkillers",
	"herbal_tea",
	"diesel_can",
	"empty_jug",
	# 4x3 Gear Sheet (1..12)
	"crowbar",
	"railway_wrench",
	"flashlight",
	"tool_kit",
	"lockpick_set",
	"field_backpack",
	"pocket_watch",
	"tactical_vest",
	"electronics",
	"radio_parts",
	"ammo_9mm",
	"batteries_matches",
]

const ALL_8_WEAPON_ICON_NAMES: Array[String] = [
	"fire_axe",
	"kitchen_knife",
	"combat_knife",
	"machete",
	"pistol_9mm",
	"hunting_rifle",
	"ammo_rifle",
	"gunpowder_casings",
]

const ITEM_TO_ICON_NAME: Dictionary = {
	# Canonical 28 keys
	"raw_food": "raw_food",
	"cooked_meal": "cooked_meal",
	"canned_food": "canned_food",
	"clean_water": "clean_water",
	"rainwater": "rainwater",
	"firewood_fuel": "firewood_fuel",
	"raw_materials": "raw_materials",
	"mechanical_parts": "mechanical_parts",
	"bandage": "bandage",
	"antibiotics": "antibiotics",
	"first_aid_kit": "first_aid_kit",
	"antiseptic_alcohol": "antiseptic_alcohol",
	"painkillers": "painkillers",
	"herbal_tea": "herbal_tea",
	"diesel_can": "diesel_can",
	"empty_jug": "empty_jug",
	"crowbar": "crowbar",
	"railway_wrench": "railway_wrench",
	"flashlight": "flashlight",
	"tool_kit": "tool_kit",
	"lockpick_set": "lockpick_set",
	"field_backpack": "field_backpack",
	"pocket_watch": "pocket_watch",
	"tactical_vest": "tactical_vest",
	"electronics": "electronics",
	"radio_parts": "radio_parts",
	"ammo_9mm": "ammo_9mm",
	"batteries_matches": "batteries_matches",
	# V0.9.0 4x2 Weapon & Ammo Sheet (1..8)
	"fire_axe": "fire_axe",
	"kitchen_knife": "kitchen_knife",
	"combat_knife": "combat_knife",
	"machete": "machete",
	"pistol_9mm": "pistol_9mm",
	"hunting_rifle": "hunting_rifle",
	"ammo_rifle": "ammo_rifle",
	"gunpowder_casings": "gunpowder_casings",

	# Game ItemDB IDs -> 28 monochrome illustrated icons
	"raw_ingredients": "raw_food",
	"nutritious_soup": "cooked_meal",
	"dried_meat": "raw_food",
	"canned_ration": "canned_food",
	"clean_water_bottle": "clean_water",
	"rainwater_canister": "rainwater",
	"scrap_materials": "raw_materials",
	"construction_materials": "raw_materials",
	"seeds": "herbal_tea",
	"field_medkit": "first_aid_kit",
	"surgical_alcohol": "antiseptic_alcohol",
	"diesel_jerrycan": "diesel_can",
	"empty_jerrycan": "empty_jug",
	"police_baton": "crowbar",
	"mechanical_tools": "tool_kit",
	"lockpick": "lockpick_set",
	"backpack": "field_backpack",
	"family_watch": "pocket_watch",
	"personal_keepsakes": "pocket_watch",
	"evacuation_notebook": "pocket_watch",
	"warm_coat": "tactical_vest",
	"electrical_components": "electronics",
	"settlement_tech": "electronics",
	"pistol_ammo": "ammo_9mm",
	"flashlight_battery": "batteries_matches",
}

static var _cache: Dictionary = {}


static func get_icon_path(item_id: String) -> String:
	var key := str(ITEM_TO_ICON_NAME.get(item_id, item_id))
	var candidate := "%s/%s.png" % [ICON_DIR, key]
	if ResourceLoader.exists(candidate) or FileAccess.file_exists(candidate):
		return candidate
	return "%s/raw_materials.png" % ICON_DIR


static func get_icon(item_id: String) -> Texture2D:
	var path := get_icon_path(item_id)
	if _cache.has(path):
		return _cache[path] as Texture2D
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	if tex == null and FileAccess.file_exists(path):
		var img := Image.load_from_file(ProjectSettings.globalize_path(path))
		if img != null and not img.is_empty():
			tex = ImageTexture.create_from_image(img)
	if tex != null:
		_cache[path] = tex
	return tex


static func has_icon(item_id: String) -> bool:
	return get_icon(item_id) != null


static func make_icon_rect(item_id: String, size_px: float = 48.0) -> TextureRect:
	var tr_node := TextureRect.new()
	tr_node.custom_minimum_size = Vector2(size_px, size_px)
	tr_node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr_node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr_node.texture = get_icon(item_id)
	return tr_node


static func get_station_icon_path(station_key: String) -> String:
	var key := str(STATION_TO_ICON_NAME.get(station_key, station_key))
	var candidate := "%s/%s.png" % [STATION_ICON_DIR, key]
	if ResourceLoader.exists(candidate) or FileAccess.file_exists(candidate):
		return candidate
	return "%s/station_workbench.png" % STATION_ICON_DIR


static func get_texture_from_res(path: String) -> Texture2D:
	if _cache.has(path):
		return _cache[path] as Texture2D
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	if tex == null and FileAccess.file_exists(path):
		var img := Image.load_from_file(ProjectSettings.globalize_path(path))
		if img != null and not img.is_empty():
			tex = ImageTexture.create_from_image(img)
	if tex != null:
		_cache[path] = tex
	return tex


static func get_station_icon(station_key: String) -> Texture2D:
	return get_texture_from_res(get_station_icon_path(station_key))


static func has_station_icon(station_key: String) -> bool:
	var key := str(STATION_TO_ICON_NAME.get(station_key, station_key))
	var candidate := "%s/%s.png" % [STATION_ICON_DIR, key]
	if not (ResourceLoader.exists(candidate) or FileAccess.file_exists(candidate)):
		return false
	return get_texture_from_res(candidate) != null


static func make_station_icon_rect(station_key: String, size_px: float = 64.0) -> TextureRect:
	var tr_node := TextureRect.new()
	tr_node.custom_minimum_size = Vector2(size_px, size_px)
	tr_node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr_node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr_node.texture = get_station_icon(station_key)
	return tr_node
