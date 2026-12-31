extends RefCounted
## Which endings Price's desk offers, and what the profile remembers of the one picked (Dec 31 2026). Pure rules,
## no nodes. Data: data/endings.json. Duff, Dec 21 and 30: his choices pick the ending, with no meter
## (docs/FULL_GAME_SCOPE.md section 4, item 6). The mercies Cain did Furfur and the clauses they opened decide what
## is on the desk; corruption and CLEAN or BRUTAL never do. Until this, a corruption band picked (M8).

const FurfurRules = preload("res://scripts/furfur_rules.gd")

## The ending the next ending scene shows (set by game.gd when the player picks).
static var pending := ""


## Everything the desk says, in the order it's written: [ending, what's still missing ("" = it can be picked)].
## A hidden ending isn't in the list at all until it can be picked.
static func desk(p: Dictionary, data: Dictionary, furfur: Dictionary) -> Array:
	var out := []
	for e: Dictionary in data.get("endings", []):
		var gap := missing(p, e, furfur)
		if gap.is_empty() or e.get("hidden", false) != true:
			out.append([e, gap])
	return out


## The first thing in the way of this ending, in the player's words; "" when nothing is.
static func missing(p: Dictionary, e: Dictionary, furfur: Dictionary) -> String:
	var needs: Dictionary = e.get("needs", {})
	var clauses := int(needs.get("clauses", 0))
	if int(p.get("clauses_read", 0)) < clauses:
		return "FURFUR NEVER READ YOU CLAUSE %s" % clause_no(clauses, furfur)
	if int(p.get("furfur_lore", 0)) < int(needs.get("secrets", 0)):
		return "FURFUR HASN'T TOLD YOU EVERYTHING"
	if needs.get("furfur", false) == true and not FurfurRules.caged(p):
		return "FURFUR IS GONE"
	return ""


## The clause that lets this ending happen, as it stands in the contract ("" for the one that needs none).
static func clause(e: Dictionary, furfur: Dictionary) -> String:
	var n := int(e.get("needs", {}).get("clauses", 0))
	return str(furfur.contract.hidden[n - 1]) if n > 0 else str(furfur.contract.open[1])


## "9(c)" out of "9(c). Any collection made..."
static func clause_no(n: int, furfur: Dictionary) -> String:
	return str(furfur.contract.hidden[n - 1]).split(". ")[0]


static func by_id(id: String, data: Dictionary) -> Dictionary:
	for e: Dictionary in data.get("endings", []):
		if str(e.id) == id:
			return e
	return {}


## What to show when the scene opens without a pick (a dev build, a test): the last one this profile earned, or the
## one that is always there.
static func fallback(p: Dictionary, data: Dictionary) -> Dictionary:
	var seen: Array = p.get("endings", [])
	var last := by_id(str(seen.back()), data) if not seen.is_empty() else {}
	return last if not last.is_empty() else data.get("endings", [{}])[0]


## Picked: count the run and remember the ending (once each). The hidden one costs Furfur: his cage is empty from
## then on, so no TALK, no VENT and no more clauses. What Cain already learned from him, he keeps. `run` is the run
## this ends (Save.id): the profile remembers it, so that run is over even if its file can't be deleted.
static func record(p: Dictionary, id: String, run := "") -> void:
	p["finished_run"] = run
	p["runs_finished"] = int(p.get("runs_finished", 0)) + 1
	var seen: Array = p.get("endings", [])
	if not id.is_empty() and not seen.has(id):
		seen.append(id)
	p["endings"] = seen
	if id == "killing_the_unkillable":
		FurfurRules.release(p)
