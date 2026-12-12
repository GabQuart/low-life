extends RefCounted
## Garante que os JSON de dados carregam defs válidas.


static func run(registry: Node = null) -> Dictionary:
	var passed := 0
	var failed := 0
	var messages: PackedStringArray = PackedStringArray()

	if registry == null:
		failed += 1
		messages.append("FAIL: registry nulo")
		return {"passed": passed, "failed": failed, "messages": messages}

	if registry.need_defs.size() >= 5:
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: esperava ≥5 necessidades, got %d" % registry.need_defs.size())

	if registry.interaction_defs.size() >= 5:
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: esperava ≥5 interações, got %d" % registry.interaction_defs.size())

	var hunger: NeedDef = registry.get_need(&"hunger")
	if hunger != null and hunger.decay_per_game_hour > 0.0:
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: NeedDef hunger inválido")

	var eat: InteractionDef = registry.get_interaction(&"eat")
	if eat != null and eat.need_effects.has("hunger"):
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: InteractionDef eat inválido")

	var tags := PackedStringArray(["fridge"])
	var found: Array = registry.find_interactions_for_tags(tags)
	if found.size() >= 1 and found[0].id == &"eat":
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: find_interactions_for_tags(fridge)")

	if registry.trait_defs.size() >= 5 and registry.get_trait(&"extrovertido") != null:
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: traços não carregados")

	if registry.hair_styles.size() >= 1 and registry.outfits.size() >= 1:
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: appearance.json não carregado")

	return {"passed": passed, "failed": failed, "messages": messages}
