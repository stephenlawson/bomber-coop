extends Node
## Measures how smooth the game looks from one player's seat, then writes JSON.

var game: Node
var _time := 0.0
var _settled := 0.0
var _last_pos: Dictionary = {}
var _last_flight: FlightState
var _walk_speeds: Array[float] = []
var _walked := 0.0
var _hops := 0
var _low := INF
var _outside := 0
var _crawled := 0.0
var _turn := 0.0
var _roll := 0.0
var _roll_jump := 0.0
var _last_roll_rate := INF
var _roll_jump_at := 0.0
var _heading_jump := 0.0
var _last_turn_rate := INF
var _height_jump := 0.0
var _last_climb := INF
var _bombs_seen := 0
var _ground_skip := 0.0
var _last_ground := -1.0
var _long_frames := 0
var _frames := 0
var _let_through := 1.0
var _fired_before := 0
var _shells_before := 0
var _pilots: Dictionary = {}
var _most_crew := 0
var _most_people := 0
var _together := {}      # the score while everyone was still aboard
var _seated := 0.0
var _aimed := 0.0         # seconds a target was near the middle of the sight
var _last_time := 0.0
var _hurt := 0
var _fires := {}          # the same for what burns
var _ammo := {}           # and for the ammunition
var _lit := 0
var _radio := {}          # and for the radio
var _pistols := {}
var _fell := 0.0               # how far away someone else fell
var _hop := 0.0                # and the most they moved in one frame
var _fell_at := Vector3.INF
var _wounds := {}         # who was hurt while everyone was still aboard
var _down := 0.0          # seconds I was passed out
var _fighters: Dictionary = {}      # number -> where it was
var _fighter_slips: Array[float] = []
var _fighters_seen: Dictionary = {}
var _nicks := {}                 # number -> seconds it was seen under the bomber


func _process(delta: float) -> void:
	_time += delta
	if game.crew.keys().filter(func(id: int) -> bool: return id > 0).size() >= int(Args.number("expect", 1)):
		_settled += delta
	if _time > Args.number("duration", 20.0):
		_write()
		return
	# Other people's motion is played back by the real clock, so judge it by that.
	var elapsed := Net.frame_time - _last_time
	_last_time = Net.frame_time
	if Args.has("scarred") and Net.is_host() and _settled < 2.0 and game.combat.struck().is_empty():
		load("res://tests/speed.gd").shoot_up(game, int(Args.number("scarred")))      # before the friends join
		for spot: Array in game.hull.gun_spots:
			for i in 4:
				var to: Vector3 = spot[0] + Vector3(randf_range(-0.2, 0.2), 0.1 * i, randf_range(-0.2, 0.2))
				game.hull.glass.add(game.hull.glass.strike(to + spot[1] * 9.0, to - spot[1]).get("marks", []))
	if Args.has("bloodied") and Net.is_host() and _settled < 2.0 and game.wounds.blood.stains.is_empty():
		_bleed()
	if _settled < 2.0:
		_fired_before = game.combat.rounds_fired   # the host is aboard first
		_shells_before = game.flak.fired
		return
	_frames += 1
	_let_through = minf(_let_through, Net.let_through())
	_most_crew = maxi(_most_crew, game.crew.size())
	# Not the whole crew: an AI takes over from whoever leaves, so that number stays the same.
	var people: int = game.crew.keys().filter(func(id: int) -> bool: return id > 0).size()
	_most_people = maxi(_most_people, people)
	if people == _most_people:
		_wounds = {"hits": game.wounds.hits, "faints": game.wounds.faints, "treated": game.wounds.treated,
			"times": _by_name("times"), "down": _by_name("down"), "dressed": _by_name("dressed"), "dead": _by_name("dead")}
		_pistols = {"mine": game.sidearm.fired, "used": game.sidearm._used.values(), "seen": _pistols.get("seen", false) or game.crew.values().any(func(m: CrewMember) -> bool: return not m.is_me and m.armed),
			"watching": game.spectator.on(), "holes": _pistol_holes()}
		_together = {"nicks": _nicks.duplicate(), "shells": game.combat.shells_taken, "kills": game.combat.kills.values().reduce(func(a: int, b: int) -> int: return a + b, 0), "bomber_hits": game.combat.hits_taken, "holes": game.combat.struck().size(), "glass": game.hull.glass.marks.size(), "glass_seed": game.hull.glass.marks.slice(0, 6).map(func(m: Array) -> Array: return [m[0], snappedf(m[1].x, 0.001), snappedf(m[1].y, 0.001), snappedf(m[1].z, 0.001), m[3]]), "fired": game.combat.rounds_fired - _fired_before}
		var r: Radio = game.radio
		_radio = {"calls": r.calls, "escort": r.escort, "code": r.code, "wave": r.wave.get("number", 0), "told": r.told, "warnings": r.warnings, "jam_seconds": r.jam_seconds,
			"heard": _radio.get("heard", false) or r.told, "jammed": _radio.get("jammed", false) or r.jammed, "ours": game.combat.escorts.size()}
		var a: Ammo = game.ammo
		_ammo = {"limited": Ammo.limited, "left": a.left.duplicate(), "boxes": a.boxes.map(func(b: Array) -> Array: return [snappedf(b[0].x, 0.01), snappedf(b[0].y, 0.01), snappedf(b[0].z, 0.01), b[2], str(game.roster.get(b[3], "")), b[4]]),
			"carried": a.carried, "shown": game.crew.values().filter(func(c: CrewMember) -> bool: return c.burden).size()}
		_fires = {"started": game.fires.started, "put_out": game.fires.put_out, "burning": _burning(), "held": _held(), "charge": Array(game.fires.charge),
			"shown": game.crew.values().filter(func(c: CrewMember) -> bool: return c.carrying).size(), "engines": game.engine_fires.burning.keys(), "bottles": game.engine_fires.bottles, "engines_started": game.engine_fires.started,
			"seen_spray": _fires.get("seen_spray", false) or game.fires.held.keys().any(func(id: int) -> bool: return game.fires.sprays(id))}
	for member: CrewMember in game.crew.values():
		if member.falling and not member.is_me and member.shown_position().length() < 700.0:
			var at := member.shown_position()
			_fell = maxf(_fell, at.length())
			if _fell_at != Vector3.INF:
				_hop = maxf(_hop, at.distance_to(_fell_at))
			_fell_at = at
	if Args.has("test-fires") and Net.is_host():
		_light_fires()
	if Args.has("test-wounds") and Net.is_host():
		_hurt_people()
	if game.wounds.down(Net.my_id()):
		_down += delta
	if game.me() and game.me().seated:
		_seated += delta
		if game.me().firing:
			_aimed += delta
	# A hiccup in the test PC itself is not the game's fault, so note it.
	if delta > 0.05 or elapsed > 0.05 or elapsed <= 0.0:
		_long_frames += 1
		_last_flight = null
		_last_ground = -1.0
		_last_roll_rate = INF
		_last_turn_rate = INF
		_last_climb = INF
		_last_pos.clear()
		_fighters.clear()
		return
	_pilots[game.pilot_id] = true
	for id: int in game.crew:
		var member: CrewMember = game.crew[id]
		var at := member.shown_position()
		if not member.seated:
			_low = minf(_low, at.y - game.hull.lowest)
			if not member.is_me and game.hull.is_crawl(at):
				_crawled += delta
		if not member.seated and game.hull.is_outside(at):
			_outside += 1
		if _last_pos.has(id) and not member.is_me and not member.seated:
			var step := Vector2(at.x - _last_pos[id].x, at.z - _last_pos[id].z).length()      # steps go up as well
			if step > 0.35:
				_hops += 1   # sitting down and standing up
			else:
				_walk_speeds.append(step / elapsed)
				_walked += step
		_last_pos[id] = at
	# How far each fighter is from where its own speed should have taken it.
	var now_there := {}
	for f: Fighter in game.combat.fighters.values():
		_fighters_seen[f.number] = true
		if f is Nick:
			_nicks[str(f.number)] = _nicks.get(str(f.number), 0.0) + (delta if f.phase == Fighter.UNDER else 0.0)
		if _fighters.has(f.number):
			_fighter_slips.append((f.shown_at - _fighters[f.number] - f.shown_speed * (delta if Net.is_host() else elapsed)).length())
		now_there[f.number] = f.shown_at
	_fighters = now_there
	var s: FlightState = game.flight.shown
	var dt: float = delta if game.flight.flying else elapsed
	if _last_flight:
		var moved := Vector2(s.x - _last_flight.x, s.z - _last_flight.z).length()
		var ground := moved / dt / FlightModel.distance_scale
		if _last_ground >= 0.0:
			_ground_skip = maxf(_ground_skip, absf(ground - _last_ground) * dt)
		_last_ground = ground
		var climb := (s.altitude - _last_flight.altitude) / dt
		if _last_climb != INF:
			_height_jump = maxf(_height_jump, absf(climb - _last_climb) * dt)
		_last_climb = climb
		var turn := rad_to_deg(angle_difference(_last_flight.heading, s.heading)) / dt
		var roll := rad_to_deg(s.bank - _last_flight.bank) / dt
		_turn = maxf(_turn, absf(turn))
		_roll = maxf(_roll, absf(roll))
		# Sudden changes in rate are what the eye reads as a jerk.
		if _last_roll_rate != INF:
			if absf(roll - _last_roll_rate) * dt > _roll_jump:
				_roll_jump = absf(roll - _last_roll_rate) * dt
				_roll_jump_at = _time
			_heading_jump = maxf(_heading_jump, absf(turn - _last_turn_rate) * dt)
		_last_roll_rate = roll
		_last_turn_rate = turn
	_last_flight = s.copy()
	_bombs_seen = maxi(_bombs_seen, game.mission.falling.size())


func _write() -> void:
	set_process(false)
	_walk_speeds.sort()
	_fighter_slips.sort()
	var fn := _fighter_slips.size()
	var c: Combat = game.combat
	var n := _walk_speeds.size()
	var report := {
		"name": Args.text("name"), "plane": game.hull.title,
		"frames": _frames, "let_through": _let_through, "long_frames": _long_frames,
		"flown_km": game.flight.meters_flown / 1000.0,
		"at_km": Vector2(game.flight.shown.x, game.flight.shown.z).length() / 1000.0,
		"crew": _most_crew, "pilots_seen": _pilots.keys(),
		"walked_m": _walked, "hops": _hops,
		"walk_speed_p50": _walk_speeds[n / 2] if n else 0.0,
		"walk_speed_p99": _walk_speeds[int(n * 0.99)] if n else 0.0,
		"walk_speed_max": _walk_speeds[-1] if n else 0.0,
		"below_floor": -_low, "crawled_s": _crawled, "outside_frames": _outside,
		"falls": game.me().fell_count if game.me() else -1,
		"turn_rate_max": _turn, "roll_rate_max": _roll,
		"roll_jump_deg": _roll_jump, "roll_jump_at": _roll_jump_at, "heading_jump_deg": _heading_jump,
		"ground_skip_m": _ground_skip, "height_jump_m": _height_jump,
		"mission": {"plan": Mission.plan, "at": game.mission.at, "sortie": game.mission.sortie, "to_do": game.mission.to_do(), "fuel": Array(game.combat.damage.fuel), "land": [Land.target.x, Land.target.y], "let_go": game.mission.let_go, "pounds": game.flight.mass / FlightModel.POUND, "climb": game.flight.margin, "on": game.mission.on, "step": game.mission.step, "bombs": game.mission.bombs, "harm": Array(game.mission.harm),
			"craters": game.mission.craters.size(), "kind": Mission.kind, "widest": Array(game.mission.craters).reduce(func(most: float, c: Vector3) -> float: return maxf(most, c.z), 0.0), "shells": game.flak.fired - _shells_before, "hits": game.combat.hits_taken, "engines": Array(game.combat.engines), "flat": game.mission.destroyed(), "falling_seen": _bombs_seen,
			"altitude": game.flight.shown.altitude, "gear": game.flight.shown.gear, "ground": game.flight.shown.ground},
		"atom": {"age": game.mission.burst.age, "high": Mission.high, "on": game.mission.burst.on, "x": game.mission.burst.x, "z": game.mission.burst.z, "felt": game.mission.burst.felt, "felt_at": game.mission.burst.felt_at, "g": game.mission.burst.felt_g, "dead": game.wounds.lost()},
		"nicks": _together.get("nicks", {}), "shells": _together.get("shells", 0), "fighters_seen": _fighters_seen.size(), "fighter_slip_p99": _fighter_slips[int(fn * 0.99)] if fn else 0.0,
		"fighter_slip_max": _fighter_slips[-1] if fn else 0.0,
		"bay": {"open": game.bay_doors.open, "first": game.hull.first, "fell": _fell, "hop": _hop, "blood": game.wounds.blood.stains.any(func(s: Blood.Stain) -> bool: return s.at.y < -1.3)}, "pistols": _pistols, "wounds": _wounds.merged({"flown_down": _down}), "blood": _blood(), "blood_seen": _blood_seen(),
		"fires": _fires, "ammo": _ammo, "radio": _radio,
		"seated": _seated, "trigger": _aimed, "kills": _together.get("kills", 0), "killers": c.kills.size(),
		"bomber_hits": _together.get("bomber_hits", 0), "holes": _together.get("holes", 0), "glass": _together.get("glass", 0), "first_glass": _together.get("glass_seed", []), "engines": Array(c.engines), "fired": _together.get("fired", 0), "hit": c.rounds_hit,
	}
	var file := FileAccess.open(Args.text("report"), FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "  "))
	file.close()
	get_tree().quit(0)


## Makes sure there is something to treat, then leaves time to treat it, so that
## everyone reports the same when they leave.
func _hurt_people() -> void:
	if _hurt == 0 and _settled > 3.0:
		_hurt = 1
		for id: int in game.crew:
			if game.crew[id].station == "top":
				game.wounds.knock_out(id)
	elif _hurt == 1 and _settled > 6.0:
		_hurt = 2
		game.wounds.wound(1, 30.0)
	elif _hurt == 2 and _settled > 11.0:
		_hurt = 3
		game.wounds._often = 0.0


## Blood from before the friends join: they must see that too.
func _bleed() -> void:
	var b: Blood = game.wounds.blood
	for i in 60:
		b._note(Blood.DROP, game.hull.spawn + Vector3(0.0, 0.0, i * 0.02), Vector3.ZERO, 0.02)
	b._note(Blood.SPATTER, game.hull.spawn + Vector3(0.0, 1.0, 0.0), Vector3(0.6, -0.3, 0.5).normalized(), 1.0)
	b._note(Blood.POOL, game.hull.spawn, Vector3.ZERO, Blood.SMALLEST)
	b._send()


## Every place with blood, by its number. A pool is still growing, so its size is left out.
func _blood() -> Dictionary:
	var out := {}
	var b: Blood = game.wounds.blood
	for i in b.stains.size():
		var s := b.stains[i]
		out[b.first + i] = "%d %.3v %.3v %.3f" % [s.kind, s.at, s.way, 0.0 if s.kind == Blood.POOL else s.size]
	return out


## Where the marks ended up, on a PC with a screen.
func _blood_seen() -> Array[String]:
	var out: Array[String] = []
	var marks: MultiMesh = game.wounds.blood._marks
	if marks:
		for i in marks.visible_instance_count:
			var mark := marks.get_instance_transform(i)
			if mark.basis.x.length() > 0.0001:
				out.append("%.3v %.3v %.3v" % [mark.origin, mark.basis.x, mark.basis.z])
	out.sort()
	return out


## One fact about everyone who was wounded, by name.
func _pistol_holes() -> Array:
	return Array(game.combat.struck()).map(func(at: Vector3) -> Array: return [snappedf(at.x, 0.01), snappedf(at.y, 0.01), snappedf(at.z, 0.01)])


func _by_name(what: String) -> Dictionary:
	var out := {}
	for id: int in game.wounds.people:
		if game.wounds.people[id].times > 0 or game.wounds.people[id].dead:
			out[game.roster.get(id, str(id))] = game.wounds.people[id][what]
	return out


## One to put out, and later one that still burns when the last friend joins.
func _light_fires() -> void:
	var f: Fires = game.fires
	if _lit == 0 and _settled > 3.0 or _lit == 1 and _settled > 12.0:
		f._begin(f.plan.nearest(Vector3(0, -0.5, -9.0 if _lit == 0 else 2.6), []), Fires.STARTED)
		if _lit == 1:
			game.engine_fires.ignite(1)
			game.engine_fires.ignite(2)
		_lit += 1


func _burning() -> Dictionary:
	var out := {}
	for spot: int in game.fires.burning:
		out[str(spot)] = game.fires.burning[spot]
	return out


## Which extinguisher each person has, by name.
func _held() -> Dictionary:
	var out := {}
	for id: int in game.fires.held:
		out[game.roster.get(id, str(id))] = game.fires.held[id]
	return out
