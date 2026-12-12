class_name FriendshipConfig
extends RefCounted
## Limiares de amizade, decaimento e cooldown (dados).

var min_value: float = 0.0
var max_value: float = 100.0
var default_value: float = 0.0
var decay_per_game_hour: float = 0.35
var decay_grace_game_hours: float = 2.0
var interaction_cooldown_seconds: float = 12.0
var conversation_duration_seconds: float = 3.2
var approach_distance: float = 1.05
## Ordenado por min_value crescente: {id, display_name, min_value, color}
var levels: Array[Dictionary] = []


static func from_dictionary(data: Dictionary) -> FriendshipConfig:
	var cfg := FriendshipConfig.new()
	cfg.min_value = float(data.get("min_value", 0.0))
	cfg.max_value = float(data.get("max_value", 100.0))
	cfg.default_value = float(data.get("default_value", 0.0))
	cfg.decay_per_game_hour = float(data.get("decay_per_game_hour", 0.35))
	cfg.decay_grace_game_hours = float(data.get("decay_grace_game_hours", 2.0))
	cfg.interaction_cooldown_seconds = float(data.get("interaction_cooldown_seconds", 12.0))
	cfg.conversation_duration_seconds = float(data.get("conversation_duration_seconds", 3.2))
	cfg.approach_distance = float(data.get("approach_distance", 1.05))
	cfg.levels.clear()
	for item in data.get("levels", []):
		if typeof(item) != TYPE_DICTIONARY:
			continue
		cfg.levels.append({
			"id": StringName(str(item.get("id", ""))),
			"display_name": str(item.get("display_name", "")),
			"min_value": float(item.get("min_value", 0.0)),
			"color": str(item.get("color", "#FFFFFF")),
		})
	if cfg.levels.is_empty():
		cfg.levels = [
			{"id": &"unknown", "display_name": "Desconhecido", "min_value": 0.0, "color": "#9AA3B2"},
			{"id": &"acquaintance", "display_name": "Conhecido", "min_value": 10.0, "color": "#6E9CC8"},
			{"id": &"friend", "display_name": "Amigo", "min_value": 35.0, "color": "#4CAF7A"},
			{"id": &"best_friend", "display_name": "Melhor amigo", "min_value": 70.0, "color": "#E0A03D"},
		]
	cfg.levels.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a.get("min_value", 0.0)) < float(b.get("min_value", 0.0))
	)
	return cfg


func level_for_value(value: float) -> Dictionary:
	if levels.is_empty():
		return {
			"id": &"unknown",
			"display_name": "Desconhecido",
			"min_value": 0.0,
			"color": "#9AA3B2",
		}
	var chosen: Dictionary = levels[0]
	for level in levels:
		if value + 0.0001 >= float(level.get("min_value", 0.0)):
			chosen = level
	return chosen


func level_id_for_value(value: float) -> StringName:
	return level_for_value(value).get("id", &"unknown") as StringName


func next_level_threshold(value: float) -> float:
	var current := level_for_value(value)
	var current_min := float(current.get("min_value", 0.0))
	for level in levels:
		var mn := float(level.get("min_value", 0.0))
		if mn > current_min:
			return mn
	return max_value


func progress_to_next(value: float) -> float:
	var current := level_for_value(value)
	var lo := float(current.get("min_value", 0.0))
	var hi := next_level_threshold(value)
	if hi <= lo:
		return 1.0
	return clampf((value - lo) / (hi - lo), 0.0, 1.0)


func clamp_value(value: float) -> float:
	return clampf(value, min_value, max_value)
