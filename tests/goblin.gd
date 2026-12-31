extends "res://tests/keys.gd"
## Flies the Goblin with real keys: in, out, away, back on the hook, and the ways to lose it.
##   godot --headless --fixed-fps 60 --path . -- --solo --goblin --keys=goblin --fighters=0
##   ... --mission --start=0,-3000,900,0   lands it at home. --pics=folder saves what the pilot sees
## tests/goblin_net.py runs it over a bad connection, with others watching.


## With --pics=folder: what the pilot sees.
func _pic(name_: String) -> void:
	if Args.has("pics"):
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg(Args.text("pics") + "/%s.jpg" % name_)


func _keep(code: Key, down: bool) -> void:
	if Input.is_physical_key_pressed(code) != down:
		_hold(code, down)


## Steers the hook to a place, measured from the bar: right, up, back. Like a player, with
## the keys alone. True once it is there, or on the hook.
func _bring(goal: Vector3, near: float, limit: float) -> bool:
	var g: Goblin = game.goblin
	var left := limit
	while left > 0.0 and g.where == Goblin.FREE:
		var off := g.gap() + goal
		if off.length() < near:
			break
		_keep(KEY_D, off.x > 0.12)
		_keep(KEY_A, off.x < -0.12)
		_keep(KEY_S, off.y > 0.12)
		_keep(KEY_W, off.y < -0.12)
		# Not closer before it is lined up.
		var lined := Vector2(off.x, off.y).length() < maxf(0.35, absf(off.z) * 0.25)
		_keep(KEY_SHIFT, off.z < -0.1 and lined)
		_keep(KEY_CTRL, off.z > 0.1)
		await get_tree().physics_frame
		left -= get_physics_process_delta_time()
	for code: Key in [KEY_A, KEY_D, KEY_W, KEY_S, KEY_SHIFT, KEY_CTRL]:
		_keep(code, false)
	return left > 0.0


## Over a bad connection the host's answer takes a moment.
func _tap(code: Key) -> void:
	await super(code)
	if Net.is_online():
		await _wait(0.5)


## Another player, who only looks: what the Goblin does, and how smoothly.
func _watch() -> void:
	var g: Goblin = game.goblin
	var seen: Array[int] = []
	var last := Vector3.INF
	var slips: Array[float] = []
	var fired := false
	var bent := 0.0
	var left := Args.number("goblin-watch")
	while left > 0.0 and g.where != Goblin.LOST:
		await get_tree().process_frame
		var delta := get_process_delta_time()
		left -= delta
		if g.where != (seen[-1] if seen else -1):
			seen.append(g.where)
			last = Vector3.INF
		if g.where == Goblin.FREE and not g._buffer.is_empty():
			fired = fired or g.firing
			if last != Vector3.INF and delta < 0.05:
				slips.append((g.shown_at - last - g.shown_speed * delta).length())
			last = g.shown_at
		bent = maxf(bent, g.out)
	await _wait(1.0)
	slips.sort()
	# The test itself moves it now and then, so not the very worst.
	print("WATCH ", JSON.stringify({"here": g.here(), "seat": game.hull.stations.has(Goblin.SEAT), "states": seen, "slip": slips[int(slips.size() * 0.98)] if slips else -1.0, "fired": fired, "out": bent, "health": g.health, "dead": game.wounds.dead(g.pilot()), "weight": g.weight()}))
	await _wait(5.0 if Net.is_host() else 0.5)       # the host last, or it ends the flight for all
	get_tree().quit()


## The keys do what they do in the bomber.
func _stick() -> void:
	var g: Goblin = game.goblin
	var nose := func() -> float: return rad_to_deg(asin(g.travel.normalized().y))
	var heading := func() -> float: return atan2(g.travel.x, -g.travel.z)
	var right_down := func() -> float: return -rad_to_deg(asin((Basis(g.shown_turn) * Vector3.RIGHT).y))
	var was: float = nose.call()
	_hold(KEY_S, true)
	await _wait(1.2)
	_hold(KEY_S, false)
	_check(nose.call() > was + 12.0, "S lifts the nose, from %.0f to %.0f degrees" % [was, nose.call()])
	was = nose.call()
	_hold(KEY_W, true)
	await _wait(1.6)
	_hold(KEY_W, false)
	_check(nose.call() < was - 12.0, "W lowers it to %.0f" % nose.call())
	for one: Array in [[KEY_D, 1.0, "D", "right"], [KEY_A, -1.0, "A", "left"]]:
		was = heading.call()
		_hold(one[0], true)
		await _wait(1.8)
		var leaned: float = right_down.call()
		_hold(one[0], false)
		_check(leaned * one[1] > 30.0 and angle_difference(was, heading.call()) * one[1] > 0.10, "%s banks %.0f degrees and turns %s by %.0f" % [one[2], absf(leaned), one[3], absf(rad_to_deg(angle_difference(was, heading.call())))])
		await _wait(4.0)
		_check(absf(right_down.call()) < 5.0, "hands off, the wings come level")
	# Banked, with the stick pulled: as hard as it turns.
	was = heading.call()
	_hold(KEY_D, true)
	await _wait(0.6)
	_hold(KEY_S, true)
	await _wait(2.4)
	_hold(KEY_D, false)
	_hold(KEY_S, false)
	print("      a hard turn: %.0f degrees in 3 s at %.0f mph" % [absf(rad_to_deg(angle_difference(was, heading.call()))), g.travel.length() * 2.237])
	await _wait(5.0)
	was = g.throttle
	_hold(KEY_CTRL, true)
	await _wait(0.6)
	_hold(KEY_CTRL, false)
	_check(g.throttle < was - 0.2, "Ctrl takes power off")
	_hold(KEY_SHIFT, true)
	await _wait(0.8)
	_hold(KEY_SHIFT, false)
	_check(g.throttle > 0.95, "Shift adds it")
	await _wait(6.0)
	_check(absf(nose.call()) < 6.0, "hands off, the nose comes level, %.0f degrees" % nose.call())


## Weaves about near the bomber while fighters come: do they notice it, and does it live long enough?
func _hunted() -> void:
	var g: Goblin = game.goblin
	await _tap(KEY_G)
	await _wait(8.0)
	await _tap(KEY_SPACE)
	var least := 100.0
	var lived := 0.0
	var chased := 0.0
	var near := INF
	while lived < 150.0 and g.where == Goblin.FREE:
		await _wait(0.5)
		lived += 0.5
		var s: FlightState = game.flight.shown
		var goal := s.basis() * Vector3(sin(lived * 0.15) * 250.0, -120.0 + 60.0 * sin(lived * 0.11), 60.0)
		g.want = Fighter.course(goal - g.at, maxf(g.travel.length(), 1.0), Goblin.course_of(s))
		g.throttle = 1.0 if g.at.distance_to(goal) > 200.0 else 0.35
		for f: Fighter in game.combat.fighters.values():
			if f.number % 3 == 0 and f.phase == Fighter.RUN:
				near = minf(near, f.shown_at.distance_to(g.shown_at))
				chased += 0.5 if f.firing else 0.0
		least = minf(least, g.health)
	print("HUNTED lived %.0f s, least hull %d%%, shot at for %.1f s, closest attacker %.0f m, bomber hits %d, seen %d" % [lived, roundi(least), chased, near, game.combat.hits_taken, game.combat.fighters.size()])
	print("KEYS PASS")
	get_tree().quit()


## Down on the runway at home, without wheels.
func _landing() -> void:
	var g: Goblin = game.goblin
	await _tap(KEY_G)
	await _wait(8.0)
	await _tap(KEY_SPACE)
	await _wait(1.0)
	var way := Vector3.FORWARD         # along the runway
	var s: FlightState = game.flight.shown
	var from := Vector3(Mission.START.x, Land.hill(Mission.START.x, Mission.START.y) + 9.0, Mission.START.y) + way * 60.0
	g.at = from - Vector3(s.x, s.altitude, s.z)
	g.travel = way * 72.0 + Vector3.DOWN * 2.0
	g.want = g.travel.normalized()
	g.throttle = 0.3
	await _wait(3.0)
	await _pic("6_landing")
	await _wait(20.0)
	_check(g.where == Goblin.LANDED, "it lands on its runner")
	_check(not game.wounds.down(Net.my_id()), "and the pilot is fine")
	var before := g.shown_at
	await _wait(1.0)
	_check((g.shown_at - before + Goblin.course_of(game.flight.shown)).length() < 6.0, "it stays where it is while the bomber flies on")
	await _pic("7_landed")
	game.mission.go_again(game.flight.epoch + 1)
	await _wait(0.5)
	_check(g.where == Goblin.STOWED and g.ammo == Goblin.ROUNDS and g.mine(), "back in the bay when the bomber is reloaded")


func _run() -> void:
	while game.me() == null:
		await _wait(0.2)
	if Args.has("goblin-watch"):
		await _watch()
		return
	if Net.is_online():
		get_tree().create_timer(75.0).timeout.connect(func() -> void:
			print("FAIL  took too long, state ", game.goblin.where, " gap ", game.goblin.gap())
			get_tree().quit(1))
	await _wait(1.0)
	var g: Goblin = game.goblin
	var me: CrewMember = game.me()
	_check(g.here() and g.where == Goblin.STOWED, "the Goblin hangs in the bay")
	_check(Bombs.aboard("b29", Bombs.USUAL)[1] == 0 and Bombs.aboard("b29", Bombs.USUAL)[0] > 0, "no bombs in the rear bay, %d in front" % Bombs.total("b29", Bombs.USUAL))
	_check(Bombs.total("b29", Bombs.LITTLE_BOY) == 1, "the atomic bomb still fits in front")
	# The usual load hangs there before the host picks the Goblin: picking it has to clear its bay.
	var behind := func() -> int: return game.hull._places.filter(func(p: Vector3) -> bool: return p.z > -4.5).size()
	Goblin.wanted = false
	game.hull.load_bombs(Bombs.USUAL)
	var before_it: int = behind.call()
	Goblin.wanted = true
	game.hull.load_bombs(Bombs.USUAL)
	_check(before_it > 0 and behind.call() == 0, "picking it takes the %d bombs out of its bay" % before_it)
	var heavy: float = game.flight.weigh()
	me.climb_to(game.hull.doorways[1].near)
	await _wait(1.0)
	_look_at(me, game.hull.stations[Goblin.SEAT].spot)
	await _wait(0.2)
	await _tap(KEY_E)
	if not g.mine():
		print("      ", game.choices(me))
	_check(g.mine(), "E at the rear bay door climbs in")
	if Args.has("hunted"):
		await _hunted()
		return
	if game.mission.on:
		await _landing()
		print("KEYS ", "FAIL" if _bad else "PASS")
		get_tree().quit(1 if _bad else 0)
		return
	await _tap(KEY_G)
	_check(g.lowering, "G swings it out")
	await _tap(KEY_SPACE)
	_check(g.where == Goblin.HUNG, "Space does nothing before the trapeze is out")
	await _tap(KEY_E)
	_check(g.mine(), "no way out on the trapeze")
	await _wait(8.0)
	await _pic("1_hung")
	await _tap(KEY_SPACE)
	_check(g.where == Goblin.FREE, "Space lets go")
	await _wait(0.2)
	_check(heavy - game.flight.weigh() > 2300.0, "the bomber is %d kg lighter" % roundi(heavy - game.flight.weigh()))
	await _wait(2.5)
	_check(g.gap().y > 2.0, "it falls clear, %.1f m below the bar" % g.gap().y)
	if not Net.is_online():       # there the time is short
		var slow := g.travel.length()
		await _until(KEY_SHIFT, func() -> bool: return g.travel.length() > slow + 45.0, 40.0)
		_check(g.travel.length() > slow + 45.0, "full power: from %d to %d mph" % [roundi(slow * 2.237), roundi(g.travel.length() * 2.237)])
	if not Net.is_online():
		await _stick()
	var before := g.ammo
	_trigger(true)
	await _wait(0.5)
	await _pic("2_firing")
	await _wait(0.5)
	_trigger(false)
	_check(g.ammo < before, "it fires, %d rounds a second" % (before - g.ammo))
	await _tap(KEY_E)
	_check(g.mine(), "no way out in the air")
	# Behind the bomber, as if it had flown there.
	var s: FlightState = game.flight.shown
	g.at = s.basis() * (Vector3(14.0, -22.0, 140.0) if not Net.is_online() else Vector3(5.0, -12.0, 40.0))
	g.travel = Goblin.course_of(s) * 1.06
	g.want = g.travel.normalized()
	await _wait(0.1)
	await _tap(KEY_SPACE)
	_check(g.station_keeping, "Space keeps station")
	await _wait(4.0)
	var held := g.gap()
	await _wait(2.0)
	_check(g.gap().distance_to(held) < 3.0, "it stays there: moved %.1f m in 2 s" % g.gap().distance_to(held))
	await _pic("3_station")
	var began := Engine.get_physics_frames()
	_check(await _bring(Vector3(0, -2.0, 8.0), 1.0, 60.0), "to a place behind the bar")
	await _pic("4_close")
	await _tap(KEY_F)
	await _pic("5_outside")
	await _tap(KEY_F)
	await _bring(Vector3.ZERO, 0.0, 60.0)
	_check(g.where == Goblin.HUNG, "hooked on, hull %d%%" % roundi(g.health))
	print("      took %.0f s" % ((Engine.get_physics_frames() - began) / 60.0))
	if g.where != Goblin.HUNG:
		print("      gap ", g.gap(), " where ", g.where, " health ", g.health)
	if not Net.is_online():
		await _tap(KEY_G)
		await _wait(8.0)
		_check(g.where == Goblin.STOWED, "back in the bay")
		await _tap(KEY_E)
		_check(not g.mine() and me.shown_position().z > HullB29.AFT_WALL, "and out into the gunners' cabin")
		# Too fast, then into the wing.
		await _wait(1.5)
		_look_at(me, game.hull.stations[Goblin.SEAT].spot)
		await _wait(0.2)
		await _tap(KEY_E)
		_check(g.mine(), "in again")
		await _tap(KEY_G)
		await _wait(8.0)
	await _tap(KEY_SPACE)
	await _wait(2.5)
	var plane: Basis = game.flight.shown.basis()
	g.at = plane * (g.bar() - GoblinModel.HOOK + Vector3(0, 0, 9))
	g.travel = Goblin.course_of(game.flight.shown) - plane.z * 9.0
	g.want = g.travel.normalized()
	g.station_keeping = false
	await _wait(1.6)
	_check(g.where == Goblin.FREE and g.health < 100.0, "too fast for the hook: hull %d%%" % roundi(g.health))
	plane = game.flight.shown.basis()
	g.at = plane * Vector3(6.0, -5.0, -3.0)
	g.travel = Goblin.course_of(game.flight.shown) + plane.y * 14.0
	g.want = g.travel.normalized()
	await _wait(1.5)
	_check(g.where == Goblin.LOST and game.wounds.dead(me.id), "into the wing: the Goblin and its pilot are lost")
	print("KEYS ", "FAIL" if _bad else "PASS")
	get_tree().quit(1 if _bad else 0)
