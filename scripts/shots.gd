class_name Shots
extends MultiMeshInstance3D
## Every bullet in the air, ours and theirs.
##
## Positions are measured from the bomber but do not turn with it. A bullet
## leaving a turret already moves along with the plane, so seen from here it
## simply flies straight.

enum {OURS, MINE, THEIRS, SIDEARM, SHELL20, SHELL37}      # The last two are a Nick's. MINE count on this PC: my own, and on the host the AI crew's. SIDEARM is my pistol
const MOST := 420
const STREAK := 0.016          # how many seconds of flight a tracer smears over
const BURNS := 0.55            # tracers from the bomber go dark after this many seconds, so old ones do not clutter the view

## Whether it was fired at us.
static func hostile(kind: int) -> bool:
	return kind in [THEIRS, SHELL20, SHELL37]


var _at := PackedVector3Array()
var _speed := PackedVector3Array()
var _left := PackedFloat32Array()
var _flown := PackedFloat32Array()
var _kind := PackedByteArray()
var _glows := PackedByteArray()
var _by := PackedInt32Array()      # who fired it


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var quad := QuadMesh.new()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/tracer.gdshader")
	quad.material = mat
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = quad
	multimesh.instance_count = MOST
	multimesh.visible_instance_count = 0
	custom_aabb = AABB(Vector3.ONE * -4000.0, Vector3.ONE * 8000.0)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func fire(from: Vector3, speed: Vector3, kind: int, glows: bool, life := 1.25, by := 0) -> void:
	_at.append(from)
	_speed.append(speed)
	_left.append(life)
	_flown.append(0.0)
	_kind.append(kind)
	_glows.append(1 if glows else 0)
	_by.append(by)


func count() -> int:
	return _at.size()


func clear() -> void:
	for list: Variant in [_at, _speed, _left, _flown, _kind, _glows, _by]:
		list.clear()


## stopped(from, to, kind, by) says whether a bullet hit something on the way.
func step(delta: float, stopped: Callable) -> void:
	var keep := 0
	for i in _at.size():
		var from := _at[i]
		var to := from + _speed[i] * delta
		_left[i] -= delta
		if _left[i] <= 0.0 or stopped.call(from, to, _kind[i], _by[i]):
			continue
		_at[keep] = to
		_speed[keep] = _speed[i]
		_left[keep] = _left[i]
		_flown[keep] = _flown[i] + _speed[i].length() * delta
		_kind[keep] = _kind[i]
		_glows[keep] = _glows[i]
		_by[keep] = _by[i]
		keep += 1
	for list: Variant in [_at, _speed, _left, _flown, _kind, _glows, _by]:
		list.resize(keep)


func draw_from(eye: Vector3) -> void:
	if multimesh == null:
		return
	var shown := 0
	for i in _at.size():
		if not _glows[i] or shown >= MOST:
			continue
		var along := _speed[i].normalized()
		var long := minf(_speed[i].length() * STREAK, _flown[i])
		if long < 0.5:
			continue
		var middle := _at[i] - along * long * 0.5
		var away := middle - eye
		var side := along.cross(away).normalized()
		# Never thinner than about a pixel, or it would flicker far away.
		var wide := maxf(0.045, away.length() * 0.0016) * (2.2 if _kind[i] == SHELL37 else 1.0)
		multimesh.set_instance_transform(shown, Transform3D(Basis(side * wide, along * long, side.cross(along)), middle))
		var fade := clampf(_left[i] * 4.0, 0.0, 1.0)
		if not hostile(_kind[i]):
			fade = clampf((BURNS - _flown[i] / _speed[i].length()) * 5.0, 0.0, 1.0)
			if fade <= 0.0:
				continue
		multimesh.set_instance_color(shown, (Color(1.0, 0.42, 0.14) if not hostile(_kind[i]) else Color(0.95, 0.85, 0.55)) * fade)
		shown += 1
	multimesh.visible_instance_count = shown
