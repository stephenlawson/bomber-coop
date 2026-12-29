class_name CabinSmoke
extends MultiMeshInstance3D
## Smoke, spray, steam and sparks from a fire indoors. Smoke rises to the roof and
## spreads along it, spray slows down in the air and hangs there.

enum { SMOKE, SPRAY, SPARK, STEAM }
const POOL := 200
const DRAG := [1.1, 2.6, 0.6, 1.4]
const LIFT := [0.95, -0.10, 0.9, 0.9]

var _at := PackedVector3Array()
var _drift := PackedVector3Array()
var _along := PackedVector2Array()     # up to which height, and how fast along the roof
var _ends := PackedVector2Array()      # not past these walls
var _age := PackedFloat32Array()
var _life := PackedFloat32Array()
var _size := PackedVector2Array()
var _look := PackedVector3Array()      # kind, seed, firelight
var _next := 0


func _ready() -> void:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/cabin_smoke.gdshader")
	mat.set_shader_parameter("noise", Materials.noise())
	var quad := QuadMesh.new()
	quad.material = mat
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = quad
	multimesh.instance_count = POOL
	multimesh.visible_instance_count = 0
	custom_aabb = AABB(Vector3(-3, -3, -16), Vector3(6, 6, 34))
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for list: Variant in [_at, _drift, _along, _ends, _age, _life, _size, _look]:
		list.resize(POOL)
	clear()


func clear() -> void:
	_age.fill(1.0)
	_life.fill(1.0)
	visible = false
	if multimesh:
		multimesh.visible_instance_count = 0


## area: from FirePlan, for its roof and its ends.
func puff(kind: int, at: Vector3, drift: Vector3, life: float, from_size: float, to_size: float, glow: float, area: Dictionary) -> void:
	_next = (_next + 1) % POOL
	_at[_next] = at
	_drift[_next] = drift
	_along[_next] = Vector2(area.roof - randf() * 0.45, randf_range(-0.45, 0.45))
	_ends[_next] = Vector2(area.from + 0.2, area.to - 0.2)
	_age[_next] = 0.0
	_life[_next] = life
	_size[_next] = Vector2(from_size, to_size)
	_look[_next] = Vector3(kind, randf(), glow)
	visible = true


func step(delta: float) -> void:
	if not visible:
		return
	var shown := 0
	for i in POOL:
		var age := _age[i] + delta
		_age[i] = age
		if age >= _life[i]:
			continue
		var kind := int(_look[i].x)
		var way := _drift[i] * exp(-float(DRAG[kind]) * delta)
		way.y += float(LIFT[kind]) * delta
		var at := _at[i] + way * delta
		if at.y > _along[i].x:
			at.y = _along[i].x
			way.y = 0.0
			way.z = lerpf(way.z, _along[i].y, 1.0 - exp(-delta * 2.5))
		at.z = clampf(at.z, _ends[i].x, _ends[i].y)
		_at[i] = at
		_drift[i] = way
		var t := age / _life[i]
		var glow := _look[i].z * (1.0 - smoothstep(0.0, 0.35 if kind == SMOKE else 0.8, t))
		multimesh.set_instance_transform(shown, Transform3D(Basis.from_scale(Vector3.ONE * lerpf(_size[i].x, _size[i].y, sqrt(t))), at))
		multimesh.set_instance_custom_data(shown, Color(t, kind, _look[i].y, glow))
		shown += 1
	multimesh.visible_instance_count = shown
	visible = shown > 0
