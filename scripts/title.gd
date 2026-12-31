extends Control
## Title: CONTINUE (when a run is saved), NEW GAME, SETTINGS, REPORT A BUG, version number.
## Tap the version number 5 times for the dev menu (dev builds only).

const UI = preload("res://scripts/ui.gd")
const Config = preload("res://scripts/config.gd")
const SettingsSheet = preload("res://scripts/settings_sheet.gd")
const BugReport = preload("res://scripts/bug_report.gd")
const ProfileSheet = preload("res://scripts/profile_sheet.gd")

const ART := 0.54                 # the key art and the game's name take this much of the width

var _ver_taps := 0


func _ready() -> void:
	get_node("/root/Settings").changed.connect(_on_setting)
	get_node("/root/Audio").music("music_loop")
	_build()
	if get_node("/root/Profile").unreadable:
		ProfileSheet.open(self, _build)


func _on_setting(key: String) -> void:
	if key in ["text_size", "high_contrast"]:
		_build()


func _build() -> void:
	for c in get_children():
		if not c.is_in_group("sheet"):
			remove_child(c)                # now, so the rebuilt parts keep their names
			c.queue_free()
	theme = UI.theme()
	var bg := ColorRect.new()
	bg.color = UI.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	move_child(bg, 0)
	# Cain in the Pews (tools/render_title.gd, Dec 23 2026), across the whole screen: he stands on the
	# left with the game's name, the menu sits under the right thumb. The horned Vesper that was here
	# is gone: only Cain and Price ever have horns (Duff, Dec 21).
	var key := TextureRect.new()
	key.name = "KeyArt"
	key.texture = load("res://assets/art/title_cain.jpg")
	key.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	key.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	key.set_anchors_preset(Control.PRESET_FULL_RECT)
	key.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(key)
	for side in [[Vector2(0, 0.45), Vector2(0, 1), 0.9], [Vector2(0.42, 0), Vector2(0.75, 0), 0.72]]:   # dark under the name, dark behind the menu
		var grad := GradientTexture2D.new()
		grad.gradient = Gradient.new()
		grad.gradient.set_color(0, Color(UI.BG, 0.0))
		grad.gradient.set_color(1, Color(UI.BG, side[2]))
		grad.fill_from = side[0]
		grad.fill_to = side[1]
		var fade := TextureRect.new()
		fade.texture = grad
		fade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		fade.stretch_mode = TextureRect.STRETCH_SCALE
		fade.set_anchors_preset(Control.PRESET_FULL_RECT)
		fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(fade)
	var name_col := VBoxContainer.new()
	name_col.name = "Logo"
	name_col.anchor_right = ART
	name_col.anchor_top = 1.0
	name_col.anchor_bottom = 1.0
	name_col.offset_left = 24
	name_col.offset_bottom = -52           # clear of the version line
	name_col.offset_top = -64
	name_col.grow_vertical = Control.GROW_DIRECTION_BEGIN
	name_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(name_col)
	# The name is a picture, drawn by tools/gen_lettering.py. HIGH CONTRAST has it in plain letters.
	if UI.contrast():
		var title := UI.label(Config.game_title().to_upper(), 46, UI.ACCENT)
		title.add_theme_color_override("font_outline_color", Color(0, 0, 0))
		title.add_theme_constant_override("outline_size", 12)
		name_col.add_child(title)
	else:
		var logo := TextureRect.new()
		logo.name = "Name"
		logo.texture = load("res://assets/art/ui/title.png")
		logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		logo.custom_minimum_size = Vector2(400, 197)      # below his shoulders: they have to show (Duff, Dec 30)
		logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		name_col.add_child(logo)
	name_col.add_child(UI.label("You owe the Devil. Collect for him.", 19, UI.INK))
	var right := VBoxContainer.new()
	right.name = "Menu"
	right.anchor_left = ART
	right.anchor_right = 1.0
	right.anchor_bottom = 1.0
	right.offset_left = 24
	right.offset_right = -56
	right.offset_top = 20
	right.offset_bottom = -56
	right.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(right)
	var col := UI.columns(1)
	right.add_child(col)
	var save: Node = get_node("/root/Save")
	if save.exists():
		var d: Dictionary = save.read()
		# M3: the run save says where you are (Save v4 "where").
		var w := str(preload("res://scripts/realms.gd").sane_save(d).get("where", "pews"))
		var at := "THE LAIR" if w == "lair" else str(preload("res://scripts/realms.gd").info(w).get("name", "THE PEWS"))
		col.add_child(UI.button("CONTINUE  (%s)" % at, func(): _play(true), 88))
	col.add_child(UI.button("NEW GAME", func(): _play(false), 88 if not save.exists() else UI.MIN_TOUCH))
	if get_node("/root/Profile").unreadable:
		col.add_child(UI.button("PROGRESS FILE", func(): ProfileSheet.open(self, _build)))
	col.add_child(UI.button("SETTINGS", func(): SettingsSheet.open(self)))
	col.add_child(UI.button("REPORT A BUG", func(): BugReport.open(self)))
	var ver := UI.label(Config.version_label(), 18, UI.DIM)
	ver.name = "Version"
	ver.anchor_top = 1.0
	ver.anchor_bottom = 1.0
	ver.anchor_right = 1.0
	ver.offset_top = -52
	ver.offset_bottom = -12
	ver.mouse_filter = Control.MOUSE_FILTER_STOP
	ver.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed:
			_ver_taps += 1
			if _ver_taps >= 5:
				_ver_taps = 0
				get_node("/root/DebugMenu").open())
	add_child(ver)
	for sh in get_tree().get_nodes_in_group("sheet"):
		if sh.get_parent() == self:
			move_child(sh, -1)


func _play(resume: bool) -> void:
	if not resume:
		get_node("/root/Save").clear()
	get_node("/root/Loader").go("res://scenes/game.tscn")


func _notification(what: int) -> void:
	# Android back on the title closes the top sheet; it never quits by accident.
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		var sheets := get_tree().get_nodes_in_group("sheet")
		if sheets.size() > 0:
			sheets[-1].queue_free()


func bug_state() -> String:
	return "title, save=%s, profile=%s" % [get_node("/root/Save").exists(), "won't open" if get_node("/root/Profile").unreadable else "ok"]
