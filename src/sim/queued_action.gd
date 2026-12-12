class_name QueuedAction
extends RefCounted
## Instância enfileirada de uma InteractionDef (estado de runtime).

var interaction: InteractionDef
var target: Node3D
var label: String = ""
## Metadados de runtime (ex.: topic_id de conversa).
var payload: Dictionary = {}


func _init(p_interaction: InteractionDef = null, p_target: Node3D = null) -> void:
	interaction = p_interaction
	target = p_target
	if interaction != null:
		label = interaction.display_name


func is_social() -> bool:
	return bool(payload.get("social", false))
