extends Button
## A round button for a thumb in the middle of a fight (Dec 31 2026, Duff: "Buttons need spacing and font love ...
## think of wrr and how its buttons work"). From Wash, Rinse, Regret: round, so the gap to STRIKE and to its
## neighbours is the same all the way round; a finger a little outside still counts; it goes down under the
## thumb at once, glows when now is the time, and goes dull when it isn't. The look is this game's own: painted
## leather and the pen lettering (UI.drawn), flat black and white under HIGH CONTRAST.
## `text` stays the plain label, as on any button; what's painted breaks it into lines that fit the circle.

const UI = preload("res://scripts/ui.gd")
const DISCS := {
	"plain": preload("res://assets/art/ui/disc.png"),
	"lit": preload("res://assets/art/ui/disc_down.png"),
	"dull": preload("res://assets/art/ui/disc_off.png"),
}
const PAINT := 73.0 / 160.0       # the paint's radius on its 160-wide picture (tools/gen_paint_ui.py)
const SLACK := 8.0                # a finger this far outside still counts (WRR's own number)
const DOWN_S := 0.09              # and it stays down at least this long, so a quick tap is seen
const BIGGEST := 27               # the lettering, before the text size setting
const LEAST := 15

var radius := 50.0
var glow := false: set = _set_glow       # now is the time: an enemy shows "!"
var lit := false: set = _set_lit         # switched on
var dull := false: set = _set_dull       # it would do nothing useful now
var fill := 0.0: set = _set_fill         # how far a hold has come (0 to 1)
var _down := 0.0
var _t := 0.0


## `at_once`: it acts when the finger lands, not when it lifts. For what has to be on time.
func setup(label: String, r: float, on_press: Callable, at_once := false) -> void:
	radius = r
	text = label
	clip_text = true                     # the words are painted below; the button's own would push it wide
	custom_minimum_size = Vector2.ONE * r * 2.0
	focus_mode = Control.FOCUS_NONE
	mouse_filter = Control.MOUSE_FILTER_STOP
	action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS if at_once else BaseButton.ACTION_MODE_BUTTON_RELEASE
	for state in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	for c in ["font_color", "font_pressed_color", "font_hover_color", "font_hover_pressed_color", "font_focus_color", "font_disabled_color"]:
		add_theme_color_override(c, Color.TRANSPARENT)
	button_down.connect(func():
		_down = DOWN_S
		queue_redraw())
	button_up.connect(queue_redraw)
	pressed.connect(func():
		var a := get_node_or_null("/root/Audio")
		if a != null:
			a.sfx("click")
		on_press.call())


## Centre it this far in from the side and up from the bottom of the screen.
func dock(right: bool, at: Vector2) -> void:
	anchor_left = 1.0 if right else 0.0
	anchor_right = anchor_left
	anchor_top = 1.0
	anchor_bottom = 1.0
	var x := -at.x if right else at.x
	offset_left = x - radius
	offset_right = x + radius
	offset_top = -at.y - radius
	offset_bottom = -at.y + radius


func say(label: String) -> void:
	if text != label:
		text = label
		queue_redraw()


func _has_point(p: Vector2) -> bool:
	return p.distance_to(size / 2.0) <= radius + SLACK


func _process(dt: float) -> void:
	_t += dt
	if _down > 0.0:
		_down -= dt
		if _down <= 0.0:
			queue_redraw()
	if glow:
		queue_redraw()


func is_down() -> bool:
	return _down > 0.0 or is_pressed()


## The words, one entry a line: as they come, or two lines when that reads bigger in a circle.
func lines() -> PackedStringArray:
	var words := text.replace("●", "").replace("○", "").strip_edges()       # those five dots are the ring now
	if "\n" in words or not " " in words:
		return words.split("\n")
	var best := PackedStringArray([words])
	for i in words.length():
		if words[i] == " ":
			var two := PackedStringArray([words.left(i), words.substr(i + 1)])
			if letters(two) > letters(best):
				best = two
	return best


## The size these lines are painted at: the biggest where every line fits the circle at its own height.
func letters(ls: PackedStringArray) -> int:
	var n := UI.font_size(BIGGEST)
	while n > LEAST and not _fits(ls, n):
		n -= 1
	return n


func _fits(ls: PackedStringArray, n: int) -> bool:
	var room := radius - 7.0
	for i in ls.size():
		var y := absf(i - (ls.size() - 1) / 2.0) * n * 0.95 + n * 0.36      # to the far edge of its capitals
		if y >= room or UI.drawn.get_string_size(ls[i], HORIZONTAL_ALIGNMENT_LEFT, -1, n).x > 2.0 * sqrt(room * room - y * y):
			return false
	return true


func _draw() -> void:
	var c := size / 2.0
	var hc := UI.contrast()
	var down := is_down()
	var r := radius * (0.95 if down else 1.0)
	if glow:
		var far := radius + 9.0 + 3.0 * sin(_t * 8.0)
		var half := far * 128.0 / 117.0
		draw_circle(c, far, Color(UI.key("warn"), 0.22))
		draw_texture_rect(UI.THUMBS.ring, Rect2(c - Vector2.ONE * half, Vector2.ONE * half * 2.0), false, UI.key("warn"))
	if hc:
		draw_circle(c, r, Color("333333") if down or lit else Color.BLACK)
		draw_arc(c, r - 1.5, 0, TAU, 64, UI.key("warn") if glow else Color.WHITE, 3.0, true)
	else:
		var disc: Texture2D = DISCS["lit" if down or lit or glow else "dull" if dull else "plain"]
		var half := r / PAINT / 2.0
		draw_texture_rect(disc, Rect2(c - Vector2.ONE * half, Vector2.ONE * half * 2.0), false)
	if fill > 0.0:
		draw_arc(c, r - 5.0, -PI / 2.0, -PI / 2.0 + TAU * minf(fill, 1.0), 64, UI.key("warn"), 7.0, true)
	var ls := lines()
	var n := letters(ls)
	var ink := UI.ink() if hc or not dull else Color("cfc5b3")
	if not hc and (down or lit or glow):
		ink = Color("fff3dc")
	for i in ls.size():
		var w := UI.drawn.get_string_size(ls[i], HORIZONTAL_ALIGNMENT_LEFT, -1, n).x
		var at := c + Vector2(-w / 2.0, (i - (ls.size() - 1) / 2.0) * n * 0.95 + n * 0.34)
		if not hc:
			draw_string(UI.drawn, at + Vector2(1.5, 2.0), ls[i], HORIZONTAL_ALIGNMENT_LEFT, -1, n, Color(0, 0, 0, 0.75))
			draw_string_outline(UI.drawn, at, ls[i], HORIZONTAL_ALIGNMENT_LEFT, -1, n, 4, Color(0.05, 0.03, 0.02, 0.85))
		draw_string(UI.drawn, at, ls[i], HORIZONTAL_ALIGNMENT_LEFT, -1, n, ink)


func _set_glow(on: bool) -> void:
	if glow != on:
		glow = on
		queue_redraw()


func _set_lit(on: bool) -> void:
	if lit != on:
		lit = on
		queue_redraw()


func _set_dull(on: bool) -> void:
	if dull != on:
		dull = on
		queue_redraw()


func _set_fill(v: float) -> void:
	if fill != v:
		fill = v
		queue_redraw()
