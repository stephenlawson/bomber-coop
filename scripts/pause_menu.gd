class_name PauseMenu
extends CanvasLayer
## What Esc shows during a flight. Alone, the flight stands still meanwhile.

signal back
signal leave

var note := ""
var leave_text := "Leave the flight"

var _box: PanelContainer
var _panel: SettingsPanel


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.025, 0.02, 0.35)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	_box = PanelContainer.new()
	_box.add_theme_stylebox_override("panel", SettingsPanel.back(30))
	_center(_box)
	var list := VBoxContainer.new()
	list.custom_minimum_size.x = 340
	list.add_theme_constant_override("separation", 10)
	_box.add_child(list)
	var text := Label.new()
	text.text = note
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.add_theme_color_override("font_color", Color(0.75, 0.74, 0.65))
	list.add_child(text)
	_button(list, "Back to the flight", func() -> void: back.emit()).grab_focus()
	_button(list, "Settings", settings)
	_sure(list, leave_text, func() -> void: leave.emit())
	_sure(list, "Quit the game", func() -> void: get_tree().quit())


func settings() -> void:
	_box.visible = false
	_panel = SettingsPanel.new()
	_center(_panel)
	_panel.closed.connect(func() -> void:
		_panel = null
		_box.visible = true
		(_box.get_child(0).get_child(1) as Button).grab_focus())


func _center(what: Control) -> void:
	add_child(what)
	what.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	what.grow_horizontal = Control.GROW_DIRECTION_BOTH
	what.grow_vertical = Control.GROW_DIRECTION_BOTH


func _button(list: VBoxContainer, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.y = 44
	b.pressed.connect(action)
	list.add_child(b)
	return b


## Asks once more, a flight takes too long to lose to a slip.
func _sure(list: VBoxContainer, text: String, action: Callable) -> void:
	var b := _button(list, text, func() -> void: pass)
	b.pressed.connect(func() -> void:
		if b.text == text:
			b.text = "Sure? Click again"
		else:
			action.call())
	b.focus_exited.connect(func() -> void: b.text = text)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		if _panel:
			_panel.close()
		else:
			back.emit()
