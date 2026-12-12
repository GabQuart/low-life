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
var body_root: Node3D
var appearance: CharacterAppearance = CharacterAppearance.new()
## Últimos params expostos para arte/shaders futuros.
var art_params: Dictionary = {}
var animator: CharacterAnimator

var _moving: bool = false
var _busy: bool = false
var _full_body_instance: Node3D
var _primitives_visible: bool = true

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
	animator = CharacterAnimator.new()
	animator.name = "CharacterAnimator"
	add_child(animator)
	animator.setup(self, visual_root)
	apply_appearance(appearance)


func set_moving(value: bool) -> void:
	_moving = value
	if animator == null or _busy:
		return
	if value:
		animator.play_walk()
	else:
		animator.play_idle()


func play_busy(value: bool) -> void:
	_busy = value
	## Animações de ação são disparadas pelo SimController via play_action_anim.


func play_action_anim(action_id: StringName, target: Node3D = null) -> void:
	_busy = true
	if animator:
		animator.play_action(action_id, target)


func stop_action_anim() -> void:
	_busy = false
	if animator:
		animator.stop_action()


## Direção para onde o rosto aponta, em mundo (deve alinhar com a velocidade ao andar).
func get_face_forward() -> Vector3:
	return (global_transform.basis * FACE_FORWARD).normalized()


## Troca o decal facial para olhos fechados (dormir). No-op se SlotFace ausente.
func set_sleeping_face(enabled: bool) -> void:
	if _slot_face == null:
		return
	_slot_face.material_override = ArtMaterials.face_card(enabled)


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
	if appearance.uses_full_body():
		_apply_full_body()
	else:
		_clear_full_body()
		_set_primitives_visible(true)
		_apply_skin()
		_apply_outfit()
		_rebuild_hair()
		_rebuild_eyes()
		if animator:
			animator.setup(self, visual_root, null)


func _apply_full_body() -> void:
	var body_def: Dictionary = {}
	if DataRegistry != null:
		body_def = DataRegistry.get_body(appearance.body_id)
	var mesh_path := str(body_def.get("mesh_path", ""))
	if mesh_path.is_empty() or not (FileAccess.file_exists(mesh_path) or ResourceLoader.exists(mesh_path)):
		## Fallback para primitivas se o glTF não carregar.
		_clear_full_body()
		_set_primitives_visible(true)
		_apply_skin()
		_apply_outfit()
		_rebuild_hair()
		_rebuild_eyes()
		if animator:
			animator.setup(self, visual_root, null)
		return

	_set_primitives_visible(false)
	if _full_body_instance != null:
		_full_body_instance.queue_free()
		_full_body_instance = null

	var packed: PackedScene = load(mesh_path) as PackedScene
	if packed == null:
		_set_primitives_visible(true)
		return
	_full_body_instance = packed.instantiate() as Node3D
	if _full_body_instance == null:
		_set_primitives_visible(true)
		return
	_full_body_instance.name = "BodyRoot"
	if body_root == null:
		body_root = Node3D.new()
		body_root.name = "BodyAnchor"
		add_child(body_root)
	body_root.add_child(_full_body_instance)

	var scale_v := appearance.body_scale
	if is_equal_approx(scale_v, 1.0):
		scale_v = float(body_def.get("default_scale", 0.55))
	body_root.scale = Vector3.ONE * scale_v
	## look_at alinha -Z do CharacterBody; yaw do body_root corrige frente do mesh glTF.
	body_root.rotation_degrees.y = _resolve_facing_yaw(body_def)
	body_root.position = Vector3.ZERO
	## Tint fica em dados/art_params — não altera materiais/atlas (PR de arte).
	body_root.set_meta("body_tint", appearance.body_tint)
	art_params["body_tint"] = appearance.body_tint
	art_params["facing_yaw_degrees"] = body_root.rotation_degrees.y

	var gltf_player := _find_animation_player(_full_body_instance)
	if animator:
		animator.setup(self, visual_root, gltf_player)
		## setup() aponta _pose_visual para Visual; glTF usa BodyAnchor.
		animator._pose_visual = body_root

	## Ancora pés no chão após Idle inicial (AABB ou ground_y_offset do JSON).
	var ground_offset := float(body_def.get("ground_y_offset", NAN))
	if is_nan(ground_offset):
		call_deferred("snap_feet_to_floor", 0.0, NAN)
	else:
		snap_feet_to_floor(0.0, ground_offset)


func _find_animation_player(root: Node) -> AnimationPlayer:
	if root is AnimationPlayer:
		return root as AnimationPlayer
	for child in root.get_children():
		var found := _find_animation_player(child)
		if found:
			return found
	return null


## model_forward "+Z" (packs comuns) → yaw 180° para alinhar com Godot -Z.
static func _resolve_facing_yaw(body_def: Dictionary) -> float:
	if body_def.has("facing_yaw_degrees"):
		return float(body_def["facing_yaw_degrees"])
	var fwd := str(body_def.get("model_forward", "")).strip_edges().to_upper()
	match fwd:
		"+Z", "Z", "PLUS_Z", "POS_Z":
			return 180.0
		"-Z", "MINUS_Z", "NEG_Z":
			return 0.0
		"+X", "X", "PLUS_X":
			return -90.0
		"-X", "MINUS_X", "NEG_X":
			return 90.0
		_:
			## Default seguro para os glTF atuais (frente +Z).
			return 180.0 if str(body_def.get("kind", "")) == "full_body" else 0.0


func _clear_full_body() -> void:
	if _full_body_instance != null:
		_full_body_instance.queue_free()
		_full_body_instance = null
	if body_root:
		body_root.scale = Vector3.ONE
		body_root.rotation = Vector3.ZERO
		body_root.position = Vector3.ZERO


## Desloca BodyAnchor para que a sola visual (Idle) fique em floor_y.
## Se ground_y_offset for finito, usa esse valor (dados do catálogo); senão mede AABB + lift.
func snap_feet_to_floor(floor_y: float = 0.0, ground_y_offset: float = NAN) -> void:
	if body_root == null:
		return
	## Reseta bias antes de medir / aplicar offset explícito.
	body_root.position.y = 0.0
	if not is_nan(ground_y_offset):
		body_root.position.y = ground_y_offset
		art_params["ground_y_offset"] = ground_y_offset
		return
	var aabb := compute_mesh_aabb()
	if aabb.size.y <= 0.001:
		return
	## AABB do mesh é bind-pose; Idle/toon deixam a sola visual acima do AABB.
	const IDLE_VISUAL_LIFT := 0.08
	var bottom := aabb.position.y + IDLE_VISUAL_LIFT
	var delta := floor_y - bottom
	body_root.position.y += delta
	art_params["ground_y_offset"] = body_root.position.y
	art_params["mesh_aabb_bottom"] = aabb.position.y


func compute_mesh_aabb() -> AABB:
	var root_n: Node = body_root if body_root else self
	var out := AABB()
	var first := true
	var stack: Array = [root_n]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			if mi.mesh == null:
				continue
			var local_aabb := mi.get_aabb()
			var world_aabb := mi.global_transform * local_aabb
			if first:
				out = world_aabb
				first = false
			else:
				out = out.merge(world_aabb)
	return out


## Ponto mais baixo estimado da sola sob Idle (AABB bind + lift). Estável com pose sentada.
func get_mesh_bottom_y() -> float:
	var aabb := compute_mesh_aabb()
	if aabb.size.y <= 0.0:
		return global_position.y
	## aabb global já inclui body_root.position; lift compensa a sola do clip Idle.
	const IDLE_VISUAL_LIFT := 0.08
	return aabb.position.y + IDLE_VISUAL_LIFT


func _set_primitives_visible(visible: bool) -> void:
	_primitives_visible = visible
	if visual_root:
		visual_root.visible = visible


func _build_visual() -> void:
	visual_root = Node3D.new()
	visual_root.name = "Visual"
	add_child(visual_root)

	body_root = Node3D.new()
	body_root.name = "BodyAnchor"
	add_child(body_root)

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
