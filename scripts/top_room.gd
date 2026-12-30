class_name TopRoom
extends RefCounted
## What a top turret gunner has around: after photographs of the Sperry A-1. The
## toothed ring it turns on, two upright channels with the cast cradle of the sight
## between them, the handles on their round control box, and the cans and belts of the
## guns. The front is -Z, all from where the guns tilt.

const RING := HullB17.TOP_GUNS - B17Guns.TOP      # how far the hinge is above the ring
const WIDE := 0.565
const GRIP := Vector3(0.1387, -0.150, -0.0917)    # the right hand

var _kit: TurretKit


## What only turns.
static func build(eye: Vector3) -> Node3D:
	var room := TopRoom.new()
	room._kit = TurretKit.new(eye)
	room._add_ring()
	room._add_controls()
	for side: float in [-1.0, 1.0]:
		room._add_side(side)
	room._add_dome()
	var node := Node3D.new()
	room._kit.finish(node)
	return node


## What tilts with the guns.
static func build_sight(eye: Vector3) -> Node3D:
	var room := TopRoom.new()
	room._kit = TurretKit.new(eye)
	room._add_cradle()
	room._add_sight()
	var node := Node3D.new()
	room._kit.finish(node)
	return node


func _around(turn: float, far: float, up: float) -> Vector3:
	return Vector3(sin(turn) * far, up, -cos(turn) * far)


## The ring it turns on: a channel with teeth inside, and rollers under it.
func _add_ring() -> void:
	var low := -RING.y
	for part: Array in [["green", WIDE + 0.006, -0.012, 0.012], ["steel", WIDE - 0.012, -0.030, 0.007], ["green", WIDE + 0.002, -0.050, 0.010]]:
		var points := PackedVector3Array()
		for i in 72:
			points.append(_around(i * TAU / 72.0, part[1], low + part[2]))
		_kit.hose(part[0], points, part[3], 8, true)
	for i in 180:
		var turn := i * TAU / 180.0
		var at := _around(turn, WIDE - 0.020, low - 0.030)
		_kit.box("steel", at, Vector3(0.0085, 0.017, 0.013), Basis(Vector3.UP, -turn))
	for i in 12:
		var turn := (i + 0.5) * TAU / 12.0
		var at := _around(turn, WIDE - 0.022, low - 0.068)
		_kit.tube("steel", at - Vector3(0, 0.010, 0), at + Vector3(0, 0.010, 0), 0.019, -1.0, 20)
		_kit.bolt(at - Vector3(0, 0.010, 0), Vector3.DOWN, 0.008)
	for i in 36:
		var at := _around((i + 0.25) * TAU / 36.0, WIDE - 0.004, low - 0.012)
		_kit.bolt(at, -Vector3(at.x, 0, at.z).normalized(), 0.0058)


## The cross tube at the gunner's chest, the round box the handles steer, and its hoses.
func _add_controls() -> void:
	var y := -0.222
	var ends := WIDE - 0.02
	_kit.tube("green", Vector3(-0.42, y, -0.165), Vector3(0.42, y, -0.165), 0.0170, -1.0, 20)
	for side: float in [-1.0, 1.0]:
		_kit.box("green", Vector3(0.43 * side, y, -0.165), Vector3(0.075, 0.052, 0.062))
		_kit.bar("green", Vector3(0.40 * side, y, -0.165), Vector3(ends * 0.90 * side, y - 0.02, -0.240), 0.050, 0.020, Vector3.UP)
		for x: float in [0.10, 0.24, 0.33]:
			_kit.tube("bright", Vector3((x - 0.007) * side, y, -0.165), Vector3((x + 0.007) * side, y, -0.165), 0.0205, -1.0, 16)
			_kit.bolt(Vector3(x * side, y + 0.020, -0.165), Vector3.UP, 0.005)
	var at := Vector3(0, -0.158, -0.150)
	var turn := _kit.facing(at)
	_kit.tube("black", at - turn.z * 0.075, at, 0.056, -1.0, 40)
	_kit.tube("steel", at - turn.z * 0.012, at + turn.z * 0.004, 0.060, 0.058, 40)
	_kit.tube("black", at + turn.z * 0.004, at + turn.z * 0.008, 0.050, 0.048, 40)
	for i in 6:
		var way := turn * Vector3(cos(i * TAU / 6.0), sin(i * TAU / 6.0), 0.0)
		_kit.bar("steel", at + way * 0.016 + turn.z * 0.009, at + way * 0.040 + turn.z * 0.009, 0.007, 0.004, turn.z)
		_kit.bolt(at + turn * Vector3(cos((i + 0.5) * TAU / 6.0), sin((i + 0.5) * TAU / 6.0), 0.0) * 0.054 + turn.z * 0.004, turn.z, 0.0042)
	_kit.tube("bright", at + turn.z * 0.008, at + turn.z * 0.015, 0.010, -1.0, 6)
	# Its bracket: a plate with slots, down to the cross tube.
	_kit.box("worn", Vector3(0, -0.235, -0.128), Vector3(0.120, 0.070, 0.007))
	for i in 7:
		_kit.box("hole", Vector3(-0.036 + i * 0.012, -0.238, -0.1243), Vector3(0.005, 0.036, 0.001))
	# A valve with a red wheel on one side, a gray elbow on the other.
	_kit.tube("bright", at + Vector3(0.055, 0.020, 0), at + Vector3(0.088, 0.020, 0), 0.0075, -1.0, 12)
	_kit.tube("red", at + Vector3(0.076, 0.026, 0), at + Vector3(0.076, 0.044, 0), 0.0165, 0.0145, 10)
	_kit.cable("bright", [at + Vector3(-0.050, 0.010, 0), at + Vector3(-0.080, 0.012, 0), at + Vector3(-0.094, -0.010, 0), at + Vector3(-0.094, -0.060, -0.006)], 0.0095, 12)
	# The handles, their triggers and the arms they turn on.
	for side: float in [-1.0, 1.0]:
		var hand := Vector3(GRIP.x * side, GRIP.y, GRIP.z)
		_kit.tube("brown", hand - Vector3(0, 0.054, 0), hand + Vector3(0, 0.048, 0), 0.0190, 0.0205, 24)
		for i in 7:
			_kit.tube("black", hand + Vector3(0, -0.043 + i * 0.014, 0), hand + Vector3(0, -0.0415 + i * 0.014, 0), 0.0212, -1.0, 24)
		_kit.tube("black", hand + Vector3(0, 0.048, 0), hand + Vector3(0, 0.076, 0), 0.0215, 0.0190, 24)
		_kit.tube("red", hand + Vector3(0, 0.076, 0), hand + Vector3(0, 0.084, 0), 0.0105, 0.0095, 16)
		_kit.box("black", hand + Vector3(0, 0.040, -0.026), Vector3(0.012, 0.040, 0.012))
		_kit.tube("black", hand - Vector3(0, 0.066, 0), hand - Vector3(0, 0.054, 0), 0.0230, -1.0, 24)
		_kit.cable("steel", [hand - Vector3(0, 0.060, 0), hand + Vector3(-0.030 * side, -0.064, -0.020), at + Vector3(0.045 * side, -0.030, -0.030)], 0.0095, 12)
	_kit.cable("copper", [Vector3(-0.10, y + 0.016, -0.150), Vector3(-0.17, y + 0.034, -0.170), Vector3(-0.28, y + 0.024, -0.160), Vector3(-0.41, y + 0.030, -0.170)], 0.0072, 10)
	_kit.cable("rubber", [Vector3(0.10, y + 0.016, -0.180), Vector3(0.20, y + 0.030, -0.182), Vector3(0.30, y + 0.022, -0.180), Vector3(0.41, y + 0.030, -0.170)], 0.0062, 10)


## The uprights beside the sight, and one gun's can, belt, chute and strap.
func _add_side(side: float) -> void:
	# An upright: a channel with holes in it.
	var x := 0.128 * side
	var foot := Vector3(x, -0.262, -0.400)
	var head := Vector3(x, -0.030, -0.330)
	var along := (head - foot).normalized()
	var back := along.cross(Vector3.RIGHT).normalized()
	_kit.bar("green", foot, head, 0.040, 0.006, back)
	for s: float in [-1.0, 1.0]:
		_kit.bar("bright", foot + Vector3(0.019 * s, 0, 0) + back * 0.013, head + Vector3(0.019 * s, 0, 0) + back * 0.013, 0.004, 0.026, back)
	for i in 5:
		var hole := foot.lerp(head, 0.14 + i * 0.18)
		_kit.tube("hole", hole + back * 0.0028, hole + back * 0.0036, 0.0088, -1.0, 18)
	_kit.bar("green", foot, _around(0.235 * side, WIDE - 0.01, -RING.y - 0.03), 0.050, 0.018, Vector3.UP)
	# The knob that cocks the gun, on its block.
	_kit.box("black", head + Vector3(0, 0.012, 0.010), Vector3(0.050, 0.044, 0.040))
	_kit.tube("copper", head + Vector3(0, 0.012, 0.030), head + Vector3(0, 0.012, 0.046), 0.0150, 0.0135, 12)
	_kit.tube("steel", head + Vector3(0, 0.012, 0.046), head + Vector3(0, 0.012, 0.050), 0.0070, -1.0, 12)
	_kit.ribbed_hose([head + Vector3(0.020 * side, -0.012, 0.008), head + Vector3(0.030 * side, -0.080, 0.014), head + Vector3(0.028 * side, -0.170, 0.0), foot + Vector3(0.05 * side, 0.01, 0.02)], 0.0066)
	# The can of rounds under the gun.
	var can := Vector3(0.385 * side, -0.372, 0.015)
	_kit.box("green", can, Vector3(0.140, 0.190, 0.340))
	for z: float in [-0.135, -0.045, 0.045, 0.135]:
		_kit.box("green", can + Vector3(0, 0, z), Vector3(0.148, 0.196, 0.014))
	_kit.box("steel", can + Vector3(0, 0.098, 0), Vector3(0.150, 0.008, 0.350))
	for z: float in [-0.095, 0.095]:          # latches and hinges
		_kit.box("bright", can + Vector3(-0.0755 * side, 0.076, z), Vector3(0.006, 0.040, 0.022))
		_kit.tube("steel", can + Vector3(-0.0790 * side, 0.060, z - 0.013), can + Vector3(-0.0790 * side, 0.060, z + 0.013), 0.0040, -1.0, 12)
	_kit.cable("steel", [can + Vector3(-0.072 * side, 0.030, 0.158), can + Vector3(-0.098 * side, 0.030, 0.150), can + Vector3(-0.098 * side, 0.030, 0.110), can + Vector3(-0.072 * side, 0.030, 0.100)], 0.0046, 10)
	_kit.label(TurretKit.NOTE_STOW, can + Vector3(-0.0752 * side, -0.010, 0.0), Vector2(0.200, 0.0375), Basis(Vector3.UP, -PI * 0.5 * side))
	for z: float in [-0.12, 0.12]:
		_kit.bar("steel", can + Vector3(0.04 * side, 0.09, z), Vector3(0.440 * side, -RING.y - 0.03, z * 1.4), 0.026, 0.006, Vector3(side, 0, 0))
	# The jointed chute from it up into the gun.
	var curve := Curve3D.new()
	curve.add_point(can + Vector3(0, 0.095, -0.070), Vector3.ZERO, Vector3(0, 0.12, 0))
	curve.add_point(Vector3(0.292 * side, 0.030, -0.075), Vector3(0.09 * side, -0.02, 0), Vector3.ZERO)
	var last := curve.sample(0, 0.0)
	for i in range(1, 17):
		var next := curve.sample(0, i / 16.0)
		_kit.bar("steel", last, next, 0.112 if i % 2 else 0.106, 0.030 if i % 2 else 0.025, (next - last).cross(Vector3.BACK))
		last = next
	# Empty cases fall through a canvas chute.
	_kit.sheet("canvas", 28, 14, func(u: float, v: float) -> Vector3:
		var a := u * TAU
		var sag := 0.007 * sin(v * 21.0 + 1.5 * sin(a * 2.0)) * smoothstep(0.0, 0.2, v)
		var out := Vector2(signf(cos(a)) * pow(absf(cos(a)), 0.5) * lerpf(0.032, 0.026, v), signf(sin(a)) * pow(absf(sin(a)), 0.5) * lerpf(0.055, 0.040, v))
		return Vector3(0.222 * side + out.x + sag, lerpf(-0.128, -0.440, v), 0.020 + out.y * (1.0 + sag * 12.0)), true)
	_kit.tube("steel", Vector3(0.222 * side, -0.134, 0.020), Vector3(0.222 * side, -0.127, 0.020), 0.048, -1.0, 4)
	# A web strap to hold on by.
	var strap: Array = [Vector3(0.330 * side, -0.236, -0.300), Vector3(0.300 * side, -0.285, -0.235), Vector3(0.262 * side, -0.300, -0.205), Vector3(0.200 * side, -0.262, -0.190)]
	for i in 3:
		_kit.bar("canvas", strap[i], strap[i + 1], 0.030, 0.003, Vector3(0, 0.7, 0.7))


## Bolts along the dome's front frames, a lamp and its wire.
func _add_dome() -> void:
	for side: float in [-1.0, 1.0]:
		for i in 10:
			var up := lerpf(0.30, 1.62, i / 9.0)
			var at := _dome(0.1615 * side, up, 0.016)
			_kit.bolt(at, -(at + RING).normalized(), 0.0042, "steel")
	var wire: Array = []
	for i in 9:
		wire.append(_dome(0.276, lerpf(0.22, 1.42, i / 8.0), 0.016))
	_kit.cable("rubber", wire, 0.0042, 8)
	for i: int in [1, 4, 7]:
		_kit.box("bright", wire[i], Vector3(0.012, 0.012, 0.008), _kit.facing(wire[i]))
	var lamp: Vector3 = wire[8]
	var turn := _kit.facing(lamp)
	_kit.tube("black", lamp - turn.z * 0.012, lamp + turn.z * 0.022, 0.014, 0.012, 20)
	_kit.tube("red", lamp + turn.z * 0.022, lamp + turn.z * 0.024, 0.0090, -1.0, 20)


## A spot on the inside of the dome, up this far (0 the ring, PI / 2 the top) from the front.
func _dome(x: float, up: float, inside: float) -> Vector3:
	var way := Vector3(0, sin(up), -cos(up))
	var far := 0.4
	for i in 12:                     # as in tools/build_b17_turrets.py
		var p := way * far + Vector3(x, 0, 0)
		far *= pow(pow(Vector2(p.x, p.z).length() / 0.585, 2.7) + pow(absf(p.y) / 0.535, 2.7), -1.0 / 2.7)
	return way * (far - 0.012 - inside) + Vector3(x, 0, 0) - RING


## The cast frame that carries the sight between the guns.
func _add_cradle() -> void:
	const Z := -0.200
	var plate := func(from: Vector2, to: Vector2, wide: float) -> void:
		_kit.bar("green", Vector3(from.x, from.y, Z), Vector3(to.x, to.y, Z), wide, 0.012, Vector3.BACK)
	plate.call(Vector2(-0.146, 0.000), Vector2(0.146, 0.000), 0.024)
	plate.call(Vector2(-0.112, -0.098), Vector2(0.112, -0.098), 0.020)
	for side: float in [-1.0, 1.0]:
		plate.call(Vector2(0.140 * side, 0.010), Vector2(0.140 * side, -0.050), 0.020)
		plate.call(Vector2(0.141 * side, -0.044), Vector2(0.104 * side, -0.102), 0.022)
		plate.call(Vector2(0.020 * side, 0.0), Vector2(0.020 * side, -0.098), 0.012)
		plate.call(Vector2(0.030 * side, -0.090), Vector2(0.090 * side, -0.006), 0.010)
		_kit.box("green", Vector3(0.146 * side, -0.006, Z + 0.004), Vector3(0.018, 0.052, 0.050))
		for y: float in [-0.022, 0.010]:
			_kit.bolt(Vector3(0.137 * side, y, Z + 0.006), Vector3.BACK, 0.0062)
		for x: float in [0.045, 0.080]:
			_kit.bolt(Vector3(x * side, -0.098, Z + 0.006), Vector3.BACK, 0.0042)
	# A thin lip all round makes it look cast.
	_kit.box("green", Vector3(0, 0.0125, Z + 0.008), Vector3(0.290, 0.004, 0.028))
	_kit.box("green", Vector3(0, -0.108, Z + 0.006), Vector3(0.220, 0.004, 0.024))


## The computing sight: a rounded cover on the left, the works on the right with their
## two round windows, and the glass above.
func _add_sight() -> void:
	const FACE := -0.140
	_kit.box("black", Vector3(0.034, 0.050, FACE - 0.060), Vector3(0.088, 0.070, 0.120))
	_kit.box("black", Vector3(0.034, 0.050, FACE - 0.002), Vector3(0.094, 0.076, 0.006))
	# The cover: a bent sheet with a rounded top edge.
	_kit.sheet("black", 1, 14, func(u: float, v: float) -> Vector3:
		var a := lerpf(0.0, PI * 0.5, clampf(v * 2.0 - 0.5, 0.0, 1.0))
		var z := FACE - 0.040 + 0.036 * cos(a) - 0.080 * clampf(v * 4.0 - 3.0, 0.0, 1.0)
		return Vector3(lerpf(-0.096, -0.010, u), 0.046 + 0.036 * sin(a) - 0.034 * clampf(1.0 - v * 4.0, 0.0, 1.0), z), true)
	for x: float in [-0.096, -0.0105]:
		_kit.sheet("black", 1, 14, func(u: float, v: float) -> Vector3:
			var a := lerpf(0.0, PI * 0.5, clampf(v * 2.0 - 0.5, 0.0, 1.0))
			var z := FACE - 0.040 + 0.036 * cos(a) - 0.080 * clampf(v * 4.0 - 3.0, 0.0, 1.0)
			return Vector3(x, lerpf(0.046 + 0.036 * sin(a) - 0.034 * clampf(1.0 - v * 4.0, 0.0, 1.0), 0.012, u), z), true)
	for i in 3:
		_kit.bolt(Vector3(-0.084 + i * 0.031, 0.022, FACE - 0.004), Vector3.BACK, 0.0034)
	for x: float in [0.013, 0.055]:
		_kit.tube("black", Vector3(x, 0.054, FACE), Vector3(x, 0.054, FACE + 0.010), 0.0180, 0.0170, 28)
		_kit.tube("hole", Vector3(x, 0.054, FACE + 0.010), Vector3(x, 0.054, FACE + 0.0106), 0.0135, -1.0, 24)
		_kit.ring("steel", Vector3(x, 0.054, FACE + 0.0106), 0.0145, 0.0012, Basis.IDENTITY, 24)
	_kit.toggle(Vector3(0.034, 0.024, FACE), Basis.IDENTITY, true, 0.75)
	# Knobs for range and the fighter's size, with their flexible shafts.
	for side: float in [-1.0, 1.0]:
		var x := 0.080 if side > 0.0 else -0.097
		_kit.tube("steel", Vector3(x, 0.046, FACE - 0.045), Vector3(x + 0.010 * side, 0.046, FACE - 0.045), 0.012, -1.0, 20)
		_kit.tube("rubber", Vector3(x + 0.010 * side, 0.046, FACE - 0.045), Vector3(x + 0.024 * side, 0.046, FACE - 0.045), 0.0170, 0.0160, 24)
		_kit.cable("rubber", [Vector3(0.060 * side, 0.016, FACE - 0.03), Vector3(0.078 * side, -0.030, FACE - 0.015), Vector3(0.108 * side, -0.075, FACE - 0.02), Vector3(0.118 * side, -0.125, FACE - 0.04)], 0.0052, 10)
	# The glass, leaning in its frame between two posts.
	var z := FACE + 0.002
	for side: float in [-1.0, 1.0]:
		_kit.box("black", Vector3(0.0600 * side, 0.148, z), Vector3(0.0050, 0.126, 0.012))
		_kit.box("black", Vector3(0.0600 * side, 0.092, z - 0.006), Vector3(0.0100, 0.024, 0.026))
		_kit.bolt(Vector3(0.0652 * side, 0.092, z - 0.006), Vector3(side, 0, 0), 0.0052)
	_kit.box("black", Vector3(0, 0.2105, z), Vector3(0.1250, 0.0050, 0.012))
	_kit.box("black", Vector3(0, 0.0880, z), Vector3(0.1250, 0.0060, 0.016))
