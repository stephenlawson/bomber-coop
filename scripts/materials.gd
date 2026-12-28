class_name Materials
extends RefCounted
## Shared surfaces, so everything on the plane looks like it belongs together.

static var _noise: NoiseTexture2D


static func noise() -> NoiseTexture2D:
	if _noise == null:
		var n := FastNoiseLite.new()
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		n.seed = 1943
		n.frequency = 0.0045
		n.fractal_octaves = 6
		n.fractal_gain = 0.52
		_noise = NoiseTexture2D.new()
		_noise.width = 1024
		_noise.height = 1024
		_noise.seamless = true
		_noise.generate_mipmaps = true
		_noise.noise = n
	return _noise


static func painted(paint: Color, wear := 0.35, metal := 0.15, rough := 0.58, rivets := false) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/painted_metal.gdshader")
	m.set_shader_parameter("paint", paint)
	m.set_shader_parameter("wear", wear)
	m.set_shader_parameter("base_metal", metal)
	m.set_shader_parameter("roughness_mid", rough)
	m.set_shader_parameter("rivets", rivets)
	m.set_shader_parameter("grime", noise())
	return m


static func glass() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.75, 0.82, 0.80, 0.07)
	m.roughness = 0.06
	m.metallic_specular = 0.6
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m
