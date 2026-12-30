shader_type spatial;
// Varnished plywood. The grain runs along one axis of the plane.

uniform vec3 paint : source_color = vec3(0.42, 0.26, 0.12);
uniform vec3 squeeze = vec3(1.0, 1.0, 0.05);      // small where the grain runs along
uniform float worn = 0.5;
uniform sampler2D grime : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 at;
varying vec3 way;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	way = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

float three_way(vec3 p, vec3 w) {
	return texture(grime, p.zy).r * w.x + texture(grime, p.xz).r * w.y + texture(grime, p.xy).r * w.z;
}

void fragment() {
	vec3 w = pow(abs(normalize(way)), vec3(4.0));
	w /= w.x + w.y + w.z;
	float broad = three_way(at * 0.5, w);
	float wave = three_way(at * squeeze * 1.3 + 2.1, w);
	float line = three_way(at * squeeze * 7.0 + 5.3, w);
	float rings = 0.5 + 0.5 * sin(wave * 46.0);
	vec3 color = paint * mix(0.72, 1.22, broad) * mix(0.78, 1.10, rings * 0.6 + line * 0.5);
	float bald = smoothstep(0.56, 0.72, broad * 0.6 + line * 0.5) * worn;      // where boots took the varnish off
	color = mix(color, vec3(dot(color, vec3(0.4))) + color * 0.55, bald * 0.6);
	ALBEDO = color;
	ROUGHNESS = mix(0.42, 0.85, bald) + (line - 0.5) * 0.12;
	SPECULAR = 0.4;
}
