class_name B29Bays
extends B29Shapes
## The B-29's two bomb bays, after a walk through a preserved one: tall rack beams with
## shackles and red tags, a deep pierced keel under the catwalk, frames and stringers,
## the crawl tunnel overhead as a ribbed drum, control cables in their pulleys, and the
## round doors in the pressure walls, with a window to see the bombs.

const FRONT := HullB29.FRONT_WALL
const MID := HullB29.AFT_WALL
const WALK := -1.02                  # the catwalk
const SHALLOW: Array[Vector2] = [Vector2(-0.026, 0.002), Vector2(-0.026, 0.0045), Vector2(-0.010, 0.005), Vector2(-0.008, 0.024), Vector2(-0.005, 0.027),
	Vector2(0.011, 0.027), Vector2(0.014, 0.024), Vector2(0.014, 0.021), Vector2(-0.005, 0.021), Vector2(-0.006, 0.005), Vector2(-0.006, 0.002)]


func build() -> void:
	_use_paints()
	for bay: float in HullB29.BAYS:
		_add_frames(bay)
		_door_works(bay)
		_add_light(bay)
	_add_keel(HullB29.WING[0], HullB29.WING[1])
	_add_wing_box()
	_add_tunnel()
	_add_cables()
	_finish("bomb_bays", 0.0)
	_add_doors()


## What has to come out of the front bay when a Pumpkin hangs there.
func build_front() -> Node3D:
	_use_paints()
	_add_racks(HullB29.BAYS[0])
	_add_keel(FRONT + 0.02, HullB29.WING[0])
	_add_air(0)
	return _finish("front_racks", 0.0)


## What has to come out of the rear bay for a Goblin.
func build_back() -> Node3D:
	_use_paints()
	_add_racks(HullB29.BAYS[1])
	_add_keel(HullB29.WING[1], MID - 0.02)
	return _finish("back_racks", 0.0)


## The single great hook, and the arms that steady the bomb.
func build_hook() -> Node3D:
	_use_paints()
	var z: float = HullB29.BAYS[0]
	var top: float = Bombs.KINDS[8].alone + Bombs.KINDS[8].wide * 0.5
	for side: float in [-1.0, 1.0]:
		_case("primer", Transform3D(Basis.IDENTITY, Vector3(0.115 * side, 0.235, z)), Vector3(0.060, 0.090, 2.84), 0.008)
		for end: float in [-0.62, 0.42]:
			var foot := Vector3(0.36 * side, top - 0.108, z + end)
			_kit.tube("steel", Vector3(0.120 * side, 0.205, z + end * 0.80), foot + Vector3(0, 0.024, 0), 0.0165, -1.0, 16)
			_kit.tube("zinc", foot + Vector3(-0.012 * side, 0.030, 0), foot, 0.040, -1.0, 24)
	_case("steel", Transform3D(Basis.IDENTITY, Vector3(0, 0.200, z - 0.46)), Vector3(0.200, 0.110, 0.300), 0.010)
	_kit.bar("steel", Vector3(0, 0.160, z - 0.47), Vector3(0, top + 0.012, z - 0.47), 0.080, 0.024, Vector3.RIGHT)
	_hose_run("wire", [Vector3(0.05, 0.19, z - 0.34), Vector3(0.09, 0.13, z - 0.20), Vector3(0.05, top + 0.02, z - 0.10)], 0.007, 16)
	return _finish("pumpkin_hook", 0.0)


func _add_racks(bay: float) -> void:
	for side: float in [-1.0, 1.0]:
		for end: float in [-1.05, 1.05]:
			_rack(side, bay + end)
		for row in 4:
			_rail(side, -1.09 + row * 0.44, bay)


## Bottles of air for the turrets and the brakes, against the wing.
func _add_air(which: int) -> void:
	var way := -1.0 if which == 0 else 1.0
	var face: float = (HullB29.BAYS[0] + HullB29.BAY_LONG * 0.5 + 0.04 if which == 0 else HullB29.BAYS[1] - HullB29.BAY_LONG * 0.5 - 0.04) + 0.016 * way
	for x: float in [-0.200, 0.200]:
		_bottle(Vector3(x, -0.55 + 0.055, face + 0.105 * way), Vector3.UP, 0.560, 0.092)
		for y: float in [-0.55 + 0.20, -0.55 + 0.46]:
			_kit.box("leaf", Vector3(x, y, face + 0.020 * way), Vector3(0.220, 0.034, 0.030))


func _clear_of(z: float, a: float) -> float:
	if _hull.is_door(_hull.skin(z, a)):
		return -1.0
	return (absf(a) - 0.42) * 1.45           # the tunnel lies against the roof


func _add_frames(bay: float) -> void:
	for i in 7:
		var z := bay + (i - 3) * 0.465
		for run in _runs(z, 0.03):
			_frame_rib(z, run, SHALLOW, 0.0)
	for degrees in range(-140, 141, 14):
		var a := deg_to_rad(degrees)
		if _clear_of(bay, a) < 0.05:
			continue
		var run := PackedFloat32Array()
		for i in 25:
			run.append(lerpf(bay - 1.43, bay + 1.43, i / 24.0))
		_stringer(a, run)


## One of the tall beams the bombs hang on, with its hooks, shackles and tags.
func _rack(side: float, z: float) -> void:
	const TALL := Vector2(-1.52, 0.80)
	const WIDE := 0.300
	var x := 0.436 * side
	var outline: Array[PackedVector3Array] = []
	for step: Array in [[-WIDE * 0.5, 0.016], [-WIDE * 0.5, -0.004], [-WIDE * 0.5 + 0.005, -0.008], [WIDE * 0.5 - 0.005, -0.008], [WIDE * 0.5, -0.004], [WIDE * 0.5, 0.016]]:
		outline.append(PackedVector3Array([Vector3(x + float(step[1]) * side, TALL.x, z + float(step[0])), Vector3(x + float(step[1]) * side, TALL.y, z + float(step[0]))]))
	_folded(_kit, "primer", outline, Vector3(-side, 0, 0), 2)
	outline.reverse()
	_folded(_kit, "primer", outline, Vector3(side, 0, 0), 2)
	var into := Vector3(-side, 0, 0)          # towards the catwalk
	var face := x - 0.008 * side
	for off: float in [-0.052, 0.052]:          # stiffening ribs along it
		_kit.box("primer", Vector3(face - 0.006 * side, (TALL.x + TALL.y) * 0.5, z + off), Vector3(0.012, TALL.y - TALL.x - 0.04, 0.012))
	var steps := int((TALL.y - TALL.x) / 0.080)
	for i in steps:
		var y := TALL.x + 0.05 + i * 0.080
		for edge: float in [-1.0, 1.0]:
			var at := Vector3(face, y, z + edge * (WIDE * 0.5 - 0.018))
			_kit.box("zinc", at + into * 0.005, Vector3(0.010, 0.030, 0.020))
			if i % 2 == 0:
				_kit.tube("steel", at + into * 0.010 + Vector3(0, 0.010, 0), at + into * 0.022 - Vector3(0, 0.004, 0), 0.0045, -1.0, 8)
			else:
				_rivet(_kit, "rivets_zinc", at + into * 0.010, into, 0.0060)
		_rivet(_kit, "rivets_leaf", Vector3(face, y + 0.04, z - 0.085), into, 0.0055)
		_rivet(_kit, "rivets_leaf", Vector3(face, y + 0.04, z + 0.085), into, 0.0055)
	for row in 4:                                # the release units, one for every layer of bombs
		var y := -1.09 + row * 0.44 + 0.13
		_case("zinc", Transform3D(Basis.IDENTITY, Vector3(face - 0.022 * side, y, z)), Vector3(0.040, 0.150, 0.078), 0.005)
		_kit.box("steel", Vector3(face - 0.043 * side, y - 0.035, z), Vector3(0.004, 0.060, 0.050))
		_kit.tube("steel", Vector3(face - 0.040 * side, y + 0.040, z), Vector3(face - 0.056 * side, y + 0.040, z), 0.014, -1.0, 16)
		_kit.bar("steel", Vector3(face - 0.054 * side, y + 0.040, z), Vector3(face - 0.054 * side, y + 0.075, z + 0.040), 0.010, 0.004, into)
		for hook: float in [-0.030, 0.030]:      # the claws reach round the beam
			_kit.box("steel", Vector3(x + 0.018 * side, y - 0.075, z + hook), Vector3(0.024, 0.030, 0.010))
		if (row + int(z * 3.0)) % 2 == 0:
			var pin := Vector3(face - 0.048 * side, y - 0.060, z + 0.028)
			_kit.tube("wire", pin, pin - Vector3(0, 0.055, 0), 0.0012, -1.0, 5)
			_kit.box("tag", pin - Vector3(0, 0.115, 0), Vector3(0.0018, 0.120, 0.026), Basis(Vector3.UP, 0.25) * Basis(Vector3.RIGHT, 0.08))
	_hose_run("wire", [Vector3(face - 0.012 * side, 0.74, z - 0.030), Vector3(face - 0.014 * side, 0.2, z - 0.034), Vector3(face - 0.012 * side, -0.5, z - 0.028), Vector3(face - 0.012 * side, -1.05, z - 0.032)], 0.0045, 20)
	# Struts out to the hull above, and its foot on the keel.
	var high := _hull._beside(side, TALL.y - 0.02, z, -0.015)
	_kit.bar("primer", Vector3(x, TALL.y - 0.02, z), high, 0.050, 0.020, Vector3.UP)
	_kit.bar("primer", Vector3(x, TALL.x + 0.04, z), Vector3(0.150 * side, -1.32, z), 0.050, 0.018, Vector3.BACK)


## The rails that steady the bombs between two beams.
func _rail(side: float, y: float, bay: float) -> void:
	var rows: Array[PackedVector3Array] = []
	for step: Vector2 in [Vector2(0.514, -0.026), Vector2(0.514, -0.022), Vector2(0.476, -0.022), Vector2(0.472, -0.018), Vector2(0.472, 0.018), Vector2(0.476, 0.022), Vector2(0.514, 0.022), Vector2(0.514, 0.026)]:
		rows.append(PackedVector3Array([Vector3(step.x * side, y + step.y, bay - 1.20), Vector3(step.x * side, y + step.y, bay + 1.20)]))
	_folded(_kit, "primer", rows, Vector3(-side, 0, 0), 3)
	rows.reverse()
	_folded(_kit, "primer", rows, Vector3(side, 0, 0), 3)
	for i in 10:
		_kit.tube("hole", Vector3(0.4710 * side, y, bay - 0.86 + i * 0.191), Vector3(0.4735 * side, y, bay - 0.86 + i * 0.191), 0.011, -1.0, 14)


## Ribs and hinges on the inside of the bay doors. They move with the doors.
func _door_works(bay: float) -> void:
	for side: float in [-1.0, 1.0]:
		var hinge := _hull.skin(bay, side * (PI - HullB29.BAY_WIDE))
		var pivot := Node3D.new()
		pivot.position = hinge
		_hull.add_child(pivot)
		var own := _kit
		_kit = MeshKit.new()
		_kit.material("leaf", _paints.leaf)
		_kit.material("bright", _paints.bright)
		for i in 9:
			var z := bay + (i - 4) * 0.345
			var line := PackedVector3Array()
			for k in 9:
				line.append(_hull.skin(z, side * (PI - lerpf(0.030, HullB29.BAY_WIDE - 0.015, k / 8.0)), 0.021) - hinge)
			for k in 8:
				var along := (line[k + 1] - line[k]).normalized()
				_kit.bar("leaf", line[k] - along * 0.002, line[k + 1] + along * 0.002, 0.030, 0.016, along.cross(Vector3.BACK))
		for a: float in [0.03, 0.27, HullB29.BAY_WIDE - 0.02]:
			_kit.bar("leaf", _hull.skin(bay - 1.43, side * (PI - a), 0.022) - hinge, _hull.skin(bay + 1.43, side * (PI - a), 0.022) - hinge, 0.026, 0.018, Vector3.UP)
		_kit.tube("bright", Vector3(-0.030 * side, 0.040, -1.36), Vector3(-0.030 * side, 0.040, 1.36), 0.0095, -1.0, 14)
		_kit.finish(pivot)
		_kit = own
		for part: MeshInstance3D in pivot.get_children():
			part.layers = 1 | Hull.OUTSIDE_LAYER
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_hull._bay_doors.append([pivot, side, true])


## Two deep beams with large round holes carry the catwalk through both bays.
func _add_keel(from: float, to: float) -> void:
	var mid := (from + to) * 0.5
	var many := roundi((to - from) / 0.60)
	_case("primer", Transform3D(Basis.IDENTITY, Vector3(0, WALK, mid)), Vector3(0.360, 0.026, to - from), 0.006)
	for i in many:
		var z := lerpf(from, to, (i + 0.5) / many)
		_kit.box("rubber", Vector3(0, WALK + 0.0145, z), Vector3(0.270, 0.004, (to - from) / many - 0.03))
	for side: float in [-1.0, 1.0]:
		var x := 0.150 * side
		for face: float in [-1.0, 1.0]:
			var web: Array[PackedVector3Array] = []
			for step: Vector2 in [Vector2(0.034, WALK - 0.013), Vector2(0.004, WALK - 0.017), Vector2(0.002, WALK - 0.022), Vector2(0.002, WALK - 0.330), Vector2(0.004, WALK - 0.335), Vector2(0.034, WALK - 0.339)]:
				web.append(PackedVector3Array([Vector3(x + step.x * face, step.y, from), Vector3(x + step.x * face, step.y, to)]))
			_folded(_kit, "primer", web, Vector3(face, 0, 0), 2)
			for i in int((to - from) / 0.30):
				var at := Vector3(x + 0.0022 * face, WALK - 0.176, from + 0.16 + i * 0.30)
				_kit.tube("hole", at, at + Vector3(0.0006 * face, 0, 0), 0.092, -1.0, 32)
				var rim := PackedVector3Array()
				for k in 32:
					rim.append(at + Vector3(0, cos(k * TAU / 32.0), sin(k * TAU / 32.0)) * 0.096)
				_kit.hose("primer", rim, 0.0055, 8, true)
				for y: float in [WALK - 0.040, WALK - 0.312]:
					for off: float in [-0.10, 0.0, 0.10]:
						_rivet(_kit, "rivets_leaf", Vector3(x + 0.002 * face, y, at.z + off), Vector3(face, 0, 0), 0.0052)
			_kit.box("primer", Vector3(x + 0.036 * face, WALK - 0.334, mid), Vector3(0.004, 0.014, to - from))
	# What ties the two together.
	for i in many + 1:
		_kit.box("primer", Vector3(0, WALK - 0.32, lerpf(from + 0.03, to - 0.03, i / float(many))), Vector3(0.300, 0.030, 0.024))


## The wing runs through the body between the two bays.
func _add_wing_box() -> void:
	var ends := [HullB29.BAYS[0] + HullB29.BAY_LONG * 0.5 + 0.04, HullB29.BAYS[1] - HullB29.BAY_LONG * 0.5 - 0.04]
	const LOW := -0.55
	const HIGH := 0.31
	for which in 2:
		var z: float = ends[which]
		var way := -1.0 if which == 0 else 1.0
		var face := z + 0.016 * way
		_kit.box("leaf_wall", Vector3(0, (LOW + HIGH) * 0.5, z), Vector3(2.70, HIGH - LOW, 0.030))
		for y: float in [LOW + 0.03, HIGH - 0.03]:
			_kit.box("leaf", Vector3(0, y, face + 0.010 * way), Vector3(2.60, 0.055, 0.020))
			for i in 44:
				_rivet(_kit, "rivets_leaf", Vector3(-1.27 + i * 0.059, y, face + 0.020 * way), Vector3(0, 0, way), 0.0062)
		for x: float in [-1.12, -0.86, -0.60, -0.34, 0.34, 0.60, 0.86, 1.12]:
			_channel(Vector3(x, LOW + 0.06, face), Vector3(x, HIGH - 0.06, face), way, "leaf")
		if which == 1:
			_add_air(1)
		_loom([Vector3(-0.32, HIGH - 0.02, face + 0.03 * way), Vector3(0.0, HIGH - 0.075, face + 0.045 * way), Vector3(0.32, HIGH - 0.03, face + 0.03 * way), Vector3(0.42, HIGH + 0.06, face + 0.02 * way)], 5)
		for y: float in [LOW + 0.24, LOW + 0.36]:
			_hose_run("bright", [Vector3(-0.44, y, face + 0.024 * way), Vector3(-0.05, y, face + 0.024 * way), Vector3(0.05, y - 0.02, face + 0.024 * way), Vector3(0.44, y - 0.02, face + 0.024 * way)], 0.0065, 16)
	# Its underside, over the catwalk.
	_kit.box("leaf_wall", Vector3(0, LOW, (float(ends[0]) + float(ends[1])) * 0.5), Vector3(2.60, 0.012, float(ends[1]) - float(ends[0])))


## Hoops round the outside of the tunnel, a seam under it, and the wires it carries.
func _add_tunnel() -> void:
	const R := 0.452
	var many := roundi((MID - FRONT) / 0.392)
	for i in range(1, many):
		var z := lerpf(FRONT, MID, i / float(many))
		var rows: Array[PackedVector3Array] = []
		for step: Vector2 in [Vector2(-0.020, 0.0), Vector2(-0.018, 0.012), Vector2(0.018, 0.012), Vector2(0.020, 0.0)]:
			var row := PackedVector3Array()
			for k in 41:
				var a := lerpf(0.62, TAU - 0.62, k / 40.0)
				row.append(Vector3(sin(a) * (R + step.y), HullB29.TUNNEL + cos(a) * (R + step.y), z + step.x))
			rows.append(row)
		_folded(_kit, "leaf", rows, Vector3(0, 1, 0), 1)
		for k in range(1, 40, 2):
			var a := lerpf(0.62, TAU - 0.62, k / 40.0)
			_rivet(_kit, "rivets_leaf", Vector3(sin(a) * (R + 0.012), HullB29.TUNNEL + cos(a) * (R + 0.012), z), Vector3(sin(a), cos(a), 0), 0.0048)
	for side: float in [-1.0, 1.0]:
		for k in 5:
			var a := PI - (0.52 + k * 0.030) * side
			var line := PackedVector3Array()
			var z := FRONT + 0.02
			while z < MID:
				line.append(Vector3(sin(a) * (R + 0.022), HullB29.TUNNEL + cos(a) * (R + 0.022) - 0.0012 * sin(z * 8.0 + k), z))
				z += 0.13
			_kit.hose("wire", line, 0.0056, 6)
		for i in many * 2:
			var z := FRONT + 0.10 + i * (MID - FRONT) / (many * 2.0)
			var a := PI - 0.58 * side
			_kit.box("black", Vector3(sin(a) * (R + 0.020), HullB29.TUNNEL + cos(a) * (R + 0.020), z), Vector3(0.086, 0.020, 0.018), Basis(Vector3.BACK, 0.58 * side))


## The control cables run past the bombs on both sides, over pulleys.
func _add_cables() -> void:
	for side: float in [-1.0, 1.0]:
		for i in 4:
			var at := Vector3((0.250 + i * 0.034) * side, 0.165 + i * 0.026, 0)
			_kit.tube("bright", at + Vector3(0, 0, FRONT + 0.02), at + Vector3(0, 0, MID - 0.02), 0.0024, -1.0, 5)
		for z: float in [FRONT + 0.16, HullB29.BAYS[0], HullB29.BAYS[0] + 1.30, HullB29.BAYS[1] - 1.30, HullB29.BAYS[1], MID - 0.16]:
			var from := Vector3(0.225 * side, 0.146, z)
			var to := Vector3(0.375 * side, 0.262, z)
			_kit.bar("leaf", from, to, 0.012, 0.030, Vector3.BACK)
			_kit.bar("leaf", to, Vector3(0.405 * side, 0.485, z), 0.014, 0.024, Vector3.BACK)
			_kit.bar("leaf", from, Vector3(0.190 * side, 0.345, z), 0.014, 0.024, Vector3.BACK)
			for i in 4:
				var hub := Vector3((0.250 + i * 0.034) * side, 0.165 + i * 0.026 - 0.024, z)
				_kit.tube("black", hub - Vector3(0.0055, 0, 0), hub + Vector3(0.0055, 0, 0), 0.0235, -1.0, 20)
				_kit.tube("zinc", hub - Vector3(0.0075, 0, 0), hub + Vector3(0.0075, 0, 0), 0.0070, -1.0, 12)
		for z: float in [-8.45, -5.0, -0.70]:        # turnbuckles
			for i in 4:
				var at := Vector3((0.250 + i * 0.034) * side, 0.165 + i * 0.026, z + i * 0.05)
				_kit.tube("zinc", at - Vector3(0, 0, 0.055), at + Vector3(0, 0, 0.055), 0.0052, -1.0, 8)


## A dim lamp under the tunnel in each bay, so the bombs can be checked through the windows.
func _add_light(bay: float) -> void:
	for z: float in [bay - 0.78, bay + 0.78]:
		var place := Transform3D(Basis(Vector3.RIGHT, PI), Vector3(0, HullB29.TUNNEL - 0.462, z))
		_lathe(_kit, "dull", [Vector2(0.0, 0.0), Vector2(0.056, 0.0), Vector2(0.058, 0.022), Vector2(0.052, 0.036), Vector2(0.044, 0.040), Vector2(0.0, 0.036)], place, 28)
		_lathe(_kit, "lens", [Vector2(0.0, 0.034), Vector2(0.041, 0.036), Vector2(0.034, 0.050), Vector2(0.0, 0.057)], place, 24)
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(0, 0.18, z)
		lamp.light_color = Color(1.0, 0.87, 0.70)
		lamp.light_energy = 0.55
		lamp.omni_range = 2.3
		lamp.omni_attenuation = 1.2
		lamp.light_cull_mask = 1 | Hull.SHADED_LAYER
		_hull.add_child(lamp)


## The round doors. Each one turns round its hinge into the cabin.
func _add_doors() -> void:
	for which in 2:
		var faces := 1.0 if which == 0 else -1.0
		var z := FRONT if which == 0 else MID
		var y := (FLOOR if which == 0 else AFT) + B29Shell.LOW
		const WIDE := B29Shell.DOOR + 0.022
		var pivot := Node3D.new()
		pivot.name = "bay_way_%d" % which
		var turn := Basis.IDENTITY if which == 0 else Basis(Vector3.UP, PI)
		pivot.transform = Transform3D(turn, Vector3(0, y, z - 0.046 * faces) + turn * Vector3(-WIDE - 0.045, 0, 0))
		_hull.add_child(pivot)
		var lid := Node3D.new()
		lid.position = Vector3(WIDE + 0.045, 0, 0)
		pivot.add_child(lid)
		var kit := MeshKit.new()
		for key: String in _paints:
			kit.material(key, _paints[key])
		_lid(kit, WIDE, B29Shell.WINDOW)
		# The hinge: two arms across the edge of the lid, on a pin.
		for off: float in [-0.13, 0.13]:
			kit.bar("steel", Vector3(-WIDE - 0.045, off, -0.012), Vector3(-WIDE + 0.090, off, -0.028), 0.038, 0.014, Vector3.FORWARD)
			kit.tube("steel", Vector3(-WIDE - 0.045, off - 0.030, 0.0), Vector3(-WIDE - 0.045, off + 0.030, 0.0), 0.017, -1.0, 16)
		kit.tube("zinc", Vector3(-WIDE - 0.045, -0.20, 0.0), Vector3(-WIDE - 0.045, 0.20, 0.0), 0.0085, -1.0, 12)
		kit.finish(lid)
		for part: MeshInstance3D in lid.get_children():
			if part.name == "pane":
				part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		(_hull as HullB29).ways.append(pivot)
