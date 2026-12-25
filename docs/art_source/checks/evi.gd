extends Node
var mode := OS.get_environment("EVI")
var out := OS.get_environment("EVI_OUT")
var n := 0
var t := 0.0
var g: Node
var seen := {}
var bad := 0
var count := 0
var saved := {}
var box_t := -1.0
var phase := ""
func _ready() -> void:
	process_priority = 2000
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_node("/root/DebugMenu").god_mode = mode != "none"
	get_node("/root/Settings").values["left_handed"] = OS.get_environment("EVI_LEFT") == "1"
	get_tree().change_scene_to_file.call_deferred("res://scenes/game.tscn")
func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, tag])
func _process(dt: float) -> void:
	g = get_tree().current_scene
	if g == null or g.get("arena") == null: return
	t += dt; n += 1
	var a = g.arena
	if mode == "ram":
		# round the edges of the pit, stopping now and then
		var ang := t * 0.55
		var to: Vector3 = Vector3(cos(ang) * 6.5, 0, sin(ang) * 6.5) - a.hero.global_position
		a.bot_stick = Vector2(to.x, to.z).normalized() if to.length() > 0.5 and int(t) % 5 != 4 else Vector2.ZERO
		if not a.encounter_started and t > 1.0: a.light()
		var w = a._warn
		var cam = a.rig.cam
		if w.is_visible_in_tree():
			count += 1
			var r: Rect2 = g._name_rect(cam, w)
			var raw := r
			r.position += Vector2(w.offset.x, -w.offset.y) * g._name_scale(cam, w)
			var hits := []
			for c in g.get_children():
				if c is Button and c.visible and c.get_global_rect().intersects(r): hits.append(str(c.name))
			for q in g._hp_bars(cam):
				if q.intersects(r): hits.append("bar")
			for l in [g.hud, g.profile_label]:
				if g._ink(l).intersects(r): hits.append(str(l.name))
			if not get_viewport().get_visible_rect().encloses(r): hits.append("edge")
			if not hits.is_empty(): bad += 1
			print("W %.2f %s raw=%s now=%s hits=%s" % [t, w.text.replace("\n"," "), raw.position.round(), r.position.round(), hits])
			if count % 4 == 1: _shot("ram_%05d" % n)
		if t > 75.0:
			print("RAM frames=%d bad=%d" % [count, bad]); get_tree().quit()
	elif mode == "voice":
		if not a.encounter_started and t > 1.0 and fmod(t, .5) < dt: a.light()
		var b = g.get_node_or_null("VoiceBox")
		if b != null and not b.is_queued_for_deletion():
			if box_t < 0: box_t = t; print("VOICE up %.2f %s" % [t, b.line])
			if int(t*4) != int((t-dt)*4): print("  %.2f low=%s a=%.1f left=%.2f" % [t - box_t, b.low, b.modulate.a, b._left]); _shot("voice_%s_%05d" % [OS.get_environment("EVI_LEFT"), n])
		elif box_t >= 0: print("VOICE gone after %.2f" % (t - box_t)); box_t = -1.0
		if t > 25: get_tree().quit()
	elif mode == "eat":
		if not a.boss_defeated:
			if fmod(t, .5) < dt and t > .5:
				var to: Vector3 = a.dummy.global_position - a.hero.global_position
				if to.length() < 2.0: a.light()
				else: a.bot_stick = Vector2(to.x,to.z).normalized()
			return
		a.bot_stick = Vector2.INF
		if fmod(t, 1.0) < dt and phase != "moment":
			for b in g.find_children("*", "Button", true, false):
				if b.is_visible_in_tree() and (b.text.begins_with("FINISH") or b.text.begins_with("CLEAN") or b.text.begins_with("EAT") or b.text in ["CLOSE","LATER","KEEP IT","OK","CONTINUE"]):
					print("press %.2f %s" % [t, b.text]); b.pressed.emit(); break
			print("  btns ", g.find_children("*", "Button", true, false).filter(func(b): return b.is_visible_in_tree()).map(func(b): return b.text))
		if a.in_big_moment():
			if phase != "moment": phase = "moment"; box_t = t; print("MOMENT %.2f" % t)
			var m := t - box_t
			if int(m*5) != int((m-dt)*5):
				print("  m=%.2f busy=%s closer=%.2f lamp=%.2f form=%s dodge_btn=%s" % [m, a.hero.is_busy(), a.rig.closer, a.hero.get_node("HeroLight").light_energy, a.hero_body.form, g.dodge_btn.visible]); _shot("eat_%05d" % n)
			if m > 2.4 and not seen.has("roll"): seen["roll"]=1; print("ROLL at %.2f" % m); g._dodge()
		elif phase == "moment": print("MOMENT over after %.2f" % (t-box_t)); get_tree().quit()
		if t > 60: get_tree().quit()
