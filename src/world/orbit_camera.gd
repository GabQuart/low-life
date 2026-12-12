class_name OrbitCamera
extends Node3D
## Câmera órbita ¾ com pitch limitado e zoom (estilo diorama jogável).

@export var target: Node3D
@export var distance: float = 9.0
@export var min_distance: float = 4.5
@export var max_distance: float = 16.0
@export var yaw: float = 0.7
@export var pitch: float = 0.85
@export var min_pitch: float = 0.35
@export var max_pitch: float = 1.25
@export var sensitivity: float = 0.005
@export var zoom_step: float = 0.75
@export var pan_speed: float = 0.01

var _camera: Camera3D
var _rotating: bool = false
var _panning: bool = false
var _focus: Vector3 = Vector3.ZERO


func _ready() -> void:
	_camera = Camera3D.new()
	_camera.name = "Camera3D"
	_camera.current = true
	_camera.fov = 42.0
	add_child(_camera)
	if target:
		_focus = target.global_position
	_update_camera()


func set_focus_node(node: Node3D) -> void:
	target = node
	if target:
		_focus = target.global_position


func set_focus_point(point: Vector3) -> void:
	target = null
	_focus = point
	_update_camera()


func _process(delta: float) -> void:
	if target != null:
		_focus = _focus.lerp(target.global_position + Vector3(0.0, 0.6, 0.0), clampf(delta * 3.0, 0.0, 1.0))
	_update_camera()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("orbit_rotate"):
		_rotating = true
	elif event.is_action_released("orbit_rotate"):
		_rotating = false
	elif event.is_action_pressed("orbit_pan"):
		_panning = true
	elif event.is_action_released("orbit_pan"):
		_panning = false
	elif event.is_action_pressed("zoom_in"):
		distance = clampf(distance - zoom_step, min_distance, max_distance)
	elif event.is_action_pressed("zoom_out"):
		distance = clampf(distance + zoom_step, min_distance, max_distance)
	elif event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		if _rotating:
			yaw -= motion.relative.x * sensitivity
			pitch = clampf(pitch + motion.relative.y * sensitivity, min_pitch, max_pitch)
		elif _panning:
			var right := Vector3.RIGHT.rotated(Vector3.UP, yaw)
			var forward := Vector3.FORWARD.rotated(Vector3.UP, yaw)
			_focus += (-right * motion.relative.x + forward * motion.relative.y) * pan_speed * distance


func _update_camera() -> void:
	if _camera == null:
		return
	var offset := Vector3(
		distance * cos(pitch) * sin(yaw),
		distance * sin(pitch),
		distance * cos(pitch) * cos(yaw)
	)
	_camera.global_position = _focus + offset
	_camera.look_at(_focus, Vector3.UP)


func get_camera() -> Camera3D:
	return _camera
