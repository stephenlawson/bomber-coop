shader_type spatial;
// The Goblin's bare metal skin with its panel lines and markings, drawn by place.
// COLOR.a says what a part is: 0 painted in its own color, 0.2 body, 0.4 wing, 0.6 fin.

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
varying vec3 at;
varying vec3 own_normal;

void vertex() {
	at = VERTEX;
	own_normal = NORMAL;
}

float line(float x, float where, float soft) {
	return 1.0 - smoothstep(0.003, 0.004 + soft, abs(x - where));
}

// Distance to a five-pointed star with radius 1.
float star(vec2 p) {
	const vec2 k1 = vec2(0.809016994, -0.587785252);
	const vec2 k2 = vec2(-0.809016994, -0.587785252);
	p.x = abs(p.x);
	p -= 2.0 * max(dot(k1, p), 0.0) * k1;
	p -= 2.0 * max(dot(k2, p), 0.0) * k2;
	p.x = abs(p.x);
	p.y -= 1.0;
	vec2 ba = 0.382 * vec2(-k1.y, k1.x) - vec2(0.0, 1.0);
	float h = clamp(dot(p, ba) / dot(ba, ba), 0.0, 1.0);
	return length(p - ba * h) * sign(p.y * ba.x - p.x * ba.y);
}

// The star with bars of 1947, about one unit in radius. a is how much of it covers.
vec4 insignia(vec2 p, float soft) {
	const vec3 blue = vec3(0.012, 0.022, 0.075);
	const vec3 red = vec3(0.42, 0.018, 0.018);
	const vec3 white = vec3(0.72);
	vec2 bar = abs(p) - vec2(2.0, 0.25);
	float bars = max(bar.x, bar.y);
	float d = min(length(p) - 1.0, bars - 0.10);
	vec3 color = blue;
	color = mix(color, white, 1.0 - smoothstep(-soft, soft, bars));
	color = mix(color, red, (1.0 - smoothstep(-soft, soft, abs(p.y) - 0.085)) * step(abs(p.x), 2.0));
	color = mix(color, blue, 1.0 - smoothstep(-soft, soft, length(p) - 1.0));
	color = mix(color, white, 1.0 - smoothstep(-soft, soft, star(p)));
	return vec4(color, 1.0 - smoothstep(-soft, soft, d));
}

float rounded(vec2 p, vec2 half_size, float r) {
	vec2 q = abs(p) - half_size + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

// A lid in the skin: a line round it and a screw every few centimeters.
float lid(vec2 p, vec2 half_size, float soft) {
	float d = rounded(p, half_size, 0.025);
	float gap = 1.0 - smoothstep(0.002, 0.003 + soft, abs(d));
	vec2 near = vec2(p.x, p.y);
	vec2 cell = abs(fract(near / 0.052) - 0.5) * 0.052;
	float screw = (1.0 - smoothstep(0.0035, 0.0045 + soft, length(cell))) * step(-0.030, d) * step(d, -0.006);
	return max(gap, screw * 0.7 * (1.0 - smoothstep(0.004, 0.012, soft)));
}

float rivets(float across, float along, float soft) {
	float cell = abs(fract(along / 0.032) - 0.5) * 0.032;
	return 0.5 * (1.0 - smoothstep(0.0025, 0.0035 + soft, length(vec2(cell, across)))) * (1.0 - smoothstep(0.003, 0.010, soft));
}

void fragment() {
	float soft = length(fwidth(at)) * 0.8;
	float dirt = texture(noise, at.zy * 0.55 + at.x * 0.2).r;
	float fine = texture(noise, at.zx * 3.1 + at.y).r;
	ALBEDO = COLOR.rgb;
	METALLIC = 0.15;
	ROUGHNESS = 0.55;
	if (COLOR.a > 0.1) {
		vec3 metal = vec3(0.47, 0.48, 0.49) * (0.80 + 0.30 * dirt + 0.10 * fine);
		float seams = 0.0;
		float paint = 0.0;
		vec3 color = metal;
		if (COLOR.a < 0.3) {
			// Holes for the pilot (see GoblinCockpit.opening) and for the hook.
			vec2 seat = vec2(abs(at.x) / 0.250, (at.z - 0.10) / 0.56);
			if (at.y > 0.3 && (pow(seat.x, 4.0) + pow(seat.y, 4.0) < 1.0 || abs(at.x) < 0.092 && abs(at.z + 1.55) < 0.55)) {
				discard;
			}
			float round_ = atan(at.x, at.y);
			for (int i = 0; i < 6; i++) {
				float z = -1.78 + float(i) * 0.62;
				seams = max(seams, line(at.z, z, soft));
				// The panels are not all equally bright.
				color *= at.z > z ? (i % 2 == 0 ? 0.90 : 1.10) : 1.0;
			}
			seams = max(seams, line(abs(round_), 1.05, soft * 1.5) * step(-1.78, at.z));
			seams = max(seams, line(abs(round_), 2.25, soft * 1.5) * step(-1.16, at.z));
			// Rivets along the seams.
			float row = min(abs(abs(at.z - 0.08) - 0.62), abs(at.z - 0.08));
			float dots = smoothstep(0.35, 0.5, abs(fract(round_ * 14.0) - 0.5));
			seams = max(seams, 0.45 * dots * (1.0 - smoothstep(0.004, 0.010 + soft, abs(row - 0.022))) * (1.0 - smoothstep(0.003, 0.012, soft)));
			// Black against the glare in front of the windscreen.
			float glare = smoothstep(-soft, soft, 0.30 - abs(at.x)) * step(0.1, at.y) * smoothstep(-soft, soft, at.z + 1.92) * smoothstep(-soft, soft, 0.10 - at.z);
			color = mix(color, vec3(0.012), glare);
			// A red line round the turbine, where nobody should stand.
			float red = 1.0 - smoothstep(0.016, 0.018 + soft, abs(at.z - 0.44));
			color = mix(color, vec3(0.42, 0.02, 0.015), red);
			vec4 mark = insignia(vec2(at.z - 1.08, at.y - 0.06) / 0.235, soft / 0.235);
			mark.a *= step(0.1, abs(at.x));
			color = mix(color, mark.rgb, mark.a);
			paint = max(max(glare, red), mark.a);
			// Two guns on each side, one above the other.
			for (int i = 0; i < 2; i++) {
				vec2 port = (vec2(at.z + 1.30 - float(i) * 0.10, at.y - 0.10 - float(i) * 0.17)) / vec2(0.150, 0.036);
				float hole = 1.0 - smoothstep(0.8, 1.0 + soft * 12.0, length(port));
				color = mix(color, vec3(0.008), hole);
				paint = max(paint, hole);
				// Powder smoke behind it.
				color *= 1.0 - 0.45 * exp(-port.y * port.y * 0.6) * smoothstep(0.0, 1.5, port.x) * (1.0 - smoothstep(1.5, 5.0, port.x));
			}
			// Lids over the guns, their belts, the engine and the oil.
			float around = abs(round_) * 0.62;
			seams = max(seams, lid(vec2(at.z + 0.98, around - 0.84), vec2(0.13, 0.20), soft));
			seams = max(seams, lid(vec2(at.z + 0.30, around - 1.20), vec2(0.19, 0.12), soft));
			seams = max(seams, lid(vec2(at.z - 1.36, around - 1.12), vec2(0.18, 0.15), soft));
			seams = max(seams, lid(vec2(at.z - 0.70, around - 1.62), vec2(0.15, 0.10), soft));
			seams = max(seams, lid(vec2(at.z + 1.48, around - 1.55), vec2(0.10, 0.10), soft));
			for (int i = 0; i < 2; i++) {
				seams = max(seams, rivets(abs(round_) * 0.62 - (i == 0 ? 0.651 : 1.395) - 0.016, at.z, soft));
			}
			// Slots that let the engine breathe.
			vec2 slot = vec2(at.z - 1.72, around - 0.98);
			float gill = step(abs(slot.x), 0.075) * step(abs(slot.y), 0.10) * smoothstep(0.30, 0.42, abs(fract(slot.y / 0.034) - 0.5));
			color = mix(color, vec3(0.012), gill);
			paint = max(paint, gill);
			// Hot metal turns straw, then blue.
			float hot = smoothstep(1.75, 2.22, at.z + 0.10 * (dirt - 0.5));
			color = mix(color, color * vec3(1.12, 0.86, 0.60), hot * (1.0 - smoothstep(0.75, 1.0, hot)) * 1.2);
			color = mix(color, color * vec3(0.62, 0.70, 0.95), smoothstep(0.75, 1.0, hot) * 0.8);
			color *= 1.0 - 0.35 * smoothstep(1.6, 2.2, at.z) * (0.6 + dirt);
			// Oil that ran back along the belly.
			color *= 1.0 - 0.40 * smoothstep(0.52, 0.75, texture(noise, vec2(at.x * 5.0, at.z * 0.22)).r) * smoothstep(-0.35, -0.70, at.y) * smoothstep(0.2, 1.0, at.z);
		} else if (COLOR.a > 0.5) {
			// A fin: UV.x goes from its front edge to its back edge.
			float out_ = length(at.xy);
			seams = line(UV.x * 0.8, 0.8 * 0.67, soft);
			for (int i = 0; i < 4; i++) {
				float rib = 0.62 + float(i) * 0.24;
				seams = max(seams, max(line(out_, rib, soft) * 0.8, rivets(out_ - rib - 0.014, at.z, soft)));
			}
			seams = max(seams, rivets((UV.x - 0.67) * 0.8 + 0.018, out_, soft));
			color *= UV.x > 0.67 ? 0.90 : 1.0;
			color *= mix(1.12, 1.0, smoothstep(0.0, 0.05, UV.x));      // the front edge, polished by the air
		} else if (abs(own_normal.x) > 0.9 && abs(abs(at.x) - 0.70) < 0.02) {
			// The end of the folding part: a green rib with holes to save weight.
			float hole = 1.0 - smoothstep(0.024, 0.027, length(vec2(abs(fract(at.z / 0.16) - 0.5) * 0.16, at.y + 0.005)));
			color = mix(vec3(0.20, 0.24, 0.10) * (0.8 + 0.4 * dirt), vec3(0.01), hole);
			paint = 1.0;
		} else {
			float x = abs(at.x);
			seams = max(line(x, 1.02, soft), max(line(x, 1.75, soft), line(x, 2.5, soft)));
			// The hinge of the ailerons follows the back edge.
			float back = at.z - (1.05 + (x - 0.45) * 0.42);
			seams = max(seams, line(back, 0.0, soft) * step(1.75, x));
			for (int i = 0; i < 5; i++) {
				seams = max(seams, rivets(x - (i == 0 ? 0.735 : i == 1 ? 1.036 : i == 2 ? 1.40 : i == 3 ? 1.766 : 2.516), at.z, soft));
			}
			seams = max(seams, rivets(UV.x - 0.30, x, soft / 1.2));
			seams = max(seams, line(UV.x, 0.12, soft) * step(1.02, x) * 0.9);      // the slat along the front
			seams = max(seams, lid(vec2(x - 1.38, at.z - 0.42), vec2(0.13, 0.09), soft));
			color *= UV.x < 0.12 ? 1.10 : 1.0;
			color *= back > 0.0 && x > 1.75 ? 0.90 : 1.0;
			float up = step(0.0, at.x) * step(0.2, abs(NORMAL.y));
			vec4 mark = insignia(vec2(x - 2.12, at.z - 0.93) / 0.27, soft / 0.27);
			color = mix(color, mark.rgb, mark.a * up);
			paint = mark.a * up;
		}
		ALBEDO = mix(color, vec3(0.04), seams * 0.75);
		METALLIC = mix(0.72, 0.0, paint);
		ROUGHNESS = mix(0.36 + 0.22 * dirt, 0.6, paint);
	}
}
