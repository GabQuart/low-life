shader_type spatial;
// Variante com ALPHA (cartão facial / overlays). Não usar em móveis opacos.
render_mode cull_back, unshaded, specular_disabled, shadows_disabled, blend_mix, depth_draw_always;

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
		base.rgb = mix(base.rgb, tex.rgb, tex.a);
		base.a *= tex.a;
	}
	if (base.a < 0.05) {
		discard;
	}

	vec3 n = normalize(NORMAL);
	vec3 l = normalize(light_dir);
	float ndotl = clamp(dot(n, l), 0.0, 1.0);
	float band = smoothstep(shadow_threshold - shadow_softness, shadow_threshold + shadow_softness, ndotl);
	float shade = mix(1.0 - shadow_amount, 1.0, band);
	vec3 lit = base.rgb * shade;
	lit = mix(lit * shadow_tint.rgb, lit, band);

	ALBEDO = lit;
	ALPHA = base.a;
}
