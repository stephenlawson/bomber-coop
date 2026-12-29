class_name SceneryGuns
extends Node3D
## The anti-aircraft batteries round the works: four heavy guns in sandbag
## pits each. They turn to follow the plane.

const K := preload("res://scripts/scenery_kit.gd")
const Props := preload("res://scripts/scenery_props.gd")
const SEEN := 4500.0

var _turns: Array[Node3D] = []        # battery by battery, gun by gun
var _barrels: Array[Node3D] = []


func _ready() -> void:
	var prop := Scenery.prop()
	var pits: Array[Transform3D] = []
	var boxes: Array[Transform3D] = []
	var beds: Array[Transform3D] = []
	var sight: Array[Transform3D] = []
	var bed := _bed().mesh()
	var carriage := _carriage().mesh()
	var barrel := _barrel().mesh()
	for b in Land.BATTERIES.size():
		var middle: Vector2 = Land.BATTERIES[b]
		sight.append(K.at(middle.x, 0, middle.y, b * 1.3))
		for g in Flak.PITS.size():
			var at: Vector2 = middle + Flak.PITS[g]
			pits.append(K.at(at.x, 0, at.y, (at - middle).angle() * -1.0 - PI * 0.5))
			beds.append(K.at(at.x, 0, at.y, g * 0.7 + b))
			boxes.append(K.at(at.x + 3.0, 0, at.y - 2.6, g * 1.1, 0.55))
			var turn := Node3D.new()
			turn.position = Vector3(at.x, 1.15, at.y)
			add_child(turn)
			Scenery.put(turn, carriage, prop, Transform3D.IDENTITY, SEEN)
			var tilt := Node3D.new()
			tilt.position = Vector3(0.0, 0.75, 0.0)
			turn.add_child(tilt)
			Scenery.put(tilt, barrel, prop, Transform3D.IDENTITY, SEEN)
			_turns.append(turn)
			_barrels.append(tilt)
	Scenery.crowd(self, _pit().mesh(), prop, pits, SEEN * 2.0)
	Scenery.crowd(self, bed, prop, beds, SEEN)
	Scenery.crowd(self, Props.crates(5).mesh(), prop, boxes, SEEN)
	Scenery.crowd(self, _director().mesh(), prop, sight, SEEN)


func follow(s: FlightState, flak: Flak) -> void:
	var turned := flak.in_reach(s)
	for i in _turns.size():
		var battery := i / Flak.PITS.size()
		var at := Flak.pit(battery, i % Flak.PITS.size())
		var to := Vector3(s.x - at.x, s.altitude, s.z - at.y)
		var up := 0.35
		if flak.silenced(battery):
			up = -0.12
		elif turned:
			_turns[i].rotation.y = atan2(-to.x, -to.z)
			up = clampf(atan2(to.y, Vector2(to.x, to.z).length()), 0.1, 1.45)
		_barrels[i].rotation.x = up


## A ring of sandbags with a gap at the back, on trodden earth.
func _pit() -> SceneryKit:
	var k := K.new()
	k.paint = K.look(0.215, 0.175, 0.120, K.EARTH)
	k.lathe(PackedVector2Array([Vector2(8.5, 0.02), Vector2(6.4, 0.32), Vector2(5.1, 0.55), Vector2(4.5, 0.04), Vector2(0.0, 0.04)]), 22)
	var bags := Props.sandbags(2.3, 6)
	for i in 11:
		var a := (i + 1.0) * TAU / 12.0
		k.add(bags, Transform3D(Basis(Vector3.UP, a), Basis(Vector3.UP, a) * Vector3(0, 0.05, 4.5)))
	return k


static var _olive := K.look(0.095, 0.088, 0.050)
static var _dark := K.look(0.070, 0.066, 0.042)
static var _steel := K.look(0.150, 0.148, 0.140, K.METAL)


## Five legs and the post, which stay put.
func _bed() -> SceneryKit:
	var k := K.new()
	for i in 5:
		var out := Basis(Vector3.UP, i * TAU / 5.0) * Vector3.FORWARD
		k.paint = _dark
		k.bar(Vector3(0, 0.34, 0), out * 2.7 + Vector3(0, 0.16, 0), 0.20, 0.16)
		k.paint = _steel
		k.tube(out * 2.65 + Vector3(0, 0.03, 0), out * 2.65 + Vector3(0, 0.42, 0), 0.05)
		k.tube(out * 2.65 + Vector3(0, 0.03, 0), out * 2.65 + Vector3(0, 0.08, 0), 0.24)
	k.paint = _olive
	k.lathe(PackedVector2Array([Vector2(0.55, 0.1), Vector2(0.50, 0.45), Vector2(0.30, 0.65), Vector2(0.27, 1.15), Vector2(0.0, 1.15)]), 14)
	return k


## The part that turns. Its hinge is 0.75 m above it.
func _carriage() -> SceneryKit:
	var k := K.new()
	k.paint = _olive
	k.lathe(PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.48, 0.0), Vector2(0.48, 0.14), Vector2(0.0, 0.14)]), 14)
	for x: float in [-0.30, 0.30]:
		k.paint = _olive
		var plate := PackedVector2Array([Vector2(-0.45, 0.0), Vector2(0.45, 0.0), Vector2(0.20, 0.90), Vector2(-0.20, 0.90)])
		k.slab(plate, -0.035, 0.035, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(x, 0.08, 0.0)))
		k.paint = _steel
		k.tube(Vector3(x * 1.05, 0.75, 0), Vector3(x * 1.45, 0.75, 0), 0.10)
		# Handwheel and seat for the men who lay the gun.
		k.tube(Vector3(x * 1.9, 0.52, -0.25), Vector3(x * 2.0, 0.52, -0.25), 0.17, -1.0, 12)
		k.bar(Vector3(x, 0.52, -0.25), Vector3(x * 1.95, 0.52, -0.25), 0.05)
		k.paint = _dark
		k.bar(Vector3(x, 0.10, 0.20), Vector3(x * 2.9, 0.0, 0.60), 0.08)
		k.box(Vector3(x * 2.9, 0.05, 0.60), Vector3(0.36, 0.05, 0.32))
	return k


## Everything that tilts, with the hinge at its origin and the muzzle ahead.
func _barrel() -> SceneryKit:
	var k := K.new()
	k.paint = _olive
	k.box(Vector3(0, 0, 0.35), Vector3(0.34, 0.36, 0.95))
	k.box(Vector3(0, -0.26, -0.45), Vector3(0.26, 0.16, 2.0))        # cradle
	k.tube(Vector3(0, 0.24, 0.35), Vector3(0, 0.24, -1.15), 0.085)     # recoil cylinder
	k.paint = _steel
	k.box(Vector3(0, 0, 0.86), Vector3(0.28, 0.30, 0.12))
	k.paint = _dark
	k.tube(Vector3(0, 0, 0.0), Vector3(0, 0, -1.6), 0.125, 0.105, 12)
	k.tube(Vector3(0, 0, -1.6), Vector3(0, 0, -4.0), 0.095, 0.065, 12)
	k.paint = _steel
	k.tube(Vector3(0, 0, -3.92), Vector3(0, 0, -4.08), 0.085, -1.0, 12)
	return k


## The rangefinder in the middle of the battery.
func _director() -> SceneryKit:
	var k := K.new()
	for i in 3:
		var out := Basis(Vector3.UP, i * TAU / 3.0) * Vector3.FORWARD
		k.paint = _dark
		k.bar(Vector3(0, 1.1, 0), out * 0.8, 0.06)
	k.paint = _olive
	k.tube(Vector3(0, 1.0, 0), Vector3(0, 1.45, 0), 0.16)
	k.tube(Vector3(-1.5, 1.55, 0), Vector3(1.5, 1.55, 0), 0.13, -1.0, 12)
	k.paint = _steel
	for x: float in [-1.45, 1.45]:
		k.box(Vector3(x, 1.55, -0.10), Vector3(0.12, 0.12, 0.14))
	k.add(Props.sandbags(3.6, 5), Transform3D(Basis.IDENTITY, Vector3(0, 0, 2.4)))
	k.add(Props.sandbags(3.6, 5), Transform3D(Basis.IDENTITY, Vector3(0, 0, -2.4)))
	return k
