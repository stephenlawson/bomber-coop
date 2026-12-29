extends Node
## Lets fighters attack for a while without a screen and reports what happened.
##   godot --headless --fixed-fps 60 --path . -- --solo --bot=top --battle=300
## --fixed-fps makes it run as fast as the PC can manage.

var game: Node
var _time := 0.0
var _seen: Dictionary = {}       # number -> {passes, closest, fired, jump, ...}
var _worst_step := 0.0
var _worst_turn := 0.0
var _most_shots := 0
var _low_engine := 1.0
var _began := Time.get_ticks_msec()


func _ready() -> void:
	Engine.max_fps = 0
	process_priority = 50


func _process(delta: float) -> void:
	_time += delta
	var c: Combat = game.combat
	_most_shots = maxi(_most_shots, c._shots.count())
	for health in c.engines:
		_low_engine = minf(_low_engine, health)
	for f: Fighter in c.fighters.values():
		var row: Dictionary = _seen.get_or_add(f.number, {"passes": 0, "closest": INF, "fired": 0.0, "down": false, "from": {}, "turn": f.shown_turn, "life": 0.0})
		row.passes = f.passes
		row.life += delta
		if f.phase != Fighter.DOWN:
			row.closest = minf(row.closest, f.closest)
			_worst_turn = maxf(_worst_turn, rad_to_deg((row.turn as Quaternion).angle_to(f.shown_turn)) / delta)
		row.turn = f.shown_turn
		row.fired += delta if f.firing else 0.0
		if f.firing:
			row.from[Combat.bearing(c._plane.inverse() * f.shown_at)] = true
		row.down = f.phase == Fighter.DOWN or row.down
	if _time >= Args.number("battle"):
		_finish()


func _finish() -> void:
	set_process(false)
	var c: Combat = game.combat
	var passes := 0
	var closest := INF
	var fired := 0.0
	var down := 0
	var ways := {}
	var life := 0.0
	for number: int in _seen:
		var row: Dictionary = _seen[number]
		passes += row.passes
		closest = minf(closest, row.closest)
		fired += row.fired
		life += row.life
		down += 1 if row.down else 0
		ways.merge(row.from)
	print("%s: %d s in %.0f s, %d fighters, %d shot down (%s), %d passes, %.0f s firing, closest %.0f m, %.0f s each" % [
		Args.text("bot", "nobody"), _time, (Time.get_ticks_msec() - _began) / 1000.0, _seen.size(), down, c.kills, passes, fired, closest, life / maxi(_seen.size(), 1)])
	print("   turrets fired %d, hit %d (%.1f%%).  bomber hit %d, engines %s, worst %.2f.  sharpest turn %.0f deg/s, most bullets %d" % [
		c.rounds_fired, c.rounds_hit, 100.0 * c.rounds_hit / maxi(c.rounds_fired, 1), c.hits_taken, c.engines, _low_engine, _worst_turn, _most_shots])
	print("   fired from: ", ways.keys())
	get_tree().quit()
