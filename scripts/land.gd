class_name Land
extends RefCounted
## The map: the home island with its airfield, the sea, and the coast with the
## target. The same outlines are in shaders/ground.gdshader, so what you see is
## what you can land on.
##
## x is east and z is south, in meters from the middle of the home runway.

const RUNWAY_LONG := 2600.0          # runs north to south
const RUNWAY_WIDE := 64.0
const TARGET := Vector2(14000.0, -29900.0)
## Small islands on the way, which the crew can steer by: x, z, size.
const ISLES := [Vector3(5200.0, -13500.0, 900.0), Vector3(10400.0, -18300.0, 520.0), Vector3(-3900.0, -20500.0, 1400.0)]

enum {ASPHALT, CORAL, CONCRETE, ROAD, RAIL, WATER}


static func home_edge(angle: float) -> float:
	return 4600.0 + 500.0 * sin(2.0 * angle + 0.6) + 300.0 * sin(3.0 * angle + 2.0) + 150.0 * sin(7.0 * angle)


static func isle_edge(i: int, angle: float) -> float:
	return ISLES[i].z * (1.0 + 0.22 * sin(2.0 * angle + i * 1.7) + 0.10 * sin(5.0 * angle + i * 3.1))


## North of this line is the mainland.
static func coast(x: float) -> float:
	return -29500.0 + 1500.0 * sin(x / 7000.0 + 1.0) + 500.0 * sin(x / 2100.0)


static func is_land(x: float, z: float) -> bool:
	if BASIN.has_point(Vector2(x, z) - TARGET):
		return on_pavement(x, z)
	if z < coast(x):
		return true
	var home := Vector2(x - 600.0, z)
	if home.length() < home_edge(home.angle()):
		return true
	for i in ISLES.size():
		var from := Vector2(x - ISLES[i].x, z - ISLES[i].y)
		if from.length() < isle_edge(i, from.angle()):
			return true
	return false


static func on_runway(x: float, z: float) -> bool:
	return absf(x) < RUNWAY_WIDE * 0.5 + 2.0 and absf(z) < RUNWAY_LONG * 0.5


## Anywhere hard enough to taxi on.
static func on_pavement(x: float, z: float) -> bool:
	if on_runway(x, z):
		return true
	for s: Array in strips():
		if s[4] <= CONCRETE and absf(x - s[0]) < s[2] and absf(z - s[1]) < s[3]:
			return true
	return false


static var _strips: Array = []


## Everything paved: middle x and z, half the width, half the length, kind.
static func strips() -> Array:
	if not _strips.is_empty():
		return _strips
	var out := [[0.0, 0.0, RUNWAY_WIDE * 0.5, RUNWAY_LONG * 0.5, ASPHALT], [170.0, 0.0, 11.0, 1300.0, CORAL]]
	for z: float in [-1270.0, -420.0, 420.0, 1270.0]:
		out.append([95.0, z, 75.0, 13.0, CORAL])
	for i in 9:
		out.append([222.0, -1000.0 + i * 250.0, 42.0, 24.0, CORAL])      # where the bombers park
	out.append([330.0, 0.0, 5.0, 1150.0, ROAD])
	out.append([420.0, -125.0, 90.0, 70.0, CONCRETE])
	out.append([640.0, 40.0, 310.0, 5.0, ROAD])
	# The factory.
	var t := TARGET
	out.append([t.x, t.y, 330.0, 250.0, CONCRETE])
	out.append([t.x, t.y + 330.0, 420.0, 90.0, CONCRETE])                # the quay
	for x: float in [-330.0, -110.0, 110.0, 330.0]:
		out.append([t.x + x, t.y, 6.0, 640.0, ROAD])
	for z: float in [-250.0, 0.0, 240.0]:
		out.append([t.x, t.y + z, 1100.0, 6.0, ROAD])
	for i in 3:
		out.append([t.x - 420.0 + i * 9.0, t.y - 300.0, 2.4, 1300.0, RAIL])
	for i in 3:
		out.append([t.x - 280.0 + i * 280.0, t.y + 610.0, 16.0, 200.0, CONCRETE])   # piers
	_strips = out
	return out


## The target: middle x and z from TARGET, width, height, length, what it is.
const WORKS := [
	[-255.0, -150.0, 110.0, 15.0, 150.0, "shop"], [-125.0, -150.0, 110.0, 15.0, 150.0, "shop"],
	[30.0, -150.0, 130.0, 19.0, 160.0, "hall"], [200.0, -150.0, 130.0, 19.0, 160.0, "hall"],
	[-255.0, 60.0, 110.0, 15.0, 100.0, "shop"], [-125.0, 60.0, 110.0, 15.0, 100.0, "shop"],
	[20.0, 40.0, 60.0, 24.0, 44.0, "power"], [20.0, 110.0, 80.0, 12.0, 40.0, "shed"],
	[130.0, 70.0, 70.0, 12.0, 120.0, "shed"], [230.0, 70.0, 70.0, 12.0, 120.0, "shed"],
	[-240.0, 180.0, 130.0, 10.0, 34.0, "shed"], [-80.0, 180.0, 130.0, 10.0, 34.0, "shed"],
	[-300.0, 330.0, 120.0, 13.0, 50.0, "shed"], [-140.0, 330.0, 120.0, 13.0, 50.0, "shed"],
	[120.0, 320.0, 34.0, 13.0, 34.0, "tank"], [170.0, 320.0, 34.0, 13.0, 34.0, "tank"],
	[220.0, 320.0, 34.0, 13.0, 34.0, "tank"], [270.0, 320.0, 34.0, 13.0, 34.0, "tank"],
]

## Anti-aircraft guns, four in each place, measured from TARGET.
const BATTERIES := [Vector2(-760.0, -560.0), Vector2(720.0, -640.0), Vector2(-900.0, 370.0), Vector2(860.0, 430.0)]


static func home_distance(s: FlightState) -> float:
	return sqrt(s.x * s.x + s.z * s.z)


static func target_distance(s: FlightState) -> float:
	return sqrt((s.x - TARGET.x) ** 2 + (s.z - TARGET.y) ** 2)


## Compass heading from the plane to a place, in radians.
static func heading_to(s: FlightState, place: Vector2) -> float:
	return fposmod(atan2(place.x - s.x, -(place.y - s.z)), TAU)


## The harbor dug out of the coast in front of the quay, measured from TARGET.
## Without it the piers would stand on dry land. Also in ground.gdshader.
const BASIN := Rect2(-392.0, 420.0, 812.0, 500.0)
