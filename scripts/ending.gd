extends Control
## The ending: the title of the ending you earned, its cards (tap to go on), then the credits
## roll, then the title screen (M8, Dec 16 2026). Built like the intro (scripts/intro.gd).
## Which ending: EndingRules.pending, set by game.gd when you COLLECT at Price & Partners; opened
## any other way it falls back to the profile's corruption band.
## Android back and SKIP jump to the credits, then to the title: never a dead end.

const UI = preload("res://scripts/ui.gd")
const GameData = preload("res://scripts/game_data.gd")
const EndingRules = preload("res://scripts/ending_rules.gd")

const ROLL_SPEED := 70.0           # canvas units a second
const FAST := 5.0                  # a held tap speeds the roll up

var ending: Dictionary
var i := -1                        # -1 = the ending's title card
var in_credits := false
var finished := false
var text: Label
var sub: Label
var dots: Label
var skip: Button
var picture: TextureRect                # the place behind the words (data/endings.json "art")
var roll: VBoxContainer
var _fast := false


func _ready() -> void:
	theme = UI.theme()
	var data := GameData.load_json("endings")
	ending = EndingRules.by_id(EndingRules.pending, data)
	if ending.is_empty():
		var prof := get_node_or_null("/root/Profile")
		ending = EndingRules.pick(int(prof.data.corruption) if prof != null else 0, data)
	var bg := ColorRect.new()
	bg.color = UI.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton:
			_fast = e.pressed
			if e.pressed and not in_credits:
				next())
	add_child(bg)
	picture = TextureRect.new()
	picture.set_anchors_preset(Control.PRESET_FULL_RECT)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(picture)
	var shade := ColorRect.new()           # the words read first
	shade.name = "Shade"
	shade.color = Color(0.03, 0.02, 0.02, 0.55)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	text = UI.label("", 30)
	text.set_anchors_preset(Control.PRESET_CENTER)
	text.custom_minimum_size = Vector2(700, 0)
	text.grow_horizontal = Control.GROW_DIRECTION_BOTH
	text.grow_vertical = Control.GROW_DIRECTION_BOTH
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(text)
	sub = UI.label("", 18)
	sub.set_anchors_preset(Control.PRESET_CENTER)
	sub.custom_minimum_size = Vector2(700, 0)
	sub.grow_horizontal = Control.GROW_DIRECTION_BOTH
	sub.offset_top = 90
	sub.offset_bottom = 150
	sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(sub)
	dots = UI.label("", 18, UI.DIM)
	dots.anchor_top = 1.0
	dots.anchor_bottom = 1.0
	dots.anchor_right = 1.0
	dots.offset_top = -76
	dots.offset_bottom = -26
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


func cards() -> Array:
	return ending.get("cards", [])


func _show() -> void:
	_paint(i + 1)
	if i < 0:
		text.text = str(ending.get("title", "THE END"))
		sub.text = ""
		text.add_theme_color_override("font_color", UI.ACCENT)
		if not UI.contrast():
			text.add_theme_font_override("font", UI.LETTERING)
	else:
		text.remove_theme_font_override("font")
		text.text = str(cards()[i][0])
		sub.text = str(cards()[i][1])
		text.add_theme_color_override("font_color", UI.ink())
	dots.text = "%d / %d   TAP TO GO ON" % [i + 2, cards().size() + 1]


func _paint(n: int) -> void:
	var art: Array = ending.get("art", [])
	var path := "res://assets/art/cards/%s.jpg" % str(art[clampi(n, 0, art.size() - 1)]) if not art.is_empty() else ""
	picture.texture = load(path) if ResourceLoader.exists(path) else null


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
	text.visible = false
	sub.visible = false
	dots.text = "HOLD TO SPEED UP"
	dots.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT   # the names roll up the middle
	dots.offset_right = -28
	get_node("Shade").color.a = 0.72       # the last picture stays, further back, behind the names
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
	move_child(roll, 3)                    # over the picture and its shade, under SKIP
	roll.position.y = size.y


func _process(dt: float) -> void:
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
