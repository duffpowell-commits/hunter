extends SkeletonModifier3D
## The last few centimetres of a blow or a grab: whatever does the touching (a fist, both hands, a foot, a shoulder, a
## blade) is brought onto the body it's meant for by the moment the hit counts, and stays on it while the blow lasts.
## The clip does the move; this only closes what's left, and never pulls an arm out of its joint.
## Looks only: no rule reads it. What touches what is data/strikes.json.
## Why (Jan 1, 2027, Duff: "make the hits and grabs in devil you owe more realistic"): measured on main, every enemy's
## hand stopped 0.3 to 0.8 m short of Cain, his own LUNGE and SPIN met nobody, and his SILENT KILL held no one.
##
## Character3D calls start() when the move begins and step() every tick (hero time, so a hit-stop holds it on him).

const FootIK = preload("res://scripts/foot_ik.gd")
const MOST := 0.55                     # the furthest a limb is pulled from where the clip has it (m)
const LEAN := 0.18                     # how far the hips may go with it, feet planted (m)
const TWIST := 1.3                     # the furthest a wrist turns a weapon (radians)
const LET_GO := 0.14                   # seconds to come off him
const FIST := 0.045                    # knuckles to skin (m)
## Where on a body: the bone at the middle of it, how far up from it, and how thick it is there (m).
const ZONES := {"head": ["Head", 0.07, 0.10], "jaw": ["Head", 0.01, 0.09], "throat": ["neck_01", 0.03, 0.065], "collar": ["neck_01", -0.05, 0.10],
	"chest": ["spine_03", 0.06, 0.14], "belly": ["spine_01", 0.05, 0.14], "back": ["spine_03", 0.0, 0.13], "shins": ["calf_l", -0.12, 0.06]}
const ARM := ["upperarm_", "lowerarm_", "hand_", "middle_01_"]
const LEG := ["thigh_", "calf_", "foot_", "ball_"]

var spot := Vector3.ZERO               # where it meets him (world), for the sparks
var _foe: Node3D = null
var _how := {}                         # limb, zone, hold, blade: one entry of data/strikes.json
var _contact := 0.0
var _t := 0.0
var _out := -1.0


func start(foe: Node3D, how: Dictionary, hit_in: float) -> void:
	_foe = foe
	_how = how
	_contact = maxf(hit_in, 0.0001)
	_t = 0.0
	_out = -1.0
	spot = _middle(str(how.zone))


func stop() -> void:
	_foe = null
	_out = -1.0


func let_go() -> void:
	if _foe != null and _out < 0.0:
		_out = 0.0


## The swing will meet someone else.
func turn_to(foe: Node3D) -> void:
	_foe = foe


## The hit counts now, on him.
func arrive(foe: Node3D) -> void:
	_foe = foe
	_out = -1.0
	_t = maxf(_t, _contact)


func is_on(foe: Node3D) -> bool:
	return _foe != null and _foe == foe and _out < 0.0


func step(dt: float) -> void:
	_t += dt
	if _out >= 0.0:
		_out += dt
	if _out >= LET_GO or _t > _contact + float(_how.get("hold", 0.07)) + LET_GO:
		stop()


## 1 = it's on him, 0 = the clip's own pose. Tests read this.
func weight() -> float:
	if _foe == null or not is_instance_valid(_foe) or not _foe.is_inside_tree():
		return 0.0
	var w := smoothstep(_contact * 0.4, _contact, _t)
	var held := float(_how.get("hold", 0.07))
	w *= 1.0 - smoothstep(_contact + held, _contact + held + LET_GO, _t)
	return w * (1.0 - clampf(_out / LET_GO, 0.0, 1.0)) if _out >= 0.0 else w


func _process_modification() -> void:
	var w := weight()
	var sk := get_skeleton()
	if w <= 0.0 or sk == null:
		return
	var inv := sk.global_transform.affine_inverse()
	match str(_how.limb):
		"l", "r":
			_limb(sk, inv, str(_how.limb), ARM, 0.0, w)
		"lr":
			_limb(sk, inv, "l", ARM, float(_how.get("apart", 0.08)), w)
			_limb(sk, inv, "r", ARM, -float(_how.get("apart", 0.08)), w)
		"foot_l", "foot_r":
			_limb(sk, inv, str(_how.limb).right(1), LEG, 0.0, w)
		"shoulder":
			var at := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("upperarm_l")).origin
			spot = _skin(at, 0.0)
			_hips(sk, inv.basis * (spot + (at - spot).normalized() * 0.07 - at).limit_length(0.3) * w)
		"blade":
			_blade(sk, inv, w)


## Brings one hand or foot onto him. `side` = to the left of the middle of him, as the striker sees it (m).
func _limb(sk: Skeleton3D, inv: Transform3D, s: String, chain: Array, side: float, w: float) -> void:
	var ids := chain.map(func(b): return sk.find_bone(b + s))
	var root_at := sk.global_transform * sk.get_bone_global_pose(ids[0]).origin
	var tip := sk.global_transform * sk.get_bone_global_pose(ids[3]).origin
	var skin := _skin(root_at, side)
	spot = skin
	var gap := FIST if chain == ARM else 0.05
	var away := (root_at - skin).normalized()
	var move := (skin + away * gap * signf(1.0 if str(_how.zone) != "back" else -1.0) - tip).limit_length(MOST) * w
	_bring(sk, ids, inv.basis * move)


func _blade(sk: Skeleton3D, inv: Transform3D, w: float) -> void:
	var ids := ARM.map(func(b): return sk.find_bone(b + "r"))
	var hand := sk.global_transform * sk.get_bone_global_pose(ids[2])
	var along := hand.basis.z.normalized()
	var long := float(_how.get("blade", 0.9))
	var near := hand.origin + along * long * 0.3
	var far := hand.origin + along * long * 0.95
	var mid := _middle(str(_how.zone))
	var on := Geometry3D.get_closest_point_to_segment(mid, near, far)
	var root_at := sk.global_transform * sk.get_bone_global_pose(ids[0]).origin
	spot = _skin(root_at, 0.0)
	var into := 0.5 if bool(_how.get("through", false)) else 1.0      # a point goes in; an edge or a pipe stops on him
	var short := mid - on
	var want := short.limit_length(maxf(0.0, short.length() - _thick() * into))
	_bring(sk, ids, inv.basis * want.limit_length(MOST) * w)
	# The wrist turns what he holds onto him: a cut crosses him in a fiftieth of a second, and the freeze can fall on
	# the frame before or after it.
	var held := sk.get_bone_global_pose(ids[2])
	var at := sk.global_transform * held.origin
	var is_ := inv.basis.orthonormalized() * along
	var to := inv.basis.orthonormalized() * (mid + (at - mid).normalized() * _thick() * 0.5 * (2.0 - into * 2.0) - at).normalized()
	var turn := is_.angle_to(to)
	if turn > 0.01 and turn < 2.6:
		var q := Quaternion().slerp(Quaternion(is_, to), w * minf(1.0, TWIST / turn))
		sk.set_bone_global_pose(ids[2], Transform3D(Basis(q) * held.basis, held.origin))


## Moves the end of a limb by `move` (skeleton space). What the limb can't reach, the hips lean into.
func _bring(sk: Skeleton3D, ids: Array, move: Vector3) -> void:
	var at := ids.map(func(i): return sk.get_bone_global_pose(i).origin)
	var long: float = at[0].distance_to(at[1]) + at[1].distance_to(at[2]) - 0.01
	var to: Vector3 = at[2] + move
	var off: Vector3 = to - at[0]
	var short := off - off.limit_length(long)
	if short.length() > 0.005:
		_hips(sk, short.limit_length(LEAN))
		at = ids.map(func(i): return sk.get_bone_global_pose(i).origin)
	FootIK._two_bone(sk, ids, at[0] + (to - at[0]).limit_length(long), Vector3.ZERO)


## The hips go, the feet stay where they are.
func _hips(sk: Skeleton3D, by: Vector3) -> void:
	plant(sk, func():
		var i := sk.find_bone("pelvis")
		var g := sk.get_bone_global_pose(i)
		g.origin += by
		sk.set_bone_global_pose(i, g))


## Runs `change` and puts both feet back where they were before it.
static func plant(sk: Skeleton3D, change: Callable) -> void:
	var feet := {}
	for s in ["l", "r"]:
		var leg := ["thigh_", "calf_", "foot_"].map(func(b): return sk.find_bone(b + s))
		feet[leg] = sk.get_bone_global_pose(leg[2])
	change.call()
	for leg: Array in feet:
		var at := leg.map(func(i): return sk.get_bone_global_pose(i).origin)
		var long: float = at[0].distance_to(at[1]) + at[1].distance_to(at[2]) - 0.002
		FootIK._two_bone(sk, leg, at[0] + (feet[leg].origin - at[0]).limit_length(long), Vector3.ZERO)
		var g := sk.get_bone_global_pose(leg[2])
		sk.set_bone_global_pose(leg[2], Transform3D((feet[leg] as Transform3D).basis, g.origin))


# ---------------------------------------------------------------- where he is

func _size() -> float:
	return _foe.model.scale.y if _foe.get("model") != null else 1.0


func _thick() -> float:
	return float(ZONES[_how.zone][2]) * _size()


## The middle of that part of him, as he's drawn (world).
func _middle(zone: String) -> Vector3:
	var z: Array = ZONES[zone]
	return _foe.bone_at(z[0]) + Vector3.UP * float(z[1]) * _size()


## The point on his skin nearest to `from`; for "back", the far side of him.
func _skin(from: Vector3, side: float) -> Vector3:
	var mid := _middle(str(_how.zone))
	var to := from - mid
	to.y *= 0.5                            # round the body, not over the top of it
	to = to.normalized()
	if str(_how.zone) == "back":
		to = -to
	return mid + to * _thick() + to.cross(Vector3.UP).normalized() * side * (1.0 if str(_how.zone) != "back" else -1.0)
