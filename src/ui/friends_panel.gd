class_name FriendsPanel
extends Control
## Lista de amigos com nível e barra de progresso + flash de level-up.

var _panel: PanelContainer
var _list: VBoxContainer
var _flash: Label
var _store: RelationshipStore
var _tracked: StringName = &""
var _name_by_id: Dictionary = {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor_right = 1.0
	anchor_bottom = 1.0
	_build()
	EventBus.friendship_changed.connect(_on_friendship_changed)
	EventBus.friendship_level_changed.connect(_on_level_changed)


func bind_store(store: RelationshipStore) -> void:
	_store = store


func set_tracked_sim(sim_id: StringName) -> void:
	_tracked = sim_id


func _build() -> void:
	_panel = PanelContainer.new()
	_panel.anchor_left = 1.0
	_panel.anchor_right = 1.0
	_panel.offset_left = -300
	_panel.offset_right = -16
	_panel.offset_top = 16
	_panel.custom_minimum_size = Vector2(280, 0)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_panel)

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
	_panel.add_theme_stylebox_override("panel", style)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	_panel.add_child(vbox)

	var title := Label.new()
	title.text = "Amigos"
	title.add_theme_font_size_override("font_size", 18)
	vbox.add_child(title)

	_flash = Label.new()
	_flash.visible = false
	_flash.add_theme_color_override("font_color", Color(0.95, 0.78, 0.35))
	_flash.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_flash)

	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 6)
	vbox.add_child(_list)

	var empty := Label.new()
	empty.name = "EmptyHint"
	empty.text = "Clique num NPC para conversar."
	empty.add_theme_color_override("font_color", Color(0.7, 0.75, 0.82))
	empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_list.add_child(empty)


func refresh(player_id: StringName, sims: Array) -> void:
	_tracked = player_id
	_name_by_id.clear()
	for s in sims:
		if s != null and is_instance_valid(s):
			_name_by_id[String(s.sim_id)] = s.display_name
	_rebuild_list()


func flash_level_up(_other_id: StringName, level_name: String) -> void:
	_flash.text = "↑ Amizade subiu: %s!" % level_name
	_flash.visible = true
	var tree := get_tree()
	if tree:
		tree.create_timer(2.8).timeout.connect(func() -> void:
			if is_instance_valid(_flash):
				_flash.visible = false
		, CONNECT_ONE_SHOT)


func _rebuild_list() -> void:
	for child in _list.get_children():
		child.queue_free()
	if _store == null or String(_tracked).is_empty():
		return
	var pairs := _store.all_pairs_for(_tracked)
	if pairs.is_empty():
		var empty := Label.new()
		empty.text = "Ainda sem vínculos. Converse com alguém!"
		empty.add_theme_color_override("font_color", Color(0.7, 0.75, 0.82))
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_list.add_child(empty)
		return

	for entry in pairs:
		var other_id := String(entry.get("other_id", ""))
		var display := str(_name_by_id.get(other_id, other_id))
		var row := VBoxContainer.new()
		row.add_theme_constant_override("separation", 2)

		var header := Label.new()
		header.text = "%s — %s (%.0f)" % [
			display,
			str(entry.get("level_name", "")),
			float(entry.get("value", 0.0)),
		]
		row.add_child(header)

		var bar := ProgressBar.new()
		bar.min_value = 0.0
		bar.max_value = 1.0
		bar.value = float(entry.get("progress", 0.0))
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0, 12)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var fill := StyleBoxFlat.new()
		fill.bg_color = Color(str(entry.get("color", "#4CAF7A")))
		fill.corner_radius_top_left = 4
		fill.corner_radius_top_right = 4
		fill.corner_radius_bottom_left = 4
		fill.corner_radius_bottom_right = 4
		bar.add_theme_stylebox_override("fill", fill)
		row.add_child(bar)
		_list.add_child(row)


func _on_friendship_changed(a: StringName, b: StringName, _old_v: float, _new_v: float) -> void:
	if a == _tracked or b == _tracked:
		_rebuild_list()


func _on_level_changed(a: StringName, b: StringName, _old_l: StringName, new_l: StringName, _value: float) -> void:
	if a == _tracked or b == _tracked:
		_rebuild_list()
		var other := b if a == _tracked else a
		var level_name := str(new_l)
		if _store:
			var level := _store.get_level(_tracked, other)
			level_name = str(level.get("display_name", new_l))
		flash_level_up(other, level_name)
