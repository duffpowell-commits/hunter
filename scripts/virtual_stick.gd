extends Control
## Floating virtual stick for the left thumb (docs/BUILD_SPEC.md Controls): touch anywhere in
## this half, drag; `vec` is the stick (length 0..1, y down = toward the camera, like a pad).
## Touch: follows its own finger so it works together with the swipe pad. Mouse: desktop and
## the autoplay bot, only when there's no touchscreen.
## Why (Hunter M1, Nov 21): the starter's 3D test has a stick inside its scene; Hunter needs it
## as a reusable piece for every realm.

const UI = preload("res://scripts/ui.gd")
const RADIUS := 90.0

const HOME := Vector2(130, 146)       # the idle hint: in from the outer edge, up from the bottom (wide, Dec 22 2026)

var outer_right := false        # the stick is the left half (true = left-handed)
var quiet := false              # a keyboard or pad is playing: no idle hint (the controls list sits there)
var vec := Vector2.ZERO
var _finger := -1
var _origin := Vector2.ZERO


## The stick value for a finger at `p` that went down at `origin`.
static func stick_vector(origin: Vector2, p: Vector2, radius: float = RADIUS) -> Vector2:
	return ((p - origin) / radius).limit_length(1.0)


## The idle hint's centre, in this control's own space. A touch anywhere in the half still starts a stick.
func home() -> Vector2:
	return Vector2(size.x - HOME.x if outer_right else HOME.x, size.y - HOME.y)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP


func _gui_input(e: InputEvent) -> void:
	var touch := DisplayServer.is_touchscreen_available()
	if e is InputEventScreenTouch:
		if e.pressed and _finger == -1:
			_finger = e.index
			_origin = e.position
			vec = Vector2.ZERO
		elif not e.pressed and e.index == _finger:
			let_go()
	elif e is InputEventScreenDrag and e.index == _finger:
		vec = stick_vector(_origin, e.position)
	elif not touch and e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_finger = -2
			_origin = e.position
			vec = Vector2.ZERO
		elif _finger == -2:
			let_go()
	elif not touch and e is InputEventMouseMotion and _finger == -2:
		vec = stick_vector(_origin, e.position)
	queue_redraw()


## The finger is up, or forgotten (a kill starts).
func let_go() -> void:
	_finger = -1
	vec = Vector2.ZERO
	queue_redraw()


func held() -> bool:
	return _finger != -1


func _draw() -> void:
	if _finger == -1:
		if quiet:
			return
		# Nov 26 (8.5 pass): an idle hint so a first-timer sees where to move (it was blank).
		var c := home()
		_painted("ring", c, 60, Color(1, 0.92, 0.8, 0.45))
		_painted("knob_dim", c, 26, Color(1, 1, 1, 0.6))
		draw_string(ThemeDB.fallback_font, c + Vector2(-60, 92), "MOVE", HORIZONTAL_ALIGNMENT_CENTER, 120, UI.font_size(20), Color(1, 1, 1, 1.0 if UI.contrast() else 0.55))
		return
	_painted("ring", _origin, RADIUS, Color(1, 0.92, 0.8, 0.6))
	_painted("knob", _origin + vec * RADIUS, 36, Color(1, 1, 1, 0.9))


## A painted round thing whose paint ends at radius r (tools/gen_paint_ui.py: the ring at 117 of 128, a knob at 38 of 48).
func _painted(piece: String, at: Vector2, r: float, tint: Color) -> void:
	var half := r * (128.0 / 117.0 if piece == "ring" else 48.0 / 38.0)
	draw_texture_rect(UI.THUMBS[piece], Rect2(at - Vector2.ONE * half, Vector2.ONE * half * 2.0), false, tint)
