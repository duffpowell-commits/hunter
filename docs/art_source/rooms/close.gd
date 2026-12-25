extends SceneTree
func _initialize() -> void: _go.call_deferred()
func _go() -> void:
	var a := OS.get_cmdline_user_args(); var save: Node = root.get_node("Save"); save.path = "user://cl.json"; root.get_node("Profile").path = "user://clp.json"; root.get_node("Profile").reset()
	for w in a[1].split(","):
		save.clear(); save.write({"where": w})
		var g: Control = load("res://scenes/game.tscn").instantiate(); root.add_child(g); current_scene = g; await process_frame
		for s in g.get_children():
			if s.is_in_group("sheet"): s.free()
			elif s is CanvasItem and not s is SubViewportContainer: s.visible = false
		paused = false
		var ar: Node = g.arena; ar.set_process(false); ar.set_physics_process(false); ar.hero.visible = false; ar.fox.visible = false
		var list: Array = [ar.dummy]; for f in ar._foes: list.append(f.actor)
		var names := {}; var line: Array = []
		for p in list:
			if names.has(p.name.rstrip("0123456789")): p.visible = false; continue
			names[p.name.rstrip("0123456789")] = 1; line.append(p)
		var vp := SubViewport.new(); vp.size = Vector2i(900, 420); vp.msaa_3d = Viewport.MSAA_4X; vp.world_3d = ar.get_viewport().world_3d; vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; root.add_child(vp)
		var cam := Camera3D.new(); cam.fov = 34; vp.add_child(cam); cam.position = Vector3(0, 2.3, 7.2); cam.look_at(Vector3(0, .85, 3)); cam.current = true
		for pose in ["idle", "swing", "dead"]:
			for i in line.size():
				var p = line[i]; p.global_position = Vector3((i - (line.size()-1)/2.0) * 1.5, .02, 3.0); p.heading = .25; p.model.rotation.y = .25; p.look_target = null; p.guard = pose != "idle"
				if pose == "swing": p.act("enemy_swing")
				if pose == "dead": p.die(Vector3(0, 1, -2))
			for i in (24 if pose != "dead" else 100): await physics_frame
			for l in ar.find_children("*", "Label3D", true, false): l.visible = false
			await process_frame; await RenderingServer.frame_post_draw
			vp.get_texture().get_image().save_png("%s/%s_%s.png" % [a[0], w, pose]); print("CLOSE ", w, " ", pose, " ", line.size())
		vp.free(); g.free()
	quit()
