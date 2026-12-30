class_name B29Shapes
extends B17Shapes
## What the rooms of the B-29 share: its paints, padded panels, bundles of white
## wire, round doors, black panels and the drums of the turrets.

const FLOOR := HullB29.FLOOR
const AFT := HullB29.AFT


func _use_paints() -> void:
	super()
	if not _paints.has("leaf"):
		_paints.merge({
			"leaf": Materials.painted(Color(0.375, 0.415, 0.275), 0.10, 0.10, 0.58), "leaf_wall": Materials.painted(Color(0.36, 0.40, 0.265), 0.08, 0.10, 0.60, true),
			"deep": Materials.painted(Color(0.105, 0.190, 0.165), 0.025, 0.12, 0.48),
			"primer": Materials.painted(Color(0.42, 0.435, 0.235), 0.10, 0.10, 0.55), "armor": Materials.painted(Color(0.29, 0.295, 0.195), 0.06, 0.12, 0.62),
			"cloth_wall": _quilt(Color(0.345, 0.385, 0.275)), "tape": Materials.painted(Color(0.245, 0.275, 0.19), 0.0, 0.0, 0.92),
			"khaki": Materials.painted(Color(0.40, 0.385, 0.275), 0.0, 0.0, 0.90), "wire": Materials.painted(Color(0.70, 0.69, 0.62), 0.0, 0.0, 0.62),
			"rust": Materials.painted(Color(0.315, 0.205, 0.145), 0.08, 0.10, 0.66), "zinc": Materials.painted(Color(0.56, 0.565, 0.55), 0.0, 0.65, 0.40),
			"tag": Materials.painted(Color(0.43, 0.070, 0.050), 0.0, 0.0, 0.75), "orange": Materials.painted(Color(0.47, 0.215, 0.095), 0.14, 0.05, 0.64),
			"deck": Materials.painted(Color(0.315, 0.325, 0.31), 0.16, 0.10, 0.72), "drum": Materials.painted(Color(0.43, 0.46, 0.38), 0.14, 0.30, 0.52),
			"pane": _pane(), "scope": _hull._glow(Color(0.10, 0.42, 0.16), 0.30), "trace": _hull._glow(Color(0.35, 0.95, 0.40), 0.9),
		})
	for key: String in _paints:
		_kit.material(key, _paints[key])
	for key: String in ["leaf", "drum", "zinc", "deep"]:
		_rivets["rivets_" + key] = []


static func _quilt(color: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/quilt.gdshader")
	m.set_shader_parameter("paint", color)
	m.set_shader_parameter("grime", Materials.noise())
	return m


static func _pane() -> StandardMaterial3D:
	var m := Materials.glass()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.03, 0.045, 0.04, 0.15)
	return m


func _paint(_z: float) -> String:
	return "leaf"


## White wires side by side along the skin, with a black clamp every so often.
## rows: how many lie on top of each other.
func _bundle(from: float, to: float, degrees: float, many: int, inset := 0.030, rows := 2, apart := 0.35) -> void:
	const WIRE := 0.0058
	var a := deg_to_rad(degrees)
	var r := (_hull.skin(from, a) - Vector3(0, _hull.middle(from), from)).length()
	for i in many:
		var line := PackedVector3Array()
		var row := i % rows
		var off := (i / rows - (many / rows - 1) * 0.5) * WIRE * 2.15 / r
		var z := from
		var k := 0
		while z < to + 0.001:
			var loose := 0.0016 * sin(z * 9.0 + i * 2.1)
			line.append(_hull.skin(z, a + off + loose / r, inset + row * WIRE * 1.9 + loose))
			z += 0.10
			k += 1
		_kit.hose("wire", line, WIRE, 6)
	var z := from + 0.12
	while z < to - 0.03:
		_clamp(z, a, inset + (rows - 1) * WIRE * 0.95, many / float(rows) * WIRE * 2.3 + 0.012, rows * WIRE * 1.9 + 0.012)
		z += apart


func _clamp(z: float, a: float, inset: float, wide: float, deep: float) -> void:
	var at := _hull.skin(z, a, inset)
	var into := (_hull.skin(z, a, 0.5) - _hull.skin(z, a)).normalized()
	var turn := Basis(into.cross(Vector3.BACK).normalized(), into, Vector3.BACK).orthonormalized()
	_kit.box("black", at, Vector3(wide, deep, 0.020), turn)
	for side: float in [-1.0, 1.0]:
		_kit.box("black", at + turn.x * side * (wide * 0.5 + 0.007) - into * (inset * 0.5), Vector3(0.016, inset, 0.020), turn)


## A loose bunch of wires through any points, tied with cord.
func _loom(points: Array[Vector3], many := 5, thick := 0.0056, key := "wire") -> void:
	var line := _curve(points, maxi(points.size() * 7, 16))
	for i in many:
		var a := i * TAU / many
		var strand := PackedVector3Array()
		for k in line.size():
			var along := (line[mini(k + 1, line.size() - 1)] - line[maxi(k - 1, 0)]).normalized()
			var side := MeshKit.aim(along)
			var twist := a + k * 0.09
			strand.append(line[k] + (side.x * cos(twist) + side.z * sin(twist)) * thick * (1.0 if many < 4 else many * 0.30))
		_kit.hose(key, strand, thick, 6)
	for k in range(3, line.size() - 2, 6):
		var along := (line[k + 1] - line[k]).normalized() * 0.006
		_kit.tube("black", line[k] - along, line[k] + along, thick * (1.0 if many < 4 else many * 0.30) + thick * 1.25, -1.0, 12)


## The round lid of a door in a pressure wall: a dished plate with a pressed rim, a
## window you can look through, a wheel to lock it and claws round its edge. It is
## drawn round the origin, dished towards +z, with the room on the -z side.
func _lid(kit: MeshKit, wide: float, window: float) -> void:
	var own := _kit
	_kit = kit
	var turn := Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO)       # y of the lathe runs to +z
	for face: Array in [["armor", 0.0], ["leaf", 0.007]]:
		var key: String = face[0]
		var profile: Array[PackedVector3Array] = []
		for i in 15:
			var t := i / 14.0
			var r := lerpf(window, wide, t)
			var deep := 0.075 * (1.0 - pow(r / wide, 2.2)) + float(face[1])
			var row := PackedVector3Array()
			for k in 64:
				row.append(Vector3(cos(k * TAU / 64.0) * r, sin(k * TAU / 64.0) * r, deep))
			profile.append(row)
		_folded_soft(kit, key, profile, Vector3(0, 0, -1.0 if face[1] == 0.0 else 1.0))
	_lathe(kit, "armor", [Vector2(wide - 0.022, -0.004), Vector2(wide - 0.018, -0.016), Vector2(wide + 0.004, -0.018), Vector2(wide + 0.012, -0.010), Vector2(wide + 0.012, 0.014), Vector2(wide - 0.018, 0.014)], turn, 72)
	# The window: a bolted ring on both sides, with glass between them.
	_lathe(kit, "steel", [Vector2(window - 0.006, 0.050), Vector2(window - 0.006, 0.042), Vector2(window + 0.024, 0.042), Vector2(window + 0.028, 0.048), Vector2(window + 0.028, 0.090), Vector2(window - 0.006, 0.090)], turn, 48)
	kit.tube("pane", Vector3(0, 0, 0.066), Vector3(0, 0, 0.070), window, -1.0, 48)
	for i in 10:
		var a := i * TAU / 10.0
		_screw("zinc", Vector3(cos(a) * (window + 0.013), sin(a) * (window + 0.013), 0.042), Vector3.FORWARD, 0.0060)
	for i in 44:
		var a := i * TAU / 44.0
		_rivet(kit, "zinc", Vector3(cos(a), sin(a), 0) * (wide - 0.004) + Vector3(0, 0, -0.018), Vector3.FORWARD, 0.0052)
	# The wheel, off to the side of the window, and the rods it moves.
	var hub := Vector3(0, -(window + wide) * 0.5 - 0.02, 0.012)
	kit.tube("steel", hub + Vector3(0, 0, 0.02), hub - Vector3(0, 0, 0.050), 0.016, -1.0, 16)
	var rim := PackedVector3Array()
	for i in 28:
		rim.append(hub + Vector3(cos(i * TAU / 28.0) * 0.062, sin(i * TAU / 28.0) * 0.062, -0.046))
	kit.hose("tag", rim, 0.0075, 10, true)
	for i in 3:
		var a := i * TAU / 3.0 + 0.5
		kit.tube("steel", hub - Vector3(0, 0, 0.046), hub + Vector3(cos(a) * 0.060, sin(a) * 0.060, -0.046), 0.0055, -1.0, 8)
	for a: float in [0.0, 0.85, -0.85, 2.15, -2.15]:
		var out := Vector3(cos(a), sin(a), 0)
		kit.bar("steel", out * (wide - 0.075) - Vector3(0, 0, 0.004), out * (wide + 0.018) - Vector3(0, 0, 0.026), 0.030, 0.012, Vector3.FORWARD)
		kit.box("steel", out * (wide - 0.085) - Vector3(0, 0, 0.004), Vector3(0.052, 0.034, 0.026), Basis(Vector3.BACK, a))
	_kit = own


## Strips between rings of points, smooth both ways. up: which way it faces.
func _folded_soft(kit: MeshKit, key: String, rows: Array[PackedVector3Array], up: Vector3) -> void:
	var many := rows[0].size()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var flip := (rows[0][1] - rows[0][0]).cross(rows[1][0] - rows[0][0]).dot(up) < 0.0
	for r in rows.size():
		for i in many:
			var across := rows[r][(i + 1) % many] - rows[r][posmod(i - 1, many)]
			var n := across.cross(rows[mini(r + 1, rows.size() - 1)][i] - rows[maxi(r - 1, 0)][i]).normalized()
			st.set_normal(-n if flip else n)
			st.set_uv(Vector2.ZERO)
			st.add_vertex(rows[r][i])
	for r in rows.size() - 1:
		for i in many:
			var a := r * many + i
			var b := r * many + (i + 1) % many
			for v: int in ([a, b, a + many, b, b + many, a + many] if flip else [a, a + many, b, b, a + many, b + many]):
				st.add_index(v)
	kit.add(key, st.commit(), Transform3D.IDENTITY)


## The same for a sheet that does not close on itself.
func _folded_open(kit: MeshKit, key: String, rows: Array[PackedVector3Array], up: Vector3) -> void:
	var many := rows[0].size()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var flip := (rows[0][1] - rows[0][0]).cross(rows[1][0] - rows[0][0]).dot(up) < 0.0
	for r in rows.size():
		for i in many:
			var across := rows[r][mini(i + 1, many - 1)] - rows[r][maxi(i - 1, 0)]
			var n := across.cross(rows[mini(r + 1, rows.size() - 1)][i] - rows[maxi(r - 1, 0)][i]).normalized()
			st.set_normal(-n if flip else n)
			st.set_uv(Vector2.ZERO)
			st.add_vertex(rows[r][i])
	for r in rows.size() - 1:
		for i in many - 1:
			var a := r * many + i
			for v: int in ([a, a + 1, a + many, a + 1, a + many + 1, a + many] if flip else [a, a + many, a + 1, a + 1, a + many, a + many + 1]):
				st.add_index(v)
	kit.add(key, st.commit(), Transform3D.IDENTITY)


## The works of a gun turret, hanging from the roof (or standing up from the floor).
## at: the middle of its flange, down: which way it reaches into the room.
func _drum(at: Vector3, down: Vector3, wide: float, deep: float) -> void:
	var place := Transform3D(MeshKit.aim(down), at)
	_lathe(_kit, "drum", [Vector2(wide + 0.05, -0.05), Vector2(wide + 0.05, 0.012), Vector2(wide + 0.044, 0.018), Vector2(wide + 0.006, 0.019), Vector2(wide, 0.025), Vector2(wide, deep - 0.030),
		Vector2(wide - 0.008, deep - 0.012), Vector2(wide - 0.030, deep), Vector2(wide * 0.62, deep + 0.010), Vector2(wide * 0.60, deep + 0.026), Vector2(wide * 0.30, deep + 0.030), Vector2(0.0, deep + 0.030)], place, 72)
	for i in 48:
		var a := i * TAU / 48.0
		var out := Vector3(cos(a), 0, sin(a))
		_rivet(_kit, "rivets_drum", place * (out * (wide + 0.026) + Vector3(0, 0.019, 0)), down, 0.0070)
		if i % 2 == 0:
			_rivet(_kit, "rivets_drum", place * (out * (wide * 0.66) + Vector3(0, deep + 0.009, 0)), down, 0.0060)
	for i in 6:                 # the latches that hold its cover
		var a := i * TAU / 6.0 + 0.3
		var out := Vector3(cos(a), 0, sin(a))
		var side := Basis(place.basis * out.cross(Vector3.UP), place.basis.y, place.basis * out).orthonormalized()
		_kit.box("steel", place * (out * (wide + 0.006) + Vector3(0, deep * 0.55, 0)), Vector3(0.034, 0.055, 0.014), side)
		_kit.tube("zinc", place * (out * (wide + 0.014) + Vector3(0, deep * 0.55 - 0.02, 0)), place * (out * (wide + 0.014) + Vector3(0, deep * 0.55 + 0.02, 0)), 0.006, -1.0, 8)
	# A motor and a junction box under it.
	var low := deep + 0.028
	_kit.pill("black", place * Vector3(-wide * 0.16, low + 0.020, wide * 0.10), place * Vector3(wide * 0.16, low + 0.020, wide * 0.10), 0.030)
	_kit.box("panel", place * Vector3(0, low + 0.010, -wide * 0.17), Vector3(wide * 0.30, 0.030, wide * 0.18), place.basis)


## A black panel full of dials, switches and knobs. rows: for each row its height and
## what stands in it: "D" dial, "d" small dial, "s" switch, "k" knob, "l" lamp, "r" red switch, " " nothing.
func _panel(place: Transform3D, size: Vector2, rows: Array, key := "panel", live := {}) -> void:
	_case(key, place * Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.010)), Vector3(size.x, size.y, 0.020), 0.006)
	for x: float in [-1.0, 1.0]:
		for y: float in [-1.0, 1.0]:
			_screw("zinc", place * Vector3(x * (size.x * 0.5 - 0.012), y * (size.y * 0.5 - 0.012), 0), place.basis.z, 0.0055)
	for r in rows.size():
		var what: String = rows[r][1]
		var y: float = rows[r][0]
		for i in what.length():
			var at := Vector3((-0.5 + (i + 0.5) / what.length()) * (size.x - 0.024), y, 0.0)
			var seed_ := fposmod(sin(r * 12.9 + i * 78.2) * 43758.5, 1.0)
			match what[i]:
				"D", "d":
					var wide := minf(0.037 if what[i] == "D" else 0.024, size.x / what.length() * 0.43)
					_kit.tube("dull", place * at, place * (at + Vector3(0, 0, 0.005)), wide * 1.15, wide * 1.09, 24)
					_hull._add_gauge(live.get("%d,%d" % [r, i], ""), place * (at + Vector3(0, 0, 0.0060)), wide, place.basis, 0.20 + seed_ * 0.55)
				"s", "r":
					_kit.tube("zinc", place * at, place * (at + Vector3(0, 0, 0.005)), 0.0062, -1.0, 10)
					_kit.tube("tag" if what[i] == "r" else "zinc", place * (at + Vector3(0, 0, 0.004)), place * (at + Vector3(0, 0.010 if seed_ > 0.35 else -0.010, 0.021)), 0.0030, 0.0042, 8)
					_kit.box("white", place * (at + Vector3(0, -0.016, 0.0006)), Vector3(0.016, 0.0040, 0.001), place.basis)
				"k":
					_knob(place, at, 0.0125, seed_ * 5.0)
				"l":
					_kit.tube("zinc", place * at, place * (at + Vector3(0, 0, 0.006)), 0.0085, -1.0, 14)
					_kit.ball("lens" if seed_ > 0.7 else "tag", place * (at + Vector3(0, 0, 0.006)), Vector3.ONE * 0.012)


## A crew chair: a frame of black tube, a square khaki seat and back, arm rests and a belt.
func _crew_chair(foot: Vector3, yaw: float, high := 0.44, arms := true) -> void:
	var place := Transform3D(Basis(Vector3.UP, yaw), foot)
	const W := 0.215
	for x: float in [-W, W]:
		# One bent tube: front leg, side of the seat, back.
		_kit.hose("black", _placed(place, _curve([Vector3(x, 0.0, -0.20), Vector3(x, high - 0.09, -0.21), Vector3(x, high - 0.045, -0.17), Vector3(x, high - 0.04, 0.10), Vector3(x, high + 0.02, 0.205), Vector3(x, high + 0.30, 0.255), Vector3(x * 0.94, high + 0.66, 0.290)], 40)), 0.013, 10)
		_kit.tube("black", place * Vector3(x, 0.0, 0.22), place * Vector3(x, high - 0.04, 0.12), 0.013, -1.0, 10)
		_kit.tube("black", place * Vector3(x, 0.014, -0.25), place * Vector3(x, 0.014, 0.28), 0.013, -1.0, 10)
		if arms:
			_kit.tube("black", place * Vector3(x, high - 0.04, -0.06), place * Vector3(x * 1.13, high + 0.195, -0.08), 0.010, -1.0, 10)
			_kit.tube("black", place * Vector3(x * 1.13, high + 0.19, -0.11), place * Vector3(x * 1.05, high + 0.215, 0.235), 0.010, -1.0, 10)
			_pad("khaki", place * Transform3D(Basis.IDENTITY, Vector3(x * 1.11, high + 0.218, 0.05)), Vector3(0.030, 0.018, 0.140), 3.0)
	for bar: Array in [[0.014, -0.18], [0.014, 0.22], [high - 0.042, -0.16], [high - 0.042, 0.08]]:
		_kit.tube("black", place * Vector3(-W, bar[0], bar[1]), place * Vector3(W, bar[0], bar[1]), 0.011, -1.0, 10)
	_kit.tube("black", place * Vector3(-W * 0.94, high + 0.66, 0.290), place * Vector3(W * 0.94, high + 0.66, 0.290), 0.013, -1.0, 10)
	_kit.box("armor", place * Vector3(0, high - 0.026, -0.03), Vector3(W * 2.0, 0.012, 0.36), place.basis)
	_pad("khaki", place * Transform3D(Basis.IDENTITY, Vector3(0, high + 0.022, -0.035)), Vector3(0.205, 0.046, 0.200), 4.5)
	var lean := Basis(Vector3.RIGHT, -PI * 0.5 + 0.10)
	_pad("khaki", place * Transform3D(lean, Vector3(0, high + 0.375, 0.225)), Vector3(0.200, 0.040, 0.250), 4.5)
	_kit.box("armor", place * Vector3(0, high + 0.375, 0.262), Vector3(0.40, 0.50, 0.006), place.basis * Basis(Vector3.RIGHT, 0.10))
	# The belt lies across the seat.
	for side: float in [-1.0, 1.0]:
		var strap := _curve([Vector3(side * 0.222, high - 0.02, 0.13), Vector3(side * 0.212, high + 0.066, 0.10), Vector3(side * 0.120, high + 0.079, 0.02), Vector3(side * 0.020, high + 0.077, -0.02 + side * 0.03)], 14)
		for i in strap.size() - 1:
			var along := (strap[i + 1] - strap[i]).normalized()
			_kit.bar("strap", place * (strap[i] - along * 0.002), place * (strap[i + 1] + along * 0.002), 0.040, 0.004, place.basis * (Vector3(side * 0.4, 1, 0) if i > 3 else Vector3(side, 0.2, 0)))
	_kit.box("zinc", place * Vector3(0.0, high + 0.081, -0.02), Vector3(0.050, 0.007, 0.046), place.basis)


func _placed(place: Transform3D, line: PackedVector3Array) -> PackedVector3Array:
	return place * line


## A flat table top with a rounded rim on it, on two legs.
func _shelf_top(key: String, middle: Vector3, size: Vector2) -> void:
	_case(key, Transform3D(Basis.IDENTITY, middle - Vector3(0, 0.011, 0)), Vector3(size.x, 0.022, size.y), 0.008)


## A black box of works with cooling slits, a handle and plugs.
func _black_box(place: Transform3D, size: Vector3, title := "", key := "panel") -> void:
	_box_with_screws(key, place, size)
	var f := size.z * 0.5
	for i in 5:
		_kit.box("hole", place * Vector3(size.x * 0.12, size.y * (0.30 - i * 0.085), f + 0.0006), Vector3(size.x * 0.54, size.y * 0.028, 0.001), place.basis)
	if title != "":
		_plate(place, Vector3(-size.x * 0.28, size.y * 0.24, f + 0.001), size.x * 0.28, size.y * 0.22, title)
	for i in 3:
		_kit.tube("zinc", place * Vector3(size.x * (-0.28 + i * 0.28), -size.y * 0.32, f), place * Vector3(size.x * (-0.28 + i * 0.28), -size.y * 0.32, f + 0.022), 0.012, -1.0, 14)
