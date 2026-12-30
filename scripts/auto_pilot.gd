class_name AutoPilot
extends RefCounted
## Flies the mission with the same controls a person has. Used by the AI crew's
## pilot and by the test bot.

const CRUISE := 81.0             # about 180 mph

var game: Node
var clock := 0.0
var _lined_up := false    # north of the field, on the way in
var _round := false        # flew past the target, so going out for another run


func _init(which: Node) -> void:
	game = which


## weave: spoil the gunners' aim on the way in. hands_off: the bombardier steers.
func fly(delta: float, weave: bool, hands_off: bool) -> void:
	clock += delta
	var m: Mission = game.mission
	var s: FlightState = game.flight.shown
	var f: Flight = game.flight
	f.brake = 0.0
	if m.too_heavy():
		m.ask_let_go.rpc_id(1)
	if m.waiting() or m.high and m.step in [Mission.HOMEWARD, Mission.OVER]:
		_escape(m, s, f)
		return
	match m.step:
		Mission.TAKE_OFF:
			_round = false
			_lined_up = false
			steer(0.0, 6.0 if s.speed > FlightModel.lift_off(f.mass) else 0.0, 140.0)
		Mission.OUTBOUND, Mission.BOMB_RUN:
			if s.lever > 0.5 and s.altitude > 60.0:
				f.move_lever()
			var off := 0.45 * sin(clock * 0.30) if weave and not _round and game.flak.in_reach(s) and Land.target_distance(s) > 3500.0 else 0.0
			steer(to_target(s) + off, clampf((_over_hills(s, Mission.height()) - s.altitude) * 0.03, -4.0, 6.0), _fast())
			if m.step == Mission.BOMB_RUN and hands_off and not _round:
				f.stick.x = 0.0
		Mission.HOMEWARD, Mission.LANDING:
			_come_home(s, f)
		Mission.OVER, Mission.RESTOCK:
			f.stick = Vector2.ZERO
			f.throttle_change = -1.0


## The heading for the target. With bombs left after passing it, the plane first
## flies far enough out for a straight run in.
func to_target(s: FlightState) -> float:
	var way := Land.heading_to(s, Land.target)
	var far := Land.target_distance(s)
	if _round:
		_round = far < 6500.0 * Mission.wide()
	elif far < 4500.0 * Mission.wide() and absf(angle_difference(s.heading, way)) > deg_to_rad(110.0):
		_round = true
	return way + PI if _round else way


## Fast enough in the thin air high up as well.
func _fast() -> float:
	return Mission.HIGH_SPEED if Mission.high else maxf(CRUISE, game.flight.stall() * 1.28)


## Away from an atomic bomb: a hard turn to the right with the nose down and full power,
## then straight on until the shock has passed. Then home, with the cloud on the right.
func _escape(m: Mission, s: FlightState, f: Flight) -> void:
	if m.waiting():
		var off := absf(angle_difference(s.heading, m.escape_heading()))
		steer(m.escape_heading(), -2.2 if off > 0.3 else 0.0, 175.0, deg_to_rad(41.0))
	elif s.ground == FlightState.FLYING:
		steer(deg_to_rad(Mission.HIGH_RUN + Mission.ESCAPE + 90.0), clampf((8900.0 - s.altitude) * 0.02, -2.0, 2.0), _fast())
	else:
		f.throttle_change = -1.0


## Straight and level, for free flight.
func cruise(delta: float, heading: float, height: float) -> void:
	clock += delta
	steer(heading, clampf((height - game.flight.shown.altitude) * 0.03, -4.0, 4.0), _fast())


## Holds a heading (radians), a nose angle (degrees) and a speed. When the engines
## cannot give both, speed comes before height.
## steepest: how far it may lean in a turn, radians.
func steer(heading: float, nose: float, speed: float, steepest := 0.42) -> void:
	var f: Flight = game.flight
	var s: FlightState = f.shown
	var off := angle_difference(s.heading, heading)
	var slow := f.stall()
	var full := FlightModel.thrust(s.speed, FlightModel.power(f.engines))
	var held := FlightModel.drag(s, s.speed, f.mass, f.engines, FlightModel.uneven(f.engines, f.engine_places), game.mission.doors, f.torn)
	var weight := f.mass * FlightModel.GRAVITY
	if s.ground == FlightState.FLYING and s.altitude > 20.0:
		nose = minf(nose, rad_to_deg((full - held) / weight) + (s.speed - slow * (1.14 if s.gear > 0.5 else 1.22)) * 0.8)
	if s.ground == FlightState.FLYING:
		var most := clampf((s.speed / slow - 1.05) * 2.0, 0.12, steepest)      # turning costs speed
		var bank := clampf(off * 1.4 if steepest < 0.5 else off * 3.0, -most, most)
		f.stick.x = clampf((bank - s.bank) * 4.0 - s.bank_rate * 3.0, -1.0, 1.0)
	else:
		f.stick.x = clampf(off * 14.0, -1.0, 1.0)
	f.stick.y = clampf((deg_to_rad(nose) - s.pitch) * 14.0 - s.pitch_rate * 6.0, -1.0, 1.0)
	if s.ground != FlightState.FLYING:
		f.stick.y = 1.0 if nose > 0.0 else 0.0
	var throttle := clampf((held + weight * sin(deg_to_rad(nose)) + f.mass * clampf((speed - s.speed) * 0.12, -1.0, 1.0)) / maxf(full, 1.0), 0.0, 1.0)
	if s.ground != FlightState.FLYING:
		throttle = 1.0 if speed > s.speed else 0.0
	f.throttle_change = signf(throttle - s.throttle) if absf(throttle - s.throttle) > 0.02 else 0.0


## This height, or more when there are mountains on the way.
func _over_hills(s: FlightState, height: float) -> float:
	var ahead := Vector2(sin(s.heading), -cos(s.heading))
	for far: float in [0.0, 1200.0, 2400.0, 3600.0, 4800.0]:
		var p := Vector2(s.x, s.z) + ahead * far
		if Relief.at(p.x, p.y) != "":
			height = maxf(height, Relief.highest(p.x, p.y, 700.0) + 230.0)
	return height


## Flies to a point north of the field, turns south and lands.
func _come_home(s: FlightState, f: Flight) -> void:
	if s.ground == FlightState.FLYING and not _lined_up:
		# From the side it first flies out to the north of the field, for a straight way in.
		var gate := Vector2(0.0, -9000.0)
		var to := gate - Vector2(s.x, s.z)
		if -s.z > 6500.0 and absf(s.x) < maxf(-s.z - 6500.0, 0.0) * 0.6 + 500.0:
			_lined_up = true
		else:
			var way := Land.heading_to(s, gate)
			if -s.z < 6500.0 and absf(s.x) < 6000.0:       # too close: go round to the east or the west of it
				way = Land.heading_to(s, Vector2(6500.0 * (1.0 if s.x >= 0.0 else -1.0), -9000.0))
			var low := 500.0 if f.margin > 1.5 else 1000.0
			steer(way, clampf((_over_hills(s, clampf(450.0 + to.length() * 0.045, low, 1300.0)) - s.altitude) * 0.03, -4.0, 4.0), _fast() - 6.0)
			return
	if s.ground != FlightState.FLYING:
		steer(PI, 0.0, 0.0)
		f.brake = 1.0
		return
	var ahead := -s.z - Land.RUNWAY_LONG * 0.5        # to the near end of the runway
	if ahead > 5500.0:
		steer(Land.heading_to(s, Vector2(0.0, -6500.0)), clampf((_over_hills(s, clampf(450.0 + (ahead - 5500.0) * 0.045, 500.0, 500.0 if f.margin > 1.5 else 1000.0)) - s.altitude) * 0.03, -4.0, 4.0), _fast() - 6.0)
		return
	if s.lever < 0.5:
		f.move_lever()
	var track := clampf(s.x * 0.004, -0.5, 0.5)       # east of the line means steer west
	var height := maxf(ahead + 250.0, 0.0) * tan(deg_to_rad(3.2)) + FlightModel.wheels
	var nose := clampf(-3.2 + (height - s.altitude) * 0.12, -7.0, 3.0)
	if s.altitude < 14.0:
		# Ease back bit by bit. Pulled up at once it would only float along the runway.
		nose = lerpf(-0.8, -3.2, clampf((s.altitude - FlightModel.wheels) / 11.0, 0.0, 1.0))
	steer(PI + track, nose, f.stall() * 1.28 + clampf((height - s.altitude) * 0.1, -2.0, 4.0) if s.altitude > 14.0 else 0.0)
