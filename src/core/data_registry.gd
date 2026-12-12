extends Node
## Carrega defs estáticos de JSON. Sem lógica de gameplay — só dados.

const NEEDS_PATH := "res://data/needs/needs.json"
const INTERACTIONS_PATH := "res://data/interactions/interactions.json"

var need_defs: Dictionary = {} ## StringName -> NeedDef
var interaction_defs: Dictionary = {} ## StringName -> InteractionDef
var _loaded: bool = false


func _ready() -> void:
	reload()


func reload() -> void:
	need_defs.clear()
	interaction_defs.clear()
	_load_needs()
	_load_interactions()
	_loaded = true


func get_need(id: StringName) -> NeedDef:
	return need_defs.get(id) as NeedDef


func get_interaction(id: StringName) -> InteractionDef:
	return interaction_defs.get(id) as InteractionDef


func all_need_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for key in need_defs.keys():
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
