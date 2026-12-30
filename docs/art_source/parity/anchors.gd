extends SceneTree
func _initialize(): _run.call_deferred()
func _p(v: Vector3) -> String: return "%.4f %.4f %.4f" % [v.x, v.y, v.z]
func _run():
	var save = root.get_node("Save"); save.path="user://an.json"
	var S = load("res://tests/wide_screens.gd")
	for place in ["pews","casino","quarry","ballroom","nursery","price","lair"]:
		save.clear(); root.get_node("Profile").path="user://anp.json"; root.get_node("Profile").reset(); S.rich_profile()
		var host := Control.new(); root.add_child(host)
		var g = S.game(host, place)
		var a = g.arena
		await process_frame
		for prop in a.get_property_list():
			if not (prop.usage & PROPERTY_USAGE_SCRIPT_VARIABLE): continue
			var v = a.get(prop.name)
			var list = v if v is Array else ([v] if v is Node3D else (v.values() if v is Dictionary else []))
			for i in list.size():
				var n = list[i]
				if n is Object and is_instance_valid(n) and n is Node3D and n.is_inside_tree() and not n is Camera3D:
					if n is CharacterBody3D: continue
					print("A %s %s[%d] %s" % [place, prop.name, i, _p(n.global_position)])
		if a.has_node("CollectionPlate"): print("A pews plate ", _p(a.get_node("CollectionPlate").global_position))
		host.free(); await process_frame
	quit()
