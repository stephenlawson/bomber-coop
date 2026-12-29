class_name HullB17
extends Hull
## The B-17. Not the plane in use now, but it still flies: start the game with
## --plane=b17.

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
const SPAWN := Vector3(0.0, FLOOR + 0.05, -1.7)
const PILOT_SEAT := Vector3(-0.44, DECK, -8.60)
const COPILOT_SEAT := Vector3(0.44, DECK, -8.60)
const SEAT_EXIT := Vector3(0.0, DECK + 0.05, -8.17)
const WINDOW := Vector4(1.77, 0.425, 0.86, 0.70)    # middle along, middle up, long, tall
const WAIST_GUN := Vector3(0.70, 0.30, 1.78)

var _needles: Dictionary = {}      # name -> [part, the way it was drawn]
var _controls: Dictionary = {}     # wheels and throttles
var _horizons: Array[MeshInstance3D] = []
var _engine_health := PackedFloat32Array([1.0, 1.0, 1.0, 1.0])


func _init() -> void:
	title = "b17"
	shape_file = "hull_shape"
	spawn = SPAWN
	lowest = FLOOR
	path = [{"at": Vector3(0, FLOOR, 3.3)}, {"at": Vector3(0, DECK, -7.45)}]
	hit_boxes = [{"part": "body", "box": AABB(Vector3(-1.1, -1.2, -11.8), Vector3(2.2, 2.4, 22.0))},
		{"part": "wing", "box": AABB(Vector3(-17.0, -0.4, -7.5), Vector3(34.0, 0.6, 3.6))}]
	_engine_boxes(Vector3(1.4, 1.4, 3.6))
	stations = {"pilot": {"label": "pilot", "seat": PILOT_SEAT, "exit": SEAT_EXIT}}


func _ready() -> void:
	_add_solids()
	if DisplayServer.get_name() == "headless":
		return
	_setup_materials()
	_add_airframe()
	_add_ribs()
	_add_floor()
	for z: float in [COCKPIT_WALL, RADIO_WALL, WAIST_WALL]:
		_add_bulkhead(z, FLOOR)
	_add_bulkhead(FLOOR_BACK + 0.02, FLOOR, false)
	_add_bulkhead(COCKPIT_FRONT - 0.45, FLOOR, false)
	_add_cockpit()
	_add_bomb_bay()
	_add_radio_room()
	_add_waist()
	_add_details()
	_kit.finish(self)
	_add_lights()


# --- the model --------------------------------------------------------------

func _add_airframe() -> void:
	var plane := Models.make("b17")
	add_child(plane)
	for part: MeshInstance3D in plane.find_children("*", "MeshInstance3D", true, false):
		part.layers = OUTSIDE_LAYER
		var look := part.mesh.surface_get_material(0).resource_name
		var glass_map := Models.texture(look + "_glass")
		if glass_map == null:
			continue
		var panes := ShaderMaterial.new()
		panes.shader = preload("res://shaders/glass.gdshader")
		panes.set_shader_parameter("glass_map", glass_map)
		_second_look(part, panes, OUTSIDE_LAYER).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if look == "b17_hull":
			var inside := Materials.painted(INTERIOR_PAINT, 0.22, 0.12, 0.58)
			inside.shader = preload("res://shaders/hull_inside.gdshader")
			inside.set_shader_parameter("glass_map", glass_map)
			_second_look(part, inside, 1)
	_close_roof()
	for hub: Array in shape().engines:
		_add_propeller(Vector3(hub[0], hub[1], hub[2] + 0.30), 3.6)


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


# --- interior --------------------------------------------------------------

func _add_ribs() -> void:
	var z := -7.7      # further forward it is all windows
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


## The flight deck that ChatGPT made, prepared by tools/prepare_deck.py. Its
## wheels, levers and needles are separate parts that turn on their own hinges.
func _add_cockpit() -> void:
	var deck: Node3D = (load("res://assets/models/b17_deck.glb") as PackedScene).instantiate()
	add_child(deck)
	deck.position = Vector3(0, DECK + 0.006, -8.60)
	for part: MeshInstance3D in deck.find_children("*", "MeshInstance3D", true, false):
		var key := String(part.name)
		for i in part.mesh.get_surface_count():
			var paint: StandardMaterial3D = part.mesh.surface_get_material(i)
			if paint.resource_name in ["green", "edge", "enamel", "olive"]:
				paint = paint.duplicate()
				paint.albedo_color = Color(0.36, 0.40, 0.27)      # like the rest of the cabin
				part.set_surface_override_material(i, paint)
			elif paint.resource_name == "cream" and "_" in key:
				_needles[key] = [part, _points_at(part, i)]
		if key.ends_with("Wheel") or key.begins_with("QuadrantPower"):
			_controls[key] = part
		if key.ends_with("_HORIZON"):
			part.set_surface_override_material(0, part.mesh.surface_get_material(0).duplicate())
			_horizons.append(part)


## Which way a needle was drawn, clockwise from the top.
func _points_at(part: MeshInstance3D, surface: int) -> float:
	var tip := Vector3.ZERO
	for v: Vector3 in part.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
		if Vector2(v.x, v.y).length() > Vector2(tip.x, tip.y).length():
			tip = v
	return atan2(tip.x, tip.y)


func update_gauges(s: FlightState) -> void:
	super(s)
	var feet := s.altitude * 3.2808
	var climb := FlightModel.climb_rate(s) * 196.85      # feet per minute
	var half := deg_to_rad(150.0)                     # most scales start at the lower left
	for disc in _horizons:
		disc.rotation.z = s.bank
		# Its picture slides past the little gold airplane.
		(disc.get_surface_override_material(0) as StandardMaterial3D).uv1_offset.y = clampf(-s.pitch * 0.12, -0.047, 0.047)
	for key: String in _needles:
		var angle: float
		var engine := int(key.substr(6, 1)) - 1 if key.begins_with("Engine") else -1
		var running := 1.0 if engine < 0 else _engine_health[engine]
		match key.get_slice("_", 1):
			"AIRSPEED": angle = lerpf(-half, half, clampf(s.speed * 2.237 / 400.0, 0.0, 1.0))
			"ALTITUDE": angle = fposmod(feet / 10000.0, 1.0) * TAU
			"ALTITUDE10K": angle = fposmod(feet / 100000.0, 1.0) * TAU
			"CLIMB": angle = -PI * 0.5 + half * clampf(climb / 2000.0, -1.0, 1.0)
			"HEADING": angle = s.heading
			"TURN": angle = clampf(s.bank, -1.2, 1.2)
			"RPM": angle = lerpf(-half, half, (0.20 + 0.45 * s.throttle) * signf(running))
			"MANIFOLD": angle = lerpf(-half, half, (0.22 + 0.36 * s.throttle) * running)
			"OILTEMP": angle = lerpf(-half, half, 0.62 + 0.3 * (1.0 - running))
			_: continue
		(_needles[key][0] as Node3D).rotation.z = float(_needles[key][1]) - angle
	for key: String in _controls:
		if key.ends_with("Wheel"):
			_controls[key].rotation.z = -clampf(s.bank_rate * 2.2, -1.3, 1.3)
		else:
			_controls[key].rotation.x = lerpf(0.35, -0.35, s.throttle)


func show_engines(health: PackedFloat32Array) -> void:
	super(health)
	_engine_health = health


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
	_prop("radio_desk", Vector3(-0.80, FLOOR, -2.42), Basis(Vector3.UP, PI * 0.5), 0.85)
	_kit.pill("leather", o + Vector3(-0.60, -0.34, 1.10), o + Vector3(-0.60, -0.34, 1.22), 0.15)
	_kit.tube("steel", o + Vector3(-0.60, FLOOR, 1.16), o + Vector3(-0.60, -0.38, 1.16), 0.03)


func _add_waist() -> void:
	for side: float in [-1.0, 1.0]:
		# A .50 caliber gun on a post at each window.
		var pivot := Vector3(WAIST_GUN.x * side, WAIST_GUN.y, WAIST_GUN.z)
		var out := Vector3(side, -0.03, 0.12).normalized()
		var foot := Vector3((_half_width(FLOOR, pivot.z) - 0.13) * side, FLOOR, pivot.z)
		var gun := _add_waist_gun(pivot - Vector3(0, 0.50 - GUN_TILTS_AT, 0), foot)
		gun[0].basis = Basis.looking_at(out, Vector3.UP)
		_prop("waist_gun_belt", pivot - Vector3(0, 0.50, 0), Basis.looking_at(-out, Vector3.UP))
		_add_window_frame(side)
		# Spare ammunition.
		var case_at := Vector3((minf(_half_width(FLOOR, 0.60), _half_width(FLOOR, 1.10)) - 0.15) * side, FLOOR + 0.095, 0.85)
		_place("ammo_case", case_at)
		_place("ammo_case", case_at + Vector3(0.01 * side, 0.19, 0.02), Basis(Vector3.UP, 0.12 * side))


## How wide the inside is at this height.
func _half_width(y: float, z: float) -> float:
	var out := 2.0
	for degrees in range(60, 180):
		var a := skin(z, deg_to_rad(degrees), 0.02)
		if a.y <= y:
			out = a.x
			break
	return out


## A metal frame around a waist window, following the curve of the skin.
func _add_window_frame(side: float) -> void:
	var points := PackedVector3Array()
	for i in 64:
		var a := i * TAU / 64.0
		# A rectangle with round corners.
		var c := cos(a)
		var s := sin(a)
		var along := signf(c) * pow(absf(c), 0.28) * WINDOW.z * 0.5
		var up := signf(s) * pow(absf(s), 0.28) * WINDOW.w * 0.5
		var y := WINDOW.y + up
		var angle := PI * 0.5
		var p := Vector3.ZERO
		for k in 5:
			p = skin(1.25, angle * side, 0.02)
			var row: Dictionary = shape().rows[int((1.25 - shape().first) / shape().step)]
			angle = acos(clampf((y - row.y) / Vector2(p.x, p.y - row.y).length(), -1.0, 1.0))
		# The body gets a little narrower towards the tail.
		p.x = skin(WINDOW.x + along, angle * side, 0.02).x
		p.z = WINDOW.x + along
		points.append(p)
	_kit.hose("frame", points, 0.024, 12, true)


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
	# The cockpit windows let in light from the whole sky, not just the sun.
	var sky := OmniLight3D.new()
	sky.position = Vector3(0, 1.62, -8.75)
	sky.light_color = Color(0.80, 0.90, 1.0)
	sky.light_energy = 0.5
	sky.light_specular = 0.2
	sky.omni_range = 3.0
	sky.light_cull_mask = 1
	add_child(sky)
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
	_solid(body, Vector3(-0.83, -0.10, -2.40), Vector3(0.60, 1.6, 1.4))               # radio desk
	_solid(body, Vector3(0.78, FLOOR + 0.10, -1.35), Vector3(0.27, 0.20, 0.48))
	_solid(body, Vector3(-0.55, FLOOR + 0.16, 3.45), Vector3(0.30, 0.32, 0.60))
	_solid(body, Vector3(0, 0.8, FLOOR_BACK + 0.25), Vector3(2.6, 4.0, 0.5))
	_solid(body, Vector3(0, 0.8, COCKPIT_FRONT - 0.25), Vector3(2.6, 4.0, 0.5))
	_solid(body, Vector3(0, 0.5, -9.17), Vector3(0.28, 0.9, 0.36))


func is_outside(at: Vector3) -> bool:
	return absf(at.x) > 1.0 or at.z < -9.3 or at.z > 4.2 or at.y > 0.6
