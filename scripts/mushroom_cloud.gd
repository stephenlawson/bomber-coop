class_name MushroomCloud
extends MeshInstance3D
## The fireball and the cloud it turns into. One flat sheet between the eye and the
## cloud, on which shaders/mushroom.gdshader works out what is behind it.

const LASTS := 1500.0            # seconds until it has drifted apart

var size := 1.0                  # compared with 20 kilotons
var burst_height := 580.0

var _look := ShaderMaterial.new()

static var _billows: ImageTexture3D


## Lumps in three dimensions that repeat without a seam.
static func billows() -> ImageTexture3D:
	if _billows == null:
		const N := 64
		var layers: Array[PackedFloat32Array] = []
		var random := RandomNumberGenerator.new()
		random.seed = 1945
		# Round lumps: how near the closest of some scattered points is, at three sizes.
		var data := PackedFloat32Array()
		data.resize(N * N * N)
		for octave: Array in [[5, 0.60], [10, 0.28], [20, 0.12]]:
			var cells: int = octave[0]
			var points := PackedVector3Array()
			for i in cells * cells * cells:
				points.append(Vector3(random.randf(), random.randf(), random.randf()))
			var at := 0
			for zi in N:
				var pz := (zi + 0.5) / N * cells
				var cz := int(pz)
				for yi in N:
					var py := (yi + 0.5) / N * cells
					var cy := int(py)
					for xi in N:
						var px := (xi + 0.5) / N * cells
						var cx := int(px)
						var least := 9.0
						# The eight cells nearest to it are enough here.
						var ox := -1 if px - cx < 0.5 else 1
						var oy := -1 if py - cy < 0.5 else 1
						var oz := -1 if pz - cz < 0.5 else 1
						for k in 8:
							var gx := cx + (ox if k & 1 else 0)
							var gy := cy + (oy if k & 2 else 0)
							var gz := cz + (oz if k & 4 else 0)
							var p := points[posmod(gz, cells) * cells * cells + posmod(gy, cells) * cells + posmod(gx, cells)]
							var dx := gx + p.x - px
							var dy := gy + p.y - py
							var dz := gz + p.z - pz
							least = minf(least, dx * dx + dy * dy + dz * dz)
						data[at] += (1.0 - sqrt(least)) * octave[1]
						at += 1
		var images: Array[Image] = []
		for zi in N:
			var bytes := PackedByteArray()
			bytes.resize(N * N)
			for i in N * N:
				bytes[i] = int(clampf((data[zi * N * N + i] - 0.05) / 0.85, 0.0, 1.0) * 255.0)
			images.append(Image.create_from_data(N, N, false, Image.FORMAT_R8, bytes))
		_billows = ImageTexture3D.new()
		_billows.create(Image.FORMAT_R8, N, N, N, false, images)
	return _billows


func _init() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	mesh = quad
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	custom_aabb = AABB(Vector3(-40000, -40000, -40000), Vector3(80000, 80000, 80000))
	_look.shader = preload("res://shaders/mushroom.gdshader")
	_look.set_shader_parameter("haze", OutsideWorld.HAZE)
	_look.set_shader_parameter("noise", Materials.noise())
	material_override = _look


func _ready() -> void:
	_look.set_shader_parameter("billows", billows())


## How high the middle of its head is, above the ground.
static func head(age: float, size_: float, burst: float) -> float:
	return burst + 11200.0 * size_ * (1.0 - exp(-age / 190.0))


func show_at(age: float, s: FlightState, outside: OutsideWorld) -> void:
	visible = age < LASTS
	_look.set_shader_parameter("age", age)
	_look.set_shader_parameter("size", size)
	_look.set_shader_parameter("burst", burst_height)
	_look.set_shader_parameter("height", s.altitude)
	_look.set_shader_parameter("sun_dir", outside._to_sun)
	_look.render_priority = -4 if s.altitude > OutsideWorld.CLOUD_BOTTOM else -24
