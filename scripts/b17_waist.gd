class_name B17Waist
extends B17Shapes
## The B-17's waist and the long crawl to the tail, after photographs: bare aluminium,
## the ball turret hanging from its column, ammunition trays under the gunners'
## windows, oxygen, the crew's door and the tail gunner's ammunition.

const FLOOR := HullB17.FLOOR
const BACK := HullB17.FLOOR_BACK
const TAIL := HullB17.TAIL_WALL
const BALL_Z := -0.10
## What nobody walks through: middle and size.
const SOLIDS := [
	[Vector3(0.0, 0.40, BALL_Z), Vector3(0.20, 2.30, 0.20)], [Vector3(-0.56, -0.36, -0.60), Vector3(0.30, 0.80, 0.30)],
]


func build() -> void:
	_use_paints()
	_add_column()
	_add_tank()
	for side: float in [-1.0, 1.0]:
		_add_tray(side)
		_add_post(side)
	_add_entry()
	for z: float in [2.72, 3.08]:
		var place := _hung(-1.0, 0.32, z, 0.110)
		_bottle(place * Vector3(0, -0.20, 0), place.basis.y, 0.42, 0.075)
	_add_round_wall(BACK + 0.02, -0.20, 0.43)
	_add_round_wall(TAIL, 0.02, 0.38)
	_add_tail_ammunition()
	_finish("waist", 14.0)


## The ball hangs from the roof on a column. A low ring closes the floor around it.
func _add_column() -> void:
	var foot := Vector3(0, FLOOR, BALL_Z)
	_lathe(_kit, "metal", [Vector2(0.440, 0.0), Vector2(0.440, 0.060), Vector2(0.430, 0.072), Vector2(0.385, 0.072), Vector2(0.380, 0.062), Vector2(0.380, 0.0)], Transform3D(Basis.IDENTITY, foot), 64)
	for i in 28:
		var a := i * TAU / 28.0
		_rivet(_kit, "rivets_metal", foot + Vector3(cos(a) * 0.408, 0.072, sin(a) * 0.408), Vector3.UP, 0.0075)
	var top := _hull.skin(BALL_Z, 0.0, 0.004).y
	_case("dull", Transform3D(Basis.IDENTITY, Vector3(0, (top + FLOOR + 0.42) * 0.5, BALL_Z)), Vector3(0.100, top - FLOOR - 0.42, 0.100), 0.010)
	_case("metal", Transform3D(Basis.IDENTITY, Vector3(0, top - 0.030, BALL_Z)), Vector3(0.300, 0.028, 0.240), 0.006)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:              # braces up to the roof
			_kit.bar("metal", Vector3(0.050 * x, top - 0.26, BALL_Z + 0.03 * z), Vector3(0.150 * x, top - 0.035, BALL_Z + 0.09 * z), 0.030, 0.008, Vector3(x, 0, 0))
			_screw("steel", Vector3(0.150 * x, top - 0.045, BALL_Z + 0.11 * z), Vector3.DOWN, 0.009)
	_case("dull", Transform3D(Basis.IDENTITY, Vector3(0, FLOOR + 0.42, BALL_Z)), Vector3(0.190, 0.130, 0.150), 0.012)
	for x: float in [-1.0, 1.0]:                  # the yoke down to the ring
		var arm := _curve([Vector3(0.080 * x, FLOOR + 0.43, BALL_Z), Vector3(0.24 * x, FLOOR + 0.40, BALL_Z), Vector3(0.36 * x, FLOOR + 0.26, BALL_Z), Vector3(0.408 * x, FLOOR + 0.070, BALL_Z)], 18)
		for i in arm.size() - 1:
			var along := (arm[i + 1] - arm[i]).normalized()
			_kit.bar("dull", arm[i] - along * 0.003, arm[i + 1] + along * 0.003, 0.080, 0.034, along.cross(Vector3.BACK))
		_kit.box("steel", Vector3(0.408 * x, FLOOR + 0.082, BALL_Z), Vector3(0.060, 0.022, 0.130))
	# Oxygen and power for the ball, down the column.
	for h: Array in [["rubber", 0.030, 0.0085], ["loom", 0.006, 0.0070], ["bright", -0.020, 0.0050], ["rubber", -0.038, 0.0060]]:
		_hose_run(h[0], [Vector3(h[1], top - 0.03, BALL_Z + 0.060), Vector3(h[1], 0.60, BALL_Z + 0.062), Vector3(h[1] * 1.4, 0.0, BALL_Z + 0.064), Vector3(h[1] * 2.0, FLOOR + 0.44, BALL_Z + 0.088), Vector3(h[1] * 3.0, FLOOR + 0.20, BALL_Z + 0.18), Vector3(h[1] * 2.0, FLOOR + 0.02, BALL_Z + 0.24)], h[2])
	for y: float in [1.05, 0.55, 0.05]:
		_kit.box("steel", Vector3(0, y, BALL_Z + 0.055), Vector3(0.104, 0.016, 0.030))
	_plate(Transform3D(Basis.IDENTITY, Vector3(0, 0.80, BALL_Z + 0.051)), Vector3.ZERO, 0.075, 0.050, "BALL TURRET\nSTOW GUNS AFT\nBEFORE LANDING")
	# Its spare rounds, in a tall box with a chute.
	var box := Vector3(-0.56, FLOOR + 0.38, -0.60)
	_case("metal", Transform3D(Basis.IDENTITY, box), Vector3(0.290, 0.760, 0.260), 0.012)
	for y: float in [-0.33, 0.0, 0.33]:
		for i in 7:
			_rivet(_kit, "rivets_metal", box + Vector3(-0.12 + i * 0.04, y, 0.130), Vector3.BACK, 0.0055)
	_case("metal", Transform3D(Basis.IDENTITY, box + Vector3(0, 0.386, 0)), Vector3(0.306, 0.018, 0.276), 0.005)
	for z: float in [-0.08, 0.08]:
		_kit.box("steel", box + Vector3(0.150, 0.360, z), Vector3(0.012, 0.060, 0.030))
	_words("CAL .50\n500 RDS", Transform3D(Basis.IDENTITY, box + Vector3(0, 0.17, 0.1315)), 0.030, Color(0.08, 0.08, 0.09))
	_chute([box + Vector3(0.05, 0.10, 0.13), box + Vector3(0.09, 0.11, 0.22), box + Vector3(0.20, -0.06, 0.30), Vector3(-0.33, FLOOR + 0.09, -0.33)])


## A jointed metal chute for a belt of cartridges.
func _chute(points: Array[Vector3]) -> void:
	var line := _curve(points, 26)
	for i in line.size() - 1:
		var along := (line[i + 1] - line[i]).normalized()
		var side := along.cross(Vector3.UP).normalized()
		_kit.bar("metal", line[i], line[i + 1] - along * 0.003, 0.092, 0.026, side.cross(along))
		_kit.bar("dull", line[i] - along * 0.001, line[i] + along * 0.004, 0.100, 0.032, side.cross(along))


## The big oxygen tank high on the left, held by black straps.
func _add_tank() -> void:
	var at := _wall(-1.0, 0.83, -0.42, 0.155)
	_bottle(at, Vector3.BACK, 0.86, 0.110, false)
	for z: float in [0.18, 0.66]:
		_kit.tube("rubber", at + Vector3(0, 0, z - 0.022), at + Vector3(0, 0, z + 0.022), 0.1135, -1.0, 32)
		var wall := _wall(-1.0, 0.83, at.z + z, 0.0)
		_kit.bar("metal", at + Vector3(0, 0.0, z), wall.lerp(at + Vector3(0, 0, z), 0.30), 0.050, 0.110, Vector3.UP)
	_hose_run("bright", [at + Vector3(0, 0, 0.89), at + Vector3(0.0, -0.03, 0.96), _wall(-1.0, 0.62, 0.60, 0.05), _wall(-1.0, 0.40, 0.78, 0.05), _wall(-1.0, 0.36, 1.10, 0.05)], 0.0055)


## A tray of belted rounds under each window, and the board that holds it.
func _add_tray(side: float) -> void:
	var from := 1.32
	var to := 2.22
	var y := -0.235
	var mid := (from + to) * 0.5
	var x := minf(absf(_wall(side, y - 0.09, from, 0.055).x), absf(_wall(side, y - 0.09, to, 0.055).x)) - 0.065
	var at := Vector3(x * side, y, mid)
	_kit.box("ply", at - Vector3(0, 0.085, 0), Vector3(0.130, 0.012, to - from))
	for s: float in [-1.0, 1.0]:
		_kit.box("ply", at + Vector3(0.060 * s, 0.0, 0), Vector3(0.011, 0.180, to - from))
		_kit.box("ply", at + Vector3(0, 0, s * (to - from) * 0.5), Vector3(0.130, 0.180, 0.012))
	for z: float in [from + 0.03, to - 0.03]:
		_kit.box("metal", Vector3(at.x - side * 0.0665, y, z), Vector3(0.003, 0.182, 0.035))
		for h: float in [-0.06, 0.06]:
			_screw("steel", Vector3(at.x - side * 0.068, y + h, z), Vector3(-side, 0, 0), 0.0055)
		_kit.bar("metal", Vector3(at.x, y - 0.095, z), _wall(side, y - 0.13, z, 0.0), 0.030, 0.006, Vector3.UP)
		_kit.bar("metal", Vector3(at.x + side * 0.06, y + 0.07, z), _wall(side, y + 0.09, z, 0.0), 0.030, 0.006, Vector3.UP)
	_words("CAL .50", Transform3D(Basis(Vector3.UP, -PI * 0.5 * side), Vector3(at.x - side * 0.0665, y + 0.01, mid)), 0.045, Color(0.09, 0.08, 0.07))
	# Folds of the belt lie on top, points outward.
	var many := int((to - from - 0.05) / ROUND_APART)
	for i in many:
		var lift := 0.052 + 0.010 * sin(i * 0.55)
		_rounds.append(Transform3D(Basis(Vector3.UP, PI if side > 0.0 else 0.0), Vector3(at.x, y + lift, from + 0.035 + i * ROUND_APART)))


## What each gunner plugs in to: interphone, oxygen, heated suit.
func _add_post(side: float) -> void:
	var jack := _hung(side, 0.56, 1.10, 0.062)
	_box_with_screws("panel", jack, Vector3(0.120, 0.150, 0.064))
	_knob(jack, Vector3(0, 0.030, 0.032), 0.020, 0.5 * side)
	_plate(jack, Vector3(0, -0.026, 0.0325), 0.085, 0.020, "INTERPHONE")
	_kit.ball("red", jack * Vector3(0.035, 0.060, 0.034), Vector3.ONE * 0.012)
	var meter := _hung(side, 0.22, 1.06, 0.056)
	_kit.tube("gray", meter * Vector3(0, 0, -0.03), meter * Vector3(0, 0, 0.026), 0.055, 0.047, 32)
	_dial(meter, Vector3(0, 0.0, 0.026), 0.027, 0.66)
	var hose := _curve([meter * Vector3(0, -0.045, 0), meter * Vector3(0.0, -0.17, 0.02), meter * Vector3(0.05, -0.27, 0.07), meter * Vector3(0.10, -0.20, 0.10), meter * Vector3(0.10, -0.06, 0.05)], 44)
	_kit.hose("rubber", hose, 0.0105, 8)
	for i in range(1, 44, 1):
		_kit.tube("rubber", hose[i] - (hose[i + 1] - hose[i]) * 0.22, hose[i] + (hose[i + 1] - hose[i]) * 0.22, 0.0138, -1.0, 8)
	_hose_run("loom", [jack * Vector3(0, 0.075, -0.01), _wall(side, 0.76, 1.09, 0.03), _wall(side, 0.88, 1.16, 0.03), _wall(side, 0.98, 1.45, 0.05), _wall(side, 0.98, 2.00, 0.05), _wall(side, 0.92, 2.33, 0.03)], 0.0050)
	# The armor plate the gunner stands behind.
	var plate := _hung(side, -0.02, 2.50, 0.020)
	if side < 0.0:
		_case("olive", plate, Vector3(0.24, 0.40, 0.008), 0.003)
		for x: float in [-0.10, 0.10]:
			for y: float in [-0.17, 0.17]:
				_screw("steel", plate * Vector3(x, y, 0.004), plate.basis.z, 0.010)


## The crew's door, behind the right window.
func _add_entry() -> void:
	const E := B17Shell.ENTRY
	var key := "metal"
	for z: float in [E[0] + 0.16, (E[0] + E[1]) * 0.5, E[1] - 0.16]:
		var line := PackedVector3Array()
		for i in 13:
			line.append(_hull.skin(z, deg_to_rad(lerpf(E[2] + 5.0, minf(E[3] - 5.0, 116.0), i / 12.0)), 0.012))
		for i in 12:
			var up := (_hull.skin(z, atan2(line[i].x, line[i].y - _hull.middle(z)), 0.3) - line[i]).normalized()
			_kit.bar(key, line[i], line[i + 1], 0.044, 0.018, up)
			_rivet(_kit, "rivets_metal", line[i] + up * 0.009, up, 0.0050)
	for degrees: float in [84.0, 104.0]:              # hinges on its front edge
		var at := _hull.skin(E[0] - 0.012, deg_to_rad(degrees), 0.026)
		var along := (_hull.skin(E[0] - 0.012, deg_to_rad(degrees + 4.0), 0.026) - at).normalized()
		_kit.tube("steel", at - along * 0.055, at + along * 0.055, 0.011, -1.0, 14)
	var lock := _hung(1.0, 0.02, E[1] - 0.09, 0.030)
	_case("dull", lock, Vector3(0.090, 0.120, 0.026), 0.006)
	_kit.tube("steel", lock * Vector3(0, 0, 0.013), lock * Vector3(0, 0, 0.045), 0.012, -1.0, 16)
	_kit.pill("red", lock * Vector3(0, 0, 0.045), lock * Vector3(0.115, -0.012, 0.045), 0.0095)
	var pull := _hung(1.0, 0.34, E[1] + 0.09, 0.052)
	_handle(pull, Vector3(0, 0, -0.02), 0.22)
	_words("EMERGENCY RELEASE\nPULL RED HANDLE", _hung(1.0, 0.225, (E[0] + E[1]) * 0.5 - 0.17, 0.010), 0.018, Color(0.45, 0.05, 0.04))


## A wall across the body with a round doorway in it.
func _add_round_wall(z: float, y: float, wide: float) -> void:
	const MANY := 96
	var middle := Vector3(0, y, z)
	for face: float in [-1.0, 1.0]:
		var rows: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
		var rim: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array(), PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
		for i in MANY:
			var a := i * TAU / MANY
			var way := Vector3(sin(a), cos(a), 0)
			rows[0].append(middle + way * wide + Vector3(0, 0, 0.008 * face))
			rows[1].append(_hull._to_skin(middle, a, z) + Vector3(0, 0, 0.008 * face))
			for k in 5:
				var p: Vector2 = [Vector2(0.045, 0.009), Vector2(0.043, 0.014), Vector2(0.010, 0.015), Vector2(0.0, 0.036), Vector2(-0.006, 0.0)][k]
				rim[k].append(middle + way * (wide + p.x) + Vector3(0, 0, p.y * face))
			if i % 4 == 0:
				_rivet(_kit, "rivets_metal", middle + way * (wide + 0.028) + Vector3(0, 0, 0.0145 * face), Vector3(0, 0, face), 0.0055)
				var edge := _hull._to_skin(middle, a, z)
				_rivet(_kit, "rivets_metal", edge.lerp(middle, 0.05) + Vector3(0, 0, 0.008 * face), Vector3(0, 0, face), 0.0055)
		_folded(_kit, "metal_wall", rows, Vector3(0, 0, face), 0, true)
		_folded(_kit, "metal", rim, Vector3(0, 0, face), 1, true)
		for i in 12:                                    # pressed ribs, like the spokes of a wheel
			var a := (i + 0.5) * TAU / 12.0
			var way := Vector3(sin(a), cos(a), 0)
			var out := (_hull._to_skin(middle, a, z) - middle).length()
			if out > wide + 0.14:
				_kit.pill("metal", middle + way * (wide + 0.075) + Vector3(0, 0, 0.006 * face), middle + way * (out - 0.045) + Vector3(0, 0, 0.006 * face), 0.011)


## Boxes along both sides feed the tail guns through two trays.
func _add_tail_ammunition() -> void:
	for side: float in [-1.0, 1.0]:
		var at := Vector3(0.355 * side, -0.075, 8.62)
		_case("ply", Transform3D(Basis.IDENTITY, at), Vector3(0.130, 0.240, 0.800), 0.006)
		for z: float in [-0.36, 0.0, 0.36]:
			_kit.box("metal", at + Vector3(0, 0, z), Vector3(0.136, 0.246, 0.028))
			for x: float in [-0.045, 0.045]:             # its feet
				_kit.bar("metal", at + Vector3(x, -0.12, z), _wall(side, -0.33, at.z + z, 0.012), 0.024, 0.006, Vector3.BACK.cross(Vector3(side, 1, 0)))
		_words("CAL .50  LINKED", Transform3D(Basis(Vector3.UP, -PI * 0.5 * side), at + Vector3(-0.0665 * side, 0.02, 0.18)), 0.026, Color(0.09, 0.08, 0.07))
		_chute([at + Vector3(0, 0.10, 0.39), at + Vector3(-0.01 * side, 0.13, 0.52), at + Vector3(-0.045 * side, 0.12, 0.80)])
