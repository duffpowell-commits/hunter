extends SkeletonModifier3D
## Cain's own body on the shared skeleton (Dec 23, 2026): hides the mannequin, shows one of his
## painted forms (data/cain.json) and, after every pose, puts his bone lengths back and opens his
## fingers when he isn't making a fist. Why the lengths: the shared clips carry the mannequin's bone
## positions, and his arms and neck are shorter. Looks only: the rules read positions, clocks and
## root motion, and none of those pass through here.
##
##   hero.add_body(CainBody.new())     # after the hero is in the tree
##   body.wear("human" / "horns" / "demon")

const Paint = preload("res://scripts/paint.gd")
const RUNNING := 2.6                   # m/s: his hands close when he runs

var hero: Node3D                       # the Character3D wearing this body
var form := ""
var mesh: MeshInstance3D
var cfg: Dictionary
var grip := 0.0                        # 0 = open fingers, 1 = the clip's own hand (fist, weapon grip)
var holding := false                   # a weapon is in his hand (the arena sets it)
var _bones: Array = []                 # [bone id, position]
var _relax: Array = []                 # [bone id, rotation]
var _pelvis := -1
var _pelvis_shift := Vector3.ZERO
var _scale := 1.0
var _worn := {}                        # form -> MeshInstance3D, built the first time it's worn


func setup(character: Node3D, config: Dictionary) -> void:
	name = "CainBody"
	hero = character
	cfg = config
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


## Change form. The hero's flash and rim follow the mesh he wears.
func wear(id: String) -> void:
	if id == form or not cfg.forms.has(id):
		return
	form = id
	var f: Dictionary = cfg.forms[id]
	if not _worn.has(id):
		var mi := Paint.mesh_of(str(f.mesh))
		mi.name = "Cain_" + id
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


## The ragdoll's bodies start from the pose stored on the skeleton, which is the mannequin's (what a
## modifier does lasts one frame). Store his own, or his shoulders pull apart as he falls.
func _before_ragdoll() -> void:
	var sk := get_skeleton()
	for b in _bones:
		sk.set_bone_pose_position(b[0], b[1])
	sk.set_bone_pose_position(_pelvis, sk.get_bone_pose_position(_pelvis) + _pelvis_shift)


func _fist() -> bool:
	if hero.dead:
		return false
	if holding or hero.guard or hero.dash_t > 0.0 or hero.speed() > RUNNING:
		return true
	for a in hero.actions:
		if hero.is_acting(a) and not a in ["hit_chest", "hit_head", "getup"]:
			return true
	return false
