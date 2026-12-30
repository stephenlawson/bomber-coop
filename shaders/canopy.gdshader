shader_type spatial;
// A fighter's clear hood: hardly there when you look straight through it, and full
// of sky and sun at its edges.
render_mode cull_disabled, depth_draw_never, specular_schlick_ggx;

void fragment() {
	float edge = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.5);
	ALBEDO = vec3(0.16, 0.20, 0.21);
	METALLIC = 0.0;
	SPECULAR = 0.9;
	ROUGHNESS = 0.04;
	ALPHA = mix(0.20, 0.82, edge);
}
