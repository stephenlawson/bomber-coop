class_name BayDoors
extends Node
## The round doors from the cabins to the bomb bays, and what happens behind them.
##
## With bombs aboard the doors stay shut, and there is only the window to look
## through. Once the bombs are gone the host lets anyone open them, and a person can
## climb out onto the catwalk. Beside it are only the bomb bay doors: closed, they
## hold a person. Open, they don't, and whoever steps off falls out and dies.

const REACH := 0.80
const TAKES := 0.9                 # seconds to swing a door
const WIDE_OPEN: Array[float] = [1.75, 1.60]    # radians
const HOLDS_BELOW := 0.12          # how far the bomb bay doors may be open and still carry someone
const ASIDE := 0.80                # how far you can turn your head at the window

var game: Node
var open: Array[bool] = [false, false]
var peeking := -1                  # which window I look through

var _swung: Array[float] = [0.0, 0.0]
var _near_glass := 0.0
var _left := -1                    # the window I just turned away from
var _told := false


func pack() -> Array:
	return open


func apply(data: Array) -> void:
	for i in 2:
		open[i] = data[i]
		_swung[i] = 1.0 if open[i] else 0.0


## A new flight, with new bombs.
func clear() -> void:
	open = [false, false]
	_swung = [0.0, 0.0]
	peeking = -1
	_told = false
	var mine: CrewMember = game.me()
	if mine and mine.falling:
		mine.back_aboard()
	elif mine and game.hull.level(mine.position) == 1 and not game.hull.doorways.is_empty():
		mine.climb_to(_closest(mine.position).near)


func _closest(at: Vector3) -> Dictionary:
	var ways: Array[Dictionary] = game.hull.doorways
	return ways[0] if absf(at.z - ways[0].window.z) < absf(at.z - ways[1].window.z) else ways[1]


## Bombs hang behind the doors.
func loaded() -> bool:
	return not game.mission.on or game.mission.bombs > 0


## What E can do here, in the same form as Game.choices.
func choices(mine: CrewMember) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var at := mine.shown_position()
	var within: bool = game.hull.level(at) == 1
	if mine.crawling or mine.falling:
		return out
	for i in game.hull.doorways.size():
		var way: Dictionary = game.hull.doorways[i]
		var stand: Vector3 = way.inside if within else way.near
		var away := Vector2(at.x - stand.x, at.z - stand.z).length()
		var add := func(what: String, spot: Vector3, title: String, label: String) -> void:
			out.append({"way": i, "do": what, "spot": spot, "name": title, "away": away, "near": away < REACH, "label": label})
		if i == 1 and game.hull.title == "b29" and game.hull.carrying:
			if not within:
				add.call("look", way.window, "Bomb bay window", "Look through the window at the Goblin")
			continue
		if open[i]:
			if within:
				add.call("go", way.window, way.room, "Climb back into the cabin")
			else:
				add.call("go", way.window, "Bomb bay", "Climb into the bomb bay" + ((". Its doors are open, and there is no catwalk!" if i == 0 and game.hull.one_big() else ". Its doors are open, stay on the catwalk") if game.mission.doors > HOLDS_BELOW else ""))
			add.call("shut", way.aside if not within else way.edge, "Bomb bay door", "Shut the door")
		elif within:
			add.call("open", way.window, "Door to the cabin", "Open the door")
		else:
			add.call("look", way.window, "Bomb bay window", "Look through the window at the bombs" if loaded() else "Look through the window")
			if not loaded():
				add.call("open", way.edge, "Bomb bay door", "Open the door to the bomb bay")
	return out


func use(mine: CrewMember, what: Dictionary) -> void:
	var way: Dictionary = game.hull.doorways[what.way]
	match what.do:
		"look":
			peeking = what.way
			mine.look_yaw = way.face
			mine.look_pitch = -0.12
		"go":
			var within: bool = game.hull.level(mine.shown_position()) == 1
			mine.climb_to(way.near if within else way.inside)
			mine.look_yaw = wrapf(way.face + (PI if within else 0.0), -PI, PI)
			mine.look_pitch = 0.0 if within else -0.25
		_:
			ask_door.rpc_id(1, what.way, what.do == "open")


# --- the window -----------------------------------------------------------------

func stop_peeking() -> void:
	if peeking >= 0:
		_left = peeking
		peeking = -1


## Keeps the eyes on the glass.
func limit_look(mine: CrewMember) -> void:
	var face: float = game.hull.doorways[peeking].face
	mine.look_yaw = wrapf(face + clampf(angle_difference(face, mine.look_yaw), -ASIDE, ASIDE), -PI, PI)
	mine.look_pitch = clampf(mine.look_pitch, -0.70, 0.60)


## Moves a camera to the window, or part of the way there.
func bend(camera: Camera3D) -> void:
	if _near_glass > 0.0:
		var way: Dictionary = game.hull.doorways[peeking if peeking >= 0 else _left]
		camera.position = camera.position.lerp(way.eye, smoothstep(0.0, 1.0, _near_glass))


func help() -> String:
	return "The door opens once the bombs are gone\nE   Turn away" if loaded() else "E   Turn away"


# --- every frame ------------------------------------------------------------------

func update(delta: float) -> void:
	var mine: CrewMember = game.me()
	if game.hull.doorways.is_empty() or mine == null:
		peeking = -1
		_near_glass = 0.0
		return
	if peeking >= 0 and (mine.seated or mine.down or mine.wish.length() > 0.1 or open[peeking]):
		stop_peeking()
	_near_glass = move_toward(_near_glass, 1.0 if peeking >= 0 else 0.0, delta * 2.6)
	for i in 2:
		_swung[i] = move_toward(_swung[i], 1.0 if open[i] else 0.0, delta / TAKES)
		game.hull.swing(i, smoothstep(0.0, 1.0, _swung[i]) * WIDE_OPEN[i])
	for member: CrewMember in game.crew.values():
		member.wind = game.flight.shown.speed
		member.ground = -game.flight.shown.altitude if game.mission.on else -INF


func _physics_process(_delta: float) -> void:
	if not game._aboard or game.hull.doorways.is_empty():
		return
	game.hull.hold_floor(game.mission.doors < HOLDS_BELOW)
	var mine: CrewMember = game.me()
	if mine == null or not mine.falling:
		_told = false
	elif game.flight.shown.ground != FlightState.FLYING:
		mine.back_aboard()          # a short drop onto the grass
	elif not _told:
		_told = true
		ask_fell.rpc_id(1)


# --- messages ---------------------------------------------------------------------

@rpc("any_peer", "call_local", "reliable")
func ask_door(which: int, yes: bool) -> void:
	var sender := multiplayer.get_remote_sender_id()
	Net.receive(true, func() -> void:
		if not Net.is_host() or not game.crew.has(sender) or game.wounds.down(sender) or which < 0 or which >= game.hull.doorways.size():
			return
		if open[which] != yes and not (yes and loaded()):
			door_moved.rpc(which, yes))


@rpc("authority", "call_local", "reliable")
func door_moved(which: int, yes: bool) -> void:
	var show := func() -> void:
		open[which] = yes
		if game.hull.doorways:
			game.combat._play_at(GunSound.click(1), game.hull.doorways[which].window, 2.0, 5.0)
	if Net.is_host():
		show.call()
	else:
		Net.receive(true, show)


## Only the one who falls knows it at once. The host makes it so for everyone.
@rpc("any_peer", "call_local", "reliable")
func ask_fell() -> void:
	var sender := multiplayer.get_remote_sender_id()
	Net.receive(true, func() -> void:
		if Net.is_host() and game.crew.has(sender) and not game.wounds.dead(sender):
			game.wounds._die(sender, Wounds.FELL))
