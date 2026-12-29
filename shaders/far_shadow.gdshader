shader_type spatial;
// Shadows of buildings, drawn flat on the ground. They take over where the
// real ones, which only reach a short way, end.
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled;

varying float dist;

void vertex() {
	dist = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
}

void fragment() {
	ALBEDO = vec3(0.02, 0.03, 0.04);
	ALPHA = 0.52 * smoothstep(170.0, 225.0, dist) * exp(-dist / 26000.0);
}
