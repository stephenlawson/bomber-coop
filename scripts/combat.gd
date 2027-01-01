class_name Combat
extends Node
## Turrets, enemy fighters and battle damage.
##
## The host flies the fighters and decides what their bullets hit. Each gunner's
## own PC decides what the gunner hits, using exactly what was on that screen, so
## good shooting counts even on a slow connection.

const SEND_EVERY := 1.0 / 30.0
const GUN_SPEED := 880.0             # meters per second
const TURRET_EVERY := 0.045          # two barrels taking turns
const FIGHTER_EVERY := 0.055
const GUN_REACH := 1.9               # and at most when it is only on its way to the ground
const GUN_RANGE := 1.25              # seconds a bullet stays dangerous
const HELP_ANGLE := deg_to_rad(6.0)  # the sight computer picks fighters this close to the middle
const MOST_LEAD := deg_to_rad(1.2)   # how much a gun held by hand may shoot aside of its own barrel
const WINGS := 6.0                   # half the span of our own fighters, with some room
const HIT_DAMAGE := 9.0
const ENGINE_DAMAGE := 0.085
const SPLINTER_DAMAGE := 0.18
const LAST_ENGINES := 0.36      # power fades below 0.35
const TEAR := 0.0020            # what a machine gun round does to a wing or the tail
const SPLINTER_TEAR := 0.006
const CANNON := 0.2             # this many of their hits are cannon shells
const SHELL := 3.0              # and those do so much more harm
## A Nick's shells: how much more they do to an engine, and to a wing or the tail.
const HEAVY := {Shots.SHELL20: [2.0, 2.3], Shots.SHELL37: [7.0, 24.0]}
const FIELDS := 13
const HEADER := 12               # numbers about the bomber before the fighters
const OWN_TEAR := 0.02           # what one of our own heavy rounds does to a wing or the tail
const PISTOL_TEAR := 0.005       # and a pistol round
const PISTOL_ENGINE := 0.03
const WOUNDING := 2.0            # with more attackers than this, fewer of their bullets wound someone
const TURRET_WOUNDING := 3.5     # the same for a round into a turret, which is hard to hit and full of gunner
const THROUGH_METAL := 0.6        # how many rounds into a turret's metal get to the gunner, compared with its glass
const MOST_HOLES := 48
const PLAN_AFTER := 7.0          # seconds after a wave until the next one gets its orders
const TOGETHER := 0.65           # how many of a wave attack from the side it came from
const ESCORT := 3
const MOST := 20                 # fighters at once, as many as fit in one parcel over the network

var game: Node
var fighters: Dictionary = {}        # number -> Fighter
var escorts: Dictionary = {}         # the same for our own
var engines := PackedFloat32Array([1, 1, 1, 1])   # 1 is new, 0 is dead
var damage := Damage.new()           # wings, tail and fuel
var own_hits := 0                    # rounds a gunner put into our own plane
var kills: Dictionary = {}           # player id -> fighters shot down
var hits_taken := 0
var nicks_came := 0
var crept := [0, 0, 0]               # times a Nick started an attack from below, got to fire, and finished it
var shells_taken := 0                # how many of those were 37 mm
var coming := true                   # whether more fighters will show up
var shake := 0.0
var rounds_fired := 0
var rounds_hit := 0
var spawned := 0
var aims: Dictionary = {}            # turret -> which station has it now
var blocked := false                 # my trigger is down but no gun can fire there

var _shots := Shots.new()
var _smoke := Smoke.new()
var _ground := GroundHits.new()
var _bounced: Array[Array] = []      # rounds that glanced off something hard: from, speed
var _wait := 20.0
var _count := 0
var _planned: Dictionary = {}        # the next wave: many, from, and whether it was sent
var _since := INF                    # seconds since the last one
var _buffer := SnapshotBuffer.new()
var _send_timer := 0.0
var _plane := Basis.IDENTITY         # how the bomber is turned in the world
var _moving := Vector3.ZERO          # how fast it flies
var _gun_timers: Dictionary = {}
var _bursts: Dictionary = {}         # turret -> rounds since the trigger went down
var _clock := 0.0
var _tracked: Dictionary = {}       # station -> when it last had a fighter in the sight
var _framed := 0.0                   # how wide the fighter in my sight looks
var _speakers: Dictionary = {}       # turret -> AudioStreamPlayer3D
var tally: Dictionary = {}           # id -> [rounds, hits], for the tests
var numbers := 1.0                   # how many fighters come, compared with normal
var _claims: Dictionary = {}         # Vector2i(who, fighter) -> hits not yet reported
var _claim_timer := 0.0
var _stuck_for := 0.0
var _phases: Dictionary = {}
var _call_timer := 0.0
var _smoke_timers := [0.0, 0.0, 0.0, 0.0]
var _leak_timers := [0.0, 0.0]
var _holes: Array[Node3D] = []
var _hole_look: Texture2D
var _scars := PackedVector3Array()   # where the bomber was hit, for people who join later
var _told: Dictionary = {}           # news already passed on
var _scold := 0.0                    # no new warning about shooting ourselves for this long
var _was_dead := [false, false, false, false]


var _wind: AudioStreamPlayer
var _windy := 0.0


func _ready() -> void:
	game.outside.add_child(_shots)
	game.outside.add_child(_smoke)
	game.outside.add_child(_ground)
	# For tests: left wing, right wing, tail, fuel left and right, leaks left and right.
	if Args.has("damaged"):
		damage.unpack(PackedFloat32Array(Array(Args.text("damaged").split_floats(","))))
	if Args.has("engines"):        # their health, one to four
		engines = PackedFloat32Array(Array(Args.text("engines").split_floats(",")))
	_wait = Args.number("first", Difficulty.now().first)
	numbers = Args.number("foes", 1.0)


func reset() -> void:
	for f: Fighter in fighters.values() + escorts.values():
		f.queue_free()
	fighters.clear()
	escorts.clear()
	_planned = {}
	_since = INF
	_shots.clear()
	_smoke.clear()
	_ground.clear()
	_buffer.clear()
	engines.fill(1.0)
	damage.reset()
	_told.clear()
	own_hits = 0
	kills = {}
	hits_taken = 0
	_wait = Difficulty.now().first
	_was_dead.fill(false)
	_clear_holes()


func _reads_bomber() -> void:
	var s: FlightState = game.flight.shown
	_plane = s.basis()
	_moving = -_plane.z * s.speed


# --- the host's side -------------------------------------------------------

func _physics_process(delta: float) -> void:
	if not game._aboard or not Net.is_host():
		return
	_reads_bomber()
	_scold -= delta
	_send_waves(delta)
	var tended := false
	var nose := Basis(Vector3.UP, -game.flight.shown.heading)
	for number: int in fighters.keys():
		var f: Fighter = fighters[number]
		_steer_fighter(f, delta, nose)
		if f.gone:
			f.queue_free()
			fighters.erase(number)
	_fly_escort(delta, nose)
	for station: String in game.seats:
		# Whoever sits where engines get mended, unless they are busy shooting.
		if game.hull.stations[station].get("mends", false) and not game.crew[game.seats[station]].firing:
			_mend(delta * game.wounds.strength(game.seats[station]))
			tended = true
	if game.mission.on and game.mission.step != Mission.OVER:
		damage.burn(delta, game.flight.shown.throttle, engines, _sides(), tended)
	_send_timer += delta
	if _send_timer >= SEND_EVERY - 0.001 and Net.is_online():
		_send_timer = 0.0
		var data := PackedFloat32Array([engines[0], engines[1], engines[2], engines[3], hits_taken]) + damage.pack()
		for f: Fighter in fighters.values() + escorts.values():
			data.append_array(PackedFloat32Array(f.pack()))
		battle_update.rpc(data, Net.now())


func _send_waves(delta: float) -> void:
	_since += delta
	if not coming or not game.mission.fighters_may_come() or game.hull.turrets.is_empty():
		if not _planned.is_empty():
			_planned = {}
			game.radio.wave_gone(false)
		return
	var clear: bool = _still_here() <= Difficulty.now().still
	if _planned.is_empty() and (clear or _since > PLAN_AFTER):
		_plan_wave()
	if not clear:
		return
	if not _planned.sent:
		_planned.sent = true
		game.radio.wave_ordered(_wait)
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = Args.number("pause", Difficulty.now().pause)
	_since = 0.0
	var many: int = _planned.many
	var side: Vector3 = _planned.from
	var nicks: int = _planned.nicks
	nicks_came += nicks
	_planned = {}
	game.radio.wave_gone(true)
	var nose := Basis(Vector3.UP, -game.flight.shown.heading)
	var from: Vector3 = nose * side.normalized()
	var near := Fighter.SLOTS.filter(func(s: Vector3) -> bool: return s.angle_to(side) < 1.0)
	for i in many:
		var f := _add_fighter(_count + 1 + (Nick.FIRST_NUMBER if i >= many - nicks else 0))
		_count += 1
		spawned += 1
		var where: Vector3 = from * (Args.number("distance", 2700.0) + i * 120.0) + nose * Vector3(i * 90.0 - many * 45.0, i % 2 * 60.0, 0.0)
		f.start(where, near.pick_random() if randf() < TOGETHER else Fighter.SLOTS.pick_random(), _moving, i * 2.5)


## The next wave gets its orders, and the radio operator may hear them.
func _plan_wave() -> void:
	var gunners := 0
	for station: String in game.seats:
		if game.hull.stations[station].has("turrets"):
			gunners += 1
	# Every manned gun draws more of them. A few stragglers of the last wave may still be about.
	var many := int(Args.number("fighters", clampi(roundi((3.0 + gunners * 1.05 + randi_range(-1, 1)) * numbers * float(Difficulty.now().many)), 2, MOST)))
	many = mini(many, maxi(MOST - _still_here(), 1))
	# Two Nicks come in place of three others.
	var nicks := int(Args.number("nicks", 0 if Args.has("fighters") else how_many_nicks(many)))
	many = maxi(many - int(nicks * (Nick.COUNTS_AS - 1.0)), nicks) if not Args.has("fighters") else many
	_planned = {"many": many, "nicks": mini(nicks, many), "from": Fighter.SLOTS.pick_random(), "sent": false}
	game.radio.wave_forms(many, _planned.from)


# --- our own fighters ------------------------------------------------------

func send_escort() -> void:
	var nose := Basis(Vector3.UP, -game.flight.shown.heading)
	var side: float = [-1.0, 1.0].pick_random()
	for i in ESCORT:
		var f := _add_fighter(Escort.FIRST_NUMBER + i)
		f.start(nose * Vector3(side * (900.0 + i * 70.0), 420.0 + i * 25.0, -2100.0 - i * 60.0), Vector3.ZERO, _moving, 0.0)


func recall_escort() -> void:
	for f: Escort in escorts.values():
		f.leave()


func _fly_escort(delta: float, nose: Basis) -> void:
	var picks := {}
	for f: Escort in escorts.values():
		if f.prey and is_instance_valid(f.prey):
			picks[f.prey.number] = picks.get(f.prey.number, 0) + 1
	for number: int in escorts.keys():
		var f: Escort = escorts[number]
		if f.phase != Fighter.LEAVE:
			f.choose(fighters.values(), picks)
		f.fly(delta, _moving, nose, game.flight.shown.altitude)
		if f.gone:
			f.queue_free()
			escorts.erase(number)
		elif f.firing and f.prey:
			f.prey.health -= Escort.BITE * delta
			if f.prey.health <= 0.0:
				var blew_up := randf() < 0.3
				f.prey.shoot_down()
				f.prey.gone = blew_up
				game.radio.escort_kills += 1
				shot_down.rpc(f.prey.number, 0, blew_up, kills)
			elif randf() < Escort.FRIGHT * delta:
				f.prey.leave()


## How many still attack.
func _still_here() -> int:
	return fighters.values().filter(func(f: Fighter) -> bool: return not f.phase in [Fighter.LEAVE, Fighter.DOWN]).size()


## Which tank feeds each engine.
func _sides() -> PackedInt32Array:
	var out := PackedInt32Array()
	for hub: Array in game.hull.shape().engines:
		out.append(0 if hub[0] < 0.0 else 1)
	return out


## What the engines give: nothing without fuel.
func running() -> PackedFloat32Array:
	return PackedFloat32Array([0, 0, 0, 0]) if damage.dry() or game.mission.on and game.mission.step == Mission.RESTOCK else engines


## The flight engineer, or the B-17's top gunner, nurses the worst engine back to
## health. One that has stopped stays stopped, and one that burns has to be put out first.
func _mend(delta: float) -> void:
	var worst := -1
	for i in 4:
		if engines[i] > 0.0 and not game.engine_fires.burning.has(i) and (worst < 0 or engines[i] < engines[worst]):
			worst = i
	if worst >= 0:
		engines[worst] = minf(1.0, engines[worst] + 0.010 * delta)


## The ground crew at work: this part of everything they have to do.
func repair(part: float) -> void:
	part *= 1.6                  # done some time before the bombs are
	for i in 4:
		engines[i] = minf(engines[i] + part, 1.0)
	for i in 3:
		damage.torn[i] = maxf(damage.torn[i] - part, 0.0)
	for k in 2:
		damage.leaks[k] = maxf(damage.leaks[k] - part * 4.0, 0.0)
		damage.fuel[k] = minf(damage.fuel[k] + part, 1.0)


## Patched up and ready for the next flight, on every PC.
func mended() -> void:
	for f: Fighter in fighters.values() + escorts.values():
		f.queue_free()
	fighters.clear()
	escorts.clear()
	_planned = {}
	_since = INF
	_wait = Args.number("first", Difficulty.now().first)
	_shots.clear()
	_smoke.clear()
	_buffer.clear()
	engines.fill(1.0)
	damage.reset()
	_told.clear()
	_was_dead.fill(false)
	_clear_holes()


func _clear_holes() -> void:
	for hole in _holes:
		if is_instance_valid(hole):
			hole.queue_free()
	_holes.clear()
	_scars.clear()
	if game.hull.holes:
		game.hull.holes.clear()
	game.hull.glass.clear()


## They give up when the plane is nearly home.
func send_away() -> void:
	for f: Fighter in fighters.values() + escorts.values():
		if f.phase != Fighter.DOWN:
			f.leave()


## Every third one goes for the Goblin while it is out there.
func _steer_fighter(f: Fighter, delta: float, nose: Basis) -> void:
	var g: Goblin = game.goblin
	var high: float = game.flight.shown.altitude
	if not g.here() or g.where != Goblin.FREE or f.number % 3 != 0 or f.phase in [Fighter.LEAVE, Fighter.DOWN] or g.shown_at.length() > 2500.0:
		f.fly(delta, _moving, nose, high)
		return
	# As if the Goblin were the bomber.
	var prey := g.shown_at
	f.at -= prey
	f.fly(delta, _moving + g.shown_speed, Basis(Vector3.UP, Basis(g.shown_turn).get_euler().y), high + prey.y)
	f._before += prey
	f.at += prey + g.shown_speed * delta
	f._bomber_speed = _moving


func how_many_nicks(many: int) -> int:
	return mini(roundi(many * randf_range(0.0, Difficulty.now().nicks)), 4)


func _add_fighter(number: int) -> Fighter:
	var ours := number >= Escort.FIRST_NUMBER
	var f: Fighter = Escort.new() if ours else (Nick.new() if number >= Nick.FIRST_NUMBER else Fighter.new())
	f.number = number
	f.gun_spots = game.hull.gun_spots
	f.tally = crept
	f.others = fighters
	game.outside.add_child(f)
	(escorts if ours else fighters)[number] = f
	return f


## A gunner reports hits on a fighter.
@rpc("any_peer", "call_local", "reliable")
func strike(number: int, times: int) -> void:
	var sender := multiplayer.get_remote_sender_id()
	Net.receive(true, func() -> void:
		if Net.is_host():
			_struck(sender, number, times))


## A pistol round is one of them too, if you can call it that.
@rpc("any_peer", "call_local", "reliable")
func graze(number: int) -> void:
	var sender := multiplayer.get_remote_sender_id()
	Net.receive(true, func() -> void:
		if Net.is_host():
			_struck(sender, number, 1, Sidearm.SCRATCH))


func _struck(by: int, number: int, times: int, harm := HIT_DAMAGE) -> void:
	if not fighters.has(number) or not game.roster.has(by):
		return
	var f: Fighter = fighters[number]
	if f.phase == Fighter.DOWN:
		return
	f.health -= harm * clampi(times, 0, 12) / f.tough
	if f.health <= 0.0:
		var blew_up := randf() < 0.3
		f.shoot_down()
		f.gone = blew_up
		var total := kills.duplicate()
		total[by] = total.get(by, 0) + 1
		shot_down.rpc(number, by, blew_up, total)


func _take_hit(part: String, place: Vector3, kind: int) -> void:
	hits_taken += 1
	var some := SHELL if randf() < CANNON else 1.0
	var harm: Array = HEAVY.get(kind, [some, some])
	_hurt(part, ENGINE_DAMAGE * harm[0] * float(Difficulty.now().engines))
	damage.tear(part, place, TEAR * harm[1] * float(Difficulty.now().harm))
	if kind == Shots.SHELL37:
		shell_hit.rpc(place)
	else:
		bomber_hit.rpc(place)


## A round into a turret, or into glass that stands out from the plane.
func _hit_turret(hit: Dictionary, way: Vector3) -> void:
	hits_taken += 1
	turret_hit.rpc(hit.at)
	break_glass.rpc(hit.marks)
	if randf() < minf(0.7, TURRET_WOUNDING / maxf(_still_here(), 1.0)) * (THROUGH_METAL if hit.metal else 1.0):
		game.wounds.pierce(hit.at, way, randf_range(20.0, 52.0))


func _hurt(part: String, much: float) -> void:
	if not part.begins_with("engine"):
		return
	var i := int(part.trim_prefix("engine"))
	if engines[i] > 0.0:
		wear(i, much)
		game.engine_fires.struck(i, much)


## Takes health from an engine.
func wear(i: int, much: float) -> void:
	var dead := 0
	for k in 4:
		if engines[k] <= 0.0:
			dead += 1
	if game.mission.on:
		engines[i] = maxf(engines[i] - much, 0.0)
		return
	# Free flight goes on for ever, so there two engines always keep running.
	engines[i] = maxf(engines[i] - much, LAST_ENGINES if dead >= 2 and engines[i] > 0.0 else 0.0)
	if dead == 1 and engines[i] <= 0.0:
		for k in 4:
			if engines[k] > 0.0:
				engines[k] = maxf(engines[k], LAST_ENGINES)


## A gunner reports a round of their own that went into our plane. Only guns held
## by hand can do that.
@rpc("any_peer", "call_local", "reliable")
func shoot_self(part: String, place: Vector3) -> void:
	var sender := multiplayer.get_remote_sender_id()
	Net.receive(true, func() -> void:
		if Net.is_host():
			_shot_self(sender, part, place))


func _shot_self(by: int, part: String, place: Vector3) -> void:
	if not game.crew.has(by) or not place.is_finite() or place.length() > 40.0:
		return
	var guns: Array = game.hull.stations.get(game.crew[by].station, {}).get("turrets", [])
	if not guns.any(func(gun: String) -> bool: return game.hull.turrets[gun].get("loose", false)):
		return
	if part in Damage.SURFACES:
		damage.tear(part, place, OWN_TEAR)
	elif part in ["engine0", "engine1", "engine2", "engine3"]:
		_hurt(part, ENGINE_DAMAGE)
	elif part != "body":
		return
	_mark_self(by, part, place)


## A pistol fired aboard went through the skin, or into something outside. Behind
## the wings the control cables run along the walls.
func shot_from_inside(by: int, part: String, place: Vector3) -> void:
	if place.length() > 40.0:
		return
	if part in Damage.SURFACES:
		damage.tear(part, place, PISTOL_TEAR)
	elif part in ["engine0", "engine1", "engine2", "engine3"]:
		_hurt(part, PISTOL_ENGINE)
	elif part != "body":
		return
	elif place.z > 0.0:
		damage.tear("tail", place, PISTOL_TEAR)
	if part == "body":
		game.fires.struck(place)
		var out := Vector3(place.x, place.y - game.hull.middle(place.z), 0.0).normalized() * 0.25
		var glass: Dictionary = game.hull.glass.strike(place + out, place - out)
		if not glass.is_empty():
			break_glass.rpc([glass.marks[0]])
	_mark_self(by, part, place)


func _mark_self(by: int, part: String, place: Vector3) -> void:
	hits_taken += 1
	own_hits += 1
	bomber_hit.rpc(place)
	if _scold <= 0.0:
		_scold = 4.0
		warn_self.rpc(by, part)


@rpc("authority", "call_local", "reliable")
func warn_self(by: int, part: String) -> void:
	var show := func() -> void:
		if game._hud:
			var what := "engine %d" % engine_number(int(part.trim_prefix("engine"))) if part.begins_with("engine") else ("plane" if part == "body" else part)
			game._hud.notice("%s hitting our own %s" % ["You are" if by == Net.my_id() else game.roster.get(by, "Someone") + " is", what])
	if Net.is_host():
		show.call()
	else:
		Net.receive(true, show)


## Splinters of one flak burst: [part, place] for each, and the marks on the glass.
func take_splinters(hits: Array, marks: Array) -> void:
	hits_taken += hits.size()
	if not marks.is_empty():
		break_glass.rpc(marks)
	var places := PackedVector3Array()
	for hit: Array in hits:
		_hurt(hit[0], SPLINTER_DAMAGE * Difficulty.now().engines)
		damage.tear(hit[0], hit[1], SPLINTER_TEAR * Difficulty.now().harm)
		if hit[0] == "body":
			game.fires.struck(hit[1])
		if places.size() < 10:
			places.append(hit[1])
	splinters.rpc(places)


func damage_report() -> String:
	var out: Array[String] = []
	for i in 4:
		if engines[i] <= 0.0:
			out.append("engine %d lost" % engine_number(i))
	for i in 3:
		if damage.torn[i] >= 0.1:
			out.append("%s %d%% torn" % [Damage.SURFACES[i], roundi(damage.torn[i] * 100.0)])
	if game.mission.on:
		out.append("out of fuel" if damage.dry() else "%d%% of the fuel left" % ceili(damage.left() * 100.0))
	if own_hits > 0:
		out.append("%d from our own guns" % own_hits)
	return "%d hits" % hits_taken + (", " + ", ".join(out) if out else "")


# --- messages from the host ------------------------------------------------

@rpc("authority", "unreliable")
func battle_update(data: PackedFloat32Array, sent_at: float) -> void:
	Net.receive(false, func() -> void:
		if data.size() < HEADER or (data.size() - HEADER) % FIELDS != 0:
			return
		var state := {}
		for i in range(HEADER, data.size(), FIELDS):
			state[int(data[i])] = data.slice(i, i + FIELDS)
		_buffer.push(sent_at, state, Net.now())
		engines = data.slice(0, 4)
		hits_taken = int(data[4])
		damage.unpack(data.slice(5, HEADER)))


@rpc("authority", "call_local", "reliable")
func shot_down(number: int, by: int, blew_up: bool, total: Dictionary) -> void:
	var show := func() -> void:
		kills = total
		if game._hud:
			game._hud.notice("%s shot down a fighter" % ("You" if by == Net.my_id() else ("Our escort" if by == 0 else game.roster.get(by, "Someone"))))
		if not fighters.has(number):
			return
		var f: Fighter = fighters[number]
		_play_at(GunSound.boom(), _plane.inverse() * f.shown_at.limit_length(60.0), 6.0 - f.shown_at.length() * 0.012, 20.0)
		_burst(f.shown_at, f.shown_speed, 26 if blew_up else 7, 7.0 if blew_up else 3.0)
		f.visible = not blew_up
	if Net.is_host():
		show.call()
	else:
		Net.receive(true, show)


## Marks on the glass and the turrets, see glass_damage.gd.
@rpc("authority", "call_local", "reliable")
func break_glass(marks: Array) -> void:
	var show := func() -> void:
		game.hull.glass.add(marks)
		for mark: Array in marks:
			if mark[3] == GlassDamage.GLASS:
				var frame: Node3D = game.hull.glass._frames[mark[0]]
				var at: Vector3 = game.hull.global_transform.affine_inverse() * (frame.global_transform * (mark[1] as Vector3))
				_play_at(GunSound.glass(randi() % 3), at, 2.0, 3.0)
				for i in 6:
					_smoke.puff(Smoke.SPARK, _plane * at, -_moving * 0.05 + _scatter(2.5), randf_range(0.12, 0.3), 0.05, 0.02)
				return
	if Net.is_host():
		show.call()
	else:
		Net.receive(true, show)


## Like bomber_hit, but the hole is one of the marks above.
@rpc("authority", "call_local", "reliable")
func turret_hit(place: Vector3) -> void:
	if Net.is_host():
		_feel_hit(place, _plane * place)
	else:
		Net.receive(true, func() -> void: _feel_hit(place, _plane * place))


func _feel_hit(place: Vector3, at: Vector3) -> void:
	var mine: CrewMember = game.me()
	var near := 1.0
	if mine:
		near = clampf(1.3 - mine.shown_position().distance_to(place) / 14.0, 0.15, 1.0)
	shake = minf(shake + 0.35 * near, 1.0)
	for i in 5:
		_smoke.puff(Smoke.SPARK, at, -_moving * 0.25 + _scatter(9.0), randf_range(0.08, 0.2), 0.35, 0.1)
	_smoke.puff(Smoke.GRAY, at, -_moving * 0.8, 0.5, 0.3, 1.6)
	_play_at(GunSound.strike(randi() % 4), place, -3.0, 5.0)


@rpc("authority", "call_local", "reliable")
func bomber_hit(place: Vector3) -> void:
	var show := func() -> void:
		_add_hole(place)
		_feel_hit(place, _plane * _on_skin(place, 0.05))
	if Net.is_host():
		show.call()
	else:
		Net.receive(true, show)


## One of those big shells burst on us.
@rpc("authority", "call_local", "reliable")
func shell_hit(place: Vector3) -> void:
	shells_taken += 1
	var show := func() -> void:
		_add_hole(place)
		var at := _plane * _on_skin(place, 0.1)
		_feel_hit(place, at)
		shake = minf(shake + 0.45, 1.0)
		_smoke.puff(Smoke.FLASH, at, Vector3.ZERO, 0.07, 3.5, 2.0)
		for i in 9:
			_smoke.puff(Smoke.SPARK, at, -_moving * 0.25 + _scatter(22.0), randf_range(0.10, 0.35), 0.5, 0.1)
		for i in 3:
			_smoke.puff(Smoke.FIRE if i == 0 else Smoke.BLACK, at + _scatter(0.3), -_moving * 0.7 + _scatter(3.0), 0.5, 0.7, 3.2)
		_play_at(GunSound.flak(true), place, 3.0, 9.0)
	if Net.is_host():
		show.call()
	else:
		Net.receive(true, show)


@rpc("authority", "call_local", "reliable")
func splinters(places: PackedVector3Array) -> void:
	var show := func() -> void:
		for i in places.size():
			_add_hole(places[i])
			var at := _plane * _on_skin(places[i], 0.05)
			_smoke.puff(Smoke.SPARK, at, -_moving * 0.25 + _scatter(9.0), randf_range(0.08, 0.2), 0.35, 0.1)
			_smoke.puff(Smoke.GRAY, at, -_moving * 0.8, 0.5, 0.3, 1.6)
			if i < 4:
				_play_at(GunSound.strike(randi() % 4), places[i], -4.0, 5.0)
	if Net.is_host():
		show.call()
	else:
		Net.receive(true, show)


# --- every frame, on every PC -----------------------------------------------

func update(delta: float) -> void:
	_clock += delta
	_reads_bomber()
	if game.hull.holes:
		game.hull.holes.show_sun(game.outside.way_to_sun())
	_show_fighters()
	var looks: Dictionary = {}
	var points: Dictionary = {}
	var triggers: Dictionary = {}     # station -> who sits there
	for member: CrewMember in game.crew.values():
		if not member.seated:
			continue
		looks[member.station] = Vector2(member.look_yaw, member.look_pitch)
		var guns: Array = game.hull.stations[member.station].get("turrets", [])
		if guns.is_empty() or member.down:
			continue
		points[member.station] = aim_point(member)
		if member.is_me or member.watched:
			game.hull.frame_target(member.station, _framed, delta)
		triggers[member.station] = member
	var mine: CrewMember = game.me()
	var shooting: Dictionary = {}     # turret -> whose rounds count on this PC, or 0
	var stuck := mine != null and mine.firing
	aims = game.hull.who_aims(points.keys(), triggers.keys().filter(func(s: String) -> bool: return triggers[s].firing), picks(), tracking(), looks)
	for turret: String in aims:
		var member: CrewMember = triggers[aims[turret]]
		if member.firing:
			shooting[turret] = member.id if member.is_me or member.puppet else 0
			if member.is_me and game.hull.may_fire(turret):
				stuck = false
	# The turrets need a moment to swing round, so do not complain at once.
	_stuck_for = _stuck_for + delta if stuck else 0.0
	blocked = _stuck_for > 0.7
	var eyes: CrewMember = game.spectator.who() if game.spectator.on() else mine
	game.hull.update_stations(looks, points, aims, eyes.station if eyes else "", delta)
	_hear_wind(eyes, delta)
	_fire_turrets(shooting, delta)
	_fire_fighters(delta)
	_shots.step(delta, _stopped)
	for round_: Array in _bounced:
		_shots.fire(round_[0], round_[1], Shots.OURS, true, 0.55)
	_bounced.clear()
	_ground.step(delta, game.flight.shown)
	_claim_timer -= delta
	if _claim_timer <= 0.0 and not _claims.is_empty():
		_claim_timer = 0.08
		for claim: Vector2i in _claims:
			if claim.x == Net.my_id():
				strike.rpc_id(1, claim.y, _claims[claim])
			else:
				_struck(claim.x, claim.y, _claims[claim])
		_claims.clear()
	_make_smoke(delta)
	_make_leaks(delta)
	_smoke.step(delta)
	shake = move_toward(shake, 0.0, delta * 2.2)
	for i in 4:
		var dead := engines[i] <= 0.0
		if dead and not _was_dead[i] and game._hud:
			game._hud.notice("Engine %d is out" % engine_number(i))
		_was_dead[i] = dead
	_tell_damage()
	# A plane in shreds shudders all the time.
	shake = maxf(shake, (damage.worst() - 0.45) * 0.6)
	game.hull.show_engines(running())


## Says once what everybody should know about.
func _tell_damage() -> void:
	var news := {}
	for i in 3:
		news["The %s is badly torn. She will be harder to hold" % Damage.SURFACES[i]] = damage.torn[i] > 0.5
	for k in 2:
		var side: String = ["left", "right"][k]
		news["We are losing fuel from the %s wing" % side] = damage.leaks[k] > 0.25
		news["The %s tank is dry" % side] = damage.fuel[k] <= 0.0 and not damage.dry()
	news["Fuel is low"] = damage.left() < 0.15 and not damage.dry()
	news["Out of fuel. All engines have stopped"] = damage.dry()
	if game.mission.on and game.mission.step in [Mission.OUTBOUND, Mission.BOMB_RUN, Mission.HOMEWARD] and game.flight.margin < 0.0:
		news["We can't hold our height with the bombs aboard"] = game.mission.bombs > 0 and not game.mission.dropping
		news["We can't hold our height. She will get lighter as the fuel burns"] = game.mission.bombs == 0
	for text: String in news:
		if news[text] and not _told.has(text) and game._hud:
			game._hud.notice(text)
		if news[text]:
			_told[text] = true


## Shakes everyone aboard, with a bang.
func jolt(strength: float) -> void:
	shake = maxf(shake, strength)
	_play_at(GunSound.strike(1), Vector3(0.0, -1.5, -3.0), linear_to_db(strength) + 4.0, 12.0)


func draw_from(eye: Vector3) -> void:
	_shots.draw_from(_plane * eye)


func _show_fighters() -> void:
	if Net.is_host():
		for f: Fighter in fighters.values() + escorts.values():
			f.show_flown(Engine.get_physics_interpolation_fraction())
	else:
		var s := _buffer.sample(Net.frame_time)
		if s.is_empty():
			return
		for side: Dictionary in [fighters, escorts]:
			for number: int in side.keys():
				if not s.b.has(number):
					side[number].queue_free()
					side.erase(number)
		for number: int in s.b:
			var side := escorts if number >= Escort.FIRST_NUMBER else fighters
			var is_new := not side.has(number)
			var f: Fighter = _add_fighter(number) if is_new else side[number]
			var health := f.health
			var b: PackedFloat32Array = s.b[number]
			f.show_between(s.a.get(number, b), b, s.weight, s.guess)
			if is_new:
				f.last_at = f.shown_at
			elif f.health < health and Net.frame_time > f.strike_shown + 0.3:
				_show_strike(f, f.shown_at + _scatter(1.0))
	_call_timer -= get_process_delta_time()
	for number: int in fighters:
		var f: Fighter = fighters[number]
		if f.phase in [Fighter.RUN, Fighter.UNDER] and _phases.get(number, -1) != f.phase and (_call_timer <= 0.0 or f is Nick) and game._hud:
			_call_timer = 2.5
			game._hud.notice(f.title + (" creeping up under us!" if f.phase == Fighter.UNDER else ", " + bearing(_plane.inverse() * f.shown_at)))
		_phases[number] = f.phase


## Where something is, the way a crew would call it out.
static func bearing(at: Vector3) -> String:
	var hour := posmod(roundi(atan2(at.x, -at.z) / TAU * 12.0), 12)
	var tilt := atan2(at.y, Vector2(at.x, at.z).length())
	return "%d o'clock %s" % [12 if hour == 0 else hour, "high" if tilt > 0.17 else ("low" if tilt < -0.17 else "level")]


## Engines are numbered from the left wing tip, like the real ones.
func engine_number(i: int) -> int:
	var hubs: Array = game.hull.shape().engines
	var out := 1
	for hub: Array in hubs:
		if hub[0] < hubs[i][0]:
			out += 1
	return out


## Which turret each gunner chose, by station.
func picks() -> Dictionary:
	var out := {}
	for member: CrewMember in game.crew.values():
		if member.seated:
			out[member.station] = member.pick
	return out


## Stations with a fighter in the sight, or that had one a moment ago.
func tracking() -> Array:
	return _tracked.keys().filter(func(station: String) -> bool: return _clock - _tracked[station] < 1.2)


## What the turrets should point at, measured inside the plane. The real B-29
## had a computer that aimed ahead of whatever the gunner kept in the sight, so
## this one does too. Holding the fighter in the middle is still your job.
func aim_point(member: CrewMember) -> Vector3:
	var view := member.eye_transform()
	var eye := _plane * view.origin
	var look := -(_plane * view.basis.z)
	if game.hull.by_eye(member.station):
		return _plane.inverse() * _by_eye(member, eye, look)
	var best: Fighter
	var least := HELP_ANGLE
	for f: Fighter in fighters.values():
		var way := f.shown_at - eye
		if f.phase != Fighter.DOWN and way.length() < 1300.0 and look.angle_to(way) < least:
			least = look.angle_to(way)
			best = f
	if best:
		_tracked[member.station] = _clock
	if member.is_me or member.watched:
		_framed = atan((best.half_span + 0.5) / best.shown_at.distance_to(eye)) if best else 0.0
	if best == null:
		return view.origin - view.basis.z * 450.0
	var away := (best.shown_at - eye).length()
	var off := look * away - (best.shown_at - eye)
	var time := away / GUN_SPEED
	for i in 2:
		time = (best.shown_at + best.shown_speed * time).length() / GUN_SPEED
	return _plane.inverse() * (best.shown_at + best.shown_speed * time + off)


## A gun without a computer: the bullets follow the barrel. Aiming ahead is up to
## the gunner. Close to the right spot they get a nudge too small to see.
func _by_eye(member: CrewMember, eye: Vector3, look: Vector3) -> Vector3:
	var gun: Vector3 = _plane * game.hull.turrets[game.hull.stations[member.station].turrets[0]].at
	var out := eye + look * 450.0
	var least := MOST_LEAD * 2.0
	for f: Fighter in fighters.values():
		var goal := f.shown_at
		for i in 2:
			goal = f.shown_at + f.shown_speed * goal.distance_to(gun) / GUN_SPEED
		var turned := look.angle_to(goal - eye)
		if f.phase != Fighter.DOWN and goal.length() < 1300.0 and turned < least:
			least = turned
			out = gun + look.slerp((goal - gun).normalized(), minf(1.0, MOST_LEAD / maxf(turned, 0.001))) * goal.distance_to(gun)
	return out


func _fire_turrets(shooting: Dictionary, delta: float) -> void:
	for turret: String in game.hull.turrets:
		var ready_to: bool = shooting.has(turret) and game.hull.may_fire(turret) and not game.ammo.dry(turret)
		if ready_to:
			game.ammo.spend(turret, delta)
		_speak(turret, ready_to)
		if not ready_to:
			_gun_timers[turret] = 0.0
			_bursts[turret] = 0
			continue
		var left: float = _gun_timers.get(turret, 0.0) - delta
		while left <= 0.0:
			# A gun at a window has one barrel, a turret two.
			left += TURRET_EVERY * (2.0 if game.hull.turrets[turret].get("hand", false) else 1.0)
			rounds_fired += 1
			var barrel: Transform3D = game.hull.barrel(turret, rounds_fired % 2)
			game.hull.kick(turret, rounds_fired % 2)
			var turn := _plane * barrel.basis
			var way := (turn * Vector3(randfn(0.0, 0.0022), randfn(0.0, 0.0022), -1.0)).normalized()
			var from := _plane * barrel.origin
			# The first round is always a tracer, so you see at once where the gun points.
			var single: bool = game.hull.turrets[turret].get("hand", false)
			var lasts := GUN_RANGE
			if game.hull.turrets[turret].get("loose", false):
				var back := _plane.inverse()
				var struck: Dictionary = game.hull.own_hit(barrel.origin, barrel.origin + back * way * 45.0)
				if not struck.is_empty():
					lasts = barrel.origin.distance_to(struck.at) / GUN_SPEED
					if shooting[turret] == Net.my_id():
						shoot_self.rpc_id(1, struck.part, struck.at)
					elif shooting[turret] != 0:
						_shot_self(shooting[turret], struck.part, struck.at)
			if lasts == GUN_RANGE and way.y < 0.0:
				# Long enough to reach the ground, so that you see where they land.
				lasts = maxf(lasts, minf(-game.flight.shown.altitude / (way.y * GUN_SPEED) + 0.05, GUN_REACH))
			_shots.fire(from, way * GUN_SPEED, Shots.MINE if shooting[turret] != 0 else Shots.OURS, single or _bursts.get(turret, 0) % 2 == 0, lasts, shooting[turret])
			_count_round(shooting[turret], 0)
			_bursts[turret] = _bursts.get(turret, 0) + 1
			# Small for a gunner who sits right between the barrels.
			var seen := 0.45 if game.hull.stations.get(turret, {}).get("hidden", false) and shooting[turret] == Net.my_id() else 1.0
			_smoke.puff(Smoke.FLASH, from + way * 0.25, Vector3.ZERO, 0.035, randf_range(0.7, 1.2) * seen, 0.5 * seen)
		_gun_timers[turret] = left


## My pistol, once the round is out of the plane.
func send_round(from: Vector3, way: Vector3, speed: float, lasts: float) -> void:
	_shots.fire(_plane * from, _plane * way * speed, Shots.SIDEARM, false, lasts, Net.my_id())


func _count_round(by: int, what: int) -> void:
	if by != 0:
		var row: Array = tally.get_or_add(by, [0, 0])
		row[what] += 1


func _speak(turret: String, on: bool) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if not is_instance_valid(_speakers.get(turret)):
		var speaker := AudioStreamPlayer3D.new()
		speaker.stream = GunSound.turret()
		speaker.unit_size = 7.0
		speaker.bus = "Battle"
		speaker.volume_db = -4.0
		speaker.position = game.hull.turrets[turret].at
		game.hull.add_child(speaker)
		_speakers[turret] = speaker
	var player: AudioStreamPlayer3D = _speakers[turret]
	if on and not player.playing:
		player.pitch_scale = randf_range(0.96, 1.04)
		player.play()
	elif not on and player.playing:
		player.stop()


## The wind through whatever glass is broken near these eyes.
func _hear_wind(who: CrewMember, delta: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var open := 0.0
	if who and game.flight.shown.ground == FlightState.FLYING:
		open = game.hull.glass.open_at([who.station, who.station + " guns", "hull"] if who.seated else ["hull"], who.eye_transform().origin, 1.1)
	if _wind == null:
		if open <= 0.0:
			return
		_wind = AudioStreamPlayer.new()
		_wind.stream = GunSound.wind()
		_wind.bus = "Engines"
		_wind.volume_db = -60.0
		add_child(_wind)
		_wind.play()
	_windy = move_toward(_windy, open, delta * 1.5)
	_wind.volume_db = linear_to_db(maxf(sqrt(_windy) * 0.55, 0.001))
	_wind.stream_paused = _windy <= 0.0


func _play_at(stream: AudioStream, place: Vector3, loud: float, size: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var speaker := AudioStreamPlayer3D.new()
	speaker.stream = stream
	speaker.volume_db = loud
	speaker.unit_size = size
	speaker.bus = "Battle"
	speaker.pitch_scale = randf_range(0.88, 1.12)
	speaker.position = place
	game.hull.add_child(speaker)
	speaker.finished.connect(speaker.queue_free)
	speaker.play()


func _fire_fighters(delta: float) -> void:
	for f: Fighter in fighters.values() + escorts.values():
		if not f.firing:
			f.gun_timer = maxf(f.gun_timer - delta, 0.0)
			continue
		f.gun_timer -= delta
		while f.gun_timer <= 0.0:
			f.gun_timer += f.gun_every()
			var round_ := f.next_round()
			var big: bool = round_[2] == Shots.SHELL37
			_shots.fire(round_[0], f.shown_speed + round_[1], round_[2], big or randf() < 0.5, 1.1)
			_smoke.puff(Smoke.FLASH, round_[0], f.shown_speed, 0.06 if big else 0.035, 2.6 if big else 1.3, 0.8)


func _stopped(from: Vector3, to: Vector3, kind: int, by: int) -> bool:
	if Shots.hostile(kind):
		if game.goblin.is_hit(from, to):
			return true
		if to.length_squared() > 1200.0 and from.length_squared() > 1200.0:
			return _hits_ground(from, to, kind)
		var back := _plane.inverse()
		var a := back * from
		var b := back * to
		var glass: Dictionary = game.hull.glass.strike(a, b)
		for box: Dictionary in game.hull.hit_boxes:
			var where: Variant = (box.box as AABB).intersects_segment(a, b)
			if where != null:
				if not glass.is_empty() and a.distance_to(glass.at) < a.distance_to(where) + 0.05:
					break
				if Net.is_host():
					if box.part == "body" and not glass.is_empty() and glass.at.distance_to(where) < GlassDamage.THROUGH:
						break_glass.rpc(glass.marks)
					_take_hit(box.part, where, kind)
					if box.part == "body":
						game.fires.struck(where)
					# A big wave tears up the plane more, but should not mow down the crew.
					if box.part == "body" and randf() * _still_here() < WOUNDING:
						game.wounds.pierce(where, b - a, randf_range(20.0, 52.0))
				return true
		if not glass.is_empty():
			if Net.is_host():
				_hit_turret(glass, b - a)
			return true
		return _hits_ground(from, to, kind)
	for number: int in fighters:
		var f: Fighter = fighters[number]
		if f.visible and f.is_hit(from, to):
			if kind == Shots.SIDEARM:
				graze.rpc_id(1, number)
				f.strike_shown = Net.frame_time
				_smoke.puff(Smoke.SPARK, to, f.shown_speed + _scatter(8.0), 0.12, 0.8, 0.2)
			if kind == Shots.MINE:
				rounds_hit += 1
				var claim := Vector2i(by, number)
				_claims[claim] = _claims.get(claim, 0) + 1
				_count_round(by, 1)
				f.strike_shown = Net.frame_time
				_show_strike(f, f.shown_at + (to - f.shown_at).limit_length(1.5))
			return true
	return _hits_ground(from, to, kind)


func _hits_ground(from: Vector3, to: Vector3, kind: int) -> bool:
	var s: FlightState = game.flight.shown
	var on := _ground.strike(s, from, to, kind == Shots.SIDEARM, game.mission.on)
	if on == Vector3.INF:
		return false
	if on != Vector3.ZERO and _ground.multimesh:
		_bounced.append([Vector3(_ground.last.x - s.x, _ground.last.up - s.altitude + 0.05, _ground.last.z - s.z), on.normalized() * randf_range(180.0, 420.0)])
	return true


# --- smoke and holes -------------------------------------------------------

func _scatter(size: float) -> Vector3:
	return Vector3(randfn(0.0, size), randfn(0.0, size), randfn(0.0, size))


func _show_strike(f: Fighter, at: Vector3) -> void:
	for i in 4:
		_smoke.puff(Smoke.SPARK, at, f.shown_speed + _scatter(14.0), randf_range(0.10, 0.25), randf_range(1.2, 2.4), 0.3)
	_smoke.puff(Smoke.GRAY, at, f.shown_speed.lerp(-_moving, 0.6), 0.7, 0.6, 2.8)


func _burst(at: Vector3, speed: Vector3, many: int, size: float) -> void:
	for i in many:
		var drift := speed.lerp(-_moving, 0.5) + _scatter(size * 1.6)
		_smoke.puff(Smoke.FIRE, at + _scatter(size * 0.12), drift, randf_range(0.5, 1.1), size * 0.35, size * randf_range(0.9, 1.5))
		_smoke.puff(Smoke.BLACK, at + _scatter(size * 0.2), drift * 0.9, randf_range(2.0, 4.0), size * 0.4, size * randf_range(1.6, 2.6))


func _make_smoke(delta: float) -> void:
	var air := -_moving
	for f: Fighter in fighters.values():
		if f.health > 60.0 or not f.visible:
			continue
		f.puff_timer -= delta
		if f.puff_timer > 0.0:
			continue
		var down := f.phase == Fighter.DOWN
		f.puff_timer = 0.016 if down else 0.026
		var from := f.shown_at + Basis(f.shown_turn) * f.burns_at
		if down:
			_smoke.puff(Smoke.FIRE, from, f.shown_speed.lerp(air, 0.35) + _scatter(1.0), 0.30, 1.0, 2.2)
		_smoke.puff(Smoke.BLACK if down or f.health < 35.0 else Smoke.GRAY, from, air + _scatter(0.8), 3.2 if down else 1.6, 1.6, 7.5 if down else 4.0)
	var hubs: Array = game.hull.shape().engines
	for i in 4:
		var flames: float = game.engine_fires.size(i)
		if engines[i] > 0.6 and flames == 0.0:
			continue
		_smoke_timers[i] -= delta
		if _smoke_timers[i] > 0.0:
			continue
		_smoke_timers[i] = 0.022
		var badly := engines[i] < 0.3 or flames > 0.0
		var from := _plane * Vector3(hubs[i][0] + randfn(0.0, 0.15), hubs[i][1] + 0.55, hubs[i][2] + 1.9)
		if flames > 0.0:      # back over the wing
			for k in 6:
				_smoke.puff(Smoke.FIRE, from + _plane * Vector3(randfn(0.0, 0.32), randfn(-0.05, 0.15), -randf() * 1.5), air * randf_range(0.04, 0.34) + _scatter(1.2),
					randf_range(0.08, 0.10 + 0.14 * flames), 0.5 + 0.3 * flames, 0.8 + 1.3 * flames)
		_smoke.puff(Smoke.BLACK if badly else Smoke.GRAY, from, air + _scatter(1.2), 1.5 + 1.0 * flames, 1.1, 5.0 + 2.5 * flames)


## Fuel streams from a holed wing as a white mist.
func _make_leaks(delta: float) -> void:
	var hubs: Array = game.hull.shape().engines
	for k in 2:
		if damage.leaks[k] < 0.05 or damage.fuel[k] <= 0.0:
			continue
		var out := 0.0
		var hub: Array = hubs[0]
		for one: Array in hubs:
			if (one[0] < 0.0) == (k == 0):
				out += one[0] * 0.5
				hub = one
		_leak_timers[k] -= delta
		while _leak_timers[k] <= 0.0:
			# Close together, so that it looks like one stream and not like puffs.
			var from: Vector3 = _plane * Vector3(out + randf_range(-0.12, 0.12), hub[1] + 0.25, hub[2] + 5.0) + _moving * float(_leak_timers[k])
			_leak_timers[k] += 0.007
			_smoke.puff(Smoke.GRAY, from, -_moving + _scatter(0.4), 0.6 + 0.9 * damage.leaks[k], 0.30 + 0.35 * damage.leaks[k], 1.3 + 2.4 * damage.leaks[k])


## What counts as hit is a rough box, so this is where that is on the real skin.
func _on_skin(place: Vector3, out := 0.0) -> Vector3:
	if absf(place.x) >= 1.6 or place.z <= game.hull.shape().first:
		return place
	return game.hull.skin(place.z, atan2(place.x, place.y - game.hull.middle(place.z)), -out)


## A bullet hole. Through the fuselage it is a real one, see bullet_holes.gd. The
## wings and the tail have nothing inside to look at, so there it is a picture.
func _add_hole(place: Vector3) -> void:
	_scars.append(place)
	if _scars.size() > BulletHoles.MOST + MOST_HOLES:
		_scars.remove_at(0)
	if DisplayServer.get_name() == "headless":
		return
	var spot := _on_skin(place)
	if spot != place:
		game.hull.holes.add(spot)
		return
	if _hole_look == null:
		_hole_look = _draw_hole()
	var decal := Decal.new()
	decal.size = Vector3(0.24, 1.2, 0.24)
	decal.texture_albedo = _hole_look
	decal.cull_mask = Hull.OUTSIDE_LAYER
	decal.upper_fade = 0.01
	decal.lower_fade = 0.01
	var turn := Basis(Vector3.RIGHT, PI) if place.y < 0.4 else Basis.IDENTITY
	decal.transform = Transform3D(turn * Basis(Vector3.UP, randf() * TAU), place)
	game.hull.add_child(decal)
	_holes.append(decal)
	if _holes.size() > MOST_HOLES:
		var first: Node3D = _holes.pop_front()
		if is_instance_valid(first):
			first.queue_free()


## For someone who joins a plane that has been shot at.
func struck() -> PackedVector3Array:
	return _scars


func show_struck(places: PackedVector3Array) -> void:
	for place in places:
		_add_hole(place)


func _draw_hole() -> Texture2D:
	var image := Image.create_empty(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var p := Vector2(x - 31.5, y - 31.5) / 31.5
			var a := p.angle()
			var r := p.length() / (1.0 + 0.16 * sin(a * 5.0 + 1.0) + 0.10 * sin(a * 9.0))
			# A black hole, bright torn metal, then scorched paint.
			var color := Color(0.01, 0.01, 0.01, 1.0)
			if r > 0.30:
				color = Color(0.62, 0.62, 0.60, 1.0).lerp(Color(0.10, 0.09, 0.08, 0.75), smoothstep(0.38, 0.52, r))
				color.a *= 1.0 - smoothstep(0.50, 0.85, r)
			image.set_pixel(x, y, color)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)
