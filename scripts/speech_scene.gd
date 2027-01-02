extends Node3D
## Somebody says a piece in the middle of a hunt (Dec 31 2026). The first: Cain's tide speech to Vesper, as their fight
## opens, "early ... a good hook" (Duff). Written like an ending's scene and played by the same stage
## (scripts/ending_stage.gd), in the room the hunt already stands in; the words and shots are in data/speeches.json.
##
## Looks only, like the kills (scripts/kill_scene.gd): the arena is switched off while it plays and everybody the rules
## know stays where they are, out of sight; two others play them. What started the fight is booked after the last word
## (hunt_arena.gd speak_first), and the game doesn't save in between, so a tab closed halfway comes back to the stalk.
##
## A tap brings the next words, SKIP ends it. Said once per profile ("said"): dying, limping home or a later visit
## never brings it back.
##
## A shot has all an ending's shot has, and:
##   "secs":   how long it stays, taps aside
##   "lines":  [[seconds in, words], ...]; each one takes the last one's place

signal over
signal pause_requested

const UI = preload("res://scripts/ui.gd")
const GameData = preload("res://scripts/game_data.gd")
const Stage = preload("res://scripts/ending_stage.gd")
const LairRules = preload("res://scripts/lair_rules.gd")
const NO_TAP := 0.6                    # the tap that started the fight can't be the one that turns the page
const WORDS := 30                      # their size, before the player's own text size

var id := ""
var arena: Node3D
var stage: Stage
var words: Label
var playing := false
var held := false                      # PAUSE is up
var _data: Dictionary
var _line := -1                        # which of the shot's lines is up
var _real := 0.0                       # since it began
var _ui: CanvasLayer
var _hid: Array[Node3D] = []
var _mode_was := Node.PROCESS_MODE_INHERIT


## The speech this place still has to say to this player, or "". One that counts who's left ("bosses_left") keeps quiet
## once that wouldn't be true any more: an old save that has eaten most of them.
static func due(p: Dictionary, realm: String) -> String:
	var all: Dictionary = GameData.load_json("speeches").speeches
	for k: String in all:
		if str(all[k].realm) == realm and not (p.get("said", []) as Array).has(k) \
				and LairRules.bosses_left(p) >= int(all[k].get("bosses_left", 0)):
			return k
	return ""


## Everyone in it is made while the hunt loads, so the cut to it doesn't wait for them.
static func make(id_: String, arena_: Node3D, low: bool) -> Node3D:
	var s: Node3D = (load("res://scripts/speech_scene.gd") as GDScript).new()
	s.name = "Speech"
	s.id = id_
	s.arena = arena_
	s._data = GameData.load_json("speeches").speeches[id_]
	s.process_mode = Node.PROCESS_MODE_DISABLED
	s.visible = false
	arena_.add_child(s)
	s.stage = Stage.new()
	s.add_child(s.stage)
	s.stage.setup(s._data, low, arena_.get_node("PaintedRoom"))
	s.stage.fill()
	return s


func play() -> void:
	playing = true
	for n: Variant in [arena.hero, arena.dummy, arena.get("fox")] + arena._foes.map(func(f): return f.actor):
		if is_instance_valid(n) and n.visible:
			n.visible = false
			_hid.append(n)
	_labels(false)
	arena.get_node("PaintedRoom").see([])    # nobody for a wall to open up for
	_mode_was = arena.process_mode
	arena.process_mode = Node.PROCESS_MODE_DISABLED
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = true
	_screen()
	get_node("/root/Subs").clear()
	stage.cam.make_current()
	_shot(0)


func _process(dt: float) -> void:
	if not playing:
		return
	_real += dt
	get_node("/root/Audio").duck(0.2)
	var s: Dictionary = stage.shots[stage.i]
	var lines: Array = s.get("lines", [])
	if _line + 1 < lines.size() and stage.t >= float(lines[_line + 1][0]):
		_say(_line + 1)
	if stage.t >= float(s.secs):
		_shot(stage.i + 1)


func _shot(n: int) -> void:
	if n >= stage.shots.size():
		finish()
		return
	stage.show_shot(n)
	_say(-1)


func _say(n: int) -> void:
	_line = n
	words.add_theme_font_size_override("font_size", mini(UI.font_size(WORDS), 38))
	words.text = "" if n < 0 else str(stage.shots[stage.i].lines[n][1])
	words.custom_minimum_size.x = _even(words)


## How wide the words are set so two lines come out about as long as each other: no "door." on a line of its own.
static func _even(l: Label) -> float:
	var font := l.get_theme_font("font")
	var px := l.get_theme_font_size("font_size")
	var wide: float = l.get_parent().custom_minimum_size.x
	var tall := font.get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_CENTER, wide, px).y
	while wide > 200.0 and font.get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_CENTER, wide - 20.0, px).y <= tall:
		wide -= 20.0
	return wide + 8.0


## A tap: the words that are still to come in this shot, or the next shot.
func next() -> void:
	if not playing or held or _real < NO_TAP:
		return
	var lines: Array = stage.shots[stage.i].get("lines", [])
	if _line + 1 >= lines.size():
		_shot(stage.i + 1)
		return
	_say(_line + 1)
	stage.t = maxf(stage.t, float(lines[_line][0]))


## PAUSE: it waits, words and all, and goes on from there. (A kill ends instead: that's only a picture. This is the
## only time the player hears it.)
func hold(on: bool) -> void:
	held = on
	_ui.visible = not on
	process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_ALWAYS
	if not on:
		_say(_line)                          # the text size may have changed in SETTINGS


## The last word, or SKIP. Safe to call more than once.
func finish() -> void:
	if not playing:
		return
	playing = false
	var prof := get_node_or_null("/root/Profile")
	if prof != null and not prof.data.said.has(id):
		prof.data.said.append(id)
		prof.save()
	for n in _hid:
		if is_instance_valid(n):
			n.visible = true
	_labels(true)
	stage.give_back()
	arena.process_mode = _mode_was
	arena.rig.cam.make_current()
	arena.rig.snap()
	over.emit()
	queue_free()


## Names over things are for finding your way, not for this.
func _labels(on: bool) -> void:
	for l: Label3D in arena.find_children("*", "Label3D", true, false):
		l.layers = 1 if on else 0


## Black bars, the words low down like an ending's, PAUSE and SKIP in the corners, and a tap elsewhere to go on.
func _screen() -> void:
	_ui = CanvasLayer.new()
	_ui.layer = 5
	add_child(_ui)
	var all := Control.new()
	all.name = "Screen"
	all.theme = UI.theme()
	all.set_anchors_preset(Control.PRESET_FULL_RECT)
	all.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed:
			next())
	_ui.add_child(all)
	all.add_child(UI.low_dark())
	var story := UI.story(all)
	UI.low_story(story)
	story[0].get_parent().get_node("Stroke").visible = false
	story[1].visible = false
	words = story[0]
	words.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var pause := UI.button("PAUSE", pause_requested.emit)
	pause.name = "Pause"
	pause.mouse_filter = Control.MOUSE_FILTER_STOP    # the press must not reach the tap-to-advance screen
	pause.offset_left = 28
	pause.offset_right = 170
	pause.offset_top = 28
	pause.offset_bottom = 28 + UI.MIN_TOUCH
	all.add_child(pause)
	var skip := UI.button("SKIP", finish)
	skip.name = "Skip"
	skip.anchor_left = 1.0
	skip.anchor_right = 1.0
	skip.offset_left = -170
	skip.offset_right = -28
	skip.offset_top = 28
	skip.offset_bottom = 28 + UI.MIN_TOUCH
	all.add_child(skip)
