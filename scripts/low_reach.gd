extends SkeletonModifier3D
## A strike down at someone on the floor: steers the punching hand the last few centimetres onto his body.
## The clip (cain/LowJab, LowCross, LowHook) knows about where a floored man's chest is; he may lie a little
## nearer, further or already be sitting up. Looks only: the rules never read it.
## Why (Dec 23, 2026): Vig's play of build 146 saw the fist pass over a floored enemy when the damage counted.
## Character3D calls start() when a low strike begins and step() every tick (hero time, so a hit-stop holds it).

const FootIK = preload("res://scripts/foot_ik.gd")
const MOST := 0.55                     # the furthest it may pull the hand from where the clip has it (m)
const LEAN := 0.38                     # how far his hips may slide over the planted front foot to get there (m)
const LET_GO := 0.08                   # seconds for a called-off punch to let go of him
const WRIST := 0.15                    # wrist to the middle of the body, knuckles on the skin (m)
const BODY := [["pelvis", "spine_03"], ["calf_l", "thigh_l"], ["calf_r", "thigh_r"]]   # chest first, then legs

var lean := LEAN                       # 0 = the arm alone does it
var _foe: Node3D = null
var _side := "l"
var _contact := 0.0
var _t := 0.0
var _out := -1.0                       # seconds since it was called off; -1 = it wasn't
var _held := 0.0
var spot := Vector3.INF                # where on the body the fist lands (world), for the sparks


func start(foe: Node3D, side: String, hit_in: float) -> void:
	_foe = foe
	_side = side
	_contact = hit_in
	_t = 0.0
	_out = -1.0
	spot = foe.chest()


## Off at once (a new move, a death).
func stop() -> void:
	_foe = null
	_out = -1.0


## Called off half way: the hand comes off him over a few frames, and never reaches further.
func let_go() -> void:
	if weight() <= 0.0:
		stop()
	elif _out < 0.0:
		_held = weight()
		_out = 0.0


## The swing will land on someone else on the floor.
func turn_to(foe: Node3D) -> void:
	_foe = foe
	spot = foe.chest()


## The hit counts now, on him: the hand is there, whole.
func arrive(foe: Node3D) -> void:
	turn_to(foe)
	_out = -1.0
	_t = _contact


func is_on(foe: Node3D) -> bool:
	return _foe == foe and _out < 0.0 and weight() > 0.0


func step(dt: float) -> void:
	_t += dt
	if _out >= 0.0:
		_out += dt
		if _out >= LET_GO:
			stop()


## 1 = the hand is on him (the moment the hit counts), 0 = the clip's own pose. Tests read this.
func weight() -> float:
	if not is_instance_valid(_foe) or not _foe.is_inside_tree():
		return 0.0
	if _out >= 0.0:
		return _held * (1.0 - smoothstep(0.0, LET_GO, _out))
	return smoothstep(_contact * 0.35, _contact, _t) * (1.0 - smoothstep(_contact + 0.07, _contact + 0.22, _t))


func _process_modification() -> void:
	var w := weight()
	var sk := get_skeleton()
	if w <= 0.0 or sk == null or not is_instance_valid(_foe.skeleton):
		return
	var arm := ["upperarm_", "lowerarm_", "hand_"].map(func(b): return sk.find_bone(b + _side))
	var inv := sk.global_transform.affine_inverse()
	var pts := arm.map(func(i): return sk.get_bone_global_pose(i).origin)
	var reach: float = pts[0].distance_to(pts[1]) + pts[1].distance_to(pts[2]) - 0.01
	var best := Vector3.INF
	var skin := Vector3.INF
	for part: Array in BODY:
		var on: Vector3 = Geometry3D.get_closest_point_to_segment(pts[2], inv * _at(part[0]), inv * _at(part[1]))
		var to: Vector3 = on + (pts[0] - on).normalized() * WRIST
		if best == Vector3.INF or _miss(to, pts[0], reach + lean) < _miss(best, pts[0], reach + lean) - 0.02:
			best = to
			skin = on
	spot = sk.global_transform * skin
	var short := minf(_miss(best, pts[0], reach - 0.04), lean)
	if short > 0.0:                            # too far for the arm alone: the hips go with it, the feet stay
		var up := (inv.basis * Vector3.UP).normalized()
		var over: Vector3 = best - pts[0]
		over -= up * over.dot(up)
		var hips := sk.find_bone("pelvis")
		var feet := {}
		for s in ["l", "r"]:
			var leg := ["thigh_", "calf_", "foot_"].map(func(b): return sk.find_bone(b + s))
			feet[leg] = sk.get_bone_global_pose(leg[2]).origin
		var g := sk.get_bone_global_pose(hips)
		g.origin += over.normalized() * short * w
		sk.set_bone_global_pose(hips, g)
		for leg: Array in feet:
			FootIK._two_bone(sk, leg, feet[leg], Vector3.ZERO)
		pts = arm.map(func(i): return sk.get_bone_global_pose(i).origin)
	var move: Vector3 = (best - pts[2]).limit_length(MOST) * w
	FootIK._two_bone(sk, arm, pts[2] + move, Vector3.ZERO)


## How far short an arm this long would fall.
func _miss(p: Vector3, shoulder: Vector3, reach: float) -> float:
	return maxf(0.0, p.distance_to(shoulder) - reach)


## Where that bone of his is on screen. His skeleton's own numbers leave out what's laid over the clip: the old pose
## easing out, the body giving to the blow. A hook that throws him again starts both, and the fist stopped 0.35 m short.
func _at(bone: String) -> Vector3:
	if _foe.get("drawn") != null and _foe.drawn.has(bone):
		return _foe.drawn[bone]
	var sk: Skeleton3D = _foe.skeleton
	return sk.global_transform * sk.get_bone_global_pose(sk.find_bone(bone)).origin
