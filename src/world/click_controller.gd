class_name ClickController
extends Node
## Clique esquerdo: objeto → enfileira ação; chão → move o Sim.

var camera: Camera3D
var sim: SimController
var world_root: Node3D
var _hovered: InteractableObject


func setup(p_camera: Camera3D, p_sim: SimController, p_world: Node3D) -> void:
	camera = p_camera
	sim = p_sim
	world_root = p_world


func _process(_delta: float) -> void:
	_update_hover()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("primary_click"):
		_handle_click()
	elif event.is_action_pressed("cancel_queued_action"):
		if sim:
			sim.cancel_middle_action()


func _handle_click() -> void:
	var hit := _raycast_from_mouse()
	if hit.is_empty():
		return
	var collider = hit.get("collider")
	if collider is InteractableObject:
		var obj := collider as InteractableObject
		var interaction := obj.get_primary_interaction()
		if interaction == null:
			EventBus.status_message.emit("%s não tem ação no protótipo." % obj.display_name)
			return
		sim.enqueue_interaction(interaction, obj)
		return

	# Chão / mundo: move até o ponto.
	if collider is CollisionObject3D:
		var point: Vector3 = hit.get("position", Vector3.ZERO)
		sim.request_move_to(point)
		EventBus.status_message.emit("Indo até o ponto clicado.")


func _update_hover() -> void:
	var hit := _raycast_from_mouse()
	var next: InteractableObject = null
	if not hit.is_empty() and hit.get("collider") is InteractableObject:
		next = hit.get("collider") as InteractableObject
	if _hovered == next:
		return
	if _hovered:
		_hovered.set_highlighted(false)
	_hovered = next
	if _hovered:
		_hovered.set_highlighted(true)


func _raycast_from_mouse() -> Dictionary:
	if camera == null or world_root == null:
		return {}
	var viewport := camera.get_viewport()
	var mouse := viewport.get_mouse_position()
	var from := camera.project_ray_origin(mouse)
	var to := from + camera.project_ray_normal(mouse) * 1000.0
	var space := world_root.get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.collision_mask = 1 | 4 ## world + interactable
	return space.intersect_ray(query)
