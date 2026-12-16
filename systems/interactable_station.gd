extends Node3D

# Independent interaction point inside a Dead Express railway carriage (V0.4.2).
# Provides reusable physical Interaction Anchors aligned to actual visible GLB geometry:
# ApproachPoint, ActionPoint, FacingDirection, SitPoint, SleepPoint, HandTarget, FootTarget, ExitPoint.

@export var station_id: String = ""
@export var display_name: String = ""
@export var short_label: String = ""
@export var icon_name: String = "storage"
@export var car_id: String = "living_double_decker"
@export var region_id: String = "dd_lower"
@export var floor_index: int = 0
@export var category: String = ""
@export var description: String = ""
@export var actions: PackedStringArray = PackedStringArray()
@export var hitbox_size: Vector3 = Vector3(1.1, 1.3, 1.2)

var area: Area3D
var marker_offset: Vector3 = Vector3(0.0, 0.55, 0.55)

# Reusable physical interaction anchors (in train_pivot local space)
var approach_point: Vector3 = Vector3.ZERO
var action_point: Vector3 = Vector3.ZERO
var facing_yaw: float = PI * 0.88
var sit_point: Vector3 = Vector3.ZERO
var sleep_point: Vector3 = Vector3.ZERO
var hand_target: Vector3 = Vector3.ZERO
var foot_target: Vector3 = Vector3.ZERO
var exit_point: Vector3 = Vector3.ZERO
var has_sit_anchor: bool = false
var has_sleep_anchor: bool = false


func setup(config: Dictionary) -> void:
	station_id = str(config.get("id", "station"))
	display_name = str(config.get("name", "Station"))
	short_label = str(config.get("short_label", display_name))
	icon_name = str(config.get("icon", "storage"))
	car_id = str(config.get("car_id", "living_double_decker"))
	region_id = str(config.get("region_id", "dd_lower"))
	floor_index = int(config.get("floor", 0))
	category = str(config.get("category", "utility"))
	description = str(config.get("description", ""))
	actions = PackedStringArray(config.get("actions", []))
	hitbox_size = config.get("hitbox_size", Vector3(1.1, 1.3, 1.2))
	marker_offset = config.get("marker_offset", Vector3(0.0, 0.55, 0.55))
	position = config.get("position", Vector3.ZERO)
	name = "Station_%s" % station_id

	# Initialize reusable physical anchors (can be explicitly overridden in config)
	var default_approach: Vector3 = config.get("approach_point", Vector3(position.x, position.y - 0.55, 1.15))
	approach_point = default_approach
	action_point = config.get("action_point", default_approach)
	facing_yaw = float(config.get("facing_yaw", PI * 0.88))
	exit_point = config.get("exit_point", default_approach)
	hand_target = config.get("hand_target", position)
	foot_target = config.get("foot_target", Vector3(action_point.x, action_point.y, action_point.z))

	if config.has("sit_point"):
		sit_point = config["sit_point"]
		has_sit_anchor = true
	if config.has("sleep_point"):
		sleep_point = config["sleep_point"]
		has_sleep_anchor = true

	area = Area3D.new()
	area.name = "Hitbox"
	area.input_ray_pickable = true
	area.collision_layer = 2
	area.collision_mask = 0
	area.set_meta("station_node", self)
	add_child(area)

	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = hitbox_size
	shape.shape = box
	area.add_child(shape)


func get_anchors() -> Dictionary:
	return {
		"ApproachPoint": approach_point,
		"ActionPoint": action_point,
		"FacingDirection": facing_yaw,
		"SitPoint": sit_point,
		"SleepPoint": sleep_point,
		"HandTarget": hand_target,
		"FootTarget": foot_target,
		"ExitPoint": exit_point,
		"has_sit_anchor": has_sit_anchor,
		"has_sleep_anchor": has_sleep_anchor,
	}


func get_icon_path() -> String:
	return "res://assets/icons/interactions/icon_%s.png" % icon_name


func get_marker_world_pos() -> Vector3:
	return global_position + marker_offset
