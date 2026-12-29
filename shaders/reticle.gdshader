shader_type spatial;
// The glowing ring on a gunner's sight glass.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_add;

uniform vec3 tint = vec3(0.012, 0.016, 0.014);   // the glass itself

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float px = fwidth(r);
	float ring = 1.0 - smoothstep(0.012, 0.012 + px * 1.5, abs(r - 0.62));
	float dot_ = 1.0 - smoothstep(0.03, 0.03 + px * 1.5, r);
	ALBEDO = vec3(1.0, 0.50, 0.16) * max(ring, dot_) * 0.9 + tint;
}
