class_name Hud
extends CanvasLayer

var _prompt := Label.new()
var _status := Label.new()
var _debug := Label.new()
var _notice := Label.new()
var _task := Label.new()
var _corner := Label.new()
var _crew := Label.new()
var _table := Label.new()
var _table_back := PanelContainer.new()
var _notice_left := 0.0
var _signs := Control.new()
var card := PlaneCard.new()
var _foes := []            # see game._foe_marks
var _marks := []           # [where, name, whether E means this one, how bright]


func _ready() -> void:
	_signs.set_anchors_preset(Control.PRESET_FULL_RECT)
	_signs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_signs.draw.connect(_draw_signs)
	add_child(_signs)
	_style(_prompt, 20, HORIZONTAL_ALIGNMENT_CENTER)
	_prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_KEEP_SIZE, 90)
	_prompt.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_style(_status, 18, HORIZONTAL_ALIGNMENT_LEFT)
	_status.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_KEEP_SIZE, 28)
	_status.grow_vertical = Control.GROW_DIRECTION_BEGIN
	card.visible = false
	add_child(card)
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
	_style(_table, 17, HORIZONTAL_ALIGNMENT_LEFT)
	remove_child(_table)
	var shade := StyleBoxFlat.new()
	shade.bg_color = Color(0.03, 0.035, 0.03, 0.72)
	shade.set_content_margin_all(18)
	_table_back.add_theme_stylebox_override("panel", shade)
	_table_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_table_back.add_child(_table)
	_table_back.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT, Control.PRESET_MODE_KEEP_SIZE, 28)
	_table_back.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_table_back.grow_vertical = Control.GROW_DIRECTION_BOTH
	_table_back.visible = false
	add_child(_table_back)
	_debug.position = Vector2(28, 62)
	_debug.visible = Args.has("debug") or Prefs.of("numbers")
	Prefs.changed.connect(func(key: String) -> void:
		if key == "numbers":
			_debug.visible = Prefs.of(key))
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


## Black for a moment, when time passes that nobody needs to see.
func blink() -> void:
	var dark := ColorRect.new()
	dark.color = Color.BLACK
	dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dark)
	var fade := create_tween()
	fade.tween_interval(0.5)
	fade.tween_property(dark, "color:a", 0.0, 1.2)
	fade.tween_callback(dark.queue_free)


func prompt(text: String) -> void:
	_prompt.text = text


func status(text: String) -> void:
	_status.text = text


## The outline of the plane, above the status. Nobody: leave it out.
func plane(game: Node, member: CrewMember, delta: float) -> void:
	card.visible = member != null
	if card.visible:
		var lines := _status.get_minimum_size().y + 10.0 if _status.text != "" else 0.0
		card.show_plane(game, member, 24.0 + lines, delta)


func notice(text: String) -> void:
	_notice.text = text
	_notice_left = 5.0


## Names on the seats and doorways around you.
func marks(what: Array) -> void:
	if what.is_empty() and _marks.is_empty():
		return
	_marks = what
	_signs.queue_redraw()


func foes(what: Array) -> void:
	if what.is_empty() and _foes.is_empty():
		return
	_foes = what
	_signs.queue_redraw()


func _draw_foes(font: Font) -> void:
	var labels := 0
	for foe: Array in _foes:
		var at: Vector2 = foe[0]
		var way: Vector2 = foe[2]
		var near := clampf(1.0 - float(foe[3]) / 3000.0, 0.0, 1.0)
		var color := Color(1.0, 0.36, 0.22, 0.60 + 0.35 * near) if foe[4] else Color(0.96, 0.84, 0.55, 0.40 + 0.35 * near)
		if foe.size() > 7:
			color = Color(foe[7], 0.80)
		var shade := Color(0, 0, 0, 0.55 * color.a)
		var under := Vector2(0, 16)
		if way == Vector2.ZERO:
			# Four corners around it, never smaller than the eye can find.
			var half := maxf(float(foe[1]) * 1.15, 16.0)
			var tall := maxf(half * 0.62, 13.0)
			for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var c := at + corner * Vector2(half, tall)
				var line := PackedVector2Array([c - Vector2(corner.x * minf(half * 0.45, 16.0), 0), c, c - Vector2(0, corner.y * minf(tall * 0.5, 12.0))])
				_signs.draw_polyline(line, shade, 5.0, true)
				_signs.draw_polyline(line, color, 2.4, true)
			under = Vector2(0, tall + 16.0)
		else:
			var long := 28.0 + 12.0 * near
			var side := way.orthogonal() * long * 0.42
			var shape := PackedVector2Array([at + way * long * 0.6, at - way * long * 0.4 + side, at - way * long * 0.15, at - way * long * 0.4 - side])
			_signs.draw_colored_polygon(shape, color)
			shape.append(shape[0])
			_signs.draw_polyline(shape, shade, 2.0, true)
			under = -way * 38.0 + Vector2(0, 5)
		# How far, for the closest few.
		if labels < 4 or foe[4] or foe.size() > 6:
			labels += 1
			var text: String = foe[6] if foe.size() > 6 else "%d yd" % (roundi(float(foe[3]) * 1.0936 / 50.0) * 50) + ("  x%d" % foe[5] if foe[5] > 1 else "")
			var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
			under.x -= way.x * wide * 0.4      # clear of an arrow that points sideways
			var from := at + under - Vector2(wide * 0.5, 0)
			_signs.draw_string_outline(font, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 5, shade)
			_signs.draw_string(font, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, color)


func _draw_signs() -> void:
	var font := ThemeDB.fallback_font
	_draw_foes(font)
	for mark: Array in _marks:
		if not mark[2] and not Prefs.of("names"):
			continue
		var at: Vector2 = mark[0]
		var color := Color(1.0, 0.80, 0.42) if mark[2] else Color(0.93, 0.91, 0.82, mark[3])
		var tall := 19 if mark[2] else 15
		var shade := Color(0, 0, 0, 0.65 * color.a)
		_signs.draw_circle(at, 6.5 if mark[2] else 4.0, shade, true, -1.0, true)
		_signs.draw_circle(at, 4.5 if mark[2] else 2.6, color, true, -1.0, true)
		if mark[2]:
			_signs.draw_arc(at, 12.0, 0.0, TAU, 40, shade, 4.0, true)
			_signs.draw_arc(at, 12.0, 0.0, TAU, 40, color, 2.0, true)
		var text: String = ("E   " if mark[2] else "") + mark[1]
		var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, tall).x
		var from := at + Vector2(-wide * 0.5, -20.0 if mark[2] else -11.0)
		_signs.draw_string_outline(font, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, tall, 5, shade)
		_signs.draw_string(font, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, tall, color)


## The current step of the mission.
func task(text: String) -> void:
	_task.text = text


## Crewmates who need help.
func crew(text: String) -> void:
	_crew.text = text


## Who sits where. Nothing hides it.
func table(text: String) -> void:
	_table_back.visible = text != ""
	if _table.text != text:
		_table.text = text
		_table_back.reset_size()


## A hint that stays clear of the chart.
func corner(text: String) -> void:
	_corner.text = text


func debug(text: String) -> void:
	_debug.text = text
