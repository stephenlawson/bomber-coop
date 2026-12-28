class_name CrewAvatar
extends Node3D
## Stand-in airman in sheepskin and an oxygen mask, until real models arrive.

var title := ""

var _body := Node3D.new()
var _head := Node3D.new()
var _limbs: Dictionary = {}
var _stride := 0.0
var _pace := 0.0


func _ready() -> void:
	add_child(_body)
	var jacket := Materials.painted(Color(0.37, 0.255, 0.175), 0.0, 0.0, 0.60)
	var fleece := Materials.painted(Color(0.70, 0.63, 0.50), 0.0, 0.0, 0.98)
	var cloth := Materials.painted(Color(0.42, 0.405, 0.30), 0.0, 0.0, 0.92)
	var dark := Materials.painted(Color(0.13, 0.13, 0.13), 0.0, 0.0, 0.55)
	var skin := Materials.painted(Color(0.72, 0.55, 0.45), 0.0, 0.0, 0.65)
	var strap := Materials.painted(Color(0.66, 0.61, 0.48), 0.0, 0.0, 0.9)

	var trunk := _part(_body, Vector3(0, 0.92, 0))
	trunk.name = "Trunk"
	_limbs["trunk"] = trunk
	_shape(trunk, "ball", Vector3(0, 0.04, 0), Vector3(0.36, 0.30, 0.27), cloth)
	_shape(trunk, "ball", Vector3(0, 0.27, 0.005), Vector3(0.41, 0.52, 0.29), jacket)
	_shape(trunk, "ball", Vector3(0, 0.42, 0.0), Vector3(0.47, 0.26, 0.27), jacket)
	_shape(trunk, "ball", Vector3(0, 0.055, 0), Vector3(0.39, 0.09, 0.29), fleece)
	_shape(trunk, "ball", Vector3(0, 0.535, 0.02), Vector3(0.24, 0.11, 0.22), fleece)
	for x: float in [-0.10, 0.10]:
		_shape(trunk, "box", Vector3(x, 0.27, -0.145), Vector3(0.036, 0.44, 0.012), strap)
	_shape(trunk, "box", Vector3(0, 0.23, -0.155), Vector3(0.24, 0.036, 0.012), strap)

	for side: float in [-1.0, 1.0]:
		var key := "l" if side < 0.0 else "r"
		var shoulder := _part(trunk, Vector3(0.215 * side, 0.45, 0))
		_shape(shoulder, "limb", Vector3(0, -0.14, 0), Vector3(0.068, 0.36, 0), jacket)
		var elbow := _part(shoulder, Vector3(0, -0.29, 0))
		_shape(elbow, "limb", Vector3(0, -0.12, 0), Vector3(0.056, 0.32, 0), jacket)
		_shape(elbow, "ball", Vector3(0, -0.235, 0), Vector3(0.125, 0.06, 0.125), fleece)
		_shape(elbow, "ball", Vector3(0, -0.305, 0), Vector3(0.085, 0.13, 0.10), dark)
		var hip := _part(_body, Vector3(0.10 * side, 0.90, 0))
		_shape(hip, "limb", Vector3(0, -0.20, 0), Vector3(0.086, 0.50, 0), cloth)
		var knee := _part(hip, Vector3(0, -0.42, 0))
		_shape(knee, "limb", Vector3(0, -0.17, 0), Vector3(0.066, 0.44, 0), cloth)
		_shape(knee, "ball", Vector3(0, -0.33, 0), Vector3(0.155, 0.17, 0.165), fleece)
		_shape(knee, "ball", Vector3(0, -0.435, -0.055), Vector3(0.115, 0.10, 0.29), dark)
		_limbs["shoulder_" + key] = shoulder
		_limbs["elbow_" + key] = elbow
		_limbs["hip_" + key] = hip
		_limbs["knee_" + key] = knee

	_head.position = Vector3(0, 0.62, 0)
	trunk.add_child(_head)
	_shape(_head, "limb", Vector3(0, -0.03, 0.01), Vector3(0.056, 0.17, 0), skin)
	_shape(_head, "ball", Vector3(0, 0.095, -0.012), Vector3(0.165, 0.225, 0.195), skin)
	_shape(_head, "ball", Vector3(0, 0.115, 0.012), Vector3(0.195, 0.235, 0.215), jacket)
	for side: float in [-1.0, 1.0]:
		_shape(_head, "ball", Vector3(0.094 * side, 0.085, 0.012), Vector3(0.045, 0.092, 0.080), dark)
		_shape(_head, "ball", Vector3(0.037 * side, 0.118, -0.096), Vector3(0.072, 0.058, 0.040), dark)
	_shape(_head, "ball", Vector3(0, 0.040, -0.108), Vector3(0.092, 0.105, 0.085), dark)
	_shape(_head, "limb", Vector3(0, -0.045, -0.135), Vector3(0.017, 0.17, 0), dark)

	var label := Label3D.new()
	label.text = title
	label.font_size = 28
	label.pixel_size = 0.0016
	label.modulate = Color(0.92, 0.90, 0.80, 0.75)
	label.outline_size = 6
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position = Vector3(0, 0.30, 0)
	_head.add_child(label)


func _part(parent: Node3D, at: Vector3) -> Node3D:
	var node := Node3D.new()
	node.position = at
	parent.add_child(node)
	return node


func _shape(parent: Node3D, form: String, at: Vector3, size: Vector3, mat: Material) -> void:
	var node := MeshInstance3D.new()
	match form:
		"ball":
			var m := SphereMesh.new()
			m.radius = 0.5
			m.height = 1.0
			m.radial_segments = 28
			m.rings = 16
			node.mesh = m
			node.scale = size
		"limb":
			var m := CapsuleMesh.new()
			m.radius = size.x
			m.height = size.y
			m.radial_segments = 20
			node.mesh = m
		"box":
			var m := BoxMesh.new()
			m.size = size
			node.mesh = m
	node.position = at
	node.material_override = mat
	parent.add_child(node)


func animate(yaw: float, pitch: float, seated: bool, speed: float, delta: float) -> void:
	_pace = lerpf(_pace, clampf(speed / 1.7, 0.0, 1.4), 1.0 - exp(-delta * 9.0))
	_stride += delta * speed * 3.9
	_body.rotation.y = 0.0 if seated else yaw
	_head.rotation = Vector3(clampf(pitch, -0.8, 0.7), yaw if seated else 0.0, 0)
	_head.rotation.y = clampf(_head.rotation.y, -1.3, 1.3)
	_body.position.y = -0.40 if seated else absf(sin(_stride)) * 0.022 * _pace
	for key: String in ["l", "r"]:
		var swing := sin(_stride + (0.0 if key == "l" else PI))
		var hip: Node3D = _limbs["hip_" + key]
		var knee: Node3D = _limbs["knee_" + key]
		var shoulder: Node3D = _limbs["shoulder_" + key]
		var elbow: Node3D = _limbs["elbow_" + key]
		if seated:
			hip.rotation.x = 1.42
			knee.rotation.x = -1.25
			shoulder.rotation = Vector3(0.75, 0.0, 0.0)
			elbow.rotation.x = 0.75
		else:
			hip.rotation.x = swing * 0.52 * _pace
			knee.rotation.x = -maxf(0.0, -cos(_stride + (0.0 if key == "l" else PI))) * 0.75 * _pace - 0.05
			shoulder.rotation = Vector3(-swing * 0.42 * _pace, 0, 0.07 * (-1.0 if key == "l" else 1.0))
			elbow.rotation.x = 0.28 + 0.2 * _pace
	(_limbs["trunk"] as Node3D).rotation.x = -0.05 * _pace
