class_name BallRoom
extends RefCounted
## What a ball turret gunner has around: after photographs of the Sperry A-2 from its
## door. The round window sits between the gunner's feet in a cast ring, ribs run out
## from it between the small windows, the computing sight hangs over it, the switch box
## is at the upper left, oxygen at the lower right, and below is the seat's armor plate.
## The front is -Z, all from where the ball tilts.

const FAR := 0.6045                 # the same as in tools/build_b17_turrets.py
const FLAT := 0.470
const WINDOW := 0.268

var _kit: TurretKit


static func build(eye: Vector3) -> Node3D:
	var room := BallRoom.new()
	room._kit = TurretKit.new(eye)
	room._add_frame()
	room._add_shelf()
	room._add_sight()
	room._add_switches()
	room._add_oxygen()
	room._add_seat()
	for side: float in [-1.0, 1.0]:
		room._add_gun_mount(side)
	room._add_cables()
	var node := Node3D.new()
	room._kit.finish(node)
	# The light that falls in through the door's window behind the gunner.
	var light := OmniLight3D.new()
	light.position = Vector3(0.0, 0.16, 0.22)
	light.light_color = Color(0.92, 0.96, 1.0)
	light.light_energy = 0.30
	light.light_specular = 0.3
	light.omni_range = 0.95
	light.omni_attenuation = 0.8
	light.light_cull_mask = Hull.OUTSIDE_LAYER
	node.add_child(light)
	return node


## A spot on the inside of the ball: the way round the window in degrees (0 is right,
## 90 up), how far from its middle along the skin, and how far in from the skin.
func _on(turn: float, away: float, inside := 0.0) -> Vector3:
	var a := away / FAR
	var way := Vector3(sin(a) * cos(deg_to_rad(turn)), sin(a) * sin(deg_to_rad(turn)), -cos(a))
	return way * (minf(FAR, FLAT / maxf(absf(way.x), 0.000001)) - 0.012 - inside)


## The cast ring round the window and the ribs.
func _add_frame() -> void:
	_kit.sheet("cast", 72, 3, func(u: float, v: float) -> Vector3:
		return _on(u * 360.0, lerpf(WINDOW + 0.004, WINDOW + 0.050, v), 0.016 if v < 0.99 else 0.0))
	_kit.sheet("cast", 72, 1, func(u: float, v: float) -> Vector3: return _on(u * 360.0, WINDOW + 0.004, 0.016 * (1.0 - v)))
	for i in 24:
		var at := _on(i * 15.0 + 7.5, WINDOW + 0.030, 0.016)
		_kit.bolt(at, -at.normalized(), 0.0052)
	for turn: float in [-147.0, -109.0, -71.0, -33.0, 33.0, 71.0, 109.0, 147.0]:
		var points := PackedVector3Array()
		for i in 7:
			points.append(_on(turn, lerpf(WINDOW + 0.045, 0.545, i / 6.0), 0.010))
		for i in 6:
			_kit.bar("cast", points[i], points[i + 1], 0.040, 0.022, -points[i])
			_kit.bar("cast", points[i] * 0.965, points[i + 1] * 0.965, 0.012, 0.024, -points[i])
		for i: int in [1, 3, 5]:
			for side: float in [-3.0, 3.0]:
				var at := _on(turn + side * 0.8, lerpf(WINDOW + 0.045, 0.545, i / 6.0), 0.021)
				_kit.bolt(at, -at.normalized(), 0.0042)
	var last := _on(0.0, 0.535, 0.010)
	for i in range(1, 73):
		var next := _on(i * 5.0, 0.535, 0.010)
		_kit.bar("cast", last, next, 0.034, 0.020, -next)
		last = next


## The heavy cross beam over the window, with the turret's motors and wiring behind it.
func _add_shelf() -> void:
	const LOW := 0.268
	const DEEP := -0.415
	_kit.box("green", Vector3(0, LOW + 0.030, DEEP), Vector3(0.580, 0.060, 0.008))
	_kit.box("green", Vector3(0, LOW + 0.003, DEEP + 0.020), Vector3(0.600, 0.006, 0.040))
	_kit.box("green", Vector3(0, LOW + 0.060, DEEP + 0.028), Vector3(0.550, 0.007, 0.056))
	_kit.sheet("green", 2, 2, func(u: float, v: float) -> Vector3: return Vector3(lerpf(-1.0, 1.0, u) * lerpf(0.150, 0.275, v), LOW + lerpf(0.21, 0.058, v), DEEP + lerpf(0.09, 0.0, v)))
	for i in 11:
		_kit.bolt(Vector3(-0.260 + i * 0.052, LOW + 0.030, DEEP + 0.004), Vector3.BACK, 0.0050)
	for x: float in [-0.14, 0.14]:
		_kit.bar("green", Vector3(x, LOW + 0.205, DEEP + 0.092), Vector3(x, LOW + 0.066, DEEP + 0.010), 0.010, 0.014, Vector3.BACK)
	# The motor that tilts the ball and its gear case.
	for x: float in [-1.0, 1.0]:
		var at := Vector3(0.200 * x, LOW + 0.110, DEEP + 0.090)
		_kit.tube("cast", at - Vector3(0.065, 0, 0), at + Vector3(0.065, 0, 0), 0.040, -1.0, 32)
		for k in 5:
			_kit.tube("cast", at + Vector3(-0.045 + k * 0.022, 0, 0), at + Vector3(-0.040 + k * 0.022, 0, 0), 0.044, -1.0, 32)
		_kit.tube("steel", at + Vector3(0.065 * x, 0, 0), at + Vector3(0.090 * x, 0, 0), 0.026, 0.022, 24)


## The computing sight: a deep box with the glass the gunner looks through hanging
## below it, between two wire guards.
func _add_sight() -> void:
	var face := -0.205
	_kit.box("black", Vector3(0, 0.150, face - 0.080), Vector3(0.128, 0.116, 0.160))
	_kit.box("green", Vector3(0.118, 0.176, face - 0.095), Vector3(0.108, 0.080, 0.130))
	_kit.box("black", Vector3(0, 0.088, face - 0.062), Vector3(0.104, 0.012, 0.110))
	_kit.label(TurretKit.SIGHT, Vector3(0, 0.150, face + 0.0008), Vector2(0.112, 0.108), Basis.IDENTITY)
	_kit.toggle(Vector3(0, 0.1525, face), Basis.IDENTITY, false, 1.1)
	for x: float in [-1.0, 1.0]:
		_kit.box("black", Vector3(0.0665 * x, 0.150, face - 0.004), Vector3(0.006, 0.122, 0.014))
	_kit.box("black", Vector3(0, 0.2105, face - 0.004), Vector3(0.139, 0.006, 0.014))
	_kit.box("black", Vector3(0, 0.0915, face - 0.004), Vector3(0.139, 0.006, 0.014))
	# The knob the gunner dials a fighter's size in with, and the cord to the pedal.
	_kit.tube("rubber", Vector3(-0.072, 0.115, face - 0.030), Vector3(-0.090, 0.115, face - 0.030), 0.017, 0.016, 24)
	_kit.tube("bright", Vector3(-0.090, 0.115, face - 0.030), Vector3(-0.092, 0.115, face - 0.030), 0.009, -1.0, 20)
	# Frame of the glass.
	var z := face - 0.060
	for x: float in [-1.0, 1.0]:
		_kit.box("black", Vector3(0.0560 * x, 0.020, z), Vector3(0.0046, 0.128, 0.012))
		_kit.box("black", Vector3(0.0560 * x, 0.074, z), Vector3(0.0085, 0.022, 0.020))
		var guard := PackedVector3Array()
		for p: Vector3 in [Vector3(0.0640, 0.090, 0.012), Vector3(0.0665, 0.040, 0.026), Vector3(0.0665, -0.010, 0.036), Vector3(0.0655, -0.042, 0.034),
				Vector3(0.0645, -0.050, 0.020), Vector3(0.0645, -0.040, 0.004), Vector3(0.0645, 0.010, -0.004), Vector3(0.0640, 0.090, -0.010)]:
			guard.append(Vector3(p.x * x, p.y, z + p.z))
		_kit.cable("black", Array(guard), 0.0030, 8)
	_kit.box("black", Vector3(0, -0.044, z), Vector3(0.1166, 0.0046, 0.012))


## The gunner's switches, with their cable down to the heated suit.
func _add_switches() -> void:
	var at := Vector3(-0.272, 0.196, -0.295)
	var turn := _kit.facing(at, 0.05)
	_kit.cabinet("black", TurretKit.SWITCHES, at, Vector3(0.158, 0.128, 0.075), turn)
	for i in 3:
		var spot := at + turn * Vector3((-160.0 + i * 160.0) / 512.0 * 0.156, 0.0, 0.0)
		_kit.toggle(spot, turn, i < 2, 1.05)
	var lamp := at + turn * Vector3((40.0 - 256.0 + 20.0) / 512.0 * 0.156, 0.050, 0.0)
	_kit.tube("bright", lamp, lamp + turn.z * 0.005, 0.0082, -1.0, 20)
	_kit.ball("red", lamp + turn.z * 0.006, Vector3(0.0125, 0.0125, 0.0125))
	_kit.bar("steel", at - turn.z * 0.06 + turn.y * 0.05, Vector3(-0.39, 0.29, -0.30), 0.020, 0.005, turn.z)
	# Across from it: the box for the gun heaters, with its row of holes.
	at = Vector3(0.282, 0.200, -0.300)
	turn = _kit.facing(at, -0.10)
	_kit.box("worn", at - turn.z * 0.035, Vector3(0.150, 0.095, 0.070), turn)
	_kit.box("worn", at - turn.z * 0.003, Vector3(0.162, 0.107, 0.004), turn)
	for i in 9:
		for y: float in [-0.037, 0.037]:
			var spot := at + turn * Vector3(-0.060 + i * 0.015, y, -0.0002)
			_kit.tube("hole", spot, spot + turn.z * 0.0006, 0.0038, -1.0, 12)
	_kit.label(TurretKit.PLATE, at + turn * Vector3(0.022, 0.0, 0.0006), Vector2(0.070, 0.044), turn)
	_kit.toggle(at + turn * Vector3(-0.045, 0.0, -0.001), turn, true, 1.1)
	# How far the ball is tilted.
	at = Vector3(0.226, 0.138, -0.400)
	_kit.dial(at, 0.030, _kit.facing(at))
	_kit.bar("cast", at + Vector3(0, 0, -0.03), _on(33.0, 0.36, 0.0), 0.022, 0.010, Vector3.BACK)
	# The oval box that turns it, by the window's other side.
	at = Vector3(-0.262, 0.074, -0.415)
	turn = _kit.facing(at)
	_kit.box("cast", at - turn.z * 0.02, Vector3(0.050, 0.062, 0.040), turn)
	for y: float in [-0.016, 0.016]:
		_kit.tube("bright", at + turn.y * y, at + turn.y * y + turn.z * 0.006, 0.0085, -1.0, 6)


## The regulator on its slanted plate at the gunner's right knee, and the ribbed hose
## that lies along the bottom of the window.
func _add_oxygen() -> void:
	var at := Vector3(0.335, -0.205, -0.275)
	var turn := _kit.facing(at, -0.32)
	_kit.box("worn", at - turn.z * 0.004, Vector3(0.108, 0.176, 0.006), turn)
	_kit.label(TurretKit.OXYGEN, at, Vector2(0.105, 0.171), turn)
	for spot: Vector2 in [Vector2(640, 136), Vector2(640, 318)]:
		var middle := at + turn * Vector3((spot.x - 640.0) / 256.0 * 0.105, (208.0 - spot.y) / 416.0 * 0.171, 0.0015)
		_kit.ring("steel", middle, 0.0330, 0.0032, turn)
		_kit.tube("black", middle - turn.z * 0.050, middle - turn.z * 0.008, 0.030, 0.034, 24)
	_kit.bar("cast", at - turn.z * 0.012 + turn.y * 0.05, _on(-14.0, 0.50, 0.0), 0.030, 0.010, turn.z)
	_kit.cable("copper", [at - turn.z * 0.05 - turn.y * 0.03, at + Vector3(0.05, -0.07, -0.02), _on(-28.0, 0.53, 0.05), _on(10.0, 0.60, 0.05)], 0.0042)
	_kit.ribbed_hose([at + turn * Vector3(-0.045, -0.070, -0.030), Vector3(0.235, -0.268, -0.375), Vector3(0.140, -0.262, -0.440),
		Vector3(0.050, -0.268, -0.455), Vector3(-0.040, -0.286, -0.430), Vector3(-0.110, -0.335, -0.360), Vector3(-0.150, -0.400, -0.280)], 0.0135)


## The armor plate below the window, its scalloped edge, and the cushion on it.
func _add_seat() -> void:
	var edge := func(x: float) -> float:       # its upper edge follows the window, with a shoulder on each side
		var arc := -sqrt(maxf(0.305 * 0.305 - x * x, 0.0))
		return lerpf(arc, -0.262 - 0.055 * smoothstep(0.175, 0.225, absf(x)), smoothstep(0.075, 0.155, absf(x)))
	var top := func(u: float) -> Vector3:
		var x := lerpf(-0.225, 0.225, u)
		return Vector3(x, edge.call(x), -0.455 + 0.30 * x * x)
	_kit.sheet("worn", 48, 6, func(u: float, v: float) -> Vector3:
		return (top.call(u) as Vector3).lerp(Vector3(lerpf(-0.235, 0.235, u), -0.50, -0.16), v), true)
	var rim: Array = []
	for i in 33:
		rim.append(top.call(i / 32.0))
	_kit.cable("steel", rim, 0.0040, 10)
	for x: float in [-0.205, 0.205]:
		for t: float in [0.10, 0.45, 0.8]:
			var at: Vector3 = (top.call(0.5 + x / 0.45) as Vector3).lerp(Vector3(x, -0.50, -0.16), t)
			_kit.bolt(at, Vector3(0, 0.76, 0.65).normalized(), 0.0062)
	# A pad that has seen use. It sags between its seams.
	var pad := func(u: float, v: float) -> Vector3:
		var x := lerpf(-0.178, 0.178, u)
		var round_ := minf(minf(u, 1.0 - u) * 9.0, minf(v, 1.0 - v) * 9.0)
		var on := Vector3(x, -0.345 + 0.012 * sin(u * 9.0), -0.385).lerp(Vector3(x, -0.505, -0.155), v)
		return on + Vector3(0, 0.76, 0.65) * (0.030 * sqrt(clampf(round_, 0.0, 1.0)) + 0.004 * sin(u * 14.0 + v * 5.0))
	_kit.sheet("print", 40, 20, pad, false, false, TurretKit.CUSHION)
	# Steel rests for the feet, on both sides of the window.
	for side: float in [-1.0, 1.0]:
		var at := Vector3(0.275 * side, -0.280, -0.370)
		var turn := Basis.from_euler(Vector3(-0.75, 0.0, 0.32 * side))
		_kit.box("steel", at, Vector3(0.092, 0.150, 0.006), turn)
		for i in 7:
			_kit.box("rubber", at + turn * Vector3(0, -0.060 + i * 0.020, 0.0045), Vector3(0.086, 0.007, 0.005), turn)
		for x: float in [-0.044, 0.044]:
			_kit.bar("steel", at + turn * Vector3(x, 0.075, 0), at + turn * Vector3(x, -0.075, 0), 0.004, 0.022, turn.z)
		_kit.bar("cast", at - turn.z * 0.004, _on(-38.0 if side > 0.0 else -142.0, 0.52, 0.0), 0.026, 0.012, turn.x)


## What carries one gun: a cast fork with its big nuts, the cover the barrel goes
## through, the chute the rounds come down, and the handle that cocks it.
func _add_gun_mount(side: float) -> void:
	var gun := 0.3357 * side
	_kit.box("cast", Vector3(gun - 0.052 * side, -0.092, -0.385), Vector3(0.052, 0.046, 0.090))
	_kit.box("cast", Vector3(gun, -0.108, -0.385), Vector3(0.130, 0.022, 0.074))
	_kit.big_nut(Vector3(gun - 0.056 * side, -0.070, -0.375), Vector3.UP, 0.017)
	_kit.big_nut(Vector3(gun - 0.056 * side, -0.116, -0.375), Vector3.DOWN, 0.017)
	_kit.tube("copper", Vector3(gun - 0.078 * side, -0.092, -0.352), Vector3(gun - 0.112 * side, -0.092, -0.352), 0.009, -1.0, 16)
	_kit.bar("cast", Vector3(gun - 0.05 * side, -0.10, -0.42), _on(-20.0 if side > 0.0 else -160.0, 0.33, 0.0), 0.050, 0.020, Vector3.BACK)
	# The dust cover.
	_kit.sheet("canvas", 28, 12, func(u: float, v: float) -> Vector3:
		var a := u * TAU
		var wide := lerpf(0.060, 0.118, sqrt(v)) + 0.005 * sin(v * 19.0)
		return (Vector3(gun, 0.010, lerpf(-0.345, -0.475, v)) + Vector3(cos(a), sin(a), 0) * wide).limit_length(FAR - 0.020), true)
	# Rounds come down a jointed chute from the cans over the gunner's shoulders.
	var last := Vector3(gun, 0.108, -0.190)
	for i in range(1, 15):
		var t := i / 14.0
		var next := Vector3(gun + 0.030 * side * t * t, 0.108 + 0.26 * t, -0.190 + 0.05 * sin(t * PI * 0.5))
		_kit.bar("steel", last, next, 0.100 if i % 2 else 0.094, 0.034 if i % 2 else 0.029, Vector3.BACK)
		last = next
	# The cocking handle hangs on its cable from a pulley.
	var wheel := Vector3(0.246 * side, -0.112, -0.415)
	var turn := _kit.facing(wheel)
	_kit.box("cast", wheel - turn.z * 0.006, Vector3(0.062, 0.030, 0.020), turn)
	_kit.box("hole", wheel + turn.z * 0.0045, Vector3(0.044, 0.013, 0.002), turn)
	_kit.tube("steel", wheel - turn.x * 0.018, wheel + turn.x * 0.018, 0.006, -1.0, 16)
	var hand := Vector3(0.252 * side, -0.190, -0.385)
	_kit.cable("steel", [wheel + turn.z * 0.004, (wheel + hand) * 0.5 + Vector3(0, 0, 0.008), hand + Vector3(0, 0.050, 0)], 0.0016, 6)
	_kit.pull(hand, _kit.facing(hand, 0.22 * side), 0.92, "red")


## The loose wiring all photographs are full of.
func _add_cables() -> void:
	var out := Vector3(-0.215, 0.120, -0.275)
	_kit.cable("rubber", [out, Vector3(-0.176, 0.020, -0.360), Vector3(-0.190, -0.110, -0.385), Vector3(-0.180, -0.240, -0.375), Vector3(-0.235, -0.360, -0.290)], 0.0058, 10)
	_kit.cable("rubber", [out + Vector3(-0.045, -0.005, 0.0), Vector3(-0.235, 0.040, -0.330), Vector3(-0.205, -0.050, -0.350), Vector3(-0.222, -0.150, -0.400), _on(-152.0, 0.47, 0.01), _on(-160.0, 0.58, -0.01)], 0.0040, 8)
	for x: float in [0.0, 0.045]:
		_kit.tube("black", out - Vector3(x, 0.006, 0.0), out - Vector3(x, 0.030, 0.012), 0.0095, 0.0080, 16)
	_kit.cable("rubber", [Vector3(0.150, 0.150, -0.330), Vector3(0.205, 0.128, -0.350), Vector3(0.235, 0.150, -0.330), Vector3(0.265, 0.145, -0.310)], 0.0050, 8)
	_kit.cable("wire", [Vector3(0.345, 0.150, -0.270), Vector3(0.302, 0.118, -0.350), Vector3(0.262, 0.110, -0.420)], 0.0022, 6)
	_kit.cable("wire", [Vector3(0.10, 0.262, -0.402), Vector3(0.19, 0.232, -0.420), Vector3(0.235, 0.160, -0.430), Vector3(0.225, 0.050, -0.475)], 0.0024, 6)
	_kit.cable("copper", [Vector3(-0.10, 0.262, -0.402), Vector3(-0.16, 0.236, -0.420), Vector3(-0.205, 0.150, -0.455), Vector3(-0.240, 0.095, -0.430)], 0.0030, 6)
	_kit.cable("copper", [_on(170.0, 0.33, 0.012), _on(195.0, 0.345, 0.012), _on(212.0, 0.40, 0.012), _on(214.0, 0.52, 0.012)], 0.0034, 6)
	for at: Vector3 in [Vector3(0.19, 0.232, -0.425), Vector3(-0.16, 0.236, -0.425)]:
		_kit.box("steel", at, Vector3(0.010, 0.016, 0.010))
