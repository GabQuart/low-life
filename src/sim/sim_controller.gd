class_name SimController
extends Node
## Orquestra personagem: necessidades, fila, movimento, traços e Utility AI.
## Separado da malha/UI. Fila do jogador sempre sobrescreve o autônomo.

const MOVE_SPEED := 3.2
## Distância XZ para parar de andar e para considerar "chegou" (mesmo limiar).
const ARRIVE_DISTANCE := 0.55
## Se não chegar em N segundos reais, teleporta ao ponto e executa (evita fila presa).
const MAX_APPROACH_SECONDS := 5.0

var sim_id: StringName = &"sim_01"
var display_name: String = "Márcio"
var player_controlled: bool = true
var body: CharacterBody3D
var needs: NeedSystem
var queue: ActionQueue
var traits: TraitSet = TraitSet.new()
var brain: UtilityBrain
var world_root: Node3D
## Opcional: diretor social (conversas / amizade).
var social: SocialDirector

var _move_target: Vector3 = Vector3.ZERO
var _has_move_target: bool = false
var _action_timer: float = 0.0
var _executing: bool = false
var _approach_time: float = 0.0
var _decay_paused: bool = false


func setup(p_body: CharacterBody3D, need_defs: Dictionary, profile: CharacterProfile = null) -> void:
	body = p_body
	if profile != null:
		sim_id = profile.sim_id
		display_name = profile.display_name
		player_controlled = profile.player_controlled
		traits.set_from_ids(Array(profile.trait_ids), DataRegistry.trait_defs)
		if body is ChibiCharacter and profile.appearance != null:
			(body as ChibiCharacter).apply_appearance(profile.appearance)
	needs = NeedSystem.new()
	needs.setup(sim_id, need_defs)
	needs.set_decay_multipliers(_build_decay_multipliers())
	needs.need_changed.connect(_on_need_changed)
	queue = ActionQueue.new()
	queue.setup(sim_id)
	queue.queue_changed.connect(_on_queue_changed)
	queue.action_started.connect(_on_action_started)
	queue.action_finished.connect(_on_action_finished)
	queue.action_cancelled.connect(_on_action_cancelled)
	brain = UtilityBrain.new()
	brain.setup(sim_id, hash(String(sim_id)))
	## Autônomo só no NPC por padrão; jogador usa fila manual.
	brain.enabled = not player_controlled
	if not GameClock.time_advanced.is_connected(_on_time_advanced):
		GameClock.time_advanced.connect(_on_time_advanced)


func set_world_root(root: Node3D) -> void:
	world_root = root


func set_social_director(director: SocialDirector) -> void:
	social = director


func apply_profile(profile: CharacterProfile) -> void:
	if profile == null:
		return
	sim_id = profile.sim_id
	display_name = profile.display_name
	player_controlled = profile.player_controlled
	traits.set_from_ids(Array(profile.trait_ids), DataRegistry.trait_defs)
	if needs != null:
		needs.sim_id = sim_id
		needs.set_decay_multipliers(_build_decay_multipliers())
	if queue != null:
		queue.sim_id = sim_id
	if brain != null:
		brain.sim_id = sim_id
		brain.enabled = not player_controlled
	if body is ChibiCharacter and profile.appearance != null:
		(body as ChibiCharacter).apply_appearance(profile.appearance)


func _physics_process(delta: float) -> void:
	if body == null:
		return
	_update_autonomous(delta)
	_update_action(delta)
	_update_movement(delta)


func request_move_to(world_pos: Vector3) -> void:
	_move_target = world_pos
	_move_target.y = body.global_position.y
	_has_move_target = true


func enqueue_interaction(interaction: InteractionDef, target: Node3D) -> void:
	if interaction == null:
		return
	var action := QueuedAction.new(interaction, target)
	queue.enqueue(action)
	EventBus.status_message.emit("%s enfileirou: %s" % [display_name, interaction.display_name])


func cancel_queue_index(index: int) -> void:
	if queue.cancel_at(index):
		if index == 0:
			_executing = false
			_action_timer = 0.0
			_has_move_target = false
			_approach_time = 0.0
			_decay_paused = false
			## Cancela ação elevada (sit/sleep) sem deixar o body flutuando.
			if body and body.has_method("stop_action_anim"):
				body.stop_action_anim()
			_snap_body_to_floor()


func cancel_middle_action() -> void:
	var labels_before := queue.get_labels()
	if queue.cancel_middle():
		EventBus.status_message.emit("Ação do meio cancelada.")
		if labels_before.size() >= 3:
			pass


func get_action_stand_point(action: QueuedAction) -> Vector3:
	if action == null or action.target == null:
		return body.global_position if body else Vector3.ZERO
	if action.is_social() and social != null:
		return social.get_social_stand_point(body, action.target)
	if action.target.has_method("get_interaction_point"):
		return action.target.get_interaction_point()
	return action.target.global_position


func _update_autonomous(delta: float) -> void:
	if brain == null or not brain.enabled:
		return
	## Fila do jogador (ou qualquer enqueue) sobrescreve: brain.tick já checa is_busy.
	var interactables: Array = []
	if world_root != null:
		interactables = world_root.get_tree().get_nodes_in_group("interactables")
	var choice := brain.tick(delta, needs, traits, queue, interactables)
	## Candidato social via Utility (NPCs conversam entre si).
	if social != null and (choice == null or not _is_urgent_need_choice(choice)):
		var social_choice := social.evaluate_ai_social_candidates(self)
		if social_choice != null:
			if choice == null or social_choice.score > choice.score * 0.92:
				choice = social_choice
	if choice == null or choice.interaction == null:
		return
	queue.enqueue(choice.to_queued_action())
	var prefix := "[whim] " if choice.is_whim else "[IA] "
	var msg := "%s%s decidiu: %s (%s)" % [prefix, display_name, choice.interaction.display_name, choice.reason]
	EventBus.status_message.emit(msg)
	EventBus.ai_chose_action.emit(sim_id, choice.interaction.display_name, choice.score, choice.is_whim)
	print(msg)


func _is_urgent_need_choice(choice: ActionCandidate) -> bool:
	if choice == null or choice.interaction == null or needs == null:
		return false
	for need_key in choice.interaction.need_effects.keys():
		var need_id := StringName(str(need_key))
		if float(choice.interaction.need_effects[need_key]) <= 0.0:
			continue
		if needs.is_critical(need_id) or needs.is_low(need_id):
			return true
	return false


func _update_action(delta: float) -> void:
	if _executing:
		_action_timer -= delta
		if _action_timer <= 0.0:
			_finish_current_action()
		return

	if queue.current == null:
		var next := queue.begin_next()
		if next == null:
			return
		_approach_time = 0.0
		_start_move_toward_action(next)
		return

	# Já tem current mas ainda não executing: espera chegar ao ponto de interação.
	var action := queue.current
	if action.target != null:
		var goal := get_action_stand_point(action)
		if not _arrived_at(goal):
			_approach_time += delta
			if not _has_move_target:
				request_move_to(goal)
			if _approach_time >= MAX_APPROACH_SECONDS:
				_snap_to_goal(goal)
				_begin_interaction(action)
			return
	_begin_interaction(action)


func _start_move_toward_action(action: QueuedAction) -> void:
	if action.target != null:
		var stand := get_action_stand_point(action)
		if _arrived_at(stand):
			_begin_interaction(action)
		else:
			_approach_time = 0.0
			request_move_to(stand)
	else:
		_begin_interaction(action)


func _begin_interaction(action: QueuedAction) -> void:
	_has_move_target = false
	_executing = true
	_approach_time = 0.0
	_decay_paused = true
	_action_timer = maxf(action.interaction.duration_seconds, 0.1)
	if body and body.has_method("play_action_anim") and action.interaction != null:
		body.play_action_anim(action.interaction.id, action.target)
	elif body and body.has_method("play_busy"):
		body.play_busy(true)
	if action != null:
		EventBus.interaction_begun.emit(sim_id, action.label)


func _finish_current_action() -> void:
	var action := queue.current
	_executing = false
	_action_timer = 0.0
	_decay_paused = false
	_approach_time = 0.0
	if body and body.has_method("stop_action_anim"):
		body.stop_action_anim()
	elif body and body.has_method("play_busy"):
		body.play_busy(false)
	_snap_body_to_floor()
	## Conversas: efeitos de necessidade vêm do SocialDirector (tópico + outcome).
	if action != null and action.interaction != null and not action.is_social():
		needs.apply_effects(action.interaction.need_effects)
	queue.complete_current()


func _snap_body_to_floor() -> void:
	if body == null:
		return
	var pos := body.global_position
	if absf(pos.y) > 0.001:
		pos.y = 0.0
		body.global_position = pos
	if body.has_method("snap_feet_to_floor"):
		body.call("snap_feet_to_floor", 0.0)


func _body_in_elevated_pose() -> bool:
	## Sit/sleep elevam Y; não forçar chão enquanto a pose/animação de ação está ativa.
	if _executing:
		return true
	if body == null:
		return false
	if bool(body.get("_busy")):
		return true
	var anim = body.get("animator")
	if anim != null and (bool(anim.get("_posed")) or bool(anim.get("_using_skeleton_pose"))):
		return true
	return false


func _update_movement(_delta: float) -> void:
	if body == null:
		return
	## Fora de sit/sleep, Y fica no chão — evita flutuar se a pose não resetou.
	if not _body_in_elevated_pose() and absf(body.global_position.y) > 0.001:
		var grounded := body.global_position
		grounded.y = 0.0
		body.global_position = grounded

	if not _has_move_target:
		body.velocity.x = 0.0
		body.velocity.z = 0.0
		body.move_and_slide()
		if body.has_method("set_moving"):
			body.set_moving(false)
		return

	var pos := body.global_position
	var flat_target := Vector3(_move_target.x, pos.y, _move_target.z)
	var to_target := flat_target - pos
	to_target.y = 0.0
	var distance := to_target.length()
	if distance <= ARRIVE_DISTANCE:
		_has_move_target = false
		body.velocity.x = 0.0
		body.velocity.z = 0.0
		body.move_and_slide()
		if body.has_method("set_moving"):
			body.set_moving(false)
		return

	var direction := to_target.normalized()
	body.velocity.x = direction.x * MOVE_SPEED
	body.velocity.z = direction.z * MOVE_SPEED
	body.velocity.y = 0.0
	## look_at orienta -Z para o alvo; o mesh agora tem o rosto em -Z.
	if direction.length_squared() > 0.0001:
		body.look_at(pos + direction, Vector3.UP)
	body.move_and_slide()
	if body.has_method("set_moving"):
		body.set_moving(true)


func _arrived_at(world_pos: Vector3) -> bool:
	if body == null:
		return true
	var a := Vector2(body.global_position.x, body.global_position.z)
	var b := Vector2(world_pos.x, world_pos.z)
	return a.distance_to(b) <= ARRIVE_DISTANCE


func _snap_to_goal(goal: Vector3) -> void:
	if body == null:
		return
	body.global_position = Vector3(goal.x, body.global_position.y, goal.z)
	body.velocity = Vector3.ZERO
	_has_move_target = false


func _build_decay_multipliers() -> Dictionary:
	var out := {}
	for need_id in DataRegistry.all_need_ids():
		out[String(need_id)] = traits.combined_decay_multiplier(need_id)
	return out


func _on_time_advanced(game_hours: float, _total: float) -> void:
	if needs != null and not _decay_paused:
		needs.tick_decay(game_hours)


func _on_need_changed(need_id: StringName, value: float, max_value: float) -> void:
	EventBus.need_changed.emit(sim_id, need_id, value, max_value)


func _on_queue_changed(labels: PackedStringArray) -> void:
	EventBus.queue_changed.emit(sim_id, labels)


func _on_action_started(action: QueuedAction) -> void:
	EventBus.action_started.emit(sim_id, action.label)


func _on_action_finished(action: QueuedAction) -> void:
	EventBus.action_finished.emit(sim_id, action.label)


func _on_action_cancelled(action: QueuedAction, index: int) -> void:
	EventBus.action_cancelled.emit(sim_id, action.label, index)
