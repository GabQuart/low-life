class_name CreatorUI
extends Control
## Tela de creator v0: nome, aparência e traços. Só UI — perfil sai como dados.

signal confirmed(profile: CharacterProfile)
signal cancelled

var preview_character: ChibiCharacter

var _name_edit: LineEdit
var _body_label: Label
var _hair_label: Label
var _eye_label: Label
var _skin_label: Label
var _outfit_label: Label
var _hair_color_label: Label
var _traits_box: VBoxContainer
var _summary_label: Label
var _seed_label: Label

var _body_ids: Array[StringName] = []
var _hair_ids: Array[StringName] = []
var _eye_ids: Array[StringName] = []
var _skin_ids: Array[StringName] = []
var _outfit_ids: Array[StringName] = []
var _hair_color_index: int = 0
var _body_index: int = 0
var _hair_index: int = 0
var _eye_index: int = 0
var _skin_index: int = 0
var _outfit_index: int = 0
var _selected_traits: Dictionary = {} ## StringName -> bool
var _last_random_seed: int = 0
var _body_scale: float = 1.0
var _body_tint: Color = Color(1, 1, 1, 1)
var _generator := CharacterGenerator.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_load_option_ids()
	_build_ui()
	_refresh_labels()
	_apply_preview()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_randomize_appearance") or (
		event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_R
	):
		randomize_appearance()
		get_viewport().set_input_as_handled()


func bind_preview(character: ChibiCharacter) -> void:
	preview_character = character
	_apply_preview()


func build_profile() -> CharacterProfile:
	var profile := CharacterProfile.new()
	profile.sim_id = &"sim_01"
	var typed := _name_edit.text.strip_edges() if _name_edit else ""
	profile.display_name = typed if not typed.is_empty() else "Márcio"
	profile.player_controlled = true
	profile.trait_ids = _selected_trait_ids()
	profile.generation_seed = _last_random_seed
	var hair_color := _current_hair_color()
	var body_id := _body_ids[_body_index] if not _body_ids.is_empty() else CharacterAppearance.BODY_PRIMITIVE
	profile.appearance = DataRegistry.build_appearance(
		_hair_ids[_hair_index],
		_eye_ids[_eye_index],
		_skin_ids[_skin_index],
		_outfit_ids[_outfit_index],
		hair_color,
		body_id,
		_body_scale,
		_body_tint
	)
	profile.appearance.hair_color = hair_color
	return profile


func randomize_appearance(seed_value: int = 0) -> void:
	if seed_value == 0:
		seed_value = int(Time.get_unix_time_from_system()) ^ randi()
	_last_random_seed = seed_value
	var profile := _generator.generate(seed_value, DataRegistry, &"sim_01")
	profile.player_controlled = true
	_apply_profile_to_ui(profile)
	_apply_preview()
	EventBus.status_message.emit("Aparência sorteada (seed %d): %s" % [seed_value, profile.display_name])


func _apply_profile_to_ui(profile: CharacterProfile) -> void:
	if _name_edit:
		_name_edit.text = profile.display_name
	_body_index = _index_of(_body_ids, profile.appearance.body_id)
	_body_scale = profile.appearance.body_scale
	_body_tint = profile.appearance.body_tint
	_hair_index = _index_of(_hair_ids, profile.appearance.hair_style_id)
	_eye_index = _index_of(_eye_ids, profile.appearance.eye_style_id)
	_skin_index = _index_of(_skin_ids, profile.appearance.skin_tone_id)
	_outfit_index = _index_of(_outfit_ids, profile.appearance.outfit_id)
	_hair_color_index = _index_of_color(profile.appearance.hair_color)
	_selected_traits.clear()
	for tid in profile.trait_ids:
		_selected_traits[StringName(tid)] = true
	_sync_trait_checkboxes()
	_refresh_labels()
	if _seed_label:
		_seed_label.text = "Seed sorteio: %d" % profile.generation_seed


func _load_option_ids() -> void:
	_body_ids = DataRegistry.body_ids()
	## Abre no primeiro body glTF completo quando existir (não no fallback de primitivas).
	var full := DataRegistry.full_body_ids()
	if not full.is_empty():
		_body_index = _index_of(_body_ids, full[0])
		var body_def: Dictionary = DataRegistry.get_body(full[0])
		_body_scale = float(body_def.get("default_scale", 0.55))
	_hair_ids = DataRegistry.hair_style_ids()
	_eye_ids = DataRegistry.eye_style_ids()
	_skin_ids = DataRegistry.skin_tone_ids()
	_outfit_ids = DataRegistry.outfit_ids()
	if _body_ids.is_empty():
		_body_ids = [CharacterAppearance.BODY_PRIMITIVE]
	if _hair_ids.is_empty():
		_hair_ids = [&"hair_short"]
	if _eye_ids.is_empty():
		_eye_ids = [&"eyes_dots"]
	if _skin_ids.is_empty():
		_skin_ids = [&"skin_light"]
	if _outfit_ids.is_empty():
		_outfit_ids = [&"outfit_blue"]


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.08, 0.09, 0.11, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	var panel := PanelContainer.new()
	panel.position = Vector2(24, 24)
	panel.custom_minimum_size = Vector2(420, 680)
	add_child(panel)

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.14, 0.16, 0.2, 0.94)
	style.corner_radius_top_left = 12
	style.corner_radius_top_right = 12
	style.corner_radius_bottom_left = 12
	style.corner_radius_bottom_right = 12
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 14
	style.content_margin_bottom = 14
	panel.add_theme_stylebox_override("panel", style)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(388, 652)
	panel.add_child(scroll)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 10)
	scroll.add_child(vbox)

	var title := Label.new()
	title.text = "Creator — quem vai morar aqui?"
	title.add_theme_font_size_override("font_size", 22)
	vbox.add_child(title)

	var hint := Label.new()
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.text = "Escolha nome, aparência e até 3 traços. Use Sortear (ou R) para gerar a partir do catálogo/assets."
	vbox.add_child(hint)

	vbox.add_child(_section_label("Nome"))
	_name_edit = LineEdit.new()
	_name_edit.text = "Márcio"
	_name_edit.placeholder_text = "Nome do Sim"
	_name_edit.max_length = 24
	vbox.add_child(_name_edit)

	_body_label = _add_cycle_row(vbox, "Corpo", func(): _cycle_body(-1), func(): _cycle_body(1))
	_hair_label = _add_cycle_row(vbox, "Cabelo", func(): _cycle_hair(-1), func(): _cycle_hair(1))
	_hair_color_label = _add_cycle_row(vbox, "Cor do cabelo", func(): _cycle_hair_color(-1), func(): _cycle_hair_color(1))
	_eye_label = _add_cycle_row(vbox, "Olhos", func(): _cycle_eyes(-1), func(): _cycle_eyes(1))
	_skin_label = _add_cycle_row(vbox, "Pele", func(): _cycle_skin(-1), func(): _cycle_skin(1))
	_outfit_label = _add_cycle_row(vbox, "Roupa", func(): _cycle_outfit(-1), func(): _cycle_outfit(1))

	vbox.add_child(_section_label("Traços (até 3)"))
	_traits_box = VBoxContainer.new()
	_traits_box.add_theme_constant_override("separation", 4)
	vbox.add_child(_traits_box)
	for trait_id in DataRegistry.all_trait_ids():
		var def: TraitDef = DataRegistry.get_trait(trait_id)
		var check := CheckBox.new()
		check.text = "%s — %s" % [def.display_name, def.description]
		check.button_pressed = false
		check.toggled.connect(_on_trait_toggled.bind(trait_id, check))
		_traits_box.add_child(check)

	_summary_label = Label.new()
	_summary_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_summary_label.text = "Traços: (nenhum)"
	vbox.add_child(_summary_label)

	_seed_label = Label.new()
	_seed_label.text = "Seed sorteio: —"
	vbox.add_child(_seed_label)

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	vbox.add_child(buttons)

	var random_btn := Button.new()
	random_btn.text = "Sortear (R)"
	random_btn.pressed.connect(func() -> void: randomize_appearance())
	buttons.add_child(random_btn)

	var start_btn := Button.new()
	start_btn.text = "Entrar na casa"
	start_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	start_btn.pressed.connect(_on_confirm)
	buttons.add_child(start_btn)

	var tip := Label.new()
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.text = "NPCs aleatórios no cômodo usam o mesmo gerador (seed). Assets em assets/characters/<slot>/ entram sozinhos no catálogo."
	vbox.add_child(tip)


func _section_label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 16)
	return label


func _add_cycle_row(parent: Control, title: String, on_prev: Callable, on_next: Callable) -> Label:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)

	var prev := Button.new()
	prev.text = "<"
	prev.custom_minimum_size = Vector2(36, 0)
	prev.pressed.connect(on_prev)
	row.add_child(prev)

	var label := Label.new()
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.text = title
	row.add_child(label)

	var next := Button.new()
	next.text = ">"
	next.custom_minimum_size = Vector2(36, 0)
	next.pressed.connect(on_next)
	row.add_child(next)
	return label


func _cycle_body(delta: int) -> void:
	_body_index = posmod(_body_index + delta, _body_ids.size())
	var body_def: Dictionary = DataRegistry.get_body(_body_ids[_body_index])
	_body_scale = float(body_def.get("default_scale", 1.0))
	_body_tint = Color(1, 1, 1, 1)
	_refresh_labels()
	_apply_preview()


func _cycle_hair(delta: int) -> void:
	_hair_index = posmod(_hair_index + delta, _hair_ids.size())
	_refresh_labels()
	_apply_preview()


func _cycle_eyes(delta: int) -> void:
	_eye_index = posmod(_eye_index + delta, _eye_ids.size())
	_refresh_labels()
	_apply_preview()


func _cycle_skin(delta: int) -> void:
	_skin_index = posmod(_skin_index + delta, _skin_ids.size())
	_refresh_labels()
	_apply_preview()


func _cycle_outfit(delta: int) -> void:
	_outfit_index = posmod(_outfit_index + delta, _outfit_ids.size())
	_refresh_labels()
	_apply_preview()


func _cycle_hair_color(delta: int) -> void:
	var colors := DataRegistry.hair_colors
	if colors.is_empty():
		return
	_hair_color_index = posmod(_hair_color_index + delta, colors.size())
	_refresh_labels()
	_apply_preview()


func _on_trait_toggled(pressed: bool, trait_id: StringName, check: CheckBox) -> void:
	if pressed:
		if _selected_traits.size() >= TraitSet.MAX_TRAITS:
			check.set_pressed_no_signal(false)
			EventBus.status_message.emit("No máximo %d traços." % TraitSet.MAX_TRAITS)
			return
		_selected_traits[trait_id] = true
	else:
		_selected_traits.erase(trait_id)
	_refresh_summary()


func _selected_trait_ids() -> PackedStringArray:
	var ids := PackedStringArray()
	for key in _selected_traits.keys():
		ids.append(String(key))
	return ids


func _current_hair_color() -> Color:
	var colors := DataRegistry.hair_colors
	if colors.is_empty():
		return Color("2B2B2B")
	return Color.html(colors[_hair_color_index])


func _refresh_labels() -> void:
	_body_label.text = "Corpo: %s" % _option_display("bodies", _body_ids[_body_index])
	_hair_label.text = "Cabelo: %s" % _option_display("hair_styles", _hair_ids[_hair_index])
	_eye_label.text = "Olhos: %s" % _option_display("eye_styles", _eye_ids[_eye_index])
	_skin_label.text = "Pele: %s" % _option_display("skin_tones", _skin_ids[_skin_index])
	_outfit_label.text = "Roupa: %s" % _option_display("outfits", _outfit_ids[_outfit_index])
	var colors := DataRegistry.hair_colors
	if colors.is_empty():
		_hair_color_label.text = "Cor do cabelo: padrão"
	else:
		_hair_color_label.text = "Cor do cabelo: %s" % colors[_hair_color_index]
	_refresh_summary()


func _option_display(catalog_key: String, id: StringName) -> String:
	var catalog := DataRegistry.appearance_catalog()
	var bucket: Dictionary = catalog.get(catalog_key, {})
	var item: Dictionary = bucket.get(id, {})
	var name := str(item.get("display_name", id))
	var source := str(item.get("source", "primitive"))
	if source == "asset" or str(item.get("kind", "")) == "full_body":
		return "%s [gltf]" % name
	return name


func _refresh_summary() -> void:
	var ids := _selected_trait_ids()
	if ids.is_empty():
		_summary_label.text = "Traços: (nenhum)"
		return
	var names: PackedStringArray = PackedStringArray()
	for tid in ids:
		var def: TraitDef = DataRegistry.get_trait(StringName(tid))
		names.append(def.display_name if def else tid)
	_summary_label.text = "Traços: " + ", ".join(names)


func _sync_trait_checkboxes() -> void:
	if _traits_box == null:
		return
	for child in _traits_box.get_children():
		if child is CheckBox:
			## Texto começa com display_name — marcamos via busca nos ids selecionados.
			pass
	## Reconstrói estado a partir dos ids: percorre defs na mesma ordem de criação.
	var i := 0
	for trait_id in DataRegistry.all_trait_ids():
		if i >= _traits_box.get_child_count():
			break
		var check := _traits_box.get_child(i) as CheckBox
		if check:
			check.set_pressed_no_signal(_selected_traits.has(trait_id))
		i += 1


func _index_of(ids: Array[StringName], id: StringName) -> int:
	for i in ids.size():
		if ids[i] == id:
			return i
	return 0


func _index_of_color(color: Color) -> int:
	var colors := DataRegistry.hair_colors
	var hex := color.to_html(false).to_upper()
	for i in colors.size():
		if str(colors[i]).to_upper().replace("#", "") == hex or Color.html(str(colors[i])).is_equal_approx(color):
			return i
	return 0


func _apply_preview() -> void:
	if preview_character == null:
		return
	var profile := build_profile()
	preview_character.apply_appearance(profile.appearance)


func _on_confirm() -> void:
	var profile := build_profile()
	EventBus.character_created.emit(profile)
	confirmed.emit(profile)
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
