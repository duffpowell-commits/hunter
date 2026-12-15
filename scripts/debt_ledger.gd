extends RefCounted
## Read-only journal. The contract and milestones are projections of existing profile state.
const UI = preload("res://scripts/ui.gd")
const GameData = preload("res://scripts/game_data.gd")
const FurfurRules = preload("res://scripts/furfur_rules.gd")

## The Firm's accounts in order. Shared with homecoming.gd so the card and the ledger agree.
const BOSSES := [["vesper", "Brother Vesper", "the Pews"], ["gus", "Gus Malloy", "the Cellar Casino"]]


## A boss counts as settled once Cain has any of his trophy (CLEAN), his voice (EAT) or a BRUTAL
## voice level. Fresh-eyes on #42: the ledger used to count only trophies, so after a BRUTAL
## Vesper it still named him the current account while the homecoming card said Gus.
static func settled(p: Dictionary, id: String) -> bool:
	return p.get("trophies", []).has(id) or p.get("voices", []).has(id) \
		or int(p.get("voice_levels", {}).get(id, 0)) > 0


## "Name, place" of the first unsettled boss, or "" once every account is settled.
static func next_account(p: Dictionary) -> String:
	for b in BOSSES:
		if not settled(p, b[0]):
			return "%s, %s" % [b[1], b[2]]
	return ""


static func entries(p: Dictionary, cfg: Dictionary) -> Array[String]:
	var next := next_account(p)
	var obligation := "Current account: %s." % next
	if next.is_empty():
		obligation = "No open account. Consult the map room for available work."
	var pages: Array[String] = ["CAIN VANTRE\n\n" + obligation + "\n\nThe Firm spared my life. I collect its accounts for the promised freedom of my guarantor and me.\n\nNo balance has been disclosed."]
	for clause in FurfurRules.clauses(p, cfg):
		if clause[1]:
			pages.append("CONTRACT\n\n" + str(clause[0]))
	for line in FurfurRules.heard(p, cfg):
		pages.append("FURFUR'S WORDS\n\n" + str(line))
	var done: Array[String] = []
	for b in BOSSES:
		if settled(p, b[0]):
			done.append("%s's account settled" % b[1])
	if p.get("trophies", []).has("vesper"):
		done.append("Vesper's collar recovered")
	if int(p.get("hunts", 0)) > 0:
		done.append("Returned from a hunt")
	if p.get("furfur", "none") == "caged":
		done.append("Furfur confined in the lair")
	pages.append("MILESTONES\n\n" + ("No milestones recorded yet." if done.is_empty() else "\n\n".join(done)))
	return pages

## The ledger's dark parchment panel (also used by homecoming.gd).
static func parchment() -> StyleBoxFlat:
	var parchment := StyleBoxFlat.new()
	parchment.bg_color = Color.BLACK if UI.contrast() else Color("282019")
	parchment.border_color = Color.WHITE if UI.contrast() else Color("a38a55")
	parchment.set_border_width_all(3)
	parchment.set_corner_radius_all(12)
	parchment.content_margin_left = 24
	parchment.content_margin_right = 24
	parchment.content_margin_top = 24
	parchment.content_margin_bottom = 24
	return parchment


## on_close (optional) runs when the reader taps CLOSE, whichever page they are on.
static func open(game: Control, page := 0, on_close: Callable = Callable()) -> VBoxContainer:
	var pages := entries(game.get_node("/root/Profile").data, GameData.load_json("furfur"))
	var sh := UI.sheet(game)
	sh.get_meta("sheet").name = "DebtLedger"
	if on_close.is_valid():
		sh.get_meta("sheet").set_meta("on_close", on_close)   # Back runs it too (game.gd _go_back)
	var panel := sh.get_parent() as PanelContainer
	panel.add_theme_stylebox_override("panel", parchment())
	sh.add_child(UI.label("DEBT LEDGER", 30, UI.ink()))
	sh.add_child(UI.label("PRICE & PARTNERS  •  %02d / %02d" % [page + 1, pages.size()], 16, UI.ink()))
	var body := UI.label(pages[page], 22)
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 380)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	sh.add_child(scroll)
	var nav := HBoxContainer.new()
	sh.add_child(nav)
	var prev := UI.button("PREVIOUS", func(): UI.close_sheet(sh); open(game, page - 1, on_close))
	var nxt := UI.button("NEXT", func(): UI.close_sheet(sh); open(game, page + 1, on_close))
	for b in [prev, nxt]:
		b.add_theme_font_size_override("font_size", UI.font_size(18))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nav.add_child(b)
	prev.disabled = page == 0
	nxt.disabled = page == pages.size() - 1
	sh.add_child(UI.button("CLOSE", func():
		UI.close_sheet(sh)
		if on_close.is_valid():
			on_close.call()))
	return sh
