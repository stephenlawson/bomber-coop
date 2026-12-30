class_name B17Shell
extends B17Shapes
## The B-17's structure from the cockpit back to the tail gunner's door, after
## photographs: frames and stringers with their rivets, the walls between the rooms,
## riveted window frames, floors, control cables and lamps. The radio room is dark
## green. The bomb bay, waist and tail are bare aluminium, as Boeing left them.
## tools/measure_b17_windows.py measures the windows.

const COCKPIT := HullB17.COCKPIT_WALL
const RADIO := HullB17.RADIO_WALL
const WAIST := HullB17.WAIST_WALL
const FLOOR := HullB17.FLOOR
const BACK := HullB17.FLOOR_BACK
const END := HullB17.TAIL_WALL
const RIBS: Array[float] = [-7.75, -7.42, -7.08, -6.75, -6.42,
	-5.82, -5.54, -5.26, -4.98, -4.72, -4.44, -4.16, -3.88, -3.62,
	-3.10, -2.62, -2.12, -1.66, -1.24,
	-0.22, 0.12, 0.84, 1.19, 1.77, 2.35, 2.74, 3.18, 3.64,
	4.55, 5.0, 5.45, 5.9, 6.35, 6.8, 7.25, 7.7, 8.15, 8.6, 9.05]
const BIG: Array[float] = [-0.62, 0.48]            # the deep frames either side of the ball turret
const DOOR := Vector2(0.42, 1.84)                  # half as wide, and how high
const ENTRY := [2.56, 3.32, 73.0, 121.0]           # the crew's door on the right: from, to, and round the body
const CABLES: Array[float] = [26.2, 27.5, 28.8, 32.4, 33.7]

var _windows: Array[PackedVector2Array] = []       # where they are, as (z, angle in radians)
var _boxes: Array[Rect2] = []


func build() -> void:
	_use_paints()
	var table: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/models/b17_windows.json"))
	for line: Array in table.windows:
		var points := PackedVector2Array()
		for p: Array in line:
			points.append(Vector2(p[0], deg_to_rad(p[1])))
		_windows.append(points)
	for line in _windows:
		_ring_round(line, 0.030, _paint(line[0].x))
	for side: float in [-1.0, 1.0]:                # the gunners' open windows
		var line := _gun_window(side)
		_windows.append(line)
		_ring_round(line, 0.036, "metal")
	_windows.append(_entry())
	for line in _windows:
		var box := Rect2(line[0], Vector2.ZERO)
		for p in line:
			box = box.expand(p)
		_boxes.append(box.grow(0.07))
	_add_ribs()
	_add_stringers()
	for z: float in [COCKPIT, RADIO, WAIST]:
		_add_wall(z)
	_add_floor()
	_add_cables()
	_add_lamps()
	_add_stencils()
	_finish("shell", 0.0)


## Which paint the structure has there.
func _paint(z: float) -> String:
	if z < COCKPIT:
		return "drab"
	return "green" if z > RADIO and z < WAIST else "metal"


func _ground(z: float) -> float:
	if z < COCKPIT:
		return HullB17._ramp(z)
	return FLOOR if z < BACK else -9.0


# --- windows -----------------------------------------------------------------------------

func _gun_window(side: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	const W := HullB17.WINDOW
	for i in 110:
		var a := i * TAU / 110.0
		var along := signf(cos(a)) * pow(absf(cos(a)), 2.0 / HullB17.WINDOW_BEND) * W.z * 0.5
		var up := signf(sin(a)) * pow(absf(sin(a)), 2.0 / HullB17.WINDOW_BEND) * W.w * 0.5
		var p := _wall(side, W.y + up, W.x + along)
		out.append(Vector2(p.z, atan2(p.x, p.y - _hull.middle(p.z))))
	return out


func _entry() -> PackedVector2Array:
	var out := PackedVector2Array()
	var line := _outline([ENTRY[0], ENTRY[1], deg_to_rad(ENTRY[2]), deg_to_rad(ENTRY[3]), 0.09])
	out.append_array(line[0])
	return out


## How far a spot on the skin is from the nearest window. Inside one it is negative.
func _room(z: float, a: float) -> float:
	var out := 9.0
	var at := Vector2(z, a)
	for i in _windows.size():
		if not _boxes[i].has_point(at):
			continue
		var line := _windows[i]
		var least := 9.0
		for p in line:
			least = minf(least, Vector2(p.x - z, (p.y - a) * 1.15).length())
		out = minf(out, -least if Geometry2D.is_point_in_polygon(at, line) else least)
	# The hole for the top turret.
	if z < -6.6 and z > -8.2 and absf(a) < 0.6:
		var p := _hull.skin(z, a)
		out = minf(out, Vector2(p.x, z - HullB17.TOP_GUNS.z).length() - HullB17.HOLE - 0.03)
	return out


## A flat riveted frame round an opening, with a raised lip at its edge.
func _ring_round(line: PackedVector2Array, wide: float, key: String) -> void:
	var many := line.size()
	var out := PackedVector2Array()              # away from the opening, in meters
	var turned := 0.0
	for i in many:
		turned += line[i].cross(line[(i + 1) % many])
	for i in many:
		var ahead := line[(i + 1) % many] - line[posmod(i - 1, many)]
		out.append(Vector2(ahead.y * 1.4, -ahead.x).normalized() * (1.0 if turned > 0.0 else -1.0))
	var rows: Array[PackedVector3Array] = []
	for step: Array in [[-0.004, -0.002], [-0.004, 0.015], [0.002, 0.018], [0.007, 0.0135], [wide - 0.002, 0.0115], [wide, 0.0090], [wide + 0.001, -0.002]]:
		var row := PackedVector3Array()
		for i in many:
			row.append(_spot(line[i], out[i] * float(step[0]), step[1]))
		rows.append(row)
	_folded(_kit, key, rows, _spot(line[0], Vector2.ZERO, 0.1) - _spot(line[0], Vector2.ZERO, 0.0), 3, true)
	var gone := 0.0
	for i in many:
		gone += Vector2(line[i].x - line[i - 1].x, (line[i].y - line[i - 1].y) * 1.4).length()
		if gone < 0.040:
			continue
		gone = 0.0
		var at := _spot(line[i], out[i] * wide * 0.60, 0.0122)
		_rivet(_kit, "rivets_" + key, at, (_spot(line[i], out[i] * wide * 0.60, 0.1) - at).normalized(), 0.0050)


func _spot(at: Vector2, off: Vector2, inset: float) -> Vector3:
	return _hull.skin(at.x + off.x, at.y + off.y / 1.3, inset)


# --- frames and stringers -----------------------------------------------------------------

func _add_ribs() -> void:
	const HAT: Array[Vector2] = [Vector2(-0.030, 0.003), Vector2(-0.030, 0.0055), Vector2(-0.012, 0.006), Vector2(-0.010, 0.044), Vector2(-0.006, 0.048),
		Vector2(0.012, 0.048), Vector2(0.016, 0.045), Vector2(0.016, 0.041), Vector2(-0.006, 0.041), Vector2(-0.007, 0.006), Vector2(-0.007, 0.003)]
	const DEEP: Array[Vector2] = [Vector2(-0.036, 0.003), Vector2(-0.036, 0.007), Vector2(-0.006, 0.008), Vector2(-0.005, 0.104), Vector2(-0.034, 0.105), Vector2(-0.036, 0.110),
		Vector2(0.036, 0.110), Vector2(0.034, 0.105), Vector2(0.005, 0.104), Vector2(0.006, 0.008), Vector2(0.036, 0.007), Vector2(0.036, 0.003)]
	for z in RIBS:
		for run in _runs(z, 0.052):
			_rib(z, run, HAT, 0.0)
	for z in BIG:
		for run in _runs(z, 0.052):
			_rib(z, run, DEEP, 0.110)


## The parts of a frame at z that are clear of windows and not under the floor.
func _runs(z: float, apart: float) -> Array[PackedFloat32Array]:
	var out: Array[PackedFloat32Array] = []
	var run := PackedFloat32Array()
	const MANY := 112
	for i in MANY + 1:
		var a := lerpf(-PI, PI, i / float(MANY))
		var free := _hull.skin(z, a).y > _ground(z) - 0.02 and _room(z, a) > apart
		if free:
			run.append(a)
		if (not free or i == MANY) and run.size() > 0:
			if run.size() > 2:
				out.append(run.duplicate())
			run.clear()
	return out


const EDGE := 0.036


func _rib(z: float, run: PackedFloat32Array, shape: Array[Vector2], deep: float) -> void:
	var key := _paint(z)
	# The skin a little in front of and behind the frame, and which way is in.
	var ahead := PackedVector3Array()
	var behind := PackedVector3Array()
	var inward := PackedVector3Array()
	for a in run:
		ahead.append(_hull.skin(z - EDGE, a))
		behind.append(_hull.skin(z + EDGE, a))
		inward.append(_hull.skin(z, a, 1.0) - _hull.skin(z, a))
	var on_skin := func(i: int, off: Vector2) -> Vector3: return ahead[i].lerp(behind[i], (off.x / EDGE + 1.0) * 0.5) + inward[i] * off.y
	var rows: Array[PackedVector3Array] = []
	for h in shape:
		var row := PackedVector3Array()
		for i in run.size():
			row.append(on_skin.call(i, h))
		rows.append(row)
	var top := _hull.skin(z, run[0], 1.0) - _hull.skin(z, run[0])
	_folded(_kit, key, rows, top, 4 if deep == 0.0 else 5)
	var gone := 0.02
	var holes := 0.10
	for i in range(1, run.size()):
		var step := ahead[i].distance_to(ahead[i - 1])
		gone += step
		holes += step
		if gone > 0.040:
			gone = 0.0
			var into := inward[i].normalized()
			_rivet(_kit, "rivets_" + key, on_skin.call(i, Vector2(-0.021, 0.0060)), into, 0.0046)
			if deep > 0.0:
				for off: float in [-0.022, 0.022]:
					_rivet(_kit, "rivets_" + key, on_skin.call(i, Vector2(off, deep)), into, 0.0055)
		if deep > 0.0 and holes > 0.21:              # lightening holes with a pressed rim
			holes = 0.0
			var at := _hull.skin(z, run[i], 0.056)
			_kit.tube("hole", at - Vector3(0, 0, 0.0062), at + Vector3(0, 0, 0.0062), 0.026, -1.0, 24)
			for face: float in [-1.0, 1.0]:
				var rim := PackedVector3Array()
				for k in 24:
					var t := k * TAU / 24.0
					rim.append(at + Vector3(cos(t) * 0.028, sin(t) * 0.028, face * 0.0062))
				_kit.hose(key, rim, 0.0032, 6, true)


func _add_stringers() -> void:
	const PARTS := [[-7.85, COCKPIT], [COCKPIT, RADIO], [RADIO, WAIST], [WAIST, BACK], [BACK, END]]
	for part: Array in PARTS:
		var tail: bool = part[0] >= BACK
		for degrees in (range(-170, 171, 20) if tail else range(-128, 129, 11)):
			if absi(degrees) < 4:
				continue
			var a := deg_to_rad(degrees)
			var run := PackedFloat32Array()
			var many := int((part[1] - part[0]) / 0.07)
			for i in many + 1:
				var z := lerpf(part[0] + 0.012, part[1] - 0.012, i / float(many))
				var free := _hull.skin(z, a).y > _ground(z) + 0.03 and _room(z, a) > 0.046
				if free:
					run.append(z)
				if (not free or i == many) and run.size() > 0:
					if run.size() > 2:
						_stringer(a, run)
					run.clear()


func _stringer(a: float, run: PackedFloat32Array) -> void:
	var rows: Array[PackedVector3Array] = []
	for h: Vector2 in [Vector2(-0.011, 0.002), Vector2(-0.011, 0.0045), Vector2(0.004, 0.005), Vector2(0.005, 0.020), Vector2(0.0075, 0.020), Vector2(0.0085, 0.002)]:
		var row := PackedVector3Array()
		for z in run:
			row.append(_hull.skin(z, a + h.x / 1.15, h.y))
		rows.append(row)
	_folded(_kit, _paint((run[0] + run[run.size() - 1]) * 0.5), rows, _hull.skin(run[0], a, 1.0) - _hull.skin(run[0], a), 1)


# --- walls ------------------------------------------------------------------------------

## A wall between two rooms, painted on each side like its room.
func _add_wall(z: float) -> void:
	const MANY := 144
	const ROUND := 0.17
	var door := [-DOOR.x, DOOR.x, FLOOR - 0.5, FLOOR + DOOR.y, ROUND]
	var middle := Vector3(0, FLOOR + 0.95, z)
	var inner := PackedVector3Array()
	var outer := PackedVector3Array()
	for i in MANY:
		var a := i * TAU / MANY
		var way := Vector3(sin(a), cos(a), 0)
		var near := 0.0
		var far := 1.6
		for k in 14:
			var mid := (near + far) * 0.5
			var p := middle + way * mid
			if _in_door(door, p):
				near = mid
			else:
				far = mid
		inner.append(middle + way * near)
		outer.append(_hull._to_skin(middle, a, z))
	for face: float in [-1.0, 1.0]:
		var key := _paint(z + face * 0.05)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in MANY:
			var k := (i + 1) % MANY
			var points := [inner[i], outer[i], inner[k], inner[k], outer[i], outer[k]]
			for j in 6:
				var p: Vector3 = points[j if face > 0.0 else 5 - j]
				st.set_normal(Vector3(0, 0, face))
				st.set_uv(Vector2(p.x, p.y))
				st.add_vertex(p + Vector3(0, 0, 0.010 * face))
		st.index()
		_kit.add(key + "_wall", st.commit(), Transform3D.IDENTITY)
		_stiffen(z + 0.010 * face, face, key)
		# An angle along the skin, with its rivets.
		var edge := PackedVector3Array()
		for i in MANY:
			if outer[i].y > FLOOR:
				edge.append(outer[i].lerp(middle, 0.012) + Vector3(0, 0, 0.012 * face))
		for i in edge.size():
			if i % 3 == 0:
				_rivet(_kit, "rivets_" + key, edge[i].lerp(middle, 0.014), Vector3(0, 0, face), 0.0055)
		# The frame round the doorway.
		var rim: Array[PackedVector3Array] = []
		var line := _outline(door)
		var kept := PackedInt32Array()
		var start := 0
		for i in line[0].size():
			if line[0][i].y < FLOOR and line[0][(i + 1) % line[0].size()].y >= FLOOR:
				start = i + 1
		for i in line[0].size():
			var at := (start + i) % line[0].size()
			if line[0][at].y >= FLOOR:
				kept.append(at)
		for step: Array in [[0.045, 0.001], [0.045, 0.006], [0.006, 0.008], [0.000, 0.030], [-0.005, 0.030], [-0.005, -0.012]]:
			var row := PackedVector3Array()
			for i in kept:
				var p := line[0][i] + line[1][i] * float(step[0])
				row.append(Vector3(p.x, p.y, z + face * (0.010 + float(step[1]))))
			rim.append(row)
		_folded(_kit, key, rim, Vector3(0, 0, face), 1)
		for i in range(0, kept.size(), 2):
			var p := line[0][kept[i]] + line[1][kept[i]] * 0.028
			_rivet(_kit, "rivets_" + key, Vector3(p.x, p.y, z + face * 0.017), Vector3(0, 0, face), 0.0055)
	_kit.box("dull", Vector3(0, FLOOR + 0.004, z), Vector3(DOOR.x * 2.0, 0.012, 0.09))


func _in_door(door: Array, p: Vector3) -> bool:
	if p.y < FLOOR:
		return false
	var r: float = door[4]
	var x := absf(p.x) - float(door[1]) + r
	var y := p.y - float(door[3]) + r
	return p.y < door[3] and absf(p.x) < door[1] and (x < 0.0 or y < 0.0 or Vector2(x, y).length() < r)


## Pressed channels up and across the wall.
func _stiffen(z: float, face: float, key: String) -> void:
	for side: float in [-1.0, 1.0]:
		for x: float in [0.64, 0.90]:
			var top := _hull.middle(z) + sqrt(maxf(1.38 - x * x, 0.0)) - 0.10
			var foot := FLOOR + 0.01
			while foot < 0.0 and _hull._half_width(foot, z) < x + 0.05:
				foot += 0.02
			_channel(Vector3(x * side, foot, z), Vector3(x * side, top, z), face, key)
		for y: float in [-0.18, 0.52]:
			var far := _wall(side, y, z).x - 0.05 * side
			_channel(Vector3(0.475 * side, y, z), Vector3(far, y, z), face, key)
	for x: float in [-0.22, 0.22]:
		_channel(Vector3(x, FLOOR + DOOR.y + 0.06, z), Vector3(x, _hull.skin(z, 0.15).y - 0.06, z), face, key)


func _channel(from: Vector3, to: Vector3, face: float, key: String) -> void:
	var along := (to - from).normalized()
	var out := Vector3(0, 0, face)
	var across := along.cross(out)
	var rows: Array[PackedVector3Array] = []
	for step: Vector2 in [Vector2(-0.026, 0.0), Vector2(-0.026, 0.003), Vector2(-0.011, 0.003), Vector2(-0.009, 0.020), Vector2(0.009, 0.020), Vector2(0.011, 0.003), Vector2(0.026, 0.003), Vector2(0.026, 0.0)]:
		rows.append(PackedVector3Array([from + across * step.x + out * step.y, to + across * step.x + out * step.y]))
	_folded(_kit, key, rows, out, 3)
	var many := int(from.distance_to(to) / 0.055)
	for i in many:
		for off: float in [-0.018, 0.018]:
			_rivet(_kit, "rivets_" + key, from.lerp(to, (i + 0.5) / many) + across * off + out * 0.003, out, 0.0045)


# --- floors ------------------------------------------------------------------------------

func _add_floor() -> void:
	# The steps up to the cockpit. The collision underneath is a smooth ramp.
	const LOW := HullB17.RAMP_BACK
	const HIGH := HullB17.RAMP_FRONT
	for i in 4:
		var t := (i + 1.0) / 4.0
		var at := Vector3(0, lerpf(FLOOR, HullB17.DECK, t) - 0.016, lerpf(LOW, HIGH, (i + 0.5) / 4.0))
		_kit.box("ply", at, Vector3(0.84, 0.028, 0.375))
		_kit.box("rubber", at + Vector3(0, 0.0155, 0), Vector3(0.60, 0.004, 0.33))
		_kit.box("metal", at + Vector3(0, 0.004, 0.186), Vector3(0.84, 0.040, 0.006))
		_kit.box("drab", at - Vector3(0, 0.10, -0.170), Vector3(0.80, 0.17, 0.008))
		for side: float in [-1.0, 1.0]:                # boards beside them, down to the skin
			var far := _hull._half_width(at.y, at.z)
			_kit.box("drab_wall", Vector3((0.42 + far) * 0.5 * side, at.y - 0.002, at.z), Vector3(far - 0.42, 0.020, 0.40))
			_kit.box("drab", Vector3(0.43 * side, at.y - 0.05, at.z), Vector3(0.012, 0.12, 0.40))
	_kit.box("dull", Vector3(0, HullB17.DECK - 0.02, (HIGH + HullB17.COCKPIT_FRONT - 0.4) * 0.5), Vector3(2.24, 0.04, HIGH - HullB17.COCKPIT_FRONT + 0.4))
	_kit.box("rubber", Vector3(0, HullB17.DECK + 0.001, -7.96), Vector3(0.60, 0.004, 0.40))
	_boards(LOW, COCKPIT, "ply")
	_catwalk()
	_boards(RADIO, WAIST, "ply")
	_boards(WAIST, BACK, "metal_wall")
	_kit.box("rubber", Vector3(0, FLOOR + 0.002, (LOW + COCKPIT) * 0.5), Vector3(0.60, 0.004, COCKPIT - LOW))
	for run: Array in [[RADIO + 0.05, WAIST - 0.05], [0.56, BACK - 0.02]]:
		var z: float = run[0]
		while z < run[1] - 0.05:                      # rubber mats, a few millimeters apart
			var next := minf(z + 1.18, run[1])
			_kit.box("rubber", Vector3(0, FLOOR + 0.003, (z + next) * 0.5), Vector3(0.62, 0.006, next - z - 0.006))
			z = next
		for x: float in [-0.322, 0.322]:
			_kit.box("metal", Vector3(x, FLOOR + 0.003, (run[0] + run[1]) * 0.5), Vector3(0.022, 0.007, run[1] - run[0]))
			for i in int((run[1] - run[0]) / 0.16):
				_screw("steel", Vector3(x, FLOOR + 0.0065, run[0] + 0.08 + i * 0.16), Vector3.UP, 0.0060)


## Sheets as wide as the skin allows at that height, each held by a row of screws.
func _boards(from: float, to: float, key: String) -> void:
	var many := maxi(roundi((to - from) / 0.62), 1)
	for i in many:
		var a := lerpf(from, to, i / float(many))
		var b := lerpf(from, to, (i + 1) / float(many))
		var half: float = minf(_hull._half_width(FLOOR - 0.03, a), _hull._half_width(FLOOR - 0.03, b))
		for x: Array in [[-half, -0.33], [-0.33, 0.33], [0.33, half]]:
			var wide: float = x[1] - x[0]
			_kit.box(key, Vector3((x[0] + x[1]) * 0.5, FLOOR - 0.015, (a + b) * 0.5), Vector3(wide - 0.002, 0.030, b - a - 0.003))
			for z: float in [a + 0.022, b - 0.022]:
				var screws := int(wide / 0.11)
				for k in screws:
					_rivet(_kit, "rivets_metal", Vector3(lerpf(x[0] + 0.03, x[1] - 0.03, k / maxf(screws - 1.0, 1.0)), FLOOR, z), Vector3.UP, 0.0060)


## The narrow walk between the bombs, on its truss.
func _catwalk() -> void:
	var long := RADIO - COCKPIT
	var mid := (COCKPIT + RADIO) * 0.5
	_kit.box("dull", Vector3(0, FLOOR - 0.018, mid), Vector3(0.78, 0.036, long))
	_kit.box("rubber", Vector3(0, FLOOR + 0.002, mid), Vector3(0.44, 0.005, long - 0.04))
	for side: float in [-1.0, 1.0]:
		_kit.box("metal", Vector3(0.385 * side, FLOOR + 0.012, mid), Vector3(0.010, 0.060, long))
		_kit.box("green", Vector3(0.20 * side, FLOOR - 0.10, mid), Vector3(0.030, 0.030, long - 0.05))
	for i in 9:                                    # seen from below, with the doors open
		var a := lerpf(COCKPIT + 0.05, RADIO - 0.05, i / 9.0)
		var b := lerpf(COCKPIT + 0.05, RADIO - 0.05, (i + 1) / 9.0)
		for side: float in [-1.0, 1.0]:
			_kit.tube("green", Vector3(0.20 * side, FLOOR - 0.04, a if i % 2 else b), Vector3(0.05 * side, FLOOR - 0.27, b if i % 2 else a), 0.012, -1.0, 10)
		_kit.tube("green", Vector3(0, FLOOR - 0.28, a), Vector3(0, FLOOR - 0.28, b), 0.020, -1.0, 12)


# --- what runs along the whole plane ----------------------------------------------------------

func _add_cables() -> void:
	for side: float in [-1.0, 1.0]:
		for degrees in CABLES:
			var a := deg_to_rad(degrees * side)
			var line := PackedVector3Array()
			var z := COCKPIT + 0.02
			while z < END:
				line.append(_hull.skin(z, a, 0.074))
				z += 0.45
			line.append(_hull.skin(END - 0.02, a, 0.074))
			_kit.hose("bright", line, 0.0026, 5)
		# Blocks that keep them apart, on every second frame.
		for i in range(6, RIBS.size(), 2):
			var z := RIBS[i]
			for a: float in [27.5, 33.05]:
				var at := _hull.skin(z, deg_to_rad(a * side), 0.066)
				var up := (_hull.skin(z, deg_to_rad(a * side), 0.3) - at).normalized()
				_kit.box("black", at, Vector3(0.078 if a < 30.0 else 0.052, 0.018, 0.014), Basis(up.cross(Vector3.BACK), up, Vector3.BACK).orthonormalized())
	# Bundled wires along the right wall of the waist, held by clips.
	for run: Array in [[62.0, 0.011], [64.4, 0.008]]:
		var line := PackedVector3Array()
		var i := 0
		var z := WAIST + 0.03
		while z < 1.22:
			line.append(_hull.skin(z, deg_to_rad(run[0] + 1.2 * sin(i * 1.3)), 0.060))
			z += 0.10
			i += 1
		_kit.hose("loom", line, run[1], 8)
	# And a pipe along the left, all the way to the tail.
	var pipe := PackedVector3Array()
	var z := WAIST + 0.03
	while z < END:
		pipe.append(_hull.skin(z, deg_to_rad(-44.0), 0.064))
		z += 0.30
	_kit.hose("bright", pipe, 0.0105, 10)
	for i in range(19, RIBS.size()):
		_kit.tube("steel", _hull.skin(RIBS[i], deg_to_rad(-44.0), 0.064) - Vector3(0, 0, 0.008), _hull.skin(RIBS[i], deg_to_rad(-44.0), 0.064) + Vector3(0, 0, 0.008), 0.0135, -1.0, 12)


func _add_lamps() -> void:
	for z in _hull._lamps():
		var roof := _hull.skin(z, 0.0, 0.0)
		var place := Transform3D(Basis(Vector3.RIGHT, PI), roof)
		_lathe(_kit, "dull", [Vector2(0.0, 0.0), Vector2(0.075, 0.0), Vector2(0.078, 0.030), Vector2(0.072, 0.050), Vector2(0.060, 0.056), Vector2(0.056, 0.050), Vector2(0.0, 0.050)], place, 32)
		_lathe(_kit, "lens", [Vector2(0.0, 0.046), Vector2(0.056, 0.049), Vector2(0.048, 0.066), Vector2(0.026, 0.076), Vector2(0.0, 0.079)], place, 28)
		for i in 4:
			var a := i * PI * 0.5 + 0.4
			_screw("steel", place * Vector3(cos(a) * 0.066, 0.053, sin(a) * 0.066), Vector3.DOWN, 0.005)


## The mill's own print, still on the bare sheets.
func _add_stencils() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 17
	for i in range(6, RIBS.size() - 1):
		var z := (RIBS[i] + RIBS[i + 1]) * 0.5
		if _paint(z) != "metal" or absf(RIBS[i + 1] - RIBS[i]) > 0.6 or i % 2 == 0:
			continue
		for side: float in [-1.0, 1.0]:
			var y := random.randf_range(0.10, 0.75) if z < BACK else random.randf_range(0.0, 0.35)
			var place := _hung(side, y, z, 0.013)
			var a := atan2(place.origin.x, place.origin.y - _hull.middle(z))
			if _room(z, a) > 0.22:
				_words("ALCLAD 24S-T", place, 0.024, Color(0.22, 0.25, 0.33, 0.55))
