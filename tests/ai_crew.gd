extends Node
## Keeps score of what the AI crew does, with a whole AI crew aboard:
##   godot --headless --fixed-fps 60 --path . -- --solo --ai --mission --ai-watch
##   ... --ai-watch=rules --fighters=0     checks each thing they should know
## The player sits at the chart table and does nothing (--sit= for another seat),
## or does what --bot says.

var game: Node
var _time := 0.0
var _next := 0.0
var _bad := 0
var _seen := {}          # kind of trouble -> times
var _empty := {}         # seat -> seconds without anybody able
var _down := 0.0


func _ready() -> void:
	Engine.max_fps = 0
	process_priority = 50
	if Args.text("ai-watch") == "rules":
		set_physics_process(false)
		_rules.call_deferred()


func _trouble(what: String) -> void:
	_seen[what] = _seen.get(what, 0) + 1


func _physics_process(delta: float) -> void:
	if _time == 0.0 and not Args.has("bot"):
		game.ask_for_seat.rpc_id(1, Args.text("sit", "navigator"))
	_time += delta
	for station: String in game.hull.stations:
		var who: int = game.seats.get(station, 0)
		if who == 0 or game.wounds.down(who):
			_empty[station] = _empty.get(station, 0.0) + delta
	for id: int in game.crew:
		var member: CrewMember = game.crew[id]
		_down += delta if game.wounds.down(id) else 0.0
		if not member.seated and game.hull.is_outside(member.position):
			_trouble("outside the hull")
		if is_nan(member.look_yaw) or is_nan(member.position.x):
			_trouble("nowhere")
	var m: Mission = game.mission
	var s: FlightState = game.flight.shown
	if Args.has("every") and _time >= _next:
		_next = _time + Args.number("every")
		print("%5.0fs step %d  %5.1f km  %4.0f m  heading %3.0f  fighters %d  bombs %d  %s" % [_time, m.step, Land.target_distance(s) / 1000.0, s.altitude, rad_to_deg(s.heading), game.combat.fighters.size(), m.bombs, _where()])
	if m.on and m.step == Mission.OVER or _time > Args.number("limit", 2400.0):
		_finish()


func _where() -> String:
	var out: Array[String] = []
	for id: int in game.crew:
		var member: CrewMember = game.crew[id]
		var what: String = member.station if member.seated else "at %.1f" % member.position.z
		if game.wounds.down(id):
			what += "!"
		elif game.wounds.of(id).bleed > 0.0:
			what += "*"
		out.append(what)
	return ", ".join(out)


func _finish() -> void:
	set_physics_process(false)
	var c: Combat = game.combat
	var m: Mission = game.mission
	var guns: Array[String] = []
	var rounds := 0
	var hits := 0
	for id: int in c.tally:
		var row: Array = c.tally[id]
		rounds += row[0]
		hits += row[1]
		guns.append("%s %d/%.0f%%" % [game.crew[id].station if game.crew.has(id) else "?", row[0], 100.0 * row[1] / maxi(row[0], 1)])
	var shot := 0
	for id: int in c.kills:
		shot += c.kills[id]
	print("AI %s %4.0f s  fighters %d, shot down %d  rounds %d, hit %.1f%%  plane hit %d, %s" % [game.hull.title, _time, c.spawned, shot, rounds, 100.0 * hits / maxi(rounds, 1), c.hits_taken, c.damage_report()])
	print("   guns: ", ", ".join(guns))
	print("   wounds %d, passed out %d (%.0f s in all), treated %d   seats empty: %s" % [game.wounds.hits, game.wounds.faints, _down, game.wounds.treated, _tidy(_empty)])
	if m.on:
		print("   bombs left %d, destroyed %d (harm %.1f) of %d, passes missed %d, landing %s" % [m.bombs, m.destroyed(), Array(m.harm).reduce(func(a: float, b: float) -> float: return a + b, 0.0), m.harm.size(), game.ai._runs, m.result.lines[5][1] if m.result else "none"])
		print("   MISSION ", "PASS" if m.result.get("won", false) else "FAIL")
	if not _seen.is_empty():
		print("   TROUBLE ", _seen)
	get_tree().quit(0 if _seen.is_empty() else 1)


func _tidy(what: Dictionary) -> String:
	var out: Array[String] = []
	for key: String in what:
		if what[key] > 1.0:
			out.append("%s %.0f" % [key, what[key]])
	return ", ".join(out)


# --- one thing at a time ----------------------------------------------------------

func _check(good: bool, what: String) -> void:
	print("PASS  " if good else "FAIL  ", what)
	if not good:
		_bad += 1


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


## Waits until something is true, and returns how long that took, or -1.
func _until(test: Callable, most: float) -> float:
	var gone := 0.0
	while not test.call():
		if gone > most:
			return -1.0
		gone += get_physics_process_delta_time()
		await get_tree().physics_frame
	return gone


func _rules() -> void:
	await _wait(0.5)
	var ai: CrewAI = game.ai
	var w: Wounds = game.wounds
	var me: CrewMember = game.me()
	var seats: Array = game.hull.crew_seats
	_check(ai.minds.size() == seats.size() - 1, "a crew of %d with one player" % (ai.minds.size() + 1))
	var empty: Array = seats.filter(func(s: String) -> bool: return not game.seats.has(s))
	_check(empty == [seats[-1]], "every seat is taken but the least important, %s" % str(empty))
	_check(game.pilot_id < 0 and game.flight.flying, "the AI pilot flies on the host's PC")

	# Every walk, from each seat to each other.
	var worst := 0.0
	var far := ""
	for a: String in game.hull.stations:
		for b: String in game.hull.stations:
			var route := ai._route(game.hull.stations[a].exit, game.hull.stations[b].exit)
			var last: Vector3 = game.hull.stations[a].exit
			for stop in route:
				if not stop.get("climb", false) and absf(stop.at.y - last.y) > 0.9:
					_check(false, "the way from %s to %s jumps from %s to %s" % [a, b, last, stop.at])
				last = stop.at
			if ai._seconds(route) > worst:
				worst = ai._seconds(route)
				far = a + " to " + b
	_check(worst > 5.0 and worst < 60.0, "the longest walk is %s, %.0f s" % [far, worst])

	# Taking over a seat and giving it back.
	var gunner: int = game.seats["left"]
	game.ask_for_seat.rpc_id(1, "left")
	await _wait(0.2)
	_check(me.station == "left" and game.crew[gunner].station == "", "I take the left gun from the AI")
	var took := await _until(func() -> bool: return game.crew[gunner].seated, 60.0)
	_check(took >= 0.0, "who finds another seat, %s, in %.0f s" % [game.crew[gunner].station, took])
	game.ask_for_seat.rpc_id(1, "")
	took = await _until(func() -> bool: return game.seats.has("left"), 60.0)
	_check(took > 5.0, "after I leave, somebody takes the left gun again, in %.0f s" % took)

	# Changing places from the list.
	game.ask_to_trade.rpc_id(1, "left")
	await _wait(0.2)
	var tail: int = game.seats["tail"]
	game.ask_to_trade.rpc_id(1, "tail")
	await _wait(0.2)
	_check(me.station == "tail" and game.seats["left"] == tail, "changing places with the tail gunner puts them in my seat")
	game.ask_to_trade.rpc_id(1, "pilot")
	await _wait(0.2)
	_check(me.station == "pilot" and game.pilot_id == 1 and game.flight.flying, "and I can take the controls")

	# The pilot passes out.
	w.wound(1, 200.0)
	await _wait(0.2)
	_check(w.down(1) and me.station == "pilot", "I pass out at the controls")
	took = await _until(func() -> bool: return game.pilot_id < 0, 30.0)
	_check(took >= 0.0 and not me.seated, "somebody moves me aside and flies, after %.1f s" % took)
	took = await _until(func() -> bool: return not w.down(1), 45.0)
	_check(took >= 0.0 and w.of(1).dressed, "and somebody else brings me round, after %.1f s more" % took)
	await _wait(20.0)
	_check(game.hull.crew_seats.filter(func(s: String) -> bool: return not game.seats.has(s)).size() <= 1, "then they all go back to work")

	# One of them passes out.
	w.clear()
	var hurt: int = game.seats["top"]
	w.wound(hurt, 200.0)
	took = await _until(func() -> bool: return not w.down(hurt), 60.0)
	_check(took >= 0.0, "a gunner who passed out is brought round, after %.1f s" % took)

	# A light wound, theirs and mine.
	await _wait(12.0)
	w.clear()
	hurt = game.seats["tail"]
	w.wound(hurt, 25.0)
	took = await _until(func() -> bool: return w.of(hurt).bleed == 0.0, 60.0)
	_check(took >= 0.0, "the tail gunner's wound is bandaged, after %.1f s" % took)
	w.wound(1, 25.0)
	took = await _until(func() -> bool: return w.of(1).bleed == 0.0, 60.0)
	_check(took >= 0.0 and w.of(1).health >= Wounds.AFTER_FRIEND - 1.0, "and somebody comes to bandage mine, after %.1f s" % took)

	# Half the crew at once.
	await _wait(20.0)
	w.clear()
	var struck: Array[int] = []
	for station: String in ["pilot", "bombardier", "right", "tail"]:
		if game.seats.get(station, 0) < 0:
			struck.append(game.seats[station])
			w.wound(game.seats[station], 200.0)
	took = await _until(func() -> bool: return game.pilot_id != 0 and not w.down(game.pilot_id), 30.0)
	_check(took >= 0.0, "with %d passed out at once, somebody still takes the controls, after %.1f s" % [struck.size(), took])
	took = await _until(func() -> bool: return struck.all(func(id: int) -> bool: return not w.down(id)), 90.0)
	_check(took >= 0.0, "and all of them are brought round, after %.0f s more" % took)

	# Cover.
	game.ask_for_seat.rpc_id(1, "right")
	await _wait(30.0)
	ai._danger = 1.0
	await _wait(0.3)
	var hiding: Array = game.crew.values().filter(func(c: CrewMember) -> bool: return c.ducked).map(func(c: CrewMember) -> String: return c.station)
	_check(not hiding.is_empty() and not "pilot" in hiding and not "top" in hiding, "under fire, those without guns keep their heads down: %s of %s" % [hiding, _where()])

	# Friends come and go.
	var before := ai.minds.size()
	game.roster[77] = "Sam"
	game.roster_changed.rpc(game.roster)
	ai.rebalance()
	await _wait(0.2)
	_check(ai.minds.size() == before - 1 and not game.crew.has(0) and game.crew.size() == seats.size(), "a friend who joins replaces one of them")
	game.ask_for_seat.rpc_id(1, "")
	game._give_seat(77, "tail")
	await _wait(0.2)
	game._on_peer_left(77)
	await _wait(0.2)
	_check(ai.minds.size() == before and game.seats.get("tail", 0) < 0, "and when they leave, one takes their seat at once")
	print("AI RULES ", "FAIL" if _bad else "PASS")
	get_tree().quit(1 if _bad else 0)
