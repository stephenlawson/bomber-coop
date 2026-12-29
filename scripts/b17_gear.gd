class_name B17Gear
extends Node3D
## The B-17's wheels: one big one under each inner engine and a small one at the
## tail. They swing up into the plane, and like on the real one part of each
## tire stays outside.

const HINGE := Vector3(4.165, -0.60, -5.75)      # of the right leg
const AXLE := Vector3(0.0, -1.69, -0.95)         # from the hinge
const TIRE := 0.71
const KNEE := Vector3(0.0, -0.93, -0.52)         # where the brace holds the leg
const BRACE := Vector3(0.0, 0.05, 1.00)          # and where it starts
const FOLDS := deg_to_rad(55.0)
const TAIL_HINGE := Vector3(0.0, -0.35, 7.05)
const TAIL_AXLE := Vector3(0.0, -0.60, 0.45)
const TAIL_TIRE := 0.30

var _hull: Hull
var _legs: Array[Node3D] = []
var _braces: Array[Array] = []       # the tube and the rod inside it
var _tail := Node3D.new()
var _stowed := Node3D.new()          # what shows of the tail wheel when it is up


func _init(hull: Hull) -> void:
	_hull = hull


func _ready() -> void:
	for side: float in [-1.0, 1.0]:
		var hinge := HINGE * Vector3(side, 1, 1)
		var leg := Node3D.new()
		leg.position = hinge
		add_child(leg)
		_legs.append(leg)
		_build(leg, _leg.bind(side))
		var rods: Array = [hinge]
		for thick: float in [0.042, 0.028]:
			var rod := MeshInstance3D.new()
			var shape := CylinderMesh.new()
			shape.top_radius = thick
			shape.bottom_radius = thick
			shape.height = 1.0
			rod.mesh = shape
			rod.material_override = _hull._kit.look("alloy" if thick > 0.03 else "steel")
			rod.layers = Hull.OUTSIDE_LAYER
			add_child(rod)
			rods.append(rod)
		_braces.append(rods)
	_tail.position = TAIL_HINGE
	add_child(_tail)
	_build(_tail, _tail_leg)
	add_child(_stowed)
	_build(_stowed, _tail_stowed)
	show_gear(0.0)


## How far down the wheels are, from 0 to 1.
func show_gear(down: float) -> void:
	var up := 1.0 - smoothstep(0.0, 1.0, down)
	for i in _legs.size():
		_legs[i].rotation.x = up * FOLDS
		var from: Vector3 = _braces[i][0] + BRACE
		var to: Vector3 = _legs[i].transform * KNEE
		var way := (to - from).normalized()
		_hull._stretch(_braces[i][1], from, from + way * 1.05)
		_hull._stretch(_braces[i][2], from + way * 0.9, to)
	_tail.rotation.x = -up * 1.05
	_tail.visible = down > 0.02
	_stowed.visible = not _tail.visible


func _build(parent: Node3D, build_them: Callable) -> void:
	var kit := MeshKit.new()
	for key: String in ["steel", "alloy", "rubber"]:
		kit.material(key, _hull._kit.look(key))
	kit.material("grey", Materials.painted(Color(0.47, 0.48, 0.47), 0.30, 0.35, 0.52))
	kit.material("tire", Materials.painted(Color(0.045, 0.045, 0.047), 0.0, 0.0, 0.88))
	kit.material("chrome", Materials.painted(Color(0.72, 0.73, 0.74), 0.0, 0.95, 0.18))
	build_them.call(kit)
	kit.finish(parent)
	for part: VisualInstance3D in parent.find_children("*", "VisualInstance3D", true, false):
		part.layers = Hull.OUTSIDE_LAYER


## A tire with rounded sides, and its hub.
static func _wheel(kit: MeshKit, at: Vector3, size: float, wide: float) -> void:
	var half := wide * 0.5
	var fat := size * 0.40                 # from the rim to the tread
	var rings: Array[PackedVector3Array] = []
	for r in 21:
		var a := lerpf(-1.0, 1.0, r / 20.0) * PI * 0.62
		# Fat and round, a little flatter where it meets the ground.
		var out := size - fat * 0.62 + fat * 0.62 * signf(cos(a)) * pow(absf(cos(a)), 0.62)
		var across := half * signf(sin(a)) * pow(absf(sin(a)), 0.72)
		var ring := PackedVector3Array()
		for i in 64:
			var b := i * TAU / 64.0
			ring.append(at + Vector3(across, cos(b) * out, sin(b) * out))
		rings.append(ring)
	_skin(kit, "tire", rings, at)
	var rim := size - fat * 1.02
	kit.tube("rubber", at - Vector3(half * 0.93, 0, 0), at + Vector3(half * 0.93, 0, 0), rim * 1.02, -1.0, 48)
	for side: float in [-1.0, 1.0]:
		var face := at + Vector3(half * 0.93 * side, 0, 0)
		var out := Vector3(side, 0, 0)
		var edge := PackedVector3Array()
		for i in 48:
			var b := i * TAU / 48.0
			edge.append(face + Vector3(0, cos(b), sin(b)) * rim * 0.95)
		kit.hose("grey", edge, size * 0.028, 8, true)
		kit.tube("grey", face - out * 0.03, face + out * size * 0.022, rim * 0.90, rim * 0.80, 48)
		kit.tube("alloy", face, face + out * size * 0.075, rim * 0.40, rim * 0.33, 32)
		for i in 10:
			var b := i * TAU / 10.0
			var spot := face + Vector3(0, cos(b), sin(b)) * rim * 0.60
			kit.tube("steel", spot, spot + out * size * 0.040, size * 0.024, -1.0, 6)


## Joins rings of points into one smooth skin that faces away from the middle.
static func _skin(kit: MeshKit, key: String, rings: Array[PackedVector3Array], middle: Vector3) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var many := rings[0].size()
	for ring in rings:
		for i in many:
			st.set_uv(Vector2(i * 0.07, 0.0))
			st.add_vertex(ring[i])
	var a := rings[rings.size() / 2]
	var b := rings[rings.size() / 2 + 1]
	var outward := (a[1] - a[0]).cross(b[0] - a[0]).dot(a[0] - middle) < 0.0
	for r in rings.size() - 1:
		for i in many:
			var k := (i + 1) % many
			var p := [r * many + i, r * many + k, (r + 1) * many + k, (r + 1) * many + i]
			for n: int in ([0, 1, 2, 0, 2, 3] if outward else [0, 2, 1, 0, 3, 2]):
				st.add_index(p[n])
	st.generate_normals()
	kit.add(key, st.commit(), Transform3D.IDENTITY)


## One leg with a fork around the tire, measured from the hinge.
func _leg(kit: MeshKit, side: float) -> void:
	var way := AXLE.normalized()
	var ahead := Vector3.RIGHT.cross(way)
	kit.tube("grey", Vector3(-0.42, 0, 0), Vector3(0.42, 0, 0), 0.065, -1.0, 24)
	kit.tube("grey", Vector3.ZERO, way * 0.80, 0.105, 0.098, 32)
	for along: float in [0.10, 0.44, 0.80]:
		kit.tube("grey", way * (along - 0.03), way * (along + 0.03), 0.122, -1.0, 32)
	for x: float in [-0.33, 0.33]:
		kit.tube("grey", Vector3(x, 0, 0), way * 0.46, 0.036, -1.0, 16)
	kit.tube("chrome", way * 0.78, way * 1.08, 0.074, -1.0, 32)
	# The brace takes hold here.
	kit.tube("steel", KNEE - Vector3(0.13, 0, 0), KNEE + Vector3(0.13, 0, 0), 0.040, -1.0, 20)
	var top := way * 1.12
	kit.pill("grey", top - Vector3(0.23, 0, 0), top + Vector3(0.23, 0, 0), 0.075)
	for x: float in [-0.285, 0.285]:
		kit.tube("grey", top + Vector3(x * 0.93, 0, 0), AXLE + Vector3(x, 0, 0), 0.058, 0.046, 24)
		kit.pill("grey", AXLE + Vector3(x * 0.92, 0, 0), AXLE + Vector3(x * 1.12, 0, 0), 0.070)
	kit.tube("steel", AXLE - Vector3(0.34, 0, 0), AXLE + Vector3(0.34, 0, 0), 0.036, -1.0, 20)
	# The links that keep the fork straight.
	var bend := way * 0.93 - ahead * 0.24
	for x: float in [-0.05, 0.05]:
		kit.tube("steel", way * 0.78 - ahead * 0.10 + Vector3(x, 0, 0), bend + Vector3(x * 0.5, 0, 0), 0.016, -1.0, 10)
		kit.tube("steel", top - ahead * 0.07 + Vector3(x, 0, 0), bend + Vector3(x * 0.5, 0, 0), 0.016, -1.0, 10)
	# Brake hose.
	var hose := PackedVector3Array()
	for i in 13:
		var t := i / 12.0
		var x := lerpf(0.10, 0.37, smoothstep(0.45, 0.70, t)) * -side
		hose.append(AXLE * lerpf(0.06, 0.96, t) + ahead * (0.09 + 0.035 * sin(t * 9.0)) + Vector3(x, 0, 0))
	kit.hose("rubber", hose, 0.012, 8)
	_wheel(kit, AXLE, TIRE, 0.42)


func _tail_leg(kit: MeshKit) -> void:
	var top := Vector3(0, -0.25, 0.45)
	kit.tube("grey", Vector3(-0.13, 0, 0), Vector3(0.13, 0, 0), 0.030, -1.0, 16)
	for x: float in [-0.09, 0.09]:
		kit.tube("grey", Vector3(x, 0, 0), top + Vector3(x * 0.6, 0.02, 0), 0.030, -1.0, 16)
	kit.tube("grey", top + Vector3(0, 0.06, 0), top - Vector3(0, 0.05, 0), 0.060, -1.0, 24)
	kit.pill("grey", top - Vector3(0.13, 0.03, 0), top + Vector3(0.13, -0.03, 0), 0.035)
	for x: float in [-0.155, 0.155]:
		kit.tube("grey", top + Vector3(x, -0.03, 0), TAIL_AXLE + Vector3(x, 0, 0), 0.030, 0.026, 16)
	kit.tube("steel", TAIL_AXLE - Vector3(0.18, 0, 0), TAIL_AXLE + Vector3(0.18, 0, 0), 0.020, -1.0, 16)
	_wheel(kit, TAIL_AXLE, TAIL_TIRE, 0.22)


## The lower edge of the tire, below the skin, so that it does not show in the
## crawlway above.
func _tail_stowed(kit: MeshKit) -> void:
	var middle := Vector3(0, -0.53, 7.62)
	var points := PackedVector3Array()
	for i in 17:
		var a := lerpf(-1.0, 1.0, i / 16.0)
		points.append(middle + Vector3(0, -cos(a), sin(a)) * (TAIL_TIRE - 0.11))
	kit.hose("tire", points, 0.105, 24)
