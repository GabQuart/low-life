extends SceneTree
## Runner headless sem GUT.
## Motivo: evita addon externo no protótipo; NeedSystem/ActionQueue são RefCounted
## puros e testáveis com `godot --headless -s`. Suites async usam physics_frame.
##
## Uso:
##   godot --headless --path . -s res://tests/run_tests.gd


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	# Em modo `-s`, autoloads existem como nós em /root, mas o nome global
	# pode não estar visível na compilação deste SceneTree script.
	var registry: Node = root.get_node_or_null("DataRegistry")
	if registry == null:
		printerr("DataRegistry autoload não encontrado em /root")
		quit(1)
		return
	if registry.need_defs.is_empty():
		registry.reload()

	print("=== Low Life — testes headless ===")
	var suites: Array = [
		["NeedSystem", load("res://tests/test_need_system.gd"), "sync", false],
		["ActionQueue", load("res://tests/test_action_queue.gd"), "sync", false],
		["DataRegistry", load("res://tests/test_data_registry.gd"), "sync", true],
		["Need+Action integration", load("res://tests/test_need_action_integration.gd"), "sync", true],
		["Creator+Traits", load("res://tests/test_creator_and_traits.gd"), "sync", true],
		["UtilityBrain", load("res://tests/test_utility_brain.gd"), "sync", true],
		["CharacterGenerator", load("res://tests/test_character_generator.gd"), "sync", true],
		["AssetCatalog", load("res://tests/test_asset_catalog.gd"), "sync", true],
		["ActionAnimMap", load("res://tests/test_action_anim_map.gd"), "sync", true],
		["GltfBodies", load("res://tests/test_gltf_bodies.gd"), "sync", true],
		["Facing+Action E2E", load("res://tests/test_facing_and_action_e2e.gd"), "async", true],
		["ArtPalette", load("res://tests/test_art_palette.gd"), "sync", false],
		["GameClockConfig", load("res://tests/test_game_clock_config.gd"), "sync", true],
		["SocialSystem", load("res://tests/test_social_system.gd"), "sync", true],
		["ProceduralSit", load("res://tests/test_procedural_sit.gd"), "sync", false],
		["ProceduralLie", load("res://tests/test_procedural_lie.gd"), "sync", false],
		["SitHipHeight", load("res://tests/test_sit_hip_height.gd"), "async", true],
		["GltfGround", load("res://tests/test_gltf_ground.gd"), "async", true],
	]

	var total_passed := 0
	var total_failed := 0

	for suite in suites:
		var suite_name: String = suite[0]
		var script: GDScript = suite[1]
		var mode: String = suite[2]
		var needs_registry: bool = suite[3]
		var result: Dictionary
		if mode == "async":
			result = await script.call("run_async", registry, self)
		elif needs_registry:
			result = script.call("run", registry)
		else:
			result = script.call("run")
		var p: int = int(result.get("passed", 0))
		var f: int = int(result.get("failed", 0))
		total_passed += p
		total_failed += f
		print("[%s] %d ok, %d falha(s)" % [suite_name, p, f])
		for msg in result.get("messages", []):
			print("  ", msg)

	print("=== Total: %d ok, %d falha(s) ===" % [total_passed, total_failed])
	quit(0 if total_failed == 0 else 1)
