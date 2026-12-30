shader_type spatial;
// Window panes, seen from both sides.
render_mode cull_disabled, blend_mix, shadows_disabled, depth_draw_never;

#include "res://shaders/cracks.gdshaderinc"

uniform sampler2D glass_map : filter_linear_mipmap, repeat_enable;
uniform vec2 bare = vec2(0.0);       // no panes from here to here along the plane

varying float along;
varying vec3 own_at;
varying vec3 own_way;

void vertex() {
	along = VERTEX.z;
	own_at = VERTEX;
	own_way = NORMAL;
}

void fragment() {
	if (texture(glass_map, UV).r < 0.5 || along > bare.x && along < bare.y) {
		discard;
	}
	vec2 shot = broken(own_at, normalize(own_way), max(length(fwidth(own_at)), 0.00001));
	if (shot.y > 0.5) {
		discard;
	}
	float edge = pow(clamp(1.0 - abs(dot(NORMAL, VIEW)), 0.0, 1.0), 3.0);
	ROUGHNESS = 0.06;
	SPECULAR = 0.6;
	if (FRONT_FACING) {
		// From outside, a bright day makes the windows look dark.
		ALBEDO = vec3(0.05, 0.065, 0.07);
		ALPHA = mix(0.24, 0.75, edge);
	} else {
		ALBEDO = vec3(0.60, 0.68, 0.66);
		ALPHA = mix(0.04, 0.25, edge);
	}
	ALBEDO = mix(ALBEDO, vec3(0.74, 0.78, 0.78), shot.x);
	ROUGHNESS = mix(ROUGHNESS, 0.6, shot.x);
	ALPHA = max(ALPHA, shot.x * 0.9);
	EMISSION = vec3(0.16, 0.19, 0.21) * shot.x;      // cracks catch the light from both sides
}
