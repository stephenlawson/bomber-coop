extends "res://tests/keys.gd"
## The Esc menu, the settings and what they do, the file they are kept in, and
## leaving a flight for the main menu.
##   godot --headless --path . -- --solo --mission --keys=settings --fighters=0
##   ... --out=folder                 only saves a picture of every screen
##   ... --host instead of --solo: with friends the flight has to go on

const TRY := "user://settings_test.cfg"


func _move(by: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.screen_relative = by
	event.relative = by
	Input.parse_input_event(event)
	await _wait(0.1)


func _run() -> void:
	await _wait(1.0)
	if Args.has("out"):
		await _pictures()
		return
	var alone := not Net.is_online()
	var mine: CrewMember = game.me()
	await _menu_check(alone)
	await _mouse_check(mine)
	_sound_check()
	await _panel_check()
	_file_check()
	await _leave_check()
	Prefs.reset()
	print("SETTINGS PASS" if _bad == 0 else "SETTINGS FAIL: %d" % _bad)
	get_tree().quit(0 if _bad == 0 else 1)


func _menu_check(alone: bool) -> void:
	var before := Net.now()
	await _wait(0.5)
	_check(Net.now() > before, "the clock runs")
	await _tap(KEY_ESCAPE)
	_check(game._pause != null, "Esc opens the menu")
	_check(get_tree().paused == alone, "alone the flight waits, with friends it goes on")
	before = Net.now()
	var place: float = game.flight.shown.z
	var yaw: float = game.me().look_yaw
	await _move(Vector2(200, 0))
	await _tap(KEY_P)
	await _wait(0.6)
	_check((Net.now() == before) == alone, "and so does its clock")
	_check(game.me().look_yaw == yaw and Prefs.of("plane_card"), "mouse and keys leave the plane alone meanwhile")
	await _tap(KEY_ESCAPE)
	_check(game._pause == null and not get_tree().paused, "Esc again goes back")
	await _wait(0.2)
	_check(Net.now() > before and Net.now() - before < 0.6 or not alone, "the clock goes on where it stopped (%.2f s)" % (Net.now() - before))


func _mouse_check(mine: CrewMember) -> void:
	var turned := []
	for how: Array in [[100, false], [200, false], [100, true]]:
		Prefs.put("mouse", how[0])
		Prefs.put("mouse_flip", how[1])
		mine.look_yaw = 0.0
		mine.look_pitch = 0.0
		await _move(Vector2(-40, -30))
		turned.append(Vector2(mine.look_yaw, mine.look_pitch))
	Prefs.reset()
	_check(turned[0].x > 0.05 and turned[0].y > 0.04, "the mouse turns you as before (%.4f, %.4f)" % [turned[0].x, turned[0].y])
	_check(absf(turned[0].x - 0.088) < 0.0005, "at exactly the old speed")
	_check(turned[1].is_equal_approx(turned[0] * 2.0), "twice the speed turns twice as far")
	_check(turned[2].is_equal_approx(turned[0] * Vector2(1, -1)), "flipped, up looks down")


func _bus(title: String) -> float:
	return AudioServer.get_bus_volume_db(AudioServer.get_bus_index(title))


func _sound_check() -> void:
	_check(_bus("Master") == 0.0 and _bus("Engines") == 0.0 and _bus("Battle") == 0.0 and _bus("Radio") == 0.0, "sound starts as loud as it always was")
	Prefs.put("loud_engines", 50)
	_check(absf(_bus("Engines") + 12.0) < 0.1 and _bus("Battle") == 0.0, "engines at half leave the guns alone")
	Prefs.put("loud", 0)
	_check(_bus("Master") <= -79.0, "zero is silent")
	Prefs.reset()
	Prefs.put("quiet_away", true)
	Prefs.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	_check(_bus("Master") <= -79.0, "silent in another window")
	Prefs.notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	_check(_bus("Master") == 0.0, "and back again")
	_check(AudioServer.is_bus_mute(0), "tests stay muted whatever the settings say")
	Prefs.reset()


## Without a window there is no picture to change.
func _look() -> Environment:
	return game.outside._environment


func _panel_check() -> void:
	await _tap(KEY_ESCAPE)
	game._pause.settings()
	await _wait(0.2)
	var panel: SettingsPanel = game._pause._panel
	var missing := Prefs.ALL.keys().filter(func(key: String) -> bool: return Prefs.ALL[key][0] != "" and not panel._knobs.has(key))
	_check(missing.is_empty(), "every setting is in the window")
	# A real click, the way a player does it.
	var slider: HSlider = panel.find_children("*", "HSlider", true, false)[0]
	var at := slider.get_global_rect().position + slider.size * Vector2(0.5, 0.5)
	for down: bool in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		click.position = get_viewport().get_final_transform() * at
		click.global_position = click.position
		Input.parse_input_event(click)
		await _wait(0.1)
	_check(absi(Prefs.of("loud") - 50) <= 5, "a click in the middle of the first slider makes it half as loud (%d%%)" % Prefs.of("loud"))
	Prefs.reset()
	Prefs.put("quality", "low")
	_check(Prefs.of("scale") == 70 and not Prefs.of("sunbeams") and not (_look() and _look().volumetric_fog_enabled), "low quality changes the picture")
	Prefs.put("sunbeams", true)
	_check(Prefs.of("quality") == "own", "changing one of them makes it your own mix")
	Prefs.put("quality", "high")
	_check(Prefs.of("scale") == 100 and (_look() == null or _look().ssao_enabled), "and high puts all of them back")
	Prefs.put("bright", 120)
	if _look():
		_check(is_equal_approx(_look().adjustment_brightness, 1.2), "brightness")
	await _tap(KEY_ESCAPE)
	_check(game._pause != null and game._pause._panel == null, "Esc leaves the settings first")
	await _tap(KEY_ESCAPE)
	Prefs.put("fov", 90)
	await _wait(1.0)
	if DisplayServer.get_name() != "headless":
		_check(absf(game._camera.fov - 90.0) < 0.5, "a wider view (%.1f)" % game._camera.fov)
	Prefs.reset()


func _file_check() -> void:
	Prefs.keeps = true
	Prefs.file = TRY
	Prefs.put("loud_battle", 35)
	Prefs.put("fov", 88)
	Prefs.put("player", "Sam")
	Prefs.save()
	Prefs._now = {}
	Prefs.read()
	_check(Prefs.of("loud_battle") == 35 and Prefs.of("fov") == 88 and Prefs.of("player") == "Sam", "they are still there next time")
	var bad := ConfigFile.new()
	bad.set_value("view", "fov", 900)
	bad.set_value("view", "scale", "tiny")
	bad.set_value("view", "smooth", 9)
	bad.set_value("view", "marks_fighters", false)
	bad.save(TRY)
	Prefs._now = {}
	Prefs.read()
	_check(Prefs.of("fov") == 74 and Prefs.of("scale") == 100 and Prefs.of("smooth") == 3, "nonsense in the file is ignored")
	_check(not Prefs.of("marks_fighters"), "a file from an older version still counts")
	Prefs.keeps = false
	Prefs.file = Prefs.FILE
	DirAccess.remove_absolute(TRY)
	Prefs._now = {}


func _leave_check() -> void:
	game.wounds.wound(Net.my_id(), 60.0)
	_check(game.wounds.strength(Net.my_id()) < 0.9, "hurt before leaving (%.2f)" % game.wounds.strength(Net.my_id()))
	await _tap(KEY_ESCAPE)
	game._leave()
	await _wait(0.5)
	_check(game._menu != null and game._pause == null and not get_tree().paused, "leaving goes to the main menu")
	_check(not Net.is_online() and game.crew.is_empty() and not game._aboard, "and nobody is left aboard")
	game._menu.settings()
	await _wait(0.2)
	await _tap(KEY_ESCAPE)
	_check(game._menu._panel == null and game._menu._box.visible, "the main menu has the settings too")
	game._menu.solo_pressed.emit("Sam")
	await _wait(1.0)
	_check(game.me() != null and game._menu == null and game.mission.on, "a new flight starts from there")
	_check(game.wounds.strength(Net.my_id()) >= 1.0, "with nobody hurt (%.2f)" % game.wounds.strength(Net.my_id()))
	_check(game.flight.shown.ground == FlightState.ROLLING, "on the runway")


func _save(what: String) -> void:
	await _wait(0.4)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(Args.text("out").path_join(what + ".jpg"), 0.9)


func _pictures() -> void:
	await _wait(2.0)
	await _tap(KEY_ESCAPE)
	await _save("pause")
	game._pause.settings()
	for i in game._pause._panel._tabs.get_tab_count():
		game._pause._panel._tabs.current_tab = i
		await _save("tab%d" % i)
	game._leave()
	await _wait(1.5)
	await _save("menu")
	game._menu.settings()
	await _save("menu_settings")
	get_tree().quit()
