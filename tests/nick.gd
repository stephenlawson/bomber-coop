extends "res://tests/keys.gd"
## The Ki-45 "Nick": comes with a wave, creeps up under the bomber, and fires its cannon.
##   godot --headless --fixed-fps 60 --path . -- --solo --keys=nick --fighters=0 [--plane=b17]


func _run() -> void:
	await _wait(0.5)
	var c: Combat = game.combat
	c._wait = 1e9
	# Everyone on the network tells them apart by their number.
	_check(c._add_fighter(Nick.FIRST_NUMBER + 1) is Nick and not c._add_fighter(1) is Nick and c._add_fighter(Escort.FIRST_NUMBER) is Escort, "numbers say which kind it is")
	c.fighters.clear()
	c.escorts.clear()
	await _below(false)
	await _below(true)
	await _ahead()
	await _crowd()
	_strength()
	_waves()
	print("KEYS %s" % ("PASS" if _bad == 0 else "FAIL, %d wrong" % _bad))
	get_tree().quit(1 if _bad else 0)


func _come(belly: bool, from: Vector3) -> Nick:
	var c: Combat = game.combat
	for i in 4:
		c.engines[i] = 1.0
	c._count += 1
	var f: Nick = c._add_fighter(Nick.FIRST_NUMBER + c._count)
	f.start(game.flight.shown.basis() * from, from, c._moving, 0.0)
	f._belly = belly
	return f


## The whole attack from below, in a straight line or while the bomber turns.
func _below(turning: bool) -> void:
	var c: Combat = game.combat
	var f := _come(true, Vector3(300, 60, 1900))
	var number := f.number
	var hits := c.hits_taken
	var since := 0.0
	var there := 0.0
	var fired := 0.0
	var worst := 0.0
	var gaps := 0.0
	var steps := 0
	var closest := INF
	var gone := false
	var heading: float = game.flight.shown.heading
	var turned := 0.0
	while since < 120.0 and not gone:
		await get_tree().physics_frame
		since += 1.0 / 60.0
		if turning:
			# About 25 degrees of bank, as if to shake it off.
			game.flight.stick = Vector2(clampf((deg_to_rad(25.0) - game.flight.shown.bank) * 2.5, -1.0, 1.0), 0.0)
		if not c.fighters.has(number):
			break
		turned += angle_difference(heading, game.flight.shown.heading)
		heading = game.flight.shown.heading
		closest = minf(closest, f.at.length())
		if f.phase == Fighter.UNDER:
			there += 1.0 / 60.0
			fired += 1.0 / 60.0 if f.firing else 0.0
			var nose := Basis(Vector3.UP, -game.flight.shown.heading)
			var gap: float = (nose * f._aim - nose * Vector3(0, sin(NickModel.UP), -cos(NickModel.UP)) * f._reach).distance_to(f.at)
			if f._fed > 0.3:
				worst = maxf(worst, gap)
				gaps += gap
				steps += 1
		elif there > 0.0 and f.at.length() > 500.0:
			gone = true
	print("     %s: %.0f s under us, fired for %.1f s, off its place by %.1f m, at most %.1f, never closer than %.0f m, %d hits, engines %s" % ["turned %.0f degrees" % rad_to_deg(turned) if turning else "straight", there, fired, gaps / maxi(steps, 1), worst, closest, c.hits_taken - hits, c.engines])
	if turning:
		_check(fired < 1.5 and absf(turned) > 0.8, "a turn keeps it from aiming: it fired for %.1f seconds" % fired)
	else:
		_check(fired >= Nick.ENOUGH * 0.9, "fires for %.1f seconds from below" % fired)
	_check(closest > 60.0, "keeps %.0f m away" % closest)
	_check(worst < 25.0, "keeps its place to %.0f m" % worst)
	_check(turning or c.hits_taken - hits >= 2, "%d hits" % (c.hits_taken - hits))
	_check(gone, "and leaves again, after %.0f s" % since)
	game.flight.stick = Vector2.ZERO
	c.fighters.erase(number)
	f.queue_free()


## Passes with the big gun. Counts its shells.
func _ahead() -> void:
	var c: Combat = game.combat
	var shells := c.shells_taken
	var passes := 0
	var fired := 0.0
	var seen := 0.0
	for from: Vector3 in [Vector3(200, 200, -1700), Vector3(1700, 300, 100), Vector3(100, 100, 1700), Vector3(-1700, -200, 100), Vector3(0, 100, -1700), Vector3(-100, 200, 1700)]:
		var f := _come(false, from)
		var since := 0.0
		while since < 60.0 and f.passes < 1:
			await get_tree().physics_frame
			f._belly = false
			since += 1.0 / 60.0
			fired += 1.0 / 60.0 if f.firing else 0.0
		passes += f.passes
		seen = maxf(seen, 0.0)
		await _wait(1.2)
		c.fighters.erase(f.number)
		f.queue_free()
	print("     %d passes, fired for %.1f s, %d shells hit, engines %s" % [passes, fired, c.shells_taken - shells, c.engines])
	_check(passes == 6, "%d passes with the cannon" % passes)
	_check(c.shells_taken - shells >= 1 and c.shells_taken - shells <= fired * 2.0 + 6.0, "%d of the big shells hit" % (c.shells_taken - shells))


## Four that all want to get under the bomber.
func _crowd() -> void:
	var c: Combat = game.combat
	var all: Array[Nick] = []
	for i in 4:
		all.append(_come(true, Vector3(-300.0 + i * 200.0, 60, 1700.0 + i * 60.0)))
	var most := 0
	var seen := 0
	for i in 60 * 50:
		await get_tree().physics_frame
		for f in all:
			f._belly = true
		var below := all.filter(func(f: Nick) -> bool: return f.phase == Fighter.UNDER).size()
		most = maxi(most, below)
		seen += below
	_check(most == 1 and seen > 600, "of four, at most %d is under us at a time" % most)
	for f in all:
		c.fighters.erase(f.number)
		f.queue_free()


func _strength() -> void:
	var c: Combat = game.combat
	var nick := _come(false, Vector3(0, 0, 1500))
	c._count += 1
	var zero := c._add_fighter(c._count)
	var need := [0, 0]
	for i in 2:
		var f: Fighter = [zero, nick][i]
		while f.phase != Fighter.DOWN and need[i] < 200:
			c._struck(1, f.number, 1)
			need[i] += 1
	_check(need[1] > need[0] * 2 and need[1] < need[0] * 3, "%d hits bring one down, a Zero %d" % [need[1], need[0]])
	_check(nick.is_hit(nick.shown_at + Basis(nick.shown_turn) * Vector3(6.5, 5, 0), nick.shown_at + Basis(nick.shown_turn) * Vector3(6.5, -5, 0)), "a bullet through its wing counts")
	_check(not nick.is_hit(nick.shown_at + Basis(nick.shown_turn) * Vector3(4.5, 5, 4), nick.shown_at + Basis(nick.shown_turn) * Vector3(4.5, -5, 4)), "and one behind it does not")


## How many of a wave they are.
func _waves() -> void:
	var c: Combat = game.combat
	var all := 0
	var nicks := 0
	var most := 0
	for i in 400:
		c._planned = {}
		var many := 0
		# What the test itself was started with would decide otherwise.
		many = c.how_many_nicks(8)
		all += 8
		nicks += many
		most = maxi(most, many)
	_check(nicks > 200 and nicks < 700 and most <= 4, "%.1f in a wave of 8, at most %d" % [nicks / 400.0, most])
