class_name AssetCatalog
extends RefCounted
## Escaneia pastas de assets de personagem e devolve peças por slot + bodies completos.
## Extensível sem código: drop `.glb`/`.gltf`/`.tscn` + `.json` em assets/characters/<slot>/.

const DEFAULT_ROOT := "res://assets/characters"

## slot -> Array[Dictionary]
var pieces: Dictionary = {}
var scanned_roots: PackedStringArray = PackedStringArray()


func clear() -> void:
	pieces.clear()
	scanned_roots = PackedStringArray()


func scan(root_path: String = DEFAULT_ROOT) -> int:
	var count := 0
	if root_path.is_empty():
		return 0
	if not scanned_roots.has(root_path):
		scanned_roots.append(root_path)

	for slot_key in ["hair", "eyes", "skin", "clothes", "bodies"]:
		var dir_path := root_path.path_join(slot_key)
		var normalized_slot: String = "body" if slot_key == "bodies" else slot_key
		count += _scan_slot_dir(dir_path, normalized_slot)
	return count


func get_pieces(slot: String) -> Array:
	return pieces.get(slot, []) as Array


func merge_into_appearance_buckets(
	hair_styles: Dictionary,
	eye_styles: Dictionary,
	skin_tones: Dictionary,
	outfits: Dictionary,
	bodies: Dictionary,
	hair_colors: PackedStringArray
) -> void:
	for item in get_pieces("hair"):
		var id := StringName(str(item.get("id", "")))
		if id == StringName():
			continue
		hair_styles[id] = item
		for c in item.get("colors", []):
			var hex := str(c)
			if not hair_colors.has(hex):
				hair_colors.append(hex)
	for item in get_pieces("eyes"):
		var id := StringName(str(item.get("id", "")))
		if id != StringName():
			eye_styles[id] = item
	for item in get_pieces("skin"):
		var id := StringName(str(item.get("id", "")))
		if id != StringName():
			skin_tones[id] = item
	for item in get_pieces("clothes"):
		var id := StringName(str(item.get("id", "")))
		if id != StringName():
			outfits[id] = item
	for item in get_pieces("body"):
		var id := StringName(str(item.get("id", "")))
		if id != StringName():
			bodies[id] = item


func _scan_slot_dir(dir_path: String, slot: String) -> int:
	var count := 0
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return 0
	dir.list_dir_begin()
	var file_name := dir.get_next()
	while file_name != "":
		if not dir.current_is_dir() and file_name.ends_with(".json"):
			var full := dir_path.path_join(file_name)
			var meta := _read_json(full)
			if not meta.is_empty():
				var normalized := _normalize_piece(meta, slot, dir_path, file_name)
				_store_piece(normalized)
				count += 1
		file_name = dir.get_next()
	dir.list_dir_end()
	return count


func _normalize_piece(meta: Dictionary, folder_slot: String, dir_path: String, json_file: String) -> Dictionary:
	var out := meta.duplicate(true)
	var slot := str(out.get("slot", folder_slot)).to_lower()
	if slot == "outfit":
		slot = "clothes"
	if slot == "bodies":
		slot = "body"
	out["slot"] = slot
	if not out.has("id") or str(out["id"]).is_empty():
		out["id"] = json_file.get_basename()
	if not out.has("display_name"):
		out["display_name"] = str(out["id"])
	out["source"] = "asset"
	out["meta_path"] = dir_path.path_join(json_file)

	if out.has("mesh_path") and str(out["mesh_path"]).begins_with("res://"):
		pass
	else:
		var base := json_file.get_basename()
		out["mesh_path"] = ""
		for ext in [".glb", ".gltf", ".tscn"]:
			var candidate := dir_path.path_join(base + ext)
			if FileAccess.file_exists(candidate) or ResourceLoader.exists(candidate):
				out["mesh_path"] = candidate
				break
	if str(out.get("mesh_path", "")).is_empty():
		out["fallback"] = "primitive"
	if slot == "body":
		out["kind"] = "full_body"
		if not out.has("default_scale"):
			out["default_scale"] = 0.55
		if not out.has("facing_yaw_degrees"):
			## Packs glTF deste projeto olham +Z; Godot forward é -Z.
			var fwd := str(out.get("model_forward", "+Z")).to_upper()
			out["facing_yaw_degrees"] = 180 if fwd in ["+Z", "Z", "PLUS_Z", "POS_Z", ""] else 0
		if not out.has("model_forward"):
			out["model_forward"] = "+Z"
	return out


func _store_piece(piece: Dictionary) -> void:
	var slot := str(piece.get("slot", "hair"))
	if slot == "outfit":
		slot = "clothes"
	if slot == "bodies":
		slot = "body"
	if not pieces.has(slot):
		pieces[slot] = []
	var list: Array = pieces[slot]
	var id := str(piece.get("id", ""))
	for i in list.size():
		if str((list[i] as Dictionary).get("id", "")) == id:
			list[i] = piece
			pieces[slot] = list
			return
	list.append(piece)
	pieces[slot] = list


func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	return parsed
