class_name InteractableObject
extends StaticBody3D
## Objeto do mundo que expõe tags → InteractionDefs via DataRegistry.

@export var object_id: StringName = &""
@export var display_name: String = "Objeto"
@export var object_tags: PackedStringArray = PackedStringArray()
@export var interaction_offset: Vector3 = Vector3(0.0, 0.0, 0.9)
## Offsets locais para poses (sentar / deitar). Preferir data/world/prop_poses.json.
@export var seat_offset: Vector3 = Vector3(0.0, 0.48, -0.12)
@export var sleep_offset: Vector3 = Vector3(0.0, 0.52, 0.05)
@export var seat_facing: Vector3 = Vector3(0.0, 0.0, -1.0)
@export var sleep_along: Vector3 = Vector3(1.0, 0.0, 0.0)
@export var sit_visual_offset: Vector3 = Vector3(0.0, -0.04, 0.02)
@export var lie_visual_offset: Vector3 = Vector3(0.0, 0.12, 0.0)
@export var lie_pitch_degrees: float = -86.0
@export var stand_facing: Vector3 = Vector3(0.0, 0.0, 1.0)

var highlight: MeshInstance3D


func _ready() -> void:
	collision_layer = 4 ## interactable
	collision_mask = 0
	add_to_group("interactables")
	_sync_pose_meta()


func apply_pose_config(cfg: Dictionary) -> void:
	if cfg.is_empty():
		_sync_pose_meta()
		return
	if cfg.has("seat_offset"):
		seat_offset = _vec3(cfg["seat_offset"], seat_offset)
	if cfg.has("sleep_offset"):
		sleep_offset = _vec3(cfg["sleep_offset"], sleep_offset)
	if cfg.has("seat_facing"):
		seat_facing = _vec3(cfg["seat_facing"], seat_facing)
	if cfg.has("sleep_along"):
		sleep_along = _vec3(cfg["sleep_along"], sleep_along)
	if cfg.has("sit_visual_offset"):
		sit_visual_offset = _vec3(cfg["sit_visual_offset"], sit_visual_offset)
	if cfg.has("lie_visual_offset"):
		lie_visual_offset = _vec3(cfg["lie_visual_offset"], lie_visual_offset)
	if cfg.has("lie_pitch_degrees"):
		lie_pitch_degrees = float(cfg["lie_pitch_degrees"])
	if cfg.has("stand_facing"):
		stand_facing = _vec3(cfg["stand_facing"], stand_facing)
	if cfg.has("interaction_offset"):
		interaction_offset = _vec3(cfg["interaction_offset"], interaction_offset)
	if cfg.has("use_offset"):
		## Alias legado / stand_use.
		interaction_offset = _vec3(cfg["use_offset"], interaction_offset)
	_sync_pose_meta()


func _sync_pose_meta() -> void:
	set_meta("seat_offset", seat_offset)
	set_meta("sleep_offset", sleep_offset)
	set_meta("seat_facing", seat_facing)
	set_meta("sleep_along", sleep_along)
	set_meta("sit_visual_offset", sit_visual_offset)
	set_meta("lie_visual_offset", lie_visual_offset)
	set_meta("lie_pitch_degrees", lie_pitch_degrees)
	set_meta("stand_facing", stand_facing)


static func _vec3(value: Variant, fallback: Vector3) -> Vector3:
	if value is Vector3:
		return value
	if value is Array and (value as Array).size() >= 3:
		var arr: Array = value
		return Vector3(float(arr[0]), float(arr[1]), float(arr[2]))
	return fallback


func get_interaction_point() -> Vector3:
	return global_transform * interaction_offset


func get_available_interactions() -> Array[InteractionDef]:
	return DataRegistry.find_interactions_for_tags(object_tags)


func get_primary_interaction() -> InteractionDef:
	var list := get_available_interactions()
	if list.is_empty():
		return null
	return list[0]


func set_highlighted(enabled: bool) -> void:
	if highlight == null:
		return
	highlight.visible = enabled
