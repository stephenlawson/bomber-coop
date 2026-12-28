extends Node
## Takes screenshots from fixed spots, for checking the look by eye.
##   --shots=folder            every view below
##   --snap=file.jpg --at=12   what this player sees after 12 seconds

var game: Node
const VIEWS := [
	["cockpit", Vector3(-0.44, 1.47, -8.60), 0.10, -0.10, 0.0],
	["cockpit_bank", Vector3(-0.44, 1.47, -8.60), 0.0, -0.05, 0.5],
	["cockpit_back", Vector3(0.0, 1.55, -7.5), 0.0, -0.18, 0.0],
	["bomb_bay", Vector3(0.0, 0.88, -3.1), 0.0, -0.10, 0.0],
	["radio", Vector3(0.45, 0.88, -1.1), 0.65, -0.18, 0.0],
	["waist", Vector3(0.0, 0.88, 3.8), 0.0, -0.10, 0.0],
	["waist_window", Vector3(-0.35, 0.88, 2.4), -1.05, -0.25, 0.0],
	["waist_bank", Vector3(-0.35, 0.88, 2.4), -1.05, -0.25, 0.5],
	["crew_waist", Vector3(0.20, 0.80, 3.8), 0.06, -0.14, 0.0],
	["crew_close", Vector3(0.35, 0.75, -1.0), 0.20, -0.16, 0.0],
	["crew_face", Vector3(0.15, 0.80, -1.75), 0.10, -0.06, 0.0],
	["crew_pilot", Vector3(0.38, 1.60, -7.65), 0.62, -0.25, 0.0],
	["outside", Vector3(13.0, 3.0, -23.0), 2.62, -0.08, 0.0],
	["outside_side", Vector3(17.0, 2.0, -4.0), 1.5708, -0.06, 0.0],
	["outside_tail", Vector3(-14.0, 4.5, 20.0), -0.70, -0.12, 0.0],
	["outside_nose", Vector3(5.0, 1.4, -14.5), 2.35, -0.05, 0.0],
]


func _ready() -> void:
	process_priority = 100
	if Args.has("snap"):
		await get_tree().create_timer(Args.number("at", 5.0)).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg(Args.text("snap"), 0.88)
		print("fps ", Engine.get_frames_per_second())
		get_tree().quit()
		return
	_run.call_deferred()


func _run() -> void:
	var camera: Camera3D = game._camera
	var folder := Args.text("shots")
	await get_tree().create_timer(3.0).timeout
	game._hud.visible = false
	game.camera_taken = true
	var state: FlightState = game.flight._current
	var only := Args.text("only")
	# Stand-ins, so the airmen can be checked without a second player.
	var people: Array[CrewAvatar] = []
	for spot: Array in [[Vector3(-0.1, Hull.FLOOR, 1.4), PI + 0.35, false], [Vector3(0.0, Hull.FLOOR, -2.75), PI - 0.2, false],
			[Hull.PILOT_SEAT, 0.0, true]]:
		var person := CrewAvatar.new()
		person.title = "Sam"
		game.add_child(person)
		person.position = spot[0]
		person.set_meta("pose", spot)
		people.append(person)
	for view: Array in VIEWS:
		if only != "" and not view[0] in only.split(","):
			continue
		state.bank = view[4]
		state.bank_rate = 0.0
		var wait := Time.get_ticks_msec() + 700
		while Time.get_ticks_msec() < wait:
			state.bank = view[4]
			await get_tree().process_frame
			for person in people:
				var pose: Array = person.get_meta("pose")
				person.visible = view[0].begins_with("crew")
				person.animate(pose[1], -0.05, pose[2], 0.0 if pose[2] else 1.6, get_process_delta_time())
			camera.fov = 50.0 if view[0].begins_with("outside") else 74.0
			camera.transform = Transform3D(Basis.from_euler(Vector3(view[3], view[2], 0)), view[1])
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg(folder.path_join(view[0] + ".jpg"), 0.88)
	print("fps ", Engine.get_frames_per_second())
	get_tree().quit()
