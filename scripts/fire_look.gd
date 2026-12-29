class_name FireLook
extends Node3D
## One fire: flames, the light they throw, the scorched place under them and the
## crackling. cabin_smoke.gd has its smoke.

const TONGUES := 15

static var _bundle: MultiMesh
static var _paint: ShaderMaterial
static var _soot: Texture2D

var size := 0.0
var _flames := MultiMeshInstance3D.new()
var _light := OmniLight3D.new()
var _scorch := Decal.new()
var _voice := AudioStreamPlayer3D.new()
var _time := randf() * 50.0
var _smoke_due := 0.0
var _spark_due := 0.0


func _init(tall: float) -> void:
	if _bundle == null:
		_make()
	_flames.multimesh = _bundle
	_flames.material_override = _paint
	_flames.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flames.custom_aabb = AABB(Vector3(-0.9, -0.2, -0.9), Vector3(1.8, 2.0, 1.8))
	_flames.set_instance_shader_parameter("tall", tall)
	add_child(_flames)
	_light.light_color = Color(1.0, 0.52, 0.18)
	_light.light_cull_mask = 1      # the outer skin is on layer 2
	_light.omni_attenuation = 1.3
	_light.light_specular = 0.4
	add_child(_light)
	_scorch.texture_albedo = _soot
	_scorch.cull_mask = 1
	_scorch.normal_fade = 0.0
	_scorch.upper_fade = 0.3
	_scorch.lower_fade = 0.3
	add_child(_scorch)
	_voice.stream = FireSound.crackle()
	_voice.unit_size = 3.0
	add_child(_voice)


func _ready() -> void:
	_voice.play(randf() * 2.0)


static func _make() -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 451
	_bundle = MultiMesh.new()
	_bundle.transform_format = MultiMesh.TRANSFORM_3D
	_bundle.use_custom_data = true
	_bundle.mesh = QuadMesh.new()
	_bundle.instance_count = TONGUES
	for i in TONGUES:
		_bundle.set_instance_transform(i, Transform3D.IDENTITY)
		_bundle.set_instance_custom_data(i, Color(fposmod(i * 0.381966, 1.0), sqrt((i + 0.1) / TONGUES), dice.randf(), dice.randf()))
	_paint = ShaderMaterial.new()
	_paint.shader = preload("res://shaders/flames.gdshader")
	_paint.set_shader_parameter("noise", Materials.noise())
	var image := Image.create_empty(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var p := Vector2(x - 31.5, y - 31.5) / 31.5
			var a := p.angle()
			var r := p.length() * (1.0 + 0.10 * sin(a * 3.0 + 2.0) + 0.07 * sin(a * 7.0))
			image.set_pixel(x, y, Color(0.012, 0.010, 0.008, 0.92 * (1.0 - smoothstep(0.25, 0.95, r))))
	image.generate_mipmaps()
	_soot = ImageTexture.create_from_image(image)


## Takes the scorched patch out, to be left behind.
func leave_soot() -> Decal:
	return _scorch


func update(now: float, smoke: CabinSmoke, area: Dictionary, delta: float) -> void:
	size = now
	_time += delta
	_flames.set_instance_shader_parameter("size", size)
	# Never the same twice, but no strobe either.
	var flicker := 0.80 + 0.13 * sin(_time * 11.0) + 0.09 * sin(_time * 17.3 + 1.0) + 0.06 * sin(_time * 29.1)
	_light.light_energy = 1.05 * pow(size, 0.8) * flicker
	_light.omni_range = 1.7 + 1.9 * size
	_light.position = Vector3(0.03 * sin(_time * 7.0), 0.25 + 0.45 * size, 0.03 * sin(_time * 9.0))
	var wide := 0.5 + 1.1 * size
	if wide > _scorch.size.x:       # soot stays
		_scorch.size = Vector3(wide, 1.0, wide)
	_voice.volume_db = lerpf(-14.0, 2.0, sqrt(size))
	_smoke_due -= delta
	if _smoke_due <= 0.0:
		_smoke_due = lerpf(0.42, 0.115, size)
		var from := global_position + Vector3(randfn(0.0, 0.10) * size, 0.20 + 0.55 * size, randfn(0.0, 0.12) * size)
		smoke.puff(CabinSmoke.SMOKE, from, Vector3(0, 0.55, 0), lerpf(3.2, 8.0, size), 0.22 + 0.25 * size, 0.8 + 1.0 * size, 0.9, area)
	_spark_due -= delta
	if _spark_due <= 0.0:
		_spark_due = randf_range(0.03, 0.22) / maxf(size, 0.2)
		smoke.puff(CabinSmoke.SPARK, global_position + Vector3(randfn(0.0, 0.14) * size, 0.15, randfn(0.0, 0.14) * size),
			Vector3(randfn(0.0, 0.35), randf_range(0.7, 1.7), randfn(0.0, 0.35)), randf_range(0.4, 1.1), 0.016, 0.006, 1.0, area)
