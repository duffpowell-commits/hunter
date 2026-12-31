extends SceneTree
## The endings as a player sees them: stills of every shot, or a film's frames.
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 --resolution 1560x720 \
##     --fixed-fps 60 --script tools/render_endings.gd -- OUT_DIR [ending,ending] [stills 1.0,3.0 | film 30] [low|high] [shot,shot]
## stills = seconds into each shot. film = every frame, each shot held long enough to read: give --fixed-fps the same number.

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(a[0])
	root.get_node("Profile").path = "user://render_endings.json"
	root.get_node("Settings").values["low_graphics"] = a.size() > 4 and a[4] == "low"
	root.msaa_3d = Viewport.MSAA_4X
	var only: Array = Array(a[5].split(",")).map(func(v): return int(v)) if a.size() > 5 and a[5] != "" else range(20)
	var rules := preload("res://scripts/ending_rules.gd")
	var data: Dictionary = preload("res://scripts/game_data.gd").load_json("endings")
	var film: bool = a.size() > 2 and a[2] == "film"
	var when: Array = Array((a[3] if a.size() > 3 else "1.0,4.0").split(","))
	for e: Dictionary in data.endings:
		if a.size() > 1 and a[1] != "" and not e.id in a[1].split(","):
			continue
		rules.pending = e.id
		var s: Control = load("res://scenes/ending.tscn").instantiate()
		root.add_child(s)
		current_scene = s
		await process_frame
		var frame := 0
		for n in e.shots.size():
			if n > 0:
				s.next()
			if not n in only:
				continue
			if film:
				var shot: Dictionary = e.shots[n]
				var secs: float = float(shot.dark) + 1.6 if shot.has("dark") else maxf(5.5, float(shot.cam[5]) if shot.cam.size() > 5 else 0.0)
				for f in int(secs * float(when[0])):
					await process_frame
					await RenderingServer.frame_post_draw
					root.get_texture().get_image().save_jpg("%s/%s_%04d.jpg" % [a[0], e.id, frame], 0.92)
					frame += 1
			else:
				for w in when:
					while s.stage.t < float(w):
						await process_frame
					await RenderingServer.frame_post_draw
					root.get_texture().get_image().save_jpg("%s/%s_%d_%s.jpg" % [a[0], e.id, n, w], 0.9)
		s.free()
	quit()
