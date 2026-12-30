extends Node
## Autoload "Fonts". Godot's own font has no ● ○ ◆ ▼ ★. A phone app borrows them from the phone's fonts; a browser
## has none to lend, so the search dots and the shapes over a boss's head showed as empty boxes there
## (Vig's play of build 133, Dec 22 2026). A small DejaVu subset (from Chaos) backs it up everywhere.
## test_every_symbol_has_a_glyph fails on a symbol neither font has.

## Since Dec 30 2026 the game has its own two (tools/gen_lettering.py): TEXT for everything small, and LETTERING,
## drawn for it, for titles, names and warnings (UI.title, UI.letter). Duff picked both.

const SYMBOLS := preload("res://assets/fonts/symbols_dejavu.ttf")
const TEXT := preload("res://assets/fonts/text_grenze.ttf")
const LETTERING := preload("res://assets/fonts/owed_pen.ttf")


func _enter_tree() -> void:
	var plain: Font = ThemeDB.fallback_font
	# Smaller copies of every letter, for words that stand in the world: on a small screen the far ones broke up
	# into bits (Vig's play of build 179: BATTERING RAM at 422x195).
	var small: Font = TEXT
	var drawn: Font = LETTERING
	for font: Font in [plain, SYMBOLS, small, drawn]:
		if font is FontFile:
			font.generate_mipmaps = true
	# A sign neither has comes from the shapes, then from Godot's own.
	var spare: Array[Font] = [SYMBOLS]
	if plain != null and plain != small:
		spare.append(plain)
	small.fallbacks = spare
	var behind: Array[Font] = [small]
	drawn.fallbacks = behind
	ThemeDB.fallback_font = small
	ThemeDB.get_default_theme().default_font = small
