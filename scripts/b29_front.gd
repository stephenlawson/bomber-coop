class_name B29Front
extends B29Shapes
## The B-29's front cabin behind the pilots, after a walk through a preserved one:
## armor behind both pilots, the flight engineer's wall of dials with its quadrant, the
## navigator's table with instruments and radios over it, and the radio operator's
## desk beside the pressure wall. Everything is for show, except the dials that work.

const WALL := HullB29.FRONT_WALL
const PANEL := Vector3(0.77, 0.0, -11.075)          # the face of the engineer's panel
const TABLE := 0.030                                 # how high the navigator's table is
const DESK := 0.020                                  # and the radio operator's


func build() -> void:
	_use_paints()
	_add_armor()
	_add_engineer()
	_add_navigator()
	_add_radio()
	_add_left_wall()
	_finish("front_cabin", 12.0)


## Plates that keep splinters from the pilots' backs, with the cushions they lean on.
func _add_armor() -> void:
	for side: float in [-1.0, 1.0]:
		var x := 0.72 * side
		var z := -12.215
		var line := _outline([x - 0.27, x + 0.27, -0.50, 0.58, 0.10])
		var rows: Array[PackedVector3Array] = []
		for step: Array in [[0.99, -0.005], [0.012, -0.005], [0.0, -0.002], [0.0, 0.002], [0.012, 0.005], [0.99, 0.005]]:
			var row := PackedVector3Array()
			for p: Vector2 in line[0]:
				var q := p.lerp(Vector2(x, 0.04), float(step[0]))
				row.append(Vector3(q.x, q.y, z + float(step[1])))
			rows.append(row)
		_folded(_kit, "armor", rows, Vector3.FORWARD, 0, true)
		for y: float in [-0.38, 0.05, 0.44]:                  # straps, bolts and the posts that carry it
			_kit.box("leaf", Vector3(x, y, z + 0.010), Vector3(0.50, 0.040, 0.010))
			for off: float in [-0.21, -0.07, 0.07, 0.21]:
				_screw("zinc", Vector3(x + off, y, z + 0.015), Vector3.BACK, 0.0095)
		for off: float in [-0.20, 0.20]:
			_kit.tube("leaf", Vector3(x + off, FLOOR, z + 0.030), Vector3(x + off, 0.48, z + 0.030), 0.014, -1.0, 12)
			_kit.tube("leaf", Vector3(x + off, FLOOR, z + 0.030), Vector3(x + off, FLOOR + 0.008, z + 0.030), 0.040, -1.0, 18)
			_kit.tube("leaf", Vector3(x + off, -0.05, z + 0.030), Vector3(x + off, FLOOR, z + 0.26), 0.010, -1.0, 10)
		var upright := Basis(Vector3.RIGHT, -PI * 0.5 + 0.06)
		_pad("khaki", Transform3D(upright, Vector3(x, 0.085, z - 0.055)), Vector3(0.215, 0.044, 0.280), 4.5)
		_pad("khaki", Transform3D(upright, Vector3(x, 0.480, z - 0.055)), Vector3(0.135, 0.040, 0.072), 3.4)
		for off: float in [-0.10, 0.10]:                      # the shoulder belts hang over it
			var strap := _curve([Vector3(x + off, 0.10, z - 0.112), Vector3(x + off, 0.34, z - 0.104), Vector3(x + off * 1.1, 0.572, z - 0.040), Vector3(x + off * 1.1, 0.592, z + 0.004), Vector3(x + off * 1.1, 0.50, z + 0.020), Vector3(x + off * 1.1, 0.20, z + 0.022)], 28)
			for i in strap.size() - 1:
				var along := (strap[i + 1] - strap[i]).normalized()
				_kit.bar("strap", strap[i] - along * 0.002, strap[i + 1] + along * 0.002, 0.042, 0.004, along.cross(Vector3.RIGHT))


# --- the flight engineer ----------------------------------------------------------------------

func _add_engineer() -> void:
	_crew_chair(Vector3(0.80, FLOOR, -11.72), PI, 0.52, false)
	var place := Transform3D(Basis(Vector3.UP, PI), PANEL)
	# Four plates one above the other, as far as the wall lets them.
	_panel(place * Transform3D(Basis.IDENTITY, Vector3(0.115, 0.800, 0)), Vector2(0.45, 0.150), [[0.036, "DDDDD"], [-0.036, "DDDDD"]], "panel", {"0,0": "altitude", "0,1": "speed", "0,2": "climb", "1,0": "throttle", "1,1": "throttle", "1,2": "throttle", "1,3": "throttle"})
	_panel(place * Transform3D(Basis.IDENTITY, Vector3(0, 0.450, 0)), Vector2(0.70, 0.370), [[0.137, "DDDDDDDD"], [0.046, "DDDDDDDD"], [-0.046, "DDDDDDDD"], [-0.137, "DDDDDDDD"]])
	_panel(place * Transform3D(Basis.IDENTITY, Vector3(0, 0.185, 0)), Vector2(0.70, 0.150), [[0.046, "rrrrssssllllssss"], [0.0, "kkllssssssssllkk"], [-0.046, "ssssrrssssssrrss"]])
	_panel(place * Transform3D(Basis.IDENTITY, Vector3(0, 0.050, 0)), Vector2(0.70, 0.110), [[0.026, "dsssdsssdsssdsss"], [-0.026, "ssssssssssssssss"]])
	# Painted outlines round what belongs together.
	for box: Array in [[-0.171, 0.541, 0.328, 0.172, "yellow"], [0.171, 0.541, 0.328, 0.172, "yellow"], [-0.171, 0.360, 0.328, 0.166, "tag"], [0.171, 0.360, 0.328, 0.166, "white"]]:
		var w: float = box[2]
		var h: float = box[3]
		for s: float in [-1.0, 1.0]:
			_kit.box(box[4], place * Vector3(box[0], box[1] + s * h * 0.5, 0.0006), Vector3(w, 0.0028, 0.001), place.basis)
			_kit.box(box[4], place * Vector3(box[0] + s * w * 0.5, box[1], 0.0006), Vector3(0.0028, h, 0.001), place.basis)
	for name_: Array in [[-0.171, 0.6315, "CYLINDER HEAD"], [0.171, 0.6315, "MANIFOLD PRESSURE"], [0.0, 0.2525, "FUEL BOOST        COWL FLAPS        INTERCOOLERS"]]:
		_words(name_[2], place * Transform3D(Basis.IDENTITY, Vector3(name_[0], name_[1], 0.0012)), 0.0085, Color(0.72, 0.71, 0.64))
	_add_quadrant(place)
	# The frame that holds it, seen from behind with everything that is wired to it.
	for x: float in [-0.365, 0.365]:
		_kit.bar("leaf", place * Vector3(x, FLOOR, -0.020), place * Vector3(x, 0.64 if x < 0.0 else 0.87, -0.020), 0.034, 0.034, place.basis.z)
		_kit.bar("leaf", place * Vector3(x, 0.60, -0.030), place * Vector3(x, FLOOR, -0.30), 0.026, 0.016, place.basis.x)
		_kit.tube("leaf", place * Vector3(x, FLOOR, -0.30), place * Vector3(x, FLOOR + 0.008, -0.30), 0.038, -1.0, 18)
	for y: float in [-0.01, 0.265, 0.640]:
		_kit.bar("leaf", place * Vector3(-0.36, y, -0.030), place * Vector3(0.36, y, -0.030), 0.022, 0.018, place.basis.z)
	for row in 4:
		for col in 8:
			var at := place * Vector3(-0.296 + col * 0.0845, 0.587 - row * 0.0913, -0.020)
			var deep := 0.085 + 0.030 * fposmod(sin(row * 5.1 + col * 9.7) * 91.0, 1.0)
			_kit.tube("black", at, at - place.basis.z * deep, 0.036, -1.0, 20)
			_kit.tube("zinc", at - place.basis.z * deep, at - place.basis.z * (deep + 0.014), 0.009, -1.0, 10)
			if (row + col) % 2 == 0:
				var out := at - place.basis.z * (deep + 0.012)
				_kit.hose("wire", _curve([out, out - place.basis.z * 0.045 - Vector3(0, 0.02, 0), out - place.basis.z * 0.02 - Vector3(0, 0.12 + row * 0.02, 0), place * Vector3(-0.296 + col * 0.06, 0.16, -0.055)], 14), 0.0040, 5)
	for col in 5:
		var at := place * Vector3(-0.055 + col * 0.085, 0.800, -0.020)
		_kit.tube("black", at, at - place.basis.z * 0.10, 0.036, -1.0, 20)
	_loom([place * Vector3(-0.36, 0.17, -0.060), place * Vector3(-0.1, 0.145, -0.075), place * Vector3(0.2, 0.155, -0.070), place * Vector3(0.34, 0.10, -0.060), place * Vector3(0.350, -0.25, -0.055), place * Vector3(0.345, FLOOR + 0.01, -0.055)], 9, 0.0058)
	_black_box(place * Transform3D(Basis(Vector3.UP, PI), Vector3(-0.10, 0.075, -0.115)), Vector3(0.50, 0.125, 0.150), "VOLTAGE\nREGULATORS")
	_case("leaf", place * Transform3D(Basis.IDENTITY, Vector3(0.0, -0.36, -0.10)), Vector3(0.66, 0.56, 0.16), 0.010)       # the cabinet under it
	for x: float in [-0.18, 0.18]:
		_kit.box("dull", place * Vector3(x, -0.36, -0.182), Vector3(0.30, 0.46, 0.003), place.basis)
		_handle(place * Transform3D(Basis(Vector3.UP, PI), Vector3(x, -0.36, -0.183)), Vector3(0.11, 0, 0), 0.10)
	# Fuses and a chart on the wall beside the seat.
	var fuses := _hung(1.0, 0.02, -11.72, 0.040)
	_case("leaf", fuses, Vector3(0.300, 0.200, 0.070), 0.008)
	_plate(fuses, Vector3(0, 0.055, 0.0360), 0.20, 0.040, "FUEL TRANSFER\nCIRCUIT BREAKERS")
	for i in 8:
		_kit.tube("black", fuses * Vector3(-0.112 + i * 0.032, -0.030, 0.035), fuses * Vector3(-0.112 + i * 0.032, -0.030, 0.046), 0.0085, -1.0, 12)


## The sloping desk with the four throttles, and four more levers for the mixture.
func _add_quadrant(place: Transform3D) -> void:
	var slope := place * Transform3D(Basis(Vector3.RIGHT, 0.34), Vector3(0, -0.075, 0.150))
	_case("panel", slope * Transform3D(Basis(Vector3.RIGHT, 0.0), Vector3(0, -0.022, 0)), Vector3(0.68, 0.044, 0.300), 0.012)
	for x: float in [-0.29, 0.29]:
		_kit.bar("leaf", place * Vector3(x, -0.13, 0.20), place * Vector3(x, FLOOR, 0.02), 0.050, 0.020, place.basis.x)
	for group in 2:
		for i in 4:
			var at := Vector3(-0.245 + group * 0.270 + i * 0.052, 0.002, 0.02)
			_kit.box("hole", slope * at, Vector3(0.0085, 0.001, 0.190), slope.basis)
			var push := (0.035 if group == 0 else -0.045) + 0.004 * sin(i * 2.3)
			var foot := slope * (at + Vector3(0, -0.01, push * 0.4))
			var top := slope * (at + Vector3(0, 0.105, push))
			_kit.bar("zinc", foot, top, 0.012, 0.005, place.basis.x)
			_kit.pill("white" if group == 0 else "tag", top - place.basis.x * 0.010, top + place.basis.x * 0.010, 0.0125)
		_words("THROTTLES" if group == 0 else "MIXTURE", slope * Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(-0.167 + group * 0.270, 0.0012, 0.130)), 0.011, Color(0.72, 0.71, 0.64))
	for i in 5:
		var knob := slope * Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0.300, 0.001, -0.10 + i * 0.050))
		_knob(knob, Vector3.ZERO, 0.0115, i * 1.1)


# --- the navigator -----------------------------------------------------------------------------

func _add_navigator() -> void:
	_crew_chair(Vector3(-0.78, FLOOR, -10.75), 0.0, 0.52, false)
	const NEAR := -11.080
	const FAR := -11.760
	const EDGE := -0.485
	# The table follows the wall.
	var top: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
	for i in 21:
		var z := lerpf(FAR, NEAR, i / 20.0)
		var wall := _wall(-1.0, TABLE, z, 0.030).x
		var near := maxf(z - NEAR + 0.07, 0.0)
		var edge := EDGE - (0.07 - sqrt(maxf(0.0049 - near * near, 0.0)))
		for r: Array in [[0, wall, -0.024], [1, wall, 0.0], [2, edge, 0.0], [3, edge, -0.024]]:
			top[r[0]].append(Vector3(r[1], TABLE + float(r[2]), z))
	_folded(_kit, "armor", top, Vector3.UP, 1)
	_folded(_kit, "armor", [top[3], top[0]], Vector3.DOWN, 0)
	var last := 20
	_kit.box("armor", Vector3((top[1][last].x + top[2][last].x) * 0.5, TABLE - 0.012, NEAR), Vector3(absf(top[1][last].x - top[2][last].x), 0.023, 0.003))
	for z: float in [NEAR - 0.09, FAR + 0.08]:
		_kit.tube("leaf", Vector3(EDGE - 0.06, TABLE - 0.02, z), Vector3(EDGE - 0.06, FLOOR, z), 0.015, -1.0, 14)
		_kit.tube("leaf", Vector3(EDGE - 0.06, FLOOR, z), Vector3(EDGE - 0.06, FLOOR + 0.008, z), 0.040, -1.0, 18)
		_kit.tube("leaf", Vector3(EDGE - 0.06, TABLE - 0.22, z), Vector3(_wall(-1.0, TABLE - 0.12, z, 0.02).x, TABLE - 0.12, z), 0.010, -1.0, 10)
	_case("leaf", Transform3D(Basis.IDENTITY, Vector3(-0.74, TABLE - 0.085, -11.42)), Vector3(0.36, 0.11, 0.50), 0.008)      # a drawer for charts
	_handle(Transform3D(Basis.IDENTITY, Vector3(-0.74, TABLE - 0.085, -11.169)), Vector3.ZERO, 0.0001)
	_kit.pill("zinc", Vector3(-0.79, TABLE - 0.085, -11.150), Vector3(-0.69, TABLE - 0.085, -11.150), 0.006)
	_add_chart()
	# The instruments stand at the front of it, with radios on the shelf above.
	var board := Transform3D(Basis.IDENTITY, Vector3(-0.855, 0.245, FAR + 0.045))
	_panel(board, Vector2(0.66, 0.350), [[0.105, "DDDD"], [0.005, "dDdddd"], [-0.075, "ssskksss"], [-0.130, "llssrssl"]], "panel", {"0,0": "altitude", "0,1": "speed", "0,2": "heading", "1,1": "climb"})
	_case("panel", board * Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.095)), Vector3(0.65, 0.340, 0.150), 0.010)
	_case("leaf", Transform3D(Basis.IDENTITY, Vector3(-0.800, 0.434, FAR - 0.01)), Vector3(0.60, 0.012, 0.240), 0.004)
	_black_box(Transform3D(Basis.IDENTITY, Vector3(-0.655, 0.533, FAR - 0.015)), Vector3(0.250, 0.180, 0.210), "RADIO\nCOMPASS")
	_command_set(Transform3D(Basis.IDENTITY, Vector3(-0.890, 0.528, FAR - 0.015)), Vector3(0.185, 0.170, 0.210), 0.40)
	_loom([Vector3(-0.66, 0.47, FAR - 0.12), Vector3(-0.60, 0.50, FAR - 0.17), Vector3(-0.72, 0.72, FAR - 0.17), _hull.skin(FAR - 0.12, deg_to_rad(-45.0), 0.05)], 4, 0.0050)
	_gooseneck(Vector3(-0.560, TABLE, FAR + 0.12), Vector3(-0.68, 0.33, FAR + 0.33), 1.0)


## A map with a course on it, the hinged drafting arm, dividers and a pencil.
func _add_chart() -> void:
	var map := Transform3D(Basis(Vector3.UP, 0.05), Vector3(-0.860, TABLE + 0.0015, -11.360))
	_kit.box("white", map.origin, Vector3(0.52, 0.002, 0.40), map.basis)
	var flat := map * Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 0.0015, 0))
	for i in 9:
		_kit.box("gray", map * Vector3(-0.24 + i * 0.06, 0.0012, 0), Vector3(0.0008, 0.0004, 0.38), map.basis)
	for i in 7:
		_kit.box("gray", map * Vector3(0, 0.0012, -0.18 + i * 0.06), Vector3(0.50, 0.0004, 0.0008), map.basis)
	for shore: Array in [[-0.17, -0.10, 0.075], [0.10, 0.07, 0.10], [-0.06, 0.10, 0.045]]:
		var line := PackedVector3Array()
		for i in 34:
			var a := i * TAU / 34.0
			var r: float = shore[2] * (1.0 + 0.22 * sin(a * 3.0 + shore[0] * 40.0) + 0.12 * sin(a * 7.0))
			line.append(map * Vector3(shore[0] + cos(a) * r, 0.0014, shore[1] + sin(a) * r * 0.7))
		_kit.hose("drab", line, 0.0011, 4, true)
	var course := [Vector3(-0.21, 0.0016, 0.15), Vector3(-0.06, 0.0016, 0.02), Vector3(0.10, 0.0016, -0.04), Vector3(0.20, 0.0016, -0.15)]
	for i in 3:
		_kit.tube("tag", map * course[i], map * course[i + 1], 0.0012, -1.0, 5)
	_words("TARGET", flat * Transform3D(Basis.IDENTITY, Vector3(0.195, 0.168, 0.0004)), 0.010, Color(0.45, 0.07, 0.05))
	# The arm: two links from the corner of the table, and a head with two rulers.
	var root := Vector3(-0.545, TABLE + 0.012, -11.640)
	var elbow := Vector3(-0.625, TABLE + 0.018, -11.400)
	var head := Vector3(-0.860, TABLE + 0.012, -11.330)
	for step: Array in [[root, elbow], [elbow, head]]:
		for off: float in [-0.012, 0.012]:
			_kit.tube("zinc", step[0] + Vector3(off, 0, off * 0.5), step[1] + Vector3(off, 0, off * 0.5), 0.0040, -1.0, 8)
	for joint: Vector3 in [root, elbow]:
		_kit.tube("black", joint - Vector3(0, 0.010, 0), joint + Vector3(0, 0.012, 0), 0.022, -1.0, 24)
	_lathe(_kit, "black", [Vector2(0.0, -0.010), Vector2(0.044, -0.010), Vector2(0.044, 0.0), Vector2(0.030, 0.006), Vector2(0.028, 0.018), Vector2(0.016, 0.024), Vector2(0.0, 0.024)], Transform3D(Basis.IDENTITY, head), 32)
	for a: float in [0.35, 0.35 + PI * 0.5]:
		var way := Vector3(cos(a), 0, sin(a))
		_kit.bar("wire", head + way * 0.040 - Vector3(0, 0.007, 0), head + way * 0.235 - Vector3(0, 0.007, 0), 0.032, 0.0025, Vector3.UP)
	var hinge := map * Vector3(0.12, 0.010, 0.125)
	for tip: Vector3 in [Vector3(0.05, 0.004, 0.170), Vector3(0.03, 0.004, 0.110)]:
		_kit.tube("brass", hinge, map * tip, 0.0034, 0.0010, 8)
	_kit.ball("brass", hinge, Vector3.ONE * 0.014)
	_kit.tube("yellow", map * Vector3(-0.17, 0.006, 0.165), map * Vector3(-0.04, 0.006, 0.145), 0.0036, -1.0, 6)


## A small lamp on a bent arm.
func _gooseneck(foot: Vector3, head: Vector3, strength: float) -> void:
	_kit.tube("black", foot, foot + Vector3(0, 0.012, 0), 0.030, 0.026, 24)
	_kit.hose("black", _curve([foot, foot + Vector3(0, (head.y - foot.y) * 0.7, 0), foot.lerp(head, 0.45) + Vector3(0, (head.y - foot.y) * 0.62, 0), head + Vector3(0, 0.030, 0)], 26), 0.0056, 10)
	_lathe(_kit, "black", [Vector2(0.0, 0.034), Vector2(0.014, 0.032), Vector2(0.018, 0.010), Vector2(0.046, -0.030), Vector2(0.044, -0.030), Vector2(0.016, 0.004), Vector2(0.0, 0.004)], Transform3D(Basis.IDENTITY, head), 28)
	_kit.ball("lens", head - Vector3(0, 0.010, 0), Vector3.ONE * 0.026)
	var light := SpotLight3D.new()
	light.position = head - Vector3(0, 0.02, 0)
	light.basis = Basis(Vector3.RIGHT, -PI * 0.5)
	light.light_color = Color(1.0, 0.84, 0.62)
	light.light_energy = strength
	light.spot_range = 0.9
	light.spot_angle = 58.0
	light.light_cull_mask = 1 | Hull.SHADED_LAYER
	_hull.add_child(light)


# --- the radio operator ------------------------------------------------------------------------

func _add_radio() -> void:
	_crew_chair(Vector3(0.92, FLOOR, -10.05), PI, 0.52, false)
	var back := Basis(Vector3.UP, PI)
	const NEAR := -9.620
	const EDGE := 0.655
	var wall := _wall(1.0, DESK, -9.3, 0.030).x
	_shelf_top("armor", Vector3((EDGE + wall) * 0.5, DESK, (NEAR + WALL) * 0.5 - 0.006), Vector2(wall - EDGE, WALL - NEAR - 0.014))
	for x: float in [EDGE + 0.05, wall - 0.12]:
		_kit.tube("leaf", Vector3(x, DESK - 0.02, NEAR + 0.07), Vector3(x, FLOOR, NEAR + 0.07), 0.015, -1.0, 14)
		_kit.tube("leaf", Vector3(x, FLOOR, NEAR + 0.07), Vector3(x, FLOOR + 0.008, NEAR + 0.07), 0.040, -1.0, 18)
	# The receiver on the desk, the tuning units on the shelf over it and the transmitter below.
	_receiver(Transform3D(back, Vector3(0.930, DESK + 0.140, -9.160)), Vector3(0.460, 0.270, 0.250))
	for x: float in [0.75, 1.11]:
		_kit.box("rubber", Vector3(x, DESK + 0.003, -9.16), Vector3(0.05, 0.010, 0.20))
	_case("leaf", Transform3D(Basis.IDENTITY, Vector3(0.905, 0.345, -9.155)), Vector3(0.560, 0.012, 0.270), 0.004)
	for x: float in [0.64, 1.16]:
		_kit.bar("leaf", Vector3(x, 0.340, -9.275), Vector3(x, 0.200, -9.030), 0.022, 0.006, Vector3.LEFT)
	for i in 2:
		var unit := Transform3D(back, Vector3(0.860, 0.436 + i * 0.172, -9.160))
		_tuning_unit(unit, Vector3(0.420, 0.160, 0.230), i)
	_transmitter(Transform3D(back, Vector3(0.945, FLOOR + 0.325, -9.190)), Vector3(0.560, 0.600, 0.260))
	_command_set(Transform3D(back, Vector3(1.225, DESK + 0.090, -9.185)), Vector3(0.115, 0.165, 0.200), 0.55)
	_gooseneck(Vector3(0.700, DESK, -9.330), Vector3(0.80, 0.30, -9.44), 1.1)
	_add_key(Transform3D(back * Basis(Vector3.UP, -0.12), Vector3(0.790, DESK + 0.007, -9.470)))
	var log_ := Transform3D(back * Basis(Vector3.UP, 0.08), Vector3(1.020, DESK + 0.005, -9.465))
	_kit.box("ply", log_.origin, Vector3(0.230, 0.007, 0.260), log_.basis)
	_kit.box("white", log_ * Vector3(0, 0.0048, 0.006), Vector3(0.204, 0.0024, 0.230), log_.basis)
	var page := log_ * Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 0.0064, 0.0))
	_words("RADIO LOG", page * Transform3D(Basis.IDENTITY, Vector3(0, 0.088, 0)), 0.012, Color(0.10, 0.10, 0.12))
	_words("1910  WX  R\n1932  MSG 2  QSL\n2004  BRG 162", page * Transform3D(Basis.IDENTITY, Vector3(-0.02, 0.040, 0.0004)), 0.0125, Color(0.14, 0.16, 0.30))
	for i in 8:
		_kit.box("dull", log_ * Vector3(0, 0.0062, -0.060 + i * 0.019), Vector3(0.180, 0.0005, 0.0010), log_.basis)
	# The headset hangs on the edge of the shelf, and wires join it all.
	var band := PackedVector3Array()
	var hook := Vector3(0.640, 0.300, -9.285)
	for i in 25:
		var a := lerpf(-2.0, 2.0, i / 24.0)
		band.append(hook + Vector3(0.006 * cos(a), cos(a) * 0.080 - 0.055, sin(a) * 0.074))
	_kit.hose("steel", band, 0.0040, 8)
	for i: int in [0, 24]:
		_kit.tube("black", band[i] - Vector3(0, 0, 0.012), band[i] + Vector3(0, 0, 0.012), 0.031, -1.0, 24)
	_hose_run("rubber", [band[24], band[24] + Vector3(0.01, -0.12, 0.05), Vector3(0.68, 0.06, -9.20), Vector3(0.72, 0.06, -9.03)], 0.0036)
	for i in 3:
		_hose_run("wire", [Vector3(0.74 + i * 0.12, 0.50, -9.035), Vector3(0.70 + i * 0.13, 0.33, -9.025), Vector3(0.78 + i * 0.12, 0.20, -9.030)], 0.0050, 14)
	_loom([Vector3(1.13, 0.08, -9.05), Vector3(1.20, 0.30, -9.06), _wall(1.0, 0.50, -9.08, 0.03), _hull.skin(-9.10, deg_to_rad(47.0), 0.04)], 6)


## The morse key on its board.
func _add_key(at: Transform3D) -> void:
	_case("black", at, Vector3(0.090, 0.014, 0.165), 0.004)
	for x: float in [-0.022, 0.022]:
		_kit.box("bright", at * Vector3(x, 0.018, -0.005), Vector3(0.007, 0.024, 0.016), at.basis)
	_kit.bar("bright", at * Vector3(0, 0.026, -0.060), at * Vector3(0, 0.030, 0.058), 0.012, 0.0055, Vector3.UP)
	_kit.tube("black", at * Vector3(0, 0.031, 0.054), at * Vector3(0, 0.041, 0.054), 0.008, 0.017, 20)
	_kit.tube("black", at * Vector3(0, 0.041, 0.054), at * Vector3(0, 0.047, 0.054), 0.018, 0.016, 24)


# --- the left wall behind the navigator --------------------------------------------------------

func _add_left_wall() -> void:
	# A shelf with the relay box and two receivers, and air for the crew below it.
	var at := _wall(-1.0, 0.255, -9.62, 0.02)
	var deep := 0.300
	_case("leaf", Transform3D(Basis.IDENTITY, Vector3(at.x + deep * 0.5, 0.255, -9.66)), Vector3(deep, 0.012, 0.760), 0.004)
	for z: float in [-9.99, -9.66, -9.33]:
		_kit.bar("leaf", Vector3(at.x + deep - 0.02, 0.245, z), Vector3(_wall(-1.0, 0.03, z, 0.02).x, 0.03, z), 0.022, 0.006, Vector3.BACK)
	var out := Basis(Vector3.UP, PI * 0.5)
	var relay := Transform3D(out, Vector3(at.x + deep * 0.52, 0.352, -9.86))
	_case("leaf", relay, Vector3(0.300, 0.180, 0.240), 0.010)
	_plate(relay, Vector3(0, 0.035, 0.1210), 0.200, 0.060, "RADIO COMPASS RELAY\nSHIELD & FUSE PANEL", "white")
	for x: float in [-0.11, 0.11]:
		_kit.box("zinc", relay * Vector3(x, -0.050, 0.122), Vector3(0.024, 0.040, 0.008), relay.basis)
	for i in 2:
		_command_set(Transform3D(out, Vector3(at.x + deep * 0.52, 0.352, -9.565 + i * 0.205)), Vector3(0.190, 0.180, 0.240), 0.25 + i * 0.4)
	for z: float in [-9.92, -9.76, -9.50, -9.34]:
		var foot := _wall(-1.0, -0.43, z, 0.115)
		_bottle(foot, Vector3(-0.10, 1.0, 0.0).normalized(), 0.46, 0.066, false, "leaf")
	for y: float in [-0.33, -0.10]:
		for run: Array in [[-10.02, -9.66], [-9.60, -9.24]]:
			_kit.bar("zinc", _wall(-1.0, y, run[0], 0.188), _wall(-1.0, y, run[1], 0.188), 0.026, 0.003, Vector3.RIGHT)
	_loom([relay * Vector3(-0.1, -0.02, -0.12), _wall(-1.0, 0.50, -9.75, 0.03), _wall(-1.0, 0.60, -9.55, 0.03), _hull.skin(-9.40, deg_to_rad(-49.0), 0.04)], 5)
	# The interphone box by the navigator's chair.
	var box := _hung(-1.0, 0.10, -10.36, 0.035)
	_box_with_screws("panel", box, Vector3(0.130, 0.100, 0.060))
	_knob(box, Vector3(-0.030, 0.010, 0.030), 0.017, -0.6)
	_knob(box, Vector3(0.034, 0.010, 0.030), 0.012, 0.7)
	_plate(box, Vector3(0, -0.034, 0.0305), 0.080, 0.016, "INTERPHONE")
	_hose_run("rubber", [box * Vector3(0.0, 0.05, 0.0), _wall(-1.0, 0.35, -10.33, 0.025), _wall(-1.0, 0.52, -10.36, 0.025), _hull.skin(-10.36, deg_to_rad(-49.0), 0.035)], 0.0055)
