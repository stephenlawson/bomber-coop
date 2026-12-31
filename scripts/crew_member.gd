class_name CrewMember
extends CharacterBody3D
## One player. Your own is moved by input here; everyone else's is played back.
## Positions are always relative to the plane, never to the world.

const WALK_SPEED := 1.7
const HURRY_SPEED := 2.9
const LUG_SPEED := 1.35    # with a box of ammunition
const HEIGHT := 1.78
const RADIUS := 0.24
const EYE := 1.64
const CRAWL_SPEED := 0.95
const CRAWL_HEIGHT := 0.52
const CRAWL_EYE := 0.40
const STOOP_SPEED := 1.15
const DROPS := 55.0        # meters per second, as fast as a person falls

var id := 0
var is_me := false
var puppet := false        # an AI crewmate moved by this PC, whose shots count here
var hull: Hull
var station := ""          # which seat, or empty when walking about
var seated := false
var crawling := false
var look_yaw := 0.0     # 0 faces the nose
var look_pitch := 0.0
var wish := Vector2.ZERO  # x right, y forward
var hurrying := false
var firing := false        # holding the trigger
var ducked := false        # keeps their head down
var pick := 0              # which of the seat's turrets they chose, counting from 1. 0 is all of them
var fell_count := 0
var down := false          # passed out, on the floor
var dead := false          # and down as well
var watched := false       # a dead player looks through their eyes
var dressed := false       # wears a bandage
var carrying := false      # a fire extinguisher, or
var burden := false        # a box of ammunition, too heavy to run with
var armed := false         # has the pistol out
var pace := 1.0            # slower when hurt
var falling := false       # out of the plane
var wind := 0.0            # how fast the plane flies, for someone falling behind it
var ground := -INF         # how far down the ground is

var _buffer := SnapshotBuffer.new()
var _previous := Vector3.ZERO
var _current := Vector3.ZERO
var _shown := Vector3.ZERO
var _avatar: CrewAvatar
var _last_shown := Vector3.ZERO
var _shape := CollisionShape3D.new()
var _tumble := 0.0
var _ease_from := Vector3.ZERO    # smooths climbing and sitting for your own eyes
var _ease := 0.0
var _allowed := Vector2.ZERO      # the last way your gun could be pointed
var _lay_at := Vector3.INF


func setup(new_id: int, title: String, mine: bool, plane: Hull) -> void:
	id = new_id
	hull = plane
	is_me = mine
	name = "Crew%d" % new_id
	collision_layer = 2
	collision_mask = 1    # crew can squeeze past each other
	floor_max_angle = deg_to_rad(50.0)
	floor_snap_length = 0.25
	var capsule := CapsuleShape3D.new()
	capsule.radius = RADIUS
	_shape.shape = capsule
	add_child(_shape)
	_fit_shape()
	if not mine:
		_shape.disabled = true
		_show_body(title)
	place(hull.spawn)


func _show_body(title: String) -> void:
	if _avatar == null and DisplayServer.get_name() != "headless":
		_avatar = CrewAvatar.new()
		_avatar.title = title
		add_child(_avatar)


## Once I am dead, I see my own body from outside.
func set_dead(yes: bool) -> void:
	if yes == dead:
		return
	dead = yes
	if not is_me:
		return
	if yes:
		_show_body("")
	elif _avatar:
		_avatar.queue_free()
		_avatar = null


func _fit_shape() -> void:
	floor_max_angle = deg_to_rad(54.0)      # the steps up to the B-17's cockpit are steep
	var tall := CRAWL_HEIGHT if crawling else HEIGHT
	var low := hull.stoop(position)
	if low > 0.0:
		tall = low + 0.09
	(_shape.shape as CapsuleShape3D).radius = RADIUS if low == 0.0 else 0.13
	(_shape.shape as CapsuleShape3D).height = tall
	_shape.position.y = tall * 0.5


## Moves you somewhere new, with your view gliding there instead of jumping.
func climb_to(where: Vector3, from := Vector3.INF) -> void:
	var before := from if from != Vector3.INF else eye_transform().origin
	place(where)
	crawling = hull.is_crawl(where)
	_fit_shape()
	_ease_from = before - _eye_spot()
	_ease = 1.0 if _ease_from.length() < 4.0 else 0.0      # further than that is a cut, not a glide


## In the plane again after falling out of it, in the next flight or as a new crewman.
func back_aboard() -> void:
	falling = false
	climb_to(hull.spawn)


## Gravity, and the wind that takes them away behind the plane.
func _fall(delta: float) -> void:
	var through := velocity + Vector3(0, 0, -wind)
	velocity += (Vector3.DOWN - through * through.length() / (DROPS * DROPS)) * 9.81 * delta
	_previous = _current
	if _current.length() < 900.0:
		_current += velocity * delta
	_current.y = maxf(_current.y, ground + 0.2)
	position = _current


## The view is still on its way to where I am, like out of a seat.
func is_moving_over() -> bool:
	return _ease > 0.0


func place(where: Vector3) -> void:
	position = where
	velocity = Vector3.ZERO
	_previous = where
	_current = where
	_shown = where
	_last_shown = where


## One step of an AI crewmate, who walks where the aisle is and needs no pushing about.
func glide(to: Vector3) -> void:
	_previous = _current
	_current = to
	position = to


func pack() -> PackedFloat32Array:
	return PackedFloat32Array([_current.x, _current.y, _current.z, look_yaw, look_pitch, (1.0 if firing else 0.0) + (2.0 if ducked else 0.0) + 4.0 * pick + (64.0 if armed else 0.0)])


func receive_update(data: PackedFloat32Array, sent_at: float) -> void:
	if data.size() == 6:
		_buffer.push(sent_at, data, Net.now())


## Where a body has room to lie near a place: how far to shift it, how to turn
## it, and whether it really is free of seats, posts and walls. It may slope.
func lying_room(at: Vector3) -> Array:
	var box := BoxShape3D.new()
	box.size = Vector3(0.42, 0.24, 1.66)
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = box
	ask.collision_mask = 1
	var space := get_world_3d().direct_space_state
	var best := [Vector3.ZERO, Basis.IDENTITY, false]
	var least := INF
	for turn: float in [0.0, 0.2, -0.2, 0.45, -0.45, 0.8, -0.8, PI * 0.5]:
		for z: float in [0.0, 0.3, -0.3, 0.6, -0.6, 0.9, -0.9, 1.2, 1.5]:
			for x: float in [0.0, 0.15, -0.15, 0.3, -0.3, 0.45, -0.45]:
				var shift := Vector3(x, 0.0, z)
				var cost := shift.length() + absf(turn) * 0.5
				if cost >= least:
					continue
				# Floor under both ends.
				var way := Basis(Vector3.UP, turn)
				var ends: Array[Vector3] = []
				for end: float in [-0.72, 0.72]:
					var over := at + shift + way * Vector3(0, 0.45, end)
					var floor_at := space.intersect_ray(PhysicsRayQueryParameters3D.create(over, over + Vector3.DOWN * 1.2, 1))
					if not floor_at.is_empty() and floor_at.normal.y > 0.7:
						ends.append(floor_at.position)
				if ends.size() < 2:
					continue
				var along := (ends[1] - ends[0]).normalized()
				var lay := Basis(along.cross(Vector3.DOWN).normalized(), Vector3.ZERO, along)
				lay.y = lay.z.cross(lay.x)
				var middle := (ends[0] + ends[1]) * 0.5
				ask.transform = Transform3D(lay, middle + lay.y * 0.25)
				if space.intersect_shape(ask, 1).is_empty():
					least = cost
					best = [middle - at, lay, true]
	return best


## Passes out, or wakes up again.
func set_down(yes: bool) -> void:
	if yes == down:
		return
	var eyes := eye_transform().origin
	down = yes
	firing = false
	wish = Vector2.ZERO
	if is_me:
		_ease = 1.0
		_ease_from = eyes - _eye_spot()


## Takes a seat, or gets up if the name is empty.
func set_station(which: String) -> void:
	if which == station:
		return
	var left := station
	var eyes := eye_transform().origin
	station = which
	seated = which != ""
	firing = false
	ducked = false
	pick = 0
	if puppet:
		look_pitch = 0.0
		if seated:
			look_yaw = hull.stations[which].get("face", 0.0)
		_allowed = Vector2(look_yaw, 0.0)
		place(hull.stations[which].seat if seated else hull.stations[left].exit)
		crawling = hull.is_crawl(position)
	if not is_me:
		return
	if seated:
		look_yaw = hull.stations[which].get("face", 0.0)
		look_pitch = 0.0
		_allowed = Vector2(look_yaw, 0.0)
		climb_to(hull.stations[which].seat, eyes)
	else:
		climb_to(hull.stations[left].exit, eyes)


## How far you can turn your head in this seat.
func limit_look() -> void:
	var up := 1.45
	var down := -1.45
	if seated:
		var seat: Dictionary = hull.stations[station]
		var turns: float = seat.get("turns", 2.3)
		up = seat.get("up", up)
		down = seat.get("down", down)
		if turns < PI:
			var face: float = seat.get("face", 0.0)
			var aside := clampf(angle_difference(face, look_yaw), -turns, turns)
			if seat.get("round", false):
				# Through a round window, so the corners are out of reach too.
				var out := Vector2(aside / turns, look_pitch / (up if look_pitch > 0.0 else -down)).limit_length()
				aside = out.x * turns
				look_pitch = out.y * (up if look_pitch > 0.0 else -down)
			look_yaw = face + aside
	look_yaw = wrapf(look_yaw, -PI, PI)
	look_pitch = clampf(look_pitch, down, up)
	if seated and hull.stations[station].get("stops", false):
		# The gun slides along the edge of what it must not point at.
		for way: Vector2 in [Vector2(look_yaw, look_pitch), Vector2(_allowed.x, look_pitch), Vector2(look_yaw, _allowed.y), _allowed]:
			if hull.may_point(station, way):
				_allowed = way
				break
		look_yaw = _allowed.x
		look_pitch = _allowed.y


func _physics_process(delta: float) -> void:
	if not is_me or seated:
		return
	if falling:
		_fall(delta)
		return
	position = _current
	var speed := CRAWL_SPEED if crawling else (HURRY_SPEED if hurrying else WALK_SPEED)
	var low := hull.stoop(position)
	if low > 0.0:
		speed = STOOP_SPEED if low > 0.9 else CRAWL_SPEED
	if low > 0.0 or (_shape.shape as CapsuleShape3D).radius < RADIUS:
		_fit_shape()
	if burden:
		speed = minf(speed, LUG_SPEED)
	speed *= 0.0 if down else pace
	var want := Basis(Vector3.UP, look_yaw) * Vector3(wish.x, 0, -wish.y).limit_length() * speed
	velocity.x = move_toward(velocity.x, want.x, 14.0 * delta)
	velocity.z = move_toward(velocity.z, want.z, 14.0 * delta)
	velocity.y -= 9.81 * delta
	move_and_slide()
	_previous = _current
	_current = position
	if crawling:
		var out := hull.crawl_end(_current)
		if out != Vector3.INF:
			climb_to(out)
	if low > 0.0 and is_on_floor():
		var up := hull.step_up(_current, want)
		if up != Vector3.INF:
			climb_to(up)
	if hull.overboard(_current):
		falling = true
		firing = false
	elif _current.y < hull.lowest - 1.5:
		fell_count += 1
		climb_to(hull.spawn)


func update_shown(delta: float) -> void:
	if is_me:
		_shown = _previous.lerp(_current, Engine.get_physics_interpolation_fraction())
		_ease = move_toward(_ease, 0.0, delta * 1.8)
		if _avatar == null:
			return
	var s := _buffer.sample(Net.frame_time) if not puppet and not is_me else {}
	if puppet:
		_shown = _previous.lerp(_current, Engine.get_physics_interpolation_fraction())
	elif not s.is_empty():
		var a: PackedFloat32Array = s.a
		var b: PackedFloat32Array = s.b
		var w: float = s.weight
		_shown = Vector3(a[0], a[1], a[2]).lerp(Vector3(b[0], b[1], b[2]), w)
		# Sitting down or respawning is a hop, not a very fast walk.
		falling = hull.overboard(Vector3(a[0], a[1], a[2])) and hull.overboard(Vector3(b[0], b[1], b[2]))
		if not falling and Vector3(a[0], a[1], a[2]).distance_to(Vector3(b[0], b[1], b[2])) > 0.35:
			_shown = Vector3(b[0], b[1], b[2])
		# Updates have stopped for a moment, so keep walking the same way.
		if s.guess > 0.0 and s.span > 0.0:
			var c: PackedFloat32Array = s.before
			var pace := (_shown - Vector3(c[0], c[1], c[2])) / float(s.span)
			if falling or pace.length() < HURRY_SPEED * 1.2:
				_shown += pace * minf(s.guess, 0.12)
		look_yaw = lerp_angle(a[3], b[3], w)
		look_pitch = lerpf(a[4], b[4], w)
		firing = int(b[5]) % 2 == 1
		ducked = int(b[5]) & 2 != 0
		pick = int(b[5]) >> 2 & 15
		armed = int(b[5]) & 64 != 0
	if not puppet and not is_me:
		position = _shown
	if _avatar:
		_avatar.position = _shown - position
		var moved := _shown - _last_shown
		var body := look_yaw
		if seated and not hull.stations[station].get("swivel", false):
			body = hull.stations[station].get("face", 0.0)
		_avatar.aiming = seated and hull.stations[station].has("turrets")
		_avatar.cramped = seated and hull.stations[station].get("cramped", false)
		_avatar.low = seated and hull.stations[station].get("low", false)
		_avatar.tucked = seated and hull.stations[station].get("tucked", false)
		_avatar.holding = seated and hull.turrets.has(station + "_gun")
		_avatar.standing = seated and hull.stations[station].get("stand", false)
		_avatar.stoop = maxf(_shown.y + EYE - _eye_spot().y, 0.0) if _avatar.standing else 0.0
		_avatar.visible = not watched and not (seated and hull.stations[station].get("hidden", false)) and not (falling and (_shown.length() > 700.0 or is_me and not down))
		_avatar.down = down or falling
		_avatar.ducked = ducked
		if falling:
			_tumble += delta
			_lay_at = Vector3.INF
			_avatar.lie_at = Vector3.ZERO
			_avatar.lie_turn = Basis.from_euler(Vector3(_tumble * 1.7, _tumble * 0.6, _tumble * 1.1))
		elif not down:
			_lay_at = Vector3.INF
		elif not seated and _lay_at.distance_to(_shown) > 0.05 and moved.length() < 0.001 and not hull.is_crawl(_shown):
			# Once they have come to rest.
			_lay_at = _shown
			var room := lying_room(_shown)
			_avatar.lie_at = room[0]
			_avatar.lie_turn = room[1]
		var low := hull.stoop(_shown) if not seated and not down else 0.0
		_avatar.bent = EYE - low if low > 0.6 else 0.0
		_avatar.dressed = dressed
		_avatar.carrying = carrying
		_avatar.burden = burden
		_avatar.armed = armed and not down
		_avatar.animate(look_yaw, look_pitch, body, seated and not _avatar.standing, not seated and (hull.is_crawl(_shown) or low > 0.0 and low <= 0.6), Vector2(moved.x, moved.z).length() / maxf(delta, 0.001), delta)
	_last_shown = _shown


## The one in their hand, as others see it, or null.
func pistol() -> Pistol:
	return _avatar.pistol if _avatar and armed else null


func shown_position() -> Vector3:
	return _shown


## Both hands on whatever this seat has to hold.
func hold_gun() -> void:
	if _avatar:
		_avatar.grasp(hull.grips(station) if seated and not down else {})


func _tumble_view() -> float:
	return clampf(-_shown.y / 12.0, 0.0, 4.0)


func _eye_spot() -> Vector3:
	if seated:
		var spot := hull.eye(station, Vector2(look_yaw, look_pitch))
		return spot + Vector3(0, -0.20, 0) if down else spot
	if down:
		return _shown + Vector3(0, 0.24, 0)
	var low := hull.stoop(_shown)
	return _shown + Vector3(0, low if low > 0.0 else (CRAWL_EYE if crawling else EYE), 0)


func eye_transform() -> Transform3D:
	if falling and _shown.length() > 0.5:
		# The last they see is the plane flying on.
		var roll := Basis(Vector3.BACK, 0.35 * sin(_tumble_view() * 1.3))
		return Transform3D(Basis.looking_at(Vector3(0, 0, 2.0) - _shown) * roll, _shown)
	var turn := Basis.from_euler(Vector3(look_pitch, look_yaw, 0.9 if down else 0.0))
	return Transform3D(turn, _eye_spot() + _ease_from * smoothstep(0.0, 1.0, _ease))
