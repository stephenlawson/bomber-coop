extends "res://tests/keys.gd"
## Dying, and what the dead can watch, with real keys and two people aboard.
##   godot --headless --fixed-fps 60 --path . -- --solo --keys=deaths --fighters=0

const SAM := 99
const JOE := 98


func _press(button: MouseButton) -> void:
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = button
		e.pressed = down
		Input.parse_input_event(e)
		await _wait(0.1)


func _run() -> void:
	await _wait(0.5)
	var w: Wounds = game.wounds
	var me: CrewMember = game.me()
	var s: Spectator = game.spectator
	game._apply_roster({1: "Me", SAM: "Sam", JOE: "Joe"})
	var sam: CrewMember = game.crew[SAM]
	var aside := Vector3(0, 0, 1.0 if game.hull.title == "b17" else -1.0)
	sam.place(me.shown_position() + aside)
	game.crew[JOE].place(me.shown_position() + aside * 2.0)
	await _wait(0.2)

	# Bleeding to death, unless somebody comes.
	w.knock_out(SAM)
	await _wait(0.2)
	var left := w.time_left(SAM)
	_check(sam.down and not sam.dead and left > 55 and left < 85, "somebody who passes out has %d seconds" % left)
	_check(w.crew_list().begins_with("Sam is dying, "), "which the others see: '%s'" % w.crew_list())
	await _wait(left - 4.0)
	_check(not w.dead(SAM), "still alive 4 seconds before that")
	_hold(KEY_H, true)
	await _wait(Wounds.WAKING + 0.4)
	_hold(KEY_H, false)
	await _wait(0.1)
	_check(not w.down(SAM) and w.of(SAM).bleed == 0.0, "and a friend who starts in time saves them")
	w.knock_out(SAM)
	await _wait(90.0)
	_check(w.dead(SAM) and sam.dead and sam.down, "nobody comes, so they die")
	_check(w.patient_near() == 0 and w.crew_list() == "", "the dead can't be treated")
	_check(w.report() == "1 killed", "and are in the report: %s" % w.report())

	# Burns alone knock out for a while.
	w.clear()
	_check(not sam.dead and not sam.down, "a new flight, and Sam is back")
	w.of(SAM).health = 4.0
	w.wound(SAM, 8.0, Wounds.BURNED)
	await _wait(Wounds.COMES_TO + 1.0)
	_check(not w.dead(SAM) and not w.down(SAM), "somebody who only has burns comes to alone")
	var burns := 0
	while not w.dead(SAM) and burns < 40:
		w.wound(SAM, 8.0, Wounds.BURNED)
		burns += 1
	_check(burns > 8 and burns < 14, "but staying in a fire kills, after %d burns" % burns)

	# Too many hits.
	w.clear()
	var shots := 0
	while not w.dead(JOE) and shots < 2000:
		shots += 1
		w._spared.clear()
		w.pierce(game.crew[JOE].shown_position() + Vector3(-1.1, 0.9, 0.0), Vector3(1, 0, 0), 30.0)
	_check(w.dead(JOE) and w.hits >= 3 and w.hits < 7, "%d hits kill" % w.hits)

	# My own death.
	w.clear()
	w.wound(1, 200.0)
	await _wait(1.0)
	_check(w.dead(1) and not s.on(), "a moment of darkness first")
	await _wait(2.0)
	_check(s.on() and s.watching == SAM and sam.watched, "then I see what the closest one sees")
	_check(game._camera.position.distance_to(sam.eye_transform().origin) < 0.05, "through their eyes")
	await _press(MOUSE_BUTTON_LEFT)
	_check(s.watching == JOE and not sam.watched, "a click shows the next one")
	await _press(MOUSE_BUTTON_LEFT)
	_check(s.watching == 0, "and after the last the plane from outside")
	await _press(MOUSE_BUTTON_RIGHT)
	_check(s.watching == JOE, "the other button goes back")
	await _tap(KEY_SPACE)
	var from: Vector3 = game._camera.position
	_check(s.watching == 0 and from.length() > 15.0, "Space goes outside, %.0f m away" % from.length())
	_hold(KEY_W, true)
	await _wait(1.0)
	_check(game._camera.position.distance_to(from) > 5.0 and game._camera.position.length() < from.length(), "W flies towards the plane")
	_hold(KEY_SHIFT, true)
	var inside := 0
	for i in 40:
		await _wait(0.1)
		if game.hull.is_within(game._camera.position):
			inside += 1
	_hold(KEY_SHIFT, false)
	_check(inside == 0, "but never into it")
	_hold(KEY_W, false)
	_hold(KEY_S, true)
	_hold(KEY_SHIFT, true)
	await _wait(12.0)
	_hold(KEY_S, false)
	_hold(KEY_SHIFT, false)
	_check(game._camera.position.length() <= Spectator.FURTHEST + 1.0, "nor out of sight, %.0f m" % game._camera.position.length())
	var seats: Dictionary = game.seats.duplicate()
	await _tap(KEY_C)
	await _tap(KEY_1)
	await _tap(KEY_E)
	_check(game.seats == seats and not game._list_open, "the dead take nobody's seat")
	await _tap(KEY_SPACE)
	var seen := s.watching
	w.wound(seen, 200.0)
	await _wait(0.2)
	_check(seen != 0 and s.watching != seen and s.watching != 0, "when the one I watch dies I see the next")
	w.wound(s.watching, 200.0)
	await _wait(0.2)
	_check(s.watching == 0 and w.living().is_empty(), "and with nobody left, the plane")
	await _wait(Wounds.REPLACED)
	_check(not w.dead(1) and not s.on() and game._camera.position.distance_to(me.eye_transform().origin) < 0.05, "in free flight a new crewman steps in")

	# Joining late.
	w.wound(SAM, 200.0)
	await _wait(0.1)
	var parcel: Array = bytes_to_var(var_to_bytes(w.pack()))
	w.clear()
	w.apply(parcel)
	_check(sam.dead and w.dead(SAM), "someone who joins late sees who is dead")

	# On a mission nobody comes back, and it ends with the last of the crew.
	w.clear()
	game._apply_roster({1: "Me", SAM: "Sam"})
	game.mission.begin(true)
	game.mission.step = Mission.OUTBOUND
	w.wound(SAM, 200.0)
	await _wait(Wounds.REPLACED + 5.0)
	_check(w.dead(SAM) and game.mission.step == Mission.OUTBOUND, "on a mission the dead stay dead, and it goes on")
	w.wound(1, 200.0)
	await _wait(0.2)
	_check(game.mission.step == Mission.OVER and game.mission.result.lines.any(func(line: Array) -> bool: return line[1] == "2 killed") and not game.mission.result.won, "until nobody is left: %s" % game.mission.result.get("verdict", ""))
	print("KEYS ", "FAIL" if _bad else "PASS")
	get_tree().quit(1 if _bad else 0)
