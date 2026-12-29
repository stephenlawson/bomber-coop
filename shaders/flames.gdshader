shader_type spatial;
// Tongues of flame: upright cards that turn to face you. INSTANCE_CUSTOM: which way
// from the middle, how far out, seed, how tall this one is.
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://shaders/outside_only.gdshaderinc"

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform sampler2D depth : hint_depth_texture, repeat_disable, filter_nearest;
instance uniform float size = 0.5;     // 0 out, 1 a full blaze
instance uniform float tall = 1.2;     // meters, for a full blaze
varying flat vec4 look;
varying float heat;

void vertex() {
	look = INSTANCE_CUSTOM;
	float a = look.x * TAU;
	float out_ = look.y * 0.40 * size;
	float high = tall * pow(size, 0.8) * mix(0.70, 1.20, look.w) * (1.0 - 0.45 * look.y);
	high *= 0.90 + 0.14 * sin(TIME * (5.0 + look.z * 4.0) + look.z * 40.0);
	vec3 right = normalize(vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z));
	vec3 at = MODEL_MATRIX[3].xyz + vec3(cos(a) * out_, 0.0, sin(a) * out_);
	at += right * VERTEX.x * high * 0.80 + vec3(0.0, (VERTEX.y + 0.5) * high - 0.05 * size, 0.0);
	VERTEX = at;
	MODELVIEW_MATRIX = VIEW_MATRIX;
	heat = size;
}

void fragment() {
	if (!in_the_cabin((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz)) {
		discard;
	}
	float y = 1.0 - UV.y;
	float x = (UV.x - 0.5) * 2.0;
	float t = TIME * (0.42 + 0.16 * look.z);
	vec2 at = vec2(x * 0.055, y * 0.060) + look.z * vec2(3.7, 5.1);
	// The whole tongue sways, more towards the tip, and eddies eat into it.
	x += (texture(noise, vec2(look.z * 9.0, y * 0.05 - t * 0.17)).r - 0.5) * 1.9 * y;
	float eddy = texture(noise, at * 1.1 - vec2(0.0, t * 0.26)).r;
	float fine = texture(noise, at * 3.8 - vec2(look.z, t * 0.60)).r;
	float wide = 0.74 * pow(max(1.0 - y, 0.0), 0.80) * smoothstep(-0.03, 0.20, y);
	float body = (wide - abs(x)) * 1.9 + (eddy - 0.5) * 2.4 * (0.15 + y) + (fine - 0.5) * 1.5 * (0.3 + y);
	float f = smoothstep(0.0, 0.95, body) * smoothstep(0.0, 0.30, 1.0 - y) * smoothstep(1.0, 0.70, abs((UV.x - 0.5) * 2.0));
	// Do not end in a hard line where a card meets the wall or the floor.
	vec4 there = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth, SCREEN_UV).r, 1.0);
	f *= clamp((VERTEX.z - there.z / there.w) / 0.10, 0.0, 1.0) * smoothstep(0.10, 0.45, -VERTEX.z);
	// White hot low down in the middle, red at the edges and the tips.
	float hot = f * (1.05 - 0.70 * y) + (eddy - 0.5) * 0.35;
	vec3 color = mix(vec3(0.50, 0.035, 0.003), vec3(1.75, 0.40, 0.030), smoothstep(0.05, 0.50, hot));
	color = mix(color, vec3(3.4, 1.60, 0.36), smoothstep(0.52, 0.95, hot));
	ALBEDO = color * f * 0.66;
	ALPHA = f * 0.46;
	PREMUL_ALPHA_FACTOR = 1.0;
}
