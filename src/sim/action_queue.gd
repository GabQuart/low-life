class_name ActionQueue
extends RefCounted
## Fila de ações do jogador. Sempre sobrescreve qualquer autônomo futuro.

signal queue_changed(labels: PackedStringArray)
signal action_started(action: QueuedAction)
signal action_finished(action: QueuedAction)
signal action_cancelled(action: QueuedAction, index: int)

var sim_id: StringName = &"sim"
var _queue: Array[QueuedAction] = []
var current: QueuedAction = null
var _busy: bool = false


func setup(p_sim_id: StringName) -> void:
	sim_id = p_sim_id
	clear()


func size() -> int:
	var count := _queue.size()
	if current != null:
		count += 1
	return count


func is_busy() -> bool:
	return _busy or current != null


func enqueue(action: QueuedAction) -> void:
	if action == null or action.interaction == null:
		return
	_queue.append(action)
	_emit_queue_changed()


func cancel_at(index: int) -> bool:
	## index 0 = ação atual; 1..n = fila pendente.
	if index < 0:
		return false
	if index == 0:
		if current == null:
			return false
		var cancelled := current
		current = null
		_busy = false
		action_cancelled.emit(cancelled, 0)
		_emit_queue_changed()
		return true
	var pending_index := index - 1
	if pending_index < 0 or pending_index >= _queue.size():
		return false
	var removed: QueuedAction = _queue[pending_index]
	_queue.remove_at(pending_index)
	action_cancelled.emit(removed, index)
	_emit_queue_changed()
	return true


func cancel_middle() -> bool:
	## Cancela a ação do meio da fila completa (atual + pendentes), se houver ≥ 3.
	var total := size()
	if total < 3:
		return false
	return cancel_at(total / 2)


func clear() -> void:
	_queue.clear()
	current = null
	_busy = false
	_emit_queue_changed()


func peek_next() -> QueuedAction:
	if _queue.is_empty():
		return null
	return _queue[0]


func begin_next() -> QueuedAction:
	if current != null:
		return current
	if _queue.is_empty():
		return null
	current = _queue.pop_front()
	_busy = true
	action_started.emit(current)
	_emit_queue_changed()
	return current


func complete_current() -> void:
	if current == null:
		return
	var done := current
	current = null
	_busy = false
	action_finished.emit(done)
	_emit_queue_changed()


func get_labels() -> PackedStringArray:
	var labels := PackedStringArray()
	if current != null:
		labels.append(current.label + " (agora)")
	for action in _queue:
		labels.append(action.label)
	return labels


func _emit_queue_changed() -> void:
	queue_changed.emit(get_labels())
