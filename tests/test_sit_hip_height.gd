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
		## Espera blend_in (~0.55s) + Tween do root.
		await tree.create_timer(0.75).timeout
		for _i in 8:
			await tree.process_frame
		var anim = chibi.get("animator")
		if anim != null and anim.has_method("_align_hips_to_seat"):
			anim.call("_align_hips_to_seat", prop, true)

		var seat_local: Vector3 = prop.seat_offset
		var seat: Vector3 = prop.global_transform * seat_local
		var hips := Vector3(INF, INF, INF)
		if chibi.animator:
			hips = chibi.animator._get_hips_world_pos()
		var embed := float(cfg.get("sit_seat_embed", -0.015))
		var target_hips := seat + Vector3(0.0, embed, 0.0)
		if hips.is_equal_approx(Vector3(INF, INF, INF)):
			failed += 1
			messages.append("FAIL: %s sem Hips" % case["name"])
		else:
			var dy := hips.y - target_hips.y
			var d_xz := Vector2(hips.x - target_hips.x, hips.z - target_hips.z).length()
			if absf(dy) <= 0.08:
				passed += 1
				messages.append(
					"ok %s hips_y=%.3f ~ seat+embed=%.3f (Δ=%.3f)"
					% [case["name"], hips.y, target_hips.y, dy]
				)
			else:
				failed += 1
				messages.append(
					"FAIL: %s hips_y=%.3f longe do assento %.3f (Δ=%.3f)"
					% [case["name"], hips.y, target_hips.y, dy]
				)
			## Quadril no cushion (XZ), não flutuando à frente do móvel.
			if d_xz <= 0.12:
				passed += 1
				messages.append("ok %s hips_xzΔ=%.3f" % [case["name"], d_xz])
			else:
				failed += 1
				messages.append(
					"FAIL: %s hips longe do seat_offset xzΔ=%.3f (à frente/fora)" % [case["name"], d_xz]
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
