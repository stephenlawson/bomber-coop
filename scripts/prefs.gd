extends Node
## What a player likes, kept from one evening to the next: sound, picture,
## mouse and what is on the screen. Autoloaded as Prefs. Only for this PC,
## friends never get any of it.
##   ... -- --prefs=fov:90,sunbeams:false     tries values without keeping them

signal changed(key: String)

const FILE := "user://settings.cfg"
const TESTS := ["mute", "bot", "shots", "snap", "motion", "keys", "battle", "report", "ai-watch", "speed", "watch", "prefs", "no-marks", "update-server"]
const PICTURE := ["scale", "smooth", "shadows", "sunbeams", "corners"]
## What each quality means, in the order of PICTURE.
const QUALITY := {
	"low": [70, 1, 0, false, false],
	"medium": [85, 2, 1, true, false],
	"high": [100, 3, 1, true, true],
	"best": [100, 3, 2, true, true],
}

## Every setting: tab, name, usual value and what it can be. Two numbers are the
## ends of a slider, a dictionary is a list to pick from.
const ALL := {
	"loud": ["Sound", "Everything", 100, [0, 100], ""],
	"loud_engines": ["Sound", "Engines and wind", 100, [0, 100], "The four engines you sit between."],
	"loud_battle": ["Sound", "Guns, flak, fighters and fire", 100, [0, 100], ""],
	"loud_radio": ["Sound", "Radio", 100, [0, 100], "Voices, Morse and static in the radio operator's headset."],
	"quiet_away": ["Sound", "Silent while you use another window", false, null, ""],
	"full_screen": ["Picture", "Full screen", false, null, "F11 switches it at any time."],
	"vsync": ["Picture", "Wait for the screen (V-Sync)", true, null, "Stops the picture from tearing. Off reacts a touch faster."],
	"most_frames": ["Picture", "Most frames a second", 0, {0: "No limit", 30: "30", 60: "60", 90: "90", 120: "120", 144: "144", 165: "165", 240: "240"}, "A limit keeps the PC cooler and quieter."],
	"bright": ["Picture", "Brightness", 100, [70, 140], ""],
	"fov": ["Picture", "Field of view", 74, [60, 95], "How much you see at once. Wider can help against motion sickness."],
	"quality": ["Picture", "Quality", "high", {"low": "Low", "medium": "Medium", "high": "High", "best": "Very high", "own": "Your own mix"}, "Sets the five below in one go. Lower it if the game stutters."],
	"scale": ["Picture", "Sharpness of the 3D picture", 100, [50, 100], "Lower draws fewer dots and runs a lot faster. Texts stay sharp."],
	"smooth": ["Picture", "Smooth edges", 3, {0: "Off", 1: "Simple", 2: "Good", 3: "Best"}, ""],
	"shadows": ["Picture", "Shadows", 1, {0: "Low", 1: "High", 2: "Very high"}, ""],
	"sunbeams": ["Picture", "Sunbeams in the cabin", true, null, "Light that shows in the dusty air, also through bullet holes."],
	"corners": ["Picture", "Soft shade in corners", true, null, ""],
	"mouse": ["Mouse and flying", "Mouse speed", 100, [20, 300], ""],
	"mouse_aim": ["Mouse and flying", "Mouse speed while aiming", 100, [20, 300], "On top of the one above, while you hold the right button."],
	"mouse_flip": ["Mouse and flying", "Mouse up looks down", false, null, ""],
	"stick_flip": ["Mouse and flying", "W pulls the nose up", false, null, "Usually W pushes the wheel forward and the nose goes down, like in the real plane."],
	"shake": ["Mouse and flying", "Shaking of the view", 100, [0, 100], "From engines, guns, hits and rough ground."],
	"text": ["On screen", "Size of texts", 100, {80: "80%", 90: "90%", 100: "100%", 115: "115%", 130: "130%"}, ""],
	"marks_fighters": ["On screen", "Mark the fighters", true, null, "M switches it during the flight."],
	"plane_card": ["On screen", "Outline of the plane and crew", true, null, "P switches it during the flight."],
	"names": ["On screen", "Names on seats and doorways", true, null, "The one you would get with E always shows."],
	"numbers": ["On screen", "Speed and connection details", false, null, "F3 switches it during the flight."],
	"updates": ["On screen", "Check for updates", true, null, "Asks GitHub for a newer version when the game starts. Nothing is downloaded before you say so."],
	"player": ["", "", "Airman"],
	"address": ["", "", ""],
}

var keeps := false             # whether changes go to the file
var file := FILE

var _now := {}
var _away := false
var _unsaved := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for title: String in ["Engines", "Battle", "Radio"]:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, title)
	keeps = DisplayServer.get_name() != "headless" and not OS.has_feature("movie")
	for test: String in TESTS:
		keeps = keeps and not Args.has(test)
	if keeps:
		read()
	for pair in Args.text("prefs").split(",", false):
		var value: Variant = str_to_var(pair.get_slice(":", 1))
		put(pair.get_slice(":", 0), value if value != null else pair.get_slice(":", 1))
	if Args.has("no-marks"):
		_now.marks_fighters = false
	for key: String in ALL:
		_apply(key)


func of(key: String) -> Variant:
	return _now.get(key, ALL[key][2])


func put(key: String, value: Variant) -> void:
	if of(key) == value:
		return
	_now[key] = value
	if key == "quality" and QUALITY.has(value):
		for i in PICTURE.size():
			_set_one(PICTURE[i], QUALITY[value][i])
	elif key in PICTURE:
		_now.quality = _quality()
		changed.emit("quality")
	_apply(key)
	changed.emit(key)
	_unsaved = 0.4


func flip(key: String) -> bool:
	put(key, not of(key))
	return of(key)


## Back to how the game comes. Your name and the host's address stay.
func reset() -> void:
	for key: String in ALL:
		if ALL[key][0] != "":
			_set_one(key, ALL[key][2])
	_unsaved = 0.4


func _set_one(key: String, value: Variant) -> void:
	if of(key) != value:
		_now[key] = value
		_apply(key)
		changed.emit(key)


func _quality() -> String:
	var mix := PICTURE.map(func(key: String) -> Variant: return of(key))
	for title: String in QUALITY:
		if QUALITY[title] == mix:
			return title
	return "own"


# --- the file ---------------------------------------------------------------

func read() -> void:
	var kept := ConfigFile.new()
	if kept.load(file) != OK:
		return
	for key: String in ALL:
		if kept.has_section_key("view", key) and _fits(key, kept.get_value("view", key)):
			_now[key] = kept.get_value("view", key)
	_now.quality = _quality()


## Whether a value from the file makes sense, in case somebody edited it.
func _fits(key: String, value: Variant) -> bool:
	if typeof(value) != typeof(ALL[key][2]):
		return false
	if value is String and ALL[key][0] == "":
		return (value as String).length() <= 80
	var can: Variant = ALL[key][3]
	if can is Array:
		return value >= can[0] and value <= can[1]
	return can == null or (can as Dictionary).has(value)


func save() -> void:
	_unsaved = 0.0
	if not keeps:
		return
	var kept := ConfigFile.new()
	for key: String in _now:
		kept.set_value("view", key, _now[key])
	kept.save(file)


func _process(delta: float) -> void:
	if _unsaved > 0.0:
		_unsaved -= delta
		if _unsaved <= 0.0:
			save()


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_FOCUS_IN:
			_away = what == NOTIFICATION_APPLICATION_FOCUS_OUT
			if is_node_ready():
				_apply("loud")
		NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_EXIT_TREE:
			if _unsaved > 0.0:
				save()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.pressed and not event.echo and event.physical_keycode == KEY_F11:
		flip("full_screen")
		get_viewport().set_input_as_handled()


# --- putting them to work ---------------------------------------------------

## The mouse, as the player likes it. Zoomed in, the same move turns you less.
func turn(by: Vector2, wide: float, aiming: bool) -> Vector2:
	var fast: float = 0.0022 * minf(wide / 74.0, 1.0) * of("mouse") / 100.0 * (of("mouse_aim") / 100.0 if aiming else 1.0)
	return Vector2(by.x, -by.y if of("mouse_flip") else by.y) * fast


func _apply(key: String) -> void:
	match key:
		"loud", "quiet_away":
			_loudness("Master", 0 if _away and of("quiet_away") else of("loud"))
		"loud_engines":
			_loudness("Engines", of(key))
		"loud_battle":
			_loudness("Battle", of(key))
		"loud_radio":
			_loudness("Radio", of(key))
	if DisplayServer.get_name() == "headless":
		return
	var screen := get_viewport()
	match key:
		"full_screen":
			var full := DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]
			if of(key) != full:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if of(key) else DisplayServer.WINDOW_MODE_WINDOWED)
		"vsync":
			var way := DisplayServer.VSYNC_ENABLED if of(key) else DisplayServer.VSYNC_DISABLED
			# The speed test turns it off by itself.
			if DisplayServer.window_get_vsync_mode() != way and not Args.has("speed"):
				DisplayServer.window_set_vsync_mode(way)
		"most_frames":
			if keeps:
				Engine.max_fps = of(key)
		"scale":
			screen.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if of(key) < 100 else Viewport.SCALING_3D_MODE_BILINEAR
			screen.scaling_3d_scale = of(key) / 100.0
		"smooth":
			screen.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][of(key)]
			screen.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if of(key) > 0 else Viewport.SCREEN_SPACE_AA_DISABLED
		"shadows":
			RenderingServer.directional_shadow_atlas_set_size([2048, 4096, 8192][of(key)], true)
			RenderingServer.directional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM, RenderingServer.SHADOW_QUALITY_SOFT_HIGH][of(key)])
		"text":
			get_window().content_scale_factor = of(key) / 100.0


## A slider at half sounds about half as loud.
func _loudness(bus: String, percent: int) -> void:
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(bus), linear_to_db(maxf(pow(percent / 100.0, 2.0), 0.0001)))
