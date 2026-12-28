class_name Bot
extends Node
## Plays the game by itself for tests. Later this grows into the AI crew.
##
## --bot=pilot    takes the controls and weaves about
## --bot=walker   paces up and down the plane
## --from / --until / --again   when a pilot bot sits, leaves and sits again

var game: Node
var _time := 0.0
var _goal := 3.3
var _asked_at := -9.0


func drive(mine: CrewMember, delta: float) -> void:
	_time += delta
	match Args.text("bot"):
		"pilot":
			_fly(mine)
		"walker":
			_walk(mine)


func _fly(mine: CrewMember) -> void:
	var wanted := _time >= Args.number("from") and _time < Args.number("until", 1e9) \
		or _time >= Args.number("again", 1e9)
	if wanted != mine.seated and _time - _asked_at > 1.0:
		if not wanted or game.pilot_id == 0:
			_asked_at = _time
			game.ask_for_controls.rpc_id(1, wanted)
	if mine.seated:
		game.flight.stick = Vector2(signf(sin(_time * 0.55)), sin(_time * 0.8) * 0.7)


func _walk(mine: CrewMember) -> void:
	var z := mine.shown_position().z
	if absf(z - _goal) < 0.4:
		_goal = -7.45 if _goal > 0.0 else 3.3
	mine.look_yaw = PI if _goal > z else 0.0
	mine.hurrying = false
	# Drift back to the aisle so furniture does not catch the bot.
	var side := clampf(-mine.shown_position().x * 3.0, -1.0, 1.0)
	mine.wish = Vector2(side if mine.look_yaw == 0.0 else -side, 1.0)
