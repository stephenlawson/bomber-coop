extends "res://tests/keys.gd"
## A mission with two targets: going from one to the next, landing for more bombs and
## fuel, and ending it early. With the real rules, but the plane is put where it matters.
##   godot --headless --fixed-fps 60 --path . -- --solo --mission --plan=volcano --service=6 --keys=targets --fighters=0


func _put(x: float, z: float, up: float, heading: float, speed: float) -> void:
	var s := FlightState.new()
	s.x = x
	s.z = z
	s.altitude = up
	s.heading = deg_to_rad(heading)
	s.speed = speed
	s.throttle = 0.7
	if up <= 0.0:
		s.throttle = 0.0
		s.gear = 1.0
		s.lever = 1.0
		s.ground = FlightState.ROLLING
		s.pitch = FlightModel.stance
		s.altitude = FlightModel.rest_height(s)
	game.flight.begin(s)


func _flatten(which: int) -> void:
	var m: Mission = game.mission
	for i: int in Land.sites[which].works.size():
		m.harm[Land.sites[which].first + i] = 1.0


func _run() -> void:
	await _wait(0.6)
	var m: Mission = game.mission
	var first := Land.sites[0]
	var second := Land.sites[1]
	_check(m.on and Land.sites.size() == 2 and m.at == 0 and m.to_do() == 2 and m.sortie == 1, "two targets, and the %s comes first" % first.name)
	_check(not m.may_stop(), "nothing to call off before the first flight")
	_check(Land.target == first.place and Mission.aim() == Vector2(first.place) + Vector2(first.aim), "the course and the sight are set for it")

	# Out and over the first target, with bombs left when it is done.
	_put(0.0, -4000.0, 1200.0, 300.0, 90.0)
	await _wait(0.3)
	_check(m.step == Mission.OUTBOUND, "airborne")
	_put(first.place.x + 7000.0, first.place.y, 1200.0, 270.0, 90.0)
	await _wait(0.3)
	_check(m.step == Mission.BOMB_RUN, "the bomb run begins")
	m.bombs = Mission.stick
	_flatten(0)
	await _wait(0.3)
	_check(m.at == 1 and m.to_do() == 1 and m.step in [Mission.OUTBOUND, Mission.BOMB_RUN] and Land.target == second.place, "it is out of action, and with bombs left the %s is next" % second.name)
	var told := m.pack().duplicate(true)
	m.harm.fill(0.0)
	m._aim_for(0)
	m.apply(told)
	_check(m.at == 1 and m.finished(0) and not m.finished(1) and Land.target == second.place and Land.sites[0].done, "friends hear of it")

	# The rest of the bombs miss, so home for more.
	m.bombs = 0
	await _wait(0.3)
	_check(m.step == Mission.HOMEWARD, "no bombs left, so turn for home")
	m.harm[second.first + 3] = 1.0
	game.combat.engines[2] = 0.0
	game.combat.damage.torn[0] = 0.8
	game.combat.damage.leaks[1] = 0.5
	game.combat.damage.fuel[0] = 0.2
	game.combat.damage.fuel[1] = 0.1
	game.wounds.of(1).health = 30.0
	_put(0.0, -6000.0, 300.0, 180.0, 70.0)
	await _wait(0.3)
	_check(m.step == Mission.LANDING, "home field ahead")
	_put(0.0, 100.0, 0.0, 180.0, 0.5)
	await _wait(0.3)
	_check(m.step == Mission.RESTOCK and m.result.is_empty(), "standing at home with a target left, the ground crew comes out")
	_check(Mission.spot != Vector2(second.aim) and Mission.aim().distance_to(second.place) < 700.0, "the sight is set for what still stands: %s" % m.left_standing())
	_check(m.may_stop() and m.objective("pilot").contains("End"), "'%s'" % m.objective("pilot"))
	await _wait(3.0)
	var halfway := m.served()
	_check(halfway > 0.4 and halfway < 0.7 and m.bombs == 0 and game.combat.engines[2] > 0.5, "halfway: %d%%, engine 3 at %d%%" % [roundi(halfway * 100.0), roundi(game.combat.engines[2] * 100.0)])
	m.ask_load.rpc_id(1, 3)
	await _wait(0.2)
	_check(Mission.kind == 3 and m.step == Mission.RESTOCK, "other bombs can be asked for")
	m.ask_load.rpc_id(1, Bombs.USUAL)
	await _wait(3.6)
	var s: FlightState = game.flight.shown
	_check(m.step == Mission.TAKE_OFF and m.sortie == 2 and m.bombs == Mission.load_size, "loaded, %d bombs, and ready for flight %d" % [m.bombs, m.sortie])
	_check(s.ground == FlightState.ROLLING and Vector2(s.x, s.z).distance_to(Mission.START) < 5.0 and absf(s.heading) < 0.02, "at the start of the runway")
	var d = game.combat.damage
	_check(game.combat.engines[2] == 1.0 and d.torn[0] == 0.0 and d.leaks[1] == 0.0 and d.fuel[0] > 0.99 and d.fuel[1] > 0.99, "engines, skin and tanks are mended, the tanks full")
	_check(game.wounds.of(1).health >= 99.0, "the wounded are treated")
	_check(m.finished(0) and m.at == 1 and m.harm[second.first + 3] >= 0.99, "what was bombed stays bombed")

	# Called off at home.
	_put(0.0, -4000.0, 1200.0, 0.0, 90.0)
	await _wait(0.3)
	m.bombs = 0
	await _wait(0.3)
	_put(0.0, 100.0, 0.0, 180.0, 0.5)
	await _wait(0.4)
	_check(m.step == Mission.RESTOCK, "home again")
	await _tap(KEY_END)
	await _wait(0.3)
	_check(m.step == Mission.OVER and not m.result.get("won", true) and str(m.result.verdict).begins_with("1 of the 2 targets"), "End finishes it: %s" % m.result.get("verdict", ""))
	for line: Array in m.result.lines:
		print("      ", line[0], ": ", line[1])

	# The mountain is solid.
	m.again.rpc(game.flight.epoch + 1)
	await _wait(0.4)
	_check(m.step == Mission.TAKE_OFF and m.sortie == 1 and m.to_do() == 2 and m.at == 0, "a new mission starts from nothing")
	_put(-21500.0, -14500.0, 500.0, 300.0, 100.0)
	for i in 70:
		await _wait(0.5)
		var now: FlightState = game.flight.shown
		if now.ground != FlightState.FLYING:
			break
		if i % 6 == 0:
			print("      at %.0f, %.0f, %.0f m up over %.0f m, %.0f m/s" % [now.x, now.z, now.altitude, Land.hill(now.x, now.z), now.speed])
	_check(game.flight.shown.ground == FlightState.WRECKED, "flying into the mountain ends badly, %.0f m up" % game.flight.shown.altitude)

	# All done.
	m.again.rpc(game.flight.epoch + 1)
	await _wait(0.4)
	_put(0.0, -4000.0, 1200.0, 0.0, 90.0)
	await _wait(0.3)
	_flatten(0)
	_flatten(1)
	await _wait(0.3)
	_check(m.to_do() == 0 and m.step in [Mission.OUTBOUND, Mission.HOMEWARD, Mission.BOMB_RUN, Mission.LANDING], "both done in one flight")
	m.bombs = 0
	await _wait(0.3)
	_put(0.0, 100.0, 0.0, 180.0, 0.5)
	await _wait(0.5)
	_check(m.step == Mission.OVER and m.result.get("won", false), "home with both done: %s" % m.result.get("verdict", ""))

	# The long mission may be flown in any order.
	Mission.plan = Plans.named("long")
	m.again.rpc(game.flight.epoch + 1)
	await _wait(0.4)
	_check(Land.sites.size() == 4 and m.harm.size() == Land.standing.size() and m.site().id == "depot", "the long mission has four targets")
	_put(0.0, -4000.0, 1200.0, 300.0, 90.0)
	await _wait(0.3)
	var harbor: Vector2 = Land.sites[2].place
	_put(harbor.x + 5000.0, harbor.y - 1500.0, 1200.0, 260.0, 90.0)
	await _wait(0.4)
	_check(m.site().id == "harbor" and m.step == Mission.BOMB_RUN, "whoever flies to the harbor first bombs that first")
	_flatten(2)
	await _wait(0.4)
	_check(m.site().id == "yard" and m.to_do() == 3, "then comes the %s" % m.site().name)
	_flatten(3)
	await _wait(0.4)
	_check(m.site().id == "depot", "and then back to the %s" % m.site().name)
	print("KEYS ", "FAIL" if _bad else "PASS")
	get_tree().quit(1 if _bad else 0)
