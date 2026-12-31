extends PanelContainer
## Hunter M3 (Nov 23): the voice dialogue box (BUILD_SPEC Voices): top of the screen, portrait,
## name, line; it goes after voice_box.secs (data/lair.json, 3 s) or on a tap. The line also goes
## through Subs (spoken line), so the Subtitles setting and its log see it.
## Portrait: his painted face in a disc of the voice's colour, or its initial when he has no picture.

const UI = preload("res://scripts/ui.gd")
const GameData = preload("res://scripts/game_data.gd")

var voice_id := ""
var line := ""
var _left := 0.0
var low := Vector3.ZERO                # a place along the bottom while a fighter stands under the top one (game.gd)
var moved_ms := 0                      # when it last changed places


static func make(id: String, text: String) -> PanelContainer:
	var box: PanelContainer = load("res://scripts/voice_box.gd").new()
	box.voice_id = id
	box.line = text
	return box


## His painted face in a disc of the voice's colour, or its initial when he has no picture.
static func disc(id: String, voice: Dictionary, px: int) -> PanelContainer:
	var portrait := PanelContainer.new()
	portrait.name = "Portrait"
	portrait.custom_minimum_size = Vector2(px, px)
	portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER     # a disc, however many lines he says
	var ps := StyleBoxFlat.new()
	ps.bg_color = Color(str(voice.get("color", "8b718f")))
	ps.set_corner_radius_all(px / 2)
	portrait.add_theme_stylebox_override("panel", ps)
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var face := UI.picture("faces", id)
	if face != null:                       # shot from the painted model (tools/render_portraits.gd)
		portrait.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		var pic := TextureRect.new()
		pic.texture = face
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		portrait.add_child(pic)
	else:
		var initial := UI.label(str(voice.get("name", "?")).split(" ")[-1].left(1), 30, Color.BLACK)
		initial.mouse_filter = Control.MOUSE_FILTER_IGNORE
		portrait.add_child(initial)
	return portrait


func _ready() -> void:
	name = "VoiceBox"
	process_mode = Node.PROCESS_MODE_ALWAYS
	_place()
	mouse_filter = Control.MOUSE_FILTER_STOP
	var voice := GameData.load_json("voices/" + voice_id)
	var colour := Color(str(voice.get("color", "8b718f")))
	var sb := UI.strip(Vector2(14, 10), Color.WHITE.lerp(colour, 0.35) * 1.5)      # the paint takes a little of his colour
	add_theme_stylebox_override("panel", sb)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	row.add_child(disc(voice_id, voice, 64))
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(col)
	var who := UI.title(str(voice.get("name", "")), 19, colour)
	who.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	who.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(who)
	var said := UI.label(line, 18)
	said.name = "Line"
	said.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	said.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(said)
	_left = float(GameData.load_json("lair").get("voice_box", {}).get("secs", 3.0))
	# No caption as well: this box IS the line, in words. Upright, the same words ran along the bottom
	# too; a wide screen hasn't the height to print them twice (Dec 22 2026).


## The strip across the top. Over an open sheet (Furfur talks in his cage) it speaks from the bottom
## instead, off the sheet's heading and above a caption; it goes back up when the sheet closes.
func _place() -> void:
	UI.top_strip(self)
	anchor_top = 0.0
	grow_vertical = Control.GROW_DIRECTION_END
	if get_tree().get_nodes_in_group("sheet").any(func(sh): return not sh.is_queued_for_deletion()):
		var subs := get_node_or_null("/root/Subs")
		var up: float = 16.0 + (subs._bg.size.y + 8.0 if subs != null and subs.showing() != "" else 0.0)
		anchor_top = 1.0
		offset_top = -up
		offset_left = 130.0             # no buttons down there to stay clear of
		offset_right = -130.0
		grow_vertical = Control.GROW_DIRECTION_BEGIN
	elif low != Vector3.ZERO:
		UI.low_strip(self, low)
		return
	anchor_bottom = anchor_top
	offset_bottom = offset_top


func _process(dt: float) -> void:
	_place()
	if modulate.a == 0.0:              # stepped aside for a "!" (game.gd, _clear_names)
		return
	_left -= dt
	if _left <= 0.0:
		queue_free()


func _gui_input(e: InputEvent) -> void:
	if (e is InputEventMouseButton or e is InputEventScreenTouch) and e.pressed:
		accept_event()
		queue_free()
