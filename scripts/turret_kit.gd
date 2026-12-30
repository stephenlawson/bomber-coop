class_name TurretKit
extends MeshKit
## Shapes and paints for the insides of the B-17's turrets: panels with printed
## faces, switches, bolts, dials, cables. Everything is measured from where the guns
## hinge, and faces the gunner's eye.

# Where things are on assets/textures/turret_panels.png (tools/draw_turret_panels.py).
const SWITCHES := Rect2(0, 0, 512, 416)
const OXYGEN := Rect2(512, 0, 256, 416)
const DIAL := Rect2(768, 0, 256, 256)
const PLATE := Rect2(768, 256, 256, 160)
const CUSHION := Rect2(0, 416, 512, 256)
const SIGHT := Rect2(512, 416, 256, 256)
const FUSES := Rect2(768, 416, 256, 256)
const NOTE := Rect2(0, 672, 512, 96)
const NOTE_STOW := Rect2(512, 672, 512, 96)

static var _paints := {}

var eye := Vector3.ZERO


func _init(from: Vector3) -> void:
	eye = from
	if _paints.is_empty():
		var print_ := StandardMaterial3D.new()
		print_.albedo_texture = preload("res://assets/textures/turret_panels.png")
		print_.albedo_color = Color(1.5, 1.5, 1.5)
		print_.roughness = 0.55
		print_.metallic_specular = 0.4
		print_.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		_paints = {
			"print": print_,
			"cast": Materials.painted(Color(0.40, 0.45, 0.385), 0.16, 0.12, 0.60),
			"green": Materials.painted(Color(0.250, 0.290, 0.205), 0.05, 0.10, 0.55),
			"black": Materials.painted(Color(0.085, 0.088, 0.086), 0.03, 0.15, 0.50),
			"steel": Materials.painted(Color(0.33, 0.335, 0.34), 0.10, 0.60, 0.40),
			"bright": Materials.painted(Color(0.70, 0.70, 0.69), 0.02, 0.75, 0.32),
			"worn": Materials.painted(Color(0.46, 0.45, 0.40), 0.30, 0.35, 0.52),
			"rubber": Materials.painted(Color(0.055, 0.055, 0.056), 0.0, 0.0, 0.62),
			"wire": Materials.painted(Color(0.46, 0.17, 0.07), 0.0, 0.0, 0.60),
			"copper": Materials.painted(Color(0.42, 0.25, 0.16), 0.05, 0.70, 0.42),
			"brass": Materials.painted(Color(0.62, 0.47, 0.22), 0.04, 0.80, 0.36),
			"red": Materials.painted(Color(0.60, 0.075, 0.045), 0.05, 0.0, 0.36),
			"hose": Materials.painted(Color(0.235, 0.27, 0.16), 0.0, 0.0, 0.80),
			"canvas": Materials.painted(Color(0.44, 0.42, 0.30), 0.0, 0.0, 0.95),
			"brown": Materials.painted(Color(0.36, 0.235, 0.165), 0.0, 0.0, 0.92),
			"hole": Materials.painted(Color(0.012, 0.012, 0.012), 0.0, 0.0, 1.0),
		}
	for key: String in _paints:
		material(key, _paints[key])


## Turned so that +Z points at the eye, up stays up.
func facing(at: Vector3, tilt := 0.0) -> Basis:
	return Basis.looking_at(at - eye, Vector3.UP) * Basis(Vector3.BACK, tilt)


## A grid of points as one smooth sheet, seen from the eye. part: what is printed on it.
func sheet(key: String, across: int, down: int, point: Callable, both := false, back := false, part := Rect2(0, 0, 1024, 1024)) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	for j in down + 1:
		for i in across + 1:
			st.set_uv((part.position + part.size * Vector2(i / float(across), j / float(down))) / 1024.0)
			st.add_vertex(point.call(i / float(across), j / float(down)))
	var a: Vector3 = point.call(0.45, 0.45)
	var n: Vector3 = (point.call(0.55, 0.45) - a).cross(point.call(0.45, 0.55) - a)
	var flips := (n.dot(eye - a) > 0.0) != back
	for j in down:
		for i in across:
			var p := j * (across + 1) + i
			var corners := [p, p + 1, p + across + 1, p + 1, p + across + 2, p + across + 1]
			if flips:
				corners.reverse()
			for c: int in corners:
				st.add_index(c)
	st.generate_normals()
	var mesh := st.commit()
	add(key, mesh, Transform3D.IDENTITY)
	if both:                        # the back, as a sheet of its own so that both have their own light
		sheet(key, across, down, func(u: float, v: float) -> Vector3: return point.call(1.0 - u, v), false, true)


## A printed face. turn: +Z is where it faces.
func label(part: Rect2, at: Vector3, size: Vector2, turn: Basis) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 4:
		var u := Vector2(i % 2, i / 2)
		st.set_normal(Vector3.BACK)
		st.set_uv((part.position + part.size * u) / 1024.0)
		st.add_vertex(Vector3((u.x - 0.5) * size.x, (0.5 - u.y) * size.y, 0.0))
	for c: int in [0, 1, 2, 1, 3, 2]:
		st.add_index(c)
	add("print", st.commit(), Transform3D(turn, at))


## A box with a printed face and a lid's edge around it. at is the middle of the face.
func cabinet(key: String, part: Rect2, at: Vector3, size: Vector3, turn: Basis) -> void:
	box(key, at - turn.z * size.z * 0.5, size, turn)
	box(key, at - turn.z * 0.004, Vector3(size.x + 0.008, size.y + 0.008, 0.007), turn)
	label(part, at + turn.z * 0.0006, Vector2(size.x, size.y) * 0.985, turn)


## A round dial with a rim.
func dial(at: Vector3, radius: float, turn: Basis) -> void:
	tube("black", at - turn.z * 0.035, at, radius * 1.05, -1.0, 28)
	ring("steel", at + turn.z * 0.001, radius, radius * 0.09, turn)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.BACK)
	st.set_uv(DIAL.get_center() / 1024.0)
	st.add_vertex(Vector3.ZERO)
	for i in 29:
		var way := Vector2(sin(i * TAU / 28.0), cos(i * TAU / 28.0))
		st.set_normal(Vector3.BACK)
		st.set_uv((DIAL.get_center() + Vector2(way.x, -way.y) * 122.0) / 1024.0)
		st.add_vertex(Vector3(way.x, way.y, 0.0) * radius)
	for i in range(1, 29):
		for c: int in [0, i, i + 1]:
			st.add_index(c)
	add("print", st.commit(), Transform3D(turn, at + turn.z * 0.0008))


func ring(key: String, at: Vector3, radius: float, thick: float, turn: Basis, sides := 32) -> void:
	var points := PackedVector3Array()
	for i in sides:
		points.append(at + turn * Vector3(cos(i * TAU / sides), sin(i * TAU / sides), 0.0) * radius)
	hose(key, points, thick, 8, true)


## A switch on a printed face. x and y are measured from the middle of the face.
func toggle(at: Vector3, turn: Basis, on: bool, size := 1.0) -> void:
	tube("bright", at, at + turn.z * 0.005 * size, 0.0075 * size, -1.0, 6)
	tube("bright", at, at + turn.z * 0.009 * size, 0.0050 * size, 0.0045 * size, 12)
	var tip := at + turn * Vector3(0.0, 0.012 if on else -0.012, 0.021) * size
	tube("bright", at + turn.z * 0.006 * size, tip, 0.0020 * size, 0.0036 * size, 10)
	ball("bright", tip, Vector3.ONE * 0.0074 * size)


func bolt(at: Vector3, out: Vector3, size := 0.006, key := "steel") -> void:
	tube(key, at - out * size * 0.3, at + out * size * 0.75, size, -1.0, 6)


## A stack of washer, nut and thread, as on the gun mounts.
func big_nut(at: Vector3, out: Vector3, size: float) -> void:
	tube("steel", at, at + out * size * 0.25, size * 1.35, -1.0, 24)
	tube("copper", at + out * size * 0.25, at + out * size * 1.1, size, -1.0, 6)
	tube("steel", at + out * size * 1.1, at + out * size * 1.8, size * 0.62, -1.0, 16)


## A cable that hangs from one place to another through the places between.
func cable(key: String, places: Array, radius: float, sides := 8) -> void:
	var curve := Curve3D.new()
	for i in places.size():
		var before: Vector3 = places[maxi(i - 1, 0)]
		var after: Vector3 = places[mini(i + 1, places.size() - 1)]
		curve.add_point(places[i], (before - after) / 6.0, (after - before) / 6.0)
	curve.bake_interval = 0.012
	hose(key, curve.get_baked_points(), radius, sides)


## The ribbed rubber hose of an oxygen mask.
func ribbed_hose(places: Array, radius: float) -> void:
	var curve := Curve3D.new()
	for i in places.size():
		var before: Vector3 = places[maxi(i - 1, 0)]
		var after: Vector3 = places[mini(i + 1, places.size() - 1)]
		curve.add_point(places[i], (before - after) / 6.0, (after - before) / 6.0)
	var long := curve.get_baked_length()
	var step := radius * 0.42
	for i in int(long / step):
		var a := curve.sample_baked(i * step)
		var b := curve.sample_baked((i + 1) * step)
		var fat := i % 2 == 0
		tube("hose", a, b, radius if fat else radius * 0.84, radius * 0.84 if fat else radius, 14)


## A pull handle on a cable: a loop of metal with a grip along its far side.
func pull(at: Vector3, turn: Basis, size: float, grip: String) -> void:
	var loop := PackedVector3Array()
	for i in 13:
		var a := PI * i / 12.0
		loop.append(at + turn * Vector3(cos(a) * 0.036, sin(a) * 0.046, 0.0) * size)
	hose("steel", loop, 0.0034 * size, 8)
	var side := turn * Vector3(0.040, 0.0, 0.0) * size
	tube(grip, at - side, at, 0.0088 * size, 0.0105 * size, 18)
	tube(grip, at, at + side, 0.0105 * size, 0.0088 * size, 18)
	for s: float in [-1.0, 1.0]:
		tube("steel", at + side * s, at + side * s * 1.10, 0.0098 * size, -1.0, 16)
