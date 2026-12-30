class_name FlightModel
extends RefCounted
## A heavy four-engine bomber: weight, lift, drag and what the engines pull.
##
## The numbers are those of the real planes, in newtons, kilograms and meters.
## Whatever leaves the plane, bombs or fuel, makes it lighter: it then needs less
## speed to stay up and less power to hold its height. "pitch" is the way the plane
## moves, so level means level flight. The few degrees the nose really points above
## that when it is slow are left out.

## wing: its area. drag: of the clean plane. induced: the drag that comes with lift.
## power: watts of one engine at full throttle. propeller: how much of that pulls.
## clean, flaps: the most the wing lifts, without and with flaps, see flaps(). empty: pounds with crew, guns and oil. fuel: pounds in full tanks.
## The B-29's stalling speeds follow the table in its manual: 140 mph at 130,000 lb,
## 114 with full flaps. Both planes climb about as fast as the real ones.
const PLANES := {
	"b29": {"wing": 161.3, "drag": 0.0241, "induced": 0.0368, "power": 1.6405e6, "propeller": 0.88, "clean": 1.49, "flaps": 2.25, "empty": 80000.0, "fuel": 27000.0},
	"b17": {"wing": 131.9, "drag": 0.0302, "induced": 0.0513, "power": 0.8948e6, "propeller": 0.80, "clean": 1.45, "flaps": 2.00, "empty": 41000.0, "fuel": 10200.0},
}
const POUND := 0.4536
const SLIPPING := 32.0           # propellers pull less than their power says below this speed
const WHEELS_DRAG := 0.020       # added to the drag of the clean plane
const FLAPS_DRAG := 0.020
const DOORS_DRAG := 0.012
const DEAD_DRAG := 0.003         # each propeller that stands still
const ROLLING_DRAG := 0.30

const GRAVITY := 9.81
const MIN_ALTITUDE := 120.0      # free flight stops here instead of crashing
const MAX_ALTITUDE := 10700.0
const MAX_PITCH := deg_to_rad(20.0)
const MAX_BANK := deg_to_rad(42.0)
const HARD := 5.5                # coming down faster than this breaks the plane
const GEAR_TIME := 7.0
## Tests can fly the route faster without changing how the plane handles.
static var distance_scale := 1.0
## These belong to the plane in use. measure() sets them.
static var wheels := 3.05        # from the ground to the middle, on its wheels
static var wheels_ahead := 3.76  # how far in front of the middle the main wheels are
static var belly := 1.75         # and on its belly
static var tail_wheel := Vector2.ZERO    # how far behind the middle it is, and how far below. Zero is a nose wheel
static var stance := 0.0         # how far the nose points up when it stands on its tail wheel
static var plane: Dictionary = PLANES.b29
## Whether the ground is solid. Off in free flight.
static var solid_ground := false


static func measure(hull: Hull) -> void:
	plane = PLANES[hull.title]
	wheels = hull.wheels
	wheels_ahead = hull.wheels_ahead
	belly = hull.belly
	tail_wheel = hull.tail_wheel
	stance = atan((wheels - tail_wheel.y) / (wheels_ahead + tail_wheel.x)) if tail_wheel != Vector2.ZERO else 0.0


## Kilograms. bombs: their pounds. fuel: 1 is full.
static func mass(bombs: float, fuel: float) -> float:
	return (float(plane.empty) + bombs + float(plane.fuel) * fuel) * POUND


## The plane on the way: some fuel gone, no bombs.
static func usual_mass() -> float:
	return mass(0.0, 0.8)


static func air(altitude: float) -> float:
	return 1.225 * exp(-altitude / 9300.0)


## What an engine in this state still gives, from 0 to 1.
static func strength(health: float) -> float:
	return 0.65 * clampf(health / 0.35, 0.0, 1.0) + 0.35 * clampf((health - 0.35) / 0.65, 0.0, 1.0)


## All of them together, from 0 to 1.
static func power(engines: PackedFloat32Array) -> float:
	if engines.is_empty():
		return 1.0
	var out := 0.0
	for e in engines:
		out += strength(e) / engines.size()
	return out


## Pull missing on one side, in meters from the middle. Positive is to the right.
static func uneven(engines: PackedFloat32Array, pulls: PackedFloat32Array) -> float:
	var out := 0.0
	for i in engines.size():
		out += (1.0 - strength(engines[i])) * pulls[i]
	return out


## How far the flaps are out. The copilot sets them with the wheels, and after take-off
## leaves them out until the plane is fast enough or well clear of the ground.
static func flaps(s: FlightState, heavy: float) -> float:
	if s.gear >= 1.0:
		return 1.0
	var clean := sqrt(2.0 * heavy * GRAVITY / (air(s.altitude) * float(plane.wing) * float(plane.clean)))
	return maxf(s.gear, (1.0 - smoothstep(1.10, 1.25, s.speed / clean)) * clampf((300.0 - s.altitude) / 150.0, 0.0, 1.0))


## Slower than this the wings no longer carry it. heavy: kilograms.
static func stall(s: FlightState, heavy: float, torn := Vector3.ZERO) -> float:
	var lift: float = lerpf(plane.clean, plane.flaps, flaps(s, heavy)) * (1.0 - 0.10 * (torn.x + torn.y))
	return sqrt(2.0 * heavy * GRAVITY / (cos(s.bank) * air(s.altitude) * float(plane.wing) * lift))


static func lift_off(heavy: float) -> float:
	return 1.08 * sqrt(2.0 * heavy * GRAVITY / (air(0.0) * float(plane.wing) * float(plane.flaps)))


## Newtons forward at full throttle.
static func thrust(speed: float, part: float) -> float:
	return part * 4.0 * float(plane.power) * float(plane.propeller) / sqrt(speed * speed + SLIPPING * SLIPPING)


## Newtons backward at this speed. aside: see uneven().
static func drag(s: FlightState, speed: float, heavy: float, engines: PackedFloat32Array, aside: float, doors: float, torn: Vector3) -> float:
	var wings := torn.x + torn.y
	var push := 0.5 * air(s.altitude) * speed * speed * float(plane.wing)
	var shape := float(plane.drag) + WHEELS_DRAG * s.gear + FLAPS_DRAG * flaps(s, heavy) + DOORS_DRAG * doors + DEAD_DRAG * engines.count(0.0) + 0.010 * wings + 0.006 * torn.z
	shape += 0.00006 * aside * aside * s.throttle        # it flies a little sideways
	var carried := heavy * GRAVITY / cos(s.bank)
	return push * shape + float(plane.induced) * (1.0 + 0.2 * wings) * carried * carried / maxf(push, 1.0)


## How fast it can climb at full throttle, in meters per second. Less than 0: it cannot
## hold its height. It flies at its best speed, straight, with the wheels up.
static func best_climb(altitude: float, heavy: float, engines: PackedFloat32Array, pulls: PackedFloat32Array, torn: Vector3) -> float:
	var s := FlightState.new()
	s.altitude = maxf(altitude, 300.0)
	s.throttle = 1.0
	var part := power(engines)
	var aside := uneven(engines, pulls)
	var slow := stall(s, heavy, torn)
	var best := -INF
	for i in 12:
		var v := slow * (1.10 + i * 0.06)
		best = maxf(best, (thrust(v, part) - drag(s, v, heavy, engines, aside, 0.0, torn)) * v / (heavy * GRAVITY))
	return best


## stick.x: roll right is positive. stick.y: nose up is positive.
## engines: health of each, from 0 to 1. pulls: how far each sits from the middle.
## brake: the wheel brakes, 0 to 1. doors: how far the bomb bay is open, 0 to 1.
## torn: how badly the left wing, the right wing and the tail are shot up, 0 to 1.
## heavy: kilograms. lean: how much more fuel the right wing holds, as a part of the weight.
static func step(s: FlightState, stick: Vector2, throttle_change: float, dt: float,
		engines := PackedFloat32Array(), pulls := PackedFloat32Array(), brake := 0.0, doors := 0.0, torn := Vector3.ZERO, heavy := 0.0, lean := 0.0) -> void:
	if heavy <= 0.0:
		heavy = usual_mass()
	var aside := uneven(engines, pulls)
	s.throttle = clampf(s.throttle + throttle_change * 0.25 * dt, 0.0, 1.0)
	var pull := thrust(s.speed, power(engines)) * s.throttle
	var held := drag(s, s.speed, heavy, engines, aside, doors, torn)
	if s.ground != FlightState.FLYING:
		_roll(s, stick, pull / heavy, 0.5 * air(0.0) * s.speed * s.speed * float(plane.wing) * (float(plane.drag) + WHEELS_DRAG + FLAPS_DRAG) / heavy, heavy, aside, brake, dt)
		return
	s.gear = move_toward(s.gear, s.lever, dt / GEAR_TIME)

	var want_bank_rate := stick.x * deg_to_rad(15.0)
	if absf(stick.x) < 0.05:
		# Hands off, the wings slowly come level.
		want_bank_rate = clampf(-s.bank * 0.35, -deg_to_rad(4.0), deg_to_rad(4.0))
	# The plane leans towards a dead engine until the pilot holds against it, most when
	# it is slow, and towards the wing with more fuel.
	want_bank_rate += aside * deg_to_rad(0.16) * s.throttle * clampf(75.0 / maxf(s.speed, 1.0), 0.7, 1.5)
	want_bank_rate += lean * deg_to_rad(12.0)
	# A torn wing carries less, so that side drops, and its aileron does less.
	var wings := torn.x + torn.y
	want_bank_rate *= 1.0 - 0.28 * wings
	want_bank_rate += (torn.y - torn.x) * deg_to_rad(2.4)
	var want_pitch_rate := stick.y * deg_to_rad(6.0) * (1.0 - 0.55 * torn.z)
	if absf(stick.y) < 0.05:
		want_pitch_rate = clampf(-s.pitch * 0.4, -deg_to_rad(2.5), deg_to_rad(2.5))
	want_pitch_rate -= deg_to_rad(0.7) * torn.z      # the nose gets heavy
	var slowest := stall(s, heavy, torn)
	# A plane keeps its speed by itself: getting slow, the nose sinks to what the engines
	# can hold. Only the stick pulled all the way back brings it to a stall. Close to
	# the ground, with the throttles back, the pilot may trade the last speed for a soft landing.
	if not solid_ground or s.altitude > 25.0 or s.throttle > 0.5:
		var hold := asin(clampf((pull - held) / (heavy * GRAVITY), -0.4, 0.4))
		var steepest := hold + (s.speed - slowest * (1.14 - lerpf(0.10, 0.20, clampf(s.altitude / 300.0, 0.0, 1.0)) * maxf(stick.y, 0.0))) * deg_to_rad(1.5)
		want_pitch_rate = minf(want_pitch_rate, clampf((steepest - s.pitch) * 0.9, -deg_to_rad(5.0), deg_to_rad(5.0)))
	# Much too slow, and the nose drops whatever the pilot does.
	want_pitch_rate -= deg_to_rad(0.8) * maxf(0.0, slowest - 3.0 - s.speed)
	# Ease off near the limits instead of hitting a wall.
	want_bank_rate = _ease_limit(want_bank_rate, s.bank, MAX_BANK, 1.1)
	want_pitch_rate = _ease_limit(want_pitch_rate, s.pitch, MAX_PITCH, 1.1)
	# The controls take time to bite. This is what makes it feel heavy.
	s.bank_rate = lerpf(s.bank_rate, want_bank_rate, 1.0 - exp(-dt / (0.7 + 0.5 * wings)))
	s.pitch_rate = lerpf(s.pitch_rate, want_pitch_rate, 1.0 - exp(-dt / (0.6 + 0.8 * torn.z)))
	s.turn *= exp(-dt / 0.5)
	s.sink = lerpf(s.sink, maxf(0.0, slowest - s.speed) * 0.8, 1.0 - exp(-dt / 1.3))
	var falling := -climb_rate(s)
	advance(s, dt)

	s.speed = clampf(s.speed + ((pull - held) / heavy - GRAVITY * sin(s.pitch)) * dt, 28.0, 190.0)
	if solid_ground and s.altitude <= lowest(s) + 0.001:
		_touch(s, falling)


## Height of the plane's middle when it stands on the ground at this angle.
static func rest_height(s: FlightState) -> float:
	if s.gear < 0.95 or s.ground == FlightState.SLIDING:
		return belly
	# The nose lifts around the main wheels, not around the middle.
	var out := wheels * cos(s.pitch) - wheels_ahead * sin(s.pitch)
	if stance > 0.0 and s.pitch > stance:
		return tail_wheel.y * cos(s.pitch) + tail_wheel.x * sin(s.pitch)      # tail first
	return out


## The same above the sea, where there are hills.
static func lowest(s: FlightState) -> float:
	return rest_height(s) + Land.hill(s.x, s.z)


static func _touch(s: FlightState, falling: float) -> void:
	s.touch = maxf(falling, 0.01)
	s.sink = 0.0
	s.bank_rate = 0.0
	if not Land.is_land(s.x, s.z) or Land.hill(s.x, s.z) > 5.0 or falling > HARD or absf(s.bank) > deg_to_rad(15.0) or s.pitch < deg_to_rad(-8.0):
		s.ground = FlightState.WRECKED
	else:
		s.ground = FlightState.ROLLING if s.gear > 0.95 else FlightState.SLIDING
	s.altitude = lowest(s)


## push, held: meters per second, each second, from the engines and the air.
static func _roll(s: FlightState, stick: Vector2, push: float, held: float, heavy: float, aside: float, brake: float, dt: float) -> void:
	var rolling := s.ground == FlightState.ROLLING
	var slowing := ROLLING_DRAG + brake * 2.6 + held
	if rolling and not Land.on_pavement(s.x, s.z):
		slowing += 0.5
	if s.ground == FlightState.SLIDING:
		push = 0.0
		slowing = 3.0
	elif s.ground == FlightState.WRECKED:
		push = 0.0
		slowing = 14.0
	s.speed = maxf(0.0, s.speed + (push - slowing) * dt)
	var steer := stick.x * deg_to_rad(16.0) * minf(s.speed / 4.0, 1.0) / (1.0 + s.speed / 10.0) if rolling else 0.0
	steer += aside * deg_to_rad(0.05) * s.throttle * minf(s.speed / 20.0, 1.0)
	s.turn = lerpf(s.turn, steer, 1.0 - exp(-dt / 0.3))
	s.bank_rate = -s.bank * 3.0
	# The wings start to carry it. Pull back to lift the nose.
	var enough := lift_off(heavy)
	var lift := clampf((s.speed / enough - 0.6) / 0.36, 0.0, 1.0)
	var nose := deg_to_rad(8.0) * maxf(stick.y, 0.0) * lift
	if stance > 0.0:
		# The tail comes up with speed, and settles again after landing.
		nose = clampf(maxf(nose, stance * (1.0 - smoothstep(20.0, 36.0, s.speed))), 0.0, stance)
	if s.speed > enough * 1.25 and s.throttle > 0.5:
		nose = maxf(nose, deg_to_rad(3.5))      # it wants to fly by itself
	s.pitch_rate = lerpf(s.pitch_rate, clampf((nose - s.pitch) * 1.4, -deg_to_rad(4.0), deg_to_rad(4.0)), 1.0 - exp(-dt / 0.25))
	advance(s, dt)
	if rolling and not Land.is_land(s.x, s.z):
		s.ground = FlightState.WRECKED
	elif rolling and s.speed > enough and s.pitch > deg_to_rad(2.5):
		s.ground = FlightState.FLYING
		s.sink = s.speed * sin(s.pitch)       # it leaves the runway gently


static func _ease_limit(rate: float, at: float, limit: float, quickness: float) -> float:
	return clampf(rate, (-limit - at) * quickness, (limit - at) * quickness)


static func turn_rate(s: FlightState) -> float:
	return GRAVITY * tan(s.bank) / maxf(s.speed, 30.0) + s.turn


static func climb_rate(s: FlightState) -> float:
	var up := s.speed * sin(s.pitch) - s.sink
	if solid_ground and up < 0.0:
		# Close to the ground, the air under the wings softens the last bit.
		up *= lerpf(0.5, 1.0, clampf((s.altitude - wheels) / 14.0, 0.0, 1.0))
	return up


## Moves the plane along without any control input. Also used to guess ahead
## when network updates are late.
static func advance(s: FlightState, dt: float) -> void:
	s.bank += s.bank_rate * dt
	s.pitch += s.pitch_rate * dt
	s.heading = fposmod(s.heading + turn_rate(s) * dt, TAU)
	var along := s.speed * cos(s.pitch) * dt * distance_scale
	s.x += sin(s.heading) * along
	s.z -= cos(s.heading) * along
	if s.ground != FlightState.FLYING:
		s.altitude = lowest(s)
	else:
		s.altitude = clampf(s.altitude + climb_rate(s) * dt, lowest(s) if solid_ground else MIN_ALTITUDE, MAX_ALTITUDE)


## How fast it moves over the ground: x east, y up, z south.
static func velocity(s: FlightState) -> Vector3:
	var along := s.speed * cos(s.pitch)
	return Vector3(sin(s.heading) * along, 0.0 if s.ground != FlightState.FLYING else climb_rate(s), -cos(s.heading) * along)
