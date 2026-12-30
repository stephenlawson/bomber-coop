class_name SceneryProps
extends RefCounted
## The shapes that stand about on the airfield and in the factory yard. Each
## makes one kit in meters, on the ground at y 0, facing -z.

const P := preload("res://scripts/scenery_kit.gd")
static var olive := P.look(0.075, 0.080, 0.042)
static var olive_dark := P.look(0.045, 0.050, 0.030)
static var tire := P.look(0.022, 0.021, 0.020, P.RUBBER)
static var dark := P.look(0.018, 0.018, 0.018)
static var steel := P.look(0.30, 0.30, 0.29, P.METAL)
static var wood := P.look(0.230, 0.165, 0.098, P.WOOD)
static var old_wood := P.look(0.145, 0.120, 0.092, P.WOOD)
static var iron := P.look(0.215, 0.225, 0.205, P.IRON)
static var sand := P.look(0.250, 0.215, 0.145, P.CANVAS)


static func kit(color: Color) -> SceneryKit:
	var k := SceneryKit.new()
	k.paint = color
	return k


static func ring(points: Array) -> PackedVector2Array:
	return PackedVector2Array(points)


# --- vehicles ---------------------------------------------------------------

## A wheel around the x axis, its hub on the side that "out" points to.
static func wheel(k: SceneryKit, at: Vector3, radius: float, wide: float, out: float) -> void:
	var turn := Transform3D(Basis(Vector3.BACK, -PI * 0.5 * out), at)
	var h := wide * 0.5
	k.paint = tire
	k.lathe(ring([Vector2(radius * 0.52, -h), Vector2(radius * 0.93, -h), Vector2(radius, -h * 0.62), Vector2(radius, h * 0.62), Vector2(radius * 0.93, h), Vector2(radius * 0.60, h)]), 18, turn)
	k.paint = olive
	k.lathe(ring([Vector2(radius * 0.60, h), Vector2(radius * 0.56, h * 0.55), Vector2(radius * 0.34, h * 0.35), Vector2(radius * 0.26, h * 0.75), Vector2(radius * 0.12, h * 0.95), Vector2(0.0, h * 0.95)]), 14, turn)
	for i in 6:
		var a := i * TAU / 6.0
		k.paint = dark
		k.box(at + Vector3(out * h * 0.44, cos(a) * radius * 0.44, sin(a) * radius * 0.44), Vector3(0.01, radius * 0.10, radius * 0.10), Basis(Vector3.RIGHT, -a))


## A Japanese army truck.
static func works_truck() -> SceneryKit:
	return SceneryModels.kit("japanese_truck")


## The same from far away.
static func works_truck_far() -> SceneryKit:
	return SceneryModels.kit("japanese_truck_far")


## The Army's own truck, with a white star. Not for the target.
static func army_truck(covered := true) -> SceneryKit:
	return SceneryModels.kit("cargo_truck") if covered else _loaded(SceneryModels.kit("cargo_truck_open"))


## The same from more than SceneryModels.NEAR meters away.
static func army_truck_far(covered := true) -> SceneryKit:
	return SceneryModels.kit("cargo_truck_far") if covered else _loaded(SceneryModels.kit("cargo_truck_open_far"))


static func _loaded(k: SceneryKit) -> SceneryKit:
	k.add(crates(5, 0.62), P.at(-0.40, 1.18, 1.6, PI * 0.5))     # in a row along the bed
	return k


static func fuel_truck() -> SceneryKit:
	return SceneryModels.kit("fuel_truck")


static func fuel_truck_far() -> SceneryKit:
	return SceneryModels.kit("fuel_truck_far")


static func jeep() -> SceneryKit:
	return SceneryModels.kit("jeep")


static func jeep_far() -> SceneryKit:
	return SceneryModels.kit("jeep_far")


## A bomb lying along z, its nose at -z.
static func bomb(k: SceneryKit, at: Vector3, size := 1.0) -> void:
	var turn := Transform3D(Basis(Vector3.RIGHT, -PI * 0.5).scaled(Vector3.ONE * size), at)
	k.paint = P.look(0.070, 0.078, 0.040)
	k.lathe(ring([Vector2(0.03, -0.50), Vector2(0.11, -0.36), Vector2(0.18, -0.12)]), 10, turn)
	k.lathe(ring([Vector2(0.18, -0.10), Vector2(0.18, 0.36), Vector2(0.155, 0.52), Vector2(0.08, 0.66), Vector2(0.0, 0.70)]), 10, turn)
	k.paint = P.look(0.42, 0.30, 0.035)
	k.lathe(ring([Vector2(0.183, -0.12), Vector2(0.183, -0.08)]), 10, turn)
	k.paint = P.look(0.070, 0.078, 0.040)
	for i in 4:
		k.box(at + Basis(Vector3.BACK, i * PI * 0.5) * Vector3(0.17, 0, 0.58) * size, Vector3(0.012, 0.34, 0.24) * size, Basis(Vector3.BACK, i * PI * 0.5))


static func bomb_stack() -> SceneryKit:
	return SceneryModels.kit("bomb_stack")


## The same from far away.
static func bomb_stack_far() -> SceneryKit:
	var k := SceneryKit.new()
	for z: float in [-0.35, 0.30]:
		k.paint = old_wood
		k.box(Vector3(0, 0.05, z), Vector3(2.7, 0.10, 0.12))
	var y := 0.28
	for row: int in [6, 6]:
		for i in row:
			bomb(k, Vector3((i - (row - 1) * 0.5) * 0.40, y, 0.0 if row != 5 else 0.05))
		y += 0.345
	return k


static func bomb_cart() -> SceneryKit:
	return SceneryModels.kit("bomb_cart")


static func work_stand() -> SceneryKit:
	return SceneryModels.kit("work_stand")


static func power_cart() -> SceneryKit:
	return SceneryModels.kit("power_cart")


static func drum(k: SceneryKit, at: Transform3D, color: Color) -> void:
	k.paint = color
	var r := 0.29
	k.lathe(ring([Vector2(r, 0.0), Vector2(r, 0.27), Vector2(r + 0.014, 0.285), Vector2(r, 0.30), Vector2(r, 0.57), Vector2(r + 0.014, 0.585), Vector2(r, 0.60), Vector2(r, 0.87)]), 14, at)
	k.lathe(ring([Vector2(r, 0.87), Vector2(r - 0.02, 0.88), Vector2(r - 0.03, 0.855), Vector2(0.0, 0.855)]), 14, at)
	k.lathe(ring([Vector2(0.0, 0.02), Vector2(r, 0.0)]), 14, at)


static func drums(seed_: int, across: int, deep: int, double := false) -> SceneryKit:
	var k := SceneryKit.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var colors := [olive, olive, olive_dark, P.look(0.115, 0.050, 0.032), P.look(0.11, 0.115, 0.11), P.look(0.055, 0.070, 0.074)]
	for x in across:
		for z in deep:
			for y in (2 if double and rng.randf() < 0.7 else 1):
				if rng.randf() < 0.88:
					drum(k, P.at((x - across * 0.5) * 0.62 + rng.randf_range(-0.03, 0.03), y * 0.88, (z - deep * 0.5) * 0.62 + rng.randf_range(-0.03, 0.03), rng.randf() * TAU), colors[rng.randi() % 6])
	for i in 3:
		var lying := Transform3D(Basis(Vector3.UP, rng.randf_range(-0.5, 0.5)) * Basis(Vector3.BACK, PI * 0.5), Vector3(across * 0.35 + 0.9 + i * 0.2, 0.30, -1.0 + i * 0.85))
		drum(k, lying, colors[rng.randi() % 6])
	return k


## One wooden crate with its battens.
static func crate(k: SceneryKit, at: Transform3D, size: Vector3) -> void:
	k.paint = wood if hash(at.origin) % 3 else old_wood
	k.box(at * Vector3(0, size.y * 0.5, 0), size, at.basis)
	k.paint = P.look(k.paint.r * 0.75, k.paint.g * 0.75, k.paint.b * 0.75, P.WOOD)
	for side: float in [-1.0, 1.0]:
		for x: float in [-0.42, 0.42]:
			k.box(at * Vector3(x * size.x, size.y * 0.5, side * (size.z * 0.5 + 0.012)), Vector3(size.x * 0.12, size.y, 0.03), at.basis)
			k.box(at * Vector3(side * (size.x * 0.5 + 0.012), size.y * 0.5, x * size.z), Vector3(0.03, size.y, size.z * 0.12), at.basis)
		for y: float in [0.07, 0.93]:
			k.box(at * Vector3(0, size.y * y, side * (size.z * 0.5 + 0.014)), Vector3(size.x, size.y * 0.12, 0.03), at.basis)


static func crates(seed_: int, size := 1.0) -> SceneryKit:
	var k := SceneryKit.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	for i in 5:
		var one := Vector3(rng.randf_range(0.8, 1.5), rng.randf_range(0.6, 1.0), rng.randf_range(0.7, 1.1)) * size
		var spot := P.at((i % 3 - 1) * 1.55 * size, 0.0, (i / 3) * 1.3 * size, rng.randf_range(-0.12, 0.12))
		crate(k, spot, one)
		if rng.randf() < 0.6:
			crate(k, P.at(spot.origin.x + 0.1 * size, one.y, spot.origin.z, rng.randf_range(-0.4, 0.4)), one * 0.75)
	return k


## A low wall of sandbags, along x.
static func sandbags(long: float, rows: int) -> SceneryKit:
	var k := SceneryKit.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var line := PackedVector2Array()
	for i in 8:
		var a := i * TAU / 8.0 + 0.39
		line.append(Vector2(cos(a) * 0.19, sin(a) * 0.095))
	for r in rows:
		for deep in 2:
			var x := -long * 0.5 + (0.24 if r % 2 else 0.0)
			while x < long * 0.5:
				var s := rng.randf_range(0.8, 1.15)
				k.paint = P.look(sand.r * s, sand.g * s, sand.b * s, P.CANVAS)
				k.slab(line, -0.24, 0.24, Transform3D(Basis(Vector3.UP, PI * 0.5 + rng.randf_range(-0.07, 0.07)), Vector3(x, 0.09 + r * 0.165, (deep - 0.5) * 0.36)))
				x += 0.47
	return k


# --- buildings on the airfield ----------------------------------------------

static func quonset(_seed_: int) -> SceneryKit:
	return SceneryModels.kit("quonset_hut")


## A square canvas tent with a sagging roof, open at the front.
static func tent(seed_: int) -> SceneryKit:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var s := rng.randf_range(0.85, 1.2)
	var k := kit(P.look(0.165 * s, 0.155 * s, 0.095 * s, P.CANVAS))
	const HALF := 2.45
	const WALL := 1.15
	const TOP := 3.35
	for side in 4:
		var turn := Basis(Vector3.UP, side * PI * 0.5)
		var rows: Array[PackedVector3Array] = []
		for r in 8:
			var row := PackedVector3Array()
			var t := r / 7.0
			for i in 9:
				var u := i / 4.0 - 1.0
				var p := Vector3(u * HALF, WALL, -HALF)
				if r == 0:                  # the valance under the eaves
					p = Vector3(u * (HALF + 0.05), WALL - 0.22 + 0.03 * sin(u * 9.0), -HALF - 0.05)
				else:
					var up := (r - 1) / 6.0
					var wide := lerpf(HALF + 0.08, 0.16, up)
					# The cloth hangs between the ridges and the pole.
					var sag := (1.0 - u * u) * sin(up * PI * 0.85 + 0.25) * 0.17
					p = Vector3(u * wide, lerpf(WALL + 0.02, TOP, up) - sag * 0.9, -wide + sag * 0.6)
				row.append(turn * p)
			rows.append(row)
		k.loft(rows, false)
		var open := side == 0
		rows = []
		for r in 3:
			var row := PackedVector3Array()
			for i in 11:
				var u := i / 5.0 - 1.0
				if open:
					u = signf(u) * lerpf(0.36, 1.0, absf(u)) if u != 0.0 else 0.0
				row.append(turn * Vector3(u * HALF, WALL * (1.0 - r / 2.0) + 0.02, -HALF + 0.10 * sin(u * 7.0 + seed_ + side) * r * 0.4 + 0.02))
			rows.append(row)
		if open:
			var halves: Array = [[], []]
			for row in rows:
				halves[0].append(row.slice(0, 5))
				halves[1].append(row.slice(6))
			for h: Array in halves:
				var typed: Array[PackedVector3Array] = []
				typed.assign(h)
				k.loft(typed, false)
			var keep := k.paint
			k.paint = P.look(0.012, 0.012, 0.010, P.CANVAS)
			k.quad(turn * Vector3(0.95, 0, -HALF + 0.3), turn * Vector3(-0.95, 0, -HALF + 0.3), turn * Vector3(-0.95, 1.2, -HALF + 0.3), turn * Vector3(0.95, 1.2, -HALF + 0.3))
			k.paint = keep
		else:
			k.loft(rows, false)
	var cloth := k.paint
	k.lathe(ring([Vector2(0.22, TOP - 0.12), Vector2(0.17, TOP + 0.10), Vector2(0.0, TOP + 0.16)]), 8)
	k.paint = old_wood
	k.tube(Vector3(0, TOP, 0), Vector3(0, TOP + 0.35, 0), 0.03, -1.0, 6)
	for side in 4:
		var turn := Basis(Vector3.UP, side * PI * 0.5)
		for u: float in [-1.0, -0.33, 0.33, 1.0]:
			var peg := turn * Vector3(u * 2.75 + (0.35 * u if absf(u) == 1.0 else 0.0), 0.0, -HALF - 1.35)
			k.paint = P.look(0.26, 0.23, 0.17, P.CANVAS)
			k.tube(turn * Vector3(u * HALF, WALL, -HALF), peg + Vector3(0, 0.12, 0), 0.012, -1.0, 4, false)
			k.paint = old_wood
			k.box(peg + Vector3(0, 0.08, 0), Vector3(0.04, 0.24, 0.04))
	k.paint = cloth
	return k


static func pole() -> SceneryKit:
	var k := kit(P.look(0.085, 0.062, 0.042, P.WOOD))
	k.tube(Vector3.ZERO, Vector3(0, 8.6, 0), 0.15, 0.10, 8)
	for y: float in [7.6, 8.2]:
		k.box(Vector3(0, y, 0.12), Vector3(2.2, 0.11, 0.09))
		for x: float in [-1.0, -0.62, 0.62, 1.0]:
			k.paint = P.look(0.16, 0.24, 0.20, P.GLASS)
			k.lathe(ring([Vector2(0.045, 0.0), Vector2(0.05, 0.10), Vector2(0.0, 0.14)]), 6, P.at(x, y + 0.05, 0.12))
			k.paint = P.look(0.085, 0.062, 0.042, P.WOOD)
	k.bar(Vector3(-0.7, 8.15, 0.18), Vector3(0, 7.2, 0.14), 0.05, 0.02)
	k.bar(Vector3(0.7, 8.15, 0.18), Vector3(0, 7.2, 0.14), 0.05, 0.02)
	return k


static func runway_light() -> SceneryKit:
	var k := kit(P.look(0.32, 0.23, 0.04))
	k.lathe(ring([Vector2(0.17, 0.0), Vector2(0.12, 0.10), Vector2(0.06, 0.13), Vector2(0.06, 0.34), Vector2(0.10, 0.36), Vector2(0.10, 0.42)]), 10)
	k.paint = P.look(0.75, 0.72, 0.58, P.GLASS)
	k.lathe(ring([Vector2(0.085, 0.42), Vector2(0.075, 0.53), Vector2(0.0, 0.57)]), 10)
	return k


## A bolted steel fuel tank inside its bank of earth.
## A steel fuel tank inside a bank of earth.
static func fuel_tank() -> SceneryKit:
	var k := SceneryModels.kit("fuel_tank")
	k.paint = P.look(0.215, 0.185, 0.115, P.EARTH)
	var rows: Array[PackedVector3Array] = []
	for step: Vector2 in [Vector2(5.4, 0.0), Vector2(6.0, 0.75), Vector2(6.6, 1.05), Vector2(7.2, 0.8), Vector2(8.6, -0.05)]:
		var row := PackedVector3Array()
		for i in 33:
			var a := i * TAU / 32.0
			var bump := 1.0 + 0.05 * sin(a * 5.0) + 0.04 * sin(a * 11.0 + 1.0)
			row.append(Vector3(cos(a) * step.x * lerpf(1.0, bump, 0.5), step.y * bump, sin(a) * step.x * lerpf(1.0, bump, 0.5)))
		rows.append(row)
	k.loft(rows, false)
	return k


static func tower() -> SceneryKit:
	return SceneryModels.kit("control_tower")


## A wooden water tank on a stand.
static func water_tower() -> SceneryKit:
	return SceneryModels.kit("water_tower")


## The windsock. It points along +z.
static func windsock() -> SceneryKit:
	var k := kit(P.look(0.40, 0.39, 0.36))
	k.tube(Vector3.ZERO, Vector3(0, 6.2, 0), 0.07, 0.045, 8)
	var last: Array[PackedVector3Array] = []
	for i in 11:
		var t := i / 10.0
		var r := lerpf(0.46, 0.20, t)
		var middle := Vector3(0.10 * sin(t * 5.0) * t, 6.05 - 1.35 * t * t, 0.30 + 3.3 * t - 0.2 * t * t)
		var row := PackedVector3Array()
		for j in 13:
			var a := j * TAU / 12.0
			row.append(middle + Vector3(cos(a) * r, sin(a) * r, 0))
		last.append(row)
	for band in 5:
		k.paint = P.look(0.55, 0.13, 0.02, P.CANVAS) if band % 2 == 0 else P.look(0.50, 0.48, 0.42, P.CANVAS)
		k.loft([last[band * 2], last[band * 2 + 1], last[band * 2 + 2]] as Array[PackedVector3Array], false)
	k.paint = dark
	k.tube(Vector3(0, 6.05, 0), Vector3(0, 6.05, 0.3), 0.03, -1.0, 6)
	return k


# --- the factory yard -------------------------------------------------------

## Railway wagons, along z and 11 m long: 0 closed, 1 open with coal, 2 tank.
## A railway wagon: 0 covered, 1 coal, 2 tank. And 3 is the engine.
static func wagon(kind: int) -> SceneryKit:
	return SceneryModels.kit(["boxcar", "coal_wagon", "tank_wagon", "locomotive"][kind])


## The same from far away.
static func wagon_far(kind: int) -> SceneryKit:
	if kind == 3:
		return _locomotive_far()
	var k := kit(P.look(0.030, 0.029, 0.028))
	k.box(Vector3(0, 0.98, 0), Vector3(2.5, 0.26, 10.2))
	for z: float in [-3.6, -2.0, 2.0, 3.6]:
		for x: float in [-0.68, 0.68]:
			k.lathe(ring([Vector2(0.0, -0.07), Vector2(0.46, -0.07), Vector2(0.46, 0.07), Vector2(0.0, 0.07)]), 12, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(x, 0.46, z)))
	for z: float in [-2.8, 2.8]:
		for x: float in [-0.92, 0.92]:
			k.box(Vector3(x, 0.52, z), Vector3(0.10, 0.34, 2.3))
	for z: float in [-5.35, 5.35]:
		k.box(Vector3(0, 0.95, z), Vector3(0.28, 0.28, 0.5))
	if kind == 0:
		k.paint = P.look(0.135, 0.055, 0.035, P.WOOD)
		k.box(Vector3(0, 2.25, 0), Vector3(2.62, 2.35, 9.9))
		for side: float in [-1.0, 1.0]:
			k.paint = P.look(0.095, 0.040, 0.027, P.WOOD)
			for i in 9:
				k.box(Vector3(side * 1.325, 2.25, -4.8 + i * 1.2), Vector3(0.05, 2.35, 0.09))
			k.box(Vector3(side * 1.36, 2.2, 0.15), Vector3(0.06, 2.15, 2.0))
		k.paint = P.look(0.16, 0.155, 0.145)
		k.slab(ring([Vector2(-1.42, 3.38), Vector2(1.42, 3.38), Vector2(1.38, 3.50), Vector2(0.75, 3.72), Vector2(0.0, 3.80), Vector2(-0.75, 3.72), Vector2(-1.38, 3.50)]), -5.1, 5.1)
		k.paint = P.look(0.07, 0.068, 0.065)
		k.box(Vector3(0, 3.83, 0), Vector3(0.45, 0.05, 10.0))
	elif kind == 1:
		k.paint = P.look(0.075, 0.072, 0.066)
		for side: float in [-1.0, 1.0]:
			k.box(Vector3(side * 1.30, 1.75, 0), Vector3(0.08, 1.35, 10.0))
			k.box(Vector3(0, 1.75, side * 4.96), Vector3(2.6, 1.35, 0.08))
			for i in 9:
				k.box(Vector3(side * 1.36, 1.75, -4.8 + i * 1.2), Vector3(0.07, 1.35, 0.09))
		k.paint = P.look(0.016, 0.015, 0.015, P.EARTH)
		var rows: Array[PackedVector3Array] = []
		for i in 9:
			var row := PackedVector3Array()
			for j in 5:
				row.append(Vector3(-1.28 + j * 0.64, 2.02 + (0.42 - 0.10 * (j - 2) * (j - 2)) * (0.75 + 0.35 * sin(i * 2.3 + j)), -4.95 + i * 1.2375))
			rows.append(row)
		k.loft(rows, false)
	else:
		k.paint = P.look(0.040, 0.039, 0.038)
		k.lathe(ring([Vector2(0.0, -4.9), Vector2(0.9, -4.72), Vector2(1.22, -4.4), Vector2(1.22, 4.4), Vector2(0.9, 4.72), Vector2(0.0, 4.9)]), 18, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 2.32, 0)))
		for z: float in [-3.0, 0.0, 3.0]:
			k.paint = P.look(0.10, 0.098, 0.092)
			k.lathe(ring([Vector2(1.24, -0.06), Vector2(1.24, 0.06)]), 18, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 2.32, z)))
		k.tube(Vector3(0, 3.45, 0), Vector3(0, 3.95, 0), 0.42, -1.0, 12)
		k.box(Vector3(0, 3.62, 0), Vector3(1.5, 0.05, 1.9))
	return k


static func _locomotive_far() -> SceneryKit:
	var k := kit(P.look(0.022, 0.022, 0.023))
	k.box(Vector3(0, 1.1, 0), Vector3(2.5, 0.25, 9.6))
	var lying := Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 2.35, 0))
	k.lathe(ring([Vector2(0.0, -1.6), Vector2(0.95, -1.6), Vector2(0.95, 3.6), Vector2(0.88, 3.7), Vector2(0.88, 4.5), Vector2(0.0, 4.62)]), 18, lying)
	k.tube(Vector3(0, 3.1, -4.0), Vector3(0, 4.3, -4.0), 0.24, 0.30, 12)
	for z: float in [-2.4, -0.8]:
		k.lathe(ring([Vector2(0.36, 0.0), Vector2(0.36, 0.45), Vector2(0.0, 0.70)]), 12, P.at(0, 3.2, z))
	for side: float in [-1.0, 1.0]:
		k.box(Vector3(side * 1.0, 1.95, -1.6), Vector3(0.55, 1.3, 4.0))
		for z: float in [-2.9, -1.3, 0.3]:
			k.lathe(ring([Vector2(0.0, -0.07), Vector2(0.62, -0.07), Vector2(0.62, 0.07), Vector2(0.0, 0.07)]), 16, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(side * 0.75, 0.62, z)))
		k.box(Vector3(side * 0.9, 0.62, -1.3), Vector3(0.06, 0.10, 3.4))
	k.box(Vector3(0, 2.6, 2.6), Vector3(2.6, 2.8, 2.0))
	k.box(Vector3(0, 1.9, 4.2), Vector3(2.4, 1.4, 1.2))
	k.paint = P.look(0.07, 0.068, 0.062)
	k.slab(ring([Vector2(-1.45, 4.0), Vector2(1.45, 4.0), Vector2(0.8, 4.28), Vector2(0.0, 4.36), Vector2(-0.8, 4.28)]), 1.3, 3.8)
	return k


static func crane() -> SceneryKit:
	return SceneryModels.kit("dock_crane")


## A stack of long timber or steel, along z.
static func long_stack(seed_: int, metal: bool) -> SceneryKit:
	var k := SceneryKit.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	for row in 3:
		k.paint = old_wood
		for z: float in [-2.2, 2.2]:
			k.box(Vector3(0, 0.06 + row * 0.62, z), Vector3(3.2, 0.12, 0.14))
		for i in 7:
			var s := rng.randf_range(0.65, 1.25)
			k.paint = P.look(0.13 * s, 0.085 * s, 0.065 * s) if metal else P.look(0.26 * s, 0.19 * s, 0.115 * s, P.WOOD)
			var at := Vector3(-1.35 + i * 0.45, 0.36 + row * 0.62, rng.randf_range(-0.25, 0.25))
			if metal:
				k.tube(at + Vector3(0, 0, -3.4), at + Vector3(0, 0, 3.4), 0.21, -1.0, 8)
			else:
				k.box(at, Vector3(0.40, 0.46, 6.4 + rng.randf_range(-0.5, 0.5)))
	return k


static func heap(radius: float, high: float, color: Color, seed_: int) -> SceneryKit:
	var k := kit(color)
	var rows: Array[PackedVector3Array] = []
	for r in 7:
		var row := PackedVector3Array()
		var t := r / 6.0
		for i in 25:
			var a := i * TAU / 24.0
			var bump := 1.0 + 0.16 * sin(a * 3.0 + seed_) + 0.08 * sin(a * 7.0 + seed_ * 2.0 + t * 3.0)
			row.append(Vector3(cos(a) * radius * bump * (1.0 - t), high * (1.0 - pow(1.0 - t, 1.25)) - 0.05, sin(a) * radius * bump * (1.0 - t)))
		rows.append(row)
	k.loft(rows, false)
	return k


static func lamp_post() -> SceneryKit:
	var k := kit(P.look(0.07, 0.072, 0.068))
	k.tube(Vector3.ZERO, Vector3(0, 8.0, 0), 0.10, 0.06, 7)
	k.tube(Vector3(0, 7.9, 0), Vector3(1.4, 8.3, 0), 0.035, -1.0, 5)
	k.lathe(ring([Vector2(0.32, 0.0), Vector2(0.10, 0.20), Vector2(0.0, 0.24)]), 8, P.at(1.45, 8.12, 0))
	return k


static func ship() -> SceneryKit:
	return SceneryModels.kit("cargo_ship")
