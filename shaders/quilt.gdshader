shader_type spatial;
// The B-29's padded cloth on a flat wall that faces along the plane.

#include "res://shaders/quilt.gdshaderinc"

uniform vec3 paint : source_color = vec3(0.30, 0.34, 0.235);
uniform sampler2D grime : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float px = length(fwidth(at.xy));
	vec3 q = quilt(at.xy, px);
	float broad = texture(grime, at.xy * 0.45).r;
	float fine = texture(grime, at.xy * 5.0).r;
	vec2 lean = q.xy + (vec2(texture(grime, at.xy * 1.6).r, texture(grime, at.yx * 1.6 + 0.3).r) - 0.5) * 0.25;
	ALBEDO = paint * mix(0.78, 1.16, broad) * mix(0.90, 1.08, fine) * (1.0 - 0.42 * q.z);
	NORMAL = normalize(NORMAL - (VIEW_MATRIX * MODEL_MATRIX * vec4(lean, 0.0, 0.0)).xyz);
	ROUGHNESS = 0.93;
	SPECULAR = 0.25;
}
