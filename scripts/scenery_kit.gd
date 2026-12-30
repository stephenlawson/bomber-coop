class_name SceneryKit
extends RefCounted
## Builds one mesh out of simple shapes, with a paint color in every corner.
## Much faster than MeshKit, which matters because scenery has thousands of
## parts. Points go around a face against the clock, seen from outside.

## What a surface is made of, kept in the alpha of its color (prop.gdshader).
enum {PAINT, METAL, CANVAS, WOOD, IRON, GLASS, EARTH, RUBBER}

var points := PackedVector3Array()
var normals := PackedVector3Array()
var paints := PackedColorArray()
var paint := Color(0.3, 0.3, 0.3, 0.0)
## For the first corners only, or none: how little light gets there and how dirty it is,
## or below zero how worn. tools/build_vehicles.py works them out.
var grime := PackedVector2Array()
## Clear glass, in threes. It is a second surface of the mesh, with its own material.
var panes := PackedVector3Array()
var pane_normals := PackedVector3Array()

static var _cube := PackedVector3Array()
static var _cube_normals := PackedVector3Array()
static var _tubes: Dictionary = {}       # sides -> [points, normals]
static var _clear: ShaderMaterial


static func look(r: float, g: float, b: float, kind := PAINT) -> Color:
	return Color(r, g, b, kind / 8.0)


func tri(a: Vector3, b: Vector3, c: Vector3) -> void:
	var n := (b - a).cross(c - a).normalized()
	points.append(a)
	points.append(c)
	points.append(b)
	for i in 3:
		normals.append(n)
		paints.append(paint)


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	points.append_array(PackedVector3Array([a, c, b, a, d, c]))
	var n := (b - a).cross(d - a)
	if n.length_squared() < 0.000001:
		n = (c - b).cross(d - b)
	_same(6, n.normalized())


## A face that changes shade from its first edge (a, b) to the other (c, d).
func fade(a: Vector3, b: Vector3, c: Vector3, d: Vector3, first: Color, last: Color) -> void:
	points.append_array(PackedVector3Array([a, c, b, a, d, c]))
	paints.append_array(PackedColorArray([first, last, first, first, last, last]))
	var n := (b - a).cross(d - a).normalized()
	for i in 6:
		normals.append(n)


func _same(count: int, n: Vector3) -> void:
	var some := PackedVector3Array()
	some.resize(count)
	some.fill(n)
	normals.append_array(some)
	_paint(count)


func _paint(count: int) -> void:
	var some := PackedColorArray()
	some.resize(count)
	some.fill(paint)
	paints.append_array(some)


func box(center: Vector3, size: Vector3, turn := Basis.IDENTITY) -> void:
	if _cube.is_empty():
		for face: Array in [[Vector3.RIGHT, Vector3.UP], [Vector3.LEFT, Vector3.UP], [Vector3.UP, Vector3.BACK], [Vector3.DOWN, Vector3.BACK], [Vector3.BACK, Vector3.UP], [Vector3.FORWARD, Vector3.UP]]:
			var n: Vector3 = face[0]
			var up: Vector3 = face[1]
			var side := up.cross(n)
			var p := [(n - side - up) * 0.5, (n + side - up) * 0.5, (n + side + up) * 0.5, (n - side + up) * 0.5]
			for k: int in [0, 2, 1, 0, 3, 2]:
				_cube.append(p[k])
				_cube_normals.append(n)
	points.append_array(Transform3D(Basis(turn.x * size.x, turn.y * size.y, turn.z * size.z), center) * _cube)
	normals.append_array(Transform3D(turn, Vector3.ZERO) * _cube_normals)
	_paint(36)


## A bar with square ends between two points.
func bar(from: Vector3, to: Vector3, wide: float, deep := -1.0) -> void:
	box((from + to) * 0.5, Vector3(wide, from.distance_to(to), wide if deep < 0.0 else deep), MeshKit.aim((to - from).normalized()))


func tube(from: Vector3, to: Vector3, radius: float, end_radius := -1.0, sides := 8, caps := true) -> void:
	if end_radius >= 0.0 and end_radius != radius:
		var lean := PackedVector2Array([Vector2(radius, 0.0), Vector2(end_radius, from.distance_to(to))])
		if caps:
			lean = PackedVector2Array([Vector2(0.0, 0.0), lean[0], lean[1], Vector2(0.0, lean[1].y)])
		lathe(lean, sides, Transform3D(MeshKit.aim((to - from).normalized()), from))
		return
	var key := sides if caps else -sides
	if not _tubes.has(key):
		var p := PackedVector3Array()
		var n := PackedVector3Array()
		for i in sides:
			var a := Vector3(cos(i * TAU / sides), 0.0, -sin(i * TAU / sides))
			var b := Vector3(cos((i + 1) * TAU / sides), 0.0, -sin((i + 1) * TAU / sides))
			var up := Vector3.UP
			p.append_array(PackedVector3Array([a, b + up, b, a, a + up, b + up]))
			n.append_array(PackedVector3Array([a, b, b, a, a, b]))
			if caps:
				p.append_array(PackedVector3Array([up, b + up, a + up, Vector3.ZERO, a, b]))
				n.append_array(PackedVector3Array([up, up, up, -up, -up, -up]))
		_tubes[key] = [p, n]
	var aim := MeshKit.aim((to - from).normalized())
	points.append_array(Transform3D(Basis(aim.x * radius, to - from, aim.z * radius), from) * (_tubes[key][0] as PackedVector3Array))
	normals.append_array(Transform3D(aim, Vector3.ZERO) * (_tubes[key][1] as PackedVector3Array))
	_paint(_tubes[key][0].size())


## Spins an outline (distance, height) around the y axis. Goes up the outside.
func lathe(line: PackedVector2Array, sides := 12, at := Transform3D.IDENTITY) -> void:
	for k in line.size() - 1:
		var low := line[k]
		var top := line[k + 1]
		var way := Vector2(top.y - low.y, low.x - top.x).normalized()
		var p := PackedVector3Array()
		var n := PackedVector3Array()
		for i in sides:
			var a := Vector3(cos(i * TAU / sides), 0.0, -sin(i * TAU / sides))
			var b := Vector3(cos((i + 1) * TAU / sides), 0.0, -sin((i + 1) * TAU / sides))
			var na := a * way.x + Vector3(0, way.y, 0)
			var nb := b * way.x + Vector3(0, way.y, 0)
			var low_y := Vector3(0, low.y, 0)
			var top_y := Vector3(0, top.y, 0)
			if low.x > 0.0:
				p.append_array(PackedVector3Array([a * low.x + low_y, b * top.x + top_y, b * low.x + low_y]))
				n.append_array(PackedVector3Array([na, nb, nb]))
			if top.x > 0.0:
				p.append_array(PackedVector3Array([a * low.x + low_y, a * top.x + top_y, b * top.x + top_y]))
				n.append_array(PackedVector3Array([na, na, nb]))
		points.append_array(at * p)
		normals.append_array(Transform3D(at.basis.orthonormalized(), Vector3.ZERO) * n)
		_paint(p.size())


## A flat outline given thickness along z. Corners flatter than 40 degrees are
## shaded round. The outline goes against the clock, seen from +z.
func slab(line: PackedVector2Array, from: float, to: float, at := Transform3D.IDENTITY, caps := true) -> void:
	var count := line.size()
	var p := PackedVector3Array()
	var n := PackedVector3Array()
	var faces := PackedVector2Array()
	for i in count:
		var along := line[(i + 1) % count] - line[i]
		faces.append(Vector2(along.y, -along.x).normalized())
	for i in count:
		var j := (i + 1) % count
		var here := faces[i]
		var before := faces[(i + count - 1) % count]
		var after := faces[j]
		var na := (here + before).normalized() if here.dot(before) > 0.76 else here
		var nb := (here + after).normalized() if here.dot(after) > 0.76 else here
		var a := Vector3(line[i].x, line[i].y, from)
		var b := Vector3(line[j].x, line[j].y, from)
		var c := Vector3(line[j].x, line[j].y, to)
		var d := Vector3(line[i].x, line[i].y, to)
		p.append_array(PackedVector3Array([a, d, c, a, c, b]))
		var va := Vector3(na.x, na.y, 0)
		var vb := Vector3(nb.x, nb.y, 0)
		n.append_array(PackedVector3Array([va, va, vb, va, vb, vb]))
	if caps:
		var cut := Geometry2D.triangulate_polygon(line)
		for i in range(0, cut.size(), 3):
			var a := line[cut[i]]
			var b := line[cut[i + 1]]
			var c := line[cut[i + 2]]
			if (b - a).cross(c - a) < 0.0:
				var swap := b
				b = c
				c = swap
			p.append_array(PackedVector3Array([Vector3(a.x, a.y, to), Vector3(c.x, c.y, to), Vector3(b.x, b.y, to), Vector3(a.x, a.y, from), Vector3(b.x, b.y, from), Vector3(c.x, c.y, from)]))
			n.append_array(PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.FORWARD, Vector3.FORWARD, Vector3.FORWARD]))
	points.append_array(at * p)
	normals.append_array(Transform3D(at.basis.orthonormalized(), Vector3.ZERO) * n)
	_paint(p.size())


## A smooth skin over rows of points. Closed rows join up and face outward;
## open ones are seen from both sides.
func loft(rows: Array[PackedVector3Array], closed := true) -> void:
	var count := rows[0].size()
	var grid: Array[PackedVector3Array] = []
	var out := 0.0
	for r in rows.size():
		var line := PackedVector3Array()
		var middle := Vector3.ZERO
		for p in rows[r]:
			middle += p / count
		for i in count:
			var before := rows[r][posmod(i - 1, count)] if closed else rows[r][maxi(i - 1, 0)]
			var after := rows[r][(i + 1) % count] if closed else rows[r][mini(i + 1, count - 1)]
			var n := (rows[mini(r + 1, rows.size() - 1)][i] - rows[maxi(r - 1, 0)][i]).cross(after - before).normalized()
			out += n.dot(rows[r][i] - middle)
			line.append(n)
		grid.append(line)
	for turn: float in ([signf(out)] if closed else [1.0, -1.0]):
		for r in rows.size() - 1:
			for i in count - (0 if closed else 1):
				var j := (i + 1) % count
				var p := [rows[r][i], rows[r][j], rows[r + 1][j], rows[r + 1][i]]
				var n := [grid[r][i], grid[r][j], grid[r + 1][j], grid[r + 1][i]]
				for k: int in ([0, 1, 2, 0, 2, 3] if turn > 0.0 else [0, 2, 1, 0, 3, 2]):
					points.append(p[k])
					normals.append(n[k] * turn)
		_paint((rows.size() - 1) * (count - (0 if closed else 1)) * 6)


## Puts a copy of something else in this one.
func add(other: SceneryKit, at := Transform3D.IDENTITY) -> void:
	if not other.grime.is_empty():
		_clean_rest()
		grime.append_array(other.grime)
	var turn := Transform3D(at.basis.orthonormalized(), Vector3.ZERO)
	panes.append_array(at * other.panes)
	pane_normals.append_array(turn * other.pane_normals)
	points.append_array(at * other.points)
	normals.append_array(turn * other.normals)
	paints.append_array(other.paints)


## Everything that has no grime yet is clean.
func _clean_rest() -> void:
	var rest := PackedVector2Array()
	rest.resize(points.size() - grime.size())
	rest.fill(Vector2.ZERO)
	grime.append_array(rest)


func mesh() -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = paints
	if not grime.is_empty():
		_clean_rest()
		arrays[Mesh.ARRAY_TEX_UV] = grime
	var st := SurfaceTool.new()
	st.create_from_arrays(arrays)
	st.index()
	var out := st.commit()
	if not panes.is_empty():
		if _clear == null:
			_clear = ShaderMaterial.new()
			_clear.shader = preload("res://shaders/car_glass.gdshader")
		arrays = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = panes
		arrays[Mesh.ARRAY_NORMAL] = pane_normals
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		out.surface_set_material(1, _clear)
	return out


static func at(x: float, y: float, z: float, yaw := 0.0, size := 1.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * size), Vector3(x, y, z))
