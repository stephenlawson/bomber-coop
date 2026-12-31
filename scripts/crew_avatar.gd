class_name CrewAvatar
extends Node3D
## Another player's body: a flight suit moved by code, with a rigid head in a
## leather helmet, goggles and oxygen mask.

const ARM_DROP := 0.66      # the model stands with its arms out; this lowers them
const SEAT_LIFT := -0.27
const LEG := 0.43           # from the hip to the knee, and from there to the foot

## The end of the sleeve on the model, and from the grip in each closed hand.
## tools/prepare_pistol.py prints these.
const CUFF := Vector3(0.5825, 1.0567, 0.1282)
const CUFF_AT := {"grip": Vector3(-0.0073, -0.008, 0.076), "grip_thin": Vector3(-0.0177, -0.008, 0.0771), "grip_thick": Vector3(-0.0023, -0.008, 0.0755)}
const REACH := 0.60         # from the shoulder to a grip

var title := ""
var aiming := false     # hands up on a gunsight
var holding := false    # hands on a gun at the window, which is higher

var cramped := false    # legs stretched out, where the seat is close to the floor
var standing := false   # at a gun, on their feet
var low := false        # on a low seat, feet forward
var tucked := false     # close to the wall, feet back under the seat
var ducked := false     # curled up, taking cover
var _duck := 0.0
var stoop := 0.0        # how far they bend their knees to look along it

var bent := 0.0         # how far they stoop under a low roof
var down := false       # passed out, flat on the back
var lie_at := Vector3.ZERO    # where there is room for that
var lie_turn := Basis.IDENTITY
var dressed := false    # a bandage round the arm

var carrying := false   # a fire extinguisher, in both hands
var burden := false     # or a box of ammunition

var armed := false      # points a pistol where they look
var pistol: Pistol
var _hands: MeshInstance3D
var _both: Mesh
static var _left_only: Mesh

var _closed: Array[Node3D] = []       # their two hands round the grips of a gun
var _post := ""
var missed := 0.0                    # how far a sleeve ends from its hand, for the tests
var elbows := PackedVector3Array([Vector3.ZERO, Vector3.ZERO])

var _bandage: Node3D
var _tool: Node3D
var _boxed := false      # and that is the ammunition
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
	_add_bandage()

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


func _add_bandage() -> void:
	var arm := BoneAttachment3D.new()
	arm.bone_name = "shoulder_l"
	_bones.add_child(arm)
	_bandage = Node3D.new()
	_bandage.visible = false
	arm.add_child(_bandage)
	# Turns of gauze round the sleeve, a pad under them and the tied ends.
	var kit := MeshKit.new()
	kit.material("gauze", Materials.painted(Color(0.70, 0.67, 0.58), 0.0, 0.0, 0.95))
	var down_arm := Vector3(-0.251, -0.241, 0.028).normalized()
	var across := down_arm.cross(Vector3.BACK).normalized()
	var out := across.cross(down_arm)
	for i in 7:
		var points := PackedVector3Array()
		for k in 40:
			var a := k * TAU / 40.0
			var along := 0.205 + i * 0.0125 + 0.007 * sin(a + i * 0.9)
			points.append(down_arm * along + across * (0.014 + cos(a) * 0.066) + out * (0.053 + sin(a) * 0.071))
		kit.hose("gauze", points, 0.0085, 8, true)
	var knot := down_arm * 0.245 + across * -0.056 + out * 0.040
	kit.pill("gauze", knot - down_arm * 0.012, knot + down_arm * 0.012, 0.011)
	kit.hose("gauze", PackedVector3Array([knot, knot + Vector3(-0.012, -0.020, -0.006), knot + Vector3(-0.010, -0.048, -0.004)]), 0.005, 6)
	kit.hose("gauze", PackedVector3Array([knot, knot + Vector3(-0.010, -0.014, 0.014), knot + Vector3(-0.012, -0.036, 0.020)]), 0.005, 6)
	kit.finish(_bandage)


func _turn(bone: String, turn: Basis) -> void:
	_bones.set_bone_pose_rotation(_bones.find_bone(bone), turn.get_rotation_quaternion())


## body: which way the chest points, which differs from the eyes in a seat.
func animate(yaw: float, pitch: float, body: float, seated: bool, crawl: bool, speed: float, delta: float) -> void:
	_pace = lerpf(_pace, clampf(speed / 1.7, 0.0, 1.4), 1.0 - exp(-delta * 9.0))
	_stride += delta * speed * 3.9
	_body.rotation = Vector3(0, body, 0)
	_body.position = Vector3(0, SEAT_LIFT if seated else absf(sin(_stride)) * 0.022 * _pace, 0)
	if cramped and seated:
		_body.position += Basis(Vector3.UP, body) * Vector3(0, 0, 0.20)      # leaning back from the sight
	var glance := clampf(angle_difference(body, yaw), -1.3, 1.3)
	_head.rotation = Vector3(clampf(pitch, -0.6, 0.6), glance, 0)
	if standing:
		_body.position.y = -stoop
	if bent > 0.0 and not crawl and not seated:
		_body.position.y = -bent * 0.72
		_head.rotation.x += 0.45
	if crawl:
		# On elbows and knees: tipped forward, with the head at the eyes.
		_body.rotation = Vector3(-1.32, body, 0)
		_body.position = Vector3(0, 0.16, 0) + Basis(Vector3.UP, body) * Vector3(0, 0, 1.35)
		_head.rotation = Vector3(1.0 + clampf(pitch, -0.6, 0.4), 0, 0)
		_stride += delta * speed * 2.5
	_bandage.visible = dressed
	_duck = move_toward(_duck, 1.0 if ducked and not down and not crawl else 0.0, delta * 3.5)
	if _duck > 0.0:
		_head.rotation = _head.rotation.lerp(Vector3(-0.55, 0, 0), _duck)
		if not seated and not standing:
			_body.position.y = -0.62 * _duck
	_carry(crawl)
	_hold_pistol()
	if down:
		if seated:
			_slump()
		else:
			_lie(crawl)
		return
	var bows := bent > 0.0 and not crawl and not seated
	_turn("trunk", Basis(Vector3.RIGHT, lerpf(0.08 if seated else (-0.72 if bows else -0.05 * _pace), -0.62, _duck)))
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
			if aiming:
				arm = 1.02
				elbow = 0.62
			if low:
				hip = 1.75
				knee = -1.50
			if tucked:
				hip = 1.45
				knee = -2.35
			if cramped:
				hip = 2.38
				knee = -1.16
			if holding:
				arm = 1.22
				elbow = 0.72
		if standing:
			hip = acos(clampf(1.0 - stoop / (LEG * 2.0), 0.0, 1.0)) + 0.08 * side
			knee = -hip * 2.0
			arm = 1.22 if holding else 1.02
			elbow = 0.72 if holding else 0.62
		if bows:
			var knees := acos(clampf(1.0 - bent * 0.72 / (LEG * 2.0), 0.0, 1.0))
			hip = knees + swing * 0.35 * _pace + 0.10 * side
			knee = -knees * 2.0 + swing * 0.20 * _pace
			arm += 0.70
		if _duck > 0.0:
			# Curled up with the hands over the head.
			if not seated and not standing:
				hip = lerpf(hip, acos(clampf(1.0 - 0.62 / (LEG * 2.0), 0.0, 1.0)), _duck)
				knee = lerpf(knee, -2.0 * hip, _duck)
			arm = lerpf(arm, 1.62, _duck)
			elbow = lerpf(elbow, 2.45, _duck)
		if carrying and not crawl and not seated and not standing:
			arm = 0.62 if side < 0.0 else 0.42
			elbow = 1.02 if side < 0.0 else 1.10
			if burden:
				arm = 0.34
				elbow = 0.98
		if armed and side > 0.0 and not crawl:
			# So that the barrel points where the eyes look.
			arm = 1.20 + clampf(pitch, -0.9, 0.9)
			elbow = PI * 0.5 - Pistol.LEAN + clampf(pitch, -0.9, 0.9) - arm
		if crawl:
			hip = 0.55 + swing * 0.5 * _pace
			knee = -1.0
			arm = 1.5 - swing * 0.35 * _pace
			elbow = 0.9
		_turn("hip_" + key, Basis(Vector3.UP, 0.06 * side if cramped and seated else 0.0) * Basis(Vector3.RIGHT, hip))
		_turn("knee_" + key, Basis(Vector3.RIGHT, knee))
		# Lower the arm first, then swing it. The elbow bends in the lowered pose.
		var lower := Basis(Vector3.BACK, -ARM_DROP * side)
		var inward := Basis(Vector3.UP, 0.10 * side) if burden and not crawl else Basis(Vector3.UP, 0.42 * side) if carrying and not crawl or aiming and (seated or standing) else Basis(Vector3.UP, 0.62 * side * _duck)
		if armed and side > 0.0:
			inward = Basis(Vector3.UP, clampf(glance, -0.5, 1.1) - 0.23)
		_turn("shoulder_" + key, inward * Basis(Vector3.RIGHT, arm) * lower)
		_turn("elbow_" + key, lower.inverse() * Basis(Vector3.RIGHT, elbow) * lower)


# --- both hands on a gun -----------------------------------------------------

## Puts the hands round the grips of a gun, wherever it points, and brings the arms
## along. on: from Hull.grips(). To be called after animate() and after the gun moved.
func grasp(on: Dictionary) -> void:
	var holds := not on.is_empty() and not down and _duck <= 0.0 and visible
	if holds and on.post != _post:
		for hand in _closed:
			hand.queue_free()
		_closed.clear()
		_post = on.post
		for side: String in ["l", "r"]:
			var hand := Models.make("%s_%s" % [_post, side])
			add_child(hand)
			hand.top_level = true
			_closed.append(hand)
	for hand in _closed:
		hand.visible = holds
	if _hands == null:
		_hands = _body.find_child("airman_skin", true, false)
	_hands.visible = not holds
	missed = 0.0
	if not holds:
		return
	_lean(on)
	_reach(-1.0, on.left)
	_reach(1.0, on.right)


func _shoulder(side: float) -> Vector3:
	var arm := _bones.find_bone("shoulder_l" if side < 0.0 else "shoulder_r")
	var chest := _bones.get_bone_parent(arm)
	return _bones.global_transform * _bones.get_bone_global_pose(chest) * _bones.get_bone_rest(arm).origin


## Bends forward as far as it takes to get at a grip that is out of reach.
func _lean(on: Dictionary) -> void:
	var trunk := _bones.find_bone("trunk")
	var start := _bones.get_bone_pose_rotation(trunk)
	for i in 14:
		var far := maxf(_shoulder(-1.0).distance_to(on.left.origin), _shoulder(1.0).distance_to(on.right.origin))
		if far < REACH:
			break
		_bones.set_bone_pose_rotation(trunk, start * Quaternion(Vector3.RIGHT, -0.05 * (i + 1)))


## One arm: turns the hand round the grip to where the arm comes from, and finds
## where the elbow goes.
func _reach(side: float, grip: Transform3D) -> void:
	var name_ := "l" if side < 0.0 else "r"
	var mirror := Vector3(side, 1, 1)
	var arm := _bones.find_bone("shoulder_" + name_)
	var fore := _bones.find_bone("elbow_" + name_)
	var elbow_rest := _bones.get_bone_rest(fore).origin
	var upper := elbow_rest
	var lower := CUFF * mirror - _bones.get_bone_global_rest(fore).origin
	var from := _shoulder(side)
	# The elbow hangs down and out to the side.
	var hang := _body.global_basis * Vector3(0.55 * side, -1.0, 0.25)
	var turn := 0.0
	var hand := grip
	var elbow := from
	var wrist := grip.origin
	for i in 3:
		hand = grip * Transform3D(Basis(Vector3.UP, turn), Vector3.ZERO)
		wrist = hand * (CUFF_AT[_post] * mirror)
		var way := wrist - from
		var far := clampf(way.length(), 0.10, upper.length() + lower.length() - 0.002)
		way = way.normalized()
		var along := (far * far + upper.length_squared() - lower.length_squared()) / (2.0 * far)
		var out := (hang - way * hang.dot(way)).normalized()
		elbow = from + way * along + out * sqrt(maxf(upper.length_squared() - along * along, 0.0))
		# A round grip can be held from any side, so the wrist stays nearly straight.
		var back := (elbow - wrist) * grip.basis
		var now := Vector3(-0.469 * side, 0, 0.874)
		turn = clampf(atan2(back.x, back.z) - atan2(now.x, now.z), -1.2, 1.2)
	_closed[0 if side < 0.0 else 1].global_transform = hand
	elbows[0 if side < 0.0 else 1] = elbow
	missed = maxf(missed, (from + (wrist - from).limit_length(upper.length() + lower.length() - 0.002)).distance_to(wrist))
	# From where the bones are at rest to where they must be. The elbow is a hinge.
	var lowered := Basis(Vector3.BACK, -ARM_DROP * side)
	var hinge_rest := lowered.inverse() * Vector3.RIGHT
	var skeleton := _bones.global_basis.orthonormalized().inverse()
	var a := (skeleton * (elbow - from)).normalized()
	var b := (skeleton * (wrist - elbow)).normalized()
	var hinge := a.cross(b)
	hinge = hinge.normalized() if hinge.length() > 0.02 else skeleton * _body.global_basis.x.normalized()
	var first := _frame(a, hinge) * _frame(upper, hinge_rest).inverse()
	var second := _frame(b, hinge) * _frame(lower, hinge_rest).inverse()
	var chest := _bones.get_bone_global_pose(_bones.get_bone_parent(arm)).basis.orthonormalized()
	_bones.set_bone_pose_rotation(arm, (chest.inverse() * first).get_rotation_quaternion())
	_bones.set_bone_pose_rotation(fore, (first.inverse() * second).get_rotation_quaternion())


static func _frame(along: Vector3, hinge: Vector3) -> Basis:
	var x := along.normalized()
	var y := (hinge - x * hinge.dot(x)).normalized()
	return Basis(x, y, x.cross(y))


## The pistol comes with a closed hand of its own, so the open one goes meanwhile.
func _hold_pistol() -> void:
	if pistol == null and not armed:
		return
	if pistol == null:
		var arm := BoneAttachment3D.new()
		arm.bone_name = "elbow_r"
		_bones.add_child(arm)
		pistol = Pistol.new()
		arm.add_child(pistol)
		pistol.transform = Pistol.IN_HAND.translated(-_bones.get_bone_global_rest(_bones.find_bone("elbow_r")).origin)
		_hands = _body.find_child("airman_skin", true, false)
		_both = _hands.mesh
		if _left_only == null and DisplayServer.get_name() != "headless":
			_left_only = _without_right(_both)
	pistol.visible = armed
	var wanted := _left_only if armed else _both
	if wanted and _hands.mesh != wanted:
		_hands.mesh = wanted
		_hands.set_surface_override_material(0, Models.material("airman_skin"))


static func _without_right(whole: Mesh) -> Mesh:
	var parts := whole.surface_get_arrays(0)
	var points: PackedVector3Array = parts[Mesh.ARRAY_VERTEX]
	var index: PackedInt32Array = parts[Mesh.ARRAY_INDEX]
	var keep := PackedInt32Array()
	for i in range(0, index.size(), 3):
		if points[index[i]].x < 0.5:
			keep.append_array(index.slice(i, i + 3))
	parts[Mesh.ARRAY_INDEX] = keep
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, parts)
	return out


## Held upright before the chest, or pushed along the floor ahead.
func _carry(crawl: bool) -> void:
	if carrying and (_tool == null or _boxed != burden):
		if _tool:
			_tool.queue_free()
		_tool = Models.make("ammo_case") if burden else FireShow.extinguisher(true)
		_boxed = burden
		add_child(_tool)
	if _tool == null:
		return
	_tool.visible = carrying and not down
	_tool.rotation.y = _body.rotation.y
	_tool.position = Basis(Vector3.UP, _body.rotation.y) * (Vector3(0.24, 0.20, -0.20) if crawl else Vector3(0.10, 1.02, -0.38))
	if burden:
		_tool.rotation.y += 0.0 if crawl else PI * 0.5
		_tool.position = Basis(Vector3.UP, _body.rotation.y) * (Vector3(0.0, 0.10, -1.05) if crawl else Vector3(0.0, 0.98, -0.40))


## Out cold in the seat: sagging to one side, chin on the chest, arms loose.
func _slump() -> void:
	_head.rotation = Vector3(-0.62, 0.18, -0.34)
	_turn("trunk", Basis(Vector3.BACK, -0.16) * Basis(Vector3.RIGHT, -0.24))
	for side: float in [-1.0, 1.0]:
		var key := "l" if side < 0.0 else "r"
		_turn("hip_" + key, Basis(Vector3.UP, -0.12 * side) * Basis(Vector3.RIGHT, 2.38 if cramped else 1.40))
		_turn("knee_" + key, Basis(Vector3.RIGHT, -2.35 if tucked else -1.16))
		var lower := Basis(Vector3.BACK, -ARM_DROP * side)
		_turn("shoulder_" + key, Basis(Vector3.RIGHT, 0.34 if side < 0.0 else 0.16) * lower)
		_turn("elbow_" + key, lower.inverse() * Basis(Vector3.RIGHT, 0.55 if side < 0.0 else 0.12) * lower)


## Out cold along the aisle, limp and not quite straight.
func _lie(crawl: bool) -> void:
	_body.rotation = Vector3(-PI * 0.5, 0.0, 0.0)
	_body.position = Vector3(0.0, 0.14, 0.9)
	if not crawl:
		_body.basis = lie_turn * Basis(Vector3.RIGHT, PI * 0.5)
		_body.position = lie_at + lie_turn * Vector3(0.0, 0.14, -0.9)
	_head.rotation = Vector3(0.1, 0.55, 0.0)
	_turn("trunk", Basis(Vector3.BACK, 0.06))
	for side: float in [-1.0, 1.0]:
		var key := "l" if side < 0.0 else "r"
		_turn("hip_" + key, Basis(Vector3.BACK, 0.10 * side) * Basis(Vector3.RIGHT, 0.10 if side < 0.0 else 0.42))
		_turn("knee_" + key, Basis(Vector3.RIGHT, -0.12 if side < 0.0 else -0.85))
		var lower := Basis(Vector3.BACK, -ARM_DROP * side * (0.75 if side < 0.0 else 0.95))
		var upper := Basis(Vector3.RIGHT, 0.12 if crawl else (-0.12 if side < 0.0 else 0.10)) * lower
		_turn("shoulder_" + key, upper)
		# One arm flat on the floor, the other across the body.
		var fore := Basis(Vector3.RIGHT, 0.10 if crawl else -0.06) * lower
		if side > 0.0 and not crawl:
			fore = Basis(Quaternion(Vector3(0.72, -0.69, 0.08).normalized(), Vector3(-0.66, -0.42, -0.62).normalized()))
		_turn("elbow_" + key, upper.inverse() * fore)
