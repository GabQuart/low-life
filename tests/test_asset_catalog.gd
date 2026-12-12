extends RefCounted
## AssetCatalog lê pasta de teste e mescla no registry sem alterar código.


static func run(registry: Node = null) -> Dictionary:
	var passed := 0
	var failed := 0
	var messages: PackedStringArray = PackedStringArray()

	if registry == null:
		return {"passed": 0, "failed": 1, "messages": PackedStringArray(["FAIL: registry nulo"])}

	var fixture_root := "res://tests/fixtures/assets/characters"
	var before_hair: int = int(registry.hair_styles.size())
	var count: int = int(registry.scan_character_assets(fixture_root))
	if count >= 3:
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: scanner deveria ler ≥3 JSON de fixture; got %d" % count)

	if registry.hair_styles.has(&"hair_asset_test_spiky"):
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: hair_asset_test_spiky não entrou no catálogo")

	if registry.eye_styles.has(&"eyes_asset_test_wide"):
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: eyes_asset_test_wide ausente")

	if registry.outfits.has(&"outfit_asset_test_stripe"):
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: outfit_asset_test_stripe ausente")

	var piece: Dictionary = registry.get_hair_style(&"hair_asset_test_spiky")
	if str(piece.get("source", "")) == "asset" and str(piece.get("display_name", "")) == "Test Spiky":
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: metadados do asset hair inválidos: %s" % str(piece))

	## Primitivas continuam no pool (fallback).
	if registry.hair_styles.has(&"hair_short") and registry.hair_styles.size() > before_hair:
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: primitivas deveriam permanecer + assets novos")

	## Gerador pode escolher peça de asset (pool expandido).
	var gen := CharacterGenerator.new()
	var found_asset := false
	for seed_i in 80:
		var p := gen.generate(5000 + seed_i, registry)
		if p.appearance.hair_style_id == &"hair_asset_test_spiky":
			found_asset = true
			break
		if p.appearance.outfit_id == &"outfit_asset_test_stripe":
			found_asset = true
			break
		if p.appearance.eye_style_id == &"eyes_asset_test_wide":
			found_asset = true
			break
	if found_asset:
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: em 80 seeds o gerador não pegou nenhuma peça de asset de teste")

	return {"passed": passed, "failed": failed, "messages": messages}
