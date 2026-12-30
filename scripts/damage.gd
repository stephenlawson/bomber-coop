class_name Damage
extends RefCounted
## What is broken on the bomber besides its engines: the wings, the tail and the
## fuel tanks. The host works it out. Everyone else is told.

const SURFACES := ["left wing", "right wing", "tail"]
const ENDURANCE := 1300.0        # seconds the full tanks last at full power
const DRAINS := 210.0            # seconds until the worst leak has emptied a full tank
const SEALS := 0.5               # a self-sealing tank closes smaller leaks than this by itself
const TANK := Vector2(1.6, 8.0)  # the fuel sits this far out in each wing

var torn := PackedFloat32Array([0, 0, 0])   # SURFACES, 0 whole to 1 in shreds
var fuel := PackedFloat32Array([1, 1])      # left and right tank, 1 is full
var leaks := PackedFloat32Array([0, 0])     # how badly each one leaks


func reset() -> void:
	torn.fill(0.0)
	start_fuel()
	leaks.fill(0.0)


## Something went through a wing or the tail. much: 1 would ruin it at once.
func tear(part: String, place: Vector3, much: float) -> void:
	var i := SURFACES.find(part)
	if part == "wing":
		i = 0 if place.x < 0.0 else 1
	if i < 0:
		return
	torn[i] = minf(torn[i] + much, 1.0)
	# Most of what comes through a tank only leaves a hole that seals.
	if i < 2 and absf(place.x) > TANK.x and absf(place.x) < TANK.y and randf() < 0.5:
		leaks[i] = minf(leaks[i] + minf(much * 14.0, 0.2), 1.0)


## The high mission starts half way through a long flight.
func start_fuel() -> void:
	fuel.fill(0.6 if Mission.high else 1.0)


## Uses up fuel. sides: which tank feeds each engine, 0 or 1. tended: someone
## looks after the tanks.
func burn(delta: float, throttle: float, engines: PackedFloat32Array, sides: PackedInt32Array, tended: bool) -> void:
	for i in engines.size():
		if engines[i] <= 0.0:
			continue
		var from := sides[i] if fuel[sides[i]] > 0.0 else 1 - sides[i]      # a dry tank's engines drink from the other
		fuel[from] = maxf(fuel[from] - delta * (0.2 + 0.8 * throttle) / ENDURANCE * 2.0 / engines.size(), 0.0)
	for k in 2:
		fuel[k] = maxf(fuel[k] - delta * leaks[k] / DRAINS, 0.0)
		if leaks[k] < SEALS:
			leaks[k] = maxf(leaks[k] - delta * 0.004, 0.0)
		if tended:
			leaks[k] = maxf(leaks[k] - delta * 0.005, 0.0)


func dry() -> bool:
	return fuel[0] + fuel[1] <= 0.0


## How much of both tanks together is left.
func left() -> float:
	return (fuel[0] + fuel[1]) * 0.5


func worst() -> float:
	return maxf(torn[0], maxf(torn[1], torn[2]))


func pack() -> PackedFloat32Array:
	return torn + fuel + leaks


func unpack(data: PackedFloat32Array) -> void:
	torn = data.slice(0, 3)
	fuel = data.slice(3, 5)
	leaks = data.slice(5, 7)


## For the pilot, and whoever looks after the engines.
func gauges(with_fuel: bool) -> String:
	var out := ""
	for i in 3:
		if torn[i] >= 0.05:
			out += "    %s %d%%" % [SURFACES[i], roundi(100.0 - torn[i] * 100.0)]
	if with_fuel:
		out += "    fuel %d%%" % ceili(left() * 100.0)
		for k in 2:
			if fuel[k] <= 0.0:
				out += ", %s tank dry" % ["left", "right"][k]
			elif leaks[k] > 0.08:
				out += ", %s tank leaking" % ["left", "right"][k]
	return out
