extends Control
## The game screen. Hunter Milestone 1 (Nov 21, 2026): the 3D test arena (scripts/arena.gd) with
## the virtual stick (left thumb) and the swipe pad (right thumb). Why: BUILD_SPEC says replace the
## starter's placeholder "Orb Catch" PLAY section with Hunter and keep the rest; the rest is the
## starter's, unchanged: PAUSE button, Android back = pause, auto-pause + save when the app goes to
## the background, pause menu, GAME OVER -> try again / title, checkpoint autosave + CONTINUE,
## left-handed layout (mirrors stick and pad), subtitles for sound cues, vibration.
##   Knock the dummy out = next round = checkpoint (autosave). Hero HP 0 = GAME OVER.
## Keyboard / pad: move, ATTACK = light, HEAVY = heavy, SPECIAL + stick direction = the special
## (no direction = toward), DODGE = dodge. Actions, so remaps work (review of 95847e0: SPIN and
## SWEEP couldn't be reached without touch).

const UI = preload("res://scripts/ui.gd")
const SettingsSheet = preload("res://scripts/settings_sheet.gd")
const BugReport = preload("res://scripts/bug_report.gd")
const ControlsLegend = preload("res://scripts/controls_legend.gd")
const Arena = preload("res://scripts/arena.gd")
const Realms = preload("res://scripts/realms.gd")
const EndingRules = preload("res://scripts/ending_rules.gd")
const DeskSheet = preload("res://scripts/desk_sheet.gd")
const FirstHunt = preload("res://scripts/first_hunt.gd")
const Explainer = preload("res://scripts/explainer.gd")
const Coach = preload("res://scripts/coach.gd")
const LairArena = preload("res://scripts/lair_arena.gd")
const LairRules = preload("res://scripts/lair_rules.gd")
const FurfurRules = preload("res://scripts/furfur_rules.gd")
const SpeechScene = preload("res://scripts/speech_scene.gd")
const LairSheets = preload("res://scripts/lair_sheets.gd")
const VoiceBox = preload("res://scripts/voice_box.gd")
const GameData = preload("res://scripts/game_data.gd")
const VirtualStick = preload("res://scripts/virtual_stick.gd")
const SwipePad = preload("res://scripts/swipe_pad.gd")
const ThumbButton = preload("res://scripts/thumb_button.gd")

var level := 1               # the round: +1 for every knockout
var score := 0               # knockouts
var paused := false
var over := false

var arena: Arena
var hud: Label
var profile_label: Label     # cash, heat, parts, corruption (M3: the profile on the HUD)
var heal_btn: Button
var where := "pews"          # "pews" or "lair" (Save v4); the training arena is autoplay-only
var arrived := false         # came home through the portal this load (a night, or a raid)
var limped := false          # M4: came home from a lost hunt (LIMP HOME): Furfur follows
var combo_label: Label
var weapon_label: Label
var pause_btn: Button
var pick_btn: ThumbButton
var counter_btn: ThumbButton     # pad side, in an arc round STRIKE with DODGE and pick_btn (Dec 31 2026)
var dodge_btn: ThumbButton
var sneak_btn: ThumbButton       # stick side, over MOVE; the hunt before the fight
var _back := Rect2()              # the dark strip under HP and money: where it belongs, and where it was last painted
var _back_painted := Rect2()
var sight_btn: ThumbButton       # stick side: Demon Sight
var sight_tint: ColorRect
var tutor: Node                  # the guided first hunt, Pews only
var explainer: Node              # one-line explainers for the HUD numbers (8.5 pass)
var _lair_map_done := false      # the MAP ROOM prompt is learned (no coach.cfg read every frame)
var stick: VirtualStick
var pad: SwipePad
var sheet_box: VBoxContainer
var _settings: Node
var _save: Node
var _saved_hp := -1
var searching := false           # holding SCAVENGE (M9)
var search_t := 0.0
var searches := 0                # searches finished (read by tests and the bots)
var _search_hp := 0
var leaving := false         # a portal/map-room save was written: nothing may overwrite it
var dying := false           # the hero is down: no more saves; GAME OVER follows (review of 95847e0)


func _ready() -> void:
	_settings = get_node("/root/Settings")
	_save = get_node("/root/Save")
	_settings.changed.connect(_on_setting)
	var d: Dictionary = _save.read()
	if not d.is_empty() and int(d.get("hp", 1)) <= 0:
		# A save written at 0 HP is a run that already ended: start fresh, never revive it.
		_save.clear()
		d = {}
	d = Realms.sane_save(d)
	if not d.is_empty():
		level = int(d.get("level", 1))
		score = int(d.get("score", 0))
		_saved_hp = int(d.get("hp", -1))
		where = str(d.get("where", "pews"))
		arrived = bool(d.get("arrived", false))
		limped = bool(d.get("limped", false))
	# The 3D arena lives for the whole scene; _build() only rebuilds the 2D layer on top.
	Realms.seed_scene()
	var autoplay := get_node_or_null("/root/Autoplay")
	if autoplay != null and autoplay.training_arena:
		where = "training"
		arena = Arena.new()
	elif where == "lair":
		arena = LairArena.new()
	else:
		# M6: any realm in data/realms.json; a bad or unbuilt id opens the Pews.
		if not Realms.built(where):
			where = "pews"
		arena = Realms.make(where)
	arena.add_to_group("keep")
	add_child(arena)
	if where == "pews":
		# Nov 26 (8.5 pass): the guided first hunt, one prompt at a time (scripts/first_hunt.gd).
		tutor = FirstHunt.new()
		tutor.name = "FirstHunt"
		tutor.arena = arena
		tutor.ui_parent = self
		tutor.left_handed = bool(_settings.get_value("left_handed"))
		tutor.add_to_group("keep")
		add_child(tutor)
	if where != "training":
		explainer = Explainer.new()
		explainer.add_to_group("keep")
		add_child(explainer)
	var last := Last.new(func():
		_fit_back()
		if paused or over:
			return
		if explainer != null and arena.get("encounter_started") == true:
			explainer.drop("study")        # he saw you in the arena's turn, after the HUD's
		_clear_names())
	last.name = "Last"
	last.add_to_group("keep")
	add_child(last)
	if _saved_hp > 0:
		arena.hp = mini(_saved_hp, arena.max_hp)
	arena.ko.connect(_on_ko)
	arena.hero_died.connect(_on_hero_died)
	if arena.has_signal("finish_requested"):
		arena.connect("finish_requested", Callable(self, "_on_finish_requested"))
		arena.connect("voice_unlocked", Callable(self, "_on_voice_unlocked"))
		arena.connect("portal_opened", Callable(self, "_on_portal_opened"))
		arena.connect("phase_changed", checkpoint)
	if arena.has_signal("finale_reached"):
		arena.connect("finale_reached", Callable(self, "_on_finale"))
	if arena.has_signal("voice_moment"):
		arena.connect("voice_moment", Callable(self, "speak"))
	if arena.has_signal("station_requested"):
		arena.connect("station_requested", Callable(self, "_on_station"))
		arena.connect("raid_finished", Callable(self, "_on_raid_finished"))
		arena.connect("furfur_beaten", Callable(self, "_on_furfur_beaten"))
		arena.connect("furfur_line", Callable(self, "furfur_says"))
	if arena.has_method("restore_state"):
		arena.call("restore_state", d.get("realm", {}))
	if Realms.is_hunt(where) and arena.get("encounter_started") != true:
		var say := SpeechScene.due(get_node("/root/Profile").data, where)
		if say != "":
			arena.call("will_say", say)
			arena.connect("speech_began", _on_speech)
	arena.rig.snap()     # he's where the save left him now: the first frame shows him, not where he was built
	_build()
	checkpoint()
	get_node("/root/Audio").music_layers("music_loop", "music_combat")
	if where == "lair":
		_enter_lair.call_deferred()


# ---------------------------------------------------------------- state + saving

func state() -> Dictionary:
	var result := {"level": level, "score": score, "hp": arena.hp if arena != null else 100, "where": where}
	if arena != null and arena.has_method("save_state"):
		result["realm"] = arena.call("save_state")
	return result


## A hunt saves itself this often, and at once when you're hit. Before, a tab closed or an app killed without a
## goodbye went back to the last kill, phase or PAUSE: often the door (Vig's play of builds 136 and 137).
const AUTOSAVE_S := 2.0
var _save_t := 0.0
var _saved_at_hp := -1


func _autosave(dt: float) -> void:
	if not Realms.is_hunt(where):
		return
	_save_t += dt
	if _save_t >= AUTOSAVE_S or arena.hp < _saved_at_hp:
		checkpoint()


## Never saves a dead hero: dying escaped GAME OVER through PAUSE -> QUIT -> CONTINUE (review of 95847e0).
## Nor while somebody makes a speech: the last save is from before it, so whoever leaves halfway comes back to hear it.
func checkpoint() -> void:
	if leaving or dying or over or _in_speech() or (arena != null and (arena.hp <= 0 or arena.hero.dead)):
		return
	_save_t = 0.0
	_saved_at_hp = arena.hp if arena != null else -1
	_save.write(state())


func bug_state() -> String:
	return "round %d kos %d paused %s over %s %s" % [level, score, paused, over, arena.bug_state() if arena != null else ""]


# ---------------------------------------------------------------- layout

func _on_setting(key: String) -> void:
	if key in ["text_size", "high_contrast", "left_handed"]:
		_build()


func _build() -> void:
	for c in get_children():
		if not c.is_in_group("sheet") and not c.is_in_group("keep"):
			c.name = "Old"             # it lingers until the frame ends, and the new HUD needs its name
			c.queue_free()
	theme = UI.theme()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var left: bool = _settings.get_value("left_handed")
	# Left-handed mirrors the halves: stick on the right, pad on the left.
	stick = VirtualStick.new()
	stick.name = "Stick"
	stick.outer_right = left
	_half(stick, left)
	pad = SwipePad.new()
	pad.name = "Pad"
	pad.hold_time = arena.hold_time
	pad.swipe_min = arena.swipe_min
	pad.double_tap = float(arena.moves.pad.double_tap)
	pad.gesture.connect(_on_gesture)
	pad.outer_right = not left
	_half(pad, not left)
	# Beside PAUSE, not top centre: the boss you're walking at stands top centre, and his bar and his "!"
	# have to be readable. One column, so bigger text pushes the next line down instead of over it.
	var read := VBoxContainer.new()
	read.name = "Readout"
	read.anchor_right = 1.0
	read.offset_left = EDGE + SIDE_W + UI.GAP
	read.offset_right = -read.offset_left
	read.offset_top = 10
	read.add_theme_constant_override("separation", 0)
	read.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(read)
	read.draw.connect(_back_readout.bind(read))
	hud = UI.label("", 24)
	hud.name = "Hud"
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	read.add_child(hud)
	profile_label = UI.label("", 18, UI.ink())
	profile_label.name = "Profile"
	profile_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	read.add_child(profile_label)
	for l: Label in [hud, profile_label]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if left else HORIZONTAL_ALIGNMENT_LEFT
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
		l.add_theme_constant_override("outline_size", 6)
	combo_label = UI.title("", 36, UI.ACCENT)
	combo_label.name = "Combo"
	combo_label.add_theme_font_size_override("font_size", mini(UI.font_size(36), 40))      # it stands between HEAL and the context button
	combo_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Combo and weapon: the pocket on the pad side between HEAL and the context button.
	var tally := VBoxContainer.new()
	tally.name = "Tally"
	tally.anchor_left = 0.0 if left else 1.0
	tally.anchor_right = tally.anchor_left
	tally.offset_left = EDGE if left else -EDGE - CONTEXT_W
	tally.offset_right = tally.offset_left + CONTEXT_W
	tally.offset_top = TOP + UI.MIN_TOUCH + 6
	tally.add_theme_constant_override("separation", 0)
	tally.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tally)
	tally.add_child(combo_label)
	weapon_label = UI.label("", 20)
	weapon_label.name = "Weapon"
	weapon_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tally.add_child(weapon_label)
	var legend := ControlsLegend.make(["move_up", "attack", "heavy", "special", "dodge", "counter", "pause"])
	legend.name = "Legend"
	# In the stick's corner, under SIGHT: whoever plays with keys or a pad isn't touching the stick, and its
	# idle hint steps aside (Vig's review of build 133: up in the button column it covered SNEAK and SIGHT).
	legend.on_left = not left
	legend.room = LEGEND_ROOM
	add_child(legend)
	pause_btn = UI.button("PAUSE", pause)
	_corner(pause_btn, left, true, SIDE_W)
	UI.set_fitted(pause_btn, "PAUSE", 29)
	# A crafted poultice, in the field or a raid (hidden when there's none or HP is full).
	heal_btn = UI.button("HEAL", heal)
	heal_btn.name = "Heal"
	# The pad side's top corner: opposite PAUSE, and beside the voice box, never under it (it ate the tap).
	_corner(heal_btn, not left, true, SIDE_W)
	UI.set_fitted(heal_btn, "HEAL", 29)
	# The fight's buttons (Dec 31 2026, Duff: "Buttons need spacing and font love ... think of wrr and how its
	# buttons work"): round ones in an arc about each thumb's ring, so every gap is GAP_ROUND or more. Pad side,
	# round STRIKE from its foot to its head: DODGE, COUNTER, then the context button (INTERACT / SCAVENGE /
	# FINISH go there). Stick side, over MOVE: SNEAK and SIGHT. STRIKE itself hasn't moved.
	# DODGE and COUNTER act when the finger lands: a "!" doesn't wait for it to lift.
	pick_btn = _round("PickUp", "PICK UP", _context_pressed, not left, CONTEXT_AT, CONTEXT_R)
	# M9: SCAVENGE is a hold (BUILD_SPEC: "a 1 s hold-to-search ring"). Every other action is a tap.
	pick_btn.button_down.connect(_search_begin)
	pick_btn.button_up.connect(_search_cancel)
	counter_btn = _round("Counter", "COUNTER", _counter, not left, COUNTER_AT, COUNTER_R, true)
	dodge_btn = _round("Dodge", "DODGE", _dodge, not left, DODGE_AT, DODGE_R, true)
	sneak_btn = _round("Sneak", "SNEAK", _sneak, left, SNEAK_AT, SNEAK_R)
	sight_btn = _round("Sight", "SIGHT", _sight, left, SIGHT_AT, SNEAK_R)
	_fit_captions()
	sight_tint = ColorRect.new()
	sight_tint.name = "SightTint"
	sight_tint.color = Color(0.55, 0.05, 0.05, 0.14)
	sight_tint.set_anchors_preset(Control.PRESET_FULL_RECT)
	sight_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(sight_tint)
	move_child(sight_tint, 0)
	for sh in get_tree().get_nodes_in_group("sheet"):   # open sheets stay on top of the rebuilt HUD
		if sh.get_parent() == self:
			move_child(sh, -1)
	_refresh_hud()


## Captions go between the two thumbs' corners, or beside the controls list when that's up.
func _fit_captions() -> void:
	var left: bool = _settings.get_value("left_handed")
	var legend := get_node_or_null("Legend") as Control
	var keys := legend != null and legend.visible
	var pad_room: float = COUNTER_AT.x + COUNTER_R + UI.GAP
	var stick_room: float = maxf(VirtualStick.HOME.x + 80, legend.size.x + 24.0 if keys else 0.0)
	stick.quiet = keys
	stick.queue_redraw()
	get_node("/root/Subs").between(pad_room if left else stick_room, stick_room if left else pad_room, self)


## Runs after everything else has moved this frame. The camera, the buttons and the prompts all settle after
## game.gd's own turn, so names checked there were a frame late: CAGE and TROPHIES slid under a button and out
## again (Vig's play of build 134).
class Last extends Node:
	var run: Callable

	func _init(what: Callable) -> void:
		run = what
		process_priority = 1000

	func _process(_dt: float) -> void:
		run.call()


## Names over the lair's stations, props and the NEXT HUNT marker step aside when they'd print under the
## HUD, a button, a prompt or each other (Vig's play of build 133: WORKSHOP ran through the money line). A
## boss's warnings never do: they aren't in this group, and a prompt gives way to them.
func _clear_names() -> void:
	var cam: Camera3D = arena.rig.cam if arena != null and arena.rig != null else null
	if cam == null:
		return
	var marks: Array[Rect2] = []                  # every "!" up right now, the boss's and the minions'
	var foes: Variant = arena.get("_foes")
	for w: Label3D in [arena._warn] + ((foes as Array).map(func(f): return f.warn) if foes is Array else []):
		if is_instance_valid(w) and w.is_visible_in_tree() and not cam.is_position_behind(w.global_position):
			_fit_warning(cam, w)
			var r := _name_rect(cam, w)               # cut off, or printed under a button or through a line,
			var push := _warning_slide(cam, r, marks, w == arena._warn)    # a warning slides to where it reads whole
			r.position += push
			w.offset = Vector2(push.x, -push.y) / _name_scale(cam, w)
			marks.append(r)
	_step_down(cam)
	var taken: Array[Rect2] = marks.duplicate()
	for c in get_children():
		if c.name == "Readout" or c.name == "Tally":      # HP and money; hits and the weapon count
			if c is Container:
				c.notification(Container.NOTIFICATION_SORT_CHILDREN)      # lay it out now, not after this frame's checks
			for l: Label in c.get_children():
				if l.text != "" and l.visible:
					taken.append(_ink(l))
		elif c is Coach and c.visible:
			var words := _ink(c)
			taken.append(words)
			# self_modulate, because the prompt pulses and fades itself with modulate, some of it after this.
			c.self_modulate.a = 0.0 if marks.any(func(m: Rect2): return m.intersects(words)) else 1.0
		elif (c is Button or c is VoiceBox or c is Explainer or c.name == "Legend") and c.visible:
			var box := (c as Control).get_global_rect()
			taken.append(box)
			if c is VoiceBox or c is Explainer:      # a line in a box covers a "!" outright: it waits till that's gone
				var aside := marks.any(func(m: Rect2): return m.intersects(box))
				c.modulate.a = 0.0 if aside else 1.0
				if c is VoiceBox:                    # unseen, it takes no taps: one would close a line nobody could read
					# Stepped down, it lies on the thumbs' halves: the press goes through to the stick or STRIKE.
					c.mouse_filter = Control.MOUSE_FILTER_IGNORE if aside or c.low != Vector3.ZERO else Control.MOUSE_FILTER_STOP
	for mark: Node3D in get_tree().get_nodes_in_group("place_mark"):      # NEXT HUNT's arrow, off the money line
		if is_ancestor_of(mark):
			var at := cam.unproject_position(mark.global_position)
			var half := cam.unproject_position(mark.global_position + cam.global_basis.x * 0.3).distance_to(at)
			var spot := Rect2(at, Vector2.ZERO).grow(half if mark.visible else half + 10.0)
			mark.visible = not taken.any(func(t: Rect2): return t.intersects(spot))
	for ring in [stick, pad]:                    # a name may pass over open floor, not through STRIKE or MOVE
		if ring != null:
			taken.append(Rect2(ring.global_position + ring.home(), Vector2.ZERO).grow(SwipePad.RING))
	var names: Array = get_tree().get_nodes_in_group("place_name").filter(func(l: Label3D):
		return is_ancestor_of(l) and l.get_parent().is_visible_in_tree() and not cam.is_position_behind(l.global_position))
	# Two names on one spot: NEXT HUNT wins, then the one nearer the camera.
	names.sort_custom(func(a: Label3D, b: Label3D):
		return a.is_in_group("place_first") if a.is_in_group("place_first") != b.is_in_group("place_first") \
			else cam.global_position.distance_squared_to(a.global_position) < cam.global_position.distance_squared_to(b.global_position))
	for l: Label3D in names:
		var r := _name_rect(cam, l)
		var push := _push(r if l.visible else r.grow(10.0), taken)   # extra room to come back, so it doesn't blink
		l.visible = is_finite(push)
		if l.visible:
			r.position.x += push
			taken.append(r)
			l.offset.x = push / _name_scale(cam, l)


## A line in a box (a voice, a one-line tip) leaves the top of the screen for the strip along the bottom while a
## fighter stands under it, and goes back when they stand under it there instead. It changes places at most once a
## second. Why (Dec 24 2026): Vig's play of build 176, Vesper's line lay over the fight by the far wall.
## Down there it takes no taps: that glass is the stick's and STRIKE's (_clear_names).
const LINE_STAYS_MS := 1000


func _step_down(cam: Camera3D) -> void:
	if not arena.has_method("seen_people"):
		return
	var fighters := _fighters(cam)
	var covered := func(r: Rect2) -> float: return fighters.reduce(func(sum: float, f: Rect2): return sum + f.intersection(r).get_area(), 0.0)
	for c in get_children():
		if not (c is VoiceBox or c is Explainer) or not c.visible or c.is_queued_for_deletion():
			continue
		if not get_tree().get_nodes_in_group("sheet").is_empty():
			continue
		if c.low != Vector3.ZERO:             # a caption that starts under it lifts it; it doesn't bob back down after
			var above := _low_slot(c.size.y + 20.0)
			if above.z < c.low.z and above.y - above.x >= 300.0:
				c.low = above
				c._place()
		if c.moved_ms != 0 and Time.get_ticks_msec() - c.moved_ms < LINE_STAYS_MS:
			continue
		var box: Rect2 = c.get_global_rect()
		var now: float = covered.call(box)
		if now <= 0.0:
			continue
		var to := Vector3.ZERO
		var there: Rect2
		if c.low == Vector3.ZERO:
			var slot := _low_slot(box.size.y + 20.0)
			if slot.y - slot.x < 300.0:
				continue
			var tall := box.size.y * maxf(1.0, box.size.x / (slot.y - slot.x)) + 20.0      # narrower, so more lines
			to = _low_slot(tall)
			if to.y - to.x < 300.0:
				continue
			there = Rect2(to.x, to.z - tall, to.y - to.x, tall)
			c.set_meta("top", box)
		else:
			there = c.get_meta("top")
		if covered.call(there) > now * 0.5:
			continue                           # no better over there
		c.low = to
		c.moved_ms = Time.get_ticks_msec()
		c._place()


## Everyone in the fight as they stand on the screen.
func _fighters(cam: Camera3D) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for who: Node3D in arena.seen_people():
		if cam.is_position_behind(who.global_position):
			continue
		var feet := cam.unproject_position(who.global_position)
		var head := cam.unproject_position(who.global_position + Vector3(0, 1.9, 0))
		var half := maxf(feet.distance_to(head) * 0.3, 14.0)
		out.append(Rect2(head, Vector2.ZERO).expand(feet).grow_individual(half, 4.0, half, 4.0))
	return out


## The strip along the bottom: between the buttons of both thumbs, above a caption.
func _low_slot(tall: float) -> Vector3:
	var view := get_viewport().get_visible_rect().size
	var subs := get_node("/root/Subs")
	var end: float = view.y - 16.0 - (subs._bg.size.y + 8.0 if subs.showing() != "" else 0.0)
	var from := 16.0
	var to := view.x - 16.0
	var blocks: Array[Rect2] = []
	for c in get_children():
		if (c is Button or c.name == "Legend") and c.visible:
			blocks.append((c as Control).get_global_rect())
	for ring in [stick, pad]:
		if ring != null:
			blocks.append(Rect2(ring.global_position + ring.home(), Vector2.ZERO).grow(SwipePad.RING))
	for b in blocks:
		if b.end.y > end - tall and b.position.y < end:
			if b.get_center().x < view.x / 2.0 - 1.0:
				from = maxf(from, b.end.x + 12.0)
			else:
				to = minf(to, b.position.x - 12.0)
	return Vector3(from, to, end)


## How far a name has to slide sideways to be clear: 0 where it stands, INF when up to half its width won't do
## it, or when it would be cut by the top edge. At huge text the money line hid NEXT HUNT and MAP ROOM even
## while you stood at the map.
func _push(r: Rect2, taken: Array[Rect2]) -> float:
	if r.position.y < 0.0:
		return INF
	var ways: Array[float] = [0.0]
	for t in taken:
		if t.position.y < r.end.y and t.end.y > r.position.y:
			ways.append(t.end.x - r.position.x + 1.0)
			ways.append(t.position.x - r.end.x - 1.0)
	ways.sort_custom(func(a: float, b: float): return absf(a) < absf(b))
	for x in ways:
		if absf(x) > r.size.x / 2.0:
			break
		var there := Rect2(r.position + Vector2(x, 0), r.size)
		if not taken.any(func(t: Rect2): return t.intersects(there)):
			return x
	return INF


## How far a warning slides so nothing covers a letter of it: onto the screen, off the HP lines, every button, both
## thumbs' rings, the caption and the red bars over heads. It stays put when it's clear. When it has to move it keeps off the
## fighters too, unless that would take it too far from its owner. Why (Dec 24 2026): Vig's play of build 182, while
## Rook charged, BATTERING RAM ran through a red bar and under COUNTER. Before, only the top edge was looked at.
## A boss who winds up off the screen warns from the edge nearest him: his charge covers nine metres.
const WARN_EDGE := 8.0
const WARN_GAP := 6.0
const WARN_FAR := 260.0                       # screen units of 540 tall; further than this it stops looking like his


func _warning_slide(cam: Camera3D, r: Rect2, others: Array[Rect2], bosses: bool) -> Vector2:
	var view := get_viewport().get_visible_rect()
	var free := view.grow(-WARN_EDGE)
	if r.size.x > free.size.x or r.size.y > free.size.y or not (bosses or view.has_point(r.get_center())):
		return Vector2.ZERO                   # it fits nowhere, or it's a minion's and he's off the screen
	var hud_: Array[Rect2] = others.duplicate()
	var lines: Array[Rect2] = []              # a voice hides while a warning lies on it: go round it, and it needn't
	for c in get_children():
		if c.name == "Readout" or c.name == "Tally":
			for l: Label in c.get_children():
				if l.text != "" and l.visible:
					hud_.append(_ink(l))
		elif c is Button and c.visible:
			hud_.append(c.get_global_rect())
		elif (c is VoiceBox or c is Explainer) and c.visible and not c.is_queued_for_deletion():
			lines.append((c as Control).get_global_rect())
	for ring in [stick, pad]:
		if ring != null:
			hud_.append(Rect2(ring.global_position + ring.home(), Vector2.ZERO).grow(SwipePad.RING))
	var subs := get_node("/root/Subs")
	if subs.showing() != "":                  # the caption along the bottom prints over everything
		hud_.append(subs._bg.get_global_rect())
	var bars := hud_ + _hp_bars(cam)
	var clear := bars + lines
	var home := Rect2(r.position.clamp(free.position, free.end - r.size), r.size)
	if not clear.any(func(t: Rect2): return t.intersects(home)):
		return home.position - r.position
	var people := clear + _fighters(cam) if arena.has_method("seen_people") else clear
	for tries: Array in [[people, WARN_FAR], [clear, WARN_FAR], [bars, INF], [hud_, INF]]:
		var at := _nearest_gap(home, tries[0], free, tries[1])
		if at.is_finite():
			return at - r.position
	return home.position - r.position


## Right under the camera his letters would grow past every gap between the buttons, and far off a move's name would be
## too small to read on a phone, so both ends stop.
const WARN_BIGGEST := Vector2(400, 130)
const WARN_LEAST := 84.0                      # tall, for a sign with the move's name under it


func _fit_warning(cam: Camera3D, w: Label3D) -> void:
	if not w.has_meta("pixel_size"):
		w.set_meta("pixel_size", w.pixel_size)
		w.extra_cull_margin = 50.0            # slid far from him, it must still be drawn when he himself is off the screen
	w.pixel_size = w.get_meta("pixel_size")
	var size := _name_rect(cam, w).size
	var most := minf(WARN_BIGGEST.x / size.x, WARN_BIGGEST.y / size.y)
	w.pixel_size *= clampf(1.0, minf(WARN_LEAST / size.y if "\n" in w.text else 0.0, most), most)


## The nearest spot for r that touches nothing taken, or INF when there's none within far: every place it could
## stand flush against an edge of something.
func _nearest_gap(r: Rect2, taken: Array[Rect2], free: Rect2, far: float) -> Vector2:
	var xs: Array[float] = [r.position.x]
	var ys: Array[float] = [r.position.y]
	for t in taken:
		xs.append_array([t.position.x - WARN_GAP - r.size.x, t.end.x + WARN_GAP])
		ys.append_array([t.position.y - WARN_GAP - r.size.y, t.end.y + WARN_GAP])
	var best := Vector2.INF
	var best_d := far * far
	for x in xs:
		if x < free.position.x or x + r.size.x > free.end.x:
			continue
		for y in ys:
			var d := Vector2(x, y).distance_squared_to(r.position)
			if d >= best_d or y < free.position.y or y + r.size.y > free.end.y:
				continue
			var there := Rect2(Vector2(x, y), r.size)
			if not taken.any(func(t: Rect2): return t.intersects(there)):
				best = there.position
				best_d = d
	return best


## The red bars over heads, as they stand on the screen.
func _hp_bars(cam: Camera3D) -> Array[Rect2]:
	var out: Array[Rect2] = []
	var bars: Array = [arena.get("_boss_bar")]
	var foes: Variant = arena.get("_foes")
	if foes is Array:
		bars.append_array((foes as Array).map(func(f): return f.get("bar")))
	for bar: Variant in bars:
		if not is_instance_valid(bar) or not bar.is_visible_in_tree() or cam.is_position_behind(bar.global_position):
			continue
		var at := cam.unproject_position(bar.global_position)
		var one := cam.unproject_position(bar.global_position + cam.global_basis.x).distance_to(at)
		var size := Vector2(float(bar.get_meta("width")) + 0.06, 0.13) * one
		out.append(Rect2(at - size / 2.0, size))
	return out


## Where a name in the world prints on screen before any slide, its outline included.
func _name_rect(cam: Camera3D, l: Label3D) -> Rect2:
	var font: Font = l.font if l.font != null else ThemeDB.fallback_font
	var size := font.get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.font_size) + Vector2.ONE * l.outline_size
	size *= _name_scale(cam, l)
	return Rect2(cam.unproject_position(l.global_position) - size / 2.0, size)


## Screen units per pixel of the name's own lettering.
func _name_scale(cam: Camera3D, l: Label3D) -> float:
	var at := cam.unproject_position(l.global_position)
	return maxf(cam.unproject_position(l.global_position + cam.global_basis.x).distance_to(at) * l.pixel_size, 0.0001)


## Where a label's words really are: the label itself can be as wide as the screen.
func _ink(l: Label) -> Rect2:
	var n := l.get_theme_font_size("font_size")
	var s := l.get_theme_font("font").get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, n)
	var r := l.get_global_rect()
	var x := r.position.x
	if l.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER:
		x += (r.size.x - s.x) / 2.0
	elif l.horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT:
		x += r.size.x - s.x
	return Rect2(Vector2(x, r.position.y), Vector2(s.x, r.size.y)).grow(4.0)


## One thumb half of the screen, below the HUD.
func _half(c: Control, right: bool) -> void:
	c.anchor_left = 0.5 if right else 0.0
	c.anchor_right = 1.0 if right else 0.5
	c.anchor_bottom = 1.0
	c.offset_top = COLUMN_TOP - UI.GAP
	add_child(c)


## Put a button in a corner. right=true -> right side. top=true -> top. `inset`: how far in from the side.
func _corner(b: Button, right: bool, top: bool, w: int, inset: int = EDGE) -> void:
	var h := int(b.custom_minimum_size.y)
	b.anchor_left = 1.0 if right else 0.0
	b.anchor_right = b.anchor_left
	b.anchor_top = 0.0 if top else 1.0
	b.anchor_bottom = b.anchor_top
	var x := -inset - w if right else inset
	var y := TOP if top else -BOTTOM - h
	b.offset_left = x
	b.offset_right = x + w
	b.offset_top = y
	b.offset_bottom = y + h
	add_child(b)


## One of the thumbs' round buttons, centred `at` in from its side and up from the bottom.
func _round(name_: String, words: String, does: Callable, right: bool, at: Vector2, radius: float, at_once := false) -> ThumbButton:
	var b := ThumbButton.new()
	b.name = name_
	b.setup(words, radius, does, at_once)
	b.dock(right, at)
	add_child(b)
	return b


## The weapon count on one line, however big the text is: the context button is right under it.
func _fit_weapon() -> void:
	weapon_label.add_theme_font_size_override("font_size", UI.fit_size(weapon_label.text, mini(UI.font_size(20), 23), Vector2(CONTEXT_W, 60)))


## The dark strip under HP, money and the goal: over pews and candles the thin lines got lost (Dec 31 2026).
func _back_readout(read: Control) -> void:
	if _back.size != Vector2.ZERO:
		read.draw_style_box(UI.strip(Vector2.ZERO, Color(1, 1, 1, 0.82)), Rect2(_back.position - read.global_position, _back.size))
	_back_painted = _back


## Where that strip belongs right now, on the screen. Asked every frame, after the words have changed: a line that grows
## without growing its box doesn't redraw what's behind it (Codex on 1d81b2c: $9 to $10000 ran off the end).
func _fit_back() -> void:
	var read := get_node_or_null("Readout") as Container
	if read == null:
		return
	read.notification(Container.NOTIFICATION_SORT_CHILDREN)
	var all := Rect2()
	for l: Label in read.get_children():
		if l.text != "":
			var r := _ink(l)
			all = r if all.size == Vector2.ZERO else all.merge(r)
	if all.size != Vector2.ZERO:
		all = all.grow_individual(8, 0, 8, 2)
	if not all.is_equal_approx(_back) or not _back_painted.is_equal_approx(_back):
		_back = all
		read.queue_redraw()


# The wide layout, in UI units on a canvas 540 tall and 960 to 1200 wide.
const EDGE := 24                  # in from the side
const TOP := 14
const BOTTOM := 24
const SIDE_W := 150               # PAUSE, HEAL, SNEAK, SIGHT
const COLUMN_TOP := 122           # the thumbs' halves start under PAUSE
const CONTEXT_W := 260            # the hits and the weapon count
const LEGEND_ROOM := Vector2(280, 176)     # the controls list: between SIGHT and the bottom edge
# The round ones: centres, in from their side and up from the bottom. STRIKE is SwipePad.HOME (118, 146), 70 round;
# MOVE is VirtualStick.HOME (130, 146), 60 round. test_the_thumbs_buttons_have_room holds the gaps.
const GAP_ROUND := 24.0
const CONTEXT_AT := Vector2(118, 300)
const CONTEXT_R := 58.0
const COUNTER_AT := Vector2(250, 224)
const COUNTER_R := 54.0
const DODGE_AT := Vector2(252, 84)
const DODGE_R := 52.0
const SNEAK_AT := Vector2(72, 280)
const SIGHT_AT := Vector2(194, 280)
const SNEAK_R := 48.0


func _refresh_hud() -> void:
	if hud == null or arena == null:
		return
	var god := " GOD" if get_node("/root/DebugMenu").god_mode else ""
	var status := str(arena.call("status_text")) if arena.has_method("status_text") else ""
	# "ROUND n" is the training arena's; the hunt and the lair show HP and the profile (M2 review).
	# The status line moved to the full-width row under it: in the 160-wide centre it wrapped onto
	# the profile line (M3 renders).
	var p: Dictionary = get_node("/root/Profile").data
	if where == "training":
		hud.text = "ROUND %d\nHP %d%s%s" % [level, arena.hp, god, "\n" + status if not status.is_empty() else ""]
		profile_label.text = ""
	else:
		hud.text = "HP %d/%d%s" % [arena.hp, arena.max_hp, god]
		profile_label.text = "$%d  HEAT %d  PARTS %d  CORR %d%s" % [int(p.cash), int(p.heat), int(p.parts), int(p.corruption),
			"\n" + status if not status.is_empty() else ""]
	if explainer != null:
		var vals := {"cash": int(p.cash), "heat": int(p.heat), "parts": int(p.parts), "corruption": int(p.corruption)}
		if Realms.is_hunt(where) and arena.get("rules") != null and arena.get("encounter_started") != true:
			vals["study"] = int(arena.rules.studied) / 10
			explainer.boss = arena.boss_short()
		else:
			explainer.drop("study")
		if arena.combat.weapon != "":
			vals["wear"] = arena.combat.durability
		explainer.hush = arena.has_method("in_big_moment") and arena.in_big_moment()
		explainer.watch(vals)
	if where == "lair" and not _lair_map_done and arena.has_method("idle") and bool(arena.call("idle")) \
			and not has_node("Coach_lair_map") and get_tree().get_nodes_in_group("sheet").is_empty():
		var c := Coach.teach(self, "lair_map", "MAP ROOM: NEXT HUNT", func(): return str(arena.get("_near_station")) == "map_room")
		if c != null:
			c.add_to_group("keep")
		else:
			_lair_map_done = true
	heal_btn.visible = where != "training" and not LairRules.best_heal(p, GameData.load_json("recipes")).is_empty() and arena.hp < arena.max_hp and not arena.hero.dead
	var c: int = arena.combo_count()
	combo_label.text = "%d HITS" % c if c >= 2 else ""
	combo_label.visible = c >= 2
	var w: String = arena.combat.weapon
	var w_max: int = arena.combat.durability_max if arena.combat.durability_max > 0 else int(arena.weapon_data[w].durability) if w != "" else 0
	weapon_label.visible = w != ""
	weapon_label.text = "%s %d/%d" % [arena.weapon_data[w].name, arena.combat.durability, w_max] if w != "" else ""
	_fit_weapon()
	_refresh_actions()
	pick_btn.fill = search_t / maxf(float(arena.get("search_hold")), 0.01) if searching and _is_search() else 0.0
	if arena.has_method("context_label"):
		var label := str(arena.call("context_label"))
		pick_btn.visible = bool(arena.call("context_visible"))
		if _is_search():
			# The button's own ring fills while it's held (the dots say the same in its label), HOLD: SCAVENGE before.
			var dots := int(5.0 * search_t / maxf(float(arena.get("search_hold")), 0.01))
			label = "SEARCHING " + "●".repeat(dots) + "○".repeat(5 - dots) if searching else "HOLD: SCAVENGE"
		pick_btn.say(label)
	else:
		pick_btn.say("PICK UP")
		pick_btn.visible = arena.can_pick_up


## The free-flow buttons: COUNTER glows (a ring round it, and "> ! <" under the word) while an enemy shows "!".
func _refresh_actions() -> void:
	if counter_btn == null:
		return
	var alive: bool = not arena.hero.dead
	var fight: bool = alive and not arena._sight_targets().is_empty()
	counter_btn.visible = fight
	dodge_btn.visible = fight
	var ready: bool = arena.counter_ready()
	counter_btn.say("COUNTER\n> ! <" if ready else "COUNTER")
	counter_btn.glow = ready
	counter_btn.dull = not ready
	sneak_btn.visible = alive and arena.has_method("stealth_allowed") and arena.call("stealth_allowed") == true
	sneak_btn.say("SNEAK: ON" if arena.sneak else "SNEAK")
	sneak_btn.lit = arena.sneak
	sight_btn.visible = alive
	sight_btn.say("SIGHT: ON" if arena.demon_sight else "SIGHT")
	sight_btn.lit = arena.demon_sight
	sight_tint.visible = arena.demon_sight


## Nothing the player presses reaches the fight now: a menu is up, the run is over, or a kill or a speech is playing
## (that's a picture, and the fight stands still behind it). Every button and gesture asks this first.
func _deaf() -> bool:
	return paused or over or _in_scene()


func _in_scene() -> bool:
	return arena != null and arena.has_method("in_scene") and arena.call("in_scene") == true


func _in_speech() -> bool:
	return arena != null and arena.has_method("in_speech") and arena.call("in_speech") == true


func _counter() -> void:
	if not _deaf():
		arena.counter()
		if tutor != null:
			tutor.saw("counter")


func _dodge() -> void:
	if not _deaf():
		arena.dodge_toward(stick.vec if stick != null else Vector2.ZERO)
		if tutor != null:
			tutor.saw("dodge")


func _sneak() -> void:
	if not _deaf():
		arena.toggle_sneak()


func _sight() -> void:
	if not _deaf():
		arena.set_demon_sight(not arena.demon_sight)


# ---------------------------------------------------------------- PLAY (Hunter M1)

func _process(_dt: float) -> void:
	if paused or over or arena == null:
		return
	arena.stick = stick.vec if stick != null and not _in_scene() else Vector2.ZERO
	_search_tick(_dt)
	_fit_captions()
	if pad != null:                  # live TUNE sliders reach the pad every frame
		pad.hold_time = arena.hold_time
		pad.swipe_min = arena.swipe_min
		pad.double_tap = arena.double_tap
	_refresh_hud()
	_autosave(_dt)


func _on_gesture(kind: String, v: Vector2) -> void:
	if _deaf():
		return
	if tutor != null:
		tutor.saw(kind)
	match kind:
		"light": arena.light()
		"heavy": arena.heavy()
		"dodge": arena.light()             # free-flow: two quick taps are two strikes (DODGE has a button)
		"swipe": arena.swipe(v)


func _unhandled_input(e: InputEvent) -> void:
	if paused or over:
		return
	if _in_scene():
		if e.is_pressed() and not e.is_echo():
			if _in_speech():
				if e.is_action_pressed("pause"):
					pause()
				else:
					arena.speech.next()
			else:
				arena.kill_scene.skip()
		return
	# Actions, not keys: keyboard, gamepad and remaps (Controls autoload).
	if e.is_action_pressed("attack"):
		arena.light()
	elif e.is_action_pressed("heavy"):
		arena.heavy()
	elif e.is_action_pressed("special"):
		var v := stick.vec if stick != null and stick.held() else Input.get_vector("move_left", "move_right", "move_up", "move_down")
		arena.stick_special(v)
	elif e.is_action_pressed("dodge"):
		_dodge()
	elif e.is_action_pressed("counter"):
		_counter()
	elif e.is_action_pressed("crouch"):
		_sneak()
	elif e.is_action_pressed("sight"):
		_sight()


## The context button was tapped. SCAVENGE needs a hold instead (search_begin / _process finish it).
func _context_pressed() -> void:
	if _deaf() or _is_search():
		return
	_context_action()


func _is_search() -> bool:
	return arena != null and arena.has_method("context_label") and str(arena.call("context_label")) == "SCAVENGE" \
		and float(arena.get("search_hold")) > 0.0


## Finger down on SCAVENGE: the search starts. It finishes after `search_hold` seconds of holding
## (TUNE; 0 = a plain tap) and is dropped if the finger lifts, the hero moves off or gets hit.
func _search_begin() -> void:
	if _deaf() or not _is_search():
		return
	searching = true
	search_t = 0.0
	_search_hp = arena.hp
	get_node("/root/Subs").cue("[searching: hold]")


func _search_cancel() -> void:
	searching = false
	search_t = 0.0


func _search_tick(dt: float) -> void:
	if not searching:
		return
	if not _is_search() or arena.hp < _search_hp or arena.hero.dead:
		_search_cancel()
		return
	search_t += dt
	if search_t >= float(arena.get("search_hold")):
		_search_cancel()
		searches += 1
		_context_action()


func _context_action() -> void:
	if arena != null and arena.has_method("context_action"):
		arena.call("context_action")
		checkpoint()
	else:
		arena.pick_up()
	_refresh_hud()


func _on_finish_requested() -> void:
	var sh := UI.sheet(self, 800)
	var pews_rules: Variant = arena.get("rules")
	var outcomes: Dictionary = pews_rules.config.get("finishers", {}) if pews_rules != null else {}
	var clean: Dictionary = outcomes.get("clean", {})
	var brutal: Dictionary = outcomes.get("brutal", {})
	sh.add_child(UI.title("%s IS BROKEN" % Realms.boss_short(where).to_upper(), 28, UI.ACCENT))
	sh.add_child(UI.label(Realms.said(Realms.boss_short(where), "Choose what remains of {him}."), 18))
	# Side by side, what each one gets you over its own button.
	var pair := UI.columns()
	sh.add_child(pair)
	pair.add_child(UI.label("CLEAN: intact trophy, %d parts, +%d corruption" % [int(clean.get("parts", 0)), int(clean.get("corruption", 0))], 17))
	# A re-hunt can't raise a voice past the cap: say so before the player pays for it (M6 review).
	var voice_id := str(pews_rules.config.get("voice", {}).get("id", "")) if pews_rules != null else ""
	var gain := LairRules.voice_gain(get_node("/root/Profile").data, voice_id, int(brutal.get("extra_special_slots", 0)), GameData.load_json("lair"))
	pair.add_child(UI.label("BRUTAL: %s, %d parts, +%d corruption" % ["+%d voice power" % gain if gain > 0 else "voice already at full power",
		int(brutal.get("parts", 0)), int(brutal.get("corruption", 0))], 17))
	pair.add_child(UI.button("CLEAN", func(): _choose_finish(sh, "CLEAN"), 88))
	pair.add_child(UI.button("BRUTAL", func(): _choose_finish(sh, "BRUTAL"), 88))


func _choose_finish(sh: VBoxContainer, method: String) -> void:
	UI.close_sheet(sh)
	var result: Dictionary = arena.call("choose_finisher", method)
	if not result.is_empty():
		get_node("/root/Subs").cue("[%s finisher]" % method.to_lower())
		checkpoint()
		if arena.has_method("play_kill"):
			_step_aside()
			arena.call("play_kill", method).over.connect(func(): modulate.a = 1.0)
	_refresh_hud()


## The picture is his now: every button and number steps aside.
func _step_aside() -> void:
	modulate.a = 0.0
	# A finger that's still down from the fight keeps its button, dark or not, and would strike when it lifts
	# (Codex, 4b23847). It's forgotten here; the next touch starts fresh.
	pad.let_go()
	stick.let_go()
	arena.stick = Vector2.ZERO
	_search_cancel()
	for b: Button in find_children("*", "Button", true, false):
		if not b.disabled:             # drops a press that's under way
			b.disabled = true
			b.disabled = false


## The fight opens with a speech (scripts/speech_scene.gd). After it, the fight is saved as it opened.
func _on_speech() -> void:
	_step_aside()
	arena.speech.pause_requested.connect(pause)
	arena.speech.over.connect(func():
		modulate.a = 1.0
		checkpoint()
		_refresh_hud())


func _on_voice_unlocked() -> void:
	var sh := UI.sheet(self, 620)
	var pews_rules: Variant = arena.get("rules")
	var voice: Dictionary = pews_rules.config.get("voice", {}) if pews_rules != null else {}
	# Whose voice it is: his face beside what he says.
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", UI.GAP)
	sh.add_child(row)
	var vid := str(voice.get("id", "vesper"))
	row.add_child(VoiceBox.disc(vid, GameData.load_json("voices/" + vid), 112))
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(words)
	words.add_child(UI.title(str(voice.get("name", "BROTHER VESPER LYLE")), 26, UI.ACCENT))
	words.add_child(UI.label(str(voice.get("dialogue", "You ate me mid-sermon. The congregation will hear of this.")), 19))
	sh.add_child(UI.button("CLOSE", func(): UI.close_sheet(sh), 88))
	get_node("/root/Subs").cue("[a new voice speaks in your head]")
	checkpoint()


func _on_portal_opened() -> void:
	get_node("/root/Subs").cue("[portal home opens]")
	# M3: home is the lair. The run save says where CONTINUE goes; "arrived" makes the night pass
	# (or the raid start) once, when the lair loads.
	leaving = true
	_save.write({"where": "lair", "arrived": true, "level": level, "score": score})
	get_node("/root/Loader").go("res://scenes/game.tscn")


## At Price's desk with him on the floor: the last pick (scripts/desk_sheet.gd). Closing it costs nothing.
func _on_finale() -> void:
	if leaving:
		return
	get_node("/root/Subs").cue("[drawers full of names]")
	DeskSheet.open(self, get_node("/root/Profile").data, end_run)


## Picked: the run is over. The profile remembers the ending, the run save is cleared (there is nothing to
## CONTINUE), and the ending plays into the credits. False = the phone couldn't save it: nothing has changed, the desk
## and the run are still here, and the player can try again.
func end_run(id: String) -> bool:
	if leaving:
		return true
	var run: String = _save.id()
	if not get_node("/root/Profile").commit(func(p): EndingRules.record(p, id, run)):
		return false
	leaving = true
	EndingRules.pending = id
	_save.clear()
	get_node("/root/Loader").go("res://scenes/ending.tscn")
	return true


## Map room: a fresh hunt in that realm. The profile goes along; the run starts at full HP.
func start_hunt(realm: String) -> void:
	if not LairRules.realm_open(get_node("/root/Profile").data, realm) or bool(get_node("/root/Profile").data.raid_pending):
		return
	leaving = true
	_save.write({"where": realm})
	get_node("/root/Loader").go("res://scenes/game.tscn")


func _on_ko(_count: int) -> void:
	if where != "training":
		# Vesper's death is his own moment (cue + voice line in pews_arena); no round chime.
		get_node("/root/Audio").sfx("hit_heavy", 0.6)
		UI.buzz(60)
		checkpoint()
		return
	score += 1
	level += 1
	get_node("/root/Audio").sfx("level")
	get_node("/root/Subs").cue("[chime: round %d]" % level)
	UI.buzz(40)
	checkpoint()


func _on_hero_died() -> void:
	if where == "lair" and bool(arena.get("invasion_active")):
		# M4: you can't lose to Furfur, only win ugly. The hero gets back up; he heals a little.
		var wait := float(GameData.load_json("furfur").invasion.revive_delay)
		get_tree().create_timer(wait).timeout.connect(func():
			if is_instance_valid(arena) and bool(arena.get("invasion_active")):
				arena.call("invasion_knockdown"))
		return
	if where == "lair" and bool(arena.get("raid_active")):
		# BUILD_SPEC: losing a raid costs stored parts, not the save. The hero gets back up.
		var delay := float(GameData.load_json("lair").raid.revive_delay)
		get_tree().create_timer(delay).timeout.connect(func():
			if is_instance_valid(arena) and bool(arena.get("raid_active")):
				arena.call("raid_failed"))
		return
	dying = true                     # from this moment nothing saves, and the run is over
	_save.clear()
	get_node("/root/Subs").clear()   # 8.5 pass: old fight captions don't trail into GAME OVER
	if Realms.is_hunt(where):
		# A real failed hunt (BUILD_SPEC Furfur: VENT unlocks one combo per real failure, M4).
		var prof := get_node("/root/Profile")
		prof.data.failures_unvented = int(prof.data.failures_unvented) + 1
		prof.save()
	get_tree().create_timer(1.2).timeout.connect(func():
		if not over:
			game_over())


## SKIP LEVEL in the dev menu: the next round in training, Vesper down in the Pews, raid won in the lair.
func debug_skip_level() -> void:
	if Realms.is_hunt(where) and arena.has_method("debug_defeat"):
		arena.call("debug_defeat")
	elif where == "lair" and bool(arena.get("invasion_active")):
		var f: Dictionary = arena.call("furfur_foe")
		if not f.is_empty():
			arena.call("kill_foe", arena._foes.find(f))
	elif where == "lair" and bool(arena.get("raid_active")):
		arena.call("_end_raid", true)
	elif where == "training":
		_on_ko(score + 1)


# ---------------------------------------------------------------- the lair (M3)

func _enter_lair() -> void:
	var prof := get_node("/root/Profile")
	var lair := GameData.load_json("lair")
	var perk := LairRules.perks(prof.data, GameData.load_json("trophies"))
	if arrived:
		arrived = false
		var r := LairRules.arrive_home(prof.data, lair, perk)
		FurfurRules.arrive(prof.data, limped, GameData.load_json("furfur"))
		limped = false
		checkpoint()
		prof.save()
		if not r.raid:
			get_node("/root/Subs").cue("[a night in the lair: heat -%d]" % int(r.heat_drop))
	arena.call("refresh")
	if FurfurRules.stage(prof.data) == "invading":
		_furfur_intro()           # he comes first; a pending raid waits until he's chained
	elif bool(prof.data.raid_pending) and int(arena.get("resume_wave")) > 0:
		arena.call("start_raid", int(arena.get("resume_wave")))     # mid-raid CONTINUE: no warning, same wave
	elif bool(prof.data.raid_pending):
		_raid_warning()
	elif FurfurRules.caged(prof.data):
		# He mocks you from the cage (DESIGN). Worse after a real loss you haven't vented.
		furfur_says("after_fail" if int(prof.data.failures_unvented) > 0 else "home")
	else:
		speak("lair")


# ---------------------------------------------------------------- Furfur (M4)

## The lost-hunt intro's second half: he followed you home to finish you. FIGHT (or Back) starts it.
func _furfur_intro() -> void:
	var sh := UI.sheet(self, 620)
	sh.get_meta("sheet").name = "FurfurIntro"
	sh.add_child(UI.title("FURFUR KEMP", 34, UI.key("bad")))
	sh.add_child(UI.label("Price's old partner followed your blood trail home. He's here to finish the job.", 18))
	sh.add_child(UI.label("He can't die. Put him down anyway.", 16, UI.DIM))
	sh.add_child(UI.button("FIGHT", func():
		UI.close_sheet(sh)
		_start_invasion(), 88))


func _start_invasion() -> void:
	arena.call("start_invasion")
	furfur_says("invade")


func _on_furfur_beaten() -> void:
	var sh := UI.sheet(self, 620)
	sh.get_meta("sheet").name = "FurfurBeaten"
	sh.add_child(UI.title("FURFUR IS DOWN", 32, UI.ACCENT))
	sh.add_child(UI.label("He's still laughing. He can't die, but he can be kept.", 18))
	var cfg := GameData.load_json("furfur")
	sh.add_child(UI.label("CHAIN HIM: he lives in the cage. +%d corruption." % int(cfg.invasion.chain_corruption), 15))
	sh.add_child(UI.button("CHAIN HIM", func():
		UI.close_sheet(sh)
		chain_furfur(), 88))


func chain_furfur() -> void:
	var prof := get_node("/root/Profile")
	if not FurfurRules.chain(prof.data, GameData.load_json("furfur")):
		return
	prof.save()
	arena.call("chain_furfur")
	checkpoint()
	get_node("/root/Subs").cue("[chains lock: Furfur is caged]")
	furfur_says("chained")
	if bool(prof.data.raid_pending):
		_raid_warning()


## One of Furfur's lines in the dialogue box (he isn't an equipped voice; data/voices/furfur.json).
func furfur_says(kind: String) -> void:
	var lines: Array = GameData.load_json("voices/furfur").get("lines", {}).get(kind, [])
	if lines.is_empty():
		return
	var old := get_node_or_null("VoiceBox")
	if old != null:
		old.free()
	var box := VoiceBox.make("furfur", str(lines[randi() % lines.size()]))
	box.set_meta("kind", "furfur_" + kind)
	add_child(box)
	last_voice_kind = "furfur_" + kind


func _raid_warning() -> void:
	var sh := UI.sheet(self, 620)
	sh.get_meta("sheet").name = "RaidWarning"
	sh.add_child(UI.title("LAIR RAID", 34, UI.key("bad")))
	sh.add_child(UI.label("Your heat led them home. Hold the lair: set traps fire on their own.", 18))
	sh.add_child(UI.button("FIGHT", func():
		UI.close_sheet(sh)
		arena.call("start_raid"), 88))


func _on_raid_finished(won: bool, result: Dictionary) -> void:
	checkpoint()
	var sh := UI.sheet(self, 620)
	sh.get_meta("sheet").name = "RaidResult"
	sh.add_child(UI.title("THE LAIR HOLDS" if won else "THEY RANSACKED THE COLD ROOM", 28, UI.key("good") if won else UI.key("bad")))
	sh.add_child(UI.label("Heat falls. A night passes." if won else "You lost %d parts. The save is safe." % int(result.get("parts_lost", 0)), 18))
	sh.add_child(UI.button("CLOSE", func(): UI.close_sheet(sh), 88))
	if won:
		speak("kill")


func _on_station(id: String) -> void:
	LairSheets.open(self, id)


## A crafted poultice: +heal HP, never past max.
func heal() -> void:
	if _deaf():
		return
	var prof := get_node("/root/Profile")
	# M9: the strongest healing item in the bag (it only knew the wax poultice).
	var item := LairRules.best_heal(prof.data, GameData.load_json("recipes"))
	if item.is_empty() or not arena.has_method("heal") or arena.hero.dead or arena.hp >= arena.max_hp \
			or not LairRules.take_item(prof.data, str(item.id)):
		return
	var got: int = arena.call("heal", int(item.heal))
	prof.save()
	get_node("/root/Subs").cue("[%s: +%d HP]" % [str(item.name).to_lower(), got])
	checkpoint()
	_refresh_hud()


## An equipped voice says a line for this moment (fight, low_hp, combo, kill, lair) in the box at
## the top. Slot 1 speaks first. Nothing when no voice is equipped.
func speak(kind: String) -> void:
	var prof := get_node("/root/Profile")
	for id in prof.data.equipped:
		if str(id).is_empty():
			continue
		var lines: Array = GameData.load_json("voices/" + str(id)).get("lines", {}).get(kind, [])
		if lines.is_empty():
			continue
		var old := get_node_or_null("VoiceBox")
		if old != null:
			old.free()
		var box := VoiceBox.make(str(id), str(lines[randi() % lines.size()]))
		box.set_meta("kind", kind)
		add_child(box)
		last_voice_kind = kind
		return


var last_voice_kind := ""     # read by autoplay (VOICE LINE PASS)


# ---------------------------------------------------------------- pause + game over

func pause() -> void:
	if paused or over:
		return
	if _in_speech():
		arena.speech.hold(true)              # the menu needs the screen; RESUME goes on where he stopped
		modulate.a = 1.0
	elif _in_scene():
		arena.kill_scene.skip()             # everything's paid out already, and the menu needs the screen
	paused = true
	arena.process_mode = Node.PROCESS_MODE_DISABLED     # the fight freezes under the menu
	checkpoint()
	get_node("/root/Subs").clear()
	sheet_box = UI.sheet(self, 520)
	sheet_box.add_child(UI.title("PAUSED", 30, UI.ACCENT))
	sheet_box.add_child(UI.button("RESUME", resume, 88))
	var more := UI.columns()
	more.add_child(UI.button("SETTINGS", func(): SettingsSheet.open(self)))
	more.add_child(UI.button("REPORT A BUG", func(): BugReport.open(self)))
	sheet_box.add_child(more)
	sheet_box.add_child(UI.button("QUIT TO TITLE", quit_to_title))


func resume() -> void:
	UI.close_sheet(sheet_box)
	sheet_box = null
	paused = false
	if _in_speech():
		modulate.a = 0.0
		arena.speech.hold(false)
	else:
		arena.process_mode = Node.PROCESS_MODE_INHERIT


func quit_to_title() -> void:
	save_for_quit()
	get_tree().change_scene_to_file("res://scenes/title.tscn")


## What QUIT TO TITLE saves (a rule test calls this): nothing once the hero is down.
func save_for_quit() -> void:
	checkpoint()


func game_over() -> void:
	over = true
	arena.process_mode = Node.PROCESS_MODE_DISABLED
	_save.clear()
	get_node("/root/Audio").sfx("gameover")
	get_node("/root/Subs").clear()
	get_node("/root/Subs").cue("[game over sting]")
	sheet_box = UI.sheet(self, 620)
	sheet_box.add_child(UI.title("GAME OVER", 40, UI.key("bad")))
	if Realms.is_hunt(where):
		# Training-arena wording ("Round 1, 0 knockouts") left over in the church (M2 review).
		var phase := int(arena.get("rules").boss_phase) if arena.get("rules") != null else 1
		sheet_box.add_child(UI.label("You fell in %s. %s, phase %d." % [Realms.place(where), Realms.boss_short(where), phase], 22))
		sheet_box.add_child(UI.label("What you earned is still yours.", 18, UI.DIM))
		# M4: the lost hunt. You crawl home through the portal, and something follows the blood.
		sheet_box.add_child(UI.button("LIMP HOME", limp_home, 88))
	else:
		sheet_box.add_child(UI.label("Round %d, %d knockouts" % [level, score], 24))
	var pair := UI.columns()               # side by side, so the sheet leaves the caption its line at the bottom
	sheet_box.add_child(pair)
	pair.add_child(UI.button("TRY AGAIN", func():
		if Realms.is_hunt(where) and where != "pews":
			_save.write({"where": where})
		get_tree().reload_current_scene(), 88))
	pair.add_child(UI.button("TITLE", quit_to_title, 88))


## GAME OVER in a hunt -> back to the lair at limp_hp_fraction of max HP (data/furfur.json). A night passes there like any arrival.
func limp_home() -> void:
	write_limp_save()
	get_node("/root/Subs").cue("[you limp home through the portal]")
	get_tree().change_scene_to_file("res://scenes/game.tscn")


## What LIMP HOME writes (a rule test calls this without changing scene).
func write_limp_save() -> void:
	leaving = true
	var hurt := maxi(1, int(float(arena.max_hp) * float(GameData.load_json("furfur").trigger.limp_hp_fraction)))
	_save.write({"where": "lair", "arrived": true, "limped": true, "level": level, "score": score, "hp": hurt})


func _notification(what: int) -> void:
	match what:
		# The phone took the app away (call, home button, notification shade): pause + save.
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT:
			pause.call_deferred()
		# Android back / back gesture: close the top sheet, else pause. Never quits.
		NOTIFICATION_WM_GO_BACK_REQUEST:
			_go_back.call_deferred()


func _go_back() -> void:
	var sheets := get_tree().get_nodes_in_group("sheet")
	var base_sheet: Node = sheet_box.get_meta("sheet") if is_instance_valid(sheet_box) else null
	if not sheets.is_empty() and sheets[-1].name == "FurfurIntro":
		# Like the raid: Back can't dodge him. It means FIGHT.
		sheets[-1].queue_free()
		_start_invasion()
	elif not sheets.is_empty() and sheets[-1].name == "FurfurBeaten":
		# Back means CHAIN HIM: leaving him loose on the floor isn't a choice the game offers.
		sheets[-1].queue_free()
		chain_furfur()
	elif not sheets.is_empty() and sheets[-1].name == "RaidWarning":
		# Back can't dodge a raid (fresh-eyes on PR #23): it means FIGHT.
		sheets[-1].queue_free()
		arena.call("start_raid")
	elif not sheets.is_empty() and sheets[-1] != base_sheet:
		sheets[-1].queue_free()
	elif paused and not over:
		resume()
	else:
		pause()
