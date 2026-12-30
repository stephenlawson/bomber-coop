class_name SightingStation
extends RefCounted
## The B-29's pedestal sight, after photographs of the General Electric one: a cast
## base, two square gear cases that turn on it, and between them the sight itself,
## with a glass in a deep square housing, a ribbed lamp drum on top and a scalloped
## hand wheel on either side. The base stays put, the gear cases turn, and the sight
## tilts between them. Measured in meters from the hinge it tilts on. The gunner is
## at +Z.

const RISE := 0.105         # from the hinge up to the middle of the glass
const BASE := -0.335        # the underside of the base
const GLASS := Vector2(0.084, 0.084)
const WHEEL := 0.168        # from the middle to the hand wheels


static func _kit(hull: Hull) -> MeshKit:
	var kit := MeshKit.new()
	kit.material("cast", Materials.painted(Color(0.046, 0.045, 0.044), 0.035, 0.25, 0.47))
	kit.material("dark", Materials.painted(Color(0.030, 0.030, 0.031), 0.02, 0.10, 0.60))
	kit.material("steel", Materials.painted(Color(0.42, 0.41, 0.39), 0.25, 0.75, 0.40))
	kit.material("cable", Materials.painted(Color(0.032, 0.030, 0.028), 0.0, 0.0, 0.55))
	kit.material("plate", Materials.painted(Color(0.115, 0.115, 0.110), 0.35, 0.35, 0.45))
	kit.material("words", Materials.painted(Color(0.46, 0.45, 0.41), 0.10, 0.10, 0.60))
	kit.material("lens", Materials.painted(Color(0.30, 0.33, 0.34), 0.0, 0.10, 0.12))
	kit.material("olive", hull._kit.look("olive"))
	return kit


## A rectangle with round corners, going round to the left from its lower right.
static func _rounded(half: Vector2, r: float, middle := Vector2.ZERO) -> PackedVector2Array:
	var out := PackedVector2Array()
	for corner in 4:
		var at := Vector2([half.x - r, half.x - r, r - half.x, r - half.x][corner], [r - half.y, half.y - r, half.y - r, r - half.y][corner])
		for i in 5:
			out.append(middle + at + Vector2.from_angle(-PI * 0.5 + (corner + i / 4.0) * PI * 0.5) * r)
	return out


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3) -> void:
	var flip := (b - a).cross(c - a).dot(na + nb + nc) > 0.0
	for one: Array in ([[a, na], [c, nc], [b, nb]] if flip else [[a, na], [b, nb], [c, nc]]):
		st.set_normal(one[1])
		st.set_uv(Vector2.ZERO)
		st.add_vertex(one[0])


## A flat shape made thick, from one z to another, with its edges broken. hole: an
## outline with as many points, left open. soft: round, so it has no edges round it.
static func _slab(kit: MeshKit, key: String, line: PackedVector2Array, from: float, to: float, edge: float, place := Transform3D.IDENTITY, soft := false, hole := PackedVector2Array()) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var many := line.size()
	var loops: Array[PackedVector2Array] = [line]
	if not hole.is_empty():
		loops.append(hole)
	var caps: Array[PackedVector2Array] = []
	for which in loops.size():
		var loop := loops[which]
		var out := 1.0 if which == 0 else -1.0
		var flat := PackedVector2Array()            # each side's normal
		for i in many:
			flat.append((loop[(i + 1) % many] - loop[i]).normalized().rotated(-PI * 0.5) * out)
		var less := PackedVector2Array()
		var bend := PackedVector2Array()
		for i in many:
			var a := flat[posmod(i - 1, many)]
			var b := flat[i]
			less.append(loop[i] - (a + b) / maxf(1.0 + a.dot(b), 0.4) * edge)
			bend.append((a + b).normalized())
		caps.append(less)
		for i in many:
			var k := (i + 1) % many
			var na := bend[i] if soft else flat[i]
			var nb := bend[k] if soft else flat[i]
			for strip: Array in [[less, from, loop, from + edge, -0.7], [loop, from + edge, loop, to - edge, 0.0], [loop, to - edge, less, to, 0.7]]:
				var a0 := Vector3(strip[0][i].x, strip[0][i].y, strip[1])
				var b0 := Vector3(strip[0][k].x, strip[0][k].y, strip[1])
				var a1 := Vector3(strip[2][i].x, strip[2][i].y, strip[3])
				var b1 := Vector3(strip[2][k].x, strip[2][k].y, strip[3])
				var va := Vector3(na.x, na.y, strip[4]).normalized()
				var vb := Vector3(nb.x, nb.y, strip[4]).normalized()
				_tri(st, a0, b0, a1, va, vb, va)
				_tri(st, b0, b1, a1, vb, vb, va)
	for z: float in [from, to]:
		var n := Vector3(0, 0, -1.0 if z == from else 1.0)
		if hole.is_empty():
			var order := Geometry2D.triangulate_polygon(caps[0])
			for i in range(0, order.size(), 3):
				_tri(st, Vector3(caps[0][order[i]].x, caps[0][order[i]].y, z), Vector3(caps[0][order[i + 1]].x, caps[0][order[i + 1]].y, z), Vector3(caps[0][order[i + 2]].x, caps[0][order[i + 2]].y, z), n, n, n)
		else:
			for i in many:
				var k := (i + 1) % many
				_tri(st, Vector3(caps[0][i].x, caps[0][i].y, z), Vector3(caps[0][k].x, caps[0][k].y, z), Vector3(caps[1][i].x, caps[1][i].y, z), n, n, n)
				_tri(st, Vector3(caps[0][k].x, caps[0][k].y, z), Vector3(caps[1][k].x, caps[1][k].y, z), Vector3(caps[1][i].x, caps[1][i].y, z), n, n, n)
	kit.add(key, st.commit(), place)


static func _bolt(kit: MeshKit, at: Vector3, way: Vector3, r := 0.0046) -> void:
	kit.tube("steel", at, at + way * r * 0.75, r, -1.0, 6)


static func _bend(kit: MeshKit, points: Array[Vector3], r: float, key := "cable") -> void:
	var line := Curve3D.new()
	for i in points.size():
		var along := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]) * 0.18
		line.add_point(points[i], -along, along)
	line.bake_interval = 0.007
	kit.hose(key, line.get_baked_points(), r, 10)


## A pot with a rounded lid, along an axis.
static func _bell(kit: MeshKit, from: Vector3, to: Vector3, r: float) -> void:
	var way := (to - from).normalized()
	kit.tube("cast", from, to - way * r * 0.35, r, -1.0, 28)
	kit.tube("cast", to - way * r * 0.35, to - way * r * 0.08, r, r * 0.80, 28)
	kit.tube("cast", to - way * r * 0.08, to + way * r * 0.10, r * 0.80, r * 0.42, 28)
	kit.tube("steel", to, to + way * r * 0.20, r * 0.16, -1.0, 10)
	kit.tube("steel", from.lerp(to, 0.30), from.lerp(to, 0.30) + way * r * 0.12, r * 1.05, -1.0, 28)


## The part that tilts. Its middle is the middle of the glass.
static func head(hull: Hull, size: float) -> Node3D:
	var kit := _kit(hull)
	var hinge := Vector3(0, -RISE, 0)
	# The deep housing round the glass, and a thinner bezel in front of it.
	_slab(kit, "cast", _rounded(Vector2(0.066, 0.064), 0.008), -0.040, 0.020, 0.0025, Transform3D.IDENTITY, false, _rounded(GLASS * 0.5 + Vector2(0.002, 0.002), 0.005))
	_slab(kit, "dark", _rounded(Vector2(0.056, 0.055), 0.010), 0.018, 0.030, 0.0020, Transform3D.IDENTITY, false, _rounded(GLASS * 0.5, 0.004))
	for x: float in [-0.061, 0.061]:
		for y: float in [-0.052, 0.0, 0.052]:
			_bolt(kit, Vector3(x, y, 0.020), Vector3.BACK, 0.0030)
	# The lens of the lamp, seen edge-on at the top of the opening.
	kit.tube("dark", Vector3(0, 0.0425, -0.012), Vector3(0, 0.0385, -0.012), 0.034, -1.0, 32)
	kit.tube("lens", Vector3(0, 0.0390, -0.012), Vector3(0, 0.0375, -0.012), 0.031, -1.0, 32)
	# The lamp drum on top lies along the line of sight, with ribs to cool it.
	var lamp := Vector3(0, 0.100, 0)
	kit.tube("cast", lamp + Vector3(0, 0, -0.078), lamp + Vector3(0, 0, 0.022), 0.0335, -1.0, 36)
	kit.tube("cast", lamp + Vector3(0, 0, 0.022), lamp + Vector3(0, 0, 0.036), 0.0335, 0.026, 36)
	kit.tube("cast", lamp + Vector3(0, 0, 0.036), lamp + Vector3(0, 0, 0.042), 0.026, 0.012, 36)
	kit.tube("cast", lamp + Vector3(0, 0, -0.078), lamp + Vector3(0, 0, -0.090), 0.0335, 0.024, 36)
	for i in 5:
		kit.tube("cast", lamp + Vector3(0, 0, -0.068 + i * 0.013), lamp + Vector3(0, 0, -0.063 + i * 0.013), 0.0372, -1.0, 36)
	kit.tube("steel", lamp + Vector3(0, 0, 0.006), lamp + Vector3(0, 0, 0.013), 0.0350, -1.0, 36)
	kit.tube("steel", lamp + Vector3(0, 0, 0.040), lamp + Vector3(0, 0, 0.046), 0.0055, -1.0, 6)
	_slab(kit, "cast", _rounded(Vector2(0.030, 0.012), 0.004, Vector2(0, 0.069)), -0.060, 0.012, 0.002)
	# A rubber pad for the forehead.
	_slab(kit, "cable", _rounded(Vector2(0.030, 0.013), 0.006, Vector2(0, 0.071)), 0.030, 0.046, 0.004, Transform3D.IDENTITY, true)
	for x: float in [-0.018, 0.018]:
		kit.tube("steel", Vector3(x, 0.071, 0.010), Vector3(x, 0.071, 0.034), 0.0032, -1.0, 8)
	# The plate under the glass, cut off at the corners, and the block it is bolted to.
	var plate := PackedVector2Array([Vector2(0.030, -0.118), Vector2(0.052, -0.092), Vector2(0.060, -0.060), Vector2(-0.060, -0.060), Vector2(-0.052, -0.092), Vector2(-0.030, -0.118)])
	_slab(kit, "cast", plate, 0.004, 0.024, 0.0025)
	_slab(kit, "cast", _rounded(Vector2(0.056, 0.040), 0.006, Vector2(0, -0.096)), -0.046, 0.010, 0.003)
	for at: Vector2 in [Vector2(-0.027, -0.076), Vector2(0.027, -0.076), Vector2(0.0, -0.090)]:
		_bolt(kit, Vector3(at.x, at.y, 0.024), Vector3.BACK, 0.0052)
	# The spare ring sight, folded out of the way.
	var ring := PackedVector3Array()
	for i in 24:
		ring.append(Vector3(0.081, 0.004, -0.010) + Vector3(cos(i * TAU / 24.0), sin(i * TAU / 24.0), 0) * 0.0090)
	kit.hose("steel", ring, 0.0014, 6, true)
	kit.tube("steel", Vector3(0.081, -0.005, -0.010), Vector3(0.069, -0.048, -0.010), 0.0020, -1.0, 8)
	# A drum on the hinge, two metal bands round it, and the hand wheel. The gunner turns
	# one for the range.
	for side: float in [-1.0, 1.0]:
		var step := func(from: float, to: float, r: float, r2: float, key: String) -> void:
			kit.tube(key, hinge + Vector3(from * side, 0, 0), hinge + Vector3(to * side, 0, 0), r, r2, 40)
		step.call(0.050, 0.074, 0.030, -1.0, "cast")
		step.call(0.074, 0.120, 0.0440, -1.0, "cast")
		step.call(0.120, 0.150, 0.0415, -1.0, "dark")
		step.call(0.1215, 0.1275, 0.0430, -1.0, "steel")
		step.call(0.1410, 0.1470, 0.0430, -1.0, "steel")
		step.call(0.184, 0.190, 0.024, 0.021, "dark")
		step.call(0.190, 0.196, 0.0085, -1.0, "steel")
		var wheel := PackedVector2Array()
		for i in 81:
			var a := i * TAU / 81.0
			wheel.append(Vector2.from_angle(a) * (0.0375 + 0.0040 * pow(0.5 + 0.5 * cos(a * 9.0), 0.8)))
		_slab(kit, "cable", wheel, 0.152, 0.184, 0.005, Transform3D(Basis(Vector3.UP, PI * 0.5 * side), hinge), true)
		# The trigger, under the thumb.
		kit.box("cast", hinge + Vector3(0.132 * side, 0.045, 0.004), Vector3(0.018, 0.012, 0.020))
		kit.tube("steel", hinge + Vector3(0.132 * side, 0.049, 0.011), hinge + Vector3(0.132 * side, 0.055, 0.017), 0.0050, -1.0, 14)
	# A thick cable from the lamp to the drum on the right.
	_bend(kit, [lamp + Vector3(0.026, 0.0, -0.055), Vector3(0.060, 0.090, -0.060), Vector3(0.088, 0.045, -0.054), Vector3(0.096, -0.020, -0.044), Vector3(0.090, -0.070, -0.028)], 0.0068)
	return _done(kit, size)


## The part that only turns: two gear cases with their gyros, on a neck.
static func yoke(hull: Hull, size: float) -> Node3D:
	var kit := _kit(hull)
	var left := PackedVector2Array([Vector2(-0.078, -0.190), Vector2(-0.074, -0.176), Vector2(-0.074, -0.022), Vector2(-0.082, -0.012), Vector2(-0.138, -0.012), Vector2(-0.146, -0.022), Vector2(-0.140, -0.176), Vector2(-0.132, -0.186), Vector2(-0.112, -0.186), Vector2(-0.110, -0.190)])
	_slab(kit, "cast", left, -0.056, 0.034, 0.004)
	var right := PackedVector2Array([Vector2(0.138, -0.170), Vector2(0.146, -0.022), Vector2(0.138, -0.012), Vector2(0.082, -0.012), Vector2(0.074, -0.022), Vector2(0.074, -0.164), Vector2(0.080, -0.170)])
	_slab(kit, "cast", right, -0.056, 0.030, 0.004)
	for at: Vector2 in [Vector2(-0.134, -0.030), Vector2(-0.084, -0.030), Vector2(-0.132, -0.172), Vector2(-0.082, -0.172)]:
		_bolt(kit, Vector3(at.x, at.y, 0.034), Vector3.BACK)
	for at: Vector2 in [Vector2(0.134, -0.030), Vector2(0.084, -0.030), Vector2(0.130, -0.158), Vector2(0.084, -0.158)]:
		_bolt(kit, Vector3(at.x, at.y, 0.030), Vector3.BACK)
	for at: Vector2 in [Vector2(-0.135, -0.186), Vector2(-0.092, -0.190), Vector2(0.090, -0.170), Vector2(0.128, -0.170)]:
		kit.tube("steel", Vector3(at.x, at.y, 0.012), Vector3(at.x, at.y - 0.007, 0.012), 0.0060, -1.0, 8)
	# Name plates on the right one.
	for y: float in [-0.072, -0.096]:
		_slab(kit, "plate", _rounded(Vector2(0.027, 0.010), 0.002, Vector2(0.110, y)), 0.029, 0.0318, 0.0006)
		for row in 3:
			kit.box("words", Vector3(0.110, y + 0.005 - row * 0.005, 0.0320), Vector3([0.040, 0.034, 0.038][row], 0.0014, 0.0004))
	# What joins them, low behind the sight, and the hump in front of it.
	_slab(kit, "cast", _rounded(Vector2(0.080, 0.022), 0.006, Vector2(0, -0.150)), -0.050, -0.006, 0.003)
	var hump := PackedVector2Array([Vector2(0.026, -0.205), Vector2(0.056, -0.172), Vector2(0.071, -0.136), Vector2(0.071, -0.124), Vector2(0.060, -0.114), Vector2(-0.060, -0.114), Vector2(-0.071, -0.124), Vector2(-0.071, -0.136), Vector2(-0.056, -0.172), Vector2(-0.026, -0.205)])
	_slab(kit, "cast", hump, -0.030, 0.046, 0.010)
	kit.tube("cast", Vector3(0, -0.222, -0.002), Vector3(0, -0.190, -0.002), 0.031, -1.0, 28)
	kit.tube("steel", Vector3(0, -0.214, -0.002), Vector3(0, -0.206, -0.002), 0.0330, -1.0, 28)
	# The gyros' ends stick out in front.
	_bell(kit, Vector3(-0.108, -0.070, -0.050), Vector3(-0.108, -0.070, -0.082), 0.031)
	_bell(kit, Vector3(0.108, -0.098, -0.050), Vector3(0.108, -0.098, -0.082), 0.031)
	# Wires, down to the base.
	_bend(kit, [Vector3(-0.088, -0.186, -0.020), Vector3(-0.092, -0.222, -0.010), Vector3(-0.080, -0.252, 0.004), Vector3(-0.056, -0.268, 0.012)], 0.0052)
	_bend(kit, [Vector3(-0.118, -0.186, -0.030), Vector3(-0.120, -0.226, -0.024), Vector3(-0.100, -0.260, -0.010), Vector3(-0.060, -0.276, -0.006)], 0.0044)
	_bend(kit, [Vector3(0.110, -0.170, -0.020), Vector3(0.116, -0.210, -0.012), Vector3(0.098, -0.250, 0.004), Vector3(0.056, -0.268, 0.012)], 0.0052)
	return _done(kit, size)


## What it stands on. This part does not move.
static func base(hull: Hull, size: float) -> Node3D:
	var kit := _kit(hull)
	kit.tube("cast", Vector3(0, -0.250, -0.002), Vector3(0, -0.216, -0.002), 0.036, 0.034, 32)
	kit.tube("steel", Vector3(0, -0.240, -0.002), Vector3(0, -0.232, -0.002), 0.0375, -1.0, 32)
	for side: float in [-1.0, 1.0]:
		_bell(kit, Vector3(0.052 * side, -0.306, 0.012), Vector3(0.052 * side, -0.256, 0.012), 0.021)
	kit.tube("cast", Vector3(0, -0.302, -0.002), Vector3(0, -0.250, -0.002), 0.050, 0.037, 32)
	var flat := Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3.ZERO)       # z of the slab goes up
	_slab(kit, "cast", _rounded(Vector2(0.086, 0.062), 0.018), -0.327, -0.298, 0.005, flat)
	_slab(kit, "cast", _rounded(Vector2(0.097, 0.070), 0.012), BASE, -0.325, 0.002, flat)
	for x: float in [-0.052, -0.017, 0.017, 0.052]:
		kit.tube("steel", Vector3(x, -0.312, 0.060), Vector3(x, -0.312, 0.070), 0.0085, 0.0075, 14)
	for x: float in [-0.086, 0.086]:
		for z: float in [-0.056, 0.056]:
			_bolt(kit, Vector3(x, -0.325, z), Vector3.UP, 0.0060)
	for i in 6:
		var a := i * TAU / 6.0 + 0.3
		_bolt(kit, Vector3(cos(a) * 0.066, -0.298, sin(a) * 0.044), Vector3.UP, 0.0048)
	return _done(kit, size)


static func _done(kit: MeshKit, size: float) -> Node3D:
	var out := Node3D.new()
	kit.finish(out)
	out.scale = Vector3.ONE * size
	for part: MeshInstance3D in out.get_children():
		part.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	return out
