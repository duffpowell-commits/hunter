extends SceneTree
## A speech as a player sees it, in the real game (the fight opened the way AMBUSH opens it): stills, or a film's frames.
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 --resolution 1560x720 \
##     --fixed-fps 60 --script tools/render_speech.gd -- OUT_DIR stills 1.0,4.0 [low|high] [shot,shot]
##   ... --fixed-fps 24 ... -- OUT_DIR film 1.5 [low|high] [shot,shot]
## stills = seconds into each shot. film = every frame at 24 a second, with that many seconds of the hunt before (shot
## -1) and after (shot 99); naming shots films only those, so a few copies can share the work.

func _initialize() -> void:
	_run.call_deferred()


func _snap(path: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(path, 0.92)


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var film: bool = a[1] == "film"
	DirAccess.make_dir_recursive_absolute(a[0])
	var prof := root.get_node("Profile")
	prof.path = "user://render_speech.json"
	prof.reset()
	root.get_node("Save").path = "user://render_speech_run.json"
	root.get_node("Save").clear()
	root.get_node("Settings").values["low_graphics"] = a.size() > 3 and a[3] == "low"
	var only: Array = Array(a[4].split(",")).map(func(v): return int(v)) if a.size() > 4 else range(-1, 100)
	var g: Control = load("res://scenes/game.tscn").instantiate()
	root.add_child(g)
	current_scene = g
	for i in 40:
		await process_frame
	var arena = g.arena
	arena.hero.global_position = arena.dummy.global_position + Vector3(-0.4, 0.05, 2.4)
	arena.hero.set_crouch(true)
	arena.sneak = true
	arena.rules.studied = 100.0
	arena.rig.snap()
	var around := int(float(a[2]) * 24.0) if film else 4
	for i in around:
		await process_frame
		if film and -1 in only:
			await _snap("%s/-1_%04d.jpg" % [a[0], i])
	g._context_action()
	var speech = arena.speech
	for n in speech.stage.shots.size():
		if not n in only:
			continue
		if n > 0 and speech.stage.i != n:
			speech._shot(n)
		if film:
			var f := 0
			while arena.in_speech() and speech.stage.i == n:
				await process_frame
				if arena.in_speech() and speech.stage.i == n:
					await _snap("%s/%02d_%04d.jpg" % [a[0], n, f])
					f += 1
			continue
		for w in a[2].split(","):
			while arena.in_speech() and speech.stage.i == n and speech.stage.t < float(w):
				await process_frame
			if arena.in_speech() and speech.stage.i == n:
				await _snap("%s/%d_%s.jpg" % [a[0], n, w])
	if film and 99 in only:
		if arena.in_speech():
			speech.finish()
		for i in around:
			await process_frame
			await _snap("%s/99_%04d.jpg" % [a[0], i])
	quit()
