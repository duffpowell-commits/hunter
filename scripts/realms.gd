extends RefCounted
## The realm registry (M6, Dec 16 2026). One place that knows which realms exist, which arena
## script runs each, and what to call them. Why: realm ids and boss names were hard-coded in
## game.gd and title.gd, so every new realm meant edits there (docs/FULL_GAME_SCOPE.md, M6).
## Data: data/realms.json.

const GameData = preload("res://scripts/game_data.gd")
const DEFAULT_SCRIPT := "res://scripts/realm_arena.gd"

## The full-run bot sets this so a run can be repeated (tools/fullrun.sh --seed N). 0 = normal
## play: the engine's own random seed is left alone.
static var run_seed := 0
static var _loads := 0


static func all() -> Array:
	return GameData.load_json("realms").get("realms", [])


static func info(id: String) -> Dictionary:
	for r: Dictionary in all():
		if str(r.id) == id:
			return r
	return {}


## True for a realm you hunt in (not the lair, not the training arena).
static func is_hunt(id: String) -> bool:
	return not info(id).is_empty()


static func built(id: String) -> bool:
	return info(id).get("built", false) == true


## The voices a realm needs before its portal opens. `requires_voice` is the pre-M6 single form.
static func requires(r: Dictionary) -> Array:
	if r.has("requires"):
		return r.requires
	var one := str(r.get("requires_voice", ""))
	return [one] if not one.is_empty() else []


static func open_for(voices: Array, id: String) -> bool:
	var r := info(id)
	if r.is_empty() or r.get("built", false) != true:
		return false
	if r.get("open", false) == true:
		return true
	var needs := requires(r)
	if needs.is_empty():
		return false
	for v in needs:
		if not voices.has(v):
			return false
	return true


## What a locked portal tells the player: the bosses still to eat, or that it isn't built.
static func lock_reason(voices: Array, id: String) -> String:
	var r := info(id)
	if r.is_empty():
		return ""
	if r.get("built", false) != true:
		return "NOT YET"
	var missing: Array[String] = []
	for v in requires(r):
		if not voices.has(v):
			missing.append(boss_short_of_voice(str(v)))
	return "EAT " + " + ".join(missing) if not missing.is_empty() else ""


static func boss_short_of_voice(voice_id: String) -> String:
	for r: Dictionary in all():
		if str(r.get("boss_short", "")).to_lower() == voice_id:
			return str(r.boss_short).to_upper()
	return voice_id.to_upper()


static func place(id: String) -> String:
	return str(info(id).get("place", "The Pews"))


static func boss_short(id: String) -> String:
	return str(info(id).get("boss_short", "Vesper"))


## `text` with {he}, {him} and {his} as this boss is spoken of (`said` in data/realms.json; he, him, his without it).
static func said(boss: String, text: String) -> String:
	var words: Array = ["he", "him", "his"]
	for r: Dictionary in all():
		if str(r.get("boss_short", "")) == boss:
			words = r.get("said", words)
	return text.format({"he": words[0], "him": words[1], "his": words[2]})


## The arena node for a realm (not yet in the tree). Unknown or unbuilt ids fall back to the Pews,
## so a bad save never opens an empty scene.
static func make(id: String) -> Node:
	var r := info(id)
	if r.is_empty() or r.get("built", false) != true:
		r = info("pews")
	var arena: Node = (load(str(r.get("script", DEFAULT_SCRIPT))) as GDScript).new()
	if "realm_id" in arena:
		arena.set("realm_id", str(r.id))
	return arena


## Called once per scene load. With a run seed set, every load gets its own repeatable seed.
static func seed_scene() -> int:
	_loads += 1
	if run_seed == 0:
		return 0
	var s := hash([run_seed, _loads])
	seed(s)
	return s


## A run save this build can't honour (a realm that isn't built here, or an unknown id) opens the
## Pews fresh: the other realm's fight state must not land on Vesper (M6 review).
static func sane_save(d: Dictionary) -> Dictionary:
	var w := str(d.get("where", "pews"))
	if w == "lair" or built(w):
		return d
	var out := d.duplicate(true)
	out["where"] = "pews"
	out.erase("realm")
	return out


## A loot item's display name: from the realm file that lists it, else the id with spaces
## ("SLEDGE HEAD", not "SLEDGE_HEAD": M7 review).
static func loot_name(id: String) -> String:
	for r: Dictionary in all():
		for f in ["realms/" + str(r.id), str(r.id)]:
			if not FileAccess.file_exists("res://data/%s.json" % f):
				continue                    # no error in the log for the path a realm doesn't use (M8 review)
			for item: Dictionary in GameData.load_json(f).get("loot", []):
				if str(item.get("id", "")) == id:
					return str(item.get("name", id)).to_upper()
	return id.replace("_", " ").to_upper()
