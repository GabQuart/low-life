class_name InteractionDef
extends Resource
## Definição estática de uma interação / ação (dados, sem estado).

@export var id: StringName = &""
@export var display_name: String = ""
@export var duration_seconds: float = 1.0
## need_id (String) -> delta (float). Valores positivos restauram.
@export var need_effects: Dictionary = {}
@export var object_tags: PackedStringArray = PackedStringArray()


static func from_dictionary(data: Dictionary) -> InteractionDef:
	var def := InteractionDef.new()
	def.id = StringName(str(data.get("id", "")))
	def.display_name = str(data.get("display_name", def.id))
	def.duration_seconds = float(data.get("duration_seconds", 1.0))
	var effects: Dictionary = data.get("need_effects", {})
	def.need_effects = effects.duplicate(true)
	var tags: Array = data.get("object_tags", [])
	var packed := PackedStringArray()
	for tag in tags:
		packed.append(str(tag))
	def.object_tags = packed
	return def
