shader_type spatial;
// A bomber standing on the field. The same skin as airframe.gdshader, but its
// windows are dark glass, because there is nothing inside to see.
render_mode cull_back, fog_disabled;

uniform sampler2D color_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D glass_map : filter_linear_mipmap, repeat_enable;
uniform sampler2D tail_map : filter_linear, repeat_disable;
uniform sampler2D noise : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec3 haze : source_color = vec3(0.60, 0.68, 0.76);
uniform bool windows = false;
uniform bool all_glass = false;

varying vec3 at;
varying float dist;

bool is_open(vec3 p) {
	if (p.z > 13.0) {
		vec3 way = p - vec3(0.0, 0.87, 14.05);
		vec2 seen = vec2(atan(way.x, way.z) / TAU + 0.5, 0.5 - atan(way.y, length(way.xz)) / PI);
		return textureLod(tail_map, seen, 0.0).r > 0.5;
	}
	vec2 spot = vec2((p.z + 15.0) / 21.0, atan(p.x, p.y + 0.22) / TAU + 0.5);
	return spot.x < 1.0 && textureLod(glass_map, spot, 0.0).r > 0.5;
}

void vertex() {
	at = VERTEX;
	dist = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
}

void fragment() {
	vec4 surface = texture(rough_map, UV);
	vec3 color = texture(color_map, UV).rgb;
	float rough = surface.g;
	float metal = surface.b;
	float grime = texture(noise, at.xz * 0.11 + at.y * 0.07).r;
	color *= mix(0.80, 1.10, grime);
	rough = clamp(rough + (grime - 0.5) * 0.25, 0.05, 1.0);
	if (all_glass || (windows && is_open(at))) {
		color = vec3(0.020, 0.026, 0.026) * mix(0.6, 1.6, grime);
		rough = 0.08;
		metal = 0.0;
		SPECULAR = 0.8;
	} else {
		NORMAL_MAP = texture(normal_map, UV).rgb;
	}
	float air = 1.0 - exp(-dist / 26000.0);
	ALBEDO = color * (1.0 - air);
	EMISSION = haze * air;
	ROUGHNESS = rough;
	METALLIC = metal;
}
