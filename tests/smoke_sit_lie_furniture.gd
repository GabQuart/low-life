extends SceneTree
## Smoke: sentar (sofá/cadeira/mesa) + deitar na cama — screenshots side/front/top.
##   xvfb-run -a godot --path . -s res://tests/smoke_sit_lie_furniture.gd -- --shots=/opt/cursor/artifacts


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
		main.call("_on_creator_confirmed", creator.build_profile())
		creator.visible = false
		creator.mouse_filter = Control.MOUSE_FILTER_IGNORE
		await process_frame

	_disable_brains(main)
	_hide_hud(main)

	var npc: Node = null
	for child in main.get_children():
		if String(child.name).begins_with("SimNPC_"):
			npc = child
			break
	if npc == null:
		failed += 1
		messages.append("FAIL: sem NPC")
		print("=== FAIL ===")
		quit(1)
		return
	messages.append("ok NPC=%s" % npc.name)

	if not shots_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(shots_dir)

	## —— Sentar: sofá, cadeira, mesa ——
	for item in [
		{"name": "Sofá", "prefix": "20_sofa", "max_sink": 0.12},
		{"name": "Cadeira", "prefix": "21_chair", "max_sink": 0.12},
		{"name": "Mesa", "prefix": "22_table", "max_sink": 0.12},
	]:
		var prop: Node3D = _find(main, item["name"]) as Node3D
		if prop == null:
			failed += 1
			messages.append("FAIL: %s ausente" % item["name"])
			continue
		await _reset_npc(npc)
		## Parte de frente do móvel (como após approach) para exercitar a transição.
		if prop.has_method("get_interaction_point"):
			(npc as Node3D).global_position = prop.call("get_interaction_point")
			(npc as Node3D).global_position.y = 0.0
		npc.call("play_action_anim", &"sit", prop)
		for _k in 50:
			await process_frame
		var seat := _seat_world(prop)
		var hips_pos := _hips_pos(npc)
		var dy := hips_pos.y - seat.y
		var d_xz := Vector2(hips_pos.x - seat.x, hips_pos.z - seat.z).length()
		if absf(dy) <= 0.12:
			messages.append("ok %s hipsΔy=%.3f" % [item["name"], dy])
		else:
			failed += 1
			messages.append("FAIL: %s hipsΔy=%.3f (afundado/flutuando)" % [item["name"], dy])
		if d_xz <= 0.14:
			messages.append("ok %s hipsΔxz=%.3f" % [item["name"], d_xz])
		else:
			failed += 1
			messages.append("FAIL: %s hips fora do assento xzΔ=%.3f" % [item["name"], d_xz])
		## AABB do tronco não deve ficar todo abaixo do assento.
		if npc.has_method("compute_mesh_aabb"):
			var aabb: AABB = npc.call("compute_mesh_aabb")
			var mid := aabb.position.y + aabb.size.y * 0.55
			if mid < seat.y - 0.05:
				failed += 1
				messages.append("FAIL: %s corpo afundado mid=%.3f seat=%.3f" % [item["name"], mid, seat.y])
			else:
				messages.append("ok %s corpo visível mid=%.3f" % [item["name"], mid])
		if not shots_dir.is_empty() and DisplayServer.get_name() != "headless":
			_hide_prop_highlights(main)
			var focus: Vector3 = seat + Vector3(0.0, 0.4, 0.0)
			## Orbit yaw: 0 = +Z, π/2 = +X. Escolhe ângulos que mantêm a câmera dentro do cômodo.
			var cams := _sit_camera_angles(prop, focus)
			await _shot(main, shots_dir.path_join("%s_side.png" % item["prefix"]), cams["side_dist"], cams["side_yaw"], 0.4, focus)
			await _shot(main, shots_dir.path_join("%s_front.png" % item["prefix"]), cams["front_dist"], cams["front_yaw"], 0.42, focus)
			await _shot(
				main,
				shots_dir.path_join("%s_three_quarter.png" % item["prefix"]),
				cams["tq_dist"],
				cams["tq_yaw"],
				0.5,
				focus
			)

	## —— Deitar na cama ——
	var bed: Node3D = _find(main, "Cama") as Node3D
	if bed == null:
		failed += 1
		messages.append("FAIL: Cama ausente")
	else:
		await _reset_npc(npc)
		npc.call("play_action_anim", &"sleep", bed)
		for _k in 30:
			await process_frame
		var mattress := _sleep_world(bed)
		var br: Node3D = npc.get_node_or_null("BodyAnchor") as Node3D
		var pitch := br.rotation_degrees.x if br else 0.0
		if absf(absf(pitch) - 90.0) <= 15.0:
			messages.append("ok lie pitch=%.1f" % pitch)
		else:
			failed += 1
			messages.append("FAIL: lie pitch=%.1f (esperado ~±90)" % pitch)
		if npc.has_method("compute_mesh_aabb"):
			var aabb2: AABB = npc.call("compute_mesh_aabb")
			var bottom := aabb2.position.y
			var top := aabb2.position.y + aabb2.size.y
			## Costas no colchão: bottom perto do mattress; personagem horizontal → height pequena em Y.
			if absf(bottom - mattress.y) <= 0.15:
				messages.append("ok lie bottom=%.3f ~ mattress=%.3f" % [bottom, mattress.y])
			else:
				failed += 1
				messages.append("FAIL: lie bottom=%.3f mattress=%.3f" % [bottom, mattress.y])
			## Em pé ~1.5; deitado a “altura” AABB é a espessura do tronco (~0.4–0.7).
			if aabb2.size.y < 0.75:
				messages.append("ok lie horizontal size.y=%.3f" % aabb2.size.y)
			else:
				failed += 1
				messages.append("FAIL: ainda vertical size.y=%.3f" % aabb2.size.y)
			if top > mattress.y + 0.9:
				## Em pé na cama teria topo alto.
				failed += 1
				messages.append("FAIL: parece em pé na cama top=%.3f" % top)
		var anim = npc.get("animator")
		var lying := false
		if anim and anim.get("skeleton_pose"):
			var sp = anim.get("skeleton_pose")
			lying = str(sp.call("current_pose_id")).begins_with("lie")
		if lying:
			messages.append("ok skeleton lie")
		else:
			failed += 1
			messages.append("FAIL: skeleton não em lie")

		if not shots_dir.is_empty() and DisplayServer.get_name() != "headless":
			_hide_prop_highlights(main)
			var lie_focus := (npc as Node3D).global_position + Vector3(0.0, 0.45, 0.0)
			if npc.has_method("compute_mesh_aabb"):
				var laabb: AABB = npc.call("compute_mesh_aabb")
				lie_focus = laabb.get_center()
			## Lateral de dentro do cômodo (yaw negativo → câmera em −X; cama fica perto da parede +X).
			await _shot(main, shots_dir.path_join("23_bed_side.png"), 5.0, -1.35, 0.38, lie_focus)
			## Vista de cima (também de dentro).
			await _shot(main, shots_dir.path_join("24_bed_top.png"), 6.0, -0.55, 1.15, lie_focus)

		## Acordar: volta ao chão/XZ pré-pose, pitch 0 (não fica em pé dentro da cama).
		var bed_xz := Vector2(bed.global_position.x, bed.global_position.z)
		npc.call("stop_action_anim")
		for _m in 40:
			await process_frame
		var after_y: float = (npc as Node3D).global_position.y
		var after_xz := Vector2((npc as Node3D).global_position.x, (npc as Node3D).global_position.z)
		var br2: Node3D = npc.get_node_or_null("BodyAnchor") as Node3D
		var pitch2 := br2.rotation_degrees.x if br2 else 999.0
		var away := after_xz.distance_to(bed_xz)
		if absf(after_y) <= 0.08 and absf(pitch2) <= 5.0 and away >= 0.55:
			messages.append("ok acordou Y=%.3f pitch=%.1f dist_cama=%.2f" % [after_y, pitch2, away])
		else:
			failed += 1
			messages.append("FAIL: acordar Y=%.3f pitch=%.1f dist_cama=%.2f" % [after_y, pitch2, away])
		if not shots_dir.is_empty() and DisplayServer.get_name() != "headless":
			## ¾ de dentro do cômodo (evitar parede +X atrás da cama).
			var wake_focus := (npc as Node3D).global_position + Vector3(0.0, 0.85, 0.0)
			await _shot(main, shots_dir.path_join("25_after_wake.png"), 5.5, -0.95, 0.48, wake_focus)
			messages.append("ok screenshots em %s" % shots_dir)

	print("=== Smoke sit/lie furniture ===")
	for m in messages:
		print("  ", m)
	print("=== %s ===" % ("PASS" if failed == 0 else "FAIL (%d)" % failed))
	main.queue_free()
	quit(0 if failed == 0 else 1)


func _reset_npc(npc: Node) -> void:
	## Não usa stop_action_anim (agenda idle em 0.45s e cancela o sit seguinte).
	var anim = npc.get("animator")
	if anim != null:
		if anim.has_method("_end_skeleton_pose"):
			anim.call("_end_skeleton_pose", false)
		if bool(anim.get("_posed")) and anim.has_method("_clear_pose"):
			anim.call("_clear_pose")
		elif anim.has_method("play_idle"):
			anim.call("play_idle")
	if "_busy" in npc:
		npc.set("_busy", false)
	(npc as Node3D).global_position.y = 0.0
	var br: Node3D = npc.get_node_or_null("BodyAnchor") as Node3D
	if br:
		var yaw := 180.0
		if npc.get("art_params") is Dictionary and npc.get("art_params").has("facing_yaw_degrees"):
			yaw = float(npc.get("art_params")["facing_yaw_degrees"])
		br.rotation_degrees = Vector3(0.0, yaw, 0.0)
		br.position.x = 0.0
		br.position.z = 0.0
	if npc.has_method("snap_feet_to_floor"):
		npc.call("snap_feet_to_floor", 0.0)
	for _i in 3:
		await Engine.get_main_loop().process_frame


func _disable_brains(main: Node) -> void:
	for child in main.get_children():
		if child.get("brain") != null:
			child.get("brain").enabled = false
			child.set("_executing", false)
			child.set("_has_move_target", false)


func _hide_hud(main: Node) -> void:
	for child in main.get_children():
		var n := String(child.name)
		if n == "HUD" or n == "SocialLayer" or n == "CreatorLayer":
			if "visible" in child:
				child.visible = false


func _seat_world(prop: Node3D) -> Vector3:
	var off := Vector3(0, 0.45, 0)
	if prop.has_meta("seat_offset"):
		off = prop.get_meta("seat_offset")
	elif "seat_offset" in prop:
		off = prop.seat_offset
	return prop.global_transform * off


func _sleep_world(prop: Node3D) -> Vector3:
	var off := Vector3(0, 0.56, 0)
	if prop.has_meta("sleep_offset"):
		off = prop.get_meta("sleep_offset")
	elif "sleep_offset" in prop:
		off = prop.sleep_offset
	return prop.global_transform * off


func _hips_y(npc: Node) -> float:
	return _hips_pos(npc).y


func _hips_pos(npc: Node) -> Vector3:
	var anim = npc.get("animator")
	if anim and anim.has_method("_get_hips_world_pos"):
		return anim.call("_get_hips_world_pos") as Vector3
	return (npc as Node3D).global_position


func _find(n: Node, name: String) -> Node:
	if n.name == name:
		return n
	for c in n.get_children():
		var f := _find(c, name)
		if f:
			return f
	return null


func _sit_camera_angles(prop: Node3D, focus: Vector3) -> Dictionary:
	## Prefere câmera do lado de dentro do cômodo (paredes em |x|=4, |z|=3.5).
	var facing := Vector3(0, 0, -1)
	if prop.has_meta("seat_facing"):
		facing = prop.get_meta("seat_facing") as Vector3
	elif "seat_facing" in prop:
		facing = prop.seat_facing
	var world_fwd := (prop.global_transform.basis * facing)
	world_fwd.y = 0.0
	if world_fwd.length_squared() < 0.01:
		world_fwd = Vector3(0, 0, -1)
	world_fwd = world_fwd.normalized()
	## Frente = olhar a face (câmera ao longo de seat_facing).
	var front_yaw := atan2(world_fwd.x, world_fwd.z)
	var side_yaw := _yaw_inside_room(focus, front_yaw + PI * 0.5, 3.4)
	var tq_yaw := _yaw_inside_room(focus, front_yaw + PI * 0.32, 3.6)
	return {
		"side_yaw": side_yaw,
		"side_dist": 3.4,
		"front_yaw": front_yaw,
		"front_dist": 3.5,
		"tq_yaw": tq_yaw,
		"tq_dist": 3.6,
	}


func _yaw_inside_room(focus: Vector3, yaw: float, dist: float) -> float:
	var pitch := 0.45
	for candidate in [yaw, yaw + PI, yaw - PI * 0.5, yaw + PI * 0.5]:
		var pos := focus + Vector3(
			dist * cos(pitch) * sin(candidate),
			dist * sin(pitch),
			dist * cos(pitch) * cos(candidate)
		)
		if absf(pos.x) <= 3.5 and absf(pos.z) <= 3.15:
			return candidate
	return yaw


func _hide_prop_highlights(main: Node) -> void:
	for n in main.find_children("*", "Node3D", true, false):
		if n.get("highlight") is MeshInstance3D:
			(n.get("highlight") as MeshInstance3D).visible = false


func _shot(main: Node, path: String, distance: float, yaw: float, pitch: float, focus: Vector3) -> void:
	var orbit = main.get_node_or_null("OrbitCamera")
	if orbit == null:
		return
	orbit.min_distance = minf(float(orbit.min_distance), distance)
	orbit.max_distance = maxf(float(orbit.max_distance), distance)
	orbit.distance = distance
	orbit.yaw = yaw
	orbit.min_pitch = minf(float(orbit.min_pitch), pitch)
	orbit.max_pitch = maxf(float(orbit.max_pitch), pitch)
	orbit.pitch = pitch
	if orbit.has_method("set_focus_point"):
		orbit.call("set_focus_point", focus)
	## Força atualização imediata (sem esperar lerp de target).
	if orbit.has_method("_update_camera"):
		orbit.call("_update_camera")
	await create_timer(0.55).timeout
	await process_frame
	await process_frame
	var img: Image = root.get_viewport().get_texture().get_image()
	if img:
		img.save_png(path)
		print("shot ", path)
