class_name FireShow
extends Node3D
## Everything you see and hear of fires.gd: the flames and smoke, the extinguishers
## on their brackets or in somebody's hands, and the spray.

const NOZZLE := Vector3(-0.013, -0.252, -0.71)     # where the spray leaves, seen from my eyes
const OTHERS := Vector3(-0.02, -0.47, -0.62)       # and from a crewmate's, who holds it at the waist
const PUFFS := 0.013           # seconds between two puffs of spray

var fires: Fires
var _smoke := CabinSmoke.new()
var _looks: Dictionary = {}    # spot -> FireLook
var _soot: Array[MeshInstance3D] = []
var _hung: Array[Node3D] = []  # the extinguishers on the wall, in the order of the plan
var _wall: Node3D
var _plane: Hull
var _hands: Node3D
var _hands_up := 0.0
var _hiss: Dictionary = {}     # who -> AudioStreamPlayer3D
var _due: Dictionary = {}      # who -> seconds until the next puff
var _steam: Dictionary = {}    # spot -> seconds of steam left


func _ready() -> void:
	FireSound.prepare()
	add_child(_smoke)


func clear() -> void:
	for look: FireLook in _looks.values():
		look.queue_free()
	_looks.clear()
	_steam.clear()
	for spot in _soot:
		spot.queue_free()
	_soot.clear()
	_smoke.clear()


## The extinguisher standing upright, its middle at the origin. With "ready" the
## hose is unhooked and points ahead, for somebody who carries it.
static func extinguisher(ready_to_spray := false) -> Node3D:
	var node := Node3D.new()
	var bottle := Models.make("extinguisher")
	node.add_child(bottle)
	if ready_to_spray:
		bottle.rotation.y = 2.5      # the hose drawn on the model goes to the far side
		var kit := MeshKit.new()
		kit.material("rubber", Materials.painted(Color(0.045, 0.043, 0.040), 0.0, 0.0, 0.75))
		kit.material("brass", Materials.painted(Color(0.50, 0.38, 0.17), 0.1, 0.7, 0.45))
		# The nozzle points ahead and a little up, to where the eyes look.
		var way_out := Vector3(-0.16, 0.36, -0.92).normalized()
		var grip := Vector3(-0.125, 0.085, -0.120)
		var tip := grip + way_out * 0.15
		var line := PackedVector3Array()
		var bends := [Vector3(0.0, 0.195, 0.0), Vector3(-0.010, 0.262, -0.030), Vector3(-0.075, 0.245, -0.050), Vector3(-0.118, 0.130, -0.030), grip - way_out * 0.045, grip]
		var curve := Curve3D.new()
		for i in bends.size():
			var way: Vector3 = (bends[mini(i + 1, bends.size() - 1)] - bends[maxi(i - 1, 0)]) * 0.18
			curve.add_point(bends[i], -way, way)
		for i in 31:
			line.append(curve.samplef(i / 30.0 * (bends.size() - 1)))
		kit.hose("rubber", line, 0.010, 10)
		kit.tube("rubber", grip - way_out * 0.01, grip + way_out * 0.075, 0.0165, 0.0155, 16)
		kit.tube("brass", grip + way_out * 0.075, tip - way_out * 0.02, 0.0125, 0.0085, 16)
		kit.tube("brass", tip - way_out * 0.02, tip, 0.0085, 0.0125, 16)
		kit.finish(node)
	return node


## The brackets, and an extinguisher in each.
func _fit_plane(hull: Hull) -> void:
	_plane = hull
	_hung.clear()
	if is_instance_valid(_wall):
		_wall.queue_free()
	_wall = Node3D.new()
	add_child(_wall)
	var kit := MeshKit.new()
	kit.material("steel", Materials.painted(Color(0.30, 0.31, 0.29), 0.35, 0.6, 0.5))
	kit.material("red", Materials.painted(Color(0.36, 0.055, 0.04), 0.25, 0.0, 0.6))
	for tool in fires.plan.tools:
		var out: Vector3 = tool.out
		var turn := Basis(Vector3.UP, atan2(out.x, out.z))
		var at: Vector3 = tool.at
		var wall := -FirePlan.STANDS_OFF
		# A red board on the wall, so that people find it, with two clamps and a shelf.
		kit.box("red", at + turn * Vector3(0, 0.0, wall + 0.006), Vector3(0.20, 0.50, 0.010), turn)
		if out.z == 0.0:      # the skin curves away behind it
			for up: float in [-0.17, 0.17]:
				kit.box("steel", at + turn * Vector3(0, up, wall - 0.05), Vector3(0.05, 0.03, 0.11), turn)
		for up: float in [-0.10, 0.08]:
			for side: float in [-1.0, 1.0]:
				kit.box("steel", at + turn * Vector3(0.071 * side, up, wall * 0.5 + 0.004), Vector3(0.006, 0.026, -wall + 0.010), turn)
			kit.box("steel", at + turn * Vector3(0, up, wall + 0.016), Vector3(0.146, 0.026, 0.010), turn)
		kit.box("steel", at + turn * Vector3(0, -0.220, wall * 0.5), Vector3(0.13, 0.008, -wall + 0.05), turn)
		var node := extinguisher()
		node.transform = Transform3D(turn * Basis(Vector3.UP, -0.5), at)
		_wall.add_child(node)
		_hung.append(node)
	kit.finish(_wall)


## The spray has won. A last cloud of steam.
func douse(spot: int) -> void:
	_steam[spot] = 2.2


func update(delta: float) -> void:
	var game := fires.game
	if _plane != game.hull:
		_fit_plane(game.hull)
	for i in _hung.size():
		_hung[i].visible = fires.holder(i) == 0
	for spot: int in fires.burning:
		if not _looks.has(spot):
			var look := FireLook.new(fires.plan.spots[spot].tall)
			look.position = fires.plan.spots[spot].at
			add_child(look)
			_looks[spot] = look
		_looks[spot].update(fires.burning[spot], _smoke, fires.plan.areas[fires.plan.spots[spot].area], delta)
	for spot: int in _looks.keys():
		if not fires.burning.has(spot):
			var mark: MeshInstance3D = _looks[spot].leave_soot()
			mark.reparent(self)
			_soot.append(mark)
			_looks[spot].queue_free()
			_looks.erase(spot)
	for spot: int in _steam.keys():
		_steam[spot] -= delta
		if randf() < delta * 14.0:
			_smoke.puff(CabinSmoke.STEAM, fires.plan.spots[spot].at + Vector3(randfn(0.0, 0.15), 0.1, randfn(0.0, 0.15)), Vector3(0, 0.3, 0), 3.0, 0.2, 0.9, 0.0,
				fires.plan.areas[fires.plan.spots[spot].area])
		if _steam[spot] <= 0.0:
			_steam.erase(spot)
	_show_hands(delta)
	_show_spray(delta)
	_smoke.step(delta)


func _show_hands(delta: float) -> void:
	var game := fires.game
	var mine: CrewMember = game.me()
	var up: bool = mine != null and mine.carrying and not game.wounds.busy() and not mine.down
	if up and _hands == null:
		_hands = extinguisher(true)
		for part: GeometryInstance3D in _hands.find_children("*", "GeometryInstance3D", true, false):
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		game._camera.add_child(_hands)
	if _hands == null:
		return
	_hands_up = move_toward(_hands_up, 1.0 if up else 0.0, delta * 3.0)
	if _hands_up <= 0.0 and not up:
		_hands.queue_free()
		_hands = null
		return
	# It comes up from below, sways a little with every step and shakes while spraying.
	var t := Net.now()
	var walk := clampf(mine.velocity.length() / 2.0, 0.0, 1.0) if mine else 0.0
	var shake := 0.0016 if mine and fires.sprays(mine.id) else 0.0
	_hands.position = Vector3(0.150, -0.350, -0.440) + Vector3(sin(t * 5.0) * 0.006, absf(sin(t * 5.0)) * -0.010, 0.0) * walk \
		+ Vector3(sin(t * 91.0), sin(t * 77.0), 0.0) * shake + Vector3(0, -0.42 * (1.0 - smoothstep(0.0, 1.0, _hands_up)), 0)
	_hands.rotation = Vector3(-0.10, 0.0, 0.10)


func _show_spray(delta: float) -> void:
	var game := fires.game
	for id: int in game.crew:
		var on := fires.sprays(id)
		if on and not _hiss.has(id):
			var voice := AudioStreamPlayer3D.new()
			voice.stream = FireSound.hiss()
			voice.unit_size = 2.5
			add_child(voice)
			_hiss[id] = voice
			voice.play(randf())
		if not on:
			continue
		var member: CrewMember = game.crew[id]
		var turn := Basis.from_euler(Vector3(member.look_pitch, member.look_yaw, 0))
		var from: Vector3 = fires.eyes(id) + turn * (NOZZLE if member.is_me else OTHERS)
		_hiss[id].position = from
		var area := fires.plan.area_at(from, game.hull.is_crawl(member.shown_position()))
		if area < 0:
			continue
		# The nozzle is off to one side, so the spray slants in to where you look.
		var goal := fires.eyes(id) - turn.z * 2.0
		# The thin jet right at the nozzle.
		var straight := (goal - from).normalized()
		for i in 3:
			_smoke.puff(CabinSmoke.SPRAY, from + straight * randf() * 0.18, straight * 1.5, 0.06, 0.025, 0.10, 0.2, fires.plan.areas[area])
		_due[id] = _due.get(id, 0.0) - delta
		while _due[id] <= 0.0:
			_due[id] += PUFFS
			var way := (goal - from).normalized() + Vector3(randfn(0.0, 0.055), randfn(0.0, 0.055), randfn(0.0, 0.055))
			var glow := 0.0
			for spot: int in fires.burning:
				glow = maxf(glow, fires.burning[spot] * 0.7)
			_smoke.puff(CabinSmoke.SPRAY, from + way * randf() * 0.12, way * randf_range(5.6, 7.2), randf_range(0.7, 1.4), 0.030, randf_range(0.42, 0.75), glow, fires.plan.areas[area])
	for id: int in _hiss.keys():
		if not game.crew.has(id) or not fires.sprays(id):
			_hiss[id].queue_free()
			_hiss.erase(id)
