class_name SocialMenu
extends Control
## Menu de interações sociais ao clicar num NPC.

signal topic_chosen(npc: SimController, topic: TopicDef)
signal closed

var _panel: PanelContainer
var _title: Label
var _subtitle: Label
var _list: VBoxContainer
var _cooldown_label: Label
var _npc: SimController


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	anchor_right = 1.0
	anchor_bottom = 1.0
	_build()


func _build() -> void:
	var dim := ColorRect.new()
	dim.name = "Dim"
	dim.color = Color(0.05, 0.07, 0.1, 0.35)
	dim.anchor_right = 1.0
	dim.anchor_bottom = 1.0
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			close()
	)
	add_child(dim)

	_panel = PanelContainer.new()
	_panel.position = Vector2(420, 120)
	_panel.custom_minimum_size = Vector2(320, 0)
	add_child(_panel)

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.12, 0.14, 0.18, 0.92)
	style.corner_radius_top_left = 12
	style.corner_radius_top_right = 12
	style.corner_radius_bottom_left = 12
	style.corner_radius_bottom_right = 12
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	style.border_width_left = 2
	style.border_width_top = 2
	style.border_width_right = 2
	style.border_width_bottom = 2
	style.border_color = Color(0.42, 0.62, 0.78, 0.85)
	_panel.add_theme_stylebox_override("panel", style)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	_panel.add_child(vbox)

	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 18)
	_title.text = "Conversar"
	vbox.add_child(_title)

	_subtitle = Label.new()
	_subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_subtitle.add_theme_color_override("font_color", Color(0.75, 0.8, 0.88))
	vbox.add_child(_subtitle)

	_cooldown_label = Label.new()
	_cooldown_label.add_theme_color_override("font_color", Color(0.95, 0.72, 0.45))
	_cooldown_label.visible = false
	vbox.add_child(_cooldown_label)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 280)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)

	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 6)
	scroll.add_child(_list)

	var cancel := Button.new()
	cancel.text = "Fechar"
	cancel.pressed.connect(close)
	vbox.add_child(cancel)


func open_for(
	npc: SimController,
	topics: Array,
	on_cooldown: bool,
	cooldown_remaining: float,
	level_name: String,
	friendship_value: float
) -> void:
	_npc = npc
	_title.text = "Conversar com %s" % (npc.display_name if npc else "NPC")
	_subtitle.text = "Relação: %s (%.0f)" % [level_name, friendship_value]
	_cooldown_label.visible = on_cooldown
	if on_cooldown:
		_cooldown_label.text = "Cooldown: %.0fs — escolha depois." % ceil(cooldown_remaining)

	for child in _list.get_children():
		child.queue_free()

	for item in topics:
		var topic := item as TopicDef
		if topic == null:
			continue
		var btn := Button.new()
		btn.text = "%s  %s" % [topic.icon, topic.display_name]
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.disabled = on_cooldown
		btn.tooltip_text = "Amizade base %+0.0f · Social/Diversão conforme o assunto" % topic.base_friendship
		var captured := topic
		btn.pressed.connect(func() -> void:
			if _npc == null or captured == null:
				return
			topic_chosen.emit(_npc, captured)
			close()
		)
		_list.add_child(btn)

	visible = true


func close() -> void:
	visible = false
	_npc = null
	closed.emit()


func is_open() -> bool:
	return visible
