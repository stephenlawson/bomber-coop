class_name Mustang
extends RefCounted
## Our escort, a P-51D, shaped in code from its real measurements. It is seldom
## seen from closer than a hundred meters. The nose points to -z.

const METAL := Color(0.50, 0.51, 0.52)
const DRAB := Color(0.20, 0.22, 0.15)
const YELLOW := Color(0.80, 0.60, 0.10)
const BLACK := Color(0.05, 0.05, 0.05)
## The body from front to back: z, half its width, bottom, top.
const BODY := [
	[-3.60, 0.02, -0.02, 0.02], [-3.52, 0.12, -0.12, 0.12], [-3.35, 0.23, -0.23, 0.23], [-3.12, 0.32, -0.32, 0.32], [-2.96, 0.36, -0.36, 0.36],
	[-2.94, 0.37, -0.42, 0.39], [-2.40, 0.42, -0.53, 0.45], [-1.60, 0.44, -0.60, 0.50], [-0.80, 0.45, -0.64, 0.55], [0.10, 0.45, -0.66, 0.60],
	[1.00, 0.43, -0.66, 0.62], [1.90, 0.38, -0.62, 0.60], [2.80, 0.31, -0.48, 0.56], [3.80, 0.22, -0.26, 0.50], [4.80, 0.13, -0.05, 0.44], [5.60, 0.06, 0.12, 0.38], [5.95, 0.02, 0.20, 0.32],
]
const CANOPY := [[-0.35, 0.05, 0.50, 0.55], [-0.05, 0.27, 0.45, 0.80], [0.30, 0.33, 0.45, 0.98], [0.80, 0.33, 0.45, 1.02], [1.40, 0.24, 0.45, 0.88], [2.00, 0.12, 0.45, 0.68], [2.30, 0.03, 0.50, 0.58]]
const SCOOP := [[0.00, 0.24, -0.92, -0.55], [0.40, 0.27, -1.00, -0.55], [1.10, 0.27, -1.02, -0.50], [1.90, 0.23, -0.88, -0.45], [2.70, 0.16, -0.60, -0.35]]

static var _made: Array[Mesh] = []


static func make() -> Node3D:
	prepare()
	var out := Node3D.new()
	for mesh in _made:
		var part := MeshInstance3D.new()
		part.mesh = mesh
		out.add_child(part)
	return out


static func prepare() -> void:
	if not _made.is_empty():
		return
	var skin := StandardMaterial3D.new()
	skin.vertex_color_use_as_albedo = true
	skin.vertex_color_is_srgb = true
	skin.metallic = 0.55
	skin.roughness = 0.42
	var st := _begin(skin)
	_loft(st, _hoops(BODY, 1.0), func(p: Vector3) -> Color:
		if p.z < -2.95:
			return YELLOW
		return DRAB if p.z < 0.0 and p.y > 0.26 else METAL)      # no glare for the pilot
	_loft(st, _hoops(SCOOP, 0.8), func(p: Vector3) -> Color: return BLACK if p.z < 0.02 else METAL)
	# Exhausts along the nose.
	for side: float in [-1.0, 1.0]:
		var pipes: Array[PackedVector3Array] = []
		for z: float in [-2.45, -1.35]:
			var ring := PackedVector3Array()
			for i in 8:
				ring.append(Vector3(side * 0.405 + cos(i * TAU / 8.0) * 0.035, 0.16 + sin(i * TAU / 8.0) * 0.045, z))
			pipes.append(ring)
		_loft(st, pipes, func(_p: Vector3) -> Color: return BLACK)
		_loft(st, _surface(Vector3(0.25, -0.46, -1.45), 2.75, Vector3(5.64, -0.02, -0.55), 1.22, 0.15, side), func(p: Vector3) -> Color: return METAL if absf(p.x) < 5.3 else YELLOW)
		_loft(st, _surface(Vector3(0.05, 0.34, 4.55), 1.15, Vector3(2.02, 0.34, 4.85), 0.72, 0.10, side), func(p: Vector3) -> Color: return METAL if absf(p.x) < 1.6 else YELLOW)
	# The fin stands up like a wing on its side.
	var fin: Array[PackedVector3Array] = []
	for step: Array in [[0.30, 3.55, 2.35], [0.55, 4.25, 1.70], [1.10, 4.62, 1.30], [1.62, 4.92, 0.95], [1.74, 5.05, 0.70]]:
		fin.append(_foil(step[2], 0.09, func(along: float, up: float) -> Vector3: return Vector3(up, step[0], step[1] + along)))
	_loft(st, fin, func(p: Vector3) -> Color: return METAL if p.y < 1.45 else YELLOW)
	_made.append(st.commit())
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.10, 0.13, 0.15)
	glass.metallic = 0.4
	glass.roughness = 0.08
	st = _begin(glass)
	_loft(st, _hoops(CANOPY, 1.0), func(_p: Vector3) -> Color: return Color.WHITE)
	_made.append(st.commit())
	# Stars: on the left wing on top, on the right one below, and on both sides of the body.
	var star := StandardMaterial3D.new()
	star.albedo_texture = _star()
	star.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	star.roughness = 0.6
	st = _begin(star)
	_patch(st, Vector3(-3.55, 0.055, -0.25), Vector3(2.10, -0.17, 0), Vector3(0, 0, -1.05), 1.0)
	_patch(st, Vector3(3.55, -0.40, -0.25), Vector3(2.10, 0.17, 0), Vector3(0, 0, -1.05), -1.0)
	for side: float in [-1.0, 1.0]:
		_patch(st, Vector3(side * 0.315, 0.05, 3.05), Vector3(side * -0.13, 0, 1.30), Vector3(0, 0.65, 0), -side)
	_made.append(st.commit())


static func _begin(look: Material) -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(look)
	return st


## Rounded hoops from a table of measurements.
static func _hoops(table: Array, square: float) -> Array[PackedVector3Array]:
	var out: Array[PackedVector3Array] = []
	for row: Array in table:
		var ring := PackedVector3Array()
		for i in 24:
			var a := i * TAU / 24.0
			var c := cos(a)
			var s := sin(a)
			ring.append(Vector3(signf(c) * pow(absf(c), square) * float(row[1]), (float(row[2]) + float(row[3])) * 0.5 + signf(s) * pow(absf(s), square) * (float(row[3]) - float(row[2])) * 0.5, row[0]))
		out.append(ring)
	return out


## A wing's section, from the front edge round to the back and forward again.
static func _foil(chord: float, thick: float, place: Callable) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in 20:
		var a := i * TAU / 20.0
		var along := 0.5 - 0.5 * cos(a)
		var up := thick * chord * 0.5 * sin(a) * (1.35 - 0.75 * along)
		out.append(place.call(along * chord, up))
	return out


static func _surface(root: Vector3, chord: float, tip: Vector3, tip_chord: float, thick: float, side: float) -> Array[PackedVector3Array]:
	var out: Array[PackedVector3Array] = []
	for part: float in [0.0, 0.25, 0.5, 0.75, 0.94, 0.985, 1.0]:
		var at := root.lerp(tip, part)
		var wide := lerpf(chord, tip_chord, part)
		var thin := thick * lerpf(1.0, 0.75, part) * (1.0 if part < 0.95 else (0.6 if part < 0.99 else 0.08))
		out.append(_foil(wide, thin, func(along: float, up: float) -> Vector3: return Vector3(at.x * side, at.y + up, at.z + along)))
	return out


## Joins the hoops into one smooth skin and closes both ends.
static func _loft(st: SurfaceTool, rings: Array[PackedVector3Array], paint: Callable) -> void:
	var many := rings[0].size()
	var middles := PackedVector3Array()
	for ring in rings:
		var sum := Vector3.ZERO
		for p in ring:
			sum += p
		middles.append(sum / many)
	var normals: Array[PackedVector3Array] = []
	for r in rings.size():
		var row := PackedVector3Array()
		for i in many:
			var along := rings[mini(r + 1, rings.size() - 1)][i] - rings[maxi(r - 1, 0)][i]
			var round_ := rings[r][(i + 1) % many] - rings[r][posmod(i - 1, many)]
			var n := along.cross(round_).normalized()
			row.append(n if n.dot(rings[r][i] - middles[r]) >= 0.0 else -n)
		normals.append(row)
	var put := func(corners: Array) -> void:
		var points: Array[Vector3] = []
		var facing := Vector3.ZERO
		for c: Vector2i in corners:
			points.append(rings[c.x][c.y])
			facing += normals[c.x][c.y]
		var way := (points[1] - points[0]).cross(points[2] - points[0])
		if way.length() < 1e-9:
			return
		for k: int in ([0, 1, 2] if way.dot(facing) < 0.0 else [0, 2, 1]):
			var c: Vector2i = corners[k]
			st.set_color(paint.call((points[0] + points[1] + points[2]) / 3.0))
			st.set_normal(normals[c.x][c.y])
			st.add_vertex(points[k])
	for r in rings.size() - 1:
		for i in many:
			var j := (i + 1) % many
			put.call([Vector2i(r, i), Vector2i(r + 1, i), Vector2i(r, j)])
			put.call([Vector2i(r, j), Vector2i(r + 1, i), Vector2i(r + 1, j)])
	for end: int in [0, rings.size() - 1]:
		var out := middles[end] - middles[1 if end == 0 else end - 1]
		for i in range(1, many - 1):
			var three: Array[Vector3] = [rings[end][0], rings[end][i], rings[end][i + 1]]
			var way := (three[1] - three[0]).cross(three[2] - three[0])
			for k: int in ([0, 1, 2] if way.dot(out) < 0.0 else [0, 2, 1]):
				st.set_color(paint.call(three[0]))
				st.set_normal(out.normalized())
				st.add_vertex(three[k])


static func _patch(st: SurfaceTool, middle: Vector3, right: Vector3, up: Vector3, way: float) -> void:
	var n := right.cross(up).normalized() * way      # outward
	var corners := [Vector2(0, 0), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0), Vector2(0, 1), Vector2(1, 1)]
	if way < 0.0:
		corners.reverse()
	for c: Vector2 in corners:
		st.set_uv(Vector2(c.x, 1.0 - c.y))
		st.set_normal(n)
		st.add_vertex(middle + right * (c.x - 0.5) + up * (c.y - 0.5))


## The star and bars, two times as wide as high.
static func _star() -> ImageTexture:
	const TALL := 96
	var blue := Color(0.05, 0.08, 0.17)
	var white := Color(0.82, 0.82, 0.80)
	var points := PackedVector2Array()
	for i in 10:
		var r := 0.42 if i % 2 == 0 else 0.42 * 0.382
		points.append(Vector2(sin(i * PI / 5.0), -cos(i * PI / 5.0)) * r)
	var picture := Image.create(TALL * 2, TALL, true, Image.FORMAT_RGBA8)
	for y in TALL:
		for x in TALL * 2:
			var p := Vector2((x + 0.5) / TALL - 1.0, (y + 0.5) / TALL - 0.5)
			var color := Color(blue, 0.0)
			if p.length() < 0.46:
				color = white if Geometry2D.is_point_in_polygon(p, points) else blue
			elif absf(p.x) < 0.90 and absf(p.y + 0.02) < 0.15:
				color = white if absf(p.x) < 0.85 and absf(p.y + 0.02) < 0.10 else blue
			picture.set_pixel(x, y, color)
	picture.generate_mipmaps()
	return ImageTexture.create_from_image(picture)
