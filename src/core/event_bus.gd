extends Node
## Barramento de sinais para UI e sistemas reagirem sem acoplamento forte.

signal need_changed(sim_id: StringName, need_id: StringName, value: float, max_value: float)
signal action_queued(sim_id: StringName, action_label: String, queue_size: int)
signal action_started(sim_id: StringName, action_label: String)
## Disparado quando o Sim chega e começa a executar (após approach).
signal interaction_begun(sim_id: StringName, action_label: String)
signal action_finished(sim_id: StringName, action_label: String)
signal action_cancelled(sim_id: StringName, action_label: String, index: int)
signal queue_changed(sim_id: StringName, labels: PackedStringArray)
signal status_message(text: String)
signal character_created(profile: CharacterProfile)
signal ai_chose_action(sim_id: StringName, action_label: String, score: float, is_whim: bool)
signal conversation_requested(actor_id: StringName, partner_id: StringName, topic_id: StringName)
signal conversation_started(actor_id: StringName, partner_id: StringName, topic_id: StringName)
signal conversation_finished(actor_id: StringName, partner_id: StringName, topic_id: StringName, outcome: StringName)
signal friendship_changed(a_id: StringName, b_id: StringName, old_value: float, new_value: float)
signal friendship_level_changed(a_id: StringName, b_id: StringName, old_level: StringName, new_level: StringName, value: float)
