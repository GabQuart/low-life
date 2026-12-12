class_name ArtPalette
extends RefCounted
## Carrega a paleta única em data/art/palette.json.

const PATH := "res://data/art/palette.json"

static var _cache: Dictionary = {}
static var _loaded: bool = false


static func reload() -> void:
	_cache.clear()
	_loaded = false
	_ensure()


static func _ensure() -> void:
	if _loaded:
		return
	var file := FileAccess.open(PATH, FileAccess.READ)
	if file == null:
		push_error("ArtPalette: não foi possível ler %s" % PATH)
		_cache = {}
		_loaded = true
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("ArtPalette: JSON inválido em %s" % PATH)
		_cache = {}
		_loaded = true
		return
	_cache = parsed
	_loaded = true


static func raw() -> Dictionary:
	_ensure()
	return _cache


static func color(group: String, key: String, fallback: Color = Color.WHITE) -> Color:
	_ensure()
	var section: Variant = _cache.get(group, {})
	if typeof(section) != TYPE_DICTIONARY:
		return fallback
	var value: Variant = section.get(key, null)
	if typeof(value) != TYPE_STRING:
		return fallback
	return Color(String(value))


static func float_value(group: String, key: String, fallback: float = 0.0) -> float:
	_ensure()
	var section: Variant = _cache.get(group, {})
	if typeof(section) != TYPE_DICTIONARY:
		return fallback
	var value: Variant = section.get(key, null)
	match typeof(value):
		TYPE_FLOAT, TYPE_INT:
			return float(value)
		_:
			return fallback
