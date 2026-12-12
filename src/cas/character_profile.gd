class_name CharacterProfile
extends RefCounted
## Resultado do creator: identidade + aparência + traços.

var sim_id: StringName = &"sim_01"
var display_name: String = "Sim"
var appearance: CharacterAppearance = CharacterAppearance.new()
var trait_ids: PackedStringArray = PackedStringArray()
var player_controlled: bool = true


func to_dictionary() -> Dictionary:
	return {
		"sim_id": String(sim_id),
		"display_name": display_name,
		"appearance": appearance.to_dictionary() if appearance else {},
		"trait_ids": Array(trait_ids),
		"player_controlled": player_controlled,
	}


static func from_dictionary(data: Dictionary) -> CharacterProfile:
	var profile := CharacterProfile.new()
	profile.sim_id = StringName(str(data.get("sim_id", "sim_01")))
	profile.display_name = str(data.get("display_name", "Sim"))
	profile.appearance = CharacterAppearance.from_dictionary(data.get("appearance", {}))
	var ids: Array = data.get("trait_ids", [])
	var packed := PackedStringArray()
	for tid in ids:
		packed.append(str(tid))
	profile.trait_ids = packed
	profile.player_controlled = bool(data.get("player_controlled", true))
	return profile


static func make_npc_roommate() -> CharacterProfile:
	## Preset do 2º personagem (autônomo) — dados, não lógica.
	var profile := CharacterProfile.new()
	profile.sim_id = &"sim_npc"
	profile.display_name = "Lila"
	profile.player_controlled = false
	profile.trait_ids = PackedStringArray(["criativo", "extrovertido"])
	profile.appearance = CharacterAppearance.from_dictionary({
		"hair_style_id": "hair_bob",
		"hair_color": "#6B3A2A",
		"eye_style_id": "eyes_big",
		"eye_color": "#142033",
		"skin_tone_id": "skin_medium",
		"skin_color": "#C9956B",
		"outfit_id": "outfit_coral",
		"top_color": "#D46A5A",
		"bottom_color": "#5A3E48",
	})
	return profile
