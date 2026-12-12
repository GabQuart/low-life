class_name TraitDef
extends Resource
## Traço de personalidade (dados estáticos). Sem lógica de gameplay.

@export var id: StringName = &""
@export var display_name: String = ""
@export var description: String = ""
## need_id -> multiplicador de score Utility (>= 0).
@export var utility_weights: Dictionary = {}
## need_id -> multiplicador de decaimento (>= 0).
@export var need_decay_multipliers: Dictionary = {}
## Multiplica chance de whim espontâneo (Tomodachi-ish).
@export var spontaneity: float = 1.0
## Tags de objeto preferidas em whims.
@export var whim_bias_tags: PackedStringArray = PackedStringArray()


static func from_dictionary(data: Dictionary) -> TraitDef:
	var def := TraitDef.new()
	def.id = StringName(str(data.get("id", "")))
	def.display_name = str(data.get("display_name", def.id))
	def.description = str(data.get("description", ""))
	def.utility_weights = (data.get("utility_weights", {}) as Dictionary).duplicate(true)
	def.need_decay_multipliers = (data.get("need_decay_multipliers", {}) as Dictionary).duplicate(true)
	def.spontaneity = float(data.get("spontaneity", 1.0))
	var tags: Array = data.get("whim_bias_tags", [])
	var packed := PackedStringArray()
	for tag in tags:
		packed.append(str(tag))
	def.whim_bias_tags = packed
	return def


func weight_for_need(need_id: StringName) -> float:
	var key := String(need_id)
	if utility_weights.has(key):
		return float(utility_weights[key])
	return 1.0


func decay_multiplier_for_need(need_id: StringName) -> float:
	var key := String(need_id)
	if need_decay_multipliers.has(key):
		return float(need_decay_multipliers[key])
	return 1.0
