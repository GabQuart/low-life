extends RefCounted
## Testes da lógica social: relacionamento, afinidade, cooldown, níveis, serialização.


static func run(registry: Node = null) -> Dictionary:
	var passed := 0
	var failed := 0
	var messages: PackedStringArray = PackedStringArray()

	if registry == null:
		failed += 1
		messages.append("FAIL: registry nulo")
		return {"passed": passed, "failed": failed, "messages": messages}

	## --- Dados carregados ---
	if registry.topic_defs.size() >= 8:
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: esperava ≥8 tópicos, got %d" % registry.topic_defs.size())

	if registry.friendship_config != null and registry.friendship_config.levels.size() >= 4:
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: friendship levels ausentes")

	var jokes: TopicDef = registry.get_topic(&"jokes")
	var flirt: TopicDef = registry.get_topic(&"flirt")
	if jokes != null and flirt != null and jokes.lines_good.size() > 0:
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: tópicos jokes/flirt inválidos")

	## --- Pair key canônica ---
	var key_ab := RelationshipStore.pair_key(&"a", &"b")
	var key_ba := RelationshipStore.pair_key(&"b", &"a")
	if key_ab == key_ba and key_ab == "a|b":
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: pair_key não canônica (%s vs %s)" % [key_ab, key_ba])

	## --- Store: valor, níveis, add ---
	var store := RelationshipStore.new()
	store.setup(registry.friendship_config)
	store.ensure_pair(&"sim_a", &"sim_b")
	if is_equal_approx(store.get_value(&"sim_a", &"sim_b"), 0.0):
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: valor inicial deveria ser 0")

	if store.get_level_id(&"sim_a", &"sim_b") == &"unknown":
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: nível inicial Desconhecido")

	var change := store.add_friendship(&"sim_a", &"sim_b", 12.0, 10.0)
	if store.get_level_id(&"sim_a", &"sim_b") == &"acquaintance" and bool(change.get("changed_level", false)):
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: 12 pts deveria virar Conhecido")

	store.add_friendship(&"sim_a", &"sim_b", 30.0, 11.0)
	if store.get_level_id(&"sim_a", &"sim_b") == &"friend":
		passed += 1
	else:
		failed += 1
		messages.append(
			"FAIL: esperava Amigo, got %s (val=%.1f)"
			% [String(store.get_level_id(&"sim_a", &"sim_b")), store.get_value(&"sim_a", &"sim_b")]
		)

	store.set_value(&"sim_a", &"sim_b", 75.0, 12.0)
	if store.get_level_id(&"sim_a", &"sim_b") == &"best_friend":
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: 75 pts deveria ser Melhor amigo")

	## --- Cooldown ---
	store.start_cooldown(&"sim_a", &"sim_b", 5.0)
	if store.is_on_cooldown(&"sim_a", &"sim_b") and store.get_cooldown_remaining(&"sim_b", &"sim_a") > 4.5:
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: cooldown não ativo")

	store.tick_cooldowns(6.0)
	if not store.is_on_cooldown(&"sim_a", &"sim_b"):
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: cooldown deveria expirar")

	## --- Decaimento sem contato ---
	store.set_value(&"sim_a", &"sim_b", 40.0, 0.0)
	## grace = 2h; total=5 → idle 5 > grace; decay 0.35 * 1h
	var before := store.get_value(&"sim_a", &"sim_b")
	store.tick_decay(1.0, 5.0)
	var after := store.get_value(&"sim_a", &"sim_b")
	if after < before - 0.1:
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: decaimento não aplicou (%.2f → %.2f)" % [before, after])

	## Dentro da grace: sem decay
	store.set_value(&"sim_a", &"sim_b", 40.0, 9.5)
	var mid := store.get_value(&"sim_a", &"sim_b")
	store.tick_decay(0.5, 10.0) ## idle 0.5 < grace 2
	if is_equal_approx(store.get_value(&"sim_a", &"sim_b"), mid):
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: grace de decaimento ignorada")

	## --- Serialização ---
	store.add_friendship(&"sim_a", &"sim_c", 20.0, 10.0)
	var snap := store.to_dictionary()
	var store2 := RelationshipStore.new()
	store2.setup(registry.friendship_config)
	store2.from_dictionary(snap)
	if is_equal_approx(store2.get_value(&"sim_a", &"sim_c"), store.get_value(&"sim_a", &"sim_c")):
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: serialização de amizade")

	## --- Afinidade / resolver ---
	var resolver := ConversationResolver.new()
	resolver.setup(99)
	var romantic := TraitSet.new()
	romantic.set_from_ids(["romantico"], registry.trait_defs)
	var grumpy := TraitSet.new()
	grumpy.set_from_ids(["rabugento"], registry.trait_defs)

	var aff_rom := resolver.affinity_for_listener(flirt, romantic)
	var aff_gru := resolver.affinity_for_listener(flirt, grumpy)
	if aff_rom > aff_gru:
		passed += 1
	else:
		failed += 1
		messages.append(
			"FAIL: flerte deveria agradar romântico (%.2f) mais que rabugento (%.2f)"
			% [aff_rom, aff_gru]
		)

	var aff_joke_cre := resolver.affinity_for_listener(jokes, TraitSet.new())
	var creative := TraitSet.new()
	creative.set_from_ids(["criativo"], registry.trait_defs)
	var aff_joke_ok := resolver.affinity_for_listener(jokes, creative)
	if aff_joke_ok > aff_joke_cre:
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: piadas deveriam agradar criativo")

	## Outcomes com seed fixa — distribuição sensível à afinidade
	var good_count := 0
	var bad_count := 0
	var rng := RandomNumberGenerator.new()
	rng.seed = 12345
	for _i in 40:
		var o := resolver.roll_outcome(0.6, rng)
		if o == ConversationResolver.OUTCOME_GOOD:
			good_count += 1
		elif o == ConversationResolver.OUTCOME_BAD:
			bad_count += 1
	if good_count > bad_count:
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: afinidade alta deveria gerar mais good que bad (%d/%d)" % [good_count, bad_count])

	var result := resolver.resolve(flirt, romantic, romantic, rng)
	if result.has("outcome") and result.has("friendship_delta") and result.has("opener"):
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: resolve incompleto")

	var delta_good := resolver.friendship_delta(jokes, ConversationResolver.OUTCOME_GOOD)
	var delta_bad := resolver.friendship_delta(jokes, ConversationResolver.OUTCOME_BAD)
	if delta_good > 0.0 and delta_bad < 0.0:
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: deltas good/bad incorretos (%.2f / %.2f)" % [delta_good, delta_bad])

	## Need effects existem e mudam com outcome
	var needs_good: Dictionary = resolver.need_effects_for(jokes, ConversationResolver.OUTCOME_GOOD)
	var needs_bad: Dictionary = resolver.need_effects_for(jokes, ConversationResolver.OUTCOME_BAD)
	if float(needs_good.get("social", 0.0)) > float(needs_bad.get("social", 0.0)):
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: need_effects social good deveria > bad")

	## Progresso de nível
	var friendship_cfg: FriendshipConfig = registry.friendship_config
	var prog: float = friendship_cfg.progress_to_next(20.0) ## acquaintance 10..35
	if prog > 0.0 and prog < 1.0:
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: progress_to_next inválido (%.2f)" % prog)

	## Interact converse no registry
	var converse: InteractionDef = registry.get_interaction(&"converse")
	if converse != null and converse.object_tags.has("sim"):
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: interaction converse ausente")

	return {"passed": passed, "failed": failed, "messages": messages}
