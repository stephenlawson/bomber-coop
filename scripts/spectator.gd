class_name Spectator
extends Node
## What a player does after being killed: look through the eyes of whoever is
## still alive, or fly a camera round the plane.

const AFTER := 2.6             # seconds of darkness first
const SPEED := 11.0            # meters per second, three times as fast with Shift
const NEAREST := 1.2           # to the plane
const FURTHEST := 220.0

var game: Node
var watching := 0              # whose eyes, or 0 for the camera outside

var _since := 0.0
var _at := Vector3.ZERO        # measured from the plane, but always level
var _yaw := 0.0
var _pitch := 0.0
var _speed := Vector3.ZERO


func on() -> bool:
	return game.wounds.dead(Net.my_id()) and _since > AFTER


## The one I look through, or null.
func who() -> CrewMember:
	return game.crew.get(watching) if on() and watching != 0 else null


## The level frame the camera outside lives in: it turns with the plane, but does
## not bank with it. From there into the plane.
func _level() -> Basis:
	var s: FlightState = game.flight.shown
	return s.basis().inverse() * Basis(Vector3.UP, -s.heading)


## Goes to the next one alive, or back. After the last comes the view from outside.
func next(way: int) -> void:
	var all: Array[int] = [0]
	all.append_array(game.wounds.living())
	watch(all[posmod(all.find(watching) + way, all.size())])


func watch(id: int) -> void:
	if id == 0 and watching != 0 or _at == Vector3.ZERO:
		_go_outside()
	watching = id


func _go_outside() -> void:
	var far: float = game.hull.menu_distance
	_at = Vector3(far * 0.75, far * 0.28, far * 0.85)
	var way := (Vector3(0, 0.5, 0) - _at).normalized()
	_yaw = atan2(-way.x, -way.z)
	_pitch = asin(way.y)
	_speed = Vector3.ZERO


func update(delta: float) -> void:
	var was := on()
	if not game.wounds.dead(Net.my_id()):
		_since = 0.0
		watching = 0
		_at = Vector3.ZERO
	else:
		_since += delta
	if on() and not was:
		_watch_closest(game.me())       # probably there when it happened
	if on() and watching != 0 and (not game.crew.has(watching) or game.wounds.dead(watching)):
		_watch_closest(game.crew.get(watching, game.me()))
	for member: CrewMember in game.crew.values():
		member.watched = on() and member.id == watching


func _watch_closest(to: CrewMember) -> void:
	var alive: Array[int] = game.wounds.living()
	alive.sort_custom(func(a: int, b: int) -> bool: return _away(a, to) < _away(b, to))
	watch(alive[0] if alive else 0)


func _away(id: int, from: CrewMember) -> float:
	return game.crew[id].shown_position().distance_to(from.shown_position())


## wish: x right, y up, z back, as the keys say.
func fly(wish: Vector3, fast: bool, delta: float) -> void:
	if watching != 0:
		return
	var turn := Basis.from_euler(Vector3(_pitch, _yaw, 0.0))
	var want := (turn * Vector3(wish.x, 0.0, wish.z) + Vector3(0.0, wish.y, 0.0)).limit_length() * SPEED * (3.0 if fast else 1.0)
	_speed = _speed.lerp(want, 1.0 - exp(-delta * 7.0))
	_at += _speed * delta
	_at = _at.limit_length(FURTHEST)
	# Not into the plane, and not into the ground.
	var into := _level()
	var p: Vector3 = into * _at
	for box: Dictionary in game.hull.hit_boxes:
		var keep: AABB = (box.box as AABB).grow(NEAREST)
		if keep.has_point(p):
			var middle := keep.get_center()
			var half := keep.size * 0.5
			var off := p - middle
			# Out through the nearest side, but never along the plane, where the next box waits.
			if half.x - absf(off.x) < half.y - absf(off.y):
				p.x = middle.x + half.x * (1.0 if off.x >= 0.0 else -1.0)
			else:
				p.y = middle.y + half.y * (1.0 if off.y >= 0.0 else -1.0)
	_at = into.inverse() * p
	if game.mission.on:
		_at.y = maxf(_at.y, 1.2 - game.flight.shown.altitude)


func look(by: Vector2) -> void:
	_yaw = wrapf(_yaw - by.x, -PI, PI)
	_pitch = clampf(_pitch - by.y, -1.5, 1.5)


## Points a camera. Returns how wide it should look, in degrees.
func aim(camera: Camera3D) -> float:
	var them := who()
	if them == null:
		var into := _level()
		camera.transform = Transform3D(into * Basis.from_euler(Vector3(_pitch, _yaw, 0.0)), into * _at)
		return 62.0
	var view := them.eye_transform()
	if not them.seated and not them.down and game.hull.is_crawl(them.shown_position()):
		view.origin = them.shown_position() + Vector3(0, CrewMember.CRAWL_EYE, 0)
	camera.transform = view
	return Prefs.of("fov")


func prompt() -> String:
	var them := who()
	if them == null:
		return "Watching the plane from outside"
	var place: String = " (%s)" % game.hull.stations[them.station].label if them.station != "" else ""
	return "Watching %s%s%s" % [game.roster.get(them.id, "someone"), place, ", unconscious" if them.down else ""]


func help() -> String:
	var out := "Left and right click  switch between the crew   Space  %s" % ("the plane from outside" if watching != 0 else "back to the crew")
	if watching == 0:
		out += "\nMouse look   WASD fly   R up   F down   Shift faster"
	return out
