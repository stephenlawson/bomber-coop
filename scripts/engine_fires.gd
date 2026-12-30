class_name EngineFires
extends Node
## Engines that burn. One that is shot up badly enough can catch fire. The fire
## eats the engine and then the wing behind it, until whoever looks after the
## engines presses the button for one of the plane's few engine extinguishers.
## The host decides, everyone else is told. Damage itself travels with combat.gd.

const BOTTLES := 3             # shots for the whole flight
const CATCHES := 0.5           # only an engine with less health than this can catch fire
const RISK := 0.33             # chance for each hit, times the harm it does
const EATS := 0.010            # health the engine loses in a second. Half of it in 50
const SCORCHES := 0.004        # what it does to the wing meanwhile
const GROWS := 10.0            # seconds until the flames are at their longest
const ENDS := 45.0             # seconds after the engine stopped until there is nothing left to burn
const LONGEST := 120.0
const REACTS := Vector2(6.5, 2.5)      # seconds a green or a skilled AI engineer needs

enum { CAUGHT, PUT_OUT, BURNED_OUT }

var game: Node
var burning: Dictionary = {}   # engine -> seconds since it caught fire
var bottles := BOTTLES
var started := 0
var put_out := 0

var _often := 1.0
var _stopped: Dictionary = {}  # engine -> seconds it has burned after it stopped
var _noticed := 0.0            # how long an AI engineer has seen it
var _box: Node3D               # the warning lamps at the engineer's panel
var _lamps: Array[StandardMaterial3D] = []
var _button: Node3D
var _pressed := 0.0
var _plane: Hull


func _ready() -> void:
	_often = Args.number("fires", 1.0)
	for text in Args.text("engine-fire").split(",", false):      # for tests: engine numbers
		_start_for_test.call_deferred(int(text))


func _start_for_test(number: int) -> void:
	await get_tree().create_timer(1.0, false).timeout
	for i in 4:
		if game.combat.engine_number(i) == number:
			game.combat.wear(i, 0.55)
			ignite(i)


func clear() -> void:
	burning.clear()
	_stopped.clear()
	bottles = BOTTLES
	started = 0
	put_out = 0
	_noticed = 0.0


func pack() -> Array:
	return [burning, bottles, started, put_out]


func apply(data: Array) -> void:
	burning = data[0]
	bottles = data[1]
	started = data[2]
	put_out = data[3]


func report() -> String:
	return "None" if started == 0 else "%d, %s put out" % [started, "all" if put_out == started else str(put_out)]


## How big the flames are, up to 1.
func size(i: int) -> float:
	return clampf(0.25 + burning[i] / GROWS, 0.0, 1.0) if burning.has(i) else 0.0


## Whether it helps to have somebody at the button.
func needs_somebody() -> bool:
	return not burning.is_empty() and bottles > 0


func _has_button(member: CrewMember) -> bool:
	return member.seated and game.hull.stations[member.station].get("mends", false)


# --- the host's side ---------------------------------------------------------

## This engine was just hit, and hurt this much.
func struck(i: int, much: float) -> void:
	if not burning.has(i) and game.combat.engines[i] < CATCHES and randf() < much * RISK * _often * Difficulty.engine_fires():
		ignite(i)


func ignite(i: int) -> void:
	if burning.has(i):
		return
	burning[i] = 0.0
	_stopped[i] = 0.0
	started += 1
	news.rpc(pack(), CAUGHT, i)


func _physics_process(delta: float) -> void:
	if not game._aboard or burning.is_empty() or game.mission.on and game.mission.step == Mission.OVER:
		return
	for i: int in burning.keys():
		burning[i] += delta
		if not Net.is_host():
			continue
		game.combat.wear(i, EATS * size(i) * delta)
		var torn: PackedFloat32Array = game.combat.damage.torn
		var wing: int = game.combat._sides()[i]
		torn[wing] = minf(torn[wing] + SCORCHES * size(i) * delta, 1.0)
		game.combat.damage.torn = torn
		if game.combat.engines[i] <= 0.0:
			_stopped[i] = _stopped.get(i, 0.0) + delta
		if _stopped.get(i, 0.0) > ENDS or burning[i] > LONGEST:
			burning.erase(i)
			news.rpc(pack(), BURNED_OUT, i)
	if Net.is_host():
		_ai_engineer(delta)


func _ai_engineer(delta: float) -> void:
	for id: int in game.crew:
		if CrewAI.is_ai(id) and _has_button(game.crew[id]) and not game.wounds.down(id) and needs_somebody():
			_noticed += delta
			if _noticed > lerpf(REACTS.x, REACTS.y, game.ai.skill * 0.5):
				press(id)
			return
	_noticed = 0.0


## Empties one extinguisher into the engine that has burned longest.
func press(id: int) -> bool:
	if not needs_somebody() or not game.crew.has(id) or not _has_button(game.crew[id]) or game.wounds.down(id):
		return false
	var worst := -1
	for i: int in burning:
		if worst < 0 or burning[i] > burning[worst]:
			worst = i
	burning.erase(worst)
	bottles -= 1
	put_out += 1
	_noticed = 0.0
	news.rpc(pack(), PUT_OUT, worst)
	return true


@rpc("any_peer", "call_local", "reliable")
func ask_to_press() -> void:
	var sender := multiplayer.get_remote_sender_id()
	Net.receive(true, func() -> void:
		if Net.is_host():
			press(sender))


# --- on every PC -------------------------------------------------------------

@rpc("authority", "call_local", "reliable")
func news(state: Array, what: int, i: int) -> void:
	if Net.is_host():
		_announce(what, i)
	else:
		Net.receive(true, func() -> void:
			apply(state)
			_announce(what, i))


func _announce(what: int, i: int) -> void:
	if what == PUT_OUT:
		_pressed = 0.5
	if game._hud == null:
		return
	var number: int = game.combat.engine_number(i)
	match what:
		CAUGHT: game._hud.notice("Engine %d is on fire!" % number)
		PUT_OUT: game._hud.notice("The fire in engine %d is out. %s" % [number, _left()])
		BURNED_OUT: game._hud.notice("The fire in engine %d has burned itself out" % number)


func _left() -> String:
	return "%s engine extinguisher%s left" % ["No" if bottles == 0 else str(bottles), "" if bottles == 1 else "s"]


## The key X, for whoever sits at the button.
func use(mine: CrewMember) -> void:
	if _has_button(mine) and needs_somebody():
		ask_to_press.rpc_id(1)


func prompt(mine: CrewMember) -> String:
	if burning.is_empty() or not _has_button(mine):
		return ""
	var names := " and ".join(_numbers())
	if bottles == 0:
		return "Engine %s is burning, and the engine extinguishers are used up" % names
	return "Engine %s is on fire!\nX   Put it out   (%s)" % [names, _left().to_lower()]


func alarm(mine: CrewMember) -> String:
	if burning.is_empty():
		return ""
	var out := ""
	for number in _numbers():
		out += "Engine %s is burning\n" % number
	if bottles > 0 and not _has_button(mine) and not game.crew.values().any(func(m: CrewMember) -> bool: return _has_button(m) and not game.wounds.down(m.id)):
		for station: String in game.hull.stations:
			if game.hull.stations[station].get("mends", false):
				out += "The button for it is at the %s's seat\n" % game.hull.stations[station].label
	return out


func _numbers() -> Array[String]:
	var out: Array[String] = []
	for i: int in burning:
		out.append(str(game.combat.engine_number(i)))
	out.sort()
	return out


func update(delta: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if _plane != game.hull:
		_plane = game.hull
		if is_instance_valid(_box):
			_box.queue_free()
		_lamps.clear()
		_button = null
		if _plane is HullB29:
			_add_lamps()
	# The lamps blink as long as it burns.
	for i in _lamps.size():
		var on := false
		for k: int in burning:
			on = on or game.combat.engine_number(k) == i + 1
		_lamps[i].emission_energy_multiplier = 2.6 if on and fmod(Net.now(), 0.7) < 0.45 else 0.0
	_pressed = maxf(_pressed - delta, 0.0)
	if _button:
		_button.position.z = -0.010 if _pressed > 0.0 else 0.0


## On top of the engineer's panel, which faces forward.
func _add_lamps() -> void:
	_box = Node3D.new()
	add_child(_box)
	_box.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(0.665, HullB29.FLOOR + 1.380, -11.100))
	var kit := MeshKit.new()
	kit.material("steel", Materials.painted(Color(0.075, 0.08, 0.07), 0.3, 0.2, 0.6))
	kit.material("rim", Materials.painted(Color(0.42, 0.42, 0.40), 0.2, 0.8, 0.4))
	kit.material("yellow", Materials.painted(Color(0.55, 0.40, 0.05), 0.3, 0.0, 0.6))
	kit.box("steel", Vector3(0, 0, 0), Vector3(0.44, 0.075, 0.05), Basis.IDENTITY)
	kit.box("yellow", Vector3(0.165, 0, 0.0255), Vector3(0.066, 0.062, 0.002), Basis.IDENTITY)
	for i in 4:
		var at := Vector3(-0.170 + i * 0.075, 0, 0.025)
		kit.tube("rim", at, at + Vector3(0, 0, 0.008), 0.017, 0.016, 20)
		var glass := StandardMaterial3D.new()
		glass.albedo_color = Color(0.20, 0.012, 0.008)
		glass.roughness = 0.15
		glass.emission_enabled = true
		glass.emission = Color(1.0, 0.07, 0.03)
		glass.emission_energy_multiplier = 0.0
		_lamps.append(glass)
		_dome(_box, at + Vector3(0, 0, 0.006), 0.0125, glass)
	kit.finish(_box)
	_button = Node3D.new()
	_box.add_child(_button)
	_dome(_button, Vector3(0.165, 0, 0.028), 0.021, Materials.painted(Color(0.50, 0.03, 0.02), 0.05, 0.0, 0.35))


func _dome(on: Node3D, at: Vector3, wide: float, look: Material) -> void:
	var ball := SphereMesh.new()
	ball.radius = wide
	ball.height = wide * 1.5
	ball.radial_segments = 20
	ball.rings = 10
	ball.material = look
	var node := MeshInstance3D.new()
	node.mesh = ball
	node.position = at
	node.rotation.x = PI * 0.5
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	on.add_child(node)
