extends CanvasLayer
## Autoload "Subs": captions at the bottom of the screen.
##   Subs.say("Mara: Get down!")   spoken lines (only when the Subtitles setting is on)
##   Subs.cue("[door slams]")      important sounds; also only with Subtitles on
## Newest wins (Nov 26, 8.5 pass): the blind first-timer read captions seconds after the sound,
## piled up behind each other. Now at most one line waits; a new one replaces it, and it cuts in
## once the line on screen has been up for MIN_SHOW. Spoken lines (not "[...]" cues) always run their
## full time, so a sound cue never wipes dialogue. Cleared on scene change and on death.

const UI = preload("res://scripts/ui.gd")

var _queue: Array[String] = []
var _label: Label
var _bg: PanelContainer
var _left := 0.0
var _shown := 0.0
var _fitted_for: Node                 # the scene that asked for its own caption width
var _spoken := false                  # the line up is dialogue: it runs its full time, cues wait
const MIN_SHOW := 0.45


func _ready() -> void:
	layer = 110
	process_mode = Node.PROCESS_MODE_ALWAYS
	_bg = PanelContainer.new()
	# Bottom centre, between the thumbs: the corners belong to the buttons (wide, Dec 22 2026).
	_bg.anchor_top = 1.0
	_bg.anchor_bottom = 1.0
	_bg.offset_bottom = -16
	_bg.offset_top = -16
	_bg.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_middle()
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0.75)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	_bg.add_theme_stylebox_override("panel", sb)
	add_child(_bg)
	_label = Label.new()
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg.add_child(_label)
	_bg.visible = false
	get_tree().scene_changed.connect(func():
		clear()
		if _fitted_for != get_tree().current_scene:
			_middle())


## The middle half of the screen: every screen but the fight.
func _middle() -> void:
	_bg.anchor_left = 0.25
	_bg.anchor_right = 0.75
	_bg.offset_left = 0
	_bg.offset_right = 0


## Keep captions this far from the left and right edges while `for_scene` is up (the game calls it with
## what its buttons take).
func between(left: float, right: float, for_scene: Node) -> void:
	_fitted_for = for_scene
	_bg.anchor_left = 0.0
	_bg.anchor_right = 1.0
	_bg.offset_left = left
	_bg.offset_right = -right


func say(line: String) -> void:
	var s := get_node_or_null("/root/Settings")
	if s != null and not s.get_value("subtitles"):
		return
	_queue.clear()
	_queue.append(line)


func cue(sound: String) -> void:
	say(sound)


func clear() -> void:
	_queue.clear()
	_left = 0.0
	_bg.visible = false


func showing() -> String:
	return _label.text if _bg.visible else ""


func _process(dt: float) -> void:
	_shown += dt
	if _left > 0.0 and _queue.size() > 0 and _shown >= MIN_SHOW and not _spoken:
		_left = 0.0
	if _left > 0.0:
		_left -= dt
		if _left <= 0.0:
			_bg.visible = false
	if _left <= 0.0 and _queue.size() > 0:
		var line: String = _queue.pop_front()
		_label.text = line
		_label.add_theme_font_size_override("font_size", UI.font_size(22))
		_label.add_theme_color_override("font_color", UI.ink())
		_bg.visible = true
		_shown = 0.0
		_spoken = not line.begins_with("[")
		_left = 1.2 + 0.3 * line.split(" ").size()
