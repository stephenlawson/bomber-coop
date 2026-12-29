shader_type spatial;
// Blood on the floor and walls of the cabin: a drop, a blot, a run down a wall or a
// pool. Every mark is one flat sheet, and blood.gd says how old it is and which kind.
// Fresh blood is dark red and shines. It dries to a dull brown.
render_mode cull_disabled, depth_draw_never;

#include "res://shaders/outside_only.gdshaderinc"

uniform sampler2D noise : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float now = 0.0;

varying flat vec4 mark;      // seed, when it fell, kind, how many times longer than wide
varying vec3 place;

void vertex() {
	mark = INSTANCE_CUSTOM;
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// A hair closer to the eye, so that it does not flicker against the paint.
	vec3 seen = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * vec4(seen * (1.0 - 0.003 / max(length(seen), 0.05)), 1.0);
}

float bumps(vec2 p, float turn) {
	return texture(noise, p + vec2(mark.x * 7.31 + turn, mark.x * 3.17 - turn)).r - 0.5;
}

float drop_at(vec2 p, vec2 middle, float size) {
	return length(p - middle) - size;
}

void fragment() {
	if (!in_the_cabin(place)) {
		discard;
	}
	float age = max(now - mark.y, 0.0);
	float long_ = max(mark.w, 1.0);
	int kind = int(mark.z + 0.5);
	vec2 p = UV * 2.0 - 1.0;                // y runs the way it flew, or down the wall
	vec2 q = vec2(p.x, p.y * long_);        // the same in half widths
	float rough = bumps(q * 0.16, 0.0) * 1.1 + bumps(q * 0.55, 0.4) * 0.45;
	float d;                                // below 0 is inside the mark
	if (kind == 2) {
		// A blot that ran down the wall, a little further for some seconds.
		float down = (long_ * 2.0 - 1.7) * (1.0 - 0.75 * exp(-age / 5.0));
		vec2 from_top = vec2(q.x, q.y + long_ - 0.85);
		float bend = bumps(vec2(from_top.y * 0.05, 0.3), 0.7) * 0.5 * smoothstep(0.0, 2.0, from_top.y);
		float along = clamp(from_top.y, 0.0, max(down, 0.0));
		float streak = length(vec2(from_top.x - bend, from_top.y - along)) - mix(0.24, 0.13, along / max(down, 0.01));
		float blot = length(from_top) - 0.55;
		float blend = clamp(0.5 + 0.5 * (streak - blot) / 0.35, 0.0, 1.0);
		d = mix(streak, blot, blend) - 0.35 * blend * (1.0 - blend) + rough * 0.45;
	} else if (kind == 1) {
		// Uneven, with small drops thrown out past the edge.
		float around = atan(q.y / long_, q.x);
		float spikes = bumps(vec2(cos(around), sin(around)) * 0.42, 1.3);
		d = length(p) - 0.52 - spikes * 0.85 + rough * 0.40;
		for (int i = 0; i < 5; i++) {
			float a = fract(mark.x * 13.7 + float(i) * 0.618) * TAU;
			float far = 0.68 + 0.22 * fract(mark.x * 41.3 + float(i) * 0.37);
			d = min(d, drop_at(p, vec2(cos(a), sin(a)) * far, 0.030 + 0.045 * fract(mark.x * 91.0 + float(i) * 0.71)) + rough * 0.05);
		}
	} else if (kind == 3) {
		d = length(p) - 0.76 + rough * 0.70;
	} else {
		// Longer the more it came in at a slant, with a thin end.
		float thin = 1.0 + max(p.y, 0.0) * (long_ - 1.0) * 0.55;
		d = length(vec2(p.x * thin, p.y)) - 0.68 + rough * 0.42;
	}
	float soft = clamp(fwidth(d), 0.012, 0.6);
	float cover = 1.0 - smoothstep(-soft, soft, d);
	if (cover < 0.01) {
		discard;
	}
	float deep = smoothstep(0.0, kind == 3 ? 0.30 : 0.38, -d);        // thin at the edge
	float wet = exp(-age / (kind == 3 ? 200.0 : 80.0));
	float old = 1.0 - exp(-age / 260.0);
	vec3 fresh = mix(vec3(0.115, 0.006, 0.004), vec3(0.040, 0.0025, 0.002), deep);
	vec3 dry = mix(vec3(0.080, 0.022, 0.013), vec3(0.046, 0.012, 0.008), deep);
	float grain = bumps(q * 1.7, 2.1);
	ALBEDO = mix(fresh, dry, old) * (1.0 + grain * 0.5 * old);
	ALPHA = cover * mix(mix(0.80, 0.97, deep), mix(0.72, 0.92, deep), old);
	ROUGHNESS = mix(0.72 + grain * 0.2, (kind == 3 ? 0.34 : 0.50) + 0.12 * (1.0 - deep), wet);
	SPECULAR = mix(0.20, 0.32, wet);
}
