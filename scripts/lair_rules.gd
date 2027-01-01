extends RefCounted
## Hunter M3 (Nov 23): the rules of the lair and the profile, no nodes. Every function takes the
## profile dictionary (Profile.data) and the config it needs (data/lair.json, recipes.json,
## trophies.json), so tests run them without a scene. Numbers come from data with TUNE sliders.
##   gain / spend        cash, heat, parts, corruption (heat and corruption stay 0-100)
##   inventory           24 slots, stacks of 9 (BUILD_SPEC); parts are a pool, not a slot item
##   craft               workshop recipes: upgrade, trap, heal
##   place_trophy        the 3-row wall; moving is free; perks() sums what the rows give
##   equip_voice         up to 2 voices; slot 1 takes the UP swipe, slot 2 the DOWN swipe
##   arrive_home         a night passes (heat -10 and the utility perks), unless heat is at the raid
##                       line: then a raid is pending and the night waits until it is fought
##   raid_over           won: heat drops; lost: some stored parts are lost, never the save

const GameData = preload("res://scripts/game_data.gd")


static func blank() -> Dictionary:
	return {"cash": 0, "heat": 0, "parts": 0, "corruption": 0, "inventory": {},
		"trophies": [], "wall": ["", "", "", "", "", ""],
		"voices": [], "equipped": [], "voice_levels": {}, "gus_debt_paid": false, "gus_finisher": "",
		"upgrades": {}, "traps": ["", "", ""],
		"nights": 0, "hunts": 0, "raid_pending": false, "raids_won": 0, "raids_lost": 0,
		"failures_unvented": 0,
		# M4 (Nov 26): Furfur Kemp (furfur_rules.gd). Stage "none" | "invading" | "caged".
		"furfur": "none", "furfur_lore": 0, "furfur_talk_night": -1, "clauses_read": 0, "vent_unlocks": 0,
		# M8 (Dec 16): how many times the credits rolled, and which endings were seen (ids from
		# data/endings.json). NEW GAME never clears them (Duff: a second run keeps the profile).
		"runs_finished": 0, "endings": [],
		# Dec 31: which run that was (Save.id), so its file can't be played on if it couldn't be deleted.
		"finished_run": "",
		# Dec 23: ids of the old v3 runs whose rewards are in here already (save_game.gd _hand_over).
		"carried": [],
		# Dec 31: the speeches this player has heard (ids from data/speeches.json, scripts/speech_scene.gd).
		"said": []}


## How many of the demons he hunts are still alive, Price among them. (An eaten one is a voice; Price never is.)
static func bosses_left(p: Dictionary) -> int:
	return GameData.load_json("realms").realms.size() - (p.get("voices", []) as Array).size()


static func gain(p: Dictionary, delta: Dictionary) -> void:
	for k in delta:
		var v := int(p.get(k, 0)) + int(delta[k])
		if k in ["heat", "corruption"]:
			v = clampi(v, 0, 100)
		elif k in ["cash", "parts"]:
			v = maxi(v, 0)
		p[k] = v


static func add_trophy(p: Dictionary, id: String) -> bool:
	if id.is_empty() or p.trophies.has(id):
		return false
	p.trophies.append(id)
	# A new trophy goes on the first free slot so the player sees it at once; moving it is free.
	var wall: Array = p.wall
	for i in wall.size():
		if str(wall[i]).is_empty():
			wall[i] = id
			break
	return true


static func add_voice(p: Dictionary, id: String) -> bool:
	if id.is_empty() or p.voices.has(id):
		return false
	p.voices.append(id)
	if p.equipped.size() < 2:
		p.equipped.append(id)
	return true


# ---------------------------------------------------------------- inventory

## The bag as the cold room draws it: one cell per stack, in the order things were found.
## {"id", "count"} each; a kind with more than one stack takes more than one cell.
static func bag_cells(p: Dictionary, stack: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id in p.inventory:
		var left := int(p.inventory[id])
		while left > 0:
			out.append({"id": str(id), "count": mini(left, stack)})
			left -= stack
	return out


static func slots_used(p: Dictionary, stack: int) -> int:
	var used := 0
	for id in p.inventory:
		used += ceili(float(int(p.inventory[id])) / float(maxi(stack, 1)))
	return used


static func can_add(p: Dictionary, id: String, count: int, cfg: Dictionary) -> bool:
	var inv: Dictionary = cfg.get("inventory", {})
	var stack := int(inv.get("stack", 9))
	var trial := p.duplicate(true)
	trial.inventory[id] = int(trial.inventory.get(id, 0)) + count
	return slots_used(trial, stack) <= int(inv.get("slots", 24))


## Adds what fits; returns how many went in.
static func add_item(p: Dictionary, id: String, count: int, cfg: Dictionary) -> int:
	var added := 0
	for i in count:
		if not can_add(p, id, 1, cfg):
			break
		p.inventory[id] = int(p.inventory.get(id, 0)) + 1
		added += 1
	return added


static func take_item(p: Dictionary, id: String, count := 1) -> bool:
	if int(p.inventory.get(id, 0)) < count:
		return false
	p.inventory[id] = int(p.inventory[id]) - count
	if int(p.inventory[id]) <= 0:
		p.inventory.erase(id)
	return true


# ---------------------------------------------------------------- workshop

static func recipe(recipes: Dictionary, id: String) -> Dictionary:
	for r: Dictionary in recipes.get("recipes", []):
		if str(r.id) == id:
			return r
	return {}


## "" when it can be crafted, else the reason the button shows.
static func craft_block(p: Dictionary, r: Dictionary, cfg: Dictionary) -> String:
	if r.is_empty():
		return "UNKNOWN"
	if r.kind == "upgrade" and int(p.upgrades.get(r.id, 0)) >= int(r.get("max_level", 1)):
		return "MAXED"
	for k in r.cost:
		var have := int(p.parts) if k == "parts" else int(p.inventory.get(k, 0))
		if have < int(r.cost[k]):
			return "NEED %s" % ("PARTS" if k == "parts" else str(k).replace("_", " ").to_upper())
	if r.has("makes"):
		# The materials leave first, so a full inventory can still make room for the result.
		var trial := p.duplicate(true)
		for k in r.cost:
			if k != "parts":
				take_item(trial, k, int(r.cost[k]))
		if not can_add(trial, str(r.makes), 1, cfg):
			return "BAG FULL"
	return ""


static func craft(p: Dictionary, r: Dictionary, cfg: Dictionary) -> bool:
	if not craft_block(p, r, cfg).is_empty():
		return false
	for k in r.cost:
		if k == "parts":
			p.parts = int(p.parts) - int(r.cost[k])
		else:
			take_item(p, k, int(r.cost[k]))
	if r.kind == "upgrade":
		p.upgrades[r.id] = int(p.upgrades.get(r.id, 0)) + 1
	else:
		add_item(p, str(r.makes), 1, cfg)
	return true


## Extra durability every improvised weapon gets from workshop upgrades.
## What crafted upgrades add up to for one effect ("durability", "max_hp", "special_damage",
## "heat_per_night"): level x the recipe's value, over every upgrade recipe (M9).
static func upgrade_bonus(p: Dictionary, recipes: Dictionary, key: String) -> float:
	var total := 0.0
	for r: Dictionary in recipes.get("recipes", []):
		if r.kind == "upgrade":
			total += float(p.upgrades.get(r.id, 0)) * float(r.get(key, 0))
	return total


static func durability_bonus(p: Dictionary, recipes: Dictionary) -> int:
	return int(upgrade_bonus(p, recipes, "durability"))


## The strongest healing item in the bag: {"id", "heal", "name"}, or {} when there is none. The
## HEAL button uses it (M9: it only knew the wax poultice).
static func best_heal(p: Dictionary, recipes: Dictionary) -> Dictionary:
	var best := {}
	for r: Dictionary in recipes.get("recipes", []):
		if r.kind == "heal" and int(p.inventory.get(str(r.get("makes", "")), 0)) > 0 and int(r.get("heal", 0)) > int(best.get("heal", 0)):
			best = {"id": str(r.makes), "heal": int(r.heal), "name": str(r.name)}
	return best


## A crafted trap in the bag ("" when there is none): the strongest first.
static func trap_item(p: Dictionary, recipes: Dictionary) -> String:
	var best := ""
	var best_damage := -1.0
	for r: Dictionary in recipes.get("recipes", []):
		if r.kind == "trap" and int(p.inventory.get(str(r.get("makes", "")), 0)) > 0:
			var d := float(r.get("damage", 0))
			if d > best_damage:
				best_damage = d
				best = str(r.makes)
	return best


## What a set trap does to a raider: the recipe's own `damage`, else the lair's number.
static func trap_damage(item: String, recipes: Dictionary, lair: Dictionary) -> float:
	for r: Dictionary in recipes.get("recipes", []):
		if r.kind == "trap" and str(r.get("makes", "")) == item and r.has("damage"):
			return float(r.damage)
	return float(lair.get("raid", {}).get("trap_damage", 30))


# ---------------------------------------------------------------- trophy wall

## Slot i sits on row i / 2 (2 slots per row). Placing a trophy that hangs elsewhere moves it.
static func place_trophy(p: Dictionary, slot: int, id: String) -> bool:
	var wall: Array = p.wall
	if slot < 0 or slot >= wall.size() or (not id.is_empty() and not p.trophies.has(id)):
		return false
	for i in wall.size():
		if str(wall[i]) == id:
			wall[i] = ""
	wall[slot] = id
	return true


static func row_of(slot: int, trophies: Dictionary) -> String:
	var rows: Array = trophies.get("rows", ["OFFENCE", "DEFENCE", "UTILITY"])
	var per_row := maxi(1, floori(float(trophies.get("slots", 6)) / float(rows.size())))
	return str(rows[mini(floori(float(slot) / float(per_row)), rows.size() - 1)]).to_lower()


## {"special_damage": 0.15, "max_hp": 15, "heat_per_night": 5}: the sum of every hung trophy's
## perk for the row it hangs on.
static func perks(p: Dictionary, trophies: Dictionary, recipes: Dictionary = GameData.load_json("recipes")) -> Dictionary:
	# M9: three more kinds of perk, and crafted upgrades count too.
	var out := {"special_damage": 0.0, "max_hp": 0, "heat_per_night": 0, "weapon_durability": 0, "dodge_cooldown": 0.0, "kill_heal": 0}
	var wall: Array = p.wall
	for i in wall.size():
		var id := str(wall[i])
		if id.is_empty() or not trophies.get("trophies", {}).has(id):
			continue
		var perk: Dictionary = trophies.trophies[id].get(row_of(i, trophies), {})
		for k in perk:
			if out.has(k):
				out[k] = out[k] + perk[k]
	for k in ["special_damage", "max_hp", "heat_per_night"]:
		out[k] = out[k] + upgrade_bonus(p, recipes, k)
	out.max_hp = int(out.max_hp)
	out.heat_per_night = int(out.heat_per_night)
	out.weapon_durability = int(out.weapon_durability)
	out.kill_heal = int(out.kill_heal)
	out.dodge_cooldown = clampf(float(out.dodge_cooldown), 0.0, 0.8)
	return out


# ---------------------------------------------------------------- voices

## Puts a voice in slot 0 or 1 (it leaves the other slot if it was there). "" empties the slot.
static func equip_voice(p: Dictionary, slot: int, id: String) -> bool:
	if slot < 0 or slot > 1 or (not id.is_empty() and not p.voices.has(id)):
		return false
	var eq: Array = p.equipped.duplicate()
	while eq.size() < 2:
		eq.append("")
	for i in 2:
		if eq[i] == id:
			eq[i] = ""
	eq[slot] = id
	p.equipped = eq
	return true


## The swipe each equipped voice takes: {"up": "vesper"}.
static func voice_slots(p: Dictionary) -> Dictionary:
	var out := {}
	var dirs := ["up", "down"]
	for i in mini(p.equipped.size(), 2):
		if not str(p.equipped[i]).is_empty() and not voice_locked(p, str(p.equipped[i])):
			out[dirs[i]] = str(p.equipped[i])
	return out


## What a BRUTAL finisher would really add to this voice (0 once it is at the cap).
static func voice_gain(p: Dictionary, id: String, by: int, lair: Dictionary) -> int:
	var cur := int(p.voice_levels.get(id, 0))
	return maxi(0, mini(int(lair.get("voice_level_cap", 3)), cur + by) - cur)


## A voice's grudge (voices/<id>.json "grudge"): its moves stay locked until the profile flag it
## names is set (Gus: `gus_debt_paid`, set by robbing the vault). No grudge = never locked.
static func voice_grudge(id: String) -> Dictionary:
	return GameData.load_json("voices/" + id).get("grudge", {})


static func voice_locked(p: Dictionary, id: String) -> bool:
	var g := voice_grudge(id)
	return not g.is_empty() and p.get(str(g.get("flag", "")), false) != true


## BRUTAL raises a voice's power, up to lair.json "voice_level_cap" (Duff, Dec 16: capped at 3,
## so re-hunting a boss can't stack it forever). Returns the new level.
static func raise_voice(p: Dictionary, id: String, by: int, lair: Dictionary) -> int:
	var cap := int(lair.get("voice_level_cap", 3))
	var cur := int(p.voice_levels.get(id, 0))
	p.voice_levels[id] = maxi(cur, mini(cap, cur + by))     # never lowers a level from before the cap
	return int(p.voice_levels[id])


## The special a voice gives at its BRUTAL level: base damage + per_level for each level.
static func voice_move(voice: Dictionary, level: int) -> Dictionary:
	var m: Dictionary = voice.get("special", {}).duplicate()
	if m.is_empty():
		return m
	m.damage = float(m.damage) + float(m.get("per_level", 0)) * level
	m.erase("per_level")
	return m


# ---------------------------------------------------------------- heat, nights, raids

static func corruption_band(corruption: int, cfg: Dictionary) -> int:
	var at: Array = cfg.get("corruption", {}).get("band_at", [34, 67])
	var band := 0
	for v in at:
		if corruption >= int(v):
			band += 1
	return band


## A night in the lair: heat falls by per_night plus the utility perks.
static func night(p: Dictionary, cfg: Dictionary, perk: Dictionary) -> int:
	var drop := int(cfg.heat.per_night) + int(perk.get("heat_per_night", 0))
	gain(p, {"heat": -drop})
	p.nights = int(p.nights) + 1
	return drop


## Coming home through the portal. Returns {"raid": true} when heat is at the raid line.
static func arrive_home(p: Dictionary, cfg: Dictionary, perk: Dictionary) -> Dictionary:
	p.hunts = int(p.hunts) + 1
	if int(p.heat) >= int(cfg.heat.raid_at):
		p.raid_pending = true
		return {"raid": true}
	return {"raid": false, "heat_drop": night(p, cfg, perk)}


## The raid is over. Won: heat drops by win_heat_drop. Lost: a fraction of stored parts is gone and
## heat drops less. The night passes either way. Returns what changed.
static func raid_over(p: Dictionary, won: bool, cfg: Dictionary, perk: Dictionary) -> Dictionary:
	var raid: Dictionary = cfg.raid
	var lost := 0
	if won:
		p.raids_won = int(p.raids_won) + 1
		gain(p, {"heat": -int(raid.win_heat_drop)})
	else:
		p.raids_lost = int(p.raids_lost) + 1
		lost = int(floor(float(p.parts) * float(raid.lose_parts_fraction)))
		gain(p, {"parts": -lost, "heat": -int(raid.lose_heat_drop)})
	p.raid_pending = false
	night(p, cfg, perk)
	return {"won": won, "parts_lost": lost}


## Sets a trap from the inventory on a free spot.
static func set_trap(p: Dictionary, spot: int, item: String) -> bool:
	var traps: Array = p.traps
	if spot < 0 or spot >= traps.size() or not str(traps[spot]).is_empty():
		return false
	if not take_item(p, item):
		return false
	traps[spot] = item
	return true


static func spend_trap(p: Dictionary, spot: int) -> void:
	if spot >= 0 and spot < p.traps.size():
		p.traps[spot] = ""


static func realm_open(p: Dictionary, id: String) -> bool:
	return preload("res://scripts/realms.gd").open_for(p.voices, id)
