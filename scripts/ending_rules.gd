extends RefCounted
## Which ending a run gets and what the profile remembers of it (M8, Dec 16 2026). Pure rules, no
## nodes. Data: data/endings.json. Duff's approved default: three endings by corruption band
## (docs/FULL_GAME_SCOPE.md call 6); the hidden Furfur ending is M12.

## The ending the next ending scene shows (set by game.gd as the run ends).
static var pending := ""


## The first ending whose `max_corruption` holds this much corruption; the last one otherwise.
static func pick(corruption: int, data: Dictionary) -> Dictionary:
	var list: Array = data.get("endings", [])
	for e: Dictionary in list:
		if corruption <= int(e.get("max_corruption", 100)):
			return e
	return list.back() if not list.is_empty() else {}


static func by_id(id: String, data: Dictionary) -> Dictionary:
	for e: Dictionary in data.get("endings", []):
		if str(e.id) == id:
			return e
	return {}


## The credits rolled: count the run and remember the ending (once each).
static func record(p: Dictionary, id: String) -> void:
	p["runs_finished"] = int(p.get("runs_finished", 0)) + 1
	var seen: Array = p.get("endings", [])
	if not id.is_empty() and not seen.has(id):
		seen.append(id)
	p["endings"] = seen
