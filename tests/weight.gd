extends "res://tests/keys.gd"
## What the plane weighs and what the engines can carry, compared with the real
## planes, and the last resort of letting all the bombs go. In either plane:
##   godot --headless --fixed-fps 60 --path . -- --solo --mission --start=0,-12000,1219,0 --keys=weight --fighters=0

const WHOLE: Array[float] = [1, 1, 1, 1]
const TWO_OUT: Array[float] = [0, 1, 1, 0]


## Feet per minute.
func _climbs(bombs: float, fuel: float, engines: Array[float]) -> float:
	return FlightModel.best_climb(1219.0, FlightModel.mass(bombs, fuel), PackedFloat32Array(engines), game.flight.engine_places, Vector3.ZERO) * 196.85


## Meters to get off the runway.
func _run_up(bombs: float) -> float:
	var s := Mission.start_state()
	s.x = 0.0
	s.z = Mission.START.y
	s.speed = 0.0
	s.throttle = 0.0
	s.gear = 1.0
	s.lever = 1.0
	s.heading = 0.0
	s.ground = FlightState.ROLLING
	var heavy := FlightModel.mass(bombs, 1.0)
	for i in 60 * 90:
		FlightModel.step(s, Vector2(0.0, 1.0 if s.speed > FlightModel.lift_off(heavy) else 0.0), 1.0, 1.0 / 60.0, PackedFloat32Array(WHOLE), game.flight.engine_places, 0.0, 0.0, Vector3.ZERO, heavy)
		if s.ground != FlightState.ROLLING:
			break
	return Mission.START.y - s.z


func _run() -> void:
	await _wait(0.6)
	var me: CrewMember = game.me()
	var m: Mission = game.mission
	var f: Flight = game.flight
	var c: Combat = game.combat
	var big: bool = game.hull.title == "b29"
	c.coming = false
	c.reset()
	game.flak.on = false
	var bombs := Mission.load_size * Bombs.weight(Mission.kind)

	# Against the real planes.
	var s := FlightState.new()
	s.altitude = 0.0
	if big:
		for row: Array in [[140000, 145, 119], [130000, 140, 114], [120000, 135, 110], [110000, 129, 105], [100000, 123, 100], [90000, 117, 95], [80000, 110, 89]]:
			s.gear = 0.0
			s.speed = 100.0
			var clean := FlightModel.stall(s, row[0] * FlightModel.POUND) * 2.237
			s.gear = 1.0
			var out := FlightModel.stall(s, row[0] * FlightModel.POUND) * 2.237
			_check(absf(clean - row[1]) < 2.0 and absf(out - row[2]) < 2.0, "at %d lb it stalls at %.0f mph, %.0f with flaps. The manual says %d and %d" % [row[0], clean, out, row[1], row[2]])
	var full := _climbs(bombs, 1.0, WHOLE)
	_check(full > 800.0 and full < 1050.0, "fully loaded it climbs %.0f feet a minute" % full)
	_check(_climbs(0.0, 1.0, WHOLE) > full * 1.3, "and %.0f without the bombs" % _climbs(0.0, 1.0, WHOLE))
	_check(_climbs(bombs, 1.0, [0, 1, 1, 1]) > 200.0, "one engine out, it still climbs with everything aboard, %.0f" % _climbs(bombs, 1.0, [0, 1, 1, 1]))
	_check(_climbs(bombs, 1.0, TWO_OUT) < 0.0 and _climbs(0.0, 0.8, TWO_OUT) > 100.0, "with two out it sinks, %.0f feet a minute, and without the bombs it climbs, %.0f" % [_climbs(bombs, 1.0, TWO_OUT), _climbs(0.0, 0.8, TWO_OUT)])
	_check(_climbs(0.0, 0.4, [0, 0, 1, 0]) < 0.0 and _climbs(0.0, 0.4, [0, 0, 1, 0]) > -500.0, "on one it comes down slowly, %.0f" % _climbs(0.0, 0.4, [0, 0, 1, 0]))
	_check(_climbs(0.0, 0.8, [0.3, 1, 1, 0.3]) < _climbs(0.0, 0.8, WHOLE) - 200.0, "shot up engines pull less")
	var long := _run_up(bombs)
	_check(long > _run_up(0.0) * 1.25 and long < 1900.0, "it needs %.0f m of runway with the bombs and %.0f without" % [long, _run_up(0.0)])

	# At the controls, with two engines gone.
	me.climb_to(game.hull.stations.pilot.exit)
	game.ask_for_seat.rpc_id(1, "pilot")
	await _wait(0.6)
	_check(me.station == "pilot" and f.flying, "I fly")
	var before := f.mass
	_check(absf(before - FlightModel.mass(bombs, (c.damage.fuel[0] + c.damage.fuel[1]) * 0.5)) < 5.0, "it weighs %.0f lb" % (before / FlightModel.POUND))
	c.damage.leaks[1] = 1.0
	await _wait(20.0)
	_check(f.mass < before - 200.0, "a leak makes it lighter, %.0f lb gone" % ((before - f.mass) / FlightModel.POUND))
	c.damage.leaks[1] = 0.0
	c.damage.fuel[1] = 0.1
	c.damage.fuel[0] = 1.0
	await _wait(12.0)
	_check(f.shown.bank < deg_to_rad(-1.0), "and it leans to the full tank, %.1f degrees" % rad_to_deg(f.shown.bank))
	c.damage.fuel[1] = 1.0
	c.engines[0] = 0.0
	c.engines[3] = 0.0
	await _wait(1.2)
	_check(f.margin < 0.0 and m.objective("pilot").contains("Hold J"), "two engines out, the pilot hears it: %s" % m.objective("pilot"))
	_check(not m.too_heavy(), "an AI pilot goes on while it still gets to the target high enough")
	c.engines[1] = 0.0
	await _wait(1.2)
	_check(m.too_heavy(), "but not on one engine")
	c.engines[1] = 1.0
	await _wait(1.0)

	# Letting them go, right over the works, to see that they do no harm.
	var over := f.shown.copy()
	over.x = Land.TARGET.x - sin(over.heading) * 900.0
	over.z = Land.TARGET.y + cos(over.heading) * 900.0
	f.begin(over)
	await _wait(0.3)
	_hold(KEY_J, true)
	await _wait(0.5)
	_hold(KEY_J, false)
	await _wait(0.8)
	_check(not m.dropping and m.bombs == Mission.load_size, "a short press of J does nothing")
	_hold(KEY_J, true)
	await _wait(1.3)
	_hold(KEY_J, false)
	_check(m.dropping and m.doors_open, "held, the doors open")
	var kick := 0.0
	var was := f.mass
	for i in 60 * 6:
		await get_tree().physics_frame
		kick = maxf(kick, -f.shown.sink)
	_check(m.bombs == 0 and m.let_go == Mission.load_size and f.mass < was - bombs * FlightModel.POUND * 0.98, "all %d bombs are gone, and %.0f lb with them" % [m.let_go, (was - f.mass) / FlightModel.POUND])
	_check(kick > 0.3 and kick < 4.0, "the plane jumps up as they leave, %.1f m/s" % kick)
	_check(f.margin > 0.3, "now it can climb again, %.0f feet a minute" % (f.margin * 196.85))
	await _wait(18.0)
	_check(m.falling.is_empty() and m.harm.count(0.0) == m.harm.size() and m.craters.is_empty(), "they fell safe, and nothing blew up")
	_check(not m.dropping and not m.doors_open and m.step == Mission.HOMEWARD, "the doors are shut again, and we go home")
	_check((m._result(f.shown).lines as Array).any(func(l: Array) -> bool: return str(l[1]).contains("let go")) and str(m._result(f.shown).verdict).contains("to save the plane"), "the report says so: %s" % m._result(f.shown).verdict)
	var told := m.pack()
	m.let_go = 0
	m.apply(told)
	_check(m.let_go == Mission.load_size, "somebody who joins late learns it too")

	# Hands off, on two engines, for three minutes.
	Input.flush_buffered_events()
	var high := f.shown.altitude
	await _until(KEY_SHIFT, func() -> bool: return f.shown.throttle >= 1.0, 6.0)
	await _wait(170.0)
	_check(f.shown.altitude > high - 60.0 and f.shown.speed > f.stall(), "it holds its height on two engines, from %.0f to %.0f m at %.0f mph" % [high, f.shown.altitude, f.shown.speed * 2.237])
	print("KEYS OK" if _bad == 0 else "KEYS BAD: %d" % _bad)
	get_tree().quit(1 if _bad else 0)
