extends RefCounted
## Mesma seed → mesmo perfil; seeds diferentes → variedade; catálogo/assets entram no pool.


static func run(registry: Node = null) -> Dictionary:
	var passed := 0
	var failed := 0
	var messages: PackedStringArray = PackedStringArray()

	if registry == null:
		return {"passed": 0, "failed": 1, "messages": PackedStringArray(["FAIL: registry nulo"])}

	var gen := CharacterGenerator.new()
	var a := gen.generate(12345, registry, &"a")
	var b := gen.generate(12345, registry, &"b")
	if (
		a.display_name == b.display_name
		and a.appearance.hair_style_id == b.appearance.hair_style_id
		and a.appearance.outfit_id == b.appearance.outfit_id
		and Array(a.trait_ids) == Array(b.trait_ids)
	):
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: mesma seed deveria gerar o mesmo personagem")

	var c := gen.generate(99999, registry, &"c")
	var same_as_a := (
		c.display_name == a.display_name
		and c.appearance.hair_style_id == a.appearance.hair_style_id
		and c.appearance.eye_style_id == a.appearance.eye_style_id
		and c.appearance.outfit_id == a.appearance.outfit_id
		and Array(c.trait_ids) == Array(a.trait_ids)
	)
	if not same_as_a:
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: seeds diferentes deveriam variar o personagem")

	if a.trait_ids.size() >= 1 and a.trait_ids.size() <= 3:
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: gerador deveria escolher 1–3 traços; got %d" % a.trait_ids.size())

	if not a.display_name.is_empty() and registry.name_pool.has(a.display_name):
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: nome deveria vir do name_pool (%s)" % a.display_name)

	var many := gen.generate_many(3, 4242, registry)
	if many.size() == 3 and many[0].sim_id != many[1].sim_id:
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: generate_many")

	if registry.random_npc_count() >= 1 and registry.npc_seed_base() != 0:
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: spawn_config não carregou")

	return {"passed": passed, "failed": failed, "messages": messages}
