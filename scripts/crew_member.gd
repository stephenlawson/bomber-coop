class_name CrewMember
extends CharacterBody3D
## One player. Your own is moved by input here; everyone else's is played back.
## Positions are always relative to the plane, never to the world.

const WALK_SPEED := 1.7
const HURRY_SPEED := 2.9
const HEIGHT := 1.78
const RADIUS := 0.24
const EYE := 1.64

var id := 0
var is_me := false
var seated := false
var look_yaw := 0.0     # 0 faces the nose
var look_pitch := 0.0
var wish := Vector2.ZERO  # x right, y forward
var hurrying := false
var fell_count := 0

var _buffer := SnapshotBuffer.new()
var _previous := Vector3.ZERO
var _current := Vector3.ZERO
var _shown := Vector3.ZERO
var _avatar: CrewAvatar
var _last_shown := Vector3.ZERO


func setup(new_id: int, title: String, mine: bool) -> void:
	id = new_id
	is_me = mine
	name = "Crew%d" % new_id
	collision_layer = 2
	collision_mask = 1    # crew can squeeze past each other
	floor_max_angle = deg_to_rad(50.0)
	floor_snap_length = 0.25
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = RADIUS
	capsule.height = HEIGHT
	shape.shape = capsule
	shape.position.y = HEIGHT * 0.5
	add_child(shape)
	if not mine:
		shape.disabled = true
		if DisplayServer.get_name() != "headless":
			_avatar = CrewAvatar.new()
			_avatar.title = title
			add_child(_avatar)
	place(Hull.SPAWN)


func place(where: Vector3) -> void:
	position = where
	velocity = Vector3.ZERO
	_previous = where
	_current = where
	_shown = where
	_last_shown = where


func pack() -> PackedFloat32Array:
	return PackedFloat32Array([_current.x, _current.y, _current.z, look_yaw, look_pitch])


func receive_update(data: PackedFloat32Array, sent_at: float) -> void:
	if data.size() == 5:
		_buffer.push(sent_at, data, Net.now())


func set_seated(value: bool) -> void:
	if value == seated:
		return
	seated = value
	if not is_me:
		return
	if value:
		place(Hull.PILOT_SEAT)
		look_yaw = 0.0
		look_pitch = 0.0
	else:
		place(Vector3(0, Hull.DECK + 0.05, -4.62))


func _physics_process(delta: float) -> void:
	if not is_me or seated:
		return
	position = _current
	var speed := HURRY_SPEED if hurrying else WALK_SPEED
	var want := Basis(Vector3.UP, look_yaw) * Vector3(wish.x, 0, -wish.y).limit_length() * speed
	velocity.x = move_toward(velocity.x, want.x, 14.0 * delta)
	velocity.z = move_toward(velocity.z, want.z, 14.0 * delta)
	velocity.y -= 9.81 * delta
	move_and_slide()
	_previous = _current
	_current = position
	if _current.y < Hull.FLOOR - 1.5:
		fell_count += 1
		place(Hull.SPAWN)


func update_shown(delta: float) -> void:
	if is_me:
		_shown = _previous.lerp(_current, Engine.get_physics_interpolation_fraction())
		return
	var s := _buffer.sample(Net.frame_time)
	if not s.is_empty():
		var a: PackedFloat32Array = s.a
		var b: PackedFloat32Array = s.b
		var w: float = s.weight
		_shown = Vector3(a[0], a[1], a[2]).lerp(Vector3(b[0], b[1], b[2]), w)
		# Sitting down or respawning is a hop, not a very fast walk.
		if Vector3(a[0], a[1], a[2]).distance_to(Vector3(b[0], b[1], b[2])) > 0.35:
			_shown = Vector3(b[0], b[1], b[2])
		# Updates have stopped for a moment, so keep walking the same way.
		if s.guess > 0.0 and s.span > 0.0:
			var c: PackedFloat32Array = s.before
			var pace := (_shown - Vector3(c[0], c[1], c[2])) / float(s.span)
			if pace.length() < HURRY_SPEED * 1.2:
				_shown += pace * minf(s.guess, 0.12)
		look_yaw = lerp_angle(a[3], b[3], w)
		look_pitch = lerpf(a[4], b[4], w)
	position = _shown
	if _avatar:
		var moved := _shown - _last_shown
		_avatar.animate(look_yaw, look_pitch, seated, Vector2(moved.x, moved.z).length() / maxf(delta, 0.001), delta)
	_last_shown = _shown


func shown_position() -> Vector3:
	return _shown


func eye_transform() -> Transform3D:
	var up := Hull.EYE_SEATED if seated else EYE
	return Transform3D(Basis.from_euler(Vector3(look_pitch, look_yaw, 0)), _shown + Vector3(0, up, 0))
