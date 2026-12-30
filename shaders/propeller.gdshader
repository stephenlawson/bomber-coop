shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled;

uniform float blades = 3.0;

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float a = atan(p.y, p.x) + TIME * 3.1;
	float ghost = 0.55 + 0.45 * pow(abs(cos(a * blades * 0.5)), 3.0);
	ALBEDO = mix(vec3(0.03), vec3(0.55, 0.42, 0.05), smoothstep(0.93, 0.95, r));
	ROUGHNESS = 0.6;
	ALPHA = (1.0 - smoothstep(0.985, 1.0, r)) * smoothstep(0.05, 0.12, r) * 0.17 * ghost;
}
