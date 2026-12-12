extends SceneTree
## Captura um PNG da cena principal (uso com xvfb).
## Uso:
##   xvfb-run -a godot --path . -s res://tools/capture_screenshot.gd -- --out=/tmp/shot.png
##   xvfb-run -a godot --path . -s res://tools/capture_screenshot.gd -- --out=/tmp/close.png --closeup=1


const DEFAULT_OUT := "user://art_capture.png"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var out_path := DEFAULT_OUT
	var closeup := false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_path = arg.substr(6)
		elif arg == "--closeup=1" or arg == "--closeup":
			closeup = true

	var packed: PackedScene = load("res://scenes/boot/Main.tscn")
	if packed == null:
		printerr("Falha ao carregar Main.tscn")
		quit(1)
		return

	var main := packed.instantiate()
	root.add_child(main)

	await process_frame
	await process_frame

	if closeup:
		var orbit := main.get_node_or_null("OrbitCamera") as OrbitCamera
		if orbit:
			# Frontal ao rosto (+Z), ainda DENTRO do cômodo (parede em z≈±3.5).
			orbit.distance = 2.2
			orbit.yaw = 0.12
			orbit.pitch = 0.22
			orbit.min_pitch = 0.1
			orbit.min_distance = 1.5

	await create_timer(0.45).timeout
	await process_frame
	await process_frame

	var viewport := root.get_viewport()
	var img: Image = viewport.get_texture().get_image()
	if img == null:
		printerr("Viewport sem imagem")
		quit(1)
		return

	var err := img.save_png(out_path)
	if err != OK:
		printerr("Falha ao salvar PNG em %s (err=%d)" % [out_path, err])
		quit(1)
		return

	print("Screenshot salvo: ", out_path, " size=", img.get_width(), "x", img.get_height())
	quit(0)
