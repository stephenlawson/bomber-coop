class_name Bot
extends Node
## Plays the game by itself for tests. Later this grows into the AI crew.
##
## --bot=pilot    takes the controls and weaves about
## --bot=walker   paces up and down the plane
## --bot=top      sits in that seat (any station), and shoots if it has guns
## --from / --until / --again   when a pilot bot sits, leaves and sits again

var game: Node
var _time := 0.0
var _goal := 0
var _asked_at := -9.0
var _left_tunnel := true


func drive(mine: CrewMember, delta: float) -> void:
	_time += delta
	match Args.text("bot"):
		"pilot":
			_fly(mine)
		"walker":
			_walk(mine)
		_:
			_sit(mine, Args.text("bot"), delta)


func _fly(mine: CrewMember) -> void:
	var wanted := _time >= Args.number("from") and _time < Args.number("until", 1e9) \
		or _time >= Args.number("again", 1e9)
	if wanted != mine.seated and _time - _asked_at > 1.0:
		if not wanted or game.pilot_id == 0:
			_asked_at = _time
			game.ask_for_seat.rpc_id(1, "pilot" if wanted else "")
	if mine.seated:
		game.flight.stick = Vector2(signf(sin(_time * 0.55)), sin(_time * 0.8) * 0.7)


func _sit(mine: CrewMember, station: String, delta: float) -> void:
	if mine.station != station:
		if _time - _asked_at > 1.0:
			_asked_at = _time
			game.ask_for_seat.rpc_id(1, station)
		return
	var seat: Dictionary = mine.hull.stations[station]
	var target := _pick_target(mine) if seat.has("turrets") else null
	if target == null:
		mine.firing = false
		mine.look_yaw = seat.get("face", 0.0) + sin(_time * 0.5) * 0.9
		mine.look_pitch = sin(_time * 0.8) * 0.4
	else:
		# Swings after the fighter no faster than a person would, a bit unsteadily.
		var way: Vector3 = game.flight.shown.basis().inverse() * target.shown_at - mine.eye_transform().origin
		var yaw := atan2(-way.x, -way.z) + sin(_time * 2.3) * 0.006
		var pitch := atan2(way.y, Vector2(way.x, way.z).length()) + sin(_time * 3.1) * 0.005
		mine.look_yaw = rotate_toward(mine.look_yaw, yaw, 1.4 * delta)
		mine.look_pitch = move_toward(mine.look_pitch, pitch, 1.4 * delta)
		mine.firing = way.length() < 620.0 and absf(angle_difference(mine.look_yaw, yaw)) + absf(mine.look_pitch - pitch) < 0.02
	mine.limit_look()


## The closest fighter this seat can see.
func _pick_target(mine: CrewMember) -> Fighter:
	var seat: Dictionary = mine.hull.stations[mine.station]
	var best: Fighter
	var least := 1000.0
	# Only bother with what the guns can reach.
	var up := false
	var down := false
	var aims := mine.hull.who_aims(game.seats.keys())
	for turret: String in aims:
		if aims[turret] == mine.station:
			var both: bool = mine.hull.turrets[turret].has("turns")
			up = up or both or mine.hull.turrets[turret].up
			down = down or both or not mine.hull.turrets[turret].up
	for f: Fighter in game.combat.fighters.values():
		var way: Vector3 = game.flight.shown.basis().inverse() * f.shown_at
		var turn := absf(angle_difference(seat.get("face", 0.0), atan2(-way.x, -way.z)))
		var tilt := atan2(way.y, Vector2(way.x, way.z).length())
		var high: float = seat.get("up", 1.45) if up else -0.02
		var low: float = seat.get("down", -1.45) if down else 0.02
		var turns: float = seat.get("turns", 2.3)
		if seat.get("round", false) and Vector2(turn / turns, tilt / (high if tilt > 0.0 else low)).length() > 0.93:
			continue
		if f.phase != Fighter.DOWN and way.length() < least and turn < turns - 0.05 and tilt < high and tilt > low:
			least = way.length()
			best = f
	return best


func _walk(mine: CrewMember) -> void:
	var path: Array[Dictionary] = mine.hull.path
	var at := mine.shown_position()
	var goal: Dictionary = path[_goal]
	var way: Vector3 = goal.at - at
	# In the tunnel, just keep going until it ends. In the tail, turn back.
	if Vector2(way.x, way.z).length() < 0.25 and (not mine.crawling or goal.get("turn", false)):
		mine.wish = Vector2.ZERO
		if goal.get("use", false) and not game.use_passage(mine):
			return
		_goal = (_goal + 1) % path.size()
		return
	if mine.crawling and path[(_goal + path.size() - 1) % path.size()].get("use", false):
		_left_tunnel = false
	elif not _left_tunnel and not mine.crawling:
		_left_tunnel = true
		_goal = (_goal + 1) % path.size()
		return
	mine.look_yaw = atan2(-way.x, -way.z)
	mine.hurrying = false
	mine.wish = Vector2(0.0, 1.0)
