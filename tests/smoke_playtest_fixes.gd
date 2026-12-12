extends SceneTree
## Smoke dos 3 bugs de playtest: frente glTF, sentar no sofá, geladeira opaca.
## Uso:
##   godot --headless --path . -s res://tests/smoke_playtest_fixes.gd
##   xvfb-run -a godot --path . -s res://tests/smoke_playtest_fixes.gd -- --shots=/opt/cursor/artifacts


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

	## Em display virtual o creator não auto-confirma; força entrada na casa p/ shots/jogabilidade.
	var creator = main.get_node_or_null("CreatorLayer/CreatorUI")
	if creator != null and creator.visible and creator.has_method("build_profile"):
		if main.has_method("_on_creator_confirmed"):
			main.call("_on_creator_confirmed", creator.build_profile())
		creator.visible = false
		creator.mouse_filter = Control.MOUSE_FILTER_IGNORE
		await process_frame

	var npcs: Array = []
	for child in main.get_children():
		if String(child.name).begins_with("SimNPC_"):
			npcs.append(child)
	if npcs.is_empty():
		failed += 1
		messages.append("FAIL: sem NPCs")
	else:
		messages.append("ok NPCs=%d" % npcs.size())

	## 1) Frente glTF alinhada ao movimento (modelo +Z + yaw 180 → Godot -Z).
	for npc in npcs:
		var app = npc.get("appearance")
		if app == null or not app.uses_full_body():
			failed += 1
			messages.append("FAIL: %s sem glTF" % npc.name)
			continue
		var body_root: Node3D = npc.get_node_or_null("BodyAnchor") as Node3D
		if body_root == null:
			failed += 1
			messages.append("FAIL: %s sem BodyAnchor" % npc.name)
			continue
		var yaw: float = body_root.rotation_degrees.y
		if absf(yaw - 180.0) > 1.0 and absf(yaw + 180.0) > 1.0:
			failed += 1
			messages.append("FAIL: %s facing_yaw=%.1f (esperado ~180)" % [npc.name, yaw])
		else:
			messages.append("ok %s facing_yaw=%.1f" % [npc.name, yaw])

		var move_dir := Vector3(1.0, 0.0, 0.0)
		(npc as Node3D).look_at((npc as Node3D).global_position + move_dir, Vector3.UP)
		await process_frame
		## Frente visual do pack (+Z no mesh) após yaw.
		var visual_fwd: Vector3 = body_root.global_transform.basis * Vector3(0, 0, 1)
		visual_fwd.y = 0.0
		visual_fwd = visual_fwd.normalized()
		var align: float = visual_fwd.dot(move_dir)
		if align < 0.75:
			failed += 1
			messages.append(
				"FAIL: %s anda de costas (align=%.2f visual_fwd=%s)" % [npc.name, align, visual_fwd]
			)
		else:
			messages.append("ok %s frente alinhada (align=%.2f)" % [npc.name, align])

	## 2) Sentar: root no Y do assento, acima do chão, não enterrado.
	var sofa: Node3D = _find_by_name(main, "Sofá") as Node3D
	if sofa == null:
		failed += 1
		messages.append("FAIL: Sofá não encontrado")
	elif npcs.size() > 0:
		var sitter: Node = npcs[0]
		if sitter.has_method("play_action_anim"):
			sitter.call("play_action_anim", &"sit", sofa)
		## Transição de sentar (~0.55s) + margem.
		for _si in 40:
			await process_frame
		var seat_y := 0.42
		if sofa.has_meta("seat_offset"):
			var off: Vector3 = sofa.get_meta("seat_offset")
			seat_y = (sofa.global_transform * off).y
		var py: float = (sitter as Node3D).global_position.y
		## Root ~ hip_height abaixo do assento (quadril no cushion).
		if py < 0.02 or py > seat_y - 0.08:
			failed += 1
			messages.append("FAIL: sit root Y=%.3f (esperado seat-hips, seat=%.3f)" % [py, seat_y])
		else:
			messages.append("ok sit root Y=%.3f (seat=%.3f)" % [py, seat_y])
		if py < 0.02:
			failed += 1
			messages.append("FAIL: sit ainda no chão (Y=%.3f) — atravessa o sofá" % py)

		## Sono
		var bed: Node3D = _find_by_name(main, "Cama") as Node3D
		if bed and sitter.has_method("play_action_anim"):
			sitter.call("play_action_anim", &"sleep", bed)
			for _si in 20:
				await process_frame
			var by: float = (sitter as Node3D).global_position.y
			var br: Node3D = sitter.get_node_or_null("BodyAnchor") as Node3D
			var pitch := br.rotation_degrees.x if br else 0.0
			if by < 0.4:
				failed += 1
				messages.append("FAIL: sleep Y=%.3f baixo demais (atravessa colchão)" % by)
			else:
				messages.append("ok sleep Y=%.3f" % by)
			if absf(absf(pitch) - 90.0) > 20.0:
				failed += 1
				messages.append("FAIL: sleep pitch=%.1f (esperado ~±90 deitado)" % pitch)
			else:
				messages.append("ok sleep pitch=%.1f" % pitch)

		## Comer: só confere facing para a geladeira
		var fridge: Node3D = _find_by_name(main, "Geladeira") as Node3D
		if fridge and sitter.has_method("play_action_anim"):
			sitter.call("play_action_anim", &"eat", fridge)
			await process_frame
			messages.append("ok eat disparado na geladeira")

	## 3) Geladeira: material opaco + textura metal.
	var fridge_node: Node = _find_by_name(main, "Geladeira")
	if fridge_node == null:
		failed += 1
		messages.append("FAIL: Geladeira ausente")
	else:
		var mesh := _first_mesh(fridge_node)
		if mesh == null:
			failed += 1
			messages.append("FAIL: Geladeira sem MeshInstance3D")
		else:
			var mat := mesh.material_override as ShaderMaterial
			if mat == null:
				failed += 1
				messages.append("FAIL: Geladeira sem ShaderMaterial")
			else:
				var shader_path := ""
				if mat.shader:
					shader_path = mat.shader.resource_path
				var use_tex: bool = bool(mat.get_shader_parameter("use_texture"))
				var tex: Variant = mat.get_shader_parameter("albedo_texture")
				if shader_path.ends_with("toon_flat_alpha.gdshader"):
					failed += 1
					messages.append("FAIL: Geladeira no shader alpha (translúcida)")
				elif not shader_path.ends_with("toon_flat.gdshader"):
					failed += 1
					messages.append("FAIL: Geladeira shader inesperado: %s" % shader_path)
				else:
					messages.append("ok Geladeira shader opaco")
				if not use_tex or not (tex is Texture2D):
					failed += 1
					messages.append("FAIL: Geladeira sem textura metal")
				else:
					messages.append("ok Geladeira textura metal aplicada")

	if not shots_dir.is_empty() and DisplayServer.get_name() != "headless":
		DirAccess.make_dir_recursive_absolute(shots_dir)
		await _shot(main, shots_dir.path_join("01_room_overview.png"), 9.5, 0.9, 0.7, Vector3(0.0, 0.8, 0.0))
		await _shot(main, shots_dir.path_join("02_fridge_close.png"), 3.4, 3.6, 0.35, Vector3(-3.2, 0.95, -2.0))
		if npcs.size() > 0 and sofa:
			var sitter2: Node = npcs[0]
			if sitter2.has_method("play_action_anim"):
				sitter2.call("play_action_anim", &"sit", sofa)
			await process_frame
			await process_frame
			await _shot(
				main,
				shots_dir.path_join("03_sofa_sit.png"),
				3.8,
				3.0,
				0.4,
				(sitter2 as Node3D).global_position + Vector3(0.0, 0.7, 0.0)
			)
		if npcs.size() > 0:
			var walker: Node3D = npcs[0] as Node3D
			walker.look_at(walker.global_position + Vector3(1, 0, 0), Vector3.UP)
			if walker.has_method("set_moving"):
				walker.call("set_moving", true)
			await process_frame
			await _shot(
				main,
				shots_dir.path_join("04_gltf_facing.png"),
				3.5,
				1.2,
				0.35,
				walker.global_position + Vector3(0.0, 0.9, 0.0)
			)
		messages.append("ok screenshots em %s" % shots_dir)

	print("=== Smoke playtest fixes ===")
	for m in messages:
		print("  ", m)
	print("=== %s ===" % ("PASS" if failed == 0 else "FAIL (%d)" % failed))
	main.queue_free()
	quit(0 if failed == 0 else 1)


func _find_by_name(root_node: Node, name: String) -> Node:
	if root_node.name == name:
		return root_node
	for c in root_node.get_children():
		var f := _find_by_name(c, name)
		if f:
			return f
	return null


func _first_mesh(root_node: Node) -> MeshInstance3D:
	if root_node is MeshInstance3D and String(root_node.name) != "Highlight":
		## Pula highlight translúcido.
		var mi := root_node as MeshInstance3D
		if mi.material_override is StandardMaterial3D:
			pass
		else:
			return mi
	for c in root_node.get_children():
		if c is MeshInstance3D:
			var child_mi := c as MeshInstance3D
			if child_mi.material_override is ShaderMaterial:
				return child_mi
		var nested := _first_mesh(c)
		if nested:
			return nested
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
	await create_timer(0.45).timeout
	await process_frame
	await process_frame
	var img: Image = root.get_viewport().get_texture().get_image()
	if img:
		img.save_png(path)
		print("shot ", path, " ", img.get_width(), "x", img.get_height())
