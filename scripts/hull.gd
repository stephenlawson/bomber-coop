class_name Hull
extends Node3D
## The bomber: skin, interior, wings and the solid shapes you walk on.
##
## It never moves. The world turns around it instead (see outside_world.gd), so
## walking about inside is as steady as walking in a parked plane.
## Forward is -Z, right is +X, up is +Y. Units are meters.

const FLOOR := -0.75
const DECK := -0.15            # raised cockpit floor
const RAMP_BACK := -3.3
const RAMP_FRONT := -4.6
const COCKPIT_FRONT := -5.75
const FLOOR_BACK := 6.6
const WALL := 0.93             # half width of the walkable space
const SIDES := 48
const SPAWN := Vector3(0.0, FLOOR + 0.05, 1.0)
const PILOT_SEAT := Vector3(-0.44, DECK, -5.05)
const COPILOT_SEAT := Vector3(0.44, DECK, -5.05)
const EYE_SEATED := 1.22
const OUTSIDE_LAYER := 2       # not lit by the lamps inside

enum Kind { SOLID, GLASS, OPEN }

# z, center height, half width, height above center, depth below center
const SHAPE := [
	[-9.25, -0.30, 0.22, 0.22, 0.22],
	[-9.05, -0.29, 0.52, 0.50, 0.50],
	[-8.60, -0.27, 0.80, 0.78, 0.78],
	[-7.80, -0.23, 1.00, 0.92, 1.00],
	[-6.90, -0.15, 1.12, 0.92, 1.12],
	[-6.25, -0.06, 1.20, 0.90, 1.20],
	[-5.60, 0.00, 1.25, 1.72, 1.25],
	[-4.30, 0.00, 1.25, 1.74, 1.25],
	[-2.80, 0.00, 1.25, 1.30, 1.25],
	[6.00, 0.00, 1.25, 1.25, 1.25],
	[9.00, 0.20, 0.88, 0.88, 0.90],
	[12.40, 0.48, 0.42, 0.44, 0.46],
	[13.30, 0.55, 0.12, 0.14, 0.14],
]

var _kit := MeshKit.new()
var _gauges: Dictionary = {}


func _ready() -> void:
	_add_solids()
	if DisplayServer.get_name() == "headless":
		return
	_setup_materials()
	_add_skin()
	_add_ribs()
	_add_floor()
	_add_bulkhead(-3.05)
	_add_bulkhead(-0.55)
	_add_bulkhead(2.05)
	_add_bulkhead(6.62, false)
	_add_cockpit()
	_add_bomb_bay()
	_add_radio_room()
	_add_waist()
	_add_details()
	_add_wings()
	_add_tail()
	_kit.finish(self)
	_add_lights()


# --- shape -----------------------------------------------------------------

static func ring(z: float) -> Array:
	if z <= SHAPE[0][0]:
		return SHAPE[0]
	for i in range(1, SHAPE.size()):
		if z <= SHAPE[i][0]:
			var a: Array = SHAPE[i - 1]
			var b: Array = SHAPE[i]
			var w: float = (z - a[0]) / (b[0] - a[0])
			var out := []
			for k in 5:
				out.append(lerpf(a[k], b[k], w))
			return out
	return SHAPE[-1]


## Point on the skin. Angle 0 is the top, positive goes to the right wing.
static func skin(z: float, angle: float, inset := 0.0) -> Vector3:
	var r := ring(z)
	var up := cos(angle)
	var tall: float = r[3] if up > 0.0 else r[4]
	return Vector3(sin(angle) * (r[2] - inset), r[1] + up * (tall - inset), z)


static func kind_at(z: float, degrees: float) -> Kind:
	var a := absf(degrees)
	if z < -8.6:
		return Kind.GLASS
	if z > -6.2 and z < -5.62 and a < 72.0:
		return Kind.GLASS
	if z > -5.6 and z < -4.45 and a > 34.0 and a < 74.0:
		return Kind.GLASS
	if z > -7.75 and z < -7.0 and a > 60.0 and a < 97.0:
		return Kind.GLASS
	if z > 0.3 and z < 1.5 and a < 22.0:
		return Kind.GLASS
	if z > 3.4 and z < 4.6 and a > 45.0 and a < 97.0:
		return Kind.OPEN
	return Kind.SOLID


func _slices() -> Array[float]:
	# Edges that must line up exactly with windows and shape changes.
	var marks: Array[float] = [-9.25, -9.05, -8.6, -7.8, -7.75, -7.0, -6.9, -6.25,
		-6.2, -5.62, -5.6, -4.45, -4.3, -2.8, 0.3, 1.5, 3.4, 4.6, 6.0, 9.0, 12.4, 13.3]
	var out: Array[float] = []
	for i in marks.size() - 1:
		var steps := maxi(1, ceili((marks[i + 1] - marks[i]) / 0.35))
		for k in steps:
			out.append(lerpf(marks[i], marks[i + 1], float(k) / steps))
	out.append(marks[-1])
	return out


func _add_skin() -> void:
	var slices := _slices()
	var outer := SurfaceTool.new()
	var inner := SurfaceTool.new()
	var glass := SurfaceTool.new()
	for st: SurfaceTool in [outer, inner, glass]:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var step := TAU / SIDES
	for zi in slices.size() - 1:
		var z0 := slices[zi]
		var z1 := slices[zi + 1]
		for i in SIDES:
			var a0 := i * step - PI
			var a1 := a0 + step
			var kind := kind_at((z0 + z1) * 0.5, rad_to_deg((a0 + a1) * 0.5))
			if kind == Kind.SOLID:
				_quad(outer, z0, z1, a0, a1, 0.0, true)
				_quad(inner, z0, z1, a0, a1, 0.035, false)
			elif kind == Kind.GLASS:
				_quad(glass, z0, z1, a0, a1, 0.015, true)
			# Frame wherever solid skin meets a window.
			var next_side := kind_at((z0 + z1) * 0.5, rad_to_deg(a1 + step * 0.5))
			if (kind == Kind.SOLID) != (next_side == Kind.SOLID):
				_frame(skin(z0, a1, 0.02), skin(z1, a1, 0.02), a1)
			if zi + 2 < slices.size():
				var next_z := kind_at((z1 + slices[zi + 2]) * 0.5, rad_to_deg((a0 + a1) * 0.5))
				if (kind == Kind.SOLID) != (next_z == Kind.SOLID):
					_frame(skin(z1, a0, 0.02), skin(z1, a1, 0.02), a0)
				elif kind == Kind.GLASS and zi % 2 == 0 and z0 < -8.6:
					_frame(skin(z1, a0, 0.02), skin(z1, a1, 0.02), a0, 0.022)
			# Slim bars that split big windows into panes.
			if kind == Kind.GLASS and next_side == Kind.GLASS and i % 4 == 0:
				_frame(skin(z0, a1, 0.02), skin(z1, a1, 0.02), a1, 0.026)
	_commit(outer, "hull_out", Materials.painted(Color(0.35, 0.345, 0.235), 0.10, 0.05, 0.76, true))
	_commit(inner, "hull_in", Materials.painted(Color(0.43, 0.47, 0.32), 0.22, 0.12, 0.58, true))
	_commit(glass, "glass", Materials.glass()).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _quad(st: SurfaceTool, z0: float, z1: float, a0: float, a1: float, inset: float, outward: bool) -> void:
	var corners := [[z0, a0], [z0, a1], [z1, a1], [z1, a0]]
	var order := [0, 1, 2, 0, 2, 3] if outward else [0, 2, 1, 0, 3, 2]
	for k: int in order:
		var c: Array = corners[k]
		st.set_uv(Vector2(c[1] * 1.25, c[0]))
		st.set_normal(_skin_normal(c[0], c[1]) * (1.0 if outward else -1.0))
		st.add_vertex(skin(c[0], c[1], inset))


func _skin_normal(z: float, a: float) -> Vector3:
	var along := skin(z + 0.02, a) - skin(z - 0.02, a)
	var around := skin(z, a + 0.02) - skin(z, a - 0.02)
	return along.cross(around).normalized() * -1.0


func _frame(p0: Vector3, p1: Vector3, angle: float, width := 0.05) -> void:
	_kit.bar("frame", p0, p1 + (p1 - p0).normalized() * 0.01, width, 0.055, Vector3(sin(angle), cos(angle), 0))


func _commit(st: SurfaceTool, title: String, mat: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = title
	node.mesh = st.commit()
	node.material_override = mat
	if title in ["hull_out", "wings", "tailplane", "fin"]:
		node.layers = OUTSIDE_LAYER
	add_child(node)
	return node


# --- interior --------------------------------------------------------------

func _setup_materials() -> void:
	_kit.material("frame", Materials.painted(Color(0.41, 0.45, 0.30), 0.22, 0.12, 0.60))
	_kit.material("steel", Materials.painted(Color(0.24, 0.24, 0.25), 0.25, 0.55, 0.42))
	_kit.material("alloy", Materials.painted(Color(0.62, 0.63, 0.62), 0.2, 0.75, 0.42))
	_kit.material("panel", Materials.painted(Color(0.135, 0.137, 0.135), 0.08, 0.05, 0.66))
	_kit.material("olive", Materials.painted(Color(0.33, 0.325, 0.215), 0.1, 0.05, 0.78))
	_kit.material("bomb", Materials.painted(Color(0.35, 0.36, 0.24), 0.16, 0.1, 0.60))
	_kit.material("yellow", Materials.painted(Color(0.76, 0.58, 0.16), 0.2, 0.05, 0.55))
	_kit.material("wood", Materials.painted(Color(0.50, 0.42, 0.31), 0.0, 0.0, 0.86))
	_kit.material("leather", Materials.painted(Color(0.33, 0.235, 0.165), 0.0, 0.0, 0.62))
	_kit.material("canvas", Materials.painted(Color(0.55, 0.51, 0.39), 0.0, 0.0, 0.95))
	_kit.material("rubber", Materials.painted(Color(0.12, 0.12, 0.12), 0.0, 0.0, 0.85))


func _add_ribs() -> void:
	var z := -7.7
	while z < 6.5:
		for i in SIDES:
			var a0 := i * TAU / SIDES - PI
			var a1 := a0 + TAU / SIDES
			var mid := rad_to_deg((a0 + a1) * 0.5)
			if kind_at(z, mid) == Kind.SOLID:
				_kit.bar("frame", skin(z, a0, 0.065), skin(z, a1, 0.065), 0.035, 0.06,
					Vector3(sin(a0), cos(a0), 0))
		z += 0.70
	# Long stringers, broken where there are windows.
	for degrees: float in [27.0, 44.0, 62.0, 84.0, 104.0, 118.0]:
		for side: float in [-1.0, 1.0]:
			var start := -2.7
			while start < 6.4:
				var a := deg_to_rad(degrees * side)
				if kind_at(start + 0.17, degrees * side) == Kind.SOLID:
					_kit.bar("frame", skin(start, a, 0.045), skin(start + 0.35, a, 0.045), 0.022, 0.025,
						Vector3(sin(a), cos(a), 0))
				start += 0.35


func _add_floor() -> void:
	var z := RAMP_BACK
	while z < FLOOR_BACK - 0.01:
		var half := 0.40 if z < -0.55 else 0.94
		_kit.box("wood", Vector3(0, FLOOR - 0.02, z + 0.345), Vector3(half * 2.0, 0.04, 0.68))
		for x: float in [-0.28, 0.28]:
			_kit.box("alloy", Vector3(x, FLOOR + 0.002, z + 0.345), Vector3(0.03, 0.006, 0.66))
		z += 0.70
	# Steps up to the cockpit. The collision underneath is a smooth ramp.
	for i in 3:
		var t := (i + 1.0) / 3.0
		_kit.box("alloy", Vector3(0, lerpf(FLOOR, DECK, t) - 0.03, lerpf(RAMP_BACK, RAMP_FRONT, (i + 0.5) / 3.0)),
			Vector3(0.80, 0.06, 0.45))
	_kit.box("alloy", Vector3(0, DECK - 0.02, -5.35), Vector3(2.2, 0.04, 1.55))


func _add_bulkhead(z: float, door := true) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var low := FLOOR
	var high := FLOOR + 1.84
	var middle := Vector3(0, (low + high) * 0.5, z)
	var half := Vector2(0.42, (high - low) * 0.5)
	for i in SIDES * 2:
		var a0 := i * PI / SIDES - PI
		var a1 := a0 + PI / SIDES
		var o0 := skin(z, a0, 0.03)
		var o1 := skin(z, a1, 0.03)
		var i0 := _door_edge(o0, middle, half) if door else middle
		var i1 := _door_edge(o1, middle, half) if door else middle
		for face: float in [1.0, -1.0]:
			var shift := Vector3(0, 0, 0.012 * face)
			var points := [o0, o1, i1, o0, i1, i0]
			if face > 0.0:
				points = [o0, i1, o1, o0, i0, i1]
			for p: Vector3 in points:
				st.set_normal(Vector3(0, 0, face))
				st.set_uv(Vector2(p.x, p.y * 0.8 + 0.2))
				st.add_vertex(p + shift)
	_commit(st, "bulkhead", Materials.painted(Color(0.43, 0.47, 0.32), 0.22, 0.12, 0.58, true))
	if door:
		for x: float in [-0.42, 0.42]:
			_kit.box("frame", Vector3(x, (low + high) * 0.5, z), Vector3(0.045, high - low, 0.07))
		_kit.box("frame", Vector3(0, high, z), Vector3(0.88, 0.045, 0.07))


func _door_edge(outer: Vector3, middle: Vector3, half: Vector2) -> Vector3:
	var d := outer - middle
	var scale_x := half.x / maxf(absf(d.x), 0.0001)
	var scale_y := half.y / maxf(absf(d.y), 0.0001)
	var k := minf(minf(scale_x, scale_y), 1.0)
	return Vector3(middle.x + d.x * k, middle.y + d.y * k, middle.z)


func _add_cockpit() -> void:
	# Main panel with live instruments.
	var tilt := Basis(Vector3.RIGHT, deg_to_rad(-14.0))
	_kit.box("panel", Vector3(0, 0.60, -5.93), Vector3(2.02, 0.52, 0.05), tilt)
	_kit.box("leather", Vector3(0, 0.885, -5.90), Vector3(2.06, 0.05, 0.24), tilt)
	var layout := [
		["speed", -0.70, 0.70], ["horizon", -0.44, 0.70], ["altitude", -0.18, 0.70],
		["heading", -0.44, 0.50], ["climb", -0.18, 0.50], ["throttle", -0.70, 0.50],
	]
	for item: Array in layout:
		_add_gauge(item[0], Vector3(item[1], item[2], -5.90 + (item[2] - 0.60) * -0.25), 0.098, tilt)
	for row in 2:
		for col in 5:
			_add_gauge("", Vector3(0.10 + col * 0.175, 0.70 - row * 0.19, -5.90 + (0.10 - row * 0.19) * -0.25),
				0.066, tilt, 0.25 + 0.09 * ((col * 3 + row * 5) % 6))
	# Throttle stand between the seats.
	_kit.box("panel", Vector3(0, 0.12, -5.62), Vector3(0.26, 0.54, 0.36))
	for i in 4:
		var x := -0.084 + i * 0.056
		_kit.tube("alloy", Vector3(x, 0.38, -5.62), Vector3(x, 0.52, -5.68), 0.007)
		_kit.ball("rubber", Vector3(x, 0.53, -5.685), Vector3(0.035, 0.035, 0.035))
	for seat: Vector3 in [PILOT_SEAT, COPILOT_SEAT]:
		_kit.box("steel", seat + Vector3(0, 0.21, 0.02), Vector3(0.10, 0.42, 0.34))
		_kit.box("leather", seat + Vector3(0, 0.45, 0.0), Vector3(0.44, 0.11, 0.44))
		_kit.box("leather", seat + Vector3(0, 0.80, 0.25), Vector3(0.42, 0.64, 0.10), Basis(Vector3.RIGHT, 0.12))
		_kit.box("olive", seat + Vector3(0, 0.84, 0.315), Vector3(0.50, 0.82, 0.02), Basis(Vector3.RIGHT, 0.12))
		_kit.tube("steel", seat + Vector3(0, 0.02, -0.66), seat + Vector3(0, 0.66, -0.56), 0.022)
		# Control wheel: a ring cut open at the top.
		for i in range(2, 15):
			var a0 := i * TAU / 16.0
			var a1 := a0 + TAU / 16.0
			var hub := seat + Vector3(0, 0.70, -0.53)
			_kit.tube("rubber", hub + Vector3(sin(a0) * 0.17, cos(a0) * 0.14, 0),
				hub + Vector3(sin(a1) * 0.17, cos(a1) * 0.14, 0), 0.014, -1.0, 8)
		_kit.tube("steel", seat + Vector3(-0.16, 0.70, -0.53), seat + Vector3(0.16, 0.70, -0.53), 0.012)
	for x: float in [-1.02, 1.02]:
		_kit.box("panel", Vector3(x, 0.16, -5.1), Vector3(0.16, 0.30, 0.9))


func _add_gauge(key: String, at: Vector3, radius: float, tilt: Basis, still := 0.0) -> void:
	var node := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(radius, radius) * 2.0
	node.mesh = quad
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/gauge.gdshader")
	mat.set_shader_parameter("value", still)
	mat.set_shader_parameter("horizon", key == "horizon")
	if key == "heading":
		mat.set_shader_parameter("sweep", 359.9)
		mat.set_shader_parameter("ticks", 12.0)
	node.material_override = mat
	node.transform = Transform3D(tilt, at)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	if key != "":
		_gauges[key] = mat


func update_gauges(s: FlightState) -> void:
	if _gauges.is_empty():
		return
	var climb := s.speed * sin(s.pitch)
	_gauges.speed.set_shader_parameter("value", s.speed * 2.237 / 300.0)
	_gauges.altitude.set_shader_parameter("value", s.altitude * 3.2808 / 30000.0)
	_gauges.heading.set_shader_parameter("value", fposmod(s.heading / TAU + 0.5, 1.0))
	_gauges.climb.set_shader_parameter("value", 0.5 + climb / 50.0)
	_gauges.throttle.set_shader_parameter("value", s.throttle)
	_gauges.horizon.set_shader_parameter("bank", s.bank)
	_gauges.horizon.set_shader_parameter("pitch", s.pitch)


func _add_bomb_bay() -> void:
	for side: float in [-1.0, 1.0]:
		for z: float in [-2.75, -0.85]:
			_kit.box("frame", Vector3(0.47 * side, 0.10, z), Vector3(0.05, 1.9, 0.09))
		for row in 4:
			var y := -0.62 + row * 0.40
			var x := side * (0.74 if row < 3 else 0.68)
			_kit.pill("bomb", Vector3(x, y, -2.35), Vector3(x, y, -1.55), 0.155)
			_kit.tube("bomb", Vector3(x, y, -1.45), Vector3(x, y, -1.10), 0.11, 0.05)
			_kit.tube("yellow", Vector3(x, y, -2.30), Vector3(x, y, -2.27), 0.158, -1.0, 20)
			_kit.box("bomb", Vector3(x, y, -1.12), Vector3(0.27, 0.012, 0.18))
			_kit.box("bomb", Vector3(x, y, -1.12), Vector3(0.012, 0.27, 0.18))
			_kit.box("steel", Vector3(0.52 * side, y + 0.03, -1.9), Vector3(0.09, 0.05, 0.42))
	# Folded doors under the catwalk.
	for side: float in [-1.0, 1.0]:
		_kit.box("hull_dark", Vector3(0.55 * side, -1.02, -1.8), Vector3(0.95, 0.03, 2.4), Basis(Vector3.BACK, 0.35 * side))
	_kit.material("hull_dark", Materials.painted(Color(0.36, 0.40, 0.27), 0.2, 0.1, 0.65))


func _add_radio_room() -> void:
	_kit.box("wood", Vector3(-0.80, -0.02, 0.45), Vector3(0.44, 0.035, 1.25))
	_kit.tube("alloy", Vector3(-0.62, FLOOR, -0.05), Vector3(-0.62, -0.03, -0.05), 0.016)
	_kit.tube("alloy", Vector3(-0.62, FLOOR, 0.98), Vector3(-0.62, -0.03, 0.98), 0.016)
	for i in 3:
		var z := 0.02 + i * 0.42
		_kit.box("panel", Vector3(-0.90, 0.17, z), Vector3(0.24, 0.32, 0.38))
		for k in 3:
			_kit.tube("alloy", Vector3(-0.78, 0.09, z - 0.11 + k * 0.11), Vector3(-0.755, 0.09, z - 0.11 + k * 0.11), 0.021)
		_kit.box("alloy", Vector3(-0.777, 0.23, z), Vector3(0.006, 0.09, 0.22))
	_kit.box("canvas", Vector3(-0.72, 0.004, 0.55), Vector3(0.21, 0.006, 0.29))
	_kit.box("leather", Vector3(-0.66, -0.36, 1.28), Vector3(0.36, 0.06, 0.36))
	_kit.tube("steel", Vector3(-0.66, FLOOR, 1.28), Vector3(-0.66, -0.38, 1.28), 0.03)


func _add_waist() -> void:
	for side: float in [-1.0, 1.0]:
		# .50 caliber gun on a post at each open window.
		var z := 4.0
		var pivot := Vector3(0.98 * side, 0.30, z)
		_kit.tube("steel", Vector3(0.98 * side, -0.45, z), pivot, 0.028)
		var out := Vector3(side, 0.02, -0.10).normalized()
		var turn := Basis.looking_at(out, Vector3.UP)
		_kit.box("steel", pivot - out * 0.10 + Vector3(0, 0.07, 0), Vector3(0.085, 0.13, 0.62), turn)
		_kit.tube("steel", pivot + out * 0.20 + Vector3(0, 0.08, 0), pivot + out * 1.05 + Vector3(0, 0.08, 0), 0.027)
		_kit.tube("steel", pivot + out * 1.05 + Vector3(0, 0.08, 0), pivot + out * 1.18 + Vector3(0, 0.08, 0), 0.013)
		var back := pivot - out * 0.44 + Vector3(0, 0.07, 0)
		for dz: float in [-0.07, 0.07]:
			_kit.tube("wood", back + Vector3(0, -0.05, dz), back + Vector3(0, 0.08, dz), 0.016)
		# Ammunition boxes and the belt feeding the gun.
		_kit.box("wood", Vector3(0.86 * side, -0.55, 3.15), Vector3(0.20, 0.38, 0.42))
		_kit.box("wood", Vector3(0.86 * side, -0.55, 4.95), Vector3(0.20, 0.38, 0.42))
		var last := Vector3(0.86 * side, -0.36, 3.30)
		for i in range(1, 15):
			var t := i / 14.0
			var next := last.lerp(last, 0.0)
			next = Vector3(0.86 * side, -0.36, 3.30).lerp(pivot + Vector3(-0.02 * side, 0.09, -0.05), t)
			next.y += sin(t * PI) * -0.10
			_kit.bar("brass", last, next, 0.085, 0.012, Vector3(side, 0.4, 0))
			last = next
	_kit.material("brass", Materials.painted(Color(0.66, 0.52, 0.28), 0.1, 0.8, 0.38))


func _add_details() -> void:
	# Control cables, pipes and wiring along the roof.
	for x: float in [-0.20, -0.16, 0.16, 0.20]:
		_kit.tube("alloy", Vector3(x, 1.10, -2.9), Vector3(x, 1.07, 6.5), 0.004, -1.0, 6)
	_kit.tube("alloy", Vector3(0.62, 0.92, -2.9), Vector3(0.62, 0.90, 6.5), 0.017)
	_kit.tube("rubber", Vector3(-0.62, 0.92, -2.9), Vector3(-0.62, 0.90, 6.5), 0.014)
	_kit.tube("rubber", Vector3(-0.67, 0.88, -2.9), Vector3(-0.67, 0.86, 6.5), 0.010)
	# Oxygen bottles.
	for z: float in [2.45, 5.35, 5.75]:
		_kit.pill("yellow", Vector3(0.95, 0.52, z - 0.02), Vector3(0.88, 0.80, z - 0.02), 0.085)
	_kit.pill("red", Vector3(-0.98, 0.32, 2.35), Vector3(-0.96, 0.62, 2.35), 0.055)
	_kit.material("red", Materials.painted(Color(0.56, 0.13, 0.10), 0.15, 0.05, 0.40))
	_kit.box("canvas", Vector3(-0.82, -0.60, 5.75), Vector3(0.34, 0.28, 0.46))
	_kit.box("olive", Vector3(0.82, -0.62, 1.55), Vector3(0.32, 0.24, 0.50))
	for z: float in [-1.8, 1.2, 5.4]:
		_kit.tube("alloy", Vector3(0, 1.19, z), Vector3(0, 1.13, z), 0.05, 0.065)


func _add_lights() -> void:
	for z: float in [-1.8, 5.4]:
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(0, 1.05, z)
		lamp.light_color = Color(1.0, 0.76, 0.48)
		lamp.light_energy = 0.55
		lamp.omni_range = 3.4
		lamp.omni_attenuation = 1.4
		lamp.light_cull_mask = 1    # the outer skin is on layer 2
		add_child(lamp)
	# Inside the hull there is no open sky overhead, so replace the outdoor
	# ambient light with a dim one.
	var probe := ReflectionProbe.new()
	probe.size = Vector3(2.7, 3.4, 16.4)
	probe.position = Vector3(0, 0.30, -1.2)
	probe.interior = true
	probe.box_projection = true
	probe.blend_distance = 0.1
	probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	probe.ambient_color = Color(0.62, 0.70, 0.78)
	probe.ambient_color_energy = 0.55
	probe.reflection_mask = 1
	probe.max_distance = 30.0
	add_child(probe)


# --- outside ---------------------------------------------------------------

func _add_wings() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [-1.0, 1.0]:
		_wing(st, Vector3(1.05 * side, -0.62, -3.3), 5.3, 0.86, Vector3(15.8 * side, 0.35, -1.55), 2.1, 0.22)
	_commit(st, "wings", Materials.painted(Color(0.35, 0.345, 0.235), 0.10, 0.05, 0.76, true))
	for x: float in [-8.6, -4.35, 4.35, 8.6]:
		var y := lerpf(-0.62, 0.35, (absf(x) - 1.05) / 14.75) - 0.05
		var lead := lerpf(-3.3, -1.55, (absf(x) - 1.05) / 14.75)
		_kit.tube("olive", Vector3(x, y, lead + 1.6), Vector3(x, y, lead - 0.95), 0.50, 0.70, 32)
		_kit.tube("olive", Vector3(x, y, lead - 0.95), Vector3(x, y, lead - 1.50), 0.70, 0.60, 32)
		_kit.tube("steel", Vector3(x, y, lead - 1.40), Vector3(x, y, lead - 1.51), 0.54, 0.50, 32)
		_kit.ball("steel", Vector3(x, y, lead - 1.62), Vector3(0.40, 0.40, 0.55))
		var disc := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(3.5, 3.5)
		disc.mesh = quad
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://shaders/propeller.gdshader")
		disc.material_override = mat
		disc.position = Vector3(x, y, lead - 1.72)
		add_child(disc)


func _add_tail() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [-1.0, 1.0]:
		_wing(st, Vector3(0.25 * side, 0.50, 9.4), 3.3, 0.34, Vector3(6.5 * side, 0.55, 11.0), 1.4, 0.12)
	_commit(st, "tailplane", Materials.painted(Color(0.35, 0.345, 0.235), 0.10, 0.05, 0.76, true))
	# The tall fin with its long sweep forward.
	var fin := SurfaceTool.new()
	fin.begin(Mesh.PRIMITIVE_TRIANGLES)
	var outline := [Vector2(5.6, 1.20), Vector2(8.2, 1.65), Vector2(9.7, 2.9), Vector2(10.7, 4.35),
		Vector2(11.5, 4.70), Vector2(12.5, 4.45), Vector2(13.2, 3.2), Vector2(13.3, 0.6), Vector2(9.0, 0.9)]
	var flat := PackedVector2Array(outline)
	var triangles := Geometry2D.triangulate_polygon(flat)
	for side: float in [-1.0, 1.0]:
		for i in range(0, triangles.size(), 3):
			var trio := [triangles[i], triangles[i + 1], triangles[i + 2]]
			var a := flat[trio[0]]
			var b := flat[trio[1]]
			var c := flat[trio[2]]
			# Godot treats clockwise triangles as facing the viewer.
			if ((b - a).cross(c - a) > 0.0) == (side < 0.0):
				trio.reverse()
			for k: int in trio:
				var p := flat[k]
				fin.set_normal(Vector3(side, 0, 0))
				fin.set_uv(Vector2(p.y, p.x))
				fin.add_vertex(Vector3(0.07 * side, p.y, p.x))
	_commit(fin, "fin", Materials.painted(Color(0.35, 0.345, 0.235), 0.10, 0.05, 0.76, true))
	for i in outline.size() - 2:
		var a: Vector2 = outline[i]
		var b: Vector2 = outline[i + 1]
		_kit.tube("olive", Vector3(0, a.y, a.x), Vector3(0, b.y, b.x), 0.072)


## A tapered wing with a rounded front. root and tip are the front edge.
func _wing(st: SurfaceTool, root: Vector3, root_chord: float, root_thick: float,
		tip: Vector3, tip_chord: float, tip_thick: float) -> void:
	var profile: Array[Vector2] = []
	var count := 14
	for i in count + 1:
		var t := 1.0 - cos(i * PI * 0.5 / count)
		profile.append(Vector2(t, 0.6 * (2.97 * sqrt(t) - 1.26 * t - 3.52 * t * t + 2.84 * t ** 3 - 1.015 * t ** 4)))
	var spans := 12
	for face: float in [1.0, -1.0]:
		for s in spans:
			for i in count:
				var corners := []
				for c: Array in [[s, i], [s + 1, i], [s + 1, i + 1], [s, i + 1]]:
					var w := float(c[0]) / spans
					var chord := lerpf(root_chord, tip_chord, w)
					var thick := lerpf(root_thick, tip_thick, w)
					var p: Vector2 = profile[c[1]]
					var at := root.lerp(tip, w) + Vector3(0, p.y * thick * face, p.x * chord)
					var q0: Vector2 = profile[maxi(c[1] - 1, 0)]
					var q1: Vector2 = profile[mini(c[1] + 1, count)]
					var n := Vector3(0, (q1.x - q0.x) * chord * face, -(q1.y - q0.y) * thick).normalized()
					corners.append([at, n, Vector2(at.z, at.x)])
				var clockwise := (tip.x > root.x) == (face > 0.0)
				var order := [0, 2, 1, 0, 3, 2] if clockwise else [0, 1, 2, 0, 2, 3]
				for k: int in order:
					st.set_normal(corners[k][1])
					st.set_uv(corners[k][2])
					st.add_vertex(corners[k][0])


# --- collision -------------------------------------------------------------

func _add_solids() -> void:
	var body := StaticBody3D.new()
	body.name = "Solids"
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	var back := FLOOR_BACK
	_solid(body, Vector3(0, FLOOR - 0.25, (RAMP_BACK + back) * 0.5), Vector3(2.6, 0.5, back - RAMP_BACK + 0.1))
	_solid(body, Vector3(0, DECK - 0.25, (RAMP_FRONT - 6.3) * 0.5), Vector3(2.6, 0.5, 6.3 + RAMP_FRONT))
	var run := RAMP_BACK - RAMP_FRONT
	var rise := DECK - FLOOR
	var slope := atan2(rise, run)
	var length := sqrt(run * run + rise * rise)
	var turn := Basis(Vector3.RIGHT, slope)
	var top := Vector3(0, (FLOOR + DECK) * 0.5, (RAMP_BACK + RAMP_FRONT) * 0.5)
	_solid(body, top - turn.y * 0.25, Vector3(2.6, 0.5, length), turn)
	for side: float in [-1.0, 1.0]:
		_solid(body, Vector3((WALL + 0.25) * side, 0.6, 0), Vector3(0.5, 4.0, 14.0))
		for z: float in [-3.05, -0.55, 2.05]:
			_solid(body, Vector3(0.92 * side, 0.3, z), Vector3(1.0, 3.0, 0.08))
		_solid(body, Vector3(0.96 * side, 0.3, -1.8), Vector3(1.04, 3.0, 2.4))    # bomb racks
		_solid(body, Vector3(0.44 * side, 0.3, -5.05), Vector3(0.46, 1.4, 0.62))  # seats
		_solid(body, Vector3(0.90 * side, -0.55, 3.15), Vector3(0.28, 0.40, 0.42))
		_solid(body, Vector3(0.90 * side, -0.55, 4.95), Vector3(0.28, 0.40, 0.42))
	_solid(body, Vector3(-0.80, -0.30, 0.55), Vector3(0.44, 1.2, 1.5))            # radio desk
	_solid(body, Vector3(0.82, -0.62, 1.55), Vector3(0.32, 0.26, 0.50))
	_solid(body, Vector3(-0.82, -0.60, 5.75), Vector3(0.34, 0.30, 0.46))
	_solid(body, Vector3(0, 0.6, back + 0.25), Vector3(2.6, 4.0, 0.5))
	_solid(body, Vector3(0, 0.6, COCKPIT_FRONT - 0.25), Vector3(2.6, 4.0, 0.5))
	_solid(body, Vector3(0, 0.1, -5.62), Vector3(0.28, 0.9, 0.36))


func _solid(body: StaticBody3D, center: Vector3, size: Vector3, turn := Basis.IDENTITY) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.transform = Transform3D(turn, center)
	body.add_child(shape)
