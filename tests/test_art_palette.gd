extends RefCounted
## Smoke da paleta e do baker de texturas (sem dependência de cena).


static func run(_registry: Node = null) -> Dictionary:
	var passed := 0
	var failed := 0
	var messages: Array[String] = []

	ArtPalette.reload()
	var raw := ArtPalette.raw()
	if raw.has("world") and raw.has("character") and raw.has("toon"):
		passed += 1
		messages.append("ok paleta carrega grupos world/character/toon")
	else:
		failed += 1
		messages.append("FAIL paleta sem grupos obrigatórios")

	var floor_c := ArtPalette.color("world", "floor")
	if floor_c.a > 0.0:
		passed += 1
		messages.append("ok cor world.floor")
	else:
		failed += 1
		messages.append("FAIL world.floor")

	TextureBaker.clear_cache()
	var face := TextureBaker.get_texture("face_neutral")
	var img := face.get_image()
	if img != null and img.get_width() == 64 and img.get_height() == 64:
		passed += 1
		messages.append("ok face_neutral 64x64")
	else:
		failed += 1
		messages.append("FAIL face_neutral")

	var floor_tex := TextureBaker.get_texture("floor")
	if floor_tex.get_image() != null:
		passed += 1
		messages.append("ok floor texture")
	else:
		failed += 1
		messages.append("FAIL floor texture")

	var mat := ArtMaterials.solid(Color.WHITE, true)
	if mat.shader != null and mat.next_pass != null:
		passed += 1
		messages.append("ok material toon+outline")
	else:
		failed += 1
		messages.append("FAIL material toon+outline")

	return {"passed": passed, "failed": failed, "messages": messages}
