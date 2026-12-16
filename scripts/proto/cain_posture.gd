extends SkeletonModifier3D
## Cain's posture by form (HUNTER-RIG-001 prototype). Runs after the clips, foot IK and look-at:
##   hunch: shoulders roll and the spine bends forward (losing his posture in the transition)
##   look_up: head tips back, like the v5 transition's too-wide grin at the sky
##   slump: the break folds the frame forward under the mass
## Rotations are in skeleton space (+Z forward), spread over the spine so it bends, not snaps.

const SPINE := ["spine_01", "spine_02", "spine_03"]

var hunch := 0.0
var look_up := 0.0
var slump := 0.0
var _ids := []
var _head := -1


func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or (hunch < 0.001 and look_up < 0.001 and slump < 0.001):
		return
	if _ids.is_empty():
		for n in SPINE:
			_ids.append(sk.find_bone(n))
		_head = sk.find_bone("Head")
	var q := Quaternion(Vector3.RIGHT, (0.16 * hunch + 0.12 * slump))
	for id in _ids:
		var t := sk.get_bone_global_pose(id)
		sk.set_bone_global_pose(id, Transform3D(Basis(q) * t.basis, t.origin))
	var h := sk.get_bone_global_pose(_head)
	var back := Quaternion(Vector3.RIGHT, -0.45 * look_up - 0.2 * hunch)
	sk.set_bone_global_pose(_head, Transform3D(Basis(back) * h.basis, h.origin))
