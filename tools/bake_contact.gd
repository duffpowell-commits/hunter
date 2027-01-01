extends "res://tools/bake_cain_moves.gd"
## Bakes the strikes and grabs that meet a body: res://assets/anim/contact.res (clip library `touch/`).
##
## Run (Godot 4.8, from the repo root):
##   godot --headless --path . --script tools/bake_contact.gd
## Sources: ual1_standard.glb, ual2_standard.glb (Quaternius, CC0), and cain_moves.res. The movement is made here.
## Receipt: docs/ANIMATION_RECEIPTS.md, "Set 6".
##
## Why (Jan 1, 2027, Duff: "do what you can to make the hits and grabs in devil you owe more realistic"): with empty
## hands Cain swung an invisible sword (HEAVY, TAKEDOWN, SILENT KILL, SPIN), bashed with a shield he hasn't got (LUNGE)
## and threw nothing (LAUNCHER); everyone else had one claw swipe for everything. Here each blow goes somewhere, and
## a grab is a matched pair. Which move shows which clip is data/strikes.json; who is how far away when it lands is the
## game's business (Character3D.stand_off), so every clip stays on its own spot.

const CONTACT_LIB := "res://assets/anim/contact.res"
## Seconds into each clip when it lands, and where the other one stands then (m, root to root). data/strikes.json uses them.
const HEAVY := 0.38
const BARGE := 0.24
const SPIN := 0.34
const UPPER := 0.32
const THROW := 0.3
const SLAMMED := 0.58                  # throw: his back meets the floor
const THROW_AT := 0.62
const CHOKE := 0.24                    # choke: the hand is over his mouth
const SNAPPED := 0.8
const LAID_DOWN := 1.4
const CHOKE_AT := 0.40
const EMBRACE := 0.34
const THRUST := 0.3
const SMASH := 0.5

var eye := 0.0                         # where his head is in the guard (m up)
var idle: Array[Quaternion] = []
var idle_pelvis := Vector3.ZERO
var idle_feet := {}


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
	ap.add_animation_library("cain", load("res://assets/anim/cain_moves.res"))
	pose("Idle", 0.0)
	idle = rots()
	idle_pelvis = at("pelvis")
	idle_feet = feet_now()
	pose("Punch_Jab", 0.0)
	guard = rots()
	guard_pelvis = at("pelvis")
	guard_feet = feet_now()
	eye = at("Head").y
	var lib := AnimationLibrary.new()
	lib.add_animation("Hook", bake(1.0667, _in_place.bind("cain/Hook", 0.3))); print("CLIP Hook")
	lib.add_animation("SlashA", bake(0.95, _slash.bind("A"))); print("CLIP SlashA")
	lib.add_animation("SlashB", bake(0.95, _slash.bind("B"))); print("CLIP SlashB")
	lib.add_animation("SlashC", bake(1.2, _in_place.bind("ual2/Sword_Regular_C", 0.25))); print("CLIP SlashC")
	lib.add_animation("Heavy", bake(0.95, _overhand)); print("CLIP Heavy")
	lib.add_animation("Barge", bake(0.85, _barge)); print("CLIP Barge")
	lib.add_animation("Spin", bake(0.8, _spin)); print("CLIP Spin")
	lib.add_animation("Upper", bake(0.85, _upper)); print("CLIP Upper")
	lib.add_animation("Throw", bake(1.1, _throw)); print("CLIP Throw")
	lib.add_animation("Thrown", bake(1.1, _thrown)); print("CLIP Thrown")
	lib.add_animation("Choke", bake(1.9, _choke)); print("CLIP Choke")
	lib.add_animation("Choked", bake(1.9, _choked)); print("CLIP Choked")
	lib.add_animation("Embrace", bake(1.1, _embrace)); print("CLIP Embrace")
	lib.add_animation("Thrust", bake(0.9, _thrust)); print("CLIP Thrust")
	lib.add_animation("Smash", bake(1.2, _smash)); print("CLIP Smash")
	var err := ResourceSaver.save(lib, CONTACT_LIB, ResourceSaver.FLAG_COMPRESS)
	print("BAKE %s: %d clips -> %s" % ["PASS" if err == OK else "FAIL", lib.get_animation_list().size(), CONTACT_LIB])
	quit(0 if err == OK else 1)


# ---------------------------------------------------------------- strikes

## A clip that walks forward as it swings, kept over its own feet: `keep` of the travel is left. In close, the whole
## clip used to carry Cain's head and shoulders through the man he was hitting.
func _in_place(t: float, clip: String, keep: float) -> void:
	pose(clip, t)
	_hold_spot(keep)
	var over := minf(ap.get_animation(clip).length, 1.2)
	_mix_guard(1.0 - smoothstep(0.0, 0.06, t) * (1.0 - smoothstep(over - 0.3, over, t)))


func _slash(t: float, which: String) -> void:
	var first := "ual2/Sword_Regular_" + which
	var cut: float = ap.get_animation(first).length
	if t < cut:
		pose(first, t)
	else:
		pose(first + "_Rec", t - cut)
	_hold_spot(0.3)
	_mix_guard(1.0 - smoothstep(0.0, 0.06, t) * (1.0 - smoothstep(0.7, 0.95, t)))


## The clip's own walk (its root bone) goes, and all but `keep` of how far the hips get ahead of it.
func _hold_spot(keep: float) -> void:
	var feet := feet_now()
	var gone := at("root") * Vector3(1, 0, 1)
	var hips := at("pelvis") - gone
	gone.z += hips.z * (1.0 - keep)
	sk.set_bone_pose_position(sk.find_bone("root"), sk.get_bone_rest(sk.find_bone("root")).origin)
	put("pelvis", hips - Vector3(0, 0, hips.z * (1.0 - keep)))
	for s in feet:
		feet[s] -= gone
	pin(feet)


## HEAVY with bare hands: he loads his back leg, the left hand finds the range, and the right comes over the top with
## his whole weight behind it, through the jaw and down.
func _overhand(t: float) -> void:
	var wind := smoothstep(0.0, 0.2, t) * (1.0 - smoothstep(0.24, HEAVY, t))
	var blow := smoothstep(0.24, HEAVY, t) * (1.0 - smoothstep(0.55, 0.9, t))
	var past := smoothstep(HEAVY, HEAVY + 0.16, t) * (1.0 - smoothstep(0.6, 0.92, t))
	_stand(Vector3(-0.03 * wind, -0.07 * wind - 0.13 * blow - 0.05 * past, -0.11 * wind + 0.25 * blow + 0.03 * past))
	turn(["pelvis"], Vector3.UP, deg_to_rad(-16.0 * wind + 22.0 * blow))
	turn(SPINE, Vector3.UP, deg_to_rad(-11.0 * wind + 13.0 * blow + 4.0 * past))
	turn(SPINE, Vector3.RIGHT, deg_to_rad(-3.0 * wind + 6.0 * blow + 4.0 * past))
	turn(SPINE, Vector3.BACK, deg_to_rad(-3.0 * wind + 4.0 * blow))
	_eyes_front(-16.0 * wind + 22.0 * blow - 33.0 * wind + 39.0 * blow)
	var feet: Dictionary = guard_feet.duplicate()
	feet["l"] += Vector3(0, 0, 0.12 * wind + 0.2 * blow)
	pin(feet)
	var r := at("hand_r")
	r = r.lerp(at("upperarm_r") + Vector3(-0.17, 0.31, -0.16), wind)
	r = r.lerp(Vector3(-0.02, eye - 0.01, 0.88), blow * (1.0 - past))
	r = r.lerp(Vector3(0.24, eye - 0.52, 0.66), past)
	hand("r", r)
	var l := at("hand_l").lerp(Vector3(0.10, eye - 0.06, 0.52), wind)
	l = l.lerp(at("Head") + Vector3(0.15, -0.12, 0.10), blow)
	hand("l", l)
	turn(["hand_r"], Vector3.RIGHT, deg_to_rad(34.0) * blow)


## LUNGE: he goes in behind his left shoulder, low, and through.
func _barge(t: float) -> void:
	var load := smoothstep(0.0, 0.1, t) * (1.0 - smoothstep(0.1, BARGE, t))
	var hit := smoothstep(0.06, BARGE, t) * (1.0 - smoothstep(0.42, 0.8, t))
	_stand(Vector3(0, -0.10 * load - 0.17 * hit, -0.06 * load + 0.16 * hit))
	turn(["pelvis"], Vector3.UP, deg_to_rad(-34.0) * hit)
	turn(SPINE, Vector3.UP, deg_to_rad(-9.0) * hit)
	turn(SPINE, Vector3.RIGHT, deg_to_rad(9.0) * hit + deg_to_rad(4.0) * load)
	_eyes_front(-61.0 * hit)
	pin({"l": guard_feet.l + Vector3(-0.04, 0, 0.16) * hit, "r": guard_feet.r + Vector3(0, 0.02, -0.16) * hit})
	hand("l", at("hand_l").lerp(at("upperarm_r") + Vector3(0.06, 0.0, 0.15), hit))         # forearm across his own chest
	hand("r", at("hand_r").lerp(at("pelvis") + Vector3(-0.22, 0.16, 0.02), hit))


## SPIN and FINISHER: all the way round on the ball of the left foot, the back of the right fist leading.
func _spin(t: float) -> void:
	var wind := smoothstep(0.0, 0.08, t) * (1.0 - smoothstep(0.08, 0.16, t))
	var yaw := 18.0 * wind - 262.0 * _ease_in(t / SPIN) - 98.0 * smoothstep(SPIN, SPIN + 0.24, t)
	var out := smoothstep(0.12, SPIN, t) * (1.0 - smoothstep(SPIN + 0.06, SPIN + 0.3, t))
	var low := smoothstep(0.0, 0.16, t) * (1.0 - smoothstep(0.45, 0.72, t))
	_stand(Vector3(0, -0.09 * low, 0.05 * out))
	var a := deg_to_rad(yaw)
	turn(["pelvis"], Vector3.UP, a)
	turn(SPINE, Vector3.UP, deg_to_rad(-6.0) * out + deg_to_rad(5.0) * wind)
	var hub: Vector3 = guard_feet.l
	var feet := {}
	for s in ["l", "r"]:
		var off: Vector3 = guard_feet[s] - Vector3(0, 0, 0.06)
		feet[s] = off.rotated(Vector3.UP, a) + Vector3(0, 0, 0.06)
		var swing := sin(clampf(t / (SPIN + 0.2), 0.0, 1.0) * PI * (2.0 if s == "r" else 3.0))
		feet[s].y = hub.y + 0.07 * maxf(0.0, swing if s == "r" else -swing)
	pin(feet)
	var side := Vector3(-1, 0, 0.12).rotated(Vector3.UP, a + deg_to_rad(-14.0) * out)
	hand("r", at("hand_r").lerp(at("upperarm_r") + side * 0.56 + Vector3(0, 0.06, 0), out))
	hand("l", at("hand_l").lerp(at("upperarm_l") - side * 0.34 + Vector3(0, -0.12, 0), 0.8 * out))


## LAUNCHER: down under his guard, then up through the chin with both legs.
func _upper(t: float) -> void:
	var dip := smoothstep(0.0, 0.16, t) * (1.0 - smoothstep(0.18, UPPER, t))
	var up := smoothstep(0.18, UPPER, t) * (1.0 - smoothstep(0.5, 0.82, t))
	var past := smoothstep(UPPER, UPPER + 0.14, t) * (1.0 - smoothstep(0.55, 0.84, t))
	_stand(Vector3(-0.05 * dip, -0.25 * dip + 0.05 * up, 0.04 * dip + 0.14 * up))
	turn(["pelvis"], Vector3.UP, deg_to_rad(-18.0 * dip + 20.0 * up))
	turn(SPINE, Vector3.UP, deg_to_rad(-8.0 * dip + 11.0 * up))
	turn(SPINE, Vector3.RIGHT, deg_to_rad(8.0 * dip - 4.0 * up - 2.0 * past))
	_eyes_front(-42.0 * dip + 53.0 * up)
	var feet: Dictionary = guard_feet.duplicate()
	feet["r"] += Vector3(0.02, 0.05, 0.08) * up                     # up on his toes
	feet["l"] += Vector3(0, 0.02, 0.05) * up
	pin(feet)
	var r := at("hand_r").lerp(at("pelvis") + Vector3(-0.23, -0.02, 0.02), dip)
	r = r.lerp(Vector3(-0.01, eye - 0.13, 0.52), up * (1.0 - past)).lerp(Vector3(0.02, eye + 0.2, 0.44), past)
	hand("r", r)
	turn(["hand_r"], Vector3.RIGHT, deg_to_rad(-55.0) * up)
	hand("l", at("hand_l").lerp(at("Head") + Vector3(0.13, -0.1, 0.13), maxf(dip, up)))


# ---------------------------------------------------------------- grabs

## Where the thrown man's neck is, on Cain's stage: standing in front of him, a hand's width off the floor in his fists,
## then over Cain's hip-line and down on his back.
func _neck_path(t: float) -> Vector3:
	var stand := Vector3(0, eye - 0.13, THROW_AT)
	var high := Vector3(0.02, eye + 0.03, THROW_AT - 0.08)
	var floor_ := Vector3(0.05, 0.15, THROW_AT + 0.30)
	var p := stand.lerp(high, smoothstep(THROW, THROW + 0.12, t))
	var fall := _ease_in((t - THROW - 0.1) / (SLAMMED - THROW - 0.1))
	p = p.lerp(floor_, fall)
	p.z += 0.20 * sin(PI * fall)                                     # an arc, not a straight line through Cain's knee
	p.y += 0.05 * _bump(SLAMMED, 0.16, t)
	return p


## TAKEDOWN: both hands in his collar, off his feet, and down on his back with Cain's weight behind him.
func _throw(t: float) -> void:
	var on := smoothstep(0.06, THROW, t)
	var off := smoothstep(SLAMMED + 0.1, SLAMMED + 0.26, t)
	var down := smoothstep(THROW + 0.12, SLAMMED, t) * (1.0 - smoothstep(SLAMMED + 0.16, 1.06, t))
	var haul := smoothstep(THROW, THROW + 0.12, t) * (1.0 - smoothstep(THROW + 0.12, SLAMMED, t))
	_stand(Vector3(0, -0.05 * on * (1.0 - down) + 0.03 * haul - 0.36 * down, 0.06 * on - 0.08 * haul + 0.27 * down))
	turn(SPINE, Vector3.RIGHT, deg_to_rad(3.0 * on - 7.0 * haul + 16.0 * down))
	turn(SPINE, Vector3.UP, deg_to_rad(4.0 * down))
	turn(["neck_01", "Head"], Vector3.RIGHT, deg_to_rad(3.0 * down))
	pin({"l": guard_feet.l + Vector3(0.02, 0, 0.26) * down, "r": guard_feet.r + Vector3(0, 0.06, -0.26) * down})
	var neck := _neck_path(t)
	for s in ["l", "r"]:
		var x := 1.0 if s == "l" else -1.0
		var to := neck + Vector3(0.085 * x, -0.02, -0.075).lerp(Vector3(0.10 * x, 0.10, -0.04), down)
		hand(s, at("hand_" + s).lerp(to, on * (1.0 - off)))


func _thrown(t: float) -> void:
	_base_idle()
	var neck := _neck_path(maxf(t, THROW))
	neck = Vector3(-neck.x, neck.y, THROW_AT - neck.z)               # his own side of the stage: he faces Cain
	var up := smoothstep(THROW, THROW + 0.12, t)
	var fall := clampf((t - THROW - 0.1) / (SLAMMED - THROW - 0.1), 0.0, 1.0)
	var tilt := deg_to_rad(-14.0 * up * (1.0 - fall)) - deg_to_rad(88.0) * _ease_in(fall)
	var caught := smoothstep(THROW - 0.1, THROW, t)
	var spine_up := Vector3(0, cos(tilt), sin(tilt))
	var stood := at("neck_01") - at("pelvis")
	turn(["pelvis"], Vector3.RIGHT, tilt)
	var p := neck - spine_up * stood.length()
	p.y = maxf(p.y, 0.13)
	put("pelvis", at("pelvis").lerp(p, caught))
	turn(SPINE, Vector3.RIGHT, deg_to_rad(5.0) * up * (1.0 - fall) + deg_to_rad(3.0) * sin(PI * fall))
	turn(["neck_01", "Head"], Vector3.RIGHT, deg_to_rad(11.0) * up * (1.0 - _ease_in(fall)) - deg_to_rad(10.0) * _bump(SLAMMED, 0.14, t))
	var hips := at("pelvis")
	var kick := sin(PI * clampf(fall * 1.05, 0.0, 1.0))
	for s in ["l", "r"]:
		var x := 1.0 if s == "l" else -1.0
		var hang := hips + Vector3(0.10 * x, -0.80, 0.10 + 0.1 * (x + 1.0))
		var air := hips + Vector3(0.14 * x, 0.10 + 0.14 * (x + 1.0), 0.76)
		var flat := hips + Vector3(0.16 * x, 0.0, 0.83)            # nearly straight, so no knee goes under the floor
		flat.y = 0.09 + 0.10 * _bump(SLAMMED, 0.2, t)
		var foot: Vector3 = (idle_feet[s] as Vector3).lerp(hang, up)
		foot = foot.lerp(air, smoothstep(0.1, 0.7, fall)).lerp(flat, smoothstep(0.8, 1.0, fall) if t < SLAMMED + 0.2 else 1.0)
		foot.y = maxf(foot.y, 0.07)
		leg(s, foot)
		# His hands go to Cain's wrists, then out to the floor.
		var hold := at("neck_01") + Vector3(0.13 * x, -0.05, 0.20)
		var wide := at("upperarm_" + s) + Vector3(0.36 * x, 0.0, -0.10 + 0.2 * kick)
		wide.y = maxf(0.07, at("upperarm_" + s).y + 0.22 * kick - 0.06)
		hand(s, at("hand_" + s).lerp(hold, smoothstep(THROW, THROW + 0.1, t)).lerp(wide, smoothstep(0.3, 0.9, fall)))


## Where the choked man's head is on Cain's stage: pulled back onto his shoulder, then down between his knees.
func _head_path(t: float) -> Vector3:
	var stand := Vector3(0.0, eye + 0.07, CHOKE_AT + 0.03)
	var held := Vector3(0.05, eye - 0.08, 0.27)
	var laid := Vector3(0.04, 0.30, 0.34)
	return stand.lerp(held, smoothstep(CHOKE - 0.06, CHOKE + 0.2, t)).lerp(laid, smoothstep(SNAPPED + 0.12, LAID_DOWN, t))


## SILENT KILL: up out of the crouch behind him, a hand over his mouth, the other arm round his neck. One jerk, and he's
## let down without a sound.
func _choke(t: float) -> void:
	_base_idle()
	var rise := smoothstep(0.0, CHOKE, t)
	var on := smoothstep(0.05, CHOKE, t) * (1.0 - smoothstep(LAID_DOWN, LAID_DOWN + 0.2, t))
	var jerk := _bump(SNAPPED - 0.05, 0.26, t)
	var down := smoothstep(SNAPPED + 0.12, LAID_DOWN, t) * (1.0 - smoothstep(LAID_DOWN + 0.14, 1.88, t))
	put("pelvis", idle_pelvis + Vector3(0.0, -0.26 * (1.0 - rise) - 0.06 * on * (1.0 - down) - 0.40 * down, 0.05 * on - 0.12 * down))
	turn(SPINE, Vector3.RIGHT, deg_to_rad(13.0 * (1.0 - rise) + 1.5 * on + 11.0 * down))
	turn(SPINE, Vector3.UP, deg_to_rad(5.0 * on * (1.0 - down) + 9.0 * jerk))
	turn(["neck_01", "Head"], Vector3.UP, deg_to_rad(-9.0 * on * (1.0 - down)))
	turn(["neck_01", "Head"], Vector3.RIGHT, deg_to_rad(8.0 * down))
	pin({"l": idle_feet.l + Vector3(0.07, 0, 0.16) * maxf(rise, down), "r": idle_feet.r + Vector3(-0.07, 0, -0.16) * maxf(rise, down) + Vector3(0, 0.05, -0.20) * down})
	var head := _head_path(t)
	var mouth := head + Vector3(0.05, -0.04, 0.13)
	var throat := head + Vector3(0.09, -0.16, 0.10)
	hand("l", at("hand_l").lerp(mouth + Vector3(0.06, 0, 0) * jerk, on))
	hand("r", at("hand_r").lerp(throat, on))
	turn(["hand_l"], Vector3.UP, deg_to_rad(-60.0) * on)
	turn(["hand_r"], Vector3.UP, deg_to_rad(55.0) * on)


func _choked(t: float) -> void:
	_base_idle()
	var held := smoothstep(CHOKE - 0.06, CHOKE + 0.2, t)
	var gone := smoothstep(SNAPPED, SNAPPED + 0.2, t)
	var down := smoothstep(SNAPPED + 0.12, LAID_DOWN, t)
	var fight := held * (1.0 - gone)
	var jerk := smoothstep(SNAPPED - 0.04, SNAPPED + 0.03, t)
	var twitch := sin(t * 31.0) * fight
	var head := _head_path(t) - Vector3(0, 0, CHOKE_AT)
	var tilt := deg_to_rad(-13.0) * held * (1.0 - down) - deg_to_rad(52.0) * down
	turn(["pelvis"], Vector3.RIGHT, tilt * 0.8)
	turn(SPINE, Vector3.RIGHT, tilt * 0.2 / 3.0 - deg_to_rad(2.5) * fight)
	turn(["neck_01", "Head"], Vector3.RIGHT, deg_to_rad(-7.0) * fight + deg_to_rad(13.0) * gone * (1.0 - 0.4 * down))
	turn(["neck_01", "Head"], Vector3.UP, deg_to_rad(-6.0) * fight + deg_to_rad(31.0) * jerk)
	turn(["neck_01"], Vector3.BACK, deg_to_rad(-12.0) * jerk)
	var p := at("pelvis") + (head - at("Head")) * held
	p.y = maxf(p.y, 0.14)
	put("pelvis", p + Vector3(0.015 * twitch, 0, 0))
	for s in ["l", "r"]:
		var x := 1.0 if s == "l" else -1.0
		var foot: Vector3 = idle_feet[s] + Vector3(0, 0, 0.05 * held)
		foot += Vector3(0.0, 0.05 * maxf(0.0, twitch * x), 0.10 * maxf(0.0, twitch * x))        # heels scrape
		foot = foot.lerp(Vector3(0.13 * x, 0.09, at("pelvis").z + 0.83), down)
		leg(s, foot)
		var claw := at("neck_01") + Vector3(0.10 * x, -0.02 + 0.015 * twitch, 0.20)
		var limp := at("upperarm_" + s) + Vector3(0.10 * x, -0.50, 0.04).lerp(Vector3(0.28 * x, -0.24, 0.16), down)
		limp.y = maxf(limp.y, 0.06)
		hand(s, at("hand_" + s).lerp(claw, smoothstep(CHOKE, CHOKE + 0.16, t)).lerp(limp, gone))


## Hollis's EMBRACE: arms wide, then shut round him and held.
func _embrace(t: float) -> void:
	_base_idle()
	var open := smoothstep(0.0, 0.2, t) * (1.0 - smoothstep(0.2, EMBRACE, t))
	var shut := smoothstep(0.18, EMBRACE, t) * (1.0 - smoothstep(0.66, 0.9, t))
	put("pelvis", idle_pelvis + Vector3(0, -0.03 * open - 0.07 * shut, -0.05 * open + 0.10 * shut))
	turn(SPINE, Vector3.RIGHT, deg_to_rad(-4.0 * open + 5.0 * shut))
	turn(["neck_01", "Head"], Vector3.RIGHT, deg_to_rad(7.0 * shut))
	pin({"l": idle_feet.l + Vector3(0.05, 0, 0.18) * maxf(open, shut), "r": idle_feet.r + Vector3(-0.05, 0, -0.10) * maxf(open, shut)})
	for s in ["l", "r"]:
		var x := 1.0 if s == "l" else -1.0
		var wide := at("upperarm_" + s) + Vector3(0.44 * x, 0.02, 0.24)
		var round_ := Vector3(0.05 * x, eye - (0.24 if s == "l" else 0.36), 0.50)
		hand(s, at("hand_" + s).lerp(wide, open).lerp(round_, shut))


## Ines's lunge: the back leg drives, the arm goes out straight and the blade with it.
func _thrust(t: float) -> void:
	_base_idle()
	var draw := smoothstep(0.0, 0.14, t) * (1.0 - smoothstep(0.14, 0.24, t))
	var out := smoothstep(0.14, THRUST, t) * (1.0 - smoothstep(0.46, 0.84, t))
	var set_ := smoothstep(0.0, 0.14, t) * (1.0 - smoothstep(0.6, 0.88, t))
	put("pelvis", idle_pelvis + Vector3(0, -0.07 * set_ - 0.13 * out, -0.06 * draw + 0.20 * out))
	turn(["pelvis"], Vector3.UP, deg_to_rad(44.0) * set_)
	turn(SPINE, Vector3.UP, deg_to_rad(5.0) * out)
	turn(SPINE, Vector3.RIGHT, deg_to_rad(3.0) * out)
	_eyes_front(50.0 * set_)
	pin({"r": idle_feet.r + Vector3(0.05, 0, 0.18) * set_ + Vector3(0, 0, 0.42) * out, "l": idle_feet.l + Vector3(0, 0.02, -0.40) * set_})
	hand("r", at("hand_r").lerp(Vector3(-0.12, eye - 0.28, 0.16), draw).lerp(Vector3(-0.03, eye - 0.26, 0.74), out))
	hand("l", at("hand_l").lerp(at("upperarm_l") + Vector3(0.20, 0.16, -0.34), set_))
	_blade_to(Vector3(0, -0.02, 1), set_)


## Price's GAVEL and Rook's QUAKE: both fists over his head, then the floor.
func _smash(t: float) -> void:
	var up := smoothstep(0.0, 0.3, t) * (1.0 - smoothstep(0.34, SMASH, t))
	var down := smoothstep(0.34, SMASH, t) * (1.0 - smoothstep(0.72, 1.16, t))
	_stand(Vector3(0, 0.03 * up - 0.34 * down, -0.07 * up + 0.14 * down))
	turn(SPINE, Vector3.RIGHT, deg_to_rad(-9.0 * up + 17.0 * down))
	turn(["neck_01", "Head"], Vector3.RIGHT, deg_to_rad(-6.0 * down))
	pin({"l": guard_feet.l + Vector3(0.03, 0, 0.12) * down, "r": guard_feet.r + Vector3(0, 0.05, -0.16) * down})
	for s in ["l", "r"]:
		var x := 1.0 if s == "l" else -1.0
		hand(s, at("hand_" + s).lerp(at("Head") + Vector3(0.07 * x, 0.34, -0.06), up).lerp(Vector3(0.08 * x, 0.16, 0.66), down))


# ---------------------------------------------------------------- helpers

## A leg whose knee points `knee` (for someone off his feet: the plain solver lets it fold through the floor).
func leg(s: String, foot: Vector3, knee := Vector3(0, 0.8, 0.6)) -> void:
	var hip := at("thigh_" + s)
	var i := sk.find_bone("thigh_" + s)
	var g := sk.get_bone_global_pose(i)
	var is_ := (at("calf_" + s) - hip).normalized()
	var want := (hip.lerp(foot, 0.5) + knee.normalized() * 0.3 - hip).normalized()
	var b := xf().basis.orthonormalized()
	sk.set_bone_global_pose(i, Transform3D(b.inverse() * Basis(Quaternion(is_, want)) * b * g.basis, g.origin))
	limb(["thigh_" + s, "calf_" + s, "foot_" + s], foot)

func hand(s: String, to: Vector3) -> void:
	if at("hand_" + s).distance_to(to) < 0.002:      # there already; a straight arm has no elbow to solve for
		return
	limb(["upperarm_" + s, "lowerarm_" + s, "hand_" + s], to)


## Every frame starts from a clean skeleton: the solver writes a hair of scale and travel into each bone it turns.
func _stand(shift: Vector3) -> void:
	sk.reset_bone_poses()
	super._stand(shift)


func _base_idle() -> void:
	sk.reset_bone_poses()
	for i in idle.size():
		sk.set_bone_pose_rotation(i, idle[i])
	put("pelvis", idle_pelvis)


## His eyes stay on the man while his shoulders turn `deg` away.
func _eyes_front(deg: float) -> void:
	turn(["neck_01", "Head"], Vector3.UP, -deg_to_rad(clampf(deg, -75.0, 75.0)) * 0.42)


## Turns the right hand so what it holds (the hand's own +Z) points along `dir`.
func _blade_to(dir: Vector3, w: float) -> void:
	var i := sk.find_bone("hand_r")
	var g := sk.get_bone_global_pose(i)
	var is_ := (xf().basis * g.basis.z).normalized()
	var q := Quaternion().slerp(Quaternion(is_, dir.normalized()), w)
	var b := xf().basis.orthonormalized()
	sk.set_bone_global_pose(i, Transform3D(b.inverse() * Basis(q) * b * g.basis, g.origin))


static func _ease_in(u: float) -> float:
	u = clampf(u, 0.0, 1.0)
	return u * u * (1.6 - 0.6 * u)


## 0, up fast after `from`, back to 0 `length` later.
static func _bump(from: float, length: float, t: float) -> float:
	var u := clampf((t - from) / length, 0.0, 1.0)
	return sin(PI * sqrt(u)) if u > 0.0 and u < 1.0 else 0.0
