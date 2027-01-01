class_name Nick
extends Fighter
## A Ki-45 Kai Hei, the heavy fighter that went for the B-29s: two engines, so it takes
## more to bring down, but it turns and rolls slowly. It attacks in two ways:
## - with the 37 mm cannon in its nose, two slow shells a second, each of which can
##   stop an engine;
## - from below. It creeps up under the bomber, keeps station there and fires two
##   20 mm cannon that point up and ahead through its back into the belly.
## The host flies it, like any other fighter.

const FIRST_NUMBER := 5000     # so that everyone knows which kind it is
const COUNTS_AS := 1.5         # as many of the others stay at home for each one
const SHELL_SPEED := 570.0
const UP_SPEED := 735.0
const NEAR := 105.0            # how far below it keeps station, along its slanted guns
const FROM := 270.0            # where it gets into that line, and then climbs along it
const UP_FROM := 215.0         # and where it starts to fire
const FROM_BELOW := 0.5        # how often it tries that
const ENOUGH := 4.5            # seconds of firing from below, and then it leaves
const PATIENCE := Vector2(40.0, 100.0)     # seconds it tries: once it is close, and in all

var _belly := false
var _fed := 0.0
var _reach := FROM
var _nerve := randf_range(4.0, 30.0)     # it gives up with less health than this
var _close := 0.0              # seconds since it got near its place below
var _aim := Vector3.ZERO       # what the slanted guns point at, turning with the bomber
var _peel := Vector3.ZERO      # which way it dives off, the same
var _barrel := 1.0


func _init() -> void:
	boxes = [
		AABB(Vector3(-0.60, -0.70, -3.8), Vector3(1.20, 1.80, 11.0)),       # body
		AABB(Vector3(-7.5, -0.35, -1.6), Vector3(15.0, 0.90, 2.9)),         # wings
		AABB(Vector3(-2.65, -0.95, -2.6), Vector3(1.26, 1.35, 4.0)),        # engines
		AABB(Vector3(1.39, -0.95, -2.6), Vector3(1.26, 1.35, 4.0)),
		AABB(Vector3(-2.6, 0.25, 5.3), Vector3(5.2, 0.50, 1.9)),            # tail
		AABB(Vector3(-0.15, 0.40, 5.2), Vector3(0.30, 1.75, 2.1)),
	]
	title = "Twin-engine fighter"
	tough = 2.3
	half_span = 7.5
	cruise = 146.0
	catch_up = 168.0
	agile = 0.72
	roll_rate = 1.35
	bullet = SHELL_SPEED
	fire_from = 480.0
	burns_at = Vector3(NickModel.HUB.x * (1.0 if randf() < 0.5 else -1.0), -0.2, -1.2)


func _make_model() -> Node3D:
	return NickModel.make()


func _propellers() -> Array[Vector4]:
	var hub := NickModel.HUB
	return [Vector4(hub.x, hub.y, hub.z, NickModel.BLADES), Vector4(-hub.x, hub.y, hub.z, NickModel.BLADES)]


func _sound_of_guns() -> AudioStream:
	return GunSound.cannon()


func _begin(what: int) -> void:
	if what == FORM:
		_belly = randf() < Args.number("belly", FROM_BELOW)
	# There is room for one below. Another one comes in with its nose gun meanwhile.
	if what == RUN and _belly and not others.values().any(func(f: Fighter) -> bool: return f != self and f.phase == UNDER):
		what = UNDER
		_fed = 0.0
		_reach = FROM
		_close = 0.0
		tally[0] += 1
		_aim = Vector3([-6.5, -3.0, 0.0, 0.0, 0.0, 3.0, 6.5].pick_random(), -0.8, randf_range(-6.0, 6.0))
	if what == BREAK:
		_peel = Vector3([-0.7, 0.7].pick_random(), -0.55, -0.6) if phase == UNDER else Vector3.ZERO
	super(what)


func start(where: Vector3, first_slot: Vector3, bomber_speed: Vector3, wait: float) -> void:
	_belly = randf() < Args.number("belly", FROM_BELOW)
	super(where, first_slot, bomber_speed, wait)


func fly(delta: float, bomber_speed: Vector3, nose: Basis, altitude: float) -> void:
	if phase == FORM and _belly:
		slot = Vector3(signf(slot.x + 0.01) * 0.25, -0.30, 1.0)
	if phase == UNDER:
		_start_step(delta, bomber_speed)
		_sneak(delta, bomber_speed, nose, altitude)
		return
	if phase == BREAK and _peel != Vector3.ZERO and clock < 4.0:
		_start_step(delta, bomber_speed)
		firing = false
		_steer(delta, (nose * _peel).normalized(), 3.4, 175.0, altitude)
		return
	super(delta, bomber_speed, nose, altitude)


## Keeps station below and behind, so that the slanted guns point at the belly.
func _sneak(delta: float, bomber_speed: Vector3, nose: Basis, altitude: float) -> void:
	var slant := Vector3(0, sin(NickModel.UP), -cos(NickModel.UP))
	var aim := nose * _aim
	var gap := aim - nose * slant * _reach - at
	var far := gap.length()
	_close += delta if far < 150.0 else 0.0
	if far < 45.0:
		_reach = move_toward(_reach, NEAR, 26.0 * delta)
	closest = minf(closest, at.length())
	# From the front it would have to pass right through the gunners' fire, so not then.
	if (nose.inverse() * at).z < 60.0 and far > 260.0:
		_belly = false
		_begin(FORM)
		return
	var want := bomber_speed + gap / maxf(far, 0.01) * minf(minf(far * 0.6, sqrt(13.0 * far)), 60.0)
	_steer(delta, want.normalized(), 3.0, minf(want.length(), catch_up), altitude)
	var way := aim - at
	firing = way.length() < UP_FROM and way.normalized().angle_to(Basis(_turn) * slant) < deg_to_rad(4.0) and fmod(clock, 2.2) < 0.9
	if firing:
		tally[1] += int(_fed == 0.0)
		_fed += delta
		tally[2] += int(_fed > ENOUGH)
	if _fed > ENOUGH or _close > PATIENCE.x or clock > PATIENCE.y or health < _nerve:
		passes += 2
		_over = -1.0
		_begin(BREAK)


func gun_every() -> float:
	return 0.13 if phase == UNDER else 0.5


## The next round: from where, how fast, and which kind of shell.
func next_round() -> Array:
	var turn := Basis(shown_turn)
	if phase == UNDER:
		_barrel = -_barrel
		var up := Vector3(0, sin(NickModel.UP), -cos(NickModel.UP)) + Vector3(randfn(0.0, 0.016), randfn(0.0, 0.016), 0.0)
		return [shown_at + turn * (NickModel.OBLIQUE * Vector3(_barrel, 1, 1)), turn * up.normalized() * UP_SPEED, Shots.SHELL20]
	var way := Vector3(randfn(0.0, 0.013 * spread), randfn(0.0, 0.013 * spread), -1.0)
	return [shown_at + turn * NickModel.MUZZLE, turn * way * SHELL_SPEED, Shots.SHELL37]


func _show(where: Vector3, speed: Vector3, turn: Quaternion) -> void:
	super(where, speed, turn)
	if _guns:
		_guns.pitch_scale = 1.9 if phase == UNDER else 1.0
