class_name SceneryProps
extends RefCounted
## The shapes that stand about on the airfield and in the factory yard. Each
## makes one kit in meters, on the ground at y 0, facing -z.

const P := preload("res://scripts/scenery_kit.gd")
static var olive := P.look(0.075, 0.080, 0.042)
static var olive_dark := P.look(0.045, 0.050, 0.030)
static var canvas := P.look(0.150, 0.140, 0.082, P.CANVAS)
static var tire := P.look(0.022, 0.021, 0.020, P.RUBBER)
static var dark := P.look(0.018, 0.018, 0.018)
static var steel := P.look(0.30, 0.30, 0.29, P.METAL)
static var glass := P.look(0.045, 0.055, 0.058, P.GLASS)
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


## A curved mudguard: an arc over a wheel, along x from x0 to x1.
static func mudguard(k: SceneryKit, middle: Vector3, radius: float, x0: float, x1: float, from: float, to: float, foot := 0.0) -> void:
	var line := PackedVector2Array()
	var back := PackedVector2Array()
	for i in 9:
		var a := deg_to_rad(lerpf(from, to, i / 8.0))
		line.append(Vector2(cos(a), sin(a)) * radius)
		back.append(Vector2(cos(a), sin(a)) * (radius - 0.03))
	if foot > 0.0:          # runs on into the running board
		line.append(line[8] + Vector2(-foot, -0.10))
		back.append(back[8] + Vector2(-foot, -0.12))
	back.reverse()
	line.append_array(back)
	# The outline lies in (forward, up); turn it so its thickness runs along x.
	k.slab(line, x0, x1, Transform3D(Basis(Vector3.FORWARD, Vector3.UP, Vector3.RIGHT), middle))


## A box with rounded upper corners, along z, whose ends may differ in size.
static func hood(k: SceneryKit, z0: float, wide0: float, low0: float, top0: float, z1: float, wide1: float, low1: float, top1: float, soft := 0.16) -> void:
	var rows: Array[PackedVector3Array] = []
	for end: Array in [[z0, wide0, low0, top0], [z1, wide1, low1, top1]]:
		var row := PackedVector3Array()
		var w: float = end[1] * 0.5
		row.append(Vector3(w, end[2], end[0]))
		for i in 5:
			var a := i * PI / 8.0
			row.append(Vector3(w - soft + cos(a) * soft, end[3] - soft + sin(a) * soft, end[0]))
		for i in 5:
			var a := PI * 0.5 + i * PI / 8.0
			row.append(Vector3(-w + soft + cos(a) * soft, end[3] - soft + sin(a) * soft, end[0]))
		row.append(Vector3(-w, end[2], end[0]))
		rows.append(row)
	for i in 11:
		k.quad(rows[0][i], rows[0][i + 1], rows[1][i + 1], rows[1][i])
	for r in 2:
		for i in range(1, 11):
			if r == 0:
				k.tri(rows[r][0], rows[r][i + 1], rows[r][i])
			else:
				k.tri(rows[r][0], rows[r][i], rows[r][i + 1])


static func lamp(k: SceneryKit, at: Vector3, radius: float) -> void:
	var turn := Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), at)
	k.paint = olive
	k.lathe(ring([Vector2(0.0, -radius * 0.9), Vector2(radius * 0.7, -radius * 0.6), Vector2(radius, 0.0), Vector2(radius, radius * 0.2)]), 12, turn)
	k.paint = P.look(0.16, 0.165, 0.16, P.GLASS)
	k.lathe(ring([Vector2(radius * 0.9, radius * 0.15), Vector2(0.0, radius * 0.32)]), 12, turn)


## Frame, engine, cab and wheels of a two-and-a-half ton truck.
static func truck_front(k: SceneryKit) -> void:
	k.paint = olive_dark
	for x: float in [-0.42, 0.42]:
		k.box(Vector3(x, 0.74, 0.15), Vector3(0.09, 0.19, 6.0))
	for z: float in [-2.15, 1.35, 2.42]:
		k.tube(Vector3(-0.85, 0.50, z), Vector3(0.85, 0.50, z), 0.075)
		k.lathe(ring([Vector2(0.0, -0.17), Vector2(0.15, -0.09), Vector2(0.18, 0.0), Vector2(0.15, 0.09), Vector2(0.0, 0.17)]), 10, Transform3D(Basis.IDENTITY, Vector3(0.12, 0.50, z)))
	k.paint = olive
	hood(k, -2.85, 0.92, 0.80, 1.52, -1.28, 1.24, 0.80, 1.62)
	k.box(Vector3(0, 0.72, -3.12), Vector3(2.0, 0.22, 0.10))           # bumper
	k.box(Vector3(0, 0.78, -2.95), Vector3(1.0, 0.10, 0.30))
	k.paint = dark
	k.box(Vector3(0, 1.17, -2.862), Vector3(0.72, 0.62, 0.02))
	k.paint = olive
	for i in 11:
		k.box(Vector3(-0.35 + i * 0.07, 1.17, -2.885), Vector3(0.018, 0.66, 0.03))
	for y: float in [0.86, 1.17, 1.48]:
		k.box(Vector3(0, y, -2.885), Vector3(0.80, 0.025, 0.035))
	k.paint = dark
	for side: float in [-1.0, 1.0]:      # louvers beside the engine
		for i in 7:
			k.box(Vector3(side * 0.56, 1.13, -2.3 + i * 0.11), Vector3(0.02, 0.26, 0.03), Basis(Vector3.UP, side * -0.12))
	k.paint = olive
	for side: float in [-1.0, 1.0]:
		var x0 := minf(side * 0.48, side * 1.06)
		mudguard(k, Vector3(0, 0.50, -2.15), 0.62, x0, x0 + 0.58, 28.0, 152.0, 0.35)
		k.box(Vector3(side * 0.88, 0.62, -0.95), Vector3(0.42, 0.05, 1.05))
		lamp(k, Vector3(side * 0.72, 1.22, -2.68), 0.115)
		k.paint = olive
	# The open cab: floor, back, cowl, doorway edges, windshield and canvas top.
	k.box(Vector3(0, 0.90, -0.85), Vector3(1.55, 0.06, 1.15))
	k.box(Vector3(0, 1.25, -0.25), Vector3(1.75, 0.75, 0.06))
	k.box(Vector3(0, 1.28, -1.25), Vector3(1.45, 0.74, 0.10))
	for side: float in [-1.0, 1.0]:
		k.slab(ring([Vector2(0.25, 0.90), Vector2(1.30, 0.90), Vector2(1.30, 1.64), Vector2(1.05, 1.64), Vector2(0.92, 1.22), Vector2(0.55, 1.18), Vector2(0.42, 1.55), Vector2(0.25, 1.62)]), side * 0.84 - 0.025, side * 0.84 + 0.025, Transform3D(Basis(Vector3.FORWARD, Vector3.UP, Vector3.RIGHT), Vector3.ZERO))
		k.tube(Vector3(side * 0.80, 1.62, -0.25), Vector3(side * 0.80, 2.16, -0.28), 0.018, -1.0, 6)
		k.tube(Vector3(side * 0.82, 1.62, -1.24), Vector3(side * 0.80, 2.14, -1.14), 0.022, -1.0, 6)
	k.paint = canvas
	k.slab(ring([Vector2(-0.86, 2.10), Vector2(0.86, 2.10), Vector2(0.84, 2.18), Vector2(0.45, 2.225), Vector2(-0.45, 2.225), Vector2(-0.84, 2.18)]), -1.28, -0.22)
	k.quad(Vector3(-0.82, 1.55, -0.205), Vector3(0.82, 1.55, -0.205), Vector3(0.84, 2.14, -0.205), Vector3(-0.84, 2.14, -0.205))
	k.quad(Vector3(0.82, 1.85, -0.215), Vector3(-0.82, 1.85, -0.215), Vector3(-0.84, 2.14, -0.215), Vector3(0.84, 2.14, -0.215))
	k.paint = glass
	k.box(Vector3(0, 1.88, -1.19), Vector3(1.50, 0.44, 0.012), Basis(Vector3.RIGHT, -0.18))
	k.paint = olive
	k.box(Vector3(0, 1.66, -1.235), Vector3(1.60, 0.04, 0.04))
	k.box(Vector3(0, 1.88, -1.195), Vector3(0.04, 0.46, 0.035), Basis(Vector3.RIGHT, -0.18))
	k.paint = P.look(0.10, 0.085, 0.05, P.CANVAS)
	k.box(Vector3(0, 1.10, -0.60), Vector3(1.40, 0.16, 0.50))
	k.box(Vector3(0, 1.42, -0.34), Vector3(1.40, 0.50, 0.12))
	k.paint = dark
	k.lathe(ring([Vector2(0.195, 0.0), Vector2(0.215, 0.012), Vector2(0.195, 0.024)]), 14, Transform3D(Basis(Vector3.RIGHT, 0.85), Vector3(-0.42, 1.55, -0.95)))
	k.tube(Vector3(-0.42, 1.55, -0.95), Vector3(-0.42, 1.25, -1.20), 0.018, -1.0, 6)
	for side: float in [-1.0, 1.0]:
		wheel(k, Vector3(side * 0.86, 0.48, -2.15), 0.48, 0.21, side)
		for z: float in [1.35, 2.42]:
			wheel(k, Vector3(side * 0.93, 0.48, z), 0.48, 0.22, side)
			wheel(k, Vector3(side * 0.69, 0.48, z), 0.48, 0.21, side)


static func cargo_truck(covered := true) -> SceneryKit:
	var k := SceneryKit.new()
	truck_front(k)
	k.paint = old_wood
	k.box(Vector3(0, 1.02, 1.52), Vector3(2.15, 0.10, 3.35))
	k.paint = olive
	for side: float in [-1.0, 1.0]:
		k.box(Vector3(side * 1.08, 1.25, 1.52), Vector3(0.05, 0.42, 3.35))
		for i in 5:
			k.box(Vector3(side * 1.115, 1.40, -0.08 + i * 0.80), Vector3(0.05, 0.80, 0.09))
		for y: float in [1.55, 1.74]:
			k.box(Vector3(side * 1.08, y, 1.52), Vector3(0.03, 0.11, 3.35))
		k.box(Vector3(side * 0.83, 0.86, 1.88), Vector3(0.52, 0.03, 2.0))      # over the back wheels
	k.box(Vector3(0, 1.32, 3.20), Vector3(2.15, 0.55, 0.05))
	k.box(Vector3(0, 1.40, -0.15), Vector3(2.15, 0.70, 0.05))
	k.paint = tire
	k.lathe(ring([Vector2(0.0, -0.1), Vector2(0.46, -0.1), Vector2(0.48, 0.0), Vector2(0.46, 0.1), Vector2(0.0, 0.1)]), 16, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(-0.75, 1.32, -0.02)))
	if covered:
		k.paint = canvas
		var rows: Array[PackedVector3Array] = []
		for i in 9:         # sags a little between the hoops
			var row := PackedVector3Array()
			var sag := 0.0 if i % 2 == 0 else 0.045
			for p: Vector2 in [Vector2(1.10, 1.44), Vector2(1.10, 2.05), Vector2(1.03, 2.38), Vector2(0.82, 2.58), Vector2(0.42, 2.68), Vector2(0.0, 2.71), Vector2(-0.42, 2.68), Vector2(-0.82, 2.58), Vector2(-1.03, 2.38), Vector2(-1.10, 2.05), Vector2(-1.10, 1.44)]:
				row.append(Vector3(p.x * (1.0 - sag * 0.6), p.y - sag * smoothstep(1.5, 2.6, p.y), -0.17 + i * 0.42))
			rows.append(row)
		k.loft(rows, false)
		k.paint = P.look(0.05, 0.047, 0.03, P.CANVAS)
		k.quad(Vector3(1.05, 1.44, -0.16), Vector3(-1.05, 1.44, -0.16), Vector3(-0.85, 2.55, -0.16), Vector3(0.85, 2.55, -0.16))
	else:
		k.add(crates(5, 0.62), P.at(0.1, 1.07, 1.6, 0.1))
	return k


static func fuel_truck() -> SceneryKit:
	var k := SceneryKit.new()
	truck_front(k)
	var line := PackedVector2Array()
	for i in 20:
		var a := i * TAU / 20.0
		line.append(Vector2(cos(a) * 1.06, 1.62 + sin(a) * 0.60))
	k.paint = olive
	k.slab(line, -0.10, 3.05)
	for z: float in [0.0, 0.95, 1.95, 2.95]:         # bands around the tank
		var band := PackedVector2Array()
		for p in line:
			band.append(Vector2(p.x * 1.018, 1.62 + (p.y - 1.62) * 1.03))
		k.slab(band, z - 0.03, z + 0.03)
	for z: float in [0.45, 1.45, 2.45]:
		k.tube(Vector3(0, 2.18, z), Vector3(0, 2.33, z), 0.24, -1.0, 14)
	k.box(Vector3(0, 1.32, 3.32), Vector3(1.75, 0.95, 0.52))          # hose locker
	k.paint = dark
	k.box(Vector3(0, 1.32, 3.585), Vector3(0.03, 0.90, 0.01))
	k.paint = olive_dark
	for side: float in [-1.0, 1.0]:
		k.box(Vector3(side * 0.92, 0.98, 1.5), Vector3(0.42, 0.05, 3.1))
		k.tube(Vector3(side * 0.42, 2.42, -0.05), Vector3(side * 0.42, 2.42, 3.0), 0.018, -1.0, 6)
		for z: float in [0.0, 1.0, 2.0, 2.95]:
			k.tube(Vector3(side * 0.42, 2.12, z), Vector3(side * 0.42, 2.42, z), 0.015, -1.0, 6)
		k.tube(Vector3(side * 1.02, 1.05, 0.5), Vector3(side * 1.02, 1.05, 2.6), 0.055, -1.0, 8)
	return k


static func jeep() -> SceneryKit:
	var k := kit(olive)
	# The tub, seen from the side, with cut-down doorways.
	var side_line := ring([Vector2(-1.45, 0.48), Vector2(0.72, 0.48), Vector2(0.72, 0.96), Vector2(0.52, 0.98), Vector2(0.40, 0.70), Vector2(-0.25, 0.68), Vector2(-0.42, 0.92), Vector2(-1.45, 0.94)])
	for side: float in [-1.0, 1.0]:
		k.slab(side_line, side * 0.74 - 0.02, side * 0.74 + 0.02, Transform3D(Basis(Vector3.FORWARD, Vector3.UP, Vector3.RIGHT), Vector3.ZERO))
		k.box(Vector3(side * 0.62, 0.90, 0.95), Vector3(0.26, 0.04, 0.95))
		k.box(Vector3(side * 0.62, 0.78, -1.10), Vector3(0.36, 0.035, 0.86))          # flat front mudguards
		k.box(Vector3(side * 0.62, 0.66, -0.62), Vector3(0.36, 0.26, 0.035), Basis(Vector3.RIGHT, 0.35))
		k.box(Vector3(side * 0.795, 0.75, -1.10), Vector3(0.012, 0.08, 0.86))
	k.box(Vector3(0, 0.50, 0.35), Vector3(1.46, 0.04, 2.1))
	k.box(Vector3(0, 0.72, 1.44), Vector3(1.50, 0.46, 0.03))
	k.box(Vector3(0, 0.74, -0.70), Vector3(1.40, 0.44, 0.04))
	hood(k, -1.52, 0.74, 0.50, 0.94, -0.70, 1.02, 0.50, 1.00, 0.07)
	k.box(Vector3(0, 0.71, -1.545), Vector3(1.10, 0.44, 0.02))
	k.paint = dark
	for i in 9:
		k.box(Vector3(-0.24 + i * 0.06, 0.72, -1.558), Vector3(0.022, 0.30, 0.01))
	k.paint = olive
	k.box(Vector3(0, 0.46, -1.72), Vector3(1.30, 0.12, 0.05))
	for side: float in [-1.0, 1.0]:
		lamp(k, Vector3(side * 0.38, 0.77, -1.57), 0.085)
		k.paint = olive
		k.box(Vector3(side * 0.36, 0.42, 0.0), Vector3(0.06, 0.10, 3.3))
		k.tube(Vector3(side * 0.70, 0.98, -0.62), Vector3(side * 0.70, 1.42, -0.52), 0.018, -1.0, 6)
	k.tube(Vector3(-0.70, 1.42, -0.52), Vector3(0.70, 1.42, -0.52), 0.018, -1.0, 6)
	k.tube(Vector3(0, 1.0, -0.62), Vector3(0, 1.42, -0.52), 0.014, -1.0, 6)
	k.paint = glass
	k.box(Vector3(0, 1.21, -0.57), Vector3(1.38, 0.38, 0.008), Basis(Vector3.RIGHT, 0.22))
	k.paint = P.look(0.115, 0.10, 0.06, P.CANVAS)
	for side: float in [-1.0, 1.0]:
		k.box(Vector3(side * 0.36, 0.76, 0.22), Vector3(0.46, 0.10, 0.46))
		k.box(Vector3(side * 0.36, 1.00, 0.46), Vector3(0.46, 0.42, 0.07), Basis(Vector3.RIGHT, 0.15))
	k.box(Vector3(0, 0.80, 1.05), Vector3(0.95, 0.10, 0.40))
	k.box(Vector3(0, 1.02, 1.28), Vector3(0.95, 0.36, 0.07), Basis(Vector3.RIGHT, 0.12))
	k.paint = dark
	k.lathe(ring([Vector2(0.185, 0.0), Vector2(0.20, 0.01), Vector2(0.185, 0.02)]), 14, Transform3D(Basis(Vector3.RIGHT, 0.95), Vector3(-0.36, 1.03, -0.22)))
	k.tube(Vector3(-0.36, 1.03, -0.22), Vector3(-0.36, 0.72, -0.62), 0.016, -1.0, 6)
	for side: float in [-1.0, 1.0]:
		wheel(k, Vector3(side * 0.62, 0.355, -1.08), 0.355, 0.16, side)
		wheel(k, Vector3(side * 0.62, 0.355, 0.96), 0.355, 0.16, side)
	k.paint = tire
	k.lathe(ring([Vector2(0.18, -0.08), Vector2(0.33, -0.08), Vector2(0.355, 0.0), Vector2(0.33, 0.08), Vector2(0.18, 0.08)]), 16, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.25, 0.86, 1.56)))
	k.paint = olive
	k.box(Vector3(-0.42, 0.80, 1.55), Vector3(0.34, 0.46, 0.17))
	return k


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
	var k := SceneryKit.new()
	for z: float in [-0.35, 0.30]:
		k.paint = old_wood
		k.box(Vector3(0, 0.05, z), Vector3(2.7, 0.10, 0.12))
	var y := 0.28
	for row: int in [6, 5, 4]:
		for i in row:
			bomb(k, Vector3((i - (row - 1) * 0.5) * 0.40, y, 0.0 if row != 5 else 0.05))
		y += 0.345
	return k


static func bomb_cart() -> SceneryKit:
	var k := kit(olive_dark)
	for x: float in [-0.55, 0.55]:
		k.box(Vector3(x, 0.62, 0.1), Vector3(0.09, 0.12, 3.4))
	for z: float in [-1.35, -0.5, 0.5, 1.6]:
		k.box(Vector3(0, 0.62, z), Vector3(1.15, 0.10, 0.09))
	for side: float in [-1.0, 1.0]:
		k.bar(Vector3(side * 0.5, 0.60, -1.6), Vector3(0, 0.52, -2.9), 0.07)
		for z: float in [-0.95, 1.15]:
			wheel(k, Vector3(side * 0.78, 0.36, z), 0.36, 0.17, side)
	k.paint = dark
	k.lathe(ring([Vector2(0.05, -0.03), Vector2(0.09, 0.0), Vector2(0.05, 0.03)]), 10, P.at(0, 0.52, -2.95))
	for z: float in [-0.55, 1.0]:
		k.paint = old_wood
		k.box(Vector3(0, 0.71, z - 0.3), Vector3(1.2, 0.08, 0.10))
		k.box(Vector3(0, 0.71, z + 0.3), Vector3(1.2, 0.08, 0.10))
		for x: float in [-0.39, 0.0, 0.39]:
			bomb(k, Vector3(x, 0.93, z))
	return k


## A stepladder on wheels, for working on engines.
static func work_stand() -> SceneryKit:
	var k := kit(P.look(0.33, 0.24, 0.045))
	for x: float in [-0.75, 0.75]:
		for z: float in [-0.7, 0.7]:
			k.tube(Vector3(x * 1.25, 0.18, z * 1.3), Vector3(x, 2.4, z), 0.028, -1.0, 6, false)
			k.tube(Vector3(x, 2.4, z), Vector3(x, 3.35, z), 0.020, -1.0, 6, false)
		k.tube(Vector3(x * 1.25, 0.2, -0.91), Vector3(x, 2.4, 0.7), 0.018, -1.0, 6, false)
		k.tube(Vector3(x, 3.35, -0.7), Vector3(x, 3.35, 0.7), 0.020, -1.0, 6, false)
		k.tube(Vector3(x, 2.9, -0.7), Vector3(x, 2.9, 0.7), 0.016, -1.0, 6, false)
		k.tube(Vector3(x * 0.42, 0.1, 2.05), Vector3(x * 0.42, 2.4, 0.72), 0.026, -1.0, 6, false)
	for y: float in [2.9, 3.35]:
		k.tube(Vector3(-0.75, y, -0.7), Vector3(0.75, y, -0.7), 0.018, -1.0, 6, false)
	for i in 8:
		var t := (i + 0.5) / 8.0
		k.box(Vector3(0, 0.1 + 2.3 * t, 2.05 - 1.33 * t), Vector3(0.62, 0.03, 0.13))
	k.paint = old_wood
	k.box(Vector3(0, 2.4, 0), Vector3(1.56, 0.05, 1.46))
	for x: float in [-0.94, 0.94]:
		for z: float in [-0.91, 0.91]:
			wheel(k, Vector3(x, 0.13, z), 0.13, 0.06, signf(x))
	return k


## A small engine-driven generator on wheels that feeds a parked bomber.
static func power_cart() -> SceneryKit:
	var k := kit(olive)
	hood(k, -0.7, 0.85, 0.35, 1.0, 0.7, 0.85, 0.35, 1.0, 0.10)
	k.paint = dark
	k.box(Vector3(0, 0.70, -0.712), Vector3(0.6, 0.42, 0.02))
	for i in 5:
		k.box(Vector3(0.43, 0.70, -0.3 + i * 0.13), Vector3(0.015, 0.30, 0.05))
	k.tube(Vector3(0.2, 1.0, 0.3), Vector3(0.2, 1.35, 0.3), 0.035, -1.0, 8)
	k.paint = olive_dark
	k.bar(Vector3(0, 0.40, -0.7), Vector3(0, 0.45, -1.7), 0.05)
	for side: float in [-1.0, 1.0]:
		wheel(k, Vector3(side * 0.50, 0.30, 0.1), 0.30, 0.13, side)
	k.paint = tire
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var last := Vector3(0.3, 0.6, -0.75)
	for i in 9:         # the cable, dropped on the ground
		var next := Vector3(0.3 + sin(i * 0.9) * 0.4, 0.04, -1.0 - i * 0.45)
		k.tube(last, next, 0.022, -1.0, 5, false)
		last = next
	return k


# --- stores -----------------------------------------------------------------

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

## A hut of bent corrugated iron, 6.1 m wide and 14.6 m long, along z.
static func quonset(seed_: int) -> SceneryKit:
	var k := SceneryKit.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	const R := 3.05
	const HALF := 7.3
	k.paint = iron if seed_ % 2 else P.look(0.115, 0.125, 0.082, P.IRON)
	var rows: Array[PackedVector3Array] = []
	for z: float in [-HALF, HALF]:
		var row := PackedVector3Array()
		for i in 17:
			var a := PI * i / 16.0
			row.append(Vector3(cos(a) * R, 0.35 + sin(a) * (R - 0.05), z))
		rows.append(row)
	for i in 16:            # smooth across the arch
		var a: Array[Vector3] = [rows[1][i], rows[0][i], rows[0][i + 1], rows[1][i + 1]]
		var at := k.points.size()
		k.quad(a[0], a[1], a[2], a[3])
		for v in 6:
			var p := k.points[at + v]
			k.normals[at + v] = Vector3(p.x, p.y - 0.35, 0).normalized()
	k.paint = P.look(0.10, 0.10, 0.095, P.WOOD)
	k.box(Vector3(0, 0.17, 0), Vector3(R * 2.0 - 0.2, 0.34, HALF * 2.0 - 0.1))
	var wall := P.look(0.20, 0.19, 0.145, P.WOOD) if seed_ % 2 else P.look(0.105, 0.11, 0.07, P.WOOD)
	for side: float in [-1.0, 1.0]:
		var z := side * (HALF - 0.25)
		k.paint = wall
		var arch := PackedVector2Array()
		for i in 17:
			var a := PI * i / 16.0
			arch.append(Vector2(cos(a) * (R - 0.04), 0.35 + sin(a) * (R - 0.08)))
		k.slab(arch, z - 0.05, z + 0.05)
		k.paint = P.look(0.16, 0.15, 0.115, P.WOOD)
		k.box(Vector3(0, 1.40, z + side * 0.07), Vector3(1.05, 2.12, 0.06))
		k.paint = P.look(0.07, 0.075, 0.05, P.WOOD) if side < 0.0 else P.look(0.02, 0.02, 0.02, P.CANVAS)
		k.box(Vector3(0, 1.36, z + side * 0.10), Vector3(0.86, 1.98, 0.04))
		for x: float in [-1.55, 1.55]:
			k.paint = P.look(0.27, 0.26, 0.22, P.WOOD)
			k.box(Vector3(x, 1.62, z + side * 0.06), Vector3(0.92, 0.98, 0.05))
			k.paint = glass
			for pane_x: float in [-0.2, 0.2]:
				for pane_y: float in [-0.21, 0.21]:
					k.box(Vector3(x + pane_x, 1.62 + pane_y, z + side * 0.075), Vector3(0.34, 0.36, 0.04))
		k.paint = old_wood
		k.box(Vector3(0, 0.22, side * (HALF + 0.35)), Vector3(1.4, 0.10, 0.55))
		k.box(Vector3(0, 0.08, side * (HALF + 0.75)), Vector3(1.4, 0.10, 0.45))
		k.paint = P.look(0.05, 0.05, 0.048)
		k.box(Vector3(0, 2.95, z + side * 0.06), Vector3(0.5, 0.28, 0.05))
	# Windows let into the sides, each under its own small roof.
	for side: float in [-1.0, 1.0]:
		for z: float in [-3.6, 0.2, 3.9]:
			k.paint = wall
			k.box(Vector3(side * 2.62, 1.75, z), Vector3(0.66, 1.0, 1.15))
			k.paint = iron
			k.box(Vector3(side * 2.66, 2.29, z), Vector3(0.95, 0.04, 1.35), Basis(Vector3.BACK, side * -0.16))
			k.paint = glass
			for d: float in [-0.25, 0.25]:
				k.box(Vector3(side * 2.94, 1.74, z + d), Vector3(0.04, 0.74, 0.42))
	k.paint = P.look(0.055, 0.05, 0.046, P.METAL)
	var pipe := Vector3(0.9, 3.0, rng.randf_range(-4.0, 4.0))
	k.tube(pipe, pipe + Vector3(0, 1.25, 0), 0.07, -1.0, 8)
	k.lathe(ring([Vector2(0.17, 0.0), Vector2(0.0, 0.12)]), 8, Transform3D(Basis.IDENTITY, pipe + Vector3(0, 1.27, 0)))
	for z: float in [-5.0, 0.0, 5.0]:
		k.paint = iron
		k.lathe(ring([Vector2(0.16, 0.0), Vector2(0.16, 0.28), Vector2(0.27, 0.30), Vector2(0.0, 0.46)]), 10, P.at(-0.05, 3.33, z))
	return k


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
static func fuel_tank() -> SceneryKit:
	var k := kit(P.look(0.20, 0.205, 0.185))
	k.lathe(ring([Vector2(3.6, 0.1), Vector2(3.6, 1.7)]), 28)
	k.lathe(ring([Vector2(3.64, 1.7), Vector2(3.64, 1.78)]), 28)
	k.lathe(ring([Vector2(3.6, 1.78), Vector2(3.6, 3.4)]), 28)
	k.lathe(ring([Vector2(3.64, 3.4), Vector2(3.64, 3.48)]), 28)
	k.lathe(ring([Vector2(3.6, 3.48), Vector2(3.6, 5.0), Vector2(3.68, 5.05), Vector2(3.6, 5.12), Vector2(0.4, 5.75), Vector2(0.4, 6.0), Vector2(0.0, 6.05)]), 28)
	k.paint = P.look(0.10, 0.10, 0.095)
	for i in 28:
		var a := i * TAU / 28.0
		k.box(Vector3(cos(a) * 3.62, 2.55, -sin(a) * 3.62), Vector3(0.05, 4.9, 0.09), Basis(Vector3.UP, a))
	for x: float in [-0.22, 0.22]:
		k.bar(Vector3(x, 0, 3.78), Vector3(x, 5.6, 3.78), 0.04)
	for i in 16:
		k.box(Vector3(0, 0.3 + i * 0.33, 3.78), Vector3(0.44, 0.03, 0.03))
	k.tube(Vector3(3.5, 0.4, 0), Vector3(7.8, 0.4, 0), 0.10)
	k.paint = P.look(0.30, 0.04, 0.03)
	k.lathe(ring([Vector2(0.18, 0.0), Vector2(0.20, 0.03), Vector2(0.18, 0.06)]), 10, P.at(4.6, 0.75, 0))
	k.tube(Vector3(4.6, 0.4, 0), Vector3(4.6, 0.78, 0), 0.03, -1.0, 6)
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


## The wooden control tower: three floors of timber with a glass room on top.
static func tower() -> SceneryKit:
	var k := SceneryKit.new()
	var frame := P.look(0.135, 0.105, 0.072, P.WOOD)
	var plank := P.look(0.205, 0.195, 0.150, P.WOOD)
	var walls := P.look(0.125, 0.128, 0.085, P.WOOD)
	const H := 7.4
	k.paint = frame
	for x: float in [-2.3, 0.0, 2.3]:
		for z: float in [-2.3, 0.0, 2.3]:
			if x != 0.0 or z != 0.0:
				k.box(Vector3(x, H * 0.5, z), Vector3(0.24, H, 0.24))
	for side in 4:
		var turn := Basis(Vector3.UP, side * PI * 0.5)
		for y: float in [3.05, 5.2, H - 0.15]:
			k.box(turn * Vector3(0, y, -2.3), Vector3(4.9, 0.22, 0.12), turn)
		for half: float in [-1.0, 1.0]:
			k.bar(turn * Vector3(half * 2.3, 3.1, -2.42), turn * Vector3(0, 5.2, -2.42), 0.14, 0.05)
			k.bar(turn * Vector3(0, 5.2, -2.42), turn * Vector3(half * 2.3, H - 0.2, -2.42), 0.14, 0.05)
	# The office at the foot, boarded.
	k.paint = walls
	k.box(Vector3(0, 1.5, 0), Vector3(4.5, 3.0, 4.5))
	k.paint = P.look(0.09, 0.092, 0.062, P.WOOD)
	for side in 4:
		var turn := Basis(Vector3.UP, side * PI * 0.5)
		for i in 14:
			k.box(turn * Vector3(0, 0.2 + i * 0.205, -2.26), Vector3(4.4, 0.022, 0.03), turn)
	for x: float in [-1.3, 1.3]:
		_window(k, Vector3(x, 1.75, -2.28), 1.1, 1.0, Basis.IDENTITY)
	_window(k, Vector3(2.28, 1.75, 0.9), 1.1, 1.0, Basis(Vector3.UP, -PI * 0.5))
	k.paint = P.look(0.05, 0.055, 0.038, P.WOOD)
	k.box(Vector3(2.29, 1.1, -1.0), Vector3(0.08, 2.1, 0.95))
	# The balcony and its railing.
	k.paint = plank
	k.box(Vector3(0, H, 0), Vector3(7.2, 0.14, 7.2))
	k.paint = frame
	for x: float in [-2.4, -1.2, 0.0, 1.2, 2.4]:
		k.box(Vector3(x, H - 0.16, 0), Vector3(0.12, 0.2, 7.1))
	for side in 4:
		var turn := Basis(Vector3.UP, side * PI * 0.5)
		for i in 5:
			k.box(turn * Vector3(-3.5 + i * 1.75, H + 0.6, -3.5), Vector3(0.09, 1.1, 0.09), turn)
		for y: float in [0.45, 0.8, 1.13]:
			k.box(turn * Vector3(0, H + y, -3.5), Vector3(7.1, 0.10, 0.045), turn)
	# The watch room, all windows, with a flat overhanging roof.
	k.paint = walls
	k.box(Vector3(0, H + 0.55, 0), Vector3(4.6, 1.0, 4.6))
	k.paint = P.look(0.022, 0.026, 0.026, P.GLASS)
	k.box(Vector3(0, H + 1.75, 0), Vector3(4.42, 1.45, 4.42))
	k.paint = P.look(0.24, 0.235, 0.19, P.WOOD)
	for side in 4:
		var turn := Basis(Vector3.UP, side * PI * 0.5)
		for i in 6:
			k.box(turn * Vector3(-2.25 + i * 0.9, H + 1.75, -2.25), Vector3(0.10, 1.5, 0.12), turn)
		for y: float in [1.05, 1.78, 2.48]:
			k.box(turn * Vector3(0, H + y, -2.25), Vector3(4.6, 0.07, 0.11), turn)
	k.paint = P.look(0.13, 0.125, 0.105, P.WOOD)
	k.box(Vector3(0, H + 2.62, 0), Vector3(5.7, 0.14, 5.7))
	k.paint = P.look(0.055, 0.055, 0.052, P.CANVAS)
	k.box(Vector3(0, H + 2.71, 0), Vector3(5.6, 0.05, 5.6))
	k.paint = frame
	for x: float in [-1.6, 1.6]:
		k.box(Vector3(x, H + 3.2, -1.6), Vector3(0.05, 0.95, 0.05))
		k.box(Vector3(x, H + 3.2, 1.6), Vector3(0.05, 0.95, 0.05))
	for y: float in [3.25, 3.62]:
		for z: float in [-1.6, 1.6]:
			k.box(Vector3(0, H + y, z), Vector3(3.25, 0.06, 0.035))
			k.box(Vector3(z, H + y, 0), Vector3(0.035, 0.06, 3.25))
	k.paint = P.look(0.10, 0.10, 0.10, P.METAL)
	k.tube(Vector3(1.0, H + 2.7, 0.8), Vector3(1.0, H + 6.8, 0.8), 0.030, 0.012, 6)
	k.tube(Vector3(-1.2, H + 2.7, 1.1), Vector3(-1.2, H + 5.6, 1.1), 0.022, 0.010, 6)
	k.tube(Vector3(0.6, H + 5.9, 0.8), Vector3(1.4, H + 5.9, 0.8), 0.014, -1.0, 5)
	k.lathe(ring([Vector2(0.06, 0.0), Vector2(0.30, 0.42), Vector2(0.32, 0.42), Vector2(0.10, 0.0)]), 12, Transform3D(Basis(Vector3.RIGHT, -1.45), Vector3(0.0, H + 3.0, -2.5)))
	# Stairs up the back, in two flights.
	k.paint = old_wood
	for flight: Array in [[Vector3(-3.3, 0.0, 4.4), Vector3(2.2, 3.6, 4.4)], [Vector3(2.2, 3.6, 3.15), Vector3(-2.6, H, 3.15)]]:
		var from: Vector3 = flight[0]
		var to: Vector3 = flight[1]
		for z: float in [-0.45, 0.45]:
			k.bar(from + Vector3(0, 0, z), to + Vector3(0, 0, z), 0.06, 0.24)
			k.bar(from + Vector3(0, 0.95, z), to + Vector3(0, 0.95, z), 0.05, 0.08)
			for i in 5:
				var t := i / 4.0
				k.bar(from.lerp(to, t) + Vector3(0, 0, z), from.lerp(to, t) + Vector3(0, 0.95, z), 0.05)
		for i in 18:
			k.box(from.lerp(to, (i + 0.5) / 18.0), Vector3(0.27, 0.04, 0.9))
	k.box(Vector3(2.75, 3.6, 3.8), Vector3(1.3, 0.10, 2.3))
	for z: float in [2.75, 4.85]:
		k.box(Vector3(3.3, 1.8, z), Vector3(0.13, 3.6, 0.13))
		k.box(Vector3(3.3, 4.1, z), Vector3(0.09, 1.0, 0.09))
	k.box(Vector3(3.3, 4.58, 3.8), Vector3(0.05, 0.09, 2.2))
	return k


static func _window(k: SceneryKit, at: Vector3, wide: float, high: float, turn: Basis) -> void:
	k.paint = P.look(0.27, 0.26, 0.215, P.WOOD)
	k.box(at, Vector3(wide + 0.16, high + 0.16, 0.05), turn)
	k.paint = glass
	for x: float in [-0.25, 0.25]:
		for y: float in [-0.25, 0.25]:
			k.box(at + turn * Vector3(x * wide, y * high, -0.015), Vector3(wide * 0.5 - 0.05, high * 0.5 - 0.05, 0.05), turn)


## A wooden water tank on a stand.
static func water_tower() -> SceneryKit:
	var k := kit(P.look(0.10, 0.08, 0.055, P.WOOD))
	for x: float in [-1.7, 1.7]:
		for z: float in [-1.7, 1.7]:
			k.bar(Vector3(x * 1.2, 0, z * 1.2), Vector3(x, 6.2, z), 0.22)
	for side in 4:
		var turn := Basis(Vector3.UP, side * PI * 0.5)
		k.bar(turn * Vector3(-2.0, 0.4, -2.0), turn * Vector3(1.75, 5.9, -1.75), 0.10, 0.04)
		k.bar(turn * Vector3(2.0, 0.4, -2.0), turn * Vector3(-1.75, 5.9, -1.75), 0.10, 0.04)
		k.box(turn * Vector3(0, 3.1, -1.9), Vector3(3.9, 0.16, 0.10), turn)
	k.box(Vector3(0, 6.3, 0), Vector3(4.6, 0.22, 4.6))
	k.paint = P.look(0.165, 0.125, 0.082, P.WOOD)
	k.lathe(ring([Vector2(2.15, 6.4), Vector2(2.02, 9.3)]), 20)
	k.paint = P.look(0.06, 0.06, 0.058)
	for y: float in [6.7, 7.2, 7.8, 8.5, 9.1]:
		var r := lerpf(2.17, 2.04, (y - 6.4) / 2.9)
		k.lathe(ring([Vector2(r, y), Vector2(r, y + 0.07)]), 20)
	k.paint = P.look(0.13, 0.125, 0.105, P.IRON)
	k.lathe(ring([Vector2(2.35, 9.25), Vector2(0.0, 10.4)]), 20)
	k.paint = steel
	k.tube(Vector3(0, 0, 0), Vector3(0, 6.3, 0), 0.10)
	return k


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
static func wagon(kind: int) -> SceneryKit:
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


## A steam engine for the works railway.
static func locomotive() -> SceneryKit:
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


## A crane on legs that straddles the quay. Its arm reaches along +z.
static func crane() -> SceneryKit:
	var frame := P.look(0.115, 0.125, 0.115)
	var k := kit(frame)
	for x: float in [-4.5, 4.5]:
		for z: float in [-4.0, 4.0]:
			k.bar(Vector3(x, 0.8, z), Vector3(x * 0.72, 10.0, z * 0.72), 0.55)
			k.box(Vector3(x, 0.55, z), Vector3(0.7, 0.8, 2.0))
		k.box(Vector3(x, 1.0, 0), Vector3(0.45, 0.6, 9.0))
		k.bar(Vector3(x * 0.95, 2.0, -3.7), Vector3(x * 0.75, 9.4, 3.0), 0.25)
		k.bar(Vector3(x * 0.95, 2.0, 3.7), Vector3(x * 0.75, 9.4, -3.0), 0.25)
	k.box(Vector3(0, 10.2, 0), Vector3(7.6, 0.7, 7.0))
	k.tube(Vector3(0, 10.5, 0), Vector3(0, 11.4, 0), 1.9, -1.0, 16)
	k.paint = P.look(0.17, 0.18, 0.155, P.IRON)
	k.box(Vector3(0, 13.2, -1.8), Vector3(4.0, 3.6, 6.0))
	k.paint = P.look(0.08, 0.08, 0.077, P.IRON)
	k.slab(ring([Vector2(-2.3, 15.0), Vector2(2.3, 15.0), Vector2(0.0, 16.1)]), -5.0, 1.4)
	k.paint = glass
	k.box(Vector3(1.0, 13.3, 1.25), Vector3(1.6, 1.4, 0.2))
	k.paint = frame
	# The arm, a lattice of four long bars.
	var foot := Vector3(0, 11.8, 1.4)
	var tip := Vector3(0, 27.0, 21.0)
	var up := (tip - foot).cross(Vector3.RIGHT).normalized()
	var last: Array[Vector3] = []
	for i in 12:
		var t := i / 11.0
		var wide := 0.35 + 0.75 * sin(minf(t * 1.7 + 0.15, 1.0) * PI * 0.5) * (1.0 - t * 0.75)
		var middle := foot.lerp(tip, t)
		var now: Array[Vector3] = [middle + Vector3(wide, 0, 0) + up * wide, middle + Vector3(-wide, 0, 0) + up * wide, middle + Vector3(-wide, 0, 0) - up * wide, middle + Vector3(wide, 0, 0) - up * wide]
		if i > 0:
			for j in 4:
				k.bar(last[j], now[j], 0.20)
				k.bar(last[j], now[(j + 1) % 4], 0.10)
		last = now
	k.bar(Vector3(0, 16.0, -1.5), Vector3(0, 20.5, -3.0), 0.35)
	k.bar(Vector3(1.5, 15.0, 0.5), Vector3(0, 20.5, -3.0), 0.22)
	k.bar(Vector3(-1.5, 15.0, 0.5), Vector3(0, 20.5, -3.0), 0.22)
	k.paint = dark
	k.tube(Vector3(0, 20.5, -3.0), tip, 0.06, -1.0, 4, false)
	k.tube(tip, tip + Vector3(0, -16.0, 0), 0.06, -1.0, 4, false)
	k.box(tip + Vector3(0, -16.4, 0), Vector3(0.5, 0.9, 0.5))
	return k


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


## A cargo ship 118 m long, afloat at y 0, its bow at -z.
static func ship() -> SceneryKit:
	var k := SceneryKit.new()
	const HALF := 59.0
	var rows: Array[PackedVector3Array] = []
	var deck: Array[Vector2] = []           # half width, height
	var stations := PackedFloat32Array([-1.0, -0.965, -0.90, -0.80, -0.68, -0.50, -0.2, 0.2, 0.55, 0.74, 0.87, 0.95, 1.0])
	for u in stations:
		var full := 1.0 - pow(maxf(absf(u) - 0.45, 0.0) / 0.55, 2.2 if u < 0.0 else 3.2)
		var top := maxf(8.2 * (full if u < 0.0 else 0.45 + 0.55 * full), 0.12)
		var water := maxf(8.1 * pow(maxf(full, 0.0), 1.5), 0.06)
		var high := 4.6 + 3.3 * smoothstep(0.62, 0.72, -u) + 2.6 * smoothstep(0.68, 0.76, u) + 1.3 * pow(maxf(-u, 0.0), 4.0)
		deck.append(Vector2(top, high))
		var lean := -2.2 * smoothstep(0.85, 1.0, -u)
		var z := u * HALF
		rows.append(PackedVector3Array([Vector3(water * 0.8, -1.5, z), Vector3(water, 0.0, z), Vector3(lerpf(water, top, 0.7), high * 0.45, z + lean * 0.4), Vector3(top, high, z + lean), Vector3(-top, high, z + lean), Vector3(-lerpf(water, top, 0.7), high * 0.45, z + lean * 0.4), Vector3(-water, 0.0, z), Vector3(-water * 0.8, -1.5, z)]))
	var gray := P.look(0.105, 0.112, 0.115)
	var red := P.look(0.150, 0.045, 0.030)
	var planks := P.look(0.165, 0.150, 0.125, P.WOOD)
	var plates := P.look(0.074, 0.082, 0.086)
	for r in rows.size() - 1:
		var a := rows[r]
		var b := rows[r + 1]
		for i: int in [0, 1, 2, 4, 5, 6]:
			k.paint = red if i in [0, 6] else gray
			k.quad(b[i], a[i], a[i + 1], b[i + 1])
		k.paint = plates
		k.quad(a[4], a[3], b[3], b[4])
		k.quad(a[3], a[4], b[4], b[3])
		k.paint = gray                          # the bulwark along the edge
		for s: Array in [[a[3], b[3]], [a[4], b[4]]]:
			var up := Vector3(0, 1.0, 0)
			k.quad(s[0], s[1], s[1] + up, s[0] + up)
			k.quad(s[1], s[0], s[0] + up, s[1] + up)
	var last := rows[rows.size() - 1]
	k.quad(last[0], last[3], last[4], last[7])
	k.quad(last[7], last[4], last[3], last[0])
	# Hatches with canvas covers, between masts with booms.
	for z: float in [-31.0, -18.0, 15.0, 29.0]:
		k.paint = P.look(0.075, 0.080, 0.080)
		k.box(Vector3(0, 5.2, z), Vector3(6.6, 1.4, 8.6))
		k.paint = P.look(0.105, 0.115, 0.100, P.CANVAS)
		k.box(Vector3(0, 5.98, z), Vector3(6.4, 0.2, 8.4))
		k.paint = P.look(0.06, 0.055, 0.045, P.WOOD)
		for i in 4:
			k.box(Vector3(0, 6.1, z - 3.2 + i * 2.1), Vector3(6.5, 0.07, 0.12))
	for z: float in [-24.5, 22.0]:
		k.paint = P.look(0.150, 0.150, 0.135)
		k.tube(Vector3(0, 4.6, z), Vector3(0, 21.0, z), 0.42, 0.24, 10)
		k.box(Vector3(0, 6.2, z), Vector3(5.4, 3.0, 2.6))
		k.box(Vector3(0, 14.5, z), Vector3(5.0, 0.3, 0.6))
		for x: float in [-1.0, 1.0]:
			for way: float in [-1.0, 1.0]:
				k.tube(Vector3(x * 1.8, 7.6, z + way * 1.2), Vector3(x * 2.6, 13.0, z + way * 12.5), 0.17, 0.10, 6)
				k.tube(Vector3(0, 20.5, z), Vector3(x * 2.6, 13.0, z + way * 12.5), 0.03, -1.0, 4, false)
	# The bridge and the funnel amidships.
	var white := P.look(0.300, 0.295, 0.270)
	k.paint = white
	k.box(Vector3(0, 6.0, -1.0), Vector3(14.6, 2.8, 17.0))
	k.box(Vector3(0, 8.7, -1.8), Vector3(12.4, 2.6, 13.6))
	k.box(Vector3(0, 11.3, -4.6), Vector3(10.6, 2.6, 7.0))
	k.box(Vector3(0, 13.8, -5.4), Vector3(7.6, 2.4, 4.6))
	k.paint = P.look(0.190, 0.188, 0.175)
	k.box(Vector3(0, 7.45, -1.0), Vector3(15.4, 0.12, 18.0))
	k.box(Vector3(0, 10.05, -1.8), Vector3(14.8, 0.12, 14.6))
	k.box(Vector3(0, 12.65, -4.8), Vector3(15.2, 0.12, 7.8))
	k.paint = P.look(0.10, 0.10, 0.095)
	k.box(Vector3(0, 15.05, -5.4), Vector3(8.2, 0.14, 5.2))
	k.paint = glass
	k.box(Vector3(0, 14.1, -7.72), Vector3(7.0, 0.9, 0.06))
	for side: float in [-1.0, 1.0]:
		for i in 7:
			k.box(Vector3(side * 7.32, 6.2, -7.6 + i * 2.2), Vector3(0.05, 0.55, 0.55))
			k.box(Vector3(side * 6.22, 8.9, -7.2 + i * 1.8), Vector3(0.05, 0.6, 0.6))
	k.paint = P.look(0.045, 0.046, 0.047)
	k.lathe(ring([Vector2(1.75, 10.0), Vector2(1.55, 17.6), Vector2(1.68, 17.7), Vector2(1.68, 18.1), Vector2(1.25, 18.1), Vector2(1.2, 16.0), Vector2(0.0, 16.0)]), 18, P.at(0, 0, 1.4))
	k.paint = white
	for side: float in [-1.0, 1.0]:
		for z: float in [-2.6, 3.6]:            # lifeboats
			k.lathe(ring([Vector2(0.0, -3.6), Vector2(0.75, -2.4), Vector2(1.05, 0.0), Vector2(0.75, 2.4), Vector2(0.0, 3.6)]), 8, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(side * 6.6, 11.3, z)))
		for z: float in [5.2, 6.8]:
			k.lathe(ring([Vector2(0.30, 0.0), Vector2(0.30, 1.9), Vector2(0.62, 2.2), Vector2(0.0, 2.5)]), 8, P.at(side * 3.2, 10.0, z))
	k.box(Vector3(0, 8.7, 48.0), Vector3(6.8, 2.6, 6.0))
	k.paint = planks
	k.box(Vector3(0, 10.05, 48.0), Vector3(7.6, 0.12, 6.8))
	k.paint = P.look(0.05, 0.05, 0.05)
	for x: float in [-1.6, 1.6]:
		k.tube(Vector3(x, 9.0, -48.0), Vector3(x, 10.1, -48.0), 0.5, -1.0, 10)
	return k
