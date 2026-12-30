class_name ScenerySite
extends Node3D
## A target, as sites.gd describes it. Every building has a whole and a ruined shape,
## and show_damage picks one. What stands around them depends on the place.

enum {WALL, ROOF, GLASS, BRICK, CONCRETE, RUBBLE, STEEL, PLAIN}

const K := preload("res://scripts/scenery_kit.gd")
const Props := preload("res://scripts/scenery_props.gd")

var site: Dictionary
var guns: SceneryGuns
var _to_sun: Vector3
var _mat: ShaderMaterial
var _whole: Array[MeshInstance3D] = []
var _whole_shade: Array[MeshInstance3D] = []
var _ruin: Array[MeshInstance3D] = []
var _ruin_shade: Array[MeshInstance3D] = []
var _smoke: Array = []           # per building: [smoke when hit, fire when destroyed]
var _chimneys: Array[Plume] = []
var _last := PackedFloat32Array()
var _rng := RandomNumberGenerator.new()


static func face(kind: int, shade := 0.5) -> Color:
	return Color(kind / 8.0, shade, 0.0, 1.0)


func _init(which: Dictionary) -> void:
	site = which
	guns = SceneryGuns.new(site)


func _ready() -> void:
	_to_sun = (get_parent() as OutsideWorld)._to_sun
	_rng.seed = 1944
	_mat = Scenery._with_noise(preload("res://shaders/building.gdshader"))
	_add_buildings()
	_dress()
	add_child(guns)


# --- damage -----------------------------------------------------------------

## All the harm of this mission. This site's part starts at site.first.
func show_damage(all: PackedFloat32Array) -> void:
	var harm := all.slice(site.first, site.first + site.works.size())
	if harm == _last:
		return
	for i in mini(harm.size(), _whole.size()):
		if i < _last.size() and _last[i] == harm[i]:
			continue
		var gone := harm[i] >= 0.99
		_whole[i].visible = not gone
		_whole_shade[i].visible = not gone
		_ruin[i].visible = gone
		_ruin_shade[i].visible = gone
		_whole[i].set_instance_shader_parameter("harm", clampf(harm[i], 0.0, 1.0))
		_burn(i, 0, harm[i] > 0.2 and not gone)
		_burn(i, 1, gone)
		if site.works[i][5] in ["power", "stills"]:
			for plume in _chimneys:
				if absf(plume.position.x - site.works[i][0]) < site.works[i][2] * 0.5:
					plume.visible = harm[i] < 0.6
	_last = harm.duplicate()


## Smoke is made the first time it is needed and hidden when it is not.
func _burn(i: int, which: int, on: bool) -> void:
	if _smoke[i][which] == null:
		if not on:
			return
		var w: Array = site.works[i]
		var big := clampf(sqrt(w[2] * w[4]) / 110.0, 0.35, 1.1)
		var oil: bool = w[5] in ["tank", "stills", "ship"]
		var holder := Node3D.new()
		add_child(holder)
		if w[5] == "plane":
			if which == 1:
				var plume := Plume.column(90.0, 7.0, Color(0.026, 0.025, 0.024), 0.85, true)
				plume.position = Vector3(w[0], 0.8, w[1])
				holder.add_child(plume)
		elif w[5] == "bridge":
			if which == 1:
				var plume := Plume.column(110.0, 14.0, Color(0.085, 0.080, 0.075), 0.55)
				plume.position = Vector3(w[0], 2.0, w[1] + 30.0)
				holder.add_child(plume)
		elif which == 0:
			var plume := Plume.column(120.0 * big + 30.0, 11.0 + 9.0 * big, Color(0.085, 0.080, 0.075), 0.62)
			plume.position = Vector3(w[0] + w[2] * 0.12, w[3] * 0.8, w[1] - w[4] * 0.1)
			holder.add_child(plume)
		else:
			for k in (2 if big > 0.8 and not oil else 1):
				var plume := Plume.column((330.0 if oil else 250.0) * (0.7 + 0.5 * big), 20.0 + 26.0 * big, Color(0.020, 0.019, 0.018) if oil else Color(0.036, 0.033, 0.031), 0.90, true)
				plume.position = Vector3(w[0] + (k - 0.35) * w[2] * 0.4 * float(big > 0.8), 2.0, w[1] + (0.3 - k * 0.6) * w[4] * 0.5 * float(big > 0.8))
				holder.add_child(plume)
		_smoke[i][which] = holder
	_smoke[i][which].visible = on


# --- the buildings ----------------------------------------------------------

func _add_buildings() -> void:
	var shapes: Dictionary = {}
	var walls := [Vector3(0.150, 0.148, 0.130), Vector3(0.118, 0.124, 0.112), Vector3(0.175, 0.165, 0.140), Vector3(0.105, 0.114, 0.118)]
	var roofs := [Vector3(0.112, 0.114, 0.112), Vector3(0.066, 0.069, 0.072), Vector3(0.165, 0.163, 0.152), Vector3(0.088, 0.094, 0.084)]
	for i in site.works.size():
		var w: Array = site.works[i]
		var key := "%s %d %d" % [w[5], w[2], w[4]]
		if not shapes.has(key):
			var kit := K.new()
			var size := Vector3(w[2], w[3], w[4])
			match w[5]:
				"shop": _shop(kit, size)
				"hall": _hall(kit, size)
				"power": _power(kit, size)
				"tank": _tank(kit, size)
				"office": _office(kit, size)
				"stills": _stills(kit, size)
				"bridge": _bridge(kit, size, 0)
				"hangar":
					kit = SceneryModels.kit("hangar")
					kit.paint = K.look(0.200, 0.190, 0.165, K.EARTH)
					kit.box(Vector3(0, 0.04, 0), Vector3(58.0, 0.08, 45.6))
				"ship": kit = Props.ship()
				"plane": _plane_far(kit)
				_: _shed(kit, size)
			var ruin := K.new()
			match w[5]:
				"ship": ruin.add(kit, Transform3D(Basis(Vector3.BACK, 0.42) * Basis(Vector3.RIGHT, 0.045), Vector3(0, -4.2, 0)))
				"bridge": _bridge(ruin, size, 1)
				"plane": _burnt_plane(ruin)
				_: ruin = _wreck(size, w[5])
			shapes[key] = [kit.mesh(), ruin.mesh()]
		var at := Transform3D(Basis.IDENTITY, Vector3(w[0], 0, w[1]))
		for which in 2:
			# These come painted, the buildings get their looks from their own shader.
			var painted: bool = w[5] in ["ship", "plane", "bridge"] or w[5] == "hangar" and which == 0
			var node := Scenery.put(self, shapes[key][which], Scenery.prop() if painted else _mat, at)
			node.set_instance_shader_parameter("shift", fposmod(i * 0.381 + 0.13, 1.0))
			node.set_instance_shader_parameter("wall", walls[i % 4] if w[5] != "tank" else Vector3(0.215, 0.215, 0.200))
			node.set_instance_shader_parameter("roof", roofs[(i + i / 4) % 4] if w[5] != "tank" else Vector3(0.150, 0.150, 0.138))
			(_whole if which == 0 else _ruin).append(node)
		_ruin[i].visible = false
		if w[5] == "plane":
			_park(w[0], w[1], _whole[i])
		var shades := [[w[0], w[1], w[2], w[4] if w[5] != "tank" else 0.0, w[3] * float({"shop": 0.8, "hall": 0.8, "ship": 0.4, "bridge": 0.6, "stills": 0.35}.get(w[5], 0.95))]]
		if w[5] == "power":
			for x: float in [-18.0, 0.0, 18.0]:
				shades.append([w[0] + x, w[1] - 29.0, 4.0, 0.0, 52.0])
		elif w[5] == "hall":
			for x: float in [-1.0, 0.0, 1.0]:
				shades.append([w[0] + x * w[2] / 3.0, w[1], 14.0, w[4], w[3]])
		_whole_shade.append(Scenery.shade(self, _to_sun, shades))
		_ruin_shade.append(Scenery.shade(self, _to_sun, [[w[0], w[1], w[2], w[4], 4.0]]))
		_ruin_shade[i].visible = false
		_smoke.append([null, null])
	for w: Array in site.works:
		if w[5] == "power":
			for x: float in [-18.0, 0.0, 18.0]:
				_add_smoke(Vector3(w[0] + x, 52.0, w[1] - w[4] * 0.5 - 7.0))
		elif w[5] == "stills":
			_add_smoke(Vector3(w[0] + w[2] * 0.5 - 6.0, 34.5, w[1] - w[4] * 0.5 + 5.0))


func _add_smoke(at: Vector3) -> void:
	var plume := Plume.column(150.0, 11.0, Color(0.100, 0.096, 0.092), 0.62)
	plume.position = at
	add_child(plume)
	_chimneys.append(plume)


## A turning ventilator on a roof.
func _cowl(k: SceneryKit, at: Vector3, size := 1.0) -> void:
	k.paint = face(STEEL, 0.9)
	k.lathe(PackedVector2Array([Vector2(0.45, 0.0), Vector2(0.45, 0.9), Vector2(0.75, 1.0), Vector2(0.75, 1.5), Vector2(0.0, 1.8)]), 8, Transform3D(Basis.from_scale(Vector3.ONE * size), at))


func _door(k: SceneryKit, at: Vector3, wide: float, high: float, turn: Basis) -> void:
	k.paint = face(PLAIN, 0.30)
	k.box(at + Vector3(0, high * 0.5, 0), Vector3(wide, high, 0.35), turn)
	k.paint = face(PLAIN, 0.42)
	for i in int(wide / 3.0) + 1:
		k.box(at + turn * Vector3(-wide * 0.5 + i * 3.0, high * 0.5, 0.05), Vector3(0.25, high, 0.36), turn)
	k.paint = face(STEEL, 0.6)
	k.box(at + Vector3(0, high + 0.2, 0), Vector3(wide * 1.5, 0.3, 0.5), turn)


## Rows of roof teeth with their glass to the north.
func _shop(k: SceneryKit, s: Vector3) -> void:
	var half := s * 0.5
	var eave := s.y - 5.0
	var teeth := roundi(s.z / 10.0)
	var deep := s.z / teeth
	k.paint = face(WALL)
	k.quad(Vector3(half.x, 0, half.z), Vector3(half.x, 0, -half.z), Vector3(half.x, eave, -half.z), Vector3(half.x, eave, half.z))
	k.quad(Vector3(-half.x, 0, -half.z), Vector3(-half.x, 0, half.z), Vector3(-half.x, eave, half.z), Vector3(-half.x, eave, -half.z))
	k.quad(Vector3(half.x, 0, -half.z), Vector3(-half.x, 0, -half.z), Vector3(-half.x, eave, -half.z), Vector3(half.x, eave, -half.z))
	k.quad(Vector3(-half.x, 0, half.z), Vector3(half.x, 0, half.z), Vector3(half.x, eave, half.z), Vector3(-half.x, eave, half.z))
	for i in teeth:
		var z := -half.z + i * deep
		var ridge := z + 1.3
		k.paint = face(GLASS)
		k.quad(Vector3(half.x, eave + 0.9, z + 0.24), Vector3(-half.x, eave + 0.9, z + 0.24), Vector3(-half.x, s.y - 0.4, ridge - 0.1), Vector3(half.x, s.y - 0.4, ridge - 0.1))
		k.paint = face(PLAIN, 0.42)
		k.quad(Vector3(half.x, eave, z), Vector3(-half.x, eave, z), Vector3(-half.x, eave + 0.9, z + 0.24), Vector3(half.x, eave + 0.9, z + 0.24))
		k.box(Vector3(0, s.y - 0.15, ridge), Vector3(s.x + 0.3, 0.5, 0.7))
		k.fade(Vector3(-half.x, eave, z + deep), Vector3(half.x, eave, z + deep), Vector3(half.x, s.y, ridge), Vector3(-half.x, s.y, ridge), face(ROOF, 0.40), face(ROOF, 0.54))
		k.paint = face(PLAIN, 0.46)
		k.tri(Vector3(half.x, eave, z + deep), Vector3(half.x, eave, z), Vector3(half.x, s.y, ridge))
		k.tri(Vector3(-half.x, eave, z), Vector3(-half.x, eave, z + deep), Vector3(-half.x, s.y, ridge))
		k.paint = face(STEEL, 0.32)             # the gutter in the valley
		k.box(Vector3(0, eave + 0.12, z + deep - 0.25), Vector3(s.x, 0.25, 0.7))
		var tilt := Basis(Vector3.RIGHT, atan2(5.0, deep - 1.3))
		for x: float in [-half.x / 3.0, half.x / 3.0]:       # fire walls between the bays
			k.paint = face(BRICK, 0.62)
			k.box(Vector3(x, (eave + s.y) * 0.5 + 0.35, (z + deep + ridge) * 0.5), Vector3(0.7, 0.9, (deep - 1.3) * 1.14), tilt)
		var x := -half.x + _rng.randf_range(4.0, 9.0)
		while x < half.x - 4.0:
			var down := _rng.randf_range(0.25, 0.7)
			var y := lerpf(s.y, eave, down)
			var spot := Vector3(x, y - 0.15, lerpf(ridge, z + deep, down))
			var pick := _rng.randf()
			if pick < 0.5:
				_cowl(k, spot, _rng.randf_range(0.9, 1.3))
			elif pick < 0.75:           # a patch of other iron
				k.paint = face(ROOF, _rng.randf_range(0.30, 0.78))
				k.box(spot + Vector3(0, 0.13, 0), Vector3(_rng.randf_range(2.0, 6.0), 0.06, _rng.randf_range(2.0, 5.0)), tilt)
			else:
				k.paint = face(STEEL, 0.55)
				k.box(spot + Vector3(0, 0.6, 0), Vector3(1.6, 1.4, 1.4))
			x += _rng.randf_range(7.0, 15.0)
	# Along the sides: buttresses, pipes, doors and a lean-to.
	for side: float in [-1.0, 1.0]:
		k.paint = face(STEEL, 0.8)
		for i in teeth + 1:
			k.box(Vector3(side * (half.x + 0.12), eave * 0.5, -half.z + i * deep), Vector3(0.4, eave, 0.3))
		var turn := Basis(Vector3.UP, side * PI * 0.5)
		_door(k, Vector3(side * (half.x + 0.1), 0, half.z * 0.45), 7.0, 5.6, turn)
		k.paint = face(STEEL, 0.75)
		k.tube(Vector3(side * (half.x + 0.7), 6.2, -half.z + 2.0), Vector3(side * (half.x + 0.7), 6.2, half.z - 2.0), 0.28)
	for x: float in [-0.6, 0.0, 0.6]:
		_door(k, Vector3(x * half.x, 0, half.z + 0.1), 8.0, 6.0, Basis.IDENTITY)
	_lean_to(k, Vector3(half.x + 2.6, 0, -half.z * 0.45), Vector3(5.0, 4.4, s.z * 0.32))


## A low room against a wall that lies on its -x side.
func _lean_to(k: SceneryKit, at: Vector3, s: Vector3) -> void:
	var h := s * 0.5
	k.paint = face(BRICK, 0.6)
	k.box(at + Vector3(0, s.y * 0.36, 0), Vector3(s.x, s.y * 0.72, s.z))
	k.paint = face(GLASS)
	for i in int(s.z / 4.0):
		k.box(at + Vector3(h.x + 0.02, 1.8, -h.z + 2.0 + i * 4.0), Vector3(0.08, 1.4, 2.2))
	k.paint = face(ROOF, 0.62)
	k.box(at + Vector3(0.1, s.y * 0.86, 0), Vector3(s.x * 1.08, 0.14, s.z + 0.8), Basis(Vector3.BACK, -atan2(s.y * 0.24, s.x)))


## Three great bays side by side, each with a raised glass lantern.
func _hall(k: SceneryKit, s: Vector3) -> void:
	const LANTERN := 7.0          # half its width
	var half := s * 0.5
	var bay := s.x / 3.0
	var eave := s.y - 7.0
	var break_y := eave + 2.6
	var lit := s.y - 1.3
	k.paint = face(WALL)
	k.quad(Vector3(half.x, 0, half.z), Vector3(half.x, 0, -half.z), Vector3(half.x, eave, -half.z), Vector3(half.x, eave, half.z))
	k.quad(Vector3(-half.x, 0, -half.z), Vector3(-half.x, 0, half.z), Vector3(-half.x, eave, half.z), Vector3(-half.x, eave, -half.z))
	for b in 3:
		var x := (b - 1) * bay
		var hb := bay * 0.5
		var line := PackedVector2Array([Vector2(x - hb, 0), Vector2(x + hb, 0), Vector2(x + hb, eave), Vector2(x + LANTERN, break_y), Vector2(x + LANTERN, lit), Vector2(x, s.y), Vector2(x - LANTERN, lit), Vector2(x - LANTERN, break_y), Vector2(x - hb, eave)])
		for side: float in [-1.0, 1.0]:
			k.paint = face(PLAIN)
			k.slab(line, side * half.z - 0.25, side * half.z + 0.25)
			k.paint = face(GLASS)
			for w: float in [-0.75, 0.75]:
				k.box(Vector3(x + w * hb, eave - 3.4, side * (half.z + 0.2)), Vector3(hb * 0.42, 4.6, 0.2))
			k.box(Vector3(x, lit - 1.5, side * (half.z + 0.2)), Vector3(LANTERN * 1.5, 2.2, 0.2))
			_door(k, Vector3(x, 0, side * (half.z + 0.3)), 22.0 if side > 0.0 else 12.0, 8.6 if side > 0.0 else 6.0, Basis.IDENTITY)
		for side: float in [-1.0, 1.0]:
			# The lantern throws its shadow on the roof to the east of it.
			var near := face(ROOF, 0.20 if side > 0.0 else 0.46)
			var foot := [Vector3(x + side * hb, eave, half.z), Vector3(x + side * hb, eave, -half.z), Vector3(x + side * LANTERN, break_y, -half.z), Vector3(x + side * LANTERN, break_y, half.z)]
			var cut := 0.46 if side > 0.0 else 0.8
			var m0: Vector3 = foot[2].lerp(foot[1], cut)
			var m1: Vector3 = foot[3].lerp(foot[0], cut)
			var lines := [[foot[0], foot[1], m0, m1, face(ROOF, 0.44), face(ROOF, 0.56)], [m1, m0, foot[2], foot[3], face(ROOF, 0.24) if side > 0.0 else face(ROOF, 0.56), near]]
			for q: Array in lines:
				if side > 0.0:
					k.fade(q[0], q[1], q[2], q[3], q[4], q[5])
				else:
					k.fade(q[1], q[0], q[3], q[2], q[4], q[5])
			k.paint = face(GLASS, 0.6)
			var g := [Vector3(x + side * LANTERN, break_y, half.z), Vector3(x + side * LANTERN, break_y, -half.z), Vector3(x + side * LANTERN, lit, -half.z), Vector3(x + side * LANTERN, lit, half.z)]
			if side > 0.0:
				k.quad(g[0], g[1], g[2], g[3])
			else:
				k.quad(g[1], g[0], g[3], g[2])
			k.paint = face(ROOF, 0.60 if side < 0.0 else 0.52)
			var over := LANTERN + 0.6
			var t := [Vector3(x + side * over, lit - 0.05, half.z + 0.4), Vector3(x + side * over, lit - 0.05, -half.z - 0.4), Vector3(x, s.y + 0.06, -half.z - 0.4), Vector3(x, s.y + 0.06, half.z + 0.4)]
			if side > 0.0:
				k.quad(t[0], t[1], t[2], t[3])
			else:
				k.quad(t[1], t[0], t[3], t[2])
			var tilt := Basis(Vector3.BACK, -side * atan2(break_y - eave, hb - LANTERN))
			for i in int(s.z / 10.0):          # strips of glass in the slopes
				if _rng.randf() < 0.86:
					k.paint = face(GLASS, _rng.randf_range(0.45, 0.8))
					k.box(Vector3(x + side * (hb * 0.70), lerpf(break_y, eave, (hb * 0.70 - LANTERN) / (hb - LANTERN)) + 0.05, -half.z + 5.0 + i * 10.0), Vector3(6.6, 0.12, 2.6), tilt)
				if _rng.randf() < 0.35:
					k.paint = face(ROOF, _rng.randf_range(0.28, 0.80))
					k.box(Vector3(x + side * (hb * 0.72), lerpf(break_y, eave, (hb * 0.72 - LANTERN) / (hb - LANTERN)) + 0.03, -half.z + 9.7 + i * 10.0), Vector3(_rng.randf_range(3.0, 8.0), 0.08, _rng.randf_range(1.5, 4.0)), tilt)
		for i in int(s.z / 13.0):
			_cowl(k, Vector3(x + _rng.randf_range(-0.4, 0.4), s.y - 0.1, -half.z + 6.0 + i * 13.0 + _rng.randf_range(-1.5, 1.5)), 1.5)
		k.paint = face(STEEL, 0.55)
		if b < 2:
			k.box(Vector3(x + hb, eave + 0.1, 0), Vector3(1.8, 0.3, s.z - 0.4))
			for i in 3:
				k.box(Vector3(x + hb, eave + 1.0, -half.z * 0.6 + i * 41.0 + b * 9.0), Vector3(2.4, 1.8, 3.4))
	k.paint = face(STEEL, 0.8)
	for side: float in [-1.0, 1.0]:
		for i in int(s.z / 8.0) + 1:
			k.box(Vector3(side * (half.x + 0.15), eave * 0.5, -half.z + i * 8.0), Vector3(0.5, eave, 0.35))
	_lean_to(k, Vector3(half.x + 3.6, 0, half.z * 0.3), Vector3(7.0, 5.2, s.z * 0.45))


## The brick power house, with its chimneys along the north side.
func _power(k: SceneryKit, s: Vector3) -> void:
	var half := s * 0.5
	var split := 4.0              # the boiler house is north of this line
	var low := s.y * 0.62
	k.paint = face(BRICK)
	k.box(Vector3(0, s.y * 0.5, (split - half.z) * 0.5), Vector3(s.x, s.y, split + half.z))
	k.box(Vector3(0, low * 0.5, (split + half.z) * 0.5), Vector3(s.x - 2.0, low, half.z - split))
	k.paint = face(CONCRETE, 0.42)
	k.box(Vector3(0, s.y + 0.02, (split - half.z) * 0.5), Vector3(s.x - 1.2, 0.1, split + half.z - 1.2))
	k.paint = face(CONCRETE, 0.62)
	for z: float in [-half.z, split]:
		k.box(Vector3(0, s.y + 0.4, z), Vector3(s.x + 0.6, 1.0, 0.6))
	for x: float in [-half.x, half.x]:
		k.box(Vector3(x, s.y + 0.4, (split - half.z) * 0.5), Vector3(0.6, 1.0, split + half.z))
		k.box(Vector3(x * 0.965, low + 0.3, (split + half.z) * 0.5), Vector3(0.5, 0.8, half.z - split))
	# The engine room's glass roof ridge.
	var room := (split + half.z) * 0.5
	k.paint = face(ROOF, 0.62)
	k.slab(PackedVector2Array([Vector2(split + 0.4, low), Vector2(half.z + 0.5, low), Vector2(room, low + 3.4)]), -half.x + 1.2, half.x - 1.2, Transform3D(Basis(Vector3.BACK, Vector3.UP, Vector3.LEFT), Vector3.ZERO))
	k.paint = face(GLASS, 0.7)
	k.box(Vector3(0, low + 3.5, room), Vector3(s.x - 14.0, 1.0, 3.4))
	k.paint = face(ROOF, 0.55)
	k.box(Vector3(0, low + 4.1, room), Vector3(s.x - 13.4, 0.2, 4.2))
	# Tall windows between brick piers.
	for i in 10:
		var x := -half.x + 3.2 + i * (s.x - 6.4) / 9.0
		k.paint = face(GLASS, 0.6)
		k.box(Vector3(x, low * 0.48, half.z), Vector3(3.2, low * 0.62, 0.2))
		k.box(Vector3(x, low * 0.80 + 1.0, half.z), Vector3(2.2, 0.8, 0.2))
		k.box(Vector3(x, s.y * 0.55, -half.z), Vector3(3.0, s.y * 0.55, 0.2))
		k.paint = face(BRICK, 0.58)
		k.box(Vector3(x + 3.0, low * 0.5, half.z + 0.1), Vector3(1.0, low, 0.6))
		k.box(Vector3(x + 3.0, s.y * 0.5, -half.z - 0.1), Vector3(1.0, s.y, 0.6))
	for side: float in [-1.0, 1.0]:
		k.paint = face(GLASS, 0.6)
		for i in 4:
			k.box(Vector3(side * half.x, s.y * 0.5, -half.z + 4.5 + i * 5.8), Vector3(0.2, s.y * 0.6, 3.0))
	# On the roof: bunker house, vents and tanks.
	k.paint = face(PLAIN, 0.55)
	k.box(Vector3(-4, s.y + 2.6, -4.0), Vector3(38.0, 5.2, 8.0))
	k.paint = face(ROOF, 0.6)
	k.box(Vector3(-4, s.y + 5.3, -4.0), Vector3(39.0, 0.3, 9.0))
	for i in 5:
		_cowl(k, Vector3(-19.0 + i * 7.6, s.y + 5.4, -4.0), 1.4)
	k.paint = face(STEEL, 0.9)
	k.tube(Vector3(22, s.y, -2), Vector3(22, s.y + 4.4, -2), 2.4, -1.0, 16)
	for x: float in [-18.0, 0.0, 18.0]:
		k.paint = face(STEEL, 0.7)
		k.box(Vector3(x, s.y - 5.0, -half.z - 3.0), Vector3(3.0, 3.6, 7.0))
		k.paint = face(BRICK, 0.55)
		k.box(Vector3(x, 3.0, -half.z - 7.0), Vector3(6.0, 6.0, 6.0))
		k.lathe(PackedVector2Array([Vector2(2.7, 6.0), Vector2(1.75, 50.0), Vector2(2.0, 50.3), Vector2(2.05, 51.6), Vector2(1.8, 52.0), Vector2(1.25, 52.0), Vector2(1.2, 48.0), Vector2(0.0, 48.0)]), 18, K.at(x, 0, -half.z - 7.0))
		k.paint = face(STEEL, 0.5)
		for y: float in [14.0, 22.0, 30.0, 38.0, 45.0]:
			var r := lerpf(2.7, 1.75, (y - 6.0) / 44.0) + 0.05
			k.lathe(PackedVector2Array([Vector2(r, y), Vector2(r, y + 0.22)]), 18, K.at(x, 0, -half.z - 7.0))
	# The coal belt climbing to the bunkers.
	k.paint = face(PLAIN, 0.46)
	k.bar(Vector3(46, 2.0, -4), Vector3(14, s.y + 3.4, -4), 2.6, 2.6)
	k.paint = face(STEEL, 0.6)
	for t: float in [0.25, 0.5]:
		var p := Vector3(46, 2.0, -4).lerp(Vector3(14, s.y + 3.4, -4), t)
		k.box(Vector3(p.x, p.y * 0.5, p.z), Vector3(0.6, p.y, 2.8))


func _tank(k: SceneryKit, s: Vector3) -> void:
	var r := s.x * 0.5
	k.paint = Color(PLAIN / 8.0, 0.55, 1, 1)
	k.lathe(PackedVector2Array([Vector2(r, 0.0), Vector2(r, s.y - 1.6), Vector2(r + 0.18, s.y - 1.5), Vector2(r + 0.05, s.y - 1.3)]), 48)
	k.paint = Color(ROOF / 8.0, 0.62, 1, 1)
	k.lathe(PackedVector2Array([Vector2(r + 0.05, s.y - 1.3), Vector2(r * 0.5, s.y - 0.45), Vector2(1.0, s.y)]), 48)
	k.paint = face(STEEL, 0.9)
	k.lathe(PackedVector2Array([Vector2(1.0, s.y - 0.1), Vector2(1.0, s.y + 0.6), Vector2(0.0, s.y + 0.9)]), 12)
	for y: float in [3.0, 6.0, 9.0]:
		k.lathe(PackedVector2Array([Vector2(r + 0.06, y), Vector2(r + 0.06, y + 0.12)]), 48)
	for i in 34:             # stairs winding up the side, and a railing
		var a := 0.6 + i * 0.045
		var y := (i + 0.5) / 34.0 * (s.y - 1.4)
		k.box(Vector3(cos(a) * (r + 0.6), y, -sin(a) * (r + 0.6)), Vector3(1.1, 0.10, 0.85), Basis(Vector3.UP, a))
		k.box(Vector3(cos(a) * (r + 1.1), y + 0.55, -sin(a) * (r + 1.1)), Vector3(0.07, 1.1, 0.07))
	for i in 40:
		var a := i * TAU / 40.0
		k.box(Vector3(cos(a) * (r - 0.2), s.y - 0.75, -sin(a) * (r - 0.2)), Vector3(0.07, 1.1, 0.07))
	k.lathe(PackedVector2Array([Vector2(r - 0.2, s.y - 0.22), Vector2(r - 0.2, s.y - 0.14)]), 40)
	k.paint = face(STEEL, 1.1)
	k.box(Vector3(r * 0.5, s.y - 0.45, 0), Vector3(r, 0.12, 0.9), Basis(Vector3.BACK, -0.09))
	k.box(Vector3(-4, s.y - 0.2, 5), Vector3(1.2, 0.5, 1.2))


func _shed(k: SceneryKit, s: Vector3) -> void:
	# Built with its ridge along z, then turned if it is wider than long.
	var turned := s.x > s.z
	var w := s.z if turned else s.x
	var l := s.x if turned else s.z
	var out := K.new()
	var spans := 2 if w > 45.0 else 1
	var bay := w / spans
	var eave := s.y * 0.66
	for b in spans:
		var x := (b - (spans - 1) * 0.5) * bay
		var hb := bay * 0.5
		out.paint = face(WALL)
		out.slab(PackedVector2Array([Vector2(x - hb, 0), Vector2(x + hb, 0), Vector2(x + hb, eave), Vector2(x, s.y), Vector2(x - hb, eave)]), -l * 0.5, l * 0.5)
		for side: float in [-1.0, 1.0]:
			var over := 0.7 if spans == 1 or side == signf(x) else 0.0
			var drop := (s.y - eave) / hb * over
			out.paint = face(ROOF, 0.58 if side < 0.0 else 0.48)
			var p := [Vector3(x + side * (hb + over), eave - drop + 0.12, l * 0.5 + 0.6), Vector3(x + side * (hb + over), eave - drop + 0.12, -l * 0.5 - 0.6), Vector3(x, s.y + 0.12, -l * 0.5 - 0.6), Vector3(x, s.y + 0.12, l * 0.5 + 0.6)]
			if side > 0.0:
				out.quad(p[0], p[1], p[2], p[3])
			else:
				out.quad(p[1], p[0], p[3], p[2])
			var tilt := Basis(Vector3.BACK, -side * atan2(s.y - eave, hb))
			for i in int(l / 8.0):
				var pick := _rng.randf()
				var spot := Vector3(x + side * hb * 0.55, lerpf(s.y, eave, 0.55) + 0.16, -l * 0.5 + 4.0 + i * 8.0)
				if pick < 0.55:
					out.paint = face(GLASS, _rng.randf_range(0.5, 0.9))
					out.box(spot, Vector3(hb * 0.42, 0.1, 1.9), tilt)
				elif pick < 0.8:
					out.paint = face(ROOF, _rng.randf_range(0.28, 0.85))
					out.box(spot + Vector3(side * _rng.randf_range(-1.0, 1.0), 0, 0), Vector3(hb * _rng.randf_range(0.3, 0.7), 0.06, _rng.randf_range(2.0, 5.0)), tilt)
			for i in int(l / 14.0):
				_door(out, Vector3(x + side * (hb + 0.05), 0, -l * 0.5 + 8.0 + i * 14.0), 4.6, 4.2, Basis(Vector3.UP, side * PI * 0.5))
		out.paint = face(STEEL, 0.6)
		out.box(Vector3(x, s.y + 0.18, 0), Vector3(0.8, 0.16, l + 1.2))
		for i in int(l / 11.0):
			_cowl(out, Vector3(x, s.y + 0.1, -l * 0.5 + 6.0 + i * 11.0 + _rng.randf_range(-1.0, 1.0)))
		for side: float in [-1.0, 1.0]:
			_door(out, Vector3(x, 0, side * (l * 0.5 + 0.1)), minf(bay * 0.3, 8.0), 5.0, Basis.IDENTITY)
	k.add(out, Transform3D(Basis(Vector3.UP, PI * 0.5) if turned else Basis.IDENTITY, Vector3.ZERO))


## What is left of a building: jagged walls, fallen roof and bent steel in
## heaps of rubble.
func _wreck(s: Vector3, what: String) -> SceneryKit:
	var k := K.new()
	var noise := FastNoiseLite.new()
	noise.seed = int(s.x + s.z)
	noise.frequency = 0.045
	noise.fractal_octaves = 4
	var half := s * 0.5
	var round_ := what == "tank"
	# Rubble, highest where walls and floors came down.
	var step := clampf(maxf(s.x, s.z) / 46.0, 1.6, 3.4)
	var across := int(s.x / step) + 5
	var deep := int(s.z / step) + 5
	var tops := PackedVector3Array()
	for j in deep + 1:
		for i in across + 1:
			var x := (i - across * 0.5) * step
			var z := (j - deep * 0.5) * step
			var inside := minf(half.x - absf(x), half.z - absf(z)) if not round_ else half.x - Vector2(x, z).length()
			var pile := 0.7 + 5.2 * noise.get_noise_2d(x * 0.8, z * 0.8) + 1.6 * absf(noise.get_noise_2d(x * 4.0 + 90.0, z * 4.0))
			pile += 1.5 * exp(-absf(inside - 3.0) * 0.35)
			var y := maxf(pile, 0.10) * smoothstep(-6.0, 1.5, inside) - 0.25 * (1.0 - smoothstep(-6.0, -3.0, inside))
			tops.append(Vector3(x + noise.get_noise_2d(z * 5.0, x * 5.0) * step, y, z + noise.get_noise_2d(x * 5.0, z * 5.0 + 40.0) * step))
	var row := across + 1
	var slopes := PackedVector3Array()
	for j in deep + 1:
		for i in row:
			var dx := tops[j * row + mini(i + 1, across)] - tops[j * row + maxi(i - 1, 0)]
			var dz := tops[mini(j + 1, deep) * row + i] - tops[maxi(j - 1, 0) * row + i]
			slopes.append(dz.cross(dx).normalized())
	k.paint = face(RUBBLE)
	for j in deep:
		for i in across:
			var a := j * row + i
			for v: int in [a, a + 1, a + row + 1, a, a + row + 1, a + row]:
				k.points.append(tops[v])
				k.normals.append(slopes[v])
				k.paints.append(face(RUBBLE, clampf(0.30 + tops[v].y * 0.10, 0.25, 0.75)))
	if round_:
		_burst_tank(k, s)
		return k
	# The walls, standing to different heights.
	var walls := face(BRICK, 0.30) if what == "power" else face(PLAIN, 0.24)
	var thick := 0.9 if what == "power" else 0.45
	for side in 4:
		var long := s.x if side % 2 == 0 else s.z
		var off := half.z if side % 2 == 0 else half.x
		var turn := Basis(Vector3.UP, side * PI * 0.5)
		var u := -long * 0.5
		var last := 0.0
		while u < long * 0.5 - 0.1:
			var wide := minf(_rng.randf_range(1.6, 5.0), long * 0.5 - u)
			var tall := s.y * 0.85 * pow(clampf(0.5 + 1.1 * noise.get_noise_2d(u * 1.7 + side * 300.0, 7.0), 0.0, 1.0), 1.5) * _rng.randf_range(0.75, 1.15)
			if tall > 0.8:
				var a := turn * Vector3(u, 0, off)
				var b := turn * Vector3(u + wide, 0, off)
				var ya := Vector3(0, lerpf(tall, last, 0.4), 0)
				var yb := Vector3(0, tall * _rng.randf_range(0.65, 1.0), 0)
				var into := turn * Vector3(0, 0, -thick)
				k.paint = walls
				k.quad(a, b, b + yb, a + ya)
				k.quad(a + ya, b + yb, b + yb + into, a + ya + into)
				k.quad(b, b + into, b + into + yb, b + yb)
				k.quad(a + into, a, a + ya, a + into + ya)
				k.paint = Color(walls.r, 0.13, 0, 1)
				k.quad(b + into, a + into, a + into + ya, b + into + yb)
			last = tall
			u += wide
	# Roof beams: some still up between posts, most of them down at one end.
	var frames := int(s.z / 8.5)
	for f in frames:
		var z := -half.z + (f + 0.5) * s.z / frames
		for b in maxi(int(s.x / 28.0), 1):
			var span := s.x / maxi(int(s.x / 28.0), 1)
			var x0 := -half.x + b * span
			var pick := _rng.randf()
			# One corner of the frame still stands.
			var up := x0 > 0.0 and z < half.z * 0.1 and s.x > 60.0
			if pick < 0.25 and not up:
				continue
			var y0 := s.y * (0.72 if pick > 0.7 else _rng.randf_range(0.05, 0.6))
			var y1 := s.y * (0.72 if pick > 0.85 else _rng.randf_range(0.03, 0.35))
			var sag := _rng.randf_range(0.5, 2.5)
			var twist := _rng.randf_range(-2.5, 2.5)
			if up:
				y0 = s.y * 0.68
				y1 = y0 if pick > 0.3 else s.y * 0.2
				sag = _rng.randf_range(0.0, 0.8)
				twist *= 0.2
				if f > 0:            # beams along the roof that tie the frames together
					for t: float in [0.05, 0.36, 0.68, 0.95]:
						if _rng.randf() < 0.7:
							var beam := Vector3(x0 + t * span, y0 + 1.6, z)
							k.paint = face(STEEL, 0.45)
							k.bar(beam, beam + Vector3(0, _rng.randf_range(-1.2, 0.2), -s.z / frames), 0.24)
			k.paint = face(STEEL, _rng.randf_range(0.35, 0.75))
			if y0 > 4.0:
				k.bar(Vector3(x0 + 0.6, 0, z), Vector3(x0 + 0.6 + _rng.randf_range(-0.6, 0.6), y0 + 1.6, z), 0.6)
			var before: Array[Vector3] = []
			for n in 8:
				var t := n / 7.0
				var p := Vector3(x0 + 0.6 + t * (span - 1.2), maxf(lerpf(y0, y1, t) - sag * sin(t * PI), 0.8), z + twist * sin(t * PI))
				var now: Array[Vector3] = [p, p + Vector3(twist * 0.1, 2.1, twist * 0.15)]
				if n > 0:
					k.bar(before[0], now[0], 0.34)
					k.bar(before[1], now[1], 0.34)
					k.bar(before[n % 2], now[1 - n % 2], 0.15)
				before = now
	# Sheets of roof that came down whole.
	for i in int(s.x * s.z / 130.0):
		var x := _rng.randf_range(-half.x, half.x) * 0.94
		var z := _rng.randf_range(-half.z, half.z) * 0.94
		var tilt := Basis.from_euler(Vector3(_rng.randf_range(-0.55, 0.55), _rng.randf() * TAU, _rng.randf_range(-0.5, 0.5)))
		k.paint = face(ROOF, _rng.randf_range(0.10, 0.42)) if _rng.randf() < 0.7 else face(CONCRETE, _rng.randf_range(0.15, 0.40))
		k.box(Vector3(x, _rng.randf_range(0.9, 3.0), z), Vector3(_rng.randf_range(2.0, 9.0), 0.12, _rng.randf_range(2.0, 6.0)), tilt)
	for i in int(s.x * s.z / 60.0):
		var x := _rng.randf_range(-half.x - 5.0, half.x + 5.0)
		var z := _rng.randf_range(-half.z - 5.0, half.z + 5.0)
		k.paint = face(RUBBLE, _rng.randf_range(0.3, 1.0))
		var size := _rng.randf_range(0.4, 1.7)
		k.box(Vector3(x, size * 0.3 + (1.2 if absf(x) < half.x and absf(z) < half.z else 0.0), z), Vector3(size, size * _rng.randf_range(0.4, 0.9), size * _rng.randf_range(0.6, 1.4)), Basis.from_euler(Vector3(_rng.randf(), _rng.randf() * TAU, _rng.randf())))
	if what == "power":
		for x: float in [-18.0, 18.0]:       # stumps of the chimneys
			k.paint = face(BRICK, 0.32)
			k.lathe(PackedVector2Array([Vector2(2.7, 0.0), Vector2(2.45, 11.0 + x * 0.25), Vector2(1.5, 11.6 + x * 0.25), Vector2(1.5, 6.0)]), 14, K.at(x, 0, -half.z - 7.0))
		k.paint = face(BRICK, 0.36)
		for i in 5:            # the middle one lies across the yard in pieces
			k.tube(Vector3(-6.0 - i * 5.6, 1.6, -half.z - 7.0 + i * 0.5), Vector3(-10.6 - i * 5.6, 1.5, -half.z - 6.6 + i * 0.6 + _rng.randf_range(-0.8, 0.8)), 2.3 - i * 0.12, 2.2 - i * 0.12, 12)
	return k


func _burst_tank(k: SceneryKit, s: Vector3) -> void:
	var r := s.x * 0.5
	for turn: float in [1.0, -1.0]:         # torn plates, curled inwards by the heat
		for i in 44:
			var a := i * TAU / 44.0
			var b := (i + 1) * TAU / 44.0
			var tall_a := s.y * (0.32 + 0.26 * sin(a * 2.0 + 1.0) + 0.12 * sin(a * 7.0) + 0.08 * sin(a * 17.0))
			var tall_b := s.y * (0.32 + 0.26 * sin(b * 2.0 + 1.0) + 0.12 * sin(b * 7.0) + 0.08 * sin(b * 17.0))
			var a0 := Vector3(cos(a) * r, 0, -sin(a) * r)
			var b0 := Vector3(cos(b) * r, 0, -sin(b) * r)
			var a1 := a0 * (1.0 - 0.02 * maxf(tall_a, 0.0)) + Vector3(0, maxf(tall_a, 0.6), 0)
			var b1 := b0 * (1.0 - 0.02 * maxf(tall_b, 0.0)) + Vector3(0, maxf(tall_b, 0.6), 0)
			k.paint = face(PLAIN, 0.26 if turn > 0.0 else 0.10)
			if turn > 0.0:
				k.quad(a0, b0, b1, a1)
			else:
				k.quad(b0, a0, a1, b1)
	for i in 14:
		k.paint = face(ROOF, _rng.randf_range(0.10, 0.35))
		var a := _rng.randf() * TAU
		k.box(Vector3(cos(a) * r * 0.55, _rng.randf_range(1.0, 3.5), sin(a) * r * 0.55), Vector3(_rng.randf_range(4.0, 9.0), 0.15, _rng.randf_range(3.0, 6.0)), Basis.from_euler(Vector3(_rng.randf_range(-0.6, 0.6), a, _rng.randf_range(-0.6, 0.6))))


## Offices with a flat roof and rows of windows.
func _office(k: SceneryKit, s: Vector3) -> void:
	k.paint = face(BRICK, 0.6)
	k.box(Vector3(0, s.y * 0.5, 0), s)
	k.paint = face(CONCRETE, 0.45)
	k.box(Vector3(0, s.y + 0.02, 0), Vector3(s.x - 0.8, 0.1, s.z - 0.8))
	k.paint = face(CONCRETE, 0.7)
	for side: float in [-1.0, 1.0]:
		k.box(Vector3(side * s.x * 0.5, s.y + 0.3, 0), Vector3(0.45, 0.7, s.z + 0.4))
		k.box(Vector3(0, s.y + 0.3, side * s.z * 0.5), Vector3(s.x + 0.4, 0.7, 0.45))
	k.paint = face(GLASS, 0.6)
	for floor_: float in [1.9, 5.6]:
		for side: float in [-1.0, 1.0]:
			for i in int(s.z / 3.0):
				k.box(Vector3(side * s.x * 0.5, floor_, -s.z * 0.5 + 1.6 + i * 3.0), Vector3(0.12, 1.7, 1.5))
			for i in int(s.x / 3.0):
				k.box(Vector3(-s.x * 0.5 + 1.6 + i * 3.0, floor_, side * s.z * 0.5), Vector3(1.5, 1.7, 0.12))
	_cowl(k, Vector3(s.x * 0.2, s.y, s.z * 0.2), 1.2)
	k.paint = face(PLAIN, 0.6)
	k.box(Vector3(-s.x * 0.2, s.y + 1.3, -s.z * 0.25), Vector3(3.4, 2.6, 4.0))


## Where crude oil is boiled: a row of columns with stairs and landings, pipes
## between them, and a furnace with its chimney.
func _stills(k: SceneryKit, s: Vector3) -> void:
	var half := s * 0.5
	k.paint = face(CONCRETE, 0.55)
	k.box(Vector3(0, 0.3, 0), Vector3(s.x, 0.6, s.z))
	for c: Array in [[-0.40, -0.15, 0.95, 1.7], [-0.27, 0.12, 0.72, 2.3], [-0.12, -0.15, 0.86, 1.5], [0.02, 0.10, 0.62, 2.6], [0.15, -0.18, 0.78, 1.4], [0.27, 0.12, 0.50, 2.0]]:
		var foot := Vector3(c[0] * s.x, 0.6, c[1] * s.z)
		var high: float = c[2] * s.y
		var r: float = c[3]
		k.paint = Color(PLAIN / 8.0, _rng.randf_range(0.42, 0.72), 1, 1)
		k.lathe(PackedVector2Array([Vector2(r * 1.3, 0.0), Vector2(r, 1.6), Vector2(r, high - r), Vector2(r * 0.7, high - r * 0.35), Vector2(0.0, high)]), 18, Transform3D(Basis.IDENTITY, foot))
		k.paint = face(STEEL, 0.65)
		var y := 6.0
		while y < high - 2.0:
			k.lathe(PackedVector2Array([Vector2(r, y), Vector2(r + 1.2, y), Vector2(r + 1.2, y + 0.16), Vector2(r, y + 0.16)]), 14, Transform3D(Basis.IDENTITY, foot))
			for i in 9:
				var a := i * TAU / 9.0
				k.box(foot + Vector3(cos(a) * (r + 1.15), y + 0.6, sin(a) * (r + 1.15)), Vector3(0.07, 1.1, 0.07))
			y += 5.5
		k.box(foot + Vector3(r + 0.45, high * 0.45, 0), Vector3(0.5, high * 0.9, 0.12))
		k.paint = face(STEEL, 0.9)
		k.tube(foot + Vector3(0, high - 0.4, 0), foot + Vector3(0, high - 0.4, half.z * 0.5), 0.32, -1.0, 7)
		k.tube(foot + Vector3(0, high - 0.4, half.z * 0.5), foot + Vector3(0, 5.0, half.z * 0.5), 0.32, -1.0, 7)
	# The pipe rack, drums and pumps.
	k.paint = face(STEEL, 0.75)
	for i in 7:
		var x := -half.x + 4.0 + i * (s.x - 8.0) / 6.0
		for z: float in [half.z - 9.0, half.z - 4.0]:
			k.box(Vector3(x, 3.4, z), Vector3(0.35, 5.8, 0.35))
		k.box(Vector3(x, 6.0, half.z - 6.5), Vector3(0.35, 0.35, 5.6))
	for i in 5:
		k.paint = face(STEEL, 0.55 + 0.12 * i)
		k.tube(Vector3(-half.x + 2.0, 6.5, half.z - 8.4 + i), Vector3(half.x - 2.0, 6.5, half.z - 8.4 + i), 0.28, -1.0, 7)
	for i in 4:
		var at := Vector3(-half.x + 11.0 + i * 13.0, 3.0, -half.z + 4.5)
		k.paint = Color(PLAIN / 8.0, 0.6, 1, 1)
		k.tube(at - Vector3(4.5, 0, 0), at + Vector3(4.5, 0, 0), 1.5, -1.0, 14)
		k.paint = face(CONCRETE, 0.5)
		for x: float in [-2.8, 2.8]:
			k.box(at + Vector3(x, -1.8, 0), Vector3(0.6, 2.2, 2.4))
	# The furnace.
	var oven := Vector3(half.x - 7.0, 0, 0)
	k.paint = face(BRICK, 0.55)
	k.box(oven + Vector3(0, 4.6, 0), Vector3(11.0, 9.2, 16.0))
	k.paint = face(STEEL, 0.6)
	k.box(oven + Vector3(0, 9.4, 0), Vector3(12.0, 0.5, 17.0))
	k.paint = face(BRICK, 0.62)
	k.lathe(PackedVector2Array([Vector2(1.7, 0.6), Vector2(1.15, 33.0), Vector2(1.35, 33.2), Vector2(1.3, 34.0), Vector2(0.8, 34.0), Vector2(0.0, 32.0)]), 14, K.at(half.x - 6.0, 0, -half.z + 5.0))


## Steel trusses side by side over the river, along z. hurt: the middle one is down.
func _bridge(k: SceneryKit, s: Vector3, hurt: int) -> void:
	const DECK := 1.5
	var steel := K.look(0.120, 0.075, 0.052, K.METAL)
	var spans := 3
	var long := s.z / spans
	var side := s.x * 0.5 - 0.6
	for n in spans:
		var span := K.new()
		var z0 := -long * 0.5
		span.paint = K.look(0.130, 0.112, 0.085, K.WOOD)
		span.box(Vector3(0, -0.15, 0), Vector3(s.x - 1.2, 0.3, long))
		span.paint = steel
		for x: float in [-side, side]:
			span.box(Vector3(x, -0.3, 0), Vector3(0.7, 1.1, long))
			var panels := 8
			for i in panels:
				var a := z0 + i * long / panels
				var b := z0 + (i + 1) * long / panels
				var ya := s.y - DECK - (3.5 if i == 0 else 1.2 * absf(i / 4.0 - 1.0))
				var yb := s.y - DECK - (3.5 if i == panels - 1 else 1.2 * absf((i + 1) / 4.0 - 1.0))
				if i == 0:
					span.bar(Vector3(x, 0, a), Vector3(x, yb, b), 0.6)
				elif i == panels - 1:
					span.bar(Vector3(x, ya, a), Vector3(x, 0, b), 0.6)
				else:
					span.bar(Vector3(x, ya, a), Vector3(x, yb, b), 0.6)
					span.bar(Vector3(x, 0, a if i < 4 else b), Vector3(x, yb if i < 4 else ya, b if i < 4 else a), 0.32)
				if i > 0:
					span.bar(Vector3(x, 0, a), Vector3(x, ya, a), 0.36)
		for i in range(1, 8):
			var z := z0 + i * long / 8.0
			var y := s.y - DECK - 1.2 * absf(i / 4.0 - 1.0)
			span.bar(Vector3(-side, y, z), Vector3(side, y, z), 0.36)
			if i < 7:
				span.bar(Vector3(-side, y, z), Vector3(side, y - 0.1, z + long / 8.0), 0.16)
		for x: float in [-0.75, 0.75]:
			span.box(Vector3(x, 0.08, 0), Vector3(0.12, 0.16, long))
		var middle := Vector3(0, DECK, (n - 1) * long)
		if hurt and n == 1:       # one end in the water, the other hangs on its pier
			k.add(span, Transform3D(Basis(Vector3.RIGHT, 0.21) * Basis(Vector3.BACK, 0.16), middle + Vector3(1.4, -5.6, -3.0)))
		elif hurt and n == 2:
			k.add(span, Transform3D(Basis(Vector3.RIGHT, -0.10) * Basis(Vector3.BACK, -0.05), middle + Vector3(-0.4, -2.6, 0.0)))
		else:
			k.add(span, Transform3D(Basis.IDENTITY, middle))
	k.paint = K.look(0.260, 0.250, 0.225, K.EARTH)
	for i in 4:                  # piers, the outer two on the banks
		var z := -s.z * 0.5 + i * long
		k.box(Vector3(0, 0.1, z), Vector3(s.x + 1.6, 1.7, 3.2))
	for end: float in [-1.0, 1.0]:      # the way up to the deck
		var z := end * (s.z * 0.5 + 0.5)
		var far := end * (s.z * 0.5 + 60.0)
		var w := s.x * 0.5
		k.paint = K.look(0.185, 0.160, 0.110, K.EARTH)
		var a := [Vector3(-w, 0.05, far), Vector3(w, 0.05, far), Vector3(w, DECK - 0.05, z), Vector3(-w, DECK - 0.05, z)]
		if end > 0.0:
			k.quad(a[0], a[1], a[2], a[3])
		else:
			k.quad(a[1], a[0], a[3], a[2])
		for x: float in [-1.0, 1.0]:
			var b := [Vector3(x * (w + 3.0), 0.0, z), Vector3(x * w, 0.05, far), Vector3(x * w, DECK - 0.05, z)]
			if x * end > 0.0:
				k.tri(b[0], b[2], b[1])
				k.tri(b[0], b[1], b[2])
			else:
				k.tri(b[0], b[1], b[2])
				k.tri(b[0], b[2], b[1])


# --- parked fighters ----------------------------------------------------------

const TAIL_DOWN := 0.19          # how a plane with a tail wheel sits

static func _sits() -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, TAIL_DOWN), Vector3(0, 1.75, 0))


## The real model close by, and only its outline from far away.
func _park(x: float, z: float, far: MeshInstance3D) -> void:
	far.visibility_range_begin = 1500.0
	var model := Models.make("zero")
	model.transform = _sits()
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		part.visibility_range_end = 1500.0
		if part.material_override == null and part.get_surface_override_material(0) is StandardMaterial3D:
			var paint: StandardMaterial3D = part.get_surface_override_material(0).duplicate()
			paint.disable_fog = true
			part.set_surface_override_material(0, paint)
	var legs := K.new()
	legs.paint = Props.steel
	for side: float in [-1.75, 1.75]:
		legs.tube(Vector3(side, 1.5, -1.0), Vector3(side, 0.38, -1.35), 0.07, -1.0, 7)
		legs.box(Vector3(side * 1.07, 0.85, -1.2), Vector3(0.04, 1.0, 0.55))
		Props.wheel(legs, Vector3(side, 0.36, -1.35), 0.36, 0.18, signf(side))
	Props.wheel(legs, Vector3(0, 0.12, 4.0), 0.12, 0.08, 1.0)
	var feet := MeshInstance3D.new()
	feet.mesh = legs.mesh()
	feet.material_override = Scenery.prop()
	feet.visibility_range_end = 900.0
	var both := Node3D.new()
	both.position = Vector3(x, 0, z)
	both.add_child(model)
	both.add_child(feet)
	add_child(both)
	far.visibility_changed.connect(func() -> void: both.visible = far.visible)


func _plane_far(k: SceneryKit) -> void:
	_plane_shape(k, K.look(0.300, 0.310, 0.270), K.look(0.035, 0.036, 0.040), _sits())


func _plane_shape(k: SceneryKit, skin: Color, nose: Color, at: Transform3D) -> void:
	var one := K.new()
	one.paint = nose
	one.tube(Vector3(0, -0.05, -3.0), Vector3(0, 0, -1.6), 0.58, 0.62, 10)
	one.paint = skin
	one.tube(Vector3(0, 0, -1.6), Vector3(0, 0.05, 1.6), 0.62, 0.50, 10)
	one.tube(Vector3(0, 0.05, 1.6), Vector3(0, 0.15, 5.6), 0.50, 0.10, 10)
	for side: float in [-1.0, 1.0]:
		var line := PackedVector2Array([Vector2(0, -1.7), Vector2(side * 5.2, -1.0), Vector2(side * 6.0, -0.4), Vector2(side * 5.6, 0.2), Vector2(0, 0.8)])
		if side > 0.0:
			line.reverse()
		one.slab(line, -0.09, 0.09, Transform3D(Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN), Vector3(0, -0.35, 0)))
		var tail := PackedVector2Array([Vector2(0, 4.3), Vector2(side * 2.0, 4.8), Vector2(side * 2.1, 5.3), Vector2(0, 5.5)])
		if side > 0.0:
			tail.reverse()
		one.slab(tail, -0.05, 0.05, Transform3D(Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN), Vector3(0, 0.25, 0)))
	one.box(Vector3(0, 0.95, 5.0), Vector3(0.08, 1.5, 1.2))
	one.paint = K.look(0.05, 0.06, 0.065, K.GLASS)
	one.tube(Vector3(0, 0.62, -0.9), Vector3(0, 0.55, 1.5), 0.32, 0.20, 8)
	k.add(one, at)


func _burnt_plane(k: SceneryKit) -> void:
	_plane_shape(k, K.look(0.030, 0.028, 0.026), K.look(0.018, 0.018, 0.018), Transform3D(Basis(Vector3.BACK, 0.13) * Basis(Vector3.RIGHT, -0.05), Vector3(0.6, 0.62, 0)))
	k.add(Props.heap(3.4, 0.35, K.look(0.020, 0.018, 0.017, K.EARTH), 3))


# --- round the buildings ------------------------------------------------------

## Clear ground: not in a building and not on a road or a railway.
func _free(x: float, z: float, room: float) -> bool:
	for w: Array in site.works:
		if absf(x - w[0]) < w[2] * 0.5 + room and absf(z - w[1]) < w[4] * 0.5 + room:
			return false
	for at: Vector2 in site.guns:
		if at.distance_to(Vector2(x, z)) < 34.0 + room:
			return false
	for s: Array in site.strips:
		if s[4] in [Land.ROAD, Land.RAIL, Land.CORAL] and absf(x - s[0]) < s[2] + room and absf(z - s[1]) < s[3] + room:
			return false
	for w: Array in site.works:
		if w[5] == "power" and absf(x - w[0]) < w[2] * 0.5 + 28.0 and absf(z - w[1]) < w[4] * 0.5 + 12.0 + room:
			return false
	return true


## Everything but the buildings.
func _dress() -> void:
	var shades := []
	_add_clutter(shades)
	_add_wagons(shades)
	_add_piers(shades)
	_add_things(shades)
	Scenery.shade(self, _to_sun, shades)
	_add_greens()


## Crates, drums, timber and trucks, in rows along the walls.
func _add_clutter(shades: Array) -> void:
	var kinds := [["crates", 5.4, 3.0, 4.4, 3.6], ["drums", 5.0, 2.6, 5.0, 1.0], ["timber", 4.4, 3.8, 3.3, 2.0], ["pipes", 4.2, 3.8, 3.2, 1.8], ["truck", 3.6, 3.4, 2.1, 1.8]]
	var stuff: Dictionary = {}
	for kind: Array in kinds:
		stuff[kind[0]] = [] as Array[Transform3D]
	var walls: Array = site.works.filter(func(w: Array) -> bool: return w[5] in ["shop", "hall", "power", "shed", "office", "hangar"])
	var taken: Array[Vector3] = []
	for i in walls.size() * 16:
		var w: Array = walls[_rng.randi() % walls.size()]
		var side := _rng.randi() % 4
		var off := _rng.randf_range(4.0, 9.0)
		var along := side >= 2
		var x: float = w[0] + (_rng.randf_range(-0.5, 0.4) * w[2] if along else (w[2] * 0.5 + off) * (1.0 if side == 0 else -1.0))
		var z: float = w[1] + (_rng.randf_range(-0.5, 0.4) * w[4] if not along else (w[4] * 0.5 + off) * (1.0 if side == 2 else -1.0))
		if w[5] == "hangar" and side == 2:
			continue                 # the doors stay clear
		var kind: Array = kinds[_rng.randi() % kinds.size()]
		var turned: bool = kind[0] in ["timber", "pipes", "truck"]
		for n in _rng.randi_range(1, 5):
			var px: float = x + (n * kind[1] if along else 0.0)
			var pz: float = z + (n * kind[1] if not along else 0.0)
			var room: float = kind[2]
			if not _free(px, pz, room) or taken.any(func(t: Vector3) -> bool: return t.z < i * 10.0 and absf(t.x - px) + absf(t.y - pz) < 6.0):
				continue
			taken.append(Vector3(px, pz, i * 10.0))
			var yaw := (0.0 if along == turned else PI * 0.5) + _rng.randf_range(-0.05, 0.05)
			stuff[kind[0]].append(K.at(px, 0, pz, yaw))
			shades.append([px, pz, kind[3], 5.5 if kind[0] == "truck" else 6.6 if turned else kind[3] * 0.62, kind[4], yaw])
	var prop := Scenery.prop()
	Scenery.crowd(self, Props.crates(3, 1.5).mesh(), prop, stuff.crates, 6000.0)
	Scenery.crowd(self, Props.drums(5, 6, 4).mesh(), prop, stuff.drums, 6000.0)
	Scenery.crowd(self, Props.long_stack(2, false).mesh(), prop, stuff.timber, 6000.0)
	Scenery.crowd(self, Props.long_stack(3, true).mesh(), prop, stuff.pipes, 6000.0)
	Scenery.crowd_near_far(self, Props.works_truck(), Props.works_truck_far(), stuff.truck, 6000.0)


## Trains on every track, with gaps for the roads that cross them.
func _add_wagons(shades: Array) -> void:
	var kinds: Array = [[], [], [], []]
	var roads: Array = site.strips.filter(func(s: Array) -> bool: return s[4] == Land.ROAD and s[2] > s[3])
	for s: Array in site.strips:
		if s[4] != Land.RAIL:
			continue
		var z: float = s[1] - s[3] + _rng.randf_range(12.0, 90.0)
		var end: float = s[1] + s[3] - 12.0
		while z < end:
			var count := _rng.randi_range(5, 16)
			var kind := _rng.randi() % 3
			if _rng.randf() < 0.35 and z - 11.2 > s[1] - s[3]:
				kinds[3].append(K.at(s[0], 0.12, z - 11.2))
			for i in count:
				if z < end and not roads.any(func(r: Array) -> bool: return absf(z - r[1]) < 13.0 and absf(s[0] - r[0]) < r[2]):
					kinds[kind if _rng.randf() < 0.8 else _rng.randi() % 3].append(K.at(s[0], 0.12, z))
					shades.append([s[0], z, 2.7, 10.2, 3.6])
				z += 11.4
			z += _rng.randf_range(30.0, 160.0) * (1.0 if absf(z - s[1]) < 420.0 else 5.0)
	for kind in 4:
		var typed: Array[Transform3D] = []
		typed.assign(kinds[kind])
		if typed.is_empty():
			continue
		Scenery.crowd(self, Props.wagon(kind).mesh(), Scenery.prop(), typed, 700.0, 100.0)
		Scenery.crowd(self, Props.wagon_far(kind).mesh(), Scenery.prop(), typed, 12000.0, 100.0, 700.0)


## Quays with their cranes and cargo: middle x, half the width, the end on land,
## the end in the water, whether there are cranes.
func _add_piers(shades: Array) -> void:
	if not site.has("piers"):
		return
	var k := K.new()
	var cranes: Array[Transform3D] = []
	var cargo: Array[Transform3D] = []
	var barrels: Array[Transform3D] = []
	for p: Array in site.piers:
		var x: float = p[0]
		var w: float = p[1]
		var out: float = signf(p[3] - p[2])
		var long: float = absf(p[3] - p[2])
		var middle: float = (p[2] + p[3]) * 0.5
		k.paint = face(CONCRETE, 0.62)
		k.box(Vector3(x, 0.1, middle), Vector3(w * 2.0, 2.2, long))
		var foot: float = p[2] - out * 14.0
		k.quad(Vector3(x - w, 0.02, foot), Vector3(x + w, 0.02, foot), Vector3(x + w, 1.2, p[2]), Vector3(x - w, 1.2, p[2]))
		k.quad(Vector3(x + w, 0.02, foot), Vector3(x - w, 0.02, foot), Vector3(x - w, 1.2, p[2]), Vector3(x + w, 1.2, p[2]))
		for side: float in [-1.0, 1.0]:
			k.paint = face(STEEL, 0.6)
			for n in int(long / 7.0):
				k.box(Vector3(x + side * (w + 0.2), 0.4, p[2] + out * (3.5 + n * 7.0)), Vector3(0.5, 2.2, 0.5))
		if p[4]:
			for t: float in [0.35, 0.75]:
				var z := lerpf(p[2], p[3], t)
				cranes.append(K.at(x, 1.2, z, PI * 0.5 * (1.0 if _rng.randf() < 0.5 else -1.0)))
				shades.append([x, z, 6.0, 6.0, 16.0, 0.0, 10.0])
			for n in 12:
				var spot := K.at(x + (w - 4.5) * (1.0 if _rng.randf() < 0.5 else -1.0), 1.2, lerpf(p[2], p[3], _rng.randf_range(0.08, 0.95)), PI * 0.5 * (_rng.randi() % 2))
				(cargo if _rng.randf() < 0.6 else barrels).append(spot)
		else:                      # a jetty where tankers are filled
			for i in 3:
				k.paint = face(STEEL, 0.7 + i * 0.1)
				k.tube(Vector3(x - 1.0 + i, 1.6, p[2]), Vector3(x - 1.0 + i, 1.6, p[3] - out * 14.0), 0.22, -1.0, 7)
			k.paint = face(STEEL, 0.8)
			k.box(Vector3(x, 5.0, p[3] - out * 30.0), Vector3(1.0, 8.0, 1.0))
			k.bar(Vector3(x - w - 5.0, 8.6, p[3] - out * 30.0), Vector3(x + w + 5.0, 8.6, p[3] - out * 30.0), 0.5)
	var node := Scenery.put(self, k.mesh(), _mat)
	node.set_instance_shader_parameter("shift", 0.42)
	Scenery.crowd(self, Props.crane().mesh(), Scenery.prop(), cranes, 12000.0)
	Scenery.crowd(self, Props.crates(8, 1.2).mesh(), Scenery.prop(), cargo, 6000.0)
	Scenery.crowd(self, Props.drums(9, 5, 4).mesh(), Scenery.prop(), barrels, 6000.0)


## Single things that stand where sites.gd says: what, x, z, turned by.
func _add_things(shades: Array) -> void:
	var makes := {"tower": Props.tower, "water": Props.water_tower, "sock": Props.windsock, "tent": Props.tent.bind(3), "tank": Props.fuel_tank, "crane": Props.crane, "lamp": Props.lamp_post}
	var sizes := {"tower": [5.0, 5.0, 10.0], "water": [5.0, 0.0, 12.0], "fuel": [2.3, 12.6, 2.6], "truck": [2.1, 5.5, 1.8], "tent": [4.6, 4.6, 2.3], "tank": [7.2, 0.0, 5.4], "crane": [6.0, 6.0, 16.0], "sock": [0.3, 0.3, 7.0], "lamp": [0.2, 0.2, 8.0]}
	var places: Dictionary = {}
	for t: Array in site.get("things", []):
		if not places.has(t[0]):
			places[t[0]] = [] as Array[Transform3D]
		places[t[0]].append(K.at(t[1], 0, t[2], t[3]))
		var s: Array = sizes[t[0]]
		shades.append([t[1], t[2], s[0], s[1], s[2], t[3]])
	var cars := {"fuel": [Props.fuel_truck, Props.fuel_truck_far], "truck": [Props.works_truck, Props.works_truck_far]}
	for key: String in places:
		if cars.has(key):
			Scenery.crowd_near_far(self, cars[key][0].call(), cars[key][1].call(), places[key], 7000.0)
			continue
		Scenery.crowd(self, (makes[key].call() as SceneryKit).mesh(), Scenery.prop(), places[key], 7000.0)


## Trees round the place, but not in it.
func _add_greens() -> void:
	var tropical: bool = site.look in [2, 3] or site.place.y > -27000.0
	var places: Array[Array] = [[], [], []]
	var spots: Array[Vector4] = []
	var clumps := FastNoiseLite.new()
	clumps.seed = 5
	clumps.frequency = 0.006
	var middle: Vector2 = site.middle
	var base: Vector2 = site.base
	for i in 5200:
		var x := middle.x + _rng.randf_range(-1.0, 1.0) * (base.x + 700.0)
		var z := middle.y + _rng.randf_range(-1.0, 1.0) * (base.y + 700.0)
		if absf(x - middle.x) < base.x - 40.0 and absf(z - middle.y) < base.y - 30.0 or clumps.get_noise_2d(x, z) < 0.13 + _rng.randf_range(-0.12, 0.12) or not _free(x, z, 5.0):
			continue
		var up := Land.hill(x + site.place.x, z + site.place.y)
		var on := Relief.at(x + site.place.x, z + site.place.y)
		if up > 60.0 or on != "" and Relief.inland(on, x + site.place.x, z + site.place.y) < 22.0 or on == "" and not Land.is_land(x + site.place.x, z + 70.0 + site.place.y):
			continue
		var size := _rng.randf_range(0.7, 1.45)
		places[_rng.randi() % 3].append(K.at(x, up - 0.2, z, _rng.randf() * TAU, size))
		if up < 1.0:
			spots.append(Vector4(x, z, 7.0 * size, 5.0 * size))
	for i in 3:
		var typed: Array[Transform3D] = []
		typed.assign(places[i])
		if tropical and i < 2:
			Scenery.crowd(self, SceneryPlants.palm(40 + i, false), Scenery.leaves(), typed, 9000.0, 700.0)
		else:
			Scenery.crowd(self, SceneryPlants.tree(70 + i), Scenery.leaves(), typed, 9000.0, 700.0)
	Scenery.spots(self, _to_sun, spots, 9000.0)
