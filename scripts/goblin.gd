class_name Goblin
extends Node
## The XF-85 Goblin: a jet fighter that hangs in the B-29's rear bomb bay in place of
## the bombs there. A player climbs in, swings down on the trapeze, lets go, fights and
## has to catch the bar again with the hook. The host keeps its state; the PC of
## whoever sits in it flies it, and everybody else plays that back.
##
## Like the fighters, "at" is measured from the bomber but along the world's axes.

enum {STOWED, HUNG, FREE, LANDED, LOST}                    # HUNG: on the trapeze, not all the way in
enum {LOWER, LIFT, LET_GO, CATCH, BUMP, CRASH, LAND}       # what a pilot asks the host for
const SEAT := "goblin"
const HINGE := Vector3(0.0, -0.80, -0.25)     # of the trapeze, in the bomber
const SWINGS := deg_to_rad(82.0)
const TAKES := 7.0                 # seconds to swing out
const POUNDS := 5600.0
const FRAME := 900.0               # the trapeze
const MASS := 2150.0               # kilograms, with half its fuel
const WING := 8.4                  # square meters
const THRUST := 13300.0            # newtons at sea level
const BRAKES := 0.22
const MOST_PULL := 8.0             # g
const MOST_BANK := deg_to_rad(78.0)
const MOST_NOSE := deg_to_rad(70.0)
const ROLLS := 2.7                 # how fast the keys roll it and lift its nose, in radians per second
const LIFTS := 0.65
const REACH := 0.60                # how close the hook has to come to the bar
const GENTLE := 3.5                # and how slowly, in meters per second
const NEAR := 450.0                # from here on it can keep station
const ROUNDS := 1200
const GUN_EVERY := 0.030
const LEAST_HEIGHT := 150.0        # above the ground, to swing it out
const SITS := 0.86                 # its middle above the ground on the runner
const HARM := 6.0
const POINTS := [Vector3(0, 0, -2.1), Vector3(0, 0.6, 2.1), Vector3(3.1, -0.18, 1.5), Vector3(-3.1, -0.18, 1.5), Vector3(0, 1.4, 2.2), Vector3(0, 1.15, 0.2)]
const BOXES := [AABB(Vector3(-0.75, -0.9, -2.3), Vector3(1.5, 2.1, 4.7)), AABB(Vector3(-3.2, -0.35, -0.8), Vector3(6.4, 0.5, 2.6))]

static var wanted := false         # the host's choice, for everyone

var game: Node
var where := STOWED
var lowering := false
var out := 0.0                     # how far the trapeze is, 0 to 1
var health := 100.0
var parked: Array = []             # x, height, z and heading, once landed
var _told := STOWED                # what everybody has heard about

## In flight, on the pilot's PC.
var at := Vector3.ZERO
var travel := Vector3.FORWARD * 120.0
var want := Vector3.FORWARD        # where the pilot wants to go
var throttle := 0.8
var station_keeping := false       # holds the bomber's speed and course
var ammo := ROUNDS
var firing := false
var outside_view := false

## What is on screen.
var shown_at := Vector3.ZERO
var shown_speed := Vector3.ZERO    # compared with the bomber
var shown_turn := Quaternion.IDENTITY
var last_at := Vector3.ZERO

var _craft: GoblinModel
var _trapeze: Node3D
var _sign: Control
var _jet: AudioStreamPlayer3D
var _guns: AudioStreamPlayer3D
var _buffer := SnapshotBuffer.new()
var _before := Vector3.ZERO
var _turn := Quaternion.IDENTITY
var _before_turn := Quaternion.IDENTITY
var _up := Vector3.UP
var _stick_at := Vector2.ZERO      # where the stick in the cockpit is
var _by_keys := false              # steered with the keys, not the mouse
var _bank := 0.0                   # to the right, by the keys
var _rates := Vector2.ZERO         # how fast the keys roll and lift the nose
var _drift := Vector2.ZERO         # the mouse, while keeping station
var _hook_up := 0.0
var _since := 0.0                  # since it let go
var _asked := 0.0
var _sliding := false
var _send_timer := 0.0
var _gun_timer := 0.0
var _fired := 0
var _clock := 0.0
var _far_view := Vector3.ZERO


static func aboard(plane: String) -> bool:
	return wanted and plane == "b29"


func here() -> bool:
	return aboard(game.hull.title)


func pilot() -> int:
	return game.seats.get(SEAT, 0)


func mine() -> bool:
	return here() and pilot() == Net.my_id()


## Flying it, on this PC.
func flying() -> bool:
	return where == FREE and mine()


## Out of the bomber, so nothing that happens in there reaches them.
func away(id: int) -> bool:
	return id != 0 and here() and where >= FREE and pilot() == id


func may_board() -> bool:
	return here() and where == STOWED


## Pounds it adds to the bomber.
func weight() -> float:
	return 0.0 if not here() else FRAME + (POUNDS if where <= HUNG else 0.0)


## Drag on the bomber, measured in open bomb doors.
func drag() -> float:
	return 0.0 if not here() else (0.45 + 0.75 * out if where <= HUNG else 0.25 + 0.35 * out)


func pack() -> Array:
	return [where, lowering, health, parked, out]


## Back in the bay, whole and armed: a new flight, or the ground crew at the base.
func reset() -> void:
	where = STOWED
	_told = STOWED
	lowering = false
	out = 0.0
	health = 100.0
	ammo = ROUNDS
	parked = []
	firing = false
	station_keeping = false
	_buffer.clear()
	if Args.has("goblin-out"):        # for pictures: on the trapeze, or with --goblin-at=x,y,z near the bomber
		out = Args.number("goblin-out")
		lowering = true
		where = FREE if Args.has("goblin-at") else HUNG
		_told = where


# --- the host decides ------------------------------------------------------

@rpc("any_peer", "call_local", "reliable")
func ask(what: int, detail: Array) -> void:
	var sender := multiplayer.get_remote_sender_id()
	Net.receive(true, func() -> void:
		if Net.is_host() and here() and sender == pilot() and not game.wounds.dead(sender):
			_answer(what, detail))


func _answer(what: int, detail: Array) -> void:
	match what:
		LOWER when where <= HUNG and high_enough():
			where = HUNG
			lowering = true
		LIFT when where == HUNG:
			lowering = false
		LET_GO when where == HUNG and out > 0.98:
			where = FREE
		CATCH when where == FREE and lowering:
			where = HUNG
		BUMP when where == FREE:
			hurt(15.0)
			return
		CRASH when where == FREE:
			if detail.size() == 2 and detail[0] is String and detail[1] is Vector3 and detail[1].is_finite() and detail[0] != "":
				for i in 3:
					game.combat._take_hit(detail[0], detail[1])
			_lose()
			return
		LAND when where == FREE and detail.size() == 4:
			where = LANDED
			parked = detail
		_:
			return
	changed.rpc(pack())


func hurt(harm: float) -> void:
	if where > FREE:
		return
	health -= harm
	if health <= 0.0 and where == FREE:
		_lose()
	else:
		health = maxf(health, 5.0)
		changed.rpc(pack())


## Gone, and whoever was in it too.
func _lose() -> void:
	var who := pilot()
	health = 0.0
	where = LOST
	changed.rpc(pack())
	if who != 0:
		game.wounds._die(who)


@rpc("authority", "call_local", "reliable")
func changed(state: Array) -> void:
	var show := func() -> void:
		var before := where
		where = state[0]
		lowering = state[1]
		health = state[2]
		parked = state[3]
		if before != where:
			_moved(before)
	if Net.is_host():         # the host has these already
		_moved(_told)
	else:
		Net.receive(true, show)


## For somebody who joins later.
@rpc("authority", "reliable")
func catch_up(state: Array) -> void:
	Net.receive(true, func() -> void:
		where = state[0]
		lowering = state[1]
		health = state[2]
		parked = state[3]
		out = state[4]
		_told = where)


func _moved(before: int) -> void:
	if before == where:
		return
	_told = where
	var who: String = "You" if mine() else str(game.roster.get(pilot(), "Someone"))
	var say := ""
	match where:
		FREE:
			_buffer.clear()
			if mine():
				_start_flying()
			say = "The Goblin is away" if not mine() else ""
		HUNG when before == FREE:
			firing = false
			station_keeping = false
			game.combat.shake = maxf(game.combat.shake, 0.35)
			say = "Hooked on! G lifts you into the bay" if mine() else "%s hooked the Goblin back on" % who
		LANDED:
			say = "Down in one piece. The ground crew hangs the Goblin up again when the bomber is back" if mine() else "%s landed the Goblin" % who
		LOST:
			firing = false
			_craft_burst()
			say = "The Goblin is lost"
	if say != "" and game._hud:
		game._hud.notice(say)


func _craft_burst() -> void:
	var c: Combat = game.combat
	c._play_at(GunSound.boom(), c._plane.inverse() * shown_at.limit_length(60.0), 6.0 - shown_at.length() * 0.012, 20.0)
	c._burst(shown_at, shown_speed, 22, 5.0)


## Room below for the trapeze, and for a fall before the jet flies.
func high_enough() -> bool:
	var s: FlightState = game.flight.shown
	return s.ground == FlightState.FLYING and s.altitude - Land.hill(s.x, s.z) > LEAST_HEIGHT


# --- where things are ------------------------------------------------------

## The bar in the bomber.
func bar() -> Vector3:
	return HINGE + _swing() * Vector3(0, 0, -GoblinModel.LEG)


func _swing() -> Basis:
	return Basis(Vector3.RIGHT, -SWINGS * smoothstep(0.0, 1.0, out))


## The bomber's way through the air.
static func course_of(s: FlightState) -> Vector3:
	var up := FlightModel.climb_rate(s) if s.ground == FlightState.FLYING else 0.0
	var on := sqrt(maxf(s.speed * s.speed - up * up, 0.0))
	return Vector3(sin(s.heading) * on, up, -cos(s.heading) * on)


## From the hook to the bar as the bomber's crew would say it: right, up, back.
func gap() -> Vector3:
	var plane: Basis = game.flight.shown.basis()
	return bar() - plane.inverse() * (shown_at + Basis(shown_turn) * GoblinModel.HOOK)


## The view from its seat, in the bomber's space.
func view(member: CrewMember) -> Transform3D:
	var back: Basis = game.combat._plane.inverse()
	var turn := back * Basis(shown_turn)
	var spot := back * shown_at
	if where != FREE:
		return Transform3D(turn * Basis.from_euler(Vector3(member.look_pitch, member.look_yaw, 0.0)), spot + turn * GoblinModel.EYE)
	if outside_view:
		var on := back * _far_view.normalized()
		var over := back * Vector3.UP
		return Transform3D(Basis.looking_at(on - over * 0.10, over), spot - on * 10.0 + over * 2.4)
	return Transform3D(turn, spot + turn * GoblinModel.EYE)


# --- flying ----------------------------------------------------------------

func _start_flying() -> void:
	var s: FlightState = game.flight.shown
	var plane := s.basis()
	_turn = plane.get_rotation_quaternion()
	at = plane * (bar() - GoblinModel.HOOK)
	travel = course_of(s) - plane.y * 3.0
	want = (travel.normalized() - plane.y * 0.06).normalized()
	_up = plane.y
	_before = at
	_before_turn = _turn
	shown_at = at
	last_at = at
	_far_view = travel.normalized()
	throttle = 0.85
	station_keeping = false
	_by_keys = false
	_sliding = false
	_drift = Vector2.ZERO
	_since = 0.0
	_asked = 0.0


func _key(code: Key) -> float:
	return game._key(code) if game._playing() else 0.0


func _physics_process(delta: float) -> void:
	if not here() or not game._aboard:
		return
	if not Args.has("goblin-hold"):       # for pictures: stops halfway
		out = move_toward(out, 1.0 if lowering else 0.0, delta / TAKES)
	if Net.is_host():
		_keep(delta)
	if where == STOWED:
		ammo = mini(ammo + ceili(delta * 40.0), ROUNDS)
	if flying():
		_before = at
		_before_turn = _turn
		_fly(delta)
		_send_timer += delta
		if _send_timer >= Combat.SEND_EVERY - 0.001 and Net.is_online():
			_send_timer = 0.0
			var speed := travel - course_of(game.flight.shown)
			moved.rpc(PackedFloat32Array([at.x, at.y, at.z, speed.x, speed.y, speed.z, _turn.x, _turn.y, _turn.z, _turn.w, 1.0 if firing else 0.0, throttle]), Net.now())


func _ready() -> void:
	reset()


func _keep(delta: float) -> void:
	if where == HUNG:
		if lowering and not high_enough():
			lowering = false
			changed.rpc(pack())
		elif not lowering and out <= 0.0:
			where = STOWED
			changed.rpc(pack())
	elif where == STOWED:
		health = minf(health + delta * 4.0, 100.0)
	elif where == FREE and not game.crew.has(pilot()) and not Args.has("goblin-at"):
		_lose()


@rpc("any_peer", "unreliable")
func moved(data: PackedFloat32Array, sent_at: float) -> void:
	var sender := multiplayer.get_remote_sender_id()
	Net.receive(false, func() -> void:
		if sender == pilot() and where == FREE and data.size() == 12:
			_buffer.push(sent_at, data, Net.now()))


func _fly(delta: float) -> void:
	_since += delta
	_asked -= delta
	_clock += delta
	var s: FlightState = game.flight.shown
	var plane := s.basis()
	var bomber := course_of(s)
	var high := s.altitude + at.y
	var fit: bool = not game.wounds.down(Net.my_id())
	if _sliding:
		_slide(delta, s, bomber)
		return
	var air := 1.225 * exp(-maxf(high, 0.0) / 9300.0)
	var speed := maxf(travel.length(), 1.0)
	var push := 0.5 * air * speed * speed * WING
	var most := THRUST * pow(air / 1.225, 0.8)
	var side := _key(KEY_D) - _key(KEY_A) if fit else 0.0
	# The same keys as the bomber's: push to dive, pull to climb, Shift and Ctrl for power.
	var pulls := _key(KEY_S) - _key(KEY_W) if fit else 0.0
	if Prefs.of("stick_flip"):
		pulls = -pulls
	var power := _key(KEY_SHIFT) - _key(KEY_CTRL) if fit else 0.0
	var brake := 0.0
	var hook := at + Basis(_turn) * GoblinModel.HOOK
	var to_bar := plane * bar() - hook
	if station_keeping and to_bar.length() > NEAR * 1.3:
		station_keeping = false
	if station_keeping:
		# Moves are slower the closer it gets, like a careful pilot's.
		var pace := clampf(to_bar.length() / 9.0, 0.22, 3.0)
		_drift *= exp(-delta * 1.2)
		var nudge := Vector3(side * 2.2 * pace + _drift.x, pulls * 2.0 * pace + _drift.y, -power * 3.0 * pace)
		var goal := bomber + plane * nudge
		want = goal.normalized()
		var need := (goal.length() - speed) * 1.6 * MASS + _drag(push, air, speed, 1.0)
		throttle = clampf(need / most, 0.0, 1.0)
		brake = clampf(-need / maxf(BRAKES * push, 1.0), 0.0, 1.0)
	else:
		throttle = clampf(throttle + power * 0.5 * delta, 0.0, 1.0)
		if power < 0.0 and throttle <= 0.0:
			brake = 1.0
		_steer_by_keys(delta, side, pulls, speed)
	# The nose follows as fast as the wings can pull it round.
	var lift := 1.45 * push / MASS
	var pull := minf(sqrt(maxf(lift * lift - 96.0, 4.0)), MOST_PULL * 9.81)
	var old := travel / speed
	var angle := old.angle_to(want)
	var now := old
	if angle > 0.0001:
		now = old.slerp(want, minf(1.0, minf(pull / speed, angle * 6.0) * delta / angle)).normalized()
	var pulled := (now - old) * speed / delta + Vector3.UP * 9.81
	_up = (_up - now * _up.dot(now)).normalized()
	pulled -= now * pulled.dot(now)
	var level := plane.y if station_keeping else (Vector3.UP.rotated(now, _bank) if _by_keys else pulled)
	level -= now * level.dot(now)
	if level.length() > 0.5:
		_up = _up.rotated(now, clampf(_up.signed_angle_to(level, now) * 5.5, -5.0, 5.0) * delta)
	var g := pulled.length() / 9.81
	var gain := (throttle * most - _drag(push, air, speed, g) - brake * BRAKES * push) / MASS - 9.81 * now.y
	travel = now * (speed + gain * delta)
	if lift < 9.81:                          # too slow to hold itself up
		travel += Vector3.DOWN * (9.81 - lift) * delta
	# The bomber pushes a cushion of rough air along below it.
	var rough := clampf(1.0 - (plane.inverse() * at - Vector3(0, -5.0, 0)).length() / 16.0, 0.0, 1.0)
	if rough > 0.0 and _since > 1.0:
		travel += (plane * Vector3(sin(_clock * 2.3) + sin(_clock * 3.9), sin(_clock * 1.7) + sin(_clock * 4.7) - 0.5, sin(_clock * 2.9)) * 0.9 * rough) * delta
	at += (travel - bomber) * delta
	_turn = _turn.slerp(Quaternion(Basis.looking_at(now, _up)), 1.0 - exp(-delta * 9.0)).normalized()
	_catch(s, plane, bomber, hook)
	_touch(s, plane)


## The stick, as in the bomber but quicker: the plane turns as long as it is banked, and
## with hands off the wings and the nose come level by themselves.
func _steer_by_keys(delta: float, side: float, pulls: float, speed: float) -> void:
	if not _by_keys:
		if side == 0.0 and pulls == 0.0:
			return
		_by_keys = true
		var on := travel / speed
		var level := (Vector3.UP - on * on.y).normalized()
		_bank = clampf(level.signed_angle_to(_up, on), -MOST_BANK, MOST_BANK)
		_rates = Vector2.ZERO
	var nose := asin(clampf(want.y, -1.0, 1.0))
	var roll := side * ROLLS if side != 0.0 else clampf(-_bank * 1.5, -0.7, 0.7)
	var lift := pulls * LIFTS if pulls != 0.0 else clampf(-nose * 0.8, -0.10, 0.10)
	_rates = _rates.lerp(Vector2(roll, lift), 1.0 - exp(-delta * 8.0))
	_bank = clampf(_bank + _rates.x * delta, -MOST_BANK, MOST_BANK)
	nose = clampf(nose + _rates.y * delta, -MOST_NOSE, MOST_NOSE)
	# Pulling in a bank tightens the turn.
	var turn := 9.81 * tan(_bank) / maxf(speed, 60.0) + maxf(_rates.y, 0.0) * sin(_bank) if pulls > 0.0 else 9.81 * tan(_bank) / maxf(speed, 60.0)
	var flat := Vector3(want.x, 0.0, want.z).normalized().rotated(Vector3.UP, -turn * delta)
	want = _in_reach(flat * cos(nose) + Vector3.UP * sin(nose))


## Never further off than the pilot can see over the nose.
func _in_reach(way: Vector3) -> Vector3:
	var on := travel.normalized()
	var off := on.angle_to(way)
	return on.slerp(way, 0.55 / off).normalized() if off > 0.55 else way.normalized()


func _drag(push: float, air: float, speed: float, g: float) -> float:
	var lift := g * MASS * 9.81 / maxf(push, 1.0)
	var mach := speed / lerpf(340.0, 300.0, clampf((1.225 - air) / 0.8, 0.0, 1.0))
	return push * (0.030 + 0.070 * lift * lift + 0.35 * maxf(mach - 0.82, 0.0))


## Does the hook meet the bar?
func _catch(s: FlightState, plane: Basis, bomber: Vector3, was: Vector3) -> void:
	if _since < 2.0 or _asked > 0.0 or not lowering or out < 0.98:
		return
	var target := plane * bar()
	var hook := at + Basis(_turn) * GoblinModel.HOOK
	if Geometry3D.get_closest_point_to_segment(target, was, hook).distance_to(target) > REACH:
		return
	_asked = 1.0
	var closing := travel - bomber
	if closing.length() > GENTLE:
		ask.rpc_id(1, BUMP, [])
		travel -= closing * 1.4 + plane.y * 3.0
		station_keeping = false
		if game._hud:
			game._hud.notice("Too fast! The hook jumped off the bar")
	else:
		ask.rpc_id(1, CATCH, [])


## The bomber or the ground.
func _touch(s: FlightState, plane: Basis) -> void:
	var back := plane.inverse()
	if _since > 1.5 and at.length() < 40.0:
		for point: Vector3 in POINTS:
			var p := back * (at + Basis(_turn) * point)
			for box: Dictionary in game.hull.hit_boxes:
				if (box.box as AABB).has_point(p):
					_crash([box.part, p])
					return
	var x := s.x + at.x
	var z := s.z + at.z
	var floor_ := Land.hill(x, z)
	if s.altitude + at.y - floor_ > SITS:
		return
	var level := (Basis(_turn) * Vector3.UP).y > 0.88
	if game.mission.on and Land.is_land(x, z) and travel.y > -5.0 and travel.length() < 95.0 and level:
		_sliding = true
		travel.y = 0.0
		firing = false
	else:
		_crash(["", Vector3.ZERO])


func _crash(detail: Array) -> void:
	if _asked <= 0.0:
		_asked = 3.0
		ask.rpc_id(1, CRASH, detail)


## On its steel runner.
func _slide(delta: float, s: FlightState, bomber: Vector3) -> void:
	throttle = 0.0
	var speed := maxf(travel.length() - 6.0 * delta, 0.0)
	travel = travel.normalized() * speed if speed > 0.0 else Vector3.ZERO
	at += (travel - bomber) * delta
	at.y = Land.hill(s.x + at.x, s.z + at.z) + SITS - s.altitude
	var on := Basis(_turn) * Vector3.FORWARD
	on.y = 0.0
	_turn = _turn.slerp(Quaternion(Basis.looking_at(on, Vector3.UP)), 1.0 - exp(-delta * 5.0))
	if speed < 0.5 and _asked <= 0.0:
		_asked = 2.0
		ask.rpc_id(1, LAND, [s.x + at.x, s.altitude + at.y, s.z + at.z, atan2(on.x, -on.z)])


## The pilot's keys and mouse. True for those that mean something here.
func input(event: InputEvent) -> bool:
	if event is InputEventMouseMotion and where == FREE and game._playing():
		var by := Prefs.turn(event.screen_relative, game._camera.fov, false)
		if station_keeping:
			_drift = (_drift + Vector2(by.x, -by.y) * 14.0).limit_length(5.0)
			return true
		if event.screen_relative.length() > 2.0 and _key(KEY_W) + _key(KEY_S) + _key(KEY_A) + _key(KEY_D) == 0.0:
			_by_keys = false
		want = want.rotated(Vector3.UP, -by.x)
		var right := want.cross(Vector3.UP).normalized()
		var steeper := want.rotated(right, -by.y)
		if absf(steeper.y) < 0.96:
			want = steeper
		want = _in_reach(want)
		return true
	if not event is InputEventKey or not event.pressed or event.echo:
		return false
	match event.physical_keycode:
		KEY_G:
			if where <= HUNG:
				if not lowering and not high_enough():
					game._hud.notice("Too low to swing out the trapeze") if game._hud else null
				else:
					ask.rpc_id(1, LIFT if lowering else LOWER, [])
		KEY_SPACE:
			if where == HUNG and out > 0.98:
				ask.rpc_id(1, LET_GO, [])
			elif where == FREE:
				if not station_keeping and gap().length() > NEAR:
					game._hud.notice("Come within %d meters of the trapeze first" % NEAR) if game._hud else null
				else:
					station_keeping = not station_keeping
					_by_keys = false
					_drift = Vector2.ZERO
		KEY_F:
			outside_view = not outside_view
		KEY_E:
			if where == STOWED:
				return false
			if game._hud and where <= FREE:
				game._hud.notice("Lift the Goblin into the bay first (G)" if where == HUNG else "Hook on to the trapeze first")
		KEY_1, KEY_R, KEY_X, KEY_B, KEY_T, KEY_Q, KEY_L:
			pass
		_:
			return false
	return true


# --- on screen -------------------------------------------------------------

func update(delta: float) -> void:
	var show_it: bool = here() and (game._aboard or game._menu != null)
	if show_it and _trapeze == null and DisplayServer.get_name() != "headless":
		_make()
	if _craft:
		_craft.visible = show_it and where != LOST
		_trapeze.visible = show_it
	if not show_it:
		return
	var plane: Basis = game.combat._plane
	var s: FlightState = game.flight.shown
	last_at = shown_at
	match where:
		STOWED, HUNG:
			var turn := Basis(Vector3.BACK, 0.02 * out * sin(Time.get_ticks_msec() * 0.0017)) * Basis(Vector3.RIGHT, 0.015 * out * sin(Time.get_ticks_msec() * 0.0023))
			shown_at = plane * (bar() - turn * GoblinModel.HOOK)
			shown_turn = (plane * turn).get_rotation_quaternion()
			shown_speed = Vector3.ZERO
			firing = false
		FREE:
			if flying():
				var part := Engine.get_physics_interpolation_fraction()
				shown_at = _before.lerp(at, part)
				shown_turn = _before_turn.slerp(_turn, part)
				shown_speed = travel - course_of(s)
				_far_view = _far_view.lerp(travel.normalized(), 1.0 - exp(-delta * 4.0))
				firing = game._playing() and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and ammo > 0 and not _sliding and not game.wounds.down(Net.my_id())
			else:
				_play_back(plane)
		LANDED:
			if parked.size() == 4:
				shown_at = Vector3(parked[0] - s.x, parked[1] - s.altitude, parked[2] - s.z)
				shown_turn = Quaternion(Vector3.UP, -float(parked[3]))
				shown_speed = -course_of(s)
	_shoot(delta)
	if _craft == null:
		return
	_trapeze.transform = Transform3D(_swing(), HINGE)
	GoblinModel.push(_trapeze, _swing())
	_craft.transform = Transform3D(Basis(shown_turn), shown_at)
	var close := where <= HUNG or where == FREE and lowering and gap().length() < 130.0
	_hook_up = move_toward(_hook_up, 1.0 if close else 0.0, delta * 0.7)
	_craft.pose(clampf((out - 0.52) / 0.42, 0.0, 1.0) if where <= HUNG else 1.0, _hook_up, throttle if where == FREE else 0.0)
	if game.get_viewport().get_camera_3d().global_position.distance_to(_craft.global_position) < 15.0:
		_move_cockpit(delta, s)
	var in_it: bool = mine() and not outside_view
	_craft.pilot.visible = pilot() != 0 and not (in_it and where != LOST)
	_hear(delta)
	if _sign:
		_sign.visible = mine() and where == FREE and not game.wounds.down(Net.my_id())
		_sign.queue_redraw()


## The stick, the levers and the dials. Only for whoever is close enough to see them.
func _move_cockpit(delta: float, s: FlightState) -> void:
	var pushed := Vector2.ZERO
	var speed := course_of(s)
	if flying():
		speed = travel
		if _by_keys:
			pushed = Vector2(_rates.x / ROLLS, _rates.y / LIFTS)
		else:
			var off := _turn.inverse() * want
			pushed = Vector2(off.x, off.y) * 3.0
	elif where == FREE:
		speed = course_of(s) + shown_speed
	elif where == LANDED:
		speed = Vector3.ZERO
	_stick_at = _stick_at.lerp(pushed.limit_length(1.0), 1.0 - exp(-delta * 9.0))
	_craft.cockpit.work(_stick_at, throttle if where == FREE else 0.0, _hook_up)
	_craft.cockpit.read(speed.length(), s.altitude + shown_at.y, speed.y, Basis(shown_turn), throttle if where == FREE else 0.0, ammo / 1200.0, 0.85, where <= HUNG)


func _play_back(plane: Basis) -> void:
	var n := _buffer.sample(Net.frame_time)
	if n.is_empty():
		if Args.has("goblin-at"):
			var p := Args.text("goblin-at").split_floats(",")
			shown_at = plane * Vector3(p[0], p[1], p[2])
			shown_turn = (plane * Basis(Vector3.BACK, 0.25)).get_rotation_quaternion()
			return
		shown_at = plane * (bar() - GoblinModel.HOOK)
		return
	var a: PackedFloat32Array = n.a
	var b: PackedFloat32Array = n.b
	shown_speed = Vector3(a[3], a[4], a[5]).lerp(Vector3(b[3], b[4], b[5]), n.weight)
	shown_at = Vector3(a[0], a[1], a[2]).lerp(Vector3(b[0], b[1], b[2]), n.weight) + shown_speed * float(n.guess)
	shown_turn = Quaternion(a[6], a[7], a[8], a[9]).normalized().slerp(Quaternion(b[6], b[7], b[8], b[9]).normalized(), n.weight)
	firing = b[10] > 0.5
	throttle = b[11]


func _make() -> void:
	_craft = GoblinModel.new()
	game.outside.add_child(_craft)
	_trapeze = GoblinModel.trapeze()
	game.add_child(_trapeze)
	_jet = AudioStreamPlayer3D.new()
	_jet.stream = GunSound.wind()
	_jet.unit_size = 26.0
	_jet.max_distance = 1800.0
	_guns = AudioStreamPlayer3D.new()
	_guns.stream = GunSound.turret()
	_guns.unit_size = 24.0
	_guns.pitch_scale = 1.12
	for one: AudioStreamPlayer3D in [_jet, _guns]:
		one.bus = "Battle"
		_craft.add_child(one)


func _hear(_delta: float) -> void:
	var runs := where == FREE
	if runs != _jet.playing:
		_jet.play() if runs else _jet.stop()
	_jet.pitch_scale = 1.3 + throttle * 0.7
	_jet.volume_db = lerpf(-10.0, 0.0, throttle)
	if firing != _guns.playing:
		_guns.play() if firing else _guns.stop()
	if _sign == null and game._hud and mine():
		_sign = Control.new()
		_sign.set_anchors_preset(Control.PRESET_FULL_RECT)
		_sign.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_sign.draw.connect(_draw_sight)
		game._hud.add_child(_sign)


## Four guns in the nose. The rounds count on the pilot's PC.
func _shoot(delta: float) -> void:
	if not firing or where != FREE:
		_gun_timer = 0.0
		return
	_gun_timer -= delta
	var turn := Basis(shown_turn)
	while _gun_timer <= 0.0:
		_gun_timer += GUN_EVERY
		_fired += 1
		var from := shown_at + turn * Vector3(0.62 if _fired % 2 == 0 else -0.62, 0.10 + 0.17 * (_fired / 2 % 2), -1.45)
		var way := (turn * Vector3(randfn(0.0, 0.0022), randfn(0.0, 0.0022), -1.0)).normalized()
		var lasts := Combat.GUN_RANGE
		if flying():
			ammo = maxi(ammo - 2, 0)
			var back: Basis = game.combat._plane.inverse()
			if shown_at.length() < 700.0:
				var struck: Dictionary = game.hull.own_hit(back * from, back * (from + way * 800.0))
				if not struck.is_empty():
					lasts = (back * from).distance_to(struck.at) / Combat.GUN_SPEED
					if (struck.at as Vector3).length() < 40.0:
						game.combat.shoot_self.rpc_id(1, struck.part, struck.at)
		game.combat._shots.fire(from, shown_speed + way * Combat.GUN_SPEED, Shots.MINE if flying() else Shots.OURS, _fired % 4 < 2, lasts, pilot() if flying() else 0)
		if flying():
			game.combat._count_round(pilot(), 0)
		game.combat._smoke.puff(Smoke.FLASH, from + way * 0.3, shown_speed, 0.03, 0.6, 0.3)


## An enemy's round.
func is_hit(from: Vector3, to: Vector3) -> bool:
	if not here() or where != FREE or to.distance_squared_to(shown_at) > 900.0 and from.distance_squared_to(shown_at) > 900.0:
		return false
	var back := Basis(shown_turn).inverse()
	var a := back * (from - last_at)
	var b := back * (to - shown_at)
	for box: AABB in BOXES:
		if box.has_point(b) or box.intersects_segment(a, b):
			if Net.is_host():
				hurt.call_deferred(HARM)
			game.combat._smoke.puff(Smoke.SPARK, shown_at, shown_speed, 0.12, 1.2, 0.3)
			return true
	return false


# --- what the pilot reads --------------------------------------------------

func _draw_sight() -> void:
	var camera: Camera3D = game._camera
	var back: Basis = game.combat._plane.inverse()
	var paper := Color(1.0, 0.86, 0.55, 0.9)
	var put := func(way: Vector3) -> Vector2:
		var spot := camera.position + back * way * 600.0
		return Vector2(-100, -100) if camera.is_position_behind(spot) else camera.unproject_position(spot)
	var nose: Vector2 = put.call(Basis(shown_turn) * Vector3.FORWARD)
	if not station_keeping:
		_sign.draw_arc(nose, 34.0, 0.0, TAU, 48, paper, 1.5, true)
		_sign.draw_circle(nose, 2.0, paper)
		for i in 4:
			var way := Vector2.RIGHT.rotated(i * PI * 0.5)
			_sign.draw_line(nose + way * 34.0, nose + way * 42.0, paper, 1.5, true)
		_sign.draw_arc(put.call(want), 9.0, 0.0, TAU, 24, Color(1, 1, 1, 0.65), 1.5, true)
	if not lowering:
		return
	# The bar, and the hook while they are close.
	var target := bar()
	var off := gap()
	var far := off.length()
	var size := _sign.size
	var green := Color(0.62, 1.0, 0.62, 0.95)
	var seen := not camera.is_position_behind(target)
	var spot := camera.unproject_position(target) if seen else Vector2(-1, -1)
	if seen and Rect2(Vector2.ZERO, size).grow(-20.0).has_point(spot):
		var r := clampf(500.0 / maxf(far, 1.0), 9.0, 40.0)
		for i in 4:
			var way := Vector2(1, 1).rotated(i * PI * 0.5) * r
			_sign.draw_polyline([spot + way * Vector2(1, 0.5), spot + way, spot + way * Vector2(0.5, 1)], green, 2.0, true)
		_sign.draw_string(ThemeDB.fallback_font, spot + Vector2(r + 8.0, 5.0), "trapeze  %d m" % roundi(far) if far > 12.0 else "%.1f m" % far, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, green)
	else:
		var local := camera.basis.inverse() * (target - camera.position)
		var way := Vector2(local.x, -local.y).normalized()
		var tip := size * 0.5 + way * size * Vector2(0.32, 0.30)
		var aside := way.orthogonal() * 9.0
		_sign.draw_colored_polygon([tip + way * 16.0, tip + aside, tip - aside], green)
		_sign.draw_string(ThemeDB.fallback_font, tip - way * 24.0 - Vector2(30, 0), "trapeze %d m" % roundi(far), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, green)
	if far > 40.0:
		return
	# From behind: how far the hook is off to the side and up or down.
	var middle := Vector2(size.x * 0.5, size.y * 0.80)
	_sign.draw_circle(middle, 62.0, Color(0, 0, 0, 0.45), true, -1.0, true)
	_sign.draw_arc(middle, 62.0, 0.0, TAU, 64, Color(green, 0.5), 1.5, true)
	_sign.draw_line(middle - Vector2(17, 0), middle + Vector2(17, 0), green, 4.0, true)
	var here_ := (Vector2(-off.x, off.y) * 11.0).limit_length(58.0)
	_sign.draw_circle(middle + here_, 5.0, paper if off.length() > 1.5 else green, true, -1.0, true)
	_sign.draw_string(ThemeDB.fallback_font, middle + Vector2(74, 6), "%.1f m %s" % [absf(off.z), "ahead" if off.z < 0.0 else "behind you"], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, green)


func task() -> String:
	match where:
		STOWED: return "The Goblin hangs in the bay. G swings it out" if high_enough() else "The Goblin can go out once the bomber has some height"
		HUNG: return "The trapeze swings out" if lowering and out < 0.98 else ("Let go with Space, and the nose down at once" if lowering else "Back into the bay")
		FREE:
			if _sliding:
				return "Sliding on the runner"
			if station_keeping:
				return "Bring the hook up to the bar from below and behind, slowly"
			return "Keep the fighters off the bomber. Come back to the trapeze from behind, then Space"
		LANDED: return "You wait at the field for the bomber"
	return ""


## In short lines down the left side, clear of the dials. The speed in brackets is
## measured from the bomber.
func status() -> String:
	var keys := ""
	match where:
		STOWED: keys = "G swing out\nE climb back into the bomber"
		HUNG: keys = "Space let go\nG back into the bay" if lowering else "G swing out"
		FREE:
			keys = "W/S pitch   A/D bank\nShift/Ctrl throttle\nMouse aims   Left click fire\nSpace keep station   F view"
			if station_keeping:
				keys = "Shift/Ctrl closer, back\nW/S %s   A/D left, right\nMouse nudges\nSpace fly freely   F view" % ("up, down" if Prefs.of("stick_flip") else "down, up")
	if where != FREE:
		return "Goblin    %d rounds    hull %d%%\n%s" % [ammo, roundi(health), keys]
	var s: FlightState = game.flight.shown
	var closing := travel.length() - s.speed
	return "Goblin    %d mph (%s%d)\n%s ft    throttle %d%%\n%d rounds    hull %d%%\n%s" % [roundi(travel.length() * 2.237), "+" if closing >= 0.0 else "", roundi(closing * 2.237),
		game._commas(roundi((s.altitude + at.y) * 3.2808 / 10.0) * 10), roundi(throttle * 100.0), ammo, roundi(health), keys]
