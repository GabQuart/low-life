class_name ArtMaterials
extends RefCounted
## Materiais toon/flat + contorno hull a partir da paleta e texturas geradas.

const TOON_SHADER_PATH := "res://assets/shaders/toon_flat.gdshader"
const TOON_ALPHA_SHADER_PATH := "res://assets/shaders/toon_flat_alpha.gdshader"
const OUTLINE_SHADER_PATH := "res://assets/shaders/outline_hull.gdshader"

static var _toon_shader: Shader
static var _toon_alpha_shader: Shader
static var _outline_shader: Shader


static func _shaders() -> void:
	if _toon_shader == null:
		_toon_shader = load(TOON_SHADER_PATH) as Shader
	if _toon_alpha_shader == null:
		_toon_alpha_shader = load(TOON_ALPHA_SHADER_PATH) as Shader
	if _outline_shader == null:
		_outline_shader = load(OUTLINE_SHADER_PATH) as Shader


static func solid(color: Color, with_outline: bool = true, outline_width: float = -1.0) -> ShaderMaterial:
	return textured(color, "", 1.0, with_outline, outline_width, true)


static func textured(
	color: Color,
	texture_kind: String = "",
	uv_scale: float = 1.0,
	with_outline: bool = true,
	outline_width: float = -1.0,
	opaque_surface: bool = true
) -> ShaderMaterial:
	_shaders()
	var mat := ShaderMaterial.new()
	mat.shader = _toon_shader if opaque_surface else _toon_alpha_shader
	mat.set_shader_parameter("albedo_color", color)
	mat.set_shader_parameter("use_texture", texture_kind != "")
	mat.set_shader_parameter("uv_scale", uv_scale)
	mat.set_shader_parameter("shadow_threshold", ArtPalette.float_value("toon", "shadow_threshold", 0.48))
	mat.set_shader_parameter("shadow_softness", ArtPalette.float_value("toon", "shadow_softness", 0.08))
	mat.set_shader_parameter("shadow_amount", ArtPalette.float_value("toon", "shadow_amount", 0.32))
	if texture_kind != "":
		mat.set_shader_parameter("albedo_texture", TextureBaker.get_texture(texture_kind))

	if with_outline:
		var width := outline_width
		if width < 0.0:
			width = ArtPalette.float_value("toon", "outline_width", 0.028)
		mat.next_pass = outline(width)

	return mat


static func face_card(closed_eyes: bool = false) -> ShaderMaterial:
	## Rosto nearest; contorno já vem pintado na textura (evita hull no retângulo do quad).
	var skin := ArtPalette.color("character", "skin", Color("F0C9A0"))
	var kind := "face_closed" if closed_eyes else "face_neutral"
	return textured(skin, kind, 1.0, false, -1.0, false)


static func outline(width: float = -1.0) -> ShaderMaterial:
	_shaders()
	var mat := ShaderMaterial.new()
	mat.shader = _outline_shader
	var w := width
	if w < 0.0:
		w = ArtPalette.float_value("toon", "outline_width", 0.028)
	mat.set_shader_parameter("outline_width", w)
	mat.set_shader_parameter(
		"outline_color",
		ArtPalette.color("character", "outline", Color("2A221C"))
	)
	mat.set_shader_parameter("noise_amp", 0.0035)
	return mat


static func highlight(color: Color = Color(1, 0.92, 0.45, 0.22)) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat
