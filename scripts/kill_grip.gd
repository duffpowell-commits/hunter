extends SkeletonModifier3D
## Cain's hands on the boss during a kill (scripts/kill_scene.gd). Runs last, after the painted body has set his real
## arm lengths, so the hand that's drawn is on the boss that's drawn, whatever size either of them is.

const FootIK = preload("res://scripts/foot_ik.gd")

const LEAN := 0.45                     # how far his hips may follow a hand that falls short, feet planted (m)

var lean := LEAN
var holds := {}                        # "l" / "r" -> [where the wrist belongs (world), how much 0..1]


func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	var inv := sk.global_transform.affine_inverse()
	var arms := {}
	var short := Vector3.ZERO
	for s: String in holds:
		if holds[s][1] > 0.0:
			arms[s] = ["upperarm_", "lowerarm_", "hand_"].map(func(b): return sk.find_bone(b + s))
			var at: Array = arms[s].map(func(i): return sk.get_bone_global_pose(i).origin)
			var off: Vector3 = _goal(inv, s, at) - at[0]
			var miss := off - off.limit_length(_reach(at) - 0.03)
			if miss.length() > short.length():
				short = miss
	if short != Vector3.ZERO:
		var hips := sk.find_bone("pelvis")
		var feet := {}
		for s in ["l", "r"]:
			var leg := ["thigh_", "calf_", "foot_"].map(func(b): return sk.find_bone(b + s))
			feet[leg] = sk.get_bone_global_pose(leg[2]).origin
		var g := sk.get_bone_global_pose(hips)
		g.origin += short.limit_length(lean)
		sk.set_bone_global_pose(hips, g)
		for leg: Array in feet:
			_solve(sk, leg, feet[leg])
	for s: String in arms:
		var at: Array = arms[s].map(func(i): return sk.get_bone_global_pose(i).origin)
		_solve(sk, arms[s], _goal(inv, s, at))


func _goal(inv: Transform3D, s: String, at: Array) -> Vector3:
	return (at[2] as Vector3).lerp(inv * (holds[s][0] as Vector3), holds[s][1])


func _reach(at: Array) -> float:
	return at[0].distance_to(at[1]) + at[1].distance_to(at[2])


## The solver sets the end of the limb on the spot even when the limb's too short. Here it stays in its joint.
func _solve(sk: Skeleton3D, limb: Array, to: Vector3) -> void:
	var at := limb.map(func(i): return sk.get_bone_global_pose(i).origin)
	FootIK._two_bone(sk, limb, at[0] + (to - at[0]).limit_length(_reach(at) - 0.002), Vector3.ZERO)
