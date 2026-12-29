shader_type spatial;
// The jagged edge of a bullet hole, bent into the cabin.
render_mode cull_disabled;

varying float tip;

void vertex() {
	tip = UV.y;
}

void fragment() {
	ALBEDO = mix(vec3(0.20, 0.20, 0.19), vec3(0.55, 0.55, 0.53), tip);
	METALLIC = 0.75;
	ROUGHNESS = 0.42;
}
