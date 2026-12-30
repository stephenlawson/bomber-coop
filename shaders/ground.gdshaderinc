// Countryside, sea and airfields, from the air or standing on them. The mesh is always centered on the plane. The
// offsets below say which part of the world that is, and are worked out in
// 64-bit on the CPU so the ground never shimmers however far you fly.

#include "res://shaders/air.gdshaderinc"

uniform ivec2 field_base;
uniform vec2 field_frac;
uniform vec2 near_offset;   // position modulo 2048 m
uniform vec2 far_offset;    // position modulo 32768 m
uniform vec2 cloud_offset;  // position modulo 16384 m, moved along the sun ray
uniform vec3 haze : source_color = vec3(0.62, 0.70, 0.78);
uniform float cloud_cover = 0.53;
uniform sampler2D noise : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;

// Where the plane is, from the middle of the home runway: x, height, z.
uniform vec3 place;
uniform vec3 sun_dir = vec3(0.4, 0.5, 0.3);
uniform vec3 isles[3];        // the same as in scripts/land.gd
uniform vec4 strips[96];      // paved: middle x and z, half width, half length
uniform float strip_kinds[96];
uniform int base_count = 0;
uniform vec4 bases[8];        // airfields and targets: middle x and z, half width, half length
uniform ivec3 base_looks[8];  // the ground there: 0 mown grass, 1 a factory's, 2 trodden earth, 3 coral sand. Then its first strip, and the one after its last
uniform vec2 works = vec2(14000.0, -29900.0);     // the engine works with its harbor basin
#ifdef RELIEF
// A square with hills, as tools/build_lands.py made it.
uniform vec2 offset;          // from the plane to its middle
uniform sampler2D tall : filter_linear, repeat_disable;
uniform sampler2D map : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 sand_color = vec3(0.420, 0.360, 0.250);
varying vec2 map_uv;
varying float up;
#else
uniform vec2 patches[3];      // where those squares are
#endif
uniform int crater_count = 0;
uniform vec3 craters[84];     // x, z, size
uniform vec3 crater_field = vec3(0.0);     // a circle around them all

const float FIELD = 340.0;
varying vec2 flat_pos;
varying vec3 view_pos;

void vertex() {
	flat_pos = VERTEX.xz;
#ifdef RELIEF
	map_uv = VERTEX.xz / 16384.0 + 0.5;
	up = textureLod(tall, map_uv, 0.0).r;
	VERTEX.y = up;
	flat_pos += offset;
#endif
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

// How far inland a place is, in meters. Below zero is sea. Matches land.gd.
float inland(vec2 p) {
	vec2 q = p - vec2(600.0, 0.0);
	float a = atan(q.y, q.x);
	float d = 4600.0 + 500.0 * sin(2.0 * a + 0.6) + 300.0 * sin(3.0 * a + 2.0) + 150.0 * sin(7.0 * a) - length(q);
	for (int i = 0; i < 3; i++) {
		q = p - isles[i].xy;
		a = atan(q.y, q.x);
		d = max(d, isles[i].z * (1.0 + 0.22 * sin(2.0 * a + float(i) * 1.7) + 0.10 * sin(5.0 * a + float(i) * 3.1)) - length(q));
	}
	return max(d, -29500.0 + 1500.0 * sin(p.x / 7000.0 + 1.0) + 500.0 * sin(p.x / 2100.0) - p.y);
}

// How much of a pixel lies within a stripe. d: how far from its middle, wide: how
// much ground the pixel covers in that direction. Far off the stripe fades, but
// it never gets wider.
float stripe(float d, float half_wide, float wide) {
	wide = max(wide, 0.02);
	return clamp((min(d + wide * 0.5, half_wide) - max(d - wide * 0.5, -half_wide)) / wide, 0.0, 1.0);
}

// The sun lights everything evenly, except where something casts a shadow.
void light() {
	if (LIGHT_IS_DIRECTIONAL && SPECULAR_AMOUNT > 0.0) {      // not the flash of a bomb
		DIFFUSE_LIGHT += vec3(mix(0.40, 1.0, ATTENUATION));
	}
}

void fragment() {
	vec2 world = flat_pos + place.xz;
#ifdef RELIEF
	vec4 there = texture(map, map_uv);
	vec2 from_middle = abs(map_uv - 0.5) * 16384.0;
	float edge_of_map = smoothstep(7500.0, 8150.0, max(from_middle.x, from_middle.y));
#else
	for (int i = 0; i < 3; i++) {
		if (max(abs(world.x - patches[i].x), abs(world.y - patches[i].y)) < 8189.0) {
			discard;
		}
	}
#endif
	float dist = length(view_pos);
	float footprint = max(length(dFdx(flat_pos)), length(dFdy(flat_pos)));
	// The same, across and along. Seen from low down, a pixel covers far more ground lengthwise.
	vec2 covers = vec2(length(vec2(dFdx(flat_pos.x), dFdy(flat_pos.x))), length(vec2(dFdx(flat_pos.y), dFdy(flat_pos.y))));

	vec2 near_uv = (flat_pos + near_offset) / 2048.0;
	vec2 far_uv = (flat_pos + far_offset) / 32768.0;
	float n_far = texture(noise, far_uv).r;
	float n_mid = texture(noise, far_uv * 4.0).r;
	float n_near = texture(noise, near_uv).r;
	float n_fine = texture(noise, near_uv * 16.0).r;

	// Irregular fields: warped cells with a boxy distance.
	// Close up, grass and gravel.
	float n_close = texture(noise, near_uv * 128.0).r;
	float n_blade = texture(noise, near_uv.yx * 700.0).r;
	float close = 1.0 - smoothstep(0.03, 0.35, footprint);
	float mid_close = 1.0 - smoothstep(0.3, 3.0, footprint);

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
	float river = world.y > -27000.0 ? 1.0 : abs(n_far - 0.5 + (n_mid - 0.5) * 0.07);
	river += 1.0 - smoothstep(1200.0, 1500.0, length(world - works));
#ifdef RELIEF
	river += (1.0 - edge_of_map) * 0.02;
#endif
	float water = 1.0 - smoothstep(0.0022, 0.0034 + footprint * 0.00001, river);
	color = mix(color, vec3(0.062, 0.092, 0.110), water);

	float ragged_shore = (n_near - 0.5) * 130.0 + (n_fine - 0.5) * 34.0;
#ifdef RELIEF
	float shore = (there.r * 255.0 - 128.0) * 2.0 + ragged_shore * mix(0.16, 1.0, edge_of_map);
	float deep = there.g;
	float mud = shore < 0.0 ? there.a : 0.0;
	bool by_river = world.y < -27000.0 && -29500.0 + 1500.0 * sin(world.x / 7000.0 + 1.0) + 500.0 * sin(world.x / 2100.0) - world.y > 180.0;
#else
	float shore = inland(world) + ragged_shore;
	float deep = smoothstep(0.0, 520.0, -shore);
	const float mud = 0.0;
#endif
	// The harbor basin in front of the factory's quay (BASIN in land.gd).
	vec2 dock = abs(world - works - vec2(14.0, 590.0)) - vec2(406.0, 250.0);
	float basin = max(dock.x, dock.y);
	float deep_water = -45.0 - 220.0 * smoothstep(0.0, 330.0, 250.0 - (world.y - works.y - 590.0) + (n_near - 0.5) * 300.0);
	shore = mix(shore, min(shore, deep_water), 1.0 - smoothstep(-footprint * 0.5 - 0.1, footprint * 0.5 + 0.1, basin));
	// The islands are scrub, not farmland.
	if (world.y > -27000.0) {
		vec3 scrub = mix(vec3(0.075, 0.120, 0.038), vec3(0.150, 0.168, 0.070), smoothstep(0.40, 0.62, n_near * 0.6 + n_fine * 0.4));
		scrub = mix(scrub, vec3(0.028, 0.055, 0.022) * mix(0.6, 1.5, n_fine), smoothstep(0.50, 0.58, n_mid * 0.35 + n_near * 0.45 + n_fine * 0.20));
		color = scrub;
	}
	float grain = mix(1.0, mix(0.62, 1.38, n_close), mid_close) * mix(1.0, mix(0.55, 1.45, n_blade), close);
	color *= grain;
#ifdef RELIEF
	// Grass on the lower slopes, woods over them, and bare rock where it is steep or high.
	float hilly = smoothstep(2.0, 26.0, up);
	color = mix(color, mix(vec3(0.088, 0.112, 0.042), vec3(0.150, 0.150, 0.070), smoothstep(0.35, 0.68, n_near)) * grain, hilly);
	float crowns = texture(noise, near_uv * 43.0).r;
	float woods = smoothstep(0.44, 0.60, there.g + (n_near - 0.5) * 0.55 + (n_fine - 0.5) * 0.35) * step(0.0, shore) * max(hilly, world.y > -27000.0 ? 0.85 : 0.0);
	vec3 canopy = mix(vec3(0.020, 0.040, 0.016), vec3(0.050, 0.080, 0.028), n_fine) * mix(0.55, 1.50, crowns);
	color = mix(color, canopy, woods);
	float rock = smoothstep(0.30, 0.62, there.a + (n_fine - 0.5) * 0.5 + (n_near - 0.5) * 0.3) * step(0.0, shore) * hilly;
	color = mix(color, mix(vec3(0.105, 0.094, 0.082), vec3(0.205, 0.185, 0.158), n_fine) * mix(0.75, 1.25, crowns), rock);
#endif

	// Airfields and factories.
	float hard = 0.0;
	for (int b = 0; b < base_count; b++) {
		int look_of = base_looks[b].x;
		vec2 away = abs(world - bases[b].xy) - bases[b].zw;
		if (max(away.x, away.y) > 300.0) {
			continue;
		}
		// Mown grass and bare ground around them.
		float near_base = look_of == 4 ? 0.0 : 1.0 - smoothstep(-60.0, 200.0, max(away.x, away.y) + (n_near - 0.5) * 260.0);
		vec3 mown = look_of == 0 ? vec3(0.125, 0.155, 0.060) : (look_of == 1 ? vec3(0.150, 0.138, 0.095) : (look_of == 2 ? vec3(0.140, 0.130, 0.068) : vec3(0.215, 0.205, 0.120)));
		mown = mix(mown, look_of == 3 ? vec3(0.400, 0.365, 0.270) : vec3(0.255, 0.225, 0.160), smoothstep(0.52, 0.70, n_fine * 0.55 + n_near * 0.45)) * grain;
		color = mix(color, mown, near_base);
		for (int i = base_looks[b].y; i < base_looks[b].z; i++) {
			vec2 at = world - strips[i].xy;
			vec2 q = abs(at) - strips[i].zw;
			float edge = max(q.x, q.y);
			int kind = int(strip_kinds[i] + 0.5);
			if (kind >= 3 && shore < 0.0) {
				continue;           // roads and rails stop at the water
			}
			float reach = kind == 0 ? 9.0 : 2.5;
			if (edge > reach + footprint * 2.0 + 3.0) {
				continue;
			}
			float ragged = (kind <= 1 ? 2.4 : 0.8) * (n_close - 0.5) + (kind == 1 ? 3.0 * (n_fine - 0.5) : 0.0);
			vec2 soft = 0.10 + covers * 0.6;
			vec2 within = 1.0 - smoothstep(-soft, soft, q + ragged * (kind == 0 ? 0.15 : 1.0));
			float on = within.x * within.y;
			float around = 1.0 - smoothstep(0.0, reach, edge + ragged);
			vec3 paved = vec3(0.110, 0.108, 0.104);
			if (kind == 0) {
				paved *= mix(0.80, 1.22, n_fine) * mix(0.86, 1.12, n_near);
				// Seams of tar between the lanes, and cracks.
				float lane = abs(mod(at.x + 4.0, 8.0) - 4.0);
				paved *= 1.0 - 0.35 * (1.0 - smoothstep(0.05, 0.10 + covers.x, lane)) * mid_close;
				float crack = abs(texture(noise, near_uv * 37.0).r - 0.5);
				paved *= 1.0 - 0.30 * (1.0 - smoothstep(0.0012, 0.0045, crack)) * mid_close * smoothstep(0.45, 0.60, n_fine);
				// Black rubber where the wheels come down.
				float along = strips[i].w - abs(at.y);
				float tires = exp(-pow((abs(at.x) - 4.3) / 2.6, 2.0)) * smoothstep(60.0, 260.0, along) * (1.0 - smoothstep(420.0, 800.0, along));
				paved *= 1.0 - 0.50 * tires * mix(0.6, 1.2, texture(noise, vec2(at.x * 0.09, at.y * 0.002)).r);
				// Worn white paint: a dashed middle line and bars at the ends.
				float dash = stripe(at.x, 0.45, covers.x) * mix(stripe(mod(at.y, 60.0) - 42.6, 17.4, covers.y), 0.58, smoothstep(20.0, 60.0, covers.y)) * step(110.0, along);
				float bars = stripe(along - 43.0, 23.0, covers.y) * stripe(mod(abs(at.x), 5.0) - 2.5, 1.0, covers.x) * step(abs(at.x), 27.5);
				paved = mix(paved, vec3(0.46, 0.45, 0.42) * mix(0.8, 1.1, n_fine), clamp(dash + bars, 0.0, 1.0) * mix(0.55, 0.95, n_close) * step(edge, -1.0));
			} else if (kind == 1) {
				paved = vec3(0.330, 0.300, 0.235) * mix(0.80, 1.20, n_fine) * mix(0.75, 1.25, n_close);
			} else if (kind == 2) {
				paved = vec3(0.215, 0.208, 0.190) * mix(0.75, 1.2, n_fine) * mix(0.85, 1.12, n_near);
				vec2 joint = abs(mod(at, 12.0) - 6.0);
				if (look_of == 1) {       // a factory yard is dark with oil, soot and cinders
					paved = mix(paved * 0.74, vec3(0.098, 0.090, 0.076) * mix(0.8, 1.2, n_fine), 0.75 * smoothstep(0.40, 0.60, n_fine * 0.35 + n_near * 0.65));
				}
				paved *= 1.0 - 0.30 * (1.0 - smoothstep(0.08, 0.14 + footprint, min(joint.x, joint.y))) * (1.0 - smoothstep(0.5, 4.0, footprint));
			} else if (kind == 3) {
				paved = vec3(0.155, 0.142, 0.120) * mix(0.8, 1.2, n_fine);
			} else {
				float rail = 1.0 - smoothstep(0.07, 0.10 + covers.x * 0.5, abs(abs(at.x) - 0.6));
				float tie = step(0.5, fract(at.y / 1.3)) * step(abs(at.x), 1.25) * mid_close;
				paved = mix(vec3(0.150, 0.130, 0.110) * mix(0.7, 1.3, n_close), vec3(0.060, 0.045, 0.032), tie * 0.8);
				paved = mix(paved, vec3(0.30, 0.28, 0.27), rail * (1.0 - smoothstep(0.3, 1.5, footprint)));
			}
			vec3 dirt = vec3(0.265, 0.235, 0.175) * mix(0.75, 1.2, n_close);
			color = mix(color, dirt, around * (kind == 4 ? 0.3 : 0.75) * (1.0 - hard));
			color = mix(color, paved, on);
			hard = max(hard, on);
		}
	}

	// The sea, with a beach where it meets the land.
	float px = footprint * 0.6;
#ifdef RELIEF
	float beach = by_river ? 0.22 : mix(0.75, 1.0, edge_of_map);
	vec3 sand_here = by_river ? vec3(0.200, 0.175, 0.120) : sand_color;
#else
	const float beach = 1.0;
	const vec3 sand_here = vec3(0.420, 0.360, 0.250);
#endif
	float sand = 1.0 - smoothstep(20.0 * beach, 46.0 * beach + px, shore);
	color = mix(color, sand_here * mix(0.82, 1.12, n_fine) * grain, sand * (1.0 - hard));
	float sea = (1.0 - smoothstep(-2.0 - px, 2.0 + px, shore)) * (1.0 - hard);
	if (sea > 0.0) {
		vec3 wet = mix(vec3(0.085, 0.190, 0.180), vec3(0.018, 0.052, 0.082), sqrt(deep));
#ifdef RELIEF
		// Coral and white sand under a few feet of water, and mud where a river comes out.
		vec3 reef = mix(vec3(0.145, 0.265, 0.225), vec3(0.075, 0.150, 0.115), smoothstep(0.42, 0.62, n_fine * 0.5 + n_near * 0.5));
		wet = mix(wet, reef, (1.0 - smoothstep(0.0, 0.30, deep)) * smoothstep(4.0, 30.0, -shore) * step(-27000.0, world.y));
		wet = mix(wet, vec3(0.090, 0.098, 0.062) * mix(0.8, 1.2, n_near), mud * 0.85);
#endif
		vec2 w1 = texture(noise, (world + vec2(TIME * 1.6, TIME * 0.9)) / 410.0).rg;
		float a1 = texture(noise, near_uv * 9.0 + vec2(TIME * 0.0021, -TIME * 0.0013)).r - texture(noise, near_uv * 9.0 + vec2(TIME * 0.0021, 0.004 - TIME * 0.0013)).r;
		float a2 = texture(noise, near_uv.yx * 31.0 - vec2(TIME * 0.006, TIME * 0.0043)).r - texture(noise, near_uv.yx * 31.0 - vec2(TIME * 0.006, TIME * 0.0043 + 0.006)).r;
		float calm = 1.0 - smoothstep(4.0, 60.0, footprint);
		vec3 wave = normalize(vec3((a1 * 1.4 + a2 * 0.9) * calm, 1.0, (a2 * 1.2 - a1 * 0.8) * calm));
		vec3 look = normalize(vec3(flat_pos.x, -place.y, flat_pos.y));
		float fresnel = 0.03 + 0.97 * pow(1.0 - clamp(-dot(look, wave), 0.0, 1.0), 5.0);
		wet = mix(wet, haze * vec3(0.30, 0.34, 0.40), min(fresnel, 0.85));
		// The path of light under the sun, wide because of the waves.
		float glint = max(dot(reflect(look, wave), normalize(sun_dir)), 0.0);
		wet += vec3(1.0, 0.93, 0.80) * (pow(glint, 60.0) * 0.10 + pow(glint, 500.0) * 0.8 * calm);
		wet *= mix(0.92, 1.08, w1.r);
		// Surf, rolling in.
		float surf = smoothstep(0.55, 0.95, sin(shore * 0.16 + TIME * 0.55 + n_fine * 9.0)) * smoothstep(-60.0, -4.0, shore);
		surf = max(surf, smoothstep(-9.0, 0.0, shore) * mix(0.5, 1.0, n_fine));
#ifdef RELIEF
		surf *= by_river ? 0.0 : 1.0 - mud * 0.6;
#endif
		wet = mix(wet, vec3(0.42, 0.44, 0.44), surf * 0.8);
		// A few white tops, further out.
		wet = mix(wet, vec3(0.34, 0.37, 0.39), smoothstep(0.66, 0.74, n_close * 0.5 + n_fine * 0.5) * 0.5 * (1.0 - smoothstep(0.4, 3.0, footprint)) * smoothstep(0.0, 60.0, basin));
		color = mix(color, wet, sea);
	}

	bool cratered = crater_count > 0 && distance(world, crater_field.xy) < crater_field.z;
	for (int i = 0; cratered && i < crater_count; i++) {
		float r2 = length(world - craters[i].xy) / craters[i].z;
		if (r2 < 2.6) {
			float scorch = 1.0 - smoothstep(0.7, 2.4, r2 + (n_fine - 0.5) * 1.6);
			color = mix(color, vec3(0.035, 0.030, 0.026), scorch * 0.85 * (1.0 - sea));
			color = mix(color, vec3(0.22, 0.17, 0.12), smoothstep(0.55, 0.75, r2) * (1.0 - smoothstep(0.85, 1.05, r2)) * 0.6 * (1.0 - sea));
		}
	}

	color *= mix(0.82, 1.16, n_near) * mix(0.90, 1.10, n_fine);
	// Gentle hills, shaded from the slope of the same noise.
	float slope = texture(noise, far_uv * 4.0 + vec2(0.006, 0.004)).r - n_mid;
	float shading = clamp(1.0 + slope * 2.6, 0.6, 1.4);
#ifdef RELIEF
	shading = mix(shading, 1.0, hilly) * there.b * 1.992;
#endif
	color *= mix(shading, 1.0, max(sea, hard));

	vec2 cloud_uv = (flat_pos + cloud_offset) / 16384.0;
	float c = texture(noise, cloud_uv).r * 0.62 + texture(noise, cloud_uv * 4.0).r * 0.38;
	color *= 1.0 - 0.52 * smoothstep(cloud_cover, cloud_cover + 0.10, c);

	color *= 2.5;
	ALBEDO = mix(color, haze, haze_between(dist, place.y));
	SPECULAR = 0.0;
}
