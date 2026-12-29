shader_type spatial;
// Factory halls, sheds, hangars and tanks. COLOR.r says what a face is, in
// eighths: 0 wall, 1 roof, 2 glass, 3 brick, 4 concrete, 5 rubble, 6 steel,
// 7 wall without windows. COLOR.g makes it lighter or darker, half is normal.
// COLOR.b is 1 for painted plates, such as on oil tanks. Sizes are in meters.

render_mode fog_disabled;

uniform sampler2D noise : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 haze : source_color = vec3(0.60, 0.68, 0.76);
instance uniform vec3 wall = vec3(0.130, 0.125, 0.100);
instance uniform vec3 roof = vec3(0.095, 0.092, 0.085);
instance uniform float harm = 0.0;       // 0 is new, 1 is burnt black
instance uniform float shift = 0.0;      // so no two look the same

varying vec3 at;
varying vec3 way;
varying float dist;
varying vec3 eye_way;                    // from the eye, in the building's own axes

void vertex() {
	at = VERTEX;
	way = NORMAL;
	vec3 seen = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	dist = length(seen);
	eye_way = transpose(mat3(MODELVIEW_MATRIX)) * seen;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233)) + shift * 37.0) * 43758.5453);
}

void fragment() {
	vec3 n = normalize(way);
	bool top = abs(n.y) > 0.6;
	float along = abs(n.x) > abs(n.z) ? at.z : at.x;
	float down = top ? (abs(n.x) > abs(n.z) ? at.x : at.z) : at.y;
	vec2 uv = vec2(along, down);
	float broad = texture(noise, uv * 0.011 + shift).r;
	float mid = texture(noise, uv * 0.047 + shift * 2.0).r;
	float fine = texture(noise, uv * 0.31 + shift).r;
	float px = fwidth(along) + fwidth(down) * 0.3 + 0.001;
	int kind = int(COLOR.r * 8.0 + 0.5);
	vec3 color = wall;
	float rough = 0.85;
	if (COLOR.b > 0.5) {
		color = wall * mix(0.80, 1.15, broad) * mix(0.90, 1.08, mid);
		color *= 1.0 - 0.16 * step(0.96, fract(at.y / 2.2)) * (1.0 - smoothstep(0.1, 0.8, px)) * (top ? 0.0 : 1.0);
		float streak = texture(noise, top ? at.xz * 0.05 : vec2(atan(at.z, at.x) * 6.0, at.y * 0.012) + shift).r;
		color = mix(color, vec3(0.120, 0.070, 0.045), 0.55 * smoothstep(0.56, 0.72, streak));
		color *= mix(0.55, 1.0, smoothstep(0.0, 1.8, at.y));
		rough = 0.5;
	} else if (kind == 0 || kind == 1 || kind == 7) {
		color = kind == 1 ? roof : wall;
		// Corrugated iron in sheets, some newer than others, with rust running down.
		float wave = sin(along * 26.0) * (1.0 - smoothstep(0.03, 0.12, px));
		color *= 1.0 + wave * 0.10;
		vec2 sheet = vec2(along / 1.9, down / 3.1);
		float each = hash(floor(sheet));
		float seen = 1.0 - smoothstep(0.7, 3.0, px);
		color *= mix(1.0, mix(0.86, 1.13, each), seen);
		color = mix(color, color * vec3(1.55, 1.52, 1.45), step(0.965, each) * seen);
		vec2 seam = step(vec2(0.95, 0.965), fract(sheet));
		color *= 1.0 - 0.22 * max(seam.x, seam.y) * (1.0 - smoothstep(0.1, 0.6, px));
		float rust = smoothstep(0.49, 0.70, texture(noise, vec2(along * 0.09, down * 0.012) + shift).r * 0.55 + mid * 0.45);
		color = mix(color, vec3(0.115, 0.066, 0.043), rust * (kind == 1 ? 0.55 : 0.4));
		color *= mix(0.62, 1.32, broad) * mix(0.82, 1.18, mid) * mix(0.9, 1.1, fine);
		rough = 0.66;
		if (kind == 0) {
			// Bands of dirty windows, and dirt along the bottom.
			vec2 pane = vec2(fract(along / 1.2), fract((at.y - 1.4) / 0.87));
			float high = mod(at.y, 7.0);
			float row = step(1.4, high) * step(high, 4.0) * step(at.y, 13.0) * step(0.14, fract(along / 8.4));
			float glass = row * step(0.06, pane.x) * step(pane.x, 0.94) * step(0.06, pane.y) * step(pane.y, 0.94);
			glass = mix(glass, row * 0.85, smoothstep(0.08, 0.5, px));
			float one = hash(vec2(floor(along / 1.2), floor((at.y - 1.4) / 0.87)) + 3.0);
			color = mix(color, vec3(0.022, 0.028, 0.030) * mix(0.5, 1.6, one) + step(0.93, one) * 0.05, glass);
			rough = mix(rough, 0.32, glass);
		}
		if (kind != 1) {
			color *= mix(0.50, 1.0, smoothstep(0.0, 1.8, at.y + (fine - 0.5) * 1.5));
		}
	} else if (kind == 2) {
		vec2 pane = fract(vec2(along / 0.9, at.y / 0.8));
		float bar = min(step(pane.x, 0.09) + step(pane.y, 0.09), 1.0);
		float frame = step(fract(along / 5.4), 0.045);
		float one = hash(vec2(floor(along / 0.9), floor(at.y / 0.8)));
		vec3 pane_color = vec3(0.028, 0.036, 0.038) * mix(0.6, 1.9, one) + step(0.955, one) * 0.07;
		color = mix(pane_color, vec3(0.115, 0.110, 0.095), max(bar * (1.0 - smoothstep(0.1, 0.6, px)), frame) + bar * 0.15 * smoothstep(0.1, 0.6, px));
		color *= mix(0.65, 1.5, mid);
		rough = 0.22;
	} else if (kind == 3) {
		vec2 brick = vec2(along / 0.24 + 0.5 * step(0.5, fract(at.y / 0.16)), at.y / 0.08);
		float mortar = min(step(fract(brick.x), 0.06) + step(fract(brick.y), 0.14), 1.0);
		color = vec3(0.150, 0.066, 0.043) * mix(0.75, 1.25, fine) * mix(1.0, mix(0.8, 1.2, hash(floor(brick))), 1.0 - smoothstep(0.03, 0.12, px));
		color = mix(color, vec3(0.20, 0.18, 0.155), mortar * 0.5 * (1.0 - smoothstep(0.01, 0.05, px)));
		color *= mix(0.65, 1.25, broad) * mix(0.8, 1.15, mid) * mix(1.0, 0.45, smoothstep(30.0, 62.0, at.y));
	} else if (kind == 4) {
		color = vec3(0.225, 0.220, 0.204) * mix(0.70, 1.22, broad) * mix(0.8, 1.18, mid) * mix(0.88, 1.1, fine);
	} else if (kind == 5) {
		// Broken brick, concrete and ash.
		float bits = texture(noise, uv * 0.9 + 0.3).r;
		color = mix(vec3(0.030, 0.028, 0.026), vec3(0.125, 0.118, 0.106), smoothstep(0.46, 0.68, fine * 0.5 + bits * 0.5));
		color = mix(color, vec3(0.085, 0.045, 0.032), smoothstep(0.54, 0.66, mid * 0.6 + bits * 0.4) * 0.6);
		color *= mix(0.45, 1.5, bits);
		// Burnt black in places.
		color = mix(color, vec3(0.016, 0.015, 0.014), 0.85 * smoothstep(0.42, 0.58, broad * 0.6 + mid * 0.4));
		rough = 1.0;
	} else {
		color = vec3(0.072, 0.066, 0.058) * mix(0.7, 1.3, fine);
		color = mix(color, vec3(0.110, 0.050, 0.028), smoothstep(0.48, 0.64, mid) * 0.7);
		rough = 0.7;
	}
	color *= COLOR.g * 2.0;
	float glow = 0.0;
	if (harm > 0.01 && kind != 5 && kind != 6) {
		// Holes with charred edges. Through them shows a dark inside with beams.
		float spot = texture(noise, uv * 0.0085 + shift * 5.0 + 0.37).r * 0.66 + mid * 0.24 + fine * 0.10;
		float edge = mix(0.745, 0.475, sqrt(harm));
		float burnt = smoothstep(edge - 0.10 - 0.10 * harm, edge, spot);
		color = mix(color, vec3(0.020, 0.018, 0.016), burnt * 0.92);
		float hole = (kind <= 2 || kind == 7) ? smoothstep(edge, edge + 0.004 + px * 0.004, spot) : 0.0;
		vec3 v = normalize(eye_way);
		vec2 under = at.xz + v.xz / max(-v.y, 0.25) * 2.2;
		vec2 beam = abs(fract(under / vec2(5.5, 7.3)) - 0.5);
		float steel = max(step(beam.x, 0.035), step(beam.y, 0.030));
		vec2 floor_at = at.xz + v.xz / max(-v.y, 0.25) * 9.0;
		vec3 inside = vec3(0.010) + 0.040 * texture(noise, floor_at * 0.06).r * texture(noise, floor_at * 0.5).r;
		color = mix(color, mix(inside, vec3(0.050, 0.040, 0.034), steel * (top ? 1.0 : 0.0)), hole);
		rough = mix(rough, 0.95, burnt);
		glow = (top ? 0.8 : 0.0) * hole * smoothstep(0.68, 0.78, texture(noise, floor_at * 0.021 + TIME * 0.004).r) * texture(noise, floor_at * 0.21 - TIME * 0.03).r;
	}
	// The same thin air as over the ground.
	float air = 1.0 - exp(-dist / 26000.0);
	ALBEDO = color * (1.0 - air);
	EMISSION = haze * air + vec3(0.75, 0.17, 0.02) * glow;
	ROUGHNESS = rough;
	SPECULAR = 0.3 * (1.0 - air);
}
