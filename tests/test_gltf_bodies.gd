extends RefCounted
## Os 4 glTF de personagem completo entram no catálogo e carregam no Godot.


static func run(registry: Node = null) -> Dictionary:
	var passed := 0
	var failed := 0
	var messages: PackedStringArray = PackedStringArray()

	if registry == null:
		return {"passed": 0, "failed": 1, "messages": PackedStringArray(["FAIL: registry nulo"])}

	var expected := [
		&"body_female_1",
		&"body_female_2",
		&"body_male_1",
		&"body_male_2",
	]
	var full: Array[StringName] = registry.full_body_ids()
	if full.size() >= 4:
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: esperava ≥4 bodies; got %d %s" % [full.size(), str(full)])

	for id in expected:
		if registry.bodies.has(id):
			passed += 1
		else:
			failed += 1
			messages.append("FAIL: body ausente no registry: %s" % id)
		var def: Dictionary = registry.get_body(id)
		var path := str(def.get("mesh_path", ""))
		if path.ends_with(".gltf") and (FileAccess.file_exists(path) or ResourceLoader.exists(path)):
			passed += 1
		else:
			failed += 1
			messages.append("FAIL: mesh_path inválido para %s (%s)" % [id, path])
		var packed: PackedScene = load(path) as PackedScene
		if packed != null:
			passed += 1
			var inst := packed.instantiate()
			if inst != null:
				var player := _find_anim(inst)
				if player != null:
					passed += 1
					var has_idle := false
					var has_walk := false
					for lib_name in player.get_animation_library_list():
						var lib: AnimationLibrary = player.get_animation_library(lib_name)
						for anim_name in lib.get_animation_list():
							var n := String(anim_name)
							if n == "Idle" or n.ends_with("/Idle"):
								has_idle = true
							if n == "Walk" or n.ends_with("/Walk"):
								has_walk = true
					if has_idle and has_walk:
						passed += 1
					else:
						failed += 1
						messages.append("FAIL: %s sem Idle/Walk no AnimationPlayer" % id)
				else:
					failed += 1
					messages.append("FAIL: %s sem AnimationPlayer" % id)
				inst.free()
			else:
				failed += 1
				messages.append("FAIL: instantiate nulo %s" % id)
		else:
			failed += 2
			messages.append("FAIL: PackedScene nulo para %s" % id)

	## Gerador com seed fixa que tende a body completo.
	var gen := CharacterGenerator.new()
	var found_full := false
	for i in 40:
		var p := gen.generate(9000 + i, registry)
		if p.appearance.uses_full_body():
			found_full = true
			break
	if found_full:
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: gerador não escolheu body completo em 40 seeds")

	if registry.bodies.has(CharacterAppearance.BODY_PRIMITIVE):
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: body_primitive deveria permanecer como fallback")

	return {"passed": passed, "failed": failed, "messages": messages}


static func _find_anim(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child in node.get_children():
		var found := _find_anim(child)
		if found:
			return found
	return null
