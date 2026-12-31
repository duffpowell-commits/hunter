extends SceneTree
## Takes the title picture: Cain close up in the painted Pews, with the full-detail model that never ships.
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 --resolution 640x360 \
##     --script tools/render_title.gd -- OUT.png body.glb head.glb [w h]
## He stands square to the camera with both arms a little out: in his fighting stance the far shoulder went behind
## his collar, and it read as missing (Duff, Dec 30 2026).

const Paint = preload("res://scripts/paint.gd")

const FACING := 0.74
## bone, axis (his own left, up, forward), radians. In order, each on top of the last.
const POSE := [
	["neck_01", Vector3.UP, -0.24], ["Head", Vector3.UP, -0.30],
	["clavicle_l", Vector3.BACK, 0.05], ["clavicle_r", Vector3.BACK, -0.07],
	["upperarm_l", Vector3.BACK, -0.01], ["upperarm_r", Vector3.BACK, 0.03],
]


## Turns one bone, and all that hangs from it, about an axis of the body.
func _turn(sk: Skeleton3D, bone: String, axis: Vector3, angle: float) -> void:
	var i := sk.find_bone(bone)
	var to := sk.global_basis.orthonormalized().inverse() * (Basis(Vector3.UP, FACING) * axis)
	var pose := sk.get_bone_global_pose(i)
	pose.basis = Basis(to.normalized(), angle) * pose.basis
	var up := sk.get_bone_parent(i)
	sk.set_bone_pose_rotation(i, (sk.get_bone_global_pose(up).basis.inverse() * pose.basis).get_rotation_quaternion())


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	root.get_node("Save").path = "user://rt.json"
	root.get_node("Profile").path = "user://rtp.json"
	root.get_node("Profile").reset()
	root.get_node("Save").write({"where": "pews"})
	var g: Control = load("res://scenes/game.tscn").instantiate()
	root.add_child(g)
	current_scene = g
	await process_frame
	for s in g.get_children():
		if s.is_in_group("sheet"):
			s.free()
	paused = false
	var ar: Node = g.arena
	for f in ar._foes:
		f.actor.visible = false
	ar.dummy.visible = false
	var h: Node = ar.hero
	h.global_position = Vector3(0.0, 0.02, -2.0)
	h.heading = 0.32
	h.model.rotation.y = 0.32
	ar.fox.visible = false
	ar.set_process(false)                  # nobody to fight: he lowers his hands
	h.guard = false
	for w in ar.get_node("PaintedRoom").get_children():
		if str(w.name).begins_with("Wall"):
			w.material_override.set_shader_parameter("amb", 0.45)
			w.material_override.set_shader_parameter("gain", 0.8)
	for i in 60:
		await physics_frame
	ar.hero_body.mesh.visible = false
	for path in [a[1], a[2]]:
		var doc := GLTFDocument.new()
		var st := GLTFState.new()
		doc.append_from_file(path, st)
		var n := doc.generate_scene(st)
		var mi: MeshInstance3D = n.find_children("*", "MeshInstance3D", true, false)[0]
		mi.get_parent().remove_child(mi)
		h.skeleton.add_child(mi)
		mi.skeleton = NodePath("..")
		mi.transform = Transform3D()
		mi.layers = 3
		mi.material_override = Paint.material(mi.mesh, {"amb": 0.5, "amb_up": "b8b2ac", "amb_dn": "2a221e", "rim": 1.5, "rim_color": "ffb45a"})
	var sk: Skeleton3D = h.skeleton
	var stood: Array = []                  # as he's drawn: the solvers' work is gone from the bones between frames
	sk.skeleton_updated.connect(func(): stood.assign(range(sk.get_bone_count()).map(func(i): return sk.get_bone_pose(i))))
	await process_frame
	await process_frame
	h.set_physics_process(false)
	h.set_process(false)
	for m in h.find_children("*", "AnimationMixer", true, false):
		m.active = false
	h.model.rotation.y = FACING
	for m in sk.find_children("*", "SkeletonModifier3D", true, false):
		m.active = false
	for i in stood.size():
		sk.set_bone_pose(i, stood[i])
	for arm in ["upperarm_l", "upperarm_r"]:           # the collar is as wide as he is: his shoulders show past it
		sk.set_bone_pose_position(sk.find_bone(arm), sk.get_bone_pose_position(sk.find_bone(arm)) * 1.1)
	for t: Array in POSE:
		_turn(sk, t[0], t[1], t[2])
	var warm := OmniLight3D.new()
	warm.light_color = Color("ffb45a")
	warm.light_energy = 2.2
	warm.omni_range = 4.0
	warm.position = h.global_position + Vector3(-1.1, 1.75, -0.9)
	ar.add_child(warm)
	var key := OmniLight3D.new()
	key.light_color = Color("ffe6c8")
	key.light_energy = 1.5
	key.omni_range = 3.5
	key.position = h.global_position + Vector3(1.0, 2.1, 1.2)
	ar.add_child(key)
	var vp := SubViewport.new()
	vp.size = Vector2i(int(a[3]), int(a[4])) if a.size() > 4 else Vector2i(1560, 720)
	vp.msaa_3d = Viewport.MSAA_4X
	vp.world_3d = root.world_3d
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var cam := Camera3D.new()
	cam.fov = 24
	vp.add_child(cam)
	cam.current = true
	cam.look_at_from_position(h.global_position + Vector3(0.84, 1.42, 2.30), h.global_position + Vector3(0.47, 1.345, 0))
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png(a[0])
	quit()
