shader_type spatial;
// Worn painted aluminium with panel rivets. UV is in meters along the surface.

uniform vec3 paint : source_color = vec3(0.24, 0.27, 0.17);
uniform vec3 bare : source_color = vec3(0.66, 0.67, 0.65);
uniform float wear : hint_range(0.0, 1.0) = 0.35;
uniform float base_metal : hint_range(0.0, 1.0) = 0.15;
uniform float roughness_mid : hint_range(0.0, 1.0) = 0.58;
uniform bool rivets = true;
uniform vec3 porthole = vec3(0.0);     // a round hole to look through: x, y, how wide
// Bare metal when seen from outside the B-29, for window frames that show on
// both sides. The plane never moves, so the camera's place settles it.
uniform bool metal_outside = false;
uniform sampler2D grime : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;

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
	if (length(local_pos.xy - porthole.xy) < porthole.z) {
		discard;
	}
	vec3 n = normalize(local_normal);
	float broad = three_way(local_pos, n, 0.35);
	float fine = three_way(local_pos + 3.7, n, 2.3);
	float tiny = three_way(local_pos + 9.1, n, 9.0);
	// Small chips where the fine and tiny patterns both peak, soft grime elsewhere.
	float scratch = smoothstep(0.62, 0.74, tiny * 0.60 + fine * 0.30 + broad * 0.17) * wear;
	vec3 color = mix(paint * mix(0.80, 1.14, broad) * mix(0.93, 1.07, tiny), bare * 0.8, scratch * 0.7);
	float metal = mix(base_metal, 0.7, scratch);
	float rough = clamp(roughness_mid + (fine - 0.5) * 0.30 - scratch * 0.12, 0.2, 0.98);
	if (rivets) {
		// Two rows of rivets beside every rib, plus a thin seam between sheets.
		vec2 cell = vec2(0.055, 0.70);
		vec2 q = vec2(mod(UV.x, cell.x) - cell.x * 0.5, abs(mod(UV.y, cell.y) - cell.y * 0.5) - 0.30);
		float d = length(q);
		float px = max(fwidth(UV.x), fwidth(UV.y));
		float fade = 1.0 - smoothstep(0.004, 0.012, px);
		float head = (1.0 - smoothstep(0.0055, 0.0075 + px, d)) * fade;
		float ring = (1.0 - smoothstep(0.009, 0.013 + px, d)) * fade;
		color *= 1.0 - 0.35 * (ring - head);
		color *= 1.0 + 0.22 * head;
		float seam = 1.0 - smoothstep(0.002, 0.004 + px, abs(mod(UV.y, cell.y)));
		color *= 1.0 - 0.45 * seam * fade;
	}
	ALBEDO = color;
	METALLIC = metal;
	ROUGHNESS = rough;
	SPECULAR = 0.4;
	if (metal_outside) {
		vec3 eye = CAMERA_POSITION_WORLD;
		bool above_skin = local_pos.z > -12.0 && length(vec2(local_pos.x, local_pos.y + 0.22)) > 1.465;
		if (above_skin || length(vec2(eye.x, eye.y + 0.22)) > 1.72 || eye.z < -15.3) {
			ALBEDO = vec3(0.50, 0.52, 0.54) * mix(0.85, 1.0, broad);
			METALLIC = 0.25;
			ROUGHNESS = 0.42;
		}
	}
}
