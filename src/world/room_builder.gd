class_name RoomBuilder
extends RefCounted
## Monta um cômodo low poly com props interativos (primitivas + materiais de arte).

const PROP_POSES_PATH := "res://data/world/prop_poses.json"


static func build(parent: Node3D) -> Dictionary:
	var room := Node3D.new()
	room.name = "Room"
	parent.add_child(room)

	_add_floor(room)
	_add_walls(room)

	var poses := _load_prop_poses()
	var objects: Array[InteractableObject] = []
	objects.append(_make_fridge(room, Vector3(-3.2, 0.0, -2.6), poses.get("fridge", {})))
	objects.append(_make_bed(room, Vector3(2.8, 0.0, -2.4), poses.get("bed", {})))
	objects.append(_make_sofa(room, Vector3(-0.2, 0.0, 2.6), poses.get("sofa", {})))
	objects.append(_make_tv(room, Vector3(-0.2, 0.0, -2.8), poses.get("tv", {})))
	objects.append(_make_sink(room, Vector3(3.2, 0.0, 2.4), poses.get("sink", {})))
	objects.append(_make_chair(room, Vector3(-2.4, 0.0, 0.6), poses.get("chair", {})))
	objects.append(_make_table(room, Vector3(-2.4, 0.0, -0.5), poses.get("table", {})))

	return {"room": room, "objects": objects, "prop_poses": poses}


static func _load_prop_poses() -> Dictionary:
	if not FileAccess.file_exists(PROP_POSES_PATH):
		return {}
	var file := FileAccess.open(PROP_POSES_PATH, FileAccess.READ)
	if file == null:
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	var data: Dictionary = parsed
	data.erase("meta")
	return data


static func _add_floor(room: Node3D) -> void:
	var floor_body := StaticBody3D.new()
	floor_body.name = "Floor"
	floor_body.collision_layer = 1
	room.add_child(floor_body)
	var floor_color := ArtPalette.color("world", "floor", Color("D9C8A8"))
	var mesh := PrimitiveFactory.make_box_mesh(Vector3(8.0, 0.12, 7.0), floor_color, "floor", 4.0, true)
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
	var wall_color := ArtPalette.color("world", "wall", Color("F2EEE6"))
	var mesh := PrimitiveFactory.make_box_mesh(size, wall_color, "wall", 2.0, true)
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


static func _make_fridge(room: Node3D, pos: Vector3, pose_cfg: Dictionary = {}) -> InteractableObject:
	var obj := _base_object("Geladeira", PackedStringArray(["fridge", "food"]), Vector3(0.0, 0.0, 1.1))
	obj.position = pos
	room.add_child(obj)
	obj.apply_pose_config(pose_cfg)
	var body := PrimitiveFactory.make_box_mesh(
		Vector3(0.9, 1.8, 0.7),
		ArtPalette.color("furniture", "fridge"),
		"metal",
		1.5,
		true
	)
	body.position = Vector3(0.0, 0.9, 0.0)
	obj.add_child(body)
	var handle := PrimitiveFactory.make_box_mesh(
		Vector3(0.08, 0.35, 0.08),
		ArtPalette.color("furniture", "fridge_accent"),
		"",
		1.0,
		false
	)
	handle.position = Vector3(0.4, 0.95, 0.38)
	obj.add_child(handle)
	PrimitiveFactory.add_box_collision(obj, Vector3(0.9, 1.8, 0.7), Vector3(0.0, 0.9, 0.0))
	_add_highlight(obj, Vector3(0.95, 1.85, 0.75), Vector3(0.0, 0.9, 0.0))
	return obj


static func _make_bed(room: Node3D, pos: Vector3, pose_cfg: Dictionary = {}) -> InteractableObject:
	var obj := _base_object("Cama", PackedStringArray(["bed"]), Vector3(0.0, 0.0, 1.25))
	obj.position = pos
	room.add_child(obj)
	obj.apply_pose_config(pose_cfg)
	var frame := PrimitiveFactory.make_box_mesh(
		Vector3(1.6, 0.35, 2.2),
		ArtPalette.color("furniture", "wood"),
		"wood",
		2.0
	)
	frame.position = Vector3(0.0, 0.2, 0.0)
	obj.add_child(frame)
	var mattress := PrimitiveFactory.make_box_mesh(
		Vector3(1.45, 0.22, 2.0),
		ArtPalette.color("furniture", "mattress"),
		"",
		1.0
	)
	mattress.position = Vector3(0.0, 0.45, 0.0)
	obj.add_child(mattress)
	var pillow := PrimitiveFactory.make_box_mesh(
		Vector3(0.7, 0.16, 0.35),
		ArtPalette.color("furniture", "pillow"),
		"",
		1.0
	)
	pillow.position = Vector3(0.0, 0.62, -0.7)
	obj.add_child(pillow)
	PrimitiveFactory.add_box_collision(obj, Vector3(1.6, 0.6, 2.2), Vector3(0.0, 0.3, 0.0))
	_add_highlight(obj, Vector3(1.7, 0.7, 2.3), Vector3(0.0, 0.35, 0.0))
	return obj


static func _make_sofa(room: Node3D, pos: Vector3, pose_cfg: Dictionary = {}) -> InteractableObject:
	var obj := _base_object("Sofá", PackedStringArray(["sofa", "chair"]), Vector3(0.0, 0.0, -1.15))
	obj.position = pos
	room.add_child(obj)
	obj.apply_pose_config(pose_cfg)
	var seat := PrimitiveFactory.make_box_mesh(
		Vector3(2.0, 0.4, 0.8),
		ArtPalette.color("furniture", "sofa"),
		"fabric",
		2.0
	)
	seat.position = Vector3(0.0, 0.25, 0.0)
	obj.add_child(seat)
	var back := PrimitiveFactory.make_box_mesh(
		Vector3(2.0, 0.7, 0.25),
		ArtPalette.color("furniture", "sofa_dark"),
		"fabric",
		2.0
	)
	back.position = Vector3(0.0, 0.55, 0.35)
	obj.add_child(back)
	PrimitiveFactory.add_box_collision(obj, Vector3(2.0, 0.8, 0.9), Vector3(0.0, 0.4, 0.0))
	_add_highlight(obj, Vector3(2.1, 0.9, 1.0), Vector3(0.0, 0.4, 0.0))
	return obj


static func _make_tv(room: Node3D, pos: Vector3, pose_cfg: Dictionary = {}) -> InteractableObject:
	var obj := _base_object("TV", PackedStringArray(["tv"]), Vector3(0.0, 0.0, 1.1))
	obj.position = pos
	room.add_child(obj)
	obj.apply_pose_config(pose_cfg)
	var stand := PrimitiveFactory.make_box_mesh(
		Vector3(1.2, 0.5, 0.45),
		ArtPalette.color("furniture", "tv_stand"),
		"wood",
		2.0
	)
	stand.position = Vector3(0.0, 0.25, 0.0)
	obj.add_child(stand)
	var screen := PrimitiveFactory.make_box_mesh(
		Vector3(1.1, 0.65, 0.08),
		ArtPalette.color("furniture", "tv_screen"),
		"",
		1.0
	)
	screen.position = Vector3(0.0, 0.85, 0.0)
	obj.add_child(screen)
	PrimitiveFactory.add_box_collision(obj, Vector3(1.2, 1.2, 0.5), Vector3(0.0, 0.6, 0.0))
	_add_highlight(obj, Vector3(1.25, 1.25, 0.55), Vector3(0.0, 0.6, 0.0))
	return obj


static func _make_chair(room: Node3D, pos: Vector3, pose_cfg: Dictionary = {}) -> InteractableObject:
	var obj := _base_object("Cadeira", PackedStringArray(["chair"]), Vector3(0.0, 0.0, -0.85))
	obj.position = pos
	room.add_child(obj)
	obj.apply_pose_config(pose_cfg)
	var seat := PrimitiveFactory.make_box_mesh(
		Vector3(0.55, 0.08, 0.55),
		ArtPalette.color("furniture", "sofa", Color("4A7A9A")),
		"fabric",
		2.0
	)
	seat.position = Vector3(0.0, 0.48, 0.0)
	obj.add_child(seat)
	var back := PrimitiveFactory.make_box_mesh(
		Vector3(0.55, 0.55, 0.08),
		ArtPalette.color("furniture", "sofa_dark", Color("3A5A7A")),
		"fabric",
		2.0
	)
	back.position = Vector3(0.0, 0.78, 0.24)
	obj.add_child(back)
	var leg_c := ArtPalette.color("furniture", "wood", Color("8B6914"))
	for xz in [Vector2(-0.2, -0.2), Vector2(0.2, -0.2), Vector2(-0.2, 0.2), Vector2(0.2, 0.2)]:
		var leg := PrimitiveFactory.make_box_mesh(Vector3(0.06, 0.46, 0.06), leg_c, "wood", 1.0)
		leg.position = Vector3(xz.x, 0.23, xz.y)
		obj.add_child(leg)
	PrimitiveFactory.add_box_collision(obj, Vector3(0.55, 0.9, 0.55), Vector3(0.0, 0.45, 0.0))
	_add_highlight(obj, Vector3(0.6, 0.95, 0.6), Vector3(0.0, 0.45, 0.0))
	return obj


static func _make_table(room: Node3D, pos: Vector3, pose_cfg: Dictionary = {}) -> InteractableObject:
	## Mesa + assento embutido (tags table/desk → sit_eat). seat_offset na cadeira +Z.
	var obj := _base_object("Mesa", PackedStringArray(["table", "desk", "chair"]), Vector3(0.0, 0.0, 1.15))
	obj.position = pos
	room.add_child(obj)
	obj.apply_pose_config(pose_cfg)
	var top := PrimitiveFactory.make_box_mesh(
		Vector3(1.2, 0.08, 0.7),
		ArtPalette.color("furniture", "wood", Color("8B6914")),
		"wood",
		2.0
	)
	top.position = Vector3(0.0, 0.72, 0.0)
	obj.add_child(top)
	var leg_c := ArtPalette.color("furniture", "wood", Color("8B6914"))
	for xz in [Vector2(-0.5, -0.28), Vector2(0.5, -0.28), Vector2(-0.5, 0.28), Vector2(0.5, 0.28)]:
		var leg := PrimitiveFactory.make_box_mesh(Vector3(0.07, 0.7, 0.07), leg_c, "wood", 1.0)
		leg.position = Vector3(xz.x, 0.35, xz.y)
		obj.add_child(leg)
	## Banco/assento na frente da mesa (+Z).
	var seat := PrimitiveFactory.make_box_mesh(
		Vector3(0.9, 0.08, 0.35),
		ArtPalette.color("furniture", "sofa", Color("4A7A9A")),
		"fabric",
		2.0
	)
	seat.position = Vector3(0.0, 0.48, 0.7)
	obj.add_child(seat)
	PrimitiveFactory.add_box_collision(obj, Vector3(1.2, 0.8, 1.2), Vector3(0.0, 0.4, 0.2))
	_add_highlight(obj, Vector3(1.25, 0.9, 1.3), Vector3(0.0, 0.4, 0.2))
	return obj


static func _make_sink(room: Node3D, pos: Vector3, pose_cfg: Dictionary = {}) -> InteractableObject:
	var obj := _base_object("Pia", PackedStringArray(["sink"]), Vector3(0.0, 0.0, -1.05))
	obj.position = pos
	room.add_child(obj)
	obj.apply_pose_config(pose_cfg)
	var cabinet := PrimitiveFactory.make_box_mesh(
		Vector3(0.9, 0.75, 0.55),
		ArtPalette.color("furniture", "sink_cabinet"),
		"wood",
		2.0
	)
	cabinet.position = Vector3(0.0, 0.38, 0.0)
	obj.add_child(cabinet)
	var basin := PrimitiveFactory.make_box_mesh(
		Vector3(0.85, 0.12, 0.5),
		ArtPalette.color("furniture", "sink_basin"),
		"",
		1.0
	)
	basin.position = Vector3(0.0, 0.8, 0.0)
	obj.add_child(basin)
	PrimitiveFactory.add_box_collision(obj, Vector3(0.9, 0.9, 0.55), Vector3(0.0, 0.45, 0.0))
	_add_highlight(obj, Vector3(0.95, 0.95, 0.6), Vector3(0.0, 0.45, 0.0))
	return obj


static func _add_highlight(obj: InteractableObject, size: Vector3, offset: Vector3) -> void:
	var hl_color := ArtPalette.color("furniture", "highlight", Color("FFE56A"))
	hl_color.a = 0.22
	var hl := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	hl.mesh = box
	hl.material_override = ArtMaterials.highlight(hl_color)
	hl.position = offset
	hl.visible = false
	obj.add_child(hl)
	obj.highlight = hl
