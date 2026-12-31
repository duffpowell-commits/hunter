extends Node3D
## A hand-painted place, built from data/rooms/<id>.json: painted models, lights and air. No rules and
## no collisions in here: the arena keeps its own solid boxes, unseen, and the pieces stand where they
## are (tests/run_tests.gd checks that each solid has something painted on it).
## Reusable: any arena can call PaintedRoom.new().build("<id>").
##
##   "pieces": [{"mesh": "pew", "at": [[x, y, z, yaw, size, mirror], ...], "paint": {...}, "shadow": true}]
##             yaw in degrees; size and mirror (-1) are optional. "chunk": 6.0 draws floor tiles in 6 m
##             patches, one draw a patch, so a patch is only lit by the lamps that reach it
##   "paint":  shader settings every piece shares (shaders/paint.gdshader); a piece's own win
##   "kit":    the folder under assets/models the pieces come from ("pews" when left out)
##   "bands":  on a piece or a light: the only looks of the place that show it (set_band; the lair's three)
##   "lights": [{"kind": "moon|spot|glow", "at": [..], "to": [..], "color", "energy", "range", "angle",
##             "shadow": true}]; "lamps": false on LOW graphics drops the glows and every shadow

const Paint = preload("res://scripts/paint.gd")
const MODELS := "res://assets/models/"
const TALL := 1.3                      # metres: a piece that reaches this high can hide a fighter
const SEE_MAX := 8                     # as many people as shaders/paint_wall.gdshader has room for
const SEE_WIDE := 1.5                  # metres from the middle of a person to the edge of the hole

var cfg: Dictionary
var _by_band: Array[Array] = []        # [node, [bands it shows in]]
var solids: Array[AABB] = []           # where the painted pieces stand (tests read it)
var tall: Array[MeshInstance3D] = []   # pieces that open up in front of a fighter
var _opening: Array[ShaderMaterial] = []


func build(id: String, low: bool) -> void:
	name = "PaintedRoom"
	cfg = JSON.parse_string(FileAccess.get_file_as_string("res://data/rooms/%s.json" % id))
	var kit := MODELS + str(cfg.get("kit", "pews")) + "/"
	for p: Dictionary in cfg.pieces:
		var look: Dictionary = cfg.paint.duplicate()
		look.merge(p.get("paint", {}), true)
		var mat: ShaderMaterial
		if p.has("chunk"):
			_patches(p, look, kit)
			continue
		for a: Array in p.at:
			var mi := Paint.mesh_of(kit + str(p.mesh) + ".glb")
			if mat == null:
				var opens: bool = p.at.any(func(b: Array): return b[1] + mi.get_aabb().end.y * (float(b[4]) if b.size() > 4 else 1.0) > TALL)
				mat = Paint.material(mi.mesh, look, opens)
				if opens:
					_opening.append(mat)
			mi.material_override = mat
			mi.position = Vector3(a[0], a[1], a[2])
			mi.rotation.y = deg_to_rad(float(a[3]) if a.size() > 3 else 0.0)
			mi.scale = Vector3.ONE * (float(a[4]) if a.size() > 4 else 1.0)
			if a.size() > 5:
				mi.scale.x *= float(a[5])
			if p.get("shadow", false) != true:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.name = str(p.mesh).to_pascal_case()
			add_child(mi, true)
			solids.append(mi.transform * mi.get_aabb())
			if mat.shader == Paint.WALL:
				tall.append(mi)
			if p.has("bands"):
				_by_band.append([mi, p.bands])
	for l: Dictionary in cfg.lights:
		if low and l.kind == "glow":
			continue
		var lamp := _light(l, low)
		add_child(lamp, true)
		if l.has("bands"):
			_by_band.append([lamp, l.bands])


## The people the camera must be able to see, nearest to the fight first: walls and pillars open up in
## front of them. Called every frame by the arena; looks only.
func see(people: Array) -> void:
	var at: Array[Vector4] = []
	for who: Node3D in people:
		if at.size() < SEE_MAX and is_instance_valid(who):
			var p := who.global_position + Vector3(0, 1.2, 0)      # a little over the middle: warnings hang above
			at.append(Vector4(p.x, p.y, p.z, SEE_WIDE))
	var n := at.size()
	at.resize(SEE_MAX)
	for m in _opening:
		m.set_shader_parameter("see", at)
		m.set_shader_parameter("see_n", n)


## Shows the pieces and lights of one look, hides the others'.
func set_band(b: int) -> void:
	for pair in _by_band:
		pair[0].visible = pair[1].any(func(k): return int(k) == b)


func _patches(p: Dictionary, look: Dictionary, kit: String) -> void:
	var src := Paint.mesh_of(kit + str(p.mesh) + ".glb")
	var mat := Paint.material(src.mesh, look)
	var size := float(p.chunk)
	var spots := {}
	for a: Array in p.at:
		var key := Vector2i(floori(float(a[0]) / size), floori(float(a[2]) / size))
		var t := Transform3D(Basis(Vector3.UP, deg_to_rad(float(a[3]) if a.size() > 3 else 0.0)), Vector3(a[0], a[1], a[2]))
		spots[key] = spots.get(key, []) + [t]
	for key: Vector2i in spots:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = src.mesh
		mm.instance_count = spots[key].size()
		for i in mm.instance_count:
			mm.set_instance_transform(i, spots[key][i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.name = str(p.mesh).to_pascal_case()
		add_child(mi, true)
	src.free()


func _light(l: Dictionary, low: bool) -> Light3D:
	var out: Light3D
	match str(l.kind):
		"moon":
			var d := DirectionalLight3D.new()
			d.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
			d.directional_shadow_max_distance = float(l.get("range", 18.0))
			out = d
		"spot":
			var s := SpotLight3D.new()
			s.spot_range = float(l.range)
			s.spot_angle = float(l.angle)
			s.spot_attenuation = 0.85
			s.spot_angle_attenuation = 0.75
			out = s
		_:
			var o := OmniLight3D.new()
			o.omni_range = float(l.range)
			o.omni_attenuation = float(l.get("falloff", 1.5))
			out = o
	out.name = str(l.kind).capitalize()
	out.position = Vector3(l.at[0], l.at[1], l.at[2])
	if l.has("to"):
		out.basis = Basis.looking_at(Vector3(l.to[0], l.to[1], l.to[2]) - out.position)
	out.light_color = Color(str(l.color))
	out.light_energy = float(l.energy)
	out.shadow_enabled = not low and l.get("shadow", false) == true
	out.shadow_bias = float(l.get("bias", 0.06))
	out.shadow_normal_bias = float(l.get("normal_bias", 2.2))
	out.shadow_blur = 0.5
	return out


## One painted model on its own (a pickup, a weapon), lit like the room it's in.
## `mesh` may name its own kit: "quarry/sledge".
static func piece(mesh: String, look: Dictionary = {}, kit := "pews") -> MeshInstance3D:
	var mi := Paint.mesh_of(MODELS + (mesh if "/" in mesh else kit + "/" + mesh) + ".glb")
	mi.material_override = Paint.material(mi.mesh, look)
	return mi
