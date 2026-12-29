class_name FlightModel
extends RefCounted
## A heavy, slow four-engine bomber. Simple on purpose: only the pilot feels it.

const GRAVITY := 9.81
const MIN_ALTITUDE := 120.0
const MAX_ALTITUDE := 9000.0
const MAX_PITCH := deg_to_rad(20.0)
const MAX_BANK := deg_to_rad(42.0)
## Tests can fly the route faster without changing how the plane handles.
static var distance_scale := 1.0


## stick.x: roll right is positive. stick.y: nose up is positive.
## engines: health of each, from 0 to 1. pulls: how far each sits from the middle.
static func step(s: FlightState, stick: Vector2, throttle_change: float, dt: float,
		engines := PackedFloat32Array(), pulls := PackedFloat32Array()) -> void:
	var power := 1.0
	var uneven := 0.0
	for i in engines.size():
		# An engine gives full power until it is badly hurt.
		var lost := 1.0 - clampf(engines[i] / 0.35, 0.0, 1.0)
		power -= lost / engines.size()
		uneven += lost * pulls[i]
	s.throttle = clampf(s.throttle + throttle_change * 0.25 * dt, 0.0, 1.0)

	var want_bank_rate := stick.x * deg_to_rad(15.0)
	if absf(stick.x) < 0.05:
		# Hands off, the wings slowly come level.
		want_bank_rate = clampf(-s.bank * 0.35, -deg_to_rad(4.0), deg_to_rad(4.0))
	# The plane leans towards a dead engine until the pilot holds against it.
	want_bank_rate += uneven * deg_to_rad(0.16) * s.throttle
	var want_pitch_rate := stick.y * deg_to_rad(6.0)
	if absf(stick.y) < 0.05:
		want_pitch_rate = clampf(-s.pitch * 0.4, -deg_to_rad(2.5), deg_to_rad(2.5))
	# Ease off near the limits instead of hitting a wall.
	want_bank_rate = _ease_limit(want_bank_rate, s.bank, MAX_BANK, 1.1)
	want_pitch_rate = _ease_limit(want_pitch_rate, s.pitch, MAX_PITCH, 1.1)
	# The controls take time to bite. This is what makes it feel heavy.
	s.bank_rate = lerpf(s.bank_rate, want_bank_rate, 1.0 - exp(-dt / 0.7))
	s.pitch_rate = lerpf(s.pitch_rate, want_pitch_rate, 1.0 - exp(-dt / 0.6))
	advance(s, dt)

	var level_speed := 48.0 + 44.0 * s.throttle * power
	s.speed += ((level_speed - s.speed) / 14.0 - GRAVITY * sin(s.pitch) * 0.45) * dt
	s.speed = clampf(s.speed, 42.0, 135.0)


static func _ease_limit(rate: float, at: float, limit: float, quickness: float) -> float:
	return clampf(rate, (-limit - at) * quickness, (limit - at) * quickness)


static func turn_rate(s: FlightState) -> float:
	return GRAVITY * tan(s.bank) / maxf(s.speed, 30.0)


## Moves the plane along without any control input. Also used to guess ahead
## when network updates are late.
static func advance(s: FlightState, dt: float) -> void:
	s.bank += s.bank_rate * dt
	s.pitch += s.pitch_rate * dt
	s.heading = fposmod(s.heading + turn_rate(s) * dt, TAU)
	var along := s.speed * cos(s.pitch) * dt * distance_scale
	s.x += sin(s.heading) * along
	s.z -= cos(s.heading) * along
	s.altitude = clampf(s.altitude + s.speed * sin(s.pitch) * dt, MIN_ALTITUDE, MAX_ALTITUDE)
