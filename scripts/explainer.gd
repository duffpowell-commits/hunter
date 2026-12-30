extends PanelContainer
## One-line explainers (Nov 26, 8.5 pass, item 6). The blind first-timer saw HEAT, PARTS, CORR,
## STUDY and the weapon count change and never learned what they meant. The first time each one
## changes, a single line slides in under the HUD for a few seconds, once ever
## (user://explain.cfg). game.gd calls watch(values) every frame with what the HUD shows.

const UI = preload("res://scripts/ui.gd")
const PATH := "user://explain.cfg"
const SHOW_FOR := 5.0
const LINES := {
	"cash": "$ CASH: pay for crafting and Furfur's mercies.",
	"heat": "HEAT: bodies and stolen plates raise it. At 70, demons raid your lair.",
	"parts": "PARTS: scavenged scrap. Craft with them at the workshop.",
	"corruption": "CORR: the demon in you. Brutal kills and eating bosses raise it.",
	"study": "STUDY: watch %s unseen. 100%% opens an ambush.",
	"wear": "WEAPON: each hit wears it. At 0 the next hit breaks it for big damage.",
}

var boss := "Vesper"                   # who this hunt is after (game.gd)
var _last := {}
var _left := 0.0
var _showing := ""
var _label: Label
var queue: Array[String] = []
var low := Vector3.ZERO                # a place along the bottom while a fighter stands under the top one (game.gd)
var moved_ms := 0                      # when it last changed places
var hush := false                      # a big moment is on the screen: this strip would cover it
var shown: Array[String] = []          # ids explained this session (autoplay reads it)


static func seen(id: String) -> bool:
	var cfg := ConfigFile.new()
	cfg.load(PATH)
	return cfg.get_value("seen", id, false)


static func forget_all() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))


func _ready() -> void:
	name = "Explainer"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", UI.strip(Vector2(12, 10), Color(1.7, 1.35, 1.0)))
	_label = UI.label("", 17)
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_label)
	visible = false


## values: id -> number (or anything comparable). A change from the first value seen counts.
func watch(values: Dictionary) -> void:
	for id in values:
		var v: Variant = values[id]
		if not _last.has(id):
			_last[id] = v
			continue
		if v != _last[id]:
			_last[id] = v
			if not seen(id) and not queue.has(id) and LINES.has(id):
				queue.append(id)


## This line stopped being true (Vesper saw you: no more studying him). Off the screen, out of the queue; if
## it never showed, it still can another time.
func drop(id: String) -> void:
	queue.erase(id)
	if _showing == id and _left > 0.0:
		_left = 0.0
		visible = false


func _process(dt: float) -> void:
	if hush or get_parent().has_node("VoiceBox"):      # same strip: the voice goes first, the line waits its turn
		visible = false
		return
	if _left > 0.0:
		visible = true
		if low == Vector3.ZERO:
			_place()                       # the lines above it can grow under it: a slot's timer (Vig, 604303d)
		if modulate.a == 0.0:              # stepped aside for a "!" (game.gd, _clear_names)
			return
		_left -= dt
		if _left <= 0.0:
			visible = false
		return
	if queue.is_empty():
		return
	var id: String = queue.pop_front()
	var cfg := ConfigFile.new()
	cfg.load(PATH)
	cfg.set_value("seen", id, true)
	cfg.save(PATH)
	shown.append(id)
	_showing = id
	_label.text = LINES[id] % boss if id == "study" else LINES[id]
	low = Vector3.ZERO
	_place()
	visible = true
	_left = SHOW_FOR


func _place() -> void:
	if low != Vector3.ZERO:
		UI.low_strip(self, low)
		return
	UI.top_strip(self)
	anchor_top = 0.0
	anchor_bottom = 0.0
	grow_vertical = Control.GROW_DIRECTION_END
