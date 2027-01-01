class_name GunSound
extends RefCounted
## Gunfire, bullet strikes and a passing fighter, made in code.

const RATE := 22050

static var _made: Dictionary = {}


## Making a sound takes long enough to freeze the picture for a moment, so all
## of them are made while the game loads.
static func prepare() -> void:
	turret()
	fighter_guns()
	cannon()
	fighter_engine()
	boom()
	shock()
	flak(true)
	flak(false)
	body()
	heart()
	pistol()
	for i in 3:
		click(i)
		glass(i)
	for i in 4:
		strike(i)
	wind()


## Two heavy machine guns heard through the skin of the plane.
static func turret() -> AudioStreamWAV:
	return _once("turret", func() -> AudioStreamWAV: return _burst(13.0, 13, 62.0, 0.16, 17))


## A fighter's guns, lighter and further off.
static func fighter_guns() -> AudioStreamWAV:
	return _once("guns", func() -> AudioStreamWAV: return _burst(17.0, 17, 95.0, 0.30, 5))


## Slow and heavy: two shells a second.
static func cannon() -> AudioStreamWAV:
	return _once("cannon", func() -> AudioStreamWAV: return _burst(2.0, 4, 52.0, 0.12, 9))


static func strike(which: int) -> AudioStreamWAV:
	return _once("strike%d" % which, func() -> AudioStreamWAV:
		# A crack, then the panel rings.
		var random := RandomNumberGenerator.new()
		random.seed = 40 + which
		var tones: Array[float] = []
		for k in 5:
			tones.append(random.randf_range(240.0, 2600.0))
		var out := PackedFloat32Array()
		var low := 0.0
		for i in int(RATE * 0.42):
			var t := float(i) / RATE
			var white := random.randf_range(-1.0, 1.0)
			low += (white - low) * 0.25
			var v := white * exp(-t * 160.0) * 0.8 + low * exp(-t * 30.0) * 0.9 + sin(TAU * 74.0 * t) * exp(-t * 22.0) * 0.6
			for k in tones.size():
				v += sin(TAU * tones[k] * t) * exp(-t * (14.0 + k * 9.0)) * 0.13
			out.append(v)
		return _wav(out, false))


## A round through glass: a sharp crack, then bits of it falling.
static func glass(which: int) -> AudioStreamWAV:
	return _once("glass%d" % which, func() -> AudioStreamWAV:
		var random := RandomNumberGenerator.new()
		random.seed = 70 + which
		var bits: Array = []           # when, how high, how loud, how long
		for k in 26:
			var late := pow(random.randf(), 1.7) * 0.42
			bits.append([late, random.randf_range(2300.0, 7800.0), random.randf_range(0.04, 0.16) * (1.0 - late), random.randf_range(45.0, 130.0)])
		var out := PackedFloat32Array()
		var last := 0.0
		for i in int(RATE * 0.62):
			var t := float(i) / RATE
			var white := random.randf_range(-1.0, 1.0)
			var v := (white - last * 0.6) * (exp(-t * 95.0) * 0.8 + exp(-t * 19.0) * 0.07)
			last = white
			for bit: Array in bits:
				var past: float = t - bit[0]
				if past > 0.0:
					v += sin(TAU * bit[1] * past) * exp(-past * bit[3]) * bit[2]
			out.append(v)
		return _wav(out, false))


static func boom() -> AudioStreamWAV:
	return _once("boom", func() -> AudioStreamWAV:
		var random := RandomNumberGenerator.new()
		random.seed = 9
		var out := PackedFloat32Array()
		var low := 0.0
		var lower := 0.0
		for i in int(RATE * 1.6):
			var t := float(i) / RATE
			low += (random.randf_range(-1.0, 1.0) - low) * 0.10
			lower += (low - lower) * 0.06
			out.append((low * 1.2 * exp(-t * 7.0) + lower * 7.0 * exp(-t * 2.6)) * minf(1.0, t * 90.0))
		return _wav(out, false))


## The shock wave of an atomic bomb, felt through the whole plane: a slam, then a long roll.
static func shock() -> AudioStreamWAV:
	return _once("shock", func() -> AudioStreamWAV:
		var random := RandomNumberGenerator.new()
		random.seed = 6
		var out := PackedFloat32Array()
		var low := 0.0
		var lower := 0.0
		for i in int(RATE * 5.5):
			var t := float(i) / RATE
			var white := random.randf_range(-1.0, 1.0)
			low += (white - low) * 0.16
			lower += (low - lower) * 0.035
			var roll := 0.7 + 0.3 * sin(t * 7.3) * sin(t * 2.9 + 1.0)
			var v := low * 2.2 * exp(-t * 9.0) + sin(TAU * 31.0 * t * exp(-t * 0.35)) * 1.1 * exp(-t * 3.2) + lower * 13.0 * exp(-t * 0.95) * roll
			out.append(v * minf(1.0, t * 260.0) * minf(1.0, (5.5 - t) * 2.0))
		return _wav(out, false))


## A .45 in a metal tube: a hard crack, a heavy thump, and the cabin ringing after it.
static func pistol() -> AudioStreamWAV:
	return _once("pistol", func() -> AudioStreamWAV:
		var random := RandomNumberGenerator.new()
		random.seed = 45
		var out := PackedFloat32Array()
		var low := 0.0
		var lower := 0.0
		for i in int(RATE * 0.75):
			var t := float(i) / RATE
			var white := random.randf_range(-1.0, 1.0)
			low += (white - low) * 0.34
			lower += (low - lower) * 0.12
			var v := white * exp(-t * 210.0) * 1.9 + low * exp(-t * 48.0) * 2.4 + lower * exp(-t * 11.0) * 2.2
			v += sin(TAU * (150.0 - 260.0 * minf(t, 0.2)) * t) * exp(-t * 30.0) * 1.3
			for k in 3:
				v += sin(TAU * [412.0, 655.0, 1130.0][k] * t) * exp(-t * (13.0 + 6.0 * k)) * 0.07
			out.append(v * minf(1.0, t * 3000.0))
		return _wav(out, false))


## Small steel parts: 0 the hammer on nothing, 1 a magazine, 2 the slide.
static func click(which: int) -> AudioStreamWAV:
	return _once("click%d" % which, func() -> AudioStreamWAV:
		var random := RandomNumberGenerator.new()
		random.seed = 11 + which
		var out := PackedFloat32Array()
		var low := 0.0
		for i in int(RATE * 0.22):
			var t := float(i) / RATE
			var v := 0.0
			for k: int in [1, 2, 3][which]:
				var late: float = t - 0.055 * k
				if late > 0.0:
					low += (random.randf_range(-1.0, 1.0) - low) * 0.5
					v += low * exp(-late * 190.0) * 0.9 + sin(TAU * (2300.0 - 420.0 * which + 510.0 * k) * late) * exp(-late * 120.0) * 0.30 \
						+ sin(TAU * (310.0 - 60.0 * which) * late) * exp(-late * 80.0) * 0.45 * which
			out.append(v)
		return _wav(out, false))


## Something hits a person: a dull thud in thick clothing.
static func body() -> AudioStreamWAV:
	return _once("body", func() -> AudioStreamWAV:
		var random := RandomNumberGenerator.new()
		random.seed = 71
		var out := PackedFloat32Array()
		var low := 0.0
		for i in int(RATE * 0.30):
			var t := float(i) / RATE
			low += (random.randf_range(-1.0, 1.0) - low) * 0.10
			out.append((low * 2.4 * exp(-t * 34.0) + sin(TAU * (96.0 - 90.0 * t) * t) * exp(-t * 22.0) * 0.9) * minf(1.0, t * 700.0))
		return _wav(out, false))


## Two beats, felt more than heard.
static func heart() -> AudioStreamWAV:
	return _once("heart", func() -> AudioStreamWAV:
		var out := PackedFloat32Array()
		for i in int(RATE * 0.42):
			var t := float(i) / RATE
			var v := sin(TAU * 52.0 * t) * exp(-t * 26.0) * minf(1.0, t * 120.0)
			var late := maxf(t - 0.19, 0.0)
			out.append(v + sin(TAU * 60.0 * late) * exp(-late * 30.0) * minf(1.0, late * 120.0) * 0.7)
		return _wav(out, false))


## A shell bursting. Close by it cracks first, far away only the thump is left.
static func flak(near: bool) -> AudioStreamWAV:
	return _once("flak%s" % near, func() -> AudioStreamWAV:
		var random := RandomNumberGenerator.new()
		random.seed = 88
		var out := PackedFloat32Array()
		var low := 0.0
		var lower := 0.0
		for i in int(RATE * (1.3 if near else 0.9)):
			var t := float(i) / RATE
			var white := random.randf_range(-1.0, 1.0)
			low += (white - low) * 0.16
			lower += (low - lower) * 0.09
			var v := low * 1.1 * exp(-t * 15.0) + lower * 6.5 * exp(-t * 6.0) + sin(TAU * (58.0 - 20.0 * t) * t) * exp(-t * 9.0) * 0.7
			if near:
				v += white * exp(-t * 90.0) * 1.5
				# Splinters pattering on the skin.
				if t > 0.05 and random.randf() < 0.0035 * exp(-t * 3.0) * 4.0:
					low += random.randf_range(-3.0, 3.0)
			out.append(v * minf(1.0, t * 400.0))
		return _wav(out, false))


static func fighter_engine() -> AudioStreamWAV:
	return _once("engine", func() -> AudioStreamWAV:
		var random := RandomNumberGenerator.new()
		random.seed = 3
		var count := RATE * 2
		var out := PackedFloat32Array()
		for i in count:
			var phase := TAU * 208.0 * i / count      # whole cycles, so it loops cleanly
			var v := 0.0
			for k in range(1, 9):
				v += sin(phase * k + k * k * 0.7) / (0.6 + k * 0.55)
			v *= 0.8 + 0.2 * sin(phase * 0.5)
			out.append(v * 0.42)
		return _wav(out, true))


## Wind rushing through broken glass.
static func wind() -> AudioStreamWAV:
	return _once("wind", func() -> AudioStreamWAV:
		var random := RandomNumberGenerator.new()
		random.seed = 21
		var count := RATE * 3
		var fade := RATE / 2
		var raw := PackedFloat32Array()
		var low := 0.0
		var lower := 0.0
		for i in count + fade:
			var white := random.randf_range(-1.0, 1.0)
			var gust := 0.75 + 0.25 * sin(TAU * i / count * 4.0) * sin(TAU * i / count * 7.0 + 1.0)
			low += (white - low) * (0.10 + 0.10 * gust)
			lower += (low - lower) * 0.03
			raw.append((low - lower) * gust * 1.5)
		var out := PackedFloat32Array()
		for i in count:                # the end runs over into the start, so it loops cleanly
			var w := minf(float(i) / fade, 1.0)
			out.append(raw[i] if w >= 1.0 else raw[i] * sqrt(w) + raw[count + i] * sqrt(1.0 - w))
		return _wav(out, true))


static func _once(title: String, make: Callable) -> AudioStreamWAV:
	if not _made.has(title):
		_made[title] = make.call()
	return _made[title]


static func _burst(per_second: float, shots: int, thump: float, bright: float, start: int) -> AudioStreamWAV:
	var random := RandomNumberGenerator.new()
	random.seed = start
	var count := int(RATE * shots / per_second)
	var out := PackedFloat32Array()
	out.resize(count)
	for s in shots:
		# Uneven timing and strength, or it sounds like a machine.
		var from := int((s + random.randf_range(-0.10, 0.10)) / per_second * RATE)
		var loud := random.randf_range(0.8, 1.1)
		var low := 0.0
		for i in int(RATE * 0.22):
			var t := float(i) / RATE
			low += (random.randf_range(-1.0, 1.0) - low) * bright
			var v := low * exp(-t * 34.0) * 1.5 + sin(TAU * thump * t * (1.0 - t)) * exp(-t * 26.0) * 0.95
			var spot := posmod(from + i, count)
			out[spot] += v * loud * minf(1.0, t * 700.0)
	return _wav(out, true)


static func _wav(samples: PackedFloat32Array, loops: bool) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(tanh(samples[i]) * 30000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = data
	if loops:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = samples.size()
	return wav
