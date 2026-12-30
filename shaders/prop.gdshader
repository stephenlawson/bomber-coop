shader_type spatial;
// Vehicles, tents, huts and clutter. The color is painted into the corners of
// the mesh, and COLOR.a says what it is made of, in eighths: 0 paint, 1 metal,
// 2 canvas, 3 wood, 4 corrugated iron, 5 glass, 6 earth, 7 rubber.
// Jeeps and trucks also have UV (tools/build_vehicles.py): x is how little light gets to
// a corner, y how dirty it is, or below zero how worn. It is 0, 0 on everything else.

// The dust in the air inside the plane (volumetric fog) must not cover these.
render_mode fog_disabled;

uniform sampler2D noise : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 haze : source_color = vec3(0.60, 0.68, 0.76);

varying vec3 at;
varying vec3 way;
varying float dist;
varying flat float seed;
varying vec2 grime;
varying vec3 view_x;
varying vec3 view_z;

void vertex() {
	at = VERTEX;
	way = NORMAL;
	grime = UV;
	view_x = normalize((MODELVIEW_MATRIX * vec4(1.0, 0.0, 0.0, 0.0)).xyz);
	view_z = normalize((MODELVIEW_MATRIX * vec4(0.0, 0.0, 1.0, 0.0)).xyz);
	seed = fract(float(INSTANCE_ID) * 0.6180339);
	dist = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
}

void fragment() {
	vec3 n = normalize(way);
	int kind = int(COLOR.a * 8.0 + 0.5);
	bool ends = abs(n.z) > 0.6;
	float along = ends ? at.x : at.z;
	float across = abs(n.y) > 0.7 ? at.x : at.y;
	vec2 uv = vec2(along, across);
	float px = fwidth(along) + 0.0005;
	float broad = texture(noise, uv * 0.045 + seed).r;
	float fine = texture(noise, uv * 0.55 + seed * 3.0).r;
	vec3 color = COLOR.rgb;
	float rough = 0.62;
	float metal = 0.0;
	float shine = 0.35;
	float dust = smoothstep(0.28, 0.78, broad * 0.5 + fine * 0.5);
	if (kind == 1) {
		metal = 0.75;
		rough = mix(0.32, 0.55, fine);
	} else if (kind == 2) {
		// Canvas: a coarse weave, stains and faded patches.
		color *= mix(0.72, 1.25, broad) * mix(0.88, 1.10, fine);
		rough = 0.95;
		shine = 0.08;
	} else if (kind == 3) {
		float grain = texture(noise, vec2(uv.x * 0.07, uv.y * 1.9) + seed).r;
		color *= mix(0.60, 1.35, grain) * mix(0.8, 1.15, broad);
		rough = 0.88;
		shine = 0.12;
	} else if (kind == 4) {
		float wave = 1.0 - smoothstep(0.02, 0.09, px);
		float slope = cos(along * 41.0) * 0.55 * wave;
		NORMAL = normalize(NORMAL + (ends ? view_x : view_z) * slope);
		float sheet = step(0.975, fract(along / 1.22)) * (1.0 - smoothstep(0.04, 0.4, px));
		color *= 1.0 - 0.25 * sheet;
		float rust = smoothstep(0.50, 0.70, texture(noise, vec2(along * 0.11, across * 0.02) + seed).r * 0.6 + fine * 0.4);
		color = mix(color, vec3(0.17, 0.085, 0.042), rust * 0.6);
		color *= mix(0.78, 1.2, broad);
		rough = 0.55;
	} else if (kind == 5) {
		color *= mix(0.6, 1.4, fine);
		rough = 0.08;
		shine = 0.7;
		dust *= 0.3;
	} else if (kind == 6) {
		color *= mix(0.62, 1.35, fine) * mix(0.8, 1.2, broad);
		rough = 1.0;
		shine = 0.03;
	} else if (kind == 7) {
		rough = 0.85;
		shine = 0.15;
	}
	if (grime.y != 0.0) {
		float grit = texture(noise, vec2(along, across) * 2.3 + seed).r;
		float runs = texture(noise, vec2(along * 1.7, across * 0.10) + seed * 2.0).r;
		if (kind == 0) {
			// Olive drab bleaches on top, and rain leaves runs down the sides.
			color *= mix(0.90, 1.10, broad) * mix(0.93, 1.07, grit);
			color = mix(color, vec3(dot(color, vec3(0.34))) * vec3(1.12, 1.08, 0.88), 0.22 * max(n.y, 0.0));
			color *= 1.0 + 0.12 * max(n.y, 0.0) - 0.14 * smoothstep(0.50, 0.75, runs) * (1.0 - abs(n.y));
			rough = mix(0.58, 0.74, fine);
			shine = 0.30;
		}
		float mud = max(grime.y, 0.0);
		float cover = clamp(mud * (0.55 + 0.35 * fine + 0.35 * grit) + 0.12 * max(n.y, 0.0) * fine, 0.0, 0.8);
		color = mix(color, vec3(0.150, 0.128, 0.094), cover * (kind == 5 ? 0.3 : kind == 7 ? 0.5 : 0.75));
		rough = mix(rough, 0.95, cover);
		shine = mix(shine, 0.10, cover);
		metal *= 1.0 - cover;
		float bare = smoothstep(0.62, 0.70, grit * 0.55 + fine * 0.30 + max(-grime.y, 0.0) * 0.30) * step(grime.y, 0.0);
		color = mix(color, vec3(0.085, 0.070, 0.055), bare * 0.8);
		AO = 1.0 - grime.x;
		AO_LIGHT_AFFECT = 0.35;
	} else if (kind != 6 && kind != 2) {
		// Pale coral dust, thickest low down and on top of things.
		float low = 1.0 - smoothstep(0.1, 1.3, at.y);
		float lies = max(n.y, 0.0) * 0.30 * (1.0 - smoothstep(2.5, 5.0, at.y));
		color = mix(color, vec3(0.30, 0.265, 0.20), clamp(dust * (0.16 + 0.30 * low + lies), 0.0, 0.6));
		rough = mix(rough, 0.9, dust * 0.5);
	}
	float air = 1.0 - exp(-dist / 26000.0);
	ALBEDO = color * (1.0 - air);
	EMISSION = haze * air;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = shine * (1.0 - air);
}
