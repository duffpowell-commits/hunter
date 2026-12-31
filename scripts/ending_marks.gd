extends RefCounted
## What each ending leaves on Cain for good (Duff, Dec 21 and 30 2026: "Every ending leaves its own mark on him").
## Worn over his ordinary body (data/people.json "cain"), looks only:
##   cracks   the glowing cracks stay on one hand, the one that signed
##   shadow   his shadow keeps its horns: he casts his transition's shadow, not his own
##   scars    small scars where the horns were
##   chain    Furfur's chain, round his wrist
## The endings say which (data/endings.json "mark").

const Paint = preload("res://scripts/paint.gd")
const GameData = preload("res://scripts/game_data.gd")
const HORNS := "res://assets/models/cain/cain_horns.glb"
const HAND := "res://assets/models/cain/cain_hand.glb"
const SCARS := "res://assets/models/cain/cain_scars.glb"
const CHAIN := "res://assets/models/price/cuff.glb"
const GROUP := "ending_mark"
const PULSE := [1.2, 2.8]              # the cracks breathe between these
const CHAIN_UP := 0.005                # above the wrist, over the end of the sleeve (m)
const CHAIN_SIZE := 1.3
const LIT_IN := 1.2                    # seconds they take to come up

static func wear(c: Node3D, id: String) -> void:
	var sk: Skeleton3D = c.skeleton
	for n in sk.get_children():
		if n.is_in_group(GROUP):
			n.free()
	var body: MeshInstance3D = sk.get_node("PaintedBody").mesh
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	match id:
		"cracks":
			_skinned(sk, HAND, "horns").name = "Cracks"
		"shadow":
			body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var mi := _skinned(sk, HORNS, "horns")
			mi.name = "HornedShadow"
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		"scars":
			var mi := _skinned(sk, SCARS, "human")
			mi.name = "Scars"
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		"chain":
			var att := BoneAttachment3D.new()
			att.name = "Chain"
			att.bone_name = "lowerarm_r"
			att.add_to_group(GROUP)
			sk.add_child(att)
			var mi := Paint.mesh_of(CHAIN)
			mi.material_override = Paint.material(mi.mesh, {"amb": 0.55, "amb_up": "b8b2ac", "amb_dn": "2a221e", "rim": 0.8})
			att.add_child(mi)
			mi.position = Vector3(0, sk.get_bone_rest(sk.find_bone("hand_r")).origin.y - CHAIN_UP, 0)
			mi.scale = Vector3.ONE * CHAIN_SIZE


## The cracks come up `t` seconds after their moment, then breathe.
static func step(c: Node3D, t: float) -> void:
	var mi := (c.skeleton as Skeleton3D).get_node_or_null("Cracks") as MeshInstance3D
	if mi == null:
		return
	mi.visible = t >= 0.0
	var up := smoothstep(0.0, LIT_IN, t)
	(mi.material_override as ShaderMaterial).set_shader_parameter("emit", up * lerpf(PULSE[0], PULSE[1], 0.5 + 0.5 * sin(t * 2.1)))


static func _skinned(sk: Skeleton3D, model: String, form: String) -> MeshInstance3D:
	var mi := Paint.mesh_of(model)
	mi.material_override = Paint.material(mi.mesh, GameData.load_json("people").people.cain[form].paint)
	mi.extra_cull_margin = 0.6
	mi.layers = 1 | 2
	mi.add_to_group(GROUP)
	sk.add_child(mi)
	mi.skeleton = NodePath("..")
	mi.transform = Transform3D()
	return mi

