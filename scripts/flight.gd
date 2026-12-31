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
var brake := 0.0
var mission: Mission
var meters_flown := 0.0
var engines := PackedFloat32Array()
var torn := Vector3.ZERO           # left wing, right wing, tail
var engine_places := PackedFloat32Array()   # how far right each one sits
var fighter_weight := 0.0          # and of a Goblin with its trapeze
var bomb_weight := 0.0             # pounds of bombs still aboard
var fuel := PackedFloat32Array([1, 1])      # left and right tank, 1 is full
var margin := 5.0                  # how fast it could climb at full power, meters per second. Less than 0: it has to come down
var light_margin := 5.0            # and without the bombs
var mass := 0.0                    # kilograms, right now

var _previous := FlightState.new()
var _current := FlightState.new()
var _buffer := SnapshotBuffer.new()
var _send_timer := 0.0
var _margin_in := 0.0
# Difference between what was on screen and what the new pilot reports. It
# fades out, so changing pilots never makes the world jump.
var _error := PackedFloat64Array([0, 0, 0, 0, 0, 0])
var _need_error := false
var _clock := 0.0           # when the current state happened


func begin(state: FlightState) -> void:
	mass = weigh()
	shown = state.copy()
	_previous = state.copy()
	_current = state.copy()
	_buffer.clear()
	_error.fill(0.0)
	_need_error = false


## Kilograms with what is aboard now.
func weigh() -> float:
	return FlightModel.mass(bomb_weight + fighter_weight, (fuel[0] + fuel[1]) * 0.5)


## The slowest it can fly now, in meters per second.
func stall() -> float:
	return FlightModel.stall(shown, mass, torn)


## How fast it could climb now, or how fast it has to go down. In meters per second.
func best_climb(bombs := true) -> float:
	return FlightModel.best_climb(shown.altitude, mass if bombs else mass - bomb_weight * FlightModel.POUND, engines, engine_places, torn)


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
		_clock = Net.now()
	elif not mine:
		_buffer.clear()
		_need_error = true
	flying = mine
	stick = Vector2.ZERO
	throttle_change = 0.0
	brake = 0.0


func receive_update(data: PackedFloat64Array, sent_at: float, from_epoch: int) -> void:
	if from_epoch != epoch or flying:
		return
	_buffer.push(sent_at, FlightState.unpack(data), Net.now())


## Raises or lowers the wheels. Not while standing on them.
func move_lever() -> void:
	if flying and _current.ground == FlightState.FLYING:
		_current.lever = 0.0 if _current.lever > 0.5 else 1.0


## A burst nearby shoves the plane. Only the PC that flies it does anything.
func buffet(roll: float, nose: float) -> void:
	if flying and _current.ground == FlightState.FLYING:
		_current.bank_rate += roll
		_current.pitch_rate += nose


## A shock wave from below throws it up. In meters per second and radians per second.
func heave(rise: float, roll: float, nose: float) -> void:
	if flying and _current.ground == FlightState.FLYING:
		_current.sink -= rise
		_current.bank_rate += roll
		_current.pitch_rate += nose


func _physics_process(delta: float) -> void:
	# Bombs leave one after the other, and the plane jumps up a little as they go.
	var was := mass
	mass = maxf(mass - 6000.0 * delta, weigh())
	_margin_in -= delta
	if _margin_in <= 0.0:
		_margin_in = 0.5
		margin = best_climb()
		light_margin = best_climb(false)
	if not flying:
		return
	# After a hiccup several steps run at once. Stamp them as evenly as they
	# were meant to be, or the plane would jump for everyone else.
	var time := Net.now()
	_clock = move_toward(clampf(_clock + delta, time - 0.3, time + 0.03), time, 0.05 * delta)
	_previous = _current.copy()
	var way := stick
	var held := brake
	var doors := 0.0
	if was > mass and _current.ground == FlightState.FLYING:
		_current.sink -= 16.0 * (was - mass) / was
	if mission:
		way.x = mission.steering(_current, stick.x)
		doors = mission.doors + get_parent().goblin.drag()
		if get_parent().pilot_id == 0 or get_parent().wounds.down(get_parent().pilot_id):
			held = 1.0          # parking brake
	FlightModel.step(_current, way, throttle_change, delta, engines, engine_places, held, doors, torn, mass,
		(fuel[1] - fuel[0]) * 0.5 * float(FlightModel.plane.fuel) * FlightModel.POUND / mass)
	_send_timer += delta
	if _send_timer >= SEND_EVERY - 0.001 and Net.is_online():
		_send_timer = 0.0
		get_parent().send_flight(_current.pack(), _clock, epoch)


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
