shader_type canvas_item;
// The view of someone who is hurt.
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float weak = 0.0;      // 0 is well, 1 is about to pass out
uniform float dark = 0.0;      // 1 is unconscious
uniform float hit = 0.0;       // just now
uniform float beat = 0.0;

void fragment() {
	vec2 off = SCREEN_UV - 0.5;
	float edge = length(off * vec2(1.05, 1.25)) * 1.45;
	float blur = 2.6 * weak * smoothstep(0.35, 1.0, edge) + 1.2 * hit + 4.0 * dark;
	vec3 c = textureLod(screen, SCREEN_UV, blur).rgb;
	float gray = dot(c, vec3(0.30, 0.59, 0.11));
	c = mix(c, vec3(gray), clamp(weak * 0.8 + dark, 0.0, 1.0));
	float close = smoothstep(1.15 - 0.62 * weak - 0.10 * beat * weak, 1.45 - 0.35 * weak, edge + 0.12);
	c = mix(c, vec3(0.035, 0.004, 0.003), close * min(1.0, weak * 1.6));
	float ring = smoothstep(0.25, 1.05, edge);
	c = mix(c, vec3(0.20, 0.012, 0.008), ring * hit * 0.75);
	// Out cold: only a dim blur in the middle.
	c *= 1.0 - dark * (0.90 + 0.10 * smoothstep(0.0, 0.7, edge));
	COLOR = vec4(c, 1.0);
}
