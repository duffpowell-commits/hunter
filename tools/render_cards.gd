extends SceneTree
## Pictures behind the four opening cards and the endings, staged in the game's own rooms with its own people.
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 \
##     --script tools/render_cards.gd -- [1,2,..,end_desk]     -> assets/art/cards/<name>.jpg   (re-import after)
## card -> [place, who's in it {name: [x, z, heading]}, camera from, camera to, fov, what they do (optional)]
## Which ending shows which: data/endings.json "art".

const CARDS := {
	"1": ["nursery", {}, Vector3(3.2, 1.9, -0.6), Vector3(5.7, 0.35, -2.9), 34.0],
	"2": ["price", {"boss": [0.0, -6.2, 0.10]}, Vector3(-1.2, 1.35, -2.75), Vector3(0.35, 0.66, -6.6), 36.0],
	"3": ["casino", {"hero": [0.9, 0.6, 2.6], "fox": [1.75, 0.9]}, Vector3(-0.9, 1.5, 3.4), Vector3(0.5, 1.15, -1.0), 38.0],
	"4": ["pews", {"boss": [0.0, -7.4, 0.0]}, Vector3(0.8, 1.15, -2.2), Vector3(-0.15, 0.62, -8.0), 36.0],
	"end_office": ["price", {}, Vector3(0.0, 1.7, 3.0), Vector3(0.0, 1.2, -8.0), 40.0],
	"end_desk": ["price", {}, Vector3(1.5, 1.75, -4.9), Vector3(-0.1, 0.8, -7.2), 34.0],
	"end_price": ["price", {"boss": [0.2, -6.0, 0.3], "hero": [-1.35, -3.7, 2.9]}, Vector3(-0.35, 1.6, -1.2), Vector3(-0.1, 1.2, -6.4), 34.0],
	"end_down": ["price", {"boss": [-0.55, -5.0, 1.75], "hero": [0.35, -6.2, -0.1]}, Vector3(1.4, 1.35, -1.9), Vector3(-0.1, 0.62, -6.0), 36.0, {"boss": "die"}],
	"end_partner": ["price", {"hero": [0.0, -8.15, 0.0]}, Vector3(-0.8, 1.35, -4.3), Vector3(0.1, 1.2, -8.2), 34.0],
	"end_cain": ["price", {"hero": [0.35, -5.6, 0.25]}, Vector3(-0.45, 1.45, -3.0), Vector3(0.12, 1.12, -5.7), 34.0],
	"end_files": ["price", {"hero": [-3.1, -7.0, -2.75]}, Vector3(-1.2, 1.5, -4.6), Vector3(-3.6, 1.25, -7.8), 38.0],
	"end_home": ["lair", {"hero": [0.5, 1.2, 0.5], "fox": [1.4, 1.5]}, Vector3(-1.6, 1.5, 4.6), Vector3(0.7, 0.8, 0.6), 38.0],
	"end_door": ["lair", {"hero": [0.2, -6.6, 3.1]}, Vector3(0.9, 1.5, -2.6), Vector3(0.0, 1.2, -8.6), 36.0],
}


const FACES := "res://assets/art/cards/faces.json"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var faces: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FACES)) if FileAccess.file_exists(FACES) else {}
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
		for mark in ar.find_children("*", "MeshInstance3D", true, false):      # "stand here" rings and arrows are the game's, not the place's
			if mark.mesh is QuadMesh:
				mark.layers = 0
		if ar._pickup != null:
			ar._pickup.visible = false
		ar.fox.visible = who.has("fox")
		if who.has("fox"):
			ar.fox.global_position = Vector3(who.fox[0], 0.0, who.fox[1])
			ar.fox.set_process(false)
			ar.fox.set_physics_process(false)
		for w: String in (c[5] if c.size() > 5 else {}):
			var p: Node3D = ar.hero if w == "hero" else ar.dummy
			if c[5][w] == "die":
				p.use_ragdoll = false
				p.die(Vector3.ZERO)
			else:
				p.act(c[5][w])
		for i in 90:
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
		# Where each face landed, as parts of the picture: [middle x, middle y, half height]. A test keeps the words off them.
		var seen := []
		for p: Node3D in [ar.hero, ar.dummy]:
			if p.visible:
				var i: int = p.skeleton.find_bone("Head")
				var head: Vector3 = p.skeleton.global_transform * p.skeleton.get_bone_global_pose(i).origin + Vector3(0, 0.09, 0)
				if (cam.global_position - head).dot(p.model.global_basis.z) > 0.0 and not cam.is_position_behind(head):      # facing us
					var at := cam.unproject_position(head)
					var tall := at.distance_to(cam.unproject_position(head + cam.global_basis.y * 0.17))
					seen.append([snappedf(at.x / vp.size.x, 0.001), snappedf(at.y / vp.size.y, 0.001), snappedf(tall / vp.size.y, 0.001)])
		faces[id] = seen
		print("CARD ", id)
		vp.free()
		g.free()
	save.clear()
	FileAccess.open(FACES, FileAccess.WRITE).store_string(JSON.stringify(faces, "  ") + "\n")
	quit()
