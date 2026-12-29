class_name MeshKit
extends RefCounted
## Collects simple shapes and merges them into one mesh per material.

var _tools: Dictionary = {}
var _materials: Dictionary = {}


func material(key: String, value: Material) -> void:
	_materials[key] = value


func look(key: String) -> Material:
	return _materials.get(key)


func _tool(key: String) -> SurfaceTool:
	if not _tools.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_tools[key] = st
	return _tools[key]


func add(key: String, mesh: Mesh, place: Transform3D) -> void:
	# Shapes with and without shared corners don't mix: the ones without would vanish.
	if mesh is ArrayMesh and (mesh as ArrayMesh).surface_get_array_index_len(0) == 0:
		var st := SurfaceTool.new()
		st.create_from(mesh, 0)
		st.index()
		mesh = st.commit()
	_tool(key).append_from(mesh, 0, place)


func box(key: String, center: Vector3, size: Vector3, turn := Basis.IDENTITY) -> void:
	var m := BoxMesh.new()
	m.size = size
	add(key, m, Transform3D(turn, center))


func tube(key: String, from: Vector3, to: Vector3, radius: float, end_radius := -1.0, sides := 12) -> void:
	var m := CylinderMesh.new()
	m.bottom_radius = radius
	m.top_radius = radius if end_radius < 0.0 else end_radius
	m.height = from.distance_to(to)
	m.radial_segments = sides
	m.rings = 1
	add(key, m, Transform3D(aim((to - from).normalized()), (from + to) * 0.5))


func pill(key: String, from: Vector3, to: Vector3, radius: float) -> void:
	var m := CapsuleMesh.new()
	m.radius = radius
	m.height = from.distance_to(to) + radius * 2.0
	m.radial_segments = 20
	m.rings = 6
	add(key, m, Transform3D(aim((to - from).normalized()), (from + to) * 0.5))


## One smooth pipe through all the points. Closed joins the last to the first.
func hose(key: String, points: PackedVector3Array, radius: float, sides := 12, closed := false) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := points.size()
	var out := Vector3.ZERO
	for i in count + (1 if closed else 0):
		var before := points[posmod(i - 1, count)] if closed else points[maxi(i - 1, 0)]
		var after := points[posmod(i + 1, count)] if closed else points[mini(i + 1, count - 1)]
		var along := (after - before).normalized()
		out = (out - along * out.dot(along)).normalized() if out != Vector3.ZERO else aim(along).x
		var side := along.cross(out)
		for k in sides + 1:
			var a := k * TAU / sides
			var n := out * cos(a) + side * sin(a)
			st.set_normal(n)
			st.set_uv(Vector2(k / float(sides), i * 0.1))
			st.add_vertex(points[i % count] + n * radius)
	var row := sides + 1
	for i in count - (0 if closed else 1):
		for k in sides:
			var p := i * row + k
			for v: int in [p, p + row, p + 1, p + 1, p + row, p + row + 1]:
				st.add_index(v)
	add(key, st.commit(), Transform3D.IDENTITY)


func ball(key: String, center: Vector3, size: Vector3) -> void:
	var m := SphereMesh.new()
	m.radius = 0.5
	m.height = 1.0
	m.radial_segments = 24
	m.rings = 12
	add(key, m, Transform3D(Basis.from_scale(size), center))


## A flat bar from one point to another, with its thickness facing "out".
func bar(key: String, from: Vector3, to: Vector3, width: float, depth: float, out: Vector3) -> void:
	var y := (to - from).normalized()
	var z := (out - y * out.dot(y)).normalized()
	if z.length() < 0.5:
		z = aim(y).z
	var m := BoxMesh.new()
	m.size = Vector3(width, from.distance_to(to), depth)
	add(key, m, Transform3D(Basis(y.cross(z), y, z), (from + to) * 0.5))


static func aim(y: Vector3) -> Basis:
	var side := Vector3.RIGHT if absf(y.dot(Vector3.RIGHT)) < 0.9 else Vector3.FORWARD
	var x := side.cross(y).normalized()
	return Basis(x, y, x.cross(y)).orthonormalized()


func finish(parent: Node3D) -> void:
	for key: String in _tools:
		var st: SurfaceTool = _tools[key]
		var node := MeshInstance3D.new()
		node.name = key
		node.mesh = st.commit()
		node.material_override = _materials.get(key)
		parent.add_child(node)
	_tools.clear()
