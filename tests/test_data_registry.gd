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
	var energy: NeedDef = registry.get_need(&"energy")
	var fun: NeedDef = registry.get_need(&"fun")
	var social: NeedDef = registry.get_need(&"social")
	if hunger != null and hunger.decay_per_game_hour > 0.0 and hunger.decay_per_game_hour <= 3.0:
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: hunger decay deve ser lento (≤3/h); got %s" % [
			hunger.decay_per_game_hour if hunger else "null"
		])

	if (
		hunger != null and energy != null and fun != null and social != null
		and hunger.decay_per_game_hour < fun.decay_per_game_hour
		and energy.decay_per_game_hour < social.decay_per_game_hour
		and hunger.default_value >= 80.0
		and energy.default_value >= 80.0
		and fun.default_value >= 75.0
		and social.default_value >= 75.0
	):
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: pacing needs — fome/energia mais lentas e defaults altos")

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
