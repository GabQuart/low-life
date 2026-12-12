class_name RelationshipStore
extends RefCounted
## Amizade por par de sims (ordem canônica). Serializável para save futuro.

var config: FriendshipConfig
## pair_key -> { "value": float, "last_contact_game_hours": float }
var _pairs: Dictionary = {}
## pair_key -> tempo restante de cooldown em segundos reais
var _cooldowns: Dictionary = {}


func setup(p_config: FriendshipConfig) -> void:
	config = p_config
	if config == null:
		config = FriendshipConfig.new()


func clear() -> void:
	_pairs.clear()
	_cooldowns.clear()


static func pair_key(a: StringName, b: StringName) -> String:
	var sa := String(a)
	var sb := String(b)
	if sa == sb:
		return sa
	if sa < sb:
		return "%s|%s" % [sa, sb]
	return "%s|%s" % [sb, sa]


func ensure_pair(a: StringName, b: StringName) -> void:
	if a == b:
		return
	var key := pair_key(a, b)
	if _pairs.has(key):
		return
	_pairs[key] = {
		"value": config.default_value if config else 0.0,
		"last_contact_game_hours": -9999.0,
	}


func get_value(a: StringName, b: StringName) -> float:
	if a == b:
		return config.max_value if config else 100.0
	ensure_pair(a, b)
	return float(_pairs[pair_key(a, b)].get("value", 0.0))


func get_level(a: StringName, b: StringName) -> Dictionary:
	return config.level_for_value(get_value(a, b))


func get_level_id(a: StringName, b: StringName) -> StringName:
	return config.level_id_for_value(get_value(a, b))


func set_value(a: StringName, b: StringName, value: float, game_hours: float = -1.0) -> Dictionary:
	## Retorna {old_value, new_value, old_level, new_level, changed_level}
	ensure_pair(a, b)
	var key := pair_key(a, b)
	var entry: Dictionary = _pairs[key]
	var old_value := float(entry.get("value", 0.0))
	var new_value := config.clamp_value(value)
	var old_level := config.level_id_for_value(old_value)
	var new_level := config.level_id_for_value(new_value)
	entry["value"] = new_value
	if game_hours >= 0.0:
		entry["last_contact_game_hours"] = game_hours
	_pairs[key] = entry
	return {
		"old_value": old_value,
		"new_value": new_value,
		"old_level": old_level,
		"new_level": new_level,
		"changed_level": old_level != new_level,
	}


func add_friendship(a: StringName, b: StringName, delta: float, game_hours: float) -> Dictionary:
	return set_value(a, b, get_value(a, b) + delta, game_hours)


func mark_contact(a: StringName, b: StringName, game_hours: float) -> void:
	ensure_pair(a, b)
	var key := pair_key(a, b)
	var entry: Dictionary = _pairs[key]
	entry["last_contact_game_hours"] = game_hours
	_pairs[key] = entry


func start_cooldown(a: StringName, b: StringName, seconds: float = -1.0) -> void:
	var dur := seconds
	if dur < 0.0:
		dur = config.interaction_cooldown_seconds if config else 12.0
	_cooldowns[pair_key(a, b)] = maxf(dur, 0.0)


func is_on_cooldown(a: StringName, b: StringName) -> bool:
	return get_cooldown_remaining(a, b) > 0.0


func get_cooldown_remaining(a: StringName, b: StringName) -> float:
	return float(_cooldowns.get(pair_key(a, b), 0.0))


func tick_cooldowns(delta_seconds: float) -> void:
	if delta_seconds <= 0.0:
		return
	var keys: Array = _cooldowns.keys()
	for key in keys:
		var left := float(_cooldowns[key]) - delta_seconds
		if left <= 0.0:
			_cooldowns.erase(key)
		else:
			_cooldowns[key] = left


func tick_decay(game_hours_advanced: float, total_game_hours: float) -> Array[Dictionary]:
	## Retorna lista de mudanças de nível por decaimento.
	var changes: Array[Dictionary] = []
	if config == null or game_hours_advanced <= 0.0:
		return changes
	var grace := config.decay_grace_game_hours
	var rate := config.decay_per_game_hour
	for key in _pairs.keys():
		var entry: Dictionary = _pairs[key]
		var last := float(entry.get("last_contact_game_hours", -9999.0))
		var idle := total_game_hours - last
		if idle < grace:
			continue
		var old_value := float(entry.get("value", 0.0))
		if old_value <= config.min_value:
			continue
		var loss := rate * game_hours_advanced
		var new_value := config.clamp_value(old_value - loss)
		if is_equal_approx(old_value, new_value):
			continue
		var old_level := config.level_id_for_value(old_value)
		var new_level := config.level_id_for_value(new_value)
		entry["value"] = new_value
		_pairs[key] = entry
		if old_level != new_level:
			var parts: PackedStringArray = PackedStringArray(String(key).split("|"))
			changes.append({
				"a": StringName(parts[0] if parts.size() > 0 else ""),
				"b": StringName(parts[1] if parts.size() > 1 else ""),
				"old_value": old_value,
				"new_value": new_value,
				"old_level": old_level,
				"new_level": new_level,
			})
	return changes


func all_pairs_for(sim_id: StringName) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var sid := String(sim_id)
	for key in _pairs.keys():
		var parts: PackedStringArray = PackedStringArray(String(key).split("|"))
		if parts.size() != 2:
			continue
		if parts[0] != sid and parts[1] != sid:
			continue
		var other := parts[1] if parts[0] == sid else parts[0]
		var value := float(_pairs[key].get("value", 0.0))
		var level := config.level_for_value(value)
		out.append({
			"other_id": StringName(other),
			"value": value,
			"level_id": level.get("id", &"unknown"),
			"level_name": str(level.get("display_name", "")),
			"progress": config.progress_to_next(value),
			"color": str(level.get("color", "#FFFFFF")),
		})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a.get("value", 0.0)) > float(b.get("value", 0.0))
	)
	return out


func to_dictionary() -> Dictionary:
	return {
		"pairs": _pairs.duplicate(true),
		"cooldowns": _cooldowns.duplicate(true),
	}


func from_dictionary(data: Dictionary) -> void:
	_pairs = (data.get("pairs", {}) as Dictionary).duplicate(true)
	_cooldowns = (data.get("cooldowns", {}) as Dictionary).duplicate(true)
