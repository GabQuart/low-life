class_name CharacterAnimator
extends Node
## Camada de animação separada da lógica de sim.
## Prefere clips do AnimationPlayer do glTF; cai para biblioteca procedural.
## Mapa ação→clip em data/animations/action_anim_map.json.

const MAP_PATH := "res://data/animations/action_anim_map.json"

var body: Node3D
var visual: Node3D
var anim_map: Dictionary = {}
var skeleton_pose: ProceduralSkeletonPose
var _player: AnimationPlayer
var _procedural_player: AnimationPlayer
var _gltf_player: AnimationPlayer
var _current: StringName = &""
var _posed: bool = false
var _pose_visual: Node3D
var _using_skeleton_pose: bool = false
## Posição do body antes de sentar/dormir — restaurada ao sair da pose (evita flutuar).
var _pre_pose_body_pos: Vector3 = Vector3.ZERO
var _pre_pose_captured: bool = false
const FLOOR_Y := 0.0


func setup(p_body: Node3D, p_visual: Node3D = null, gltf_anim_player: AnimationPlayer = null) -> void:
	body = p_body
	visual = p_visual
	if visual == null and body != null and body.has_node("Visual"):
		visual = body.get_node("Visual")
	_pose_visual = visual
	_load_map()
	_gltf_player = gltf_anim_player
	_ensure_procedural_player()
	_ensure_skeleton_pose()
	_player = _gltf_player if _gltf_player != null else _procedural_player
	play_idle()


func bind_gltf_player(player: AnimationPlayer) -> void:
	_gltf_player = player
	_player = _gltf_player if _gltf_player != null else _procedural_player
	_ensure_skeleton_pose()
	play_idle()


func _ensure_skeleton_pose() -> void:
	if skeleton_pose == null:
		skeleton_pose = get_node_or_null("ProceduralSkeletonPose") as ProceduralSkeletonPose
	if skeleton_pose == null:
		skeleton_pose = ProceduralSkeletonPose.new()
		skeleton_pose.name = "ProceduralSkeletonPose"
		add_child(skeleton_pose)
	## Procura Skeleton3D no body (glTF sob BodyAnchor).
	if body != null:
		skeleton_pose.setup_from_root(body)


func _load_map() -> void:
	anim_map = {}
	if not FileAccess.file_exists(MAP_PATH):
		return
	var file := FileAccess.open(MAP_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) == TYPE_DICTIONARY:
		anim_map = parsed


func resolve_action_animation(action_id: StringName) -> Dictionary:
	var actions: Dictionary = anim_map.get("actions", {})
	if actions.has(String(action_id)):
		return actions[String(action_id)]
	return {
		"animation": str(anim_map.get("default_idle", "Idle")),
		"fallback_animation": str(anim_map.get("fallback_idle", "idle")),
		"pose": "stand_use",
		"face_target": true,
		"awaits_dedicated_clip": false,
	}


func play_idle() -> void:
	_clear_pose()
	_end_skeleton_pose(false)
	_play_named(
		str(anim_map.get("default_idle", "Idle")),
		str(anim_map.get("fallback_idle", "idle"))
	)


func play_walk() -> void:
	if _posed or _using_skeleton_pose:
		return
	_play_named(
		str(anim_map.get("default_walk", "Walk")),
		str(anim_map.get("fallback_walk", "walk"))
	)


func play_react() -> void:
	_end_skeleton_pose(true)
	_play_named(
		str(anim_map.get("default_react", "Wave")),
		str(anim_map.get("fallback_react", "react"))
	)


func play_action(action_id: StringName, target: Node3D = null) -> void:
	var entry := resolve_action_animation(action_id)
	var pose := str(entry.get("pose", "stand_use"))
	var skel_pose := str(entry.get("skeleton_pose", ""))
	if skel_pose.is_empty() and pose.begins_with("sit_"):
		skel_pose = pose
	skel_pose = _resolve_sit_variant(skel_pose, target)
	_apply_pose(pose, target, bool(entry.get("face_target", true)))
	if not skel_pose.is_empty() and skeleton_pose != null and skeleton_pose.has_skeleton():
		_begin_skeleton_pose(skel_pose)
	else:
		_end_skeleton_pose(false)
		_play_named(
			str(entry.get("animation", "Idle")),
			str(entry.get("fallback_animation", entry.get("animation", "idle")))
		)


func stop_action() -> void:
	## Sai da pose (Y do assento/cama) ANTES do react — evita flutuar até o idle.
	_end_skeleton_pose(true)
	_clear_pose()
	play_react()
	var tree := get_tree()
	if tree:
		tree.create_timer(0.45).timeout.connect(func() -> void:
			if is_instance_valid(self):
				play_idle()
		, CONNECT_ONE_SHOT)
	else:
		play_idle()


func _resolve_sit_variant(skel_pose: String, target: Node3D) -> String:
	if skel_pose.is_empty() or target == null:
		return skel_pose
	## Sofá vs cadeira vs mesa (tags do InteractableObject).
	var tags: PackedStringArray = PackedStringArray()
	if "object_tags" in target:
		tags = target.object_tags
	var tag_str := ",".join(Array(tags))
	if skel_pose.begins_with("sit"):
		if tag_str.contains("table") or tag_str.contains("desk"):
			return "sit_eat"
		if tag_str.contains("chair") and not tag_str.contains("sofa"):
			return "sit_chair"
		if tag_str.contains("sofa"):
			return "sit_sofa"
	return skel_pose


func _begin_skeleton_pose(pose_id: String) -> void:
	_ensure_skeleton_pose()
	if skeleton_pose == null or not skeleton_pose.has_skeleton():
		return
	## Para o clip glTF para não sobrescrever ossos enquanto sentamos.
	if _gltf_player != null:
		if _gltf_player.is_playing():
			_gltf_player.stop()
		_gltf_player.active = false
	_current = &""
	_using_skeleton_pose = true
	skeleton_pose.enter_pose(pose_id)


func _end_skeleton_pose(blend_out: bool) -> void:
	if skeleton_pose == null:
		_using_skeleton_pose = false
		return
	if blend_out and skeleton_pose.is_sitting():
		skeleton_pose.exit_pose()
	elif not blend_out:
		skeleton_pose.force_clear()
	_using_skeleton_pose = false
	if _gltf_player != null:
		_gltf_player.active = true


func has_clip(clip_name: String) -> bool:
	return _find_animation_key(clip_name) != ""


func list_available_clips() -> PackedStringArray:
	var out := PackedStringArray()
	for player in [_gltf_player, _procedural_player]:
		if player == null:
			continue
		for lib_name in player.get_animation_library_list():
			var lib: AnimationLibrary = player.get_animation_library(lib_name)
			for anim_name in lib.get_animation_list():
				var key := String(anim_name) if String(lib_name).is_empty() else "%s/%s" % [lib_name, anim_name]
				if not out.has(String(anim_name)):
					out.append(String(anim_name))
				if not out.has(key):
					out.append(key)
	return out


func _play_named(primary: String, fallback: String) -> void:
	var key := _find_animation_key(primary)
	if key.is_empty():
		key = _find_animation_key(fallback)
	if key.is_empty():
		## Último recurso: qualquer Idle/idle disponível.
		key = _find_animation_key("Idle")
		if key.is_empty():
			key = _find_animation_key("idle")
	if key.is_empty() or _player == null:
		return
	if _current == StringName(key) and _player.is_playing():
		return
	_current = StringName(key)
	_player.play(key)


func _find_animation_key(clip_name: String) -> String:
	if clip_name.is_empty():
		return ""
	## Tenta glTF primeiro, depois procedural.
	for player in [_gltf_player, _procedural_player]:
		if player == null:
			continue
		if player.has_animation(clip_name):
			_player = player
			return clip_name
		## Bibliotecas nomeadas (Godot 4 import às vezes usa).
		for lib_name in player.get_animation_library_list():
			var lib: AnimationLibrary = player.get_animation_library(lib_name)
			if lib.has_animation(clip_name):
				_player = player
				if String(lib_name).is_empty():
					return clip_name
				return "%s/%s" % [lib_name, clip_name]
			## Match case-insensitive no nome do clip.
			for anim_name in lib.get_animation_list():
				if String(anim_name).to_lower() == clip_name.to_lower():
					_player = player
					if String(lib_name).is_empty():
						return String(anim_name)
					return "%s/%s" % [lib_name, anim_name]
	return ""


func _ensure_procedural_player() -> void:
	if body == null:
		return
	_procedural_player = body.get_node_or_null("ProceduralAnimationPlayer") as AnimationPlayer
	if _procedural_player == null:
		_procedural_player = AnimationPlayer.new()
		_procedural_player.name = "ProceduralAnimationPlayer"
		body.add_child(_procedural_player)
	if not _procedural_player.has_animation_library(&""):
		_procedural_player.add_animation_library(&"", AnimationLibrary.new())
	if visual != null:
		_build_procedural_library()


func _build_procedural_library() -> void:
	if _procedural_player == null or visual == null:
		return
	if not _procedural_player.has_animation_library(&""):
		_procedural_player.add_animation_library(&"", AnimationLibrary.new())
	var lib: AnimationLibrary = _procedural_player.get_animation_library(&"")
	for name in ["idle", "walk", "eat", "sleep", "sit", "watch_tv", "wash", "react", "talk", "Talk"]:
		if lib.has_animation(name):
			lib.remove_animation(name)
	_add_bob(lib, "idle", 2.0, 0.02)
	_add_walk(lib)
	_add_bob(lib, "eat", 0.6, 0.04)
	_add_bob(lib, "sleep", 2.0, 0.02)
	_add_bob(lib, "sit", 1.5, 0.015)
	_add_watch(lib)
	_add_wash(lib)
	_add_react(lib)
	_add_talk(lib)


func _add_bob(lib: AnimationLibrary, name: String, length: float, amp: float) -> void:
	var anim := Animation.new()
	anim.length = length
	anim.loop_mode = Animation.LOOP_LINEAR
	var track := anim.add_track(Animation.TYPE_POSITION_3D)
	anim.track_set_path(track, NodePath("Visual"))
	anim.position_track_insert_key(track, 0.0, Vector3(0, 0, 0))
	anim.position_track_insert_key(track, length * 0.5, Vector3(0, amp, 0))
	anim.position_track_insert_key(track, length, Vector3(0, 0, 0))
	lib.add_animation(name, anim)


func _add_walk(lib: AnimationLibrary) -> void:
	var anim := Animation.new()
	anim.length = 0.5
	anim.loop_mode = Animation.LOOP_LINEAR
	var track := anim.add_track(Animation.TYPE_POSITION_3D)
	anim.track_set_path(track, NodePath("Visual"))
	anim.position_track_insert_key(track, 0.0, Vector3(0, 0, 0))
	anim.position_track_insert_key(track, 0.25, Vector3(0, 0.06, 0))
	anim.position_track_insert_key(track, 0.5, Vector3(0, 0, 0))
	var sway := anim.add_track(Animation.TYPE_ROTATION_3D)
	anim.track_set_path(sway, NodePath("Visual"))
	anim.rotation_track_insert_key(sway, 0.0, Quaternion.from_euler(Vector3(0, 0, -0.05)))
	anim.rotation_track_insert_key(sway, 0.25, Quaternion.from_euler(Vector3(0, 0, 0.05)))
	anim.rotation_track_insert_key(sway, 0.5, Quaternion.from_euler(Vector3(0, 0, -0.05)))
	lib.add_animation("walk", anim)


func _add_watch(lib: AnimationLibrary) -> void:
	var anim := Animation.new()
	anim.length = 1.2
	anim.loop_mode = Animation.LOOP_LINEAR
	var track := anim.add_track(Animation.TYPE_ROTATION_3D)
	anim.track_set_path(track, NodePath("Visual"))
	anim.rotation_track_insert_key(track, 0.0, Quaternion.from_euler(Vector3(0.05, -0.08, 0)))
	anim.rotation_track_insert_key(track, 0.6, Quaternion.from_euler(Vector3(0.05, 0.08, 0)))
	anim.rotation_track_insert_key(track, 1.2, Quaternion.from_euler(Vector3(0.05, -0.08, 0)))
	lib.add_animation("watch_tv", anim)


func _add_wash(lib: AnimationLibrary) -> void:
	var anim := Animation.new()
	anim.length = 0.5
	anim.loop_mode = Animation.LOOP_LINEAR
	var track := anim.add_track(Animation.TYPE_POSITION_3D)
	anim.track_set_path(track, NodePath("Visual"))
	anim.position_track_insert_key(track, 0.0, Vector3(0, 0.02, 0))
	anim.position_track_insert_key(track, 0.25, Vector3(0.04, 0.05, -0.02))
	anim.position_track_insert_key(track, 0.5, Vector3(-0.04, 0.05, -0.02))
	lib.add_animation("wash", anim)


func _add_react(lib: AnimationLibrary) -> void:
	var anim := Animation.new()
	anim.length = 0.35
	anim.loop_mode = Animation.LOOP_NONE
	var track := anim.add_track(Animation.TYPE_POSITION_3D)
	anim.track_set_path(track, NodePath("Visual"))
	anim.position_track_insert_key(track, 0.0, Vector3(0, 0, 0))
	anim.position_track_insert_key(track, 0.12, Vector3(0, 0.1, 0))
	anim.position_track_insert_key(track, 0.35, Vector3(0, 0, 0))
	lib.add_animation("react", anim)


func _add_talk(lib: AnimationLibrary) -> void:
	## Gesticulação leve (fallback quando não há clip Talk no glTF).
	var anim := Animation.new()
	anim.length = 0.8
	anim.loop_mode = Animation.LOOP_LINEAR
	var bob := anim.add_track(Animation.TYPE_POSITION_3D)
	anim.track_set_path(bob, NodePath("Visual"))
	anim.position_track_insert_key(bob, 0.0, Vector3(0, 0.01, 0))
	anim.position_track_insert_key(bob, 0.4, Vector3(0, 0.05, 0))
	anim.position_track_insert_key(bob, 0.8, Vector3(0, 0.01, 0))
	var sway := anim.add_track(Animation.TYPE_ROTATION_3D)
	anim.track_set_path(sway, NodePath("Visual"))
	anim.rotation_track_insert_key(sway, 0.0, Quaternion.from_euler(Vector3(0.02, -0.1, 0)))
	anim.rotation_track_insert_key(sway, 0.4, Quaternion.from_euler(Vector3(0.02, 0.1, 0)))
	anim.rotation_track_insert_key(sway, 0.8, Quaternion.from_euler(Vector3(0.02, -0.1, 0)))
	lib.add_animation("talk", anim)
	lib.add_animation("Talk", anim.duplicate())


func _apply_pose(pose: String, target: Node3D, face_target: bool) -> void:
	if body == null:
		return
	_clear_pose()
	_posed = true
	_pre_pose_body_pos = body.global_position
	_pre_pose_captured = true
	var pose_node := _pose_visual if _pose_visual else visual

	match pose:
		"sit_sofa":
			_pose_sit(target, face_target, pose_node)
		"lie_bed":
			_pose_lie(target, pose_node)
		_:
			_pose_stand_use(target, face_target)


func _pose_stand_use(target: Node3D, face_target: bool) -> void:
	if target == null or not face_target:
		return
	var facing := _local_dir_meta(target, "stand_facing", Vector3(0, 0, 1))
	var world_dir := (target.global_transform.basis * facing).normalized()
	world_dir.y = 0.0
	if world_dir.length_squared() < 0.01:
		var look := target.global_position
		look.y = body.global_position.y
		world_dir = look - body.global_position
		world_dir.y = 0.0
	if world_dir.length_squared() > 0.01:
		body.look_at(body.global_position + world_dir.normalized(), Vector3.UP)


func _pose_sit(target: Node3D, face_target: bool, pose_node: Node3D) -> void:
	if target == null:
		if pose_node:
			pose_node.position = Vector3(0.0, -0.04, 0.0)
		return
	var seat := _world_point_meta(target, "seat_offset", Vector3(0.0, 0.48, -0.12))
	## Assento alinha o QUADRIL (não os pés) — origin fica ~hip_height abaixo do cushion.
	var hip_h := _estimate_hip_height()
	## Fração do hip: evita afundar o tronco no cushion (malha do quadril fica abaixo do osso Hips).
	var sit_pos := seat
	sit_pos.y = seat.y - hip_h * 0.62 + 0.04
	body.global_position = sit_pos
	if pose_node:
		pose_node.position = _local_vec_meta(target, "sit_visual_offset", Vector3(0.0, 0.0, 0.02))
	if face_target:
		var facing := _local_dir_meta(target, "seat_facing", Vector3(0.0, 0.0, -1.0))
		var world_dir := (target.global_transform.basis * facing)
		world_dir.y = 0.0
		if world_dir.length_squared() > 0.01:
			body.look_at(body.global_position + world_dir.normalized(), Vector3.UP)


func _estimate_hip_height() -> float:
	## Distância origin→Hips (escala do body_root já entra no global do osso).
	if body == null:
		return 0.32
	var sk: Skeleton3D = null
	if skeleton_pose != null:
		sk = skeleton_pose.skeleton
	if sk == null:
		sk = _find_skeleton_node(body)
	if sk != null:
		var idx := sk.find_bone("Hips")
		if idx >= 0:
			var hips_y := (sk.global_transform * sk.get_bone_global_pose(idx)).origin.y
			var h := hips_y - body.global_position.y
			if h > 0.12 and h < 1.2:
				return h
	return 0.32


func _find_skeleton_node(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n as Skeleton3D
	for c in n.get_children():
		var f := _find_skeleton_node(c)
		if f:
			return f
	return null


func _pose_lie(target: Node3D, pose_node: Node3D) -> void:
	if target == null:
		if pose_node:
			pose_node.rotation_degrees.x = -86.0
			pose_node.position = Vector3(0.0, 0.12, 0.0)
		return
	var bed := _world_point_meta(target, "sleep_offset", Vector3(0.0, 0.52, 0.05))
	body.global_position = bed
	var along := _local_dir_meta(target, "sleep_along", Vector3(1.0, 0.0, 0.0))
	var world_along := (target.global_transform.basis * along)
	world_along.y = 0.0
	if world_along.length_squared() > 0.01:
		body.look_at(body.global_position + world_along.normalized(), Vector3.UP)
	if pose_node:
		var pitch :=  -86.0
		if target.has_meta("lie_pitch_degrees"):
			pitch = float(target.get_meta("lie_pitch_degrees"))
		elif "lie_pitch_degrees" in target:
			pitch = float(target.lie_pitch_degrees)
		pose_node.rotation_degrees.x = pitch
		pose_node.position = _local_vec_meta(target, "lie_visual_offset", Vector3(0.0, 0.12, 0.0))


func _world_point_meta(target: Node3D, meta_name: String, fallback_local: Vector3) -> Vector3:
	var local := fallback_local
	if target.has_meta(meta_name):
		local = target.get_meta(meta_name) as Vector3
	elif meta_name in target:
		local = target.get(meta_name) as Vector3
	return target.global_transform * local


func _local_vec_meta(target: Node3D, meta_name: String, fallback: Vector3) -> Vector3:
	if target.has_meta(meta_name):
		return target.get_meta(meta_name) as Vector3
	if meta_name in target:
		return target.get(meta_name) as Vector3
	return fallback


func _local_dir_meta(target: Node3D, meta_name: String, fallback: Vector3) -> Vector3:
	return _local_vec_meta(target, meta_name, fallback)


func _clear_pose() -> void:
	if not _posed:
		return
	_posed = false
	var pose_node := _pose_visual if _pose_visual else visual
	if pose_node:
		pose_node.position = Vector3.ZERO
		pose_node.rotation = Vector3.ZERO
	## Restaura altura no chão — sentar/dormir elevavam body.global_position.y.
	if body != null and _pre_pose_captured:
		var restored := body.global_position
		restored.y = FLOOR_Y
		## Mantém XZ atuais (pode ter sido teletransportado ao assento); só desce.
		body.global_position = restored
		_pre_pose_captured = false
		if body.has_method("snap_feet_to_floor"):
			body.call("snap_feet_to_floor", FLOOR_Y)
