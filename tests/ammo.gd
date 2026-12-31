extends "res://tests/keys.gd"
## Limited ammunition, with real keys: a gun runs dry, somebody fetches a box and loads it.
##   godot --headless --fixed-fps 60 --path . -- --solo --keys=ammo --ammo --fighters=0 [--plane=b17]
##   ... --ai                 how the AI crew does it, and nothing else

const SAM := 99


func _face(at: Vector3) -> void:
	_look_at(game.me(), at)


func _stand(at: Vector3) -> void:
	var me: CrewMember = game.me()
	me.climb_to(at)
	me.crawling = game.hull.is_crawl(at)


func _run() -> void:
	await _wait(0.5)
	var a: Ammo = game.ammo
	_check(Ammo.limited, "the option is on")
	if game.ai.on:
		await _ai_crew()
	elif game.hull.title == "b17":
		await _b17()
	else:
		await _b29()
	print("KEYS %s" % ("PASS" if _bad == 0 else "FAIL, %d wrong" % _bad))
	get_tree().quit(1 if _bad else 0)


## Seconds of steady fire until this seat has nothing left.
func _empty(turret: String, limit: float) -> float:
	var a: Ammo = game.ammo
	var since := 0.0
	_trigger(true)
	while not a.dry(turret) and since < limit:
		await get_tree().process_frame
		since += get_process_delta_time()
	return since


func _b17() -> void:
	var a: Ammo = game.ammo
	var me: CrewMember = game.me()
	var in_guns := 0.0
	for turret: String in a.left:
		in_guns += a.left[turret] * a.guns(turret)
	_check(is_equal_approx(in_guns + 2 * Ammo.CHEEK, 5470.0), "%d rounds in the guns, %d with the two that nobody works, %d in all" % [in_guns, in_guns + 2 * Ammo.CHEEK, in_guns + a.spare()])

	# Every box and every gun can be got at from the aisle, by an AI too.
	var bad: Array[String] = []
	var runner := AmmoRunner.new(game.ai)
	for i in a.boxes.size():
		_stand(runner.beside(i))
		await _wait(0.05)
		if not a.near_box(1, i):
			bad.append("box %d" % i)
		var foot: Vector3 = a.plan.boxes[i].at
		if absf(foot.x) > game.hull._half_width(foot.y, foot.z) + 0.02:
			bad.append("box %d is outside" % i)
	for turret: String in a.plan.feeds:
		_stand(a.plan.feeds[turret].stand)
		await _wait(0.05)
		if not a.at_feed(1, turret):
			bad.append(turret)
	_check(bad.is_empty(), "every box and every gun is within reach: %s" % [bad])

	# The ball turret, held down until it is empty.
	game.ask_for_seat.rpc_id(1, "ball")
	await _wait(0.4)
	me.look_yaw = PI
	me.look_pitch = -0.5
	await _wait(3.0)
	var took := await _empty("ball", 60.0)
	_check(took > 35.0 and took < 40.0, "the ball turret fires for %.0f seconds" % took)
	var before: int = game.combat.rounds_fired
	await _wait(1.0)
	_check(game.combat.rounds_fired == before, "and then no more")
	_trigger(false)
	_check(a.prompt(me).begins_with("Out of ammunition"), "it says so: %s" % a.prompt(me))
	_check(a.alarm(me).contains("Ball turret: no rounds"), "and so does the list")
	await _tap(KEY_E)
	await _wait(0.6)
	_check(not me.seated, "up again")

	# A box from the waist, by hand.
	_stand(Vector3(0.0, HullB17.FLOOR + 0.03, 0.85))
	await _wait(0.2)
	_face(a.boxes[1][0])
	await _wait(0.1)
	_check(game.choice(me).get("box", -1) == 1, "the top one of the stack: %s" % game.choice(me).get("label", ""))
	await _tap(KEY_E)
	await _wait(0.3)
	_check(a.held(1) == 1 and me.burden and me.carrying, "E picks it up")
	_check(game.fires.choices(me).is_empty(), "no hand free for an extinguisher")
	await _tap(KEY_1)
	await _wait(0.2)
	_check(not game.sidearm.drawn, "nor for the pistol")
	# Walk to the ball turret with the keys. Nobody runs with that.
	me.look_yaw = PI
	me.look_pitch = 0.0
	var from := me.position
	_hold(KEY_SHIFT, true)
	_hold(KEY_W, true)
	await _wait(1.0)
	_hold(KEY_W, false)
	_hold(KEY_SHIFT, false)
	var fast := from.distance_to(me.position)
	_check(fast > 1.0 and fast < 1.45, "heavy: %.1f m in a second, with Shift" % fast)
	_stand(Vector3(0.25, HullB17.FLOOR + 0.03, -0.62))
	await _wait(0.2)
	_face(a.plan.feeds.ball.spot)
	await _wait(0.1)
	_check(game.choice(me).get("feed", "") == "ball", "at the turret's box: %s" % game.choice(me).get("label", ""))
	await _tap(KEY_E)
	await _wait(1.0)
	_check(a.loading.has(1), "loading: %s" % a.prompt(me))
	await _wait(Ammo.LOADING)
	_check(is_equal_approx(a.left.ball, Ammo.BOX * 0.5) and not a.holds(1) and a.boxes[1][2] == 0, "%d rounds for each gun, and the box is used up" % a.left.ball)

	# Walking away stops it. G puts a box down, and it can be picked up there.
	a.take(1, 0)
	_stand(Vector3(0.0, HullB17.FLOOR + 0.03, 0.85))
	await _wait(0.1)
	a.take(1, 0)
	_stand(Vector3(0.25, HullB17.FLOOR + 0.03, -0.62))
	await _wait(0.1)
	_check(a.begin_loading(1, "ball"), "again")
	await _wait(1.5)
	_stand(Vector3(0.0, HullB17.FLOOR + 0.03, 3.0))
	await _wait(0.2)
	_check(a.loading.is_empty() and a.holds(1) and is_equal_approx(a.left.ball, 100.0), "walking away stops it, and the box stays in hand")
	me.look_yaw = 0.0
	await _tap(KEY_G)
	await _wait(0.2)
	var lies: Vector3 = a.boxes[0][0]
	_check(not a.holds(1) and lies.distance_to(me.position) < 0.8 and absf(lies.y - HullB17.FLOOR - AmmoPlan.TALL * 0.5) < 0.04, "G sets it down at %s" % lies)
	_check(a.take(1, 0), "and it can be picked up there")
	game.ask_for_seat.rpc_id(1, "left")
	await _wait(0.3)
	_check(me.seated and not a.holds(1) and a.boxes[0][3] == 0, "sitting down leaves it beside the seat")
	game.ask_for_seat.rpc_id(1, "")
	await _wait(0.3)
	_check(a.take(1, 0), "where it still is")
	game.wounds.wound(1, 65.0)
	game.wounds.wound(1, 25.0)
	await _wait(0.3)
	_check(not game.wounds.down(1) or not a.holds(1), "whoever passes out drops it")
	game.wounds.clear()
	await _wait(0.2)
	if a.holds(1):
		a.set_down(1)

	# Somebody whose connection breaks, and somebody who falls out of the plane.
	a._feet[77] = Vector3(0.2, HullB17.FLOOR, 2.0)
	a.boxes[0][3] = 77
	a.boxes[0][0] = Vector3(0, 9, 0)
	await _wait(0.1)
	_check(a.boxes[0][3] == 0 and a.boxes[0][0].distance_to(Vector3(0.2, HullB17.FLOOR + 0.1, 2.0)) < 0.1, "who leaves the game leaves the box where they stood")
	a.boxes[1][3] = 1
	me.falling = true
	await _wait(0.1)
	me.falling = false
	_check(not a.holds(1) and a.boxes[1][2] == 0, "a box that falls out with somebody is gone")
	a.boxes[1][2] = Ammo.BOX

	# A full gun takes nothing, a nearly full one only what fits.
	a.left.left_gun = 550.0
	_stand(Vector3(-0.1, HullB17.FLOOR + 0.03, 1.2))
	a.boxes[0][0] = Vector3(0, HullB17.FLOOR + 0.1, 1.2)
	await _wait(0.1)
	_check(a.take(1, 0) and not a.begin_loading(1, "right_gun"), "a full gun takes nothing")
	_check(a.begin_loading(1, "left_gun"), "the other one does")
	await _wait(Ammo.LOADING + 0.3)
	_check(is_equal_approx(a.left.left_gun, 600.0) and a.boxes[0][2] == Ammo.BOX - 50 and a.holds(1), "50 of them, and %d stay in the box" % a.boxes[0][2])
	a.set_down(1)

	# The belt of a gun in the nose that nobody works, into the chin turret. And down to the nose with a box.
	a.left.chin = 0.0
	_stand(runner.beside(8))
	await _wait(0.2)
	_face(a.boxes[8][0])
	await _wait(0.1)
	_check(game.choice(me).get("box", -1) == 8, "the belt of the left nose gun: %s" % game.choice(me).get("label", ""))
	await _tap(KEY_E)
	await _wait(0.2)
	_stand(a.plan.feeds.chin.stand)
	await _wait(0.2)
	_face(a.plan.feeds.chin.spot)
	await _wait(0.1)
	await _tap(KEY_E)
	await _wait(Ammo.LOADING + 0.4)
	_check(is_equal_approx(a.left.chin, Ammo.CHEEK * 0.5), "%d rounds a gun in the chin turret" % a.left.chin)
	a.left.chin = 100.0
	_stand(HullB17.SEAT_EXIT)
	a.boxes[4][0] = Vector3(0.0, HullB17.DECK + 0.1, -7.5)
	a.boxes[4][4] = false
	await _wait(0.2)
	_check(a.take(1, 4) and not a.begin_loading(1, "chin"), "not through the deck")
	_check(a.begin_loading(1, "top"), "the top turret") if a.room("top") > 20.0 else a.set_down(1)

	# At home everything is filled up.
	a.refill()
	_check(is_equal_approx(a.left.ball, 500.0) and a.boxes[1][2] == Ammo.BOX and a.boxes[8][4], "the ground crew fills up guns and boxes")
	# And without the option nothing ever runs out.
	Ammo.limited = false
	a.left.ball = 0.0
	_check(not a.dry("ball") and a.choices(me).is_empty() and a.alarm(me) == "", "without the option nothing runs out")


func _b29() -> void:
	var a: Ammo = game.ammo
	var me: CrewMember = game.me()
	_check(a.boxes.is_empty() and a.plan.feeds.is_empty(), "no spare boxes in the B-29")
	game.ask_for_seat.rpc_id(1, "top")
	await _wait(0.4)
	me.look_yaw = PI * 0.5
	me.look_pitch = 0.6
	await _wait(3.5)
	var took := await _empty("upper_back", 90.0)
	_check(took > 70.0 and took < 80.0, "an upper turret fires for %.0f seconds" % took)
	var before: int = game.combat.rounds_fired
	await _wait(1.0)
	_trigger(false)
	_check(a.dry("upper_front") and game.combat.rounds_fired == before, "both upper turrets are empty")
	_check(a.prompt(me).contains("nobody can reload"), a.prompt(me))
	_check(not a.dry("tail") and is_equal_approx(a.left.tail, 1000.0), "the others are still full")
	a.refill()
	_check(is_equal_approx(a.left.upper_back, 1000.0), "loaded again at home")


## Nobody but the AI: the guns run low, and boxes get there.
func _ai_crew() -> void:
	var a: Ammo = game.ammo
	game.ask_for_seat.rpc_id(1, "navigator")
	await _wait(1.0)
	for turret: String in a.left:
		a.left[turret] = 0.0
	var before := a.spare()
	var since := 0.0
	var busy := 0
	var most := 0
	while since < 170.0 and a.left.values().any(func(r: float) -> bool: return r < 60.0):
		await _wait(0.5)
		since += 0.5
		busy = game.ai.minds.values().filter(func(m: CrewAI.Mind) -> bool: return m.job == CrewAI.AMMO).size()
		most = maxi(most, busy)
	print("     after %.0f s: %s, %d boxes loaded, %d rounds spare of %d" % [since, a.left, a.carried, a.spare(), before])
	_check(a.left.values().all(func(r: float) -> bool: return r >= 60.0), "every empty gun got a box in %.0f seconds" % since)
	_check(most >= 1 and most <= AmmoRunner.MOST, "%d carried at once" % most)
	for i in 240:
		await _wait(0.5)
		if a.boxes.all(func(b: Array) -> bool: return b[3] == 0) and game.ai.minds.values().all(func(m: CrewAI.Mind) -> bool: return m.job == CrewAI.NOTHING):
			break
	var empty: Array = game.hull.crew_seats.filter(func(s: String) -> bool: return not game.seats.has(s))
	print("     at the end: %s, spare %d, seats without anybody %s" % [a.left, a.spare(), empty])
	_check(empty.is_empty(), "everybody is back in a seat")
	_check(game.pilot_id != 0, "and the pilot never left")
