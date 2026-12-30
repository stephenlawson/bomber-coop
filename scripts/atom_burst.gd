class_name AtomBurst
extends Node
## One atomic explosion: the flash, the cloud, and the shock wave that spreads from it.
##
## Every PC works it out from the same few numbers, so everyone sees the same cloud and
## feels the shock at the same moment. Only the host decides what it breaks.
##
## How strong the shock is at some distance follows the published tables for 20 kilotons
## in the air: 20 psi at 0.6 km, 5 at 1.7 and 1 at 4.7. Other yields stretch the distances by
## the cube root. The crews of 1945 felt about 2.5 g eleven miles out.

const SOUND := 331.0              # meters per second
const PER_PSI := 11.5             # g for the crew
const BREAKS := 0.26              # psi that starts to harm a bomber in flight
const TEARS_APART := 0.76
const FLATTENS := 5.0             # psi that brings down buildings

var game: Node
var on := false
var x := 0.0
var z := 0.0
var up := 0.0                     # height of the burst
var kilotons := 0.0
var age := 0.0
var felt := 0                     # shocks that have reached us: the first, then its echo from the ground
var felt_at := 0.0                # meters away then
var felt_g := 0.0

var _cloud: MushroomCloud
var _white := ColorRect.new()
var _rumble := 0.0


func _ready() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 4
	add_child(layer)
	_white.color = Color(1.0, 0.985, 0.95, 0.0)
	_white.set_anchors_preset(Control.PRESET_FULL_RECT)
	_white.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_white.visible = false
	layer.add_child(_white)


func clear() -> void:
	on = false
	felt = 0
	felt_at = 0.0
	felt_g = 0.0
	_rumble = 0.0
	_white.visible = false
	if _cloud:
		_cloud.queue_free()
		_cloud = null
	game.outside.glare(Vector3.UP, 0.0, 0.0)
	if game.outside.city:
		game.outside.city.set_look("burst", Vector4.ZERO)
		game.outside.city.set_look("flash", 0.0)


func begin(at_x: float, at_z: float, height: float, much: float, since := 0.0) -> void:
	clear()
	on = true
	x = at_x
	z = at_z
	up = height
	kilotons = much
	age = since
	if since > 0.0:
		while felt < 2 and front() > _away(felt == 1):       # joined after it went by
			felt += 1
	if DisplayServer.get_name() != "headless":
		_cloud = MushroomCloud.new()
		_cloud.size = scale_of(much)
		_cloud.burst_height = height
		game.outside.pin(_cloud, x, z, Land.hill(x, z))
	if game._hud and since == 0.0:
		game._hud.notice("The bomb has gone off")


func pack() -> Array:
	return [x, z, up, kilotons, age] if on else []


func apply(data: Array) -> void:
	if data.is_empty():
		if on:
			clear()
	elif not on or Vector2(x - data[0], z - data[1]).length() > 1.0:
		begin(data[0], data[1], data[2], data[3], data[4])


static func scale_of(much: float) -> float:
	return pow(much / 20.0, 1.0 / 3.0)


## Pounds per square inch this far away.
static func pressure(meters: float, much: float) -> float:
	var far := maxf(meters / 1000.0 / scale_of(much), 0.1)
	if far < 1.7:
		return 5.0 * pow(1.7 / far, 1.33)
	return pow(4.7 / far, 1.58 if far < 4.7 else 1.2)


## How far the shock has come.
func front() -> float:
	return SOUND * age + 420.0 * scale_of(kilotons) * (1.0 - exp(-age * 2.2))


## From the plane to the burst, or to its mirror image below the ground, where the echo seems to come from.
func _away(echo := false) -> float:
	var s: FlightState = game.flight.shown
	return Vector3(x - s.x, (-up if echo else up) - s.altitude, z - s.z).length()


## Seconds until the first shock gets here, or -1.
func seconds_left() -> float:
	if not on or felt > 0:
		return -1.0
	var s: FlightState = game.flight.shown
	var way := Vector3(s.x - x, s.altitude - up, s.z - z).normalized()
	return maxf(_away() - front(), 0.0) / maxf(SOUND - FlightModel.velocity(s).dot(way), 60.0)


func update(delta: float) -> void:
	if not on:
		return
	age += delta
	while felt < 2 and front() >= _away(felt == 1):
		felt += 1
		_strike(felt == 2)
	_rumble = maxf(_rumble - delta, 0.0)
	game.combat.shake = maxf(game.combat.shake, minf(_rumble * 0.16, 0.7))
	if DisplayServer.get_name() == "headless":
		return
	_show()


func _show() -> void:
	var s: FlightState = game.flight.shown
	var to := Vector3(x - s.x, up - s.altitude, z - s.z)
	var near := clampf(9000.0 / to.length(), 0.35, 2.0)
	# One hard flash that dies down over a few seconds, then the glow of the fireball.
	var hard := exp(-age * 1.5)
	var glow := exp(-age / 4.5)
	game.outside.glare(to.normalized(), (55.0 * hard + 5.0 * glow) * near, hard)
	if game.outside.city:
		var city: City = game.outside.city
		city.set_look("burst", Vector4(x - City.PLACE.x, z - City.PLACE.y, 2050.0 * scale_of(kilotons), 1.0))
		city.set_look("age", age)
		city.set_look("front", sqrt(maxf(front() * front() - up * up, 0.0)))
		city.set_look("flash", hard + 0.12 * glow)
	_cloud.show_at(age, s, game.outside)
	# Blinding if you look at it, and still white if you do not.
	var view: Camera3D = game.get_viewport().get_camera_3d()
	var facing := 0.0
	if view:
		facing = clampf((-view.global_basis.z).dot((game.outside.basis * to).normalized()) * 0.5 + 0.5, 0.0, 1.0)
	_white.color.a = clampf(lerpf(0.55, 1.35, facing * facing) * exp(-age * lerpf(2.6, 1.1, facing)) * minf(near, 1.2), 0.0, 1.0)
	_white.visible = _white.color.a > 0.004


func _strike(echo: bool) -> void:
	var far := _away(echo)
	var psi := pressure(far, kilotons) * (0.55 if echo else 1.0)
	var g := psi * PER_PSI
	if not echo:
		felt_at = far
		felt_g = g
	var s: FlightState = game.flight.shown
	_rumble = maxf(_rumble, clampf(g * 1.1, 1.5, 6.0))
	game.combat.shake = 1.0
	game.combat._play_at(GunSound.shock(), (s.basis().inverse() * Vector3(x - s.x, up - s.altitude, z - s.z)).normalized() * 6.0, clampf(4.0 + 4.0 * log(g / 2.5), -4.0, 9.0), 30.0)
	if game._hud:
		game._hud.notice("The echo from the ground" if echo else "The shock wave! %s from the burst" % Mission.miles(far))
	var side := signf((s.basis().inverse() * Vector3(x - s.x, 0.0, z - s.z)).x)
	game.flight.heave(minf(g * 1.7, 14.0), -side * minf(g * 0.045, 0.5), minf(g * 0.012, 0.12))
	if Net.is_host():
		_break(psi)


## What it does to the plane, the crew and whoever flies nearby.
func _break(psi: float) -> void:
	var c: Combat = game.combat
	for f: Fighter in c.fighters.values():
		if psi > 0.5 and f.phase != Fighter.DOWN:
			f.shoot_down()
	var harm := clampf((psi - BREAKS) / (TEARS_APART - BREAKS), 0.0, 1.0)
	if harm <= 0.0:
		return
	for i in 3:
		c.damage.torn[i] = minf(c.damage.torn[i] + harm * randf_range(0.55, 1.0), 1.0)
	for i in 2:
		c.damage.leaks[i] = minf(c.damage.leaks[i] + harm * randf_range(0.0, 0.9), 1.0)
	for i in 4:
		c._hurt("engine%d" % i, harm * randf_range(0.35, 1.2) if harm < 1.0 else 1.0)
	c.hits_taken += roundi(harm * 30.0)
	for id: int in game.wounds.living():
		if harm >= 1.0:
			game.wounds.wound(id, 1000.0)
		elif randf() < harm:
			game.wounds.wound(id, harm * randf_range(20.0, 75.0))


## Ruins what stands on the works, if it went off near them.
func wreck(harm: PackedFloat32Array) -> void:
	for i in Land.WORKS.size():
		var w: Array = Land.WORKS[i]
		var far := Vector3(Land.TARGET.x + w[0] - x, up, Land.TARGET.y + w[1] - z).length()
		harm[i] = maxf(harm[i], clampf(pressure(far, kilotons) / FLATTENS, 0.0, 1.0) if far < 9000.0 else 0.0)
