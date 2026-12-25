extends SkeletonModifier3D
## A painted person on the shared skeleton (Dec 23, 2026): hides the mannequin, shows one of their
## forms (data/people.json) and, after every pose, puts their bone lengths back and opens their
## fingers when they aren't making a fist. Why the lengths: the shared clips carry the mannequin's bone
## positions, and the painted people's arms and necks are shorter. Looks only: the rules read
## positions, clocks and root motion, and none of those pass through here.
##
##   PaintedBody.dress(character, "cain", "human")   # after the character is in the tree
##   body.wear("human" / "horns" / "demon")

const Paint = preload("res://scripts/paint.gd")
const GameData = preload("res://scripts/game_data.gd")
const RUNNING := 2.6                   # m/s: hands close at a run

var hero: Node3D                       # the Character3D wearing this body
var who := ""
var forms: Dictionary
var form := ""
var mesh: MeshInstance3D
var cfg: Dictionary
var grip := 0.0                        # 0 = open fingers, 1 = the clip's own hand (fist, weapon grip)
var holding := false                   # a weapon is in his hand (the arena sets it)
var _bones: Array = []                 # [bone id, position]
var _relax: Array = []                 # [bone id, rotation]
var _pelvis := -1
var _pelvis_shift := Vector3.ZERO
var clip_hands := false                # the clip's own fingers, whatever he's doing (scripts/kill_scene.gd)
var _scale := 1.0
var turned := false: set = _set_turned  # a boss whose fight has turned: nothing hidden any more
var _extras: Array = []                # [config, MeshInstance3D]
var _crawler: MeshInstance3D           # set for a body that crawls instead of walking
var _worn := {}                        # form -> MeshInstance3D, built the first time it's worn


## Puts `id` on a character. Null (and the mannequin stays) when they aren't painted yet.
static func dress(character: Node3D, id: String, first_form := "human") -> Node:
	var people: Dictionary = GameData.load_json("people")
	if not people.people.has(id) or not ResourceLoader.exists(str(people.people[id][first_form].mesh)):
		return null
	var body: Node = load("res://scripts/painted_body.gd").new()
	body._setup(character, people, id)
	body.wear(first_form)
	return body


func _setup(character: Node3D, config: Dictionary, person: String) -> void:
	name = "PaintedBody"
	hero = character
	who = person
	cfg = config
	forms = cfg.people[person]
	var sk: Skeleton3D = hero.skeleton
	sk.add_child(self)
	sk.move_child(self, 0)             # before the blend, aim, look and feet, so they work on his real arms and legs
	for m in hero.model.find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).visible = false
	for k in cfg.bones:
		var id := sk.find_bone(k)
		var at := Vector3(cfg.bones[k][0], cfg.bones[k][1], cfg.bones[k][2])
		if k == "pelvis":
			_pelvis = id
			_pelvis_shift = at - sk.get_bone_rest(id).origin
		else:
			_bones.append([id, at])
	for k in cfg.relax:
		var q: Array = cfg.relax[k]
		_relax.append([sk.find_bone(k), Quaternion(q[0], q[1], q[2], q[3]).normalized()])
	hero.died.connect(_before_ragdoll)
	for x: Dictionary in forms.get("extras", []):
		var mi := Paint.mesh_of(str(x.mesh))
		mi.name = str(x.mesh).get_file().get_basename()
		if x.has("bone"):                  # a stiff thing held or worn on one bone
			var att := BoneAttachment3D.new()
			att.bone_name = str(x.bone)
			sk.add_child(att)
			att.add_child(mi)
			mi.position = Vector3(x.at[0], x.at[1], x.at[2])
			mi.rotation_degrees = Vector3(x.turn[0], x.turn[1], x.turn[2])
		else:
			sk.add_child(mi)
			mi.skeleton = NodePath("..")
			mi.transform = Transform3D()
		mi.material_override = Paint.material(mi.mesh, x.paint)
		mi.extra_cull_margin = 0.6
		mi.layers = 1 | 2
		_extras.append([x, mi])
	_set_turned(false)


func _set_turned(on: bool) -> void:
	turned = on
	for e in _extras:
		var hidden: bool = e[0].get("turned", false) and not on
		e[1].visible = not hidden or e[0].get("shadow", false)
		e[1].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if hidden else GeometryInstance3D.SHADOW_CASTING_SETTING_ON


## Change form. The hit flash follows the mesh they wear.
func wear(id: String) -> void:
	if id == form or not forms.has(id):
		return
	form = id
	var f: Dictionary = forms[id]
	if not _worn.has(id):
		var mi := Paint.mesh_of(str(f.mesh))
		mi.name = "%s_%s" % [who, id]
		if f.get("crawls", false):         # a grub: no arms or legs to pose, so it rides on the model
			hero.model.add_child(mi)
			_crawler = mi
		else:
			get_skeleton().add_child(mi)
			mi.skeleton = NodePath("..")
			mi.transform = Transform3D()
		mi.material_override = Paint.material(mi.mesh, f.paint)
		mi.extra_cull_margin = 0.6
		mi.layers = 1 | 2              # the hero light only touches layer 2
		_worn[id] = mi
	for k in _worn:
		(_worn[k] as MeshInstance3D).visible = k == id
	mesh = _worn[id]
	_scale = float(f.scale)
	var mats: Array[ShaderMaterial] = [mesh.material_override as ShaderMaterial]
	hero._mats = mats


func _process_modification_with_delta(dt: float) -> void:
	var sk := get_skeleton()
	if sk == null or hero == null:
		return
	if _crawler != null:
		_crawl(dt)
		return
	for b in _bones:
		sk.set_bone_pose_position(b[0], b[1])
	if not hero.is_ragdoll():
		sk.set_bone_pose_position(_pelvis, sk.get_bone_pose_position(_pelvis) + _pelvis_shift)
	if _scale != 1.0:
		sk.set_bone_pose_scale(0, Vector3.ONE * _scale)
	grip = move_toward(grip, 1.0 if _fist() else 0.0, dt * 10.0)
	if grip < 1.0:
		for r in _relax:
			sk.set_bone_pose_rotation(r[0], sk.get_bone_pose_rotation(r[0]).slerp(r[1], 1.0 - grip))


## A grub wriggles faster as it moves, snaps forward on its attack and keels over on its side when it dies.
func _crawl(dt: float) -> void:
	var mat := _crawler.material_override as ShaderMaterial
	mat.set_shader_parameter("wriggle", 0.0 if hero.dead else 0.05 + 0.05 * clampf(hero.speed(), 0.0, 1.5))
	var snap: bool = not hero.dead and hero.is_acting("enemy_swing")
	var k := 1.0 - exp(-dt * 12.0)
	_crawler.position = _crawler.position.lerp(Vector3(0, 0.24 if hero.dead else 0.0, 0.35 if snap else 0.0), k)
	_crawler.rotation.x = lerpf(_crawler.rotation.x, 0.5 if snap else 0.0, k)
	_crawler.rotation.z = lerpf(_crawler.rotation.z, 1.45 if hero.dead else 0.0, 1.0 - exp(-dt * 6.0))


## The ragdoll's bodies start from the pose stored on the skeleton, which is the mannequin's (what a
## modifier does lasts one frame). Store his own, or his shoulders pull apart as he falls.
func _before_ragdoll() -> void:
	if _crawler != null:
		return
	var sk := get_skeleton()
	for b in _bones:
		sk.set_bone_pose_position(b[0], b[1])
	sk.set_bone_pose_position(_pelvis, sk.get_bone_pose_position(_pelvis) + _pelvis_shift)


func _fist() -> bool:
	if clip_hands:
		return true
	if hero.dead:
		return false
	if holding or hero.guard or hero.dash_t > 0.0 or hero.speed() > RUNNING:
		return true
	if hero._shot_on("let_it_out"):        # clutching, then claws: the clip's own hands
		return true
	for a in hero.actions:
		if hero.is_acting(a) and not a in ["hit_chest", "hit_head", "getup"]:
			return true
	return false
