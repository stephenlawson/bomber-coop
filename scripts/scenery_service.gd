class_name SceneryService
extends Node3D
## The ground crew round the bomber between two flights: fuel truck, bomb carts,
## work stands at the engines, and the men. Everything is measured from the plane.

const K := preload("res://scripts/scenery_kit.gd")
const Props := preload("res://scripts/scenery_props.gd")
const ARRIVED := 0.10            # how far the work is when everything is in place

var home: SceneryAirfield
var _coming: Array[Array] = []   # node, where from, where to, turned by, when it starts


func _ready() -> void:
	# What, where it stands, where it comes from, turn, when.
	for row: Array in [
			[Props.fuel_truck(), Vector3(15.5, 0, -16.0), Vector3(70, 0, 60), PI * 0.5 + 0.06, 0.0],
			[Props.bomb_cart(), Vector3(4.6, 0, 15.0), Vector3(30, 0, 95), 0.1, 0.02], [Props.bomb_cart(), Vector3(4.2, 0, 20.5), Vector3(30, 0, 100), 0.05, 0.02],
			[Props.bomb_cart(), Vector3(-4.8, 0, 16.0), Vector3(-26, 0, 100), -0.08, 0.03],
			[Props.army_truck(false), Vector3(-9.5, 0, 24.0), Vector3(-30, 0, 120), 0.2, 0.01],
			[Props.work_stand(), Vector3(4.6, 0, -4.9), Vector3(40, 0, 40), 0.05, 0.04], [Props.work_stand(), Vector3(-4.6, 0, -4.9), Vector3(-40, 0, 40), -0.06, 0.04],
			[Props.power_cart(), Vector3(-3.6, 0, -11.0), Vector3(-30, 0, 40), 0.7, 0.05], [Props.jeep(), Vector3(17.0, 0, 6.0), Vector3(60, 0, 80), 0.5, 0.0]]:
		var node := Scenery.put(self, (row[0] as SceneryKit).mesh(), Scenery.prop(), Transform3D(Basis(Vector3.UP, row[3]), row[2]), 1500.0)
		_coming.append([node, row[2], row[1], row[3], row[4]])
	var men := Node3D.new()
	add_child(men)
	var where: Array = [[], [], [], []]
	where[0] = [K.at(16.2, 0, -12.8, 1.4), K.at(6.4, 0, 14.0, 2.0), K.at(18.5, 0, 4.5, 1.0)]
	where[1] = [K.at(2.2, 0, 13.0, 0.4), K.at(-2.9, 0, 14.6, -0.6), K.at(-2.2, 0, -12.0, 2.6), K.at(17.6, 0, 3.6, -2.0)]
	where[2] = [K.at(8.5, 0, 2.5, 0.7), K.at(-7.5, 0, 19.0, 2.9)]
	where[3] = [K.at(4.6, 3.02, -5.4, 0.1), K.at(-4.6, 3.02, -5.4, -0.1)]
	home.add_people(men, where)
	_coming.append([men, Vector3.ZERO, Vector3.ZERO, 0.0, ARRIVED])


func show_work(done: float) -> void:
	for row in _coming:
		var node: Node3D = row[0]
		node.visible = done > row[4]
		var t := smoothstep(0.0, 1.0, clampf((done - row[4]) / (ARRIVED - row[4]), 0.0, 1.0)) if row[4] < ARRIVED else 1.0
		node.position = (row[1] as Vector3).lerp(row[2], t)
