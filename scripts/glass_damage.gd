class_name GlassDamage
extends RefCounted
## What bullets do to the glass and to the turrets that stick out of the plane. The
## first round through a pane leaves a hole with cracks round it. More of them near
## the same place knock out pieces, until little is left. The host looks up what a
## round hits, and tells everyone in the same order, so all see the same.

enum {GLASS, METAL}
const SHADERS := ["turret_glass", "dome", "blister", "glass", "armor_glass"]
const IN_ONE_PANE := 16            # as many as cracks.gdshaderinc can show
const MOST := 220                  # for the whole plane
const NEAR := 0.24                 # holes this close to each other break a piece out
const LARGEST := 0.19
const THROUGH := 3.0               # meters a round flies on inside
const GETS_OUT := 0.6              # how often it comes out again on the far side

var hull: Hull
var marks: Array = []              # [frame, place, way out, GLASS or METAL], in the order they came
var _frames: Dictionary = {}       # frame -> the part of the plane it moves with
var _panes: Array[Dictionary] = []
var _shells: Array[Dictionary] = []
var _dents: Array[Node3D] = []
var _dent_look: StandardMaterial3D
var _light_look: StandardMaterial3D


func _init(of: Hull) -> void:
	hull = of
	_frames["hull"] = hull
	for key: String in hull._pivots:
		_frames[key] = hull._pivots[key].base
		_frames[key + " guns"] = hull._pivots[key].guns
	for part: MeshInstance3D in hull.find_children("*", "MeshInstance3D", true, false):
		if part.mesh == null or not part.is_visible_in_tree():
			continue
		var look := part.get_active_material(0) if part.mesh.get_surface_count() > 0 else null
		if look is ShaderMaterial and (look as ShaderMaterial).shader.resource_path.get_file().get_basename() in SHADERS:
			_add_pane(part, look)
		elif _is_shell(part):
			_shells.append(_learn(part))


## The outside of a turret.
func _is_shell(part: MeshInstance3D) -> bool:
	var frame := _frame_of(part)
	if frame == "hull":
		return false
	if part.name == "dome" or frame.begins_with("chin") and part.name == "drab":
		return true
	var above := part.get_parent()
	while above != hull:
		if above.scene_file_path.ends_with("_shell.glb"):
			return true
		above = above.get_parent()
	return false


func _frame_of(part: Node) -> String:
	for key: String in hull._pivots:
		if (hull._pivots[key].guns as Node).is_ancestor_of(part):
			return key + " guns"
		if (hull._pivots[key].base as Node).is_ancestor_of(part):
			return key
	return "hull"


func _learn(part: MeshInstance3D) -> Dictionary:
	var frame := _frame_of(part)
	var place: Transform3D = (_frames[frame] as Node3D).global_transform.affine_inverse() * part.global_transform
	return {"frame": frame, "node": part, "place": place, "back": place.affine_inverse(), "box": place * part.get_aabb(), "solid": part.mesh.generate_triangle_mesh()}


func _add_pane(part: MeshInstance3D, look: ShaderMaterial) -> void:
	var pane := _learn(part)
	if pane.solid == null:
		return
	# Panes that are one with the skin are cut from it by a picture, so asking the
	# mesh is not enough there.
	pane.cut = look.shader.resource_path.ends_with("/glass.gdshader")
	pane.look = look.duplicate()
	if look.shader.resource_path.ends_with("armor_glass.gdshader"):
		pane.look.set_shader_parameter("bulletproof", true)
	part.material_override = pane.look
	pane.shots = PackedVector4Array()
	pane.ways = PackedVector3Array()
	_panes.append(pane)


# --- the host's side ---------------------------------------------------------

## What a round on its way from a to b does to glass and turrets: where it comes in
## (at), and the marks it leaves. Empty if it hits none.
func strike(a: Vector3, b: Vector3) -> Dictionary:
	var first := _nearest(a, b, false)
	if first.is_empty():
		return {}
	var out := {"at": first.at, "frame": first.frame, "marks": [first.mark], "metal": first.mark[3] == METAL}
	var way := (b - a).normalized()
	if first.stops or randf() > GETS_OUT:
		return out
	var on: Vector3 = first.at + way * 0.12
	var again := _nearest(on, on + way * THROUGH, true)
	if not again.is_empty():
		out.marks.append(again.mark)
	return out


func _nearest(a: Vector3, b: Vector3, only_glass: bool) -> Dictionary:
	var best := {}
	var least := INF
	var to := hull.global_transform.affine_inverse()
	var seen := {}
	for thing: Dictionary in (_panes if only_glass else _panes + _shells):
		if not seen.has(thing.frame):
			var place: Transform3D = to * (_frames[thing.frame] as Node3D).global_transform
			var back := place.affine_inverse()
			seen[thing.frame] = [place, back * a, back * b]
		var from: Vector3 = seen[thing.frame][1]
		var until: Vector3 = seen[thing.frame][2]
		if (thing.box as AABB).intersects_segment(from, until) == null:
			continue
		var found: Dictionary = (thing.solid as TriangleMesh).intersect_segment(thing.back * from, thing.back * until)
		if found.is_empty():
			continue
		var at: Vector3 = thing.place * (found.position as Vector3)
		var far := from.distance_to(at)
		if far >= least:
			continue
		if thing.get("cut", false) and not _is_pane(at):
			continue
		var out := ((thing.place as Transform3D).basis * (found.normal as Vector3)).normalized()
		if out.dot(until - from) > 0.0:
			out = -out
		least = far
		best = {"at": seen[thing.frame][0] * at, "frame": thing.frame, "mark": [thing.frame, at, out, GLASS if thing.has("shots") else METAL], "stops": thing.has("look") and thing.look.get_shader_parameter("bulletproof") == true}
	return best


## Whether there really is a window in the skin here.
func _is_pane(at: Vector3) -> bool:
	return hull.is_window(at.z, atan2(at.x, at.y - hull.middle(at.z)), 0) and not hull.is_open_window(at)


# --- everyone's --------------------------------------------------------------

## Puts these marks on. Every PC does this in the same order, so they come out the same.
func add(more: Array) -> void:
	for mark: Array in more:
		if marks.size() >= MOST:
			return
		marks.append(mark)
		if mark[3] == GLASS:
			_break(mark[0], mark[1], mark[2])
		else:
			_dent(mark[0], mark[1], mark[2])


func _break(frame: String, at: Vector3, out: Vector3) -> void:
	for pane: Dictionary in _panes:
		if pane.frame != frame or not (pane.box as AABB).grow(0.03).has_point(at):
			continue
		var shots: PackedVector4Array = pane.shots
		var here: Vector3 = pane.back * at
		var near := 0
		var closest := -1
		var least := INF
		for i in shots.size():
			var far := here.distance_to(Vector3(shots[i].x, shots[i].y, shots[i].z))
			near += 1 if far < NEAR else 0
			if far < least:
				least = far
				closest = i
		var dice := fposmod(sin(here.dot(Vector3(12.99, 78.23, 37.72))) * 43758.5, 1.0)
		# One in eight is a cannon shell.
		var wide := lerpf(0.0065, 0.010, dice) if near == 0 else (lerpf(0.030, 0.055, dice) if near == 1 else lerpf(0.075, 0.125, dice))
		if dice > 0.875:
			wide = maxf(wide, 0.070)
		if least < 0.05 or shots.size() >= IN_ONE_PANE:
			shots[closest].w = minf(maxf(shots[closest].w + 0.030, wide), LARGEST)
		else:
			shots.append(Vector4(here.x, here.y, here.z, wide))
			pane.ways.append(((pane.back as Transform3D).basis * out).normalized())
		pane.shots = shots
		_show(pane)


func _show(pane: Dictionary) -> void:
	var full: PackedVector4Array = pane.shots.duplicate()
	full.resize(IN_ONE_PANE)
	pane.look.set_shader_parameter("shots", full)
	var ways: PackedVector3Array = pane.ways.duplicate()
	ways.resize(IN_ONE_PANE)
	pane.look.set_shader_parameter("shot_ways", ways)
	pane.look.set_shader_parameter("shot_count", pane.shots.size())


## How much of the glass that moves with this turret, or round this place, is broken: 0 to 1.
func open_at(frames: Array, place: Vector3, near: float) -> float:
	var out := 0.0
	for pane: Dictionary in _panes:
		if not pane.frame in frames:
			continue
		for shot: Vector4 in pane.shots:
			if pane.frame != "hull" or (pane.place * Vector3(shot.x, shot.y, shot.z)).distance_to(place) < near:
				out += shot.w * shot.w * 30.0
	return minf(out, 1.0)


func clear() -> void:
	marks.clear()
	for pane: Dictionary in _panes:
		if not pane.shots.is_empty():
			pane.shots = PackedVector4Array()
			pane.ways = PackedVector3Array()
			_show(pane)
	for dent in _dents:
		if is_instance_valid(dent):
			dent.queue_free()
	_dents.clear()


# --- holes in a turret's metal -----------------------------------------------------------

func _dent(frame: String, at: Vector3, out: Vector3) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if _dent_look == null:
		_dent_look = _picture(false)
		_light_look = _picture(true)
	var size := 0.055 + 0.035 * fposmod(at.dot(Vector3(131.0, 77.0, 59.0)), 1.0)
	_stick(frame, at + out * 0.0025, out, size, _dent_look)
	# And from inside, where daylight comes in through it.
	for shell: Dictionary in _shells:
		if shell.frame != frame:
			continue
		var from: Vector3 = shell.back * (at - out * 0.16)
		var until: Vector3 = shell.back * (at - out * 0.001)
		var found: Dictionary = (shell.solid as TriangleMesh).intersect_segment(from, until)
		if not found.is_empty():
			_stick(frame, shell.place * (found.position as Vector3) - out * 0.0015, -out, size * 0.8, _light_look)
			return


func _stick(frame: String, at: Vector3, out: Vector3, size: float, look: Material) -> void:
	var node := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	node.mesh = quad
	node.material_override = look
	node.layers = Hull.OUTSIDE_LAYER
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = 60.0
	(_frames[frame] as Node3D).add_child(node)
	var up := Vector3.UP if absf(out.y) < 0.9 else Vector3.RIGHT
	node.transform = Transform3D(Basis.looking_at(-out, up) * Basis(Vector3.BACK, at.dot(Vector3(97.0, 53.0, 71.0))), at)
	_dents.append(node)


## A torn hole: black from outside, and from inside bright with the sky behind it.
func _picture(lit: bool) -> StandardMaterial3D:
	const WIDE := 96
	var image := Image.create_empty(WIDE, WIDE, false, Image.FORMAT_RGBA8)
	var glow := Image.create_empty(WIDE, WIDE, false, Image.FORMAT_RGB8)
	for y in WIDE:
		for x in WIDE:
			var p := (Vector2(x, y) + Vector2(0.5, 0.5)) / WIDE * 2.0 - Vector2.ONE
			var a := p.angle()
			var r := p.length() / (1.0 + 0.15 * sin(a * 5.0 + 1.0) + 0.09 * sin(a * 9.0) + 0.05 * sin(a * 17.0 + 2.0))
			var color := Color(0.012, 0.012, 0.012, 1.0)
			if r > 0.34:
				var bright := 0.42 + 0.30 * sin(a * 11.0) * sin(a * 4.0 + 0.7)
				color = Color(bright, bright, bright * 0.97, 1.0).lerp(Color(0.10, 0.09, 0.08, 0.7), smoothstep(0.42, 0.56, r))
				color.a *= 1.0 - smoothstep(0.55, 0.92, r)
			image.set_pixel(x, y, color)
			glow.set_pixel(x, y, Color(0.72, 0.82, 0.95) if lit and r < 0.33 else Color.BLACK)
	image.generate_mipmaps()
	glow.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(image)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.metallic = 0.4
	m.roughness = 0.5
	if lit:
		m.emission_enabled = true
		m.emission_texture = ImageTexture.create_from_image(glow)
		m.emission_energy_multiplier = 1.6
	return m
