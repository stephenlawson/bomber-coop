class_name SceneryModels
extends RefCounted
## The airfield and harbor models, painted for prop.gdshader. Most were made with
## ChatGPT, and tools/prepare_scenery.py makes the files. The jeep and the trucks
## come from tools/build_vehicles.py. The name of each piece's material says which
## paint it gets.

const K := preload("res://scripts/scenery_kit.gd")

static var paints := {
	"green": K.look(0.082, 0.088, 0.046), "edge": K.look(0.115, 0.120, 0.070), "rim": K.look(0.070, 0.072, 0.045),
	"ivory": K.look(0.55, 0.54, 0.48), "glass": K.look(0.045, 0.055, 0.058, K.GLASS), "pane": K.look(0.075, 0.085, 0.085, K.GLASS), "belt": K.look(0.170, 0.140, 0.085, K.CANVAS),
	"steel": K.look(0.26, 0.26, 0.25, K.METAL), "cloth": K.look(0.150, 0.140, 0.082, K.CANVAS), "black": K.look(0.018, 0.018, 0.018),
	"ink": K.look(0.028, 0.030, 0.030), "red": K.look(0.230, 0.030, 0.018), "rubber": K.look(0.022, 0.021, 0.020, K.RUBBER),
	"wood": K.look(0.180, 0.140, 0.095, K.WOOD), "seam": K.look(0.130, 0.140, 0.125), "yellow": K.look(0.420, 0.250, 0.035),
	"brass": K.look(0.300, 0.200, 0.070, K.METAL), "worn": K.look(0.190, 0.185, 0.170, K.METAL), "alloy": K.look(0.300, 0.305, 0.300, K.METAL),
	"khaki": K.look(0.250, 0.215, 0.145, K.CANVAS), "copper": K.look(0.190, 0.080, 0.035, K.METAL), "brown": K.look(0.120, 0.062, 0.035),
	"boot": K.look(0.095, 0.060, 0.036, K.CANVAS), "blued": K.look(0.045, 0.047, 0.052, K.METAL),
	"white": K.look(0.46, 0.45, 0.40), "lamp": K.look(0.42, 0.42, 0.40, K.METAL),
	"tarp": K.look(0.120, 0.114, 0.066, K.CANVAS), "redlamp": K.look(0.075, 0.010, 0.008, K.GLASS), "mirror": K.look(0.200, 0.225, 0.235, K.GLASS), "rust": K.look(0.115, 0.058, 0.032),
	"scope": K.look(0.030, 0.080, 0.045, K.GLASS), "veneer": K.look(0.150, 0.105, 0.065, K.WOOD),
}

## Vehicles further away than this, in meters, are drawn from their simple _far files.
const NEAR := 200.0

## These come from tools/build_vehicles.py, with shade and dirt in each corner.
const BUILT := ["jeep", "cargo_truck", "cargo_truck_open", "fuel_truck", "japanese_truck"]

## Where a piece needs another paint than its name suggests.
const OTHERS := {
	"quonset_hut": {"seam": "iron", "alloy": "iron"},
	"control_tower": {"rim": "wood", "seam": "worn"},
	"cargo_ship": {"red": "hull_red", "black": "hull", "ink": "hull", "seam": "deck", "ivory": "house", "wood": "hatch", "copper": "rust"},
	"aa_gun": {"green": "field", "edge": "field_edge", "rim": "field_dark"}, "aa_gun_turn": {"green": "field", "edge": "field_edge", "rim": "field_dark"},
	"aa_gun_barrel": {"green": "field", "edge": "field_edge", "rim": "field_dark"},
	"searchlight": {"green": "field", "edge": "field_edge", "rim": "field_dark"}, "searchlight_yoke": {"green": "field", "edge": "field_edge", "rim": "field_dark"},
	"searchlight_drum": {"green": "field", "edge": "field_edge", "rim": "field_dark", "glass": "mirror"},
	"coal_wagon": {"black": "coal", "blued": "coal", "rubber": "coal"},
	"boxcar": {"brown": "wagon", "wood": "wagon"},
	"water_tower": {"brown": "wood", "wood": "old_wood"},
	"fuel_tank": {"green": "tank", "edge": "tank_top", "worn": "tank_top", "rim": "tank_dark", "seam": "tank_top"},
	"hangar": {"green": "hangar", "edge": "hangar_side", "seam": "hangar_roof", "rim": "field_dark", "ivory": "hangar_side"},
	"japanese_truck": {"green": "field", "edge": "field_edge", "rim": "field_dark", "wood": "gray_wood"},
	"fuel_truck": {"red": "hull_red"},
	"gun_director": {"green": "field", "edge": "field_edge", "rim": "field_dark"}, "gun_director_turn": {"green": "field", "edge": "field_edge", "rim": "field_dark"},
	"gun_director_scope": {"green": "field", "edge": "field_edge", "rim": "field_dark", "scope": "glass"},
	"rangefinder": {"green": "field", "edge": "field_edge", "rim": "field_dark"}, "rangefinder_turn": {"green": "field", "edge": "field_edge", "rim": "field_dark"},
	"rangefinder_tube": {"green": "field", "edge": "field_edge", "rim": "field_dark"},
	"dock_crane": {"rim": "crane", "seam": "crane", "ink": "crane"},
}

static var _more := {
	"iron": K.look(0.225, 0.235, 0.220, K.IRON), "hull_red": K.look(0.150, 0.040, 0.026), "hull": K.look(0.026, 0.027, 0.029),
	"deck": K.look(0.115, 0.095, 0.075), "house": K.look(0.42, 0.41, 0.36), "hatch": K.look(0.170, 0.150, 0.115, K.CANVAS),
	"field": K.look(0.105, 0.092, 0.050), "field_edge": K.look(0.150, 0.132, 0.080), "field_dark": K.look(0.070, 0.062, 0.038),
	"coal": K.look(0.017, 0.016, 0.016, K.EARTH), "wagon": K.look(0.125, 0.052, 0.034, K.WOOD), "old_wood": K.look(0.120, 0.090, 0.058, K.WOOD), "gray_wood": K.look(0.118, 0.102, 0.076, K.WOOD),
	"tank": K.look(0.115, 0.120, 0.088), "tank_top": K.look(0.170, 0.172, 0.140), "tank_dark": K.look(0.075, 0.077, 0.060),
	"hangar": K.look(0.105, 0.112, 0.082), "hangar_side": K.look(0.150, 0.150, 0.125), "hangar_roof": K.look(0.175, 0.180, 0.160, K.IRON),
	"mirror": K.look(0.200, 0.225, 0.235, K.GLASS),
	"rust": K.look(0.150, 0.066, 0.032), "crane": K.look(0.075, 0.085, 0.080),
}


static func kit(title: String) -> SceneryKit:
	var out := SceneryKit.new()
	var make := title.trim_suffix("_far")
	var others: Dictionary = OTHERS.get(make, {})
	var root := (load("res://assets/models/site_%s.glb" % title) as PackedScene).instantiate()
	for part: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var key := part.mesh.surface_get_material(0).resource_name
		var arrays := part.mesh.surface_get_arrays(0)
		var corners: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var ways: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		if key == "pane" and make == title:      # clear glass. From afar it is only dark
			for i: int in arrays[Mesh.ARRAY_INDEX]:
				out.panes.append(corners[i])
				out.pane_normals.append(ways[i])
			continue
		var paint: String = others.get(key, key)
		out.paint = _more[paint] if _more.has(paint) else paints[paint]
		if make in BUILT:
			var dirt: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
			for i: int in arrays[Mesh.ARRAY_INDEX]:
				out.grime.append(dirt[i])
		var some := PackedVector3Array()
		var facing := PackedVector3Array()
		for i: int in arrays[Mesh.ARRAY_INDEX]:
			some.append(corners[i])
			facing.append(ways[i])
		out.points.append_array(some)
		out.normals.append_array(facing)
		out._paint(some.size())
	root.free()
	if title == "dock_crane":        # its jib is wanted on the other side
		var around := SceneryKit.new()
		around.add(out, Transform3D(Basis(Vector3.UP, PI)))
		return around
	return out
