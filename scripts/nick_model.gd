class_name NickModel
extends RefCounted
## The Kawasaki Ki-45 Kai Hei "Toryu" (dragon slayer), "Nick" to the Allies: a heavy
## fighter with two engines, shaped in code after a three-view drawing and photos of
## the plane in the Smithsonian. 15 m from tip to tip, 11 m long. The nose points to
## -z. shaders/nick.gdshader paints it.

const BODY_PART := 0.2
const WING := 0.4
const TAILPLANE := 0.6
const FIN := 0.8
const NACELLE := 0.95
const HUB := Vector3(2.02, -0.20, -2.52)       # the right propeller
const BLADES := 2.95                           # from tip to tip
const MUZZLE := Vector3(0.0, -0.01, -3.75)     # of the 37 mm cannon
const OBLIQUE := Vector3(0.13, 1.27, -0.86)    # and of the right one of the two that shoot up
const UP := deg_to_rad(32.0)                   # how steeply those point
const BLACK := Color(0.05, 0.05, 0.05)
const STEEL := Color(0.20, 0.20, 0.21)
const RUST := Color(0.27, 0.17, 0.11)
const BROWN := Color(0.20, 0.115, 0.075)       # spinners and propellers
const COCKPIT := Color(0.24, 0.23, 0.13)
const FRAME := Color(0.20, 0.23, 0.15)
## From front to back: z, half its width, bottom, top.
const BODY := [
	[-3.74, 0.112, -0.120, 0.100], [-3.70, 0.140, -0.152, 0.132], [-3.55, 0.198, -0.222, 0.196], [-3.25, 0.272, -0.322, 0.300], [-2.85, 0.340, -0.425, 0.425], [-2.40, 0.398, -0.508, 0.545],
	[-1.95, 0.438, -0.562, 0.625], [-1.45, 0.462, -0.592, 0.660], [-0.60, 0.470, -0.604, 0.665], [0.40, 0.470, -0.604, 0.660], [1.40, 0.466, -0.596, 0.640], [2.20, 0.452, -0.574, 0.612],
	[3.10, 0.420, -0.520, 0.598], [4.00, 0.368, -0.432, 0.590], [4.85, 0.302, -0.318, 0.584], [5.50, 0.232, -0.196, 0.574], [6.10, 0.166, -0.085, 0.548], [6.60, 0.112, 0.010, 0.500], [6.95, 0.072, 0.090, 0.440], [7.18, 0.036, 0.170, 0.365], [7.28, 0.010, 0.225, 0.310],
]
## The back between the two cockpits is as high as the glass.
const SPINE := [[-0.80, 0.338, 0.42, 1.000], [-0.30, 0.336, 0.42, 1.004], [0.20, 0.332, 0.42, 0.994], [0.66, 0.326, 0.42, 0.972]]
const FRONT_HOOD := [[-1.50, 0.318, 0.42, 0.972], [-1.30, 0.336, 0.42, 1.000], [-1.05, 0.341, 0.42, 1.006], [-0.80, 0.338, 0.42, 1.000]]
const REAR_HOOD := [[0.66, 0.326, 0.42, 0.972], [1.05, 0.314, 0.42, 0.942], [1.50, 0.292, 0.42, 0.896], [1.85, 0.262, 0.42, 0.842], [2.06, 0.226, 0.46, 0.770], [2.14, 0.190, 0.50, 0.690]]
## Behind the engine, around x = HUB.x.
const POD := [[-1.62, 0.500, -0.690, 0.290], [-1.30, 0.520, -0.735, 0.312], [-0.70, 0.520, -0.760, 0.318], [0.00, 0.490, -0.725, 0.290], [0.55, 0.415, -0.635, 0.235], [1.00, 0.290, -0.500, 0.160], [1.35, 0.150, -0.345, 0.065], [1.55, 0.030, -0.215, -0.040]]
const COWL := [[-2.12, 0.375], [-2.26, 0.372], [-2.36, 0.385], [-2.415, 0.415], [-2.430, 0.445], [-2.415, 0.480], [-2.35, 0.520], [-2.22, 0.549], [-2.00, 0.566], [-1.75, 0.572], [-1.58, 0.570]]
const FLAPS := [[-1.575, 0.568], [-1.56, 0.572], [-1.45, 0.588], [-1.30, 0.604], [-1.295, 0.594], [-1.45, 0.574], [-1.56, 0.548]]
const SPINNER := [[-2.90, 0.012], [-2.885, 0.050], [-2.84, 0.098], [-2.76, 0.148], [-2.66, 0.188], [-2.54, 0.216], [-2.42, 0.226], [-2.38, 0.226]]
## Sections from the root out: x, front edge, height, how deep, how thick.
const WINGS := [
	[0.28, -1.52, -0.140, 3.62, 0.110], [0.46, -1.42, -0.130, 3.38, 0.118], [0.62, -1.34, -0.118, 3.08, 0.125], [0.85, -1.30, -0.103, 2.95, 0.125], [1.55, -1.265, -0.055, 2.76, 0.125], [2.67, -1.150, 0.045, 2.40, 0.118],
	[4.12, -1.080, 0.165, 2.03, 0.108], [5.58, -0.995, 0.285, 1.64, 0.098], [6.40, -0.945, 0.352, 1.40, 0.090], [6.80, -0.915, 0.385, 1.24, 0.084], [7.08, -0.860, 0.408, 1.05, 0.076], [7.28, -0.765, 0.424, 0.82, 0.064], [7.42, -0.640, 0.435, 0.55, 0.048], [7.50, -0.490, 0.441, 0.24, 0.024],
]
const TAIL := [[0.03, 5.44, 0.50, 1.53, 0.085], [0.48, 5.59, 0.50, 1.38, 0.088], [1.00, 5.73, 0.50, 1.21, 0.084], [1.52, 5.88, 0.50, 1.04, 0.078], [2.04, 6.07, 0.50, 0.81, 0.068], [2.30, 6.20, 0.50, 0.58, 0.054], [2.48, 6.34, 0.50, 0.34, 0.038], [2.58, 6.46, 0.50, 0.13, 0.018]]
## The same standing up: height, front edge, how deep, how thick.
const RUDDER := [[0.38, 4.86, 2.33, 0.022], [0.46, 5.08, 2.11, 0.038], [0.56, 5.27, 1.92, 0.056], [0.85, 5.47, 1.71, 0.072], [1.21, 5.68, 1.475, 0.078], [1.59, 5.90, 1.18, 0.078], [1.88, 6.09, 0.87, 0.070], [2.03, 6.24, 0.60, 0.056], [2.10, 6.36, 0.36, 0.038], [2.13, 6.46, 0.15, 0.018]]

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
	skin.shader = preload("res://shaders/nick.gdshader")
	skin.set_shader_parameter("noise", Materials.noise())
	var st := Mustang._begin(skin)
	Mustang._loft(st, Mustang._hoops(BODY, 0.95), Color(1, 1, 1, BODY_PART))
	Mustang._loft(st, Mustang._hoops(SPINE, 0.80), Color(1, 1, 1, BODY_PART))
	_turned(st, Vector3(0, -0.01, 0), [[-3.60, 0.050], [-3.75, 0.062], [-3.765, 0.082], [-3.755, 0.100], [-3.70, 0.112]], Mustang._flat(STEEL))
	_turned(st, Vector3(0, -0.01, 0), [[-3.61, 0.001], [-3.61, 0.052]], Mustang._flat(BLACK * 0.2))
	for side: float in [-1.0, 1.0]:
		Mustang._loft_wing(st, WINGS, side, WING)
		Mustang._loft_wing(st, TAIL, side, TAILPLANE)
		_add_engine(st, side)
		_add_oblique(st, side)
	var fin: Array = []
	for step: Array in RUDDER:
		fin.append(Mustang._foil(step[2], step[3], func(along: float, up: float) -> Vector3: return Vector3(up, step[0], step[1] + along)))
	Mustang._loft(st, fin, Color(1, 1, 1, FIN))
	Mustang._tube(st, Vector3(0, 0.99, -0.16), Vector3(0, 1.52, -0.10), 0.026, 0.012, FRAME)                 # radio mast
	Mustang._tube(st, Vector3(0, 1.50, -0.10), Vector3(0, 2.10, 6.40), 0.005, 0.005, BLACK)                  # and its wire
	Mustang._tube(st, Vector3(-3.55, 0.09, -1.02), Vector3(-3.55, 0.06, -1.62), 0.020, 0.012, STEEL)         # measures the speed
	# The tail wheel folds only halfway in.
	Mustang._ball(st, Vector3(0, -0.055, 6.02), Vector3(0.055, 0.125, 0.125), Mustang._flat(BLACK))
	_add_crew(st)
	_made.append(st.commit())
	var glass := ShaderMaterial.new()
	glass.shader = preload("res://shaders/canopy.gdshader")
	st = Mustang._begin(glass)
	Mustang._loft(st, Mustang._hoops(FRONT_HOOD, 0.80), Color.WHITE)
	Mustang._loft(st, Mustang._hoops(REAR_HOOD, 0.80), Color.WHITE)
	_add_windshield(st)
	_made.append(st.commit())


static func _add_engine(st: SurfaceTool, side: float) -> void:
	var at := Vector3(HUB.x * side, HUB.y, 0)
	var paint := Color(1, 1, 1, NACELLE)
	_turned(st, at, COWL, paint)
	_turned(st, at, FLAPS, paint)
	var pod := []
	for ring: PackedVector3Array in Mustang._hoops(POD, 0.92):
		pod.append(ring * Transform3D(Basis.IDENTITY, Vector3(-at.x, 0, 0)))
	Mustang._loft(st, pod, paint)
	# Fourteen cylinders in two rows, in the dark behind the propeller.
	_turned(st, at, [[-1.98, 0.001], [-1.98, 0.40]], Mustang._flat(BLACK * 0.35))
	for row in 2:
		for i in 7:
			var way := Vector3(sin((i + row * 0.5) * TAU / 7.0), cos((i + row * 0.5) * TAU / 7.0), 0)
			var z := -2.22 + row * 0.13
			for k in 5:                       # fins
				Mustang._tube(st, at + way * (0.185 + k * 0.036) + Vector3(0, 0, z), at + way * (0.205 + k * 0.036) + Vector3(0, 0, z), 0.066, 0.060, STEEL * (0.95 if k % 2 == 0 else 0.45))
	_turned(st, at, [[-2.37, 0.001], [-2.37, 0.10], [-2.33, 0.165], [-2.20, 0.195], [-2.05, 0.195]], Mustang._flat(Color(0.30, 0.31, 0.31)))
	_turned(st, at, SPINNER, Mustang._flat(BROWN))
	_turned(st, at, [[-2.38, 0.226], [-2.375, 0.001]], Mustang._flat(BLACK))
	# The stubs of the blades, which do not blur.
	for i in 3:
		var way := Vector3(sin(i * TAU / 3.0 + 0.4 * side), cos(i * TAU / 3.0 + 0.4 * side), 0)
		Mustang._tube(st, at + way * 0.19 + Vector3(0, 0, HUB.z), at + way * 0.34 + Vector3(0, 0, HUB.z), 0.052, 0.046, BROWN)
	# The oil cooler below, and the exhaust on the outside.
	var inlet := func(table: Array, square: float, color: Color) -> void:
		var rings := []
		for ring: PackedVector3Array in Mustang._hoops(table, square):
			rings.append(ring * Transform3D(Basis.IDENTITY, Vector3(-at.x, 0, 0)))
		Mustang._loft(st, rings, color)
	inlet.call([[-1.94, 0.150, -0.905, -0.700], [-1.90, 0.166, -0.922, -0.690], [-1.55, 0.176, -0.925, -0.680], [-1.15, 0.166, -0.890, -0.660], [-0.70, 0.110, -0.800, -0.660]], 0.65, paint)
	inlet.call([[-1.955, 0.130, -0.888, -0.745], [-1.942, 0.130, -0.888, -0.745]], 0.65, Mustang._flat(BLACK * 0.3))
	var pipe := at + Vector3(side * 0.500, -0.215, -1.32)
	Mustang._tube(st, pipe, pipe + Vector3(side * 0.095, -0.030, 0.20), 0.072, 0.066, RUST)
	Mustang._tube(st, pipe + Vector3(side * 0.095, -0.030, 0.20), pipe + Vector3(side * 0.110, -0.036, 0.46), 0.066, 0.060, RUST)
	Mustang._tube(st, pipe + Vector3(side * 0.110, -0.036, 0.461), pipe + Vector3(side * 0.110, -0.036, 0.463), 0.050, 0.050, BLACK * 0.3)


## One of the two 20 mm cannon behind the pilot that shoot up and ahead, into the
## belly of a bomber above.
static func _add_oblique(st: SurfaceTool, side: float) -> void:
	var tip := OBLIQUE * Vector3(side, 1, 1)
	var way := Vector3(0, sin(UP), -cos(UP))
	Mustang._tube(st, tip - way * 0.82, tip - way * 0.34, 0.040, 0.036, STEEL * 0.8)
	Mustang._tube(st, tip - way * 0.34, tip, 0.023, 0.021, STEEL * 0.8)
	Mustang._tube(st, tip - way * 0.05, tip + way * 0.004, 0.031, 0.031, STEEL * 0.6)
	Mustang._ball(st, tip - way * 0.56, Vector3(0.075, 0.030, 0.135), Mustang._flat(BLACK))           # the slot they come out of


static func _add_crew(st: SurfaceTool) -> void:
	var dark := Mustang._flat(COCKPIT * 0.45)
	Mustang._loft(st, Mustang._hoops([[-1.72, 0.27, 0.50, 0.668], [-0.82, 0.30, 0.50, 0.672]], 0.6), dark)
	Mustang._loft(st, Mustang._hoops([[0.68, 0.29, 0.50, 0.668], [2.08, 0.18, 0.50, 0.640]], 0.6), dark)
	Mustang._loft(st, Mustang._hoops([[-1.74, 0.235, 0.55, 0.742], [-1.56, 0.245, 0.55, 0.765]], 0.7), Mustang._flat(BLACK))      # over the dials
	Mustang._tube(st, Vector3(0, 0.74, -1.62), Vector3(0, 0.86, -1.60), 0.030, 0.036, BLACK)                                      # gunsight
	Mustang._loft(st, Mustang._hoops([[-0.88, 0.165, 0.55, 0.930], [-0.84, 0.165, 0.55, 0.930]], 0.6), Mustang._flat(COCKPIT))    # armor behind the head
	Mustang._loft(st, Mustang._hoops([[0.72, 0.200, 0.55, 0.800], [0.96, 0.200, 0.55, 0.800]], 0.5), Mustang._flat(BLACK))        # radio
	for z: float in [-1.06, 1.42]:
		var suit := Mustang._flat(Color(0.26, 0.17, 0.10))
		var y := 0.0 if z < 0.0 else -0.075
		Mustang._ball(st, Vector3(0, 0.600 + y, z), Vector3(0.215, 0.135, 0.130), suit)
		Mustang._ball(st, Vector3(0, 0.690 + y, z), Vector3(0.085, 0.045, 0.085), Mustang._flat(Color(0.42, 0.34, 0.24)))         # fur collar
		Mustang._ball(st, Vector3(0, 0.815 + y, z), Vector3(0.090, 0.112, 0.105), Mustang._flat(Color(0.15, 0.09, 0.055)))
		Mustang._ball(st, Vector3(0, 0.795 + y, z - 0.050), Vector3(0.062, 0.080, 0.070), Mustang._flat(Color(0.62, 0.45, 0.33)))
		Mustang._ball(st, Vector3(0, 0.875 + y, z - 0.078), Vector3(0.072, 0.028, 0.034), Mustang._flat(BLACK))                   # goggles
	# Frames: hoops over the glass, and a rail along each side and the top.
	for table: Array in [FRONT_HOOD, REAR_HOOD]:
		for row: Array in table:
			if row[0] in [-1.05, 1.50]:
				continue
			_hoop_frame(st, row)
		for side: float in [-1.0, 1.0]:
			for i in table.size() - 1:
				for a: float in [0.16, 0.36]:
					Mustang._tube(st, _on(table[i], a, side), _on(table[i + 1], a, side), 0.012, 0.012, FRAME)
	for side: float in [-1.0, 1.0]:
		Mustang._tube(st, Vector3(side * 0.125, 0.630, -2.02), Vector3(side * 0.150, 0.952, -1.51), 0.014, 0.014, FRAME)
		Mustang._tube(st, Vector3(side * 0.125, 0.630, -2.02), Vector3(side * 0.330, 0.610, -1.52), 0.014, 0.014, FRAME)
	Mustang._tube(st, Vector3(-0.125, 0.630, -2.02), Vector3(0.125, 0.630, -2.02), 0.014, 0.014, FRAME)


## A place on a hoop of the glass: 0 is level with its middle, 0.5 the top.
static func _on(row: Array, part: float, side: float) -> Vector3:
	var a := part * PI
	return Vector3(side * pow(cos(a), 0.80) * float(row[1]), (float(row[2]) + float(row[3])) * 0.5 + pow(sin(a), 0.80) * (float(row[3]) - float(row[2])) * 0.5, row[0])


static func _hoop_frame(st: SurfaceTool, row: Array) -> void:
	for side: float in [-1.0, 1.0]:
		for i in 6:
			Mustang._tube(st, _on(row, i / 12.0, side), _on(row, (i + 1) / 12.0, side), 0.015, 0.015, FRAME)


## One flat pane in front of the pilot, and one on each side.
static func _add_windshield(st: SurfaceTool) -> void:
	var foot := Vector3(0.125, 0.630, -2.02)
	var top := Vector3(0.150, 0.952, -1.51)
	var back := Vector3(0.330, 0.610, -1.50)
	var shoulder := Vector3(0.300, 0.810, -1.50)
	var over := Vector3(-1, 1, 1)
	Mustang._pane(st, [foot * over, foot, top, top * over], Vector3(0, 0.6, -1))
	for m: Vector3 in [Vector3.ONE, over]:
		Mustang._pane(st, [foot * m, back * m, shoulder * m, top * m], Vector3(m.x, 0.4, -0.4))


## Something round, as from a lathe: z and how wide, along its outline. The outside
## is on the left of that line, so a lip can curl back inwards.
static func _turned(st: SurfaceTool, at: Vector3, outline: Array, color: Color) -> void:
	const MANY := 40
	var normals := PackedVector2Array()
	for i in outline.size():
		var a: Array = outline[maxi(i - 1, 0)]
		var b: Array = outline[mini(i + 1, outline.size() - 1)]
		normals.append(Vector2(-(float(b[1]) - float(a[1])), float(b[0]) - float(a[0])).normalized())      # z, outwards
	st.set_color(color)
	for i in outline.size() - 1:
		for k in MANY:
			var quad: Array[Array] = []
			for c: Vector2i in [Vector2i(i, k), Vector2i(i + 1, k), Vector2i(i + 1, k + 1), Vector2i(i, k + 1)]:
				var a := c.y * TAU / MANY
				var out := Vector3(cos(a), sin(a), 0)
				quad.append([at + out * float(outline[c.x][1]) + Vector3(0, 0, outline[c.x][0]), (out * normals[c.x].y + Vector3(0, 0, normals[c.x].x)).normalized(), Vector2(float(k) / MANY, 0.0)])
			for three: Array in [[0, 1, 2], [0, 2, 3]]:
				var p: Array = three.map(func(n: int) -> Array: return quad[n])
				var way: Vector3 = (p[1][0] - p[0][0]).cross(p[2][0] - p[0][0])
				if way.length() < 1e-9:
					continue
				if way.dot(p[0][1] + p[1][1] + p[2][1]) > 0.0:      # clockwise is the front
					p = [p[0], p[2], p[1]]
				for one: Array in p:
					st.set_uv(one[2])
					st.set_normal(one[1])
					st.add_vertex(one[0])
