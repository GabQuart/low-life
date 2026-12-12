class_name TraitSet
extends RefCounted
## Slots de traços de um personagem (runtime). Dados em TraitDef.

const MAX_TRAITS := 3

var traits: Array[TraitDef] = []


func clear() -> void:
	traits.clear()


func set_from_ids(ids: Array, registry_traits: Dictionary) -> void:
	traits.clear()
	for raw_id in ids:
		if traits.size() >= MAX_TRAITS:
			break
		var tid := StringName(str(raw_id))
		var def: TraitDef = registry_traits.get(tid) as TraitDef
		if def != null and not has_trait(tid):
			traits.append(def)


func add_trait(def: TraitDef) -> bool:
	if def == null or traits.size() >= MAX_TRAITS:
		return false
	if has_trait(def.id):
		return false
	traits.append(def)
	return true


func remove_trait(trait_id: StringName) -> bool:
	for i in traits.size():
		if traits[i].id == trait_id:
			traits.remove_at(i)
			return true
	return false


func has_trait(trait_id: StringName) -> bool:
	for t in traits:
		if t.id == trait_id:
			return true
	return false


func get_ids() -> PackedStringArray:
	var ids := PackedStringArray()
	for t in traits:
		ids.append(String(t.id))
	return ids


func combined_weight_for_need(need_id: StringName) -> float:
	if traits.is_empty():
		return 1.0
	var product := 1.0
	for t in traits:
		product *= t.weight_for_need(need_id)
	return product


func combined_decay_multiplier(need_id: StringName) -> float:
	if traits.is_empty():
		return 1.0
	var product := 1.0
	for t in traits:
		product *= t.decay_multiplier_for_need(need_id)
	return product


func average_spontaneity() -> float:
	if traits.is_empty():
		return 1.0
	var total := 0.0
	for t in traits:
		total += t.spontaneity
	return total / float(traits.size())


func whim_bias_tags() -> PackedStringArray:
	var out := PackedStringArray()
	for t in traits:
		for tag in t.whim_bias_tags:
			if not out.has(tag):
				out.append(tag)
	return out


func snapshot() -> Array:
	var out: Array = []
	for t in traits:
		out.append(String(t.id))
	return out
