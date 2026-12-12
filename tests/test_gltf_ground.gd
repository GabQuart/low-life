extends RefCounted
## Pés do glTF no chão: AABB bottom ≈ floor_y; Y de pose é resetado ao sair.


static func run_async(registry: Node, tree: SceneTree) -> Dictionary:
	var passed := 0
	var failed := 0
	var messages: PackedStringArray = PackedStringArray()

	if registry == null or tree == null:
		return {"passed": 0, "failed": 1, "messages": PackedStringArray(["FAIL: registry/tree nulo"])}

	var host := Node3D.new()
	tree.root.add_child(host)

	var chibi := ChibiCharacter.new()
	host.add_child(chibi)
	chibi.global_position = Vector3(0, 0, 0)

	var app := CharacterAppearance.new()
	app.body_id = &"body_male_1"
	app.body_scale = 0.55
	chibi.apply_appearance(app)
	## snap deferred + Idle
	await tree.process_frame
	await tree.process_frame
	chibi.snap_feet_to_floor(0.0)

	var bottom := chibi.get_mesh_bottom_y()
	if absf(bottom - 0.0) <= 0.12:
		passed += 1
		messages.append("ok mesh bottom Y=%.4f (~chão)" % bottom)
	else:
		failed += 1
		messages.append("FAIL: flutuando/enterrado bottom=%.4f" % bottom)

	## Simula sentar elevando Y e depois limpa pose via animator.
	if chibi.animator:
		chibi.animator._pre_pose_body_pos = chibi.global_position
		chibi.animator._pre_pose_captured = true
		chibi.animator._posed = true
		chibi.global_position = Vector3(0.0, 0.48, 0.0)
		chibi.animator._clear_pose()
		await tree.process_frame
		if absf(chibi.global_position.y) <= 0.02:
			passed += 1
			messages.append("ok Y restaurado após pose (%.4f)" % chibi.global_position.y)
		else:
			failed += 1
			messages.append("FAIL: Y pós-pose ainda %.4f" % chibi.global_position.y)
		var bottom2 := chibi.get_mesh_bottom_y()
		if absf(bottom2 - 0.0) <= 0.12:
			passed += 1
			messages.append("ok pés no chão após levantar (bottom=%.4f)" % bottom2)
		else:
			failed += 1
			messages.append("FAIL: pés fora do chão após levantar bottom=%.4f" % bottom2)
	else:
		failed += 2
		messages.append("FAIL: sem animator")

	## Todos os 4 bodies ancoram
	for body_id in [&"body_female_1", &"body_female_2", &"body_male_2"]:
		var c2 := ChibiCharacter.new()
		host.add_child(c2)
		c2.global_position = Vector3(2, 0, 0)
		var a2 := CharacterAppearance.new()
		a2.body_id = body_id
		a2.body_scale = 0.55
		c2.apply_appearance(a2)
		await tree.process_frame
		c2.snap_feet_to_floor(0.0)
		var b := c2.get_mesh_bottom_y()
		if absf(b) <= 0.12:
			passed += 1
			messages.append("ok %s bottom=%.4f" % [body_id, b])
		else:
			failed += 1
			messages.append("FAIL: %s bottom=%.4f" % [body_id, b])
		c2.queue_free()

	host.queue_free()
	return {"passed": passed, "failed": failed, "messages": messages}
