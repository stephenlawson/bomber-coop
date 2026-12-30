class_name Scenery
extends Node3D
## Everything that stands on the ground: the home airfield and the targets.

const SEEN := 25000.0          # meters from which a site is drawn

var _outside: OutsideWorld
var _home: SceneryAirfield
var _sites: Dictionary = {}          # name -> ScenerySite
var _service: SceneryService

static var _prop: ShaderMaterial
static var _leaves: ShaderMaterial
static var _shadow: ShaderMaterial
static var _spot: ShaderMaterial


static func add_to(outside: OutsideWorld) -> Scenery:
	var out := Scenery.new()
	out.name = "Scenery"
	out._outside = outside
	outside.add_child(out)
	if DisplayServer.get_name() == "headless":
		return out
	var began := Time.get_ticks_msec()
	out._home = SceneryAirfield.new()
	outside.pin(out._home, 0.0, 0.0)
	print_verbose("Scenery: airfield %d ms" % [Time.get_ticks_msec() - began])
	return out


## Builds the targets of this mission and takes down those of the last one.
func show_sites() -> void:
	if _home == null:
		return
	if _service:
		_service.queue_free()
		_service = null
	for title: String in _sites.keys():
		if not Land.sites.any(func(s: Dictionary) -> bool: return s.id == title):
			_sites[title].queue_free()
			_sites.erase(title)
	for site in Land.sites:
		if not _sites.has(site.id):
			var began := Time.get_ticks_msec()
			_sites[site.id] = SceneryWorks.new(site) if site.id == "works" else ScenerySite.new(site)
			_outside.pin(_sites[site.id], site.place.x, site.place.y)
			print_verbose("Scenery: %s %d ms" % [site.id, Time.get_ticks_msec() - began])


## The ground crew at the plane. done: how far they are, 0 to 1, or below 0 when they
## are not needed.
func serve(s: FlightState, done: float) -> void:
	if _home == null or done < 0.0 and _service == null:
		return
	if done < 0.0:
		_service.queue_free()
		_service = null
		return
	if _service == null:
		_service = SceneryService.new()
		_service.home = _home
		_outside.pin(_service, s.x, s.z)
		_service.rotation.y = -s.heading
	_service.show_work(done)


## How badly each building of Land.standing is hit, 0 to 1.
func show_damage(harm: PackedFloat32Array) -> void:
	for site: ScenerySite in _sites.values():
		site.show_damage(harm)


## The anti-aircraft guns follow the plane.
func aim_guns(s: FlightState, flak: Flak) -> void:
	for site: ScenerySite in _sites.values():
		if site.visible:
			site.guns.follow(s, flak)


## A bomb going off at a place in the world.
func explode(x: float, z: float, size := 1.0) -> void:
	if _home == null:
		return
	_outside.pin(Plume.blast(size) if Land.is_land(x, z) else Plume.splash(size), x, z, Land.hill(x, z))


## Napalm that burns for a while.
func burn(x: float, z: float) -> void:
	if _home == null or not Land.is_land(x, z):
		return
	var up := 0.5 + Land.hill(x, z)
	for w: Array in Land.standing:         # on the roof it fell on
		if absf(x - w[0]) < w[2] * 0.5 and absf(z - w[1]) < w[4] * 0.5:
			up = maxf(up, w[3] * 0.85)
	_outside.pin(Plume.flames(randf_range(0.7, 1.3)), x, z, up)


func show_near(s: FlightState) -> void:
	if _home == null:
		return
	_home.visible = Land.home_distance(s) < SEEN
	for site: ScenerySite in _sites.values():
		site.visible = Vector2(s.x, s.z).distance_to(site.site.place) < SEEN
	Plume.set_order(get_tree(), -25 if s.altitude > OutsideWorld.CLOUD_BOTTOM else 0)
	var reach := _outside._sun.directional_shadow_max_distance
	shadow().set_shader_parameter("reach", reach)
	spot().set_shader_parameter("reach", reach)


# --- shared by all sites ---------------------------------------------------

static func prop() -> ShaderMaterial:
	if _prop == null:
		_prop = _with_noise(preload("res://shaders/prop.gdshader"))
	return _prop


static func leaves() -> ShaderMaterial:
	if _leaves == null:
		_leaves = _with_noise(preload("res://shaders/leaves.gdshader"))
		_leaves.set_shader_parameter("sprays", preload("res://assets/textures/leaves.png"))
	return _leaves


static func shadow() -> ShaderMaterial:
	if _shadow == null:
		_shadow = _with_noise(preload("res://shaders/far_shadow.gdshader"))
		_shadow.render_priority = -30          # before the clouds, which start at -20
	return _shadow


static func spot() -> ShaderMaterial:
	if _spot == null:
		_spot = _with_noise(preload("res://shaders/far_shadow.gdshader"))
		_spot.set_shader_parameter("round_spot", true)
		_spot.render_priority = -30
	return _spot


static func _with_noise(shader: Shader) -> ShaderMaterial:
	var out := ShaderMaterial.new()
	out.shader = shader
	out.set_shader_parameter("noise", Materials.noise())
	out.set_shader_parameter("haze", OutsideWorld.HAZE)
	return out


## The glass of a car keeps its own material.
static func _dress(node: GeometryInstance3D, mesh: Mesh, mat: Material) -> void:
	if mesh.get_surface_count() > 1:
		mesh.surface_set_material(0, mat)
	else:
		node.material_override = mat


static func put(parent: Node3D, mesh: Mesh, mat: Material, at := Transform3D.IDENTITY, seen := 0.0) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	_dress(node, mesh, mat)
	node.transform = at
	node.visibility_range_end = seen
	parent.add_child(node)
	return node


## Many copies of one mesh. seen is how far away they vanish, cell cuts the
## crowd into squares so that only those in view are drawn.
static func crowd(parent: Node3D, mesh: Mesh, mat: Material, places: Array[Transform3D], seen := 0.0, cell := 0.0, from := 0.0) -> void:
	var groups: Dictionary = {}
	for at in places:
		var key := Vector2i.ZERO if cell == 0.0 else Vector2i(floori(at.origin.x / cell), floori(at.origin.z / cell))
		if not groups.has(key):
			groups[key] = []
		groups[key].append(at)
	for group: Array in groups.values():
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.use_colors = mat == _prop
		multi.mesh = mesh
		multi.instance_count = group.size()
		for i in group.size():
			multi.set_instance_transform(i, group[i])
			if multi.use_colors:
				var s := 0.78 + 0.44 * fposmod(i * 0.618 + group[i].origin.x * 0.37, 1.0)
				multi.set_instance_color(i, Color(s, s, s, 1.0))
		var node := MultiMeshInstance3D.new()
		node.multimesh = multi
		_dress(node, mesh, mat)
		node.visibility_range_begin = from
		node.visibility_range_end = seen
		if mat == _spot:
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(node)


## Vehicles in many places: the good ones near, the simple ones further off.
static func crowd_near_far(parent: Node3D, near: SceneryKit, far: SceneryKit, places: Array[Transform3D], seen: float) -> void:
	crowd(parent, near.mesh(), prop(), places, SceneryModels.NEAR, 60.0)
	crowd(parent, far.mesh(), prop(), places, seen, 60.0, SceneryModels.NEAR)


## Flat outlines on the ground of what these boxes would shade: middle x and
## z, width, length, height, turn, and how high its underside is. Round things
## have a width only.
static func shade(parent: Node3D, to_sun: Vector3, boxes: Array) -> MeshInstance3D:
	var push := Vector2(-to_sun.x, -to_sun.z) / to_sun.y
	var points := PackedVector3Array()
	for b: Array in boxes:
		var corners := PackedVector2Array()
		if b[3] == 0.0:
			for i in 16:
				corners.append(Vector2(b[0], b[1]) + Vector2.from_angle(i * TAU / 16.0) * b[2] * 0.5)
		else:
			for c: Vector2 in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)]:
				corners.append(Vector2(b[0], b[1]) + (c * Vector2(b[2], b[3])).rotated(-b[5] if b.size() > 5 else 0.0))
		for i in corners.size():
			corners.append(corners[i] + push * b[4])
			corners[i] += push * (b[6] if b.size() > 6 else 0.0)
		var hull := Geometry2D.convex_hull(corners)
		for i in range(1, hull.size() - 2):
			for p: Vector2 in [hull[0], hull[i], hull[i + 1]]:
				points.append(Vector3(p.x, 0.22, p.y))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var node := put(parent, mesh, shadow())
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


## Round shadows for trees and tents: each spot is x, z, size, height.
static func spots(parent: Node3D, to_sun: Vector3, list: Array[Vector4], seen: float, cell := 0.0) -> void:
	var push := Vector2(-to_sun.x, -to_sun.z) / to_sun.y
	var quad := PlaneMesh.new()
	quad.size = Vector2.ONE
	var places: Array[Transform3D] = []
	var yaw := atan2(push.x, push.y)
	for s in list:
		var turn := Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(s.z, 1.0, s.z * 1.25))
		places.append(Transform3D(turn, Vector3(s.x + push.x * s.w, 0.20, s.y + push.y * s.w)))
	crowd(parent, quad, spot(), places, seen, cell)
