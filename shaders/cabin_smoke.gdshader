shader_type spatial;
// Puffs inside the cabin: smoke, spray and glowing specks. The opposite of
// smoke.gdshader, which stays outside. INSTANCE_CUSTOM: age 0 to 1, kind, seed,
// how much firelight falls on it.
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#include "res://shaders/outside_only.gdshaderinc"

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform sampler2D depth : hint_depth_texture, repeat_disable, filter_nearest;
varying flat vec4 look;

void vertex() {
	look = INSTANCE_CUSTOM;
	float spin = look.z * 6.283 + look.x * (look.z - 0.5) * 1.6;
	VERTEX.xy = mat2(vec2(cos(spin), sin(spin)), vec2(-sin(spin), cos(spin))) * VERTEX.xy;
	float size = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * size, INV_VIEW_MATRIX[1] * size, INV_VIEW_MATRIX[2] * size, MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	if (r > 1.0 || !in_the_cabin((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz)) {
		discard;
	}
	float t = look.x;
	int kind = int(look.y + 0.5);
	if (kind == 2) {
		ALBEDO = vec3(4.5, 1.7, 0.35) * pow(1.0 - r, 2.0) * (1.0 - t);
		ALPHA = 0.0;
		PREMUL_ALPHA_FACTOR = 1.0;
	} else {
		float grain = texture(noise, UV * 0.30 + look.z * 7.0 + t * 0.05).r;
		float soft = (1.0 - smoothstep(0.05, 1.0, r + (grain - 0.5) * 1.5)) * smoothstep(1.0, 0.8, r);
		vec4 there = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth, SCREEN_UV).r, 1.0);
		soft *= clamp((VERTEX.z - there.z / there.w) / 0.22, 0.0, 1.0) * (kind == 1 ? smoothstep(0.10, 0.35, -VERTEX.z) : smoothstep(0.12, 0.65, -VERTEX.z));
		float lit = 0.80 + (grain - 0.5) * 0.9 - p.y * 0.10;
		if (kind == 0) {
			ALBEDO = mix(vec3(0.040, 0.038, 0.034), vec3(0.20, 0.065, 0.018), look.w * look.w) * lit;
			ALPHA = soft * 0.50 * smoothstep(0.0, 0.12, t) * smoothstep(1.0, 0.55, t);
		} else {
			ALBEDO = mix(vec3(0.42, 0.45, 0.46), vec3(0.95, 0.62, 0.36), look.w) * lit;
			ALPHA = soft * (kind == 1 ? 0.34 + 0.30 * smoothstep(0.12, 0.0, t) : 0.20) * (kind == 1 ? 1.0 : smoothstep(0.0, 0.05, t)) * pow(max(1.0 - t, 0.0), 1.2);
		}
		PREMUL_ALPHA_FACTOR = ALPHA;
	}
}
