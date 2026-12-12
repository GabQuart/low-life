class_name NeedsHUD
extends Control
## UI só observa EventBus / estado — sem regra de negócio.

var _bars: Dictionary = {} ## need_id -> ProgressBar
var _labels: Dictionary = {}
var _clock_label: Label
var _status_label: Label
var _queue_label: Label
var _title_label: Label
var _tracked_sim: StringName = &"sim_01"


func _ready() -> void:
	_build_ui()
	EventBus.need_changed.connect(_on_need_changed)
	EventBus.queue_changed.connect(_on_queue_changed)
	EventBus.status_message.connect(_on_status)
	EventBus.action_started.connect(_on_action_started)
	set_process(true)


func set_title(text: String) -> void:
	if _title_label:
		_title_label.text = text


func bind_initial_values(needs: NeedSystem) -> void:
	_tracked_sim = needs.sim_id
	for need_id in needs.defs.keys():
		_update_bar(need_id, needs.get_value(need_id), (needs.defs[need_id] as NeedDef).max_value)


func _process(_delta: float) -> void:
	if _clock_label:
		_clock_label.text = "Relógio: %s" % GameClock.format_clock()


func _build_ui() -> void:
	anchor_right = 1.0
	anchor_bottom = 1.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	var panel := PanelContainer.new()
	panel.position = Vector2(16, 16)
	panel.custom_minimum_size = Vector2(280, 0)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel)

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.12, 0.14, 0.18, 0.78)
	style.corner_radius_top_left = 10
	style.corner_radius_top_right = 10
	style.corner_radius_bottom_left = 10
	style.corner_radius_bottom_right = 10
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	panel.add_theme_stylebox_override("panel", style)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	panel.add_child(vbox)

	_title_label = Label.new()
	_title_label.text = "Low Life — Necessidades"
	_title_label.add_theme_font_size_override("font_size", 18)
	vbox.add_child(_title_label)

	_clock_label = Label.new()
	_clock_label.text = "Relógio: --:--"
	vbox.add_child(_clock_label)

	for need_id in DataRegistry.all_need_ids():
		var def: NeedDef = DataRegistry.get_need(need_id)
		var row := VBoxContainer.new()
		row.add_theme_constant_override("separation", 2)
		vbox.add_child(row)

		var name_label := Label.new()
		name_label.text = "%s: 100" % def.display_name
		row.add_child(name_label)
		_labels[need_id] = name_label

		var bar := ProgressBar.new()
		bar.min_value = 0.0
		bar.max_value = def.max_value
		bar.value = def.default_value
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0, 16)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var fill := StyleBoxFlat.new()
		fill.bg_color = def.color
		fill.corner_radius_top_left = 4
		fill.corner_radius_top_right = 4
		fill.corner_radius_bottom_left = 4
		fill.corner_radius_bottom_right = 4
		bar.add_theme_stylebox_override("fill", fill)
		row.add_child(bar)
		_bars[need_id] = bar

	_queue_label = Label.new()
	_queue_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_queue_label.text = "Fila: (vazia)"
	vbox.add_child(_queue_label)

	_status_label = Label.new()
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_label.text = "Clique no chão para andar. Clique em um objeto para enfileirar ação. X cancela a do meio."
	vbox.add_child(_status_label)


func _on_need_changed(sim_id: StringName, need_id: StringName, value: float, max_value: float) -> void:
	if sim_id != _tracked_sim:
		return
	_update_bar(need_id, value, max_value)


func _update_bar(need_id: StringName, value: float, max_value: float) -> void:
	if _bars.has(need_id):
		var bar: ProgressBar = _bars[need_id]
		bar.max_value = max_value
		bar.value = value
	if _labels.has(need_id):
		var def: NeedDef = DataRegistry.get_need(need_id)
		var label_name := def.display_name if def else String(need_id)
		(_labels[need_id] as Label).text = "%s: %d" % [label_name, int(round(value))]


func _on_queue_changed(sim_id: StringName, labels: PackedStringArray) -> void:
	if sim_id != _tracked_sim:
		return
	if labels.is_empty():
		_queue_label.text = "Fila: (vazia)"
	else:
		_queue_label.text = "Fila: " + ", ".join(labels)


func _on_status(text: String) -> void:
	_status_label.text = text


func _on_action_started(sim_id: StringName, action_label: String) -> void:
	if sim_id != _tracked_sim:
		return
	_status_label.text = "Executando: %s" % action_label
