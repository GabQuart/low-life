extends RefCounted
## Pose procedural de deitar: dados + BodyAnchor pitch + ossos.


static func run(registry: Node = null) -> Dictionary:
	var passed := 0
	var failed := 0
	var messages: PackedStringArray = PackedStringArray()

	var poses_file := FileAccess.open("res://data/animations/procedural_poses.json", FileAccess.READ)
	var poses_data: Dictionary = JSON.parse_string(poses_file.get_as_text())
	var poses: Dictionary = poses_data.get("poses", {})
	if poses.has("lie_bed") and poses.has("lie_side"):
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: lie_bed/lie_side ausentes")

	var anim_map_file := FileAccess.open("res://data/animations/action_anim_map.json", FileAccess.READ)
	var anim_map: Dictionary = JSON.parse_string(anim_map_file.get_as_text())
	var sleep_entry: Dictionary = anim_map.get("actions", {}).get("sleep", {})
	if str(sleep_entry.get("skeleton_pose", "")) == "lie_bed":
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: sleep sem skeleton_pose lie_bed")

	var bed_cfg_file := FileAccess.open("res://data/world/prop_poses.json", FileAccess.READ)
	var bed_cfg: Dictionary = JSON.parse_string(bed_cfg_file.get_as_text()).get("bed", {})
	if str(bed_cfg.get("lie_mode", "")) == "back" and bed_cfg.has("sleep_offset"):
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: bed prop_poses incompleto")

	var path := "res://assets/characters/bodies/Character_Male_1.gltf"
	var packed: PackedScene = load(path) as PackedScene
	if packed == null:
		failed += 1
		messages.append("FAIL: glTF")
		return {"passed": passed, "failed": failed, "messages": messages}

	var root := Node3D.new()
	var inst := packed.instantiate() as Node3D
	root.add_child(inst)
	var pose_node := ProceduralSkeletonPose.new()
	root.add_child(pose_node)
	if not pose_node.setup_from_root(root):
		failed += 1
		messages.append("FAIL: setup skeleton")
		root.free()
		return {"passed": passed, "failed": failed, "messages": messages}
	passed += 1

	var sk: Skeleton3D = pose_node.skeleton
	var arm := sk.find_bone("UpperArm.L")
	var stand := sk.get_bone_pose_rotation(arm)
	pose_node.enter_pose("lie_bed")
	pose_node._blend = 1.0
	pose_node._apply_blended(1.0)
	var lie := sk.get_bone_pose_rotation(arm)
	if stand.angle_to(lie) > deg_to_rad(8.0):
		passed += 1
		messages.append("ok braço lie Δ=%.1f°" % rad_to_deg(stand.angle_to(lie)))
	else:
		failed += 1
		messages.append("FAIL: braço quase igual ao Idle no lie")

	if pose_node.is_sitting() and pose_node.current_pose_id() == "lie_bed":
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: estado lie")

	root.free()
	return {"passed": passed, "failed": failed, "messages": messages}
