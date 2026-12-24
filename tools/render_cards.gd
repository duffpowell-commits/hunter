extends SceneTree
## Pictures behind the four opening cards, staged in the game's own rooms with its own people.
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 \
##     --script tools/render_cards.gd -- [1,2,3,4]     -> assets/art/cards/<n>.jpg   (re-import after)
## card -> [place, who's in it {name: [x, z, heading]}, camera from, camera to, fov]

const CARDS := {
	"1": ["nursery", {}, Vector3(3.2, 1.9, -0.6), Vector3(5.7, 0.35, -2.9), 34.0],
	"2": ["price", {"boss": [0.0, -6.2, 0.10]}, Vector3(-1.15, 1.45, -3.2), Vector3(0.35, 1.25, -6.6), 34.0],
	"3": ["casino", {"hero": [0.9, 0.6, 2.6], "fox": [1.75, 0.9]}, Vector3(-0.9, 1.5, 3.4), Vector3(0.5, 1.15, -1.0), 38.0],
	"4": ["pews", {"boss": [0.0, -7.4, 0.0]}, Vector3(0.9, 1.1, -0.9), Vector3(-0.2, 1.35, -8.0), 36.0],
}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute("res://assets/art/cards")
	var save: Node = root.get_node("Save")
	save.path = "user://render_cards.json"
	root.get_node("Profile").path = "user://render_cards_profile.json"
	root.get_node("Profile").reset()
	for id: String in (a[0].split(",") if a.size() > 0 else PackedStringArray(CARDS.keys())):
		var c: Array = CARDS[id]
		save.clear()
		save.write({"where": c[0]})
		var g: Control = load("res://scenes/game.tscn").instantiate()
		root.add_child(g)
		current_scene = g
		await process_frame
		for s in g.get_children():
			if s.is_in_group("sheet"):
				s.free()
		paused = false
		var ar: Node = g.arena
		ar.set_process(false)
		for f in ar._foes:
			f.actor.visible = false
		for l in ar.find_children("*", "Label3D", true, false):
			l.visible = false
		var who: Dictionary = c[1]
		for pair in [["hero", ar.hero], ["boss", ar.dummy]]:
			var p: Node3D = pair[1]
			p.visible = who.has(pair[0])
			if p.visible:
				p.guard = false
				p.look_target = null
				p.global_position = Vector3(who[pair[0]][0], 0.02, who[pair[0]][1])
				p.heading = who[pair[0]][2]
				p.model.rotation.y = p.heading
		for bar in ar.find_children("HPBar", "", true, false):
			bar.visible = false
		ar.fox.visible = who.has("fox")
		if who.has("fox"):
			ar.fox.global_position = Vector3(who.fox[0], 0.0, who.fox[1])
			ar.fox.set_process(false)
			ar.fox.set_physics_process(false)
		for i in 50:
			await physics_frame
		var vp := SubViewport.new()
		vp.size = Vector2i(1560, 720)
		vp.msaa_3d = Viewport.MSAA_4X
		vp.world_3d = ar.get_viewport().world_3d
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(vp)
		var cam := Camera3D.new()
		cam.fov = c[4]
		vp.add_child(cam)
		cam.position = c[2]
		cam.look_at(c[3])
		cam.current = true
		for i in 4:
			for l in ar.find_children("*", "Label3D", true, false):
				l.text = ""
			await process_frame
		await RenderingServer.frame_post_draw
		var im := vp.get_texture().get_image()
		im.save_jpg("res://assets/art/cards/%s.jpg" % id, 0.82)
		print("CARD ", id)
		vp.free()
		g.free()
	save.clear()
	quit()
