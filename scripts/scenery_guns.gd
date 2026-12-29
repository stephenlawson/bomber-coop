class_name SceneryGuns
extends Node3D
## The anti-aircraft batteries round the works: four heavy guns in sandbag
## pits each, and a searchlight, dark in the daytime. All follow the plane.

const K := preload("res://scripts/scenery_kit.gd")
const Props := preload("res://scripts/scenery_props.gd")
const SEEN := 4500.0
const LIGHT := Vector2(0.0, 29.0)     # from the middle of its battery

var _turns: Array[Node3D] = []        # battery by battery, gun by gun
var _barrels: Array[Node3D] = []
var _yokes: Array[Node3D] = []        # the searchlights, one per battery
var _drums: Array[Node3D] = []


func _ready() -> void:
	var prop := Scenery.prop()
	var pits: Array[Transform3D] = []
	var boxes: Array[Transform3D] = []
	var beds: Array[Transform3D] = []
	var sight: Array[Transform3D] = []
	var lamps: Array[Transform3D] = []
	var bed := SceneryModels.kit("aa_gun").mesh()
	var carriage := SceneryModels.kit("aa_gun_turn").mesh()
	var barrel := SceneryModels.kit("aa_gun_barrel").mesh()
	var yoke := SceneryModels.kit("searchlight_yoke").mesh()
	var drum := SceneryModels.kit("searchlight_drum").mesh()
	for b in Land.BATTERIES.size():
		var middle: Vector2 = Land.BATTERIES[b]
		sight.append(K.at(middle.x, 0, middle.y, b * 1.3))
		for g in Flak.PITS.size():
			var at: Vector2 = middle + Flak.PITS[g]
			pits.append(K.at(at.x, 0, at.y, (at - middle).angle() * -1.0 - PI * 0.5))
			beds.append(K.at(at.x, 0.04, at.y, g * 0.7 + b))
			boxes.append(K.at(at.x + 3.0, 0, at.y - 2.6, g * 1.1, 0.55))
			_barrels.append(_mount(Vector3(at.x, 0.86, at.y), carriage, 0.78, barrel))
			_turns.append(_barrels[-1].get_parent())
		var lamp := middle + LIGHT
		lamps.append(K.at(lamp.x, 0, lamp.y, b * 0.9 + 0.4))
		_drums.append(_mount(Vector3(lamp.x, 0.84, lamp.y), yoke, 1.12, drum))
		_yokes.append(_drums[-1].get_parent())
	Scenery.crowd(self, _pit().mesh(), prop, pits, SEEN * 2.0)
	Scenery.crowd(self, bed, prop, beds, SEEN)
	Scenery.crowd(self, SceneryModels.kit("searchlight").mesh(), prop, lamps, SEEN)
	Scenery.crowd(self, Props.crates(5).mesh(), prop, boxes, SEEN)
	Scenery.crowd(self, _director().mesh(), prop, sight, SEEN)


## A part that turns, with one on it that tilts. Returns the second.
func _mount(at: Vector3, low: Mesh, hinge: float, high: Mesh) -> Node3D:
	var turn := Node3D.new()
	turn.position = at
	add_child(turn)
	Scenery.put(turn, low, Scenery.prop(), Transform3D.IDENTITY, SEEN)
	var tilt := Node3D.new()
	tilt.position = Vector3(0.0, hinge, 0.0)
	turn.add_child(tilt)
	Scenery.put(tilt, high, Scenery.prop(), Transform3D.IDENTITY, SEEN)
	return tilt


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
	for b in _yokes.size():
		var at: Vector2 = Land.TARGET + Land.BATTERIES[b] + LIGHT
		var to := Vector3(s.x - at.x, s.altitude, s.z - at.y)
		if turned and not flak.silenced(b):
			_yokes[b].rotation.y = atan2(-to.x, -to.z)
			_drums[b].rotation.x = clampf(atan2(to.y, Vector2(to.x, to.z).length()), 0.1, 1.45)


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
