extends SceneTree
func _initialize() -> void:
	await process_frame
	for k in 3:
		var t0 := Time.get_ticks_msec()
		var a = load("res://scripts/pews_arena.gd").new()
		root.add_child(a)
		var t1 := Time.get_ticks_msec()
		await process_frame
		var f = a.fox
		print("build ms ", t1 - t0, " fox ", f.global_position, " hero ", a.hero.global_position, " state ", f.state, " cfg ", f.cfg().run_at)
		a.set_demon_sight(true); await process_frame; a.set_demon_sight(false); await process_frame
		a.hero.global_position += Vector3(5, 0, 0)
		print("  after: ", f.goal_point().distance_to(f.global_position), " yip ", f.yip_t)
		f.yipped = true
		f._process(0.1); print("  ", f.clip, " ", f.speed, f.yip_t)
		a.free()
	quit()
