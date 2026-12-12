extends RefCounted
## Integração leve: interação "eat" restaura fome após decaimento.


static func run(registry: Node) -> Dictionary:
	var passed := 0
	var failed := 0
	var messages: PackedStringArray = PackedStringArray()

	var system := NeedSystem.new()
	system.setup(&"integration", registry.need_defs)
	system.set_value(&"hunger", 30.0)
	system.tick_decay(2.0)
	var after_decay := system.get_value(&"hunger")
	var eat: InteractionDef = registry.get_interaction(&"eat")
	if eat == null:
		failed += 1
		messages.append("FAIL: eat ausente")
		return {"passed": passed, "failed": failed, "messages": messages}

	system.apply_effects(eat.need_effects)
	var after_eat := system.get_value(&"hunger")
	if after_eat > after_decay and after_eat <= 100.0:
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: eat não restaurou fome (%s -> %s)" % [after_decay, after_eat])

	var queue := ActionQueue.new()
	queue.setup(&"integration")
	queue.enqueue(QueuedAction.new(eat, null))
	queue.enqueue(QueuedAction.new(registry.get_interaction(&"sleep"), null))
	queue.enqueue(QueuedAction.new(registry.get_interaction(&"sit"), null))
	queue.begin_next()
	if queue.cancel_middle() and queue.get_labels().size() == 2:
		passed += 1
	else:
		failed += 1
		messages.append("FAIL: fluxo fila+cancel no meio")

	return {"passed": passed, "failed": failed, "messages": messages}
