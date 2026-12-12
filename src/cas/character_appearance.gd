class_name CharacterAppearance
extends RefCounted
## Estado de aparência do Sim (dados de runtime / save futuro).
## Suporta body completo (glTF) OU slots modulares de primitivas.

const BODY_PRIMITIVE := &"body_primitive"

var body_id: StringName = BODY_PRIMITIVE
var body_scale: float = 1.0
var body_tint: Color = Color(1, 1, 1, 1)
var hair_style_id: StringName = &"hair_short"
var hair_color: Color = Color("2B2B2B")
var eye_style_id: StringName = &"eyes_dots"
var eye_color: Color = Color("1A1A1A")
var skin_tone_id: StringName = &"skin_light"
var skin_color: Color = Color("F2D6B3")
var outfit_id: StringName = &"outfit_blue"
var top_color: Color = Color("3A7CA5")
var bottom_color: Color = Color("3A4A6B")


func uses_full_body() -> bool:
	return body_id != StringName() and body_id != BODY_PRIMITIVE


## Parâmetros estáveis para shaders/materiais futuros.
func to_art_params() -> Dictionary:
	return {
		"body_id": String(body_id),
		"body_scale": body_scale,
		"body_tint": body_tint,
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
			"body": "BodyRoot",
		},
		"art_note": "Atlas PBR dos glTF pode conflitar com toon/outline do PR de arte — integrar depois sem retocar materiais aqui.",
	}


func to_dictionary() -> Dictionary:
	return {
		"body_id": String(body_id),
		"body_scale": body_scale,
		"body_tint": body_tint.to_html(true),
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
	app.body_id = StringName(str(data.get("body_id", BODY_PRIMITIVE)))
	app.body_scale = float(data.get("body_scale", 1.0))
	app.body_tint = Color.html(str(data.get("body_tint", "#FFFFFFFF")))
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
	catalog: Dictionary,
	body_id: StringName = BODY_PRIMITIVE,
	body_scale: float = 1.0,
	body_tint: Color = Color(1, 1, 1, 1)
) -> CharacterAppearance:
	var app := CharacterAppearance.new()
	app.body_id = body_id
	app.body_scale = body_scale
	app.body_tint = body_tint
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

	var body: Dictionary = catalog.get("bodies", {}).get(body_id, {})
	if not body.is_empty() and is_equal_approx(body_scale, 1.0):
		app.body_scale = float(body.get("default_scale", 0.55))

	return app
