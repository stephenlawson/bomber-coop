class_name HullB29
extends Hull
## The B-29. Two cabins, joined by a crawl tunnel over the bomb bays, and the
## tail gunner's place at the end of a crawlway through the empty rear body. The side
## gunners hold a gun at an open window. The top gunner and bombardier look
## through a sight, and the turrets outside turn to follow them.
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
const GUN := Vector3(1.28, 0.11, 1.75)    # where the right window's gun turns
const TAIL_WALL := 12.35       # the tail gunner's room is behind this
const TAIL_END := 13.32        # as far back as you can crawl
const TAIL_FLOOR := -0.12
const TAIL_SIGHT := Vector3(0, 0.87, 14.30)   # the glass of the tail gunner's sight
const NOSE_SIGHT := Vector3(0, 0.20, -13.98)  # the hinge of the bombardier's
const BAYS := [-7.55, -1.35]   # the middle of each bomb bay
const BAY_LONG := 2.9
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
			"turns": 1.05, "up": 0.60, "down": -0.80, "round": true, "turrets": ["lower_front", "upper_front"],
			"around": NOSE_SIGHT, "behind": Vector3(0, SightingStation.RISE * 0.90, 0.33)},
		"navigator": {"label": "navigator", "seat": Vector3(-0.78, FLOOR, -10.75), "exit": Vector3(0.0, FLOOR + 0.03, -10.60), "turns": 1.9},
		"engineer": {"mends": true, "label": "flight engineer", "seat": Vector3(0.80, FLOOR - 0.05, -11.72), "exit": Vector3(0.10, FLOOR + 0.03, -11.60),
			"face": PI, "turns": 1.9},
		"top": {"label": "top gunner", "seat": Vector3(0.0, -0.13, DOME), "spot": Vector3(0.0, 0.42, DOME), "exit": Vector3(0.46, AFT + 0.03, DOME - 0.35),
			"face": PI, "turns": INF, "up": 1.35, "down": -0.02, "swivel": true, "turrets": ["upper_back", "upper_front"],
			"around": Vector3(0.0, 1.29, DOME), "out": Vector3(0, -SightingStation.RISE * 0.66, -0.25), "behind": Vector3(0, SightingStation.RISE * 0.66, 0.25)},
		"tail": {"label": "tail gunner", "seat": Vector3(0.0, TAIL_SIGHT.y - EYE_SEATED, 14.05), "exit": Vector3(0.0, _crawlway(13.0) + 0.03, 13.0),
			"face": PI, "turns": 0.70, "up": 0.42, "down": -0.42, "round": true, "own": true, "cramped": true, "turrets": ["tail"],
			"around": TAIL_SIGHT - Vector3(0, SightingStation.RISE * 0.80, 0), "behind": Vector3(0, SightingStation.RISE * 0.80, 0.28)},
		"left": {"label": "left gunner", "seat": Vector3(-0.84, -1.12, BLISTER.z), "exit": Vector3(-0.40, AFT + 0.03, BLISTER.z + 0.34),
			"face": PI * 0.5, "turns": 0.92, "up": 0.60, "down": -0.72, "round": true, "tucked": true, "turrets": ["left_gun", "lower_back", "lower_front", "tail"]},
		"right": {"label": "right gunner", "seat": Vector3(0.84, -1.12, BLISTER.z), "exit": Vector3(0.40, AFT + 0.03, BLISTER.z + 0.34),
			"face": -PI * 0.5, "turns": 0.92, "up": 0.60, "down": -0.72, "round": true, "tucked": true, "turrets": ["right_gun", "lower_back", "lower_front", "tail"]},
	}
	# Who gets each turret follows the real plane. The nose gunner had first call on
	# the two front ones, the side gunners on the rear belly, and only the top
	# gunner could use the rear top one.
	# dome is how tall each one is, wide is half its width, and low is where its
	# edge is, measured outward from the point the guns turn around.
	turrets = {
		"upper_front": {"name": "front top turret", "order": ["bombardier", "top"], "at": Vector3(0, 1.37, -10.65), "rest": 0.0, "up": true, "long": 1.36, "apart": 0.24, "dome": 0.34, "wide": 0.61, "low": -0.125},
		"lower_front": {"name": "front belly turret", "order": ["bombardier", "left", "right"], "at": Vector3(0, -1.79, -10.50), "rest": 0.0, "up": false, "long": 1.28, "apart": 0.24, "dome": 0.30, "wide": 0.60, "low": -0.090},
		"upper_back": {"name": "rear top turret", "at": Vector3(0, 1.35, 3.17), "rest": PI, "up": true, "long": 1.32, "apart": 0.24, "dome": 0.30, "wide": 0.60, "low": -0.095},
		"lower_back": {"name": "rear belly turret", "order": ["left", "right"], "at": Vector3(0, -0.755, 8.90), "rest": PI, "up": false, "long": 1.28, "apart": 0.24, "dome": 0.30, "wide": 0.60, "low": -0.100},
		"tail": {"name": "tail guns", "order": ["tail", "left", "right"], "at": Vector3(0, 0.47, 14.80), "rest": PI, "up": true, "long": 1.10, "apart": 0.22, "turns": 0.70, "tilts": 0.50, "dome": 0.145, "wide": 0.24, "low": 0.0},
		"left_gun": {"name": "window gun", "at": Vector3(-GUN.x, GUN.y, GUN.z), "rest": PI * 0.5, "up": true, "long": 1.02, "apart": 0.0, "turns": 1.2, "tilts": 1.0, "hand": true},
		"right_gun": {"name": "window gun", "at": GUN, "rest": -PI * 0.5, "up": true, "long": 1.02, "apart": 0.0, "turns": 1.2, "tilts": 1.0, "hand": true},
	}
	keep_off = [AABB(Vector3(-0.44, 1.0, DOME - 0.44), Vector3(0.88, 0.63, 0.88)), AABB(Vector3(-0.22, 1.0, -8.92), Vector3(0.44, 0.42, 0.44))]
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
	crew_seats = ["pilot", "top", "bombardier", "tail", "left", "right", "engineer", "navigator"]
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
	if DisplayServer.get_name() == "headless":
		return
	_setup_materials()
	(_kit.look("frame") as ShaderMaterial).set_shader_parameter("metal_outside", true)
	_kit.material("leather", Materials.painted(Color(0.21, 0.165, 0.125), 0.0, 0.0, 0.66))
	_kit.material("quilt", Materials.painted(Color(0.40, 0.43, 0.31), 0.0, 0.0, 0.95))
	_add_airframe()
	_add_cockpit()
	_add_ribs()
	_add_floors()
	_add_wall(FRONT_WALL, FLOOR, 1.0)
	_add_wall(AFT_WALL, AFT, -1.0)
	_add_tail()
	_add_tunnel()
	_add_bomb_bays()
	_add_crew_places()
	_add_gunners()
	_add_details()
	_kit.finish(self)
	_add_lights()
	_tuck_in(["prop_crew_bunk", "prop_radar_station", "olive", "wood", "alloy", "b29_cockpit"])
	_open_to_the_sun()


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
	return at.y < -0.8 and BAYS.any(func(bay: float) -> bool: return absf(at.z - bay) < BAY_LONG * 0.5 + 0.06) and absf(atan2(at.x, middle(at.z) - at.y)) < BAY_WIDE + 0.06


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
			_second_look(part, inside, 1)
		if look in ["b29_top", "b29_bottom"]:
			_clear_body(part)
		if look == "b29_parts":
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
		_add_propeller(Vector3(hub[0], hub[1], hub[2] + 0.05), 5.1)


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
		var edge := skin(p.z, atan2(out.x, out.y), 0.03)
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
		if hidden == 3:
			continue
		if hidden == 0 or t[3] == 4:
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
	if _pivots.is_empty():
		return
	var facing: float = looks.top.x if looks.has("top") else stations.top.face
	_chair.rotation.y = rotate_toward(_chair.rotation.y, facing + PI, 4.0 * delta)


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
	for cabin: Array in [[COCKPIT_BACK + 0.25, FRONT_WALL], [FRONT_WALL + 0.35, AFT_WALL], [AFT_WALL + 0.35, BACK_WALL], [BACK_WALL + 0.35, 13.6]]:
		var z: float = cabin[0]
		var bare: bool = cabin[0] > BACK_WALL       # no floor hides the ribs there
		while z < cabin[1]:
			for i in SIDES:
				var a0 := i * TAU / SIDES - PI
				var a1 := a0 + TAU / SIDES
				if cabin[1] == AFT_WALL and absf(a0 + a1) < 1.2:
					continue      # the tunnel is in the way
				if (bare or absf((a0 + a1) * 0.5) < deg_to_rad(150.0)) and not is_window(z, (a0 + a1) * 0.5, 2):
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
	var hole := Vector3(0, TUNNEL, z)
	# The window in the door looks into the bomb bay.
	var window := Vector3(0, floor_at + 0.55, 0.112)
	_wall_with_hole(hole, TUNNEL_WIDE, window)
	var door := "door%d" % int(faces)
	var paint := Materials.painted(Color(0.33, 0.325, 0.215), 0.1, 0.05, 0.78)
	paint.set_shader_parameter("porthole", window)
	_kit.material(door, paint)
	var pane := Materials.glass()
	pane.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pane.albedo_color = Color(0.03, 0.045, 0.04, 0.15)
	_kit.material("pane", pane)
	_ring("frame", hole + Vector3(0, 0, -0.03 * faces), TUNNEL_WIDE + 0.015, 0.028)
	_ring("alloy", hole + Vector3(0, 0, -0.05 * faces), TUNNEL_WIDE + 0.055, 0.010)
	_add_round_door(Vector3(0, floor_at + 0.55, z - 0.03 * faces), faces, door, true)
	# Stiffeners, clear of the door.
	for x: float in [-0.78, -0.56, 0.56, 0.78]:
		_kit.box("frame", Vector3(x, floor_at + 0.75, z - 0.03 * faces), Vector3(0.035, 1.45, 0.045))
	for i in 2:
		_kit.tube("alloy", Vector3(-0.44 + i * 0.88, floor_at + 0.02, z - 0.07 * faces), Vector3(-0.44 + i * 0.88, TUNNEL - 0.12, z - 0.07 * faces), 0.013)
	for y: float in [floor_at + 1.08]:
		_kit.tube("alloy", Vector3(-0.44, y, z - 0.10 * faces), Vector3(0.44, y, z - 0.10 * faces), 0.015)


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
		for side: float in [-1.0, 1.0]:
			for z: float in [middle - 1.05, middle + 1.05]:
				_kit.box("frame", Vector3(0.42 * side, -0.55, z), Vector3(0.06, 1.75, 0.09))
			for row in 4:
				var at := Vector3(side * 0.74, -1.12 + row * 0.44, middle)
				_racks.append(_prop("bomb_500lb", at - Vector3(0, 0.18, 0), Basis(Vector3.UP, PI)))
				_kit.box("steel", at + Vector3(-0.24 * side, 0.03, 0.0), Vector3(0.09, 0.05, 0.42))
	# The wing runs through the body between the two bays.
	for end: float in [BAYS[0] + BAY_LONG * 0.5 + 0.04, BAYS[1] - BAY_LONG * 0.5 - 0.04]:
		_kit.box("frame", Vector3(0, -0.12, end), Vector3(2.70, 0.86, 0.03))
		for x: float in [-0.9, -0.3, 0.3, 0.9]:
			_kit.box("frame", Vector3(x, -0.12, end), Vector3(0.05, 0.86, 0.08))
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
	_prop("navigator_table", Vector3(-0.86, FLOOR, -11.41))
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
	_prop("crew_bunk", Vector3(0.72, AFT, 3.55), Basis(Vector3.UP, PI * 0.5))


# --- gunners ----------------------------------------------------------------

func _add_gunners() -> void:
	# The top gunner sits high on a post, head up in the dome.
	var foot := Vector3(0, AFT, DOME)
	_prop("chair_base", foot)
	_chair = _prop("chair_seat", foot)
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
		var seat: Vector3 = stations[station].seat
		_prop("side_gunner_seat", Vector3(seat.x, AFT, seat.z), Basis(Vector3.UP, PI * 0.5 * side))
		# The rim of the window, and the riveted ring around it outside.
		var points := PackedVector3Array()
		for i in 72:
			var a := i * TAU / 72.0
			points.append(_beside(side, BLISTER.y + sin(a) * 0.415, BLISTER.z + cos(a) * 0.415, -0.030))
		_kit.hose("frame", points, 0.026, 14, true)
		var ring: Array[PackedVector3Array] = []
		for step: Array in [[0.390, -0.020], [0.391, 0.006], [0.396, 0.010], [0.462, 0.008], [0.466, 0.001]]:
			var line := PackedVector3Array()
			for i in 96:
				var a := -i * TAU / 96.0 * side
				line.append(_beside(side, BLISTER.y + sin(a) * step[0], BLISTER.z + cos(a) * step[0], step[1]))
			ring.append(line)
		_add_collar(ring, _turret_metal({}))
		_add_window_gun(station + "_gun", Vector3(1.06 * side, AFT, GUN.z))
		# The switch box beside each gunner.
		var box := skin(BLISTER.z + 0.62, deg_to_rad(88.0 * side), 0.10)
		_kit.box("panel", box, Vector3(0.08, 0.24, 0.20))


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
	# The door from the gunners' cabin stands open.
	var hole := Vector3(0, AFT + 0.80, BACK_WALL)
	_wall_with_hole(hole, 0.43)
	_ring("frame", hole - Vector3(0, 0, 0.03), 0.455, 0.030)
	_ring("frame", hole + Vector3(0, 0, 0.03), 0.455, 0.030)
	var open := Node3D.new()
	add_child(open)
	open.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(-101.0)), hole + Vector3(-0.47, 0, 0.05))
	var cabin := _kit
	_kit = MeshKit.new()
	for key: String in ["frame", "olive", "steel", "rubber"]:
		_kit.material(key, cabin.look(key))
	_add_round_door(Vector3(0.47, 0, 0), 1.0)
	_kit.finish(open)
	_kit = cabin
	_add_tailplane_box()
	# A narrow plank on struts, over the belly turret's works.
	var slope := Basis(Vector3.RIGHT, -atan2(_crawlway(TAIL_WALL) - _crawlway(BACK_WALL), TAIL_WALL - BACK_WALL))
	var z := BACK_WALL
	while z < 13.45:
		var long := minf(0.70, 13.45 - z)
		var at := Vector3(0, _crawlway(z + long * 0.5), z + long * 0.5)
		_kit.box("wood", at + Vector3(0, -0.02, 0), Vector3(0.50, 0.03, long - 0.012), slope)
		for x: float in [-0.255, 0.255]:
			_kit.box("alloy", at + Vector3(x, -0.015, 0), Vector3(0.022, 0.055, long + 0.002), slope)
			var low := skin(z + 0.05, PI - 0.30 * signf(x), 0.01)
			_kit.tube("frame", Vector3(low.x, low.y, z + 0.05), Vector3(x, _crawlway(z + 0.05) - 0.03, z + 0.05), 0.012, -1.0, 8)
		z += 0.70
	_kit.tube("frame", Vector3(0, -0.45, 8.90), Vector3(0, -0.40, 8.90), 0.32, -1.0, 48)
	_kit.tube("steel", Vector3(0, -0.40, 8.90), Vector3(0, -0.37, 8.90), 0.22, -1.0, 32)
	# The control cables and pipes that run the length of the plane.
	for run: Array in [[-24.0, "alloy", 0.004], [-20.0, "alloy", 0.004], [20.0, "alloy", 0.004], [24.0, "alloy", 0.004],
			[62.0, "alloy", 0.014], [-62.0, "rubber", 0.012], [-67.0, "rubber", 0.009], [100.0, "rubber", 0.010]]:
		var a := deg_to_rad(run[0])
		z = BACK_WALL
		while z < 13.3:
			var next := minf(z + 0.5, 13.3)
			_kit.tube(run[1], skin(z, a, 0.085), skin(next, a, 0.085), run[2], -1.0, 8)
			z = next
	# The wall in front of the gunner's room.
	hole = Vector3(0, TAIL_FLOOR + 0.42, TAIL_WALL)
	_wall_with_hole(hole, 0.40)
	_ring("frame", hole, 0.42, 0.030)
	# Ammunition for the tail guns, and the chutes that carry it to them.
	for side: float in [-1.0, 1.0]:
		for i in 2:
			var along := 10.6 + i * 0.75
			var box := Vector3(0, _crawlway(along) + 0.24, along)
			box.x = side * (_half_width(along + 0.33, box.y - 0.18) - 0.15)
			_kit.box("olive", box, Vector3(0.20, 0.34, 0.66))
			_kit.box("steel", box + Vector3(0, 0.175, 0), Vector3(0.21, 0.014, 0.67))
			for shift: float in [-0.20, 0.20]:
				_kit.box("steel", box + Vector3(0, 0, shift), Vector3(0.206, 0.35, 0.014))
		var chute := PackedVector3Array([Vector3(0.40 * side, 0.27, 11.55), Vector3(0.42 * side, 0.34, 11.95), Vector3(0.44 * side, 0.36, 12.35)])
		for along: float in [12.8, 13.3, 13.8, 14.2]:
			var wall := skin(along, deg_to_rad(108.0 * side), 0.05)
			chute.append(wall)
		chute.append(Vector3(0.11 * side, 0.45, 14.56))
		_kit.hose("rubber", chute, 0.030, 8)
		for i in chute.size() - 1:      # it is made of links
			var steps := int(chute[i].distance_to(chute[i + 1]) / 0.045)
			for k in steps:
				var spot := chute[i].lerp(chute[i + 1], float(k) / steps)
				_kit.tube("steel", spot, spot + (chute[i + 1] - chute[i]).normalized() * 0.030, 0.034, -1.0, 8)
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
	# The seat. Its legs are cut off, and a cross bar carries it instead.
	var seat := Vector3(0, -0.18, 13.90)
	_prop("tail_seat", seat, Basis.IDENTITY, 0.74)
	for along: float in [-0.29, 0.12]:
		var right := Vector3(_half_width(seat.z + along, 0.06), 0.06, seat.z + along)
		var left := right * Vector3(-1, 1, 1)
		_kit.tube("steel", left, right, 0.018)
		for x: float in [-0.14, 0.14]:
			_kit.tube("steel", Vector3(x, left.y, seat.z + along), Vector3(x, seat.y + 0.29, seat.z + along), 0.012)
	_add_station("tail", 0.80)
	var stand := SightingStation.base(self, 0.80)
	stand.position = stations.tail.around
	add_child(stand)
	# The shelf it is bolted to.
	var shelf: Vector3 = stations.tail.around + Vector3(0, SightingStation.BASE * 0.80 - 0.008, 0)
	_kit.box("olive", shelf, Vector3(0.24, 0.014, 0.17))
	for side: float in [-1.0, 1.0]:
		_kit.tube("frame", shelf + Vector3(0.10 * side, -0.005, 0.0), skin(shelf.z, deg_to_rad(112.0 * side), 0.01), 0.013)
	_prop("oxygen_bottle", skin(12.75, deg_to_rad(-82.0), 0.13) - Vector3(0, 0.27, 0), Basis(Vector3.UP, PI * 0.5), 0.62)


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
	_add_first_aid(Vector3(-0.95, 0.35, FRONT_WALL - 0.045), PI)
	_add_first_aid(Vector3(-0.98, 0.35, BACK_WALL - 0.045), PI)
	_place("extinguisher", skin(-9.25, deg_to_rad(-104.0), 0.16), Basis(Vector3.UP, PI * 0.5))
	# The front turret's drum hangs from the roof.
	_kit.tube("frame", Vector3(0, 1.20, -10.65), Vector3(0, 1.10, -10.65), 0.60, -1.0, 48)
	_kit.tube("steel", Vector3(0, 1.10, -10.65), Vector3(0, 1.08, -10.65), 0.34, -1.0, 40)
	_kit.tube("frame", Vector3(0, 1.20, 3.17), Vector3(0, 1.10, 3.17), 0.58, -1.0, 48)
	_kit.tube("alloy", Vector3(0, FLOOR, -10.50), Vector3(0, FLOOR + 0.006, -10.50), 0.42, -1.0, 48)
	for spot in _lamps():
		_kit.tube("alloy", spot + Vector3(0, 0.12, 0), spot + Vector3(0, 0.05, 0), 0.05, 0.065)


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
	walk.call(FRONT_WALL, AFT_WALL, TUNNEL_FLOOR)
	for side: float in [-1.0, 1.0]:
		_solid(body, Vector3(1.32 * side, 0.1, -11.3), Vector3(0.5, 2.6, 5.2))            # front cabin sides
		_solid(body, Vector3(1.28 * side, -0.1, 1.9), Vector3(0.5, 2.6, 3.2))             # gunners' cabin sides
		_solid(body, Vector3(1.12 * side, -0.1, 4.0), Vector3(0.5, 2.6, 1.4))
		_solid(body, Vector3(0.87 * side, 0.1, -12.62), Vector3(0.92, 2.6, 1.10))         # pilots' seats and controls
		_solid(body, Vector3(0.82 * side, 0.1, -13.60), Vector3(0.98, 2.6, 0.90))
		_solid(body, Vector3(0.68 * side, TUNNEL, (FRONT_WALL + AFT_WALL) * 0.5), Vector3(0.6, 0.9, AFT_WALL - FRONT_WALL))
		_solid(body, Vector3(0.86 * side, AFT + 0.5, BLISTER.z), Vector3(0.40, 1.0, 0.44))  # side gunners' seats
	_solid(body, Vector3(0, 0.1, NOSE - 0.25), Vector3(3.0, 2.6, 0.5))
	# The pressure walls, closed below the tunnel.
	_solid(body, Vector3(0, -0.40, FRONT_WALL + 0.25), Vector3(3.0, 1.5, 0.5))
	_solid(body, Vector3(0, -0.40, AFT_WALL - 0.25), Vector3(3.0, 1.5, 0.5))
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


## They leave the racks from the bottom up, one bay after the other.
func _rack_order(number: int) -> int:
	var row := number / 4
	var bay := number % 2
	var side := (number / 2) % 2
	return bay * 8 + side * 4 + row


func show_bombs(left: int) -> void:
	for i in _racks.size():
		_racks[_rack_order(i)].visible = i >= _racks.size() - left


func rack(number: int) -> Vector3:
	return Vector3(-0.74 if (number / 2) % 2 == 0 else 0.74, -1.12 + number / 4 * 0.44, BAYS[number % 2])
