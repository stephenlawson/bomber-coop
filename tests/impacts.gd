extends Node
## Fires at the ground, the sea and the buildings, and checks what each round hits.
##   godot --headless --fixed-fps 60 --path . -- --solo --mission --keys=impacts --fighters=0 [--plane=b17]

var game: Node
var _bad := 0


func _ready() -> void:
	await get_tree().create_timer(1.0).timeout
	var t := Land.TARGET
	_map()
	_over("grass", -300.0, 200.0, Land.EARTH)
	_over("the runway", 0.0, 300.0, Land.ASPHALT)
	_over("the taxiway", 170.0, 0.0, Land.CORAL)
	_over("the sea", 9000.0, 1500.0, Land.WATER)
	_over("the harbor", t.x + 100.0, t.y + 700.0, Land.WATER)
	_over("a factory roof", t.x + 30.0, t.y - 150.0, Land.BUILDING, 19.0)
	_over("the factory yard", t.x - 45.0, t.y - 150.0, Land.CONCRETE)
	_over("a hangar roof", 536.0, -92.0, Land.BUILDING, 13.6)
	_over("the edge of its roof", 536.0, -92.0 + 28.0, Land.BUILDING, 9.9)
	_through()
	await _gun()
	print("KEYS %s" % ("PASS" if _bad == 0 else "FAIL"))
	get_tree().quit(0 if _bad == 0 else 1)


func _check(ok: bool, what: String) -> void:
	print("%s  %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_bad += 1


## The beach is on the shore, all the way round.
func _map() -> void:
	var right := 0
	for i in 72:
		var a := TAU * i / 72.0
		var way := Vector2.from_angle(a)
		var edge := Land.home_edge(a)
		var on := Vector2(600.0, 0.0) + way * (edge - 12.0)
		var off := Vector2(600.0, 0.0) + way * (edge + 12.0)
		right += int(Land._surface(on.x, on.y) == Land.SAND and Land._surface(off.x, off.y) == Land.WATER)
	_check(right == 72, "sand up to the water's edge, water behind it, at %d of 72 places" % right)


func _over(name_: String, x: float, z: float, what: int, up := 0.0) -> void:
	var met := Land.first_hit(Vector3(x + 2.0, 30.0, z), Vector3(x, -1.0, z))
	_check(not met.is_empty() and met.what == what and absf(met.at.y - up) < 0.8, "a round from above hits %s, %s" % [name_, met])


func _through() -> void:
	var met := Land.first_hit(Vector3(500.0, 3.0, -92.0), Vector3(530.0, -0.5, -92.0))
	_check(met.get("what") == Land.CONCRETE or met.get("what") == Land.EARTH, "through the open hangar door it hits the floor, %s" % met)
	met = Land.first_hit(Vector3(500.0, 3.0, -68.0), Vector3(530.0, 2.0, -68.0))
	_check(met.get("what") == Land.BUILDING and absf(met.at.x - 513.5) < 1.0, "beside the door it hits the wall, %s" % met)
	_check(Land.first_hit(Vector3(536.0, 30.0, -92.0), Vector3(536.0, 5.0, -92.0), false).is_empty(), "without a mission there is no hangar")
	_check(Land.first_hit(Vector3(0.0, 30.0, 0.0), Vector3(50.0, 20.0, 0.0)).is_empty(), "nothing in the air to hit")


## A round fired from the plane in flight ends on the ground below it.
func _gun() -> void:
	var c: Combat = game.combat
	game.flight.set_physics_process(false)
	for s: FlightState in [game.flight._current, game.flight._previous]:
		s.x = 9000.0
		s.z = 1500.0
		s.altitude = 500.0
		s.speed = 100.0
		s.ground = FlightState.FLYING
	await get_tree().create_timer(0.3).timeout
	c._ground.hits.clear()
	for kind: int in [Shots.OURS, Shots.THEIRS, Shots.SIDEARM]:
		for i in 10:
			c._shots.fire(Vector3(i * 0.5, -6.0, 0.0), Vector3(0.3, -1.0, 0.1).normalized() * 880.0, kind, true, 1.25)
	await get_tree().create_timer(1.4).timeout
	_check(c._ground.hits.get(Land.WATER, 0) == 30, "all 30 rounds reach the sea from 500 m, %s" % c._ground.hits)
	_check(c._shots.count() == 0, "and none flies on below it")
	for s: FlightState in [game.flight._current, game.flight._previous]:
		s.x = 0.0
		s.z = 300.0
	await get_tree().create_timer(0.3).timeout
	c._ground.hits.clear()
	for i in 40:
		c._shots.fire(Vector3(0.0, -6.0, 0.0), Vector3(0.0, -1.0, 0.2).normalized() * 880.0, Shots.OURS, true, 1.25)
	await get_tree().create_timer(1.4).timeout
	_check(c._ground.hits.get(Land.ASPHALT, 0) >= 40, "the runway takes them all, %s" % c._ground.hits)
