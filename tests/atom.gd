extends Node
## Checks the atomic bombs: how strong the shock is and when it comes, what it does to a
## plane that turned away and to one that did not, and what is left of the engine works.
##   godot --headless --fixed-fps 60 --path . -- --solo --high --keys=atom

var game: Node
var _bad := false


func _check(good: bool, what: String) -> void:
	_bad = _bad or not good
	print("PASS  " if good else "FAIL  ", what)


## The plane this far from the burst when it goes off, flying away from it or not.
func _feel(kind: int, away: float, altitude: float, turned: bool) -> AtomBurst:
	var m: Mission = game.mission
	m.high = true
	m.begin(true)
	game.combat.reset()
	m.use_load(kind)
	m.bombs = 0
	var s := FlightState.new()
	s.x = Land.target.x + away
	s.z = Land.target.y
	s.altitude = altitude
	s.speed = Mission.HIGH_SPEED
	s.heading = PI * 0.5 if turned else -PI * 0.5
	s.throttle = 0.8
	game.flight.begin(s)
	m.step = Mission.HOMEWARD
	m.burst.begin(Land.target.x, Land.target.y, Bombs.KINDS[kind].burst, Bombs.KINDS[kind].kilotons)
	var limit := 90.0
	while m.burst.felt < 2 and limit > 0.0:
		await get_tree().physics_frame
		limit -= 1.0 / 60.0
	return m.burst


func _ready() -> void:
	await get_tree().create_timer(0.5).timeout
	var m: Mission = game.mission
	_check(m.on and Mission.high and m.step == Mission.OUTBOUND and Bombs.atomic(Mission.kind) and m.bombs == 1, "the high mission starts in the air with one %s" % Bombs.title(Mission.kind))
	_check(Land.target == City.PLACE and City.is_land(City.PLACE.x + 300.0, City.PLACE.y + 100.0) and not City.is_land(City.PLACE.x, City.PLACE.y + 9000.0), "the city lies on land, and the bay south of it is water")
	_check(City.height(City.PLACE.x, City.PLACE.y) < 5.0 and City.height(City.PLACE.x - 6000.0, City.PLACE.y - 3000.0) > 80.0, "level on the delta, with hills beside it, %d m" % City.height(City.PLACE.x - 6000.0, City.PLACE.y - 3000.0))
	_check(not m.fighters_may_come() and not game.flak.in_reach(game.flight.shown), "no fighters and no flak up here")
	for row: Array in [[0.6, 20.0], [1.7, 5.0], [4.7, 1.0]]:
		var psi := AtomBurst.pressure(row[0] * 1000.0, 20.0)
		_check(absf(psi / row[1] - 1.0) < 0.02, "20 kilotons: %.1f psi at %.1f km" % [psi, row[0]])
	var last := INF
	var falls := true
	for i in range(1, 300):
		var now := AtomBurst.pressure(i * 100.0, 15.0)
		falls = falls and now <= last
		last = now
	_check(falls, "always weaker further away")
	_check(Mission.fall_time(Mission.HIGH - 580.0, 0.0) > 41.0 and Mission.fall_time(Mission.HIGH - 580.0, 0.0) < 45.0, "the bomb falls for %.1f s" % Mission.fall_time(Mission.HIGH - 580.0, 0.0))

	var b := await _feel(Bombs.LITTLE_BOY, 9000.0, Mission.HIGH, true)
	var c: Combat = game.combat
	_check(b.felt == 2 and b.felt_g > 1.8 and b.felt_g < 3.2 and b.age > 30.0, "turned away, the shock comes %.0f s after the burst, %.1f km out, %.1f g" % [b.age, b.felt_at / 1000.0, b.felt_g])
	_check(c.engines.count(0.0) == 0 and game.wounds.living().size() == game.crew.size() and c.damage.torn[0] < 0.1, "and shakes the plane without breaking it")
	var rose: float = game.flight.shown.altitude
	_check(rose > Mission.HIGH - 400.0, "still at %d m" % rose)
	b = await _feel(Bombs.LITTLE_BOY, 9000.0, Mission.HIGH, false)
	_check(b.felt_at < 11500.0 and c.damage.torn[0] > 0.1 and c.damage.torn[0] < 0.95, "flying on towards it, the shock hits at %.1f km, %.1f g, and tears the wings: %s" % [b.felt_at / 1000.0, b.felt_g, c.damage.torn])
	b = await _feel(Bombs.FAT_MAN, 2000.0, 4000.0, true)
	_check(game.wounds.living().is_empty(), "close to it, %.1f km and %.0f g, nobody lives" % [b.felt_at / 1000.0, b.felt_g])
	var report: Dictionary = m._result(game.flight.shown)
	_check(not report.won and report.verdict.contains("whole crew"), "the report says so: %s" % report.verdict)

	# What a friend who joins later is told.
	var state := m.pack()
	_check(state[13] and state[14].size() == 5 and absf(state[14][4] - b.age) < 0.1, "who joins later hears of the burst and when it was")
	var copy := AtomBurst.new()
	copy.game = game
	add_child(copy)
	copy.begin(state[14][0], state[14][1], state[14][2], state[14][3], state[14][4])
	_check(copy.felt == 2, "and does not feel a shock that has passed")
	copy.queue_free()

	# The other mission.
	Mission.high = false
	m.begin(true)
	c.reset()
	m.use_load(Bombs.FAT_MAN)
	_check(Land.target == Land.TARGET and not m.burst.on and m.step == Mission.TAKE_OFF, "the first mission is as it was")
	var s := FlightState.new()
	s.x = Land.TARGET.x
	s.z = Land.TARGET.y + 1000.0
	s.altitude = Mission.BRIEFED
	s.speed = 85.0
	s.throttle = 0.7
	game.flight.begin(s)
	m.step = Mission.BOMB_RUN
	m.doors_open = true
	m.doors = 1.0
	var gone := m.release(s.pack())
	await get_tree().create_timer(0.5).timeout
	# It has to have left the bay, not just be on its way: the first of a stick waits 0 seconds.
	_check(m.falling.size() == 1 and m.falling[0].wait < 0.0 and m.falling[0].t > 0.3, "the bomb has left the bay half a second after the release")
	await get_tree().create_timer(15.5).timeout
	_check(gone and m.burst.on and m.destroyed() == Land.WORKS.size(), "Fat Man flattens all %d buildings of the works" % m.destroyed())
	_check(range(Land.BATTERIES.size()).all(func(i: int) -> bool: return game.flak.silenced(i)), "and silences every battery")
	_check(game.wounds.living().is_empty() and m.step == Mission.BOMB_RUN or m.step == Mission.HOMEWARD, "from 4,000 feet it takes the crew along, who still see the cloud for a while")
	m.begin(true)
	c.reset()
	m.use_load(Bombs.LITTLE_BOY)
	s.altitude = Mission.BRIEFED
	s.ground = FlightState.FLYING
	game.flight.begin(s)
	m.let_all_go()
	await get_tree().create_timer(22.0).timeout
	_check(m.bombs == 0 and not m.burst.on and m.destroyed() == 0, "let go to save the plane, it does not go off")
	print("KEYS ", "FAIL" if _bad else "PASS")
	get_tree().quit(1 if _bad else 0)
