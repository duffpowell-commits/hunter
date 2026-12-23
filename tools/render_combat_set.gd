extends SceneTree
## Contact sheet of Cain's combat set (data/anim_combat_set.json): every clip frozen at its most
## telling moment on the hero rig, labelled with its source pack. Usage:
##   xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1440x1800 --script tools/render_combat_set.gd -- out.png [role ...]
## Why (Dec 17 animation pass): "verify it plays" needs real engine renders saved to files
## (AGENTS.md: visual decisions need real renders), not just a test that bones moved.
const Character3D = preload("res://scripts/character3d.gd")
const GameData = preload("res://scripts/game_data.gd")
const COLS := 6
const CELL := Vector2i(240, 300)


func _initialize() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	var out := args[0]
	var data := GameData.load_json("anim_combat_set")
	data.erase("_why")
	var roles: Array = args.slice(1) if args.size() > 1 else data.keys()
	var clips: Array = []
	for r in roles:
		for c in data[r]:
			clips.append([r, c])
	var w := Node3D.new()
	root.add_child(w)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.30, 0.28, 0.31)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.55, 0.55, 0.55)
	w.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 35, 0)
	w.add_child(sun)
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.mesh = PlaneMesh.new()
	(floor_mesh.mesh as PlaneMesh).size = Vector2(4, 4)
	w.add_child(floor_mesh)
	var cain := Character3D.new()
	cain.rim = 1.4
	cain.hero_light = true
	cain.use_foot_ik = false
	w.add_child(cain)
	await process_frame
	cain.set_physics_process(false)
	cain.tree.active = false
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.fov = 40
	cam.make_current()
	root.size = CELL
	var hud := CanvasLayer.new()
	w.add_child(hud)
	var label := Label.new()
	label.position = Vector2(6, 4)
	label.add_theme_font_size_override("font_size", 15)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 4)
	hud.add_child(label)
	var sheet := Image.create(CELL.x * COLS, CELL.y * int(ceil(clips.size() / float(COLS))), false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.1, 0.1, 0.1))
	var i := 0
	for rc in clips:
		var clip: String = rc[1]
		var a: Animation = cain.anim.get_animation(clip)
		label.text = "%s\n%s" % [rc[0], clip.replace("/", "/\n")]
		cain.anim.play(clip)
		cain.anim.seek(a.length * (0.0 if rc[0] == "idle" else 0.45), true)
		cain.anim.pause()
		# Frame the body wherever the clip carried it.
		var hips := cain.skeleton.get_bone_global_pose(cain.skeleton.find_bone("pelvis")).origin
		var at := cain.model.global_transform * hips
		cam.position = at + Vector3(2.2, 0.6, 2.6)
		cam.look_at(at + Vector3(0, -0.05, 0))
		for f in 3:
			await process_frame
		var img := root.get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		sheet.blit_rect(img, Rect2i(Vector2i.ZERO, CELL), Vector2i((i % COLS) * CELL.x, (i / COLS) * CELL.y))
		print("CELL %d %s %s" % [i, rc[0], clip])
		i += 1
	sheet.save_png(out)
	print("SHEET ", out, " ", clips.size(), " clips")
	quit()
