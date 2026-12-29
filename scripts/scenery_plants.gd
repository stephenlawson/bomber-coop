class_name SceneryPlants
extends RefCounted
## Coconut palms, ferns, bushes and leafy trees, for shaders/leaves.gdshader.

var points := PackedVector3Array()
var normals := PackedVector3Array()
var uvs := PackedVector2Array()
var colors := PackedColorArray()
var rng := RandomNumberGenerator.new()


## A sheet of points, rows from the stem outwards.
func _sheet(rows: Array, ups: Array, wraps: Vector2, color: Color) -> void:
	for r in rows.size() - 1:
		var count: int = rows[r].size()
		for i in count - 1:
			for k: Array in [[0, 0], [1, 1], [0, 1], [0, 0], [1, 0], [1, 1]]:
				points.append(rows[r + k[0]][i + k[1]])
				normals.append(ups[r + k[0]][i + k[1]])
				uvs.append(Vector2(float(i + k[1]) / (count - 1) * wraps.x, float(r + k[0]) / (rows.size() - 1) * wraps.y))
				colors.append(color)


## One long feathered leaf, arching over and hanging at the end.
func frond(foot: Vector3, yaw: float, lift: float, droop: float, long: float, wide: float, steps: int, color: Color) -> void:
	var rows := []
	var ups := []
	var at := foot
	var side := Vector3(cos(yaw), 0, -sin(yaw))
	var ahead := Vector3(sin(yaw), 0, cos(yaw))
	for i in steps + 1:
		var t := i / float(steps)
		var a := lift - droop * t
		var way := ahead * cos(a) + Vector3(0, sin(a), 0)
		var up := way.cross(side) * -1.0
		if up.y < 0.0 and absf(a) < 1.5:
			up = -up
		var w := wide * (0.35 + 0.65 * sin(minf(t * 2.2 + 0.15, PI * 0.5))) * (1.0 - 0.45 * t * t)
		rows.append([at - side * w - up * w * 0.38, at, at + side * w - up * w * 0.38])
		ups.append([(up - side * 0.35 + Vector3.UP * 0.4).normalized(), (up + Vector3.UP * 0.4).normalized(), (up + side * 0.35 + Vector3.UP * 0.4).normalized()])
		at += way * long / steps
	_sheet(rows, ups, Vector2.ONE, color)


func _stem(line: PackedVector3Array, from: float, to: float, sides: int) -> void:
	var rows := []
	var ups := []
	for i in line.size():
		var t := i / float(line.size() - 1)
		var r := lerpf(from, to, minf(t * 1.6, 1.0)) * (1.5 if i == 0 else 1.0)
		var row := []
		var up := []
		for s in sides + 1:
			var out := Vector3(cos(s * TAU / sides), 0, sin(s * TAU / sides))
			row.append(line[i] + out * r)
			up.append(out)
		rows.append(row)
		ups.append(up)
	_sheet(rows, ups, Vector2.ONE, Color(1, 0.5, 0))


## An uneven ball of leaves.
func clump(middle: Vector3, size: Vector3, around: int, up: int, shade: float) -> void:
	var rows := []
	var ups := []
	var a0 := rng.randf() * TAU
	for r in up + 1:
		var v := PI * (r / float(up))
		var row := []
		var out_row := []
		for i in around + 1:
			var a := (i % around) * TAU / around + a0
			var out := Vector3(sin(v) * cos(a), cos(v), sin(v) * sin(a))
			var bump := 1.0 + 0.22 * sin(a * 2.0 + v * 3.0 + a0) + 0.16 * sin(a * 5.0 - v * 4.0 + a0 * 3.0)
			row.append(middle + out * size * bump)
			out_row.append((out + Vector3(0, 0.35, 0)).normalized())
		rows.append(row)
		ups.append(out_row)
	_sheet(rows, ups, Vector2(2.0, 1.0), Color(0.5, shade, 0))


func mesh() -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = colors
	var st := SurfaceTool.new()
	st.create_from_arrays(arrays)
	st.index()
	return st.commit()


static func palm(seed_: int, near: bool) -> ArrayMesh:
	var p := SceneryPlants.new()
	p.rng.seed = seed_
	var high := p.rng.randf_range(6.5, 9.0)
	var lean := p.rng.randf_range(0.4, 1.9)
	var line := PackedVector3Array()
	var steps := 7 if near else 2
	for i in steps + 1:
		var t := i / float(steps)
		line.append(Vector3(lean * pow(t, 0.7) * sin(t * 1.9 + 0.2), high * t - 0.1, lean * 0.3 * sin(t * 3.0)))
	p._stem(line, 0.19, 0.115, 7 if near else 4)
	var top := line[line.size() - 1]
	var count := 19 if near else 10
	for i in count:
		var t := i / float(count - 1)           # young leaves stand up, old ones hang
		var yaw := i * 2.399 + p.rng.randf_range(-0.2, 0.2)
		p.frond(top, yaw, lerpf(1.25, -0.10, t) + p.rng.randf_range(-0.12, 0.12), lerpf(1.15, 1.35, t), p.rng.randf_range(3.3, 4.2), 0.62 if near else 0.72, 6 if near else 3, Color(0, lerpf(0.62, 0.42, t), 0))
	if near:
		for i in 4:
			p.frond(top - Vector3(0, 0.15, 0), p.rng.randf() * TAU, -0.75, 0.8, p.rng.randf_range(2.0, 2.9), 0.45, 4, Color(0, 0.45, 0.9))
		for i in 6:
			var a := i * 1.05
			p.clump(top + Vector3(cos(a) * 0.24, -0.28, sin(a) * 0.24), Vector3.ONE * 0.13, 6, 4, 0.5)
	return p.mesh()


static func fern(seed_: int) -> ArrayMesh:
	var p := SceneryPlants.new()
	p.rng.seed = seed_
	for i in 11:
		p.frond(Vector3(0, 0.02, 0), i * 2.399, p.rng.randf_range(0.7, 1.35), p.rng.randf_range(0.9, 1.5), p.rng.randf_range(0.9, 1.6), 0.24, 4, Color(0, p.rng.randf_range(0.4, 0.62), p.rng.randf_range(0.0, 0.25)))
	return p.mesh()


static func bush(seed_: int) -> ArrayMesh:
	var p := SceneryPlants.new()
	p.rng.seed = seed_
	for i in 4:
		var a := i * 1.7
		p.clump(Vector3(cos(a) * 0.55, 0.42 + 0.1 * i, sin(a) * 0.5), Vector3(0.75, 0.62, 0.70) * p.rng.randf_range(0.7, 1.1), 8, 5, p.rng.randf_range(0.42, 0.62))
	for i in 7:
		p.frond(Vector3(0, 0.3, 0), i * 2.399, p.rng.randf_range(0.8, 1.3), 1.0, p.rng.randf_range(1.0, 1.7), 0.2, 3, Color(0, 0.5, 0.1))
	return p.mesh()


static func tree(seed_: int) -> ArrayMesh:
	var p := SceneryPlants.new()
	p.rng.seed = seed_
	p._stem(PackedVector3Array([Vector3(0, -0.1, 0), Vector3(0.1, 3.0, 0), Vector3(0.0, 5.5, 0.1)]), 0.24, 0.14, 5)
	p.clump(Vector3(0, 6.3, 0), Vector3(2.6, 2.2, 2.6), 9, 6, 0.55)
	for i in 5:
		var a := i * TAU / 5.0 + p.rng.randf()
		p.clump(Vector3(cos(a) * 1.9, p.rng.randf_range(4.2, 6.2), sin(a) * 1.9), Vector3(1.9, 1.5, 1.9) * p.rng.randf_range(0.75, 1.15), 8, 5, p.rng.randf_range(0.40, 0.60))
	return p.mesh()
