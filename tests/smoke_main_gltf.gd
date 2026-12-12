extends SceneTree
## Smoke da cena Main: NPCs com body glTF texturizado + animações de ação tocando.
## Uso: godot --headless --path . -s res://tests/smoke_main_gltf.gd
## Evita tipar ChibiCharacter neste arquivo: com `-s` a compilação ocorre antes dos autoloads.


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var failed := 0
	var messages: PackedStringArray = PackedStringArray()

	var packed: PackedScene = load("res://scenes/boot/Main.tscn") as PackedScene
	if packed == null:
		printerr("FAIL: Main.tscn não carrega")
		quit(1)
		return

	var main: Node = packed.instantiate()
	root.add_child(main)
	## Creator headless auto-confirma no _ready; aguarda frames + physics.
	for _i in 12:
		await process_frame
		await physics_frame

	var npcs: Array = []
	for child in main.get_children():
		if String(child.name).begins_with("SimNPC_"):
			npcs.append(child)
	if npcs.is_empty():
		failed += 1
		messages.append("FAIL: nenhum SimNPC_* na cena")
	else:
		messages.append("ok NPCs na cena: %d" % npcs.size())

	var textured_count := 0
	var anim_ok := 0
	for npc in npcs:
		if not (npc is CharacterBody3D):
			failed += 1
			messages.append("FAIL: %s não é CharacterBody3D" % npc.name)
			continue
		var appearance = npc.get("appearance")
		if appearance == null or not appearance.uses_full_body():
			failed += 1
			var bid: String = "?"
			if appearance != null:
				bid = String(appearance.body_id)
			messages.append("FAIL: %s sem body glTF (body_id=%s)" % [npc.name, bid])
			continue
		messages.append("ok %s body_id=%s" % [npc.name, String(appearance.body_id)])

		var body_anchor: Node3D = npc.get_node_or_null("BodyAnchor") as Node3D
		if body_anchor == null or body_anchor.get_child_count() == 0:
			failed += 1
			messages.append("FAIL: %s sem instância glTF em BodyAnchor" % npc.name)
			continue

		var mesh_tex := _count_textured_meshes(body_anchor)
		if mesh_tex <= 0:
			failed += 1
			messages.append("FAIL: %s glTF sem mesh texturizado" % npc.name)
		else:
			textured_count += 1
			messages.append("ok %s meshes texturizados=%d" % [npc.name, mesh_tex])

		if npc.has_method("play_action_anim"):
			npc.call("play_action_anim", &"eat", null)
		await process_frame
		await process_frame
		if not _is_any_anim_playing(npc):
			failed += 1
			messages.append("FAIL: %s play_action_anim(eat) não tocou AnimationPlayer" % npc.name)
		else:
			anim_ok += 1
			messages.append("ok %s animação de ação tocando" % npc.name)

		if npc.has_method("play_action_anim"):
			npc.call("play_action_anim", &"sleep", null)
		await process_frame
		if not _is_any_anim_playing(npc):
			failed += 1
			messages.append("FAIL: %s sleep sem animação" % npc.name)
		else:
			messages.append("ok %s sleep tocando" % npc.name)

	if npcs.size() > 0 and textured_count < npcs.size():
		failed += 1
		messages.append("FAIL: esperava todos NPCs texturizados; got %d/%d" % [textured_count, npcs.size()])
	if npcs.size() > 0 and anim_ok < npcs.size():
		failed += 1
		messages.append("FAIL: esperava animações em todos NPCs; got %d/%d" % [anim_ok, npcs.size()])

	print("=== Smoke Main glTF/anims ===")
	for m in messages:
		print("  ", m)
	print("=== %s ===" % ("PASS" if failed == 0 else "FAIL (%d)" % failed))
	main.queue_free()
	quit(0 if failed == 0 else 1)


func _count_textured_meshes(root_node: Node) -> int:
	var count := 0
	var stack: Array = [root_node]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			if mi.mesh == null:
				continue
			var mat: Material = mi.get_active_material(0)
			if mat == null:
				mat = mi.material_override
			if _material_has_albedo_texture(mat):
				count += 1
	return count


func _material_has_albedo_texture(mat: Material) -> bool:
	if mat == null:
		return false
	if mat is StandardMaterial3D:
		return (mat as StandardMaterial3D).albedo_texture != null
	if mat is BaseMaterial3D:
		return (mat as BaseMaterial3D).albedo_texture != null
	if mat is ShaderMaterial:
		var sh := mat as ShaderMaterial
		for key in ["albedo_texture", "texture_albedo", "base_texture", "diffuse_texture"]:
			var v: Variant = sh.get_shader_parameter(key)
			if v is Texture2D:
				return true
	return false


func _is_any_anim_playing(root_node: Node) -> bool:
	var stack: Array = [root_node]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		if n is AnimationPlayer and (n as AnimationPlayer).is_playing():
			return true
	return false
