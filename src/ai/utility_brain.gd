class_name UtilityBrain
extends RefCounted
## Utility AI leve: escolhe ação por necessidades × traços × disponibilidade.
## Fila do jogador (quando existir) sempre manda — este cérebro só age se idle.
## Espontaneidade estilo Tomodachi: whim ocasional por traço.

## Intervalo mínimo entre decisões (segundos reais).
const DEFAULT_DECISION_INTERVAL := 2.2
## Chance base de whim (multiplicada pela espontaneidade média dos traços).
const BASE_WHIM_CHANCE := 0.12
## Ruído aleatório no score (0..1 vira ±noise).
const SCORE_NOISE := 0.18

var sim_id: StringName = &"sim"
var decision_interval: float = DEFAULT_DECISION_INTERVAL
var enabled: bool = true
var _cooldown: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func setup(p_sim_id: StringName, seed_value: int = 0) -> void:
	sim_id = p_sim_id
	if seed_value != 0:
		_rng.seed = seed_value
	else:
		_rng.randomize()
	_cooldown = decision_interval * 0.5


func tick(
	delta: float,
	needs: NeedSystem,
	traits: TraitSet,
	queue: ActionQueue,
	interactables: Array
) -> ActionCandidate:
	if not enabled or needs == null or queue == null:
		return null
	## Player queue / ação em andamento sobrescreve o autônomo.
	if queue.is_busy() or queue.size() > 0:
		_cooldown = decision_interval
		return null

	_cooldown -= delta
	if _cooldown > 0.0:
		return null
	_cooldown = decision_interval

	var candidates := evaluate_candidates(needs, traits, interactables)
	if candidates.is_empty():
		return null

	var spontaneity := 1.0
	if traits != null:
		spontaneity = traits.average_spontaneity()
	var whim_chance := clampf(BASE_WHIM_CHANCE * spontaneity, 0.0, 0.55)
	if _rng.randf() < whim_chance:
		var whim := _pick_whim(candidates, traits)
		if whim != null:
			whim.is_whim = true
			whim.reason = "whim:%s" % whim.reason
			return whim

	candidates.sort_custom(func(a: ActionCandidate, b: ActionCandidate) -> bool: return a.score > b.score)
	return candidates[0]


func evaluate_candidates(needs: NeedSystem, traits: TraitSet, interactables: Array) -> Array[ActionCandidate]:
	var out: Array[ActionCandidate] = []
	for node in interactables:
		if node == null or not is_instance_valid(node):
			continue
		if not node.has_method("get_available_interactions"):
			continue
		var interactions: Array = node.get_available_interactions()
		for interaction in interactions:
			if interaction == null:
				continue
			var score := score_action(interaction, needs, traits, node)
			if score <= 0.05:
				continue
			var noise := 1.0 + _rng.randf_range(-SCORE_NOISE, SCORE_NOISE)
			var final_score := score * noise
			var primary_need := _primary_restored_need(interaction)
			var reason := "%s→%s" % [String(interaction.id), String(primary_need)]
			out.append(ActionCandidate.new(interaction, node as Node3D, final_score, reason, false))
	return out


func score_action(
	interaction: InteractionDef,
	needs: NeedSystem,
	traits: TraitSet,
	_target: Node = null
) -> float:
	if interaction == null or needs == null:
		return 0.0
	if interaction.need_effects.is_empty():
		return 0.05

	var total := 0.0
	var weight_sum := 0.0
	for need_key in interaction.need_effects.keys():
		var need_id := StringName(str(need_key))
		var effect := float(interaction.need_effects[need_key])
		if effect <= 0.0:
			continue
		var urgency := _need_urgency(needs, need_id)
		var trait_w := 1.0
		if traits != null:
			trait_w = traits.combined_weight_for_need(need_id)
		## Benefício relativo à magnitude do efeito (capado).
		var benefit := clampf(effect / 50.0, 0.15, 1.4)
		total += urgency * trait_w * benefit
		weight_sum += 1.0

	if weight_sum <= 0.0:
		return 0.05
	return total / weight_sum


func _need_urgency(needs: NeedSystem, need_id: StringName) -> float:
	var normalized := needs.get_normalized(need_id)
	var urgency := 1.0 - normalized
	if needs.is_critical(need_id):
		urgency = maxf(urgency, 0.95) * 1.8
	elif needs.is_low(need_id):
		urgency = maxf(urgency, 0.65) * 1.35
	return clampf(urgency, 0.05, 2.0)


func _primary_restored_need(interaction: InteractionDef) -> StringName:
	var best_id: StringName = &""
	var best_effect := -INF
	for key in interaction.need_effects.keys():
		var effect := float(interaction.need_effects[key])
		if effect > best_effect:
			best_effect = effect
			best_id = StringName(str(key))
	return best_id


func _pick_whim(candidates: Array[ActionCandidate], traits: TraitSet) -> ActionCandidate:
	if candidates.is_empty():
		return null
	var bias_tags := PackedStringArray()
	if traits != null:
		bias_tags = traits.whim_bias_tags()

	var biased: Array[ActionCandidate] = []
	for c in candidates:
		var tags := _object_tags_of(c.target)
		for tag in bias_tags:
			if tags.has(tag):
				biased.append(c)
				break
	var pool: Array[ActionCandidate] = biased if not biased.is_empty() else candidates
	return pool[_rng.randi_range(0, pool.size() - 1)]


func _object_tags_of(target: Node) -> PackedStringArray:
	if target == null:
		return PackedStringArray()
	if "object_tags" in target:
		return target.object_tags as PackedStringArray
	return PackedStringArray()
