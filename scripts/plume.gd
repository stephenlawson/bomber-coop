class_name Plume
extends MultiMeshInstance3D
## A column of smoke, or one explosion.

static var _quad: QuadMesh

var age := 0.0
var _mat: ShaderMaterial
var _lasts := 0.0          # 0 for smoke that never ends


static var _order := 0
var _burns := 0.0        # how high its flames reach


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
	out._mat.render_priority = _order
	out.add_to_group("plumes")
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	out.custom_aabb = AABB(Vector3(-reach, -20.0, -reach), Vector3(reach * 2.0, reach * 2.0, reach * 2.0))
	return out


## Clouds are see-through too, so smoke is drawn before them when they are
## between it and the eye, and after them otherwise.
static func set_order(tree: SceneTree, order: int) -> void:
	if order == _order:
		return
	_order = order
	for plume: Plume in tree.get_nodes_in_group("plumes"):
		plume._mat.render_priority = order


## Smoke that keeps rising. fire adds flames at the foot.
static func column(high: float, wide: float, tint: Color, thick := 0.75, fire := false) -> Plume:
	var out := _make([44, 18] if fire else [26, 0], high * 1.6)
	out._mat.set_shader_parameter("high", high)
	out._mat.set_shader_parameter("wide", wide)
	out._mat.set_shader_parameter("tint", Vector3(tint.r, tint.g, tint.b))
	out._mat.set_shader_parameter("thick", thick)
	return out


## A patch of fire that burns down within a minute and removes itself.
static func flames(size: float) -> Plume:
	var out := column(75.0 * size, 12.0 * size, Color(0.045, 0.041, 0.038), 0.42, true)
	out._lasts = randf_range(38.0, 60.0)
	out._burns = 75.0 * size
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


## A bomb in the sea: a white column of water that falls back.
static func splash(size: float) -> Plume:
	var out := _make([16, 0, 10], 200.0)
	out._lasts = 8.0
	out._mat.set_shader_parameter("age", 0.0)
	out._mat.set_shader_parameter("lasts", 8.0)
	out._mat.set_shader_parameter("water", true)
	out._mat.set_shader_parameter("high", 42.0 * size)
	out._mat.set_shader_parameter("wide", 17.0 * size)
	out._mat.set_shader_parameter("tint", Vector3(0.62, 0.66, 0.67))
	return out


## Godot switches _process on by itself, so endless smoke turns it off here.
func _ready() -> void:
	set_process(_lasts > 0.0)


func _process(delta: float) -> void:
	age += delta
	if _burns > 0.0:
		_mat.set_shader_parameter("high", _burns * clampf((_lasts - age) / 12.0, 0.02, 1.0))
	else:
		_mat.set_shader_parameter("age", age)
	if age > _lasts:
		queue_free()
