class_name ProceduralSkeletonPose
extends Node
## Aplica poses procedurais no Skeleton3D do glTF (sentar, idle respirando).
## Não depende de clips externos — só JSON de ossos + ângulos.

const BONE_MAP_PATH := "res://data/animations/skeleton_bone_map.json"
const POSES_PATH := "res://data/animations/procedural_poses.json"

var skeleton: Skeleton3D
var bone_map: Dictionary = {}
var poses_cfg: Dictionary = {}
var _role_to_index: Dictionary = {} ## role -> bone index
var _blend: float = 0.0
var _target_blend: float = 0.0
var _blend_speed: float = 3.0
var _active_pose_id: String = ""
var _breath_t: float = 0.0
var _stand_rotations: Dictionary = {} ## bone_idx -> Quaternion
var _enabled: bool = false


func setup_from_root(root: Node) -> bool:
	skeleton = _find_skeleton(root)
	_load_data()
	_role_to_index.clear()
	if skeleton == null:
		return false
	var bones: Dictionary = bone_map.get("bones", {})
	for role in bones.keys():
		var bone_name := str(bones[role])
		var idx := skeleton.find_bone(bone_name)
		if idx >= 0:
			_role_to_index[str(role)] = idx
	var required: Array = bone_map.get("required_for_sit", [])
	for role in required:
		if not _role_to_index.has(str(role)):
			push_warning("ProceduralSkeletonPose: osso ausente para role %s" % role)
			return false
	return true


func has_skeleton() -> bool:
	return skeleton != null and not _role_to_index.is_empty()


func is_sitting() -> bool:
	return _target_blend > 0.5 or _blend > 0.5


func current_pose_id() -> String:
	return _active_pose_id


func enter_pose(pose_id: String) -> void:
	if not has_skeleton():
		return
	if not (poses_cfg.get("poses", {}) as Dictionary).has(pose_id):
		pose_id = "sit_sofa"
	_capture_stand_pose()
	_active_pose_id = pose_id
	_target_blend = 1.0
	var blend_in := float(poses_cfg.get("blend_in_seconds", 0.35))
	_blend_speed = 1.0 / maxf(blend_in, 0.05)
	_enabled = true
	_breath_t = 0.0


func exit_pose() -> void:
	_target_blend = 0.0
	var blend_out := float(poses_cfg.get("blend_out_seconds", 0.3))
	_blend_speed = 1.0 / maxf(blend_out, 0.05)


func force_clear() -> void:
	_target_blend = 0.0
	_blend = 0.0
	_active_pose_id = ""
	_enabled = false
	_reset_to_stand()


func _process(delta: float) -> void:
	if not _enabled or skeleton == null:
		return
	_blend = move_toward(_blend, _target_blend, _blend_speed * delta)
	if _blend <= 0.001 and _target_blend <= 0.0:
		_reset_to_stand()
		_enabled = false
		_active_pose_id = ""
		return
	_breath_t += delta
	_apply_blended(_blend)


func _load_data() -> void:
	bone_map = _read_json(BONE_MAP_PATH)
	poses_cfg = _read_json(POSES_PATH)


func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) == TYPE_DICTIONARY:
		return parsed
	return {}


func _capture_stand_pose() -> void:
	_stand_rotations.clear()
	if skeleton == null:
		return
	for role in _role_to_index.keys():
		var idx: int = int(_role_to_index[role])
		_stand_rotations[idx] = skeleton.get_bone_pose_rotation(idx)


func _reset_to_stand() -> void:
	if skeleton == null:
		return
	for idx in _stand_rotations.keys():
		skeleton.set_bone_pose_rotation(int(idx), _stand_rotations[idx] as Quaternion)
	## Limpa bias de posição (Body / pés etc.).
	for role in ["body", "foot_l", "foot_r"]:
		if _role_to_index.has(role):
			var bidx: int = int(_role_to_index[role])
			skeleton.set_bone_pose_position(bidx, skeleton.get_bone_rest(bidx).origin)


func _apply_blended(amount: float) -> void:
	var poses: Dictionary = poses_cfg.get("poses", {})
	if not poses.has(_active_pose_id):
		return
	var pose: Dictionary = poses[_active_pose_id]
	var bone_targets: Dictionary = pose.get("bones", {})
	var t := clampf(amount, 0.0, 1.0)
	## Ease in-out suave.
	var te := t * t * (3.0 - 2.0 * t)

	for role in bone_targets.keys():
		if not _role_to_index.has(str(role)):
			continue
		var idx: int = int(_role_to_index[str(role)])
		var stand_q: Quaternion = _stand_rotations.get(
			idx, skeleton.get_bone_pose_rotation(idx)
		) as Quaternion
		var entry: Dictionary = bone_targets[role]
		var euler_arr: Array = entry.get("euler_deg", [0, 0, 0])
		## Offsets em cima da pose em pé (Idle), não absolutos no rest.
		var delta_q := Quaternion.from_euler(
			Vector3(
				deg_to_rad(float(euler_arr[0])),
				deg_to_rad(float(euler_arr[1])),
				deg_to_rad(float(euler_arr[2]))
			)
		)
		var sit_q := stand_q * delta_q
		## Respiração leve no abdomen/cabeça quando já sentado.
		if t > 0.85:
			sit_q = _apply_breath(str(role), sit_q)
		var q := stand_q.slerp(sit_q, te)
		skeleton.set_bone_pose_rotation(idx, q)
		## Offset de posição (ex.: pés sob Root → empurrar ao chão ao sentar).
		if entry.has("pos_offset"):
			var off_arr: Array = entry["pos_offset"]
			var off := Vector3(
				float(off_arr[0]) if off_arr.size() > 0 else 0.0,
				float(off_arr[1]) if off_arr.size() > 1 else 0.0,
				float(off_arr[2]) if off_arr.size() > 2 else 0.0
			)
			var rest_o := skeleton.get_bone_rest(idx).origin
			skeleton.set_bone_pose_position(idx, rest_o + off * te)

	## Ajuste fino de altura do tronco.
	if _role_to_index.has("body"):
		var body_idx: int = int(_role_to_index["body"])
		var rest_origin := skeleton.get_bone_rest(body_idx).origin
		var y_bias := float(pose.get("root_y_bias", 0.0)) * te
		skeleton.set_bone_pose_position(body_idx, rest_origin + Vector3(0.0, y_bias, 0.0))


func _apply_breath(role: String, q: Quaternion) -> Quaternion:
	var hz := float(poses_cfg.get("breath_hz", 0.35))
	var wave := sin(_breath_t * TAU * hz)
	if role == "abdomen":
		var amp := deg_to_rad(float(poses_cfg.get("breath_abdomen_amp_deg", 2.2)))
		return q * Quaternion.from_euler(Vector3(wave * amp, 0, 0))
	if role == "head":
		var amp_h := deg_to_rad(float(poses_cfg.get("breath_head_amp_deg", 1.4)))
		return q * Quaternion.from_euler(Vector3(wave * amp_h * 0.6, wave * amp_h * 0.35, 0))
	return q


func _find_skeleton(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n as Skeleton3D
	for c in n.get_children():
		var found := _find_skeleton(c)
		if found:
			return found
	return null


## Utilitário de teste: quaternions-alvo da pose ativa (sem blend).
func debug_apply_pose_instant(pose_id: String) -> void:
	if not setup_from_root(get_parent()) and skeleton == null:
		return
	_capture_stand_pose()
	_active_pose_id = pose_id
	_blend = 1.0
	_target_blend = 1.0
	_enabled = true
	_apply_blended(1.0)
