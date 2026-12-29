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
	if not b17:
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
	await _tap(KEY_E)
	_check(not me.seated and me.shown_position().y > HullB29.AFT - 0.05 and not game.hull.is_outside(me.shown_position()),
		"E gets down again, at %s" % me.shown_position())
	_check(me.fell_count == 0, "never fell out")
