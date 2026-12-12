extends SceneTree
## Smoke Main: SocialDirector, tópicos e conversa player→NPC em headless.
## Uso: godot --headless --path . -s res://tests/smoke_main_social.gd


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var failed := 0
	var messages: PackedStringArray = PackedStringArray()
	## Dict evita bug de captura de lambda + await em locals.
	var flags := {"start": false, "finish": false, "begun": false}

	var packed: PackedScene = load("res://scenes/boot/Main.tscn") as PackedScene
	if packed == null:
		printerr("FAIL: Main.tscn não carrega")
		quit(1)
		return

	var bus: Node = root.get_node_or_null("EventBus")
	if bus:
		bus.connect("conversation_started", func(_a, _b, _t) -> void: flags["start"] = true)
		bus.connect("conversation_finished", func(_a, _b, _t, _o) -> void: flags["finish"] = true)
		bus.connect("interaction_begun", func(_id, _label) -> void: flags["begun"] = true)

	var main: Node = packed.instantiate()
	root.add_child(main)
	for _i in 20:
		await process_frame
		await physics_frame

	var social: Node = main.get_node_or_null("SocialDirector")
	if social == null:
		failed += 1
		messages.append("FAIL: SocialDirector ausente")
	else:
		messages.append("ok SocialDirector na cena")

	var registry: Node = root.get_node_or_null("DataRegistry")
	if registry == null or registry.topic_defs.size() < 5:
		failed += 1
		messages.append("FAIL: tópicos não carregados no DataRegistry")
	else:
		messages.append("ok tópicos=%d" % registry.topic_defs.size())

	var player: Node = main.get_node_or_null("PlayerController")
	var npc_ctrl: Node = main.get_node_or_null("NpcController_1")
	if player == null or npc_ctrl == null:
		failed += 1
		messages.append("FAIL: Player/NPC controllers ausentes")
	else:
		messages.append("ok player + npc controllers")

	if social != null and player != null and npc_ctrl != null and registry != null:
		for child in main.get_children():
			if String(child.name).begins_with("NpcController_"):
				var brain = child.get("brain")
				if brain != null:
					brain.enabled = false
				var queue = child.get("queue")
				if queue != null and queue.has_method("clear"):
					queue.clear()
		var player_queue = player.get("queue")
		if player_queue != null and player_queue.has_method("clear"):
			player_queue.clear()

		var store = social.get("store")
		if store != null:
			store.clear()
		## Limpa pending interno do diretor.
		social.set("_pending", {})
		social.set("_busy_partners", {})

		flags["start"] = false
		flags["finish"] = false
		flags["begun"] = false

		var player_body = player.get("body")
		var npc_body = npc_ctrl.get("body")
		if player_body != null and npc_body != null:
			player_body.global_position = npc_body.global_position + Vector3(0.9, 0.0, 0.0)

		var topic = registry.get_topic(&"hobbies")
		if topic == null:
			failed += 1
			messages.append("FAIL: topic hobbies nulo")
		else:
			var ok: bool = social.call("request_conversation", player, npc_ctrl, topic)
			if not ok:
				failed += 1
				messages.append("FAIL: request_conversation retornou false")
			else:
				messages.append("ok conversa enfileirada")

			for _j in 500:
				await process_frame
				await physics_frame
				if bool(flags["finish"]):
					break

			if bool(flags["begun"]):
				messages.append("ok interaction_begun")
			else:
				failed += 1
				messages.append("FAIL: interaction_begun não emitido")

			if bool(flags["start"]):
				messages.append("ok conversation_started")
			else:
				failed += 1
				messages.append("FAIL: conversation_started não emitido")

			if bool(flags["finish"]):
				messages.append("ok conversation_finished")
			else:
				failed += 1
				messages.append("FAIL: conversation_finished não emitido (timeout)")

			if store != null:
				var val: float = store.get_value(player.get("sim_id"), npc_ctrl.get("sim_id"))
				messages.append("ok amizade valor=%.2f" % val)
				## Outcome ruim pode ficar em 0 (clamp); cooldown + finish já provam o fluxo.
				if store.is_on_cooldown(player.get("sim_id"), npc_ctrl.get("sim_id")):
					messages.append("ok cooldown ativo após conversa")
				else:
					failed += 1
					messages.append("FAIL: cooldown deveria estar ativo")
				if bool(flags["finish"]) and store.is_on_cooldown(player.get("sim_id"), npc_ctrl.get("sim_id")):
					messages.append("ok fluxo social completo")


	print("=== Smoke Main social ===")
	for m in messages:
		print("  ", m)
	print("=== %s ===" % ("PASS" if failed == 0 else "FAIL (%d)" % failed))
	main.queue_free()
	quit(0 if failed == 0 else 1)
