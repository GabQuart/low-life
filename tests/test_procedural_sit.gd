extends RefCounted
## Pose procedural de sentar: mapa de ossos, JSON de poses e Skeleton3D dobra as pernas.


static func run(registry: Node = null) -> Dictionary:
	var passed := 0
	var failed := 0
	var messages: PackedStringArray = PackedStringArray()

	## Dados
	for path in [
		"res://data/animations/skeleton_bone_map.json",
		"res://data/animations/procedural_poses.json",
	]:
		if FileAccess.file_exists(path):
			passed += 1
		else:
			failed += 1
			messages.append("FAIL: ausente %s" % path)

	var map_file := FileAccess.open("res://data/animations/skeleton_bone_map.json", FileAccess.READ)
	var map_data: Dictionary = JSON.parse_string(map_file.get_as_text())
	var bones: Dictionary = map_data.get("bones", {})
	if bones.has("upper_leg_l") and bones.has("lower_leg_l") and bones.has("head"):
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: bone map incompleto")

	var poses_file := FileAccess.open("res://data/animations/procedural_poses.json", FileAccess.READ)
	var poses_data: Dictionary = JSON.parse_string(poses_file.get_as_text())
	var poses: Dictionary = poses_data.get("poses", {})
	if poses.has("sit_sofa") and poses.has("sit_chair") and poses.has("sit_eat"):
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: poses sit_sofa/chair/eat ausentes")

	## action_anim_map aponta skeleton_pose
	var anim_map_file := FileAccess.open("res://data/animations/action_anim_map.json", FileAccess.READ)
	var anim_map: Dictionary = JSON.parse_string(anim_map_file.get_as_text())
	var sit_entry: Dictionary = anim_map.get("actions", {}).get("sit", {})
	if str(sit_entry.get("skeleton_pose", "")) == "sit_sofa":
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: sit sem skeleton_pose sit_sofa")

	## Instancia glTF + aplica pose
	var path := "res://assets/characters/bodies/Character_Male_1.gltf"
	var packed: PackedScene = load(path) as PackedScene
	if packed == null:
		failed += 1
		messages.append("FAIL: glTF não carrega")
		return {"passed": passed, "failed": failed, "messages": messages}

	var root := Node3D.new()
	var inst := packed.instantiate() as Node3D
	root.add_child(inst)
	var pose_node := ProceduralSkeletonPose.new()
	root.add_child(pose_node)
	if not pose_node.setup_from_root(root):
		failed += 1
		messages.append("FAIL: setup_from_root skeleton")
		root.free()
		return {"passed": passed, "failed": failed, "messages": messages}
	passed += 1

	var sk: Skeleton3D = pose_node.skeleton
	var ul := sk.find_bone("UpperLeg.L")
	var ll := sk.find_bone("LowerLeg.L")
	var stand_ul := sk.get_bone_pose_rotation(ul)
	var stand_ll := sk.get_bone_pose_rotation(ll)

	pose_node.enter_pose("sit_sofa")
	## Força blend completo.
	pose_node._blend = 1.0
	pose_node._target_blend = 1.0
	pose_node._apply_blended(1.0)

	var sit_ul := sk.get_bone_pose_rotation(ul)
	var sit_ll := sk.get_bone_pose_rotation(ll)
	var d_ul := stand_ul.angle_to(sit_ul)
	var d_ll := stand_ll.angle_to(sit_ll)
	if d_ul > deg_to_rad(25.0) and d_ll > deg_to_rad(25.0):
		passed += 1
		messages.append("ok pernas dobradas (ΔUL=%.1f° ΔLL=%.1f°)" % [rad_to_deg(d_ul), rad_to_deg(d_ll)])
	else:
		failed += 1
		messages.append(
			"FAIL: pernas quase retas (ΔUL=%.1f° ΔLL=%.1f°)" % [rad_to_deg(d_ul), rad_to_deg(d_ll)]
		)

	if pose_node.is_sitting() and pose_node.current_pose_id() == "sit_sofa":
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: estado is_sitting")

	## Variantes existem e aplicam
	pose_node.enter_pose("sit_eat")
	pose_node._blend = 1.0
	pose_node._apply_blended(1.0)
	if pose_node.current_pose_id() == "sit_eat":
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: sit_eat")

	root.free()
	return {"passed": passed, "failed": failed, "messages": messages}
