class_name B17FlightDeck
extends B17Shapes
## What stands behind the pilots of the B-17, after photographs: oxygen bottles on both
## walls, the hydraulic tanks and their pipes, the fuse panel and the folding door to the
## bomb bay, with the ropes along the catwalk behind it.

const FLOOR := HullB17.FLOOR
const WALL := HullB17.COCKPIT_WALL - 0.012
const RADIO := HullB17.RADIO_WALL


func build() -> void:
	_use_paints()
	for side: float in [-1.0, 1.0]:
		for i in 3:
			var place := _hung(side, 0.62, -7.62 + i * 0.205, 0.130)
			_bottle(place * Vector3(0, -0.25, 0), place.basis.y, 0.50, 0.086)
		for y: float in [0.46, 0.78]:                 # the rails they are strapped to
			_kit.bar("drab", _wall(side, y, -7.76, 0.042), _wall(side, y, -7.08, 0.042), 0.040, 0.012, Vector3(-side, 0, 0))
		_hose_run("bright", [_wall(side, 0.92, -7.62, 0.12), _wall(side, 0.99, -7.52, 0.10), _wall(side, 0.99, -7.30, 0.10), _wall(side, 0.92, -7.21, 0.12)], 0.0050)
	_add_hydraulics()
	_add_fuses()
	_folding_door(Vector3(0.455, FLOOR + 0.015, WALL - 0.035), Vector3.FORWARD, 1.76)
	_finish("flight_deck", 11.0)
	_kit = MeshKit.new()
	_use_paints()
	_add_bay()
	_finish("bay_fittings", 14.0)


func _add_hydraulics() -> void:
	for i in 2:
		var at := Vector3(0.700 + i * 0.225, 0.130, WALL - 0.115)
		_lathe(_kit, "olive", [Vector2(0.0, 0.0), Vector2(0.060, 0.006), Vector2(0.088, 0.030), Vector2(0.092, 0.060), Vector2(0.092, 0.340), Vector2(0.088, 0.370), Vector2(0.060, 0.394), Vector2(0.0, 0.400)], Transform3D(Basis.IDENTITY, at), 32)
		for y: float in [0.085, 0.315]:
			_kit.tube("dull", at + Vector3(0, y - 0.010, 0), at + Vector3(0, y + 0.010, 0), 0.0945, -1.0, 32)
			_kit.box("drab", at + Vector3(0, y, 0.090), Vector3(0.120, 0.030, 0.040))
		_kit.tube("steel", at + Vector3(0, 0.395, 0), at + Vector3(0, 0.425, 0), 0.026, 0.024, 20)
		_kit.tube("bright", at + Vector3(0.0, -0.030, 0), at + Vector3(0, 0.004, 0), 0.012, -1.0, 14)
		_plate(Transform3D(Basis(Vector3.UP, PI), at + Vector3(0, 0.200, -0.0925)), Vector3.ZERO, 0.066, 0.060, "HYDRAULIC\nFLUID\n%s" % ["MAIN", "EMERGENCY"][i])
	# The accumulator and the pump below.
	var ball := Vector3(0.720, -0.210, WALL - 0.140)
	_kit.ball("black", ball, Vector3.ONE * 0.215)
	_kit.tube("steel", ball - Vector3(0, 0.010, 0), ball + Vector3(0, 0.010, 0), 0.114, -1.0, 36)
	for i in 12:
		var a := i * TAU / 12.0
		_kit.tube("steel", ball + Vector3(cos(a) * 0.112, -0.016, sin(a) * 0.112), ball + Vector3(cos(a) * 0.112, 0.016, sin(a) * 0.112), 0.007, -1.0, 6)
	_kit.box("drab", ball + Vector3(0, -0.115, 0.06), Vector3(0.160, 0.012, 0.180))
	var pump := Vector3(0.945, -0.235, WALL - 0.120)
	_kit.tube("dull", pump - Vector3(0, 0.10, 0), pump + Vector3(0, 0.060, 0), 0.058, -1.0, 28)
	_kit.tube("steel", pump + Vector3(0, 0.060, 0), pump + Vector3(0, 0.105, 0), 0.040, 0.034, 24)
	_kit.box("panel", pump + Vector3(0, -0.02, -0.062), Vector3(0.060, 0.080, 0.030))
	for run: Array in [[0.700, 0.100, 0.720, -0.095, -0.115], [0.925, 0.100, 0.945, -0.130, -0.115], [0.650, 0.030, 0.900, 0.030, -0.050], [0.830, 0.080, 0.830, -0.340, -0.030], [0.862, 0.080, 0.862, -0.340, -0.030]]:
		var from := Vector3(run[0], run[1], WALL + run[4])
		var to := Vector3(run[2], run[3], WALL + run[4])
		_hose_run("bright", [from, from.lerp(to, 0.35) + Vector3(0.016, 0, 0), from.lerp(to, 0.7) - Vector3(0.012, 0, 0), to], 0.0068, 16)
	# Two gauges on a bracket.
	var board := Transform3D(Basis(Vector3.UP, PI), Vector3(0.815, 0.655, WALL - 0.030))
	_case("panel", board, Vector3(0.240, 0.120, 0.040), 0.008)
	for x: float in [-0.056, 0.056]:
		_dial(board, Vector3(x, 0.0, 0.020), 0.040, 0.45 + x)


## Rows of fuses and switches, on the left wall.
func _add_fuses() -> void:
	var place := _hung(-1.0, 0.36, -6.60, 0.070)
	_box_with_screws("panel", place, Vector3(0.560, 0.480, 0.060))
	for row in 5:
		var y := 0.180 - row * 0.078
		_kit.box("dull", place * Vector3(0, y - 0.034, 0.0308), Vector3(0.500, 0.0016, 0.001), place.basis)
		for i in 12:
			var at := Vector3(-0.231 + i * 0.042, y, 0.030)
			if row % 2 == 0:
				_kit.tube("dull", place * at, place * (at + Vector3(0, 0, 0.005)), 0.0125, -1.0, 16)
				_kit.tube("black", place * (at + Vector3(0, 0, 0.005)), place * (at + Vector3(0, 0, 0.015)), 0.0100, 0.0085, 16)
			else:
				_kit.box("dull", place * at, Vector3(0.018, 0.028, 0.004), place.basis)
				_kit.pill("bright", place * at, place * (at + Vector3(0, 0.010 if (i * 7 + row) % 3 else -0.010, 0.016)), 0.0030)
			if (i + row) % 2 == 0:
				_kit.box("white", place * (at + Vector3(0, -0.024, 0.0008)), Vector3(0.022, 0.006, 0.001), place.basis)
	_plate(place, Vector3(0, 0.224, 0.0308), 0.150, 0.018, "STATION 4 FUSE PANEL")
	# Conduits down to it and away.
	for i in 5:
		var x := -0.20 + i * 0.10
		var top := place * Vector3(x, 0.24, -0.01)
		_hose_run("bright" if i % 2 else "rubber", [top, _wall(-1.0, 0.70, top.z, 0.045), _wall(-1.0, 0.90, top.z + 0.015, 0.040), _wall(-1.0, 1.04, top.z + 0.03, 0.045)], 0.0085, 16)
	var box := _hung(-1.0, -0.12, -6.62, 0.065)
	_box_with_screws("drab", box, Vector3(0.300, 0.200, 0.080))
	for x: float in [-0.08, 0.02]:
		_hose_run("rubber", [box * Vector3(x, 0.10, 0), box * Vector3(x + 0.01, 0.18, 0.004), place * Vector3(x, -0.24, 0.0)], 0.0085, 10)


## Ropes to hold on to, along the walk between the bombs.
func _add_bay() -> void:
	var from := HullB17.COCKPIT_WALL + 0.02
	var to := RADIO - 0.02
	for side: float in [-1.0, 1.0]:
		for y: float in [0.18, -0.28]:
			var points: Array[Vector3] = []
			for i in 9:
				var t := i / 8.0
				points.append(Vector3(0.405 * side, y - (0.030 if i % 2 else 0.0), lerpf(from, to, t)))
			_hose_run("rope", points, 0.0075, 48)
			for i in range(0, 9, 2):
				var p := points[i]
				_kit.tube("bright", p - Vector3(0, 0, 0.012), p + Vector3(0, 0, 0.012), 0.0115, -1.0, 12)
			for z: float in [from, to]:
				_kit.box("steel", Vector3(0.405 * side, y, z), Vector3(0.036, 0.050, 0.012))
	# On the wall towards the radio room.
	_words("DO NOT WALK ON DOORS", Transform3D(Basis(Vector3.UP, PI), Vector3(0, 1.205, RADIO - 0.012)), 0.026, Color(0.45, 0.05, 0.04))
	_words("MANUAL GEAR EXTENSION\nCRANK CLOCKWISE  -  DOWN", Transform3D(Basis.IDENTITY, Vector3(0, 1.205, HullB17.COCKPIT_WALL + 0.012)), 0.020, Color(0.10, 0.10, 0.11))
