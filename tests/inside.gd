extends Node
## Looks for parts of the cabin that stick out through the skin of the plane.
## Needs a window: without one there are no shapes to measure.
##   godot --path . -- --solo --keys=inside [--plane=b17]

const FAR := 0.012          # meters outside that nobody will see
const BLOCK := 0.25         # parts that stick out are listed by place, in blocks this big

var game: Node


func _ready() -> void:
	await get_tree().create_timer(2.0).timeout
	var hull: Hull = game.hull
	var found: Dictionary = {}
	var points := 0
	for node: MeshInstance3D in hull.find_children("*", "MeshInstance3D", true, false):
		if not node.layers & (1 | Hull.SHADED_LAYER) or not node.is_visible_in_tree() or node.mesh == null or _outside(hull, node):
			continue
		var place := hull.global_transform.affine_inverse() * node.global_transform
		for s in node.mesh.get_surface_count():
			for v: Vector3 in node.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
				var p := place * v
				points += 1
				var angle := atan2(p.x, p.y - hull.middle(p.z))
				var skin := hull.skin(p.z, angle)
				var middle := Vector2(0, hull.middle(p.z))
				var out := Vector2(p.x, p.y).distance_to(middle) - Vector2(skin.x, skin.y).distance_to(middle)
				if out < FAR or hull.is_window(p.z, angle, 2) or hull._by_turret(p) or not _has_skin(hull, p):
					continue
				var key := "%s %s" % [node.get_path(), (p / BLOCK).round() * BLOCK]
				if not found.has(key) or found[key][0] < out:
					found[key] = [out, p, node.get_path()]
	var worst := found.values()
	worst.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for one: Array in worst.slice(0, 60):
		print("  %.3f m at %s  %s" % [one[0], one[1], str(one[2]).trim_prefix(str(hull.get_path()))])
	print("%s  nothing inside sticks out of the plane, %d places, %d points measured" % ["PASS" if worst.is_empty() and points > 0 else "FAIL", worst.size(), points])
	get_tree().quit(0 if worst.is_empty() and points > 0 else 1)


## Guns and their posts reach through their windows, and the model's own skin and propellers are where they should be.
func _outside(hull: Hull, node: Node) -> bool:
	if node.get_parent() == hull and (node as MeshInstance3D).get_aabb().get_longest_axis_size() > 0.0 and absf((node as Node3D).position.x) > 2.0:
		return true
	if hull.is_ancestor_of(node) and node.name.begins_with("prop_") and absf(hull.to_local((node.get_parent() as Node3D).global_position).z - 1.77) < 0.02 and hull.title == "b17":
		return true
	if node.get_parent().has_meta("reaches_out"):      # the guns in the nose of the B-17
		return true
	for model: String in ["b17", "b29"]:
		if hull.has_node(model) and hull.get_node(model).is_ancestor_of(node):
			return true
	for pivot: Dictionary in hull._pivots.values():
		for part: Variant in pivot.values():
			if part is Node and (part == node or (part as Node).is_ancestor_of(node)):
				return true
	return false


func _has_skin(hull: Hull, p: Vector3) -> bool:
	var rows: Dictionary = hull.shape()
	return p.z > float(rows.first) and p.z < float(rows.first) + float(rows.step) * (rows.rows.size() - 1)
