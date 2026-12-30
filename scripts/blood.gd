class_name Blood
extends Node
## Blood where people were hit, along the way they walked, and under those who stay put.
##
## The host decides that something bled and tells everyone the place. Each PC then
## looks up by itself which surfaces that reaches. The place alone settles how it
## looks, so it is the same for all. Someone who joins later gets the list of places.
##
## All marks are one MultiMesh with a fixed number of slots. The oldest go first.

const MOST := 640                       # marks at once
enum { DROP, SPATTER, POOL }
const TAKES := [2, 20, 1]               # how many slots one of each kind uses
const FIELDS := 9                       # numbers to describe one
enum { ROUND, BLOT, RUN, PUDDLE }       # shapes in the shader

const FAR_APART := 0.50                 # meters between drops from a light wound
const CLOSE := 0.11                     # and from a bad one
const HOP := 0.35                       # further than this in one step is a change of seat
const STILL := 4.0                      # seconds in one spot before a pool starts
const STILL_WITHIN := 0.30
const GROWS := 2.5                      # seconds between two steps of a pool
const SMALLEST := 0.055
const LARGEST := 0.27
const SEND_EVERY := 0.25
const BUDGET := 1200                    # microseconds in one frame to look up surfaces
const REACH := 2.4
const TRIES := 9                        # spots to look at for a pool
const CLOTHES := 4                      # a layer for the airmen's clothes only


class Stain:
	var kind := DROP
	var at := Vector3.ZERO
	var way := Vector3.ZERO             # which way the shot went, or x = 1 for a pool under a seat
	var size := 0.0
	var born := 0.0
	var slot := 0
	var shown := 0.0                    # how wide a pool looks now
	var room := 0.0                     # and how wide it may get here
	var spot := Transform3D()


var game: Node
var stains: Array[Stain] = []
var first := 0                          # the number of the oldest one, counted from the start of the flight

var _next_slot := 0
var _used := 0
var _fresh := PackedFloat32Array()      # not told yet
var _send_timer := 0.0
var _trails: Dictionary = {}            # id -> {last, gone, next, rest, still, pool, grow}
var _dice := RandomNumberGenerator.new()

var _marks: MultiMesh                   # these are not on a PC without a screen
var _look: ShaderMaterial
var _todo: Array[Array] = []            # stain and which of its marks
var _growing: Array[Stain] = []
var _hull: Hull
var _solid: Array[Dictionary] = []      # what blood can land on
var _cloth: Texture2D
var _dressings: Dictionary = {}         # id -> the stains on their clothes


func _ready() -> void:
	name = "Blood"
	if DisplayServer.get_name() == "headless":
		return
	_look = ShaderMaterial.new()
	_look.shader = preload("res://shaders/blood.gdshader")
	_look.set_shader_parameter("noise", Materials.noise())
	var sheet := PlaneMesh.new()
	sheet.size = Vector2(2, 2)
	_marks = MultiMesh.new()
	_marks.transform_format = MultiMesh.TRANSFORM_3D
	_marks.use_custom_data = true
	_marks.mesh = sheet
	_marks.instance_count = MOST
	var node := MultiMeshInstance3D.new()
	node.multimesh = _marks
	node.material_override = _look
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-3, -4, -18), Vector3(6, 8, 36))
	add_child(node)
	_cloth = _draw_cloth()
	_wipe()


func clear() -> void:
	stains.clear()
	first = 0
	_next_slot = 0
	_used = 0
	_fresh.clear()
	_trails.clear()
	_wipe()
	for id: int in _dressings.keys():
		_undress(id)


## Takes every mark off the picture.
func _wipe() -> void:
	_todo.clear()
	_growing.clear()
	if _marks:
		for i in MOST:
			_marks.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
		_marks.visible_instance_count = 0


func forget(id: int) -> void:
	_trails.erase(id)
	_dressings.erase(id)


# --- the host's side ---------------------------------------------------------

## Someone was hit here by something that flew this way.
func spatter(id: int, at: Vector3, way: Vector3, harm: float) -> void:
	var member: CrewMember = game.crew[id]
	if member.seated and game.hull.stations[member.station].get("hidden", false):
		return                                # closed up in the ball turret, which turns
	_note(SPATTER, at, way.normalized(), clampf(harm / 50.0, 0.3, 1.2))
	_send()


func _note(kind: int, at: Vector3, way: Vector3, size: float) -> void:
	_fresh.append_array(PackedFloat32Array([kind, at.x, at.y, at.z, way.x, way.y, way.z, size, 0.0]))


func _send() -> void:
	_send_timer = 0.0
	if not _fresh.is_empty():
		var now := _fresh
		_fresh = PackedFloat32Array()
		fell.rpc(now)


## How badly someone bleeds, from 0 to 1. Nobody who is bandaged does.
func leaks(id: int) -> float:
	var p: Dictionary = game.wounds.people.get(id, {})
	if p.is_empty() or p.dressed:
		return 0.0
	if p.dead:
		return 1.0 if game.wounds._slept.get(id, 0.0) < 25.0 else 0.0
	if p.down:
		return 1.0 if p.bleed > 0.0 else 0.0
	var bleed: float = p.bleed
	var health: float = p.health
	return clampf(bleed / 0.7 * 0.6 + (1.0 - health / 100.0) * 0.5, 0.1, 1.0) if bleed > 0.0 else 0.0


func _physics_process(delta: float) -> void:
	if not game._aboard or not Net.is_host() or game.mission.step == Mission.OVER and game.mission.on:
		return
	for id: int in game.wounds.people:
		var bad := leaks(id)
		if bad <= 0.0 or not game.crew.has(id) or game.crew[id].falling:
			_trails.erase(id)
		else:
			_follow(game.crew[id], bad, delta)
	_send_timer += delta
	if _send_timer >= SEND_EVERY:
		_send()


func _follow(member: CrewMember, bad: float, delta: float) -> void:
	var at := member.shown_position()
	if not _trails.has(member.id):
		_trails[member.id] = {"last": at, "gone": 0.0, "next": 0.15, "rest": at, "still": 0.0, "pool": -1, "grow": 0.0}
	var t: Dictionary = _trails[member.id]
	var step := Vector2(at.x - t.last.x, at.z - t.last.z).length()
	t.last = at
	if at.distance_to(t.rest) > STILL_WITHIN:
		t.rest = at
		t.still = 0.0
		t.pool = -1
	t.still += delta
	if not member.seated and step < HOP:
		t.gone += step
		if t.gone >= t.next:
			t.gone = 0.0
			t.next = lerpf(FAR_APART, CLOSE, bad) * _dice.randf_range(0.6, 1.4)
			var beside := Vector3(_dice.randf_range(-0.13, 0.13), 0.0, _dice.randf_range(-0.13, 0.13))
			_note(DROP, at + beside, Vector3.ZERO, lerpf(0.011, 0.024, bad) * _dice.randf_range(0.7, 1.3))
	if t.still < STILL or member.seated and game.hull.stations[member.station].get("hidden", false):
		return
	if t.pool < 0:
		_start_pool(member, t)
		return
	t.grow += delta
	if t.grow < GROWS:
		return
	t.grow = 0.0
	var stain := _numbered(t.pool)
	if stain == null:
		t.pool = -1                           # that one is gone by now
	elif stain.size < lerpf(0.13, LARGEST, bad):
		# Slower the wider it is.
		swelled.rpc(t.pool, minf(stain.size + bad * 0.0022 / stain.size, LARGEST))


func _start_pool(member: CrewMember, t: Dictionary) -> void:
	var at := member.shown_position()
	if member.down and not member.seated:
		if game.hull.is_crawl(at):
			at += Vector3(0.0, 0.0, -0.2)
		else:
			var room := member.lying_room(at)
			at += (room[0] as Vector3) + (room[1] as Basis) * Vector3(-0.27, 0.0, 0.30)     # by the arm that was hit
	# Someone who comes back to an old one makes it bigger.
	for i in stains.size():
		if stains[i].kind == POOL and stains[i].at.distance_to(at) < 0.25:
			t.pool = first + i
			return
	_send()
	t.pool = first + stains.size()
	_note(POOL, at, Vector3(1.0 if member.seated else 0.0, 0, 0), SMALLEST)
	_send()


func _numbered(which: int) -> Stain:
	return stains[which - first] if which >= first and which < first + stains.size() else null


# --- messages from the host ----------------------------------------------------

@rpc("authority", "call_local", "reliable")
func fell(data: PackedFloat32Array) -> void:
	if Net.is_host():
		_add_all(data)
	else:
		Net.receive(true, func() -> void: _add_all(data))


## A pool got wider.
@rpc("authority", "call_local", "reliable")
func swelled(which: int, size: float) -> void:
	var show_it := func() -> void:
		var stain := _numbered(which)
		if stain:
			stain.size = size
			if stain.shown > 0.0 and not _growing.has(stain):
				_growing.append(stain)
	if Net.is_host():
		show_it.call()
	else:
		Net.receive(true, show_it)


## Everything so far, for someone who joins later.
func pack() -> Array:
	var data := PackedFloat32Array()
	for s in stains:
		data.append_array(PackedFloat32Array([s.kind, s.at.x, s.at.y, s.at.z, s.way.x, s.way.y, s.way.z, s.size, Net.now() - s.born]))
	return [first, data]


func apply(data: Array) -> void:
	clear()
	first = data[0]
	_add_all(data[1])


func _add_all(data: PackedFloat32Array) -> void:
	for i in range(0, data.size() - FIELDS + 1, FIELDS):
		var s := Stain.new()
		s.kind = clampi(int(data[i]), 0, TAKES.size() - 1)
		s.at = Vector3(data[i + 1], data[i + 2], data[i + 3])
		s.way = Vector3(data[i + 4], data[i + 5], data[i + 6])
		s.size = data[i + 7]
		s.born = Net.now() - data[i + 8]
		_add(s)


func _add(s: Stain) -> void:
	var takes: int = TAKES[s.kind]
	while _used + takes > MOST:
		var old: Stain = stains.pop_front()
		first += 1
		_used -= TAKES[old.kind]
		_growing.erase(old)
		if _marks:
			for k: int in TAKES[old.kind]:
				_marks.set_instance_transform((old.slot + k) % MOST, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
	s.slot = _next_slot
	_next_slot = (_next_slot + takes) % MOST
	_used += takes
	stains.append(s)
	if _marks:
		_look_up(s)


func _look_up(s: Stain) -> void:
	for k: int in TRIES if s.kind == POOL else TAKES[s.kind]:
		_todo.append([s, k])


# --- finding the surfaces --------------------------------------------------------

func _process(delta: float) -> void:
	if _marks == null:
		return
	_look.set_shader_parameter("now", Net.now())
	_stain_clothes()
	if game.hull != _hull:
		# Another plane, so everything lands somewhere else.
		_hull = game.hull
		_solid.clear()
		_wipe()
		for s in stains:
			s.room = 0.0
			s.shown = 0.0
			_look_up(s)
	_swell(delta)
	if _todo.is_empty() or not _learned():
		return
	var until := Time.get_ticks_usec() + BUDGET
	var done := 0
	while done < _todo.size() and (done == 0 or Time.get_ticks_usec() < until):
		var s: Stain = _todo[done][0]
		var k: int = _todo[done][1]
		done += 1
		if stains.has(s):
			_make(s, k)
	_todo = _todo.slice(done)


## The bullet holes have already listed everything solid in the cabin.
func _learned() -> bool:
	if not _solid.is_empty():
		return true
	if _hull.holes == null or not _hull.holes._to_learn.is_empty():
		return false
	for thing in _hull.holes._inside:
		if _stays(thing.node):
			_solid.append(thing)
	return true


## Not something that turns, slides, is dropped, or is made of glass.
func _stays(node: MeshInstance3D) -> bool:
	var loose: Array[Node] = []
	for sight: Dictionary in _hull._sights.values():
		loose.append(sight.node)
		if sight.has("yoke"):
			loose.append(sight.yoke)
	loose.append_array(_hull._racks)
	for part: String in ["_chair", "_step"]:
		if _hull.get(part) is Node:
			loose.append(_hull.get(part))
	var controls: Variant = _hull.get("_controls")
	if controls is Dictionary:
		for part: Node in (controls as Dictionary).values():
			loose.append(part)
	for part in loose:
		if part == node or part.is_ancestor_of(node):
			return false
	var look := node.get_active_material(0)
	if look is ShaderMaterial:
		var kind := (look as ShaderMaterial).shader.resource_path.get_file()
		return not (kind.contains("glass") or kind in ["gauge.gdshader", "reticle.gdshader", "dot_ring.gdshader", "dome.gdshader", "blister.gdshader"])
	return not (look is BaseMaterial3D and (look as BaseMaterial3D).emission_enabled)


## The first thing on the way from here to there: at and out, straight away from it.
func _hit(from: Vector3, to: Vector3) -> Dictionary:
	var least := INF
	var out := {}
	for thing in _solid:
		if not (thing.box as AABB).intersects_segment(from, to):
			continue
		var back: Transform3D = thing.back
		var found: Dictionary = (thing.mesh as TriangleMesh).intersect_segment(back * from, back * to)
		if found.is_empty():
			continue
		var there := back.affine_inverse()
		var at: Vector3 = there * (found.position as Vector3)
		if from.distance_to(at) < least:
			least = from.distance_to(at)
			out = {"at": at, "out": (there.basis * (found.normal as Vector3)).normalized()}
	if out and (out.out as Vector3).dot(to - from) > 0.0:
		out.out = -out.out
	return out


## The same, but the skin of the plane stops it too. Nothing sticks to windows,
## to the doors of the bomb bay, or to the tail gunner's glass house.
func _land(from: Vector3, way: Vector3, far: float) -> Dictionary:
	var found := _hit(from, from + way * far)
	if found:
		far = from.distance_to(found.at)
	var reach := 0.0
	while reach < far and _hull.is_within(from + way * reach):
		reach += 0.12
	if reach >= far and _hull.is_within(from + way * far):
		return found
	var near := maxf(reach - 0.12, 0.0)
	for i in 6:
		var half := (near + reach) * 0.5
		if _hull.is_within(from + way * half):
			near = half
		else:
			reach = half
	var p := from + way * near
	var angle := atan2(p.x, p.y - _hull.middle(p.z))
	if near < 0.05 or not _is_wall(p, angle):
		return {}
	var a := _hull.skin(p.z - 0.1, angle)
	var b := _hull.skin(p.z + 0.1, angle)
	var c := _hull.skin(p.z, angle - 0.06)
	var d := _hull.skin(p.z, angle + 0.06)
	var out := (b - a).cross(d - c).normalized()
	if out.dot(Vector3(sin(angle), cos(angle), 0.0)) > 0.0:
		out = -out
	return {"at": _hull.skin(p.z, angle, _lining(p.z)), "out": out}


func _is_wall(p: Vector3, angle: float) -> bool:
	if _hull.is_window(p.z, angle, 2) or _hull.is_door(p):
		return false
	if _hull is HullB17:
		var window := HullB17.WINDOW
		return p.z < 9.2 and not (absf(p.z - window.x) < window.z * 0.5 + 0.08 and absf(p.y - window.y) < window.w * 0.5 + 0.08) \
			and not (p.y > 0.8 and Vector2(p.x, p.z - HullB17.TOP_GUNS.z).length() < HullB17.HOLE + 0.08)
	return p.z < HullB29.TAIL_WALL


## How far inside the skin the paint is. Some of it has a second sheet.
func _lining(z: float) -> float:
	return 0.005 if _hull is HullB17 and z < HullB17.FLOOR_BACK else 0.016


## Whether there is still surface under a point of a mark.
func _touches(at: Vector3, out: Vector3) -> bool:
	for shift: Vector3 in [Vector3.ZERO, Vector3(0.0, 0.0, 0.016)]:     # over the gaps between floor boards
		var found := _hit(at + shift + out * 0.03, at + shift - out * 0.012)
		if found and (found.out as Vector3).dot(out) > 0.85:
			return true
	var angle := atan2(at.x, at.y - _hull.middle(at.z))
	return _is_wall(at, angle) and at.distance_to(_hull.skin(at.z, angle, _lining(at.z))) < 0.012


## Makes a mark smaller until all of it lies on something. 0 if there is no room.
func _fit(at: Vector3, across: Vector3, along: Vector3, wide: float, long_: float) -> float:
	var out := along.cross(across).normalized()
	for part: float in [1.0, 0.7, 0.45, 0.25]:
		var good := true
		for corner: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1), Vector2(0.7, 0.7), Vector2(-0.7, 0.7), Vector2(0.7, -0.7), Vector2(-0.7, -0.7)]:
			var edge := (across * corner.x * wide + along * corner.y * long_) * part * 0.85
			if not _touches(at + edge, out):
				good = false
				break
		if good:
			return part
	return 0.0


# --- making the marks --------------------------------------------------------------

func _make(s: Stain, k: int) -> void:
	_dice.seed = hash(Vector4i(roundi(s.at.x * 1000.0), roundi(s.at.y * 1000.0), roundi(s.at.z * 1000.0), k))
	match s.kind:
		DROP: _make_drop(s, k)
		SPATTER: _make_spatter(s, k)
		POOL: _make_pool(s, k)


func _make_drop(s: Stain, k: int) -> void:
	# Now and then a second, tiny one beside it.
	if k == 1 and _dice.randf() < 0.45:
		return
	var beside := Vector3.ZERO if k == 0 else Vector3(_dice.randf_range(-0.07, 0.07), 0.0, _dice.randf_range(-0.07, 0.07))
	var found := _land(s.at + beside + Vector3(0, 0.22, 0), Vector3.DOWN, 0.75)
	if found.is_empty() or found.at.y < s.at.y - 0.2:        # through the gap between two floor boards
		found = _land(s.at + beside + Vector3(0, 0.22, 0.03), Vector3.DOWN, 0.75)
	if found and found.out.y > 0.7:
		_put(s, k, found, Vector3(_dice.randf_range(-1, 1), 0, _dice.randf_range(-1, 1)), ROUND, s.size * (1.0 if k == 0 else 0.45), _dice.randf_range(1.0, 1.35))


func _make_spatter(s: Stain, k: int) -> void:
	var way := s.way
	var big := false
	if way == Vector3.ZERO or k >= 14:
		# Straight down off the wound.
		way = Vector3(_dice.randfn(0.0, 0.32), -1.0, _dice.randfn(0.0, 0.32))
		big = k == 14
	elif k >= 12:
		# A little of it comes back.
		way = -way + Vector3(_dice.randfn(0.0, 0.4), _dice.randfn(-0.4, 0.3), _dice.randfn(0.0, 0.4))
	else:
		# The rest goes on with the shot, and falls a bit on the way.
		var wide := 0.10 if k < 2 else 0.30
		way += Vector3(_dice.randfn(0.0, wide), _dice.randfn(-0.22, wide), _dice.randfn(0.0, wide))
		big = k < 2
	way = way.normalized()
	var from := s.at + Vector3(_dice.randf_range(-0.05, 0.05), _dice.randf_range(-0.05, 0.05), _dice.randf_range(-0.05, 0.05))
	var found := _land(from, way, REACH)
	if found.is_empty():
		return
	var out: Vector3 = found.out
	var slant := clampf(absf(way.dot(out)), 0.3, 1.0)
	if not big:
		_put(s, k, found, way, ROUND, s.size * (0.005 + 0.013 * pow(_dice.randf(), 2.2)), 1.0 / slant)
	elif absf(out.y) < 0.5:
		_put(s, k, found, Vector3.DOWN, RUN, s.size * _dice.randf_range(0.020, 0.030), _dice.randf_range(2.6, 5.0))
	else:
		_put(s, k, found, way, BLOT, s.size * _dice.randf_range(0.050, 0.080), minf(1.0 / slant, 1.5))


## The spot nearby where it has the most room, since seats and pedals stand in the
## way. One try at a time, because this is the slowest of them all.
func _make_pool(s: Stain, k: int) -> void:
	if s.room < LARGEST:
		var aside := Vector3.ZERO
		if k > 0:
			aside = Vector3(sin(k * PI * 0.25), 0.0, cos(k * PI * 0.25)) * (0.28 if s.way.x > 0.5 else 0.12)
		var turn := Basis(Vector3.UP, _dice.randf() * TAU)
		var found := _land(s.at + aside + Vector3(0, 0.46, 0), Vector3.DOWN, 1.9)
		if found and found.out.y > 0.7:
			var out: Vector3 = found.out
			var along := (turn.z - out * turn.z.dot(out)).normalized()
			var across := out.cross(along)
			var room := _fit(found.at, across, along, LARGEST, LARGEST) * LARGEST
			if room > s.room:
				s.room = room
				s.spot = Transform3D(Basis(across, out, along), found.at + out * 0.0068)      # above the strips on the floor
	if k == TRIES - 1 and s.room > 0.0:
		_marks.set_instance_custom_data(s.slot, Color(_dice.randf(), s.born, PUDDLE, 1.0))
		s.shown = SMALLEST * 0.3 if Net.now() - s.born < 4.0 else minf(s.size, s.room)      # an old one is there at once
		_growing.append(s)
		_marks.visible_instance_count = maxi(_marks.visible_instance_count, s.slot + 1)


func _swell(delta: float) -> void:
	for i in range(_growing.size() - 1, -1, -1):
		var s := _growing[i]
		var goal := minf(s.size, s.room)
		s.shown = minf(s.shown + delta * maxf((goal - s.shown) * 0.5, 0.002), goal)
		_marks.set_instance_transform(s.slot, s.spot * Transform3D(Basis.from_scale(Vector3(s.shown, 1.0, s.shown)), Vector3.ZERO))
		if s.shown >= goal:
			_growing.remove_at(i)


## One mark. way: which way its long side points.
func _put(s: Stain, k: int, found: Dictionary, way: Vector3, shape: int, wide: float, stretch: float) -> void:
	var out: Vector3 = found.out
	var at: Vector3 = found.at
	var along := way - out * way.dot(out)
	along = along.normalized() if along.length() > 0.05 else MeshKit.aim(out).x
	var across := out.cross(along)
	if shape == RUN:
		at += along * wide * (stretch - 1.0)         # it starts where it hit
	if wide * stretch > 0.022:
		var part := _fit(at, across, along, wide, wide * stretch)
		if part == 0.0:
			return
		if shape == RUN:
			at -= along * wide * (stretch - 1.0) * (1.0 - part)
		wide *= part
	var slot := (s.slot + k) % MOST
	_marks.set_instance_transform(slot, Transform3D(Basis(across * wide, out, along * wide * stretch), at + out * 0.0015))
	_marks.set_instance_custom_data(slot, Color(_dice.randf(), s.born, shape, stretch))
	_marks.visible_instance_count = maxi(_marks.visible_instance_count, slot + 1)


# --- on their clothes ------------------------------------------------------------------

## A dark patch on the sleeve, where the bandage goes, and one on the side after a second wound.
func _stain_clothes() -> void:
	for id: int in game.wounds.people:
		var times: int = game.wounds.people[id].times
		if times == 0 or not game.crew.has(id):
			continue
		var body: CrewAvatar = (game.crew[id] as CrewMember)._avatar
		if body == null:
			continue
		if not _dressings.has(id):
			_dressings[id] = []
			for part: MeshInstance3D in body._body.find_children("*", "MeshInstance3D", true, false):
				part.layers |= CLOTHES
			_patch(id, body, "shoulder_l", Vector3(-0.19, -0.17, -0.03), Vector3(0.13, 0.25, 0.24))
		if times > 1 and _dressings[id].size() == 1:
			_patch(id, body, "trunk", Vector3(0.10, 0.12, -0.12), Vector3(0.16, 0.19, 0.22))


func _patch(id: int, body: CrewAvatar, bone: String, at: Vector3, size: Vector3) -> void:
	var holder := BoneAttachment3D.new()
	holder.bone_name = bone
	body._bones.add_child(holder)
	var patch := Decal.new()
	patch.texture_albedo = _cloth
	patch.size = Vector3(size.x, size.z, size.y)
	patch.basis = Basis(Vector3.RIGHT, -PI * 0.5)        # seen from the front
	patch.position = at
	patch.cull_mask = CLOTHES
	patch.modulate = Color(0.27, 0.035, 0.028)
	patch.upper_fade = 0.05
	patch.lower_fade = 0.05
	holder.add_child(patch)
	_dressings[id].append(holder)


func _undress(id: int) -> void:
	for holder: Variant in _dressings[id]:
		if is_instance_valid(holder):
			(holder as Node).queue_free()
	_dressings.erase(id)


## Soaked cloth: dark in the middle, with an uneven edge.
func _draw_cloth() -> Texture2D:
	var n := FastNoiseLite.new()
	n.seed = 7
	n.frequency = 0.045
	var image := Image.create_empty(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var r := Vector2(x - 31.5, y - 31.5).length() / 31.5 + n.get_noise_2d(x, y) * 0.55
			image.set_pixel(x, y, Color(1, 1, 1, (1.0 - smoothstep(0.45, 0.72, r)) * 0.93))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)
