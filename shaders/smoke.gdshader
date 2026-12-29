shader_type spatial;
// Soft puffs that always face you. INSTANCE_CUSTOM: age 0 to 1, kind, seed.
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#include "res://shaders/outside_only.gdshaderinc"

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
varying flat vec3 look;

void vertex() {
	look = INSTANCE_CUSTOM.xyz;
	float spin = look.z * 6.283 + look.x * (look.z - 0.5) * 1.5;
	VERTEX.xy = mat2(vec2(cos(spin), sin(spin)), vec2(-sin(spin), cos(spin))) * VERTEX.xy;
	float size = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * size, INV_VIEW_MATRIX[1] * size, INV_VIEW_MATRIX[2] * size, MODEL_MATRIX[3]);
}

void fragment() {
	if (in_the_cabin((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz)) {
		discard;
	}
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float t = look.x;
	int kind = int(look.y + 0.5);
	float grain = texture(noise, UV * 0.22 + look.z * 7.0).r;
	float soft = 1.0 - smoothstep(0.15, 1.0, r + (grain - 0.5) * 0.9);
	if (kind <= 1) {
		// Lit from the upper side, so it reads as a volume.
		float lit = 0.75 + 0.45 * (grain - 0.5) * 2.0 - p.y * 0.12;
		ALBEDO = (kind == 0 ? vec3(0.52, 0.54, 0.57) : vec3(0.045, 0.042, 0.040)) * lit;
		ALPHA = soft * (kind == 0 ? 0.34 : 0.72) * smoothstep(0.0, 0.04, t) * pow(max(0.0, 1.0 - t), 1.3);
		PREMUL_ALPHA_FACTOR = ALPHA;
	} else if (kind == 2) {
		float heat = soft * (1.0 - t);
		ALBEDO = mix(vec3(0.9, 0.11, 0.01), vec3(4.2, 1.7, 0.28), heat) * heat * 1.5;
		ALPHA = heat * 0.25;
		PREMUL_ALPHA_FACTOR = 1.0;
	} else if (kind == 3) {
		ALBEDO = vec3(4.0, 2.9, 1.5) * pow(max(0.0, 1.0 - r), 2.5) * (1.0 - t);
		ALPHA = 0.0;
		PREMUL_ALPHA_FACTOR = 1.0;
	} else {
		// Uneven tongues of flame, different every shot.
		float a = atan(p.y, p.x);
		float rays = 0.45 + 0.25 * sin(a * 3.0 + look.z * 40.0) + 0.2 * sin(a * 7.0 + look.z * 90.0) + (grain - 0.5) * 0.8;
		ALBEDO = vec3(4.5, 2.6, 0.9) * pow(max(0.0, 1.0 - r / (0.35 + 0.55 * max(rays, 0.0))), 1.7);
		ALPHA = 0.0;
		PREMUL_ALPHA_FACTOR = 1.0;
	}
}
