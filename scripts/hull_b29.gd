class_name HullB29
extends Hull
## The B-29. Two cabins, joined by a crawl tunnel over the bomb bays, and the
## tail gunner's place at the end of a crawlway through the empty rear body. Nobody
## holds a gun: every gunner looks through a sight, the side gunners out of a clear
## blister, and the turrets outside turn to follow them.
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
const ASTRODOME := -8.70       # the navigator's dome, over the front of the tunnel
const HOOPS_FROM := -8.35      # where the tunnel's cloth begins
const HOOPS := 0.47
const TUNNEL_LAMPS := [-7.0, -4.3, -1.6]
const DOME := 1.47             # the top gunner's place along the plane
const BLISTER := Vector3(1.40, 0.11, 1.75)
const BLISTER_WIDE := 0.392    # from its middle to its edge
const BLISTER_DEEP := 0.265    # how far it bulges out of the skin
const SIDE_SIGHT := 0.86       # how big the sight in it is
const SIDE_HINGE := Vector3(1.265, BLISTER.y - SightingStation.RISE * SIDE_SIGHT, BLISTER.z)
## The face of the switch box between the blisters, which looks back and up.
const SWITCH_BOX := Transform3D(Basis(Vector3(1, 0, 0), Vector3(0, 0.8910065, -0.4539905), Vector3(0, 0.4539905, 0.8910065)), Vector3(0.0, -0.480, 2.190))
const TAIL_WALL := 12.35       # the tail gunner's room is behind this
const TAIL_END := 13.32        # as far back as you can crawl
const TAIL_FLOOR := -0.12
const TAIL_SIGHT := Vector3(0, 0.87, 14.30)   # the glass of the tail gunner's sight
const NOSE_SIGHT := Vector3(0, 0.20, -13.98)  # the hinge of the bombardier's
const BAYS := [-7.55, -1.35]   # the middle of each bomb bay
const BAY_LONG := 2.9
const WALK := -1.02            # the catwalk through the bomb bays
const WALK_WIDE := 0.18        # half its width
const RACKS := 0.46            # the racks and rails keep you from going further out
const WING := [-6.06, -2.84]   # the wing goes through the body here, just above the catwalk
const FIGHTER_WIDE := 0.76     # the same for the rear bay with the Goblin in it, to clear its wings and fins
const BAY_WIDE := 0.52         # how far round the belly each door reaches, in radians
## How round a turret's dome is, out to its edge and up to its top. 2 is a ball.
const DOME_BEND := Vector2(2.5, 1.9)
const SLOT := 0.050            # half the width of the openings for the guns
const JACKET := 0.33           # the barrels' jackets start this far from the hinge

## The round holes in the two instrument panels: across, up, what it shows.
const DIALS := [
	[-1.043, 0.095, ""], [-0.928, 0.097, "climb"], [-0.817, 0.090, "speed"], [-0.704, 0.092, "altitude"], [-0.592, 0.088, ""], [-0.482, 0.084, "throttle"],
	[-0.899, -0.032, "heading"], [-0.667, -0.011, "horizon"], [-0.526, -0.014, ""], [-0.419, -0.017, "throttle"], [-0.545, -0.111, ""],
	[0.480, 0.084, "throttle"], [0.591, 0.089, "speed"], [0.702, 0.092, "horizon"], [0.815, 0.090, "altitude"], [0.927, 0.098, "heading"], [0.418, -0.017, ""],
]

var _wells: MeshInstance3D     # black, behind the wheel doors
var _gear: Dictionary = {}     # part of the landing gear -> its pivot
var ways: Array[Node3D] = []   # the round doors to the bomb bays, front and back
var _bay_floor: StaticBody3D   # the closed bomb bay doors, as far as feet are concerned
var _held := true
var _front_walk: StaticBody3D  # the catwalk and racks in the front bay
var carrying := false          # a Goblin in the rear bay
var _front_racks: Node3D
var _back_racks: Node3D
var _back_walk: StaticBody3D
var _barrier: StaticBody3D     # keeps people from crawling onto the Goblin
var _hook: Node3D              # holds a Pumpkin instead
var _levers: Dictionary = {}   # turret -> its switch on the box between the blisters
var _chair: Node3D             # the top gunner's seat, which turns with them


func _init() -> void:
	bays.assign(BAYS)
	bay_space = Vector4(0.52, -1.42, 0.72, BAY_LONG)
	title = "b29"
	shape_file = "b29_shape"
	spawn = Vector3(0.0, FLOOR + 0.03, -9.75)
	lowest = AFT
	menu_distance = 37.0
	var aisle := Vector3(0.0, FLOOR + 0.03, -12.35)
	stations = {
		"pilot": {"label": "pilot", "seat": Vector3(-0.70, -1.02, -12.60), "exit": aisle},
		"bombardier": {"label": "bombardier", "seat": Vector3(0.0, -1.13, -13.62), "exit": Vector3(0.0, FLOOR + 0.03, -13.05),
			"turns": 1.05, "up": 0.60, "down": -0.80, "round": true, "turrets": ["lower_front", "upper_front"],
			"around": NOSE_SIGHT, "behind": Vector3(0, SightingStation.RISE * 0.90, 0.33)},
		"navigator": {"label": "navigator", "seat": Vector3(-0.78, FLOOR, -10.75), "exit": Vector3(0.0, FLOOR + 0.03, -10.60), "turns": 1.9},
		"engineer": {"mends": true, "label": "flight engineer", "seat": Vector3(0.80, FLOOR - 0.05, -11.72), "exit": Vector3(0.10, FLOOR + 0.03, -11.60),
			"face": PI, "turns": 1.9},
		"top": {"label": "top gunner", "seat": Vector3(0.0, -0.13, DOME), "spot": Vector3(0.0, 0.42, DOME), "exit": Vector3(0.40, AFT + 0.03, DOME - 0.35),
			"face": PI, "turns": INF, "up": 1.35, "down": -0.02, "swivel": true, "turrets": ["upper_back", "upper_front"],
			"around": Vector3(0.0, 1.29, DOME), "out": Vector3(0, -SightingStation.RISE * 0.66, -0.25), "behind": Vector3(0, SightingStation.RISE * 0.66, 0.25)},
		"tail": {"label": "tail gunner", "seat": Vector3(0.0, TAIL_SIGHT.y - EYE_SEATED, 14.05), "exit": Vector3(0.0, _crawlway(13.0) + 0.03, 13.0),
			"face": PI, "turns": 0.70, "up": 0.42, "down": -0.42, "round": true, "cramped": true, "turrets": ["tail"],
			"around": TAIL_SIGHT - Vector3(0, SightingStation.RISE * 0.80, 0), "behind": Vector3(0, SightingStation.RISE * 0.80, 0.28)},
		"left": {"label": "left gunner", "seat": Vector3(-0.84, -1.12, BLISTER.z), "exit": Vector3(-0.40, AFT + 0.03, BLISTER.z + 0.34),
			"face": PI * 0.5, "turns": 1.20, "up": 0.95, "down": -1.10, "round": true, "tucked": true, "turrets": ["lower_back", "lower_front", "tail"],
			"around": SIDE_HINGE * Vector3(-1, 1, 1), "behind": Vector3(0, SightingStation.RISE * SIDE_SIGHT, 0.31)},
		"right": {"label": "right gunner", "seat": Vector3(0.84, -1.12, BLISTER.z), "exit": Vector3(0.40, AFT + 0.03, BLISTER.z + 0.34),
			"face": -PI * 0.5, "turns": 1.20, "up": 0.95, "down": -1.10, "round": true, "tucked": true, "turrets": ["lower_back", "lower_front", "tail"],
			"around": SIDE_HINGE, "behind": Vector3(0, SightingStation.RISE * SIDE_SIGHT, 0.31)},
		"radio": {"label": "radio operator", "seat": Vector3(0.92, FLOOR, -10.05), "exit": Vector3(0.05, FLOOR + 0.03, -9.95), "face": PI, "turns": 1.9},
	}
	# Who gets each turret follows the diagram in the plane's maintenance manual. The
	# bombardier comes first on both front ones, with the top gunner next on the upper
	# and the blister gunners on the lower. The blisters come first on the rear belly
	# and after the tail gunner on the tail. Only the top gunner has the rear top one.
	# Between the blisters a switch box decides, see TurretSwitches.
	# dome is how tall each one is, wide is half its width, and low is where its
	# edge is, measured outward from the point the guns turn around.
	turrets = {
		"upper_front": {"name": "front top turret", "order": ["bombardier", "top"], "at": Vector3(0, 1.37, -10.65), "rest": 0.0, "up": true, "long": 1.36, "apart": 0.24, "dome": 0.34, "wide": 0.61, "low": -0.125},
		"lower_front": {"name": "front belly turret", "order": ["bombardier", "left", "right"], "at": Vector3(0, -1.79, -10.50), "rest": 0.0, "up": false, "long": 1.28, "apart": 0.24, "dome": 0.30, "wide": 0.60, "low": -0.090},
		"upper_back": {"name": "rear top turret", "at": Vector3(0, 1.35, 3.17), "rest": PI, "up": true, "long": 1.32, "apart": 0.24, "dome": 0.30, "wide": 0.60, "low": -0.095},
		"lower_back": {"name": "rear belly turret", "order": ["left", "right"], "at": Vector3(0, -0.755, 8.90), "rest": PI, "up": false, "long": 1.28, "apart": 0.24, "dome": 0.30, "wide": 0.60, "low": -0.100},
		"tail": {"name": "tail guns", "order": ["tail", "left", "right"], "at": Vector3(0, 0.47, 14.80), "rest": PI, "up": true, "long": 1.10, "apart": 0.22, "turns": 0.70, "tilts": 0.50, "dome": 0.145, "wide": 0.24, "low": 0.0},
	}
	first = {"lower_front": "right", "lower_back": "left", "tail": "left"}
	keep_off = [AABB(Vector3(-0.44, 1.0, DOME - 0.44), Vector3(0.88, 0.63, 0.88)), AABB(Vector3(-0.22, 1.0, -8.92), Vector3(0.44, 0.42, 0.44))]
	gun_spots = [[Vector3(0, 1.25, DOME), Vector3.UP], [BLISTER, Vector3.RIGHT], [BLISTER * Vector3(-1, 1, 1), Vector3.LEFT], [Vector3(0, 0.75, 14.2), Vector3.BACK]]
	hit_boxes = [
		{"part": "body", "box": AABB(Vector3(-1.2, -1.45, -14.6), Vector3(2.4, 2.55, 20.6))},
		{"part": "body", "box": AABB(Vector3(-0.85, -0.45, 6.0), Vector3(1.7, 1.7, 9.0))},
		{"part": "wing", "box": AABB(Vector3(-9.0, -0.35, -5.9), Vector3(18.0, 0.7, 4.6))},
		{"part": "wing", "box": AABB(Vector3(-21.4, 0.55, -5.0), Vector3(12.4, 0.6, 3.2))},
		{"part": "wing", "box": AABB(Vector3(9.0, 0.55, -5.0), Vector3(12.4, 0.6, 3.2))},
		{"part": "tail", "box": AABB(Vector3(-0.18, 1.2, 10.2), Vector3(0.36, 5.0, 4.0))},
		{"part": "tail", "box": AABB(Vector3(-6.5, 0.85, 10.9), Vector3(13.0, 0.25, 2.4))},
	]
	_engine_boxes(Vector3(1.5, 1.6, 4.4))
	var front := Vector3(0.0, FLOOR, FRONT_WALL - 0.45)
	var back := Vector3(0.0, AFT, AFT_WALL + 0.42)
	var tail_door := Vector3(0.0, AFT, BACK_WALL - 0.45)
	passages = [
		{"near": front, "to": Vector3(0.0, TUNNEL_FLOOR + 0.02, FRONT_WALL + 0.30), "face": PI, "spot": Vector3(0.0, TUNNEL, FRONT_WALL), "label": "Climb into the tunnel to the gunners", "name": "Tunnel to the gunners"},
		{"near": back, "to": Vector3(0.0, TUNNEL_FLOOR + 0.02, AFT_WALL - 0.30), "face": 0.0, "spot": Vector3(0.0, TUNNEL, AFT_WALL), "label": "Climb into the tunnel to the cockpit", "name": "Tunnel to the cockpit"},
		{"near": tail_door, "to": Vector3(0.0, _crawlway(BACK_WALL + 0.45) + 0.02, BACK_WALL + 0.45), "face": PI, "spot": Vector3(0.0, AFT + 0.80, BACK_WALL), "label": "Crawl to the tail", "name": "Crawlway to the tail"},
	]
	for which in 2:
		var into := 1.0 if which == 0 else -1.0        # the way into the bay
		var wall := FRONT_WALL if which == 0 else AFT_WALL
		var door := Vector3(0.0, (FLOOR if which == 0 else AFT) + B29Shell.LOW, wall)
		doorways.append({"near": front if which == 0 else back, "inside": Vector3(0.0, WALK + 0.02, wall + 0.42 * into), "window": door,
			"edge": door + Vector3(0.34 * into, 0.0, 0.0), "aside": door + Vector3(-0.52 * into, 0.10, -0.55 * into),
			"eye": door + Vector3(0.0, 0.0, -0.150 * into), "face": PI if which == 0 else 0.0, "room": "Front cabin" if which == 0 else "Gunners' cabin"})
	crew_seats = ["pilot", "top", "bombardier", "tail", "left", "right", "engineer", "radio", "navigator"]
	var up := Vector3(0, 0.02, 0)
	walkway = [
		{"at": Vector3(0.0, FLOOR + 0.03, -13.05)}, {"at": front}, {"at": Vector3(0.0, TUNNEL_FLOOR, FRONT_WALL + 0.30) + up, "climb": true},
		{"at": Vector3(0.0, TUNNEL_FLOOR, AFT_WALL - 0.30) + up}, {"at": back, "climb": true}, {"at": Vector3(0.45, AFT, 1.15)},
		{"at": Vector3(0.42, AFT, 2.2)}, {"at": tail_door}, {"at": Vector3(0.0, _crawlway(BACK_WALL + 0.45), BACK_WALL + 0.45) + up, "climb": true},
		{"at": Vector3(0.0, _crawlway(13.0), 13.0) + up},
	]
	path = [
		{"at": Vector3(0.0, FLOOR, -12.3)}, {"at": front, "use": true}, {"at": Vector3(0.0, TUNNEL, AFT_WALL + 0.9)},
		{"at": Vector3(0.45, AFT, 1.15)}, {"at": Vector3(0.42, AFT, 2.2)}, {"at": tail_door, "use": true},
		{"at": Vector3(0.0, _crawlway(12.9), 12.9), "turn": true}, {"at": tail_door},
		{"at": Vector3(0.42, AFT, 2.2)}, {"at": Vector3(0.45, AFT, 1.15)}, {"at": back, "use": true}, {"at": Vector3(0.0, TUNNEL, FRONT_WALL - 0.9)},
	]


func _ready() -> void:
	_add_solids()
	_setup_materials()
	if DisplayServer.get_name() == "headless":        # nothing to see, but the turrets can still be hit
		_add_airframe()
		for side: float in [-1.0, 1.0]:
			_add_blister(side)
		return
	(_kit.look("frame") as ShaderMaterial).set_shader_parameter("metal_outside", true)
	_kit.material("leather", Materials.painted(Color(0.21, 0.165, 0.125), 0.0, 0.0, 0.66))
	_kit.material("quilt", Materials.painted(Color(0.40, 0.43, 0.31), 0.0, 0.0, 0.95))
	_add_airframe()
	_add_cockpit()
	B29Shell.new(self).build()
	B29Front.new(self).build()
	B29Bays.new(self).build()
	_front_racks = B29Bays.new(self).build_front()
	_back_racks = B29Bays.new(self).build_back()
	_hook = B29Bays.new(self).build_hook()
	_clear_front_bay()
	var cabin := B29Gunners.new(self)
	_chair = cabin.build()
	_levers = cabin.levers
	throw_switches(true)
	B29Rear.new(self).build()
	_add_tail()
	_add_tunnel()
	_add_bomb_bays()
	_add_crew_places()
	_add_gunners()
	_add_details()
	_kit.finish(self)
	_add_lights()
	_tuck_in(["prop_crew_bunk", "olive", "wood", "alloy", "b29_cockpit", "gunners_cabin", "front_cabin"])
	_open_to_the_sun()


func switch_at(turret: String) -> Vector3:
	return SWITCH_BOX * Vector3(0, 0.072 - first.keys().find(turret) * 0.062, 0.0)


## To the left blister or to the right one.
func throw_switches(at_once := false) -> void:
	for turret: String in _levers:
		var lever: Node3D = _levers[turret]
		var turn := -0.42 if first[turret] == "left" else 0.42
		if at_once:
			lever.rotation.y = turn
		else:
			create_tween().tween_property(lever, "rotation:y", turn, 0.07)


## A Pumpkin takes up the front bay, so its racks and catwalk are out.
func one_big() -> bool:
	return _kind >= 0 and Bombs.KINDS[_kind].has("alone")


func load_bombs(kind: int) -> void:
	super(kind)
	_clear_front_bay()


## The rear bay without its racks, catwalk and doors, and a seat in the fighter.
func carry_fighter(yes: bool) -> void:
	carrying = yes
	if yes:
		stations[Goblin.SEAT] = {"label": "Goblin pilot", "ask": "Climb down into the Goblin", "seat": Vector3(0.0, -1.95, -2.05), "door": doorways[1].near, "spot": doorways[1].aside, "exit": doorways[1].near + Vector3(0, 0.03, 0),
			"face": 0.0, "turns": 2.3, "up": 1.2, "down": -0.9, "hidden": true}
	else:
		stations.erase(Goblin.SEAT)
	for walk: Array in [[_back_walk, yes], [_barrier, not yes]]:
		if walk[0]:
			for shape_: CollisionShape3D in walk[0].get_children():
				shape_.set_deferred("disabled", walk[1])
	if _back_racks:
		_back_racks.visible = not yes
	for look in _bay_looks:
		look.set_shader_parameter("rear_wide", FIGHTER_WIDE if yes else BAY_WIDE)
	show_doors(0.0)


func show_doors(open: float) -> void:
	super(open)
	if not carrying:
		return
	for look in _bay_looks:
		look.set_shader_parameter("bay_open", true)
	for door in _bay_doors:
		door[0].visible = absf(door[0].position.z - BAYS[1]) > 1.0


func _clear_front_bay() -> void:
	if _front_walk:
		for shape_: CollisionShape3D in _front_walk.get_children():
			shape_.set_deferred("disabled", one_big())
	if _front_racks:
		_front_racks.visible = not one_big()
	if _hook:
		_hook.visible = one_big()


## In the bomb bays, under the tunnel. Under the wing there is only room to crawl.
func stoop(at: Vector3) -> float:
	if at.y > TUNNEL_FLOOR - 0.15 or at.y < WALK - 1.0 or at.z < FRONT_WALL + 0.03 or at.z > AFT_WALL - 0.03:
		return 0.0
	return lerpf(0.33, 1.08, smoothstep(0.16, 0.55, maxf(WING[0] - at.z, at.z - WING[1])))


func step_up(at: Vector3, wish: Vector3) -> Vector3:
	if one_big() and at.z < WING[0]:
		return Vector3(0.0, WALK + 0.02, WING[0] + 0.15) if at.z > WING[0] - 0.20 and wish.z > 0.25 else Vector3.INF
	if at.y > WALK - 0.10 or absf(at.x) < WALK_WIDE or wish.x * signf(at.x) > -0.25 or stoop(at) == 0.0:
		return Vector3.INF
	return Vector3(0.10 * signf(at.x), WALK + 0.02, at.z)


func overboard(at: Vector3) -> bool:
	return at.y < WALK - 1.0


func hold_floor(yes: bool) -> void:
	if yes == _held:
		return
	_held = yes
	for shape_: CollisionShape3D in _bay_floor.get_children():
		shape_.set_deferred("disabled", not yes)


func swing(which: int, turn: float) -> void:
	if which < ways.size():
		ways[which].basis = Basis(Vector3.UP, turn + PI * which)


## The plank through the rear body climbs, because the belly does.
static func _crawlway(z: float) -> float:
	return lerpf(-0.56, TAIL_FLOOR, (z - BACK_WALL) / (TAIL_WALL - BACK_WALL))


func is_crawl(at: Vector3) -> bool:
	return at.z > BACK_WALL + 0.10 or at.y > TUNNEL_FLOOR - 0.15 and at.z > FRONT_WALL - 0.10 and at.z < AFT_WALL + 0.10


func crawl_end(at: Vector3) -> Vector3:
	if at.z > BACK_WALL:
		return passages[2].near + Vector3(0, 0.03, 0) if at.z < BACK_WALL + 0.36 else Vector3.INF
	if at.y < TUNNEL_FLOOR - 0.15:
		return Vector3.INF
	if at.z < FRONT_WALL + 0.12:
		return passages[0].near + Vector3(0, 0.03, 0)
	if at.z > AFT_WALL - 0.12:
		return passages[1].near + Vector3(0, 0.03, 0)
	return Vector3.INF


func is_outside(at: Vector3) -> bool:
	if at.z > BACK_WALL:
		return absf(at.x) > 0.35 or at.z > 14.2 or at.y > 0.3 or at.y < _crawlway(at.z) - 0.6
	return absf(at.x) > 1.15 or at.z < -13.9 or at.y > 0.6


func is_door(at: Vector3) -> bool:
	return at.y < -0.8 and BAYS.any(func(bay: float) -> bool: return absf(at.z - bay) < BAY_LONG * 0.5 + 0.06) and absf(atan2(at.x, middle(at.z) - at.y)) < (FIGHTER_WIDE if carrying and at.z > -4.5 else BAY_WIDE) + 0.06


# --- the model --------------------------------------------------------------

func _add_airframe() -> void:
	var inside: ShaderMaterial
	var plane := Models.make("b29")
	add_child(plane)
	for part: MeshInstance3D in plane.find_children("*", "MeshInstance3D", true, false):
		part.layers = OUTSIDE_LAYER
		var look := part.mesh.surface_get_material(0).resource_name
		if look == "b29_dome":
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if look.begins_with("b29_skin_"):
			inside = Materials.painted(INTERIOR_PAINT, 0.22, 0.12, 0.58)
			inside.shader = preload("res://shaders/hull_inside.gdshader")
			inside.set_shader_parameter("glass_map", Models.texture("b29_cut"))
			inside.set_shader_parameter("tail_map", Models.texture("b29_tail_cut"))
			inside.set_shader_parameter("cut_by_place", true)
			inside.set_shader_parameter("quilted", Vector4(COCKPIT_BACK, FRONT_WALL, AFT_WALL, BACK_WALL))
			inside.set_shader_parameter("quilted_tail", Vector2(TAIL_WALL, 14.9))
			_second_look(part, inside, 1)
			_bay_looks.append(inside)
			_bay_looks.append(Models.material(look) as ShaderMaterial)
		if look in ["b29_top", "b29_bottom"]:
			_clear_body(part)
		if look == "b29_parts":
			var skin_ := part.get_active_material(0)
			part.mesh = B29Engine.strip(part.mesh, shape().engines)
			part.set_surface_override_material(0, skin_)
			_split_wells(part)
		if look.begins_with("gear_"):
			_hang_gear(part, look)
	_add_lining(inside, BACK_WALL, 14.78)
	# The skin is made of panels with hairline gaps, and daylight came in there.
	_add_lining(inside, COCKPIT_BACK, AFT_WALL, [[Vector3(0, 1.20, ASTRODOME), 0.30]])
	_add_lining(inside, AFT_WALL, BACK_WALL, [[Vector3(0, 1.15, DOME), 0.55], [BLISTER, 0.62], [BLISTER * Vector3(-1, 1, 1), 0.62]])
	for key: String in ["upper_front", "lower_front", "upper_back", "lower_back", "tail"]:
		_add_dome(key)
		_add_turret_guns(key)
		if key != "tail":
			_add_fairing(key)
	for hub: Array in shape().engines:
		_add_propeller(B29Engine.center(hub), 5.1, 4)
		B29Engine.add(self, hub, OUTSIDE_LAYER)


## The model's wing carries on straight through the body, where the bombs hang.
## This leaves out what nobody can see from outside.
func _clear_body(part: MeshInstance3D) -> void:
	var place := part.transform
	var above := part.get_parent()
	while above is Node3D and above != self:
		place = above.transform * place
		above = above.get_parent()
	var within := func(p: Vector3) -> bool:
		if p.z < FRONT_WALL or p.z > AFT_WALL:
			return false
		var center := middle(p.z)
		var out := Vector2(p.x, p.y - center)
		var edge := skin(p.z, atan2(out.x, out.y), 0.010)
		return out.length() < Vector2(edge.x, edge.y - center).length()
	var arrays := part.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var spots: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var corners: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var keep := PackedInt32Array()
	var todo: Array[PackedInt32Array] = []      # three corners, and how often it was cut
	for i in range(0, corners.size(), 3):
		todo.append(PackedInt32Array([corners[i], corners[i + 1], corners[i + 2], 0]))
	while not todo.is_empty():
		var t: PackedInt32Array = todo.pop_back()
		var hidden := 0
		for k in 3:
			hidden += 1 if within.call(place * points[t[k]]) else 0
		if hidden == 3 or hidden > 0 and t[3] == 6:
			continue
		if hidden == 0:
			keep.append_array(t.slice(0, 3))
			continue
		# It goes through the wall, so cut it in four and look again.
		var m := points.size()
		for k in 3:
			var a := t[k]
			var b := t[(k + 1) % 3]
			points.append((points[a] + points[b]) * 0.5)
			normals.append((normals[a] + normals[b]).normalized())
			spots.append((spots[a] + spots[b]) * 0.5)
		for piece: Array in [[t[0], m, m + 2], [m, t[1], m + 1], [m + 2, m + 1, t[2]], [m, m + 1, m + 2]]:
			todo.append(PackedInt32Array([piece[0], piece[1], piece[2], t[3] + 1]))
	arrays = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = spots
	arrays[Mesh.ARRAY_INDEX] = keep
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, part.mesh.surface_get_material(0))
	part.mesh = mesh


## The tailplane runs through the body, so it gets a casing.
func _add_tailplane_box() -> void:
	const LOW := 0.735
	const FROM := 9.75
	const TO := 13.56
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var edge := func(z: float) -> float:
		for degrees in range(20, 130):
			var p := skin(z, deg_to_rad(degrees), 0.01)
			if p.y < LOW:
				return p.x
		return 0.3
	var z := FROM
	while z < TO - 0.01:
		var next := minf(z + 0.2, TO)
		var a: float = edge.call(z)
		var b: float = edge.call(next)
		for p: Vector3 in [Vector3(-a, LOW, z), Vector3(b, LOW, next), Vector3(a, LOW, z), Vector3(-a, LOW, z), Vector3(-b, LOW, next), Vector3(b, LOW, next)]:
			st.set_normal(Vector3.DOWN)
			st.set_uv(Vector2(p.x, p.z))
			st.add_vertex(p)
		z = next
	for end: float in [FROM, TO]:
		var face := Vector3(0, 0, -1.0 if end == FROM else 1.0)
		var wide: float = edge.call(end)
		for i in 24:
			var x0 := lerpf(-wide, wide, i / 24.0)
			var x1 := lerpf(-wide, wide, (i + 1) / 24.0)
			var top0 := _to_skin(Vector3(x0, LOW, end), 0.0, end)
			var top1 := _to_skin(Vector3(x1, LOW, end), 0.0, end)
			var low0 := Vector3(x0, LOW, end)
			var low1 := Vector3(x1, LOW, end)
			for p: Vector3 in [low0, top1, top0, low0, low1, top1] if end == FROM else [low0, top0, top1, low0, top1, low1]:
				st.set_normal(face)
				st.set_uv(Vector2(p.x, p.y))
				st.add_vertex(p)
		_kit.box("frame", Vector3(0, LOW, end), Vector3(wide * 2.0, 0.035, 0.035))
	_commit(st, "tailplane_box", Materials.painted(INTERIOR_PAINT, 0.22, 0.12, 0.58, true))
	for along: float in [10.7, 11.65, 12.9]:
		_kit.box("frame", Vector3(0, LOW - 0.012, along), Vector3(edge.call(along) * 2.0, 0.03, 0.05))


## Bare metal with rivets, for domes and the rings around them.
func _turret_metal(settings: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/turret.gdshader")
	m.set_shader_parameter("grime", Materials.noise())
	for key: String in settings:
		m.set_shader_parameter(key, settings[key])
	return m


## A round dome that turns with its guns, open where they rise and dip. The
## tail's is round below as well, like a drum.
func _add_dome(key: String) -> void:
	const AROUND := 80
	const DOWN := 32
	var turret: Dictionary = turrets[key]
	var flip := 1.0 if turret.up else -1.0
	var drum: bool = turret.has("tilts")
	var bend := _dome_bend(key)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in DOWN + 1:
		var t := i / float(DOWN) * (PI if drum else PI * 0.5)
		var out: float = pow(absf(sin(t)), 2.0 / bend.x)
		var up: float = signf(cos(t)) * pow(absf(cos(t)), 2.0 / bend.y)
		for k in AROUND + 1:
			var a := k * TAU / AROUND
			var way := Vector3(sin(a), 0, cos(a))
			var slope := Vector3(way.x * pow(out, bend.x - 1.0) / turret.wide, signf(up) * pow(absf(up), bend.y - 1.0) / turret.dome * flip, way.z * pow(out, bend.x - 1.0) / turret.wide)
			st.set_normal(slope.normalized())
			st.add_vertex(way * out * turret.wide + Vector3(0, (turret.low + up * turret.dome) * flip, 0))
	for i in DOWN:
		for k in AROUND:
			var p := i * (AROUND + 1) + k
			var corners := [p, p + 1, p + AROUND + 1, p + 1, p + AROUND + 2, p + AROUND + 1]
			if not turret.up:
				corners.reverse()
			for v: int in corners:
				st.add_index(v)
	var limits := Vector2(-turret.tilts, turret.tilts) if drum else Vector2(0.0, 1.45)
	var node := MeshInstance3D.new()
	node.name = "dome"
	node.mesh = st.commit()
	node.material_override = _turret_metal({"upside": flip, "base": turret.low, "wide": turret.wide, "slot_at": turret.apart * 0.5,
		"slot_wide": SLOT, "slot_from": limits.x, "slot_to": limits.y, "round_ends": drum})
	_pivot(key).base.add_child(node)
	# A rolled edge around each opening, and a dark deck below them.
	var kit := MeshKit.new()
	kit.material("steel", _kit.look("steel"))
	kit.material("rubber", _kit.look("rubber"))
	for side: float in [-0.5, 0.5]:
		var edge := PackedVector3Array()
		for i in 64:
			# Up one side, around the end, and down the other.
			var part := fposmod(i / 16.0, 4.0)
			var turn := part - floorf(part)
			var x := SLOT * [1.0, cos(turn * PI), -1.0, -cos(turn * PI)][int(part)] as float
			var past := SLOT * [0.0, sin(turn * PI), 0.0, -sin(turn * PI)][int(part)] as float
			var angle: float = [lerpf(limits.x, limits.y, turn), limits.y, lerpf(limits.y, limits.x, turn), limits.x][int(part)]
			edge.append(_on_dome(key, side * turret.apart + x, angle, past))
		kit.hose("steel", edge, 0.0055, 8, true)
	if drum:
		kit.box("rubber", Vector3.ZERO, Vector3(turret.apart - SLOT * 2.0, turret.dome * 1.5, turret.wide * 1.7))
	else:
		kit.tube("rubber", Vector3(0, (turret.low - 0.004) * flip, 0), Vector3(0, (turret.low + 0.004) * flip, 0), turret.wide - 0.006, -1.0, 64)
	kit.finish(_pivot(key).base)


func _dome_bend(key: String) -> Vector2:
	return Vector2(3.2, 3.2) if turrets[key].has("tilts") else DOME_BEND


## Where a line from the guns' hinge leaves the dome. It goes up at some angle,
## shifted sideways by x and forward past the angle by a little.
func _on_dome(key: String, x: float, angle: float, past: float) -> Vector3:
	var turret: Dictionary = turrets[key]
	var bend := _dome_bend(key)
	var near := 0.0
	var far := 1.0
	var p := Vector3.ZERO
	for step in 20:
		var mid := (near + far) * 0.5
		var a := angle + asin(clampf(past / maxf(mid, 0.001), -1.0, 1.0))
		p = Vector3(x, sin(a) * mid, -cos(a) * mid)
		var up: float = maxf(p.y - turret.low, 0.0) if not turret.has("tilts") else absf(p.y)
		if pow(Vector2(p.x, p.z).length() / turret.wide, bend.x) + pow(up / turret.dome, bend.y) < 1.0:
			near = mid
		else:
			far = mid
	return p * Vector3(1, 1.0 if turret.up else -1.0, 1)


## The skin straight above or below a point.
func _over(x: float, z: float, up: bool, out := 0.0) -> Vector3:
	var a := asin(clampf(x / 1.4, -1.0, 1.0))
	if not up:
		a = PI - a
	for i in 6:
		a = atan2(x, skin(z, a).y - middle(z))
	return skin(z, a, -out)


## A thin metal ring around something. rows holds circles of equal length, from
## the inner edge to the outer one.
func _add_collar(rows: Array[PackedVector3Array], mat: ShaderMaterial) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var around := rows[0].size()
	for i in rows.size():
		var along := 0.0
		for k in around + 1:
			if k > 0:
				along += rows[-1][k % around].distance_to(rows[-1][k - 1])
			var to_edge := 0.0
			for j in range(i, rows.size() - 1):
				to_edge += rows[j][k % around].distance_to(rows[j + 1][k % around])
			st.set_uv(Vector2(along, to_edge))
			st.add_vertex(rows[i][k % around])
	for i in rows.size() - 1:
		for k in around:
			var p := i * (around + 1) + k
			for v: int in [p, p + 1, p + around + 1, p + 1, p + around + 2, p + around + 1]:
				st.add_index(v)
	st.generate_normals()
	mat.set_shader_parameter("ring", true)
	_commit(st, "collar", mat).layers = OUTSIDE_LAYER


## The round ring a dome sits on is flat, but the body curves away below it.
## This sheet of metal closes the gap.
func _add_fairing(key: String) -> void:
	var turret: Dictionary = turrets[key]
	var flip := 1.0 if turret.up else -1.0
	var edge: float = turret.at.y + turret.low * flip
	var rows: Array[PackedVector3Array] = []
	for i in 12:
		rows.append(PackedVector3Array())
	for k in 96:
		var a := k * TAU / 96.0 * flip
		var way := Vector3(sin(a), 0, cos(a))
		var near: Vector3 = way * (turret.wide + 0.012) + Vector3(0, 0, turret.at.z)
		var drop := absf(edge - _over(near.x, near.z, turret.up).y)
		var reach := 0.055 + drop * 0.75
		rows[0].append(near + Vector3(0, edge - 0.04 * flip, 0))
		for i in 11:
			var t := i / 10.0
			var p := near + way * reach * t
			p.y = lerpf(edge, _over(p.x, p.z, turret.up, 0.004 if i < 10 else 0.001).y, 1.0 - pow(1.0 - t, 2.4))
			rows[i + 1].append(p)
	_add_collar(rows, _turret_metal({"bolts_at": 0.022}))


## The guns inside their dome. Only the barrels show, through the slots.
func _add_turret_guns(key: String) -> void:
	var turret: Dictionary = turrets[key]
	var pivot := _pivot(key)
	for side: float in [-0.5, 0.5]:
		var gun := Node3D.new()
		pivot.guns.add_child(gun)
		gun.position.x = side * turret.apart
		# The model points backwards, with its jacket from 0.268 to 1.014 m from
		# the hinge. A turret's gun is slimmer, and more of it is jacket.
		var stretch: float = (turret.long - JACKET) / (1.014 - 0.268)
		var model := _prop("gun_barrel", Vector3.ZERO)
		model.reparent(gun, false)
		model.transform = Transform3D(Basis.from_scale(Vector3(-0.80, 0.80, -stretch)), Vector3(0, -GUN_TILTS_AT * 0.80, 1.014 * stretch - turret.long))
		var kit := MeshKit.new()
		kit.material("steel", _kit.look("steel"))
		kit.tube("steel", Vector3.ZERO, Vector3(0, 0, -JACKET - 0.02), 0.026, -1.0, 20)
		kit.box("steel", Vector3(0, 0, 0.0), Vector3(0.066, 0.095, 0.26))
		kit.finish(gun)
		pivot.barrels.append(gun)
	var cradle := MeshKit.new()
	cradle.material("steel", _kit.look("steel"))
	cradle.tube("steel", Vector3(-turret.apart * 0.5 - 0.07, 0, 0), Vector3(turret.apart * 0.5 + 0.07, 0, 0), 0.028)
	cradle.finish(pivot.guns)
	for part: MeshInstance3D in pivot.base.find_children("*", "MeshInstance3D", true, false):
		part.layers = OUTSIDE_LAYER


func eye(station: String, look: Vector2) -> Vector3:
	if station == "tail":
		return TAIL_SIGHT + Basis.from_euler(Vector3(look.y, look.x, 0)) * Vector3(0, 0, 0.25)
	return super(station, look)


func update_stations(looks: Dictionary, points: Dictionary, aims: Dictionary, my_station: String, delta: float) -> void:
	super(looks, points, aims, my_station, delta)
	if _chair == null:
		return
	var facing: float = looks.top.x if looks.has("top") else stations.top.face
	_chair.rotation.y = rotate_toward(_chair.rotation.y, facing + PI, 4.0 * delta)


# --- front cabin ------------------------------------------------------------

func _add_cockpit() -> void:
	var looks := {
		"frame": Materials.painted(Color(0.335, 0.375, 0.25), 0.16, 0.12, 0.60), "floor": Materials.painted(Color(0.295, 0.305, 0.285), 0.16, 0.12, 0.72),
		"panel": Materials.painted(Color(0.125, 0.128, 0.125), 0.03, 0.05, 0.62), "steel": Materials.painted(Color(0.26, 0.26, 0.27), 0.12, 0.35, 0.45),
		"alloy": Materials.painted(Color(0.55, 0.56, 0.55), 0.2, 0.75, 0.42), "olive": Materials.painted(Color(0.33, 0.325, 0.215), 0.1, 0.05, 0.78),
		"leather": Materials.painted(Color(0.40, 0.385, 0.275), 0.0, 0.0, 0.88), "rubber": Materials.painted(Color(0.085, 0.085, 0.085), 0.0, 0.0, 0.55),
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


## Half the width of the plane at some height.
func _half_width(z: float, y: float) -> float:
	for degrees in range(90, 176):
		var p := skin(z, deg_to_rad(degrees), 0.01)
		if p.y < y:
			return p.x
	return 0.2


# --- the tunnel ---------------------------------------------------------------

## A spot on the tunnel's wall. in_: how far in from it. The skin is close above,
## so the top is a little flatter than a circle.
func _in_tunnel(a: float, z: float, in_ := 0.0) -> Vector3:
	var p := Vector3(sin(a), cos(a), 0.0) * (TUNNEL_WIDE - in_)
	return Vector3(p.x, minf(TUNNEL + p.y, skin(z, 0.0).y - 0.040 - in_), z)


## Follows wartime photographs: bare metal round the navigator's dome, then a
## long sleeve of pleated cloth with hoops, a pipe, and bundles of laced cable.
func _add_tunnel() -> void:
	_tunnel_part("tunnel_mouth", FRONT_WALL, HOOPS_FROM, 0.0, Materials.painted(Color(0.50, 0.51, 0.50), 0.4, 0.75, 0.40, true))
	var cloth := ShaderMaterial.new()
	cloth.shader = preload("res://shaders/tunnel_cloth.gdshader")
	cloth.set_shader_parameter("noise", Materials.noise())
	cloth.set_shader_parameter("first_hoop", HOOPS_FROM)
	_tunnel_part("tunnel", HOOPS_FROM, AFT_WALL, 0.022, cloth)
	# The mat.
	var mat := SurfaceTool.new()
	mat.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 12:
		var a0 := PI + lerpf(-0.60, 0.60, i / 12.0)
		var a1 := PI + lerpf(-0.60, 0.60, (i + 1) / 12.0)
		var p := [_in_tunnel(a0, FRONT_WALL, 0.036), _in_tunnel(a1, FRONT_WALL, 0.036), _in_tunnel(a1, AFT_WALL, 0.036), _in_tunnel(a0, AFT_WALL, 0.036)]
		for k: int in [0, 2, 1, 0, 3, 2]:
			mat.set_normal((Vector3(0, TUNNEL, p[k].z) - p[k]).normalized())
			mat.set_uv(Vector2.ZERO)
			mat.add_vertex(p[k])
	var felt := Materials.painted(Color(0.27, 0.215, 0.15), 0.0, 0.0, 0.97)
	_commit(mat, "mat", felt)
	var shell := SurfaceTool.new()
	shell.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 40:       # the outside of the tube, seen from the bomb bay
		var p: Array[Vector3] = []
		for corner: Array in [[i, FRONT_WALL], [i + 1, FRONT_WALL], [i + 1, AFT_WALL], [i, AFT_WALL]]:
			var a: float = corner[0] * TAU / 40.0
			p.append(Vector3(sin(a) * 0.45, TUNNEL + cos(a) * 0.45, corner[1]))
		for k: int in [0, 1, 2, 0, 2, 3]:
			shell.set_normal((p[k] - Vector3(0, TUNNEL, p[k].z)).normalized())
			shell.set_uv(Vector2.ZERO)
			shell.add_vertex(p[k])
	_commit(shell, "tube", Materials.painted(Color(0.33, 0.36, 0.25), 0.2, 0.15, 0.6))
	_add_dome_collar()
	_kit.material("bulb", _glow(Color(1.0, 0.84, 0.62), 1.6))
	_kit.material("loom", Materials.painted(Color(0.105, 0.100, 0.090), 0.0, 0.0, 0.85))
	_kit.material("lacing", Materials.painted(Color(0.50, 0.46, 0.36), 0.0, 0.0, 0.9))
	# Bolts round both mouths.
	for end: float in [FRONT_WALL + 0.03, AFT_WALL - 0.03]:
		for i in 36:
			var a := (i + 0.5) * TAU / 36.0
			if absf(a - PI) > 0.62:
				_kit.ball("steel", _in_tunnel(a, end, 0.004), Vector3.ONE * 0.012)
	var z := HOOPS_FROM
	while z < AFT_WALL - 0.02:
		var hoop := PackedVector3Array()
		for i in 40:
			hoop.append(_in_tunnel(i * TAU / 40.0, z, 0.024 if z > HOOPS_FROM else 0.012))
		_kit.hose("loom" if z > HOOPS_FROM else "alloy", hoop, 0.0045 if z > HOOPS_FROM else 0.017, 8, true)
		# The pipe stands off from the wall at every hoop.
		var pipe := _in_tunnel(-1.42, z, 0.055)
		_kit.bar("lacing", _in_tunnel(-1.42, z, 0.012), pipe + Vector3(0.012, 0, 0), 0.045, 0.012, Vector3.UP)
		_kit.tube("alloy", pipe - Vector3(0, 0, 0.012), pipe + Vector3(0, 0, 0.012), 0.017, -1.0, 10)
		z += HOOPS
	var pipe_line := PackedVector3Array()
	for step: Array in [[HOOPS_FROM - 0.12, -0.02], [HOOPS_FROM - 0.12, 0.035], [HOOPS_FROM - 0.105, 0.050], [HOOPS_FROM - 0.085, 0.055],
			[AFT_WALL - 0.165, 0.055], [AFT_WALL - 0.145, 0.050], [AFT_WALL - 0.13, 0.035], [AFT_WALL - 0.13, -0.02]]:
		pipe_line.append(_in_tunnel(-1.42, step[0], step[1]))
	_kit.hose("alloy", pipe_line, 0.011, 10)
	for bundle: Array in [[1.30, 0.016, 0.3], [2.30, 0.022, 1.7], [-2.30, 0.022, 4.1]]:      # how far round, how thick, and its own wobble
		var line := PackedVector3Array()
		z = FRONT_WALL
		while z <= AFT_WALL:
			var sag := absf(sin((z - HOOPS_FROM) / HOOPS * PI))
			# They come out of the wall near one end and go back into it near the other.
			var clear := smoothstep(0.02, 0.22, minf(z - FRONT_WALL, AFT_WALL - z))
			line.append(_in_tunnel(bundle[0] + 0.035 * sag * signf(bundle[0]) + 0.012 * sin(z * 5.0 + bundle[2]), z, lerpf(-0.05, 0.030 + bundle[1], clear)))
			z += 0.05
		_kit.hose("loom", line, bundle[1], 8)
		for i in range(2, line.size() - 1, 3):      # waxed cord, tied every hand's width
			var along := (line[i + 1] - line[i]).normalized() * 0.006
			_kit.tube("lacing", line[i] - along, line[i] + along, bundle[1] + 0.0025, -1.0, 8)
	for at: float in TUNNEL_LAMPS:
		var top := _in_tunnel(0.0, at, 0.020)
		_kit.tube("alloy", top + Vector3(0, 0.02, 0), top - Vector3(0, 0.012, 0), 0.050, -1.0, 24)
		_kit.tube("bulb", top - Vector3(0, 0.012, 0), top - Vector3(0, 0.020, 0), 0.036, 0.026, 24)


## One stretch of the tube, seen from inside. puff: how far the padding swells between hoops.
func _tunnel_part(title: String, from: float, to: float, puff: float, paint: Material) -> void:
	const AROUND := 40
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := int(ceilf((to - from) / 0.047))
	var at := func(i: int, z: float) -> Vector3:
		return _in_tunnel(i * TAU / AROUND, z, puff * (1.0 - absf(sin((z - HOOPS_FROM) / HOOPS * PI)) * 0.75) if puff > 0.0 else 0.0)
	for s in steps:
		var z0 := lerpf(from, to, float(s) / steps)
		var z1 := lerpf(from, to, (s + 1.0) / steps)
		for i in AROUND:
			var a := (i + 0.5) * TAU / AROUND
			# Leave a hole under the navigator's dome.
			if Vector2(sin(a) * TUNNEL_WIDE, (z0 + z1) * 0.5 - ASTRODOME).length() < 0.24 and cos(a) > 0.0:
				continue
			var p := [at.call(i, z0), at.call(i, z1), at.call(i + 1, z1), at.call(i + 1, z0)]
			var uv := [Vector2(i, z0), Vector2(i, z1), Vector2(i + 1, z1), Vector2(i + 1, z0)]
			for k: int in [0, 1, 2, 0, 2, 3]:
				st.set_uv((uv[k] as Vector2) * Vector2(TAU * TUNNEL_WIDE / AROUND, 1.0))
				st.add_vertex(p[k])
	st.index()
	st.generate_normals()
	_commit(st, title, paint)


## A metal plate and a short sleeve between the tunnel and the navigator's dome.
func _add_dome_collar() -> void:
	const WIDE := 0.205
	const PLATE := 0.33
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var spot := func(i: int, r: float) -> Vector3:
		var way := Vector2(sin(i * TAU / 48.0), cos(i * TAU / 48.0)) * r
		return _in_tunnel(asin(way.x / TUNNEL_WIDE), ASTRODOME + way.y, 0.006)
	for i in 48:
		var up := Vector3(0, skin(ASTRODOME, 0.0).y + 0.02, 0)
		var a: Vector3 = spot.call(i, WIDE)
		var b: Vector3 = spot.call(i + 1, WIDE)
		var rows := [[a, b, spot.call(i + 1, PLATE), spot.call(i, PLATE)], [Vector3(a.x, up.y, a.z), Vector3(b.x, up.y, b.z), b, a]]
		for quad: Array in rows:
			for k: int in [0, 2, 1, 0, 3, 2]:
				st.set_uv(Vector2.ZERO)
				st.add_vertex(quad[k])
	st.generate_normals()
	var metal := Materials.painted(Color(0.50, 0.51, 0.50), 0.4, 0.75, 0.40)
	_commit(st, "dome_collar", metal)
	for i in 28:
		var way := Vector2(sin(i * TAU / 28.0), cos(i * TAU / 28.0)) * 0.285
		_kit.ball("steel", _in_tunnel(asin(way.x / TUNNEL_WIDE), ASTRODOME + way.y, 0.008), Vector3.ONE * 0.012)
	_ring("rubber", Vector3(0, _in_tunnel(0.0, ASTRODOME, 0.0).y, ASTRODOME), WIDE + 0.006, 0.010, Basis.IDENTITY)


func _add_bomb_bays() -> void:
	for middle: float in BAYS:
		_add_bay_doors(middle, BAY_LONG, BAY_WIDE, _door_paint())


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
	# Bunks opposite.
	_prop("crew_bunk", Vector3(0.72, AFT, 3.55), Basis(Vector3.UP, PI * 0.5))


# --- gunners ----------------------------------------------------------------

func _add_gunners() -> void:
	# The rim of the dome follows the roof, with a riveted ring outside that
	# holds the glass down.
	var rim := PackedVector3Array()
	for i in 64:
		var a := i * TAU / 64.0
		rim.append(_over(sin(a) * 0.345, DOME + cos(a) * 0.345, true, -0.012))
	_kit.hose("steel", rim, 0.016, 12, true)
	var clamp_ring: Array[PackedVector3Array] = []
	for step: Array in [[0.414, 0.020], [0.420, 0.024], [0.448, 0.012], [0.488, 0.006], [0.491, 0.001]]:
		var line := PackedVector3Array()
		for i in 96:
			var a := i * TAU / 96.0
			line.append(_over(sin(a) * step[0], DOME + cos(a) * step[0], true, step[1]))
		clamp_ring.append(line)
	_add_collar(clamp_ring, _turret_metal({}))
	for i in 3:
		var a := i * TAU / 3.0 + 0.5
		_kit.tube("frame", Vector3(sin(a) * 0.36, 1.20, DOME + cos(a) * 0.36), Vector3(sin(a) * 0.62, 1.10, DOME + cos(a) * 0.62), 0.012)
	_add_nose_sight()
	_add_top_sight()
	for side: float in [-1.0, 1.0]:
		var station := "left" if side < 0.0 else "right"
		# The riveted ring that holds the blister, outside.
		var ring: Array[PackedVector3Array] = []
		for step: Array in [[0.390, -0.020], [0.391, 0.006], [0.396, 0.010], [0.462, 0.008], [0.466, 0.001]]:
			var line := PackedVector3Array()
			for i in 96:
				var a := -i * TAU / 96.0 * side
				line.append(_beside(side, BLISTER.y + sin(a) * step[0], BLISTER.z + cos(a) * step[0], step[1]))
			ring.append(line)
		_add_collar(ring, _turret_metal({}))
		_add_blister(side)
		_add_station(station, SIDE_SIGHT)
		var base := SightingStation.base(self, SIDE_SIGHT)
		base.position = stations[station].around
		base.rotation.y = stations[station].face
		add_child(base)


## Where a side window bulges to. off: across from its middle, as a share of its edge.
func on_blister(side: float, off: Vector2, inset := 0.0) -> Vector3:
	var past := minf(off.length(), 1.0)
	return _beside(side, BLISTER.y + off.y * BLISTER_WIDE, BLISTER.z + off.x * BLISTER_WIDE, BLISTER_DEEP * pow(1.0 - pow(past, 2.3), 0.62) - inset)


## The clear blister that a side gunner's sight looks out of.
func _add_blister(side: float) -> void:
	const RINGS := 16
	const AROUND := 72
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in RINGS + 1:
		# Closer together near the edge, where it curves most.
		var r := sin(i / float(RINGS) * PI * 0.5)
		for k in AROUND + 1:
			st.set_uv(Vector2(float(k) / AROUND, r))
			st.add_vertex(on_blister(side, Vector2.from_angle(k * TAU / AROUND) * r))
	for i in RINGS:
		for k in AROUND:
			var p := i * (AROUND + 1) + k
			var corners := [p, p + AROUND + 1, p + 1, p + 1, p + AROUND + 1, p + AROUND + 2]
			if side < 0.0:
				corners.reverse()
			for v: int in corners:
				st.add_index(v)
	st.generate_normals()
	var glass := ShaderMaterial.new()
	glass.shader = preload("res://shaders/blister.gdshader")
	_commit(st, "blister", glass).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## The bombardier's sight hangs on two hinged arms from the side of the nose, so
## that it can be pushed away for the bomb run.
func _add_nose_sight() -> void:
	const SIZE := 0.90
	_add_station("bombardier", SIZE)
	var base := SightingStation.base(self, SIZE)
	base.position = NOSE_SIGHT
	add_child(base)
	var low := NOSE_SIGHT + Vector3(0, SightingStation.BASE * SIZE, 0)
	_kit.box("steel", low - Vector3(0, 0.012, 0), Vector3(0.20, 0.022, 0.15))
	var wall := skin(-13.55, deg_to_rad(108.0), 0.05)
	var elbow := Vector3(0.44, low.y - 0.045, -13.86)
	for lift: float in [-0.022, 0.022]:
		_kit.tube("steel", low + Vector3(0.05, -0.045 + lift, 0), elbow + Vector3(0, lift, 0), 0.0095)
		_kit.tube("steel", elbow + Vector3(0, lift, 0), Vector3(wall.x, elbow.y + lift, wall.z), 0.0095)
	for joint: Vector3 in [low + Vector3(0.05, -0.045, 0), elbow, Vector3(wall.x, elbow.y, wall.z)]:
		_kit.tube("olive", joint - Vector3(0, 0.040, 0), joint + Vector3(0, 0.040, 0), 0.020, -1.0, 20)


## The top gunner's hangs from a rail round the dome and turns with the chair.
func _add_top_sight() -> void:
	const SIZE := 0.66
	var turning := _add_station("top", SIZE)
	var kit := MeshKit.new()
	for key: String in ["steel", "olive"]:
		kit.material(key, _kit.look(key))
	var arc := PackedVector3Array()
	for i in 17:
		var a := lerpf(-0.75, 0.75, i / 16.0)
		arc.append(Vector3(sin(a) * 0.335, -0.075, 0.25 - cos(a) * 0.335))
	kit.hose("olive", arc, 0.010, 10)
	for side: float in [-1.0, 1.0]:
		var rail := Vector3(sin(0.55) * 0.335 * side, -0.075, 0.25 - cos(0.55) * 0.335)
		kit.tube("steel", rail, Vector3(0.050 * side, SightingStation.BASE * SIZE + 0.02, -0.004), 0.008)
		kit.box("steel", rail, Vector3(0.030, 0.034, 0.030))
	kit.finish(turning)
	var base := SightingStation.base(self, SIZE)
	turning.add_child(base)


# --- the tail gunner ---------------------------------------------------------

func _add_tail() -> void:
	_add_tailplane_box()
	# The window frames, exactly around the holes in the skin.
	for outline: Array in shape().tail_windows:
		var rim := PackedVector3Array()
		for p: Array in outline:
			var spot := Vector3(p[0], p[1], p[2])
			rim.append(spot + spot.direction_to(TAIL_SIGHT - Vector3(0, 0, 0.25)) * 0.010)
		_kit.hose("frame", rim, 0.012, 10, true)
	# The back of the guns, between the gunner's feet.
	_kit.box("olive", Vector3(0, 0.48, 14.53), Vector3(0.28, 0.13, 0.14))
	for x: float in [-0.10, 0.10]:
		_kit.box("steel", Vector3(x * 0.7, 0.48, 14.40), Vector3(0.060, 0.10, 0.12))
	_add_station("tail", 0.80)
	var stand := SightingStation.base(self, 0.80)
	stand.position = stations.tail.around
	add_child(stand)
	# The shelf it is bolted to.
	var shelf: Vector3 = stations.tail.around + Vector3(0, SightingStation.BASE * 0.80 - 0.008, 0)
	_kit.box("olive", shelf, Vector3(0.24, 0.014, 0.17))
	for side: float in [-1.0, 1.0]:
		_kit.tube("frame", shelf + Vector3(0.10 * side, -0.005, 0.0), skin(shelf.z, deg_to_rad(112.0 * side), 0.01), 0.013)


# --- odds and ends ----------------------------------------------------------

func _add_details() -> void:
	for spot: Array in [[0.80, 82.0], [0.80, -82.0]]:
		var low := skin(spot[0], deg_to_rad(spot[1]), 0.17)
		_prop("oxygen_bottle", low - Vector3(0, 0.27, 0), Basis(Vector3.UP, -signf(low.x) * PI * 0.5), 0.80)
	_add_first_aid(Vector3(-0.95, 0.35, FRONT_WALL - 0.045), PI)
	_add_first_aid(Vector3(-0.98, 0.35, BACK_WALL - 0.045), PI)


func _lamps() -> Array[Vector3]:
	return [Vector3(0.45, 0.95, -11.65), Vector3(-0.40, 0.95, -9.75), Vector3(-0.55, 0.90, 0.95), Vector3(0.0, 1.0, 2.35), Vector3(0.1, 0.98, 4.0),
		Vector3(0.0, 1.0, 6.30), Vector3(0.0, 0.99, 9.20), Vector3(0.0, 0.60, 11.70)]


func _add_lights() -> void:
	var glows: Array = _lamps().map(func(at: Vector3) -> Array: return [at, 0.34, 3.4])
	for z: float in TUNNEL_LAMPS:
		glows.append([Vector3(0, TUNNEL + 0.27, z), 0.20, 2.6])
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
	# What the walls throw back, so that the corners are not black.
	for fill: Array in [[Vector3(0, 0.30, -11.2), 0.26, 2.3], [Vector3(0, 0.30, -9.8), 0.26, 2.3], [Vector3(0, 0.05, 1.2), 0.22, 2.3], [Vector3(0, 0.05, 3.3), 0.24, 2.3], [Vector3(0, 0.32, 12.95), 0.30, 1.4], [Vector3(0, 0.25, 7.2), 0.16, 2.6], [Vector3(0, 0.25, 10.2), 0.16, 2.6]]:
		var lamp := OmniLight3D.new()
		lamp.position = fill[0]
		lamp.light_color = Color(0.94, 0.95, 0.88)
		lamp.light_energy = fill[1]
		lamp.light_specular = 0.0
		lamp.omni_range = fill[2]
		lamp.omni_attenuation = 0.6
		lamp.light_cull_mask = 1
		add_child(lamp)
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
	var rear := probe.duplicate() as ReflectionProbe
	rear.size = Vector3(2.8, 2.8, 10.3)
	rear.position = Vector3(0, 0.0, 9.82)
	rear.ambient_color_energy = 0.40
	add_child(rear)
	var back := sky.duplicate() as OmniLight3D
	back.position = Vector3(0, 0.92, 14.05)
	back.light_energy = 0.30
	back.omni_range = 1.5
	add_child(back)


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
	_solid(body, Vector3(0, TUNNEL_FLOOR - 0.04, (FRONT_WALL + AFT_WALL) * 0.5), Vector3(3.0, 0.08, AFT_WALL - FRONT_WALL))
	for side: float in [-1.0, 1.0]:
		_solid(body, Vector3(1.32 * side, 0.1, -11.3), Vector3(0.5, 2.6, 5.2))            # front cabin sides
		_solid(body, Vector3(1.28 * side, -0.1, 1.9), Vector3(0.5, 2.6, 3.2))             # gunners' cabin sides
		_solid(body, Vector3(1.12 * side, -0.1, 4.0), Vector3(0.5, 2.6, 1.4))
		_solid(body, Vector3(0.87 * side, 0.1, -12.62), Vector3(0.92, 2.6, 1.10))         # pilots' seats and controls
		_solid(body, Vector3(0.82 * side, 0.1, -13.60), Vector3(0.98, 2.6, 0.90))
		_solid(body, Vector3(0.68 * side, TUNNEL, (FRONT_WALL + AFT_WALL) * 0.5), Vector3(0.6, 0.9, AFT_WALL - FRONT_WALL))
		_solid(body, Vector3(0.86 * side, AFT + 0.5, BLISTER.z), Vector3(0.40, 1.0, 0.44))  # side gunners' seats
	_solid(body, Vector3(0, AFT + 0.3, 2.10), Vector3(0.28, 0.6, 0.24))       # the switch box
	_solid(body, Vector3(0, 0.1, NOSE - 0.25), Vector3(3.0, 2.6, 0.5))
	# The pressure walls, closed below the tunnel.
	_solid(body, Vector3(0, -0.65, FRONT_WALL + 0.08), Vector3(3.0, 2.0, 0.16))
	_solid(body, Vector3(0, -0.65, AFT_WALL - 0.08), Vector3(3.0, 2.0, 0.16))
	# The bomb bays: a catwalk between the racks, the wing across it, and the doors below.
	const BELLY := -1.60
	var middle_ := (FRONT_WALL + AFT_WALL) * 0.5
	_front_walk = StaticBody3D.new()
	_front_walk.name = "FrontWalk"
	_front_walk.collision_layer = 1
	_front_walk.collision_mask = 0
	add_child(_front_walk)
	_back_walk = StaticBody3D.new()
	_barrier = StaticBody3D.new()
	for one: StaticBody3D in [_back_walk, _barrier]:
		one.collision_layer = 1
		one.collision_mask = 0
		add_child(one)
	_solid(_barrier, Vector3(0, -0.75, WING[1] - 0.10), Vector3(3.0, 2.0, 0.10))
	for part: Array in [[_front_walk, FRONT_WALL, WING[0]], [body, WING[0], WING[1]], [_back_walk, WING[1], AFT_WALL]]:
		var long: float = part[2] - part[1]
		var at: float = (part[1] + part[2]) * 0.5
		_solid(part[0], Vector3(0, WALK - 0.17, at), Vector3(WALK_WIDE * 2.0, 0.34, long))
		for side: float in [-1.0, 1.0]:
			_solid(part[0], Vector3((RACKS + 0.40) * side, -0.75, at), Vector3(0.80, 2.0, long))
	for side: float in [-1.0, 1.0]:
		_solid(body, Vector3(1.0 * side, -0.75, middle_), Vector3(0.80, 2.0, AFT_WALL - FRONT_WALL))      # the sides of the body
	_solid(body, Vector3(0, -0.10, (WING[0] + WING[1]) * 0.5), Vector3(3.0, 0.88, WING[1] - WING[0]))
	_bay_floor = StaticBody3D.new()
	_bay_floor.name = "BayFloor"
	_bay_floor.collision_layer = 1
	_bay_floor.collision_mask = 0
	add_child(_bay_floor)
	var from_ := FRONT_WALL
	for bay: float in BAYS:
		if bay - BAY_LONG * 0.5 > from_ + 0.01:
			_solid(body, Vector3(0, BELLY - 0.10, (from_ + bay - BAY_LONG * 0.5) * 0.5), Vector3(1.2, 0.20, bay - BAY_LONG * 0.5 - from_))
		_solid(_bay_floor, Vector3(0, BELLY - 0.10, bay), Vector3(1.2, 0.20, BAY_LONG))
		from_ = bay + BAY_LONG * 0.5
	_solid(body, Vector3(0, BELLY - 0.10, (from_ + AFT_WALL) * 0.5), Vector3(1.2, 0.20, AFT_WALL - from_))
	_solid(body, Vector3(0, 0.1, BACK_WALL + 0.01), Vector3(3.0, 2.6, 0.10))
	# The crawlway to the tail.
	var length := TAIL_END + 0.4 - BACK_WALL
	var halfway := BACK_WALL + length * 0.5
	var rise := atan2(_crawlway(TAIL_WALL) - _crawlway(BACK_WALL), TAIL_WALL - BACK_WALL)
	_solid(body, Vector3(0, _crawlway(halfway) - 0.10, halfway), Vector3(1.0, 0.20, length + 0.1), Basis(Vector3.RIGHT, -rise))
	for side: float in [-1.0, 1.0]:
		_solid(body, Vector3(0.52 * side, 0.1, halfway), Vector3(0.44, 2.6, length))
	_solid(body, Vector3(0, 0.1, TAIL_END + 0.25), Vector3(3.0, 2.6, 0.5))
	_solid(body, Vector3(0, 0.1, DOME), Vector3(0.24, 2.2, 0.24))                         # top gunner's post
	_solid(body, Vector3(0.84, 0.1, -11.30), Vector3(0.84, 2.6, 1.10))                    # engineer
	_solid(body, Vector3(-0.86, 0.1, -11.20), Vector3(0.84, 2.6, 1.40))                   # navigator
	_solid(body, Vector3(0.98, 0.1, -9.65), Vector3(0.66, 2.6, 1.10))                     # radio
	_solid(body, Vector3(-0.72, 0.1, 3.32), Vector3(0.70, 2.6, 1.10))                     # radar
	_solid(body, Vector3(0.70, 0.1, 3.55), Vector3(0.54, 2.6, 1.80))                      # bunks


# --- landing gear and bomb bays ----------------------------------------------

## Hangs each part of the landing gear from the hinge it folds around.
func _hang_gear(part: MeshInstance3D, look: String) -> void:
	var at := Vector3.ZERO
	match look:
		"gear_left": at = Vector3(-4.27, -0.70, -3.65)
		"gear_right": at = Vector3(4.27, -0.70, -3.65)
		"gear_nose": at = Vector3(0.0, -1.32, -14.10)
		"gear_door_left_in": at = Vector3(-3.65, -0.95, 0.0)
		"gear_door_left_out": at = Vector3(-4.89, -0.95, 0.0)
		"gear_door_right_in": at = Vector3(3.65, -0.95, 0.0)
		"gear_door_right_out": at = Vector3(4.89, -0.95, 0.0)
		"gear_door_nose_left": at = Vector3(-0.38, -1.25, 0.0)
		"gear_door_nose_right": at = Vector3(0.38, -1.25, 0.0)
	var pivot := Node3D.new()
	pivot.position = at
	add_child(pivot)
	part.reparent(pivot, false)
	part.transform = Transform3D(Basis.IDENTITY, -at)
	_gear[look] = pivot


## The wheel wells behind the engines are black patches on the outside of the
## model. They come off it, to be shown only while the doors are open.
func _split_wells(part: MeshInstance3D) -> void:
	var arrays := part.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var spots: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var corners: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var wells := PackedInt32Array()
	var rest := PackedInt32Array()
	for i in range(0, corners.size(), 3):
		var trio := corners.slice(i, i + 3)
		var is_well := int(spots[trio[0]].x * 32.0) == 7
		for k in trio:
			is_well = is_well and points[k].y < -0.6 and points[k].z > -5.4
		(wells if is_well else rest).append_array(trio)
	var look := part.get_active_material(0)
	for own: bool in [true, false]:
		arrays[Mesh.ARRAY_INDEX] = wells if own else rest
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		if own:
			_wells = _second_look(part, look, OUTSIDE_LAYER)
			_wells.mesh = mesh
		else:
			part.mesh = mesh
			part.set_surface_override_material(0, look)


func update_gauges(s: FlightState) -> void:
	super(s)
	if _wells:
		_wells.visible = s.gear > 0.02
	for key: String in _gear:
		var pivot: Node3D = _gear[key]
		# The doors open first, then the wheels come down.
		var leg := smoothstep(0.2, 1.0, s.gear)
		var door := smoothstep(0.0, 0.3, s.gear)
		pivot.visible = s.gear > 0.02
		if key == "gear_nose":
			pivot.rotation.x = -(1.0 - leg) * 1.45
		elif key in ["gear_left", "gear_right"]:
			pivot.rotation.x = (1.0 - leg) * 1.5
			pivot.position.y = -0.70 + (1.0 - leg) * 0.35
		elif key.begins_with("gear_door"):
			var inward := 1.0 if pivot.position.x < -4.0 or key == "gear_door_nose_left" or key == "gear_door_right_in" else -1.0
			pivot.rotation.z = (1.0 - door) * inward * PI * 0.5


## Bare metal, like the belly.
func _door_paint() -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(0.74, 0.75, 0.76)
	paint.roughness = 0.28
	paint.metallic = 0.9
	return paint
