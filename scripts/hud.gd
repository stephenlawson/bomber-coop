class_name Hud
extends CanvasLayer

var _prompt := Label.new()
var _status := Label.new()
var _debug := Label.new()
var _notice := Label.new()
var _task := Label.new()
var _corner := Label.new()
var _crew := Label.new()
var _notice_left := 0.0


func _ready() -> void:
	_style(_prompt, 20, HORIZONTAL_ALIGNMENT_CENTER)
	_prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_KEEP_SIZE, 90)
	_prompt.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_style(_status, 18, HORIZONTAL_ALIGNMENT_LEFT)
	_status.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_KEEP_SIZE, 28)
	_status.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_style(_debug, 15, HORIZONTAL_ALIGNMENT_LEFT)
	_style(_task, 19, HORIZONTAL_ALIGNMENT_LEFT)
	_task.position = Vector2(28, 22)
	_style(_corner, 16, HORIZONTAL_ALIGNMENT_RIGHT)
	_corner.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_KEEP_SIZE, 24)
	_corner.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_corner.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_style(_crew, 17, HORIZONTAL_ALIGNMENT_RIGHT)
	_crew.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_KEEP_SIZE, 24)
	_crew.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_debug.position = Vector2(28, 62)
	_debug.visible = Args.has("debug")
	_style(_notice, 20, HORIZONTAL_ALIGNMENT_CENTER)
	_notice.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_KEEP_SIZE, 60)
	_notice.grow_horizontal = Control.GROW_DIRECTION_BOTH


func _style(l: Label, size: int, align: HorizontalAlignment) -> void:
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color(0.93, 0.91, 0.82))
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("shadow_offset_x", 1)
	l.add_theme_constant_override("shadow_offset_y", 1)
	l.horizontal_alignment = align
	add_child(l)


func _process(delta: float) -> void:
	_notice_left -= delta
	_notice.modulate.a = clampf(_notice_left, 0.0, 1.0)


func prompt(text: String) -> void:
	_prompt.text = text


func status(text: String) -> void:
	_status.text = text


func notice(text: String) -> void:
	_notice.text = text
	_notice_left = 5.0


## The current step of the mission.
func task(text: String) -> void:
	_task.text = text


## Crewmates who need help.
func crew(text: String) -> void:
	_crew.text = text


## A hint that stays clear of the chart.
func corner(text: String) -> void:
	_corner.text = text


func toggle_debug() -> void:
	_debug.visible = not _debug.visible


func debug(text: String) -> void:
	_debug.text = text
