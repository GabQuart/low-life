class_name SimController
extends Node
## Orquestra personagem: necessidades, fila, movimento e execução de ações.
## Separado da malha/UI.

const MOVE_SPEED := 3.2
const ARRIVE_DISTANCE := 0.45

var sim_id: StringName = &"sim_01"
var display_name: String = "Márcio"
var body: CharacterBody3D
var needs: NeedSystem
var queue: ActionQueue

var _move_target: Vector3 = Vector3.ZERO
var _has_move_target: bool = false
var _action_timer: float = 0.0
var _executing: bool = false


func setup(p_body: CharacterBody3D, need_defs: Dictionary) -> void:
	body = p_body
	needs = NeedSystem.new()
	needs.setup(sim_id, need_defs)
	needs.need_changed.connect(_on_need_changed)
	queue = ActionQueue.new()
	queue.setup(sim_id)
	queue.queue_changed.connect(_on_queue_changed)
	queue.action_started.connect(_on_action_started)
	queue.action_finished.connect(_on_action_finished)
	queue.action_cancelled.connect(_on_action_cancelled)
	if not GameClock.time_advanced.is_connected(_on_time_advanced):
		GameClock.time_advanced.connect(_on_time_advanced)


func _physics_process(delta: float) -> void:
	if body == null:
		return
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


func cancel_middle_action() -> void:
	var labels_before := queue.get_labels()
	if queue.cancel_middle():
		EventBus.status_message.emit("Ação do meio cancelada.")
		# Se a atual foi a do meio (fila de 3 com índice 1), nada a limpar no executor.
		# Se cancelou a atual (não deveria no caso "meio"), já tratado em cancel_at.
		if labels_before.size() >= 3:
			pass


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
		_start_move_toward_action(next)
		return

	# Já tem current mas ainda não executing: espera chegar.
	var action := queue.current
	if action.target != null and not _arrived_at(action.target.global_position):
		return
	_begin_interaction(action)


func _start_move_toward_action(action: QueuedAction) -> void:
	if action.target != null:
		var stand := action.target.global_position
		if action.target.has_method("get_interaction_point"):
			stand = action.target.get_interaction_point()
		request_move_to(stand)
	else:
		_begin_interaction(action)


func _begin_interaction(action: QueuedAction) -> void:
	_has_move_target = false
	_executing = true
	_action_timer = maxf(action.interaction.duration_seconds, 0.1)
	if body and body.has_method("play_busy"):
		body.play_busy(true)


func _finish_current_action() -> void:
	var action := queue.current
	_executing = false
	_action_timer = 0.0
	if body and body.has_method("play_busy"):
		body.play_busy(false)
	if action != null and action.interaction != null:
		needs.apply_effects(action.interaction.need_effects)
	queue.complete_current()


func _update_movement(delta: float) -> void:
	if not _has_move_target or body == null:
		if body:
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
	body.look_at(pos + direction, Vector3.UP)
	body.move_and_slide()
	if body.has_method("set_moving"):
		body.set_moving(true)


func _arrived_at(world_pos: Vector3) -> bool:
	if body == null:
		return true
	var a := Vector2(body.global_position.x, body.global_position.z)
	var b := Vector2(world_pos.x, world_pos.z)
	return a.distance_to(b) <= ARRIVE_DISTANCE + 0.15


func _on_time_advanced(game_hours: float, _total: float) -> void:
	if needs != null:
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
