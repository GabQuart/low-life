extends RefCounted
## Testes da Utility AI: scoring, idle-only, whim e override pela fila.


class FakeInteractable extends Node3D:
	var object_tags: PackedStringArray = PackedStringArray()
	var _interactions: Array[InteractionDef] = []

	func setup(tags: PackedStringArray, interactions: Array[InteractionDef]) -> void:
		object_tags = tags
		_interactions = interactions
		add_to_group("interactables")

	func get_available_interactions() -> Array[InteractionDef]:
		return _interactions

	func get_interaction_point() -> Vector3:
		return global_position


static func run(registry: Node = null) -> Dictionary:
	var passed := 0
	var failed := 0
	var messages: PackedStringArray = PackedStringArray()

	if registry == null:
		failed += 1
		messages.append("FAIL: registry nulo")
		return {"passed": passed, "failed": failed, "messages": messages}

	var hunger := NeedDef.new()
	hunger.id = &"hunger"
	hunger.decay_per_game_hour = 8.0
	hunger.default_value = 20.0
	hunger.max_value = 100.0
	hunger.low_threshold = 25.0
	hunger.critical_threshold = 5.0

	var energy := NeedDef.new()
	energy.id = &"energy"
	energy.decay_per_game_hour = 6.0
	energy.default_value = 80.0
	energy.max_value = 100.0
	energy.low_threshold = 20.0
	energy.critical_threshold = 5.0

	var fun := NeedDef.new()
	fun.id = &"fun"
	fun.decay_per_game_hour = 5.0
	fun.default_value = 70.0
	fun.max_value = 100.0
	fun.low_threshold = 25.0

	var needs := NeedSystem.new()
	needs.setup(&"npc", {&"hunger": hunger, &"energy": energy, &"fun": fun})

	var traits := TraitSet.new()
	traits.set_from_ids(["preguicoso"], registry.trait_defs)

	var eat: InteractionDef = registry.get_interaction(&"eat")
	var sleep: InteractionDef = registry.get_interaction(&"sleep")
	var watch: InteractionDef = registry.get_interaction(&"watch_tv")
	if eat == null or sleep == null or watch == null:
		failed += 1
		messages.append("FAIL: interações do registry ausentes")
		return {"passed": passed, "failed": failed, "messages": messages}

	var brain := UtilityBrain.new()
	brain.setup(&"npc", 42)
	brain.decision_interval = 0.5

	var eat_score := brain.score_action(eat, needs, traits, null)
	var sleep_score := brain.score_action(sleep, needs, traits, null)
	if eat_score > sleep_score:
		passed += 1
	else:
		failed += 1
		messages.append(
			"FAIL: com fome baixa, eat (%.2f) deveria > sleep (%.2f)" % [eat_score, sleep_score]
		)

	needs.set_value(&"hunger", 90.0)
	needs.set_value(&"energy", 15.0)
	var eat2 := brain.score_action(eat, needs, traits, null)
	var sleep2 := brain.score_action(sleep, needs, traits, null)
	## Preguiçoso pesa energy; energia baixa → sleep deve ganhar.
	if sleep2 > eat2:
		passed += 1
	else:
		failed += 1
		messages.append(
			"FAIL: energia baixa + preguiçoso — sleep (%.2f) deveria > eat (%.2f)" % [sleep2, eat2]
		)

	var fridge := FakeInteractable.new()
	fridge.setup(PackedStringArray(["fridge"]), [eat] as Array[InteractionDef])
	var bed := FakeInteractable.new()
	bed.setup(PackedStringArray(["bed"]), [sleep] as Array[InteractionDef])
	var tv := FakeInteractable.new()
	tv.setup(PackedStringArray(["tv"]), [watch] as Array[InteractionDef])
	var interactables: Array = [fridge, bed, tv]

	needs.set_value(&"hunger", 18.0)
	needs.set_value(&"energy", 85.0)
	var candidates := brain.evaluate_candidates(needs, traits, interactables)
	if candidates.size() >= 2:
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: evaluate_candidates retornou poucos candidatos (%d)" % candidates.size())

	var queue := ActionQueue.new()
	queue.setup(&"npc")
	## Com fila ocupada, tick não decide.
	queue.enqueue(QueuedAction.new(eat, fridge))
	brain._cooldown = 0.0
	var blocked := brain.tick(1.0, needs, traits, queue, interactables)
	if blocked == null:
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: brain deveria ceder quando a fila tem ações")

	queue.clear()
	brain._cooldown = 0.0
	var choice := brain.tick(1.0, needs, traits, queue, interactables)
	if choice != null and choice.interaction != null and choice.score > 0.0:
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: tick idle deveria escolher uma ação")

	## Espontaneidade: criativo tem whim bias em tv; força whim via chance alta.
	var creative := TraitSet.new()
	creative.set_from_ids(["criativo"], registry.trait_defs)
	var whim_brain := UtilityBrain.new()
	whim_brain.setup(&"npc", 7)
	## Força caminho de whim: baixa BASE via monkey — testamos _pick_whim direto.
	var whim_candidates := whim_brain.evaluate_candidates(needs, creative, interactables)
	var whim := whim_brain._pick_whim(whim_candidates, creative)
	if whim != null and whim.interaction != null:
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: _pick_whim deveria retornar candidato")

	## Decay multiplier de traço.
	needs.set_decay_multipliers({"hunger": 2.0})
	needs.set_value(&"hunger", 50.0)
	needs.tick_decay(1.0)
	if is_equal_approx(needs.get_value(&"hunger"), 50.0 - hunger.decay_per_game_hour * 2.0):
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: decay_multipliers não aplicado")

	fridge.free()
	bed.free()
	tv.free()

	return {"passed": passed, "failed": failed, "messages": messages}
