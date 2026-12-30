shader_type spatial;
// A shell bursting: a flash, a black ball with a few arms, then a smudge that
// drifts off. Also the flash and dust of a gun. INSTANCE_CUSTOM: order, two
// random numbers, kind (0 ball, 1 arm, 2 flash).
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#include "res://shaders/outside_only.gdshaderinc"

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform vec3 haze : source_color = vec3(0.60, 0.68, 0.76);
instance uniform float age = 0.0;
instance uniform float seed = 0.0;
instance uniform float wide = 9.0;
instance uniform float muzzle = 0.0;

varying flat vec4 look;            // alpha, seed, kind, distance
varying flat vec3 tint;

void vertex() {
	vec4 c = INSTANCE_CUSTOM;
	int kind = int(c.w + 0.5);
	float lasts = mix(17.0, 5.0, muzzle);
	float t = clamp(age / lasts, 0.0, 1.0);
	float a = fract(c.y + seed) * TAU;
	float up = fract(c.z + seed * 3.7) * 2.0 - 1.0;
	vec3 way = vec3(cos(a) * sqrt(1.0 - up * up), up, sin(a) * sqrt(1.0 - up * up));
	float out_ = 1.0 - exp(-age * 8.0);
	vec3 at = way * wide * 0.62 * pow(c.x, 0.4) * (out_ + 0.045 * age);
	float size = wide * (0.55 + 0.55 * out_ + 0.075 * age) * mix(0.8, 1.15, fract(c.z * 7.0));
	float alpha = 0.80 * smoothstep(0.02, 0.10, age) * pow(1.0 - t, 1.5);
	tint = mix(vec3(0.020, 0.019, 0.020), vec3(0.115, 0.115, 0.120), smoothstep(0.0, 0.7, t));
	if (kind == 1) {               // arms thrown out by the bigger pieces
		float arm = floor(c.x * 5.0);
		float along = fract(c.x * 5.0);
		a = fract(arm * 0.618 + seed) * TAU;
		up = fract(arm * 0.41 + seed * 5.3) * 1.5 - 0.9;
		way = normalize(vec3(cos(a), up, sin(a)));
		at = way * wide * mix(1.0, 1.75, along) * out_ - vec3(0.0, 0.10 * age * wide * 0.2, 0.0);
		size = wide * mix(0.55, 0.32, along) * (0.6 + 0.12 * age);
		alpha *= 0.75 * pow(1.0 - t, 1.5);
	}
	if (muzzle > 0.5) {
		tint = vec3(0.34, 0.31, 0.26);
		at.y = abs(at.y) * 0.5 + age * 0.8;
		alpha *= 0.55;
	}
	at += vec3(3.4, 0.0, 1.6) * age * 0.8;
	if (kind == 2) {
		at = way * wide * 0.15;
		// A quick spark in the middle of the smoke, not a ball of fire. One close by
		// must not fill a turret's window.
		size = wide * mix(0.35, 0.62, c.x) * (0.6 + 3.0 * age) * mix(1.0, 0.7, muzzle);
		alpha = (1.0 - smoothstep(0.02, 0.09, age)) * mix(0.55, 1.0, smoothstep(40.0, 260.0, length((VIEW_MATRIX * MODEL_MATRIX[3]).xyz)));
	}
	vec4 middle = VIEW_MATRIX * MODEL_MATRIX * vec4(at, 1.0);
	float spin = fract(c.z * 5.0 + seed) * TAU + age * 0.06 * (c.y - 0.5);
	vec2 corner = mat2(vec2(cos(spin), sin(spin)), vec2(-sin(spin), cos(spin))) * VERTEX.xy * size * step(0.001, alpha);
	MODELVIEW_MATRIX = mat4(1.0);
	VERTEX = middle.xyz + vec3(corner, 0.0);
	// The upper side of the ball is lit.
	tint *= 0.8 + 0.5 * clamp(at.y / wide, -1.0, 1.0);
	look = vec4(alpha, c.x * 7.3 + c.z + seed, float(kind), length(middle.xyz));
}

void fragment() {
	if (in_the_cabin((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz)) {
		discard;
	}
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float grain = texture(noise, UV * 0.24 + look.y).r;
	float soft = 1.0 - smoothstep(0.10, 0.95, r + (grain - 0.5) * 1.1);
	soft *= 1.0 - smoothstep(0.75, 1.0, r);
	float air = 1.0 - exp(-look.w / 26000.0);
	if (look.z > 1.5) {
		float hot = soft * look.x;
		ALBEDO = mix(vec3(1.0, 0.20, 0.02), vec3(3.4, 1.8, 0.6), hot) * hot * 1.2 * (1.0 - air);
		ALPHA = hot * 0.3;
		PREMUL_ALPHA_FACTOR = 1.0;
	} else {
		ALBEDO = mix(tint * (0.55 + 1.0 * grain), haze, air);
		ALPHA = soft * look.x;
		PREMUL_ALPHA_FACTOR = ALPHA;
	}
}
