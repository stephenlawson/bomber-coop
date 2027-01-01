shader_type spatial;
// The skin of a Ki-45 "Nick" (scripts/nick_model.gd): dark green blotches with thin gray
// lines between them, as in photos of 1944 and 1945, the red suns, yellow front edges,
// seams, dirt and chipped paint. The mark on the tail is the 53rd Air Regiment's, which
// defended Tokyo. COLOR.a says which part a face belongs to: 0 plain (painted in COLOR),
// 0.2 body, 0.4 wing, 0.6 tailplane, 0.8 fin, 0.95 engine. On wings and tail UV is how
// far back and how far out, in parts and meters.
render_mode cull_back;

uniform sampler2D noise : hint_default_white, filter_linear_mipmap, repeat_enable;

const vec3 GREEN = vec3(0.028, 0.045, 0.021);
const vec3 GRAY = vec3(0.235, 0.250, 0.200);
const vec3 METAL = vec3(0.50, 0.50, 0.49);
const vec3 RED = vec3(0.330, 0.022, 0.016);
const vec3 WHITE = vec3(0.60, 0.59, 0.55);
const vec3 YELLOW = vec3(0.60, 0.29, 0.012);

const float FRAMES[15] = {-3.25, -2.72, -2.05, -1.45, -0.80, -0.10, 0.66, 1.40, 2.10, 2.85, 3.55, 4.25, 4.90, 5.50, 6.15};
const float RIBS[10] = {0.86, 1.45, 2.67, 3.25, 3.85, 4.45, 5.05, 5.65, 6.25, 6.85};
// The regiment's mark: a hooked arrow, z and y.
const int CORNERS = 19;
const vec2 MARK[CORNERS] = {
	vec2(5.89, 1.300), vec2(6.92, 1.688), vec2(6.33, 1.182), vec2(6.41, 1.192), vec2(6.51, 1.155), vec2(6.55, 1.073), vec2(6.49, 0.970), vec2(6.37, 0.895), vec2(6.18, 0.840), vec2(5.94, 0.808),
	vec2(5.73, 0.821), vec2(5.55, 0.873), vec2(5.70, 0.889), vec2(5.86, 0.943), vec2(5.99, 1.011), vec2(6.045, 1.092), vec2(6.018, 1.138), vec2(5.965, 1.138), vec2(5.78, 0.975)
};

varying vec3 at;
varying vec3 out_;

void vertex() {
	at = VERTEX;
	out_ = NORMAL;
}

vec2 hash2(vec2 p) {
	return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5);
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.99, 78.23))) * 43758.5);
}

// How much of a seam this wide shows here. Far away it fades instead of flickering.
float seam(float off, float wide) {
	float px = fwidth(off) + 1e-5;
	float w = max(wide, px);
	return (1.0 - smoothstep(w * 0.5, w * 0.5 + px, abs(off))) * wide / w;
}

// How far from the edge between two blotches, sprayed by hand.
float blotch(vec2 p) {
	p += (texture(noise, p * 0.11).rg - 0.5) * 0.9 + (texture(noise, p * 0.45 + 0.3).rg - 0.5) * 0.35;
	vec2 cell = floor(p);
	vec2 in_ = p - cell;
	vec2 near = vec2(8.0);
	for (int i = -1; i <= 1; i++) {
		for (int k = -1; k <= 1; k++) {
			vec2 one = vec2(float(i), float(k));
			vec2 way = one + 0.12 + 0.76 * hash2(cell + one) - in_;
			float far = dot(way, way);
			near = far < near.x ? vec2(far, near.x) : vec2(near.x, min(near.y, far));
		}
	}
	return sqrt(near.y) - sqrt(near.x);
}

// Below zero inside the mark.
float mark(vec2 p) {
	float d = dot(p - MARK[0], p - MARK[0]);
	float s = 1.0;
	for (int i = 0, j = CORNERS - 1; i < CORNERS; j = i, i++) {
		vec2 e = MARK[j] - MARK[i];
		vec2 w = p - MARK[i];
		vec2 b = w - e * clamp(dot(w, e) / dot(e, e), 0.0, 1.0);
		d = min(d, dot(b, b));
		bvec3 c = bvec3(p.y >= MARK[i].y, p.y < MARK[j].y, e.x * w.y > e.y * w.x);
		if (all(c) || all(not(c))) {
			s = -s;
		}
	}
	return s * sqrt(d);
}

void fragment() {
	vec3 color = COLOR.rgb;
	float metal = 0.0;
	float rough = 0.6;
	float a = COLOR.a;
	if (a > 0.1) {
		float px = length(fwidth(at));
		float grime = texture(noise, at.zy * 0.35 + at.x * 0.21).r;
		float streak = texture(noise, vec2(at.z * 0.09, at.y * 1.5 + at.x * 1.5)).r;
		float fine = texture(noise, at.zy * 1.9 + at.x * 1.3).r;
		float chip = texture(noise, (abs(out_.y) > 0.6 ? at.xz : at.zy) * 3.1).g;
		float far = abs(at.x);
		float side = sign(at.x);
		float line = 0.0;
		float top = smoothstep(-0.42, -0.10, out_.y);        // where the green ends
		float wear = 0.0;
		vec2 flat_;
		vec3 sign_ = vec3(0.0);
		float signed_ = 0.0;
		if (a < 0.3) {                       // the body
			float round_ = atan(at.x, at.y - 0.02);
			flat_ = vec2(at.z * 1.75, round_ * 1.0 + side * 3.0);
			for (int i = 0; i < 15; i++) {
				line = max(line, seam(at.z - FRAMES[i], 0.007));
			}
			line = max(line, max(seam(at.y - 0.30, 0.006), seam(at.y + 0.22 - max(at.z - 2.0, 0.0) * 0.07, 0.006)));
			float sun = length(vec2(at.z - 3.72, at.y - 0.12));
			signed_ = 1.0 - smoothstep(0.325 - px, 0.325 + px, sun);
			sign_ = sun < 0.285 ? RED : WHITE;
			wear = smoothstep(0.8, 0.0, abs(at.z + 0.6)) * smoothstep(0.55, 0.62, at.y) * 0.5 + smoothstep(-3.3, -3.75, at.z) * 0.9;
			// Dull black in front of the pilot, against the glare.
			if (at.z < -1.9 && at.z > -3.35 && at.y > 0.18 && far < 0.20) {
				signed_ = 1.0;
				sign_ = vec3(0.014);
			}
		} else if (a < 0.7) {                // wings and tailplane
			bool wing = a < 0.5;
			flat_ = vec2(at.z * 1.55, at.x * 1.55 + (wing ? 0.0 : 7.0));
			if (wing) {
				for (int i = 0; i < 10; i++) {
					line = max(line, seam(far - RIBS[i], 0.006) * step(UV.x, 0.75));
				}
				line = max(line, seam(far - 3.62, 0.020) * step(0.77, UV.x));
			}
			line = max(line, seam(UV.x - 0.15, 0.003));
			line = max(line, seam(UV.x - 0.40, 0.003));
			line = max(line, seam(UV.x - (wing ? 0.775 : 0.62), 0.012) * step(far, wing ? 6.95 : 2.35));
			wear = smoothstep(0.06, 0.0, UV.x) * 0.5 + (wing ? smoothstep(1.4, 0.6, far) * step(0.25, UV.x) * step(0.0, out_.y) * 0.4 : 0.0);
			if (wing) {
				float sun = length(vec2(far - 5.35, at.z + 0.14));
				signed_ = 1.0 - smoothstep(0.62 - px, 0.62 + px, sun);
				sign_ = sun < 0.565 || out_.y < 0.0 ? RED : WHITE;
				if (UV.x < 0.075 && far > 2.65 && far < 4.75) {      // so that their own flak knows them
					signed_ = 1.0;
					sign_ = YELLOW;
				}
			}
		} else if (a < 0.9) {                // the fin
			flat_ = vec2(at.z * 1.55 + 40.0, at.y * 1.55 + side * 5.0);
			top = 1.0;
			line = max(seam(at.y - 0.72, 0.008), seam(at.y - 1.52, 0.007));
			line = max(line, seam(at.z - 6.43, 0.018) * step(0.60, at.y));
			line = max(line, seam(at.y - 0.62, 0.014) * step(6.43, at.z));
			float far_ = mark(at.zy);
			signed_ = 1.0 - smoothstep(0.022, 0.022 + px, far_);
			sign_ = mix(YELLOW, WHITE, smoothstep(0.0, px, far_));
		} else {                             // engines
			float about = atan((at.x - side * 2.02), at.y + 0.20);
			flat_ = vec2(at.z * 1.75 + 80.0, about * 1.05 + side * 9.0);
			line = max(seam(at.z + 2.22, 0.008), seam(at.z + 1.585, 0.014));
			line = max(line, max(seam(at.z + 0.62, 0.007), seam(at.z - 0.35, 0.007)));
			if (at.z > -1.59 && at.z < -1.28) {      // cooling flaps
				float part = abs(fract(about / TAU * 18.0) - 0.5) * TAU / 18.0 * 0.58;
				line = max(line, seam(part, 0.014));
			}
			if (at.y < -0.55 && at.z > -1.2) {       // the doors for the wheels
				line = max(line, seam(at.x - side * 2.02, 0.010));
			}
			wear = smoothstep(-2.25, -2.43, at.z) * 1.1 + 0.15;
			// Soot from the exhaust, blown back over the wing.
			float soot = smoothstep(-0.95, -0.55, at.z) * smoothstep(0.30, 0.05, abs(at.y + 0.24)) * step(0.0, (at.x - side * 2.02) * side);
			line = max(line, soot * (0.35 + 0.4 * streak));
		}
		float away = blotch(flat_);
		float soft = 0.045 + px * 1.2;
		float dark = smoothstep(0.13 - soft, 0.13 + soft, away + (fine - 0.5) * 0.05) * top;
		dark = mix(dark, 0.78 * top, smoothstep(0.10, 0.45, px));      // too far off to tell the lines from the blotches
		color = mix(GRAY, GREEN * mix(0.85, 1.25, streak), dark);
		rough = mix(0.52, 0.72, dark);
		color = mix(color, sign_, signed_);
		// Their paint never held well.
		float bare = smoothstep(0.93 - wear * 0.33, 0.97 - wear * 0.33, chip * 0.75 + grime * 0.25) * step(0.02, wear);
		color = mix(color, METAL, bare);
		metal = bare * 0.85;
		rough = mix(rough, 0.36, bare);
		color *= mix(0.80, 1.10, grime);
		rough = clamp(rough + (grime - 0.5) * 0.18, 0.15, 0.95);
		color *= 1.0 - 0.80 * clamp(line, 0.0, 1.0);
	}
	ALBEDO = color;
	METALLIC = metal;
	ROUGHNESS = rough;
	SPECULAR = 0.4;
}
