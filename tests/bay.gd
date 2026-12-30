extends "res://tests/keys.gd"
## The round doors to the B-29's bomb bays, with real keys: the window, the catwalk,
## the crawl under the wing, and falling out.
##   godot --headless --fixed-fps 60 --path . -- --solo --mission --homeward --start=0,-20000,3000,0 --keys=bay --fighters=0


func _turn_to(spot: Vector3) -> void:
	var me: CrewMember = game.me()
	var way := spot - me.eye_transform().origin
	me.look_yaw = atan2(-way.x, -way.z)
	me.look_pitch = atan2(way.y, Vector2(way.x, way.z).length())
	await _wait(0.1)


## Looks at a part of a door and presses E.
func _use(which: int, what: String) -> bool:
	for one: Dictionary in game.choices(game.me()):
		if one.get("way", -1) == which and one.do == what:
			await _turn_to(one.spot)
			var found: Dictionary = game.choice(game.me())
			if found.get("do", "") != what:
				print("      looking there means '%s'" % found.get("label", "nothing"))
				return false
			await _tap(KEY_E)
			return true
	return false


func _run() -> void:
	await _wait(0.6)
	var me: CrewMember = game.me()
	var doors: BayDoors = game.bay_doors
	var hull: Hull = game.hull
	_check(game.mission.on and game.flight.shown.ground == FlightState.FLYING, "in the air on a mission, at %.0f m" % game.flight.shown.altitude)
	me.climb_to(hull.doorways[0].near)
	await _wait(0.8)

	# With bombs aboard.
	game.mission.bombs = 8
	_check(not await _use(0, "open"), "with bombs aboard the door can't be opened")
	doors.ask_door.rpc_id(1, 0, true)
	await _wait(0.2)
	_check(not doors.open[0], "the host says so too")
	_check(await _use(0, "look") and doors.peeking == 0, "E looks through the window")
	await _wait(0.6)
	_check(game._camera.position.distance_to(hull.doorways[0].eye) < 0.02, "with the eyes at the glass")
	await _tap(KEY_E)
	await _wait(0.6)
	_check(doors.peeking < 0 and game._camera.position.distance_to(me.eye_transform().origin) < 0.02, "E turns away again")
	await _use(0, "look")
	_hold(KEY_S, true)
	await _wait(0.1)
	_hold(KEY_S, false)
	_check(doors.peeking < 0, "and so does walking off")
	me.climb_to(hull.doorways[0].near)
	await _wait(0.6)

	# Without.
	game.mission.bombs = 0
	_check(await _use(0, "open") and doors.open[0], "with the bombs gone E opens it")
	await _wait(1.0)
	_check(await _use(0, "shut") and not doors.open[0], "and shuts it")
	await _use(0, "open")
	_check(await _use(0, "go") and hull.stoop(me.position) > 1.0, "E climbs through, to %s" % me.position)
	await _wait(0.8)
	_check(absf(me.position.y - HullB29.WALK) < 0.03 and me.eye_transform().origin.y < 0.15, "stooping on the catwalk, eyes at %.2f" % me.eye_transform().origin.y)
	me.look_yaw = PI
	me.look_pitch = 0.0
	var lowest_eyes := [9.0]
	var there := await _until(KEY_W, func() -> bool:
		lowest_eyes[0] = minf(lowest_eyes[0], me.eye_transform().origin.y)
		return me.position.z > -0.6, 20.0)
	_check(there and not me.falling, "along the catwalk and under the wing to the rear bay, at %s" % me.position)
	_check(lowest_eyes[0] < -0.60, "crawling under the wing, eyes at %.2f" % lowest_eyes[0])

	# Off the catwalk, onto the closed doors.
	me.look_yaw = PI
	await _until(KEY_S, func() -> bool: return me.position.z < -1.3, 4.0)
	var down := await _until(KEY_D, func() -> bool: return me.position.y < -1.5, 3.0)
	await _wait(1.0)
	_check(down and me.position.y > -1.65 and not me.falling and not me.dead, "beside it the closed doors hold me, at %s" % me.position)
	var up := await _until(KEY_A, func() -> bool: return me.position.y > HullB29.WALK - 0.02, 3.0)
	_check(up, "and I get back up, at %s" % me.position)

	# Out through the rear door.
	await _wait(0.6)
	me.look_yaw = PI
	await _until(KEY_W, func() -> bool: return me.position.z > hull.doorways[1].inside.z - 0.1, 4.0)
	_check(await _use(1, "open") and doors.open[1], "the rear door opens from inside")
	_check(await _use(1, "go") and hull.stoop(me.position) == 0.0 and me.position.y > HullB29.AFT - 0.05, "into the gunners' cabin, at %s" % me.position)
	await _wait(0.8)
	_check(absf(me.eye_transform().origin.y - HullB29.AFT - CrewMember.EYE) < 0.05, "and upright again")
	_check(await _use(1, "go") and hull.stoop(me.position) > 0.0, "and back into the bay")

	# With the bomb bay doors open.
	await _wait(0.8)
	game.mission.set_doors(true)
	await _wait(4.0)
	_check(game.mission.doors > 0.95 and not me.falling and absf(me.position.y - HullB29.WALK) < 0.03, "the catwalk still holds with the doors open")
	me.look_yaw = PI
	_until(KEY_D, func() -> bool: return me.falling, 3.0)
	await _wait(1.0)
	_check(me.falling and game.wounds.dead(1), "a step aside, and I fall out and die")
	_check(not game.spectator.on(), "seeing the plane fly on")
	var ahead: Vector3 = -me.eye_transform().basis.z
	_check(ahead.dot((-me.position).normalized()) > 0.80, "which is where I look, %.2f" % ahead.dot((-me.position).normalized()))
	await _wait(1.0)
	_check(me.position.y < -8.0 and me.position.z > 8.0, "far below and behind it, at %s" % me.position)
	await _wait(1.5)
	_check(game.spectator.on(), "then I can watch the others")
	_check(game.wounds.report() == "1 killed" and game.wounds.blood.stains.is_empty(), "the report: %s" % game.wounds.report())

	# The next flight.
	game.mission.again(game.flight.epoch + 1)
	await _wait(0.5)
	_check(not me.dead and not me.falling and me.position.distance_to(hull.spawn) < 0.6, "the next flight begins aboard, at %s" % me.position)
	_check(not doors.open[0] and not doors.open[1], "with the round doors shut")

	# Standing on the doors when they open.
	game.mission.bombs = 0
	var high := Mission.start_state()
	high.ground = FlightState.FLYING
	high.altitude = 2500.0
	high.speed = 100.0
	game.flight.begin(high)
	me.place(Vector3(0.32, -1.58, -7.4))
	await _wait(0.5)
	_check(not me.falling and me.position.y > -1.65, "lying in wait on the closed doors")
	game.mission.doors_open = true
	await _wait(3.0)
	_check(me.falling and game.wounds.dead(1), "and when somebody opens them, down I go")
	print("KEYS ", "FAIL" if _bad else "PASS")
	get_tree().quit(1 if _bad else 0)
