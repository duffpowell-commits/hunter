extends SkeletonModifier3D
## Joins one move to the next. When a move starts, it remembers how far the body on screen is from
## the new move's first pose and lets that difference fade over a few hundredths of a second, so
## nothing pops however two moves are cut together (a dodge out of a punch, a jab out of a run).
## The new move plays at full strength from its first frame: only the leftover fades.
## Why (Dec 22, 2026, Duff on the combat film: "Fix all seven"): actions used to be cross-faded in a
## fixed stack, so a later one in the stack hid the next punch, and cancels cut hard.
## Character3D calls start() on the tick a move begins and step() every tick (hero time, so a
## hit-stop freezes it too). It must be the skeleton's first modifier: aim, look and feet come after.

var _dur := 0.0
var _t := 0.0
var _want := 0.0                       # a blend asked for, taken on the next pose
var _ids := PackedInt32Array()
var _pelvis := -1
var _prev: Array[Quaternion] = []      # the last pose shown
var _prev_hip := Quaternion()          # hips in world space, so a sudden about-face turns too
var _prev_at := Vector3.ZERO
var _off: Array[Quaternion] = []
var _off_hip := Quaternion()
var _off_at := Vector3.ZERO


func start(seconds: float) -> void:
	_want = maxf(_want, seconds)


func step(dt: float) -> void:
	_t += dt


## Forget the last pose (after a ragdoll or a teleport): the next one is shown as it is.
func reset() -> void:
	_prev.clear()
	_want = 0.0
	_dur = 0.0


## 1 = still on the old pose, 0 = all new. Tests read this.
func weight() -> float:
	return 0.0 if _dur <= 0.0 or _t >= _dur else 1.0 - smoothstep(0.0, 1.0, _t / _dur)


func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	if _ids.is_empty():
		_pelvis = sk.find_bone("pelvis")
		for i in sk.get_bone_count():
			if i != _pelvis and sk.get_bone_name(i) != "root":
				_ids.append(i)
	var frame := sk.global_transform.basis.get_rotation_quaternion()
	var root_q := sk.get_bone_global_pose(sk.get_bone_parent(_pelvis)).basis.get_rotation_quaternion()
	var to_world := (frame * root_q).normalized()
	var hip := (to_world * sk.get_bone_pose_rotation(_pelvis)).normalized()
	var at := sk.get_bone_pose_position(_pelvis)
	if _want > 0.0:
		if _prev.size() == _ids.size():
			_off.resize(_ids.size())
			for k in _ids.size():
				_off[k] = _short(_prev[k] * sk.get_bone_pose_rotation(_ids[k]).inverse())
			_off_hip = _short(_prev_hip * hip.inverse())
			_off_at = _prev_at - at
			_dur = _want
			_t = 0.0
		_want = 0.0
	var w := weight()
	if w > 0.0:
		for k in _ids.size():
			sk.set_bone_pose_rotation(_ids[k], Quaternion().slerp(_off[k], w) * sk.get_bone_pose_rotation(_ids[k]))
		hip = (Quaternion().slerp(_off_hip, w) * hip).normalized()
		at += _off_at * w
		sk.set_bone_pose_rotation(_pelvis, to_world.inverse() * hip)
		sk.set_bone_pose_position(_pelvis, at)
	_prev.resize(_ids.size())
	for k in _ids.size():
		_prev[k] = sk.get_bone_pose_rotation(_ids[k])
	_prev_hip = hip
	_prev_at = at


static func _short(q: Quaternion) -> Quaternion:
	q = q.normalized()
	return -q if q.w < 0.0 else q
