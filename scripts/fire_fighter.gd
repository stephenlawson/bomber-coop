class_name FireFighter
extends RefCounted
## How the AI crew deals with a fire: the nearest of them who can be spared fetches
## an extinguisher, puts it out and goes back to work. One for each fire, never the
## pilot. A player who is close gets some time to be first.

const WAITS := Vector2(9.0, 4.0)       # seconds until a green or a skilled crew reacts
const FOR_PLAYER := 9.0                # and longer with a player in the same cabin
const PLAYER_TRIES := 26.0             # or while a player already has an extinguisher
const CLOSE := 2.25                    # meters from the fire

var game: Node
var ai: CrewAI
var _done_for: Dictionary = {}         # who -> seconds an extinguisher was of no more use


func _init(crew: CrewAI) -> void:
	ai = crew
	game = crew.game


## Seconds after it breaks out until one of the AI crew goes to this fire.
func patience(spot: int) -> float:
	var out := lerpf(WAITS.x, WAITS.y, ai.skill * 0.5)
	for id: int in game.crew:
		if CrewAI.is_ai(id) or game.wounds.down(id) or game.crew[id].station == "pilot":
			continue
		if game.fires.can_spray(id):
			return PLAYER_TRIES
		var at: Vector3 = game.crew[id].shown_position()
		if game.fires.plan.area_at(at, game.hull.is_crawl(at)) == game.fires.plan.spots[spot].area:
			out = lerpf(WAITS.x, WAITS.y, ai.skill * 0.5) + FOR_PLAYER
	return out


## Called along with the rest of the planning, twice a second.
func plan() -> void:
	var fires: Fires = game.fires
	for spot: int in fires.burning:
		if fires.ages.get(spot, 0.0) < patience(spot) or ai.minds.values().any(func(m: CrewAI.Mind) -> bool: return m.job == CrewAI.FIRE and m.fire == spot):
			continue
		var best: CrewAI.Mind
		var with := -1
		var least := INF
		for mind: CrewAI.Mind in ai.minds.values():
			if not ai._able(mind) or mind.job in [CrewAI.FIRE, CrewAI.AID] or mind.member.station == "pilot" or mind.seat == "pilot" \
					or ai._worth(mind.member.station) >= 5.0 or game.wounds.strength(mind.id) < 0.35:
				continue
			var from := ai._standing_at(mind.member)
			var tool: int = fires.held.get(mind.id, -1)
			if tool < 0:
				tool = fires.nearest_tool(from, 0.4)
			if tool < 0:
				continue
			var cost := ai._doing(mind) * 5.0
			if not fires.held.has(mind.id):
				cost += ai._seconds(ai._route(from, stand_by(tool)))
				from = stand_by(tool)
			cost += ai._seconds(ai._route(from, _beside(spot)))
			if cost < least:
				least = cost
				best = mind
				with = tool
		if best:
			_send(best, spot, with)
	# Whoever stands about with an extinguisher long after the fire hangs it back.
	for mind: CrewAI.Mind in ai.minds.values():
		_done_for[mind.id] = _done_for.get(mind.id, 0.0) + CrewAI.EVERY if fires.held.has(mind.id) and mind.job == CrewAI.NOTHING else 0.0
		if _done_for[mind.id] > 5.0:
			fires.put_back(mind.id)


func _send(mind: CrewAI.Mind, spot: int, tool: int) -> void:
	var from := ai._standing_at(mind.member)
	ai._drop_job(mind)
	mind.job = CrewAI.FIRE
	mind.left = mind.member.station
	mind.fire = spot
	mind.tool = tool
	if mind.member.station != "":
		game._give_seat(mind.id, "")
	mind.route = ai._route(from, _beside(spot) if game.fires.held.has(mind.id) else stand_by(tool))
	game.crew_says.rpc("%s is going for an extinguisher" % game.roster[mind.id])


## On the aisle next to an extinguisher, and next to a fire.
func stand_by(tool: int) -> Vector3:
	var at: Vector3 = game.fires.plan.tools[tool].at
	return _on_aisle(at)


func _beside(spot: int) -> Vector3:
	return _on_aisle(game.fires.plan.spots[spot].at)


func _on_aisle(at: Vector3) -> Vector3:
	return ai._closest(Vector3(0.0, at.y if at.y < -0.2 else at.y - 0.8, at.z))[1]


func work(mind: CrewAI.Mind, delta: float) -> void:
	var fires: Fires = game.fires
	var member := mind.member
	if not fires.held.has(mind.id):
		if fires.holder(mind.tool) != 0:      # somebody was quicker
			ai._drop_job(mind)
		elif ai._walk(mind, delta):
			ai._face(member, fires.plan.tools[mind.tool].at, delta)
			if fires.take(mind.id, mind.tool):
				mind.route = ai._route(member.position, _beside(mind.fire))
			else:
				ai._drop_job(mind)
		return
	if fires.charge[fires.held[mind.id]] <= 0.0:      # get another one
		fires.put_back(mind.id)
		ai._drop_job(mind)
		return
	var goal: Vector3 = fires.plan.spots[mind.fire].at + Vector3(0, 0.10, 0)
	var eyes := member.eye_transform().origin
	# Not from the tunnel: its edge is in the way of the last low flames.
	var there: bool = fires.plan.area_at(member.position, game.hull.is_crawl(member.position)) == fires.plan.spots[mind.fire].area
	if not mind.route.is_empty() and (not there or eyes.distance_to(goal) > CLOSE or not fires.in_the_open(eyes, goal)):
		ai._walk(mind, delta)
		return
	mind.route.clear()
	member.crawling = game.hull.is_crawl(member.position)
	# Sweeping over it a little, the less skilled further.
	var sweep := lerpf(0.30, 0.12, ai.skill * 0.5)
	var t := Net.now() + mind.steady
	ai._face(member, goal + Vector3(sin(t * 2.6), 0.4 * sin(t * 3.7), cos(t * 2.1)) * sweep, delta)
	var way := goal - eyes
	member.firing = absf(angle_difference(member.look_yaw, atan2(-way.x, -way.z))) < 0.35
