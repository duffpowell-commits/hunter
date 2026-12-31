extends RefCounted
## One place for the look and the touch rules. Every screen builds its UI with these helpers,
## so text size, high contrast and colorblind colours apply everywhere.
##
## Wide rule (Duff, Dec 22 2026): games are widescreen unless he says otherwise. The UI canvas is
## 960x540 and "expand" makes it wider on a phone (about 1170x540), never taller. So height is the
## scarce side: 540 units hold a title, three or four buttons and no more. Put things side by side
## (`columns`), and let `sheet` scroll what still doesn't fit.
##
## Touch rule: the short side of the UI canvas is 540. On a typical 1080-pixel, ~420 dpi phone one
## unit is ~0.77 dp, so 48 dp is ~62 units. MIN_TOUCH = 72 leaves room for fat fingers; GAP keeps
## buttons from touching.
## Why "UI canvas" (Hunter, Nov 21): the project base is 1280x720 (docs/BUILD_SPEC.md), and
## display/window/stretch/scale = 1.3333 in project.godot makes the UI canvas 960x540, so these
## numbers hold.

## The game's two fonts. scripts/fonts.gd fills them, and swaps both for plain letters under HIGH CONTRAST.
static var small := FontVariation.new()
static var drawn := FontVariation.new()

const MIN_TOUCH := 72
const GAP := 18
const SHEET_MARGIN := 12          # a sheet never gets closer to the top and bottom than this

const BG := Color("0f0c0b")
const PANEL := Color("1d1714")
const INK := Color("e9e4d8")
const DIM := Color("b3a797")
const ACCENT := Color("e8a33d")

## Key gameplay colours. Normal set, then Okabe-Ito (safe for every common colour blindness).
const KEYS := {
	"good": [Color("4cc35a"), Color("009e73")],
	"bad": [Color("e5484d"), Color("d55e00")],
	"info": [Color("4f8ef7"), Color("56b4e9")],
	"warn": [Color("f2c94c"), Color("f0e442")],
}


static func _s() -> Node:
	return (Engine.get_main_loop() as SceneTree).root.get_node_or_null("Settings")


static func key(name: String) -> Color:
	var s := _s()
	var cb: bool = s != null and s.get_value("colorblind")
	return KEYS[name][1 if cb else 0]


static func contrast() -> bool:
	var s := _s()
	return s != null and s.get_value("high_contrast")


static func font_size(base: int) -> int:
	var s := _s()
	var k: float = s.text_scale() if s != null else 1.0
	return int(round(base * k))


static func ink() -> Color:
	return Color.WHITE if contrast() else INK


static func panel_color() -> Color:
	return Color.BLACK if contrast() else PANEL


## The painted pieces every screen is built from (tools/gen_paint_ui.py; Dec 29 2026, Duff: "match art
## throughout the entire game in the style that we've locked in"). High contrast swaps them for flat black and white.
const ART := "res://assets/art/ui/%s.png"
## Drawn straight onto the glass by the thumbs' halves, so they have to stay loaded.
const THUMBS := {
	"ring": preload("res://assets/art/ui/ring.png"),
	"knob": preload("res://assets/art/ui/knob.png"),
	"knob_dim": preload("res://assets/art/ui/knob_dim.png"),
	"fist": preload("res://assets/art/ui/fist.png"),
}


## A painted plate that stretches to any size: its edge and shadow keep their shape, the paint inside is stretched.
## `out` = how far its shadow falls outside the control, so the paint itself stays the size of the touch target.
static func painted(piece: String, margin: float, pad: Vector2, out := 5.0) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = load(ART % piece)
	sb.set_texture_margin_all(margin)
	sb.set_expand_margin_all(out)
	sb.content_margin_left = pad.x
	sb.content_margin_right = pad.x
	sb.content_margin_top = pad.y
	sb.content_margin_bottom = pad.y
	return sb


static func _flat(bg: Color, edge: Color, pad: Vector2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = edge
	sb.set_corner_radius_all(14)
	sb.set_border_width_all(3)
	sb.content_margin_left = pad.x
	sb.content_margin_right = pad.x
	sb.content_margin_top = pad.y
	sb.content_margin_bottom = pad.y
	return sb


## The dark strip behind a line of words over the game: captions, tips, a voice, the key list.
static func strip(pad := Vector2(14, 10), tint := Color.WHITE) -> StyleBox:
	if contrast():
		return _flat(Color(0, 0, 0, 0.95), Color.WHITE, pad)
	var sb := painted("strip", 16, pad, 3.0)
	sb.modulate_color = tint
	return sb


static func theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = font_size(22)
	var hc := contrast()
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		var pad := Vector2(18, 10)
		var sb: StyleBox
		if hc:
			sb = _flat(Color.BLACK if state != "pressed" else Color("333333"), Color.WHITE, pad)
		else:
			sb = painted({"pressed": "button_down", "disabled": "button_off"}.get(state, "button"), 24, pad)
			if state == "hover":
				(sb as StyleBoxTexture).modulate_color = Color(1.18, 1.14, 1.08)
		t.set_stylebox(state, "Button", sb)
	t.set_font("font", "Button", drawn)             # the lettering Duff picked, on every button (Dec 31 2026)
	t.set_color("font_color", "Button", ink())
	t.set_color("font_pressed_color", "Button", ACCENT if hc else Color("fff0d6"))
	t.set_color("font_hover_color", "Button", ink())
	t.set_color("font_disabled_color", "Button", DIM)
	t.set_color("font_color", "Label", ink())
	t.set_stylebox("panel", "PanelContainer", _flat(Color.BLACK, Color.WHITE, Vector2(24, 22)) if hc else painted("sheet", 44, Vector2(24, 22), 6.0))
	# Sliders: a fat grabber so a thumb can hold it.
	var grab: Texture2D = load(ART % "grab")
	t.set_icon("grabber", "HSlider", grab)
	t.set_icon("grabber_highlight", "HSlider", grab)
	var rail := _flat(Color(0, 0, 0, 0.35), Color.TRANSPARENT, Vector2(4, 4))
	rail.set_border_width_all(0)
	rail.set_corner_radius_all(4)
	t.set_stylebox("scroll", "VScrollBar", rail)
	for state in ["grabber", "grabber_highlight", "grabber_pressed"]:
		var thumb := rail.duplicate()
		thumb.bg_color = Color.WHITE if hc else Color("8a6d4c")
		t.set_stylebox(state, "VScrollBar", thumb)
	for state in ["grabber_area", "grabber_area_highlight"]:
		var full := rail.duplicate()
		full.bg_color = Color.WHITE if hc else Color("a8682a")
		t.set_stylebox(state, "HSlider", full)
	t.set_stylebox("slider", "HSlider", _flat(Color("4a4a4a"), Color.WHITE, Vector2(8, 8)) if hc else painted("track", 9, Vector2(8, 8), 1.0))
	return t


static func button(text: String, on_press: Callable = Callable(), h: int = MIN_TOUCH) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_PASS   # a finger drag that starts on a button still scrolls its list
	b.custom_minimum_size = Vector2(0, h)
	b.add_theme_font_size_override("font_size", font_size(26))
	if on_press.is_valid():
		b.pressed.connect(func():
			var a: Node = (Engine.get_main_loop() as SceneTree).root.get_node_or_null("Audio")
			if a != null:
				a.sfx("click")
			on_press.call())
	return b


## A painted picture on the left of a button (an item, a trophy, whose voice it is), beside the words.
static func with_picture(b: Button, kind: String, id: String, px: int = 56) -> Button:
	var tex := picture(kind, id)
	if tex != null:
		b.icon = tex
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", px)
		b.add_theme_constant_override("h_separation", 10)
		b.add_theme_color_override("icon_disabled_color", Color(0.55, 0.5, 0.46, 0.8))
	return b


## kind = "items" (tools/render_items.gd) or "faces" (tools/render_portraits.gd). Null when nobody painted it.
static func picture(kind: String, id: String) -> Texture2D:
	var path := "res://assets/art/%s/%s.%s" % [kind, id, "jpg" if kind == "faces" else "png"]
	return load(path) if not id.is_empty() and ResourceLoader.exists(path) else null


static func label(text: String, size: int = 22, color: Color = Color(0, 0, 0, 0)) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", font_size(size))
	l.add_theme_color_override("font_color", color if color.a > 0 else ink())
	return l


## A heading in the game's own lettering (plain letters under HIGH CONTRAST: they are the easier ones to read).
static func title(text: String, size: int = 28, color: Color = Color(0, 0, 0, 0)) -> Label:
	var l := label(text, size, color)
	l.add_theme_font_override("font", drawn)
	return l


## The same for words that stand in the world: a boss's warning, a station's name.
static func letter(l: Label3D) -> Label3D:
	l.font = drawn
	return l


## A story card's words, lettered like the title: gold drawn letters, the title's pen stroke, a small plain line.
## For the introduction and the endings (Duff, Dec 30 2026: "match the title fonts and keep that same kind of design").
## Returns [the line, the small line]. They stand on the TAP TO GO ON line and grow up, off the faces in the pictures.
static func story(parent: Control) -> Array[Label]:
	var box := VBoxContainer.new()
	box.name = "Story"
	box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	box.offset_bottom = -102
	box.offset_top = -102
	box.custom_minimum_size = Vector2(880, 0)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	box.add_theme_constant_override("separation", 6)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(box)
	var line := title("", 42, ACCENT)
	line.add_theme_font_size_override("font_size", mini(font_size(42), 50))
	line.add_theme_constant_override("line_spacing", 0)
	line.add_theme_color_override("font_outline_color", Color(0.04, 0.03, 0.02))
	line.add_theme_constant_override("outline_size", 10)
	line.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	line.add_theme_constant_override("shadow_offset_x", 3)
	line.add_theme_constant_override("shadow_offset_y", 4)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(line)
	var stroke := TextureRect.new()
	stroke.name = "Stroke"
	stroke.texture = load("res://assets/art/ui/flourish.png")
	stroke.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stroke.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	stroke.custom_minimum_size = Vector2(0, 58)
	stroke.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(stroke)
	var small_line := label("", 22)
	small_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(small_line)
	return [line, small_line]


## The introduction's lettering, but smaller and along the bottom edge, like subtitles: where somebody is standing where
## the introduction's words go (Duff, Dec 31 2026: the big gold lines ran across people's bodies). `words` from story().
const WORDS_UP := 18                # canvas units from the bottom edge to the last line


static func low_story(words: Array[Label]) -> void:
	var box: VBoxContainer = words[0].get_parent()
	box.offset_top = -WORDS_UP
	box.offset_bottom = -WORDS_UP
	box.add_theme_constant_override("separation", 0)
	words[1].add_theme_font_size_override("font_size", mini(font_size(19), 25))
	(box.get_node("Stroke") as Control).custom_minimum_size.y = 24


## The dark low words stand on: only the bottom of the picture, so the faces keep their light.
static func low_dark() -> TextureRect:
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


## A row of equal columns for a sheet or a menu: the wide-screen way to fit more buttons without
## scrolling. Fill it like a VBox; items flow left to right, then down. Long button names wrap
## inside their column, so the biggest text size makes a taller row, not a sheet wider than the phone.
static func columns(n: int = 2, wrap := true) -> GridContainer:
	var g := GridContainer.new()
	g.columns = n
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g.add_theme_constant_override("h_separation", GAP)
	g.add_theme_constant_override("v_separation", GAP)
	g.child_entered_tree.connect(func(c: Node):
		if c is Control:
			(c as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if wrap and c is Button:
			(c as Button).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART)
	return g




## A button whose size is fixed by where it sits (the fight's corner buttons): the words shrink to fit it,
## so a longer label or bigger text never pushes it over the button next door.
static func set_fitted(b: Button, text: String, base: int = 24) -> void:
	if b.has_method("say"):               # a round one fits its own words
		b.call("say", text)
		return
	var want := font_size(base)
	if b.text == text and b.get_meta("fitted", 0) == want:
		return
	b.text = text
	b.set_meta("fitted", want)
	var room := Vector2(absf(b.offset_right - b.offset_left) - 40, b.custom_minimum_size.y - 20)
	b.add_theme_font_size_override("font_size", fit_size(text, want, room, drawn))


## The biggest font size, up to `want`, at which `text` (one line per line break) fits `room`.
static func fit_size(text: String, want: int, room: Vector2, f: Font = ThemeDB.fallback_font) -> int:
	var n := want
	while n > 12:
		var s := f.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, n)
		if s.x <= room.x and s.y <= room.y:
			break
		n -= 1
	return n


## A word painted straight onto the glass, centred on `at` (its foot) and dark-edged, so it reads over a candle as well
## as over the dark: STRIKE, MOVE and the line under them.
static func write(on: CanvasItem, at: Vector2, text: String, base: int, room: float) -> void:
	var n := fit_size(text, font_size(base), Vector2(room, 200), drawn)
	var from := at - Vector2(drawn.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, n).x / 2.0, 0)
	on.draw_string_outline(drawn, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, n, 6, Color(0.04, 0.03, 0.02, 0.9))
	on.draw_string(drawn, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, n, ink())


## In the fight: a strip across the top between the two columns of buttons, under the HP readout. The pad
## side keeps more room (combo and weapon sit there), and it mirrors with LEFT-HANDED CONTROLS.
const STICK_SIDE := 192
const PAD_SIDE := 302
## With LARGE or HUGE text it reaches down beside the round buttons, so it keeps between SIGHT and COUNTER.
const STICK_SIDE_BIG := 254
const PAD_SIDE_BIG := 316

static func top_strip(c: Control) -> void:
	var s := _s()
	var left: bool = s != null and s.get_value("left_handed")
	c.anchor_left = 0.0
	c.anchor_right = 1.0
	var big := font_size(100) > 100
	var by_stick := STICK_SIDE_BIG if big else STICK_SIDE
	var by_pad := PAD_SIDE_BIG if big else PAD_SIDE
	c.offset_left = by_pad if left else by_stick
	c.offset_right = -(by_stick if left else by_pad)
	var read := c.get_parent().get_node_or_null("Readout") as Control
	c.offset_top = maxf(96.0, read.get_rect().end.y + 9.0 if read != null else 0.0)
	c.offset_bottom = c.offset_top

## The other place for a line in a box: along the bottom, between the buttons. `slot` = left edge, right edge, lowest line.
static func low_strip(c: Control, slot: Vector3) -> void:
	c.anchor_left = 0.0
	c.anchor_right = 0.0
	c.anchor_top = 0.0
	c.anchor_bottom = 0.0
	c.offset_left = slot.x
	c.offset_right = slot.y
	c.grow_vertical = Control.GROW_DIRECTION_BEGIN
	c.offset_top = slot.z
	c.offset_bottom = slot.z

## A sheet's heading with its close button beside it, so closing never scrolls out of reach and costs no
## row of its own. `sub` is an optional small line under the heading.
static func heading(box: VBoxContainer, words_: String, close_text: String = "CLOSE", sub: String = "", on_close: Callable = Callable()) -> Button:
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", GAP)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", 0)
	words.add_child(title(words_, 28, ACCENT))
	if not sub.is_empty():
		words.add_child(label(sub, 16, DIM))
	top.add_child(words)
	var b := button(close_text, on_close if on_close.is_valid() else func(): close_sheet(box))
	b.name = "Close"
	b.custom_minimum_size.x = 160
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(b)
	box.add_child(top)
	return b


## A list that scrolls on its own under a sheet's heading: `columns` inside, as tall as the screen has left
## after `reserve` units of heading, margins and anything else on the sheet. Returns the columns to fill.
static func scroll_list(box: VBoxContainer, n: int = 2, reserve: float = 190.0, list_name: String = "List") -> GridContainer:
	var scroll := ScrollContainer.new()
	scroll.name = list_name
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.scroll_deadzone = 12
	box.add_child(scroll)
	var root := box.get_meta("sheet") as Control
	var fit := func(): scroll.custom_minimum_size.y = maxf(3 * MIN_TOUCH, root.get_viewport().get_visible_rect().size.y - reserve)
	fit.call()
	root.resized.connect(fit)
	var col := columns(n)
	scroll.add_child(col)
	return col

## A modal sheet: dims everything under it and swallows touches. Returns the VBox to fill.
## The sheet node itself is box.get_meta("sheet"); free it to close.
## Taller than the screen (big text, many rows)? It scrolls, so the last button is always reachable.
static func sheet(parent: Node, width: int = 460) -> VBoxContainer:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.theme = theme()
	root.process_mode = Node.PROCESS_MODE_ALWAYS
	root.add_to_group("sheet")
	parent.add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.7)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(minf(width, parent.get_viewport().get_visible_rect().size.x - 2 * SHEET_MARGIN), 0)
	center.add_child(panel)
	var scroll := ScrollContainer.new()
	scroll.name = "SheetScroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.scroll_deadzone = 12          # a tap that wobbles is still a tap
	panel.add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", GAP)
	scroll.add_child(box)
	var fit := func():
		var room := root.size.y - 2 * SHEET_MARGIN - panel.get_theme_stylebox("panel").get_minimum_size().y
		scroll.custom_minimum_size.y = minf(ceilf(box.get_combined_minimum_size().y), maxf(room, MIN_TOUCH))
	box.minimum_size_changed.connect(fit)
	root.resized.connect(fit)
	box.set_meta("sheet", root)
	return box


static func close_sheet(box: Node) -> void:
	if is_instance_valid(box) and box.has_meta("sheet"):
		box.get_meta("sheet").queue_free()


## Short haptic tick, respecting the Vibration setting.
static func buzz(ms: int = 30) -> void:
	var s := _s()
	if s != null and s.get_value("vibration"):
		Input.vibrate_handheld(ms)
