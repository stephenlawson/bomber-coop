extends "res://tests/keys.gd"
## Fires on board, with real keys: fetch an extinguisher, spray, hang it back.
##   godot --headless --fixed-fps 60 --path . -- --solo --keys=fires --fighters=0 [--plane=b17]

const SAM := 99


## Looks at a place the way a mouse would.
func _face(at: Vector3) -> void:
	var me: CrewMember = game.me()
	var way: Vector3 = at - game.fires.eyes(1)
	me.look_yaw = atan2(-way.x, -way.z)
	me.look_pitch = atan2(way.y, Vector2(way.x, way.z).length())


## Where somebody on the aisle could put this fire out, or Vector3.INF.
func _place_for(spot: int) -> Vector3:
	var f: Fires = game.fires
	var me: CrewMember = game.me()
	var goal: Vector3 = f.plan.spots[spot].at + Vector3(0, 0.1, 0)
	var helper := FireFighter.new(game.ai)
	for away: float in [1.5, 1.8, 1.2, 2.0, 1.0, 0.8]:
		for side: float in [-1.0, 1.0]:
			var stand := helper._on_aisle(goal + Vector3(0, 0, away * side))
			me.climb_to(stand)
			_face(goal)
			await _wait(0.05)
			if absf(stand.y - goal.y) < 1.2 and f.reaches(1, spot):
				return stand
	return Vector3.INF


func _run() -> void:
	await _wait(0.5)
	var f: Fires = game.fires
	var w: Wounds = game.wounds
	var me: CrewMember = game.me()
	var hull: Hull = game.hull
	var helper := FireFighter.new(game.ai)

	# The plan itself.
	var bad: Array[String] = []
	for i in f.plan.spots.size():
		f.clear()
		f._begin(i, Fires.STARTED)
		f.burning[i] = 1.0
		if await _place_for(i) == Vector3.INF:
			bad.append("spot %d cannot be sprayed" % i)
		f.burning[i] = 0.03
		if not f.reaches(1, i):
			bad.append("the last of spot %d is out of reach" % i)
	f.clear()
	for i in f.plan.tools.size():
		me.climb_to(helper.stand_by(i))
		await _wait(0.05)
		if not f.in_reach(1, i):
			bad.append("extinguisher %d is out of reach" % i)
	game.ask_for_seat.rpc_id(1, "pilot")
	await _wait(0.3)
	for i in f.plan.spots.size():
		if f.is_in(me.shown_position(), i, 1.0):
			bad.append("spot %d burns the pilot" % i)
	game.ask_for_seat.rpc_id(1, "")
	await _wait(0.2)
	_check(bad.is_empty(), "every fire can be got at, and every extinguisher taken: %s" % [bad])
	for z: float in [-30.0, -5.0, -3.0, 6.0, 20.0]:
		_check(f.plan.nearest(Vector3(0, 0, z), []) >= 0, "a hit at %.0f m has somewhere to burn" % z)

	# How often they start.
	seed(7)
	for i in 6000:
		f._quiet = 0.0
		f.struck(Vector3(0, 0, randf_range(-12.0, 9.0)))
		if f.burning.size() > Fires.MOST:
			break
	_check(f.burning.size() == Fires.MOST and f.started == Fires.MOST, "never more than %d at once" % f.burning.size())
	f.clear()

	# Left alone it grows, hurts whoever is in it, tears at the cables and spreads.
	var spot := f.plan.nearest(f.plan.tools[1].at, [])
	f._begin(spot, Fires.STARTED)
	me.climb_to(helper.stand_by(1))
	await _wait(Fires.GROWS * 0.5)
	_check(f.burning[spot] > 0.45 and f.burning[spot] < 0.70, "after %.0f s it is half grown, %.2f" % [Fires.GROWS * 0.5, f.burning[spot]])
	_check(w.of(1).health == 100.0, "at arm's length from the wall nobody gets burned")
	me.place(f.plan.spots[spot].at as Vector3)
	await _wait(4.5)
	_check(w.of(1).health < 100.0 and w.of(1).bleed == 0.0, "standing in it hurts, %.0f left after 4.5 s" % w.of(1).health)
	w.clear()
	me.climb_to(helper.stand_by(0))
	await _wait(Fires.GROWS * 0.5)
	_check(f.burning[spot] == 1.0 and f.burning.size() == 1, "then it is a full blaze")
	var torn: float = game.combat.damage.torn[2]
	_check(torn > 0.0 and torn < 0.2, "which has begun on the control cables, %.2f" % torn)
	await _wait(Fires.SPREADS)
	_check(f.burning.size() == 2, "and it spreads")
	await _wait(60.0)
	torn = game.combat.damage.torn[2]
	_check(torn < Fires.WORST and not game.mission.step == Mission.OVER, "two minutes alone do not bring the plane down, cables %.2f" % torn)

	# Fetch one from the wall and put it out.
	f.clear()
	game.combat.reset()
	w.clear()
	f._begin(spot, Fires.STARTED)
	f.burning[spot] = 0.5
	var stand := helper.stand_by(1)
	me.climb_to(stand)
	_face(f.plan.tools[1].at)
	await _wait(0.8)         # until the eyes have caught up
	_check(game.choice(me).get("tool", -1) == 1, "E offers the extinguisher: %s" % game.choice(me).get("label", "nothing"))
	_check(f.alarm(me).contains("fire in %s" % f.area_of(spot)) or f.alarm(me).contains("Fire in"), "the alarm says '%s'" % f.alarm(me).strip_edges().replace("\n", " / "))
	await _tap(KEY_E)
	_check(f.held.get(1, -1) == 1 and me.carrying, "E takes it")
	stand = await _place_for(spot)
	_face(f.plan.spots[spot].at + Vector3(0, 0.1, 0))
	_check(f.prompt(me).begins_with("Extinguisher"), "the screen shows what is left: %s" % f.prompt(me))
	me.look_yaw += PI
	_trigger(true)
	await _wait(1.0)
	_check(f.burning.get(spot, 0.0) >= 0.5 and f.charge[1] < 0.97, "spraying the other way only wastes it")
	_face(f.plan.spots[spot].at + Vector3(0, 0.1, 0))
	var gone := 0.0
	while f.burning.has(spot) and gone < 12.0:
		await get_tree().physics_frame
		gone += get_physics_process_delta_time()
	_trigger(false)
	_check(gone > 2.5 and gone < 6.5 and f.put_out == 1, "spraying puts a half grown one out in %.1f s" % gone)
	f._begin(spot, Fires.STARTED)
	f.burning[spot] = 1.0
	f.charge[1] = 1.0
	_trigger(true)
	gone = 0.0
	while f.burning.has(spot) and gone < 15.0:
		await get_tree().physics_frame
		gone += get_physics_process_delta_time()
	_trigger(false)
	_check(gone > 4.0 and gone < 8.0, "a full blaze takes %.1f s" % gone)

	# The spray needs a room to be seen in, also where nothing can burn.
	var nowhere := []
	for z in range(-12, 13):
		for crawls: bool in [false, true]:
			var spray := f.plan.room(Vector3(0, 0.4, z), crawls)
			if z < spray.from - 0.15 or z > spray.to + 0.15 or spray.roof < 0.4:
				nowhere.append([z, crawls])
	_check(nowhere.is_empty(), "the spray shows in every part of the plane: %s" % [nowhere])

	# Hanging it back, running dry, sitting down with it.
	f.charge[1] = 0.02
	_trigger(true)
	await _wait(1.0)
	_trigger(false)
	_check(f.charge[1] == 0.0 and f.prompt(me).contains("empty"), "it runs dry: '%s'" % f.prompt(me))
	me.climb_to(helper.stand_by(1))
	_face(f.plan.tools[1].at)
	await _wait(0.8)         # until the eyes have caught up
	await _tap(KEY_E)
	_check(f.held.is_empty() and f.holder(1) == 0, "E at the bracket hangs it back")
	await _wait(Fires.REFILLS + 0.5)
	_check(f.charge[1] == 1.0, "and there it fills up again")
	await _tap(KEY_E)
	_check(f.held.has(1), "takes it once more")
	me.climb_to(helper.stand_by(0))
	f.take(1, 0)
	_check(f.held[1] == 1, "nobody carries two")
	game.ask_for_seat.rpc_id(1, "left")
	await _wait(0.3)
	_check(me.station == "left" and f.held.is_empty() and not me.carrying, "sitting down puts it back")
	_trigger(true)
	await _wait(0.3)
	_check(not f.sprays(1), "and a gun fires as before")
	_trigger(false)
	await _tap(KEY_E)

	# Passing out, and helping somebody with full hands.
	game._apply_roster({1: "Me", SAM: "Sam"})
	me.climb_to(helper.stand_by(1))
	await _wait(0.2)
	f.take(1, 1)
	game.crew[SAM].place(me.shown_position() + Vector3(0, 0, 0.6))
	w.wound(SAM, 40.0)
	_hold(KEY_H, true)
	await _wait(Wounds.BY_FRIEND + 0.5)
	_hold(KEY_H, false)
	await _wait(0.1)
	_check(w.of(SAM).bleed == 0.0 and f.held.has(1), "somebody who carries one can still bandage a crewmate")
	w.knock_out(1)
	await _wait(0.2)
	_check(f.held.is_empty(), "passing out lets go of it")
	w.clear()
	f.held[SAM] = 0
	game._apply_roster({1: "Me"})
	await _wait(0.2)
	_check(f.held.is_empty(), "and so does leaving")

	# Joining late, and starting over.
	f._begin(spot, Fires.STARTED)
	f.take(1, 1)
	var parcel: Array = bytes_to_var(var_to_bytes(f.pack()))
	f.clear()
	f.apply(parcel)
	_check(f.burning.has(spot) and f.held.get(1, -1) == 1, "someone who joins late sees the fire and who has the extinguisher")
	game.mission.begin(false)
	_check(f.burning.is_empty() and f.held.is_empty() and f.report() == "None", "a new flight starts without fires")
	print("KEYS ", "FAIL" if _bad else "PASS")
	get_tree().quit(1 if _bad else 0)
