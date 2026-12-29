class_name Plume
extends MultiMeshInstance3D
## A column of smoke, or one explosion.

static var _quad: QuadMesh

var age := 0.0
var _mat: ShaderMaterial
var _lasts := 0.0          # 0 for smoke that never ends


static func _make(counts: Array, reach: float) -> Plume:
	if _quad == null:
		_quad = QuadMesh.new()
	var out := Plume.new()
	var total := 0
	for n: int in counts:
		total += n
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_custom_data = true
	multi.mesh = _quad
	multi.instance_count = total
	var i := 0
	for kind in counts.size():
		for k in counts[kind]:
			multi.set_instance_transform(i, Transform3D.IDENTITY)
			var phase: float = (k + randf() * 0.7) / counts[kind]
			multi.set_instance_custom_data(i, Color(phase, randf(), randf(), kind))
			i += 1
	out.multimesh = multi
	out._mat = ShaderMaterial.new()
	out._mat.shader = preload("res://shaders/plume.gdshader")
	out._mat.set_shader_parameter("noise", Materials.noise())
	out.material_override = out._mat
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	out.custom_aabb = AABB(Vector3(-reach, -20.0, -reach), Vector3(reach * 2.0, reach * 2.0, reach * 2.0))
	return out


## Smoke that keeps rising. fire adds flames at the foot.
static func column(high: float, wide: float, tint: Color, thick := 0.75, fire := false) -> Plume:
	var out := _make([26, 8 if fire else 0], high * 1.6)
	out._mat.set_shader_parameter("high", high)
	out._mat.set_shader_parameter("wide", wide)
	out._mat.set_shader_parameter("tint", Vector3(tint.r, tint.g, tint.b))
	out._mat.set_shader_parameter("thick", thick)
	out.set_process(false)
	return out


## One bomb going off. It removes itself afterwards.
static func blast(size: float) -> Plume:
	var out := _make([12, 7, 14], 300.0)
	out._lasts = 16.0
	out._mat.set_shader_parameter("age", 0.0)
	out._mat.set_shader_parameter("lasts", 16.0)
	out._mat.set_shader_parameter("high", 55.0 * size)
	out._mat.set_shader_parameter("wide", 24.0 * size)
	out._mat.set_shader_parameter("tint", Vector3(0.115, 0.100, 0.085))
	out._mat.set_shader_parameter("thick", 0.85)
	return out


func _process(delta: float) -> void:
	age += delta
	_mat.set_shader_parameter("age", age)
	if age > _lasts:
		queue_free()
