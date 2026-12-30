extends Node
## Checks the six bomb sizes in both planes: that a full load fits, that bigger ones do more
## harm further away, and that the crew can load others on the ground only.
##   godot --headless --fixed-fps 60 --path . -- --solo --mission --keys=bombs

var game: Node
var _bad := false


func _check(good: bool, what: String) -> void:
	_bad = _bad or not good
	print("PASS  " if good else "FAIL  ", what)


func _ready() -> void:
	await get_tree().create_timer(0.5).timeout
	var m: Mission = game.mission
	for plane: String in ["b17", "b29"]:
		var hull := Hull.make(plane)
		add_child(hull)
		for kind in Bombs.KINDS.size():
			var k: Dictionary = Bombs.KINDS[kind]
			var most := 0
			for bay in hull.bays:
				most = maxi(most, Bombs.places(hull, kind, bay, hull.bay_space.x, hull.bay_space.y, hull.bay_space.z, hull.bay_space.w).size())
			_check(most * 2 == k.load, "%s: %d x %s fit in each bay, there is room for %d" % [plane, k.load, Bombs.title(kind), most * 2])
			if most * 2 != k.load:
				continue
			hull.load_bombs(kind)
			var least := INF
			for i in hull._places.size():
				for j in i:
					var off := (hull._places[i] - hull._places[j]).abs()
					if off.z < float(k.long) - 0.01:
						least = minf(least, Vector2(off.x, off.y).length() - float(k.wide))
			_check(least > 0.0, "%s: and none touches another, %.0f mm apart" % [plane, least * 1000.0])
			var early := hull._places[0].y
			var late := hull._places[hull._places.size() - 1].y
			_check(early <= late, "%s: the lowest falls first" % plane)
		hull.queue_free()
	# Harm: to a big hall, a shed, and next to a wall.
	var before := -1.0
	for kind: int in [0, 1, 2, 3, 5]:
		var hall := Bombs.harm(kind, 130.0 * 160.0, 0.0)
		_check(hall > before, "%s does %.2f to a big hall, %.2f to a shed, %.2f at 15 m, and reaches %d m" % [Bombs.title(kind), hall, Bombs.harm(kind, 80.0 * 40.0, 0.0), Bombs.harm(kind, 80.0 * 40.0, 15.0), Bombs.KINDS[kind].reach])
		before = hall
	_check(Bombs.harm(4, 130.0 * 160.0, 0.0) >= 1.0 and Bombs.harm(4, 3200.0, 15.0) < Bombs.harm(2, 3200.0, 15.0), "the armor piercing one flattens a hall, and does less next to a wall than 500 lb")
	# With a screen there are bullet holes too, which know what hangs in the bays.
	if game.hull.holes:
		load("res://tests/speed.gd").shoot_up(game, 24)
	# On the ground the host may load others, in the air nobody can.
	m.ask_load.rpc_id(1, 0)
	await get_tree().create_timer(0.3).timeout
	_check(Mission.kind == 0 and m.bombs == Mission.load_size and Mission.load_size == 42 * game.hull.bays.size() and Mission.stick * 2 == Mission.load_size, "on the runway others are loaded: %d x %s" % [Mission.load_size, Bombs.title(Mission.kind)])
	var told := m.pack()
	m.use_load(5)
	m.apply(told)
	_check(Mission.kind == 0 and Mission.load_size == 42 * game.hull.bays.size(), "friends hear of it")
	if game.hull.holes:
		while not game.hull.holes._to_learn.is_empty():
			await get_tree().process_frame
		await get_tree().process_frame
		var gone := 0
		var known := 0
		for thing in game.hull.holes._inside:
			if not is_instance_valid(thing.node):
				gone += 1
			elif thing.node in game.hull._bomb_parts():
				known += 1
		_check(gone == 0 and known == Mission.load_size, "the bullet holes know the new bombs, %d, and none of the old, %d" % [known, gone])
	for kind in Bombs.KINDS.size():
		var s := FlightState.new()
		s.x = Land.TARGET.x - 6000.0
		s.z = Land.TARGET.y
		s.heading = PI * 0.5
		s.altitude = Mission.BRIEFED
		s.speed = 75.0
		m.begin(true)
		m.use_load(kind)
		game.flak.on = false
		m.step = Mission.BOMB_RUN
		m.doors_open = true
		m.doors = 1.0
		var many := Mission.load_size
		for drop in 2:
			# So that the middle of each drop lands on the works.
			s.x += Land.TARGET.x + (-80.0 if drop == 0 else 120.0) - Mission.impact(s)[0]
			s.z += Land.TARGET.y - 80.0 - Mission.impact(s)[1]
			m._busy = 0.0
			game.flight.begin(s)
			if not m.release(s.pack()):
				_check(false, "the drop goes")
		_check(m.bombs == 0 and m.falling.size() == many, "two drops empty the bays, %d bombs" % many)
		await get_tree().create_timer(Mission.fall_time(Mission.BRIEFED, 0.0) + 3.5).timeout
		var sum := 0.0
		for h in m.harm:
			sum += h
		_check(m.falling.is_empty() and sum > 0.7 and (m.destroyed() == 0) == (kind < 2), "%d x %s: %d buildings flattened, %.1f in all, %d craters" % [many, Bombs.title(kind), m.destroyed(), sum, m.craters.size()])
	m.step = Mission.OUTBOUND
	var was := Mission.kind
	m.ask_load.rpc_id(1, 1)
	await get_tree().create_timer(0.2).timeout
	_check(Mission.kind == was, "in the air nothing can be loaded")
	print("KEYS ", "FAIL" if _bad else "PASS")
	get_tree().quit(1 if _bad else 0)
