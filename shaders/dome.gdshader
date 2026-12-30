shader_type spatial;
// Clear domes and panes that are real shapes, not cut from the skin. The plane
// never moves, so the camera's place tells us which side we are looking from.
render_mode cull_disabled, blend_mix, shadows_disabled, depth_draw_never;

#include "res://shaders/cracks.gdshaderinc"

uniform float middle = -0.22;   // height of the center line
uniform float radius = 1.72;
uniform float nose = -15.3;

varying vec3 own_at;
varying vec3 own_way;

void vertex() {
	own_at = VERTEX;
	own_way = NORMAL;
}

void fragment() {
	vec2 shot = broken(own_at, normalize(own_way), max(length(fwidth(own_at)), 0.00001));
	vec3 eye = CAMERA_POSITION_WORLD;
	bool inside = length(vec2(eye.x, eye.y - middle)) < radius && eye.z > nose && eye.z < 15.0;
	// From outside, cracks in the far side look like glass lying inside.
	if (!inside && !FRONT_FACING) {
		shot = vec2(0.0);
	}
	if (shot.y > 0.5) {
		discard;
	}
	if (!FRONT_FACING && shot.x < 0.01) {      // from inside, one with a single skin shows only its cracks
		discard;
	}
	float edge = pow(clamp(1.0 - abs(dot(NORMAL, VIEW)), 0.0, 1.0), 3.0);
	ROUGHNESS = 0.06;
	SPECULAR = 0.6;
	ALBEDO = inside ? vec3(0.60, 0.68, 0.66) : vec3(0.05, 0.065, 0.07);
	ALPHA = inside ? mix(0.03, 0.14, edge) : mix(0.35, 0.80, edge);
	ALBEDO = mix(ALBEDO, vec3(0.74, 0.78, 0.78), shot.x);
	ROUGHNESS = mix(ROUGHNESS, 0.6, shot.x);
	ALPHA = FRONT_FACING ? max(ALPHA, shot.x * 0.9) : shot.x * 0.9;
	EMISSION = vec3(0.16, 0.19, 0.21) * shot.x;      // cracks catch the light from both sides
}
