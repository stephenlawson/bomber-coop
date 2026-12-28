extends Node
## Presses real keys to check a person can walk to the seat, fly and get up.
##   godot --headless --path . -- --solo --keys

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


func _run() -> void:
	await _wait(0.5)
	var me: CrewMember = game.me()
	_hold(KEY_W, true)
	await _wait(5.0)
	_hold(KEY_W, false)
	var at := me.shown_position()
	_check(at.z < -7.8 and at.y > Hull.DECK - 0.05, "walk from the radio room up into the cockpit, reached %s" % at)
	_hold(KEY_E, true)
	_hold(KEY_E, false)
	await _wait(0.3)
	_check(me.seated and game.pilot_id == 1, "E takes the pilot's seat")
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
	_hold(KEY_E, true)
	_hold(KEY_E, false)
	await _wait(0.3)
	_check(not me.seated and game.pilot_id == 0, "E leaves the seat")
	_hold(KEY_S, true)
	await _wait(5.0)
	_hold(KEY_S, false)
	_check(me.shown_position().z > -2.0 and me.fell_count == 0, "walk back out, reached %s" % me.shown_position())
	get_tree().quit(1 if _bad else 0)
