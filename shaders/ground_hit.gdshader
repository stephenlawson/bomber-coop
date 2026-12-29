shader_type spatial;
// Where a bullet meets the ground: a spurt of earth or water, a flash, sparks and
// the mark it leaves. INSTANCE_CUSTOM: age 0 to 1, kind, seed, how wide against its
// height. COLOR: what it throws up. The instance stands on the ground, Y up.
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#include "res://shaders/outside_only.gdshaderinc"

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
varying flat vec4 look;
varying flat vec3 tint;

void vertex() {
	look = INSTANCE_CUSTOM;
	tint = COLOR.rgb;
	vec3 up = MODEL_MATRIX[1].xyz;
	float size = length(up);
	vec3 at = MODEL_MATRIX[3].xyz;
	vec3 eye = CAMERA_POSITION_WORLD - at;
	// Never smaller than a pixel or two, or far ones would flicker.
	int kind = int(look.y + 0.5);
	size = max(size, length(eye) * (kind <= 1 ? 0.017 : 0.0024));
	up = normalize(up);
	vec3 side = normalize(cross(up, eye));
	vec3 place = at;
	if (kind == 4 || kind == 5) {
		// Flat on the ground, a little above it, more so from far away.
		vec3 ahead = cross(side, up);
		float open = kind == 5 ? mix(0.3, 1.0, sqrt(look.x)) : 1.0;
		place += (side * VERTEX.x + ahead * VERTEX.y) * size * open + up * (0.015 + length(eye) * 0.0012);
	} else if (kind == 2 || kind == 3) {
		vec3 top = normalize(cross(eye, side));
		place += (side * VERTEX.x + top * VERTEX.y) * size + up * size * 0.15;
	} else {
		// Up fast, then it hangs, and water falls back.
		float t = look.x;
		float high = 1.0 - pow(1.0 - min(t * (kind == 1 ? 2.6 : 3.4), 1.0), 3.0);
		if (kind == 1) {
			high *= 1.0 - smoothstep(0.38, 1.0, t) * 0.85;
		}
		// Wider from far away, or they would be hairlines.
		float wide = look.w * mix(0.35, 1.0, sqrt(t)) * mix(1.0, 1.7, smoothstep(100.0, 450.0, length(eye)));
		// Seen from right above a column would be no more than a line, so it leans a little.
		vec3 look_down = normalize(eye);
		vec3 top = normalize(up + cross(look_down, side) * 1.2 * smoothstep(0.3, 0.9, dot(look_down, up)));
		place += side * VERTEX.x * size * wide + top * (VERTEX.y + 0.5) * size * high;
	}
	VERTEX = (inverse(MODEL_MATRIX) * vec4(place, 1.0)).xyz;
}

void fragment() {
	if (in_the_cabin((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz)) {
		discard;
	}
	vec2 p = (UV - 0.5) * 2.0;
	float t = look.x;
	int kind = int(look.y + 0.5);
	float r = length(p);
	float coarse = texture(noise, UV * vec2(0.20, 0.13) + look.z * 7.0 + vec2(0.0, t * 0.05)).r;
	float fine = texture(noise, UV * vec2(0.75, 0.40) + look.z * 13.0).r;
	PREMUL_ALPHA_FACTOR = 1.0;
	if (kind <= 1) {
		// Narrow at the foot and ragged at the top.
		float h = clamp(1.0 - UV.y, 0.0, 1.0);
		float spread = kind == 1 ? mix(0.34, 0.60, h) : mix(0.30, 0.95, pow(h, 0.7));
		float body = 1.0 - smoothstep(0.25, 1.0, abs(p.x) / spread + (coarse - 0.5) * 1.1);
		float top = 1.0 - smoothstep(0.45, 1.0, h + (coarse - 0.5) * 0.8 + (fine - 0.5) * 0.5);
		float wear = smoothstep(t * 0.95 - 0.25, t * 0.95 + 0.25, coarse * 0.55 + fine * 0.45 + 0.12);
		float a = body * top * wear * (1.0 - smoothstep(0.55, 1.0, t));
		a *= kind == 1 ? 0.88 : mix(1.0, 0.65, t);
		// Bright towards the sun, dark on the other side and at the foot.
		float lit = 0.70 + 0.55 * (fine - 0.5) + 0.40 * h - 0.28 * clamp(p.x / spread, -1.0, 1.0);
		ALBEDO = tint * lit * a;
		ALPHA = a;
	} else if (kind == 2) {
		// The bullet itself bursts: a white flash with ragged rays.
		float a = atan(p.y, p.x);
		float rays = 0.45 + 0.30 * sin(a * 4.0 + look.z * 40.0) + 0.25 * sin(a * 9.0 + look.z * 90.0);
		ALBEDO = vec3(4.6, 3.1, 1.4) * pow(max(0.0, 1.0 - r / (0.30 + 0.70 * max(rays, 0.0))), 1.6) * (1.0 - t);
		ALPHA = 0.0;
	} else if (kind == 3) {
		ALBEDO = vec3(4.2, 2.5, 1.0) * pow(max(0.0, 1.0 - r), 2.2) * (1.0 - t);
		ALPHA = 0.0;
	} else if (kind == 4) {
		float edge = r + (coarse - 0.5) * 0.7;
		float a = (1.0 - smoothstep(0.15, 0.95, edge)) * (1.0 - smoothstep(0.75, 1.0, t)) * 0.8;
		ALBEDO = tint * a;
		ALPHA = a;
	} else {
		float ring = smoothstep(0.35, 0.80, r) * (1.0 - smoothstep(0.80, 1.0, r)) + 0.5 * (1.0 - smoothstep(0.1, 0.5, r));
		float a = ring * smoothstep(0.25, 0.7, fine + 0.25) * pow(max(0.0, 1.0 - t), 1.3) * 0.75;
		ALBEDO = tint * a;
		ALPHA = a;
	}
}
