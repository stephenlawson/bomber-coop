shader_type spatial;
// Palms, ferns and trees. COLOR.r says what a face is: 0 a feathered leaf cut
// out of a plain strip, 0.25 a spray of leaves from a picture (tools/draw_leaves.py),
// 0.5 the dark inside of a crown, 1 bark.
render_mode cull_disabled, fog_disabled;

uniform sampler2D noise : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D sprays : hint_default_black, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 haze : source_color = vec3(0.60, 0.68, 0.76);

varying float shade;
varying float dist;
varying vec3 at;

void vertex() {
	shade = fract(sin(float(INSTANCE_ID) * 12.99) * 43.7);
	at = VERTEX;
	VERTEX += vec3(sin(TIME * 1.3 + VERTEX.x + shade * 6.0), 0.0, cos(TIME * 1.1 + VERTEX.z + shade * 9.0)) * 0.05 * clamp((VERTEX.y - 5.0) * 0.6, 0.0, 2.0);
	dist = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
}

void fragment() {
	vec3 color;
	if (COLOR.r > 0.75) {
		float ring_ = texture(noise, vec2(at.x + at.z, at.y * 7.0) * 0.6).r;
		color = vec3(0.180, 0.156, 0.122) * mix(0.75, 1.3, ring_) * COLOR.g * 2.0;
	} else if (COLOR.r > 0.40) {
		float leaf = texture(noise, UV * 1.7 + shade).r;
		float big = texture(noise, UV * 0.4 + shade).r;
		color = mix(vec3(0.024, 0.048, 0.014), vec3(0.072, 0.108, 0.030), smoothstep(0.36, 0.66, leaf * 0.6 + big * 0.4)) * COLOR.g * 2.0;
		BACKLIGHT = vec3(0.03, 0.05, 0.01);
	} else if (COLOR.r > 0.10) {
		vec4 leaf = texture(sprays, UV);
		// Small copies of the picture blur the leaves away, so those are cut looser.
		vec2 px = fwidth(UV) * vec2(1024.0, 512.0);
		float small = clamp(log2(max(max(px.x, px.y), 1.0)) * 0.25, 0.0, 1.0);
		if (leaf.a < mix(0.45, 0.22, small)) {
			discard;
		}
		vec3 tone = mix(vec3(0.030, 0.066, 0.020), vec3(0.066, 0.102, 0.030), leaf.g * 0.6 + shade * 0.45);
		color = tone * (0.32 + leaf.r * 1.62) * COLOR.g * 2.0;
		color = mix(color, color * 1.5 + vec3(0.01, 0.012, 0.0), leaf.b * 0.35 * (1.0 - small));
		BACKLIGHT = vec3(0.09, 0.13, 0.02) * COLOR.g;
	} else {
		float side = abs(UV.x - 0.5) * 2.0;
		float slat = abs(fract(UV.y * 30.0 - side * 2.2) - 0.5) * 2.0;
		float px = fwidth(UV.y) * 30.0;
		// Feathers get narrower towards their own tips and the end of the leaf.
		float keep = mix(0.90, 0.30, side) * (1.0 - smoothstep(0.80, 1.0, UV.y) * 0.5);
		if (px < 0.9 ? (side > 0.07 && slat > keep) : side > 0.62) {
			discard;
		}
		color = mix(vec3(0.046, 0.092, 0.022), vec3(0.165, 0.215, 0.060), UV.y * 0.45 + shade * 0.45) * COLOR.g * 2.0;
		color = mix(color, vec3(0.160, 0.130, 0.050), 0.6 * (1.0 - smoothstep(0.05, 0.09, side)));
		color = mix(color, vec3(0.130, 0.092, 0.045), COLOR.b);       // dead leaves hang down
		BACKLIGHT = vec3(0.07, 0.11, 0.02) * (1.0 - COLOR.b);
	}
	// All but the palm leaves are lit by the round shape they belong to, whichever side shows.
	if (COLOR.r > 0.10 && !FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	float air = 1.0 - exp(-dist / 26000.0);
	ALBEDO = color * (1.0 - air);
	EMISSION = haze * air;
	bool spray = COLOR.r > 0.10 && COLOR.r < 0.40;
	ROUGHNESS = spray ? 0.80 : 0.62;
	SPECULAR = (spray ? 0.08 : 0.22) * (1.0 - air);
}
