class_name GroundHits
extends MultiMeshInstance3D
## What bullets do to the ground, the sea and the buildings: a spurt of earth, dust
## or water, the flash of the bullet, sparks, now and then a ricochet, and a mark
## that stays for a while. Everything keeps its place on the map while the plane flies on.

enum {COLUMN, WATER, FLASH, SPARK, MARK, RING}
const MOST := 700
const SEEN := 3200.0            # meters
const NEAR := 260.0             # sparks and marks only this close
const EARTH := Color(0.47, 0.40, 0.285)
const DUST := {Land.CORAL: Color(0.66, 0.60, 0.49), Land.CONCRETE: Color(0.56, 0.54, 0.50), Land.ASPHALT: Color(0.42, 0.41, 0.39), Land.SAND: Color(0.72, 0.63, 0.46)}
const BRICK := Color(0.50, 0.44, 0.38)
const FOAM := Color(0.88, 0.93, 0.95)

var hits: Dictionary = {}       # what was hit -> how often, for the tests
var last: Dictionary = {}

var _x := PackedFloat64Array()        # places on the map, too big for 32 bits
var _z := PackedFloat64Array()
var _up := PackedFloat32Array()
var _drift := PackedVector3Array()
var _age := PackedFloat32Array()
var _life := PackedFloat32Array()
var _size := PackedVector2Array()     # height, width against it
var _look := PackedVector2Array()     # kind, seed
var _tint := PackedColorArray()
var _next := 0


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var quad := QuadMesh.new()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/ground_hit.gdshader")
	mat.set_shader_parameter("noise", Materials.noise())
	quad.material = mat
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.use_colors = true
	multimesh.mesh = quad
	multimesh.instance_count = MOST
	multimesh.visible_instance_count = 0
	custom_aabb = AABB(Vector3.ONE * -6000.0, Vector3.ONE * 12000.0)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func clear() -> void:
	for list: Variant in [_x, _z, _up, _drift, _age, _life, _size, _look, _tint]:
		list.clear()
	_next = 0


## Whether a bullet meets the ground or a building on its way from here to there,
## measured from the bomber in the axes of the world. small: from a pistol.
## Returns how it flies on when it bounces off, or ZERO, or INF for no hit.
func strike(s: FlightState, from: Vector3, to: Vector3, small := false, built := true) -> Vector3:
	var ground := -s.altitude
	if to.y > ground + Land.TALLEST:
		return Vector3.INF
	var a := Vector3(from.x + s.x, from.y - ground, from.z + s.z)
	var b := Vector3(to.x + s.x, to.y - ground, to.z + s.z)
	var met := Land.first_hit(a, b, built)
	if met.is_empty():
		return Vector3.INF
	var at: Vector3 = met.at
	var what: int = met.what
	hits[what] = hits.get(what, 0) + 1
	last = {"x": float(at.x), "z": float(at.z), "up": at.y, "what": what}
	var far := (at - Vector3(s.x, s.altitude, s.z)).length()
	var way := (to - from).normalized()
	var out: Vector3 = met.out
	# A glancing hit on something hard bounces off.
	var steep := absf(way.dot(out))
	var bounces := what != Land.WATER and what != Land.SAND and randf() < (0.28 if steep < 0.35 else 0.07)
	if multimesh and far < SEEN:
		_show(at, out, way, what, far, small)
	if not bounces or small:
		return Vector3.ZERO
	return (way.bounce(out) + Vector3(randfn(0.0, 0.16), randfn(0.10, 0.12), randfn(0.0, 0.16))).normalized() * (to - from).length()


func _show(at: Vector3, out: Vector3, way: Vector3, what: int, far: float, small: bool) -> void:
	var big := 0.45 if small else 1.0
	if what == Land.WATER:
		_add(WATER, at, Vector3.ZERO, randf_range(0.9, 1.3), randf_range(5.0, 8.0) * big, randf_range(0.28, 0.40), FOAM)
		_add(RING, at, Vector3.ZERO, 1.6, 4.0 * big, 1.0, FOAM * 0.8)
		return
	var hard := what != Land.EARTH and what != Land.SAND
	var tint: Color = EARTH if what == Land.EARTH else (BRICK if what == Land.BUILDING else DUST.get(what, DUST[Land.CONCRETE]))
	tint = tint * randf_range(0.85, 1.15)
	# The dust goes up and a little on the way the bullet was going.
	var flat := Vector3(way.x, 0, way.z) * randf_range(0.8, 1.8)
	if what == Land.BUILDING and out.y < 0.5:
		flat = out * randf_range(1.0, 2.0)
	_add(COLUMN, at, flat, randf_range(1.2, 2.1), randf_range(2.8, 4.4) * big if hard else randf_range(4.2, 7.0) * big, randf_range(0.8, 1.1) if hard else randf_range(0.6, 0.9), tint)
	if hard or randf() < 0.35:
		_add(FLASH, at, Vector3.ZERO, 0.07, 2.2 * big if hard else 1.3 * big, 1.0, Color.WHITE)
	if far > NEAR:
		return
	if hard:
		for i in 5:
			_add(SPARK, at, (way.bounce(out) + out * 0.6 + Vector3(randfn(0, 0.5), randfn(0, 0.4), randfn(0, 0.5))) * randf_range(5.0, 13.0), randf_range(0.12, 0.35), 0.13, 1.0, Color.WHITE)
	if out.y > 0.5 and at.y < 0.1:
		_add(MARK, at, Vector3.ZERO, 24.0, 0.42 * big if hard else 0.75 * big, 1.0, Color(0.03, 0.027, 0.024) if hard else Color(0.055, 0.040, 0.026))


func _add(kind: int, at: Vector3, drift: Vector3, life: float, high: float, wide: float, tint: Color) -> void:
	if _x.size() < MOST:
		_next = _x.size()
		for list: Variant in [_x, _z, _up, _drift, _age, _life, _size, _look, _tint]:
			list.resize(_next + 1)
	else:
		_next = (_next + 1) % MOST
	_x[_next] = at.x
	_z[_next] = at.z
	_up[_next] = at.y
	_drift[_next] = drift
	_age[_next] = 0.0
	_life[_next] = life
	_size[_next] = Vector2(high, wide)
	_look[_next] = Vector2(kind, randf())
	_tint[_next] = tint


func step(delta: float, s: FlightState) -> void:
	if multimesh == null:
		return
	var keep := 0
	for i in _x.size():
		var age := _age[i] + delta
		if age >= _life[i]:
			continue
		var kind := int(_look[i].x)
		var drift := _drift[i]
		if kind == SPARK:
			drift.y -= 9.8 * delta
		else:
			drift *= exp(-1.2 * delta)
		_x[keep] = _x[i] + drift.x * delta
		_z[keep] = _z[i] + drift.z * delta
		_up[keep] = maxf(_up[i] + drift.y * delta, 0.0)
		_drift[keep] = drift
		_age[keep] = age
		_life[keep] = _life[i]
		_size[keep] = _size[i]
		_look[keep] = _look[i]
		_tint[keep] = _tint[i]
		multimesh.set_instance_transform(keep, Transform3D(Basis.from_scale(Vector3.ONE * _size[i].x), Vector3(_x[keep] - s.x, _up[keep] - s.altitude, _z[keep] - s.z)))
		multimesh.set_instance_custom_data(keep, Color(age / _life[i], kind, _look[i].y, _size[i].y))
		multimesh.set_instance_color(keep, _tint[i])
		keep += 1
	for list: Variant in [_x, _z, _up, _drift, _age, _life, _size, _look, _tint]:
		list.resize(keep)
	multimesh.visible_instance_count = keep
