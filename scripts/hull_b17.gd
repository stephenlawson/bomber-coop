class_name HullB17
extends Hull
## The B-17G. One cabin from the cockpit to the waist, with a hatch down to the
## nose and a crawlway back to the tail. Each gunner sits in their own turret, so
## the eyes, the sight and the guns all turn together. b17_guns.gd builds the
## turrets. Start the game with --plane=b17.

const FLOOR := -0.75
const DECK := 0.05             # raised cockpit floor
const RAMP_BACK := -6.14       # steps from the bomb bay up to that height
const RAMP_FRONT := -6.80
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
const SEAT_EXIT := Vector3(0.0, DECK + 0.03, -7.64)    # behind the well
const WINDOW := Vector4(1.77, 0.425, 0.94, 0.78)    # middle along, middle up, long, tall
const WINDOW_BEND := 7.0       # how square its corners are
const WAIST_GUN := Vector3(0.95, 0.425, 1.77)    # where the right one turns
const NOSE_FLOOR := -0.46
const TAIL_WALL := 9.45        # the tail gunner's room is behind this
const TAIL_END := 9.98         # as far back as you can crawl
const TAIL_SIGHT := Vector3(0.0, 0.535, 10.985)   # where the tail gunner's sight hinges, outside the rear window
const TAIL_RING := 0.056       # the middle of its ring is this far above
const TAIL_EYE := 0.52         # and the gunner's eyes this far in front of that
const WELL_BACK := -7.76       # between the pilots' seats the deck is open, down to the nose
const WELL_FRONT := -8.90
const WELL_HALF := 0.195
const WELL_FLOOR := -0.85      # a plank along the belly
const WELL_RISE := -9.30       # from here it climbs to the floor of the nose
const HATCH := Vector3(0.0, DECK - 0.10, -8.02)  # what to look at to climb down there
const DOORWAY := 0.33          # the middle of the doorway to the nose is this far right
const TOP_GUNS := Vector3(0.0, 2.126, -7.38)     # where the turrets' guns tilt
const CHIN_GUNS := Vector3(0.0, -1.10, -10.52)
const TAIL_GUNS := Vector3(0.0, -0.03, 11.11)
const TOP_EYE := Vector3(0.0, 0.149, 0.30)       # from there to the gunner's eye
const BALL_EYE := Vector3(0.0, 0.0, 0.10)
const BOMBARDIER := Vector3(0.03, 0.47, -10.92)    # between the glass and the bombsight
const BAY := (COCKPIT_WALL + RADIO_WALL) * 0.5      # the middle of the bomb bay
const BAY_LONG := 2.60
const BAY_WIDE := 0.66         # how far round the belly each door reaches, in radians
const NAVIGATOR := Vector3(0.05, -0.70, -10.0)
const NOSE_SIGHT := 0.52       # small and close to the eye, so that it swings past the bombsight
const NOSE_REACH := 0.26
const SIGHT_SOCKET := Vector3(-0.10, NOSE_FLOOR + B17Nose.PLATE + 0.06, -11.10)     # the arm of the bombardier's sight
const SIGHT_ARM: Array[float] = [0.43, 0.43]
const CHEEK_BOXES: Array[Vector3] = [Vector3(-0.669, -0.018, -10.661), Vector3(0.752, -0.003, -10.030)]     # their open tops
const HOLE := 0.60             # half the width of the top turret's opening in the roof

var _needles: Dictionary = {}      # name -> [part, the way it was drawn]
var _controls: Dictionary = {}     # wheels and throttles
var _horizons: Array[MeshInstance3D] = []
var _gear: B17Gear
var _nose := B17Nose.new(self)
var _steps: Array[Node3D] = [] # the plate the top gunner stands on: down, and up in the turret
var _engine_health := PackedFloat32Array([1.0, 1.0, 1.0, 1.0])


func _init() -> void:
	title = "b17"
	shape_file = "hull_shape"
	spawn = SPAWN
	lowest = WELL_FLOOR
	crowded = true
	group = "BOMBARDMENT GROUP (HEAVY)"
	wheels = 3.0
	wheels_ahead = 6.70
	belly = 1.50
	tail_wheel = Vector2(7.50, 1.25)
	bays = [BAY]
	bay_space = Vector4(0.470, -1.10, 1.50, BAY_LONG)
	sight_eye = Vector3(0.0, -0.40, -12.35)
	stations = {
		"pilot": {"label": "pilot", "seat": PILOT_SEAT, "exit": SEAT_EXIT, "reach": 1.45},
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
	stations["radio"] = {"label": "radio operator", "seat": B17RadioRoom.CHAIR, "exit": Vector3(0.0, FLOOR + 0.03, -1.90), "turns": 1.9}
	gun_spots = [[TOP_GUNS, Vector3.UP], [B17Guns.BALL, Vector3.DOWN], [Vector3(0, 0.1, 10.4), Vector3.BACK]]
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
		{"near": SEAT_EXIT, "to": Vector3(0.0, WELL_FLOOR + 0.03, -8.30), "face": 0.0, "spot": HATCH, "label": "Climb down to the nose", "name": "Down to the nose"},
		{"near": back, "to": Vector3(0.0, _crawlway(4.62) + 0.03, 4.62), "face": PI, "spot": Vector3(0.0, FLOOR + 0.60, 4.10), "label": "Crawl to the tail", "name": "Crawlway to the tail"},
		{"near": Vector3(0.0, WELL_FLOOR, -8.25), "to": SEAT_EXIT, "face": 0.0, "spot": Vector3(0.0, DECK, -7.90), "label": "Climb up to the cockpit", "name": "Up to the cockpit"},
	]
	crew_seats = ["pilot", "top", "bombardier", "tail", "ball", "left", "right", "radio", "navigator"]
	var up := Vector3(0, 0.02, 0)
	walkway = [
		{"at": Vector3(0.0, NOSE_FLOOR, -10.74) + up}, {"at": Vector3(0.0, NOSE_FLOOR, -10.30) + up}, {"at": Vector3(DOORWAY, NOSE_FLOOR, -9.98) + up}, {"at": Vector3(DOORWAY, NOSE_FLOOR, -9.72) + up},
		{"at": Vector3(0.05, WELL_FLOOR, WELL_RISE) + up}, {"at": Vector3(0.0, WELL_FLOOR, -8.20) + up}, {"at": SEAT_EXIT, "climb": true},
		{"at": Vector3(0.0, DECK, RAMP_FRONT) + up}, {"at": Vector3(0.0, FLOOR, RAMP_BACK) + up},
		{"at": Vector3(0.0, FLOOR, -1.00) + up}, {"at": Vector3(0.44, FLOOR, -0.45) + up}, {"at": Vector3(0.44, FLOOR, 0.25) + up}, {"at": Vector3(0.0, FLOOR, 0.80) + up},      # round the ball turret
		{"at": back + up},
		{"at": Vector3(0.0, _crawlway(4.62), 4.62) + up, "climb": true}, {"at": Vector3(0.0, _crawlway(9.6), 9.6) + up},
	]
	var round_ball: Array[Vector3] = [Vector3(0, 0, -1.10), Vector3(0.44, 0, -0.45), Vector3(0.44, 0, 0.25), Vector3(0, 0, 0.80)]
	path = [
		{"at": round_ball[0]}, {"at": round_ball[1]}, {"at": round_ball[2]}, {"at": round_ball[3]}, {"at": back, "use": true},
		{"at": Vector3(0, 0, 9.6), "turn": true}, {"at": back},
		{"at": round_ball[3]}, {"at": round_ball[2]}, {"at": round_ball[1]}, {"at": round_ball[0]}, {"at": SEAT_EXIT, "use": true},
		{"at": Vector3(0.05, 0, WELL_RISE)}, {"at": Vector3(DOORWAY, 0, -9.70)}, {"at": Vector3(DOORWAY, 0, -10.0)}, {"at": Vector3(0, 0, -10.40)}, {"at": Vector3(0, 0, -10.8), "turn": true},
		{"at": Vector3(0, 0, -10.40)}, {"at": Vector3(DOORWAY, 0, -10.0)}, {"at": Vector3(DOORWAY, 0, -9.70)}, {"at": Vector3(0.05, 0, WELL_RISE)}, {"at": SEAT_EXIT},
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
	return at.z > FLOOR_BACK + 0.12


## How high the eyes get in the well between the pilots' seats, below their deck, in
## the doorway and in the nose, whose roof is a little too low to stand upright.
func stoop(at: Vector3) -> float:
	if at.z > WELL_BACK or at.y > -0.10 or at.y < WELL_FLOOR - 0.5:
		return 0.0
	const PLACES := [[-8.45, 1.00], [-8.70, 0.58], [WELL_RISE, 0.55], [-9.56, 0.35], [-9.73, 0.38], [-9.86, 0.80], [-9.96, 0.95], [-10.12, 1.45]]
	if at.z >= PLACES[0][0]:
		return PLACES[0][1]
	for i in PLACES.size() - 1:
		if at.z >= PLACES[i + 1][0]:
			return lerpf(PLACES[i + 1][1], PLACES[i][1], inverse_lerp(PLACES[i + 1][0], PLACES[i][0], at.z))
	return clampf(skin(at.z, 0.0).y - NOSE_FLOOR - 0.22, 1.0, CrewMember.EYE)


## Out of the well at its back end.
func step_up(at: Vector3, wish: Vector3) -> Vector3:
	return SEAT_EXIT if at.y < -0.5 and at.z > -8.18 and at.z < WELL_BACK and wish.z > 0.25 else Vector3.INF


func crawl_end(at: Vector3) -> Vector3:
	if at.z > 0.0 and at.z < FLOOR_BACK + 0.38:
		return passages[1].near + Vector3(0, 0.03, 0)
	return Vector3.INF


func _ready() -> void:
	_add_solids()
	_setup_materials()
	if DisplayServer.get_name() == "headless":        # nothing to see, but the turrets can still be hit
		var targets := B17Guns.new(self)
		add_child(targets)
		targets.build()
		return
	_add_airframe()
	_add_cockpit()
	_add_bomb_bay()
	_add_waist()
	_add_crawlway()
	_add_details()
	var guns := B17Guns.new(self)
	add_child(guns)
	guns.build()
	_nose.build()
	B17Shell.new(self).build()
	B17Passage.new(self).build()
	B17RadioRoom.new(self).build()
	B17Waist.new(self).build()
	B17FlightDeck.new(self).build()
	_kit.finish(self)
	_add_lights()
	_tuck_in(["prop_radio_desk", "canvas", "alloy", "wood", "frame", "b17_deck"])
	_open_to_the_sun()


func is_door(at: Vector3) -> bool:
	return at.y < middle(BAY) and absf(at.z - BAY) < BAY_LONG * 0.5 + 0.06 and absf(atan2(at.x, middle(BAY) - at.y)) < BAY_WIDE + 0.06


# --- the model --------------------------------------------------------------

## The guns stick out of the waist windows.
func is_open_window(at: Vector3) -> bool:
	return at.z > 1.0 and at.z < 2.6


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
			inside.set_shader_parameter("room_paint", B17Shapes.GREEN)
			inside.set_shader_parameter("room", Vector2(RADIO_WALL, WAIST_WALL))
			inside.set_shader_parameter("metal_paint", B17Shapes.METAL)
			inside.set_shader_parameter("metal_from", COCKPIT_WALL)
			inside.set_shader_parameter("rivets", false)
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
		_add_propeller(Vector3(hub[0], hub[1], hub[2] + 0.30), 3.6, 3)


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
		_commit(st, "roof", Materials.painted(B17Shapes.METAL * 0.9, 0.0, 0.60, 0.40))


# --- interior --------------------------------------------------------------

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
		if key == "Floor":
			B17Passage.cut(part, Vector3(-WELL_HALF, -1.0, WELL_FRONT + 8.60), Vector3(WELL_HALF, 0.03, 1.0))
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


## The racks on both sides of the catwalk, and the doors below.
func _add_bomb_bay() -> void:
	for side: float in [-1.0, 1.0]:
		var door := _prop("b17_bay_door_left" if side < 0.0 else "b17_bay_door_right", Vector3(0.87 * side, -0.91, BAY))
		for part: MeshInstance3D in door.find_children("*", "MeshInstance3D", true, false):
			part.layers = OUTSIDE_LAYER
		door.visible = false
		_bay_doors.append([door, side])
		_prop("b17_bomb_rack", Vector3(0.45 * side, FLOOR, BAY), Basis(Vector3.UP, 0.0 if side > 0.0 else PI))


func _add_waist() -> void:
	for side: float in [-1.0, 1.0]:
		# A .50 caliber gun on a post at each window.
		_add_window_gun("left_gun" if side < 0.0 else "right_gun", Vector3((_half_width(FLOOR, WAIST_GUN.z) - 0.13) * side, FLOOR, WAIST_GUN.z))


## The open boxes under the guns in the sides of the nose. A PC without a screen does
## not build the nose, so this is written down.
func cheek_box(side: float) -> Vector3:
	return CHEEK_BOXES[0 if side < 0.0 else 1]


## Whether their belts are still there.
func show_cheek_belt(right: bool, on: bool) -> void:
	if _nose.belts.size() == 2:
		_nose.belts[int(right)].visible = on


## The way back to the tail: a plank through the empty body.
func _add_crawlway() -> void:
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


## How wide the inside is at this height.
func _half_width(y: float, z: float) -> float:
	var out := 2.0
	for degrees in range(60, 180):
		var a := skin(z, deg_to_rad(degrees), 0.02)
		if a.y <= y:
			out = a.x
			break
	return out


## Pipes, cables and gear, all placed against the skin.
func _add_details() -> void:
	_add_first_aid(Vector3(-0.66, 0.62, WAIST_WALL + 0.045), 0.0)
	_add_first_aid(Vector3(0.62, 0.95, COCKPIT_WALL - 0.045), PI)
	_kit.pill("canvas", Vector3(-0.55, FLOOR + 0.16, 3.30), Vector3(-0.55, FLOOR + 0.16, 3.60), 0.15)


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
	probe.ambient_color_energy = 1.0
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
	_solid(body, Vector3(0, (DECK + FLOOR) * 0.5, (RAMP_FRONT + WELL_BACK) * 0.5), Vector3(2.6, DECK - FLOOR, RAMP_FRONT - WELL_BACK))
	# The pilots' deck round the well, and what keeps people from falling into it.
	for side: float in [-1.0, 1.0]:
		_solid(body, Vector3((WELL_HALF + 0.55) * side, DECK - 0.055, (WELL_BACK - 9.45) * 0.5), Vector3(1.10, 0.11, 9.45 + WELL_BACK))
		_solid(body, Vector3(0.75 * side, -0.55, (WELL_BACK + WELL_RISE) * 0.5), Vector3(0.90, 0.90, WELL_BACK - WELL_RISE))
		_solid(body, Vector3((WELL_HALF + 0.02) * side, DECK + 0.95, -8.03), Vector3(0.04, 1.9, 0.52))
	_solid(body, Vector3(0, DECK + 0.95, WELL_BACK - 0.22), Vector3(0.43, 1.9, 0.04))
	_solid(body, Vector3(0, DECK - 0.055, (WELL_FRONT - 9.45) * 0.5), Vector3(WELL_HALF * 2.0, 0.11, 9.45 + WELL_FRONT))
	_solid(body, Vector3(0, WELL_FLOOR - 0.10, (WELL_BACK + WELL_RISE) * 0.5), Vector3(1.4, 0.20, WELL_BACK - WELL_RISE + 0.02))
	_solid(body, Vector3(0, WELL_FLOOR + 0.4, WELL_BACK + 0.02), Vector3(1.4, 0.85, 0.04))
	var climb_ := atan2(NOSE_FLOOR - WELL_FLOOR, WELL_RISE + 9.72)
	var steep := Basis(Vector3.RIGHT, climb_)
	_solid(body, Vector3(0, (NOSE_FLOOR + WELL_FLOOR) * 0.5, (WELL_RISE - 9.72) * 0.5) - steep.y * 0.10, Vector3(1.6, 0.20, Vector2(NOSE_FLOOR - WELL_FLOOR, WELL_RISE + 9.72).length() + 0.02), steep)
	_solid(body, Vector3(-0.75, -0.40, -9.53), Vector3(0.90, 1.2, 0.48))
	_solid(body, Vector3(1.12, -0.40, -9.53), Vector3(0.90, 1.2, 0.48))
	var run := RAMP_BACK - RAMP_FRONT
	var rise := DECK - FLOOR
	var slope := atan2(rise, run)
	var length := sqrt(run * run + rise * rise)
	var turn := Basis(Vector3.RIGHT, slope)
	var top := Vector3(0, (FLOOR + DECK) * 0.5, (RAMP_BACK + RAMP_FRONT) * 0.5)
	_solid(body, top - turn.y * 0.10, Vector3(0.80, 0.20, length), turn)
	var bay := (COCKPIT_WALL + RADIO_WALL) * 0.5
	for side: float in [-1.0, 1.0]:
		_solid(body, Vector3((WALL + 0.25) * side, 0.8, -3.0), Vector3(0.5, 4.0, 13.4))
		_solid(body, Vector3((WALL_BACK + 0.25) * side, 0.8, 3.0), Vector3(0.5, 4.0, 2.6))
		for z: float in [COCKPIT_WALL, RADIO_WALL, WAIST_WALL]:
			_solid(body, Vector3(0.92 * side, 0.5, z), Vector3(1.0, 3.0, 0.08))
		_solid(body, Vector3(0.96 * side, 0.5, bay), Vector3(1.04, 3.0, 2.4))         # bomb racks
		_solid(body, Vector3(0.44 * side, 0.6, PILOT_SEAT.z), Vector3(0.46, 1.6, 0.62))
		_solid(body, Vector3(0.66 * side, FLOOR + 0.19, 0.85), Vector3(0.27, 0.38, 0.50))
	for one: Array in B17RadioRoom.SOLIDS + B17Waist.SOLIDS:
		_solid(body, one[0], one[1])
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
	_solid(body, Vector3(0, NOSE_FLOOR - 0.25, -10.66), Vector3(2.0, 0.5, 1.88))
	_solid(body, Vector3(-0.58, 0.5, -10.6), Vector3(0.60, 2.4, 2.0))
	_solid(body, Vector3(0.58, 0.5, -10.92), Vector3(0.60, 2.4, 1.36))
	_solid(body, Vector3(0.98, 0.5, -10.0), Vector3(0.60, 2.4, 0.60))
	_solid(body, Vector3(-0.62, 0.5, B17Nose.WALL), Vector3(1.35, 2.4, 0.06))      # the wall with the doorway
	_solid(body, Vector3(1.20, 0.5, B17Nose.WALL), Vector3(1.20, 2.4, 0.06))
	_solid(body, Vector3(0, 0.1, -11.35), Vector3(2.0, 1.6, 0.3))
	_solid(body, Vector3(0, 1.5, COCKPIT_FRONT - 0.15), Vector3(2.6, 2.9, 0.3))
	_solid(body, Vector3(0, 0.5, -9.17), Vector3(0.28, 0.9, 0.36))


func is_outside(at: Vector3) -> bool:
	if at.z > FLOOR_BACK + 0.1:
		return absf(at.x) > 0.35 or at.z > 10.9 or at.y > 0.3 or at.y < _crawlway(at.z) - 0.6
	if at.z < -9.6:
		return absf(at.x) > 0.7 or at.z < -11.2 or at.y > 0.3 or at.y < NOSE_FLOOR - 0.2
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
	_steps[0].visible = not looks.has("top")
	_steps[1].visible = looks.has("top")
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
	var bend := Vector3(-0.7, 0.0, -1.0)
	bend = (bend - span.normalized() * bend.dot(span.normalized())).normalized()
	var elbow := SIGHT_SOCKET + span.normalized() * along + bend * sqrt(maxf(SIGHT_ARM[0] * SIGHT_ARM[0] - along * along, 0.0))
	sight.arms[0].transform = Transform3D(MeshKit.aim((elbow - SIGHT_SOCKET).normalized()), SIGHT_SOCKET)
	sight.arms[1].transform = Transform3D(MeshKit.aim((foot - elbow).normalized()), elbow)
	# The tail guns' other half, inside with the gunner.
	_pivots.tail.inside.basis = Basis.from_euler(Vector3(_aimed("tail").y, _aimed("tail").x, 0))
