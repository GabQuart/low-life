extends Node3D
## Cena principal: creator → 1 Sim jogável + N NPCs aleatórios + cômodo + UI + social.

var _player: SimController
var _npcs: Array[SimController] = []
var _player_body: ChibiCharacter
var _creator: CreatorUI
var _hud: NeedsHUD
var _friends: FriendsPanel
var _social_menu: SocialMenu
var _social: SocialDirector
var _clicker: ClickController
var _orbit: OrbitCamera
var _objects: Array = []
var _generator := CharacterGenerator.new()


func _ready() -> void:
	_setup_environment()
	var built := RoomBuilder.build(self)
	_objects = built["objects"]

	_social = SocialDirector.new()
	_social.name = "SocialDirector"
	add_child(_social)
	_social.setup(DataRegistry.friendship_config)

	_player_body = ChibiCharacter.new()
	_player_body.name = "SimPlayer"
	_player_body.position = Vector3(0.0, 0.0, 0.5)
	add_child(_player_body)

	_player = SimController.new()
	_player.name = "PlayerController"
	add_child(_player)
	_player.set_world_root(self)
	_player.set_social_director(_social)

	_spawn_random_npcs(false)

	_orbit = OrbitCamera.new()
	_orbit.name = "OrbitCamera"
	_orbit.set_focus_node(_player_body)
	_orbit.distance = 10.0
	_orbit.yaw = 0.85
	_orbit.pitch = 0.75
	add_child(_orbit)

	_clicker = ClickController.new()
	_clicker.name = "ClickController"
	add_child(_clicker)
	await get_tree().process_frame
	_clicker.setup(_orbit.get_camera(), null, self)
	_clicker.set_social_director(_social)
	_clicker.set_process(false)
	_clicker.set_process_unhandled_input(false)

	var hud_layer := CanvasLayer.new()
	hud_layer.name = "HUD"
	add_child(hud_layer)
	_hud = NeedsHUD.new()
	_hud.name = "NeedsHUD"
	hud_layer.add_child(_hud)
	_hud.visible = false

	_friends = FriendsPanel.new()
	_friends.name = "FriendsPanel"
	hud_layer.add_child(_friends)
	_friends.visible = false

	var social_layer := CanvasLayer.new()
	social_layer.name = "SocialLayer"
	social_layer.layer = 20
	add_child(social_layer)
	_social_menu = SocialMenu.new()
	_social_menu.name = "SocialMenu"
	social_layer.add_child(_social_menu)

	_social.set_ui(_social_menu, _friends)

	var creator_layer := CanvasLayer.new()
	creator_layer.name = "CreatorLayer"
	creator_layer.layer = 10
	add_child(creator_layer)
	_creator = CreatorUI.new()
	_creator.name = "CreatorUI"
	creator_layer.add_child(_creator)
	_creator.bind_preview(_player_body)
	_creator.confirmed.connect(_on_creator_confirmed)

	EventBus.status_message.emit(
		"Crie seu Sim (Sortear/R). Depois: %d NPC(s) + conversas sociais."
		% DataRegistry.random_npc_count()
	)
	print(
		"Low Life: cena pronta (creator + %d NPCs + social + cômodo). Objetos=%d"
		% [_npcs.size(), _objects.size()]
	)

	## Em headless (smoke/CI), confirma o creator automaticamente para exercitar IA.
	if DisplayServer.get_name() == "headless":
		await get_tree().process_frame
		_on_creator_confirmed(_creator.build_profile())
		_creator.visible = false
		_creator.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _spawn_random_npcs(enable_brains: bool) -> void:
	## Remove NPCs anteriores se re-spawnar.
	for ctrl in _npcs:
		if is_instance_valid(ctrl):
			var b = ctrl.body
			ctrl.queue_free()
			if b and is_instance_valid(b):
				b.queue_free()
	_npcs.clear()

	var count := DataRegistry.random_npc_count()
	var seed_base := DataRegistry.npc_seed_base()
	var points := DataRegistry.npc_spawn_points()
	var profiles := _generator.generate_many(count, seed_base, DataRegistry)

	for i in profiles.size():
		var profile: CharacterProfile = profiles[i]
		var body := ChibiCharacter.new()
		body.name = "SimNPC_%d" % (i + 1)
		var point := Vector3(1.6 + i * 0.8, 0.0, 1.2)
		if i < points.size():
			var p: Array = points[i]
			point = Vector3(float(p[0]), float(p[1]), float(p[2]))
		body.position = point
		add_child(body)

		var ctrl := SimController.new()
		ctrl.name = "NpcController_%d" % (i + 1)
		add_child(ctrl)
		ctrl.set_world_root(self)
		ctrl.set_social_director(_social)
		ctrl.setup(body, DataRegistry.need_defs, profile)
		ctrl.brain.enabled = enable_brains
		_npcs.append(ctrl)
		if _social:
			_social.register_sim(ctrl)
		print(
			"Low Life: NPC spawn seed=%d name=%s traits=%s"
			% [profile.generation_seed, profile.display_name, ",".join(Array(profile.trait_ids))]
		)


func _on_creator_confirmed(profile: CharacterProfile) -> void:
	_player.setup(_player_body, DataRegistry.need_defs, profile)
	_player.set_social_director(_social)
	_player_body.name = "Sim_%s" % profile.display_name
	if _social:
		_social.set_player(_player)

	_hud.visible = true
	_hud.bind_initial_values(_player.needs)
	_hud.set_title("%s — Necessidades" % profile.display_name)
	_friends.visible = true
	_friends.refresh(_player.sim_id, _social.sims if _social else [])

	_clicker.sim = _player
	_clicker.set_process(true)
	_clicker.set_process_unhandled_input(true)

	var npc_names: PackedStringArray = PackedStringArray()
	for ctrl in _npcs:
		if ctrl.brain:
			ctrl.brain.enabled = true
			## Mantém defaults do catálogo (altos); não zerar needs no spawn (PR 6).
		npc_names.append(ctrl.display_name)
		if _social:
			_social.register_sim(ctrl)

	var trait_text := ", ".join(Array(profile.trait_ids)) if profile.trait_ids.size() > 0 else "nenhum"
	EventBus.status_message.emit(
		"%s entrou (traços: %s). Clique num NPC para conversar. NPCs: %s."
		% [profile.display_name, trait_text, ", ".join(npc_names)]
	)
	print(
		"Low Life: creator confirmado — player=%s npcs=%s social=on"
		% [profile.display_name, ", ".join(npc_names)]
	)


func _setup_environment() -> void:
	var light := DirectionalLight3D.new()
	light.name = "Sun"
	light.rotation_degrees = Vector3(-48.0, 38.0, 0.0)
	light.light_color = ArtPalette.color("world", "sun_color", Color("FFF4E0"))
	light.light_energy = ArtPalette.float_value("world", "sun_energy", 0.95)
	light.shadow_enabled = true
	light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	add_child(light)

	# Fill suave para o lado sombra (clima diorama agradável).
	var fill := DirectionalLight3D.new()
	fill.name = "Fill"
	fill.rotation_degrees = Vector3(-25.0, -120.0, 0.0)
	fill.light_color = Color("D8E8F2")
	fill.light_energy = 0.28
	fill.shadow_enabled = false
	add_child(fill)

	var world_env := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = ArtPalette.color("world", "background", Color("E8F0F4"))
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = ArtPalette.color("world", "ambient", Color("D5E4EC"))
	env.ambient_light_energy = ArtPalette.float_value("world", "ambient_energy", 0.62)
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	env.ssao_enabled = false
	world_env.environment = env
	add_child(world_env)
