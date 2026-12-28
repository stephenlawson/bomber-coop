shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, cull_back;
// Countryside seen from the air. The mesh is always centered on the plane. The
// offsets below say which part of the world that is, and are worked out in
// 64-bit on the CPU so the ground never shimmers however far you fly.

uniform ivec2 field_base;
uniform vec2 field_frac;
uniform vec2 near_offset;   // position modulo 2048 m
uniform vec2 far_offset;    // position modulo 32768 m
uniform vec2 cloud_offset;  // position modulo 16384 m, moved along the sun ray
uniform vec3 haze : source_color = vec3(0.62, 0.70, 0.78);
uniform float cloud_cover = 0.53;
uniform sampler2D noise : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;

const float FIELD = 340.0;
varying vec2 flat_pos;
varying vec3 view_pos;

void vertex() {
	flat_pos = VERTEX.xz;
	view_pos = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

uint mix_bits(uint h) {
	h ^= h >> 16u; h *= 0x7feb352du; h ^= h >> 15u; h *= 0x846ca68bu; h ^= h >> 16u;
	return h;
}

vec3 rand3(ivec2 c) {
	uint h = mix_bits(uint(c.x) * 73856093u ^ uint(c.y) * 19349663u);
	uint k = mix_bits(h + 1u);
	uint m = mix_bits(k + 1u);
	return vec3(float(h & 0xffffu), float(k & 0xffffu), float(m & 0xffffu)) / 65535.0;
}

void fragment() {
	float dist = length(view_pos);
	float footprint = max(length(dFdx(flat_pos)), length(dFdy(flat_pos)));

	vec2 near_uv = (flat_pos + near_offset) / 2048.0;
	vec2 far_uv = (flat_pos + far_offset) / 32768.0;
	float n_far = texture(noise, far_uv).r;
	float n_mid = texture(noise, far_uv * 4.0).r;
	float n_near = texture(noise, near_uv).r;
	float n_fine = texture(noise, near_uv * 16.0).r;

	// Irregular fields: warped cells with a boxy distance.
	vec2 warp = (vec2(texture(noise, far_uv * 8.0).r, texture(noise, far_uv.yx * 8.0 + 0.5).r) - 0.5) * 1.5;
	vec2 p = flat_pos / FIELD + field_frac + warp;
	ivec2 cell = ivec2(floor(p));
	vec2 f = fract(p);
	float d1 = 9.0;
	float d2 = 9.0;
	vec3 r = vec3(0.5);
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			ivec2 g = ivec2(i, j);
			vec3 h = rand3(cell + g + field_base);
			vec2 q = abs(vec2(g) + 0.15 + h.xy * 0.7 - f);
			float d = max(q.x * mix(0.7, 1.3, h.z), q.y * mix(1.3, 0.7, h.z));
			if (d < d1) { d2 = d1; d1 = d; r = h; } else if (d < d2) { d2 = d; }
		}
	}
	vec3 pasture = vec3(0.105, 0.145, 0.052);
	vec3 crop = vec3(0.245, 0.215, 0.098);
	vec3 soil = vec3(0.150, 0.108, 0.072);
	vec3 field = r.z < 0.52 ? pasture : (r.z < 0.80 ? crop : soil);
	field *= mix(0.78, 1.22, r.x);
	float rows = sin(dot(flat_pos + near_offset, r.x > 0.5 ? vec2(0.804, 0.0) : vec2(0.0, 0.804)));
	field *= 1.0 + rows * 0.07 * (1.0 - smoothstep(1.0, 3.5, footprint));
	vec3 average = vec3(0.150, 0.152, 0.068);
	vec3 color = mix(field, average, smoothstep(90.0, 420.0, footprint));

	float hedge = 1.0 - smoothstep(0.012, 0.030 + footprint / FIELD, d2 - d1);
	hedge *= 1.0 - smoothstep(10.0, 60.0, footprint);
	color = mix(color, vec3(0.030, 0.045, 0.020), hedge * step(0.25, r.y) * 0.85);

	float wood = smoothstep(0.575, 0.590, n_mid * 0.72 + n_near * 0.28);
	color = mix(color, vec3(0.026, 0.044, 0.020) * mix(0.6, 1.5, n_fine), wood);

	// Rivers follow the middle line of the broad noise.
	float river = abs(n_far - 0.5 + (n_mid - 0.5) * 0.07);
	float water = 1.0 - smoothstep(0.0022, 0.0034 + footprint * 0.00001, river);
	color = mix(color, vec3(0.062, 0.092, 0.110), water);

	color *= mix(0.82, 1.16, n_near) * mix(0.90, 1.10, n_fine);
	// Gentle hills, shaded from the slope of the same noise.
	float slope = texture(noise, far_uv * 4.0 + vec2(0.006, 0.004)).r - n_mid;
	color *= clamp(1.0 + slope * 2.6, 0.6, 1.4);

	vec2 cloud_uv = (flat_pos + cloud_offset) / 16384.0;
	float c = texture(noise, cloud_uv).r * 0.62 + texture(noise, cloud_uv * 4.0).r * 0.38;
	color *= 1.0 - 0.52 * smoothstep(cloud_cover, cloud_cover + 0.10, c);

	color *= 2.5;
	float air = 1.0 - exp(-dist / 26000.0);
	ALBEDO = mix(color, haze, clamp(air, 0.0, 1.0));
}
