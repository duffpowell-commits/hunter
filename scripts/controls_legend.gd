extends PanelContainer
## On-screen controls legend: "JUMP  SPACE / PAD 0" for each action a scene uses.
## On by default (Settings -> CONTROLS LEGEND). Shows once the player touches a key or a pad;
## touch players already see labelled buttons, so it stays out of their way (no text walls).
## Use: add_child(ControlsLegend.make(["jump", "attack", "dodge", "pause"]))

const ControlsLegend = preload("res://scripts/controls_legend.gd")
const UI = preload("res://scripts/ui.gd")

var actions: Array = []
var top := 120.0                      # distance from the top edge (clear the scene's HUD)
var on_left := false                   # which side
var room := Vector2.ZERO               # set = sit in the bottom corner instead, text shrunk to fit this
var used_keys := false                 # set by the first key / pad press
var _label: Label


static func make(acts: Array) -> PanelContainer:
	var l: PanelContainer = ControlsLegend.new()
	l.actions = acts
	return l


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(UI.panel_color(), 0.8)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(10)
	add_theme_stylebox_override("panel", sb)
	_label = UI.label("", 18)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	add_child(_label)
	anchor_left = 0.0 if on_left else 1.0
	anchor_right = anchor_left
	grow_horizontal = Control.GROW_DIRECTION_END if on_left else Control.GROW_DIRECTION_BEGIN
	offset_right = 12 if on_left else -12
	offset_left = offset_right
	if room != Vector2.ZERO:
		anchor_top = 1.0
		anchor_bottom = 1.0
		grow_vertical = Control.GROW_DIRECTION_BEGIN
		offset_top = -12
		offset_bottom = -12
	else:
		offset_top = top
	get_node("/root/Settings").changed.connect(func(_k): refresh())
	refresh()


func _input(e: InputEvent) -> void:
	if used_keys and e is InputEventScreenTouch:       # back to thumbs: the buttons say it themselves
		used_keys = false
		refresh()
	if not used_keys and (e is InputEventKey or e is InputEventJoypadButton or
			(e is InputEventJoypadMotion and absf((e as InputEventJoypadMotion).axis_value) > 0.5)):
		used_keys = true
		refresh()


func refresh() -> void:
	var c: Node = get_node("/root/Controls")
	var lines := []
	for a in actions:
		lines.append("%s  %s" % [c.ACTIONS.get(a, a), c.describe(a)])
	_label.text = "\n".join(lines)
	if room != Vector2.ZERO:
		_label.add_theme_font_size_override("font_size", UI.fit_size(_label.text, UI.font_size(18), room))
	visible = used_keys and bool(get_node("/root/Settings").get_value("show_legend"))
