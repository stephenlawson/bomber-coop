shader_type spatial;
// Sunlight falling through a bullet hole into the dusty cabin. Each beam is a
// flat strip that turns its face to the camera. The hole's place is the
// instance's origin and its way out is the instance's y axis.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec3 to_sun = vec3(0.0, 1.0, 0.0);      // as seen from the plane
uniform vec3 color : source_color = vec3(1.0, 0.93, 0.80);
uniform float strength = 0.17;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;

varying float along;
varying float bright;
varying float wide;
varying vec3 at;

void vertex() {
	float hole = INSTANCE_CUSTOM.x;
	float far = INSTANCE_CUSTOM.y;
	vec3 from = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 out_ = normalize(mat3(MODEL_MATRIX) * vec3(0.0, 1.0, 0.0));
	float facing = dot(out_, to_sun);
	along = UV.y * far;
	vec3 middle = from - to_sun * along;
	vec3 look = CAMERA_POSITION_WORLD - middle;
	vec3 side = cross(to_sun, look);
	float slant = length(side) / max(length(look), 0.001);
	// The sun is not a point, so the beam slowly spreads out and fades.
	wide = hole * sqrt(max(facing, 0.05)) + along * 0.0046;
	bright = smoothstep(0.08, 0.40, facing) * pow(hole / (hole + along * 0.0046), 2.0) / max(slant, 0.35) * smoothstep(0.02, 0.15, slant);
	bright *= smoothstep(0.012, 0.045, hole) * 0.65 + 0.35;
	// Dust throws light mostly forwards: beams glow when you look towards the sun.
	float ahead = dot(normalize(-look), to_sun);
	bright *= 0.55 + 1.5 * pow(max(ahead, 0.0), 3.0);
	bright *= INSTANCE_CUSTOM.y > 0.01 && facing > 0.05 ? 1.0 : 0.0;
	at = middle + normalize(side + vec3(1e-5)) * (UV.x * 2.0 - 1.0) * wide * 1.5;
	VERTEX = bright > 0.0 ? (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz : vec3(0.0);
}

void fragment() {
	float across = abs(UV.x * 2.0 - 1.0);
	float body = exp(-across * across * 4.5) * (1.0 - smoothstep(0.7, 1.0, across)) * exp(-along * 0.22);
	// Drifting haze, and finer swirls in it.
	float dust = smoothstep(0.25, 0.75, texture(noise, at.zy * 0.30 + vec2(TIME * 0.011, at.x * 0.3 - TIME * 0.006)).r);
	float fine = smoothstep(0.2, 0.8, texture(noise, at.zy * 1.7 + vec2(-TIME * 0.02, at.x + TIME * 0.015)).r);
	float near = smoothstep(0.05, 0.35, -VERTEX.z);
	ALBEDO = color * strength * bright * body * near * mix(0.35, 1.6, dust) * mix(0.55, 1.45, fine);
}
