class_name B17Passage
extends B17Shapes
## The way from the bomb bay to the nose of the B-17, after a walk-through of a real
## one: a few steps up to the top gunner's floor, the round plate the gunner stands on,
## and between the pilots' seats an open well. A plank runs along its bottom, under the
## pilots' deck, to the doorway into the nose.

const FLOOR := HullB17.FLOOR
const DECK := HullB17.DECK
const WELL := HullB17.WELL_FLOOR
const BACK := HullB17.WELL_BACK       # where the opening in the deck begins
const FRONT := HullB17.WELL_FRONT     # and ends, below the throttles
const HALF := HullB17.WELL_HALF
const WALL := B17Nose.WALL
const RIBS: Array[float] = [-7.42, -7.84, -8.20, -8.56, -8.92, -9.28, -9.60]


func build() -> void:
	_use_paints()
	_add_steps()
	_add_deck()
	_add_well()
	_add_belly()
	_add_gear()
	_finish("passage", 12.0)


## Up from the bomb bay. The collision underneath is a smooth ramp.
func _add_steps() -> void:
	const LOW := HullB17.RAMP_BACK
	const HIGH := HullB17.RAMP_FRONT
	var deep := (LOW - HIGH) / 3.0
	for i in 3:
		var at := Vector3(0, lerpf(FLOOR, DECK, (i + 1.0) / 4.0) - 0.014, LOW - deep * (i + 0.5))
		_kit.box("ply", at, Vector3(0.74, 0.028, deep + 0.02))
		_kit.box("rubber", at + Vector3(0, 0.0155, 0), Vector3(0.52, 0.004, deep - 0.04))
		_kit.box("metal", at + Vector3(0, 0.002, deep * 0.5 + 0.012), Vector3(0.74, 0.036, 0.006))
		_kit.box("drab", at - Vector3(0, 0.10, -deep * 0.5 + 0.02), Vector3(0.72, 0.18, 0.008))
	for side: float in [-1.0, 1.0]:
		_kit.bar("drab", Vector3(0.378 * side, FLOOR + 0.04, LOW - 0.02), Vector3(0.378 * side, DECK - 0.06, HIGH + 0.02), 0.110, 0.014, Vector3(side, 0, 0))
	# The front of the floor above, down to the cabin floor.
	for i in 8:
		var y := lerpf(FLOOR, DECK - 0.03, (i + 0.5) / 8.0)
		var tall := (DECK - 0.03 - FLOOR) / 8.0
		_kit.box("drab_wall", Vector3(0, y, HIGH - 0.010), Vector3(_hull._half_width(y, HIGH) * 2.0 - 0.02, tall + 0.002, 0.014))
	_kit.box("metal", Vector3(0, DECK - 0.012, HIGH + 0.002), Vector3(_hull._half_width(DECK, HIGH) * 2.0 - 0.04, 0.050, 0.012))


## The top gunner's floor of plain boards, and the pilots' deck around the opening.
func _add_deck() -> void:
	const HIGH := HullB17.RAMP_FRONT
	for i in 2:
		var a := lerpf(HIGH, BACK, i / 2.0)
		var b := lerpf(HIGH, BACK, (i + 1) / 2.0)
		var half: float = _hull._half_width(DECK, a) - 0.02
		for x: Array in [[-half, -0.42], [-0.42, 0.42], [0.42, half]]:
			_kit.box("ply", Vector3((x[0] + x[1]) * 0.5, DECK - 0.012, (a + b) * 0.5), Vector3(x[1] - x[0] - 0.003, 0.024, a - b - 0.003))
			for z: float in [a - 0.03, b + 0.03]:
				for k in 5:
					_rivet(_kit, "steel", Vector3(lerpf(x[0] + 0.04, x[1] - 0.04, k / 4.0), DECK, z), Vector3.UP, 0.007)
	for side: float in [-1.0, 1.0]:
		_kit.box("dull", Vector3((HALF + 1.12) * 0.5 * side, DECK - 0.022, (BACK + WALL) * 0.5), Vector3(1.12 - HALF, 0.036, BACK - WALL - 0.02))
		# Rubber behind the seats, where the pilots step across.
		_kit.box("rubber", Vector3(0.60 * side, DECK - 0.002, (BACK - 8.17) * 0.5), Vector3(0.76, 0.006, 8.17 + BACK - 0.01))
		# A panel behind each seat, on a frame of its own.
		_kit.box("drab", Vector3(0.455 * side, DECK + 0.235, -8.215), Vector3(0.470, 0.460, 0.010))
		for x: float in [0.225, 0.685]:
			_kit.box("edge_metal", Vector3(x * side, DECK + 0.240, -8.212), Vector3(0.020, 0.480, 0.024))
			for i in 6:
				_rivet(_kit, "rivets_drab", Vector3(x * side, DECK + 0.05 + i * 0.076, -8.199), Vector3.BACK, 0.0050)
		_kit.box("edge_metal", Vector3(0.455 * side, DECK + 0.470, -8.212), Vector3(0.480, 0.018, 0.024))
		_kit.bar("steel", Vector3(0.225 * side, DECK + 0.46, -8.22), Vector3(0.225 * side, DECK + 0.03, BACK - 0.10), 0.022, 0.012, Vector3(side, 0, 0))
	_kit.box("dull", Vector3(0, DECK - 0.022, (FRONT + WALL) * 0.5), Vector3(HALF * 2.0, 0.036, FRONT - WALL - 0.02))


## The riveted beams on both sides of the opening, and the plank below.
func _add_well() -> void:
	for side: float in [-1.0, 1.0]:
		var x := (HALF + 0.008) * side
		# They end at the front of the opening, so nothing is in the way of the doorway.
		_kit.box("drab", Vector3(x, DECK - 0.115, (BACK + FRONT) * 0.5), Vector3(0.012, 0.220, BACK - FRONT))
		for y: float in [0.004, -0.222]:
			_kit.box("drab", Vector3(x + 0.020 * side, DECK + y, (BACK + FRONT) * 0.5), Vector3(0.050, 0.010, BACK - FRONT))
		_kit.box("edge_metal", Vector3((HALF + 0.022) * side, DECK + 0.007, (BACK + FRONT) * 0.5), Vector3(0.040, 0.006, BACK - FRONT))
		var z := BACK - 0.05
		while z > FRONT + 0.03:
			for y: float in [-0.035, -0.195]:
				_rivet(_kit, "rivets_drab", Vector3(x - 0.006 * side, DECK + y, z), Vector3(-side, 0, 0), 0.0055)
			z -= 0.045
		for at: float in [-7.95, -8.25, -8.55, -8.85]:
			_kit.box("edge_metal", Vector3(x - 0.012 * side, DECK - 0.115, at), Vector3(0.012, 0.190, 0.030))
	for one: Array in [[BACK + 0.004, 1.0], [FRONT, -1.0]]:
		_kit.box("drab", Vector3(0, DECK - 0.115, one[0]), Vector3(HALF * 2.0, 0.220, 0.014))
		_kit.box("edge_metal", Vector3(0, DECK + 0.005, one[0]), Vector3(HALF * 2.0, 0.008, 0.050))
		for i in 8:
			for y: float in [-0.035, -0.195]:
				_rivet(_kit, "rivets_drab", Vector3(lerpf(-HALF + 0.02, HALF - 0.02, i / 7.0), DECK + y, float(one[0]) - 0.007), Vector3.FORWARD, 0.0055)
	_words("KEEP FEET OFF", Transform3D(Basis.IDENTITY, Vector3(0, DECK - 0.045, FRONT + 0.0145)), 0.034, Color(0.50, 0.05, 0.04))
	# The plank, on brackets, and its last piece up to the nose.
	_kit.box("ply", Vector3(0, WELL - 0.014, (HullB17.WELL_RISE - 7.90) * 0.5), Vector3(0.300, 0.028, -7.90 - HullB17.WELL_RISE))
	_kit.box("ply", Vector3(0.18, WELL - 0.013, HullB17.WELL_RISE + 0.09), Vector3(0.700, 0.030, 0.200))
	var from := Vector3(HullB17.DOORWAY, WELL, HullB17.WELL_RISE)
	var to := Vector3(HullB17.DOORWAY, HullB17.NOSE_FLOOR, WALL + 0.02)
	var steep := Basis(Vector3.RIGHT, atan2(to.y - from.y, from.z - to.z))
	_kit.box("ply", (from + to) * 0.5 - steep.y * 0.014, Vector3(0.420, 0.028, from.distance_to(to)), steep)
	for i in 3:
		_kit.box("drab", from.lerp(to, 0.25 + i * 0.27) + steep.y * 0.006, Vector3(0.400, 0.012, 0.022), steep)
	_add_instrument_backs()
	for z: float in RIBS.slice(1, 6):
		var low: float = _hull.skin(z, PI - 0.13, 0.03).y
		_kit.box("drab", Vector3(0, WELL - 0.040, z), Vector3(0.420, 0.030, 0.030))
		for side: float in [-1.0, 1.0]:
			_kit.box("drab", Vector3(0.150 * side, (WELL - 0.04 + low) * 0.5, z), Vector3(0.024, WELL - 0.04 - low, 0.026))


## What the pilots' instruments look like from the nose, over the doorway.
func _add_instrument_backs() -> void:
	const BEHIND := -9.60
	_kit.box("panel", Vector3(0.33, 0.33, BEHIND), Vector3(0.68, 0.56, 0.012))
	for row in 3:
		for i in 5:
			var at := Vector3(0.09 + i * 0.12 + 0.02 * (row % 2), 0.18 + row * 0.15, BEHIND)
			var wide := 0.036 + 0.008 * ((i * 2 + row) % 3)
			var deep := 0.050 + 0.018 * ((i + row) % 3)
			_kit.tube("black", at, at - Vector3(0, 0, deep), wide, wide * 0.94, 24)
			_kit.tube("steel", at - Vector3(0, 0, deep), at - Vector3(0, 0, deep + 0.012), 0.010, 0.008, 12)
			var tip := at - Vector3(0, 0, deep + 0.010)
			_hose_run("loom" if (i + row) % 2 else "rubber", [tip, tip + Vector3(0.01, -0.03, -0.012), tip + Vector3(0.02 - i * 0.008, -0.10, 0.004), Vector3(0.20 + i * 0.05, 0.07, BEHIND - 0.03)], 0.0055, 16)


## Frames and stringers below the deck, and the crew's hatch on the left.
func _add_belly() -> void:
	for z in RIBS:
		var rib := PackedVector3Array()
		for i in 41:
			rib.append(_hull.skin(z, lerpf(1.75, TAU - 1.75, i / 40.0), 0.018))
		_kit.hose("drab", rib, 0.017, 6)
	for a: float in [1.95, 2.25, 2.55, 2.85, PI]:
		for side: float in ([1.0] if a == PI else [-1.0, 1.0]):
			var run := PackedVector3Array()
			for i in 13:
				run.append(_hull.skin(lerpf(RIBS[0], WALL + 0.02, i / 12.0), a * side, 0.010))
			_kit.hose("drab", run, 0.008, 5)
	# The hatch: a pressed plate with four round dishes in a riveted frame.
	const FROM := -8.96
	const TO := -9.56
	var turns := Vector2(PI + 0.36, PI + 0.98)
	var frame := PackedVector3Array()
	for k in 4:
		for i in 9:
			var t := i / 9.0
			var z := [lerpf(FROM, TO, t), TO, lerpf(TO, FROM, t), FROM][k] as float
			var a := [turns.x, lerpf(turns.x, turns.y, t), turns.y, lerpf(turns.y, turns.x, t)][k] as float
			frame.append(_hull.skin(z, a, 0.034))
	_kit.hose("edge_metal", frame, 0.011, 8, true)
	for i in 2:
		for k in 2:
			var a := lerpf(turns.x, turns.y, 0.26 + k * 0.48)
			var z := lerpf(FROM, TO, 0.26 + i * 0.48)
			var at: Vector3 = _hull.skin(z, a, 0.028)
			var up := Vector3(0, _hull.middle(z), z) - at
			var place := Transform3D(MeshKit.aim(up.normalized()), at)
			_lathe(_kit, "olive", [Vector2(0.0, 0.004), Vector2(0.060, 0.005), Vector2(0.098, 0.010), Vector2(0.112, 0.026), Vector2(0.122, 0.030), Vector2(0.136, 0.028), Vector2(0.140, 0.020)], place, 36)
	var grip: Vector3 = _hull.skin((FROM + TO) * 0.5, turns.x + 0.02, 0.06)
	_kit.pill("red", grip - Vector3(0, 0, 0.10), grip + Vector3(0, 0, 0.10), 0.009)


## What is stowed down there.
func _add_gear() -> void:
	# Two oxygen bottles below the turret, with their round ends to the front.
	for i in 2:
		var x := -0.165 + i * 0.330
		_bottle(Vector3(x, WELL + 0.100, -7.90), Vector3.BACK, 0.46, 0.150, false)
		_words(["16", "17"][i], Transform3D(Basis(Vector3.UP, PI), Vector3(x, WELL + 0.115, -7.902)), 0.060, Color(0.06, 0.06, 0.05))
	_kit.bar("strap", Vector3(-0.34, WELL + 0.02, -7.72), Vector3(0.34, WELL + 0.02, -7.72), 0.040, 0.012, Vector3.UP)
	# An air bottle and the turbine that worked the instruments, on the right.
	_bottle(Vector3(0.700, -0.52, -9.10), Vector3(-0.10, 1.0, 0.0).normalized(), 0.46, 0.075, false, "olive")
	_bottle(Vector3(0.720, -0.52, -8.93), Vector3(-0.10, 1.0, 0.0).normalized(), 0.46, 0.075, false, "black")
	var pump := Transform3D(Basis.IDENTITY, Vector3(0.420, -0.93, -8.62))
	_lathe(_kit, "gray", [Vector2(0.0, 0.0), Vector2(0.150, 0.0), Vector2(0.155, 0.012), Vector2(0.155, 0.10), Vector2(0.125, 0.14), Vector2(0.120, 0.24), Vector2(0.095, 0.29), Vector2(0.060, 0.30), Vector2(0.0, 0.302)], pump, 36)
	for i in 10:
		var a := i * TAU / 10.0
		_rivet(_kit, "steel", pump * Vector3(cos(a) * 0.140, 0.106, sin(a) * 0.140), Vector3.UP, 0.009)
	_case("gray", Transform3D(Basis.IDENTITY, Vector3(0.430, -0.95, -8.42)), Vector3(0.20, 0.18, 0.16), 0.012)
	# White looms of wire under the beams, and pipes along the skin.
	for side: float in [-1.0, 1.0]:
		for k in 3:
			var line: Array[Vector3] = []
			for i in 8:
				var t := i / 7.0
				# Out to the skin before the doorway.
				var out := smoothstep(0.50, 0.85, t) * 0.62
				line.append(Vector3((HALF + 0.05 + k * 0.014 + out) * side, DECK - 0.245 - 0.012 * (k % 2) - 0.022 * sin(t * PI * 3.0) + out * 0.12, lerpf(-7.70, -9.70, t)))
			_hose_run("loom", line, 0.008, 40)
		for k in 2:
			var pipe: Array[Vector3] = []
			for i in 6:
				pipe.append(_hull.skin(lerpf(-7.0, -9.72, i / 5.0), (2.05 + k * 0.06) * side, 0.050))
			_hose_run("bright", pipe, 0.0075, 24)
	for i in 3:
		var at := Vector3(-0.62 + i * 0.03, -0.40 + i * 0.16, -7.95 - i * 0.02)
		_kit.box("panel", at, Vector3(0.10, 0.12, 0.16))
	# A lamp under the deck.
	_kit.tube("steel", Vector3(-0.30, DECK - 0.06, -9.20), Vector3(-0.30, DECK - 0.09, -9.20), 0.036, 0.040, 20)
	_kit.ball("lens", Vector3(-0.30, DECK - 0.092, -9.20), Vector3(0.060, 0.030, 0.060))
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(-0.22, DECK - 0.16, -9.15)
	lamp.light_color = Color(1.0, 0.86, 0.68)
	lamp.light_energy = 0.55
	lamp.omni_range = 2.0
	lamp.omni_attenuation = 1.3
	lamp.light_cull_mask = 1 | Hull.SHADED_LAYER
	_hull.add_child(lamp)


## The gunner's round plate and the two struts it hangs from the ring by. feet: how
## high it is. ring: the middle of the ring, in the same place as the plate.
static func plate(kit: MeshKit, feet: float, ring: Vector3) -> void:
	var at := Vector3(ring.x, feet, ring.z)
	kit.tube("steel", at - Vector3(0, 0.030, 0), at - Vector3(0, 0.004, 0), 0.372, -1.0, 56)
	kit.tube("drab", at - Vector3(0, 0.004, 0), at, 0.360, 0.358, 56)
	kit.tube("steel", at, at + Vector3(0, 0.012, 0), 0.070, 0.060, 28)
	kit.tube("bright", at + Vector3(0, 0.012, 0), at + Vector3(0, 0.040, 0), 0.036, 0.022, 24)
	for i in 4:
		var way := Vector3(sin(i * TAU / 4.0 + TAU / 8.0), 0, cos(i * TAU / 4.0 + TAU / 8.0))
		kit.bar("steel", at + way * 0.04 - Vector3(0, 0.060, 0), at + way * 0.33 - Vector3(0, 0.036, 0), 0.030, 0.040, Vector3.UP)
	kit.tube("steel", at - Vector3(0, 0.095, 0), at - Vector3(0, 0.030, 0), 0.050, 0.070, 24)
	for side: float in [-1.0, 1.0]:
		var foot := at + Vector3(0.335 * side, 0, 0.02)
		var top := ring + Vector3(0.500 * side, -0.05, 0.02)
		kit.tube("steel", foot, foot.lerp(top, 0.62), 0.024, -1.0, 20)
		kit.tube("bright", foot.lerp(top, 0.60), top, 0.017, -1.0, 18)
		kit.tube("steel", foot.lerp(top, 0.585), foot.lerp(top, 0.625), 0.029, -1.0, 20)
		kit.box("steel", foot + Vector3(0, 0.012, 0), Vector3(0.090, 0.024, 0.090))


## Cuts a rectangle out of a flat floor. Everything between low and high goes.
static func cut(part: MeshInstance3D, low: Vector3, high: Vector3) -> void:
	var whole := part.mesh
	var out := ArrayMesh.new()
	for s in whole.get_surface_count():
		var arrays := whole.surface_get_arrays(s)
		if arrays.is_empty():
			return                 # no screen, so no shapes either
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var flat: Variant = arrays[Mesh.ARRAY_TEX_UV]
		var uvs: PackedVector2Array = flat if flat != null else PackedVector2Array()
		if uvs.size() != points.size():
			uvs.resize(points.size())
		var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(points.size()))
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for t in range(0, index.size(), 3):
			var piece: Array = []
			for k in 3:
				piece.append([points[index[t + k]], normals[index[t + k]], uvs[index[t + k]]])
			var pieces: Array = []
			var top := maxf(piece[0][0].y, maxf(piece[1][0].y, piece[2][0].y))
			if top > high.y:
				pieces.append(piece)
			else:
				for side: Array in [[0, low.x, -1.0], [0, high.x, 1.0], [2, low.z, -1.0], [2, high.z, 1.0]]:
					pieces.append(_beyond(piece, side[0], side[1], side[2]))
					piece = _beyond(piece, side[0], side[1], -float(side[2]))
			for one: Array in pieces:
				for k in range(1, one.size() - 1):
					for v: Array in [one[0], one[k], one[k + 1]]:
						st.set_normal(v[1])
						st.set_uv(v[2])
						st.add_vertex(v[0])
		st.index()
		st.generate_tangents()
		out = st.commit(out)
		out.surface_set_material(s, whole.surface_get_material(s))
	part.mesh = out


## The part of a flat shape on one side of a plane.
static func _beyond(shape: Array, axis: int, at: float, way: float) -> Array:
	var out: Array = []
	for i in shape.size():
		var a: Array = shape[i]
		var b: Array = shape[(i + 1) % shape.size()]
		var da: float = (a[0][axis] - at) * way
		var db: float = (b[0][axis] - at) * way
		if da >= 0.0:
			out.append(a)
		if (da > 0.0 and db < 0.0) or (da < 0.0 and db > 0.0):
			var t := da / (da - db)
			out.append([(a[0] as Vector3).lerp(b[0], t), (a[1] as Vector3).lerp(b[1], t), (a[2] as Vector2).lerp(b[2], t)])
	return out if out.size() >= 3 else []
