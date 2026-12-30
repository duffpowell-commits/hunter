extends Node
## Autoload "Fonts". Godot's own font has no ● ○ ◆ ▼ ★. A phone app borrows them from the phone's fonts; a browser
## has none to lend, so the search dots and the shapes over a boss's head showed as empty boxes there
## (Vig's play of build 133, Dec 22 2026). A small DejaVu subset (from Chaos) backs it up everywhere.
## test_every_symbol_has_a_glyph fails on a symbol neither font has.

const SYMBOLS := preload("res://assets/fonts/symbols_dejavu.ttf")


func _enter_tree() -> void:
	var f: Font = ThemeDB.fallback_font
	# Smaller copies of every letter, for words that stand in the world: on a small screen the far ones broke up
	# into bits (Vig's play of build 179: BATTERING RAM at 422x195).
	for font in [f, SYMBOLS]:
		if font is FontFile:
			font.generate_mipmaps = true
	if f != null and not f.fallbacks.has(SYMBOLS):
		var fb := f.fallbacks.duplicate()
		fb.append(SYMBOLS)
		f.fallbacks = fb
