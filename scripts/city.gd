class_name City
extends Node3D
## The bay and the city under the high mission, far to the north of the home island.
## Its maps are drawn by tools/build_city_map.py. Everything is measured from the
## bridge in the middle, which is also the aiming point.

const PLACE := Vector2(0.0, -200000.0)
const BAY := 192000.0            # how wide the big map is, in meters
const FINE := 16384.0            # and the one around the city
const TALL := 1200.0             # meters at full white
const CLEAR := 13000.0           # no clouds this close to the bridge

static var _bay: Image
static var _ground: Image

var _looks: Array[ShaderMaterial] = []


static func covers(x: float, z: float) -> bool:
	return absf(x - PLACE.x) < BAY * 0.5 and absf(z - PLACE.y) < BAY * 0.5


static func _maps() -> void:
	if _bay == null:
		_bay = load("res://assets/textures/bay_map.png")
		_ground = load("res://assets/textures/city_land.png")


static func _read(map: Image, x: float, z: float, wide: float) -> Color:
	var n := map.get_width()
	return map.get_pixel(clampi(int((x / wide + 0.5) * n), 0, n - 1), clampi(int((z / wide + 0.5) * n), 0, n - 1))


static func is_land(x: float, z: float) -> bool:
	_maps()
	var p := Vector2(x, z) - PLACE
	if maxf(absf(p.x), absf(p.y)) < FINE * 0.45:
		return _read(_ground, p.x, p.y, FINE).r > 0.5
	return _read(_bay, p.x, p.y, BAY).r > 0.5


## Meters above the sea.
static func height(x: float, z: float) -> float:
	_maps()
	var p := Vector2(x, z) - PLACE
	if maxf(absf(p.x), absf(p.y)) < FINE * 0.45:
		return _read(_ground, p.x, p.y, FINE).b * TALL
	return _read(_bay, p.x, p.y, BAY).b * TALL


func _ready() -> void:
	_maps()
	var maps: Array[Texture2D] = []
	for image: Image in [_bay, _ground]:
		var copy: Image = image.duplicate()
		copy.generate_mipmaps()
		maps.append(ImageTexture.create_from_image(copy))
	for inner: bool in [false, true]:
		var look := ShaderMaterial.new()
		look.shader = preload("res://shaders/city.gdshader")
		look.set_shader_parameter("bay", maps[0])
		look.set_shader_parameter("ground", maps[1])
		look.set_shader_parameter("paint", load("res://assets/textures/city_map.png"))
		look.set_shader_parameter("noise", Materials.noise())
		look.set_shader_parameter("haze", OutsideWorld.HAZE)
		look.set_shader_parameter("inner", inner)
		look.set_shader_parameter("clear_sky", Vector3(0.0, 0.0, CLEAR))
		_looks.append(look)
		var mesh := PlaneMesh.new()
		mesh.size = Vector2.ONE * (15500.0 if inner else 330000.0)
		mesh.subdivide_width = 180 if inner else 560
		mesh.subdivide_depth = mesh.subdivide_width
		mesh.custom_aabb = AABB(Vector3(-mesh.size.x * 0.5, -10.0, -mesh.size.y * 0.5), Vector3(mesh.size.x, TALL + 20.0, mesh.size.y))
		var node := MeshInstance3D.new()
		node.mesh = mesh
		node.material_override = look
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		add_child(node)


func set_look(what: String, value: Variant) -> void:
	for look in _looks:
		look.set_shader_parameter(what, value)
