class_name Pistol
extends Node3D
## A Colt M1911 in somebody's right hand. The muzzle points to -Z and the origin
## is in the middle of the grip. tools/prepare_pistol.py makes the parts.

const MUZZLE := Vector3(0.0, 0.0509, -0.186)
const PORT := Vector3(0.012, 0.055, -0.045)       # where the empty cases fly out
const SIGHTS := 0.0655         # height of the line over the sights
const LEAN := -0.152           # the barrel points this much above the forearm, so really below it
const TRAVEL := 0.046          # of the slide
const HAMMER := Vector3(0.0, 0.0345, 0.0105)
## How it sits in the airman model's hand, before the arm moves.
const HAND_TURN := Basis(Vector3(0.90357, 0.43674, -0.0283), Vector3(0.04389, -0.15026, -0.98742), Vector3(-0.44046, 0.87995, -0.15509))
const HAND_AT := Vector3(0.62358, 0.98678, 0.12047)
## The foot of the magazine, with Y along it.
const FOOT := Vector3(0.0, -0.0706, -0.002)
const MAG_LEAN := 0.29
const IN_HAND := Transform3D(HAND_TURN, HAND_AT)

static var _shine: Material

var locked := false            # the slide stays back on an empty magazine

var _slide: Node3D
var _hammer: Node3D
var _trigger: Node3D
var _magazine: Node3D
var _left: Node3D              # the other hand, which brings a new magazine
var _left_skin: MeshInstance3D
var _flash := Node3D.new()
var _light := OmniLight3D.new()
var _shot := 1.0               # seconds since the last shot
var _slide_at := 0.0


func _init(close := false) -> void:
	for part: String in ["frame", "slide", "hammer", "trigger", "magazine", "arm" if close else "hand"]:
		var node := Models.make("colt_" + part)
		add_child(node)
		match part:
			"slide": _slide = node
			"hammer": _hammer = _hinged(node, HAMMER)
			"trigger": _trigger = node
			"magazine": _magazine = node
	if close:
		_add_left_hand()
		for part: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_flash)
	_flash.position = MUZZLE
	for i in 3:
		var star := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(0.10, 0.10) if i == 0 else Vector2(0.19, 0.075)
		star.mesh = quad
		star.material_override = _fire()
		star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if i > 0:      # two tongues along the barrel, crossed
			star.basis = Basis(Vector3.BACK, PI * 0.25 + PI * 0.5 * i) * Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.BACK, PI * 0.5)
			star.position.z = -0.07
		_flash.add_child(star)
	_flash.visible = false
	_light.light_color = Color(1.0, 0.72, 0.40)
	_light.light_energy = 1.5
	_light.omni_range = 3.5
	_light.position = MUZZLE + Vector3(0, 0.02, -0.10)
	_light.visible = false
	add_child(_light)


## Puts a part under a node at its hinge.
func _hinged(node: Node3D, at: Vector3) -> Node3D:
	var hinge := Node3D.new()
	add_child(hinge)
	hinge.position = at
	node.reparent(hinge, false)
	node.position = -at
	return hinge


## The left hand can open: the file holds both poses of it.
func _add_left_hand() -> void:
	_left = Models.make("colt_left")
	add_child(_left)
	_left.visible = false
	_left_skin = _left.find_child("*airman_skin*", true, false)


static func _fire() -> Material:
	if _shine == null:
		var image := Image.create_empty(64, 64, false, Image.FORMAT_RGBA8)
		for y in 64:
			for x in 64:
				var p := Vector2(x - 31.5, y - 31.5) / 31.5
				var ragged := 1.0 + 0.22 * sin(p.angle() * 5.0) + 0.12 * sin(p.angle() * 11.0 + 1.0)
				var v := clampf(1.0 - p.length() * 1.25 / ragged, 0.0, 1.0)
				image.set_pixel(x, y, Color(1.0, 0.45 + 0.5 * v, 0.12 + 0.7 * v * v, v * v))
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.albedo_texture = ImageTexture.create_from_image(image)
		_shine = mat
	return _shine


func fire() -> void:
	_shot = 0.0
	_flash.rotation.z = randf() * TAU
	_flash.scale = Vector3.ONE * randf_range(0.75, 1.15)


## Changing magazines, r from 0 to 1. The thumb of the right hand lets the old one
## drop, the left hand brings a full one, pushes it home and goes away again.
func show_reload(r: float) -> void:
	var down := Vector3(0.0, -cos(MAG_LEAN), sin(MAG_LEAN))
	var home := Transform3D(Basis(Vector3.RIGHT, -MAG_LEAN), FOOT)
	if r < 0.32:
		var fall := clampf((r - 0.10) / 0.20, 0.0, 1.0)
		_magazine.visible = fall < 1.0
		_magazine.transform = Transform3D(Basis(Vector3.RIGHT, 0.5 * maxf(fall - 0.4, 0.0)), down * (0.05 * fall + 0.42 * fall * fall))
	else:
		# In below the grip first, then straight up into it.
		var come := 1.0 - smoothstep(0.30, 0.47, r)
		var up := 1.0 - smoothstep(0.47, 0.62, r)
		_magazine.visible = true
		_magazine.transform = Transform3D(Basis(Vector3.RIGHT, 0.35 * come) * Basis(Vector3.BACK, -0.25 * come), down * 0.128 * up + Vector3(-0.10, -0.16, 0.05) * come)
	if _left == null:
		return
	_left.visible = r > 0.28 and r < 0.90
	if not _left.visible:
		return
	var opens := smoothstep(0.50, 0.57, r)
	var leaves := smoothstep(0.66, 0.90, r)
	var hand := _magazine.transform * home
	hand.origin += Vector3(-0.17, -0.22, 0.10) * leaves + down * 0.008 * smoothstep(0.63, 0.67, r)
	hand.basis = Basis(Vector3.BACK, -0.5 * leaves) * hand.basis
	_left.transform = hand
	if _left_skin.get_blend_shape_count() > 0:
		_left_skin.set_blend_shape_value(0, opens * (1.0 - 0.6 * leaves))


func magazine_home() -> void:
	_magazine.visible = true
	_magazine.transform = Transform3D.IDENTITY
	if _left:
		_left.visible = false


func _process(delta: float) -> void:
	_shot += delta
	var back := 1.0 if locked else 0.0
	if _shot < 0.035:
		back = 1.0
	elif _shot < 0.10:
		back = maxf(back, 1.0 - (_shot - 0.035) / 0.065)
	_slide_at = move_toward(_slide_at, back, delta * 28.0)
	_slide.position.z = TRAVEL * _slide_at
	_hammer.rotation.x = 0.55 * _slide_at          # it is cocked already, and pushed down further
	_trigger.position.z = 0.0035 * clampf(1.0 - _shot * 7.0, 0.0, 1.0)
	_flash.visible = _shot < 0.03
	_light.visible = _shot < 0.045


## An empty case on its way to the floor.
static func throw_case(hull: Node3D, from: Transform3D, floor_at: float) -> void:
	var case_ := MeshInstance3D.new()
	var tube := CylinderMesh.new()
	tube.top_radius = 0.0060
	tube.bottom_radius = 0.0060
	tube.height = 0.0228
	tube.radial_segments = 10
	tube.rings = 1
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color(0.74, 0.55, 0.24)
	brass.metallic = 0.9
	brass.roughness = 0.32
	tube.material = brass
	case_.mesh = tube
	hull.add_child(case_)
	var at := from * PORT
	var speed := from.basis * Vector3(randf_range(1.2, 1.9), randf_range(1.3, 2.0), randf_range(0.2, 0.7))
	var fall := absf(speed.y) / 9.81 + sqrt(maxf(2.0 * (at.y - floor_at), 0.01) / 9.81) + 0.1
	var spin := Vector3(randf_range(-20, 20), randf_range(-9, 9), randf_range(-20, 20))
	var flight := func(t: float) -> void:
		var p := at + speed * t + Vector3(0, -4.905 * t * t, 0)
		p.y = maxf(p.y, floor_at + 0.006)
		case_.position = p
		case_.rotation = spin * t if p.y > floor_at + 0.0061 else Vector3(PI * 0.5, spin.y * t, 0.0)
	var tween := case_.create_tween()
	tween.tween_method(flight, 0.0, fall, fall)
	tween.tween_interval(12.0)
	tween.tween_callback(case_.queue_free)
