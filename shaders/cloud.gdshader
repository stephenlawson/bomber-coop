shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, cull_disabled, depth_draw_never;
// One slice of the cloud layer. Several stacked slices give it thickness.

#include "res://shaders/air.gdshaderinc"

uniform float height = 1000.0;      // of the plane
uniform vec3 clear_sky = vec3(0.0); // x, z, meters without clouds
uniform vec2 offset;        // position modulo 16384 m
uniform vec2 fine_offset;   // position modulo 2048 m
uniform float slice = 0.0;  // 0 at the bottom, 1 at the top
uniform float cover = 0.53;
uniform vec3 haze : source_color = vec3(0.62, 0.70, 0.78);
uniform sampler2D noise : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;

varying vec2 flat_pos;
varying vec3 view_pos;
varying vec3 way;            // from the eye, in the same axes as flat_pos
uniform float apart = 24.7; // meters between slices

void vertex() {
	flat_pos = VERTEX.xz;
	way = VERTEX - (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	view_pos = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Every pixel looks at the layers at a slightly different height, so their
	// edges melt together instead of showing as steps.
	float dither = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))) - 0.5;
	vec2 lean = way.xz / (abs(way.y) + 1.0) * sign(way.y);
	vec2 shifted = flat_pos + lean * min(1.0, 260.0 / (apart * length(lean) + 0.01)) * dither * apart;
	float level = clamp(slice + dither / 15.0, 0.0, 1.0);
	vec2 uv = (shifted + offset) / 16384.0;
	float base = texture(noise, uv).r * 0.62 + texture(noise, uv * 4.0).r * 0.38;
	// The fine detail drifts with height, which rounds the cloud into lumps.
	vec2 fine_uv = shifted + fine_offset;
	float detail = texture(noise, fine_uv / 2048.0 + level * vec2(0.09, 0.05)).r * 0.6
		+ texture(noise, fine_uv / 512.0 - level * vec2(0.17, 0.23)).r * 0.4;
	float round_ = (level - 0.22) / 0.78;
	float need = cover + (level > 0.22 ? round_ * round_ * 0.14 : (0.22 - level) * 0.10);
	float body = base + (detail - 0.5) * 0.17;
	if (clear_sky.z > 0.0) {
		body -= 0.30 * (1.0 - smoothstep(clear_sky.z * 0.55, clear_sky.z, distance(shifted, clear_sky.xy)));
	}
	float alpha = smoothstep(need, need + 0.055, body);
	float dist = length(view_pos);
	vec3 color = mix(vec3(0.50, 0.55, 0.62), vec3(1.0, 0.98, 0.94), pow(level, 0.7));
	color *= mix(0.90, 1.08, detail);
	float air = mix(1.0 - exp(-dist / 30000.0), haze_between(dist, height), smoothstep(2200.0, 5000.0, height));
	ALBEDO = mix(color, haze, air);
	ALPHA = alpha * 0.45 * smoothstep(20.0, 160.0, dist) * (1.0 - smoothstep(45000.0, 70000.0, dist));
}
