shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

void fragment() {
	float across = max(0.0, 1.0 - abs(UV.x - 0.5) * 2.0);
	// Brightest at the front, fading along the tail.
	float along = pow(clamp(1.0 - UV.y, 0.0, 1.0), 1.6) * smoothstep(0.0, 0.04, UV.y);
	ALBEDO = COLOR.rgb * 3.0 * pow(across, 1.5) * along;
}
