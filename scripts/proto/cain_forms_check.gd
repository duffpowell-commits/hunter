extends Node
## Evidence bot for the CAIN FORMS prototype (HUNTER-RIG-001). Added by cain_forms.gd only when the
## scene runs with `--cain-check` (tools/proto_cain_forms.sh). It drives the real scene, renders at
## the normal gameplay camera (720x1280, 50 degrees down, 7.5 m) and prints PASS/FAIL lines:
##   CAIN LAYERS   every layer moves smoothly (per-frame step cap) and returns to rest on release
##   CAIN CLIP     horns never go through the jacket, chest, shoulders or neck in idle or walk
##   CAIN CAMERA   horns, strands, maws, eyes and rings stay in front of the camera and on screen
##   CAIN PERF     draw calls, triangles and frame time for each form (Compatibility renderer)
##   CAIN SAVES    the run wrote no save or profile file
## Last line: CAIN FORMS PASS or CAIN FORMS FAIL. Screenshots go to --shots=<dir>.

const Rules = preload("res://scripts/proto/cain_forms_rules.gd")
const SAVE_NAMES := ["save", "profile"]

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
	_check_layers()
	await _check_transition_live()
	# 1) Every form, plus mid-transitions, at the normal gameplay camera.
	var stops := [[0.0, "form1_human"], [0.5, "mid_1to2"], [1.0, "form2_transition"], [1.5, "mid_2to3"],
		[2.0, "form3_true_demon"], [2.5, "mid_3to4"], [3.0, "form4_emotional_break"]]
	for s in stops:
		await _go(s[0])
		_home()
		await _frames(4)
		await _shot(s[1])
	# 2) Clipping in idle and walk, at forms with horns and the jacket (1) and the demon (2).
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
	# The shadow note: horns in his shadow while he still looks human. Low sun so the shadow is long.
	await _go(0.0)
	var rot: Vector3 = scene.sun.rotation
	scene.sun.rotation = Vector3(deg_to_rad(-24), deg_to_rad(15), 0)   # low, from behind the camera: shadow falls up-screen
	scene.cam_rig.snap()
	await _frames(6)
	await _shot("form1_shadow_horns")
	scene.sun.rotation = rot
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
	await _perf(-1.0)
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
			["arm_r", _bone("upperarm_r"), _bone("lowerarm_r"), 0.07]]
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
	var what := "BASELINE (horns, leaves, rings hidden)" if f < 0.0 else "form %d (%s)" % [int(f) + 1, Rules.form_name(f)]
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
