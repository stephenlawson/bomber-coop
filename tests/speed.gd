extends Node
## Measures how long pictures take, with a lot of bullet holes in the plane.
##   godot --path . --resolution 1920x1080 -- --solo --fighters=0 --speed [--plane=b17] [--holes=48] [--blood]
## --blood adds as much blood as there can be.
##   ... --mission --bombed --bombs=100 --start=14000,-29000,520,0   while a drop goes off below
##   ... --fire=-10,2.6 --fire-size=1   with fires, after the smoke has filled the cabin
## Prints frames per second and the milliseconds on the graphics card for a few fixed views.

const LONG := 1.5      # seconds for each view
const VIEWS := {
	"b29": [["cabin", Vector3(0.0, 0.94, -9.3), 0.0, -0.12], ["gunners", Vector3(0.0, 0.64, 4.2), 0.0, -0.10], ["outside", Vector3(-20.0, 5.0, -20.0), -2.3, -0.12]],
	"b17": [["nose", Vector3(0.10, 0.45, -9.85), 0.0, -0.08], ["cockpit", Vector3(0.0, 1.55, -7.4), 0.0, -0.15], ["waist", Vector3(0.0, 0.88, 3.8), 0.0, -0.10], ["outside", Vector3(-14.0, 3.5, -14.0), -2.3, -0.12]],
}

var game: Node


func _ready() -> void:
	process_priority = 100
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	_run.call_deferred()


## The same holes every time: all over the body, most of them high up where the sun gets in.
static func shoot_up(to: Node, many: int) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 1944
	var hull: Hull = to.hull
	var from := -9.0 if hull.title == "b17" else -12.5
	for i in many:
		var z := dice.randf_range(from, 9.5 if hull.title == "b17" else 11.5)
		var angle := dice.randf_range(-2.0, 1.2)
		to.combat._add_hole(hull.skin(z, angle, 0.05))


## Drops all along the way through the plane, a shot at every seat and some pools.
func _bleed() -> void:
	var b: Blood = game.wounds.blood
	var way: Array[Dictionary] = game.hull.walkway
	for i in 280:
		var part := i / 280.0 * (way.size() - 1)
		b._note(Blood.DROP, (way[int(part)].at as Vector3).lerp(way[int(part) + 1].at, fmod(part, 1.0)), Vector3.ZERO, 0.02)
	for seat: String in game.hull.stations:
		b._note(Blood.SPATTER, game.hull.stations[seat].seat + Vector3(0, 1.0, 0), Vector3(0.6, -0.3, 0.5).normalized(), 1.0)
		b._note(Blood.POOL, game.hull.stations[seat].seat, Vector3(1, 0, 0), 0.27)
	b._send()
	var worst := 0.0
	var whole := 0.0
	var many := b._todo.size()
	while not b._todo.is_empty():
		var began := Time.get_ticks_usec()
		var left := b._todo.size()
		b._process(0.0)
		if b._todo.size() < left:
			whole += (Time.get_ticks_usec() - began) / 1000.0
			worst = maxf(worst, (Time.get_ticks_usec() - began) / 1000.0)
		await get_tree().process_frame
	print("blood %s  %d marks looked up in %.0f ms, at most %.1f ms in one go" % [game.hull.title, many, whole, worst])


func _run() -> void:
	await get_tree().create_timer(10.0 if Args.has("fire") else 2.0).timeout
	shoot_up(game, int(Args.number("holes", 48)))
	if Args.has("blood"):
		await _bleed()
	game._hud.visible = false
	game.camera_taken = true
	var screen := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(screen, true)
	var views: Array = VIEWS[game.hull.title]
	if Args.has("bombed"):
		views = [["bombs", Vector3(-2.0, -1.6, -16.0), 0.0, -0.52], ["bombs", Vector3(-2.0, -1.6, -16.0), 0.0, -0.52]]
	if Args.has("burst"):                 # with --high --place=... the cloud from outside, close and far
		views = [["city", Vector3(0, -8, 0), 0.0, -0.35], ["cloud", Vector3(0, -8, 0), 0.0, -0.35], ["old", Vector3(0, -8, 0), 0.0, -0.20]]
	for view: Array in views:
		if Args.has("burst") and view[0] != "city":
			var b: AtomBurst = game.mission.burst
			if not b.on:
				b.begin(Land.target.x, Land.target.y, 580.0, 15.0)
				b.felt = 2
			b.age = 30.0 if view[0] == "cloud" else 160.0
		game._camera.fov = 74.0
		game._camera.transform = Transform3D(Basis.from_euler(Vector3(view[3], view[2], 0)), view[1])
		await get_tree().create_timer(0.8).timeout
		if Args.has("bombed"):
			load("res://tests/shots.gd").bomb_the_works(game)
		var began := Time.get_ticks_usec()
		var frames := 0
		var card := 0.0
		var worst := 0.0
		var last := began
		while last - began < LONG * 1e6:
			await get_tree().process_frame
			var now := Time.get_ticks_usec()
			worst = maxf(worst, (now - last) / 1000.0)
			last = now
			frames += 1
			card += RenderingServer.viewport_get_measured_render_time_gpu(screen)
		print("speed %s %-8s %4.0f fps  graphics card %.2f ms  slowest %.1f ms" % [game.hull.title, view[0], frames / ((last - began) / 1e6), card / frames, worst])
	get_tree().quit()
