extends Node3D
## Cena principal do protótipo: cômodo + 1 Sim + câmera + UI.


func _ready() -> void:
	_setup_environment()
	var built := RoomBuilder.build(self)
	var character := ChibiCharacter.new()
	character.name = "Sim"
	character.position = Vector3(0.0, 0.0, 0.5)
	add_child(character)

	var controller := SimController.new()
	controller.name = "SimController"
	add_child(controller)
	controller.setup(character, DataRegistry.need_defs)

	var orbit := OrbitCamera.new()
	orbit.name = "OrbitCamera"
	orbit.set_focus_node(character)
	orbit.distance = 10.0
	orbit.yaw = 0.85
	orbit.pitch = 0.75
	add_child(orbit)

	var clicker := ClickController.new()
	clicker.name = "ClickController"
	add_child(clicker)
	# Aguarda um frame para a câmera existir.
	await get_tree().process_frame
	clicker.setup(orbit.get_camera(), controller, self)

	var hud_layer := CanvasLayer.new()
	hud_layer.name = "HUD"
	add_child(hud_layer)
	var hud := NeedsHUD.new()
	hud.name = "NeedsHUD"
	hud_layer.add_child(hud)
	hud.bind_initial_values(controller.needs)

	EventBus.status_message.emit(
		"Bem-vindo ao protótipo Low Life. Clique para mover / interagir. Botão direito órbita, scroll zoom, X cancela ação do meio."
	)
	print("Low Life: cena principal pronta (Sim + cômodo + HUD). Objetos=%d" % built["objects"].size())


func _setup_environment() -> void:
	var light := DirectionalLight3D.new()
	light.name = "Sun"
	light.rotation_degrees = Vector3(-45.0, 35.0, 0.0)
	light.light_energy = 1.05
	light.shadow_enabled = true
	add_child(light)

	var world_env := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("E6E0D4")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("D8D2C6")
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world_env.environment = env
	add_child(world_env)
