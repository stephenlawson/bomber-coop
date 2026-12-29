class_name FlightModel
extends RefCounted
## A heavy, slow four-engine bomber. Simple on purpose: only the pilot feels it.

const GRAVITY := 9.81
const MIN_ALTITUDE := 120.0      # free flight stops here instead of crashing
const MAX_ALTITUDE := 9000.0
const MAX_PITCH := deg_to_rad(20.0)
const MAX_BANK := deg_to_rad(42.0)
const STALL := 44.0              # slower than this and it starts to fall
const LIFT_OFF := 47.0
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
## Whether the ground is solid. Off in free flight.
static var solid_ground := false


static func measure(hull: Hull) -> void:
	wheels = hull.wheels
	wheels_ahead = hull.wheels_ahead
	belly = hull.belly
	tail_wheel = hull.tail_wheel
	stance = atan((wheels - tail_wheel.y) / (wheels_ahead + tail_wheel.x)) if tail_wheel != Vector2.ZERO else 0.0


## stick.x: roll right is positive. stick.y: nose up is positive.
## engines: health of each, from 0 to 1. pulls: how far each sits from the middle.
## brake: the wheel brakes, 0 to 1. drag: speed lost to open doors.
## torn: how badly the left wing, the right wing and the tail are shot up, 0 to 1.
static func step(s: FlightState, stick: Vector2, throttle_change: float, dt: float,
		engines := PackedFloat32Array(), pulls := PackedFloat32Array(), brake := 0.0, drag := 0.0, torn := Vector3.ZERO) -> void:
	var power := 1.0
	var uneven := 0.0
	for i in engines.size():
		# An engine gives full power until it is badly hurt.
		var lost := 1.0 - clampf(engines[i] / 0.35, 0.0, 1.0)
		power -= lost / engines.size()
		uneven += lost * pulls[i]
	s.throttle = clampf(s.throttle + throttle_change * 0.25 * dt, 0.0, 1.0)
	if s.ground != FlightState.FLYING:
		_roll(s, stick, power, uneven, brake, dt)
		return
	s.gear = move_toward(s.gear, s.lever, dt / GEAR_TIME)

	var want_bank_rate := stick.x * deg_to_rad(15.0)
	if absf(stick.x) < 0.05:
		# Hands off, the wings slowly come level.
		want_bank_rate = clampf(-s.bank * 0.35, -deg_to_rad(4.0), deg_to_rad(4.0))
	# The plane leans towards a dead engine until the pilot holds against it.
	want_bank_rate += uneven * deg_to_rad(0.16) * s.throttle
	# A torn wing carries less, so that side drops, and its aileron does less.
	var wings := torn.x + torn.y
	want_bank_rate *= 1.0 - 0.28 * wings
	want_bank_rate += (torn.y - torn.x) * deg_to_rad(2.4)
	var want_pitch_rate := stick.y * deg_to_rad(6.0) * (1.0 - 0.55 * torn.z)
	if absf(stick.y) < 0.05:
		want_pitch_rate = clampf(-s.pitch * 0.4, -deg_to_rad(2.5), deg_to_rad(2.5))
	want_pitch_rate -= deg_to_rad(0.7) * torn.z      # the nose gets heavy
	var stall := STALL + 4.0 * wings
	if solid_ground:
		# Much too slow, and the nose drops whatever the pilot does.
		want_pitch_rate -= deg_to_rad(0.8) * maxf(0.0, stall - 3.0 - s.speed)
	# Ease off near the limits instead of hitting a wall.
	want_bank_rate = _ease_limit(want_bank_rate, s.bank, MAX_BANK, 1.1)
	want_pitch_rate = _ease_limit(want_pitch_rate, s.pitch, MAX_PITCH, 1.1)
	# The controls take time to bite. This is what makes it feel heavy.
	s.bank_rate = lerpf(s.bank_rate, want_bank_rate, 1.0 - exp(-dt / (0.7 + 0.5 * wings)))
	s.pitch_rate = lerpf(s.pitch_rate, want_pitch_rate, 1.0 - exp(-dt / (0.6 + 0.8 * torn.z)))
	s.turn *= exp(-dt / 0.5)
	s.sink = lerpf(s.sink, maxf(0.0, stall - s.speed) * 0.8 if solid_ground else 0.0, 1.0 - exp(-dt / 1.3))
	var falling := -climb_rate(s)
	advance(s, dt)

	var level_speed := 40.0 + 55.0 * s.throttle * power - 8.0 * s.gear - drag - 7.0 * wings - 3.0 * torn.z
	s.speed += ((level_speed - s.speed) / 14.0 - GRAVITY * sin(s.pitch) * 0.45) * dt
	s.speed = clampf(s.speed, 28.0 if solid_ground else 42.0, 135.0)
	if solid_ground and s.altitude <= rest_height(s) + 0.001:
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


static func _touch(s: FlightState, falling: float) -> void:
	s.touch = maxf(falling, 0.01)
	s.sink = 0.0
	s.bank_rate = 0.0
	if not Land.is_land(s.x, s.z) or falling > HARD or absf(s.bank) > deg_to_rad(15.0) or s.pitch < deg_to_rad(-8.0):
		s.ground = FlightState.WRECKED
	else:
		s.ground = FlightState.ROLLING if s.gear > 0.95 else FlightState.SLIDING
	s.altitude = rest_height(s)


static func _roll(s: FlightState, stick: Vector2, power: float, uneven: float, brake: float, dt: float) -> void:
	var rolling := s.ground == FlightState.ROLLING
	var push := s.throttle * power * 2.5 * (1.0 - s.speed / 125.0) if rolling else 0.0
	var drag := 0.12 + brake * 2.6 + s.speed * s.speed * 0.00012
	if rolling and not Land.on_pavement(s.x, s.z):
		drag += 0.5
	if s.ground == FlightState.SLIDING:
		drag = 3.0
	elif s.ground == FlightState.WRECKED:
		drag = 14.0
	s.speed = maxf(0.0, s.speed + (push - drag) * dt)
	var steer := stick.x * deg_to_rad(16.0) * minf(s.speed / 4.0, 1.0) / (1.0 + s.speed / 10.0) if rolling else 0.0
	steer += uneven * deg_to_rad(0.05) * s.throttle * minf(s.speed / 20.0, 1.0)
	s.turn = lerpf(s.turn, steer, 1.0 - exp(-dt / 0.3))
	s.bank_rate = -s.bank * 3.0
	# The wings start to carry it. Pull back to lift the nose.
	var lift := clampf((s.speed - 28.0) / 18.0, 0.0, 1.0)
	var nose := deg_to_rad(8.0) * maxf(stick.y, 0.0) * lift
	if stance > 0.0:
		# The tail comes up with speed, and settles again after landing.
		nose = clampf(maxf(nose, stance * (1.0 - smoothstep(20.0, 36.0, s.speed))), 0.0, stance)
	if s.speed > 60.0 and s.throttle > 0.5:
		nose = maxf(nose, deg_to_rad(3.5))      # it wants to fly by itself
	s.pitch_rate = lerpf(s.pitch_rate, clampf((nose - s.pitch) * 1.4, -deg_to_rad(4.0), deg_to_rad(4.0)), 1.0 - exp(-dt / 0.25))
	advance(s, dt)
	if rolling and not Land.is_land(s.x, s.z):
		s.ground = FlightState.WRECKED
	elif rolling and s.speed > LIFT_OFF and s.pitch > deg_to_rad(2.5):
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
		s.altitude = rest_height(s)
	else:
		s.altitude = clampf(s.altitude + climb_rate(s) * dt, rest_height(s) if solid_ground else MIN_ALTITUDE, MAX_ALTITUDE)


## How fast it moves over the ground: x east, y up, z south.
static func velocity(s: FlightState) -> Vector3:
	var along := s.speed * cos(s.pitch)
	return Vector3(sin(s.heading) * along, 0.0 if s.ground != FlightState.FLYING else climb_rate(s), -cos(s.heading) * along)
