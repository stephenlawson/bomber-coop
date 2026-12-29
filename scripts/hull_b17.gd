class_name HullB17
extends Hull
## The B-17G. One cabin from the cockpit to the waist, with a hatch down to the
## nose and a crawlway back to the tail. Each gunner sits in their own turret, so
## the eyes, the sight and the guns all turn together. b17_guns.gd builds the
## turrets. Start the game with --plane=b17.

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
const WINDOW := Vector4(1.77, 0.425, 0.94, 0.78)    # middle along, middle up, long, tall
const WINDOW_BEND := 7.0       # how square its corners are
const WAIST_GUN := Vector3(0.95, 0.425, 1.77)    # where the right one turns
const NOSE_FLOOR := -0.46
const TAIL_WALL := 9.45        # the tail gunner's room is behind this
const TAIL_END := 9.98         # as far back as you can crawl
const TAIL_SIGHT := Vector3(0.0, 0.535, 10.985)   # where the tail gunner's sight hinges, outside the rear window
const TAIL_RING := 0.056       # the middle of its ring is this far above
const TAIL_EYE := 0.52         # and the gunner's eyes this far in front of that
const HATCH := Vector3(0.0, DECK, -7.97)         # down to the nose
const TOP_GUNS := Vector3(0.0, 2.126, -7.38)     # where the turrets' guns tilt
const CHIN_GUNS := Vector3(0.0, -1.10, -10.52)
const TAIL_GUNS := Vector3(0.0, -0.03, 11.11)
const TOP_EYE := Vector3(0.0, 0.149, 0.30)       # from there to the gunner's eye
const BALL_EYE := Vector3(0.0, 0.0, 0.10)
const BOMBARDIER := Vector3(0.07, 0.42, -10.92)    # between the glass and the bombsight
const BAY := (COCKPIT_WALL + RADIO_WALL) * 0.5      # the middle of the bomb bay
const BAY_LONG := 2.60
const BAY_WIDE := 0.66         # how far round the belly each door reaches, in radians
const NAVIGATOR := Vector3(0.05, -0.70, -10.0)
const SIGHT_SOCKET := Vector3(-0.20, NOSE_FLOOR + B17Nose.PLATE + 0.06, -11.28)     # the arm of the bombardier's sight
const SIGHT_ARM: Array[float] = [0.60, 0.62]
const HOLE := 0.60             # half the width of the top turret's opening in the roof

var _needles: Dictionary = {}      # name -> [part, the way it was drawn]
var _controls: Dictionary = {}     # wheels and throttles
var _horizons: Array[MeshInstance3D] = []
var _gear: B17Gear
var _nose := B17Nose.new(self)
var _step: Node3D              # the top gunner stands on it
var _engine_health := PackedFloat32Array([1.0, 1.0, 1.0, 1.0])


func _init() -> void:
	title = "b17"
	shape_file = "hull_shape"
	spawn = SPAWN
	lowest = FLOOR
	crowded = true
	group = "BOMBARDMENT GROUP (HEAVY)"
	wheels = 3.0
	wheels_ahead = 6.70
	belly = 1.50
	tail_wheel = Vector2(7.50, 1.25)
	load_size = 12
	stick = 6
	sight_eye = Vector3(0.0, -0.40, -12.35)
	stations = {
		"pilot": {"label": "pilot", "seat": PILOT_SEAT, "exit": SEAT_EXIT},
		"bombardier": {"label": "bombardier", "seat": Vector3(0.30, -0.70, -10.74), "exit": Vector3(0.0, NOSE_FLOOR + 0.03, -10.45),
			"low": true, "turns": 1.15, "up": 0.26, "down": -0.78, "round": true, "turrets": ["chin"]},
		"navigator": {"label": "navigator", "seat": NAVIGATOR, "exit": Vector3(0.0, NOSE_FLOOR + 0.03, -10.20), "face": PI * 0.5, "low": true, "turns": 1.9},
		"top": {"label": "top gunner", "seat": TOP_GUNS + Vector3(0, TOP_EYE.y - CrewMember.EYE, 0), "exit": Vector3(0.0, _ramp(-6.95) + 0.05, -6.95),
			"turns": INF, "up": 1.35, "down": 0.0, "swivel": true, "stand": true, "spot": TOP_GUNS, "turrets": ["top"], "mends": true},
		"ball": {"label": "ball turret gunner", "seat": B17Guns.BALL - Vector3(0, 0.90, 0), "exit": Vector3(0.0, FLOOR + 0.03, 0.62),
			"face": PI, "turns": INF, "up": 0.0, "down": -1.45, "swivel": true, "hidden": true, "spot": Vector3(0, FLOOR, B17Guns.BALL.z), "turrets": ["ball"]},
		"tail": {"label": "tail gunner", "seat": Vector3(0.0, -0.70, 10.50), "exit": Vector3(0.0, _crawlway(9.6) + 0.03, 9.6),
			"face": PI, "turns": 0.50, "up": 0.42, "down": -0.42, "round": true, "cramped": true, "turrets": ["tail"], "by_eye": true, "around": TAIL_SIGHT, "behind": Vector3(0, TAIL_RING, TAIL_EYE)},
	}
	turrets = {
		"chin": {"at": CHIN_GUNS, "rest": 0.0, "up": false, "long": 1.12, "apart": B17Guns.CHIN_GUNS * 2.0, "turns": 1.5, "tilts": 0.26, "dips": 0.80},
		"top": {"at": TOP_GUNS, "rest": 0.0, "up": true, "long": 1.07, "apart": 0.436},
		"ball": {"at": B17Guns.BALL, "rest": PI, "up": false, "long": 1.22, "apart": 0.722},
		"tail": {"at": TAIL_GUNS, "rest": PI, "up": true, "long": 0.74, "apart": B17Guns.TAIL_GUNS * 2.0, "turns": 0.50, "tilts": 0.45},
	}
	for side: float in [-1.0, 1.0]:
		var station := "left" if side < 0.0 else "right"
		stations[station] = {"label": station + " waist gunner", "seat": Vector3(0.31 * side, FLOOR, WAIST_GUN.z), "exit": Vector3(0.0, FLOOR + 0.03, WAIST_GUN.z),
			"face": -PI * 0.5 * side, "turns": 1.06, "up": 0.45, "down": -0.68, "round": true, "stand": true,
			"spot": WAIST_GUN * Vector3(side, 1, 1), "turrets": [station + "_gun"]}
		turrets[station + "_gun"] = {"at": WAIST_GUN * Vector3(side, 1, 1), "rest": -PI * 0.5 * side, "up": true, "long": 1.02, "apart": 0.0,
			"turns": 1.2, "tilts": 1.0, "hand": true, "loose": true}
	hit_boxes = [
		{"part": "body", "box": AABB(Vector3(-0.70, -0.30, -12.1), Vector3(1.40, 1.15, 0.7))},          # glass nose
		{"part": "body", "box": AABB(Vector3(-1.05, -0.25, -11.4), Vector3(2.10, 1.50, 1.5))},
		{"part": "body", "box": AABB(Vector3(-0.50, -0.60, -11.4), Vector3(1.00, 0.40, 1.5))},
		{"part": "body", "box": AABB(Vector3(-0.45, -1.43, -10.4), Vector3(0.90, 0.85, 0.5))},          # behind the chin turret
		{"part": "body", "box": AABB(Vector3(-1.30, -1.42, -9.9), Vector3(2.60, 3.14, 7.4))},
		{"part": "body", "box": AABB(Vector3(-1.25, -1.22, -2.5), Vector3(2.50, 2.72, 1.6))},
		{"part": "body", "box": AABB(Vector3(-1.18, -1.05, -0.9), Vector3(2.36, 2.40, 2.1))},
		{"part": "body", "box": AABB(Vector3(-1.02, -1.02, 1.2), Vector3(2.04, 2.20, 4.8))},
		{"part": "body", "box": AABB(Vector3(-0.70, -0.70, 6.0), Vector3(1.40, 1.70, 5.1))},
		{"part": "wing", "box": AABB(Vector3(-9.0, -0.55, -7.3), Vector3(18.0, 0.80, 5.4))},
		{"part": "wing", "box": AABB(Vector3(-17.2, -0.20, -6.0), Vector3(8.2, 0.45, 3.6))},
		{"part": "wing", "box": AABB(Vector3(9.0, -0.20, -6.0), Vector3(8.2, 0.45, 3.6))},
		{"part": "tail", "box": AABB(Vector3(-0.10, 1.0, 4.5), Vector3(0.20, 1.2, 6.1))},
		{"part": "tail", "box": AABB(Vector3(-0.10, 2.2, 7.0), Vector3(0.20, 3.2, 3.6))},
		{"part": "tail", "box": AABB(Vector3(-7.1, 0.25, 6.8), Vector3(14.2, 0.32, 2.8))},
	]
	_engine_boxes(Vector3(1.4, 1.4, 3.6))
	for hub: Array in shape().engines:       # and the propellers
		keep_off.append(AABB(Vector3(hub[0] - 1.8, hub[1] - 1.8, hub[2] + 0.20), Vector3(3.6, 3.6, 0.2)))
	var back := Vector3(0.0, FLOOR, 3.62)
	passages = [
		{"near": HATCH, "to": Vector3(0.0, NOSE_FLOOR + 0.03, -10.38), "face": 0.0, "label": "Climb down to the nose", "name": "Hatch to the nose"},
		{"near": back, "to": Vector3(0.0, _crawlway(4.62) + 0.03, 4.62), "face": PI, "spot": Vector3(0.0, FLOOR + 0.60, 4.10), "label": "Crawl to the tail", "name": "Crawlway to the tail"},
	]
	crew_seats = ["pilot", "top", "bombardier", "tail", "ball", "left", "right", "navigator"]
	var up := Vector3(0, 0.02, 0)
	walkway = [
		{"at": Vector3(0.0, NOSE_FLOOR, -10.74) + up}, {"at": Vector3(0.0, NOSE_FLOOR, -10.20) + up}, {"at": HATCH + up, "climb": true},
		{"at": Vector3(0.0, DECK, RAMP_FRONT) + up}, {"at": Vector3(0.0, FLOOR, RAMP_BACK) + up}, {"at": back + up},
		{"at": Vector3(0.0, _crawlway(4.62), 4.62) + up, "climb": true}, {"at": Vector3(0.0, _crawlway(9.6), 9.6) + up},
	]
	path = [
		{"at": back, "use": true}, {"at": Vector3(0, 0, 9.6), "turn": true}, {"at": back}, {"at": HATCH, "use": true},
		{"at": Vector3(0, 0, -10.8), "turn": true}, {"at": HATCH},
	]


## How high the steps up to the cockpit are here.
static func _ramp(z: float) -> float:
	return lerpf(FLOOR, DECK, clampf((RAMP_BACK - z) / (RAMP_BACK - RAMP_FRONT), 0.0, 1.0))


## The nose has a finer table of its shape, for the bulged gun windows.
func skin(z: float, angle: float, inset := 0.0) -> Vector3:
	if not _nose.covers(z):
		return super(z, angle, inset)
	var far := _nose.reach(z, angle) - inset
	return Vector3(sin(angle) * far, middle(z) + cos(angle) * far, z)


## The plank to the tail climbs, because the belly does.
static func _crawlway(z: float) -> float:
	return lerpf(-0.70, -0.40, (z - FLOOR_BACK) / (TAIL_WALL - FLOOR_BACK))


func is_crawl(at: Vector3) -> bool:
	return at.z > FLOOR_BACK + 0.12 or at.z < -9.70


func crawl_end(at: Vector3) -> Vector3:
	if at.z > -10.10 and at.z < -9.0:
		return HATCH + Vector3(0, 0.03, 0)
	if at.z > 0.0 and at.z < FLOOR_BACK + 0.38:
		return passages[1].near + Vector3(0, 0.03, 0)
	return Vector3.INF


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
	_add_bulkhead(COCKPIT_FRONT - 0.45, FLOOR, false)
	_add_cockpit()
	_add_bomb_bay()
	_add_radio_room()
	_add_waist()
	_add_crawlway()
	_add_details()
	var guns := B17Guns.new(self)
	add_child(guns)
	guns.build()
	_nose.build()
	_kit.finish(self)
	_add_lights()
	_tuck_in(["prop_radio_desk", "canvas", "alloy", "wood", "frame", "b17_deck"], _racks)      # the racks for the fins of the lowest bombs
	_open_to_the_sun()


func is_door(at: Vector3) -> bool:
	return at.y < middle(BAY) and absf(at.z - BAY) < BAY_LONG * 0.5 + 0.06 and absf(atan2(at.x, middle(BAY) - at.y)) < BAY_WIDE + 0.06


# --- the model --------------------------------------------------------------

func _add_airframe() -> void:
	var plane := Models.make("b17")
	add_child(plane)
	for part: MeshInstance3D in plane.find_children("*", "MeshInstance3D", true, false):
		part.layers = OUTSIDE_LAYER
		var look := part.mesh.surface_get_material(0).resource_name
		if look in ["b17_tail", "b17_fin"]:
			part.set_surface_override_material(0, _stop_at_skin(look))
		var glass_map := Models.texture(look + "_glass")
		if glass_map == null:
			continue
		var panes := ShaderMaterial.new()
		panes.shader = preload("res://shaders/glass.gdshader")
		panes.set_shader_parameter("glass_map", glass_map)
		panes.set_shader_parameter("bare", Vector2(1.0, 2.6))      # the guns stick out of the waist windows
		_second_look(part, panes, OUTSIDE_LAYER).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if look == "b17_hull":
			var inside := Materials.painted(INTERIOR_PAINT, 0.22, 0.12, 0.58)
			inside.shader = preload("res://shaders/hull_inside.gdshader")
			inside.set_shader_parameter("glass_map", glass_map)
			inside.set_shader_parameter("front_paint", B17Nose.DARK)
			inside.set_shader_parameter("front_until", B17Nose.WALL)
			_second_look(part, inside, 1)
			var window := Vector4(WINDOW.x, WINDOW.y, WINDOW.z * 0.5, WINDOW.w * 0.5)
			var under_turret := Vector3(TOP_GUNS.z, HOLE, 1.0)
			for skin_paint: ShaderMaterial in [inside, part.get_surface_override_material(0)]:
				skin_paint.set_shader_parameter("roof_hole", under_turret)
				skin_paint.set_shader_parameter("gun_window", window)
				skin_paint.set_shader_parameter("window_bend", WINDOW_BEND)
				skin_paint.set_shader_parameter("bay_door", Vector4(BAY, BAY_LONG * 0.5, BAY_WIDE, middle(BAY)))
				_bay_looks.append(skin_paint)
			_add_lining(inside, FLOOR_BACK, 9.9)
	_close_roof()
	_gear = B17Gear.new(self)
	add_child(_gear)
	for hub: Array in shape().engines:
		_add_propeller(Vector3(hub[0], hub[1], hub[2] + 0.30), 3.6)


## The fin and tailplane run on into the body, where the crawlway is. This paint
## leaves out what is inside.
func _stop_at_skin(look: String) -> ShaderMaterial:
	var rows: Array = shape().rows
	var map := Image.create(SIDES + 1, rows.size(), false, Image.FORMAT_RGF)
	for r in rows.size():
		for i in SIDES + 1:
			map.set_pixel(i, r, Color(rows[r].r[i % SIDES], rows[r].y, 0))
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/airframe.gdshader")
	for kind: String in ["color", "rough", "normal"]:
		m.set_shader_parameter(kind + "_map", Models.texture(look + "_" + kind))
	m.set_shader_parameter("skin_map", ImageTexture.create_from_image(map))
	m.set_shader_parameter("skin_along", Vector2(shape().first - shape().step * 0.5, shape().step * rows.size()))
	m.set_shader_parameter("stop_at_skin", true)
	return m


## The model has a slot in the roof under the fin. This covers it from above and,
## as far as the waist goes, from below.
func _close_roof() -> void:
	_cover_slot(1.6, FLOOR_BACK + 0.1, 25, 0.012, false)
	_cover_slot(1.6, 10.0, 30, 0.022, true)
	_cover_slot(10.0, 10.62, 10, 0.022, true)      # narrower between the tail gunner's windows
	_cover_slot(9.8, 10.62, 10, 0.026, false)


func _cover_slot(from: float, to: float, wide: int, inset: float, outside: bool) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var z := from
	while z < to:
		for degrees in range(-wide, wide, 5):
			var a0 := deg_to_rad(degrees)
			var a1 := deg_to_rad(degrees + 5.0)
			var p := [skin(z, a0, inset), skin(z + 0.1, a0, inset), skin(z + 0.1, a1, inset), skin(z, a1, inset)]
			for k: int in ([0, 2, 1, 0, 3, 2] if outside else [0, 1, 2, 0, 2, 3]):
				st.set_normal(Vector3(sin(a0), cos(a0), 0) * (1.0 if outside else -1.0))
				st.set_uv(Vector2(a0 * 1.25, (p[k] as Vector3).z))
				st.add_vertex(p[k])
		z += 0.1
	if outside:
		_commit(st, "roof_outside", Materials.painted(Color(0.265, 0.285, 0.165), 0.10, 0.10, 0.62)).layers = OUTSIDE_LAYER
	else:
		_commit(st, "roof", Materials.painted(INTERIOR_PAINT, 0.22, 0.12, 0.58))


# --- interior --------------------------------------------------------------

func _add_ribs() -> void:
	var z := -7.7      # further forward it is all windows
	while z < FLOOR_BACK:
		for i in SIDES:
			var a0 := i * TAU / SIDES - PI
			var a1 := a0 + TAU / SIDES
			# Under the floor. The ball turret's ring upsets the shape there.
			var hidden := z > RAMP_BACK and absf((a0 + a1) * 0.5) > deg_to_rad(142.0)
			var by_turret := absf(a0 + a1) < 1.2 and Vector2(skin(z, (a0 + a1) * 0.5).x, z - TOP_GUNS.z).length() < HOLE + 0.03
			if not hidden and not by_turret and not is_window(z, (a0 + a1) * 0.5, 2):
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
			half = minf(_half_width(FLOOR - 0.04, z), _half_width(FLOOR - 0.04, z + long))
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
	# The hatch down to the nose.
	_kit.box("olive", HATCH + Vector3(0, 0.006, 0), Vector3(0.54, 0.014, 0.32))
	for side: float in [-1.0, 1.0]:
		_kit.box("frame", HATCH + Vector3(0.285 * side, 0.010, 0), Vector3(0.035, 0.024, 0.39))
		_kit.box("frame", HATCH + Vector3(0, 0.010, 0.18 * side), Vector3(0.605, 0.024, 0.035))
		_kit.box("steel", HATCH + Vector3(0.16 * side, 0.016, -0.14), Vector3(0.08, 0.016, 0.05))
	_kit.bar("steel", HATCH + Vector3(-0.07, 0.030, 0.10), HATCH + Vector3(0.07, 0.030, 0.10), 0.018, 0.016, Vector3.UP)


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
	if _gear:
		_gear.show_gear(s.gear)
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


## Twelve bombs, six above each other on each side of the catwalk.
func _add_bomb_bay() -> void:
	for side: float in [-1.0, 1.0]:
		var door := _prop("b17_bay_door_left" if side < 0.0 else "b17_bay_door_right", Vector3(0.87 * side, -0.91, BAY))
		for part: MeshInstance3D in door.find_children("*", "MeshInstance3D", true, false):
			part.layers = OUTSIDE_LAYER
		door.visible = false
		_bay_doors.append([door, side])
		_prop("b17_bomb_rack", Vector3(0.50 * side, FLOOR, BAY), Basis(Vector3.UP, 0.0 if side > 0.0 else PI))
		for row in 6:
			var at := Vector3(side * 0.70, _bomb_height(row), BAY)
			_racks.append(_prop("bomb_500lb", at - Vector3(0, 0.18, 0), Basis(Vector3.UP, PI)))
	# What the open doors would show under the floors next door.
	for z: float in [COCKPIT_WALL, RADIO_WALL]:
		_close_below(z)


static func _bomb_height(row: int) -> float:
	return -0.74 + row * 0.38


## A wall from the floor down to the belly.
func _close_below(z: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in SIDES:
		var a := skin(z, i * TAU / SIDES - PI, 0.005)
		var b := skin(z, (i + 1) * TAU / SIDES - PI, 0.005)
		if a.y > FLOOR or b.y > FLOOR:
			continue
		var points := [a, b, Vector3(b.x, FLOOR, z), a, Vector3(b.x, FLOOR, z), Vector3(a.x, FLOOR, z)]
		for face: float in [1.0, -1.0]:
			for k in 6:
				var p: Vector3 = points[k if face < 0.0 else 5 - k]
				st.set_normal(Vector3(0, 0, face))
				st.set_uv(Vector2(p.x, p.y))
				st.add_vertex(p + Vector3(0, 0, 0.01 * face))
	_commit(st, "bay_end", Materials.painted(INTERIOR_PAINT, 0.22, 0.12, 0.58, true))


## They leave from the bottom up, left and right in turn.
func rack(number: int) -> Vector3:
	return Vector3(-0.70 if number % 2 == 0 else 0.70, _bomb_height(number / 2), BAY)


func show_bombs(left: int) -> void:
	for i in _racks.size():
		_racks[(i % 2) * 6 + i / 2].visible = i >= _racks.size() - left


func _add_radio_room() -> void:
	var o := Vector3(-0.09, 0, -2.9)
	_prop("radio_desk", Vector3(-0.80, FLOOR, -2.42), Basis(Vector3.UP, PI * 0.5), 0.85)
	_kit.pill("leather", o + Vector3(-0.60, -0.34, 1.10), o + Vector3(-0.60, -0.34, 1.22), 0.15)
	_kit.tube("steel", o + Vector3(-0.60, FLOOR, 1.16), o + Vector3(-0.60, -0.38, 1.16), 0.03)


func _add_waist() -> void:
	for side: float in [-1.0, 1.0]:
		# A .50 caliber gun on a post at each window.
		_add_window_gun("left_gun" if side < 0.0 else "right_gun", Vector3((_half_width(FLOOR, WAIST_GUN.z) - 0.13) * side, FLOOR, WAIST_GUN.z))
		_add_window_frame(side)
		# Spare ammunition.
		var case_at := Vector3((minf(_half_width(FLOOR, 0.60), _half_width(FLOOR, 1.10)) - 0.15) * side, FLOOR + 0.095, 0.85)
		_place("ammo_case", case_at)
		_place("ammo_case", case_at + Vector3(0.01 * side, 0.19, 0.02), Basis(Vector3.UP, 0.12 * side))


## The way back to the tail: a round door, and a plank through the empty body.
func _add_crawlway() -> void:
	_wall_with_hole(Vector3(0, -0.20, FLOOR_BACK + 0.02), 0.43)
	_ring("frame", Vector3(0, -0.20, FLOOR_BACK - 0.01), 0.455, 0.030)
	_ring("frame", Vector3(0, -0.20, FLOOR_BACK + 0.05), 0.455, 0.030)
	_wall_with_hole(Vector3(0, 0.02, TAIL_WALL), 0.38)
	_ring("frame", Vector3(0, 0.02, TAIL_WALL), 0.40, 0.030)
	var rise := atan2(_crawlway(TAIL_WALL) - _crawlway(FLOOR_BACK), TAIL_WALL - FLOOR_BACK)
	var slope := Basis(Vector3.RIGHT, -rise)
	var z := FLOOR_BACK + 0.04
	while z < 10.0:
		var long := minf(0.70, 10.02 - z)
		var at := Vector3(0, _crawlway(z + long * 0.5), z + long * 0.5)
		_kit.box("wood", at + Vector3(0, -0.02, 0), Vector3(0.46, 0.03, long - 0.012), slope)
		for x: float in [-0.235, 0.235]:
			_kit.box("alloy", at + Vector3(x, -0.015, 0), Vector3(0.022, 0.055, long + 0.002), slope)
			var low := skin(z + 0.05, PI - 0.42 * signf(x), 0.03)
			_kit.tube("frame", Vector3(low.x, low.y, z + 0.05), Vector3(x, _crawlway(z + 0.05) - 0.03, z + 0.05), 0.012, -1.0, 8)
		z += 0.70
	z = FLOOR_BACK + 0.55
	while z < 9.9:
		for i in SIDES:
			var a0 := i * TAU / SIDES - PI
			var a1 := a0 + TAU / SIDES
			_kit.bar("frame", skin(z, a0, 0.045), skin(z, a1, 0.045), 0.035, 0.06, Vector3(sin(a0), cos(a0), 0))
		z += 0.75
	for degrees: float in [34.0, 58.0, 82.0, 106.0, 130.0]:
		for side: float in [-1.0, 1.0]:
			var a := deg_to_rad(degrees * side)
			z = FLOOR_BACK + 0.05
			while z < 9.7:
				_kit.bar("frame", skin(z, a, 0.028), skin(z + 0.35, a, 0.028), 0.022, 0.025, Vector3(sin(a), cos(a), 0))
				z += 0.35
	# The control cables and pipes, as far as the wall of the tail gunner's room.
	for run: Array in [[-24.0, "alloy", 0.004], [-20.0, "alloy", 0.004], [20.0, "alloy", 0.004], [24.0, "alloy", 0.004],
			[70.0, "alloy", 0.014], [-70.0, "rubber", 0.012], [-75.0, "rubber", 0.009]]:
		var a := deg_to_rad(run[0])
		z = FLOOR_BACK
		while z < TAIL_WALL:
			_kit.tube(run[1], skin(z, a, 0.085), skin(minf(z + 0.5, TAIL_WALL), a, 0.085), run[2], -1.0, 8)
			z += 0.5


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
	for i in 96:
		var a := i * TAU / 96.0
		# A rectangle with round corners, exactly where the shaders cut the skin.
		var along := signf(cos(a)) * pow(absf(cos(a)), 2.0 / WINDOW_BEND) * WINDOW.z * 0.5
		var up := signf(sin(a)) * pow(absf(sin(a)), 2.0 / WINDOW_BEND) * WINDOW.w * 0.5
		points.append(_beside(side, WINDOW.y + up, WINDOW.x + along, -0.012))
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
	_add_first_aid(Vector3(-0.66, 0.62, WAIST_WALL + 0.045), 0.0)
	_add_first_aid(Vector3(0.62, 0.95, COCKPIT_WALL - 0.045), PI)
	_kit.pill("canvas", Vector3(-0.55, FLOOR + 0.16, 3.30), Vector3(-0.55, FLOOR + 0.16, 3.60), 0.15)
	_place("ammo_case", Vector3(0.56, FLOOR + 0.095, -1.35))
	for z: float in _lamps():
		var roof := skin(z, 0.0, 0.0)
		_kit.tube("alloy", roof, roof - Vector3(0, 0.10, 0), 0.05, 0.065)


func _lamps() -> Array[float]:
	return [-4.72, -1.25, 3.10, 5.60, 8.30]


func _add_lights() -> void:
	for z in _lamps():
		var lamp := OmniLight3D.new()
		lamp.position = skin(z, 0.0, 0.22)
		lamp.light_color = Color(1.0, 0.86, 0.68)
		lamp.light_energy = 0.30
		lamp.omni_range = 3.4
		lamp.omni_attenuation = 1.4
		lamp.light_cull_mask = 1 | SHADED_LAYER    # the outer skin is on layer 2
		add_child(lamp)
	# The cockpit windows let in light from the whole sky, not just the sun.
	var sky := OmniLight3D.new()
	sky.position = Vector3(0, 1.62, -8.75)
	sky.light_color = Color(0.80, 0.90, 1.0)
	sky.light_energy = 0.5
	sky.light_specular = 0.2
	sky.omni_range = 3.0
	sky.light_cull_mask = 1 | SHADED_LAYER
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
	_solid(body, Vector3(0.56, FLOOR + 0.10, -1.35), Vector3(0.27, 0.20, 0.48))
	_solid(body, Vector3(-0.55, FLOOR + 0.16, 3.45), Vector3(0.30, 0.32, 0.60))
	_solid(body, Vector3(0, 0.8, FLOOR_BACK + 0.02), Vector3(2.6, 4.0, 0.10))
	# The crawlway to the tail.
	var long := TAIL_END + 0.4 - FLOOR_BACK
	var halfway := FLOOR_BACK + long * 0.5
	var climb := atan2(_crawlway(TAIL_WALL) - _crawlway(FLOOR_BACK), TAIL_WALL - FLOOR_BACK)
	_solid(body, Vector3(0, _crawlway(halfway) - 0.10, halfway), Vector3(1.0, 0.20, long + 0.1), Basis(Vector3.RIGHT, -climb))
	for side: float in [-1.0, 1.0]:
		_solid(body, Vector3(0.50 * side, 0.1, halfway), Vector3(0.44, 2.6, long))
	_solid(body, Vector3(0, 0.1, TAIL_END + 0.25), Vector3(3.0, 2.6, 0.5))
	# The nose, with room to crawl between the table and the bombardier's seat.
	_solid(body, Vector3(0, NOSE_FLOOR - 0.25, -10.6), Vector3(2.0, 0.5, 2.0))
	for side: float in [-1.0, 1.0]:
		_solid(body, Vector3(0.58 * side, 0.1, -10.6), Vector3(0.60, 1.6, 2.0))
	_solid(body, Vector3(0, 0.1, -11.35), Vector3(2.0, 1.6, 0.3))
	_solid(body, Vector3(0, 0.8, COCKPIT_FRONT - 0.25), Vector3(2.6, 4.0, 0.5))
	_solid(body, Vector3(0, 0.5, -9.17), Vector3(0.28, 0.9, 0.36))


func is_outside(at: Vector3) -> bool:
	if at.z > FLOOR_BACK + 0.1:
		return absf(at.x) > 0.35 or at.z > 10.9 or at.y > 0.3 or at.y < _crawlway(at.z) - 0.6
	if at.z < -9.6:
		return absf(at.x) > 0.5 or at.z < -11.2 or at.y > 0.3 or at.y < NOSE_FLOOR - 0.2
	return absf(at.x) > 1.0 or at.y > 0.6 or at.y < FLOOR - 0.2


## The eyes, sights and guns of a turret all turn together.
func eye(station: String, look: Vector2) -> Vector3:
	var turn := Basis.from_euler(Vector3(look.y, look.x, 0))
	match station:
		"bombardier": return BOMBARDIER
		"top": return TOP_GUNS + turn * TOP_EYE
		"ball": return B17Guns.BALL + turn * BALL_EYE
		"tail":      # always in line with the ring and the pin, closer to them when far to a side: it is narrow there
			var across := pow(TAIL_EYE * absf(turn.z.x) / 0.150, 4.0) + pow(TAIL_EYE * absf(turn.z.y) / 0.185, 4.0)
			return TAIL_SIGHT + turn * Vector3(0, TAIL_RING, TAIL_EYE / pow(1.0 + across, 0.25))
	return super(station, look)


func update_stations(looks: Dictionary, points: Dictionary, aims: Dictionary, my_station: String, delta: float) -> void:
	super(looks, points, aims, my_station, delta)
	if _pivots.is_empty():
		return
	_step.visible = looks.has("top")
	# Its sight is linked to the guns and hinges on the skin outside.
	var look: Vector2 = looks.get("tail", Vector2(PI, 0.0))
	_sights.tail.node.transform = Transform3D(Basis.from_euler(Vector3(look.y, look.x, 0)), TAIL_SIGHT)
	_sights.tail.fork.rotation.y = look.x
	# The arm under the bombardier's sight bends to wherever the sight is.
	var sight: Dictionary = _sights.bombardier
	var foot: Vector3 = sight.node.transform * (sight.foot as Vector3)
	var span := foot - SIGHT_SOCKET
	var long := clampf(span.length(), 0.1, SIGHT_ARM[0] + SIGHT_ARM[1] - 0.001)
	var along := (long * long + SIGHT_ARM[0] * SIGHT_ARM[0] - SIGHT_ARM[1] * SIGHT_ARM[1]) / (2.0 * long)
	var bend := Vector3(-1.0, 0.0, -0.4)
	bend = (bend - span.normalized() * bend.dot(span.normalized())).normalized()
	var elbow := SIGHT_SOCKET + span.normalized() * along + bend * sqrt(maxf(SIGHT_ARM[0] * SIGHT_ARM[0] - along * along, 0.0))
	sight.arms[0].transform = Transform3D(MeshKit.aim((elbow - SIGHT_SOCKET).normalized()), SIGHT_SOCKET)
	sight.arms[1].transform = Transform3D(MeshKit.aim((foot - elbow).normalized()), elbow)
	# The tail guns' other half, inside with the gunner.
	_pivots.tail.inside.basis = Basis.from_euler(Vector3(_aimed("tail").y, _aimed("tail").x, 0))
