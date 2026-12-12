class_name ChibiCharacter
extends CharacterBody3D
## Boneco chibi low poly feito com primitivas (placeholder).

var visual_root: Node3D
var _bob_time: float = 0.0
var _moving: bool = false
var _busy: bool = false


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	_build_visual()
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.28
	capsule.height = 0.95
	shape.shape = capsule
	shape.position = Vector3(0.0, 0.55, 0.0)
	add_child(shape)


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


func _build_visual() -> void:
	visual_root = Node3D.new()
	visual_root.name = "Visual"
	add_child(visual_root)

	# Proporção chibi: cabeça ~45% da altura.
	var legs := PrimitiveFactory.make_box_mesh(Vector3(0.28, 0.28, 0.28), Color("3A4A6B"))
	legs.position = Vector3(0.0, 0.16, 0.0)
	visual_root.add_child(legs)

	var body := PrimitiveFactory.make_box_mesh(Vector3(0.42, 0.38, 0.28), Color("3A7CA5"))
	body.position = Vector3(0.0, 0.45, 0.0)
	visual_root.add_child(body)

	var head := PrimitiveFactory.make_sphere_mesh(0.28, Color("F2D6B3"), 6)
	head.position = Vector3(0.0, 0.88, 0.0)
	visual_root.add_child(head)

	var hair := PrimitiveFactory.make_box_mesh(Vector3(0.52, 0.18, 0.42), Color("2B2B2B"))
	hair.position = Vector3(0.0, 1.05, -0.02)
	visual_root.add_child(hair)

	var eye_l := PrimitiveFactory.make_sphere_mesh(0.05, Color("1A1A1A"), 4)
	eye_l.position = Vector3(-0.09, 0.90, 0.22)
	visual_root.add_child(eye_l)

	var eye_r := PrimitiveFactory.make_sphere_mesh(0.05, Color("1A1A1A"), 4)
	eye_r.position = Vector3(0.09, 0.90, 0.22)
	visual_root.add_child(eye_r)

	var shadow := Decal.new()
	shadow.size = Vector3(0.7, 0.4, 0.7)
	shadow.texture_albedo = _make_blob_texture()
	shadow.modulate = Color(0.0, 0.0, 0.0, 0.35)
	shadow.position = Vector3(0.0, 0.02, 0.0)
	visual_root.add_child(shadow)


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
