shader_type spatial;
// Palm leaves: feathers cut out of a plain strip.
render_mode cull_disabled;

varying float shade;

void vertex() {
	shade = fract(sin(float(INSTANCE_ID) * 12.99) * 43.7);
	VERTEX += vec3(sin(TIME * 1.3 + VERTEX.x + shade * 6.0), 0.0, cos(TIME * 1.1 + VERTEX.z + shade * 9.0)) * 0.06 * clamp(VERTEX.y - 5.0, 0.0, 3.0);
}

void fragment() {
	float side = abs(UV.x - 0.5) * 2.0;
	float slat = abs(fract(UV.y * 26.0 - side * 1.6) - 0.5) * 2.0;
	float px = fwidth(UV.y) * 26.0;
	if (px < 1.0 && side > 0.09 && slat > 0.72 + 0.2 * (1.0 - side)) {
		discard;
	}
	ALBEDO = mix(vec3(0.040, 0.085, 0.020), vec3(0.120, 0.160, 0.045), UV.y * 0.6 + shade * 0.4) * (px < 1.0 ? 1.0 : 0.8);
	BACKLIGHT = vec3(0.10, 0.16, 0.03);
	ROUGHNESS = 0.6;
	SPECULAR = 0.25;
}
