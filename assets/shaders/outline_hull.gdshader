shader_type spatial;
render_mode cull_front, unshaded, shadows_disabled, depth_draw_opaque;

uniform vec4 outline_color : source_color = vec4(0.16, 0.12, 0.10, 1.0);
uniform float outline_width = 0.02;
uniform float noise_amp = 0.0025;

void vertex() {
	// Contorno fino com leve irregularidade (hand-drawn / ref 2).
	float wobble = sin(VERTEX.x * 17.0 + VERTEX.y * 13.0 + VERTEX.z * 11.0) * noise_amp;
	// Extrusão em espaço de modelo; escala com o tamanho aproximado do vértice.
	VERTEX += NORMAL * (outline_width + wobble);
}

void fragment() {
	ALBEDO = outline_color.rgb;
}
