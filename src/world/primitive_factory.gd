class_name PrimitiveFactory
extends RefCounted
## Placeholders low poly gerados por código (sem assets externos).


static func make_box_mesh(
	size: Vector3,
	color: Color,
	texture_kind: String = "",
	uv_scale: float = 1.0,
	with_outline: bool = true
) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh_instance.mesh = box
	mesh_instance.material_override = ArtMaterials.textured(color, texture_kind, uv_scale, with_outline)
	return mesh_instance


static func make_sphere_mesh(
	radius: float,
	color: Color,
	height_segments: int = 8,
	with_outline: bool = true
) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.0
	sphere.radial_segments = 10
	sphere.rings = height_segments
	mesh_instance.mesh = sphere
	mesh_instance.material_override = ArtMaterials.solid(color, with_outline)
	return mesh_instance


static func make_capsule_mesh(radius: float, height: float, color: Color) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = radius
	capsule.height = height
	mesh_instance.mesh = capsule
	mesh_instance.material_override = ArtMaterials.solid(color, true)
	return mesh_instance


static func make_face_plane(size: Vector2) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = size
	mesh_instance.mesh = quad
	mesh_instance.material_override = ArtMaterials.face_card()
	return mesh_instance


static func add_box_collision(parent: CollisionObject3D, size: Vector3, offset: Vector3 = Vector3.ZERO) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = offset
	parent.add_child(shape)
