extends RefCounted
## Testes do creator: aparência, traços e perfil orientados a dados.


static func run(registry: Node = null) -> Dictionary:
	var passed := 0
	var failed := 0
	var messages: PackedStringArray = PackedStringArray()

	if registry == null:
		failed += 1
		messages.append("FAIL: registry nulo")
		return {"passed": passed, "failed": failed, "messages": messages}

	if registry.trait_defs.size() >= 5:
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: esperava ≥5 traços, got %d" % registry.trait_defs.size())

	if registry.hair_styles.size() >= 3 and registry.eye_styles.size() >= 2:
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: catálogo de aparência incompleto")

	if registry.skin_tones.size() >= 3 and registry.outfits.size() >= 3:
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: tons de pele / outfits insuficientes")

	var lazy: TraitDef = registry.get_trait(&"preguicoso")
	if lazy != null and lazy.weight_for_need(&"energy") > 1.0 and lazy.spontaneity < 1.0:
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: TraitDef preguicoso inválido")

	var trait_set := TraitSet.new()
	trait_set.set_from_ids(["extrovertido", "criativo", "romantico", "rabugento"], registry.trait_defs)
	if trait_set.traits.size() == TraitSet.MAX_TRAITS:
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: TraitSet deveria limitar a %d" % TraitSet.MAX_TRAITS)

	if trait_set.combined_weight_for_need(&"social") > 1.0:
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: peso social combinado deveria ser > 1")

	var app: CharacterAppearance = registry.build_appearance(
		&"hair_tall",
		&"eyes_big",
		&"skin_deep",
		&"outfit_mustard",
		Color("4A6FA5")
	)
	if (
		app.hair_style_id == &"hair_tall"
		and app.eye_style_id == &"eyes_big"
		and app.skin_tone_id == &"skin_deep"
		and app.outfit_id == &"outfit_mustard"
		and app.hair_color.is_equal_approx(Color("4A6FA5"))
	):
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: build_appearance não montou o estado esperado")

	var art := app.to_art_params()
	if art.has("slots") and art["slots"].has("hair") and art.has("skin_color"):
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: to_art_params deveria expor slots para a arte")

	var profile := CharacterProfile.new()
	profile.display_name = "Teste"
	profile.appearance = app
	profile.trait_ids = PackedStringArray(["preguicoso"])
	var roundtrip := CharacterProfile.from_dictionary(profile.to_dictionary())
	if (
		roundtrip.display_name == "Teste"
		and roundtrip.appearance.outfit_id == &"outfit_mustard"
		and roundtrip.trait_ids.size() == 1
	):
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: CharacterProfile roundtrip")

	var npc := CharacterProfile.make_npc_roommate()
	if not npc.player_controlled and npc.trait_ids.size() >= 1 and npc.appearance != null:
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: preset NPC inválido")

	return {"passed": passed, "failed": failed, "messages": messages}
