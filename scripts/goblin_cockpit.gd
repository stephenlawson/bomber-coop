class_name GoblinCockpit
extends Node3D
## Where the Goblin's pilot sits: a green tub between the intake and the engine, with
## the dials, the gunsight, the stick between the knees and the throttle on the left.
## The dials, the stick, the throttle and the hook's lever move. Same axes as GoblinModel.

const PANEL := Vector3(0.0, 0.603, -0.330)
const NUMBERS := Color(0.78, 0.80, 0.66)
const FAR := 14.0                  # no use drawing the small things from further off
## What is on the panel: which dial, where, how big, what it says, the numbers round it.
const DIALS := [
	["speed", -0.172, 0.098, 0.050, "MPH", ["0", "1", "2", "3", "4", "5", "6"]], ["horizon", 0.0, 0.092, 0.056, "", []], ["altitude", 0.172, 0.098, 0.050, "FEET", ["0", "6", "12", "18", "24", "30"]],
	["climb", -0.172, -0.022, 0.044, "CLIMB", []], ["heading", 0.0, -0.030, 0.050, "", ["S", "W", "N", "E"]], ["power", 0.172, -0.022, 0.044, "RPM", ["0", "2", "4", "6", "8", "10"]],
	["heat", -0.088, 0.040, 0.029, "TEMP", []], ["fuel", 0.088, 0.040, 0.029, "FUEL", []], ["rounds", 0.092, -0.083, 0.029, "ROUNDS", []], ["", -0.092, -0.083, 0.029, "OIL", []],
]

var _dials: Dictionary = {}
var _stick: Node3D
var _lever: Node3D
var _hook_lever: Node3D
var _warning: StandardMaterial3D
var _kit: TurretKit


func _init() -> void:
	_kit = TurretKit.new(GoblinModel.EYE)
	_kit.material("yellow", Materials.painted(Color(0.72, 0.50, 0.05), 0.12, 0.0, 0.50))
	_kit.material("leather", Materials.painted(Color(0.10, 0.075, 0.055), 0.0, 0.0, 0.72))
	_kit.material("dull", Materials.painted(Color(0.060, 0.066, 0.060), 0.04, 0.0, 0.86))
	_kit.material("lamp", _glow(Color(0.9, 0.35, 0.08), 0.5))
	_tub()
	_hood_over_dials()
	_panel()
	_left_side()
	_right_side()
	_seat()
	_pedals()
	_sight()
	_put(self, _kit)
	_make_stick()
	_make_levers()


## The kit's shapes become children of this node, only drawn from close by.
func _put(onto: Node3D, kit: TurretKit) -> void:
	var had := onto.get_child_count()
	kit.finish(onto)
	for i in range(had, onto.get_child_count()):
		var node := onto.get_child(i) as GeometryInstance3D
		if node:
			node.visibility_range_end = FAR * 3.0


func _glow(color: Color, strong: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color * 0.4
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = strong
	m.roughness = 0.3
	return m


func words(text: String, at: Vector3, turn: Basis, tall: float, color := NUMBERS, onto: Node3D = self) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = 40
	label.outline_size = 0
	label.pixel_size = tall / 40.0
	label.modulate = color
	label.shaded = true
	label.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	label.double_sided = false
	label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	label.visibility_range_end = 5.0
	label.transform = Transform3D(turn, at)
	onto.add_child(label)


# --- the tub ---------------------------------------------------------------

## Half the width of the opening in the skin, as in shaders/goblin.gdshader.
static func opening(z: float) -> float:
	var c := clampf(absf(z - 0.10) / 0.56, 0.0, 1.0)
	return 0.250 * pow(1.0 - pow(c, 4.0), 0.25)


## The wall of the tub. t: 0 at the right rail, down, across the floor, 1 at the left rail.
static func _wall(z: float, t: float) -> Vector3:
	var rail := maxf(opening(z), 0.16)
	var side := 1.0 if t < 0.5 else -1.0
	var d := 1.0 - absf(t - 0.5) * 2.0            # 0 at the rail, 1 in the middle of the floor
	var line := [Vector2(rail, GoblinModel.top_at(rail, z) - 0.004), Vector2(0.318, 0.53), Vector2(0.345, 0.34), Vector2(0.315, 0.13), Vector2(0.23, 0.045), Vector2(0.0, 0.035)]
	var f := d * 5.0
	var i := mini(int(f), 4)
	var p: Vector2 = line[i].cubic_interpolate(line[i + 1], line[maxi(i - 1, 0)], line[mini(i + 2, 5)], f - i)
	return Vector3(p.x * side, p.y, z)


func _tub() -> void:
	var k := _kit
	k.sheet("green", 40, 18, func(u: float, v: float) -> Vector3: return _wall(lerpf(-0.98, 0.66, v), u))
	# Both ends.
	for z: float in [-0.98, 0.655]:
		k.sheet("green", 40, 2, func(u: float, v: float) -> Vector3: return _wall(z, u).lerp(Vector3(0, 0.40, z), v))
	# Frames, each with a flange, and stringers between them.
	for z: float in [-0.70, -0.42, -0.10, 0.20, 0.48]:
		var bow := PackedVector3Array()
		for i in 41:
			var p := _wall(z, i / 40.0)
			bow.append(p + (Vector3(0, 0.36, z) - p).normalized() * 0.008)
		k.hose("green", bow, 0.011, 6)
		for i in range(2, 40, 2):
			for d: float in [-0.022, 0.022]:
				var p := _wall(z + d, i / 40.0)
				k.bolt(p, (Vector3(0, 0.36, z) - p).normalized(), 0.0034, "green")
	for t: float in [0.10, 0.20, 0.30, 0.70, 0.80, 0.90]:
		var run := PackedVector3Array()
		for i in 9:
			var z := lerpf(-0.94, 0.62, i / 8.0)
			var p := _wall(z, t)
			run.append(p + (Vector3(0, 0.36, z) - p).normalized() * 0.004)
		k.hose("green", run, 0.006, 6)
	# The rail that the canopy sits on, all the way round, with a rubber seal inside.
	for ring: Array in [["steel", 0.0, 0.004, 0.013], ["rubber", -0.013, 0.010, 0.008]]:
		var rail := PackedVector3Array()
		for i in 64:
			var a := i * TAU / 64.0
			var c := cos(a)
			var s := sin(a)
			var z := 0.10 + signf(c) * sqrt(absf(c)) * 0.56
			var x := signf(s) * sqrt(absf(s)) * 0.250 + signf(s) * float(ring[1])
			rail.append(Vector3(x, GoblinModel.top_at(x, z) + float(ring[2]), z))
		k.hose(ring[0], rail, ring[3], 8, true)
	# A floor to put the feet on: two channels with holes in them.
	for side: float in [-1.0, 1.0]:
		k.box("steel", Vector3(0.135 * side, 0.062, -0.52), Vector3(0.10, 0.008, 0.80))
		for i in 6:
			k.tube("hole", Vector3(0.135 * side, 0.0655, -0.86 + i * 0.13), Vector3(0.135 * side, 0.0672, -0.86 + i * 0.13), 0.026, -1.0, 16)


## A padded shade over the panel, thin, so that the dials show below it.
func _hood_over_dials() -> void:
	var at := func(u: float, v: float, more: float) -> Vector3:
		var z := lerpf(-0.80, -0.195, v)
		var wide := lerpf(0.150, 0.262, smoothstep(0.0, 0.8, v)) + more
		var a := PI * u
		var foot := GoblinModel.top_at(wide, z) - 0.01
		return Vector3(cos(a) * wide, foot + sin(a) * (lerpf(0.055, 0.160, smoothstep(0.0, 1.0, v)) + more), z)
	_kit.sheet("dull", 28, 12, func(u: float, v: float) -> Vector3: return at.call(u, v, 0.0), true)
	var edge := PackedVector3Array()
	for i in 41:
		edge.append(at.call(i / 40.0, 1.0, 0.0))
	_kit.hose("leather", edge, 0.0105, 10)
	# Stitches along the pad.
	for i in range(3, 38, 2):
		var p: Vector3 = edge[i]
		_kit.tube("canvas", p + Vector3(0, 0.0095, -0.007), p + Vector3(0, 0.0095, 0.007), 0.0012, -1.0, 5)


# --- the dials -------------------------------------------------------------

func _panel() -> void:
	var k := _kit
	var turn := Basis(Vector3.RIGHT, -0.20)
	var on := func(x: float, y: float, out := 0.0) -> Vector3: return PANEL + turn * Vector3(x, y, out)
	var line := PackedVector2Array([Vector2(-0.262, 0.085), Vector2(-0.225, 0.150), Vector2(-0.13, 0.186), Vector2(0.13, 0.186), Vector2(0.225, 0.150), Vector2(0.262, 0.085),
		Vector2(0.272, -0.060), Vector2(0.235, -0.110), Vector2(0.130, -0.130), Vector2(0.095, -0.36), Vector2(-0.095, -0.36), Vector2(-0.130, -0.130), Vector2(-0.235, -0.110), Vector2(-0.272, -0.060)])
	_plate("black", line, 0.012, Transform3D(turn, PANEL))
	for spot: Array in [[-0.235, 0.115], [0.235, 0.115], [-0.248, -0.075], [0.248, -0.075], [-0.10, 0.165], [0.10, 0.165], [-0.075, -0.325], [0.075, -0.325]]:
		k.bolt(on.call(spot[0], spot[1]), turn.z, 0.0052, "bright")
	for dial: Array in DIALS:
		var at: Vector3 = on.call(dial[1], dial[2], 0.006)
		var wide: float = dial[3]
		k.tube("black", at - turn.z * 0.008, at, wide * 1.10, -1.0, 28)
		k.tube("rubber", on.call(dial[1], dial[2], -0.075), on.call(dial[1], dial[2], -0.012), wide * 0.95, -1.0, 16)      # behind the panel
		k.ring("dull", at + turn.z * 0.001, wide * 1.02, wide * 0.075, turn)
		for i in 4:
			var a := PI * 0.25 + i * PI * 0.5
			k.bolt(at + turn * Vector3(cos(a), sin(a), 0) * wide * 1.24 - turn.z * 0.005, turn.z, 0.0030, "bright")
		_face(dial[0], at + turn.z * 0.0015, wide, turn)
		var names: Array = dial[5]
		for i in names.size():
			var a := (-150.0 + 300.0 * i / (names.size() - 1)) if dial[0] != "heading" else -180.0 + 90.0 * i
			a = deg_to_rad(a)
			words(names[i], at + turn * Vector3(sin(a), cos(a), 0.0) * wide * 0.52 + turn.z * 0.002, turn, wide * 0.24)
		if dial[4]:
			words(dial[4], at + turn * Vector3(0, -wide * (0.70 if names else 0.36), 0.002), turn, wide * (0.15 if names else 0.22))
	# The middle, between the knees: the guns' switches and the lamps.
	for i in 3:
		var x := -0.055 + i * 0.055
		k.toggle(on.call(x, -0.175, 0.006), turn, i != 1, 1.1)
		words(["GUNS", "SIGHT", "PITOT"][i], on.call(x, -0.202, 0.007), turn, 0.0085)
	k.box("red", on.call(-0.055, -0.158, 0.026), Vector3(0.018, 0.006, 0.030), turn)       # a guard over the guns' switch
	for i in 2:
		k.ring("steel", on.call(-0.03 + i * 0.06, -0.240, 0.007), 0.0105, 0.0028, turn, 18)
		words(["HOOK", "FIRE"][i], on.call(-0.03 + i * 0.06, -0.262, 0.007), turn, 0.0085)
	k.ball("lamp", on.call(0.030, -0.240, 0.006), Vector3.ONE * 0.017)
	_warning = _glow(Color(0.15, 0.8, 0.20), 0.0)
	k.material("hooked", _warning)
	k.ball("hooked", on.call(-0.030, -0.240, 0.006), Vector3.ONE * 0.017)
	words("XF-85     MAX DIVE 650 MPH", on.call(0, -0.297, 0.007), turn, 0.0075)
	# Pipes and wires from the backs of the dials into the nose.
	for i in 7:
		var x := -0.21 + i * 0.07
		k.cable("wire" if i % 3 == 0 else "copper" if i % 3 == 1 else "rubber", [on.call(x, 0.05, -0.05), on.call(x * 0.9, -0.02, -0.16), Vector3(x * 0.8, 0.34, -0.72), Vector3(x * 0.7, 0.30, -0.97)], 0.0045)


func _face(key: String, at: Vector3, wide: float, turn: Basis) -> void:
	var node := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(wide, wide) * 2.0
	node.mesh = quad
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/gauge.gdshader")
	mat.set_shader_parameter("value", 0.4)
	mat.set_shader_parameter("horizon", key == "horizon")
	if key == "speed":
		mat.set_shader_parameter("ticks", 12.0)
	if key == "heading":
		mat.set_shader_parameter("sweep", 359.9)
		mat.set_shader_parameter("ticks", 12.0)
	node.material_override = mat
	node.transform = Transform3D(turn, at)
	node.visibility_range_end = FAR
	add_child(node)
	if key:
		_dials[key] = mat


## A flat sheet of metal with this outline, facing +z.
func _plate(key: String, line: PackedVector2Array, thick: float, place: Transform3D) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var many := line.size()
	for face: float in [1.0, -1.0]:
		var corners := Geometry2D.triangulate_polygon(line)
		for i in range(0, corners.size(), 3):
			var three := [corners[i], corners[i + 1], corners[i + 2]]
			var turns := (line[three[1]] - line[three[0]]).cross(line[three[2]] - line[three[0]])
			if turns * face > 0.0:         # clockwise is the front
				three.reverse()
			for c: int in three:
				st.set_normal(Vector3(0, 0, face))
				st.set_uv(line[c])
				st.add_vertex(Vector3(line[c].x, line[c].y, thick * 0.5 * face))
	for i in many:
		var a := line[i]
		var b := line[(i + 1) % many]
		var out := Vector3(b.y - a.y, a.x - b.x, 0).normalized()
		var corners := [Vector3(a.x, a.y, thick * 0.5), Vector3(b.x, b.y, thick * 0.5), Vector3(b.x, b.y, -thick * 0.5), Vector3(a.x, a.y, -thick * 0.5)]
		if out.dot(Vector3(a.x + b.x, a.y + b.y, 0)) < 0.0:
			out = -out
		var order := [0, 1, 2, 0, 2, 3]
		if (corners[1] - corners[0]).cross(corners[2] - corners[0]).dot(out) > 0.0:
			order.reverse()
		for c: int in order:
			st.set_normal(out)
			st.set_uv(Vector2(corners[c].x, corners[c].y))
			st.add_vertex(corners[c])
	_kit.add(key, st.commit(), place)


# --- left and right of the pilot --------------------------------------------

func _left_side() -> void:
	var k := _kit
	# The throttle's box. The lever itself moves, see _make_levers.
	k.box("cast", Vector3(-0.272, 0.455, -0.06), Vector3(0.060, 0.135, 0.300))
	k.box("black", Vector3(-0.272, 0.526, -0.06), Vector3(0.050, 0.008, 0.280))
	k.box("hole", Vector3(-0.272, 0.5305, -0.06), Vector3(0.012, 0.002, 0.230))
	for i in 4:
		k.bolt(Vector3(-0.242, 0.40 + 0.10 * (i % 2), -0.19 + 0.26 * (i / 2)), Vector3.RIGHT, 0.0055, "bright")
	var flat := Basis(Vector3.RIGHT, -PI * 0.5)
	words("OPEN", Vector3(-0.252, 0.5312, -0.178), flat, 0.011)
	words("SHUT", Vector3(-0.252, 0.5312, 0.062), flat, 0.011)
	# The wheel for the trim, half sunk into the side.
	k.ring("black", Vector3(-0.262, 0.330, 0.05), 0.058, 0.010, Basis(Vector3.UP, PI * 0.5), 28)
	k.tube("steel", Vector3(-0.300, 0.330, 0.05), Vector3(-0.250, 0.330, 0.05), 0.014, -1.0, 14)
	for i in 5:
		var a := i * TAU / 5.0
		k.tube("steel", Vector3(-0.262, 0.330, 0.05), Vector3(-0.262, 0.330 + sin(a) * 0.055, 0.05 + cos(a) * 0.055), 0.005, -1.0, 8)
	# Fuel and engine switches ahead of the throttle.
	var turn := Basis(Vector3.UP, 1.05) * Basis(Vector3.RIGHT, -0.35)
	var at := Vector3(-0.262, 0.545, -0.262)
	k.box("black", at - turn.z * 0.016, Vector3(0.080, 0.062, 0.032), turn)
	for i in 3:
		k.toggle(at + turn * Vector3(-0.026 + i * 0.026, 0.006, 0.0), turn, i > 0, 0.95)
		words(["START", "PUMP", "FUEL"][i], at + turn * Vector3(-0.026 + i * 0.026, -0.020, 0.001), turn, 0.0068)
	# Pipes low along the wall.
	for i in 4:
		var run := []
		for z: float in [-0.95, -0.45, 0.0, 0.40, 0.64]:
			run.append(_wall(z, 0.735 + i * 0.022) + Vector3(0.020, 0.008, 0))
		k.cable(["bright", "copper", "wire", "bright"][i], run, [0.0075, 0.0055, 0.0045, 0.0060][i])
	for z: float in [-0.55, 0.10, 0.45]:
		k.box("steel", _wall(z, 0.77) + Vector3(0.022, 0.008, 0), Vector3(0.012, 0.105, 0.014), Basis(Vector3.BACK, -0.12))
	k.pull(Vector3(-0.245, 0.60, 0.30), Basis(Vector3.UP, PI * 0.5), 0.8, "red")
	words("CANOPY", Vector3(-0.262, 0.655, 0.30), Basis(Vector3.UP, PI * 0.5), 0.013)


func _right_side() -> void:
	var k := _kit
	var turn := Basis(Vector3.UP, -PI * 0.5) * Basis(Vector3.RIGHT, -0.45)
	k.cabinet("cast", TurretKit.FUSES, Vector3(0.262, 0.425, -0.075), Vector3(0.150, 0.150, 0.055), turn)
	turn = Basis(Vector3.UP, -1.15) * Basis(Vector3.RIGHT, -0.30)
	k.cabinet("cast", TurretKit.OXYGEN, Vector3(0.262, 0.505, -0.235), Vector3(0.085, 0.138, 0.040), turn)
	k.ribbed_hose([Vector3(0.275, 0.43, -0.22), Vector3(0.250, 0.30, -0.10), Vector3(0.265, 0.24, 0.12), Vector3(0.235, 0.34, 0.30), Vector3(0.150, 0.52, 0.42)], 0.0125)
	# The radio: a small box with two knobs.
	turn = Basis(Vector3.UP, -PI * 0.5) * Basis(Vector3.RIGHT, -0.35)
	var at := Vector3(0.268, 0.440, 0.120)
	k.box("black", at - turn.z * 0.030, Vector3(0.150, 0.105, 0.060), turn)
	for i in 2:
		var p := at + turn * Vector3(-0.040 + i * 0.080, 0.012, 0.0)
		k.tube("rubber", p, p + turn.z * 0.016, 0.0135, 0.0120, 18)
		k.box("bright", p + turn * Vector3(0, 0.007, 0.0165), Vector3(0.002, 0.010, 0.001), turn)
		words(["VOLUME", "CHANNEL"][i], at + turn * Vector3(-0.040 + i * 0.080, -0.020, 0.001), turn, 0.0085)
	words("COMMAND SET", at + turn * Vector3(0, 0.040, 0.001), turn, 0.0085)
	k.bolt(at + turn * Vector3(0, -0.035, 0), turn.z, 0.005, "bright")
	for i in 3:
		k.cable("rubber", [at + Vector3(0.02, -0.05, -0.05 + i * 0.05), Vector3(0.300, 0.30, 0.05 + i * 0.06), Vector3(0.285, 0.17, 0.20 + i * 0.07), Vector3(0.27, 0.12, 0.62)], 0.006)
	# Quadrant for the hook. Its yellow lever moves.
	k.box("cast", Vector3(0.276, 0.565, -0.02), Vector3(0.030, 0.050, 0.13))
	words("HOOK", Vector3(0.2605, 0.552, -0.02), Basis(Vector3.UP, -PI * 0.5), 0.016, Color(0.9, 0.7, 0.2))


func _seat() -> void:
	var k := _kit
	const PAN := 0.225
	k.sheet("green", 14, 10, func(u: float, v: float) -> Vector3:
		var x := (u - 0.5) * 0.40
		return Vector3(x, PAN + pow(absf(u - 0.5) * 2.0, 6.0) * 0.10 + pow(maxf(0.0, 1.0 - v * 5.0), 2.0) * -0.03, lerpf(0.03, 0.44, v)), true)
	# The cushion, a little hollow from use.
	k.sheet("canvas", 16, 12, func(u: float, v: float) -> Vector3:
		var p := Vector2(u - 0.5, v - 0.5) * 2.0
		var edge := pow(maxf(0.0, 1.0 - pow(absf(p.x), 5.0)), 0.5) * pow(maxf(0.0, 1.0 - pow(absf(p.y), 5.0)), 0.5)
		return Vector3(p.x * 0.172, PAN + 0.002 + edge * (0.052 + 0.014 * (p.x * p.x + p.y * p.y)), 0.235 + p.y * 0.185))
	k.sheet("canvas", 16, 14, func(u: float, v: float) -> Vector3:
		var p := Vector2(u - 0.5, v - 0.5) * 2.0
		var edge := pow(maxf(0.0, 1.0 - pow(absf(p.x), 5.0)), 0.5) * pow(maxf(0.0, 1.0 - pow(absf(p.y), 5.0)), 0.5)
		return Vector3(p.x * 0.170, 0.535 - p.y * 0.235, 0.465 - p.y * 0.060 - edge * 0.055))
	k.box("steel", Vector3(0, 0.56, 0.505), Vector3(0.40, 0.66, 0.012), Basis(Vector3.RIGHT, 0.24))      # armor
	k.pill("leather", Vector3(-0.065, 0.925, 0.545), Vector3(0.065, 0.925, 0.545), 0.048)
	for side: float in [-1.0, 1.0]:
		k.tube("steel", Vector3(0.05 * side, 0.70, 0.545), Vector3(0.05 * side, 0.92, 0.575), 0.010)
		k.tube("steel", Vector3(0.205 * side, 0.07, 0.10), Vector3(0.205 * side, 0.30, 0.42), 0.012)
		# The straps lie over the seat, with their buckles.
		_strap([Vector3(0.075 * side, 0.800, 0.530), Vector3(0.080 * side, 0.700, 0.462), Vector3(0.085 * side, 0.520, 0.400), Vector3(0.095 * side, 0.340, 0.385), Vector3(0.100 * side, 0.290, 0.300)], Vector3(0, 0.5, -1), 0.042)
		_strap([Vector3(0.215 * side, 0.200, 0.360), Vector3(0.175 * side, 0.300, 0.300), Vector3(0.090 * side, 0.297, 0.210), Vector3(0.030 * side, 0.300, 0.150)], Vector3(0.3 * side, 1, 0), 0.042)
	k.box("bright", Vector3(0.028, 0.306, 0.146), Vector3(0.052, 0.006, 0.050), Basis(Vector3.UP, 0.7))
	k.box("bright", Vector3(-0.088, 0.440, 0.386), Vector3(0.052, 0.034, 0.006), Basis(Vector3.RIGHT, 0.1))
	k.box("bright", Vector3(0.088, 0.440, 0.386), Vector3(0.052, 0.034, 0.006), Basis(Vector3.RIGHT, 0.1))


func _strap(places: Array, out: Vector3, wide: float) -> void:
	var curve := Curve3D.new()
	for i in places.size():
		var before: Vector3 = places[maxi(i - 1, 0)]
		var after: Vector3 = places[mini(i + 1, places.size() - 1)]
		curve.add_point(places[i], (before - after) / 6.0, (after - before) / 6.0)
	var long := curve.get_baked_length()
	_kit.sheet("worn", 2, 20, func(u: float, v: float) -> Vector3:
		var here := curve.sample_baked(v * long)
		var way := (curve.sample_baked(minf(v * long + 0.01, long)) - curve.sample_baked(maxf(v * long - 0.01, 0.0))).normalized()
		return here + way.cross(out.normalized()).normalized() * (u - 0.5) * wide, true)


func _pedals() -> void:
	var k := _kit
	for side: float in [-1.0, 1.0]:
		var x := 0.145 * side
		k.box("steel", Vector3(x, 0.215, -0.80), Vector3(0.105, 0.135, 0.012), Basis(Vector3.RIGHT, -0.35))
		for i in 5:
			k.box("bright", Vector3(x, 0.160 + i * 0.026, -0.776 - i * 0.0095), Vector3(0.100, 0.006, 0.006), Basis(Vector3.RIGHT, -0.35))
		k.tube("steel", Vector3(x - 0.045, 0.40, -0.90), Vector3(x - 0.045, 0.15, -0.79), 0.011)
		k.tube("steel", Vector3(x + 0.045, 0.40, -0.90), Vector3(x + 0.045, 0.15, -0.79), 0.011)
	k.tube("steel", Vector3(-0.24, 0.40, -0.90), Vector3(0.24, 0.40, -0.90), 0.014)


## The sight: a box with a lens, and a slanted glass that the light ring lies on.
func _sight() -> void:
	var k := _kit
	k.box("dull", Vector3(0, 0.835, -0.40), Vector3(0.070, 0.060, 0.130))
	k.box("black", Vector3(0, 0.858, -0.385), Vector3(0.082, 0.014, 0.150))
	k.tube("black", Vector3(0, 0.862, -0.385), Vector3(0, 0.876, -0.385), 0.030, 0.028, 24)
	k.tube("bright", Vector3(0, 0.8755, -0.385), Vector3(0, 0.8765, -0.385), 0.024, -1.0, 24)
	k.pill("leather", Vector3(-0.030, 0.862, -0.300), Vector3(0.030, 0.862, -0.300), 0.0125)       # for the pilot's forehead
	for side: float in [-1.0, 1.0]:
		k.bar("black", Vector3(0.043 * side, 0.858, -0.345), Vector3(0.043 * side, 1.020, -0.447), 0.009, 0.003, Vector3.RIGHT)
		k.bolt(Vector3(0.045 * side, 0.875, -0.356), Vector3(side, 0, 0), 0.006, "bright")
		k.bolt(Vector3(0.045 * side, 0.965, -0.412), Vector3(side, 0, 0), 0.004, "bright")
	k.bar("black", Vector3(-0.043, 1.020, -0.447), Vector3(0.043, 1.020, -0.447), 0.004, 0.003, Vector3.UP)
	k.tube("black", Vector3(0.036, 0.835, -0.37), Vector3(0.056, 0.835, -0.37), 0.013, -1.0, 16)      # brightness
	k.cable("rubber", [Vector3(0.030, 0.825, -0.455), Vector3(0.075, 0.790, -0.50), Vector3(0.10, 0.72, -0.55)], 0.005)
	var pane := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.084, 0.180)
	pane.mesh = quad
	pane.material_override = Materials.glass()
	pane.transform = Transform3D(Basis(Vector3.RIGHT, -0.56), Vector3(0, 0.942, -0.398))
	pane.visibility_range_end = FAR
	add_child(pane)


# --- what moves ------------------------------------------------------------

func _make_stick() -> void:
	var k := TurretKit.new(GoblinModel.EYE)
	_stick = Node3D.new()
	_stick.position = Vector3(0, 0.075, -0.13)
	add_child(_stick)
	k.tube("steel", Vector3.ZERO, Vector3(0, 0.20, -0.020), 0.013, 0.012, 16)
	k.tube("steel", Vector3(0, 0.20, -0.020), Vector3(0, 0.315, 0.0), 0.012, 0.011, 16)
	k.tube("bright", Vector3(0, 0.292, -0.005), Vector3(0, 0.312, -0.001), 0.0165, -1.0, 18)
	# The grip, with a finger rest, trigger and a button for the thumb.
	var grip := PackedVector3Array([Vector3(0, 0.308, -0.002), Vector3(0, 0.345, 0.006), Vector3(0, 0.385, 0.010), Vector3(0, 0.420, 0.004), Vector3(0, 0.440, -0.006)])
	k.hose("rubber", grip, 0.0175, 18)
	k.ball("rubber", Vector3(0, 0.442, -0.008), Vector3(0.041, 0.034, 0.048))
	k.tube("rubber", Vector3(-0.026, 0.322, 0.002), Vector3(0.026, 0.322, 0.002), 0.010, -1.0, 14)
	for i in 4:
		k.ring("black", Vector3(0, 0.345 + i * 0.018, 0.008), 0.0172, 0.0022, Basis(Vector3.RIGHT, PI * 0.5), 18)
	k.box("red", Vector3(0, 0.405, -0.017), Vector3(0.009, 0.034, 0.010), Basis(Vector3.RIGHT, 0.25))
	k.tube("red", Vector3(-0.008, 0.452, 0.004), Vector3(-0.008, 0.464, 0.006), 0.006, -1.0, 14)
	k.cable("wire", [Vector3(0.012, 0.31, 0.0), Vector3(0.022, 0.20, -0.018), Vector3(0.016, 0.06, 0.0)], 0.0035)
	_put(_stick, k)
	# The leather boot it comes out of.
	k = TurretKit.new(GoblinModel.EYE)
	for i in 5:
		k.ring("rubber", Vector3(0, 0.050 + i * 0.012, -0.13), 0.052 - i * 0.008, 0.009, Basis(Vector3.RIGHT, PI * 0.5), 20)
	_put(self, k)


func _make_levers() -> void:
	var k := TurretKit.new(GoblinModel.EYE)
	_lever = Node3D.new()
	_lever.position = Vector3(-0.272, 0.42, -0.06)
	add_child(_lever)
	k.bar("bright", Vector3.ZERO, Vector3(0, 0.165, 0), 0.014, 0.006, Vector3.RIGHT)
	k.tube("black", Vector3(-0.004, 0.170, 0), Vector3(0.044, 0.170, 0), 0.0185, 0.0170, 22)
	k.ball("black", Vector3(0.044, 0.170, 0), Vector3(0.018, 0.034, 0.034))
	k.tube("red", Vector3(0.050, 0.170, 0), Vector3(0.0555, 0.170, 0), 0.007, -1.0, 14)
	_put(_lever, k)
	k = TurretKit.new(GoblinModel.EYE)
	k.material("yellow", _kit.look("yellow"))
	_hook_lever = Node3D.new()
	_hook_lever.position = Vector3(0.258, 0.565, -0.02)
	add_child(_hook_lever)
	k.tube("steel", Vector3(0.01, 0, 0), Vector3(-0.010, 0, 0), 0.013, -1.0, 16)
	k.bar("bright", Vector3(-0.006, 0, 0), Vector3(-0.012, 0.085, 0), 0.012, 0.005, Vector3.RIGHT)
	k.ball("yellow", Vector3(-0.013, 0.096, 0), Vector3.ONE * 0.030)
	_put(_hook_lever, k)


## stick: right and pulled, -1 to 1.
func work(stick: Vector2, throttle: float, hooked: float) -> void:
	_stick.rotation = Vector3(stick.y * 0.20, 0.0, -stick.x * 0.24)
	_lever.rotation.x = lerpf(0.55, -0.55, throttle)
	_hook_lever.rotation.x = lerpf(-0.6, 0.6, hooked)


func read(speed: float, height: float, climbs: float, turn: Basis, throttle: float, ammo: float, fuel: float, holds: bool) -> void:
	var nose := -turn.z
	for one: Array in [["speed", speed * 2.237 / 600.0], ["altitude", height * 3.2808 / 30000.0], ["climb", 0.5 + climbs / 80.0], ["heading", fposmod(atan2(nose.x, -nose.z) / TAU + 0.5, 1.0)],
			["power", 0.28 + throttle * 0.66], ["heat", 0.25 + throttle * 0.45], ["fuel", fuel], ["rounds", ammo]]:
		(_dials[one[0]] as ShaderMaterial).set_shader_parameter("value", one[1])
	var level: ShaderMaterial = _dials.horizon
	level.set_shader_parameter("pitch", asin(clampf(nose.y, -1.0, 1.0)))
	level.set_shader_parameter("bank", atan2(-turn.x.y, turn.y.y))
	_warning.emission_energy_multiplier = 1.6 if holds else 0.0
