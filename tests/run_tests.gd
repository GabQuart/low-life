extends SceneTree
## Runner headless sem GUT.
## Motivo: evita addon externo no protótipo; NeedSystem/ActionQueue são RefCounted
## puros e testáveis com `godot --headless -s`.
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
		["NeedSystem", load("res://tests/test_need_system.gd"), false],
		["ActionQueue", load("res://tests/test_action_queue.gd"), false],
		["DataRegistry", load("res://tests/test_data_registry.gd"), true],
		["Need+Action integration", load("res://tests/test_need_action_integration.gd"), true],
		["Creator+Traits", load("res://tests/test_creator_and_traits.gd"), true],
		["UtilityBrain", load("res://tests/test_utility_brain.gd"), true],
	]

	var total_passed := 0
	var total_failed := 0

	for suite in suites:
		var suite_name: String = suite[0]
		var script: GDScript = suite[1]
		var needs_registry: bool = suite[2]
		var result: Dictionary
		if needs_registry:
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
