extends Node
## Cain's boss kills: CLEAN is a neck snap from behind, BRUTAL is up by the throat, down into the floor, and a
## fist through him. Picking one on the finisher sheet plays it; then EAT comes up as before.
## Why (Dec 23, 2026, Duff's note through Torque): his kills need animations "in two registers, clean kills and
## brutal kills". Before, the pick only showed a line of text.
##
## Looks only: the arena books the finisher's rewards before this starts, so a skipped scene, a pause or a closed
## tab costs nothing. Both bodies play a matched pair of clips (tools/bake_cain_kills.gd, library `kills/`) on one
## stage, off this node's own clock. A tap skips it. Bodies of other sizes are handled by _hold().
##   var k := KillScene.play(arena, "CLEAN"); await k.over

signal over

const LIB := "res://assets/anim/cain_kills.res"
const Grip = preload("res://scripts/kill_grip.gd")
# The stage: Cain at the origin facing +Z, the boss here. Shared with the bake.
const BOSS_AT := {"CLEAN": Vector3(0, 0, 0.5), "BRUTAL": Vector3(0, 0, 0.62)}
const LENGTH := {"CLEAN": 3.1, "BRUTAL": 3.7}
const GRIP := 0.45                     # clean: both hands on his head
const SNAP := 1.45
const GRAB := 0.28                     # brutal: hand on his throat, then off the floor
const HELD := 0.9
const SLAM := 1.72
const FIST := 2.5
## [when, power, bone it comes from, caption]: sound, shake, and sparks for the big ones. The clean one throws none.
const BEATS := {
	"CLEAN": [[SNAP, 0.55, "neck_01", "[a neck snaps]"], [SNAP + 0.94, 0.15, "spine_03", ""]],
	"BRUTAL": [[SLAM, 0.9, "spine_03", "[the floor cracks]"], [FIST, 1.0, "spine_03", "[a fist goes through]"]]}
const SLOW := {"CLEAN": [SNAP - 0.03, 0.12, 0.3], "BRUTAL": [FIST - 0.05, 0.16, 0.3]}   # from, for how long, how fast
## Where the camera can stand, on the stage (tried in order, mirrored too), and what it looks at.
const CAMS := {"CLEAN": [Vector3(1.75, 1.45, 3.0), Vector3(2.9, 1.5, 1.6), Vector3(2.7, 2.6, 2.4)],
	"BRUTAL": [Vector3(3.1, 1.35, 1.7), Vector3(2.6, 1.5, 2.7), Vector3(2.7, 2.8, 2.4)]}
const LOOK := {"CLEAN": Vector3(0, 0.98, 0.4), "BRUTAL": Vector3(0, 1.05, 0.55)}
const FOV := 40.0
const SKIN := {"neck_01": 0.12, "Head": 0.2, "spine_03": 0.15}      # wrist to the middle of the bone (m)
const NO_SKIP := 0.35                  # the tap that picked the finisher can't skip it too
const ROOM := {"CLEAN": 2.3, "BRUTAL": 1.7}      # clear floor ahead of Cain (the boss ends up lying on it)

var arena: Node3D
var method := ""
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
var _ui: CanvasLayer
var _hid := []
var _things: Array[AABB] = []          # everything in the room that could stand in front of the camera


static func play(arena_: Node3D, method_: String) -> Node:
	var k: Node = (load("res://scripts/kill_scene.gd") as GDScript).new()
	k.name = "KillScene"
	k.arena = arena_
	k.method = method_
	arena_.add_child(k)
	return k


func _ready() -> void:
	_hero = arena.hero
	_boss = arena.dummy
	_size = _boss.model.scale.y
	_boss_at = _boss.model.position
	_set_stage()
	_seat(_hero, _stage)
	_seat(_boss, _stage * Transform3D(Basis(Vector3.UP, PI if method == "BRUTAL" else 0.0), BOSS_AT[method]))
	_boss.skeleton.skeleton_updated.connect(_see_boss)
	_grip = Grip.new()
	_grip.name = "KillGrip"
	_hero.skeleton.add_child(_grip)          # last in line, so after the painted body
	if arena.get("hero_body") != null:
		arena.hero_body.clip_hands = true
	for n: Node3D in _bystanders():
		n.visible = false
		_hid.append(n)
	_labels(false)
	cam = Camera3D.new()
	cam.fov = FOV
	add_child(cam)
	cam.make_current()
	_curtain()
	_pose(0.0)
	_frame(0.0)


## Out of the game's hands: no tree, no solvers, no physics. This node moves the clip.
func _seat(c: CharacterBody3D, at: Transform3D) -> void:
	c.set_physics_process(false)
	c.velocity = Vector3.ZERO
	if c.ragdoll != null:
		c.ragdoll.physical_bones_stop_simulation()
		c.ragdoll.active = false
	for m in [c.foot_ik, c.twist, c.pose_blend, c.low_reach, c.look]:
		if m != null:
			m.active = false
	c.tree.active = false
	c.global_position = at.origin
	c.heading = at.basis.get_euler().y
	c.model.rotation.y = c.heading
	if not c.anim.has_animation_library("kills"):
		c.anim.add_animation_library("kills", load(LIB))
	c.anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	c.anim.active = true
	c.anim.play("kills/" + method.capitalize() + ("Cain" if c == _hero else "Boss"), 0.0)


func _process(dt: float) -> void:
	if done:
		return
	_real += dt
	var slow: Array = SLOW[method]
	t += dt * (float(slow[2]) if t >= slow[0] and t < slow[0] + slow[1] else 1.0)
	_pose(minf(t, LENGTH[method]))
	for i in range(beats_hit, BEATS[method].size()):
		var b: Array = BEATS[method][i]
		if t >= b[0]:
			beats_hit += 1
			_beat(b)
	_frame(dt)
	if t >= LENGTH[method]:
		finish()


## Ends it now, at the last pose. Safe to call at any time and more than once.
func skip() -> void:
	finish()


func finish() -> void:
	if done:
		return
	done = true
	beats_hit = BEATS[method].size()
	_pose(LENGTH[method])
	_boss.skeleton.skeleton_updated.disconnect(_see_boss)
	_grip.queue_free()
	if arena.get("hero_body") != null:
		arena.hero_body.clip_hands = false
	_hero.anim.stop(true)
	_boss.anim.pause()                     # he stays where he fell
	_boss.model.position.y = _boss_at.y
	for m in [_hero.foot_ik, _hero.twist, _hero.pose_blend, _hero.low_reach, _hero.look]:
		if m != null:
			m.active = true
	_hero.pose_blend.reset()
	_hero.tree.active = true
	_hero.set_physics_process(true)
	for n in _hid:
		if is_instance_valid(n):
			n.visible = true
	_labels(true)
	arena.rig.cam.make_current()
	arena.rig.snap()
	over.emit()
	queue_free()


# ---------------------------------------------------------------- the bodies

func _pose(at: float) -> void:
	_boss.model.position = _boss_at
	_boss.anim.seek(at, true)
	_boss.skeleton.notification(Skeleton3D.NOTIFICATION_UPDATE_SKELETON)      # fills _drawn
	_hero.anim.seek(at, true)
	_hold(at)
	_hero.skeleton.notification(Skeleton3D.NOTIFICATION_UPDATE_SKELETON)


## The clips are made for two men of one size, and nobody here is exactly that: painted people have their own arms
## and shoulders, and Rook is a quarter bigger. Each hand keeps its place next to the bone the clip has it on, but
## the bone as drawn. While a boss hangs by the throat, the throat stays where Cain's arm can hold it and his feet hang
## lower instead; coming down, he lands that much nearer.
func _hold(at: float) -> void:
	var on := {}
	if method == "BRUTAL":
		var up := smoothstep(GRAB, HELD, at) * (1.0 - smoothstep(SLAM - 0.1, SLAM, at))
		var down := smoothstep(SLAM - 0.24, SLAM, at)
		var shift := (_clip(_boss, "neck_01") - (_drawn["neck_01"] as Vector3)) * Vector3(down, up, down)
		on["r"] = ["neck_01", smoothstep(0.06, GRAB, at) * (1.0 - smoothstep(SLAM + 0.16, SLAM + 0.34, at))]
		if at > SLAM + 0.34:
			on["r"] = ["spine_03", smoothstep(FIST - 0.12, FIST, at) * (1.0 - smoothstep(FIST + 0.34, FIST + 0.62, at))]
		on["l"] = ["spine_03", smoothstep(SLAM + 0.05, SLAM + 0.3, at) * (1.0 - smoothstep(FIST + 0.3, FIST + 0.55, at))]
		_set_grip(on, shift)
		_boss.model.position += shift
		for b in _drawn:
			_drawn[b] += shift
	else:
		var both := smoothstep(0.08, GRIP, at) * (1.0 - smoothstep(SNAP + 0.18, SNAP + 0.5, at))
		_set_grip({"l": ["Head", both], "r": ["Head", both]}, Vector3.ZERO)


func _set_grip(on: Dictionary, shift: Vector3) -> void:
	_grip.holds = {}
	for s: String in on:
		# The clip says which side of the bone the hand comes from, this how close: a palm, or a fist, on the skin.
		var beside := (_clip(_hero, "hand_" + s) - _clip(_boss, on[s][0])).limit_length(float(SKIN[on[s][0]])) * _size
		_grip.holds[s] = [(_drawn[on[s][0]] as Vector3) + shift + beside, on[s][1]]


## Where the clip alone puts a bone, on a man of normal size: before any modifier, before any scale.
func _clip(c: CharacterBody3D, bone: String) -> Vector3:
	var sk: Skeleton3D = c.skeleton
	var foot: Vector3 = c.global_position + c.model.position
	return foot + (sk.global_transform * sk.get_bone_global_pose(sk.find_bone(bone)).origin - foot) / c.model.scale.y


func _see_boss() -> void:
	var sk: Skeleton3D = _boss.skeleton
	for b in ["neck_01", "Head", "spine_03"]:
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
	box.size = Vector3(1.0, 1.1, float(ROOM[method]) + 0.35)
	q.shape = box
	q.transform = at * Transform3D(Basis(), Vector3(0, 0.75, float(ROOM[method]) / 2.0 - 0.1))
	q.collision_mask = 1
	return arena.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


## The first camera with nothing between it and either of them. Even = as listed, odd = its mirror image.
func _find_cam(at: Transform3D) -> int:
	for i in CAMS[method].size() * 2:
		var clear := true
		for when in [0.0, float(LENGTH[method])]:      # where it starts and where it ends up
			var eye := at * _eye(_cam_spot(i), LOOK[method], when)
			var see := [LOOK[method], Vector3(0, 1.55, 0.0)] if when == 0.0 \
				else [Vector3(0, 1.55, 0.0), Vector3(0, 0.15, 0.6), Vector3(0, 0.15, float(ROOM[method]) - 0.2)]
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
	var c: Vector3 = CAMS[method][i / 2]
	return c * Vector3(-1, 1, 1) if i % 2 == 1 else c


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
func _labels(on: bool) -> void:
	for l: Label3D in arena.find_children("*", "Label3D", true, false):
		l.layers = 1 if on else 0


# ---------------------------------------------------------------- camera, beats, screen

func _frame(dt: float) -> void:
	var look: Vector3 = LOOK[method]
	if method == "BRUTAL":                 # up with him, then down with him
		look.y += 0.28 * smoothstep(GRAB, HELD, t) * (1.0 - smoothstep(SLAM - 0.1, SLAM + 0.15, t)) - 0.35 * smoothstep(SLAM - 0.1, SLAM + 0.2, t) * (1.0 - smoothstep(FIST + 0.5, LENGTH[method], t))
	else:
		look += Vector3(0, -0.2, 0.25) * smoothstep(SNAP + 0.3, SNAP + 1.1, t)
	var eye := _eye(_cam_at, look, t)
	var rig: Node3D = arena.rig
	var s: float = rig.trauma * rig.trauma * 0.22
	cam.global_position = _stage * eye + Vector3(sin(_real * 71.0), sin(_real * 83.0 + 1.0), 0) * s
	cam.look_at(_stage * look, Vector3.UP)
	cam.rotate_object_local(Vector3.BACK, sin(_real * 67.0) * s * 0.15)


## A slow push in up to the blow, then back out and up, so the one standing and the one lying down are both in it.
func _eye(from: Vector3, look: Vector3, at: float) -> Vector3:
	var blow: float = SNAP if method == "CLEAN" else FIST
	var out := smoothstep(blow + 0.25, blow + 1.1, at)
	var eye := from.lerp(look, 0.12 * smoothstep(0.0, blow, at) - (0.32 if method == "CLEAN" else 0.2) * out)
	if method == "CLEAN":
		eye.y += 0.45 * out
	return eye


func _beat(b: Array) -> void:
	var at: Vector3 = _boss.skeleton.global_transform * _boss.skeleton.get_bone_global_pose(_boss.skeleton.find_bone(b[2])).origin
	var feel: Node = get_node("/root/Feel")
	get_node("/root/Audio").sfx("hit_heavy" if b[1] >= 0.5 else "hit", 1.5 if method == "CLEAN" and b[1] >= 0.5 else 0.85)
	arena.rig.add_trauma((0.2 + b[1] * 0.45) * feel.shake_scale)
	feel.buzz(int((18 + 30 * b[1]) * feel.buzz_scale))
	if b[1] >= 0.8:
		_embers(at)
	if b[3] != "":
		get_node("/root/Subs").cue(b[3])


## The demon in him comes out as sparks that go up and hang there, not blood.
func _embers(at: Vector3) -> void:
	for slow in [false, true]:
		var p: CPUParticles3D = get_node("/root/Feel").burst(at, 1.0, arena)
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
