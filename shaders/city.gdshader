shader_type spatial;
render_mode fog_disabled, ambient_light_disabled, cull_back;
// The bay, its mountains and the city on the delta, for the high mission. The maps come
// from tools/build_city_map.py. Places are in meters from the bridge in the middle.

#include "res://shaders/air.gdshaderinc"

uniform sampler2D bay : hint_default_black, filter_linear_mipmap_anisotropic, repeat_disable;     // land, near the shore, height, light
uniform sampler2D ground : hint_default_black, filter_linear_mipmap_anisotropic, repeat_disable;  // land, light, height, around the city
uniform sampler2D paint : source_color, hint_default_black, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D noise : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 haze : source_color = vec3(0.62, 0.70, 0.78);
uniform vec3 sun_dir = vec3(0.4, 0.5, 0.3);
uniform float height = 9000.0;          // of the plane
uniform bool inner = false;             // the finer piece in the middle
uniform float cloud_cover = 0.60;
uniform vec2 cloud_offset;
uniform vec3 clear_sky = vec3(0.0);     // x, z, meters without clouds
// The explosion.
uniform vec4 burst = vec4(0.0);         // x, z, how far it destroys, 0 when there was none
uniform float age = 0.0;                // seconds since
uniform float front = 0.0;              // how far over the ground the shock has come
uniform float flash = 0.0;

const float BAY = 192000.0;
const float CITY = 16384.0;
const float TALL = 1200.0;
const float EDGE = 7700.0;              // the finer piece ends here

varying vec2 at;
varying vec3 seen;

float inside_city(vec2 p) {
	return 1.0 - smoothstep(6600.0, 7600.0, max(abs(p.x), abs(p.y)));
}

float high(vec2 p) {
	float far = textureLod(bay, p / BAY + 0.5, 0.0).b;
	float fine = textureLod(ground, p / CITY + 0.5, 1.0).b;
	return mix(far, fine, inside_city(p)) * TALL * (1.0 - smoothstep(88000.0, 95000.0, max(abs(p.x), abs(p.y))) * 0.7);
}

void vertex() {
	at = VERTEX.xz;
	VERTEX.y += high(at);
	seen = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL && SPECULAR_AMOUNT > 0.0) {      // not the flash of a bomb
		DIFFUSE_LIGHT += vec3(mix(0.40, 1.0, ATTENUATION));
	}
}

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

void fragment() {
	float square = max(abs(at.x), abs(at.y));
	if (inner ? square > EDGE : square < EDGE - 40.0) {
		discard;
	}
	float dist = length(seen);
	float footprint = max(length(dFdx(at)), length(dFdy(at)));
	float n_far = texture(noise, at / 23000.0).r;
	float n_mid = texture(noise, at / 5600.0 + 0.3).r;
	float n_near = texture(noise, at / 1300.0).r;
	float n_fine = texture(noise, at / 190.0).r;

	vec4 far = texture(bay, at / BAY + 0.5);
	vec3 fine = texture(ground, at / CITY + 0.5).rgb;
	float here = inside_city(at);
	float past = 1.0 - smoothstep(88000.0, 95000.0, square);
	float shore = mix(far.r, fine.r, here);
	float rise = mix(far.b, fine.b, here) * TALL;
	float lit = mix(1.0, mix(pow(max(far.a * 2.0, 0.05), 1.7), fine.g * 2.0, here), past);
	// The finer bits of the coast and the ridges, which the big map has no room for.
	shore += (n_near - 0.5) * 0.9 * (1.0 - here) * (1.0 - abs(far.r * 2.0 - 1.0));
	lit *= mix(1.0, 0.72 + 0.56 * n_near, smoothstep(10.0, 90.0, rise)) * mix(1.0, 0.75 + 0.5 * n_fine, smoothstep(10.0, 90.0, rise) * (1.0 - smoothstep(20.0, 90.0, footprint)));

	// Pine woods on the hills, rice and barley on level ground.
	vec3 wood = mix(vec3(0.030, 0.052, 0.024), vec3(0.058, 0.078, 0.033), n_mid * 0.7 + n_fine * 0.3);
	wood = mix(wood, vec3(0.110, 0.108, 0.055), smoothstep(0.62, 0.76, n_mid * 0.5 + n_near * 0.5) * 0.55);
	vec2 turned = vec2(at.x * 0.97 + at.y * 0.24, at.y * 0.97 - at.x * 0.24) + (n_near - 0.5) * 160.0;
	vec2 plot = turned / vec2(62.0, 38.0);
	float which = hash(floor(plot));
	vec3 rice = which < 0.55 ? vec3(0.088, 0.128, 0.042) : (which < 0.82 ? vec3(0.128, 0.142, 0.055) : vec3(0.150, 0.128, 0.078));
	vec2 bank = abs(fract(plot) - 0.5);
	rice *= 1.0 - 0.35 * smoothstep(0.44, 0.49, max(bank.x, bank.y));
	rice = mix(rice, vec3(0.108, 0.130, 0.050), smoothstep(12.0, 50.0, footprint));
	// Villages among the fields.
	float village = smoothstep(0.60, 0.68, n_near * 0.6 + n_mid * 0.4) * (0.6 + 0.4 * step(0.4, hash(floor(turned / 14.0))));
	rice = mix(rice, vec3(0.135, 0.128, 0.120), village * 0.8);
	vec3 color = mix(rice, wood, smoothstep(9.0, 34.0, rise + (n_fine - 0.5) * 16.0));

	// The city: rows of tiled roofs along the streets of the painted map.
	float town = 0.0;
	if (here > 0.0) {
		vec4 p = texture(paint, at / CITY + 0.5);
		town = p.a * here;
		vec2 u = vec2(at.x * 0.99255 - at.y * 0.12187, -at.x * 0.12187 - at.y * 0.99255);
		vec2 house = u / vec2(11.0, 8.5);
		house.x += 0.5 * hash(vec2(floor(house.y), 3.0));
		vec2 cell = floor(house);
		vec2 f = fract(house);
		float tone = hash(cell);
		float close = 1.0 - smoothstep(2.2, 7.0, footprint);
		float gray = 1.0 - smoothstep(0.17, 0.24, max(p.r, max(p.g, p.b)));    // roofs, and not the bright roads and grounds
		// Each roof has a bright and a dark side, and a gap to its neighbor.
		float roof = mix(0.70, 1.30, step(0.5, f.y)) * mix(0.72, 1.32, tone);
		roof *= mix(0.45, 1.0, smoothstep(0.03, 0.12, min(f.x, 1.0 - f.x)) * smoothstep(0.02, 0.10, min(f.y, 1.0 - f.y)));
		vec3 roofs = p.rgb * mix(1.0, roof, close * gray);
		roofs = mix(roofs, vec3(0.045, 0.062, 0.030), close * gray * step(0.90, hash(cell + 7.0)) * 0.8);
		roofs *= mix(0.86, 1.12, n_fine);
		color = mix(color, roofs, town);
	}

	float sea = 1.0 - smoothstep(0.5 - 0.02 - footprint * 0.0004, 0.5 + 0.02 + footprint * 0.0004, shore);
	color = mix(color, vec3(0.30, 0.26, 0.18), (1.0 - smoothstep(0.52, 0.62, far.r)) * (1.0 - here) * (1.0 - smoothstep(4.0, 30.0, rise)) * 0.6);

	// What the blast did.
	float hit = 0.0;
	float r = 1e9;
	if (burst.z > 0.0) {
		r = length(at - burst.xy);
		float ragged = r * (1.0 + (n_near - 0.5) * 0.55 + (n_fine - 0.5) * 0.20) + max(rise - 25.0, 0.0) * 9.0;      // hills shelter what is behind them
		float swept = 1.0 - smoothstep(front - 60.0, front, r);
		hit = (1.0 - smoothstep(0.75, 1.25, ragged / burst.z)) * swept;
		float charred = hit * smoothstep(2.0, 60.0, age);
		vec3 rubble = mix(vec3(0.150, 0.132, 0.110), vec3(0.090, 0.082, 0.074), n_fine) * mix(0.75, 1.2, n_near);
		float streets = here > 0.0 ? smoothstep(0.16, 0.22, texture(paint, at / CITY + 0.5).r) : 0.0;
		rubble = mix(rubble, vec3(0.205, 0.185, 0.155), streets * 0.55);
		color = mix(color, rubble * mix(1.0, mix(0.62, 0.34, smoothstep(0.35, 0.65, n_near)), charred), hit * (0.35 + 0.65 * max(town, 0.35)));
	}

	color *= mix(0.88, 1.12, n_near);
	color *= mix(lit, 1.0, sea);

	if (sea > 0.0) {
		float deep = 1.0 - smoothstep(0.02, 0.42, far.g);
		vec3 wet = mix(vec3(0.050, 0.098, 0.090), vec3(0.020, 0.050, 0.078), deep);
		wet = mix(wet, vec3(0.070, 0.092, 0.078), here * smoothstep(0.35, 0.80, far.g));       // silt from the river
		vec3 look = normalize(vec3(at.x, 0.0, at.y) - (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz);
		vec2 w = vec2(n_fine - 0.5, texture(noise, at.yx / 170.0 + TIME * 0.002).r - 0.5) * 0.10 * (1.0 - smoothstep(30.0, 200.0, footprint));
		vec3 wave = normalize(vec3(w.x, 1.0, w.y));
		float fresnel = 0.03 + 0.97 * pow(1.0 - clamp(-dot(look, wave), 0.0, 1.0), 5.0);
		wet = mix(wet, haze * vec3(0.30, 0.34, 0.40), min(fresnel, 0.85));
		float glint = max(dot(reflect(look, wave), normalize(sun_dir)), 0.0);
		wet += vec3(1.0, 0.93, 0.80) * (pow(glint, 40.0) * 0.12 + pow(glint, 260.0) * 0.45);
		wet *= mix(0.93, 1.07, n_mid);
		color = mix(color, wet, sea);
	}

	vec2 cloud_uv = (at + cloud_offset) / 16384.0;
	float c = texture(noise, cloud_uv).r * 0.62 + texture(noise, cloud_uv * 4.0).r * 0.38;
	c -= 0.30 * (1.0 - smoothstep(clear_sky.z * 0.55, clear_sky.z, distance(at, clear_sky.xy)));
	color *= 1.0 - 0.52 * smoothstep(cloud_cover, cloud_cover + 0.10, c);

	color *= 2.5;
	// Before the shock comes, everything is lit by the fireball.
	color *= 1.0 + flash * 9.0 / (1.0 + pow(r / 3500.0, 2.0));
	// The front races over the ground with a wall of dust, and fires take hold behind it.
	if (burst.z > 0.0) {
		float ring = exp(-pow((r - front + 90.0) / 130.0, 2.0)) * (1.0 - smoothstep(2.0, 6.5, r / burst.z)) * (1.0 - sea * 0.5);
		color = mix(color, vec3(0.74, 0.68, 0.58), ring * 0.75);
		float dusty = (1.0 - smoothstep(0.0, 1500.0, front - r)) * step(r, front) * (1.0 - smoothstep(1.2, 3.2, r / burst.z)) * (1.0 - sea);
		color = mix(color, vec3(0.46, 0.41, 0.34), dusty * 0.65);
		float burning = smoothstep(0.66, 0.78, n_fine * 0.55 + texture(noise, at / 610.0 + 0.7).r * 0.45);
		burning *= town * hit * smoothstep(4.0, 40.0, age) * (0.75 + 0.25 * sin(TIME * 7.0 + n_near * 60.0));
		color += vec3(2.6, 0.80, 0.14) * burning;
	}
	ALBEDO = mix(color, haze, haze_between(dist, height));
	SPECULAR = 0.0;
}
