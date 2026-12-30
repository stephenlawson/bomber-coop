// Bullet holes in glass and clear plastic. glass_damage.gd keeps the list, in the
// mesh's own space. A small one is a hole in a white star of cracks, a large one is
// where a piece has fallen out.
uniform vec4 shots[16];               // place, and how wide the hole is
uniform vec3 shot_ways[16];          // square to the glass there
uniform int shot_count = 0;
uniform bool bulletproof = false;     // stops the round: a crater, but no hole

float crack_dice(float n) {
	return fract(sin(n * 12.9898) * 43758.5453);
}

// x: how white the cracks are here, y: 1 where the glass is gone. px: how much of
// a meter one dot on the screen covers.
vec2 broken(vec3 at, vec3 here, float px) {
	vec2 res = vec2(0.0);
	for (int i = 0; i < shot_count; i++) {
		vec3 off = at - shots[i].xyz;
		float r = length(off);
		// Laid on along the glass from the hole, so they follow a bubble and stop
		// where another pane stands at an angle.
		vec3 face = shot_ways[i];
		if (r > 0.50 || abs(dot(face, here)) < 0.72 || abs(dot(off, face)) > 0.035 + r * 0.45) {
			continue;
		}
		vec3 side = normalize(cross(face, abs(face.y) < 0.8 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0)));
		float seed = floor(dot(shots[i].xyz, vec3(271.0, 611.0, 947.0)));
		seed = mod(seed, 512.0);
		float wide = bulletproof ? min(shots[i].w * 0.6 + 0.004, 0.034) : shots[i].w;
		float corners = 8.0 + floor(crack_dice(seed) * 6.0);
		float s = (atan(dot(off, cross(face, side)), dot(off, side)) / TAU + 0.5) * corners;
		// Cracks run straight for a bit, then kink.
		float bend = r * 34.0;
		s += (mix(crack_dice(floor(bend) + seed), crack_dice(floor(bend) + 1.0 + seed), fract(bend)) - 0.5) * 0.19 * smoothstep(0.0, 0.03, r);
		float k = floor(s);
		// The hole has straight sides from corner to corner.
		float ragged = 0.35 + 0.35 * smoothstep(0.01, 0.05, wide);
		float a = wide * (1.0 - ragged * crack_dice(seed + mod(k, corners) * 7.0));
		float b = wide * (1.0 - ragged * crack_dice(seed + mod(k + 1.0, corners) * 7.0));
		float edge = 1.0 / mix(1.0 / a, 1.0 / b, fract(s));
		if (r < edge) {
			if (bulletproof) {
				// Crushed to powder in the middle, and scaly round it.
				float scale = crack_dice(floor(s * 4.0 + 3.0 * crack_dice(floor(r / wide * 5.0) + seed)) + floor(r / wide * 5.0) * 17.0 + seed);
				res.x = max(res.x, mix(0.95, 0.35 + 0.5 * scale, smoothstep(0.15, 0.6, r / wide)));
			} else {
				res.y = 1.0;
			}
			continue;
		}
		float past = r - edge;
		float rim = 1.0 - smoothstep(0.0, 0.0022 + wide * 0.06, past);
		float crushed = 0.45 * exp(-past / (0.006 + wide * 0.10)) * (0.6 + 0.4 * crack_dice(floor(s * 5.0) + seed));
		res.x = max(res.x, max(rim * 0.85, crushed));
		// Cracks run out from the corners, some of them far.
		float j = floor(s + 0.5);
		float dice = crack_dice(seed + mod(j, corners) * 3.1 + 9.0);
		float reach = 0.035 + 0.19 * dice * dice + wide * 1.1;
		if (past < reach) {
			float across = abs(s - j) / corners * TAU * r;
			float half_wide = 0.00085 * (1.0 - past / reach) + 0.00015;
			res.x = max(res.x, clamp((half_wide - across) / px + 0.5, 0.0, 1.0) * clamp(half_wide * 2.0 / px, 0.25, 1.0) * 0.9);
		}
		// Others join them, round the hole.
		float ring = edge + 0.014 + 0.050 * crack_dice(seed + mod(k, corners) * 5.3);
		if (crack_dice(seed + mod(k, corners) * 11.7) < 0.55) {
			float along = abs(r - ring - 0.006 * (fract(s) - 0.5));
			res.x = max(res.x, clamp((0.0007 - along) / px + 0.5, 0.0, 1.0) * clamp(0.001 / px, 0.2, 1.0) * 0.7);
		}
	}
	return res;
}
