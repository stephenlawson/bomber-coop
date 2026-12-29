shader_type spatial;
// Factory halls, sheds, huts and tanks. COLOR.r says what a face is: 0 wall,
// 0.25 roof, 0.5 glass, 0.75 brick, 1 concrete. Sizes are in meters.

uniform sampler2D noise : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 wall : source_color = vec3(0.40, 0.39, 0.35);
uniform vec3 roof : source_color = vec3(0.34, 0.33, 0.31);
uniform vec3 haze : source_color = vec3(0.60, 0.68, 0.76);
instance uniform float harm = 0.0;       // 0 is new, 1 is burnt black
instance uniform float shift = 0.0;      // so no two look the same

varying vec3 at;
varying vec3 way;
varying float dist;

void vertex() {
	at = VERTEX;
	way = NORMAL;
	dist = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
}

void fragment() {
	vec3 n = normalize(way);
	float along = abs(n.x) > abs(n.z) ? at.z : at.x;
	vec2 flat_uv = abs(n.y) > 0.6 ? at.xz : vec2(along, at.y);
	float broad = texture(noise, flat_uv * 0.011 + shift).r;
	float fine = texture(noise, flat_uv * 0.13 + shift).r;
	float px = fwidth(along) + fwidth(at.y) * 0.3 + 0.001;
	int kind = int(COLOR.r * 4.0 + 0.5);
	vec3 color = wall;
	float rough = 0.85;
	float metal = 0.0;
	if (kind <= 1) {
		color = kind == 0 ? wall : roof;
		// Corrugated iron, in sheets, with rust running down.
		float wave = sin(along * 26.0) * (1.0 - smoothstep(0.03, 0.12, px));
		color *= 1.0 + wave * 0.10;
		float sheet = step(0.97, fract(along / 2.4)) + step(0.985, fract(at.y / 3.1 + at.z * (kind == 1 ? 0.32 : 0.0)));
		color *= 1.0 - 0.18 * min(sheet, 1.0) * (1.0 - smoothstep(0.1, 0.8, px));
		float rust = smoothstep(0.50, 0.72, texture(noise, vec2(flat_uv.x * 0.09, flat_uv.y * 0.012) + shift).r * 0.6 + broad * 0.4);
		color = mix(color, vec3(0.20, 0.095, 0.045), rust * 0.75);
		color *= mix(0.72, 1.2, broad) * mix(0.9, 1.1, fine);
		rough = 0.62;
		if (kind == 0) {
			// A band of dirty windows, and dirt along the bottom.
			vec2 pane = vec2(fract(along / 1.6), fract((at.y - 1.4) / 1.3));
			float row = step(1.4, mod(at.y, 7.0)) * step(mod(at.y, 7.0), 4.0) * step(at.y, 13.0) * step(0.12, fract(along / 9.6));
			float glass = row * step(0.07, pane.x) * step(pane.x, 0.93) * step(0.06, pane.y) * step(pane.y, 0.94);
			glass = mix(glass, row * 0.8, smoothstep(0.1, 0.6, px));
			color = mix(color, vec3(0.035, 0.045, 0.050) * mix(0.6, 2.2, step(0.62, fract(sin(floor(along / 1.6) * 12.9 + floor(at.y / 1.3) * 78.2) * 43.7))), glass);
			rough = mix(rough, 0.15, glass);
			color *= mix(0.55, 1.0, smoothstep(0.0, 1.6, at.y));
		}
	} else if (kind == 2) {
		vec2 pane = fract(vec2(along / 1.2, at.y / 1.0));
		float bar = step(pane.x, 0.08) + step(pane.y, 0.08);
		color = mix(vec3(0.05, 0.065, 0.07), vec3(0.20, 0.20, 0.18), min(bar, 1.0) * (1.0 - smoothstep(0.1, 0.6, px)));
		color *= mix(0.7, 1.6, fine);
		rough = 0.18;
	} else if (kind == 3) {
		vec2 brick = vec2(along / 0.24 + 0.5 * step(0.5, fract(at.y / 0.16)), at.y / 0.08);
		float mortar = step(fract(brick.x), 0.08) + step(fract(brick.y), 0.14);
		color = vec3(0.215, 0.105, 0.070) * mix(0.75, 1.25, fine);
		color = mix(color, vec3(0.27, 0.24, 0.21), min(mortar, 1.0) * 0.5 * (1.0 - smoothstep(0.01, 0.05, px)));
		color *= mix(0.75, 1.15, broad) * mix(1.0, 0.45, smoothstep(30.0, 62.0, at.y));
	} else {
		color = vec3(0.34, 0.33, 0.30) * mix(0.7, 1.2, broad) * mix(0.88, 1.1, fine);
	}
	float black = clamp(harm * 1.3 - 0.3 * fine, 0.0, 1.0);
	color = mix(color, vec3(0.022, 0.020, 0.018), black);
	// The same thin air as over the ground.
	float air = 1.0 - exp(-dist / 26000.0);
	ALBEDO = color * (1.0 - air);
	EMISSION = haze * air;
	ROUGHNESS = mix(rough, 0.95, black);
	METALLIC = metal;
	SPECULAR = 0.3 * (1.0 - air);
}
