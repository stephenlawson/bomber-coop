shader_type spatial;
// The padded cloth in the B-29's tunnel: fine pleats that run round it, drawn in
// at every hoop, as in wartime photographs.

uniform vec3 cloth : source_color = vec3(0.300, 0.285, 0.210);
uniform float first_hoop = -8.35;
uniform float hoops = 0.47;            // meters between them
uniform sampler2D noise : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 at;
varying vec3 facing;

void vertex() {
	at = VERTEX;
	facing = NORMAL;
}

void fragment() {
	float round_ = atan(at.x, at.y - 0.77) * 0.41;
	float drift = texture(noise, vec2(round_ * 0.55, at.z * 0.16)).r;
	float wear = texture(noise, vec2(round_ * 1.3, at.z * 0.9)).r;
	// Uneven pleats, about two centimeters apart.
	float phase = (at.z + (drift - 0.5) * 0.050) / 0.021 * TAU;
	float px = fwidth(at.z) / 0.021;
	float fade = 1.0 - smoothstep(0.15, 0.65, px);
	float fold = sin(phase) + 0.45 * sin(phase * 0.47 + drift * 20.0);
	float lean = (cos(phase) + 0.35 * cos(phase * 0.47 + drift * 20.0)) * mix(0.35, 0.75, wear) * fade;
	float from_hoop = abs(mod(at.z - first_hoop + hoops * 0.5, hoops) - hoops * 0.5);
	float gathered = 1.0 - smoothstep(0.0, 0.05, from_hoop);
	vec3 n = normalize(normalize(facing) + vec3(0.0, 0.0, lean));
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(n, 0.0)).xyz) * (FRONT_FACING ? 1.0 : -1.0);
	vec3 color = cloth * mix(0.72, 1.25, wear) * mix(1.0, 0.80 + 0.20 * fold, fade);
	color *= 1.0 - 0.55 * gathered;
	// Rubbed pale low down, where everybody crawls.
	color = mix(color, vec3(0.33, 0.29, 0.21), 0.35 * smoothstep(0.62, 0.42, at.y) * wear);
	ALBEDO = color;
	ROUGHNESS = mix(0.62, 0.85, wear);
	SPECULAR = 0.35;
}
