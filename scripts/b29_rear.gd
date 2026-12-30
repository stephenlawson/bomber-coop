class_name B29Rear
extends B29Shapes
## The B-29 behind the gunners' cabin, after a walk through a preserved one: the round
## door that stands open, a narrow plank through bare green frames, control cables, the
## small engine that made power on the ground, orange ammunition boxes, and the tail
## gunner's padded room. Everything is for show.

const BACK := HullB29.BACK_WALL
const TAIL := HullB29.TAIL_WALL
const HEAD := Vector3(0, HullB29.TAIL_FLOOR + 0.42, TAIL)
const PLANK := 0.22                  # half as wide


func build() -> void:
	_use_paints()
	_wall_round_door(Vector3(0, AFT + 0.80, BACK), 0.43, -1.0)
	_wall_round_door(HEAD, 0.40, 1.0)
	_add_plank()
	_add_cables()
	_add_power()
	_add_ammunition()
	_add_tail_room()
	_finish("rear", 14.0)
	_add_open_lid()


## How high the plank is.
func _walk(z: float) -> float:
	return HullB29._crawlway(z)


## A wall with one round opening, padded on the side of the cabin (-1 is ahead of it).
func _wall_round_door(hole: Vector3, wide: float, cabin: float) -> void:
	for side: float in [-1.0, 1.0]:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 120:
			var p: Array[Vector3] = []
			for a: float in [i * TAU / 120.0, (i + 1) * TAU / 120.0]:
				p.append(hole + Vector3(sin(a), cos(a), 0) * wide)
				p.append(_hull._to_skin(hole, a, hole.z))
			var points := [p[0], p[1], p[3], p[0], p[3], p[2]]
			for j in 6:
				var q: Vector3 = points[j if side > 0.0 else 5 - j]
				st.set_normal(Vector3(0, 0, side))
				st.set_uv(Vector2(q.x, q.y))
				st.add_vertex(q + Vector3(0, 0, 0.012 * side))
		st.index()
		_kit.add("cloth_wall" if side == cabin else "leaf_wall", st.commit(), Transform3D.IDENTITY)
		var turn := Transform3D(Basis(Vector3.RIGHT, PI * 0.5 * side), hole + Vector3(0, 0, 0.012 * side))
		_lathe(_kit, "leaf", [Vector2(wide - 0.010, -0.012), Vector2(wide - 0.010, 0.020), Vector2(wide - 0.002, 0.026), Vector2(wide + 0.014, 0.022), Vector2(wide + 0.048, 0.010), Vector2(wide + 0.052, 0.004), Vector2(wide + 0.052, -0.004)], turn, 72)
		for i in 52:
			var a := i * TAU / 52.0
			var at := hole + Vector3(cos(a), sin(a), 0) * (wide + 0.034)
			if at.distance_to(Vector3(0, _hull.middle(hole.z), hole.z)) < _hull._to_skin(Vector3(0, _hull.middle(hole.z), hole.z), atan2(at.x, at.y - _hull.middle(hole.z)), hole.z).distance_to(Vector3(0, _hull.middle(hole.z), hole.z)) - 0.02:
				_rivet(_kit, "rivets_leaf", at + Vector3(0, 0, 0.0275 * side), Vector3(0, 0, side), 0.0062)
	for degrees: float in [34.0, 68.0, 102.0, 136.0]:
		for s: float in [-1.0, 1.0]:
			var out := Vector3(sin(deg_to_rad(degrees)) * s, cos(deg_to_rad(degrees)), 0)
			var far := _hull._to_skin(hole, deg_to_rad(degrees) * s, hole.z)
			if far.distance_to(hole) > wide + 0.16:
				_channel(hole + out * (wide + 0.06) - Vector3(0, 0, 0.012 * cabin), far - out * 0.04 - Vector3(0, 0, 0.012 * cabin), -cabin, "leaf")


## The first door, swung back into the empty body behind it.
func _add_open_lid() -> void:
	var pivot := Node3D.new()
	pivot.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(-104.0)), Vector3(-0.495, AFT + 0.80, BACK + 0.060))
	_hull.add_child(pivot)
	var kit := MeshKit.new()
	for key: String in _paints:
		kit.material(key, _paints[key])
	_lid(kit, 0.445, B29Shell.WINDOW)
	for off: float in [-0.13, 0.13]:
		kit.bar("steel", Vector3(-0.490, off, -0.012), Vector3(-0.355, off, -0.028), 0.038, 0.014, Vector3.FORWARD)
		kit.tube("steel", Vector3(-0.490, off - 0.030, 0.0), Vector3(-0.490, off + 0.030, 0.0), 0.017, -1.0, 16)
	kit.finish(pivot)
	for part: MeshInstance3D in pivot.get_children():
		part.position = Vector3(0.490, 0, 0)
		part.visibility_range_end = 14.0


func _add_plank() -> void:
	var slope := Basis(Vector3.RIGHT, -atan2(_walk(TAIL) - _walk(BACK), TAIL - BACK))
	var many := roundi((TAIL - BACK) / 0.78)
	var long := (TAIL - BACK) / many
	for i in many:
		var z := BACK + (i + 0.5) * long
		var at := Vector3(0, _walk(z), z)
		_kit.box("deck", at - Vector3(0, 0.014, 0), Vector3(PLANK * 2.0, 0.026, long - 0.006), slope)
		for x: float in [-PLANK - 0.007, PLANK + 0.007]:
			_kit.box("zinc", at + Vector3(x, -0.022, 0), Vector3(0.010, 0.058, long + 0.004), slope)
		for k in 5:                       # strips to hold on to
			_kit.box("zinc", at + slope * Vector3(0, 0.001, (k - 2) * long / 5.0), Vector3(PLANK * 1.86, 0.005, 0.016), slope)
		var foot := z - long * 0.5 + 0.05
		for side: float in [-1.0, 1.0]:
			var low := _hull.skin(foot, PI - 0.34 * side, 0.03)
			if absf(foot - 8.9) > 0.55:
				_kit.tube("leaf", low, Vector3(PLANK * side, _walk(foot) - 0.035, foot), 0.011, -1.0, 10)
				_kit.tube("leaf", low, Vector3(PLANK * 0.3 * side, _walk(foot + 0.30) - 0.030, foot + 0.30), 0.009, -1.0, 10)
	# The works of the belly turret stand up beside and below it.
	_drum(Vector3(0, -0.505, 8.90), Vector3.UP, 0.400, 0.075)


## Steel cables to the tail, in pairs, with turnbuckles, through black blocks on the frames.
func _add_cables() -> void:
	for degrees: float in [-26.0, -23.5, -21.0, 21.0, 23.5, 26.0, 92.0, 94.5, -92.0, -94.5]:
		var a := deg_to_rad(degrees)
		var line := PackedVector3Array()
		var z := BACK + 0.02
		while z < TAIL:
			line.append(_hull.skin(z, a, 0.080))
			z += 0.46
		line.append(_hull.skin(TAIL - 0.02, a, 0.080))
		_kit.hose("bright", line, 0.0026, 5)
		var at := 6.4 + fposmod(degrees * 0.31, 2.4)
		var p := _hull.skin(at, a, 0.080)
		var q := _hull.skin(at + 0.17, a, 0.080)
		_kit.tube("zinc", p, q, 0.0062, -1.0, 8)
	for i in range(1, 9):
		var z := BACK + 0.42 + i * 0.92
		for middle: Array in [[23.5, 0.150], [-23.5, 0.150], [93.25, 0.080], [-93.25, 0.080]]:
			var a := deg_to_rad(middle[0])
			if z > TAIL - 0.1:
				continue
			var into := (_hull.skin(z, a, 0.5) - _hull.skin(z, a)).normalized()
			_kit.box("black", _hull.skin(z, a, 0.078), Vector3(middle[1], 0.022, 0.016), Basis(into.cross(Vector3.BACK), into, Vector3.BACK).orthonormalized())
	# Pipes for the oxygen and the oil.
	for run: Array in [[-70.0, 0.0085, "bright"], [-73.0, 0.0065, "bright"], [72.0, 0.0110, "rubber"]]:
		var line := PackedVector3Array()
		var z := BACK + 0.02
		while z < TAIL:
			line.append(_hull.skin(z, deg_to_rad(run[0]), 0.062))
			z += 0.40
		_kit.hose(run[2], line, run[1], 8)


## The putt-putt: a small engine with a dynamo that gave power on the ground.
func _add_power() -> void:
	var at := Vector3(-0.66, _walk(6.15) - 0.03, 6.15)
	for x: float in [-0.13, 0.13]:
		_kit.bar("leaf", at + Vector3(x, 0, -0.30), at + Vector3(x, 0, 0.30), 0.036, 0.036, Vector3.UP)
	for z: float in [-0.24, 0.24]:
		_kit.bar("leaf", at + Vector3(-0.16, 0, z), at + Vector3(0.16, 0, z), 0.030, 0.030, Vector3.UP)
		var low := _hull._beside(-1.0, at.y - 0.12, at.z + z, -0.02)
		_kit.tube("leaf", at + Vector3(-0.13, 0, z), low, 0.012, -1.0, 10)
	_kit.tube("black", at + Vector3(0, 0.135, 0.02), at + Vector3(0, 0.135, 0.30), 0.105, -1.0, 32)
	_kit.tube("dull", at + Vector3(0, 0.135, -0.20), at + Vector3(0, 0.135, 0.02), 0.085, -1.0, 28)
	for i in 9:
		_kit.tube("gray", at + Vector3(0, 0.215 + i * 0.016, -0.10), at + Vector3(0, 0.221 + i * 0.016, -0.10), 0.072, -1.0, 28)
	_kit.tube("dull", at + Vector3(0, 0.20, -0.10), at + Vector3(0, 0.375, -0.10), 0.046, -1.0, 20)
	_lathe(_kit, "black", [Vector2(0.0, -0.02), Vector2(0.115, -0.02), Vector2(0.125, 0.0), Vector2(0.125, 0.035), Vector2(0.105, 0.055), Vector2(0.0, 0.055)], Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), at + Vector3(0, 0.135, -0.215)), 36)
	_case("orange", Transform3D(Basis.IDENTITY, at + Vector3(-0.045, 0.345, 0.16)), Vector3(0.200, 0.130, 0.220), 0.026)
	_kit.tube("zinc", at + Vector3(-0.045, 0.41, 0.16), at + Vector3(-0.045, 0.432, 0.16), 0.024, -1.0, 18)
	_kit.hose("steel", _curve([at + Vector3(-0.045, 0.30, -0.10), at + Vector3(-0.13, 0.30, -0.12), at + Vector3(-0.19, 0.16, -0.18), _hull._beside(-1.0, at.y + 0.02, at.z - 0.25, -0.02)], 20), 0.020, 12)
	_loom([at + Vector3(0.05, 0.22, 0.27), at + Vector3(0.0, 0.34, 0.33), _hull._beside(-1.0, 0.25, 6.62, -0.05), _hull.skin(6.80, deg_to_rad(-60.0), 0.06)], 6)
	# A coil of rope and spare tins across from it.
	for i in 5:
		_ring_of("rope", Vector3(0.70, _walk(6.3) - 0.06 + i * 0.020, 6.25), 0.120 - 0.006 * (i % 2), 0.0105)


func _ring_of(key: String, at: Vector3, wide: float, thick: float) -> void:
	var line := PackedVector3Array()
	for i in 32:
		line.append(at + Vector3(cos(i * TAU / 32.0) * wide, 0.004 * sin(i * 1.7), sin(i * TAU / 32.0) * wide))
	_kit.hose(key, line, thick, 8, true)


## Long orange boxes on both sides, and the chutes that take the rounds to the tail guns.
func _add_ammunition() -> void:
	var hull := _hull as HullB29
	for side: float in [-1.0, 1.0]:
		for i in 3:
			var along := 9.86 + i * 0.70
			var y := _walk(along) + 0.235
			var x := side * (hull._half_width(along + 0.33, y - 0.18) - 0.135)
			var place := Transform3D(Basis.IDENTITY, Vector3(x, y, along))
			_case("orange", place, Vector3(0.180, 0.330, 0.640), 0.008)
			_case("orange", place * Transform3D(Basis.IDENTITY, Vector3(0, 0.172, 0)), Vector3(0.190, 0.020, 0.650), 0.006)
			for shift: float in [-0.21, 0.21]:
				_kit.box("zinc", place * Vector3(0, 0, shift), Vector3(0.186, 0.336, 0.022))
				_kit.box("steel", place * Vector3(-side * 0.096, 0.130, shift), Vector3(0.010, 0.050, 0.030))
			for k in 9:
				_rivet(_kit, "rivets_zinc", place * Vector3(-side * 0.0905, -0.145, -0.28 + k * 0.07), Vector3(-side, 0, 0), 0.0055)
			_words("CAL .50\nTAIL GUNS\n500 RDS", place * Transform3D(Basis(Vector3.UP, -PI * 0.5 * side), Vector3(-side * 0.0915, 0.010, 0)), 0.030, Color(0.10, 0.09, 0.08))
		var points: Array[Vector3] = [Vector3(0.40 * side, 0.27, 11.55), Vector3(0.42 * side, 0.34, 11.95), Vector3(0.44 * side, 0.36, 12.35)]
		for along: float in [12.8, 13.3, 13.8, 14.2]:
			points.append(_hull.skin(along, deg_to_rad(108.0 * side), 0.050))
		points.append(Vector3(0.11 * side, 0.45, 14.56))
		var line := _curve(points, 96)
		_kit.hose("rubber", line, 0.026, 8)
		for i in range(0, line.size() - 1):          # it is made of links, each with a rib
			var way := (line[i + 1] - line[i]).normalized()
			var long := line[i].distance_to(line[i + 1])
			var turn := Basis(way.cross(Vector3.UP).normalized(), way.cross(Vector3.UP).normalized().cross(way) * -1.0, way).orthonormalized()
			_kit.box("steel", line[i] + way * long * 0.35, Vector3(0.036, 0.086, long * 0.62), turn)


# --- the tail gunner's room --------------------------------------------------------------------------

func _add_tail_room() -> void:
	var hull := _hull as HullB29
	const END := 13.50
	var y := HullB29.TAIL_FLOOR
	for i in 2:
		var a := lerpf(TAIL + 0.012, END, i / 2.0)
		var b := lerpf(TAIL + 0.012, END, (i + 1) / 2.0)
		var half := minf(hull._half_width(a, y - 0.02), hull._half_width(b, y - 0.02)) - 0.012
		_kit.box("ply", Vector3(0, y - 0.012, (a + b) * 0.5), Vector3(half * 2.0, 0.024, b - a - 0.004))
		for x: float in [-half + 0.03, 0.0, half - 0.03]:
			for z: float in [a + 0.03, b - 0.03]:
				_rivet(_kit, "rivets_zinc", Vector3(x, y, z), Vector3.UP, 0.0060)
	# The folding seat, on a bar across the room.
	var seat := Vector3(0, 0.0, 13.93)
	for along: float in [-0.13, 0.13]:
		var right := Vector3(hull._half_width(seat.z + along, -0.045) - 0.004, -0.045, seat.z + along)
		_kit.tube("steel", right * Vector3(-1, 1, 1), right, 0.0165, -1.0, 16)
	_case("armor", Transform3D(Basis.IDENTITY, seat - Vector3(0, 0.022, 0)), Vector3(0.340, 0.014, 0.320), 0.006)
	_pad("khaki", Transform3D(Basis.IDENTITY, seat + Vector3(0, 0.012, 0)), Vector3(0.165, 0.032, 0.155), 4.2)
	_pad("khaki", Transform3D(Basis(Vector3.RIGHT, PI * 0.5 - 0.08), seat + Vector3(0, 0.255, -0.190)), Vector3(0.155, 0.028, 0.100), 3.6)
	_kit.box("armor", seat + Vector3(0, 0.255, -0.222), Vector3(0.300, 0.190, 0.006), Basis(Vector3.RIGHT, -0.08))
	for x: float in [-0.12, 0.12]:
		_kit.bar("black", seat + Vector3(x, -0.020, -0.165), seat + Vector3(x, 0.330, -0.232), 0.026, 0.008, Vector3.FORWARD)
	# Air: two green bottles, a regulator and its hose.
	for i in 2:
		var foot := _hull.skin(12.66 + i * 0.17, deg_to_rad(-116.0), 0.085)
		_bottle(foot, Vector3(0.05, 1, 0).normalized(), 0.44, 0.060, false, "leaf")
	for lift: float in [0.12, 0.31]:
		_kit.bar("zinc", _hull.skin(12.57, deg_to_rad(-112.0), 0.150) + Vector3(0.0, lift, 0), _hull.skin(12.93, deg_to_rad(-112.0), 0.150) + Vector3(0.0, lift, 0), 0.022, 0.003, Vector3.RIGHT)
	var box := _hung(1.0, 0.62, 13.06, 0.032)
	_case("panel", box, Vector3(0.170, 0.190, 0.050), 0.006)
	_panel(box * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.026)), Vector2(0.160, 0.180), [[0.045, "dd"], [-0.005, "lsl"], [-0.050, "ssk"]])
	var air := _hung(-1.0, 0.70, 13.10, 0.030)
	_case("leaf", air, Vector3(0.105, 0.135, 0.050), 0.007)
	_dial(air, Vector3(0, 0.030, 0.025), 0.022, 0.6)
	_knob(air, Vector3(0, -0.030, 0.025), 0.012, 0.4)
	_hose_run("rubber", [air * Vector3(0, -0.065, 0.01), air * Vector3(-0.02, -0.20, 0.03), _hull.skin(13.35, deg_to_rad(-104.0), 0.05), _hull.skin(13.62, deg_to_rad(-94.0), 0.05), _hull.skin(13.72, deg_to_rad(-80.0), 0.06)], 0.0105, 34)
	_hose_run("tag", [_hull.skin(TAIL + 0.03, deg_to_rad(84.0), 0.030), _hull.skin(12.9, deg_to_rad(80.0), 0.030), _hull.skin(13.4, deg_to_rad(84.0), 0.030), _hull.skin(13.86, deg_to_rad(100.0), 0.035)], 0.0065, 34)
	_loom([_hull.skin(TAIL + 0.03, deg_to_rad(58.0), 0.030), _hull.skin(12.9, deg_to_rad(60.0), 0.030), _hull.skin(13.4, deg_to_rad(62.0), 0.030), _hull.skin(13.80, deg_to_rad(94.0), 0.032)], 6, 0.0048)
	_loom([_hull.skin(TAIL + 0.03, deg_to_rad(-58.0), 0.030), _hull.skin(12.9, deg_to_rad(-60.0), 0.030), _hull.skin(13.5, deg_to_rad(-62.0), 0.030), _hull.skin(13.80, deg_to_rad(-94.0), 0.032)], 5, 0.0048)
