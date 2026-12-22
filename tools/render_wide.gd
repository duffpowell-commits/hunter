extends SceneTree
## Draws every screen in tests/wide_screens.gd at the window's own size, one PNG each.
##   xvfb-run -a -s "-screen 0 3200x1500x24" godot --path . --rendering-driver opengl3 --resolution 1560x720 \
##     --script tools/render_wide.gd -- OUT_DIR [name,name,...] [text_size] [left]
## 1560x720 is the shape of Duff's phone (19.5:9), 1280x720 is 16:9.

const Screens = preload("res://tests/wide_screens.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var out := a[0]
	DirAccess.make_dir_recursive_absolute(out)
	var st: Node = root.get_node("Settings")
	var save: Node = root.get_node("Save")
	save.path = "user://render_wide.json"
	var prof: Node = root.get_node("Profile")
	prof.path = "user://render_wide_profile.json"
	st.values["text_size"] = int(a[2]) if a.size() > 2 else 1
	st.values["left_handed"] = a.size() > 3 and a[3] == "left"
	var all := Screens.all()
	var only := a[1].split(",") if a.size() > 1 and a[1] != "" else PackedStringArray(all.keys())
	for name: String in only:
		save.clear()
		prof.reset()
		Screens.rich_profile()
		var host := Control.new()
		host.set_anchors_preset(Control.PRESET_FULL_RECT)
		root.add_child(host)
		all[name].call(host)
		await process_frame
		await process_frame
		Screens.settle(host, name)
		await create_timer(0.5).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s.png" % [out, name.replace(" ", "_")])
		print("RENDER ", name)
		host.free()
		root.get_node("Subs").clear()
		await process_frame
	save.clear()
	quit()
