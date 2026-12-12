class_name NeedSystem
extends RefCounted
## Lógica de necessidades: estado + decaimento + aplicação de efeitos.
## Não conhece UI nem cenas.

signal need_changed(need_id: StringName, value: float, max_value: float)

var sim_id: StringName = &"sim"
var values: Dictionary = {} ## StringName -> float
var defs: Dictionary = {} ## StringName -> NeedDef
## need_id (String) -> multiplicador de decaimento (traços).
var decay_multipliers: Dictionary = {}


func setup(p_sim_id: StringName, need_defs: Dictionary) -> void:
	sim_id = p_sim_id
	defs = need_defs.duplicate(true)
	values.clear()
	decay_multipliers.clear()
	for need_id in defs.keys():
		var def: NeedDef = defs[need_id]
		values[need_id] = clampf(def.default_value, 0.0, def.max_value)


func set_decay_multipliers(multipliers: Dictionary) -> void:
	decay_multipliers = multipliers.duplicate(true)


func get_value(need_id: StringName) -> float:
	return float(values.get(need_id, 0.0))


func get_normalized(need_id: StringName) -> float:
	var def: NeedDef = defs.get(need_id)
	if def == null or def.max_value <= 0.0:
		return 0.0
	return get_value(need_id) / def.max_value


func set_value(need_id: StringName, value: float) -> void:
	var def: NeedDef = defs.get(need_id)
	if def == null:
		return
	var clamped := clampf(value, 0.0, def.max_value)
	if is_equal_approx(clamped, get_value(need_id)):
		values[need_id] = clamped
		return
	values[need_id] = clamped
	need_changed.emit(need_id, clamped, def.max_value)


func apply_delta(need_id: StringName, delta: float) -> void:
	set_value(need_id, get_value(need_id) + delta)


func apply_effects(effects: Dictionary) -> void:
	for key in effects.keys():
		apply_delta(StringName(str(key)), float(effects[key]))


func tick_decay(game_hours: float) -> void:
	if game_hours <= 0.0:
		return
	for need_id in defs.keys():
		var def: NeedDef = defs[need_id]
		var mult := float(decay_multipliers.get(String(need_id), 1.0))
		var loss := def.decay_per_game_hour * game_hours * mult
		if loss > 0.0:
			set_value(need_id, get_value(need_id) - loss)


func is_low(need_id: StringName) -> bool:
	var def: NeedDef = defs.get(need_id)
	if def == null:
		return false
	return get_value(need_id) <= def.low_threshold


func is_critical(need_id: StringName) -> bool:
	var def: NeedDef = defs.get(need_id)
	if def == null:
		return false
	return get_value(need_id) <= def.critical_threshold


func snapshot() -> Dictionary:
	var out := {}
	for need_id in values.keys():
		out[String(need_id)] = get_value(need_id)
	return out
