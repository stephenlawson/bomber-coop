class_name RadioSet
extends Control
## The radio operator's set, close up: the lit dial with its scale running behind a
## hair line, the signal meter, the switch between receiver and jammer, and a pad
## for what was heard. It takes the lower part of the screen, so that the cabin
## stays in view. Radio does the work, this only shows it.
##
## Everything is laid out for a window 900 high and scaled to the real one.

const WIDE := 1130.0
const CASE := Rect2(0, 0, 726, 318)
const WINDOW := Rect2(34, 34, 452, 118)
const METER := Vector2(600, 150)
const KNOB := Vector2(260, 234)
const PAD := Rect2(748, -44, 372, 376)
const SPREAD := 2600.0             # how long the whole scale is
const CREAM := Color(0.96, 0.86, 0.62)
const PRINT := Color(0.12, 0.09, 0.06)
const PAINT := Color(0.80, 0.78, 0.68)
const RED := Color(0.70, 0.10, 0.06)
const LEAD := Color(0.15, 0.15, 0.18)

const METAL := "shader_type canvas_item;
uniform vec2 area = vec2(726.0, 318.0);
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
float wrinkle(vec2 p) {
	return abs(noise(p * 0.42) - 0.5) + abs(noise(p * 0.85 + 9.0) - 0.5) * 0.6;
}
void fragment() {
	vec2 p = UV * area;
	// Black wrinkle paint: the light catches the ridges from above.
	float ridge = wrinkle(p) - wrinkle(p + vec2(0.5, 1.1));
	float light = 0.052 + 0.075 * ridge + 0.030 * (1.0 - UV.y);
	vec2 q = min(p, area - p);
	float edge = min(q.x, q.y);
	light += 0.16 * exp(-edge * 0.75) * (0.4 + 0.6 * step(p.y, p.x * 0.6));
	// Worn to the metal here and there along the edges.
	float worn = smoothstep(0.62, 0.80, noise(p * 0.11) * 0.7 + noise(p * 0.6) * 0.3) * exp(-edge * 0.10);
	vec3 c = mix(vec3(0.98, 1.0, 0.98) * light, vec3(0.34, 0.33, 0.30), worn * 0.8);
	float r = 9.0;
	vec2 k = abs(p - area * 0.5) - area * 0.5 + r;
	float out_ = length(max(k, 0.0)) + min(max(k.x, k.y), 0.0) - r;
	COLOR = vec4(c, clamp(0.5 - out_, 0.0, 1.0));
}"

var _case := ColorRect.new()
var _paper := ColorRect.new()
var _fixed := Control.new()          # screws and lettering
var _live := Control.new()
var _pencil := Control.new()
var _code := Control.new()           # the letters to key, without the grain so that they stay clear
var _u := 1.0
var _from := Vector2.ZERO
var _radio: Radio
var _needle := 0.0
var _seen: Array = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_case.material = Report.material_of(METAL)
	_paper.material = Report.material_of(Report.PAPER, {"tone": Color(0.87, 0.84, 0.74), "seed": 12.0, "wear": 0.8})
	_pencil.material = Report.material_of(Report.GRAIN, {"size": 0.8, "amount": 0.5})
	for c: Control in [_case, _fixed, _live, _paper, _pencil, _code]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(c)
	_fixed.draw.connect(_draw_fixed)
	_live.draw.connect(_draw_live)
	_pencil.draw.connect(_draw_pencil)
	_code.draw.connect(_draw_code)
	resized.connect(_layout)
	_layout()


func _layout() -> void:
	if size.y < 2.0:
		return
	# The list of keys stands to the right of it.
	_u = minf(size.y / 900.0, size.x / (WIDE + 250.0))
	_from = Vector2(minf(size.x * 0.5 - WIDE * 0.5 * _u, size.x - (WIDE + 14.0) * _u - 212.0), size.y - (CASE.size.y + 18.0) * _u)
	_case.position = _from
	_case.size = CASE.size * _u
	Report.lay(_paper, Rect2(_from + PAD.position * _u, PAD.size * _u), _u)
	for c: Control in [_fixed, _live, _pencil, _code]:
		c.position = _from
		c.scale = Vector2.ONE * _u
	_fixed.queue_redraw()
	queue_redraw()


func _draw() -> void:
	for place: Rect2 in [CASE, PAD]:
		Report.shadow(self, Rect2(_from + place.position * _u, place.size * _u), 16.0 * _u, Vector2(5, 9) * _u, 0.55)


func show_state(radio: Radio, delta: float) -> void:
	_radio = radio
	# The needle lags and trembles like a real one.
	_needle = lerpf(_needle, clampf(radio.strength() + 0.035 * randf_range(-1.0, 1.0), 0.0, 1.0), 1.0 - exp(-delta * 9.0))
	_live.queue_redraw()
	var now := [radio.copied, radio.wave, ceili(radio.due), radio.told, radio.keyed, radio.note, radio.calls, radio.escort, radio.which, radio.code, radio.radar_on(), radio.jammed, Time.get_ticks_msec() / 90 if radio.copied < 1.0 and radio.copied > 0.0 else 0]
	if now != _seen:
		_seen = now
		_pencil.queue_redraw()
		_code.queue_redraw()


func _screw(on: Control, at: Vector2, r: float, turn: float) -> void:
	on.draw_circle(at + Vector2(0.8, 1.4), r + 1.0, Color(0, 0, 0, 0.6), true, -1.0, true)
	on.draw_circle(at, r, Color(0.36, 0.35, 0.32), true, -1.0, true)
	on.draw_circle(at - Vector2(0.6, 0.9), r * 0.78, Color(0.47, 0.46, 0.42), true, -1.0, true)
	var way := Vector2.from_angle(turn) * r * 0.85
	on.draw_line(at - way, at + way, Color(0.10, 0.10, 0.09), 1.8, true)


func _draw_fixed() -> void:
	var engraved := Report.face(Report.ENGRAVED, 600)
	for i in 8:
		_screw(_fixed, Vector2([14, 340, 500, 712][i % 4], 14 if i < 4 else 304), 5.0, i * 1.7)
	# The frame of the dial's window.
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color(0.03, 0.03, 0.03)
	frame.border_color = Color(0.24, 0.24, 0.22)
	frame.set_border_width_all(3)
	frame.set_corner_radius_all(10)
	_fixed.draw_style_box(frame, WINDOW.grow(9))
	# The meter's.
	_fixed.draw_circle(METER + Vector2(1, 2), 94, Color(0, 0, 0, 0.5), true, -1.0, true)
	_fixed.draw_circle(METER, 92, Color(0.13, 0.13, 0.12), true, -1.0, true)
	_fixed.draw_arc(METER, 89, PI * 1.05, PI * 1.8, 40, Color(0.40, 0.40, 0.37), 2.0, true)
	for i in 3:
		_screw(_fixed, METER + Vector2.from_angle(PI * 0.5 + i * TAU / 3.0) * 84.0, 4.0, i * 1.1)
	Report.centered(_fixed, engraved, Vector2(METER.x, 40), "SIGNAL", 14, PAINT)
	Report.centered(_fixed, engraved, Vector2(KNOB.x, 304), "TUNING", 13, PAINT)
	Report.centered(_fixed, engraved, Vector2(110, 206), "RADIO SET", 13, Color(PAINT, 0.85))
	Report.centered(_fixed, engraved, Vector2(110, 224), "SIGNAL CORPS  U.S. ARMY", 9, Color(PAINT, 0.7))


func _draw_live() -> void:
	if _radio == null:
		return
	var jammer := _radio.which == Radio.JAMMER
	var dial: float = _radio.dials[_radio.which]
	var print_ := Report.face(Report.ENGRAVED, 600)
	# The lit scale. It runs past the hair line and darkens to both sides.
	var middle := WINDOW.get_center()
	_live.draw_rect(WINDOW, Color(0.90, 0.72, 0.42) if not jammer else Color(0.66, 0.80, 0.58))
	for side in 2:
		var edge := WINDOW.position.x if side == 0 else WINDOW.end.x
		for i in 8:
			var a := i / 8.0
			var b := (i + 1) / 8.0
			var dark := Color(0.10, 0.04, 0.0, 0.62 * pow(1.0 - a, 2.2))
			var light := Color(0.10, 0.04, 0.0, 0.62 * pow(1.0 - b, 2.2))
			var x0 := lerpf(edge, middle.x, a)
			var x1 := lerpf(edge, middle.x, b)
			_live.draw_polygon(PackedVector2Array([Vector2(x0, WINDOW.position.y), Vector2(x1, WINDOW.position.y), Vector2(x1, WINDOW.end.y), Vector2(x0, WINDOW.end.y)]), PackedColorArray([dark, light, light, dark]))
	var from := 190.0 if jammer else 3.0
	var long := 20.0 if jammer else 3.0
	var small := 0.2 if jammer else 0.02
	var here := from + dial * long
	var half := WINDOW.size.x * 0.5
	var unit := SPREAD / long
	var first := ceili((here - half / unit) / small)
	for k in range(first, floori((here + half / unit) / small) + 1):
		var value := k * small
		if value < from - 0.001 or value > from + long + 0.001:
			continue
		var x := middle.x + (value - here) * unit
		var big := k % 5 == 0
		var fade := clampf(1.0 - pow(absf(x - middle.x) / half, 4.0), 0.0, 1.0)
		_live.draw_line(Vector2(x, WINDOW.position.y + 58), Vector2(x, WINDOW.position.y + (88 if big else 74)), Color(PRINT, fade), 2.2 if big else 1.2, true)
		if big and absf(x - middle.x) < half - 22:
			Report.centered(_live, print_, Vector2(x, WINDOW.position.y + 40), ("%d" if jammer else "%.1f") % value, 19, Color(PRINT, fade))
	var mark := middle.x + (from + Radio.ESCORT_AT * long - here) * unit
	if not jammer and absf(mark - middle.x) < half - 32:
		_live.draw_colored_polygon(PackedVector2Array([Vector2(mark - 9, WINDOW.end.y - 4), Vector2(mark + 9, WINDOW.end.y - 4), Vector2(mark, WINDOW.end.y - 24)]), RED)
		Report.centered(_live, print_, Vector2(mark, WINDOW.position.y + 15), "ESCORT", 15, RED)
	Report.centered(_live, print_, Vector2(WINDOW.position.x + 34, WINDOW.end.y - 13), "MC", 13, PRINT)
	# Hair line, and the shine of the glass.
	_live.draw_line(Vector2(middle.x + 2, WINDOW.position.y), Vector2(middle.x + 2, WINDOW.end.y), Color(0, 0, 0, 0.25), 3.0, true)
	_live.draw_line(Vector2(middle.x, WINDOW.position.y), Vector2(middle.x, WINDOW.end.y), Color(0.62, 0.05, 0.02), 2.0, true)
	_live.draw_rect(Rect2(WINDOW.position, Vector2(WINDOW.size.x, 10)), Color(0, 0, 0, 0.35))
	_live.draw_colored_polygon(PackedVector2Array([WINDOW.position + Vector2(300, 0), WINDOW.position + Vector2(380, 0), WINDOW.position + Vector2(322, 118), WINDOW.position + Vector2(242, 118)]), Color(1, 1, 1, 0.05))
	_draw_meter()
	_draw_knob(dial)
	# The switch between the two sets, with a lamp for each.
	var at := Vector2(432, 236)
	Report.centered(_live, print_, at + Vector2(0, -44), "RECEIVER", 13, PAINT)
	Report.centered(_live, print_, at + Vector2(0, 66), "JAMMER", 13, PAINT)
	_live.draw_circle(at, 17, Color(0.30, 0.30, 0.28), true, -1.0, true)
	_live.draw_circle(at, 12, Color(0.12, 0.12, 0.11), true, -1.0, true)
	var tip := at + Vector2(0, 30 if jammer else -25)
	_live.draw_line(at + Vector2(2, 3), tip + Vector2(3, 5), Color(0, 0, 0, 0.5), 9.0, true)
	_live.draw_line(at, tip, Color(0.62, 0.61, 0.56), 8.0, true)
	_live.draw_circle(tip, 7.0, Color(0.80, 0.78, 0.72), true, -1.0, true)
	for i in 2:
		var lamp := at + Vector2(58, -44 + i * 110)
		var lit := (i == 1) == jammer
		var glow := Color(0.98, 0.72, 0.25) if i == 0 else Color(0.95, 0.20, 0.10)
		if lit:
			for k in 5:
				_live.draw_circle(lamp, 24.0 - k * 3.5, Color(glow, 0.06), true, -1.0, true)
		_live.draw_circle(lamp, 9, Color(0.45, 0.44, 0.40), true, -1.0, true)
		_live.draw_circle(lamp, 6.6, glow if lit else glow.darkened(0.75), true, -1.0, true)
	# The radar's own lamp comes on with the first pulse, whichever set is in use.
	if _radio.radar_on():
		var on := _radio.jammed or fposmod(Time.get_ticks_msec() / 1000.0, 0.7) < 0.4
		Report.centered(_live, print_, Vector2(METER.x, 272), "RADAR JAMMED" if _radio.jammed else "RADAR HAS US", 16, Color(0.55, 0.86, 0.42) if _radio.jammed else Color(1.0, 0.34, 0.20, 1.0 if on else 0.35))


func _draw_meter() -> void:
	_live.draw_circle(METER, 80, CREAM * Color(0.88, 0.88, 0.88), true, -1.0, true)
	_live.draw_circle(METER + Vector2(0, 6), 72, CREAM, true, -1.0, true)
	var foot := METER + Vector2(0, 42)
	for i in 11:
		var way := Vector2.from_angle(lerpf(-PI * 0.80, -PI * 0.20, i / 10.0))
		var ink := RED if i >= 8 else PRINT
		_live.draw_line(foot + way * 82, foot + way * (96 if i % 5 == 0 else 91), ink, 2.4 if i % 5 == 0 else 1.6, true)
	_live.draw_arc(foot, 82, -PI * 0.80, -PI * 0.32, 24, PRINT, 1.4, true)
	_live.draw_arc(foot, 82, -PI * 0.32, -PI * 0.20, 12, RED, 3.0, true)
	var way := Vector2.from_angle(lerpf(-PI * 0.80, -PI * 0.20, _needle))
	_live.draw_line(foot + Vector2(3, 4), foot + way * 88 + Vector2(3, 4), Color(0, 0, 0, 0.22), 3.0, true)
	_live.draw_line(foot, foot + way * 90, Color(0.05, 0.05, 0.05), 2.2, true)
	_live.draw_circle(foot, 11, Color(0.08, 0.08, 0.08), true, -1.0, true)
	_live.draw_arc(METER, 80, 0, TAU, 60, Color(0, 0, 0, 0.55), 4.0, true)


func _draw_knob(dial: float) -> void:
	_live.draw_circle(KNOB + Vector2(3, 6), 52, Color(0, 0, 0, 0.5), true, -1.0, true)
	_live.draw_circle(KNOB, 50, Color(0.10, 0.10, 0.095), true, -1.0, true)
	var turned := dial * TAU * 6.0
	for i in 36:
		var way := Vector2.from_angle(turned + i * TAU / 36.0)
		var light := clampf(way.dot(Vector2(-0.5, -0.85)), 0.0, 1.0)
		_live.draw_line(KNOB + way * 43, KNOB + way * 50, Color(0.12, 0.12, 0.115).lerp(Color(0.42, 0.42, 0.39), light), 3.4, true)
	_live.draw_circle(KNOB, 40, Color(0.075, 0.075, 0.07), true, -1.0, true)
	_live.draw_arc(KNOB, 39, PI * 1.05, PI * 1.75, 30, Color(0.34, 0.34, 0.31), 1.6, true)
	var dimple := KNOB + Vector2.from_angle(turned) * 25.0
	_live.draw_circle(dimple, 8.5, Color(0.03, 0.03, 0.03), true, -1.0, true)
	_live.draw_arc(dimple, 8.0, 0.1, PI * 0.9, 16, Color(0.28, 0.28, 0.26), 1.4, true)


func _draw_pencil() -> void:
	if _radio == null:
		return
	var r := _radio
	var hand := Report.hand()
	var printed := Report.face(Report.PRINTED, 700)
	var x := PAD.position.x + 24
	var y := PAD.position.y
	var wide := PAD.size.x - 40
	Report.centered(_pencil, printed, Vector2(PAD.get_center().x, y + 26), "RADIO LOG", 17, Report.INK)
	for i in 10:
		_pencil.draw_line(Vector2(PAD.position.x + 14, y + 72 + i * 32), Vector2(PAD.end.x - 14, y + 72 + i * 32), Color(0.32, 0.40, 0.50, 0.35), 1.0, true)
	var put := func(row: float, text: String, color := LEAD, tall := 19) -> void:
		_pencil.draw_string(hand, Vector2(x, y + 66 + row * 32), text, HORIZONTAL_ALIGNMENT_LEFT, wide, tall, color)
	# What their controller says.
	if r.wave.is_empty():
		put.call(0, "Nothing from their fighters" if not r.radar_on() else "Their radar has us")
		put.call(1, "" if not r.radar_on() else ("Q  the jammer" if r.which == Radio.RECEIVER else "Keep the needle in the red"))
	elif r.copied <= 0.0:
		put.call(0, "Their controller is talking")
		put.call(1, "Turn the dial and find the voice" if r.which == Radio.RECEIVER else "Q  back to the receiver")
	else:
		var text := "%d fighter%s" % [r.wave.many, "" if r.wave.many == 1 else "s"]
		put.call(0, _garbled(text, r.copied))
		put.call(1, _garbled("from " + Combat.bearing(r.wave.from), r.copied * 1.25 - 0.25))
		if r.copied >= 1.0:
			put.call(2, "coming in" + (", %d seconds" % ceili(r.due) if r.due > 1.0 else ", now") if r.due >= 0.0 else "still forming up", Color(0.45, 0.10, 0.08))
			put.call(3, "The crew knows" if r.told else "T  tell the crew", LEAD if r.told else Color(0.10, 0.18, 0.52))
		else:
			put.call(2, "Hold it there...")
	# The call for our own fighters.
	_pencil.draw_line(Vector2(x, y + 66 + 3.45 * 32), Vector2(x + wide, y + 68 + 3.45 * 32), Color(LEAD, 0.7), 1.6, true)
	if r.escort == Radio.COMING:
		put.call(4.4, "Our fighters are on the way")
	elif r.escort == Radio.HERE:
		put.call(4.4, "Our fighters are with us")
	elif r.calls <= 0:
		put.call(4.4, "No more escort today")
	else:
		put.call(4.4, "Escort: %d call%s left. Key:" % [r.calls, "" if r.calls == 1 else "s"])
		put.call(7.0, "on the ESCORT mark, click short and long", Color(LEAD, 0.8), 15)
	if r.note != "":
		put.call(8.2, r.note, Color(0.55, 0.10, 0.07), 17)


## The call: each letter with its dots and dashes, dark blue once they are keyed.
func _draw_code() -> void:
	if _radio == null or _radio.escort != Radio.NONE or _radio.calls <= 0:
		return
	var printed := Report.face(Report.PRINTED, 700)
	var at := PAD.position + Vector2(36, 66 + 5.75 * 32)
	var done := 0
	for letter: String in _radio.code:
		_code.draw_string(printed, at + Vector2(0, -8), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, LEAD)
		var to := at + Vector2(0, 7)
		for one: String in Radio.MORSE[letter]:
			var long := 8.0 if one == "." else 24.0
			var sent := done < _radio.keyed.length()
			_code.draw_rect(Rect2(to - Vector2(0, 4), Vector2(long, 8)), Color(0.10, 0.18, 0.62) if sent else Color(LEAD, 0.50))
			to.x += long + 6.0
			done += 1
		at.x += 112


## Letters come through one after the other, with rubbish in between.
func _garbled(text: String, part: float) -> String:
	if part >= 1.0:
		return text
	var out := ""
	for i in text.length():
		var luck := absf(sin(i * 12.9898 + text.length() * 78.233)) * 43758.5
		out += text[i] if fposmod(luck, 1.0) < part or text[i] == " " else ".-~*"[(Time.get_ticks_msec() / 90 + i * 7) % 4]
	return out
