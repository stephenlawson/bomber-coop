extends "res://tests/keys.gd"
## The radio operator's work, with a real mouse and real keys, in either plane:
##   godot --headless --fixed-fps 60 --path . -- --solo --mission --start=0,-12000,1219,0 --keys=radio --fighters=5


func _drag(by: float) -> void:
	var event := InputEventMouseMotion.new()
	event.screen_relative = Vector2(by, 0)
	event.relative = event.screen_relative
	Input.parse_input_event(event)
	await get_tree().process_frame


## Turns the dial with the mouse until it stands at a place.
func _tune(to: float) -> void:
	for i in 200:
		var gap: float = to - game.radio.dials[game.radio.which]
		if absf(gap) < 0.002:
			return
		await _drag(clampf(gap * RadioSet.SPREAD, -40.0, 40.0))


func _key(one: String) -> void:
	_trigger(true)
	await _wait(0.08 if one == "." else 0.36)
	_trigger(false)
	await _wait(0.10)


func _run() -> void:
	await _wait(0.6)
	var me: CrewMember = game.me()
	var r: Radio = game.radio
	var c: Combat = game.combat
	c.coming = false
	c.reset()
	r.clear()
	# Nobody flies or mends the plane in this test, so it must not be shot down.
	var mender := Timer.new()
	add_child(mender)
	mender.timeout.connect(func() -> void:
		c.engines.fill(1.0)
		c.damage.reset()
		game.fires.clear())
	mender.start(0.5)
	_check(game.mission.on and game.mission.fighters_may_come(), "in the air on a mission, where fighters come")
	_check(game.hull.stations.has("radio") and game.hull.crew_seats.has("radio"), "there is a seat for a radio operator")
	me.climb_to(game.hull.stations.radio.exit)
	await _wait(0.4)
	var way: Vector3 = game.hull.stations.radio.seat + Vector3(0, 0.8, 0) - me.eye_transform().origin
	me.look_yaw = atan2(-way.x, -way.z)
	me.look_pitch = atan2(way.y, Vector2(way.x, way.z).length())
	await _tap(KEY_E)
	_check(me.station == "radio" and r.open(), "E sits down at the radio, with the headset on")
	_check(r.strength() == 0.0 and r.wave.is_empty(), "nothing is on the air yet")

	# A warning.
	c.coming = true
	c._wait = 14.0
	await _wait(0.3)
	_check(not r.wave.is_empty() and r.due > 12.0 and c.fighters.is_empty(), "a wave gets its orders %.0f s before it comes: %s" % [r.due, r.message()])
	await _tap(KEY_T)
	_check(not r.told, "T does nothing before the message is copied")
	var off: float = 0.09 if r.wave.at < 0.5 else -0.09
	await _tune(r.wave.at + off)
	var faint := r.strength()
	r.copied = 0.0
	await _wait(0.5)
	_check(r.copied == 0.0 and faint > 0.02 and faint < 0.5, "beside the station it comes in at %.2f, too weak to copy" % faint)
	await _tune(r.wave.at)
	_check(r.strength() > 0.95, "on it at %.2f" % r.strength())
	await _wait(1.0)
	_check(r.copied > 0.1 and r.copied < 0.7, "copying takes a while: %.0f%% after a second" % (r.copied * 100.0))
	await _wait(2.4)
	_check(r.copied >= 1.0 and not r.told and game.radio.expected() == Vector3.ZERO, "then I have it, and only I")
	var many: int = r.wave.many
	var from: Vector3 = r.wave.from
	await _tap(KEY_T)
	_check(r.told and r.expected() == from and r.warnings == 1, "T tells the crew")
	await _wait(maxf(r.due, 0.0) + 0.5)
	var nose := Basis(Vector3.UP, game.flight.shown.heading)
	var middle := Vector3.ZERO
	for f: Fighter in c.fighters.values():
		middle += nose * f.at / c.fighters.size()
	_check(c.fighters.size() == many and middle.angle_to(from) < 0.35, "and %d come, from %s, as I said (%s)" % [c.fighters.size(), Combat.bearing(middle), Combat.bearing(from)])
	_check(r.alert > 0.0 and r.wave.is_empty() and r.expected() == Vector3.ZERO, "the crew is on its toes, and the air is quiet again")
	await _wait(8.0)
	_check(not r.wave.is_empty() and r.due < 0.0 and r.message().contains("forming up"), "the next one forms up while they attack: %s" % r.message())

	# The headset off.
	await _tap(KEY_F)
	_check(not r.open(), "F takes the headset off")
	var before: float = r.dials[0]
	await _drag(60.0)
	_check(r.dials[0] == before, "and the mouse looks about again")
	await _tap(KEY_F)

	# A call for our own fighters.
	await _tune(0.40)
	await _key(".")
	_check(r.keyed == "" and r.note != "", "away from the mark the key does nothing: %s" % r.note)
	await _tune(Radio.ESCORT_AT)
	var call_ := r.to_key()
	for i in 4:
		await _key(call_[i])
	_check(r.keyed == call_.left(4), "%s in Morse is %s, and so far I keyed %s" % [r.code, call_, r.keyed])
	await _key("-" if call_[4] == "." else ".")
	var letters := [Radio.MORSE[r.code[0]].length(), Radio.MORSE[r.code[0]].length() + Radio.MORSE[r.code[1]].length()]
	_check(r.keyed.length() <= 4 and r.keyed.length() in [0] + letters and call_.begins_with(r.keyed), "a slip goes back to the start of the letter: %s, %s" % [r.keyed, r.note])
	for i in range(r.keyed.length(), call_.length()):
		await _key(call_[i])
	await _wait(0.2)
	_check(r.escort == Radio.COMING and r.calls == Radio.CALLS - 1 and r.code.length() == 3, "the whole call brings our fighters, and leaves %d" % r.calls)
	await _wait(Radio.COMES + 0.5)
	_check(r.escort == Radio.HERE and c.escorts.size() == Combat.ESCORT, "%d of them arrive" % c.escorts.size())
	var healthy := 0.0
	for f: Fighter in c.fighters.values():
		healthy += f.health
	# The crew does not shoot here, so whatever happens to the enemy is their work.
	var least := INF
	var turned := 0
	for i in 250:
		await _wait(0.2)
		for f: Fighter in c.escorts.values():
			least = minf(least, f.at.length())
		if Args.has("trace") and i % 10 == 0:
			for f: Escort in c.escorts.values():
				var gap := (f.prey.at - f.at) if f.prey else Vector3.ZERO
				print("      %d phase %d at %s prey %s gap %.0f off %.0f deg speed %.0f prey %.0f phase %d" % [f.number, f.phase, f.at.round(), f.prey.number if f.prey else 0, gap.length(), rad_to_deg(f.travel.angle_to(gap)), f.travel.length(), f.prey.travel.length() if f.prey else 0.0, f.prey.phase if f.prey else -1])
	turned = c.fighters.values().filter(func(f: Fighter) -> bool: return f.phase in [Fighter.LEAVE, Fighter.DOWN]).size()
	print("      after 50 s: %d shot down by them, %d more turning away, hits on us %d, closest to us %.0f m, %d calls of the escort left" % [r.escort_kills, turned, c.hits_taken, least, r.calls])
	_check(r.escort_kills + turned >= 1, "they shoot some down or drive them off: %d and %d" % [r.escort_kills, turned])
	_check(c.kills.is_empty(), "which is not counted as ours")
	_check(least > 25.0, "and keep out of our way, never closer than %.0f m" % least)
	await _wait(12.0)
	_check(r.escort == Radio.NONE, "after a minute they turn for home")
	await _wait(20.0)
	_check(c.escorts.is_empty(), "and are gone")

	# The radar over the target.
	c.coming = false
	c.reset()
	if game.mission.step == Mission.OVER:      # nobody flew the plane all this time, and it can come down
		game.mission.result = {}
		game.mission.step = Mission.OUTBOUND
	var aims: Array[float] = []
	for jam: bool in [false, true]:
		var s: FlightState = game.flight.shown.copy() if game.flight.shown.has_method("copy") else FlightState.unpack(game.flight.shown.pack())
		s.x = Land.TARGET.x - 3000.0
		s.z = Land.TARGET.y + 5200.0
		s.altitude = 1219.0
		s.ground = FlightState.FLYING
		s.pitch = 0.0                         # and mended, whatever the fighters did before
		s.bank = 0.0
		s.speed = 82.0
		c.engines.fill(1.0)
		c.damage.reset()
		game.flight.begin(s)
		game.flak.clear()
		await _wait(0.4)
		_check(r.radar_on() and game.flak.in_reach(game.flight.shown), "over the target their radar is on the air, step %d, crew alive %s, %s" % [game.mission.step, game.wounds.living(), game.mission.result.get("verdict", "")])
		if jam:
			await _tap(KEY_Q)
			_check(r.which == Radio.JAMMER, "Q goes over to the jammer")
		var good := 0.0
		var on := 0.0
		for i in 22 * 60:
			if jam:
				await _drag(clampf((r.radar_at() - r.dials[Radio.JAMMER]) * RadioSet.SPREAD, -25.0, 25.0))
				good += float(r.jammed) / (22.0 * 60.0)
				on += float(r.radar_on()) / (22.0 * 60.0)
			else:
				await get_tree().process_frame
		aims.append(game.flak.aim)
		if jam:
			_check(good > 0.8, "following the needle keeps it jammed, %.0f%% of the time, on the air %.0f%%, step %d, %.0f m high" % [good * 100.0, on * 100.0, game.mission.step, game.flight.shown.altitude])
	_check(aims[0] > 0.25 and aims[1] < 0.1, "their aim after 22 s: %.2f, and %.2f with the jammer" % aims)
	await _tap(KEY_Q)
	await _wait(1.5)
	_check(not r.jammed, "off the jammer, their radar is back")
	_check(not r.may_call(), "and our own fighters stay out of the flak")

	# What is left of it.
	_check(game.radio.report().contains("1 warning,") and game.radio.report().contains("escort called once"), "the report: %s" % r.report())
	var state := r.pack()
	game.mission.again(game.flight.epoch + 1)
	_check(r.calls == Radio.CALLS and r.report() == "silent" and c.escorts.is_empty(), "the next flight starts afresh")
	r.apply(state)
	_check(r.calls == Radio.CALLS - 1, "somebody who joins late learns where things stand")
	print("KEYS OK" if _bad == 0 else "KEYS BAD: %d" % _bad)
	get_tree().quit(1 if _bad else 0)
