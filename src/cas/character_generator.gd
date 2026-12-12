class_name CharacterGenerator
extends RefCounted
## Gera CharacterProfile determinístico a partir de seed + catálogos.
## Mesma seed → mesmo personagem; seeds diferentes → variedade.
## Pode escolher body completo (glTF) ou fallback modular de primitivas.

var _rng := RandomNumberGenerator.new()


func generate(seed_value: int, registry: Node = null, sim_id: StringName = &"") -> CharacterProfile:
	_rng.seed = seed_value if seed_value != 0 else 1
	var reg: Node = registry
	if reg == null:
		reg = _find_registry()

	var profile := CharacterProfile.new()
	profile.player_controlled = false
	profile.sim_id = sim_id if sim_id != StringName() else StringName("sim_npc_%d" % absi(seed_value))
	profile.display_name = _pick_name(reg)
	profile.trait_ids = _pick_traits(reg)
	profile.appearance = _pick_appearance(reg)
	profile.generation_seed = seed_value
	return profile


func generate_many(count: int, seed_base: int, registry: Node = null) -> Array[CharacterProfile]:
	var out: Array[CharacterProfile] = []
	for i in count:
		var seed_i := seed_base + i * 9973 + i
		out.append(generate(seed_i, registry, StringName("sim_npc_%d" % (i + 1))))
	return out


func _pick_name(reg: Node) -> String:
	var names: PackedStringArray = PackedStringArray()
	if reg != null and "name_pool" in reg:
		names = reg.name_pool
	if names.is_empty():
		names = PackedStringArray(["Sim", "Alex", "Sam"])
	return names[_rng.randi_range(0, names.size() - 1)]


func _pick_traits(reg: Node) -> PackedStringArray:
	var all: Array[StringName] = []
	if reg != null and reg.has_method("all_trait_ids"):
		all = reg.all_trait_ids()
	if all.is_empty():
		return PackedStringArray()
	var count := _rng.randi_range(1, mini(3, all.size()))
	var pool: Array = all.duplicate()
	for i in pool.size():
		var j := _rng.randi_range(0, pool.size() - 1)
		var tmp = pool[i]
		pool[i] = pool[j]
		pool[j] = tmp
	var picked := PackedStringArray()
	for i in count:
		picked.append(String(pool[i]))
	return picked


func _pick_appearance(reg: Node) -> CharacterAppearance:
	var hair_ids: Array[StringName] = _ids(reg, "hair_style_ids")
	var eye_ids: Array[StringName] = _ids(reg, "eye_style_ids")
	var skin_ids: Array[StringName] = _ids(reg, "skin_tone_ids")
	var outfit_ids: Array[StringName] = _ids(reg, "outfit_ids")
	var full_bodies: Array[StringName] = _ids(reg, "full_body_ids")
	var hair_colors: PackedStringArray = PackedStringArray()
	if reg != null:
		hair_colors = reg.hair_colors

	## Prefere body glTF completo quando o catálogo tiver assets (primitivas só como fallback).
	var body_id := CharacterAppearance.BODY_PRIMITIVE
	var body_scale := 1.0
	var body_tint := Color(1, 1, 1, 1)
	if not full_bodies.is_empty():
		body_id = full_bodies[_rng.randi_range(0, full_bodies.size() - 1)]
		var body_def: Dictionary = {}
		if reg != null and reg.has_method("get_body"):
			body_def = reg.get_body(body_id)
		var base_scale := float(body_def.get("default_scale", 0.55))
		body_scale = base_scale * _rng.randf_range(0.92, 1.08)
		## Tint leve em dados/art_params — não edita materiais/atlas do glTF.
		var tint_amt := float(body_def.get("tint_strength", 0.12))
		body_tint = Color(
			1.0 - _rng.randf() * tint_amt,
			1.0 - _rng.randf() * tint_amt * 0.6,
			1.0 - _rng.randf() * tint_amt * 0.4,
			1.0
		)

	var hair_id := _pick_id(hair_ids, &"hair_short")
	var eye_id := _pick_id(eye_ids, &"eyes_dots")
	var skin_id := _pick_id(skin_ids, &"skin_light")
	var outfit_id := _pick_id(outfit_ids, &"outfit_blue")
	var hair_color := Color("2B2B2B")
	if not hair_colors.is_empty():
		hair_color = Color.html(hair_colors[_rng.randi_range(0, hair_colors.size() - 1)])
	elif reg != null:
		var hair_def: Dictionary = reg.get_hair_style(hair_id)
		if not hair_def.is_empty():
			hair_color = Color.html(str(hair_def.get("default_color", "#2B2B2B")))

	if reg != null and reg.has_method("build_appearance"):
		var app: CharacterAppearance = reg.build_appearance(
			hair_id, eye_id, skin_id, outfit_id, hair_color, body_id, body_scale, body_tint
		)
		app.hair_color = hair_color
		return app

	var app2 := CharacterAppearance.from_dictionary({
		"body_id": String(body_id),
		"body_scale": body_scale,
		"body_tint": body_tint.to_html(true),
		"hair_style_id": String(hair_id),
		"hair_color": hair_color.to_html(false),
		"eye_style_id": String(eye_id),
		"skin_tone_id": String(skin_id),
		"outfit_id": String(outfit_id),
	})
	return app2


func _ids(reg: Node, method_name: String) -> Array[StringName]:
	var out: Array[StringName] = []
	if reg != null and reg.has_method(method_name):
		out = reg.call(method_name)
	return out


func _pick_id(ids: Array[StringName], fallback: StringName) -> StringName:
	if ids.is_empty():
		return fallback
	return ids[_rng.randi_range(0, ids.size() - 1)]


func _find_registry() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return null
	return tree.root.get_node_or_null("DataRegistry")
