class_name Models
extends RefCounted
## Loads the models that tools/prepare_models.py makes and dresses them in
## their textures. Files are matched by material name: b17_hull uses
## b17_hull_color.jpg, b17_hull_rough.jpg and b17_hull_normal.jpg.

const TEXTURES := "res://assets/textures/"

static var _materials: Dictionary = {}


static func texture(title: String) -> Texture2D:
	for ending: String in [".jpg", ".png"]:
		if ResourceLoader.exists(TEXTURES + title + ending):
			return load(TEXTURES + title + ending)
	return null


static func material(title: String) -> Material:
	if title == "airman_face":       # face and hands share one picture
		return material("airman_skin")
	if _materials.has(title):
		return _materials[title]
	if title.begins_with("turret_") or title.begins_with("gear_") and texture(title + "_color") == null and title not in ["gear_lens"]:
		return material("b29_parts")
	var glass := texture(title + "_glass")
	var out: Material
	if title.begins_with("b29_skin_"):
		var m := ShaderMaterial.new()
		var paint := title.replace("skin_", "")
		m.shader = preload("res://shaders/airframe.gdshader")
		m.set_shader_parameter("color_map", texture(paint + "_color"))
		m.set_shader_parameter("rough_map", texture(paint + "_rough"))
		m.set_shader_parameter("normal_map", texture(paint + "_normal"))
		m.set_shader_parameter("glass_map", texture("b29_cut"))
		m.set_shader_parameter("tail_map", texture("b29_tail_cut"))
		m.set_shader_parameter("cut_by_place", true)
		out = m
	elif title in ["b29_glass", "b29_dome", "zero_glass"]:
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/dome.gdshader")
		out = m
	elif glass:
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/airframe.gdshader")
		m.set_shader_parameter("color_map", texture(title + "_color"))
		m.set_shader_parameter("rough_map", texture(title + "_rough"))
		m.set_shader_parameter("normal_map", texture(title + "_normal"))
		m.set_shader_parameter("glass_map", glass)
		out = m
	else:
		var m := StandardMaterial3D.new()
		m.albedo_texture = texture(title + "_color")
		m.roughness = 0.8
		var rough := texture(title + "_rough")
		if rough:
			m.metallic = 1.0
			m.metallic_texture = rough
			m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
			m.roughness = 1.0
			m.roughness_texture = rough
			m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		var bumps := texture(title + "_normal")
		if bumps:
			m.normal_enabled = true
			m.normal_texture = bumps
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		if title == "b29_nac_top":      # the file has no metal map for this one
			m.metallic = 0.9
			m.roughness = 0.3
		if title.begins_with("zero_") and rough == null:
			m.roughness = 0.52
			m.metallic_specular = 0.45
		if title in ["gear_leather", "gear_straps"]:
			m.albedo_color = Color(0.62, 0.72, 0.66)    # worn brown, not red
		if title.begins_with("browning"):
			m.metallic = 0.45       # otherwise nearly black in the dim cabin
			m.albedo_color = Color(1.5, 1.5, 1.5)
		if title == "gear_lens":
			m.albedo_color = Color(0.035, 0.04, 0.045)
			m.roughness = 0.08
			m.metallic_specular = 0.8
		out = m
	_materials[title] = out
	return out


## A fresh copy of a model, ready to add to the scene.
static func make(title: String) -> Node3D:
	var node: Node3D = (load("res://assets/models/%s.glb" % title) as PackedScene).instantiate()
	for part: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		for i in part.mesh.get_surface_count():
			part.set_surface_override_material(i, material(part.mesh.surface_get_material(i).resource_name))
	return node
