extends Node
## Barramento de sinais para UI e sistemas reagirem sem acoplamento forte.

signal need_changed(sim_id: StringName, need_id: StringName, value: float, max_value: float)
signal action_queued(sim_id: StringName, action_label: String, queue_size: int)
signal action_started(sim_id: StringName, action_label: String)
signal action_finished(sim_id: StringName, action_label: String)
signal action_cancelled(sim_id: StringName, action_label: String, index: int)
signal queue_changed(sim_id: StringName, labels: PackedStringArray)
signal status_message(text: String)
signal character_created(profile: CharacterProfile)
signal ai_chose_action(sim_id: StringName, action_label: String, score: float, is_whim: bool)
