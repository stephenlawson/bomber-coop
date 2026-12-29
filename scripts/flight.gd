class_name Flight
extends Node
## The one bomber everybody shares.
##
## Exactly one PC flies it at a time: the pilot's, or the host's when the seat
## is empty. Everyone else plays back that PC's updates.

const SEND_EVERY := 1.0 / 30.0

## What to draw this frame.
var shown := FlightState.new()
## Goes up every time control changes hands, so stale updates are ignored.
var epoch := 0
var flying := false
var stick := Vector2.ZERO
var throttle_change := 0.0
var meters_flown := 0.0
var engines := PackedFloat32Array()
var engine_places := PackedFloat32Array()   # how far right each one sits

var _previous := FlightState.new()
var _current := FlightState.new()
var _buffer := SnapshotBuffer.new()
var _send_timer := 0.0
# Difference between what was on screen and what the new pilot reports. It
# fades out, so changing pilots never makes the world jump.
var _error := PackedFloat64Array([0, 0, 0, 0, 0, 0])
var _need_error := false


func begin(state: FlightState) -> void:
	shown = state.copy()
	_previous = state.copy()
	_current = state.copy()
	_buffer.clear()
	_error.fill(0.0)
	_need_error = false


func set_control(mine: bool, new_epoch: int) -> void:
	if new_epoch <= epoch:
		return
	epoch = new_epoch
	if mine and not flying:
		# Line the physics steps up with what is on screen, so the view keeps
		# moving through the frame where control changes hands.
		var tick := 1.0 / Engine.physics_ticks_per_second
		var part := Engine.get_physics_interpolation_fraction() * tick
		var ahead := get_process_delta_time()
		_previous = shown.copy()
		FlightModel.advance(_previous, ahead - part)
		_current = _previous.copy()
		FlightModel.advance(_current, tick)
	elif not mine:
		_buffer.clear()
		_need_error = true
	flying = mine
	stick = Vector2.ZERO
	throttle_change = 0.0


func receive_update(data: PackedFloat64Array, sent_at: float, from_epoch: int) -> void:
	if from_epoch != epoch or flying:
		return
	_buffer.push(sent_at, FlightState.unpack(data), Net.now())


func _physics_process(delta: float) -> void:
	if not flying:
		return
	_previous = _current.copy()
	FlightModel.step(_current, stick, throttle_change, delta, engines, engine_places)
	_send_timer += delta
	if _send_timer >= SEND_EVERY - 0.001 and Net.is_online():
		_send_timer = 0.0
		get_parent().send_flight(_current.pack(), Net.now(), epoch)


func update_shown(delta: float) -> void:
	var old_x := shown.x
	var old_z := shown.z
	if flying:
		shown = FlightState.blend(_previous, _current, Engine.get_physics_interpolation_fraction())
	else:
		_play_back(delta)
	meters_flown += sqrt((shown.x - old_x) ** 2 + (shown.z - old_z) ** 2)


func _play_back(delta: float) -> void:
	var s := _buffer.sample(Net.frame_time)
	if s.is_empty():
		# Nothing from the new pilot yet, so keep gliding.
		FlightModel.advance(shown, delta)
		return
	var target := FlightState.blend(s.a, s.b, s.weight)
	if s.guess != 0.0:
		FlightModel.advance(target, s.guess)
	if _need_error:
		_need_error = false
		FlightModel.advance(shown, delta)
		_error[0] = shown.x - target.x
		_error[1] = shown.z - target.z
		_error[2] = shown.altitude - target.altitude
		_error[3] = angle_difference(target.heading, shown.heading)
		_error[4] = shown.pitch - target.pitch
		_error[5] = shown.bank - target.bank
	var fade := exp(-delta / 0.6)
	for i in _error.size():
		_error[i] *= fade
	target.x += _error[0]
	target.z += _error[1]
	target.altitude += _error[2]
	target.heading += _error[3]
	target.pitch += _error[4]
	target.bank += _error[5]
	shown = target
