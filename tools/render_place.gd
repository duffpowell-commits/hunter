extends SceneTree
## Stills of a place in the real game, through the game's own camera and buttons.
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 --resolution 1560x720 \
##     --fixed-fps 60 --script tools/render_place.gd -- OUT_DIR PLACE x,z[,heading];x,z;... [hud|nohud] [low|high] [corruption] [full]
## PLACE = where the run save is (pews, lair, casino, quarry...). Prints triangles and draw calls.


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(a[0])
	var save: Node = root.get_node("Save")
	save.path = "user://render_place.json"
	root.get_node("Profile").path = "user://render_place_profile.json"
	root.get_node("Profile").reset()
	if a.size() > 5:
		root.get_node("Profile").data.corruption = int(a[5])
	if a.size() > 6 and a[6] == "full":              # the lair with everything in it
		var d: Dictionary = root.get_node("Profile").data
		d.wall = ["vesper", "gus", "rook", "ines", "hollis", ""]
		d.parts = 30
		d.equipped = ["vesper", "gus"]
		d.traps = ["glass_trap", "", "glass_trap"]
		d.furfur = "caged"
	root.get_node("Settings").values["low_graphics"] = a.size() > 4 and a[4] == "low"
	preload("res://scripts/quality.gd").restore(self)
	root.msaa_3d = Viewport.MSAA_2X
	save.clear()
	save.write({"where": a[1]})
	var g: Control = load("res://scenes/game.tscn").instantiate()
	root.add_child(g)
	current_scene = g
	await process_frame
	for s in g.get_children():
		if s.is_in_group("sheet"):
			s.free()
	paused = false
	if a.size() > 3 and a[3] == "nohud":
		for c in g.get_children():
			if c is CanvasItem:
				c.visible = false
		root.get_node("Subs").process_mode = Node.PROCESS_MODE_DISABLED
	var ar: Node = g.arena
	var n := 0
	for spot in a[2].split(";"):
		var v := spot.split_floats(",")
		ar.hero.global_position = Vector3(v[0], 0.02, v[1])
		ar.hero.heading = v[2] if v.size() > 2 else 0.4
		ar.hero.model.rotation.y = ar.hero.heading
		if ar.fox != null:
			ar.fox.place_behind()
		ar.rig.snap()
		for i in 14:
			await process_frame
		ar.rig.snap()
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s_%d.png" % [a[0], a[1], n])
		print("PLACE %s %d tris %d calls %d texMB %.1f" % [a[1], n, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576.0])
		n += 1
	save.clear()
	quit()
