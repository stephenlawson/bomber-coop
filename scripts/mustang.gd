class_name Mustang
extends RefCounted
## Our escort, a P-51D, shaped in code from its real measurements. The nose points to
## -z and the propeller turns round z. shaders/mustang.gdshader paints it.

const AROUND := 36
const BODY_PART := 0.2
const WING := 0.4
const TAILPLANE := 0.6
const FIN := 0.8
const YELLOW := Color(0.80, 0.60, 0.10)
const BLACK := Color(0.05, 0.05, 0.05)
const SOOT := Color(0.20, 0.16, 0.13)
const STEEL := Color(0.22, 0.22, 0.23)
const COCKPIT := Color(0.10, 0.12, 0.09)
## From front to back: z, half its width, bottom, top. Then how square it is.
const SPINNER := [[-3.60, 0.015, -0.015, 0.015], [-3.56, 0.085, -0.085, 0.085], [-3.48, 0.150, -0.150, 0.150], [-3.36, 0.215, -0.215, 0.215], [-3.20, 0.285, -0.285, 0.285], [-3.05, 0.330, -0.330, 0.330], [-2.95, 0.350, -0.350, 0.350]]
const BODY := [
	[-2.94, 0.335, -0.350, 0.350], [-2.90, 0.362, -0.420, 0.368], [-2.60, 0.405, -0.500, 0.405], [-2.00, 0.430, -0.565, 0.455], [-1.20, 0.440, -0.625, 0.505], [-0.45, 0.445, -0.655, 0.545],
	[0.30, 0.445, -0.665, 0.565], [1.00, 0.435, -0.655, 0.580], [1.60, 0.410, -0.630, 0.590], [2.20, 0.365, -0.575, 0.575], [2.90, 0.305, -0.455, 0.545], [3.60, 0.240, -0.310, 0.505], [4.30, 0.175, -0.165, 0.460], [5.00, 0.110, -0.030, 0.420], [5.55, 0.055, 0.080, 0.390], [5.80, 0.020, 0.150, 0.350],
]
const SCOOP := [[0.16, 0.250, -0.985, -0.735], [0.22, 0.285, -1.020, -0.690], [0.60, 0.305, -1.060, -0.600], [1.15, 0.300, -1.060, -0.520], [1.80, 0.265, -0.970, -0.460], [2.40, 0.215, -0.800, -0.400], [2.95, 0.165, -0.610, -0.340], [3.30, 0.110, -0.480, -0.300]]
const CHIN := [[-2.965, 0.120, -0.520, -0.390], [-2.90, 0.150, -0.548, -0.360], [-2.50, 0.175, -0.580, -0.340], [-1.90, 0.165, -0.600, -0.380], [-1.20, 0.100, -0.625, -0.450]]
const HOOD := [[-0.02, 0.262, 0.40, 0.955], [0.20, 0.300, 0.40, 1.010], [0.50, 0.315, 0.40, 1.030], [0.85, 0.310, 0.40, 1.005], [1.25, 0.275, 0.40, 0.930], [1.65, 0.210, 0.42, 0.810], [1.98, 0.125, 0.45, 0.690], [2.18, 0.045, 0.50, 0.610]]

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
	var skin := ShaderMaterial.new()
	skin.shader = preload("res://shaders/mustang.gdshader")
	skin.set_shader_parameter("marks", preload("res://assets/textures/mustang_marks.png"))
	skin.set_shader_parameter("noise", Materials.noise())
	var st := _begin(skin)
	_loft(st, _hoops(SPINNER, 1.0), _flat(YELLOW))
	_loft(st, _hoops(BODY, 0.90), Color(1, 1, 1, BODY_PART))
	_loft(st, _hoops(SCOOP, 0.72), Color(1, 1, 1, BODY_PART))
	_loft(st, _hoops(CHIN, 0.75), Color(1, 1, 1, BODY_PART))
	# The dark mouths of both intakes, just in front of where they close.
	_loft(st, _hoops([[0.150, 0.235, -0.970, -0.750], [0.158, 0.235, -0.970, -0.750]], 0.72), _flat(BLACK * 0.4))
	_loft(st, _hoops([[-2.975, 0.105, -0.508, -0.405], [-2.968, 0.105, -0.508, -0.405]], 0.75), _flat(BLACK * 0.4))
	for side: float in [-1.0, 1.0]:
		_add_exhausts(st, side)
		_loft_wing(st, [
			[0.30, -1.66, -0.500, 3.02, 0.150], [0.62, -1.52, -0.472, 2.86, 0.150], [1.55, -1.225, -0.390, 2.46, 0.145], [3.38, -0.890, -0.230, 1.90, 0.130],
			[5.10, -0.575, -0.080, 1.38, 0.115], [5.42, -0.510, -0.052, 1.28, 0.100], [5.58, -0.450, -0.038, 1.15, 0.060], [5.64, -0.390, -0.033, 1.00, 0.015],
		], side, WING)
		_loft_wing(st, [[0.04, 4.42, 0.40, 1.28, 0.10], [1.00, 4.60, 0.40, 1.03, 0.10], [1.85, 4.76, 0.40, 0.80, 0.09], [1.96, 4.82, 0.40, 0.68, 0.05], [2.00, 4.90, 0.40, 0.55, 0.01]], side, TAILPLANE)
		for x: float in [2.05, 2.27, 2.49]:              # three guns in each wing
			var front := -1.225 + (x - 1.55) * 0.183
			_tube(st, Vector3(x * side, -0.390 + (x - 1.55) * 0.0874, front - 0.10), Vector3(x * side, -0.390 + (x - 1.55) * 0.0874, front + 0.12), 0.021, 0.024, STEEL * 0.6)
	# The fin stands up like a wing on its side, with a long low fillet in front.
	var fin: Array = []
	for step: Array in [[0.36, 2.55, 3.30, 0.020], [0.52, 2.95, 2.95, 0.035], [0.60, 3.55, 2.38, 0.055], [0.74, 4.02, 1.95, 0.075], [1.10, 4.34, 1.60, 0.085], [1.50, 4.64, 1.24, 0.085], [1.68, 4.80, 1.02, 0.070], [1.75, 4.95, 0.76, 0.015]]:
		fin.append(_foil(step[2], step[3], func(along: float, up: float) -> Vector3: return Vector3(up, step[0], step[1] + along)))
	_loft(st, fin, Color(1, 1, 1, FIN))
	_loft(st, _hoops([[4.55, 0.05, -0.02, 0.62], [5.35, 0.05, 0.05, 0.62], [5.98, 0.012, 0.16, 0.62]], 0.8), Color(1, 1, 1, FIN))
	_tube(st, Vector3(0, 0.55, 2.42), Vector3(0, 0.98, 2.52), 0.022, 0.012, STEEL)       # radio mast
	_add_cockpit(st)
	_made.append(st.commit())
	var glass := ShaderMaterial.new()
	glass.shader = preload("res://shaders/canopy.gdshader")
	st = _begin(glass)
	_loft(st, _hoops(HOOD, 0.92), Color.WHITE)
	_add_windshield(st)
	_made.append(st.commit())


static func _begin(look: Material) -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(look)
	return st


## A plain painted part, in the colors as you see them.
static func _flat(color: Color) -> Color:
	var out := color.srgb_to_linear()
	out.a = 0.0
	return out


## Six short pipes in a row, bent back and out.
static func _add_exhausts(st: SurfaceTool, side: float) -> void:
	var plate: Array = []
	for z: float in [-2.52, -1.18]:
		var ring := PackedVector3Array()
		for i in 12:
			ring.append(Vector3(side * (0.415 + (z + 2.52) * 0.012) + cos(i * TAU / 12.0) * 0.022, 0.145 + sin(i * TAU / 12.0) * 0.062, z))
		plate.append(ring)
	_loft(st, plate, _flat(SOOT * 0.7))
	for i in 6:
		var z := -2.40 + i * 0.205
		var x := side * (0.405 + (z + 2.4) * 0.012)
		var pipe: Array = []
		for step: Array in [[0.0, 0.0, 0.030], [0.055, 0.050, 0.036], [0.095, 0.145, 0.040]]:
			var ring := PackedVector3Array()
			for n in 10:
				var a := n * TAU / 10.0
				ring.append(Vector3(x + side * (step[0] + cos(a) * float(step[2]) * 0.62), 0.150 + sin(a) * float(step[2]) * 1.25, z + step[1] - cos(a) * 0.012))
			pipe.append(ring)
		_loft(st, pipe, _flat(SOOT))


## Seat, armor, gunsight, radio and the pilot under the glass.
static func _add_cockpit(st: SurfaceTool) -> void:
	_loft(st, _hoops([[-0.10, 0.245, 0.45, 0.585], [1.95, 0.150, 0.45, 0.615]], 0.6), _flat(COCKPIT * 0.5))
	_loft(st, _hoops([[-0.20, 0.235, 0.50, 0.640], [0.00, 0.235, 0.50, 0.660]], 0.7), _flat(BLACK))         # over the dials
	_loft(st, _hoops([[-0.02, 0.045, 0.64, 0.745], [0.09, 0.045, 0.64, 0.745]], 0.6), _flat(BLACK))          # gunsight
	_loft(st, _hoops([[0.86, 0.150, 0.55, 0.905], [0.90, 0.150, 0.55, 0.905]], 0.6), _flat(COCKPIT))         # armor behind his head
	_loft(st, _hoops([[1.05, 0.165, 0.58, 0.725], [1.55, 0.150, 0.58, 0.715]], 0.5), _flat(COCKPIT * 0.8))   # radio
	var suit := _flat(Color(0.30, 0.25, 0.16))
	_ball(st, Vector3(0, 0.565, 0.62), Vector3(0.215, 0.135, 0.130), suit)
	_ball(st, Vector3(0, 0.665, 0.62), Vector3(0.055, 0.050, 0.055), suit)
	_ball(st, Vector3(0, 0.785, 0.610), Vector3(0.088, 0.112, 0.105), _flat(Color(0.17, 0.10, 0.06)))        # leather helmet
	_ball(st, Vector3(0, 0.765, 0.560), Vector3(0.062, 0.080, 0.070), _flat(Color(0.62, 0.44, 0.34)))
	_ball(st, Vector3(0, 0.730, 0.515), Vector3(0.042, 0.042, 0.045), _flat(Color(0.12, 0.13, 0.11)))        # oxygen mask
	_ball(st, Vector3(0, 0.805, 0.520), Vector3(0.068, 0.026, 0.030), _flat(BLACK))                          # goggles
	# Frames: the arch between windshield and hood, the windshield's edges, and the hood's rail.
	var frame := Color(0.42, 0.43, 0.43)
	for i in 10:
		var a := PI * i / 10.0
		var b := PI * (i + 1) / 10.0
		var bow := func(t: float) -> Vector3: return Vector3(cos(t) * 0.268, 0.56 + sin(t) * 0.398, -0.02)
		_tube(st, bow.call(a), bow.call(b), 0.017, 0.017, frame)
	for side: float in [-1.0, 1.0]:
		_tube(st, Vector3(side * 0.105, 0.545, -0.62), Vector3(side * 0.150, 0.905, -0.03), 0.015, 0.015, frame)
		_tube(st, Vector3(side * 0.105, 0.545, -0.62), Vector3(side * 0.268, 0.560, -0.03), 0.015, 0.015, frame)
		var rail := PackedVector3Array([Vector3(0.300, 0.555, 0.0), Vector3(0.330, 0.560, 0.5), Vector3(0.315, 0.565, 0.95), Vector3(0.250, 0.575, 1.45), Vector3(0.110, 0.585, 2.02), Vector3(0.0, 0.590, 2.22)])
		for i in rail.size() - 1:
			_tube(st, rail[i] * Vector3(side, 1, 1), rail[i + 1] * Vector3(side, 1, 1), 0.017, 0.017, frame)
	_tube(st, Vector3(-0.105, 0.545, -0.62), Vector3(0.105, 0.545, -0.62), 0.015, 0.015, frame)


## A flat armored pane in front and one on each side.
static func _add_windshield(st: SurfaceTool) -> void:
	var top := Vector3(0.150, 0.905, -0.03)
	var foot := Vector3(0.105, 0.545, -0.62)
	var back := Vector3(0.262, 0.560, -0.03)
	var shoulder := Vector3(0.232, 0.770, -0.03)
	var over := Vector3(-1, 1, 1)
	_pane(st, [foot * over, foot, top, top * over], Vector3(0, 0.6, -1))
	_pane(st, [top * over, top, Vector3(0.08, 0.950, -0.03), Vector3(-0.08, 0.950, -0.03)], Vector3(0, 0.6, -1))
	for m: Vector3 in [Vector3.ONE, over]:
		_pane(st, [foot * m, back * m, shoulder * m, top * m], Vector3(m.x, 0.4, -0.4))


static func _pane(st: SurfaceTool, corners: Array, out: Vector3) -> void:
	for i in range(1, corners.size() - 1):
		var three := [corners[0], corners[i], corners[i + 1]]
		var n: Vector3 = (three[1] - three[0]).cross(three[2] - three[0]).normalized()
		if n.dot(out) > 0.0:         # clockwise is the front
			three = [three[0], three[2], three[1]]
		for p: Vector3 in three:
			st.set_color(Color.WHITE)
			st.set_normal(n if n.dot(out) > 0.0 else -n)
			st.add_vertex(p)


## Rounded hoops from a table of measurements, with smooth ones in between.
static func _hoops(table: Array, square: float) -> Array:
	var out := []
	for r in table.size():
		out.append(_hoop(table[r], square))
		if r + 1 < table.size() and table.size() > 2:
			for t: float in [0.33, 0.67]:
				var row := []
				for k in 4:
					var before: float = table[maxi(r - 1, 0)][k]
					var after: float = table[mini(r + 2, table.size() - 1)][k]
					row.append(lerpf(table[r][k], table[r + 1][k], t) if k == 0 else cubic_interpolate_in_time(table[r][k], table[r + 1][k], before, after, t, table[r + 1][0] - table[r][0], table[maxi(r - 1, 0)][0] - table[r][0], table[mini(r + 2, table.size() - 1)][0] - table[r][0]))
				out.append(_hoop(row, square))
	return out


static func _hoop(row: Array, square: float) -> PackedVector3Array:
	var ring := PackedVector3Array()
	for i in AROUND:
		var c := cos(i * TAU / AROUND)
		var s := sin(i * TAU / AROUND)
		ring.append(Vector3(signf(c) * pow(absf(c), square) * float(row[1]), (float(row[2]) + float(row[3])) * 0.5 + signf(s) * pow(absf(s), square) * (float(row[3]) - float(row[2])) * 0.5, row[0]))
	return ring


## A wing's section, from the front edge round to the back and forward again.
static func _foil(chord: float, thick: float, place: Callable) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in AROUND:
		var a := i * TAU / AROUND
		var along := 0.5 - 0.5 * cos(a)
		out.append(place.call(along * chord, thick * chord * 0.5 * sin(a) * (1.35 - 0.75 * along)))
	return out


## Sections from the root out: x, front edge, height, how deep, how thick.
static func _loft_wing(st: SurfaceTool, table: Array, side: float, part: float) -> void:
	var rings := []
	for row: Array in table:
		rings.append(_foil(row[3], row[4], func(along: float, up: float) -> Vector3: return Vector3(row[0] * side, row[2] + up, row[1] + along)))
	_loft(st, rings, Color(1, 1, 1, part))


static func _tube(st: SurfaceTool, from: Vector3, to: Vector3, wide: float, end: float, color: Color) -> void:
	var way := (to - from).normalized()
	var right := way.cross(Vector3.UP if absf(way.y) < 0.9 else Vector3.BACK).normalized()
	var up := right.cross(way)
	var rings := []
	for k in 2:
		var ring := PackedVector3Array()
		for i in 8:
			ring.append([from, to][k] + (right * cos(i * TAU / 8.0) + up * sin(i * TAU / 8.0)) * [wide, end][k])
		rings.append(ring)
	_loft(st, rings, _flat(color))


static func _ball(st: SurfaceTool, at: Vector3, size: Vector3, color: Color) -> void:
	var rings := []
	for r in 8:
		var a := lerpf(0.12, PI - 0.12, r / 7.0)
		var ring := PackedVector3Array()
		for i in 14:
			ring.append(at + Vector3(sin(a) * cos(i * TAU / 14.0), sin(a) * sin(i * TAU / 14.0), -cos(a)) * size)
		rings.append(ring)
	_loft(st, rings, color)


## Joins the hoops into one smooth skin and closes both ends.
static func _loft(st: SurfaceTool, rings: Array, color: Color) -> void:
	var many: int = rings[0].size()
	var middles := PackedVector3Array()
	for ring: PackedVector3Array in rings:
		var sum := Vector3.ZERO
		for p in ring:
			sum += p
		middles.append(sum / many)
	var normals: Array[PackedVector3Array] = []
	for r in rings.size():
		var row := PackedVector3Array()
		for i in many:
			var along: Vector3 = rings[mini(r + 1, rings.size() - 1)][i] - rings[maxi(r - 1, 0)][i]
			var round_: Vector3 = rings[r][(i + 1) % many] - rings[r][posmod(i - 1, many)]
			var n := along.cross(round_).normalized()
			row.append(n if n.dot(rings[r][i] - middles[r]) >= 0.0 else -n)
		normals.append(row)
	st.set_color(color)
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
			st.set_uv(Vector2(0.5 - 0.5 * cos(c.y * TAU / many), absf(points[k].x)))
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
				st.set_uv(Vector2(0.5, absf(three[k].x)))
				st.set_normal(out.normalized())
				st.add_vertex(three[k])
