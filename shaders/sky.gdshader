shader_type sky;
render_mode use_half_res_pass;

uniform vec3 zenith : source_color = vec3(0.09, 0.20, 0.42);
uniform vec3 haze : source_color = vec3(0.62, 0.70, 0.78);
uniform vec3 sun_color : source_color = vec3(1.0, 0.93, 0.80);
// Direction towards the sun, in world space (not turned with the plane).
uniform vec3 sun_dir = vec3(0.4, 0.5, 0.3);
uniform float height = 1000.0;
uniform sampler2D noise : hint_default_white, filter_linear_mipmap, repeat_enable;

void sky() {
	vec3 d = normalize(EYEDIR);
	float up = max(d.y, 0.0);
	// Up high most of the air is below, and the sky turns dark blue.
	float thin = smoothstep(2500.0, 10500.0, height);
	vec3 color = mix(haze, zenith * mix(vec3(1.0), vec3(0.34, 0.40, 0.55), thin), pow(1.0 - exp(-up * mix(3.6, 7.0, thin)), 0.85));
	float towards = max(dot(d, normalize(sun_dir)), 0.0);
	color += sun_color * (pow(towards, 8.0) * 0.16 + pow(towards, 180.0) * 0.5);
	if (!AT_CUBEMAP_PASS) {
		color += sun_color * smoothstep(0.99985, 0.99993, towards) * 30.0;
	}
	if (d.y > 0.03) {
		// Thin high cloud, stretched by the wind.
		vec2 uv = d.xz / (d.y + 0.12);
		float c = texture(noise, uv * vec2(0.10, 0.035)).r * 0.6 + texture(noise, uv * vec2(0.31, 0.13)).r * 0.4;
		float cirrus = smoothstep(0.52, 0.80, c) * smoothstep(0.03, 0.25, d.y);
		color = mix(color, haze * 1.25 + sun_color * pow(towards, 4.0) * 0.3, cirrus * 0.42);
	}
	COLOR = color;
}
