class_name Wounds
extends Node
## Who is hurt, and who is helping them.
##
## The host decides who is hit and when someone passes out. Nobody dies. A
## wound bleeds until it is bandaged, and a person who has lost too much blood
## passes out, slumped in the seat or lying on the floor, until a crewmate
## brings them round. Alone they come to by themselves, but it takes much longer.

const BLEEDS := 0.014           # health lost per second, for each point of harm
const BLEEDS_MOST := 0.9
const SPARED := 4.0             # seconds before the same person can be hit again
const GETS_THROUGH := 0.85      # the rest stops in armor plate, or misses after all
const NEAR := 0.32              # how close to the spine a bullet must pass
const REACH := 1.35
const BY_FRIEND := 4.0          # seconds to bandage someone
const WAKING := 6.0             # and to bring them round
const BY_SELF := 9.0
const COMES_TO := 75.0          # seconds until someone wakes up alone
const AFTER_FRIEND := 80.0      # health after treatment
const AFTER_SELF := 45.0
const AFTER_WAKING := 50.0
const WEAK_BELOW := 75.0

enum { HIT, FAINTED, DRESSED, WOKEN, CAME_TO, BURNED }

var game: Node
var people: Dictionary = {}     # id -> {health, bleed, down, dressed, times}
var helping: Dictionary = {}    # helper's id -> patient's id
var treated := 0                # these three are for the tests
var hits := 0
var faints := 0

var _work: Dictionary = {}      # helper's id -> seconds spent
var _slept: Dictionary = {}     # id -> seconds passed out
var _spared: Dictionary = {}    # id -> seconds left
var _often := 1.0
var _held := false
var _my_work := 0.0
var _screen: WoundScreen
var _hands: AidHands
var blood := Blood.new()


func _ready() -> void:
	_often = Args.number("wounds", 1.0)
	blood.game = game
	add_child(blood)
	if DisplayServer.get_name() != "headless":
		_screen = WoundScreen.new()
		add_child(_screen)


func clear() -> void:
	people.clear()
	helping.clear()
	_work.clear()
	_slept.clear()
	_spared.clear()
	treated = 0
	hits = 0
	faints = 0
	blood.clear()
	_held = false
	for member: CrewMember in game.crew.values():
		member.set_down(false)
		member.dressed = false
		member.pace = 1.0


func forget(id: int) -> void:
	people.erase(id)
	helping.erase(id)
	blood.forget(id)


func of(id: int) -> Dictionary:
	if not people.has(id):
		people[id] = {"health": 100.0, "bleed": 0.0, "down": false, "dressed": false, "times": 0}
	return people[id]


func down(id: int) -> bool:
	return people.has(id) and people[id].down


## How well someone can still work, from 1 down to 0.
func strength(id: int) -> float:
	if not people.has(id):
		return 1.0
	return 0.0 if people[id].down else clampf(people[id].health / WEAK_BELOW, 0.0, 1.0)


func pack() -> Array:
	return [people, helping, treated, hits, faints, blood.pack()]


func apply(data: Array) -> void:
	people = data[0]
	helping = data[1]
	treated = data[2]
	hits = data[3]
	faints = data[4]
	blood.apply(data[5])
	show_all()


## Puts everyone on their feet or on the floor, as the list says.
func show_all() -> void:
	for id: int in people:
		_show(id)


func report() -> String:
	var hurt := 0
	var out := 0
	for id: int in people:
		hurt += int(people[id].times > 0)
		out += int(people[id].down)
	if hurt == 0:
		return "Unhurt"
	return "%d wounded" % hurt + (", %d unconscious" % out if out else "")


# --- the host's side ---------------------------------------------------------

## Follows a bullet or splinter on through the cabin. Places are in the plane.
func pierce(from: Vector3, way: Vector3, harm: float) -> void:
	if randf() > GETS_THROUGH * _often:
		return
	var to := from + way.normalized() * 3.2
	var best := 0
	var least := NEAR
	var place := Vector3.ZERO
	for id: int in game.crew:
		if down(id) or _spared.get(id, 0.0) > 0.0:
			continue
		var spine := _spine(game.crew[id])
		var near := Geometry3D.get_closest_points_between_segments(from, to, spine[0], spine[1])
		var off := near[0].distance_to(near[1])
		if game.crew[id].ducked and randf() < 0.45:
			continue          # curled up small, so it goes past
		if off < least:
			least = off
			best = id
			place = near[1]
	if best != 0:
		blood.spatter(best, place, way, harm)
		wound(best, harm)


func _spine(member: CrewMember) -> PackedVector3Array:
	var at := member.shown_position()
	if member.seated:
		return PackedVector3Array([at + Vector3(0, 0.60, 0), at + Vector3(0, Hull.EYE_SEATED, 0)])
	if game.hull.is_crawl(at):
		return PackedVector3Array([at + Vector3(0, 0.25, -0.4), at + Vector3(0, 0.25, 0.4)])
	return PackedVector3Array([at + Vector3(0, 0.35, 0), at + Vector3(0, CrewMember.EYE, 0)])


func wound(id: int, harm: float, how := HIT) -> void:
	var p := of(id)
	_spared[id] = SPARED
	p.health -= harm
	if how != BURNED:           # a burn weakens, but there is nothing to bandage
		p.bleed = minf(p.bleed + harm * BLEEDS, BLEEDS_MOST)
		p.dressed = false
		p.times += 1
		hits += 1
	if p.health <= 0.0:
		_faint(id)
	else:
		_tell(id, how)


func _faint(id: int) -> void:
	var p := of(id)
	p.health = 0.0
	p.bleed = 0.0
	p.down = true
	_slept[id] = 0.0
	_stop(id)
	if not game.hull.slumps(game.crew[id].station):
		game._give_seat(id, "")
	_tell(id, FAINTED)


func _tell(id: int, what: int, by := 0) -> void:
	var p := of(id)
	changed.rpc(id, [p.health, p.bleed, p.down, p.dressed, p.times], what, by)


func _physics_process(delta: float) -> void:
	if not game._aboard or not Net.is_host() or game.mission.step == Mission.OVER and game.mission.on:
		return
	for id: int in people.keys():
		if not game.crew.has(id):
			forget(id)
			continue
		var p: Dictionary = people[id]
		_spared[id] = maxf(_spared.get(id, 0.0) - delta, 0.0)
		if p.down:
			_slept[id] = _slept.get(id, 0.0) + delta
			if _slept[id] > COMES_TO:
				p.down = false
				p.health = AFTER_SELF
				_tell(id, CAME_TO)
		elif p.bleed > 0.0:
			p.health -= p.bleed * delta
			if p.health <= 0.0:
				_faint(id)
	for helper: int in helping.keys():
		var patient: int = helping[helper]
		if not can_help(helper, patient, 0.4):
			_stop(helper)
			continue
		_work[helper] = _work.get(helper, 0.0) + delta
		if _work[helper] >= _takes(helper, patient):
			_treat(helper, patient)


func _takes(helper: int, patient: int) -> float:
	return BY_SELF if helper == patient else (WAKING if down(patient) else BY_FRIEND)


func _treat(helper: int, patient: int) -> void:
	var p := of(patient)
	var was_down: bool = p.down
	p.health = maxf(p.health, AFTER_SELF if helper == patient else (AFTER_WAKING if was_down else AFTER_FRIEND))
	p.bleed = 0.0
	p.down = false
	p.dressed = true
	_stop(helper)
	_tell(patient, WOKEN if was_down else DRESSED, helper)


func _stop(helper: int) -> void:
	_work.erase(helper)
	if helping.has(helper):
		var now := helping.duplicate()
		now.erase(helper)
		helpers.rpc(now)


## Someone starts helping a patient, or stops when the number is 0.
@rpc("any_peer", "call_local", "reliable")
func ask_to_help(patient: int) -> void:
	var sender := multiplayer.get_remote_sender_id()
	Net.receive(true, func() -> void:
		if not Net.is_host() or not game.crew.has(sender):
			return
		if patient == 0:
			_stop(sender)
		else:
			start_help(sender, patient))


func start_help(helper: int, patient: int) -> void:
	if can_help(helper, patient, 0.4):
		_work[helper] = 0.0
		var now := helping.duplicate()
		now[helper] = patient
		helpers.rpc(now)


# --- messages from the host --------------------------------------------------

@rpc("authority", "call_local", "reliable")
func helpers(now: Dictionary) -> void:
	if Net.is_host():
		helping = now
	else:
		Net.receive(true, func() -> void: helping = now)


@rpc("authority", "call_local", "reliable")
func changed(id: int, state: Array, what: int, by: int) -> void:
	var show := func() -> void:
		var p := of(id)
		hits += maxi(state[4] - p.times, 0)      # the host has counted already
		p.health = state[0]
		p.bleed = state[1]
		p.down = state[2]
		p.dressed = state[3]
		p.times = state[4]
		treated += int(what in [DRESSED, WOKEN])
		faints += int(what == FAINTED)
		_show(id)
		_announce(id, what, by)
	if Net.is_host():
		show.call()
	else:
		Net.receive(true, show)


func _show(id: int) -> void:
	if not game.crew.has(id):
		return
	var member: CrewMember = game.crew[id]
	member.set_down(people[id].down)
	member.dressed = people[id].dressed


func _announce(id: int, what: int, by: int) -> void:
	var mine := id == Net.my_id()
	if game.crew.has(id):
		var at: Vector3 = game.crew[id].shown_position() + Vector3(0, 1.0, 0)
		if what == HIT or what == FAINTED:
			game.combat._play_at(GunSound.body(), at, 0.0 if mine else -4.0, 4.0)
	if mine and what == BURNED and _screen:
		_screen.flash()
	if mine and what in [HIT, FAINTED]:
		game.combat.shake = 1.0
		if _screen:
			_screen.flash()
	if game._hud == null:
		return
	var who: String = game.roster.get(id, "Someone")
	var helper: String = "You" if by == Net.my_id() else str(game.roster.get(by, "Someone"))
	match what:
		HIT: game._hud.notice("You are hit" if mine else "%s is hit" % who)
		BURNED: game._hud.notice("The fire is burning you. Get away from it" if mine else "%s is burned" % who)
		FAINTED: game._hud.notice("You passed out" if mine else "%s passed out" % who)
		CAME_TO: game._hud.notice("You came to" if mine else "%s came to" % who)
		DRESSED:
			if by == id:
				game._hud.notice("Your wound is bandaged. A crewmate can do better" if mine else "%s bandaged a wound" % who)
			else:
				game._hud.notice("%s bandaged %s" % [helper, "you" if mine else who])
		WOKEN: game._hud.notice("%s brought %s round" % [helper, "you" if mine else who])


# --- every frame, on every PC --------------------------------------------------

func can_help(helper: int, patient: int, slack := 0.0) -> bool:
	if not game.crew.has(helper) or not people.has(patient) or not game.crew.has(patient) or down(helper):
		return false
	var p: Dictionary = people[patient]
	if helper == patient:
		return p.bleed > 0.0
	return not game.crew[helper].seated and (p.down or p.bleed > 0.0 or p.health < AFTER_FRIEND - 10.0) \
		and _away(helper, patient) < REACH + slack


func _away(helper: int, patient: int) -> float:
	var from: Vector3 = game.crew[helper].shown_position()
	var member: CrewMember = game.crew[patient]
	var spots: Array[Vector3] = [member.shown_position()]
	if member.seated:
		spots.append(game.hull.stations[member.station].exit)
	var out := INF
	for at in spots:
		if absf(at.y - from.y) < 1.5 or member.seated:
			out = minf(out, Vector2(at.x - from.x, at.z - from.z).length())
	return out


## Who I could treat right now: first someone passed out, then a friend who is
## bleeding, then my own wound, then a friend who is only weak.
func patient_near() -> int:
	var me := Net.my_id()
	var best := 0
	var least := INF
	for id: int in people:
		if not can_help(me, id):
			continue
		var p: Dictionary = people[id]
		var rank := 20.0 if id == me else (0.0 if p.down else (10.0 if p.bleed > 0.0 else 30.0)) + _away(me, id)
		if rank < least:
			least = rank
			best = id
	return best


## Called all the time with whether my key is down.
func hold(pressed: bool) -> void:
	if pressed and not _held:
		var patient := patient_near()
		if patient == 0:
			return
		_my_work = 0.0
		ask_to_help.rpc_id(1, patient)
	elif not pressed and _held:
		ask_to_help.rpc_id(1, 0)
	_held = pressed


## My hands are full with a bandage.
func busy() -> bool:
	return helping.has(Net.my_id())


func update(delta: float) -> void:
	var me := Net.my_id()
	for id: int in people:
		var p: Dictionary = people[id]
		if not Net.is_host() and p.bleed > 0.0:
			p.health = maxf(p.health - p.bleed * delta, 1.0)      # the host says when it is too much
		if game.crew.has(id):
			game.crew[id].pace = lerpf(0.5, 1.0, strength(id))
	_my_work = _my_work + delta if busy() else 0.0
	if _screen:
		if busy() and _hands == null:
			_hands = AidHands.new(game.hull)
			game._camera.add_child(_hands)
		elif not busy() and _hands != null:
			_hands.queue_free()
			_hands = null
		var p: Dictionary = people.get(me, {})
		_screen.show_state(clampf(1.0 - p.health / WEAK_BELOW, 0.0, 1.0) if p else 0.0, p.get("bleed", 0.0), p.get("down", false), delta)


## A wounded person cannot hold still. This moves the view, and the guns with it.
func sway(mine: CrewMember, delta: float) -> void:
	var weak := 1.0 - strength(mine.id)
	if weak <= 0.0:
		return
	var t := Net.now()
	mine.look_yaw += (sin(t * 1.3) + 0.6 * sin(t * 2.9 + 1.0)) * 0.060 * weak * delta
	mine.look_pitch += (sin(t * 1.7 + 2.0) + 0.6 * sin(t * 3.7)) * 0.050 * weak * delta
	mine.limit_look()


## What to tell me at the bottom of the screen, or nothing.
func prompt() -> String:
	var me := Net.my_id()
	if down(me):
		return "You passed out. A crewmate can bring you round"
	if busy():
		var patient: int = helping[me]
		var part := clampi(roundi(_my_work / _takes(me, patient) * 10.0), 0, 10)
		return "%s   %s" % ["Bandaging your wound" if patient == me else "Treating %s" % game.roster.get(patient, "a crewmate"), "|".repeat(part) + ".".repeat(10 - part)]
	for helper: int in helping:
		if helping[helper] == me:
			return "%s is treating you" % game.roster.get(helper, "A crewmate")
	var near := patient_near()
	if near == 0:
		return ""
	if near == me:
		return "You are bleeding. Hold H to bandage it"
	return "Hold H to %s %s" % ["bring round" if down(near) else "treat", game.roster.get(near, "your crewmate")]


## The others who need help, one per line.
func crew_list() -> String:
	var out: Array[String] = []
	for id: int in people:
		if id == Net.my_id() or not game.crew.has(id):
			continue
		var p: Dictionary = people[id]
		if not p.down and p.bleed <= 0.0:
			continue
		var station: String = game.crew[id].station
		var place: String = " (%s)" % game.hull.stations[station].label if station != "" else ""
		out.append("%s%s %s" % [game.roster.get(id, "Someone"), place, "is unconscious" if p.down else "is bleeding"])
	return "\n".join(out)
