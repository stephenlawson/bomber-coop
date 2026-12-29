class_name B17TailRoom
extends RefCounted
## What the B-17's tail gunner sees around them: riveted frames on the windows,
## the thick bulletproof pane they aim through, and the steel plate under it.
## The outlines are measured on the model by tools/prepare_b17_tail.py.

## The rear windows: bottom, top, half as wide at the bottom and at the top.
const LOWER := [0.470, 0.708, 0.172, 0.160]
const UPPER := [0.800, 1.000, 0.165, 0.130]
const PANE_IN := 0.022         # the thick pane stands this far inside the window
const PANE_THICK := 0.036

var _hull: Hull
var _kit: MeshKit


func _init(hull: Hull, kit: MeshKit) -> void:
	_hull = hull
	_kit = kit


func build() -> void:
	_kit.material("edge", Materials.painted(Color(0.33, 0.36, 0.23), 0.12, 0.12, 0.62))
	_kit.material("armor", Materials.painted(Color(0.13, 0.135, 0.125), 0.03, 0.40, 0.52))
	var thick := ShaderMaterial.new()
	thick.shader = preload("res://shaders/armor_glass.gdshader")
	thick.set_shader_parameter("noise", Materials.noise())
	_kit.material("pane", thick)
	var lines: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/models/b17_tail_room.json"))
	for side: float in [-1.0, 1.0]:
		for outline: Array in lines.windows:
			_frame(_points(outline, side), 0.026, side)
		_strip(_points(lines.sill, side), 0.030, 0.020, side)
		for post: Array in lines.posts:
			_strip(_points(post, side), 0.028, 0.016, side)
	for pane: Array in [LOWER, UPPER]:
		_frame(_rear(pane, 1.0), 0.024, 1.0)
	_add_pane()
	_add_plate()
	_add_corners(lines.corner)


## A rib and a rolled edge where each side meets the end.
func _add_corners(line: Array) -> void:
	var inner := _kit
	_kit = MeshKit.new()
	for key: String in ["edge", "steel"]:
		_kit.material(key, inner.look(key))
	for side: float in [-1.0, 1.0]:
		var corner := _points(line, side)
		_strip(corner, 0.030, 0.012, side)
		var seam := PackedVector3Array()
		for i in corner[0].size():
			seam.append(corner[0][i] - corner[1][i] * 0.013 + Vector3(0, 0, 0.008))
		_kit.hose("edge", seam, 0.013, 10)
	var node := Node3D.new()
	_hull.add_child(node)
	_kit.finish(node)
	for part: MeshInstance3D in node.get_children():
		part.layers = Hull.SHADED_LAYER
	_kit = inner


## Where a rear window's surface is, that high up. It leans forward.
static func _along(high: float) -> float:
	if high < 0.72:
		return lerpf(10.905, 10.870, clampf((high - 0.47) / 0.23, 0.0, 1.0))
	return lerpf(10.826, 10.735, (high - 0.80) / 0.20)


## The outline of a rear window, as pairs of a point and the way out.
func _rear(pane: Array, size: float) -> Array[PackedVector3Array]:
	var out: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
	var middle: float = (pane[0] + pane[1]) * 0.5
	var tall: float = (pane[1] - pane[0]) * 0.5
	var lean := Vector2(pane[1] - pane[0], _along(pane[0]) - _along(pane[1])).normalized()
	for i in 56:
		var a := i * TAU / 56.0
		var x := signf(cos(a)) * pow(absf(cos(a)), 0.35)
		var y := signf(sin(a)) * pow(absf(sin(a)), 0.35)
		var high := middle + y * tall * size
		var wide := lerpf(pane[2], pane[3], (y + 1.0) * 0.5)
		out[0].append(Vector3(x * wide * size, high, _along(high)))
		out[1].append(Vector3(0, lean.y, lean.x))
	return out


func _points(line: Array, side: float) -> Array[PackedVector3Array]:
	var out: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
	for p: Array in line:
		out[0].append(Vector3(p[0] * side, p[1], p[2]))
		out[1].append(Vector3(p[3] * side, p[4], p[5]))
	return out


## A flat metal frame round a window, with a rolled inner edge and a row of screws.
func _frame(line: Array[PackedVector3Array], wide: float, side: float) -> void:
	var points := line[0]
	var many := points.size()
	var middle := Vector3.ZERO
	for p in points:
		middle += p / many
	var lip := PackedVector3Array()
	var rows: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
	for i in many:
		var way := line[1][i]
		var along := (points[(i + 1) % many] - points[i - 1]).normalized()
		var out := along.cross(way).normalized()
		if out.dot(points[i] - middle) < 0.0:
			out = -out
		lip.append(points[i] - out * 0.002 - way * 0.007)
		var steps := [[-0.004, 0.001], [-0.002, 0.010], [wide, 0.010], [wide + 0.004, 0.0]]
		for k in 4:
			rows[k].append(points[i] + out * steps[k][0] - way * steps[k][1])
	_sheet(rows, true)
	_kit.hose("steel", lip, 0.0052, 8, true)
	var gone := 0.0
	for i in many:
		gone += points[i].distance_to(points[i - 1])
		if gone > 0.050:
			gone = 0.0
			_kit.ball("steel", (rows[1][i] + rows[2][i]) * 0.5, Vector3.ONE * 0.0075)


## A rib that follows the skin, with rivets.
func _strip(line: Array[PackedVector3Array], wide: float, deep: float, side: float) -> void:
	var points := line[0]
	var last := points.size() - 1
	var rows: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
	var before := Vector3.ZERO
	for i in points.size():
		var way := line[1][i]
		var along := (points[mini(i + 1, last)] - points[maxi(i - 1, 0)]).normalized()
		var out := along.cross(way).normalized() * wide * 0.5
		if i > 0 and out.dot(before) < 0.0:
			out = -out
		before = out
		rows[0].append(points[i] - out * 1.1)
		rows[1].append(points[i] - out - way * deep)
		rows[2].append(points[i] + out - way * deep)
		rows[3].append(points[i] + out * 1.1)
		if i % 2 == 1:
			_kit.ball("steel", points[i] - way * deep, Vector3.ONE * 0.0065)
	_sheet(rows, false)


## Joins rows of points into one surface that can be seen from both sides.
func _sheet(rows: Array[PackedVector3Array], closed: bool) -> void:
	for flip: bool in [false, true]:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var many := rows[0].size()
		for r in rows.size() - 1:
			for i in many - (0 if closed else 1):
				var n := (i + 1) % many
				var p := [rows[r][i], rows[r][n], rows[r + 1][n], rows[r + 1][i]]
				for k: int in ([0, 2, 1, 0, 3, 2] if flip else [0, 1, 2, 0, 2, 3]):
					st.set_uv(Vector2(i * 0.03, r * 0.02))
					st.set_smooth_group(-1)
					st.add_vertex(p[k])
		st.generate_normals()
		_kit.add("edge", st.commit(), Transform3D.IDENTITY)


## The gunner's own bulletproof glass, in a steel holder on four brackets.
func _add_pane() -> void:
	var line := _rear(LOWER, 0.97)
	var way := line[1][0]
	var near := PackedVector3Array()
	var far := PackedVector3Array()
	for p in line[0]:
		far.append(p - way * PANE_IN)
		near.append(p - way * (PANE_IN + PANE_THICK))
	var middle := Vector3(0, (float(LOWER[0]) + float(LOWER[1])) * 0.5, 0)
	middle.z = _along(middle.y)
	var glass := SurfaceTool.new()
	glass.begin(Mesh.PRIMITIVE_TRIANGLES)
	var face := middle - way * (PANE_IN + PANE_THICK)
	for i in near.size():
		var n := (i + 1) % near.size()
		for p: Vector3 in [face, near[n], near[i]]:
			glass.set_uv(Vector2(p.x, p.y))
			glass.set_normal(-way)
			glass.add_vertex(p)
	_kit.add("pane", glass.commit(), Transform3D.IDENTITY)
	for ring: PackedVector3Array in [near, far]:
		_kit.hose("armor", ring, 0.0085, 8, true)
	var rows: Array[PackedVector3Array] = [near, far]
	_band(rows)
	for x: float in [-1.0, 1.0]:
		for y: float in [0.515, 0.665]:
			var at := Vector3(0.163 * x, y, _along(y)) - way * (PANE_IN + PANE_THICK * 0.6)
			_kit.box("armor", at + Vector3(0.012 * x, 0, 0), Vector3(0.034, 0.030, 0.014))
			_kit.tube("steel", at + Vector3(0.016 * x, 0, -0.006), at + Vector3(0.016 * x, 0, -0.013), 0.0075, -1.0, 6)


func _band(rows: Array[PackedVector3Array]) -> void:
	for i in rows[0].size():
		var n := (i + 1) % rows[0].size()
		var a := rows[0][i]
		var b := rows[0][n]
		var deep := rows[1][i] - a
		var out := (a + b) * 0.5 - Vector3(0, 0.589, a.z)
		_kit.bar("armor", a + deep * 0.5, b + deep * 0.5, deep.length(), 0.006, Vector3(out.x, out.y, 0))


## Steel plate between the gunner and the guns, bolted to the frame.
func _add_plate() -> void:
	const LOW := 0.315
	const HIGH := 0.452
	const AT := 10.835
	var corners := [Vector2(-0.262, LOW), Vector2(0.262, LOW), Vector2(0.232, HIGH), Vector2(-0.232, HIGH)]
	for back: float in [0.0, 0.010]:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for k: int in ([0, 1, 2, 0, 2, 3] if back == 0.0 else [0, 2, 1, 0, 3, 2]):
			st.set_normal(Vector3(0, 0, -1.0 if back == 0.0 else 1.0))
			st.set_uv(corners[k])
			st.add_vertex(Vector3(corners[k].x, corners[k].y, AT + back))
		_kit.add("armor", st.commit(), Transform3D.IDENTITY)
	_kit.tube("steel", Vector3(-0.232, HIGH, AT + 0.005), Vector3(0.232, HIGH, AT + 0.005), 0.008, -1.0, 10)
	_kit.tube("steel", Vector3(-0.262, LOW, AT + 0.005), Vector3(0.262, LOW, AT + 0.005), 0.008, -1.0, 10)
	for i in 7:
		for y: float in [LOW + 0.022, HIGH - 0.022]:
			var at := Vector3(lerpf(-0.215, 0.215, i / 6.0), y, AT)
			_kit.tube("steel", at, at - Vector3(0, 0, 0.007), 0.0085, 0.0075, 6)
