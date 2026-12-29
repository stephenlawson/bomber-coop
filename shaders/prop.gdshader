shader_type spatial;
// Vehicles, tents, huts and clutter. The color is painted into the corners of
// the mesh, and COLOR.a says what it is made of, in eighths: 0 paint, 1 metal,
// 2 canvas, 3 wood, 4 corrugated iron, 5 glass, 6 earth, 7 rubber.

// The dust in the air inside the plane (volumetric fog) must not cover these.
render_mode fog_disabled;

uniform sampler2D noise : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 haze : source_color = vec3(0.60, 0.68, 0.76);

varying vec3 at;
varying vec3 way;
varying float dist;
varying flat float seed;
varying vec3 view_x;
varying vec3 view_z;

void vertex() {
	at = VERTEX;
	way = NORMAL;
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
	if (kind != 6 && kind != 2) {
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
