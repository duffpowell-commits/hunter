extends RefCounted
## Price's desk (Dec 31 2026): the last pick of the game. Every ending the player has opened is a button; one still
## closed says what's missing, so a second run knows what to do differently; the hidden one only shows once it's open.
## Picking asks once more, with the clause that allows it, because it ends the run. BACK and CLOSE cost nothing: the
## desk waits. Rules: scripts/ending_rules.gd. Words: data/endings.json "pick".

const UI = preload("res://scripts/ui.gd")
const GameData = preload("res://scripts/game_data.gd")
const EndingRules = preload("res://scripts/ending_rules.gd")


## In the clause's place when the pick couldn't be saved. Everything is still there, so the same button tries again.
const NOT_SAVED := "NOT SAVED. Your phone may be full. Free some space, then tap again. Nothing is lost."


## `picked` is called with the ending's id once the player is sure. It answers false when the pick couldn't be saved.
static func open(game: Control, p: Dictionary, picked: Callable) -> VBoxContainer:
	var sh := UI.sheet(game, 860)
	sh.get_meta("sheet").name = "Desk"
	UI.heading(sh, "PRICE'S DESK", "CLOSE", "One pick. Then it's over.")
	var furfur := GameData.load_json("furfur")
	var grid := UI.columns()
	sh.add_child(grid)
	for row: Array in EndingRules.desk(p, GameData.load_json("endings"), furfur):
		var e: Dictionary = row[0]
		var gap: String = row[1]
		var cell := VBoxContainer.new()
		cell.alignment = BoxContainer.ALIGNMENT_END
		cell.add_theme_constant_override("separation", 6)
		cell.add_child(UI.label(str(e.pick.line) if gap.is_empty() else gap, 17, Color(0, 0, 0, 0) if gap.is_empty() else UI.DIM))
		var b := UI.button(str(e.pick.button), func(): _sure(game, e, furfur, picked), 80)
		b.name = "Pick_" + str(e.id)
		b.disabled = not gap.is_empty()
		cell.add_child(b)
		grid.add_child(cell)
	return sh


static func _sure(game: Control, e: Dictionary, furfur: Dictionary, picked: Callable) -> void:
	var sh := UI.sheet(game, 760)
	sh.get_meta("sheet").name = "DeskSure"
	sh.add_child(UI.title(str(e.pick.button), 30, UI.ACCENT))
	var clause := UI.label(EndingRules.clause(e, furfur), 16, UI.DIM)
	clause.name = "Clause"
	sh.add_child(clause)
	sh.add_child(UI.label(str(e.pick.sure), 21))
	var pair := UI.columns()
	sh.add_child(pair)
	var back := UI.button("BACK", func(): UI.close_sheet(sh), 88)
	back.name = "Back"
	pair.add_child(back)
	var yes := UI.button(str(e.pick.do), func():
		if not picked.call(str(e.id)):
			clause.text = NOT_SAVED
			clause.add_theme_color_override("font_color", UI.ACCENT), 88)
	yes.name = "Yes"
	pair.add_child(yes)
