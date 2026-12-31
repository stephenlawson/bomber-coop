class_name AmmoRunner
extends RefCounted
## How the AI crew keeps the B-17's guns loaded: whoever can best be spared, mostly
## the radio operator or the navigator, carries a box to the gun that needs it most.
## A gunner whose own gun is empty goes too. A player who carries boxes has the job:
## the AI then only helps out where a gun has waited long. Works like fire_fighter.gd.

const MOST := 2                # carry at once
const KEEPS_THE_JOB := 60.0    # seconds after a player had a box in hand that the job is theirs
const FOR_PLAYER := 25.0       # and how long a gun may then run low before the AI steps in

var game: Node
var ai: CrewAI
var _since_player := INF       # seconds since a player had a box in hand
var _waits: Dictionary = {}    # turret -> seconds it has run low


func _init(crew: CrewAI) -> void:
	ai = crew
	game = crew.game


## Called along with the rest of the planning.
func plan(fight: bool, calm: float) -> void:
	var ammo: Ammo = game.ammo
	if not Ammo.limited or ammo.plan == null or ammo.plan.feeds.is_empty():
		return
	_since_player += CrewAI.EVERY
	for id: int in game.crew:
		if id > 0 and ammo.holds(id):
			_since_player = 0.0
	var player_runs := _since_player < KEEPS_THE_JOB
	var out := 0
	var served: Array[String] = []
	for mind: CrewAI.Mind in ai.minds.values():
		if mind.job == CrewAI.AMMO:
			out += 1
			served.append(mind.feed)
	# Runs low in a fight, or not full in a quiet hour. The emptiest first.
	var wants: Array[String] = []
	for turret: String in ammo.plan.feeds:
		_waits[turret] = _waits.get(turret, 0.0) + CrewAI.EVERY if ammo.share(turret) < 0.32 else 0.0
		if player_runs and _waits[turret] < FOR_PLAYER:
			continue
		if not turret in served and ammo.room(turret) > Ammo.BOX * 0.6 and ammo.share(turret) < (0.55 if not fight and calm > 8.0 and not player_runs else 0.32):
			wants.append(turret)
	wants.sort_custom(func(a: String, b: String) -> bool: return ammo.share(a) < ammo.share(b))
	for turret in wants:
		if out >= MOST:
			return
		var best: CrewAI.Mind
		var with := -1
		var least := INF
		for mind: CrewAI.Mind in ai.minds.values():
			var doing := ai._doing(mind)
			if not ai._able(mind) or mind.job in [CrewAI.FIRE, CrewAI.AID, CrewAI.AMMO] or mind.member.station == "pilot" or mind.seat == "pilot" \
					or doing > (0.45 if fight else 1.05) or game.fires.held.has(mind.id) or game.wounds.strength(mind.id) < 0.45:
				continue
			var from := ai._standing_at(mind.member)
			var box := ammo.held(mind.id)
			var cost := doing * 14.0
			if box < 0:
				box = _handiest(from, turret)
				if box < 0:
					return                    # none left
				cost += ai._seconds(ai._route(from, beside(box)))
				from = beside(box)
			cost += ai._seconds(ai._route(from, ammo.plan.feeds[turret].stand)) * 1.8
			if cost < least:
				least = cost
				best = mind
				with = box
		if best:
			out += 1
			_send(best, with, turret)
	# Whoever stands about with a box puts it down.
	for mind: CrewAI.Mind in ai.minds.values():
		if mind.job == CrewAI.NOTHING and ammo.holds(mind.id):
			ammo.set_down(mind.id)


## The box that takes the least walking, there and on to the gun.
func _handiest(from: Vector3, turret: String) -> int:
	var ammo: Ammo = game.ammo
	var best := -1
	var least := INF
	for i in ammo.boxes.size():
		if ammo.boxes[i][3] != 0 or ammo.boxes[i][2] <= 0 or ai.minds.values().any(func(m: CrewAI.Mind) -> bool: return m.job == CrewAI.AMMO and m.box == i):
			continue
		var cost: float = ai._seconds(ai._route(from, beside(i))) + 1.8 * ai._seconds(ai._route(beside(i), ammo.plan.feeds[turret].stand)) - ammo.boxes[i][0].y * 0.1
		if cost < least:
			least = cost
			best = i
	return best


## On the aisle next to a box.
func beside(which: int) -> Vector3:
	return ai._closest(game.ammo._foot(which))[1]


func _send(mind: CrewAI.Mind, box: int, turret: String) -> void:
	var from := ai._standing_at(mind.member)
	ai._drop_job(mind)
	mind.job = CrewAI.AMMO
	mind.left = mind.member.station
	mind.box = box
	mind.feed = turret
	mind.aided = 0.0
	if mind.member.station != "":
		game._give_seat(mind.id, "")
	mind.route = ai._route(from, game.ammo.plan.feeds[turret].stand if game.ammo.holds(mind.id) else beside(box))
	game.crew_says.rpc("%s is bringing ammunition to %s" % [game.roster[mind.id], (game.ammo.plan.feeds[turret].name as String).to_lower()])


func work(mind: CrewAI.Mind, delta: float) -> void:
	var ammo: Ammo = game.ammo
	var member := mind.member
	if ammo.loading.has(mind.id):
		ai._face(member, ammo.plan.feeds[mind.feed].spot, delta)
		mind.aided = 1.0
		return
	if not ammo.holds(mind.id):
		if mind.aided > 0.0 or ammo.boxes[mind.box][3] != 0 or ammo.boxes[mind.box][2] <= 0:      # done, or somebody was quicker
			ai._drop_job(mind)
		elif ai._walk(mind, delta):
			ai._face(member, ammo.boxes[mind.box][0], delta)
			if ammo.take(mind.id, mind.box):
				mind.route = ai._route(member.position, ammo.plan.feeds[mind.feed].stand)
			else:
				ai._drop_job(mind)
		return
	if mind.aided > 0.0 or ammo.room(mind.feed) < 20.0:      # it is full, and there is something left in the box
		ammo.set_down(mind.id)
		ai._drop_job(mind)
	elif ai._walk(mind, delta) and not ammo.begin_loading(mind.id, mind.feed):
		ammo.set_down(mind.id)
		ai._drop_job(mind)
