extends "res://tests/keys.gd"
## Engine fires, with real keys: X at the flight engineer's seat puts one out.
##   godot --headless --fixed-fps 60 --path . -- --solo --keys=engines --fighters=0 [--plane=b17]


func _run() -> void:
	await _wait(0.5)
	var e: EngineFires = game.engine_fires
	var c: Combat = game.combat
	var me: CrewMember = game.me()
	var seat := ""
	for station: String in game.hull.stations:
		if game.hull.stations[station].get("mends", false):
			seat = station

	# When one catches fire.
	seed(3)
	for i in 400:
		c.engines.fill(1.0)
		c._hurt("engine1", Combat.ENGINE_DAMAGE)
	_check(e.started == 0, "a hit on a healthy engine never sets it on fire")
	var lit := 0
	for i in 400:
		e.clear()
		c.engines.fill(1.0)
		while c.engines[1] > 0.0 and e.burning.is_empty():
			c._hurt("engine1", Combat.ENGINE_DAMAGE)
			c.engines[1] = 0.0 if c.engines[1] <= Combat.LAST_ENGINES and not game.mission.on and c.engines[1] == Combat.LAST_ENGINES else c.engines[1]
		lit += e.started
	_check(lit > 120 and lit < 280, "of 400 engines shot to pieces, %d catch fire" % lit)

	# Left alone.
	e.clear()
	c.reset()
	c.engines[1] = 0.45
	e.ignite(1)
	var before := c.engines.duplicate()
	await _wait(10.0)
	_check(c.engines[1] < 0.40 and c.engines[1] > 0.2 and c.engines[0] == before[0], "a burning engine loses health, %.2f after 10 s" % c.engines[1])
	_check(c.damage.torn[c._sides()[1]] > 0.01 and c.damage.torn[1 - c._sides()[1]] == 0.0, "and so does its own wing, %.3f" % c.damage.torn[c._sides()[1]])
	_check(e.alarm(me).contains("is burning") and e.alarm(me).contains("seat"), "the alarm says '%s'" % e.alarm(me).strip_edges().replace("\n", " / "))
	await _tap(KEY_X)
	_check(e.bottles == EngineFires.BOTTLES and not e.burning.is_empty(), "X does nothing away from that seat")
	game.ask_for_seat.rpc_id(1, "left")
	await _wait(0.3)
	await _tap(KEY_X)
	_check(e.bottles == EngineFires.BOTTLES and e.prompt(me) == "", "nor in another one")

	# The button.
	game.ask_for_seat.rpc_id(1, seat)
	await _wait(0.4)
	_check(me.station == seat and e.prompt(me).contains("X   Put it out"), "in the seat it says '%s'" % e.prompt(me).replace("\n", " / "))
	var sick: float = c.engines[1]
	await _wait(1.0)
	_check(c.engines[1] < sick, "nobody can mend an engine that burns")
	await _tap(KEY_X)
	_check(e.burning.is_empty() and e.bottles == EngineFires.BOTTLES - 1, "X puts it out, %d left" % e.bottles)
	sick = c.engines[1]
	await _wait(2.0)
	_check(c.engines[1] > sick, "then it can be mended again, %.2f to %.2f" % [sick, c.engines[1]])
	await _tap(KEY_X)
	_check(e.bottles == EngineFires.BOTTLES - 1, "with nothing burning X wastes nothing")

	# Two at once, the older one first, and then none are left.
	e.ignite(2)
	await _wait(1.0)
	e.ignite(0)
	await _wait(0.2)
	await _tap(KEY_X)
	_check(e.burning.has(0) and not e.burning.has(2) and e.bottles == 1, "of two fires the older one goes first")
	await _tap(KEY_X)
	_check(e.burning.is_empty() and e.bottles == 0, "the last one puts out the other")
	c.engines[3] = 0.3
	e.ignite(3)
	await _wait(0.2)
	await _tap(KEY_X)
	_check(e.burning.has(3) and e.prompt(me).contains("used up"), "and then they are used up")
	await _wait(EngineFires.LONGEST + 1.0)
	_check(e.burning.is_empty() and c.damage.worst() < 0.7, "without any it burns itself out in the end, wing %.2f" % c.damage.worst())

	# Joining late, passing out, and starting over.
	e.clear()
	e.ignite(1)
	game.wounds.wound(1, 200.0)
	await _wait(0.2)
	await _tap(KEY_X)
	_check(e.burning.has(1), "nobody presses it while passed out")
	game.wounds.clear()
	e.bottles = 2
	var parcel: Array = bytes_to_var(var_to_bytes(e.pack()))
	e.clear()
	e.apply(parcel)
	_check(e.burning.has(1) and e.bottles == 2, "someone who joins late knows")
	game.mission.begin(false)
	_check(e.burning.is_empty() and e.bottles == EngineFires.BOTTLES and e.report() == "None", "a new flight starts without")
	print("KEYS ", "FAIL" if _bad else "PASS")
	get_tree().quit(1 if _bad else 0)
