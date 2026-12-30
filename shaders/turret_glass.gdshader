shader_type spatial;
// Clear plastic domes seen from outside: you look straight through the middle,
// and the sky and sun reflect at full strength, more towards the edges.
render_mode cull_disabled, blend_premul_alpha, shadows_disabled, depth_draw_never;

#include "res://shaders/cracks.gdshaderinc"

uniform float tint : hint_range(0.0, 1.0) = 0.10;       // how dark it is, straight on
uniform float edge_tint : hint_range(0.0, 1.0) = 0.45;

varying vec3 own_at;
varying vec3 own_way;

void vertex() {
	own_at = VERTEX;
	own_way = NORMAL;
}

void fragment() {
	vec2 shot = broken(own_at, normalize(own_way), max(length(fwidth(own_at)), 0.00001));
	if (shot.y > 0.5) {
		discard;
	}
	if (!FRONT_FACING && shot.x < 0.01) {      // from inside there is nothing to see but the cracks
		discard;
	}
	float edge = pow(clamp(1.0 - abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.5);
	ROUGHNESS = 0.08;
	SPECULAR = 0.6;
	ALPHA = mix(tint, edge_tint, edge);
	ALBEDO = vec3(0.10, 0.12, 0.125) * ALPHA;
	ROUGHNESS = mix(ROUGHNESS, 0.6, shot.x);
	ALPHA = FRONT_FACING ? max(ALPHA, shot.x * 0.9) : shot.x * 0.9;
	ALBEDO = mix(ALBEDO, vec3(0.74, 0.78, 0.78) * 0.9, shot.x);
	EMISSION = vec3(0.16, 0.19, 0.21) * shot.x * 0.9;      // cracks catch the light from both sides
}
