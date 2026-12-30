class_name SettingsPanel
extends PanelContainer
## The settings, in tabs. Everything works at once, so you see and hear what a
## change does. The main menu and the Esc menu both show it.

signal closed

const KEYS := [
	["Mouse", "Look, aim"], ["W A S D", "Walk, or fly"], ["Shift", "Hurry, or more throttle"], ["Ctrl", "Less throttle"],
	["E", "Take or leave a seat, use what you look at"], ["Left button", "Fire"], ["Right button", "Look closer, aim"],
	["Q", "Next turret"], ["T", "Turret switch, or pass on a radio message"], ["F", "Bombsight, chart or headset"],
	["B", "Bomb bay doors"], ["G", "Wheels"], ["Space", "Brakes, or the Morse key"], ["J", "Hold: drop all bombs at once"],
	["L", "Load other bombs, on the ground"], ["X", "Put out an engine fire"], ["H", "Hold: bandage"], ["1", "Pistol"], ["R", "Reload the pistol"],
	["C", "Crew list, and the address for friends"], ["Tab", "Briefing"], ["P", "Outline of the plane"], ["M", "Fighter markers"],
	["F2", "Host: fighters on or off"], ["F3", "Speed and connection details"], ["F11", "Full screen"], ["Esc", "Menu"],
]

var _tabs := TabContainer.new()
var _knobs := {}               # key -> how to show its value
var _back := Button.new()


func _ready() -> void:
	_fit()
	get_viewport().size_changed.connect(_fit)
	add_theme_stylebox_override("panel", back(26))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	add_child(box)
	var title := Label.new()
	title.text = "SETTINGS"
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color(0.93, 0.90, 0.80))
	box.add_child(title)
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tabs.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	box.add_child(_tabs)
	var lists := {}
	for key: String in Prefs.ALL:
		var about: Array = Prefs.ALL[key]
		if about[0] == "":
			continue
		if not lists.has(about[0]):
			lists[about[0]] = _page(about[0])
		if key == "quality":
			(lists[about[0]] as VBoxContainer).add_child(HSeparator.new())
		_add_row(lists[about[0]], key, about)
	_add_keys()
	var low := HBoxContainer.new()
	low.add_theme_constant_override("separation", 12)
	box.add_child(low)
	_back.text = "Back"
	_back.custom_minimum_size = Vector2(200, 42)
	_back.pressed.connect(close)
	low.add_child(_back)
	var usual := Button.new()
	usual.text = "Reset all settings"
	usual.custom_minimum_size = Vector2(200, 42)
	usual.pressed.connect(Prefs.reset)
	low.add_child(usual)
	Prefs.changed.connect(_show)
	_back.grab_focus()


## As tall as the longest tab needs, if the window has room for it.
func _fit() -> void:
	custom_minimum_size = Vector2(760, minf(735.0, get_viewport_rect().size.y - 30.0))
	reset_size()


static func back(edge: int) -> StyleBoxFlat:
	var out := StyleBoxFlat.new()
	out.bg_color = Color(0.085, 0.092, 0.082, 0.93)
	out.border_color = Color(0.93, 0.90, 0.80, 0.16)
	out.set_border_width_all(1)
	out.set_corner_radius_all(4)
	out.set_content_margin_all(edge)
	return out


func close() -> void:
	Prefs.save()
	closed.emit()
	queue_free()


func _page(title: String) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.name = title
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_tabs.add_child(scroll)
	var edge := MarginContainer.new()
	edge.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side: String in ["margin_top", "margin_right"]:
		edge.add_theme_constant_override(side, 14)
	scroll.add_child(edge)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 6)
	edge.add_child(list)
	return list


func _add_row(list: VBoxContainer, key: String, about: Array) -> void:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 36
	row.tooltip_text = about[4]
	row.add_theme_constant_override("separation", 14)
	list.add_child(row)
	var name_ := Label.new()
	name_.text = about[1]
	name_.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_.add_theme_color_override("font_color", Color(0.90, 0.88, 0.79))
	row.add_child(name_)
	var can: Variant = about[3]
	if can is Array:
		var value := Label.new()
		value.custom_minimum_size.x = 52
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var slider := HSlider.new()
		slider.min_value = can[0]
		slider.max_value = can[1]
		slider.step = 1 if key == "fov" else 5
		slider.custom_minimum_size.x = 250
		slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		slider.value_changed.connect(func(to: float) -> void: Prefs.put(key, int(to)))
		row.add_child(slider)
		row.add_child(value)
		_knobs[key] = func(to: Variant) -> void:
			slider.set_value_no_signal(to)
			value.text = "%d°" % to if key == "fov" else "%d%%" % to
	elif can is Dictionary:
		var pick := OptionButton.new()
		pick.custom_minimum_size.x = 180
		var kinds: Array = can.keys()
		for kind: Variant in kinds:
			pick.add_item(can[kind])
		if key == "quality":        # only shows, there is nothing to set
			pick.set_item_disabled(kinds.find("own"), true)
		pick.item_selected.connect(func(which: int) -> void: Prefs.put(key, kinds[which]))
		row.add_child(pick)
		_knobs[key] = func(to: Variant) -> void: pick.select(kinds.find(to))
	else:
		var tick := CheckButton.new()
		tick.toggled.connect(func(on: bool) -> void: Prefs.put(key, on))
		tick.add_theme_color_override("font_color", Color(0.62, 0.61, 0.54))
		tick.add_theme_color_override("button_unchecked_color", Color(1.9, 1.9, 1.8))
		row.add_child(tick)
		_knobs[key] = func(to: Variant) -> void: _flick(tick, to)
	_show(key)


func _show(key: String) -> void:
	if _knobs.has(key):
		_knobs[key].call(Prefs.of(key))


func _flick(tick: CheckButton, on: bool) -> void:
	tick.set_pressed_no_signal(on)
	tick.text = "On" if on else "Off"


func _add_keys() -> void:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 26)
	grid.add_theme_constant_override("v_separation", 5)
	_page("Keys").add_child(grid)
	for pair: Array in KEYS:
		for i in 2:
			var text := Label.new()
			text.text = pair[i]
			text.add_theme_color_override("font_color", Color(1.0, 0.80, 0.42) if i == 0 else Color(0.90, 0.88, 0.79))
			grid.add_child(text)
