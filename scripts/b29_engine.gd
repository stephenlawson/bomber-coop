class_name B29Engine
extends RefCounted
## What you see looking into the front of a B-29's engine: a Wright R-3350 with two
## rows of nine cylinders behind its gear case, and below it the air intake with the
## oil coolers. The propeller's middle is the origin and the front is -z.
## The outside model had only a black fan there, which strip() takes out.

const RAISED := 0.24           # the inner engines sit this much above the place in b29_shape.json

static var _made: Array[ArrayMesh] = []   # the dark parts, and all the rest


## The middle of the propeller, from a line in b29_shape.json.
static func center(hub: Array) -> Vector3:
	return Vector3(hub[0], float(hub[1]) + (RAISED if absf(hub[0]) < 6.0 else 0.0), hub[2])


## Adds one engine at this hub. seen is how far away its details vanish; the dark
## inside of the cowling stays.
static func add(parent: Node3D, hub: Array, layers: int, seen := 0.0) -> void:
	for mesh: Mesh in parts():
		var node := MeshInstance3D.new()
		node.mesh = mesh
		node.position = center(hub)
		node.layers = layers
		node.visibility_range_end = 0.0 if mesh == _made[0] else seen
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(node)


## Whether a face of the outside model belongs to its simple engine and spinner.
static func is_old(middle: Vector3, hubs: Array) -> bool:
	if middle.z > -7.6 or middle.z < -9.6:
		return false
	for hub: Array in hubs:
		var p := middle - center(hub)
		if p.z > -0.4 and p.z < 0.95 and (Vector2(p.x, p.y).length() < 0.60 or p.z > 0.495 and absf(p.x) < 0.45 and p.y < -0.60 and p.y > -1.06):
			return true
	return false


static func strip(mesh: Mesh, hubs: Array) -> ArrayMesh:
	var arrays := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var corners: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var keep := PackedInt32Array()
	for i in range(0, corners.size(), 3):
		if not is_old((points[corners[i]] + points[corners[i + 1]] + points[corners[i + 2]]) / 3.0, hubs):
			keep.append_array(corners.slice(i, i + 3))
	arrays[Mesh.ARRAY_INDEX] = keep
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out


static func parts() -> Array[ArrayMesh]:
	if not _made.is_empty():
		return _made
	var kit := MeshKit.new()
	kit.material("case", Materials.painted(Color(0.36, 0.38, 0.39), 0.20, 0.35, 0.42))         # Wright's gray enamel
	kit.material("iron", Materials.painted(Color(0.27, 0.265, 0.255), 0.20, 0.45, 0.50))
	kit.material("steel", Materials.painted(Color(0.60, 0.61, 0.62), 0.15, 0.85, 0.30))
	kit.material("dark", Materials.painted(Color(0.035, 0.035, 0.037), 0.05, 0.2, 0.8))
	kit.material("brass", Materials.painted(Color(0.46, 0.36, 0.20), 0.10, 0.6, 0.45))
	kit.material("wire", Materials.painted(Color(0.20, 0.17, 0.12), 0.05, 0.1, 0.7))
	_add_hub(kit)
	_add_case(kit)
	for i in 9:
		_add_cylinder(kit, i * TAU / 9.0, 0.66, true)
		_add_cylinder(kit, (i + 0.5) * TAU / 9.0, 0.95, false)
	_add_intake(kit)
	_add_lining(kit)
	var holder := Node3D.new()
	kit.finish(holder)
	_made = [ArrayMesh.new(), ArrayMesh.new()]
	for node: MeshInstance3D in holder.get_children():
		var into := _made[0] if node.name == "dark" else _made[1]
		into.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, node.mesh.surface_get_arrays(0))
		into.surface_set_material(into.get_surface_count() - 1, node.material_override)
	holder.free()
	return _made


## A round part along z, from pairs of how far back and how wide.
static func _turned(kit: MeshKit, key: String, line: Array, sides := 24, at := Transform3D.IDENTITY) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in line.size() - 1:
		var slope := Vector2(line[i + 1][0] - line[i][0], line[i + 1][1] - line[i][1]).normalized()
		for s in sides:
			for c: Vector2i in [Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1)]:
				var a := (s + c.y) * TAU / sides
				var row: Array = line[i + c.x]
				st.set_normal(Vector3(cos(a) * slope.x, sin(a) * slope.x, -slope.y))
				st.set_uv(Vector2(row[0], a * 0.3))
				st.add_vertex(Vector3(cos(a) * row[1], sin(a) * row[1], row[0]))
	st.index()
	st.generate_tangents()
	kit.add(key, st.commit(), at)


## The inside of the cowling, and the wall behind the cylinders. Everything is dark there.
static func _add_lining(kit: MeshKit) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# How far back, how wide, and the middles of the upper and lower half circle.
	var rows := [[0.525, 0.700, 0.015, -0.405], [0.62, 0.738, -0.015, -0.415], [0.85, 0.765, -0.030, -0.430], [1.16, 0.775, -0.035, -0.440], [1.16, 0.0, -0.20, -0.20]]
	var put := func(r: int, s: int) -> void:
		var a := s * TAU / 40.0
		var row: Array = rows[r]
		st.set_normal(Vector3(0, 0, -1) if r == 4 else Vector3(-cos(a), -sin(a), 0))
		st.set_uv(Vector2(a, row[0]))
		st.add_vertex(Vector3(cos(a) * row[1], sin(a) * row[1] + float(row[2] if s % 40 < 20 else row[3]), row[0]))
	for r in 4:
		for s in 40:
			for c: Vector2i in [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(1, 0)]:
				put.call(r + c.x, s + c.y)
	st.index()
	kit.add("dark", st.commit(), Transform3D.IDENTITY)


## The hub that turns: a dome in front and four sockets for the blades. The blades
## themselves come from hull.gd, because they blur when they turn.
static func _add_hub(kit: MeshKit) -> void:
	_turned(kit, "steel", [[-0.40, 0.0], [-0.395, 0.045], [-0.375, 0.080], [-0.335, 0.108], [-0.28, 0.122], [-0.16, 0.126], [-0.155, 0.150], [-0.13, 0.155], [-0.125, 0.170], [0.10, 0.180], [0.13, 0.150], [0.16, 0.110], [0.24, 0.105]], 28)
	for i in 8:
		var a := (i + 0.5) * TAU / 8.0
		kit.tube("iron", Vector3(cos(a) * 0.140, sin(a) * 0.140, -0.170), Vector3(cos(a) * 0.140, sin(a) * 0.140, -0.150), 0.010, -1.0, 6)


## The gear case with its bolts, the governor on top and the two distributors.
static func _add_case(kit: MeshKit) -> void:
	_turned(kit, "case", [[0.17, 0.105], [0.175, 0.150], [0.20, 0.172], [0.24, 0.180], [0.245, 0.200], [0.27, 0.203], [0.275, 0.190], [0.34, 0.232], [0.42, 0.268], [0.47, 0.284], [0.475, 0.318], [0.505, 0.320], [0.51, 0.300], [0.56, 0.322], [1.10, 0.330]], 36)
	for i in 18:
		var a := i * TAU / 18.0
		kit.tube("iron", Vector3(cos(a) * 0.303, sin(a) * 0.303, 0.455), Vector3(cos(a) * 0.303, sin(a) * 0.303, 0.480), 0.009, -1.0, 6)
		var rib := Vector3(cos(a + 0.17), sin(a + 0.17), 0)
		if i % 2 == 0:
			kit.bar("case", rib * 0.200 + Vector3(0, 0, 0.29), rib * 0.282 + Vector3(0, 0, 0.462), 0.012, 0.030, rib)
	kit.tube("case", Vector3(0, 0.225, 0.40), Vector3(0, 0.255, 0.20), 0.050, 0.046, 14)       # propeller governor
	kit.tube("iron", Vector3(0, 0.255, 0.20), Vector3(0, 0.260, 0.165), 0.030, 0.024, 12)
	for side: float in [-1.0, 1.0]:
		var at := Vector3(side * 0.175, 0.150, 0.0)
		kit.tube("iron", at + Vector3(0, 0, 0.46), at + Vector3(side * 0.02, 0.01, 0.235), 0.062, 0.058, 16)
		_turned(kit, "dark", [[0.200, 0.0], [0.203, 0.035], [0.215, 0.050], [0.240, 0.056]], 16, Transform3D(Basis.IDENTITY, at + Vector3(side * 0.02, 0.01, 0)))
	kit.tube("iron", Vector3(0, -0.250, 0.46), Vector3(0, -0.275, 0.30), 0.045, 0.040, 12)       # oil sump
	# The ring that carries the wires to the spark plugs.
	var ring := PackedVector3Array()
	for i in 36:
		ring.append(Vector3(cos(i * TAU / 36.0) * 0.372, sin(i * TAU / 36.0) * 0.372, 0.500))
	kit.hose("brass", ring, 0.015, 8, true)


## One finned cylinder standing out from the crankcase at this angle, with its rocker
## boxes, push rods and wires if it is in the front row.
static func _add_cylinder(kit: MeshKit, a: float, z: float, front: bool) -> void:
	var line := [[0.30, 0.088]]
	var out := 0.345
	var fins := 9 if front else 4
	for i in fins:                             # the barrel, then the wider head
		var step := (0.660 - 0.345) / fins
		var wide := 0.098 if out < 0.49 else 0.112
		line.append_array([[out, wide - 0.022], [out + step * 0.45, wide - 0.022], [out + step * 0.50, wide], [out + step * 0.95, wide]])
		out += step
	line.append_array([[0.662, 0.095], [0.684, 0.060], [0.690, 0.0]])
	# It is made along z, so it is stood up first and then turned round z.
	var stand := Basis(Vector3.BACK, a - PI * 0.5)
	var place := Transform3D(stand * Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 0, z))
	_turned(kit, "iron", line, 16 if front else 10, place)
	if not front:
		return
	var at := func(across: float, up: float, back: float) -> Vector3: return stand * Vector3(across, up, back)
	for side: float in [-1.0, 1.0]:
		kit.box("case", at.call(side * 0.058, 0.640, z - 0.080), Vector3(0.052, 0.062, 0.110), stand * Basis(Vector3.BACK, side * -0.35))
		kit.tube("steel", at.call(side * 0.060, 0.610, z - 0.105), at.call(side * 0.040, 0.312, 0.530), 0.0115, -1.0, 8)
		kit.tube("iron", at.call(side * 0.058, 0.655, z - 0.137), at.call(side * 0.058, 0.655, z - 0.143), 0.019, -1.0, 6)
	kit.hose("wire", PackedVector3Array([at.call(0.0, 0.378, 0.500), at.call(0.004, 0.45, 0.515), at.call(-0.006, 0.52, 0.525), at.call(0.0, 0.565, z - 0.090)]), 0.0065, 6)
	kit.tube("steel", at.call(0.0, 0.565, z - 0.095), at.call(0.0, 0.570, z - 0.060), 0.012, -1.0, 6)
	# Sheet metal between the cylinders makes the air go through the fins.
	var gap := Basis(Vector3.BACK, a + TAU / 18.0 - PI * 0.5)
	kit.box("dark", gap * Vector3(0, 0.560, z + 0.055), Vector3(0.150, 0.230, 0.006), gap)


## The wide mouth in the bottom of the cowling: a shelf under the engine, two posts,
## and the oil coolers at the back of it.
static func _add_intake(kit: MeshKit) -> void:
	var low := -0.94                  # the middle of the mouth
	var shelf := SurfaceTool.new()
	shelf.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ring := func(i: int, out: float, z: float) -> Vector3:
		var a := lerpf(-PI + 0.42, -0.42, i / 20.0)
		return Vector3(cos(a) * out, sin(a) * out, z)
	for i in 20:
		for skin: Array in [[0.735, 0.50, 0.735, 1.15, 1.0], [0.720, 0.50, 0.720, 1.15, -1.0], [0.720, 0.50, 0.735, 0.50, 0.0]]:
			var four := [ring.call(i, skin[0], skin[1]), ring.call(i + 1, skin[0], skin[1]), ring.call(i + 1, skin[2], skin[3]), ring.call(i, skin[2], skin[3])]
			var n := Vector3(0, 0, -1) if skin[4] == 0.0 else Vector3(four[0].x, four[0].y, 0).normalized() * float(skin[4])
			var way: Vector3 = (four[1] - four[0]).cross(four[2] - four[0])
			for k: int in ([0, 1, 2, 0, 2, 3] if way.dot(n) < 0.0 else [0, 2, 1, 0, 3, 2]):
				shelf.set_normal(n)
				shelf.set_uv(Vector2(four[k].x, four[k].z))
				shelf.add_vertex(four[k])
	shelf.index()
	kit.add("steel", shelf.commit(), Transform3D.IDENTITY)
	for side: float in [-1.0, 1.0]:
		kit.box("steel", Vector3(side * 0.215, low - 0.02, 0.86), Vector3(0.016, 0.36, 0.56))
		# A cooler is a honeycomb of brass tubes.
		_turned(kit, "dark", [[0.985, 0.0], [0.985, 0.175], [0.96, 0.180], [0.96, 0.190], [1.12, 0.190]], 24, Transform3D(Basis.IDENTITY, Vector3(side * 0.42, low + 0.055, 0)))
		for i in 7:
			var off := -0.15 + i * 0.05
			var long := sqrt(maxf(0.0, 0.172 * 0.172 - off * off))
			for turn: float in [0.0, PI / 3.0, -PI / 3.0]:
				var b := Basis(Vector3.BACK, turn)
				kit.box("brass", Vector3(side * 0.42, low + 0.055, 0.978) + b * Vector3(off, 0, 0), Vector3(0.006, long * 2.0, 0.012), b)
	for i in 9:                                  # shutters of the intercooler in the middle
		kit.box("steel", Vector3(0, low - 0.15 + i * 0.037, 1.02), Vector3(0.41, 0.004, 0.06), Basis(Vector3.RIGHT, 0.5))
