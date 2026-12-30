class_name RadioSound
extends RefCounted
## What the radio operator hears, made in code: static, a voice too far off to
## understand, the whistle beside a station, a radar's buzz and the Morse tone.
## All of them loop.

const RATE := GunSound.RATE


## Makes them while the game loads, because each takes a moment.
static func prepare() -> void:
	hiss()
	voice()
	whistle()
	radar()
	tone()


static func hiss() -> AudioStreamWAV:
	return GunSound._once("radio_hiss", func() -> AudioStreamWAV:
		var random := RandomNumberGenerator.new()
		random.seed = 348
		var out := PackedFloat32Array()
		var low := 0.0
		var base := 0.0
		var crackle := 0.0
		for i in RATE * 2:
			var white := random.randf_range(-1.0, 1.0)
			low += (white - low) * 0.45
			base += (low - base) * 0.05
			if random.randf() < 0.0006:
				crackle = random.randf_range(-2.4, 2.4)
			crackle *= 0.93
			out.append((low - base) * (0.9 + 0.25 * sin(TAU * i / (RATE * 2.0) * 3.0)) + crackle)
		return GunSound._wav(out, true))


## Somebody giving orders, quickly, over a poor microphone. No language, only its sound.
static func voice() -> AudioStreamWAV:
	return GunSound._once("radio_voice", func() -> AudioStreamWAV:
		var random := RandomNumberGenerator.new()
		random.seed = 1945
		const VOWELS := [Vector2(730, 1090), Vector2(300, 2240), Vector2(320, 900), Vector2(530, 1840), Vector2(500, 950)]
		var count := int(RATE * 4.2)
		var out := PackedFloat32Array()
		out.resize(count)
		var at := int(RATE * 0.1)
		var spoken := 0
		while at < count - RATE / 3:
			var vowel: Vector2 = VOWELS[random.randi() % VOWELS.size()]
			var long := int(RATE * random.randf_range(0.085, 0.17))
			var pitch := random.randf_range(135.0, 185.0) * (1.0 - 0.02 * (spoken % 7))
			var y := [0.0, 0.0, 0.0, 0.0]
			var phase := 0.0
			var hard := random.randf() < 0.6
			for i in long:
				var t := float(i) / long
				phase += pitch * (1.0 + 0.10 * sin(t * PI)) / RATE
				var pulse := 1.0 - 2.0 * fposmod(phase, 1.0) + random.randf_range(-0.12, 0.12)
				# Two resonances make a vowel.
				var v := 0.0
				for k in 2:
					var f: float = vowel.x if k == 0 else vowel.y
					var r := 0.965
					var next: float = pulse * 0.05 + 2.0 * r * cos(TAU * f / RATE) * y[k * 2] - r * r * y[k * 2 + 1]
					y[k * 2 + 1] = y[k * 2]
					y[k * 2] = next
					v += next * (1.0 if k == 0 else 0.8)
				if hard and t < 0.22:
					v = v * 0.2 + random.randf_range(-0.5, 0.5) * (1.0 - t / 0.22)
				out[at + i] += v * sin(minf(t * 5.0, minf((1.0 - t) * 5.0, 1.0)) * PI * 0.5)
			at += long + int(RATE * random.randf_range(0.004, 0.03))
			spoken += 1
			if spoken % (5 + random.randi() % 5) == 0:
				at += int(RATE * random.randf_range(0.12, 0.38))
		# Through a radio: nothing deep, and squashed.
		var low := 0.0
		for i in count:
			low += (out[i] - low) * 0.09
			out[i] = tanh((out[i] - low) * 2.6) * 0.8
		return GunSound._wav(out, true))


static func whistle() -> AudioStreamWAV:
	return GunSound._once("radio_whistle", func() -> AudioStreamWAV:
		var out := PackedFloat32Array()
		for i in RATE:
			out.append(sin(TAU * 1150.0 * i / RATE + 3.0 * sin(TAU * i / RATE)) * 0.8)
		return GunSound._wav(out, true))


## Pulses, many a second, so it buzzes.
static func radar() -> AudioStreamWAV:
	return GunSound._once("radio_radar", func() -> AudioStreamWAV:
		var out := PackedFloat32Array()
		for i in RATE:
			var phase := fposmod(100.0 * i / RATE, 1.0)
			var v := (1.0 if phase < 0.16 else -0.19) + 0.35 * sin(TAU * 200.0 * i / RATE) + 0.2 * sin(TAU * 800.0 * i / RATE)
			out.append(v * (0.75 + 0.25 * sin(TAU * 2.0 * i / RATE)))
		return GunSound._wav(out, true))


static func tone() -> AudioStreamWAV:
	return GunSound._once("radio_tone", func() -> AudioStreamWAV:
		var out := PackedFloat32Array()
		for i in RATE / 10:
			out.append(sin(TAU * 700.0 * i / RATE))
		return GunSound._wav(out, true))
