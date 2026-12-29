extends Node
## Fills other seats with test gunners in the same game, so a whole mission with
## a full crew runs as fast as the PC can manage:
##   godot --headless --fixed-fps 60 --path . -- --solo --mission --bot=mission --watch --crew=top,left,right,tail,engineer
## They shoot and bandage themselves, but do not walk about. Leave the bombardier
## out: the bot pilot drops the bombs.

const FIRST := 900000

var game: Node
var _bots: Dictionary = {}      # id -> Bot
var _seats: Dictionary = {}     # id -> station
var _hurt_for: Dictionary = {}


func _ready() -> void:
	(func() -> void:
		var roster: Dictionary = game.roster.duplicate()
		for station in Args.text("crew").split(",", false):
			var id := FIRST + _seats.size()
			_seats[id] = station
			roster[id] = station.capitalize()
			_bots[id] = Bot.new()
			_bots[id].game = game
			add_child(_bots[id])
		game._apply_roster(roster)
		for id: int in _seats:
			game.crew[id].puppet = true
	).call_deferred()


func _physics_process(delta: float) -> void:
	for id: int in _seats:
		if not game.crew.has(id):
			continue
		var member: CrewMember = game.crew[id]
		member.firing = false
		if game.wounds.down(id):
			continue
		if member.station != _seats[id]:
			if not game.seats.has(_seats[id]):
				game._give_seat(id, _seats[id])
			continue
		if game.wounds.of(id).bleed > 0.0:
			_hurt_for[id] = _hurt_for.get(id, 0.0) + delta
			if _hurt_for[id] > 5.0 and not game.wounds.helping.has(id):
				game.wounds.start_help(id, id)
		else:
			_hurt_for[id] = 0.0
		_bots[id]._time += delta
		if not game.wounds.helping.has(id):
			_bots[id]._sit(member, member.station, delta)
			game.wounds.sway(member, delta)


func _exit_tree() -> void:
	print("CREW wounds %d  passed out %d  treated %d" % [game.wounds.hits, game.wounds.faints, game.wounds.treated])
