extends "res://tests/keys.gd"
## The pistol, with real keys and two people aboard.
##   godot --headless --fixed-fps 60 --path . -- --solo --keys=pistol --fighters=0

const SAM := 99


func _press(button: MouseButton) -> void:
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = button
		e.pressed = down
		Input.parse_input_event(e)
		await _wait(0.1)


func _tap(key: Key) -> void:
	_hold(key, true)
	await _wait(0.05)
	_hold(key, false)
	await _wait(0.05)


func _look(way: Vector3) -> void:
	var me: CrewMember = game.me()
	me.look_yaw = atan2(-way.x, -way.z)
	me.look_pitch = asin(way.normalized().y)


func _run() -> void:
	await _wait(0.5)
	var me: CrewMember = game.me()
	var w: Wounds = game.wounds
	var c: Combat = game.combat
	var a: Sidearm = game.sidearm
	game._apply_roster({1: "Me", SAM: "Sam"})
	var sam: CrewMember = game.crew[SAM]
	sam.puppet = true
	var aside := Vector3(0, 0, 2.0 if game.hull.title == "b17" else -2.0)
	sam.place(me.shown_position() + aside)
	await _wait(0.3)

	# Drawing it.
	_look(Vector3(1, 0.05, 0))
	await _press(MOUSE_BUTTON_LEFT)
	_check(a.fired == 0, "nothing happens with the pistol in its holster")
	await _tap(KEY_1)
	await _wait(0.5)
	_check(a.drawn and me.armed and a.loaded == 7 and a.magazines == [7, 7], "1 draws it, with 7 rounds and two magazines more")

	# Through the wall.
	var holes := c.struck().size()
	await _press(MOUSE_BUTTON_LEFT)
	await _wait(0.1)
	var last: Vector3 = c.struck()[-1] if c.struck().size() > holes else Vector3.ZERO
	_check(a.fired == 1 and a.loaded == 6 and c.struck().size() == holes + 1, "a round through the wall leaves a hole")
	_check(last.x > 0.5 and absf(last.z - me.shown_position().z) < 0.6 and not game.hull.is_within(last * Vector3(1.05, 1, 1)), "right where I aimed, at %s" % last)
	_check(c.own_hits >= 1, "and that counts as damage to our own plane")

	# Seven, and then a new magazine.
	for i in 6:
		await _press(MOUSE_BUTTON_LEFT)
	_check(a.fired == 7 and a.loaded == 0, "seven shots and it is empty")
	await _press(MOUSE_BUTTON_LEFT)
	_check(a.fired == 7 and a._reload > 0.0, "the next pull only clicks, and I reload")
	await _press(MOUSE_BUTTON_LEFT)
	await _wait(Sidearm.RELOAD)
	_check(a.fired == 7 and a.loaded == 7 and a.magazines == [7], "with the next magazine, and not firing meanwhile")
	await _press(MOUSE_BUTTON_LEFT)
	await _tap(KEY_R)
	await _wait(Sidearm.RELOAD + 0.2)
	_check(a.loaded == 7 and a.magazines == [6], "R keeps what is left in the old one")
	a.loaded = 0
	await _tap(KEY_R)
	await _wait(Sidearm.RELOAD + 0.2)
	_check(a.loaded == 6 and a.magazines.is_empty(), "and that goes back in last")

	# A crewmate.
	c.reset()
	a.clear()
	await _tap(KEY_1)
	await _wait(0.5)
	var chest := sam.shown_position() + Vector3(0, 1.05, 0)
	holes = c.struck().size()
	w.hits = 0
	_look(chest - me.eye_transform().origin)
	await _press(MOUSE_BUTTON_LEFT)
	await _wait(0.1)
	_check(w.hits == 1 and w.of(SAM).bleed > 0.0 and not w.down(SAM), "a round into Sam wounds, %d health left" % w.of(SAM).health)
	_check(c.struck().size() == holes, "and stays in Sam")
	_look(chest - me.eye_transform().origin)
	await _press(MOUSE_BUTTON_LEFT)
	_look(chest - me.eye_transform().origin)
	await _press(MOUSE_BUTTON_LEFT)
	_check(w.down(SAM), "two or three knock Sam out")
	w.clear()
	_look(w._spine(sam)[1] + Vector3(0, 0.02, 0) - me.eye_transform().origin)
	await _press(MOUSE_BUTTON_LEFT)
	await _wait(0.1)
	_check(w.dead(SAM) and sam.dead, "one in the head kills")
	_check(a.fired == 4, "four rounds for that")
	w.clear()

	# How others see it: the barrel follows the eyes.
	var figure := CrewAvatar.new()
	game.add_child(figure)
	figure.armed = true
	for pitch: float in [-0.6, 0.0, 0.6]:
		for turn: float in [-0.4, 0.0, 0.8]:
			figure.animate(turn, pitch, 0.0, false, false, 0.0, 0.1)
			await _wait(0.05)
			var way := -figure.pistol.global_basis.z.normalized()
			var wanted := Vector3(-sin(turn) * cos(pitch), sin(pitch), -cos(turn) * cos(pitch))
			var off := rad_to_deg(way.angle_to(wanted))
			_check(off < 14.0, "an airman looking %.1f, %.1f points it %.0f degrees from there" % [turn, pitch, off])
	figure.queue_free()

	# When it isn't possible.
	a.clear()
	await _tap(KEY_1)
	game.fires.held[1] = 0
	await _wait(0.1)
	_check(not a.drawn, "with an extinguisher in hand it goes away")
	await _tap(KEY_1)
	_check(not a.drawn, "and stays there")
	game.fires.held.erase(1)
	await _wait(0.1)
	await _tap(KEY_1)
	w.knock_out(1)
	await _wait(0.1)
	_check(not a.drawn and not me.armed, "nobody who has passed out holds one")
	w.clear()
	await _tap(KEY_1)
	var used: int = a._used.get(1, 0)
	for i in 40:
		a._take(1, me.eye_transform().origin, Vector3.RIGHT, 0, false, Vector3.ZERO, Vector3.INF, "", Vector3.ZERO)
	_check(used == 0 and a._used[1] == 21, "the host counts 21 rounds and no more")
	var before: float = w.of(SAM).health
	a._used.clear()
	a._take(1, me.eye_transform().origin + Vector3(0, 0, 9), Vector3.RIGHT, SAM, true, sam.shown_position(), Vector3.INF, "", Vector3.ZERO)
	a._take(1, me.eye_transform().origin, Vector3.RIGHT, SAM, true, sam.shown_position() + Vector3(0, 0, 9), Vector3.INF, "", Vector3.ZERO)
	a._take(77, me.eye_transform().origin, Vector3.RIGHT, SAM, true, sam.shown_position(), Vector3.INF, "", Vector3.ZERO)
	_check(w.of(SAM).health == before, "and believes no shots from the wrong place")

	# A fighter: from a window, a few hits do next to nothing, but the last one counts.
	a.clear()
	var f := c._add_fighter(500)
	f.set_physics_process(false)
	f.set_process(false)
	var out := {}
	var way_out := Vector3.ZERO
	for i in 32:
		way_out = Vector3(cos(TAU * i / 32.0), 0.15, sin(TAU * i / 32.0)).normalized()
		out = a.trace(1, me.eye_transform().origin, way_out)
		if out.has("sky") and not out.has("part"):
			break
	_check(out.has("sky"), "there is a way out past the wings")
	_check(f.health > 90.0, "a fighter starts whole")
	var full := f.health
	for i in 3:
		c._stopped(f.shown_at - Vector3(0, 0, 6), f.shown_at + Vector3(0, 0, 6), Shots.SIDEARM, 1)
	await _wait(0.1)
	_check(f.visible == false or f.health > full - 6.0, "three rounds into a fighter: %.1f of %.0f left" % [f.health, full])
	f.visible = true
	f.health = 1.0
	c.graze(500)
	c._struck(1, 500, 1, Sidearm.SCRATCH)
	_check(f.phase == Fighter.DOWN and c.kills.get(1, 0) == 1, "but one that is nearly finished goes down, and it is mine")

	# The wing, an engine and the controls.
	c.reset()
	c.shot_from_inside(1, "left wing", Vector3(-6, 0, -3))
	c.shot_from_inside(1, "engine1", Vector3(-4, 0, -5))
	c.shot_from_inside(1, "body", Vector3(0.9, 0.3, 4))
	var torn: Array = Array(c.damage.torn)
	_check(torn[0] > 0.0 and torn[0] < 0.02 and torn.max() < 0.02 and c.engines[1] < 1.0 and c.engines[1] > 0.95, "rounds into our wing, engine and cables do a little harm: %s, engine %.2f" % [torn, c.engines[1]])
	print("KEYS ", "FAIL" if _bad else "PASS")
	get_tree().quit(1 if _bad else 0)
