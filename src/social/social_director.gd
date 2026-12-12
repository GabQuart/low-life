class_name SocialDirector
extends Node
## Orquestra conversas, balões, cooldown e decaimento de amizade.
## Lógica pura fica em RelationshipStore / ConversationResolver.

var store: RelationshipStore = RelationshipStore.new()
var resolver: ConversationResolver = ConversationResolver.new()
var sims: Array = [] ## Array[SimController]
var player: SimController
var social_menu: SocialMenu
var friends_panel: FriendsPanel

## action_key -> resultado já resolvido (para aplicar no finish)
var _pending: Dictionary = {}
## sim_id ocupado em conversa (parceiro parado/virado)
var _busy_partners: Dictionary = {}
## partner_id -> brain.enabled anterior
var _partner_brain_was_enabled: Dictionary = {}


func setup(p_config: FriendshipConfig) -> void:
	store.setup(p_config)
	resolver.setup(hash("social_director"))
	if not GameClock.time_advanced.is_connected(_on_time_advanced):
		GameClock.time_advanced.connect(_on_time_advanced)
	if not EventBus.interaction_begun.is_connected(_on_interaction_begun):
		EventBus.interaction_begun.connect(_on_interaction_begun)
	if not EventBus.action_finished.is_connected(_on_action_finished):
		EventBus.action_finished.connect(_on_action_finished)


func set_ui(menu: SocialMenu, panel: FriendsPanel) -> void:
	social_menu = menu
	friends_panel = panel
	if social_menu:
		social_menu.topic_chosen.connect(_on_topic_chosen)
		social_menu.closed.connect(func() -> void: pass)
	if friends_panel:
		friends_panel.bind_store(store)


func register_sim(ctrl: SimController) -> void:
	if ctrl == null:
		return
	if not sims.has(ctrl):
		sims.append(ctrl)
	if ctrl.body:
		ctrl.body.set_meta("sim_id", String(ctrl.sim_id))
		ctrl.body.set_meta("sim_controller", ctrl)
		if not ctrl.body.is_in_group("sim_bodies"):
			ctrl.body.add_to_group("sim_bodies")
	_refresh_friends_ui()


func set_player(ctrl: SimController) -> void:
	player = ctrl
	register_sim(ctrl)
	if friends_panel:
		friends_panel.set_tracked_sim(ctrl.sim_id)


func find_controller_for_body(body: Node) -> SimController:
	if body == null:
		return null
	if body.has_meta("sim_controller"):
		var ctrl = body.get_meta("sim_controller")
		if ctrl is SimController:
			return ctrl
	for s in sims:
		if s != null and is_instance_valid(s) and s.body == body:
			return s
	return null


func open_menu_for_npc(npc: SimController) -> void:
	if social_menu == null or player == null or npc == null:
		return
	if npc == player:
		return
	var on_cd := store.is_on_cooldown(player.sim_id, npc.sim_id)
	var remaining := store.get_cooldown_remaining(player.sim_id, npc.sim_id)
	var level := store.get_level(player.sim_id, npc.sim_id)
	social_menu.open_for(
		npc,
		DataRegistry.all_topics(),
		on_cd,
		remaining,
		str(level.get("display_name", "Desconhecido")),
		store.get_value(player.sim_id, npc.sim_id)
	)


func request_conversation(actor: SimController, partner: SimController, topic: TopicDef) -> bool:
	if actor == null or partner == null or topic == null:
		return false
	if actor == partner:
		return false
	if store.is_on_cooldown(actor.sim_id, partner.sim_id):
		EventBus.status_message.emit(
			"Aguarde um pouco para falar de novo com %s." % partner.display_name
		)
		return false
	if actor.queue != null and (actor.queue.is_busy() or actor.queue.size() > 0):
		## Ainda permite enfileirar no fim.
		pass

	var interaction := DataRegistry.get_interaction(&"converse")
	if interaction == null:
		interaction = _make_fallback_converse(topic)
	else:
		## Cópia leve com duração/nome do tópico.
		var copy := InteractionDef.new()
		copy.id = &"converse"
		copy.display_name = "Conversar: %s" % topic.display_name
		copy.duration_seconds = topic.duration_seconds
		copy.need_effects = {}
		copy.object_tags = PackedStringArray(["sim"])
		interaction = copy

	var action := QueuedAction.new(interaction, partner.body)
	action.payload = {
		"social": true,
		"topic_id": String(topic.id),
		"partner_id": String(partner.sim_id),
		"actor_id": String(actor.sim_id),
	}
	action.label = "Conversar: %s" % topic.display_name
	actor.queue.enqueue(action)
	EventBus.status_message.emit(
		"%s vai conversar com %s sobre %s." % [actor.display_name, partner.display_name, topic.display_name]
	)
	EventBus.conversation_requested.emit(actor.sim_id, partner.sim_id, topic.id)
	return true


func get_social_stand_point(actor_body: Node3D, partner_body: Node3D) -> Vector3:
	if partner_body == null:
		return actor_body.global_position if actor_body else Vector3.ZERO
	var dist := store.config.approach_distance if store and store.config else 1.05
	var partner_pos := partner_body.global_position
	if actor_body == null:
		return partner_pos + Vector3(dist, 0, 0)
	var away := actor_body.global_position - partner_pos
	away.y = 0.0
	if away.length_squared() < 0.0001:
		away = Vector3(1, 0, 0)
	else:
		away = away.normalized()
	return Vector3(partner_pos.x + away.x * dist, actor_body.global_position.y, partner_pos.z + away.z * dist)


func evaluate_ai_social_candidates(actor: SimController) -> ActionCandidate:
	if actor == null or actor.needs == null:
		return null
	if store == null:
		return null
	var social_urgency := 1.0 - actor.needs.get_normalized(&"social")
	if actor.needs.is_low(&"social"):
		social_urgency = maxf(social_urgency, 0.7) * 1.25
	if social_urgency < 0.32 and actor.traits != null and not actor.traits.has_trait(&"extrovertido"):
		return null

	var best: ActionCandidate = null
	var topics := DataRegistry.all_topics()
	for other in sims:
		if other == null or not is_instance_valid(other) or other == actor:
			continue
		## NPCs conversam entre si; jogador inicia via menu.
		if other.player_controlled:
			continue
		if other.body == null or not is_instance_valid(other.body):
			continue
		if store.is_on_cooldown(actor.sim_id, other.sim_id):
			continue
		if _busy_partners.has(String(other.sim_id)) or _busy_partners.has(String(actor.sim_id)):
			continue
		if other.queue != null and other.queue.is_busy():
			continue
		var topic := resolver.pick_topic_for_ai(topics, actor.traits, other.traits)
		if topic == null:
			continue
		var trait_w := 1.0
		if actor.traits != null:
			trait_w = actor.traits.combined_weight_for_need(&"social")
		var friendship := store.get_value(actor.sim_id, other.sim_id)
		## Prefere falar com quem já conhece um pouco, mas permite desconhecidos.
		var bond := 0.65 + clampf(friendship / 100.0, 0.0, 1.0) * 0.55
		var score := social_urgency * trait_w * bond * (0.85 + resolver.affinity_for_listener(topic, other.traits) * 0.4)
		if score < 0.38:
			continue
		if best == null or score > best.score:
			var interaction := InteractionDef.new()
			interaction.id = &"converse"
			interaction.display_name = "Conversar: %s" % topic.display_name
			interaction.duration_seconds = topic.duration_seconds
			interaction.need_effects = {}
			interaction.object_tags = PackedStringArray(["sim"])
			best = ActionCandidate.new(interaction, other.body, score, "social→%s" % String(topic.id), false)
			best.payload = {
				"social": true,
				"topic_id": String(topic.id),
				"partner_id": String(other.sim_id),
				"actor_id": String(actor.sim_id),
			}
	return best


func _process(delta: float) -> void:
	store.tick_cooldowns(delta)


func _on_time_advanced(game_hours: float, total: float) -> void:
	var changes := store.tick_decay(game_hours, total)
	for change in changes:
		EventBus.friendship_level_changed.emit(
			change.get("a", &""),
			change.get("b", &""),
			change.get("old_level", &""),
			change.get("new_level", &""),
			float(change.get("new_value", 0.0))
		)
	if not changes.is_empty():
		_refresh_friends_ui()


func _on_topic_chosen(npc: SimController, topic: TopicDef) -> void:
	if player == null or npc == null or topic == null:
		return
	request_conversation(player, npc, topic)


func _on_interaction_begun(sim_id: StringName, action_label: String) -> void:
	var actor := _find_sim(sim_id)
	if actor == null or actor.queue == null or actor.queue.current == null:
		return
	var action: QueuedAction = actor.queue.current
	if action.payload.is_empty() or not bool(action.payload.get("social", false)):
		return
	var topic_id := StringName(str(action.payload.get("topic_id", "")))
	var partner_id := StringName(str(action.payload.get("partner_id", "")))
	var partner := _find_sim(partner_id)
	var topic: TopicDef = DataRegistry.get_topic(topic_id)
	if topic == null or partner == null:
		return

	var result := resolver.resolve(topic, actor.traits, partner.traits)
	_pending[_pending_key(sim_id, partner_id)] = result
	_busy_partners[String(partner_id)] = true
	_busy_partners[String(sim_id)] = true
	if partner.brain != null:
		_partner_brain_was_enabled[String(partner_id)] = partner.brain.enabled
		partner.brain.enabled = false

	_face_each_other(actor.body, partner.body)
	if partner.body and partner.body.has_method("play_action_anim"):
		partner.body.play_action_anim(&"converse", actor.body)
	if actor.body and actor.body.has_method("play_action_anim"):
		actor.body.play_action_anim(&"converse", partner.body)

	_spawn_bubble(actor.body, "%s %s" % [str(result.get("icon", "")), str(result.get("opener", ""))], 1.6)
	var tree := get_tree()
	if tree:
		tree.create_timer(1.35).timeout.connect(func() -> void:
			if is_instance_valid(self) and is_instance_valid(partner) and partner.body:
				_spawn_bubble(
					partner.body,
					"%s %s" % [str(result.get("icon", "")), str(result.get("reply", ""))],
					1.7
				)
		, CONNECT_ONE_SHOT)

	EventBus.conversation_started.emit(sim_id, partner_id, topic_id)
	EventBus.status_message.emit(
		"%s ↔ %s: %s" % [actor.display_name, partner.display_name, action_label]
	)


func _on_action_finished(sim_id: StringName, _action_label: String) -> void:
	## Procura pending cujo actor é sim_id.
	var matched_key := ""
	for key in _pending.keys():
		if String(key).begins_with("%s|" % String(sim_id)):
			matched_key = String(key)
			break
	if matched_key.is_empty():
		## Também libera se era só parceiro.
		_busy_partners.erase(String(sim_id))
		return

	var result: Dictionary = _pending[matched_key]
	_pending.erase(matched_key)
	var parts: PackedStringArray = PackedStringArray(matched_key.split("|"))
	var partner_id := StringName(parts[1] if parts.size() > 1 else "")
	var actor := _find_sim(sim_id)
	var partner := _find_sim(partner_id)
	_busy_partners.erase(String(sim_id))
	_busy_partners.erase(String(partner_id))
	if partner and partner.brain != null:
		var was := bool(_partner_brain_was_enabled.get(String(partner_id), not partner.player_controlled))
		_partner_brain_was_enabled.erase(String(partner_id))
		partner.brain.enabled = was

	if partner and partner.body and partner.body.has_method("stop_action_anim"):
		partner.body.stop_action_anim()

	var delta_f := float(result.get("friendship_delta", 0.0))
	var change := store.add_friendship(sim_id, partner_id, delta_f, GameClock.total_game_hours)
	store.start_cooldown(sim_id, partner_id)
	store.mark_contact(sim_id, partner_id, GameClock.total_game_hours)

	var effects: Dictionary = result.get("need_effects", {})
	if actor and actor.needs:
		actor.needs.apply_effects(effects)
	if partner and partner.needs:
		## Parceiro também ganha social (um pouco menos).
		var partner_effects := {}
		for k in effects.keys():
			partner_effects[k] = float(effects[k]) * 0.85
		partner.needs.apply_effects(partner_effects)

	EventBus.friendship_changed.emit(
		sim_id, partner_id, float(change.get("old_value", 0.0)), float(change.get("new_value", 0.0))
	)
	if bool(change.get("changed_level", false)):
		EventBus.friendship_level_changed.emit(
			sim_id,
			partner_id,
			change.get("old_level", &""),
			change.get("new_level", &""),
			float(change.get("new_value", 0.0))
		)
		var level := store.get_level(sim_id, partner_id)
		EventBus.status_message.emit(
			"Amizade: %s agora é %s!" % [
				partner.display_name if partner else String(partner_id),
				str(level.get("display_name", "")),
			]
		)
		if friends_panel:
			friends_panel.flash_level_up(partner_id if partner else partner_id, str(level.get("display_name", "")))

	var outcome := String(result.get("outcome", "neutral"))
	var outcome_labels := {"good": "boa", "neutral": "neutra", "bad": "ruim"}
	var outcome_pt: String = str(outcome_labels.get(outcome, outcome))
	EventBus.conversation_finished.emit(
		sim_id, partner_id, StringName(str(result.get("topic_id", ""))), StringName(outcome)
	)
	EventBus.status_message.emit(
		"Conversa %s (%+0.1f amizade)." % [outcome_pt, delta_f]
	)
	_refresh_friends_ui()


func _face_each_other(a: Node3D, b: Node3D) -> void:
	if a == null or b == null:
		return
	var pos_a := a.global_position
	var pos_b := b.global_position
	var look_a := Vector3(pos_b.x, pos_a.y, pos_b.z)
	var look_b := Vector3(pos_a.x, pos_b.y, pos_a.z)
	if (look_a - pos_a).length_squared() > 0.01:
		a.look_at(look_a, Vector3.UP)
	if (look_b - pos_b).length_squared() > 0.01:
		b.look_at(look_b, Vector3.UP)


func _spawn_bubble(body: Node3D, text: String, lifetime: float) -> void:
	if body == null or not is_instance_valid(body):
		return
	var bubble := SpeechBubble.new()
	body.add_child(bubble)
	bubble.show_text(text, lifetime)


func _find_sim(sim_id: StringName) -> SimController:
	for s in sims:
		if s != null and is_instance_valid(s) and s.sim_id == sim_id:
			return s
	return null


func _pending_key(a: StringName, b: StringName) -> String:
	return "%s|%s" % [String(a), String(b)]


func _refresh_friends_ui() -> void:
	if friends_panel and player:
		friends_panel.refresh(player.sim_id, sims)


func _make_fallback_converse(topic: TopicDef) -> InteractionDef:
	var interaction := InteractionDef.new()
	interaction.id = &"converse"
	interaction.display_name = "Conversar: %s" % (topic.display_name if topic else "Papo")
	interaction.duration_seconds = topic.duration_seconds if topic else 3.0
	interaction.need_effects = {}
	interaction.object_tags = PackedStringArray(["sim"])
	return interaction
