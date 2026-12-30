extends Node
## Throwaway autoload: opens the Rook save at the normal settings (no GOD), presses the STRIKE key, and saves every frame
## round each hit, with how far the nearest fist is from Rook's nearest bone on the tick his HP drops.
var out := OS.get_environment("EVI_OUT")
var n := 0
var t := 0.0
var hp := -1.0
var next := 0.0
var hits := 0
var last := 0
var side: Camera3D
var face := Vector3.ZERO


func _ready() -> void:
	process_priority = 2000
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_node("/root/Settings").values["tier"] = 0
	get_tree().create_timer(6.0).timeout.connect(func(): get_tree().change_scene_to_file("res://scenes/game.tscn"))


func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [out, tag], 0.92)


func _tap(at: Vector2, on: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = 0
	e.position = at
	e.pressed = on
	Input.parse_input_event(e)


func _bones(who: Node) -> Dictionary:
	var sk: Skeleton3D = who.find_children("*", "Skeleton3D", true, false)[0]
	var d := {}
	for i in sk.get_bone_count():
		d[sk.get_bone_name(i)] = sk.global_transform * sk.get_bone_global_pose(i).origin
	return d


func _process(dt: float) -> void:
	var g: Node = get_tree().current_scene
	if g == null or g.get("arena") == null:
		return
	t += dt
	n += 1
	var a: Node = g.arena
	if a.hero.dead or t > 9.0 or (hits >= 6 and n > last + 10):
		print("DONE hits=%d hero_hp=%s god=%s" % [hits, a.hp, get_node("/root/DebugMenu").god_mode])
		get_tree().quit()
		return
	if t > 0.8 and not a.encounter_started and a.rules.ambush_ready():
		var amb: Rect2 = Rect2()
		for b: Button in g.find_children("*", "Button", true, false):
			if b.is_visible_in_tree() and b.text.begins_with("AMBUSH"):
				b.pressed.emit()
				print("AMBUSH %.2f" % t)
				break
	if OS.get_environment("EVI_SIDE") != "" and a.encounter_started:
		if side == null:
			side = Camera3D.new()
			side.fov = 40
			g.arena.add_child(side)
		var foe: Vector3 = a.dummy.global_position
		var mid: Vector3 = (a.hero.global_position + foe) / 2.0
		var way: Vector3 = (foe - a.hero.global_position) * Vector3(1, 0, 1)
		if way.length() > 0.05 and face == Vector3.ZERO:
			face = way.normalized().cross(Vector3.UP)
		side.global_position = mid + face * 3.4 + Vector3(0, 1.3, 0)
		side.look_at(mid + Vector3(0, 0.9, 0))
		side.current = true
		get_viewport().canvas_cull_mask = 0
	var ring: Vector2 = g.get_viewport().get_final_transform() * (g.pad.global_position + g.pad.home())
	if a.encounter_started and t > next:
		var e := InputEventAction.new()       # the STRIKE key: the software renderer is too slow for a timed tap on the glass
		e.action = "attack"
		e.pressed = true
		Input.parse_input_event(e)
		next = t + 0.36
	var now: float = a.dummy_hp
	var mine := _bones(a.hero)
	var his := _bones(a.dummy)
	var best := INF
	var who := ""
	for h: String in mine:
		if not ("hand" in h.to_lower() or "index" in h.to_lower() or "middle" in h.to_lower()):
			continue
		for b: String in his:
			var d: float = mine[h].distance_to(his[b])
			if d < best:
				best = d
				who = "%s to %s" % [h, b]
	var cam: Camera3D = a.rig.cam
	var at: Vector2 = g.get_viewport().get_final_transform() * cam.unproject_position((a.hero.global_position + a.dummy.global_position) * 0.5 + Vector3(0, 1.1, 0))
	print("F %d t=%.2f hp=%.1f move=%s age=%.2f fist=%.2f (%s) at=%d,%d" % [n, t, now, a._move.get("id", a._move.get("action", "-")), a._move_age, best, who, at.x, at.y])
	if hp >= 0.0 and now < hp and a.encounter_started:
		hits += 1
		last = n
		print("HIT %d frame=%d t=%.2f damage=%.1f fist=%.2f m (%s)" % [hits, n, t, hp - now, best, who])
	hp = now
	if hits_near():
		_surf.call_deferred(n)
	_shot("f_%04d" % n)


func hits_near() -> bool:
	return n >= 50 and n <= 190


## Rendered surfaces: every skinned mesh baked at the pose the renderer is drawing.
func _verts(who: Node) -> Array:
	var out := []
	for m: MeshInstance3D in who.find_children("*", "MeshInstance3D", true, false):
		if not m.is_visible_in_tree() or m.skin == null or m.mesh == null:
			continue
		var b: ArrayMesh = m.bake_mesh_from_current_skeleton_pose()
		if b == null: continue
		for i in b.get_surface_count():
			var arr := b.surface_get_arrays(i)
			var src := m.mesh.surface_get_arrays(i)
			out.append({"name": str(m.name), "xf": m.global_transform, "v": arr[Mesh.ARRAY_VERTEX], "i": arr[Mesh.ARRAY_INDEX], "b": src[Mesh.ARRAY_BONES], "w": src[Mesh.ARRAY_WEIGHTS], "skin": m.skin})
	return out


func _surf(k: int) -> void:
	await RenderingServer.frame_post_draw
	var g: Node = get_tree().current_scene
	if g == null or g.get("arena") == null: return
	var f := FileAccess.open("%s/s_%04d.var" % [out, k], FileAccess.WRITE)
	var pack := {}
	for w: String in ["hero", "dummy"]:
		var parts := []
		for p in _verts(g.arena.get(w)):
			var names := []
			for i in p.skin.get_bind_count(): names.append(str(p.skin.get_bind_name(i)))
			var vv := PackedFloat32Array()
			for v: Vector3 in p.v:
				var q: Vector3 = p.xf * v
				vv.append_array([q.x, q.y, q.z])
			parts.append({"name": p.name, "v": vv, "i": p.i, "b": p.b, "w": p.w, "names": names})
		pack[w] = parts
	f.store_string(JSON.stringify(pack))
