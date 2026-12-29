class_name HullB29
extends Hull
## The B-29. Two pressurized cabins, joined by a crawl tunnel over the bomb
## bays. Nobody touches a gun: gunners look through domes, and the turrets
## outside turn to follow them.
##
## The nose is a downloaded cockpit, fitted by tools/prepare_b29.py. Everything
## behind the pilots is built here.

const FLOOR := -0.70           # front cabin
const AFT := -1.00             # gunners' cabin, a little lower
const NOSE := -13.72           # as far forward as you can walk
const COCKPIT_BACK := -12.45   # the downloaded cockpit ends here
const FRONT_WALL := -9.00
const AFT_WALL := 0.40
const BACK_WALL := 4.55
const TUNNEL := 0.77           # height of the middle of the tunnel
const TUNNEL_WIDE := 0.43
const TUNNEL_FLOOR := 0.385
const DOME := 1.47             # the top gunner's place along the plane
const BLISTER := Vector3(1.40, 0.11, 1.75)
const SIGHT_SIZE := 0.85
const TURN_SPEED := 1.6        # radians per second

## The round holes in the two instrument panels: across, up, what it shows.
const DIALS := [
	[-1.043, 0.095, ""], [-0.928, 0.097, "climb"], [-0.817, 0.090, "speed"], [-0.704, 0.092, "altitude"], [-0.592, 0.088, ""], [-0.482, 0.084, "throttle"],
	[-0.899, -0.032, "heading"], [-0.667, -0.011, "horizon"], [-0.526, -0.014, ""], [-0.419, -0.017, "throttle"], [-0.545, -0.111, ""],
	[0.480, 0.084, "throttle"], [0.591, 0.089, "speed"], [0.702, 0.092, "horizon"], [0.815, 0.090, "altitude"], [0.927, 0.098, "heading"], [0.418, -0.017, ""],
]

var _turrets: Dictionary = {}  # name -> {base, guns, rest}
var _sights: Dictionary = {}   # station -> {node, arm, foot}
var _aim: Dictionary = {}      # turret -> Vector2
var _paints: Dictionary = {}   # for the equipment models
var _chair: Node3D             # the top gunner's seat, which turns with them


func _init() -> void:
	title = "b29"
	shape_file = "b29_shape"
	spawn = Vector3(0.0, FLOOR + 0.03, -9.75)
	lowest = AFT
	menu_distance = 37.0
	var aisle := Vector3(0.0, FLOOR + 0.03, -12.35)
	stations = {
		"pilot": {"label": "pilot", "seat": Vector3(-0.70, -1.02, -12.60), "exit": aisle},
		"bombardier": {"label": "bombardier", "seat": Vector3(0.0, -1.13, -13.62), "exit": Vector3(0.0, FLOOR + 0.03, -13.05),
			"turns": 1.5, "turrets": ["lower_front"]},
		"engineer": {"label": "flight engineer", "seat": Vector3(0.80, FLOOR - 0.05, -11.72), "exit": Vector3(0.10, FLOOR + 0.03, -11.60),
			"face": PI, "turns": 1.9},
		"top": {"label": "top gunner", "seat": Vector3(0.0, -0.13, DOME), "exit": Vector3(0.46, AFT + 0.03, DOME - 0.35),
			"face": PI, "turns": INF, "up": 1.35, "down": -0.45, "swivel": true, "turrets": ["upper_front", "upper_back"]},
		"left": {"label": "left gunner", "seat": Vector3(-0.98, -1.12, BLISTER.z), "exit": Vector3(-0.42, AFT + 0.03, BLISTER.z + 0.30),
			"face": PI * 0.5, "turns": 1.35, "up": 0.95, "down": -1.05, "turrets": ["lower_back"]},
		"right": {"label": "right gunner", "seat": Vector3(0.98, -1.12, BLISTER.z), "exit": Vector3(0.42, AFT + 0.03, BLISTER.z + 0.30),
			"face": -PI * 0.5, "turns": 1.35, "up": 0.95, "down": -1.05, "turrets": ["lower_back"]},
	}
	var front := Vector3(0.0, FLOOR, FRONT_WALL - 0.45)
	var back := Vector3(0.0, AFT, AFT_WALL + 0.42)
	passages = [
		{"near": front, "to": Vector3(0.0, TUNNEL_FLOOR + 0.02, FRONT_WALL + 0.30), "face": PI, "label": "Climb into the tunnel to the gunners"},
		{"near": back, "to": Vector3(0.0, TUNNEL_FLOOR + 0.02, AFT_WALL - 0.30), "face": 0.0, "label": "Climb into the tunnel to the cockpit"},
	]
	path = [
		{"at": Vector3(0.0, FLOOR, -12.3)}, {"at": front, "use": true}, {"at": Vector3(0.0, TUNNEL, AFT_WALL + 0.9)},
		{"at": Vector3(0.45, AFT, 1.15)}, {"at": Vector3(0.42, AFT, 2.2)}, {"at": Vector3(0.0, AFT, 4.0)},
		{"at": Vector3(0.42, AFT, 2.2)}, {"at": Vector3(0.45, AFT, 1.15)}, {"at": back, "use": true}, {"at": Vector3(0.0, TUNNEL, FRONT_WALL - 0.9)},
	]


func _ready() -> void:
	_add_solids()
	if DisplayServer.get_name() == "headless":
		return
	_setup_materials()
	(_kit.look("frame") as ShaderMaterial).set_shader_parameter("metal_outside", true)
	_kit.material("cushion", Materials.painted(Color(0.36, 0.38, 0.27), 0.0, 0.0, 0.92))
	_kit.material("leather", Materials.painted(Color(0.21, 0.165, 0.125), 0.0, 0.0, 0.66))
	_kit.material("quilt", Materials.painted(Color(0.40, 0.43, 0.31), 0.0, 0.0, 0.95))
	_add_airframe()
	_add_cockpit()
	_add_ribs()
	_add_floors()
	_add_wall(FRONT_WALL, FLOOR, 1.0)
	_add_wall(AFT_WALL, AFT, -1.0)
	_add_bulkhead(BACK_WALL, AFT, false)
	_add_round_door(Vector3(0, AFT + 0.80, BACK_WALL - 0.03), 1.0)
	_add_tunnel()
	_add_bomb_bays()
	_add_crew_places()
	_add_gunners()
	_add_details()
	_kit.finish(self)
	_add_lights()


func is_crawl(at: Vector3) -> bool:
	return at.y > TUNNEL_FLOOR - 0.15 and at.z > FRONT_WALL - 0.10 and at.z < AFT_WALL + 0.10


func crawl_end(at: Vector3) -> Vector3:
	if at.y < TUNNEL_FLOOR - 0.15:
		return Vector3.INF
	if at.z < FRONT_WALL + 0.12:
		return passages[0].near + Vector3(0, 0.03, 0)
	if at.z > AFT_WALL - 0.12:
		return passages[1].near + Vector3(0, 0.03, 0)
	return Vector3.INF


func is_outside(at: Vector3) -> bool:
	return absf(at.x) > 1.15 or at.z < -13.9 or at.z > BACK_WALL or at.y > 0.6


# --- the model --------------------------------------------------------------

func _add_airframe() -> void:
	var plane := Models.make("b29")
	add_child(plane)
	for part: MeshInstance3D in plane.find_children("*", "MeshInstance3D", true, false):
		part.layers = OUTSIDE_LAYER
		var look := part.mesh.surface_get_material(0).resource_name
		if look == "b29_dome":
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if look.begins_with("b29_skin_"):
			var inside := Materials.painted(INTERIOR_PAINT, 0.22, 0.12, 0.58)
			inside.shader = preload("res://shaders/hull_inside.gdshader")
			inside.set_shader_parameter("glass_map", Models.texture("b29_cut"))
			inside.set_shader_parameter("cut_by_place", true)
			_second_look(part, inside, 1)
		if look.begins_with("turret_"):
			_hang_turret(part, look.trim_prefix("turret_"))
	for hub: Array in shape().engines:
		_add_propeller(Vector3(hub[0], hub[1], hub[2] + 0.05), 5.1)


## Moves a turret's parts onto a pivot so it can turn.
func _hang_turret(part: MeshInstance3D, look: String) -> void:
	var key := look.get_slice("_", 0) + "_" + look.get_slice("_", 1)
	var middle: Vector3 = {"upper_front": Vector3(0, 1.46, -10.65), "lower_front": Vector3(0, -1.87, -10.50),
		"upper_back": Vector3(0, 1.44, 3.17), "lower_back": Vector3(0, -0.74, 8.90)}[key]
	if not _turrets.has(key):
		var base := Node3D.new()
		var guns := Node3D.new()
		add_child(base)
		base.add_child(guns)
		base.position = middle
		_turrets[key] = {"base": base, "guns": guns, "rest": PI if key.ends_with("back") else 0.0}
		_aim[key] = Vector2(_turrets[key].rest, 0.0)
	var pivot: Node3D = _turrets[key].guns if look.ends_with("guns") else _turrets[key].base
	part.reparent(pivot, false)
	part.transform = Transform3D(Basis.IDENTITY, -middle)


func update_stations(looks: Dictionary, my_station: String, delta: float) -> void:
	if _turrets.is_empty():
		return
	var wanted: Dictionary = {}
	for station: String in looks:
		for turret: String in stations[station].get("turrets", []):
			if not wanted.has(turret):
				wanted[turret] = looks[station]
	for key: String in _turrets:
		var turret: Dictionary = _turrets[key]
		var goal: Vector2 = wanted.get(key, Vector2(turret.rest, 0.0))
		goal.y = clampf(goal.y, 0.0, 1.45) if key.begins_with("upper") else clampf(goal.y, -1.45, 0.0)
		var aim: Vector2 = _aim[key]
		aim.x = rotate_toward(aim.x, goal.x, TURN_SPEED * delta)
		aim.y = move_toward(aim.y, goal.y, TURN_SPEED * delta)
		_aim[key] = aim
		turret.base.rotation.y = aim.x - turret.rest
		# The rear turrets are modeled facing back, so tilting works the other way.
		turret.guns.rotation.x = aim.y if turret.rest == 0.0 else -aim.y
	var facing: float = looks.top.x if looks.has("top") else 0.0
	_chair.rotation.y = rotate_toward(_chair.rotation.y, facing + PI, 4.0 * delta)
	for station: String in _sights:
		var sight: Dictionary = _sights[station]
		var look: Vector2 = looks.get(station, Vector2(stations[station].face, 0.0))
		var turn := Basis.from_euler(Vector3(look.y, look.x, 0))
		var eye: Vector3 = stations[station].seat + Vector3(0, EYE_SEATED, 0)
		sight.node.transform = Transform3D(turn, eye + turn * Vector3(0, -0.012, -sight.reach))
		sight.glass.visible = station == my_station
		_stretch(sight.arm, sight.foot, eye + turn * Vector3(0, -0.20 * sight.size, -sight.reach))


## Stretches a rod between two points.
func _stretch(rod: MeshInstance3D, from: Vector3, to: Vector3) -> void:
	var along := MeshKit.aim((to - from).normalized())
	rod.transform = Transform3D(along * Basis.from_scale(Vector3(1, from.distance_to(to), 1)), (from + to) * 0.5)


# --- front cabin ------------------------------------------------------------

func _add_cockpit() -> void:
	var looks := {
		"frame": Materials.painted(Color(0.37, 0.41, 0.27), 0.22, 0.12, 0.60), "floor": Materials.painted(Color(0.27, 0.30, 0.22), 0.18, 0.15, 0.68),
		"panel": Materials.painted(Color(0.125, 0.128, 0.125), 0.03, 0.05, 0.62), "steel": Materials.painted(Color(0.26, 0.26, 0.27), 0.12, 0.35, 0.45),
		"alloy": Materials.painted(Color(0.55, 0.56, 0.55), 0.2, 0.75, 0.42), "olive": Materials.painted(Color(0.33, 0.325, 0.215), 0.1, 0.05, 0.78),
		"leather": Materials.painted(Color(0.30, 0.21, 0.145), 0.0, 0.0, 0.62), "rubber": Materials.painted(Color(0.085, 0.085, 0.085), 0.0, 0.0, 0.55),
		"red": Materials.painted(Color(0.42, 0.07, 0.05), 0.0, 0.0, 0.5), "yellow": Materials.painted(Color(0.62, 0.48, 0.12), 0.0, 0.0, 0.5),
	}
	looks.frame.set_shader_parameter("metal_outside", true)
	var cockpit := Models.make("b29_cockpit")
	add_child(cockpit)
	for part: MeshInstance3D in cockpit.find_children("*", "MeshInstance3D", true, false):
		var look := part.mesh.surface_get_material(0).resource_name.trim_prefix("cockpit_")
		if looks.has(look):
			part.set_surface_override_material(0, looks[look])
		else:
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for dial: Array in DIALS:
		_add_gauge(dial[2], Vector3(dial[0], dial[1], -13.623), 0.0455, Basis.IDENTITY, 0.2 + fposmod(dial[0] * 7.0 + dial[1] * 3.0, 0.6))
	for x: float in [0.728, 0.811, 0.894]:
		for side: float in [-1.0, 1.0]:
			_add_gauge("", Vector3(x * side, 0.196, -13.628), 0.034, Basis.IDENTITY, 0.3 + fposmod(x * 9.0 * side, 0.5))


func _add_ribs() -> void:
	for cabin: Array in [[COCKPIT_BACK + 0.25, FRONT_WALL], [FRONT_WALL + 0.35, AFT_WALL], [AFT_WALL + 0.35, BACK_WALL]]:
		var z: float = cabin[0]
		while z < cabin[1]:
			for i in SIDES:
				var a0 := i * TAU / SIDES - PI
				var a1 := a0 + TAU / SIDES
				if absf((a0 + a1) * 0.5) < deg_to_rad(150.0) and not is_window(z, (a0 + a1) * 0.5, 2):
					_kit.bar("frame", skin(z, a0, 0.045), skin(z, a1, 0.045), 0.035, 0.06, Vector3(sin(a0), cos(a0), 0))
			z += 0.70
		for degrees: float in [14.0, 30.0, 47.0, 64.0, 82.0, 100.0]:
			for side: float in [-1.0, 1.0]:
				var a := deg_to_rad(degrees * side)
				var start: float = cabin[0] - 0.2
				while start < cabin[1] - 0.05:
					if not is_window(start + 0.17, a) and not is_window(start, a) and not is_window(start + 0.35, a):
						_kit.bar("frame", skin(start, a, 0.028), skin(minf(start + 0.35, cabin[1]), a, 0.028), 0.022, 0.025, Vector3(sin(a), cos(a), 0))
					start += 0.35


## Half the width of the plane at some height.
func _half_width(z: float, y: float) -> float:
	for degrees in range(90, 176):
		var p := skin(z, deg_to_rad(degrees), 0.01)
		if p.y < y:
			return p.x
	return 0.2


func _add_floors() -> void:
	for cabin: Array in [[COCKPIT_BACK, FRONT_WALL, FLOOR], [AFT_WALL, BACK_WALL, AFT]]:
		var z: float = cabin[0]
		while z < cabin[1] - 0.01:
			var long := minf(0.70, cabin[1] - z)
			var half := minf(_half_width(z, cabin[2]), _half_width(z + long, cabin[2]))
			_kit.box("wood", Vector3(0, cabin[2] - 0.02, z + long * 0.5), Vector3(half * 2.0, 0.04, long - 0.012))
			for x: float in [-0.36, 0.36]:
				_kit.box("alloy", Vector3(x, cabin[2] + 0.002, z + long * 0.5), Vector3(0.03, 0.006, long - 0.04))
			z += 0.70


# --- the walls between cabins, and the tunnel --------------------------------

## A pressure wall: a round door low down, the tunnel mouth above it, and a
## ladder. faces is 1.0 if the cabin is on the nose side.
func _add_wall(z: float, floor_at: float, faces: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Fill between the tunnel's rim and the skin, seen from both sides.
	var hole := Vector3(0, TUNNEL, z)
	for i in SIDES:
		var a0 := i * TAU / SIDES - PI
		var a1 := a0 + TAU / SIDES
		var i0 := hole + Vector3(sin(a0), cos(a0), 0) * TUNNEL_WIDE
		var i1 := hole + Vector3(sin(a1), cos(a1), 0) * TUNNEL_WIDE
		var o0 := _to_skin(hole, a0, z)
		var o1 := _to_skin(hole, a1, z)
		for face: float in [1.0, -1.0]:
			var points := [o0, o1, i1, o0, i1, i0] if face < 0.0 else [o0, i1, o1, o0, i0, i1]
			for p: Vector3 in points:
				st.set_normal(Vector3(0, 0, face))
				st.set_uv(Vector2(p.x, p.y))
				st.add_vertex(p + Vector3(0, 0, 0.012 * face))
	_commit(st, "wall", Materials.painted(INTERIOR_PAINT, 0.22, 0.12, 0.58, true))
	_ring("frame", hole + Vector3(0, 0, -0.03 * faces), TUNNEL_WIDE + 0.015, 0.028)
	_ring("alloy", hole + Vector3(0, 0, -0.05 * faces), TUNNEL_WIDE + 0.055, 0.010)
	_add_round_door(Vector3(0, floor_at + 0.55, z - 0.03 * faces), faces)
	# Stiffeners, clear of the door.
	for x: float in [-0.78, -0.56, 0.56, 0.78]:
		_kit.box("frame", Vector3(x, floor_at + 0.75, z - 0.03 * faces), Vector3(0.035, 1.45, 0.045))
	for i in 2:
		_kit.tube("alloy", Vector3(-0.44 + i * 0.88, floor_at + 0.02, z - 0.07 * faces), Vector3(-0.44 + i * 0.88, TUNNEL - 0.12, z - 0.07 * faces), 0.013)
	for y: float in [floor_at + 1.08]:
		_kit.tube("alloy", Vector3(-0.44, y, z - 0.10 * faces), Vector3(0.44, y, z - 0.10 * faces), 0.015)


## From a point inside the hull, straight out to the skin.
func _to_skin(from: Vector3, angle: float, z: float) -> Vector3:
	var out := Vector3(sin(angle), cos(angle), 0)
	var near := 0.0
	var far := 3.2
	for step in 18:
		var mid := (near + far) * 0.5
		var p := from + out * mid
		var center: float = shape().rows[0].y
		var edge := skin(z, atan2(p.x, p.y - center), 0.004)
		if Vector2(p.x, p.y - center).length() < Vector2(edge.x, edge.y - center).length():
			near = mid
		else:
			far = mid
	return Vector3(from.x + out.x * near, from.y + out.y * near, z)


func _ring(key: String, at: Vector3, radius: float, thick: float, turn := Basis(Vector3.RIGHT, PI * 0.5)) -> void:
	var m := TorusMesh.new()
	m.inner_radius = radius - thick
	m.outer_radius = radius + thick
	m.rings = 48
	m.ring_segments = 12
	_kit.add(key, m, Transform3D(turn, at))


## A round pressure door with a small window.
func _add_round_door(at: Vector3, faces: float) -> void:
	_ring("frame", at, 0.46, 0.035)
	var back := at - Vector3(0, 0, 0.012 * faces)
	_kit.tube("olive", back, back - Vector3(0, 0, 0.022 * faces), 0.43, -1.0, 48)
	var face := back - Vector3(0, 0, 0.024 * faces)
	for i in 6:
		var a := i * TAU / 6.0 + 0.26
		var out := Vector3(sin(a), cos(a), 0)
		_kit.bar("frame", face + out * 0.17, face + out * 0.42, 0.035, 0.018, Vector3(0, 0, -faces))
		_kit.box("steel", at + out * 0.44 - Vector3(0, 0, 0.045 * faces), Vector3(0.05, 0.05, 0.03), Basis(Vector3.BACK, -a))
	_ring("steel", face, 0.13, 0.018)
	_kit.tube("rubber", face, face - Vector3(0, 0, 0.004 * faces), 0.115, -1.0, 32)
	_kit.tube("steel", face + Vector3(0.24, -0.06, 0), face + Vector3(0.24, 0.06, -0.03 * faces), 0.011)


func _add_tunnel() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides := 40
	var steps := int((AFT_WALL - FRONT_WALL) / 0.05)
	var at := func(i: int, z: float) -> Vector3:
		var a := i * TAU / sides
		# Quilted padding, sewn down every 30 cm.
		var puff := 0.0 if cos(a) < -0.55 else 0.030 * sqrt(absf(sin(z / 0.30 * PI)) * absf(sin(a * 5.0)))
		return Vector3(sin(a) * (TUNNEL_WIDE - puff), TUNNEL + cos(a) * (TUNNEL_WIDE - puff), z)
	for s in steps:
		var z0 := FRONT_WALL + (AFT_WALL - FRONT_WALL) * s / steps
		var z1 := FRONT_WALL + (AFT_WALL - FRONT_WALL) * (s + 1.0) / steps
		for i in sides:
			var a := (i + 0.5) * TAU / sides
			# Leave a hole under the navigator's dome.
			if Vector2(sin(a) * TUNNEL_WIDE, (z0 + z1) * 0.5 + 8.70).length() < 0.21 and cos(a) > 0.0:
				continue
			var p := [at.call(i, z0), at.call(i, z1), at.call(i + 1, z1), at.call(i + 1, z0)]
			for k: int in [0, 1, 2, 0, 2, 3]:
				st.set_uv(Vector2(0, 0))
				st.add_vertex(p[k])
	st.index()
	st.generate_normals()
	var quilt := Materials.painted(Color(0.50, 0.52, 0.40), 0.0, 0.0, 0.95)
	_commit(st, "tunnel", quilt)
	var shell := SurfaceTool.new()
	shell.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in sides:       # the outside of the tube, seen from the bomb bay
		var p: Array[Vector3] = []
		for corner: Array in [[i, FRONT_WALL], [i + 1, FRONT_WALL], [i + 1, AFT_WALL], [i, AFT_WALL]]:
			var a: float = corner[0] * TAU / sides
			p.append(Vector3(sin(a) * 0.45, TUNNEL + cos(a) * 0.45, corner[1]))
		for k: int in [0, 1, 2, 0, 2, 3]:
			shell.set_normal((p[k] - Vector3(0, TUNNEL, p[k].z)).normalized())
			shell.set_uv(Vector2.ZERO)
			shell.add_vertex(p[k])
	_commit(shell, "tube", Materials.painted(Color(0.55, 0.56, 0.55), 0.2, 0.7, 0.45))
	_kit.box("wood", Vector3(0, TUNNEL_FLOOR - 0.012, (FRONT_WALL + AFT_WALL) * 0.5), Vector3(0.30, 0.012, AFT_WALL - FRONT_WALL))
	for x: float in [-0.25, 0.25]:
		_kit.tube("rubber", Vector3(x, TUNNEL + 0.31, FRONT_WALL), Vector3(x, TUNNEL + 0.31, AFT_WALL), 0.010, -1.0, 8)


func _add_bomb_bays() -> void:
	for middle: float in [-7.55, -1.35]:
		for side: float in [-1.0, 1.0]:
			for z: float in [middle - 1.05, middle + 1.05]:
				_kit.box("frame", Vector3(0.42 * side, -0.55, z), Vector3(0.06, 1.75, 0.09))
			for row in 4:
				var at := Vector3(side * 0.74, -1.12 + row * 0.44, middle)
				_place("bomb", at, Basis(Vector3.BACK, 1.9 + row * 2.3 + side))
				_kit.box("steel", at + Vector3(-0.24 * side, 0.03, 0.0), Vector3(0.09, 0.05, 0.42))
	_kit.box("alloy", Vector3(0, -1.02, (FRONT_WALL + AFT_WALL) * 0.5), Vector3(0.26, 0.04, AFT_WALL - FRONT_WALL - 0.1))


# --- crew places behind the pilots ------------------------------------------

## A seat facing any way. yaw 0 faces the nose.
func _seat_at(seat: Vector3, yaw: float) -> void:
	var node := Node3D.new()
	node.transform = Transform3D(Basis(Vector3.UP, yaw), seat)
	add_child(node)
	var kit := MeshKit.new()
	for key: String in ["steel", "olive", "leather", "canvas"]:
		kit.material(key, _kit.look(key))
	_add_seat(kit, Vector3.ZERO)
	kit.finish(node)


func _add_crew_places() -> void:
	# Flight engineer: behind the copilot, facing back at a wall of dials.
	_seat_at(Vector3(0.80, FLOOR, -11.72), PI)
	var panel := Vector3(0.80, FLOOR, -10.95)
	var small := 0.83
	var back := Basis(Vector3.UP, PI)
	_prop("engineer_panel", panel, back, small)
	# Its painted dials sit in even rows, so working ones go right on top.
	for row in 5:
		for col in 6:
			var key := "throttle" if row == 1 and col < 4 else ("altitude" if row == 0 and col == 0 else ("speed" if row == 0 and col == 1 else ""))
			var spot := Vector3(-0.365 + col * 0.146, 1.37 - row * 0.119, 0.153) * small
			_add_gauge(key, panel + back * spot, (0.047 if row < 2 else 0.041) * small, back, 0.22 + 0.09 * ((col * 3 + row * 5) % 7))

	# Navigator: behind the pilot, at a map table.
	_seat_at(Vector3(-0.78, FLOOR, -10.75), 0.0)
	_kit.box("wood", Vector3(-0.88, 0.03, -11.45), Vector3(0.80, 0.03, 0.72))
	for x: float in [-0.54, -1.18]:
		_kit.tube("alloy", Vector3(x, FLOOR, -11.14), Vector3(x, 0.02, -11.14), 0.016)
	_kit.box("canvas", Vector3(-0.84, 0.050, -11.42), Vector3(0.52, 0.004, 0.44), Basis(Vector3.UP, 0.10))
	_kit.box("alloy", Vector3(-0.74, 0.056, -11.36), Vector3(0.30, 0.006, 0.03), Basis(Vector3.UP, 0.6))
	_kit.box("panel", Vector3(-0.92, 0.30, -11.76), Vector3(0.62, 0.36, 0.10))
	for i in 3:
		_add_gauge(["heading", "altitude", "speed"][i], Vector3(-1.10 + i * 0.18, 0.32, -11.707), 0.066, Basis.IDENTITY)

	# Radio operator: on the right, by the pressure wall.
	_seat_at(Vector3(0.92, FLOOR, -10.05), PI)
	_prop("radio_station", Vector3(0.82, FLOOR, -9.24), back, 0.80)

	# Radar operator, in the gunners' cabin.
	_seat_at(Vector3(-0.62, AFT, 3.62), 0.0)
	_prop("radar_station", Vector3(-0.77, AFT, 2.84), Basis.IDENTITY, 0.85)
	# Bunks opposite.
	for y: float in [-0.52, 0.18]:
		_kit.box("canvas", Vector3(0.70, y, 3.55), Vector3(0.52, 0.05, 1.75))
		for x: float in [0.45, 0.95]:
			_kit.tube("alloy", Vector3(x, y, 2.66), Vector3(x, y, 4.44), 0.016)
		_kit.pill("cushion", Vector3(0.55, y + 0.07, 4.22), Vector3(0.85, y + 0.07, 4.22), 0.065)
	_kit.tube("alloy", Vector3(0.45, AFT, 2.70), Vector3(0.45, 0.19, 2.70), 0.016)
	_kit.tube("alloy", Vector3(0.45, AFT, 4.40), Vector3(0.45, 0.19, 4.40), 0.016)


## Equipment made for this plane. The files only hold shapes, so each piece is
## painted here to match the rest of the cabin.
func _prop(title: String, at: Vector3, turn := Basis.IDENTITY, size := 1.0) -> Node3D:
	if _paints.is_empty():
		_paints = {
			"green": _kit.look("olive"), "edge": Materials.painted(Color(0.36, 0.37, 0.27), 0.3, 0.1, 0.66),
			"steel": _kit.look("alloy"), "rim": _kit.look("steel"), "ink": _kit.look("panel"), "black": _kit.look("rubber"),
			"wood": _kit.look("wood"), "brown": _kit.look("leather"), "belt": _kit.look("canvas"), "cloth": _kit.look("cushion"),
			"yellow": _kit.look("yellow"), "red": Materials.painted(Color(0.42, 0.07, 0.05), 0.0, 0.0, 0.5),
			"brass": Materials.painted(Color(0.50, 0.38, 0.17), 0.1, 0.7, 0.45), "ivory": Materials.painted(Color(0.72, 0.71, 0.62), 0.0, 0.0, 0.7),
			"scope": _glow(Color(0.10, 0.42, 0.16), 0.30), "trace": _glow(Color(0.35, 0.95, 0.40), 0.9),
		}
	var node: Node3D = (load("res://assets/models/prop_%s.glb" % title) as PackedScene).instantiate()
	for part: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		part.material_override = _paints[part.mesh.surface_get_material(0).resource_name.trim_prefix("prop_")]
	node.transform = Transform3D(turn.scaled(Vector3.ONE * size), at)
	add_child(node)
	return node


func _glow(color: Color, strength: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color * 0.15
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = strength
	m.roughness = 0.2
	return m


# --- gunners ----------------------------------------------------------------

func _add_gunners() -> void:
	# The top gunner sits high on a post, head up in the dome.
	var foot := Vector3(0, AFT, DOME)
	_prop("chair_base", foot)
	_chair = _prop("chair_seat", foot)
	_ring("frame", Vector3(0, 1.21, DOME), 0.355, 0.022, Basis.IDENTITY)
	for i in 3:
		var a := i * TAU / 3.0 + 0.5
		_kit.tube("frame", Vector3(sin(a) * 0.36, 1.20, DOME + cos(a) * 0.36), Vector3(sin(a) * 0.62, 1.10, DOME + cos(a) * 0.62), 0.012)
	_add_sight("top", 0.52, 0.245, Vector3(0, 1.20, DOME + 0.30))
	for side: float in [-1.0, 1.0]:
		var station := "left" if side < 0.0 else "right"
		var seat: Vector3 = stations[station].seat
		# A low padded seat with a backrest, bolted to the floor.
		_kit.box("olive", Vector3(seat.x - 0.02 * side, AFT + 0.22, seat.z), Vector3(0.40, 0.44, 0.40))
		_kit.box("cushion", Vector3(seat.x, AFT + 0.48, seat.z), Vector3(0.44, 0.09, 0.46))
		_kit.box("cushion", Vector3(seat.x - 0.27 * side, AFT + 0.80, seat.z), Vector3(0.07, 0.56, 0.44), Basis(Vector3.BACK, 0.12 * side))
		# The rim of the window.
		var last := Vector3.ZERO
		for i in 49:
			var a := i * TAU / 48.0
			var y := BLISTER.y + sin(a) * 0.42
			var center: float = shape().rows[0].y
			var p := skin(BLISTER.z + cos(a) * 0.42, atan2(side * 1.42, y - center), 0.01)
			if i > 0:
				_kit.tube("frame", last, p, 0.020, -1.0, 10)
			last = p
		var post := Vector3(1.17 * side, -0.38, BLISTER.z)
		_kit.tube("steel", Vector3(1.10 * side, AFT, BLISTER.z), post, 0.030)
		_prop("sight_base", post + Vector3(0, -0.02, 0), Basis.IDENTITY, 0.62)
		_add_sight(station, 1.0, 0.44, post)
		# The switch box beside each gunner.
		var box := skin(BLISTER.z + 0.62, deg_to_rad(88.0 * side), 0.10)
		_kit.box("panel", box, Vector3(0.08, 0.24, 0.20))


## The gunner's sight. It swings with the gunner's eyes; the turrets follow it.
func _add_sight(station: String, size: float, reach: float, foot: Vector3) -> void:
	var node := Node3D.new()
	add_child(node)
	# Line up the middle of the sight glass with the gunner's eye.
	var head := _prop("sight_head", Vector3(0, -0.36, 0) * SIGHT_SIZE * size, Basis.IDENTITY, SIGHT_SIZE * size)
	head.reparent(node, false)
	var glass := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.146, 0.129) * SIGHT_SIZE * size
	glass.mesh = quad
	var ring := ShaderMaterial.new()
	ring.shader = preload("res://shaders/reticle.gdshader")
	glass.material_override = ring
	node.add_child(glass)
	var arm := MeshInstance3D.new()
	var rod := CylinderMesh.new()
	rod.top_radius = 0.018 * size
	rod.bottom_radius = 0.022 * size
	rod.height = 1.0
	arm.mesh = rod
	arm.material_override = _kit.look("steel")
	add_child(arm)
	_sights[station] = {"node": node, "arm": arm, "foot": foot, "glass": glass, "reach": reach, "size": size}


# --- odds and ends ----------------------------------------------------------

func _add_details() -> void:
	for cabin: Array in [[COCKPIT_BACK, FRONT_WALL], [AFT_WALL, BACK_WALL]]:
		for run: Array in [[-52.0, "alloy", 0.014], [52.0, "alloy", 0.014], [56.0, "rubber", 0.011], [-56.0, "rubber", 0.011]]:
			var a := deg_to_rad(run[0])
			var z: float = cabin[0]
			while z < cabin[1] - 0.01:
				var next := minf(z + 0.5, cabin[1])
				_kit.tube(run[1], skin(z, a, 0.10), skin(next, a, 0.10), run[2], -1.0, 8)
				z = next
	for spot: Array in [[-9.32, -84.0], [-9.62, -84.0], [0.80, 82.0], [0.80, -82.0]]:
		var low := skin(spot[0], deg_to_rad(spot[1]), 0.17)
		_prop("oxygen_bottle", low - Vector3(0, 0.27, 0), Basis(Vector3.UP, -signf(low.x) * PI * 0.5), 0.80)
	_place("extinguisher", skin(-9.25, deg_to_rad(-104.0), 0.16), Basis(Vector3.UP, PI * 0.5))
	# The front turret's drum hangs from the roof.
	_kit.tube("frame", Vector3(0, 1.20, -10.65), Vector3(0, 1.10, -10.65), 0.74, -1.0, 48)
	_kit.tube("steel", Vector3(0, 1.10, -10.65), Vector3(0, 1.08, -10.65), 0.34, -1.0, 40)
	_kit.tube("frame", Vector3(0, 1.20, 3.17), Vector3(0, 1.10, 3.17), 0.68, -1.0, 48)
	_kit.tube("alloy", Vector3(0, FLOOR, -10.50), Vector3(0, FLOOR + 0.006, -10.50), 0.42, -1.0, 48)
	for spot in _lamps():
		_kit.tube("alloy", spot + Vector3(0, 0.12, 0), spot + Vector3(0, 0.05, 0), 0.05, 0.065)


func _lamps() -> Array[Vector3]:
	return [Vector3(0.45, 0.95, -11.65), Vector3(-0.40, 0.95, -9.75), Vector3(-0.55, 0.90, 0.95), Vector3(0.0, 1.0, 2.35), Vector3(0.1, 0.98, 4.0)]


func _add_lights() -> void:
	var glows: Array = _lamps().map(func(at: Vector3) -> Array: return [at, 0.34, 3.4])
	for z: float in [-7.0, -4.3, -1.6]:
		glows.append([Vector3(0, TUNNEL + 0.30, z), 0.10, 2.2])
	for spot: Array in glows:
		var lamp := OmniLight3D.new()
		lamp.position = spot[0]
		lamp.light_color = Color(1.0, 0.86, 0.68)
		lamp.light_energy = spot[1]
		lamp.omni_range = spot[2]
		lamp.omni_attenuation = 1.4
		lamp.light_cull_mask = 1    # the outer skin is on layer 2
		add_child(lamp)
	# The glass nose lets in light from the whole sky, not just the sun.
	var sky := OmniLight3D.new()
	sky.position = Vector3(0, 0.75, -13.4)
	sky.light_color = Color(0.80, 0.90, 1.0)
	sky.light_energy = 0.75
	sky.light_specular = 0.2
	sky.omni_range = 3.6
	sky.light_cull_mask = 1
	add_child(sky)
	# Inside the hull there is no open sky overhead, so replace the outdoor
	# ambient light with a dim one.
	var probe := ReflectionProbe.new()
	probe.size = Vector3(3.0, 3.1, 20.2)
	probe.position = Vector3(0, -0.22, -5.0)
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
	var walk := func(from: float, to: float, y: float) -> void:
		_solid(body, Vector3(0, y - 0.25, (from + to) * 0.5), Vector3(3.0, 0.5, to - from))
	walk.call(NOSE - 0.5, FRONT_WALL + 0.1, FLOOR)
	walk.call(AFT_WALL - 0.1, BACK_WALL + 0.1, AFT)
	walk.call(FRONT_WALL, AFT_WALL, TUNNEL_FLOOR)
	for side: float in [-1.0, 1.0]:
		_solid(body, Vector3(1.32 * side, 0.1, -11.3), Vector3(0.5, 2.6, 5.2))            # front cabin sides
		_solid(body, Vector3(1.28 * side, -0.1, 1.9), Vector3(0.5, 2.6, 3.2))             # gunners' cabin sides
		_solid(body, Vector3(1.12 * side, -0.1, 4.0), Vector3(0.5, 2.6, 1.4))
		_solid(body, Vector3(0.87 * side, 0.1, -12.62), Vector3(0.92, 2.6, 1.10))         # pilots' seats and controls
		_solid(body, Vector3(0.82 * side, 0.1, -13.60), Vector3(0.98, 2.6, 0.90))
		_solid(body, Vector3(0.68 * side, TUNNEL, (FRONT_WALL + AFT_WALL) * 0.5), Vector3(0.6, 0.9, AFT_WALL - FRONT_WALL))
		_solid(body, Vector3(0.98 * side, AFT + 0.5, BLISTER.z), Vector3(0.46, 1.0, 0.46))  # side gunners' seats
	_solid(body, Vector3(0, 0.1, NOSE - 0.25), Vector3(3.0, 2.6, 0.5))
	# The pressure walls, closed below the tunnel.
	_solid(body, Vector3(0, -0.40, FRONT_WALL + 0.25), Vector3(3.0, 1.5, 0.5))
	_solid(body, Vector3(0, -0.40, AFT_WALL - 0.25), Vector3(3.0, 1.5, 0.5))
	_solid(body, Vector3(0, 0.1, BACK_WALL + 0.21), Vector3(3.0, 2.6, 0.5))
	_solid(body, Vector3(0, 0.1, DOME), Vector3(0.24, 2.2, 0.24))                         # top gunner's post
	_solid(body, Vector3(0.84, 0.1, -11.30), Vector3(0.84, 2.6, 1.10))                    # engineer
	_solid(body, Vector3(-0.86, 0.1, -11.20), Vector3(0.84, 2.6, 1.40))                   # navigator
	_solid(body, Vector3(0.98, 0.1, -9.65), Vector3(0.66, 2.6, 1.10))                     # radio
	_solid(body, Vector3(-0.72, 0.1, 3.32), Vector3(0.70, 2.6, 1.10))                     # radar
	_solid(body, Vector3(0.70, 0.1, 3.55), Vector3(0.54, 2.6, 1.80))                      # bunks
