extends SceneTree
## The faces in the dialogue box, shot from the painted people themselves (data/people.json).
##   xvfb-run -a -s "-screen 0 800x600x24" godot --path . --rendering-driver opengl3 \
##     --script tools/render_portraits.gd -- [who,who,...]     -> assets/art/faces/<who>.jpg
## Re-import after. Run again when a head changes.
## The bosses' faces (Dec 24, 2026) were shot this way from finer versions of the same heads (about 40,000 triangles,
## 2048 textures) that don't ship, so by default this only shoots Cain: naming a boss would swap his face for the light one.

const PaintedBody := preload("res://scripts/painted_body.gd")
const WHO := ["cain"]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute("res://assets/art/faces")
	var vp := SubViewport.new()
	vp.size = Vector2i(512, 512)
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.background_mode = Environment.BG_COLOR
	we.environment.background_color = Color("14141a")
	vp.add_child(we)
	for l in [[Vector3(-35, -40, 0), Color("ffdcb0"), 1.5], [Vector3(-10, 130, 0), Color("8fa8e0"), 1.1]]:
		var d := DirectionalLight3D.new()
		d.rotation_degrees = l[0]
		d.light_color = l[1]
		d.light_energy = l[2]
		vp.add_child(d)
	var ground := StaticBody3D.new()       # something to stand on
	ground.collision_layer = 3
	var cs := CollisionShape3D.new()
	cs.shape = WorldBoundaryShape3D.new()
	ground.add_child(cs)
	vp.add_child(ground)
	var cam := Camera3D.new()
	cam.fov = 20
	vp.add_child(cam)
	for id: String in (a[0].split(",") if a.size() > 0 else PackedStringArray(WHO)):
		var c = load("res://scripts/character3d.gd").new()
		vp.add_child(c)
		var body: Node = PaintedBody.dress(c, id)
		if body == null:
			print("NO MODEL ", id)
			c.free()
			continue
		c.heading = -0.35
		c.model.rotation.y = -0.35
		for i in 30:
			await physics_frame
		var head: Vector3 = (c.skeleton.global_transform * c.skeleton.get_bone_global_pose(c.skeleton.find_bone("Head"))).origin
		cam.position = head + Vector3(0, 0.12, 0.98)
		cam.look_at(head + Vector3(0, 0.07, 0))
		for i in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		var im := vp.get_texture().get_image()
		im.resize(256, 256, Image.INTERPOLATE_LANCZOS)
		im.save_jpg("res://assets/art/faces/%s.jpg" % id, 0.88)
		print("FACE ", id)
		c.free()
	quit()
