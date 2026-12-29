extends SceneTree
## Bakes Hunter's own combat clips out of the CC0 clips already in the repo and saves one
## AnimationLibrary: res://assets/anim/cain_moves.res (clip library `cain/`, scripts/character3d.gd).
##
## Run (Godot 4.8, from the repo root):
##   godot --headless --path . --script tools/bake_cain_moves.gd
## Sources: ual1_standard.glb, ual2_standard.glb (Quaternius, CC0), kaykit_ual.res (Kay Lousberg, CC0).
## Receipt: docs/ANIMATION_RECEIPTS.md, "Set 4".
##
## Why (Dec 22, 2026, Duff on the combat film: "Fix all seven"): the packs have no fighting stance,
## the hook squats and snaps up, a knockdown ends flat on the back, and KayKit's kick and block are
## made for short bodies (open hands, wide arms). Every clip below starts from the guard pose
## (first frame of Punch_Jab), so moves run into each other. Feet are pinned with the same two-bone
## solve the game's foot IK uses. The bake is deterministic: re-running gives the same file.

const FootIK = preload("res://scripts/foot_ik.gd")
const OUT := "res://assets/anim/cain_moves.res"
const FPS := 60.0
const ARMS := ["clavicle_", "upperarm_", "lowerarm_", "hand_", "thumb_0", "index_0", "middle_0", "ring_0", "pinky_0"]
const LEG := ["thigh_", "calf_", "foot_", "ball_"]
const LOW_HIT := 0.2                   # the low strikes' fist is out here (CONTACT in character3d.gd)
const LOW_HIT_BIG := 0.3
const LOW_AT := Vector3(0, 0.42, 1.02) # a floored man's chest, from the striker's feet
const SPINE := ["spine_01", "spine_02", "spine_03"]

var model: Node3D
var sk: Skeleton3D
var ap: AnimationPlayer
var guard: Array[Quaternion] = []
var guard_pelvis := Vector3.ZERO
var guard_feet := {}


func _initialize() -> void:
	go.call_deferred()


func go() -> void:
	model = (load("res://assets/models/ual1_standard.glb") as PackedScene).instantiate()
	root.add_child(model)
	await process_frame
	sk = model.find_children("*", "Skeleton3D", true, false)[0]
	ap = model.find_children("*", "AnimationPlayer", true, false)[0]
	ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	ap.playback_default_blend_time = 0.0
	var src: Node = (load("res://assets/models/ual2_standard.glb") as PackedScene).instantiate()
	ap.add_animation_library("ual2", (src.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer).get_animation_library(""))
	src.free()
	ap.add_animation_library("kaykit", load("res://assets/anim/kaykit_ual.res"))
	pose("Punch_Jab", 0.0)
	guard = rots()
	guard_pelvis = at("pelvis")
	for s in ["l", "r"]:
		guard_feet[s] = at("foot_" + s)
	var lib := AnimationLibrary.new()
	lib.add_animation("Guard", bake(1.4, _guard, true))
	lib.add_animation("Hook", bake(0.4667 + 0.6, _hook))
	lib.add_animation("Knockdown", bake(0.8333, _knockdown, false, "ual2/Hit_Knockback"))
	lib.add_animation("GetUp", bake(0.66, _get_up))
	lib.add_animation("Dash", bake(0.4, _dash, true))
	lib.add_animation("Block", bake(0.3, _block))
	lib.add_animation("BlockHold", bake(1.4, _block_hold, true))
	lib.add_animation("BlockHit", bake(0.5, _block_hit))
	lib.add_animation("Kick", bake(0.9, _kick))
	lib.add_animation("LowJab", bake(0.55, _low.bind("l", false)))
	lib.add_animation("LowCross", bake(0.6, _low.bind("r", false)))
	lib.add_animation("LowHook", bake(0.75, _low.bind("r", true)))
	var err := ResourceSaver.save(lib, OUT, ResourceSaver.FLAG_COMPRESS)
	print("BAKE %s: %d clips -> %s" % ["PASS" if err == OK else "FAIL", lib.get_animation_list().size(), OUT])
	quit(0 if err == OK else 1)


# ---------------------------------------------------------------- the clips

## Fists up, weight on the balls of the feet, never still: a small bounce with the feet planted.
func _guard(t: float) -> void:
	var u := TAU * t / 1.4
	_stand(Vector3(0.012 * sin(u), -0.018 - 0.014 * cos(u * 2.0), 0.008 * sin(u)))
	turn(SPINE, Vector3.UP, deg_to_rad(1.6) * sin(u))
	turn(["upperarm_l", "upperarm_r"], Vector3.RIGHT, deg_to_rad(2.2) * sin(u * 2.0 + 0.7))


## The pack's hook plus the recovery clip that goes with it (it was never played), hips dropping
## half as far and the back straighter, so it's a punch and not a squat.
func _hook(t: float) -> void:
	if t <= 0.4667:
		pose("ual2/Melee_Hook", t)
	else:
		pose("ual2/Melee_Hook_Rec", t - 0.4667)
	var feet := feet_now()
	var p := at("pelvis") - at("root") * Vector3(1, 0, 1)
	for s in feet:
		feet[s] -= at("root") * Vector3(1, 0, 1)
	sk.set_bone_pose_position(sk.find_bone("root"), sk.get_bone_rest(sk.find_bone("root")).origin)
	var drop := guard_pelvis.y - p.y
	p.y = guard_pelvis.y - drop * 0.5
	put("pelvis", p)
	turn(SPINE, Vector3.RIGHT, -deg_to_rad(20.0) * clampf(drop / 0.36, 0.0, 1.0) / 3.0)
	pin(feet)
	var w := smoothstep(0.0, 0.07, t) * (1.0 - smoothstep(0.98, 1.06, t))
	_mix_guard(1.0 - w)


## Same length and same travel as the pack's knockback (the stun is a rule), but he lands sooner and
## is already pushing himself up when it ends.
func _knockdown(t: float) -> void:
	const DOWN := 0.5
	pose("ual2/LayToIdle", 0.2 + maxf(0.0, t - DOWN) * 1.55)
	var up := rots()
	var up_p := at("pelvis")
	pose("ual2/Hit_Knockback", minf(t * 0.70 / DOWN, 0.8))
	_strip_root()
	var w := smoothstep(DOWN - 0.12, DOWN + 0.1, t)
	mix(up, up_p, w)


func _get_up(t: float) -> void:
	pose("ual2/LayToIdle", minf(0.2 + 0.3333 * 1.55 + t * 1.3, 1.53))
	var w := smoothstep(0.3, 0.66, t)
	var feet := feet_now()
	mix(guard, guard_pelvis, w)
	for s in feet:
		feet[s] = feet[s].lerp(guard_feet[s], w)
	pin(feet)


## The lunge crosses 3 m in a fifth of a second: no legs run that fast, so he leaps it. Both feet are
## off the floor, back leg trailing, fist cocked.
func _dash(t: float) -> void:
	pose("Sprint", 0.225 + 0.02 * sin(TAU * t / 0.4))
	put("pelvis", at("pelvis") + Vector3(0, -0.04, 0))
	turn(SPINE, Vector3.RIGHT, deg_to_rad(4.0))
	for s in ["l", "r"]:
		for b in ARMS:
			for i in fingers(b, s):
				sk.set_bone_pose_rotation(i, sk.get_bone_pose_rotation(i).slerp(guard[i], 0.75))


func _block(t: float) -> void:
	_cover(smoothstep(0.0, 0.12, t), 0.0, 0.0)


func _block_hold(t: float) -> void:
	_cover(1.0, 0.0, sin(TAU * t / 1.4))


## The blow drives him back over his planted feet, then he settles into the cover again.
func _block_hit(t: float) -> void:
	_cover(1.0, smoothstep(0.0, 0.05, t) * (1.0 - smoothstep(0.1, 0.5, t)), 0.0)


## KayKit's kick from the hips down, Cain's own guard from the chest up.
func _kick(t: float) -> void:
	pose("kaykit/Melee_Unarmed_Attack_Kick", t)
	var feet := feet_now()
	var out := smoothstep(0.2, 0.42, t) * (1.0 - smoothstep(0.55, 0.8, t))
	for b in SPINE + ["neck_01", "Head"]:
		var i := sk.find_bone(b)
		sk.set_bone_pose_rotation(i, sk.get_bone_pose_rotation(i).slerp(guard[i], 0.7))
	_guard_arms(1.0)
	turn(SPINE, Vector3.RIGHT, -deg_to_rad(5.0) * out)
	turn(["upperarm_r"], Vector3.RIGHT, deg_to_rad(28.0) * out)     # the kicking side's arm swings back
	turn(["lowerarm_r"], Vector3.RIGHT, deg_to_rad(12.0) * out)
	var plant: Vector3 = guard_feet["l"]
	feet["l"] = Vector3(plant.x, plant.y + 0.02 * out, plant.z)     # the standing foot stays put
	feet["r"] += Vector3(0, 0.2, 0.12) * out                       # belt height, leg nearly straight
	var p := at("pelvis")
	p.y = minf(p.y, 0.86)                                          # and the leg can reach the floor
	put("pelvis", p)
	pin(feet)
	var w := smoothstep(0.0, 0.1, t) * (1.0 - smoothstep(0.74, 0.88, t))
	_mix_guard(1.0 - w)


## A strike down at someone on the floor: he drops over his front knee and drives the fist into him, the
## other hand by his chin. The fist is out at LOW_HIT. `big` = the third hit of a string: he winds up over
## his head first. LowReach (scripts/low_reach.gd) steers the last few centimetres onto the body.
func _low(t: float, s: String, big: bool) -> void:
	var side := 1.0 if s == "l" else -1.0
	var hit := LOW_HIT_BIG if big else LOW_HIT
	var wind := smoothstep(0.0, hit * 0.45, t) * (1.0 - smoothstep(hit * 0.45, hit, t))
	var down := smoothstep(0.0, hit, t) * (1.0 - smoothstep(hit + 0.08, hit + 0.34, t))
	var blow := smoothstep(hit * 0.45, hit, t) * (1.0 - smoothstep(hit + 0.05, hit + 0.24, t))
	_stand(Vector3(0.0, -0.38 * down, (0.22 if s == "l" else 0.3) * down))
	turn(SPINE, Vector3.RIGHT, deg_to_rad(18.0 * down))
	turn(SPINE, Vector3.UP, -side * deg_to_rad((9.0 if s == "l" else 19.0) * blow - (9.0 if big else 5.0) * wind))
	turn(["neck_01", "Head"], Vector3.RIGHT, -deg_to_rad(8.0 * down))     # eyes on him, not on the floor
	pin(guard_feet)
	var hand := at("hand_" + s)
	var up := at("upperarm_" + s) + (Vector3(0.06 * side, 0.34, -0.05) if big else Vector3(0.08 * side, 0.02, -0.12))
	hand = hand.lerp(up, wind)
	hand = hand.lerp(LOW_AT + Vector3(0.05 * side, 0, 0), blow)
	limb(["upperarm_" + s, "lowerarm_" + s, "hand_" + s], hand)
	turn(["hand_" + s], Vector3.RIGHT, deg_to_rad(40.0) * blow)
	var off := "r" if s == "l" else "l"
	limb(["upperarm_" + off, "lowerarm_" + off, "hand_" + off], at("hand_" + off).lerp(at("Head") + Vector3(-0.13 * side, -0.02, 0.17), 0.8 * down))


# ---------------------------------------------------------------- helpers

func _stand(shift: Vector3) -> void:
	for i in guard.size():
		sk.set_bone_pose_rotation(i, guard[i])
	put("pelvis", guard_pelvis + shift)
	pin(guard_feet)


## Both forearms up in front of the face, chin down, knees bent. `hit` 0..1 = rocked back by a blow.
func _cover(w: float, hit: float, breath: float) -> void:
	_stand(Vector3(0, -0.05 * w - 0.03 * hit - 0.006 * breath, -0.03 * w - 0.11 * hit))
	turn(SPINE, Vector3.RIGHT, deg_to_rad(3.0 * w - 5.0 * hit))
	turn(["neck_01", "Head"], Vector3.RIGHT, deg_to_rad(6.0 * w))
	var head := at("Head")
	for s in ["l", "r"]:
		var side := 1.0 if s == "l" else -1.0
		var high := head + Vector3(0.085 * side, 0.05 - 0.03 * hit, 0.255 - 0.045 * hit)
		var hand := at("hand_" + s).lerp(high, w)
		limb(["upperarm_" + s, "lowerarm_" + s, "hand_" + s], hand)


func _mix_guard(w: float) -> void:
	if w <= 0.0:
		return
	var feet := feet_now()
	mix(guard, guard_pelvis, w)
	for s in feet:
		feet[s] = feet[s].lerp(guard_feet[s], w)
	pin(feet)


func _guard_arms(w: float) -> void:
	for s in ["l", "r"]:
		for b in ARMS:
			for i in fingers(b, s):
				sk.set_bone_pose_rotation(i, sk.get_bone_pose_rotation(i).slerp(guard[i], w))


## Bone ids for an ARMS entry: "hand_" -> hand_l; "index_0" -> index_01_l, index_02_l, index_03_l.
func fingers(b: String, s: String) -> Array:
	var out := []
	var names := [b + s] if b.ends_with("_") else [b + "1_" + s, b + "2_" + s, b + "3_" + s]
	for name_ in names:
		if sk.find_bone(name_) >= 0:
			out.append(sk.find_bone(name_))
	return out


func pose(clip: String, t: float) -> void:
	sk.reset_bone_poses()
	ap.play(clip)
	ap.seek(minf(t, ap.get_animation(clip).length - 0.0005), true)


## The clip's travel is the game's business (root motion): keep the pose over the feet's own spot.
func _strip_root() -> void:
	var i := sk.find_bone("root")
	var p := at("pelvis") - at("root") * Vector3(1, 0, 1)
	sk.set_bone_pose_position(i, sk.get_bone_rest(i).origin)
	put("pelvis", p)


func xf() -> Transform3D:
	return model.global_transform.affine_inverse() * sk.global_transform


func at(bone: String) -> Vector3:
	return xf() * sk.get_bone_global_pose(sk.find_bone(bone)).origin


func put(bone: String, p: Vector3) -> void:
	var i := sk.find_bone(bone)
	var g := sk.get_bone_global_pose(i)
	g.origin = xf().affine_inverse() * p
	sk.set_bone_global_pose(i, g)


func rots() -> Array[Quaternion]:
	var out: Array[Quaternion] = []
	for i in sk.get_bone_count():
		out.append(sk.get_bone_pose_rotation(i))
	return out


func mix(to: Array[Quaternion], pelvis: Vector3, w: float) -> void:
	var p := at("pelvis").lerp(pelvis, w)
	for i in to.size():
		sk.set_bone_pose_rotation(i, sk.get_bone_pose_rotation(i).slerp(to[i], w))
	put("pelvis", p)


## Turns each bone about a model-space axis (+X = lean forward, +Y = turn left).
func turn(bones: Array, axis: Vector3, angle: float) -> void:
	var a := (xf().basis.inverse() * axis).normalized()
	for b in bones:
		var i := sk.find_bone(b)
		var g := sk.get_bone_global_pose(i)
		sk.set_bone_global_pose(i, Transform3D(Basis(a, angle) * g.basis, g.origin))


func feet_now() -> Dictionary:
	return {"l": at("foot_l"), "r": at("foot_r")}


func pin(feet: Dictionary) -> void:
	for s in feet:
		limb(["thigh_" + s, "calf_" + s, "foot_" + s], feet[s])


func limb(names: Array, target: Vector3) -> void:
	var ids := names.map(func(b): return sk.find_bone(b))
	FootIK._two_bone(sk, ids, xf().affine_inverse() * target, Vector3.ZERO)


## Samples `f` at 60 fps: a rotation track per bone, the pelvis position, and (optional) the root
## travel of `root_from`, copied key for key so the game moves the body exactly as far as before.
func bake(length: float, f: Callable, loop := false, root_from := "") -> Animation:
	var out := Animation.new()
	out.length = length
	out.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	var tr := []
	var last := []
	for i in sk.get_bone_count():
		if sk.get_bone_name(i) == "root":
			tr.append(-1)
		else:
			var k := out.add_track(Animation.TYPE_ROTATION_3D)
			out.track_set_path(k, NodePath("Armature/Skeleton3D:" + sk.get_bone_name(i)))
			tr.append(k)
		last.append(Quaternion())
	var pt := out.add_track(Animation.TYPE_POSITION_3D)
	out.track_set_path(pt, NodePath("Armature/Skeleton3D:pelvis"))
	var frames := int(round(length * FPS))
	for n in frames + 1:
		var t := minf(n / FPS, length)
		f.call(t if not loop or n < frames else 0.0)
		for i in tr.size():
			if tr[i] < 0:
				continue
			var q := sk.get_bone_pose_rotation(i).normalized()
			if n > 0 and q.dot(last[i]) < 0.0:
				q = -q
			last[i] = q
			out.rotation_track_insert_key(tr[i], t, q)
		out.position_track_insert_key(pt, t, sk.get_bone_pose_position(sk.find_bone("pelvis")))
	if root_from != "":
		var a := ap.get_animation(root_from)
		var from := a.find_track(NodePath("Armature/Skeleton3D:root"), Animation.TYPE_POSITION_3D)
		a.copy_track(from, out)
	out.optimize(0.001, 0.002, 3)
	return out
