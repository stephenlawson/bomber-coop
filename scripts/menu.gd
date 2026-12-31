class_name Menu
extends CanvasLayer
## Start screen: host, join or fly alone.

signal host_pressed(player: String)
signal join_pressed(player: String, address: String)
signal solo_pressed(player: String)
signal high_picked(yes: bool)
signal goblin_picked(yes: bool)
signal plane_picked(which: String)

const PLANES := ["b29", "b17"]
const NOTES := [
	"Fewer fighters that give up sooner, and lighter damage.",
	"Fighters soon after the coast, and now and then a fire on board.",
	"Bigger waves, close together. Expect fires and lost engines.",
	"They hardly ever let go. For a full crew that works together.",
]

var _name := LineEdit.new()
var _address := LineEdit.new()
var _message := Label.new()
var _kind := OptionButton.new()
var _plane := OptionButton.new()
var _load := OptionButton.new()
var _rear := OptionButton.new()
var _ai := OptionButton.new()
var _level := OptionButton.new()
var _rounds := OptionButton.new()
var _box := ScrollContainer.new()
var _reach := OptionButton.new()
var _panel: SettingsPanel
var _notice := UpdateNotice.new()
var _waiting := false          # for an answer from a host
var _buttons: Array[Button] = []


func _ready() -> void:
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.025, 0.02, 0.55)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	margin.add_theme_constant_override("margin_left", 110)
	add_child(margin)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.custom_minimum_size.x = 380
	box.add_theme_constant_override("separation", 7)
	# Scrolls when the window is small or the texts are large.
	_box.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	margin.add_child(_box)
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_box.custom_minimum_size.x = 398
	_box.add_child(box)
	box.add_child(_label("BOMBER CO-OP", 36, Color(0.93, 0.90, 0.80)))
	box.add_child(_label("Working title. Early prototype.", 16, Color(0.7, 0.69, 0.6)))
	box.add_child(_gap(6))
	box.add_child(_label("Your name", 15, Color(0.75, 0.74, 0.65)))
	_name.text = Args.text("name", Prefs.of("player"))
	_name.max_length = 16
	box.add_child(_name)
	for made: Dictionary in Plans.LIST:
		_kind.add_item(made.menu)
	_kind.add_item("Free flight")
	_kind.item_selected.connect(func(_which: int) -> void: high_picked.emit(wants_high()))
	_kind.custom_minimum_size.y = 36
	box.add_child(_kind)
	_plane.add_item("B-29 Superfortress")
	_plane.add_item("B-17 Flying Fortress")
	_plane.custom_minimum_size.y = 36
	_plane.item_selected.connect(func(which: int) -> void: plane_picked.emit(PLANES[which]))
	box.add_child(_plane)
	_load.custom_minimum_size.y = 36
	box.add_child(_load)
	_rear.add_item("Rear bomb bay: bombs")
	_rear.add_item("Rear bomb bay: Goblin jet fighter")
	_rear.custom_minimum_size.y = 36
	_rear.tooltip_text = "The XF-85 Goblin of 1948. A player climbs in from the gunners' cabin, drops off the trapeze, fights, and hooks on again."
	_rear.item_selected.connect(func(which: int) -> void: goblin_picked.emit(which == 1))
	box.add_child(_rear)
	for text: String in ["AI crew: green", "AI crew: trained", "AI crew: veteran", "No AI crew, players only"]:
		_ai.add_item(text)
	_ai.select(1)
	_ai.custom_minimum_size.y = 36
	_ai.tooltip_text = "The AI takes every seat without a player. Press E at a seat, or C anywhere, to take over from them."
	box.add_child(_ai)
	for i in Difficulty.LEVELS.size():
		_level.add_item("Difficulty: " + Difficulty.LEVELS[i].name)
		_level.set_item_tooltip(i, NOTES[i])
	_level.select(Difficulty.level)
	_level.tooltip_text = "How many fighters come, how soon, how long they stay, how much their hits break and how easily the plane burns. The host picks it."
	_level.custom_minimum_size.y = 36
	box.add_child(_level)
	_rounds.add_item("Ammunition: never runs out")
	_rounds.add_item("Ammunition: limited, as in the real planes")
	_rounds.select(1 if Ammo.limited else 0)
	_rounds.custom_minimum_size.y = 36
	_rounds.tooltip_text = "Every gun has the rounds the real one had, for half a minute to a bit over a minute of fire. In the B-17 somebody can carry spare boxes to the guns that run low. The B-29's turrets are only loaded again at home."
	box.add_child(_rounds)
	_reach.add_item("Friends join over the internet")
	_reach.add_item("Friends join by Wi-Fi or Tailscale only")
	_reach.custom_minimum_size.y = 36
	_reach.tooltip_text = "Over the internet: asks your router to let friends in while you host, and closes it again when you quit. Press C in the plane for the address to send them."
	box.add_child(_reach)
	box.add_child(_button("Host a flight", func() -> void: host_pressed.emit(_player())))
	box.add_child(_gap(10))
	box.add_child(_label("Host's address", 15, Color(0.75, 0.74, 0.65)))
	_address.text = Prefs.of("address")
	_address.max_length = 80
	_address.placeholder_text = "the host finds it with C"
	_address.text_submitted.connect(func(_t: String) -> void: _join())
	box.add_child(_address)
	box.add_child(_button("Join a flight", _join))
	box.add_child(_gap(10))
	box.add_child(_button("Fly without other players", func() -> void: solo_pressed.emit(_player())))
	var last := HBoxContainer.new()
	last.add_theme_constant_override("separation", 7)
	box.add_child(last)
	for b: Button in [_button("Settings", settings), _button("Quit", func() -> void: get_tree().quit())]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		last.add_child(b)
	_message.add_theme_color_override("font_color", Color(0.93, 0.70, 0.42))
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message.custom_minimum_size = Vector2(380, 60)
	box.add_child(_message)
	var version := _label(Updates.title(), 14, Color(0.7, 0.69, 0.6))
	add_child(version)
	version.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 20)
	add_child(_notice)
	Updates.changed.connect(_arrange)
	_arrange()
	Updates.check()


## The settings take the place of all the rest, and so does an update once it
## is on its way.
func _arrange() -> void:
	_box.visible = _panel == null and not Updates.busy
	_notice.visible = _panel == null and not _waiting and Updates.wanted()


func settings() -> void:
	_panel = SettingsPanel.new()
	add_child(_panel)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT, Control.PRESET_MODE_MINSIZE, 90)
	_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_arrange()
	_panel.closed.connect(func() -> void:
		_panel = null
		_arrange()
		Updates.check())         # in case it was just switched on


func _unhandled_input(event: InputEvent) -> void:
	if _panel and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_panel.close()


func _join() -> void:
	if _address.text.strip_edges().is_empty():
		say("Type the host's address first.")
		return
	join_pressed.emit(_player(), _address.text.strip_edges())


## Shows which plane is behind the menu. Friends who join get the host's.
func show_plane(which: String) -> void:
	_plane.select(PLANES.find(which))


## How many of each kind the plane takes.
func show_bombs(plane: String) -> void:
	_load.clear()
	_rear.visible = plane == "b29"
	_rear.select(1 if Goblin.wanted else 0)
	_plane.disabled = wants_high()
	for i in Bombs.ORDER:
		if Bombs.total(plane, i) == 0 or wants_high() and not Bombs.atomic(i):
			continue
		_load.add_item("Bombs: %d x %s" % [Bombs.total(plane, i), Bombs.title(i)] if not Bombs.atomic(i) else "Bomb: %s, atomic" % Bombs.title(i), i)
		_load.set_item_tooltip(_load.item_count - 1, "%s: %s. Blast reaches %d m." % [Bombs.KINDS[i].model, Bombs.KINDS[i].use, Bombs.KINDS[i].reach])
		if i == Mission.kind:
			_load.select(_load.item_count - 1)


## Which kind to take along.
func bombs() -> int:
	return _load.get_selected_id()


## 0 to 2, or -1 for none.
func ai_skill() -> int:
	return _ai.selected if _ai.selected < 3 else -1


## Whether the host wants the router opened for friends elsewhere.
func for_internet() -> bool:
	return _reach.selected == 0


func difficulty() -> int:
	return _level.selected


func limited_ammo() -> bool:
	return _rounds.selected == 1


func wants_mission() -> bool:
	return _kind.selected < Plans.LIST.size()


## Which one of Plans.LIST, or -1 for free flight.
func plan() -> int:
	return _kind.selected if wants_mission() else -1


## The B-29 with an atomic bomb. No other plane could carry one.
func wants_high() -> bool:
	return wants_mission() and Plans.is_high(_kind.selected)


func _player() -> String:
	var typed := _name.text.strip_edges()
	return typed if typed != "" else "Airman"


func say(text: String, busy := false) -> void:
	_message.text = text
	_waiting = busy
	_arrange()
	for b in _buttons:
		b.disabled = busy


func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func _gap(height: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = height
	return c


func _button(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.y = 36
	b.pressed.connect(action)
	_buttons.append(b)
	return b
