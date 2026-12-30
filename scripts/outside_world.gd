class_name OutsideWorld
extends Node3D
## Sky, sun, clouds and ground.
##
## The plane sits still at the center and this whole node turns the opposite
## way. Distance is never stored in a 32-bit position: it only shifts patterns
## that repeat, and that sum is done in 64-bit.

const FIELD := 340.0
const CLOUD_BOTTOM := 1350.0
const CLOUD_TOP := 1720.0
const CLOUD_SLICES := 16
const STRIPS := 96                   # as in ground.gdshaderinc
const BASES := 8
const HAZE := Color(0.60, 0.68, 0.76)

var _environment: Environment
var _sun: DirectionalLight3D
var _sky_material: ShaderMaterial
var _ground: MeshInstance3D
var _ground_material: ShaderMaterial
var _clouds: Array[MeshInstance3D] = []
var _lands: Array[Relief] = []
var _to_sun := Vector3(-0.62, 0.50, -0.42).normalized()
var _ready_to_draw := false
var _pinned: Array[Array] = []       # node, x, z, height
var city: City                       # only on the high mission
var _glare: DirectionalLight3D       # the light of an atomic explosion


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	_make_sky()
	_make_ground()
	_make_clouds()
	_ready_to_draw = true


func _make_sky() -> void:
	_sky_material = ShaderMaterial.new()
	_sky_material.shader = preload("res://shaders/sky.gdshader")
	_sky_material.set_shader_parameter("sun_dir", _to_sun)
	_sky_material.set_shader_parameter("haze", HAZE)
	_sky_material.set_shader_parameter("noise", Materials.noise())
	var sky := Sky.new()
	sky.sky_material = _sky_material
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	_environment = Environment.new()
	_environment.background_mode = Environment.BG_SKY
	_environment.sky = sky
	_environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	_environment.tonemap_exposure = 1.15
	_environment.adjustment_enabled = true
	_environment.adjustment_contrast = 1.10
	_environment.adjustment_saturation = 1.12
	_environment.ssao_enabled = true
	_environment.ssao_radius = 0.6
	_environment.ssao_intensity = 2.2
	_environment.glow_enabled = true
	_environment.glow_intensity = 0.35
	_environment.glow_bloom = 0.03
	_environment.glow_hdr_threshold = 1.3
	# Dust in the air, so sunlight through the windows shows up as beams.
	_environment.volumetric_fog_enabled = true
	_environment.volumetric_fog_density = 0.006
	_environment.volumetric_fog_albedo = Color(0.95, 0.93, 0.88)
	_environment.volumetric_fog_anisotropy = 0.55
	_environment.volumetric_fog_length = 14.0
	_environment.volumetric_fog_ambient_inject = 0.0
	_environment.volumetric_fog_sky_affect = 0.0
	var holder := WorldEnvironment.new()
	holder.environment = _environment
	add_child(holder)
	_sun = DirectionalLight3D.new()
	_sun.light_color = Color(1.0, 0.93, 0.82)
	_sun.light_energy = 3.0
	_sun.light_angular_distance = 0.5
	_sun.light_volumetric_fog_energy = 1.4
	_sun.shadow_enabled = true
	_sun.shadow_bias = 0.03
	_sun.light_cull_mask &= ~Hull.SHADED_LAYER
	_sun.shadow_normal_bias = 0.8
	_sun.directional_shadow_max_distance = 45.0
	_sun.directional_shadow_split_1 = 0.10
	_sun.directional_shadow_split_2 = 0.25
	_sun.directional_shadow_split_3 = 0.5
	_sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(_sun)
	for key: String in ["bright", "sunbeams", "corners"]:
		_like(key)
	Prefs.changed.connect(_like)
	_sun.basis = Basis.looking_at(-_to_sun, Vector3.UP)


## What the player picked in the settings.
func _like(key: String) -> void:
	match key:
		"bright":
			_environment.adjustment_brightness = Prefs.of(key) / 100.0
		"sunbeams":
			_environment.volumetric_fog_enabled = Prefs.of(key)
		"corners":
			_environment.ssao_enabled = Prefs.of(key)


func _make_ground() -> void:
	_ground_material = ShaderMaterial.new()
	_ground_material.shader = preload("res://shaders/ground.gdshader")
	_ground_material.set_shader_parameter("noise", Materials.noise())
	_ground_material.set_shader_parameter("haze", HAZE)
	_ground_material.set_shader_parameter("sun_dir", _to_sun)
	_ground_material.set_shader_parameter("isles", Land.ISLES)
	_ground_material.set_shader_parameter("patches", Relief.PLACES.values())
	_ground = _flat(220000.0, 96, _ground_material)
	for which: String in Relief.PLACES:
		var land := Relief.new(which)
		pin(land, Relief.PLACES[which].x, Relief.PLACES[which].y)
		_lands.append(land)
		for what: Array in [["noise", Materials.noise()], ["haze", HAZE], ["sun_dir", _to_sun], ["isles", Land.ISLES]]:
			land.look.set_shader_parameter(what[0], what[1])
	show_places()


## The same on the level ground and in the lands with hills.
func _on_ground(what: String, value: Variant) -> void:
	_ground_material.set_shader_parameter(what, value)
	for land in _lands:
		land.look.set_shader_parameter(what, value)


## Paints the runways, roads and yards of home and of this mission's targets.
func show_places() -> void:
	if _ground_material == null:
		return
	var paved := PackedVector4Array()
	var kinds := PackedFloat32Array()
	for strip: Array in Land.strips():
		paved.append(Vector4(strip[0], strip[1], strip[2], strip[3]))
		kinds.append(strip[4])
	assert(paved.size() <= STRIPS)
	paved.resize(STRIPS)
	kinds.resize(STRIPS)
	var places := PackedVector4Array()
	var looks: Array[Vector3i] = []
	for base: Array in Land.bases():
		places.append(base[0])
		looks.append(Vector3i(base[1], base[2], base[3]))
	_on_ground("base_count", places.size())
	places.resize(BASES)
	looks.resize(BASES)
	_on_ground("strips", paved)
	_on_ground("strip_kinds", kinds)
	_on_ground("bases", places)
	_on_ground("base_looks", looks)


func _make_clouds() -> void:
	for i in CLOUD_SLICES:
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://shaders/cloud.gdshader")
		mat.set_shader_parameter("noise", Materials.noise())
		mat.set_shader_parameter("haze", HAZE)
		mat.set_shader_parameter("slice", float(i) / (CLOUD_SLICES - 1))
		mat.render_priority = -20 + i
		_clouds.append(_flat(140000.0, 48, mat))


func _flat(size: float, cuts: int, mat: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(size, size)
	mesh.subdivide_width = cuts
	mesh.subdivide_depth = cuts
	node.mesh = mesh
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(node)
	return node


## Puts the city and its bay in place of the usual ground.
func show_city(yes: bool) -> void:
	if not _ready_to_draw or yes == (city != null):
		return
	_ground.visible = not yes
	for land in _lands:
		land.visible = not yes
	if yes:
		city = City.new()
		pin(city, City.PLACE.x, City.PLACE.y)
		city.set_look("sun_dir", _to_sun)
	else:
		city.queue_free()
		city = null
	for slice in _clouds:
		var mat: ShaderMaterial = slice.material_override
		mat.set_shader_parameter("cover", 0.60 if yes else 0.53)


## The light of an atomic explosion, from that way in the world. bright: compared with a
## sun of 3. dazzle: 0 to 1, how far everything is overexposed.
func glare(way: Vector3, bright: float, dazzle: float) -> void:
	if not _ready_to_draw:
		return
	if bright < 0.02:
		if _glare and _glare.visible:
			_glare.visible = false
			_environment.tonemap_exposure = 1.15
		return
	if _glare == null:
		_glare = DirectionalLight3D.new()
		_glare.light_color = Color(1.0, 0.95, 0.86)
		_glare.light_specular = 0.0            # tells the ground's shaders that it is not the sun
		_glare.shadow_enabled = true
		_glare.shadow_bias = 0.03
		_glare.shadow_normal_bias = 0.8
		_glare.directional_shadow_max_distance = 45.0
		_glare.light_volumetric_fog_energy = 0.5
		_glare.light_cull_mask &= ~Hull.SHADED_LAYER
		_glare.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
		add_child(_glare)
	_glare.visible = true
	_glare.light_energy = bright
	_glare.light_color = Color(1.0, 0.95, 0.86).lerp(Color(1.0, 0.62, 0.36), 1.0 - dazzle)
	_glare.basis = Basis.looking_at(-way, Vector3.UP if absf(way.y) < 0.98 else Vector3.RIGHT)
	_environment.tonemap_exposure = 1.15 * (1.0 + 1.2 * dazzle)


## Burnt ground where bombs fell: x, z, size.
func show_craters(list: PackedVector3Array) -> void:
	if not _ready_to_draw:
		return
	var out := list.duplicate()
	_on_ground("crater_count", mini(list.size(), Mission.CRATERS))
	# A circle around them all, so that the rest of the ground need not look at each.
	var middle := Vector2.ZERO
	for c in list:
		middle += Vector2(c.x, c.y) / list.size()
	var reach := 0.0
	for c in list:
		reach = maxf(reach, middle.distance_to(Vector2(c.x, c.y)) + c.z * 2.6)
	_on_ground("crater_field", Vector3(middle.x, middle.y, reach))
	out.resize(Mission.CRATERS)
	_on_ground("craters", out)


## Keeps something in one spot of the world, however far the plane flies.
func pin(node: Node3D, x: float, z: float, up := 0.0) -> void:
	_pinned.append([node, x, z, up])
	add_child(node)


static func wrapped(s: FlightState, size: float) -> Vector2:
	return Vector2(fposmod(s.x, size), fposmod(s.z, size))


## As seen from the plane, which never turns itself.
func way_to_sun() -> Vector3:
	return basis * _to_sun


func show_from(s: FlightState) -> void:
	basis = s.basis().inverse()
	for i in range(_pinned.size() - 1, -1, -1):
		var row: Array = _pinned[i]
		if is_instance_valid(row[0]):
			row[0].position = Vector3(row[1] - s.x, row[3] - s.altitude, row[2] - s.z)
		else:
			_pinned.remove_at(i)
	if not _ready_to_draw:
		return
	_environment.sky_rotation = basis.get_euler()
	_ground.position.y = -s.altitude
	_sky_material.set_shader_parameter("height", s.altitude)
	for land in _lands:
		var at: Vector2 = Relief.PLACES[land.title]
		land.look.set_shader_parameter("offset", Vector2(at.x - s.x, at.y - s.z))
		if city == null:
			land.visible = Vector2(at.x - s.x, at.y - s.z).length() < Relief.SEEN
	_on_ground("place", Vector3(s.x, s.altitude, s.z))
	# Near the ground, shadows have to reach the buildings.
	var low := 1.0 - clampf((s.altitude - 30.0) / 120.0, 0.0, 1.0)
	_sun.directional_shadow_max_distance = lerpf(45.0, 220.0, low)
	_sun.directional_shadow_split_1 = lerpf(0.10, 0.025, low)
	_sun.directional_shadow_split_2 = lerpf(0.25, 0.09, low)
	_sun.directional_shadow_split_3 = lerpf(0.5, 0.33, low)
	_on_ground("field_base",
		Vector2i(floori(s.x / FIELD), floori(s.z / FIELD)))
	_on_ground("field_frac", wrapped(s, FIELD) / FIELD)
	_on_ground("near_offset", wrapped(s, 2048.0))
	_on_ground("far_offset", wrapped(s, 32768.0))
	var drop := CLOUD_BOTTOM / _to_sun.y
	_on_ground("cloud_offset",
		wrapped(s, 16384.0) + Vector2(_to_sun.x, _to_sun.z) * drop)
	var hole := Vector3.ZERO
	if city:
		hole = Vector3(City.PLACE.x - s.x, City.PLACE.y - s.z, City.CLEAR)
		city.set_look("height", s.altitude)
		city.set_look("cloud_offset", Vector2(fposmod(City.PLACE.x, 16384.0), fposmod(City.PLACE.y, 16384.0)) + Vector2(_to_sun.x, _to_sun.z) * drop)
	for i in _clouds.size():
		var height := lerpf(CLOUD_BOTTOM, CLOUD_TOP, float(i) / (CLOUD_SLICES - 1))
		_clouds[i].position.y = height - s.altitude
		var mat: ShaderMaterial = _clouds[i].material_override
		mat.set_shader_parameter("offset", wrapped(s, 16384.0))
		mat.set_shader_parameter("fine_offset", wrapped(s, 2048.0))
		mat.set_shader_parameter("height", s.altitude)
		mat.set_shader_parameter("clear_sky", hole)
