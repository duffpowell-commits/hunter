extends RefCounted
## Every screen a player can reach, by name, each built into a given node. One list, two readers:
## test_wide_screens_fit (tests/run_tests.gd) measures them at three phone shapes, and
## tools/render_wide.gd draws them. A new screen goes in here and gets both.
## Why (Dec 22 2026): Duff turned The Devil You Owe widescreen, and height is what a wide phone lacks.

const Sheet = preload("res://scripts/settings_sheet.gd")
const LairSheets = preload("res://scripts/lair_sheets.gd")
const VoiceBox = preload("res://scripts/voice_box.gd")

const REALMS := ["casino", "quarry", "ballroom", "nursery", "price"]
const STATIONS := ["trophy_wall", "workshop", "cold_room", "voices", "map_room", "cage"]


static func _root() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


## A player deep in the game: every trophy, voice and clause, a full bag, enough to buy anything.
static func rich_profile() -> void:
	var prof := _root().get_node("Profile")
	var p: Dictionary = prof.data
	var G = preload("res://scripts/game_data.gd")
	p.cash = 1240
	p.heat = 64
	p.parts = 88
	p.corruption = 57
	p.nights = 14
	p.raids_won = 3
	p.raids_lost = 1
	p.trophies = G.load_json("trophies").trophies.keys()
	for i in mini(p.wall.size(), p.trophies.size()):
		p.wall[i] = p.trophies[i]
	p.voices = ["vesper", "gus", "rook", "ines", "hollis"]
	p.equipped = ["vesper", "gus"]
	p.inventory = {}
	for id in G.load_json("recipes").items:
		p.inventory[id] = 9
	p.furfur_lore = G.load_json("furfur").lore.size()
	p.clauses_read = G.load_json("furfur").contract.hidden.size()


static func game(v: Node, where: String = "pews", hurt: bool = false) -> Control:
	var save := _root().get_node("Save")
	save.write({"where": where})
	var g: Control = load("res://scenes/game.tscn").instantiate()
	v.add_child(g)
	if hurt:
		g.arena.hp = 41
	return g


static func _sheet_over_lair(v: Node, method: String, args: Array = []) -> void:
	var g := game(v, "lair")
	for s in g.get_children():
		if s.is_in_group("sheet"):
			s.free()
	g.callv(method, args)


## Every HUD button up at once: more than play ever shows, so nothing can overlap in any mix.
static func crowded(v: Node) -> Control:
	var g := game(v)
	g._refresh_hud()
	g.set_process(false)
	g.arena.process_mode = Node.PROCESS_MODE_DISABLED
	for b: Button in [g.heal_btn, g.pick_btn, g.counter_btn, g.dodge_btn, g.sneak_btn, g.sight_btn]:
		b.visible = true
	const UI = preload("res://scripts/ui.gd")
	UI.set_fitted(g.counter_btn, "COUNTER\n> ! <")
	UI.set_fitted(g.sneak_btn, "SNEAK: ON")
	UI.set_fitted(g.sight_btn, "SIGHT: ON")
	UI.set_fitted(g.pick_btn, "SEARCHING ●●●○○")
	g.combo_label.text = "12 HITS"
	g.combo_label.visible = true
	g.weapon_label.text = "ROULETTE DUSTER 14/20"
	g.weapon_label.visible = true
	g._fit_weapon()
	return g


## What a keyboard or a pad does first: the controls list comes up.
static func press_key(g: Control, pad: bool = false) -> void:
	var e: InputEvent = InputEventJoypadButton.new() if pad else InputEventKey.new()
	e.pressed = true
	g.get_node("Legend")._input(e)
	g._fit_captions()


## The lair greets you with a voice line a frame after it loads. Gone, except on the screens about it.
static func settle(v: Node, name: String) -> void:
	if name == "voice line":
		return
	var talking: bool = name == "furfur talks"
	for b in v.find_children("VoiceBox", "", true, false):
		b.free()
	_root().get_node("Subs").clear()
	if talking:
		LairSheets._said(v.find_children("Game", "", true, false)[0], "I was a partner at Price & Partners. Corner office. Fourth circle. The view was people.")


static func all() -> Dictionary:
	var out := {
		"title": func(v): v.add_child(load("res://scenes/title.tscn").instantiate()),
		"title with a save": func(v):
			_root().get_node("Save").write({"where": "casino"})
			v.add_child(load("res://scenes/title.tscn").instantiate()),
		"splash": func(v):
			var s: Node = load("res://branding/studio_splash.tscn").instantiate()
			v.add_child(s)
			s.get_node("DisplayTimer").stop(),
		"intro": func(v): v.add_child(load("res://scenes/intro.tscn").instantiate()),
		"intro goal": func(v):
			var s: Node = load("res://scenes/intro.tscn").instantiate()
			v.add_child(s)
			s.i = s.CARDS.size() - 1
			s._show(),
		"ending": func(v):
			var s: Node = load("res://scenes/ending.tscn").instantiate()
			v.add_child(s)
			s.next(),
		"credits roll": func(v):
			var s: Node = load("res://scenes/ending.tscn").instantiate()
			v.add_child(s)
			s.start_credits()
			s.roll.position.y = 60
			s.set_process(false),
		"hunt": func(v): game(v),
		"every button": func(v): crowded(v),
		"voice line": func(v): crowded(v).add_child(VoiceBox.make("vesper", "Kneel, little ledger. Let the congregation see what the Devil keeps on his payroll these days.")),
		"controls list": func(v): press_key(crowded(v)),
		"finisher": func(v): game(v)._on_finish_requested(),
		"price's desk": func(v): game(v, "price")._on_finale(),
		"price's desk, all four": func(v):
			var g := game(v, "price")
			_root().get_node("Profile").data.furfur = "caged"
			g._on_finale(),
		"sure about it": func(v):
			var g := game(v, "price")
			g._on_finale()
			g.get_node("Desk").find_child("Pick_paid_in_full", true, false).pressed.emit(),
		"the pick didn't save": func(v):
			var g := game(v, "price")
			g._on_finale()
			g.get_node("Desk").find_child("Pick_paid_in_full", true, false).pressed.emit()
			g.get_node("DeskSure").find_child("Clause", true, false).text = preload("res://scripts/desk_sheet.gd").NOT_SAVED,
		"voice eaten": func(v): game(v)._on_voice_unlocked(),
		"pause": func(v): game(v).pause(),
		"game over": func(v): game(v).game_over(),
		"lair": func(v): game(v, "lair"),
		"furfur arrives": func(v): _sheet_over_lair(v, "_furfur_intro"),
		"furfur down": func(v): _sheet_over_lair(v, "_on_furfur_beaten"),
		"raid warning": func(v): _sheet_over_lair(v, "_raid_warning"),
		"raid lost": func(v): _sheet_over_lair(v, "_on_raid_finished", [false, {"parts_lost": 12}]),
		"furfur talks": func(v):
			LairSheets.open(game(v, "lair"), "cage"),      # settle() adds his line, as TALK does
		"contract": func(v): LairSheets.contract(game(v, "lair")),
		"pick a trophy": func(v):
			var g := game(v, "lair")
			LairSheets._pick_trophy(g, LairSheets.open(g, "trophy_wall"), 0),
		"pick a voice": func(v):
			var g := game(v, "lair")
			LairSheets._pick_voice(g, LairSheets.open(g, "voices"), 0),
		"settings": func(v): Sheet.open(v),
		"settings credits": func(v): Sheet._open_credits(v),
		"controls": func(v): Sheet.open_controls(v),
		"bug report": func(v): preload("res://scripts/bug_report.gd").open(v),
		"dev menu": func(v):
			var m: Node = load("res://scripts/debug_menu.gd").new()
			v.add_child(m)
			m.enabled = true
			m.open(),
		"tune": func(v): preload("res://scripts/tune_panel.gd").open(v, {}, func(): pass),
		"update offer": func(v):
			var u: Node = load("res://scripts/updater.gd").new()
			u.set_process(false)
			v.add_child(u)
			u.new_code = 200
			u._offer(),
		"character test": func(v): v.add_child(load("res://scenes/character_test.tscn").instantiate()),
	}
	for id: String in STATIONS:
		out["lair " + id] = func(v): LairSheets.open(game(v, "lair"), id)
	return out
