shader_type spatial;
// Smoke rising from the ground, and explosions. The graphics card moves every
// puff, from its random numbers in INSTANCE_CUSTOM: phase, angle, chance, kind.
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform float age = -1.0;          // seconds since the blast, or -1 for smoke that never ends
uniform float lasts = 40.0;        // seconds a puff lives
uniform float high = 220.0;
uniform float wide = 40.0;
uniform vec2 wind = vec2(3.4, 1.6);
uniform vec3 tint = vec3(0.05, 0.047, 0.045);
uniform float thick = 0.75;
uniform bool water = false;        // a bomb in the sea
uniform vec3 haze : source_color = vec3(0.60, 0.68, 0.76);

varying flat vec4 look;            // alpha, seed, kind, distance
varying flat float heat;

void vertex() {
	vec4 c = INSTANCE_CUSTOM;
	int kind = int(c.w + 0.5);
	vec3 at = vec3(0.0);
	float size = wide;
	float alpha = 0.0;
	heat = 0.0;
	vec3 out_ = vec3(cos(c.y * TAU), 0.0, sin(c.y * TAU));
	if (age < 0.0) {
		float t = fract(TIME / (kind == 1 ? 1.4 + c.z : lasts) + c.x);
		if (kind == 1) {        // flames at the foot
			at = out_ * wide * 0.75 * sqrt(c.z) + vec3(0.0, wide * (0.05 + 0.42 * t), 0.0);
			size = wide * mix(0.22, 0.42, c.x) * (1.0 - t * 0.6);
			alpha = smoothstep(0.0, 0.2, t) * (1.0 - t);
			heat = 1.0;
		} else {
			at = vec3(wind.x, 0.0, wind.y) * t * lasts + vec3(0.0, high * pow(t, 0.72), 0.0);
			at += out_ * wide * 0.5 * c.z * (0.25 + 1.5 * t);
			size = wide * (0.70 + 1.7 * t);
			alpha = thick * smoothstep(0.0, 0.03, t) * pow(1.0 - t, 1.2);
		}
	} else if (water) {
		if (kind == 2) {        // foam spreading round the foot
			at = out_ * wide * (0.35 + 0.9 * c.z) * (1.0 - exp(-age * 1.3)) + vec3(0.0, wide * 0.08, 0.0);
			size = wide * (0.35 + 0.35 * (1.0 - exp(-age)));
			alpha = 0.75 * smoothstep(0.0, 0.2, age) * (1.0 - smoothstep(2.5, lasts, age));
		} else {                // the column, which rises and falls back
			float top = high * mix(0.12, 1.0, c.x);
			at = vec3(0.0, max(sqrt(19.6 * top) * age - 4.9 * age * age, 0.0), 0.0);
			at += out_ * wide * c.z * (0.10 + 0.16 * age) * mix(1.4, 0.5, c.x);
			size = wide * mix(0.55, 0.30, c.x) * (0.8 + 0.35 * age);
			alpha = 0.9 * (1.0 - smoothstep(2.6, 5.6, age));
		}
	} else {
		float t = clamp(age / lasts, 0.0, 1.0);
		vec3 up = normalize(out_ * mix(0.2, 1.0, c.z) + vec3(0.0, mix(1.2, 0.25, c.z), 0.0));
		if (kind == 1) {        // the flash
			at = up * wide * 0.7 * (1.0 - exp(-age * 6.0));
			size = wide * 0.9 * (0.5 + 0.7 * (1.0 - exp(-age * 5.0)));
			alpha = 1.0 - smoothstep(0.15, 0.75 + 0.5 * c.x, age);
			heat = 1.0;
		} else if (kind == 2) { // earth thrown up
			float speed = high * mix(0.35, 0.8, c.x);
			at = up * vec3(0.5, 1.0, 0.5) * speed * age - vec3(0.0, 4.9 * age * age, 0.0);
			at.y = max(at.y, 0.0);
			size = wide * 0.30 * (0.6 + age * 0.35);
			alpha = 0.9 * (1.0 - smoothstep(1.2, 3.4, age));
		} else {
			at = up * wide * mix(0.3, 1.0, c.x) * (1.0 - exp(-age * 1.8)) + vec3(0.0, high * c.x * (1.0 - exp(-age * 0.28)), 0.0);
			at += vec3(wind.x, 0.0, wind.y) * age * 0.8;
			size = wide * (0.5 + 1.1 * (1.0 - exp(-age * 0.9)));
			alpha = thick * smoothstep(0.0, 0.12, age) * pow(1.0 - t, 1.3);
		}
	}
	vec4 middle = VIEW_MATRIX * MODEL_MATRIX * vec4(at, 1.0);
	float spin = c.z * TAU + TIME * 0.05 * (c.x - 0.5);
	vec2 corner = mat2(vec2(cos(spin), sin(spin)), vec2(-sin(spin), cos(spin))) * VERTEX.xy * size;
	MODELVIEW_MATRIX = mat4(1.0);
	VERTEX = middle.xyz + vec3(corner, 0.0);
	look = vec4(alpha, c.x * 7.3 + c.z, float(kind), length(middle.xyz));
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float grain = texture(noise, UV * 0.20 + look.y).r;
	float soft = 1.0 - smoothstep(0.10, 1.0, r + (grain - 0.5) * 1.0);
	soft *= 1.0 - smoothstep(0.75, 1.0, r);       // never cut off by the edge of the quad
	float air = 1.0 - exp(-look.w / 26000.0);
	if (heat > 0.5) {
		float hot = soft * look.x;
		ALBEDO = mix(vec3(0.9, 0.13, 0.01), vec3(5.0, 2.3, 0.45), hot * (age < 0.0 ? 0.55 : 1.0)) * hot * (age < 0.0 ? 0.75 : 1.6) * (1.0 - air);
		ALPHA = hot * 0.35;
	} else {
		vec3 color = look.z > 1.5 && !water ? vec3(0.105, 0.080, 0.058) : tint;
		color *= 0.65 + 0.9 * grain;
		ALBEDO = mix(color, haze, air);
		ALPHA = soft * look.x;
	}
	PREMUL_ALPHA_FACTOR = heat > 0.5 ? 1.0 : ALPHA;
}
