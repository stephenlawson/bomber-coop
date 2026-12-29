class_name B17Guns
extends Node3D
## The B-17's turrets, guns and nose, as seen from outside. Nobody works these
## guns yet, so nothing here moves. Turrets follow the B-17G: Sperry top and ball
## turrets, Bendix chin turret, and the early tail with its two-gun stinger.

const FORWARD := PI                 # the gun models face the other way
const TOP := Vector3(0.0, 1.895, -7.38)
const BALL := Vector3(0.0, -1.405, -0.10)
const BALL_SIZE := 0.93
const CHIN := Vector3(0.0, -0.55, -10.52)      # middle of the turret, inside the hull
const CHIN_WIDE := 0.50
const CHIN_STRAIGHT := -1.10        # the sides curve in below this
const CHIN_BOTTOM := -1.49
## Half the outline of the belly fairing where the chin turret meets it.
const CHIN_FAIRING: Array[Vector2] = [Vector2(0.445, -0.60), Vector2(0.449, -1.0), Vector2(0.447, -1.1), Vector2(0.440, -1.2),
	Vector2(0.422, -1.3), Vector2(0.404, -1.36), Vector2(0.385, -1.382), Vector2(0.283, -1.402), Vector2(0.156, -1.421), Vector2(0.0, -1.431)]
const CHIN_GUNS := 0.23             # each side of the middle
const NOSE_BACK := -11.42           # where the metal ends and the glass begins
const NOSE_LONG := 0.76
const NOSE_FLOOR := -0.46
const TAIL_GUNS := 0.097

var _hull: Hull
var _outer := MeshKit.new()
var _inner := MeshKit.new()
var _pane := Plane()                # the flat window the bombsight looks through


func _init(hull: Hull) -> void:
	_hull = hull


func build() -> void:
	_setup_materials()
	_add_top()
	_add_ball()
	_add_chin()
	_add_nose_glass()
	_add_nose_room()
	_add_star_dome()
	_add_cheek_guns()
	_add_waist_sockets()
	_add_tail()
	var skin := Node3D.new()
	add_child(skin)
	_outer.finish(skin)
	_to_outside(skin)
	_inner.finish(self)


func _setup_materials() -> void:
	for key: String in ["steel", "alloy", "panel", "rubber", "wood", "leather", "canvas", "yellow", "frame", "olive"]:
		_inner.material(key, _hull._kit.look(key))
		_outer.material(key, _hull._kit.look(key))
	_outer.material("drab", Materials.painted(Color(0.265, 0.285, 0.165), 0.10, 0.10, 0.62))
	_outer.material("grey", Materials.painted(Color(0.60, 0.59, 0.55), 0.25, 0.10, 0.60))
	_outer.material("ball", Materials.painted(Color(0.56, 0.565, 0.56), 0.20, 0.18, 0.56))
	_outer.material("dark", Materials.painted(Color(0.055, 0.055, 0.055), 0.0, 0.0, 0.85))
	var glass := ShaderMaterial.new()
	glass.shader = preload("res://shaders/turret_glass.gdshader")
	_outer.material("glass", glass)
	var thick := glass.duplicate()
	thick.set_shader_parameter("tint", 0.30)
	_outer.material("thick_glass", thick)


## The lamps inside do not shine on these, and the sky does.
func _to_outside(node: Node3D) -> void:
	for part: VisualInstance3D in node.find_children("*", "VisualInstance3D", true, false):
		part.layers = Hull.OUTSIDE_LAYER


## A gun model from the files, painted for outside. paints: name in the file -> ours.
func _model(title: String, at: Vector3, turn: Basis, size: float, paints: Dictionary) -> Node3D:
	var node := _hull._prop(title, at, turn, size)
	for part: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		var look := part.mesh.surface_get_material(0).resource_name.trim_prefix("prop_")
		if paints.has(look):
			part.material_override = _outer.look(paints[look])
		if look == "glass":
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_to_outside(node)
	return node


## A .50 caliber barrel that comes out of the plane at this point.
func _barrel(at: Vector3, way: Vector3) -> void:
	var turn := Basis.looking_at(-way, Vector3.UP)
	_model("gun_barrel", at - turn * Vector3(0, Hull.GUN_TILTS_AT, 0.30), turn, 1.0, {})


## A smooth skin through a grid of points: rows of equal length. It faces you when
## the points in a row go right and the rows go down.
func _surface(key: String, rows: Array[PackedVector3Array], round_ := true) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wide := rows[0].size()
	for r in rows.size():
		# Where a whole row meets in one point, such as the tip of a dome.
		var tip := Vector3.ZERO
		if rows[r][0].distance_to(rows[r][wide / 2]) < 0.0001:
			var near := rows[r - 1] if r > 0 else rows[1]
			var middle := (near[0] + near[wide / 2]) * 0.5
			tip = middle.direction_to(rows[r][0])
		for i in wide:
			var left := posmod(i - 1, wide) if round_ else maxi(i - 1, 0)
			var right := posmod(i + 1, wide) if round_ else mini(i + 1, wide - 1)
			var across := rows[r][right] - rows[r][left]
			var along := rows[mini(r + 1, rows.size() - 1)][i] - rows[maxi(r - 1, 0)][i]
			st.set_normal(tip if tip != Vector3.ZERO else along.cross(across).normalized())
			st.set_uv(Vector2(i / float(wide), r * 0.1))
			st.add_vertex(rows[r][i])
	for r in rows.size() - 1:
		for i in wide - (0 if round_ else 1):
			var k := (i + 1) % wide
			for v: int in [r * wide + i, r * wide + k, (r + 1) * wide + i, r * wide + k, (r + 1) * wide + k, (r + 1) * wide + i]:
				st.add_index(v)
	_outer.add(key, st.commit(), Transform3D.IDENTITY)


## Height of the plane's back above this spot.
func _roof(x: float, z: float) -> float:
	var angle := 0.0
	var p := Vector3.ZERO
	for k in 12:
		p = _hull.skin(z, angle)
		angle += (x - p.x) / maxf(p.y - _hull.middle(z), 0.2) * 0.7
	return p.y


# --- top turret --------------------------------------------------------------

func _add_top() -> void:
	_model("b17_top", TOP - Vector3(0, 0.79, 0), Basis(Vector3.UP, FORWARD), 1.0,
		{"green": "drab", "edge": "drab", "glass": "glass"})
	# A metal skirt that follows the curve of the roof.
	var rows: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
	var rim := PackedVector3Array()
	for i in 72:
		var a := i * TAU / 72.0
		var out := Vector3(sin(a), 0, cos(a))
		var foot := TOP + out * 0.70
		foot.y = _roof(foot.x, foot.z) - 0.012
		rows[0].append(foot)
		rows[1].append(Vector3(TOP.x, lerpf(foot.y, TOP.y, 0.35) + 0.005, TOP.z) + out * 0.648)
		rows[2].append(TOP + out * 0.628 + Vector3(0, 0.030, 0))
		rows[3].append(TOP + out * 0.585 + Vector3(0, 0.042, 0))
		rim.append(TOP + out * 0.628 + Vector3(0, 0.026, 0))
	rows.reverse()
	_surface("drab", rows)
	_outer.hose("drab", rim, 0.009, 8, true)


# --- ball turret ---------------------------------------------------------------

func _add_ball() -> void:
	_model("b17_ball", BALL - Vector3(0, 0.65 * BALL_SIZE, 0), Basis(Vector3.UP, FORWARD), BALL_SIZE,
		{"green": "ball", "edge": "ball", "rim": "ball", "seam": "ball", "glass": "glass"})
	# The two arms it hangs from.
	for side: float in [-1.0, 1.0]:
		var hub := BALL + Vector3(0.71 * side, 0, 0)
		var elbow := hub + Vector3(-0.015 * side, 0.27, 0)
		_outer.bar("grey", hub, elbow, 0.10, 0.045, Vector3(side, 0, 0))
		_outer.bar("grey", elbow - Vector3(0, 0.01, 0), hub + Vector3(-0.12 * side, 0.60, 0), 0.10, 0.045, Vector3(side, 0, 0))
		_outer.tube("grey", hub - Vector3(0.03 * side, 0, 0), hub + Vector3(0.035 * side, 0, 0), 0.095, 0.085, 28)


# --- chin turret ----------------------------------------------------------------

## How wide the chin turret is at this height.
func _chin_radius(y: float) -> float:
	if y > CHIN_STRAIGHT:
		return CHIN_WIDE
	var t := clampf((CHIN_STRAIGHT - y) / (CHIN_STRAIGHT - CHIN_BOTTOM), 0.0, 1.0)
	return CHIN_WIDE * pow(1.0 - pow(t, 2.8), 0.5)


func _add_chin() -> void:
	var heights := PackedFloat32Array([-0.60, -0.80, CHIN_STRAIGHT + 0.02])
	for i in range(1, 25):
		heights.append(lerpf(CHIN_STRAIGHT, CHIN_BOTTOM, sin(i / 24.0 * PI * 0.5)))
	var rows: Array[PackedVector3Array] = []
	for y in heights:
		var row := PackedVector3Array()
		var wide := maxf(_chin_radius(y), 0.002)
		for i in 72:
			var a := i * TAU / 72.0
			row.append(Vector3(sin(a) * wide, y, CHIN.z + cos(a) * wide))
		rows.append(row)
	_surface("grey", rows)
	# Behind it, the belly's own fairing carries on until it meets the turret.
	rows.clear()
	for step in 3:
		var row := PackedVector3Array()
		var size := 0.98 + step * 0.008
		var z := lerpf(CHIN.z + 0.02, -10.02, step / 2.0)
		for i in CHIN_FAIRING.size() * 2 - 1:
			var spot := CHIN_FAIRING[i] if i < CHIN_FAIRING.size() else CHIN_FAIRING[CHIN_FAIRING.size() * 2 - 2 - i] * Vector2(-1, 1)
			row.append(Vector3(spot.x * size, spot.y * size, z))
		rows.append(row)
	_surface("grey", rows, false)
	for side: float in [-1.0, 1.0]:
		_add_chin_slot(CHIN_GUNS * side)


func _chin_front(x: float, y: float, proud: float) -> Vector3:
	var wide := _chin_radius(y)
	return Vector3(x, y, CHIN.z - sqrt(maxf(wide * wide - x * x, 0.0)) - proud)


## The tall opening a gun swings up and down in, with a metal lip.
func _add_chin_slot(x: float) -> void:
	var half := 0.042
	var lip := PackedVector3Array()
	var rows: Array[PackedVector3Array] = []
	for i in 19:
		var y := lerpf(-0.86, -1.375, i / 18.0)
		var row := PackedVector3Array()
		for k in 5:
			row.append(_chin_front(x - (k - 2) * half * 0.5, y, 0.004))
		rows.append(row)
		lip.append(_chin_front(x - half, y, 0.004))
	for i in range(1, 6):
		var a := i / 6.0 * PI
		lip.append(_chin_front(x - cos(a) * half, -1.375 - sin(a) * 0.022, 0.004))
	for i in 19:
		lip.append(_chin_front(x + half, lerpf(-1.375, -0.86, i / 18.0), 0.004))
	for i in range(1, 6):
		var a := i / 6.0 * PI
		lip.append(_chin_front(x + cos(a) * half, -0.86 + sin(a) * 0.03, 0.004))
	_surface("dark", rows, false)
	_outer.hose("grey", lip, 0.009, 8, true)
	var at := _chin_front(x, -1.14, 0.0)
	_barrel(at + Vector3(0, 0, 0.03), Vector3.FORWARD)
	_outer.tube("steel", at + Vector3(0, 0, 0.02), at + Vector3(0, 0, -0.035), 0.040, 0.034, 20)


# --- nose -------------------------------------------------------------------------

func _nose_middle() -> float:
	return _hull.middle(NOSE_BACK)


## The glass nose. t runs from the metal rim (0) to the tip (1).
func _nose_point(angle: float, t: float) -> Vector3:
	var bend := t * PI * 0.5
	var rim := _hull.skin(NOSE_BACK, angle, 0.004) - Vector3(0, _nose_middle(), NOSE_BACK)
	return rim * pow(maxf(cos(bend), 0.0), 2.0 / 1.55) + Vector3(0, _nose_middle(), NOSE_BACK - NOSE_LONG * pow(sin(bend), 2.0 / 1.55))


func _inside_nose(p: Vector3) -> bool:
	var along := (NOSE_BACK - p.z) / NOSE_LONG
	if along >= 1.0:
		return false
	var off := Vector2(p.x, p.y - _nose_middle())
	var rim := _hull.skin(NOSE_BACK, atan2(off.x, off.y), 0.004)
	return off.length() < Vector2(rim.x, rim.y - _nose_middle()).length() * pow(1.0 - pow(maxf(along, 0.0), 1.55), 1.0 / 1.55)


func _add_nose_glass() -> void:
	var sides := 128
	var steps := 56
	var way := Vector3(0, -0.60, -0.80)
	var from := Vector3(0, _nose_middle() - 0.02, NOSE_BACK - 0.08)
	var far := 0.0
	while _inside_nose(from + way * far):
		far += 0.004
	var middle := from + way * (far - 0.040)
	_pane = Plane(way, middle)
	var rows: Array[PackedVector3Array] = []
	for r in steps + 1:
		var row := PackedVector3Array()
		for i in sides:
			var p := _nose_point(-i * TAU / sides, r / float(steps))
			var over := _pane.distance_to(p)
			row.append(p - way * over if over > 0.0 else p)
		rows.append(row)
	_surface("glass", rows)
	# The flat window is thicker, so it looks a little darker.
	var up := Vector3.RIGHT.cross(way)
	var edge := PackedVector3Array()
	var heart := PackedVector3Array()
	for i in 72:
		var a := i * TAU / 72.0
		var out := Vector3.RIGHT * cos(a) + up * sin(a)
		var wide := 0.0
		while _inside_nose(middle + out * wide):
			wide += 0.002
		edge.append(middle + out * wide)
		heart.append(middle + way * 0.004)
	var rim_out := PackedVector3Array()
	for p in edge:
		rim_out.append(p + way * 0.004)
	_surface("thick_glass", [rim_out, heart])
	# The metal strips that hold the glass.
	_outer.hose("steel", edge, 0.005, 8, true)
	var band: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
	for i in 144:
		var a := -i * TAU / 144.0
		var rim := _hull.skin(NOSE_BACK, a)
		var out := Vector3(sin(a), cos(a), 0)
		band[0].append(rim + out * 0.004 + Vector3(0, 0, 0.045))
		band[1].append(rim + out * 0.009)
		band[2].append(_nose_point(a, 0.10) + out * 0.004)
	_surface("drab", band)
	for i in 48:
		var a := i * TAU / 48.0
		var rim := _hull.skin(NOSE_BACK, a)
		var out := Vector3(sin(a), cos(a), 0)
		_outer.tube("steel", rim + out * 0.004, rim + out * 0.012, 0.006, -1.0, 8)


## What shows through the glass: the bombardier's corner and the navigator's table.
func _add_nose_room() -> void:
	var back := -9.74
	var z := back
	while z > NOSE_BACK + 0.05:
		var next := maxf(z - 0.24, NOSE_BACK)
		var half := minf(_hull._half_width(NOSE_FLOOR, z), _hull._half_width(NOSE_FLOOR, next))
		_inner.box("wood", Vector3(0, NOSE_FLOOR - 0.02, (z + next) * 0.5), Vector3(half * 2.0, 0.04, z - next - 0.004))
		z = next
	for x: float in [-0.24, 0.24]:
		_inner.box("alloy", Vector3(x, NOSE_FLOOR + 0.002, (back + NOSE_BACK) * 0.5), Vector3(0.03, 0.006, back - NOSE_BACK - 0.05))
	for rib: float in [-9.95, -10.33, -11.02, NOSE_BACK + 0.03]:
		var inset := 0.085 if rib == -11.02 else 0.030      # clear of the cheek windows' bulge
		for i in Hull.SIDES:
			var a0 := i * TAU / Hull.SIDES - PI
			var a1 := a0 + TAU / Hull.SIDES
			if _hull.skin(rib, a0).y > NOSE_FLOOR and not _hull.is_window(rib, (a0 + a1) * 0.5):
				_inner.bar("frame", _hull.skin(rib, a0, inset), _hull.skin(rib, a1, inset), 0.035, 0.05, Vector3(sin(a0), cos(a0), 0))
	for degrees: float in [0.0, 22.0, 42.0, 62.0, 112.0]:
		for side: float in [-1.0, 1.0]:
			var a := deg_to_rad(degrees * side)
			z = back
			while z > NOSE_BACK + 0.05:
				var next := maxf(z - 0.2, NOSE_BACK)
				if not _hull.is_window(z, a) and not _hull.is_window(next, a):
					_inner.bar("frame", _hull.skin(z, a, 0.022), _hull.skin(next, a, 0.022), 0.022, 0.022, Vector3(sin(a), cos(a), 0))
				z = next
	# The hatch at the back, on the way up to the cockpit.
	_inner.box("olive", Vector3(0.30, 0.10, back - 0.035), Vector3(0.50, 1.02, 0.02))
	for x: float in [0.04, 0.56]:
		_inner.box("frame", Vector3(x, 0.10, back - 0.045), Vector3(0.04, 1.06, 0.04))
	_inner.box("frame", Vector3(0.30, 0.63, back - 0.045), Vector3(0.56, 0.04, 0.04))
	_inner.tube("steel", Vector3(0.12, 0.10, back - 0.05), Vector3(0.12, 0.10, back - 0.10), 0.012)
	var bottle := Vector3(-0.72, 0.42, back - 0.16)
	_inner.pill("yellow", bottle, bottle + Vector3(0, 0.30, 0), 0.10)
	for up: float in [0.04, 0.26]:
		_inner.tube("steel", bottle + Vector3(0, up, 0), bottle + Vector3(0, up + 0.02, 0), 0.103, -1.0, 24)
	_hull._prop("navigator_table", Vector3(-0.47, NOSE_FLOOR, -10.33), Basis(Vector3.UP, PI * 0.5), 0.72)
	_hull._place("ammo_case", Vector3(0.62, NOSE_FLOOR + 0.095, -10.15))
	_hull._place("ammo_case", Vector3(0.61, NOSE_FLOOR + 0.285, -10.13), Basis(Vector3.UP, 0.10))
	# The bombardier's stool and sight.
	var seat := Vector3(0, NOSE_FLOOR, -11.02)
	_inner.tube("steel", seat, seat + Vector3(0, 0.02, 0), 0.14, -1.0, 24)
	_inner.tube("steel", seat, seat + Vector3(0, 0.38, 0), 0.030, -1.0, 16)
	_inner.tube("olive", seat + Vector3(0, 0.38, 0), seat + Vector3(0, 0.41, 0), 0.18, 0.19, 28)
	_inner.ball("leather", seat + Vector3(0, 0.425, 0), Vector3(0.37, 0.09, 0.37))
	_inner.bar("olive", seat + Vector3(0, 0.55, 0.20), seat + Vector3(0, 0.86, 0.24), 0.30, 0.02, Vector3(0, 0, 1))
	for x: float in [-0.10, 0.10]:
		_inner.tube("steel", seat + Vector3(x, 0.39, 0.12), seat + Vector3(x, 0.62, 0.215), 0.010)
	var stand := Vector3(0, NOSE_FLOOR, NOSE_BACK - 0.02)
	_inner.box("olive", stand + Vector3(0, 0.10, 0), Vector3(0.34, 0.20, 0.24))
	_hull._prop("bombsight", stand + Vector3(0, 0.20, -0.02), Basis.IDENTITY, 0.85)
	# Bomb controls on the left wall, and the chin guns' control on its arm.
	var wall := Vector3(-0.66, 0.02, -11.10)
	_inner.box("panel", wall + Vector3(0.03, 0.0, 0), Vector3(0.07, 0.34, 0.26))
	for y: float in [-0.09, 0.0, 0.09]:
		for dz: float in [-0.06, 0.06]:
			_inner.tube("alloy", wall + Vector3(0.06, y, dz), wall + Vector3(0.075, y, dz), 0.030, 0.028, 18)
			_inner.tube("panel", wall + Vector3(0.074, y, dz), wall + Vector3(0.077, y, dz), 0.025, -1.0, 18)
	var arm := PackedVector3Array([Vector3(0.42, NOSE_FLOOR, -11.28), Vector3(0.42, -0.10, -11.30), Vector3(0.36, 0.10, -11.32), Vector3(0.20, 0.16, -11.32)])
	_inner.hose("steel", arm, 0.016)
	_inner.box("panel", Vector3(0.18, 0.16, -11.32), Vector3(0.12, 0.08, 0.08))
	for x: float in [0.11, 0.25]:
		_inner.pill("rubber", Vector3(x, 0.12, -11.30), Vector3(x, 0.21, -11.29), 0.016)


func _add_cheek_guns() -> void:
	for side: float in [-1.0, 1.0]:
		var at := Vector3(0.955 * side, 0.285, -11.23)
		var way := Vector3(0.42 * side, -0.12, -1.0).normalized()
		var turn := Basis.looking_at(-way, Vector3.UP)
		_model("waist_gun_top", at - turn * Vector3(0, Hull.GUN_TILTS_AT, 0.25), turn, 1.0, {})
		_outer.tube("steel", at - way * 0.02, at + way * 0.05, 0.062, 0.050, 24)


## The clear bubble the navigator took star sights from.
func _add_star_dome() -> void:
	var middle := Vector3(0, 1.165, -10.672)
	var turn := Basis(Vector3.RIGHT, 0.25)      # the nose slopes down here
	var rows: Array[PackedVector3Array] = []
	for r in 13:
		var a := r / 12.0 * PI * 0.5
		var row := PackedVector3Array()
		for i in 48:
			var b := i * TAU / 48.0
			row.append(middle + turn * Vector3(sin(b) * sin(a) * 0.205, cos(a) * 0.165, cos(b) * sin(a) * 0.205))
		rows.append(row)
	_surface("glass", rows)
	_outer.tube("drab", middle - turn.y * 0.06, middle + turn.y * 0.004, 0.232, 0.214, 48)
	_outer.tube("dark", middle - turn.y * 0.02, middle + turn.y * 0.006, 0.200, -1.0, 48)


## Where the waist guns come through their windows.
func _add_waist_sockets() -> void:
	for side: float in [-1.0, 1.0]:
		var way := Vector3(side, -0.03, 0.12).normalized()
		var gun := Vector3(HullB17.WAIST_GUN.x * side, HullB17.WAIST_GUN.y, HullB17.WAIST_GUN.z)
		var at := gun + way * (absf(_hull.skin(gun.z + 0.05, deg_to_rad(88.0) * side).x) - absf(gun.x))
		_inner.tube("steel", at - way * 0.02, at + way * 0.025, 0.095, 0.080, 28)
		_inner.tube("rubber", at + way * 0.02, at + way * 0.05, 0.068, 0.056, 24)


# --- tail ---------------------------------------------------------------------------

func _add_tail() -> void:
	for side: float in [-1.0, 1.0]:
		var at := Vector3(TAIL_GUNS * side, -0.03, 11.13)
		var way := Vector3(0, -0.05, 1.0).normalized()
		_barrel(at, way)
		_outer.tube("rubber", at - way * 0.05, at + way * 0.05, 0.046, 0.040, 20)
	# What shows through the gunner's windows.
	_hull._add_bulkhead(9.45, -0.65, false)
	_hull._prop("tail_seat", Vector3(0, -0.14, 10.12), Basis.IDENTITY, 0.68)
	_hull._prop("tail_sight", Vector3(-0.05, -0.12, 10.22), Basis.IDENTITY, 0.68)
	_inner.box("olive", Vector3(0, -0.12, 10.1), Vector3(0.70, 0.03, 1.3))
