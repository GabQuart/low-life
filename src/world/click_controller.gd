class_name ClickController
extends Node
## Clique esquerdo: NPC → menu social; objeto → enfileira ação; chão → move o Sim.

var camera: Camera3D
var sim: SimController
var world_root: Node3D
var social: SocialDirector
var _hovered: InteractableObject


func setup(p_camera: Camera3D, p_sim: SimController, p_world: Node3D) -> void:
	camera = p_camera
	sim = p_sim
	world_root = p_world


func set_social_director(director: SocialDirector) -> void:
	social = director


func _process(_delta: float) -> void:
	_update_hover()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("primary_click"):
		_handle_click()
	elif event.is_action_pressed("cancel_queued_action"):
		if sim:
			sim.cancel_middle_action()


func _handle_click() -> void:
	if social and social.social_menu and social.social_menu.is_open():
		return
	var hit := _raycast_from_mouse()
	if hit.is_empty():
		return
	var collider = hit.get("collider")

	## Clique em outro Sim → menu de conversa.
	if collider is CollisionObject3D and collider.is_in_group("sim_bodies"):
		if social and sim and collider != sim.body:
			var npc := social.find_controller_for_body(collider)
			if npc != null and npc != sim:
				social.open_menu_for_npc(npc)
				return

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
	query.collision_mask = 1 | 2 | 4 ## world + character + interactable
	return space.intersect_ray(query)
