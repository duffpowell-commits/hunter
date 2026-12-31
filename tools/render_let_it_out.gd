extends SceneTree
## Preview render of Cain's LET IT OUT transformation clip (assets/anims/cain_let_it_out.glb) from
## Hunter's camera (camera_rig.gd: pitch 50, fov 45), 720x1280. Writes one PNG per frame at 30 fps.
##   xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 720x1280 \
##     --script tools/render_let_it_out.gd -- <out_dir> [distance=7.5] [pitch=50] [yaw=30]
## The clip is pure skeleton motion. Horns, tint, rim and the ember burst are game-side state
## switches driven by the timing map below (the AnimationTree fires them at these frames).
const C3D := preload("res://scripts/character3d.gd")
# Timing map: data/anim_events.json "cain_let_it_out" (the same frames the AnimationTree fires).
var CLIP := ""
var CLIP_FPS := 24.0
var HORNS_FRAME := 0        # horns start to break through (grow to full by HORNS_FULL)
var HORNS_FULL := 0
var DEMON_FRAME := 0        # LET IT OUT: ember burst, demon tint + rim
var END_FRAME := 0

var horns: Node3D
var embers: CPUParticles3D
var flash: OmniLight3D
var mats: Array[ShaderMaterial] = []


func _initialize() -> void:
	var ev: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/anim_events.json")).cain_let_it_out
	CLIP = ev.clip
	CLIP_FPS = float(ev.fps)
	HORNS_FRAME = int(ev.horns[0])
	HORNS_FULL = int(ev.horns_full)
	DEMON_FRAME = int(ev.demon[0])
	END_FRAME = int(ev.frames)
	var args := OS.get_cmdline_user_args()
	var out_dir: String = args[0]
	var dist := float(args[1]) if args.size() > 1 else 7.5
	var pitch := float(args[2]) if args.size() > 2 else 50.0
	var yaw := float(args[3]) if args.size() > 3 else 30.0
	DirAccess.make_dir_recursive_absolute(out_dir)
	await process_frame
	var w := Node3D.new()
	root.add_child(w)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("26252b")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("5d6470")
	w.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 25, 0)
	sun.light_color = Color("f0d2a0")
	w.add_child(sun)
	var floor_mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(14, 14)
	floor_mi.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color("3b3a40")
	floor_mi.material_override = fm
	w.add_child(floor_mi)

	var model: Node3D = (load(str(ev.file)) as PackedScene).instantiate()
	w.add_child(model)
	model.rotation.y = deg_to_rad(yaw)        # 30 = three-quarter to the camera
	mats = C3D.apply_toon(model, Color.WHITE, 1.4, 3.0)
	var skel: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
	_build_horns(skel)
	_build_embers(skel, w)
	var ap: AnimationPlayer = model.find_children("*", "AnimationPlayer", true, false)[0]
	ap.play(CLIP)
	ap.speed_scale = 0.0

	var cam := Camera3D.new()
	cam.fov = 45.0
	w.add_child(cam)
	var p := deg_to_rad(pitch)
	var look := Vector3(0, 1.0, 0)
	cam.position = look + Vector3(0, sin(p), cos(p)) * dist
	cam.look_at(look)
	cam.make_current()

	var n := int(ceil(END_FRAME / CLIP_FPS * 30.0)) + 15     # + half a second of hold
	var fired := false
	for i in n:
		var t := minf(i / 30.0, END_FRAME / CLIP_FPS)
		var f := t * CLIP_FPS
		ap.seek(t, true)
		_state(f)
		if f >= DEMON_FRAME and not fired:
			fired = true
			embers.restart()
			embers.emitting = true
		flash.light_energy = maxf(0.0, 6.0 * (1.0 - (f - DEMON_FRAME) / 10.0)) if f >= DEMON_FRAME else 0.0
		await process_frame
		await process_frame
		root.get_texture().get_image().save_png("%s/f_%03d.png" % [out_dir, i])
	print("RENDER LET IT OUT PASS (%d frames, distance %.1f)" % [n, dist])
	quit()


## HUMAN (white, home rim) -> HORNS (grow 30..44) -> DEMON (HELLMOUTH tint ffb0a0, hot rim).
func _state(f: float) -> void:
	var hs := clampf((f - HORNS_FRAME) / float(HORNS_FULL - HORNS_FRAME), 0.0, 1.0)
	horns.visible = hs > 0.01
	horns.scale = Vector3.ONE * maxf(hs, 0.01)
	var d := clampf((f - DEMON_FRAME) / 4.0, 0.0, 1.0)
	for m in mats:
		m.set_shader_parameter("albedo", Color.WHITE.lerp(Color("ffb0a0"), d))
		m.set_shader_parameter("rim_strength", lerpf(1.4, 3.2, d) + (0.8 * hs if d == 0.0 else 0.0))


## Same horns as hunt_arena.gd _set_horns (a BoneAttachment3D on Head, two toon cones).
func _build_horns(skel: Skeleton3D) -> void:
	var att := BoneAttachment3D.new()
	att.bone_name = "Head"
	skel.add_child(att)
	horns = att
	for side in [-1.0, 1.0]:
		var horn := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 0.045
		cone.height = 0.22
		cone.radial_segments = 8
		horn.mesh = cone
		var t := ShaderMaterial.new()
		t.shader = C3D.TOON
		t.set_shader_parameter("albedo", Color("2a1414"))
		horn.material_override = t
		horn.position = Vector3(side * 0.07, 0.17, 0.02)
		horn.rotation = Vector3(-0.35, 0, -side * 0.45)
		att.add_child(horn)


func _build_embers(skel: Skeleton3D, w: Node3D) -> void:
	var att := BoneAttachment3D.new()
	att.bone_name = "spine_03"
	skel.add_child(att)
	embers = CPUParticles3D.new()
	embers.emitting = false
	embers.one_shot = true
	embers.explosiveness = 0.95
	embers.amount = 90
	embers.lifetime = 1.1
	embers.direction = Vector3(0, 1, 0)
	embers.spread = 180.0
	embers.initial_velocity_min = 2.5
	embers.initial_velocity_max = 5.5
	embers.gravity = Vector3(0, -2.0, 0)
	embers.damping_min = 2.0
	embers.damping_max = 4.0
	embers.scale_amount_min = 0.6
	embers.scale_amount_max = 1.4
	var q := QuadMesh.new()
	q.size = Vector2(0.06, 0.06)
	var em := StandardMaterial3D.new()
	em.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	em.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	em.albedo_color = Color(1.0, 0.45, 0.08)
	q.material = em
	embers.mesh = q
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.85, 0.3))
	grad.set_color(1, Color(0.8, 0.1, 0.02, 0.0))
	embers.color_ramp = grad
	att.add_child(embers)
	flash = OmniLight3D.new()
	flash.light_color = Color(1.0, 0.45, 0.1)
	flash.omni_range = 4.0
	flash.light_energy = 0.0
	att.add_child(flash)
