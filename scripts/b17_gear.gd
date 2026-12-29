class_name B17Gear
extends Node3D
## The B-17's wheels: one big one under each inner engine and a small one at the
## tail. They swing up into the plane, and like on the real one part of each
## tire stays outside.

const HINGE := Vector3(4.165, -0.60, -5.75)      # of the right leg
const KNEE := Vector3(0.0, -0.93, -0.52)         # where the brace holds the leg
const BRACE := Vector3(0.0, 0.05, 1.00)          # and where it starts
const FOLDS := deg_to_rad(55.0)
const TAIL_HINGE := Vector3(0.0, -0.35, 7.05)
const TAIL_TIRE := 0.30

var _paints := {
	"rim": Materials.painted(Color(0.47, 0.48, 0.47), 0.30, 0.35, 0.52), "alloy": Materials.painted(Color(0.56, 0.57, 0.56), 0.25, 0.45, 0.46),
	"steel": Materials.painted(Color(0.72, 0.73, 0.74), 0.0, 0.95, 0.18), "worn": Materials.painted(Color(0.34, 0.34, 0.34), 0.2, 0.7, 0.42),
	"rubber": Materials.painted(Color(0.045, 0.045, 0.047), 0.0, 0.0, 0.88), "black": Materials.painted(Color(0.035, 0.035, 0.035), 0.0, 0.0, 0.70),
}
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
		_part("b17_gear_leg", leg, side)
		var rods: Array = [hinge]
		for title: String in ["b17_gear_tube", "b17_gear_rod"]:
			var rod := Node3D.new()
			add_child(rod)
			_part(title, rod, side)
			rods.append(rod)
		_braces.append(rods)
	_tail.position = TAIL_HINGE
	add_child(_tail)
	_part("b17_tail_wheel", _tail)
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
		# The two halves of the brace slide into each other.
		var turned := Basis(Quaternion((KNEE - BRACE).normalized(), (to - from).normalized()))
		_braces[i][1].transform = Transform3D(turned, from)
		_braces[i][2].transform = Transform3D(turned, to)
	_tail.rotation.x = -up * 1.05
	_tail.visible = down > 0.02
	_stowed.visible = not _tail.visible


## A piece of ChatGPT's landing gear. The left one is a mirror image.
func _part(title: String, parent: Node3D, side := 1.0) -> void:
	var model := _hull._prop(title, Vector3.ZERO)
	model.reparent(parent, false)
	model.transform = Transform3D(Basis.from_scale(Vector3(side, 1, 1)), Vector3.ZERO)
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		part.layers = Hull.OUTSIDE_LAYER
		var look := part.mesh.surface_get_material(0).resource_name.trim_prefix("prop_")
		if _paints.has(look):
			part.material_override = _paints[look]


func _build(parent: Node3D, build_them: Callable) -> void:
	var kit := MeshKit.new()
	kit.material("tire", _paints.rubber)
	build_them.call(kit)
	kit.finish(parent)
	for part: VisualInstance3D in parent.find_children("*", "VisualInstance3D", true, false):
		part.layers = Hull.OUTSIDE_LAYER


## The lower edge of the tire, below the skin, so that it does not show in the
## crawlway above.
func _tail_stowed(kit: MeshKit) -> void:
	var middle := Vector3(0, -0.53, 7.62)
	var points := PackedVector3Array()
	for i in 17:
		var a := lerpf(-1.0, 1.0, i / 16.0)
		points.append(middle + Vector3(0, -cos(a), sin(a)) * (TAIL_TIRE - 0.11))
	kit.hose("tire", points, 0.105, 24)
