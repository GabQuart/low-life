extends RefCounted
## Mapa JSON de ações → animação; CharacterAnimator resolve sem lógica de needs.


static func run(_registry: Node = null) -> Dictionary:
	var passed := 0
	var failed := 0
	var messages: PackedStringArray = PackedStringArray()

	var anim := CharacterAnimator.new()
	anim._load_map()
	if anim.anim_map.has("actions") and anim.anim_map.has("default_walk"):
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: action_anim_map.json não carregou")

	if str(anim.anim_map.get("default_idle", "")) == "Idle":
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: default_idle deveria ser Idle (clip glTF)")

	for action_id in ["eat", "sleep", "sit", "watch_tv", "wash"]:
		var entry: Dictionary = anim.resolve_action_animation(StringName(action_id))
		if str(entry.get("animation", "")) != "":
			passed += 1
		else:
			failed += 1
			messages.append("FAIL: sem animação para %s" % action_id)

	for action_id in ["eat", "watch_tv", "wash"]:
		var entry2: Dictionary = anim.resolve_action_animation(StringName(action_id))
		if bool(entry2.get("awaits_dedicated_clip", false)):
			passed += 1
		else:
			failed += 1
			messages.append("FAIL: %s deveria marcar awaits_dedicated_clip" % action_id)

	var sleep_entry: Dictionary = anim.resolve_action_animation(&"sleep")
	if (
		str(sleep_entry.get("pose", "")) == "lie_bed"
		and str(sleep_entry.get("skeleton_pose", "")) == "lie_bed"
		and not bool(sleep_entry.get("awaits_dedicated_clip", true))
	):
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: sleep deveria usar skeleton_pose lie_bed procedural")

	var sit_entry: Dictionary = anim.resolve_action_animation(&"sit")
	if str(sit_entry.get("pose", "")) == "sit_sofa" and str(sit_entry.get("skeleton_pose", "")) == "sit_sofa":
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: sit deveria usar pose/skeleton_pose sit_sofa")

	return {"passed": passed, "failed": failed, "messages": messages}
