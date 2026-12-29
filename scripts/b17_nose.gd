class_name B17Nose
extends RefCounted
## The B-17G's nose, after photographs: ribs and stringers, riveted window frames,
## the two cheek guns with their belts of cartridges, and everything round the
## bombardier and the navigator. The left gun sits further forward than the right one.
## tools/build_b17_nose.py makes the skin and windows, and the tables read here.
## Nobody uses the cheek guns: the bombardier has the far better chin turret.

const FLOOR := HullB17.NOSE_FLOOR
const FRONT := B17Guns.NOSE_BACK    # where the glass begins
const WALL := -9.765                # the bulkhead at the back
const PLATE := 0.045                # how high the metal platform in the front is
const DARK := Color(0.240, 0.246, 0.180)      # the paint in here is darker than in the cabin
const RIBS: Array[float] = [-11.345, -11.145, -10.895, -10.60, -10.29, -10.02, -9.80]
## Where each gun comes out of the skin (z, y), and which way it points: turned out, tilted.
const GUNS := {"left": [Vector2(-11.010, 0.270), Vector2(0.50, 0.03)], "right": [Vector2(-10.405, 0.215), Vector2(0.80, 0.05)]}
const GUN_IN := 0.36                # how far the ball is ahead of the middle of the gun model
const ROUND_APART := 0.0245         # from one cartridge to the next

var _hull: HullB17
var _kit := MeshKit.new()           # what is inside
var _out := MeshKit.new()           # what is on the skin
var _rivet_mesh: ArrayMesh
var _rounds: Array[Transform3D] = []
# The tables.
var _first := 0.0
var _step := 0.02
var _around := 144
var _count := 0
var _low := 0.0
var _high := 0
var _far := PackedFloat32Array()    # how far the skin is from the middle, by z and angle
var _wide := {}                     # side -> how far out the skin is, by z and y
var _windows := {-1.0: [], 1.0: []}
var _bulges := {}
var _ceiling: Array = []
var _dome: Array = []


func _init(hull: HullB17) -> void:
	_hull = hull
	var table: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/models/b17_nose.json"))
	_first = table.first
	_step = table.step
	_around = int(table.around)
	_count = (table.r as Array).size()
	_low = table.low
	_high = int(table.high)
	for row: Array in table.r:
		_far.append_array(PackedFloat32Array(row))
	for side: float in [-1.0, 1.0]:
		var mine: Dictionary = table.left if side < 0.0 else table.right
		_wide[side] = PackedFloat32Array(mine.x)
		_windows[side] = mine.windows
		_bulges[side] = mine.bulge
	_ceiling = table.ceiling
	_dome = table.dome


func build() -> void:
	_setup_materials()
	_add_frames()
	_add_ribs()
	_add_wall()
	_add_floor()
	for side: float in [-1.0, 1.0]:
		_add_gun(side)
	_add_seats()
	_add_table()
	_add_bombardier()
	_add_right_side()
	_add_navigator()
	var inside := Node3D.new()
	inside.name = "nose"
	_hull.add_child(inside)
	_kit.finish(inside)
	_add_rounds(inside)
	# Nobody sees any of this from the back of the plane, nor the rivets from the cockpit.
	for part: GeometryInstance3D in inside.get_children():
		if part.name == "rivets":
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			part.visibility_range_end = 6.0
		elif part.name != "frame":
			part.visibility_range_end = 14.0
	var outside := Node3D.new()
	_hull.add_child(outside)
	_out.finish(outside)
	for part: MeshInstance3D in outside.get_children():
		part.layers = Hull.OUTSIDE_LAYER
	_add_light()


func _setup_materials() -> void:
	for key: String in ["rubber", "leather", "canvas"]:
		_kit.material(key, _hull._kit.look(key))
	# Less worn than in the rest of the plane: everything here is seen from close by.
	_kit.material("steel", Materials.painted(Color(0.235, 0.236, 0.245), 0.03, 0.60, 0.40))
	_kit.material("alloy", Materials.painted(Color(0.60, 0.61, 0.60), 0.04, 0.75, 0.40))
	_kit.material("panel", Materials.painted(Color(0.105, 0.107, 0.105), 0.02, 0.05, 0.60))
	_kit.material("olive", Materials.painted(Color(0.33, 0.325, 0.215), 0.03, 0.05, 0.72))
	_kit.material("frame", Materials.painted(DARK * 1.10, 0.10, 0.15, 0.55))
	_kit.material("wall", Materials.painted(DARK, 0.05, 0.12, 0.60, true))
	_kit.material("rivets", Materials.painted(DARK * 1.10, 0.0, 0.15, 0.55))
	_kit.material("edge", Materials.painted(Color(0.42, 0.44, 0.40), 0.45, 0.55, 0.42))
	_kit.material("bare", Materials.painted(Color(0.50, 0.505, 0.50), 0.0, 0.78, 0.36))
	_kit.material("deck", Materials.painted(Color(0.175, 0.175, 0.135), 0.05, 0.05, 0.78))
	_kit.material("black", Materials.painted(Color(0.055, 0.056, 0.056), 0.02, 0.15, 0.50))
	var pad := StandardMaterial3D.new()      # imitation leather, a little shiny
	pad.albedo_color = Color(0.052, 0.056, 0.048)
	pad.roughness = 0.46
	pad.metallic_specular = 0.45
	_kit.material("pad", pad)
	_kit.material("gun", Materials.painted(Color(0.105, 0.107, 0.112), 0.03, 0.50, 0.40))
	_kit.material("ammo", Materials.painted(Color(0.185, 0.205, 0.115), 0.07, 0.12, 0.52))
	_kit.material("duct", Materials.painted(Color(0.36, 0.37, 0.30), 0.06, 0.10, 0.62))
	_kit.material("red", Materials.painted(Color(0.46, 0.055, 0.040), 0.05, 0.0, 0.55))
	_kit.material("white", Materials.painted(Color(0.78, 0.77, 0.70), 0.0, 0.0, 0.65))
	_kit.material("curtain", Materials.painted(Color(0.050, 0.053, 0.050), 0.0, 0.0, 0.95))
	_kit.material("bottle", Materials.painted(Color(0.60, 0.42, 0.085), 0.04, 0.05, 0.42))
	_kit.material("grip", Materials.painted(Color(0.080, 0.056, 0.042), 0.0, 0.0, 0.50))
	_kit.material("copper", Materials.painted(Color(0.24, 0.145, 0.095), 0.06, 0.4, 0.50))
	_kit.material("strap", Materials.painted(Color(0.30, 0.28, 0.20), 0.0, 0.0, 0.95))
	_out.material("drab", Materials.painted(Color(0.265, 0.285, 0.165), 0.14, 0.10, 0.60))
	_out.material("gun", _kit.look("gun"))


# --- the shape of the skin ----------------------------------------------------

## Whether the fine table covers this spot.
func covers(z: float) -> bool:
	return z > _first and z < _first + _step * (_count - 1)


## How far the skin is from the middle.
func reach(z: float, angle: float) -> float:
	var along := (z - _first) / _step
	var turn := fposmod((angle + PI) / TAU * _around, _around)
	var row := int(along)
	var i := int(turn) % _around
	var k := (i + 1) % _around
	var w := turn - floorf(turn)
	return lerpf(lerpf(_far[row * _around + i], _far[row * _around + k], w),
		lerpf(_far[(row + 1) * _around + i], _far[(row + 1) * _around + k], w), along - row)


## The skin beside a point, on one side, and how far inside of it.
func _at(side: float, z: float, y: float, inset := 0.0) -> Vector3:
	var out := Vector3(_wide_at(side, z, y) * side, y, z)
	return out if inset == 0.0 else out - _way(side, z, y) * inset


func _wide_at(side: float, z: float, y: float) -> float:
	var table: PackedFloat32Array = _wide[side]
	var a := clampf((z - _first) / _step, 0.0, _count - 1.001)
	var b := clampf((y - _low) / _step, 0.0, _high - 1.001)
	var i := int(a) * _high + int(b)
	return lerpf(lerpf(table[i], table[i + 1], b - floorf(b)), lerpf(table[i + _high], table[i + _high + 1], b - floorf(b)), a - floorf(a))


## Straight out of the skin there.
func _way(side: float, z: float, y: float) -> Vector3:
	const E := 0.012
	var dz := (_wide_at(side, z + E, y) - _wide_at(side, z - E, y)) / E * 0.5
	var dy := (_wide_at(side, z, y + E) - _wide_at(side, z, y - E)) / E * 0.5
	return Vector3(side, -dy, -dz).normalized()


## How far a spot is from the nearest window or gun. The spot is on the skin.
func _room(p: Vector3) -> float:
	var out := 9.0
	if p.y > 0.8 and absf(p.x) < 0.5:
		out = _outside(_ceiling, p.z, p.x)
		return minf(out, Vector2(p.z - float(_dome[0]), p.x).length() - float(_dome[1]))
	if absf(p.x) > 0.4:
		var side := signf(p.x)
		for box: Array in _windows[side]:
			out = minf(out, _outside(box, p.z, p.y))
		var gun: Array = GUNS.left if side < 0.0 else GUNS.right
		out = minf(out, Vector2(p.z, p.y).distance_to(gun[0]) - 0.075)
	return out


func _on_bulge(p: Vector3) -> bool:
	var box: Array = _bulges[signf(p.x)] if p.x != 0.0 else []
	return box.size() > 0 and p.z > box[0] - 0.05 and p.z < box[2] + 0.04 and p.y > box[5] - 0.03 and p.y < box[6] + 0.03


func _outside(box: Array, u: float, v: float) -> float:
	var r: float = box[4]
	var x := absf(u - (float(box[0]) + float(box[1])) * 0.5) - (float(box[1]) - float(box[0])) * 0.5 + r
	var y := absf(v - (float(box[2]) + float(box[3])) * 0.5) - (float(box[3]) - float(box[2])) * 0.5 + r
	return Vector2(maxf(x, 0.0), maxf(y, 0.0)).length() + minf(maxf(x, y), 0.0) - r


# --- shapes ----------------------------------------------------------------------

## Strips between lines of points, with sharp folds along the lines. up: roughly
## which way strip number which faces at its start.
func _folded(kit: MeshKit, key: String, rows: Array[PackedVector3Array], up: Vector3, which := 0, closed := false) -> void:
	var many := rows[0].size()
	var last := many - (0 if closed else 1)
	var flip := (rows[which][1] - rows[which][0]).cross(rows[which + 1][0] - rows[which][0]).dot(up) < 0.0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var base := 0
	for r in rows.size() - 1:
		for i in many:
			var before := i - 1 if i > 0 else (many - 1 if closed else 0)
			var after := i + 1 if i < many - 1 else (0 if closed else i)
			var n := (rows[r][after] - rows[r][before] + rows[r + 1][after] - rows[r + 1][before]).cross(rows[r + 1][i] - rows[r][i]).normalized()
			for k in 2:
				st.set_normal(-n if flip else n)
				st.set_uv(Vector2(i * 0.02, (r + k) * 0.02))
				st.add_vertex(rows[r + k][i])
		for i in last:
			var a := base + i * 2
			var b := base + (i + 1) % many * 2
			for v: int in ([a, b, a + 1, b, b + 1, a + 1] if flip else [a, a + 1, b, b, a + 1, b + 1]):
				st.add_index(v)
		base += many * 2
	st.index()
	kit.add(key, st.commit(), Transform3D.IDENTITY)


## The same with soft folds. The rows go round, and the shape is closed.
func _soft(kit: MeshKit, key: String, rows: Array[PackedVector3Array], place: Transform3D) -> void:
	var many := rows[0].size()
	var middle := Vector3.ZERO
	for row in rows:
		middle += row[0] + row[many / 2]
	middle /= rows.size() * 2.0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := rows.size() / 2
	var test := (rows[half][1] - rows[half][0]).cross(rows[half + 1][0] - rows[half - 1][0])
	var flip := test.dot(rows[half][0] - middle) < 0.0
	for r in rows.size():
		for i in many:
			var across := rows[r][(i + 1) % many] - rows[r][posmod(i - 1, many)]
			var n := across.cross(rows[mini(r + 1, rows.size() - 1)][i] - rows[maxi(r - 1, 0)][i])
			if rows[r][0].distance_to(rows[r][many / 2]) < 1e-6:      # the row is a single point
				n = (rows[r][0] - middle) * (-1.0 if flip else 1.0)
			st.set_normal(-n.normalized() if flip else n.normalized())
			st.set_uv(Vector2(i / float(many), r * 0.1))
			st.add_vertex(rows[r][i])
	for r in rows.size() - 1:
		for i in many:
			var a := r * many + i
			var b := r * many + (i + 1) % many
			for v: int in ([a, b, a + many, b, b + many, a + many] if flip else [a, a + many, b, b, a + many, b + many]):
				st.add_index(v)
	kit.add(key, st.commit(), place)


## Turned on a lathe: pairs of how wide and how far along.
func _lathe(kit: MeshKit, key: String, profile: Array[Vector2], place: Transform3D, sides := 28) -> void:
	var rows: Array[PackedVector3Array] = []
	for p in profile:
		var row := PackedVector3Array()
		for i in sides:
			var a := i * TAU / sides
			row.append(Vector3(cos(a) * p.x, p.y, sin(a) * p.x))
		rows.append(row)
	_soft(kit, key, rows, place)


## A cushion: square with round corners, thicker in the middle, with a seam round it.
## bend curves it, as the back of a chair.
func _pad(key: String, place: Transform3D, half: Vector3, square := 3.2, bend := 0.0) -> void:
	var rows: Array[PackedVector3Array] = []
	var seam := PackedVector3Array()
	for step: Array in [[0.0, 1.0], [0.45, 0.98], [0.75, 0.90], [0.90, 0.74], [0.97, 0.48], [1.0, 0.0], [0.97, -0.48], [0.90, -0.74], [0.75, -0.90], [0.0, -0.95]]:
		var row := PackedVector3Array()
		for i in 48:
			var a := i * TAU / 48.0
			var x: float = signf(cos(a)) * pow(absf(cos(a)), 2.0 / square) * half.x * step[0]
			var z: float = signf(sin(a)) * pow(absf(sin(a)), 2.0 / square) * half.z * step[0]
			row.append(Vector3(x, half.y * float(step[1]) + bend * x * x, z))
			if step[1] == 0.48:
				seam.append(place * Vector3(x * 1.004, half.y * 0.50 + bend * x * x, z * 1.004))
		rows.append(row)
	_soft(_kit, key, rows, place)
	_kit.hose(key, seam, 0.0045, 8, true)


## A box with rounded edges.
func _case(key: String, place: Transform3D, size: Vector3, edge := 0.010) -> void:
	var rows: Array[PackedVector3Array] = []
	var h := size * 0.5
	for step: Array in [[-1.0, edge * 1.02, -1.0], [-1.0, edge, 0.0], [-0.7, edge * 0.3, 0.0], [0.0, 0.0, edge], [0.0, 0.0, size.y - edge], [0.7, edge * 0.3, size.y], [1.0, edge, size.y], [1.0, edge * 1.02, -1.0]]:
		var row := PackedVector3Array()
		var y: float = -h.y if step[2] == 0.0 or step[0] == -1.0 else h.y if step[0] == 1.0 or step[2] == size.y else float(step[2]) - h.y
		if absf(step[0]) == 0.7:
			y -= signf(step[0]) * edge * 0.3
		var sunk := 1.0 if step[2] != -1.0 else 0.0
		for corner: Array in [[1, 1, 0.0], [-1, 1, 0.5], [-1, -1, 1.0], [1, -1, 1.5]]:
			for k in 5:
				var a: float = (corner[2] + k / 8.0) * PI
				var x: float = corner[0] * (h.x - edge) + cos(a) * edge
				var z: float = corner[1] * (h.z - edge) + sin(a) * edge
				var t: float = step[1]
				row.append(Vector3(x - signf(x) * t, y, z - signf(z) * t) * Vector3(sunk, 1.0, sunk))
		rows.append(row)
	_folded_box(key, rows, place)


func _folded_box(key: String, rows: Array[PackedVector3Array], place: Transform3D) -> void:
	var placed: Array[PackedVector3Array] = []
	for row in rows:
		placed.append(place * row)
	_folded(_kit, key, placed, place.basis.x, 3, true)


func _rivet(kit: MeshKit, key: String, at: Vector3, out: Vector3, size := 0.0052) -> void:
	if _rivet_mesh == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_normal(Vector3.UP)
		st.add_vertex(Vector3(0, 0.55, 0))
		for i in 6:
			var a := i * TAU / 6.0
			st.set_normal(Vector3(cos(a), 0.45, sin(a)).normalized())
			st.add_vertex(Vector3(cos(a), -0.10, sin(a)))
		for i in 6:
			for v: int in [0, 1 + i, 1 + (i + 1) % 6]:
				st.add_index(v)
		_rivet_mesh = st.commit()
	kit.add(key, _rivet_mesh, Transform3D(MeshKit.aim(out).scaled(Vector3.ONE * size), at))


func _screw(key: String, at: Vector3, out: Vector3, size := 0.007) -> void:
	_kit.tube(key, at, at + out * size * 0.6, size, size * 0.9, 6)


## A smooth line through a few points.
func _curve(points: Array[Vector3], many := 24) -> PackedVector3Array:
	var out := PackedVector3Array()
	var last := points.size() - 1
	for i in many + 1:
		var t := i / float(many) * last
		var k := mini(int(t), last - 1)
		out.append(points[k].cubic_interpolate(points[k + 1], points[maxi(k - 1, 0)], points[mini(k + 2, last)], t - k))
	return out


func _words(text: String, place: Transform3D, tall: float, color: Color, wide := 0.0) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = 48
	label.outline_size = 0
	label.pixel_size = tall / 48.0
	label.modulate = color
	label.shaded = true
	label.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	label.double_sided = false
	label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	label.visibility_range_end = 6.0
	label.line_spacing = 2.0
	if wide > 0.0:
		label.width = wide / label.pixel_size
		label.autowrap_mode = TextServer.AUTOWRAP_WORD
	label.transform = place
	_hull.add_child(label)


# --- the shell -----------------------------------------------------------------------

## The outline of a window, as pairs of a spot and which way is out.
func _outline(box: Array) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = [PackedVector2Array(), PackedVector2Array()]
	var r: float = box[4]
	var corners := [Vector2(box[1] - r, box[3] - r), Vector2(box[0] + r, box[3] - r), Vector2(box[0] + r, box[2] + r), Vector2(box[1] - r, box[2] + r)]
	for c in 4:
		for k in 9:
			var way := Vector2.from_angle((c + k / 8.0) * PI * 0.5)
			out[0].append(corners[c] + way * r)
			out[1].append(way)
		var next: Vector2 = corners[(c + 1) % 4]
		var way := Vector2.from_angle((c + 1) * PI * 0.5)
		var cuts := maxi(int(corners[c].distance_to(next) / 0.04), 1)
		for k in range(1, cuts):
			out[0].append(corners[c].lerp(next, k / float(cuts)) + way * r)
			out[1].append(way)
	return out


func _add_frames() -> void:
	for side: float in [-1.0, 1.0]:
		for box: Array in _windows[side]:
			var small := float(box[1]) - float(box[0]) < 0.15 and float(box[3]) - float(box[2]) < 0.1
			_frame(func(p: Vector2, inset: float) -> Vector3: return _at(side, p.x, p.y, inset), box, 0.011 if small else 0.030, small)
	var roof := func(p: Vector2, inset: float) -> Vector3:
		return _hull.skin(p.x, atan2(p.y, 0.95), inset)
	_frame(roof, _ceiling, 0.030, false)
	var round_: Array = [float(_dome[0]) - float(_dome[1]), float(_dome[0]) + float(_dome[1]), -float(_dome[1]), _dome[1], _dome[1]]
	_frame(roof, round_, 0.028, false)
	# The rim where the glass begins.
	var rim := PackedVector3Array()
	for i in 96:
		rim.append(_hull.skin(FRONT + 0.006, i * TAU / 96.0, 0.016))
	_kit.hose("frame", rim, 0.012, 10, true)


## A riveted frame round a window, inside and out. spot gives the place for a point
## of the outline and how far inside the skin.
func _frame(spot: Callable, box: Array, wide: float, small: bool) -> void:
	var line := _outline(box)
	var many := line[0].size()
	var near: Vector3 = spot.call(line[0][0], 0.05)
	var into: Vector3 = (near - spot.call(line[0][0], 0.0)).normalized()
	# Inside: a flat ring with a raised lip round the pane.
	var rows: Array[PackedVector3Array] = []
	for step: Array in [[-0.0045, -0.002], [-0.0045, 0.011], [0.002, 0.0135], [0.007, 0.0100], [wide - 0.002, 0.0085], [wide, 0.0065], [wide + 0.001, -0.002]]:
		var row := PackedVector3Array()
		for i in many:
			row.append(spot.call(line[0][i] + line[1][i] * float(step[0]), step[1]))
		rows.append(row)
	_folded(_kit, "frame", rows, into, 3, true)
	# Outside: a thin strip.
	rows = []
	var strip := 0.010 if small else 0.021
	for step: Array in [[-0.003, 0.002], [-0.003, -0.0035], [strip - 0.001, -0.0035], [strip, 0.001]]:
		var row := PackedVector3Array()
		for i in many:
			row.append(spot.call(line[0][i] + line[1][i] * float(step[0]), step[1]))
		rows.append(row)
	_folded(_out, "drab", rows, -into, 1, true)
	var gone := 0.0
	for i in many:
		gone += line[0][i].distance_to(line[0][i - 1])
		if gone < (0.034 if small else 0.036):
			continue
		gone = 0.0
		var p := line[0][i] + line[1][i] * (0.0085 if small else wide * 0.60)
		var in_: Vector3 = spot.call(p, 0.009)
		_rivet(_kit, "rivets", in_, (spot.call(p, 0.05) - in_ as Vector3).normalized(), 0.0030 if small else 0.0050)
		p = line[0][i] + line[1][i] * strip * 0.5
		var out: Vector3 = spot.call(p, -0.0035)
		_rivet(_out, "drab", out, (spot.call(p, -0.05) - out as Vector3).normalized(), 0.0028 if small else 0.0040)


## Ribs round the fuselage and thin stringers along it, broken at the windows.
func _add_ribs() -> void:
	const HAT: Array[Vector2] = [Vector2(-0.034, 0.003), Vector2(-0.034, 0.0055), Vector2(-0.013, 0.006), Vector2(-0.011, 0.040), Vector2(-0.007, 0.044),
		Vector2(0.007, 0.044), Vector2(0.011, 0.040), Vector2(0.013, 0.006), Vector2(0.034, 0.0055), Vector2(0.034, 0.003)]
	for z in RIBS:
		var run := PackedFloat32Array()
		for i in 141:
			var a := lerpf(-2.42, 2.42, i / 140.0)
			var p := _hull.skin(z, a)
			var free := p.y > FLOOR - 0.02 and _room(p) > 0.050
			if free:
				run.append(a)
			if (not free or i == 140) and run.size() > 0:
				if run.size() > 3:
					_rib(z, run, HAT)
				run.clear()
	for degrees in range(-116, 117, 8):
		if absi(degrees) < 4:
			continue
		var a := deg_to_rad(degrees)
		var run := PackedFloat32Array()
		for i in 48:
			var z := lerpf(FRONT + 0.03, WALL, i / 47.0)
			var p := _hull.skin(z, a)
			var free := p.y > FLOOR + 0.02 and _room(p) > 0.042 and not _on_bulge(p)
			if free:
				run.append(z)
			if (not free or i == 47) and run.size() > 0:
				if run.size() > 2:
					_stringer(a, run)
				run.clear()


func _rib(z: float, run: PackedFloat32Array, hat: Array[Vector2]) -> void:
	var rows: Array[PackedVector3Array] = []
	for h in hat:
		var row := PackedVector3Array()
		for a in run:
			row.append(_hull.skin(clampf(z + h.x, FRONT, WALL), a, h.y))
		rows.append(row)
	var top := _hull.skin(z, run[0], 1.0) - _hull.skin(z, run[0])
	_folded(_kit, "frame", rows, top, 4)
	# Its ends, and the rivets on both sides.
	for a: float in [run[0], run[run.size() - 1]]:
		_kit.bar("frame", _hull.skin(z - 0.011, a, 0.022), _hull.skin(z + 0.011, a, 0.022), 0.003, 0.040, top)
	var gone := 0.02
	for i in range(1, run.size()):
		gone += _hull.skin(z, run[i]).distance_to(_hull.skin(z, run[i - 1]))
		if gone > 0.032:
			gone = 0.0
			for off: float in [-0.024, 0.024]:
				var at := _hull.skin(clampf(z + off, FRONT, WALL), run[i], 0.0060)
				_rivet(_kit, "rivets", at, (_hull.skin(z, run[i], 0.3) - _hull.skin(z, run[i])).normalized(), 0.0046)


func _stringer(a: float, run: PackedFloat32Array) -> void:
	var rows: Array[PackedVector3Array] = []
	var one := 1.0 / _hull.skin(run[0], a).distance_to(Vector3(0, _hull.middle(run[0]), run[0]))
	for h: Vector2 in [Vector2(-0.013, 0.003), Vector2(-0.013, 0.005), Vector2(-0.006, 0.0055), Vector2(-0.005, 0.017), Vector2(0.005, 0.017), Vector2(0.006, 0.0055), Vector2(0.013, 0.005), Vector2(0.013, 0.003)]:
		var row := PackedVector3Array()
		for z in run:
			row.append(_hull.skin(z, a + h.x * one, h.y))
		rows.append(row)
	_folded(_kit, "frame", rows, _hull.skin(run[0], a, 1.0) - _hull.skin(run[0], a), 3)


## The bulkhead at the back, with the way through to the cockpit's underside.
func _add_wall() -> void:
	var door := [0.055, 0.535, -0.400, 0.590, 0.07]       # x and y
	var line := _outline([door[0], door[1], door[2], door[3], door[4]])
	var many := line[0].size()
	var middle := Vector2(0.295, 0.095)
	var rows: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
	for i in many:
		var way := (line[0][i] - middle).normalized()
		rows[0].append(Vector3(line[0][i].x, line[0][i].y, WALL))
		var far := 0.0
		var p := middle
		while far < 2.5:              # out to the skin or the floor
			far += 0.02
			p = middle + way * far
			var off := Vector2(p.x, p.y - _hull.middle(WALL))
			var edge := _hull.skin(WALL, atan2(off.x, off.y), 0.022)
			if off.length() > Vector2(edge.x, edge.y - _hull.middle(WALL)).length() or p.y < FLOOR:
				break
		rows[1].append(Vector3(p.x, maxf(p.y, FLOOR), WALL))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in many:
		var k := (i + 1) % many
		for p: Vector3 in [rows[0][i], rows[1][i], rows[0][k], rows[0][k], rows[1][i], rows[1][k]]:
			st.set_normal(Vector3(0, 0, -1))
			st.set_uv(Vector2(p.x, p.y + 0.35))
			st.add_vertex(p)
	st.index()
	_kit.add("wall", st.commit(), Transform3D.IDENTITY)
	# The door and its frame.
	var frame := PackedVector3Array()
	for i in many:
		frame.append(Vector3(line[0][i].x, line[0][i].y, WALL - 0.008))
	_kit.hose("frame", frame, 0.014, 10, true)
	var half := Vector2(door[1] - door[0], door[3] - door[2]) * 0.5
	_case("frame", Transform3D(Basis.IDENTITY, Vector3(door[0] + half.x, door[2] + half.y, WALL + 0.004)), Vector3(half.x * 2.0, half.y * 2.0, 0.018), 0.008)
	for y: float in [-0.22, 0.095, 0.41]:
		_case("frame", Transform3D(Basis.IDENTITY, Vector3(door[0] + half.x, y, WALL - 0.010)), Vector3(half.x * 1.75, 0.045, 0.016), 0.006)
	_kit.tube("steel", Vector3(0.115, 0.17, WALL - 0.005), Vector3(0.115, 0.17, WALL - 0.045), 0.010, -1.0, 16)
	_kit.pill("steel", Vector3(0.115, 0.17, WALL - 0.045), Vector3(0.185, 0.17, WALL - 0.045), 0.009)
	for y: float in [-0.25, 0.44]:
		_kit.tube("steel", Vector3(0.545, y - 0.04, WALL - 0.016), Vector3(0.545, y + 0.04, WALL - 0.016), 0.010, -1.0, 14)
	# Stiffeners on the wall.
	for x: float in [-0.20, -0.52, -0.84, 0.72, 0.96]:
		var high := _hull.middle(WALL) + sqrt(maxf(1.15 * 1.15 - x * x, 0.0)) - 0.06
		var low := maxf(FLOOR, _hull.middle(WALL) - sqrt(maxf(1.02 * 1.02 - x * x, 0.0)) + 0.06)
		_kit.box("frame", Vector3(x, (low + high) * 0.5, WALL - 0.010), Vector3(0.022, high - low, 0.020))


## Dark boards, and the bare metal platform under the bombsight.
func _add_floor() -> void:
	var z := WALL
	while z > FRONT + 0.05:
		var next := maxf(z - 0.33, FRONT)
		if next < FRONT + 0.05:
			next = FRONT
		var half := minf(_hull._half_width(FLOOR, z), _hull._half_width(FLOOR, next))
		_kit.box("deck", Vector3(0, FLOOR - 0.02, (z + next) * 0.5), Vector3(half * 2.0, 0.04, z - next - 0.003))
		for x: float in [-0.36, -0.12, 0.12, 0.36]:
			for off: float in [0.03, -0.03]:
				_rivet(_kit, "steel", Vector3(x, FLOOR, z - 0.03 if off > 0.0 else next + 0.03), Vector3.UP, 0.007)
		z = next
	# The platform. Its edge bulges to the back, over the chin turret's drum.
	var rows: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
	var wide: float = _hull._half_width(FLOOR + PLATE, FRONT + 0.01) - 0.02
	for i in 33:
		var x := lerpf(-wide, wide, i / 32.0)
		var back := -11.10 - 0.16 * pow(absf(x) / wide, 2.4)
		rows[0].append(Vector3(x, FLOOR + PLATE, FRONT - 0.02))
		rows[1].append(Vector3(x, FLOOR + PLATE, back - 0.008))
		rows[2].append(Vector3(x, FLOOR + PLATE - 0.007, back))
		rows[3].append(Vector3(x, FLOOR - 0.005, back))
		if i % 2 == 1:
			_rivet(_kit, "bare", Vector3(x, FLOOR + PLATE, back - 0.024), Vector3.UP, 0.0048)
	_folded(_kit, "bare", rows, Vector3.UP, 0)
	for x: float in [-0.26, 0.05]:       # seams in the sheet
		_kit.box("edge", Vector3(x, FLOOR + PLATE + 0.001, -11.27), Vector3(0.030, 0.003, 0.30))
		for k in 7:
			for off: float in [-0.009, 0.009]:
				_rivet(_kit, "bare", Vector3(x + off, FLOOR + PLATE + 0.0025, -11.14 - k * 0.042), Vector3.UP, 0.0036)


# --- the cheek guns ------------------------------------------------------------------

func _add_gun(side: float) -> void:
	var setup: Array = GUNS.left if side < 0.0 else GUNS.right
	var spot: Vector2 = setup[0]
	var at := _at(side, spot.x, spot.y)
	var out := _way(side, spot.x, spot.y)
	var turn := Basis.from_euler(Vector3(setup[1].y, -float(setup[1].x) * side, 0))
	var gun := _hull._prop("waist_gun_top", at + turn * Vector3(0, -Hull.GUN_TILTS_AT, GUN_IN), turn * Basis(Vector3.UP, PI))
	gun.set_meta("reaches_out", true)
	_repaint(gun)
	# The ball it swings in, in a riveted ring on the skin.
	var plate := Transform3D(MeshKit.aim(out), at)
	_lathe(_out, "drab", [Vector2(0.0, -0.004), Vector2(0.090, -0.004), Vector2(0.090, 0.004), Vector2(0.086, 0.007), Vector2(0.066, 0.008), Vector2(0.062, 0.015), Vector2(0.056, 0.016), Vector2(0.052, 0.008), Vector2(0.0, 0.006)], plate, 40)
	_out.ball("gun", at, Vector3.ONE * 0.102)
	var ahead := -turn.z
	_out.tube("gun", at + ahead * 0.030, at + ahead * 0.066, 0.042, 0.036, 24)
	_lathe(_kit, "frame", [Vector2(0.0, 0.002), Vector2(0.092, 0.002), Vector2(0.092, -0.010), Vector2(0.088, -0.013), Vector2(0.068, -0.014), Vector2(0.064, -0.024), Vector2(0.056, -0.025), Vector2(0.050, -0.012), Vector2(0.0, -0.010)], plate, 40)
	_kit.ball("gun", at - out * 0.028, Vector3.ONE * 0.100)
	for i in 12:
		var a := i * TAU / 12.0
		var way := plate.basis * Vector3(cos(a), 0, sin(a))
		_rivet(_out, "drab", at + way * 0.077 + out * 0.0075, out, 0.0050)
		_rivet(_kit, "edge", at + way * 0.079 - out * 0.0135, -out, 0.0050)
	# A cradle: two arms from the ball to a clamp under the receiver.
	var inner := at - ahead * 0.045
	var clamp_ := at - ahead * 0.20 - turn.y * 0.012
	for x: float in [-1.0, 1.0]:
		_kit.bar("gun", inner + turn.x * x * 0.050 - turn.y * 0.02, clamp_ + turn.x * x * 0.066 - turn.y * 0.035, 0.024, 0.009, turn.x)
		_kit.tube("steel", clamp_ + turn.x * x * 0.062 - turn.y * 0.035, clamp_ + turn.x * x * 0.080 - turn.y * 0.035, 0.011, 0.010, 6)
	_kit.bar("gun", clamp_ + turn.x * 0.068 - turn.y * 0.047, clamp_ - turn.x * 0.068 - turn.y * 0.047, 0.030, 0.010, turn.y)
	# Two elastic cords from the roof carry its weight.
	var hold := at - ahead * 0.40 + turn.y * 0.055
	for reach_: Array in [[0.42, -0.20], [0.66, 0.24]]:
		var hook := _hull.skin(clampf(hold.z + float(reach_[1]), -11.30, -9.90), side * float(reach_[0]), 0.050)
		var way := (hook - hold).normalized()
		_kit.tube("strap", hold + way * 0.05, hook - way * 0.05, 0.0075, -1.0, 10)
		for end: Array in [[hold, way], [hook, -way]]:
			_kit.tube("steel", end[0], (end[0] as Vector3) + (end[1] as Vector3) * 0.065, 0.0035, 0.009, 10)
		_kit.tube("steel", hook, hook - way * 0.006 + (hook - Vector3(0, _hull.middle(hook.z), hook.z)).normalized() * 0.045, 0.006, -1.0, 8)
	_kit.tube("steel", hold - turn.x * 0.05, hold + turn.x * 0.05, 0.006, -1.0, 10)
	_kit.box("gun", hold - turn.y * 0.02, Vector3(0.030, 0.05, 0.030), turn)
	_add_belt(side, at, turn)


## Paints a model like the rest of the nose, with grips that are nearly black from use.
func _repaint(prop: Node3D) -> void:
	const PAINTS := {"wood": "grip", "brown": "grip", "boot": "grip", "rim": "steel", "blued": "gun", "worn": "gun", "ink": "panel", "steel": "alloy", "green": "olive"}
	for part: MeshInstance3D in prop.find_children("*", "MeshInstance3D", true, false):
		var look := part.mesh.surface_get_material(0).resource_name.trim_prefix("prop_")
		if PAINTS.has(look):
			part.material_override = _kit.look(PAINTS[look])


## The belt goes from the gun down in a loop and up into its box.
func _add_belt(side: float, at: Vector3, turn: Basis) -> void:
	var out := turn.x * side                       # towards the wall
	var feed := at + turn * Vector3(side * 0.062, 0.022, 0.300)
	var ammo := feed + out * (0.115 if side < 0.0 else 0.190) + Vector3(0, -0.36, 0) - turn.z * 0.0
	if side < 0.0:
		ammo = feed + out * 0.10 + Vector3(0, -0.40, 0) + turn.z * 0.02
	# Not through the wall: pull the box in until it is clear of it.
	var size := Vector3(0.165, 0.200, 0.300) if side < 0.0 else Vector3(0.180, 0.270, 0.310)
	var flat := Basis(Vector3.UP, atan2(turn.z.x, turn.z.z))
	for k in 30:
		var most := 0.0
		for x: float in [-0.5, 0.5]:
			for y: float in [-0.5, 0.5]:
				for z: float in [-0.5, 0.5]:
					var p := ammo + flat * (size * Vector3(x, y, z))
					if p.y > _low:
						most = maxf(most, absf(p.x) - _wide_at(side, p.z, p.y) + 0.030)
					else:
						var edge := _hull.skin(p.z, atan2(p.x, p.y - _hull.middle(p.z)), 0.030)
						most = maxf(most, absf(p.x) - absf(edge.x) if absf(p.x) > absf(edge.x) else 0.0)
		if most <= 0.0:
			break
		ammo.x -= side * minf(most, 0.02)
	var mouth := ammo + flat * Vector3(-side * size.x * 0.12, size.y * 0.5, 0)
	var line := Curve3D.new()
	line.bake_interval = 0.01
	var low := minf(feed.y, mouth.y) - (0.13 if side < 0.0 else 0.25)
	var near := feed - out * 0.0
	var inward := -out
	# Out of the gun's side, over a roller, down, round and up over the edge of the box.
	var bottom := Vector3((near.x + mouth.x) * 0.5, low, (near.z + mouth.z) * 0.5) + inward * 0.085
	line.add_point(near, Vector3.ZERO, out * 0.035 + Vector3(0, 0.010, 0))
	line.add_point(near + out * 0.045 + Vector3(0, -0.055, 0), Vector3(0, 0.030, 0), Vector3(0, -0.06, 0) + inward * 0.02)
	line.add_point(bottom, inward * 0.045 + Vector3(0, 0.05, 0), out * 0.050 - Vector3(0, 0.012, 0))
	line.add_point(mouth + Vector3(0, 0.050, 0) + inward * 0.02, inward * 0.045 + Vector3(0, -0.055, 0), out * 0.030 + Vector3(0, 0.020, 0))
	line.add_point(mouth + Vector3(0, -0.03, 0) + out * 0.035, Vector3(0, 0.05, 0), Vector3.ZERO)
	var gone := 0.004
	while gone < line.get_baked_length():
		var p := line.sample_baked(gone, true)
		var along := (line.sample_baked(gone + 0.006, true) - line.sample_baked(maxf(gone - 0.006, 0.0), true)).normalized()
		var nose := (-turn.z - along * along.dot(-turn.z)).normalized()        # the bullets point forward
		_rounds.append(Transform3D(Basis(along, nose, along.cross(nose)), p))
		gone += ROUND_APART
	# The box: folded steel with ribs, clasps and a lid that stands open.
	var place := Transform3D(flat, ammo)
	_case("ammo", place, size, 0.009)
	for y: float in [-0.36, 0.40]:
		_case("ammo", place * Transform3D(Basis.IDENTITY, Vector3(0, y * size.y, 0)), Vector3(size.x + 0.010, 0.014, size.z + 0.010), 0.004)
	_kit.box("black", place * Vector3(-side * size.x * 0.10, size.y * 0.5 + 0.0012, 0), Vector3(size.x * 0.66, 0.003, size.z * 0.80), flat)
	var hinge := place * Vector3(side * size.x * 0.5, size.y * 0.5 + 0.004, 0)
	var lid := flat * Basis(Vector3.BACK, -side * 1.15)
	_case("ammo", Transform3D(lid, hinge + lid * Vector3(-side * size.x * 0.22, 0.0, 0)), Vector3(size.x * 0.44, 0.007, size.z), 0.003)
	for z: float in [-0.32, 0.32]:
		_kit.box("steel", place * Vector3(-side * (size.x * 0.5 + 0.004), size.y * 0.24, z * size.z), Vector3(0.006, 0.055, 0.024), flat)
	# A bracket to the wall, and stencilled letters.
	for z: float in [-0.38, 0.38]:
		var foot := place * Vector3(side * size.x * 0.5, -size.y * 0.42, z * size.z)
		var y := maxf(foot.y, _low + 0.01)
		var wall := _at(side, foot.z, y, 0.018)
		_kit.tube("frame", foot, wall, 0.011, -1.0, 10)
	var face := flat * Basis(Vector3.UP, -side * PI * 0.5)
	_words("AMMUNITION\nCAL .50\nLINKED", Transform3D(face, place * Vector3(-side * (size.x * 0.5 + 0.0015), -0.015, 0)), 0.026, Color(0.62, 0.52, 0.20))
	# Where the belt goes into the gun: a short guide with a roller.
	_kit.box("gun", feed - out * 0.004 + turn.y * 0.030, Vector3(0.030, 0.008, 0.150), turn)
	_kit.tube("steel", feed + out * 0.024 - turn.y * 0.028 + turn.z * 0.078, feed + out * 0.024 - turn.y * 0.028 - turn.z * 0.078, 0.009, -1.0, 14)


## All the cartridges in one go: brass, copper and the steel links between them.
func _add_rounds(parent: Node3D) -> void:
	var mesh := ArrayMesh.new()
	var brass := MeshKit.new()
	_lathe(brass, "brass", [Vector2(0.0, -0.068), Vector2(0.0100, -0.068), Vector2(0.0102, -0.066), Vector2(0.0086, -0.063), Vector2(0.0102, -0.060), Vector2(0.0098, 0.004), Vector2(0.0070, 0.015), Vector2(0.0069, 0.030), Vector2(0.0, 0.030)], Transform3D.IDENTITY, 10)
	_lathe(brass, "copper", [Vector2(0.0, 0.028), Vector2(0.0064, 0.028), Vector2(0.0064, 0.040), Vector2(0.0050, 0.055), Vector2(0.0026, 0.066), Vector2(0.0, 0.070)], Transform3D.IDENTITY, 8)
	brass.tube("link", Vector3(0, -0.044, 0), Vector3(0, -0.028, 0), 0.0120, -1.0, 10)
	brass.tube("link", Vector3(0, -0.012, 0), Vector3(0, 0.002, 0), 0.0120, -1.0, 10)
	brass.box("link", Vector3(ROUND_APART * 0.5, -0.021, 0.0105), Vector3(ROUND_APART, 0.016, 0.0020))
	var looks := {"brass": Materials.painted(Color(0.50, 0.385, 0.195), 0.04, 0.80, 0.36), "copper": Materials.painted(Color(0.40, 0.245, 0.165), 0.03, 0.78, 0.38),
		"link": Materials.painted(Color(0.20, 0.20, 0.205), 0.05, 0.70, 0.40)}
	for key: String in looks:
		var st: SurfaceTool = brass._tools[key]
		st.commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, looks[key])
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = mesh
	many.instance_count = _rounds.size()
	for i in _rounds.size():
		many.set_instance_transform(i, _rounds[i])
	var node := MultiMeshInstance3D.new()
	node.name = "belts"
	node.multimesh = many
	parent.add_child(node)


# --- furniture --------------------------------------------------------------------------

## A swivel chair on a post: a round or square cushion, and a padded back on a steel strap.
func _chair(foot: Vector3, high: float, facing: float, wide: float, square: float, back_high: float) -> void:
	var turn := Basis(Vector3.UP, facing)
	_lathe(_kit, "olive", [Vector2(0.0, 0.0), Vector2(0.100, 0.0), Vector2(0.100, 0.008), Vector2(0.055, 0.016), Vector2(0.040, 0.040), Vector2(0.0, 0.040)], Transform3D(turn, foot), 32)
	for i in 6:
		var a := i * TAU / 6.0
		_screw("steel", foot + Vector3(cos(a) * 0.080, 0.009, sin(a) * 0.080), Vector3.UP)
	var seat := foot + Vector3(0, high, 0)
	_kit.tube("black", foot + Vector3(0, 0.03, 0), seat - Vector3(0, 0.09, 0), 0.027, -1.0, 24)
	_kit.tube("steel", foot + Vector3(0, high * 0.42, 0), foot + Vector3(0, high * 0.42 + 0.035, 0), 0.034, -1.0, 24)
	_kit.tube("steel", foot + turn * Vector3(0.030, high * 0.42 + 0.018, 0), foot + turn * Vector3(0.085, high * 0.42 + 0.018, 0), 0.006, -1.0, 10)
	_kit.ball("rubber", foot + turn * Vector3(0.090, high * 0.42 + 0.018, 0), Vector3.ONE * 0.022)
	_kit.tube("black", seat - Vector3(0, 0.090, 0), seat - Vector3(0, 0.066, 0), 0.030, 0.085, 28)
	_case("black", Transform3D(turn, seat - Vector3(0, 0.061, 0)), Vector3(wide * 1.5, 0.014, wide * 1.5), 0.006)
	_pad("pad", Transform3D(turn, seat - Vector3(0, 0.026, 0)), Vector3(wide, 0.034, wide * 0.94), square)
	# The strap from under the seat up to the back.
	var strap := PackedVector3Array()
	for p: Vector3 in _curve([Vector3(0, -0.063, 0.05), Vector3(0, -0.063, wide * 0.80), Vector3(0, -0.035, wide + 0.050), Vector3(0, back_high * 0.55, wide + 0.066), Vector3(0, back_high, wide + 0.066)], 22):
		strap.append(seat + turn * p)
	for i in strap.size() - 1:
		var along := (strap[i + 1] - strap[i]).normalized()
		_kit.bar("black", strap[i] - along * 0.002, strap[i + 1] + along * 0.002, 0.044, 0.008, along.cross(turn.x))
	var upright := turn * Basis(Vector3.RIGHT, -PI * 0.5 + 0.10)
	_pad("pad", Transform3D(upright, seat + turn * Vector3(0, back_high, wide + 0.030)), Vector3(wide * 0.94, 0.027, 0.088), 2.8, 0.55)
	for y: float in [-0.022, 0.022]:
		_screw("steel", seat + turn * Vector3(0, back_high + y, wide + 0.069), turn.z)


func _add_seats() -> void:
	var bombardier: Vector3 = _hull.stations.bombardier.seat
	var navigator: Vector3 = _hull.stations.navigator.seat
	_chair(Vector3(bombardier.x + 0.02, FLOOR, bombardier.z + 0.02), 0.385, 0.0, 0.175, 2.0, 0.30)
	_chair(Vector3(navigator.x + 0.02, FLOOR, navigator.z), 0.385, PI * 0.5, 0.180, 3.4, 0.30)


const TABLE := Vector3(-0.275, 0.148, 0)         # its edge and its top
const TABLE_FRONT := -10.36
const TABLE_BACK := WALL - 0.006

## The navigator's table, with a riveted metal edge towards the chair.
func _add_table() -> void:
	var top: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
	for i in 21:
		var z := lerpf(TABLE_BACK, TABLE_FRONT, i / 20.0)
		var wall := _at(-1.0, z, TABLE.y, 0.018).x
		top[0].append(Vector3(wall, TABLE.y - 0.026, z))
		top[1].append(Vector3(wall, TABLE.y, z))
		top[2].append(Vector3(TABLE.x, TABLE.y, z))
		top[3].append(Vector3(TABLE.x, TABLE.y - 0.026, z))
	_folded(_kit, "deck", top, Vector3.UP, 1)
	_folded(_kit, "deck", [top[3], top[0]], Vector3.DOWN, 0)
	var corner := 0.030
	# An angle of bare metal along the near edge and round the front.
	var edge := PackedVector3Array()
	for i in 13:
		edge.append(Vector3(TABLE.x, TABLE.y, lerpf(TABLE_BACK, TABLE_FRONT + corner, i / 12.0)))
	for i in range(1, 8):
		var a := i / 8.0 * PI * 0.5
		edge.append(Vector3(TABLE.x - corner + cos(a) * corner, TABLE.y, TABLE_FRONT + corner - sin(a) * corner))
	var far := _at(-1.0, TABLE_FRONT, TABLE.y, 0.02).x
	for i in 9:
		edge.append(Vector3(lerpf(TABLE.x - corner, far, i / 8.0), TABLE.y, TABLE_FRONT))
	var rows: Array[PackedVector3Array] = []
	for step: Array in [[-0.034, 0.0005], [-0.034, 0.0030], [0.002, 0.0030], [0.006, -0.001], [0.006, -0.046], [0.002, -0.048], [-0.002, -0.046]]:
		var row := PackedVector3Array()
		for i in edge.size():
			var along := (edge[mini(i + 1, edge.size() - 1)] - edge[maxi(i - 1, 0)]).normalized()
			var out := along.cross(Vector3.UP)
			row.append(edge[i] + out * float(step[0]) + Vector3(0, step[1], 0))
		rows.append(row)
	_folded(_kit, "edge", rows, Vector3.UP, 1)
	for i in 8:
		var z := lerpf(TABLE_BACK - 0.03, TABLE_FRONT + 0.05, i / 7.0)
		_kit.tube("steel", Vector3(TABLE.x + 0.005, TABLE.y - 0.022, z), Vector3(TABLE.x + 0.010, TABLE.y - 0.022, z), 0.0085, 0.0075, 16)
		_rivet(_kit, "edge", Vector3(TABLE.x - 0.020, TABLE.y + 0.0030, z + 0.02), Vector3.UP, 0.0045)
	# A pierced leg at the front, and a brace to the wall.
	var foot := Vector3(-0.36, FLOOR, TABLE_FRONT + 0.05)
	_kit.tube("black", foot, foot + Vector3(0, TABLE.y - FLOOR - 0.03, 0), 0.021, -1.0, 20)
	_kit.tube("black", foot, foot + Vector3(0, 0.010, 0), 0.050, 0.046, 24)
	_kit.tube("black", foot + Vector3(0, TABLE.y - FLOOR - 0.055, 0), foot + Vector3(0, TABLE.y - FLOOR - 0.026, 0), 0.030, 0.052, 24)
	for i in 5:
		var y := FLOOR + 0.12 + i * 0.085
		_kit.tube("steel", Vector3(foot.x - 0.022, y, foot.z), Vector3(foot.x + 0.022, y, foot.z), 0.006, -1.0, 10)
	# Under it: the radio compass and its cables.
	var set_ := Vector3(-0.60, -0.115, WALL - 0.110)
	_case("black", Transform3D(Basis.IDENTITY, set_), Vector3(0.40, 0.20, 0.20), 0.012)
	_kit.tube("steel", set_ + Vector3(-0.07, 0.01, -0.100), set_ + Vector3(-0.07, 0.01, -0.108), 0.054, 0.052, 32)
	_hull._add_gauge("", set_ + Vector3(-0.07, 0.01, -0.1095), 0.046, Basis(Vector3.UP, PI), 0.35)
	for k: Array in [[0.07, 0.045, 0.017], [0.13, 0.045, 0.017], [0.07, -0.035, 0.022], [0.13, -0.035, 0.013]]:
		var p := set_ + Vector3(k[0], k[1], -0.100)
		_kit.tube("rubber", p, p + Vector3(0, 0, -0.020), k[2], float(k[2]) * 0.88, 20)
		_kit.box("white", p + Vector3(0, float(k[2]) * 0.55, -0.0205), Vector3(0.002, float(k[2]) * 0.7, 0.001))
	for x: float in [-0.12, 0.0, 0.10]:
		var plug := set_ + Vector3(x, -0.10, 0.02)
		_kit.hose("rubber", _curve([plug, plug + Vector3(0, -0.06, -0.02), plug + Vector3(-0.05, -0.15, 0.03), plug + Vector3(0.02, -0.21, 0.08)], 16), 0.0075, 10)
	for x: float in [-0.18, 0.18]:
		_kit.box("frame", set_ + Vector3(x, -0.108, 0), Vector3(0.022, 0.014, 0.22))


# --- the bombardier's corner --------------------------------------------------------------

func _add_bombardier() -> void:
	var corner := _hull._prop("b17_nose", Vector3(0, FLOOR, B17Guns.NOSE_ROOM), Basis.IDENTITY, 0.95)
	_repaint(corner)
	# The two grips of the yoke that steers the chin turret.
	var holds: Array[Transform3D] = []
	for x: float in [0.288, 0.516]:
		holds.append(Transform3D(Basis.IDENTITY, corner.transform * Vector3(x, 0.721, -1.359)))
	_hull._grips["bombardier"] = {"node": _hull, "at": holds, "post": "grip"}
	# The control panel hangs on the left wall, facing the seat.
	const SIZE := 0.86
	var middle := Vector3(-0.480, 0.749, -0.742)        # of the model
	var at := Vector3(-0.618, -0.115, -10.975)
	var turn := Basis(Vector3.UP, PI * 0.5 - 0.12) * Basis(Vector3.RIGHT, -0.16)
	_repaint(_hull._prop("b17_nose_panel", at - turn * middle * SIZE, turn, SIZE))
	for z: float in [-0.13, 0.13]:
		for y: float in [-0.10, 0.11]:
			var from := at + turn * Vector3(z, y, -0.05)
			_kit.tube("frame", from, _at(-1.0, from.z, clampf(from.y, _low + 0.01, 0.1), 0.020), 0.010, -1.0, 10)
	for k in 4:
		var plug := at + turn * Vector3(-0.12 + k * 0.045, -0.19, -0.03)
		_kit.hose("rubber" if k % 2 else "copper", _curve([plug, plug + Vector3(0.0, -0.05, 0.01), plug + Vector3(0.05, -0.115, 0.05 + k * 0.02), Vector3(-0.54, FLOOR + 0.008, -10.86 + k * 0.03)], 14), 0.0070, 10)
	# Its lamp, on a bent arm.
	var lamp := at + turn * Vector3(0.17, 0.20, -0.02)
	_kit.hose("rubber", _curve([lamp, lamp + Vector3(0.02, 0.05, 0), lamp + Vector3(0.07, 0.065, 0), lamp + Vector3(0.10, 0.040, 0)], 14), 0.0055, 10)
	_kit.tube("olive", lamp + Vector3(0.095, 0.046, 0), lamp + Vector3(0.115, 0.012, 0), 0.012, 0.026, 20)
	# The yoke of the chin turret hangs on a bent arm from a post on the right.
	var post := Vector3(0.515, FLOOR + PLATE - 0.01, -11.175)
	_kit.tube("black", post, post + Vector3(0, 0.014, 0), 0.052, 0.047, 28)
	_kit.tube("black", post + Vector3(0, 0.014, 0), post + Vector3(0, 0.085, 0), 0.031, 0.027, 24)
	_kit.tube("steel", post + Vector3(-0.040, 0.060, 0), post + Vector3(0.040, 0.060, 0), 0.011, -1.0, 16)
	var arm := _curve([post + Vector3(0, 0.07, 0), post + Vector3(0.012, 0.24, 0.0), post + Vector3(0.012, 0.44, 0.012), post + Vector3(-0.010, 0.565, 0.050), post + Vector3(-0.075, 0.628, 0.110)], 40)
	_kit.hose("black", arm, 0.0165, 16)
	_kit.tube("steel", arm[18], arm[21], 0.0205, -1.0, 20)
	_kit.ball("black", arm[40], Vector3.ONE * 0.048)
	_kit.tube("black", arm[40], Vector3(0.400, 0.222, -11.030), 0.013, 0.011, 16)
	var cable := PackedVector3Array()
	for i in 41:
		var t := i / 40.0
		cable.append(arm[i] + Vector3(0.024 + 0.022 * sin(t * PI * 3.0), 0, 0.016 + 0.010 * cos(t * 9.0)))
	_kit.hose("rubber", cable, 0.0065, 10)
	for i: int in [8, 24, 34]:
		_kit.tube("steel", arm[i], arm[i + 1], 0.0190, -1.0, 16)
	# A stencilled plate in the roof, right of the window.
	var a := 0.56
	var spot := _hull.skin(-11.02, a, 0.050)
	var ahead := (_hull.skin(-11.06, a, 0.050) - _hull.skin(-10.98, a, 0.050)).normalized()
	var down := (Vector3(0, _hull.middle(-11.02), -11.02) - spot).normalized()
	down = (down - ahead * down.dot(ahead)).normalized()
	var plate := Transform3D(Basis(ahead.cross(down), ahead, down), spot)
	_case("black", plate, Vector3(0.215, 0.150, 0.005), 0.002)
	_words("CHIN TURRET\nTurn on MASTER switch. Unlock arm and swing\nit to the middle. Hold both grips to run.\nStow arm to the RIGHT before leaving the seat.\nDo not fire with guns inside 5 deg. of level aft.",
		plate * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.0032)), 0.0085, Color(0.62, 0.62, 0.55))


# --- the right wall ---------------------------------------------------------------------------

func _add_right_side() -> void:
	# Three oxygen bottles under the window, in a rack.
	for i in 3:
		var z := -11.055 + i * 0.150
		var foot := Vector3(2.0, -0.275, z)
		foot.x = minf(foot.x, _hull._half_width(-0.29, z) - 0.090)
		_lathe(_kit, "bottle", [Vector2(0.0, 0.0), Vector2(0.030, 0.003), Vector2(0.052, 0.016), Vector2(0.063, 0.042), Vector2(0.065, 0.075), Vector2(0.065, 0.185), Vector2(0.060, 0.218),
			Vector2(0.044, 0.242), Vector2(0.024, 0.254), Vector2(0.018, 0.262), Vector2(0.0, 0.262)], Transform3D(Basis.IDENTITY, foot), 32)
		_kit.tube("steel", foot + Vector3(0, 0.255, 0), foot + Vector3(0, 0.282, 0), 0.013, -1.0, 16)
		_kit.tube("black", foot + Vector3(0, 0.280, 0), foot + Vector3(0, 0.300, 0), 0.024, 0.021, 20)
		_kit.tube("steel", foot + Vector3(0, 0.270, 0), foot + Vector3(-0.030, 0.270, 0.012), 0.006, -1.0, 10)
		_kit.tube("black", foot + Vector3(-0.026, 0.270, 0.004), foot + Vector3(-0.036, 0.270, 0.016), 0.015, -1.0, 18)
		for y: float in [0.060, 0.175]:
			_kit.tube("steel", foot + Vector3(0, y, 0), foot + Vector3(0, y + 0.016, 0), 0.0668, -1.0, 32)
			_kit.tube("frame", foot + Vector3(0.050, y + 0.008, 0), _at(1.0, z, maxf(foot.y + y, _low + 0.01), 0.014) - Vector3(0.012, 0, 0), 0.010, -1.0, 10)
		_words("OXYGEN", Transform3D(Basis(Vector3.UP, -PI * 0.5), foot + Vector3(-0.0660, 0.125, 0)), 0.017, Color(0.05, 0.05, 0.05))
		_kit.box("frame", foot - Vector3(0.0, 0.007, 0), Vector3(0.150, 0.012, 0.152))
	# The warm air duct: down the wall behind the window, then forward to the glass.
	var line := PackedVector3Array()
	var away := PackedVector3Array()
	for i in 24:
		var a := lerpf(0.66, 1.70, i / 23.0)
		if _hull.skin(-10.735, a).y < 0.045 + 0.085:
			break
		line.append(_hull.skin(-10.735, a, 0.036))
		away.append(-Vector3(sin(a), cos(a), 0))
	var y0 := line[line.size() - 1].y
	for i in 7:                  # the bend
		var t := (i + 1) / 7.0 * PI * 0.5
		var z := -10.735 - (1.0 - cos(t)) * 0.085
		var y := lerpf(y0, 0.045, sin(t))
		line.append(_at(1.0, z, y, 0.036))
		away.append(-_way(1.0, z, y))
	var y1 := line[line.size() - 1].y
	for i in 15:
		var z := lerpf(-10.84, -11.34, i / 14.0)
		line.append(_at(1.0, z, y1, 0.036))
		away.append(-_way(1.0, z, y1))
	_duct(line, away, 0.034, 0.024)
	for i: int in [6, 15, line.size() - 7]:
		_arrow(line, away, i)
	# Blackout curtains, tied together beside the windows.
	_curtain(1.0, -10.895, 0.555, 0.075)
	_curtain(-1.0, -10.385, 0.600, 0.040)
	# A regulator with its hose for the bombardier.
	var reg := _at(1.0, -10.60, -0.02, 0.050)
	_lathe(_kit, "black", [Vector2(0.0, 0.0), Vector2(0.050, 0.0), Vector2(0.056, 0.008), Vector2(0.056, 0.030), Vector2(0.046, 0.040), Vector2(0.030, 0.043), Vector2(0.0, 0.043)], Transform3D(MeshKit.aim(-_way(1.0, -10.60, -0.02)), reg), 32)
	var hose := _curve([reg + Vector3(-0.02, -0.045, 0), reg + Vector3(-0.03, -0.14, 0.01), reg + Vector3(-0.05, -0.22, 0.05), reg + Vector3(-0.09, -0.20, 0.11), reg + Vector3(-0.05, -0.08, 0.12)], 60)
	_kit.hose("rubber", hose, 0.0120, 12)
	for i in range(1, 60):
		_kit.tube("rubber", hose[i] - (hose[i + 1] - hose[i]) * 0.22, hose[i] + (hose[i + 1] - hose[i]) * 0.22, 0.0155, -1.0, 12)


func _duct(line: PackedVector3Array, away: PackedVector3Array, half: float, deep: float) -> void:
	var rows: Array[PackedVector3Array] = []
	for corner: Array in [[1.0, 1.0, 0.0], [-1.0, 1.0, 0.5], [-1.0, -1.0, 1.0], [1.0, -1.0, 1.5]]:
		for k in 5:
			var a: float = (corner[2] + k / 8.0) * PI
			var row := PackedVector3Array()
			for i in line.size():
				var along := (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized()
				var up := (away[i] - along * away[i].dot(along)).normalized()
				row.append(line[i] + along.cross(up) * (corner[0] * (half - 0.014) + cos(a) * 0.014) + up * (corner[1] * (deep - 0.014) + sin(a) * 0.014))
			rows.append(row)
	rows.append(rows[0])
	_folded(_kit, "duct", rows, away[0], 4)
	for i: int in [1, 12, 21, 28, 41]:          # clamps
		var at := mini(i, line.size() - 2)
		var along := (line[at + 1] - line[at]).normalized()
		var up := (away[at] - along * away[at].dot(along)).normalized()
		_kit.box("steel", line[at] + up * (deep + 0.001), Vector3(half * 2.0 + 0.004, 0.016, 0.003), Basis(up.cross(along) * -1.0, along, up).orthonormalized())
		for x: float in [-1.0, 1.0]:
			_rivet(_kit, "steel", line[at] + up * (deep + 0.002) + along.cross(up) * x * half * 0.8, up, 0.004)


## A red label with a white arrow, the way the air goes.
func _arrow(line: PackedVector3Array, away: PackedVector3Array, i: int) -> void:
	var along := (line[i + 1] - line[i - 1]).normalized()
	var up := (away[i] - along * away[i].dot(along)).normalized()
	var turn := Basis(along.cross(up), along, up)
	var at := line[i] + up * 0.0248
	_kit.box("red", at, Vector3(0.046, 0.115, 0.0016), turn)
	_kit.box("white", at + turn * Vector3(0, -0.020, 0.0010), Vector3(0.014, 0.060, 0.0012), turn)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p: Vector3 in [Vector3(-0.018, 0.008, 0), Vector3(0, 0.048, 0), Vector3(0.018, 0.008, 0)]:
		st.set_normal(Vector3(0, 0, 1))
		st.set_uv(Vector2(p.x, p.y))
		st.add_vertex(p + Vector3(0, 0, 0.0016))
	st.index()
	_kit.add("white", st.commit(), Transform3D(turn, at))


## A dark curtain, gathered to one side and tied in the middle.
func _curtain(side: float, z: float, top: float, bottom: float) -> void:
	for k in 7:
		var fold := PackedVector3Array()
		for i in 25:
			var t := i / 24.0
			var pinch := 1.0 - 0.62 * exp(-pow((t - 0.56) / 0.13, 2.0))
			var y := lerpf(top, bottom, t)
			fold.append(_at(side, z + (k - 3) * 0.0135 * pinch + 0.003 * sin(t * 9.0 + k), y, 0.034 + (0.012 if k % 2 else 0.0) + 0.004 * sin(t * 7.0 + k * 2.0)))
		_kit.hose("curtain", fold, 0.0115, 10)
	var tie := PackedVector3Array()
	var y := lerpf(top, bottom, 0.56)
	for i in 20:
		var a := i * TAU / 20.0
		tie.append(_at(side, z + cos(a) * 0.029, y, 0.038 + sin(a) * 0.021))
	_kit.hose("strap", tie, 0.0050, 8, true)
	_kit.tube("steel", _at(side, z - 0.05, top + 0.004, 0.034), _at(side, z + 0.05, top + 0.004, 0.034), 0.005, -1.0, 10)


# --- the navigator's corner ----------------------------------------------------------------------

func _add_navigator() -> void:
	# The drift meter stands between the table and the bombardier's panel.
	_repaint(_hull._prop("b17_nose_drift", Vector3(-0.045, FLOOR, -9.355), Basis.IDENTITY, 0.80))
	# A compass that shows the real heading, on a copper-coloured plate from the roof.
	var at := Vector3(-0.560, 0.735, -10.215)
	var turn := Basis(Vector3.UP, 0.62) * Basis(Vector3.RIGHT, 0.12)
	_case("copper", Transform3D(turn, at), Vector3(0.130, 0.170, 0.008), 0.003)
	_lathe(_kit, "black", [Vector2(0.0, -0.045), Vector2(0.048, -0.045), Vector2(0.056, -0.030), Vector2(0.058, 0.016), Vector2(0.052, 0.020), Vector2(0.048, 0.017), Vector2(0.0, 0.017)], Transform3D(turn * Basis(Vector3.RIGHT, PI * 0.5), at + turn * Vector3(0, -0.010, 0.0)), 36)
	_hull._add_gauge("heading", at + turn * Vector3(0, -0.010, 0.0180), 0.047, turn)
	for x: float in [-0.052, 0.052]:
		for y: float in [-0.072, 0.072]:
			_screw("steel", at + turn * Vector3(x, y, 0.004), turn.z, 0.0055)
	var roof := _hull.skin(at.z - 0.02, -0.50, 0.046)
	_kit.bar("frame", at + turn * Vector3(0, 0.05, -0.010), roof, 0.050, 0.012, turn.z)
	# A wooden bar under the roof with a junction box, as in the photograph.
	var bar := [_hull.skin(-10.56, -0.42, 0.060), _hull.skin(-9.84, -0.42, 0.060)]
	_kit.material("wood", Materials.painted(Color(0.42, 0.24, 0.105), 0.0, 0.0, 0.55))
	_kit.bar("wood", bar[0], bar[1], 0.055, 0.026, Vector3(0.42, -0.9, 0))
	var box := (bar[0] as Vector3).lerp(bar[1], 0.42) + Vector3(0.02, -0.045, 0)
	_case("bare", Transform3D(Basis(Vector3.BACK, 0.42), box), Vector3(0.075, 0.055, 0.110), 0.006)
	for z: float in [-0.03, 0.03]:
		_kit.tube("black", box + Vector3(0.012, -0.026, z), box + Vector3(0.018, -0.044, z), 0.011, 0.009, 16)
	_kit.hose("rubber", _curve([box + Vector3(0, 0, 0.055), box + Vector3(-0.03, 0.02, 0.15), _hull.skin(-9.92, -0.62, 0.05), _hull.skin(-9.80, -0.70, 0.04)], 18), 0.006, 10)
	# Radio compass control, junction and jack boxes on the bulkhead, above the table.
	_radio_box(Vector3(-0.47, 0.565, WALL - 0.042), Vector3(0.250, 0.170, 0.080), true)
	_radio_box(Vector3(-0.76, 0.520, WALL - 0.036), Vector3(0.190, 0.240, 0.070), false)
	_case("panel", Transform3D(Basis.IDENTITY, Vector3(-0.105, 0.420, WALL - 0.024)), Vector3(0.090, 0.120, 0.045), 0.008)
	_kit.tube("rubber", Vector3(-0.105, 0.445, WALL - 0.046), Vector3(-0.105, 0.445, WALL - 0.064), 0.020, 0.017, 20)
	_kit.tube("steel", Vector3(-0.105, 0.388, WALL - 0.046), Vector3(-0.105, 0.388, WALL - 0.052), 0.011, -1.0, 16)
	for x: float in [-0.55, -0.40]:
		_kit.hose("rubber", _curve([Vector3(x, 0.475, WALL - 0.04), Vector3(x - 0.01, 0.40, WALL - 0.035), Vector3(x - 0.06, 0.30, WALL - 0.02), Vector3(x - 0.05, 0.16, WALL - 0.02)], 16), 0.0070, 10)
	# The headset on its hook, with a coil of cord.
	var hook := Vector3(-0.105, 0.300, WALL - 0.015)
	_kit.hose("steel", _curve([hook, hook + Vector3(0, -0.005, -0.030), hook + Vector3(0, 0.008, -0.048), hook + Vector3(0, 0.026, -0.050)], 12), 0.0042, 8)
	var band := PackedVector3Array()
	for i in 25:
		var a := lerpf(-1.95, 1.95, i / 24.0)
		band.append(hook + Vector3(sin(a) * 0.072, -0.070 + cos(a) * 0.075, -0.034))
	_kit.hose("grip", band, 0.0072, 10)
	for i: int in [0, 24]:
		var way := Vector3(1.0 if i == 0 else -1.0, 0, 0)
		_kit.tube("black", band[i] - way * 0.012, band[i] + way * 0.014, 0.031, 0.029, 24)
		_kit.tube("rubber", band[i] + way * 0.014, band[i] + way * 0.026, 0.033, 0.027, 24)
	var cord := PackedVector3Array()
	for i in 90:
		var a := i * TAU / 26.0
		cord.append(hook + Vector3(sin(a) * (0.042 + 0.004 * sin(i * 0.7)), -0.225 + cos(a) * 0.070, -0.018 - i * 0.00025))
	_kit.hose("rubber", cord, 0.0042, 8)
	_kit.hose("rubber", _curve([band[24], band[24] + Vector3(-0.01, -0.07, 0.01), cord[0]], 10), 0.0042, 8)


func _radio_box(at: Vector3, size: Vector3, dials: bool) -> void:
	_case("panel", Transform3D(Basis.IDENTITY, at), size, 0.008)
	var face := at.z - size.z * 0.5
	for x: float in [-0.44, 0.44]:
		for y: float in [-0.42, 0.42]:
			_screw("steel", Vector3(at.x + x * size.x, at.y + y * size.y, face), Vector3(0, 0, -1), 0.005)
	if dials:
		for x: float in [-0.062, 0.030]:
			_kit.tube("steel", Vector3(at.x + x, at.y + 0.025, face), Vector3(at.x + x, at.y + 0.025, face - 0.006), 0.038, 0.036, 28)
			_hull._add_gauge("", Vector3(at.x + x, at.y + 0.025, face - 0.0072), 0.033, Basis(Vector3.UP, PI), 0.6 if x < 0.0 else 0.25)
		for k in 4:
			var p := Vector3(at.x - 0.078 + k * 0.052, at.y - 0.048, face)
			_kit.tube("rubber", p, p + Vector3(0, 0, -0.018), 0.015, 0.012, 18)
			_kit.box("white", p + Vector3(0, 0.007, -0.0185), Vector3(0.0018, 0.010, 0.001))
		_kit.ball("red", Vector3(at.x + 0.092, at.y + 0.030, face - 0.003), Vector3(0.018, 0.018, 0.014))
	else:         # rows of plugs
		for r in 5:
			for c in 4:
				var p := Vector3(at.x + (c - 1.5) * 0.040, at.y + (r - 2) * 0.042, face)
				_kit.tube("steel", p, p + Vector3(0, 0, -0.008), 0.0125, -1.0, 14)
				_kit.tube("black", p + Vector3(0, 0, -0.008), p + Vector3(0, 0, -0.018), 0.0085, 0.0070, 12)


## In here it is darker than under the open sky, though the big glass lets in a lot.
func _add_light() -> void:
	var probe := ReflectionProbe.new()
	probe.size = Vector3(2.7, 2.7, 1.72)
	probe.position = Vector3(0, 0.20, -10.60)
	probe.interior = true
	probe.box_projection = true
	probe.blend_distance = 0.1
	probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	probe.ambient_color = Color(0.66, 0.72, 0.78)
	probe.ambient_color_energy = 1.4
	probe.reflection_mask = 1
	probe.max_distance = 30.0
	_hull.add_child(probe)
	# What the sky sends in through the glass, apart from the sun.
	var sky := OmniLight3D.new()
	sky.position = Vector3(0, 0.45, -11.55)
	sky.light_color = Color(0.80, 0.90, 1.0)
	sky.light_energy = 0.55
	sky.light_specular = 0.3
	sky.omni_range = 2.6
	sky.omni_attenuation = 1.2
	sky.light_cull_mask = 1 | Hull.SHADED_LAYER
	_hull.add_child(sky)
