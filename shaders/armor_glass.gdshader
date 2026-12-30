shader_type spatial;
// Thick bulletproof glass seen from close by: a little green, with fine
// scratches and smears that light up where the sun falls on them.
render_mode blend_mix, cull_disabled, shadows_disabled, depth_draw_never;

#include "res://shaders/cracks.gdshaderinc"

uniform sampler2D noise : filter_linear_mipmap, repeat_enable;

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
	vec2 at = UV;
	float smear = smoothstep(0.50, 0.85, texture(noise, at * vec2(1.3, 0.8) + 0.31).r);
	float scratch = smoothstep(0.80, 0.90, texture(noise, vec2(at.x * 0.8 + at.y * 2.4, at.y * 38.0 - at.x * 21.0)).r);
	vec2 off = abs(at - vec2(0.0, 0.589)) / vec2(0.150, 0.107);
	float rim = smoothstep(0.80, 1.05, max(off.x, off.y));
	float edge = pow(1.0 - abs(dot(NORMAL, VIEW)), 3.0);
	ALBEDO = mix(vec3(0.20, 0.28, 0.24), vec3(0.62, 0.66, 0.62), max(smear, scratch) * 0.7);
	ROUGHNESS = 0.12;
	SPECULAR = 0.5;
	ALPHA = clamp(0.035 + rim * 0.16 + smear * 0.035 + scratch * 0.05 + edge * 0.3, 0.0, 0.6);
	ALBEDO = mix(ALBEDO, vec3(0.74, 0.78, 0.78), shot.x);
	ROUGHNESS = mix(ROUGHNESS, 0.6, shot.x);
	ALPHA = max(ALPHA, shot.x * 0.9);
	EMISSION = vec3(0.16, 0.19, 0.21) * shot.x;      // cracks catch the light from both sides
}
