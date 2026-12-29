class_name FireSound
extends RefCounted
## A crackling fire and the hiss of an extinguisher, made in code like GunSound.

const RATE := 22050


static func prepare() -> void:
	crackle()
	hiss()


## A low roar with snaps and pops in it.
static func crackle() -> AudioStreamWAV:
	return GunSound._once("fire", func() -> AudioStreamWAV:
		var dice := RandomNumberGenerator.new()
		dice.seed = 451
		var count := RATE * 4
		var roar := _noise(dice, count, 0.030, 0.012)
		var out := PackedFloat32Array()
		out.resize(count)
		for i in count:
			var t := float(i) / count
			out[i] = roar[i] * 2.6 * (0.75 + 0.25 * sin(TAU * 7.0 * t) * sin(TAU * 11.0 * t))
		for pop in 95:
			# Most are small ticks, a few are loud snaps.
			var from := dice.randi() % count
			var loud := pow(dice.randf(), 3.0) * 1.1 + 0.06
			var fades := dice.randf_range(120.0, 700.0)
			var tone := dice.randf_range(700.0, 3200.0)
			for i in int(RATE * 0.03):
				var t := float(i) / RATE
				out[(from + i) % count] += (dice.randf_range(-1.0, 1.0) * 0.7 + sin(TAU * tone * t) * 0.5) * loud * exp(-t * fades)
		return GunSound._wav(out, true))


static func hiss() -> AudioStreamWAV:
	return GunSound._once("hiss", func() -> AudioStreamWAV:
		var dice := RandomNumberGenerator.new()
		dice.seed = 19
		var count := RATE * 2
		var high := _noise(dice, count, 0.62, 0.10)
		var low := _noise(dice, count, 0.10, 0.02)
		var out := PackedFloat32Array()
		out.resize(count)
		for i in count:
			var t := float(i) / count
			out[i] = high[i] * (0.42 + 0.05 * sin(TAU * 26.0 * t) + 0.04 * sin(TAU * 46.0 * t)) + low[i] * 0.55
		return GunSound._wav(out, true))


## Noise between two pitches that joins up with itself at the ends.
static func _noise(dice: RandomNumberGenerator, count: int, bright: float, deep: float) -> PackedFloat32Array:
	var fade := RATE / 4
	var raw := PackedFloat32Array()
	raw.resize(count + fade)
	var a := 0.0
	var b := 0.0
	for i in count + fade:
		a += (dice.randf_range(-1.0, 1.0) - a) * bright
		b += (a - b) * deep
		raw[i] = a - b
	for i in fade:
		var w := float(i) / fade
		raw[i] = raw[i] * sqrt(w) + raw[count + i] * sqrt(1.0 - w)
	raw.resize(count)
	return raw
