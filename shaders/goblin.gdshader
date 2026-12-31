shader_type spatial;
// The Goblin's bare metal skin with its panel lines and markings, drawn by place.
// COLOR.a says what a part is: 0 painted in its own color, 0.2 body, 0.4 wing.

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
varying vec3 at;

void vertex() {
	at = VERTEX;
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
			color *= 1.0 - 0.35 * smoothstep(1.6, 2.2, at.z) * (0.6 + dirt);
		} else {
			float x = abs(at.x);
			seams = max(line(x, 1.02, soft), max(line(x, 1.75, soft), line(x, 2.5, soft)));
			// The hinge of the ailerons follows the back edge.
			float back = at.z - (1.05 + (x - 0.45) * 0.42);
			seams = max(seams, line(back, 0.0, soft) * step(1.75, x));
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
