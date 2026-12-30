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


## Flat sprays of leaves all over a ball, turned every way. The light falls on them
## as on the round crown, and those inside and underneath are darker.
func sprays(at: Vector3, size: Vector3, count: int, wide: float, middle: Vector3, reach: float, tile: int) -> void:
	for i in count:
		var up := 1.0 - 1.75 * (i + 0.5) / count          # few at the very bottom
		var a := i * 2.399 + rng.randf_range(-0.3, 0.3)
		var out := Vector3(cos(a) * sqrt(1.0 - up * up), up, sin(a) * sqrt(1.0 - up * up))
		var spot := at + out * size * rng.randf_range(0.72, 1.0)
		var tilt := (out + Vector3(rng.randf_range(-0.8, 0.8), rng.randf_range(-0.3, 0.9), rng.randf_range(-0.8, 0.8))).normalized()
		var right := tilt.cross(Vector3(cos(a * 3.0), 0.2, sin(a * 3.0))).normalized() * wide * rng.randf_range(0.8, 1.15) * 0.5
		var ahead := tilt.cross(right)
		var far := spot - middle
		var light := (out * 0.6 + far / reach * 0.7 + Vector3(0, 0.35, 0)).normalized()
		var shade := clampf(0.52 + 0.18 * far.y / reach + 0.16 * (far.length() / reach - 0.6) + 0.08 * up, 0.28, 0.80) * rng.randf_range(0.88, 1.12)
		for c: Vector2 in [Vector2(0, 0), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0), Vector2(0, 1), Vector2(1, 1)]:
			var off := right * (c.x * 2.0 - 1.0) + ahead * (c.y * 2.0 - 1.0)
			points.append(spot + off - tilt * 0.16 * wide * (off.length() / wide))      # hanging edges
			normals.append((light + off.normalized() * 0.35).normalized())
			uvs.append(Vector2((c.x + tile) * 0.5, c.y))
			colors.append(Color(0.25, shade, rng.randf()))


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
	var middle := Vector3(0, 0.55, 0)
	for i in 5:
		var a := i * 1.7
		var at := Vector3(cos(a) * 0.62, p.rng.randf_range(0.45, 0.95), sin(a) * 0.55) * (0.0 if i == 4 else 1.0) + Vector3(0, 0.75 if i == 4 else 0.0, 0)
		var size := Vector3(0.62, 0.52, 0.62) * p.rng.randf_range(0.8, 1.15)
		p.clump(at, size * 0.62, 6, 4, 0.30)
		p.sprays(at, size, 9, 0.95, middle, 1.1, i % 2)
	for i in 5:
		p.frond(Vector3(0, 0.3, 0), i * 2.399, p.rng.randf_range(0.8, 1.3), 1.0, p.rng.randf_range(1.0, 1.7), 0.2, 3, Color(0, 0.5, 0.1))
	return p.mesh()


## A leafy tree about eight meters high: a trunk that forks into boughs, each with
## its own cloud of leaves. The one for far away has fewer and larger sprays.
static func tree(seed_: int, near := false) -> ArrayMesh:
	var p := SceneryPlants.new()
	p.rng.seed = seed_
	var sides := 7 if near else 4
	var fork := Vector3(p.rng.randf_range(-0.3, 0.3), p.rng.randf_range(2.2, 3.1), p.rng.randf_range(-0.3, 0.3))
	p._stem(PackedVector3Array([Vector3(0, -0.1, 0), fork * 0.5 + Vector3(0.12, 0, 0), fork]), 0.26, 0.19, sides)
	var middle := Vector3(0, 5.3, 0)
	var boughs := 7
	var tile := p.rng.randi() % 2
	for i in boughs + 1:
		var a := i * TAU / boughs + p.rng.randf_range(-0.35, 0.35)
		var out := p.rng.randf_range(1.5, 2.5)
		var at := Vector3(cos(a) * out, p.rng.randf_range(4.3, 6.3), sin(a) * out)
		if i == boughs:                       # the top
			at = Vector3(fork.x, 7.0, fork.z)
		p._stem(PackedVector3Array([fork, fork.lerp(at, 0.5) + Vector3(0, -0.25, 0), at]), 0.085, 0.035, 5 if near else 3)
		var size := Vector3(1.65, 1.15, 1.65) * p.rng.randf_range(0.80, 1.15)
		p.clump(at, size * 0.66, 7 if near else 5, 5 if near else 3, 0.30)
		p.sprays(at, size, 30 if near else 9, 1.45 if near else 2.45, middle, 3.0, tile)
	return p.mesh()
