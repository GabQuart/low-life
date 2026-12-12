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
## Transform do body/visual antes de sentar/dormir — restaurado ao sair.
var _pre_pose_body_pos: Vector3 = Vector3.ZERO
var _pre_pose_body_basis: Basis = Basis.IDENTITY
var _pre_pose_visual_pos: Vector3 = Vector3.ZERO
var _pre_pose_visual_rot: Vector3 = Vector3.ZERO
var _pre_pose_captured: bool = false
var _sleeping_face: bool = false
const FLOOR_Y := 0.0
## Transição suave até o assento / de volta ao chão (Tween com ease in-out).
var _root_tween: Tween
var _pending_sit_target: Node3D = null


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
	if skel_pose.is_empty() and pose.begins_with("lie_"):
		skel_pose = pose
	skel_pose = _resolve_pose_variant(skel_pose, target)
	var face_target := bool(entry.get("face_target", true))
	if pose.begins_with("sit_"):
		## Transição: vira para o assento e desce até o quadril na almofada (sem teleporte).
		_begin_sit_transition(target, face_target, skel_pose)
		return
	_apply_pose(pose, target, face_target)
	if not skel_pose.is_empty() and skeleton_pose != null and skeleton_pose.has_skeleton():
		_begin_skeleton_pose(skel_pose)
		if pose.begins_with("lie_"):
			_align_lie_to_mattress(target)
			_set_sleeping_face(true)
	else:
		_end_skeleton_pose(false)
		_play_named(
			str(entry.get("animation", "Idle")),
			str(entry.get("fallback_animation", entry.get("animation", "idle")))
		)


func stop_action() -> void:
	## Sai da pose com blend: levanta do assento de volta ao ponto pré-pose.
	if _posed and _pre_pose_captured and body != null:
		_begin_stand_transition()
		return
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


func _kill_root_tween() -> void:
	if _root_tween != null and _root_tween.is_valid():
		_root_tween.kill()
	_root_tween = null


func _begin_sit_transition(target: Node3D, face_target: bool, skel_pose: String) -> void:
	if body == null:
		return
	_clear_pose()
	_posed = true
	_pre_pose_body_pos = body.global_position
	_pre_pose_body_basis = body.global_transform.basis
	var pose_node := _pose_visual if _pose_visual else visual
	if pose_node:
		_pre_pose_visual_pos = pose_node.position
		_pre_pose_visual_rot = pose_node.rotation_degrees
		pose_node.position = _local_vec_meta(target, "sit_visual_offset", Vector3.ZERO) if target else Vector3.ZERO
	_pre_pose_captured = true
	_pending_sit_target = target

	var end_yaw := body.rotation.y
	if face_target and target != null:
		var facing := _local_dir_meta(target, "seat_facing", Vector3(0.0, 0.0, -1.0))
		var world_fwd := (target.global_transform.basis * facing)
		world_fwd.y = 0.0
		if world_fwd.length_squared() > 0.01:
			end_yaw = atan2(-world_fwd.x, -world_fwd.z)

	## Calibra destino com pose completa, depois inicia blend ósseo do zero.
	var end_pos := _compute_sit_root_position(target)
	if not skel_pose.is_empty() and skeleton_pose != null and skeleton_pose.has_skeleton():
		_begin_skeleton_pose(skel_pose)
		if target != null:
			var saved := body.global_position
			var saved_yaw := body.rotation.y
			body.global_position = end_pos
			body.rotation = Vector3(0.0, end_yaw, 0.0)
			_align_hips_to_seat(target, true)
			end_pos = body.global_position
			body.global_position = saved
			body.rotation = Vector3(0.0, saved_yaw, 0.0)
			## Volta o blend para animar a entrada (enter_pose já setou target=1).
			skeleton_pose._blend = 0.0
			skeleton_pose._apply_blended(0.0)

	var duration := 0.55
	if skeleton_pose != null:
		duration = float(skeleton_pose.poses_cfg.get("blend_in_seconds", duration))
	var from_yaw := body.rotation.y
	var to_yaw := _shortest_yaw(from_yaw, end_yaw)
	_kill_root_tween()
	_root_tween = create_tween()
	_root_tween.set_parallel(true)
	_root_tween.set_ease(Tween.EASE_IN_OUT)
	_root_tween.set_trans(Tween.TRANS_SINE)
	_root_tween.tween_property(body, "global_position", end_pos, duration)
	_root_tween.tween_method(_set_body_yaw, from_yaw, to_yaw, duration)
	_root_tween.chain().tween_callback(_on_sit_tween_finished)


func _set_body_yaw(yaw: float) -> void:
	if body != null and is_instance_valid(body):
		body.rotation = Vector3(0.0, yaw, 0.0)


func _on_sit_tween_finished() -> void:
	_root_tween = null
	if _pending_sit_target != null and is_instance_valid(_pending_sit_target):
		_align_hips_to_seat(_pending_sit_target, true)
	_pending_sit_target = null


func _begin_stand_transition() -> void:
	_pending_sit_target = null
	var dest := _pre_pose_body_pos
	dest.y = FLOOR_Y
	var from_yaw := body.rotation.y
	var fwd := -_pre_pose_body_basis.z
	fwd.y = 0.0
	var end_yaw := from_yaw
	if fwd.length_squared() > 0.01:
		end_yaw = atan2(-fwd.x, -fwd.z)
	var to_yaw := _shortest_yaw(from_yaw, end_yaw)
	var duration := 0.45
	if skeleton_pose != null:
		duration = float(skeleton_pose.poses_cfg.get("blend_out_seconds", duration))
	_end_skeleton_pose(true)
	_kill_root_tween()
	_root_tween = create_tween()
	_root_tween.set_parallel(true)
	_root_tween.set_ease(Tween.EASE_IN_OUT)
	_root_tween.set_trans(Tween.TRANS_SINE)
	_root_tween.tween_property(body, "global_position", dest, duration)
	_root_tween.tween_method(_set_body_yaw, from_yaw, to_yaw, duration)
	_root_tween.chain().tween_callback(_finish_stand_transition)


func _finish_stand_transition() -> void:
	_root_tween = null
	_clear_pose()
	play_react()
	var tree := get_tree()
	if tree:
		tree.create_timer(0.4).timeout.connect(func() -> void:
			if is_instance_valid(self):
				play_idle()
		, CONNECT_ONE_SHOT)
	else:
		play_idle()


func _shortest_yaw(from_yaw: float, to_yaw: float) -> float:
	var d := fposmod(to_yaw - from_yaw + PI, TAU) - PI
	return from_yaw + d


func _compute_sit_root_position(target: Node3D) -> Vector3:
	if target == null:
		return body.global_position if body else Vector3.ZERO
	var seat := _world_point_meta(target, "seat_offset", Vector3(0.0, 0.45, 0.12))
	var hip_h := _estimate_hip_height()
	var sit_pos := seat
	sit_pos.y = seat.y - hip_h
	## Bias opcional (quase sempre 0): desloca no eixo seat_facing sem sair do assento.
	var facing := _local_dir_meta(target, "seat_facing", Vector3(0.0, 0.0, -1.0))
	var world_fwd := (target.global_transform.basis * facing)
	world_fwd.y = 0.0
	if world_fwd.length_squared() > 0.01:
		var forward_bias := 0.0
		if target.has_meta("sit_forward_bias"):
			forward_bias = float(target.get_meta("sit_forward_bias"))
		elif "sit_forward_bias" in target:
			forward_bias = float(target.sit_forward_bias)
		sit_pos += world_fwd.normalized() * forward_bias
	return sit_pos


func _resolve_pose_variant(skel_pose: String, target: Node3D) -> String:
	if skel_pose.is_empty() or target == null:
		return skel_pose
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
	if skel_pose.begins_with("lie"):
		var mode := "back"
		if target.has_meta("lie_mode"):
			mode = str(target.get_meta("lie_mode"))
		elif "lie_mode" in target:
			mode = str(target.lie_mode)
		if mode == "side":
			return "lie_side"
		return "lie_bed"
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
	_set_sleeping_face(false)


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
	_pre_pose_body_basis = body.global_transform.basis
	var pose_node := _pose_visual if _pose_visual else visual
	if pose_node:
		_pre_pose_visual_pos = pose_node.position
		_pre_pose_visual_rot = pose_node.rotation_degrees
	_pre_pose_captured = true

	if pose.begins_with("sit_"):
		_pose_sit(target, face_target, pose_node)
	elif pose.begins_with("lie_"):
		_pose_lie(target, pose_node)
	else:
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
	## Caminho instantâneo (testes / fallback). Preferir _begin_sit_transition.
	if pose_node:
		pose_node.position = (
			_local_vec_meta(target, "sit_visual_offset", Vector3.ZERO) if target else Vector3.ZERO
		)
	if target == null:
		return
	var sit_pos := _compute_sit_root_position(target)
	body.global_position = sit_pos
	var facing := _local_dir_meta(target, "seat_facing", Vector3(0.0, 0.0, -1.0))
	var world_fwd := (target.global_transform.basis * facing)
	world_fwd.y = 0.0
	if face_target and world_fwd.length_squared() > 0.01:
		body.look_at(body.global_position + world_fwd.normalized(), Vector3.UP)


## Após a pose procedural: Hips no seat_offset (XZ + Y com embed).
func _align_hips_to_seat(target: Node3D, force_full_pose: bool = true) -> void:
	if body == null or target == null:
		return
	if force_full_pose and skeleton_pose != null and skeleton_pose.has_skeleton():
		## Aplica pose completa para medir o quadril real (não o Idle).
		skeleton_pose._blend = 1.0
		skeleton_pose._target_blend = 1.0
		skeleton_pose._apply_blended(1.0)
	var seat := _world_point_meta(target, "seat_offset", Vector3(0.0, 0.45, 0.12))
	var hips := _get_hips_world_pos()
	if hips.is_equal_approx(Vector3(INF, INF, INF)):
		return
	## Embed mínimo no cushion (negativo = afunda um pouco).
	var embed := -0.015
	if target.has_meta("sit_seat_embed"):
		embed = float(target.get_meta("sit_seat_embed"))
	var target_hips := seat + Vector3(0.0, embed, 0.0)
	body.global_position += target_hips - hips


func _get_hips_world_y() -> float:
	var p := _get_hips_world_pos()
	if p.is_equal_approx(Vector3(INF, INF, INF)):
		return NAN
	return p.y


func _get_hips_world_pos() -> Vector3:
	var sk := _find_skeleton_node(body)
	if skeleton_pose != null and skeleton_pose.skeleton != null:
		sk = skeleton_pose.skeleton
	if sk == null:
		return Vector3(INF, INF, INF)
	var idx := sk.find_bone("Hips")
	if idx < 0:
		idx = sk.find_bone("Body")
	if idx < 0:
		return Vector3(INF, INF, INF)
	return (sk.global_transform * sk.get_bone_global_pose(idx)).origin


func _estimate_hip_height() -> float:
	## Distância origin→Hips com BodyAnchor.y zerado (medida “em pé” sem bias de chão).
	if body == null:
		return 0.34
	var pose_node := _pose_visual if _pose_visual else visual
	var saved_y := 0.0
	if pose_node:
		saved_y = pose_node.position.y
		pose_node.position.y = 0.0
	var sk: Skeleton3D = null
	if skeleton_pose != null:
		sk = skeleton_pose.skeleton
	if sk == null:
		sk = _find_skeleton_node(body)
	var h := 0.34
	if sk != null:
		var idx := sk.find_bone("Hips")
		if idx >= 0:
			var hips_y := (sk.global_transform * sk.get_bone_global_pose(idx)).origin.y
			h = hips_y - body.global_position.y
			if h < 0.12 or h > 1.2:
				h = 0.34
	if pose_node:
		pose_node.position.y = saved_y
	return h


func _find_skeleton_node(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n as Skeleton3D
	for c in n.get_children():
		var f := _find_skeleton_node(c)
		if f:
			return f
	return null


func _pose_lie(target: Node3D, pose_node: Node3D) -> void:
	## Deitar: orienta o CharacterBody no eixo da cama e pitch no BodyAnchor (glTF).
	if pose_node:
		pose_node.position = Vector3.ZERO
	if target == null:
		if pose_node:
			var yaw0 := _facing_yaw_degrees()
			pose_node.rotation_degrees = Vector3(90.0, yaw0, 0.0)
		return
	var bed := _world_point_meta(target, "sleep_offset", Vector3(0.0, 0.56, -0.1))
	body.global_position = bed
	## Pés na direção sleep_along; cabeça no sentido oposto (travesseiro).
	var along := _local_dir_meta(target, "sleep_along", Vector3(0.0, 0.0, 1.0))
	var world_along := (target.global_transform.basis * along)
	world_along.y = 0.0
	if world_along.length_squared() > 0.01:
		body.look_at(body.global_position + world_along.normalized(), Vector3.UP)
	if pose_node:
		var yaw := _facing_yaw_degrees()
		## +90 deita de costas (rosto +Y); -90 deita de bruços.
		var pitch := 90.0
		var roll := 0.0
		if target.has_meta("lie_pitch_degrees"):
			pitch = float(target.get_meta("lie_pitch_degrees"))
		elif "lie_pitch_degrees" in target:
			pitch = float(target.lie_pitch_degrees)
		if target.has_meta("lie_roll_degrees"):
			roll = float(target.get_meta("lie_roll_degrees"))
		elif "lie_roll_degrees" in target:
			roll = float(target.lie_roll_degrees)
		var mode := "back"
		if target.has_meta("lie_mode"):
			mode = str(target.get_meta("lie_mode"))
		elif "lie_mode" in target:
			mode = str(target.lie_mode)
		if mode == "side" and is_zero_approx(roll):
			roll = 80.0
		pose_node.rotation_degrees = Vector3(pitch, yaw, roll)
		pose_node.position = _local_vec_meta(target, "lie_visual_offset", Vector3.ZERO)


func _align_lie_to_mattress(target: Node3D) -> void:
	if body == null or target == null:
		return
	if skeleton_pose != null and skeleton_pose.has_skeleton():
		skeleton_pose._blend = 1.0
		skeleton_pose._target_blend = 1.0
		skeleton_pose._apply_blended(1.0)
	var mattress := _world_point_meta(target, "sleep_offset", Vector3(0.0, 0.56, -0.1))
	var embed := -0.02
	if target.has_meta("lie_body_embed"):
		embed = float(target.get_meta("lie_body_embed"))
	## Ponto de contato: AABB mais baixo do mesh (costas no colchão).
	var bottom := mattress.y
	if body.has_method("compute_mesh_aabb"):
		var aabb: AABB = body.call("compute_mesh_aabb")
		if aabb.size.y > 0.01:
			bottom = aabb.position.y
	var delta := (mattress.y + embed) - bottom
	body.global_position.y += delta


func _facing_yaw_degrees() -> float:
	if body != null and body.get("art_params") is Dictionary:
		var ap: Dictionary = body.get("art_params")
		if ap.has("facing_yaw_degrees"):
			return float(ap["facing_yaw_degrees"])
	var pose_node := _pose_visual if _pose_visual else visual
	if pose_node and pose_node.name == "BodyAnchor":
		return 180.0
	return 0.0


func _set_sleeping_face(enabled: bool) -> void:
	_sleeping_face = enabled
	if body != null and body.has_method("set_sleeping_face"):
		body.call("set_sleeping_face", enabled)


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
	_kill_root_tween()
	_pending_sit_target = null
	if not _posed:
		return
	_posed = false
	_set_sleeping_face(false)
	var pose_node := _pose_visual if _pose_visual else visual
	if pose_node:
		## Restaura yaw do glTF (não zerar — senão o mesh fica de costas).
		var yaw := _facing_yaw_degrees()
		pose_node.position = Vector3.ZERO
		pose_node.rotation_degrees = Vector3(0.0, yaw, 0.0)
	## Restaura XZ/yaw de antes da pose e Y no chão (sai de cima da cama/sofá).
	if body != null and _pre_pose_captured:
		var restored := _pre_pose_body_pos
		restored.y = FLOOR_Y
		body.global_position = restored
		var fwd := -_pre_pose_body_basis.z
		fwd.y = 0.0
		if fwd.length_squared() > 0.01:
			body.look_at(body.global_position + fwd.normalized(), Vector3.UP)
		_pre_pose_captured = false
		if body.has_method("snap_feet_to_floor"):
			body.call("snap_feet_to_floor", FLOOR_Y)
