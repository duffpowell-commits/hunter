extends Node
## Cain's four forms on ONE rig (HUNTER-RIG-001 prototype, Dec 3 2026; isolated, nothing live uses it).
## Dresses a Character3D (the shared UE5-named mannequin, real clips) as Cain from the approved v5
## reference and drives every layer from one form value f (scripts/proto/cain_forms_rules.gd):
##   1 HUMAN: worn brown bomber, grey tee, dark jeans, scuffed sneakers, dark wavy hair, amber eyes.
##      His shadow already has horns (owner note: horns show in shadow/reflection early).
##   2 TRANSITION: ram horns push out of the hair, gold cracks across face/neck/hands, a too-wide
##      sharp grin, posture going.
##   3 TRUE DEMON: the outfit rewoven as thorned bark strands with gold filaments, longer frame, big
##      back-curving horns, a toothed maw for a face, amber eyes across the body, thin gold halo
##      arcs, talons rooting into the floor.
##   4 EMOTIONAL BREAK: a huge faceless mass of feather/blade strands, many maws and eyes, concentric
##      gold rings; the man barely readable.
## v5 refinement (Dec 3): the human guise is a modelled mesh, assets/models/cain_v5.glb (built in
## Blender by tools/blender/build_cain_v5.py; free, original face). It is skinned to the SAME
## skeleton node the clips, foot IK and look-at drive: only the mannequin's surface is swapped.
## Its face has shape keys "strained" and "grin"; the bomber has real collar, cuffs, hem and pocket.
## The demon layers stay procedural: shaders + MultiMesh "leaves" parented to bones (feathers, bark
## strands, eyes, maws). No paid assets, no generated images.
##   var rig := CainRig.new(); add_child(rig); rig.setup(hero); rig.set_form(1.5)

const Rules = preload("res://scripts/proto/cain_forms_rules.gd")
const Posture = preload("res://scripts/proto/cain_posture.gd")
const BODY = preload("res://shaders/proto/cain_body.gdshader")
const HORN = preload("res://shaders/proto/cain_horn.gdshader")
const HORN_INK = preload("res://shaders/proto/cain_horn_ink.gdshader")
const LEAF = preload("res://shaders/proto/cain_leaf.gdshader")
const RING = preload("res://shaders/proto/cain_ring.gdshader")
const OUTLINE = preload("res://shaders/outline.gdshader")

## Outfit zones (CUSTOM0.w in the body shader) and their colours, from the v5 sheet.
enum Zone { SKIN, HAIR, JACKET, RIB, TEE, JEANS, SNEAKER, SOLE, ZIP, EYE, MOUTH, TEETH, BROW, PUPIL, LIP, SCLERA }
const MODEL := "res://assets/models/cain_v5.glb"
const BLEND_STRAINED := "strained"
const BLEND_GRIN := "grin"
const ZONE_COLOR := {
	Zone.SKIN: Color("b58f79"), Zone.HAIR: Color("2c201a"), Zone.JACKET: Color("4a3529"),
	Zone.RIB: Color("30241e"), Zone.TEE: Color("5e5954"), Zone.JEANS: Color("323743"),
	Zone.SNEAKER: Color("66544a"), Zone.SOLE: Color("aaa290"), Zone.ZIP: Color("a07c3c"),
	Zone.EYE: Color("d48a26"), Zone.MOUTH: Color("2a0c0e"), Zone.TEETH: Color("e0d6bc"),
	Zone.BROW: Color("221a15"), Zone.PUPIL: Color("070606"), Zone.LIP: Color("9a7268"),
	Zone.SCLERA: Color("d6cbb8"),
}
enum Kind { BLADE, EYE, MAW, HAIR, BARK }   # BLADE is drawn as a dark feather (v5 refinement)
const HORN_ROOT := Vector3(0.062, 1.765, 0.02)   # skeleton space, inside the hair (his left; x flips)
const HORN_TILT := 0.32                          # radians the horn plane leans outward
## Gold arcs (v5 refinement: restrained, thin, partial): [most of the circle shown, radius at the
## demon, radius at the break]. Three, the last tilted like an orbit.
const RING_SIZES := [[0.42, 0.22, 0.75], [0.30, 0.28, 1.05], [0.24, 0.32, 0.6]]

var hero: Node3D                 # the Character3D being dressed
var modelled := true             # false = the old recoloured mannequin (kept for A/B renders)
var face: MeshInstance3D         # the modelled Cain mesh (null when not modelled)
var expression := ""             # "" = follow the form; "neutral" / "strained" / "grin" pins it
var cfg := Rules.DEFAULTS.duplicate()
var form := -1.0
var lay := {}
var body_mat: ShaderMaterial
var horn_nodes := []             # [visible MeshInstance3D, shadow-only MeshInstance3D] per side
var horn_mats := []              # every horn material (visible, ink, shadow), uniforms set together
var leaf_mat: ShaderMaterial
var leaves := {}                 # bone name -> MultiMeshInstance3D
var leaf_specs := {}             # bone name -> Array of instance dictionaries (tests read these)
var rings := []                  # [MeshInstance3D, ShaderMaterial, small radius, big radius]
var ring_root: Node3D
var posture: SkeletonModifier3D
var horn_len_scale := 1.0
var _spin := 0.0
var _frames := {}


func setup(h: Node3D, use_model := true) -> void:
	hero = h
	modelled = use_model
	if modelled:
		_wear_model()
	_bake_outfit()
	_build_horns()
	_build_leaves()
	_build_rings()
	posture = Posture.new()
	posture.name = "CainPosture"
	hero.skeleton.add_child(posture)    # added last, so it runs after the clips, IK and look-at
	set_form(0.0)


func _process(dt: float) -> void:
	_spin += dt
	for i in rings.size():
		var m: ShaderMaterial = rings[i][1]
		m.set_shader_parameter("offset", _spin * (0.05 + 0.03 * i) * (1.0 if i % 2 == 0 else -1.0))


## Puts every layer at form f (0..3). Smooth in f, so calling it every frame never pops.
func set_form(f: float) -> void:
	form = f
	lay = Rules.layers(f, cfg)
	body_mat.set_shader_parameter("crack", lay.crack)
	body_mat.set_shader_parameter("bark", lay.bark)
	body_mat.set_shader_parameter("hair", lay.hair)
	body_mat.set_shader_parameter("rim_strength", (1.2 - 0.75 * float(lay.bark)) * lay.rim)   # v5: the demon gets a quiet rim, not a gold outline
	for i in horn_nodes.size():
		var pair: Array = horn_nodes[i]
		for j in 2:
			var m: ShaderMaterial = (pair[j] as MeshInstance3D).material_override
			var g: float = lay.horn if j == 0 else maxf(lay.horn, lay.horn_shadow)
			m.set_shader_parameter("grow", g)
			(pair[j] as MeshInstance3D).visible = g > 0.001     # a clean shadow at rest: nothing cast
			m.set_shader_parameter("sweep", lay.sweep)
			m.set_shader_parameter("scale_len", horn_len_scale)
			if m.next_pass != null:
				m.next_pass.set_shader_parameter("grow", lay.horn)
				m.next_pass.set_shader_parameter("sweep", lay.sweep)
				m.next_pass.set_shader_parameter("scale_len", horn_len_scale)
	for m in horn_mats:
		(m as ShaderMaterial).set_shader_parameter("gilt", lay.bark)
	leaf_mat.set_shader_parameter("form", f)
	for bone in leaves:
		var span: Vector2 = (leaves[bone] as Node).get_meta("span")
		(leaves[bone] as Node3D).visible = f > span.x and f < span.y
	leaf_mat.set_shader_parameter("eye_glow", 0.25 + 0.75 * lay.crack)
	body_mat.set_shader_parameter("eye_glow", 0.15 + 0.9 * lay.crack)
	var sx := 1.0 - 0.07 * float(lay.stretch) + 0.12 * float(lay.mass)
	var sy := 1.0 + 0.13 * float(lay.stretch) + 0.08 * float(lay.mass)
	hero.model.scale = Vector3(sx, sy, sx)
	_set_face()
	posture.hunch = lay.hunch
	posture.look_up = lay.grin * (1.0 - float(lay.maw))
	posture.slump = lay.mass
	for r in rings:
		var mi: MeshInstance3D = r[0]
		var a: float = float(lay.halo) * lerpf(0.55, 1.0, lay.mass) * float(r[4])
		mi.visible = a > 0.001
		(r[1] as ShaderMaterial).set_shader_parameter("arc", a)
		var rad: float = lerpf(r[2], r[3], lay.mass)
		mi.scale = Vector3.ONE * rad
		mi.position = Vector3(0, lerpf(1.80, 1.25, lay.mass), lerpf(-0.10, -0.05, lay.mass))


# ---------------------------------------------------------------- the modelled v5 mesh

## Puts cain_v5.glb's mesh on the hero's own skeleton and hides the mannequin's. Bind poses are
## rebuilt by bone NAME from that skeleton's rest, so the clips, foot IK and look-at drive it
## exactly as they drive the mannequin (the GLB's rest matches it to 1e-6 m; tests check).
func _wear_model() -> void:
	var src: Node = (load(MODEL) as PackedScene).instantiate()
	var smi: MeshInstance3D = src.find_children("*", "MeshInstance3D", true, false)[0]
	var sk: Skeleton3D = hero.skeleton
	var old: MeshInstance3D = null
	for node in hero.model.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.skin != null:
			mi.visible = false
			mi.set_meta("cain_hidden", true)
			old = mi
	face = MeshInstance3D.new()
	face.name = "CainV5"
	face.mesh = smi.mesh
	var skin := Skin.new()
	for i in smi.skin.get_bind_count():
		var bn := String(smi.skin.get_bind_name(i))
		var bi := sk.find_bone(bn)
		skin.add_named_bind(bn, sk.get_bone_global_rest(bi).affine_inverse() if bi >= 0 else Transform3D.IDENTITY)
	face.skin = skin
	face.layers = old.layers if old != null else 1
	(old.get_parent() if old != null else sk).add_child(face)
	face.transform = old.transform if old != null else Transform3D.IDENTITY
	face.skeleton = face.get_path_to(sk)
	src.free()


## The face's shape keys: follows the form (strain, then the grin) unless `expression` pins one.
func _set_face() -> void:
	if face == null:
		return
	var st: float = lay.get("strain", 0.0)
	var gr: float = lay.get("face_grin", 0.0)
	match expression:
		"neutral":
			st = 0.0
			gr = 0.0
		"strained":
			st = 1.0
			gr = 0.0
		"grin":
			st = 0.0
			gr = 1.0
	face.set_blend_shape_value(face.find_blend_shape_by_name(BLEND_STRAINED), st)
	face.set_blend_shape_value(face.find_blend_shape_by_name(BLEND_GRIN), gr)


# ---------------------------------------------------------------- outfit (human guise)

## Recolours the mannequin as v5 Cain: each vertex gets a zone from its bind-pose position and the
## bone that moves it most. A new mesh, so other mannequins (the live hero, foes) are untouched.
func _bake_outfit() -> void:
	body_mat = ShaderMaterial.new()
	body_mat.shader = BODY
	body_mat.set_shader_parameter("rim_color", Color("ffa040"))
	var ink := ShaderMaterial.new()
	ink.shader = OUTLINE
	ink.set_shader_parameter("width_px", hero.outline_px)
	body_mat.next_pass = ink
	for node in hero.model.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.skin == null or mi.has_meta("cain_hidden"):
			continue
		var am := ArrayMesh.new()
		var from_model := mi == face
		for b in mi.mesh.get_blend_shape_count():
			am.add_blend_shape(mi.mesh.get_blend_shape_name(b))
		am.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
		for s in mi.mesh.get_surface_count():
			var arr: Array = mi.mesh.surface_get_arrays(s)
			var src_cols = arr[Mesh.ARRAY_COLOR]
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
			var per := bones.size() / verts.size()
			var cols := PackedColorArray()
			var custom := PackedFloat32Array()
			cols.resize(verts.size())
			custom.resize(verts.size() * 4)
			for v in verts.size():
				var best := 0
				for k in per:
					if weights[v * per + k] > weights[v * per + best]:
						best = k
				var bone := mi.skin.get_bind_name(bones[v * per + best])
				var p := verts[v]
				# The modelled mesh carries its zone in vertex colour red (zone / 15, from Blender).
				var z := int(round((src_cols as PackedColorArray)[v].r * 15.0)) if from_model else zone_of(p, bone)
				cols[v] = _wear(ZONE_COLOR[z], p, z)
				custom[v * 4] = p.x
				custom[v * 4 + 1] = p.y
				custom[v * 4 + 2] = p.z
				custom[v * 4 + 3] = float(z)
			arr[Mesh.ARRAY_COLOR] = cols
			arr[Mesh.ARRAY_CUSTOM0] = custom
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, mi.mesh.surface_get_blend_shape_arrays(s), {},
				Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		mi.mesh = am
		for s in am.get_surface_count():
			mi.set_surface_override_material(s, body_mat)
	var mats: Array[ShaderMaterial] = [body_mat]
	hero._mats = mats              # Character3D's hit flash drives "flash" on these


## Which part of the outfit a bind-pose point belongs to (T-pose, metres, +Z front, +X his left).
static func zone_of(p: Vector3, bone: String) -> int:
	var ax := absf(p.x)
	if bone.begins_with("hand") or bone.begins_with("index") or bone.begins_with("middle") \
			or bone.begins_with("ring") or bone.begins_with("pinky") or bone.begins_with("thumb"):
		return Zone.SKIN
	if bone == "Head" or bone == "neck_01":
		if p.y < 1.475:
			return Zone.RIB                                    # jacket collar
		if p.y > 1.765 or (p.z < -0.02 and p.y > 1.60) or (ax > 0.07 and p.y > 1.69 and p.z < 0.03):
			return Zone.HAIR
		return Zone.SKIN
	if bone.begins_with("lowerarm"):
		return Zone.RIB if ax > 0.665 else Zone.JACKET          # ribbed cuffs at the wrist
	if bone.begins_with("foot") or bone.begins_with("ball"):
		return Zone.SOLE if p.y < 0.035 else Zone.SNEAKER
	if bone.begins_with("thigh") or bone.begins_with("calf"):
		return Zone.JEANS
	if bone == "pelvis":
		if p.y > 0.965 and p.z > 0.0 and ax < 0.10:
			return Zone.TEE                                    # tee hangs below the jacket
		return Zone.RIB if p.y > 0.975 else Zone.JEANS
	# Torso and upper arms: the open bomber over a grey tee, brass zip on each edge.
	if p.z > 0.02 and p.y > 0.98 and p.y < 1.46:
		if ax < 0.075:
			return Zone.TEE
		if ax < 0.088:
			return Zone.ZIP
	if bone == "spine_01" and p.y < 1.035:
		return Zone.RIB                                        # waistband
	return Zone.JACKET


## Hand-painted wear: a little light and dark mottling, faded knees, scuffed toes.
static func _wear(c: Color, p: Vector3, z: int) -> Color:
	var n := sin(p.x * 41.0 + p.y * 23.0) * sin(p.z * 37.0 + p.y * 17.0)
	var k := 1.0 + 0.08 * n
	if z == Zone.JEANS and p.y > 0.42 and p.y < 0.62 and p.z > 0.0:
		k *= 1.18
	if z == Zone.SNEAKER and p.z > 0.12:
		k *= 0.85
	return Color(c.r * k, c.g * k, c.b * k)


# ---------------------------------------------------------------- bone frames

## A node that follows `bone` but whose children are placed in skeleton (bind-pose) space.
func frame(bone: String) -> Node3D:
	if _frames.has(bone):
		return _frames[bone]
	var sk: Skeleton3D = hero.skeleton
	var att := BoneAttachment3D.new()
	att.name = "Cain_" + bone
	att.bone_name = bone
	sk.add_child(att)
	var f := Node3D.new()
	f.transform = sk.get_bone_global_rest(sk.find_bone(bone)).affine_inverse()
	att.add_child(f)
	_frames[bone] = f
	return f


# ---------------------------------------------------------------- horns

func _build_horns() -> void:
	var mesh := _tube_mesh(28, 8)
	for side: float in [1.0, -1.0]:
		var pair := []
		for shadow_only in [false, true]:
			var m := ShaderMaterial.new()
			m.shader = HORN
			m.set_shader_parameter("side", side)
			if not shadow_only:
				var ink := ShaderMaterial.new()
				ink.shader = HORN_INK
				ink.set_shader_parameter("side", side)
				ink.set_shader_parameter("width_px", hero.outline_px)
				m.next_pass = ink
			var mi := MeshInstance3D.new()
			mi.name = ("HornShadow" if shadow_only else "Horn") + ("L" if side > 0 else "R")
			mi.mesh = mesh
			mi.material_override = m
			# The shadow-only twin is the one that casts: so the shadow can show horns first.
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if shadow_only \
				else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.transform = horn_local(side)
			frame("Head").add_child(mi)
			horn_mats.append(m)
			pair.append(mi)
		horn_nodes.append(pair)


## Where a horn's root sits on the head frame (skeleton space), leaning outward.
static func horn_local(side: float) -> Transform3D:
	var b := Basis(Vector3.BACK, -side * HORN_TILT)
	return Transform3D(b, Vector3(HORN_ROOT.x * side, HORN_ROOT.y, HORN_ROOT.z))


## CPU copy of cain_horn.gdshaderinc's centreline: the point at t (0 root..1 tip) in horn space.
static func horn_point(t: float, grow: float, sweep: float, side: float, scale_len: float = 1.0) -> Vector3:
	var u := t * grow
	var L := lerpf(0.30, 0.62, sweep) * scale_len
	var turn := lerpf(4.4, 2.5, sweep)
	var p := Vector3.ZERO
	var steps := 10
	var du := u / float(steps)
	for i in steps:
		var x := (float(i) + 0.5) * du
		var th := turn * (0.55 * x + 0.45 * x * x)
		p += Vector3(side * lerpf(0.30, 0.18, sweep), cos(th), -sin(th)) * du * L
	return p


## World-space points along both horns as they are drawn now (the clipping check reads these).
func horn_world_points(samples: int = 10) -> Array:
	var out := []
	for i in horn_nodes.size():
		var mi: MeshInstance3D = horn_nodes[i][0]
		var side := 1.0 if i == 0 else -1.0
		for k in range(1, samples + 1):
			var t := float(k) / float(samples)
			out.append({"t": t, "p": mi.global_transform * horn_point(t, lay.horn, lay.sweep, side, horn_len_scale)})
	return out


static func _tube_mesh(rings_n: int, sides: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in rings_n + 1:
		var t := float(r) / float(rings_n)
		for s in sides + 1:
			var a := TAU * float(s) / float(sides)
			st.set_uv(Vector2(float(s) / float(sides), t))
			st.set_normal(Vector3(cos(a), 0, sin(a)))
			st.add_vertex(Vector3(cos(a), t, sin(a)))
	for r in rings_n:
		for s in sides:
			var i := r * (sides + 1) + s
			var j := i + sides + 1
			st.add_index(i)
			st.add_index(i + 1)
			st.add_index(j)
			st.add_index(i + 1)
			st.add_index(j + 1)
			st.add_index(j)
	var m := st.commit()
	m.custom_aabb = AABB(Vector3(-1.0, -1.0, -1.0), Vector3(2.0, 2.0, 2.0))   # the shader bends it
	return m


# ---------------------------------------------------------------- leaves: blades, eyes, maws, hair

func _build_leaves() -> void:
	leaf_mat = ShaderMaterial.new()
	leaf_mat.shader = LEAF
	var mesh := _leaf_mesh(10)
	leaf_specs = leaf_layout(modelled)
	for bone in leaf_specs:
		var list: Array = leaf_specs[bone]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = mesh
		mm.instance_count = list.size()
		for i in list.size():
			var d: Dictionary = list[i]
			mm.set_instance_transform(i, leaf_xform(d))
			mm.set_instance_custom_data(i, Color(d.appear, float(d.kind) + 0.5 * float(d.phase) * 0.98, d.curl, d.vanish))
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Leaves_" + bone
		mmi.multimesh = mm
		mmi.material_override = leaf_mat
		# Phone budget: only the big masses (chest, hips) cast shadows; limb/head leaves would add a
		# draw per shadow split each.
		if bone != "spine_03" and bone != "pelvis":
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Bent strips can leave the MultiMesh's own box; keep them from being culled.
		mmi.custom_aabb = AABB(Vector3(-2.5, -2.5, -2.5), Vector3(5, 5, 5))
		# The form range where anything in this group has size: outside it the node is hidden.
		var lo := 99.0
		var hi := -99.0
		for d in list:
			lo = minf(lo, float(d.appear))
			hi = maxf(hi, 99.0 if float(d.vanish) <= 0.0 else float(d.vanish) + 0.4)
		mmi.set_meta("span", Vector2(lo, hi))
		frame(bone).add_child(mmi)
		leaves[bone] = mmi


## A leaf's instance transform: root at d.p, length along d.dir, flat face toward d.face.
static func leaf_xform(d: Dictionary) -> Transform3D:
	var y: Vector3 = (d.dir as Vector3).normalized()
	var x: Vector3 = y.cross(d.face).normalized()
	if x.length() < 0.5:
		x = y.cross(Vector3.UP if absf(y.y) < 0.9 else Vector3.RIGHT).normalized()
	var z := x.cross(y).normalized()
	return Transform3D(Basis(x * float(d.width), y * float(d.len), z * float(d.len)), d.p)


static func _leaf_mesh(segs: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in segs + 1:
		var t := float(i) / float(segs)
		var w := pow(sin(PI * clampf(t * 0.92 + 0.04, 0.0, 1.0)), 0.7) * 0.5
		for sx: float in [-1.0, 1.0]:
			st.set_uv(Vector2(0.5 + sx * 0.5, t))
			st.set_normal(Vector3(0, 0, 1))
			st.add_vertex(Vector3(sx * w, t, 0))
	for i in segs:
		var a := i * 2
		st.add_index(a)
		st.add_index(a + 1)
		st.add_index(a + 2)
		st.add_index(a + 1)
		st.add_index(a + 3)
		st.add_index(a + 2)
	return st.commit()


static func _leaf(p: Vector3, dir: Vector3, face: Vector3, length: float, width: float, kind: int,
		appear: float, vanish := 0.0, curl := 0.0, sway := 0.0, phase := 0.0) -> Dictionary:
	return {"p": p, "dir": dir, "face": face, "len": length, "width": width, "kind": kind,
		"appear": appear, "vanish": vanish, "curl": curl, "sway": sway, "phase": phase}


## Every blade, eye, maw and hair lock, by the bone it rides on. Deterministic (fixed seed), all in
## skeleton bind-pose space. Thresholds are form values: when each one starts to grow in.
## modelled = true: the v5 mesh already has hair, eyes and a mouth, so those leaves are left out.
static func leaf_layout(modelled := true) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var L := {}
	# --- Head: hair + eyes (mannequin fallback only), the face maw, swept crown feathers, brow eyes.
	var head := []
	var hc := Vector3(0, 1.70, -0.005)
	for i in 22:
		var a := TAU * float(i) / 22.0 + rng.randf_range(-0.12, 0.12)
		var up := rng.randf_range(0.25, 0.9)
		var out := Vector3(sin(a) * (1.0 - up * 0.5), up, cos(a) * (1.0 - up * 0.5)).normalized()
		if out.z > 0.5 and out.y < 0.7:
			out = (out + Vector3(0, 0.9, -0.2)).normalized()      # keep the face clear
		var root := hc + out * 0.092
		var flow := Vector3(sin(a) * 0.35, -0.3, -0.8)
		flow = (flow - out * flow.dot(out)).normalized() + out * 0.18
		var lk := _leaf(root, flow, out, rng.randf_range(0.08, 0.11), rng.randf_range(0.075, 0.1),
			Kind.HAIR, -1.0, 1.5, rng.randf_range(0.5, 1.1) * (1.0 if i % 2 == 0 else -1.0), 0.06, rng.randf())
		if not modelled:
			head.append(lk)
	for sx: float in [-1.0, 1.0]:
		if not modelled:
			head.append(_leaf(Vector3(sx * 0.052, 1.705, 0.097), Vector3(-sx, 0, 0), Vector3(0, 0, 1), 0.038,
				0.022, Kind.EYE, -1.0))
	if not modelled:
		head.append(_leaf(Vector3(0.055, 1.632, 0.104), Vector3(-1, 0.05, 0), Vector3(0, 0, 1), 0.11, 0.03,
			Kind.MAW, 0.55, 1.75))                                    # the too-wide grin (the model has its own)
	head.append(_leaf(Vector3(0, 1.585, 0.112), Vector3(0, 1, 0.15), Vector3(0, 0, 1), 0.15, 0.12,
		Kind.MAW, 1.35))                                              # the face becomes a maw
	# Crown: feathers laid back over the skull like a swept mane (not spikes), bark strands beneath.
	var crown := []
	for i in 9:
		var a := lerpf(-1.2, 1.2, float(i) / 8.0)
		var d := Vector3(sin(a) * 0.45, 0.55, -1.0).normalized()
		var root := Vector3(sin(a) * 0.06, 1.79 - absf(a) * 0.03, 0.03 - absf(a) * 0.02)
		var fe := _leaf(root, d, Vector3(sin(a) * 0.4, 1.0, 0.2), rng.randf_range(0.22, 0.3), rng.randf_range(0.06, 0.08),
			Kind.BLADE, 1.45 + float(i % 3) * 0.08, 0.0, 0.9, 0.07, rng.randf())
		head.append(fe)
		crown.append(fe)
		if i % 2 == 0:
			head.append(_leaf(root + Vector3(0, -0.01, -0.01), d.rotated(Vector3.UP, 0.25), Vector3(0, 1, 0), 0.2, 0.03,
				Kind.BARK, 1.5, 0.0, 0.6, 0.05, rng.randf()))
	for sx: float in [-1.0, 1.0]:
		head.append(_on(crown[4 + int(sx) * 2], 0.25, 0.05, 0.03, Kind.EYE, 1.65))      # eyes open in the mane
	L["Head"] = head
	# --- Chest: a mantle of overlapping feathers and bark strands that lies down and back like a
	# cloak (true demon), then the break's great rising mass with eyes and maws grown into it.
	var chest := []
	var mantle := []
	for i in 12:
		var sx := 1.0 if i % 2 == 0 else -1.0
		var y := rng.randf_range(1.25, 1.47)
		var root := Vector3(sx * rng.randf_range(0.05, 0.16), y, rng.randf_range(-0.12, 0.06))
		var d := Vector3(sx * rng.randf_range(0.25, 0.6), rng.randf_range(-0.9, -0.3), rng.randf_range(-0.7, -0.2))
		var kind := Kind.BLADE if i % 3 != 2 else Kind.BARK
		var fe := _leaf(root, d, Vector3(sx * 0.4, 0.3, 1), rng.randf_range(0.26, 0.38),
			rng.randf_range(0.07, 0.1) if kind == Kind.BLADE else 0.035, kind, rng.randf_range(1.45, 1.8), 0.0,
			rng.randf_range(0.4, 0.9), 0.08, rng.randf())
		chest.append(fe)
		mantle.append(fe)
	for i in 6:
		chest.append(_on(mantle[i * 2], rng.randf_range(0.3, 0.6), 0.075, 0.045, Kind.EYE, rng.randf_range(1.45, 1.95)))
	var sternum := _leaf(Vector3(0.0, 1.32, 0.12), Vector3(0.1, -1, 0.1), Vector3(0, 0, 1), 0.3, 0.05, Kind.BARK, 1.6, 0.0, 0.3, 0.0, 0.0)
	chest.append(sternum)
	chest.append(_on(sternum, 0.5, 0.16, 0.07, Kind.MAW, 1.85))     # a maw splits the bark at the sternum
	# The break: big feathers sweep up, out and back from the shoulders, bark strands twist between
	# them, and the eyes and maws open ON the feathers (not floating beside them).
	var mass := []
	for i in 34:
		var a := lerpf(-PI * 0.95, PI * 0.95, float(i) / 33.0) + rng.randf_range(-0.08, 0.08)
		var up := rng.randf_range(0.7, 1.6)
		var d := Vector3(sin(a) * 0.75, up, -absf(cos(a)) * 0.45 - 0.15).normalized()
		var root := Vector3(sin(a) * 0.12, rng.randf_range(1.15, 1.45), -0.05)
		var fe := _leaf(root, d, Vector3(cos(a), 0.0, 0.5), rng.randf_range(0.8, 1.45), rng.randf_range(0.13, 0.21),
			Kind.BLADE, rng.randf_range(2.15, 2.65), 0.0, rng.randf_range(-1.1, -0.4) * signf(sin(a) + 0.01),
			0.14, rng.randf())
		chest.append(fe)
		mass.append(fe)
		if i % 3 == 1:
			chest.append(_leaf(root + Vector3(0, -0.02, -0.02), d.rotated(Vector3.UP, rng.randf_range(-0.2, 0.2)),
				Vector3(cos(a), 0.0, 0.5), rng.randf_range(0.7, 1.1), 0.045, Kind.BARK, rng.randf_range(2.2, 2.6), 0.0,
				rng.randf_range(-1.5, -0.8) * signf(sin(a) + 0.01), 0.1, rng.randf()))
	for i in 5:
		chest.append(_on(mass[3 + i * 6], rng.randf_range(0.35, 0.55), rng.randf_range(0.2, 0.28), rng.randf_range(0.12, 0.16),
			Kind.MAW, rng.randf_range(2.45, 2.7)))
	for i in 16:
		chest.append(_on(mass[(i * 7 + 2) % mass.size()], rng.randf_range(0.3, 0.85), rng.randf_range(0.1, 0.14),
			rng.randf_range(0.055, 0.085), Kind.EYE, rng.randf_range(2.3, 2.85)))
	L["spine_03"] = chest
	# --- Pelvis: bark strands hang (demon), then feathers pour down into the floor (break).
	var hips := []
	for i in 8:
		var a := lerpf(-PI, PI, float(i) / 8.0)
		hips.append(_leaf(Vector3(sin(a) * 0.15, 0.95, cos(a) * 0.1), Vector3(sin(a) * 0.3, -1, cos(a) * 0.2),
			Vector3(sin(a), 0, cos(a)), rng.randf_range(0.3, 0.45), 0.04, Kind.BARK, rng.randf_range(1.6, 1.9),
			0.0, rng.randf_range(0.4, 0.9), 0.06, rng.randf()))
	for i in 16:
		var a := lerpf(-PI, PI, float(i) / 16.0) + rng.randf_range(-0.1, 0.1)
		hips.append(_leaf(Vector3(sin(a) * 0.14, 1.0, cos(a) * 0.1), Vector3(sin(a) * 0.7, -1, cos(a) * 0.5),
			Vector3(sin(a), 0, cos(a)), rng.randf_range(0.9, 1.25), rng.randf_range(0.13, 0.2), Kind.BLADE,
			rng.randf_range(2.2, 2.6), 0.0, rng.randf_range(0.6, 1.2), 0.05, rng.randf()))
	L["pelvis"] = hips
	# --- Limbs: bark strands wind along them, feathers trail back off the forearms, a few eyes sit
	# in the strands; talons on hands and roots on the feet are bark.
	for sx: float in [1.0, -1.0]:
		var s := "_l" if sx > 0 else "_r"
		var fore := []
		for i in 4:
			var x := lerpf(0.48, 0.70, float(i) / 3.0) * sx
			fore.append(_leaf(Vector3(x, 1.46, -0.05), Vector3(sx * 0.7, 0.15, -0.7), Vector3(0, 1, 0.3), 0.22, 0.065,
				Kind.BLADE, rng.randf_range(1.55, 1.85), 0.0, 0.7, 0.08, rng.randf()))
		fore.append(_leaf(Vector3(0.47 * sx, 1.44, 0.03), Vector3(sx, 0.05, 0), Vector3(0, 0.3, 1), 0.26, 0.03,
			Kind.BARK, 1.6, 0.0, 0.3, 0.0, 0.0))
		fore.append(_on(fore[1], 0.2, 0.045, 0.028, Kind.EYE, 1.7))
		fore.append(_on(fore[4], 0.55, 0.04, 0.025, Kind.EYE, 1.8))
		L["lowerarm" + s] = fore
		var upper := []
		upper.append(_leaf(Vector3(0.24 * sx, 1.50, -0.06), Vector3(sx * 0.5, -0.2, -0.8), Vector3(0, 1, 0), 0.24, 0.07,
			Kind.BLADE, 1.6, 0.0, 0.8, 0.1, rng.randf()))
		upper.append(_leaf(Vector3(0.22 * sx, 1.455, 0.04), Vector3(sx, 0.0, 0.05), Vector3(0, 0.3, 1), 0.22, 0.03,
			Kind.BARK, 1.55, 0.0, 0.25, 0.0, 0.0))
		upper.append(_on(upper[1], 0.4, 0.05, 0.03, Kind.EYE, 1.75))
		L["upperarm" + s] = upper
		var hand := []
		for i in 4:
			var z := lerpf(-0.035, 0.035, float(i) / 3.0)
			hand.append(_leaf(Vector3(0.80 * sx, 1.43, z), Vector3(sx, -0.25, 0), Vector3(0, 1, 0), 0.13, 0.025,
				Kind.BARK, 1.4 + float(i) * 0.04, 0.0, -1.1, 0.0))
		L["hand" + s] = hand
		var thigh := []
		thigh.append(_leaf(Vector3(0.14 * sx, 0.82, -0.04), Vector3(sx * 0.4, -1, -0.3), Vector3(sx, 0, 0), 0.28, 0.035,
			Kind.BARK, 1.7, 0.0, 0.6, 0.05, rng.randf()))
		thigh.append(_leaf(Vector3(0.10 * sx, 0.86, 0.07), Vector3(-sx * 0.2, -1, 0.15), Vector3(0, 0, 1), 0.3, 0.03,
			Kind.BARK, 1.75, 0.0, -0.4, 0.04, rng.randf()))
		thigh.append(_on(thigh[1], 0.45, 0.05, 0.03, Kind.EYE, 1.8))
		L["thigh" + s] = thigh
		var calf := []
		for i in 2:
			calf.append(_leaf(Vector3(0.12 * sx, 0.45 - 0.15 * i, -0.04), Vector3(sx * 0.3, -1, -0.4), Vector3(sx, 0, 0),
				0.22, 0.03, Kind.BARK, 1.65 + 0.1 * i, 0.0, 0.7, 0.05, rng.randf()))
		calf.append(_on(calf[0], 0.35, 0.045, 0.028, Kind.EYE, 1.85))
		L["calf" + s] = calf
		var foot := []
		for i in 4:
			var x := lerpf(-0.045, 0.045, float(i) / 3.0)
			foot.append(_leaf(Vector3(0.089 * sx + x, 0.03, 0.16), Vector3(x * 4.0, -0.15, 1), Vector3(0, 1, 0), 0.14, 0.03,
				Kind.BARK, 1.35 + 0.05 * i, 0.0, 1.3, 0.0, 0.0))                  # talons hooking down
		for i in 3:
			var a := lerpf(-2.4, 2.4, float(i) / 2.0) * sx
			foot.append(_leaf(Vector3(0.089 * sx, 0.02, 0.0), Vector3(sin(a), -0.05, cos(a) * 0.6 - 0.3), Vector3(0, 1, 0),
				0.3, 0.05, Kind.BARK, 1.5 + 0.1 * i, 0.0, 0.25, 0.0))          # roots spreading on the floor
		L["foot" + s] = foot
	return L


## An eye or maw grown INTO a strand: placed along `host` at t (0 root..1 tip, straight-line
## approximation of the curl), facing the way the host faces, slightly proud of its surface.
static func _on(host: Dictionary, t: float, length: float, width: float, kind: int, appear: float) -> Dictionary:
	var c := strand_frame(host, t)
	var p: Vector3 = c.origin + c.basis.z * 0.012
	var across: Vector3 = c.basis.x
	return {"p": p - across * length * 0.5, "dir": across, "face": c.basis.z, "len": length, "width": width,
		"kind": kind, "appear": maxf(appear, float(host.appear) + 0.25), "vanish": 0.0, "curl": 0.0,
		"sway": 0.0, "phase": 0.0}


## Where a strand really is at t (0 root..1 tip) once fully grown, with the same arc bend as
## cain_leaf.gdshader (no sway): origin on the centre line, x across, y along, z its face.
static func strand_frame(d: Dictionary, t: float) -> Transform3D:
	var xf := leaf_xform(d)
	var k := float(d.curl)
	var y := t
	var z := 0.0
	var tan := Vector3(0, 1, 0)
	if absf(k) > 0.01:
		y = sin(k * t) / k
		z = (1.0 - cos(k * t)) / k
		tan = Vector3(0, cos(k * t), sin(k * t))
	var o := xf * Vector3(0, y, z)
	var along := (xf.basis * tan).normalized()
	var across := xf.basis.x.normalized()
	var face := across.cross(along).normalized()
	return Transform3D(Basis(across, along, face), o)


## World-space points (root and tip) of every leaf drawn now, with its growth (checks read these).
func leaf_world_points() -> Array:
	var out := []
	for bone in leaf_specs:
		var mmi: MultiMeshInstance3D = leaves[bone]
		var list: Array = leaf_specs[bone]
		for d in list:
			var g := smoothstep(float(d.appear), float(d.appear) + 0.4, form)
			if float(d.vanish) > 0.0:
				g *= 1.0 - smoothstep(float(d.vanish), float(d.vanish) + 0.4, form)
			if g < 0.01:
				continue
			var x := leaf_xform(d)
			out.append({"bone": bone, "kind": int(d.kind), "grow": g,
				"root": mmi.global_transform * x.origin,
				"tip": mmi.global_transform * (x.origin + x.basis.y * g)})
	return out


# ---------------------------------------------------------------- halo arcs -> concentric rings

func _build_rings() -> void:
	ring_root = frame("spine_03")
	var tm := TorusMesh.new()
	tm.inner_radius = 0.986                      # thin: restrained gold, not a halo plate
	tm.outer_radius = 1.0
	tm.rings = 64
	tm.ring_segments = 4
	var sizes := RING_SIZES
	for i in sizes.size():
		var m := ShaderMaterial.new()
		m.shader = RING
		var mi := MeshInstance3D.new()
		mi.name = "Ring%d" % i
		mi.mesh = tm
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# TorusMesh lies flat (XZ): stand it up facing forward; the last one tilts like an orbit.
		mi.rotation = Vector3(PI / 2.0, 0.0, 0.0) if i < 2 else Vector3(PI / 2.0 - 0.9, 0.5, 0.0)
		ring_root.add_child(mi)
		m.set_shader_parameter("glow", 0.8)
		rings.append([mi, m, sizes[i][1], sizes[i][2], sizes[i][0]])
