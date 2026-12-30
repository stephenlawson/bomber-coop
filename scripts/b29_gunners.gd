class_name B29Gunners
extends B29Shapes
## The B-29's gunners' cabin, after a walk through a preserved one: the top gunner's
## seat on its rust brown pedestal, armored seats at both windows with a turret control
## box beside each, the computers that aim the turrets in racks along the walls, and the
## radar operator's table. Everything is for show.

const MID := HullB29.AFT_WALL
const BACK := HullB29.BACK_WALL
const DOME := HullB29.DOME

var levers: Dictionary = {}        # turret -> its switch on the box between the blisters


## Gives back the part of the top gunner's seat that turns.
func build() -> Node3D:
	_use_paints()
	_add_pedestal()
	for side: float in [-1.0, 1.0]:
		_add_window_frame(side)
		_add_window_seat(side)
		_add_control_box(side)
		_add_computers(side)
	_add_radar()
	_add_shelf()
	_add_switch_box()
	_finish("gunners_cabin", 12.0)
	return _turning_seat()


# --- the top gunner -----------------------------------------------------------------------

func _add_pedestal() -> void:
	var foot := Vector3(0, AFT, DOME)
	_lathe(_kit, "rust", [Vector2(0.0, 0.0), Vector2(0.330, 0.0), Vector2(0.330, 0.012), Vector2(0.300, 0.016), Vector2(0.255, 0.040), Vector2(0.200, 0.120), Vector2(0.155, 0.240), Vector2(0.125, 0.400), Vector2(0.112, 0.560),
		Vector2(0.108, 0.800), Vector2(0.125, 0.815), Vector2(0.125, 0.845), Vector2(0.0, 0.850)], Transform3D(Basis.IDENTITY, foot), 48)
	for i in 14:
		var a := i * TAU / 14.0
		_screw("zinc", foot + Vector3(cos(a) * 0.314, 0.012, sin(a) * 0.314), Vector3.UP, 0.0100)
	for i in 4:                       # webs that stiffen the funnel
		var a := i * PI * 0.5 + 0.4
		var out := Vector3(cos(a), 0, sin(a))
		_kit.bar("rust", foot + out * 0.285 + Vector3(0, 0.02, 0), foot + out * 0.128 + Vector3(0, 0.39, 0), 0.012, 0.050, out)
	_kit.tube("steel", foot + Vector3(0, 0.845, 0), foot + Vector3(0, 1.32, 0), 0.052, -1.0, 28)
	_kit.tube("rust", foot + Vector3(0, 0.90, 0), foot + Vector3(0, 0.96, 0), 0.074, -1.0, 28)
	# The slip rings and the wires that come up through the floor.
	for i in 5:
		_kit.tube("brass" if i % 2 else "black", foot + Vector3(0, 1.02 + i * 0.022, 0), foot + Vector3(0, 1.040 + i * 0.022, 0), 0.060, -1.0, 28)
	_black_box(Transform3D(Basis(Vector3.UP, PI), foot + Vector3(0, 0.62, -0.165)), Vector3(0.170, 0.190, 0.090), "")
	_loom([foot + Vector3(0.05, 0.53, -0.185), foot + Vector3(0.07, 0.36, -0.20), foot + Vector3(0.10, 0.18, -0.235), foot + Vector3(0.16, 0.02, -0.300)], 5)


## Drawn round the foot of the pedestal, looking towards the tail.
func _turning_seat() -> Node3D:
	var node := Node3D.new()
	node.name = "top_gunner_seat"
	node.position = Vector3(0, AFT, DOME)
	_hull.add_child(node)
	_kit = MeshKit.new()
	_use_paints()
	const PAN := 1.345
	_kit.tube("rust", Vector3(0, PAN - 0.075, 0), Vector3(0, PAN - 0.020, 0), 0.066, 0.110, 28)
	_case("armor", Transform3D(Basis.IDENTITY, Vector3(0, PAN - 0.010, -0.010)), Vector3(0.440, 0.022, 0.400), 0.010)
	_pad("khaki", Transform3D(Basis.IDENTITY, Vector3(0, PAN + 0.045, 0.005)), Vector3(0.208, 0.046, 0.190), 4.2)
	# The back: a curved plate with a cushion on it.
	for face: float in [-1.0, 1.0]:
		var rows: Array[PackedVector3Array] = []
		for r in 21:
			var t := 1.0 - pow(1.0 - r / 20.0, 2.0)          # closer together at the round top
			var half := 0.215 * pow(maxf(1.0 - pow(t, 7.0), 0.0004), 0.42)
			var row := PackedVector3Array()
			for i in 13:
				var x := lerpf(-half, half, i / 12.0)
				row.append(Vector3(x, PAN + 0.02 + t * 0.365, -0.232 - t * 0.022 + x * x * 1.1 + face * 0.003))
			rows.append(row)
		_folded_open(_kit, "armor", rows, Vector3(0, 0, face))
	_pad("khaki", Transform3D(Basis(Vector3.RIGHT, PI * 0.5 - 0.06), Vector3(0, PAN + 0.200, -0.196)), Vector3(0.170, 0.030, 0.125), 4.0)
	for x: float in [-0.225, 0.225]:              # arms, and the rests for the feet
		_kit.hose("black", _curve([Vector3(x, PAN - 0.005, 0.10), Vector3(x * 1.10, PAN + 0.10, 0.11), Vector3(x * 1.10, PAN + 0.185, 0.06), Vector3(x * 1.05, PAN + 0.195, -0.08), Vector3(x * 0.98, PAN + 0.180, -0.195)], 26), 0.0105, 10)
		_kit.hose("black", _curve([Vector3(x * 0.6, PAN - 0.02, 0.17), Vector3(x * 0.6, PAN - 0.20, 0.22), Vector3(x * 0.6, PAN - 0.40, 0.30), Vector3(x * 0.6, PAN - 0.44, 0.36)], 20), 0.0105, 10)
		_kit.box("zinc", Vector3(x * 0.6, PAN - 0.442, 0.350), Vector3(0.105, 0.010, 0.120))
		var strap := _curve([Vector3(x * 0.98, PAN + 0.02, -0.06), Vector3(x * 0.96, PAN + 0.092, -0.04), Vector3(x * 0.50, PAN + 0.104, 0.02), Vector3(x * 0.05, PAN + 0.102, 0.03)], 14)
		for i in strap.size() - 1:
			var along := (strap[i + 1] - strap[i]).normalized()
			_kit.bar("strap", strap[i] - along * 0.002, strap[i + 1] + along * 0.002, 0.038, 0.004, Vector3(signf(x), 0.3, 0) if i < 3 else Vector3.UP)
	_kit.finish(node)
	for part: GeometryInstance3D in node.get_children():
		part.visibility_range_end = 12.0
	return node


# --- the side gunners -------------------------------------------------------------------------

func _add_window_seat(side: float) -> void:
	var foot := Vector3(0.84 * side, AFT, HullB29.BLISTER.z)
	var place := Transform3D(Basis(Vector3.UP, -PI * 0.5 * side), foot)       # looks out of the window along -z
	const PAN := 0.385
	# A box with a door in it carries the seat.
	_case("armor", place * Transform3D(Basis.IDENTITY, Vector3(0, PAN * 0.5 - 0.02, 0)), Vector3(0.340, PAN - 0.04, 0.340), 0.012)
	for face: float in [-1.0, 1.0]:
		_kit.box("leaf", place * Vector3(face * 0.1715, 0.17, 0), Vector3(0.003, 0.22, 0.24), place.basis)
		for z: float in [-0.10, 0.10]:
			for y: float in [0.08, 0.26]:
				_screw("zinc", place * Vector3(face * 0.173, y, z), place.basis.x * face, 0.0065)
	_case("armor", place * Transform3D(Basis.IDENTITY, Vector3(0, PAN - 0.012, 0)), Vector3(0.430, 0.020, 0.420), 0.010)
	_pad("khaki", place * Transform3D(Basis.IDENTITY, Vector3(0, PAN + 0.030, -0.010)), Vector3(0.200, 0.040, 0.195), 4.2)
	# A thick black plate behind the gunner, on two posts.
	var line := _outline([-0.205, 0.205, PAN + 0.02, PAN + 0.60, 0.09])
	var rows: Array[PackedVector3Array] = []
	for step: Array in [[0.99, -0.005], [0.015, -0.005], [0.0, -0.001], [0.0, 0.001], [0.015, 0.005], [0.99, 0.005]]:
		var row := PackedVector3Array()
		for p: Vector2 in line[0]:
			var q := p.lerp(Vector2(0, PAN + 0.31), float(step[0]))
			row.append(place * Vector3(q.x, q.y, 0.220 + (q.y - PAN) * 0.05 + float(step[1])))
		rows.append(row)
	_folded(_kit, "black", rows, place.basis * Vector3.FORWARD, 0, true)
	_pad("khaki", place * Transform3D(Basis(Vector3.RIGHT, -PI * 0.5 + 0.05), Vector3(0, PAN + 0.300, 0.190)), Vector3(0.170, 0.030, 0.200), 4.2)
	for x: float in [-0.13, 0.13]:
		_kit.bar("steel", place * Vector3(x, PAN - 0.03, 0.225), place * Vector3(x, PAN + 0.50, 0.254), 0.030, 0.010, place.basis.z)
		for y: float in [0.08, 0.26, 0.44]:
			_screw("zinc", place * Vector3(x, PAN + y, 0.232 + y * 0.05), place.basis.z, 0.0085)
	for x: float in [-0.21, 0.21]:                # khaki belts hang over the seat
		var s := signf(x)
		var strap := _curve([Vector3(x, PAN - 0.02, 0.14), Vector3(x * 0.99, PAN + 0.066, 0.12), Vector3(x * 0.55, PAN + 0.078, 0.03 * s), Vector3(x * 0.10, PAN + 0.076, -0.03 * s)], 14)
		for i in strap.size() - 1:
			var along := (strap[i + 1] - strap[i]).normalized()
			_kit.bar("strap", place * (strap[i] - along * 0.002), place * (strap[i + 1] + along * 0.002), 0.042, 0.004, place.basis * (Vector3(s, 0.3, 0) if i < 3 else Vector3.UP))


## The deep frame round the blister, and the bracket on its sill that carries the sight.
func _add_window_frame(side: float) -> void:
	const AT := HullB29.BLISTER
	var into := Vector3(-side, 0, 0)
	var rows: Array[PackedVector3Array] = []
	for step: Array in [[0.386, 0.004], [0.390, 0.022], [0.402, 0.048], [0.424, 0.064], [0.436, 0.066], [0.478, 0.066], [0.488, 0.062], [0.492, 0.050], [0.492, 0.0]]:
		var row := PackedVector3Array()
		for i in 96:
			var a := i * TAU / 96.0
			row.append(_hull._beside(side, AT.y + sin(a) * step[0], AT.z + cos(a) * step[0], -step[1]))
		rows.append(row)
	_folded_soft(_kit, "deep", rows, into)
	for i in 52:
		var a := i * TAU / 52.0
		_rivet(_kit, "zinc" if i % 13 == 6 else "rivets_deep", _hull._beside(side, AT.y + sin(a) * 0.458, AT.z + cos(a) * 0.458, -0.066), into, 0.0075 if i % 13 == 6 else 0.0052)
	# A sheet of metal, bent down over the sill.
	const WIDE := 0.200
	var hinge := HullB29.SIDE_HINGE * Vector3(side, 1, 1)
	var top := hinge + Vector3(0, SightingStation.BASE * HullB29.SIDE_SIGHT, 0)
	var wall := _hull._beside(side, top.y - 0.03, AT.z, -0.050)
	var foot := _hull._beside(side, top.y - 0.200, AT.z, -0.040)
	var near := Vector3(hinge.x - 0.078 * side, top.y, AT.z)
	_kit.bar("deep", near - Vector3(0, 0.005, 0), Vector3(wall.x, top.y - 0.005, AT.z), WIDE, 0.010, Vector3.UP)
	_kit.bar("deep", near - Vector3(0, 0.003, 0), near + Vector3(0, -0.052, 0), WIDE, 0.008, into)
	_kit.bar("deep", near + Vector3(0, -0.049, 0), foot, WIDE, 0.008, into)
	for z: float in [-0.5, 0.5]:
		var sheet := SurfaceTool.new()
		sheet.begin(Mesh.PRIMITIVE_TRIANGLES)
		var off := Vector3(0, 0, WIDE * z)
		var corner := Vector3(wall.x, top.y - 0.005, AT.z) + off
		for n: Vector3 in [Vector3.BACK, Vector3.FORWARD]:
			SightingStation._tri(sheet, near + off, near + off + Vector3(0, -0.050, 0), foot + off, n, n, n)
			SightingStation._tri(sheet, near + off, foot + off, corner, n, n, n)
		_kit.add("deep", sheet.commit(), Transform3D.IDENTITY)
	for z: float in [-0.075, 0.0, 0.075]:
		_screw("zinc", near + Vector3(-0.004 * side, -0.028, z), into, 0.0070)
		var slope := (foot - near - Vector3(0, -0.049, 0)).cross(Vector3.BACK).normalized()
		slope *= signf(slope.dot(into))
		_screw("zinc", foot.lerp(near + Vector3(0, -0.049, 0), 0.22) + slope * 0.004 + Vector3(0, 0, z), slope, 0.0070)
	# White cables from the sight to the control box and down behind the seat.
	var low := top + Vector3(-0.055 * side, 0.030, 0.0)
	_loom([low + Vector3(0, 0, 0.075), top + Vector3(-0.12 * side, -0.05, 0.15), _hull._beside(side, top.y - 0.16, AT.z + 0.34, -0.060), _hull._beside(side, -0.20, AT.z + 0.58, -0.055), _hull._beside(side, -0.12, AT.z + 0.64, -0.055)], 4, 0.0050)
	_loom([low + Vector3(0, 0, -0.075), top + Vector3(-0.11 * side, -0.08, -0.13), _hull._beside(side, top.y - 0.25, AT.z - 0.17, -0.060), _hull._beside(side, HullB29.AFT + 0.34, AT.z - 0.24, -0.050), _hull._beside(side, HullB29.AFT + 0.12, AT.z - 0.26, -0.060)], 3, 0.0050)


## The box beside each window that says which turrets the gunner has.
func _add_control_box(side: float) -> void:
	var box := _hung(side, 0.02, HullB29.BLISTER.z + 0.66, 0.050)
	_case("panel", box, Vector3(0.250, 0.300, 0.075), 0.008)
	var face := box * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.0385))
	_panel(face, Vector2(0.240, 0.290), [[0.070, "ddd"], [0.012, "lsls"], [-0.036, "ssss"], [-0.090, "krk"]])
	_words("TURRET CONTROL", face * Transform3D(Basis.IDENTITY, Vector3(0, 0.122, 0.0012)), 0.013, Color(0.72, 0.71, 0.64))
	_words("GUNS    CAMERA    COMPUTER", face * Transform3D(Basis.IDENTITY, Vector3(0, -0.012, 0.0012)), 0.0068, Color(0.72, 0.71, 0.64))
	_loom([box * Vector3(0.03, 0.15, 0.0), box * Vector3(0.05, 0.28, -0.015), _hull.skin(HullB29.BLISTER.z + 0.72, deg_to_rad(62.0 * side), 0.03), _hull.skin(HullB29.BLISTER.z + 0.70, deg_to_rad(50.0 * side), 0.035)], 5)
	# Air and interphone on the other side of the window.
	var air := _hung(side, 0.10, HullB29.BLISTER.z - 0.60, 0.035)
	_case("leaf", air, Vector3(0.115, 0.165, 0.060), 0.008)
	_dial(air, Vector3(-0.0, 0.040, 0.030), 0.024, 0.65)
	_knob(air, Vector3(0.0, -0.035, 0.030), 0.014, 0.5)
	_hose_run("rubber", [air * Vector3(0, -0.08, 0.01), air * Vector3(0.01, -0.22, 0.02), air * Vector3(0.03 * side, -0.36, 0.05), air * Vector3(0.09 * side, -0.30, 0.07), air * Vector3(0.10 * side, -0.16, 0.05)], 0.0110, 30)


## The black box on the floor between the two blisters. Its three switches say which
## of them comes first on the front belly turret, the rear one and the tail guns.
func _add_switch_box() -> void:
	const WHITE := Color(0.74, 0.73, 0.68)
	const HALF := 0.130
	var face := HullB29.SWITCH_BOX
	var side := Transform3D(Basis(Vector3.BACK, Vector3.UP, Vector3.LEFT), Vector3.ZERO)
	var line := PackedVector2Array([Vector2(1.990, AFT), Vector2(2.258, AFT), Vector2(2.258, -0.614), Vector2(2.131, -0.364), Vector2(1.990, -0.364)])
	SightingStation._slab(_kit, "panel", line, -HALF, HALF, 0.006, side)
	for x: float in [-1.0, 1.0]:              # hinges and screws on its sides
		_kit.box("brass", Vector3((HALF + 0.002) * x, -0.50, 2.090), Vector3(0.004, 0.085, 0.014))
		for y: float in [-0.94, -0.70, -0.535, -0.465]:
			for z: float in [2.030, 2.215] if y < -0.6 else [2.074, 2.106]:
				_screw("zinc", Vector3((HALF + 0.001) * x, y, z), Vector3(x, 0, 0), 0.0065)
	# The plate, with a white line round it.
	_kit.box("black", face * Vector3(0, 0, 0.0035), Vector3(0.156, 0.226, 0.003), face.basis)
	for x: float in [-1.0, 1.0]:
		_kit.box("white", face * Vector3(0.0755 * x, 0, 0.0052), Vector3(0.0028, 0.222, 0.0006), face.basis)
		_kit.box("white", face * Vector3(0, 0.1105 * x, 0.0052), Vector3(0.1535, 0.0028, 0.0006), face.basis)
		for y: float in [-0.098, 0.098]:
			_screw("zinc", face * Vector3(0.064 * x, y, 0.005), face.basis.z, 0.0055)
		var upright := face * Transform3D(Basis(Vector3.BACK, PI * 0.5 * -x), Vector3(0.066 * x, 0.012, 0.0056))
		_words("LEFT BLISTER" if x < 0.0 else "RIGHT BLISTER", upright, 0.0100, WHITE)
	_words("PRIMARY CONTROL", face * Transform3D(Basis.IDENTITY, Vector3(0, -0.094, 0.0056)), 0.0105, WHITE)
	var names := {"lower_front": "FORWARD TURRET", "lower_back": "REAR TURRET", "tail": "TAIL MOUNT"}
	for turret: String in names:
		var at: Vector3 = face.affine_inverse() * _hull.switch_at(turret)
		_words(names[turret], face * Transform3D(Basis.IDENTITY, at + Vector3(0, 0.0235, 0.0056)), 0.0098, WHITE)
		_kit.tube("zinc", face * (at + Vector3(0, 0, 0.005)), face * (at + Vector3(0, 0, 0.0085)), 0.0100, -1.0, 6)
		_kit.tube("zinc", face * (at + Vector3(0, 0, 0.0085)), face * (at + Vector3(0, 0, 0.0145)), 0.0064, -1.0, 16)
		for x: float in [-0.037, 0.037]:
			_screw("zinc", face * (at + Vector3(x, 0, 0.005)), face.basis.z, 0.0042)
		var mount := Node3D.new()
		mount.transform = face * Transform3D(Basis.IDENTITY, at + Vector3(0, 0, 0.012))
		_hull.add_child(mount)
		var lever := Node3D.new()
		mount.add_child(lever)
		var kit := MeshKit.new()
		kit.material("zinc", _paints.zinc)
		kit.tube("zinc", Vector3.ZERO, Vector3(0, 0, 0.022), 0.0030, 0.0050, 14)
		kit.ball("zinc", Vector3(0, 0, 0.0225), Vector3.ONE * 0.0108)
		kit.finish(lever)
		levers[turret] = lever
	# A thick cable into the floor.
	_hose_run("rubber", [Vector3(-HALF, -0.86, 2.08), Vector3(-HALF - 0.05, -0.87, 2.08), Vector3(-HALF - 0.085, -0.93, 2.09), Vector3(-HALF - 0.09, AFT, 2.09)], 0.0130, 20)


# --- the computers ------------------------------------------------------------------------------

## A green rack against the wall with the black machines that worked out how far ahead to aim.
func _add_computers(side: float) -> void:
	const FROM := 0.52
	const TO := 1.22
	for shelf in 2:
		var y := AFT + 0.055 + shelf * 0.330
		var far := absf(_hull._beside(side, y - 0.03, FROM, -0.03).x)
		var near := 1.045
		_case("leaf", Transform3D(Basis.IDENTITY, Vector3((far + near) * 0.5 * side, y - 0.008, (FROM + TO) * 0.5)), Vector3(far - near, 0.014, TO - FROM), 0.004)
		_kit.box("leaf", Vector3(near * side, y + 0.008, (FROM + TO) * 0.5), Vector3(0.006, 0.040, TO - FROM))
		var r := 0.098 if shelf == 0 else 0.108
		for i in 3:
			var at := Vector3((near + 0.030) * side, y + r + 0.004, FROM + 0.13 + i * 0.222)
			var out := Vector3(-side, 0, 0)
			var place := Transform3D(MeshKit.aim(out), at)
			_lathe(_kit, "black", [Vector2(0.0, -0.20), Vector2(r * 0.96, -0.20), Vector2(r * 0.96, -0.010), Vector2(r, -0.006), Vector2(r, 0.010), Vector2(r * 0.93, 0.018), Vector2(r * 0.60, 0.024), Vector2(r * 0.58, 0.036), Vector2(0.0, 0.040)], place, 36)
			for k in 8:
				var a := k * TAU / 8.0
				_screw("zinc", place * Vector3(cos(a) * r * 0.80, 0.020, sin(a) * r * 0.80), out, 0.0060)
			_kit.tube("zinc", place * Vector3(0, 0.038, 0), place * Vector3(0, 0.052, 0), 0.016, -1.0, 14)
			_kit.bar("zinc", at + Vector3(0.05 * side, r + 0.002, -0.05), at + Vector3(0.05 * side, r + 0.002, 0.05), 0.030, 0.004, Vector3.UP)
			if i < 2:
				_hose_run("wire", [at + out * 0.050, at + out * 0.085 + Vector3(0, 0.02, 0.05), at + out * 0.085 + Vector3(0, 0.02, 0.17), at + out * 0.050 + Vector3(0, 0, 0.222)], 0.0060, 16)
	for z: float in [FROM, TO]:
		_kit.bar("leaf", Vector3(1.045 * side, AFT, z), Vector3(1.045 * side, AFT + 0.66, z), 0.026, 0.026, Vector3.FORWARD)
		var high := _hull._beside(side, AFT + 0.65, z, -0.02)
		_kit.bar("leaf", Vector3(1.045 * side, AFT + 0.65, z), high, 0.026, 0.026, Vector3.UP)
	_kit.bar("leaf", Vector3(1.045 * side, AFT + 0.65, FROM), Vector3(1.045 * side, AFT + 0.65, TO), 0.026, 0.026, Vector3.UP)


# --- the radar operator ----------------------------------------------------------------------------

func _add_radar() -> void:
	_crew_chair(Vector3(-0.62, AFT, 3.62), 0.0, 0.52, false)
	const FACE := 3.040
	var foot := Vector3(-0.780, AFT, FACE)
	# The table and its frame.
	var wall := _wall(-1.0, AFT + 0.74, FACE + 0.05, 0.03).x
	_shelf_top("armor", Vector3((wall - 0.44) * 0.5, AFT + 0.745, FACE + 0.055), Vector2(-0.44 - wall, 0.36))
	for x: float in [-0.475, -1.09]:
		_kit.bar("leaf", Vector3(x, AFT, FACE - 0.29), Vector3(x, 0.46, FACE - 0.29), 0.030, 0.030, Vector3.FORWARD)
		_kit.bar("leaf", Vector3(x, AFT, FACE - 0.012), Vector3(x, 0.46, FACE - 0.012), 0.030, 0.030, Vector3.FORWARD)
		_kit.tube("leaf", Vector3(x, AFT, FACE + 0.20), Vector3(x, AFT + 0.735, FACE + 0.20), 0.014, -1.0, 12)
		for y: float in [AFT + 0.10, 0.455]:
			_kit.bar("leaf", Vector3(x, y, FACE - 0.29), Vector3(x, y, FACE), 0.024, 0.024, Vector3.UP)
	# The scope in the middle, under a hood, with its tuning panel beside it.
	var scope := Transform3D(Basis.IDENTITY, Vector3(-0.690, -0.045, FACE))
	_case("panel", scope * Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.130)), Vector3(0.390, 0.380, 0.260), 0.010)
	_panel(scope * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.004)), Vector2(0.385, 0.375), [[-0.140, "kkkkk"], [0.155, "ls   sl"]])
	var tube := scope * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.022, 0.004))
	_lathe(_kit, "black", [Vector2(0.100, 0.0), Vector2(0.128, 0.0), Vector2(0.128, 0.010), Vector2(0.116, 0.016), Vector2(0.110, 0.075), Vector2(0.103, 0.075), Vector2(0.103, 0.004)], tube, 48)
	_kit.tube("scope", tube * Vector3(0, 0.004, 0), tube * Vector3(0, 0.0065, 0), 0.103, -1.0, 48)
	for r: float in [0.033, 0.066, 0.097]:
		var ring := PackedVector3Array()
		for i in 48:
			ring.append(tube * Vector3(cos(i * TAU / 48.0) * r, 0.0072, sin(i * TAU / 48.0) * r))
		_kit.hose("trace", ring, 0.0007, 4, true)
	_kit.tube("trace", tube * Vector3(0, 0.0074, 0), tube * Vector3(0.060, 0.0074, -0.076), 0.0011, -1.0, 5)
	for spot: Array in [[0.030, -0.058, 0.006], [0.044, -0.050, 0.004], [-0.052, 0.030, 0.007], [-0.062, 0.018, 0.004], [-0.020, 0.074, 0.005], [0.071, 0.032, 0.004]]:
		_kit.tube("trace", tube * Vector3(spot[0], 0.0068, spot[1]), tube * Vector3(spot[0], 0.0078, spot[1]), spot[2], -1.0, 10)
	_words("RADAR SET  AN/APQ-13", scope * Transform3D(Basis.IDENTITY, Vector3(0, -0.108, 0.0052)), 0.010, Color(0.72, 0.71, 0.64))
	_panel(Transform3D(Basis.IDENTITY, Vector3(-0.995, -0.045, FACE)), Vector2(0.195, 0.375), [[0.130, "DD"], [0.045, "kkk"], [-0.010, "llll"], [-0.060, "ssss"], [-0.125, "K"]])
	_case("panel", Transform3D(Basis.IDENTITY, Vector3(-0.995, -0.045, FACE - 0.150)), Vector3(0.190, 0.370, 0.260), 0.008)
	# More sets above and below it.
	_kit.box("leaf", Vector3(-0.785, 0.170, FACE - 0.145), Vector3(0.62, 0.010, 0.29))
	_black_box(Transform3D(Basis.IDENTITY, Vector3(-0.640, 0.270, FACE - 0.130)), Vector3(0.290, 0.185, 0.250), "RANGE\nUNIT")
	_command_set(Transform3D(Basis.IDENTITY, Vector3(-0.905, 0.268, FACE - 0.130)), Vector3(0.190, 0.180, 0.250), 0.62)
	_kit.box("leaf", Vector3(-0.785, AFT + 0.105, FACE - 0.145), Vector3(0.62, 0.010, 0.29))
	_black_box(Transform3D(Basis.IDENTITY, Vector3(-0.785, AFT + 0.305, FACE - 0.145)), Vector3(0.560, 0.380, 0.270), "MODULATOR")
	_loom([Vector3(-0.60, 0.36, FACE - 0.20), Vector3(-0.70, 0.52, FACE - 0.18), _hull.skin(FACE - 0.12, deg_to_rad(-58.0), 0.035), _hull.skin(FACE - 0.05, deg_to_rad(-50.0), 0.035)], 7)
	for i in 4:
		_hose_run("rubber", [Vector3(-0.56 - i * 0.14, -0.20, FACE - 0.275), Vector3(-0.55 - i * 0.13, -0.32, FACE - 0.31), Vector3(-0.58 - i * 0.12, AFT + 0.52, FACE - 0.285)], 0.0085, 14)
	var pad := Transform3D(Basis(Vector3.UP, -0.10), Vector3(-0.700, AFT + 0.750, FACE + 0.140))
	_kit.box("white", pad.origin, Vector3(0.200, 0.004, 0.130), pad.basis)
	_words("TARGET RUN  240 KTS\nDRIFT 4 L", pad * Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 0.0026, 0)), 0.0125, Color(0.14, 0.16, 0.30))


## Black boxes on a green shelf over the bunks, and thin control cables along both walls.
func _add_shelf() -> void:
	var y := 0.500
	var wall := _wall(1.0, y, 3.4, 0.03).x
	_case("leaf", Transform3D(Basis.IDENTITY, Vector3(wall - 0.130, y, 3.42)), Vector3(0.260, 0.012, 1.20), 0.004)
	for z: float in [2.90, 3.42, 3.94]:
		_kit.bar("leaf", Vector3(wall - 0.25, y - 0.008, z), Vector3(_wall(1.0, y - 0.20, z, 0.02).x, y - 0.20, z), 0.022, 0.006, Vector3.BACK)
	var out := Basis(Vector3.UP, -PI * 0.5)
	for i in 3:
		_black_box(Transform3D(out, Vector3(wall - 0.160, y + 0.080, 3.010 + i * 0.330)), Vector3(0.290, 0.145, 0.180), ["RECT.", "INDICATOR\nAMPLIFIER", "SYNCHRO"][i])
	for side: float in [-1.0, 1.0]:
		for i in 3:
			var a := deg_to_rad((24.0 + i * 1.5) * side)
			_kit.tube("bright", _hull.skin(MID + 0.02, a, 0.045), _hull.skin(BACK - 0.02, a, 0.045), 0.0022, -1.0, 5)
