extends Node
## Ties everything together: who is aboard, who is flying, and all messages.
##
## The host decides who gets which seat. The pilot's own PC flies the plane, so
## steering responds instantly however slow the connection is.

const SEND_EVERY := 1.0 / 30.0
const SEAT_REACH := 1.1
const PASSAGE_REACH := 0.80
const HOW_TO_MOVE := "Mouse to look, WASD to walk. Look at a seat or doorway and press E.   C lists the crew   1 draws your pistol"

var flight := Flight.new()
var hull: Hull
var outside := OutsideWorld.new()
var combat := Combat.new()
var mission := Mission.new()
var flak := Flak.new()
var wounds := Wounds.new()
var fires := Fires.new()
var engine_fires := EngineFires.new()
var ammo := Ammo.new()
var bay_doors := BayDoors.new()
var goblin := Goblin.new()
var switches := TurretSwitches.new()
var radio := Radio.new()
var sight := BombSight.new()
var ai := CrewAI.new()
var spectator := Spectator.new()
var sidearm := Sidearm.new()
var roster: Dictionary = {}     # id -> name
var crew: Dictionary = {}       # id -> CrewMember
var seats: Dictionary = {}      # station -> id, below zero for the AI crew
var pilot_id := 0               # 0 means nobody, so the host's PC holds course
var bot: Bot
var camera_taken := false       # set by the screenshot test

var _camera := Camera3D.new()
var _menu: Menu
var _pause: PauseMenu
var way_in: WayIn             # only on the host
var _hud: Hud
var _papers := CanvasLayer.new()    # the chart and the typed sheets
var _chart: Chart
var _report: Report
var _report_open := false
var _list_open := Args.has("crew-list")         # the crew list, with who sits where
var _wants_mission := false
var _was_station := ""
var _ground_before := FlightState.FLYING
var _sound: EngineSound
var _my_name := "Airman"
var _send_timer := 0.0
var _menu_time := 0.0
var _aboard := false


func _ready() -> void:
	GunSound.prepare()
	if DisplayServer.get_name() != "headless":
		RadioSound.prepare()
		Mustang.prepare()
		NickModel.prepare()
	FlightModel.distance_scale = Args.number("warp", 1.0)
	SnapshotBuffer.smoothing = not Args.has("no-smoothing")
	# Tests are silent. Normal play is not, and neither is a film, which plays nothing aloud.
	for test: String in ["mute", "bot", "shots", "snap", "motion", "keys", "battle", "report", "ai-watch", "speed", "update-server"]:
		if Args.has(test) and not OS.has_feature("movie"):
			AudioServer.set_bus_mute(0, true)
	add_child(flight)
	add_child(outside)
	mission.name = "Mission"
	mission.game = self
	flight.mission = mission
	Mission.plan = Plans.named("high" if Args.has("high") else Args.text("plan", "works"))
	Mission.high = Plans.is_high(Mission.plan)
	Mission.kind = Bombs.named(Args.text("bombs", "500"))
	Goblin.wanted = Args.has("goblin")
	goblin.name = "Goblin"
	goblin.game = self
	add_child(goblin)
	_use_plane(Args.text("plane", "b29") if not Mission.high else "b29")
	add_child(mission)
	flak.name = "Flak"
	flak.game = self
	add_child(flak)
	wounds.name = "Wounds"
	wounds.game = self
	add_child(wounds)
	fires.name = "Fires"
	fires.game = self
	add_child(fires)
	engine_fires.name = "EngineFires"
	engine_fires.game = self
	add_child(engine_fires)
	ammo.name = "Ammo"
	ammo.game = self
	add_child(ammo)
	bay_doors.name = "BayDoors"
	bay_doors.game = self
	add_child(bay_doors)
	switches.name = "TurretSwitches"
	switches.game = self
	add_child(switches)
	radio.name = "Radio"
	radio.game = self
	add_child(radio)
	sidearm.name = "Sidearm"
	sidearm.game = self
	add_child(sidearm)
	sight.game = self
	add_child(sight)
	spectator.game = self
	add_child(spectator)
	add_child(_papers)
	Difficulty.pick(int(Args.number("level", 1.0)))
	combat.name = "Combat"
	combat.game = self
	combat.coming = Args.number("fighters", 1.0) > 0.0
	add_child(combat)
	ai.name = "CrewAI"
	ai.game = self
	add_child(ai)
	ai.on = Args.has("ai") or not (_under_test() or Args.has("report") or Args.has("no-ai") or Args.has("watch"))
	ai.skill = clampi(int(Args.number("ai", 1.0)), 0, 2) if Args.text("ai") != "" else 1
	_camera.near = 0.05
	_camera.far = 160000.0
	_camera.fov = Prefs.of("fov")
	add_child(_camera)
	# Shows at once, also while the flight waits.
	Prefs.changed.connect(func(key: String) -> void:
		if key == "fov" and get_tree().paused:
			_camera.fov = Prefs.of(key))
	flight.begin(_in_the_air())
	# Tests start in the air unless they ask for the mission.
	_wants_mission = Args.has("mission") or Mission.high or not (Args.has("free") or Args.has("bot") or Args.has("shots") \
		or Args.has("snap") or Args.has("motion") or Args.has("keys") or Args.has("battle") or Args.has("report") or Args.has("ai-watch") or Args.has("speed"))

	Net.started.connect(_on_started)
	Net.failed.connect(_on_failed)
	Net.ended.connect(_on_ended)
	Net.peer_left.connect(_on_peer_left)

	if DisplayServer.get_name() == "headless":
		Engine.max_fps = 120
	else:
		_sound = EngineSound.new()
		add_child(_sound)
	_my_name = Args.text("name", Prefs.of("player"))
	if Args.has("host"):
		var port := int(Args.number("port", Net.DEFAULT_PORT))
		if Net.host(port) and (Args.has("internet") or Args.has("way-in")):
			_find_way_in(Args.has("internet"), port)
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
	if Args.has("watch"):
		var watch: Node = load("res://tests/mission.gd").new()
		watch.game = self
		add_child(watch)
	if Args.has("ai-watch"):
		var ai_test: Node = load("res://tests/ai_crew.gd").new()
		ai_test.game = self
		add_child(ai_test)
	if Args.has("battle"):
		var battle: Node = load("res://tests/battle.gd").new()
		battle.game = self
		add_child(battle)
	if Args.has("keys"):
		var key_test: Node = load("res://tests/%s.gd" % (Args.text("keys") if Args.text("keys") in ["wounds", "blood", "inside", "fires", "engines", "deaths", "pistol", "hands", "impacts", "bombs", "bay", "radio", "nose_sight", "weight", "atom", "settings", "aims", "targets", "gunners", "glass", "update", "goblin", "ammo", "nick"] else "keys")).new()
		key_test.game = self
		add_child(key_test)
	if Args.has("crew"):
		var others: Node = load("res://tests/crew.gd").new()
		others.game = self
		add_child(others)
	if Args.has("motion"):
		var motion: Node = load("res://tests/motion.gd").new()
		motion.game = self
		add_child(motion)
	if Args.has("speed"):
		var speed: Node = load("res://tests/speed.gd").new()
		speed.game = self
		add_child(speed)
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
		Prefs.put("player", player)
		var internet := _menu.for_internet()
		_read_menu()
		if Net.host():
			_find_way_in(internet, Net.DEFAULT_PORT))
	_menu.plane_picked.connect(_use_plane)
	_menu.high_picked.connect(_pick_high)
	_menu.goblin_picked.connect(func(yes: bool) -> void:
		Goblin.wanted = yes
		mission.use_load(Mission.kind)
		_menu.show_bombs(hull.title))
	_menu.show_plane(hull.title)
	_menu.show_bombs(hull.title)
	_menu.join_pressed.connect(func(player: String, address: String) -> void:
		_my_name = player
		Prefs.put("player", player)
		_menu.say("Connecting...", true)
		Prefs.put("address", address)
		Net.join(address))
	_menu.solo_pressed.connect(func(player: String) -> void:
		_my_name = player
		Prefs.put("player", player)
		_read_menu()
		_on_started())


## Lists the addresses friends can use, and opens the router if the host wants that.
func _find_way_in(internet: bool, port: int) -> void:
	way_in = WayIn.new()
	add_child(way_in)
	way_in.done.connect(func(note: String) -> void:
		if _hud:
			_hud.notice(note)
		if Args.has("internet"):
			print(note, "\n", way_in.lines()))
	if internet:
		way_in.open(port)


## Only the B-29 can carry the bombs of the high mission.
func _pick_high(yes: bool) -> void:
	if yes:
		Mission.kind = Bombs.LITTLE_BOY
		if hull.title != "b29":
			_use_plane("b29")
			_menu.show_plane("b29")
	elif Bombs.atomic(Mission.kind):
		Mission.kind = Bombs.USUAL
	_menu.show_bombs(hull.title)


func _read_menu() -> void:
	_wants_mission = _menu.wants_mission()
	Mission.plan = maxi(_menu.plan(), 0)
	Mission.high = _menu.wants_high()
	ai.on = _menu.ai_skill() >= 0
	ai.skill = maxi(_menu.ai_skill(), 0)
	Difficulty.pick(_menu.difficulty())
	Ammo.limited = _menu.limited_ammo()
	ammo.clear()
	combat.reset()
	mission.use_load(_menu.bombs())


static func _in_the_air() -> FlightState:
	var start := FlightState.new()
	start.x = Args.number("start-km") * 1000.0
	return start


func _on_started() -> void:
	if Net.is_host():
		if _wants_mission:
			mission.begin(true)
			flight.begin(Mission.start_state())
		roster = {Net.my_id(): _my_name}
		_board()
		_apply_seats({}, 1)
		_apply_roster(roster)
		ai.begin()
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
		_chart = Chart.new()
		_chart.visible = false
		_report = Report.new()
		_report.visible = false
		radio.view = RadioSet.new()
		radio.view.visible = false
		for sheet: Control in [radio.view, _chart, _report]:
			sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
			_papers.add_child(sheet)
		if mission.on and (not _under_test() or Args.has("briefing")):
			_show_report(true)
		else:
			_hud.notice(HOW_TO_MOVE)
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
	_back_to_menu(reason)


## Your own choice, from the Esc menu. If you host, it ends for everyone.
func _leave() -> void:
	roster.clear()
	if Net.is_online():
		Net.leave()
	if way_in:
		way_in.queue_free()
		way_in = null
	_back_to_menu("")


func _back_to_menu(reason: String) -> void:
	_open_pause(false)
	_aboard = false
	for member: CrewMember in crew.values():
		member.queue_free()
	crew.clear()
	roster.clear()
	if _hud:
		_hud.queue_free()
		_hud = null
	for sheet in _papers.get_children():
		sheet.queue_free()
	_chart = null
	radio.view = null
	_report = null
	_report_open = false
	_list_open = false
	ai.clear()
	sight.set_open(false)
	combat.reset()
	mission.begin(false)
	seats = {}
	pilot_id = 0
	flight.epoch = 0
	flight.flying = false
	flight.begin(FlightState.new())
	_open_menu(reason)


func _on_peer_left(id: int) -> void:
	if not Net.is_host() or not roster.has(id):
		return
	var left: Variant = seats.find_key(id)
	roster.erase(id)
	roster_changed.rpc(roster)
	_give_seat(id, "")
	ai.rebalance(left if left != null else "")


@rpc("any_peer", "reliable")
func hello(player: String) -> void:
	var sender := multiplayer.get_remote_sender_id()
	Net.receive(true, func() -> void:
		if not Net.is_host() or not sender in multiplayer.get_peers():
			return
		roster[sender] = player.strip_edges().left(16)
		welcome.rpc_id(sender, flight.shown.pack(), seats, flight.epoch, hull.title, combat.kills, mission.pack(), wounds.pack(), combat.struck(), hull.glass.marks, fires.pack(), engine_fires.pack(), bay_doors.pack(), switches.pack(), radio.pack())
		goblin.catch_up.rpc_id(sender, goblin.pack())
		ammo.catch_up.rpc_id(sender, ammo.pack())
		roster_changed.rpc(roster)
		ai.rebalance())


@rpc("authority", "reliable")
func welcome(state: PackedFloat64Array, taken: Dictionary, epoch: int, plane: String, kills: Dictionary, mission_state: Array, hurt: Array, struck: PackedVector3Array, broken: Array, ablaze: Array, engines_ablaze: Array, ways: Array, first: Dictionary, air: Array) -> void:
	Net.receive(true, func() -> void:
		if plane != hull.title:
			_use_plane(plane)
		flight.begin(FlightState.unpack(state))
		combat.kills = kills
		mission.apply(mission_state)
		wounds.apply(hurt)
		combat.show_struck(struck)
		hull.glass.add(broken)
		fires.apply(ablaze)
		engine_fires.apply(engines_ablaze)
		bay_doors.apply(ways)
		switches.apply(first)
		radio.apply(air)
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
			if _hud and id > 0:
				_hud.notice("Someone left the plane")
			crew[id].queue_free()
			crew.erase(id)
			wounds.forget(id)
	for id: int in roster:
		if not crew.has(id):
			var member := CrewMember.new()
			member.setup(id, roster[id], id == Net.my_id(), hull)
			add_child(member)
			crew[id] = member
			if _hud and id > 0 and id != Net.my_id():
				_hud.notice("%s is aboard" % roster[id])
	_refresh_seats()
	wounds.show_all()


# --- seats -----------------------------------------------------------------

## Asks the host for a seat. An empty name means getting up.
@rpc("any_peer", "call_local", "reliable")
func ask_for_seat(station: String) -> void:
	var sender := multiplayer.get_remote_sender_id()
	Net.receive(true, func() -> void:
		if not Net.is_host() or not roster.has(sender) or wounds.down(sender) or _out_there(sender):
			return
		if station == "" or can_take(station):
			_give_seat(sender, station))


## Seats are free for a player when nobody is in them, or only the AI, or somebody who passed out.
func can_take(station: String) -> bool:
	if station == Goblin.SEAT and not goblin.may_board():
		return false
	return hull.stations.has(station) and (not seats.has(station) or CrewAI.is_ai(seats[station]) or wounds.down(seats[station]))


## In the Goblin, and not back in the bay yet.
func _out_there(id: int) -> bool:
	return seats.get(Goblin.SEAT, 0) == id and not goblin.may_board()


## Changes places with an AI crewmate at once, wherever they are. They get my old seat.
@rpc("any_peer", "call_local", "reliable")
func ask_to_trade(station: String) -> void:
	var sender := multiplayer.get_remote_sender_id()
	Net.receive(true, func() -> void:
		if not Net.is_host() or not roster.has(sender) or wounds.down(sender) or not can_take(station) or _out_there(sender):
			return
		var now := seats.duplicate()
		var mine: Variant = seats.find_key(sender)
		var other: int = seats.get(station, 0)
		if mine == station:
			return
		if mine != null:
			now.erase(mine)
			if other < 0 and mine != Goblin.SEAT and not wounds.down(other):
				now[mine] = other
		now[station] = sender
		set_seats(now))


## Something one of the crew says, for everyone to read.
@rpc("authority", "call_local", "reliable")
func crew_says(text: String) -> void:
	var show_it := func() -> void:
		if _hud:
			_hud.notice(text)
	if Net.is_host():
		show_it.call()
	else:
		Net.receive(true, show_it)


## Taking the seat of someone who has passed out moves them to the floor.
func _give_seat(id: int, station: String) -> void:
	var now := seats.duplicate()
	for key: String in seats:
		if seats[key] == id:
			now.erase(key)
	if station != "":
		now[station] = id
	set_seats(now)
	switches.sat_down(id, station)


func leave_seat(id: int) -> void:
	_give_seat(id, "")


func set_seats(now: Dictionary) -> void:
	if now == seats:
		return
	# The number goes up only when another PC takes over the flying.
	var changed := _flyer(now.get("pilot", 0)) != flying_id()
	seats_changed.rpc(now, flight.epoch + (1 if changed else 0))


@rpc("authority", "call_local", "reliable")
func seats_changed(taken: Dictionary, epoch: int) -> void:
	if Net.is_host():
		_apply_seats(taken, epoch)
	else:
		Net.receive(true, func() -> void: _apply_seats(taken, epoch))


func _apply_seats(taken: Dictionary, epoch: int) -> void:
	seats = taken
	if pilot_id != seats.get("pilot", 0):
		flight.stick = Vector2.ZERO
		flight.throttle_change = 0.0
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
	hull.glass = GlassDamage.new(hull)
	FlightModel.measure(hull)
	mission.use_load(Mission.kind)
	if _menu:
		_menu.show_bombs(hull.title)
	# People can come aboard before the host says which plane it is.
	for member: CrewMember in crew.values():
		member.hull = hull
		member.place(hull.spawn)
	flight.engine_places.clear()
	for hub: Array in hull.shape().engines:
		flight.engine_places.append(hub[0])


## Whose PC is moving the plane right now.
func flying_id() -> int:
	return _flyer(pilot_id)


## The host's PC flies for an empty seat and for the AI.
static func _flyer(pilot: int) -> int:
	return pilot if pilot > 0 else 1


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


## Where the AI crew is, all in one message from the host.
@rpc("authority", "unreliable")
func ai_update(data: PackedFloat32Array, sent_at: float) -> void:
	Net.receive(false, func() -> void:
		for i in range(0, data.size() - CrewAI.FIELDS + 1, CrewAI.FIELDS):
			if crew.has(int(data[i])):
				crew[int(data[i])].receive_update(data.slice(i + 1, i + CrewAI.FIELDS), sent_at))


func me() -> CrewMember:
	return crew.get(Net.my_id())


func _physics_process(delta: float) -> void:
	var mine := me()
	if mine == null:
		return
	if wounds.down(mine.id):
		mine.wish = Vector2.ZERO
		mine.firing = false
		if mine.station == "pilot":
			flight.stick = Vector2.ZERO
			flight.throttle_change = 0.0
			flight.brake = 0.0
		sight.steer = 0.0
		sight.set_open(false)
		wounds.hold(false)
		if spectator.on() and not bot:
			_fly_camera(delta)
	else:
		if bot:
			bot.drive(mine, delta)
		else:
			_read_controls(mine)
		if wounds.busy():
			mine.wish = Vector2.ZERO
			mine.firing = false
			sight.steer = 0.0
			if mine.station == "pilot":
				flight.stick = Vector2.ZERO
				flight.throttle_change = 0.0
		elif mine.station == "pilot":
			flight.stick *= lerpf(0.55, 1.0, wounds.strength(mine.id))
		wounds.sway(mine, delta)
	_send_timer += delta
	if _send_timer >= SEND_EVERY - 0.001 and Net.is_online():
		_send_timer = 0.0
		crew_update.rpc(mine.pack(), Net.now())


func _process(delta: float) -> void:
	flight.update_shown(delta)
	outside.show_from(flight.shown)
	hull.update_gauges(flight.shown)
	mission.update(delta)
	flak.update(delta)
	for member: CrewMember in crew.values():
		member.update_shown(delta)
	combat.update(delta)
	goblin.update(delta)
	for member: CrewMember in crew.values():
		member.hold_gun()          # after the guns have moved
	wounds.update(delta)
	fires.update(delta)
	ammo.update(delta)
	engine_fires.update(delta)
	bay_doors.update(delta)
	radio.update(delta)
	spectator.update(delta)
	sidearm.update(delta)
	flight.engines = combat.running()
	flight.torn = Vector3(combat.damage.torn[0], combat.damage.torn[1], combat.damage.torn[2])
	flight.fuel = combat.damage.fuel
	flight.fighter_weight = goblin.weight()
	flight.bomb_weight = mission.bombs * Bombs.weight(Mission.kind)
	_check_ground()
	if _sound:
		_sound.follow(flight.shown, combat.running())
	var mine := me()
	if camera_taken:
		combat.draw_from(_camera.position)
		return
	if mine and spectator.on():
		_camera.fov = lerpf(_camera.fov, spectator.aim(_camera), 1.0 - exp(-delta * 12.0))
		_shake_view(_camera, 0.0)
		_update_hud(mine)
	elif mine and sight.open:
		sight.look_through(_camera, delta)
		_update_hud(mine)
	elif mine:
		if radio.open():
			_look_at_set(mine, delta)
		var in_goblin := goblin.mine()
		_camera.transform = goblin.view(mine) if in_goblin else mine.eye_transform()
		bay_doors.bend(_camera)
		_shake_view(_camera, 0.0011 if mine.firing and not combat.blocked or in_goblin and goblin.firing else 0.0)
		_camera.fov = lerpf(_camera.fov, 30.0 if _zooming(mine) else (54.0 if sidearm.aims(mine) else float(Prefs.of("fov"))), 1.0 - exp(-delta * 12.0))
		_update_hud(mine)
	elif not _aboard:
		_menu_time += delta
		_camera.fov = 48.0
		var angle := 2.45 + sin(_menu_time * 0.05) * 0.35
		var far := hull.menu_distance
		var at := Vector3(sin(angle) * far, far * 0.15, cos(angle) * far)
		_camera.transform = Transform3D(Basis.IDENTITY, at).looking_at(Vector3(2.0, 0.5, 1.0))
	combat.draw_from(_camera.position)


## While the radio operator works, the eyes stay on the set.
func _look_at_set(mine: CrewMember, delta: float) -> void:
	mine.look_yaw = lerp_angle(mine.look_yaw, hull.stations[mine.station].get("face", 0.0), 1.0 - exp(-delta * 8.0))
	mine.look_pitch = lerpf(mine.look_pitch, -0.20, 1.0 - exp(-delta * 8.0))


## Engine vibration, too small to see but easy to feel, and everything that hits us.
func _shake_view(camera: Camera3D, guns: float) -> void:
	var much: float = Prefs.of("shake") / 100.0
	if spectator.on() and spectator.watching == 0 or much <= 0.0:
		return
	var view := camera.transform
	guns *= much
	var t := Net.now()
	view.origin += Vector3(sin(t * 47.0), sin(t * 59.0 + 1.0), 0.0) * 0.0007 * much
	var jolt := combat.shake * combat.shake * much
	view.origin += Vector3(sin(t * 83.0), sin(t * 97.0 + 2.0), 0.0) * 0.008 * jolt
	view.basis *= Basis.from_euler(Vector3(sin(t * 71.0), sin(t * 89.0), sin(t * 63.0)) * 0.006 * jolt)
	view.origin += Vector3(sin(t * 160.0), sin(t * 137.0), 0.0) * guns
	camera.transform = view


# --- input and display -----------------------------------------------------

## Whether mouse and keys move you, not a menu.
func _playing() -> bool:
	return (Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or Args.has("keys")) and _pause == null


## The Esc menu. Alone, the flight waits. With others it has to go on.
func _open_pause(yes: bool) -> void:
	if yes == (_pause != null):
		return
	if yes:
		radio.press(false)
		_pause = PauseMenu.new()
		if not Net.is_online():
			_pause.note = "The flight waits for you."
		elif Net.is_host():
			_pause.note = "The flight goes on meanwhile. Friends are aboard, and it ends for everyone if you leave."
			_pause.leave_text = "End the flight for everyone"
		else:
			_pause.note = "The flight goes on meanwhile."
		_pause.back.connect(func() -> void: _open_pause(false))
		_pause.leave.connect(_leave)
		add_child(_pause)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		_pause.queue_free()
		_pause = null
		if bot == null and not Args.has("shots"):
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	get_tree().paused = yes and not Net.is_online()
	Net.hold(get_tree().paused)


func _key(code: Key) -> float:
	return 1.0 if Input.is_physical_key_pressed(code) else 0.0


func _fly_camera(delta: float) -> void:
	if _playing():
		spectator.fly(Vector3(_key(KEY_D) - _key(KEY_A), _key(KEY_R) - _key(KEY_F), _key(KEY_S) - _key(KEY_W)), _key(KEY_SHIFT) > 0.0, delta)


## A dead player's mouse and keys. Whatever is left also works as usual.
func _spectate(event: InputEvent) -> bool:
	var captured := _playing()
	if event is InputEventMouseMotion:
		if captured and spectator.on():
			spectator.look(Prefs.turn(event.screen_relative, _camera.fov, false))
		return true
	if event is InputEventMouseButton and event.pressed and captured:
		if spectator.on() and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			spectator.next(1 if event.button_index == MOUSE_BUTTON_LEFT else -1)
		return true
	if event is InputEventKey and event.physical_keycode == KEY_SPACE:
		if event.pressed and not event.echo and spectator.on():
			spectator.watch(0) if spectator.watching != 0 else spectator.next(1)
		return true
	return event is InputEventKey and (event.physical_keycode in [KEY_E, KEY_F, KEY_B, KEY_G, KEY_C, KEY_X, KEY_Q, KEY_T] or event.physical_keycode >= KEY_0 and event.physical_keycode <= KEY_9)


## Gunners can lean in for a closer look.
func _zooming(mine: CrewMember) -> bool:
	return mine.seated and (hull.stations[mine.station].has("turrets") or goblin.flying()) \
		and (Args.has("zoom") if bot else Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT))


func _read_controls(mine: CrewMember) -> void:
	var active := _playing()
	var right := (_key(KEY_D) - _key(KEY_A)) if active else 0.0
	var ahead := (_key(KEY_W) - _key(KEY_S)) if active else 0.0
	wounds.hold(active and _key(KEY_H) > 0.0)
	mission.hold_drop(active and _key(KEY_J) > 0.0, get_process_delta_time())
	mine.firing = active and mine.seated and not sight.open and hull.stations[mine.station].has("turrets") \
		and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	if fires.can_spray(mine.id):
		mine.firing = active and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	if mine.station == "pilot":
		# Push forward to dive, pull back to climb, like the real wheel.
		flight.stick = Vector2(right, ahead if Prefs.of("stick_flip") else -ahead)
		flight.throttle_change = (_key(KEY_SHIFT) - _key(KEY_CTRL)) if active else 0.0
		flight.brake = _key(KEY_SPACE) if active else 0.0
		mine.wish = Vector2.ZERO
	elif sight.open:
		sight.steer = right
	elif radio.open():
		radio.turn(right * 0.10 * get_physics_process_delta_time())
	elif not mine.seated:
		mine.wish = Vector2(right, ahead)
		mine.hurrying = active and _key(KEY_SHIFT) > 0.0


## Everything here that E could mean, and what is close by: seat or passage, spot
## (where it is), label (what E would do), name, near (whether it is within reach)
## and off (how far from the middle of your view).
func choices(mine: CrewMember) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if mine.seated or mine.falling:
		return out
	var at := mine.shown_position()
	var level := hull.level(at)
	out.append_array(bay_doors.choices(mine))
	for station: String in hull.stations:
		var place: Dictionary = hull.stations[station]
		var seat: Vector3 = place.get("door", place.seat)      # where you stand to take it
		if mine.crawling != hull.is_crawl(seat) or level != hull.level(seat):
			continue      # on the other side of a wall
		var away := Vector2(at.x - seat.x, at.z - seat.z).length()
		var name_: String = (place.label as String).capitalize()
		if seats.has(station):
			name_ += ": " + _who(seats[station])
		var label: String = "Take the controls" if station == "pilot" else "Sit as %s" % place.label if not place.get("stand", false) else "Take the %s's place" % place.label
		label = place.get("ask", label)
		if seats.has(station) and CrewAI.is_ai(seats[station]):
			label = "Take over as %s from %s" % [place.label, roster.get(seats[station], "the AI")]
		out.append({"seat": station, "spot": place.get("spot", seat + Vector3(0, 0.8, 0)), "name": name_, "away": away, "near": away < place.get("reach", SEAT_REACH), "label": label})
	if not mine.crawling:
		for passage in hull.passages:
			if level != hull.level(passage.near):
				continue
			var away := Vector2(at.x - passage.near.x, at.z - passage.near.z).length()
			out.append({"passage": passage, "spot": passage.get("spot", passage.near), "name": passage.get("name", passage.label), "away": away, "near": away < PASSAGE_REACH, "label": passage.label})
	out.append_array(fires.choices(mine))
	out.append_array(ammo.choices(mine))
	if level == 0:
		out.append_array(switches.choices(mine))
	for choice in out:
		choice.off = _off_center(mine, choice.spot)
		# An extinguisher or a bomb bay door next to another door or a seat only counts when you look at it.
		if (choice.has("tool") or choice.has("way")) and choice.off > 0.6 or choice.has("switch") and choice.off > 0.35:
			choice.off += TAU
		if choice.has("box") and choice.off > 0.9:
			choice.off += TAU
		if choice.has("feed"):         # what somebody with a box came for
			choice.off -= PI
	return out


## A name, and whether it is one of the AI crew.
func _who(id: int) -> String:
	return str(roster.get(id, "someone")) + (" (AI)" if CrewAI.is_ai(id) else "")


## Who is where, with the key that swaps you in.
func _crew_table() -> String:
	var out: String = "CREW" + ("" if not mission.on else "     difficulty: " + Difficulty.now().name) + "\n"
	var number := 0
	for station: String in hull.stations:
		number += 1
		var who := "empty"
		if seats.has(station):
			who = "you" if seats[station] == Net.my_id() else _who(seats[station])
			if wounds.dead(seats[station]):
				who += ", dead"
			elif wounds.down(seats[station]):
				who += ", unconscious"
			elif wounds.of(seats[station]).bleed > 0.0:
				who += ", bleeding"
		out += "%d   %s:  %s\n" % [number % 10, (hull.stations[station].label as String).capitalize(), who]
	for id: int in crew:
		if seats.find_key(id) == null and id != Net.my_id():
			out += "     %s:  %s\n" % ["Dead" if wounds.dead(id) else ("On the floor" if wounds.down(id) else "On their feet"), _who(id)]
	if way_in:
		out += "\n" + way_in.lines()
	return out + "\nPress a number to change places.  C closes this"


## The one within reach that you look at most directly, or nothing.
func choice(mine: CrewMember) -> Dictionary:
	var best := {}
	for one in choices(mine):
		if one.near and (best.is_empty() or one.off < best.off):
			best = one
	return best


## The seat E would take, or an empty name.
func near_seat(mine: CrewMember) -> String:
	return choice(mine).get("seat", "")


func _off_center(mine: CrewMember, spot: Vector3) -> float:
	var eyes := mine.eye_transform()
	return (-eyes.basis.z).angle_to(spot - eyes.origin)


## The closest way through, wherever you look.
func near_passage(mine: CrewMember) -> Dictionary:
	var best := {}
	var least := PASSAGE_REACH
	if not mine.crawling and not mine.seated:
		for passage in hull.passages:
			if hull.level(mine.shown_position()) != hull.level(passage.near):
				continue
			var away := Vector2(mine.shown_position().x - passage.near.x, mine.shown_position().z - passage.near.z).length()
			if away < least:
				least = away
				best = passage
	return best


## Names in the picture: bright for what E would do now, faint for what is close.
func _marks(mine: CrewMember) -> Array:
	var out := []
	if mine.seated or Args.has("shots") or bay_doors.peeking >= 0:
		return out
	var best := choice(mine)
	for one in choices(mine):
		var chosen: bool = not best.is_empty() and one.spot == best.spot
		if not chosen and not one.near and (one.away > 2.8 or one.off > 0.75) and not one.get("urgent", false) or _camera.is_position_behind(one.spot):
			continue
		out.append([_camera.unproject_position(one.spot), one.name, chosen, 1.0 if chosen else (0.80 if one.near else 0.50)])
	return out + fires.marks(_camera) + ammo.marks(mine, _camera)


func use_passage(mine: CrewMember) -> bool:
	var passage := near_passage(mine)
	if passage.is_empty():
		return false
	_go_through(mine, passage)
	return true


func _go_through(mine: CrewMember, passage: Dictionary) -> void:
	mine.climb_to(passage.to)
	mine.look_yaw = passage.face


func _unhandled_input(event: InputEvent) -> void:
	var mine := me()
	if mine == null or bot or _pause:
		return
	if wounds.dead(mine.id):
		_list_open = false
		if _spectate(event):
			return
	elif wounds.down(mine.id) and (event is InputEventMouseMotion or event is InputEventKey and event.physical_keycode in [KEY_E, KEY_F, KEY_B, KEY_G, KEY_C]):
		return
	if goblin.mine() and not wounds.down(mine.id) and goblin.input(event):
		return
	if radio.key_down and (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT or event is InputEventKey and event.physical_keycode == KEY_SPACE) and not event.pressed:
		radio.press(false)
	elif event is InputEventMouseMotion and _playing() and sight.open:
		sight.move(Prefs.turn(event.screen_relative, 74.0, false) / 0.0022)
	elif event is InputEventMouseMotion and _playing() and radio.open():
		radio.turn(event.screen_relative.x / RadioSet.SPREAD)
	elif event is InputEventMouseMotion and _playing():
		var by := Prefs.turn(event.screen_relative, _camera.fov, _zooming(mine) or sidearm.aims(mine))
		mine.look_yaw -= by.x
		mine.look_pitch -= by.y
		mine.limit_look()
		if bay_doors.peeking >= 0:
			bay_doors.limit_look(mine)
	elif event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not Args.has("keys"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and sidearm.drawn:
		sidearm.pull(mine)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and sight.open:
		_drop()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and radio.open():
		radio.press(true)
	elif event is InputEventKey and event.pressed and not event.echo:
		if _list_open and event.physical_keycode >= KEY_0 and event.physical_keycode <= KEY_9:
			var at: int = posmod(event.physical_keycode - KEY_1, 10)
			if at < hull.stations.size():
				_trade(hull.stations.keys()[at])
			return
		match event.physical_keycode:
			KEY_Q:
				if radio.open():
					radio.switch_set()
				else:
					_next_turret(mine)
			KEY_SPACE:
				if radio.open():
					radio.press(true)
			KEY_T:
				if radio.mine():
					radio.pass_on()
				else:
					switches.throw(switches.mine_to_throw(mine))
			KEY_C:
				_list_open = not _list_open
			KEY_E:
				var what := choice(mine)
				if mine.seated:
					ask_for_seat.rpc_id(1, "")
				elif bay_doors.peeking >= 0:
					bay_doors.stop_peeking()
				elif what.has("way"):
					bay_doors.use(mine, what)
				elif what.has("seat"):
					ask_for_seat.rpc_id(1, what.seat)
				elif what.has("switch"):
					switches.throw(what.switch)
				elif what.has("tool"):
					fires.use(mine, what.tool)
				elif what.has("box") or what.has("feed"):
					ammo.use(what)
				elif what.has("passage"):
					_go_through(mine, what.passage)
			KEY_1:
				sidearm.toggle(mine)
			KEY_R:
				sidearm.reload(mine)
			KEY_X:
				engine_fires.use(mine)
			KEY_F:
				if mine.station == "bombardier":
					sight.set_open(not sight.open)
				elif mine.station == "radio":
					radio.set_listening(not radio.listening)
				elif mine.station == "navigator":
					_chart.visible = not _chart.visible
			KEY_B:
				if mine.station == "bombardier" and mission.on:
					mission.ask_doors.rpc_id(1, not mission.doors_open)
			KEY_L:
				if mission.may_reload(mine.id):
					mission.ask_load.rpc_id(1, Bombs.after(hull.title, Mission.kind))
				elif mission.on:
					_hud.notice("Bombs are loaded on the ground, before take-off" if not mission.can_reload() else "The host or the bombardier picks the bombs")
			KEY_G:
				if mine.station == "pilot" and mission.on:
					flight.move_lever()
				elif ammo.holds(mine.id):
					ammo.put_down()
			KEY_TAB:
				if mission.on and (mission.step != Mission.OVER or Mission.high):
					_show_report(not _report_open)
			KEY_ENTER, KEY_KP_ENTER:
				if _report_open and mission.step != Mission.OVER:
					_show_report(false)
					if not mine.seated:
						_hud.notice(HOW_TO_MOVE)
				elif mission.on and mission.step == Mission.OVER and Net.is_host():
					mission.again.rpc(flight.epoch + 1)
			KEY_END:
				mission.stop_here()
			KEY_P:
				Prefs.flip("plane_card")
			KEY_M:
				_hud.notice("Fighters are marked" if Prefs.flip("marks_fighters") else "Fighters are not marked. Keep your eyes open")
			KEY_F2:
				if Net.is_host():
					combat.coming = not combat.coming
					_hud.notice("More fighters will come" if combat.coming else "No more fighters will come")
			KEY_F3:
				Prefs.flip("numbers")
			KEY_ESCAPE:
				_open_pause(true)


func _under_test() -> bool:
	for test: String in ["bot", "shots", "snap", "motion", "keys", "battle", "ai-watch", "speed"]:
		if Args.has(test):
			return true
	return false


func _trade(station: String) -> void:
	if seats.get(station, 0) == Net.my_id():
		return
	if can_take(station):
		_list_open = false
		ask_to_trade.rpc_id(1, station)
	elif _hud:
		_hud.notice("%s has that seat" % _who(seats[station]))


func _drop() -> void:
	if _hud == null and (mission.bombs <= 0 or mission.doors < 0.95):
		return
	if mission.bombs <= 0:
		_hud.notice("The bomb bays are empty")
	elif mission.doors < 0.95:
		_hud.notice("Open the bomb bay doors first (B)" if not mission.doors_open else "The doors are still opening")
	else:
		mission.ask_release.rpc_id(1, flight.shown.pack())


## Other bombs hang in the racks.
func load_changed() -> void:
	if _hud and mission.on:
		_hud.notice("Loaded %d x %s, for %s" % [Mission.load_size, Bombs.title(Mission.kind), Bombs.KINDS[Mission.kind].use])
		if _report_open:
			_show_report(true)


## The mission has reached its next step.
func mission_moved() -> void:
	if _hud == null:
		return
	if _chart and mission.step == Mission.TAKE_OFF:
		_chart.clear_trail()
	match mission.step:
		Mission.TAKE_OFF: _show_report(false)
		Mission.OUTBOUND when Mission.high:
			_chart.clear_trail()
			_show_report(false)
			_hud.notice("31,000 feet. The city is ahead, to the west")
		Mission.HOMEWARD when Mission.high: pass
		Mission.OUTBOUND, Mission.BOMB_RUN, Mission.HOMEWARD, Mission.LANDING: _hud.notice(mission.news())
		Mission.RESTOCK:
			sight.set_open(false)
			_hud.notice(mission.news())
		Mission.OVER:
			sight.set_open(false)
			_show_report(true)


func _show_report(yes: bool) -> void:
	if _report == null:
		return
	_report_open = yes
	_report.visible = yes
	if not yes:
		return
	if mission.step == Mission.OVER:
		var result := mission.result.duplicate()
		result.footer = "Press Enter to fly again" if Net.is_host() else "Waiting for the host to start the next flight"
		_report.show_result(result)
	else:
		_report.group = hull.group
		_report.show_briefing(mission.briefing(), ("Press Enter to start. Tab brings this back." if not mission.may_reload(Net.my_id()) else "Press Enter to start. Tab brings this back. L loads other bombs.") if mission.step == Mission.TAKE_OFF else "Press Enter to put it away")


## Rumble on the ground, and the bang of touching down or crashing.
func _check_ground() -> void:
	var s := flight.shown
	if s.ground != _ground_before and mission.on and s.speed > 5.0:
		match s.ground:
			FlightState.ROLLING: combat.jolt(clampf(s.touch / 4.0, 0.25, 0.9))
			FlightState.SLIDING: combat.jolt(1.0)
			FlightState.WRECKED:
				combat.jolt(1.0)
				mission.crash(s)
	_ground_before = s.ground
	if s.ground == FlightState.ROLLING:
		combat.shake = maxf(combat.shake, minf(s.speed / 160.0, 0.3))
	elif s.ground != FlightState.FLYING:
		combat.shake = maxf(combat.shake, minf(s.speed / 40.0, 0.9))


func _update_hud(mine: CrewMember) -> void:
	if _hud == null:
		return
	var s := flight.shown
	if mine.station != "bombardier":
		sight.set_open(false)
	if _chart:
		if mine.station != _was_station:
			_chart.visible = mine.station == "navigator" and mission.on
			_was_station = mine.station
		if _chart.visible:
			_chart.show_state(s, mission.step in [Mission.HOMEWARD, Mission.LANDING, Mission.OVER])
	var chart_open := _chart != null and _chart.visible
	var covered: bool = _report_open or chart_open or sight.open or radio.open() or not Prefs.of("plane_card")
	_hud.plane(self, null if covered else mine, get_process_delta_time())
	var at_set: bool = radio.open()
	var keys_ := ""
	if chart_open:
		keys_ = "F fold the chart away\nE leave seat"
	elif at_set:
		keys_ = "Mouse or A/D tune\nClick or Space Morse key\nQ receiver or jammer\nT tell the crew\nF headset off, look around\nE leave seat"
	_hud.corner(keys_ if not _report_open else "")
	_hud.crew(engine_fires.alarm(mine) + fires.alarm(mine) + ammo.alarm(mine) + wounds.crew_list())
	_hud.table(_crew_table() if _list_open and not _report_open else "")
	_hud.task((goblin.task() if goblin.mine() else mission.objective(mine.station)) if not _report_open and not chart_open else "")
	if _report_open or chart_open:
		_hud.prompt("Click to return" if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and bot == null else "")
		_hud.status("")
		_hud.marks([])
		_hud.foes([])
		return
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and bot == null:
		_hud.prompt("Click to return")
	elif wounds.dead(mine.id):
		_hud.prompt(spectator.prompt() if spectator.on() else ("You fell out of the plane" if mine.falling else "You were killed"))
		_hud.status(spectator.help() if spectator.on() else "")
		_hud.marks([])
		_hud.foes([])
		return
	elif wounds.prompt() != "":
		var text := wounds.prompt()
		var by := near_seat(mine) if not mine.seated and not wounds.busy() and not wounds.down(mine.id) else ""
		if by != "" and wounds.down(seats.get(by, 0)):
			text += "\nE   " + ("Move them aside and take the controls" if by == "pilot" else "Move them aside and sit as %s" % hull.stations[by].label)
		_hud.prompt(text)
	elif engine_fires.prompt(mine) != "":
		_hud.prompt(engine_fires.prompt(mine))
	elif bay_doors.peeking >= 0:
		_hud.prompt(bay_doors.help())
	elif mine.seated:
		_hud.prompt(_why_blocked(mine) if combat.blocked else (ammo.prompt(mine) if ammo.prompt(mine) != "" else fires.prompt(mine)))
	else:
		var what := choice(mine)
		if what.has("seat") and not can_take(what.seat):
			_hud.prompt("%s is the %s" % [roster.get(seats[what.seat], "Someone"), hull.stations[what.seat].label])
		else:
			_hud.prompt((fires.prompt(mine) + ammo.prompt(mine) + ("\nE   " + what.label if not what.is_empty() else "")).strip_edges())
	_hud.marks(_marks(mine))
	_hud.foes(_foe_marks(mine) if not at_set else [])
	if at_set:
		_hud.status("")
		return
	if mine.station == "pilot":
		var wheels := ""
		var keys := "W/S pitch   A/D bank   Shift/Ctrl throttle   E leave seat"
		if mission.on:
			wheels = "    wheels " + ("down" if s.gear > 0.95 else ("up" if s.gear < 0.05 else "moving"))
			keys = "W/S pitch   A/D %s   Shift/Ctrl throttle   G wheels   %s   E leave seat" % (["bank", "Hold J drop all bombs" if mission.bombs > 0 else "Space brakes"] if s.ground == FlightState.FLYING else ["steer", "Space brakes"])
		var climb := roundi(FlightModel.climb_rate(s) * 196.85 / 50.0) * 50 if s.ground == FlightState.FLYING else 0
		_hud.status("%d mph, stalls at %d    %s ft, %s%s a minute    heading %03d    throttle %d%%    %s lb" % [
			roundi(s.speed * 2.237), roundi(flight.stall() * 2.237), _commas(roundi(maxf(s.altitude - (FlightModel.wheels if mission.on else 0.0), 0.0) * 3.2808 / 10.0) * 10),
			"+" if climb > 0 else "-" if climb < 0 else "", _commas(absi(climb)),
			roundi(rad_to_deg(s.heading)) % 360, roundi(s.throttle * 100.0), _commas(roundi(flight.mass / FlightModel.POUND / 100.0) * 100)] + wheels + ("" if Prefs.of("plane_card") else _engine_report()) + "\n" + keys)
	elif goblin.mine():
		_hud.status(goblin.status())
	elif sight.open:
		_hud.status("Mouse aims the sight   A/D turns the plane   B doors   Left click drops %s   F back to the guns" % ("%d bombs" % Mission.stick if Mission.stick > 1 else "it"))
	elif mine.seated:
		var help := "E leave seat"
		var mends: bool = hull.stations[mine.station].get("mends", false)
		if hull.stations[mine.station].has("turrets"):
			help = "Hold a fighter in the middle of the sight   Left click fire   Right click look closer   E leave seat"
			if hull.by_eye(mine.station):
				help = "Aim ahead of fighters that cross, and follow your tracers   Left click fire   Right click look closer   E leave seat"
			if mine.station == "bombardier" and mission.on:
				help = "F bombsight   B bomb doors   Hold J drop all bombs   Left click fire   Right click look closer   E leave seat"
				if mission.can_reload():
					help = "L loads other bombs, now %d x %s   E leave seat" % [Mission.load_size, Bombs.title(Mission.kind)]
			if mends:
				help = "Left click fire   Right click look closer   Damaged engines and leaks mend while you hold your fire   E leave seat"
			if (hull.stations[mine.station].turrets as Array).size() > 1:
				help = help.replace("Right click", "Q pick a turret   " + (switches.help(mine)) + "Right click")
		elif mine.station == "navigator":
			help = "F fold the chart away or open it   E leave seat"
		elif mine.station == "radio":
			help = radio.help()
		elif mends:
			help = "Your work mends damaged engines and leaking tanks   E leave seat"
		var report := _engine_report() if mends and not Prefs.of("plane_card") else ""
		if mends and engine_fires.started > 0 and engine_fires.burning.is_empty():
			report += "    " + engine_fires._left().to_lower()
		if hull.stations[mine.station].has("turrets") or not mends:
			report += _score()
		_hud.status("%s%s\n%s" % [(hull.stations[mine.station].label as String).capitalize(), ("" if Prefs.of("plane_card") else _guns(mine)) + ammo.count_line(mine) + report, help])
	else:
		_hud.status(sidearm.status())
	if mine.seated and sidearm.drawn:
		_hud.status(sidearm.status())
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
	return out + combat.damage.gauges(mission.on)


## Where the fighters are: a frame around those in view, an arrow towards the rest.
## Each is [place on the screen, half its width there, way the arrow points, meters,
## attacking, how many].
func _foe_marks(mine: CrewMember) -> Array:
	var out := []
	if not Prefs.of("marks_fighters") or not mine.seated or sight.open or wounds.down(mine.id):
		return out
	var size := get_viewport().get_visible_rect().size
	var middle := size * 0.5
	var ring := size * Vector2(0.36, 0.34)
	var all: Array = combat.fighters.values().filter(func(f: Fighter) -> bool: return not f.phase in [Fighter.LEAVE, Fighter.DOWN] and f.visible)
	all.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.shown_at.length_squared() < b.shown_at.length_squared())
	var arrows: Array[Array] = []
	var from := goblin.shown_at if goblin.flying() else Vector3.ZERO
	for f: Fighter in all:
		var away := f.shown_at.distance_to(from)
		if away > 3000.0:
			break
		var attacks := f.phase in [Fighter.RUN, Fighter.UNDER]
		var seen := _camera.global_transform.affine_inverse() * f.global_position
		if seen.z < -1.0:
			var spot := _camera.unproject_position(f.global_position)
			if Rect2(Vector2.ZERO, size).grow(-24.0).has_point(spot):
				out.append([spot, (f.half_span + 0.5) / -seen.z * middle.y / tan(deg_to_rad(_camera.fov * 0.5)), Vector2.ZERO, away, attacks, 1])
				continue
		var way := Vector2(seen.x, -seen.y)
		way = way.normalized() if way.length() > 0.01 else Vector2.DOWN
		# One arrow for all that come from about the same side.
		var same := arrows.filter(func(one: Array) -> bool: return absf((one[2] as Vector2).angle_to(way)) < 0.30)
		if not same.is_empty():
			same[0][5] += 1
			same[0][4] = same[0][4] or attacks
		elif arrows.size() < 6:
			arrows.append([middle + way * ring, 0.0, way, away, attacks, 1])
	return out + arrows + _friend_marks(size)


## Our own fighters, and where the radio operator says the next wave comes from.
## They carry their words with them: [..., text, color].
func _friend_marks(size: Vector2) -> Array:
	const OURS := Color(0.55, 0.85, 1.0)
	var out := []
	for f: Fighter in combat.escorts.values():
		var seen := _camera.global_transform.affine_inverse() * f.global_position
		if seen.z < -1.0 and seen.length() < 3000.0:
			var spot := _camera.unproject_position(f.global_position)
			if Rect2(Vector2.ZERO, size).grow(-24.0).has_point(spot):
				out.append([spot, Combat.WINGS / -seen.z * size.y * 0.5 / tan(deg_to_rad(_camera.fov * 0.5)), Vector2.ZERO, seen.length(), false, 1, "escort", OURS])
	if goblin.here() and goblin.where == Goblin.FREE and not goblin.flying():
		var place := combat._plane.inverse() * goblin.shown_at
		if not _camera.is_position_behind(place) and place.length() < 4000.0:
			var spot := _camera.unproject_position(place)
			if Rect2(Vector2.ZERO, size).grow(-24.0).has_point(spot):
				out.append([spot, 3.2 / maxf(_camera.position.distance_to(place), 3.0) * size.y * 0.5 / tan(deg_to_rad(_camera.fov * 0.5)), Vector2.ZERO, place.length(), false, 1, "Goblin", OURS])
	var there := radio.expected()
	if there != Vector3.ZERO and hull.stations[me().station].has("turrets"):
		var color := Color(1.0, 0.72, 0.35)
		var text := "%d expected" % radio.wave.many + ("  %d s" % ceili(radio.due) if radio.due > 0.0 else "")
		var seen := _camera.basis.inverse() * there.normalized()
		var spot := _camera.unproject_position(_camera.position + there.normalized() * 900.0) if seen.z < -0.05 else Vector2(-1, -1)
		if Rect2(Vector2.ZERO, size).grow(-60.0).has_point(spot):
			out.append([spot, 34.0, Vector2.ZERO, 0.0, false, 1, text, color])
		else:
			var way := Vector2(seen.x, -seen.y)
			way = way.normalized() if way.length() > 0.01 else Vector2.DOWN
			out.append([size * 0.5 + way * size * Vector2(0.30, 0.28), 0.0, way, 0.0, false, 1, text, color])
	return out


## Several stations in the B-29 can work more than one turret. Goes from all of
## them to just the first, the second, and so on.
func _next_turret(mine: CrewMember) -> void:
	var guns: Array = hull.stations[mine.station].get("turrets", []) if mine.seated else []
	if guns.size() > 1:
		mine.pick = (mine.pick + 1) % (guns.size() + 1)


## Which turrets follow me, and who has the others I could use.
func _guns(mine: CrewMember) -> String:
	var guns: Array = hull.stations[mine.station].get("turrets", [])
	if guns.size() < 2:
		return ""
	if mine.pick > 0:
		guns = [guns[mine.pick - 1]]
	var have: Array[String] = []
	var others: Array[String] = []
	for key: String in guns:
		var who: String = combat.aims.get(key, "")
		if who == mine.station:
			have.append(hull.turrets[key].name)
		elif who != "":
			others.append("%s (%s)" % [(hull.turrets[key].name as String).trim_suffix(" turret"), hull.stations[who].label])
	var out := "    guns: " + (", ".join(have) if have else "none")
	out += (" only" if mine.pick > 0 and have else "") + ("    taken: " + ", ".join(others) if others else "")
	return out


func _why_blocked(mine: CrewMember) -> String:
	if mine.look_pitch > -0.02 and combat.aims.values().has(mine.station) and combat.aims.keys().all(func(key: String) -> bool:
			return combat.aims[key] != mine.station or not hull.turrets[key].up):
		return "Your turret is under the plane and only shoots downward"
	return "Your guns cannot point there" if mine.station in combat.aims.values() else "Someone else is using that turret"


func _score() -> String:
	var all := 0
	for id: int in combat.kills:
		all += combat.kills[id]
	return "    fighters shot down: %d" % all if all else ""


func _commas(value: int) -> String:
	var text := str(value)
	return text if text.length() < 4 else text.left(-3) + "," + text.right(3)
