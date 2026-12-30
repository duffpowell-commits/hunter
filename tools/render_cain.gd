extends SceneTree
## Films Cain doing every move in the real game: the game's own camera, and a close one beside it.
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 --resolution 1560x720 \
##     --fixed-fps 60 --script tools/render_cain.gd -- OUT_DIR [form] [move,move,...] [pews|lair|price...]
## Writes OUT_DIR/<form>_<move>_<n>.png (close) and <form>_<move>_game.png, and prints how far his
## feet and hips are from the floor in each, so a broken body shows up in numbers too.

const MOVES := {                       # name -> [what to do, frames to run, frames to keep]
	"idle": [40, [30]], "walk": [60, [40, 50]], "run": [70, [50, 58, 66]], "sneak": [60, [44, 56]],
	"punch": [26, [6, 12, 20]], "cross": [30, [8, 16, 26]], "hook": [34, [8, 18, 28]],
	"heavy": [50, [8, 24, 40]], "lunge": [40, [6, 14, 30]], "spin": [44, [8, 20, 34]],
	"launcher": [60, [10, 24, 44]], "slash_a": [40, [8, 18, 30]], "slash_b": [40, [8, 18, 30]],
	"slash_c": [40, [8, 18, 30]], "dodge": [60, [8, 18, 28, 44]], "jump": [50, [8, 22, 40]],
	"hit_chest": [20, [6, 12]], "hit_head": [20, [6, 12]], "knockback": [150, [10, 26, 60, 100, 130]],
	"guard": [40, [30]], "takedown": [80, [8, 24, 44, 70]], "finisher": [80, [8, 20, 40, 70]], "silent": [80, [8, 24, 44, 70]], "pipe": [50, [8, 20, 40]],
	"foe_swing": [60, [10, 30, 44]], "foe_dies": [150, [20, 60, 140]], "choir_swing": [60, [10, 30, 44]], "choir_dies": [150, [20, 60, 140]],
	"flock": [30, [20]], "death": [150, [10, 30, 60, 140]], "death_low": [120, [10, 30, 60, 110]],
}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var out := a[0]
	DirAccess.make_dir_recursive_absolute(out)
	var form := a[1] if a.size() > 1 else "human"
	var only := a[2].split(",") if a.size() > 2 and a[2] != "" else PackedStringArray(MOVES.keys())
	var where := a[3] if a.size() > 3 else "pews"
	var save: Node = root.get_node("Save")
	save.path = "user://render_cain.json"
	root.get_node("Profile").path = "user://render_cain_profile.json"
	root.get_node("Profile").reset()
	for mv: String in only:
		save.clear()
		save.write({"where": where})
		var low := mv == "death_low"
		root.get_node("Settings").values["low_graphics"] = low
		var g: Control = load("res://scenes/game.tscn").instantiate()
		root.add_child(g)
		current_scene = g
		await process_frame
		for s in g.get_children():
			if s.is_in_group("sheet"):
				s.free()
		paused = false
		var ar: Node = g.arena
		ar.hero_body.wear(form)
		var h: Node3D = ar.hero
		h.global_position = Vector3(0, 0.02, 3.4)
		h.heading = 0.5
		h.model.rotation.y = 0.5
		ar.rig.snap()
		var vp := SubViewport.new()
		vp.size = Vector2i(420, 480)
		vp.msaa_3d = Viewport.MSAA_4X
		vp.world_3d = root.world_3d if ar.get_viewport() == root else ar.get_viewport().world_3d
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(vp)
		var cam := Camera3D.new()
		cam.fov = 32
		vp.add_child(cam)
		cam.current = true
		for i in 12:
			await physics_frame
		match mv:
			"idle", "guard": pass
			"walk": ar.bot_stick = Vector2(0.12, 0.25)
			"run": ar.bot_stick = Vector2(0.6, 0.8)
			"sneak": ar.sneak = true; ar.bot_stick = Vector2(0.4, 0.8)
			"jump": h.jump()
			"death", "death_low": h.die(Vector3(0, 2, 5))
			"knockback": h.hit(h.global_position + Vector3(1, 1, 2), 0.8)
			"hit_chest": h.hit(h.global_position + Vector3(0.5, 1, 1), 0.2)
			"hit_head": h.hit(h.global_position + Vector3(0.5, 1.6, 1), 0.2)
			"takedown", "finisher", "silent":  # the game's own calls, on a minion standing in front of him
				var foe: Node = ar._foes[0].actor
				foe.global_position = h.global_position + Vector3(0.6, 0, 1.1)
				for f in ar._foes: f.aggro = mv != "silent"
				if mv == "silent":
					ar.sneak = true
					h.set_crouch(true)
					for i in 20: await physics_frame
					print("SILENT ", ar.silent_kill())
				else:
					ar.combat.combo = 8 if mv == "finisher" else 5
					ar.combat._combo_t = 1.0
					print("SPEND ", ar.combo_move())
					ar.combo_action()
			"foe_swing", "foe_dies", "choir_swing", "choir_dies":
				var who: Node = ar._foes[0 if mv.begins_with("foe") else 1].actor
				h.visible = false
				who.global_position = h.global_position
				who.heading = 0.4
				who.model.rotation.y = 0.4
				if mv.ends_with("swing"):
					who.act("enemy_swing", 0.4)
				else:
					who.die(Vector3(0, 2, 5))
				h.global_position += Vector3(0, 0, 3.5)
				h = who
			"flock":
				ar._boss_move = "flock"
				ar.encounter_started = true
				ar._execute_boss_move()
				h.visible = false
				h = ar.dummy
			"pipe":
				ar._pickup.global_position = h.global_position
				await process_frame
				ar.can_pick_up = true
				ar.pick_up()
				h.act("slash_a")
			_: h.act(mv, 0.14 if mv in ["punch", "cross", "hook"] else -1.0)
		var keep: Array = MOVES[mv][1]
		for i in int(MOVES[mv][0]) + 1:
			if mv == "guard":
				h.guard = true
				h._guard_w = 1.0
			await process_frame
			var at: Vector3 = h.global_position
			var hips: Vector3 = h.skeleton.global_transform * h.skeleton.get_bone_global_pose(h.skeleton.find_bone("pelvis")).origin
			var look := Vector3(hips.x, at.y + 0.85, hips.z)
			cam.look_at_from_position(look + Vector3(0.3, 1.1, 4.0), look)
			if i in keep:
				await RenderingServer.frame_post_draw
				vp.get_texture().get_image().save_png("%s/%s_%s_%d.png" % [out, form, mv, keep.find(i)])
				if i == keep[0]:
					root.get_texture().get_image().save_png("%s/%s_%s_game.png" % [out, form, mv])
		print("MOVE ", form, " ", mv, " tris ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), " calls ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		vp.free()
		g.free()
		await process_frame
	save.clear()
	quit()
