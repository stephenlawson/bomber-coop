extends Node
## Takes screenshots from fixed spots, for checking the look by eye.
##   --shots=folder            every view below
##   --look="x,y,z,yaw,pitch,fov x,y,..."   views from anywhere, in meters and
##                             degrees (yaw 0 looks forward, 90 left), saved as look0, look1... A seventh number banks the plane
##   --place=x,z,height,heading,pitch,gear   holds the plane there; height 0 is on its wheels
##   --guns=turn,tilt          points every turret that way, in degrees from its rest,
##                             as far as its keep-out limits allow
##   --snap=file.jpg --at=12   what this player sees after 12 seconds
##   --snap=file#.jpg --count=8 --every=0.5 --when-firing   a series
##   --people="x,y,z,yaw,walk|seat|crawl|down|downcrawl[,dressed] ..."   airmen to look at instead of the usual ones
##   --layers=2               only the outside of the plane, to find what pokes through it
##   --rounds=6               that many rounds into each gunner's place
##   --holes=48               that many bullet holes in the body
##   --hurt=health,bleeding,passed out   me, and --friend=... for a crewmate standing by
##   --bleed="x,y,z x,y,z ..."   someone badly wounded walks that way first and stops at the end, or with --bleed-down passes out there
##   --shoot="station,x,y,z ..."  hits whoever sits there with a shot that flies that way
##   --blood-age=200          makes the blood that much older, in seconds. --blood-wait=20 lets pools grow
##   --from="x,y,z,yaw,pitch,fov"   takes the series from there instead

##   --fire=-10,2.6           fires at these places along the plane, and --fire-size=0.8 for how big
##   "x,y,z,yaw,carry" in --people has an extinguisher, and "x,y,z,yaw,pistol" a drawn pistol
##   --dead                   I die after a second. --dead=out shows the plane from outside
##   "x,y,z,yaw,box" in --people has a box of ammunition. --belts=ball:0,top:90 or --belts=0.2 with --ammo is what the guns have left
##   --carry                  I hold the first extinguisher (--carry=box: ammunition), with --bot=stand --stand=x,y,z,turn,tilt anywhere
##   --pistol                 I hold mine, --zoom aims it, and --pistol=fire|reload|empty does that just before the picture.
##                            --reload-at=0.5 stops halfway through it

##   --ways --belly           the round doors to the B-29's bomb bays are open, and the doors under them (needs --mission)
##   --briefing               the paper with the mission on it (needs --mission)
##   --bombed=2.5             half the bombs aboard hit the works that many seconds before the picture (needs --mission)
##   --burst=0.5,20,90        the atomic bomb went off over the target that many seconds before each picture (needs --mission)
##   --flak-near="x,y,z x,y,z"   shells burst there, and throw splinters, just before each picture
##   --hunt="x,y,z,fov"        in a real fight, a camera there that follows the nearest fighter. Saves a series to --snap=file#.jpg,
##                            each when someone fires and a fighter is within --near=200 meters. --when=down waits for one that falls
##   --hunt="gun:top,back,up,side,fov"   behind whichever gun with "top" in its name fires
##   --fly="x,y,z,yaw,pitch,fov x,y,..."   for --write-movie: the camera moves from the first spot to the second,
##                            from --fly-at=4 on for --fly-for=4 seconds. --fly= alone films what the player sees. --hud keeps the texts
##   --hunt="chase,far,up,fov"   the same from behind the fighter, with the bomber ahead of it. --until=60 ends the wait

var game: Node
const VIEWS_B29 := [
	["cockpit", Vector3(-0.70, 0.40, -12.60), 0.0, -0.12, 0.0],
	["cockpit_bank", Vector3(-0.70, 0.40, -12.60), -0.35, -0.05, 0.4],
	["cockpit_down", Vector3(-0.70, 0.45, -12.55), 0.0, -0.55, 0.0],
	["cockpit_back", Vector3(0.0, 0.94, -11.9), 0.0, -0.22, 0.0],
	["bombardier", Vector3(0.0, 0.29, -13.62), 0.0, -0.25, 0.0],
	["cabin", Vector3(0.0, 0.94, -12.2), PI, -0.12, 0.0],
	["cabin_front", Vector3(0.0, 0.94, -9.3), 0.0, -0.12, 0.0],
	["engineer", Vector3(0.70, 0.62, -11.90), PI, -0.25, 0.0],
	["tunnel_door", Vector3(-0.1, 0.94, -10.2), PI, -0.25, 0.0],
	["tunnel", Vector3(0.0, 0.80, -8.2), PI, 0.0, 0.0],
	["gunners", Vector3(0.45, 0.64, 0.75), PI - 0.15, -0.15, 0.0],
	["gunners_back", Vector3(0.0, 0.64, 4.2), 0.0, -0.10, 0.0],
	["navigator", Vector3(-0.35, 0.70, -10.4), 0.45, -0.38, 0.0],
	["bunk", Vector3(-0.45, 0.55, 2.3), PI + 0.75, -0.30, 0.0],
	["gunner_seat", Vector3(0.35, 0.30, 0.75), PI + 0.55, -0.35, 0.0],
	["bombs", Vector3(0.0, 0.1, -5.0), 0.25, -0.15, 0.0],
	["crawl_door", Vector3(0.15, 0.55, 3.0), PI - 0.02, -0.28, 0.0],
	["crawlway", Vector3(0.0, 0.02, 5.0), PI, 0.02, 0.0],
	["crawl_end", Vector3(0.0, 0.33, 12.7), PI, 0.12, 0.0],
	["tail_eye", Vector3(0.0, 0.87, 14.05), PI, 0.0, 0.0],
	["tail_eye_side", Vector3(0.0, 0.87, 14.05), PI - 0.9, -0.1, 0.0],
	["tail_eye_down", Vector3(0.0, 0.87, 14.0), PI, -1.0, 0.0],
	["crew_tail", Vector3(0.0, 0.62, 12.75), PI, -0.05, 0.0],
	["crew_tail_out", Vector3(1.5, 1.35, 15.7), 0.75, -0.22, 0.0],
	["crew_tail_low", Vector3(1.6, -1.0, 15.6), 0.75, 0.42, 0.0],
	["crew_tail_side", Vector3(0.36, 0.5, 13.45), PI - 0.35, -0.25, 0.0],
	["tail_out", Vector3(2.6, 1.7, 16.6), 0.86, -0.32, 0.0],
	["tail_side", Vector3(3.6, 0.8, 13.6), 1.5708, -0.02, 0.0],
	["tail_back", Vector3(0.0, 1.1, 18.2), 0.0, -0.10, 0.0],
	["tail_top", Vector3(0.0, 4.2, 15.6), 0.0, -1.0, 0.0],
	["blister", Vector3(-0.30, 0.25, 1.75), PI * 0.5, -0.05, 0.0],
	["blister_out", Vector3(-3.2, 0.5, 0.9), -2.1, -0.10, 0.0],
	["radar", Vector3(-0.35, 0.40, 3.9), 0.25, -0.20, 0.0],
	["crew_gunners", Vector3(-0.1, 0.70, 3.0), 0.0, -0.15, 0.0],
	["crew_front", Vector3(0.05, 0.94, -10.1), 0.0, -0.15, 0.0],
	["crew_tunnel", Vector3(0.0, 0.85, -6.0), PI, -0.05, 0.0],
	["outside", Vector3(20.0, 5.0, -36.0), 2.62, -0.08, 0.0],
	["outside_side", Vector3(27.0, 3.0, -4.0), 1.5708, -0.06, 0.0],
	["outside_tail", Vector3(-19.0, 6.0, 30.0), -0.62, -0.12, 0.0],
	["outside_nose", Vector3(5.0, 1.6, -20.0), 2.50, -0.08, 0.0],
	["outside_blister", Vector3(-5.0, 1.6, 0.0), -1.95, -0.22, 0.0],
	["nose_art", Vector3(6.0, 0.4, -14.5), 1.40, -0.08, 0.0],
	["fight_near", Vector3(-30.0, 12.0, 28.0), 2.35, -0.10, 0.0],
	["fight_behind", Vector3(0.0, 9.0, -32.0), PI, -0.12, 0.0],
	["fight_top", Vector3(0.0, 1.29, 1.47), PI, 0.05, 0.0],
	["fight_guns", Vector3(-9.0, 4.0, -2.0), 3.75, -0.12, 0.0],
	["fight_holes", Vector3(0.35, 0.50, 0.75), PI - 0.1, 0.42, 0.0],
	["outside_above", Vector3(3.5, 4.5, -17.5), 2.75, -0.62, 0.0],
	["outside_below", Vector3(9.0, -6.5, -16.0), 2.45, 0.42, 0.0],
]
# Airmen to look at: spot, facing, and how: walk, seat or crawl.
const PEOPLE_B29 := [
	[Vector3(-0.70, -1.02, -12.60), 0.0, "seat"], [Vector3(0.80, -0.75, -11.72), PI, "seat"], [Vector3(-0.1, -0.70, -11.9), PI, "walk"],
	[Vector3(0.0, -0.13, 1.47), PI + 0.4, "seat"], [Vector3(-0.84, -1.12, 1.75), PI * 0.5, "seat"], [Vector3(0.84, -1.12, 1.75), -PI * 0.5, "seat"],
	[Vector3(0.0, 0.37, -3.8), 0.0, "crawl"], [Vector3(0.0, -0.55, 14.05), PI, "seat"],
]
const PEOPLE_B17 := [[Vector3(0.0, -0.75, 0.3), PI + 0.15, "walk"], [Vector3(0.0, -0.75, -2.75), PI - 0.2, "walk"], [Vector3(0.0, -0.57, 6.4), PI, "crawl"]]
const VIEWS_B17 := [
	["crew_navigator", Vector3(0.72, 0.62, -10.42), 1.95, -0.42, 0.0],
	["bay", Vector3(0.0, 0.75, -3.6), 0.0, -0.65, 0.0],
	["cockpit", Vector3(-0.44, 1.47, -8.60), 0.10, -0.10, 0.0],
	["cockpit_bank", Vector3(-0.44, 1.47, -8.60), 0.0, -0.05, 0.5],
	["cockpit_back", Vector3(0.0, 1.55, -7.5), 0.0, -0.18, 0.0],
	["bomb_bay", Vector3(0.0, 0.88, -3.1), 0.0, -0.10, 0.0],
	["radio", Vector3(0.45, 0.88, -1.1), 0.65, -0.18, 0.0],
	["waist", Vector3(0.0, 0.88, 3.8), 0.0, -0.10, 0.0],
	["waist_window", Vector3(-0.35, 0.88, 2.4), -1.05, -0.25, 0.0],
	["waist_side", Vector3(0.0, 0.55, 1.75), -PI * 0.5, -0.12, 0.0],
	["waist_out", Vector3(3.6, 0.7, 0.6), 1.95, -0.12, 0.0],
	["waist_bank", Vector3(-0.35, 0.88, 2.4), -1.05, -0.25, 0.5],
	["crew_waist", Vector3(0.05, 0.88, 3.7), 0.0, -0.18, 0.0],
	["crew_waist_back", Vector3(-0.05, 0.88, -0.2), PI, -0.18, 0.0],
	["crew_nose", Vector3(0.05, 0.62, -10.32), -0.12, -0.05, 0.0],
	["crew_nose_out", Vector3(1.3, 0.7, -13.0), 2.65, -0.10, 0.0],
	["crew_top", Vector3(0.10, 0.80, -5.9), 0.03, 0.18, 0.0],
	["crew_top_out", Vector3(1.6, 2.7, -9.3), 2.45, -0.18, 0.0],
	["crew_tail", Vector3(0.0, 0.25, 9.0), PI, 0.05, 0.0],
	["crew_tail_out", Vector3(1.5, 1.2, 12.6), 0.75, -0.20, 0.0],
	["crew_crawl", Vector3(0.0, 0.05, 4.4), PI, 0.0, 0.0],
	["waist_door", Vector3(0.1, 0.75, 2.6), PI, -0.35, 0.0],
	["crawlway", Vector3(0.0, -0.28, 4.7), PI, 0.05, 0.0],
	["tail_room", Vector3(0.0, 0.05, 9.2), PI, 0.05, 0.0],
	["tail_door", Vector3(0.0, 0.00, 9.6), 0.0, -0.05, 0.0],
	["hatch", Vector3(0.0, 1.69, -7.5), 0.0, -0.85, 0.0],
	["ball_hatch", Vector3(0.0, 0.88, 1.0), 0.0, -0.80, 0.0],
	["nose_crawl", Vector3(0.0, -0.03, -10.38), 0.0, 0.05, 0.0],
	["nose_back", Vector3(0.0, 0.10, -10.8), PI, 0.0, 0.0],
	["top_from_below", Vector3(0.0, 1.05, -6.4), 0.0, 0.75, 0.0],
	["tail_below", Vector3(1.2, -1.3, 12.3), 0.65, 0.40, 0.0],
	["crew_pilot", Vector3(0.38, 1.60, -7.65), 0.62, -0.25, 0.0],
	["outside", Vector3(13.0, 3.0, -23.0), 2.62, -0.08, 0.0],
	["outside_side", Vector3(17.0, 2.0, -4.0), 1.5708, -0.06, 0.0],
	["outside_tail", Vector3(-14.0, 4.5, 20.0), -0.70, -0.12, 0.0],
	["outside_nose", Vector3(5.0, 1.4, -14.5), 2.35, -0.05, 0.0],
]


func _ready() -> void:
	process_priority = 100
	_wound.call_deferred()
	if Args.has("dead"):
		get_tree().create_timer(1.0).timeout.connect(func() -> void: game.wounds.wound(1, 300.0))
		if Args.text("dead") == "out":
			get_tree().create_timer(4.5).timeout.connect(func() -> void: game.spectator.watch(0))
	if Args.has("carry"):
		get_tree().create_timer(1.5).timeout.connect(func() -> void:
			if Args.text("carry") == "box":
				game.ammo.boxes[0][3] = 1
			else:
				game.fires.held[1] = 0)
	if Args.has("spray"):
		get_tree().physics_frame.connect(func() -> void: game.me().firing = game.fires.held.has(1))
	if Args.has("pistol"):
		_draw.call_deferred()
	if Args.has("briefing"):
		game._show_report.call_deferred(true)
	if Args.has("flash"):
		_hold_flash.call_deferred()
	if Args.has("battered"):               # damage to look at on the diagram of the plane
		await get_tree().create_timer(Args.number("at", 5.0) - 1.0).timeout
		var c: Combat = game.combat
		c.engines = PackedFloat32Array([0.62, 0.0, 1.0, 0.34])
		c.damage.torn = PackedFloat32Array([0.34, 0.72, 0.18])
		c.damage.fuel = PackedFloat32Array([0.58, 0.31])
		c.damage.leaks = PackedFloat32Array([0.0, 0.7])
		game.engine_fires.ignite(3)
		var people: Array = game.crew.keys().filter(func(id: int) -> bool: return id != game.me().id)
		for i in mini(3, people.size()):
			game.wounds.wound(people[i], [25.0, 70.0, 200.0][i])
	if Args.has("hunt"):
		_hunt()
		return
	if Args.has("fly"):
		_fly()
		return
	if Args.has("snap"):
		if Args.has("burst"):              # so old when the picture is taken
			var what: Dictionary = Bombs.KINDS[Mission.kind]
			game.mission.burst.begin(Land.target.x, Land.target.y, what.burst, what.kilotons, maxf(Args.number("burst") - Args.number("at", 5.0), 0.0))
			game.mission.burst.felt = 2
		await get_tree().create_timer(Args.number("at", 5.0) if not Args.has("battered") else 1.0).timeout
		if Args.has("rounds"):
			_shoot_glass(int(Args.number("rounds")))
			await get_tree().create_timer(0.3).timeout
		for i in int(Args.number("count", 1)):
			while Args.has("when-firing") and game.me() and not game.me().firing:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg(Args.text("snap").replace("#", "%02d" % i), 0.88)
			await get_tree().create_timer(Args.number("every", 0.5)).timeout
		print("fps ", Engine.get_frames_per_second())
		get_tree().quit()
		return
	_run.call_deferred()


func _draw() -> void:
	await get_tree().create_timer(1.5).timeout
	game.sidearm.toggle(game.me())
	await get_tree().create_timer(maxf(Args.number("at", 5.0) - 1.52 - (0.9 if Args.text("pistol") == "reload" else 0.0), 0.5)).timeout
	match Args.text("pistol"):
		"fire":
			game.sidearm.pull(game.me())
		"reload":
			game.sidearm.loaded = 2
			game.sidearm.reload(game.me())
		"empty":
			game.sidearm.loaded = 0
			game.sidearm._mine.locked = true


func _wound() -> void:
	for who: String in ["hurt", "friend"]:
		if not Args.has(who):
			continue
		await get_tree().create_timer(0.5).timeout
		var id := 1
		if who == "friend":
			id = 99
			var roster: Dictionary = game.roster.duplicate()
			roster[id] = "Sam"
			game._apply_roster(roster)
			game.crew[id].place(game.me().shown_position() + Vector3(0.1, 0.0, -0.9))
			if Args.has("friend-seat"):
				game._give_seat(id, Args.text("friend-seat"))
				game.crew[id].place(game.hull.stations[Args.text("friend-seat")].seat)
				game.crew[id].look_yaw = game.hull.stations[Args.text("friend-seat")].get("face", 0.0)
		var n := Args.text(who).split_floats(",")
		var p: Dictionary = game.wounds.of(id)
		p.health = n[0]
		p.bleed = n[1]
		p.down = n[2] > 0.0
		p.times = 1
		game.wounds.show_all()


func _run() -> void:
	var camera: Camera3D = game._camera
	var folder := Args.text("shots")
	if Args.has("layers"):
		camera.cull_mask = int(Args.number("layers"))
	await get_tree().create_timer(3.0).timeout
	game._hud.visible = false
	game.camera_taken = true
	var state: FlightState = game.flight._current
	var only := Args.text("only")
	# Stand-ins, so the airmen can be checked without a second player.
	var people: Array[CrewAvatar] = []
	var b17: bool = game.hull.title == "b17"
	var spots: Array = PEOPLE_B17 if b17 else PEOPLE_B29
	if Args.has("people"):
		spots = []
		for spec in Args.text("people").split(" ", false):
			var n := spec.split(",")
			spots.append([Vector3(float(n[0]), float(n[1]), float(n[2])), deg_to_rad(float(n[3])), n[4], n.size() > 5])
	for spot: Array in spots:
		var person := CrewAvatar.new()
		person.title = "Sam"
		game.add_child(person)
		person.position = spot[0]
		person.set_meta("pose", spot)
		person.aiming = not b17 and spot[2] == "seat" and spot[0].z > 0.0
		person.holding = person.aiming and absf(spot[0].x) > 0.5
		person.cramped = spot[0].z > 12.0
		person.down = spot[2].begins_with("down")
		person.carrying = spot[2] in ["carry", "box"]
		person.burden = spot[2] == "box"
		person.armed = spot[2] == "pistol"
		person.dressed = spot.size() > 3 and spot[3]
		person.bent = CrewMember.EYE - game.hull.stoop(spot[0]) if spot[2] in ["walk", "stoop"] and game.hull.stoop(spot[0]) > 0.6 else 0.0
		if not b17 and spot[2] == "seat":
			for station: String in game.hull.stations:
				if (game.hull.stations[station].seat as Vector3).distance_to(spot[0]) < 0.6:
					person.set_meta("station", station)
		people.append(person)
	if b17 and not Args.has("empty"):      # one in every seat
		for station: String in game.hull.stations:
			var place: Dictionary = game.hull.stations[station]
			if place.get("hidden", false):
				continue
			var person := CrewAvatar.new()
			person.title = station
			game.add_child(person)
			person.position = place.seat
			person.set_meta("station", station)
			person.standing = place.get("stand", false)
			person.stoop = maxf(place.seat.y + CrewMember.EYE - game.hull.eye(station, Vector2(place.get("face", 0.0), 0.0)).y, 0.0) if person.standing else 0.0
			person.aiming = place.has("turrets")
			person.holding = game.hull.turrets.has(station + "_gun")
			person.cramped = place.get("cramped", false)
			person.low = place.get("low", false)
			person.set_meta("pose", [place.seat, place.get("face", 0.0), "stand" if person.standing else "seat"])
			people.append(person)
		if game.hull._steps:
			game.hull._steps[1].visible = only.contains("crew")
			game.hull._steps[0].visible = not only.contains("crew")
	if only.contains("fight"):
		_stage()
	if Args.has("triangles"):              # for tools/draw_plane_card.py
		_write_triangles(Args.text("triangles"))
		get_tree().quit()
		return
	if Args.has("rounds"):
		_shoot_glass(int(Args.number("rounds")))
	if Args.has("holes"):
		load("res://tests/speed.gd").shoot_up(game, int(Args.number("holes")))
	await _bleed()
	var views: Array = (VIEWS_B17 if b17 else VIEWS_B29).duplicate()
	if Args.has("escort"):                 # one of our fighters: x,y,z,turn,bank
		var n := Args.text("escort").split_floats(",")
		var ours := Escort.new()
		game.add_child(ours)
		ours.transform = Transform3D(Basis.from_euler(Vector3(0, deg_to_rad(n[3]), deg_to_rad(n[4]))), Vector3(n[0], n[1], n[2]))
	if Args.has("ways"):                   # the round doors to the bomb bays
		game.bay_doors.apply([true, true])
	if Args.has("belly"):                  # and the bomb bay doors
		game.mission.doors_open = true
		game.mission.doors = 1.0
	if Args.has("bombed"):
		bomb_the_works(game)
		await get_tree().create_timer(Args.number("bombed")).timeout
	if Args.has("look"):
		views.clear()
		only = ""
		for spec in Args.text("look").split(" ", false):
			var n := spec.split_floats(",")
			views.append(["look%d" % views.size(), Vector3(n[0], n[1], n[2]), deg_to_rad(n[3]), deg_to_rad(n[4]), deg_to_rad(n[6]) if n.size() > 6 else 0.0, n[5] if n.size() > 5 else 60.0])
	var ages := Args.text("burst").split_floats(",", false)
	var taken := -1
	for view: Array in views:
		if only != "" and not view[0] in only.split(","):
			continue
		taken += 1
		var bomb: AtomBurst = game.mission.burst
		if not ages.is_empty():
			var what: Dictionary = Bombs.KINDS[Mission.kind]
			if not bomb.on:
				bomb.begin(Land.target.x, Land.target.y, what.burst, what.kilotons)
				bomb.felt = 2
				if not Mission.high:
					bomb.wreck(game.mission.harm)
					game.mission.craters.append(Vector3(Land.target.x, Land.target.y, what.crater))
					game.mission._show()
		state.bank = view[4]
		state.bank_rate = 0.0
		var wait := Time.get_ticks_msec() + 450
		while Time.get_ticks_msec() < wait:
			state.bank = view[4]
			if not ages.is_empty():
				bomb.age = ages[mini(taken, ages.size() - 1)]
			_hold(state)
			await get_tree().process_frame
			for person in people:
				var pose: Array = person.get_meta("pose")
				person.visible = view[0].begins_with("crew") or Args.has("people")
				person.animate(pose[1], -0.05, pose[1], pose[2] == "seat", pose[2].ends_with("crawl"), 1.6 if pose[2] == "walk" else 0.5, get_process_delta_time())
				person.grasp(game.hull.grips(person.get_meta("station", "")))
			camera.fov = view[5] if view.size() > 5 else 50.0 if (view[0].begins_with("outside") or view[0] == "nose_art") else 74.0
			camera.transform = Transform3D(Basis.from_euler(Vector3(view[3], view[2], 0)), view[1])
		if Args.has("flak-near"):
			await _near_bursts()
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg(folder.path_join(view[0] + ".jpg"), 0.88)
	print("fps ", Engine.get_frames_per_second())
	get_tree().quit()


## Everything the plane shows on the outside, in its own meters.
func _write_triangles(to: String) -> void:
	var out := FileAccess.open(to, FileAccess.WRITE)
	for part: MeshInstance3D in game.hull.find_children("*", "MeshInstance3D", true, false):
		if part.layers != Hull.OUTSIDE_LAYER or not part.is_visible_in_tree() or part.mesh == null:
			continue
		var place: Transform3D = game.hull.global_transform.affine_inverse() * part.global_transform
		out.store_buffer((place * part.mesh.get_faces()).to_byte_array())


## One drop, all at the same moment.
static func bomb_the_works(to: Node, only := -1) -> void:
	var m: Mission = to.mission
	var dice := RandomNumberGenerator.new()
	dice.seed = 7
	to.flak.on = false
	var middle := Vector2(Land.TARGET.x - 40.0, Land.TARGET.y - 90.0) if m.site().id == "works" else Mission.aim()
	for i in Mission.stick:
		var along := (i - (Mission.stick - 1) * 0.5) * Mission.every * 200.0
		if only >= 0 and i != only:
			continue
		m._land_bomb({"x": middle.x + along + dice.randfn(0.0, 13.0), "z": middle.y + dice.randfn(0.0, 13.0), "v": Vector3.ZERO, "lasts": 1.0, "stray": Vector2.ZERO, "number": i, "safe": false, "burst": 0.0})
	m._show()


func _bleed() -> void:
	var stage: GDScript = load("res://tests/blood.gd")
	var id := 200
	for spec in Args.text("shoot").split(" ", false):
		var n := spec.split(",")
		var seat: Dictionary = game.hull.stations[n[0]]
		stage.add_person(game, id, seat.seat, n[0])
		await get_tree().create_timer(0.1).timeout
		var way := Vector3(float(n[1]), float(n[2]), float(n[3])).normalized()
		game.wounds._often = 3.0
		game.wounds.pierce((seat.seat as Vector3) + Vector3(0, 1.0, 0) - way * 0.6, way, 45.0)
		id += 1
	if Args.has("bleed"):
		var places: Array[Vector3] = stage.list(Args.text("bleed"))
		var member: CrewMember = stage.add_person(game, id, places[0])
		game.wounds.wound(id, 60.0)
		game.wounds.of(id).bleed = 0.5
		await stage.walk(game, member, places)
		if Args.has("bleed-down"):
			game.wounds.knock_out(id)
	await get_tree().create_timer(Args.number("blood-wait", 1.0)).timeout
	if Args.has("blood-age"):
		var parcel: Array = game.wounds.pack()
		var data: PackedFloat32Array = parcel[5][1]
		for i in range(8, data.size(), Blood.FIELDS):
			data[i] += Args.number("blood-age")
		game.wounds.blood.apply([parcel[5][0], data])
		await get_tree().create_timer(1.0).timeout


## --flash="40,0.05": a shell bursts that many meters in front of me, held at this many
## seconds after the bang. A third number of 1 makes it the flash of a gun firing.
func _hold_flash() -> void:
	await get_tree().create_timer(maxf(Args.number("at", 5.0) - 0.4, 0.5)).timeout
	var n := Args.text("flash").split_floats(",")
	var view := get_viewport().get_camera_3d()
	for i in 3:
		var puff := FlakPuff.new(n.size() > 2 and n[2] > 0.5)
		game.add_child(puff)
		puff.global_position = view.global_transform * Vector3((i - 1) * n[0] * 0.55, (i % 2) * n[0] * 0.2, -n[0] * (1.0 + 0.5 * (i % 2)))
		puff.set_process(false)
		puff.set_instance_shader_parameter("age", n[1])
		puff.set_instance_shader_parameter("seed", 0.3 * i + 0.1)


## --strafe="x,z,altitude,right,ahead,spread": the plane hangs still over this spot and
## a gun fires at the ground that far to the right and ahead of it.
var _strafe_wait := 0.0


func _strafe(delta: float) -> void:
	var n := Args.text("strafe").split_floats(",")
	game.flight.set_physics_process(false)
	for s: FlightState in [game.flight._current, game.flight._previous, game.flight.shown]:
		s.x = n[0]
		s.z = n[1]
		s.altitude = n[2]
		s.heading = 0.0
		s.pitch = 0.0
		s.bank = 0.0
		s.speed = 0.0
		s.sink = 0.0
		s.ground = FlightState.FLYING
	_strafe_wait -= delta
	while _strafe_wait < 0.0:
		_strafe_wait += 0.045
		var goal := Vector3(n[3] + randfn(0.0, n[5]), -n[2], -n[4] + randfn(0.0, n[5] * 2.5))
		game.combat._shots.fire(goal.normalized() * 6.0, goal.normalized() * 880.0, Shots.OURS, randf() < 0.4, 2.0)


func _process(_delta: float) -> void:
	if Args.has("strafe"):
		_strafe(_delta)
	if Args.has("from"):
		var at := Args.text("from").split_floats(",")
		game.camera_taken = true
		for layer: CanvasLayer in game.find_children("*", "CanvasLayer", true, false):
			layer.visible = false
		game._camera.fov = at[5]
		game._camera.transform = Transform3D(Basis.from_euler(Vector3(deg_to_rad(at[4]), deg_to_rad(at[3]), 0)), Vector3(at[0], at[1], at[2]))
	if not Args.has("guns"):
		return
	var hull: Hull = game.hull
	var n := Args.text("guns").split_floats(",")
	for key: String in hull.turrets:
		var turret: Dictionary = hull.turrets[key]
		var turn := deg_to_rad(n[0])
		var tilt := deg_to_rad(n[1])
		if turret.has("turns"):
			turn = clampf(turn, -turret.turns, turret.turns)
			tilt = clampf(tilt, -turret.get("dips", turret.tilts), turret.tilts)
		elif turret.up:
			tilt = maxf(tilt, hull.clearance(key, turret.rest + turn))
		else:
			tilt = -maxf(tilt, hull.clearance(key, turret.rest + turn))
		hull._pivots[key].base.rotation.y = turret.rest + turn
		hull._pivots[key].guns.rotation.x = tilt
		if hull._pivots[key].has("inside"):
			hull._pivots[key].inside.basis = Basis.from_euler(Vector3(tilt, turret.rest + turn, 0))


## Nobody has a name over the head in a film.
func _no_names() -> void:
	for label: Label3D in game.find_children("*", "Label3D", true, false):
		label.visible = label.billboard != BaseMaterial3D.BILLBOARD_ENABLED


## Moves the camera from one spot to another, for films. See --fly.
func _fly() -> void:
	var ends: Array[PackedFloat64Array] = []
	for spec in Args.text("fly").split(" ", false):
		ends.append(spec.split_floats(","))
	var begins := Args.number("fly-at", 4.0)
	var lasts := Args.number("fly-for", 4.0)
	var clock := 0.0
	var falling := 0
	var dropped := 0
	var burst: AtomBurst = game.mission.burst
	while clock < begins + lasts + 0.2:
		await get_tree().process_frame
		var delta := get_process_delta_time()
		clock += delta
		_no_names()
		if not Args.has("hud"):
			for layer: CanvasLayer in game.find_children("*", "CanvasLayer", true, false):
				layer.visible = layer.get_parent() == burst
		if not ends.is_empty():
			var t := clampf((clock - begins) / lasts, 0.0, 1.0)
			var a := ends[0]
			var b := ends[-1]
			var n: Array[float] = []
			for i in 6:
				n.append(lerpf(a[i], b[i], t))
			game.camera_taken = true
			game._camera.fov = n[5]
			game._camera.transform = Transform3D(Basis.from_euler(Vector3(deg_to_rad(n[4]), deg_to_rad(n[3]), 0.0)), Vector3(n[0], n[1], n[2]))
		_hold(game.flight._current)
		if game.mission.falling.size() > falling:
			print("bombs away at %.1f s" % clock)
		falling = game.mission.falling.size()
		if Args.has("bombed"):             # one after the other, the first after that many seconds
			while dropped < Mission.stick and clock > begins + Args.number("bombed") + dropped * 0.16:
				bomb_the_works(game, dropped)
				dropped += 1
		if Args.has("burst"):              # that old when the camera starts. Below zero: goes off that much later
			var age := Args.number("burst") + (clock - begins) * Args.number("burst-speed", 1.0)
			if age >= 0.0 and not burst.on:
				var what: Dictionary = Bombs.KINDS[Mission.kind]
				burst.begin(Land.target.x, Land.target.y, what.burst, what.kilotons, maxf(age, 0.001))
				burst.felt = 2
			if burst.on:
				burst.age = maxf(age, 0.0)
	get_tree().quit()


## Waits in a real fight for moments worth a picture. With --write-movie it just follows
## the fight until --until, and Godot films it.
func _hunt() -> void:
	var how := Args.text("hunt").split(",")
	var chase := how[0] == "chase"
	var gun := how[0].trim_prefix("gun:") if how[0].begins_with("gun:") else ""
	var near := Args.number("near", 200.0)
	var falling := Args.text("when") == "down"
	var film := OS.has_feature("movie")
	var clock := 0.0
	var next := Args.number("at", 3.0)
	var taken := 0
	var look := Quaternion.IDENTITY
	var from := Vector3.ZERO
	var watched: Fighter = null
	var turret := ""
	var held := 0.0
	var fired := {}
	while (film or taken < int(Args.number("count", 8))) and clock < Args.number("until", 60.0):
		await get_tree().process_frame
		var delta := get_process_delta_time()
		clock += delta
		held -= delta
		_no_names()
		game.camera_taken = true
		for layer: CanvasLayer in game.find_children("*", "CanvasLayer", true, false):
			layer.visible = false
		var c: Combat = game.combat
		var shooting := false
		var spot := Vector3.ZERO
		var goal := Vector3.ZERO
		var steady := 9.0
		var cut := false
		if gun != "":
			# Behind the gun and a little above it (below it for the belly), along the barrels.
			for key: String in c._bursts:
				if c._bursts[key] > 0:
					fired[key] = clock
				if gun in key and fired.get(key, -9.0) > clock - 0.15 and held <= 0.0 and (turret == "" or fired.get(turret, -9.0) < clock - 1.5):
					cut = turret != key
					turret = key
					held = 3.0
			if turret == "":
				continue
			shooting = c._bursts.get(turret, 0) > 1
			var pivot: Dictionary = game.hull._pivots[turret]
			var along: Vector3 = -(pivot.guns as Node3D).global_basis.z.normalized()
			var up := 1.0 if game.hull.turrets[turret].up else -1.0
			var side := along.cross(Vector3.UP).normalized() * float(how[3])
			spot = (pivot.guns as Node3D).global_position - along * float(how[1]) + Vector3.UP * up * float(how[2]) + side
			goal = (pivot.guns as Node3D).global_position + along * 7.0
			# Never into the plane.
			var level := (pivot.guns as Node3D).global_position.y
			spot.y = maxf(spot.y, level + 0.6) if up > 0.0 else minf(spot.y, level - 0.35)
			steady = 5.0
		else:
			var best := INF
			var was := watched
			watched = null
			for f: Fighter in c.fighters.values():
				# Stays with the one it follows unless another is much nearer.
				var worth := f.global_position.length() * (0.4 if f == was else 1.0)
				if worth < best and f.visible and (f.phase == Fighter.DOWN) == falling and (not chase or falling or f.phase in ([Fighter.RUN, Fighter.BREAK] if not Args.has("below") else [Fighter.UNDER])) and (f is Nick or not Args.has("nicks")):
					best = worth
					watched = f
			if watched == null:
				continue
			cut = watched != was
			var at := watched.global_position
			if chase:
				var out := Vector3(at.x, at.y * 0.4, at.z).normalized()
				var beside := out.cross(Vector3.UP).normalized() * float(how[1]) * 0.42
				spot = at + out * float(how[1]) + Vector3.UP * float(how[2]) + beside
				goal = at + (spot - at - beside).normalized() * -20.0
				steady = 14.0
			else:
				spot = Vector3(float(how[0]), float(how[1]), float(how[2]))
				goal = at
			shooting = at.length() < near and (falling or chase or c._bursts.values().any(func(n: int) -> bool: return n > 0))
		var want := Quaternion(Basis.looking_at(goal - spot, Vector3.UP))
		var part := 1.0 if cut else 1.0 - exp(-delta * steady)
		look = look.slerp(want, part) if not cut else want
		from = from.lerp(spot, part) if gun != "" and not cut else spot
		game._camera.fov = float(how[4] if gun != "" else how[3])
		game._camera.transform = Transform3D(Basis(look), from)
		if not film and shooting and not cut and clock > next:
			next = clock + Args.number("every", 0.9)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg(Args.text("snap").replace("#", "%02d" % taken), 0.92)
			taken += 1
	print("hunt took ", taken)
	get_tree().quit()


## Shells right beside the plane, caught in the middle of the flash.
func _near_bursts() -> void:
	seed(5)
	var c: Combat = game.combat
	c._smoke.clear()
	for old in game.find_children("*", "FlakPuff", true, false):
		old.queue_free()
	for spec in Args.text("flak-near").split(" ", false):
		var n := spec.split_floats(",")
		var puff := FlakPuff.new(false)
		game.add_child(puff)
		puff.position = Vector3(n[0], n[1], n[2])
		for i in 3:
			game.flak._tear(puff.position, 0.95)
	await get_tree().create_timer(0.05).timeout


## Keeps the plane at the place asked for.
func _hold(state: FlightState) -> void:
	if not Args.has("place"):
		return
	var n := Args.text("place").split_floats(",")
	FlightModel.solid_ground = n[2] == 0.0
	state.x = n[0]
	state.z = n[1]
	state.heading = deg_to_rad(n[3])
	state.pitch = deg_to_rad(n[4])
	state.gear = n[5] if n.size() > 5 else 1.0
	state.lever = state.gear
	state.speed = 0.0 if n[2] == 0.0 else 75.0
	game.mission.doors_open = Args.has("doors")
	state.altitude = n[2] if n[2] > 0.0 else FlightModel.rest_height(state)
	if n[2] > 0.0:
		state.ground = FlightState.FLYING


## Fighters that hang still beside the plane, and some damage, to look at.
func _stage() -> void:
	var c: Combat = game.combat
	c.set_physics_process(false)
	var spots := [
		[Vector3(-52.0, 14.0, 52.0), Vector3(0.5, -0.1, -1.0), 100.0, Fighter.BREAK, 0.9], [Vector3(16.0, 20.0, 75.0), Vector3(-0.1, -0.15, -1.0), 50.0, Fighter.RUN, -0.3],
		[Vector3(-30.0, -4.0, 130.0), Vector3(0.15, 0.0, -1.0), 100.0, Fighter.RUN, 0.2], [Vector3(-70.0, -10.0, 90.0), Vector3(-0.6, -0.6, -0.8), 0.0, Fighter.DOWN, 2.0],
		[Vector3(-90.0, 8.0, -60.0), Vector3(0.7, 0.0, 0.6), 30.0, Fighter.BREAK, -1.0],
	]
	for i in spots.size():
		var f := c._add_fighter(900 + i)
		f.at = spots[i][0]
		f._before = f.at
		f.travel = (spots[i][1] as Vector3).normalized() * 150.0
		f._bomber_speed = f.travel
		f._turn = Quaternion(Basis.looking_at(f.travel, Vector3.UP) * Basis(Vector3.BACK, spots[i][4]))
		f._before_turn = f._turn
		f.health = spots[i][2]
		f.phase = spots[i][3]
		f.firing = f.phase == Fighter.RUN
	c.engines = PackedFloat32Array([0.45, 1.0, 0.2, 0.0])
	for i in 14:
		var place := Vector3(randf_range(-1.0, 1.0), 0.6, randf_range(-1.0, 4.0)) if i < 9 else Vector3(randf_range(-9.0, -4.0), 0.4, randf_range(-5.0, -2.0))
		c._add_hole(place)


## The same rounds every time, at every place where a gunner sits. A turret takes them
## from where it points, like in a fight.
func _shoot_glass(many: int) -> void:
	seed(44)
	var glass: GlassDamage = game.hull.glass
	for spot: Array in game.hull.gun_spots:
		var ahead: Vector3 = spot[1]
		for frame: String in ["ball guns", "top"]:
			if glass._frames.has(frame) and glass._frames[frame].global_position.distance_to(spot[0]) < 0.5:
				ahead = -(glass._frames[frame] as Node3D).global_basis.z * 1.6 + spot[1] * (0.0 if frame == "ball guns" else 0.7)
		var left := many
		for i in 400:
			var way := (ahead + Vector3(randfn(0.0, 0.35), randfn(0.0, 0.2), randfn(0.0, 0.35))).normalized()
			var to: Vector3 = spot[0] + Vector3(0, 0.45 if spot[1] == Vector3.BACK and game.hull.title == "b17" else 0.0, 0) + Vector3(randfn(0.0, 0.20), randfn(0.0, 0.17), randfn(0.0, 0.20))
			var hit := glass.strike(to + way * 20.0, to - way * 2.0)
			if hit.is_empty():
				continue
			glass.add(hit.marks)
			left -= 1
			if left <= 0:
				break
