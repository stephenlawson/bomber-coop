extends Node
## Ties everything together: who is aboard, who is flying, and all messages.
##
## The host decides who is in the pilot's seat. The pilot's own PC flies the
## plane, so steering responds instantly however slow the connection is.

const SEND_EVERY := 1.0 / 30.0
const SEAT_REACH := 1.1

var flight := Flight.new()
var hull := Hull.new()
var outside := OutsideWorld.new()
var roster: Dictionary = {}     # id -> name
var crew: Dictionary = {}       # id -> CrewMember
var pilot_id := 0               # 0 means nobody, so the host's PC holds course
var bot: Bot
var camera_taken := false       # set by the screenshot test

var _camera := Camera3D.new()
var _menu: Menu
var _hud: Hud
var _sound: EngineSound
var _my_name := "Airman"
var _send_timer := 0.0
var _menu_time := 0.0
var _aboard := false


func _ready() -> void:
	FlightModel.distance_scale = Args.number("warp", 1.0)
	SnapshotBuffer.smoothing = not Args.has("no-smoothing")
	add_child(flight)
	add_child(outside)
	add_child(hull)
	_camera.near = 0.05
	_camera.far = 160000.0
	_camera.fov = 74.0
	add_child(_camera)
	var start := FlightState.new()
	start.x = Args.number("start-km") * 1000.0
	flight.begin(start)

	Net.started.connect(_on_started)
	Net.failed.connect(_on_failed)
	Net.ended.connect(_on_ended)
	Net.peer_left.connect(_on_peer_left)

	if DisplayServer.get_name() == "headless":
		Engine.max_fps = 120
	else:
		_sound = EngineSound.new()
		add_child(_sound)
	_my_name = Args.text("name", "Airman")
	if Args.has("host"):
		Net.host(int(Args.number("port", Net.DEFAULT_PORT)))
	elif Args.has("join"):
		Net.join(Args.text("join"), int(Args.number("port", Net.DEFAULT_PORT)))
	elif Args.has("solo"):
		_on_started()
	else:
		_open_menu()
	if Args.has("report"):
		var probe: Node = load("res://tests/probe.gd").new()
		probe.game = self
		add_child(probe)
	if Args.has("keys"):
		var key_test: Node = load("res://tests/keys.gd").new()
		key_test.game = self
		add_child(key_test)
	if Args.has("shots") or Args.has("snap"):
		var camera_test: Node = load("res://tests/shots.gd").new()
		camera_test.game = self
		add_child(camera_test)


# --- joining and leaving ---------------------------------------------------

func _open_menu(message := "") -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_menu = Menu.new()
	add_child(_menu)
	_menu.say(message)
	_menu.host_pressed.connect(func(player: String) -> void:
		_my_name = player
		Net.host())
	_menu.join_pressed.connect(func(player: String, address: String) -> void:
		_my_name = player
		_menu.say("Connecting...", true)
		Net.join(address))
	_menu.solo_pressed.connect(func(player: String) -> void:
		_my_name = player
		_on_started())


func _on_started() -> void:
	if Net.is_host():
		roster = {Net.my_id(): _my_name}
		_board()
		_apply_pilot(0, 1)
		_apply_roster(roster)
	else:
		hello.rpc_id(1, _my_name)


func _board() -> void:
	_aboard = true
	if _menu:
		_menu.queue_free()
		_menu = null
	if DisplayServer.get_name() != "headless":
		_hud = Hud.new()
		add_child(_hud)
		if not bot and not Args.has("shots") and not Args.has("bot"):
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		_hud.notice("Mouse to look, WASD to walk, E to use the pilot's seat")
	if Args.has("bot"):
		bot = Bot.new()
		bot.game = self
		add_child(bot)


func _on_failed(reason: String) -> void:
	if _menu:
		_menu.say(reason)
	else:
		push_error(reason)
		if DisplayServer.get_name() == "headless":
			get_tree().quit(2)
		else:
			_open_menu(reason)


func _on_ended(reason: String) -> void:
	if DisplayServer.get_name() == "headless":
		get_tree().quit(3)
		return
	_aboard = false
	for member: CrewMember in crew.values():
		member.queue_free()
	crew.clear()
	roster.clear()
	if _hud:
		_hud.queue_free()
		_hud = null
	pilot_id = 0
	flight.epoch = 0
	flight.flying = false
	flight.begin(FlightState.new())
	_open_menu(reason)


func _on_peer_left(id: int) -> void:
	if not Net.is_host() or not roster.has(id):
		return
	roster.erase(id)
	roster_changed.rpc(roster)
	if pilot_id == id:
		_give_seat(0)


@rpc("any_peer", "reliable")
func hello(player: String) -> void:
	var sender := multiplayer.get_remote_sender_id()
	Net.receive(true, func() -> void:
		if not Net.is_host() or not sender in multiplayer.get_peers():
			return
		roster[sender] = player.strip_edges().left(16)
		welcome.rpc_id(sender, flight.shown.pack(), pilot_id, flight.epoch)
		roster_changed.rpc(roster))


@rpc("authority", "reliable")
func welcome(state: PackedFloat64Array, pilot: int, epoch: int) -> void:
	Net.receive(true, func() -> void:
		flight.begin(FlightState.unpack(state))
		_board()
		_apply_pilot(pilot, epoch))


@rpc("authority", "call_local", "reliable")
func roster_changed(new_roster: Dictionary) -> void:
	if Net.is_host():
		_apply_roster(new_roster)
	else:
		Net.receive(true, func() -> void: _apply_roster(new_roster))


func _apply_roster(new_roster: Dictionary) -> void:
	roster = new_roster
	for id: int in crew.keys():
		if not roster.has(id):
			if _hud:
				_hud.notice("Someone left the plane")
			crew[id].queue_free()
			crew.erase(id)
	for id: int in roster:
		if not crew.has(id):
			var member := CrewMember.new()
			member.setup(id, roster[id], id == Net.my_id())
			add_child(member)
			crew[id] = member
			if _hud and id != Net.my_id():
				_hud.notice("%s is aboard" % roster[id])
	_refresh_seats()


# --- the pilot's seat ------------------------------------------------------

@rpc("any_peer", "call_local", "reliable")
func ask_for_controls(want: bool) -> void:
	var sender := multiplayer.get_remote_sender_id()
	Net.receive(true, func() -> void:
		if not Net.is_host() or not roster.has(sender):
			return
		if want and pilot_id == 0:
			_give_seat(sender)
		elif not want and pilot_id == sender:
			_give_seat(0))


func _give_seat(id: int) -> void:
	pilot_changed.rpc(id, flight.epoch + 1)


@rpc("authority", "call_local", "reliable")
func pilot_changed(id: int, epoch: int) -> void:
	if Net.is_host():
		_apply_pilot(id, epoch)
	else:
		Net.receive(true, func() -> void: _apply_pilot(id, epoch))


func _apply_pilot(id: int, epoch: int) -> void:
	pilot_id = id
	flight.set_control(flying_id() == Net.my_id(), epoch)
	_refresh_seats()


func _refresh_seats() -> void:
	for id: int in crew:
		crew[id].set_seated(id == pilot_id)


## Whose PC is moving the plane right now.
func flying_id() -> int:
	return pilot_id if pilot_id != 0 else 1


# --- updates ---------------------------------------------------------------

func send_flight(data: PackedFloat64Array, sent_at: float, epoch: int) -> void:
	flight_update.rpc(data, sent_at, epoch)


@rpc("any_peer", "unreliable")
func flight_update(data: PackedFloat64Array, sent_at: float, epoch: int) -> void:
	var sender := multiplayer.get_remote_sender_id()
	Net.receive(false, func() -> void:
		if sender == flying_id() and data.size() == 10:
			flight.receive_update(data, sent_at, epoch))


@rpc("any_peer", "unreliable")
func crew_update(data: PackedFloat32Array, sent_at: float) -> void:
	var sender := multiplayer.get_remote_sender_id()
	Net.receive(false, func() -> void:
		if crew.has(sender):
			crew[sender].receive_update(data, sent_at))


func me() -> CrewMember:
	return crew.get(Net.my_id())


func _physics_process(delta: float) -> void:
	var mine := me()
	if mine == null:
		return
	if bot:
		bot.drive(mine, delta)
	else:
		_read_controls(mine)
	_send_timer += delta
	if _send_timer >= SEND_EVERY - 0.001 and Net.is_online():
		_send_timer = 0.0
		crew_update.rpc(mine.pack(), Net.now())


func _process(delta: float) -> void:
	flight.update_shown(delta)
	outside.show_from(flight.shown)
	hull.update_gauges(flight.shown)
	for member: CrewMember in crew.values():
		member.update_shown(delta)
	if _sound:
		_sound.follow(flight.shown)
	var mine := me()
	if camera_taken:
		return
	if mine:
		var view := mine.eye_transform()
		# Engine vibration. Small enough to feel rather than see.
		var t := Net.now()
		view.origin += Vector3(sin(t * 47.0), sin(t * 59.0 + 1.0), 0.0) * 0.0007
		_camera.transform = view
		_camera.fov = 74.0
		_update_hud(mine)
	elif not _aboard:
		_menu_time += delta
		_camera.fov = 48.0
		var angle := 2.45 + sin(_menu_time * 0.05) * 0.35
		var at := Vector3(sin(angle) * 23.0, 3.4, cos(angle) * 23.0)
		_camera.transform = Transform3D(Basis.IDENTITY, at).looking_at(Vector3(2.0, 0.5, 1.0))


# --- input and display -----------------------------------------------------

func _key(code: Key) -> float:
	return 1.0 if Input.is_physical_key_pressed(code) else 0.0


func _read_controls(mine: CrewMember) -> void:
	var active := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or Args.has("keys")
	var right := (_key(KEY_D) - _key(KEY_A)) if active else 0.0
	var ahead := (_key(KEY_W) - _key(KEY_S)) if active else 0.0
	if mine.seated:
		# Push forward to dive, pull back to climb, like the real wheel.
		flight.stick = Vector2(right, -ahead)
		flight.throttle_change = (_key(KEY_SHIFT) - _key(KEY_CTRL)) if active else 0.0
		mine.wish = Vector2.ZERO
	else:
		mine.wish = Vector2(right, ahead)
		mine.hurrying = active and _key(KEY_SHIFT) > 0.0


func near_pilot_seat(mine: CrewMember) -> bool:
	var at := mine.shown_position()
	return Vector2(at.x - Hull.PILOT_SEAT.x, at.z - Hull.PILOT_SEAT.z).length() < SEAT_REACH


func _unhandled_input(event: InputEvent) -> void:
	var mine := me()
	if mine == null or bot:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		mine.look_yaw -= event.screen_relative.x * 0.0022
		mine.look_pitch = clampf(mine.look_pitch - event.screen_relative.y * 0.0022, -1.45, 1.45)
		if mine.seated:
			mine.look_yaw = clampf(mine.look_yaw, -2.3, 2.3)
		else:
			mine.look_yaw = wrapf(mine.look_yaw, -PI, PI)
	elif event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_E:
				if mine.seated:
					ask_for_controls.rpc_id(1, false)
				elif near_pilot_seat(mine):
					ask_for_controls.rpc_id(1, true)
			KEY_F3:
				_hud.toggle_debug()
			KEY_ESCAPE:
				if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
					Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
				else:
					get_tree().quit()


func _update_hud(mine: CrewMember) -> void:
	if _hud == null:
		return
	var s := flight.shown
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and bot == null:
		_hud.prompt("Click to return.  Esc again to quit.")
	elif mine.seated:
		_hud.prompt("")
	elif near_pilot_seat(mine):
		_hud.prompt("E   Take the controls" if pilot_id == 0 else "%s is flying" % roster.get(pilot_id, "Someone"))
	else:
		_hud.prompt("")
	if mine.seated:
		_hud.status("%d mph    %s ft    heading %03d    throttle %d%%\nW/S pitch   A/D bank   Shift/Ctrl throttle   E leave seat" % [
			roundi(s.speed * 2.237), _commas(roundi(s.altitude * 3.2808 / 10.0) * 10),
			roundi(rad_to_deg(s.heading)) % 360, roundi(s.throttle * 100.0)])
	else:
		_hud.status("")
	_hud.debug("%d fps   aboard: %d   flying: %s\nflown %.1f km   at %.1f, %.1f km\nfake lag %d ms, uneven %d ms, lost %d%%" % [
		Engine.get_frames_per_second(), crew.size(), roster.get(pilot_id, "nobody (holding course)"),
		flight.meters_flown / 1000.0, s.x / 1000.0, s.z / 1000.0,
		roundi(Net.lag_ms), roundi(Net.jitter_ms), roundi(Net.loss_percent)])


func _commas(value: int) -> String:
	var text := str(value)
	return text if text.length() < 4 else text.left(-3) + "," + text.right(3)
