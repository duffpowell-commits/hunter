extends RefCounted
## Reads data/strikes.json: what each blow looks like and where on the body it lands. Looks only; what it does (damage,
## reach, timing) is data/moves.json and the realms' files.

const GameData = preload("res://scripts/game_data.gd")
const LIB := "res://assets/anim/contact.res"


static func data() -> Dictionary:
	return GameData.load_json("strikes")


## Cain's move `m` (one of Combat's), bare-handed or holding something `blade` metres long. `floored` = the one it's
## for will be on the floor.
static func hero(m: Dictionary, blade: float, floored := false) -> Dictionary:
	var all: Dictionary = data().cain
	var id := str(m.get("id", ""))
	var row: Dictionary = all.get(id, all.get(str(m.get("action", "")), {}))
	if floored and row.has("floored"):
		row = row.floored
	elif blade > 0.0 and row.has("armed"):
		row = row.armed
	elif blade > 0.0 and row.get("limb", "") == "blade":
		pass
	elif blade > 0.0 and not row.get("bare", false):
		row = all.get("weapon", {})
	return _ready_row(row, str(m.get("action", "")), blade)


## What `who` (data/people.json) does to Cain with `move`, or with an ordinary swing. `n` picks among several.
static func foe(who: String, move := "", n := 0) -> Dictionary:
	var all: Dictionary = data().foes
	var key := who.to_lower()
	var row: Variant = all.get(key + ":" + move) if move != "" else null
	if row == null:
		row = all.get(key, all["anyone"])
	if row is Array:
		row = row[n % (row as Array).size()]
	return _ready_row(row, "enemy_swing", 0.0)


static func grab(id: String) -> Dictionary:
	return data().grabs[id]


## How far a blow moves this body: a stone brute gives less than a clerk.
static func gives(who: String) -> float:
	return float(data().gives.get(who.to_lower(), 1.0))


static func _ready_row(row: Dictionary, action: String, blade: float) -> Dictionary:
	if row.is_empty():
		return {}
	var out := row.duplicate()
	out["what"] = action
	if blade > 0.0 and out.get("limb", "") == "blade":
		out["blade"] = blade
		if out.has("gap"):
			out["gap"] = [float(out.gap[0]) + blade * 0.55, float(out.gap[1]) + blade * 0.7]
	return out
