shader_type spatial;
// The B-29's sight picture: a ring of amber dots round one in the middle. The ring
// closes round a fighter's wings, which is how the computer got the range. Above it
// is the dial for the wing span, set to the 40 feet of a Zero.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

uniform vec2 spread = vec2(0.1, 0.1);   // half the glass, in radians seen by the gunner
uniform float ring = 0.035;             // radians from the middle to the dots
uniform vec3 tint = vec3(0.010, 0.014, 0.012);

const float COUNT = 12.0;

float line(vec2 p, vec2 a, vec2 b) {
	vec2 q = p - a;
	vec2 d = b - a;
	return length(q - d * clamp(dot(q, d) / dot(d, d), 0.0, 1.0));
}

// Distance to a digit 1 high and 0.6 wide, with its lower left corner at 0. Cut like a stencil.
float four(vec2 p) {
	return min(line(p, vec2(0.40, 0.0), vec2(0.40, 1.0)), min(line(p, vec2(0.36, 0.98), vec2(0.02, 0.32)), line(p, vec2(0.02, 0.28), vec2(0.60, 0.28))));
}

float five(vec2 p) {
	float d = min(line(p, vec2(0.10, 0.98), vec2(0.54, 0.98)), line(p, vec2(0.10, 0.98), vec2(0.06, 0.56)));
	d = min(d, min(line(p, vec2(0.06, 0.56), vec2(0.36, 0.62)), line(p, vec2(0.36, 0.62), vec2(0.56, 0.44))));
	d = min(d, min(line(p, vec2(0.56, 0.44), vec2(0.54, 0.16)), line(p, vec2(0.54, 0.16), vec2(0.34, 0.0))));
	return min(d, line(p, vec2(0.34, 0.0), vec2(0.04, 0.06)));
}

float zero(vec2 p) {
	vec2 q = (p - vec2(0.30, 0.5));
	q.y = max(abs(q.y) - 0.22, 0.0) * sign(q.y);
	float d = abs(length(q) - 0.27);
	return max(d, 0.10 - abs(p.x - 0.30));
}

// The dial, tilted round a middle well below it.
float dial(vec2 p, float at, float tall) {
	const float FAR = 0.16;              // radians down to the middle of the dial
	float d = line(p, vec2(0.0, at + tall * 1.25), vec2(0.0, at + tall * 1.75)) - tall * 0.05;
	vec2 q = p - vec2(0.0, at - FAR);
	float a = atan(q.x, q.y);
	float r = length(q) - FAR;
	for (int i = -2; i <= 3; i++) {
		float x = a - float(i) * tall * 0.80 / FAR;
		d = min(d, length(vec2(x * FAR, r - tall * 0.72)));
	}
	vec2 u = vec2(a * FAR, r + tall * 0.55) / tall;
	d = min(d, four(u - vec2(-0.70, 0.0)) * tall);
	d = min(d, zero(u - vec2(0.02, 0.0)) * tall);
	d = min(d, five(u - vec2(-1.90, 0.0)) * tall);
	return min(d, five(u - vec2(1.20, 0.0)) * tall);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0 * spread * vec2(1.0, -1.0);
	float px = fwidth(p.x);
	float size = max(0.0021, px);
	float turn = 6.28318 / COUNT;
	float a = floor(atan(p.y, p.x) / turn + 0.5) * turn;
	float away = min(length(p), distance(p, vec2(cos(a), sin(a)) * ring));
	// Solid dots with a dark edge, so they show against bright clouds too.
	float dot_ = 1.0 - smoothstep(size, size + px, away);
	float edge = 1.0 - smoothstep(size * 1.7, size * 1.7 + px * 1.5, away);
	float tall = max(0.0115, px * 9.0);
	float mark = dial(p, spread.y * 0.70, tall);
	float thin = max(tall * 0.085, px * 0.6);
	dot_ = max(dot_, 1.0 - smoothstep(thin, thin + px, mark));
	edge = max(edge, 1.0 - smoothstep(thin * 2.0, thin * 2.0 + px * 1.5, mark));
	ALBEDO = mix(tint, vec3(1.0, 0.50, 0.05) * 1.3, dot_);
	ALPHA = max(max(dot_, edge * 0.45), 0.08);
}
