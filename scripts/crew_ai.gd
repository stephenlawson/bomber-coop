class_name CrewAI
extends Node
## The AI crew. Fills every seat that no player has, on the host's PC only;
## everyone else sees them like any other crewmate.
##
## Each one has a job: work a seat, go to a seat, or go and help somebody. Twice
## a second the crew sorts out who does what: the most important empty seat gets
## the nearest person doing something less important. So when the pilot passes
## out somebody takes the controls, and somebody else fetches the bandages.
## AI crewmates have numbers below zero.

const EVERY := 0.4
const SEND_EVERY := 1.0 / 30.0
const NAMES := ["Harris", "Novak", "Reilly", "Sutter", "Moretti", "Lindqvist", "Doyle", "Abbott", "Kowalski", "Ramsey", "Beck", "Whitlock", "Garza", "Tully"]
const SKILLS := [0.25, 0.55, 0.85]
const FIELDS := 7
const NEAR := 1900.0          # meters. Fighters this close mean a fight

enum { NOTHING, SEAT, AID, FIRE, AMMO }


class Mind:
	var id := 0
	var member: CrewMember
	var gunner: Gunner
	var home := ""             # the seat they started in
	var job := NOTHING
	var seat := ""             # where they are going
	var patient := 0
	var fire := -1             # which one to put out, and with which extinguisher
	var tool := -1
	var box := -1              # which ammunition to bring, and where to
	var feed := ""
	var left := ""            # the seat to come back to after that
	var route: Array[Dictionary] = []
	var climb := 0.0
	var aided := 0.0           # seconds beside the patient
	var hurt_for := 0.0
	var steady := randf() * 50.0


var game: Node
var on := false
var skill := 1                 # which of SKILLS
var minds: Dictionary = {}     # id -> Mind

var _pilot: AutoPilot
var _firemen: FireFighter
var _runners: AmmoRunner
var _tick := 0.0
var _send := 0.0
var _calm := 0.0               # seconds since the last fighter was near
var _danger := 0.0             # seconds left to keep their heads down
var _empty: Dictionary = {}    # seat -> seconds without anybody able
var _last: Dictionary = {}     # seat -> who had it last
var _rolling := false          # the pilot has decided to take off
var _waited := 0.0
var _said := 0.0
var _heading := 0.0            # in free flight the pilot keeps flying the way it was left
var _height := 0.0
var _flew := 0                 # who had the controls a moment ago
var _drop_at := Vector2.ZERO   # how far off the bombardier aims this time
var _runs := 0                 # times past the target
var _over := false
var _runs_at := 0


func _ready() -> void:
	_pilot = AutoPilot.new(game)
	_firemen = FireFighter.new(self)
	_runners = AmmoRunner.new(self)


static func is_ai(id: int) -> bool:
	return id < 0


# --- who is aboard -----------------------------------------------------------

func _wanted() -> int:
	return maxi(game.hull.crew_seats.size() - _people(), 0) if on else 0


func _people() -> int:
	var out := 0
	for id: int in game.roster:
		out += int(id > 0)
	return out


## The flight starts, with everyone in place but the least important seat.
func begin() -> void:
	minds.clear()
	_rolling = false
	_waited = 0.0
	_runs = 0
	_drop_at = Vector2.INF
	_heading = game.flight.shown.heading
	_height = game.flight.shown.altitude
	var many := _wanted()
	if many == 0:
		return
	var roster: Dictionary = game.roster.duplicate()
	var names := NAMES.duplicate()
	names.shuffle()
	var ids: Array[int] = []
	for i in many:
		ids.append(-1 - i)
		roster[ids[i]] = names[i]
	game.roster_changed.rpc(roster)
	for id in ids:
		_add_mind(id)
	_sit_down()


## Puts everyone who stands about straight into a seat, best seats first.
func _sit_down() -> void:
	var seats: Dictionary = game.seats.duplicate()
	var free := minds.keys().filter(func(id: int) -> bool: return seats.find_key(id) == null)
	for station: String in game.hull.crew_seats:
		if free.is_empty():
			break
		if not seats.has(station):
			seats[station] = free.pop_front()
	game.set_seats(seats)
	for mind: Mind in minds.values():
		mind.home = mind.member.station
		_drop_job(mind)


func _add_mind(id: int) -> void:
	var mind := Mind.new()
	mind.id = id
	mind.member = game.crew[id]
	mind.member.puppet = true
	mind.gunner = Gunner.new(game, mind.member, clampf(SKILLS[skill] + randf_range(-0.10, 0.10), 0.05, 0.95))
	minds[id] = mind


## Somebody joined or left.
func rebalance(left_seat := "") -> void:
	if not Net.is_host() or minds.is_empty() and left_seat == "" and _wanted() > 0:
		return
	while minds.size() > _wanted():
		var least := INF
		var out: Mind
		for mind: Mind in minds.values():
			var use := _worth(mind.member.station) + (5.0 if mind.job in [AID, FIRE, AMMO] else 0.0)
			if game.wounds.dead(mind.id):
				use = -1.0
			if use < least:
				least = use
				out = mind
		game.leave_seat(out.id)
		minds.erase(out.id)
		var fewer: Dictionary = game.roster.duplicate()
		fewer.erase(out.id)
		game.roster_changed.rpc(fewer)
	while minds.size() < _wanted():
		var id := -1
		while game.roster.has(id):
			id -= 1
		var free := NAMES.filter(func(n: String) -> bool: return not n in game.roster.values())
		var more: Dictionary = game.roster.duplicate()
		more[id] = free.pick_random() if free else "Crewman"
		game.roster_changed.rpc(more)
		_add_mind(id)
		if left_seat != "" and not game.seats.has(left_seat):
			game._give_seat(id, left_seat)
		minds[id].home = minds[id].member.station


## A new mission on the same flight.
func restart() -> void:
	_rolling = false
	_waited = 0.0
	_runs = 0
	_drop_at = Vector2.INF
	if Net.is_host() and not minds.is_empty():
		_sit_down()


func clear() -> void:
	minds.clear()


## Says something everybody can read.
func _say(id: int, text: String) -> void:
	var station: String = game.crew[id].station if game.crew.has(id) else ""
	var who: String = (game.hull.stations[station].label as String).capitalize() if station != "" else str(game.roster.get(id, "Crew"))
	game.crew_says.rpc("%s: %s" % [who, text])


# --- who does what -------------------------------------------------------------

## How much a seat matters right now.
func _worth(station: String) -> float:
	if station == "" or not game.hull.stations.has(station):
		return 0.0
	var m: Mission = game.mission
	var guns: bool = game.hull.stations[station].has("turrets")
	var dry: bool = guns and game.ammo.seat_dry(station)
	if game.hull.stations[station].get("mends", false) and game.engine_fires.needs_somebody():
		return 3.0
	match station:
		"pilot":
			return 10.0
		"bombardier":
			if m.on and m.bombs > 0 and m.step in [Mission.OUTBOUND, Mission.BOMB_RUN] and Land.target_distance(game.flight.shown) < 14000.0 * Mission.wide():
				return 8.0
			return 0.60 if not dry else 0.20
		"engineer":
			return 0.50 + 1.5 * (1.0 - _worst_engine())
		"navigator":
			return 0.12
		"radio":
			return 0.40
		"top":
			return 1.0 if not dry else 0.25
		"tail":
			return 0.95 if not dry else 0.20
	return (0.85 if not dry else 0.20) if guns else 0.3


func _worst_engine() -> float:
	var out := 1.0
	for one: float in game.combat.engines:
		if one > 0.0:
			out = minf(out, one)
	return out


func _in_front() -> bool:
	var back: Basis = game.flight.shown.basis().inverse()
	for f: Fighter in game.combat.fighters.values():
		var way: Vector3 = back * f.shown_at
		if f.phase in [Fighter.FORM, Fighter.RUN] and way.length() < NEAR and -way.z > absf(way.x) * 0.9:
			return true
	return false


func _fighting() -> bool:
	for f: Fighter in game.combat.fighters.values():
		if f.phase in [Fighter.FORM, Fighter.RUN, Fighter.BREAK, Fighter.UNDER] and f.shown_at.length() < NEAR:
			return true
	return false


## Whether the seat has nobody who can work it, so that somebody should.
func _vacant(station: String) -> bool:
	if station == Goblin.SEAT:
		return false              # only for players
	var who: int = game.seats.get(station, 0)
	if who == 0:
		return true
	if not game.wounds.down(who):
		return false
	if game.wounds.dead(who):
		return true
	# Whoever passed out is brought round where they sit, unless it cannot wait.
	return station == "pilot" or _worth(station) >= 5.0 or is_ai(who) and _calm < 4.0 and _worth(station) > 0.7


func _direct() -> void:
	var fight := _fighting()
	_calm = 0.0 if fight else _calm + EVERY
	for station: String in game.hull.stations:
		var who: int = game.seats.get(station, 0)
		if _vacant(station):
			_empty[station] = _empty.get(station, 0.0) + EVERY
		else:
			_empty[station] = 0.0
			_last[station] = who
	for mind: Mind in minds.values():
		if game.wounds.down(mind.id) or mind.job == SEAT and not _vacant(mind.seat) or mind.job == AID and not _needs_help(mind.patient) \
				or mind.job == FIRE and not game.fires.burning.has(mind.fire):
			_drop_job(mind)
	_firemen.plan()
	_runners.plan(fight, _calm)
	_plan_aid(fight)
	_plan_seats()
	if not fight and _calm > 10.0:
		_go_home()


func _drop_job(mind: Mind) -> void:
	if mind.job == AID and game.wounds.helping.has(mind.id):
		game.wounds._stop(mind.id)
	mind.job = NOTHING
	mind.seat = ""
	mind.patient = 0
	mind.fire = -1
	mind.tool = -1
	mind.box = -1
	mind.feed = ""
	mind.route.clear()
	mind.climb = 0.0
	mind.aided = 0.0


func _needs_help(id: int) -> bool:
	return game.crew.has(id) and game.wounds.people.has(id) and not game.wounds.dead(id) and (game.hull.title == "b17" or game.hull.level(game.crew[id].shown_position()) == 0) and (game.wounds.down(id) or game.wounds.of(id).bleed > 0.0)


func _able(mind: Mind) -> bool:
	return not game.wounds.down(mind.id) and not game.wounds.helping.has(mind.id)


## What someone would leave behind by taking on something else.
func _doing(mind: Mind) -> float:
	if mind.job == AID:
		return 2.0
	if mind.job == FIRE:
		return 4.0
	if mind.job == AMMO:
		return 0.9
	return _worth(mind.seat if mind.job == SEAT else mind.member.station)


func _plan_aid(fight: bool) -> void:
	var out := 0
	for mind: Mind in minds.values():
		out += int(mind.job == AID)
	var waiting: Array[int] = []
	for id: int in game.wounds.people:
		if _needs_help(id) and not _is_helped(id):
			waiting.append(id)
	waiting.sort_custom(func(a: int, b: int) -> bool: return _urgency(a) > _urgency(b))
	for id in waiting:
		if out >= (2 if fight else 4):
			return
		var is_down: bool = game.wounds.down(id)
		var best: Mind
		# The lightly hurt only get help from somebody close by. They can also help themselves.
		var least := 60.0 if is_down else (26.0 if not is_ai(id) else 12.0)
		for mind: Mind in minds.values():
			if mind.id == id or not _able(mind) or mind.job in [AID, FIRE] or mind.member.station == "pilot" or _worth(mind.member.station) >= 5.0 or mind.seat == "pilot":
				continue
			var cost := _seconds(_way(mind.member, game.crew[id])) + _doing(mind) * (9.0 if fight else 2.0) + (15.0 if game.wounds.of(mind.id).bleed > 0.0 else 0.0)
			if cost < least:
				least = cost
				best = mind
		if best == null:
			continue
		out += 1
		_drop_job(best)
		best.job = AID
		best.patient = id
		if best.member.station != "":
			game._give_seat(best.id, "")
		best.route = _way(best.member, game.crew[id])
		if is_down or not is_ai(id):
			game.crew_says.rpc("%s is going to help %s" % [game.roster[best.id], game.roster.get(id, "a crewmate")])


func _urgency(id: int) -> float:
	# Whoever has the least time left comes first.
	return (10.0 + (20.0 - game.wounds.time_left(id) * 0.1 if game.wounds.of(id).bleed > 0.0 else 0.0) if game.wounds.down(id) else 0.0) + (5.0 if id > 0 else 0.0) + (3.0 if game.crew[id].station == "pilot" else 0.0)


func _is_helped(id: int) -> bool:
	if game.wounds.helping.values().has(id):
		return true
	for mind: Mind in minds.values():
		if mind.job == AID and mind.patient == id:
			return true
	return false


func _plan_seats() -> void:
	var free: Array[String] = []
	for station: String in game.hull.stations:
		if not _vacant(station) or _worth(station) < 0.1:
			continue
		if minds.values().any(func(m: Mind) -> bool: return m.job == SEAT and m.seat == station):
			continue
		if minds.values().any(func(m: Mind) -> bool: return m.job in [FIRE, AMMO] and m.left == station):
			continue
		# A player who gets up may come right back.
		var patience := 1.0
		var before: int = _last.get(station, 0)
		if before > 0 and not game.wounds.down(before) and game.crew.has(before) and not game.crew[before].seated:
			patience = 2.0 if station == "pilot" else 7.0
		if _empty.get(station, 0.0) >= patience:
			free.append(station)
	free.sort_custom(func(a: String, b: String) -> bool: return _worth(a) > _worth(b))
	for station in free:
		var best: Mind
		var least := INF
		for mind: Mind in minds.values():
			if not _able(mind) or mind.job == AID and station != "pilot" or _doing(mind) > maxf(_worth(station) - 0.18, 0.0):
				continue
			var cost := _seconds(_route(_standing_at(mind.member), game.hull.stations[station].exit)) + _doing(mind) * 9.0 - (6.0 if mind.home == station else 0.0)
			if cost < least:
				least = cost
				best = mind
		if best:
			_send_to(best, station)


func _send_to(mind: Mind, station: String) -> void:
	_drop_job(mind)
	var from := _standing_at(mind.member)
	if mind.member.station != "":
		game._give_seat(mind.id, "")
	mind.job = SEAT
	mind.seat = station
	mind.route = _route(from, game.hull.stations[station].exit)


## In quiet moments everyone goes back to where they belong.
func _go_home() -> void:
	for mind: Mind in minds.values():
		if mind.job == NOTHING and _able(mind) and mind.home != "" and mind.member.station != mind.home and not game.seats.has(mind.home) \
				and _worth(mind.member.station) <= _worth(mind.home) + 0.01 and _empty.get(mind.home, 0.0) > 7.0:
			_send_to(mind, mind.home)
			return


# --- finding the way -------------------------------------------------------------

func _standing_at(member: CrewMember) -> Vector3:
	return game.hull.stations[member.station].exit if member.seated else member.position


func _way(from: CrewMember, to: CrewMember) -> Array[Dictionary]:
	return _route(_standing_at(from), _standing_at(to) if to.seated else to.shown_position())


## Along the aisle: the points to walk to, and which of them take climbing.
func _route(from: Vector3, to: Vector3) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if from.distance_to(to) < 0.7:
		out.append({"at": to})
		return out
	var aisle: Array[Dictionary] = game.hull.walkway
	var a := _closest(from)
	var b := _closest(to)
	out.append({"at": a[1]})
	for k in range(a[0] + 1, b[0] + 1):
		out.append({"at": aisle[k].at, "climb": aisle[k].get("climb", false)})
	for k in range(a[0], b[0], -1):
		out.append({"at": aisle[k].at, "climb": k < a[0] and aisle[k + 1].get("climb", false)})
	out.append({"at": b[1]})
	# Crossing from one stretch to the next may be a climb too.
	if b[0] < a[0] and aisle[b[0] + 1].get("climb", false):
		out[-1].climb = true
	out.append({"at": to})
	return out


## The nearest spot on the aisle, as [stretch, place].
func _closest(at: Vector3) -> Array:
	var aisle: Array[Dictionary] = game.hull.walkway
	var best := [0, aisle[0].at]
	var least := INF
	for i in aisle.size() - 1:
		if aisle[i + 1].get("climb", false):
			continue
		var on_it := Geometry3D.get_closest_point_to_segment(at, aisle[i].at, aisle[i + 1].at)
		var far := Vector3(on_it.x - at.x, (on_it.y - at.y) * 0.7, on_it.z - at.z).length()
		if far < least:
			least = far
			best = [i, on_it]
	return best


func _seconds(route: Array[Dictionary]) -> float:
	var out := 0.0
	for i in range(1, route.size()):
		if route[i].get("climb", false):
			out += 0.8
		else:
			var from: Vector3 = route[i - 1].at
			out += from.distance_to(route[i].at) / (CrewMember.CRAWL_SPEED if game.hull.is_crawl(from) else CrewMember.HURRY_SPEED)
	return out


## Moves them along. True on arrival.
func _walk(mind: Mind, delta: float, close := 0.02) -> bool:
	var member := mind.member
	if mind.route.is_empty():
		return true
	var next := mind.route[0]
	if next.get("climb", false):
		mind.climb += delta
		if mind.climb > 0.7:
			mind.climb = 0.0
			member.place(next.at)
			member.crawling = game.hull.is_crawl(next.at)
			mind.route.pop_front()
		return mind.route.is_empty()
	var way: Vector3 = next.at - member.position
	var last := mind.route.size() == 1
	member.crawling = game.hull.is_crawl(member.position)
	var speed: float = (CrewMember.CRAWL_SPEED if member.crawling else CrewMember.HURRY_SPEED * 0.85) * member.pace
	if game.hull.stoop(member.position) > 0.0:
		speed = CrewMember.STOOP_SPEED * member.pace
	if member.burden:
		speed = minf(speed, CrewMember.LUG_SPEED * member.pace)
	if way.length() <= maxf(speed * delta, close if last else 0.02):
		if not last or close <= 0.02:
			member.glide(next.at)
		mind.route.pop_front()
		return mind.route.is_empty()
	member.glide(member.position + way.normalized() * speed * delta)
	if Vector2(way.x, way.z).length() > 0.05:
		member.look_yaw = rotate_toward(member.look_yaw, atan2(-way.x, -way.z), 5.0 * delta)
	member.look_pitch = move_toward(member.look_pitch, -0.1, delta)
	return false


# --- every step ------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if minds.is_empty() or not game._aboard or not Net.is_host():
		return
	_tick -= delta
	if _tick <= 0.0:
		_tick = EVERY
		_direct()
	_feel_danger(delta)
	if game.pilot_id != _flew:
		_flew = game.pilot_id
		_heading = game.flight.shown.heading
		_height = maxf(game.flight.shown.altitude, 300.0)
	var busy := {}
	for mind: Mind in minds.values():
		if mind.gunner.target != 0:
			busy[mind.gunner.target] = busy.get(mind.gunner.target, 0) + 1
	for mind: Mind in minds.values():
		_act(mind, delta, busy)
	_send += delta
	if _send >= SEND_EVERY - 0.001 and Net.is_online():
		_send = 0.0
		var data := PackedFloat32Array()
		for mind: Mind in minds.values():
			data.append(mind.id)
			data.append_array(mind.member.pack())
		game.ai_update.rpc(data, Net.now())


func _feel_danger(delta: float) -> void:
	_danger = 1.0 if Args.has("danger") else _danger - delta
	for f: Fighter in game.combat.fighters.values():
		if f.firing:
			_danger = 1.6
	if game.mission.on and game.flak.in_reach(game.flight.shown) and game.flak.aim > 0.15:
		_danger = maxf(_danger, 0.5)


func _act(mind: Mind, delta: float, busy: Dictionary) -> void:
	var member := mind.member
	member.firing = false
	member.ducked = false
	member.glide(member.position)
	var flying := member.station == "pilot"
	if game.wounds.down(mind.id):
		mind.gunner.target = 0
		if flying:
			_hands_off()
		return
	if game.wounds.helping.has(mind.id):
		var patient: int = game.wounds.helping[mind.id]
		if patient != mind.id and game.crew.has(patient):
			_face(member, game.crew[patient].shown_position() + Vector3(0, 0.3, 0), delta)
		if flying:
			_hands_off()
		return
	if mind.job == NOTHING and _bandage(mind, delta):
		return
	match mind.job:
		SEAT:
			if _walk(mind, delta) and _vacant(mind.seat):
				var before: int = game.seats.get(mind.seat, 0)
				var station := mind.seat
				_drop_job(mind)
				game._give_seat(mind.id, station)
				if station == "pilot" or before != 0:
					game.crew_says.rpc("%s takes over as %s" % [game.roster[mind.id], game.hull.stations[station].label])
		AID:
			_attend(mind, delta)
		FIRE:
			_firemen.work(mind, delta)
		AMMO:
			_runners.work(mind, delta)
		_:
			if member.seated:
				_work(mind, delta, busy)
			else:
				# No seat left, so stay out of the way.
				member.ducked = _danger > 0.0
	game.wounds.sway(member, delta)


## Looks after their own wound when nobody comes and nothing more pressing is going on.
func _bandage(mind: Mind, delta: float) -> bool:
	if game.wounds.of(mind.id).bleed <= 0.0:
		mind.hurt_for = 0.0
		return false
	mind.hurt_for += delta
	var s: FlightState = game.flight.shown
	var station := mind.member.station
	if station == "pilot" and game.mission.on and s.altitude < 300.0 or station == "bombardier" and _bombing() and Land.target_distance(s) < 3500.0 * Mission.wide():
		return false
	var health: float = game.wounds.of(mind.id).health
	var shooting := mind.gunner.target != 0 and health > 40.0
	if mind.hurt_for < (3.0 if not shooting else 14.0) or _is_helped(mind.id) and health > 25.0:
		return false
	game.wounds.start_help(mind.id, mind.id)
	mind.hurt_for = 0.0
	return true


func _attend(mind: Mind, delta: float) -> void:
	var patient: CrewMember = game.crew.get(mind.patient)
	if patient == null:
		return
	var arrived := _walk(mind, delta, 0.75)
	if game.wounds.can_help(mind.id, mind.patient, -0.15) and (arrived or patient.seated or game.wounds._away(mind.id, mind.patient) < 0.95):
		mind.route.clear()
		_face(mind.member, patient.shown_position() + Vector3(0, 0.3, 0), delta)
		mind.aided += delta
		if mind.aided > 0.4:
			mind.aided = 0.0
			game.wounds.start_help(mind.id, mind.patient)
	elif arrived:
		mind.route = _way(mind.member, patient)      # they have moved
		if _seconds(mind.route) < 0.05:
			_drop_job(mind)


func _face(member: CrewMember, at: Vector3, delta: float) -> void:
	var way := at - member.eye_transform().origin
	member.look_yaw = rotate_toward(member.look_yaw, atan2(-way.x, -way.z), 4.0 * delta)
	member.look_pitch = move_toward(member.look_pitch, clampf(atan2(way.y, Vector2(way.x, way.z).length()), -1.1, 0.4), 2.0 * delta)


# --- at their posts ----------------------------------------------------------------

func _work(mind: Mind, delta: float, busy: Dictionary) -> void:
	var member := mind.member
	if member.station == "pilot":
		mind.gunner.target = 0
		_fly(mind, delta)
	elif member.station == "bombardier" and _bombing():
		mind.gunner.target = 0
		member.look_yaw = rotate_toward(member.look_yaw, 0.0, delta)
		member.look_pitch = move_toward(member.look_pitch, -0.45, delta)
		_bomb(mind, delta)
	elif member.hull.stations[member.station].has("turrets"):
		if member.station == "bombardier" and game.mission.doors_open and not game.mission.dropping:
			game.mission.set_doors(false)
		# Shares the sky with the others, itself not counted.
		var others := busy.duplicate()
		if mind.gunner.target != 0:
			others[mind.gunner.target] -= 1
		mind.gunner.drive(delta, others)
		member.ducked = mind.gunner.target == 0 and _danger > 0.0 and game.wounds.strength(mind.id) < 0.6
	else:
		# Busy with charts and dials, with a glance up now and then.
		member.ducked = _danger > 0.0
		mind.steady += delta
		var face: float = member.hull.stations[member.station].get("face", 0.0)
		var up := sin(mind.steady * 0.23) > 0.75
		member.look_yaw = lerp_angle(member.look_yaw, face + sin(mind.steady * 0.31) * (0.7 if up else 0.18), 1.0 - exp(-delta * 1.5))
		member.look_pitch = lerpf(member.look_pitch, 0.05 if up else -0.45, 1.0 - exp(-delta * 1.5))


func _hands_off() -> void:
	game.flight.stick = Vector2.ZERO
	game.flight.throttle_change = 0.0
	game.flight.brake = 0.0


func _fly(mind: Mind, delta: float) -> void:
	var m: Mission = game.mission
	var s: FlightState = game.flight.shown
	mind.steady += delta
	mind.member.look_yaw = lerp_angle(mind.member.look_yaw, sin(mind.steady * 0.21) * 0.5, 1.0 - exp(-delta * 1.2))
	mind.member.look_pitch = lerpf(mind.member.look_pitch, -0.12 + sin(mind.steady * 0.37) * 0.12, 1.0 - exp(-delta * 1.2))
	if not m.on:
		_pilot.cruise(delta, _heading, _height)
		return
	if m.step == Mission.TAKE_OFF and s.ground != FlightState.FLYING and not _may_go(mind, s, delta):
		game.flight.stick = Vector2.ZERO
		game.flight.throttle_change = -1.0
		game.flight.brake = 1.0
		return
	# The bombardier gets the plane for the run: ours at once, a player when they start to steer.
	var bombardier: int = game.seats.get("bombardier", 0)
	var far := Land.target_distance(s)
	var steers: bool = bombardier != 0 and not game.wounds.down(bombardier) and (far < 7500.0 * Mission.wide() if is_ai(bombardier) else m.nudged < 25.0)
	_pilot.fly(delta, true, steers)
	if steers and absf(game.flight.stick.x) < 0.001 and m.nudged > 0.5:
		game.flight.stick.x = clampf(-s.bank * 3.0, -0.6, 0.6)       # keep the wings level meanwhile


## Waits on the runway until every player has sat down somewhere.
func _may_go(mind: Mind, s: FlightState, delta: float) -> bool:
	if _rolling or s.speed > 8.0:
		_rolling = true
		return true
	var standing := 0
	for id: int in game.roster:
		if id > 0 and game.crew.has(id) and not game.crew[id].seated:
			standing += 1
	if standing < _people():
		_waited += delta          # somebody is ready
	_said -= delta
	if standing == 0 and _waited > 4.0 or _waited > 75.0:
		_rolling = true
		_say(mind.id, "Everyone set. Here we go")
	elif _said <= 0.0 and standing > 0:
		_said = 14.0
		_say(mind.id, "Take your stations. We roll when everyone is seated")
	return _rolling


func _bombing() -> bool:
	var m: Mission = game.mission
	return m.on and m.step == Mission.BOMB_RUN and m.bombs > 0 and Land.target_distance(game.flight.shown) < 9000.0 * Mission.wide()


func _bomb(mind: Mind, delta: float) -> void:
	var m: Mission = game.mission
	if _runs_at != m.at:         # another target
		_runs_at = m.at
		_runs = 0
		_over = false
	var s: FlightState = game.flight.shown
	if _drop_at == Vector2.INF:
		# Nobody sets a bombsight perfectly.
		var off := lerpf(60.0, 8.0, mind.gunner.skill) * (5.0 if Mission.high else 1.0)
		_drop_at = Vector2(randfn(0.0, off), randfn(0.0, off))
	var hit := Mission.impact(s)
	var ahead := Vector2(sin(s.heading), -cos(s.heading))
	var to := Mission.aim() + _drop_at - Vector2(hit[0], hit[1])
	var off_line := ahead.angle_to(to)
	var gap := to.dot(ahead)
	var lined_up := absf(off_line) < deg_to_rad(50.0)
	if lined_up and not m.doors_open and to.length() < 5500.0 * Mission.wide():
		m.set_doors(true)
		_say(mind.id, "Doors open. Hold her steady")
	if lined_up and to.length() < 7000.0 * Mission.wide():
		m.nudge.rpc_id(game.flying_id(), clampf(off_line * 6.0, -1.0, 1.0) if to.length() > 500.0 else 0.0)
	# One stick on each half of the target.
	var aim := m.along()
	if gap < aim and gap > aim - 160.0 and absf(to.cross(ahead)) < (170.0 if _runs < 2 else 600.0) * Mission.wide() and m.doors > 0.95:
		if m.release(s.pack()):
			_drop_at = Vector2.INF
			if Bombs.atomic(Mission.kind):
				_say(mind.id, "Bomb away. She is all yours, get us out of here")
	var past := gap < -300.0
	if past and not _over:
		_runs += 1
		_say(mind.id, "Missed the line. We have to go round again")
	_over = past
