class_name CrewAvatar
extends Node3D
## Another player's body: a flight suit moved by code, with a rigid head in a
## leather helmet, goggles and oxygen mask.

const ARM_DROP := 0.66      # the model stands with its arms out; this lowers them
const SEAT_LIFT := -0.27

var title := ""

var _body: Node3D
var _bones: Skeleton3D
var _head := Node3D.new()
var _stride := 0.0
var _pace := 0.0


func _ready() -> void:
	_body = Models.make("airman")
	add_child(_body)
	_bones = _body.find_children("*", "Skeleton3D", true, false)[0]
	var neck := BoneAttachment3D.new()
	neck.bone_name = "head"
	_bones.add_child(neck)
	neck.add_child(_head)
	_head.add_child(Models.make("airman_head"))
	_add_hose()

	var label := Label3D.new()
	label.text = title
	label.font_size = 28
	label.pixel_size = 0.0016
	label.modulate = Color(0.92, 0.90, 0.80, 0.75)
	label.outline_size = 6
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position = Vector3(0, 0.42, 0)
	_head.add_child(label)


## The corrugated hose from the mask down to the chest.
func _add_hose() -> void:
	var kit := MeshKit.new()
	kit.material("hose", Materials.painted(Color(0.22, 0.23, 0.19), 0.0, 0.0, 0.85))
	var from := Vector3(0.01, 0.055, -0.145)
	var last := from
	for i in range(1, 25):
		var t := i / 24.0
		var next := from.lerp(Vector3(0.09, -0.20, -0.13), t) + Vector3(0, 0, -0.055 * sin(t * PI))
		kit.tube("hose", last, next, 0.0145 if i % 2 else 0.0115, -1.0, 10)
		last = next
	kit.finish(_head)


func _turn(bone: String, turn: Basis) -> void:
	_bones.set_bone_pose_rotation(_bones.find_bone(bone), turn.get_rotation_quaternion())


func animate(yaw: float, pitch: float, seated: bool, speed: float, delta: float) -> void:
	_pace = lerpf(_pace, clampf(speed / 1.7, 0.0, 1.4), 1.0 - exp(-delta * 9.0))
	_stride += delta * speed * 3.9
	_body.rotation.y = 0.0 if seated else yaw
	_body.position.y = SEAT_LIFT if seated else absf(sin(_stride)) * 0.022 * _pace
	var glance := clampf(wrapf(yaw, -PI, PI), -1.3, 1.3) if seated else 0.0
	_head.rotation = Vector3(clampf(pitch, -0.6, 0.6), glance, 0)
	_turn("trunk", Basis(Vector3.RIGHT, 0.08 if seated else -0.05 * _pace))
	for side: float in [-1.0, 1.0]:
		var key := "l" if side < 0.0 else "r"
		var phase := _stride + (0.0 if side < 0.0 else PI)
		var swing := sin(phase)
		var hip := swing * 0.52 * _pace
		var knee := -maxf(0.0, -cos(phase)) * 0.75 * _pace - 0.05
		var arm := -swing * 0.42 * _pace
		var elbow := 0.22 + 0.2 * _pace
		if seated:
			hip = 1.40
			knee = -1.15
			arm = 0.62
			elbow = 0.78
		_turn("hip_" + key, Basis(Vector3.RIGHT, hip))
		_turn("knee_" + key, Basis(Vector3.RIGHT, knee))
		# Lower the arm first, then swing it. The elbow bends in the lowered pose.
		var lower := Basis(Vector3.BACK, -ARM_DROP * side)
		_turn("shoulder_" + key, Basis(Vector3.RIGHT, arm) * lower)
		_turn("elbow_" + key, lower.inverse() * Basis(Vector3.RIGHT, elbow) * lower)
