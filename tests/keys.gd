extends Node
## Presses real keys to check a person can walk to the seat, fly and get up.
##   godot --headless --path . -- --solo --keys [--plane=b17]
##   ... --keys=seats --plane=b17    walks to every gun in the B-17 and works it
##   ... --ai --keys=crew             takes seats from the AI crew, at the seat and from the list
##   ... --ai --keys=turrets          who gets which of the B-29's turrets, and Q to pick one
##   ... --plane=b17 --keys=own      the hand guns can hit our own wings, engines and tail
##   ... --keys=tracers --fighters=0 swings every gun while firing, and measures the tracers

var game: Node
var _bad := 0


func _ready() -> void:
	_run.call_deferred()


func _hold(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = down
	Input.parse_input_event(event)


func _trigger(down: bool) -> void:
	var button := InputEventMouseButton.new()
	button.button_index = MOUSE_BUTTON_LEFT
	button.pressed = down
	Input.parse_input_event(button)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _check(good: bool, what: String) -> void:
	print("PASS  " if good else "FAIL  ", what)
	if not good:
		_bad += 1


func _tap(code: Key) -> void:
	_hold(code, true)
	_hold(code, false)
	await _wait(0.3)


## Holds a key until something is true. Gives up after a while.
func _until(code: Key, done: Callable, limit: float) -> bool:
	var left := limit
	_hold(code, true)
	while not done.call() and left > 0.0:
		await get_tree().physics_frame
		left -= get_physics_process_delta_time()
	_hold(code, false)
	await _wait(0.2)
	return done.call()


## The B-29's turrets go round the crew like in the real one.
func _turrets() -> void:
	await _wait(0.5)
	var me: CrewMember = game.me()
	var hull: Hull = game.hull
	var all := ["bombardier", "top", "left", "right", "tail"]
	# As in the diagram in the maintenance manual.
	_check(hull.who_aims(all) == {"lower_front": "bombardier", "upper_front": "bombardier", "lower_back": "left", "tail": "tail", "upper_back": "top"},
		"with nobody busy, everyone has their own: %s" % hull.who_aims(all))
	_check(hull.who_aims(all, ["top"]).upper_front == "top", "the top gunner gets the front top turret while the bombardier is not busy")
	_check(hull.who_aims(all, ["top", "bombardier"]).upper_front == "bombardier", "the bombardier has first call on it")
	_check(hull.who_aims(all, ["top"], {}, ["bombardier"]).upper_front == "bombardier", "even with only a fighter in the sight")
	_check(hull.who_aims(all, ["top"], {}, ["bombardier"], {"bombardier": Vector2(0, -0.4), "top": Vector2(PI, 0.4)}).upper_front == "top", "but not while looking down, where it cannot shoot")
	_check(hull.who_aims(all, [], {"top": 2}).upper_front == "top", "with nobody busy, a gunner who picked just that one has it")
	_check(hull.who_aims(all, ["left"]).tail == "left" and hull.who_aims(all, ["left", "tail"]).tail == "tail", "a blister gets the tail guns while the tail gunner is not busy")
	_check(hull.who_aims(all, ["left"]).lower_front == "left" and hull.who_aims(all, ["left", "bombardier"]).lower_front == "bombardier", "and the front belly turret after the bombardier")
	_check(hull.who_aims(all, ["left", "right"]).lower_back == "left" and hull.who_aims(all, ["left", "right"]).lower_front == "right", "between the blisters the switches decide")
	_check(hull.who_aims(all, ["right"]).lower_back == "right", "the other blister gets it while the first is not busy")
	_check(hull.who_aims(["top", "left", "right"]).lower_front == "right" and hull.who_aims(["top", "left", "right"]).tail == "left", "the blisters cover for an empty nose and tail")
	_check(not hull.who_aims(["top"]).has("tail") and not hull.who_aims(["bombardier", "left"]).has("upper_back"), "nobody else can use the tail guns or the rear top turret")
	# The switch box, from the seat and on foot.
	await _tap(KEY_T)
	_check(hull.first.lower_back == "left", "T does nothing on your feet")
	game.ask_for_seat.rpc_id(1, "right")
	await _wait(0.5)
	_check(hull.first.values() == ["right", "right", "right"], "an AI gunner leaves first call to a person at the other blister")
	hull.first = {"lower_front": "right", "lower_back": "left", "tail": "left"}
	_check(game.switches.help(me).contains("take first call on the rear belly turret"), "the keys say so: %s" % game.switches.help(me))
	await _tap(KEY_T)
	_check(hull.first.lower_back == "right" and hull.who_aims(all, ["left", "right"]).lower_back == "right", "T in the right blister takes the rear belly turret")
	_check(game.switches.help(me).contains("give up first call on the rear"), "and it says so: %s" % game._guns(me).strip_edges())
	me.pick = 3
	await _tap(KEY_T)
	_check(hull.first.tail == "right" and hull.first.lower_back == "right", "with the tail guns picked, T throws their switch")
	me.pick = 0
	await _tap(KEY_E)
	me.climb_to(Vector3(0.0, HullB29.AFT + 0.03, 2.75))
	await _wait(0.4)
	for turret: String in hull.first.keys():
		var was: String = hull.first[turret]
		var way: Vector3 = hull.switch_at(turret) - me.eye_transform().origin
		me.look_yaw = atan2(-way.x, -way.z)
		me.look_pitch = atan2(way.y, Vector2(way.x, way.z).length())
		await _tap(KEY_E)
		_check(hull.first[turret] != was, "looking at the switch for the %s and E throws it" % hull.turrets[turret].name)
	hull.first = {"lower_front": "right", "lower_back": "left", "tail": "left"}
	await _tap(KEY_Q)
	_check(me.pick == 0, "Q does nothing on your feet")
	await _tap(KEY_C)
	await _tap((KEY_1 + hull.stations.keys().find("top")) as Key)
	_check(me.station == "top", "sit as top gunner")
	var said: Array[String] = []
	var card := PlaneCard.new()       # the outline in the corner
	card.game = game
	card.me = me
	var lit: Array[String] = []
	for i in 3:
		said.append(game._guns(me).strip_edges())
		var shown := card.turrets()
		lit.append(" ".join(shown.keys().filter(func(key: String) -> bool: return shown[key] == "mine")))
		await _tap(KEY_Q)
	_check(me.pick == 0 and said[1].contains("rear top turret only") and said[2].contains("front top turret") and not said[2].contains("rear"), "Q goes round: %s" % " / ".join(said))
	_check(lit[0].contains("upper_back") and lit[1] == "upper_back" and lit[2] == "upper_front", "and the outline of the plane lights up the same ones: %s" % " / ".join(lit))
	_check(card.turrets().get("tail") == "other" and PlaneCard.state({"dead": false, "down": false, "bleed": 0.0}) == PlaneCard.GOOD and PlaneCard.state({"dead": false, "down": true, "bleed": 0.0}) == PlaneCard.DYING
		and PlaneCard.state({"dead": true, "down": true, "bleed": 1.0}) == PlaneCard.GONE, "the tail guns are not this gunner's, and people are good, dying or dead")
	card.free()
	await _tap(KEY_H)
	_check(Prefs.of("plane_card"), "H, for bandages, leaves the outline alone")
	await _tap(KEY_P)
	_check(not Prefs.of("plane_card"), "P puts it away")
	await _tap(KEY_P)
	_check(Prefs.of("plane_card"), "and brings it back")
	await _tap(KEY_Q)
	me.look_yaw = PI - 0.9
	me.look_pitch = 0.5
	await _wait(1.0)
	_check(game.combat.aims.get("upper_back") == "top" and game.combat.aims.get("upper_front") != "top", "picking the rear one lets go of the front one")
	_check(absf(angle_difference(hull._aimed("upper_back").x, PI - 0.9)) < 0.1, "and the rear one follows my eyes")
	# What the others are told.
	var twin := CrewMember.new()
	game.add_child(twin)
	twin.setup(77, "Twin", false, hull)
	twin.set_station("top")
	for state: Array in [[true, false, 2], [false, true, 0], [true, true, 4], [false, false, 1]]:
		me.firing = state[0]
		me.ducked = state[1]
		me.pick = state[2]
		var data := me.pack()
		me.firing = false
		me.ducked = false
		twin._buffer.clear()
		twin.receive_update(data, Net.now() - 1.0)
		twin.receive_update(data, Net.now())
		await _wait(0.1)
		twin.update_shown(0.016)
		_check([twin.firing, twin.ducked, twin.pick] == state, "others see trigger %s, head down %s, turret %d" % state)
	twin.queue_free()
	me.pick = 1
	await _tap(KEY_E)
	_check(me.pick == 0, "getting up lets go of the choice")
	print("KEYS ", "FAIL" if _bad else "PASS")
	get_tree().quit(1 if _bad else 0)


## Nothing keeps the B-17's side guns off their own plane.
func _own_plane() -> void:
	await _wait(0.5)
	var me: CrewMember = game.me()
	var hull: Hull = game.hull
	var c: Combat = game.combat
	for station: String in ["left", "right"]:
		game.ask_for_seat.rpc_id(1, station)
		await _wait(0.4)
		var seat: Dictionary = hull.stations[station]
		var gun: Vector3 = hull.turrets[station + "_gun"].at
		# What the gunner can reach of our own plane, and where.
		var found := {}
		var open := 0
		for i in 40:
			for k in 30:
				me.look_yaw = seat.face + lerpf(-seat.turns, seat.turns, i / 39.0)
				me.look_pitch = lerpf(seat.down, seat.up, k / 29.0)
				var asked := Vector2(me.look_yaw, me.look_pitch)
				me.limit_look()
				if Vector2(angle_difference(me.look_yaw, asked.x), me.look_pitch - asked.y).length() > 0.001:
					continue
				var way := -Basis.from_euler(Vector3(asked.y, asked.x, 0)).z
				var struck := hull.own_hit(gun + way * 1.02, gun + way * 45.0)
				if struck.is_empty():
					open += 1
				else:
					found.get_or_add(struck.part, []).append(asked)
		var sizes := {}
		for part: String in found:
			sizes[part] = found[part].size()
		print("      ", station, " reaches ", sizes, " and open sky ", open)
		var wing := station + " wing"
		_check(found.has(wing) and found.has("tail"), "%s: the gun swings onto the wing and the tail" % station)
		_check(found.keys().any(func(p: String) -> bool: return p.begins_with("engine")), "%s: and onto an engine" % station)
		_check(not found.has("body"), "%s: but not back into the cabin" % station)
		for part: String in found:
			var spot: Vector2 = found[part][found[part].size() / 2]
			me.look_yaw = spot.x
			me.look_pitch = spot.y
			await _wait(0.2)
			_check(not hull.may_point(station, spot), "%s: an AI gunner would hold fire at the %s" % [station, part])
			var before := [c.damage.torn.duplicate(), c.engines.duplicate(), c.own_hits]
			_trigger(true)
			await _wait(0.8)
			_trigger(false)
			await _wait(0.1)
			var hurt: float = before[1][int(part.trim_prefix("engine"))] - c.engines[int(part.trim_prefix("engine"))] if part.begins_with("engine") else 0.0
			if part in Damage.SURFACES:
				hurt = c.damage.torn[Damage.SURFACES.find(part)] - before[0][Damage.SURFACES.find(part)]
			_check(hurt > 0.03 and c.own_hits > before[2] + 1, "%s: shooting the %s hurts it by %.0f%% with %d rounds" % [station, part, hurt * 100.0, c.own_hits - before[2]])
		me.look_yaw = seat.face
		me.look_pitch = 0.3
		await _wait(0.2)
		var clean := c.own_hits
		_trigger(true)
		await _wait(0.8)
		_trigger(false)
		_check(c.own_hits == clean, "%s: straight out of the window hits nothing of ours" % station)
		game.ask_for_seat.rpc_id(1, "")
		await _wait(0.3)
	c._shot_self(me.get_multiplayer_authority(), "left wing", Vector3.ZERO)
	var total := c.own_hits
	c._shot_self(1, "left wing", Vector3(-5, 0, -4))
	_check(c.own_hits == total, "someone who is not at a loose gun cannot report such a hit")
	# How a torn plane flies.
	var s := FlightState.new()
	s.altitude = 2000.0
	s.speed = 85.0
	s.throttle = 0.9
	var whole := s.copy()
	for i in 600:
		FlightModel.step(s, Vector2.ZERO, 0.0, 1.0 / 60.0, PackedFloat32Array(), PackedFloat32Array(), 0.0, 0.0, Vector3(1, 0, 0))
		FlightModel.step(whole, Vector2.ZERO, 0.0, 1.0 / 60.0)
	_check(s.bank < deg_to_rad(-2.0) and s.speed < whole.speed - 1.5 and absf(whole.bank) < 0.001, "a torn left wing drops %.1f degrees and costs %.0f mph" % [rad_to_deg(-s.bank), (whole.speed - s.speed) * 2.237])
	print("KEYS ", "FAIL" if _bad else "PASS")
	get_tree().quit(1 if _bad else 0)


## Taking over from the AI crew.
func _swap_seats() -> void:
	await _wait(0.5)
	var me: CrewMember = game.me()
	var pilot: int = game.pilot_id
	var stations: Array = game.hull.stations.keys()
	await _tap(KEY_6)
	_check(not me.seated, "numbers do nothing while the list is closed")
	await _tap(KEY_C)
	_check(game._list_open and game._crew_table().contains("(AI)"), "C opens the crew list")
	await _tap(KEY_1)
	_check(me.station == "pilot" and game.pilot_id == 1 and not game._list_open, "1 takes the controls and closes it")
	_check(not game.crew[pilot].seated, "the AI pilot gets up")
	_hold(KEY_D, true)
	await _wait(2.0)
	_hold(KEY_D, false)
	_check(game.flight.shown.bank > deg_to_rad(8.0), "and I fly, banked %.0f degrees" % rad_to_deg(game.flight.shown.bank))
	await _tap(KEY_C)
	var number := stations.find("tail")
	var tail: int = game.seats["tail"]
	await _tap((KEY_1 + number) as Key)
	_check(me.station == "tail" and game.pilot_id == tail, "%d changes places with the tail gunner, who flies now" % (number + 1))
	await _wait(6.0)
	_check(absf(game.flight.shown.bank) < 0.1, "and brings the plane level, %.0f degrees" % rad_to_deg(game.flight.shown.bank))
	await _tap(KEY_E)
	_check(not me.seated, "E gets up")
	var left: int = game.seats.get("left", 0)
	me.climb_to(game.hull.stations.left.exit)
	await _wait(0.4)
	_look_at(me, game.hull.stations.left.get("spot", game.hull.stations.left.seat + Vector3(0, 0.8, 0)))
	await _wait(0.1)
	_check(str(game.choice(me).get("label", "")).begins_with("Take over as left"), "beside the left gunner it offers: %s" % game.choice(me).get("label", "nothing"))
	await _tap(KEY_E)
	_check(left < 0 and me.station == "left" and game.crew[left].station != "left", "E takes the gun from them")
	print("KEYS ", "FAIL" if _bad else "PASS")
	get_tree().quit(1 if _bad else 0)


func _run() -> void:
	if Args.text("keys") == "mission":
		await _mission()
		return
	if Args.text("keys") == "seats":
		await _all_the_guns()
		return
	if Args.text("keys") == "turrets":
		await _turrets()
		return
	if Args.text("keys") == "own":
		await _own_plane()
		return
	if Args.text("keys") == "crew":
		await _swap_seats()
		return
	if Args.text("keys") == "tracers":
		await _tracers()
		return
	await _wait(0.5)
	var me: CrewMember = game.me()
	var b17: bool = game.hull.title == "b17"
	var front := -7.6 if b17 else -12.45
	var floor_at: float = HullB17.DECK if b17 else HullB29.FLOOR
	var there: bool = await _until(KEY_W, func() -> bool: return me.shown_position().z < front, 6.0)
	_check(there and me.shown_position().y > floor_at - 0.05, "walk forward to the pilot, reached %s" % me.shown_position())
	_look_at(me, game.hull.stations.pilot.seat + Vector3(0, 0.8, 0))
	await _tap(KEY_E)
	_check(me.station == "pilot" and game.pilot_id == 1, "E takes the pilot's seat")
	_hold(KEY_D, true)
	await _wait(2.0)
	_hold(KEY_D, false)
	_check(game.flight.shown.bank > deg_to_rad(10.0), "D banks right, %.0f degrees" % rad_to_deg(game.flight.shown.bank))
	_hold(KEY_S, true)
	_hold(KEY_SHIFT, true)
	await _wait(1.5)
	_hold(KEY_S, false)
	_hold(KEY_SHIFT, false)
	_check(game.flight.shown.pitch > deg_to_rad(2.0), "S pulls the nose up, %.1f degrees" % rad_to_deg(game.flight.shown.pitch))
	_check(game.flight.shown.throttle > 0.8, "Shift opens the throttle, %.0f%%" % (game.flight.shown.throttle * 100.0))
	_check(game.flight.shown.heading > 0.05, "banking turns the plane, heading %.0f" % rad_to_deg(game.flight.shown.heading))
	await _tap(KEY_E)
	_check(not me.seated and game.pilot_id == 0, "E leaves the seat")
	me.look_yaw = 0.0
	me.look_pitch = 0.0
	var back := -2.0 if b17 else HullB29.FRONT_WALL - 0.55
	there = await _until(KEY_S, func() -> bool: return me.shown_position().z > back, 6.0)
	me.look_pitch = 0.0
	_check(there and me.fell_count == 0, "walk back out, reached %s" % me.shown_position())
	if Args.text("keys") == "tail":
		await _to_the_tail(me)
	elif not b17:
		await _through_the_tunnel(me)
	get_tree().quit(1 if _bad else 0)


func _through_the_tunnel(me: CrewMember) -> void:
	await _tap(KEY_E)
	_check(me.crawling, "E climbs into the tunnel, at %s" % me.shown_position())
	var out: bool = await _until(KEY_W, func() -> bool: return not me.crawling, 14.0)
	_check(out and me.shown_position().z > HullB29.AFT_WALL and me.shown_position().y < HullB29.AFT + 0.1,
		"crawl through to the gunners, reached %s" % me.shown_position())
	await _tap(KEY_E)
	_check(me.station == "top", "E takes the top gunner's seat, got '%s'" % me.station)
	me.look_yaw = 1.0
	me.look_pitch = 3.0
	me.limit_look()
	_check(is_equal_approx(me.look_pitch, 1.35), "the sight stops at its limit, %.2f" % me.look_pitch)
	await _wait(0.2)
	await _sweep(me)
	await _tap(KEY_E)
	_check(not me.seated and me.shown_position().y > HullB29.AFT - 0.05 and not game.hull.is_outside(me.shown_position()),
		"E gets down again, at %s" % me.shown_position())
	# Between the tunnel and the seat, E takes whichever you look at.
	var tunnel: Dictionary = game.hull.passages[1]
	for at: float in [0.55, 0.82, 1.10]:
		me.climb_to(Vector3(0.05, HullB29.AFT + 0.03, at))
		await _wait(0.4)
		_look_at(me, tunnel.spot)
		await _tap(KEY_E)
		_check(me.crawling and me.shown_position().z < HullB29.AFT_WALL, "at z %.2f, looking at the tunnel and E climbs in, got '%s'" % [at, me.station])
		if me.seated:
			await _tap(KEY_E)
		me.climb_to(Vector3(0.05, HullB29.AFT + 0.03, at))
		await _wait(0.4)
		_look_at(me, game.hull.stations.top.spot)
		await _tap(KEY_E)
		_check(me.station == "top", "at z %.2f, looking at the seat and E sits down, got '%s'" % [at, me.station])
		await _tap(KEY_E)
	_check(me.fell_count == 0, "never fell out")
	for side: String in ["left", "right"]:
		game.ask_for_seat.rpc_id(1, side)
		await _wait(0.4)
		_check(me.station == side, "sits at the %s window, got '%s'" % [side, me.station])
		_window_sight(me)
		game.ask_for_seat.rpc_id(1, "")
		await _wait(0.4)


## Crawls to the tail, sits down, looks everywhere, and crawls back.
func _to_the_tail(me: CrewMember) -> void:
	var hull: HullB29 = game.hull
	me.climb_to(Vector3(0.0, HullB29.AFT + 0.03, 3.95))
	await _wait(0.2)
	await _tap(KEY_E)
	_check(me.crawling and me.shown_position().z > HullB29.BACK_WALL, "E goes through the door to the tail, at %s" % me.shown_position())
	var there: bool = await _until(KEY_W, func() -> bool: return me.shown_position().z > 13.0, 14.0)
	_check(there and not hull.is_outside(me.shown_position()), "crawl to the tail, reached %s" % me.shown_position())
	await _tap(KEY_E)
	_check(me.station == "tail", "E sits down as tail gunner, got '%s'" % me.station)
	await _wait(1.0)      # until the view has settled in the seat
	var cut := Models.texture("b29_tail_cut").get_image()
	if cut.is_compressed():
		cut.decompress()
	var blind := 0
	var stuck := 0
	var where: Array[String] = []
	var looks := 0
	for i in 72:
		for out: float in [0.0, 0.5, 1.0]:
			me.look_yaw = PI + sin(i * TAU / 72.0) * hull.stations.tail.turns * out
			me.look_pitch = cos(i * TAU / 72.0) * hull.stations.tail.up * out
			me.limit_look()
			var eye := me.eye_transform()
			var center := hull.middle(eye.origin.z)
			var roof := hull.skin(eye.origin.z, atan2(eye.origin.x, eye.origin.y - center))
			if Vector2(eye.origin.x, eye.origin.y - center).length() > Vector2(roof.x, roof.y - center).length() - 0.10:
				stuck += 1
			# Follow the look out to the skin, and see whether there is a window.
			var p := eye.origin
			while p.z < 14.9:
				var wall := hull.skin(p.z, atan2(p.x, p.y - hull.middle(p.z)))
				if Vector2(p.x, p.y - hull.middle(p.z)).length() > Vector2(wall.x, wall.y - hull.middle(p.z)).length():
					break
				p -= eye.basis.z * 0.005
			var way := p - Vector3(0, 0.87, 14.05)
			var spot := Vector2(atan2(way.x, way.z) / TAU + 0.5, 0.5 - atan2(way.y, Vector2(way.x, way.z).length()) / PI)
			looks += 1
			if cut.get_pixelv(Vector2i(spot * Vector2(cut.get_size()))).r < 0.5:
				blind += 1
				where.append("%.2f %.2f" % [angle_difference(PI, me.look_yaw), me.look_pitch])
	_check(stuck == 0, "the tail gunner's head stays clear of the roof, %d of %d too close" % [stuck, looks])
	_check(blind == 0, "the tail gunner always looks out through glass, %d of %d looks meet a frame %s" % [blind, looks, where.slice(0, 12)])
	_check(hull.who_aims(["tail", "top", "left"], ["top", "left", "tail"]).tail == "tail", "the tail gunner has first call on the tail guns")
	await _tap(KEY_E)
	_check(not me.seated and me.crawling and not hull.is_outside(me.shown_position()), "E gets up again, at %s" % me.shown_position())
	me.look_yaw = 0.0
	there = await _until(KEY_W, func() -> bool: return not me.crawling, 14.0)
	_check(there and me.shown_position().z < HullB29.BACK_WALL and me.shown_position().y < HullB29.AFT + 0.1, "crawl back out, reached %s" % me.shown_position())
	_check(me.fell_count == 0, "never fell out of the tail")


## Swings a blister gunner's sight as far as it goes in every direction, and checks
## that neither it nor the gunner's head touches the glass, the frame or the wall.
func _window_sight(me: CrewMember) -> void:
	var hull: HullB29 = game.hull
	var side := -1.0 if me.station == "left" else 1.0
	const SIZE := HullB29.SIDE_SIGHT
	var closest := 1.0
	var where := Vector2.ZERO
	var head := 1.0
	for i in 24:
		me.look_yaw = hull.stations[me.station].face + sin(i * TAU / 24.0) * 3.0
		me.look_pitch = cos(i * TAU / 24.0) * 3.0
		me.limit_look()
		var turn := Basis.from_euler(Vector3(me.look_pitch, me.look_yaw, 0))
		var eye := me.eye_transform().origin
		head = minf(head, absf(hull._beside(side, eye.y, eye.z).x) - absf(eye.x))
		var parts: Array[Array] = []        # from the hinge: where, and how thick
		for x: float in [-1.0, 1.0]:
			parts.append([Vector3(0.196 * x, 0, 0), 0.028, turn])
			parts.append([Vector3(0.168 * x, 0, 0), 0.042, turn])
			parts.append([Vector3(0.064 * x, SightingStation.RISE + 0.06, -0.03), 0.010, turn])
			parts.append([Vector3(0.110 * x, -0.08, -0.080), 0.030, Basis(Vector3.UP, me.look_yaw)])
			parts.append([Vector3(0.140 * x, -0.17, -0.050), 0.010, Basis(Vector3.UP, me.look_yaw)])
		parts.append([Vector3(0, SightingStation.RISE + 0.100, -0.090), 0.030, turn])
		for part in parts:
			var p: Vector3 = hull.stations[me.station].around + (part[2] as Basis) * (part[0] as Vector3) * SIZE
			var off := Vector2(p.z - HullB29.BLISTER.z, p.y - HullB29.BLISTER.y) / HullB29.BLISTER_WIDE
			var wall := absf(hull.on_blister(side, off).x if off.length() < 0.97 else hull._beside(side, p.y, p.z, -0.066).x)
			var gap: float = wall - absf(p.x) - part[1] * SIZE
			if gap < closest:
				closest = gap
				where = Vector2(me.look_yaw, me.look_pitch)
	_check(closest > 0.0, "the %s sight never touches its blister, %.0f mm to spare at %.2f, %.2f" % [me.station, closest * 1000.0, where.x, where.y])
	_check(head > 0.12, "the gunner's head stays clear of the wall, %.0f mm" % (head * 1000.0))


## Swings a window gun as far as it goes in every direction, and measures every
## part of it against the wall and the edge of the window.
func _window_gun(me: CrewMember) -> void:
	var hull: Hull = game.hull
	var seen := {}
	var model: Node3D = (load("res://assets/models/prop_waist_gun_top.glb") as PackedScene).instantiate()
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for v: Vector3 in part.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			seen[Vector3(-v.x, v.y - Hull.GUN_TILTS_AT, -v.z).snappedf(0.012)] = true
	model.free()
	# The ammunition box beside it.
	for x: float in [-0.183, -0.082]:
		for y: float in [-0.153, 0.008]:
			for z: float in [-0.048, 0.02, 0.09, 0.148]:
				seen[Vector3(x, y, z)] = true
	var closest := 1.0
	var where := Vector2.ZERO
	var eye_out := false
	for i in 24:
		me.look_yaw = hull.stations[me.station].face + sin(i * TAU / 24.0) * 3.0
		me.look_pitch = cos(i * TAU / 24.0) * 3.0
		me.limit_look()
		var turn := Basis.from_euler(Vector3(me.look_pitch, me.look_yaw, 0))
		var at: Vector3 = hull.turrets[me.station + "_gun"].at
		eye_out = eye_out or absf(me.eye_transform().origin.x) > 1.15
		for v: Vector3 in seen:
			var p := at + turn * v
			var center := hull.middle(p.z)
			var wall := hull.skin(p.z, atan2(p.x, p.y - center))
			var far := Vector2(p.x, p.y - center).length()
			var thick := far - Vector2(wall.x, wall.y - center).length()
			# From the inside of the rim to just outside the skin.
			if thick > -0.05 and thick < 0.02:
				var gap := _to_the_edge(p)
				if gap < closest:
					closest = gap
					where = Vector2(me.look_yaw, me.look_pitch)
	_check(closest > 0.0, "the %s gun never touches its window, %.0f mm to spare at %.2f, %.2f" % [me.station, closest * 1000.0, where.x, where.y])
	_check(not eye_out, "the gunner stays inside")


## How far a point is from the frame of its side window. Below 0 it is in the frame.
func _to_the_edge(p: Vector3) -> float:
	var window := HullB17.WINDOW
	var off := Vector2(absf(p.z - window.x), absf(p.y - window.y))
	var half := Vector2(window.z, window.w) * 0.5
	var near := 9.0
	for i in 65:
		var a := i / 64.0 * PI * 0.5
		near = minf(near, off.distance_to(Vector2(pow(cos(a), 2.0 / HullB17.WINDOW_BEND) * half.x, pow(sin(a), 2.0 / HullB17.WINDOW_BEND) * half.y)))
	var inside := pow(off.x / half.x, HullB17.WINDOW_BEND) + pow(off.y / half.y, HullB17.WINDOW_BEND) < 1.0
	return (near if inside else -near) - 0.024


## Looks at a spot in the plane.
func _look_at(me: CrewMember, spot: Vector3) -> void:
	var way := spot - me.eye_transform().origin
	me.look_yaw = atan2(-way.x, -way.z)
	me.look_pitch = atan2(way.y, Vector2(way.x, way.z).length())
	me.limit_look()


## Walks the length of the B-17, sits at every gun, swings it as far as it goes
## and fires it.
func _all_the_guns() -> void:
	await _wait(0.5)
	var me: CrewMember = game.me()
	var hull: HullB17 = game.hull
	await _until(KEY_W, func() -> bool: return me.shown_position().z < -6.9, 8.0)
	await _work("top", me)
	me.look_yaw = 0.0
	await _until(KEY_W, func() -> bool: return me.shown_position().z < -7.55, 4.0)
	await _climb_to_the_nose(me)
	await _work("bombardier", me)
	var back := TO_THE_NOSE.duplicate()
	back.reverse()
	var out: bool = await _walk_by(me, back)
	me.look_yaw = PI
	me.look_pitch = 0.0
	out = out and await _until(KEY_W, func() -> bool: return me.shown_position().y > HullB17.DECK - 0.1, 3.0)
	_check(out, "and climbs back up to the cockpit, at %s" % me.shown_position())
	_look_at(me, hull.stations.pilot.seat + Vector3(0, 0.8, 0))
	await _tap(KEY_E)
	_check(me.station == "pilot", "the pilot's seat is still easy to take, got '%s'" % me.station)
	await _tap(KEY_E)
	me.look_yaw = PI
	me.look_pitch = 0.0
	await _until(KEY_W, func() -> bool: return me.shown_position().z > -0.5, 12.0)
	await _work("ball", me)
	me.look_yaw = PI
	me.look_pitch = 0.0
	await _until(KEY_W, func() -> bool: return me.shown_position().z > 1.6, 6.0)
	for side: String in ["left", "right"]:
		await _work(side, me)
	me.look_yaw = PI
	me.look_pitch = 0.0
	await _until(KEY_W, func() -> bool: return me.shown_position().z > 3.4, 6.0)
	await _tap(KEY_E)
	_check(me.crawling and me.shown_position().z > HullB17.FLOOR_BACK, "E goes through the door to the tail, at %s" % me.shown_position())
	var there: bool = await _until(KEY_W, func() -> bool: return me.shown_position().z > 9.4, 14.0)
	_check(there and not hull.is_outside(me.shown_position()), "crawl to the tail, reached %s" % me.shown_position())
	await _work("tail", me)
	me.look_yaw = 0.0
	me.look_pitch = 0.0
	out = await _until(KEY_W, func() -> bool: return not me.crawling, 14.0)
	_check(out and me.shown_position().z < HullB17.FLOOR_BACK, "crawl back out, reached %s" % me.shown_position())
	_check(me.fell_count == 0, "never fell out")
	print("KEYS ", "FAIL" if _bad else "PASS")
	get_tree().quit(1 if _bad else 0)


## Sits at one gun, swings it everywhere and fires it.
func _work(station: String, me: CrewMember) -> void:
	var hull: HullB17 = game.hull
	var seat: Dictionary = hull.stations[station]
	_look_at(me, seat.get("spot", seat.seat + Vector3(0, 0.8, 0)))
	await _tap(KEY_E)
	_check(me.station == station, "E takes the %s, got '%s'" % [seat.label, me.station])
	var at_itself := {}
	var too_close := {}
	var turned := Vector2.ZERO
	var key: String = seat.turrets[0]
	var before: Vector2 = hull._aimed(key)
	# Round in slow circles, first level and then further and further out.
	for i in 700:
		var turns := minf(seat.turns, PI)
		var ring := i / 700.0
		me.look_yaw = seat.get("face", 0.0) + sin(i * 0.024) * turns * (1.2 if turns < PI else 1.0)
		me.look_pitch = cos(i * 0.024 * 1.7) * 1.5 * ring
		me.limit_look()
		await get_tree().process_frame
		for turret: String in hull.turrets:
			if not hull.turrets[turret].get("loose", false) and hull._hits_self(hull.turrets[turret].at, hull.barrel(turret, 0).basis):
				at_itself[turret] = "%.2f %.2f" % [hull._aimed(turret).x, hull._aimed(turret).y]
		var now := hull._aimed(key)
		turned = Vector2(maxf(turned.x, absf(angle_difference(before.x, now.x))), maxf(turned.y, absf(now.y - before.y)))
		# The gunner's head, against the skin.
		var eyes := me.eye_transform().origin
		if station in ["tail", "bombardier", "left", "right"]:
			var middle := hull.middle(eyes.z)
			var wall := hull.skin(eyes.z, atan2(eyes.x, eyes.y - middle))
			if Vector2(eyes.x, eyes.y - middle).length() > Vector2(wall.x, wall.y - middle).length() - 0.10:
				too_close[station] = eyes
	_check(at_itself.is_empty(), "no gun with a cutoff ever points at its own plane %s" % at_itself)
	_check(too_close.is_empty(), "the head stays clear of the skin %s" % too_close)
	_check(turned.x > 0.4 and turned.y > 0.3, "the guns follow, %.2f across and %.2f up or down" % [turned.x, turned.y])
	if station in ["left", "right"]:
		_window_gun(me)
	me.look_yaw = seat.get("face", 0.0)
	me.look_pitch = -0.25 if seat.up <= 0.0 else 0.1
	me.limit_look()
	await _wait(1.6)
	var fired: int = game.combat.rounds_fired
	_trigger(true)
	await _wait(1.0)
	_trigger(false)
	_check(game.combat.rounds_fired > fired + 5, "it fires, %d rounds" % (game.combat.rounds_fired - fired))
	await _wait(0.2)
	if seat.get("mends", false):
		game.combat.engines[1] = 0.5
		await _wait(2.0)
		_check(game.combat.engines[1] > 0.51, "and mends engines when not firing, from 0.50 to %.2f" % game.combat.engines[1])
	await _tap(KEY_E)
	_check(not me.seated and not hull.is_outside(me.shown_position()), "E leaves it again, at %s" % me.shown_position())


## Swings the guns all the way round, looking as low as the seat allows.
func _sweep(me: CrewMember) -> void:
	var hull: Hull = game.hull
	var worst := ""
	var through := ""
	var left := 9.0
	while left > 0.0:
		me.look_yaw = wrapf(left * 0.8, -PI, PI)
		me.look_pitch = -1.0
		me.limit_look()
		await get_tree().process_frame
		left -= get_process_delta_time()
		for turret: String in hull.turrets:
			if hull._hits_self(hull.turrets[turret].at, hull.barrel(turret, 0).basis):
				worst = turret
			var muzzle: Transform3D = hull.barrel(turret, 0)
			for box in hull.keep_off:
				if box.intersects_segment(hull.turrets[turret].at, muzzle.origin):
					through = turret
	_check(worst == "", "no gun ever points at its own plane %s" % worst)
	_check(through == "", "no barrel goes through a gunner's dome %s" % through)
	_check(me.look_pitch > -0.05, "the top sight cannot look down into the cabin, %.2f" % me.look_pitch)
	var button := InputEventMouseButton.new()
	button.button_index = MOUSE_BUTTON_LEFT
	button.pressed = true
	Input.parse_input_event(button)
	me.look_yaw = 1.2
	me.look_pitch = 0.8
	await _wait(1.6)
	_check(me.firing and game.combat.rounds_fired > 5, "the left mouse button fires, %d rounds" % game.combat.rounds_fired)
	button = button.duplicate()
	button.pressed = false
	Input.parse_input_event(button)
	await _wait(0.2)
	_check(not me.firing, "letting go stops")


func _click() -> void:
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		Input.parse_input_event(event)
	await _wait(0.3)


const TO_THE_NOSE: Array[Vector2] = [Vector2(0.05, -8.6), Vector2(0.10, HullB17.WELL_RISE), Vector2(HullB17.DOORWAY, -9.66), Vector2(HullB17.DOORWAY, -10.05), Vector2(0.0, -10.40)]


## Down into the well between the pilots, under their deck and through the doorway.
func _climb_to_the_nose(me: CrewMember) -> void:
	_look_at(me, HullB17.HATCH)
	await _tap(KEY_E)
	_check(me.shown_position().y < -0.6 and me.shown_position().z > -8.6, "E climbs down between the pilots, at %s" % me.shown_position())
	var there := await _walk_by(me, TO_THE_NOSE)
	_check(there and me.shown_position().y > HullB17.NOSE_FLOOR - 0.08, "and W walks on into the nose, at %s" % me.shown_position())
	var high := me.eye_transform().origin.y - me.shown_position().y
	_check(high > 1.25, "where one can stand bent, eyes %.2f m over the floor" % high)


## Walks from place to place (x and z) with W.
func _walk_by(me: CrewMember, places: Array[Vector2]) -> bool:
	for place in places:
		var gone := func() -> bool:
			var way := place - Vector2(me.shown_position().x, me.shown_position().z)
			me.look_yaw = atan2(-way.x, -way.y)
			me.look_pitch = 0.0
			return way.length() < 0.09
		if not await _until(KEY_W, gone, 5.0):
			print("  stuck at %s on the way to %s" % [me.shown_position(), place])
			return false
	return true


## In the B-17: through the hatch, a look at the navigator's place, then on to the
## bombardier's.
func _down_to_the_nose(me: CrewMember) -> void:
	await _climb_to_the_nose(me)
	for station: String in ["navigator", "bombardier"]:
		_look_at(me, game.hull.stations[station].seat + Vector3(0, 0.8, 0))
		await _tap(KEY_E)
		if station == "navigator":
			_check(me.station == station, "E takes the navigator's seat, got '%s'" % me.station)
			await _tap(KEY_E)


## One person alone: takeoff, wheels, bombsight, doors, bombs.
##   godot --headless --fixed-fps 60 --path . -- --solo --mission --keys=mission --fighters=0
func _mission() -> void:
	await _wait(0.5)
	var me: CrewMember = game.me()
	var m: Mission = game.mission
	var seen := func() -> FlightState: return game.flight.shown
	_check(m.on and seen.call().ground == FlightState.ROLLING and seen.call().speed == 0.0, "the plane waits on the runway")
	var b17: bool = game.hull.title == "b17"
	var front := -7.6 if b17 else -12.45
	await _until(KEY_W, func() -> bool: return me.shown_position().z < front, 8.0)
	if b17:
		_check(absf(seen.call().pitch - FlightModel.stance) < 0.01 and FlightModel.stance > 0.08, "it stands on its tail wheel, nose %.1f degrees up" % rad_to_deg(seen.call().pitch))
	_look_at(me, game.hull.stations.pilot.seat + Vector3(0, 0.8, 0))
	await _tap(KEY_E)
	_check(me.station == "pilot", "E takes the pilot's seat")
	_hold(KEY_SHIFT, true)
	await _until(KEY_F15, func() -> bool: return seen.call().speed > 25.0, 40.0)
	_hold(KEY_SPACE, true)
	var fast: float = seen.call().speed
	await _wait(1.5)
	_check(seen.call().speed < fast, "Space brakes, %.1f to %.1f m/s" % [fast, seen.call().speed])
	_hold(KEY_SPACE, false)
	await _until(KEY_F15, func() -> bool: return seen.call().speed > 50.0, 40.0)
	_check(seen.call().ground == FlightState.ROLLING and absf(seen.call().x) < 5.0, "rolls straight down the runway, %.0f m/s" % seen.call().speed)
	if b17:
		_check(seen.call().pitch < deg_to_rad(2.0), "the tail comes up on the way, nose %.1f degrees up" % rad_to_deg(seen.call().pitch))
	await _until(KEY_S, func() -> bool: return seen.call().ground == FlightState.FLYING, 8.0)
	await _until(KEY_S, func() -> bool: return seen.call().altitude > 40.0, 12.0)
	_hold(KEY_SHIFT, false)
	_check(seen.call().altitude > 40.0 and m.step == Mission.OUTBOUND, "S lifts off, %.0f m up" % seen.call().altitude)
	await _tap(KEY_G)
	await _wait(FlightModel.GEAR_TIME + 0.5)
	_check(seen.call().gear == 0.0, "G raises the wheels")
	await _tap(KEY_E)
	if b17:
		await _down_to_the_nose(me)
	else:
		await _until(KEY_W, func() -> bool: return me.shown_position().z < -13.0, 4.0)
		await _tap(KEY_E)
	_check(me.station == "bombardier", "the bombardier's seat is one step ahead, at %s" % me.station)
	await _tap(KEY_F)
	_check(game.sight.open, "F opens the bombsight")
	await _click()
	_check(m.bombs == Mission.load_size, "no bombs fall through closed doors")
	await _tap(KEY_B)
	await _wait(3.0)
	_check(m.doors == 1.0, "B opens the doors")
	var before: float = seen.call().heading
	_hold(KEY_D, true)
	await _wait(6.0)
	_hold(KEY_D, false)
	var turned := rad_to_deg(angle_difference(before, seen.call().heading))
	_check(turned > 2.0 and absf(seen.call().bank) < deg_to_rad(15.0), "D turns the plane gently, %.1f degrees" % turned)
	var up: float = seen.call().altitude
	await _click()
	_check(m.bombs == Mission.load_size - Mission.stick, "a click drops one stick, %d left" % m.bombs)
	await _wait(Mission.fall_time(up, 3.0) + 2.0)
	_check(m.falling.is_empty(), "the bombs land")
	await _tap(KEY_F)
	_check(not game.sight.open, "F closes the bombsight")
	_check(absf(seen.call().altitude - up) < 25.0 and seen.call().ground == FlightState.FLYING, "it flies level with nobody at the controls")
	print("KEYS ", "FAIL" if _bad else "PASS")
	get_tree().quit(1 if _bad else 0)


## The tracers must appear at once and leave where the gunner looks, even while
## the guns swing.
func _tracers() -> void:
	await _wait(0.5)
	var me: CrewMember = game.me()
	var hull: Hull = game.hull
	var shots: Shots = game.combat._shots
	for station: String in hull.stations:
		var seat: Dictionary = hull.stations[station]
		if not seat.has("turrets"):
			continue
		game.ask_for_seat.rpc_id(1, station)
		# A turret that turns all the way round starts beside its own fin, not behind it.
		var face: float = seat.get("face", 0.0) + (0.6 if seat.turns == INF else 0.0)
		me.look_yaw = face
		# The blisters have the belly turret, which only points down.
		me.look_pitch = -0.3 if seat.get("up", 0.0) <= 0.0 or hull is HullB29 and station in ["left", "right"] else 0.15
		await _wait(1.2)
		shots.clear()
		var reach := minf(seat.turns, 0.45)
		var worst := 0.0
		var first := -1.0
		var late := 0.0
		var glowing := 0
		_trigger(true)
		for i in 180:
			me.look_yaw = face + sin(i / 60.0 * 2.2) * reach
			await get_tree().physics_frame
			var view := (game.combat._plane as Basis) * me.eye_transform().basis
			for k in shots.count():
				if shots._glows[k] and shots._flown[k] < 30.0:
					glowing += 1
					late = shots._flown[k] / shots._speed[k].length()
					if first < 0.0:
						first = i / 60.0
					# Where the sight was when it left.
					var past: float = me.look_yaw - (face + sin((i / 60.0 - late) * 2.2) * reach)
					worst = maxf(worst, shots._speed[k].rotated(view.y.normalized(), past).angle_to(-view.z))
		_trigger(false)
		_check(first >= 0.0 and first < 0.1, "%s: the first tracer shows after %.2f s" % [station, first])
		_check(glowing > 0 and worst < deg_to_rad(6.0), "%s: tracers leave within %.1f degrees of the sight while it swings" % [station, rad_to_deg(worst)])
		game.ask_for_seat.rpc_id(1, "")
		await _wait(0.3)
	print("KEYS ", "FAIL" if _bad else "PASS")
	get_tree().quit(1 if _bad else 0)
