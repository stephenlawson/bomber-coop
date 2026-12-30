shader_type spatial;
// The skin of our escort, a P-51D (scripts/mustang.gd): bare metal sheets on the
// body, silver paint on the wings, seams, markings and dirt. COLOR.a says which part
// a face belongs to: 0 plain (painted in COLOR), 0.2 body, 0.4 wing, 0.6 tailplane,
// 0.8 fin. On wings and tail UV is how far back and how far out, in parts and meters.
render_mode cull_back;

uniform sampler2D marks : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D noise : hint_default_white, filter_linear_mipmap, repeat_enable;

const vec3 METAL = vec3(0.56, 0.57, 0.58);
const vec3 SILVER = vec3(0.40, 0.41, 0.42);
const vec3 DRAB = vec3(0.036, 0.042, 0.020);
const vec3 YELLOW = vec3(0.62, 0.32, 0.010);
const vec3 BLACK = vec3(0.012);

const float FRAMES[13] = {-2.62, -1.95, -1.16, -0.45, 0.35, 1.05, 1.75, 2.35, 3.05, 3.75, 4.30, 4.85, 5.30};
const float RIBS[8] = {0.95, 1.55, 1.95, 2.75, 3.38, 4.10, 4.75, 5.28};

varying vec3 at;
varying vec3 out_;

void vertex() {
	at = VERTEX;
	out_ = NORMAL;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.99, 78.23))) * 43758.5);
}

// How much of a seam this wide shows here. Far away it fades instead of flickering.
float seam(float off, float wide, float px) {
	float w = max(wide, px);
	return (1.0 - smoothstep(w * 0.5, w * 0.5 + px, abs(off))) * wide / w;
}

// The part of the picture in this box, or nothing outside it.
vec4 mark(vec2 p, vec2 from, vec2 to) {
	vec2 uv = mix(from, to, p);
	vec4 color = textureGrad(marks, uv, dFdx(uv), dFdy(uv));
	return color * step(0.0, p.x) * step(p.x, 1.0) * step(0.0, p.y) * step(p.y, 1.0);
}

void fragment() {
	vec3 color = COLOR.rgb;
	float metal = 0.0;
	float rough = 0.6;
	float line = 0.0;
	float px = length(fwidth(at));
	float grime = texture(noise, at.zy * 0.35 + at.x * 0.21).r;
	float streak = texture(noise, vec2(at.z * 0.10, at.y * 1.7 + at.x * 1.7)).r;
	float a = COLOR.a;
	if (a > 0.1) {
		vec2 cell = vec2(0.0);
		vec4 sign_ = vec4(0.0);
		float side = sign(at.x);
		if (a < 0.3) {                       // the body
			for (int i = 0; i < 13; i++) {
				cell.x += step(FRAMES[i], at.z);
				line = max(line, seam(at.z - FRAMES[i], 0.008, px));
			}
			vec3 long = at.z < -1.16 ? vec3(0.27, -0.06, -0.33) : vec3(0.30 - max(at.z - 2.0, 0.0) * 0.02, 0.02, -0.34 + max(at.z - 2.0, 0.0) * 0.12);
			for (int i = 0; i < 3; i++) {
				cell.y += step(long[i], at.y);
				line = max(line, seam(at.y - long[i], 0.007, px));
			}
			cell += 20.0;
			color = METAL;
			metal = 0.92;
			rough = 0.30;
			vec2 p = vec2(-side * (at.z - 3.08) / -1.36, -(at.y - 0.07) / 0.68) + 0.5;
			sign_ = mark(p, vec2(0.0), vec2(1.0, 0.5));
			vec2 n = vec2(side * -1.0 * (at.z - 1.98) / 0.80, -(at.y - 0.02) / 0.52) + 0.5;
			vec4 number = mark(n, vec2(0.0, 0.55), vec2(0.5, 0.96));
			sign_ = number.a > sign_.a ? number : sign_;
			// Dull green in front of the pilot, so that the sun does not blind him.
			if (at.z < -0.18 && at.y > 0.235 && abs(at.x) < 0.30 + 0.05 * at.y) {
				color = DRAB;
				metal = 0.0;
				rough = 0.75;
			}
			// Soot from the exhausts, blown back along the body.
			float soot = smoothstep(-2.45, -1.7, at.z) * smoothstep(2.6, -1.2, at.z) * smoothstep(0.26, 0.04, abs(at.y - 0.13 + (at.z + 1.4) * 0.05));
			color = mix(color, vec3(0.045, 0.040, 0.036), soot * (0.35 + 0.5 * streak));
			metal *= 1.0 - soot * 0.6;
			rough += soot * 0.35;
		} else if (a < 0.7) {                // wings and tailplane
			bool wing = a < 0.5;
			float far = abs(at.x);
			if (wing) {
				for (int i = 0; i < 8; i++) {
					cell.x += step(RIBS[i], far);
					line = max(line, seam(far - RIBS[i], 0.007, px) * step(UV.x, 0.76));
				}
			}
			float deep = max(fwidth(UV.x), 1e-5);
			line = max(line, seam(UV.x - 0.14, 0.004, deep));
			line = max(line, seam(UV.x - 0.42, 0.004, deep));
			// Flaps and ailerons, or the elevator.
			line = max(line, seam(UV.x - (wing ? 0.77 : 0.66), 0.014, deep) * 1.3 * step(far, 5.28));
			if (wing) {
				line = max(line, seam(far - 3.38, 0.022, px) * step(0.77, UV.x) * 1.3);
			}
			cell.y = step(0.14, UV.x) + step(0.42, UV.x) + step(0.77, UV.x);
			color = SILVER;
			metal = 0.55;
			rough = 0.46;
			float tip = wing ? 4.72 : 1.52;
			if (far > tip) {
				color = far > tip + 0.09 ? YELLOW : BLACK;
				metal = 0.0;
				rough = 0.45;
			}
			if (wing) {
				if (out_.y * -side > 0.0) {      // on top on the left, below on the right
					vec2 p = vec2((at.x + side * -3.62) / 1.62 * -side, (at.z - 0.10) / 0.81 * 1.0) + 0.5;
					sign_ = mark(p, vec2(0.0), vec2(1.0, 0.5));
				}
				// Burnt powder behind the guns, and boots by the cockpit.
				float gun = smoothstep(0.55, 0.0, UV.x) * (smoothstep(0.05, 0.02, abs(far - 2.05)) + smoothstep(0.05, 0.02, abs(far - 2.27)) + smoothstep(0.05, 0.02, abs(far - 2.49)));
				color = mix(color, vec3(0.05), gun * 0.45 * streak);
				if (out_.y > 0.3 && far < 0.86 && UV.x > 0.35) {
					color = mix(color, vec3(0.05), 0.75);
					metal = 0.0;
					rough = 0.8;
				}
			}
		} else {                             // the fin
			line = max(seam(at.y - 0.92, 0.010, px), seam(at.y - 1.33, 0.010, px));
			line = max(line, seam(UV.x - 0.62, 0.016, max(fwidth(UV.x), 1e-5)) * step(0.55, at.y));
			cell = vec2(step(0.92, at.y) + step(1.33, at.y) + 40.0, step(0.62, UV.x));
			color = METAL;
			metal = 0.88;
			rough = 0.34;
			vec2 n = vec2(side * -1.0 * (at.z - 4.98) / 0.92, -(at.y - 1.08) / 0.235) + 0.5;
			sign_ = mark(n, vec2(0.52, 0.66), vec2(0.98, 0.845));
			if (at.y > 1.40) {
				color = at.y > 1.46 ? YELLOW : BLACK;
				metal = 0.0;
				rough = 0.45;
			}
		}
		// Every sheet came from another roll, and was rubbed another way.
		float sheet = hash(cell);
		if (metal > 0.3) {
			color *= mix(0.80, 1.08, sheet);
			rough += (hash(cell + 7.0) - 0.5) * 0.14;
		}
		color = mix(color, sign_.rgb / max(sign_.a, 0.01), sign_.a);
		metal *= 1.0 - sign_.a;
		rough = mix(rough, 0.55, sign_.a);
		color *= mix(0.86, 1.06, grime);
		rough = clamp(rough + (grime - 0.5) * 0.18, 0.12, 0.95);
		color *= 1.0 - 0.85 * clamp(line, 0.0, 1.0);
	}
	ALBEDO = color;
	METALLIC = metal;
	ROUGHNESS = rough;
	SPECULAR = 0.4;
}
