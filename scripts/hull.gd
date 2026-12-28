class_name Hull
extends Node3D
## The bomber: the outside model, the interior built to fit it, and the solid
## shapes you walk on.
##
## It never moves. The world turns around it instead (see outside_world.gd), so
## walking about inside is as steady as walking in a parked plane.
## Forward is -Z, right is +X, up is +Y. Units are meters.
##
## The skin's shape and windows come from assets/models/hull_shape.json, which
## tools/prepare_models.py measures from the model. Walls, ribs and bulkheads
## follow it, so the inside always lines up with the outside.

const FLOOR := -0.75
const DECK := 0.05             # raised cockpit floor
const RAMP_BACK := -6.30
const RAMP_FRONT := -7.75
const COCKPIT_FRONT := -9.30
const COCKPIT_WALL := -6.10
const RADIO_WALL := -3.35
const WAIST_WALL := -0.95
const FLOOR_BACK := 4.10
const WALL := 0.93             # half width of the walkable space
const WALL_BACK := 0.80        # the same, where the waist narrows
const SIDES := 72
const SPAWN := Vector3(0.0, FLOOR + 0.05, -1.7)
const PILOT_SEAT := Vector3(-0.44, DECK, -8.60)
const COPILOT_SEAT := Vector3(0.44, DECK, -8.60)
const SEAT_EXIT := Vector3(0.0, DECK + 0.05, -8.17)
const EYE_SEATED := 1.42
const WAIST_GUN := Vector3(0.84, 0.30, 1.78)
const OUTSIDE_LAYER := 2       # not lit by the lamps inside

static var _shape: Dictionary = {}

const INTERIOR_PAINT := Color(0.42, 0.46, 0.32)

var _kit := MeshKit.new()
var _gauges: Dictionary = {}


func _ready() -> void:
	_add_solids()
	if DisplayServer.get_name() == "headless":
		return
	_setup_materials()
	_add_airframe()
	_add_ribs()
	_add_floor()
	for z: float in [COCKPIT_WALL, RADIO_WALL, WAIST_WALL]:
		_add_bulkhead(z)
	_add_bulkhead(FLOOR_BACK + 0.02, false)
	_add_bulkhead(COCKPIT_FRONT - 0.45, false)
	_add_cockpit()
	_add_bomb_bay()
	_add_radio_room()
	_add_waist()
	_add_details()
	_kit.finish(self)
	_add_lights()


# --- shape -----------------------------------------------------------------

static func shape() -> Dictionary:
	if _shape.is_empty():
		_shape = JSON.parse_string(FileAccess.get_file_as_string("res://assets/models/hull_shape.json"))
	return _shape


## Point on the skin. Angle 0 is the top, positive goes to the right wing.
static func skin(z: float, angle: float, inset := 0.0) -> Vector3:
	var rows: Array = shape().rows
	var along := clampf((z - shape().first) / shape().step, 0.0, rows.size() - 1.001)
	var around := fposmod((angle + PI) / TAU * SIDES, SIDES)
	var a: Dictionary = rows[int(along)]
	var b: Dictionary = rows[int(along) + 1]
	var i := int(around) % SIDES
	var k := (i + 1) % SIDES
	var part := around - floorf(around)
	var w := along - floorf(along)
	var far := lerpf(lerpf(a.r[i], a.r[k], part), lerpf(b.r[i], b.r[k], part), w) - inset
	return Vector3(sin(angle) * far, lerpf(a.y, b.y, w) + cos(angle) * far, z)


## True where there is glass, or within one step of it.
static func is_window(z: float, angle: float, wide := 1) -> bool:
	var rows: Array = shape().rows
	var row := roundi((z - shape().first) / shape().step)
	var i := roundi((angle + PI) / TAU * SIDES)
	for dz: int in [-1, 0, 1]:
		for da in range(-wide, wide + 1):
			if (rows[clampi(row + dz, 0, rows.size() - 1)].glass as String)[posmod(i + da, SIDES)] == "1":
				return true
	return false


# --- the model --------------------------------------------------------------

func _add_airframe() -> void:
	var plane := Models.make("b17")
	add_child(plane)
	for part: MeshInstance3D in plane.find_children("*", "MeshInstance3D", true, false):
		part.layers = OUTSIDE_LAYER
		var title := part.mesh.surface_get_material(0).resource_name
		var glass_map := Models.texture(title + "_glass")
		if glass_map == null:
			continue
		var panes := ShaderMaterial.new()
		panes.shader = preload("res://shaders/glass.gdshader")
		panes.set_shader_parameter("glass_map", glass_map)
		_second_look(part, panes, OUTSIDE_LAYER).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if title == "b17_hull":
			var inside := Materials.painted(INTERIOR_PAINT, 0.22, 0.12, 0.58)
			inside.shader = preload("res://shaders/hull_inside.gdshader")
			inside.set_shader_parameter("glass_map", glass_map)
			_second_look(part, inside, 1)
	_close_roof()
	for hub: Array in shape().engines:
		var disc := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(3.6, 3.6)
		disc.mesh = quad
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://shaders/propeller.gdshader")
		disc.material_override = mat
		disc.position = Vector3(hub[0], hub[1], hub[2] + 0.30)
		disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(disc)


## The model has a hole in the roof under the fin. This covers it from below.
func _close_roof() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var z := 1.6
	while z < FLOOR_BACK + 0.1:
		for degrees in range(-25, 25, 5):
			var a0 := deg_to_rad(degrees)
			var a1 := deg_to_rad(degrees + 5.0)
			var p := [skin(z, a0, 0.012), skin(z + 0.1, a0, 0.012), skin(z + 0.1, a1, 0.012), skin(z, a1, 0.012)]
			for k: int in [0, 1, 2, 0, 2, 3]:
				st.set_normal(Vector3(-sin(a0), -cos(a0), 0))
				st.set_uv(Vector2(a0 * 1.25, (p[k] as Vector3).z))
				st.add_vertex(p[k])
		z += 0.1
	var paint := Materials.painted(INTERIOR_PAINT, 0.22, 0.12, 0.58)
	_commit(st, "roof", paint)


## Draws the same mesh again with another surface.
func _second_look(part: MeshInstance3D, mat: Material, layer: int) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = part.mesh
	node.material_override = mat
	node.layers = layer
	part.add_child(node)
	return node


func _place(title: String, at: Vector3, turn := Basis.IDENTITY) -> Node3D:
	var node := Models.make(title)
	node.transform = Transform3D(turn, at)
	add_child(node)
	return node


func _commit(st: SurfaceTool, title: String, mat: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = title
	node.mesh = st.commit()
	node.material_override = mat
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
	_kit.material("yellow", Materials.painted(Color(0.60, 0.49, 0.22), 0.3, 0.05, 0.62))
	_kit.material("wood", Materials.painted(Color(0.40, 0.37, 0.30), 0.0, 0.0, 0.88))
	_kit.material("leather", Materials.painted(Color(0.33, 0.235, 0.165), 0.0, 0.0, 0.62))
	_kit.material("canvas", Materials.painted(Color(0.55, 0.51, 0.39), 0.0, 0.0, 0.95))
	_kit.material("rubber", Materials.painted(Color(0.12, 0.12, 0.12), 0.0, 0.0, 0.85))


func _add_ribs() -> void:
	var z := -9.1
	while z < FLOOR_BACK:
		for i in SIDES:
			var a0 := i * TAU / SIDES - PI
			var a1 := a0 + TAU / SIDES
			# Under the floor. The ball turret's ring upsets the shape there.
			var hidden := z > RAMP_BACK and absf((a0 + a1) * 0.5) > deg_to_rad(142.0)
			if not hidden and not is_window(z, (a0 + a1) * 0.5, 2):
				_kit.bar("frame", skin(z, a0, 0.045), skin(z, a1, 0.045), 0.035, 0.06, Vector3(sin(a0), cos(a0), 0))
		z += 0.70
	# Long stringers, broken where there are windows.
	for degrees: float in [14.0, 30.0, 47.0, 64.0, 82.0, 100.0, 118.0]:
		for side: float in [-1.0, 1.0]:
			var a := deg_to_rad(degrees * side)
			var start := RAMP_BACK
			while start < FLOOR_BACK - 0.05:
				if not is_window(start + 0.17, a) and not is_window(start, a) and not is_window(start + 0.35, a):
					_kit.bar("frame", skin(start, a, 0.028), skin(start + 0.35, a, 0.028), 0.022, 0.025,
						Vector3(sin(a), cos(a), 0))
				start += 0.35


func _add_floor() -> void:
	var z := RAMP_BACK
	while z < FLOOR_BACK - 0.01:
		var long := minf(0.70, FLOOR_BACK - z)
		var half := 0.40
		if z > RADIO_WALL - 0.1:
			# As wide as the skin allows at floor height.
			half = 0.3
			for degrees in range(90, 180, 2):
				var p := skin(z + long, deg_to_rad(degrees))
				if p.y < FLOOR:
					half = p.x
					break
		_kit.box("wood", Vector3(0, FLOOR - 0.02, z + long * 0.5), Vector3(half * 2.0, 0.04, long - 0.02))
		for x: float in [-0.28, 0.28]:
			_kit.box("alloy", Vector3(x, FLOOR + 0.002, z + long * 0.5), Vector3(0.03, 0.006, long - 0.04))
		z += 0.70
	# Steps up to the cockpit. The collision underneath is a smooth ramp.
	for i in 4:
		var t := (i + 1.0) / 4.0
		_kit.box("alloy", Vector3(0, lerpf(FLOOR, DECK, t) - 0.03, lerpf(RAMP_BACK, RAMP_FRONT, (i + 0.5) / 4.0)),
			Vector3(0.80, 0.05, 0.38))
	_kit.box("alloy", Vector3(0, DECK - 0.02, (RAMP_FRONT + COCKPIT_FRONT - 0.4) * 0.5), Vector3(2.3, 0.04, RAMP_FRONT - COCKPIT_FRONT + 0.4))


func _add_bulkhead(z: float, door := true) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var low := FLOOR
	var high := FLOOR + 1.84
	var middle := Vector3(0, (low + high) * 0.5, z)
	var half := Vector2(0.42, (high - low) * 0.5)
	for i in SIDES:
		var a0 := i * TAU / SIDES - PI
		var a1 := a0 + TAU / SIDES
		var o0 := skin(z, a0, 0.005)
		var o1 := skin(z, a1, 0.005)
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
	_commit(st, "bulkhead", Materials.painted(INTERIOR_PAINT, 0.22, 0.12, 0.58, true))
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
	var o := Vector3(0, 0.40, -3.55)
	var tilt := Basis(Vector3.RIGHT, deg_to_rad(-14.0))
	_kit.box("panel", o + Vector3(0, 0.60, -5.93), Vector3(1.96, 0.52, 0.05), tilt)
	_kit.box("leather", o + Vector3(0, 0.885, -5.90), Vector3(1.50, 0.05, 0.24), tilt)
	var layout := [
		["speed", -0.70, 0.70], ["horizon", -0.44, 0.70], ["altitude", -0.18, 0.70],
		["heading", -0.44, 0.50], ["climb", -0.18, 0.50], ["throttle", -0.70, 0.50],
	]
	for item: Array in layout:
		_add_gauge(item[0], o + Vector3(item[1], item[2], -5.90 + (item[2] - 0.60) * -0.25), 0.098, tilt)
	for row in 2:
		for col in 5:
			_add_gauge("", o + Vector3(0.10 + col * 0.175, 0.70 - row * 0.19, -5.90 + (0.10 - row * 0.19) * -0.25),
				0.066, tilt, 0.25 + 0.09 * ((col * 3 + row * 5) % 6))
	# Throttle stand between the seats.
	_kit.box("panel", o + Vector3(0, 0.12, -5.62), Vector3(0.26, 0.54, 0.36))
	for i in 4:
		var x := -0.084 + i * 0.056
		_kit.tube("alloy", o + Vector3(x, 0.38, -5.62), o + Vector3(x, 0.52, -5.68), 0.007)
		_kit.ball("rubber", o + Vector3(x, 0.53, -5.685), Vector3(0.035, 0.035, 0.035))
	_kit.box("panel", o + Vector3(0, -0.24, -5.62), Vector3(0.20, 0.30, 0.28))
	for seat: Vector3 in [PILOT_SEAT, COPILOT_SEAT]:
		_add_seat(seat)
		_kit.tube("steel", seat + Vector3(0, 0.02, -0.66), seat + Vector3(0, 0.86, -0.56), 0.022)
		# Control wheel: a ring cut open at the top.
		var hub := seat + Vector3(0, 0.90, -0.53)
		for i in range(2, 22):
			var a0 := i * TAU / 24.0
			var a1 := a0 + TAU / 24.0
			_kit.tube("rubber", hub + Vector3(sin(a0) * 0.17, cos(a0) * 0.14, 0),
				hub + Vector3(sin(a1) * 0.17, cos(a1) * 0.14, 0), 0.014, -1.0, 8)
		_kit.tube("steel", hub + Vector3(-0.16, 0, 0), hub + Vector3(0.16, 0, 0), 0.012)
	for x: float in [-1.06, 1.06]:
		_kit.box("panel", Vector3(x, 0.42, -8.65), Vector3(0.14, 0.26, 0.8))


## A steel bucket seat on rails, with worn cushions, armor plate and belts.
func _add_seat(seat: Vector3) -> void:
	for x: float in [-0.17, 0.17]:
		_kit.tube("steel", seat + Vector3(x, 0.02, -0.24), seat + Vector3(x, 0.02, 0.30), 0.014)
		_kit.tube("steel", seat + Vector3(x, 0.02, -0.16), seat + Vector3(x, 0.54, -0.10), 0.014)
		_kit.tube("steel", seat + Vector3(x, 0.02, 0.24), seat + Vector3(x, 0.54, 0.16), 0.014)
	_kit.box("olive", seat + Vector3(0, 0.555, 0.0), Vector3(0.46, 0.03, 0.46))
	for x: float in [-0.225, 0.225]:
		_kit.box("olive", seat + Vector3(x, 0.63, 0.03), Vector3(0.016, 0.17, 0.40))
	_kit.pill("leather", seat + Vector3(-0.12, 0.61, -0.02), seat + Vector3(0.12, 0.61, -0.02), 0.055)
	_kit.pill("leather", seat + Vector3(-0.12, 0.61, -0.13), seat + Vector3(0.12, 0.61, -0.13), 0.055)
	_kit.pill("leather", seat + Vector3(-0.12, 0.61, 0.09), seat + Vector3(0.12, 0.61, 0.09), 0.055)
	for i in 5:
		var up := 0.72 + i * 0.105
		_kit.pill("leather", seat + Vector3(-0.14, up, 0.20 + i * 0.012), seat + Vector3(0.14, up, 0.20 + i * 0.012), 0.056)
	var lean := Basis(Vector3.RIGHT, 0.115)
	# Curved steel back with rounded shoulders, and a headrest on two posts.
	var last := 0.0
	for i in 17:
		var t := i / 16.0
		var half := 0.225 * pow(maxf(0.0, 1.0 - pow(t, 5.0)), 0.5)
		var y := 0.62 + t * 0.58
		for x: float in [-1.0, 1.0]:
			if half > 0.02:
				_kit.box("olive", seat + Vector3(x * half * 0.5, y, 0.262 + t * 0.055 - half * 0.10),
					Vector3(half + 0.01, 0.040, 0.012), lean * Basis(Vector3.UP, x * 0.22))
				if i > 0:
					_kit.tube("steel", seat + Vector3(x * last, y - 0.03625, 0.235 + t * 0.055), seat + Vector3(x * half, y, 0.238 + t * 0.055), 0.008, -1.0, 6)
		last = half
	for x: float in [-0.07, 0.07]:
		_kit.tube("steel", seat + Vector3(x, 1.12, 0.300), seat + Vector3(x, 1.31, 0.318), 0.009)
	_kit.pill("leather", seat + Vector3(-0.09, 1.33, 0.305), seat + Vector3(0.09, 1.33, 0.305), 0.048)
	for x: float in [-0.10, 0.10]:
		_kit.box("canvas", seat + Vector3(x, 0.92, 0.300), Vector3(0.042, 0.50, 0.006), lean)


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
	var middle := (COCKPIT_WALL + RADIO_WALL) * 0.5
	for side: float in [-1.0, 1.0]:
		for z: float in [middle - 0.95, middle + 0.95]:
			_kit.box("frame", Vector3(0.49 * side, 0.18, z), Vector3(0.05, 2.1, 0.09))
			for y: float in [-0.60, -0.14, 0.32, 0.78]:
				_kit.box("frame", Vector3(0.62 * side, y + 0.23, z), Vector3(0.26, 0.03, 0.06))
		for row in 4:
			var at := Vector3(side * 0.77, -0.52 + row * 0.44, middle)
			# Turned a little differently each, as if loaded by hand.
			_place("bomb", at, Basis(Vector3.BACK, 1.9 + row * 2.3 + side))
			_kit.box("steel", at + Vector3(-0.24 * side, 0.03, 0.0), Vector3(0.09, 0.05, 0.42))


func _add_radio_room() -> void:
	var o := Vector3(-0.09, 0, -2.9)
	_kit.box("wood", o + Vector3(-0.80, -0.02, 0.45), Vector3(0.48, 0.035, 1.35))
	_kit.tube("alloy", o + Vector3(-0.60, FLOOR, -0.05), o + Vector3(-0.60, -0.03, -0.05), 0.016)
	_kit.tube("alloy", o + Vector3(-0.60, FLOOR, 0.98), o + Vector3(-0.60, -0.03, 0.98), 0.016)
	_place("radio", o + Vector3(-0.88, 0.115, 0.05))
	_place("radio", o + Vector3(-0.88, 0.350, 0.05))
	_place("radio", o + Vector3(-0.88, 0.115, 0.50))
	_kit.box("canvas", o + Vector3(-0.72, 0.004, 0.92), Vector3(0.21, 0.006, 0.29))
	_kit.pill("leather", o + Vector3(-0.60, -0.34, 1.10), o + Vector3(-0.60, -0.34, 1.22), 0.15)
	_kit.tube("steel", o + Vector3(-0.60, FLOOR, 1.16), o + Vector3(-0.60, -0.38, 1.16), 0.03)


func _add_waist() -> void:
	for side: float in [-1.0, 1.0]:
		# A .50 caliber gun on a post at each window.
		var pivot := Vector3(WAIST_GUN.x * side, WAIST_GUN.y, WAIST_GUN.z)
		_kit.tube("steel", Vector3(0.80 * side, FLOOR, pivot.z), pivot + Vector3(0, -0.02, 0), 0.030, 0.022)
		_kit.ball("steel", pivot, Vector3(0.09, 0.09, 0.09))
		var out := Vector3(side, -0.03, 0.12).normalized()
		_place("browning", pivot + Vector3(0, -0.075, 0) + out * 0.10, Basis.looking_at(out, Vector3.UP))
		# Ammunition cases and the belt feeding the gun.
		var case_at := Vector3(0.66 * side, FLOOR + 0.095, 0.85)
		_place("ammo_case", case_at)
		_place("ammo_case", case_at + Vector3(0.01 * side, 0.19, 0.02), Basis(Vector3.UP, 0.12 * side))
		var last := case_at + Vector3(0, 0.28, 0.20)
		var first := last
		for i in range(1, 19):
			var t := i / 18.0
			var next := first.lerp(pivot + Vector3(-0.09 * side, 0.07, -0.06), t)
			next.y += sin(t * PI) * -0.13
			_kit.bar("brass", last, next, 0.085, 0.012, Vector3(side, 0.4, 0))
			last = next
	_kit.material("brass", Materials.painted(Color(0.43, 0.37, 0.25), 0.1, 0.70, 0.45))


## Pipes, cables and gear, all placed against the skin.
func _add_details() -> void:
	var runs := [[-9.0, "alloy", 0.004], [-7.0, "alloy", 0.004], [7.0, "alloy", 0.004], [9.0, "alloy", 0.004],
		[38.0, "alloy", 0.017], [-38.0, "rubber", 0.014], [-41.0, "rubber", 0.010]]
	for run: Array in runs:
		var a := deg_to_rad(run[0])
		var z := COCKPIT_WALL
		while z < FLOOR_BACK - 0.01:
			var next := minf(z + 0.5, FLOOR_BACK)
			_kit.tube(run[1], skin(z, a, 0.10), skin(next, a, 0.10), run[2], -1.0, 8)
			z = next
	for z: float in [-0.55, 2.75, 3.15]:
		var low := skin(z, deg_to_rad(80.0), 0.13)
		_kit.pill("yellow", low, low + Vector3(-0.03, 0.30, 0), 0.075)
		for up: float in [0.05, 0.25]:
			_kit.tube("steel", low + Vector3(-0.005, up, 0), low + Vector3(-0.007, up + 0.02, 0), 0.078, -1.0, 24)
	_place("extinguisher", skin(-0.60, deg_to_rad(-88.0), 0.13), Basis(Vector3.UP, PI * 0.5))
	_kit.pill("canvas", Vector3(-0.55, FLOOR + 0.16, 3.30), Vector3(-0.55, FLOOR + 0.16, 3.60), 0.15)
	_place("ammo_case", Vector3(0.78, FLOOR + 0.095, -1.35))
	for z: float in _lamps():
		var roof := skin(z, 0.0, 0.0)
		_kit.tube("alloy", roof, roof - Vector3(0, 0.10, 0), 0.05, 0.065)


func _lamps() -> Array[float]:
	return [-4.72, -1.25, 3.10]


func _add_lights() -> void:
	for z in _lamps():
		var lamp := OmniLight3D.new()
		lamp.position = skin(z, 0.0, 0.22)
		lamp.light_color = Color(1.0, 0.86, 0.68)
		lamp.light_energy = 0.30
		lamp.omni_range = 3.4
		lamp.omni_attenuation = 1.4
		lamp.light_cull_mask = 1    # the outer skin is on layer 2
		add_child(lamp)
	# Inside the hull there is no open sky overhead, so replace the outdoor
	# ambient light with a dim one.
	var probe := ReflectionProbe.new()
	probe.size = Vector3(2.8, 3.7, 14.2)
	probe.position = Vector3(0, 0.30, -2.8)
	probe.interior = true
	probe.box_projection = true
	probe.blend_distance = 0.1
	probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	probe.ambient_color = Color(0.62, 0.70, 0.78)
	probe.ambient_color_energy = 0.55
	probe.reflection_mask = 1
	probe.max_distance = 30.0
	add_child(probe)


# --- collision -------------------------------------------------------------

func _add_solids() -> void:
	var body := StaticBody3D.new()
	body.name = "Solids"
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	_solid(body, Vector3(0, FLOOR - 0.25, (RAMP_BACK + FLOOR_BACK) * 0.5), Vector3(2.6, 0.5, FLOOR_BACK - RAMP_BACK + 0.1))
	_solid(body, Vector3(0, DECK - 0.25, (RAMP_FRONT + COCKPIT_FRONT) * 0.5 - 0.25), Vector3(2.6, 0.5, RAMP_FRONT - COCKPIT_FRONT + 0.5))
	var run := RAMP_BACK - RAMP_FRONT
	var rise := DECK - FLOOR
	var slope := atan2(rise, run)
	var length := sqrt(run * run + rise * rise)
	var turn := Basis(Vector3.RIGHT, slope)
	var top := Vector3(0, (FLOOR + DECK) * 0.5, (RAMP_BACK + RAMP_FRONT) * 0.5)
	_solid(body, top - turn.y * 0.25, Vector3(2.6, 0.5, length), turn)
	var bay := (COCKPIT_WALL + RADIO_WALL) * 0.5
	for side: float in [-1.0, 1.0]:
		_solid(body, Vector3((WALL + 0.25) * side, 0.8, -3.0), Vector3(0.5, 4.0, 13.4))
		_solid(body, Vector3((WALL_BACK + 0.25) * side, 0.8, 3.0), Vector3(0.5, 4.0, 2.6))
		for z: float in [COCKPIT_WALL, RADIO_WALL, WAIST_WALL]:
			_solid(body, Vector3(0.92 * side, 0.5, z), Vector3(1.0, 3.0, 0.08))
		_solid(body, Vector3(0.96 * side, 0.5, bay), Vector3(1.04, 3.0, 2.4))         # bomb racks
		_solid(body, Vector3(0.44 * side, 0.6, PILOT_SEAT.z), Vector3(0.46, 1.6, 0.62))
		_solid(body, Vector3(0.66 * side, FLOOR + 0.19, 0.85), Vector3(0.27, 0.38, 0.50))
	_solid(body, Vector3(-0.89, -0.10, -2.40), Vector3(0.48, 1.6, 1.4))               # radio desk
	_solid(body, Vector3(0.78, FLOOR + 0.10, -1.35), Vector3(0.27, 0.20, 0.48))
	_solid(body, Vector3(-0.55, FLOOR + 0.16, 3.45), Vector3(0.30, 0.32, 0.60))
	_solid(body, Vector3(0, 0.8, FLOOR_BACK + 0.25), Vector3(2.6, 4.0, 0.5))
	_solid(body, Vector3(0, 0.8, COCKPIT_FRONT - 0.25), Vector3(2.6, 4.0, 0.5))
	_solid(body, Vector3(0, 0.5, -9.17), Vector3(0.28, 0.9, 0.36))


func _solid(body: StaticBody3D, center: Vector3, size: Vector3, turn := Basis.IDENTITY) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.transform = Transform3D(turn, center)
	body.add_child(shape)
