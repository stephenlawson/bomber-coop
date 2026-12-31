class_name AmmoPlan
extends RefCounted
## Where the B-17's spare ammunition is stowed, and where each pair of guns is fed.
## Orders of a bomb group in 1944 put the spare cases in the radio room and the nose.
## The gunners in the waist had theirs beside them. The two guns in the sides of the
## nose are not worked by anybody, so their belts are there for the taking too.

const LONG := 0.4695           # a box
const WIDE := 0.2464
const TALL := 0.1861

var boxes: Array[Dictionary] = []      # at (its middle), turn, rounds, stand (where to stand for it), belt (not a box yet)
var feeds: Dictionary = {}     # turret -> name, spot (what to look at), stand


static func of(hull: Hull) -> AmmoPlan:
	var plan := AmmoPlan.new()
	if hull is HullB17:
		plan._b17(hull)
	return plan


func _b17(hull: HullB17) -> void:
	const LOW := HullB17.FLOOR
	for side: float in [-1.0, 1.0]:
		var x := (minf(hull._half_width(LOW, 0.60), hull._half_width(LOW, 1.10)) - 0.15) * side
		_box(Vector3(x, LOW, 0.85), 0.0, 0)
		_box(Vector3(x + 0.01 * side, LOW, 0.87), 0.12 * side, 1)
	# The radio room: two between the wall and the spare seat, one under the shelf.
	var wall := hull._half_width(LOW, -2.36) - 0.17
	_box(Vector3(wall, LOW, -2.36), 0.0, 0)
	_box(Vector3(wall - 0.01, LOW, -2.35), -0.09, 1)
	_box(Vector3(wall, LOW, -2.98), 0.05, 0)
	# The nose, under the navigator's table.
	_box(Vector3(-0.43, HullB17.NOSE_FLOOR, -10.07), 0.04, 0)
	for side: float in [-1.0, 1.0]:
		var place := hull.cheek_box(side)
		boxes.append({"at": place, "turn": 0.0, "rounds": Ammo.CHEEK, "stand": Vector3(0.0, HullB17.NOSE_FLOOR + 0.02, place.z), "belt": true})
	feeds = {
		"chin": {"name": "Chin turret", "spot": Vector3(-0.02, HullB17.NOSE_FLOOR + 0.05, HullB17.CHIN_GUNS.z), "stand": Vector3(0.0, HullB17.NOSE_FLOOR + 0.02, -10.45)},
		"top": {"name": "Top turret", "spot": HullB17.TOP_GUNS + Vector3(0.30, -0.40, 0.0), "stand": Vector3(0.0, HullB17.DECK + 0.02, -7.00)},
		"ball": {"name": "Ball turret", "spot": Vector3(-0.56, LOW + 0.80, -0.60), "stand": Vector3(-0.10, LOW + 0.02, -0.62)},
		"left_gun": {"name": "Left waist gun", "spot": Vector3(-0.78, -0.16, 1.60), "stand": Vector3(-0.30, LOW + 0.02, 1.62)},
		"right_gun": {"name": "Right waist gun", "spot": Vector3(0.78, -0.16, 1.60), "stand": Vector3(0.30, LOW + 0.02, 1.62)},
		"tail": {"name": "Tail guns", "spot": Vector3(-0.30, 0.03, 8.62), "stand": Vector3(0.0, HullB17._crawlway(8.4) + 0.02, 8.40)},
	}


func _box(foot: Vector3, turn: float, up: int) -> void:
	boxes.append({"at": foot + Vector3(0, TALL * (up + 0.5) + 0.002, 0), "turn": turn, "rounds": Ammo.BOX, "stand": foot + Vector3(0, 0.02, 0), "belt": false})
