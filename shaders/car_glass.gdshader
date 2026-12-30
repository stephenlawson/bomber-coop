shader_type spatial;
// The clear windows of jeeps and trucks: a little dusty, and full of sky at a low angle.
render_mode cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

varying vec3 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	float edge = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 3.0);
	ALBEDO = vec3(0.20, 0.20, 0.17);
	METALLIC = 0.0;
	SPECULAR = 0.8;
	ROUGHNESS = 0.05;
	ALPHA = mix(0.17, 0.75, edge);
}
