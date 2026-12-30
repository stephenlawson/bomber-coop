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
## What this mission is after now: one of its sites, or the city of the high mission.
static var target := TARGET
## The places of this mission that can be bombed, in order, as in sites.gd.
static var sites: Array[Dictionary] = []
## All their buildings and batteries, where they are in the world.
static var standing: Array[Array] = []
static var guns: Array[Vector2] = []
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
	if z < -100000.0 and City.covers(x, z):
		return City.is_land(x, z)
	var hills := Relief.at(x, z)
	if hills != "":
		return Relief.inland(hills, x, z) > 0.0 or on_pavement(x, z)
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
static var _bases: Array = []


## Builds the map for a mission with these targets.
static func lay_out(which: Array) -> void:
	sites.clear()
	standing.clear()
	guns.clear()
	_strips = []
	_bases = []
	for title: String in which:
		var site := Sites.of(title)
		site.id = title
		site.first = standing.size()        # where its buildings start in the list of all
		site.first_gun = guns.size()
		sites.append(site)
		for w: Array in site.works:
			standing.append([site.place.x + w[0], site.place.y + w[1], w[2], w[3], w[4], w[5]])
		for at: Vector2 in site.guns:
			guns.append(site.place + at)


## Everything paved: middle x and z, half the width, half the length, kind. At
## home, and at this mission's targets.
static func strips() -> Array:
	if _strips.is_empty():
		_strips = _home_strips()
		_bases = [[Vector4(330, 0, 420, 1400), 0, 0, _strips.size()]]
		for site in sites:
			var from := _strips.size()
			for s: Array in site.strips:
				_strips.append([site.place.x + s[0], site.place.y + s[1], s[2], s[3], s[4]])
			_bases.append([Vector4(site.place.x + site.middle.x, site.place.y + site.middle.y, site.base.x, site.base.y), site.look, from, _strips.size()])
			if site.has("line"):            # a railway that goes on beyond it
				_bases.append([site.line + Vector4(site.place.x, site.place.y, 0.0, 0.0), 4, from, from + site.line_strips])
	return _strips


## The airfields and targets: middle x and z, half the size, how the ground
## looks, its first strip and the one after its last.
static func bases() -> Array:
	strips()
	return _bases


static func _home_strips() -> Array:
	var out := [[0.0, 0.0, RUNWAY_WIDE * 0.5, RUNWAY_LONG * 0.5, ASPHALT], [170.0, 0.0, 11.0, 1300.0, CORAL]]
	for z: float in [-1270.0, -420.0, 420.0, 1270.0]:
		out.append([95.0, z, 75.0, 13.0, CORAL])
	for i in 9:
		out.append([222.0, -1000.0 + i * 250.0, 42.0, 24.0, CORAL])      # where the bombers park
	out.append([330.0, 0.0, 5.0, 1150.0, ROAD])
	out.append([420.0, -125.0, 90.0, 70.0, CONCRETE])
	out.append([640.0, 40.0, 310.0, 5.0, ROAD])
	return out


## The same for the engine works, measured from TARGET.
static func works_strips() -> Array:
	var out := []
	var t := Vector2.ZERO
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


## Buildings at home that stop a bullet. The hangars: middle x and z, how far turned.
const HANGARS := [[536.0, -162.0, PI * 0.5], [536.0, -92.0, PI * 0.5], [392.0, -222.0, PI]]
const TOWER := [299.0, -122.0, 5.0, 5.0, 10.0]                        # middle x and z, width, length, height
const TALLEST := 36.0

enum {EARTH = 10, SAND, BUILDING}
const BEACH := 32.0


## Where something that flies from a to b first meets the map: at, what (EARTH,
## SAND, WATER, BUILDING or a kind of pavement) and out, away from the surface.
## built: whether the buildings are there, which they are only on a mission.
static func first_hit(a: Vector3, b: Vector3, built := true) -> Dictionary:
	var out := {}
	var least := INF
	if Relief.at(b.x, b.z) != "" and hill(b.x, b.z) > maxf(b.y, 0.5) and hill(a.x, a.z) < a.y:
		var before := a                      # into a hillside
		var after := b
		for i in 8:
			var between := (before + after) * 0.5
			if hill(between.x, between.z) > between.y:
				after = between
			else:
				before = between
		out = {"at": before, "out": Vector3(hill(before.x - 9.0, before.z) - hill(before.x + 9.0, before.z), 18.0, hill(before.x, before.z - 9.0) - hill(before.x, before.z + 9.0)).normalized()}
		least = a.distance_to(before)
	elif b.y <= 0.0 and a.y > b.y:
		var at := a.lerp(b, clampf(a.y / (a.y - b.y), 0.0, 1.0))
		at.y = 0.0
		out = {"at": at, "out": Vector3.UP}
		least = a.distance_to(at)
	var place := nearest(a.x, a.z)
	var by_target: bool = not place.is_empty() and Vector2(a.x, a.z).distance_to(place.place) < 1700.0
	if built and (by_target or Vector2(a.x, a.z).length() < 1600.0):
		for w: Array in (standing.slice(place.first, place.first + place.works.size()) if by_target else [TOWER]):
			var box := AABB(Vector3(w[0] - w[2] * 0.5, 0.0, w[1] - w[4] * 0.5), Vector3(w[2], w[3], w[4])) if by_target \
				else AABB(Vector3(w[0] - w[2] * 0.5, 0.0, w[1] - w[3] * 0.5), Vector3(w[2], w[4], w[3]))
			if box.has_point(a):
				continue
			var met: Variant = box.intersects_segment(a, b)
			if met != null and a.distance_to(met) < least:
				var at: Vector3 = met
				least = a.distance_to(at)
				var off := (at - box.get_center()) / (box.size * 0.5)
				var way := Vector3.UP
				if absf(off.y) < maxf(absf(off.x), absf(off.z)) - 0.0005:
					way = Vector3(signf(off.x), 0, 0) if absf(off.x) > absf(off.z) else Vector3(0, 0, signf(off.z))
				out = {"at": at, "out": way, "what": BUILDING}
		if not by_target:
			for h: Array in HANGARS:
				var turn := Basis(Vector3.UP, h[2])
				var middle := Vector3(h[0], 0.0, h[1])
				var met := _hangar_hit((a - middle) * turn, (b - middle) * turn)
				if not met.is_empty() and a.distance_to(turn * met.at + middle) < least:
					out = {"at": turn * met.at + middle, "out": turn * met.out, "what": BUILDING}
					least = a.distance_to(out.at)
	if not out.is_empty() and not out.has("what"):
		out.what = _surface(out.at.x, out.at.z)
	return out


## A hangar has a round roof, and in front an open door that bullets fly through.
static func _hangar_hit(a: Vector3, b: Vector3) -> Dictionary:
	const HALF := Vector2(29.8, 22.5)
	if AABB(Vector3(-HALF.x, 0.0, -HALF.y), Vector3(HALF.x * 2.0, 13.7, HALF.y * 2.0)).intersects_segment(a, b) == null:
		return {}
	var within := func(p: Vector3) -> bool:
		return absf(p.x) < HALF.x and absf(p.z) < HALF.y and p.y < 13.6 - 4.2 * (p.x / 30.0) ** 2
	if within.call(a):
		return {}
	var steps := ceili(a.distance_to(b) / 0.6)
	for i in range(1, steps + 1):
		var p := a.lerp(b, float(i) / steps)
		if not within.call(p):
			continue
		var before := a.lerp(b, float(i - 1) / steps)
		if before.z <= -HALF.y and absf(p.x) < 18.0 and p.y < 8.4:
			return {}
		if absf(before.z) >= HALF.y:
			return {"at": before, "out": Vector3(0, 0, signf(p.z))}
		if absf(before.x) >= HALF.x:
			return {"at": before, "out": Vector3(signf(p.x), 0, 0)}
		return {"at": before, "out": Vector3(p.x * 0.0093, 1.0, 0.0).normalized()}
	return {}


static func _surface(x: float, z: float) -> int:
	if on_runway(x, z):
		return ASPHALT
	for s: Array in strips():
		if s[4] <= CONCRETE and absf(x - s[0]) < s[2] and absf(z - s[1]) < s[3]:
			return s[4]
	if not is_land(x, z):
		return WATER
	for way: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		if not is_land(x + way.x * BEACH, z + way.y * BEACH):
			return SAND
	return EARTH


static func home_distance(s: FlightState) -> float:
	return sqrt(s.x * s.x + s.z * s.z)


static func target_distance(s: FlightState) -> float:
	return sqrt((s.x - target.x) ** 2 + (s.z - target.y) ** 2)


## The target of this mission nearest to here, or {} without any.
static func nearest(x: float, z: float) -> Dictionary:
	var out := {}
	var least := INF
	for site in sites:
		var far := Vector2(x, z).distance_squared_to(site.place)
		if far < least:
			least = far
			out = site
	return out


## To the nearest place with guns, whatever the target is now.
static func guns_distance(s: FlightState) -> float:
	var site := nearest(s.x, s.z)
	return INF if site.is_empty() else sqrt((s.x - site.place.x) ** 2 + (s.z - site.place.y) ** 2)


## Meters above the sea. Level, except in the lands with hills and around the city.
static func hill(x: float, z: float) -> float:
	if z < -100000.0:
		return City.height(x, z) if City.covers(x, z) else 0.0
	var which := Relief.at(x, z)
	return Relief.height(which, x, z) if which != "" else 0.0


## Compass heading from the plane to a place, in radians.
static func heading_to(s: FlightState, place: Vector2) -> float:
	return fposmod(atan2(place.x - s.x, -(place.y - s.z)), TAU)


## The harbor dug out of the coast in front of the quay, measured from TARGET.
## Without it the piers would stand on dry land. Also in ground.gdshader.
const BASIN := Rect2(-392.0, 420.0, 812.0, 500.0)
