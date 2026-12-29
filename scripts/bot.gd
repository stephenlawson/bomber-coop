class_name Bot
extends Node
## Plays the game by itself for tests. Later this grows into the AI crew.
##
## --bot=pilot    takes the controls and weaves about
## --bot=walker   paces up and down the plane
## --bot=top      sits in that seat (any station) and looks around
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
			_sit(mine, Args.text("bot"))


func _fly(mine: CrewMember) -> void:
	var wanted := _time >= Args.number("from") and _time < Args.number("until", 1e9) \
		or _time >= Args.number("again", 1e9)
	if wanted != mine.seated and _time - _asked_at > 1.0:
		if not wanted or game.pilot_id == 0:
			_asked_at = _time
			game.ask_for_seat.rpc_id(1, "pilot" if wanted else "")
	if mine.seated:
		game.flight.stick = Vector2(signf(sin(_time * 0.55)), sin(_time * 0.8) * 0.7)


func _sit(mine: CrewMember, station: String) -> void:
	if mine.station != station:
		if _time - _asked_at > 1.0:
			_asked_at = _time
			game.ask_for_seat.rpc_id(1, station)
		return
	var seat: Dictionary = mine.hull.stations[station]
	mine.look_yaw = seat.get("face", 0.0) + sin(_time * 0.5) * 0.9
	mine.look_pitch = sin(_time * 0.8) * 0.4
	mine.limit_look()


func _walk(mine: CrewMember) -> void:
	var path: Array[Dictionary] = mine.hull.path
	var at := mine.shown_position()
	var goal: Dictionary = path[_goal]
	var way: Vector3 = goal.at - at
	# In the tunnel, just keep going until it ends.
	if Vector2(way.x, way.z).length() < 0.25 and not mine.crawling:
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
