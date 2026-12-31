class_name Bot
extends Node
## Plays the game by itself for tests. The crew that players fly with is in crew_ai.gd.
##
## --bot=pilot    takes the controls and weaves about
## --bot=walker   paces up and down the plane
## --bot=top      sits in that seat (any station), and shoots if it has guns
## --bot=mission  flies the whole mission, and drops the bombs too if nobody else can
## --bot=bomber   the bombardier for a mission
## --bot=medic    goes to whoever is hurt and helps them
## --bot=fireman  fetches an extinguisher and puts out whatever burns, or the first --puts-out=1
## --bot=engineer  sits where the engines are looked after and puts out the first --engines-out=1 that burn
## --bot=radio  works the radio set: copies messages, calls our fighters, jams the radar
## --bot=runner  loads the ball turret with a box of ammunition, and keeps the next one in hand
## --bot=gunman  fires a pistol through the wall, and then at whoever flies until they are dead
## --bot=jumper  opens the round doors to the bomb bays, climbs in and steps off the catwalk once the belly is open
## --opens-belly=9   the host opens the bomb bay doors after that many seconds
## --face=turn,tilt  that seat looks one way instead, and shoots with --trigger
## --pick=2       chooses that one of the seat's turrets, counting from 1
## --bot=stand --stand=x,y,z,turn,tilt  stands somewhere in the plane and looks one way
## --from / --until / --again   when a pilot bot sits, leaves and sits again

var game: Node
var _time := 0.0
var _goal := 0
var _asked_at := -9.0
var _dropped_at := -9.0
var _left_tunnel := true
var _hurt_for := 0.0
var _victim := 0
var _pilot: AutoPilot


func drive(mine: CrewMember, delta: float) -> void:
	_time += delta
	if Net.is_host() and Args.has("opens-belly") and _time > Args.number("opens-belly"):
		game.mission.set_doors(true)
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
		"fireman":
			_fight_fire(mine)
		"runner":
			_run_ammo(mine)
		"gunman":
			_shoot(mine)
		"jumper":
			_jump(mine)
		"radio":
			_work_radio(mine, delta)
		"engineer":
			_tend(mine, delta)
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
	var aiming: bool = mine.station == "bombardier" and game.mission.step == Mission.BOMB_RUN and Land.target_distance(game.flight.shown) < 3500.0 * Mission.wide()
	game.wounds.hold(_hurt_for > 4.0 and not low and not aiming)
	return game.wounds.busy()


## For tests, so it does not walk but appears next to the patient.
func _help(mine: CrewMember, delta: float) -> void:
	var w: Wounds = game.wounds
	var best := 0
	for id: int in w.people:
		if id != mine.id and game.crew.has(id) and not w.dead(id) and (w.down(id) or w.of(id).bleed > 0.0) and (best == 0 or w.down(id) and not w.down(best)):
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


func _tend(mine: CrewMember, delta: float) -> void:
	for station: String in game.hull.stations:
		if game.hull.stations[station].get("mends", false):
			_sit(mine, station, delta)
	mine.firing = false
	if mine.seated and game.engine_fires.put_out < Args.number("engines-out", 0) and _time - _asked_at > 2.0:
		_asked_at = _time
		game.engine_fires.use(mine)


## Turns the dials and taps the key like a person, only without mistakes.
func _work_radio(mine: CrewMember, delta: float) -> void:
	var r: Radio = game.radio
	if mine.station != Radio.SEAT:
		if _time - _asked_at > 1.0:
			_asked_at = _time
			game.ask_for_seat.rpc_id(1, Radio.SEAT)
		return
	if not r.listening:
		r.set_listening(true)
	var goal := Radio.ESCORT_AT
	var set_ := Radio.RECEIVER
	if not r.wave.is_empty() and not r.told:
		goal = r.wave.at
	elif not r.may_call() and r.radar_on():
		set_ = Radio.JAMMER
		goal = r.radar_at()
	if r.which != set_:
		r.switch_set()
	r.turn(clampf(goal - r.dials[set_], -0.25 * delta, 0.25 * delta))
	if r.copied >= 1.0 and not r.told and _time - _asked_at > 1.0:
		_asked_at = _time
		r.pass_on()
	_dropped_at -= delta
	if goal != Radio.ESCORT_AT or not r.on_escort_mark() or not r.may_call() or r.keyed == r.to_key():
		r.press(false)
	elif _dropped_at <= 0.0:
		var next := r.to_key()[r.keyed.length()]
		r.press(not r.key_down)
		_dropped_at = 0.10 if not r.key_down else (0.08 if next == "." else 0.36)


func _jump(mine: CrewMember) -> void:
	var doors: BayDoors = game.bay_doors
	mine.wish = Vector2.ZERO
	if _goal < 2 and _time > 3.0 + _goal:
		mine.climb_to(game.hull.doorways[_goal].near)
		doors.ask_door.rpc_id(1, _goal, true)
		game.switches.throw("tail" if _goal == 0 else "lower_back")
		_goal += 1
	elif _goal == 2 and _time > 6.0 and doors.open[1]:
		doors.use(mine, {"way": 1, "do": "go"})
		_goal = 3
	elif _goal == 3 and _time > 7.0:
		mine.look_yaw = 0.0
		mine.wish = Vector2(0, 1) if mine.position.z > -1.4 else (Vector2(1, 0) if game.mission.doors > 0.9 else Vector2.ZERO)


func _shoot(mine: CrewMember) -> void:
	var gun: Sidearm = game.sidearm
	var victim: CrewMember = game.crew.get(_victim) if _victim != 0 else null
	if victim == null:
		_victim = game.pilot_id if game.pilot_id > 0 and game.pilot_id != mine.id else 0
		_asked_at = _time
		return
	if _time < _asked_at + 3.0 or mine.down:
		return
	if mine.shown_position().distance_to(victim.shown_position()) > 1.6:
		mine.climb_to(victim.shown_position() + Vector3(0.0, 0.0, 1.3))
	if not gun.drawn:
		gun.toggle(mine)
		_dropped_at = _time + 0.7      # until everyone sees it here
	if _time < _dropped_at + 0.8 or game.wounds.dead(_victim):
		return
	_dropped_at = _time
	var at := mine.eye_transform().origin + Vector3(1.0 if gun.fired % 2 == 0 else -1.0, 0.1, 0.0)
	if gun.fired >= 4:
		at = game.wounds._spine(victim)[1] - Vector3(0, 0.45 if gun.fired < 6 else 0.0, 0)
	var way := (at - mine.eye_transform().origin).normalized()
	mine.look_yaw = atan2(-way.x, -way.z)
	mine.look_pitch = asin(way.y)
	gun.pull(mine)


## Like the medic it does not walk, but appears where it is needed.
func _fight_fire(mine: CrewMember) -> void:
	var fires: Fires = game.fires
	mine.firing = false
	if fires.burning.is_empty():
		if fires.held.has(mine.id) and _time - _asked_at > 2.5:
			_asked_at = _time
			mine.climb_to(game.ai._firemen.stand_by(fires.held[mine.id]))
			fires.ask_for_tool.rpc_id(1, -1)
		return
	var spot: int = fires.burning.keys()[0]
	if not fires.held.has(mine.id):
		var tool := fires.nearest_tool(fires.plan.spots[spot].at)
		if tool >= 0 and _time - _asked_at > 1.5:
			_asked_at = _time
			mine.climb_to(game.ai._firemen.stand_by(tool))
			fires.ask_for_tool.rpc_id(1, tool)
		return
	if _time - _asked_at < 0.8 or fires.put_out >= Args.number("puts-out", 99):
		return
	var goal: Vector3 = fires.plan.spots[spot].at + Vector3(0, 0.1, 0)
	if fires.eyes(mine.id).distance_to(goal) > 2.4:
		mine.climb_to(game.ai._firemen._on_aisle(goal + Vector3(0, 0, 1.2 if goal.z < 3.0 else -1.2)))
	var way := goal - fires.eyes(mine.id)
	mine.look_yaw = atan2(-way.x, -way.z)
	mine.look_pitch = atan2(way.y, Vector2(way.x, way.z).length())
	mine.firing = fires.reaches(mine.id, spot)


func _run_ammo(mine: CrewMember) -> void:
	var a: Ammo = game.ammo
	if a.plan == null or a.loading.has(mine.id) or _time - _asked_at < 1.5 or a.holds(mine.id) and a.carried > 0:
		return
	_asked_at = _time
	if a.holds(mine.id):
		mine.climb_to(a.plan.feeds.ball.stand)
		await get_tree().create_timer(0.6).timeout
		a.use({"feed": "ball"})
		return
	var box := a.nearest_box(a.plan.feeds.ball.stand)
	if box >= 0:
		mine.climb_to(game.ai._runners.beside(box))
		await get_tree().create_timer(0.6).timeout
		a.use({"box": box})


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
		mine.firing = Args.has("trigger")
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
	mine.pick = int(Args.number("pick"))
	mine.limit_look()


## The closest fighter this seat can see.
func _pick_target(mine: CrewMember) -> Fighter:
	var best: Fighter
	var least := 1000.0
	for one in Gunner.in_reach(game, mine):
		if one[1] < least:
			least = one[1]
			best = one[0]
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
	if (game.crew.size() == 1 or Args.has("crew")) and m.step == Mission.BOMB_RUN and Land.target_distance(s) < (3500.0 if Args.has("weave") else 7500.0) * Mission.wide():
		_bomb(mine, 0.0)
		return
	if not _take_seat(mine, "pilot"):
		return
	if _pilot == null:
		_pilot = AutoPilot.new(game)
	_pilot.fly(get_physics_process_delta_time(), Args.has("weave"), taken != 0)


func _bomb(mine: CrewMember, _delta: float) -> void:
	if not _take_seat(mine, "bombardier"):
		return
	var m: Mission = game.mission
	var s: FlightState = game.flight.shown
	if Args.has("let-go"):
		m.hold_drop(_time > Args.number("let-go", 0.0), get_physics_process_delta_time())
		return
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
	var to := Mission.aim() - Vector2(hit[0], hit[1])
	var off := Vector2(ahead.x, ahead.y).angle_to(to)
	var way := clampf(off * 6.0, -1.0, 1.0) if to.length() > 500.0 else 0.0
	game.sight.steer = way
	m.nudge.rpc_id(game.flying_id(), way)
	var gap := to.dot(ahead)
	var aim := m.along()
	if gap < aim and m.doors > 0.95 and _time - _dropped_at > 0.5:
		_dropped_at = _time
		m.ask_release.rpc_id(1, s.pack())
