shader_type spatial;
// A scorched patch on whatever is inside this box. Much cheaper than a Decal,
// which costs something for every pixel on the screen.
render_mode unshaded, blend_mix, cull_front, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;
#include "res://shaders/outside_only.gdshaderinc"

uniform sampler2D depth : hint_depth_texture, repeat_disable, filter_nearest;
varying flat mat4 to_box;

void vertex() {
	to_box = inverse(MODEL_MATRIX);
	// The inner and the outer skin are too close together to tell apart here,
	// so from outside there is no patch at all.
	if (!in_the_cabin(INV_VIEW_MATRIX[3].xyz)) {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	vec4 there = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth, SCREEN_UV).r, 1.0);
	vec3 world = (INV_VIEW_MATRIX * vec4(there.xyz / there.w, 1.0)).xyz;
	vec3 p = (to_box * vec4(world, 1.0)).xyz * 2.0;
	if (any(greaterThan(abs(p), vec3(1.0)))) {
		discard;
	}
	float a = atan(p.z, p.x);
	float r = length(p.xz) * (1.0 + 0.10 * sin(a * 3.0 + 2.0) + 0.07 * sin(a * 7.0));
	ALBEDO = vec3(0.010, 0.008, 0.006);
	ALPHA = 0.90 * (1.0 - smoothstep(0.20, 0.95, r)) * (1.0 - smoothstep(0.35, 1.0, abs(p.y)));
}
