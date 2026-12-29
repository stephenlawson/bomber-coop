extends Node
## Presses real keys to check a person can walk to the seat, fly and get up.
##   godot --headless --path . -- --solo --keys [--plane=b17]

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


func _run() -> void:
	if Args.text("keys") == "mission":
		await _mission()
		return
	await _wait(0.5)
	var me: CrewMember = game.me()
	var b17: bool = game.hull.title == "b17"
	var front := -7.8 if b17 else -12.45
	var floor_at: float = HullB17.DECK if b17 else HullB29.FLOOR
	var there: bool = await _until(KEY_W, func() -> bool: return me.shown_position().z < front, 6.0)
	_check(there and me.shown_position().y > floor_at - 0.05, "walk forward to the pilot, reached %s" % me.shown_position())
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
	var back := -2.0 if b17 else HullB29.FRONT_WALL - 0.55
	there = await _until(KEY_S, func() -> bool: return me.shown_position().z > back, 6.0)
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
	_check(me.fell_count == 0, "never fell out")
	for side: String in ["left", "right"]:
		game.ask_for_seat.rpc_id(1, side)
		await _wait(0.4)
		_check(me.station == side, "sits at the %s window, got '%s'" % [side, me.station])
		_window_gun(me)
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
	_check(hull.who_aims(["tail", "top", "left"], ["top", "left"]).tail == "tail", "the tail guns belong to the tail gunner")
	await _tap(KEY_E)
	_check(not me.seated and me.crawling and not hull.is_outside(me.shown_position()), "E gets up again, at %s" % me.shown_position())
	me.look_yaw = 0.0
	there = await _until(KEY_W, func() -> bool: return not me.crawling, 14.0)
	_check(there and me.shown_position().z < HullB29.BACK_WALL and me.shown_position().y < HullB29.AFT + 0.1, "crawl back out, reached %s" % me.shown_position())
	_check(me.fell_count == 0, "never fell out of the tail")


## Swings a window gun as far as it goes in every direction, and measures every
## part of it against the wall and the edge of the window.
func _window_gun(me: CrewMember) -> void:
	var hull: HullB29 = game.hull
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
	var center: float = hull.shape().rows[0].y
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
			var wall := hull.skin(p.z, atan2(p.x, p.y - center))
			var far := Vector2(p.x, p.y - center).length()
			var thick := far - Vector2(wall.x, wall.y - center).length()
			# From the inside of the rim to just outside the skin.
			if thick > -0.05 and thick < 0.02:
				var gap := 0.387 - Vector2(p.z - HullB29.BLISTER.z, p.y - HullB29.BLISTER.y).length()
				if gap < closest:
					closest = gap
					where = Vector2(me.look_yaw, me.look_pitch)
	_check(closest > 0.0, "the %s gun never touches its window, %.0f mm to spare at %.2f, %.2f" % [me.station, closest * 1000.0, where.x, where.y])
	_check(not eye_out, "the gunner stays inside")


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


## One person alone: takeoff, wheels, bombsight, doors, bombs.
##   godot --headless --fixed-fps 60 --path . -- --solo --mission --keys=mission --fighters=0
func _mission() -> void:
	await _wait(0.5)
	var me: CrewMember = game.me()
	var m: Mission = game.mission
	var seen := func() -> FlightState: return game.flight.shown
	_check(m.on and seen.call().ground == FlightState.ROLLING and seen.call().speed == 0.0, "the plane waits on the runway")
	await _until(KEY_W, func() -> bool: return me.shown_position().z < -12.45, 6.0)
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
	await _until(KEY_S, func() -> bool: return seen.call().ground == FlightState.FLYING, 8.0)
	await _until(KEY_S, func() -> bool: return seen.call().altitude > 40.0, 12.0)
	_hold(KEY_SHIFT, false)
	_check(seen.call().altitude > 40.0 and m.step == Mission.OUTBOUND, "S lifts off, %.0f m up" % seen.call().altitude)
	await _tap(KEY_G)
	await _wait(FlightModel.GEAR_TIME + 0.5)
	_check(seen.call().gear == 0.0, "G raises the wheels")
	await _tap(KEY_E)
	await _until(KEY_W, func() -> bool: return me.shown_position().z < -13.0, 4.0)
	await _tap(KEY_E)
	_check(me.station == "bombardier", "the bombardier's seat is one step ahead, at %s" % me.station)
	await _tap(KEY_F)
	_check(game.sight.open, "F opens the bombsight")
	await _click()
	_check(m.bombs == Mission.LOAD, "no bombs fall through closed doors")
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
	_check(m.bombs == Mission.LOAD - Mission.STICK, "a click drops one stick, %d left" % m.bombs)
	await _wait(Mission.fall_time(up, 3.0) + 2.0)
	_check(m.falling.is_empty(), "the bombs land")
	await _tap(KEY_F)
	_check(not game.sight.open, "F closes the bombsight")
	_check(absf(seen.call().altitude - up) < 25.0 and seen.call().ground == FlightState.FLYING, "it flies level with nobody at the controls")
	print("KEYS ", "FAIL" if _bad else "PASS")
	get_tree().quit(1 if _bad else 0)
