class_name NeedDef
extends Resource
## Definição estática de uma necessidade (dados, sem estado).

@export var id: StringName = &""
@export var display_name: String = ""
@export var decay_per_game_hour: float = 5.0
@export var low_threshold: float = 25.0
@export var critical_threshold: float = 5.0
@export var default_value: float = 70.0
@export var color: Color = Color.WHITE
@export var max_value: float = 100.0


static func from_dictionary(data: Dictionary) -> NeedDef:
	var def := NeedDef.new()
	def.id = StringName(str(data.get("id", "")))
	def.display_name = str(data.get("display_name", def.id))
	def.decay_per_game_hour = float(data.get("decay_per_game_hour", 5.0))
	def.low_threshold = float(data.get("low_threshold", 25.0))
	def.critical_threshold = float(data.get("critical_threshold", 5.0))
	def.default_value = float(data.get("default_value", 70.0))
	def.max_value = float(data.get("max_value", 100.0))
	var color_hex := str(data.get("color", "#FFFFFF"))
	def.color = Color.html(color_hex)
	return def
