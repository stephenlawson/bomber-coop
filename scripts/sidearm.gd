class_name Sidearm
extends Node
## The Colt M1911 everyone carries: seven rounds in it, and two more magazines.
##
## Whoever fires works out what is hit, with exactly what was on that screen, and
## tells the host. The host checks that, does the harm and tells everyone. A round
## can hurt a crewmate, go out through the skin of the plane, and then hit our own
## wing or a fighter. A fighter hardly notices.

const HOLDS := 7
const SPARES := 2
const EVERY := 0.13            # seconds between two shots, however fast the finger
const RELOAD := 2.1
const SPEED := 253.0           # meters per second
const LASTS := 1.1             # seconds it stays dangerous outside
const HARM := Vector2(34.0, 52.0)
const HEAD := 170.0
const SCRATCH := 1.5           # what it does to a fighter, out of 100
const WIDE := 0.19             # of a body
const WIDE_HEAD := 0.125
const REACH := 45.0

var game: Node
var drawn := false
var loaded := HOLDS
var magazines: Array[int] = []     # rounds left in the spare ones
var fired := 0                     # by me, for the tests

var _reload := 0.0             # seconds since I began, 0 when I don't
var _wait := 0.0
var _up := 0.0                 # 0 in the holster, 1 in front of me
var _aimed := 0.0
var _kick := 0.0
var _push := 0.0               # pulled back, because there is a wall
var _sway := 0.0
var _mine: Pistol
var _used: Dictionary = {}     # who -> rounds fired on this flight. Only on the host


func _ready() -> void:
	clear()


## Full magazines for everyone.
func clear() -> void:
	drawn = false
	loaded = HOLDS
	magazines.clear()
	for i in SPARES:
		magazines.append(HOLDS)
	fired = 0
	_reload = 0.0
	_wait = 0.0
	_used.clear()


func forget(id: int) -> void:
	_used.erase(id)


## Not at a gun, and not with both hands full.
func may_hold(mine: CrewMember) -> bool:
	return not mine.down and not mine.carrying and not game.wounds.busy() and not game.sight.open \
		and not (mine.seated and game.hull.stations[mine.station].has("turrets"))


func toggle(mine: CrewMember) -> void:
	if drawn:
		drawn = false
		_reload = 0.0
	elif may_hold(mine):
		drawn = true
		_wait = 0.35
		_play(GunSound.click(1), mine, -10.0)
	elif game._hud:
		game._hud.notice("You need both hands for that gun. Get up first (E)" if mine.seated and not mine.down else "Your hands are full")


func reload(mine: CrewMember) -> void:
	if not drawn or _reload > 0.0 or loaded == HOLDS:
		return
	if magazines.is_empty() or magazines.max() <= 0:
		_play(GunSound.click(0), mine, -8.0)
		return
	_reload = 0.001
	_play(GunSound.click(1), mine, -6.0)


## The trigger. One round each time.
func pull(mine: CrewMember) -> void:
	if not drawn or _wait > 0.0 or _reload > 0.0 or mine.is_moving_over() or not may_hold(mine):
		return
	_wait = EVERY
	if loaded <= 0:
		_play(GunSound.click(0), mine, -4.0)
		reload(mine)
		return
	loaded -= 1
	fired += 1
	var view := mine.eye_transform()
	var weak: float = 1.0 - game.wounds.strength(mine.id)
	var spread := lerpf(0.011, 0.0035, _aimed) + 0.02 * weak
	var way := (view.basis * Vector3(randfn(0.0, spread), randfn(0.0, spread), -1.0)).normalized()
	var found := trace(mine.id, view.origin, way)
	mine.look_pitch += randf_range(0.016, 0.024)
	mine.look_yaw += randf_range(-0.008, 0.008)
	mine.limit_look()
	_kick = 1.0
	if _mine:
		_mine.locked = loaded == 0
		_mine.fire()
	_play(GunSound.pistol(), mine, 2.0)
	_throw_case(mine, _mine.global_transform if _mine and _mine.is_inside_tree() else view)
	if found.has("sky"):
		game.combat.send_round(found.sky, way, SPEED, LASTS)
	report.rpc_id(1, view.origin, way, found.get("who", 0), found.get("head", false), found.get("place", Vector3.ZERO),
		found.get("skin", Vector3.INF), found.get("part", ""), found.get("at", Vector3.ZERO))


# --- what it hits ------------------------------------------------------------

## Follows a round from here. Whatever it meets: who, head and place, or skin
## (where it goes out through the metal), part and at (what it hits of our own
## plane outside), and sky (where it leaves for good).
func trace(by: int, from: Vector3, way: Vector3) -> Dictionary:
	var out := {}
	var leaves := _way_out(from, way)
	var to := from + way * (leaves + 0.2)
	var least := INF
	for id: int in game.crew:
		if id == by or game.wounds.dead(id):
			continue
		var member: CrewMember = game.crew[id]
		var spine: PackedVector3Array = game.wounds._spine(member)
		for head: bool in [true, false]:
			var ends := [spine[1] + Vector3(0, -0.02, 0), spine[1] + Vector3(0, 0.05, 0)] if head else [spine[0], spine[1] - Vector3(0, 0.16, 0)]
			var near := Geometry3D.get_closest_points_between_segments(from, to, ends[0], ends[1])
			var far := from.distance_to(near[0])
			if near[0].distance_to(near[1]) < (WIDE_HEAD if head else WIDE) and far > 0.1:
				if far < least:
					least = far
					out = {"who": id, "head": head and not member.down, "place": near[0]}
				break      # the two overlap at the neck
	if not out.is_empty():
		return out
	var at := from + way * leaves
	if leaves > 0.0 and leaves < REACH and not _is_open(at):
		out.skin = at
	var outside := at + way * 0.12
	var ours: Dictionary = game.hull.own_hit(outside, outside + way * REACH)
	if ours.is_empty():
		out.sky = outside
	else:
		out.part = ours.part
		out.at = ours.at
	return out


## Meters until it is through the skin. 0 for somebody who sits outside it already,
## like the tail gunner behind the glass.
func _way_out(from: Vector3, way: Vector3) -> float:
	if not game.hull.is_within(from):
		return 0.0
	var far := 0.0
	while far < REACH and game.hull.is_within(from + way * (far + 0.08)):
		far += 0.08
	var near := far
	far += 0.08
	for i in 6:
		var middle := (near + far) * 0.5
		if game.hull.is_within(from + way * middle):
			near = middle
		else:
			far = middle
	return far


## Where a gun looks out there is no glass, and under a turret no skin.
func _is_open(at: Vector3) -> bool:
	if game.hull._by_turret(at):
		return true
	for key: String in game.hull.turrets:
		var turret: Dictionary = game.hull.turrets[key]
		if turret.get("loose", false) and Vector2(at.y - turret.at.y, at.z - turret.at.z).length() < 0.42 and signf(at.x) == signf(turret.at.x):
			return true
	return false


# --- the host's side ---------------------------------------------------------

@rpc("any_peer", "call_local", "reliable")
func report(from: Vector3, way: Vector3, who: int, head: bool, place: Vector3, skin: Vector3, part: String, at: Vector3) -> void:
	var sender := multiplayer.get_remote_sender_id()
	Net.receive(true, func() -> void:
		if Net.is_host():
			_take(sender, from, way, who, head, place, skin, part, at))


func _take(by: int, from: Vector3, way: Vector3, who: int, head: bool, place: Vector3, skin: Vector3, part: String, at: Vector3) -> void:
	if not game.crew.has(by) or game.wounds.down(by) or not from.is_finite() or not way.is_normalized() \
			or from.distance_to(game.crew[by].shown_position()) > 3.5 or _used.get(by, 0) >= HOLDS * (SPARES + 1):
		return
	_used[by] = _used.get(by, 0) + 1
	shot.rpc(by, from, way)
	if who != 0:
		if who == by or not game.crew.has(who) or game.wounds.dead(who) or not place.is_finite() \
				or place.distance_to(game.crew[who].shown_position()) > 3.0:
			return
		var harm := HEAD if head else randf_range(HARM.x, HARM.y)
		game.wounds.blood.spatter(who, place, way, minf(harm, 60.0))
		game.wounds.wound(who, harm)
		game.crew_says.rpc("%s shot %s" % [game.roster.get(by, "Someone"), game.roster.get(who, "a crewmate")])
		return
	if skin.is_finite():
		game.combat.shot_from_inside(by, "body", skin)
	if part != "" and at.is_finite():
		game.combat.shot_from_inside(by, part, at)


## Everyone else sees and hears it too.
@rpc("authority", "call_local", "reliable")
func shot(by: int, _from: Vector3, way: Vector3) -> void:
	var show_it := func() -> void:
		if by == Net.my_id() or not game.crew.has(by):
			return
		var member: CrewMember = game.crew[by]
		var pistol := member.pistol()
		if pistol:
			pistol.fire()
		_play(GunSound.pistol(), member, 2.0)
		_throw_case(member, pistol.global_transform if pistol else Transform3D(Basis.looking_at(way), member.shown_position() + Vector3(0, 1.3, 0)))
	if Net.is_host():
		show_it.call()
	else:
		Net.receive(true, show_it)


# --- every frame -------------------------------------------------------------

func _play(sound: AudioStream, who: CrewMember, loud: float) -> void:
	game.combat._play_at(sound, who.shown_position() + Vector3(0, 1.35, 0), loud, 6.0)


func _throw_case(who: CrewMember, from: Transform3D) -> void:
	if DisplayServer.get_name() != "headless":
		Pistol.throw_case(game.hull, game.hull.global_transform.affine_inverse() * from, who.shown_position().y)


func update(delta: float) -> void:
	var mine: CrewMember = game.me()
	if mine == null:
		return
	_wait = maxf(_wait - delta, 0.0)
	_kick = move_toward(_kick, 0.0, delta * 5.5)
	if drawn and not may_hold(mine):
		drawn = false
		_reload = 0.0
	mine.armed = drawn
	if _reload > 0.0:
		var before := _reload
		_reload += delta
		if before < RELOAD * 0.62 and _reload >= RELOAD * 0.62:
			_play(GunSound.click(1), mine, -3.0)
			# The fullest one goes in, and what is left in the old one is kept.
			magazines.sort()
			var full: int = magazines.pop_back()
			if loaded > 0:
				magazines.append(loaded)
			loaded = full
		if before < RELOAD * 0.86 and _reload >= RELOAD * 0.86:
			_play(GunSound.click(2), mine, -2.0)
			if _mine:
				_mine.locked = false
		if _reload >= RELOAD:
			_reload = 0.0
	_show_mine(mine, delta)


func aims(mine: CrewMember) -> bool:
	return drawn and _reload == 0.0 and not mine.down and (Args.has("zoom") if game.bot or Args.has("shots") or Args.has("snap") else Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT))


func _show_mine(mine: CrewMember, delta: float) -> void:
	_up = move_toward(_up, 1.0 if drawn else 0.0, delta * 3.6)
	if DisplayServer.get_name() == "headless":
		_aimed = 1.0 if aims(mine) else 0.0
		return
	if _up <= 0.0:
		if _mine:
			_mine.queue_free()
			_mine = null
		return
	if _mine == null:
		_mine = Pistol.new(true)
		_mine.locked = loaded == 0
		game._camera.add_child(_mine)
	_aimed = lerpf(_aimed, 1.0 if aims(mine) else 0.0, 1.0 - exp(-delta * 13.0))
	var t := Net.now()
	var walk := clampf(mine.velocity.length() / 2.0, 0.0, 1.0) if not mine.seated else 0.0
	_sway += delta * (4.0 + 3.0 * walk)
	var hip := Vector3(0.105, -0.128, -0.295) + Vector3(sin(_sway) * 0.007, absf(cos(_sway)) * -0.009, 0.0) * walk
	var aim := Vector3(0.0, -Pistol.SIGHTS, -0.36) + Vector3(sin(t * 0.9), cos(t * 1.3), 0.0) * 0.0009
	var at := hip.lerp(aim, _aimed)
	var turn := Vector3(0.03, 0.05, 0.03) * (1.0 - _aimed)
	# Recoil: back and up, then down again.
	var kick := _kick * _kick
	at += Vector3(0.0, 0.010, 0.050) * kick
	turn.x += lerpf(0.26, 0.15, _aimed) * kick
	# Up from the holster.
	var low := 1.0 - smoothstep(0.0, 1.0, _up)
	at += Vector3(0.04, -0.30, 0.10) * low
	turn.x -= 0.9 * low
	if _reload > 0.0:
		var r := _reload / RELOAD if not Args.has("reload-at") else Args.number("reload-at")      # for pictures
		var tip := smoothstep(0.0, 0.18, r) * (1.0 - smoothstep(0.80, 1.0, r))
		at += Vector3(-0.055, 0.115, -0.02) * tip
		turn += Vector3(0.36, 0.38, -0.46) * tip
		# A bump when the magazine goes home.
		at.y += 0.010 * smoothstep(0.58, 0.62, r) * (1.0 - smoothstep(0.62, 0.70, r))
		_mine.show_reload(r)
	else:
		_mine.magazine_home()
	# Never through a wall.
	var view := mine.eye_transform()
	var ray := PhysicsRayQueryParameters3D.create(view.origin, view.origin - view.basis.z * 0.62, 1)
	var wall: Dictionary = game.hull.get_world_3d().direct_space_state.intersect_ray(ray) if not mine.seated else {}
	_push = lerpf(_push, 0.62 - view.origin.distance_to(wall.position) if wall else 0.0, 1.0 - exp(-delta * 12.0))
	at += Vector3(0.0, -0.10, 0.45) * _push
	turn.x += 0.9 * _push
	_mine.position = at
	_mine.rotation = turn


func status() -> String:
	if not drawn:
		return ""
	var spare := magazines.filter(func(m: int) -> bool: return m > 0)
	var out := "M1911    " + ("%d in the magazine" % loaded if loaded > 0 else "empty")
	if _reload > 0.0:
		out = "M1911    reloading"
	out += "    " + ("no spare magazines" if spare.is_empty() else "spare: " + ", ".join(spare.map(func(m: int) -> String: return str(m))))
	return out + "\nLeft click fire   Right click aim   R reload   1 put it away"
