extends RefCounted
## Dec 1 (HUNTER-CREATIVE-001): Cain's quiet return to the lair, in three beats.
##   1. Arrival: the camera settles in from a little wider while Vig runs over and greets him
##      (fox_pet.gd). No voice line talks over the greeting (the short heat cue comes first).
##   2. The Debt Ledger summary: who the Firm wants next, what is settled, how much of the contract
##      he has read, and one short line from Cain.
##   3. One small choice: CLOSE THE LEDGER, or READ IT AGAIN (the full pages, debt_ledger.gd).
## Presentation only: it reads the profile and never writes it. No new mechanic, no consequence.
## Shown on a quiet homecoming (no raid, no Furfur invasion; with Furfur caged his taunt waits for
## the card), from game.gd _enter_lair. Text and timing
## live in data/lair.json "homecoming" (TUNE sliders in lair_tuning.gd).
const UI = preload("res://scripts/ui.gd")
const GameData = preload("res://scripts/game_data.gd")
const FurfurRules = preload("res://scripts/furfur_rules.gd")
const Ledger = preload("res://scripts/debt_ledger.gd")

## The card's rows and Cain's line, from the profile. Pure: never writes p.
static func summary(p: Dictionary, furfur_cfg: Dictionary, cfg: Dictionary) -> Dictionary:
	var account := Ledger.next_account(p)
	if account.is_empty():
		account = "None open. Check the map room."
	var done: Array[String] = []
	for b in Ledger.BOSSES:
		if Ledger.settled(p, b[0]):
			done.append(b[1])
	var clauses: Array = FurfurRules.clauses(p, furfur_cfg)
	var read := clauses.filter(func(c): return c[1]).size()
	var rows: Array = [
		["NEXT ACCOUNT", account],
		# "Nobody yet." can't show in play (the portal needs EAT); it guards a hand-edited profile.
		["SETTLED", "Nobody yet." if done.is_empty() else ", ".join(done)],
		["CONTRACT READ", "%d of %d clauses" % [read, clauses.size()]],
		["BALANCE", "Not disclosed."],
	]
	return {"rows": rows, "line": reflection(p, cfg)}


## One short line from Cain; first match wins. Every homecoming comes after a boss is settled (the
## portal opens only after EAT), so the first night home (arrive_home counts it before the card) is
## its own line rather than a "nothing settled yet" line that could never show.
static func reflection(p: Dictionary, cfg: Dictionary) -> String:
	var lines: Dictionary = cfg.get("lines", {})
	var key := "later"
	if Ledger.settled(p, "gus"):
		key = "gus"
	elif FurfurRules.caged(p):
		key = "furfur"
	elif int(p.get("nights", 0)) <= 1:
		key = "first_night"
	return str(lines.get(key, lines.get("later", "")))


## The summary card. on_close runs after either choice is finished (READ IT AGAIN runs it when the
## full ledger closes), so game.gd lets the voice (or caged Furfur) speak only once the card is gone.
static func open(game: Control, on_close: Callable = Callable()) -> VBoxContainer:
	var p: Dictionary = game.get_node("/root/Profile").data
	var cfg: Dictionary = GameData.load_json("lair").get("homecoming", {})
	var s := summary(p, GameData.load_json("furfur"), cfg)
	var sh := UI.sheet(game)
	sh.get_meta("sheet").name = "Homecoming"
	if on_close.is_valid():
		sh.get_meta("sheet").set_meta("on_close", on_close)   # Back runs it too (game.gd _go_back)
	var panel := sh.get_parent() as PanelContainer
	panel.add_theme_stylebox_override("panel", Ledger.parchment())
	sh.add_child(UI.label("HOME", 30, UI.ink()))
	sh.add_child(UI.label("DEBT LEDGER  •  PRICE & PARTNERS", 16, UI.ink()))
	for row in s.rows:
		var line := HBoxContainer.new()
		var k := UI.label(str(row[0]), 17, UI.DIM)
		k.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		k.custom_minimum_size = Vector2(170, 0)
		var v := UI.label(str(row[1]), 21)
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(k)
		line.add_child(v)
		sh.add_child(line)
	var said := UI.label("CAIN:  “%s”" % s.line, 21, UI.ink())
	said.name = "CainLine"
	said.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	sh.add_child(said)
	sh.add_child(UI.button("CLOSE THE LEDGER", func():
		UI.close_sheet(sh)
		if on_close.is_valid():
			on_close.call(), 88))
	sh.add_child(UI.button("READ IT AGAIN", func():
		UI.close_sheet(sh)
		Ledger.open(game, 0, on_close)))
	return sh
