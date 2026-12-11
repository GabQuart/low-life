extends RefCounted
## Testes unitários do NeedSystem (sem árvore de cena).


static func run() -> Dictionary:
	var passed := 0
	var failed := 0
	var messages: PackedStringArray = PackedStringArray()

	var hunger := NeedDef.new()
	hunger.id = &"hunger"
	hunger.display_name = "Fome"
	hunger.decay_per_game_hour = 10.0
	hunger.default_value = 50.0
	hunger.max_value = 100.0
	hunger.low_threshold = 25.0
	hunger.critical_threshold = 5.0

	var energy := NeedDef.new()
	energy.id = &"energy"
	energy.display_name = "Energia"
	energy.decay_per_game_hour = 5.0
	energy.default_value = 80.0
	energy.max_value = 100.0

	var system := NeedSystem.new()
	system.setup(&"test_sim", {&"hunger": hunger, &"energy": energy})

	if is_equal_approx(system.get_value(&"hunger"), 50.0):
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: valor inicial de fome esperado 50")

	system.tick_decay(1.0)
	if is_equal_approx(system.get_value(&"hunger"), 40.0) and is_equal_approx(system.get_value(&"energy"), 75.0):
		passed += 1
	else:
		failed += 1
		messages.append(
			"FAIL: decaimento 1h — hunger=%s energy=%s" % [system.get_value(&"hunger"), system.get_value(&"energy")]
		)

	system.apply_effects({"hunger": 30.0, "energy": 10.0})
	if is_equal_approx(system.get_value(&"hunger"), 70.0) and is_equal_approx(system.get_value(&"energy"), 85.0):
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: apply_effects não restaurou como esperado")

	system.set_value(&"hunger", 200.0)
	if is_equal_approx(system.get_value(&"hunger"), 100.0):
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: clamp máximo")

	system.set_value(&"hunger", 20.0)
	if system.is_low(&"hunger") and not system.is_critical(&"hunger"):
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: limiar low/critical")

	system.set_value(&"hunger", -10.0)
	if is_equal_approx(system.get_value(&"hunger"), 0.0):
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: clamp mínimo")

	return {"passed": passed, "failed": failed, "messages": messages}
