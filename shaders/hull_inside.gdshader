shader_type spatial;
// The inside of the bomber's skin: the outside mesh seen from behind, in worn
// green paint. Windows are cut out in the same places.
render_mode cull_front;

#include "res://shaders/holes.gdshaderinc"
#include "res://shaders/quilt.gdshaderinc"

uniform vec3 paint : source_color = vec3(0.24, 0.27, 0.17);
uniform vec3 front_paint : source_color = vec3(0.24, 0.27, 0.17);     // the nose may have its own paint
uniform float front_until = -100.0;
uniform vec3 room_paint : source_color = vec3(0.24, 0.27, 0.17);      // and so may one room, from and to
uniform vec2 room = vec2(0.0);
uniform vec3 metal_paint : source_color = vec3(0.60, 0.605, 0.60);    // bare metal from here back
uniform float metal_from = 100.0;
uniform bool rivets = true;
uniform vec4 quilted = vec4(100.0);            // two cabins lined with padded cloth: from, to, from, to
uniform vec2 quilted_tail = vec2(100.0);       // and a third
uniform vec3 cloth : source_color = vec3(0.345, 0.385, 0.275);
uniform float cloth_panel = 0.70;              // how long each piece of it is
uniform vec3 bare : source_color = vec3(0.66, 0.67, 0.65);
uniform float wear : hint_range(0.0, 1.0) = 0.35;
uniform float base_metal : hint_range(0.0, 1.0) = 0.15;
uniform float roughness_mid : hint_range(0.0, 1.0) = 0.58;
uniform sampler2D glass_map : filter_linear_mipmap, repeat_enable;
uniform sampler2D grime : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;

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

bool is_open(vec2 uv, vec3 at) {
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
varying vec3 local_normal;

void vertex() {
	local_pos = VERTEX;
	local_normal = NORMAL;
}

float three_way(vec3 p, vec3 n, float scale) {
	vec3 w = pow(abs(n), vec3(4.0));
	w /= (w.x + w.y + w.z);
	return texture(grime, p.zy * scale).r * w.x + texture(grime, p.xz * scale).r * w.y
		+ texture(grime, p.xy * scale).r * w.z;
}

void fragment() {
	if (is_open(UV, local_pos)) {
		discard;
	}
	vec2 hole = hole_at(local_pos);
	if (hole.x < 1.0 && !for_shadows(PROJECTION_MATRIX)) {
		discard;
	}
	vec3 n = normalize(local_normal);
	float broad = three_way(local_pos, n, 0.35);
	float fine = three_way(local_pos + 3.7, n, 2.3);
	float tiny = three_way(local_pos + 9.1, n, 9.0);
	// Small chips where the fine and tiny patterns both peak, soft grime elsewhere.
	bool in_front = local_pos.z < front_until;
	bool in_room = local_pos.z > room.x && local_pos.z < room.y;
	bool is_bare = local_pos.z > metal_from && !in_room;
	float scratch = smoothstep(0.62, 0.74, tiny * 0.60 + fine * 0.30 + broad * 0.17) * (in_front || in_room ? wear * 0.3 : wear);
	vec3 color = mix((in_front ? front_paint : in_room ? room_paint : paint) * mix(0.80, 1.14, broad) * mix(0.93, 1.07, tiny), bare * 0.8, scratch * 0.7);
	float metal = mix(base_metal, 0.7, scratch);
	float rough = clamp(roughness_mid + (fine - 0.5) * 0.30 - scratch * 0.12, 0.2, 0.98);
	if (is_bare) {          // sheet metal: rolling marks along it and dull stains
		float rolled = texture(grime, vec2(local_pos.z * 0.12, atan(local_pos.x, local_pos.y - 0.1) * 9.0)).r;
		color = metal_paint * mix(0.90, 1.08, broad) * mix(0.95, 1.04, rolled);
		metal = 0.55;
		rough = clamp(0.40 + (fine - 0.5) * 0.14 + (rolled - 0.5) * 0.10, 0.2, 0.8);
	}
	// Two rows of rivets beside every rib. Ribs are 0.7 m apart along the plane.
	float around = atan(local_pos.x, local_pos.y - 0.2) * 1.25;
	vec2 cell = vec2(0.055, 0.70);
	vec2 q = vec2(mod(around, cell.x) - cell.x * 0.5, abs(mod(local_pos.z, cell.y) - cell.y * 0.5) - 0.30);
	float d = length(q);
	float px = fwidth(local_pos.z) + fwidth(local_pos.x) + fwidth(local_pos.y);
	float fade = 1.0 - smoothstep(0.004, 0.014, px);
	float head = (1.0 - smoothstep(0.0040, 0.0055 + px, d)) * fade;
	float ring = (1.0 - smoothstep(0.006, 0.009 + px, d)) * fade;
	if (rivets) {
		color *= 1.0 - 0.35 * (ring - head) + 0.22 * head;
	}
	bool is_cloth = (local_pos.z > quilted.x && local_pos.z < quilted.y) || (local_pos.z > quilted.z && local_pos.z < quilted.w)
		|| (local_pos.z > quilted_tail.x && local_pos.z < quilted_tail.y);
	if (is_cloth) {
		float round_ = atan(local_pos.x, local_pos.y - cut_center);
		float wide = local_pos.z > 12.0 ? 0.62 : 1.36;
		vec2 p = vec2(local_pos.z, round_ * wide);
		vec3 q = quilt(p, px);
		float from = local_pos.z < quilted.y ? quilted.x : local_pos.z < quilted.w ? quilted.z : quilted_tail.x;
		vec3 ring_seam = seam(mod(local_pos.z - from + cloth_panel * 0.5, cloth_panel) - cloth_panel * 0.5, p.y, px);
		float rows = 0.80;                          // about 34 degrees
		vec3 long_seam = seam(mod(p.y + rows * 0.5, rows) - rows * 0.5, local_pos.z, px);
		float tape = max(ring_seam.x, long_seam.x);
		float snap = max(ring_seam.y, long_seam.y);
		vec2 lean = mix(q.xy, vec2(-ring_seam.z, -long_seam.z), tape);
		lean += (vec2(fine, three_way(local_pos * 1.3 + 5.5, n, 1.4)) - 0.5) * 0.35;      // it hangs a little loose
		vec3 around_way = normalize(vec3(cos(round_), -sin(round_), 0.0));
		vec3 bend = vec3(0.0, 0.0, lean.x) + around_way * lean.y;
		NORMAL = normalize(NORMAL - (VIEW_MATRIX * MODEL_MATRIX * vec4(bend, 0.0)).xyz);
		color = cloth * mix(0.78, 1.16, broad) * mix(0.90, 1.08, tiny) * (1.0 - 0.42 * q.z * (1.0 - tape)) * mix(1.0, 0.80, tape);
		color = mix(color, vec3(0.19, 0.195, 0.17), snap);
		metal = 0.6 * snap;
		rough = mix(0.93, 0.45, snap);
	}
	// Paint flakes off around a bullet hole.
	float torn = 1.0 - smoothstep(1.3, 2.0, hole.x + (tiny - 0.5) * 1.6);
	color = mix(color * (1.0 - 0.35 * (1.0 - smoothstep(1.6, 3.0, hole.x))), bare * 0.85, torn);
	metal = mix(metal, 0.7, torn);
	ALBEDO = color;
	METALLIC = metal;
	ROUGHNESS = rough;
	SPECULAR = 0.4;
}
