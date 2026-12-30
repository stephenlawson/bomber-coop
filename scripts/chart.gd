class_name Chart
extends Control
## The navigator's table: a printed chart with the course pencilled on it, and
## the log sheet beside it. The chart is drawn once into a texture. Only the
## trail, the plane's mark and the log are drawn again as the plane moves.
##
## On the map everything is in meters like in land.gd: x is east, z is south.

## For each mission of plans.gd: top, bottom, x in the middle, at least this much from
## west to east, and where the compass rose and the title go.
const SHEETS := {
	"works": [-37600.0, 7800.0, 5600.0, 33000.0, Vector2(-13700, -11200), Vector2(25300, -1500)],
	"volcano": [-26500.0, 7500.0, -11500.0, 46000.0, Vector2(8000, -22300), Vector2(-28400, -1500)],
	"valley": [-45500.0, 6500.0, -5500.0, 40000.0, Vector2(-27000, 300), Vector2(22000, -1200)],
	"long": [-44500.0, 7000.0, 0.0, 69000.0, Vector2(-27000, -1500), Vector2(25000, -1200)],
}
const LANDS := {"volcano": ["MT. TARU  2,770", Vector2(-24600, -21900)], "atoll": ["WAKENE ATOLL", Vector2(23000, -13400)], "valley": ["OKU  RIVER", Vector2(-15800, -34200)]}
const HIGH_SHEET := [-222000.0, -177500.0, 13500.0, 70000.0]     # for the city
const TRAIL_STEP := 500.0
const MILE := 1609.344
const NAUTICAL := 1852.0
const FOOT := 0.3048
const MPH := 2.236936
## Where the home runway is, in minutes of latitude and longitude. Made up.
const HOME_LAT := 32.0 * 60.0 + 47.0
const HOME_LON := 137.0 * 60.0 + 21.0
const HIGH_LAT := 32.0 * 60.0 + 35.5
const HIGH_LON := 132.0 * 60.0 + 27.0
const LON_MINUTE := 1556.0           # meters, this far north
const ISLE_NAMES := ["ANVIL I.", "BUTTON I.", "SADDLE I."]
const NAMES_AT := [Vector2(1900, -13400), Vector2(10700, -16950), Vector2(-3900, -18150)]

const INK := Color(0.13, 0.13, 0.16)
const BLUE := Color(0.20, 0.34, 0.47)
const BROWN := Color(0.47, 0.30, 0.17)
const PLUM := Color(0.47, 0.17, 0.32)      # the compass rose
const LEAD := Color(0.15, 0.15, 0.17)      # pencil
const RED := Color(0.66, 0.11, 0.08)       # red pencil
const MARK := Color(0.07, 0.16, 0.50)      # blue pencil, for the plane

static var _curves := {}             # height and depth lines, worked out once

static var _lands := {}
static var _paper: ImageTexture      # the bay as it is printed

var _north := 0.0
var _south := 1.0
var _middle := 0.0
var _narrowest := 1.0
var _lat := HOME_LAT
var _lon := HOME_LON
var _high := false                   # which chart is on the table
var _key := "works"
var _marked := ""                    # the mission and the targets that were done when it was drawn
var _rose_at := Vector2.ZERO
var _title_at := Vector2.ZERO
var _view := SubViewport.new()
var _table := ColorRect.new()
var _under := Control.new()
var _sheet := ColorRect.new()
var _pad := ColorRect.new()
var _map := Control.new()
var _border := Control.new()
var _pencil := Control.new()
var _form := Control.new()
var _lamp := ColorRect.new()
var _picture := TextureRect.new()
var _dots := Control.new()
var _plane := Control.new()
var _log := Control.new()

var _tall := 900.0                   # height of the window, which everything is sized by
var _neat := Rect2()                 # the map inside its border
var _pad_at := Rect2()
var _scale := 0.018                  # screen units per meter
var _trail := PackedVector2Array()
var _notes := PackedStringArray()
var _drawn_for := Vector3.ZERO


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_table.material = Report.material_of(Report.PAPER, {"tone": Color(0.185, 0.205, 0.165), "corner": 0.0, "seed": 8.0, "wear": 0.9})
	_sheet.material = Report.material_of(Report.PAPER, {"tone": Color(0.885, 0.850, 0.745), "folds": Vector2(4, 2), "seed": 4.0})
	_pad.material = Report.material_of(Report.PAPER, {"tone": Color(0.865, 0.845, 0.755), "seed": 6.0, "wear": 0.7})
	_pencil.material = Report.material_of(Report.GRAIN, {"size": 0.8, "amount": 0.6})
	_lamp.material = Report.material_of("shader_type canvas_item;
void fragment() {
	vec2 p = (UV - vec2(0.44, 0.40)) * vec2(1.0, 0.85);
	float d = smoothstep(0.22, 0.80, length(p));
	COLOR = vec4(0.030, 0.020, 0.010, d * 0.62);
}")
	_map.clip_contents = true
	_view.disable_3d = true
	_view.msaa_2d = Viewport.MSAA_4X
	_view.size_2d_override_stretch = true
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_view)
	for c: Control in [_table, _under, _sheet, _map, _border, _pencil, _pad, _form, _lamp]:
		_view.add_child(c)
	_picture.texture = _view.get_texture()
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	for c: Control in [_picture, _dots, _plane, _log]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(c)
	var lead := Report.material_of(Report.GRAIN, {"size": 0.8, "amount": 0.5})
	for c: Control in [_dots, _plane, _log]:
		c.material = lead
	_under.draw.connect(_draw_under)
	_map.draw.connect(_draw_map)
	_border.draw.connect(_draw_border)
	_pencil.draw.connect(_draw_course)
	_form.draw.connect(_draw_form)
	_dots.draw.connect(_draw_trail)
	_plane.draw.connect(_draw_plane)
	_log.draw.connect(_draw_log)
	_plane.hide()
	resized.connect(_layout)
	_pick_sheet()
	_layout()


## Lays out the chart for the mission.
func _pick_sheet() -> void:
	_high = Mission.high
	_key = Plans.LIST[Mission.plan].key
	_marked = _marks()
	var sheet: Array = HIGH_SHEET if _high else SHEETS[_key]
	if not _high:
		_rose_at = sheet[4]
		_title_at = sheet[5]
	_north = sheet[0]
	_south = sheet[1]
	_middle = sheet[2]
	_narrowest = sheet[3]
	_lat = HIGH_LAT if _high else HOME_LAT
	_lon = HIGH_LON if _high else HOME_LON


static func _marks() -> String:
	var out := str(Mission.plan)
	for i in Land.sites.size():
		out += "x" if Land.sites[i].get("done", false) else "-"
	return out


## Call every frame with where the plane is. Homeward turns the log around.
func show_state(s: FlightState, homeward: bool) -> void:
	var here := Vector2(s.x, s.z)
	if _trail.is_empty() or _trail[-1].distance_to(here) >= TRAIL_STEP:
		_trail.append(here)
		_dots.queue_redraw()
	if _high != Mission.high or _marked != _marks():
		_pick_sheet()
		_layout()
	if is_inside_tree() and _pixels() != _drawn_for:
		_layout()
	var spot := _spot(here).clamp(_neat.position, _neat.end)
	_plane.visible = true
	_plane.position = spot
	_plane.rotation = s.heading

	var place := Vector2.ZERO if homeward else Land.target
	if homeward and _high:           # the base is far beyond the edge of the chart
		place = City.PLACE + Vector2.from_angle(deg_to_rad(Mission.HIGH_RUN + Mission.ESCAPE + 90.0) - PI * 0.5) * 2400000.0
	var away := here.distance_to(place)
	var over_ground := s.speed * cos(s.pitch)
	var steer := Land.heading_to(s, place)
	var off := int(round(rad_to_deg(wrapf(steer - s.heading, -PI, PI))))
	var minutes := away / maxf(over_ground, 0.1) / 60.0
	var notes := PackedStringArray([
		_angle(_lat - s.z / NAUTICAL, "N"), _angle(_lon + s.x / LON_MINUTE, "E"),
		_degrees(s.heading), "%d mph" % roundi(over_ground * MPH), _feet(s.altitude),
		"TO HOME FIELD" if homeward else ("TO THE TARGET" if _high or Land.sites.size() < 2 else "TO THE " + str(Mission.place().name).to_upper()),
		_degrees(steer),
		"on course" if absi(off) <= 2 else "%d° %s" % [absi(off), "right" if off > 0 else "left"],
		"%.1f miles" % (away / MILE),
		"--" if over_ground < 25.0 or minutes > 99.0 else ("%.1f min" % minutes)])
	if notes != _notes:
		_notes = notes
		_log.queue_redraw()


func clear_trail() -> void:
	_trail.clear()
	_dots.queue_redraw()


static func _degrees(radians: float) -> String:
	return "%03d°" % (roundi(rad_to_deg(fposmod(radians, TAU))) % 360)


## To the nearest 50 feet, with a comma.
static func _feet(meters: float) -> String:
	var feet := maxi(0, roundi(meters / FOOT / 50.0) * 50)
	return ("%d,%03d ft" % [feet / 1000, feet % 1000]) if feet >= 1000 else "%d ft" % feet


static func _angle(minutes: float, side: String) -> String:
	var tenths := roundi(minutes * 10.0)
	return "%d°%02d.%d' %s" % [tenths / 600, tenths % 600 / 10, tenths % 10, side]


## The window in units, and how many real pixels a unit is.
func _pixels() -> Vector3:
	return Vector3(size.x, size.y, get_viewport().get_final_transform().get_scale().y)


func _spot(p: Vector2) -> Vector2:
	return _neat.get_center() + (p - Vector2(_middle, (_north + _south) * 0.5)) * _scale


func _layout() -> void:
	if not is_inside_tree() or size.y < 2.0:
		return
	_drawn_for = _pixels()
	_tall = size.y
	var gap := _tall * 0.020
	var pad := Vector2(minf(_tall * 0.395, size.x * 0.27), 0)
	pad.y = pad.x * 1.60
	var sheet := Rect2(0, gap, minf(size.x - pad.x - gap * 3.0, _tall * 1.62), _tall - gap * 2.0)
	sheet.position.x = (size.x - sheet.size.x - pad.x - gap) * 0.5
	_neat = sheet.grow(-_tall * 0.042)
	_scale = minf(_neat.size.y / (_south - _north), _neat.size.x / _narrowest)
	_pad_at = Rect2(Vector2(sheet.end.x + gap, _tall * 0.045), pad)

	Report.lay(_table, Rect2(Vector2.ZERO, size), _tall / 900.0)
	Report.lay(_sheet, sheet, _tall / 900.0)
	Report.lay(_pad, _pad_at, _tall / 900.0)
	(_sheet.material as ShaderMaterial).set_shader_parameter("ring", Vector3(sheet.size.x * 0.115, sheet.size.y * 0.86, 44.0 * _tall / 900.0) * Vector3(900.0 / _tall, 900.0 / _tall, 900.0 / _tall))
	_lamp.size = size
	_map.position = _neat.position
	_map.size = _neat.size
	_picture.size = size
	_log.position = _pad_at.position

	var fine := _drawn_for.z
	fine = minf(fine, 4096.0 / size.x)
	_view.size = Vector2i(maxi(2, int(size.x * fine)), maxi(2, int(size.y * fine)))
	_view.size_2d_override = Vector2i(size)
	for c: Control in [_under, _map, _border, _pencil, _form, _dots, _plane, _log]:
		c.queue_redraw()
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE


# ---- the printed chart ----

## How far inland a place is, in meters. Below zero is sea.
static func _inland(p: Vector2) -> float:
	var q := p - Vector2(600.0, 0.0)
	var d := maxf(Land.home_edge(q.angle()) - q.length(), Land.coast(p.x) - p.y)
	for i in Land.ISLES.size():
		q = p - Vector2(Land.ISLES[i].x, Land.ISLES[i].y)
		d = maxf(d, Land.isle_edge(i, q.angle()) - q.length())
	var on := Relief.at(p.x, p.y)
	if on == "volcano" or on == "atoll":
		var there := Relief.inland(on, p.x, p.y)
		if there > -240.0:
			d = maxf(d, there)
	return d


static func _depth(p: Vector2, bumps: FastNoiseLite) -> float:
	var out := maxf(0.0, -_inland(p))
	return (2.0 + out * 0.011 + out * out * 0.0000011) * (1.0 + 0.38 * bumps.get_noise_2d(p.x, p.y))


## Hills, but flat around the runway and the works.
static func _height(p: Vector2, bumps: FastNoiseLite) -> float:
	if Relief.at(p.x, p.y) != "":
		return 0.0                   # these have pictures of their own
	var level := smoothstep(1500.0, 3400.0, p.distance_to(Vector2(200, 0))) * smoothstep(900.0, 3000.0, p.distance_to(Land.TARGET))
	return _inland(p) * 0.16 * level * (1.0 + 1.7 * bumps.get_noise_2d(p.x + 900.0, p.y))


## Lines of equal value through a grid, as pairs of points.
static func _level_lines(area: Rect2, step: float, levels: Array, value: Callable) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	for level: float in levels:
		out.append(PackedVector2Array())
	var wide := int(area.size.x / step) + 1
	var above := PackedFloat32Array()
	for row in int(area.size.y / step) + 1:
		var y := area.position.y + row * step
		var now := PackedFloat32Array()
		for i in wide:
			now.append(value.call(Vector2(area.position.x + i * step, y)))
		if row > 0:
			for i in wide - 1:
				var x := area.position.x + i * step
				var v := [above[i], above[i + 1], now[i + 1], now[i]]
				var at := [Vector2(x, y - step), Vector2(x + step, y - step), Vector2(x + step, y), Vector2(x, y)]
				for k in levels.size():
					var cuts := PackedVector2Array()
					for e in 4:
						var a: float = v[e] - levels[k]
						var b: float = v[(e + 1) % 4] - levels[k]
						if (a < 0.0) != (b < 0.0):
							cuts.append((at[e] as Vector2).lerp(at[(e + 1) % 4], a / (a - b)))
					out[k].append_array(cuts)
		above = now
	return out


static func _bumps() -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.seed = 5
	n.frequency = 1.0 / 5200.0
	n.fractal_octaves = 2
	return n


static func _work_out() -> void:
	if not _curves.is_empty():
		return
	var bumps := _bumps()
	var deep := func(p: Vector2) -> float: return _depth(p, bumps)
	var high := func(p: Vector2) -> float: return _height(p, bumps)
	_curves["deep"] = _level_lines(Rect2(-40000, -32000, 92000, 48000), 1000.0, [50.0, 100.0], deep)
	_curves["coast"] = _level_lines(Rect2(-40000, -46000, 92000, 17000), 400.0, [100.0, 200.0, 300.0, 500.0, 700.0], high)
	_curves["home"] = _level_lines(Rect2(-5000, -5600, 11400, 11200), 200.0, [60.0, 120.0, 200.0, 280.0], high)
	_curves["isle"] = _level_lines(Rect2(-5800, -22400, 3900, 3900), 150.0, [60.0, 120.0, 180.0], high)


## The outline of the mainland or an island, this far out from the shore.
func _shore(which: int, out: float) -> PackedVector2Array:
	var line := PackedVector2Array()
	if which < 0:
		var half_wide := _neat.size.x * 0.5 / _scale + 500.0
		var x := _middle - half_wide
		while x <= _middle + half_wide:
			line.append(Vector2(x, Land.coast(x) + out + _rough(x)))
			x += 140.0
		return line
	var middle := Vector2(600, 0) if which == 0 else Vector2(Land.ISLES[which - 1].x, Land.ISLES[which - 1].y)
	for i in 180:
		var a := i * TAU / 180.0
		var far := Land.home_edge(a) if which == 0 else Land.isle_edge(which - 1, a)
		line.append(middle + Vector2.from_angle(a) * (far + out + _rough(a * middle.length() * 0.3 + a * 1700.0) * minf(1.0, far / 3000.0)))
	return line


## Small bays and points, a few tens of meters, as the real shore has them.
static func _rough(t: float) -> float:
	return 34.0 * sin(t / 173.0) + 26.0 * sin(t / 97.0 + 1.0) + 40.0 * sin(t / 411.0 + 2.0)


## From meters to places inside the map.
func _on_map(line: PackedVector2Array) -> PackedVector2Array:
	return Transform2D(0.0, Vector2.ONE * _scale, 0.0, _spot(Vector2.ZERO) - _neat.position) * line


func _fill(which: int, out: float, color: Color) -> void:
	var line := _shore(which, out)
	if which < 0:
		if _north > -27000.0:
			return                       # the mainland is beyond the edge
		line.append(Vector2(line[-1].x, _north - 2000.0))
		line.append(Vector2(line[0].x, _north - 2000.0))
	_map.draw_colored_polygon(_on_map(line), color)


func _draw_under() -> void:
	var u := _tall / 900.0
	var sheet := Rect2(_sheet.position, _sheet.size)
	Report.shadow(_under, sheet, 14 * u, Vector2(3, 5) * u, 0.45)
	Report.shadow(_under, _pad_at, 14 * u, Vector2(3, 5) * u, 0.45)
	# More sheets under the top one.
	for i in 3:
		_under.draw_rect(Rect2(_pad_at.position + Vector2(4.5 - i * 1.5, 6.0 - i * 2.0) * u, _pad_at.size), Color(0.62, 0.59, 0.50).darkened(0.25 - i * 0.08))
		_under.draw_rect(Rect2(_pad_at.position + Vector2(4.5 - i * 1.5, 6.0 - i * 2.0) * u, _pad_at.size), Color(0.2, 0.18, 0.13), false, 0.8 * u)
	_draw_pencil(Vector2(_pad_at.get_center().x, (_pad_at.end.y + _tall) * 0.5), minf(_pad_at.size.x * 0.86, 330 * u))


## A pencil lying on the table.
func _draw_pencil(middle: Vector2, long: float) -> void:
	var u := _tall / 900.0
	var r := 5.6 * u
	_under.draw_set_transform(middle, -0.30)
	for i in 5:
		_under.draw_line(Vector2(-long * 0.5 + 6 * u, r + i * u), Vector2(long * 0.47, (2.5 + i) * u), Color(0, 0, 0, 0.13), 5.0 * u)
	var from := -long * 0.5
	var to := long * 0.5 - 30 * u
	for face: Array in [[-1.0, -0.42, Color(0.62, 0.43, 0.10)], [-0.42, 0.36, Color(0.74, 0.53, 0.14)], [0.36, 1.0, Color(0.42, 0.28, 0.06)]]:
		_under.draw_rect(Rect2(from, face[0] * r, to - from, (face[1] - face[0]) * r), face[2])
	_under.draw_line(Vector2(from, -0.46 * r), Vector2(to, -0.46 * r), Color(0.90, 0.74, 0.36, 0.8), 0.9 * u)
	_under.draw_rect(Rect2(from - 15 * u, -r, 17 * u, 2 * r), Color(0.50, 0.44, 0.30))
	for i in 4:
		_under.draw_line(Vector2(from + (i * 4 - 13) * u, -r), Vector2(from + (i * 4 - 13) * u, r), Color(0.24, 0.20, 0.13), 1.2 * u)
	_under.draw_rect(Rect2(from - 26 * u, -r * 0.95, 11 * u, 1.9 * r), Color(0.56, 0.27, 0.22))
	var tip := long * 0.5
	_under.draw_colored_polygon(PackedVector2Array([Vector2(to, -r), Vector2(tip, 0), Vector2(to, r)]), Color(0.74, 0.58, 0.38))
	_under.draw_colored_polygon(PackedVector2Array([Vector2(to, r * 0.2), Vector2(tip, 0), Vector2(to, r)]), Color(0.55, 0.41, 0.25))
	_under.draw_colored_polygon(PackedVector2Array([Vector2(tip - 9 * u, -r * 0.3), Vector2(tip, 0), Vector2(tip - 9 * u, r * 0.3)]), Color(0.10, 0.10, 0.11))
	_under.draw_string(Report.face(Report.PRINTED, 700), Vector2(from + 22 * u, r * 0.44), "U.S. GOVERNMENT", HORIZONTAL_ALIGNMENT_LEFT, -1, int(7.5 * u), Color(0.15, 0.10, 0.03, 0.8))
	_under.draw_set_transform(Vector2.ZERO)


## The bay in the colors of the chart, worked out once from the same map as the ground.
static func _print_bay() -> ImageTexture:
	if _paper:
		return _paper
	City._maps()
	const WIDE := 100000.0
	const N := 1600
	var bay := City._bay
	var each := City.BAY / bay.get_width()
	var data := PackedByteArray()
	data.resize(N * N * 3)
	var at := 0
	for row in N:
		var y := int(((row + 0.5) / N - 0.5) * WIDE / each + bay.get_height() * 0.5)
		for i in N:
			var x := int(((i + 0.5) / N - 0.5) * WIDE / each + bay.get_width() * 0.5)
			var c := bay.get_pixel(x, y)
			var tone := Color(0.79, 0.82, 0.77)
			if c.r > 0.5:
				tone = Color(0.84, 0.75, 0.54).lerp(Color(0.70, 0.56, 0.36), clampf(c.b * 1.5, 0.0, 0.8))
				tone = tone * lerpf(0.78, 1.10, clampf(c.a, 0.0, 1.0))
			elif c.g > 0.05:
				tone = tone.lerp(Color(0.62, 0.74, 0.76), clampf(c.g * 1.8, 0.0, 0.8))
			if absf(c.r - 0.5) < 0.30:
				tone = tone.lerp(INK, 0.75)
			data[at] = int(clampf(tone.r, 0.0, 1.0) * 255.0)
			data[at + 1] = int(clampf(tone.g, 0.0, 1.0) * 255.0)
			data[at + 2] = int(clampf(tone.b, 0.0, 1.0) * 255.0)
			at += 3
	_paper = ImageTexture.create_from_image(Image.create_from_data(N, N, false, Image.FORMAT_RGB8, data))
	return _paper


func _draw_bay() -> void:
	var u := _tall / 900.0
	var half := Vector2.ONE * 50000.0
	_map.draw_texture_rect(_print_bay(), Rect2(_spot(City.PLACE - half) - _neat.position, half * 2.0 * _scale), false, Color(1, 1, 1, 0.92))
	_draw_grid(u)
	var upright := Report.face(Report.PRINTED, 700)
	# The rivers and the streets around them.
	var town := _spot(City.PLACE + Vector2(200, 200)) - _neat.position
	for i in 9:
		for k in 9:
			var p := Vector2(i - 4, k - 4) * 640.0
			if p.length() < 2900.0 and City.is_land(City.PLACE.x + p.x, City.PLACE.y + p.y):
				_map.draw_rect(Rect2(town + (p - Vector2.ONE * 230.0) * _scale, Vector2.ONE * 460.0 * _scale), Color(INK, 0.42))
	_spread(Report.face(Report.PRINTED, 400, true), _spot(City.PLACE + Vector2(-3500, 14500)) - _neat.position, "THE  BAY", 17 * u, 4.0 * u, Color(BLUE, 0.95))
	_spread(upright, _spot(City.PLACE + Vector2(9000, -15500)) - _neat.position, "MAINLAND", 21 * u, 13.0 * u, Color(INK, 0.85))
	_draw_rose(Vector2(_map.size.x - _tall * 0.14, _map.size.y - _tall * 0.27), 0.088 * _tall)
	_draw_title(Vector2(_tall * 0.19, _tall * 0.145), u)


func _draw_map() -> void:
	if _high:
		_draw_bay()
		return
	_work_out()
	var u := _tall / 900.0
	_map.draw_rect(Rect2(Vector2.ZERO, _map.size), Color(0.62, 0.72, 0.73, 0.20))
	for band: Array in [[1500.0, Color(0.42, 0.61, 0.68, 0.17)], [620.0, Color(0.36, 0.56, 0.66, 0.22)]]:
		for which in range(-1, 4):
			_fill(which, band[0], band[1])
	for lines: PackedVector2Array in _curves["deep"]:
		_map.draw_multiline(_on_map(lines), Color(BLUE, 0.42), 0.8 * u)
	_draw_grid(u)
	for which in range(-1, 4):
		_fill(which, 0.0, Color(0.86, 0.77, 0.56))
		_fill(which, 0.0, Color(0.80, 0.70, 0.46, 0.35))
	_map.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for which: String in Relief.PLACES:
		var middle: Vector2 = Relief.PLACES[which]
		var half := Vector2.ONE * Relief.SIZE * 0.5
		if not _lands.has(which):         # kept, or it would be gone before it is drawn
			_lands[which] = load("res://assets/textures/land_%s_chart.png" % which)
		_map.draw_texture_rect(_lands[which], Rect2(_spot(middle - half) - _neat.position, half * 2.0 * _scale), false)
	for key: String in ["coast", "home", "isle"]:
		for lines: PackedVector2Array in _curves[key]:
			_map.draw_multiline(_on_map(lines), Color(BROWN, 0.55), 0.8 * u)
	for which in range(-1, 4):
		var line := _on_map(_shore(which, 0.0))
		if which >= 0:
			line.append(line[0])
		_map.draw_polyline(line, INK, 1.5 * u)
		# The dotted line around the shallows.
		var shoal := _on_map(_shore(which, 620.0))
		if which >= 0:
			shoal.append(shoal[0])
		_map.draw_multiline(_dashes(shoal, 1.6 * u, 3.4 * u), Color(BLUE, 0.8), 1.0 * u)
	_draw_soundings(u)
	_draw_places(u)
	_draw_rose(_rose(), 0.100 * _tall)
	_draw_title(_legend(), u)


func _rose() -> Vector2:
	if _rose_at != Vector2.ZERO:
		return _spot(_rose_at) - _neat.position
	return Vector2(maxf(_neat.size.x * 0.045 + _tall * 0.105, _spot(Vector2(-15800, 0)).x - _neat.position.x), _spot(Vector2(0, -12200)).y - _neat.position.y)


func _legend() -> Vector2:
	if _title_at != Vector2.ZERO:
		return _spot(_title_at) - _neat.position
	return Vector2(minf(_neat.size.x - _tall * 0.165, _spot(Vector2(25500, 0)).x - _neat.position.x), _spot(Vector2(0, -7600)).y - _neat.position.y)


static func _dashes(line: PackedVector2Array, on: float, off: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var left := on
	var drawing := true
	for i in line.size() - 1:
		var a := line[i]
		var far := a.distance_to(line[i + 1])
		var way := a.direction_to(line[i + 1])
		var at := 0.0
		while at < far:
			var go := minf(left, far - at)
			if drawing:
				out.append(a + way * at)
				out.append(a + way * (at + go))
			at += go
			left -= go
			if left <= 0.0001:
				drawing = not drawing
				left = on if drawing else off
	return out


func _draw_grid(u: float) -> void:
	for m in range(-60, 60, 5):
		var x := _lon_at(_lon - fposmod(_lon, 5.0) + m)
		if x > 0.0 and x < _map.size.x:
			_map.draw_line(Vector2(x, 0), Vector2(x, _map.size.y), Color(INK, 0.42), 0.8 * u)
		var y := _lat_at(_lat - fposmod(_lat, 5.0) + m)
		if y > 0.0 and y < _map.size.y:
			_map.draw_line(Vector2(0, y), Vector2(_map.size.x, y), Color(INK, 0.42), 0.8 * u)


func _lon_at(minutes: float) -> float:
	return _spot(Vector2((minutes - _lon) * LON_MINUTE, 0)).x - _neat.position.x


func _lat_at(minutes: float) -> float:
	return _spot(Vector2(0, (_lat - minutes) * NAUTICAL)).y - _neat.position.y


## Depths in fathoms, thicker near the shore as in a real survey.
func _draw_soundings(u: float) -> void:
	var bumps := _bumps()
	var random := RandomNumberGenerator.new()
	random.seed = 1945
	var font := Report.face(Report.PRINTED, 400, true)
	var rose := _rose()
	var legend := Rect2(_legend() - Vector2(0.165, 0.10) * _tall, Vector2(0.33, 0.29) * _tall)
	var step := 1750.0
	var z := _north
	while z < _south:
		var x := _middle - 40000.0
		while x < _middle + 40000.0:
			var p := Vector2(x + random.randf_range(-600, 600), z + random.randf_range(-560, 560))
			var keep := random.randf()
			x += step
			var on := _spot(p) - _neat.position
			if not Rect2(Vector2.ZERO, _map.size).grow(-10 * u).has_point(on):
				continue
			var out := -_inland(p)
			if out < 330.0 or keep < (0.55 if out > 6000.0 else 0.2):
				continue
			var near := INF              # to the pencil lines
			for site in Land.sites:
				near = minf(near, p.distance_to(Geometry2D.get_closest_point_to_segment(p, Vector2.ZERO, site.place)))
			if near < 1050.0 or on.distance_to(rose) < 0.118 * _tall or legend.has_point(on):
				continue
			if _near_name(p):
				continue
			var tall := (9.6 if out > 2500.0 else 8.6) * u
			Report.centered(_map, font, on, str(maxi(1, roundi(_depth(p, bumps)))), tall, Color(INK, 0.80))
		z += step


func _near_name(p: Vector2) -> bool:
	for i in Land.ISLES.size():
		if absf(p.x - NAMES_AT[i].x) < 2300.0 and absf(p.y - NAMES_AT[i].y) < 700.0:
			return true
	for which: String in LANDS:
		if absf(p.x - LANDS[which][1].x) < 4600.0 and absf(p.y - LANDS[which][1].y) < 900.0:
			return true
	return absf(p.y + 24800.0) < 900.0 and absf(p.x + 11500.0) < 7200.0


func _draw_places(u: float) -> void:
	var italic := Report.face(Report.PRINTED, 400, true)
	var upright := Report.face(Report.PRINTED, 700)
	for i in Land.ISLES.size():
		Report.centered(_map, upright, _spot(NAMES_AT[i]) - _neat.position, ISLE_NAMES[i], 11.5 * u, INK)
	var bight := _spot(Vector2(-11500, -24800)) - _neat.position
	bight.x = maxf(bight.x, 150 * u)
	if _key == "works":
		_spread(italic, bight, "ENGINE  WORKS  BIGHT", 17 * u, 4.0 * u, Color(BLUE, 0.95))
	for which: String in LANDS:
		var name_at := _spot(LANDS[which][1]) - _neat.position
		if Rect2(Vector2.ZERO, _map.size).grow(-60 * u).has_point(name_at):
			Report.centered(_map, upright if which == "volcano" else italic, name_at, LANDS[which][0], 12.5 * u, INK if which != "valley" else BLUE)
	_spread(upright, _spot(Vector2(-8500, -34600) if _key == "works" else Vector2(9500, -37500)) - _neat.position, "MAINLAND", 21 * u, 13.0 * u, Color(INK, 0.85))
	_spread(upright, _spot(Vector2(600, 3450)) - _neat.position, "HOME ISLAND", 12.5 * u, 2.0 * u, INK)
	# The airfield to scale, with the ring pilots look for.
	var field := _spot(Vector2.ZERO) - _neat.position
	var half_long := Land.RUNWAY_LONG * 0.5 * _scale
	_map.draw_arc(field, half_long * 1.32, 0, TAU, 64, PLUM, 1.5 * u)
	_map.draw_line(field - Vector2(0, half_long), field + Vector2(0, half_long), INK, 3.4 * u)
	_map.draw_line(field - Vector2(0, half_long - u), field + Vector2(0, half_long - u), Color(0.93, 0.89, 0.78), 1.4 * u)
	_map.draw_line(field + Vector2(170 * _scale + 1.5 * u, -half_long), field + Vector2(170 * _scale + 1.5 * u, half_long), Color(INK, 0.8), 0.9 * u)
	# The targets, their railways and piers.
	for s: Array in Land.strips():
		if Vector2(s[0], s[1]).length() < 4000.0:
			continue
		var at := _spot(Vector2(s[0], s[1])) - _neat.position
		var half := Vector2(s[2], s[3]) * _scale
		if s[4] == Land.RAIL:
			_map.draw_line(at - Vector2(0, half.y), at + Vector2(0, half.y), Color(INK, 0.6), 0.7 * u)
		else:
			_map.draw_rect(Rect2(at - half, half * 2.0), Color(INK, 0.75), true)


static func _length(font: Font, text: String, tall: float) -> float:
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(tall)).x


## Letters set apart, for the names of large places.
func _spread(font: Font, middle: Vector2, text: String, tall: float, apart: float, color: Color) -> void:
	var at := middle - Vector2((_length(font, text, tall) + apart * (text.length() - 1)) * 0.5, -tall * 0.34)
	for letter in text:
		_map.draw_string(font, at, letter, HORIZONTAL_ALIGNMENT_LEFT, -1, int(tall), color)
		at.x += _length(font, letter, tall) + apart


func _draw_rose(at: Vector2, r: float) -> void:
	var u := _tall / 900.0
	var font := Report.face(Report.PRINTED, 700)
	for ring: float in [1.0, 0.985, 0.70, 0.40]:
		_map.draw_arc(at, r * ring, 0, TAU, 128, PLUM, (1.1 if ring != 0.985 else 0.5) * u)
	var fine := PackedVector2Array()
	var bold := PackedVector2Array()
	for i in 180:
		var way := Vector2.UP.rotated(i * TAU / 180.0)
		if i % 5 == 0:
			bold.append_array([at + way * r, at + way * r * (0.90 if i % 15 else 0.87)])
		else:
			fine.append_array([at + way * r, at + way * r * 0.945])
	_map.draw_multiline(fine, Color(PLUM, 0.9), 0.6 * u)
	_map.draw_multiline(bold, PLUM, 1.1 * u)
	for i in 12:
		_map.draw_set_transform(at, i * TAU / 12.0)
		Report.centered(_map, font, Vector2(0, -r * 0.795), "%d" % (i * 30), 10.5 * u, PLUM)
	for i in 8:
		_map.draw_set_transform(at, i * TAU / 8.0)
		var long := r * (0.68 if i % 2 == 0 else 0.42)
		var wide := r * (0.085 if i % 2 == 0 else 0.06)
		_map.draw_colored_polygon(PackedVector2Array([Vector2(0, -long), Vector2(wide, -wide), Vector2.ZERO]), PLUM)
		_map.draw_polyline(PackedVector2Array([Vector2(0, -long), Vector2(-wide, -wide), Vector2.ZERO, Vector2(0, -long)]), PLUM, 0.8 * u)
	_map.draw_set_transform(Vector2.ZERO)
	Report.centered(_map, Report.face(Report.PRINTED, 700), at + Vector2(0, -r * 1.10), "N", 17 * u, PLUM)


func _draw_title(at: Vector2, u: float) -> void:
	var bold := Report.face(Report.PRINTED, 700)
	var plain := Report.face(Report.PRINTED)
	var italic := Report.face(Report.PRINTED, 400, true)
	Report.centered(_map, plain, at + Vector2(0, -78) * u, "ARMY AIR FORCES", 11 * u, INK)
	Report.centered(_map, bold, at + Vector2(0, -56) * u, "SPECIAL TARGET CHART", 20 * u, INK)
	Report.centered(_map, plain, at + Vector2(0, -34) * u, {"works": "HOME ISLAND TO THE ENGINE WORKS", "volcano": "HOME ISLAND TO MOUNT TARU", "valley": "HOME ISLAND TO THE OKU VALLEY", "long": "HOME ISLAND AND ALL AROUND IT", "high": "THE CITY ON THE DELTA"}[_key], 11.5 * u, INK)
	_map.draw_line(at + Vector2(-46, -21) * u, at + Vector2(46, -21) * u, INK, 0.9 * u)
	Report.centered(_map, italic, at + Vector2(0, -9) * u, "Soundings in fathoms" if not _high else "From photographs taken at 30,000 feet", 11 * u, INK)
	Report.centered(_map, italic, at + Vector2(0, 5) * u, "Heights in feet  -  All bearings are true", 11 * u, INK)
	_draw_scale(at + Vector2(0, 40) * u, NAUTICAL, "NAUTICAL MILES", u)
	_draw_scale(at + Vector2(0, 88) * u, MILE, "STATUTE MILES", u)


## Five miles either way, with the first one divided.
func _draw_scale(middle: Vector2, mile: float, label: String, u: float) -> void:
	var font := Report.face(Report.PRINTED)
	var one := mile * _scale
	var from := middle - Vector2(one * 2.5, 0)
	var tall := 5.0 * u
	for i in 5:
		_map.draw_rect(Rect2(from + Vector2(i * one, 0), Vector2(one, tall)), INK if i % 2 else Color(0.93, 0.90, 0.80))
	for i in range(0, 10, 2):
		_map.draw_rect(Rect2(from + Vector2(i * one * 0.1, 0), Vector2(one * 0.1, tall)), INK)
	_map.draw_rect(Rect2(from, Vector2(one * 5.0, tall)), INK, false, 0.9 * u)
	for i in 6:
		_map.draw_line(from + Vector2(i * one, -4 * u), from + Vector2(i * one, tall), INK, 0.9 * u)
		Report.centered(_map, font, from + Vector2(i * one, -10 * u), str(i), 10.5 * u, INK)
	Report.centered(_map, font, middle + Vector2(0, tall + 9 * u), label, 9.5 * u, INK)


## The ruled border with every minute marked off.
func _draw_border() -> void:
	var u := _tall / 900.0
	var font := Report.face(Report.PRINTED, 700)
	var band := 5.5 * u
	var outer := _neat.grow(band)
	_border.draw_rect(_neat, INK, false, 1.0 * u)
	_border.draw_rect(outer, INK, false, 1.0 * u)
	_border.draw_rect(outer.grow(4 * u), INK, false, 2.4 * u)
	var first := int(floor(_lon)) - 60
	for m in range(first, first + 120):
		var a := clampf(_lon_at(m), 0.0, _neat.size.x) + _neat.position.x
		var b := clampf(_lon_at(m + 1), 0.0, _neat.size.x) + _neat.position.x
		if m % 2 == 0 and b > a:
			_border.draw_rect(Rect2(a, _neat.position.y - band, b - a, band), INK)
			_border.draw_rect(Rect2(a, _neat.end.y, b - a, band), INK)
		if m % 5 == 0 and a > _neat.position.x + 30 * u and a < _neat.end.x - 30 * u:
			var text := "%d°%02d'" % [m / 60, m % 60]
			Report.centered(_border, font, Vector2(a, outer.position.y - 14 * u), text, 11 * u, INK)
			Report.centered(_border, font, Vector2(a, outer.end.y + 14 * u), text, 11 * u, INK)
	first = int(floor(_lat)) - 60
	for m in range(first, first + 120):
		var a := clampf(_lat_at(m + 1), 0.0, _neat.size.y) + _neat.position.y
		var b := clampf(_lat_at(m), 0.0, _neat.size.y) + _neat.position.y
		if m % 2 == 0 and b > a:
			_border.draw_rect(Rect2(_neat.position.x - band, a, band, b - a), INK)
			_border.draw_rect(Rect2(_neat.end.x, a, band, b - a), INK)
		if m % 5 == 0 and b > _neat.position.y + 20 * u and b < _neat.end.y - 20 * u:
			var text := "%d°%02d'" % [m / 60, m % 60]
			for x: float in [outer.position.x - 14 * u, outer.end.x + 14 * u]:
				_border.draw_set_transform(Vector2(x, b), -PI * 0.5)
				Report.centered(_border, font, Vector2.ZERO, text, 11 * u, INK)
				_border.draw_set_transform(Vector2.ZERO)
	Report.centered(_border, font, Vector2(_neat.position.x + 40 * u, _sheet.position.y + _sheet.size.y - 13 * u), "RESTRICTED", 11 * u, RED)


# ---- what the navigator drew before takeoff ----

## In from the east, a hard turn to the right after the drop, and home to the south-east.
func _draw_high_course() -> void:
	var u := _tall / 900.0
	var font := Report.hand()
	var run := Vector2.from_angle(deg_to_rad(Mission.HIGH_RUN - 90.0))
	var target := _spot(City.PLACE)
	var from := _spot(City.PLACE - run * Mission.HIGH_FAR)
	_pencil.draw_line(from, target - run * 13 * u, Color(LEAD, 0.85), 1.9 * u)
	_pencil.draw_line(from + Vector2(0, 0.6) * u, target - run * 14 * u, Color(LEAD, 0.5), 1.1 * u)
	for i in range(5, int(Mission.HIGH_FAR / MILE), 5):
		var at := target - run * i * MILE * _scale
		_pencil.draw_line(at - run.orthogonal() * 5 * u, at + run.orthogonal() * 5 * u, LEAD, 1.5 * u)
		Report.centered(_pencil, font, at + Vector2(0, 16) * u, str(i), 13 * u, LEAD)
	_pencil.draw_set_transform(target - run * 27000.0 * _scale, run.angle() - PI)
	Report.centered(_pencil, font, Vector2(0, -20 * u), "in %s   31,000 ft" % _degrees(deg_to_rad(Mission.HIGH_RUN)), 15 * u, LEAD)
	_pencil.draw_set_transform(Vector2.ZERO)
	# The turn starts at the drop, four miles short.
	var at := City.PLACE - run * 6300.0
	var heading := deg_to_rad(Mission.HIGH_RUN)
	var line := PackedVector2Array([_spot(at)])
	for i in 32:
		heading += deg_to_rad(Mission.ESCAPE) / 32.0
		at += Vector2.from_angle(heading - PI * 0.5) * 2400.0 * deg_to_rad(Mission.ESCAPE) / 32.0
		line.append(_spot(at))
	at += Vector2.from_angle(heading - PI * 0.5) * 15000.0
	line.append(_spot(at))
	_pencil.draw_multiline(_dashes(line, 7 * u, 4 * u), Color(LEAD, 0.9), 1.7 * u)
	Report.centered(_pencil, font, _spot(at) + Vector2(10, -16) * u, "out %s" % _degrees(heading), 15 * u, LEAD)
	for i in 2:
		_pencil.draw_arc(target, (13.0 + i * 0.9) * u, 0.3 + i, 0.3 + i + TAU * 0.97, 40, RED, 1.7 * u)
	_pencil.draw_string(font, target + Vector2(-112, -30) * u, "TARGET", HORIZONTAL_ALIGNMENT_LEFT, -1, int(20 * u), RED)
	_pencil.draw_string(font, target + Vector2(-112, -14) * u, "the T bridge", HORIZONTAL_ALIGNMENT_LEFT, -1, int(14 * u), RED)


func _draw_course() -> void:
	if _high:
		_draw_high_course()
		return
	var u := _tall / 900.0
	var home := _spot(Vector2.ZERO)
	var font := Report.hand()
	var many := Land.sites.size() > 1
	# From one target to the next.
	for i in Land.sites.size() - 1:
		var from := _spot(Land.sites[i].place)
		var to := _spot(Land.sites[i + 1].place)
		if from.distance_to(to) > 40 * u:
			var leg := from.direction_to(to)
			_pencil.draw_multiline(_dashes(PackedVector2Array([from + leg * 20 * u, to - leg * 20 * u]), 7 * u, 4 * u), Color(LEAD, 0.8), 1.5 * u)
	for i in Land.sites.size():
		var site := Land.sites[i]
		var place: Vector2 = site.place
		var target := _spot(place)
		var way := home.direction_to(target)
		var side := way.orthogonal()
		# A ruled line, gone over twice.
		_pencil.draw_line(home, target - way * 13 * u, Color(LEAD, 0.85), 1.9 * u)
		_pencil.draw_line(home + side * 0.5 * u, target - way * 14 * u - side * 0.6 * u, Color(LEAD, 0.5), 1.1 * u)
		var far := place.length()
		for n in range(5, int(far / MILE), 5):
			var at := home + way * n * MILE * _scale
			_pencil.draw_line(at - side * 5 * u, at + side * 5 * u, LEAD, 1.5 * u)
			if not many:
				Report.centered(_pencil, font, at - side * 15 * u, str(n), 13 * u, LEAD)
		var out := fposmod(atan2(place.x, -place.y), TAU)
		# Written so that it can be read from below.
		var turn := way.angle() if way.x >= 0.0 else way.angle() + PI
		var other := 1.0 if many and i % 2 else -1.0
		_pencil.draw_set_transform(home + (target - home) * (0.80 if not many else 0.70 if i % 2 else 0.46), turn)
		Report.centered(_pencil, font, Vector2(0, (20 if other > 0.0 else -20) * u), "out %s   %.1f mi" % [_degrees(out), far / MILE], 15 * u, LEAD)
		if not many:
			_pencil.draw_set_transform(home + (target - home) * 0.29, turn)
			Report.centered(_pencil, font, Vector2(0, -20 * u), "back %s" % _degrees(out + PI), 15 * u, LEAD)
		_pencil.draw_set_transform(Vector2.ZERO)
		# Red pencil around the target.
		for k in 2:
			_pencil.draw_arc(target, (13.0 + k * 0.9) * u, 0.3 + k, 0.3 + k + TAU * 0.97, 40, RED, 1.7 * u)
		for spoke in 4:
			var d := Vector2.RIGHT.rotated(spoke * PI * 0.5)
			_pencil.draw_line(target + d * 9 * u, target + d * 19 * u, RED, 1.8 * u)
		if many and site.get("done", false):
			for d: Vector2 in [Vector2(1, 1), Vector2(1, -1)]:
				_pencil.draw_line(target - d * 14 * u, target + d * 14 * u, RED, 2.6 * u)
		_pencil.draw_string(font, target + Vector2(24, -28) * u, "TARGET" if not many else "%d" % (i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, int(20 * u), RED)
		_pencil.draw_string(font, target + Vector2(25 if not many else 42, -12 if not many else -28) * u, site.name, HORIZONTAL_ALIGNMENT_LEFT, -1, int((14 if not many else 16) * u), RED)
	_pencil.draw_string(font, home + Vector2(30, 26) * u, "HOME", HORIZONTAL_ALIGNMENT_LEFT, -1, int(18 * u), LEAD)


# ---- the log sheet: printed form here, pencilled numbers in _draw_log ----

const FORM := ["POSITION", "", "HEADING FLOWN", "GROUND SPEED", "ALTITUDE", "", "STEER", "TURN", "DISTANCE", "TIME LEFT"]


## Where row i of the form is written, from the top of the pad.
func _row(i: int) -> float:
	return _pad_at.size.x * (0.345 + i * 0.1205)


func _draw_form() -> void:
	var w := _pad_at.size.x
	var bold := Report.face(Report.PRINTED, 700)
	var plain := Report.face(Report.PRINTED)
	_form.draw_set_transform(_pad_at.position)
	Report.centered(_form, plain, Vector2(w * 0.5, w * 0.075), "ARMY AIR FORCES", w * 0.034, INK)
	Report.centered(_form, bold, Vector2(w * 0.5, w * 0.135), "NAVIGATOR'S LOG", w * 0.068, INK)
	for y: float in [0.190, 0.200]:
		_form.draw_line(Vector2(w * 0.06, w * y), Vector2(w * 0.94, w * y), INK, w * (0.006 if y < 0.195 else 0.002))
	for i in FORM.size():
		var y := _row(i)
		if i == 5:
			_form.draw_rect(Rect2(w * 0.06, y - w * 0.082, w * 0.88, w * 0.112), Color(INK, 0.10))
		_form.draw_line(Vector2(w * 0.06, y + w * 0.030), Vector2(w * 0.94, y + w * 0.030), Color(INK, 0.7), w * 0.0026)
		_form.draw_string(bold, Vector2(w * 0.07, y - w * 0.002), FORM[i], HORIZONTAL_ALIGNMENT_LEFT, -1, int(w * 0.040), INK)
	_form.draw_line(Vector2(w * 0.435, _row(0) - w * 0.09), Vector2(w * 0.435, _row(5) - w * 0.082), Color(INK, 0.7), w * 0.0026)
	_form.draw_line(Vector2(w * 0.435, _row(5) + w * 0.030), Vector2(w * 0.435, _row(9) + w * 0.030), Color(INK, 0.7), w * 0.0026)
	_form.draw_string(plain, Vector2(w * 0.06, _row(9) + w * 0.095), "AAF FORM 21-B", HORIZONTAL_ALIGNMENT_LEFT, -1, int(w * 0.030), Color(INK, 0.8))
	_form.draw_set_transform(Vector2.ZERO)


func _draw_log() -> void:
	if _notes.is_empty():
		return
	var w := _pad_at.size.x
	var font := Report.hand()
	for i in _notes.size():
		var at := Vector2(w * 0.465, _row(i) + w * 0.006)
		var tall := w * 0.076
		if i == 5:
			Report.centered(_log, font, Vector2(w * 0.5, _row(5) - w * 0.024), _notes[i], w * 0.070, RED)
			continue
		if i < 2:
			tall = w * 0.064
		elif i == 7:
			tall = w * 0.062
		elif i == 6:
			tall = w * 0.090
		_log.draw_string(font, at, _notes[i], HORIZONTAL_ALIGNMENT_LEFT, -1, int(tall), LEAD)


func _draw_trail() -> void:
	var u := _tall / 900.0
	for p in _trail:
		var at := _spot(p)
		if _neat.has_point(at):
			_dots.draw_circle(at, 1.7 * u, Color(MARK, 0.85), true, -1.0, true)


## A small plane seen from above, nose up. The node turns with the heading.
func _draw_plane() -> void:
	var u := _tall / 900.0
	for stroke: Array in [[0, -13, 0, 13, 3.0], [-17, -2, 17, -2, 3.0], [-6, 11, 6, 11, 2.2]]:
		_plane.draw_line(Vector2(stroke[0], stroke[1]) * u, Vector2(stroke[2], stroke[3]) * u, MARK, stroke[4] * u, true)
	for x: float in [-10.0, -5.5, 5.5, 10.0]:
		_plane.draw_line(Vector2(x, -5.5) * u, Vector2(x, -2) * u, MARK, 1.6 * u, true)
	_plane.draw_dashed_line(Vector2(0, -17) * u, Vector2(0, -46) * u, Color(MARK, 0.75), 1.2 * u, 4 * u, true, true)
