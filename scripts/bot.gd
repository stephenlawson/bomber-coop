class_name Bot
extends Node
## Plays the game by itself for tests. Later this grows into the AI crew.
##
## --bot=pilot    takes the controls and weaves about
## --bot=walker   paces up and down the plane
## --bot=top      sits in that seat (any station), and shoots if it has guns
## --bot=mission  flies the whole mission, and drops the bombs too if nobody else can
## --bot=bomber   the bombardier for a mission
## --bot=medic    goes to whoever is hurt and helps them
## --face=turn,tilt  that seat looks one way instead, and shoots with --fire
## --bot=stand --stand=x,y,z,turn,tilt  stands somewhere in the plane and looks one way
## --from / --until / --again   when a pilot bot sits, leaves and sits again

var game: Node
var _time := 0.0
var _goal := 0
var _asked_at := -9.0
var _dropped_at := -9.0
var _left_tunnel := true
var _hurt_for := 0.0


func drive(mine: CrewMember, delta: float) -> void:
	_time += delta
	if _first_aid(mine, delta):
		return
	match Args.text("bot"):
		"pilot":
			_fly(mine)
		"walker":
			_walk(mine)
		"stand":
			var spot := Args.text("stand").split_floats(",")
			if _goal == 0:
				_goal = 1
				mine.climb_to(Vector3(spot[0], spot[1], spot[2]))
			mine.look_yaw = deg_to_rad(spot[3])
			mine.look_pitch = deg_to_rad(spot[4])
		"mission":
			_fly_mission(mine)
		"medic":
			_help(mine, delta)
		"bomber":
			_bomb(mine, delta)
		_:
			_sit(mine, Args.text("bot"), delta)


## Bandages its own wound, except close to the ground or the target.
func _first_aid(mine: CrewMember, delta: float) -> bool:
	if Args.text("bot") == "medic":
		return false
	var hurt: bool = game.wounds.of(mine.id).bleed > 0.0
	_hurt_for = _hurt_for + delta if hurt else 0.0
	var low: bool = mine.station == "pilot" and game.mission.on and game.flight.shown.altitude < 300.0
	var aiming: bool = mine.station == "bombardier" and game.mission.step == Mission.BOMB_RUN and Land.target_distance(game.flight.shown) < 3500.0
	game.wounds.hold(_hurt_for > 4.0 and not low and not aiming)
	return game.wounds.busy()


## For tests, so it does not walk but appears next to the patient.
func _help(mine: CrewMember, delta: float) -> void:
	var w: Wounds = game.wounds
	var best := 0
	for id: int in w.people:
		if id != mine.id and game.crew.has(id) and (w.down(id) or w.of(id).bleed > 0.0) and (best == 0 or w.down(id) and not w.down(best)):
			best = id
	_hurt_for += delta
	if best == 0 and w.of(mine.id).bleed > 0.0 and _hurt_for < 11.0:
		w.hold(_hurt_for > 0.5)       # its own wound comes last
		return
	if best == 0 or _hurt_for > 9.0:
		_hurt_for = 0.0
		w.hold(false)
		return
	if w.busy():
		return
	var patient: CrewMember = game.crew[best]
	if w._away(mine.id, best) > Wounds.REACH * 0.8:
		mine.climb_to(patient.hull.stations[patient.station].exit if patient.seated else patient.shown_position())
	w.hold(_hurt_for > 0.5)


func _fly(mine: CrewMember) -> void:
	var wanted := _time >= Args.number("from") and _time < Args.number("until", 1e9) \
		or _time >= Args.number("again", 1e9)
	if wanted != mine.seated and _time - _asked_at > 1.0:
		if not wanted or game.pilot_id == 0:
			_asked_at = _time
			game.ask_for_seat.rpc_id(1, "pilot" if wanted else "")
	if mine.seated:
		game.flight.stick = Vector2(signf(sin(_time * 0.55)), sin(_time * 0.8) * 0.7)


func _sit(mine: CrewMember, station: String, delta: float) -> void:
	if mine.station != station:
		if _time - _asked_at > 1.0:
			_asked_at = _time
			game.ask_for_seat.rpc_id(1, station)
		return
	var seat: Dictionary = mine.hull.stations[station]
	var target := _pick_target(mine) if seat.has("turrets") else null
	if Args.has("face"):
		# Keeps looking one way, in degrees from the middle of the seat's view.
		var look := Args.text("face").split_floats(",")
		mine.look_yaw = seat.get("face", 0.0) + deg_to_rad(look[0])
		mine.look_pitch = deg_to_rad(look[1])
		mine.firing = Args.has("fire")
	elif target == null:
		mine.firing = false
		mine.look_yaw = seat.get("face", 0.0) + sin(_time * 0.5) * 0.9
		mine.look_pitch = sin(_time * 0.8) * 0.4
	else:
		# Swings after the fighter no faster than a person would, a bit unsteadily.
		var goal: Vector3 = target.shown_at
		if mine.hull.by_eye(station):       # has to aim ahead by itself
			goal += target.shown_speed * goal.length() / Combat.GUN_SPEED
		var way: Vector3 = game.flight.shown.basis().inverse() * goal - mine.eye_transform().origin
		var yaw := atan2(-way.x, -way.z) + sin(_time * 2.3) * 0.006
		var pitch := atan2(way.y, Vector2(way.x, way.z).length()) + sin(_time * 3.1) * 0.005
		mine.look_yaw = rotate_toward(mine.look_yaw, yaw, 1.4 * delta)
		mine.look_pitch = move_toward(mine.look_pitch, pitch, 1.4 * delta)
		mine.firing = way.length() < 620.0 and absf(angle_difference(mine.look_yaw, yaw)) + absf(mine.look_pitch - pitch) < 0.02
	mine.limit_look()


## The closest fighter this seat can see.
func _pick_target(mine: CrewMember) -> Fighter:
	var seat: Dictionary = mine.hull.stations[mine.station]
	var best: Fighter
	var least := 1000.0
	# Only bother with what the guns can reach.
	var up := false
	var down := false
	var aims := mine.hull.who_aims(game.seats.keys())
	for turret: String in aims:
		if aims[turret] == mine.station:
			var both: bool = mine.hull.turrets[turret].has("turns")
			up = up or both or mine.hull.turrets[turret].up
			down = down or both or not mine.hull.turrets[turret].up
	for f: Fighter in game.combat.fighters.values():
		var way: Vector3 = game.flight.shown.basis().inverse() * f.shown_at
		var turn := absf(angle_difference(seat.get("face", 0.0), atan2(-way.x, -way.z)))
		var tilt := atan2(way.y, Vector2(way.x, way.z).length())
		var high: float = seat.get("up", 1.45) if up else -0.02
		var low: float = seat.get("down", -1.45) if down else 0.02
		var turns: float = seat.get("turns", 2.3)
		if seat.get("round", false) and Vector2(turn / turns, tilt / (high if tilt > 0.0 else low)).length() > 0.93:
			continue
		if f.phase != Fighter.DOWN and way.length() < least and turn < turns - 0.05 and tilt < high and tilt > low:
			least = way.length()
			best = f
	return best


func _walk(mine: CrewMember) -> void:
	var path: Array[Dictionary] = mine.hull.path
	var at := mine.shown_position()
	var goal: Dictionary = path[_goal]
	var way: Vector3 = goal.at - at
	# In the tunnel, just keep going until it ends. In the tail, turn back.
	if Vector2(way.x, way.z).length() < 0.25 and (not mine.crawling or goal.get("turn", false)):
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


# --- the mission -------------------------------------------------------------

func _take_seat(mine: CrewMember, station: String) -> bool:
	if mine.station == station:
		return true
	if _time - _asked_at > 0.6:
		_asked_at = _time
		game.ask_for_seat.rpc_id(1, "" if mine.seated else station)
	return false


## Presses the same controls a person would.
func _fly_mission(mine: CrewMember) -> void:
	var m: Mission = game.mission
	var s: FlightState = game.flight.shown
	var taken: int = game.seats.get("bombardier", 0)
	# Alone, it lines the plane up and then changes seats.
	if (game.crew.size() == 1 or Args.has("crew")) and m.step == Mission.BOMB_RUN and Land.target_distance(s) < (3500.0 if Args.has("weave") else 7500.0):
		_bomb(mine, 0.0)
		return
	if not _take_seat(mine, "pilot"):
		return
	var f: Flight = game.flight
	f.brake = 0.0
	match m.step:
		Mission.TAKE_OFF:
			_steer(s, 0.0, 6.0 if s.speed > 48.0 else 0.0, 1.0)
		Mission.OUTBOUND, Mission.BOMB_RUN:
			if s.lever > 0.5 and s.altitude > 60.0:
				f.move_lever()
			var weave := 0.45 * sin(_time * 0.30) if Args.has("weave") and game.flak.in_reach(s) and Land.target_distance(s) > 3500.0 else 0.0
			_steer(s, Land.heading_to(s, Land.TARGET) + weave, clampf((Mission.BRIEFED - s.altitude) * 0.03, -4.0, 6.0), 0.95 if s.altitude < 1100.0 else 0.75)
			if m.step == Mission.BOMB_RUN and taken != 0:
				f.stick.x = 0.0       # the bombardier has it
		Mission.HOMEWARD, Mission.LANDING:
			_come_home(s, f)
		Mission.OVER:
			f.stick = Vector2.ZERO
			f.throttle_change = -1.0


## Holds a heading (radians), a nose angle (degrees) and a throttle.
func _steer(s: FlightState, heading: float, nose: float, throttle: float) -> void:
	var f: Flight = game.flight
	var off := angle_difference(s.heading, heading)
	if s.ground == FlightState.FLYING:
		var bank := clampf(off * 1.4, -0.42, 0.42)
		f.stick.x = clampf((bank - s.bank) * 4.0 - s.bank_rate * 3.0, -1.0, 1.0)
	else:
		f.stick.x = clampf(off * 14.0, -1.0, 1.0)
	f.stick.y = clampf((deg_to_rad(nose) - s.pitch) * 14.0 - s.pitch_rate * 6.0, -1.0, 1.0)
	if s.ground != FlightState.FLYING:
		f.stick.y = 1.0 if nose > 0.0 else 0.0
	f.throttle_change = signf(throttle - s.throttle) if absf(throttle - s.throttle) > 0.02 else 0.0


## Flies to a point north of the field, turns south and lands.
func _come_home(s: FlightState, f: Flight) -> void:
	if s.ground != FlightState.FLYING:
		_steer(s, PI, 0.0, 0.0)
		f.brake = 1.0
		return
	var ahead := -s.z - Land.RUNWAY_LONG * 0.5        # to the near end of the runway
	if ahead > 5500.0:
		_steer(s, Land.heading_to(s, Vector2(0.0, -6500.0)), clampf((500.0 - s.altitude) * 0.03, -4.0, 4.0), 0.5)
		return
	if s.lever < 0.5:
		f.move_lever()
	var track := clampf(s.x * 0.004, -0.5, 0.5)       # east of the line means steer west
	var height := maxf(ahead + 250.0, 0.0) * tan(deg_to_rad(3.2)) + FlightModel.wheels
	var nose := clampf(-3.2 + (height - s.altitude) * 0.12, -7.0, 3.0)
	if s.altitude < 14.0:
		nose = 2.0                                    # ease back
	_steer(s, PI + track, nose, clampf(0.32 + (53.0 - s.speed) * 0.08 + (height - s.altitude) * 0.01, 0.0, 1.0) if s.altitude > 14.0 else 0.0)


func _bomb(mine: CrewMember, _delta: float) -> void:
	if not _take_seat(mine, "bombardier"):
		return
	var m: Mission = game.mission
	var s: FlightState = game.flight.shown
	if m.step != Mission.BOMB_RUN:
		game.sight.set_open(false)
		if m.doors_open and _time - _asked_at > 1.0:
			_asked_at = _time
			m.ask_doors.rpc_id(1, false)
		return
	game.sight.set_open(DisplayServer.get_name() != "headless")
	if not m.doors_open and _time - _asked_at > 1.0:
		_asked_at = _time
		m.ask_doors.rpc_id(1, true)
	var hit := Mission.impact(s)
	var ahead := Vector2(sin(s.heading), -cos(s.heading))
	var to := Vector2(Land.TARGET.x + 60.0 - hit[0], Land.TARGET.y - 60.0 - hit[1])
	var off := Vector2(ahead.x, ahead.y).angle_to(to)
	var way := clampf(off * 6.0, -1.0, 1.0) if to.length() > 500.0 else 0.0
	game.sight.steer = way
	m.nudge.rpc_id(game.flying_id(), way)
	var gap := to.dot(ahead)
	# One stick on each half of the works.
	var aim := 90.0 if m.bombs > Mission.stick else -60.0
	if gap < aim and m.doors > 0.95 and _time - _dropped_at > 0.5:
		_dropped_at = _time
		m.ask_release.rpc_id(1, s.pack())
