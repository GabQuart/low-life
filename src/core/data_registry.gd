extends Node
## Carrega defs estáticos de JSON + escaneia assets de personagem. Sem lógica de gameplay.

const NEEDS_PATH := "res://data/needs/needs.json"
const INTERACTIONS_PATH := "res://data/interactions/interactions.json"
const TRAITS_PATH := "res://data/traits/traits.json"
const APPEARANCE_PATH := "res://data/catalog/appearance.json"
const NAMES_PATH := "res://data/catalog/names.json"
const SPAWN_PATH := "res://data/world/spawn_config.json"
const TOPICS_PATH := "res://data/social/topics.json"
const FRIENDSHIP_PATH := "res://data/social/friendship.json"
const ASSETS_ROOT := "res://assets/characters"

var need_defs: Dictionary = {} ## StringName -> NeedDef
var interaction_defs: Dictionary = {} ## StringName -> InteractionDef
var trait_defs: Dictionary = {} ## StringName -> TraitDef
var topic_defs: Dictionary = {} ## StringName -> TopicDef
var friendship_config: FriendshipConfig = FriendshipConfig.new()
var hair_styles: Dictionary = {} ## StringName -> Dictionary
var eye_styles: Dictionary = {} ## StringName -> Dictionary
var skin_tones: Dictionary = {} ## StringName -> Dictionary
var outfits: Dictionary = {} ## StringName -> Dictionary
var bodies: Dictionary = {} ## StringName -> Dictionary (full glTF characters)
var hair_colors: PackedStringArray = PackedStringArray()
var name_pool: PackedStringArray = PackedStringArray()
var spawn_config: Dictionary = {}
var asset_catalog: AssetCatalog = AssetCatalog.new()
var _loaded: bool = false


func _ready() -> void:
	reload()


func reload() -> void:
	need_defs.clear()
	interaction_defs.clear()
	trait_defs.clear()
	topic_defs.clear()
	friendship_config = FriendshipConfig.new()
	hair_styles.clear()
	eye_styles.clear()
	skin_tones.clear()
	outfits.clear()
	bodies.clear()
	hair_colors = PackedStringArray()
	name_pool = PackedStringArray()
	spawn_config = {}
	asset_catalog.clear()
	_load_needs()
	_load_interactions()
	_load_traits()
	_load_topics()
	_load_friendship()
	_load_appearance()
	_load_names()
	_load_spawn_config()
	## Body primitivo sempre disponível no pool.
	bodies[CharacterAppearance.BODY_PRIMITIVE] = {
		"id": String(CharacterAppearance.BODY_PRIMITIVE),
		"display_name": "Primitivas (chibi)",
		"slot": "body",
		"source": "primitive",
		"kind": "modular_fallback",
		"default_scale": 1.0,
	}
	scan_character_assets(ASSETS_ROOT)
	_loaded = true


func scan_character_assets(root_path: String) -> int:
	var count := asset_catalog.scan(root_path)
	asset_catalog.merge_into_appearance_buckets(
		hair_styles, eye_styles, skin_tones, outfits, bodies, hair_colors
	)
	return count


func get_need(id: StringName) -> NeedDef:
	return need_defs.get(id) as NeedDef


func get_interaction(id: StringName) -> InteractionDef:
	return interaction_defs.get(id) as InteractionDef


func get_trait(id: StringName) -> TraitDef:
	return trait_defs.get(id) as TraitDef


func get_topic(id: StringName) -> TopicDef:
	return topic_defs.get(id) as TopicDef


func all_topics() -> Array[TopicDef]:
	var out: Array[TopicDef] = []
	for def in topic_defs.values():
		out.append(def as TopicDef)
	return out


func all_topic_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for key in topic_defs.keys():
		ids.append(key)
	return ids


func get_hair_style(id: StringName) -> Dictionary:
	return hair_styles.get(id, {}) as Dictionary


func get_eye_style(id: StringName) -> Dictionary:
	return eye_styles.get(id, {}) as Dictionary


func get_skin_tone(id: StringName) -> Dictionary:
	return skin_tones.get(id, {}) as Dictionary


func get_outfit(id: StringName) -> Dictionary:
	return outfits.get(id, {}) as Dictionary


func get_body(id: StringName) -> Dictionary:
	return bodies.get(id, {}) as Dictionary


func appearance_catalog() -> Dictionary:
	return {
		"hair_styles": hair_styles,
		"eye_styles": eye_styles,
		"skin_tones": skin_tones,
		"outfits": outfits,
		"bodies": bodies,
		"hair_colors": hair_colors,
	}


func all_need_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for key in need_defs.keys():
		ids.append(key)
	return ids


func all_trait_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for key in trait_defs.keys():
		ids.append(key)
	return ids


func hair_style_ids() -> Array[StringName]:
	return _dict_ids(hair_styles)


func eye_style_ids() -> Array[StringName]:
	return _dict_ids(eye_styles)


func skin_tone_ids() -> Array[StringName]:
	return _dict_ids(skin_tones)


func outfit_ids() -> Array[StringName]:
	return _dict_ids(outfits)


func body_ids() -> Array[StringName]:
	return _dict_ids(bodies)


func full_body_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for key in bodies.keys():
		if key == CharacterAppearance.BODY_PRIMITIVE:
			continue
		var item: Dictionary = bodies[key]
		if str(item.get("kind", "")) == "full_body":
			ids.append(key)
	return ids


func find_interactions_for_tags(tags: PackedStringArray) -> Array[InteractionDef]:
	var result: Array[InteractionDef] = []
	for def in interaction_defs.values():
		var interaction := def as InteractionDef
		for tag in tags:
			if interaction.object_tags.has(String(tag)):
				result.append(interaction)
				break
	return result


func build_appearance(
	hair_id: StringName,
	eye_id: StringName,
	skin_id: StringName,
	outfit_id: StringName,
	hair_color: Color,
	body_id: StringName = CharacterAppearance.BODY_PRIMITIVE,
	body_scale: float = 1.0,
	body_tint: Color = Color(1, 1, 1, 1)
) -> CharacterAppearance:
	return CharacterAppearance.from_catalog_selection(
		hair_id, eye_id, skin_id, outfit_id, hair_color, appearance_catalog(),
		body_id, body_scale, body_tint
	)


func random_npc_count() -> int:
	return int(spawn_config.get("random_npc_count", 2))


func npc_seed_base() -> int:
	return int(spawn_config.get("npc_seed_base", 4242))


func npc_spawn_points() -> Array:
	return spawn_config.get("npc_spawn_points", []) as Array


func _dict_ids(source: Dictionary) -> Array[StringName]:
	var ids: Array[StringName] = []
	for key in source.keys():
		ids.append(key)
	return ids


func _load_needs() -> void:
	var raw := _read_json(NEEDS_PATH)
	if raw.is_empty():
		push_error("DataRegistry: falha ao ler %s" % NEEDS_PATH)
		return
	for item in raw.get("needs", []):
		var def := NeedDef.from_dictionary(item)
		need_defs[def.id] = def


func _load_interactions() -> void:
	var raw := _read_json(INTERACTIONS_PATH)
	if raw.is_empty():
		push_error("DataRegistry: falha ao ler %s" % INTERACTIONS_PATH)
		return
	for item in raw.get("interactions", []):
		var def := InteractionDef.from_dictionary(item)
		interaction_defs[def.id] = def


func _load_traits() -> void:
	var raw := _read_json(TRAITS_PATH)
	if raw.is_empty():
		push_error("DataRegistry: falha ao ler %s" % TRAITS_PATH)
		return
	for item in raw.get("traits", []):
		var def := TraitDef.from_dictionary(item)
		trait_defs[def.id] = def


func _load_topics() -> void:
	var raw := _read_json(TOPICS_PATH)
	if raw.is_empty():
		push_error("DataRegistry: falha ao ler %s" % TOPICS_PATH)
		return
	for item in raw.get("topics", []):
		var def := TopicDef.from_dictionary(item)
		topic_defs[def.id] = def


func _load_friendship() -> void:
	var raw := _read_json(FRIENDSHIP_PATH)
	if raw.is_empty():
		push_warning("DataRegistry: friendship.json ausente — usando defaults")
		friendship_config = FriendshipConfig.from_dictionary({})
		return
	friendship_config = FriendshipConfig.from_dictionary(raw)


func _load_appearance() -> void:
	var raw := _read_json(APPEARANCE_PATH)
	if raw.is_empty():
		push_error("DataRegistry: falha ao ler %s" % APPEARANCE_PATH)
		return
	for item in raw.get("hair_styles", []):
		var id := StringName(str(item.get("id", "")))
		item["source"] = item.get("source", "primitive")
		hair_styles[id] = item
	for item in raw.get("eye_styles", []):
		var id := StringName(str(item.get("id", "")))
		item["source"] = item.get("source", "primitive")
		eye_styles[id] = item
	for item in raw.get("skin_tones", []):
		var id := StringName(str(item.get("id", "")))
		item["source"] = item.get("source", "primitive")
		skin_tones[id] = item
	for item in raw.get("outfits", []):
		var id := StringName(str(item.get("id", "")))
		item["source"] = item.get("source", "primitive")
		outfits[id] = item
	for color_hex in raw.get("hair_colors", []):
		hair_colors.append(str(color_hex))


func _load_names() -> void:
	var raw := _read_json(NAMES_PATH)
	for n in raw.get("names", []):
		name_pool.append(str(n))
	if name_pool.is_empty():
		name_pool = PackedStringArray(["Sim", "Alex", "Sam"])


func _load_spawn_config() -> void:
	spawn_config = _read_json(SPAWN_PATH)
	if spawn_config.is_empty():
		spawn_config = {
			"random_npc_count": 2,
			"npc_spawn_points": [[1.6, 0.0, 1.2], [-1.4, 0.0, 1.5]],
			"npc_seed_base": 4242,
		}


func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var text := file.get_as_text()
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	return parsed
