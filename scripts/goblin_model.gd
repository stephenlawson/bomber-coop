class_name GoblinModel
extends Node3D
## The XF-85 Goblin, a jet fighter small enough for a bomb bay, shaped in code from
## its real measurements: 4.5 m long, 6.4 m from tip to tip, wings that fold up beside
## the canopy, and a hook in front of the windscreen. The nose points to -z.
## Also the trapeze that it hangs on. shaders/goblin.gdshader paints both.

const HOOK := Vector3(0.0, 1.42, -0.95)        # what catches the bar
const EYE := Vector3(0.0, 0.96, 0.22)          # the pilot's
const HINGE := Vector3(0.70, -0.02, 0.0)
const FOLDED := deg_to_rad(84.0)
const LEG := 3.0                               # of the trapeze, from its hinge to the bar
const APART := 0.40
## From front to back: z, half its width, bottom, top.
const BODY := [
	[-2.20, 0.375, -0.400, 0.360], [-2.17, 0.410, -0.438, 0.396], [-2.05, 0.455, -0.495, 0.445], [-1.60, 0.555, -0.620, 0.560], [-1.00, 0.630, -0.720, 0.670], [-0.30, 0.655, -0.760, 0.740],
	[0.40, 0.630, -0.740, 0.750], [1.00, 0.545, -0.640, 0.690], [1.50, 0.425, -0.500, 0.570], [1.95, 0.290, -0.340, 0.410], [2.22, 0.215, -0.235, 0.300],
]
const DUCT := [[-1.45, 0.300, -0.340, 0.300], [-1.80, 0.320, -0.355, 0.315], [-2.10, 0.345, -0.372, 0.332], [-2.20, 0.375, -0.400, 0.360]]
const HOOD := [[-0.92, 0.030, 0.55, 0.700], [-0.72, 0.170, 0.50, 0.860], [-0.45, 0.268, 0.50, 1.030], [-0.10, 0.315, 0.50, 1.150], [0.25, 0.320, 0.50, 1.185], [0.60, 0.285, 0.50, 1.120], [0.95, 0.190, 0.50, 0.950], [1.15, 0.060, 0.50, 0.780]]

static var _made: Dictionary = {}

var wings: Array[Node3D] = []
var hook: Node3D
var pilot: Node3D
var flame: MeshInstance3D


func _init() -> void:
	prepare()
	_part("body", self)
	_part("hood", self)
	pilot = _part("pilot", self)
	hook = Node3D.new()
	hook.position = Vector3(0, 0.62, -1.16)
	add_child(hook)
	_part("hook", hook)
	for side in 2:
		var pivot := Node3D.new()
		pivot.position = HINGE * Vector3(1.0 if side == 0 else -1.0, 1, 1)
		add_child(pivot)
		_part("wing%d" % side, pivot).position = -pivot.position
		wings.append(pivot)
	flame = _part("flame", self)
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		mesh.layers = Hull.OUTSIDE_LAYER
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _part(which: String, onto: Node3D) -> MeshInstance3D:
	var out := MeshInstance3D.new()
	out.mesh = _made[which]
	onto.add_child(out)
	return out


## Wings: 0 folded up to 1 spread. The hook: 0 down in its groove to 1 up.
func pose(spread: float, hooked: float, burning: float) -> void:
	for side in 2:
		wings[side].rotation.z = (1.0 - smoothstep(0.0, 1.0, spread)) * FOLDED * (1.0 if side == 0 else -1.0)
	hook.rotation.x = -(1.0 - smoothstep(0.0, 1.0, hooked)) * deg_to_rad(68.0)
	flame.visible = burning > 0.05
	var long := 0.25 + burning * randf_range(0.42, 0.50)
	flame.transform = Transform3D(Basis.from_scale(Vector3(1, 1, long)), Vector3(0, 0, 2.35 * (1.0 - long)))


## The swinging frame, lying forward from its hinge along -z.
static func trapeze() -> Node3D:
	prepare()
	var out := Node3D.new()
	var mesh := _part("trapeze", out)
	mesh.layers = Hull.OUTSIDE_LAYER
	return out


# --- shaping ---------------------------------------------------------------

static func prepare() -> void:
	if not _made.is_empty():
		return
	var skin := ShaderMaterial.new()
	skin.shader = preload("res://shaders/goblin.gdshader")
	skin.set_shader_parameter("noise", Materials.noise())
	var black := Mustang._flat(Color(0.03, 0.03, 0.03))
	var steel := Color(0.50, 0.51, 0.52)
	var st := Mustang._begin(skin)
	_shell(st, Mustang._hoops(BODY, 1.0), false, Color(1, 1, 1, 0.2))
	_shell(st, Mustang._hoops(DUCT, 1.0), true, Mustang._flat(Color(0.20, 0.20, 0.21)))
	Mustang._loft(st, Mustang._hoops([[-1.47, 0.31, -0.35, 0.31], [-1.45, 0.31, -0.35, 0.31]], 1.0), black)
	Mustang._ball(st, Vector3(0, -0.02, -1.50), Vector3(0.130, 0.130, 0.330), Mustang._flat(Color(0.34, 0.34, 0.35)))
	for i in 9:                    # the blades behind it
		var way := Vector3(cos(i * TAU / 9.0), sin(i * TAU / 9.0), 0.0)
		Mustang._tube(st, Vector3(0, -0.02, -1.52) + way * 0.10, Vector3(0, -0.02, -1.52) + way * 0.30, 0.016, 0.022, Color(0.25, 0.25, 0.26))
	# The jet pipe.
	Mustang._loft(st, Mustang._hoops([[2.16, 0.195, -0.200, 0.262], [2.34, 0.185, -0.185, 0.245]], 1.0), Mustang._flat(Color(0.22, 0.19, 0.17)))
	Mustang._loft(st, Mustang._hoops([[2.343, 0.160, -0.158, 0.218], [2.346, 0.160, -0.158, 0.218]], 1.0), black)
	# Stubs of the wings, up to where they fold.
	for side: float in [-1.0, 1.0]:
		_wing(st, [[0.40, -0.98, -0.01, 1.86, 0.13], [0.70, -0.75, -0.02, 1.72, 0.12]], side)
		# Two tail fins low, two high.
		_fin(st, side, Vector3(0.24, -0.28, 0.0), Vector3(0.56, -0.62, 0.0), [1.28, 0.92], [1.88, 0.52])
		_fin(st, side, Vector3(0.24, 0.30, 0.0), Vector3(0.74, 0.92, 0.0), [1.10, 1.05], [1.82, 0.62])
		_fin(st, side, Vector3(0.735, 0.90, 0.0), Vector3(0.80, 1.42, 0.0), [1.80, 0.64], [2.10, 0.46])
	_fin(st, 1.0, Vector3(0, 0.40, 0), Vector3(0, 1.46, 0), [0.98, 1.10], [2.02, 0.46])
	# The steel runner underneath, for a landing without wheels.
	var runner := PackedVector3Array([Vector3(0, -0.60, -1.55), Vector3(0, -0.80, -1.30), Vector3(0, -0.845, -0.60), Vector3(0, -0.845, 0.40), Vector3(0, -0.72, 0.90)])
	for i in runner.size() - 1:
		Mustang._tube(st, runner[i], runner[i + 1], 0.035, 0.035, steel * 0.6)
	Mustang._tube(st, Vector3(-0.30, -0.02, -2.12), Vector3(-0.36, -0.02, -2.75), 0.012, 0.006, steel)      # measures the speed
	_cockpit(st)
	_made.body = st.commit()
	for side in 2:
		st = Mustang._begin(skin)
		_wing(st, [[0.70, -0.75, -0.02, 1.72, 0.12], [1.40, -0.22, -0.065, 1.46, 0.11], [2.90, 0.92, -0.160, 0.92, 0.10], [3.12, 1.10, -0.175, 0.80, 0.07], [3.20, 1.26, -0.180, 0.56, 0.02]], 1.0 if side == 0 else -1.0)
		_made["wing%d" % side] = st.commit()
	st = Mustang._begin(skin)
	var root := Vector3(0, 0.62, -1.16)
	var tip := HOOK - root
	for side: float in [-1.0, 1.0]:
		Mustang._tube(st, Vector3(0.07 * side, 0, 0), tip + Vector3(0.018 * side, -0.12, 0.0), 0.030, 0.020, steel)
	for t: float in [0.3, 0.6]:
		Mustang._tube(st, tip * t + Vector3(-0.05, 0, 0), tip * t + Vector3(0.05, 0, 0), 0.014, 0.014, steel)
	var bend := PackedVector3Array()
	for i in 9:                    # open to the front, so that it slides onto the bar
		var a := deg_to_rad(-100.0 + i * 27.0)
		bend.append(tip + Vector3(0.0, sin(a) * 0.075, cos(a) * 0.075))
	for i in 8:
		Mustang._tube(st, bend[i], bend[i + 1], 0.022, 0.022, Color(0.62, 0.45, 0.10))
	Mustang._tube(st, tip + Vector3(0, -0.13, 0), bend[0], 0.026, 0.022, Color(0.62, 0.45, 0.10))
	_made.hook = st.commit()
	st = Mustang._begin(skin)
	var suit := Mustang._flat(Color(0.30, 0.27, 0.17))
	Mustang._ball(st, Vector3(0, 0.62, 0.36), Vector3(0.215, 0.150, 0.130), suit)
	Mustang._ball(st, Vector3(0, 0.93, 0.33), Vector3(0.115, 0.125, 0.130), Mustang._flat(Color(0.74, 0.72, 0.66)))      # a hard helmet
	Mustang._ball(st, Vector3(0, 0.90, 0.25), Vector3(0.068, 0.085, 0.070), Mustang._flat(Color(0.62, 0.44, 0.34)))
	Mustang._ball(st, Vector3(0, 0.86, 0.205), Vector3(0.045, 0.045, 0.048), Mustang._flat(Color(0.12, 0.13, 0.11)))
	_made.pilot = st.commit()
	var glass := ShaderMaterial.new()
	glass.shader = preload("res://shaders/canopy.gdshader")
	st = Mustang._begin(glass)
	Mustang._loft(st, Mustang._hoops(HOOD, 0.95), Color.WHITE)
	_made.hood = st.commit()
	var fire := StandardMaterial3D.new()
	fire.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fire.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	fire.vertex_color_use_as_albedo = true
	st = Mustang._begin(fire)
	Mustang._loft(st, Mustang._hoops([[2.35, 0.120, -0.110, 0.170], [2.60, 0.085, -0.055, 0.115], [3.00, 0.010, 0.020, 0.040]], 1.0), Color(0.20, 0.085, 0.02))
	_made.flame = st.commit()
	_make_trapeze(skin)


## A skin over hoops, open at both ends. Inward shows its inside.
static func _shell(st: SurfaceTool, rings: Array, inward: bool, color: Color) -> void:
	st.set_color(color)
	var many: int = rings[0].size()
	var normal := func(r: int, i: int) -> Vector3:
		var along: Vector3 = rings[mini(r + 1, rings.size() - 1)][i] - rings[maxi(r - 1, 0)][i]
		var round_: Vector3 = rings[r][(i + 1) % many] - rings[r][posmod(i - 1, many)]
		var n := along.cross(round_).normalized()
		var out := Vector3(rings[r][i].x, rings[r][i].y, 0.0)
		return n if (n.dot(out) > 0.0) != inward else -n
	for r in rings.size() - 1:
		for i in many:
			var j := (i + 1) % many
			for three: Array in [[Vector2i(r, i), Vector2i(r + 1, i), Vector2i(r, j)], [Vector2i(r, j), Vector2i(r + 1, i), Vector2i(r + 1, j)]]:
				var p := three.map(func(c: Vector2i) -> Vector3: return rings[c.x][c.y])
				var flip: bool = (p[1] - p[0]).cross(p[2] - p[0]).dot(normal.call(three[0].x, three[0].y)) > 0.0
				for k: int in ([0, 2, 1] if flip else [0, 1, 2]):
					st.set_uv(Vector2.ZERO)
					st.set_normal(normal.call(three[k].x, three[k].y))
					st.add_vertex(p[k])


static func _wing(st: SurfaceTool, table: Array, side: float) -> void:
	Mustang._loft_wing(st, table, side, 0.4)


## A fin between two points. Each end: where its front edge is, and how deep.
static func _fin(st: SurfaceTool, side: float, low: Vector3, high: Vector3, root: Array, tip: Array) -> void:
	var up := (high - low).normalized()
	var aside := up.cross(Vector3.BACK).normalized()
	var rings := []
	for t: float in [0.0, 0.92, 1.0]:
		var at := low.lerp(high, t)
		var front := lerpf(root[0], tip[0], t) + (0.06 if t == 1.0 else 0.0)
		var deep := lerpf(root[1], tip[1], t) * (0.8 if t == 1.0 else 1.0)
		rings.append(Mustang._foil(deep, 0.09 if t < 1.0 else 0.03, func(along: float, thick: float) -> Vector3:
			var p := at + aside * thick
			return Vector3(p.x * side, p.y, front + along)))
	Mustang._loft(st, rings, Mustang._flat(Color(0.60, 0.61, 0.62)))


static func _cockpit(st: SurfaceTool) -> void:
	var black := Mustang._flat(Color(0.035, 0.035, 0.035))
	Mustang._loft(st, Mustang._hoops([[-0.60, 0.215, 0.50, 0.800], [-0.22, 0.270, 0.50, 0.840]], 0.7), black)         # over the dials
	Mustang._loft(st, Mustang._hoops([[-0.22, 0.275, 0.50, 0.752], [0.95, 0.170, 0.50, 0.760]], 0.5), Mustang._flat(Color(0.10, 0.115, 0.09)))
	Mustang._loft(st, Mustang._hoops([[-0.44, 0.040, 0.78, 0.885], [-0.34, 0.040, 0.78, 0.885]], 0.6), black)          # gunsight
	Mustang._loft(st, Mustang._hoops([[0.50, 0.135, 0.60, 1.075], [0.54, 0.135, 0.60, 1.075]], 0.6), Mustang._flat(Color(0.16, 0.19, 0.13)))      # headrest
	var frame := Color(0.42, 0.43, 0.43)
	for hoop: Array in [[-0.42, 0.276, 1.045, 0.016], [0.62, 0.283, 1.115, 0.016]]:
		for i in 12:
			var bow := func(t: float) -> Vector3: return Vector3(cos(t) * float(hoop[1]), 0.62 + sin(t) * (float(hoop[2]) - 0.62), hoop[0])
			Mustang._tube(st, bow.call(PI * i / 12.0), bow.call(PI * (i + 1) / 12.0), hoop[3], hoop[3], frame)
	for side: float in [-1.0, 1.0]:
		Mustang._tube(st, Vector3(0.085 * side, 0.735, -0.84), Vector3(0.150 * side, 0.985, -0.42), 0.012, 0.012, frame)


static func _make_trapeze(skin: Material) -> void:
	var st := Mustang._begin(skin)
	var metal := Color(0.55, 0.56, 0.56)
	const DEEP := 0.26
	for side: float in [-1.0, 1.0]:
		var x := APART * side
		var low := func(t: float) -> Vector3: return Vector3(x, 0.0, -LEG * t)
		var high := func(t: float) -> Vector3: return Vector3(x, DEEP * (1.0 - 0.65 * t), -LEG * t)
		Mustang._tube(st, low.call(0.0), low.call(1.0), 0.032, 0.028, metal)
		Mustang._tube(st, high.call(0.0), high.call(1.0), 0.026, 0.022, metal)
		for i in 8:
			var a := i / 8.0
			var b := (i + 1) / 8.0
			Mustang._tube(st, low.call(a), high.call(a), 0.014, 0.014, metal)
			Mustang._tube(st, high.call(a) if i % 2 == 0 else low.call(a), low.call(b) if i % 2 == 0 else high.call(b), 0.013, 0.013, metal * 0.85)
		Mustang._tube(st, low.call(1.0), high.call(1.0), 0.024, 0.024, metal)
	for i in 5:
		var z := -LEG * i * 0.2
		Mustang._tube(st, Vector3(-APART, 0, z), Vector3(APART, 0, z), 0.018, 0.018, metal)
		var way := 1.0 if i % 2 == 0 else -1.0
		Mustang._tube(st, Vector3(-APART * way, 0, z), Vector3(APART * way, 0, z - LEG * 0.2), 0.012, 0.012, metal * 0.85)
	# The bar itself, in yellow and black, so that a pilot sees it from below.
	for i in 8:
		Mustang._tube(st, Vector3(lerpf(-APART, APART, i / 8.0), 0, -LEG), Vector3(lerpf(-APART, APART, (i + 1) / 8.0), 0, -LEG), 0.030, 0.030, Color(0.70, 0.50, 0.06) if i % 2 == 0 else Color(0.04, 0.04, 0.04))
	_made.trapeze = st.commit()
