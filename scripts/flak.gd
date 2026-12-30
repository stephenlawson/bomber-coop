class_name Flak
extends Node
## Anti-aircraft fire over the target.
##
## The guns aim at where the plane will be when the shell gets there, so
## turning or changing height makes them miss. The longer it flies steady, the
## closer the bursts come. The host fires and decides what is hit. Everyone
## else gets each salvo as it is fired and works out the rest.

const EVERY := 5.5              # seconds between salvos of one battery
const BARRAGE_EVERY := 1.5      # one battery in turn fires into the air ahead
const REACH := 5600.0
const LOWEST := 250.0           # the big guns cannot follow anything lower
const MUZZLE := 720.0           # meters per second
const WILD := 190.0             # how far off the first salvos are, in meters
const SETTLED := 52.0           # and after a long steady run
const JAMMED := 1.6             # with their radar jammed they lose us again
const SPREAD := 24.0            # between the shells of one salvo
const HARMFUL := 65.0           # splinters reach this far
const SPLINTERS := 17.0
const PITS := [Vector2(-15.0, -13.0), Vector2(15.0, -13.0), Vector2(15.0, 13.0), Vector2(-15.0, 13.0)]
const FIELDS := 5

var game: Node
var on := true
var aim := 0.0                  # how well they have the plane, 0 to 1
var fired := 0
var bursts := 0
var closest := INF
var shells: Array[Dictionary] = []

var _steady := Vector3.ZERO     # the plane's motion, a moment behind
var _timers := PackedFloat32Array()
var _said := false
var _barrage := 0.0
var _turn := 0


func _ready() -> void:
	on = Args.number("flak", 1.0) > 0.0
	clear()


func clear() -> void:
	shells.clear()
	aim = 0.0
	fired = 0
	bursts = 0
	closest = INF
	_said = false
	_timers.resize(Land.guns.size())
	for i in _timers.size():
		_timers[i] = i * EVERY / _timers.size()


## A battery is silent once a bomb has landed on it.
func silenced(battery: int) -> bool:
	if game.mission.quiet & 1 << battery:
		return true
	var at := Land.guns[battery]
	for c: Vector3 in game.mission.craters:
		if at.distance_to(Vector2(c.x, c.y)) < 14.0 + 2.0 * c.z:
			return true
	return false


## Whether the guns can reach the plane.
func in_reach(s: FlightState) -> bool:
	return on and game.mission.on and s.ground == FlightState.FLYING and s.altitude > LOWEST and Land.guns_distance(s) < REACH + 700.0


## Seconds for a shell to get that far. It slows down on the way.
static func flight_time(far: float) -> float:
	return far / MUZZLE * (1.0 + far / 9000.0)


static func pit(battery: int, gun: int) -> Vector2:
	return Land.guns[battery] + PITS[gun]


# --- the host's side -------------------------------------------------------

func _physics_process(delta: float) -> void:
	if not game._aboard or not Net.is_host():
		return
	var s: FlightState = game.flight.shown
	var v := FlightModel.velocity(s)
	var swerve := (v - _steady).length()
	_steady = _steady.lerp(v, 1.0 - exp(-delta / 1.5))
	if not in_reach(s) or game.mission.step == Mission.OVER:
		aim = move_toward(aim, 0.0, delta / 15.0)
		return
	aim = clampf(aim + delta * ((1.0 - JAMMED * game.radio.jamming()) / 30.0 - swerve * 0.03), 0.0, 1.0)
	for i in _timers.size():
		_timers[i] -= delta
		if _timers[i] > 0.0:
			continue
		_timers[i] = EVERY * randf_range(0.85, 1.2)
		if not silenced(i):
			_fire(i, s, v)
	_barrage -= delta
	if _barrage <= 0.0:
		_barrage = BARRAGE_EVERY * randf_range(0.7, 1.4)
		for i in _timers.size():        # the next one that is anywhere near
			_turn = (_turn + 1) % _timers.size()
			if Vector2(s.x, s.z).distance_to(Land.guns[_turn]) < REACH + 1500.0:
				break
		if not silenced(_turn):
			_fire(_turn, s, v, randf_range(3.5, 15.0))


## early: seconds by which the shells burst before the plane gets there. That
## does no harm, but it fills the sky the crew has to fly through.
func _fire(battery: int, s: FlightState, v: Vector3, early := 0.0) -> void:
	v.x *= FlightModel.distance_scale
	v.z *= FlightModel.distance_scale
	var from := Land.guns[battery]
	var off := lerpf(WILD, SETTLED, aim) if early == 0.0 else 110.0
	var miss := Vector3(randfn(0.0, off), randfn(0.0, off * 0.6), randfn(0.0, off))
	var t := 5.0
	for i in 4:
		t = flight_time(Vector3(s.x + v.x * (t + early) - from.x, s.altitude + v.y * t, s.z + v.z * (t + early) - from.y).length())
	if t > flight_time(REACH):
		return
	var data := PackedFloat64Array([battery, s.x, s.z])
	for gun in PITS.size():
		data.append_array(PackedFloat64Array([gun * 0.13 + randf() * 0.1, t + randfn(0.0, 0.05),
			s.x + v.x * (t + early) + miss.x + randfn(0.0, SPREAD),
			maxf(s.altitude + v.y * t + miss.y + randfn(0.0, SPREAD * 0.7), 120.0),
			s.z + v.z * (t + early) + miss.z + randfn(0.0, SPREAD)]))
	salvo.rpc(data)


@rpc("authority", "call_local", "reliable")
func salvo(data: PackedFloat64Array) -> void:
	var show := func() -> void:
		if data.size() != 3 + PITS.size() * FIELDS or not game.mission.on:
			return
		# Each PC sees the plane at a slightly different moment. Start as many
		# seconds in as this one is ahead, so the bursts come out in the same place.
		var s: FlightState = game.flight.shown
		var v := FlightModel.velocity(s) * FlightModel.distance_scale
		var ahead := 0.0
		if not Net.is_host():
			ahead = clampf(((s.x - data[1]) * v.x + (s.z - data[2]) * v.z) / maxf(v.x * v.x + v.z * v.z, 1.0), -0.6, 1.0)
		for gun in PITS.size():
			var k := 3 + gun * FIELDS
			shells.append({"battery": int(data[0]), "gun": gun, "wait": data[k] - ahead, "t": data[k + 1], "x": data[k + 2], "up": data[k + 3], "z": data[k + 4], "left": false})
		fired += PITS.size()
	if Net.is_host():
		show.call()
	else:
		Net.receive(true, show)


# --- every frame, on every PC ----------------------------------------------

func update(delta: float) -> void:
	var i := 0
	while i < shells.size():
		var shell := shells[i]
		shell.wait -= delta
		if shell.wait <= 0.0 and not shell.left:
			shell.left = true
			_flash(shell)
		if shell.wait <= -shell.t:
			shells.remove_at(i)
			_burst(shell)
		else:
			i += 1


func _flash(shell: Dictionary) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var at := pit(shell.battery, shell.gun)
	game.outside.pin(FlakPuff.new(true), at.x, at.y, 4.0)


func _burst(shell: Dictionary) -> void:
	bursts += 1
	var s: FlightState = game.flight.shown
	var away := Vector3(shell.x - s.x, shell.up - s.altitude, shell.z - s.z)
	var place := s.basis().inverse() * away
	var far := away.length()
	closest = minf(closest, far)
	if DisplayServer.get_name() != "headless":
		game.outside.pin(FlakPuff.new(false), shell.x, shell.z, shell.up)
	if not _said and game._hud:
		_said = true
		game._hud.notice("Flak, " + Combat.bearing(place))
	# The bang takes a moment to arrive, the harm does not.
	if far < 2200.0:
		get_tree().create_timer(far / 340.0, false).timeout.connect(func() -> void:
			game.combat._play_at(GunSound.flak(far < 160.0), place.normalized() * minf(far, 45.0), 7.0 - far * 0.012, 14.0))
	var near := clampf(1.0 - far / 130.0, 0.0, 1.0)
	if near > 0.0:
		game.combat.shake = maxf(game.combat.shake, 0.25 + near * 0.75)
		# It throws the plane away from the burst. The pilot has to catch it.
		var side := -signf(place.x) * near * near
		game.flight.buffet(deg_to_rad(5.0) * side * absf(place.normalized().x), deg_to_rad(1.6) * near * near * -signf(place.y))
	if Net.is_host() and far < HARMFUL and s.ground == FlightState.FLYING:
		_tear(place, 1.0 - far / HARMFUL)


## Splinters fly towards the plane, and some of them hit something.
func _tear(from: Vector3, near: float) -> void:
	var hits: Array = []
	var marks: Array = []
	for i in int(SPLINTERS * near * near * randf_range(0.5, 1.2)):
		var to := from + (Vector3(randf_range(-22.0, 22.0), randf_range(-1.5, 1.5), randf_range(-14.6, 15.0)) - from) * 1.3
		var first := INF
		var hit: Array = []
		for box: Dictionary in game.hull.hit_boxes:
			var where: Variant = (box.box as AABB).intersects_segment(from, to)
			if where != null and from.distance_to(where) < first:
				first = from.distance_to(where)
				hit = [box.part, where]
		var glass: Dictionary = game.hull.glass.strike(from, to)
		if not glass.is_empty() and from.distance_to(glass.at) < first + GlassDamage.THROUGH:
			marks.append_array(glass.marks)
			if hit.is_empty():
				game.wounds.pierce(glass.at, to - from, randf_range(18.0, 60.0))
		if not hit.is_empty():
			hits.append(hit)
			if hit[0] == "body":
				game.wounds.pierce(hit[1], to - from, randf_range(18.0, 60.0))
	if not hits.is_empty() or not marks.is_empty():
		game.combat.take_splinters(hits, marks)
