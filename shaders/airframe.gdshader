shader_type spatial;
// The bomber's painted skin. Windows are cut out here and drawn by glass.gdshader.
render_mode cull_back;

#include "res://shaders/holes.gdshaderinc"

uniform sampler2D color_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D glass_map : filter_linear_mipmap, repeat_enable;

// The B-29's windows are cut by place: along the plane, then around it.
uniform bool cut_by_place = false;
uniform bool bay_open = false;        // the bomb bay doors
uniform float rear_wide = 0.52;       // how far round the rear bay is open: wider for the Goblin
uniform float cut_from = -15.0;
uniform float cut_long = 21.0;
uniform float cut_center = -0.22;
// The tail gunner's windows are cut as seen from the gunner's head.
uniform sampler2D tail_map : filter_linear, repeat_disable;
uniform vec3 tail_head = vec3(0.0, 0.87, 14.05);

// The hole in the roof under the B-17's top turret: how far along, how wide, how high up.
uniform vec3 roof_hole = vec3(0.0);
// Its open side windows: middle along, middle up, half as long, half as tall.
uniform vec4 gun_window = vec4(0.0);
uniform float window_bend = 7.0;
// Its bomb bay doors, cut out while bay_open: middle along, half as long, how far round, height of the middle.
uniform vec4 bay_door = vec4(0.0);

// The fuselage's shape (how far out, middle), so that the fin and tailplane can
// stop at its skin instead of showing inside: first ring, all rings' length.
uniform bool stop_at_skin = false;
uniform sampler2D skin_map : filter_linear, repeat_disable;
uniform vec2 skin_along = vec2(0.0, 1.0);

bool is_inside(vec3 at) {
	float row = (at.z - skin_along.x) / skin_along.y;
	float middle = texture(skin_map, vec2(0.5, row)).g;
	vec2 off = vec2(at.x, at.y - middle);
	return length(off) < texture(skin_map, vec2(atan(off.x, off.y) / TAU + 0.5, row)).r - 0.02;
}

bool is_open(vec2 uv, vec3 at) {
	if (stop_at_skin) {
		return is_inside(at);
	}
	if (cut_by_place) {
		if (bay_open && at.y < -0.8 && min(abs(at.z + 7.55), abs(at.z + 1.35)) < 1.45 && abs(atan(at.x, cut_center - at.y)) < (at.z > -4.5 ? rear_wide : 0.52)) {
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
	if (at.y > roof_hole.z && length(vec2(at.x, at.z - roof_hole.x)) < roof_hole.y) {
		return true;
	}
	if (gun_window.z > 0.0 && abs(at.z - gun_window.x) < 0.75 && abs(at.x) > 0.5) {
		vec2 off = abs(at.zy - gun_window.xy) / gun_window.zw;
		return pow(off.x, window_bend) + pow(off.y, window_bend) < 1.0;
	}
	if (bay_open && bay_door.y > 0.0 && at.y < bay_door.w && abs(at.z - bay_door.x) < bay_door.y && abs(atan(at.x, bay_door.w - at.y)) < bay_door.z) {
		return true;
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
	vec2 hole = hole_at(local_pos);
	if (hole.x < 1.0 && !for_shadows(PROJECTION_MATRIX)) {
		discard;
	}
	vec4 surface = texture(rough_map, UV);
	// Around a hole the paint is gone and the metal is scraped and sooty.
	float torn = 1.0 - smoothstep(1.25, 1.6, hole.x);
	float soot = (1.0 - smoothstep(1.4, 3.2, hole.x)) * 0.62;
	ALBEDO = mix(texture(color_map, UV).rgb * (1.0 - soot), vec3(0.62, 0.62, 0.60), torn);
	ROUGHNESS = mix(surface.g, 0.45, torn);
	METALLIC = mix(surface.b, 0.8, torn);
	NORMAL_MAP = texture(normal_map, UV).rgb;
}
