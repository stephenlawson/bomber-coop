class_name B17Guns
extends Node3D
## Builds the B-17's turrets, guns, nose and tail room. They follow the B-17G:
## Sperry top and ball turrets, Bendix chin turret, and the early tail with its
## two-gun stinger. The parts that move hang from the hull's pivots, and hull.gd
## turns those.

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
const NOSE_FLOOR := HullB17.NOSE_FLOOR
const NOSE_ROOM := -9.70            # the back wall of the bombardier's room
const TAIL_GUNS := 0.097
const TAIL_ROOM := Vector3(0, -0.24, 10.29)
const TAIL_SIZE := 0.60             # the tail is a narrow place

var _hull: Hull
var _outer := MeshKit.new()
var _inner := MeshKit.new()
var _looks: Array[String] = []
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
	_add_tail()
	var skin := Node3D.new()
	add_child(skin)
	_outer.finish(skin)
	_to_outside(skin)
	_inner.finish(self)


func _setup_materials() -> void:
	for key: String in ["steel", "alloy", "panel", "rubber", "wood", "leather", "canvas", "yellow", "frame", "olive"]:
		_looks.append(key)
		_inner.material(key, _hull._kit.look(key))
		_outer.material(key, _hull._kit.look(key))
	_outer.material("drab", Materials.painted(Color(0.265, 0.285, 0.165), 0.10, 0.10, 0.62))
	_outer.material("grey", Materials.painted(Color(0.60, 0.59, 0.55), 0.25, 0.10, 0.60))
	_outer.material("ball", Materials.painted(Color(0.56, 0.565, 0.56), 0.20, 0.18, 0.56))
	_outer.material("shade", Materials.painted(Color(0.30, 0.33, 0.23), 0.06, 0.05, 0.75))
	_outer.material("lining", Materials.painted(Color(0.60, 0.62, 0.50), 0.08, 0.05, 0.75))
	_inner.material("chute", Materials.painted(Color(0.30, 0.30, 0.28), 0.15, 0.55, 0.45))
	_outer.material("trim", Materials.painted(Color(0.40, 0.41, 0.33), 0.35, 0.35, 0.55))
	_outer.material("boot", Materials.painted(Color(0.115, 0.118, 0.080), 0.0, 0.0, 0.95))
	_outer.material("dark", Materials.painted(Color(0.055, 0.055, 0.055), 0.0, 0.0, 0.85))
	var glass := ShaderMaterial.new()
	glass.shader = preload("res://shaders/turret_glass.gdshader")
	_outer.material("glass", glass)
	var nose := glass.duplicate()       # so big and clear that it needs more shine to be seen
	nose.set_shader_parameter("tint", 0.17)
	nose.set_shader_parameter("edge_tint", 0.60)
	_outer.material("nose_glass", nose)
	var thick := glass.duplicate()
	thick.set_shader_parameter("tint", 0.30)
	_outer.material("thick_glass", thick)
	_looks.append_array(["drab", "grey", "ball", "dark", "shade", "lining", "boot", "trim", "glass"])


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


## The same, on a part that moves. at is measured from the hinge.
func _moving_model(parent: Node3D, title: String, at: Vector3, size: float, paints: Dictionary) -> Node3D:
	var node := _model(title, at, Basis.IDENTITY, size, paints)
	node.reparent(parent, false)
	return node


## Builds shapes, placed as if the plane stood still, onto a part that moves.
func _build_on(parent: Node3D, hinge: Vector3, build_them: Callable) -> void:
	var still := _outer
	_outer = MeshKit.new()
	for key in _looks:
		_outer.material(key, still.look(key))
	build_them.call()
	var holder := Node3D.new()
	parent.add_child(holder)
	holder.position = -hinge
	_outer.finish(holder)
	_to_outside(holder)
	_outer = still


## A .50 caliber barrel that comes out of the plane at this point.
func _barrel(at: Vector3, way: Vector3) -> Node3D:
	var turn := Basis.looking_at(-way, Vector3.UP)
	return _model("gun_barrel", at - turn * Vector3(0, Hull.GUN_TILTS_AT, 0.30), turn, 1.0, {})


## Two barrels that tilt with a turret. reach is how far from the hinge they
## start to show.
func _add_barrels(key: String, reach: float) -> void:
	var pivot: Dictionary = _hull._pivot(key)
	for side: float in [-0.5, 0.5]:
		var gun := Node3D.new()
		pivot.guns.add_child(gun)
		gun.position.x = side * float(_hull.turrets[key].apart)
		_barrel(Vector3(0, 0, -reach), Vector3.FORWARD).reparent(gun, false)
		pivot.barrels.append(gun)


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
	var pivot: Dictionary = _hull._pivot("top")
	var low := TOP - Vector3(0, 0.79, 0) - HullB17.TOP_GUNS
	var column := _moving_model(pivot.base, "b17_top", low, 1.0, {})
	_hull._add_grips("top", pivot.base, column, Vector3(0.1387, 0.850, -0.0917), "grip")
	_moving_model(pivot.base, "b17_top_shell", TOP - HullB17.TOP_GUNS, 1.0, {"green": "drab", "edge": "drab", "enamel": "shade", "glass": "glass"})
	pivot.barrels.append(_moving_model(pivot.guns, "b17_top_guns", low, 1.0, {}))
	_hull._add_sight("top", 0.80, 0.44)
	_build_on(pivot.guns, HullB17.TOP_GUNS, _add_top_fittings)
	# Two foot plates that hang from the ring while someone stands in the turret.
	var step := Node3D.new()
	_hull.add_child(step)
	_hull._step = step
	step.visible = false
	var kit := MeshKit.new()
	for key in _looks:
		kit.material(key, _outer.look(key))
	var feet: float = _hull.stations.top.seat.y
	for side: float in [-1.0, 1.0]:
		var plate := Vector3(0.15 * side, feet - 0.015, TOP.z)
		kit.box("alloy", plate, Vector3(0.15, 0.02, 0.32))
		for z: float in [-0.14, 0.14]:
			kit.tube("steel", plate + Vector3(0.08 * side, 0, z), Vector3(0.44 * side, TOP.y - 0.02, TOP.z + z * 1.6), 0.012)
	kit.finish(step)
	# The inside of the ring, seen from the cockpit.
	var edge := PackedVector3Array()
	for i in 72:
		var a := i * TAU / 72.0
		var out := TOP + Vector3(sin(a), 0, cos(a)) * (HullB17.HOLE + 0.01)
		edge.append(Vector3(out.x, _roof(out.x, out.z) - 0.015, out.z))
	_inner.hose("frame", edge, 0.022, 10, true)
	var wall: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
	for i in 72:
		var a := -i * TAU / 72.0
		var out := TOP + Vector3(sin(a), 0, cos(a)) * (HullB17.HOLE - 0.003)
		wall[0].append(out + Vector3(0, 0.04, 0))
		wall[1].append(Vector3(out.x, _roof(out.x, out.z) - 0.05, out.z))
	_surface("drab", wall)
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


## Knobs, a data plate and cables on the top gunner's sight.
func _add_top_fittings() -> void:
	var face := HullB17.TOP_GUNS + Vector3(0, 0.055, -0.120)
	for x: float in [-1.0, 1.0]:
		_outer.tube("steel", face + Vector3(x * 0.055, 0, -0.02), face + Vector3(x * 0.075, 0, -0.02), 0.016, -1.0, 24)
		_outer.tube("rubber", face + Vector3(x * 0.075, 0, -0.02), face + Vector3(x * 0.090, 0, -0.02), 0.020, 0.018, 24)
		var cable := PackedVector3Array()
		for i in 15:
			var t := i / 14.0
			cable.append(face + Vector3(x * (0.040 + 0.10 * t), -0.03 - 0.10 * sin(t * PI * 0.6), -0.02 + 0.03 * t))
		_outer.hose("rubber", cable, 0.006, 10)


# --- ball turret ---------------------------------------------------------------

func _add_ball() -> void:
	var pivot: Dictionary = _hull._pivot("ball")
	var low := Vector3(0, -0.65 * BALL_SIZE, 0)
	_moving_model(pivot.guns, "b17_ball", low, BALL_SIZE, {})
	_moving_model(pivot.guns, "b17_ball_shell", Vector3.ZERO, 1.0, {"green": "ball", "edge": "ball", "enamel": "lining", "glass": "glass"})
	pivot.barrels.append(_moving_model(pivot.guns, "b17_ball_guns", low, BALL_SIZE, {}))
	_hull._add_sight("ball", 1.0, 0.44)
	_build_on(pivot.base, BALL, _add_ball_arms)
	_build_on(pivot.guns, BALL, _add_ball_fittings)
	# The hatch above it, in the cabin floor.
	var hatch := Vector3(BALL.x, HullB17.FLOOR, BALL.z)
	_inner.tube("olive", hatch, hatch + Vector3(0, 0.010, 0), 0.34, -1.0, 48)
	_hull._ring("frame", hatch + Vector3(0, 0.006, 0), 0.37, 0.022, Basis.IDENTITY)
	_inner.bar("steel", hatch + Vector3(-0.09, 0.030, 0.20), hatch + Vector3(0.09, 0.030, 0.20), 0.018, 0.018, Vector3.UP)
	for x: float in [-0.12, 0.12]:
		_inner.box("steel", hatch + Vector3(x, 0.014, -0.30), Vector3(0.07, 0.016, 0.09))


## What the gunner has close to the eyes: ribs, a data plate and knobs on the sight,
## and the cables to it.
func _add_ball_fittings() -> void:
	var face := BALL + Vector3(0, 0.205, -0.222)
	for x: float in [-1.0, 1.0]:
		for y: float in [-1.0, 1.0]:
			_outer.tube("steel", face + Vector3(x * 0.098, y * 0.036, 0), face + Vector3(x * 0.098, y * 0.036, 0.004), 0.0050, 0.0042, 6)
		_outer.tube("rubber", face + Vector3(x * 0.068, 0.012, 0), face + Vector3(x * 0.068, 0.012, 0.016), 0.015, 0.013, 24)
		_outer.tube("alloy", face + Vector3(x * 0.068, 0.012, 0.016), face + Vector3(x * 0.068, 0.012, 0.018), 0.009, -1.0, 20)
		_outer.box("yellow", face + Vector3(x * 0.068, 0.023, 0.0165), Vector3(0.002, 0.006, 0.002))
		_outer.box("alloy", face + Vector3(x * 0.068, -0.026, 0.001), Vector3(0.036, 0.012, 0.002))
		var cable := PackedVector3Array()
		for i in 15:
			var t := i / 14.0
			cable.append(face + Vector3(x * (0.110 + 0.27 * t), 0.02 - 0.05 * sin(t * PI) + 0.02 * t, -0.02 + 0.10 * t))
		_outer.hose("rubber", cable, 0.0065, 10)
		# Ribs up the inside of the ball, each side of the windows.
		var rib := PackedVector3Array()
		for i in 25:
			var a := lerpf(-0.35, 2.4, i / 24.0)
			rib.append(BALL + Vector3(x * 0.455, sin(a) * 0.365, cos(a) * 0.365))
		_outer.hose("lining", rib, 0.013, 10)


## The two cast brackets it hangs from. They turn with it, and it tilts between them.
func _add_ball_arms() -> void:
	const FLAT := 0.488              # just clear of the ball's flat sides
	const HUB := 0.080
	const TOP_END := 0.62
	for side: float in [-1.0, 1.0]:
		var at := func(y: float, z: float, out: float) -> Vector3: return BALL + Vector3((FLAT + out) * side, y, z)
		# Two ribs come down and meet round the hub, with a thinner plate between.
		var rib := PackedVector3Array()
		for i in 7:
			var t := i / 6.0
			rib.append(at.call(lerpf(TOP_END, 0.02, t), lerpf(-0.160, -HUB, pow(t, 0.8)), 0.024))
		for i in range(1, 12):
			var a := i / 12.0 * PI
			rib.append(at.call(-sin(a) * HUB, -cos(a) * HUB, 0.024))
		for i in 7:
			var t := 1.0 - i / 6.0
			rib.append(at.call(lerpf(TOP_END, 0.02, t), lerpf(0.160, HUB, pow(t, 0.8)), 0.024))
		for i in rib.size() - 1:
			var along := (rib[i + 1] - rib[i]).normalized()
			_outer.bar("ball", rib[i] - along * 0.003, rib[i + 1] + along * 0.003, 0.050, 0.014, along.cross(Vector3(side, 0, 0)))
		var plate: Array[PackedVector3Array] = []
		for i in 8:
			var y := lerpf(TOP_END, 0.0, i / 7.0)
			var wide := lerpf(HUB, 0.160, y / TOP_END)
			var row := PackedVector3Array()
			for k in 5:
				row.append(at.call(y, lerpf(wide, -wide, k / 4.0) * side, 0.012))
			plate.append(row)
		_surface("ball", plate, false)
		for z: float in [-0.045, 0.045]:
			_outer.bar("ball", at.call(TOP_END, z * 1.7, 0.020), at.call(0.06, z, 0.020), 0.010, 0.022, Vector3(side, 0, 0))
		# The hub, with its ring of bolts, and the drive shaft down to it.
		_outer.tube("ball", at.call(0, 0, -0.012), at.call(0, 0, 0.034), 0.074, 0.070, 36)
		_outer.tube("steel", at.call(0, 0, 0.034), at.call(0, 0, 0.044), 0.050, 0.046, 32)
		_outer.tube("alloy", at.call(0, 0, 0.044), at.call(0, 0, 0.056), 0.022, 0.018, 6)
		for i in 8:
			var a := i * TAU / 8.0
			_outer.tube("steel", at.call(sin(a) * 0.060, cos(a) * 0.060, 0.034), at.call(sin(a) * 0.060, cos(a) * 0.060, 0.041), 0.0062, -1.0, 6)
		_outer.tube("alloy", at.call(0.066, 0, 0.030), at.call(0.30, 0, 0.030), 0.017, -1.0, 20)
		_outer.tube("steel", at.call(0.15, 0, 0.030), at.call(0.19, 0, 0.030), 0.024, -1.0, 20)
		_outer.tube("ball", at.call(0.30, 0, 0.030), at.call(0.62, 0, 0.030), 0.024, -1.0, 20)


# --- chin turret ----------------------------------------------------------------

## How wide the chin turret is at this height.
func _chin_radius(y: float) -> float:
	if y > CHIN_STRAIGHT:
		return CHIN_WIDE
	var t := clampf((CHIN_STRAIGHT - y) / (CHIN_STRAIGHT - CHIN_BOTTOM), 0.0, 1.0)
	return CHIN_WIDE * pow(1.0 - pow(t, 2.8), 0.5)


func _add_chin_shell() -> void:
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
	for side: float in [-1.0, 1.0]:
		_add_chin_slot(CHIN_GUNS * side)
	# Seams between the sheets, with a row of rivets on both sides of each.
	for a: float in [0.0, 0.92, -0.92, 1.95, -1.95]:
		for off: float in [-0.022, 0.0, 0.022]:
			var line := PackedVector3Array()
			for i in 30:
				line.append(_chin_side(PI + a, lerpf(-0.86, -1.44, i / 29.0), off, 0.0))
			if off == 0.0:
				_outer.hose("dark", line, 0.0022, 6)
			else:
				_rivets("grey", line, 0.042, Vector3(sin(PI + a), 0, cos(PI + a)))
	# A hatch on each side to reach the ammunition.
	for a: float in [1.42, -1.42]:
		var frame := PackedVector3Array()
		for corner: Array in [[-1, 1, PI * 0.5], [1, 1, 0.0], [1, -1, -PI * 0.5], [-1, -1, -PI]]:
			for i in 5:
				var b: float = corner[2] + (1.0 - i / 4.0) * PI * 0.5
				frame.append(_chin_side(PI + a, -0.985 + corner[1] * 0.045 + sin(b) * 0.02, corner[0] * 0.050 + cos(b) * 0.02, 0.0))
		_outer.hose("dark", frame, 0.0022, 6, true)
		for x: float in [-1.0, 1.0]:
			for y: float in [-1.0, 1.0]:
				_rivet("steel", _chin_side(PI + a, -0.985 + y * 0.046, x * 0.052, 0.0), Vector3(sin(PI + a), 0, cos(PI + a)), 0.0065)
	# The flange where it meets the nose.
	var top := PackedVector3Array()
	for i in 72:
		top.append(_chin_side(i * TAU / 72.0, -0.845, 0.0, 0.0))
	_outer.hose("grey", top, 0.007, 8, true)


## A spot on the chin turret: the way round it, the height, and how far to the side.
func _chin_side(angle: float, y: float, aside: float, proud: float) -> Vector3:
	var wide := _chin_radius(y)
	var a := angle + aside / maxf(wide, 0.05)
	return Vector3(sin(a) * (wide + proud), y, CHIN.z + cos(a) * (wide + proud))


func _rivet(key: String, at: Vector3, out: Vector3, size := 0.0055) -> void:
	_outer.tube(key, at - out * 0.002, at + out * size * 0.55, size, size * 0.62, 8)


## Rivets along a line of points.
func _rivets(key: String, line: PackedVector3Array, apart: float, out: Vector3, size := 0.0050) -> void:
	var left := apart * 0.5
	for i in line.size() - 1:
		var long := line[i].distance_to(line[i + 1])
		while left < long:
			_rivet(key, line[i].lerp(line[i + 1], left / long), out, size)
			left += apart
		left -= long


func _add_chin() -> void:
	_build_on(_hull._pivot("chin").base, HullB17.CHIN_GUNS, _add_chin_shell)
	_add_barrels("chin", _chin_front(CHIN_GUNS, HullB17.CHIN_GUNS.y, 0.0).distance_to(HullB17.CHIN_GUNS + Vector3(CHIN_GUNS, 0, 0)) - 0.03)
	_hull._add_sight("bombardier", 1.0, 0.50)
	_add_nose_sight()
	# A rubber boot where each barrel comes out.
	var reach := _chin_front(CHIN_GUNS, HullB17.CHIN_GUNS.y, 0.0).distance_to(HullB17.CHIN_GUNS + Vector3(CHIN_GUNS, 0, 0))
	_build_on(_hull._pivot("chin").guns, Vector3.ZERO, func() -> void:
		for side: float in [-1.0, 1.0]:
			var mid := Vector3(CHIN_GUNS * side, 0, -reach)
			_outer.tube("rubber", mid + Vector3(0, 0, 0.05), mid + Vector3(0, 0, -0.022), 0.046, 0.040, 24)
			_outer.tube("steel", mid + Vector3(0, 0, -0.022), mid + Vector3(0, 0, -0.030), 0.043, -1.0, 24))
	# Behind it, the belly's own fairing carries on until it meets the turret.
	var rows: Array[PackedVector3Array] = []
	for step in 3:
		var row := PackedVector3Array()
		var size := 0.98 + step * 0.008
		var z := lerpf(CHIN.z + 0.02, -10.02, step / 2.0)
		for i in CHIN_FAIRING.size() * 2 - 1:
			var spot := CHIN_FAIRING[i] if i < CHIN_FAIRING.size() else CHIN_FAIRING[CHIN_FAIRING.size() * 2 - 2 - i] * Vector2(-1, 1)
			row.append(Vector3(spot.x * size, spot.y * size, z))
		rows.append(row)
	_surface("grey", rows, false)
	for x: float in [-1.0, 1.0]:      # rivets along the edge next to the turret
		var line := PackedVector3Array()
		for i in 5:
			line.append(Vector3((0.450 if i > 0 else 0.449) * x, lerpf(-0.86, -1.10, i / 4.0), -10.40))
		_rivets("grey", line, 0.042, Vector3(x, 0, 0))


## The bombardier's sight for the chin turret: a slanted glass over a lamp housing.
## It hangs on a jointed arm, which hull_b17.gd bends as the sight moves.
func _add_nose_sight() -> void:
	var kit := MeshKit.new()
	for key in _looks:
		kit.material(key, _outer.look(key))
	kit.material("black", Materials.painted(Color(0.035, 0.035, 0.036), 0.10, 0.20, 0.55))
	var glass: MeshInstance3D = _hull._sights.bombardier.glass
	var half: Vector2 = (glass.mesh as QuadMesh).size * 0.5
	var low := -half.y
	for x: float in [-1.0, 1.0]:
		# Side plates that hold the glass, wide at the foot.
		kit.bar("black", Vector3(half.x * x, low - 0.004, 0.012), Vector3(half.x * x, half.y * 0.96, 0), 0.016, 0.0045, Vector3(x, 0, 0))
		kit.bar("black", Vector3(half.x * x, low - 0.004, 0.040), Vector3(half.x * x, half.y * 0.25, 0.004), 0.010, 0.0045, Vector3(x, 0, 0))
		kit.tube("steel", Vector3(half.x * x, half.y * 0.70, 0), Vector3((half.x + 0.006) * x, half.y * 0.70, 0), 0.0045, -1.0, 10)
		kit.tube("steel", Vector3(half.x * x, low * 0.60, 0.010), Vector3((half.x + 0.006) * x, low * 0.60, 0.010), 0.0045, -1.0, 10)
	kit.tube("black", Vector3(-half.x, half.y, 0), Vector3(half.x, half.y, 0), 0.0028, -1.0, 8)
	# The housing, with the lens on top, the lamp at the back and a dimmer knob.
	kit.box("black", Vector3(0, low - 0.024, 0.014), Vector3(half.x * 2.0 + 0.012, 0.040, 0.072))
	kit.tube("black", Vector3(0, low - 0.004, 0.014), Vector3(0, low + 0.004, 0.014), 0.032, 0.029, 32)
	kit.tube("black", Vector3(0, low - 0.044, 0.014), Vector3(0, low - 0.100, 0.014), 0.034, 0.028, 28)
	kit.tube("steel", Vector3(0, low - 0.058, 0.014), Vector3(0, low - 0.064, 0.014), 0.0355, -1.0, 28)
	kit.tube("black", Vector3(0, low - 0.076, 0.014), Vector3(0, low - 0.076, 0.070), 0.017, 0.015, 24)
	kit.tube("rubber", Vector3(half.x + 0.006, low - 0.024, 0.014), Vector3(half.x + 0.024, low - 0.024, 0.014), 0.014, 0.012, 20)
	kit.box("alloy", Vector3(-0.012, low - 0.026, 0.0505), Vector3(0.050, 0.016, 0.0015))
	for x: float in [-1.0, 1.0]:
		for y: float in [-0.010, -0.038]:
			kit.tube("steel", Vector3(x * half.x * 0.88, low + y, 0.050), Vector3(x * half.x * 0.88, low + y, 0.053), 0.0038, -1.0, 6)
	kit.ball("steel", Vector3(0, low - 0.108, 0.014), Vector3.ONE * 0.036)
	kit.finish(_hull._sights.bombardier.node)
	_hull._sights.bombardier.foot = Vector3(0, low - 0.108, 0.014)
	# The arm: two tubes with a joint, from a socket on the floor.
	var socket := HullB17.SIGHT_SOCKET
	_inner.tube("olive", socket - Vector3(0, 0.06, 0), socket - Vector3(0, 0.045, 0), 0.055, 0.050, 28)
	_inner.tube("steel", socket - Vector3(0, 0.045, 0), socket, 0.022, 0.019, 20)
	for i in 4:
		var a := (i + 0.5) * PI * 0.5
		_inner.tube("steel", socket + Vector3(sin(a) * 0.040, -0.046, cos(a) * 0.040), socket + Vector3(sin(a) * 0.040, -0.039, cos(a) * 0.040), 0.006, -1.0, 6)
	var arms: Array[Node3D] = []
	for long: float in HullB17.SIGHT_ARM:
		var arm := Node3D.new()
		_hull.add_child(arm)
		kit.tube("olive", Vector3(0, 0.012, 0), Vector3(0, long - 0.012, 0), 0.0125, 0.0115, 18)
		kit.tube("steel", Vector3(0, long * 0.5 - 0.02, 0), Vector3(0, long * 0.5 + 0.02, 0), 0.0155, -1.0, 18)
		kit.tube("steel", Vector3(-0.017, long, 0), Vector3(0.017, long, 0), 0.019, -1.0, 20)
		kit.tube("rubber", Vector3(0.017, long, 0), Vector3(0.026, long, 0), 0.013, 0.012, 12)
		kit.finish(arm)
		arms.append(arm)
	_hull._sights.bombardier.arms = arms


func _chin_front(x: float, y: float, proud: float) -> Vector3:
	var wide := _chin_radius(y)
	return Vector3(x, y, CHIN.z - sqrt(maxf(wide * wide - x * x, 0.0)) - proud)


## The tall opening a gun swings up and down in, with a metal lip.
func _add_chin_slot(x: float) -> void:
	var half := 0.046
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
	_surface("boot", rows, false)
	_outer.hose("grey", lip, 0.007, 8, true)
	# Canvas closes it, with a zip that the barrel opens as it moves.
	var zip := PackedVector3Array()
	var folds := [PackedVector3Array(), PackedVector3Array()]
	for i in 37:
		var y := lerpf(-0.862, -1.373, i / 36.0)
		zip.append(_chin_front(x, y, 0.005))
		for k in 2:
			folds[k].append(_chin_front(x + (k - 0.5) * 0.050 + sin(i * 1.7) * 0.002, y, 0.003))
	_outer.hose("steel", zip, 0.0032, 6)
	for fold: PackedVector3Array in folds:
		_outer.hose("boot", fold, 0.0060, 6)
	for side: float in [-1.0, 1.0]:
		var line := PackedVector3Array()
		for i in 19:
			line.append(_chin_front(x + side * (half + 0.020), lerpf(-0.87, -1.37, i / 18.0), 0.0))
		_rivets("grey", line, 0.036, Vector3(0, 0, -1), 0.0055)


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
	var way := Vector3(0, -0.50, -0.866).normalized()
	var from := Vector3(0, _nose_middle() - 0.02, NOSE_BACK - 0.08)
	var far := 0.0
	while _inside_nose(from + way * far):
		far += 0.004
	var middle := from + way * (far - 0.075)
	_pane = Plane(way, middle)
	var rows: Array[PackedVector3Array] = []
	for r in steps + 1:
		var row := PackedVector3Array()
		for i in sides:
			var p := _nose_point(-i * TAU / sides, r / float(steps))
			var over := _pane.distance_to(p)
			row.append(p - way * over if over > 0.0 else p)
		rows.append(row)
	_surface("nose_glass", rows)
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
	_add_aiming_window(middle, way, up)
	var band: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
	for i in 144:
		var a := -i * TAU / 144.0
		var rim := _hull.skin(NOSE_BACK, a)
		var out := Vector3(sin(a), cos(a), 0)
		band[0].append(rim + out * 0.004 + Vector3(0, 0, 0.045))
		band[1].append(rim + out * 0.009)
		band[2].append(_nose_point(a, 0.135) + out * 0.004)
	_surface("drab", band)
	band.reverse()                     # and from the inside
	_surface("shade", band)
	for i in 64:
		var a := i * TAU / 64.0
		var out := Vector3(sin(a), cos(a), 0)
		_rivet("steel", _nose_point(a, 0.085) + out * 0.007, out, 0.0068)


## The bombardier aims through a flat window. Its frame has straight sides that come
## together at the foot, and two strips run on from it to the edge of the nose.
func _add_aiming_window(middle: Vector3, way: Vector3, up: Vector3) -> void:
	var line := PackedVector3Array()
	var corners := [Vector2(-0.180, 0.230), Vector2(0.180, 0.230), Vector2(0.115, -0.225), Vector2(-0.115, -0.225)]
	for i in 4:
		var c: Vector2 = corners[i]
		var a := c.direction_to(corners[posmod(i - 1, 4)]) * 0.055
		var b := c.direction_to(corners[(i + 1) % 4]) * 0.055
		for k in 7:
			var t := k / 6.0
			var p := c + a * (1.0 - t) * (1.0 - t) + b * t * t
			line.append(middle + Vector3.RIGHT * p.x + up * p.y)
	for i in line.size():
		var a := line[i]
		var b := line[(i + 1) % line.size()]
		var along := (b - a).normalized()
		for lift: float in [0.004, -0.004]:
			_outer.bar("trim", a + way * lift - along * 0.004, b + way * lift + along * 0.004, 0.026, 0.005, way)
	_rivets("steel", line + line.slice(0, 1), 0.034, way, 0.0045)
	_rivets("steel", line + line.slice(0, 1), 0.034, -way, 0.0045)
	for side: float in [-1.0, 1.0]:
		for top: bool in [true, false]:
			var x := (0.168 if top else 0.105) * side
			var strip := PackedVector3Array()
			var y := _nose_middle() + (0.95 if top else -0.95)
			while true:
				y += -0.012 if top else 0.012
				if not _inside_nose(Vector3(x, y, NOSE_BACK - 0.075)):
					continue
				var near := NOSE_BACK
				var far := NOSE_BACK - NOSE_LONG
				for k in 20:            # how far forward the glass is here
					var mid := (near + far) * 0.5
					if _inside_nose(Vector3(x, y, mid)):
						near = mid
					else:
						far = mid
				var p := Vector3(x, y, near)
				p -= way * maxf(_pane.distance_to(p), 0.0)
				strip.append(p)
				var place := (p - middle).dot(up)
				if _pane.distance_to(p) > -0.001 and (place < 0.235 if top else place > -0.230):
					break
			for i in strip.size() - 1:
				var out := Vector3(strip[i].x, strip[i].y - _nose_middle(), -0.3).normalized()
				_outer.bar("trim", strip[i], strip[i + 1], 0.020, 0.007, out)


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
	_hull._prop("b17_nose", Vector3(0, NOSE_FLOOR, NOSE_ROOM), Basis.IDENTITY, 0.95)


## A gun in the window on either side of the nose. They are only there to be seen:
## the bombardier has the far better chin turret.
func _add_cheek_guns() -> void:
	for side: float in [-1.0, 1.0]:
		var at := HullB17.CHEEK_GUN * Vector3(side, 1, 1)
		var turn := Basis.from_euler(Vector3(0, -0.52 * side, 0))
		_hull._prop("waist_gun_top", at + turn * Vector3(0, -Hull.GUN_TILTS_AT, 0.25), turn * Basis(Vector3.UP, PI))
		var way := Vector3(sin(0.52) * side, 0.0, -cos(0.52))
		# Its ammunition comes up from a box on the wall through a bendy metal chute.
		var box := _hull.skin(-10.90, 1.86 * side, 0.12)
		_inner.box("olive", box, Vector3(0.12, 0.17, 0.24))
		_inner.box("frame", box + Vector3(0, 0.088, 0), Vector3(0.128, 0.010, 0.248))
		_inner.box("steel", box + Vector3(-0.063 * side, 0.060, 0), Vector3(0.006, 0.034, 0.030))
		var from := box + Vector3(0, 0.09, -0.04)
		var to := at + turn * Vector3(-0.060 * side, -0.005, 0.24)
		var before := from
		for i in range(1, 23):
			var t := i / 22.0
			var here := from.bezier_interpolate(from + Vector3(-0.10 * side, 0.20, 0.0), to + turn * Vector3(-0.17 * side, -0.02, 0.02), to, t)
			_inner.bar("chute", before, here + (here - before) * 0.15, 0.088, 0.026 if i % 2 else 0.022, turn * Vector3(-side, 0.35, 0))
			before = here
		_outer.ball("steel", at, Vector3.ONE * 0.105)
		_outer.tube("steel", at - way * 0.028, at + way * 0.028, 0.066, 0.060, 28)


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


# --- tail ---------------------------------------------------------------------------

func _add_tail() -> void:
	for side: float in [-1.0, 1.0]:
		_outer.ball("rubber", HullB17.TAIL_GUNS + Vector3(TAIL_GUNS * side, 0, 0.0), Vector3(0.10, 0.14, 0.10))
	_add_barrels("tail", 0.03)
	_add_ring_sight()
	B17TailRoom.new(_hull, _inner).build()
	# The gunner's room. The back halves of the guns swing in their cradle.
	_hull._prop("b17_tail", TAIL_ROOM, Basis.IDENTITY, TAIL_SIZE)
	var hinge := TAIL_ROOM + Vector3(0, 0.745, 0.88) * TAIL_SIZE
	var inside := Node3D.new()
	_hull.add_child(inside)
	inside.position = hinge
	var back := Basis(Vector3.UP, PI)
	var guns := _hull._prop("b17_tail_guns", back * (TAIL_ROOM - hinge), back, TAIL_SIZE)
	guns.reparent(inside, false)
	_hull._add_grips("tail", inside, guns, Vector3(0.137, 0.736, 0.606), "grip_thin")
	_hull._pivots.tail.inside = inside


## The tail sight, after photographs: a flat ring on a fork on the skin outside,
## and a rod out to a pin. Links turn it with the guns, which sit too low to look along.
func _add_ring_sight() -> void:
	const RING := 0.048
	const PIN := -0.27              # how far behind the plane the pin stands
	const UP := HullB17.TAIL_RING
	_hull._add_sight("tail", 0.62, HullB17.TAIL_EYE)
	_hull._sights.tail.glass.free()
	var node: Node3D = _hull._sights.tail.node
	var glass := Node3D.new()        # what only the gunner sees: nothing here
	node.add_child(glass)
	_hull._sights.tail.glass = glass
	var kit := MeshKit.new()
	kit.material("black", Materials.painted(Color(0.035, 0.036, 0.038), 0.10, 0.35, 0.50))
	kit.material("wire", Materials.painted(Color(0.035, 0.036, 0.038), 0.0, 0.3, 0.55))
	for i in 48:
		var a := i * TAU / 48.0
		var b := (i + 1) * TAU / 48.0
		var out := Vector3(cos((a + b) * 0.5), sin((a + b) * 0.5), 0)
		kit.bar("black", Vector3(cos(a) * RING, UP + sin(a) * RING, 0), Vector3(cos(b) * RING, UP + sin(b) * RING, 0), 0.013, 0.0028, out)
	var hub := PackedVector3Array()
	for i in 24:
		hub.append(Vector3(cos(i * TAU / 24.0) * 0.0085, UP + sin(i * TAU / 24.0) * 0.0085, 0))
	kit.hose("wire", hub, 0.0016, 8, true)
	for i in 4:
		var way := Vector3(cos(i * PI * 0.5), sin(i * PI * 0.5), 0)
		kit.tube("wire", way * 0.0085 + Vector3(0, UP, 0), way * RING + Vector3(0, UP, 0), 0.0015, -1.0, 8)
	kit.tube("black", Vector3(0, 0, 0.022), Vector3(0, 0, PIN - 0.010), 0.0075, -1.0, 16)
	kit.tube("black", Vector3(0, 0, 0.012), Vector3(0, 0, -0.012), 0.0115, -1.0, 16)
	kit.tube("black", Vector3(0, 0.006, PIN), Vector3(0, UP - 0.014, PIN), 0.0036, 0.0030, 10)
	kit.tube("wire", Vector3(0, UP - 0.014, PIN), Vector3(0, UP, PIN), 0.0016, -1.0, 8)
	kit.ball("wire", Vector3(0, UP, PIN), Vector3.ONE * 0.0048)
	kit.finish(node)
	# The fork turns to the sides, but doesn't tilt.
	var fork := Node3D.new()
	_hull.add_child(fork)
	fork.position = HullB17.TAIL_SIGHT
	_hull._sights.tail.fork = fork
	kit.material("olive", Materials.painted(Color(0.265, 0.285, 0.165), 0.10, 0.10, 0.62))
	kit.material("bolt", _hull._kit.look("steel"))
	for side: float in [-1.0, 1.0]:
		kit.box("olive", Vector3(0.0155 * side, -0.046, 0), Vector3(0.005, 0.116, 0.026))
		kit.tube("bolt", Vector3(0.018 * side, 0, 0), Vector3(0.024 * side, 0, 0), 0.0080, 0.0070, 6)
	kit.box("olive", Vector3(0, -0.060, 0), Vector3(0.030, 0.005, 0.024))
	kit.tube("olive", Vector3(0, -0.112, 0), Vector3(0, -0.096, 0), 0.034, 0.030, 24)
	kit.finish(fork)
	for part: Node in node.find_children("*", "MeshInstance3D", true, false) + fork.get_children():
		part.layers = Hull.OUTSIDE_LAYER
