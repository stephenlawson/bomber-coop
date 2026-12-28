shader_type spatial;
// The bomber's painted skin. Windows are cut out here and drawn by glass.gdshader.
render_mode cull_back;

uniform sampler2D color_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D glass_map : filter_linear_mipmap, repeat_enable;

void fragment() {
	if (texture(glass_map, UV).r > 0.5) {
		discard;
	}
	vec4 surface = texture(rough_map, UV);
	ALBEDO = texture(color_map, UV).rgb;
	ROUGHNESS = surface.g;
	METALLIC = surface.b;
	NORMAL_MAP = texture(normal_map, UV).rgb;
}
