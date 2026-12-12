class_name InteractableObject
extends StaticBody3D
## Objeto do mundo que expõe tags → InteractionDefs via DataRegistry.

@export var object_id: StringName = &""
@export var display_name: String = "Objeto"
@export var object_tags: PackedStringArray = PackedStringArray()
@export var interaction_offset: Vector3 = Vector3(0.0, 0.0, 0.9)
## Offsets locais para poses (sentar / deitar). Arte pode ajustar depois.
@export var seat_offset: Vector3 = Vector3(0.0, 0.35, 0.0)
@export var sleep_offset: Vector3 = Vector3(0.0, 0.55, 0.0)

var highlight: MeshInstance3D


func _ready() -> void:
	collision_layer = 4 ## interactable
	collision_mask = 0
	add_to_group("interactables")
	set_meta("seat_offset", seat_offset)
	set_meta("sleep_offset", sleep_offset)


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
