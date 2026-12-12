shader_type spatial;
// Shader OPACO: não escreve ALPHA (senão Godot manda pro pass transparente
// e props como a geladeira viram bloco azulado/vidro).
render_mode cull_back, unshaded, specular_disabled, shadows_disabled, depth_draw_opaque;

uniform vec4 albedo_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform sampler2D albedo_texture : source_color, filter_nearest, repeat_enable;
uniform bool use_texture = false;
uniform float uv_scale = 1.0;
uniform float shadow_threshold = 0.48;
uniform float shadow_softness = 0.08;
uniform float shadow_amount = 0.32;
uniform vec4 shadow_tint : source_color = vec4(0.90, 0.90, 0.92, 1.0);
uniform vec3 light_dir = vec3(0.35, 0.85, 0.25);

void fragment() {
	vec4 base = albedo_color;
	if (use_texture) {
		vec4 tex = texture(albedo_texture, UV * uv_scale);
		// Ignora canal alpha da textura em superfície opaca.
		base.rgb = mix(base.rgb, tex.rgb, 1.0);
	}

	vec3 n = normalize(NORMAL);
	vec3 l = normalize(light_dir);
	float ndotl = clamp(dot(n, l), 0.0, 1.0);
	float band = smoothstep(shadow_threshold - shadow_softness, shadow_threshold + shadow_softness, ndotl);
	float shade = mix(1.0 - shadow_amount, 1.0, band);
	vec3 lit = base.rgb * shade;
	lit = mix(lit * shadow_tint.rgb, lit, band);

	ALBEDO = lit;
}
