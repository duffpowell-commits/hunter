extends Node
## Evidence bot for the CAIN FORMS prototype (HUNTER-RIG-001). Added by cain_forms.gd only when the
## scene runs with `--cain-check` (tools/proto_cain_forms.sh). It drives the real scene, renders at
## the normal gameplay camera (720x1280, 50 degrees down, 7.5 m) and prints PASS/FAIL lines:
##   CAIN LAYERS   every layer moves smoothly (per-frame step cap) and returns to rest on release
##   CAIN CLIP     horns never go through the jacket, chest, shoulders or neck in idle or walk
##   CAIN CAMERA   horns, strands, maws, eyes and rings stay in front of the camera and on screen
##   CAIN PERF     draw calls, triangles and frame time for each form (Compatibility renderer)
##   CAIN SAVES    the run wrote no save or profile file (and the detector does catch one: NEG)
## v5 refinement (Dec 3) adds:
##   CAIN MODEL    cain_v5.glb is worn on the hero's own skeleton: shared rig, clips, foot IK, look-at,
##                 <= 5000 triangles, two face shape keys, mannequin hidden
##   CAIN SHADOW   real renders: no horn in the shadow at rest (NEG), shadow horns before real ones
##   CAIN FACE     the modelled head never pierces the collar; horns clear the modelled skull
##   CAIN FOCUS    focus loss mid-hold lets go and he returns to human (NEG: without it he keeps going)
##   CAIN TOUCH    two fingers at once: stick walks while the 2nd finger holds the ember button
## Last line: CAIN FORMS PASS or CAIN FORMS FAIL. Screenshots go to --shots=<dir>.

const Rules = preload("res://scripts/proto/cain_forms_rules.gd")
const SAVE_NAMES := ["save", "profile"]
const Rig = preload("res://scripts/proto/cain_rig.gd")
const TRI_BUDGET := 5000

var scene: Node3D
var shots := ""
var fails := 0
var _user_before: Array = []


func _ready() -> void:
	scene = get_parent()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			shots = a.trim_prefix("--shots=")
	if shots != "":
		DirAccess.make_dir_recursive_absolute(shots)
	_user_before = _user_files()
	_run.call_deferred()


func _ok(cond: bool, line: String) -> void:
	print(("PASS " if cond else "FAIL ") + line)
	if not cond:
		fails += 1


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	if shots == "":
		return
	var img := get_viewport().get_texture().get_image()
	img.save_png(shots.path_join(name + ".png"))
	print("SHOT %s %dx%d" % [name, img.get_width(), img.get_height()])


## Pin the form and wait until it has fully arrived and the frame has settled.
func _go(f: float) -> void:
	scene.pin(f)
	var guard := 0
	while absf(scene.form - f) > 0.001 and guard < 600:
		await get_tree().process_frame
		guard += 1
	await _frames(8)


func _run() -> void:
	await _frames(20)
	if "--only=looks" in OS.get_cmdline_user_args():
		await _looks_only()
		return
	# One check alone, for fast red/green work: --only=touch | --only=shadow | --only=focus | --only=card
	for a in OS.get_cmdline_user_args():
		if a in ["--only=touch", "--only=shadow", "--only=focus", "--only=card"]:
			var which := a.trim_prefix("--only=")
			match which:
				"touch":
					await _check_multitouch()
				"shadow":
					await _check_shadow()
				"focus":
					await _check_focus_loss()
				"card":
					await _check_card_taps()
			print("CAIN ONLY %s %s" % [which, "PASS" if fails == 0 else "FAIL"])
			get_tree().quit(0 if fails == 0 else 1)
			return
	_check_layers()
	_check_model()
	await _check_transition_live()
	await _check_focus_loss()
	await _check_multitouch()
	await _check_card_taps()
	# 1) Every form, plus mid-transitions, at the normal gameplay camera.
	var stops := [[0.0, "form1_human"], [0.3, "mid_1to2_shadow_first"], [0.5, "mid_1to2"], [1.0, "form2_transition"],
		[1.5, "mid_2to3"], [1.75, "mid_2to3_late"], [2.0, "form3_true_demon"], [2.5, "mid_3to4"],
		[3.0, "form4_emotional_break"]]
	for s in stops:
		await _go(s[0])
		_home()
		await _frames(4)
		await _shot(s[1])
	# 2) Clipping in idle and walk: the modelled head/hair vs the collar at rest and strained, then
	# horns vs jacket and skull at forms with horns (1), the demon (2) and the break (3).
	for f: float in [0.0, 0.4]:
		await _go(f)
		await _check_face_clip(f, "idle", Vector2.ZERO)
		await _check_face_clip(f, "walk", Vector2(0.0, -0.35))
	for f: float in [1.0, 2.0, 3.0]:
		await _go(f)
		await _check_clip(f, "idle", Vector2.ZERO)
		await _check_clip(f, "walk", Vector2(0.0, -0.35))
		await _check_camera(f)
	await _go(1.0)
	_home()
	scene.hero.move_input = Vector2(0.0, -0.35)
	await _frames(30)
	await _shot("clip_walk_form2")
	scene.hero.move_input = Vector2.ZERO
	await _frames(30)
	_home()
	# 3) Close-ups for reading the design (NOT the gameplay scale; labelled closeup_).
	var d: float = scene.cam_rig.distance
	scene.cam_rig.distance = 3.2
	scene.cam_rig.min_distance = 1.0
	for s in [[0.0, "closeup_form1"], [1.0, "closeup_form2"], [2.0, "closeup_form3"], [3.0, "closeup_form4"]]:
		await _go(s[0])
		_home()
		await _frames(4)
		await _shot(s[1])
	scene.cam_rig.distance = d
	scene.cam_rig.min_distance = 4.0
	# Face: front, side and three-quarter views of each expression on the modelled head.
	await _go(0.0)
	await _face_views()
	# The shadow (v5 refinement): clean at rest, horns in the shadow first as stress rises.
	await _check_shadow()
	# 4) Performance per form.
	await _go(0.0)
	var hidden := []
	for n in scene.rig.leaves.values() + scene.rig.rings.map(func(r): return r[0]):
		hidden.append(n)
	for pair in scene.rig.horn_nodes:
		hidden.append_array(pair)
	var was := hidden.map(func(n): return n.visible)
	for n in hidden:
		n.visible = false
	scene.set_process(false)
	await _perf(-1.0)                                  # Cain v5 mesh alone (the human guise)
	var face: MeshInstance3D = scene.rig.face
	var olds: Array = scene.hero.model.find_children("*", "MeshInstance3D", true, false).filter(func(n): return n.has_meta("cain_hidden"))
	face.visible = false
	for n in olds:
		n.visible = true
	await _perf(-2.0)                                  # the stock mannequin, for comparison
	for n in olds:
		n.visible = false
	face.visible = true
	scene.set_process(true)
	for i in hidden.size():
		hidden[i].visible = was[i]
	for f: float in [0.0, 1.0, 2.0, 3.0]:
		await _go(f)
		await _perf(f)
	# 5) The touch tutorial card and the HUD at phone scale.
	await _go(0.0)
	scene.show_card()
	await _frames(6)
	await _shot("tutorial_card")
	_ok(scene.card != null and scene.hold_btn.size.y >= 72.0 and scene.hold_btn.size.x >= 72.0,
		"CAIN TUTORIAL card open, hold button %dx%d (>= 72)" % [scene.hold_btn.size.x, scene.hold_btn.size.y])
	scene.close_card()
	# Real touch path: press the HOLD button (button_down/up), watch stress climb, release, it drains.
	scene.pin(-1.0)
	scene.hold_btn.button_down.emit()
	await _frames(90)
	var up: float = scene.stress
	await _shot("hud_holding")
	scene.hold_btn.button_up.emit()
	await _frames(240)
	_ok(up > 0.2 and scene.stress < up, "CAIN HOLD stress rose to %.2f while held, fell to %.2f after release" % [up, scene.stress])
	# 6) No save touched.
	var after := _user_files()
	var new_saves := []
	for f in after:
		if not f in _user_before:
			for n in SAVE_NAMES:
				if n in f.to_lower():
					new_saves.append(f)
	_ok(new_saves.is_empty(), "CAIN SAVES no save/profile written (new user files: %s)" % str(after.filter(func(x): return not x in _user_before)))
	# NEG: prove the detector would catch one. Write a probe named like a save, look, delete it.
	var probe := "user://cain_probe_save.tmp"
	var fa := FileAccess.open(probe, FileAccess.WRITE)
	fa.store_string("probe")
	fa.close()
	var caught := _user_files().filter(func(x): return not x in _user_before and "save" in x.to_lower())
	DirAccess.remove_absolute(ProjectSettings.globalize_path(probe))
	_ok(caught.size() == 1 and not FileAccess.file_exists(probe), "CAIN SAVES NEG: the detector catches a planted save (%s), probe removed" % str(caught))
	print("CAIN FORMS PASS" if fails == 0 else "CAIN FORMS FAIL (%d)" % fails)
	get_tree().quit(0 if fails == 0 else 1)


## Rules-level: hold 6 s then let go 10 s, at 60 fps and at a slow 20 fps. No layer may jump more
## than 0.1 in one frame, every layer must reach its far end, and all must come back to rest.
func _check_layers() -> void:
	for fps: float in [60.0, 20.0]:
		var dt := 1.0 / fps
		var s := 0.0
		var f := 0.0
		var prev := Rules.layers(0.0)
		var worst := 0.0
		var worst_name := ""
		var peak := 0.0
		for i in int(16.0 * fps):
			var held := i < int(6.0 * fps)
			s = Rules.stress_step(s, held, dt)
			f = Rules.form_step(f, Rules.form_target(s), dt)
			peak = maxf(peak, f)
			var now := Rules.layers(f)
			for k in now:
				var j := absf(float(now[k]) - float(prev[k]))
				if j > worst:
					worst = j
					worst_name = k
			prev = now
		var rest := Rules.layers(0.0)
		var back := true
		for k in rest:
			back = back and is_equal_approx(float(prev[k]), float(rest[k]))
		# No pop = no layer changes faster than 5 per second (a full 0 -> 1 takes at least 0.2 s).
		_ok(worst * fps <= 5.0 and peak >= 2.99 and back,
			"CAIN LAYERS %d fps: fastest layer %.2f/s (%s; cap 5/s), peak form %.2f, back to rest %s" % [fps, worst * fps, worst_name, peak, back])


## Live scene: let stress run 1 -> 4 and back; the drawn form may never step more than the cap.
func _check_transition_live() -> void:
	scene.pin(-1.0)
	var prev: float = scene.form
	var worst := 0.0
	scene.held = true
	for i in 360:
		await get_tree().process_frame
		worst = maxf(worst, absf(scene.form - prev))
		prev = scene.form
	var peak: float = scene.form
	scene.held = false
	for i in 480:
		await get_tree().process_frame
		worst = maxf(worst, absf(scene.form - prev))
		prev = scene.form
	var cap: float = scene.form_rate * 0.1      # even a 100 ms frame stays under this
	_ok(worst <= cap and peak > 2.5 and scene.form < 0.05,
		"CAIN TRANSITION live 1->4->1: peak %.2f, biggest frame step %.3f (cap %.3f), end %.3f" % [peak, worst, cap, scene.form])


## Where a bind-pose point on the head is now (follows the Head bone through clips and look-at).
func _posed_bind(p: Vector3) -> Vector3:
	var sk: Skeleton3D = scene.hero.skeleton
	var h := sk.find_bone("Head")
	return sk.global_transform * (sk.get_bone_global_pose(h) * sk.get_bone_global_rest(h).affine_inverse()) * p


func _bone(name: String) -> Vector3:
	var sk: Skeleton3D = scene.hero.skeleton
	return sk.global_transform * sk.get_bone_global_pose(sk.find_bone(name)).origin


## Back to the middle of the floor, camera snapped (walk checks must not wander off the edge).
func _home() -> void:
	scene.hero.global_position = Vector3.ZERO
	scene.hero.velocity = Vector3.ZERO
	scene.cam_rig.snap()
	scene.face_camera()


static func _seg_dist(p: Vector3, a: Vector3, b: Vector3) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
	return p.distance_to(a + ab * t)


## Horn points (beyond the root that sits inside the hair) vs the body capsules the jacket covers.
func _check_clip(f: float, what: String, move: Vector2) -> void:
	_home()
	scene.hero.move_input = move
	await _frames(20)
	var worst := 99.0
	var where := ""
	var hair_worst := 99.0
	for i in 60:
		await get_tree().process_frame
		var caps := [
			# Chest/jacket: spine_02 up to collar height. Its round cap tops out ~1.53 m in bind pose,
			# above the jacket collar (1.475 m) but below the hairline, so hair can't false-fail it.
			["chest", _bone("spine_02"), _bone("spine_03").lerp(_bone("neck_01"), 0.3), 0.17],
			["neck", _bone("neck_01"), _bone("Head"), 0.065],
			["shoulder_l", _bone("clavicle_l"), _bone("upperarm_l"), 0.08],
			["shoulder_r", _bone("clavicle_r"), _bone("upperarm_r"), 0.08],
			["arm_l", _bone("upperarm_l"), _bone("lowerarm_l"), 0.07],
			["arm_r", _bone("upperarm_r"), _bone("lowerarm_r"), 0.07],
			# The modelled skull's core (v5): a horn may root in the hair but not run through the head.
			["skull", _posed_bind(Vector3(0, 1.69, -0.01)), _posed_bind(Vector3(0, 1.69, -0.01)), 0.07]]
		for hp in scene.rig.horn_world_points(12):
			if float(hp.t) < 0.25:
				continue
			for c in caps:
				var dd := _seg_dist(hp.p, c[1], c[2]) - float(c[3])
				if dd < worst:
					worst = dd
					where = "%s t=%.2f" % [c[0], hp.t]
		for lp in scene.rig.leaf_world_points():
			if int(lp.kind) == 3:
				var c: Array = caps[0]
				hair_worst = minf(hair_worst, _seg_dist(lp.tip, c[1], c[2]) - float(c[3]))
	scene.hero.move_input = Vector2.ZERO
	await _frames(10)
	_home()
	var hair_ok := hair_worst > 0.0 or f >= 2.0
	_ok(worst > 0.0 and hair_ok, "CAIN CLIP form %d %s: horn clearance %.3f m (closest %s), hair-to-collar %.3f m" % [
		int(f) + 1, what, worst, where, hair_worst])


## Everything Cain grows stays in front of the camera (no near-plane slicing) and on screen.
func _check_camera(f: float) -> void:
	_home()
	await _frames(6)
	var cam: Camera3D = get_viewport().get_camera_3d()
	var pts := []
	for hp in scene.rig.horn_world_points(8):
		pts.append(hp.p)
	for lp in scene.rig.leaf_world_points():
		pts.append(lp.root)
		pts.append(lp.tip)
	for r in scene.rig.rings:
		var mi: MeshInstance3D = r[0]
		if mi.visible:
			for k in 8:
				var a := TAU * float(k) / 8.0
				pts.append(mi.global_transform * Vector3(cos(a), 0, sin(a)))
	var near := 999.0
	var off := 0
	var rect := Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size)
	for p in pts:
		var local: Vector3 = cam.global_transform.affine_inverse() * p
		near = minf(near, -local.z)
		if not rect.has_point(cam.unproject_position(p)):
			off += 1
	_ok(near > cam.near + 2.0 and off == 0, "CAIN CAMERA form %d: %d points, nearest %.2f m in front (near plane %.2f), %d off screen" % [
		int(f) + 1, pts.size(), near, cam.near, off])


func _perf(f: float) -> void:
	await _frames(30)
	var draws := 0.0
	var tris := 0.0
	var t0 := Time.get_ticks_usec()
	var n := 60
	for i in n:
		await RenderingServer.frame_post_draw
		draws = maxf(draws, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		tris = maxf(tris, Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	var ms := float(Time.get_ticks_usec() - t0) / 1000.0 / float(n)
	var what := "form %d (%s)" % [int(f) + 1, Rules.form_name(f)]
	if f < -1.5:
		what = "BASELINE stock mannequin (13.7k tris; what the live hero draws)"
	elif f < 0.0:
		what = "BASELINE Cain v5 mesh only (horns, leaves, rings hidden)"
	print("CAIN PERF %s: draws %d, triangles %d, frame %.1f ms (renderer %s, %s)" % [
		what, draws, tris, ms,
		ProjectSettings.get_setting("rendering/renderer/rendering_method"), RenderingServer.get_video_adapter_name()])


func _user_files() -> Array:
	var out := []
	_walk("user://", out)
	return out


func _walk(dir: String, out: Array) -> void:
	var d := DirAccess.open(dir)
	if d == null:
		return
	for f in d.get_files():
		out.append(dir.path_join(f))
	for s in d.get_directories():
		if s != "logs" and s != "shader_cache" and s != "vulkan":
			_walk(dir.path_join(s), out)



# ---------------------------------------------------------------- v5 refinement checks

## The modelled mesh is worn on the hero's OWN skeleton: same bones, clips, IK and look-at.
func _check_model() -> void:
	var rig: Node = scene.rig
	var face: MeshInstance3D = rig.face
	var sk: Skeleton3D = scene.hero.skeleton
	var ok_skel: bool = face != null and face.get_node_or_null(face.skeleton) == sk
	var tris := 0
	var keys := []
	if face != null:
		for s in face.mesh.get_surface_count():
			tris += (face.mesh.surface_get_arrays(s)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		for b in face.mesh.get_blend_shape_count():
			keys.append(String(face.mesh.get_blend_shape_name(b)))
	var hidden: Array = scene.hero.model.find_children("*", "MeshInstance3D", true, false).filter(func(n): return n.has_meta("cain_hidden") and not n.visible)
	var bound := 0
	for i in face.skin.get_bind_count():
		bound += 1 if sk.find_bone(face.skin.get_bind_name(i)) >= 0 else 0
	_ok(ok_skel and tris <= TRI_BUDGET and keys == ["strained", "grin"] and hidden.size() >= 1
		and bound == face.skin.get_bind_count() and sk.get_bone_count() == 65,
		"CAIN MODEL worn on the hero's skeleton (%d bones, %d/%d binds by name), %d tris (budget %d), keys %s, mannequin hidden %d" % [
		sk.get_bone_count(), bound, face.skin.get_bind_count(), tris, TRI_BUDGET, str(keys), hidden.size()])
	# The same clips, foot IK and look-at as before (nothing replaced).
	var lib_ok: bool = scene.hero.anim.has_animation("Idle") and scene.hero.anim.has_animation_library("ual2")
	_ok(lib_ok and scene.hero.foot_ik != null and scene.hero.look != null and is_instance_valid(scene.hero.tree),
		"CAIN MODEL clips (Idle, ual2), foot IK, look-at and AnimationTree are the hero's own")
	# NEG: a mesh with a bone name the shared skeleton lacks would not bind.
	_ok(sk.find_bone("cain_extra_bone") < 0, "CAIN MODEL NEG: an unknown bone name finds no bone (binding is by name)")


## CPU-skinned points of the worn mesh for some zones (to measure real deformed geometry).
func _skinned(zones: Array, stride := 3) -> PackedVector3Array:
	var face: MeshInstance3D = scene.rig.face
	var sk: Skeleton3D = scene.hero.skeleton
	var arr := face.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
	var custom: PackedFloat32Array = arr[Mesh.ARRAY_CUSTOM0]
	var per := bones.size() / verts.size()
	var mats := []
	for i in face.skin.get_bind_count():
		var bi := sk.find_bone(face.skin.get_bind_name(i))
		mats.append(sk.global_transform * sk.get_bone_global_pose(bi) * face.skin.get_bind_pose(i))
	var out := PackedVector3Array()
	var v := 0
	while v < verts.size():
		if int(custom[v * 4 + 3]) in zones:
			var p := Vector3.ZERO
			for k in per:
				var w := weights[v * per + k]
				if w > 0.0:
					p += (mats[bones[v * per + k]] as Transform3D) * verts[v] * w
			out.append(p)
		v += stride
	return out


## Head and hair (modelled) vs the jacket: the chest capsule must never contain them.
func _check_face_clip(f: float, what: String, move: Vector2) -> void:
	_home()
	scene.hero.move_input = move
	await _frames(20)
	var worst := 99.0
	for i in 20:
		await _frames(3)
		var a := _bone("spine_02")
		var b := _bone("spine_03").lerp(_bone("neck_01"), 0.3)
		for p in _skinned([Rig.Zone.SKIN, Rig.Zone.HAIR, Rig.Zone.EYE, Rig.Zone.LIP], 2):
			if p.y > _bone("neck_01").y + 0.06:
				worst = minf(worst, _seg_dist(p, a, b) - 0.17)
	scene.hero.move_input = Vector2.ZERO
	await _frames(10)
	_home()
	_ok(worst > 0.0, "CAIN FACE CLIP form %d (f %.1f) %s: head/hair clear the chest capsule by %.3f m" % [int(f) + 1, f, what, worst])


## Focus loss mid-hold: the hold lets go, stress drains, he settles to human. NEG: no focus loss = still rising.
func _check_focus_loss() -> void:
	scene.pin(-1.0)
	scene.stress = 0.0
	scene.form = 0.0
	scene.held = true
	await _frames(3)
	var before: float = scene.stress
	await _frames(3)
	var rising: bool = scene.stress > before and scene.stress < 1.0   # NEG control: still holding, still rising
	var ctrl: float = scene.stress
	scene.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	var after_notice: bool = scene.held
	await _frames(300)
	_ok(rising and not after_notice and scene.stress < 0.01 and scene.form < 0.01 and is_zero_approx(scene.rig.lay.horn_shadow),
		"CAIN FOCUS lost mid-hold (stress %.2f, still rising before: %s): released, back to human (stress %.2f, form %.2f, shadow horns %.2f)" % [
		ctrl, rising, scene.stress, scene.form, scene.rig.lay.horn_shadow])


func _touch(idx: int, pos: Vector2, pressed: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = idx
	e.position = pos
	e.pressed = pressed
	Input.parse_input_event(e)


func _drag(idx: int, pos: Vector2, rel: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = idx
	e.position = pos
	e.relative = rel
	Input.parse_input_event(e)


## The LET IT OUT card must close from any normal input (Torque, Dec 10: on his review build no
## input closed it and the scene soft-locked). Each way gets a fresh card: a tap on GOT IT by touch
## and by mouse, a touch whose release never arrives, a tap outside the panel, Escape and Enter.
func _check_card_taps() -> void:
	var ft := get_viewport().get_final_transform()
	for how in ["touch", "mouse", "touch_no_release", "outside", "escape", "enter"]:
		scene.show_card()
		await _frames(6)
		var btn: Button = null
		for b in scene.card.find_children("*", "Button", true, false):
			if (b as Button).text == "GOT IT":
				btn = b
		if btn == null:
			_ok(false, "CAIN CARD %s: GOT IT button found" % how)
			continue
		var at: Vector2 = ft * (btn.get_global_transform_with_canvas() * (btn.size * 0.5))
		match how:
			"touch":
				_touch(0, at, true)
				await _frames(2)
				_touch(0, at, false)
			"touch_no_release":
				_touch(0, at, true)
			"outside":
				at = ft * Vector2(get_viewport().get_visible_rect().size.x * 0.5, 8.0)   # top edge, off the panel
				_touch(0, at, true)
				await _frames(2)
				_touch(0, at, false)
			"mouse":
				var m := InputEventMouseButton.new()
				m.button_index = MOUSE_BUTTON_LEFT
				m.position = at
				m.global_position = at
				m.pressed = true
				Input.parse_input_event(m)
				await _frames(2)
				m = m.duplicate()
				m.pressed = false
				Input.parse_input_event(m)
			"escape", "enter":
				var k := InputEventKey.new()
				k.keycode = KEY_ESCAPE if how == "escape" else KEY_ENTER
				k.physical_keycode = k.keycode
				k.pressed = true
				Input.parse_input_event(k)
				await _frames(2)
				k = k.duplicate()
				k.pressed = false
				Input.parse_input_event(k)
		await _frames(6)
		var gone: bool = scene.card == null and get_tree().get_nodes_in_group("sheet").filter(
			func(n): return is_instance_valid(n) and not n.is_queued_for_deletion()).is_empty()
		_ok(gone, "CAIN CARD %s at (%d, %d) closes the card" % [how, at.x, at.y])
		if how == "touch_no_release":
			_touch(0, at, false)                # tidy: lift the finger before the next case
			await _frames(2)
		if not gone:
			scene.close_card()
			await _frames(2)


## Two fingers: finger 0 walks on the stick, finger 1 holds the ember button. Both must work at
## once, and lifting one must not drop the other.
func _check_multitouch() -> void:
	scene.pin(-1.0)
	scene.stress = 0.0
	_home()
	# Window pixels (what a finger reports), not canvas units: the project stretches the canvas.
	var vp := get_viewport().get_visible_rect().size
	var ft := get_viewport().get_final_transform()     # canvas -> window pixels (no desktop offset)
	var s0: Vector2 = ft * (scene.stick.get_global_transform_with_canvas() * (scene.stick.size * Vector2(0.45, 0.6)))
	var h1: Vector2 = ft * (scene.hold_btn.get_global_transform_with_canvas() * (scene.hold_btn.size * 0.5))
	var top_mid: Vector2 = ft * Vector2(vp.x * 0.5, vp.y * 0.12)
	scene.bot_drives = false
	_touch(0, s0, true)
	await _frames(2)
	_drag(0, s0 + Vector2(0, -60), Vector2(0, -60))
	await _frames(2)
	_touch(1, h1, true)
	await _frames(60)
	var pos0: Vector3 = scene.hero.global_position
	var stick_on: bool = scene.stick.vec.length() > 0.3
	var held_on: bool = scene.held
	var st: float = scene.stress
	await _frames(30)
	var walked: float = scene.hero.global_position.distance_to(pos0)
	# Lift the walking thumb: the hold stays; lift the hold finger: stress drains.
	_touch(0, s0 + Vector2(0, -60), false)
	await _frames(10)
	var hold_kept: bool = scene.held and scene.stick.vec.length() < 0.01
	_touch(1, h1, false)
	await _frames(10)
	var released: bool = not scene.held
	_ok(stick_on and held_on and st > 0.15 and walked > 0.2 and hold_kept and released,
		"CAIN TOUCH 2 fingers: stick %s + hold %s together (stress %.2f, walked %.2f m); lift stick -> hold kept %s; lift hold -> released %s" % [
		stick_on, held_on, st, walked, hold_kept, released])
	# NEG: a second finger that lands outside the button does not hold.
	_touch(0, s0, true)
	_touch(1, top_mid, true)
	await _frames(10)
	var false_hold: bool = scene.held
	_touch(1, top_mid, false)
	_touch(0, s0, false)
	await _frames(10)
	scene.bot_drives = true
	scene.stress = 0.0
	scene.form = 0.0
	_ok(not false_hold, "CAIN TOUCH NEG: a 2nd finger off the button does not hold")
	_home()


## Real renders, pixel-compared: the shadow-horn casters on vs off. At rest they must change
## nothing (clean shadow; NEG), at f 0.30 they must change the shadow while the real horns are
## still hidden (they lead).
func _check_shadow() -> void:
	var rot: Vector3 = scene.sun.rotation
	# The scene's own sun (what the phone shows): his shadow falls to the right, in full view.
	for f: float in [0.0, 0.34]:
		await _go(f)
		_home()
		scene.set_process(false)
		Engine.time_scale = 0.0                       # freeze the idle clip: only the casters may differ
		await _frames(6)
		var with := await _grab()
		var casters := []
		for pair in scene.rig.horn_nodes:
			casters.append(pair[1])
		var was := casters.map(func(n): return n.visible)
		for n in casters:
			n.visible = false
		await _frames(4)
		var without := await _grab()
		for i in casters.size():
			casters[i].visible = was[i]
		var diff := _diff(with, without)
		var real: bool = (scene.rig.horn_nodes[0][0] as Node3D).visible
		if f == 0.0:
			await _shot("form1_shadow_rest")
			_ok(diff == 0 and not real and not casters.any(func(n): return n.visible),
				"CAIN SHADOW rest (f 0): horn shadow changes %d px (want 0), real horns shown %s" % [diff, real])
		else:
			await _shot("shadow_leads_f034")
			_ok(diff > 15 and not real, "CAIN SHADOW leads (f 0.34, shadow %.2f, real horns %.2f): horn shadow changes %d px, real horns shown %s" % [
				scene.rig.lay.horn_shadow, scene.rig.lay.horn, diff, real])
		Engine.time_scale = 1.0
		scene.set_process(true)
	scene.sun.rotation = rot


func _grab() -> Image:
	await RenderingServer.frame_post_draw
	return get_viewport().get_texture().get_image()


static func _diff(a: Image, b: Image) -> int:
	var n := 0
	for y in range(0, a.get_height(), 2):
		for x in range(0, a.get_width(), 2):
			var ca := a.get_pixel(x, y)
			var cb := b.get_pixel(x, y)
			if absf(ca.r - cb.r) + absf(ca.g - cb.g) + absf(ca.b - cb.b) > 0.06:
				n += 1
	return n


## Front, side and three-quarter views of the modelled face for each expression (close camera).
func _face_views() -> void:
	_home()
	scene.hero.move_input = Vector2.ZERO
	await _frames(20)
	var cam := Camera3D.new()
	cam.fov = 28.0
	cam.near = 0.02
	scene.add_child(cam)
	var old: Camera3D = get_viewport().get_camera_3d()
	cam.current = true
	scene.cam_rig.set_process(false)
	scene.hud.visible = false
	var fwd: Vector3 = scene.hero.model.global_transform.basis.z.normalized()
	var right: Vector3 = Vector3.UP.cross(fwd).normalized()
	for ex in ["neutral", "strained", "grin"]:
		scene.rig.expression = ex
		scene.rig.set_form(scene.rig.form)
		for v in [["front", 0.0], ["three_quarter", 0.75], ["side", PI / 2.0]]:
			var head := _bone("Head") + Vector3(0, 0.1, 0)
			var dir: Vector3 = (fwd * cos(v[1]) + right * sin(v[1])).normalized()
			cam.global_position = head + dir * 0.75 + Vector3(0, 0.03, 0)
			cam.look_at(head, Vector3.UP)
			await _frames(4)
			await _shot("face_%s_%s" % [ex, v[0]])
	scene.rig.expression = ""
	scene.rig.set_form(scene.rig.form)
	scene.hud.visible = true
	scene.cam_rig.set_process(true)
	old.current = true
	cam.queue_free()
	await _frames(4)
	_ok(true, "CAIN FACE views: neutral, strained, grin x front, three-quarter, side rendered")


## Art iteration (`tools/proto_cain_forms.sh <dir> --only=looks`): face views + close-ups only, no checks.
func _looks_only() -> void:
	await _go(0.0)
	await _face_views()
	scene.cam_rig.distance = 3.2
	scene.cam_rig.min_distance = 1.0
	for s in [[0.0, "closeup_form1"], [1.0, "closeup_form2"], [2.0, "closeup_form3"], [3.0, "closeup_form4"]]:
		await _go(s[0])
		_home()
		await _frames(4)
		await _shot(s[1])
	print("CAIN LOOKS DONE (no checks run)")
	get_tree().quit(0)
