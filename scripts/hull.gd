class_name Hull
extends Node3D
## What every bomber shares. hull_b29.gd and hull_b17.gd build the actual planes:
## the outside model, the interior built to fit it, and the solid shapes you
## walk on.
##
## The plane never moves. The world turns around it instead (see
## outside_world.gd), so walking about inside is as steady as walking in a
## parked plane. Forward is -Z, right is +X, up is +Y. Units are meters.
##
## The skin's shape and windows come from a file in assets/models, which the
## scripts in tools/ measure from the model. Walls, ribs and bulkheads follow
## it, so the inside always lines up with the outside.

const SIDES := 72
const CAM_STEPS := 180
const SHADED_LAYER := 4        # inside corners the sun can't reach, but would leak into
const OUTSIDE_LAYER := 2       # not lit by the lamps inside
const INTERIOR_PAINT := Color(0.42, 0.46, 0.32)
const GUN_TILTS_AT := 0.4225    # height of the hinge in the waist gun model
const EYE_SEATED := 1.42       # above the spot given as "seat"
const BEHIND_GUN := Vector3(0, 0.243, 0.52)   # a window gunner's eye, in line with the ring sight
const SIGHT_SIZE := 0.85
const TURN_SPEED := 7.0        # how fast turrets turn, in radians per second. Faster than the real ones, so they keep up with a mouse

var title := ""
var shape_file := ""
var spawn := Vector3.ZERO
var crew_seats: Array[String] = []     # the seats of a full crew, most important first
## The way through the plane from nose to tail, for the AI crew. "climb" means
## getting there from the one before is a climb, not a walk.
var walkway: Array[Dictionary] = []
var lowest := 0.0              # the lowest floor aboard
var menu_distance := 23.0
var group := "BOMBARDMENT GROUP (VERY HEAVY)"
# How it stands on the ground, see FlightModel.
var wheels := 3.05
var wheels_ahead := 3.76
var belly := 1.75
var tail_wheel := Vector2.ZERO
var bays: Array[float] = []    # the middle of each bomb bay
var bay_space := Vector4()    # how far out the racks are, the lowest and highest a bomb may hang, and how long the bay is
var sight_eye := Vector3(0.0, -1.30, -14.9)      # the bombsight looks from here, clear of the plane
## Places to sit. seat, exit, label, and optionally: face (which way the chair
## points), turns (how far you can look to each side), up and down (how far you
## can tilt your head), round (the limits are an oval, for a round window), swivel
## (the chair turns with you), turrets, stand (seat is where your feet are), low (feet forward), tucked (feet back), hidden
## (nobody can see you in there), around, out and behind (for a sight on a stand: the
## hinge, how far the sight sits from there, and the eye behind it), stops (your gun cannot be swung at your own
## plane), spot (what to look at to sit there, in a crowded cabin).
var stations: Dictionary = {}
## Ways through: stand near "near", press E, end up at "to".
var passages: Array[Dictionary] = []
## Doors to the bomb bays, see BayDoors: near and inside (where you stand on each side),
## window (the middle of the door), edge and aside (its handle, shut and open), eye
## (where you look through the window from), face (the way into the bay) and room.
var doorways: Array[Dictionary] = []
## Whether several places are within reach at once, so that E picks the one you look at.
var crowded := false
## Where the test bot walks. "use" means press E there.
var path: Array[Dictionary] = []

## Gun turrets: at (the point it turns around), rest (which way it faces when
## nobody uses it), up (whether it covers the sky or the ground), long (from the
## middle to the muzzles), apart (between the two guns). Optionally: turns and
## tilts (how far from rest it can swing), hand (held by the gunner, so it moves
## with their eyes), dips (how far it swings down, where that differs from tilts),
## name, order (who goes first where several stations can use it), loose (nothing
## keeps it from shooting at its own plane).
var turrets: Dictionary = {}
## Rough shape of the plane for bullets: part, box. Engines are engine0 to 3.
var hit_boxes: Array[Dictionary] = []

## The plane's real shape, for guns that can hit it: look, mesh, back (from hull
## space into the mesh's own).
var _own_shape: Array[Dictionary] = []

## More things guns must stay clear of, such as a gunner's head.
var keep_off: Array[AABB] = []

var holes: BulletHoles         # not on a PC without a screen
var glass: GlassDamage

## Where fighters like to aim besides the middle of the plane: at the gunners. A place
## on the plane, and the side it can be hit from.
var gun_spots: Array = []

var _clear: Dictionary = {}    # turret -> its keep-out outline
var _pivots: Dictionary = {}   # turret -> {base, guns}
var _grips: Dictionary = {}    # station -> where its hands go
var first: Dictionary = {}     # turret -> which blister gunner comes before the other
var _sights: Dictionary = {}   # station -> {node, arm, foot}
var _aim: Dictionary = {}      # turret -> Vector2
var _on_target: Dictionary = {}
var _bay_doors: Array[Array] = []    # pivot, which way it opens
var _bay_looks: Array[ShaderMaterial] = []
var _racks: Array[Node3D] = []            # the bombs aboard, in the order they fall
var _places: Array[Vector3] = []          # and where each hangs
var _kind := -1
var _narrow := PackedFloat32Array()    # the shortest way from the middle to the skin, ring by ring
var _middles := PackedFloat32Array()
var _kit := MeshKit.new()
var _discs: Array[MeshInstance3D] = []   # turning propellers, in the order of the engines
var _still: Array = []         # and the same ones at rest: ready to start, and feathered
var _gauges: Dictionary = {}
var _shape: Dictionary = {}
var _fence: ImageTexture
var _paints: Dictionary = {}   # for the equipment models


func _enter_tree() -> void:
	if DisplayServer.get_name() != "headless":
		_fence_off_cabin()
	_learn_own_shape()


static func make(which: String) -> Hull:
	return HullB17.new() if which == "b17" else HullB29.new()


## A window with nothing in it.
func is_open_window(_at: Vector3) -> bool:
	return false


## Cut away while the bomb bay is open.
func is_door(_at: Vector3) -> bool:
	return false


## Parts of the turrets and the bay doors.
func moves(node: Node) -> bool:
	for door in _bay_doors:
		if (door[0] as Node).is_ancestor_of(node):
			return true
	for key: String in _pivots:
		if (_pivots[key].base as Node).is_ancestor_of(node):
			return true
	return false


## Inside the skin.
func is_within(at: Vector3) -> bool:
	var rows: Array = shape().rows
	if at.z < shape().first or at.z > shape().first + shape().step * (rows.size() - 1):
		return false
	var out := Vector2(at.x, at.y - middle(at.z))
	var edge := skin(at.z, atan2(out.x, out.y))
	return out.length() < Vector2(edge.x, edge.y - middle(at.z)).length()


## Corners of tables, bunks and floor boards that would come out through the
## curved skin are pushed back in along the way to the middle. There are many
## points to look at, so all processor cores help.
func _tuck_in(titles: Array[String], more: Array[Node3D] = []) -> void:
	var parts: Array[MeshInstance3D] = []
	var nodes := more.duplicate()
	for title in titles:
		if has_node(title):
			nodes.append(get_node(title) as Node3D)
	for node: Node3D in nodes:
		for part: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
			parts.append(part)
		if node is MeshInstance3D:
			parts.append(node)
	var jobs: Array[Dictionary] = []       # one for each surface
	for part in parts:
		for s in part.mesh.get_surface_count():
			var arrays := part.mesh.surface_get_arrays(s)
			if arrays.is_empty():
				return                       # no screen, so no shapes either
			jobs.append({"part": part, "arrays": arrays, "place": global_transform.affine_inverse() * part.global_transform, "moved": false})
	if jobs.is_empty():
		return
	for row: Dictionary in shape().rows:
		var least := INF
		for r: float in row.r:
			least = minf(least, r)
		_middles.append(row.y)
		_narrow.append(least - 0.05)      # the middle may be a bit higher or lower by the next row
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(func(i: int) -> void: _push_in(jobs[i]), jobs.size()))
	var at := 0
	for part in parts:
		var mine := jobs.slice(at, at + part.mesh.get_surface_count())
		at += mine.size()
		if not mine.any(func(job: Dictionary) -> bool: return job.moved):
			continue
		var mesh := ArrayMesh.new()
		for s in mine.size():
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, mine[s].arrays)
			mesh.surface_set_material(s, part.mesh.surface_get_material(s))
		part.mesh = mesh


func _push_in(job: Dictionary) -> void:
	const INSIDE := 0.012
	var place: Transform3D = job.place
	var back := place.affine_inverse()
	var points: PackedVector3Array = job.arrays[Mesh.ARRAY_VERTEX]
	var seen := place * points
	var first: float = shape().first
	var step: float = shape().step
	var last := _narrow.size() - 1
	for i in seen.size():
		var p := seen[i]
		var row := clampi(int((p.z - first) / step), 0, last)
		var high := p.y - _middles[row]
		var near := _narrow[row]
		if p.x * p.x + high * high < near * near:
			continue                         # nowhere near the skin
		var out := Vector2(p.x, p.y - middle(p.z))
		var edge := skin(p.z, atan2(out.x, out.y), INSIDE)
		var most := Vector2(edge.x, edge.y - middle(p.z)).length()
		if out.length() > most and not _by_turret(p):
			out *= most / out.length()
			points[i] = back * Vector3(out.x, out.y + middle(p.z), p.z)
			job.moved = true
	job.arrays[Mesh.ARRAY_VERTEX] = points


## Under a turret, where the skin is cut away or covered.
func _by_turret(p: Vector3) -> bool:
	for key: String in turrets:
		var turret: Dictionary = turrets[key]
		if turret.has("wide") and Vector2(p.x - turret.at.x, p.z - turret.at.z).length() < float(turret.wide) + 0.06 and absf(p.y - turret.at.y) < 0.6:
			return true
	return false


func _open_to_the_sun() -> void:
	holes = BulletHoles.new(self)
	add_child(holes)


## Too low to stand up here.
func is_crawl(_at: Vector3) -> bool:
	return false


## Where someone crawling lands when they reach the end, or INF if they have not.
func crawl_end(_at: Vector3) -> Vector3:
	return Vector3.INF


## How high the eyes are where nobody can stand upright, such as under the
## B-29's tunnel, or 0 where they can.
func stoop(_at: Vector3) -> float:
	return 0.0


## Two people on different levels cannot reach each other or the same things: one is
## in the bomb bay, or in the B-17 below the pilots' deck or in the nose.
func level(at: Vector3) -> int:
	return 1 if stoop(at) > 0.0 else 0


## Where someone who stands beside a raised catwalk gets back onto it, or INF.
func step_up(_at: Vector3, _wish: Vector3) -> Vector3:
	return Vector3.INF


## Someone has fallen out of the plane.
func overboard(_at: Vector3) -> bool:
	return false


## Whether the closed bomb bay doors carry a person now.
func hold_floor(_yes: bool) -> void:
	pass


## Turns one of the round doors to the bomb bays, in radians.
func swing(_which: int, _turn: float) -> void:
	pass


## For the tests: has someone gone through a wall?
func is_outside(_at: Vector3) -> bool:
	return false


## looks: station -> Vector2(yaw, pitch), for everyone sitting down.
## points: station -> what its turrets should point at, measured in the plane.
## aims: turret -> station, from who_aims.
func update_stations(looks: Dictionary, points: Dictionary, aims: Dictionary, my_station: String, delta: float) -> void:
	var wanted: Dictionary = {}
	for key: String in aims:
		var way: Vector3 = points[aims[key]] - turrets[key].at
		wanted[key] = Vector2(atan2(-way.x, -way.z), atan2(way.y, Vector2(way.x, way.z).length()))
	for key: String in turrets:
		var turret: Dictionary = turrets[key]
		var goal: Vector2 = wanted.get(key, Vector2(turret.rest, 0.0))
		var asked := goal
		var aim := _aimed(key)
		if turret.has("turns"):
			goal.x = turret.rest + clampf(angle_difference(turret.rest, goal.x), -turret.turns, turret.turns)
			goal.y = clampf(goal.y, -turret.get("dips", turret.tilts), turret.tilts)
		if turret.has("hand"):
			aim = goal
		else:
			aim.x = rotate_toward(aim.x, goal.x, TURN_SPEED * delta)
			aim.y = move_toward(aim.y, goal.y, TURN_SPEED * delta)
			if not turret.has("turns") and wanted.has(key):
				# Never into the plane, not even while swinging past it.
				var least := clearance(key, aim.x)
				aim.y = clampf(aim.y, least, 1.45) if turret.up else clampf(aim.y, -1.45, -least)
		_aim[key] = aim
		_on_target[key] = wanted.has(key) and absf(asked.y - aim.y) < 0.05 and absf(angle_difference(aim.x, asked.x)) * cos(aim.y) < 0.05
		if not _pivots.has(key):
			continue
		var shown := aim
		if turret.has("hand"):
			# Exactly where the gunner looks. The sight computer's small
			# corrections are left out, or the ring would slide off the target.
			shown = looks.get(key.trim_suffix("_gun"), Vector2(turret.rest, 0.0))
		var pivot: Dictionary = _pivots[key]
		pivot.base.rotation.y = shown.x
		pivot.guns.rotation.x = shown.y
		for i in 2:
			pivot.kick[i] = move_toward(pivot.kick[i], 0.0, delta * 14.0)
			if i < pivot.barrels.size():
				pivot.barrels[i].position.z = 0.035 * pivot.kick[i]
	for station: String in _sights:
		var sight: Dictionary = _sights[station]
		var look: Vector2 = looks.get(station, Vector2(stations[station].get("face", 0.0), 0.0))
		var turn := Basis.from_euler(Vector3(look.y, look.x, 0))
		var eyes := eye(station, look)
		sight.node.transform = Transform3D(turn, eyes - turn.z * float(sight.reach))
		sight.glass.visible = station == my_station
		if sight.has("yoke"):
			sight.yoke.transform = Transform3D(Basis(Vector3.UP, look.x), sight.node.position - turn * Vector3(0, SightingStation.RISE * sight.size, 0))


func _aimed(key: String) -> Vector2:
	return _aim.get(key, Vector2(turrets[key].rest, 0.0))


func _pointing(key: String) -> Basis:
	return Basis.from_euler(Vector3(_aimed(key).y, _aimed(key).x, 0))


## Which station has each turret, by the rules of the real B-29. Each turret has a
## list of who may use it, the first in line first ("order"). Whoever is first and
## has a fighter in the sight or the trigger down has it, and once they let go it
## passes to the next one who does. With nobody busy it follows the first in line,
## except that a gunner who picked just that turret goes first.
## picks: station -> which of its turrets the gunner chose, counting from 1, or 0 for
## all of them. tracking: who has a fighter in the sight. looks: which way they look,
## since a turret on the roof is no use to someone who looks down.
func who_aims(manned: Array, shooting: Array = [], picks: Dictionary = {}, tracking: Array = [], looks: Dictionary = {}) -> Dictionary:
	var out := {}
	var rank := {}
	var sorted := manned.duplicate()
	sorted.sort()
	for station: String in sorted:
		var guns: Array = stations[station].get("turrets", [])
		var pick: int = picks.get(station, 0)
		for i in guns.size():
			if pick > 0 and i != pick - 1:
				continue
			var order: Array = turrets[guns[i]].get("order", [])
			var place := (order.find(station) if station in order else i) * 2
			if first.has(guns[i]) and first[guns[i]] != station and station in first.values() + ["left", "right"]:
				place += 5            # the switch is on the other blister
			var busy := (station in shooting or station in tracking) and (not looks.has(station) or bears(guns[i], looks[station]))
			place -= 1000 if busy else (100 if pick > 0 else 0)
			if not out.has(guns[i]) or place < rank[guns[i]]:
				out[guns[i]] = station
				rank[guns[i]] = place
	return out


## Whether a turret can point about this way.
func bears(key: String, look: Vector2) -> bool:
	var turret: Dictionary = turrets[key]
	if turret.has("turns"):
		return absf(angle_difference(turret.rest, look.x)) < turret.turns + 0.05 and absf(look.y) < turret.tilts + 0.05
	return look.y > -0.05 if turret.up else look.y < 0.05


## Where the switch for a turret is, and showing how the switches stand.
func switch_at(_turret: String) -> Vector3:
	return Vector3.ZERO


func throw_switches(_at_once := false) -> void:
	pass


## How far each turret must keep its guns above (or below) level so they never
## point at their own plane, for every direction around it. The real turrets had
## a metal cam that did the same.
func keep_clear(key: String) -> PackedFloat32Array:
	if _clear.has(key):
		return _clear[key]
	var turret: Dictionary = turrets[key]
	var sign_ := 1.0 if turret.up else -1.0
	var least := PackedFloat32Array()
	for i in CAM_STEPS:
		var yaw := i * TAU / CAM_STEPS
		var tilt := 0.0
		while tilt < 1.4 and _hits_self(turret.at, Basis.from_euler(Vector3(tilt * sign_, yaw, 0))):
			tilt += 0.03
		least.append(tilt)
	# Slope the edges, so the guns ride smoothly over whatever is in the way.
	var out := PackedFloat32Array()
	var slope := TAU / CAM_STEPS
	for i in CAM_STEPS:
		var most := 0.0
		for k in range(-30, 31):
			most = maxf(most, least[posmod(i + k, CAM_STEPS)] - maxf(absf(k) - 2.0, 0.0) * slope)
		out.append(most)
	_clear[key] = out
	return out


func _hits_self(from: Vector3, turn: Basis) -> bool:
	for box in hit_boxes:
		if (box.box as AABB).grow(0.15).intersects_segment(from - turn.z * 0.9, from - turn.z * 45.0):
			return true
	for box in keep_off:
		if box.grow(0.10).intersects_segment(from - turn.z * 0.4, from - turn.z * 45.0):
			return true
	return false


## Where a seated person's eyes are. At a window they swing with the gun, so they
## always look along its sights.
func eye(station: String, look: Vector2) -> Vector3:
	var gun: String = station + "_gun"
	var turn := Basis.from_euler(Vector3(look.y, look.x, 0))
	if turrets.has(gun):
		return turrets[gun].at + turn * (BEHIND_GUN + Vector3(0, 0, turrets[gun].get("back", 0.0)))
	var seat: Dictionary = stations[station]
	if seat.has("around"):
		return seat.around + Basis(Vector3.UP, look.x) * (seat.get("out", Vector3.ZERO) as Vector3) + turn * (seat.behind as Vector3)
	return stations[station].seat + Vector3(0, EYE_SEATED, 0)


## Whether this seat has no sight computer, so that aiming ahead is up to the gunner.
func by_eye(station: String) -> bool:
	return turrets.has(station + "_gun") or stations[station].get("by_eye", false)


## A gun jumps back a little with every round.
func kick(key: String, which: int) -> void:
	if _pivots.has(key):
		_pivots[key].kick[which] = 1.0


## The lowest the guns may point in this direction, as a distance from level.
func clearance(key: String, yaw: float) -> float:
	var cam := keep_clear(key)
	var at := fposmod(yaw / TAU, 1.0) * CAM_STEPS
	var i := int(at) % CAM_STEPS
	return lerpf(cam[i], cam[(i + 1) % CAM_STEPS], at - floorf(at))


## Whether a gun may be swung this way at all. Only matters to seats with "stops".
func may_point(station: String, look: Vector2) -> bool:
	for off: Vector2 in [Vector2.ZERO, Vector2(0.05, 0), Vector2(-0.05, 0), Vector2(0, 0.05), Vector2(0, -0.05)]:
		if _hits_self(turrets[station + "_gun"].at, Basis.from_euler(Vector3(look.y + off.y, look.x + off.x, 0))):
			return false
	return true


## Whether a turret points where its gunner wants, and not at its own plane.
func may_fire(key: String) -> bool:
	if not _on_target.get(key, false):
		return false
	return turrets[key].get("loose", false) or not _hits_self(turrets[key].at, _pointing(key))


## Remembers the model's surface, where a gun could hit it. Not part of the
## picture, so a PC without a screen has it too.
func _learn_own_shape() -> void:
	if not turrets.values().any(func(t: Dictionary) -> bool: return t.get("loose", false)):
		return
	var plane := Models.make(title)
	for part: MeshInstance3D in plane.find_children("*", "MeshInstance3D", true, false):
		var place := part.transform
		var above := part.get_parent()
		while above is Node3D:
			place = (above as Node3D).transform * place
			above = above.get_parent()
		_own_shape.append({"look": part.mesh.surface_get_material(0).resource_name, "mesh": part.mesh.generate_triangle_mesh(), "back": place.affine_inverse()})
	plane.free()


## What a round fired from inside the plane hits of the plane itself: part and at,
## or nothing. Parts are engine0 to engine3, left wing, right wing, tail and body.
func own_hit(from: Vector3, to: Vector3) -> Dictionary:
	var out := {}
	var least := INF
	for shape_: Dictionary in _own_shape:
		var back: Transform3D = shape_.back
		var found: Dictionary = (shape_.mesh as TriangleMesh).intersect_segment(back * from, back * to)
		if found.is_empty():
			continue
		var at: Vector3 = back.affine_inverse() * (found.position as Vector3)
		if from.distance_to(at) < least:
			least = from.distance_to(at)
			out = {"part": _part_at(at, shape_.look), "at": at}
	return out


func _part_at(at: Vector3, look: String) -> String:
	for box in hit_boxes:
		if (box.part as String).begins_with("engine") and (box.box as AABB).has_point(at):
			return box.part
	if look.ends_with("_tail") or look.ends_with("_fin"):
		return "tail"
	if absf(at.x) < 1.4:
		return "body"
	return "left wing" if at.x < 0.0 else "right wing"


## Where a bullet leaves the gun, and which way.
func barrel(key: String, which: int) -> Transform3D:
	var turn := _pointing(key)
	var side: float = turrets[key].apart * (which - 0.5)
	return Transform3D(turn, turrets[key].at + turn * Vector3(side, 0, -float(turrets[key].long)))


## Hangs a full load of one kind in the racks.
func load_bombs(kind: int) -> void:
	if kind == _kind and _places.size() == Bombs.total(title, kind):      # fewer with a Goblin in the rear bay
		return
	_kind = kind
	var old := _bomb_parts()
	for bomb in _racks:
		bomb.queue_free()
	_racks.clear()
	_places.clear()
	_places.assign(Bombs.hung(self, kind))
	if _places.size() < Bombs.total(title, kind):
		push_error("Not enough room for the bombs")
	if DisplayServer.get_name() == "headless":
		return
	for at in _places:
		var bomb := _bomb()
		bomb.position = at
		add_child(bomb)
		_racks.append(bomb)
	if holes:
		holes.swap(old, _bomb_parts())


func _bomb_parts() -> Array[Node]:
	var out: Array[Node] = []
	for bomb in _racks:
		out.append_array(bomb.find_children("*", "MeshInstance3D", true, false))
	return out


## How many bombs still hang in the racks.
func show_bombs(left: int) -> void:
	for i in _racks.size():
		_racks[i].visible = i >= _racks.size() - left


## Two curved doors, cut from the shape of the belly.
func _add_bay_doors(middle: float, long: float, wide: float, outside: Material) -> void:
	for side: float in [-1.0, 1.0]:
		var hinge := skin(middle, side * (PI - wide))
		var pivot := Node3D.new()
		pivot.position = hinge
		add_child(pivot)
		var st := [SurfaceTool.new(), SurfaceTool.new()]
		const ROWS := 6
		for face in 2:
			st[face].begin(Mesh.PRIMITIVE_TRIANGLES)
			for along in 8:
				var z0 := middle + (along / 8.0 - 0.5) * long
				var z1 := z0 + long / 8.0
				for row in ROWS:
					var a0 := side * (PI - wide * row / ROWS)
					var a1 := side * (PI - wide * (row + 1) / ROWS)
					var inset := 0.0 if face == 0 else 0.035
					var p := [skin(z0, a0, inset), skin(z1, a0, inset), skin(z1, a1, inset), skin(z0, a1, inset)]
					var order: Array = [0, 1, 2, 0, 2, 3] if (side > 0.0) == (face == 0) else [0, 2, 1, 0, 3, 2]
					for k: int in order:
						st[face].set_uv(Vector2(p[k].z, p[k].x))
						st[face].add_vertex(p[k] - hinge)
			st[face].index()
			st[face].generate_normals()
			var paint: Material = outside if face == 0 else Materials.painted(INTERIOR_PAINT, 0.3, 0.15, 0.6, true)
			var mesh := _commit(st[face], "bay_door", paint)
			mesh.reparent(pivot, false)
			mesh.layers = OUTSIDE_LAYER
		pivot.visible = false
		_bay_doors.append([pivot, side])


## Only the B-29 can hang one in its rear bay.
func carry_fighter(_yes: bool) -> void:
	pass


## The bomb bay doors, from 0 closed to 1 open.
func show_doors(open: float) -> void:
	for look in _bay_looks:
		look.set_shader_parameter("bay_open", open > 0.01)
	for door in _bay_doors:
		door[0].visible = open > 0.01 or door.size() > 2        # its ribs show from inside too
		door[0].rotation.z = smoothstep(0.0, 1.0, open) * door[1] * 1.65


## Where bomb number so-and-so hangs.
func rack(number: int) -> Vector3:
	return _places[number] if number < _places.size() else Vector3.ZERO


## One bomb of the kind aboard, with its nose ahead.
func _bomb() -> Node3D:
	var out := Node3D.new()
	if _kind == Bombs.USUAL:       # the model lies with its nose towards +Z
		_prop("bomb_500lb", Vector3(0, -0.18, 0), Basis(Vector3.UP, PI)).reparent(out, false)
	else:
		var body := MeshInstance3D.new()
		body.mesh = Bombs.mesh(_kind)
		out.add_child(body)
	for part: Node3D in out.get_children():
		part.transform = Transform3D(Basis.from_scale(Vector3(1, 1, Bombs.length(title, _kind) / float(Bombs.KINDS[_kind].long)))) * part.transform
	return out


## A copy of a bomb to drop.
func loose_bomb() -> Node3D:
	var out := _bomb()
	for part: Node in out.find_children("*", "MeshInstance3D", true, false):
		part.layers = OUTSIDE_LAYER
	return out


## A dead engine's propeller stands still, feathered. On the ground, with all of them
## off, the blades are set for starting.
func show_engines(health: PackedFloat32Array) -> void:
	var parked := true
	for one in health:
		parked = parked and one <= 0.0
	for i in _discs.size():
		_discs[i].visible = health[i] > 0.0
		_still[i][0].visible = health[i] <= 0.0 and parked
		_still[i][1].visible = health[i] <= 0.0 and not parked


func _engine_boxes(size: Vector3) -> void:
	var hubs: Array = shape().engines
	for i in hubs.size():
		hit_boxes.append({"part": "engine%d" % i, "box": AABB(Vector3(hubs[i][0], hubs[i][1], hubs[i][2]) - Vector3(size.x * 0.5, size.y * 0.5, 0), size)})


# --- shape -----------------------------------------------------------------

func shape() -> Dictionary:
	if _shape.is_empty():
		_shape = JSON.parse_string(FileAccess.get_file_as_string("res://assets/models/%s.json" % shape_file))
	return _shape


## Tells the smoke and spark shaders where the cabin is, so they stay out of it.
func _fence_off_cabin() -> void:
	var rows: Array = shape().rows
	var image := Image.create_empty(SIDES, rows.size(), false, Image.FORMAT_RGF)
	for y in rows.size():
		for x in SIDES:
			image.set_pixel(x, y, Color(rows[y].r[x], rows[y].y, 0.0))
	_fence = ImageTexture.create_from_image(image)
	RenderingServer.global_shader_parameter_set("hull_skin", _fence)
	RenderingServer.global_shader_parameter_set("hull_rows", Vector3(shape().first, shape().step, rows.size()))


## How high the middle of the fuselage is.
func middle(z: float) -> float:
	var rows: Array = shape().rows
	var along := clampf((z - shape().first) / shape().step, 0.0, rows.size() - 1.001)
	return lerpf(rows[int(along)].y, rows[int(along) + 1].y, along - floorf(along))


## Point on the skin. Angle 0 is the top, positive goes to the right wing.
func skin(z: float, angle: float, inset := 0.0) -> Vector3:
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


## The skin beside a point, on the left or right. out is how far it stands off.
func _beside(side: float, y: float, z: float, out := 0.0) -> Vector3:
	var center := middle(z)
	var p := skin(z, PI * 0.5 * side, -out)
	for i in 5:
		p = skin(z, acos(clampf((y - center) / Vector2(p.x, p.y - center).length(), -1.0, 1.0)) * side, -out)
	return p


## True where there is glass, or within one step of it.
func is_window(z: float, angle: float, wide := 1) -> bool:
	var rows: Array = shape().rows
	var row := roundi((z - shape().first) / shape().step)
	var i := roundi((angle + PI) / TAU * SIDES)
	for dz: int in [-1, 0, 1]:
		for da in range(-wide, wide + 1):
			if (rows[clampi(row + dz, 0, rows.size() - 1)].glass as String)[posmod(i + da, SIDES)] == "1":
				return true
	return false


# --- building blocks --------------------------------------------------------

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


## Equipment made for this game. The files only hold shapes, so each piece is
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
			"enamel": Materials.painted(Color(0.27, 0.31, 0.24), 0.22, 0.1, 0.62), "alloy": _kit.look("alloy"), "canvas": _kit.look("leather"),
			"khaki": _kit.look("leather"), "veneer": _kit.look("wood"), "blued": _gunmetal(0.085), "worn": _gunmetal(0.20),
			"boot": _kit.look("leather"), "copper": Materials.painted(Color(0.42, 0.24, 0.14), 0.1, 0.7, 0.45), "rubber": _kit.look("rubber"),
			"seam": _kit.look("steel"), "belly": Materials.painted(Color(0.50, 0.50, 0.47), 0.25, 0.10, 0.60), "glass": Materials.glass(),
		}
	var node: Node3D = (load("res://assets/models/prop_%s.glb" % title) as PackedScene).instantiate()
	for part: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		part.material_override = _paints[part.mesh.surface_get_material(0).resource_name.trim_prefix("prop_")]
	node.transform = Transform3D(turn.scaled(Vector3.ONE * size), at)
	add_child(node)
	return node


## A first aid kit on the wall. Its back is at the place given.
func _add_first_aid(at: Vector3, facing: float) -> void:
	for part in first_aid_kit():
		part.transform = Transform3D(Basis(Vector3.UP, facing), at) * part.transform


## The pouch, its flap and the roll of gauze.
func first_aid_kit() -> Array[Node3D]:
	return [_prop("first_aid_pouch", Vector3.ZERO), _prop("first_aid_flap", Vector3(0, 0.10, 0.09)), _prop("first_aid_bandage", Vector3(-0.05, 0.04, 0.05))]


## The gun that ChatGPT made, on a post. "at" is where the gun tilts. Returns
## the part that turns and, inside it, the part that tilts.
func _add_waist_gun(at: Vector3, foot: Vector3) -> Array[Node3D]:
	var low := Vector3(0, -GUN_TILTS_AT, 0)
	_prop("waist_gun_post", at + low)
	_kit.tube("olive", foot, at + low, 0.09, 0.07, 24)
	_kit.tube("olive", foot, foot + Vector3(0, 0.03, 0), 0.12, 0.11, 24)
	var swing := Node3D.new()
	var tilt := Node3D.new()
	add_child(swing)
	swing.position = at
	swing.add_child(tilt)
	var back := Basis(Vector3.UP, PI)      # the model faces the other way
	_prop("waist_gun_yoke", low, back).reparent(swing, false)
	var gun := _prop("waist_gun_top", low, back)
	for part: MeshInstance3D in gun.find_children("*", "MeshInstance3D", true, false):
		if part.mesh.surface_get_material(0).resource_name == "prop_wood":
			part.material_override = _kit.look("leather")      # darker grips
	gun.reparent(tilt, false)
	swing.set_meta("model", gun)
	return [swing, tilt]


## The gun at a side window, with its ammunition hanging on the left.
func _add_window_gun(key: String, foot: Vector3) -> void:
	var gun := _add_waist_gun(turrets[key].at, foot)
	var kit := MeshKit.new()
	kit.material("olive", _kit.look("olive"))
	kit.material("steel", _kit.look("steel"))
	kit.box("olive", Vector3(-0.132, -0.075, 0.05), Vector3(0.095, 0.150, 0.190))
	kit.box("steel", Vector3(-0.132, 0.003, 0.05), Vector3(0.101, 0.010, 0.196))
	for z: float in [-0.02, 0.12]:
		kit.box("steel", Vector3(-0.132, -0.075, z), Vector3(0.100, 0.156, 0.012))
	kit.finish(gun[1])
	_add_grips(key.trim_suffix("_gun"), gun[1], gun[0].get_meta("model"), Vector3(0.108, 0.397, -0.251), "grip")
	_pivots[key] = {"base": gun[0], "guns": gun[1], "barrels": [], "kick": [0.0, 0.0]}


func _pivot(key: String) -> Dictionary:
	if not _pivots.has(key):
		var base := Node3D.new()
		var guns := Node3D.new()
		add_child(base)
		base.add_child(guns)
		base.position = turrets[key].at
		_pivots[key] = {"base": base, "guns": guns, "barrels": [], "kick": [0.0, 0.0]}
	return _pivots[key]


## Tells where the hands go on a gun or sight. node: the part they move with, which
## points to -Z. model and spot: the grip on the right, in that model. post: which
## hands fit round it, see POSTS in tools/prepare_pistol.py.
func _add_grips(station: String, node: Node3D, model: Node3D, spot: Vector3, post: String) -> void:
	var out: Array[Transform3D] = []
	for side: float in [-1.0, 1.0]:
		var at := model.transform * (spot * Vector3(side, 1, 1))
		if signf(at.x) != side:       # the model faces the other way
			at = model.transform * (spot * Vector3(-side, 1, 1))
		out.append(Transform3D(Basis.IDENTITY, at))
	_grips[station] = {"node": node, "at": out, "post": post}


## What the hands of whoever sits here hold: post, left and right, or nothing.
func grips(station: String) -> Dictionary:
	var have: Dictionary = _grips.get(station, {})
	if have.is_empty() or not is_instance_valid(have.node):
		return {}
	var node: Node3D = have.node
	return {"post": have.post, "left": node.global_transform.orthonormalized() * (have.at[0] as Transform3D), "right": node.global_transform.orthonormalized() * (have.at[1] as Transform3D)}


## A glowing ring that swings with the gunner's eyes; the turrets follow it.
func _add_sight(station: String, size: float, reach: float) -> void:
	var node := Node3D.new()
	add_child(node)
	var glass := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.146, 0.129) * SIGHT_SIZE * size
	glass.mesh = quad
	var ring := ShaderMaterial.new()
	ring.shader = preload("res://shaders/reticle.gdshader")
	ring.set_shader_parameter("tint", Vector3.ZERO)
	glass.material_override = ring
	node.add_child(glass)
	_sights[station] = {"node": node, "glass": glass, "reach": reach}


## The B-29's pedestal sight. Where it hinges comes from the station. Returns
## the part that turns with it.
func _add_station(station: String, size: float) -> Node3D:
	var behind: Vector3 = stations[station].behind
	var node := Node3D.new()
	var yoke := Node3D.new()
	add_child(node)
	add_child(yoke)
	node.add_child(SightingStation.head(self, size))
	yoke.add_child(SightingStation.yoke(self, size))
	var glass := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = SightingStation.GLASS * size
	glass.mesh = quad
	var dots := ShaderMaterial.new()
	dots.shader = preload("res://shaders/dot_ring.gdshader")
	dots.set_shader_parameter("spread", quad.size * 0.5 / behind.z)
	glass.material_override = dots
	node.add_child(glass)
	# A knob on either side, which the hands lie over.
	var knobs: Array[Transform3D] = []
	for side: float in [-1.0, 1.0]:
		knobs.append(Transform3D(Basis(Vector3.BACK, PI * 0.5 * side), Vector3((SightingStation.WHEEL * size + 0.012) * side, -SightingStation.RISE * size, 0)))
	_grips[station] = {"node": node, "at": knobs, "post": "grip_thick" if size > 0.85 else "grip"}
	_sights[station] = {"node": node, "yoke": yoke, "glass": glass, "reach": behind.z, "size": size, "dots": dots, "ring": 0.035}
	return yoke


## Closes the ring of dots round a fighter whose wings look this wide, in
## radians from the middle. 0 is no fighter.
func frame_target(station: String, wide: float, delta: float) -> void:
	var sight: Dictionary = _sights.get(station, {})
	if sight.has("dots"):
		sight.ring = lerpf(sight.ring, clampf(wide, 0.011, 0.085) if wide > 0.0 else 0.035, 1.0 - exp(-delta * 7.0))
		sight.dots.set_shader_parameter("ring", sight.ring)


## A small reflector sight round the glowing ring: the glass in a steel frame, and
## the lamp in a box below it.
func _add_reflector(station: String) -> void:
	var kit := MeshKit.new()
	kit.material("steel", _kit.look("steel"))
	kit.material("dark", Materials.painted(Color(0.035, 0.035, 0.036), 0.10, 0.20, 0.55))
	var wide: Vector2 = (_sights[station].glass.mesh as QuadMesh).size * 0.5
	for x: float in [-1.0, 1.0]:
		kit.tube("steel", Vector3(wide.x * x, -wide.y, 0), Vector3(wide.x * x, wide.y, 0), 0.0035, -1.0, 8)
	kit.tube("steel", Vector3(-wide.x, wide.y, 0), Vector3(wide.x, wide.y, 0), 0.0035, -1.0, 8)
	kit.box("dark", Vector3(0, -wide.y - 0.020, 0), Vector3(wide.x * 2.0 + 0.008, 0.040, 0.050))
	kit.tube("dark", Vector3(0, -wide.y - 0.040, 0), Vector3(0, -wide.y - 0.110, 0), 0.027, 0.022, 24)
	kit.tube("steel", Vector3(0, -wide.y - 0.110, 0), Vector3(0, -wide.y - 0.40, -0.05), 0.011, -1.0, 12)
	for x: float in [-1.0, 1.0]:
		kit.tube("steel", Vector3(x * wide.x * 0.7, -wide.y - 0.020, 0.025), Vector3(x * wide.x * 0.7, -wide.y - 0.020, 0.031), 0.006, -1.0, 12)
	kit.finish(_sights[station].node)


## A wall across the plane with a round hole in it, seen from both sides.
func _wall_with_hole(hole: Vector3, wide: float, porthole := Vector3.ZERO) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in SIDES:
		var a0 := i * TAU / SIDES - PI
		var a1 := a0 + TAU / SIDES
		var i0 := hole + Vector3(sin(a0), cos(a0), 0) * wide
		var i1 := hole + Vector3(sin(a1), cos(a1), 0) * wide
		var o0 := _to_skin(hole, a0, hole.z)
		var o1 := _to_skin(hole, a1, hole.z)
		for face: float in [1.0, -1.0]:
			var points := [o0, o1, i1, o0, i1, i0] if face < 0.0 else [o0, i1, o1, o0, i0, i1]
			for p: Vector3 in points:
				st.set_normal(Vector3(0, 0, face))
				st.set_uv(Vector2(p.x, p.y))
				st.add_vertex(p + Vector3(0, 0, 0.012 * face))
	var paint := Materials.painted(INTERIOR_PAINT, 0.22, 0.12, 0.58, true)
	paint.set_shader_parameter("porthole", porthole)
	_commit(st, "wall", paint)


## From a point inside the hull, straight out to the skin.
func _to_skin(from: Vector3, angle: float, z: float) -> Vector3:
	var out := Vector3(sin(angle), cos(angle), 0)
	var near := 0.0
	var far := 3.2
	for step in 18:
		var mid := (near + far) * 0.5
		var p := from + out * mid
		var center := middle(z)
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


## A round pressure door with a small window. key: what it is painted with.
func _add_round_door(at: Vector3, faces: float, key := "olive", glass := false) -> void:
	_ring("frame", at, 0.46, 0.035)
	var back := at - Vector3(0, 0, 0.012 * faces)
	_kit.tube(key, back, back - Vector3(0, 0, 0.022 * faces), 0.43, -1.0, 48)
	var face := back - Vector3(0, 0, 0.024 * faces)
	for i in 6:
		var a := i * TAU / 6.0 + 0.26
		var out := Vector3(sin(a), cos(a), 0)
		_kit.bar("frame", face + out * 0.17, face + out * 0.42, 0.035, 0.018, Vector3(0, 0, -faces))
		_kit.box("steel", at + out * 0.44 - Vector3(0, 0, 0.045 * faces), Vector3(0.05, 0.05, 0.03), Basis(Vector3.BACK, -a))
	_ring("steel", face, 0.13, 0.018)
	_kit.tube("pane" if glass else "rubber", face, face - Vector3(0, 0, 0.004 * faces), 0.115, -1.0, 32)
	_kit.tube("steel", face + Vector3(0.24, -0.06, 0), face + Vector3(0.24, 0.06, -0.03 * faces), 0.011)


## The model's rear body has a gap under the fin and hairline cracks, which
## nobody was meant to see from inside. This closes them.
## holes: more places to leave open, as [middle, how far round it].
func _add_lining(paint: Material, from: float, to: float, holes: Array = []) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var z := from
	while z < to:
		var next := minf(z + 0.1, to)
		for i in SIDES:
			var a0 := i * TAU / SIDES - PI
			var a1 := a0 + TAU / SIDES
			var p := [skin(z, a0, 0.014), skin(next, a0, 0.014), skin(next, a1, 0.014), skin(z, a1, 0.014)]
			if holes.any(func(hole: Array) -> bool: return (hole[0] as Vector3).distance_to((p[0] + p[2]) * 0.5) < hole[1]):
				continue
			for k: int in [0, 2, 1, 0, 3, 2]:
				st.set_uv(Vector2.ZERO)
				st.add_vertex(p[k])
		z += 0.1
	st.index()
	st.generate_normals()
	_commit(st, "lining", paint).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _glow(color: Color, strength: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color * 0.15
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = strength
	m.roughness = 0.2
	return m


func _gunmetal(shade: float) -> ShaderMaterial:
	return Materials.painted(Color(shade, shade * 1.02, shade * 1.05), 0.25, 0.55, 0.42)


func _commit(st: SurfaceTool, title: String, mat: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = title
	node.mesh = st.commit()
	node.material_override = mat
	add_child(node)
	return node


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
	_kit.material("cushion", Materials.painted(Color(0.36, 0.38, 0.27), 0.0, 0.0, 0.92))
	_kit.material("rubber", Materials.painted(Color(0.12, 0.12, 0.12), 0.0, 0.0, 0.85))


func _add_bulkhead(z: float, floor_at: float, door := true) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var low := floor_at
	var high := floor_at + 1.84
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


## A steel bucket seat on rails, with worn cushions, armor plate and belts.
func _add_seat(kit: MeshKit, seat: Vector3) -> void:
	for x: float in [-0.17, 0.17]:
		kit.tube("steel", seat + Vector3(x, 0.02, -0.24), seat + Vector3(x, 0.02, 0.30), 0.014)
		kit.tube("steel", seat + Vector3(x, 0.02, -0.16), seat + Vector3(x, 0.54, -0.10), 0.014)
		kit.tube("steel", seat + Vector3(x, 0.02, 0.24), seat + Vector3(x, 0.54, 0.16), 0.014)
	kit.box("olive", seat + Vector3(0, 0.555, 0.0), Vector3(0.46, 0.03, 0.46))
	for x: float in [-0.225, 0.225]:
		kit.box("olive", seat + Vector3(x, 0.63, 0.03), Vector3(0.016, 0.17, 0.40))
	kit.pill("leather", seat + Vector3(-0.12, 0.61, -0.02), seat + Vector3(0.12, 0.61, -0.02), 0.055)
	kit.pill("leather", seat + Vector3(-0.12, 0.61, -0.13), seat + Vector3(0.12, 0.61, -0.13), 0.055)
	kit.pill("leather", seat + Vector3(-0.12, 0.61, 0.09), seat + Vector3(0.12, 0.61, 0.09), 0.055)
	for i in 5:
		var up := 0.72 + i * 0.105
		kit.pill("leather", seat + Vector3(-0.14, up, 0.20 + i * 0.012), seat + Vector3(0.14, up, 0.20 + i * 0.012), 0.056)
	var lean := Basis(Vector3.RIGHT, 0.115)
	# Curved steel back with rounded shoulders, and a headrest on two posts.
	var last := 0.0
	for i in 17:
		var t := i / 16.0
		var half := 0.225 * pow(maxf(0.0, 1.0 - pow(t, 5.0)), 0.5)
		var y := 0.62 + t * 0.58
		for x: float in [-1.0, 1.0]:
			if half > 0.02:
				kit.box("olive", seat + Vector3(x * half * 0.5, y, 0.262 + t * 0.055 - half * 0.10),
					Vector3(half + 0.01, 0.040, 0.012), lean * Basis(Vector3.UP, x * 0.22))
				if i > 0:
					kit.tube("steel", seat + Vector3(x * last, y - 0.03625, 0.235 + t * 0.055), seat + Vector3(x * half, y, 0.238 + t * 0.055), 0.008, -1.0, 6)
		last = half
	for x: float in [-0.07, 0.07]:
		kit.tube("steel", seat + Vector3(x, 1.12, 0.300), seat + Vector3(x, 1.31, 0.318), 0.009)
	kit.pill("leather", seat + Vector3(-0.09, 1.33, 0.305), seat + Vector3(0.09, 1.33, 0.305), 0.048)
	for x: float in [-0.10, 0.10]:
		kit.box("canvas", seat + Vector3(x, 0.92, 0.300), Vector3(0.042, 0.50, 0.006), lean)


## A turning propeller, drawn as a blurred disc.
func _add_propeller(at: Vector3, wide: float, blades: int) -> void:
	var disc := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(wide, wide)
	disc.mesh = quad
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/propeller.gdshader")
	mat.set_shader_parameter("blades", float(blades))
	_discs.append(disc)
	disc.material_override = mat
	disc.position = at
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(disc)
	var pair := []
	for feathered: bool in [false, true]:
		var node := MeshInstance3D.new()
		node.mesh = Propeller.blades(blades, wide, feathered)
		node.position = at
		node.rotation.z = 0.35 + _discs.size() * 1.9      # they never stop alike
		node.layers = OUTSIDE_LAYER
		node.visible = false
		add_child(node)
		pair.append(node)
	_still.append(pair)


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
		if not _gauges.has(key):
			_gauges[key] = []
		_gauges[key].append(mat)


func update_gauges(s: FlightState) -> void:
	if _gauges.is_empty():
		return
	var climb := FlightModel.climb_rate(s)
	_set_gauge("speed", "value", s.speed * 2.237 / 300.0)
	_set_gauge("altitude", "value", s.altitude * 3.2808 / 30000.0)
	_set_gauge("heading", "value", fposmod(s.heading / TAU + 0.5, 1.0))
	_set_gauge("climb", "value", 0.5 + climb / 50.0)
	_set_gauge("throttle", "value", s.throttle)
	_set_gauge("horizon", "bank", s.bank)
	_set_gauge("horizon", "pitch", s.pitch)


func _set_gauge(key: String, what: String, value: float) -> void:
	for mat: ShaderMaterial in _gauges.get(key, []):
		mat.set_shader_parameter(what, value)


## Whether someone who passes out here stays slumped in the seat. Those who
## stand at their guns fall down.
func slumps(station: String) -> bool:
	return station != "" and not stations[station].get("stand", false)


func _solid(body: StaticBody3D, center: Vector3, size: Vector3, turn := Basis.IDENTITY) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.transform = Transform3D(turn, center)
	body.add_child(shape)
