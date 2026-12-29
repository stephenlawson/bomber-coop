shader_type spatial;
// The B-29's sight picture: a ring of orange dots round one in the middle. The
// ring closes round a fighter's wings, which is how the computer got the range.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

uniform vec2 spread = vec2(0.1, 0.1);   // half the glass, in radians seen by the gunner
uniform float ring = 0.035;             // radians from the middle to the dots
uniform vec3 tint = vec3(0.010, 0.014, 0.012);

const float COUNT = 14.0;

void fragment() {
	vec2 p = (UV - 0.5) * 2.0 * spread;
	float px = fwidth(p.x);
	float size = max(0.0021, px);
	float turn = 6.28318 / COUNT;
	float a = (floor(atan(p.y, p.x) / turn) + 0.5) * turn;
	float away = min(length(p), distance(p, vec2(cos(a), sin(a)) * ring));
	// Solid dots with a dark edge, so they show against bright clouds too.
	float dot_ = 1.0 - smoothstep(size, size + px, away);
	float edge = 1.0 - smoothstep(size * 1.7, size * 1.7 + px * 1.5, away);
	ALBEDO = mix(tint, vec3(1.0, 0.33, 0.04) * 1.3, dot_);
	ALPHA = max(max(dot_, edge * 0.45), 0.10);
}
