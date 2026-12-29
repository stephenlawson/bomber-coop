shader_type spatial;
// Clear plastic domes seen from outside: you look straight through the middle,
// and the sky and sun reflect at full strength, more towards the edges.
render_mode cull_back, blend_premul_alpha, shadows_disabled, depth_draw_never;

uniform float tint : hint_range(0.0, 1.0) = 0.10;       // how dark it is, straight on
uniform float edge_tint : hint_range(0.0, 1.0) = 0.45;

void fragment() {
	float edge = pow(clamp(1.0 - abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.5);
	ROUGHNESS = 0.08;
	SPECULAR = 0.6;
	ALPHA = mix(tint, edge_tint, edge);
	ALBEDO = vec3(0.10, 0.12, 0.125) * ALPHA;
}
