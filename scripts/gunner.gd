class_name Gunner
extends RefCounted
## One AI gunner. It works the same seat with the same limits as a person: it has
## to notice a fighter, swing after it, guess how far to aim ahead, and it never
## holds quite still. Skill runs from 0, hopeless, to 1.

const OPEN_FIRE := Vector2(760.0, 640.0)   # meters. Green gunners shoot too soon
const SWING := Vector2(0.80, 1.70)         # radians per second
const SHAKY := Vector2(2.1, 0.45)          # degrees off, once settled on a target
const PEDESTAL := 0.70                      # a sight on a pedestal is steadier than a gun in your hands
const BEHIND := Vector2(0.17, 0.045)       # and how far a crossing fighter drags the aim, in seconds
const GUESS := Vector2(0.38, 0.09)         # how wrong the first guess of the range is
const NOTICES := Vector2(1.7, 0.45)        # seconds
const UNSEEN := 330.0                      # meters. A Nick that creeps up from below is hard to see further off

const WARNED := 0.5                        # as quick again after a call from the radio operator

var game: Node
var member: CrewMember
var skill := 0.6
var target := 0                 # the fighter's number, or 0

var _think := 0.0
var _react := 0.0
var _settle := 1.0              # 1 on a new target, then down to 0
var _guess := 0.0
var _clock := randf() * 100.0
var _pace := randf_range(0.8, 1.2)
var _burst := 0.0               # seconds left of this burst, or of the pause when negative
var _was := Vector3.ZERO
var _rate := 0.0
var _scan := Vector2.ZERO
var _scan_for := 0.0


func _init(which: Node, who: CrewMember, how_good: float) -> void:
	game = which
	member = who
	skill = how_good


## The turrets this seat would have with a fighter in the sight there, high or low.
## One that someone else is busy with does not count, nor one that a person needs who
## would have no other.
static func _would_have(world: Node, who: CrewMember, look: Vector2) -> Array[String]:
	var firing: Array[String] = []
	var tracking: Array = world.combat.tracking()
	var looks := {who.station: look}
	var people: Array[String] = []
	for other: CrewMember in world.crew.values():
		if other != who and other.seated and not other.down:
			looks[other.station] = Vector2(other.look_yaw, other.look_pitch)
			if other.firing:
				firing.append(other.station)
			if other.id > 0 and other.station in tracking:
				people.append(other.station)
	if not who.station in tracking:
		tracking.append(who.station)
	var picks: Dictionary = world.combat.picks()
	var aims: Dictionary = world.hull.who_aims(world.seats.keys(), firing, picks, tracking, looks)
	for station in people:
		if not station in aims.values():
			for turret: String in world.hull.who_aims([station], [], picks):
				if world.hull.bears(turret, looks[station]):
					aims.erase(turret)
	var out: Array[String] = []
	for turret: String in aims:
		if aims[turret] == who.station and world.hull.bears(turret, look) and not world.ammo.dry(turret):
			out.append(turret)
	return out


## Every fighter this seat could shoot at, and how far away: [fighter, meters].
static func in_reach(world: Node, who: CrewMember) -> Array[Array]:
	var out: Array[Array] = []
	if world.combat.fighters.is_empty() or not who.seated:
		return out
	var seat: Dictionary = who.hull.stations[who.station]
	var known := {}               # a rough direction -> whether there are guns for it
	var back: Basis = world.flight.shown.basis().inverse()
	for f: Fighter in world.combat.fighters.values():
		if f.phase == Fighter.DOWN:
			continue
		var way: Vector3 = back * f.shown_at
		var turn := absf(angle_difference(seat.get("face", 0.0), atan2(-way.x, -way.z)))
		var tilt := atan2(way.y, Vector2(way.x, way.z).length())
		var look := Vector2(atan2(-way.x, -way.z), tilt)
		var about := Vector2i(roundi(look.x * 5.0), -1 if tilt < -0.02 else (1 if tilt > 0.02 else 0))
		if not known.has(about):
			known[about] = not _would_have(world, who, look).is_empty()
		if not known[about]:
			continue
		var high: float = seat.get("up", 1.45)
		var low: float = seat.get("down", -1.45)
		var turns: float = seat.get("turns", 2.3)
		if seat.get("round", false) and Vector2(turn / turns, tilt / (high if tilt > 0.0 else low)).length() > 0.93:
			continue
		if turn < turns - 0.05 and tilt < high and tilt > low:
			out.append([f, way.length()])
	return out


## busy: fighter -> how many others already shoot at it.
func drive(delta: float, busy: Dictionary) -> void:
	_clock += delta * _pace
	_think -= delta
	if _think <= 0.0:
		_think = 0.25
		_choose(busy)
	var f: Fighter = game.combat.fighters.get(target)
	if f == null or f.phase == Fighter.DOWN:
		target = 0
		member.firing = false
		_look_about(delta)
		return
	_react -= delta
	if _react > 0.0:
		member.firing = false
		return
	_settle = move_toward(_settle, 0.0, delta * lerpf(0.35, 0.9, skill))
	_guess = move_toward(_guess, 0.0, delta * lerpf(0.02, 0.06, skill))      # learns from the tracers
	var goal := f.shown_at
	if member.hull.by_eye(member.station):
		goal += f.shown_speed * goal.length() / Combat.GUN_SPEED * (1.0 + _guess)
	var way: Vector3 = game.flight.shown.basis().inverse() * goal - member.eye_transform().origin
	var on := way.normalized()
	_rate = lerpf(_rate, minf(_was.angle_to(on) / delta, 2.0) if _was != Vector3.ZERO else 0.0, 1.0 - exp(-delta * 4.0))
	_was = on
	# Nobody holds still: worse on a new or fast target, when hurt, and in a shaking plane.
	var weak: float = 1.0 - game.wounds.strength(member.id)
	var off: float = deg_to_rad(lerpf(SHAKY.x, SHAKY.y, skill)) * (1.0 + 1.6 * _settle + 1.5 * weak + 1.2 * game.combat.shake) + _rate * lerpf(BEHIND.x, BEHIND.y, skill)
	if member.hull.stations[member.station].has("around") and not member.hull.by_eye(member.station):
		off *= PEDESTAL
	var yaw: float = atan2(-way.x, -way.z) + off * (sin(_clock * 1.7) + 0.6 * sin(_clock * 3.9 + 1.3)) * 0.9
	var pitch: float = atan2(way.y, Vector2(way.x, way.z).length()) + off * (sin(_clock * 2.1 + 0.7) + 0.6 * sin(_clock * 4.6)) * 0.6
	var swing := lerpf(SWING.x, SWING.y, skill) * (1.0 - 0.5 * weak)
	member.look_yaw = rotate_toward(member.look_yaw, yaw, swing * delta)
	member.look_pitch = move_toward(member.look_pitch, pitch, swing * delta)
	member.limit_look()
	# Short bursts, whenever it thinks the sight is on.
	var sure := absf(angle_difference(member.look_yaw, yaw)) + absf(member.look_pitch - pitch) < 0.03
	_burst -= delta
	if _burst < -lerpf(0.35, 0.7, _settle):
		_burst = 0.0
		if sure and way.length() < lerpf(OPEN_FIRE.x, OPEN_FIRE.y, skill) * (0.8 if Ammo.limited else 1.0):
			_burst = randf_range(0.6, 1.6) * (0.65 if Ammo.limited else 1.0)        # no longer than it needs
	member.firing = _burst > 0.0 and sure and not _own_plane_in_the_way()


## Nothing but good sense keeps a gun held by hand off its own plane.
func _own_plane_in_the_way() -> bool:
	var gun: String = member.station + "_gun"
	return member.hull.turrets.get(gun, {}).get("loose", false) and not member.hull.may_point(member.station, Vector2(member.look_yaw, member.look_pitch))


## The closest one, but attackers first, and not the one everybody shoots at.
func _choose(busy: Dictionary) -> void:
	var best := 0
	var least := 1250.0
	for one in in_reach(game, member):
		var f: Fighter = one[0]
		var score: float = one[1]
		if f.phase == Fighter.UNDER and score > UNSEEN:      # green on dark ground, and no hurry
			score += 350.0
		elif f.phase in [Fighter.RUN, Fighter.UNDER]:
			score -= 250.0
		elif f.phase == Fighter.LEAVE:
			score += 300.0
		score += 180.0 * busy.get(f.number, 0)
		if f.number == target:
			score -= 420.0
		if score < least:
			least = score
			best = f.number
	if best != target:
		target = best
		_react = lerpf(NOTICES.x, NOTICES.y, skill) * randf_range(0.7, 1.4) * (WARNED if game.radio.alert > 0.0 else 1.0)
		_settle = 1.0
		_guess = randfn(0.0, lerpf(GUESS.x, GUESS.y, skill))
		_was = Vector3.ZERO
		_rate = 0.0


## Searches the sky, a stretch at a time.
func _look_about(delta: float) -> void:
	var seat: Dictionary = member.hull.stations[member.station]
	_scan_for -= delta
	if _scan_for <= 0.0:
		_scan_for = randf_range(1.6, 4.5)
		var turns: float = minf(seat.get("turns", 2.3), 2.6)
		var way: float = seat.get("face", 0.0)
		var above := seat.has("turrets") and not _would_have(game, member, Vector2(way, 0.3)).is_empty()
		var below := seat.has("turrets") and not _would_have(game, member, Vector2(way, -0.3)).is_empty()
		_scan = Vector2(way + randf_range(-0.8, 0.8) * turns,
			randf_range(0.7 * maxf(seat.get("down", -0.5), -0.6) if below or not above else 0.02, 0.6 * minf(seat.get("up", 0.6), 0.8) if above or not below else -0.02))
		# Where the radio operator says they will come from.
		var there: Vector3 = game.radio.expected()
		var aside := angle_difference(way, atan2(-there.x, -there.z))
		if there != Vector3.ZERO and absf(aside) < turns:
			_scan_for = 1.2
			_scan = Vector2(way + aside + randf_range(-0.15, 0.15), atan2(there.y, Vector2(there.x, there.z).length()) + randf_range(-0.08, 0.08))
	member.look_yaw = rotate_toward(member.look_yaw, _scan.x, 0.55 * delta)
	member.look_pitch = move_toward(member.look_pitch, _scan.y, 0.35 * delta)
	member.limit_look()
