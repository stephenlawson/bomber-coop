extends Node
## Watches a mission flown by the test bot and says how it went.
##   godot --headless --fixed-fps 60 --path . -- --solo --mission --bot=mission --watch
##   ... --watch=rules    checks bad landings and starting over
##   ... --watch=flak --start=9985,-21290,1219,25    one run over the target

const NAMES := ["take off", "outbound", "bomb run", "homeward", "landing", "over"]
var game: Node
var _time := 0.0
var _next := 0.0
var _step := -1
var _fastest_sink := 0.0


var _bad := 0
var _aim_then := -1.0


func _ready() -> void:
	if Args.text("watch") == "rules":
		set_physics_process(false)
		_rules.call_deferred()


func _check(good: bool, what: String) -> void:
	print("PASS  " if good else "FAIL  ", what)
	if not good:
		_bad += 1


func _physics_process(delta: float) -> void:
	_time += delta
	var m: Mission = game.mission
	var s: FlightState = game.flight.shown
	if Args.text("watch") == "flak":
		var f: Flak = game.flak
		if m.bombs == 0 and _aim_then < 0.0:
			_aim_then = f.aim
		if m.step > Mission.BOMB_RUN and not f.in_reach(s) and f.shells.is_empty() or m.step == Mission.OVER or _time > 600.0:
			var e: PackedFloat32Array = game.combat.engines
			print("FLAK %3.0f s  shells %d  closest %3.0f m  hits %3d  engines %.2f %.2f %.2f %.2f  aim at release %.2f  destroyed %d" % [_time, f.bursts, f.closest, game.combat.hits_taken, e[0], e[1], e[2], e[3], _aim_then, m.destroyed()])
			get_tree().quit()
		return
	if m.step != _step or _time >= _next:
		_step = m.step
		_next = _time + Args.number("every", 60.0)
		print("%5.0fs  %-9s %-10s x %6d z %6d  %5.0f m  %3.0f m/s  heading %3.0f  nose %4.1f  gear %.1f  ground %d  bombs %d  flat %d  fighters %d" % [
			_time, NAMES[m.step], game.me().station if game.me() else "", s.x, s.z, s.altitude, s.speed, rad_to_deg(s.heading), rad_to_deg(s.pitch),
			s.gear, s.ground, m.bombs, m.destroyed(), game.combat.fighters.size()])
	if m.step == Mission.OVER or _time > Args.number("limit", 2400.0):
		for line: Array in m.result.get("lines", []):
			print("   ", line[0], ": ", line[1])
		print(m.result.get("verdict", "did not finish"))
		print("MISSION ", "PASS" if m.result.get("won", false) else "FAIL")
		get_tree().quit(0 if m.result.get("won", false) else 1)


## Flies a copy of the plane until it stops, and says how it ended.
func _come_down(height: float, nose: float, bank: float, gear: float, speed: float, at := Vector2(0.0, -1000.0), throttle := 0.0) -> FlightState:
	var s := FlightState.new()
	s.x = at.x
	s.z = at.y
	s.heading = PI
	s.altitude = height
	s.pitch = deg_to_rad(nose)
	s.bank = deg_to_rad(bank)
	s.gear = gear
	s.lever = gear
	s.speed = speed
	s.throttle = throttle
	for i in 60 * 120:
		var hold := Vector2(clampf((deg_to_rad(bank) - s.bank) * 8.0, -1.0, 1.0), clampf((deg_to_rad(nose) - s.pitch) * 14.0 - s.pitch_rate * 6.0, -1.0, 1.0))
		FlightModel.step(s, hold if s.ground == FlightState.FLYING else Vector2.ZERO, 0.0, 1.0 / 60.0, PackedFloat32Array(), PackedFloat32Array(), 1.0)
		if s.ground != FlightState.FLYING and s.speed <= 0.0:
			break
	return s


func _rules() -> void:
	await get_tree().create_timer(0.5).timeout
	FlightModel.solid_ground = true
	var s := _come_down(12.0, -1.0, 0.0, 1.0, 54.0)
	_check(s.ground == FlightState.ROLLING and s.touch < 3.0, "a gentle landing is fine, %.1f m/s down" % s.touch)
	_check(absf(s.pitch - FlightModel.stance) < 0.01, "and it comes to rest with its nose %.1f degrees up" % rad_to_deg(s.pitch))
	s = _come_down(12.0, -1.0, 0.0, 0.0, 54.0)
	_check(s.ground == FlightState.SLIDING, "without wheels it slides on its belly")
	s = _come_down(80.0, -14.0, 0.0, 1.0, 70.0)
	_check(s.ground == FlightState.WRECKED, "diving into the runway wrecks it, %.1f m/s down" % s.touch)
	s = _come_down(20.0, -2.0, 25.0, 1.0, 54.0)
	_check(s.ground == FlightState.WRECKED, "a wing in the ground wrecks it")
	s = _come_down(12.0, -1.0, 0.0, 1.0, 54.0, Vector2(9000.0, -9000.0))
	_check(s.ground == FlightState.WRECKED, "the sea is not a runway")
	s = _come_down(60.0, 12.0, 0.0, 1.0, 50.0)
	_check(s.ground == FlightState.WRECKED and s.touch > FlightModel.HARD, "pulling up without power stalls it, %.1f m/s down" % s.touch)
	s = _come_down(600.0, 3.0, 0.0, 0.0, 50.0, Vector2(0.0, -4000.0), 0.8)
	_check(s.ground == FlightState.FLYING and s.altitude > 700.0, "with power it recovers and climbs, to %.0f m" % s.altitude)

	# Two dead engines must still bring the crew home.
	s = FlightState.new()
	s.altitude = 1200.0
	s.throttle = 1.0
	for i in 60 * 300:
		FlightModel.step(s, Vector2(clampf(-s.bank * 6.0, -1.0, 1.0), clampf((deg_to_rad(1.0) - s.pitch) * 10.0, -1.0, 1.0)), 0.0, 1.0 / 60.0, PackedFloat32Array([0, 0, 1, 1]), PackedFloat32Array([-8, -4, 4, 8]))
	_check(s.altitude > 1200.0, "two engines hold it up, %.0f m after five minutes at %.0f m/s" % [s.altitude, s.speed])

	# A crash ends the mission, and the host can start again.
	var m: Mission = game.mission
	game.flight.begin(_come_down(80.0, -14.0, 0.0, 1.0, 70.0))
	m.step = Mission.HOMEWARD
	m.bombs = 0
	m.harm[2] = 1.0
	m.craters.append(Vector3(1, 1, 9))
	game.combat.engines[1] = 0.2
	await get_tree().create_timer(0.5).timeout
	_check(m.step == Mission.OVER and not m.result.won and m.result.lines[5][1].begins_with("Crashed"), "a crash ends the mission: %s" % m.result.get("verdict", ""))
	var epoch: int = game.flight.epoch
	m.again.rpc(epoch + 1)
	await get_tree().create_timer(0.5).timeout
	s = game.flight.shown
	_check(m.step == Mission.TAKE_OFF and m.bombs == Mission.load_size and m.destroyed() == 0 and m.craters.is_empty() and m.result.is_empty(), "starting over clears the damage and reloads the bombs")
	_check(s.ground == FlightState.ROLLING and s.speed == 0.0 and s.z == Mission.START.y and game.combat.engines[1] == 1.0, "and puts a repaired plane back on the runway")
	# Flak: steady flying is punished, a burst does harm, bombs silence the guns.
	var flak: Flak = game.flak
	FlightModel.solid_ground = false
	var level := FlightState.new()
	level.x = Land.TARGET.x
	level.z = Land.TARGET.y + 4500.0
	level.altitude = Mission.BRIEFED
	level.speed = 70.0
	game.flight.begin(level)
	m.step = Mission.BOMB_RUN
	await get_tree().create_timer(14.0).timeout
	_check(flak.fired > 8 and flak.in_reach(game.flight.shown), "the guns open fire, %d shells in 14 seconds" % flak.fired)
	var calm := flak.aim
	game.flight.stick.x = 1.0
	await get_tree().create_timer(4.0).timeout
	_check(calm > 0.05 and flak.aim < calm, "turning throws off their aim, from %.2f to %.2f" % [calm, flak.aim])
	flak.shells.clear()
	flak.on = false
	var hits: int = game.combat.hits_taken
	var under := Vector3(5.9, -12.0, -8.0) if game.hull.title == "b17" else Vector3(9.0, -12.0, -3.0)
	# Until two engines are out, and then a lot more.
	var more := 100
	for i in 1000:
		flak._tear(under, 0.8)
		if game.combat.engines.count(0.0) >= 2:
			more -= 1
		if more == 0:
			break
	var e: PackedFloat32Array = game.combat.engines
	var running := 0
	for i in 4:
		running += int(e[i] >= 0.35)
	_check(game.combat.hits_taken > hits + 100 and more == 0 and running == 2, "bursts under the wing stop engines, but two always keep power, %d hits, %s" % [game.combat.hits_taken - hits, e])
	hits = game.combat.hits_taken
	flak._tear(Vector3(0.0, 0.0, -150.0), 0.0)
	_check(game.combat.hits_taken == hits, "a burst out of range does nothing")
	flak.on = true
	var at: Vector2 = Land.TARGET + Land.BATTERIES[2]
	m.craters.append(Vector3(at.x + 5.0, at.y, 9.0))
	_check(flak.silenced(2) and not flak.silenced(1), "a bomb on a battery silences it")
	print("RULES ", "FAIL" if _bad else "PASS")
	get_tree().quit(1 if _bad else 0)
