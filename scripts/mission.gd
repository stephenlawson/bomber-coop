class_name Mission
extends Node
## The missions of plans.gd: take off, bomb each target in turn and come home, landing for
## more bombs and fuel when those run out. Or the high mission, which starts at 31,000 feet
## with one atomic bomb aboard, on the way to a city.
##
## The host decides which step the crew is on, what the bombs hit and how it
## ended. Every PC works out the bombs' fall by itself from the same numbers,
## so everyone sees them land in the same places.

## RESTOCK: standing at home while the ground crew loads bombs and fuel.
enum {TAKE_OFF, OUTBOUND, BOMB_RUN, HOMEWARD, LANDING, OVER, RESTOCK}
const START := Vector2(0.0, 1200.0)
const BRIEFED := 1219.0        # 4,000 feet
const CRATERS := 84
const MILE := 1609.34
const HOLD := 1.0              # seconds to hold the key that lets all the bombs go
const TOGETHER := 0.04         # seconds between them then
const LOWEST := 650.0          # the AI crew does not go over the target lower than this
const HIGH := 9449.0           # 31,000 feet
const HIGH_SPEED := 146.6      # 328 mph
const HIGH_RUN := 265.0        # the heading over the city
const HIGH_FAR := 45000.0      # where it starts
const ESCAPE := 155.0          # degrees to turn away after the drop
const LAST_LOOK := 25.0        # when the bomb killed them all, they still see the cloud rise
const SERVICE := 60.0          # seconds the ground crew needs for all of it
const FIELD := 2600.0          # a plane that stops this close to home is at the field
const WATCH := 150.0           # seconds the cloud is watched before the mission ends

## Which one of Plans.LIST is flown, and whether that is the one with the atomic bomb.
static var plan := 0
static var _now := 0           # the same as "at", for the static functions
static var spot := Vector2.ZERO    # what to aim at there, from the middle of the target
static var split := Vector2.ZERO   # where the first and the second drop go, see along()
static var high := false

## These follow from the plane in use and the kind of bomb.
static var kind := Bombs.USUAL
static var load_size := 16
static var stick := 8          # bombs that fall with one press
static var every := 0.15       # seconds between them

var game: Node
var on := false                # false is free flight
var step := TAKE_OFF
var bombs := load_size
var doors_open := false
var doors := 0.0               # how far they are open right now
var harm := PackedFloat32Array()
var craters := PackedVector3Array()
var result: Dictionary = {}
var seconds := 0.0             # since the wheels left the runway
var touch := 0.0               # how hard the first landing was
var falling: Array[Dictionary] = []
var dropping := false          # everything goes, to save the plane
var let_go := 0                # bombs that went that way
var burst := AtomBurst.new()
var at := 0                    # which of the targets is next
var sortie := 1                # how often the plane has taken off for this mission
var service := 0.0             # seconds the ground crew has been at work
var used := 0                  # bombs dropped on earlier flights of this mission
var quiet := 0                 # batteries silenced for good, one bit each
var drop_heading := 0.0        # of the plane when the last bombs left

var _scenery: Scenery
var _bomb: PackedScene
var _nudge := 0.0
var nudged := INF              # seconds since the bombardier last steered
var _nudge_left := 0.0
var _busy := 0.0
var _held := 0.0
var _shut_in := 0.0
var _craters_at := ""
var _told_done := 0
var _dud := 0.0


func _ready() -> void:
	Land.lay_out(["works"])
	harm.resize(Land.standing.size())
	burst.game = game
	add_child(burst)


## How high to fly to the target.
static func height() -> float:
	return HIGH if high else BRIEFED


## Up high everything is further apart. Compared with the first mission.
static func wide() -> float:
	return 2.6 if high else 1.0


## Where the bombardier wants the bombs: one stick on each half of the works, or the bridge
## in the middle of the city.
static func aim() -> Vector2:
	return Land.target + (Vector2.ZERO if Bombs.atomic(kind) or high else spot)


## Meters before that point where the middle of this drop should come down.
func along() -> float:
	if load_size == 1:
		return 15.0
	return split.x if bombs > stick else split.y


## The same, for the chart.
static func place() -> Dictionary:
	return Land.sites[_now]


## The target the crew is after, as in sites.gd.
func site() -> Dictionary:
	return Land.sites[clampi(at, 0, Land.sites.size() - 1)]


## Meters of building in ruins there: one flattened, or two half wrecked, count as 1.
func harmed(which: int) -> float:
	var s := Land.sites[which]
	var out := 0.0
	for i: int in s.works.size():
		out += harm[s.first + i]
	return out


## What to aim at there, in words.
func left_standing() -> String:
	var s := site()
	if spot == s.aim:
		return s.mark
	for i: int in s.works.size():
		if spot == Vector2(s.works[i][0], s.works[i][1]):
			var what: String = s.works[i][5]
			return {"ship": "ship at %s", "tank": "tanks at %s", "stills": "stills at %s"}.get(what, what + " at %s") % _side(s, spot)
	return s.mark


func _side(s: Dictionary, there: Vector2) -> String:
	var off: Vector2 = there - s.middle
	if off.length() < 90.0:
		return "the middle"
	return "the %s side" % ["north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west"][roundi(fposmod(atan2(off.x, -off.y), TAU) / (PI / 4.0)) % 8]


## Whether this target is out of action.
func finished(which: int) -> bool:
	var s := Land.sites[which]
	if s.has("key"):
		for i: int in s.works.size():
			if s.works[i][5] == s.key and harm[s.first + i] >= 0.99:
				return true
	return harmed(which) >= s.enough


## How many targets still have to be bombed.
func to_do() -> int:
	var out := 0
	for i in Land.sites.size():
		out += int(not finished(i))
	return out


func _aim_for(which: int) -> void:
	at = clampi(which, 0, maxi(Land.sites.size() - 1, 0))
	_now = at
	Land.target = City.PLACE if high else Land.sites[at].place
	spot = Land.sites[at].aim
	split = Vector2(90.0, -60.0) if high else Land.sites[at].along
	if on and Net.is_host() and not high and not Bombs.atomic(kind) and (harmed(at) > 0.0 or kind != Bombs.USUAL):
		_aim_at_rest()


## Back at a target that still works, or with other bombs than the usual: the best place to aim at now is where the most still
## stands. Tries the middle of each building, for a plane that comes straight from home.
func _aim_at_rest() -> void:
	var s := Land.sites[at]
	var way := Vector2(s.place).normalized()
	var best := -1.0
	for w: Array in s.works:
		for far: float in [0.0, 60.0]:
			var good := expect(at, harm, Vector2(w[0], w[1]), Vector2(far, -far), way)
			if good > best:
				best = good
				spot = Vector2(w[0], w[1])
				split = Vector2(far, -far)


## How much good a whole load does, dropped there in two sticks: buildings flattened, and
## a lot on top for putting the target out of action.
static func expect(which: int, now: PackedFloat32Array, where: Vector2, both: Vector2, way: Vector2) -> float:
	const TRIES := 9
	var s := Land.sites[which]
	var luck := RandomNumberGenerator.new()
	luck.seed = 7
	var out := 0.0
	for n in TRIES:
		var got := PackedFloat32Array()
		var before := 0.0
		for i: int in s.works.size():
			got.append(now[s.first + i])
			before += got[i]
		var off := Vector2(luck.randfn(0.0, 18.0), luck.randfn(0.0, 18.0))     # nobody aims perfectly
		for b in load_size:
			var late := (b % stick - (stick - 1) * 0.5) * every * 95.0
			var hit := where + off + way * (late - (both.x if b < stick else both.y)) + Vector2(luck.randfn(0.0, 13.0), luck.randfn(0.0, 13.0))
			for i: int in s.works.size():
				var w: Array = s.works[i]
				var gap := Vector2(maxf(absf(hit.x - w[0]) - w[2] * 0.5, 0.0), maxf(absf(hit.y - w[1]) - w[4] * 0.5, 0.0)).length()
				if gap < Bombs.KINDS[kind].reach:
					got[i] = maxf(got[i], minf(Bombs.worst(kind, w[2] * w[4]), got[i] + Bombs.harm(kind, w[2] * w[4], gap)))
		var sum := 0.0
		var key := false
		for i: int in s.works.size():
			sum += got[i]
			key = key or s.get("key", "") == s.works[i][5] and got[i] >= 0.99
		out += sum - before + (4.0 if key or sum >= s.enough else 0.0)
	return out / TRIES


## The first one that is not done, starting from this one.
func _next_target() -> int:
	for i in Land.sites.size():
		var which := (at + i) % Land.sites.size()
		if not finished(which):
			return which
	return at


static func high_start() -> FlightState:
	var s := FlightState.new()
	s.heading = deg_to_rad(HIGH_RUN)
	s.x = City.PLACE.x - sin(s.heading) * HIGH_FAR
	s.z = City.PLACE.y + cos(s.heading) * HIGH_FAR
	s.altitude = HIGH
	s.speed = HIGH_SPEED
	s.throttle = 0.75
	return s


static func start_state() -> FlightState:
	var s := high_start() if high else FlightState.new()
	if high and not Args.has("start"):
		return s
	s.x = START.x
	s.z = START.y
	s.speed = 0.0
	s.throttle = 0.0
	s.gear = 1.0
	s.lever = 1.0
	s.ground = FlightState.ROLLING
	s.pitch = FlightModel.stance
	s.altitude = FlightModel.rest_height(s)
	if Args.has("start"):          # for tests: x, z, height, heading
		var n := Args.text("start").split_floats(",")
		s.x = n[0]
		s.z = n[1]
		s.altitude = n[2]
		s.pitch = 0.0
		s.heading = deg_to_rad(n[3])
		s.speed = 82.0 if not high else HIGH_SPEED
		s.throttle = 0.7
		s.gear = 0.0
		s.lever = 0.0
		s.ground = FlightState.FLYING
	return s


## Sets the plane on the runway, or back in the air for free flight.
func begin(mission: bool) -> void:
	on = mission
	high = high and on
	if high != Plans.is_high(plan):
		plan = Plans.named("high") if high else 0
	FlightModel.solid_ground = on
	Land.lay_out(Plans.LIST[plan].targets if on and not high else ["works"])
	harm.resize(Land.standing.size())
	game.outside.show_places()
	_aim_for(0)
	_told_done = 0
	sortie = 1
	service = 0.0
	used = 0
	quiet = 0
	game.outside.show_city(high)
	burst.clear()
	game.goblin.reset()
	step = OUTBOUND if high else TAKE_OFF
	_dud = 0.0
	drop_heading = 0.0
	if high:
		game.combat.damage.start_fuel()
	bombs = load_size
	doors_open = false
	doors = 0.0
	harm.fill(0.0)
	craters.clear()
	result = {}
	if on and Args.has("homeward"):   # for tests: the bombs are gone
		step = HOMEWARD
		bombs = 0
	if on and Args.has("restock"):    # for tests: the ground crew is this far, 0 to 1
		step = RESTOCK
		bombs = 0
		service = Args.number("restock", 0.0) * Args.number("service", SERVICE)
		if Land.sites.size() > 1:           # with the first target behind them
			for i: int in Land.sites[0].works.size():
				harm[i] = 1.0
			_aim_for(1)
	seconds = 0.0
	touch = 0.0
	_nudge = 0.0
	nudged = INF
	_busy = 0.0
	dropping = false
	let_go = 0
	_held = 0.0
	_shut_in = 0.0
	for bomb in falling:
		if bomb.node:
			bomb.node.queue_free()
	falling.clear()
	game.flak.clear()
	game.wounds.clear()
	game.fires.clear()
	game.engine_fires.clear()
	game.bay_doors.clear()
	game.sidearm.clear()
	game.ammo.clear()
	game.radio.clear()
	if on and _scenery == null:
		_scenery = Scenery.add_to(game.outside)
	if on:
		_scenery.show_sites()
	_show()


## Fills the racks with one kind of bomb.
func use_load(what: int) -> void:
	kind = clampi(what, 0, Bombs.KINDS.size() - 1)
	if Bombs.total(game.hull.title, kind) == 0:
		kind = Bombs.USUAL           # the other plane's
	if high and not Bombs.atomic(kind):
		kind = Bombs.LITTLE_BOY
	load_size = Bombs.total(game.hull.title, kind)
	stick = ceili(load_size / 2.0)
	every = Bombs.every(stick)
	bombs = load_size
	game.hull.carry_fighter(Goblin.aboard(game.hull.title))
	game.hull.load_bombs(kind)
	game.hull.show_bombs(bombs)


## Before take-off there is time to load others.
func can_reload() -> bool:
	return on and step in [TAKE_OFF, RESTOCK] and game.flight.shown.ground == FlightState.ROLLING and game.flight.shown.speed < 1.0


func may_reload(id: int) -> bool:
	return can_reload() and (id == 1 or _is_bombardier(id))


@rpc("any_peer", "call_local", "reliable")
func ask_load(what: int) -> void:
	var sender := multiplayer.get_remote_sender_id()
	Net.receive(true, func() -> void:
		if Net.is_host() and may_reload(sender):
			use_load(what)
			_aim_for(at)             # what is best to aim at depends on the bombs
			_share()
			game.load_changed())


func pack() -> Array:
	return [on, step, bombs, doors_open, harm, craters, result, seconds, touch, kind, Difficulty.level, dropping, let_go, high, burst.pack(), drop_heading, plan, at, sortie, service, used, quiet, spot, split, Goblin.wanted]


func apply(data: Array) -> void:
	Difficulty.pick(data[10])
	if data[0] != on or data[13] != high or data[16] != plan or (step == OVER and data[1] != OVER):
		plan = data[16]
		high = data[13]
		begin(data[0])
	var before := step
	var other: bool = data[9] != kind or data[24] != Goblin.wanted
	Goblin.wanted = data[24]
	if other:
		use_load(data[9])
	step = data[1]
	bombs = data[2]
	doors_open = data[3]
	harm = data[4]
	craters = data[5]
	result = data[6]
	seconds = data[7]
	touch = data[8]
	if data[11] and not dropping:
		_tell_drop()
	dropping = data[11]
	let_go = data[12]
	drop_heading = data[15]
	_aim_for(data[17])
	sortie = data[18]
	service = data[19]
	used = data[20]
	quiet = data[21]
	spot = data[22]
	split = data[23]
	if not data[14].is_empty() and not burst.on:
		burst.begin(data[14][0], data[14][1], data[14][2], data[14][3], data[14][4])
	_show()
	if step != before:
		game.mission_moved()
	if other:
		game.load_changed()


func _show() -> void:
	for i in Land.sites.size():
		Land.sites[i]["done"] = finished(i)
	if _scenery:
		_scenery.show_damage(harm)
	game.outside.show_craters(_craters_near())
	game.hull.show_bombs(bombs)


## Only those at the target nearest to the plane. The ground is drawn faster that way.
func _craters_near() -> PackedVector3Array:
	var s: FlightState = game.flight.shown
	var place := Land.nearest(s.x, s.z)
	_craters_at = place.get("id", "")
	if Land.sites.size() < 2:
		return craters
	var out := PackedVector3Array()
	for c in craters:
		if Land.nearest(c.x, c.y).get("id") == _craters_at:
			out.append(c)
	return out


func _share() -> void:
	changed.rpc(pack())


@rpc("authority", "reliable")
func changed(data: Array) -> void:
	Net.receive(true, func() -> void: apply(data))


# --- the host's side -------------------------------------------------------

func _physics_process(delta: float) -> void:
	_nudge_left -= delta
	nudged += delta
	if not on or not game._aboard or not Net.is_host():
		return
	var s: FlightState = game.flight.shown
	_busy = maxf(0.0, _busy - delta)
	_drop_all(delta)
	if step == RESTOCK:
		_service(delta)
		return
	if step != TAKE_OFF and step != OVER:
		seconds += delta
	if bombs == 0 and falling.is_empty() and not burst.on:
		_dud += delta
	if s.ground != FlightState.FLYING and step > TAKE_OFF and touch == 0.0:
		touch = s.touch
	# Whoever flies to another target first bombs that one first.
	if step == OUTBOUND and Land.sites.size() > 1 and Land.target_distance(s) > 12000.0:
		for i in Land.sites.size():
			if i != at and not finished(i) and Vector2(s.x, s.z).distance_to(Land.sites[i].place) < 6000.0:
				_aim_for(i)
				_share()
				break
	var next := _next_step(s)
	if not high and falling.is_empty() and step in [OUTBOUND, BOMB_RUN, HOMEWARD] and finished(at) and to_do() > 0:
		_aim_for(_next_target())          # on to the next one
		next = HOMEWARD if bombs == 0 else OUTBOUND
		if next == step:
			step = BOMB_RUN               # so that everyone hears of it
	if next == step:
		return
	step = next
	if step == RESTOCK:
		service = 0.0
		used += load_size - bombs
		_aim_for(_next_target())
		doors_open = false
	if step == LANDING:
		game.combat.send_away()
	if step == OVER:
		result = _result(s)
	_share()
	game.mission_moved()


func _next_step(s: FlightState) -> int:
	if step == OVER:
		return OVER
	if game.crew and game.wounds.living().is_empty():
		return OVER if not burst.on or burst.age > LAST_LOOK else step
	if s.ground == FlightState.WRECKED:
		return OVER if s.speed < 1.0 else step
	var home := Land.home_distance(s)
	var target := Land.target_distance(s)
	if step > TAKE_OFF and s.ground != FlightState.FLYING and s.speed < 2.5:
		return RESTOCK if s.ground == FlightState.ROLLING and home < FIELD and not high and to_do() > 0 and not Args.has("homeward") else OVER
	if high:
		return _next_high(target)
	match step:
		TAKE_OFF:
			if s.ground == FlightState.FLYING and s.altitude > 30.0:
				touch = 0.0
				return OUTBOUND
		OUTBOUND:
			if bombs == 0 and falling.is_empty():
				return HOMEWARD
			if target < 9000.0:
				return BOMB_RUN
		BOMB_RUN:
			if bombs == 0 and falling.is_empty() or target > 11000.0 and home < 25000.0:
				return HOMEWARD
			if Land.sites.size() > 1 and falling.is_empty() and to_do() == 0:
				return HOMEWARD
		HOMEWARD:
			if home < 9000.0:
				return LANDING
			if bombs > 0 and target < 9000.0 and (to_do() > 0 or Land.sites.size() == 1):
				return BOMB_RUN
	return step


## The high mission ends in the air, once the cloud has been seen and the plane is safe.
func _next_high(target: float) -> int:
	if step == OUTBOUND and target < 9000.0 * wide():
		return BOMB_RUN
	if step == HOMEWARD:
		return OVER if burst.felt >= 2 and burst.age > WATCH or _dud > 45.0 or target > 90000.0 else step
	if bombs == 0:
		return HOMEWARD
	return step


# On the ground between two flights. The plane stands where it stopped, and the ground crew
# drives out to it.

## How far along the work is, 0 to 1.
func served() -> float:
	return clampf(service / float(Args.number("service", SERVICE)), 0.0, 1.0)


func _service(delta: float) -> void:
	var before := served()
	service += delta
	var now := served()
	game.combat.repair(now - before)
	if before < 0.02 and now >= 0.02:
		fires_out.rpc()
	if before < 0.35 and now >= 0.35:
		game.wounds.relieve()
	if before < 0.5 and now >= 0.5 and Ammo.limited:
		game.ammo.refill()
	if now < 1.0:
		return
	bombs = load_size
	sortie += 1
	step = TAKE_OFF
	_share()
	go_again.rpc(game.flight.epoch + 1)


## The first thing the ground crew does, on every PC.
@rpc("authority", "call_local", "reliable")
func fires_out() -> void:
	var show := func() -> void:
		game.engine_fires.clear()
		game.fires.clear()
	if Net.is_host():
		show.call()
	else:
		Net.receive(true, show)


## The plane is towed to the start of the runway, loaded and fueled.
@rpc("authority", "call_local", "reliable")
func go_again(epoch: int) -> void:
	var show := func() -> void:
		step = TAKE_OFF
		bombs = load_size
		doors_open = false
		doors = 0.0
		let_go = 0
		dropping = false
		service = 0.0
		if game._hud:
			game._hud.blink()
		game.flight.begin(start_state())
		game.flight.epoch = epoch
		game.combat.mended()
		game.goblin.reset()
		game.fires.clear()
		game.engine_fires.clear()
		game.bay_doors.clear()
		game.ammo.clear()
		game.radio.next_flight()
		game.flak.clear()
		_show()
		game.mission_moved()
		game.ai.restart()
	if Net.is_host():
		show.call()
	else:
		Net.receive(true, show)


## The host may call it a day while the plane stands at home.
func may_stop() -> bool:
	return on and Net.is_host() and not high and sortie + int(step == RESTOCK) > 1 and step in [TAKE_OFF, RESTOCK] and game.flight.shown.speed < 1.0


func stop_here() -> void:
	if not may_stop():
		return
	step = OVER
	bombs = load_size            # those dropped are all in "used"
	result = _result(game.flight.shown)
	_share()
	game.mission_moved()


## Fighters stay away from the airfield. Up where the high mission flies they had no
## time to climb, and could hardly catch a B-29.
func fighters_may_come() -> bool:
	if on and high:
		return false
	return not on or step in [OUTBOUND, BOMB_RUN, HOMEWARD] and Land.home_distance(game.flight.shown) > Difficulty.now().from \
		and not game.flak.in_reach(game.flight.shown)      # they keep clear of their own guns


## Fire, earth or water where the plane comes down.
func crash(s: FlightState) -> void:
	if _scenery:
		_scenery.explode(s.x, s.z, 0.8)


func destroyed() -> int:
	var out := 0
	for h in harm:
		if h >= 0.99:
			out += 1
	return out


func _high_result(s: FlightState) -> Dictionary:
	var alone: bool = game.wounds.living().is_empty()
	var lost := s.ground == FlightState.WRECKED or alone
	var killed: int = game.wounds.lost()
	var bombing := "The bomb was never dropped."
	var lines := [["Bomb", Bombs.title(kind) + (", brought back" if bombs > 0 else ", let go without going off" if let_go > 0 else ", %d kilotons" % roundi(Bombs.KINDS[kind].kilotons))]]
	if burst.on:
		var gap := Vector2(burst.x - Land.target.x, burst.z - Land.target.y).length()
		lines.append(["Burst", "%s feet up, %s feet from the bridge" % [_commas(burst.up * 3.2808), _commas(gap * 3.2808)]])
		lines.append(["Shock wave", "%.1f g, %s from the burst" % [burst.felt_g, miles(burst.felt_at)] if burst.felt > 0 else "It never reached the plane"])
		bombing = "The city is gone, and most of the people in it with it." if gap < 2500.0 else "The bomb fell wide. Part of the city is gone, and the people in it." if gap < 7000.0 else "The bomb missed the city."
	elif let_go > 0:
		bombing = "The bomb was let go to save the plane."
	lines.append_array([["Flying time", "%d min %02d s" % [int(seconds) / 60, int(seconds) % 60]], ["Damage", game.combat.damage_report()],
		["Crew", game.wounds.report()], ["Fires aboard", game.fires.report()], ["Engine fires", game.engine_fires.report()]])
	var ending := "The plane is on its way home."
	if alone:
		ending = "The whole crew was killed."
	elif lost:
		ending = "The plane is lost."
	elif killed > 0:
		ending = "The plane is on its way home, but %d of the crew did not live to see it." % killed
	return {"title": "MISSION REPORT", "lines": lines, "verdict": bombing + " " + ending, "won": burst.on and not lost}


static func _commas(n: float) -> String:
	var m := roundi(n / 10.0) * 10
	return "%d,%03d" % [m / 1000, m % 1000] if m >= 1000 else str(m)


func _result(s: FlightState) -> Dictionary:
	if high:
		return _high_result(s)
	var alone: bool = game.wounds.living().is_empty()
	var lost := s.ground == FlightState.WRECKED or alone
	var at_home := Land.home_distance(s) < 5000.0
	var flat := destroyed()
	var hurt := 0
	for h in harm:
		if h > 0.0 and h < 0.99:
			hurt += 1
	var shot := 0
	for id: int in game.combat.kills:
		shot += int(game.combat.kills[id])
	var landing := "Smooth"
	if lost:
		landing = "Crashed" if not alone else "None. Nobody was left to land"
	elif s.ground == FlightState.SLIDING:
		landing = "On its belly"
	elif touch > 3.2:
		landing = "Hard"
	elif touch > 1.8:
		landing = "Firm"
	var killed: int = game.wounds.lost()
	if not lost and not Land.on_runway(s.x, s.z):
		landing += ", off the runway"
	var dropped := used + load_size - bombs
	var bombing := _verdict(dropped)
	var ending := "The plane and crew are home."
	if alone:
		ending = "The whole crew was killed."
	elif lost:
		ending = "The plane is lost."
	elif not at_home:
		ending = "The plane came down away from base."
	elif killed > 0:
		ending = "The plane is home, but %d of the crew did not live to see it." % killed
	var targets := [["Buildings destroyed", "%d of %d" % [flat, harm.size()]], ["Buildings damaged", str(hurt)]]
	if Land.sites.size() > 1:
		targets = []
		for i in Land.sites.size():
			var there := Land.sites[i]
			var gone := 0
			for k: int in there.works.size():
				gone += int(harm[there.first + k] >= 0.99)
			targets.append([str(there.name).capitalize(), ("Out of action" if finished(i) else "Damaged" if harmed(i) > 0.0 else "Not hit") + ", %d of %d destroyed" % [gone, there.works.size()]])
		targets.append(["Flights", str(sortie)])
	return {
		"title": "MISSION REPORT",
		"lines": targets + [
			["Bombs dropped", "%d of %d x %s" % [dropped - let_go, load_size, Bombs.title(kind)] + (", %d let go" % let_go if let_go > 0 else "") if sortie == 1 else "%d, the last %s" % [dropped - let_go, Bombs.title(kind)]], ["Fighters shot down", str(shot)],
			["Flying time", "%d min %02d s" % [int(seconds) / 60, int(seconds) % 60]], ["Landing", landing],
			["Damage", game.combat.damage_report()],
			["Radio", game.radio.report()], ["Crew", game.wounds.report()], ["Fires aboard", game.fires.report()], ["Engine fires", game.engine_fires.report()],
		],
		"verdict": bombing + " " + ending,
		"won": not lost and at_home and to_do() == 0,
	}


func _verdict(dropped: int) -> String:
	var many := Land.sites.size()
	if many > 1:
		var done := many - to_do()
		if done == many:
			return "Both targets are out of action." if many == 2 else "All %s targets are out of action." % ["", "", "", "three", "four", "five"][many]
		if done > 0:
			return "%d of the %d targets %s out of action." % [done, many, "is" if done == 1 else "are"]
		return "None of the targets is out of action." if dropped > 0 else "The bombs were never dropped."
	var what: String = Land.sites[0].name
	var worst := 0
	for h in harm:
		worst += int(h >= 0.99)
	if worst >= 5:
		return "The %s is out of action." % what
	if finished(0):
		return "The %s is badly damaged." % what
	if harmed(0) > 0.0:
		return "The %s is damaged but still running." % what
	if let_go > 0 and let_go == dropped:
		return "The bombs were let go to save the plane."
	return "The target was not hit." if dropped > 0 else "The bombs were never dropped."


## Everyone goes back to the runway.
@rpc("authority", "call_local", "reliable")
func again(epoch: int) -> void:
	var show := func() -> void:
		begin(true)
		game.combat.reset()
		game.flight.begin(start_state())
		game.flight.epoch = epoch
		game.mission_moved()
		game.ai.restart()
	if Net.is_host():
		show.call()
	else:
		Net.receive(true, show)


# --- the bombardier --------------------------------------------------------

## Only the bombardier works the doors and the release.
func _is_bombardier(id: int) -> bool:
	return game.seats.get("bombardier", 0) == id


@rpc("any_peer", "call_local", "reliable")
func ask_doors(open: bool) -> void:
	var sender := multiplayer.get_remote_sender_id()
	Net.receive(true, func() -> void:
		if Net.is_host() and _is_bombardier(sender):
			set_doors(open))


func set_doors(open: bool) -> void:
	if on and not dropping and open != doors_open and (game.flight.shown.ground == FlightState.FLYING or not open):
		doors_open = open
		_share()


## Drops a stick of bombs from exactly where the bombardier saw the plane.
@rpc("any_peer", "call_local", "reliable")
func ask_release(state: PackedFloat64Array) -> void:
	var sender := multiplayer.get_remote_sender_id()
	Net.receive(true, func() -> void:
		if Net.is_host() and _is_bombardier(sender) and state.size() == FlightState.SIZE:
			release(state))


## Whether the bombs really went.
func release(state: PackedFloat64Array) -> bool:
	if not on or bombs <= 0 or not doors_open or doors < 0.95 or _busy > 0.0 or dropping:
		return false
	var many := mini(stick, bombs)
	_busy = many * every + 0.3
	bombs -= many
	away.rpc(state, load_size - bombs - many, many, randi())
	return true


# The last resort: all the bombs at once, to make the plane light enough to get home.
# They fall safe, without going off, so it is no quick way to bomb something.

## Holding the key long enough lets them go. The pilot and the bombardier can.
func hold_drop(pressed: bool, delta: float) -> void:
	var before := _held
	_held = _held + delta if pressed and may_let_go(game.multiplayer.get_unique_id()) else 0.0
	if before == 0.0 and _held > 0.0 and game._hud:
		game._hud.notice("Keep holding J to let all the bombs go")
	if before < HOLD and _held >= HOLD:
		ask_let_go.rpc_id(1)


func may_let_go(id: int) -> bool:
	return on and bombs > 0 and not dropping and step != OVER and game.flight.shown.ground == FlightState.FLYING \
		and (_is_bombardier(id) or game.seats.get("pilot", 0) == id)


@rpc("any_peer", "call_local", "reliable")
func ask_let_go() -> void:
	var sender := multiplayer.get_remote_sender_id()
	Net.receive(true, func() -> void:
		if Net.is_host() and (may_let_go(sender) or sender == 1 and int(game.seats.get("pilot", 0)) < 0):
			let_all_go())


## The host's side.
func let_all_go() -> void:
	if not on or bombs <= 0 or dropping or game.flight.shown.ground != FlightState.FLYING:
		return
	set_doors(true)
	dropping = true
	_tell_drop()
	_share()


func _tell_drop() -> void:
	if game._hud:
		game._hud.notice("Letting all the bombs go to save the plane")


func _drop_all(delta: float) -> void:
	if _shut_in > 0.0:
		_shut_in -= delta
		if _shut_in <= 0.0:
			dropping = false
			set_doors(false)
			_share()
	elif dropping and doors >= 0.95 and _busy <= 0.0:
		var many := bombs
		bombs = 0
		let_go = many
		_busy = many * TOGETHER + 0.3
		_shut_in = _busy + 2.0
		away.rpc(game.flight.shown.pack(), load_size - many, many, randi(), true)


## Whether the plane cannot get where it is going with the bombs aboard. For the AI crew.
func too_heavy() -> bool:
	if bombs <= 0 or dropping or game.flight.margin > 0.2 or game.flight.shown.ground != FlightState.FLYING:
		return false
	var s: FlightState = game.flight.shown
	if step == HOMEWARD or step == LANDING:
		return true
	if step != OUTBOUND and step != BOMB_RUN:
		return false
	if high:
		return s.altitude < HIGH * 0.6
	var there: float = s.altitude + minf(game.flight.margin, 0.0) * Land.target_distance(s) / maxf(s.speed, 1.0)
	# Turning round and the way home cost height as well.
	var back: float = there + minf(game.flight.light_margin, 0.0) * 1.3 * (Land.target.length() + 6000.0) / maxf(s.speed, 1.0)
	return there < LOWEST and s.altitude > 150.0 or back < 100.0


@rpc("authority", "call_local", "reliable")
func away(state: PackedFloat64Array, first: int, many: int, chance: int, safe := false) -> void:
	var show := func() -> void:
		var s := FlightState.unpack(state)
		var luck := RandomNumberGenerator.new()
		luck.seed = chance
		var v := FlightModel.velocity(s)
		drop_heading = s.heading
		v.x *= FlightModel.distance_scale
		v.z *= FlightModel.distance_scale
		for i in many:
			var late := i * (TOGETHER if safe else every)
			var up := s.altitude + v.y * late
			falling.append({"wait": late, "t": 0.0, "x": s.x + v.x * late, "z": s.z + v.z * late, "up": up, "v": v,
				"stray": Vector2(luck.randfn(0.0, 13.0), luck.randfn(0.0, 13.0)), "lasts": _fall(s.x + v.x * late, up, s.z + v.z * late, v, burst_height(s) if not safe else 0.0),
				"burst": burst_height(s),
				"number": first + i, "node": null, "safe": safe})
		bombs = load_size - first - many
		if game._hud:
			var gone := "Bombs away" if bombs > 0 else "Bombs away. The bays are empty"
			if safe:
				gone = "The bombs are gone. She is %s lighter" % Bombs.pounds(many * Bombs.weight(kind))
			elif Bombs.atomic(kind):
				gone = "%s is away. Turn!" % Bombs.title(kind)
			game._hud.notice(gone)
	if Net.is_host():
		show.call()
	else:
		Net.receive(true, show)


## Seconds until a bomb let go here reaches the ground, or the height where it goes off.
static func _fall(x: float, up: float, z: float, v: Vector3, above: float) -> float:
	var t := fall_time(up - above, v.y)
	if above > 0.0:
		return t
	for i in 3:          # the ground there may be a hillside
		t = fall_time(up - Land.hill(x + v.x * t, z + v.z * t), v.y)
	return t


static func fall_time(up: float, rising: float) -> float:
	return (rising + sqrt(rising * rising + 2.0 * FlightModel.GRAVITY * maxf(up, 0.0))) / FlightModel.GRAVITY


## How far above the sea the bombs go off. Only atomic ones do so in the air. Dropped from
## lower than that, those go off on the ground.
static func burst_height(s: FlightState) -> float:
	var up: float = Bombs.KINDS[kind].get("burst", 0.0)
	return up if s.altitude > up + 150.0 else 0.0


## Where a stick dropped now would land, as x and z in the world. The middle of
## the stick, because that is what the bombardier aims with.
static func impact(s: FlightState) -> PackedFloat64Array:
	var v := FlightModel.velocity(s) * FlightModel.distance_scale
	var t := _fall(s.x, s.altitude, s.z, Vector3(v.x, FlightModel.climb_rate(s), v.z), burst_height(s)) + (stick - 1) * every * 0.5
	return PackedFloat64Array([s.x + v.x * t, s.z + v.z * t])


## The bombardier may turn the plane gently while the pilot's hands are off.
@rpc("any_peer", "call_local", "unreliable")
func nudge(way: float) -> void:
	var sender := multiplayer.get_remote_sender_id()
	Net.receive(false, func() -> void:
		if _is_bombardier(sender) or sender == 1 and game.seats.get("bombardier", 0) < 0:      # the host speaks for the AI crew
			nudged = 0.0 if way != 0.0 else nudged
			_nudge = clampf(way, -1.0, 1.0)
			_nudge_left = 0.4)


## How the plane should be flown for the bombardier, or 0.
func steering(s: FlightState, held: float) -> float:
	if not on or _nudge_left <= 0.0 or absf(held) > 0.05 or s.ground != FlightState.FLYING or not game.seats.has("bombardier"):
		return held
	var want := _nudge * deg_to_rad(12.0)
	return clampf((want - s.bank) * 5.0, -0.7, 0.7)


# --- every frame, on every PC ----------------------------------------------

func update(delta: float) -> void:
	doors = move_toward(doors, 1.0 if doors_open else 0.0, delta / 2.2)
	game.hull.show_doors(doors)
	if not on:
		return
	burst.update(delta)
	var s: FlightState = game.flight.shown
	if _scenery:
		_scenery.show_near(s)
		_scenery.aim_guns(s, game.flak)
		_scenery.serve(s, served() if step == RESTOCK else -1.0)
	if step == RESTOCK:
		if not Net.is_host():
			service += delta
		game.hull.show_bombs(clampi(int(remap(served(), 0.4, 0.95, 0.0, load_size)), 0, load_size))
	if Land.sites.size() > 1 and Land.nearest(s.x, s.z).id != _craters_at:
		game.outside.show_craters(_craters_near())
	var hit := false
	for i in range(falling.size() - 1, -1, -1):
		var bomb := falling[i]
		if bomb.wait >= 0.0:               # the first one waits 0 seconds, but has to leave the bay too
			bomb.wait -= delta
			if bomb.wait > 0.0:
				continue
			bomb.t = -bomb.wait
			bomb.wait = -1.0
			game.hull.show_bombs(load_size - int(bomb.number) - 1)
			bomb.node = _make_bomb()
		else:
			bomb.t += delta
		if bomb.t >= bomb.lasts:
			if bomb.node:
				bomb.node.queue_free()
			_land_bomb(bomb)
			falling.remove_at(i)
			hit = true
		elif bomb.node:
			_place_bomb(bomb, s)
	if hit and Net.is_host():
		_share()
		_show()


func _make_bomb() -> Node3D:
	if DisplayServer.get_name() == "headless":
		return null
	var node: Node3D = game.hull.loose_bomb()
	game.outside.add_child(node)
	return node


func _place_bomb(bomb: Dictionary, s: FlightState) -> void:
	var v: Vector3 = bomb.v
	var t: float = bomb.t
	# It starts in its rack and strays a little on the way down.
	var rack: Vector3 = s.basis() * game.hull.rack(bomb.number)
	var part: float = t / bomb.lasts
	var fall := v.y * t - 0.5 * FlightModel.GRAVITY * t * t
	bomb.node.position = Vector3(bomb.x + v.x * t + bomb.stray.x * part - s.x, bomb.up + fall - s.altitude, bomb.z + v.z * t + bomb.stray.y * part - s.z) + rack * (1.0 - part)
	var way := Vector3(v.x, (v.y - FlightModel.GRAVITY * t) * 0.92, v.z)
	bomb.node.basis = Basis.looking_at(way, Vector3.UP if absf(way.normalized().y) < 0.98 else Vector3.RIGHT)


func _land_bomb(bomb: Dictionary) -> void:
	var x: float = bomb.x + bomb.v.x * bomb.lasts + bomb.stray.x
	var z: float = bomb.z + bomb.v.z * bomb.lasts + bomb.stray.y
	var made: Dictionary = Bombs.KINDS[kind]
	if bomb.safe:
		if _scenery:
			_scenery.explode(x, z, 0.3 if not Land.is_land(x, z) else 0.12)
		return
	if Bombs.atomic(kind):
		burst.begin(x, z, maxf(bomb.burst, 20.0), made.kilotons)
		if Net.is_host() and not high:
			burst.wreck(harm)
			if Land.is_land(x, z):
				craters.append(Vector3(x, z, made.crater))
		return
	var hits: Array[Vector2] = [Vector2(x, z)]
	if made.has("scatters"):
		# The cluster comes apart on the way down. The same everywhere, so that everyone sees the same fires.
		var luck := RandomNumberGenerator.new()
		luck.seed = int(bomb.stray.x * 1000.0) * 31 + int(bomb.number)
		for i in int(made.scatters) - 1:
			hits.append(Vector2(x, z) + Vector2(luck.randfn(0.0, 27.0), luck.randfn(0.0, 27.0)))
	if _scenery:
		_scenery.explode(x, z, made.blast)
		if made.has("scatters"):
			for hit in hits:
				_scenery.burn(hit.x, hit.y)
	var s: FlightState = game.flight.shown
	var away_by := Vector3(x - s.x, -s.altitude, z - s.z)
	get_tree().create_timer(away_by.length() / 340.0, false).timeout.connect(func() -> void:
		game.combat._play_at(GunSound.boom(), (s.basis().inverse() * away_by).normalized() * 30.0, 2.0 - away_by.length() * 0.004 + 9.0 * log(made.blast) / log(2.0), 25.0)
		game.combat.shake = maxf(game.combat.shake, clampf(1.0 - away_by.length() / (900.0 * float(made.blast)), 0.0, 0.8)))
	if not Net.is_host():
		return
	if Land.is_land(x, z):
		craters.append(Vector3(x, z, made.crater))
		for i in Land.guns.size():
			if game.flak.silenced(i):
				quiet |= 1 << i           # also when that crater is forgotten
		if craters.size() > CRATERS:
			craters.remove_at(0)
	for i in Land.standing.size():
		var w := Land.standing[i]
		for hit in hits:
			var off := Vector2(absf(hit.x - w[0]) - w[2] * 0.5, absf(hit.y - w[1]) - w[4] * 0.5)
			var gap := Vector2(maxf(off.x, 0.0), maxf(off.y, 0.0)).length()
			harm[i] = maxf(harm[i], minf(Bombs.worst(kind, w[2] * w[4]), harm[i] + Bombs.harm(kind, w[2] * w[4], gap)))


# --- what to tell the crew -------------------------------------------------

func briefing() -> Array:
	if high:
		return [
			"HIGH MISSION",
			"Target: The city on the river delta. Aim at the T-shaped bridge in its middle",
			"Course: %03d to the target, %s to go" % [roundi(HIGH_RUN), miles(HIGH_FAR)],
			"Altitude: 31,000 feet, above their guns and most of their fighters",
			"Load: one %s, %s" % [Bombs.title(kind), Bombs.pounds(Bombs.weight(kind))],
			"The bomb: As strong as %s tons of TNT. It goes off %s feet up, 43 seconds after the drop." % [_commas(Bombs.KINDS[kind].kilotons * 1000.0), _commas(Bombs.KINDS[kind].burst * 3.2808)],
			"",
			"CREW",
			"Pilot: Hold 31,000 feet and 330 mph. After the drop, turn hard right to %s, nose a little down." % _degrees(HIGH_RUN + ESCAPE),
			"Bombardier: Open the doors, line up on the bridge, drop. Allow for a long fall.",
			"Navigator: Tell the pilot what to steer.",
			"Engineer: Full power for the turn. Keep all four running.",
			"Tail gunner: You see it best. Call out the shock wave when it comes.",
			"Everyone else: Sit down before the bomb goes off. Do not look at the flash.",
			"",
			"Shock wave: It takes about a minute to reach us. Ten miles away it shakes the plane, at five it breaks it.",
			"Echo: A second one follows, thrown back by the ground.",
			"First aid: Hold H beside a wounded crewmate.",
			"Crew list: C shows who sits where, and lets you change places.",
		]
	var made: Dictionary = Plans.LIST[plan]
	var single := Land.sites.size() == 1
	var way := rad_to_deg(fposmod(atan2(Land.target.x, -Land.target.y), TAU))
	var far := Land.target.length()
	var lines := [made.title]
	if single:
		lines.append("Target: " + str(Land.sites[0].tell))
		lines.append("Course: %s out, %s home, %s each way" % [_degrees(way), _degrees(way + 180.0), miles(far)])
	else:
		for i in Land.sites.size():
			var there := Land.sites[i]
			var p: Vector2 = there.place
			var state := " DONE." if finished(i) else ""
			lines.append("Target %d:%s %s. %s from home, %s" % [i + 1, state, there.tell, _degrees(rad_to_deg(atan2(p.x, -p.y))), miles(p.length())])
	lines.append("Altitude: 4,000 feet, just under the clouds")
	lines.append("Load: %d x %s, in two drops of %d" % [load_size, Bombs.title(kind), stick] if load_size > 1 else "Load: one %s bomb. Make it count" % Bombs.title(kind))
	if single or Bombs.atomic(kind):
		lines.append("Bomb type: %s, for %s." % [Bombs.KINDS[kind].model, Bombs.KINDS[kind].use] + (" From this low we will not get away from it." if Bombs.atomic(kind) else ""))
	if made.has("warn"):
		lines.append("Careful: " + str(made.warn))
	lines.append_array([
		"",
		"CREW",
		"Pilot: Take off to the north. Hold steady over the target.",
		"Bombardier: Open the doors, line up, drop.",
		"Navigator: Tell the pilot what to steer.",
		"Engineer: Keep the engines running." if game.hull.stations.has("engineer") else "Top gunner: Mend the engines between attacks.",
		"Radio operator: Listen in on their fighters, call ours, jam the radar.",
		"Gunners: Expect fighters once we leave the island.",
		"",
		"Out of bombs: Land at home and stop. The ground crew loads bombs and fuel, mends the plane and sees to the wounded, and we go again.",
		"Flak: Four batteries around %s. Weave on the way in, then hold steady to bomb." % ("the works" if made.key == "works" else "each target"),
		"Too heavy: With engines out, the pilot or bombardier holds J to drop everything.",
		"First aid: Hold H beside a wounded crewmate.",
	])
	if single:
		lines.append("Crew list: C shows who sits where, and lets you change places.")
	return lines


static func miles(meters: float) -> String:
	var m := meters / MILE
	return ("%.1f miles" % m) if m < 10.0 else ("%d miles" % roundi(m))


static func _degrees(degrees: float) -> String:
	return "%03d" % (roundi(fposmod(degrees, 360.0)) % 360)


## While an atomic bomb falls, and until its shock has passed.
func waiting() -> bool:
	return not falling.is_empty() and Bombs.atomic(kind) and not falling[0].safe or burst.on and burst.felt < 2 and burst.age < 120.0


## Where to turn after the drop.
func escape_heading() -> float:
	return fposmod(drop_heading + deg_to_rad(ESCAPE), TAU)


func _wait_line(s: FlightState, pilot: bool) -> String:
	var turn := ""
	var off := absf(rad_to_deg(angle_difference(s.heading, escape_heading())))
	if pilot and off > 12.0:
		turn = "Turn hard right to %s, nose a little down. " % _degrees(rad_to_deg(escape_heading()))
	if not falling.is_empty():
		var left := maxi(ceili(falling[0].lasts - falling[0].t), 0)
		return turn + ("%d seconds to the burst" % left if left != 1 else "1 second to the burst") + ("" if pilot else ". Look away and hold on")
	if burst.felt == 0:
		return turn + "The shock wave is coming. %d seconds" % ceili(burst.seconds_left())
	return turn + "Hold on. The echo from the ground follows"


## What the ground crew is doing.
func _service_line() -> String:
	var now := served()
	var what := "The trucks are coming out to us"
	if now > 0.85:
		what = "Last bombs going in"
	elif now > 0.4:
		what = "Loading %d x %s, %sand filling the tanks" % [load_size, Bombs.title(kind), "ammunition " if Ammo.limited else ""]
	elif now > 0.12:
		what = "Mending the plane and seeing to the wounded"
	return "%s. %d%%   Next: the %s" % [what, roundi(now * 100.0), site().name] + ("   L other bombs" if may_reload(Net.my_id()) else "") + ("   End finishes the mission here" if may_stop() else "")


## What the target is called, with its number when there are more.
func target_name() -> String:
	return "the target" if high or Land.sites.size() < 2 else "the " + str(site().name)


## What everybody is told when the next step begins.
func news() -> String:
	var many := Land.sites.size() > 1
	var done := Land.sites.size() - to_do()
	var out := ""
	if many and done > _told_done:
		out = ("All targets are out of action" if to_do() == 0 else "Target out of action") + ". "
	_told_done = done
	var way := _degrees(rad_to_deg(Land.heading_to(game.flight.shown, Land.target)))
	match step:
		OUTBOUND:
			if not many:
				return "Airborne. The target is to the north-east"
			return (out if out else "Airborne. ") + "Next is %s, heading %s" % [target_name(), way]
		BOMB_RUN: return out + "Target ahead. Bombardier, take the sight"
		HOMEWARD:
			if to_do() == 0 and many:
				return out + "Turn for home"
			return out + ("Bombs gone. " if bombs == 0 else "Leaving the target. ") + ("Turn for home" if not many else "Home for more bombs")
		LANDING: return "Home field ahead. Wheels down before you land"
		RESTOCK: return "Stay aboard. The ground crew is coming out to us"
	return ""


## One line for the crew, and for the pilot what to do next.
func objective(station: String) -> String:
	if not on or step == OVER:
		return ""
	var s: FlightState = game.flight.shown
	var pilot := station == "pilot"
	if dropping:
		return "The bombs are going"
	if waiting():
		return _wait_line(s, pilot)
	if step == RESTOCK:
		return _service_line()
	if bombs > 0 and step > TAKE_OFF and s.ground == FlightState.FLYING and (pilot or station == "bombardier") and game.flight.margin < 0.0:
		return "Too heavy to hold this height. Hold J to let all the bombs go"
	match step:
		TAKE_OFF:
			if not pilot:
				return "Take off"
			if s.ground == FlightState.FLYING:
				return "Airborne. Hold the nose slightly up"
			if s.throttle < 0.9:
				return "Take off: hold Shift for full power"
			return "Take off: keep straight with A and D, pull back with S at %d mph" % (ceili(FlightModel.lift_off(game.flight.mass) * 2.237 / 5.0) * 5) if s.speed < FlightModel.lift_off(game.flight.mass) else "Pull back with S"
		OUTBOUND, BOMB_RUN:
			var way := rad_to_deg(Land.heading_to(s, Land.target))
			var far := miles(Land.target_distance(s))
			if pilot and s.gear > 0.5 and s.lever > 0.5:
				return "Raise the wheels with G and climb to 4,000 feet"
			if step == OUTBOUND:
				return "Fly to %s: heading %03d, %s, %s feet" % [target_name(), roundi(way) % 360, far, "31,000" if high else "4,000"]
			if station == "bombardier":
				if bombs == 0:
					return "Bombs away. Close the doors with B"
				if not doors_open:
					return "Bomb run: %s to go. Open the doors with B" % far
				if not game.sight.open:
					return "Bomb run: %s to go. Take the bombsight with F" % far
				if Bombs.atomic(kind):
					return "Bomb run: %s to go. Steer the line over the %s, and click when the mark reaches it" % [far, "T-shaped bridge" if high else str(site().mark)]
				return "Bomb run: %s to go. Steer the line over the %s, and click when the mark reaches them" % [far, "works" if site().id == "works" else left_standing()]
			if pilot and bombs > 0 and Land.target_distance(s) > 3500.0 and game.flak.in_reach(s):
				return "Flak. Weave to spoil their aim, back on %03d by 2 miles. %s to go" % [roundi(way) % 360, far]
			if pilot:
				return "Bomb run: heading %03d, %s. Hold steady and let the bombardier steer" % [roundi(way) % 360, far]
			return "Bomb run: %s to %s" % [far, target_name()]
		HOMEWARD:
			if high:
				return "Steer %s for home. The cloud is still rising behind us" % _degrees(HIGH_RUN + ESCAPE + 90.0) if burst.on else "Steer %s for home" % _degrees(HIGH_RUN + ESCAPE + 90.0)
			return ("Fly home for more bombs" if to_do() > 0 and Land.sites.size() > 1 else "Fly home") + ": heading %03d, %s" % [roundi(rad_to_deg(Land.heading_to(s, Vector2.ZERO))) % 360, miles(Land.home_distance(s))]
		LANDING:
			return approach(s) if pilot else "Landing"
	return ""


## Talks the pilot down.
func approach(s: FlightState) -> String:
	if s.ground != FlightState.FLYING:
		return "Throttle back with Ctrl, hold Space to brake"
	var side := signf(s.z)                              # -1 is north of the field
	var threshold := absf(s.z) - Land.RUNWAY_LONG * 0.5
	var facing := 180 if side < 0.0 else 0
	var off := absf(rad_to_deg(angle_difference(s.heading, deg_to_rad(facing))))
	var out := "Land: runway %03d" % (facing if facing > 0 else 360)
	if s.gear < 0.95:
		out += ", lower the wheels with G" if s.lever < 0.5 else ", wheels coming down"
	if threshold < 0.0 and off < 40.0:
		return out + ", ease back and let it settle"
	if off > 60.0:
		return out + ", line up with it from %s" % miles(maxf(threshold, 0.0))
	var line := s.x * -side
	out += ", %s" % miles(maxf(threshold, 0.0))
	if absf(s.x) > 40.0 + threshold * 0.05:
		out += ", steer %s" % ("left" if line * 1.0 < 0.0 else "right")
	var wanted := threshold * tan(deg_to_rad(3.2)) + 14.0
	if s.altitude > wanted * 1.3 + 25.0:
		out += ", too high"
	elif s.altitude < wanted * 0.65 - 5.0:
		out += ", too low"
	else:
		out += ", height good"
	var stall: float = game.flight.stall()
	if s.speed > stall * 1.5:
		out += ", slow to %d mph" % (roundi(stall * 1.3 * 2.237 / 5.0) * 5)
	elif s.speed < stall * 1.15:
		out += ", more power"
	return out
