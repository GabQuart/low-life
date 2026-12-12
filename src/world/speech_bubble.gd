class_name SpeechBubble
extends Node3D
## Balão de fala simples acima do personagem (texto/ícone). Estilo toon do protótipo.

var _label: Label3D
var _lifetime: float = 2.2
var _fade: float = 0.45
var _age: float = 0.0
var _base_y: float = 1.85


func _ready() -> void:
	_label = Label3D.new()
	_label.name = "BubbleLabel"
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.font_size = 42
	_label.outline_size = 8
	_label.modulate = Color(0.12, 0.14, 0.18, 1.0)
	_label.outline_modulate = Color(1.0, 0.98, 0.94, 1.0)
	_label.pixel_size = 0.012
	_label.position = Vector3(0.0, _base_y, 0.0)
	_label.no_depth_test = true
	add_child(_label)
	set_process(true)


func show_text(text: String, lifetime: float = 2.2, color: Color = Color(0.12, 0.14, 0.18, 1.0)) -> void:
	if _label == null:
		return
	_label.text = text
	_label.modulate = color
	_lifetime = maxf(lifetime, 0.4)
	_age = 0.0
	_label.position = Vector3(0.0, _base_y, 0.0)
	visible = true


func show_icon_and_text(icon: String, text: String, lifetime: float = 2.2) -> void:
	var combined := text if icon.is_empty() else "%s %s" % [icon, text]
	show_text(combined, lifetime)


func _process(delta: float) -> void:
	if not visible or _label == null:
		return
	_age += delta
	## Sobe levemente.
	_label.position.y = _base_y + minf(_age, 0.6) * 0.12
	if _age >= _lifetime - _fade:
		var t := 1.0 - clampf((_lifetime - _age) / _fade, 0.0, 1.0)
		var c := _label.modulate
		c.a = 1.0 - t
		_label.modulate = c
	if _age >= _lifetime:
		visible = false
		queue_free()
