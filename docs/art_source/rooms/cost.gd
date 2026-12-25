extends SceneTree
func _initialize() -> void: _run.call_deferred()
func m() -> String:
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	return "%d tris %d calls" % [RenderingServer.get_rendering_info(0+RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)]
func _run() -> void:
	root.get_node("Save").path="user://c.json"; root.get_node("Save").write({"where":"pews"}); root.get_node("Profile").path="user://cp.json"; root.get_node("Profile").reset()
	var g: Control = load("res://scenes/game.tscn").instantiate(); root.add_child(g); current_scene=g; await process_frame; paused=false
	for s in g.get_children(): if s.is_in_group("sheet"): s.free()
	var ar=g.arena; ar.hero.global_position=Vector3(-.4,0.02,-4.6)
	ar.rig.snap()
	for f in ar._foes: f.actor.process_mode=4
	ar.dummy.process_mode=4
	for i in 14: await process_frame
	print("ALL ", await m())
	var groups := {"hero":[ar.hero],"boss":[ar.dummy],"foes":ar._foes.map(func(f): return f.actor),"fox":[ar.fox]}
	for c in ar.get_node("PaintedRoom").get_children():
		var k: String = "light "+c.name if c is Light3D else str(c.mesh.resource_name)+str(c.name).rstrip("0123456789")
		groups[k]=groups.get(k,[])+[c]
	for k in groups:
		for n in groups[k]: n.visible=false
		print("without ",k," x",groups[k].size()," ", await m())
		for n in groups[k]: n.visible=true
	quit()
