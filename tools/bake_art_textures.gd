extends SceneTree
## Exporta as texturas geradas para PNG (documentação / inspeção).
## Uso:
##   godot --headless --path . -s res://tools/bake_art_textures.gd -- --out=user://baked


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var out_dir := "user://baked"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)

	DirAccess.make_dir_recursive_absolute(out_dir)
	var kinds := ["floor", "wall", "wood", "fabric", "metal", "face_neutral"]
	for kind in kinds:
		var path := "%s/%s.png" % [out_dir, kind]
		var err := TextureBaker.save_png(kind, path)
		if err != OK:
			printerr("Falha ao salvar ", path, " err=", err)
			quit(1)
			return
		print("baked ", path)

	print("Art textures baked em ", out_dir)
	quit(0)
