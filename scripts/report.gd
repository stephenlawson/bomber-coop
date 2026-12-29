class_name Report
extends Control
## A typed sheet on a clipboard: the briefing before the mission and the result
## after it. Also holds the paper, pencil and lettering the chart and the
## bombsight share.

const BRIEFING := [
	"MISSION BRIEFING",
	"TARGET: Aircraft engine works on the coast. Long shop roofs beside the harbor and its piers.",
	"ROUTE: Steer 025 out. Steer 205 to come home. Three small islands lie along the way.",
	"DISTANCE: 20 miles each way, about 6 minutes.",
	"ALTITUDE: 4,000 ft over the target.",
	"BOMBS: 16 high explosive, 500 lb each.",
	"",
	"CREW",
	"PILOT: Take off to the north, hold the heading, bring her home.",
	"NAVIGATOR: Read the chart and call the heading to steer.",
	"BOMBARDIER: Open the doors, line up the works, drop.",
	"ENGINEER: Watch the engines.",
	"GUNNERS: Keep the fighters off.",
]

## Paper or board: blotches, fibers, worn edges and folds.
const PAPER := "shader_type canvas_item;
uniform vec2 area = vec2(700.0, 900.0);
uniform vec3 tone : source_color = vec3(0.86, 0.81, 0.69);
uniform vec2 folds = vec2(0.0);
uniform float seed = 0.0;
uniform float corner = 2.0;
uniform float wear = 1.0;
uniform vec3 ring = vec3(0.0);      // a cup stain: x, y, size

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
float cloud(vec2 p) {
	return noise(p) * 0.5 + noise(p * 2.1 + 7.0) * 0.28 + noise(p * 4.7 + 3.0) * 0.22;
}
float crease(float d) {
	return exp(-d * d * 0.35) * 0.10 - exp(-(d - 2.6) * (d - 2.6) * 0.20) * 0.06 + exp(-abs(d) * 0.05) * 0.025;
}
void fragment() {
	vec2 p = UV * area;
	vec2 s = p + seed * 91.7;
	float big = cloud(s * 0.006);
	float shade = 1.0 + (big - 0.5) * 0.16 * wear;
	shade += (noise(s * 1.1) - 0.5) * 0.045 + (noise(s * vec2(0.12, 1.4)) - 0.5) * 0.030;
	float spot = smoothstep(0.80, 1.0, noise(s * 0.16)) * smoothstep(0.55, 0.85, noise(s * 0.019 + 5.0));
	shade -= spot * 0.07 * wear;
	vec2 half_area = area * 0.5;
	vec2 q = abs(p - half_area) - half_area + corner;
	float cup = 0.0;
	float edge = -(length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - corner) + (noise(s * 0.35) - 0.6) * 0.9 * wear;
	float old = exp(-max(edge, 0.0) / 26.0) * (0.35 + big * 0.9) * wear;
	shade -= old * 0.17;
	for (float i = 1.0; i < folds.x; i++) {
		shade -= crease(p.x - area.x * i / folds.x + (noise(p.yy * 0.02 + i) - 0.5) * 3.0) * (0.5 + noise(p.yy * 0.05));
	}
	for (float i = 1.0; i < folds.y; i++) {
		shade -= crease(p.y - area.y * i / folds.y + (noise(p.xx * 0.02 + i) - 0.5) * 3.0) * (0.5 + noise(p.xx * 0.05));
	}
	if (ring.z > 0.0) {
		float d = length(p - ring.xy) - ring.z + (noise(p * 0.05) - 0.5) * 2.5;
		cup = exp(-d * d * 0.16) + 0.35 * smoothstep(3.0, -6.0, d) * smoothstep(-16.0, -4.0, d);
		cup *= smoothstep(0.2, 0.7, noise(p * 0.022 + 9.0));
		shade -= cup * 0.07;
	}
	vec3 c = tone * shade;
	c = mix(c, c * vec3(0.94, 0.84, 0.66), clamp(old * 0.7 + spot * 0.5 + cup, 0.0, 1.0));
	COLOR = vec4(c, clamp(edge + 0.5, 0.0, 1.0));
}"

## Makes lines and letters patchy, like pencil lead or a rubber stamp.
const GRAIN := "shader_type canvas_item;
uniform float size = 0.9;
uniform float amount = 0.55;
varying vec2 at;
float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + 1.0), f.x), f.y);
}
void vertex() { at = VERTEX; }
void fragment() {
	float n = noise(at / size + 200.0) * 0.6 + noise(at / size * 0.23 + 90.0) * 0.4;
	COLOR.a *= 1.0 - amount * smoothstep(0.35, 0.75, n);
}"

const TYPED := ["Courier New", "Liberation Mono", "Nimbus Mono PS", "monospace"]
const PRINTED := ["Times New Roman", "Liberation Serif", "Nimbus Roman", "serif"]
const HANDWRITTEN := ["Segoe Print", "Bradley Hand ITC", "Bradley Hand", "Noteworthy", "Purisa", "cursive"]
const ENGRAVED := ["Futura", "Century Gothic", "URW Gothic", "Franklin Gothic Medium", "Arial", "sans-serif"]
const STAMPED := ["Franklin Gothic Medium", "Arial", "Liberation Sans", "sans-serif"]

const INK := Color(0.10, 0.10, 0.13)
const STAMP_RED := Color(0.62, 0.09, 0.07, 0.80)
const SHEET_SHAPE := 0.79            # width of the sheet for its height

static var _faces := {}
static var _shaders := {}

var _dark := ColorRect.new()
var _board := ColorRect.new()
var _sheet := ColorRect.new()
var _ink := Control.new()
var _stamps := Control.new()
var group := "BOMBARDMENT GROUP (VERY HEAVY)"
var _title := ""
var _rows: Array = []                # String, or [label, value]
var _verdict := ""
var _footer := ""
var _dots := false                   # dots between label and value
var _unit := 1.0


static func face(names: Array, weight := 400, italic := false) -> Font:
	var key := "%s %d %s" % [names[0], weight, italic]
	if not _faces.has(key):
		var f := SystemFont.new()
		f.font_names = PackedStringArray(names)
		f.font_weight = weight
		f.font_italic = italic
		_faces[key] = f
	return _faces[key]


## Pencil writing, leaning a little.
static func hand() -> Font:
	if not _faces.has("hand"):
		var f := FontVariation.new()
		f.base_font = face(HANDWRITTEN)
		f.variation_transform = Transform2D(Vector2(1, 0), Vector2(0.16, 1), Vector2.ZERO)
		f.variation_embolden = 0.25
		_faces["hand"] = f
	return _faces["hand"]


static func material_of(code: String, values := {}) -> ShaderMaterial:
	if not _shaders.has(code):
		var shader := Shader.new()
		shader.code = code
		_shaders[code] = shader
	var m := ShaderMaterial.new()
	m.shader = _shaders[code]
	for key: String in values:
		m.set_shader_parameter(key, values[key])
	return m


## Puts a sheet of paper somewhere. One unit is the size of its fibers.
static func lay(sheet: ColorRect, place: Rect2, unit := 1.0) -> void:
	sheet.position = place.position
	sheet.size = place.size
	(sheet.material as ShaderMaterial).set_shader_parameter("area", place.size / unit)


static func shadow(on: CanvasItem, place: Rect2, soft: float, drop: Vector2, dark := 0.5) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0, 0, 0, dark)
	box.shadow_color = Color(0, 0, 0, dark)
	box.shadow_size = int(soft)
	box.set_corner_radius_all(3)
	on.draw_style_box(box, Rect2(place.position + drop, place.size))


static func centered(on: CanvasItem, font: Font, middle: Vector2, text: String, size: float, color: Color) -> void:
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(size)).x
	on.draw_string(font, middle + Vector2(-wide * 0.5, size * 0.34), text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(size), color)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dark.color = Color(0.02, 0.02, 0.015, 0.72)
	_board.material = material_of(PAPER, {"tone": Color(0.30, 0.205, 0.130), "corner": 16.0, "seed": 3.0, "wear": 0.8})
	_sheet.material = material_of(PAPER, {"tone": Color(0.885, 0.845, 0.74), "folds": Vector2(0, 3), "seed": 1.0})
	_stamps.material = material_of(GRAIN, {"size": 2.6, "amount": 0.8})
	for c: Control in [_dark, _board, _sheet, _ink, _stamps]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(c)
	_ink.draw.connect(_draw_ink)
	_stamps.draw.connect(_draw_stamps)
	resized.connect(_layout)
	_layout()


## Lines of text. The first is the title, "Label: text" is set in two columns,
## a short line in capitals is a heading and "" leaves a gap.
func show_briefing(text_lines: Array = BRIEFING, footer := "") -> void:
	_title = str(text_lines[0]) if not text_lines.is_empty() else ""
	_rows = []
	for line: Variant in text_lines.slice(1):
		if line is Array:
			_rows.append(line)
			continue
		var text := str(line)
		var colon := text.find(":")
		if colon > 0 and colon <= 14 and text.length() > colon + 1:
			_rows.append([text.left(colon), text.substr(colon + 1).strip_edges()])
		else:
			_rows.append(text)
	_verdict = ""
	_footer = footer
	_dots = false
	_layout()


func show_result(result: Dictionary) -> void:
	_title = str(result.get("title", ""))
	_rows = result.get("lines", [])
	_verdict = str(result.get("verdict", ""))
	_footer = str(result.get("footer", ""))
	_dots = true
	_layout()


func _layout() -> void:
	if not is_inside_tree() or size.y < 2.0:
		return
	_dark.size = size
	_ink.size = size
	_stamps.size = size
	var tall := minf(size.y * 0.965, size.x * 0.94 / SHEET_SHAPE)
	var board := Rect2(0, 0, tall * SHEET_SHAPE, tall)
	board.position = (size - board.size) * 0.5
	_unit = tall / 1000.0
	var sheet := Rect2(board.position + Vector2(24, 44) * _unit, board.size - Vector2(48, 66) * _unit)
	lay(_board, board, _unit)
	lay(_sheet, sheet, _unit)
	_ink.queue_redraw()
	_stamps.queue_redraw()


## Breaks a text into lines no longer than this many letters.
static func break_up(text: String, letters: int) -> PackedStringArray:
	var out := PackedStringArray()
	var line := ""
	for word in text.split(" ", false):
		while word.length() > letters:
			if line != "":
				out.append(line)
				line = ""
			out.append(word.left(letters))
			word = word.substr(letters)
		if line != "" and line.length() + 1 + word.length() > letters:
			out.append(line)
			line = word
		else:
			line = word if line == "" else line + " " + word
	out.append(line)
	return out


## Every row as lines of typing, for a page this many letters wide.
func _typing(letters: int) -> Array[PackedStringArray]:
	var out: Array[PackedStringArray] = []
	var column := 0
	for row: Variant in _rows:
		if row is Array:
			column = maxi(column, str(row[0]).length() + 2)
	column = mini(column, letters / 2)
	for row: Variant in _rows:
		if not row is Array:
			out.append(break_up(str(row), letters))
			continue
		var label := str(row[0])
		var value := str(row[1])
		if _dots and label.length() + value.length() + 6 <= letters:
			out.append(PackedStringArray([label + " " + ".".repeat(letters - label.length() - value.length() - 2) + " " + value]))
			continue
		var parts := break_up(value, letters - column)
		var block := PackedStringArray()
		if label.length() + 1 > column:
			block.append(label)
			label = ""
		for i in parts.size():
			block.append((label if i == 0 else "").rpad(column) + parts[i])
		out.append(block)
	return out


## The typing sits in this part of the sheet.
func _page() -> Rect2:
	var u := _unit
	return Rect2(_sheet.position + Vector2(62, 208) * u, _sheet.size - Vector2(120, 208 + (150 if _verdict != "" else 60) + (44 if _footer != "" else 0)) * u)


func _draw_ink() -> void:
	var u := _unit
	var sheet := Rect2(_sheet.position, _sheet.size)
	var middle := sheet.get_center().x
	# The head of the form is printed.
	var printed := face(PRINTED, 700)
	centered(_ink, printed, Vector2(middle, sheet.position.y + 88 * u), group, 19 * u, INK)
	centered(_ink, face(PRINTED), Vector2(middle, sheet.position.y + 111 * u), "OFFICE OF THE OPERATIONS OFFICER", 14 * u, INK)
	for i in 2:
		_ink.draw_rect(Rect2(sheet.position.x + 58 * u, sheet.position.y + (128 + i * 4) * u, sheet.size.x - 116 * u, (1.8 - i) * u), INK)

	var font := face(TYPED, 700)
	var page := _page()
	var head := 30 * u
	var cell := font.get_string_size("M", HORIZONTAL_ALIGNMENT_LEFT, -1, 100).x / 100.0
	head = minf(head, page.size.x / maxf(1.0, _title.length() * cell))
	var wide := _title.length() * cell * head
	_type(font, _title, Vector2(middle - wide * 0.5, sheet.position.y + 178 * u), head, cell)
	_ink.draw_line(Vector2(middle - wide * 0.5, sheet.position.y + 187 * u), Vector2(middle + wide * 0.5, sheet.position.y + 186 * u), Color(INK, 0.8), 2.0 * u, true)

	# The largest letters that still fit the page.
	var letter := 25.0
	var blocks: Array[PackedStringArray] = []
	var many := 0
	while true:
		blocks = _typing(maxi(8, int(page.size.x / (letter * u * cell))))
		many = 0
		for block in blocks:
			many += block.size()
		if (many * 1.24 + blocks.size() * 0.3) * letter * u <= page.size.y or letter < 8.0:
			break
		letter -= 0.5
	var f := letter * u
	var step := f * 1.24
	var between := clampf((page.size.y - many * step) / maxf(1.0, blocks.size()), 0.0, f * 0.55)
	var y := page.position.y + f
	for block in blocks:
		for line in block:
			_type(font, line, Vector2(page.position.x, y), f, cell)
			if block.size() == 1 and line.length() < 24 and line == line.to_upper() and line.to_lower() != line and not line.contains("  ") and not line.contains(".."):
				_ink.draw_line(Vector2(page.position.x, y + f * 0.24), Vector2(page.position.x + line.length() * cell * f, y + f * 0.22), Color(INK, 0.75), 1.4 * u, true)
			y += step
		y += between
	if _footer != "":
		var small := minf(20 * u, page.size.x / maxf(1.0, _footer.length() * cell))
		_type(font, _footer, Vector2(middle - _footer.length() * cell * small * 0.5, sheet.end.y - 42 * u), small, cell)
	_draw_clip(Vector2(middle, _board.position.y))


## One letter at a time, each a little off, as a worn machine does it.
func _type(font: Font, text: String, at: Vector2, tall: float, cell: float) -> void:
	for i in text.length():
		if text[i] == " ":
			continue
		var code := text.unicode_at(i)
		var chance := float(hash(code * 131 + i * 7 + int(at.y * 0.3)) % 1000) / 1000.0
		var other := float(hash(code * 57) % 1000) / 1000.0        # the same letter is always off the same way
		var spot := at + Vector2(i * cell * tall + (chance - 0.5) * tall * 0.03, (other - 0.5) * tall * 0.07)
		_ink.draw_char(font, spot, text[i], int(tall), Color(INK, 0.74 + 0.24 * chance))


## The steel clip that holds the paper.
func _draw_clip(top: Vector2) -> void:
	var u := _unit
	shadow(_ink, Rect2(top + Vector2(-128, 22) * u, Vector2(256, 46) * u), 12 * u, Vector2(2, 7) * u, 0.35)
	var light := Color(0.62, 0.61, 0.57)
	var mid := Color(0.37, 0.365, 0.345)
	var dark := Color(0.17, 0.165, 0.155)
	_bands(top, [[-3.0, 62.0, dark], [2.0, 66.0, light], [12.0, 70.0, mid], [27.0, 74.0, dark], [31.0, 122.0, light], [38.0, 128.0, mid], [58.0, 130.0, mid], [66.0, 130.0, light], [70.0, 129.0, dark], [73.0, 128.0, dark]])
	for side: float in [-1.0, 1.0]:
		var at := top + Vector2(side * 100, 51) * u
		_ink.draw_circle(at + Vector2(1, 1.5) * u, 7.5 * u, Color(0, 0, 0, 0.5), true, -1.0, true)
		_ink.draw_circle(at, 6.5 * u, Color(0.50, 0.49, 0.46), true, -1.0, true)
		_ink.draw_circle(at - Vector2(1.5, 2) * u, 2.6 * u, Color(0.80, 0.79, 0.74), true, -1.0, true)
	# The hole to hang it by.
	_ink.draw_circle(top + Vector2(0, 14) * u, 7.0 * u, Color(0.05, 0.045, 0.04), true, -1.0, true)
	_ink.draw_arc(top + Vector2(0, 14) * u, 7.0 * u, 0.2, PI - 0.2, 16, Color(0.75, 0.74, 0.70), 1.2 * u, true)


## Rounded metal, from bands of [height, half width, color] down from the top.
func _bands(top: Vector2, bands: Array) -> void:
	for i in bands.size() - 1:
		var a: Array = bands[i]
		var b: Array = bands[i + 1]
		_ink.draw_polygon(PackedVector2Array([top + Vector2(-a[1], a[0]) * _unit, top + Vector2(a[1], a[0]) * _unit, top + Vector2(b[1], b[0]) * _unit, top + Vector2(-b[1], b[0]) * _unit]),
			PackedColorArray([a[2], a[2], b[2], b[2]]))


func _draw_stamps() -> void:
	var u := _unit
	var corner := _sheet.position + _sheet.size * Vector2(1, 0)
	_stamp("RESTRICTED", corner + Vector2(-112, 47) * u, 25 * u, 0.045, false)
	if _verdict == "":
		return
	var room := _sheet.size.x - 150 * u
	var size_now := 40.0 * u
	var lines := break_up(_verdict, 26)
	if lines.size() > 2:
		lines = break_up(_verdict, 44)
		size_now = 25.0 * u
	for line in lines:
		size_now = minf(size_now, room / maxf(1.0, face(STAMPED, 700).get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 100).x / 100.0))
	size_now = minf(size_now, 84.0 * u / lines.size())
	var at := Vector2(_sheet.position.x + _sheet.size.x * 0.5, _page().end.y + 74 * u)
	_stamp("\n".join(lines), at, size_now, -0.028, true)


func _stamp(text: String, at: Vector2, tall: float, tilt: float, framed: bool) -> void:
	var font := face(STAMPED, 700)
	var lines := text.split("\n")
	var wide := 0.0
	for line in lines:
		wide = maxf(wide, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, int(tall)).x)
	_stamps.draw_set_transform(at, tilt)
	for i in lines.size():
		centered(_stamps, font, Vector2(0, (i - (lines.size() - 1) * 0.5) * tall * 1.12), lines[i], tall, STAMP_RED)
	if framed:
		var box := Vector2(wide + tall * 1.0, tall * (1.12 * lines.size() + 0.45))
		_stamps.draw_rect(Rect2(-box * 0.5, box), STAMP_RED, false, 3.2 * _unit, true)
		_stamps.draw_rect(Rect2(-box * 0.5, box).grow(-6 * _unit), STAMP_RED, false, 1.2 * _unit, true)
	_stamps.draw_set_transform(Vector2.ZERO)
