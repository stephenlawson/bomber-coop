shader_type spatial;
// The clear blisters at the B-29's side windows. Nearly nothing from inside, with
// a sheen where the glass curves away. From outside they mirror the sky.
render_mode cull_disabled, blend_mix, shadows_disabled, depth_draw_never;

#include "res://shaders/cracks.gdshaderinc"

uniform float middle = -0.22;   // height of the center line
uniform float radius = 1.38;

varying vec3 own_at;
varying vec3 own_way;

void vertex() {
	own_at = VERTEX;
	own_way = NORMAL;
}

void fragment() {
	vec2 shot = broken(own_at, normalize(own_way), max(length(fwidth(own_at)), 0.00001));
	vec3 eye = CAMERA_POSITION_WORLD;
	bool inside = length(vec2(eye.x, eye.y - middle)) < radius;
	// From outside, cracks in the far side of the bubble look like glass lying inside.
	if (!inside && !FRONT_FACING) {
		shot = vec2(0.0);
	}
	if (shot.y > 0.5) {
		discard;
	}
	float edge = pow(clamp(1.0 - abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.5);
	ROUGHNESS = 0.05;
	SPECULAR = inside ? 0.5 : 0.8;
	// UV.y is 1 at the frame, where the edge of the plastic shows.
	float rim = smoothstep(0.93, 1.0, UV.y);
	ALBEDO = inside ? mix(vec3(0.60, 0.68, 0.66), vec3(0.20, 0.25, 0.23), rim) : vec3(0.05, 0.065, 0.07);
	ALPHA = inside ? mix(0.015, 0.22, edge) + rim * 0.25 : mix(0.24, 0.85, pow(edge, 0.6));
	ALBEDO = mix(ALBEDO, vec3(0.74, 0.78, 0.78), shot.x);
	ROUGHNESS = mix(ROUGHNESS, 0.6, shot.x);
	ALPHA = max(ALPHA, shot.x * 0.9);
	EMISSION = vec3(0.16, 0.19, 0.21) * shot.x;      // cracks catch the light from both sides
}
