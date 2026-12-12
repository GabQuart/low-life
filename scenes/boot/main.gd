extends Node3D
## Cena principal: creator → 1 Sim jogável + 1 NPC autônomo + cômodo + UI.

var _player: SimController
var _npc: SimController
var _player_body: ChibiCharacter
var _npc_body: ChibiCharacter
var _creator: CreatorUI
var _hud: NeedsHUD
var _clicker: ClickController
var _orbit: OrbitCamera
var _objects: Array = []


func _ready() -> void:
	_setup_environment()
	var built := RoomBuilder.build(self)
	_objects = built["objects"]

	_player_body = ChibiCharacter.new()
	_player_body.name = "SimPlayer"
	_player_body.position = Vector3(0.0, 0.0, 0.5)
	add_child(_player_body)

	_npc_body = ChibiCharacter.new()
	_npc_body.name = "SimNPC"
	_npc_body.position = Vector3(1.6, 0.0, 1.2)
	add_child(_npc_body)

	_player = SimController.new()
	_player.name = "PlayerController"
	add_child(_player)
	_player.set_world_root(self)

	_npc = SimController.new()
	_npc.name = "NpcController"
	add_child(_npc)
	_npc.set_world_root(self)

	# Preview do creator no corpo do jogador; NPC já nasce com preset.
	var npc_profile := CharacterProfile.make_npc_roommate()
	_npc.setup(_npc_body, DataRegistry.need_defs, npc_profile)
	## NPC espera o creator terminar para começar a agir (evita competir na intro).
	_npc.brain.enabled = false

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
	_clicker.set_process(false)
	_clicker.set_process_unhandled_input(false)

	var hud_layer := CanvasLayer.new()
	hud_layer.name = "HUD"
	add_child(hud_layer)
	_hud = NeedsHUD.new()
	_hud.name = "NeedsHUD"
	hud_layer.add_child(_hud)
	_hud.visible = false

	var creator_layer := CanvasLayer.new()
	creator_layer.name = "CreatorLayer"
	creator_layer.layer = 10
	add_child(creator_layer)
	_creator = CreatorUI.new()
	_creator.name = "CreatorUI"
	creator_layer.add_child(_creator)
	_creator.bind_preview(_player_body)
	_creator.confirmed.connect(_on_creator_confirmed)

	EventBus.status_message.emit("Crie seu Sim para começar. O colega Lila entra depois com IA autônoma.")
	print(
		"Low Life: cena principal pronta (creator + 2 Sims + cômodo). Objetos=%d"
		% _objects.size()
	)

	## Em headless (smoke/CI), confirma o creator automaticamente para exercitar IA.
	if DisplayServer.get_name() == "headless":
		await get_tree().process_frame
		_on_creator_confirmed(_creator.build_profile())
		_creator.visible = false
		_creator.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _on_creator_confirmed(profile: CharacterProfile) -> void:
	_player.setup(_player_body, DataRegistry.need_defs, profile)
	_player_body.name = "Sim_%s" % profile.display_name

	_hud.visible = true
	_hud.bind_initial_values(_player.needs)
	_hud.set_title("%s — Necessidades" % profile.display_name)

	_clicker.sim = _player
	_clicker.set_process(true)
	_clicker.set_process_unhandled_input(true)

	if _npc.brain:
		_npc.brain.enabled = true
		## Baixa necessidades do NPC um pouco para a IA agir cedo no smoke/playtest.
		_npc.needs.set_value(&"hunger", 28.0)
		_npc.needs.set_value(&"energy", 32.0)
		_npc.needs.set_value(&"fun", 30.0)

	var trait_text := ", ".join(Array(profile.trait_ids)) if profile.trait_ids.size() > 0 else "nenhum"
	EventBus.status_message.emit(
		"%s entrou na casa (traços: %s). Lila age sozinha. Clique move/enfileira; X cancela o meio."
		% [profile.display_name, trait_text]
	)
	print(
		"Low Life: creator confirmado — player=%s npc=%s traits=%s"
		% [profile.display_name, _npc.display_name, trait_text]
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
