extends Node
## Cain's boss kills. Picking CLEAN or BRUTAL on the finisher sheet plays one of that sort; then EAT comes up as before.
##   CLEAN:  snap  = his head from behind, one turn          hush  = a hand over his mouth, then laid down
##   BRUTAL: slam  = up by the throat, down, a fist through   heart = a fist in, his heart out, crushed
## Why (Dec 23, 2026, Duff's note through Torque): his kills need animations "in two registers, clean kills and
## brutal kills". Dec 24, on the film: "more than one animation for each kill choice", and "brutal should be bloody".
## The two of a sort take turns.
##
## Looks only: the arena books the finisher's rewards before this starts, so a skipped scene, a pause or a closed
## tab costs nothing. The arena is switched off while it plays, like under the pause menu, so no clock, queued strike
## or slot effect moves on, and only the drawn models go on stage: the bodies the rules know (and the save writes
## down) stay where they are. (GPT's review of caed868: it moved Cain for real, and watching cost game time.)
## Both bodies play a matched pair of clips (tools/bake_cain_kills.gd, library `kills/`) on one
## stage, off this node's own clock. A tap skips it. Bodies of other sizes are handled by _hold().
##   var k := KillScene.play(arena, "CLEAN"); await k.over

signal over

const LIB := "res://assets/anim/cain_kills.res"
const Realms = preload("res://scripts/realms.gd")
const Grip = preload("res://scripts/kill_grip.gd")
const Blood = preload("res://scripts/blood.gd")
const SORTS := {"CLEAN": ["snap", "hush"], "BRUTAL": ["slam", "heart"]}
# The stage: Cain at the origin facing +Z, the boss here. Shared with the bake.
const BOSS_AT := {"snap": Vector3(0, 0, 0.5), "hush": Vector3(0, 0, 0.4), "slam": Vector3(0, 0, 0.62), "heart": Vector3(0, 0, 0.7)}
const FACING := ["slam", "heart"]      # face to face; otherwise his back is to Cain
const LENGTH := {"snap": 3.1, "hush": 4.1, "slam": 3.7, "heart": 4.3}
const GRIP := 0.45                     # snap: both hands on his head
const SNAP := 1.45
const LOCK := 0.5                      # hush: the hand's on his mouth, he stops fighting, he's on the floor
const LIMP := 2.15
const LAID := 3.25
const GRAB := 0.28                     # slam: hand on his throat, then off the floor
const HELD := 0.9
const SLAM := 1.72
const FIST := 2.5
const STAB := 0.95                     # heart: the fist goes in, comes out with it, he hits the floor, it's crushed
const RIP := 1.85
const DROP := 2.75
const CRUSH := 3.35
## [when, power, bone it comes from, caption]: sound and shake; sparks for the big ones. The clean ones throw nothing.
const BEATS := {
	"snap": [[SNAP, 0.55, "neck_01", "[a neck snaps]"], [SNAP + 0.94, 0.15, "spine_03", ""]],
	"hush": [[LOCK, 0.2, "Head", "[a hand over {his} mouth]"], [LIMP, 0.1, "neck_01", "[{he} stops fighting]"], [LAID, 0.1, "spine_03", ""]],
	"slam": [[SLAM, 0.9, "spine_03", "[the floor cracks]"], [FIST, 1.0, "spine_03", "[a fist goes through]"]],
	"heart": [[STAB, 0.95, "spine_03", "[a fist goes in]"], [RIP, 0.9, "spine_03", "[{his} heart comes out]"], [DROP, 0.5, "spine_03", ""], [CRUSH, 0.7, "", "[it bursts]"]]}
const SLOW := {"snap": [SNAP - 0.03, 0.12, 0.3], "hush": [0.0, 0.0, 1.0], "slam": [FIST - 0.05, 0.16, 0.3], "heart": [RIP - 0.04, 0.16, 0.35]}   # from, for how long, how fast
const BLOW := {"snap": SNAP, "hush": LIMP, "slam": FIST, "heart": RIP}      # the camera pushes in until here
## Where the camera can stand, on the stage (tried in order, mirrored too), and what it looks at.
const CAMS := {"snap": [Vector3(1.75, 1.45, 3.0), Vector3(2.9, 1.5, 1.6), Vector3(2.7, 2.6, 2.4)],
	"hush": [Vector3(-1.5, 1.25, 2.9), Vector3(-2.4, 1.3, 2.1), Vector3(2.7, 2.6, 2.4)],
	"slam": [Vector3(3.1, 1.35, 1.7), Vector3(2.6, 1.5, 2.7), Vector3(2.7, 2.8, 2.4)],
	"heart": [Vector3(3.0, 1.5, 0.9), Vector3(2.9, 1.5, -0.6), Vector3(2.7, 2.8, 2.4)]}
const LOOK := {"snap": Vector3(0, 0.98, 0.4), "hush": Vector3(0, 0.85, 0.35), "slam": Vector3(0, 1.05, 0.55), "heart": Vector3(0, 1.12, 0.45)}
const FOV := 40.0
const SKIN := {"neck_01": 0.12, "Head": 0.2, "spine_03": 0.15, "upperarm_l": 0.1}      # wrist to the middle of the bone (m)
const CHEEK := 0.30                    # from the middle of his head to the middle of the boss's: beside it, not in it (m)
const HEART_UP := Vector3(0, 0.045, 0)      # it sits up out of his fist, on his skeleton
const NO_SKIP := 0.35                  # the tap that picked the finisher can't skip it too
const ROOM := {"snap": 2.3, "hush": 2.2, "slam": 1.7, "heart": 2.3}      # clear floor ahead of Cain (the boss ends up on it)

static var _last := {}

var arena: Node3D
var method := ""                       # what was picked
var kind := ""                         # which one of that sort plays
var blood: Blood                       # brutal only
var _soaked: ShaderMaterial
var _red: ShaderMaterial
var _heart: Node3D
var t := 0.0
var done := false
var cam: Camera3D
var beats_hit := 0
var _hero: CharacterBody3D
var _boss: CharacterBody3D
var _stage := Transform3D()
var _cam_at := Vector3.ZERO
var _real := 0.0
var _size := 1.0
var _drawn := {}                       # the boss's bones as they're drawn (world), after everything has shaped him
var _grip: Grip
var _boss_at := Vector3.ZERO           # where his model sits on his feet
var _cain_at := Vector3.ZERO            # and where Cain's stands (world)
var _ui: CanvasLayer
var _dropped := []                       # [what was in a hand, where in it]
var _hid := []
var _hero_was := []                    # where his model sits on the body the rules move
var _lamp_was := Vector3.ZERO
var _mode_was := Node.PROCESS_MODE_INHERIT
var _trauma := 0.0                     # the scene's own shake: the game's camera is switched off with the arena
var _brow := Vector3.ZERO              # Cain's head, on his skeleton, as drawn
var _elbow := Vector3.ZERO
var _wrist := Vector3.ZERO             # his right palm, on his skeleton, as drawn
var _things: Array[AABB] = []          # everything in the room that could stand in front of the camera


## The next one of its sort: never the same twice running. The first depends on how far the run is, not on chance,
## so the test bot's runs stay repeatable.
static func pick(arena_: Node, method_: String) -> String:
	var two: Array = SORTS[method_]
	var prof := arena_.get_node_or_null("/root/Profile")
	var first: int = (prof.data.voices as Array).size() % 2 if prof != null else 0
	_last[method_] = 1 - int(_last[method_]) if _last.has(method_) else first
	return two[_last[method_]]


static func play(arena_: Node3D, method_: String, kind_ := "") -> Node:
	var k: Node = (load("res://scripts/kill_scene.gd") as GDScript).new()
	k.name = "KillScene"
	k.arena = arena_
	k.method = method_
	k.kind = kind_ if kind_ != "" else pick(arena_, method_)
	arena_.add_child(k)
	return k


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_hero = arena.hero
	_boss = arena.dummy
	_size = _boss.model.scale.y
	_hero_was = [_hero.model.position, _hero.model.rotation.y]
	for n: Node3D in _bystanders():
		n.visible = false
		_hid.append(n)
	_set_stage()                             # asks the room's solids, so before the arena goes off
	_mode_was = arena.process_mode
	arena.process_mode = Node.PROCESS_MODE_DISABLED
	_seat(_hero, _stage)
	_seat(_boss, _stage * Transform3D(Basis(Vector3.UP, PI if kind in FACING else 0.0), BOSS_AT[kind]))
	_boss_at = _boss.model.position
	_cain_at = _hero.model.global_position
	var lamp: Node3D = _hero.get_node_or_null("HeroLight")
	if lamp != null:                         # his own light goes on stage with him
		_lamp_was = lamp.position
		lamp.global_position += _hero.model.global_position - _hero.global_position
	_boss.skeleton.skeleton_updated.connect(_see_boss)
	_hero.skeleton.skeleton_updated.connect(_see_hand)
	_grip = Grip.new()
	_grip.name = "KillGrip"
	if kind == "hush":
		_grip.lean = 0.06                    # or his hips bring his head back into the other one's
	_hero.skeleton.add_child(_grip)          # last in line, so after the painted body
	if arena.get("hero_body") != null:
		arena.hero_body.clip_hands = true
	_labels(false)
	cam = Camera3D.new()
	cam.fov = FOV
	add_child(cam)
	cam.make_current()
	_fox_waits(true)
	_drop(_hero, -0.9)
	_drop(_boss, 0.9)
	if method == "BRUTAL":
		blood = Blood.new()
		blood.process_mode = Node.PROCESS_MODE_ALWAYS
		arena.add_child(blood)
	_curtain()
	_pose(0.0)
	_frame(0.0)


## The drawn half of him goes on stage: no tree, no solvers. This node moves the clip.
func _seat(c: CharacterBody3D, at: Transform3D) -> void:
	if c.ragdoll != null:
		c.ragdoll.physical_bones_stop_simulation()
		c.ragdoll.active = false
	for m in [c.foot_ik, c.twist, c.pose_blend, c.low_reach, c.hook_reach, c.look]:
		if m != null:
			m.active = false
	c.tree.active = false
	c.model.global_position = at.origin + (c.model.global_position - c.global_position)
	c.model.rotation.y = at.basis.get_euler().y
	if not c.anim.has_animation_library("kills"):
		c.anim.add_animation_library("kills", load(LIB))
	c.anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	c.anim.active = true
	c.anim.play("kills/" + kind.capitalize() + ("Cain" if c == _hero else "Boss"), 0.0)


## These are done with bare hands: what either of them was holding lies on the floor beside the stage. (Dec 30, 2026:
## Ines's rapier stood up in front of the hand on her mouth.)
func _drop(c: CharacterBody3D, side: float) -> void:
	for att: BoneAttachment3D in c.skeleton.find_children("*", "BoneAttachment3D", false, false):
		if not att.bone_name in ["hand_l", "hand_r"]:
			continue
		for m: MeshInstance3D in att.find_children("*", "MeshInstance3D", false, false):
			_dropped.append([m, m.transform])
			var box := m.mesh.get_aabb()
			var long: int = box.size.max_axis_index()
			var flat := Basis(Vector3.UP, _stage.basis.get_euler().y + 0.5)      # its length along the floor
			if long == 1:
				flat = flat * Basis(Vector3.RIGHT, PI / 2.0)
			var on := _stage * Vector3(side, 0.05, -0.2)
			var size: Vector3 = m.global_basis.get_scale()
			m.top_level = true
			m.global_transform = Transform3D(flat.scaled_local(size), on) * Transform3D(Basis(), -box.get_center())


func _process(dt: float) -> void:
	if done:
		return
	_real += dt
	var slow: Array = SLOW[kind]
	t += dt * (float(slow[2]) if t >= slow[0] and t < slow[0] + slow[1] else 1.0)
	for i in range(beats_hit, BEATS[kind].size()):
		var b: Array = BEATS[kind][i]
		if t >= b[0]:
			beats_hit += 1
			_pose(b[0])                    # the pose of the blow itself, however late the frame: blood lands where it should
			_beat(b)
	_pose(minf(t, LENGTH[kind]))
	_trauma = maxf(0.0, _trauma - dt * 1.6)
	var room := arena.get_node_or_null("PaintedRoom")
	if room != null and room.has_method("see"):
		room.see([_hero.model, _boss.model])      # painted walls open in front of them, not of where they stood
	_frame(dt)
	if t >= LENGTH[kind]:
		finish()


## Ends it now, at the last pose. Safe to call at any time and more than once.
func skip() -> void:
	finish()


func finish() -> void:
	if done:
		return
	done = true
	if blood != null:                      # skipped or not, he lies in it
		for i in range(beats_hit, BEATS[kind].size()):
			_pose(BEATS[kind][i][0])
			_bleed(BEATS[kind][i][0], false)
		blood.settle()
		blood.process_mode = Node.PROCESS_MODE_INHERIT
		Blood.wash(_hero)
	if _heart != null:
		_heart.queue_free()
	_pose(LENGTH[kind])
	_boss.skeleton.skeleton_updated.disconnect(_see_boss)
	_hero.skeleton.skeleton_updated.disconnect(_see_hand)
	_grip.queue_free()
	if arena.get("hero_body") != null:
		arena.hero_body.clip_hands = false
	_hero.anim.stop(true)
	_boss.anim.pause()                     # he stays where he fell
	_boss.model.position.y = _boss_at.y
	for m in [_hero.foot_ik, _hero.twist, _hero.pose_blend, _hero.low_reach, _hero.hook_reach, _hero.look]:
		if m != null:
			m.active = true
	_hero.model.position = _hero_was[0]      # behind the cut back to the game's camera
	_hero.model.rotation.y = _hero_was[1]
	var lamp: Node3D = _hero.get_node_or_null("HeroLight")
	if lamp != null:
		lamp.position = _lamp_was
	_boss.set_physics_process(false)         # he lies where he was put
	_hero.pose_blend.reset()
	_hero.tree.active = true
	for n in _hid:
		if is_instance_valid(n):
			n.visible = true
	_labels(true)
	for d: Array in _dropped:              # back in the hand it was in
		if is_instance_valid(d[0]):
			d[0].top_level = false
			d[0].transform = d[1]
	_fox_waits(false)
	arena.process_mode = _mode_was
	arena.rig.cam.make_current()
	arena.rig.snap()
	over.emit()
	queue_free()


# ---------------------------------------------------------------- the bodies

func _pose(at: float) -> void:
	_boss.model.position = _boss_at
	_boss.anim.seek(at, true)
	_boss.skeleton.notification(Skeleton3D.NOTIFICATION_UPDATE_SKELETON)      # fills _drawn
	_hero.model.global_position = _cain_at
	_hero.anim.seek(at, true)
	_hold(at)
	_heads_apart(at)
	_hero.skeleton.notification(Skeleton3D.NOTIFICATION_UPDATE_SKELETON)
	if _soaked != null:
		_follow()
	if _heart != null and at < CRUSH:          # it hasn't noticed yet
		_heart.scale = Vector3.ONE * (1.0 + 0.1 * maxf(0.0, sin(at * 13.0)))


## The clips are made for two men of one size, and nobody here is exactly that: painted people have their own arms
## and shoulders, and Rook is a quarter bigger. Each hand keeps its place next to the bone the clip has it on, but
## the bone as drawn. While a boss hangs by the throat, the throat stays where Cain's arm can hold it and his feet hang
## lower instead; coming down, he lands that much nearer.
func _hold(at: float) -> void:
	var on := {}
	var shift := Vector3.ZERO
	match kind:
		"snap":
			var both := smoothstep(0.08, GRIP, at) * (1.0 - smoothstep(SNAP + 0.18, SNAP + 0.5, at))
			on = {"l": ["Head", both], "r": ["Head", both]}
		"hush":
			var arm := smoothstep(0.1, LOCK, at) * (1.0 - smoothstep(LIMP + 0.05, LIMP + 0.35, at))
			var down_with := smoothstep(LIMP + 0.2, LIMP + 0.45, at) * (1.0 - smoothstep(LAID, LAID + 0.3, at))
			on = {"l": ["Head", arm], "r": ["Head", arm]}
			if at > LIMP + 0.35:
				on = {"r": ["spine_03", down_with]}
			# A bigger man kneels lower, or Cain's behind a wall of jacket and can't reach his mouth.
			shift.y = -0.9 * (_size - 1.0) * (1.0 - smoothstep(LIMP + 0.3, LAID, at))
		"slam":
			var up := smoothstep(GRAB, HELD, at) * (1.0 - smoothstep(SLAM - 0.1, SLAM, at))
			var down := smoothstep(SLAM - 0.24, SLAM, at)
			shift = (_clip(_boss, "neck_01") - (_drawn["neck_01"] as Vector3)) * Vector3(down, up, down)
			on["r"] = ["neck_01", smoothstep(0.06, GRAB, at) * (1.0 - smoothstep(SLAM + 0.16, SLAM + 0.34, at))]
			if at > SLAM + 0.34:
				on["r"] = ["spine_03", smoothstep(FIST - 0.12, FIST, at) * (1.0 - smoothstep(FIST + 0.34, FIST + 0.62, at))]
			on["l"] = ["spine_03", smoothstep(SLAM + 0.05, SLAM + 0.3, at) * (1.0 - smoothstep(FIST + 0.3, FIST + 0.55, at))]
		"heart":
			on["l"] = ["upperarm_l", smoothstep(0.08, 0.32, at) * (1.0 - smoothstep(RIP - 0.02, RIP + 0.2, at))]
			on["r"] = ["spine_03", smoothstep(STAB - 0.1, STAB, at) * (1.0 - smoothstep(RIP - 0.12, RIP, at)), 0.05]
	_set_grip(on, shift)
	_boss.model.position += shift
	for b in _drawn:
		_drawn[b] += shift


## With the man pulled back against him, Cain's head has to be somewhere else: he stands off just far enough to have his
## cheek by the other's ear. (Jan 1, 2027: in HUSH every boss's head went inside Cain's, hair and all.)
func _heads_apart(at: float) -> void:
	if kind != "hush":
		return
	var room := CHEEK * lerpf(1.0, _size, 0.5)
	var side := 0.10 * smoothstep(0.1, LOCK, at) * (1.0 - smoothstep(LIMP + 0.1, LAID, at))
	var back := 0.0
	for i in 4:                            # his arms follow the man he's holding, and his shoulders follow his arms
		_hero.model.global_position = _cain_at + _stage.basis * Vector3(side, 0, -back)
		_hero.anim.seek(at, true)              # or the skeleton thinks nothing changed and his arms stay where they were
		_hero.skeleton.notification(Skeleton3D.NOTIFICATION_UPDATE_SKELETON)      # where his own head is drawn: fills _brow
		var off: Vector3 = _stage.basis.inverse() * (_hero.skeleton.global_transform * _brow - (_drawn["Head"] as Vector3))
		if off.length() > room - 0.01:
			break
		back += off.z + sqrt(maxf(0.0, room * room - off.x * off.x - off.y * off.y))
	_hero.anim.seek(at, true)


func _set_grip(on: Dictionary, shift: Vector3) -> void:
	_grip.holds = {}
	for s: String in on:
		# The clip says which side of the bone the hand comes from, this how close: a palm, or a fist, on the skin.
		var beside := (_clip(_hero, "hand_" + s) - _clip(_boss, on[s][0])).limit_length(float(on[s][2] if on[s].size() > 2 else SKIN[on[s][0]])) * _size
		_grip.holds[s] = [(_drawn[on[s][0]] as Vector3) + shift + beside, on[s][1]]


## Where the clip alone puts a bone, on a man of normal size: before any modifier, before any scale.
func _clip(c: CharacterBody3D, bone: String) -> Vector3:
	var sk: Skeleton3D = c.skeleton
	var foot: Vector3 = c.model.global_position
	return foot + (sk.global_transform * sk.get_bone_global_pose(sk.find_bone(bone)).origin - foot) / c.model.scale.y


func _see_boss() -> void:
	var sk: Skeleton3D = _boss.skeleton
	for b in ["neck_01", "Head", "spine_03", "upperarm_l"]:
		_drawn[b] = sk.global_transform * sk.get_bone_global_pose(sk.find_bone(b)).origin


# ---------------------------------------------------------------- the stage

## Cain stays close to where he is, turned so there's floor ahead for the boss and a clear line for the camera.
func _set_stage() -> void:
	var floor_y: float = _hero.global_position.y
	var near: Vector3 = _boss.skeleton.global_transform * _boss.skeleton.get_bone_global_pose(_boss.skeleton.find_bone("pelvis")).origin
	near.y = floor_y
	var spots: Array[Vector3] = [_hero.global_position, near, _hero.global_position.lerp(near, 0.5)]
	var to := near - _hero.global_position
	var first := atan2(to.x, to.z) if to.length() > 0.1 else float(_hero.heading)
	var fallback := Transform3D(Basis(Vector3.UP, first), _hero.global_position)
	var best := -1
	for p in spots:
		for i in 12:
			var turn := TAU / 12.0 * float((i + 1) / 2) * (1.0 if i % 2 == 0 else -1.0)
			var at := Transform3D(Basis(Vector3.UP, first + turn), p)
			if not _floor_free(at):
				continue
			var c := _find_cam(at)
			if c >= 0 and (best < 0 or c < best):
				best = c
				_stage = at
				_cam_at = _cam_spot(c)
			if best in [0, 1]:
				return
	if best < 0:                           # boxed in: play it anyway, from over his shoulder and high
		_stage = fallback
		_cam_at = Vector3(1.8, 3.4, -1.6)


func _floor_free(at: Transform3D) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.0, 1.1, float(ROOM[kind]) + 0.35)
	q.shape = box
	q.transform = at * Transform3D(Basis(), Vector3(0, 0.75, float(ROOM[kind]) / 2.0 - 0.1))
	q.collision_mask = 1
	q.exclude = _people()
	return arena.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


## Whoever is on stage or hidden for it. None of them is in the way. (Cain's own capsule used to be, always: no spot
## on open floor ever passed, and the kill went somewhere else.)
func _people() -> Array[RID]:
	var out: Array[RID] = [_hero.get_rid(), _boss.get_rid()]
	for n in _hid:
		if n is CollisionObject3D:
			out.append(n.get_rid())
	return out


## The first camera with nothing between it and either of them. Even = as listed, odd = its mirror image.
func _find_cam(at: Transform3D) -> int:
	for i in CAMS[kind].size() * 2:
		var clear := true
		for when in [0.0, float(LENGTH[kind])]:      # where it starts and where it ends up
			var eye := at * _eye(_cam_spot(i), LOOK[kind], when)
			var see := [LOOK[kind], Vector3(0, 1.55, 0.0)] if when == 0.0 \
				else [Vector3(0, 1.55, 0.0), Vector3(0, 0.15, 0.6), Vector3(0, 0.15, float(ROOM[kind]) - 0.2)]
			for p: Vector3 in see:
				clear = clear and not _hidden(at * p, eye + (eye - at * p).normalized() * 0.3)
		if clear:
			return i
	return -1


## Is something drawn between these two points? Not a physics ray: the altar's cloth and the candles have no body.
func _hidden(from: Vector3, to: Vector3) -> bool:
	if _things.is_empty():
		var people := [_hero, _boss, arena.get("fox")]
		var foes: Variant = arena.get("_foes")
		if foes is Array:
			people.append_array(foes.map(func(f): return f.actor))
		for m: MeshInstance3D in arena.find_children("*", "MeshInstance3D", true, false):
			var box := m.global_transform * m.get_aabb()
			if m.is_visible_in_tree() and box.end.y > _hero.global_position.y + 0.12 and not box.has_point(_hero.global_position + Vector3.UP) \
					and not people.any(func(p): return is_instance_valid(p) and p.is_ancestor_of(m)):
				_things.append(box)
	return _things.any(func(b: AABB): return b.intersects_segment(from, to))


func _cam_spot(i: int) -> Vector3:
	var c: Vector3 = CAMS[kind][i / 2] * (1.0 + 0.6 * maxf(0.0, _size - 1.0))      # a step back for a bigger man
	return c * Vector3(-1, 1, 1) if i % 2 == 1 else c


## The fox stands and looks round while his legs are switched off with the arena, instead of freezing mid-step.
func _fox_waits(on: bool) -> void:
	var fox: Variant = arena.get("fox")
	if fox == null or not is_instance_valid(fox) or fox.get("anim") == null:
		return
	if on:
		fox.anim.speed_scale = 1.0
		fox._play("Survey")
	fox.anim.process_mode = Node.PROCESS_MODE_ALWAYS if on else Node.PROCESS_MODE_INHERIT


## Nobody else is in the picture. The fox may stay.
func _bystanders() -> Array:
	var out := []
	var foes: Variant = arena.get("_foes")
	if foes is Array:
		for f in foes:
			if is_instance_valid(f.actor) and f.actor.visible:
				out.append(f.actor)
	return out


## VAULT, MIRROR and the like are for finding your way, not for this. (game.gd owns their `visible`.)
## What the captions call the boss: he or she.
func said(text: String) -> String:
	return Realms.said(arena.boss_short() if arena.has_method("boss_short") else "", text)


func _labels(on: bool) -> void:
	for l: Label3D in arena.find_children("*", "Label3D", true, false):
		l.layers = 1 if on else 0


# ---------------------------------------------------------------- camera, beats, screen

func _frame(dt: float) -> void:
	var look: Vector3 = LOOK[kind]
	if kind == "slam":                     # up with him, then down with him
		look.y += 0.28 * smoothstep(GRAB, HELD, t) * (1.0 - smoothstep(SLAM - 0.1, SLAM + 0.15, t)) - 0.35 * smoothstep(SLAM - 0.1, SLAM + 0.2, t) * (1.0 - smoothstep(FIST + 0.5, LENGTH[kind], t))
	elif kind == "heart":                  # both of them to the end: the one with the heart and the one without
		look += Vector3(0, -0.2, 0.3) * smoothstep(DROP - 0.6, DROP + 0.1, t)
	else:
		look += Vector3(0, -0.2, 0.25) * smoothstep(BLOW[kind] + 0.3, BLOW[kind] + 1.1, t)
	var eye := _eye(_cam_at, look, t)
	var s: float = _trauma * _trauma * 0.22
	cam.global_position = _stage * eye + Vector3(sin(_real * 71.0), sin(_real * 83.0 + 1.0), 0) * s
	cam.look_at(_stage * look, Vector3.UP)
	cam.rotate_object_local(Vector3.BACK, sin(_real * 67.0) * s * 0.15)


## A slow push in up to the blow, then back out and up, so the one standing and the one lying down are both in it.
func _eye(from: Vector3, look: Vector3, at: float) -> Vector3:
	var blow: float = BLOW[kind]
	var out := smoothstep(blow + 0.25, blow + 1.1, at)
	var eye := from.lerp(look, 0.12 * smoothstep(0.0, blow, at) - (0.32 if method == "CLEAN" else 0.2) * out)
	if method == "CLEAN":
		eye.y += 0.45 * out
	return eye


func _beat(b: Array) -> void:
	var feel: Node = get_node("/root/Feel")
	get_node("/root/Audio").sfx("hit_heavy" if b[1] >= 0.5 else "hit", 1.5 if method == "CLEAN" and b[1] >= 0.5 else 0.7 if b[0] == RIP or b[0] == CRUSH else 0.85)
	_trauma = clampf(_trauma + (0.2 + b[1] * 0.45) * feel.shake_scale, 0.0, 1.0)
	feel.buzz(int((18 + 30 * b[1]) * feel.buzz_scale))
	if blood != null:
		_bleed(b[0], true)
	if b[0] == SLAM and kind == "slam":
		_embers(_drawn[b[2]])
	if b[3] != "":
		get_node("/root/Subs").cue(said(b[3]))


## What each blow of a brutal kill spills. `flying` off = the scene was skipped: only what's left behind.
func _bleed(when: float, flying: bool) -> void:
	var up := Vector3.UP
	var ahead := _stage.basis.z                # from Cain to the boss
	var chest: Vector3 = _drawn["spine_03"]
	var under := Vector3(chest.x, _stage.origin.y, chest.z)
	match [kind, when]:
		["slam", SLAM]:
			if flying:
				blood.spray(_drawn["Head"], up - ahead * 0.2, 0.7)
			blood.splat(Vector3(_drawn["Head"].x, _stage.origin.y, _drawn["Head"].z), 0.9, 0.5)
		["slam", FIST]:
			if flying:
				blood.spray(chest, up - ahead * 0.5, 1.25)
				blood.spray(chest, up + ahead * 0.6, 1.0)
			_soak(0.30)
			blood.splat(under, 2.4, 1.5)
			blood.splat(under + ahead * 0.7 + _stage.basis.x * 0.5, 0.7, 0.3)
			blood.splat(under - ahead * 0.5 - _stage.basis.x * 0.7, 0.6, 0.35)
		["heart", STAB]:
			if flying:
				blood.spray(chest + ahead * 0.12, ahead + up * 0.25, 1.3)       # out of his back
				blood.spray(chest - ahead * 0.12, up * 0.5 - ahead, 0.6)
			_soak(0.22)
			blood.splat(under + ahead * 1.0, 1.0, 0.4)
		["heart", RIP]:
			if flying:
				blood.spray(chest - ahead * 0.1, up * 0.9 - ahead, 1.2)
				_show_heart()
			_soak(0.31)
			blood.splat(under - ahead * 0.35, 0.9, 0.5)
		["heart", DROP]:
			blood.splat(under, 2.1, 2.2)
		["heart", CRUSH]:
			var hand := _hand()
			if flying:
				blood.spray(hand, up * 0.4 + ahead * 0.3, 0.9)
				blood.spray(hand, -up, 0.7)
				_heart.scale = Vector3(1.25, 0.45, 1.25)
			blood.splat(Vector3(hand.x, _stage.origin.y, hand.z), 0.8, 0.5)


func _soak(reach: float) -> void:
	if _soaked == null:
		_soaked = blood.stain(_boss, _drawn["spine_03"], reach, 0.9)
		_soaked.set_shader_parameter("hole_size", 0.075 * _size)
		_red = blood.stain(_hero, _hand(), 0.15, 0.12)
		_red.set_shader_parameter("specks", 0.16)
	_soaked.set_shader_parameter("reach", reach * _size)
	_follow()


## The stains stay where the wound and the fist are: down his front from the hole, and from Cain's knuckles to his elbow.
func _follow() -> void:
	var chest: Vector3 = _drawn["spine_03"]
	var sk: Skeleton3D = _boss.skeleton
	var body := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("pelvis"))
	var front: Vector3 = (_boss.model.global_basis * Vector3.BACK).normalized()
	var spine: Vector3 = (chest - body.origin).normalized()
	front = (front - spine * front.dot(spine)).normalized() if absf(front.dot(spine)) < 0.8 else Vector3.UP
	_soaked.set_shader_parameter("hole", chest + front * 0.15 * _size)
	_soaked.set_shader_parameter("at", chest + front * 0.10 * _size)
	_soaked.set_shader_parameter("to", body.origin + front * 0.12 * _size)
	_red.set_shader_parameter("at", _hand())
	_red.set_shader_parameter("to", _hero.skeleton.global_transform * _elbow)


func _hand() -> Vector3:
	return _hero.skeleton.global_transform * _wrist


func _see_hand() -> void:
	var sk: Skeleton3D = _hero.skeleton
	_wrist = sk.get_bone_global_pose(sk.find_bone("hand_r")) * Vector3(0, 0.09, 0)      # the middle of the palm
	_brow = sk.get_bone_global_pose(sk.find_bone("Head")).origin
	_elbow = sk.get_bone_global_pose(sk.find_bone("lowerarm_r")).origin.lerp(_wrist, 0.35)
	if _heart != null:
		_heart.position = _wrist + HEART_UP


func _show_heart() -> void:
	_heart = Node3D.new()
	_hero.skeleton.add_child(_heart)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.34, 0.02, 0.03)
	m.roughness = 0.18
	for lump in [[Vector3.ZERO, Vector3(0.062, 0.082, 0.058)], [Vector3(0.026, 0.05, 0.0), Vector3(0.036, 0.04, 0.036)], [Vector3(-0.024, 0.058, 0.01), Vector3(0.03, 0.036, 0.03)], [Vector3(0.0, 0.09, 0.0), Vector3(0.014, 0.04, 0.014)]]:
		var mi := MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radius = 1.0
		ball.height = 2.0
		ball.radial_segments = 14
		ball.rings = 8
		mi.mesh = ball
		mi.material_override = m
		mi.position = lump[0]
		mi.scale = lump[1]
		_heart.add_child(mi)
	_heart.position = _wrist + HEART_UP


## The demon in him comes out as sparks that go up and hang there, not blood.
func _embers(at: Vector3) -> void:
	for slow in [false, true]:
		var p: CPUParticles3D = get_node("/root/Feel").burst(at, 1.0, arena)
		p.process_mode = Node.PROCESS_MODE_ALWAYS
		p.scale_amount_min = 0.12              # the camera is close: hand-sized sparks would be the size of his head
		p.scale_amount_max = 0.42
		if slow:
			p.lifetime = 0.95
			p.gravity = Vector3(0, 1.0, 0)
			p.initial_velocity_min = 0.4
			p.initial_velocity_max = 2.0


## Black bars, nothing else on screen, and a tap anywhere to skip.
func _curtain() -> void:
	_ui = CanvasLayer.new()
	_ui.layer = 5
	add_child(_ui)
	var all := Control.new()
	all.set_anchors_preset(Control.PRESET_FULL_RECT)
	all.mouse_filter = Control.MOUSE_FILTER_STOP
	all.gui_input.connect(func(e: InputEvent):
		if (e is InputEventMouseButton or e is InputEventScreenTouch) and e.pressed and _real > NO_SKIP:
			skip())
	_ui.add_child(all)
	for top in [true, false]:
		var bar := ColorRect.new()
		bar.color = Color.BLACK
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.anchor_right = 1.0
		bar.anchor_top = 0.0 if top else 0.91
		bar.anchor_bottom = 0.09 if top else 1.0
		all.add_child(bar)
