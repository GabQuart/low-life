extends RefCounted
## Quadril alinhado ao seat_offset dos props (sofá / cadeira / mesa).


static func run_async(registry: Node, tree: SceneTree) -> Dictionary:
	var passed := 0
	var failed := 0
	var messages: PackedStringArray = PackedStringArray()
	if registry == null or tree == null:
		return {"passed": 0, "failed": 1, "messages": PackedStringArray(["FAIL: registry/tree"])}

	var host := Node3D.new()
	tree.root.add_child(host)

	var cases: Array = [
		{"name": "Sofá", "tags": PackedStringArray(["sofa"]), "cfg": "sofa"},
		{"name": "Cadeira", "tags": PackedStringArray(["chair"]), "cfg": "chair"},
		{"name": "Mesa", "tags": PackedStringArray(["table", "desk"]), "cfg": "table"},
	]

	var poses_file := FileAccess.open("res://data/world/prop_poses.json", FileAccess.READ)
	var poses_data: Dictionary = JSON.parse_string(poses_file.get_as_text())

	for case in cases:
		var prop := InteractableObject.new()
		prop.name = case["name"]
		prop.object_tags = case["tags"]
		prop.position = Vector3(0, 0, 0)
		host.add_child(prop)
		var cfg: Dictionary = poses_data.get(str(case["cfg"]), {})
		prop.apply_pose_config(cfg)

		var chibi := ChibiCharacter.new()
		host.add_child(chibi)
		chibi.global_position = Vector3(2, 0, 0)
		var app := CharacterAppearance.new()
		app.body_id = &"body_male_1"
		app.body_scale = 0.55
		chibi.apply_appearance(app)
		await tree.process_frame
		await tree.process_frame

		chibi.play_action_anim(&"sit", prop)
		for _i in 20:
			await tree.process_frame

		var seat_local: Vector3 = prop.seat_offset
		var seat: Vector3 = prop.global_transform * seat_local
		var hips_y := NAN
		if chibi.animator:
			hips_y = chibi.animator._get_hips_world_y()
		var embed := float(cfg.get("sit_seat_embed", -0.015))
		var target_y := seat.y + embed
		if is_nan(hips_y):
			failed += 1
			messages.append("FAIL: %s sem Hips" % case["name"])
		elif absf(hips_y - target_y) <= 0.08:
			passed += 1
			messages.append(
				"ok %s hips_y=%.3f ~ seat+embed=%.3f (Δ=%.3f)"
				% [case["name"], hips_y, target_y, hips_y - target_y]
			)
		else:
			failed += 1
			messages.append(
				"FAIL: %s hips_y=%.3f longe do assento %.3f (Δ=%.3f)"
				% [case["name"], hips_y, target_y, hips_y - target_y]
			)

		## skeleton_pose variante correta
		var want := "sit_sofa"
		if str(case["cfg"]) == "chair":
			want = "sit_chair"
		elif str(case["cfg"]) == "table":
			want = "sit_eat"
		var got := ""
		if chibi.animator and chibi.animator.skeleton_pose:
			got = chibi.animator.skeleton_pose.current_pose_id()
		if got == want:
			passed += 1
		else:
			failed += 1
			messages.append("FAIL: %s pose=%s esperado %s" % [case["name"], got, want])

		chibi.queue_free()
		prop.queue_free()
		await tree.process_frame

	host.queue_free()
	return {"passed": passed, "failed": failed, "messages": messages}
