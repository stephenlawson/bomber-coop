class_name GoblinModel
extends Node3D
## The XF-85 Goblin, a jet fighter small enough for a bomb bay, shaped in code from
## its real measurements: 4.5 m long, 6.4 m from tip to tip, wings that fold up beside
## the canopy, and a hook in front of the windscreen. The nose points to -z.
## Also the trapeze that it hangs on. shaders/goblin.gdshader paints both.

const HOOK := Vector3(0.0, 1.42, -0.95)        # what catches the bar
const EYE := Vector3(0.0, 0.96, 0.22)          # the pilot's
const HINGE := Vector3(0.70, -0.02, 0.0)
const FOLDED := deg_to_rad(94.0)               # a little past upright, to clear the sides of the bay
const LEG := 3.0                               # of the trapeze, from its hinge to the bar
const APART := 0.37
const RAM_FROM := Vector3(APART, 0.50, -1.45)   # the rams that push it down: in the bay, and on the leg
const RAM_ON := Vector3(APART, 0.30, -0.90)
## From front to back: z, half its width, bottom, top.
const BODY := [
	[-2.20, 0.375, -0.400, 0.360], [-2.17, 0.410, -0.438, 0.396], [-2.05, 0.455, -0.495, 0.445], [-1.60, 0.555, -0.620, 0.560], [-1.00, 0.630, -0.720, 0.670], [-0.30, 0.655, -0.760, 0.740],
	[0.40, 0.630, -0.740, 0.750], [1.00, 0.545, -0.640, 0.690], [1.50, 0.425, -0.500, 0.570], [1.95, 0.290, -0.340, 0.410], [2.22, 0.215, -0.235, 0.300],
]
const DUCT := [[-1.45, 0.300, -0.340, 0.300], [-1.80, 0.320, -0.355, 0.315], [-2.10, 0.345, -0.372, 0.332], [-2.20, 0.375, -0.400, 0.360]]
const HOOD := [[-0.92, 0.030, 0.55, 0.700], [-0.72, 0.170, 0.50, 0.860], [-0.45, 0.268, 0.50, 1.030], [-0.10, 0.315, 0.50, 1.150], [0.25, 0.320, 0.50, 1.185], [0.60, 0.285, 0.50, 1.120], [0.95, 0.190, 0.50, 0.950], [1.15, 0.060, 0.50, 0.780]]

static var _made: Dictionary = {}
static var _around := []

var wings: Array[Node3D] = []
var hook: Node3D
var pilot: Node3D
var flame: MeshInstance3D
var cockpit: GoblinCockpit


func _init() -> void:
	prepare()
	var throwing: Array = [_part("body", self)]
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
		var wing := _part("wing%d" % side, pivot)
		wing.position = -pivot.position
		throwing.append(wing)
		wings.append(pivot)
	flame = _part("flame", self)
	cockpit = GoblinCockpit.new()
	add_child(cockpit)
	throwing.append(cockpit.get_node("dull"))
	_stencils()
	for mesh: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
		mesh.layers = Hull.OUTSIDE_LAYER
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for mesh: GeometryInstance3D in throwing:      # so that the sun does not shine through the floor
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


static func _part(which: String, onto: Node3D) -> MeshInstance3D:
	var out := MeshInstance3D.new()
	out.mesh = _made[which]
	onto.add_child(out)
	return out


## Wings: 0 folded up to 1 spread. The hook: 0 down in its groove to 1 up.
func pose(spread: float, hooked: float, burning: float) -> void:
	for side in 2:
		wings[side].rotation.z = (1.0 - smoothstep(0.0, 1.0, spread)) * FOLDED * (1.0 if side == 0 else -1.0)
	hook.rotation.x = -(1.0 - smoothstep(0.0, 1.0, hooked)) * deg_to_rad(113.0)
	flame.visible = burning > 0.05
	var long := 0.25 + burning * randf_range(0.42, 0.50)
	flame.transform = Transform3D(Basis.from_scale(Vector3(1, 1, long)), Vector3(0, 0, 2.35 * (1.0 - long)))


## The swinging frame, lying forward from its hinge along -z.
static func trapeze() -> Node3D:
	prepare()
	var out := Node3D.new()
	_make_trapeze().finish(out)
	# The rams have three stages that slide out of each other.
	var kits := [["dull", 0.036, 0.0], ["bright", 0.026, 0.0], ["bright", 0.018, 0.0]]
	for side: float in [-1.0, 1.0]:
		for i in 3:
			var k := TurretKit.new(Vector3(0, -2, 0))
			k.material("dull", Materials.painted(Color(0.16, 0.17, 0.17), 0.15, 0.3, 0.45))
			k.tube(kits[i][0], Vector3.ZERO, Vector3(0, 0, -0.56), kits[i][1], -1.0, 20)
			k.tube("steel", Vector3(0, 0, -0.56), Vector3(0, 0, -0.585), float(kits[i][1]) + 0.006, -1.0, 20)
			if i != 1:
				k.ball("steel", Vector3(0, 0, 0.0 if i == 0 else -0.585), Vector3.ONE * 0.075)
			var stage := Node3D.new()
			stage.name = "ram%d%d" % [int(side > 0.0), i]
			k.finish(stage)
			out.add_child(stage)
	for mesh: MeshInstance3D in out.find_children("*", "MeshInstance3D", true, false):
		mesh.layers = Hull.OUTSIDE_LAYER
	return out


## Lays the rams between the bay and the swinging frame. swing: how the frame is turned.
static func push(frame: Node3D, swing: Basis) -> void:
	for side in 2:
		var x := Vector3(1.0 if side else -1.0, 1, 1)
		var from := swing.inverse() * (RAM_FROM * x)      # the bay does not swing
		var to := RAM_ON * x
		var turn := Basis.looking_at(to - from, Vector3.RIGHT)
		var spare := maxf(from.distance_to(to) - 0.585, 0.0)
		for i in 3:
			(frame.get_node("ram%d%d" % [side, i]) as Node3D).transform = Transform3D(turn, from - turn.z * spare * i * 0.5)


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
	_shell(st, Mustang._hoops([[-2.20, 0.375, -0.400, 0.360], [-2.212, 0.388, -0.414, 0.373], [-2.203, 0.402, -0.430, 0.388], [-2.17, 0.410, -0.438, 0.396]], 1.0), false, Mustang._flat(Color(0.60, 0.61, 0.62)))      # the rounded lip
	Mustang._loft(st, Mustang._hoops([[-1.47, 0.31, -0.35, 0.31], [-1.45, 0.31, -0.35, 0.31]], 1.0), black)
	Mustang._ball(st, Vector3(0, -0.02, -1.50), Vector3(0.130, 0.130, 0.330), Mustang._flat(Color(0.34, 0.34, 0.35)))
	for i in 23:                   # the vanes behind it, each turned a little
		var way := Vector3(cos(i * TAU / 23.0), sin(i * TAU / 23.0), 0.0)
		var flat := way.cross(Vector3.BACK) * 0.022 + Vector3(0, 0, 0.026)
		var a := Vector3(0, -0.02, -1.50) + way * 0.11
		var b := Vector3(0, -0.02, -1.50) + way * 0.31
		_flat_pane(st, [a - flat, b - flat * 1.4, b + flat * 1.4, a + flat], Vector3.FORWARD, Mustang._flat(Color(0.30, 0.30, 0.31)))
	for i in 3:                    # and three arms that carry the hub
		var way := Vector3(sin(i * TAU / 3.0), cos(i * TAU / 3.0), 0.0)
		Mustang._tube(st, Vector3(0, -0.02, -1.62) + way * 0.10, Vector3(0, -0.02, -1.60) + way * 0.33, 0.020, 0.026, Color(0.34, 0.34, 0.35))
	Mustang._ball(st, Vector3(0, -0.02, -1.83), Vector3(0.035, 0.035, 0.03), Mustang._flat(Color(0.55, 0.42, 0.16)))
	# The jet pipe.
	Mustang._loft(st, Mustang._hoops([[2.16, 0.195, -0.200, 0.262], [2.34, 0.185, -0.185, 0.245]], 1.0), Mustang._flat(Color(0.22, 0.19, 0.17)))
	_shell(st, Mustang._hoops([[2.10, 0.150, -0.148, 0.208], [2.38, 0.172, -0.172, 0.232]], 1.0), true, Mustang._flat(Color(0.13, 0.11, 0.10)))
	_shell(st, Mustang._hoops([[2.30, 0.186, -0.186, 0.246], [2.385, 0.173, -0.173, 0.233]], 1.0), false, Mustang._flat(Color(0.30, 0.25, 0.21)))
	Mustang._loft(st, Mustang._hoops([[2.343, 0.160, -0.158, 0.218], [2.346, 0.160, -0.158, 0.218]], 1.0), black)
	Mustang._ball(st, Vector3(0, 0.030, 2.33), Vector3(0.075, 0.075, 0.085), Mustang._flat(Color(0.20, 0.16, 0.14)))      # the cone in the middle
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
	_fittings(st)
	_groove(st)
	_frames(st)
	_made.body = st.commit()
	for side in 2:
		st = Mustang._begin(skin)
		_wing(st, [[0.70, -0.75, -0.02, 1.72, 0.12], [1.40, -0.22, -0.065, 1.46, 0.11], [2.90, 0.92, -0.160, 0.92, 0.10], [3.12, 1.10, -0.175, 0.80, 0.07], [3.20, 1.26, -0.180, 0.56, 0.02]], 1.0 if side == 0 else -1.0)
		var out := 1.0 if side == 0 else -1.0
		for z: float in [-0.46, 0.08, 0.66]:
			_pipe(st, Vector3(0.70 * out, 0.052, z - 0.05), Vector3(0.70 * out, 0.052, z + 0.045), 0.022, 0.022, steel * 0.9, 14)
			Mustang._tube(st, Vector3(0.70 * out, 0.050, z), Vector3(0.80 * out, 0.026, z), 0.020, 0.020, steel * 0.8)
		Mustang._ball(st, Vector3(3.17 * out, -0.178, 1.30), Vector3(0.050, 0.020, 0.045), Mustang._flat(Color(0.02, 0.45, 0.12) if side == 0 else Color(0.62, 0.02, 0.02)))      # the lamp at the tip
		for x: float in [1.95, 2.75]:      # what moves the aileron
			Mustang._tube(st, Vector3(x * out, -0.16 - 0.04 * (x - 1.9), 1.30 + 0.35 * (x - 1.95)), Vector3(x * out, -0.15 - 0.04 * (x - 1.9), 1.52 + 0.27 * (x - 1.95)), 0.013, 0.010, steel * 0.7)
		_made["wing%d" % side] = st.commit()
	_make_hook(skin)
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
	Mustang._loft(st, rings, Color(1, 1, 1, 0.6))


## The frames of the canopy, the bolts along them and the gas flaps round the jet pipe.
static func _frames(st: SurfaceTool) -> void:
	var frame := Color(0.36, 0.37, 0.37)
	for hoop: Array in [[-0.42, 0.276, 1.045, 0.013], [-0.385, 0.279, 1.060, 0.009], [0.62, 0.283, 1.115, 0.013]]:
		var middle := 0.62
		var bow := func(t: float) -> Vector3: return Vector3(cos(t) * float(hoop[1]), middle + sin(t) * (float(hoop[2]) - middle), hoop[0])
		for i in 28:
			Mustang._tube(st, bow.call(PI * i / 28.0), bow.call(PI * (i + 1.15) / 28.0), hoop[3], hoop[3], frame)
			if i % 2 == 0 and hoop[3] > 0.01:
				var p: Vector3 = bow.call(PI * (i + 0.5) / 28.0)
				var out := Vector3(p.x, p.y - middle, 0).normalized()
				Mustang._tube(st, p + out * 0.010, p + out * 0.0155, 0.0042, 0.0036, Color(0.60, 0.61, 0.62))
	for side: float in [-1.0, 1.0]:      # the two posts of the windscreen, with the thick glass between
		Mustang._tube(st, Vector3(0.085 * side, 0.725, -0.84), Vector3(0.150 * side, 0.985, -0.42), 0.011, 0.011, frame)
		Mustang._tube(st, Vector3(0.262 * side, 0.70, -0.40), Vector3(0.262 * side, 0.70, 0.62), 0.010, 0.010, frame)


## A round pipe with more sides than Mustang's, for what the pilot sees from close by.
static func _pipe(st: SurfaceTool, from: Vector3, to: Vector3, wide: float, end: float, color: Color, sides := 20) -> void:
	var turn := MeshKit.aim((to - from).normalized())
	var rings := []
	for k in 2:
		var ring := PackedVector3Array()
		for i in sides:
			var a := i * TAU / sides
			ring.append([from, to][k] + (turn.x * cos(a) + turn.z * sin(a)) * [wide, end][k])
		rings.append(ring)
	Mustang._loft(st, rings, Mustang._flat(color))


## Half the width, bottom and top of the body here.
static func _row(z: float) -> Vector3:
	if _around.is_empty():
		_around = Mustang._hoops(BODY, 1.0)
	var quarter := Mustang.AROUND / 4
	for r in _around.size() - 1:
		if z <= _around[r + 1][0].z or r == _around.size() - 2:
			var t := clampf(inverse_lerp(_around[r][0].z, _around[r + 1][0].z, z), 0.0, 1.0)
			var sizes := []
			for ring: PackedVector3Array in [_around[r], _around[r + 1]]:
				sizes.append(Vector3(ring[0].x, ring[quarter * 3].y, ring[quarter].y))
			return sizes[0].lerp(sizes[1], t)
	return Vector3.ONE


## How high the skin is above this place.
static func top_at(x: float, z: float) -> float:
	var row := _row(z)
	return (row.y + row.z) * 0.5 + (row.z - row.y) * 0.5 * sqrt(maxf(0.0, 1.0 - pow(x / row.x, 2.0)))


## How far out the skin is at this height.
static func side_at(y: float, z: float) -> float:
	var row := _row(z)
	return row.x * sqrt(maxf(0.0, 1.0 - pow((y - (row.y + row.z) * 0.5) / ((row.z - row.y) * 0.5), 2.0)))


## Small things on the outside: guns, hinges, struts, lights, probes.
static func _fittings(st: SurfaceTool) -> void:
	var steel := Color(0.50, 0.51, 0.52)
	var dark := Color(0.10, 0.10, 0.105)
	for side: float in [-1.0, 1.0]:
		for i in 2:                # the muzzles, in their troughs
			var y := 0.10 + 0.17 * i
			var z := -1.30 + 0.10 * i
			var x := side_at(y, z) * side
			_pipe(st, Vector3(x * 0.94, y, z + 0.10), Vector3(x * 0.985, y, z - 0.085), 0.026, 0.026, dark)
			_pipe(st, Vector3(x * 0.985, y, z - 0.085), Vector3(x * 0.987, y, z - 0.095), 0.029, 0.027, Color(0.24, 0.24, 0.245))
			_pipe(st, Vector3(x * 0.987, y, z - 0.0955), Vector3(x * 0.987, y, z - 0.0965), 0.014, 0.014, Color(0.0, 0.0, 0.0))
		# Three hinges of the folding wing, the ram that lifts it and its lock.
		for z: float in [-0.52, 0.02, 0.60]:
			_pipe(st, Vector3(0.70 * side, 0.052, z - 0.05), Vector3(0.70 * side, 0.052, z + 0.05), 0.022, 0.022, steel * 0.7, 14)
			_pipe(st, Vector3(0.70 * side, 0.052, z - 0.056), Vector3(0.70 * side, 0.052, z - 0.05), 0.014, 0.014, steel * 1.2, 6)
			_pipe(st, Vector3(0.70 * side, 0.052, z + 0.05), Vector3(0.70 * side, 0.052, z + 0.056), 0.014, 0.014, steel * 1.2, 6)
			Mustang._tube(st, Vector3(0.60 * side, 0.030, z), Vector3(0.70 * side, 0.050, z), 0.020, 0.020, steel * 0.6)
		_pipe(st, Vector3(0.56 * side, 0.015, 0.30), Vector3(0.695 * side, 0.035, 0.30), 0.026, 0.026, steel * 0.45)
		_pipe(st, Vector3(0.655 * side, 0.028, 0.30), Vector3(0.735 * side, 0.040, 0.30), 0.014, 0.014, steel * 1.25)
		# Struts from the runner to the belly.
		for z: float in [-1.15, -0.60, -0.05, 0.42]:
			Mustang._tube(st, Vector3(0.0, -0.838, z), Vector3(0.085 * side, _row(z).y + 0.02, z + 0.05), 0.016, 0.022, steel * 0.55)
		# Drains under the engine.
		for i in 2:
			var z := 1.10 + 0.14 * i
			_pipe(st, Vector3(0.10 * side, _row(z).y + 0.06, z), Vector3(0.105 * side, _row(z).y - 0.035, z + 0.05), 0.011, 0.011, dark, 10)
	# The shoe of the runner, worn bright by the grass.
	for i in 14:
		var z := lerpf(-1.26, 0.40, i / 14.0)
		_pipe(st, Vector3(0, -0.856, z), Vector3(0, -0.856, z + 0.112), 0.030, 0.030, steel * (1.25 if i % 7 else 0.5), 12)
	# The mast of the radio, behind the canopy.
	Mustang._loft(st, [
		Mustang._foil(0.13, 0.16, func(along: float, up: float) -> Vector3: return Vector3(up, 0.70, 0.80 + along)),
		Mustang._foil(0.06, 0.14, func(along: float, up: float) -> Vector3: return Vector3(up, 1.02, 0.90 + along))], Mustang._flat(dark))
	# The speed probe: a thick root and a thin end.
	_pipe(st, Vector3(-0.335, -0.02, -2.13), Vector3(-0.345, -0.02, -2.32), 0.017, 0.012, steel)
	_pipe(st, Vector3(-0.345, -0.02, -2.32), Vector3(-0.360, -0.02, -2.78), 0.008, 0.006, steel * 1.2)
	for i in 5:                    # red and white, so that nobody walks into it
		_pipe(st, Vector3(-0.350, -0.02, -2.42 - 0.06 * i), Vector3(-0.352, -0.02, -2.48 - 0.06 * i), 0.0088, 0.0086, Color(0.62, 0.05, 0.04) if i % 2 == 0 else Color(0.8, 0.8, 0.78), 10)


static func _flat_pane(st: SurfaceTool, corners: Array, out: Vector3, color: Color) -> void:
	st.set_color(color)
	var n: Vector3 = (corners[1] - corners[0]).cross(corners[2] - corners[0]).normalized()
	var order := [0, 1, 2, 0, 2, 3]
	if n.dot(out) > 0.0:             # clockwise is the front
		order.reverse()
	for c: int in order:
		st.set_normal(n if n.dot(out) > 0.0 else -n)
		st.set_uv(Vector2.ZERO)
		st.add_vertex(corners[c])


## The groove ahead of the windscreen that the hook lies down in.
static func _groove(st: SurfaceTool) -> void:
	var green := Mustang._flat(Color(0.30, 0.34, 0.20))
	var low := func(z: float) -> float: return remap(z, -2.10, -1.00, 0.345, 0.500)
	for side: float in [-1.0, 1.0]:
		for i in 11:
			var a := lerpf(-2.10, -1.00, i / 11.0)
			var b := lerpf(-2.10, -1.00, (i + 1) / 11.0)
			var x := 0.092 * side
			_flat_pane(st, [Vector3(x, low.call(a), a), Vector3(x, low.call(b), b), Vector3(x, top_at(0.092, b), b), Vector3(x, top_at(0.092, a), a)], Vector3(-side, 0, 0), green)
			Mustang._tube(st, Vector3(x, top_at(0.092, a) - 0.001, a), Vector3(x, top_at(0.092, b) - 0.001, b), 0.006, 0.006, Color(0.55, 0.56, 0.57))
	_flat_pane(st, [Vector3(-0.092, low.call(-2.10), -2.10), Vector3(0.092, low.call(-2.10), -2.10), Vector3(0.092, low.call(-1.0), -1.0), Vector3(-0.092, low.call(-1.0), -1.0)], Vector3.UP, green)
	_flat_pane(st, [Vector3(-0.092, 0.48, -1.0), Vector3(0.092, 0.48, -1.0), Vector3(0.092, 0.72, -1.0), Vector3(-0.092, 0.72, -1.0)], Vector3.FORWARD, green)
	for i in 6:                    # ribs across the floor
		var z := -2.0 + i * 0.17
		Mustang._tube(st, Vector3(-0.092, float(low.call(z)) + 0.004, z), Vector3(0.092, float(low.call(z)) + 0.004, z), 0.008, 0.008, Color(0.30, 0.34, 0.20))
	Mustang._tube(st, Vector3(-0.115, 0.62, -1.16), Vector3(0.115, 0.62, -1.16), 0.024, 0.024, Color(0.40, 0.41, 0.42))      # what the hook turns on


static func _make_hook(skin: Material) -> void:
	var steel := Color(0.50, 0.51, 0.52)
	var gold := Color(0.62, 0.45, 0.10)
	var st := Mustang._begin(skin)
	var tip := HOOK - Vector3(0, 0.62, -1.16)
	for side: float in [-1.0, 1.0]:
		_pipe(st, Vector3(0.066 * side, 0, 0), tip + Vector3(0.020 * side, -0.13, 0.0), 0.024, 0.017, steel)
		_pipe(st, Vector3(0.040 * side, 0, 0), Vector3(0.088 * side, 0, 0), 0.036, 0.036, steel * 0.7)
		_pipe(st, Vector3(0.088 * side, 0, 0), Vector3(0.094 * side, 0, 0), 0.020, 0.020, steel * 1.2, 6)
	for t: float in [0.22, 0.42, 0.62]:
		var wide := lerpf(0.066, 0.020, t)
		_pipe(st, tip * t + Vector3(-wide, 0, 0), tip * t + Vector3(wide, 0, 0), 0.010, 0.010, steel * 0.8, 12)
	# A damper between the legs takes up the jolt.
	_pipe(st, tip * 0.05, tip * 0.36, 0.019, 0.019, Color(0.13, 0.13, 0.135))
	_pipe(st, tip * 0.36, tip * 0.66, 0.010, 0.010, steel * 1.35)
	_pipe(st, tip * 0.33, tip * 0.365, 0.022, 0.022, gold)
	# The block that holds the claw, with its bolts.
	_pipe(st, tip * 0.78, tip + Vector3(0, -0.100, 0), 0.030, 0.034, steel * 0.75)
	for side: float in [-1.0, 1.0]:
		for y: float in [-0.155, -0.125]:
			_pipe(st, tip + Vector3(0.030 * side, y, -0.010), tip + Vector3(0.041 * side, y, -0.010), 0.009, 0.009, steel * 1.2, 6)
	# The claw, open to the front so that it slides onto the bar.
	var bend := PackedVector3Array()
	for i in 25:
		var a := deg_to_rad(-100.0 + i * 9.0)
		bend.append(tip + Vector3(0.0, sin(a) * 0.075, cos(a) * 0.075))
	for i in 24:
		var t := i / 24.0
		_pipe(st, bend[i], bend[i + 1] + (bend[i + 1] - bend[i]) * 0.15, lerpf(0.027, 0.013, t * t), lerpf(0.027, 0.013, pow((i + 1) / 24.0, 2.0)), gold, 16)
	_pipe(st, tip + Vector3(0, -0.11, 0), bend[0], 0.030, 0.027, gold)
	# The gate that snaps shut behind the bar, on its spring.
	_pipe(st, tip + Vector3(-0.034, -0.070, -0.042), tip + Vector3(0.034, -0.070, -0.042), 0.010, 0.010, steel * 1.2, 12)
	_pipe(st, tip + Vector3(0, -0.070, -0.042), tip + Vector3(0, 0.030, -0.066), 0.010, 0.007, steel * 1.1, 12)
	for i in 7:
		_pipe(st, tip + Vector3(0, -0.112 + i * 0.006, -0.040), tip + Vector3(0, -0.109 + i * 0.006, -0.040), 0.011, 0.011, steel * (1.3 if i % 2 else 0.5), 10)
	_made.hook = st.commit()


## The words and numbers on the outside.
func _stencils() -> void:
	var black := Color(0.03, 0.03, 0.03)
	for side: float in [-1.0, 1.0]:
		var out := Basis(Vector3.UP, PI * 0.5 * side)
		cockpit.words("6523", Vector3(0.052 * side, 1.00, 1.74), out, 0.200, black, self)
		cockpit.words("NO STEP", Vector3(0.56 * side, 0.066, 0.45), Basis(Vector3.RIGHT, -PI * 0.5), 0.030, black, self)
		var lean := out * Basis(Vector3.RIGHT, -0.42)
		cockpit.words("U.S. AIR FORCE\nXF-85   46-523\nJET FUEL ONLY", Vector3((side_at(0.33, -0.55) + 0.006) * side, 0.33, -0.55), lean, 0.022, black, self)
		cockpit.words("DANGER\nJET INTAKE", Vector3((side_at(0.02, -1.95) + 0.008) * side, 0.02, -1.95), Basis(Vector3.UP, (PI * 0.5 + 0.20) * side), 0.036, Color(0.55, 0.03, 0.02), self)
		cockpit.words("LIFT HERE", Vector3((side_at(-0.30, 1.30) + 0.006) * side, -0.30, 1.30), out * Basis(Vector3.UP, -0.24 * side) * Basis(Vector3.RIGHT, 0.5), 0.028, black, self)
	for label: Label3D in find_children("*", "Label3D", false, false):
		label.visibility_range_end = 60.0 if label.text == "6523" else 14.0


# --- the trapeze -----------------------------------------------------------

## Welded from tubes, with plates at the joints, pipes for the oil and a padded bar.
static func _make_trapeze() -> TurretKit:
	var k := TurretKit.new(Vector3(0, -2.0, -LEG))
	k.material("yellow", Materials.painted(Color(0.74, 0.52, 0.05), 0.35, 0.0, 0.52))
	k.material("frame", Materials.painted(Color(0.50, 0.515, 0.52), 0.22, 0.45, 0.46))
	k.material("tar", Materials.painted(Color(0.045, 0.045, 0.046), 0.30, 0.0, 0.55))
	const DEEP := 0.26
	const BAYS := 9
	for side: float in [-1.0, 1.0]:
		var x := APART * side
		var out := Vector3(side, 0, 0)
		var low := func(t: float) -> Vector3: return Vector3(x, 0.0, -LEG * t)
		var high := func(t: float) -> Vector3: return Vector3(x, DEEP * (1.0 - 0.65 * t), -LEG * t)
		k.tube("frame", low.call(0.0), low.call(1.0), 0.034, 0.030, 20)
		k.tube("frame", high.call(0.0), high.call(1.0), 0.027, 0.023, 18)
		for i in BAYS + 1:
			var a := i / float(BAYS)
			var b := (i + 1) / float(BAYS)
			k.tube("frame", low.call(a), high.call(a), 0.0145, -1.0, 12)
			if i < BAYS:
				k.tube("frame", high.call(a) if i % 2 == 0 else low.call(a), low.call(b) if i % 2 == 0 else high.call(b), 0.0135, -1.0, 12)
			# A plate where they meet, with four rivets.
			for joint: Array in [[low.call(a), 1.0, i % 2 == 1], [high.call(a), -1.0, i % 2 == 0]]:
				var p: Vector3 = joint[0]
				if joint[2] or i == 0 or i == BAYS:
					k.box("frame", p + Vector3(0, 0.026 * joint[1], 0), Vector3(0.012, 0.085, 0.130), Basis.IDENTITY)
					for d: Vector2 in [Vector2(-0.045, 0.040), Vector2(0.045, 0.040), Vector2(-0.045, 0.058), Vector2(0.045, 0.058)]:
						k.bolt(p + Vector3(0.006 * side, d.y * joint[1], d.x), out, 0.0065, "steel")
						k.bolt(p + Vector3(-0.006 * side, d.y * joint[1], d.x), -out, 0.0065, "steel")
			# Weld beads round the thick tube.
			k.ring("steel", (low.call(a) as Vector3) + Vector3(0, 0.032, 0), 0.0150, 0.0035, Basis(Vector3.RIGHT, PI * 0.5), 14)
		# The bearing at the hinge.
		k.tube("steel", Vector3(x - 0.060, 0, 0), Vector3(x + 0.060, 0, 0), 0.062, -1.0, 28)
		k.tube("copper", Vector3(x - 0.066, 0, 0), Vector3(x + 0.066, 0, 0), 0.044, -1.0, 24)
		k.big_nut(Vector3(x + 0.066 * side, 0, 0), out, 0.026)
		# Pipes for the oil, clipped along the leg.
		for i in 2:
			var y := 0.052 + 0.022 * i
			var inward := Vector3(-0.030 * side, y, 0)
			k.cable("copper" if i == 0 else "bright", [Vector3(x, 0.11, 0.05) + inward * 0.4, (low.call(0.04) as Vector3) + inward, (low.call(0.5) as Vector3) + inward, (low.call(0.94) as Vector3) + inward, (low.call(0.985) as Vector3) + inward * 0.6], 0.0075)
		for i in 8:
			var p: Vector3 = low.call(0.09 + i * 0.115)
			k.ring("steel", p, 0.0345, 0.0050, Basis.IDENTITY, 20)
			k.box("steel", p + Vector3(-0.030 * side, 0.052, 0), Vector3(0.026, 0.052, 0.014))
		# Where the ram pushes, see GoblinModel.trapeze.
		var push := Vector3(x, RAM_ON.y, RAM_ON.z)
		k.box("frame", push + Vector3(0, -0.055, 0), Vector3(0.018, 0.150, 0.120))
		k.tube("steel", push + Vector3(-0.045, 0, 0), push + Vector3(0.045, 0, 0), 0.020, -1.0, 16)
		k.big_nut(push + out * 0.045, out, 0.013)
		# The yellow sleeve at the end, striped, with a rubber buffer behind the bar.
		for i in 6:
			k.tube("yellow" if i % 2 == 0 else "tar", low.call(1.0 - 0.022 * i), low.call(1.0 - 0.022 * (i + 1)), 0.0335, -1.0, 20)
		k.tube("rubber", Vector3(x, -0.030, -LEG + 0.02), Vector3(x, -0.085, -LEG + 0.02), 0.032, 0.026, 18)
		k.tube("steel", Vector3(x, -0.022, -LEG + 0.02), Vector3(x, -0.034, -LEG + 0.02), 0.040, -1.0, 18)
		k.ball("steel", Vector3(x, 0, -LEG), Vector3.ONE * 0.088)
		k.big_nut(Vector3(x + 0.040 * side, 0, -LEG), out, 0.022)
		# A lamp that shines on the bar at dusk.
		k.tube("tar", Vector3(x * 0.90, 0.130, -LEG + 0.10), Vector3(x * 0.86, 0.105, -LEG + 0.055), 0.020, 0.034, 20)
		k.tube("lamp", Vector3(x * 0.86, 0.105, -LEG + 0.055), Vector3(x * 0.859, 0.1045, -LEG + 0.054), 0.030, -1.0, 20)
	k.material("lamp", _lamp())
	# Cross tubes and braces between the two legs.
	const STEPS := 6
	for i in STEPS:
		var z := -LEG * i / STEPS
		var next := -LEG * (i + 1) / STEPS
		var lift := 0.10 if i == 0 else 0.0         # the first one passes over the tail fin
		k.tube("frame", Vector3(-APART, lift, z), Vector3(APART, lift, z), 0.020, -1.0, 16)
		if i % 2 == 0:
			k.tube("frame", Vector3(-APART, DEEP * (1.0 + 0.65 * z / LEG), z), Vector3(APART, DEEP * (1.0 + 0.65 * z / LEG), z), 0.015, -1.0, 12)
		if i < STEPS - 1:
			for way: float in [-1.0, 1.0]:
				k.tube("steel", Vector3(-APART * way, 0.004 * way + lift, z), Vector3(APART * way, 0.004 * way, next), 0.0085, -1.0, 10)
			k.tube("frame", Vector3(0, 0.012 + lift * 0.5, (z + next) * 0.5), Vector3(0, -0.012 + lift * 0.5, (z + next) * 0.5), 0.042, -1.0, 20)       # where the braces cross
	# The bar, in yellow and black so that a pilot sees it from below. The middle is bare steel, polished by the hook.
	for i in 10:
		var a := lerpf(-APART, APART, i / 10.0)
		var b := lerpf(-APART, APART, (i + 1) / 10.0)
		if i != 4 and i != 5:
			k.tube("yellow" if i % 2 == 0 else "tar", Vector3(a, 0, -LEG), Vector3(b, 0, -LEG), 0.030, -1.0, 24)
	k.tube("bright", Vector3(-APART * 0.2, 0, -LEG), Vector3(APART * 0.2, 0, -LEG), 0.026, -1.0, 24)
	for side: float in [-1.0, 1.0]:
		# Collars that keep the hook in the middle.
		var x := APART * 0.2 * side
		k.tube("steel", Vector3(x, 0, -LEG), Vector3(x + 0.018 * side, 0, -LEG), 0.036, 0.050, 24)
		k.tube("steel", Vector3(x + 0.018 * side, 0, -LEG), Vector3(x + 0.028 * side, 0, -LEG), 0.050, -1.0, 24)
		k.bolt(Vector3(x + 0.023 * side, -0.048, -LEG), Vector3.DOWN, 0.008, "bright")
	return k


static func _lamp() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.9, 0.85, 0.7)
	m.emission_enabled = true
	m.emission = Color(1.0, 0.85, 0.6)
	m.emission_energy_multiplier = 1.2
	return m
