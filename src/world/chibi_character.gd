class_name ChibiCharacter
extends CharacterBody3D
## Boneco chibi low poly com slots de customização + materiais de arte híbrida.
## Convenção Godot: a frente do personagem é -Z (mesma do look_at / basis).

## Nomes estáveis dos slots (contrato para a direção de arte).
const SLOT_SKIN := "SlotSkin"
const SLOT_HAIR := "SlotHair"
const SLOT_EYE_L := "SlotEyeL"
const SLOT_EYE_R := "SlotEyeR"
const SLOT_TOP := "SlotTop"
const SLOT_BOTTOM := "SlotBottom"
const SLOT_FACE := "SlotFace"

## Frente visual no espaço local (Godot forward).
const FACE_FORWARD := Vector3(0.0, 0.0, -1.0)

var visual_root: Node3D
var appearance: CharacterAppearance = CharacterAppearance.new()
## Últimos params expostos para arte/shaders futuros.
var art_params: Dictionary = {}

var _bob_time: float = 0.0
var _moving: bool = false
var _busy: bool = false

var _slot_skin: MeshInstance3D
var _slot_hair: MeshInstance3D
var _slot_eye_l: MeshInstance3D
var _slot_eye_r: MeshInstance3D
var _slot_top: MeshInstance3D
var _slot_bottom: MeshInstance3D
var _slot_face: MeshInstance3D


func _ready() -> void:
	collision_layer = 2
	## Só mundo (chão/paredes). Props interativos ficam na layer 4 e não bloqueiam chegada.
	collision_mask = 1
	_build_visual()
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.28
	capsule.height = 0.95
	shape.shape = capsule
	shape.position = Vector3(0.0, 0.55, 0.0)
	add_child(shape)
	apply_appearance(appearance)


func _process(delta: float) -> void:
	if visual_root == null:
		return
	if _busy:
		visual_root.position.y = 0.02 + sin(_bob_time * 8.0) * 0.02
		_bob_time += delta
	elif _moving:
		visual_root.position.y = sin(_bob_time * 10.0) * 0.04
		_bob_time += delta
	else:
		visual_root.position.y = lerpf(visual_root.position.y, 0.0, delta * 8.0)


func set_moving(value: bool) -> void:
	_moving = value


func play_busy(value: bool) -> void:
	_busy = value


## Direção para onde o rosto aponta, em mundo (deve alinhar com a velocidade ao andar).
func get_face_forward() -> Vector3:
	return (global_transform.basis * FACE_FORWARD).normalized()


func get_slot(slot_name: String) -> MeshInstance3D:
	match slot_name:
		SLOT_SKIN:
			return _slot_skin
		SLOT_HAIR:
			return _slot_hair
		SLOT_EYE_L:
			return _slot_eye_l
		SLOT_EYE_R:
			return _slot_eye_r
		SLOT_TOP:
			return _slot_top
		SLOT_BOTTOM:
			return _slot_bottom
		SLOT_FACE:
			return _slot_face
	return null


func apply_appearance(app: CharacterAppearance) -> void:
	if app == null:
		return
	appearance = app
	art_params = app.to_art_params()
	if visual_root == null:
		return
	_apply_skin()
	_apply_outfit()
	_rebuild_hair()
	_rebuild_eyes()


func _build_visual() -> void:
	visual_root = Node3D.new()
	visual_root.name = "Visual"
	add_child(visual_root)

	var pants := ArtPalette.color("character", "pants")
	var shirt := ArtPalette.color("character", "shirt")
	var skin := ArtPalette.color("character", "skin")
	var hair_c := ArtPalette.color("character", "hair")

	# Proporção chibi: cabeça ~45% da altura. Rosto em -Z (frente Godot).
	_slot_bottom = PrimitiveFactory.make_box_mesh(Vector3(0.28, 0.28, 0.28), pants)
	_slot_bottom.name = SLOT_BOTTOM
	_slot_bottom.position = Vector3(0.0, 0.16, 0.0)
	visual_root.add_child(_slot_bottom)

	_slot_top = PrimitiveFactory.make_box_mesh(Vector3(0.42, 0.38, 0.28), shirt)
	_slot_top.name = SLOT_TOP
	_slot_top.position = Vector3(0.0, 0.45, 0.0)
	visual_root.add_child(_slot_top)

	_slot_skin = PrimitiveFactory.make_sphere_mesh(0.28, skin, 6, true)
	_slot_skin.name = SLOT_SKIN
	_slot_skin.position = Vector3(0.0, 0.88, 0.0)
	visual_root.add_child(_slot_skin)

	# Cartão facial expressivo na frente local (-Z). Quad default olha +Z → gira 180°.
	_slot_face = PrimitiveFactory.make_face_plane(Vector2(0.50, 0.50))
	_slot_face.name = SLOT_FACE
	_slot_face.position = Vector3(0.0, 0.86, -0.26)
	_slot_face.rotation_degrees.y = 180.0
	_slot_face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visual_root.add_child(_slot_face)

	# Cabelo levemente para trás (+Z) — nuca.
	_slot_hair = PrimitiveFactory.make_box_mesh(Vector3(0.52, 0.18, 0.42), hair_c)
	_slot_hair.name = SLOT_HAIR
	_slot_hair.position = Vector3(0.0, 1.05, 0.02)
	visual_root.add_child(_slot_hair)

	# Franja na frente (-Z).
	var bang := PrimitiveFactory.make_box_mesh(Vector3(0.48, 0.12, 0.16), hair_c)
	bang.name = "HairBang"
	bang.position = Vector3(0.0, 1.02, -0.16)
	visual_root.add_child(bang)

	# Slots de olho preservados para CAS/API; o cartão facial carrega a expressão.
	_slot_eye_l = PrimitiveFactory.make_sphere_mesh(0.05, Color("1A1A1A"), 4, false)
	_slot_eye_l.name = SLOT_EYE_L
	_slot_eye_l.position = Vector3(-0.09, 0.90, -0.22)
	_slot_eye_l.visible = false
	visual_root.add_child(_slot_eye_l)

	_slot_eye_r = PrimitiveFactory.make_sphere_mesh(0.05, Color("1A1A1A"), 4, false)
	_slot_eye_r.name = SLOT_EYE_R
	_slot_eye_r.position = Vector3(0.09, 0.90, -0.22)
	_slot_eye_r.visible = false
	visual_root.add_child(_slot_eye_r)

	var shadow := Decal.new()
	shadow.name = "BlobShadow"
	shadow.size = Vector3(0.7, 0.4, 0.7)
	shadow.texture_albedo = _make_blob_texture()
	shadow.modulate = Color(0.0, 0.0, 0.0, 0.35)
	shadow.position = Vector3(0.0, 0.02, 0.0)
	visual_root.add_child(shadow)


func _apply_skin() -> void:
	if _slot_skin:
		_set_mesh_color(_slot_skin, appearance.skin_color)


func _apply_outfit() -> void:
	if _slot_top:
		_set_mesh_color(_slot_top, appearance.top_color)
	if _slot_bottom:
		_set_mesh_color(_slot_bottom, appearance.bottom_color)


func _rebuild_hair() -> void:
	if _slot_hair == null or visual_root == null:
		return
	var hair_def: Dictionary = {}
	if DataRegistry != null:
		hair_def = DataRegistry.get_hair_style(appearance.hair_style_id)
	var shape := str(hair_def.get("shape", "box"))
	var size_arr: Array = hair_def.get("size", [0.52, 0.18, 0.42])
	var offset_arr: Array = hair_def.get("offset", [0.0, 1.05, 0.02])
	var size := Vector3(float(size_arr[0]), float(size_arr[1]), float(size_arr[2]))
	## Catálogo legado podia usar +Z como frente; convertemos offset.z para nuca (+Z).
	var raw_z := float(offset_arr[2])
	var offset := Vector3(float(offset_arr[0]), float(offset_arr[1]), absf(raw_z) if not is_zero_approx(raw_z) else 0.02)

	if shape == "none" or size.length() < 0.01:
		_slot_hair.visible = false
		return

	_slot_hair.visible = true
	_slot_hair.position = offset
	if _slot_hair.mesh is BoxMesh:
		(_slot_hair.mesh as BoxMesh).size = size
	_set_mesh_color(_slot_hair, appearance.hair_color)


func _rebuild_eyes() -> void:
	if _slot_eye_l == null or _slot_eye_r == null:
		return
	var eye_def: Dictionary = {}
	if DataRegistry != null:
		eye_def = DataRegistry.get_eye_style(appearance.eye_style_id)
	var radius := float(eye_def.get("radius", 0.05))
	var spacing := float(eye_def.get("spacing", 0.09))
	var height := float(eye_def.get("height", 0.9))
	## "forward" no JSON é distância da face; aplicamos em -Z.
	var forward := absf(float(eye_def.get("forward", 0.22)))

	for eye in [_slot_eye_l, _slot_eye_r]:
		if eye.mesh is SphereMesh:
			var sphere := eye.mesh as SphereMesh
			sphere.radius = radius
			sphere.height = radius * 2.0
		_set_mesh_color(eye, appearance.eye_color)

	_slot_eye_l.position = Vector3(-spacing, height, -forward)
	_slot_eye_r.position = Vector3(spacing, height, -forward)
	# Expressão fica no SlotFace; esferas só mantêm o contrato CAS.
	_slot_eye_l.visible = false
	_slot_eye_r.visible = false


func _set_mesh_color(mesh_instance: MeshInstance3D, color: Color) -> void:
	if mesh_instance == null:
		return
	var current := mesh_instance.material_override
	if current is ShaderMaterial:
		var mat := (current as ShaderMaterial).duplicate() as ShaderMaterial
		mat.set_shader_parameter("albedo_color", color)
		mesh_instance.material_override = mat
		return
	# Fallback / criação com material de arte (toon + outline).
	mesh_instance.material_override = ArtMaterials.solid(color, true)


func _make_blob_texture() -> Texture2D:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in 64:
		for x in 64:
			var dx := (x - 32) / 32.0
			var dy := (y - 32) / 32.0
			var d := sqrt(dx * dx + dy * dy)
			if d < 1.0:
				var a := clampf(1.0 - d, 0.0, 1.0)
				img.set_pixel(x, y, Color(0, 0, 0, a * a))
	return ImageTexture.create_from_image(img)
