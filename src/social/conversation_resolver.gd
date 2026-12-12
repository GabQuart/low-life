class_name ConversationResolver
extends RefCounted
## Resolve resultado de conversa: afinidade por traços + aleatoriedade (boa/neutra/ruim).

const OUTCOME_GOOD := &"good"
const OUTCOME_NEUTRAL := &"neutral"
const OUTCOME_BAD := &"bad"

## Multiplicadores de amizade por resultado.
const FRIENDSHIP_MULT := {
	"good": 1.35,
	"neutral": 0.55,
	"bad": -0.65,
}

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func setup(seed_value: int = 0) -> void:
	if seed_value != 0:
		_rng.seed = seed_value
	else:
		_rng.randomize()


func affinity_for_listener(topic: TopicDef, listener_traits: TraitSet) -> float:
	if topic == null:
		return 0.0
	if listener_traits == null or listener_traits.traits.is_empty():
		return 0.0
	var total := 0.0
	var hits := 0
	for trait_def in listener_traits.traits:
		var key := String(trait_def.id)
		if topic.trait_affinity.has(key):
			total += float(topic.trait_affinity[key])
			hits += 1
	if hits == 0:
		return 0.0
	return clampf(total / float(hits), -1.0, 1.0)


func roll_outcome(affinity: float, rng: RandomNumberGenerator = null) -> StringName:
	var r := rng if rng != null else _rng
	## Affinity desloca as faixas: positivo favorece good; negativo favorece bad.
	var good_chance := clampf(0.33 + affinity * 0.35, 0.08, 0.72)
	var bad_chance := clampf(0.22 - affinity * 0.30, 0.05, 0.55)
	var neutral_chance := maxf(0.05, 1.0 - good_chance - bad_chance)
	var total := good_chance + bad_chance + neutral_chance
	good_chance /= total
	bad_chance /= total
	neutral_chance /= total
	var roll := r.randf()
	if roll < bad_chance:
		return OUTCOME_BAD
	if roll < bad_chance + neutral_chance:
		return OUTCOME_NEUTRAL
	return OUTCOME_GOOD


func friendship_delta(topic: TopicDef, outcome: StringName) -> float:
	if topic == null:
		return 0.0
	var mult := float(FRIENDSHIP_MULT.get(String(outcome), 0.55))
	return topic.base_friendship * mult


func need_effects_for(topic: TopicDef, outcome: StringName) -> Dictionary:
	if topic == null:
		return {}
	var effects: Dictionary = topic.need_effects.duplicate(true)
	match outcome:
		OUTCOME_GOOD:
			_scale_need(effects, "social", 1.15)
			_scale_need(effects, "fun", 1.1)
		OUTCOME_NEUTRAL:
			pass
		OUTCOME_BAD:
			_scale_need(effects, "social", 0.35)
			_scale_need(effects, "fun", 0.25)
			## Conversa ruim ainda dá um pouco de social, mas pode cansar.
			if effects.has("energy"):
				effects["energy"] = float(effects["energy"]) - 2.0
			else:
				effects["energy"] = -2.0
	return effects


func resolve(
	topic: TopicDef,
	speaker_traits: TraitSet,
	listener_traits: TraitSet,
	rng: RandomNumberGenerator = null
) -> Dictionary:
	var r := rng if rng != null else _rng
	var affinity := affinity_for_listener(topic, listener_traits)
	## Speaker extrovertido/criativo melhora levemente a chance.
	if speaker_traits != null:
		if speaker_traits.has_trait(&"extrovertido"):
			affinity += 0.08
		if speaker_traits.has_trait(&"criativo") and topic != null and String(topic.id) in ["jokes", "hobbies", "dreams"]:
			affinity += 0.1
		if speaker_traits.has_trait(&"rabugento") and topic != null and String(topic.id) in ["flirt", "gossip"]:
			affinity -= 0.12
	affinity = clampf(affinity, -1.0, 1.0)
	var outcome := roll_outcome(affinity, r)
	var opener := topic.pick_line("opener", r) if topic else "…"
	var reply := topic.pick_line(String(outcome), r) if topic else "…"
	return {
		"outcome": outcome,
		"affinity": affinity,
		"friendship_delta": friendship_delta(topic, outcome),
		"need_effects": need_effects_for(topic, outcome),
		"opener": opener,
		"reply": reply,
		"topic_id": topic.id if topic else &"",
		"topic_name": topic.display_name if topic else "",
		"icon": topic.icon if topic else "",
	}


func pick_topic_for_ai(
	topics: Array,
	speaker_traits: TraitSet,
	listener_traits: TraitSet,
	rng: RandomNumberGenerator = null
) -> TopicDef:
	var r := rng if rng != null else _rng
	if topics.is_empty():
		return null
	var best: TopicDef = null
	var best_score := -INF
	for item in topics:
		var topic := item as TopicDef
		if topic == null:
			continue
		var aff := affinity_for_listener(topic, listener_traits)
		var score := 1.0 + aff
		if speaker_traits != null:
			score *= speaker_traits.combined_weight_for_need(&"social")
		score *= 1.0 + r.randf_range(-0.15, 0.15)
		if score > best_score:
			best_score = score
			best = topic
	return best


func _scale_need(effects: Dictionary, need_id: String, factor: float) -> void:
	if effects.has(need_id):
		effects[need_id] = float(effects[need_id]) * factor
