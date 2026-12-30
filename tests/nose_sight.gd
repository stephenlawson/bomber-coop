extends Node
## Swings the sight in the nose of the B-17 as far as it goes and looks for things that
## it or its arm would pass through. Needs a window, like inside.gd.
##   godot --path . -- --solo --plane=b17 --keys=nose_sight

const CELL := 0.02
const CLEAR := 0.008

var game: Node
var _solid := {}        # cells that hold something: [spot, what]


func _ready() -> void:
	await get_tree().create_timer(2.0).timeout
	var hull: HullB17 = game.hull
	var sight: Dictionary = hull._sights.bombardier
	var place: Dictionary = hull.stations.bombardier
	var mine: Array[Node] = [sight.node, sight.arms[0], sight.arms[1]]
	for node: MeshInstance3D in hull.find_children("*", "MeshInstance3D", true, false):
		if node.mesh == null or not node.is_visible_in_tree() or not node.layers & (1 | Hull.SHADED_LAYER) or mine.any(func(one: Node) -> bool: return one.is_ancestor_of(node)):
			continue
		var at := hull.global_transform.affine_inverse() * node.global_transform
		if not (at * node.get_aabb()).intersects(AABB(Vector3(-0.9, -0.40, -12.2), Vector3(1.8, 1.6, 1.8))):
			continue
		for p in _points(node, at):
			if p.z < -10.4 and p.y > -0.37 and Vector3(p.x, 0, p.z).distance_to(Vector3(HullB17.SIGHT_SOCKET.x, 0, HullB17.SIGHT_SOCKET.z)) > 0.075:
				_solid[Vector3i((p / CELL).floor())] = [p, str(hull.get_path_to(node))]
	var parts: Array = []
	for one: Node3D in mine:
		var all := PackedVector3Array()
		for node: MeshInstance3D in one.find_children("*", "MeshInstance3D", true, false):
			all.append_array(_points(node, one.global_transform.affine_inverse() * node.global_transform, false))
		parts.append(all)
	var bad := 0 if not _solid.is_empty() and not parts[0].is_empty() else 1
	var worst := {}
	for i in 13:
		var line := ""
		for k in 7:
			var look := Vector2(lerpf(-place.turns, place.turns, i / 12.0), lerpf(place.down, place.up, k / 6.0))
			hull.update_stations({"bombardier": look}, {}, {}, "bombardier", 0.0)
			var near := 0.05
			for n in parts.size():
				var turn: Transform3D = (mine[n] as Node3D).transform
				for p: Vector3 in parts[n]:
					var hit := _near(turn * p, near)
					if not hit.is_empty():
						near = hit[0]
						worst[Vector2i(i, k)] = [near, ["sight", "lower arm", "upper arm"][n], hit[1], hit[2], look]
			line += "%6.1f" % (near * 100.0)
			if near < CLEAR:
				bad += 1
		print("  %4.0f degrees: %s" % [rad_to_deg(lerpf(-place.turns, place.turns, i / 12.0)), line])
	for key: Vector2i in worst:
		var one: Array = worst[key]
		if one[0] < CLEAR:
			print("  %s, %.1f cm, %s against %s at %s" % [(one[4] as Vector2 * 57.3).round(), one[0] * 100.0, one[1], one[3], one[2]])
	print("%s  the sight in the nose clears everything, %d of 91 directions do not" % ["FAIL" if bad else "PASS", bad])
	get_tree().quit(1 if bad else 0)


func _near(p: Vector3, least: float) -> Array:
	var out: Array = []
	var cell := Vector3i((p / CELL).floor())
	for x in range(-1, 2):
		for y in range(-1, 2):
			for z in range(-1, 2):
				var one: Array = _solid.get(cell + Vector3i(x, y, z), [])
				if not one.is_empty() and p.distance_to(one[0]) < least:
					least = p.distance_to(one[0])
					out = [least, one[0], one[1]]
	return out


## Spots about a centimeter apart on all its faces.
func _points(node: MeshInstance3D, at: Transform3D, nose := true) -> PackedVector3Array:
	var out := PackedVector3Array()
	var faces := node.mesh.get_faces()
	for i in range(0, faces.size(), 3):
		var a := at * faces[i]
		var b := at * faces[i + 1]
		var c := at * faces[i + 2]
		if nose and (a.z > -10.3 or a.distance_to(Vector3(0, 0, -11.0)) > 2.2):
			continue
		var many := clampi(ceili(maxf(a.distance_to(b), maxf(b.distance_to(c), c.distance_to(a))) / 0.011), 1, 90)
		for u in many + 1:
			for v in many + 1 - u:
				out.append(a + (b - a) * u / many + (c - a) * v / many)
	return out
