shader_type spatial;
// The clear blisters at the B-29's side windows. Nearly nothing from inside, with
// a sheen where the glass curves away. From outside they mirror the sky.
render_mode cull_disabled, blend_mix, shadows_disabled, depth_draw_never;

uniform float middle = -0.22;   // height of the center line
uniform float radius = 1.38;

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD;
	bool inside = length(vec2(eye.x, eye.y - middle)) < radius;
	float edge = pow(clamp(1.0 - abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.5);
	ROUGHNESS = 0.05;
	SPECULAR = inside ? 0.5 : 0.8;
	// UV.y is 1 at the frame, where the edge of the plastic shows.
	float rim = smoothstep(0.93, 1.0, UV.y);
	ALBEDO = inside ? mix(vec3(0.60, 0.68, 0.66), vec3(0.20, 0.25, 0.23), rim) : vec3(0.05, 0.065, 0.07);
	ALPHA = inside ? mix(0.015, 0.22, edge) + rim * 0.25 : mix(0.24, 0.85, pow(edge, 0.6));
}
