shader_type spatial;
// Clear domes and panes that are real shapes, not cut from the skin. The plane
// never moves, so the camera's place tells us which side we are looking from.
render_mode cull_back, blend_mix, shadows_disabled, depth_draw_never;

uniform float middle = -0.22;   // height of the center line
uniform float radius = 1.72;
uniform float nose = -15.3;

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD;
	bool inside = length(vec2(eye.x, eye.y - middle)) < radius && eye.z > nose && eye.z < 15.0;
	float edge = pow(clamp(1.0 - abs(dot(NORMAL, VIEW)), 0.0, 1.0), 3.0);
	ROUGHNESS = 0.06;
	SPECULAR = 0.6;
	ALBEDO = inside ? vec3(0.60, 0.68, 0.66) : vec3(0.05, 0.065, 0.07);
	ALPHA = inside ? mix(0.03, 0.14, edge) : mix(0.35, 0.80, edge);
}
