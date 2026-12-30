extends Control
## Shows the chart, the bombsight and the report with sample data, saves a
## picture of each and measures what they cost.
##   godot --path . --resolution 1280x720 res://tests/screens.tscn -- --mute --out=folder

var _folder := ""
var _tag := ""


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_folder = Args.text("out", OS.get_user_data_dir() + "/screens")
	Mission.kind = Bombs.named(Args.text("bombs", "500"))
	Mission.load_size = Bombs.total("b29" if Args.number("bays", 1) > 1.0 else "b17", Mission.kind)
	Mission.plan = Plans.named(Args.text("plan", "works"))
	Land.lay_out(Plans.LIST[Mission.plan].targets)
	if Args.has("plan"):
		Land.sites[0]["done"] = true
	DirAccess.make_dir_recursive_absolute(_folder)
	await get_tree().process_frame
	_tag = "%dx%d" % [get_window().size.x, get_window().size.y]
	await _chart()
	if Args.has("plan"):
		get_tree().quit()
		return
	await _sight()
	await _report()
	get_tree().quit()


func _save(what: String) -> void:
	for i in 3:
		await get_tree().process_frame
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/%s_%s.jpg" % [_folder, what, _tag], 0.93)


## Usual cost of a frame with this control on screen, script and drawing.
func _measure(what: String, each: Callable) -> void:
	var screen := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(screen, true)
	var script := 0.0
	var draw := []
	var card := []
	for i in 120:
		var from := Time.get_ticks_usec()
		each.call(i)
		script += Time.get_ticks_usec() - from
		await get_tree().process_frame
		draw.append(RenderingServer.viewport_get_measured_render_time_cpu(screen))
		card.append(RenderingServer.viewport_get_measured_render_time_gpu(screen))
	draw.sort()
	card.sort()
	print("%s %s: script %.3f ms, drawing %.3f ms, graphics card %.3f ms" % [what, _tag, script / 120000.0, draw[60], card[60]])


func _chart() -> void:
	var chart := Chart.new()
	var from := Time.get_ticks_usec()
	add_child(chart)
	await get_tree().process_frame
	await get_tree().process_frame
	print("first chart: %.0f ms" % ((Time.get_ticks_usec() - from) / 1000.0))
	var s := FlightState.new()
	s.speed = 92.0
	s.altitude = 1220.0
	# Out with a small wander, then part of the way home.
	for i in 140:
		var w := i / 139.0
		s.x = Land.TARGET.x * w + sin(w * 9.0) * 700.0
		s.z = Land.TARGET.y * w
		if i == 92:
			s.heading = deg_to_rad(31)
			chart.show_state(s, false)
			await _save("chart_out")
		chart.show_state(s, false)
	for i in 60:
		var w := 1.0 - i / 100.0
		s.x = Land.TARGET.x * w - 1500.0 * sin(w * PI)
		s.z = Land.TARGET.y * w
		s.heading = deg_to_rad(203)
		chart.show_state(s, true)
	await _save("chart_home")
	var move := func(i: int) -> void:
		s.z += 1.6
		s.heading += 0.002
		chart.show_state(s, true)
	await _measure("chart", move)
	chart.clear_trail()
	chart.queue_free()


## Something like the ground from the air, to judge the sight against.
func _ground() -> Control:
	var ground := ColorRect.new()
	ground.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var picture := Args.text("ground")
	if picture != "":
		var rect := TextureRect.new()
		rect.texture = ImageTexture.create_from_image(Image.load_from_file(picture))
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		ground.add_child(rect)
	ground.color = Color(0.30, 0.34, 0.24)
	return ground


func _sight() -> void:
	var ground := _ground()
	add_child(ground)
	await _measure("only the ground", func(_i: int) -> void: pass)
	var sight := SightView.new()
	add_child(sight)
	await get_tree().process_frame
	var middle := sight.size * 0.5
	var r := sight.radius()
	sight.heading = deg_to_rad(25)
	sight.feet = 4030.0
	sight.mph = 206.0
	sight.steer = 0.0
	sight.queue_redraw()
	await _save("sight_closed")
	sight.impact = middle + Vector2(0.03, 0.12) * r
	sight.impact_on = true
	sight.track = PackedVector2Array([sight.impact, middle + Vector2(0.10, -0.5) * r, middle + Vector2(0.18, -1.3) * r])
	sight.steer = -0.55
	sight.doors = 0.5
	sight.queue_redraw()
	await _save("sight_moving")
	sight.doors = 1.0
	sight.seconds = 17.4
	sight.queue_redraw()
	await _save("sight_open")
	sight.seconds = 0.6
	sight.steer = 0.0
	sight.queue_redraw()
	await _save("sight_drop")
	sight.bombs = 0
	sight.seconds = -1.0
	sight.queue_redraw()
	await _save("sight_away")
	sight.bombs = 9
	sight.doors = 0.0
	var move := func(i: int) -> void:
		sight.seconds = 20.0 - i * 0.02
		sight.steer = sin(i * 0.05)
		sight.queue_redraw()
	await _measure("sight", move)
	sight.queue_free()
	ground.queue_free()


func _report() -> void:
	var ground := _ground()
	add_child(ground)
	var report := Report.new()
	add_child(report)
	report.show_briefing(Report.BRIEFING, "Press Enter to start. Tab brings this back. L loads other bombs.")
	await _save("report_briefing")
	# As long as it ever gets.
	report.show_result({"title": "MISSION REPORT", "lines": [["Buildings destroyed", "3 of 18"], ["Buildings damaged", "4"], ["Bombs dropped", "40 of 40 x 500 lb"], ["Fighters shot down", "31"],
		["Flying time", "19 min 41 s"], ["Landing", "On the runway, a little hard"], ["Damage", "1,295 hits, engines 1 and 4 lost, wings and tail badly torn, right tank dry"],
		["Radio", "12 warnings, radar jammed 41 s, escort called twice, 5 shot down"], ["Crew", "2 killed, 14 wounds, 3 passed out"], ["Fires aboard", "6, all put out"], ["Engine fires", "2, one burned out"]], "verdict": "TARGET DESTROYED", "footer": "Press Enter to fly again"})
	await _save("report_result")
	report.show_result({"title": "MISSION REPORT", "lines": [["Bombs on the works", "0 of 16"], ["Landing", "The plane came down in the sea two miles short of the home field"]],
		"verdict": "The plane was lost. The works are still running and will have to be bombed again.", "footer": "Press Enter to fly again"})
	await _save("report_lost")
	report.show_result({})
	report.show_briefing([])
	report.queue_free()
	ground.queue_free()
