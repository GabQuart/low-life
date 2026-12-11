extends Node
## Relógio do mundo. 1 segundo real ≈ `seconds_per_game_hour` horas de jogo no MVP acelerado.

signal time_advanced(game_hours: float, total_game_hours: float)

## Quantas horas de jogo passam por segundo real (protótipo acelerado).
@export var game_hours_per_real_second: float = 0.35

var total_game_hours: float = 8.0 ## Começa de manhã.
var paused: bool = false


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
