class_name ActionCandidate
extends RefCounted
## Candidato avaliado pelo UtilityBrain (score + ação + alvo).

var interaction: InteractionDef
var target: Node3D
var score: float = 0.0
var reason: String = ""
var is_whim: bool = false
## Metadados opcionais (ex.: conversa social).
var payload: Dictionary = {}


func _init(
	p_interaction: InteractionDef = null,
	p_target: Node3D = null,
	p_score: float = 0.0,
	p_reason: String = "",
	p_whim: bool = false
) -> void:
	interaction = p_interaction
	target = p_target
	score = p_score
	reason = p_reason
	is_whim = p_whim


func to_queued_action() -> QueuedAction:
	var action := QueuedAction.new(interaction, target)
	action.payload = payload.duplicate(true)
	if payload.has("topic_id") and interaction != null:
		action.label = interaction.display_name
	return action
