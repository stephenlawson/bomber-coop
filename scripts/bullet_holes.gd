class_name BulletHoles
extends Node3D
## Real holes in the fuselage: you can look out through them, and the sun shines in.
##
## The skin's shaders cut the holes (holes.gdshaderinc). This keeps the list for
## them, puts bent metal round each hole, and lets the sun in. Holes this small are
## lost in the shadow map, so each one gets a beam of its own instead: one ray towards
## the sun, to see whether something is in the way, and one into the cabin, to see
## where the light lands. The rays are only followed again as the plane turns.

const MOST := 128
const CELLS := 4.0             # per meter
const ALONG := 136
const UP := 24
const FROM_Y := -3.0
const EDGE := 1.35             # how far the ragged edge reaches, compared with the radius
const LONGEST := 14.0
const RAYS := 6                # holes looked at again in one frame
const SKINS := ["airframe", "hull_inside", "glass", "dome", "turret_glass", "propeller"]      # shaders
const SUN_WIDE := 0.0046       # how fast a beam spreads: half of how wide the sun looks

var hull: Hull
var count := 0
var _next := 0                 # the oldest one, once the list is full
var _start_z := 0.0
var _places := PackedVector3Array()
var _ways := PackedVector3Array()          # straight out of the skin
var _sizes := PackedFloat32Array()
var _covered: Array[bool] = []             # nothing to see from inside, such as over the bomb bay doors
var _reach := PackedFloat32Array()         # how far the light gets, 0 if there is none
var _seen_sun := PackedVector3Array()      # where the sun was when that was looked up
var _spots: Array[Decal] = []
var _cells: Image
var _list: Image
var _cells_shown: ImageTexture
var _list_shown: ImageTexture
var _metal := MultiMesh.new()
var _beams := MultiMesh.new()
var _light := ShaderMaterial.new()
var _inside: Array[Dictionary] = []        # what can stop the light: node, mesh, back, box
var _outside: Array[Dictionary] = []
var _to_learn: Array[Node] = []
var _sun := Vector3.ZERO
var _turn := 0
var _patch: Texture2D


func _init(of: Hull) -> void:
	hull = of
	name = "BulletHoles"
	_start_z = hull.shape().first - 0.5
	_places.resize(MOST)
	_ways.resize(MOST)
	_sizes.resize(MOST)
	_reach.resize(MOST)
	_seen_sun.resize(MOST)
	_covered.resize(MOST)
	_spots.resize(MOST)
	_cells = Image.create_empty(ALONG, UP * 2, false, Image.FORMAT_RGBA8)
	_list = Image.create_empty(MOST, 2, false, Image.FORMAT_RGBAF)
	_cells_shown = ImageTexture.create_from_image(_cells)
	_list_shown = ImageTexture.create_from_image(_list)


func _ready() -> void:
	RenderingServer.global_shader_parameter_set("hole_cells", _cells_shown)
	RenderingServer.global_shader_parameter_set("hole_list", _list_shown)
	_tell_shaders()
	var bent := ShaderMaterial.new()
	bent.shader = preload("res://shaders/torn_metal.gdshader")
	_add_many(_metal, _crown(), bent)
	_light.shader = preload("res://shaders/sunbeam.gdshader")
	_light.set_shader_parameter("noise", Materials.noise())
	_beams.use_custom_data = true
	_add_many(_beams, _strip(), _light)
	_patch = _draw_patch()
	_to_learn = hull.find_children("*", "MeshInstance3D", true, false)


func _add_many(many: MultiMesh, mesh: Mesh, look: Material) -> void:
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = mesh
	many.instance_count = MOST
	many.visible_instance_count = 0
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.material_override = look
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-3, -4, _start_z), Vector3(6, 8, ALONG / CELLS))
	add_child(node)


func clear() -> void:
	count = 0
	_next = 0
	_cells.fill(Color(0, 0, 0, 0))
	_cells_shown.update(_cells)
	_metal.visible_instance_count = 0
	_beams.visible_instance_count = 0
	for i in MOST:
		if _spots[i]:
			_spots[i].queue_free()
			_spots[i] = null
	_tell_shaders()


func _tell_shaders() -> void:
	RenderingServer.global_shader_parameter_set("hole_grid", Vector4(_start_z, FROM_Y, CELLS, count))


# --- making holes ------------------------------------------------------------

## A new hole at this point of the skin. The place alone decides how it looks, so
## that it is the same on every PC.
func add(place: Vector3) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = hash(Vector3i((place * 200.0).round()))
	# Mostly machine gun rounds, some of them cannon shells or big splinters.
	var size := dice.randf_range(0.011, 0.019) if dice.randf() < 0.72 else dice.randf_range(0.028, 0.055)
	var angle := atan2(place.x, place.y - hull.middle(place.z))
	var a := hull.skin(place.z - 0.1, angle)
	var b := hull.skin(place.z + 0.1, angle)
	var c := hull.skin(place.z, angle - 0.06)
	var d := hull.skin(place.z, angle + 0.06)
	var way := (b - a).cross(d - c).normalized()
	if way.dot(Vector3(sin(angle), cos(angle), 0.0)) < 0.0:
		way = -way
	var which := count if count < MOST else _next
	if _is_full(place, size) or hull.is_window(place.z, angle):      # glass, or its frame
		return
	if count == MOST:
		_empty_cells(which)
	_places[which] = place
	_ways[which] = way
	_sizes[which] = size
	_covered[which] = hull.is_door(place)
	_reach[which] = 0.0
	_seen_sun[which] = Vector3.ZERO
	if count < MOST:
		count += 1
	else:
		_next = (_next + 1) % MOST
	_fill_cells(which)
	_cells_shown.update(_cells)
	_list.set_pixel(which, 0, Color(place.x, place.y, place.z, size))
	_list.set_pixel(which, 1, Color(way.x, way.y, way.z, dice.randf()))
	_list_shown.update(_list)
	var side := way.cross(Vector3.BACK).normalized()
	var face := Basis(side, way, side.cross(way)).rotated(way, dice.randf() * TAU)
	var deep := size * 0.9 + 0.018
	_metal.set_instance_transform(which, Transform3D(face * Basis.from_scale(Vector3.ZERO if _covered[which] else Vector3(size, deep, size)), place))
	_metal.visible_instance_count = count
	_beams.set_instance_transform(which, Transform3D(face, place))
	_beams.set_instance_custom_data(which, Color(size, 0.0, 0.0, 0.0))
	_beams.visible_instance_count = count
	_tell_shaders()


## The cells a hole touches.
func _around(place: Vector3, size: float) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var far := size * EDGE + 0.12
	var low := Vector2i(floori((place.z - _start_z - far) * CELLS), floori((place.y - FROM_Y - far) * CELLS))
	var high := Vector2i(floori((place.z - _start_z + far) * CELLS), floori((place.y - FROM_Y + far) * CELLS))
	for x in range(maxi(low.x, 0), mini(high.x, ALONG - 1) + 1):
		for y in range(maxi(low.y, 0), mini(high.y, UP - 1) + 1):
			if place.x < far:
				out.append(Vector2i(x, y))
			if place.x > -far:
				out.append(Vector2i(x, y + UP))
	return out


func _is_full(place: Vector3, size: float) -> bool:
	return _around(place, size).any(func(cell: Vector2i) -> bool: return _cells.get_pixelv(cell).a8 > 0)


func _fill_cells(which: int) -> void:
	for cell in _around(_places[which], _sizes[which]):
		var now := _cells.get_pixelv(cell)
		for i in 4:
			if roundi(now[i] * 255.0) == 0:
				now[i] = (which + 1) / 255.0
				break
		_cells.set_pixelv(cell, now)


## Takes a hole out of its cells.
func _empty_cells(which: int) -> void:
	for cell in _around(_places[which], _sizes[which]):
		var now := _cells.get_pixelv(cell)
		var keep := Color(0, 0, 0, 0)
		var n := 0
		for i in 4:
			var one := roundi(now[i] * 255.0)
			if one != 0 and one != which + 1:
				keep[n] = one / 255.0
				n += 1
		_cells.set_pixelv(cell, keep)


# --- sunlight ---------------------------------------------------------------

## sun: the way to it, as seen from the plane.
func show_sun(sun: Vector3) -> void:
	if count == 0:
		return
	var moved := _sun.distance_squared_to(sun) > 1e-7
	if moved:
		_sun = sun
		_light.set_shader_parameter("to_sun", sun)
	var left := RAYS
	for step in count:
		var i := (_turn + step) % count
		if _seen_sun[i].distance_squared_to(sun) < 2.5e-5:       # about a third of a degree
			continue
		_seen_sun[i] = sun
		var reach := 0.0 if _covered[i] or _ways[i].dot(sun) < 0.08 else _follow(_places[i], _ways[i], sun)
		if reach > 0.0:
			left -= 1
		if reach != _reach[i]:
			_reach[i] = reach
			_beams.set_instance_custom_data(i, Color(_sizes[i], reach, 0.0, 0.0))
		_place_spot(i)
		if left == 0:
			_turn = i + 1
			return
	if moved:
		for i in count:
			if _reach[i] > 0.0:
				_place_spot(i)


## How far the light gets inside. 0 if something is in the way.
func _follow(from: Vector3, way: Vector3, sun: Vector3) -> float:
	if _nearest(_outside, from + way * 0.06, from + sun * 40.0) < INF:
		return 0.0
	# First to the far wall, then to whatever stands before it.
	var far := 0.10
	while far < LONGEST and hull.is_within(from - sun * far):
		far += 0.15
	var near := far - 0.15
	for i in 5:
		var half := (near + far) * 0.5
		if hull.is_within(from - sun * half):
			near = half
		else:
			far = half
	far = minf(far, _nearest(_inside, from - way * 0.002, from - sun * far))
	return far if far > 0.07 else 0.0


func _nearest(things: Array[Dictionary], from: Vector3, to: Vector3) -> float:
	var least := INF
	for thing in things:
		if not (thing.box as AABB).intersects_segment(from, to) or not (thing.node as Node3D).is_visible_in_tree():
			continue
		var back: Transform3D = thing.back
		var found: Dictionary = (thing.mesh as TriangleMesh).intersect_segment(back * from, back * to)
		if not found.is_empty():
			least = minf(least, from.distance_to(back.affine_inverse() * (found.position as Vector3)))
	return least


## The bright patch where the light lands.
func _place_spot(which: int) -> void:
	var spot := _spots[which]
	var reach := _reach[which]
	if reach <= 0.0:
		if spot:
			spot.visible = false
		return
	if spot == null:
		spot = Decal.new()
		spot.texture_albedo = _patch
		spot.texture_emission = _patch
		spot.albedo_mix = 0.0
		spot.cull_mask = 1
		spot.normal_fade = 0.15
		spot.upper_fade = 0.02
		spot.lower_fade = 0.02
		spot.modulate = Color(1.0, 0.93, 0.80)
		add_child(spot)
		_spots[which] = spot
	var hole := _sizes[which] * sqrt(maxf(_ways[which].dot(_sun), 0.05))
	var wide := hole + reach * SUN_WIDE
	spot.visible = true
	spot.size = Vector3(wide * 2.6, 0.34, wide * 2.6)
	spot.emission_energy = 1.7 * pow(hole / wide, 2.0) * smoothstep(0.08, 0.40, _ways[which].dot(_sun))
	var side := _sun.cross(Vector3.BACK).normalized()
	spot.transform = Transform3D(Basis(side, _sun, side.cross(_sun)), _places[which] - _sun * reach)


## Other things hang in the plane now, so the light falls differently.
func swap(old: Array[Node], new: Array[Node]) -> void:
	_to_learn = _to_learn.filter(func(node: Node) -> bool: return node not in old)
	for list: Array[Dictionary] in [_inside, _outside]:
		for i in range(list.size() - 1, -1, -1):
			if list[i].node in old:
				list.remove_at(i)
	_to_learn.append_array(new)
	set_process(true)


## Everything the light can land on, or that shades the plane from outside, gets
## ready a little at a time, so that nobody waits for it. The skin itself is left
## out: its shape comes from the hull.
func _process(_delta: float) -> void:
	var until := Time.get_ticks_usec() + 3000
	while not _to_learn.is_empty() and Time.get_ticks_usec() < until:
		_learn(_to_learn.pop_back())
	if _to_learn.is_empty():
		_seen_sun.fill(Vector3.ZERO)
		set_process(false)


func _learn(node: MeshInstance3D) -> void:
	if node.mesh == null or not node.is_visible_in_tree() or hull.moves(node):
		return
	var look := node.get_active_material(0)
	if look is ShaderMaterial and (look as ShaderMaterial).shader.resource_path.get_file().get_basename() in SKINS \
			and (look as ShaderMaterial).get_shader_parameter("stop_at_skin") != true:
		return
	if look is BaseMaterial3D and (look as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
		return
	var solid := node.mesh.generate_triangle_mesh()
	if solid == null:
		return
	var place := hull.global_transform.affine_inverse() * node.global_transform
	var row := {"node": node, "mesh": solid, "back": place.affine_inverse(), "box": (place * node.get_aabb()).grow(0.01)}
	if node.layers & 1:
		_inside.append(row)
	else:
		_outside.append(row)


# --- shapes ------------------------------------------------------------------

## Jagged tongues of metal in a ring, one unit wide and deep, bent down and inwards.
func _crown() -> ArrayMesh:
	var dice := RandomNumberGenerator.new()
	dice.seed = 7
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var a := 0.0
	var many := 8
	for i in many:
		var wide := TAU / many * dice.randf_range(0.85, 1.15) if i < many - 1 else TAU - a
		var long := dice.randf_range(0.55, 1.0)
		var lean := dice.randf_range(-0.2, 0.2)
		var rows := [[1.36, 0.0, 0.0, 1.0, 0.0], [1.22, -0.45 * long, 0.04, 0.96, 0.35], [1.10, -0.80 * long, 0.22, 0.80, 0.7], [1.02, -long, 0.46, 0.56, 1.0]]
		for r in 3:
			var p: Array[Vector3] = []
			var tips: Array[float] = []
			for row: Array in [rows[r], rows[r + 1]]:
				for edge: float in [row[2], row[3]]:
					var turn: float = a + wide * (edge + lean * float(row[4]))
					p.append(Vector3(cos(turn) * row[0], row[1], sin(turn) * row[0]))
					tips.append(row[4])
			for k: int in [0, 1, 2, 1, 3, 2]:
				st.set_uv(Vector2(0.0, tips[k]))
				st.add_vertex(p[k])
		a += wide
	st.generate_normals()
	return st.commit()


## A flat strip for the beam. The shader puts its corners in place.
func _strip() -> ArrayMesh:
	const PARTS := 12
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in PARTS:
		for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
			st.set_uv(Vector2(corner.x, (i + corner.y) / PARTS))
			st.add_vertex(Vector3(corner.x - 0.5, -(i + corner.y) / PARTS, 0.0))
	return st.commit()


func _draw_patch() -> Texture2D:
	var image := Image.create_empty(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var p := Vector2(x - 31.5, y - 31.5) / 31.5
			var a := p.angle()
			var r := p.length() * 1.3 / (1.0 + 0.12 * sin(a * 5.0 + 1.0) + 0.06 * sin(a * 9.0))
			var glow := 1.0 - smoothstep(0.72, 1.08, r)
			image.set_pixel(x, y, Color(glow, glow, glow, glow))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)
