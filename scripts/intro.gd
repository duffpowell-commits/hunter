extends Control
## Intro: the cold open. Tap to go to the next card, SKIP to jump to the title.
## Plays once; after that boot goes straight to the title, so a second play never forces it.
## Nov 26 (8.5 pass, item 4): the template's placeholder cards are gone. Four cards tell a
## first-timer who they are, who they owe, what they do and who to kill first (DESIGN.md story
## spine; writing is placeholder until Duff signs it off).

const UI = preload("res://scripts/ui.gd")
## [line, small line under it]
const CARDS := [
	["You were born dying.", "Your mother made a deal to keep you breathing."],
	["The deal was with Samael Price.\nPrice & Partners. Demons, all of them.", "That's why you're half one."],
	["Now you collect for him.\nYou hunt demons. He takes the debt.", "Every kill pays down what you owe. That's what he says."],
	["First name on the list:\nBROTHER VESPER.", "A preacher in the Pews. Study him unseen, then strike."],
]

var i := 0
var picture: TextureRect                # the room and the person behind the words (tools/render_cards.gd)
var text: Label
var sub: Label
var dots: Label


func _ready() -> void:
	theme = UI.theme()
	var bg := ColorRect.new()
	bg.color = UI.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed:
			next())
	add_child(bg)
	picture = TextureRect.new()
	picture.set_anchors_preset(Control.PRESET_FULL_RECT)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(picture)
	var shade := ColorRect.new()           # the words read first
	shade.color = Color(0.02, 0.02, 0.03, 0.62)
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
	sub = UI.label("", 18, UI.DIM)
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
	var skip := UI.button("SKIP", done)
	skip.anchor_left = 1.0
	skip.anchor_right = 1.0
	skip.offset_left = -170
	skip.offset_right = -24
	skip.offset_top = 28
	skip.offset_bottom = 28 + UI.MIN_TOUCH
	add_child(skip)
	_show()


func _show() -> void:
	picture.texture = load("res://assets/art/cards/%d.jpg" % (i + 1))
	text.text = CARDS[i][0]
	sub.text = CARDS[i][1]
	dots.text = "%d / %d   TAP TO GO ON" % [i + 1, CARDS.size()]
	text.add_theme_color_override("font_color", UI.ACCENT if i == CARDS.size() - 1 else UI.ink())
	if i == CARDS.size() - 1 and not UI.contrast():       # the first name on the list, in the game's lettering
		text.add_theme_font_override("font", UI.LETTERING)
	else:
		text.remove_theme_font_override("font")
	get_node("/root/Subs").clear()


func next() -> void:
	i += 1
	if i >= CARDS.size():
		done()
	else:
		_show()


func done() -> void:
	get_node("/root/Settings").set_value("intro_seen", true)
	get_tree().change_scene_to_file("res://scenes/title.tscn")


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		done()
