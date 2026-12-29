class_name FlightState
extends RefCounted
## Where the bomber is and how it is moving.
##
## Plain floats on purpose. GDScript floats are 64-bit, so they stay accurate
## at any distance. Godot's Vector3 is 32-bit and is not.
##
## x is east, z is south, altitude is up, all in meters. Heading 0 is north and
## increases clockwise. Positive bank is right wing down. Angles in radians.

## In the air, rolling on its wheels, sliding on its belly, or destroyed.
enum {FLYING, ROLLING, SLIDING, WRECKED}
const SIZE := 16          # numbers in an update

var x := 0.0
var z := 0.0
var altitude := 3000.0
var heading := 0.0
var pitch := 0.0
var bank := 0.0
var speed := 75.0
var throttle := 0.62
var pitch_rate := 0.0
var bank_rate := 0.0
var turn := 0.0        # steering with the nose wheel, radians per second
var sink := 0.0        # falling because it is too slow, meters per second
var gear := 0.0        # wheels: 0 is up, 1 is down and locked
var lever := 0.0       # where the pilot wants them
var touch := 0.0       # how hard it last came down, meters per second
var ground := FLYING


func copy() -> FlightState:
	return FlightState.unpack(pack())


func pack() -> PackedFloat64Array:
	return PackedFloat64Array([x, z, altitude, heading, pitch, bank, speed,
		throttle, pitch_rate, bank_rate, turn, sink, gear, lever, touch, ground])


static func unpack(data: PackedFloat64Array) -> FlightState:
	var s := FlightState.new()
	s.x = data[0]
	s.z = data[1]
	s.altitude = data[2]
	s.heading = data[3]
	s.pitch = data[4]
	s.bank = data[5]
	s.speed = data[6]
	s.throttle = data[7]
	s.pitch_rate = data[8]
	s.bank_rate = data[9]
	s.turn = data[10]
	s.sink = data[11]
	s.gear = data[12]
	s.lever = data[13]
	s.touch = data[14]
	s.ground = int(data[15])
	return s


static func blend(a: FlightState, b: FlightState, w: float) -> FlightState:
	var s := FlightState.new()
	s.x = lerpf(a.x, b.x, w)
	s.z = lerpf(a.z, b.z, w)
	s.altitude = lerpf(a.altitude, b.altitude, w)
	s.heading = lerp_angle(a.heading, b.heading, w)
	s.pitch = lerpf(a.pitch, b.pitch, w)
	s.bank = lerpf(a.bank, b.bank, w)
	s.speed = lerpf(a.speed, b.speed, w)
	s.throttle = lerpf(a.throttle, b.throttle, w)
	s.pitch_rate = lerpf(a.pitch_rate, b.pitch_rate, w)
	s.bank_rate = lerpf(a.bank_rate, b.bank_rate, w)
	s.turn = lerpf(a.turn, b.turn, w)
	s.sink = lerpf(a.sink, b.sink, w)
	s.gear = lerpf(a.gear, b.gear, w)
	s.lever = b.lever
	s.touch = b.touch
	s.ground = b.ground
	return s


## Rotation of the plane in the world.
func basis() -> Basis:
	return Basis.from_euler(Vector3(pitch, -heading, -bank), EULER_ORDER_YXZ)
