class_name B17Shapes
extends RefCounted
## What the rooms of both planes are drawn with: folded metal, cushions, rivets, bottles,
## radios and stencilled words. b17_nose.gd, b17_shell.gd, b29_shapes.gd and the rooms build on it.

const ROUND_APART := 0.0245         # from one cartridge to the next

var _hull: Hull
var _kit := MeshKit.new()           # what is inside
var _rivet_mesh: ArrayMesh
var _rounds: Array[Transform3D] = []
var _rivets: Dictionary[String, Array] = {}     # where they are, for the paints that have thousands


func _init(hull: Hull) -> void:
	_hull = hull


# --- shapes ----------------------------------------------------------------------

## Strips between lines of points, with sharp folds along the lines. up: roughly
## which way strip number which faces at its start.
func _folded(kit: MeshKit, key: String, rows: Array[PackedVector3Array], up: Vector3, which := 0, closed := false) -> void:
	var many := rows[0].size()
	var last := many - (0 if closed else 1)
	var flip := (rows[which][1] - rows[which][0]).cross(rows[which + 1][0] - rows[which][0]).dot(up) < 0.0
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var places := PackedVector2Array()
	var corners := PackedInt32Array()
	var base := 0
	for r in rows.size() - 1:
		for i in many:
			var before := i - 1 if i > 0 else (many - 1 if closed else 0)
			var after := i + 1 if i < many - 1 else (0 if closed else i)
			var n := (rows[r][after] - rows[r][before] + rows[r + 1][after] - rows[r + 1][before]).cross(rows[r + 1][i] - rows[r][i]).normalized()
			if flip:
				n = -n
			for k in 2:
				normals.append(n)
				places.append(Vector2(i * 0.02, (r + k) * 0.02))
				points.append(rows[r + k][i])
		for i in last:
			var a := base + i * 2
			var b := base + (i + 1) % many * 2
			corners.append_array(PackedInt32Array([a, b, a + 1, b, b + 1, a + 1] if flip else [a, a + 1, b, b, a + 1, b + 1]))
		base += many * 2
	var shape: Array = []
	shape.resize(Mesh.ARRAY_MAX)
	shape[Mesh.ARRAY_VERTEX] = points
	shape[Mesh.ARRAY_NORMAL] = normals
	shape[Mesh.ARRAY_TEX_UV] = places
	shape[Mesh.ARRAY_INDEX] = corners
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, shape)
	kit.add(key, mesh, Transform3D.IDENTITY)


## The same with soft folds. The rows go round, and the shape is closed.
func _soft(kit: MeshKit, key: String, rows: Array[PackedVector3Array], place: Transform3D) -> void:
	var many := rows[0].size()
	var middle := Vector3.ZERO
	for row in rows:
		middle += row[0] + row[many / 2]
	middle /= rows.size() * 2.0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := rows.size() / 2
	var test := (rows[half][1] - rows[half][0]).cross(rows[half + 1][0] - rows[half - 1][0])
	var flip := test.dot(rows[half][0] - middle) < 0.0
	for r in rows.size():
		for i in many:
			var across := rows[r][(i + 1) % many] - rows[r][posmod(i - 1, many)]
			var n := across.cross(rows[mini(r + 1, rows.size() - 1)][i] - rows[maxi(r - 1, 0)][i])
			if rows[r][0].distance_to(rows[r][many / 2]) < 1e-6:      # the row is a single point
				n = (rows[r][0] - middle) * (-1.0 if flip else 1.0)
			st.set_normal(-n.normalized() if flip else n.normalized())
			st.set_uv(Vector2(i / float(many), r * 0.1))
			st.add_vertex(rows[r][i])
	for r in rows.size() - 1:
		for i in many:
			var a := r * many + i
			var b := r * many + (i + 1) % many
			for v: int in ([a, b, a + many, b, b + many, a + many] if flip else [a, a + many, b, b, a + many, b + many]):
				st.add_index(v)
	kit.add(key, st.commit(), place)


## Turned on a lathe: pairs of how wide and how far along.
func _lathe(kit: MeshKit, key: String, profile: Array[Vector2], place: Transform3D, sides := 28) -> void:
	var rows: Array[PackedVector3Array] = []
	for p in profile:
		var row := PackedVector3Array()
		for i in sides:
			var a := i * TAU / sides
			row.append(Vector3(cos(a) * p.x, p.y, sin(a) * p.x))
		rows.append(row)
	_soft(kit, key, rows, place)


## A cushion: square with round corners, thicker in the middle, with a seam round it.
## bend curves it, as the back of a chair.
func _pad(key: String, place: Transform3D, half: Vector3, square := 3.2, bend := 0.0) -> void:
	var rows: Array[PackedVector3Array] = []
	var seam := PackedVector3Array()
	for step: Array in [[0.0, 1.0], [0.45, 0.98], [0.75, 0.90], [0.90, 0.74], [0.97, 0.48], [1.0, 0.0], [0.97, -0.48], [0.90, -0.74], [0.75, -0.90], [0.0, -0.95]]:
		var row := PackedVector3Array()
		for i in 48:
			var a := i * TAU / 48.0
			var x: float = signf(cos(a)) * pow(absf(cos(a)), 2.0 / square) * half.x * step[0]
			var z: float = signf(sin(a)) * pow(absf(sin(a)), 2.0 / square) * half.z * step[0]
			row.append(Vector3(x, half.y * float(step[1]) + bend * x * x, z))
			if step[1] == 0.48:
				seam.append(place * Vector3(x * 1.004, half.y * 0.50 + bend * x * x, z * 1.004))
		rows.append(row)
	_soft(_kit, key, rows, place)
	_kit.hose(key, seam, 0.0045, 8, true)


## A box with rounded edges.
func _case(key: String, place: Transform3D, size: Vector3, edge := 0.010) -> void:
	var rows: Array[PackedVector3Array] = []
	var h := size * 0.5
	for step: Array in [[-1.0, edge * 1.02, -1.0], [-1.0, edge, 0.0], [-0.7, edge * 0.3, 0.0], [0.0, 0.0, edge], [0.0, 0.0, size.y - edge], [0.7, edge * 0.3, size.y], [1.0, edge, size.y], [1.0, edge * 1.02, -1.0]]:
		var row := PackedVector3Array()
		var y: float = -h.y if step[2] == 0.0 or step[0] == -1.0 else h.y if step[0] == 1.0 or step[2] == size.y else float(step[2]) - h.y
		if absf(step[0]) == 0.7:
			y -= signf(step[0]) * edge * 0.3
		var sunk := 1.0 if step[2] != -1.0 else 0.0
		for corner: Array in [[1, 1, 0.0], [-1, 1, 0.5], [-1, -1, 1.0], [1, -1, 1.5]]:
			for k in 5:
				var a: float = (corner[2] + k / 8.0) * PI
				var x: float = corner[0] * (h.x - edge) + cos(a) * edge
				var z: float = corner[1] * (h.z - edge) + sin(a) * edge
				var t: float = step[1]
				row.append(Vector3(x - signf(x) * t, y, z - signf(z) * t) * Vector3(sunk, 1.0, sunk))
		rows.append(row)
	_folded_box(key, rows, place)


func _folded_box(key: String, rows: Array[PackedVector3Array], place: Transform3D) -> void:
	var placed: Array[PackedVector3Array] = []
	for row in rows:
		placed.append(place * row)
	_folded(_kit, key, placed, place.basis.x, 3, true)


func _rivet(kit: MeshKit, key: String, at: Vector3, out: Vector3, size := 0.0052) -> void:
	if _rivet_mesh == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_normal(Vector3.UP)
		st.add_vertex(Vector3(0, 0.55, 0))
		for i in 6:
			var a := i * TAU / 6.0
			st.set_normal(Vector3(cos(a), 0.45, sin(a)).normalized())
			st.add_vertex(Vector3(cos(a), -0.10, sin(a)))
		for i in 6:
			for v: int in [0, 1 + i, 1 + (i + 1) % 6]:
				st.add_index(v)
		_rivet_mesh = st.commit()
	var place := Transform3D(MeshKit.aim(out).scaled(Vector3.ONE * size), at)
	if not _rivets.has(key):
		kit.add(key, _rivet_mesh, place)
		return
	_rivets[key].append(place)


func _screw(key: String, at: Vector3, out: Vector3, size := 0.007) -> void:
	_kit.tube(key, at, at + out * size * 0.6, size, size * 0.9, 6)


## A smooth line through a few points.
func _curve(points: Array[Vector3], many := 24) -> PackedVector3Array:
	var out := PackedVector3Array()
	var last := points.size() - 1
	for i in many + 1:
		var t := i / float(many) * last
		var k := mini(int(t), last - 1)
		out.append(points[k].cubic_interpolate(points[k + 1], points[maxi(k - 1, 0)], points[mini(k + 2, last)], t - k))
	return out


func _words(text: String, place: Transform3D, tall: float, color: Color, wide := 0.0) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = 48
	label.outline_size = 0
	label.pixel_size = tall / 48.0
	label.modulate = color
	label.shaded = true
	label.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	label.double_sided = false
	label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	label.visibility_range_end = 6.0
	label.line_spacing = 2.0
	if wide > 0.0:
		label.width = wide / label.pixel_size
		label.autowrap_mode = TextServer.AUTOWRAP_WORD
	label.transform = place
	_hull.add_child(label)


## The outline of a window, as pairs of a spot and which way is out.
func _outline(box: Array) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = [PackedVector2Array(), PackedVector2Array()]
	var r: float = box[4]
	var corners := [Vector2(box[1] - r, box[3] - r), Vector2(box[0] + r, box[3] - r), Vector2(box[0] + r, box[2] + r), Vector2(box[1] - r, box[2] + r)]
	for c in 4:
		for k in 9:
			var way := Vector2.from_angle((c + k / 8.0) * PI * 0.5)
			out[0].append(corners[c] + way * r)
			out[1].append(way)
		var next: Vector2 = corners[(c + 1) % 4]
		var way := Vector2.from_angle((c + 1) * PI * 0.5)
		var cuts := maxi(int(corners[c].distance_to(next) / 0.04), 1)
		for k in range(1, cuts):
			out[0].append(corners[c].lerp(next, k / float(cuts)) + way * r)
			out[1].append(way)
	return out


## All the cartridges in one go: brass, copper and the steel links between them.
func _add_rounds(parent: Node3D) -> Node3D:
	var mesh := ArrayMesh.new()
	var brass := MeshKit.new()
	_lathe(brass, "brass", [Vector2(0.0, -0.068), Vector2(0.0100, -0.068), Vector2(0.0102, -0.066), Vector2(0.0086, -0.063), Vector2(0.0102, -0.060), Vector2(0.0098, 0.004), Vector2(0.0070, 0.015), Vector2(0.0069, 0.030), Vector2(0.0, 0.030)], Transform3D.IDENTITY, 10)
	_lathe(brass, "copper", [Vector2(0.0, 0.028), Vector2(0.0064, 0.028), Vector2(0.0064, 0.040), Vector2(0.0050, 0.055), Vector2(0.0026, 0.066), Vector2(0.0, 0.070)], Transform3D.IDENTITY, 8)
	brass.tube("link", Vector3(0, -0.044, 0), Vector3(0, -0.028, 0), 0.0120, -1.0, 10)
	brass.tube("link", Vector3(0, -0.012, 0), Vector3(0, 0.002, 0), 0.0120, -1.0, 10)
	brass.box("link", Vector3(ROUND_APART * 0.5, -0.021, 0.0105), Vector3(ROUND_APART, 0.016, 0.0020))
	var looks := {"brass": Materials.painted(Color(0.50, 0.385, 0.195), 0.04, 0.80, 0.36), "copper": Materials.painted(Color(0.40, 0.245, 0.165), 0.03, 0.78, 0.38),
		"link": Materials.painted(Color(0.20, 0.20, 0.205), 0.05, 0.70, 0.40)}
	for key: String in looks:
		var st: SurfaceTool = brass._tools[key]
		st.commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, looks[key])
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = mesh
	many.instance_count = _rounds.size()
	for i in _rounds.size():
		many.set_instance_transform(i, _rounds[i])
	var node := MultiMeshInstance3D.new()
	node.name = "belts"
	node.multimesh = many
	parent.add_child(node)
	return node


## A swivel chair on a post: a round or square cushion, and a padded back on a steel strap.
func _chair(foot: Vector3, high: float, facing: float, wide: float, square: float, back_high: float) -> void:
	var turn := Basis(Vector3.UP, facing)
	_lathe(_kit, "olive", [Vector2(0.0, 0.0), Vector2(0.100, 0.0), Vector2(0.100, 0.008), Vector2(0.055, 0.016), Vector2(0.040, 0.040), Vector2(0.0, 0.040)], Transform3D(turn, foot), 32)
	for i in 6:
		var a := i * TAU / 6.0
		_screw("steel", foot + Vector3(cos(a) * 0.080, 0.009, sin(a) * 0.080), Vector3.UP)
	var seat := foot + Vector3(0, high, 0)
	_kit.tube("black", foot + Vector3(0, 0.03, 0), seat - Vector3(0, 0.09, 0), 0.027, -1.0, 24)
	_kit.tube("steel", foot + Vector3(0, high * 0.42, 0), foot + Vector3(0, high * 0.42 + 0.035, 0), 0.034, -1.0, 24)
	_kit.tube("steel", foot + turn * Vector3(0.030, high * 0.42 + 0.018, 0), foot + turn * Vector3(0.085, high * 0.42 + 0.018, 0), 0.006, -1.0, 10)
	_kit.ball("rubber", foot + turn * Vector3(0.090, high * 0.42 + 0.018, 0), Vector3.ONE * 0.022)
	_kit.tube("black", seat - Vector3(0, 0.090, 0), seat - Vector3(0, 0.066, 0), 0.030, 0.085, 28)
	_case("black", Transform3D(turn, seat - Vector3(0, 0.061, 0)), Vector3(wide * 1.5, 0.014, wide * 1.5), 0.006)
	_pad("pad", Transform3D(turn, seat - Vector3(0, 0.026, 0)), Vector3(wide, 0.034, wide * 0.94), square)
	# The strap from under the seat up to the back.
	var strap := PackedVector3Array()
	for p: Vector3 in _curve([Vector3(0, -0.063, 0.05), Vector3(0, -0.063, wide * 0.80), Vector3(0, -0.035, wide + 0.050), Vector3(0, back_high * 0.55, wide + 0.066), Vector3(0, back_high, wide + 0.066)], 22):
		strap.append(seat + turn * p)
	for i in strap.size() - 1:
		var along := (strap[i + 1] - strap[i]).normalized()
		_kit.bar("black", strap[i] - along * 0.002, strap[i + 1] + along * 0.002, 0.044, 0.008, along.cross(turn.x))
	var upright := turn * Basis(Vector3.RIGHT, -PI * 0.5 + 0.10)
	_pad("pad", Transform3D(upright, seat + turn * Vector3(0, back_high, wide + 0.030)), Vector3(wide * 0.94, 0.027, 0.088), 2.8, 0.55)
	for y: float in [-0.022, 0.022]:
		_screw("steel", seat + turn * Vector3(0, back_high + y, wide + 0.069), turn.z)


# --- what the rooms behind the cockpit share ---------------------------------------------

const GREEN := Color(0.255, 0.282, 0.200)          # the radio room: dull dark green
const METAL := Color(0.60, 0.605, 0.60)            # bare aluminium

static var _paints := {}


func _use_paints() -> void:
	if _paints.is_empty():
		_paints = {
			"green": Materials.painted(GREEN * 1.12, 0.12, 0.12, 0.55), "green_wall": Materials.painted(GREEN, 0.06, 0.12, 0.58),
			"drab": Materials.painted(HullB17.INTERIOR_PAINT * 0.92, 0.20, 0.12, 0.60), "drab_wall": Materials.painted(HullB17.INTERIOR_PAINT, 0.18, 0.12, 0.58),
			"metal": Materials.painted(METAL * 0.95, 0.0, 0.62, 0.38), "metal_wall": Materials.painted(METAL * 0.88, 0.0, 0.60, 0.42),
			"edge_metal": Materials.painted(Color(0.40, 0.42, 0.36), 0.35, 0.45, 0.46),
			"dull": Materials.painted(Color(0.36, 0.365, 0.36), 0.02, 0.45, 0.50),
			"steel": Materials.painted(Color(0.235, 0.236, 0.245), 0.03, 0.60, 0.40), "bright": Materials.painted(Color(0.66, 0.665, 0.66), 0.0, 0.75, 0.34),
			"black": Materials.painted(Color(0.050, 0.051, 0.052), 0.0, 0.15, 0.48), "panel": Materials.painted(Color(0.075, 0.077, 0.077), 0.02, 0.10, 0.52),
			"gray": Materials.painted(Color(0.44, 0.45, 0.45), 0.10, 0.35, 0.48), "rubber": Materials.painted(Color(0.110, 0.110, 0.112), 0.0, 0.0, 0.80),
			"white": Materials.painted(Color(0.74, 0.73, 0.66), 0.0, 0.0, 0.65), "red": Materials.painted(Color(0.42, 0.055, 0.040), 0.05, 0.0, 0.55),
			"yellow": Materials.painted(Color(0.62, 0.43, 0.085), 0.07, 0.05, 0.42), "loom": Materials.painted(Color(0.46, 0.45, 0.40), 0.0, 0.0, 0.85),
			"olive": Materials.painted(Color(0.27, 0.275, 0.175), 0.05, 0.05, 0.70), "strap": Materials.painted(Color(0.34, 0.32, 0.23), 0.0, 0.0, 0.95),
			"canvas": Materials.painted(Color(0.40, 0.375, 0.27), 0.0, 0.0, 0.95), "pad": Materials.painted(Color(0.40, 0.33, 0.22), 0.0, 0.0, 0.78),
			"cloth": Materials.painted(Color(0.27, 0.285, 0.20), 0.0, 0.0, 0.92), "rope": Materials.painted(Color(0.47, 0.42, 0.31), 0.0, 0.0, 0.95),
			"brass": Materials.painted(Color(0.50, 0.385, 0.195), 0.04, 0.80, 0.36), "hole": Materials.painted(Color(0.012, 0.012, 0.012), 0.0, 0.0, 1.0),
			"ply": _plywood(Vector3(1.0, 1.0, 0.05)), "ply_up": _plywood(Vector3(1.0, 0.05, 1.0)), "lens": _lens(),
		}
	for key: String in _paints:
		_kit.material(key, _paints[key])
	for key: String in ["green", "drab", "metal"]:
		_rivets["rivets_" + key] = []


static func _plywood(squeeze: Vector3) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/plywood.gdshader")
	m.set_shader_parameter("squeeze", squeeze)
	m.set_shader_parameter("paint", Color(0.50, 0.365, 0.215))
	m.set_shader_parameter("grime", Materials.noise())
	return m


static func _lens() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.85, 0.80, 0.68)
	m.emission_enabled = true
	m.emission = Color(1.0, 0.84, 0.60)
	m.emission_energy_multiplier = 0.9
	m.roughness = 0.3
	return m


## Hands all shapes to the plane. Small things are only drawn from close by.
func _finish(title: String, far := 14.0) -> Node3D:
	var node := Node3D.new()
	node.name = title
	_hull.add_child(node)
	_kit.finish(node)
	if not _rounds.is_empty():
		_add_rounds(node)
	for key: String in _rivets:
		if _rivets[key].is_empty():
			continue
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = _rivet_mesh
		many.instance_count = _rivets[key].size()
		for i in many.instance_count:
			many.set_instance_transform(i, _rivets[key][i])
		var part := MultiMeshInstance3D.new()
		part.name = key
		part.multimesh = many
		part.material_override = _paints[key.trim_prefix("rivets_")]
		node.add_child(part)
	for part: GeometryInstance3D in node.get_children():
		if part.name.begins_with("rivets"):
			part.visibility_range_end = maxf(far, 20.0) * 0.5
		elif far > 0.0:
			part.visibility_range_end = far
		# The skin and the walls keep the sun out. Only what stands in the rooms adds its own shadow.
		if part.name.begins_with("rivets") or (far == 0.0 and not part.name.contains("wall")):
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


## The skin beside a point, some way inside of it.
func _wall(side: float, y: float, z: float, inset := 0.0) -> Vector3:
	return _hull._beside(side, y, z, -inset)


## Where something flat hangs on the skin: x along the plane, y up the wall, z into the room.
func _hung(side: float, y: float, z: float, inset := 0.0) -> Transform3D:
	var at := _wall(side, y, z, inset)
	var up := (_wall(side, y + 0.06, z, inset) - _wall(side, y - 0.06, z, inset)).normalized()
	var along := (_wall(side, y, z + 0.08, inset) - _wall(side, y, z - 0.08, inset)).normalized() * side
	var into := along.cross(up).normalized()
	return Transform3D(Basis(up.cross(into), up, into).orthonormalized(), at)


## A yellow oxygen bottle with steel bands. foot: where it stands, up: which way it points.
func _bottle(foot: Vector3, up: Vector3, high: float, wide: float, wired := true, key := "yellow") -> void:
	var place := Transform3D(MeshKit.aim(up), foot)
	var r := wide
	_lathe(_kit, key, [Vector2(0.0, 0.0), Vector2(r * 0.45, r * 0.06), Vector2(r * 0.80, r * 0.28), Vector2(r * 0.97, r * 0.62), Vector2(r, r), Vector2(r, high - r), Vector2(r * 0.97, high - r * 0.62),
		Vector2(r * 0.80, high - r * 0.28), Vector2(r * 0.45, high - r * 0.06), Vector2(0.0, high)], place, 32)
	_kit.tube("steel", place * Vector3(0, high - 0.004, 0), place * Vector3(0, high + 0.030, 0), 0.013, -1.0, 14)
	_kit.tube("black", place * Vector3(0, high + 0.028, 0), place * Vector3(0, high + 0.044, 0), 0.022, 0.019, 18)
	if wired:            # wound with wire, so that a hit does not burst them
		for i in 5:
			var y := lerpf(r * 0.9, high - r * 0.9, i / 4.0)
			_kit.tube("steel", place * Vector3(0, y - 0.004, 0), place * Vector3(0, y + 0.004, 0), r * 1.012, -1.0, 32)
	for y: float in [high * 0.30, high * 0.70]:
		_kit.tube("dull", place * Vector3(0, y - 0.012, 0), place * Vector3(0, y + 0.012, 0), r * 1.022, -1.0, 32)


## A row of clips or straps that hold hoses to the wall.
func _hose_run(key: String, points: Array[Vector3], thick: float, many := 40) -> PackedVector3Array:
	var line := _curve(points, many)
	_kit.hose(key, line, thick, 8)
	return line


# --- frames, stringers and channels, all riveted ------------------------------------------

const HAT: Array[Vector2] = [Vector2(-0.030, 0.003), Vector2(-0.030, 0.0055), Vector2(-0.012, 0.006), Vector2(-0.010, 0.044), Vector2(-0.006, 0.048),
	Vector2(0.012, 0.048), Vector2(0.016, 0.045), Vector2(0.016, 0.041), Vector2(-0.006, 0.041), Vector2(-0.007, 0.006), Vector2(-0.007, 0.003)]
const DEEP: Array[Vector2] = [Vector2(-0.036, 0.003), Vector2(-0.036, 0.007), Vector2(-0.006, 0.008), Vector2(-0.005, 0.104), Vector2(-0.034, 0.105), Vector2(-0.036, 0.110),
	Vector2(0.036, 0.110), Vector2(0.034, 0.105), Vector2(0.005, 0.104), Vector2(0.006, 0.008), Vector2(0.036, 0.007), Vector2(0.036, 0.003)]


## Which paint the structure has there. Each plane knows its own.
func _paint(_z: float) -> String:
	return "green"


## How high the floor is, for frames that end there.
func _ground(_z: float) -> float:
	return -9.0


## How far a spot on the skin is from the nearest opening.
func _clear_of(_z: float, _a: float) -> float:
	return 9.0


## The parts of a frame at z that are clear of windows and not under the floor.
func _runs(z: float, apart: float) -> Array[PackedFloat32Array]:
	var out: Array[PackedFloat32Array] = []
	var run := PackedFloat32Array()
	const MANY := 112
	for i in MANY + 1:
		var a := lerpf(-PI, PI, i / float(MANY))
		var free := _hull.skin(z, a).y > _ground(z) - 0.02 and _clear_of(z, a) > apart
		if free:
			run.append(a)
		if (not free or i == MANY) and run.size() > 0:
			if run.size() > 2:
				out.append(run.duplicate())
			run.clear()
	return out


const RIB_EDGE := 0.036


func _frame_rib(z: float, run: PackedFloat32Array, shape: Array[Vector2], deep: float) -> void:
	var key := _paint(z)
	# The skin a little in front of and behind the frame, and which way is in.
	var ahead := PackedVector3Array()
	var behind := PackedVector3Array()
	var inward := PackedVector3Array()
	for a in run:
		ahead.append(_hull.skin(z - RIB_EDGE, a))
		behind.append(_hull.skin(z + RIB_EDGE, a))
		inward.append(_hull.skin(z, a, 1.0) - _hull.skin(z, a))
	var on_skin := func(i: int, off: Vector2) -> Vector3: return ahead[i].lerp(behind[i], (off.x / RIB_EDGE + 1.0) * 0.5) + inward[i] * off.y
	var rows: Array[PackedVector3Array] = []
	for h in shape:
		var row := PackedVector3Array()
		for i in run.size():
			row.append(on_skin.call(i, h))
		rows.append(row)
	var top := _hull.skin(z, run[0], 1.0) - _hull.skin(z, run[0])
	_folded(_kit, key, rows, top, 4 if deep == 0.0 else 5)
	var gone := 0.02
	var holes := 0.10
	for i in range(1, run.size()):
		var step := ahead[i].distance_to(ahead[i - 1])
		gone += step
		holes += step
		if gone > 0.040:
			gone = 0.0
			var into := inward[i].normalized()
			_rivet(_kit, "rivets_" + key, on_skin.call(i, Vector2(-0.021, 0.0060)), into, 0.0046)
			if deep > 0.0:
				for off: float in [-0.022, 0.022]:
					_rivet(_kit, "rivets_" + key, on_skin.call(i, Vector2(off, deep)), into, 0.0055)
		if deep > 0.0 and holes > 0.21:              # lightening holes with a pressed rim
			holes = 0.0
			var at := _hull.skin(z, run[i], 0.056)
			_kit.tube("hole", at - Vector3(0, 0, 0.0062), at + Vector3(0, 0, 0.0062), 0.026, -1.0, 24)
			for face: float in [-1.0, 1.0]:
				var rim := PackedVector3Array()
				for k in 24:
					var t := k * TAU / 24.0
					rim.append(at + Vector3(cos(t) * 0.028, sin(t) * 0.028, face * 0.0062))
				_kit.hose(key, rim, 0.0032, 6, true)


func _stringer(a: float, run: PackedFloat32Array) -> void:
	var rows: Array[PackedVector3Array] = []
	for h: Vector2 in [Vector2(-0.011, 0.002), Vector2(-0.011, 0.0045), Vector2(0.004, 0.005), Vector2(0.005, 0.020), Vector2(0.0075, 0.020), Vector2(0.0085, 0.002)]:
		var row := PackedVector3Array()
		for z in run:
			row.append(_hull.skin(z, a + h.x / 1.15, h.y))
		rows.append(row)
	_folded(_kit, _paint((run[0] + run[run.size() - 1]) * 0.5), rows, _hull.skin(run[0], a, 1.0) - _hull.skin(run[0], a), 1)


func _channel(from: Vector3, to: Vector3, face: float, key: String) -> void:
	var along := (to - from).normalized()
	var out := Vector3(0, 0, face)
	var across := along.cross(out)
	var rows: Array[PackedVector3Array] = []
	for step: Vector2 in [Vector2(-0.026, 0.0), Vector2(-0.026, 0.003), Vector2(-0.011, 0.003), Vector2(-0.009, 0.020), Vector2(0.009, 0.020), Vector2(0.011, 0.003), Vector2(0.026, 0.003), Vector2(0.026, 0.0)]:
		rows.append(PackedVector3Array([from + across * step.x + out * step.y, to + across * step.x + out * step.y]))
	_folded(_kit, key, rows, out, 3)
	var many := int(from.distance_to(to) / 0.055)
	for i in many:
		for off: float in [-0.018, 0.018]:
			_rivet(_kit, "rivets_" + key, from.lerp(to, (i + 0.5) / many) + across * off + out * 0.003, out, 0.0045)


# --- radios: everything on their fronts is drawn, with z towards the reader -----------------

func _box_with_screws(key: String, place: Transform3D, size: Vector3) -> void:
	_case(key, place, size, 0.007)
	for x: float in [-0.46, 0.46]:
		for y: float in [-0.44, 0.0, 0.44]:
			_screw("steel", place * Vector3(x * size.x, y * size.y, size.z * 0.5), place.basis.z, 0.0050)


func _knob(place: Transform3D, at: Vector3, wide: float, pointer := 0.0) -> void:
	_kit.tube("dull", place * at, place * (at + Vector3(0, 0, 0.003)), wide * 1.30, -1.0, 24)
	_kit.tube("black", place * (at + Vector3(0, 0, 0.003)), place * (at + Vector3(0, 0, 0.003 + wide * 0.8)), wide, wide * 0.86, 20)
	var mark := place * Transform3D(Basis(Vector3.BACK, pointer), at + Vector3(0, 0, 0.0035 + wide * 0.8))
	_kit.box("white", mark * Vector3(0, wide * 0.45, 0), Vector3(0.0022, wide * 0.7, 0.001), mark.basis)


func _handle(place: Transform3D, at: Vector3, tall: float) -> void:
	var h := tall * 0.5
	_kit.hose("bright", PackedVector3Array([place * (at + Vector3(0, -h, 0)), place * (at + Vector3(0, -h, 0.026)), place * (at + Vector3(0, -h + 0.008, 0.034)), place * (at + Vector3(0, h - 0.008, 0.034)),
		place * (at + Vector3(0, h, 0.026)), place * (at + Vector3(0, h, 0))]), 0.0048, 8)


func _plate(place: Transform3D, at: Vector3, wide: float, tall: float, text := "", key := "gray") -> void:
	_kit.box(key, place * at, Vector3(wide, tall, 0.0016), place.basis)
	if text != "":
		_words(text, place * Transform3D(Basis.IDENTITY, at + Vector3(0, 0, 0.0016)), minf(tall * 0.30, 0.009), Color(0.05, 0.05, 0.05))


func _dial(place: Transform3D, at: Vector3, wide: float, still: float) -> void:
	_kit.tube("dull", place * at, place * (at + Vector3(0, 0, 0.006)), wide * 1.16, wide * 1.10, 28)
	_hull._add_gauge("", place * (at + Vector3(0, 0, 0.0070)), wide, place.basis, still)


## One of the tuning units that slide in and out of the transmitter.
func _tuning_unit(place: Transform3D, size: Vector3, number: int) -> void:
	_box_with_screws("panel", place, size)
	var f := size.z * 0.5
	for x: float in [-0.43, 0.43]:
		_handle(place, Vector3(x * size.x, -0.004, f), size.y * 0.66)
	_knob(place, Vector3(size.x * 0.20, size.y * 0.05, f), 0.024, number * 1.7)
	_knob(place, Vector3(-size.x * 0.29, size.y * 0.20, f), 0.012, number * 0.9)
	_plate(place, Vector3(-size.x * 0.03, -size.y * 0.10, f + 0.001), size.x * 0.17, size.y * 0.50, "", "white")
	for i in 6:
		_kit.box("dull", place * Vector3(-size.x * 0.03, -size.y * 0.27 + i * size.y * 0.066, f + 0.0022), Vector3(size.x * 0.14, 0.0010, 0.0006), place.basis)
	_plate(place, Vector3(-size.x * 0.03, size.y * 0.32, f + 0.001), size.x * 0.15, size.y * 0.15, "TU-%d-B" % (5 + number))
	_kit.tube("bright", place * Vector3(-size.x * 0.29, -size.y * 0.22, f), place * Vector3(-size.x * 0.29, -size.y * 0.22, f + 0.014), 0.005, -1.0, 8)


## The big transmitter: louvres above, two meters and a row of knobs below.
func _transmitter(place: Transform3D, size: Vector3) -> void:
	_box_with_screws("panel", place, size)
	var f := size.z * 0.5
	_case("black", place * Transform3D(Basis.IDENTITY, Vector3(-size.x * 0.09, size.y * 0.23, f)), Vector3(size.x * 0.74, size.y * 0.42, 0.012), 0.005)
	for i in 6:
		var y := size.y * (0.08 + i * 0.060)
		_kit.pill("panel", place * Vector3(-size.x * 0.41, y, f + 0.006), place * Vector3(size.x * 0.23, y, f + 0.006), 0.0062)
	_plate(place, Vector3(-size.x * 0.09, size.y * 0.23, f + 0.0135), 0.07, 0.036, "RADIO\nTRANSMITTER")
	_knob(place, Vector3(size.x * 0.39, size.y * 0.32, f), 0.020, 0.5)
	_knob(place, Vector3(size.x * 0.39, size.y * 0.13, f), 0.026, -0.8)
	_kit.box("steel", place * Vector3(0, -size.y * 0.02, f + 0.001), Vector3(size.x * 0.98, 0.005, 0.004), place.basis)
	for x: float in [-0.18, 0.02]:
		_dial(place, Vector3(x * size.x, -size.y * 0.13, f), 0.036, 0.35 if x < 0.0 else 0.6)
	for x: float in [-0.40, -0.30, 0.16, 0.26]:
		_kit.tube("bright", place * Vector3(x * size.x, -size.y * 0.12, f), place * Vector3(x * size.x, -size.y * 0.105, f + 0.018), 0.0042, -1.0, 8)
	_plate(place, Vector3(size.x * 0.39, -size.y * 0.12, f + 0.001), 0.060, 0.034, "TUNE\nOPERATE")
	_kit.box("steel", place * Vector3(0, -size.y * 0.23, f + 0.001), Vector3(size.x * 0.98, 0.005, 0.004), place.basis)
	for i in 4:
		_knob(place, Vector3(size.x * (-0.36 + i * 0.24), -size.y * 0.36, f), 0.028 if i % 2 else 0.021, i * 1.3 - 1.0)
		_plate(place, Vector3(size.x * (-0.24 + i * 0.24), -size.y * 0.30, f + 0.001), 0.034, 0.018, "")


## The long range receiver on the table.
func _receiver(place: Transform3D, size: Vector3) -> void:
	_box_with_screws("panel", place, size)
	var f := size.z * 0.5
	_kit.tube("dull", place * Vector3(-size.x * 0.14, size.y * 0.16, f), place * Vector3(-size.x * 0.14, size.y * 0.16, f + 0.010), 0.066, 0.062, 36)
	_hull._add_gauge("", place * Vector3(-size.x * 0.14, size.y * 0.16, f + 0.0112), 0.056, place.basis, 0.55)
	_knob(place, Vector3(-size.x * 0.14, -size.y * 0.26, f), 0.026, 0.4)
	for k: Array in [[-0.38, 0.28, 0.011], [-0.38, -0.02, 0.011], [-0.38, -0.30, 0.014], [0.09, -0.30, 0.013], [0.22, 0.32, 0.012]]:
		_knob(place, Vector3(size.x * k[0], size.y * k[1], f), k[2], k[0] * 9.0)
	_plate(place, Vector3(size.x * 0.27, size.y * 0.04, f + 0.001), size.x * 0.34, size.y * 0.24, "RADIO RECEIVER\nBC-348\nSIGNAL CORPS")
	for x: float in [0.17, 0.27, 0.37]:
		_kit.tube("bright", place * Vector3(x * size.x, -size.y * 0.32, f), place * Vector3(x * size.x, -size.y * 0.32, f + 0.010), 0.0065, -1.0, 12)


## A small bare metal receiver with one big dial, as they stand in rows on the shelves.
func _command_set(place: Transform3D, size: Vector3, still: float) -> void:
	_box_with_screws("gray", place, size)
	var f := size.z * 0.5
	_kit.tube("black", place * Vector3(0, -size.y * 0.14, f), place * Vector3(0, -size.y * 0.14, f + 0.010), size.x * 0.31, size.x * 0.29, 32)
	_dial(place, Vector3(0, -size.y * 0.14, f + 0.010), size.x * 0.19, still)
	_kit.box("black", place * Vector3(0, size.y * 0.29, f + 0.0010), Vector3(size.x * 0.52, size.y * 0.14, 0.002), place.basis)
	for x: float in [-0.36, 0.36]:
		_screw("bright", place * Vector3(x * size.x, size.y * 0.30, f), place.basis.z, 0.0075)
	for side: float in [-1.0, 1.0]:                 # louvres in its sides
		for i in 5:
			_kit.bar("gray", place * Vector3(side * size.x * 0.502, size.y * (-0.26 + i * 0.13), -size.z * 0.32), place * Vector3(side * size.x * 0.502, size.y * (-0.26 + i * 0.13), size.z * 0.22), 0.010, 0.006, place.basis.x)
	for x: float in [-0.25, 0.25]:
		_kit.tube("loom", place * Vector3(x * size.x, -size.y * 0.1, -size.z * 0.5), place * Vector3(x * size.x, -size.y * 0.1, -size.z * 0.5 - 0.02), 0.009, -1.0, 10)


## A plywood door that folds in the middle, standing open. hinge: at the foot, on the
## jamb. ahead: which way it stands off the wall.
func _folding_door(hinge: Vector3, ahead: Vector3, high: float) -> void:
	const WIDE := 0.385
	const THICK := 0.018
	var side := Vector3.UP.cross(ahead)
	for leaf in 2:
		var splay := 0.07 if leaf else -0.03
		var way := ahead.rotated(Vector3.UP, splay)
		var place := Transform3D(Basis(way, Vector3.UP, way.cross(Vector3.UP)), hinge + side * (leaf * 0.034))
		var line := _outline([0.0, WIDE, 0.0, high, 0.045])
		var rows: Array[PackedVector3Array] = []
		for step: Array in [[0.98, 0.5], [0.0, 0.5], [0.0, -0.5], [0.98, -0.5]]:
			var row := PackedVector3Array()
			for p: Vector2 in line[0]:
				var q := p.lerp(Vector2(WIDE, high) * 0.5, float(step[0]))
				row.append(place * Vector3(q.x, q.y, THICK * float(step[1])))
			rows.append(row)
		_folded(_kit, "ply_up", rows, place.basis.z, 0, true)
		for x: float in [0.006, WIDE - 0.006]:
			_kit.bar("dull", place * Vector3(x, 0.05, 0), place * Vector3(x, high - 0.05, 0), 0.022, 0.013, place.basis.x)
		for y: float in [0.22, high * 0.5, high - 0.22]:
			for x: float in [0.034, WIDE - 0.034]:
				for face: float in [-1.0, 1.0]:
					_kit.box("steel", place * Vector3(x, y, face * (THICK * 0.5 + 0.001)), Vector3(0.050, 0.060, 0.002), place.basis)
			_kit.tube("steel", place * Vector3(-0.004, y - 0.035, 0), place * Vector3(-0.004, y + 0.035, 0), 0.0075, -1.0, 12)
		if leaf == 0:
			for face: float in [-1.0, 1.0]:
				_kit.box("dull", place * Vector3(0.300, high * 0.52, face * (THICK * 0.5 + 0.001)), Vector3(0.060, 0.120, 0.002), place.basis)
				_kit.pill("steel", place * Vector3(0.300, high * 0.53, face * 0.035), place * Vector3(0.215, high * 0.526, face * 0.035), 0.0075)
				_kit.tube("steel", place * Vector3(0.300, high * 0.53, 0), place * Vector3(0.300, high * 0.53, face * 0.036), 0.0075, -1.0, 12)
