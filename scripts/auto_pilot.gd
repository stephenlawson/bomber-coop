class_name AutoPilot
extends RefCounted
## Flies the mission with the same controls a person has. Used by the AI crew's
## pilot and by the test bot.

var game: Node
var clock := 0.0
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
	match m.step:
		Mission.TAKE_OFF:
			_round = false
			steer(0.0, 6.0 if s.speed > 48.0 else 0.0, 1.0)
		Mission.OUTBOUND, Mission.BOMB_RUN:
			if s.lever > 0.5 and s.altitude > 60.0:
				f.move_lever()
			var off := 0.45 * sin(clock * 0.30) if weave and not _round and game.flak.in_reach(s) and Land.target_distance(s) > 3500.0 else 0.0
			steer(to_target(s) + off, clampf((Mission.BRIEFED - s.altitude) * 0.03, -4.0, 6.0), 0.95 if s.altitude < 1100.0 else 0.75)
			if m.step == Mission.BOMB_RUN and hands_off and not _round:
				f.stick.x = 0.0
		Mission.HOMEWARD, Mission.LANDING:
			_come_home(s, f)
		Mission.OVER:
			f.stick = Vector2.ZERO
			f.throttle_change = -1.0


## The heading for the target. With bombs left after passing it, the plane first
## flies far enough out for a straight run in.
func to_target(s: FlightState) -> float:
	var way := Land.heading_to(s, Land.TARGET)
	var far := Land.target_distance(s)
	if _round:
		_round = far < 6500.0
	elif far < 4500.0 and absf(angle_difference(s.heading, way)) > deg_to_rad(110.0):
		_round = true
	return way + PI if _round else way


## Straight and level, for free flight.
func cruise(delta: float, heading: float, height: float) -> void:
	clock += delta
	steer(heading, clampf((height - game.flight.shown.altitude) * 0.03, -4.0, 4.0), 0.75)


## Holds a heading (radians), a nose angle (degrees) and a throttle.
func steer(heading: float, nose: float, throttle: float) -> void:
	var f: Flight = game.flight
	var s: FlightState = f.shown
	var off := angle_difference(s.heading, heading)
	var weak := f.torn.x + f.torn.y
	if s.ground == FlightState.FLYING and s.altitude > 20.0 and s.speed < FlightModel.STALL + 4.0 * weak + 3.0:
		nose = minf(nose, -2.0)      # speed before height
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
		steer(PI, 0.0, 0.0)
		f.brake = 1.0
		return
	var ahead := -s.z - Land.RUNWAY_LONG * 0.5        # to the near end of the runway
	if ahead > 5500.0:
		steer(Land.heading_to(s, Vector2(0.0, -6500.0)), clampf((500.0 - s.altitude) * 0.03, -4.0, 4.0), 0.5)
		return
	if s.lever < 0.5:
		f.move_lever()
	var track := clampf(s.x * 0.004, -0.5, 0.5)       # east of the line means steer west
	var height := maxf(ahead + 250.0, 0.0) * tan(deg_to_rad(3.2)) + FlightModel.wheels
	var nose := clampf(-3.2 + (height - s.altitude) * 0.12, -7.0, 3.0)
	if s.altitude < 14.0:
		nose = 2.0                                    # ease back
	steer(PI + track, nose, clampf(0.32 + (53.0 + 4.0 * (f.torn.x + f.torn.y) - s.speed) * 0.08 + (height - s.altitude) * 0.01, 0.0, 1.0) if s.altitude > 14.0 else 0.0)
