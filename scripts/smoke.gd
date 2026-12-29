class_name Smoke
extends MultiMeshInstance3D
## Smoke, fire, flashes and sparks. One list of soft round puffs that drift
## away behind the plane with the air.

enum {GRAY, BLACK, FIRE, SPARK, FLASH}
const MOST := 1100

var _at := PackedVector3Array()
var _drift := PackedVector3Array()
var _age := PackedFloat32Array()
var _life := PackedFloat32Array()
var _size := PackedVector2Array()
var _look := PackedVector2Array()   # kind, seed
var _next := 0


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var quad := QuadMesh.new()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/smoke.gdshader")
	mat.set_shader_parameter("noise", Materials.noise())
	quad.material = mat
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = quad
	multimesh.instance_count = MOST
	multimesh.visible_instance_count = 0
	custom_aabb = AABB(Vector3.ONE * -6000.0, Vector3.ONE * 12000.0)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func puff(kind: int, at: Vector3, drift: Vector3, life: float, from_size: float, to_size: float) -> void:
	if multimesh == null:
		return
	if _at.size() < MOST:
		_next = _at.size()
		for list: Variant in [_at, _drift, _age, _life, _size, _look]:
			list.resize(_next + 1)
	else:
		_next = (_next + 1) % MOST
	_at[_next] = at
	_drift[_next] = drift
	_age[_next] = 0.0
	_life[_next] = life
	_size[_next] = Vector2(from_size, to_size)
	_look[_next] = Vector2(kind, randf())


func clear() -> void:
	for list: Variant in [_at, _drift, _age, _life, _size, _look]:
		list.clear()


func step(delta: float) -> void:
	if multimesh == null:
		return
	var keep := 0
	for i in _at.size():
		var age := _age[i] + delta
		if age >= _life[i]:
			continue
		var at := _at[i] + _drift[i] * delta
		_at[keep] = at
		_drift[keep] = _drift[i]
		_age[keep] = age
		_life[keep] = _life[i]
		_size[keep] = _size[i]
		_look[keep] = _look[i]
		var t := age / _life[i]
		var size := lerpf(_size[i].x, _size[i].y, sqrt(t))
		multimesh.set_instance_transform(keep, Transform3D(Basis.from_scale(Vector3.ONE * size), at))
		multimesh.set_instance_custom_data(keep, Color(t, _look[i].x, _look[i].y, 0.0))
		keep += 1
	for list: Variant in [_at, _drift, _age, _life, _size, _look]:
		list.resize(keep)
	multimesh.visible_instance_count = keep
