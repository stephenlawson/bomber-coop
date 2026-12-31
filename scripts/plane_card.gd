class_name PlaneCard
extends Control
## The whole plane in the corner of the screen, from the side and from above:
## the turrets that follow you, how everyone aboard is, what is shot up, the
## engines and the fuel.

const WIDE := 268.0            # all of these are for a screen 900 high
const PAD := 9.0
const GAP := 4.0
const AREAS := {"top": Vector4(-22.5, -15.5, 45.0, 32.0), "side": Vector4(-16.0, -3.5, 32.0, 11.0)}      # as in tools/draw_plane_card.py
# What we show of them, in meters. Side: from nose to tail and bottom to top. Top: half the span.
const SIZES := {
	"b29": {"nose": -15.3, "back": 16.2, "low": -2.7, "high": 6.4, "span": 22.2},
	"b17": {"nose": -12.8, "back": 12.4, "low": -2.6, "high": 5.0, "span": 17.8},
}
const YOURS := Color(1.0, 0.74, 0.20)
const WHOLE := Color(0.60, 0.86, 0.56)
const HURT := Color(1.0, 0.56, 0.16)
const RED := Color(0.96, 0.27, 0.18)
const DEAD := Color(0.66, 0.67, 0.68)
const PALE := Color(0.90, 0.90, 0.84)
const DARK := Color(0.03, 0.04, 0.04)

enum { GOOD, DYING, GONE }

var game: Node
var me: CrewMember             # whose turrets light up

var _u := 1.0
var _side := ColorRect.new()
var _top := ColorRect.new()
var _marks := Control.new()
var _plane := ""
var _size: Dictionary
var _flipped := false          # from the right, for a gun on that side
var _side_scale := 1.0         # dots in a meter
var _top_scale := 1.0
var _clock := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for view: ColorRect in [_side, _top]:
		var look := ShaderMaterial.new()
		look.shader = preload("res://shaders/plane_card.gdshader")
		view.material = look
		view.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(view)
	_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marks.draw.connect(_draw_marks)
	add_child(_marks)


## bottom: how much room to leave under it.
func show_plane(of: Node, member: CrewMember, bottom: float, delta: float) -> void:
	game = of
	me = member
	_clock += delta
	var screen := get_viewport_rect().size
	_u = clampf(screen.y / 900.0, 0.75, 2.0)
	if _plane != game.hull.title:
		_plane = game.hull.title
		_size = SIZES[_plane]
		_set_up(_top, "top", Vector4(-_size.span, _size.nose, _size.span * 2.0, _size.back - _size.nose))
		_set_up(_side, "side", Vector4(_size.nose, _size.low, _size.back - _size.nose, _size.high - _size.low))
	_flipped = _guns().any(func(key: String) -> bool: return game.hull.turrets[key].at.x > 0.5)
	(_side.material as ShaderMaterial).set_shader_parameter("mirrored", _flipped)
	var room := (WIDE - PAD * 2.0) * _u
	_side_scale = room / (_size.back - _size.nose)
	_top_scale = room / (_size.span * 2.0)
	_side.position = Vector2(PAD, PAD) * _u
	_side.size = Vector2(room, (_size.high - _size.low) * _side_scale)
	_top.position = Vector2(PAD * _u, _side.position.y + _side.size.y + GAP * _u)
	_top.size = Vector2(room, (_size.back - _size.nose) * _top_scale)
	size = Vector2(WIDE * _u, _top.position.y + _top.size.y + PAD * _u)
	position = Vector2(24.0, screen.y - bottom - size.y)
	_marks.size = size
	var torn: PackedFloat32Array = game.combat.damage.torn
	for view: ColorRect in [_side, _top]:
		(view.material as ShaderMaterial).set_shader_parameter("torn", Vector3(torn[0], torn[1], torn[2]))
	queue_redraw()
	_marks.queue_redraw()


func _set_up(view: ColorRect, kind: String, window: Vector4) -> void:
	var look := view.material as ShaderMaterial
	var area: Vector4 = AREAS[kind]
	if kind == "side":         # there the picture's top is up
		window.y = area.y + area.w - (_size.high - area.y)
		area.y = AREAS.side.y
	look.set_shader_parameter("card", Models.texture("card_%s_%s" % [_plane, kind]))
	look.set_shader_parameter("area", area)
	look.set_shader_parameter("window", window)
	look.set_shader_parameter("from_above", kind == "top")
	var tail := 99.0
	for box: Dictionary in game.hull.hit_boxes:
		if box.part == "tail":
			tail = minf(tail, box.box.position.z)
	look.set_shader_parameter("tail_from", tail)


func _draw() -> void:
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.03, 0.04, 0.045, 0.62)
	back.set_corner_radius_all(roundi(6 * _u))
	back.border_color = Color(0.80, 0.80, 0.70, 0.22)
	back.set_border_width_all(1)
	draw_style_box(back, Rect2(Vector2.ZERO, size))


# --- where things are --------------------------------------------------------

func _from_side(at: Vector3) -> Vector2:
	var along := (at.z - float(_size.nose)) * _side_scale
	return _side.position + Vector2(_side.size.x - along if _flipped else along, (float(_size.high) - at.y) * _side_scale)


func _from_above(at: Vector3) -> Vector2:
	return _top.position + Vector2((at.x + float(_size.span)) * _top_scale, (at.z - float(_size.nose)) * _top_scale)


## The turrets this seat may use.
func _guns() -> Array:
	return game.hull.stations[me.station].get("turrets", []) if me and me.seated and game.hull.stations.has(me.station) else []


## [how, turret] for everything on the plane: whether it follows me now, could but
## somebody else has it, could but I picked another, or is not for my seat.
func turrets() -> Dictionary:
	var out := {}
	var mine := _guns()
	for key: String in game.hull.turrets:
		var who: String = game.combat.aims.get(key, "")
		if not mine.has(key):
			out[key] = "other"
		elif who == me.station:
			out[key] = "mine"
		elif me.pick > 0 and mine[me.pick - 1] != key:
			out[key] = "left"
		else:
			out[key] = "taken" if who != "" else "free"
	return out


static func state(p: Dictionary) -> int:
	return GONE if p.dead else (DYING if p.down or p.bleed > 0.0 else GOOD)


# --- drawing -----------------------------------------------------------------

func _draw_marks() -> void:
	if game == null:
		return
	_draw_turrets()
	if Ammo.limited:
		_draw_ammo()
	_draw_engines()
	_draw_harm()
	if game.mission.on:
		_draw_fuel(0)
		_draw_fuel(1)
	_draw_crew()
	for spot: int in game.fires.burning:
		_flame(_from_above(game.fires.plan.spots[spot].at), 7.0 + 5.0 * float(game.fires.burning[spot]))


func _draw_turrets() -> void:
	var all := turrets()
	for pass_ in 2:            # mine on top of the rest
		for key: String in all:
			var how: String = all[key]
			if (how == "mine") != (pass_ == 1):
				continue
			var turret: Dictionary = game.hull.turrets[key]
			var at := _from_side(turret.at)
			var hand: bool = turret.has("hand")
			var way: Vector3 = -game.hull._pointing(key).z
			if hand and (float(turret.at.x) > 0.0) != _flipped:
				continue       # on the far side of the plane
			match how:
				"mine":
					_barrels(at, Vector2(-way.z if _flipped else way.z, -way.y))
					_barrels(_from_above(turret.at), Vector2(way.x, way.z))
				"taken", "free":
					_marks.draw_circle(at, 4.6 * _u, Color(DARK, 0.7), true, -1.0, true)
					_marks.draw_arc(at, 4.6 * _u, 0.0, TAU, 24, YOURS, 1.6 * _u, true)
					if how == "taken":
						var name_: String = game.hull.stations[game.combat.aims[key]].label
						_write(name_, at + Vector2(0, -9.0 if turret.up else 17.0) * _u, 10, Color(YOURS, 0.9), 0)
				"left":
					_marks.draw_arc(at, 4.0 * _u, 0.0, TAU, 24, Color(YOURS, 0.55), 1.2 * _u, true)
				_:
					_marks.draw_circle(at, 2.6 * _u, Color(PALE, 0.60 if game.combat.aims.has(key) else 0.35), true, -1.0, true)


## What each turret has left: a ring that empties. The guns at the B-17's windows are
## next to each other from the side, so theirs are in the view from above.
func _draw_ammo() -> void:
	for key: String in game.hull.turrets:
		var share: float = game.ammo.share(key)
		var turret: Dictionary = game.hull.turrets[key]
		var hand: bool = turret.has("hand")
		var at := _from_above(turret.at) if hand else _from_side(turret.at)
		var color := WHOLE if share > 0.5 else (HURT if share > Ammo.LOW else RED)
		if share <= 0.0:
			color.a = 0.55 + 0.45 * sin(_clock * 7.0)
		var far := 8.4 * _u
		_marks.draw_arc(at, far, 0.0, TAU, 28, Color(DARK, 0.75), 3.4 * _u, true)
		if share > 0.0:
			_marks.draw_arc(at, far, -PI * 0.5, -PI * 0.5 + TAU * share, 28, color, 2.2 * _u, true)
		else:
			_marks.draw_arc(at, far, 0.0, TAU, 28, color, 2.2 * _u, true)
		if share <= Ammo.LOW:
			var beside := Vector2(17.0 * signf(float(turret.at.x)), 4.0) if hand else Vector2(0.0, -13.0 if turret.up else 21.0)
			_write("empty" if share <= 0.0 else str(ceili(game.ammo.left[key])), at + beside * _u, 10, color.lightened(0.2), int(-signf(float(turret.at.x))) if hand else 0)


func _barrels(at: Vector2, way: Vector2) -> void:
	_marks.draw_circle(at, 10.0 * _u, Color(YOURS, 0.22), true, -1.0, true)
	if way.length() > 0.12:
		_marks.draw_line(at, at + way * 17.0 * _u, DARK, 5.0 * _u, true)
		_marks.draw_line(at, at + way * 16.5 * _u, YOURS, 2.8 * _u, true)
	_marks.draw_circle(at, 5.8 * _u, DARK, true, -1.0, true)
	_marks.draw_circle(at, 4.8 * _u, YOURS, true, -1.0, true)


func _draw_engines() -> void:
	var hubs: Array = game.hull.shape().engines
	for i in hubs.size():
		var at := _from_above(Vector3(hubs[i][0], 0.0, float(hubs[i][2]) + 1.5))
		var health: float = game.combat.engines[i]
		var out := health <= 0.0
		var color := WHOLE.lerp(HURT, clampf((1.0 - health) * 2.0, 0.0, 1.0)).lerp(RED, clampf(1.0 - health * 2.0, 0.0, 1.0))
		_marks.draw_circle(at, 7.6 * _u, DARK, true, -1.0, true)
		_marks.draw_circle(at, 6.4 * _u, Color(0.16, 0.05, 0.04) if out else color, true, -1.0, true)
		if out:
			_cross(at, 4.2, RED, 2.4)
		else:
			_write(str(game.combat.engine_number(i)), at + Vector2(0, 3.9) * _u, 11, DARK, 0, false)
		if game.engine_fires.burning.has(i):
			_flame(at + Vector2(0, 3.0) * _u, 13.0)
		if health < 0.995:
			_write("OUT" if out else "%d%%" % ceili(health * 100.0), at + Vector2(0, -12.0) * _u, 10, RED if out else color, 0)


## How whole the wings and the tail are, once they are not.
func _draw_harm() -> void:
	var torn: PackedFloat32Array = game.combat.damage.torn
	var at := [_from_above(Vector3(-0.80 * float(_size.span), 0, _wing())), _from_above(Vector3(0.80 * float(_size.span), 0, _wing())),
		_from_side(Vector3(0, 0.55 * float(_size.high), _size.back)) + Vector2(18.0 if _flipped else -46.0, 0) * _u]
	for k in 3:
		if torn[k] >= 0.05:
			_write("%d%%" % roundi(100.0 - torn[k] * 100.0), at[k], 11, PALE.lerp(RED, clampf(torn[k] * 1.4, 0.0, 1.0)).lightened(0.15), 0)


## Just behind the wing tips.
func _wing() -> float:
	var back := -99.0
	for box: Dictionary in game.hull.hit_boxes:
		if box.part == "wing":
			back = maxf(back, box.box.end.z)
	return back + 2.6


func _draw_fuel(k: int) -> void:
	var d: Damage = game.combat.damage
	var wide := 58.0 * _u
	var left := _top.position.x + 1.0 * _u if k == 0 else _top.position.x + _top.size.x - wide - 1.0 * _u
	var low := _top.position.y + _top.size.y - 12.0 * _u
	var full := d.fuel[k]
	var leaking := d.leaks[k] > 0.08 and full > 0.0
	var color := WHOLE if full > 0.35 else (HURT if full > 0.12 else RED)
	_marks.draw_rect(Rect2(left - _u, low - 8.0 * _u, wide + 2.0 * _u, 8.0 * _u), Color(DARK, 0.85))
	_marks.draw_rect(Rect2(left, low - 7.0 * _u, wide * full, 6.0 * _u), Color(color, 0.95))
	_marks.draw_rect(Rect2(left - _u, low - 8.0 * _u, wide + 2.0 * _u, 8.0 * _u), Color(PALE, 0.45), false, 1.0)
	_write("fuel %d%%" % ceili(full * 100.0), Vector2(left if k == 0 else left + wide, low - 12.0 * _u), 11, PALE if full > 0.12 else RED, -1 if k == 0 else 1)
	if leaking or full <= 0.0:
		_write("leaking" if leaking else "dry", Vector2(left if k == 0 else left + wide, low + 10.0 * _u), 10, Color(HURT if leaking else RED, 0.65 + 0.35 * sin(_clock * 5.0)), -1 if k == 0 else 1)


## Everyone aboard, without names: a dot, a red cross for who is bleeding or has
## passed out, a gray X for the dead. A white ring is me.
func _draw_crew() -> void:
	var spots: Array[Vector2] = []
	var ids: Array = game.crew.keys()
	ids.sort()
	ids = ids.filter(func(id: int) -> bool: return not game.crew[id].falling)
	for id: int in ids:
		spots.append(_from_above(game.crew[id].shown_position() * Vector3(1.15, 1, 1)))
	# Side by side rather than on top of each other.
	for round_ in 4:
		for a in spots.size():
			for b in range(a + 1, spots.size()):
				var gap := spots[b] - spots[a]
				var least := 9.0 * _u
				if gap.length() < least:
					var way := gap.normalized() if gap.length() > 0.5 else Vector2(0, 1)
					spots[a] -= way * (least - gap.length()) * 0.5
					spots[b] += way * (least - gap.length()) * 0.5
	for i in ids.size():
		var at := spots[i]
		match state(game.wounds.of(ids[i])):
			GOOD:
				_marks.draw_circle(at, 4.4 * _u, DARK, true, -1.0, true)
				_marks.draw_circle(at, 3.4 * _u, WHOLE, true, -1.0, true)
			DYING:
				var beat := 1.0 + 0.16 * sin(_clock * 7.0)
				_marks.draw_circle(at, 6.6 * _u * beat, PALE, true, -1.0, true)
				_marks.draw_rect(Rect2(at - Vector2(4.6, 1.6) * _u * beat, Vector2(9.2, 3.2) * _u * beat), RED)
				_marks.draw_rect(Rect2(at - Vector2(1.6, 4.6) * _u * beat, Vector2(3.2, 9.2) * _u * beat), RED)
			GONE:
				_marks.draw_circle(at, 5.6 * _u, DARK, true, -1.0, true)
				_cross(at, 3.2, DEAD, 2.0)
		if me and ids[i] == me.id:
			_marks.draw_arc(at, 7.6 * _u, 0.0, TAU, 28, Color.WHITE, 1.3 * _u, true)


func _cross(at: Vector2, half: float, color: Color, thick: float) -> void:
	for way: Vector2 in [Vector2(1, 1), Vector2(1, -1)]:
		_marks.draw_line(at - way * half * _u, at + way * half * _u, color, thick * _u, true)


func _flame(at: Vector2, tall: float) -> void:
	for part: Array in [[1.0, Color(0.98, 0.36, 0.08)], [0.58, Color(1.0, 0.86, 0.32)]]:
		var h := tall * float(part[0]) * _u * (1.0 + 0.12 * sin(_clock * 13.0 + at.x))
		var lean := h * 0.10 * sin(_clock * 9.0)
		_marks.draw_colored_polygon(PackedVector2Array([at + Vector2(-h * 0.26, 0), at + Vector2(-h * 0.36, -h * 0.30), at + Vector2(-h * 0.10 + lean, -h * 0.62),
			at + Vector2(lean, -h), at + Vector2(h * 0.18 + lean, -h * 0.58), at + Vector2(h * 0.36, -h * 0.28), at + Vector2(h * 0.24, 0), at + Vector2(0, h * 0.10)]), part[1])


## side: -1 starts there, 1 ends there, 0 is centered.
func _write(text: String, at: Vector2, tall: float, color: Color, side: int, outline := true) -> void:
	var font := ThemeDB.fallback_font
	var high := roundi(tall * _u)
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, high).x
	at.x = clampf(at.x - wide * (side + 1) * 0.5, 3.0, size.x - wide - 3.0)
	if outline:
		_marks.draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, high, 4, Color(DARK, 0.8))
	_marks.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, high, color)
