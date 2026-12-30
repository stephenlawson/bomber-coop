class_name EngineSound
extends AudioStreamPlayer
## Four slightly out-of-tune radial engines, wind and rattle, made in code.

const RATE := 22050
const SECONDS := 4


func _ready() -> void:
	bus = "Engines"
	stream = _make_loop()
	volume_db = -13.0
	play()


func follow(s: FlightState, engines: PackedFloat32Array) -> void:
	var running := 0
	for health in engines:
		running += 1 if health > 0.0 else 0
	volume_db = lerpf(volume_db, -13.0 - (4 - running) * 1.6 if running > 0 else -45.0, 0.03)
	pitch_scale = lerpf(pitch_scale, 0.86 + 0.26 * s.throttle, 0.02)


func _make_loop() -> AudioStreamWAV:
	var count := RATE * SECONDS
	var data := PackedByteArray()
	data.resize(count * 2)
	var random := RandomNumberGenerator.new()
	random.seed = 17
	# Whole numbers of cycles in the loop, so there is no click at the join.
	var engines := [288, 291, 295, 299]
	var rumble := 0.0
	var hiss := 0.0
	var fade := RATE / 4
	var samples := PackedFloat32Array()
	samples.resize(count + fade)
	for i in count + fade:
		var t := float(i) / count
		var v := 0.0
		for cycles: int in engines:
			var phase := TAU * cycles * t
			v += sin(phase) * 0.30 + sin(phase * 2.0 + 0.6) * 0.20 + sin(phase * 3.0) * 0.11 + sin(phase * 0.5) * 0.17
			v += sin(phase * 5.0 + 1.0) * 0.045
		var white := random.randf_range(-1.0, 1.0)
		rumble += (white - rumble) * 0.018
		hiss += (white - hiss) * 0.22
		samples[i] = v * 0.21 + rumble * 1.5 + hiss * 0.085
	for i in count:
		var v := samples[i]
		if i < fade:
			var w := float(i) / fade
			v = samples[i] * w + samples[count + i] * (1.0 - w)
		data.encode_s16(i * 2, int(clampf(tanh(v * 1.1), -1.0, 1.0) * 30000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = data
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = count
	return wav
