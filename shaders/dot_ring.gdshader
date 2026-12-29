shader_type spatial;
// The B-29's sight picture: a ring of orange dots round one in the middle. The
// ring closes round a fighter's wings, which is how the computer got the range.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_add;

uniform vec2 spread = vec2(0.1, 0.1);   // half the glass, in radians seen by the gunner
uniform float ring = 0.035;             // radians from the middle to the dots
uniform vec3 tint = vec3(0.010, 0.014, 0.012);

const float COUNT = 14.0;

void fragment() {
	vec2 p = (UV - 0.5) * 2.0 * spread;
	float px = fwidth(p.x);
	float size = max(0.0019, px * 0.9);
	float turn = 6.28318 / COUNT;
	float a = (floor(atan(p.y, p.x) / turn) + 0.5) * turn;
	float away = min(length(p), distance(p, vec2(cos(a), sin(a)) * ring));
	ALBEDO = vec3(1.0, 0.46, 0.12) * (1.0 - smoothstep(size, size + px * 1.2, away)) * 1.5 + tint;
}
