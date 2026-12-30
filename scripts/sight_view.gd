class_name SightView
extends Control
## What the bombardier sees with his eye at the bombsight. The picture of the
## ground is behind this; here are the eyepiece, the cross lines, the mark where
## the bombs would fall, and a panel on either side.
##
## Set the fields below and call queue_redraw() every frame.

var impact := Vector2.ZERO           # where bombs dropped now would land, on screen
var impact_on := false               # whether that is in view
var track := PackedVector2Array()    # the line the mark will travel along, on screen
var seconds := -1.0                  # until the target reaches the mark, -1 if unknown
var doors := 0.0                     # bomb doors: 0 closed, 1 open
var bombs := 16
var steer := 0.0                     # asked of the pilot: -1 left, 1 right
var heading := 0.0                   # radians
var feet := 0.0
var mph := 0.0

const LAMP := Color(1.0, 0.80, 0.42)       # the lit marks in the sight
const PAINT := Color(0.86, 0.83, 0.72)     # lettering on the panels
const RED := Color(0.72, 0.09, 0.06)
const GREEN := Color(0.22, 0.44, 0.20)

const LENS := "shader_type canvas_item;
uniform vec2 area = vec2(1600.0, 900.0);
uniform float r = 400.0;
float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + 1.0), f.x), f.y);
}
void fragment() {
	vec2 p = (UV - 0.5) * area / r;
	float d = length(p);
	if (d > 1.11) {
		COLOR = vec4(0.012, 0.0117, 0.0108, 1.0);      // the dark of the nose
	} else {
		float soft = 1.2 / r;
		// Inside: darker to the edge, a thin bright line where the lens ends, a little dust.
		float dark = 0.10 * smoothstep(0.45, 0.85, d) + 0.72 * smoothstep(0.86, 1.0, d);
		float glint = exp(-pow((d - 0.972) * 95.0, 2.0)) * (0.30 + 0.70 * smoothstep(-0.2, 1.0, dot(p / max(d, 0.001), normalize(vec2(-0.6, -0.8)))));
		float dust = smoothstep(0.80, 1.0, noise(p * 60.0)) * smoothstep(0.55, 0.8, noise(p * 7.0 + 3.0)) * 0.10;
		vec4 inside = vec4(mix(vec3(0.0), vec3(0.42, 0.47, 0.50), glint), max(dark + dust, glint * 0.5));
		// Outside: the black metal barrel of the eyepiece, then the dark of the nose.
		float turn = atan(p.y, p.x);
		float light = pow(max(0.0, dot(p / max(d, 0.001), normalize(vec2(-0.45, -0.9)))), 2.0);
		float knurl = 0.65 + 0.35 * sin(turn * 260.0);
		float lip = exp(-pow((d - 1.018) * 120.0, 2.0)) * (0.10 + 0.36 * light);
		float grip = smoothstep(1.045, 1.05, d) * smoothstep(1.092, 1.087, d) * (0.05 + 0.15 * light) * knurl;
		float barrel = 0.022 + lip + grip;
		barrel *= 1.0 - smoothstep(1.09, 1.105, d) * 0.45;
		barrel += (noise(UV * area * 0.9) - 0.5) * 0.007;
		vec4 outside = vec4(vec3(1.0, 0.97, 0.90) * barrel, 1.0);
		COLOR = mix(inside, outside, smoothstep(1.0 - soft, 1.0 + soft, d));
	}
}"

var _lens := ColorRect.new()
var _plates: Array[Rect2] = [Rect2(), Rect2()]
var _fixed := Control.new()          # engraved lettering, drawn only when the size changes
var _live := Control.new()           # needles, lamps and warnings
var _u := 1.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	_lens.material = Report.material_of(LENS)
	for c: Control in [_lens, _fixed, _live]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(c)
	_fixed.draw.connect(_draw_fixed)
	_live.draw.connect(_draw_live)
	resized.connect(_layout)
	_layout()


## The eyepiece in screen units. Its middle is the middle of the screen.
func radius() -> float:
	return minf(size.y * 0.452, size.x * 0.5 - _plate_wide() - size.y * 0.075)


func _plate_wide() -> float:
	return minf(size.y * 0.33, size.x * 0.215)


func _layout() -> void:
	if size.y < 2.0:
		return
	var wide := _plate_wide()
	_u = wide / 300.0
	_lens.size = size
	(_lens.material as ShaderMaterial).set_shader_parameter("area", size)
	(_lens.material as ShaderMaterial).set_shader_parameter("r", radius())
	var plate := Vector2(wide, 610 * _u)
	# On a wide screen the panels stay near the eyepiece.
	var gap := minf(size.y * 0.035 + radius() * 1.0, size.x * 0.5 - wide - size.y * 0.012)
	gap = maxf(gap, radius() * 1.105 + 4.0)
	gap = minf(gap, size.x * 0.5 - wide - 2.0)
	_plates[0] = Rect2(Vector2(size.x * 0.5 - gap - wide, (size.y - plate.y) * 0.5), plate)
	_plates[1] = Rect2(Vector2(size.x * 0.5 + gap, (size.y - plate.y) * 0.5), plate)
	_fixed.size = size
	_live.size = size
	_fixed.queue_redraw()
	queue_redraw()


# ---- in the glass; the lens on top hides whatever runs past its edge ----

func _draw() -> void:
	_live.queue_redraw()
	var middle := size * 0.5
	var r := radius()
	var u := r / 400.0
	# The fine cross, etched in the glass: dark, with a light side to show on dark ground.
	for way: Vector2 in [Vector2.RIGHT, Vector2.DOWN]:
		draw_line(middle - way * r + way.orthogonal() * 1.1 * u, middle + way * r + way.orthogonal() * 1.1 * u, Color(1, 1, 0.92, 0.22), 1.0 * u, true)
		draw_line(middle - way * r, middle + way * r, Color(0.02, 0.02, 0.02, 0.85), 1.4 * u, true)
		for i in range(-9, 10):
			var tick := (9.0 if i % 5 == 0 else 5.0) * u
			var at := middle + way * r * i * 0.1
			draw_line(at - way.orthogonal() * tick, at + way.orthogonal() * tick, Color(0.02, 0.02, 0.02, 0.8), 1.2 * u, true)
	if track.size() > 1:
		draw_polyline(track, Color(0, 0, 0, 0.55), 6.0 * u, true)
		draw_polyline(track, LAMP, 2.6 * u, true)
	if impact_on:
		_draw_impact(u)


func _draw_impact(u: float) -> void:
	for pass_now in 2:
		var color := Color(0, 0, 0, 0.6) if pass_now == 0 else LAMP
		var thick := (7.0 if pass_now == 0 else 3.2) * u
		draw_arc(impact, 24 * u, 0, TAU, 48, color, thick, true)
		for i in 4:
			var way := Vector2.from_angle(PI * 0.25 + i * PI * 0.5)
			draw_line(impact + way * 24 * u, impact + way * 37 * u, color, thick, true)
		draw_circle(impact, (4.6 if pass_now == 0 else 3.0) * u, color, true, -1.0, true)


# ---- the panels ----

func _face(weight := 700) -> Font:
	return Report.face(Report.ENGRAVED, weight)


func _on_plate(which: int, x: float, y: float) -> Vector2:
	return _plates[which].position + Vector2(x, y) * _u


func _draw_fixed() -> void:
	var u := _u
	for which in 2:
		var rim := StyleBoxFlat.new()
		rim.bg_color = Color(0.088, 0.088, 0.082)
		rim.border_color = Color(0.30, 0.295, 0.27)
		rim.set_border_width_all(maxi(1, int(1.6 * u)))
		rim.set_corner_radius_all(int(9 * u))
		_fixed.draw_style_box(rim, _plates[which])
		for x: float in [15.0, 285.0]:
			for y: float in [15.0, 595.0]:
				var at := _on_plate(which, x, y)
				_fixed.draw_circle(at, 6 * u, Color(0.27, 0.265, 0.245), true, -1.0, true)
				_fixed.draw_circle(at - Vector2(1, 1) * u, 4.4 * u, Color(0.40, 0.39, 0.36), true, -1.0, true)
				var slot := Vector2.from_angle(x + y) * 5 * u
				_fixed.draw_line(at - slot, at + slot, Color(0.07, 0.07, 0.06), 1.6 * u, true)
	for word: Array in [[0, 150, 34, "BOMB DOORS"], [0, 150, 236, "BOMBS ON THE RACKS"], [1, 150, 34, "PILOT IS TOLD TO"], [1, 150, 322, "SECONDS TO TARGET"]]:
		Report.centered(_fixed, _face(), _on_plate(word[0], word[1], word[2]), word[3], 17 * u, PAINT)
	for line: Array in [[0, 210], [0, 474], [1, 296]]:
		_fixed.draw_line(_on_plate(line[0], 28, line[1]), _on_plate(line[0], 272, line[1]), Color(PAINT, 0.35), maxf(1.0, 1.2 * u))
	for i in 3:
		_fixed.draw_string(_face(), _on_plate(0, 30, 508 + i * 34), ["HEADING", "HEIGHT", "SPEED"][i], HORIZONTAL_ALIGNMENT_LEFT, -1, int(15 * u), PAINT)
	# The two dials.
	_dial(_on_plate(1, 150, 152), 88 * u)
	_dial(_on_plate(1, 150, 452), 106 * u)
	var turn := _on_plate(1, 150, 152)
	for i in range(-4, 5):
		var way := Vector2.UP.rotated(i * 0.27)
		_fixed.draw_line(turn + way * 78 * u, turn + way * (62 if i % 4 == 0 else 68) * u, PAINT, (3.0 if i % 4 == 0 else 1.6) * u, true)
	Report.centered(_fixed, _face(), turn + Vector2(-50, 28) * u, "L", 19 * u, PAINT)
	Report.centered(_fixed, _face(), turn + Vector2(50, 28) * u, "R", 19 * u, PAINT)
	var clock := _on_plate(1, 150, 452)
	for i in 60:
		var way := Vector2.UP.rotated(i * TAU / 60.0)
		_fixed.draw_line(clock + way * 97 * u, clock + way * (84 if i % 5 == 0 else 91) * u, PAINT, (2.6 if i % 5 == 0 else 1.1) * u, true)
	for i in 6:
		Report.centered(_fixed, _face(), clock + Vector2.UP.rotated(i * TAU / 6.0) * 69 * u, str(i * 10 if i > 0 else 60), 16 * u, PAINT)


func _dial(at: Vector2, r: float) -> void:
	_fixed.draw_circle(at, r + 5 * _u, Color(0.26, 0.255, 0.235), true, -1.0, true)
	_fixed.draw_arc(at, r + 3 * _u, PI * 1.0, PI * 1.75, 32, Color(0.50, 0.49, 0.45), 2.0 * _u, true)
	_fixed.draw_circle(at, r, Color(0.028, 0.028, 0.028), true, -1.0, true)


func _draw_live() -> void:
	var u := _u
	_draw_doors(u)
	# As many lamps as there are bombs, in rows that fill the plate.
	var across := 4
	while ceilf(Mission.load_size / float(across)) * 168.0 / (across + 1) > 160.0 * (4.0 / 5.0) * 1.05:
		across += 2
	var gap := 240.0 / across
	var rows := ceili(Mission.load_size / float(across))
	var down := minf(gap * 0.95, 42.0)
	for i in Mission.load_size:
		var at := _on_plate(0, 30 + gap * (i % across + 0.5), 339 - (rows - 1) * down * 0.5 + (i / across) * down)
		_lamp(at, minf(11.0, gap * 0.36) * u, Color(0.86, 0.50, 0.13), i < bombs)
	Report.centered(_live, _face(), _on_plate(0, 150, 448), "%d x %s LEFT" % [bombs, Bombs.title(Mission.kind).to_upper()] if bombs > 0 else "ALL GONE", 21 * u, PAINT)
	var numbers := ["%03d°" % (roundi(rad_to_deg(fposmod(heading, TAU))) % 360), Chart._feet(feet * Chart.FOOT), "%d mph" % roundi(mph)]
	for i in 3:
		var wide := _face().get_string_size(numbers[i], HORIZONTAL_ALIGNMENT_LEFT, -1, int(22 * u)).x
		_live.draw_string(_face(), _on_plate(0, 272, 510 + i * 34) - Vector2(wide, 0), numbers[i], HORIZONTAL_ALIGNMENT_LEFT, -1, int(22 * u), PAINT)

	# Left or right for the pilot.
	var turn := _on_plate(1, 150, 152)
	_needle(turn, clampf(steer, -1.0, 1.0) * 1.08, 72 * u, 4.0 * u)
	var word := "HOLD STEADY"
	if absf(steer) > 0.08:
		word = "TURN LEFT" if steer < 0.0 else "TURN RIGHT"
	Report.centered(_live, _face(), _on_plate(1, 150, 270), word, 22 * u, LAMP if absf(steer) > 0.08 else PAINT)

	var clock := _on_plate(1, 150, 452)
	if seconds >= 0.0:
		_needle(clock, minf(seconds, 60.0) / 60.0 * TAU, 92 * u, 3.4 * u)
		Report.centered(_live, _face(), _on_plate(1, 150, 582), "1 SECOND" if ceili(seconds) == 1 else "%d SECONDS" % ceili(seconds), 22 * u, PAINT)
	else:
		Report.centered(_live, _face(), _on_plate(1, 150, 582), "NOT IN LINE", 18 * u, Color(PAINT, 0.7))
	_draw_words()


func _draw_doors(u: float) -> void:
	var word := "OPEN"
	var color := GREEN
	if doors < 0.02:
		word = "CLOSED"
		color = RED
	elif doors < 0.98:
		word = "MOVING"
		color = Color(0.72, 0.46, 0.08)
	var place := Rect2(_on_plate(0, 40, 58), Vector2(220, 58) * u)
	_live.draw_rect(place, color.darkened(0.15))
	_live.draw_rect(place, Color(0.02, 0.02, 0.02), false, 3 * u)
	Report.centered(_live, _face(), place.get_center(), word, 32 * u, Color(0.96, 0.93, 0.84))
	# The two doors from the front, swinging down.
	var y := 140.0
	_live.draw_line(_on_plate(0, 50, y), _on_plate(0, 96, y), PAINT, 3 * u, true)
	_live.draw_line(_on_plate(0, 204, y), _on_plate(0, 250, y), PAINT, 3 * u, true)
	var swing := Vector2.RIGHT.rotated(clampf(doors, 0.0, 1.0) * 1.45) * 51 * u
	_live.draw_line(_on_plate(0, 98, y), _on_plate(0, 98, y) + swing, color.lightened(0.25), 5 * u, true)
	_live.draw_line(_on_plate(0, 202, y), _on_plate(0, 202, y) + swing * Vector2(-1, 1), color.lightened(0.25), 5 * u, true)


func _lamp(at: Vector2, r: float, color: Color, lit: bool) -> void:
	_live.draw_circle(at, r + 3.5 * _u, Color(0.27, 0.265, 0.245), true, -1.0, true)
	_live.draw_circle(at, r, color if lit else Color(0.11, 0.085, 0.06), true, -1.0, true)
	if lit:
		_live.draw_circle(at - Vector2(0.18, 0.2) * r, r * 0.5, color.lightened(0.35), true, -1.0, true)
	_live.draw_circle(at - Vector2(0.38, 0.42) * r, r * 0.17, Color(1, 1, 1, 0.75 if lit else 0.25), true, -1.0, true)


func _needle(at: Vector2, angle: float, long: float, thick: float) -> void:
	var way := Vector2.UP.rotated(angle)
	var side := way.orthogonal() * thick
	_live.draw_colored_polygon(PackedVector2Array([at - way * long * 0.2 - side * 0.7, at + way * long * 0.8 - side * 0.5, at + way * long, at + way * long * 0.8 + side * 0.5, at - way * long * 0.2 + side * 0.7]), Color(0.93, 0.90, 0.80))
	_live.draw_circle(at, thick * 2.2, Color(0.16, 0.16, 0.15), true, -1.0, true)


## Plain words in the glass, for what matters right now.
func _draw_words() -> void:
	var middle := size * 0.5
	var r := radius()
	var u := r / 400.0
	var ready := doors > 0.98 and bombs > 0
	if bombs > 0 and doors < 0.98:
		var shut := doors < 0.02
		var box := Rect2(middle + Vector2(-170, 226) * u, Vector2(340, 74) * u)
		_live.draw_rect(box, RED if shut else Color(0.62, 0.40, 0.07))
		_live.draw_rect(box.grow(-4 * u), Color(0.95, 0.92, 0.84), false, 2.0 * u)
		Report.centered(_live, _face(), box.get_center() - Vector2(0, 12) * u, "BOMB DOORS CLOSED" if shut else "DOORS OPENING", 27 * u, Color(0.97, 0.94, 0.86))
		Report.centered(_live, _face(), box.get_center() + Vector2(0, 19) * u, "Open them first. Bombs cannot fall." if shut else "Wait until they are fully open.", 15 * u, Color(0.97, 0.94, 0.86))
	if not impact_on:
		if bombs > 0:
			_words(middle + Vector2(0, -150) * u, "Bombs would fall outside this view", 19 * u)
		return
	var under := impact + Vector2(0, 58) * u
	if bombs <= 0:
		_words(under, "BOMBS AWAY", 24 * u)
	elif seconds >= 0.0 and seconds <= 1.0 and ready:
		_words(under, "DROP NOW", 34 * u)
	elif seconds >= 0.0:
		_words(under, "%d sec" % ceili(seconds), 26 * u)
	else:
		_words(under, "Bombs fall here", 18 * u)


func _words(at: Vector2, text: String, tall: float) -> void:
	var font := _face()
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(tall)).x
	var from := at + Vector2(-wide * 0.5, tall * 0.34)
	_live.draw_string_outline(font, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(tall), int(maxf(3.0, tall * 0.26)), Color(0, 0, 0, 0.75))
	_live.draw_string(font, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(tall), LAMP)
