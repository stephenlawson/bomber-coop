class_name FirePlan
extends RefCounted
## Where a fire can break out in each plane, and where the extinguishers hang.
## Every spot stands beside the aisle, so that somebody can always get at it, and
## clear of the seats. Nothing burns in the bomb bays, the tunnel or the B-17's
## cramped nose: a fire there starts at the nearest of these spots instead.

const STANDS_OFF := 0.092      # how far the middle of an extinguisher is from the wall behind it

var areas: Array[Dictionary] = []      # name, from and to (along the plane), roof
var spots: Array[Dictionary] = []      # at (the bottom of the flames), area, tall (how high they can get)
var tools: Array[Dictionary] = []      # at, out (away from the wall), area, crawl


static func of(hull: Hull) -> FirePlan:
	var plan := FirePlan.new()
	if hull is HullB17:
		plan._b17(hull)
	else:
		plan._b29(hull)
	for tool in plan.tools:
		tool.crawl = hull.is_crawl(Vector3(0.0, tool.at.y, tool.at.z))
	return plan


func _b29(hull: Hull) -> void:
	areas = [
		{"name": "the front cabin", "from": -13.4, "to": HullB29.FRONT_WALL - 0.1, "roof": 0.98},
		{"name": "the gunners' cabin", "from": HullB29.AFT_WALL + 0.1, "to": HullB29.BACK_WALL - 0.1, "roof": 0.98},
		{"name": "the tail", "from": HullB29.BACK_WALL + 0.1, "to": 13.6, "roof": 0.62},
	]
	const FRONT := HullB29.FLOOR
	const BACK := HullB29.AFT
	_spot(0, Vector3(-0.80, FRONT, -10.05), 1.25)          # behind the navigator's seat
	_spot(0, Vector3(0.80, -0.12, -9.32), 0.85)            # the radio
	_spot(0, Vector3(0.66, FRONT, -10.62), 1.25)           # behind the engineer's panel
	_spot(1, Vector3(0.80, BACK, 0.86), 1.35)
	_spot(1, Vector3(-0.74, BACK, 2.62), 1.35)             # behind the radar set
	_spot(1, Vector3(0.70, -0.52, 3.15), 1.10)             # the bunks
	_spot(1, Vector3(-0.70, BACK, 4.22), 1.35)
	_spot(2, Vector3(-0.40, HullB29._crawlway(6.6) - 0.10, 6.6), 0.95)
	_spot(2, Vector3(0.40, HullB29._crawlway(9.9) - 0.10, 9.9), 0.80)
	_tool(0, Vector3(-0.94, -0.08, HullB29.FRONT_WALL - 0.012), Vector3.FORWARD)
	_tool(1, Vector3(-0.94, -0.05, HullB29.AFT_WALL + 0.012), Vector3.BACK)
	_on_skin(hull, 2, -1.0, 0.12, 12.05)


func _b17(hull: Hull) -> void:
	areas = [
		{"name": "the cockpit", "from": HullB17.COCKPIT_FRONT, "to": HullB17.COCKPIT_WALL - 0.1, "roof": 1.40},
		{"name": "the radio room", "from": HullB17.RADIO_WALL + 0.1, "to": HullB17.WAIST_WALL - 0.1, "roof": 1.15},
		{"name": "the waist", "from": HullB17.WAIST_WALL + 0.1, "to": HullB17.FLOOR_BACK - 0.1, "roof": 1.05},
		{"name": "the tail", "from": HullB17.FLOOR_BACK + 0.1, "to": 9.8, "roof": 0.70},
	]
	const LOW := HullB17.FLOOR
	_spot(0, Vector3(0.72, HullB17.DECK, -7.90), 1.20)     # behind the copilot
	_spot(0, Vector3(0.62, LOW, -6.42), 1.35)
	_spot(1, Vector3(-0.72, 0.02, -2.72), 0.95)            # the radio desk
	_spot(1, Vector3(0.64, LOW, -2.70), 1.40)
	_spot(2, Vector3(-0.66, LOW, 0.22), 1.40)             # beside the ball turret
	_spot(2, Vector3(-0.55, LOW + 0.20, 3.40), 1.15)       # a kit bag
	_spot(3, Vector3(0.38, HullB17._crawlway(5.9) - 0.08, 5.9), 0.95)
	_tool(0, Vector3(-0.62, 0.42, HullB17.COCKPIT_WALL - 0.012), Vector3.FORWARD)
	_on_skin(hull, 2, 1.0, 0.27, -0.55)


func _spot(area: int, at: Vector3, tall: float) -> void:
	spots.append({"at": at, "area": area, "tall": tall})


## wall: the point behind the extinguisher.
func _tool(area: int, wall: Vector3, out: Vector3) -> void:
	tools.append({"at": wall + out * STANDS_OFF, "out": out, "area": area})


## On the curved skin, upright.
func _on_skin(hull: Hull, area: int, side: float, y: float, z: float) -> void:
	_tool(area, hull._beside(side, y, z, -0.045), Vector3(-side, 0, 0))


## Which area a place is in, or -1.
func area_at(place: Vector3, crawls: bool) -> int:
	for i in areas.size():
		if place.z > areas[i].from - 0.1 and place.z < areas[i].to + 0.1 and crawls == is_low(i):
			return i
	return -1


## The room around somebody who sprays here: its area, or the space between two of
## them, such as the bomb bay, the tunnel and the B-17's nose. Without this nobody
## would see any spray there.
func room(place: Vector3, crawls: bool) -> Dictionary:
	var i := area_at(place, crawls)
	if i >= 0:
		return areas[i]
	var from := place.z - 4.0
	var to := place.z + 4.0
	for area in areas:
		if area.to < place.z:
			from = maxf(from, area.to - 0.2)
		if area.from > place.z:
			to = minf(to, area.from + 0.2)
	return {"name": "", "from": from, "to": to, "roof": place.y + (0.35 if crawls else 0.75)}


## An area where nobody can stand up.
func is_low(area: int) -> bool:
	return areas[area].name == "the tail"


## The spot closest to where something went through the skin. Skips those in "not_here".
func nearest(place: Vector3, not_here: Array) -> int:
	var best := -1
	var least := INF
	for i in spots.size():
		var away: float = place.distance_to(spots[i].at)
		if away < least and not i in not_here:
			least = away
			best = i
	return best
