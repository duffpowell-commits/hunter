extends Control
## The ending: its title, its scene, played live behind a line a shot (tap to go on), then the credits
## roll, then the title screen (M8, Dec 16 2026; the scenes Dec 31). The scene: scripts/ending_stage.gd.
## Which ending: EndingRules.pending, set by game.gd when you pick at Price's desk.
## Android back and SKIP jump to the credits, then to the title: never a dead end.

const UI = preload("res://scripts/ui.gd")
const GameData = preload("res://scripts/game_data.gd")
const EndingRules = preload("res://scripts/ending_rules.gd")
const Stage = preload("res://scripts/ending_stage.gd")

const ROLL_SPEED := 70.0           # canvas units a second
const FAST := 5.0                  # a held tap speeds the roll up
const WORDS_UP := 18                # canvas units from the bottom edge to the last line
const BLACK := 2.2                 # seconds a shot that ends in the dark stays there before the credits

var ending: Dictionary
var i := -1                        # -1 = the ending's title card
var in_credits := false
var finished := false
var text: Label
var sub: Label
var dots: Label
var skip: Button
var stage: Stage                        # the scene behind the words
var black: ColorRect
var _black_t := 0.0
var roll: VBoxContainer
var _fast := false


func _ready() -> void:
	theme = UI.theme()
	var data := GameData.load_json("endings")
	ending = EndingRules.by_id(EndingRules.pending, data)
	if ending.is_empty():
		var prof := get_node_or_null("/root/Profile")
		ending = EndingRules.fallback(prof.data if prof != null else {}, data)
	stage = Stage.new()
	add_child(stage)
	stage.setup(ending, get_node("/root/Settings").get_value("low_graphics"))
	stage.fill()
	var touch := Control.new()
	touch.set_anchors_preset(Control.PRESET_FULL_RECT)
	touch.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton:
			_fast = e.pressed
			if e.pressed and not in_credits:
				next())
	add_child(touch)
	var shade := ColorRect.new()           # behind the credits
	shade.name = "Shade"
	shade.color = Color(0.03, 0.02, 0.02, 0.0)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	add_child(_low_dark())
	black = ColorRect.new()
	black.name = "Black"
	black.color = Color.BLACK
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	black.visible = false
	add_child(black)
	var words := UI.story(self)
	text = words[0]
	sub = words[1]
	_low_words()
	dots = UI.label("", 16, UI.DIM)
	dots.add_theme_font_size_override("font_size", mini(UI.font_size(16), 16))      # it shares the words' last row on a short phone
	dots.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT      # out of the words' way, and of the names' later
	dots.anchor_top = 1.0
	dots.anchor_bottom = 1.0
	dots.anchor_right = 1.0
	dots.offset_right = -28
	dots.offset_top = -44
	dots.offset_bottom = -14
	dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dots)
	skip = UI.button("SKIP", skip_ahead)
	skip.name = "Skip"
	skip.anchor_left = 1.0
	skip.anchor_right = 1.0
	skip.offset_left = -170
	skip.offset_right = -28
	skip.offset_top = 28
	skip.offset_bottom = 28 + UI.MIN_TOUCH
	add_child(skip)
	get_node("/root/Subs").clear()
	get_node("/root/Audio").music_layers("music_loop", "music_combat")
	_show()


## The introduction's lettering, but smaller and along the bottom edge, like subtitles: here somebody is standing where
## the introduction's words go (Duff, Dec 31 2026: the big gold lines ran across people's bodies).
func _low_words() -> void:
	var story: VBoxContainer = get_node("Story")
	story.offset_top = -WORDS_UP
	story.offset_bottom = -WORDS_UP
	story.add_theme_constant_override("separation", 0)
	sub.add_theme_font_size_override("font_size", mini(UI.font_size(19), 25))
	(story.get_node("Stroke") as Control).custom_minimum_size.y = 24


## The dark the words stand on: only the bottom of the picture, so the faces keep their light.
func _low_dark() -> TextureRect:
	var g := Gradient.new()
	g.set_color(0, Color(0.03, 0.02, 0.02, 0.0))
	g.set_color(1, Color(0.03, 0.02, 0.02, 0.92))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.width = 4
	tex.height = 128
	tex.fill_to = Vector2(0, 1)
	var r := TextureRect.new()
	r.name = "LowDark"
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.anchor_top = 0.66
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## The lines after the title, one a shot.
func cards() -> Array:
	return ending.get("shots", []).slice(1).map(func(s): return s.say)


func _show() -> void:
	stage.show_shot(i + 1)
	text.add_theme_font_size_override("font_size", mini(UI.font_size(42), 50) if i < 0 else mini(UI.font_size(28), 36))
	if i < 0:
		text.text = str(ending.get("title", "THE END"))
		sub.text = ""
	else:
		text.text = str(cards()[i][0])
		sub.text = str(cards()[i][1])
	dots.text = "%d / %d   TAP TO GO ON" % [i + 2, cards().size() + 1]


## Tap: the next card; after the last one, the credits.
func next() -> void:
	if in_credits:
		return
	i += 1
	if i >= cards().size():
		start_credits()
	else:
		_show()


func start_credits() -> void:
	if in_credits:
		return
	in_credits = true
	skip.visible = true
	get_node("Story").visible = false
	dots.text = "HOLD TO SPEED UP"
	get_node("Shade").color.a = 0.72       # the last shot plays on, further back, behind the names
	get_node("LowDark").visible = false
	roll = VBoxContainer.new()
	roll.name = "Credits"
	roll.add_theme_constant_override("separation", 6)
	roll.anchor_left = 0.5
	roll.anchor_right = 0.5
	roll.offset_left = -300
	roll.offset_right = 300
	roll.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for line: Array in GameData.load_json("endings").get("credits", []):
		var head := UI.title(str(line[0]), 30, UI.ACCENT) if str(line[1]).is_empty() else UI.label(str(line[0]), 18, UI.DIM)
		head.custom_minimum_size = Vector2(600, 0)
		roll.add_child(head)
		if not str(line[1]).is_empty():
			var body := UI.label(str(line[1]), 22)
			body.custom_minimum_size = Vector2(600, 0)
			roll.add_child(body)
		var gap := Control.new()
		gap.custom_minimum_size = Vector2(0, 46)
		roll.add_child(gap)
	add_child(roll)
	move_child(roll, skip.get_index())     # over the picture and its shade, under SKIP
	roll.position.y = size.y


func _process(dt: float) -> void:
	if stage.dark() and not in_credits:    # cut to black: no words, no more scene, then the names
		black.visible = true
		get_node("Story").visible = false
		skip.visible = false
		dots.text = ""
		_black_t += dt
		if _black_t >= BLACK:
			start_credits()
		return
	if not in_credits or finished or roll == null:
		return
	roll.position.y -= ROLL_SPEED * (FAST if _fast else 1.0) * dt
	if roll.position.y + roll.size.y < 0.0:
		done()


## SKIP and Android back: cards -> credits -> title.
func skip_ahead() -> void:
	if in_credits:
		done()
	else:
		start_credits()


func done() -> void:
	if finished:
		return
	finished = true
	EndingRules.pending = ""
	get_tree().change_scene_to_file("res://scenes/title.tscn")


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		skip_ahead()


func bug_state() -> String:
	return "ending: %s card %d credits %s" % [str(ending.get("id", "?")), i, str(in_credits)]
