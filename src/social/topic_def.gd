class_name TopicDef
extends Resource
## Assunto de conversa (dados estáticos). Textos em PT-BR.

@export var id: StringName = &""
@export var display_name: String = ""
@export var icon: String = ""
@export var duration_seconds: float = 3.0
@export var base_friendship: float = 3.0
@export var need_effects: Dictionary = {}
## trait_id (String) -> afinidade (-1..1). Positivo agrada o ouvinte com o traço.
@export var trait_affinity: Dictionary = {}
@export var lines_opener: PackedStringArray = PackedStringArray()
@export var lines_good: PackedStringArray = PackedStringArray()
@export var lines_neutral: PackedStringArray = PackedStringArray()
@export var lines_bad: PackedStringArray = PackedStringArray()


static func from_dictionary(data: Dictionary) -> TopicDef:
	var def := TopicDef.new()
	def.id = StringName(str(data.get("id", "")))
	def.display_name = str(data.get("display_name", def.id))
	def.icon = str(data.get("icon", ""))
	def.duration_seconds = float(data.get("duration_seconds", 3.0))
	def.base_friendship = float(data.get("base_friendship", 3.0))
	def.need_effects = (data.get("need_effects", {}) as Dictionary).duplicate(true)
	def.trait_affinity = (data.get("trait_affinity", {}) as Dictionary).duplicate(true)
	var lines: Dictionary = data.get("lines", {})
	def.lines_opener = _to_packed(lines.get("opener", []))
	def.lines_good = _to_packed(lines.get("good", []))
	def.lines_neutral = _to_packed(lines.get("neutral", []))
	def.lines_bad = _to_packed(lines.get("bad", []))
	return def


static func _to_packed(raw: Variant) -> PackedStringArray:
	var out := PackedStringArray()
	if raw is Array:
		for item in raw:
			out.append(str(item))
	return out


func pick_line(bucket: String, rng: RandomNumberGenerator) -> String:
	var pool: PackedStringArray
	match bucket:
		"opener":
			pool = lines_opener
		"good":
			pool = lines_good
		"neutral":
			pool = lines_neutral
		"bad":
			pool = lines_bad
		_:
			pool = lines_opener
	if pool.is_empty():
		return "…"
	return pool[rng.randi_range(0, pool.size() - 1)]
