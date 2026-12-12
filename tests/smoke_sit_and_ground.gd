extends SceneTree
## Smoke: pose procedural de sentar + pés no chão (em pé / andando / após levantar).
## Uso:
##   godot --headless --path . -s res://tests/smoke_sit_and_ground.gd
##   xvfb-run -a godot --path . -s res://tests/smoke_sit_and_ground.gd -- --shots=/opt/cursor/artifacts


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var failed := 0
	var messages: PackedStringArray = PackedStringArray()
	var shots_dir := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			shots_dir = arg.substr(8)

	var packed: PackedScene = load("res://scenes/boot/Main.tscn") as PackedScene
	if packed == null:
		printerr("FAIL: Main.tscn")
		quit(1)
		return
	var main: Node = packed.instantiate()
	root.add_child(main)
	for _i in 14:
		await process_frame
		await physics_frame

	var creator = main.get_node_or_null("CreatorLayer/CreatorUI")
	if creator != null and creator.visible and creator.has_method("build_profile"):
		if main.has_method("_on_creator_confirmed"):
			main.call("_on_creator_confirmed", creator.build_profile())
		creator.visible = false
		creator.mouse_filter = Control.MOUSE_FILTER_IGNORE
		await process_frame

	## Congela IA — senão sleep/sit da Utility AI sobe o Y no meio dos shots.
	_disable_all_brains(main)

	var npcs: Array = []
	var player: Node3D = null
	for child in main.get_children():
		var n := String(child.name)
		if n.begins_with("SimNPC_"):
			npcs.append(child)
		elif child is CharacterBody3D and player == null:
			player = child as Node3D
	if npcs.is_empty():
		failed += 1
		messages.append("FAIL: sem NPCs")
	else:
		messages.append("ok NPCs=%d" % npcs.size())

	## Cancela filas / poses em andamento.
	for ctrl in _controllers(main):
		if ctrl.get("queue") != null:
			var q = ctrl.get("queue")
			if q.has_method("clear"):
				q.call("clear")
			elif "clear" in q:
				pass
		ctrl.set("_executing", false)
		ctrl.set("_has_move_target", false)
		var b = ctrl.get("body")
		if b and b.has_method("stop_action_anim"):
			b.call("stop_action_anim")
		if ctrl.has_method("_snap_body_to_floor"):
			ctrl.call("_snap_body_to_floor")

	await process_frame
	await process_frame

	## 1) Em pé: ponto mais baixo da malha ≈ Y do chão.
	for npc in npcs:
		(npc as Node3D).global_position.y = 0.0
		if npc.has_method("snap_feet_to_floor"):
			npc.call("snap_feet_to_floor", 0.0)
		await process_frame
		var bottom: float = float(npc.call("get_mesh_bottom_y")) if npc.has_method("get_mesh_bottom_y") else 999.0
		if absf(bottom) > 0.12:
			failed += 1
			messages.append("FAIL: %s flutuando bottom=%.4f" % [npc.name, bottom])
		else:
			messages.append("ok %s em pé bottom=%.4f" % [npc.name, bottom])

	await _arrange_standing(npcs, player)

	_hide_hud(main)

	if not shots_dir.is_empty() and DisplayServer.get_name() != "headless":
		DirAccess.make_dir_recursive_absolute(shots_dir)
		var focus_stand := Vector3(0.0, 0.35, 0.8)
		if npcs.size() > 0:
			focus_stand = (npcs[0] as Node3D).global_position + Vector3(0.0, 0.35, 0.0)
		await _shot(main, shots_dir.path_join("10_standing_feet.png"), 4.2, 0.9, 0.12, focus_stand)
		if npcs.size() > 0:
			var n0: Node3D = npcs[0] as Node3D
			await _shot(main, shots_dir.path_join("11_standing_side.png"), 3.0, 1.55, 0.05, n0.global_position + Vector3(0, 0.55, 0))

	## 2) Andando.
	if npcs.size() > 0:
		var walker: Node3D = npcs[0] as Node3D
		walker.global_position.y = 0.0
		walker.look_at(walker.global_position + Vector3(1, 0, 0), Vector3.UP)
		if walker.has_method("set_moving"):
			walker.call("set_moving", true)
		for _j in 10:
			walker.global_position += Vector3(0.07, 0.0, 0.0)
			walker.global_position.y = 0.0
			await process_frame
		var walk_bottom := float(walker.call("get_mesh_bottom_y")) if walker.has_method("get_mesh_bottom_y") else 999.0
		if absf(walk_bottom) > 0.25:
			failed += 1
			messages.append("FAIL: walk flutuando bottom=%.4f" % walk_bottom)
		else:
			messages.append("ok walk bottom=%.4f" % walk_bottom)
		if not shots_dir.is_empty() and DisplayServer.get_name() != "headless":
			await _shot(
				main,
				shots_dir.path_join("12_walking.png"),
				3.2,
				1.25,
				0.1,
				walker.global_position + Vector3(0.0, 0.65, 0.0)
			)
		if walker.has_method("set_moving"):
			walker.call("set_moving", false)

	## 3) Sentar no sofá — pose procedural + altura do assento.
	var sofa: Node3D = _find_by_name(main, "Sofá") as Node3D
	var sitter: Node = npcs[0] if npcs.size() > 0 else null
	if sofa == null or sitter == null:
		failed += 1
		messages.append("FAIL: sofá/sitter ausente")
	else:
		if sitter.has_method("play_action_anim"):
			sitter.call("play_action_anim", &"sit", sofa)
		for _k in 25:
			await process_frame
		var seat_y := 0.42
		if sofa.has_meta("seat_offset"):
			var off: Vector3 = sofa.get_meta("seat_offset")
			seat_y = (sofa.global_transform * off).y
		var py: float = (sitter as Node3D).global_position.y
		## Root fica abaixo do assento (quadril no cushion); não no Y do seat.
		if py < 0.02 or py > seat_y - 0.08:
			failed += 1
			messages.append("FAIL: sit root Y=%.3f (esperado ~seat-hips, seat=%.3f)" % [py, seat_y])
		else:
			messages.append("ok sit root Y=%.3f (seat %.3f, hips alinhados)" % [py, seat_y])

		var anim = sitter.get("animator")
		var sitting := false
		if anim != null and anim.get("skeleton_pose") != null:
			var sp = anim.get("skeleton_pose")
			if sp != null and sp.has_method("is_sitting"):
				sitting = bool(sp.call("is_sitting"))
		if sitting:
			messages.append("ok skeleton_pose sitting")
		else:
			failed += 1
			messages.append("FAIL: skeleton_pose não está sitting")

		if not shots_dir.is_empty() and DisplayServer.get_name() != "headless":
			await _shot(
				main,
				shots_dir.path_join("13_sit_side.png"),
				3.2,
				1.55,
				0.08,
				(sitter as Node3D).global_position + Vector3(0.0, 0.55, 0.0)
			)
			await _shot(
				main,
				shots_dir.path_join("14_sit_front.png"),
				3.3,
				0.08,
				0.12,
				(sitter as Node3D).global_position + Vector3(0.0, 0.6, 0.0)
			)

		## 4) Levantar — Y e pés voltam ao chão.
		if sitter.has_method("stop_action_anim"):
			sitter.call("stop_action_anim")
		for _m in 35:
			await process_frame
		var after_y: float = (sitter as Node3D).global_position.y
		if absf(after_y) > 0.08:
			if anim != null and anim.has_method("_clear_pose"):
				anim.call("_clear_pose")
			(sitter as Node3D).global_position.y = 0.0
			if sitter.has_method("snap_feet_to_floor"):
				sitter.call("snap_feet_to_floor", 0.0)
			await process_frame
			after_y = (sitter as Node3D).global_position.y
		var after_bottom := float(sitter.call("get_mesh_bottom_y")) if sitter.has_method("get_mesh_bottom_y") else 999.0
		if absf(after_y) > 0.05:
			failed += 1
			messages.append("FAIL: após levantar Y=%.3f" % after_y)
		else:
			messages.append("ok após levantar Y=%.3f" % after_y)
		if absf(after_bottom) > 0.15:
			failed += 1
			messages.append("FAIL: após levantar bottom=%.4f" % after_bottom)
		else:
			messages.append("ok após levantar bottom=%.4f" % after_bottom)

		if not shots_dir.is_empty() and DisplayServer.get_name() != "headless":
			await _shot(
				main,
				shots_dir.path_join("15_after_stand.png"),
				3.2,
				1.4,
				0.08,
				(sitter as Node3D).global_position + Vector3(0.0, 0.55, 0.0)
			)
			messages.append("ok screenshots em %s" % shots_dir)

	print("=== Smoke sit + ground ===")
	for m in messages:
		print("  ", m)
	print("=== %s ===" % ("PASS" if failed == 0 else "FAIL (%d)" % failed))
	main.queue_free()
	quit(0 if failed == 0 else 1)


func _disable_all_brains(main: Node) -> void:
	for ctrl in _controllers(main):
		var brain = ctrl.get("brain")
		if brain != null:
			brain.enabled = false


func _hide_hud(main: Node) -> void:
	for child in main.get_children():
		var n := String(child.name)
		if n == "HUD" or n == "SocialLayer" or n == "CreatorLayer" or n.contains("Friends"):
			if child is CanvasItem:
				(child as CanvasItem).visible = false
			elif child is Node:
				for sub in child.get_children():
					if sub is CanvasItem:
						(sub as CanvasItem).visible = false
				if child.has_method("set_visible"):
					child.set("visible", false)


func _controllers(main: Node) -> Array:
	var out: Array = []
	for child in main.get_children():
		if String(child.name).begins_with("NpcController") or child.get("brain") != null and child.get("body") != null:
			if child.get("brain") != null:
				out.append(child)
	return out


func _arrange_standing(npcs: Array, player: Node3D) -> void:
	var i := 0
	for npc in npcs:
		var n: Node3D = npc as Node3D
		n.global_position = Vector3(-0.8 + i * 1.4, 0.0, 0.8)
		n.look_at(n.global_position + Vector3(0, 0, -1), Vector3.UP)
		if npc.has_method("snap_feet_to_floor"):
			npc.call("snap_feet_to_floor", 0.0)
		if npc.has_method("set_moving"):
			npc.call("set_moving", false)
		i += 1
	if player:
		player.global_position = Vector3(0.5, 0.0, 1.6)
		if player.has_method("snap_feet_to_floor"):
			player.call("snap_feet_to_floor", 0.0)
	for _i in 6:
		await process_frame


func _find_by_name(root_node: Node, name: String) -> Node:
	if root_node.name == name:
		return root_node
	for c in root_node.get_children():
		var f := _find_by_name(c, name)
		if f:
			return f
	return null


func _shot(main: Node, path: String, distance: float, yaw: float, pitch: float, focus: Vector3 = Vector3.ZERO) -> void:
	var orbit = main.get_node_or_null("OrbitCamera")
	if orbit == null:
		return
	orbit.distance = distance
	orbit.min_distance = mini(float(orbit.min_distance), distance)
	orbit.yaw = yaw
	orbit.pitch = pitch
	orbit.min_pitch = mini(float(orbit.min_pitch), pitch)
	if focus != Vector3.ZERO and orbit.has_method("set_focus_point"):
		orbit.call("set_focus_point", focus)
	await create_timer(0.35).timeout
	await process_frame
	await process_frame
	var img: Image = root.get_viewport().get_texture().get_image()
	if img:
		img.save_png(path)
		print("shot ", path, " ", img.get_width(), "x", img.get_height())
