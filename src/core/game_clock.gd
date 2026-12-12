extends Node
## Relógio do mundo. Velocidade vem de data/world/game_clock.json.

signal time_advanced(game_hours: float, total_game_hours: float)

const CONFIG_PATH := "res://data/world/game_clock.json"

## Quantas horas de jogo passam por segundo real (protótipo).
@export var game_hours_per_real_second: float = 0.12

var total_game_hours: float = 8.0 ## Começa de manhã.
var paused: bool = false
var _config_loaded: bool = false


func _ready() -> void:
	reload_config()


func reload_config() -> void:
	if not FileAccess.file_exists(CONFIG_PATH):
		_config_loaded = true
		return
	var file := FileAccess.open(CONFIG_PATH, FileAccess.READ)
	if file == null:
		_config_loaded = true
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		_config_loaded = true
		return
	var data: Dictionary = parsed
	game_hours_per_real_second = float(data.get("game_hours_per_real_second", game_hours_per_real_second))
	total_game_hours = float(data.get("start_total_game_hours", total_game_hours))
	_config_loaded = true


func _process(delta: float) -> void:
	if paused:
		return
	var advanced := game_hours_per_real_second * delta
	total_game_hours += advanced
	time_advanced.emit(advanced, total_game_hours)


func get_time_of_day_hours() -> float:
	return fmod(total_game_hours, 24.0)


func format_clock() -> String:
	var h := int(get_time_of_day_hours())
	var m := int((get_time_of_day_hours() - h) * 60.0)
	return "%02d:%02d" % [h, m]
