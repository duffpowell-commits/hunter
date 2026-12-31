extends Node
## Autoload "Fonts". Godot's own font has no ● ○ ◆ ▼ ★. A phone app borrows them from the phone's fonts; a browser
## has none to lend, so the search dots and the shapes over a boss's head showed as empty boxes there
## (Vig's play of build 133, Dec 22 2026). A small DejaVu subset (from Chaos) backs it up everywhere.
## test_every_symbol_has_a_glyph fails on a symbol neither font has.

## Since Dec 30 2026 the game has its own two (tools/gen_lettering.py): TEXT for everything small, and LETTERING,
## drawn for it, for titles, names and warnings (UI.title, UI.letter). Duff picked both.
## HIGH CONTRAST turns every word plain. Both are shared FontVariations, so changing what's inside them changes
## every label there is, on a sheet or in the world, that same moment.

const SYMBOLS := preload("res://assets/fonts/symbols_dejavu.ttf")
const TEXT := preload("res://assets/fonts/text_grenze.ttf")
const LETTERING := preload("res://assets/fonts/owed_pen.ttf")
const UI := preload("res://scripts/ui.gd")

var plain: Font                         # Godot's own


func _enter_tree() -> void:
	plain = ThemeDB.fallback_font
	# Smaller copies of every letter, for words that stand in the world: on a small screen the far ones broke up
	# into bits (Vig's play of build 179: BATTERING RAM at 422x195).
	for font: Font in [plain, SYMBOLS, TEXT, LETTERING]:
		if font is FontFile:
			font.generate_mipmaps = true
	# A sign neither has comes from the shapes, then from Godot's own.
	var spare: Array[Font] = [SYMBOLS, plain]
	UI.small.fallbacks = spare
	var behind: Array[Font] = [TEXT, SYMBOLS, plain]
	UI.drawn.fallbacks = behind
	ThemeDB.fallback_font = UI.small
	ThemeDB.get_default_theme().default_font = UI.small
	dress()


## After Settings in project.godot's list, so a HIGH CONTRAST saved last time is already read here.
func _ready() -> void:
	get_node("/root/Settings").changed.connect(_on_setting)
	dress()


func _on_setting(key: String) -> void:
	dress()
	if key == "high_contrast":             # PAUSED stays open under SETTINGS: its plates change with its words (Vig, build 210)
		for sheet: Control in get_tree().get_nodes_in_group("sheet"):
			sheet.theme = UI.theme()


func dress() -> void:
	var hc := UI.contrast()
	UI.small.base_font = plain if hc else TEXT
	UI.drawn.base_font = plain if hc else LETTERING
