extends Node
## Throwaway autoload: plays a save by itself and prints what covers a warning, how long a voice's line stays up, or
## what a roll and a walk do to the eating moment. Env: EVI=ram|voice|eat, EVI_OUT=folder, EVI_LEFT=1 (left-handed; in
## eat: walk instead of roll). GOD (no damage to Cain) is on. See ../README.md and evi.sh.
var mode := OS.get_environment("EVI")
var out := OS.get_environment("EVI_OUT")
var left := OS.get_environment("EVI_LEFT") == "1"
var n := 0
var t := 0.0
var count := 0
var bad := 0
var box_t := -1.0
var phase := ""
var rolled := false


func _ready() -> void:
	process_priority = 2000
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_node("/root/DebugMenu").god_mode = true
	get_node("/root/Settings").values["left_handed"] = left
	get_node("/root/Settings").values["tier"] = 0
	get_tree().create_timer(6.0).timeout.connect(func(): get_tree().change_scene_to_file("res://scenes/game.tscn"))


func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, tag])


func _button(g: Node, word: String) -> Button:
	for b: Button in g.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and b.text.begins_with(word):
			return b
	return null


func _process(dt: float) -> void:
	var g: Node = get_tree().current_scene
	if g == null or g.get("arena") == null:
		return
	t += dt
	n += 1
	var a: Node = g.arena
	if mode != "eat" and not a.encounter_started and t > 1.0 and a.rules.ambush_ready():
		g._context_action()
	match mode:
		"ram": _ram(g, a)
		"voice": _voice(g, dt)
		"eat": _eat(g, a, dt)


func _ram(g: Node, a: Node) -> void:
	var ang := t * 0.55                     # round the edges of the pit, stopping now and then
	var to: Vector3 = Vector3(cos(ang) * 6.5, 0, sin(ang) * 6.5) - a.hero.global_position
	a.bot_stick = Vector2(to.x, to.z).normalized() if to.length() > 0.5 and int(t) % 5 != 4 and a.encounter_started else Vector2.ZERO
	var w: Label3D = a._warn
	if w.is_visible_in_tree():
		count += 1
		var cam: Camera3D = a.rig.cam
		var r: Rect2 = g._name_rect(cam, w)
		var raw := r.position.round()
		r.position += Vector2(w.offset.x, -w.offset.y) * g._name_scale(cam, w)
		var hits := []
		for c in g.get_children():
			if c is Button and c.visible and c.get_global_rect().intersects(r):
				hits.append(str(c.name))
		for q: Rect2 in g._hp_bars(cam):
			if q.intersects(r):
				hits.append("bar")
		for l: Label in [g.hud, g.profile_label]:
			if g._ink(l).intersects(r):
				hits.append(str(l.name))
		var subs := get_node("/root/Subs")
		if subs.showing() != "" and subs._bg.get_global_rect().intersects(r):
			hits.append("caption")
		if not get_viewport().get_visible_rect().encloses(r):
			hits.append("edge")
		bad += 0 if hits.is_empty() else 1
		print("W %.2f %s raw=%s hits=%s n=%d rect=%d,%d,%d,%d" % [t, w.text.replace("\n", " "), raw, hits, n, r.position.x, r.position.y, r.size.x, r.size.y])
		if count % 4 == 1:
			_shot("ram_%05d" % n)
	if t > 75.0:
		print("RAM frames=%d bad=%d" % [count, bad])
		get_tree().quit()


func _voice(g: Node, dt: float) -> void:
	var b := g.get_node_or_null("VoiceBox")
	if b != null and not b.is_queued_for_deletion():
		if box_t < 0.0:
			box_t = t
			print("VOICE up at %.2f: %s" % [t, b.line])
		if int(t * 4) != int((t - dt) * 4):
			print("  %.2f opacity=%.1f left=%.2f warning=%s" % [t - box_t, b.modulate.a, b._left, g.arena._warn.is_visible_in_tree()])
			_shot("voice_%05d" % n)
	elif box_t >= 0.0:
		print("VOICE gone after %.2f" % (t - box_t))
		get_tree().quit()
	if t > 25.0:
		get_tree().quit()


func _eat(g: Node, a: Node, dt: float) -> void:
	if t > 60.0:
		get_tree().quit()
	if not a.boss_defeated:
		if t > 0.5 and fmod(t, 0.5) < dt:
			var to: Vector3 = a.dummy.global_position - a.hero.global_position
			if to.length() < 2.0:
				a.light()
			else:
				a.bot_stick = Vector2(to.x, to.z).normalized()
		return
	if phase == "":
		a.bot_stick = Vector2.INF
		if fmod(t, 1.0) < dt:
			var b := _button(g, "CLEAN" if a.rules.finisher.is_empty() else "EAT")
			if b != null:
				b.pressed.emit()
			elif a.rules.finisher.is_empty():
				g._context_action()
	if a.in_big_moment():
		var close := _button(g, "CLOSE")
		if close != null and phase == "":
			phase = "closing"
			close.pressed.emit()
			return
		var m: float = a._moment_t
		if m <= 0.0:
			return
		phase = "moment"
		if int(m * 4) != int((m - dt) * 4):
			print("  %.2f busy=%s camera=%.2f lamp=%.2f form=%s at=%s" % [m, a.hero.is_busy(), a.rig.closer, a.hero.get_node("HeroLight").light_energy, a.hero_body.form, a.hero.position.snapped(Vector3.ONE * 0.1)])
			_shot("eat_%05d" % n)
		if m > 2.4 and not rolled:
			rolled = true
			if left:
				a.bot_stick = Vector2(-1, 0)
				get_tree().create_timer(1.2).timeout.connect(func(): a.bot_stick = Vector2.ZERO)
			else:
				var e := InputEventAction.new()
				e.action = "dodge"
				e.pressed = true
				Input.parse_input_event(e)
	elif phase == "moment":
		print("MOMENT over form=%s camera=%.2f" % [a.hero_body.form, a.rig.closer])
		get_tree().quit()
