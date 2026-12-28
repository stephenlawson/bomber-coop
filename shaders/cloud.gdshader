shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, cull_disabled, depth_draw_never;
// One slice of the cloud layer. Several stacked slices give it thickness.

uniform vec2 offset;        // position modulo 16384 m
uniform vec2 fine_offset;   // position modulo 2048 m
uniform float slice = 0.0;  // 0 at the bottom, 1 at the top
uniform float cover = 0.53;
uniform vec3 haze : source_color = vec3(0.62, 0.70, 0.78);
uniform sampler2D noise : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;

varying vec2 flat_pos;
varying vec3 view_pos;

void vertex() {
	flat_pos = VERTEX.xz;
	view_pos = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = (flat_pos + offset) / 16384.0;
	float base = texture(noise, uv).r * 0.62 + texture(noise, uv * 4.0).r * 0.38;
	float detail = texture(noise, (flat_pos + fine_offset) / 2048.0).r * 0.65
		+ texture(noise, (flat_pos + fine_offset) / 512.0).r * 0.35;
	float need = cover + slice * slice * 0.13 + (1.0 - slice) * 0.012;
	float body = base + (detail - 0.5) * 0.12;
	float alpha = smoothstep(need, need + 0.045, body);
	float dist = length(view_pos);
	vec3 color = mix(vec3(0.50, 0.55, 0.62), vec3(1.0, 0.98, 0.94), pow(slice, 0.7));
	color *= mix(0.90, 1.08, detail);
	float air = 1.0 - exp(-dist / 30000.0);
	ALBEDO = mix(color, haze, air);
	ALPHA = alpha * 0.45 * smoothstep(20.0, 160.0, dist) * (1.0 - smoothstep(45000.0, 70000.0, dist));
}
