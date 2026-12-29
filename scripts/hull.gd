class_name Hull
extends Node3D
## What every bomber shares. hull_b29.gd and hull_b17.gd build the actual planes:
## the outside model, the interior built to fit it, and the solid shapes you
## walk on.
##
## The plane never moves. The world turns around it instead (see
## outside_world.gd), so walking about inside is as steady as walking in a
## parked plane. Forward is -Z, right is +X, up is +Y. Units are meters.
##
## The skin's shape and windows come from a file in assets/models, which the
## scripts in tools/ measure from the model. Walls, ribs and bulkheads follow
## it, so the inside always lines up with the outside.

const SIDES := 72
const CAM_STEPS := 180
const OUTSIDE_LAYER := 2       # not lit by the lamps inside
const INTERIOR_PAINT := Color(0.42, 0.46, 0.32)
const GUN_TILTS_AT := 0.4225    # height of the hinge in the waist gun model
const EYE_SEATED := 1.42       # above the spot given as "seat"

var title := ""
var shape_file := ""
var spawn := Vector3.ZERO
var lowest := 0.0              # the lowest floor aboard
var menu_distance := 23.0
## Places to sit. seat, exit, label, and optionally: face (which way the chair
## points), turns (how far you can look to each side), up and down (how far you
## can tilt your head), round (the limits are an oval, for a round window), swivel (the chair turns with you), turrets.
var stations: Dictionary = {}
## Ways through: stand near "near", press E, end up at "to".
var passages: Array[Dictionary] = []
## Where the test bot walks. "use" means press E there.
var path: Array[Dictionary] = []

## Gun turrets: at (the point it turns around), rest (which way it faces when
## nobody uses it), up (whether it covers the sky or the ground), long (from the
## middle to the muzzles), apart (between the two guns). Optionally: turns and
## tilts (how far from rest it can swing), hand (held by the gunner, so it moves
## with their eyes).
var turrets: Dictionary = {}
## Rough shape of the plane for bullets: part, box. Engines are engine0 to 3.
var hit_boxes: Array[Dictionary] = []

## More things guns must stay clear of, such as a gunner's head.
var keep_off: Array[AABB] = []

var _clear: Dictionary = {}    # turret -> its keep-out outline
var _kit := MeshKit.new()
var _discs: Array[ShaderMaterial] = []   # propellers, in the order of the engines
var _gauges: Dictionary = {}
var _shape: Dictionary = {}
var _paints: Dictionary = {}   # for the equipment models


static func make(which: String) -> Hull:
	return HullB17.new() if which == "b17" else HullB29.new()


## Too low to stand up here.
func is_crawl(_at: Vector3) -> bool:
	return false


## Where someone crawling lands when they reach the end, or INF if they have not.
func crawl_end(_at: Vector3) -> Vector3:
	return Vector3.INF


## For the tests: has someone gone through a wall?
func is_outside(_at: Vector3) -> bool:
	return false


## looks: station -> Vector2(yaw, pitch), for everyone sitting down.
## points: station -> what its turrets should point at, measured in the plane.
## aims: turret -> station, from who_aims.
func update_stations(_looks: Dictionary, _points: Dictionary, _aims: Dictionary, _my_station: String, _delta: float) -> void:
	pass


## Which station has each turret. Where two could use one, it goes to whoever is
## shooting, and otherwise to the gunner who lists it first. The names settle a
## draw, so that every PC gets the same answer.
func who_aims(manned: Array, shooting: Array = []) -> Dictionary:
	var out := {}
	var rank := {}
	var sorted := manned.duplicate()
	sorted.sort()
	for station: String in sorted:
		var guns: Array = stations[station].get("turrets", [])
		for i in guns.size():
			var place := i - (10 if station in shooting else 0)
			if stations[station].get("own", false):
				place -= 100      # nobody else gets these guns while someone sits here
			if not out.has(guns[i]) or place < rank[guns[i]]:
				out[guns[i]] = station
				rank[guns[i]] = place
	return out


## How far each turret must keep its guns above (or below) level so they never
## point at their own plane, for every direction around it. The real turrets had
## a metal cam that did the same.
func keep_clear(key: String) -> PackedFloat32Array:
	if _clear.has(key):
		return _clear[key]
	var turret: Dictionary = turrets[key]
	var sign_ := 1.0 if turret.up else -1.0
	var least := PackedFloat32Array()
	for i in CAM_STEPS:
		var yaw := i * TAU / CAM_STEPS
		var tilt := 0.0
		while tilt < 1.4 and _hits_self(turret.at, Basis.from_euler(Vector3(tilt * sign_, yaw, 0))):
			tilt += 0.03
		least.append(tilt)
	# Slope the edges, so the guns ride smoothly over whatever is in the way.
	var out := PackedFloat32Array()
	var slope := TAU / CAM_STEPS
	for i in CAM_STEPS:
		var most := 0.0
		for k in range(-30, 31):
			most = maxf(most, least[posmod(i + k, CAM_STEPS)] - maxf(absf(k) - 2.0, 0.0) * slope)
		out.append(most)
	_clear[key] = out
	return out


func _hits_self(from: Vector3, turn: Basis) -> bool:
	for box in hit_boxes:
		if (box.box as AABB).grow(0.15).intersects_segment(from - turn.z * 0.9, from - turn.z * 45.0):
			return true
	for box in keep_off:
		if box.grow(0.10).intersects_segment(from - turn.z * 0.4, from - turn.z * 45.0):
			return true
	return false


## Where a seated person's eyes are.
func eye(station: String, _look: Vector2) -> Vector3:
	return stations[station].seat + Vector3(0, EYE_SEATED, 0)


## A gun jumps back a little with every round.
func kick(_turret: String, _which: int) -> void:
	pass


## The lowest the guns may point in this direction, as a distance from level.
func clearance(key: String, yaw: float) -> float:
	var cam := keep_clear(key)
	var at := fposmod(yaw / TAU, 1.0) * CAM_STEPS
	var i := int(at) % CAM_STEPS
	return lerpf(cam[i], cam[(i + 1) % CAM_STEPS], at - floorf(at))


## Whether a turret points where its gunner wants, and not at its own plane.
func may_fire(_turret: String) -> bool:
	return false


## Where a bullet leaves the gun, and which way.
func barrel(_turret: String, _which: int) -> Transform3D:
	return Transform3D.IDENTITY


## A dead engine's propeller stands still.
## How many bombs still hang in the racks.
func show_bombs(_left: int) -> void:
	pass


## The bomb bay doors, from 0 closed to 1 open.
func show_doors(_open: float) -> void:
	pass


## Where bomb number so-and-so hangs, and a copy of it to drop.
func rack(_number: int) -> Vector3:
	return Vector3.ZERO


func loose_bomb() -> Node3D:
	return Node3D.new()


func show_engines(health: PackedFloat32Array) -> void:
	for i in _discs.size():
		_discs[i].set_shader_parameter("stopped", health[i] <= 0.0)


func _engine_boxes(size: Vector3) -> void:
	var hubs: Array = shape().engines
	for i in hubs.size():
		hit_boxes.append({"part": "engine%d" % i, "box": AABB(Vector3(hubs[i][0], hubs[i][1], hubs[i][2]) - Vector3(size.x * 0.5, size.y * 0.5, 0), size)})


# --- shape -----------------------------------------------------------------

func shape() -> Dictionary:
	if _shape.is_empty():
		_shape = JSON.parse_string(FileAccess.get_file_as_string("res://assets/models/%s.json" % shape_file))
	return _shape


## How high the middle of the fuselage is.
func middle(z: float) -> float:
	var rows: Array = shape().rows
	var along := clampf((z - shape().first) / shape().step, 0.0, rows.size() - 1.001)
	return lerpf(rows[int(along)].y, rows[int(along) + 1].y, along - floorf(along))


## Point on the skin. Angle 0 is the top, positive goes to the right wing.
func skin(z: float, angle: float, inset := 0.0) -> Vector3:
	var rows: Array = shape().rows
	var along := clampf((z - shape().first) / shape().step, 0.0, rows.size() - 1.001)
	var around := fposmod((angle + PI) / TAU * SIDES, SIDES)
	var a: Dictionary = rows[int(along)]
	var b: Dictionary = rows[int(along) + 1]
	var i := int(around) % SIDES
	var k := (i + 1) % SIDES
	var part := around - floorf(around)
	var w := along - floorf(along)
	var far := lerpf(lerpf(a.r[i], a.r[k], part), lerpf(b.r[i], b.r[k], part), w) - inset
	return Vector3(sin(angle) * far, lerpf(a.y, b.y, w) + cos(angle) * far, z)


## True where there is glass, or within one step of it.
func is_window(z: float, angle: float, wide := 1) -> bool:
	var rows: Array = shape().rows
	var row := roundi((z - shape().first) / shape().step)
	var i := roundi((angle + PI) / TAU * SIDES)
	for dz: int in [-1, 0, 1]:
		for da in range(-wide, wide + 1):
			if (rows[clampi(row + dz, 0, rows.size() - 1)].glass as String)[posmod(i + da, SIDES)] == "1":
				return true
	return false


# --- building blocks --------------------------------------------------------

## Draws the same mesh again with another surface.
func _second_look(part: MeshInstance3D, mat: Material, layer: int) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = part.mesh
	node.material_override = mat
	node.layers = layer
	part.add_child(node)
	return node


func _place(title: String, at: Vector3, turn := Basis.IDENTITY) -> Node3D:
	var node := Models.make(title)
	node.transform = Transform3D(turn, at)
	add_child(node)
	return node


## Equipment made for this game. The files only hold shapes, so each piece is
## painted here to match the rest of the cabin.
func _prop(title: String, at: Vector3, turn := Basis.IDENTITY, size := 1.0) -> Node3D:
	if _paints.is_empty():
		_paints = {
			"green": _kit.look("olive"), "edge": Materials.painted(Color(0.36, 0.37, 0.27), 0.3, 0.1, 0.66),
			"steel": _kit.look("alloy"), "rim": _kit.look("steel"), "ink": _kit.look("panel"), "black": _kit.look("rubber"),
			"wood": _kit.look("wood"), "brown": _kit.look("leather"), "belt": _kit.look("canvas"), "cloth": _kit.look("cushion"),
			"yellow": _kit.look("yellow"), "red": Materials.painted(Color(0.42, 0.07, 0.05), 0.0, 0.0, 0.5),
			"brass": Materials.painted(Color(0.50, 0.38, 0.17), 0.1, 0.7, 0.45), "ivory": Materials.painted(Color(0.72, 0.71, 0.62), 0.0, 0.0, 0.7),
			"scope": _glow(Color(0.10, 0.42, 0.16), 0.30), "trace": _glow(Color(0.35, 0.95, 0.40), 0.9),
			"enamel": Materials.painted(Color(0.27, 0.31, 0.24), 0.22, 0.1, 0.62), "alloy": _kit.look("alloy"), "canvas": _kit.look("leather"),
			"khaki": _kit.look("leather"), "veneer": _kit.look("wood"), "blued": _gunmetal(0.085), "worn": _gunmetal(0.20),
			"boot": _kit.look("leather"), "copper": Materials.painted(Color(0.42, 0.24, 0.14), 0.1, 0.7, 0.45), "rubber": _kit.look("rubber"),
			"seam": _kit.look("steel"), "glass": Materials.glass(),
		}
	var node: Node3D = (load("res://assets/models/prop_%s.glb" % title) as PackedScene).instantiate()
	for part: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		part.material_override = _paints[part.mesh.surface_get_material(0).resource_name.trim_prefix("prop_")]
	node.transform = Transform3D(turn.scaled(Vector3.ONE * size), at)
	add_child(node)
	return node


## The gun that ChatGPT made, on a post. "at" is where the gun tilts. Returns
## the part that turns and, inside it, the part that tilts.
func _add_waist_gun(at: Vector3, foot: Vector3) -> Array[Node3D]:
	var low := Vector3(0, -GUN_TILTS_AT, 0)
	_prop("waist_gun_post", at + low)
	_kit.tube("olive", foot, at + low, 0.09, 0.07, 24)
	_kit.tube("olive", foot, foot + Vector3(0, 0.03, 0), 0.12, 0.11, 24)
	var swing := Node3D.new()
	var tilt := Node3D.new()
	add_child(swing)
	swing.position = at
	swing.add_child(tilt)
	var back := Basis(Vector3.UP, PI)      # the model faces the other way
	_prop("waist_gun_yoke", low, back).reparent(swing, false)
	var gun := _prop("waist_gun_top", low, back)
	for part: MeshInstance3D in gun.find_children("*", "MeshInstance3D", true, false):
		if part.mesh.surface_get_material(0).resource_name == "prop_wood":
			part.material_override = _kit.look("leather")      # darker grips
	gun.reparent(tilt, false)
	return [swing, tilt]


func _glow(color: Color, strength: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color * 0.15
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = strength
	m.roughness = 0.2
	return m


func _gunmetal(shade: float) -> ShaderMaterial:
	return Materials.painted(Color(shade, shade * 1.02, shade * 1.05), 0.25, 0.55, 0.42)


func _commit(st: SurfaceTool, title: String, mat: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = title
	node.mesh = st.commit()
	node.material_override = mat
	add_child(node)
	return node


func _setup_materials() -> void:
	_kit.material("frame", Materials.painted(Color(0.41, 0.45, 0.30), 0.22, 0.12, 0.60))
	_kit.material("steel", Materials.painted(Color(0.24, 0.24, 0.25), 0.25, 0.55, 0.42))
	_kit.material("alloy", Materials.painted(Color(0.62, 0.63, 0.62), 0.2, 0.75, 0.42))
	_kit.material("panel", Materials.painted(Color(0.135, 0.137, 0.135), 0.08, 0.05, 0.66))
	_kit.material("olive", Materials.painted(Color(0.33, 0.325, 0.215), 0.1, 0.05, 0.78))
	_kit.material("bomb", Materials.painted(Color(0.35, 0.36, 0.24), 0.16, 0.1, 0.60))
	_kit.material("yellow", Materials.painted(Color(0.60, 0.49, 0.22), 0.3, 0.05, 0.62))
	_kit.material("wood", Materials.painted(Color(0.40, 0.37, 0.30), 0.0, 0.0, 0.88))
	_kit.material("leather", Materials.painted(Color(0.33, 0.235, 0.165), 0.0, 0.0, 0.62))
	_kit.material("canvas", Materials.painted(Color(0.55, 0.51, 0.39), 0.0, 0.0, 0.95))
	_kit.material("cushion", Materials.painted(Color(0.36, 0.38, 0.27), 0.0, 0.0, 0.92))
	_kit.material("rubber", Materials.painted(Color(0.12, 0.12, 0.12), 0.0, 0.0, 0.85))


func _add_bulkhead(z: float, floor_at: float, door := true) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var low := floor_at
	var high := floor_at + 1.84
	var middle := Vector3(0, (low + high) * 0.5, z)
	var half := Vector2(0.42, (high - low) * 0.5)
	for i in SIDES:
		var a0 := i * TAU / SIDES - PI
		var a1 := a0 + TAU / SIDES
		var o0 := skin(z, a0, 0.005)
		var o1 := skin(z, a1, 0.005)
		var i0 := _door_edge(o0, middle, half) if door else middle
		var i1 := _door_edge(o1, middle, half) if door else middle
		for face: float in [1.0, -1.0]:
			var shift := Vector3(0, 0, 0.012 * face)
			var points := [o0, o1, i1, o0, i1, i0]
			if face > 0.0:
				points = [o0, i1, o1, o0, i0, i1]
			for p: Vector3 in points:
				st.set_normal(Vector3(0, 0, face))
				st.set_uv(Vector2(p.x, p.y * 0.8 + 0.2))
				st.add_vertex(p + shift)
	_commit(st, "bulkhead", Materials.painted(INTERIOR_PAINT, 0.22, 0.12, 0.58, true))
	if door:
		for x: float in [-0.42, 0.42]:
			_kit.box("frame", Vector3(x, (low + high) * 0.5, z), Vector3(0.045, high - low, 0.07))
		_kit.box("frame", Vector3(0, high, z), Vector3(0.88, 0.045, 0.07))


func _door_edge(outer: Vector3, middle: Vector3, half: Vector2) -> Vector3:
	var d := outer - middle
	var scale_x := half.x / maxf(absf(d.x), 0.0001)
	var scale_y := half.y / maxf(absf(d.y), 0.0001)
	var k := minf(minf(scale_x, scale_y), 1.0)
	return Vector3(middle.x + d.x * k, middle.y + d.y * k, middle.z)


## A steel bucket seat on rails, with worn cushions, armor plate and belts.
func _add_seat(kit: MeshKit, seat: Vector3) -> void:
	for x: float in [-0.17, 0.17]:
		kit.tube("steel", seat + Vector3(x, 0.02, -0.24), seat + Vector3(x, 0.02, 0.30), 0.014)
		kit.tube("steel", seat + Vector3(x, 0.02, -0.16), seat + Vector3(x, 0.54, -0.10), 0.014)
		kit.tube("steel", seat + Vector3(x, 0.02, 0.24), seat + Vector3(x, 0.54, 0.16), 0.014)
	kit.box("olive", seat + Vector3(0, 0.555, 0.0), Vector3(0.46, 0.03, 0.46))
	for x: float in [-0.225, 0.225]:
		kit.box("olive", seat + Vector3(x, 0.63, 0.03), Vector3(0.016, 0.17, 0.40))
	kit.pill("leather", seat + Vector3(-0.12, 0.61, -0.02), seat + Vector3(0.12, 0.61, -0.02), 0.055)
	kit.pill("leather", seat + Vector3(-0.12, 0.61, -0.13), seat + Vector3(0.12, 0.61, -0.13), 0.055)
	kit.pill("leather", seat + Vector3(-0.12, 0.61, 0.09), seat + Vector3(0.12, 0.61, 0.09), 0.055)
	for i in 5:
		var up := 0.72 + i * 0.105
		kit.pill("leather", seat + Vector3(-0.14, up, 0.20 + i * 0.012), seat + Vector3(0.14, up, 0.20 + i * 0.012), 0.056)
	var lean := Basis(Vector3.RIGHT, 0.115)
	# Curved steel back with rounded shoulders, and a headrest on two posts.
	var last := 0.0
	for i in 17:
		var t := i / 16.0
		var half := 0.225 * pow(maxf(0.0, 1.0 - pow(t, 5.0)), 0.5)
		var y := 0.62 + t * 0.58
		for x: float in [-1.0, 1.0]:
			if half > 0.02:
				kit.box("olive", seat + Vector3(x * half * 0.5, y, 0.262 + t * 0.055 - half * 0.10),
					Vector3(half + 0.01, 0.040, 0.012), lean * Basis(Vector3.UP, x * 0.22))
				if i > 0:
					kit.tube("steel", seat + Vector3(x * last, y - 0.03625, 0.235 + t * 0.055), seat + Vector3(x * half, y, 0.238 + t * 0.055), 0.008, -1.0, 6)
		last = half
	for x: float in [-0.07, 0.07]:
		kit.tube("steel", seat + Vector3(x, 1.12, 0.300), seat + Vector3(x, 1.31, 0.318), 0.009)
	kit.pill("leather", seat + Vector3(-0.09, 1.33, 0.305), seat + Vector3(0.09, 1.33, 0.305), 0.048)
	for x: float in [-0.10, 0.10]:
		kit.box("canvas", seat + Vector3(x, 0.92, 0.300), Vector3(0.042, 0.50, 0.006), lean)


## A turning propeller, drawn as a blurred disc.
func _add_propeller(at: Vector3, wide: float) -> void:
	var disc := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(wide, wide)
	disc.mesh = quad
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/propeller.gdshader")
	_discs.append(mat)
	disc.material_override = mat
	disc.position = at
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(disc)


func _add_gauge(key: String, at: Vector3, radius: float, tilt: Basis, still := 0.0) -> void:
	var node := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(radius, radius) * 2.0
	node.mesh = quad
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/gauge.gdshader")
	mat.set_shader_parameter("value", still)
	mat.set_shader_parameter("horizon", key == "horizon")
	if key == "heading":
		mat.set_shader_parameter("sweep", 359.9)
		mat.set_shader_parameter("ticks", 12.0)
	node.material_override = mat
	node.transform = Transform3D(tilt, at)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	if key != "":
		if not _gauges.has(key):
			_gauges[key] = []
		_gauges[key].append(mat)


func update_gauges(s: FlightState) -> void:
	if _gauges.is_empty():
		return
	var climb := FlightModel.climb_rate(s)
	_set_gauge("speed", "value", s.speed * 2.237 / 300.0)
	_set_gauge("altitude", "value", s.altitude * 3.2808 / 30000.0)
	_set_gauge("heading", "value", fposmod(s.heading / TAU + 0.5, 1.0))
	_set_gauge("climb", "value", 0.5 + climb / 50.0)
	_set_gauge("throttle", "value", s.throttle)
	_set_gauge("horizon", "bank", s.bank)
	_set_gauge("horizon", "pitch", s.pitch)


func _set_gauge(key: String, what: String, value: float) -> void:
	for mat: ShaderMaterial in _gauges.get(key, []):
		mat.set_shader_parameter(what, value)


## Whether someone who passes out here stays slumped in the seat. The pilot
## falls out, so that somebody else can take over. So does anyone standing.
func slumps(station: String) -> bool:
	return station != "" and station != "pilot" and not stations[station].get("stand", false)


func _solid(body: StaticBody3D, center: Vector3, size: Vector3, turn := Basis.IDENTITY) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.transform = Transform3D(turn, center)
	body.add_child(shape)
