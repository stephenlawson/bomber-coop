extends Node
## Watches a mission flown by the test bot and says how it went.
##   godot --headless --fixed-fps 60 --path . -- --solo --mission --bot=mission --watch

const NAMES := ["take off", "outbound", "bomb run", "homeward", "landing", "over"]
var game: Node
var _time := 0.0
var _next := 0.0
var _step := -1
var _fastest_sink := 0.0


func _physics_process(delta: float) -> void:
	_time += delta
	var m: Mission = game.mission
	var s: FlightState = game.flight.shown
	if m.step != _step or _time >= _next:
		_step = m.step
		_next = _time + Args.number("every", 60.0)
		print("%5.0fs  %-9s %-10s x %6d z %6d  %5.0f m  %3.0f m/s  heading %3.0f  nose %4.1f  gear %.1f  ground %d  bombs %d  flat %d  fighters %d" % [
			_time, NAMES[m.step], game.me().station if game.me() else "", s.x, s.z, s.altitude, s.speed, rad_to_deg(s.heading), rad_to_deg(s.pitch),
			s.gear, s.ground, m.bombs, m.destroyed(), game.combat.fighters.size()])
	if m.step == Mission.OVER or _time > Args.number("limit", 2400.0):
		for line: Array in m.result.get("lines", []):
			print("   ", line[0], ": ", line[1])
		print(m.result.get("verdict", "did not finish"))
		print("MISSION ", "PASS" if m.result.get("won", false) else "FAIL")
		get_tree().quit(0 if m.result.get("won", false) else 1)
