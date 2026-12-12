extends RefCounted
## Testes unitários da ActionQueue (enfileirar, executar, cancelar do meio).


static func run() -> Dictionary:
	var passed := 0
	var failed := 0
	var messages: PackedStringArray = PackedStringArray()

	var eat := InteractionDef.new()
	eat.id = &"eat"
	eat.display_name = "Comer"
	eat.duration_seconds = 1.0
	eat.need_effects = {"hunger": 40.0}

	var sleep := InteractionDef.new()
	sleep.id = &"sleep"
	sleep.display_name = "Dormir"
	sleep.duration_seconds = 2.0
	sleep.need_effects = {"energy": 50.0}

	var sit := InteractionDef.new()
	sit.id = &"sit"
	sit.display_name = "Sentar"
	sit.duration_seconds = 1.0
	sit.need_effects = {"energy": 10.0}

	var queue := ActionQueue.new()
	queue.setup(&"test_sim")

	queue.enqueue(QueuedAction.new(eat, null))
	queue.enqueue(QueuedAction.new(sleep, null))
	queue.enqueue(QueuedAction.new(sit, null))
	if queue.size() == 3:
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: tamanho da fila após 3 enqueue")

	var first := queue.begin_next()
	if first != null and first.interaction.id == &"eat" and queue.size() == 3:
		# size = current + 2 pending = 3
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: begin_next não pegou Comer")

	# Cancela a do meio (índice 1 = Dormir, que está pendente).
	# Fila completa: [Comer agora, Dormir, Sentar] → meio = índice 1.
	if queue.cancel_middle():
		var labels := queue.get_labels()
		var has_sleep := false
		for label in labels:
			if String(label).begins_with("Dormir"):
				has_sleep = true
		if not has_sleep and queue.size() == 2:
			passed += 1
		else:
			failed += 1
			messages.append("FAIL: cancel_middle não removeu Dormir — %s" % str(labels))
	else:
		failed += 1
		messages.append("FAIL: cancel_middle retornou false")

	queue.complete_current()
	var second := queue.begin_next()
	if second != null and second.interaction.id == &"sit":
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: após cancelar meio, próxima deveria ser Sentar")

	queue.complete_current()
	if queue.size() == 0 and not queue.is_busy():
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: fila deveria estar vazia")

	# Cancelar do meio com menos de 3 não deve funcionar.
	queue.enqueue(QueuedAction.new(eat, null))
	queue.enqueue(QueuedAction.new(sleep, null))
	if not queue.cancel_middle():
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: cancel_middle com < 3 deveria falhar")

	return {"passed": passed, "failed": failed, "messages": messages}
