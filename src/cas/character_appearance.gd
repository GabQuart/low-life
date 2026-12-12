class_name CharacterAppearance
extends RefCounted
## Estado de aparência do Sim (dados de runtime / save futuro).
## Slots pensados para a arte consumir depois (mesh swap / materials).

var hair_style_id: StringName = &"hair_short"
var hair_color: Color = Color("2B2B2B")
var eye_style_id: StringName = &"eyes_dots"
var eye_color: Color = Color("1A1A1A")
var skin_tone_id: StringName = &"skin_light"
var skin_color: Color = Color("F2D6B3")
var outfit_id: StringName = &"outfit_blue"
var top_color: Color = Color("3A7CA5")
var bottom_color: Color = Color("3A4A6B")


## Parâmetros estáveis para shaders/materiais futuros.
func to_art_params() -> Dictionary:
	return {
		"hair_style_id": String(hair_style_id),
		"hair_color": hair_color,
		"eye_style_id": String(eye_style_id),
		"eye_color": eye_color,
		"skin_tone_id": String(skin_tone_id),
		"skin_color": skin_color,
		"outfit_id": String(outfit_id),
		"top_color": top_color,
		"bottom_color": bottom_color,
		"slots": {
			"hair": "SlotHair",
			"eyes": ["SlotEyeL", "SlotEyeR"],
			"skin": "SlotSkin",
			"top": "SlotTop",
			"bottom": "SlotBottom",
		},
	}


func to_dictionary() -> Dictionary:
	return {
		"hair_style_id": String(hair_style_id),
		"hair_color": hair_color.to_html(false),
		"eye_style_id": String(eye_style_id),
		"eye_color": eye_color.to_html(false),
		"skin_tone_id": String(skin_tone_id),
		"skin_color": skin_color.to_html(false),
		"outfit_id": String(outfit_id),
		"top_color": top_color.to_html(false),
		"bottom_color": bottom_color.to_html(false),
	}


static func from_dictionary(data: Dictionary) -> CharacterAppearance:
	var app := CharacterAppearance.new()
	app.hair_style_id = StringName(str(data.get("hair_style_id", "hair_short")))
	app.hair_color = Color.html(str(data.get("hair_color", "#2B2B2B")))
	app.eye_style_id = StringName(str(data.get("eye_style_id", "eyes_dots")))
	app.eye_color = Color.html(str(data.get("eye_color", "#1A1A1A")))
	app.skin_tone_id = StringName(str(data.get("skin_tone_id", "skin_light")))
	app.skin_color = Color.html(str(data.get("skin_color", "#F2D6B3")))
	app.outfit_id = StringName(str(data.get("outfit_id", "outfit_blue")))
	app.top_color = Color.html(str(data.get("top_color", "#3A7CA5")))
	app.bottom_color = Color.html(str(data.get("bottom_color", "#3A4A6B")))
	return app


static func from_catalog_selection(
	hair_id: StringName,
	eye_id: StringName,
	skin_id: StringName,
	outfit_id: StringName,
	hair_color: Color,
	catalog: Dictionary
) -> CharacterAppearance:
	var app := CharacterAppearance.new()
	app.hair_style_id = hair_id
	app.eye_style_id = eye_id
	app.skin_tone_id = skin_id
	app.outfit_id = outfit_id
	app.hair_color = hair_color

	var eyes: Dictionary = catalog.get("eye_styles", {}).get(eye_id, {})
	if not eyes.is_empty():
		app.eye_color = Color.html(str(eyes.get("default_color", "#1A1A1A")))

	var skin: Dictionary = catalog.get("skin_tones", {}).get(skin_id, {})
	if not skin.is_empty():
		app.skin_color = Color.html(str(skin.get("color", "#F2D6B3")))

	var outfit: Dictionary = catalog.get("outfits", {}).get(outfit_id, {})
	if not outfit.is_empty():
		app.top_color = Color.html(str(outfit.get("top_color", "#3A7CA5")))
		app.bottom_color = Color.html(str(outfit.get("bottom_color", "#3A4A6B")))

	return app
