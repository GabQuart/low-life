extends RefCounted
## Regressão: orientação do mesh (-Z) e ciclo completo enfileirar→andar→executar→restaurar.
## Falha se o rosto estiver em +Z (andar de costas) ou se a ação não completar / fome não subir.
##
## Cobre também fila longa (3× Comer) com a IA da Lila ativa no mesmo lote.


static func run_async(registry: Node, tree: SceneTree) -> Dictionary:
	var passed := 0
	var failed := 0
	var messages: PackedStringArray = PackedStringArray()

	if registry == null or tree == null:
		return {"passed": 0, "failed": 1, "messages": PackedStringArray(["FAIL: registry/tree nulo"])}

	var world := Node3D.new()
	world.name = "E2EWorld"
	tree.root.add_child(world)

	# Chão simples para CharacterBody3D.
	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = 1
	world.add_child(floor_body)
	var floor_shape := CollisionShape3D.new()
	var floor_box := BoxShape3D.new()
	floor_box.size = Vector3(20, 0.2, 20)
	floor_shape.shape = floor_box
	floor_shape.position = Vector3(0, -0.1, 0)
	floor_body.add_child(floor_shape)

	var fridge := InteractableObject.new()
	fridge.name = "Geladeira"
	fridge.object_tags = PackedStringArray(["fridge", "food"])
	fridge.interaction_offset = Vector3(0.0, 0.0, 1.2)
	fridge.position = Vector3(-3.0, 0.0, -2.5)
	world.add_child(fridge)
	PrimitiveFactory.add_box_collision(fridge, Vector3(0.9, 1.8, 0.7), Vector3(0.0, 0.9, 0.0))

	var bed := InteractableObject.new()
	bed.name = "Cama"
	bed.object_tags = PackedStringArray(["bed"])
	bed.interaction_offset = Vector3(0.0, 0.0, 1.2)
	bed.position = Vector3(3.0, 0.0, -2.5)
	world.add_child(bed)
	PrimitiveFactory.add_box_collision(bed, Vector3(1.6, 0.6, 2.2), Vector3(0.0, 0.3, 0.0))

	var player_body := ChibiCharacter.new()
	player_body.name = "PlayerBody"
	player_body.position = Vector3(0.0, 0.0, 1.0)
	world.add_child(player_body)

	var npc_body := ChibiCharacter.new()
	npc_body.name = "NpcBody"
	npc_body.position = Vector3(1.5, 0.0, 1.0)
	world.add_child(npc_body)

	await tree.process_frame
	await tree.physics_frame

	## 1) Rosto em -Z local (convenção Godot / look_at).
	var eye_z: float = player_body.get_slot(ChibiCharacter.SLOT_EYE_L).position.z
	if eye_z < -0.05:
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: olhos deveriam estar em -Z local (frente Godot); z=%s" % eye_z)

	## 2) Após look_at na direção do movimento, face_forward alinha com a velocidade.
	var move_dir := Vector3(-1.0, 0.0, -0.5).normalized()
	player_body.look_at(player_body.global_position + move_dir, Vector3.UP)
	await tree.process_frame
	var face: Vector3 = player_body.get_face_forward()
	var align: float = face.dot(move_dir)
	if align > 0.85:
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: face_forward não alinha com movimento (dot=%s) — anda de costas" % align)

	## Prova do bug legado: se o "rosto" fosse +basis.z, o alinhamento seria negativo.
	var wrong_face: Vector3 = player_body.global_transform.basis.z.normalized()
	if wrong_face.dot(move_dir) < -0.85:
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: esperado que +Z seja a nuca (dot com movimento < -0.85); got %s" % wrong_face.dot(move_dir))

	var player := SimController.new()
	player.name = "PlayerCtrl"
	world.add_child(player)
	player.set_world_root(world)
	var player_profile := CharacterProfile.new()
	player_profile.sim_id = &"sim_e2e_player"
	player_profile.display_name = "Tester"
	player_profile.player_controlled = true
	player.setup(player_body, registry.need_defs, player_profile)

	var npc := SimController.new()
	npc.name = "NpcCtrl"
	world.add_child(npc)
	npc.set_world_root(world)
	var npc_profile := CharacterProfile.make_npc_roommate()
	npc_profile.sim_id = &"sim_e2e_npc"
	npc.setup(npc_body, registry.need_defs, npc_profile)
	npc.brain.enabled = true
	npc.needs.set_value(&"hunger", 22.0)
	npc.needs.set_value(&"energy", 25.0)

	await tree.physics_frame

	## 3) Chegada deve usar ponto de interação — centro do prop fica longe demais.
	var stand: Vector3 = fridge.get_interaction_point()
	var origin_dist: float = Vector2(stand.x, stand.z).distance_to(
		Vector2(fridge.global_position.x, fridge.global_position.z)
	)
	if origin_dist >= 1.0:
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: offset de interação deveria afastar o stand do centro (≥1); got %s" % origin_dist)

	## 4) Ciclo completo: 3× Comer com fome baixa; precisa restaurar e esvaziar a fila.
	player.needs.set_value(&"hunger", 8.0)
	var hunger_before := player.needs.get_value(&"hunger")
	var eat: InteractionDef = registry.get_interaction(&"eat")
	player.enqueue_interaction(eat, fridge)
	player.enqueue_interaction(eat, fridge)
	player.enqueue_interaction(eat, fridge)

	var finished_count := {"n": 0}
	var bus: Node = tree.root.get_node("EventBus")
	var on_finished := func(sim_id: StringName, _label: String) -> void:
		if sim_id == player.sim_id:
			finished_count["n"] = int(finished_count["n"]) + 1
	bus.action_finished.connect(on_finished)

	var max_frames := 2400
	var frame := 0
	var saw_exec := false
	var min_hunger_during := hunger_before
	while frame < max_frames and int(finished_count["n"]) < 3:
		await tree.physics_frame
		frame += 1
		if player._executing:
			saw_exec = true
		min_hunger_during = minf(min_hunger_during, player.needs.get_value(&"hunger"))

	bus.action_finished.disconnect(on_finished)

	if saw_exec:
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: ação Comer nunca entrou em execução (fila presa na chegada?)")

	if int(finished_count["n"]) >= 3:
		passed += 1
	else:
		failed += 1
		messages.append(
			"FAIL: esperava 3 Comer concluídos; finished=%s queue=%s hung=%s frames=%s"
			% [finished_count["n"], player.queue.get_labels(), player.needs.get_value(&"hunger"), frame]
		)

	var hunger_after := player.needs.get_value(&"hunger")
	if hunger_after > hunger_before + 20.0:
		passed += 1
	else:
		failed += 1
		messages.append(
			"FAIL: fome não restaurou após ciclo (antes=%s depois=%s min_durante=%s)"
			% [hunger_before, hunger_after, min_hunger_during]
		)

	if player.queue.size() == 0 and not player._executing:
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: fila do jogador deveria estar vazia ao fim; %s" % str(player.queue.get_labels()))

	## 5) Durante execução o decaimento via GameClock pausa.
	player.needs.set_value(&"hunger", 40.0)
	player.enqueue_interaction(eat, fridge)
	var started := false
	for _i in 600:
		await tree.physics_frame
		if player._executing:
			started = true
			break
	if started and player._decay_paused:
		passed += 1
		var h1 := player.needs.get_value(&"hunger")
		var clock: Node = tree.root.get_node("GameClock")
		clock.time_advanced.emit(2.0, clock.total_game_hours + 2.0)
		var h2 := player.needs.get_value(&"hunger")
		if is_equal_approx(h1, h2):
			passed += 1
		else:
			failed += 1
			messages.append("FAIL: GameClock decaiu durante execução (%s -> %s)" % [h1, h2])
		for _j in 600:
			await tree.physics_frame
			if not player._executing and player.queue.size() == 0:
				break
	else:
		failed += 2
		messages.append(
			"FAIL: não iniciou execução com decay pausado (started=%s paused=%s)"
			% [started, player._decay_paused]
		)

	## 6) IA da Lila consegue completar pelo menos uma ação (não trava a fila dela).
	var npc_finished := {"n": 0}
	var on_npc_finished := func(sim_id: StringName, _label: String) -> void:
		if sim_id == npc.sim_id:
			npc_finished["n"] = int(npc_finished["n"]) + 1
	bus.action_finished.connect(on_npc_finished)
	npc.brain._cooldown = 0.0
	npc.needs.set_value(&"hunger", 15.0)
	npc.needs.set_value(&"energy", 15.0)
	for _k in 1200:
		await tree.physics_frame
		if int(npc_finished["n"]) >= 1:
			break
	bus.action_finished.disconnect(on_npc_finished)
	if int(npc_finished["n"]) >= 1:
		passed += 1
	else:
		failed += 1
		messages.append(
			"FAIL: IA da Lila não completou ação; queue=%s exec=%s"
			% [npc.queue.get_labels(), npc._executing]
		)

	world.queue_free()
	await tree.process_frame

	return {"passed": passed, "failed": failed, "messages": messages}
