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
	text = UI.label("", 30)
	text.set_anchors_preset(Control.PRESET_CENTER)
	text.custom_minimum_size = Vector2(440, 0)
	text.grow_horizontal = Control.GROW_DIRECTION_BOTH
	text.grow_vertical = Control.GROW_DIRECTION_BOTH
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(text)
	sub = UI.label("", 18, UI.DIM)
	sub.set_anchors_preset(Control.PRESET_CENTER)
	sub.custom_minimum_size = Vector2(440, 0)
	sub.grow_horizontal = Control.GROW_DIRECTION_BOTH
	sub.offset_top = 110
	sub.offset_bottom = 170
	sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(sub)
	dots = UI.label("", 18, UI.DIM)
	dots.anchor_top = 1.0
	dots.anchor_bottom = 1.0
	dots.anchor_right = 1.0
	dots.offset_top = -120
	dots.offset_bottom = -70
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
	if i < 0:
		text.text = str(ending.get("title", "THE END"))
		sub.text = ""
		text.add_theme_color_override("font_color", UI.ACCENT)
	else:
		text.text = str(cards()[i][0])
		sub.text = str(cards()[i][1])
		text.add_theme_color_override("font_color", UI.ink())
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
	text.visible = false
	sub.visible = false
	dots.text = "HOLD TO SPEED UP"
	roll = VBoxContainer.new()
	roll.name = "Credits"
	roll.add_theme_constant_override("separation", 6)
	roll.anchor_left = 0.5
	roll.anchor_right = 0.5
	roll.offset_left = -230
	roll.offset_right = 230
	roll.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for line: Array in GameData.load_json("endings").get("credits", []):
		var head := UI.label(str(line[0]), 26 if str(line[1]).is_empty() else 18, UI.ACCENT if str(line[1]).is_empty() else UI.DIM)
		head.custom_minimum_size = Vector2(460, 0)
		roll.add_child(head)
		if not str(line[1]).is_empty():
			var body := UI.label(str(line[1]), 22)
			body.custom_minimum_size = Vector2(460, 0)
			roll.add_child(body)
		var gap := Control.new()
		gap.custom_minimum_size = Vector2(0, 46)
		roll.add_child(gap)
	add_child(roll)
	move_child(roll, 1)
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
