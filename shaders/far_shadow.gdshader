shader_type spatial;
// Shadows of buildings and trees, drawn flat on the ground. They take over
// where the real ones, which only reach a short way, fade out. The stencil
// keeps two that overlap from being twice as dark.
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled;
stencil_mode read, write, compare_not_equal, 1;

uniform float reach = 45.0;      // how far real shadows go
uniform bool round_spot = false; // a blob from a tree or a tent, not an outline

varying float away;
varying float dist;

void vertex() {
	vec3 seen = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	away = -seen.z;
	dist = length(seen);
}

void fragment() {
	float there = smoothstep(reach * 0.8, reach, away);
	if (there < 0.02 || (round_spot && length(UV - 0.5) > 0.5)) {
		discard;
	}
	ALBEDO = vec3(0.02, 0.03, 0.04);
	ALPHA = 0.54 * there * exp(-dist / 26000.0);
}
