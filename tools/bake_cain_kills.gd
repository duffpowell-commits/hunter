extends "res://tools/bake_cain_moves.gd"
## Bakes Cain's four boss kills (two clean, two brutal), each a matched pair: what he does and what the boss does.
## res://assets/anim/cain_kills.res (clip library `kills/`), played by scripts/kill_scene.gd.
##
## Run (Godot 4.8, from the repo root):
##   godot --headless --path . --script tools/bake_cain_kills.gd
## Sources: ual1_standard.glb (Quaternius, CC0): its Idle and guard poses. All the movement is made here.
## Receipt: docs/ANIMATION_RECEIPTS.md, "Set 5".
##
## Why (Dec 23, 2026, Duff's note through Torque): Cain's kills need animations "in two registers, clean
## kills and brutal kills". Picking CLEAN or BRUTAL only showed a line of text. Dec 24, Duff on the film: "he
## should have more than one animation for each kill choice", so the hand over the mouth and the heart.
##
## One stage: Cain stands at the origin facing +Z. The boss kneels at BOSS_AT (kill_scene.gd), his back
## to Cain for the clean ones, face to face for the brutal ones. The moments (when the neck goes, when he hits the floor) live in
## kill_scene.gd, which times its sound, shake and sparks by them.

const KILLS := "res://assets/anim/cain_kills.res"
const Scene = preload("res://scripts/kill_scene.gd")
const BOSS_SNAP: Vector3 = Scene.BOSS_AT.snap
const BOSS_SLAM: Vector3 = Scene.BOSS_AT.slam
const GRIP := Scene.GRIP
const SNAP := Scene.SNAP
const SNAP_LEN: float = Scene.LENGTH.snap
const GRAB := Scene.GRAB
const HELD := Scene.HELD
const SLAM := Scene.SLAM
const FIST := Scene.FIST
const LOCK := Scene.LOCK
const LIMP := Scene.LIMP
const LAID := Scene.LAID
const STAB := Scene.STAB
const RIP := Scene.RIP
const DROP := Scene.DROP
const CRUSH := Scene.CRUSH
const SLAM_LEN: float = Scene.LENGTH.slam

var calm: Array[Quaternion] = []
var calm_pelvis := Vector3.ZERO
var calm_feet := {}


func go() -> void:
	model = (load("res://assets/models/ual1_standard.glb") as PackedScene).instantiate()
	root.add_child(model)
	await process_frame
	sk = model.find_children("*", "Skeleton3D", true, false)[0]
	ap = model.find_children("*", "AnimationPlayer", true, false)[0]
	ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	ap.playback_default_blend_time = 0.0
	pose("Punch_Jab", 0.0)
	guard = rots()                         # for its closed fists
	guard_pelvis = at("pelvis")
	pose("Idle", 0.0)
	calm = rots()
	calm_pelvis = at("pelvis")
	calm_feet = feet_now()
	var lib := AnimationLibrary.new()
	lib.add_animation("SnapCain", bake(SNAP_LEN, _snap_cain))
	lib.add_animation("SnapBoss", bake(SNAP_LEN, _snap_boss))
	lib.add_animation("SlamCain", bake(SLAM_LEN, _slam_cain))
	lib.add_animation("SlamBoss", bake(SLAM_LEN, _slam_boss))
	lib.add_animation("HushCain", bake(Scene.LENGTH.hush, _hush_cain))
	lib.add_animation("HushBoss", bake(Scene.LENGTH.hush, _hush_boss))
	lib.add_animation("HeartCain", bake(Scene.LENGTH.heart, _heart_cain))
	lib.add_animation("HeartBoss", bake(Scene.LENGTH.heart, _heart_boss))
	var err := ResourceSaver.save(lib, KILLS, ResourceSaver.FLAG_COMPRESS)
	print("BAKE %s: %d clips -> %s" % ["PASS" if err == OK else "FAIL", lib.get_animation_list().size(), KILLS])
	quit(0 if err == OK else 1)


# ---------------------------------------------------------------- clean: from behind, one turn of the head

func _snap_boss(t: float) -> void:
	_base()
	var taken := smoothstep(GRIP - 0.12, GRIP + 0.1, t)
	var pull := smoothstep(GRIP + 0.2, SNAP - 0.1, t) * (1.0 - smoothstep(SNAP - 0.02, SNAP, t))
	var snap := _hit(SNAP - 0.03, SNAP + 0.05, t)
	var breath := sin(t * 5.5) * (1.0 - smoothstep(SNAP - 0.1, SNAP, t))
	var fall := clampf((t - SNAP - 0.32) / 0.62, 0.0, 1.0)
	fall = fall * fall
	var knee := 0.07
	var sag := smoothstep(SNAP, SNAP + 0.3, t)
	# On his knees. When he goes, he goes over them, face first.
	var tip := deg_to_rad(8.0 + 4.0 * breath * 0.3) * (1.0 - taken) + deg_to_rad(5.0) * sag * (1.0 - fall) + deg_to_rad(84.0) * fall
	var up := Vector3(0, cos(tip * 0.98), sin(tip * 0.98))
	put("pelvis", Vector3(0, knee, 0.03) + up * lerpf(0.40, 0.44, fall) + Vector3(0, -0.07 * (1.0 - fall), -0.09 * (1.0 - fall)))
	turn(["pelvis"], Vector3.RIGHT, tip)
	turn(SPINE, Vector3.RIGHT, deg_to_rad(6.0) * (1.0 - taken) * (1.0 - fall) - deg_to_rad(2.0) * taken * (1.0 - snap))
	turn(["neck_01", "Head"], Vector3.RIGHT, deg_to_rad(20.0) * (1.0 - taken) - deg_to_rad(6.0) * taken * (1.0 - snap) + deg_to_rad(9.0) * snap * (1.0 - fall))
	turn(["neck_01"], Vector3.UP, deg_to_rad(-6.0 * pull + 30.0 * snap))
	turn(["Head"], Vector3.UP, deg_to_rad(-9.0 * pull + 46.0 * snap))
	turn(["neck_01"], Vector3.BACK, deg_to_rad(-15.0) * snap * (1.0 - 0.5 * fall))
	for s in ["l", "r"]:
		var x := 1.0 if s == "l" else -1.0
		limb(["thigh_" + s, "calf_" + s, "foot_" + s], Vector3(0.12 * x, 0.09, -0.40))
		turn(["foot_" + s], Vector3.RIGHT, deg_to_rad(62.0))
		# His hands come up to Cain's wrists, then nothing holds them.
		var hang := at("upperarm_" + s) + Vector3(0.09 * x, -0.50, 0.03).rotated(Vector3.RIGHT, 0.0)
		hang = hang.lerp(at("pelvis") + Vector3(0.27 * x, -0.02, 0.0), fall)
		hang.y = maxf(hang.y, 0.05)
		var plead := at("Head") + Vector3(0.17 * x, -0.13, 0.12)
		limb(["upperarm_" + s, "lowerarm_" + s, "hand_" + s], hang.lerp(plead, smoothstep(GRIP + 0.12, GRIP + 0.4, t) * (1.0 - smoothstep(SNAP, SNAP + 0.16, t))))


func _snap_cain(t: float) -> void:
	_snap_boss(t)
	var head := at("Head") + BOSS_SNAP + Vector3(0, 0.09, 0.02)
	var face := (sk.get_bone_global_pose(sk.find_bone("Head")).basis * Vector3.BACK)
	face = (xf().basis * face * Vector3(1, 0, 1)).normalized()
	_base()
	var on := smoothstep(0.08, GRIP, t) * (1.0 - smoothstep(SNAP + 0.18, SNAP + 0.5, t))
	var pull := smoothstep(GRIP + 0.2, SNAP - 0.1, t) * (1.0 - smoothstep(SNAP - 0.03, SNAP, t))
	var snap := _hit(SNAP - 0.04, SNAP + 0.04, t) * (1.0 - smoothstep(SNAP + 0.3, SNAP + 0.9, t))
	var step := smoothstep(0.0, 0.35, t) * (1.0 - smoothstep(SNAP_LEN - 0.75, SNAP_LEN - 0.1, t))
	put("pelvis", calm_pelvis + Vector3(0.0, -0.05 * step - 0.03 * snap, 0.02 * step))
	turn(SPINE, Vector3.RIGHT, deg_to_rad(5.0 * on))
	turn(SPINE, Vector3.UP, deg_to_rad(-4.0 * pull + 10.0 * snap))
	turn(["neck_01", "Head"], Vector3.RIGHT, deg_to_rad(9.0 * step))         # he looks at what he's doing, and then at what he did
	turn(["neck_01", "Head"], Vector3.UP, deg_to_rad(4.0 * pull - 7.0 * snap))
	pin({"l": calm_feet.l + Vector3(0.08, 0, 0.12) * step, "r": calm_feet.r + Vector3(-0.08, 0, -0.10) * step})
	var side := face.cross(Vector3.UP).normalized()                          # his right as the boss faces
	var chin := head + face * 0.12 + Vector3(0, -0.10, 0) - side * 0.06
	var crown := head - face * 0.09 + Vector3(0, 0.06, 0) + side * 0.07
	for s in ["l", "r"]:
		limb(["upperarm_" + s, "lowerarm_" + s, "hand_" + s], at("hand_" + s).lerp(chin if s == "l" else crown, on))
	turn(["hand_l"], Vector3.UP, deg_to_rad(-70.0) * on)
	turn(["hand_r"], Vector3.RIGHT, deg_to_rad(-35.0) * on)


# ---------------------------------------------------------------- brutal: up by the throat, down, and through

func _slam_boss(t: float) -> void:
	_base()
	var lift := smoothstep(GRAB, HELD, t)
	var fly := _hit(SLAM - 0.24, SLAM, t)
	var down := smoothstep(SLAM - 0.24, SLAM, t)
	var kick := lift * (1.0 - smoothstep(SLAM - 0.3, SLAM - 0.2, t))
	var bounce := _bump(SLAM, 0.24, t)
	var jolt := _bump(FIST, 0.34, t)
	var limp := smoothstep(FIST, FIST + 0.4, t)
	# His throat leads and the rest of him hangs off it: knees, then air, then the floor behind him.
	var kneel := Vector3(0, 0.98, 0.02)
	var high := Vector3(0.05, 1.80, 0.16)
	var floor_ := Vector3(0.0, 0.17, -0.46)
	var top := Vector3(0.0, 1.95, -0.05)
	var neck := kneel.lerp(high, lift)
	neck = neck.lerp(top, fly).lerp(floor_, fly) if fly > 0.0 else neck
	neck.y += 0.09 * bounce
	neck.z -= 0.13 * sin(PI * clampf(lift * 1.15, 0.0, 1.0))              # held off at arm's length on the way up, not nose to nose
	var tip := deg_to_rad(10.0) * (1.0 - lift) - deg_to_rad(6.0) * lift * (1.0 - down) - deg_to_rad(88.0) * fly
	turn(["pelvis"], Vector3.RIGHT, tip)
	turn(SPINE, Vector3.RIGHT, deg_to_rad(6.0) * (1.0 - lift) - deg_to_rad(5.0) * bounce + deg_to_rad(6.0) * jolt)
	turn(["neck_01", "Head"], Vector3.RIGHT, deg_to_rad(16.0) * (1.0 - smoothstep(0.1, GRAB, t)) - deg_to_rad(12.0) * _bump(GRAB - 0.06, 0.5, t) - deg_to_rad(9.0) * lift * (1.0 - fly) + deg_to_rad(10.0) * jolt)
	turn(["Head"], Vector3.UP, deg_to_rad(38.0) * limp)
	put("pelvis", at("pelvis") + neck - at("neck_01"))
	var p := at("pelvis")
	if fly > 0.0:
		p.y = maxf(p.y, 0.13)
		p.y += 0.12 * bounce + 0.05 * jolt
		put("pelvis", p)
	for s in ["l", "r"]:
		var x := 1.0 if s == "l" else -1.0
		var knees := Vector3(0.12 * x, 0.09, -0.40)
		var air := p + Vector3(0.10 * x, -0.72, -0.10) + Vector3(0, 0.16 * maxf(0.0, sin(t * 15.0 + (0.0 if x > 0 else PI))), 0.24 * sin(t * 15.0 + (0.0 if x > 0 else PI))) * kick
		var flat := Vector3(0.40 * x, 0.08 + 0.34 * bounce + 0.26 * jolt, p.z + 0.72 - 0.10 * bounce - 0.16 * jolt)
		limb(["thigh_" + s, "calf_" + s, "foot_" + s], knees.lerp(air, smoothstep(GRAB, HELD - 0.2, t)).lerp(flat, fly))
		turn(["foot_" + s], Vector3.RIGHT, deg_to_rad(62.0) * (1.0 - lift) + deg_to_rad(30.0) * lift * (1.0 - fly) - deg_to_rad(60.0) * fly)
		var hang := at("upperarm_" + s) + Vector3(0.10 * x, -0.48, 0.05)
		hang.y = maxf(hang.y, 0.08)
		var wrist := neck + Vector3(0.05 * x, -0.02, 0.17)
		var wide := Vector3(0.52 * x, 0.07 + 0.30 * bounce + 0.16 * jolt, neck.z + 0.16 - 0.1 * x)
		limb(["upperarm_" + s, "lowerarm_" + s, "hand_" + s], hang.lerp(wrist, smoothstep(GRAB, GRAB + 0.25, t)).lerp(wide, smoothstep(SLAM - 0.12, SLAM, t)))


func _slam_cain(t: float) -> void:
	_slam_boss(t)
	var throat := _across(at("neck_01"), BOSS_SLAM)
	var chest := _across(at("spine_03"), BOSS_SLAM)
	_base()
	var lift := smoothstep(GRAB, HELD, t)
	var over := _hit(SLAM - 0.24, SLAM, t)
	var hold := lift * (1.0 - over)
	var wind := smoothstep(SLAM + 0.22, FIST - 0.14, t) * (1.0 - _hit(FIST - 0.12, FIST, t))
	var blow := _hit(FIST - 0.12, FIST, t) * (1.0 - smoothstep(FIST + 0.34, FIST + 0.62, t))
	var rise := smoothstep(FIST + 0.42, SLAM_LEN - 0.12, t)
	var low := over * (1.0 - rise)
	var dig := _bump(GRAB, 0.4, t)                                          # he sinks to take the weight
	var into := smoothstep(0.02, GRAB, t) * (1.0 - smoothstep(GRAB + 0.02, GRAB + 0.3, t))      # and steps in to get him
	put("pelvis", calm_pelvis + Vector3(0.0, -0.09 * dig - 0.04 * hold - 0.44 * low + 0.10 * wind - 0.07 * into, 0.10 * hold + 0.17 * into + 0.40 * low - 0.05 * wind))
	turn(SPINE, Vector3.RIGHT, deg_to_rad(4.0 * dig + 7.0 * into - 4.0 * hold + 17.0 * low - 10.0 * wind + 5.0 * blow))
	turn(SPINE, Vector3.UP, deg_to_rad(8.0 * hold + 5.0 * low - 9.0 * wind + 9.0 * blow))
	turn(["neck_01", "Head"], Vector3.RIGHT, deg_to_rad(-9.0 * hold - 6.0 * low + 8.0 * rise * (1.0 - smoothstep(SLAM_LEN - 0.3, SLAM_LEN, t))))
	var stance := smoothstep(0.0, 0.3, t) * (1.0 - smoothstep(FIST + 0.75, SLAM_LEN - 0.12, t))
	var stride := over * (1.0 - smoothstep(FIST + 0.55, SLAM_LEN - 0.35, t))
	var foot_r: Vector3 = calm_feet.r + Vector3(-0.12, 0, -0.16) * stance + Vector3(-0.06, 0.10 * sin(PI * stride), 0.62) * stride
	pin({"l": calm_feet.l + Vector3(0.14, 0, 0.14) * stance, "r": foot_r})
	# Right hand: throat all the way to the floor, then it goes up and comes down as a fist.
	var grip := smoothstep(0.06, GRAB, t) * (1.0 - smoothstep(SLAM + 0.16, SLAM + 0.34, t))
	var r := at("hand_r").lerp(throat + (at("upperarm_r") - throat).normalized() * 0.11, grip)
	r = r.lerp(at("upperarm_r") + Vector3(-0.10, 0.42, -0.10), wind)
	r = r.lerp(chest + Vector3(0, 0.10, 0), blow)
	limb(["upperarm_r", "lowerarm_r", "hand_r"], r)
	# Left: cocked by his hip while he holds him up, then flat on the boss so he stays there.
	var l := at("hand_l").lerp(at("pelvis") + Vector3(0.24, 0.16, 0.02), hold)
	l = l.lerp(chest + Vector3(0.15, 0.10, -0.04), smoothstep(SLAM + 0.05, SLAM + 0.3, t) * (1.0 - smoothstep(FIST + 0.3, FIST + 0.55, t)))
	limb(["upperarm_l", "lowerarm_l", "hand_l"], l)
	_fist("r", smoothstep(0.1, GRAB, t) * 0.65 * (1.0 - wind) + maxf(wind, blow))
	_fist("l", hold)


# ---------------------------------------------------------------- clean: a hand over his mouth until he stops, then he's laid down

func _hush_boss(t: float) -> void:
	_base()
	var on := smoothstep(LOCK - 0.25, LOCK + 0.05, t)
	var limp := smoothstep(LIMP - 0.35, LIMP + 0.15, t)
	var fight := on * (1.0 - limp)
	var down := smoothstep(LIMP + 0.3, LAID, t)
	var jerk := fight * sin(t * 13.0) * (0.6 + 0.4 * sin(t * 4.1))
	# Upright and pulled back onto Cain, then heavy, then let down on his front, his face to one side.
	var tip := deg_to_rad(6.0) * (1.0 - on) - deg_to_rad(7.0 + 2.0 * jerk) * on * (1.0 - down) + deg_to_rad(84.0) * down
	var up := Vector3(0, cos(tip), sin(tip))
	put("pelvis", Vector3(0.02 * jerk, 0.07, 0.03) + up * lerpf(0.42, 0.44, down) + Vector3(0, -0.05 * limp * (1.0 - down) - 0.03, -0.07 * (1.0 - down)))
	turn(["pelvis"], Vector3.RIGHT, tip)
	turn(SPINE, Vector3.UP, deg_to_rad(3.5) * jerk)
	turn(SPINE, Vector3.RIGHT, deg_to_rad(-3.0) * fight + deg_to_rad(3.0) * limp * (1.0 - down))
	turn(["neck_01", "Head"], Vector3.RIGHT, deg_to_rad(16.0) * (1.0 - on) - deg_to_rad(9.0) * fight + deg_to_rad(17.0) * limp * (1.0 - down) - deg_to_rad(4.0) * down)
	turn(["Head"], Vector3.UP, deg_to_rad(4.0) * jerk + deg_to_rad(52.0) * down)
	turn(["neck_01"], Vector3.BACK, deg_to_rad(-14.0) * limp * (1.0 - down))
	for s in ["l", "r"]:
		var x := 1.0 if s == "l" else -1.0
		limb(["thigh_" + s, "calf_" + s, "foot_" + s], Vector3(0.12 * x, 0.09 + 0.05 * maxf(0.0, jerk * x), -0.40))
		turn(["foot_" + s], Vector3.RIGHT, deg_to_rad(62.0))
		var hang := at("upperarm_" + s) + Vector3(0.07 * x, -0.50, 0.04)
		hang = hang.lerp(at("Head") + Vector3(0.36 * x, 0.0, -0.12 + 0.1 * x), down)
		hang.y = maxf(hang.y, 0.05)
		# Both hands on the wrist that has him.
		var claw := at("Head") + Vector3(0.08 * x - 0.12, -0.07 + 0.02 * jerk * x, 0.20)
		limb(["upperarm_" + s, "lowerarm_" + s, "hand_" + s], hang.lerp(claw, smoothstep(LOCK, LOCK + 0.22, t) * (1.0 - smoothstep(LIMP - 0.25, LIMP + 0.12, t))))


func _hush_cain(t: float) -> void:
	_hush_boss(t)
	var where: Vector3 = Scene.BOSS_AT.hush
	var head := at("Head") + where
	var chest := at("spine_03") + where
	_base()
	var kneel := smoothstep(0.0, LOCK, t) * (1.0 - smoothstep(LAID + 0.12, Scene.LENGTH.hush - 0.1, t))
	var on := smoothstep(0.1, LOCK, t) * (1.0 - smoothstep(LIMP + 0.05, LIMP + 0.35, t))
	var squeeze := smoothstep(LOCK, LOCK + 0.3, t) * (1.0 - smoothstep(LIMP - 0.1, LIMP + 0.2, t))
	var lower := smoothstep(LIMP + 0.2, LIMP + 0.45, t) * (1.0 - smoothstep(LAID, LAID + 0.3, t))
	var bow := smoothstep(LIMP + 0.35, LAID, t)
	# Down on one knee behind him, chest to his back.
	put("pelvis", calm_pelvis + Vector3(-0.07 * kneel, -0.33 * kneel - 0.10 * bow * kneel, -0.10 * kneel + 0.22 * bow * kneel))
	turn(SPINE, Vector3.RIGHT, deg_to_rad(4.0 * on - 3.0 * squeeze + 15.0 * bow * kneel))
	turn(SPINE, Vector3.UP, deg_to_rad(9.0 * on))
	turn(["neck_01", "Head"], Vector3.RIGHT, deg_to_rad(7.0 * on + 5.0 * bow))
	turn(["neck_01", "Head"], Vector3.UP, deg_to_rad(-9.0 * on))                # his face beside the other's, not in it
	pin({"l": calm_feet.l + Vector3(0.12, 0, 0.26) * kneel, "r": calm_feet.r + Vector3(-0.06, 0.05, -0.36) * kneel})
	turn(["foot_r"], Vector3.RIGHT, deg_to_rad(38.0) * kneel)
	# Right arm: over his shoulder, elbow out, palm flat on his mouth. Then on his chest to let him down.
	turn(["upperarm_r"], Vector3.BACK, deg_to_rad(-80.0) * on)
	turn(["upperarm_r"], Vector3.RIGHT, deg_to_rad(-88.0) * lower)
	var r := at("hand_r").lerp(head + Vector3(-0.085, 0.035, 0.135), on)
	r = r.lerp(chest + Vector3(-0.08, -0.06, 0.12), lower)
	limb(["upperarm_r", "lowerarm_r", "hand_r"], r)
	_palm_r(Vector3(0.93, 0.05, 0.12), Vector3(0.1, 0, -1), on)
	turn(["upperarm_l"], Vector3.RIGHT, deg_to_rad(-60.0) * on)
	limb(["upperarm_l", "lowerarm_l", "hand_l"], at("hand_l").lerp(head + Vector3(0.05, 0.05, -0.12), on).lerp(at("pelvis") + Vector3(0.20, 0.02, 0.24), lower))
	_fist("r", on * 0.22)


# ---------------------------------------------------------------- brutal: a fist in, his heart out

func _heart_boss(t: float) -> void:
	_base()
	var hold := smoothstep(0.1, 0.35, t)
	var stab := _hit(STAB - 0.1, STAB, t)
	var hit := _bump(STAB, 0.4, t)
	var rip := _hit(RIP - 0.13, RIP, t)
	var after := _bump(RIP, 0.5, t)
	var shake := stab * (1.0 - rip) * sin(t * 24.0)
	var fall := _hit(DROP - 0.55, DROP, t)
	var bounce := _bump(DROP, 0.25, t)
	# On his knees, looking up. Pulled forward as it goes, he looks at the hand, then goes over backwards.
	var tip := deg_to_rad(5.0 - 9.0 * hold - 8.0 * hit + 13.0 * _bump(RIP - 0.13, 0.55, t)) * (1.0 - fall) - deg_to_rad(86.0) * fall
	var up := Vector3(0, cos(tip), sin(tip))
	put("pelvis", Vector3(0, 0.07, 0.03) + up * lerpf(0.40, 0.10, fall) + Vector3(0, 0.03 * bounce, -0.07 * (1.0 - fall) - 0.12 * fall))
	turn(["pelvis"], Vector3.RIGHT, tip)
	turn(SPINE, Vector3.RIGHT, deg_to_rad(5.0 * hit + 1.2 * shake - 5.0 * after * (1.0 - fall)))
	turn(["neck_01", "Head"], Vector3.RIGHT, deg_to_rad(14.0 * (1.0 - hold) - 9.0 * hold * (1.0 - stab) + 15.0 * hit - 13.0 * stab * (1.0 - hit) * (1.0 - fall)))
	turn(["Head"], Vector3.UP, deg_to_rad(-34.0) * smoothstep(DROP - 0.1, DROP + 0.2, t))
	for s in ["l", "r"]:
		var x := 1.0 if s == "l" else -1.0
		var spread := Vector3(0.34 * x, 0.08 + 0.05 * bounce, 0.44 - 0.12 * x)
		limb(["thigh_" + s, "calf_" + s, "foot_" + s], Vector3(0.12 * x, 0.09, -0.40).lerp(spread, smoothstep(DROP - 0.5, DROP + 0.05, t)))
		turn(["foot_" + s], Vector3.RIGHT, deg_to_rad(62.0) * (1.0 - fall) - deg_to_rad(50.0) * fall)
		var hang := at("upperarm_" + s) + Vector3(0.10 * x, -0.48, 0.04)
		var clutch := at("spine_03") + Vector3(0.06 * x, -0.01, 0.24 - 0.09 * rip)
		var wide := at("spine_03") + Vector3(0.60 * x, 0.0, 0.10 + 0.12 * x)
		wide.y = 0.06 + 0.08 * bounce
		var h := hang.lerp(clutch, smoothstep(STAB + 0.02, STAB + 0.22, t)).lerp(wide, smoothstep(DROP - 0.4, DROP, t))
		h.y = maxf(h.y, 0.05)
		limb(["upperarm_" + s, "lowerarm_" + s, "hand_" + s], h)


func _heart_cain(t: float) -> void:
	_heart_boss(t)
	var where: Vector3 = Scene.BOSS_AT.heart
	var chest := _across(at("spine_03"), where)
	var shoulder := _across(at("upperarm_l"), where)
	_base()
	var end: float = Scene.LENGTH.heart
	var in_ := smoothstep(0.0, 0.32, t) * (1.0 - smoothstep(RIP + 0.1, RIP + 0.6, t))
	var wind := smoothstep(0.35, STAB - 0.16, t) * (1.0 - _hit(STAB - 0.1, STAB, t))
	var stab := _hit(STAB - 0.1, STAB, t) * (1.0 - _hit(RIP - 0.13, RIP, t))
	var twist := stab * smoothstep(STAB + 0.25, RIP - 0.15, t)
	var pull := _bump(RIP - 0.13, 0.6, t)
	var show := smoothstep(RIP - 0.1, RIP + 0.35, t) * (1.0 - smoothstep(CRUSH + 0.25, end - 0.08, t))
	var crush := _hit(CRUSH - 0.08, CRUSH, t) * (1.0 - smoothstep(CRUSH + 0.3, end - 0.1, t))
	put("pelvis", calm_pelvis + Vector3(0.0, -0.13 * in_ - 0.05 * stab, 0.10 * in_ - 0.05 * wind + 0.06 * stab - 0.05 * pull))
	turn(SPINE, Vector3.RIGHT, deg_to_rad(8.0 * in_ - 5.0 * wind + 4.0 * stab - 5.0 * pull))
	turn(SPINE, Vector3.UP, deg_to_rad(-11.0 * wind + 10.0 * stab - 9.0 * pull - 4.0 * show))
	turn(["neck_01", "Head"], Vector3.RIGHT, deg_to_rad(3.0 * in_ + 4.0 * show + 9.0 * smoothstep(CRUSH + 0.35, end - 0.2, t) * (1.0 - smoothstep(end - 0.2, end, t))))
	turn(["neck_01", "Head"], Vector3.UP, deg_to_rad(-7.0 * show))
	pin({"l": calm_feet.l + Vector3(0.10, 0, 0.20) * in_, "r": calm_feet.r + Vector3(-0.10, 0, -0.18) * in_})
	limb(["upperarm_l", "lowerarm_l", "hand_l"], at("hand_l").lerp(shoulder + Vector3(0.0, 0.08, -0.03), smoothstep(0.08, 0.32, t) * (1.0 - smoothstep(RIP - 0.02, RIP + 0.2, t))))
	# Back past his ribs, straight in to the wrist, a turn, and out with it: up where they can both see.
	var r := at("hand_r").lerp(at("upperarm_r") + Vector3(-0.07, -0.20, -0.24), wind)
	r = r.lerp(chest + Vector3(0, 0, -0.03), stab)
	r = r.lerp(at("upperarm_r") + Vector3(0.06, -0.08 - 0.03 * crush, 0.47), show)
	limb(["upperarm_r", "lowerarm_r", "hand_r"], r)
	turn(["hand_r"], Vector3.BACK, deg_to_rad(55.0) * twist)
	_fist("r", maxf(maxf(wind, stab) * (1.0 - twist * 0.4), maxf(show * 0.42, crush)))


# ---------------------------------------------------------------- helpers

func _base() -> void:
	sk.reset_bone_poses()
	for i in calm.size():
		sk.set_bone_pose_rotation(i, calm[i])
	put("pelvis", calm_pelvis)


## His right hand turned so the fingers run along `along` and the palm faces `at_`.
func _palm_r(along: Vector3, at_: Vector3, w: float) -> void:
	var i := sk.find_bone("hand_r")
	var g := sk.get_bone_global_pose(i)
	var inv := g.affine_inverse()
	var spot := func(b: String) -> Vector3: return inv * sk.get_bone_global_pose(sk.find_bone(b)).origin
	var f: Vector3 = (spot.call("middle_01_r") as Vector3).normalized()
	var a: Vector3 = spot.call("index_01_r") - spot.call("pinky_01_r")
	var have := Basis(f, a.cross(f).normalized(), f.cross(a.cross(f)).normalized())
	var turned := xf().basis.orthonormalized().inverse()
	var f2 := along.normalized()
	var p2 := (at_ - f2 * at_.dot(f2)).normalized()
	var want := turned * Basis(f2, p2, f2.cross(p2))
	g.basis = Basis(g.basis.get_rotation_quaternion().slerp((want * have.inverse()).get_rotation_quaternion(), w))
	sk.set_bone_global_pose(i, g)


## A point on the boss, seen from Cain's side of the stage (they face each other).
func _across(p: Vector3, where: Vector3) -> Vector3:
	return where + Vector3(-p.x, p.y, -p.z)


## 0 to 1, starting slow and arriving at full speed: a blow, not a glide.
func _hit(from: float, to: float, t: float) -> float:
	var u := clampf((t - from) / (to - from), 0.0, 1.0)
	return u * u


## Up and back once, starting at `from`.
func _bump(from: float, length: float, t: float) -> float:
	var u := (t - from) / length
	return sin(PI * sqrt(u)) if u > 0.0 and u < 1.0 else 0.0


func _fist(s: String, w: float) -> void:
	for b in ["thumb_0", "index_0", "middle_0", "ring_0", "pinky_0"]:
		for i in fingers(b, s):
			sk.set_bone_pose_rotation(i, sk.get_bone_pose_rotation(i).slerp(guard[i], clampf(w, 0.0, 1.0)))
