class_name Propeller
extends RefCounted
## Propeller blades at rest. While they turn, shaders/propeller.gdshader shows a blur.

## From the hub out: how far along the blade, half its width in parts of its length,
## how thick, and how steeply it is turned.
const BLADE := [[0.060, 0.021, 0.0200, 1.20], [0.110, 0.024, 0.0190, 1.12], [0.200, 0.046, 0.0150, 0.98], [0.340, 0.066, 0.0105, 0.78], [0.500, 0.073, 0.0080, 0.62], [0.680, 0.071, 0.0060, 0.50], [0.840, 0.062, 0.0045, 0.42], [0.925, 0.053, 0.0036, 0.39], [0.930, 0.052, 0.0036, 0.39], [0.965, 0.042, 0.0028, 0.38], [0.990, 0.024, 0.0020, 0.37], [1.000, 0.006, 0.0010, 0.37]]
const SIDES := 14
const YELLOW_FROM := 8

static var _made: Dictionary = {}


## Feathered blades stand edge on to the wind, so a dead engine drags less.
static func blades(count: int, wide: float, feathered: bool) -> ArrayMesh:
	var key := [count, wide, feathered]
	if _made.has(key):
		return _made[key]
	var mesh: ArrayMesh = null
	for paint: Array in [[0, YELLOW_FROM, Color(0.030, 0.030, 0.032), 0.55], [YELLOW_FROM, BLADE.size() - 1, Color(0.80, 0.58, 0.08), 0.5]]:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for n in count:
			_blade(st, Basis(Vector3.BACK, n * TAU / count), wide * 0.5, paint[0], paint[1], 0.62 if feathered else 0.0)
		st.index()
		st.generate_normals()
		st.set_material(Materials.painted(paint[2], 0.0, 0.1, paint[3]))
		mesh = st.commit(mesh)
	_made[key] = mesh
	return mesh


static func _blade(st: SurfaceTool, turn: Basis, long: float, from: int, to: int, steeper: float) -> void:
	var rows := []
	for i in range(from, to + 1):
		var step: Array = BLADE[i]
		var pitch := Basis(Vector3.UP, minf(float(step[3]) + steeper, 1.62))
		var row := PackedVector3Array()
		for s in SIDES:
			var a := s * TAU / SIDES
			row.append(turn * (pitch * Vector3(cos(a) * step[1] * long, 0, sin(a) * step[2] * long * (1.25 - 0.45 * cos(a))) + Vector3(0, step[0] * long, 0)))
		rows.append(row)
	st.set_smooth_group(0)
	for r in rows.size() - 1:
		for s in SIDES:
			var e := (s + 1) % SIDES
			for p: Vector3 in [rows[r][s], rows[r + 1][s], rows[r + 1][e], rows[r][s], rows[r + 1][e], rows[r][e]]:
				st.set_uv(Vector2(p.x, p.y))
				st.add_vertex(p)
