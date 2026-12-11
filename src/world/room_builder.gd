class_name RoomBuilder
extends RefCounted
## Monta um cômodo low poly com props interativos (primitivas).

const FLOOR_COLOR := Color("E8E2D6")
const WALL_COLOR := Color("D9D2C5")
const TRIM_COLOR := Color("B7AFA0")


static func build(parent: Node3D) -> Dictionary:
	var room := Node3D.new()
	room.name = "Room"
	parent.add_child(room)

	_add_floor(room)
	_add_walls(room)

	var objects: Array[InteractableObject] = []
	objects.append(_make_fridge(room, Vector3(-3.2, 0.0, -2.6)))
	objects.append(_make_bed(room, Vector3(2.8, 0.0, -2.4)))
	objects.append(_make_sofa(room, Vector3(-0.2, 0.0, 2.6)))
	objects.append(_make_tv(room, Vector3(-0.2, 0.0, -2.8)))
	objects.append(_make_sink(room, Vector3(3.2, 0.0, 2.4)))

	return {"room": room, "objects": objects}


static func _add_floor(room: Node3D) -> void:
	var floor_body := StaticBody3D.new()
	floor_body.name = "Floor"
	floor_body.collision_layer = 1
	room.add_child(floor_body)
	var mesh := PrimitiveFactory.make_box_mesh(Vector3(8.0, 0.12, 7.0), FLOOR_COLOR)
	mesh.position = Vector3(0.0, -0.06, 0.0)
	floor_body.add_child(mesh)
	PrimitiveFactory.add_box_collision(floor_body, Vector3(8.0, 0.12, 7.0), Vector3(0.0, -0.06, 0.0))
	floor_body.set_meta("is_floor", true)


static func _add_walls(room: Node3D) -> void:
	_wall(room, Vector3(0.0, 1.25, -3.5), Vector3(8.2, 2.5, 0.16))
	_wall(room, Vector3(0.0, 1.25, 3.5), Vector3(8.2, 2.5, 0.16))
	_wall(room, Vector3(-4.0, 1.25, 0.0), Vector3(0.16, 2.5, 7.0))
	_wall(room, Vector3(4.0, 1.25, 0.0), Vector3(0.16, 2.5, 7.0))


static func _wall(room: Node3D, pos: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	room.add_child(body)
	var mesh := PrimitiveFactory.make_box_mesh(size, WALL_COLOR)
	mesh.position = pos
	body.add_child(mesh)
	PrimitiveFactory.add_box_collision(body, size, pos)


static func _base_object(name: String, tags: PackedStringArray, offset: Vector3) -> InteractableObject:
	var obj := InteractableObject.new()
	obj.name = name
	obj.object_id = StringName(name.to_lower())
	obj.display_name = name
	obj.object_tags = tags
	obj.interaction_offset = offset
	return obj


static func _make_fridge(room: Node3D, pos: Vector3) -> InteractableObject:
	var obj := _base_object("Geladeira", PackedStringArray(["fridge", "food"]), Vector3(0.0, 0.0, 1.0))
	obj.position = pos
	room.add_child(obj)
	var body := PrimitiveFactory.make_box_mesh(Vector3(0.9, 1.8, 0.7), Color("C9CED6"))
	body.position = Vector3(0.0, 0.9, 0.0)
	obj.add_child(body)
	var handle := PrimitiveFactory.make_box_mesh(Vector3(0.08, 0.35, 0.08), Color("6B7280"))
	handle.position = Vector3(0.4, 0.95, 0.38)
	obj.add_child(handle)
	PrimitiveFactory.add_box_collision(obj, Vector3(0.9, 1.8, 0.7), Vector3(0.0, 0.9, 0.0))
	_add_highlight(obj, Vector3(0.95, 1.85, 0.75), Vector3(0.0, 0.9, 0.0))
	return obj


static func _make_bed(room: Node3D, pos: Vector3) -> InteractableObject:
	var obj := _base_object("Cama", PackedStringArray(["bed"]), Vector3(0.0, 0.0, 1.2))
	obj.position = pos
	room.add_child(obj)
	var frame := PrimitiveFactory.make_box_mesh(Vector3(1.6, 0.35, 2.2), Color("8B6B4A"))
	frame.position = Vector3(0.0, 0.2, 0.0)
	obj.add_child(frame)
	var mattress := PrimitiveFactory.make_box_mesh(Vector3(1.45, 0.22, 2.0), Color("EDE6DA"))
	mattress.position = Vector3(0.0, 0.45, 0.0)
	obj.add_child(mattress)
	var pillow := PrimitiveFactory.make_box_mesh(Vector3(0.7, 0.16, 0.35), Color("F5F0E8"))
	pillow.position = Vector3(0.0, 0.62, -0.7)
	obj.add_child(pillow)
	PrimitiveFactory.add_box_collision(obj, Vector3(1.6, 0.6, 2.2), Vector3(0.0, 0.3, 0.0))
	_add_highlight(obj, Vector3(1.7, 0.7, 2.3), Vector3(0.0, 0.35, 0.0))
	return obj


static func _make_sofa(room: Node3D, pos: Vector3) -> InteractableObject:
	var obj := _base_object("Sofá", PackedStringArray(["sofa", "chair"]), Vector3(0.0, 0.0, -1.0))
	obj.position = pos
	room.add_child(obj)
	var seat := PrimitiveFactory.make_box_mesh(Vector3(2.0, 0.4, 0.8), Color("5B7C99"))
	seat.position = Vector3(0.0, 0.25, 0.0)
	obj.add_child(seat)
	var back := PrimitiveFactory.make_box_mesh(Vector3(2.0, 0.7, 0.25), Color("4E6B84"))
	back.position = Vector3(0.0, 0.55, 0.35)
	obj.add_child(back)
	PrimitiveFactory.add_box_collision(obj, Vector3(2.0, 0.8, 0.9), Vector3(0.0, 0.4, 0.0))
	_add_highlight(obj, Vector3(2.1, 0.9, 1.0), Vector3(0.0, 0.4, 0.0))
	return obj


static func _make_tv(room: Node3D, pos: Vector3) -> InteractableObject:
	var obj := _base_object("TV", PackedStringArray(["tv"]), Vector3(0.0, 0.0, 1.0))
	obj.position = pos
	room.add_child(obj)
	var stand := PrimitiveFactory.make_box_mesh(Vector3(1.2, 0.5, 0.45), TRIM_COLOR)
	stand.position = Vector3(0.0, 0.25, 0.0)
	obj.add_child(stand)
	var screen := PrimitiveFactory.make_box_mesh(Vector3(1.1, 0.65, 0.08), Color("1E2430"))
	screen.position = Vector3(0.0, 0.85, 0.0)
	obj.add_child(screen)
	PrimitiveFactory.add_box_collision(obj, Vector3(1.2, 1.2, 0.5), Vector3(0.0, 0.6, 0.0))
	_add_highlight(obj, Vector3(1.25, 1.25, 0.55), Vector3(0.0, 0.6, 0.0))
	return obj


static func _make_sink(room: Node3D, pos: Vector3) -> InteractableObject:
	var obj := _base_object("Pia", PackedStringArray(["sink"]), Vector3(0.0, 0.0, -1.0))
	obj.position = pos
	room.add_child(obj)
	var cabinet := PrimitiveFactory.make_box_mesh(Vector3(0.9, 0.75, 0.55), Color("C2B8A8"))
	cabinet.position = Vector3(0.0, 0.38, 0.0)
	obj.add_child(cabinet)
	var basin := PrimitiveFactory.make_box_mesh(Vector3(0.85, 0.12, 0.5), Color("E8EEF2"))
	basin.position = Vector3(0.0, 0.8, 0.0)
	obj.add_child(basin)
	PrimitiveFactory.add_box_collision(obj, Vector3(0.9, 0.9, 0.55), Vector3(0.0, 0.45, 0.0))
	_add_highlight(obj, Vector3(0.95, 0.95, 0.6), Vector3(0.0, 0.45, 0.0))
	return obj


static func _add_highlight(obj: InteractableObject, size: Vector3, offset: Vector3) -> void:
	var hl := PrimitiveFactory.make_box_mesh(size, Color(1.0, 0.92, 0.45, 0.25))
	var mat := hl.material_override as StandardMaterial3D
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 0.92, 0.45, 0.22)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hl.position = offset
	hl.visible = false
	obj.add_child(hl)
	obj.highlight = hl
