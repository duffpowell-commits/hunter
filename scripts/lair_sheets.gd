extends RefCounted
## Hunter M3 (Nov 23): the lair stations' sheets, opened by game.gd when the hero taps a station's
## context button. Every change goes through lair_rules.gd, saves the profile, refreshes the room
## and reopens the sheet so it always shows the new state. Thumb-sized buttons, side by side: the screen is
## wide and 540 tall (Dec 22 2026), so CLOSE sits beside the heading and long lists scroll under it.

const UI = preload("res://scripts/ui.gd")
const GameData = preload("res://scripts/game_data.gd")
const LairRules = preload("res://scripts/lair_rules.gd")
const FurfurRules = preload("res://scripts/furfur_rules.gd")


static func open(game: Control, id: String) -> VBoxContainer:
	var sh := UI.sheet(game, 860)
	sh.get_meta("sheet").name = "Station_" + id
	match id:
		"trophy_wall": _trophies(game, sh)
		"workshop": _workshop(game, sh)
		"cold_room": _cold_room(game, sh)
		"voices": _voices(game, sh)
		"map_room": _map(game, sh)
		"cage": _cage(game, sh)
	return sh


static func _p(game: Node) -> Dictionary:
	return game.get_node("/root/Profile").data


static func _changed(game: Control, sh: VBoxContainer, id: String) -> void:
	game.get_node("/root/Profile").save()
	if game.arena != null and game.arena.has_method("refresh"):
		game.arena.call("refresh")
	UI.close_sheet(sh)
	open(game, id)


static func _title(sh: VBoxContainer, text: String, sub: String) -> void:
	UI.heading(sh, text, "CLOSE", sub)


# ---------------------------------------------------------------- trophy wall

static func _trophies(game: Control, sh: VBoxContainer) -> void:
	var p := _p(game)
	var tro := GameData.load_json("trophies")
	var perk := LairRules.perks(p, tro)
	_title(sh, "TROPHY WALL", "A trophy's perk depends on where it hangs. Moving is free.")
	sh.add_child(UI.label(perks_line(perk), 16))
	# One column per kind: OFFENCE, DEFENCE, UTILITY, each with its slots going down.
	var kinds := maxi(1, tro.get("rows", ["", "", ""]).size())
	var deep := ceili(p.wall.size() / float(kinds))
	var grid := UI.columns(kinds)
	sh.add_child(grid)
	for n in p.wall.size():
		var i: int = (n % kinds) * deep + floori(n / float(kinds))
		var id := str(p.wall[i])
		var row := LairRules.row_of(i, tro).to_upper()
		var text := "%s\n%s" % [row, "EMPTY" if id.is_empty() else str(tro.trophies.get(id, {}).get("name", id))]
		var b := UI.button(text, func(): _pick_trophy(game, sh, i), 96)
		b.name = "Slot%d" % i
		b.add_theme_font_size_override("font_size", UI.font_size(16))
		if not id.is_empty():
			UI.with_picture(b, "items", "trophy_" + id, 60)
		grid.add_child(b)


static func _pick_trophy(game: Control, sh: VBoxContainer, slot: int) -> void:
	var p := _p(game)
	var tro := GameData.load_json("trophies")
	var row := LairRules.row_of(slot, tro)
	var pick := UI.sheet(game, 860)
	UI.heading(pick, "%s SLOT" % row.to_upper(), "BACK")
	if p.trophies.is_empty():
		pick.add_child(UI.label("No trophies yet. A CLEAN finisher leaves one intact.", 18))
	var grid := UI.columns()
	pick.add_child(grid)
	for id in p.trophies:
		var t: Dictionary = tro.trophies.get(id, {})
		var what := str(t.get(row, {}).get("what", ""))
		grid.add_child(UI.with_picture(UI.button("%s: %s" % [t.get("name", id), what], func():
			LairRules.place_trophy(p, slot, str(id))
			UI.close_sheet(pick)
			_changed(game, sh, "trophy_wall"), 88), "items", "trophy_" + str(id), 60))
	pick.add_child(UI.button("EMPTY THIS SLOT", func():
		LairRules.place_trophy(p, slot, "")
		UI.close_sheet(pick)
		_changed(game, sh, "trophy_wall")))


# ---------------------------------------------------------------- workshop

static func _workshop(game: Control, sh: VBoxContainer) -> void:
	var p := _p(game)
	var lair := GameData.load_json("lair")
	var rec := GameData.load_json("recipes")
	_title(sh, "WORKSHOP", "PARTS %d   BAG %d/%d" % [int(p.parts), LairRules.slots_used(p, int(lair.inventory.stack)), int(lair.inventory.slots)])
	# M9: thirteen recipes don't fit a phone screen, so the list scrolls (CLOSE stays in view).
	var list := UI.scroll_list(sh, 2, 190.0, "Recipes")
	for r: Dictionary in rec.recipes:
		var cost := PackedStringArray()
		for k in r.cost:
			cost.append("%d %s" % [int(r.cost[k]), str(k).replace("_", " ")])
		var level := " (LV %d/%d)" % [int(p.upgrades.get(r.id, 0)), int(r.get("max_level", 1))] if r.kind == "upgrade" else ""
		var cell := VBoxContainer.new()        # what it is, then its button, together in one column
		cell.alignment = BoxContainer.ALIGNMENT_END
		var top := HBoxContainer.new()         # what you'd make, or what goes into it, beside the words
		top.add_theme_constant_override("separation", 10)
		var pic := TextureRect.new()
		pic.texture = UI.picture("items", _shown(r))
		pic.custom_minimum_size = Vector2(56, 56)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top.add_child(pic)
		var words := UI.label("%s%s: %s. Costs %s." % [r.name, level, r.what, ", ".join(cost)], 16)
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(words)
		cell.add_child(top)
		var block := LairRules.craft_block(p, r, lair)
		var b := UI.button("CRAFT " + str(r.name) if block.is_empty() else block, func():
			if LairRules.craft(p, r, lair):
				game.get_node("/root/Subs").cue("[crafted %s]" % str(r.name).to_lower())
				_changed(game, sh, "workshop"))
		b.name = "Craft_" + str(r.id)
		b.disabled = not block.is_empty()
		b.add_theme_font_size_override("font_size", UI.font_size(18))
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cell.add_child(b)
		list.add_child(cell)


## The picture for a recipe: the thing it makes, or the last thing that goes into an upgrade.
static func _shown(r: Dictionary) -> String:
	if r.has("makes"):
		return str(r.makes)
	var from: Array = r.cost.keys().filter(func(k): return str(k) != "parts")
	return str(from[-1]) if not from.is_empty() else ""


# ---------------------------------------------------------------- cold room (stores)


static func _cold_room(game: Control, sh: VBoxContainer) -> void:
	var p := _p(game)
	var lair := GameData.load_json("lair")
	var items: Dictionary = GameData.load_json("recipes").items
	_title(sh, "COLD ROOM", "What you've dragged home. Raids eat into it.")
	# Everything but the heading scrolls as one: numbers, the bag, then the contract.
	var room := UI.scroll_list(sh, 1)
	room.add_child(UI.label("CASH %d   PARTS %d   HEAT %d   CORRUPTION %d" % [int(p.cash), int(p.parts), int(p.heat), int(p.corruption)], 18))
	room.add_child(UI.label("NIGHTS %d   RAIDS WON %d, LOST %d   BAG %d/%d SLOTS (stacks of %d)" % [int(p.nights), int(p.raids_won), int(p.raids_lost), LairRules.slots_used(p, int(lair.inventory.stack)), int(lair.inventory.slots), int(lair.inventory.stack)], 16, UI.DIM))
	# M9: the bag as a grid of slots (BUILD_SPEC: 24 slots, with stacks). One cell per stack, so a
	# full bag looks full. Each cell shows its picture, a short name and the count; tap it for the full name.
	var cells := LairRules.bag_cells(p, int(lair.inventory.stack))
	var grid := GridContainer.new()
	grid.name = "Bag"
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	var picked := UI.label("Empty." if cells.is_empty() else "Tap a slot to see what it is.", 16, UI.DIM)
	picked.name = "Picked"
	for i in int(lair.inventory.slots):
		var cell := Button.new()
		cell.name = "Slot%d" % i
		cell.focus_mode = Control.FOCUS_NONE
		cell.custom_minimum_size = Vector2(104, UI.MIN_TOUCH)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.mouse_filter = Control.MOUSE_FILTER_PASS     # a drag that starts on a slot still scrolls
		cell.add_theme_font_size_override("font_size", UI.font_size(13))
		cell.clip_text = true
		if i < cells.size():
			var id := str(cells[i].id)
			var full: String = items.get(id, {}).get("name", preload("res://scripts/realms.gd").loot_name(id))
			cell.text = short_name(full)
			if Array(cell.text.split("\n")).any(func(w): return w.length() > 9):
				cell.add_theme_font_size_override("font_size", UI.font_size(11))
			var count := UI.label("x%d" % int(cells[i].count), 13, UI.ACCENT)      # on the picture's corner, never cut off
			count.name = "Count"
			count.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			count.autowrap_mode = TextServer.AUTOWRAP_OFF
			count.add_theme_color_override("font_outline_color", Color.BLACK)
			count.add_theme_constant_override("outline_size", 6)
			count.mouse_filter = Control.MOUSE_FILTER_IGNORE
			count.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
			count.grow_vertical = Control.GROW_DIRECTION_BEGIN
			count.position += Vector2(8, -4)
			cell.add_child(count)
			UI.with_picture(cell, "items", id, 42)
			for state in ["normal", "hover", "pressed", "focus"]:      # a slot is small: less margin, more picture
				var sb: StyleBox = UI.theme().get_stylebox(state, "Button").duplicate()
				sb.content_margin_left = 8
				sb.content_margin_right = 6
				cell.add_theme_stylebox_override(state, sb)
			cell.add_theme_constant_override("h_separation", 4)
			cell.pressed.connect(func(): picked.text = "%s x%d" % [full, int(p.inventory.get(id, 0))])
		else:
			cell.text = ""
			cell.disabled = true
		grid.add_child(cell)
	room.add_child(picked)
	room.add_child(grid)
	# Price's contract is always in your things (BUILD_SPEC: an inventory item).
	var c := UI.button("PRICE'S CONTRACT", func(): contract(game), 80)
	c.name = "Contract"
	room.add_child(c)


# ---------------------------------------------------------------- voices

static func _voices(game: Control, sh: VBoxContainer) -> void:
	var p := _p(game)
	_title(sh, "VOICES", "Up to 2. Slot 1 takes your UP swipe, slot 2 your DOWN swipe.")
	var pair := UI.columns()
	sh.add_child(pair)
	for slot in 2:
		var id := str(p.equipped[slot]) if slot < p.equipped.size() else ""
		var text := "SLOT %d (%s): %s" % [slot + 1, ["UP", "DOWN"][slot], "EMPTY" if id.is_empty() else _voice_label(p, id)]
		var b := UI.button(text, func(): _pick_voice(game, sh, slot), 88)
		b.name = "VoiceSlot%d" % slot
		UI.with_picture(b, "faces", id, 60)
		b.add_theme_font_size_override("font_size", UI.font_size(17))
		if not id.is_empty() and LairRules.voice_locked(p, id):
			b.modulate = Color(0.7,0.7,0.7)
		pair.add_child(b)
	# Every voice with a grudge says where it stands (data: voices/<id>.json "grudge").
	for vid in p.voices:
		var g := LairRules.voice_grudge(str(vid))
		if g.is_empty():
			continue
		var locked := LairRules.voice_locked(p, str(vid))
		sh.add_child(UI.label(str(g.get("todo", "")) if locked else str(g.get("done", "")), 16))
		if not locked and g.has("moves"):
			sh.add_child(UI.label(str(g.moves), 16))


static func _voice_label(p: Dictionary, id: String) -> String:
	if LairRules.voice_locked(p, id):
		return str(LairRules.voice_grudge(id).get("locked", "LOCKED"))
	var v := GameData.load_json("voices/" + id)
	var m := LairRules.voice_move(v, int(p.voice_levels.get(id, 0)))
	return "%s: %s %d" % [str(v.get("short", id)).to_upper(), m.get("name", ""), int(m.get("damage", 0))]


static func _pick_voice(game: Control, sh: VBoxContainer, slot: int) -> void:
	var p := _p(game)
	var pick := UI.sheet(game, 860)
	UI.heading(pick, "SLOT %d" % (slot + 1), "BACK")
	if p.voices.is_empty():
		pick.add_child(UI.label("No voices yet. EAT a boss.", 18))
	var grid := UI.columns()
	pick.add_child(grid)
	for id in p.voices:
		var choice := UI.button(_voice_label(p, str(id)), func():
			LairRules.equip_voice(p, slot, str(id))
			UI.close_sheet(pick)
			_changed(game, sh, "voices"), 88)
		UI.with_picture(choice, "faces", str(id), 60)
		if LairRules.voice_locked(p, str(id)):
			choice.modulate = Color(0.7,0.7,0.7)
		grid.add_child(choice)
	pick.add_child(UI.button("EMPTY THIS SLOT", func():
		LairRules.equip_voice(p, slot, "")
		UI.close_sheet(pick)
		_changed(game, sh, "voices")))


# ---------------------------------------------------------------- map room

static func _map(game: Control, sh: VBoxContainer) -> void:
	var pending := bool(_p(game).raid_pending)
	_title(sh, "MAP ROOM", "Hold the lair first: a raid is coming." if pending else "Pick a realm and a target.")
	var grid := UI.columns()
	sh.add_child(grid)
	for r: Dictionary in GameData.load_json("realms").realms:
		var open_: bool = LairRules.realm_open(_p(game), str(r.id))
		var b := UI.button(("HUNT %s: %s" % [r.name, r.target]) if open_ else _locked_text(_p(game), r), func():
			UI.close_sheet(sh)
			game.call("start_hunt", str(r.id)), 80)
		b.name = "Realm_" + str(r.id)
		UI.with_picture(b, "faces", str(r.get("boss_short", "")).to_lower(), 56)
		b.disabled = not open_ or pending
		b.add_theme_font_size_override("font_size", UI.font_size(17))
		grid.add_child(b)


## "LOCKED: THE QUARRY (EAT GUS)": a locked portal says what opens it (M6; it said nothing).
static func _locked_text(p: Dictionary, r: Dictionary) -> String:
	var why := preload("res://scripts/realms.gd").lock_reason(p.voices, str(r.id))
	return "LOCKED: %s" % r.name if why.is_empty() else "LOCKED: %s\n(%s)" % [r.name, why]


# ---------------------------------------------------------------- Furfur's cage (M4)

## Talk (a lore leak a night), a mercy for a contract clause, VENT after a real loss.
static func _cage(game: Control, sh: VBoxContainer) -> void:
	var p := _p(game)
	var cfg := GameData.load_json("furfur")
	_title(sh, "FURFUR KEMP", "Chained. Unkillable. A known liar.")
	sh.add_child(UI.label("CASH $%d   LORE %d/%d   CLAUSES %d/%d   STRING HITS %d/%d" % [int(p.cash),
		int(p.furfur_lore), cfg.lore.size(), int(p.clauses_read), cfg.contract.hidden.size(),
		int(p.vent_unlocks), cfg.vent.strings.size()], 15, UI.DIM))
	var grid := UI.columns()
	sh.add_child(grid)
	var block := FurfurRules.talk_block(p, cfg)
	var talk := UI.button("TALK" if block.is_empty() else block, func():
		var line := FurfurRules.talk(p, cfg)
		if not line.is_empty():
			game.get_node("/root/Subs").cue("[Furfur leaks something]")
			_changed(game, sh, "cage")
			_said(game, line), 80)
	talk.name = "Talk"
	talk.disabled = not block.is_empty()
	grid.add_child(talk)
	block = FurfurRules.mercy_block(p, cfg)
	var mercy := UI.button(("GIVE %s ($%d)" % [FurfurRules.next_mercy(p, cfg), int(cfg.cage.mercy_cost)]) if block.is_empty() else block, func():
		var clause := FurfurRules.mercy(p, cfg)
		if not clause.is_empty():
			game.get_node("/root/Subs").cue("[Furfur reads your contract aloud]")
			_changed(game, sh, "cage")
			_said(game, "Clause %s Didn't read the small print, did you?" % clause), 80)
	mercy.name = "Mercy"
	mercy.disabled = not block.is_empty()
	grid.add_child(mercy)
	block = FurfurRules.vent_block(p, cfg)
	var next_hit: String = str(cfg.vent.strings[mini(int(p.vent_unlocks), cfg.vent.strings.size() - 1)].name)
	var vent := UI.button(("VENT: LEARN %s (+%d CORRUPTION)" % [next_hit, int(cfg.vent.corruption)]) if block.is_empty() else "VENT: " + block, func():
		var hit := FurfurRules.vent(p, cfg)
		if hit.is_empty():
			return
		game.get_node("/root/Profile").save()
		UI.close_sheet(sh)
		if game.arena != null and game.arena.has_method("vent_on_furfur"):
			game.arena.call("vent_on_furfur", hit)
			game.arena.call("refresh")
		game.call("furfur_says", "vent")
		game.call("checkpoint"), 80)
	vent.name = "Vent"
	vent.disabled = not block.is_empty()
	vent.add_theme_font_size_override("font_size", UI.font_size(17))
	grid.add_child(vent)
	var c := UI.button("READ YOUR CONTRACT", func(): contract(game), 80)
	c.name = "Contract"
	grid.add_child(c)
	var heard := FurfurRules.heard(p, cfg)
	if not heard.is_empty():
		sh.add_child(UI.label("WHAT HE'S TOLD YOU", 18, UI.ACCENT))
		for line in heard:
			sh.add_child(UI.label(str(line), 15))


static func _said(game: Control, line: String) -> void:
	var old := game.get_node_or_null("VoiceBox")
	if old != null:
		old.free()
	var box: Control = preload("res://scripts/voice_box.gd").make("furfur", line)
	box.set_meta("kind", "furfur_talk")
	game.add_child(box)
	game.set("last_voice_kind", "furfur_talk")


## Price's contract: the open clauses, plus the hidden ones Furfur has read to you.
static func contract(game: Control) -> VBoxContainer:
	var p := _p(game)
	var cfg := GameData.load_json("furfur")
	var sh := UI.sheet(game, 760)
	sh.get_meta("sheet").name = "Contract"
	_title(sh, "PRICE & PARTNERS", "Soul contract. Bearer: Cain Vantre.")
	for c: Array in FurfurRules.clauses(p, cfg):
		if c[1]:
			sh.add_child(UI.label(str(c[0]), 16))
		else:
			sh.add_child(UI.label("[ CLAUSE IN SMALL PRINT YOU CAN'T READ ]", 16, UI.DIM))
	return sh


## A bag slot's name on two short lines: "STAINED GLASS" -> "STAINED\nGLASS", never cut mid-word on a phone.
static func short_name(full: String) -> String:
	var words := full.split(" ", false)
	if words.size() < 2:
		return full
	return " ".join(words.slice(0, words.size() - 1)) + "\n" + words[-1]


## What the wall gives right now, and only that: "heat -0 more a night" told nobody anything (Vig, 604303d).
static func perks_line(perk: Dictionary) -> String:
	var out: Array[String] = []
	if int(round(float(perk.special_damage) * 100.0)) != 0:
		out.append("+%d%% special dmg" % int(round(float(perk.special_damage) * 100.0)))
	if int(perk.max_hp) != 0:
		out.append("+%d max HP" % int(perk.max_hp))
	if int(perk.heat_per_night) != 0:
		out.append("heat -%d more a night" % int(perk.heat_per_night))
	if int(perk.weapon_durability) != 0:
		out.append("weapons last %d hits longer" % int(perk.weapon_durability))
	if float(perk.dodge_cooldown) != 0.0:
		out.append("dodge back %d%% sooner" % int(round(float(perk.dodge_cooldown) * 100.0)))
	if int(perk.kill_heal) != 0:
		out.append("+%d HP a kill" % int(perk.kill_heal))
	return "NOW: " + (", ".join(out) if not out.is_empty() else "no perks yet")
