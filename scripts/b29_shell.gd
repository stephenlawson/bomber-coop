class_name B29Shell
extends B29Shapes
## The B-29's structure, after a walk through a preserved one: cabins lined with
## padded cloth, bundles of white wire, the round doors in the pressure walls, floors,
## the drums of the turrets, and bare green frames where nobody lives.

const FRONT := HullB29.FRONT_WALL
const MID := HullB29.AFT_WALL
const BACK := HullB29.BACK_WALL
const TAIL := HullB29.TAIL_WALL
const DOOR := 0.405                 # how wide the round openings are, from their middle
const LOW := 0.55                   # how high their middle is over the floor
const WINDOW := 0.115


func build() -> void:
	_use_paints()
	_pressure_wall(FRONT, 1.0, FLOOR)
	_pressure_wall(MID, -1.0, AFT)
	_add_frames()
	_add_floors()
	_add_wires()
	_drum(Vector3(0, 1.185, -10.65), Vector3.DOWN, 0.575, 0.090)
	_drum(Vector3(0, 1.185, 3.17), Vector3.DOWN, 0.560, 0.090)
	_add_lamps()
	_finish("shell", 0.0)


func _ground(z: float) -> float:
	return -9.0


func _clear_of(z: float, a: float) -> float:
	var at := _hull.skin(z, a)
	if z < MID and _hull.is_door(at):
		return -1.0
	if z > FRONT and z < MID:            # the tunnel lies against the roof
		return (absf(a) - 0.42) * 1.45
	return Vector3(at.x, at.y + 0.755, at.z - 8.9).length() - 0.52 if at.y < 0.0 else 9.0


# --- the walls that hold the pressure -------------------------------------------------------

## A wall with two round openings: the door below, the tunnel above. faces is 1 if the
## cabin is on the nose side. That side is padded, the other is bare metal.
func _pressure_wall(z: float, faces: float, floor_at: float) -> void:
	var tunnel := Vector3(0, HullB29.TUNNEL, z)
	var door := Vector3(0, floor_at + LOW, z)
	var split := (tunnel.y - HullB29.TUNNEL_WIDE + door.y + DOOR) * 0.5
	for part: Array in [[tunnel, HullB29.TUNNEL_WIDE, 1.0], [door, DOOR, -1.0]]:
		var middle: Vector3 = part[0]
		var edge := _hull._beside(1.0, split, z, -0.004)
		var corner := atan2(edge.x, split - middle.y)
		var angles: Array[float] = [corner, -corner]
		for i in 144:
			angles.append(-PI + i * TAU / 144.0)
		angles.sort()
		var inner := PackedVector3Array()
		var outer := PackedVector3Array()
		for a in angles:
			var way := Vector3(sin(a), cos(a), 0)
			var out: Vector3 = _hull._to_skin(middle, a, z)
			if (out.y - split) * float(part[2]) < 0.0:
				out = middle + way * ((split - middle.y) / way.y)
			inner.append(middle + way * float(part[1]))
			outer.append(out)
		for side: float in [-1.0, 1.0]:
			var padded := side == -faces
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			for i in angles.size():
				var k := (i + 1) % angles.size()
				var points := [inner[i], outer[i], outer[k], inner[i], outer[k], inner[k]]
				for j in 6:
					var p: Vector3 = points[j if side > 0.0 else 5 - j]
					st.set_normal(Vector3(0, 0, side))
					st.set_uv(Vector2(p.x, p.y))
					st.add_vertex(p + Vector3(0, 0, 0.012 * side))
			st.index()
			_kit.add("cloth_wall" if padded else "leaf_wall", st.commit(), Transform3D.IDENTITY)
	var room := Vector3(0, 0, -faces)
	# The riveted ring the door closes on, on both sides, and the padded lip of the tunnel.
	for side: float in [-1.0, 1.0]:
		var turn := Transform3D(Basis(Vector3.RIGHT, PI * 0.5 * side), door + Vector3(0, 0, 0.012 * side))
		_lathe(_kit, "leaf", [Vector2(DOOR - 0.012, -0.012), Vector2(DOOR - 0.012, 0.012), Vector2(DOOR - 0.006, 0.016), Vector2(DOOR + 0.052, 0.010), Vector2(DOOR + 0.056, 0.006), Vector2(DOOR + 0.056, -0.004)], turn, 72)
		for i in 60:
			var a := i * TAU / 60.0
			_rivet(_kit, "rivets_leaf", door + Vector3(cos(a), sin(a), 0) * (DOOR + 0.036) + Vector3(0, 0, 0.0245 * side), Vector3(0, 0, side), 0.0062)
	var lip := PackedVector3Array()
	for i in 72:
		var a := i * TAU / 72.0
		var p := Vector3(sin(a), cos(a), 0) * (HullB29.TUNNEL_WIDE + 0.018)
		lip.append(Vector3(p.x, minf(tunnel.y + p.y, _hull.skin(z, 0.0).y - 0.035), z) + room * 0.022)
	_kit.hose("tape", lip, 0.027, 12, true)
	for i in range(0, 72, 4):
		_screw("zinc", lip[i] + room * 0.026, room, 0.0070)
	_edge_round(z, room)
	_edge_round(z, -room)
	# A strip of tape where the two halves of the padding meet, and up the sides.
	var half := _hull._beside(1.0, split, z, -0.02).x
	for side: float in [-1.0, 1.0]:
		_kit.box("tape", Vector3(side * (half + 0.10) * 0.5, split, z) + room * 0.014, Vector3(half - 0.10, 0.032, 0.006))
	_stiffen(z, -room, door, tunnel, split)
	_wall_things(z, room, door, tunnel)


## An angle along the skin, with its rivets.
func _edge_round(z: float, way: Vector3) -> void:
	var line := PackedVector3Array()
	for i in 96:
		line.append(_hull.skin(z, i * TAU / 96.0 - PI, 0.026) + way * 0.018)
	_kit.hose("leaf" if way.z * (1.0 if z < -4.0 else -1.0) > 0.0 else "tape", line, 0.013, 8, true)


## The bay's side of the wall: channels from the ring out to the skin.
func _stiffen(z: float, way: Vector3, door: Vector3, tunnel: Vector3, split: float) -> void:
	var face := way.z
	for degrees: float in [68.0, 96.0, 124.0, 150.0]:
		for side: float in [-1.0, 1.0]:
			var a := deg_to_rad(degrees) * side
			var out := Vector3(sin(a), cos(a), 0)
			var far := _hull._to_skin(door, a, z)
			_channel(door + out * (DOOR + 0.07) + way * 0.012, far - out * 0.05 + way * 0.012, face, "leaf")
	for side: float in [-1.0, 1.0]:
		var edge := _hull._beside(side, split, z, -0.05)
		_channel(Vector3(0.10 * side, split, z) + way * 0.012, edge + way * 0.012, face, "leaf")


## What hangs on the padded side: handles beside the tunnel, a step, a ladder and a warning.
func _wall_things(z: float, room: Vector3, door: Vector3, tunnel: Vector3) -> void:
	var at := z + room.z * 0.012
	var face := Basis.IDENTITY if room.z > 0.0 else Basis(Vector3.UP, PI)
	for side: float in [-1.0, 1.0]:
		var x := side * (HullB29.TUNNEL_WIDE + 0.085)
		_kit.hose("tag" if side < 0.0 else "zinc", PackedVector3Array([Vector3(x, tunnel.y - 0.20, at), Vector3(x, tunnel.y - 0.20, at + room.z * 0.050), Vector3(x, tunnel.y - 0.19, at + room.z * 0.060),
			Vector3(x, tunnel.y + 0.01, at + room.z * 0.060), Vector3(x, tunnel.y + 0.02, at + room.z * 0.050), Vector3(x, tunnel.y + 0.02, at)]), 0.0095, 10)
		for y: float in [-0.20, 0.02]:
			_kit.tube("zinc", Vector3(x, tunnel.y + y, at), Vector3(x, tunnel.y + y, at + room.z * 0.008), 0.022, -1.0, 16)
	# The plate over the door.
	var sign_ := Transform3D(face, Vector3(0.0, (tunnel.y - HullB29.TUNNEL_WIDE + door.y + DOOR) * 0.5 + 0.002, at + room.z * 0.030))
	_case("leaf", sign_, Vector3(0.360, 0.052, 0.012), 0.004)
	_words("DO NOT STEP ON DOOR\nUSE LADDER", sign_ * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.0075)), 0.0185, Color(0.62, 0.07, 0.05))
	# The ladder, strapped to the wall when nobody needs it.
	if z < -4.0:
		return              # the radios stand there
	var foot := door.y - LOW + 0.02
	var where := 0.655
	for x: float in [-0.12, 0.12]:
		_kit.tube("zinc", Vector3(where + x, foot, at + room.z * 0.045), Vector3(where + x, foot + 1.08, at + room.z * 0.045), 0.0125, -1.0, 12)
		_kit.ball("rubber", Vector3(where + x, foot, at + room.z * 0.045), Vector3.ONE * 0.034)
		for i in 3:
			_kit.tube("zinc", Vector3(where + x, foot + 1.08 + i * 0.012, at + room.z * (0.045 - i * 0.012)), Vector3(where + x, foot + 1.092 + i * 0.012, at + room.z * (0.033 - i * 0.012)), 0.0125, -1.0, 12)
	for i in 5:
		_kit.tube("zinc", Vector3(where - 0.12, foot + 0.12 + i * 0.22, at + room.z * 0.045), Vector3(where + 0.12, foot + 0.12 + i * 0.22, at + room.z * 0.045), 0.0105, -1.0, 10)
	for y: float in [0.30, 0.86]:
		_kit.box("strap", Vector3(where, foot + y, at + room.z * 0.060), Vector3(0.300, 0.030, 0.004))


# --- frames where nothing covers them ----------------------------------------------------------

func _add_frames() -> void:
	var z := BACK + 0.42
	while z < TAIL - 0.1:
		var deep := roundi((z - BACK) / 0.46) % 4 == 2
		for run in _runs(z, 0.05):
			_frame_rib(z, run, DEEP if deep else HAT, 0.110 if deep else 0.0)
		z += 0.46
	for degrees in range(-172, 173, 16):
		_long(deg_to_rad(degrees), BACK + 0.02, TAIL - 0.02)


func _long(a: float, from: float, to: float) -> void:
	var run := PackedFloat32Array()
	var many := int((to - from) / 0.08)
	for i in many + 1:
		var z := lerpf(from, to, i / float(many))
		var free := _clear_of(z, a) > 0.05
		if free:
			run.append(z)
		if (not free or i == many) and run.size() > 0:
			if run.size() > 2:
				_stringer(a, run)
			run.clear()


# --- floors ------------------------------------------------------------------------------------

func _add_floors() -> void:
	_boards(HullB29.COCKPIT_BACK, FRONT, FLOOR, "deck")
	_boards(MID, BACK, AFT, "ply")
	# Mats where people walk.
	for run: Array in [[-10.06, FRONT - 0.06, FLOOR], [0.46, 1.12, AFT], [1.84, BACK - 0.05, AFT]]:
		var half := 0.27
		_kit.box("rubber", Vector3(0, float(run[2]) + 0.003, (float(run[0]) + float(run[1])) * 0.5), Vector3(half * 2.0, 0.006, float(run[1]) - float(run[0])))
		for x: float in [-half - 0.011, half + 0.011]:
			_kit.box("zinc", Vector3(x, float(run[2]) + 0.003, (float(run[0]) + float(run[1])) * 0.5), Vector3(0.022, 0.007, float(run[1]) - float(run[0])))
	_hatch(Vector3(0, FLOOR, -11.62), Vector2(0.56, 0.78))
	# The lid of the front belly turret's works, under the floor.
	_lathe(_kit, "drum", [Vector2(0.0, 0.020), Vector2(0.12, 0.020), Vector2(0.13, 0.014), Vector2(0.36, 0.013), Vector2(0.37, 0.007), Vector2(0.43, 0.006), Vector2(0.435, -0.002)], Transform3D(Basis.IDENTITY, Vector3(0, FLOOR, -10.50)), 64)
	for i in 24:
		var a := i * TAU / 24.0
		_rivet(_kit, "rivets_drum", Vector3(cos(a) * 0.40, FLOOR + 0.0065, -10.50 + sin(a) * 0.40), Vector3.UP, 0.0080)


## Sheets as wide as the skin allows, each held by rows of screws.
func _boards(from: float, to: float, y: float, key: String) -> void:
	var many := roundi((to - from) / 0.70)
	var hull := _hull as HullB29
	for i in many:
		var a := lerpf(from, to, i / float(many))
		var b := lerpf(from, to, (i + 1) / float(many))
		var half := minf(hull._half_width(a, y - 0.03), hull._half_width(b, y - 0.03))
		for x: Array in [[-half, -0.34], [-0.34, 0.34], [0.34, half]]:
			var wide: float = x[1] - x[0]
			_kit.box(key, Vector3((x[0] + x[1]) * 0.5, y - 0.015, (a + b) * 0.5), Vector3(wide - 0.003, 0.030, b - a - 0.004))
			for z: float in [a + 0.024, b - 0.024]:
				var screws := int(wide / 0.12)
				for k in screws:
					_rivet(_kit, "rivets_zinc", Vector3(lerpf(x[0] + 0.03, x[1] - 0.03, k / maxf(screws - 1.0, 1.0)), y, z), Vector3.UP, 0.0060)


## The way in: a ribbed lid over the nose wheel's well.
func _hatch(at: Vector3, size: Vector2) -> void:
	_case("leaf", Transform3D(Basis.IDENTITY, at + Vector3(0, 0.006, 0)), Vector3(size.x, 0.016, size.y), 0.006)
	for i in 7:
		var z := at.z - size.y * 0.5 + 0.09 + i * (size.y - 0.18) / 6.0
		_kit.pill("leaf", Vector3(-size.x * 0.40, at.y + 0.013, z), Vector3(size.x * 0.40, at.y + 0.013, z), 0.0085)
	for x: float in [-1.0, 1.0]:
		_kit.bar("zinc", at + Vector3(x * size.x * 0.5, 0.008, -size.y * 0.5), at + Vector3(x * size.x * 0.5, 0.008, size.y * 0.5), 0.030, 0.012, Vector3.UP)
		_kit.bar("zinc", at + Vector3(-size.x * 0.5, 0.008, x * size.y * 0.5), at + Vector3(size.x * 0.5, 0.008, x * size.y * 0.5), 0.030, 0.012, Vector3.UP)
		_kit.tube("steel", at + Vector3(x * 0.16 - 0.05, 0.016, size.y * 0.5), at + Vector3(x * 0.16 + 0.05, 0.016, size.y * 0.5), 0.010, -1.0, 12)
	_kit.hose("tag", PackedVector3Array([at + Vector3(-0.05, 0.012, -size.y * 0.42), at + Vector3(-0.05, 0.026, -size.y * 0.42), at + Vector3(0.05, 0.026, -size.y * 0.42), at + Vector3(0.05, 0.012, -size.y * 0.42)]), 0.006, 8)


# --- wires and lamps -----------------------------------------------------------------------------

func _add_wires() -> void:
	for side: float in [-1.0, 1.0]:
		_bundle(HullB29.COCKPIT_BACK + 0.06, FRONT - 0.03, 42.0 * side, 10)
		_bundle(HullB29.COCKPIT_BACK + 0.06, FRONT - 0.03, 48.0 * side, 4)
		_bundle(MID + 0.03, BACK - 0.03, 43.0 * side, 10)
		_bundle(MID + 0.03, BACK - 0.03, 49.5 * side, 4)
		_bundle(BACK + 0.03, TAIL - 0.03, 58.0 * side, 6, 0.060)
		# Bunches that leave the walls and go into the tunnel.
		for end: Array in [[FRONT, -1.0], [MID, 1.0]]:
			var z: float = end[0]
			var way: float = end[1]
			var high := HullB29.TUNNEL + 0.05
			_loom([_hull.skin(z + way * 0.75, deg_to_rad(38.0 * side), 0.035), _hull.skin(z + way * 0.32, deg_to_rad(36.0 * side), 0.045), Vector3(0.49 * side, high + 0.16, z + way * 0.10), Vector3(0.395 * side, high + 0.10, z + way * 0.02), Vector3(0.385 * side, high + 0.06, z - way * 0.30)], 6, 0.0058)


func _add_lamps() -> void:
	for at in (_hull as HullB29)._lamps():
		var a := atan2(at.x, at.y - _hull.middle(at.z))
		var place := Transform3D(MeshKit.aim((_hull.skin(at.z, a, 1.0) - _hull.skin(at.z, a)).normalized()), _hull.skin(at.z, a, 0.016))
		_lathe(_kit, "dull", [Vector2(0.0, 0.0), Vector2(0.066, 0.0), Vector2(0.069, 0.026), Vector2(0.064, 0.044), Vector2(0.053, 0.050), Vector2(0.049, 0.044), Vector2(0.0, 0.044)], place, 32)
		_lathe(_kit, "lens", [Vector2(0.0, 0.040), Vector2(0.049, 0.043), Vector2(0.042, 0.058), Vector2(0.022, 0.067), Vector2(0.0, 0.069)], place, 28)
