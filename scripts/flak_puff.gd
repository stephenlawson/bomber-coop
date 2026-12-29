class_name FlakPuff
extends MultiMeshInstance3D
## One shell bursting in the air, or the flash and dust of a gun firing. They
## all share one bundle of puffs, which the graphics card moves by age.

const LASTS := 17.0
const MUZZLE_LASTS := 5.0

static var _bundle: MultiMesh
static var _mat: ShaderMaterial

var _age := 0.0
var _lasts := LASTS


func _init(muzzle: bool) -> void:
	if _bundle == null:
		_make()
	multimesh = _bundle
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3.ONE * -45.0, Vector3.ONE * 90.0)
	_lasts = MUZZLE_LASTS if muzzle else LASTS
	set_instance_shader_parameter("muzzle", 1.0 if muzzle else 0.0)
	set_instance_shader_parameter("seed", randf())
	set_instance_shader_parameter("wide", randf_range(9.0, 13.0) if not muzzle else 5.0)
	set_instance_shader_parameter("age", 0.0)


static func _make() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 88
	_bundle = MultiMesh.new()
	_bundle.transform_format = MultiMesh.TRANSFORM_3D
	_bundle.use_custom_data = true
	_bundle.mesh = QuadMesh.new()
	var counts := [13, 10, 3]          # the ball, its arms, the flash
	_bundle.instance_count = 26
	var i := 0
	for kind in counts.size():
		for k in counts[kind]:
			_bundle.set_instance_transform(i, Transform3D.IDENTITY)
			_bundle.set_instance_custom_data(i, Color((k + 0.5) / counts[kind], random.randf(), random.randf(), kind))
			i += 1
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://shaders/flak.gdshader")
	_mat.set_shader_parameter("noise", Materials.noise())


func _process(delta: float) -> void:
	_age += delta
	set_instance_shader_parameter("age", _age)
	if _age > _lasts:
		queue_free()
