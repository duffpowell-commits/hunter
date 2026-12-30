## The hand-painted look (shaders/paint.gdshader) for a model with painted textures.
## `look` = shader parameters from a data file; colours may be hex strings.

const PAINT = preload("res://shaders/paint.gdshader")
const WALL = preload("res://shaders/paint_wall.gdshader")


static func material(mesh: Mesh, look: Dictionary = {}, opens := false) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = WALL if opens else PAINT
	var src := mesh.surface_get_material(0) as BaseMaterial3D
	if src != null:
		m.set_shader_parameter("color_tex", src.albedo_texture)
		m.set_shader_parameter("normal_tex", src.normal_texture)
		m.set_shader_parameter("mask_tex", src.roughness_texture if src.roughness_texture != null else src.metallic_texture)
	paint_only(m, look)
	return m


## The painted look over one flat colour or a plain colour map (no normal map, no mask map).
static func plain(tex: Texture2D, look: Dictionary = {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = PAINT
	if tex != null:
		m.set_shader_parameter("color_tex", tex)
	m.set_shader_parameter("mask_tex", _dot(Color(1.0, 0.85, 0.0)))
	m.set_shader_parameter("normal_tex", _dot(Color(0.5, 0.5, 1.0)))
	m.set_shader_parameter("normal_strength", 0.0)
	paint_only(m, look)
	return m


static func _dot(c: Color) -> ImageTexture:
	var im := Image.create(1, 1, false, Image.FORMAT_RGB8)
	im.set_pixel(0, 0, c)
	return ImageTexture.create_from_image(im)


static func paint_only(m: ShaderMaterial, look: Dictionary) -> void:
	for k in look:
		if not str(k).begins_with("_"):
			m.set_shader_parameter(k, Color(str(look[k])) if look[k] is String else look[k])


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


## A flat, unlit painted picture in the world (tools/gen_paint_ui.py), tinted: floor marks, flames, bars.
static func flat(piece: String, tint: Color, billboard := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = load("res://assets/art/ui/%s.png" % piece)
	m.albedo_color = tint
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if billboard:
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.billboard_keep_scale = true
	return m


## A brushed circle on the floor. The paint ends at `radius`, so what's painted is what's hit.
const MARK_EDGE := {"mark": 0.973, "loop": 0.97}


static func ground(piece: String, radius: float, tint: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.orientation = PlaneMesh.FACE_Y
	q.size = Vector2.ONE * radius * 2.0 / float(MARK_EDGE[piece])
	mi.mesh = q
	mi.material_override = flat(piece, tint)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
