extends Node
## Watches a mission flown by the test bot and says how it went.
##   godot --headless --fixed-fps 60 --path . -- --solo --mission --bot=mission --watch
##   ... --watch=rules    checks bad landings and starting over
##   ... --watch=flak --start=9985,-21290,1219,25    one run over the target

const NAMES := ["take off", "outbound", "bomb run", "homeward", "landing", "over", "restock"]
var game: Node
var _time := 0.0
var _next := 0.0
var _step := -1
var _fastest_sink := 0.0


var _bad := 0
var _aim_then := -1.0
var _felt := 0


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
		print("%5.0fs  %-9s %-10s x %6d z %6d  %5.0f m  %3.0f m/s  heading %3.0f  nose %4.1f  gear %.1f  ground %d  bombs %d  flat %d  fighters %d  target %s  flight %d" % [
			_time, NAMES[m.step], game.me().station if game.me() else "", s.x, s.z, s.altitude, s.speed, rad_to_deg(s.heading), rad_to_deg(s.pitch),
			s.gear, s.ground, m.bombs, m.destroyed(), game.combat.fighters.size(), m.site().id, m.sortie])
	if m.burst.on and m.burst.felt != _felt:
		_felt = m.burst.felt
		var e: PackedFloat32Array = game.combat.engines
		print("%5.0fs  shock %d after %.1f s, %.1f km away: %.2f g at first. Height %.0f m, heading %.0f, bank %.0f. Engines %.2f %.2f %.2f %.2f, torn %s, alive %d" % [_time, _felt, m.burst.age, m.burst._away() / 1000.0, m.burst.felt_g, s.altitude, rad_to_deg(s.heading), rad_to_deg(s.bank), e[0], e[1], e[2], e[3], game.combat.damage.torn, game.wounds.living().size()])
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
	s = _come_down(24.0, 12.0, 0.0, 1.0, FlightModel.lift_off(FlightModel.usual_mass()) / 1.08)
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
	# Until every engine is out.
	var more := 1
	for i in 1000:
		flak._tear(under, 0.8)
		if game.combat.engines.count(0.0) >= 4:
			more -= 1
		if more == 0:
			break
	var e: PackedFloat32Array = game.combat.engines
	var running := 0
	for i in 4:
		running += int(e[i] >= 0.35)
	_check(game.combat.hits_taken > hits + 20 and more == 0 and running == 0, "bursts under the wing can stop every engine, %d hits, %s" % [game.combat.hits_taken - hits, e])
	hits = game.combat.hits_taken
	flak._tear(Vector3(0.0, 0.0, -150.0), 0.0)
	_check(game.combat.hits_taken == hits, "a burst out of range does nothing")
	flak.on = true
	var at: Vector2 = Land.TARGET + Land.BATTERIES[2]
	m.craters.append(Vector3(at.x + 5.0, at.y, 9.0))
	_check(flak.silenced(2) and not flak.silenced(1), "a bomb on a battery silences it")
	_damage()
	print("RULES ", "FAIL" if _bad else "PASS")
	get_tree().quit(1 if _bad else 0)


## Fuel, leaks and torn wings.
func _damage() -> void:
	var sides := PackedInt32Array([0, 0, 1, 1])
	var whole := PackedFloat32Array([1, 1, 1, 1])
	var d := Damage.new()
	for i in 1080 * 4:
		d.burn(0.25, 0.6, whole, sides, false)
	_check(d.left() > 0.35 and d.left() < 0.55 and is_equal_approx(d.fuel[0], d.fuel[1]), "a whole mission leaves %.0f%% of the fuel" % (d.left() * 100.0))
	d.reset()
	d.leaks[0] = 1.0
	for i in 400 * 4:
		d.burn(0.25, 0.75, whole, sides, false)
	_check(d.fuel[0] == 0.0 and d.leaks[0] == 1.0 and not d.dry(), "a big leak empties its tank for good")
	var before := d.fuel[1]
	d.burn(10.0, 0.75, whole, sides, false)
	var both := before - d.fuel[1]
	d.fuel[0] = 1.0
	d.leaks[0] = 0.0
	before = d.fuel[1]
	d.burn(10.0, 0.75, whole, sides, false)
	_check(absf(both - (before - d.fuel[1]) * 2.0) < 0.0001, "and all four engines then drink from the other")
	d.reset()
	d.leaks[1] = 0.3
	for i in 100:
		d.burn(1.0, 0.75, whole, sides, false)
	_check(d.leaks[1] == 0.0, "small holes seal themselves")
	d.leaks[1] = 0.9
	for i in 100:
		d.burn(1.0, 0.75, whole, sides, true)
	_check(d.leaks[1] < 0.45, "somebody at the tanks brings a big leak down, to %.2f" % d.leaks[1])
	for i in 200:
		d.tear("wing", Vector3(-4.0, 0.0, -4.0), Combat.TEAR)
		d.tear("tail", Vector3(0.0, 2.0, 8.0), Combat.TEAR)
		d.tear("body", Vector3(-3.0, 0.0, 0.0), Combat.TEAR)
	_check(d.torn[0] > 0.3 and d.torn[1] == 0.0 and d.torn[2] > 0.3 and d.leaks[0] > 0.2, "hits add up where they land: %s, leaks %s" % [d.torn, d.leaks])
	var c: Combat = game.combat
	c.damage.reset()
	c.engines.fill(1.0)
	_check(c.running() == whole, "engines run on fuel")
	c.damage.fuel.fill(0.0)
	_check(c.running().count(0.0) == 4 and c.damage.dry(), "and stop without it")
	var told := Damage.new()
	told.unpack(d.pack())
	_check(told.torn == d.torn and told.fuel == d.fuel and told.leaks == d.leaks, "everyone else gets the same numbers")
	c.damage.reset()
	game.engine_fires.clear()      # the flak above may have lit some, and those cannot be mended
	c.engines[2] = 0.0
	c.engines[1] = 0.5
	c._mend(10.0)
	_check(c.engines[2] == 0.0 and c.engines[1] > 0.55, "damaged engines mend, dead ones stay dead")
	# How it flies: whole, badly torn, and with only two engines besides.
	FlightModel.solid_ground = true
	var rates := []
	var ends := []
	for one: Array in [[Vector3.ZERO, whole], [Vector3(0.8, 0.8, 0.8), whole], [Vector3.ONE, PackedFloat32Array([0, 0, 1, 1])]]:
		var s := FlightState.new()
		s.altitude = 1200.0
		s.speed = 75.0
		s.throttle = 1.0
		s.gear = 0.0
		s.lever = 0.0
		s.ground = FlightState.FLYING
		for i in 60:
			FlightModel.step(s, Vector2(1.0, 0.0), 0.0, 1.0 / 60.0, one[1], PackedFloat32Array([-8, -4, 4, 8]), 0.0, 0.0, one[0])
		rates.append(rad_to_deg(s.bank))
		s.bank = 0.0
		s.bank_rate = 0.0
		for i in 60 * 300:
			FlightModel.step(s, Vector2(clampf(-s.bank * 6.0, -1.0, 1.0), clampf((deg_to_rad(1.0) - s.pitch) * 10.0, -1.0, 1.0)), 0.0, 1.0 / 60.0, one[1], PackedFloat32Array([-8, -4, 4, 8]), 0.0, 0.0, one[0])
		ends.append(s.altitude)
	_check(rates[1] < rates[0] * 0.6, "a torn plane answers slower, %.1f degrees in a second instead of %.1f" % [rates[1], rates[0]])
	_check(ends[1] > 1100.0, "but still flies on four engines, at %.0f m after five minutes" % ends[1])
	_check(ends[2] < 900.0, "torn to shreds on two engines, it comes down: %.0f m" % ends[2])
	_foes()


## The marks on the screen that show where fighters are.
func _foes() -> void:
	var me: CrewMember = game.me()
	var c: Combat = game.combat
	c.reset()
	game.mission.on = false
	for i in 4:
		var f := c._add_fighter(900 + i)
		f.phase = Fighter.RUN
		f.shown_at = [Vector3(0, 0, -800), Vector3(0, 0, 900), Vector3(30, 0, 950), Vector3(0, 0, -5000)][i]
		f.transform.origin = f.shown_at
	me.seated = true
	game._camera.transform = Transform3D(Basis.IDENTITY, Vector3(0, 1, 0))
	c.game.outside.transform = Transform3D.IDENTITY
	var marks: Array = game._foe_marks(me)
	var framed := marks.filter(func(m: Array) -> bool: return m[2] == Vector2.ZERO)
	var arrows := marks.filter(func(m: Array) -> bool: return m[2] != Vector2.ZERO)
	_check(framed.size() == 1 and absf(framed[0][3] - 800.0) < 1.0, "the fighter ahead is framed: %s" % [framed])
	_check(not arrows.is_empty() and arrows.reduce(func(n: int, m: Array) -> int: return n + m[5], 0) == 2, "arrows point to the two behind, and the far one is not marked: %s" % [arrows])
	Prefs.put("marks_fighters", false)
	_check(game._foe_marks(me).is_empty(), "switched off, there are none")
	Prefs.put("marks_fighters", true)
	me.seated = false
	_check(game._foe_marks(me).is_empty(), "and none while walking about")
	c.reset()
