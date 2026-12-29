extends Node
## Ties everything together: who is aboard, who is flying, and all messages.
##
## The host decides who gets which seat. The pilot's own PC flies the plane, so
## steering responds instantly however slow the connection is.

const SEND_EVERY := 1.0 / 30.0
const SEAT_REACH := 1.1

var flight := Flight.new()
var hull: Hull
var outside := OutsideWorld.new()
var combat := Combat.new()
var roster: Dictionary = {}     # id -> name
var crew: Dictionary = {}       # id -> CrewMember
var seats: Dictionary = {}      # station -> id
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
	# Tests are silent. Normal play is not.
	for test: String in ["mute", "bot", "shots", "snap", "motion", "keys", "battle", "report"]:
		if Args.has(test):
			AudioServer.set_bus_mute(0, true)
	add_child(flight)
	add_child(outside)
	_use_plane(Args.text("plane", "b29"))
	combat.name = "Combat"
	combat.game = self
	combat.coming = Args.number("fighters", 1.0) > 0.0
	add_child(combat)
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
	if Args.has("battle"):
		var battle: Node = load("res://tests/battle.gd").new()
		battle.game = self
		add_child(battle)
	if Args.has("keys"):
		var key_test: Node = load("res://tests/keys.gd").new()
		key_test.game = self
		add_child(key_test)
	if Args.has("motion"):
		var motion: Node = load("res://tests/motion.gd").new()
		motion.game = self
		add_child(motion)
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
		_apply_seats({}, 1)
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
		if not bot and not Args.has("shots") and not Args.has("bot") and not Args.has("motion"):
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		_hud.notice("Mouse to look, WASD to walk, E to sit down or climb")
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
	combat.reset()
	seats = {}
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
	_give_seat(id, "")


@rpc("any_peer", "reliable")
func hello(player: String) -> void:
	var sender := multiplayer.get_remote_sender_id()
	Net.receive(true, func() -> void:
		if not Net.is_host() or not sender in multiplayer.get_peers():
			return
		roster[sender] = player.strip_edges().left(16)
		welcome.rpc_id(sender, flight.shown.pack(), seats, flight.epoch, hull.title, combat.kills)
		roster_changed.rpc(roster))


@rpc("authority", "reliable")
func welcome(state: PackedFloat64Array, taken: Dictionary, epoch: int, plane: String, kills: Dictionary) -> void:
	Net.receive(true, func() -> void:
		if plane != hull.title:
			_use_plane(plane)
		flight.begin(FlightState.unpack(state))
		combat.kills = kills
		_board()
		_apply_seats(taken, epoch))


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
			member.setup(id, roster[id], id == Net.my_id(), hull)
			add_child(member)
			crew[id] = member
			if _hud and id != Net.my_id():
				_hud.notice("%s is aboard" % roster[id])
	_refresh_seats()


# --- seats -----------------------------------------------------------------

## Asks the host for a seat. An empty name means getting up.
@rpc("any_peer", "call_local", "reliable")
func ask_for_seat(station: String) -> void:
	var sender := multiplayer.get_remote_sender_id()
	Net.receive(true, func() -> void:
		if not Net.is_host() or not roster.has(sender):
			return
		if station == "" or (hull.stations.has(station) and not seats.has(station)):
			_give_seat(sender, station))


func _give_seat(id: int, station: String) -> void:
	var now := seats.duplicate()
	for key: String in seats:
		if seats[key] == id:
			now.erase(key)
	if station != "":
		now[station] = id
	if now == seats:
		return
	# The number goes up only when someone else takes over the flying.
	var changed: bool = now.get("pilot", 0) != pilot_id
	seats_changed.rpc(now, flight.epoch + (1 if changed else 0))


@rpc("authority", "call_local", "reliable")
func seats_changed(taken: Dictionary, epoch: int) -> void:
	if Net.is_host():
		_apply_seats(taken, epoch)
	else:
		Net.receive(true, func() -> void: _apply_seats(taken, epoch))


func _apply_seats(taken: Dictionary, epoch: int) -> void:
	seats = taken
	pilot_id = seats.get("pilot", 0)
	if epoch != flight.epoch:
		flight.set_control(flying_id() == Net.my_id(), epoch)
	_refresh_seats()


func _refresh_seats() -> void:
	for id: int in crew:
		var station: Variant = seats.find_key(id)
		crew[id].set_station(station if station != null else "")


func _use_plane(which: String) -> void:
	if hull:
		remove_child(hull)
		hull.queue_free()
	hull = Hull.make(which)
	add_child(hull)
	# People can come aboard before the host says which plane it is.
	for member: CrewMember in crew.values():
		member.hull = hull
		member.place(hull.spawn)
	flight.engine_places.clear()
	for hub: Array in hull.shape().engines:
		flight.engine_places.append(hub[0])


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
		if sender == flying_id() and data.size() == FlightState.SIZE:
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
	combat.update(delta)
	flight.engines = combat.engines
	if _sound:
		_sound.follow(flight.shown, combat.engines)
	var mine := me()
	if camera_taken:
		combat.draw_from(_camera.position)
		return
	if mine:
		var view := mine.eye_transform()
		# Engine vibration. Small enough to feel rather than see.
		var t := Net.now()
		view.origin += Vector3(sin(t * 47.0), sin(t * 59.0 + 1.0), 0.0) * 0.0007
		var jolt := combat.shake * combat.shake
		view.origin += Vector3(sin(t * 83.0), sin(t * 97.0 + 2.0), 0.0) * 0.008 * jolt
		view.basis *= Basis.from_euler(Vector3(sin(t * 71.0), sin(t * 89.0), sin(t * 63.0)) * 0.006 * jolt)
		if mine.firing and not combat.blocked:
			view.origin += Vector3(sin(t * 160.0), sin(t * 137.0), 0.0) * 0.0011
		_camera.transform = view
		_camera.fov = lerpf(_camera.fov, 30.0 if _zooming(mine) else 74.0, 1.0 - exp(-delta * 12.0))
		_update_hud(mine)
	elif not _aboard:
		_menu_time += delta
		_camera.fov = 48.0
		var angle := 2.45 + sin(_menu_time * 0.05) * 0.35
		var far := hull.menu_distance
		var at := Vector3(sin(angle) * far, far * 0.15, cos(angle) * far)
		_camera.transform = Transform3D(Basis.IDENTITY, at).looking_at(Vector3(2.0, 0.5, 1.0))
	combat.draw_from(_camera.position)


# --- input and display -----------------------------------------------------

func _key(code: Key) -> float:
	return 1.0 if Input.is_physical_key_pressed(code) else 0.0


## Gunners can lean in for a closer look.
func _zooming(mine: CrewMember) -> bool:
	return mine.seated and hull.stations[mine.station].has("turrets") \
		and (Args.has("zoom") if bot else Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT))


func _read_controls(mine: CrewMember) -> void:
	var active := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or Args.has("keys")
	var right := (_key(KEY_D) - _key(KEY_A)) if active else 0.0
	var ahead := (_key(KEY_W) - _key(KEY_S)) if active else 0.0
	mine.firing = active and mine.seated and hull.stations[mine.station].has("turrets") \
		and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	if mine.station == "pilot":
		# Push forward to dive, pull back to climb, like the real wheel.
		flight.stick = Vector2(right, -ahead)
		flight.throttle_change = (_key(KEY_SHIFT) - _key(KEY_CTRL)) if active else 0.0
		mine.wish = Vector2.ZERO
	elif not mine.seated:
		mine.wish = Vector2(right, ahead)
		mine.hurrying = active and _key(KEY_SHIFT) > 0.0


## The closest seat within reach, or an empty name.
func near_seat(mine: CrewMember) -> String:
	var best := ""
	var closest := SEAT_REACH
	var at := mine.shown_position()
	for station: String in hull.stations:
		var seat: Vector3 = hull.stations[station].seat
		var away := Vector2(at.x - seat.x, at.z - seat.z).length()
		if mine.crawling != hull.is_crawl(seat):
			continue      # on the other side of a wall
		if away < closest:
			closest = away
			best = station
	return best


func near_passage(mine: CrewMember) -> Dictionary:
	if not mine.crawling and not mine.seated:
		for passage in hull.passages:
			var at := mine.shown_position()
			if Vector2(at.x - passage.near.x, at.z - passage.near.z).length() < 0.55:
				return passage
	return {}


func use_passage(mine: CrewMember) -> bool:
	var passage := near_passage(mine)
	if passage.is_empty():
		return false
	mine.climb_to(passage.to)
	mine.look_yaw = passage.face
	return true


func _unhandled_input(event: InputEvent) -> void:
	var mine := me()
	if mine == null or bot:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var slow := 0.0022 * _camera.fov / 74.0
		mine.look_yaw -= event.screen_relative.x * slow
		mine.look_pitch -= event.screen_relative.y * slow
		mine.limit_look()
	elif event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_E:
				var seat := near_seat(mine)
				if mine.seated:
					ask_for_seat.rpc_id(1, "")
				elif seat != "":
					ask_for_seat.rpc_id(1, seat)
				else:
					use_passage(mine)
			KEY_F2:
				if Net.is_host():
					combat.coming = not combat.coming
					_hud.notice("More fighters will come" if combat.coming else "No more fighters will come")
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
		_hud.prompt("Your guns cannot point there" if combat.blocked else "")
	elif near_seat(mine) != "":
		var seat := near_seat(mine)
		var label: String = hull.stations[seat].label
		if seats.has(seat):
			_hud.prompt("%s is the %s" % [roster.get(seats[seat], "Someone"), label])
		else:
			_hud.prompt("E   Take the controls" if seat == "pilot" else "E   Sit as %s" % label)
	elif not near_passage(mine).is_empty():
		_hud.prompt("E   " + near_passage(mine).label)
	else:
		_hud.prompt("")
	if mine.station == "pilot":
		_hud.status("%d mph    %s ft    heading %03d    throttle %d%%\nW/S pitch   A/D bank   Shift/Ctrl throttle   E leave seat" % [
			roundi(s.speed * 2.237), _commas(roundi(s.altitude * 3.2808 / 10.0) * 10),
			roundi(rad_to_deg(s.heading)) % 360, roundi(s.throttle * 100.0)] + _engine_report())
	elif mine.seated:
		var help := "E leave seat"
		if hull.stations[mine.station].has("turrets"):
			help = "Hold a fighter in the middle of the sight   Left click fire   Right click look closer   E leave seat"
		elif mine.station == "engineer":
			help = "Your work brings damaged engines back   E leave seat"
		var report := _engine_report() if mine.station == "engineer" else _score()
		_hud.status("%s%s\n%s" % [(hull.stations[mine.station].label as String).capitalize(), report, help])
	else:
		_hud.status("")
	_hud.debug("%d fps   aboard: %d   flying: %s\nflown %.1f km   at %.1f, %.1f km\nfake lag %d ms, uneven %d ms, lost %d%%" % [
		Engine.get_frames_per_second(), crew.size(), roster.get(pilot_id, "nobody (holding course)"),
		flight.meters_flown / 1000.0, s.x / 1000.0, s.z / 1000.0,
		roundi(Net.lag_ms), roundi(Net.jitter_ms), roundi(Net.loss_percent)])


func _engine_report() -> String:
	var out := ""
	for i in 4:
		if combat.engines[i] < 0.995:
			var how := "out" if combat.engines[i] <= 0.0 else "%d%%" % ceili(combat.engines[i] * 100.0)
			out += "    engine %d %s" % [combat.engine_number(i), how]
	return out


func _score() -> String:
	var all := 0
	for id: int in combat.kills:
		all += combat.kills[id]
	return "    fighters shot down: %d" % all if all else ""


func _commas(value: int) -> String:
	var text := str(value)
	return text if text.length() < 4 else text.left(-3) + "," + text.right(3)
