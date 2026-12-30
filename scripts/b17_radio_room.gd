class_name B17RadioRoom
extends B17Shapes
## The B-17's radio room, after photographs: the operator's table with the receiver
## and the key on the left, small receivers on shelves on the right, and at the back
## the transmitter on one side of the door and its spare tuning units on the other.
## Everything is for show.

const FRONT := HullB17.RADIO_WALL + 0.012
const BACK := HullB17.WAIST_WALL - 0.012
const FLOOR := HullB17.FLOOR
const TOP := 0.0                      # of the table
const EDGE := -0.50
const TABLE_END := -2.50
const CHAIR := Vector3(-0.70, FLOOR, -2.16)
## What nobody walks through: middle and size.
const SOLIDS := [
	[Vector3(-0.83, -0.10, -2.93), Vector3(0.62, 1.35, 0.84)], [Vector3(-0.72, -0.45, -2.16), Vector3(0.36, 0.60, 0.36)],
	[Vector3(0.84, 0.10, -3.18), Vector3(0.60, 1.00, 0.32)], [Vector3(0.72, -0.30, -1.09), Vector3(0.50, 0.90, 0.25)],
	[Vector3(-0.78, -0.05, -1.10), Vector3(0.60, 1.40, 0.28)], [Vector3(0.70, -0.45, -1.86), Vector3(0.42, 0.60, 0.44)],
]


func build() -> void:
	_use_paints()
	_add_table()
	_add_shelves()
	_add_back_wall()
	_add_seats()
	_add_walls()
	_folding_door(Vector3(-0.455, FLOOR + 0.015, FRONT + 0.035), Vector3.BACK, 1.76)
	_finish("radio_room", 11.0)
	# What the sky sends in through the roof, apart from the sun.
	for spot: Array in [[Vector3(0, 1.15, -2.15), 0.75], [Vector3(-0.55, 0.62, -2.62), 0.22]]:
		var sky := OmniLight3D.new()
		sky.position = spot[0]
		sky.light_color = Color(0.82, 0.90, 1.0)
		sky.light_energy = spot[1]
		sky.light_specular = 0.3
		sky.omni_range = 2.5
		sky.omni_attenuation = 1.1
		sky.light_cull_mask = 1 | Hull.SHADED_LAYER
		_hull.add_child(sky)


func _add_table() -> void:
	var top: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
	const ROUND := 0.09
	for i in 25:
		var z := lerpf(FRONT, TABLE_END, i / 24.0)
		var wall := _wall(-1.0, TOP, z, 0.020).x
		var near := maxf(z - TABLE_END + ROUND, 0.0)
		var edge := EDGE - (ROUND - sqrt(maxf(ROUND * ROUND - near * near, 0.0)))
		top[0].append(Vector3(wall, TOP - 0.024, z))
		top[1].append(Vector3(wall, TOP, z))
		top[2].append(Vector3(edge, TOP, z))
		top[3].append(Vector3(edge, TOP - 0.024, z))
	_folded(_kit, "ply", top, Vector3.UP, 1)
	_folded(_kit, "ply", [top[3], top[0]], Vector3.DOWN, 0)
	var rim := PackedVector3Array()
	for p in top[2]:
		rim.append(p - Vector3(0, 0.012, 0))
	for i in 9:
		rim.append(Vector3(lerpf(top[2][24].x, top[1][24].x, i / 8.0), TOP - 0.012, TABLE_END))
	for i in rim.size() - 1:
		if rim[i].distance_to(rim[i + 1]) > 0.002:
			var along := (rim[i + 1] - rim[i]).normalized()
			_kit.bar("metal", rim[i], rim[i + 1] + along * 0.001, 0.030, 0.004, along.cross(Vector3.UP))
	# A slanted leg and a brace.
	_kit.tube("green", Vector3(-0.56, TOP - 0.02, TABLE_END - 0.10), Vector3(-0.72, FLOOR, TABLE_END - 0.10), 0.016, -1.0, 14)
	_kit.tube("green", Vector3(-0.72, FLOOR, TABLE_END - 0.10), Vector3(-0.72, FLOOR + 0.008, TABLE_END - 0.10), 0.042, -1.0, 20)
	_kit.bar("green", Vector3(-0.58, TOP - 0.03, TABLE_END - 0.10), Vector3(-0.58, TOP - 0.03, FRONT), 0.030, 0.020, Vector3.UP)
	# The receiver, and the interphone amplifier on the shelf above it.
	_receiver(Transform3D(Basis(Vector3.UP, 0.05), Vector3(-0.845, TOP + 0.140, FRONT + 0.150)), Vector3(0.460, 0.270, 0.250))
	for x: float in [-1.02, -0.67]:
		_kit.box("rubber", Vector3(x, TOP + 0.003, FRONT + 0.15), Vector3(0.05, 0.010, 0.20))
	_shelf(-0.84, 0.455, 0.50, 0.225)
	var amp := Transform3D(Basis.IDENTITY, Vector3(-0.835, 0.500, FRONT + 0.120))
	_box_with_screws("gray", amp, Vector3(0.360, 0.080, 0.180))
	for i in 4:
		_dial(amp, Vector3(-0.125 + i * 0.062, 0.0, 0.090), 0.021, 0.2 + i * 0.17)
	_knob(amp, Vector3(0.140, 0.0, 0.090), 0.013, 0.6)
	_case("gray", Transform3D(Basis.IDENTITY, Vector3(-0.835, 0.605, FRONT + 0.105)), Vector3(0.330, 0.130, 0.150), 0.008)
	_plate(amp, Vector3(0, 0.105, 0.0770), 0.070, 0.028, "AMPLIFIER")
	_add_key()
	_add_papers()
	_add_lamp()
	# Jack box and control box on the wall under the window.
	var box := _hung(-1.0, 0.215, -2.66, 0.055)
	_box_with_screws("panel", box, Vector3(0.150, 0.105, 0.070))
	_knob(box, Vector3(-0.035, 0.010, 0.035), 0.019, -0.6)
	_knob(box, Vector3(0.038, 0.010, 0.035), 0.013, 0.7)
	_plate(box, Vector3(0, -0.036, 0.0355), 0.090, 0.018, "JACK BOX")
	var filter := _hung(-1.0, 0.190, -2.90, 0.060)
	_box_with_screws("green", filter, Vector3(0.230, 0.110, 0.075))
	for x: float in [-0.062, 0.050]:
		_dial(filter, Vector3(x, 0.008, 0.0375), 0.029, 0.4 - x * 2.0)
	_kit.ball("red", filter * Vector3(0.100, 0.020, 0.040), Vector3.ONE * 0.016)
	# Wires between all of it.
	_hose_run("loom", [box * Vector3(0.0, 0.055, 0.0), _wall(-1.0, 0.40, -2.70, 0.03), _wall(-1.0, 0.56, -2.82, 0.03), _wall(-1.0, 0.60, -3.05, 0.03), _wall(-1.0, 0.56, -3.24, 0.04)], 0.0045)
	_hose_run("rubber", [box * Vector3(-0.05, -0.05, 0), Vector3(-1.08, 0.08, -2.70), Vector3(-1.10, 0.02, -2.95), Vector3(-1.02, 0.06, FRONT + 0.05)], 0.0060)
	_hose_run("rubber", [amp * Vector3(0.13, -0.02, -0.09), Vector3(-0.69, 0.42, FRONT + 0.02), Vector3(-0.70, 0.30, FRONT + 0.015), Vector3(-0.73, 0.20, FRONT + 0.03)], 0.0055)


## The morse key on its board, with the wire to the wall.
func _add_key() -> void:
	var at := Transform3D(Basis(Vector3.UP, 0.10), Vector3(-0.640, TOP + 0.007, -2.780))
	_case("black", at, Vector3(0.090, 0.014, 0.165), 0.004)
	for x: float in [-0.022, 0.022]:
		_kit.box("bright", at * Vector3(x, 0.018, -0.005), Vector3(0.007, 0.024, 0.016), at.basis)
	_kit.bar("bright", at * Vector3(0, 0.026, -0.060), at * Vector3(0, 0.030, 0.058), 0.012, 0.0055, Vector3.UP)
	_kit.tube("bright", at * Vector3(0, 0.026, 0.030), at * Vector3(0, 0.007, 0.030), 0.005, -1.0, 12)
	_kit.tube("black", at * Vector3(0, 0.031, 0.054), at * Vector3(0, 0.041, 0.054), 0.008, 0.017, 20)
	_kit.tube("black", at * Vector3(0, 0.041, 0.054), at * Vector3(0, 0.047, 0.054), 0.018, 0.016, 24)
	for z: float in [-0.066, -0.040]:
		_kit.tube("brass", at * Vector3(0.026, 0.007, z), at * Vector3(0.026, 0.024, z), 0.0065, 0.0050, 12)
	_hose_run("rubber", [at * Vector3(0.026, 0.012, -0.066), at * Vector3(0.00, 0.004, -0.12), Vector3(-0.76, 0.006, -2.96), Vector3(-0.95, 0.006, -2.94), Vector3(-1.08, 0.03, -2.93)], 0.0036)


func _add_papers() -> void:
	var log_ := Transform3D(Basis(Vector3.UP, -0.12), Vector3(-0.900, TOP + 0.005, -2.735))
	_kit.box("ply", log_.origin, Vector3(0.240, 0.007, 0.310), log_.basis)
	_kit.box("white", log_ * Vector3(0, 0.0048, 0.008), Vector3(0.212, 0.0024, 0.276), log_.basis)
	_kit.box("bright", log_ * Vector3(0, 0.009, -0.140), Vector3(0.080, 0.008, 0.020), log_.basis)
	var page := log_ * Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 0.0064, 0.0))
	_words("RADIO LOG", page * Transform3D(Basis.IDENTITY, Vector3(0, 0.105, 0)), 0.012, Color(0.10, 0.10, 0.12))
	for i in 11:
		_kit.box("dull", log_ * Vector3(0, 0.0062, -0.085 + i * 0.018), Vector3(0.186, 0.0005, 0.0010), log_.basis)
	_words("0815  WX  QTR\n0842  MSG 3  R\n0907  DF  BRG 214\n0931  QSL", page * Transform3D(Basis.IDENTITY, Vector3(-0.022, 0.032, 0.0004)), 0.0125, Color(0.14, 0.16, 0.30))
	var pencil := log_ * Transform3D(Basis(Vector3.UP, 0.7), Vector3(0.075, 0.0105, 0.055))
	_kit.tube("yellow", pencil * Vector3(0, 0, -0.07), pencil * Vector3(0, 0, 0.065), 0.0036, -1.0, 6)
	_kit.tube("strap", pencil * Vector3(0, 0, 0.065), pencil * Vector3(0, 0, 0.080), 0.0036, 0.0006, 6)
	# The headset, put down on the table.
	var band := PackedVector3Array()
	var at := Vector3(-0.640, TOP + 0.016, -3.02)
	for i in 25:
		var a := lerpf(-2.0, 2.0, i / 24.0)
		band.append(at + Vector3(sin(a) * 0.074, 0.004 + 0.006 * cos(a), -cos(a) * 0.080))
	_kit.hose("steel", band, 0.0040, 8)
	for i: int in [0, 24]:
		_kit.tube("black", band[i] - Vector3(0, 0.014, 0), band[i] + Vector3(0, 0.012, 0), 0.032, 0.029, 24)
		_kit.tube("rubber", band[i] + Vector3(0, 0.012, 0), band[i] + Vector3(0, 0.022, 0), 0.034, 0.028, 24)
	_hose_run("rubber", [band[24], band[24] + Vector3(-0.02, -0.010, 0.07), Vector3(-0.72, 0.006, -2.90), Vector3(-0.86, 0.005, -2.98), Vector3(-1.05, 0.05, -2.86)], 0.0036)


## A small lamp on a bent arm, over the table.
func _add_lamp() -> void:
	var foot := Vector3(-0.590, TOP, FRONT + 0.090)
	_kit.tube("dull", foot, foot + Vector3(0, 0.012, 0), 0.034, 0.030, 24)
	_kit.hose("dull", _curve([foot, foot + Vector3(0, 0.15, 0), foot + Vector3(-0.015, 0.245, 0.03), foot + Vector3(-0.030, 0.265, 0.09), foot + Vector3(-0.035, 0.235, 0.14)], 24), 0.0060, 10)
	var shade := Transform3D(Basis(Vector3.RIGHT, 0.55) * Basis(Vector3.RIGHT, PI), foot + Vector3(-0.035, 0.240, 0.135))
	_lathe(_kit, "dull", [Vector2(0.0, -0.012), Vector2(0.016, -0.010), Vector2(0.020, 0.018), Vector2(0.034, 0.040), Vector2(0.052, 0.078), Vector2(0.050, 0.078), Vector2(0.030, 0.040), Vector2(0.0, 0.034)], shade, 28)
	_kit.ball("lens", shade * Vector3(0, 0.050, 0), Vector3.ONE * 0.034)
	var light := SpotLight3D.new()
	light.position = shade * Vector3(0, 0.06, 0)
	light.basis = shade.basis * Basis(Vector3.RIGHT, PI * 0.5)
	light.light_color = Color(1.0, 0.84, 0.62)
	light.light_energy = 1.1
	light.spot_range = 1.0
	light.spot_angle = 52.0
	light.light_cull_mask = 1 | Hull.SHADED_LAYER
	_hull.add_child(light)


## A shelf on the front wall, on two pierced brackets.
func _shelf(x: float, y: float, wide: float, deep: float) -> void:
	_kit.box("green", Vector3(x, y - 0.004, FRONT + deep * 0.5), Vector3(wide, 0.006, deep))
	_kit.box("green", Vector3(x, y - 0.012, FRONT + deep), Vector3(wide, 0.024, 0.004))
	for side: float in [-1.0, 1.0]:
		var at := x + side * wide * 0.47
		var plate: Array[PackedVector3Array] = [PackedVector3Array([Vector3(at, y - 0.006, FRONT), Vector3(at, y - 0.006, FRONT + deep - 0.01)]), PackedVector3Array([Vector3(at, y - deep * 0.95, FRONT), Vector3(at, y - 0.030, FRONT + deep - 0.01)])]
		_folded(_kit, "green", plate, Vector3(1, 0, 0), 0)
		_folded(_kit, "green", plate, Vector3(-1, 0, 0), 0)
		_kit.bar("green", Vector3(at, y - deep * 0.95, FRONT), Vector3(at, y - 0.030, FRONT + deep - 0.01), 0.022, 0.004, Vector3(0, -1, 1))
		var hole := Vector3(at, y - deep * 0.33, FRONT + deep * 0.30)
		_kit.tube("hole", hole - Vector3(0.0012, 0, 0), hole + Vector3(0.0012, 0, 0), deep * 0.13, -1.0, 28)
		for i in 5:
			_rivet(_kit, "rivets_green", Vector3(at - side * 0.012, y, FRONT + 0.02 + i * (deep - 0.04) / 4.0), Vector3.UP, 0.0045)


func _add_shelves() -> void:
	_shelf(0.83, 0.330, 0.58, 0.290)
	_shelf(0.82, -0.060, 0.56, 0.290)
	for i in 2:
		_command_set(Transform3D(Basis.IDENTITY, Vector3(0.690 + i * 0.250, 0.435, FRONT + 0.155)), Vector3(0.235, 0.205, 0.250), 0.3 + i * 0.35)
	for i in 3:
		_command_set(Transform3D(Basis.IDENTITY, Vector3(0.640 + i * 0.178, 0.025, FRONT + 0.155)), Vector3(0.165, 0.165, 0.250), 0.65 - i * 0.2)
	# The wires behind them, and a bottle for walking about.
	for i in 5:
		var x := 0.60 + i * 0.11
		_hose_run("loom", [Vector3(x, 0.35, FRONT + 0.02), Vector3(x + 0.02, 0.24, FRONT + 0.012), Vector3(x - 0.03, 0.16, FRONT + 0.012), Vector3(x, 0.09, FRONT + 0.02)], 0.0050, 14)
	_bottle(Vector3(0.640, -0.505, FRONT + 0.065), Vector3.UP, 0.300, 0.052)
	for y: float in [-0.43, -0.29]:
		_kit.box("green", Vector3(0.640, y, FRONT + 0.012), Vector3(0.130, 0.022, 0.024))
	# A chart in its frame, above the shelves.
	var chart := Transform3D(Basis.IDENTITY, Vector3(0.760, 0.785, FRONT + 0.006))
	_kit.box("dull", chart.origin, Vector3(0.250, 0.170, 0.005))
	_kit.box("white", chart * Vector3(0, 0, 0.0030), Vector3(0.236, 0.156, 0.001))
	_words("FREQUENCY CHART", chart * Transform3D(Basis.IDENTITY, Vector3(0, 0.062, 0.0040)), 0.012, Color(0.08, 0.08, 0.08))
	_words("COMMAND      5000 KC\nLIAISON       6440 KC\nMF/DF            385 KC\nEMERGENCY   500 KC", chart * Transform3D(Basis.IDENTITY, Vector3(0, -0.014, 0.0040)), 0.012, Color(0.12, 0.12, 0.12))


func _add_back_wall() -> void:
	var turn := Basis(Vector3.UP, PI)
	# On the right of the plane: a rack with the spare tuning units.
	for i in 5:
		_tuning_unit(Transform3D(turn, Vector3(0.655, FLOOR + 0.205 + i * 0.176, BACK - 0.118)), Vector3(0.360, 0.166, 0.215), i)
	for x: float in [0.470, 0.840]:
		_kit.box("green", Vector3(x, FLOOR + 0.56, BACK - 0.110), Vector3(0.006, 0.90, 0.200))
	for y: float in [0.112, 1.010]:
		_kit.box("green", Vector3(0.655, FLOOR + y, BACK - 0.110), Vector3(0.376, 0.006, 0.205))
	for x: float in [0.50, 0.70]:
		_kit.box("green", Vector3(x, FLOOR + 0.055, BACK - 0.110), Vector3(0.030, 0.110, 0.180))
	# Two hand cranks in their clips above it.
	for i in 2:
		var at := Vector3(0.560 + i * 0.200, 0.430, BACK - 0.024)
		_kit.tube("black", at + Vector3(0, -0.09, 0), at + Vector3(0, 0.20, 0), 0.011, -1.0, 14)
		_kit.tube("black", at + Vector3(0, 0.195, 0), at + Vector3(0.110, 0.195, 0), 0.010, -1.0, 14)
		_kit.tube("ply_up", at + Vector3(0.110, 0.180, 0), at + Vector3(0.110, 0.290, 0), 0.016, 0.014, 18)
		for y: float in [-0.05, 0.13]:
			_kit.box("steel", at + Vector3(0, y, 0.010), Vector3(0.038, 0.020, 0.026))
		_plate(Transform3D(turn, at + Vector3(0.055, 0.06, 0.018)), Vector3.ZERO, 0.062, 0.044, "HAND CRANK\n%s" % ["WING FLAPS", "BOMB DOORS"][i], "gray")
	# On the left: the transmitter with the aerial tuner above it.
	_transmitter(Transform3D(turn, Vector3(-0.735, -0.170, BACK - 0.135)), Vector3(0.500, 0.500, 0.240))
	for x: float in [-0.90, -0.53]:
		_kit.box("green", Vector3(x, -0.434, BACK - 0.13), Vector3(0.030, 0.024, 0.250))
		_kit.bar("green", Vector3(x, -0.44, BACK - 0.24), Vector3(x, -0.56, BACK), 0.024, 0.012, Vector3(0, 1, -1))
	var tuner := Transform3D(turn, Vector3(-0.720, 0.400, BACK - 0.110))
	_box_with_screws("panel", tuner, Vector3(0.420, 0.205, 0.200))
	_knob(tuner, Vector3(-0.115, 0.010, 0.100), 0.031, 0.9)
	_plate(tuner, Vector3(0.018, 0.012, 0.101), 0.040, 0.076, "ANTENNA\nTUNING\nBC-306")
	_plate(tuner, Vector3(0.078, 0.014, 0.101), 0.052, 0.108, "", "white")
	for i in 7:
		_kit.box("dull", tuner * Vector3(0.078, 0.055 - i * 0.013, 0.1022), Vector3(0.042, 0.001, 0.0006))
	_kit.box("dull", tuner * Vector3(0.150, 0.010, 0.106), Vector3(0.014, 0.060, 0.012))
	_kit.box("bright", tuner * Vector3(0.150, 0.004, 0.114), Vector3(0.048, 0.014, 0.010))
	_kit.tube("white", tuner * Vector3(-0.205, -0.045, 0.02), tuner * Vector3(-0.255, -0.045, 0.02), 0.020, 0.010, 20)
	_kit.tube("bright", tuner * Vector3(-0.255, -0.045, 0.02), tuner * Vector3(-0.285, -0.045, 0.02), 0.004, -1.0, 8)
	_hose_run("rubber", [Vector3(-0.93, 0.06, BACK - 0.05), Vector3(-0.99, 0.20, BACK - 0.03), Vector3(-0.95, 0.30, BACK - 0.03), Vector3(-0.88, 0.34, BACK - 0.05)], 0.0085, 20)
	# The oxygen bottle lies below.
	_bottle(Vector3(-0.800, -0.655, BACK - 0.130), Vector3.RIGHT, 0.330, 0.070)
	_words("CLOSE THIS DOOR BEFORE\nOPENING THE ROOF HATCH", Transform3D(turn, Vector3(0, 1.215, BACK - 0.004)), 0.017, Color(0.70, 0.68, 0.55))


## A metal bucket seat with a cushion, for take-off.
func _bucket(foot: Vector3, facing: float) -> void:
	var place := Transform3D(Basis(Vector3.UP, facing), foot)
	var h := 0.360
	for x: float in [-0.150, 0.150]:
		_kit.tube("dull", place * Vector3(x, 0, -0.13), place * Vector3(x * 0.92, h, -0.10), 0.0105, -1.0, 12)
		_kit.tube("dull", place * Vector3(x, 0, 0.15), place * Vector3(x * 0.92, h, 0.10), 0.0105, -1.0, 12)
		_kit.tube("dull", place * Vector3(x, 0.02, -0.12), place * Vector3(x * 0.96, h * 0.9, 0.11), 0.0075, -1.0, 10)
	# The shell: rows of points up the back and forward along the sides.
	var rows: Array[PackedVector3Array] = []
	for r in 12:
		var t := r / 11.0
		var row := PackedVector3Array()
		var y := h - 0.012 + t * 0.440
		var arms := lerpf(0.330, 0.060, smoothstep(0.10, 0.50, t))       # how far forward the sides come
		for i in 25:
			var a := lerpf(-1.0, 1.0, i / 24.0)
			var bend := pow(absf(a), 3.0)
			row.append(place * Vector3(a * lerpf(0.215, 0.185, t), y, 0.185 + 0.045 * t - bend * arms))
		rows.append(row)
	_folded(_kit, "metal", rows, -place.basis.z, 5)
	_folded(_kit, "metal", rows, place.basis.z, 5)
	var rim := PackedVector3Array(rows[11])
	_kit.hose("metal", rim, 0.007, 8)
	for i: int in [6, 9, 12, 15, 18]:                # pressed ribs up the back
		var line := PackedVector3Array()
		for r in range(3, 11):
			line.append(rows[r][i] + place.basis.z * 0.002)
		_kit.hose("metal", line, 0.0060, 8)
	_case("metal", place * Transform3D(Basis.IDENTITY, Vector3(0, h - 0.006, 0.01)), Vector3(0.390, 0.014, 0.370), 0.006)
	_pad("cloth", place * Transform3D(Basis.IDENTITY, Vector3(0, h + 0.030, 0.0)), Vector3(0.180, 0.034, 0.170), 4.0)
	_pad("cloth", place * Transform3D(Basis(Vector3.RIGHT, -PI * 0.5 + 0.10), Vector3(0, h + 0.235, 0.165)), Vector3(0.165, 0.026, 0.150), 4.0)
	# The belt lies across it.
	for side: float in [-1.0, 1.0]:
		var line := _curve([place * Vector3(0.190 * side, h + 0.01, 0.10), place * Vector3(0.165 * side, h + 0.070, 0.06), place * Vector3(0.080 * side, h + 0.071, 0.0), place * Vector3(0.020 * side, h + 0.070, -0.02 * side)], 12)
		for i in line.size() - 1:
			_kit.bar("strap", line[i], line[i + 1] + (line[i + 1] - line[i]) * 0.1, 0.042, 0.003, Vector3.UP)
	_kit.box("bright", place * Vector3(0.0, h + 0.075, 0.0), Vector3(0.050, 0.008, 0.056), place.basis)


func _add_seats() -> void:
	_chair(CHAIR, 0.400, 0.0, 0.185, 4.0, 0.285)
	_bucket(Vector3(0.645, FLOOR, -1.860), PI * 0.5)


func _add_walls() -> void:
	# A speaker on the right wall, a dome lamp and a jack box beside the seat.
	var speaker := _hung(1.0, 0.560, -2.02, 0.060)
	_case("green", speaker, Vector3(0.200, 0.230, 0.090), 0.012)
	_kit.tube("black", speaker * Vector3(0, -0.012, 0.044), speaker * Vector3(0, -0.012, 0.054), 0.086, 0.082, 36)
	_kit.tube("dull", speaker * Vector3(0, -0.012, 0.050), speaker * Vector3(0, -0.012, 0.056), 0.070, 0.058, 36)
	for i in 4:
		var a := i * PI * 0.5 + 0.78
		_screw("bright", speaker * Vector3(cos(a) * 0.078, -0.012 + sin(a) * 0.078, 0.054), speaker.basis.z, 0.0050)
	var jack := _hung(1.0, 0.140, -1.50, 0.050)
	_box_with_screws("panel", jack, Vector3(0.120, 0.095, 0.060))
	_knob(jack, Vector3(-0.020, 0.008, 0.030), 0.017, 0.5)
	_hose_run("loom", [jack * Vector3(0, 0.048, 0), _wall(1.0, 0.36, -1.47, 0.03), _wall(1.0, 0.60, -1.66, 0.03), speaker * Vector3(0.10, 0.02, -0.02)], 0.0048)
	var meter := _hung(1.0, 0.200, -2.36, 0.050)              # the oxygen regulator with its hose
	_kit.tube("gray", meter * Vector3(0, 0, -0.03), meter * Vector3(0, 0, 0.03), 0.050, 0.043, 32)
	_dial(meter, Vector3(0, 0.012, 0.030), 0.026, 0.7)
	var hose := _curve([meter * Vector3(0, -0.050, 0), meter * Vector3(0.0, -0.15, 0.03), meter * Vector3(0.03, -0.25, 0.09), meter * Vector3(0.07, -0.22, 0.14), meter * Vector3(0.09, -0.10, 0.10)], 50)
	_kit.hose("rubber", hose, 0.0105, 10)
	for i in range(1, 50):
		_kit.tube("rubber", hose[i] - (hose[i + 1] - hose[i]) * 0.22, hose[i] + (hose[i + 1] - hose[i]) * 0.22, 0.0140, -1.0, 10)
	# The rails of the roof hatch, with their latches.
	for side: float in [-1.0, 1.0]:
		var rail := PackedVector3Array()
		for i in 13:
			rail.append(_hull.skin(lerpf(-3.20, -1.42, i / 12.0), deg_to_rad(21.5 * side), 0.054))
		for i in 12:
			var up := (_hull.skin(rail[i].z, deg_to_rad(21.5 * side), 0.3) - rail[i]).normalized()
			_kit.bar("green", rail[i], rail[i + 1], 0.050, 0.010, up)
			for off: float in [-0.017, 0.017]:
				_rivet(_kit, "rivets_green", rail[i].lerp(rail[i + 1], 0.5) + up * 0.005 + up.cross(Vector3.BACK) * off, up, 0.0050)
		for z: float in [-2.40, -1.86]:
			var at := _hull.skin(z, deg_to_rad(17.6 * side), 0.045)
			_kit.box("steel", at, Vector3(0.050, 0.020, 0.040))
			_kit.pill("red", at - Vector3(0.0, 0.012, 0.0), at - Vector3(0.050 * side, 0.030, 0.03), 0.0065)
