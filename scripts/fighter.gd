class_name Fighter
extends Node3D
## One enemy fighter. The host flies it; everyone else plays it back.
##
## "at" is measured from the bomber, but the axes are the world's: x east,
## y up, z south. So it stays put when the bomber turns.

enum {FORM, RUN, BREAK, LEAVE, DOWN, UNDER}      # UNDER: only a Nick, see nick.gd
const CRUISE := 150.0                # meters per second
const CATCH_UP := 172.0
const BULLET := 750.0
const GRAVITY := 9.81
const AT_GUNNERS := 0.45             # how often an attack goes for a gunner
## Where attacks start from, as seen by the pilot: x right, y up, -z ahead.
const SLOTS := [
	Vector3(0.10, 0.30, -1.0), Vector3(-0.25, 0.10, -1.0), Vector3(0.20, -0.18, -1.0),
	Vector3(1.0, 0.45, -0.45), Vector3(-1.0, 0.45, -0.45), Vector3(1.0, 0.25, 0.25), Vector3(-1.0, 0.25, 0.25),
	Vector3(0.9, -0.35, 0.1), Vector3(-0.9, -0.35, 0.1),
	Vector3(0.25, 0.30, 1.0), Vector3(-0.20, 0.12, 1.0), Vector3(0.0, -0.30, 1.0),
]
const BOXES := [
	AABB(Vector3(-0.75, -0.95, -3.6), Vector3(1.5, 2.1, 9.2)),      # body
	AABB(Vector3(-5.5, -0.75, -1.9), Vector3(11.0, 1.0, 2.4)),      # wings
	AABB(Vector3(-2.4, -0.3, 3.9), Vector3(4.8, 0.8, 1.5)),         # tail
]

## What another kind of fighter does differently.
var title := "Fighter"
var boxes: Array = BOXES
var half_span := 5.5
var tough := 1.0                     # how much more it takes than a Zero
var cruise := CRUISE
var catch_up := CATCH_UP
var agile := 1.0                     # how hard it can turn, compared with a Zero
var roll_rate := 2.4                 # radians per second
var bullet := BULLET
var fire_from := 560.0
var burns_at := Vector3(0.0, 0.1, -1.4)   # where the smoke comes out

var others := {}                    # the bomber's Combat.fighters
var tally := [0, 0, 0]               # the bomber's Combat.crept, for the tests
var number := 0
var phase := FORM
var health := 100.0
var firing := false
var at := Vector3.ZERO               # where it is this physics step
var travel := Vector3.FORWARD * CRUISE   # through the air
var clock := 0.0
var passes := 0
var slot := Vector3.BACK
var next_shot := 0.0
var closest := INF                   # nearest it came to the bomber
var gone := false

## What is on screen this frame.
var shown_at := Vector3.ZERO
var shown_speed := Vector3.ZERO      # compared with the bomber
var shown_turn := Quaternion.IDENTITY
var last_at := Vector3.ZERO          # the frame before
var puff_timer := 0.0
var strike_shown := 0.0
var gun_timer := 0.0

var _up := Vector3.UP
var _roll := 0.0
var _spin := 0.0
var _aim_off := Vector3.ZERO
var gun_spots: Array = []            # where the bomber's gunners sit, see Hull
var spread := 1.0                    # how far its rounds scatter. Less when it goes for one gunner
var _over := 1.0
var _patience := 4
var _before := Vector3.ZERO
var _before_turn := Quaternion.IDENTITY
var _turn := Quaternion.IDENTITY
var _speed := CRUISE
var _bomber_speed := Vector3.ZERO
var _guns: AudioStreamPlayer3D


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var model := _make_model()
	add_child(model)
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		part.layers = Hull.OUTSIDE_LAYER
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for blades in _propellers():
		var disc := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(blades.w, blades.w)
		disc.mesh = quad
		disc.material_override = ShaderMaterial.new()
		(disc.material_override as ShaderMaterial).shader = preload("res://shaders/propeller.gdshader")
		disc.position = Vector3(blades.x, blades.y, blades.z)
		disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(disc)
	var engine := _speaker(GunSound.fighter_engine(), 30.0, -2.0)
	engine.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_IDLE_STEP
	engine.play(randf() * 1.5)
	_guns = _speaker(_sound_of_guns(), 45.0, 0.0)


func _make_model() -> Node3D:
	return Models.make("zero")


## Where each propeller turns, and how wide it is.
func _propellers() -> Array[Vector4]:
	return [Vector4(0.0, -0.11, -3.07, 3.0)]


func _sound_of_guns() -> AudioStream:
	return GunSound.fighter_guns()


## Seconds from one round to the next.
func gun_every() -> float:
	return Combat.FIGHTER_EVERY


## The next round: from where, how fast, and which kind it is.
func next_round() -> Array:
	var side: float = [-2.3, 2.3, -0.25, 0.25].pick_random()
	var turn := Basis(shown_turn)
	var way := Vector3(randfn(0.0, 0.0115 * spread), randfn(0.0, 0.0115 * spread), -1.0)
	return [shown_at + turn * Vector3(side, -0.2 if absf(side) > 1.0 else 0.6, -2.6), turn * way * BULLET, Shots.THEIRS]


func _speaker(stream: AudioStream, size: float, loud: float) -> AudioStreamPlayer3D:
	var out := AudioStreamPlayer3D.new()
	out.stream = stream
	out.unit_size = size
	out.bus = "Battle"
	out.volume_db = loud
	out.max_distance = 1500.0
	add_child(out)
	return out


func start(where: Vector3, first_slot: Vector3, bomber_speed: Vector3, wait: float) -> void:
	at = where
	_before = where
	shown_at = where
	last_at = where
	slot = first_slot
	clock = -wait
	_speed = cruise
	travel = course(-where, cruise, bomber_speed) * cruise
	_patience = randi_range(3, 5) + int(Difficulty.now().stays)
	_turn = Quaternion(Basis.looking_at(travel, Vector3.UP))
	_before_turn = _turn
	shown_turn = _turn


## Which way to fly at this speed to move along "way" as seen from the bomber,
## which is itself moving.
static func course(way: Vector3, speed: float, bomber_speed: Vector3) -> Vector3:
	var d := way.normalized()
	var along := bomber_speed.dot(d)
	var k := -along + sqrt(maxf(0.0, along * along - bomber_speed.length_squared() + speed * speed))
	return (bomber_speed + d * k).normalized()


func leave() -> void:
	_begin(LEAVE)


func _begin(what: int) -> void:
	phase = what
	clock = 0.0
	firing = false


func _start_step(delta: float, bomber_speed: Vector3) -> void:
	clock += delta
	_before = at
	_before_turn = _turn
	_bomber_speed = bomber_speed


func fly(delta: float, bomber_speed: Vector3, nose: Basis, altitude: float) -> void:
	_start_step(delta, bomber_speed)
	var speed := travel - bomber_speed
	var far := at.length()
	closest = minf(closest, far)
	var want := travel.normalized()
	var pull := 3.5                  # how hard it may turn, in g
	var fast := cruise
	firing = false
	match phase:
		FORM:
			var goal := nose * slot.normalized() * 1500.0
			fast = catch_up
			want = course(goal - at, _speed, bomber_speed)
			if far < 260.0 and speed.dot(at) < 0.0:
				want = course(at + Vector3.UP * 60.0 * _over, _speed, bomber_speed)
			if clock > 0.0 and (goal - at).length() < 380.0 or clock > 13.0 and far > 850.0:
				_begin(RUN)
				_aim_off = nose * _pick_aim(nose.inverse() * at)
			elif clock > 13.0:
				slot = nose.inverse() * at   # too close to turn in, so keep going out
				clock = 6.0
		RUN:
			pull = 4.5
			var way := _aim_off - at
			var guns := course(way, _speed + bullet, bomber_speed)
			var there := course(way, _speed, bomber_speed)
			want = there.slerp(guns, clampf((1000.0 - far) / 350.0, 0.0, 1.0))
			var closing := -speed.dot(at) / maxf(far, 1.0)
			firing = far < fire_from and travel.normalized().angle_to(guns) < deg_to_rad(1.8) and fmod(clock, 1.6) < 1.25
			if far < 95.0 + maxf(closing, 0.0) * 1.05 or clock > 30.0 or closing < -10.0 and far < 800.0:
				_begin(BREAK)
				passes += 1
				# Go past on the side it is already heading for.
				var miss := at - speed * (at.dot(speed) / maxf(speed.length_squared(), 1.0))
				_over = signf(miss.y) if absf(miss.y) > 4.0 else (-1.0 if at.y < 20.0 else 1.0)
		BREAK:
			pull = 6.0
			var on := speed.normalized()
			want = course(on + Vector3.UP * _over * (0.85 if far < 320.0 else 0.15), _speed, bomber_speed)
			if clock > 4.5 and far > 500.0:
				if passes >= _patience or health < 40.0:
					_begin(LEAVE)
				else:
					_begin(FORM)
					var here := nose.inverse() * at.normalized()
					var near := SLOTS.filter(func(s: Vector3) -> bool: return s.angle_to(here) < 1.7)
					slot = near.pick_random() if near else here
		LEAVE:
			fast = catch_up
			want = course(Vector3(at.x, 0.0, at.z), _speed, bomber_speed)
			gone = far > 4200.0
		DOWN:
			pull = 1.6
			fast = 185.0
			var flat := Vector3(travel.x, 0.0, travel.z).normalized()
			want = (flat * 0.55 + Vector3.DOWN * minf(clock * 0.35, 1.0)).normalized()
			_spin = move_toward(_spin, 3.2 * _over, delta * 1.2)
			gone = altitude + at.y < 1250.0 or clock > 30.0
	_steer(delta, want, pull * (agile if phase != DOWN else 1.0), fast, altitude)


## Engines, wings and the cabin, and often one of the gunners it can see from here.
func _pick_aim(from: Vector3) -> Vector3:
	var seen := gun_spots.filter(func(spot: Array) -> bool: return from.normalized().dot(spot[1]) > -0.12)
	spread = 1.0
	if not seen.is_empty() and randf() < AT_GUNNERS:
		spread = 0.45
		return (seen.pick_random()[0] as Vector3) + Vector3(randfn(0.0, 0.5), randfn(0.0, 0.3), randfn(0.0, 0.5))
	return Vector3([-7.0, -3.0, 0.0, 0.0, 3.0, 7.0].pick_random(), randf_range(-1.5, 1.5), randf_range(-7.0, 1.0))


## Turns towards "want" as hard as "pull" allows, in g, and moves on.
func _steer(delta: float, want: Vector3, pull: float, fast: float, altitude: float) -> void:
	if phase != DOWN and altitude + at.y < 250.0:
		want.y = maxf(want.y, 0.15)
	_speed = move_toward(_speed, fast, 9.0 * delta)
	var old := travel.normalized()
	var angle := old.angle_to(want)
	var now := old
	if angle > 0.0001:
		now = old.slerp(want, minf(1.0, pull * GRAVITY / _speed * delta / angle)).normalized()
	# Bank so the wings pull it round the turn, like a real plane.
	var push := (now - old) * _speed / delta + Vector3.UP * GRAVITY
	_up = (_up - now * _up.dot(now)).normalized()
	push -= now * push.dot(now)
	if push.length() > 1.0 and phase != DOWN:
		var lean := _up.signed_angle_to(push, now)
		_up = _up.rotated(now, clampf(lean * 4.0, -roll_rate, roll_rate) * delta)
	travel = now * _speed
	at += (travel - _bomber_speed) * delta
	_roll += _spin * delta
	_turn = Quaternion(Basis.looking_at(now, _up) * Basis(Vector3.BACK, _roll))


func shoot_down() -> void:
	_begin(DOWN)
	health = 0.0
	_over = [-1.0, 1.0].pick_random()


## The host draws between its own physics steps.
func show_flown(part: float) -> void:
	_show(_before.lerp(at, part), travel - _bomber_speed, _before_turn.slerp(_turn, part))


func pack() -> Array[float]:
	var s := travel - _bomber_speed
	return [number, at.x, at.y, at.z, s.x, s.y, s.z, _turn.x, _turn.y, _turn.z, _turn.w, health, phase * 2 + (1 if firing else 0)]


## Draws between two updates from the host.
func show_between(a: PackedFloat32Array, b: PackedFloat32Array, w: float, guess: float) -> void:
	var speed := Vector3(a[4], a[5], a[6]).lerp(Vector3(b[4], b[5], b[6]), w)
	var qa := Quaternion(a[7], a[8], a[9], a[10]).normalized()
	var qb := Quaternion(b[7], b[8], b[9], b[10]).normalized()
	health = b[11]
	phase = int(b[12]) / 2
	firing = int(b[12]) % 2 == 1
	_show(Vector3(a[1], a[2], a[3]).lerp(Vector3(b[1], b[2], b[3]), w) + speed * guess, speed, qa.slerp(qb, w))


func _show(where: Vector3, speed: Vector3, turn: Quaternion) -> void:
	last_at = shown_at
	shown_at = where
	shown_speed = speed
	shown_turn = turn
	transform = Transform3D(Basis(turn), where)
	if _guns and firing != _guns.playing:
		if firing:
			_guns.play()
		else:
			_guns.stop()


## Did a bullet going from one point to the other hit it? The points are where
## the bullet was the frame before and is now.
func is_hit(from: Vector3, to: Vector3) -> bool:
	if to.distance_squared_to(shown_at) > 900.0 and from.distance_squared_to(shown_at) > 900.0:
		return false
	var back := Basis(shown_turn).inverse()
	var a := back * (from - last_at)
	var b := back * (to - shown_at)
	for box: AABB in boxes:
		if box.has_point(b) or box.intersects_segment(a, b):
			return true
	return false
