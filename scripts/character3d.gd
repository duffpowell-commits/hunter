extends CharacterBody3D
## A real-time 3D character using the full range of movement the engine supports (the house
## standard, docs/MOVEMENT_3D.md). Real skeleton, real clips, physics; nothing faked with stills.
##
##   var c := Character3D.new(); c.model_path = "res://assets/models/<id>.glb"; add_child(c)
##   c.move_input = Vector2(x, y)      # stick, any direction; length = how fast (walk -> sprint)
##   c.aim_at(target)                  # strafe: chest faces the target, legs walk any way (8-way)
##   c.jump()                          # jump / climb a ledge / vault a low wall (context)
##   c.set_crouch(true)                # crouch walk
##   c.act("punch", 0.12)              # punch, cross, hook, dodge... (see ACTIONS); the fist is out in 0.12 s
##   c.hit(from_pos, power)            # hit reaction: flinch, or knockback when power >= 0.5
##   c.die(impulse) / c.revive()       # physics ragdoll (or the death clip on low graphics)
## Systems a game switches on or off: can_climb, can_vault, can_swim, use_foot_ik, use_ragdoll,
## use_look_at. Models must use the shared humanoid skeleton (UE5 mannequin bone names, the
## Quaternius UAL rig) or be retargeted to it in Godot's import dock (docs/MOVEMENT_3D.md).

signal landed
signal climbed
signal hit_taken(power: float)
signal died

const MODEL_DEFAULT := "res://assets/models/ual1_standard.glb"
## Extra clip libraries on the same skeleton: a .glb (its clips) or a baked AnimationLibrary.
## `kaykit/` = KayKit Character Animations retargeted onto this rig by tools/retarget_kaykit.gd
## (Dec 17, 2026 animation pass: block, kick, directional dodges, sneak, spellcast).
const EXTRA_CLIPS := {"ual2": "res://assets/models/ual2_standard.glb",
	"kaykit": "res://assets/anim/kaykit_ual.res", "cain": "res://assets/anim/cain_moves.res",
	"touch": "res://assets/anim/contact.res"}
const TOON = preload("res://shaders/toon.gdshader")
const OUTLINE = preload("res://shaders/outline.gdshader")
const FootIK = preload("res://scripts/foot_ik.gd")
const AimTwist = preload("res://scripts/aim_twist.gd")
const Ragdoll = preload("res://scripts/ragdoll.gd")
const PoseBlend = preload("res://scripts/pose_blend.gd")
const LowReach = preload("res://scripts/low_reach.gd")
const Touch = preload("res://scripts/touch.gd")
const Flinch = preload("res://scripts/flinch.gd")

## Locomotion by ground speed (m/s). Same names in every UAL model.
const LOCO := [["Idle", 0.0], ["Walk", 1.6], ["Jog_Fwd", 3.6], ["Sprint", 6.0]]
const CROUCH := [["Crouch_Idle", 0.0], ["Crouch_Fwd", 1.6]]
const SWIM := [["Swim_Idle", 0.0], ["Swim_Fwd", 2.5]]
## One-shot actions over any mode: name -> clip.
const ACTIONS := {
	"punch": "Punch_Jab", "cross": "Punch_Cross", "hook": "cain/Hook", "dodge": "Roll",
	"slide": "ual2/Slide_Start", "hit_chest": "Hit_Chest", "hit_head": "Hit_Head",
	"knockback": "cain/Knockdown", "getup": "cain/GetUp",
}
## Things that happen to you, not moves you make: they show over whatever you were doing.
const REACTIONS := ["knockback", "getup", "hit_chest", "hit_head"]
## How long an action counts as "acting" when that isn't its clip's length. The rules (hit window,
## stun, the roll's travel) were tuned on these, so a longer or trimmed clip changes only the look.
const RULE_TIME := {"hook": 0.4667, "getup": 0.0, "dodge": 1.4833, "let_it_out": 0.0}
## Looks-only clips: walking off (faster than GET_UP_MOVE) ends them, and any other move replaces them.
const SHOWN_ONLY := ["getup", "let_it_out"]
## Seconds into a clip when the blow is fully out. act(what, hit_in) starts the clip late and plays
## its wind-up faster or slower so that moment falls exactly when the rules land the hit.
## Why (Dec 22, 2026, Duff's combat film): hits landed up to 0.2 s before the fist got there.
const CONTACT := {
	"Punch_Jab": 0.2, "Punch_Cross": 0.3, "cain/Hook": 0.31, "Sword_Attack": 0.46, "cain/Kick": 0.43,
	"ual2/Shield_Dash": 0.17, "ual2/Sword_Regular_Combo": 0.25, "ual2/OverhandThrow": 0.4,
	"ual2/Sword_Regular_A": 0.25, "ual2/Sword_Regular_B": 0.25, "ual2/Sword_Regular_C": 0.25,
	"ual2/Zombie_Scratch": 0.62, "cain/LowJab": 0.2, "cain/LowCross": 0.2, "cain/LowHook": 0.3,
}
## The same strike at someone on the floor: [clip, hand]. Same action, same clock, same hit; it only looks
## different. Before, his fist went over a floored enemy at head height (Vig's play of build 146).
const LOW := {"Punch_Jab": ["cain/LowJab", "l"], "Punch_Cross": ["cain/LowCross", "r"], "cain/Hook": ["cain/LowHook", "r"]}
const CONTACT_NOW := 0.0001             # a wind-up this short is a clip that starts at its contact pose (s)
const FLOORED := [0.17, 1.25]           # seconds into a knockback between which he's down (get-up included)
const WIND_UP := [0.6, 1.9]             # slowest and fastest a wind-up may play
const LEAD := 0.4                       # an enemy's swing starts this long before its hit (s)
const ROLL_SHOWN := 0.95                # the roll clip hands over to running once he's on his feet (s)
const GET_UP_MOVE := 0.3                # speed (m/s) at which walking off replaces the get-up
## Actions whose clip carries the body (root motion), and how much of it to use.
const ROOT_MOTION := {"knockback": 0.5, "slide": 0.6}
## The body on screen may stand this far from the one the rules move, toward or away from whoever he's fighting.
const STEP_IN := 1.15                   # most he steps in to land a blow (m)
const STEP_OFF := 0.45                  # most he's held off someone he'd be standing inside of (m)
const STEP_BACK := 1.5                  # how fast he comes back to his own spot afterwards (m/s)
const FLASH := 0.55                     # how white a hit turns him: enough to see, not so much that he's a cut-out
const DEATH := "Death01"
const MODES := ["ground", "crouch", "air", "swim", "climb"]
const BUFFER := 0.15                    # a press this early still counts (s)
const COYOTE := 0.12                    # a jump this late off an edge still counts (s)
## Live sliders in DEV MENU -> TUNE (scripts/tune_panel.gd).
const TUNE := {"max_speed": [1.0, 12.0], "accel": [4.0, 40.0], "air_control": [0.0, 1.0],
	"turn_speed": [2.0, 30.0], "jump_speed": [2.0, 10.0], "gravity": [5.0, 30.0], "crouch_speed": [0.5, 4.0],
	"move_blend": [0.0, 0.4]}

@export var model_path := MODEL_DEFAULT
@export var max_speed := 6.0
@export var crouch_speed := 1.8
@export var swim_speed := 2.5
@export var accel := 18.0
@export var air_control := 0.35
@export var turn_speed := 10.0          # radians/s the legs turn toward where they walk
@export var jump_speed := 5.2
@export var gravity := 14.0
@export var move_blend := 0.09          # seconds one move takes to run into the next (looks only)
@export var tint := Color(1, 1, 1)      # multiplies the model colours (recolour one model per character)
@export var rim := 0.0                  # rim light strength (hero glow); 0 = none
@export var outline_px := 3.0
@export var can_climb := true           # ledges 0.4 - 2.0 m up, on jump()
@export var can_vault := true           # thin walls 0.4 - 1.1 m, on jump()
@export var can_swim := true            # Area3D water in group "water", meta "surface" = y
@export var use_foot_ik := true
@export var use_ragdoll := true
@export var use_look_at := true
@export var hero_light := false         # a soft key light that only lights characters: always readable

var move_input := Vector2.ZERO          # x = right, y = toward the camera is +; like a stick
var aim_target: Node3D = null           # set = strafe mode (chest faces it, 8-way legs)
var look_target: Node3D = null          # head turns to it (defaults to aim_target)
var mode := "ground"
## Extra one-shot actions a game adds before add_child(): {"heavy": "Sword_Attack"} (clip names as in
## ACTIONS). Why (Hunter M1, Nov 21): Hunter needs heavy, specials and weapon swings from the same
## CC0 clip library without editing ACTIONS for every game.
var extra_actions := {}
var extra_clips := {}                   # more clip libraries for this one character, like EXTRA_CLIPS
var actions := {}                       # ACTIONS + extra_actions, built in _ready
var dead := false
var crouching := false
var model: Node3D
var skeleton: Skeleton3D
var anim: AnimationPlayer
var tree: AnimationTree
var foot_ik: FootIK
var twist: AimTwist
var look: LookAtModifier3D
var ragdoll: PhysicalBoneSimulator3D
var heading := 0.0                      # where the legs/hips face (radians, Y axis)
var turned := 0.0                       # total turning done (tests read this)
var backpedal := false
var turning_in_place := false
var air_phase := "fall"
var time_scale := 1.0                   # hit-stop sets 0 for a few frames
## Hit-stops so far and the last one's length. Why (Hunter M1, Nov 21): a 60 ms freeze is shorter
## than one frame on a slow CI box, so tests count freezes instead of catching one mid-frame.
var stops := 0
var last_stop := 0.0
var last_ledge := {}                    # what jump() found last (tests read this)
var _col: CollisionShape3D
var _cap: CapsuleShape3D
var _mats: Array[ShaderMaterial] = []
var _coyote := COYOTE                    # a new body hasn't touched the floor yet: not a fall (arms out on CONTINUE)
var _stop_t := 0.0
var _flash := 0.0
var _climb := {}
var _buffer := {}                       # action -> seconds it stays queued
var hold_turn := false                  # keep it turned for now (a big moment is still showing)
var shown_turn := 0.0                   # looks only: how far the body on screen is turned off heading
var dash_velocity := Vector3.ZERO       # a short scripted dash (Hunter's free-flow lunge, Nov 26)
var dash_t := 0.0                       # seconds of dash left; it wins over the stick and root motion
var guard := false                      # true = fists up when standing still (the arena sets it in a fight)
var pose_blend: PoseBlend
var low_reach: LowReach
## The hook at a man on his feet: from close in, the clip swings wide of him (a hand and a half past Rook when the
## damage counted). The same pull as a low strike, on the arm alone. Looks only (Codex on 827719a, Dec 29 2026).
var hook_reach: LowReach
const HOOK := ["cain/Hook", "r"]
var touch: Touch                        # brings the fist (or whatever it is) onto him; standing strikes and grabs
var flinch: Flinch
var strike := {}                        # how the next or present swing looks and where it lands (scripts/strikes.gd)
var shown_clip := ""                    # the clip the last move showed
var shown_shift := Vector3.ZERO         # looks only: how far the body on screen stands from global_position
var run_shown := 0.0                    # looks only: he runs at least this fast, whatever moves him (a charge)
var hang := false                       # true = a swing stays at its moment of contact (a charge with the blade out)
var gives := 1.0                        # how far a blow moves this body (data/strikes.json)
var held: Node = null                   # the grab that has him (scripts/clinch.gd)
var drawn := {}                         # bone -> where it was drawn last (world), after everything has shaped him
var _seen_ids := PackedInt32Array()
var _off := {}                          # who to stand off from, how far, and when by: stand_off()
var _shift_v := 0.0
var _blow := {}                         # the last blow he took, for the ragdoll to carry on
const SEEN := ["pelvis", "spine_01", "spine_03", "neck_01", "Head", "calf_l", "calf_r", "thigh_l", "thigh_r", "hand_l", "hand_r"]
var _low := ""                          # the action playing as its kneeling twin ("" = none)
var _swapped := false                   # this swing changed between high and low on the way (re_aim)
var _down_t := -1.0                    # seconds since he was thrown off his feet; -1 = standing
var _acting := {}                       # action -> seconds it still counts (RULE_TIME or its clip's length)
var _swing := {}                        # {"what", "t", "contact"} while a timed wind-up plays
var _led := ""                          # an enemy swing already started by lead_in()
var _blend_req := 0.0
var _guard_w := 0.0
var _dashing := false
var steps := {}                         # surface -> footsteps heard (tests read this)
var _foot_up := [false, false]


func _ready() -> void:
	add_to_group("characters")
	actions = ACTIONS.duplicate()
	actions.merge(extra_actions, true)
	_col = CollisionShape3D.new()
	_cap = CapsuleShape3D.new()
	_cap.radius = 0.3
	_cap.height = 1.8
	_col.shape = _cap
	_col.position.y = 0.9
	add_child(_col)
	floor_snap_length = 0.35
	floor_max_angle = deg_to_rad(46)
	add_to_group("tunable")
	var dm := get_node_or_null("/root/DebugMenu")
	if dm != null:
		dm.apply_tune(self)
	model = (load(model_path) as PackedScene).instantiate()
	add_child(model)
	anim = model.find_children("*", "AnimationPlayer", true, false)[0]
	skeleton = model.find_children("*", "Skeleton3D", true, false)[0]
	bind_skins(model, skeleton)
	var libs := EXTRA_CLIPS.merged(extra_clips)
	for lib in libs:
		if anim.has_animation_library(lib):
			continue
		var res: Resource = load(libs[lib])
		if res is AnimationLibrary:
			anim.add_animation_library(lib, res)
			continue
		var src: Node = (res as PackedScene).instantiate()
		var ap: AnimationPlayer = src.find_children("*", "AnimationPlayer", true, false)[0]
		anim.add_animation_library(lib, ap.get_animation_library(""))
		src.free()
	_mats = apply_toon(model, tint, rim, outline_px)
	_build_tree()
	_build_modifiers()
	if hero_light:
		# Readability standard: the hero never goes black-on-black. This light only touches
		# characters (visual layer 2), so the world's mood stays as lit.
		for m in model.find_children("*", "MeshInstance3D", true, false):
			(m as MeshInstance3D).layers = 1 | 2
		var key := OmniLight3D.new()
		key.name = "HeroLight"
		key.position = Vector3(0.6, 2.4, 1.6)
		key.omni_range = 4.0
		key.light_energy = 0.9
		key.light_color = Color(1.0, 0.93, 0.82)
		key.light_cull_mask = 2
		key.shadow_enabled = false
		add_child(key)


## Swap every material on a model for toon + outline, keeping its colours/textures.
## Every skinned body mesh must follow the skeleton. An import cache left over from an older engine
## can drop that link (Godot 4.5 -> 4.6 did): the character then renders in a T-pose while its
## animation runs fine underneath. Re-link it and say so. Returns how many meshes were fixed.
static func bind_skins(root: Node, sk: Skeleton3D) -> int:
	var fixed := 0
	for m in root.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.skin == null or mi.get_node_or_null(mi.skeleton) is Skeleton3D:
			continue
		mi.skeleton = mi.get_path_to(sk)
		fixed += 1
	if fixed > 0:
		push_warning("Character3D: re-linked %d mesh(es) to the skeleton (stale import? delete .godot/imported)" % fixed)
	return fixed


static func apply_toon(root: Node, tint_c: Color = Color.WHITE, rim_s: float = 0.0, outline: float = 3.0) -> Array[ShaderMaterial]:
	var out: Array[ShaderMaterial] = []
	for m in root.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var src := mi.get_active_material(i)
			var t := ShaderMaterial.new()
			t.shader = TOON
			if src is BaseMaterial3D:
				t.set_shader_parameter("albedo", (src as BaseMaterial3D).albedo_color * tint_c)
				if (src as BaseMaterial3D).albedo_texture != null:
					t.set_shader_parameter("albedo_tex", (src as BaseMaterial3D).albedo_texture)
			else:
				t.set_shader_parameter("albedo", tint_c)
			t.set_shader_parameter("rim_strength", rim_s)
			if outline > 0.0:
				var o := ShaderMaterial.new()
				o.shader = OUTLINE
				o.set_shader_parameter("width_px", outline)
				t.next_pass = o
			mi.set_surface_override_material(i, t)
			out.append(t)
	return out


# ---------------------------------------------------------------- animation tree

func _clip(clip_name: String) -> AnimationNodeAnimation:
	var a := AnimationNodeAnimation.new()
	a.animation = clip_name
	return a


func _space(points: Array, top: float) -> AnimationNodeBlendSpace1D:
	var s := AnimationNodeBlendSpace1D.new()
	s.min_space = 0.0
	s.max_space = top
	for p in points:
		s.add_blend_point(_clip(p[0]), p[1], -1, str(s.get_blend_point_count()))
	return s


func _build_tree() -> void:
	tree = AnimationTree.new()
	tree.name = "AnimationTree"
	model.add_child(tree)
	tree.anim_player = tree.get_path_to(anim)
	tree.root_motion_track = NodePath("Armature/Skeleton3D:root")
	tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var bt := AnimationNodeBlendTree.new()
	# Ground: speed blend, played backwards when backpedalling (hips face the aim, body moves back).
	bt.add_node("loco", _space(LOCO, max_speed), Vector2(0, 0))
	bt.add_node("loco_dir", AnimationNodeTimeScale.new(), Vector2(150, 0))
	bt.connect_node("loco_dir", 0, "loco")
	bt.add_node("crouch", _space(CROUCH, crouch_speed), Vector2(0, 150))
	bt.add_node("swim", _space(SWIM, swim_speed), Vector2(0, 300))
	# Air: take-off, falling loop, landing.
	var air := AnimationNodeTransition.new()
	for n in ["start", "fall", "land"]:
		air.add_input(n)
	air.xfade_time = 0.12
	bt.add_node("air", air, Vector2(150, 450))
	var start := _clip("Jump_Start")
	start.use_custom_timeline = true
	start.start_offset = 0.55          # skip the long crouch: the jump already left the ground
	start.timeline_length = 0.6
	start.loop_mode = Animation.LOOP_NONE
	bt.add_node("air_start", start, Vector2(0, 450))
	bt.add_node("air_fall", _clip("Jump"), Vector2(0, 520))
	bt.add_node("air_land", _clip("Jump_Land"), Vector2(0, 590))
	bt.connect_node("air", 0, "air_start")
	bt.connect_node("air", 1, "air_fall")
	bt.connect_node("air", 2, "air_land")
	bt.add_node("climb", _clip("ual2/ClimbUp_1m"), Vector2(0, 660))
	bt.add_node("climb_speed", AnimationNodeTimeScale.new(), Vector2(150, 660))
	bt.connect_node("climb_speed", 0, "climb")
	var modes := AnimationNodeTransition.new()
	for m in MODES:
		modes.add_input(m)
	modes.xfade_time = 0.18
	bt.add_node("mode", modes, Vector2(350, 200))
	# Standing in a fight: fists up. Lunging: one long leap, both feet off the floor.
	bt.add_node("guard_clip", _clip("cain/Guard"), Vector2(150, -150))
	bt.add_node("stance", AnimationNodeBlend2.new(), Vector2(250, -100))
	bt.connect_node("stance", 0, "loco_dir")
	bt.connect_node("stance", 1, "guard_clip")
	bt.add_node("dash_clip", _clip("cain/Dash"), Vector2(250, -250))
	bt.add_node("dash", AnimationNodeBlend2.new(), Vector2(320, -100))
	bt.connect_node("dash", 0, "stance")
	bt.connect_node("dash", 1, "dash_clip")
	bt.connect_node("mode", 0, "dash")
	bt.connect_node("mode", 1, "crouch")
	bt.connect_node("mode", 2, "air")
	bt.connect_node("mode", 3, "swim")
	bt.connect_node("mode", 4, "climb_speed")
	var prev := "mode"
	var x := 550
	# Moves first, reactions on top. Only one move plays at a time (_fire stops the others) and
	# PoseBlend joins them, so a shot starts at full strength: no fade-in to weaken the blow.
	var order := actions.keys().filter(func(a): return not a in REACTIONS)
	order.append_array(REACTIONS.filter(func(a): return actions.has(a)))
	for act_name in order:
		var shot := AnimationNodeOneShot.new()
		shot.fadein_time = 0.0
		shot.fadeout_time = 0.2
		var clip := _clip(actions[act_name])
		if anim.has_animation(clip.animation):
			clip.use_custom_timeline = true
			clip.stretch_time_scale = false        # a shorter window trims the clip, it doesn't speed it up
			clip.timeline_length = anim.get_animation(clip.animation).length
			if act_name == "dodge":
				clip.timeline_length = minf(clip.timeline_length, ROLL_SHOWN)
				shot.fadeout_time = 0.2
			elif act_name == "knockback":
				shot.fadeout_time = 0.0            # he's still on the floor: getup takes over
			elif ROOT_MOTION.has(act_name):
				shot.fadein_time = 0.08            # these fades scale the clip's travel too: keep them
				shot.fadeout_time = 0.15
		bt.add_node("clip_" + act_name, clip, Vector2(x, 200))
		bt.add_node("rate_" + act_name, AnimationNodeTimeScale.new(), Vector2(x, 100))
		bt.connect_node("rate_" + act_name, 0, "clip_" + act_name)
		bt.add_node("shot_" + act_name, shot, Vector2(x, 0))
		bt.connect_node("shot_" + act_name, 0, prev)
		bt.connect_node("shot_" + act_name, 1, "rate_" + act_name)
		prev = "shot_" + act_name
		x += 200
	var alive := AnimationNodeTransition.new()
	alive.add_input("alive")
	alive.add_input("dead")
	alive.xfade_time = 0.15
	bt.add_node("death", _clip(DEATH), Vector2(x, 200))
	bt.add_node("state", alive, Vector2(x + 200, 0))
	bt.connect_node("state", 0, prev)
	bt.connect_node("state", 1, "death")
	bt.connect_node("output", 0, "state")
	tree.tree_root = bt
	tree.active = true
	# A Transition starts with no state: pick one for each, or nothing plays.
	tree.set("parameters/state/transition_request", "alive")
	tree.set("parameters/mode/transition_request", "ground")
	tree.set("parameters/air/transition_request", "fall")
	# A pose before the first frame is drawn, not the rest pose (arms out). The bones alone aren't enough: the mesh
	# only follows them at the skeleton's next update, which comes after that frame (Vig, build 155).
	tree.advance(0.0)
	skeleton.notification(Skeleton3D.NOTIFICATION_UPDATE_SKELETON)


func _build_modifiers() -> void:
	pose_blend = PoseBlend.new()
	pose_blend.name = "PoseBlend"
	skeleton.add_child(pose_blend)
	skeleton.move_child(pose_blend, 0)     # before aim, look and feet
	twist = AimTwist.new()
	twist.name = "AimTwist"
	skeleton.add_child(twist)
	if use_look_at:
		look = LookAtModifier3D.new()
		look.name = "LookAt"
		look.bone_name = "Head"
		look.forward_axis = SkeletonModifier3D.BONE_AXIS_PLUS_Z
		look.primary_rotation_axis = Vector3.AXIS_Y
		look.use_angle_limitation = true
		look.symmetry_limitation = true
		look.primary_limit_angle = deg_to_rad(140)
		look.secondary_limit_angle = deg_to_rad(80)
		look.duration = 0.25
		look.influence = 0.0
		skeleton.add_child(look)
	low_reach = LowReach.new()
	low_reach.name = "LowReach"
	skeleton.add_child(low_reach)
	hook_reach = LowReach.new()
	hook_reach.name = "HookReach"
	hook_reach.lean = 0.0
	skeleton.add_child(hook_reach)
	touch = Touch.new()
	touch.name = "Touch"
	skeleton.add_child(touch)
	flinch = Flinch.new()
	flinch.name = "Flinch"
	skeleton.add_child(flinch)
	skeleton.skeleton_updated.connect(_note_drawn)
	foot_ik = FootIK.new()
	foot_ik.name = "FootIK"
	foot_ik.exclude = [get_rid()]
	skeleton.add_child(foot_ik)


# ---------------------------------------------------------------- moving

func _physics_process(dt: float) -> void:
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - dt * 6.0)
		for m in _mats:
			m.set_shader_parameter("flash", _flash)
	if time_scale < 1.0:
		_stop_t -= dt
		if _stop_t <= 0.0:
			time_scale = 1.0
	if dead:
		if tree.active:
			tree.advance(dt)
		return
	var sdt := dt * time_scale
	for a in _buffer.keys():
		_buffer[a] -= dt
		if _buffer[a] <= 0.0:
			_buffer.erase(a)
	_tick_actions(sdt)
	tree.advance(sdt)
	pose_blend.step(sdt)
	low_reach.step(sdt)
	hook_reach.step(sdt)
	touch.step(sdt)
	flinch.step(sdt)
	if _blend_req > 0.0:                   # after the tick that shows the new move's first pose
		pose_blend.start(_blend_req)
		_blend_req = 0.0
	var rm := tree.get_root_motion_position()
	_check_water()
	match mode:
		"climb":
			_do_climb(sdt)
		"swim":
			_do_swim(sdt)
		_:
			_do_walk(sdt, rm)
	_flush_buffer()
	_keep_off(sdt)
	_footsteps()
	_update_look(dt)
	foot_ik.floor_y = global_position.y
	foot_ik.enabled_ik = use_foot_ik and is_on_floor() and mode in ["ground", "crouch"] and not is_acting("dodge")
	foot_ik.influence = 1.0 if foot_ik.enabled_ik else 0.0


func _do_walk(dt: float, rm: Vector3) -> void:
	var on_floor := is_on_floor() and velocity.y <= 0.0     # rising after a jump = not grounded
	var stick := move_input.limit_length(1.0)
	var top := crouch_speed if crouching else max_speed
	var want := Vector3(stick.x, 0, stick.y) * top
	var rm_act := _root_motion_action()
	if is_acting("dodge"):
		want = Vector3(sin(heading), 0, cos(heading)) * 4.5   # a roll carries you forward
	var k := accel * (1.0 if on_floor else air_control)
	var flat := Vector3(velocity.x, 0, velocity.z).move_toward(want, k * dt)
	if rm_act != "" and on_floor and dt > 0.0:
		# The clip moves the body: the hips' real travel, scaled, turned to where the model faces.
		var step := model.global_transform.basis * rm * float(ROOT_MOTION[rm_act]) * _root_ease(rm_act)
		flat = Vector3(step.x, 0, step.z) / dt
	if dash_t > 0.0:
		dash_t -= dt
		flat = Vector3(dash_velocity.x, 0, dash_velocity.z)
	velocity.x = flat.x
	velocity.z = flat.z
	# Air and landing.
	if on_floor:
		_coyote = COYOTE
		if mode == "air":
			mode = "crouch" if crouching else "ground"
			_set_air("land")
			landed.emit()
		velocity.y = 0.0
		if _buffer.has("jump"):                # pressed just before landing: jump now
			_buffer.erase("jump")
			_jump_now()
	else:
		_coyote -= dt
		velocity.y -= gravity * dt
		if _coyote <= 0.0 and mode != "air":
			mode = "air"
			_set_air("fall")
	if mode == "air" and velocity.y < 0.0 and air_phase == "start":
		_set_air("fall")
	move_and_slide()
	# Facing. Strafe: legs walk toward the move (or backwards inside the aim arc), chest to aim.
	var speed_now := Vector2(velocity.x, velocity.z).length()
	var aim_h := heading
	if aim_target != null:
		var d := aim_target.global_position - global_position
		aim_h = atan2(d.x, d.z)
	var face := heading
	backpedal = false
	turning_in_place = false
	if speed_now > 0.3 and rm_act == "":
		face = atan2(flat.x, flat.z)
		if aim_target != null and absf(wrapf(face - aim_h, -PI, PI)) > deg_to_rad(110):
			face = wrapf(face + PI, -PI, PI)
			backpedal = true
	elif aim_target != null and absf(wrapf(aim_h - heading, -PI, PI)) > deg_to_rad(60):
		turning_in_place = true                # step round on the spot (real steps, not a spin)
		face = aim_h
	var diff := wrapf(face - heading, -PI, PI)
	var rate := turn_speed * (0.55 if turning_in_place else 1.0)
	var stepped := clampf(diff, -rate * dt, rate * dt)
	heading = wrapf(heading + stepped, -PI, PI)
	turned += absf(stepped)
	if not hold_turn and not _shot_on("let_it_out"):         # the show is over: he turns back at his own pace
		shown_turn = move_toward(shown_turn, 0.0, turn_speed * 0.4 * dt)
	model.rotation.y = heading + shown_turn
	twist.yaw = clampf(wrapf(aim_h - heading, -PI, PI), -deg_to_rad(80), deg_to_rad(80)) if aim_target != null else 0.0
	# Feed the tree.
	var blend := speed_now
	blend = maxf(blend, run_shown)
	if turning_in_place:
		blend = maxf(blend, 1.1)               # feet step while the hips come round
	elif _shift_v > 0.4 and _acting.is_empty():
		blend = maxf(blend, minf(_shift_v, 1.3))      # and while he steps back to his own spot
	if mode == "crouch":
		tree.set("parameters/crouch/blend_position", minf(blend, crouch_speed))
	else:
		tree.set("parameters/loco/blend_position", blend)
	tree.set("parameters/loco_dir/scale", -1.0 if backpedal else 1.0)
	_guard_w = move_toward(_guard_w, 1.0 if guard and not crouching else 0.0, dt * 5.0)
	tree.set("parameters/stance/blend_amount", _guard_w * (1.0 - smoothstep(0.2, 1.4, blend)))
	if mode == "air":
		_set_mode("air")
	else:
		_set_mode("crouch" if crouching else "ground")


func jump() -> void:
	if dead:
		return
	if mode == "climb" or _stunned():
		_buffer["jump"] = BUFFER
		return
	if mode == "swim":
		var l := _find_ledge(true)
		last_ledge = l
		if not l.is_empty() and can_climb:
			_start_climb(l)
		return
	var ledge := _find_ledge(false)
	last_ledge = ledge
	if not ledge.is_empty():
		if (ledge.kind == "vault" and can_vault) or (ledge.kind == "climb" and can_climb):
			_start_climb(ledge)
			return
	if _coyote > 0.0 or is_on_floor():
		_jump_now()
	else:
		_buffer["jump"] = BUFFER               # still in the air: jump the moment you land


func _jump_now() -> void:
	if crouching:
		set_crouch(false)
	velocity.y = jump_speed
	_coyote = 0.0
	mode = "air"
	_set_air("start")


func set_crouch(on: bool) -> void:
	if on == crouching or dead:
		return
	if not on:
		# Only stand up when there's headroom.
		var q := PhysicsShapeQueryParameters3D.new()
		var s := CapsuleShape3D.new()
		s.radius = 0.28
		s.height = 1.7
		q.shape = s
		q.transform = Transform3D(Basis(), global_position + Vector3(0, 0.95, 0))
		q.exclude = [get_rid()]
		q.collision_mask = collision_mask
		if not get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
			return
	crouching = on
	_cap.height = 1.15 if on else 1.8
	_col.position.y = _cap.height * 0.5
	if mode == "ground" or mode == "crouch":
		mode = "crouch" if on else "ground"


func aim_at(t: Node3D) -> void:
	aim_target = t


# ---------------------------------------------------------------- climb, vault, swim

## Looks for a wall in front: how high its top is and whether there is floor right behind it.
func _find_ledge(from_water: bool) -> Dictionary:
	var space := get_world_3d().direct_space_state
	var fwd := Vector3(sin(heading), 0, cos(heading))
	var base := global_position
	var ex: Array[RID] = [get_rid()]
	for h in [0.5, 1.0, 1.5]:
		var a := base + Vector3(0, h, 0)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(a, a + fwd * 0.9, 1, ex))
		if hit.is_empty():
			continue
		var wall: Vector3 = hit.position
		var probe := wall + fwd * 0.25
		var top := space.intersect_ray(PhysicsRayQueryParameters3D.create(probe + Vector3(0, base.y + 2.6 - probe.y, 0), Vector3(probe.x, base.y + 0.2, probe.z), 1, ex))
		if top.is_empty():
			return {}
		var rise: float = top.position.y - base.y
		if rise < 0.4 or rise > 2.0:
			return {}
		var t0: Vector3 = top.position
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(t0 + Vector3(0, 0.05, 0), t0 + Vector3(0, 1.8, 0), 1, ex)).is_empty():
			return {}   # no room to stand up there
		var far_at := wall + fwd * 1.0
		var far := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(far_at.x, t0.y + 0.3, far_at.z), Vector3(far_at.x, base.y - 0.6, far_at.z), 1, ex))
		var thin := not far.is_empty() and float(far.position.y) < t0.y - 0.3
		var kind := "vault" if thin and rise <= 1.1 and not from_water else "climb"
		var land: Vector3 = far.position if kind == "vault" else t0 + fwd * 0.3
		return {"kind": kind, "rise": rise, "top": t0, "wall": wall, "land": land}
	return {}


func _start_climb(l: Dictionary) -> void:
	if crouching:
		set_crouch(false)
	mode = "climb"
	_climb = l.duplicate()
	_climb.t = 0.0
	_climb.from = global_position
	_climb.dur = 0.6 if l.kind == "vault" else 0.5 + 0.3 * float(l.rise)
	velocity = Vector3.ZERO
	_col.disabled = true
	tree.set("parameters/climb_speed/scale", anim.get_animation("ual2/ClimbUp_1m").length / _climb.dur)
	_set_mode("climb")


func _do_climb(dt: float) -> void:
	# The clip's own root motion is a 1 m climb; ledges differ, so the body follows a path fitted
	# to this ledge (up first, then over) and the clip is time-scaled to the same duration.
	_climb.t += dt
	var u := clampf(_climb.t / _climb.dur, 0.0, 1.0)
	var from: Vector3 = _climb.from
	var land: Vector3 = _climb.land
	var top_y: float = _climb.top.y
	var p := from.lerp(land, smoothstep(0.35, 1.0, u))
	if _climb.kind == "vault":
		p.y = lerpf(from.y, top_y + 0.15, smoothstep(0.0, 0.5, u)) if u < 0.5 else lerpf(top_y + 0.15, land.y, smoothstep(0.5, 1.0, u))
	else:
		p.y = lerpf(from.y, top_y, smoothstep(0.0, 0.6, u))
	global_position = p
	if u >= 1.0:
		_col.disabled = false
		mode = "ground"
		_set_mode("ground")
		climbed.emit()


func _check_water() -> void:
	if not can_swim or mode == "climb":
		return
	var q := PhysicsPointQueryParameters3D.new()
	q.position = global_position + Vector3(0, 1.1, 0)
	q.collide_with_areas = true
	q.collide_with_bodies = false
	var in_water := false
	var surface := 0.0
	for r in get_world_3d().direct_space_state.intersect_point(q, 8):
		if r.collider is Area3D and (r.collider as Area3D).is_in_group("water"):
			in_water = true
			surface = float((r.collider as Area3D).get_meta("surface", 0.0))
	if in_water and mode != "swim":
		mode = "swim"
		set_crouch(false)
		set_meta("surface", surface)
		_set_mode("swim")
	elif not in_water and mode == "swim":
		mode = "ground"
		_set_mode("ground")


func _do_swim(dt: float) -> void:
	var stick := move_input.limit_length(1.0)
	var want := Vector3(stick.x, 0, stick.y) * swim_speed
	var flat := Vector3(velocity.x, 0, velocity.z).move_toward(want, accel * 0.5 * dt)
	var float_y: float = float(get_meta("surface", 0.0)) - 1.35
	velocity = Vector3(flat.x, (float_y - global_position.y) * 4.0, flat.z)
	move_and_slide()
	if flat.length() > 0.3:
		var diff := wrapf(atan2(flat.x, flat.z) - heading, -PI, PI)
		var stepped := clampf(diff, -turn_speed * 0.6 * dt, turn_speed * 0.6 * dt)
		heading = wrapf(heading + stepped, -PI, PI)
		turned += absf(stepped)
		model.rotation.y = heading
	twist.yaw = 0.0
	tree.set("parameters/swim/blend_position", flat.length())


# ---------------------------------------------------------------- actions, hits, death

## Start an action. `hit_in` = seconds until the rules land its hit (a move's hit_at): the clip is
## timed so the blow is fully out right then. Leave it out for actions that don't hit. `at` = who it's
## aimed at: if he'll be on the floor by then, a punch goes down to him (LOW).
func act(what: String, hit_in := -1.0, at: CharacterBody3D = null) -> void:
	if dead or not actions.has(what):
		return
	if what == _led:                           # lead_in() started this swing already
		_led = ""
		return
	if mode == "climb" or (_stunned() and what != "dodge"):
		_buffer[what] = BUFFER                 # queued: fires the moment you're free
		return
	if what == "dodge" and crouching:
		set_crouch(false)
	_fire(what, hit_in, at if at != null and at.floored_in(hit_in) else null, at)


## An enemy about to swing calls this every tick with the seconds left before its hit counts. The
## swing starts LEAD early, so the arm arrives when the damage does; act() then lets it play on.
func lead_in(what: String, left: float, at: CharacterBody3D = null) -> void:
	if _led != "" or left > LEAD or left <= 0.0 or dead or _stunned() or mode == "climb" or not actions.has(what):
		return
	_fire(what, left, null, at)
	_led = what


## Stop one action now; the body eases out of it.
func stop_act(what: String, ease_out := -1.0) -> void:
	_buffer.erase(what)                        # a queued one is off too
	_drop(what, ease_out)


func _drop(what: String, ease_out := -1.0) -> void:
	if what == _led:
		_led = ""
	_acting.erase(what)
	_drop_shot(what, ease_out)


## Takes an action off the screen and leaves the rules' clock on it alone. The abort also withdraws a
## start asked for since the last tick, which the tree hasn't shown yet (Codex review of 9f95c91).
func _drop_shot(what: String, ease_out := -1.0) -> void:
	if tree == null or not actions.has(what):
		return
	if _swing.get("what", "") == what:
		_swing = {}
	if what == "hook":
		hook_reach.let_go()
	if strike.get("what", "") == what:
		touch.let_go()
		_off = {}
	if _low == what:                           # a called-off punch lets go of him
		_low = ""
		low_reach.let_go()
	var showing := _shot_on(what)
	tree.set("parameters/shot_%s/request" % what, AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)
	if showing:
		_blend_req = maxf(_blend_req, move_blend if ease_out < 0.0 else ease_out)


## Death ends everything under way: nothing may be left to finish after a revive.
func _clear_actions() -> void:
	_led = ""
	_acting.clear()
	_buffer.clear()
	hook_reach.stop()
	touch.stop()
	flinch.stop()
	_off = {}
	hang = false
	run_shown = 0.0
	low_reach.stop()                           # nobody steps it once he's dead: no fade to wait for
	_low = ""
	_down_t = -1.0
	dash_t = 0.0
	for a in actions:
		_drop_shot(a)
	_swing = {}
	_blend_req = 0.0


func _shot_on(what: String) -> bool:
	return tree != null and actions.has(what) and bool(tree.get("parameters/shot_%s/active" % what))


## Will he be on the floor `t` seconds from now?
func floored_in(t: float) -> bool:
	return _down_t >= 0.0 and _down_t + t >= float(FLOORED[0]) and _down_t + t <= float(FLOORED[1])


## Where his chest is right now, standing or lying.
func chest() -> Vector3:
	return skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("spine_03")).origin


func _fire(what: String, hit_in := -1.0, floored: CharacterBody3D = null, at: CharacterBody3D = null) -> void:
	if what in ["hit_chest", "hit_head"] and floored_in(0.0):
		_acting[what] = _action_length(what)   # the rules' clock as ever; a flinch would stand him up
		return
	# One move at a time. A reaction shows over the move under it and leaves the rules' clock on
	# that move alone (a swing you're hit out of still counts as it always did).
	for a in actions:
		if a == what or a in ["knockback", "hit_chest", "hit_head"]:
			continue
		if not what in REACTIONS or a == "getup" or (a == "dodge" and what == "knockback"):
			_drop(a)
		elif what == "knockback":
			# Thrown off your feet: the move under it is off the screen for good. An enemy's early swing
			# (lead_in) is off altogether; its warning may start a new one once he can act again.
			if a == _led:
				_drop(a)
			else:
				_drop_shot(a)
	if what == "knockback":
		_down_t = 0.0
	elif what != "getup":
		_down_t = -1.0
	if what != "let_it_out":
		_face_front()
	_acting[what] = _action_length(what)
	_swapped = false
	_show(what, hit_in, floored, at)


## The picture half of _fire(): which clip, from where and how fast. No rule reads any of it.
func _show(what: String, hit_in: float, floored: CharacterBody3D, at: CharacterBody3D = null) -> void:
	var clip: String = actions[what]
	var own: bool = strike.get("what", "") == what
	if own and anim.has_animation(str(strike.get("clip", ""))):
		clip = strike.clip
	low_reach.let_go()
	hook_reach.let_go()
	if not what in REACTIONS:
		touch.let_go()
	_low = ""
	if floored != null and LOW.has(actions[what]):
		low_reach.start(floored, LOW[actions[what]][1], hit_in)
		_low = what
		clip = LOW[actions[what]][0]
	elif own and at != null and hit_in > 0.0 and str(strike.get("limb", "")) != "":
		touch.start(at, strike, hit_in)
	if not what in REACTIONS:
		shown_clip = clip
	var length := anim.get_animation(clip).length if anim.has_animation(clip) else 0.0
	var from := 0.0
	var rate := 1.0
	_swing = {} if not what in REACTIONS else _swing
	if hit_in > 0.0 and (CONTACT.has(clip) or own and strike.has("contact")) and not ROOT_MOTION.has(what):
		var contact := float(CONTACT.get(clip, 0.0) if not own or clip != strike.get("clip", "") else strike.contact)
		from = maxf(0.0, contact - float(WIND_UP[1]) * hit_in)
		rate = clampf((contact - from) / hit_in, float(WIND_UP[0]), float(WIND_UP[1]))
		_swing = {"what": what, "t": 0.0, "contact": hit_in}
	var node := (tree.tree_root as AnimationNodeBlendTree).get_node("clip_" + what) as AnimationNodeAnimation
	if not what in REACTIONS:
		node.animation = clip
	if node.use_custom_timeline and what != "dodge":
		node.start_offset = from
		node.timeline_length = length - from
	tree.set("parameters/rate_%s/scale" % what, rate)
	tree.set("parameters/shot_%s/request" % what, AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	_blend_req = maxf(_blend_req, move_blend)


## Looks only: the swing that's on the rules' clock is shown now, landing on `at` in `left` seconds; before this he only
## ran (run_shown). For a charge: the shoulder comes at the end of the run, not at the start of it.
func show_late(what: String, left: float, at: CharacterBody3D) -> void:
	if is_acting(what) and not _shot_on(what):
		_show(what, maxf(left, CONTACT_NOW), null, at)


func hide_swing(what: String) -> void:
	_drop_shot(what)


## The swing under way will land on `at`: change between the usual punch and the kneeling one if it has to,
## arriving on the same tick, however late the change comes.
func re_aim(what: String, at: CharacterBody3D) -> void:
	if touch.weight() > 0.0 and is_acting(what) and not touch.is_on(at):
		touch.turn_to(at)
	if not LOW.has(actions.get(what, "")) or _swing.get("what", "") != what or not is_acting(what):
		return
	var left := float(_swing.contact) - float(_swing.t)
	var down: bool = at.floored_in(left)
	if down != (_low == what):
		if left > 0.0:
			_show(what, left, at if down else null)
			_blend_req = minf(_blend_req, left)     # the old pose is gone by the time the hit counts
			_swapped = true
	elif down and not low_reach.is_on(at):
		low_reach.turn_to(at)
	if not down and actions[what] == HOOK[0] and not hook_reach.is_on(at):
		if hook_reach.weight() > 0.0:
			hook_reach.turn_to(at)
		else:
			hook_reach.start(at, HOOK[1], float(_swing.contact))
			hook_reach.step(float(_swing.t))


## The hit counts now, and on `at`: whatever the wind-up was for, this frame shows a punch that lands on him.
## Someone can step in, drop or get up on the very last tick, or walk into a swing that's already out. There's no
## time to blend, and the hit-stop, sparks and shake start on this frame too. Looks only: called before the damage.
func land_on(what: String, at: CharacterBody3D) -> void:
	if strike.get("what", "") == what and str(strike.get("limb", "")) != "" and is_acting(what) and _low != what and not at.floored_in(0.0):
		if touch.weight() <= 0.0:
			touch.start(at, strike, CONTACT_NOW)
		touch.arrive(at)
		skeleton.notification(Skeleton3D.NOTIFICATION_UPDATE_SKELETON)
	if not LOW.has(actions.get(what, "")) or not is_acting(what):
		return
	var down: bool = at.floored_in(0.0)
	if not down and actions[what] == HOOK[0]:
		var late := not hook_reach.is_on(at)
		if late:
			hook_reach.start(at, HOOK[1], CONTACT_NOW)
		hook_reach.arrive(at)
		if late:
			skeleton.notification(Skeleton3D.NOTIFICATION_UPDATE_SKELETON)
	if down != (_low == what) or (down and low_reach.weight() <= 0.5):
		_show(what, CONTACT_NOW, at if down else null)
	elif (low_reach.is_on(at) if down else low_reach.weight() == 0.0) and not _swapped:
		return                                 # already the right punch, whole, on the right man
	# Whatever is left of another punch would hang there through the hit-stop: the hand letting go of the last man,
	# the old pose fading (Codex review of eb97cd2). All of it goes, and what's right is all there.
	if down:
		low_reach.arrive(at)
	else:
		low_reach.stop()
	_swapped = false
	_blend_req = 0.0
	pose_blend.reset()
	tree.advance(0.0)
	skeleton.notification(Skeleton3D.NOTIFICATION_UPDATE_SKELETON)


## Body back on heading, eased by PoseBlend. The rules' facing never left it.
func _face_front(ease_out := -1.0) -> void:
	if shown_turn == 0.0:
		return
	shown_turn = 0.0
	model.rotation.y = heading
	_blend_req = maxf(_blend_req, move_blend if ease_out < 0.0 else ease_out)


## Runs the clocks before the tree moves on: how long actions count, wind-ups, the get-up, the lunge.
func _tick_actions(dt: float) -> void:
	for a in _acting.keys():
		_acting[a] -= dt
		if _acting[a] <= 0.0001:
			_acting.erase(a)
			if a == "knockback" and mode != "climb":
				_fire("getup")                 # looks only: he can act, dodge and move right away
	if not _swing.is_empty():
		_swing.t += dt
		if _swing.t > float(_swing.contact) + 0.0001 and hang:
			tree.set("parameters/rate_%s/scale" % _swing.what, 0.0)
		elif _swing.t > float(_swing.contact) + 0.0001:
			tree.set("parameters/rate_%s/scale" % _swing.what, 1.0)
			_swing = {}
	if _down_t >= 0.0:
		_down_t += dt
		if _down_t > float(FLOORED[1]) + 0.5:
			_down_t = -1.0
	if move_input.length() > GET_UP_MOVE or mode != "ground":
		_face_front(0.25)
		for a in SHOWN_ONLY:
			if _shot_on(a):
				stop_act(a, 0.25)
				_down_t = -1.0
	var dash := dash_t > 0.0 and mode == "ground"
	if dash != _dashing:
		_dashing = dash
		tree.set("parameters/dash/blend_amount", 1.0 if dash else 0.0)
		_blend_req = maxf(_blend_req, 0.06)


## Knocked back: can't act (except dodge) until the clip ends. Presses made now are buffered.
func _stunned() -> bool:
	return is_acting("knockback")


func _flush_buffer() -> void:
	if mode == "climb" or _stunned() or dead:
		return
	for a in _buffer.keys():
		if a == "jump":
			if is_on_floor() or _coyote > 0.0:
				_buffer.erase(a)
				_jump_now()
		elif actions.has(a):
			_buffer.erase(a)
			act(a)


func is_acting(what: String) -> bool:
	return _acting.has(what)


## In the middle of a move, a lunge or the air: a looks-only clip has to wait, or it would cut the move short.
func is_busy() -> bool:
	return not _acting.is_empty() or dash_t > 0.0 or not mode in ["ground", "crouch"]


## A knockback's shot no longer cross-fades, and the fades used to scale its travel (0.08 s in,
## 0.15 s out). Do the same here, so it still throws you exactly as far.
func _root_ease(a: String) -> float:
	if a != "knockback":
		return 1.0                             # its own shot still fades
	var left := float(_acting.get(a, 0.0))
	var since := _action_length(a) - left - get_physics_process_delta_time()   # the first tick shows time 0
	return clampf(since / 0.08, 0.0, 1.0) * clampf(left / 0.15, 0.0, 1.0)


func _action_length(a: String) -> float:
	var clip: String = actions[a]
	return float(RULE_TIME.get(a, anim.get_animation(clip).length if anim.has_animation(clip) else 0.0))


func _root_motion_action() -> String:
	for a in ROOT_MOTION:
		if is_acting(a):
			return a
	return ""


## Take a hit from a point in the world. power < 0.5 flinches (head or chest), >= 0.5 knocks back.
## `blow` says how it landed (looks only): "way" it was going, "zone" of the body, "side" and "much" (data/strikes.json).
func hit(from_pos: Vector3, power := 0.3, blow := {}) -> void:
	if dead:
		return
	_flash = FLASH
	var feel := get_node_or_null("/root/Feel")
	hit_stop(0.06 * (feel.stop_scale if feel != null else 1.0))
	var d := from_pos - global_position
	if power >= 0.5:
		heading = atan2(d.x, d.z)          # face the hit; the clip throws you back
		model.rotation.y = heading
		act("knockback")
	else:
		act("hit_head" if from_pos.y > global_position.y + 1.3 else "hit_chest")
	_take(blow if blow.has("way") else {"way": -d, "zone": "chest"}, power)
	hit_taken.emit(power)


## The body gives to a blow, and remembers it in case it was the last one.
func _take(blow: Dictionary, power: float) -> void:
	var much := (0.55 + 0.75 * minf(power, 1.0)) * float(blow.get("much", 1.0)) * gives
	_blow = {"way": blow.way, "zone": str(blow.get("zone", "chest")), "side": float(blow.get("side", 0.0)), "much": much, "power": power, "at": Engine.get_physics_frames()}
	if power > 0.0:
		flinch.start(blow.way, _blow.zone, much, _blow.side)


## Freeze this character's animation for a moment (both sides of a hit, ~60 ms).
func hit_stop(sec: float) -> void:
	time_scale = 0.0
	_stop_t = sec
	stops += 1
	last_stop = sec


func die(impulse := Vector3.ZERO) -> void:
	if dead:
		return
	dead = true
	_clear_actions()
	died.emit()
	_col.disabled = true
	velocity = Vector3.ZERO
	if held != null and is_instance_valid(held):
		held.begin()                       # he goes down in someone's hands; fall() comes when they let go
		return
	fall(Vector3.ZERO, impulse)


## The body goes: thrown by the blow that killed him, or moving at `speed` already.
func fall(speed_now: Vector3, impulse := Vector3.ZERO) -> void:
	foot_ik.active = false
	var low: bool = has_node("/root/Settings") and get_node("/root/Settings").get_value("low_graphics")
	if use_ragdoll and not low:
		if ragdoll == null:
			ragdoll = Ragdoll.build(skeleton)
		foot_ik.active = false
		twist.active = false
		pose_blend.active = false
		if look != null:
			look.active = false
		tree.active = false
		ragdoll.active = true
		ragdoll.influence = 1.0
		ragdoll.physical_bones_start_simulation()
		if impulse != Vector3.ZERO:
			for b in ragdoll.get_children():
				if b is PhysicalBone3D and (b as PhysicalBone3D).bone_name in ["spine_02", "pelvis"]:
					(b as PhysicalBone3D).apply_central_impulse(impulse)
		_throw_bones(speed_now)
	else:
		tree.set("parameters/state/transition_request", "dead")


## The last blow, in every part of him at once: most where it landed, least in the feet, so he goes over the way it
## was going instead of standing there and then folding up. Why (Jan 1, 2027): a dead man started from rest.
func _throw_bones(speed_now: Vector3) -> void:
	var fresh: bool = not _blow.is_empty() and Engine.get_physics_frames() - int(_blow.at) <= 2 and speed_now == Vector3.ZERO
	var way: Vector3 = _blow.way * Vector3(1, 0, 1) if fresh else Vector3.ZERO
	way = way.normalized()
	var hard := float(_blow.much) if fresh else 0.0
	var zone := str(_blow.zone) if fresh else ""
	var across := way.cross(Vector3.UP) * float(_blow.side if fresh else 0.0)
	for b in ragdoll.get_children():
		if not b is PhysicalBone3D:
			continue
		var n := str((b as PhysicalBone3D).bone_name)
		var v := speed_now
		if fresh:
			var leg := n.begins_with("thigh") or n.begins_with("calf")
			v = way * hard * (0.35 if leg else 2.0) + Vector3.UP * hard * (0.0 if leg else 0.35) + across * hard * (0.1 if leg else 0.5)
			match zone:
				"head", "jaw":
					v += (way * 1.2 + Vector3.UP * (1.4 if zone == "jaw" else 0.1)) * hard if n == "Head" else Vector3.ZERO
				"belly":
					v += way * 0.9 * hard if n == "pelvis" else Vector3.ZERO
				"shins":
					v = (way * 2.4 + Vector3.UP * 0.6) * hard if leg else way * 0.5 * hard
		(b as PhysicalBone3D).linear_velocity = v


func revive() -> void:
	held = null
	shown_shift = Vector3.ZERO
	model.position = Vector3.ZERO
	if dead:
		_clear_actions()                   # a phase change revives a living boss: his stun runs on
	if ragdoll != null:
		ragdoll.physical_bones_stop_simulation()
		ragdoll.active = false
	dead = false
	_col.disabled = false
	if not tree.active:
		anim.stop(true)                    # a grab played his clips by hand
	tree.active = true
	for m in [low_reach, hook_reach, touch, flinch]:
		m.active = true
	foot_ik.active = true
	twist.active = true
	pose_blend.active = true
	pose_blend.reset()
	if look != null:
		look.active = true
	tree.set("parameters/state/transition_request", "alive")


func is_ragdoll() -> bool:
	return ragdoll != null and ragdoll.is_simulating_physics()


# ---------------------------------------------------------------- where he's drawn (looks only)

func _note_drawn() -> void:
	if not skeleton.is_inside_tree():      # the scene's being taken down
		return
	if _seen_ids.is_empty():
		for b: String in SEEN:
			_seen_ids.append(skeleton.find_bone(b))
	var to_world := skeleton.global_transform
	for i in SEEN.size():
		drawn[SEEN[i]] = to_world * skeleton.get_bone_global_pose(_seen_ids[i]).origin


## Where that bone was last drawn: after his own proportions, the blow he just took, all of it.
func bone_at(bone: String) -> Vector3:
	return drawn.get(bone, global_position + Vector3.UP)


## Called every tick by whoever runs the fight: be drawn between `near` and `far` metres from `who` in `left` seconds.
## Two bodies the rules let stand half inside each other are drawn a step apart, and a blow the rules let land from
## too far away is stepped into. The rules' own positions never change. Stop calling and he walks back.
func stand_off(who: Node3D, near: float, far: float, left: float, most := STEP_OFF) -> void:
	_off = {"who": who, "near": near, "far": far, "left": left, "most": most}


func _keep_off(dt: float) -> void:
	var want := Vector3.ZERO
	var fast := STEP_BACK
	if not _off.is_empty() and is_instance_valid(_off.who) and mode in ["ground", "crouch"]:
		var apart: Vector3 = (global_position - _off.who.global_position - _off.who.shown_shift) * Vector3(1, 0, 1)
		var d := apart.length()
		var to := clampf(d, float(_off.near), float(_off.far))
		if d > 0.05:
			want = apart / d * clampf(to - d, -STEP_IN, float(_off.most))
		fast = maxf(2.4, shown_shift.distance_to(want) / maxf(float(_off.left), dt))
	_off = {}
	if dt <= 0.0:
		return
	var was := shown_shift
	shown_shift = shown_shift.move_toward(want, fast * dt)
	_shift_v = was.distance_to(shown_shift) / dt
	model.position = global_basis.inverse() * shown_shift


# ---------------------------------------------------------------- helpers

func speed() -> float:
	return Vector2(velocity.x, velocity.z).length()


## A footstep each time a foot comes down (from the animation itself), sound picked by the
## surface under it: StaticBody3D meta "surface" ("stone", "wood", "grass", "water"...).
func _footsteps() -> void:
	if mode != "ground" and mode != "crouch" or not is_on_floor() or speed() < 0.4:
		return
	var feet := ["foot_l", "foot_r"]
	for i in 2:
		var y := skeleton.get_bone_global_pose(skeleton.find_bone(feet[i])).origin.y
		if y > 0.16:
			_foot_up[i] = true
		elif y < 0.125 and _foot_up[i]:
			_foot_up[i] = false
			var surface := "stone"
			var at := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(feet[i])).origin
			var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.3, at + Vector3.DOWN * 0.6, 1 | 2, [get_rid()]))
			if not hit.is_empty() and hit.collider is Object and (hit.collider as Object).has_meta("surface"):
				surface = str((hit.collider as Object).get_meta("surface"))
			steps[surface] = int(steps.get(surface, 0)) + 1
			var audio := get_node_or_null("/root/Audio")
			if audio != null:
				audio.step(surface)


func _set_mode(m: String) -> void:
	if tree.get("parameters/mode/current_state") != m:
		tree.set("parameters/mode/transition_request", m)


func _set_air(p: String) -> void:
	air_phase = p
	tree.set("parameters/air/transition_request", p)


func _update_look(dt: float) -> void:
	if look == null:
		return
	var t := look_target if look_target != null else aim_target
	look.target_node = look.get_path_to(t) if t != null else NodePath()
	look.influence = move_toward(look.influence, 1.0 if t != null else 0.0, dt * 4.0)
