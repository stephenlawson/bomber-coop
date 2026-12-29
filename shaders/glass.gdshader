shader_type spatial;
// Window panes, seen from both sides.
render_mode cull_disabled, blend_mix, shadows_disabled, depth_draw_never;

uniform sampler2D glass_map : filter_linear_mipmap, repeat_enable;
uniform vec2 bare = vec2(0.0);       // no panes from here to here along the plane

varying float along;

void vertex() {
	along = VERTEX.z;
}

void fragment() {
	if (texture(glass_map, UV).r < 0.5 || along > bare.x && along < bare.y) {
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
}
