class_name Relief
extends Node3D
## The lands with hills: a volcano to the west, an atoll to the east, and a river
## valley on the mainland. tools/build_lands.py makes their maps. Everywhere else
## the ground is level.

const SIZE := 16384.0
## The middle of each square. The same is in tools/build_lands.py.
const PLACES := {"volcano": Vector2(-22000.0, -15000.0), "atoll": Vector2(23000.0, -13000.0), "valley": Vector2(-12000.0, -36500.0)}
const SANDS := {"volcano": Vector3(0.175, 0.158, 0.135), "atoll": Vector3(0.560, 0.510, 0.400), "valley": Vector3(0.420, 0.360, 0.250)}
const SEEN := 60000.0

static var _heights: Dictionary = {}     # title -> Image with one number per spot
static var _maps: Dictionary = {}

var title := ""
var look := ShaderMaterial.new()


## Which of them this place is in, or "".
static func at(x: float, z: float) -> String:
	for which: String in PLACES:
		if absf(x - PLACES[which].x) < SIZE * 0.5 and absf(z - PLACES[which].y) < SIZE * 0.5:
			return which
	return ""


static func _tall(which: String) -> Image:
	if not _heights.has(which):
		var raw: Image = load("res://assets/textures/land_%s_height.png" % which)
		_heights[which] = Image.create_from_data(raw.get_width(), raw.get_height(), false, Image.FORMAT_RH, raw.get_data())
	return _heights[which]


static func _map(which: String) -> Image:
	if not _maps.has(which):
		_maps[which] = load("res://assets/textures/land_%s.png" % which)
	return _maps[which]


## One color of a picture between its four nearest spots.
static func _read(image: Image, which: String, x: float, z: float) -> float:
	var n := image.get_width()
	var u := clampf(((x - PLACES[which].x) / SIZE + 0.5) * n - 0.5, 0.0, n - 1.001)
	var v := clampf(((z - PLACES[which].y) / SIZE + 0.5) * n - 0.5, 0.0, n - 1.001)
	var i := int(u)
	var j := int(v)
	return lerpf(lerpf(image.get_pixel(i, j).r, image.get_pixel(i + 1, j).r, u - i), lerpf(image.get_pixel(i, j + 1).r, image.get_pixel(i + 1, j + 1).r, u - i), v - j)


## Meters above the sea.
static func height(which: String, x: float, z: float) -> float:
	return _read(_tall(which), which, x, z)


## How far inland, in meters, up to about 250. Below zero is water.
static func inland(which: String, x: float, z: float) -> float:
	return (_read(_map(which), which, x, z) * 255.0 - 128.0) * 2.0


## The highest ground within so many meters.
static func highest(x: float, z: float, far: float) -> float:
	var most := 0.0
	for k in 9:
		var p := Vector2(x, z) + (Vector2.ZERO if k == 0 else Vector2.from_angle(k * TAU / 8.0) * far)
		var which := at(p.x, p.y)
		if which != "":
			most = maxf(most, height(which, p.x, p.y))
	return most


func _init(which: String) -> void:
	title = which


func _ready() -> void:
	look.shader = preload("res://shaders/relief.gdshader")
	var map: Image = _map(title).duplicate()
	map.generate_mipmaps()
	look.set_shader_parameter("map", ImageTexture.create_from_image(map))
	look.set_shader_parameter("tall", ImageTexture.create_from_image(_tall(title)))
	look.set_shader_parameter("sand_color", SANDS[title])
	var mesh := PlaneMesh.new()
	mesh.size = Vector2.ONE * SIZE
	mesh.subdivide_width = 340 if title != "atoll" else 24
	mesh.subdivide_depth = mesh.subdivide_width
	mesh.custom_aabb = AABB(Vector3(-SIZE * 0.5, -10.0, -SIZE * 0.5), Vector3(SIZE, 1000.0, SIZE))
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = look
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(node)
