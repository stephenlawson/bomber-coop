class_name SceneryGuns
extends Node3D
## The anti-aircraft batteries round a target: four heavy guns in sandbag
## pits each, and a searchlight, dark in the daytime. All follow the plane.

const K := preload("res://scripts/scenery_kit.gd")
const Props := preload("res://scripts/scenery_props.gd")
const SEEN := 4500.0
const LIGHT := Vector2(0.0, 29.0)     # from the middle of its battery

var site: Dictionary
var _turns: Array[Node3D] = []        # battery by battery, gun by gun
var _barrels: Array[Node3D] = []
var _yokes: Array[Node3D] = []        # the searchlights, one per battery
var _drums: Array[Node3D] = []
var _sights: Array[Node3D] = []       # the director and the rangefinder of each battery


func _init(which: Dictionary) -> void:
	site = which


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
	var legs: Array[Array] = [[] as Array[Transform3D], [] as Array[Transform3D]]
	var sights: Array[Mesh] = []
	for part: String in ["gun_director_turn", "gun_director_scope", "rangefinder_turn", "rangefinder_tube"]:
		sights.append(SceneryModels.kit(part).mesh())
	for b: int in site.guns.size():
		var middle: Vector2 = site.guns[b]
		sight.append(K.at(middle.x, 0, middle.y, b * 1.3))
		for i in 2:
			var at := middle + Vector2(-1.7 if i == 0 else 1.7, 0.0).rotated(-b * 1.3)
			legs[i].append(K.at(at.x, 0, at.y, b * 1.3))
			_sights.append(_mount(Vector3(at.x, 1.15, at.y), sights[i * 2], 0.71 if i == 0 else 0.40, sights[i * 2 + 1]))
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
	Scenery.crowd(self, _shelter().mesh(), prop, sight, SEEN)
	Scenery.crowd(self, SceneryModels.kit("gun_director").mesh(), prop, legs[0] as Array[Transform3D], SEEN)
	Scenery.crowd(self, SceneryModels.kit("rangefinder").mesh(), prop, legs[1] as Array[Transform3D], SEEN)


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
	var first: int = site.first_gun
	for i in _turns.size():
		var battery := first + i / Flak.PITS.size()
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
		var at: Vector2 = site.place + site.guns[b] + LIGHT
		var to := Vector3(s.x - at.x, s.altitude, s.z - at.y)
		if turned and not flak.silenced(first + b):
			_yokes[b].rotation.y = atan2(-to.x, -to.z)
			_drums[b].rotation.x = clampf(atan2(to.y, Vector2(to.x, to.z).length()), 0.1, 1.45)
			for sight: Node3D in [_sights[b * 2], _sights[b * 2 + 1]]:
				sight.get_parent().rotation.y = _yokes[b].rotation.y
				sight.rotation.x = _drums[b].rotation.x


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


## What the men in the middle of the battery hide behind.
func _shelter() -> SceneryKit:
	var k := K.new()
	k.add(Props.sandbags(3.6, 5), Transform3D(Basis.IDENTITY, Vector3(0, 0, 2.9)))
	k.add(Props.sandbags(3.6, 5), Transform3D(Basis.IDENTITY, Vector3(0, 0, -2.9)))
	return k
