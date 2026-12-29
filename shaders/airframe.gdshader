shader_type spatial;
// The bomber's painted skin. Windows are cut out here and drawn by glass.gdshader.
render_mode cull_back;

uniform sampler2D color_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D glass_map : filter_linear_mipmap, repeat_enable;

// The B-29's windows are cut by place: along the plane, then around it.
uniform bool cut_by_place = false;
uniform bool bay_open = false;        // the bomb bay doors
uniform float cut_from = -15.0;
uniform float cut_long = 21.0;
uniform float cut_center = -0.22;
// The tail gunner's windows are cut as seen from the gunner's head.
uniform sampler2D tail_map : filter_linear, repeat_disable;
uniform vec3 tail_head = vec3(0.0, 0.87, 14.05);

bool is_open(vec2 uv, vec3 at) {
	if (cut_by_place) {
		if (bay_open && at.y < -0.8 && min(abs(at.z + 7.55), abs(at.z + 1.35)) < 1.45 && abs(atan(at.x, cut_center - at.y)) < 0.52) {
			return true;
		}
		if (at.z > 13.0) {
			vec3 way = at - tail_head;
			vec2 seen = vec2(atan(way.x, way.z) / TAU + 0.5, 0.5 - atan(way.y, length(way.xz)) / PI);
			return textureLod(tail_map, seen, 0.0).r > 0.5;
		}
		vec2 spot = vec2((at.z - cut_from) / cut_long, atan(at.x, at.y - cut_center) / TAU + 0.5);
		return spot.x < 1.0 && textureLod(glass_map, spot, 0.0).r > 0.5;
	}
	return texture(glass_map, uv).r > 0.5;
}

varying vec3 local_pos;

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	if (is_open(UV, local_pos)) {
		discard;
	}
	vec4 surface = texture(rough_map, UV);
	ALBEDO = texture(color_map, UV).rgb;
	ROUGHNESS = surface.g;
	METALLIC = surface.b;
	NORMAL_MAP = texture(normal_map, UV).rgb;
}
