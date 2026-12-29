extends "res://tests/keys.gd"
## Wounds and first aid, with real keys and a second person aboard.
##   godot --headless --fixed-fps 60 --path . -- --solo --keys=wounds --fighters=0

const SAM := 99


func _hits(id: int) -> int:
	var w: Wounds = game.wounds
	var before := w.hits
	for i in 200:
		w._spared.erase(id)
		w.people.erase(id)
		w.pierce(game.crew[id].shown_position() + Vector3(-1.1, 0.9, 0.0), Vector3(1, 0, 0), 5.0)
	return w.hits - before


func _run() -> void:
	await _wait(0.5)
	var w: Wounds = game.wounds
	var me: CrewMember = game.me()
	game._apply_roster({1: "Me", SAM: "Sam"})
	var sam: CrewMember = game.crew[SAM]
	sam.place(me.shown_position() + Vector3(0, 0, 2.0) if game.hull.title == "b17" else me.shown_position() + Vector3(0, 0, -2.0))
	await _wait(0.2)

	# Bullets.
	var hits := _hits(1)
	_check(hits > 145 and hits < 192, "most bullets that cross someone wound them, %d of 200" % hits)
	w.people.clear()
	hits = w.hits
	for i in 100:
		w._spared.clear()
		w.pierce(me.shown_position() + Vector3(-1.1, 0.9, 0.7), Vector3(1, 0, 0), 5.0)
	_check(w.hits == hits, "bullets that miss everyone hurt nobody")
	w._often = 3.0
	w._spared.clear()
	for i in 10:
		w.pierce(me.shown_position() + Vector3(-1.1, 0.9, 0.0), Vector3(1, 0, 0), 5.0)
	_check(w.of(1).times == 1, "one burst wounds the same person once, however many bullets")
	w._often = 1.0

	# Bleeding, and what it does.
	w.clear()
	w.wound(1, 40.0)
	await _wait(0.2)
	var before: float = w.of(1).health
	await _wait(2.0)
	_check(w.of(1).health < before - 0.5, "a wound bleeds, %.1f to %.1f" % [before, w.of(1).health])
	var yaw := me.look_yaw
	await _wait(1.0)
	_check(me.look_yaw != yaw and w.strength(1) < 0.8, "a wounded person sways, strength %.2f" % w.strength(1))
	var at := me.shown_position()
	await _until(KEY_W, func() -> bool: return false, 1.0)
	var slow := at.distance_to(me.shown_position())
	_check(slow > 0.4 and slow < CrewMember.WALK_SPEED * 0.95, "and walks slowly, %.2f m in a second" % slow)

	# My own bandage.
	_hold(KEY_H, true)
	await _wait(2.0)
	_check(w.busy(), "holding H starts to bandage it")
	_hold(KEY_H, false)
	await _wait(0.2)
	_check(not w.busy() and w.of(1).bleed > 0.0, "letting go too soon stops")
	_hold(KEY_H, true)
	await _wait(Wounds.BY_SELF + 0.3)
	_hold(KEY_H, false)
	await _wait(0.1)
	_check(w.of(1).bleed == 0.0 and w.of(1).dressed and w.of(1).health < Wounds.WEAK_BELOW, "holding on stops the bleeding, but leaves me weak, %.0f" % w.of(1).health)

	# Passing out at the controls.
	game.ask_for_seat.rpc_id(1, "pilot")
	await _wait(0.4)
	_check(me.station == "pilot" and game.pilot_id == 1, "sits down as pilot")
	w.wound(1, 20.0)
	w.of(1).health = 1.0
	await _wait(5.0)
	_check(w.down(1), "losing too much blood ends in passing out")
	_check(me.station == "pilot" and game.pilot_id == 1, "slumped in the pilot's seat")
	at = me.shown_position()
	_hold(KEY_W, true)
	await _tap(KEY_E)
	await _wait(1.0)
	_hold(KEY_W, false)
	_check(at.distance_to(me.shown_position()) < 0.05 and me.seated, "no key does anything meanwhile")
	_check(game.flight.stick == Vector2.ZERO and absf(game.flight.shown.bank) < 0.1, "the plane holds its course")
	w.of(1).bleed = 0.0      # as if somebody had been hurt without bleeding, see deaths.gd for the rest
	await _wait(Wounds.COMES_TO - 10.0)
	_check(w.down(1), "still out after %.0f seconds" % (Wounds.COMES_TO - 5.0))
	await _wait(10.0)
	_check(not w.down(1) and w.of(1).health == Wounds.AFTER_SELF, "comes to alone, still weak")
	_check(me.seated, "still in the seat")
	await _tap(KEY_E)

	# Helping someone else.
	w.clear()
	w.wound(SAM, 45.0)
	sam.place(me.shown_position() + Vector3(0, 0, 2.2))
	await _wait(0.2)
	_hold(KEY_H, true)
	await _wait(0.5)
	_check(not w.busy(), "nobody can be treated from 2 meters away")
	_hold(KEY_H, false)
	sam.place(me.shown_position() + Vector3(0, 0, 0.9))
	await _wait(0.2)
	_check(w.prompt() == "Hold H to treat Sam", "next to Sam it says '%s'" % w.prompt())
	_hold(KEY_H, true)
	await _wait(Wounds.BY_FRIEND + 0.3)
	_hold(KEY_H, false)
	await _wait(0.1)
	_check(w.of(SAM).bleed == 0.0 and w.of(SAM).health >= Wounds.AFTER_FRIEND and sam.dressed, "holding H bandages a crewmate, better than alone")
	w.knock_out(SAM)
	await _wait(0.2)
	_check(sam.down, "a crewmate can pass out")
	_check(w.crew_list().begins_with("Sam is dying"), "and is on the list: '%s'" % w.crew_list())
	_hold(KEY_H, true)
	await _wait(Wounds.WAKING - 1.0)
	_check(sam.down, "bringing someone round takes longer")
	await _wait(1.3)
	_hold(KEY_H, false)
	await _wait(0.1)
	_check(not sam.down and w.treated == 2, "but works")

	# The worst off comes first.
	w.clear()
	game._apply_roster({1: "Me", SAM: "Sam", 98: "Joe"})
	game.crew[98].place(me.shown_position() + Vector3(0, 0, 0.3))
	sam.place(me.shown_position() + Vector3(0, 0, 0.9))
	w.wound(98, 40.0)
	w.of(98).bleed = 0.0
	w.wound(1, 5.0)
	_check(w.patient_near() == 1, "my own bleeding comes before a crewmate who is only weak")
	w.wound(SAM, 10.0)
	_check(w.patient_near() == SAM, "a bleeding crewmate comes before me")
	w.wound(98, 10.0)
	w.knock_out(SAM)
	_check(w.patient_near() == SAM, "and one who has passed out before everyone")
	game._apply_roster({1: "Me", SAM: "Sam"})

	# Someone in a seat, helped from the aisle.
	w.clear()
	game._give_seat(SAM, "pilot")
	await _wait(0.2)
	w.wound(SAM, 30.0)
	me.climb_to(game.hull.stations.pilot.exit)
	await _wait(0.2)
	_check(w.patient_near() == SAM, "a seated crewmate can be treated from the aisle")
	game.ask_for_seat.rpc_id(1, "engineer" if game.hull.stations.has("engineer") else "")
	await _wait(0.3)
	_check(not me.seated or w.patient_near() != SAM, "but not from another seat")

	# In a chair one stays, and somebody else can still use the turrets.
	game._give_seat(1, "")
	await _wait(0.2)
	for seat: String in game.hull.stations:
		if not game.hull.slumps(seat):
			continue
		w.clear()
		game._give_seat(SAM, seat)
		await _wait(0.1)
		w.knock_out(SAM)
		await _wait(0.1)
		var where: Vector3 = game.hull.stations[seat].exit
		me.climb_to(where)
		await _wait(0.15)
		_check(sam.down and sam.station == seat and game.seats.get(seat) == SAM and w.patient_near() == SAM,
			"the %s stays slumped in the seat, in reach of help" % game.hull.stations[seat].label)
		w._treat(1, SAM)
		await _wait(0.1)
		_check(not sam.down and sam.station == seat, "and works on after waking up")
	game._give_seat(SAM, "")

	# Somebody else takes the controls from a pilot who passed out.
	w.clear()
	game._give_seat(SAM, "pilot")
	await _wait(0.1)
	me.climb_to(game.hull.stations.pilot.exit)
	me.look_yaw = 0.5
	await _wait(0.1)
	await _tap(KEY_E)
	_check(sam.station == "pilot" and not me.seated, "nobody can push a healthy pilot out")
	w.knock_out(SAM)
	await _wait(0.1)
	await _tap(KEY_E)
	_check(me.station == "pilot" and game.pilot_id == 1 and sam.down and not sam.seated, "E moves an unconscious pilot aside and takes the controls, %s" % me.station)
	game._give_seat(1, "")
	await _wait(0.1)

	# Whoever falls out of a seat must not lie through a post or a wall.
	var tight: Array[String] = []
	for seat: String in game.hull.stations:
		var out: Vector3 = game.hull.stations[seat].exit
		if not game.hull.is_crawl(out) and not me.lying_room(out)[2]:
			tight.append(seat)
	_check(tight.is_empty(), "there is room on the floor beside every seat %s" % [tight])

	# Joining late, and starting over.
	w.knock_out(SAM)
	await _wait(0.1)
	var parcel: Array = bytes_to_var(var_to_bytes(w.pack()))
	w.clear()
	_check(not sam.down and w.people.is_empty(), "starting over makes everyone well")
	w.apply(parcel)
	_check(sam.down and w.down(SAM), "someone who joins late sees who is unconscious")
	game.mission.begin(false)
	_check(not sam.down and w.report() == "Unhurt", "a new flight starts with a healthy crew")
	print("KEYS ", "FAIL" if _bad else "PASS")
	get_tree().quit(1 if _bad else 0)
