extends RefCounted
## Relógio e pacing de needs vêm de data/.


static func run(registry: Node = null) -> Dictionary:
	var passed := 0
	var failed := 0
	var messages: PackedStringArray = PackedStringArray()

	var tree := Engine.get_main_loop() as SceneTree
	var clock: Node = null
	if tree:
		clock = tree.root.get_node_or_null("GameClock")
	if clock == null:
		failed += 1
		messages.append("FAIL: GameClock autoload ausente")
		return {"passed": passed, "failed": failed, "messages": messages}

	if clock.has_method("reload_config"):
		clock.reload_config()

	var rate: float = float(clock.get("game_hours_per_real_second"))
	if rate > 0.0 and rate <= 0.2:
		passed += 1
		messages.append("ok game_hours_per_real_second=%.3f" % rate)
	else:
		failed += 1
		messages.append("FAIL: clock rate fora do pacing calmo (got %.3f)" % rate)

	if not FileAccess.file_exists("res://data/world/game_clock.json"):
		failed += 1
		messages.append("FAIL: data/world/game_clock.json ausente")
	else:
		passed += 1
		messages.append("ok game_clock.json presente")

	if registry != null:
		var hygiene: NeedDef = registry.get_need(&"hygiene")
		if hygiene != null and hygiene.decay_per_game_hour <= 1.5 and hygiene.default_value >= 80.0:
			passed += 1
			messages.append("ok hygiene lenta + default alto")
		else:
			failed += 1
			messages.append("FAIL: hygiene pacing")

	return {"passed": passed, "failed": failed, "messages": messages}
