## The hand-painted look (shaders/paint.gdshader) for a model with painted textures.
## `look` = shader parameters from a data file; colours may be hex strings.

const PAINT = preload("res://shaders/paint.gdshader")


static func material(mesh: Mesh, look: Dictionary = {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = PAINT
	var src := mesh.surface_get_material(0) as BaseMaterial3D
	if src != null:
		m.set_shader_parameter("color_tex", src.albedo_texture)
		m.set_shader_parameter("normal_tex", src.normal_texture)
		m.set_shader_parameter("mask_tex", src.roughness_texture if src.roughness_texture != null else src.metallic_texture)
	for k in look:
		if not str(k).begins_with("_"):
			m.set_shader_parameter(k, Color(str(look[k])) if look[k] is String else look[k])
	return m


## A model file's first mesh and its skin. Kept once loaded: every place has Cain in it, and reading
## his file again at each door is a hitch.
static var _kept := {}


static func mesh_of(path: String) -> MeshInstance3D:
	if not _kept.has(path):
		var root := (load(path) as PackedScene).instantiate()
		var src := root.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
		_kept[path] = [src.mesh, src.skin]
		root.free()
	var mi := MeshInstance3D.new()
	mi.mesh = _kept[path][0]
	mi.skin = _kept[path][1]
	return mi
