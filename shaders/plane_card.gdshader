shader_type canvas_item;
// The outline of the plane on the crew's screen. The pictures come from
// tools/draw_plane_card.py: red where the plane is, green its lines, blue its shade.

uniform sampler2D card : filter_linear_mipmap;
uniform vec4 area;               // what the whole picture covers, in meters: left, top, wide, tall
uniform vec4 window;             // and what we show of it
uniform bool mirrored = false;
uniform bool from_above = true;
uniform vec3 torn = vec3(0.0);   // left wing, right wing, tail
uniform float tail_from = 10.0;
uniform float body = 1.4;        // half as wide as the cabin

vec3 hurt(float much) {
	vec3 whole = vec3(0.40, 0.47, 0.50);
	vec3 amber = vec3(0.88, 0.62, 0.18);
	vec3 red = vec3(0.86, 0.17, 0.10);
	return much < 0.45 ? mix(whole, amber, smoothstep(0.02, 0.45, much)) : mix(amber, red, smoothstep(0.45, 0.80, much));
}

void fragment() {
	vec2 at = window.xy + vec2(mirrored ? 1.0 - UV.x : UV.x, UV.y) * window.zw;
	vec3 look = texture(card, (at - area.xy) / area.zw).rgb;
	float along = from_above ? at.y : at.x;
	float much = torn.z * smoothstep(tail_from - 1.0, tail_from + 0.6, along);
	if (from_above) {
		much = max(much, (at.x < 0.0 ? torn.x : torn.y) * step(body, abs(at.x)) * step(along, tail_from - 1.0));
	}
	vec3 paint = hurt(much);
	vec3 color = mix(paint * (0.40 + 0.55 * look.b), mix(paint, vec3(1.0), 0.45), look.g);
	COLOR = vec4(color, max(look.r * 0.90, look.g * 0.85));
}
