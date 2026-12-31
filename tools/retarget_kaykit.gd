extends SceneTree
## Retargets KayKit Character Animations (Rig_Medium, CC0) onto the Quaternius universal skeleton
## (UAL1/UAL2, UE5 mannequin bone names) that every Hunter character uses, and saves one
## AnimationLibrary: res://assets/anim/kaykit_ual.res (loaded as clip library `kaykit/`).
##
## Run (Godot 4.8, from the repo root):
##   godot --headless --path . --script tools/retarget_kaykit.gd
## Sources: assets/models/kaykit_src/*.glb (ignored by the importer, see .gdignore there).
## Receipt: assets/models/SOURCES.md and docs/ANIMATION_RECEIPTS.md.
##
## How (one pass, no hand keys): both rigs rest in a T-pose facing +Z with the left arm on +X, so a
## bone's world-space rotation away from rest transfers directly:
##   delta = source_global(t) * source_global_rest^-1;  target_global(t) = delta * target_global_rest
## and each target local = parent_global(t)^-1 * target_global(t). KayKit has 2 spine bones and no
## neck or clavicles; the in-between UAL bones (spine_02, neck_01, clavicles) take a blend of their
## neighbours' deltas. Fingers keep the mannequin's rest. Hip travel is scaled by leg length (KayKit
## is chibi: legs ~0.26 m vs ~0.81 m), so dodges and jumps still cover believable ground.
## Why (Dec 17, 2026, Torque/Duff animation pass): KayKit fills gaps UAL lacks (block, kick,
## directional dodges, sneaking, spellcasting) on the same skeleton every character already uses.

const SRC_DIR := "res://assets/models/kaykit_src/"
const SETS := ["CombatMelee", "CombatRanged", "General", "MovementAdvanced", "MovementBasic"]
const OUT := "res://assets/anim/kaykit_ual.res"
const UAL := "res://assets/models/ual1_standard.glb"
const FPS := 30.0
## KayKit bone -> UAL bone (same role).
const MAP := {
	"hips": "pelvis", "spine": "spine_01", "chest": "spine_03", "head": "Head",
	"upperarm.l": "upperarm_l", "lowerarm.l": "lowerarm_l", "wrist.l": "hand_l",
	"upperarm.r": "upperarm_r", "lowerarm.r": "lowerarm_r", "wrist.r": "hand_r",
	"upperleg.l": "thigh_l", "lowerleg.l": "calf_l", "foot.l": "foot_l", "toes.l": "ball_l",
	"upperleg.r": "thigh_r", "lowerleg.r": "calf_r", "foot.r": "foot_r", "toes.r": "ball_r",
}
## UAL bones with no KayKit twin: [kaykit bone A, kaykit bone B, weight of B] (delta slerped).
const BLEND := {
	"spine_02": ["spine", "chest", 0.5], "neck_01": ["chest", "head", 0.5],
	"clavicle_l": ["chest", "chest", 0.0], "clavicle_r": ["chest", "chest", 0.0],
}
## Clips that loop in game (everything else plays once).
const LOOPS := ["Melee_2H_Idle", "Melee_Blocking", "Melee_Unarmed_Idle", "Ranged_1H_Aiming",
	"Ranged_1H_Shooting", "Ranged_2H_Aiming", "Ranged_2H_Shooting", "Ranged_Bow_Aiming_Idle",
	"Ranged_Bow_Idle", "Ranged_Magic_Spellcasting", "Ranged_Magic_Spellcasting_Long", "Idle_A",
	"Idle_B", "Crawling", "Crouching", "Running_HoldingBow", "Running_HoldingRifle",
	"Running_Strafe_Left", "Running_Strafe_Right", "Sneaking", "Walking_Backwards", "Jump_Idle",
	"Running_A", "Running_B", "Walking_A", "Walking_B", "Walking_C"]


class Rig:
	var sk: Skeleton3D
	var parent := PackedInt32Array()
	var rest_local: Array[Transform3D] = []
	var rest_global: Array[Transform3D] = []

	func _init(skeleton: Skeleton3D) -> void:
		sk = skeleton
		for i in sk.get_bone_count():
			parent.append(sk.get_bone_parent(i))
			rest_local.append(sk.get_bone_rest(i))
			var g := rest_local[i]
			if parent[i] >= 0:
				g = rest_global[parent[i]] * g
			rest_global.append(g)


func _load_glb(path: String) -> Node:
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	var err := doc.append_from_file(ProjectSettings.globalize_path(path), st)
	assert(err == OK, "can't read " + path)
	return doc.generate_scene(st)


## Source local transforms (rest where a bone has no track) at time t.
func _sample(src: Rig, a: Animation, tracks: Dictionary, t: float) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for i in src.sk.get_bone_count():
		var tr := src.rest_local[i]
		var bname := src.sk.get_bone_name(i)
		var q := tr.basis.get_rotation_quaternion()
		var p := tr.origin
		if tracks.has(bname + ":r"):
			q = a.rotation_track_interpolate(tracks[bname + ":r"], t)
		if tracks.has(bname + ":p"):
			p = a.position_track_interpolate(tracks[bname + ":p"], t)
		out.append(Transform3D(Basis(q), p))
	return out


func _globals(rig: Rig, local: Array[Transform3D]) -> Array[Transform3D]:
	var g: Array[Transform3D] = []
	for i in local.size():
		g.append(local[i] if rig.parent[i] < 0 else g[rig.parent[i]] * local[i])
	return g


func _retarget(src: Rig, dst: Rig, a: Animation, prefix: String, leg_ratio: float) -> Animation:
	var tracks := {}
	for i in a.get_track_count():
		var bone := str(a.track_get_path(i)).get_slice(":", 1)
		match a.track_get_type(i):
			Animation.TYPE_ROTATION_3D: tracks[bone + ":r"] = i
			Animation.TYPE_POSITION_3D: tracks[bone + ":p"] = i
	var out := Animation.new()
	out.length = a.length
	var written := {}                  # UAL bone index -> rotation track
	var order: Array[int] = []         # UAL bones we write, parents first
	for i in dst.sk.get_bone_count():
		var n := dst.sk.get_bone_name(i)
		if n in MAP.values() or BLEND.has(n):
			order.append(i)
			var tr := out.add_track(Animation.TYPE_ROTATION_3D)
			out.track_set_path(tr, prefix + n)
			written[i] = tr
	var pelvis := dst.sk.find_bone("pelvis")
	var pos_tr := out.add_track(Animation.TYPE_POSITION_3D)
	out.track_set_path(pos_tr, prefix + "pelvis")
	var hips := src.sk.find_bone("hips")
	var frames := maxi(1, int(round(a.length * FPS)))
	for f in frames + 1:
		var t := minf(f / FPS, a.length)
		var sg := _globals(src, _sample(src, a, tracks, t))
		var delta := {}                # KayKit bone name -> world rotation delta from rest
		for i in src.sk.get_bone_count():
			delta[src.sk.get_bone_name(i)] = sg[i].basis.get_rotation_quaternion() \
				* src.rest_global[i].basis.get_rotation_quaternion().inverse()
		# Walk UAL bones parents-first, keeping their global rotations as we go.
		var dg: Array[Quaternion] = []
		for i in dst.sk.get_bone_count():
			var n := dst.sk.get_bone_name(i)
			var rest_q := dst.rest_global[i].basis.get_rotation_quaternion()
			var par_q := Quaternion.IDENTITY if dst.parent[i] < 0 else dg[dst.parent[i]]
			var g: Quaternion
			if written.has(i):
				var d: Quaternion
				if BLEND.has(n):
					var b: Array = BLEND[n]
					d = (delta[b[0]] as Quaternion).slerp(delta[b[1]], b[2])
				else:
					d = delta[MAP.find_key(n)]
				g = (d * rest_q).normalized()
				var local_q := (par_q.inverse() * g).normalized()
				out.rotation_track_insert_key(written[i], t, local_q)
			else:
				g = (par_q * dst.rest_local[i].basis.get_rotation_quaternion()).normalized()
			dg.append(g)
		# Travel is in skeleton space; the pelvis key is in its parent's space (UAL's root bone is
		# turned -90 deg on X, Blender Z-up), so turn it into that space first.
		var travel := sg[hips].origin - src.rest_global[hips].origin
		var to_parent := dst.rest_global[dst.parent[pelvis]].basis.inverse()
		var pelvis_local := dst.rest_local[pelvis].origin + to_parent * (travel * leg_ratio)
		# Floor: chibi KayKit lies and kneels on a thicker body, so scaled hip travel can push the
		# mannequin's feet through the floor. Lift the pelvis until its lowest foot is no lower than
		# KayKit's lowest foot (never push it down, so jumps and hops keep their air).
		var src_low := INF
		for b in ["foot.l", "foot.r", "toes.l", "toes.r"]:
			src_low = minf(src_low, sg[src.sk.find_bone(b)].origin.y)
		var dst_low := INF
		var gp: Array[Vector3] = []
		for i in dst.sk.get_bone_count():
			var p := pelvis_local if i == pelvis else dst.rest_local[i].origin
			gp.append(dst.rest_global[i].origin if dst.parent[i] < 0 else gp[dst.parent[i]] + dg[dst.parent[i]] * p)
			if dst.sk.get_bone_name(i) in ["foot_l", "foot_r", "ball_l", "ball_r"]:
				dst_low = minf(dst_low, gp[i].y)
		if dst_low < src_low:
			pelvis_local += to_parent * Vector3(0, src_low - dst_low, 0)
		out.position_track_insert_key(pos_tr, t, pelvis_local)
	return out


func _init() -> void:
	var ual: Node = (load(UAL) as PackedScene).instantiate()
	var dst := Rig.new(ual.find_children("*", "Skeleton3D", true, false)[0])
	var ual_ap: AnimationPlayer = ual.find_children("*", "AnimationPlayer", true, false)[0]
	var prefix := str(ual_ap.get_animation("Idle").track_get_path(0)).get_slice(":", 0) + ":"
	var lib := AnimationLibrary.new()
	var counts := {}
	for s in SETS:
		var scene := _load_glb(SRC_DIR + "Rig_Medium_" + s + ".glb")
		var src := Rig.new(scene.find_children("*", "Skeleton3D", true, false)[0])
		var leg_src := src.rest_global[src.sk.find_bone("hips")].origin.y - src.rest_global[src.sk.find_bone("foot.l")].origin.y
		var leg_dst := dst.rest_global[dst.sk.find_bone("pelvis")].origin.y - dst.rest_global[dst.sk.find_bone("foot_l")].origin.y
		var ap: AnimationPlayer = scene.find_children("*", "AnimationPlayer", true, false)[0]
		counts[s] = 0
		for clip in ap.get_animation_list():
			if clip == "T-Pose" or clip == "RESET":
				continue
			var a := _retarget(src, dst, ap.get_animation(clip), prefix, leg_dst / leg_src)
			a.loop_mode = Animation.LOOP_LINEAR if clip in LOOPS else Animation.LOOP_NONE
			lib.add_animation(clip, a)
			counts[s] += 1
		scene.free()
	ual.free()
	var err := ResourceSaver.save(lib, OUT, ResourceSaver.FLAG_COMPRESS)
	print("RETARGET ", OUT, " clips ", lib.get_animation_list().size(), " ", counts, " err ", err)
	quit(0 if err == OK else 1)
