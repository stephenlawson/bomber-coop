shader_type spatial;
// Instrument face: black dial, pale ticks, needle. Value 0 to 1 sweeps the dial.

uniform float value = 0.0;
uniform float sweep = 300.0;    // degrees used by the scale
uniform float ticks = 10.0;
uniform bool horizon = false;   // draw an artificial horizon instead
uniform float bank = 0.0;
uniform float pitch = 0.0;

float line(float d, float w) {
	float px = fwidth(d);
	return 1.0 - smoothstep(w, w + px * 1.5, abs(d));
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	p.y = -p.y;
	float r = length(p);
	if (r > 1.0) { discard; }
	vec3 pale = vec3(0.80, 0.83, 0.66);
	vec3 color = vec3(0.012);
	float glow = 0.0;
	if (horizon) {
		vec2 q = mat2(vec2(cos(bank), sin(bank)), vec2(-sin(bank), cos(bank))) * p;
		q.y += pitch * 1.6;
		color = q.y > 0.0 ? vec3(0.10, 0.17, 0.24) : vec3(0.10, 0.07, 0.04);
		glow = max(glow, line(q.y, 0.018));
		glow = max(glow, line(p.y, 0.022) * step(0.22, abs(p.x)) * step(abs(p.x), 0.55));
	} else {
		float a = atan(p.x, p.y);
		float half_sweep = radians(sweep) * 0.5;
		float along = (a + half_sweep) / (half_sweep * 2.0);
		if (along > -0.01 && along < 1.01) {
			float t = along * ticks;
			float major = line((fract(t + 0.5) - 0.5) / ticks * half_sweep * 2.0 * r, 0.016);
			glow = max(glow, major * step(0.70, r) * step(r, 0.90));
			float m = t * 5.0;
			float minor = line((fract(m + 0.5) - 0.5) / (ticks * 5.0) * half_sweep * 2.0 * r, 0.007);
			glow = max(glow, minor * step(0.80, r) * step(r, 0.90));
		}
		float na = -half_sweep + clamp(value, 0.0, 1.0) * half_sweep * 2.0;
		vec2 dir = vec2(sin(na), cos(na));
		float side = p.x * dir.y - p.y * dir.x;
		float fwd = dot(p, dir);
		glow = max(glow, line(side, 0.028 * (1.0 - fwd * 0.7)) * step(-0.16, fwd) * step(fwd, 0.78));
		glow = max(glow, 1.0 - smoothstep(0.075, 0.085, r));
	}
	float rim = smoothstep(0.92, 0.95, r);
	color = mix(mix(color, pale, glow), vec3(0.05), rim);
	ALBEDO = color;
	EMISSION = pale * glow * 0.10 * (1.0 - rim);
	ROUGHNESS = mix(0.35, 0.6, rim);
}
