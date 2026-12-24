extends Node
## Autoload "Save": the run in progress, one JSON file. Games call Save.write(state) at every
## checkpoint and the game scene calls it again on pause and when the phone sends the app to
## the background (a call, a notification, the home button). Title shows CONTINUE when
## Save.exists(). GAME OVER calls Save.clear().
##
## Writes go through safe_file.gd, so a kill or a full phone mid-write can't cost the last good save.

const SafeFile = preload("res://scripts/safe_file.gd")

## 2 = Hunter M1 (Nov 21): {"level" = round, "score" = knockouts, "hp"}; v1 had Orb Catch "lives".
## 3 = Hunter M2: optional encounter checkpoint under "pews".
## 4 = Hunter M3 (Nov 23): "where" ("pews" or "lair") says which scene CONTINUE opens; the rewards
##     (cash, heat, parts, corruption, inventory, trophies, voices, BRUTAL slots) moved out of the run
##     into Profile (user://profile.json), which NEW GAME and GAME OVER never clear.
## 5 = M5 (Nov 27): the Casino as a location, Casino encounter fields.
## 6 = M6 (Dec 16): the encounter blob is under "realm" for every realm (it was "pews" even in
##     the Casino and the lair).
const VERSION := 6
## The reward keys a v3 run kept inside "pews"; v4 hands them to Profile once.
const CARRY := ["cash", "heat", "parts", "corruption", "inventory", "trophies", "unlocked_voices", "extra_special_slots"]
var path := "user://run.json"
var file := SafeFile.new()
## A cleared run whose old rewards the profile couldn't save yet waits here.
const LEFT := ".owed"
## {"carry", "carry_id"}: an old run's rewards the profile hasn't safely saved yet.
var _owed := {}
## The run is over but its file had to stay (see clear). Until the next save takes its place, there's no run.
var _cleared := false


func exists() -> bool:
	return SafeFile.there(path) and not _cleared


func write(state: Dictionary) -> bool:
	_hand_over()
	var data := state.duplicate(true)
	data.merge(_owed, true)     # not in the profile yet: the run keeps carrying them
	data["_version"] = VERSION
	data["_saved_at"] = Time.get_unix_time_from_system()
	if not file.put(path, JSON.stringify(data)):
		return false
	_cleared = false
	return true


## The saved state, or {} if there's none (or it's unreadable).
func read() -> Dictionary:
	if not exists():
		return {}
	_owed = {}
	var text := FileAccess.get_file_as_string(path)
	var d := _parse(text)
	if d.has("carry"):
		_owed = _take_carry(d, text)
		write(d)     # hands them to the profile, then rewrites the run without them
	return d


## False when the file had to stay: it's the only place an old run's rewards are safe, and it can't be moved aside
## either. The game still treats the run as over, and the next save carries the rewards on.
func clear() -> bool:
	_hand_over()
	_cleared = false
	if _owed.is_empty():
		_cleared = SafeFile.there(path) and not file.drop(path)
		return not _cleared
	# Rewards still owed come first, even if the run's own file is empty or gone by now (Codex on 426902a). They're written
	# from memory, never copied from a file that might read short; put reads them back. A phone with no room for that can
	# still rename the old file, which needs none, as long as it holds them.
	var left := path + LEFT
	var note := JSON.stringify({"_version": VERSION, "carry": _owed.carry, "carry_id": _owed.carry_id})
	if SafeFile.there(left) or not (file.put(left, note) or _set_aside(left)):
		push_warning("kept %s: its old rewards aren't saved anywhere else yet" % path)
		_cleared = SafeFile.there(path)
		return false
	_owed = {}     # the next write picks them up from there
	_cleared = not file.drop(path)     # still here as well: its rewards have one id, so they arrive once
	return not _cleared


func _set_aside(left: String) -> bool:
	return not file.empties and SafeFile.there(path) and _parse(FileAccess.get_file_as_string(path)).has("carry") and file.move(path, left)


func _parse(text: String) -> Dictionary:
	var j := JSON.new()
	if j.parse(text) != OK or typeof(j.data) != TYPE_DICTIONARY:
		return {}
	return _migrate(j.data)


## Lifts an old run's rewards out of d. The id stays the same however often the same old file is read, so the
## profile can tell a second try from new rewards.
func _take_carry(d: Dictionary, text: String) -> Dictionary:
	var owed := {"carry": d.carry, "carry_id": str(d.get("carry_id", text.sha256_text()))}
	d.erase("carry")
	d.erase("carry_id")
	return owed


## Two files, so either write can fail alone (Codex, Dec 23). The run lets go of old rewards only once the profile
## that holds them is safely on the phone, and the profile takes each id once: never lost, never twice.
func _hand_over() -> void:
	var left := path + LEFT
	if not _owed.is_empty() and _give(_owed):
		_owed = {}
	if SafeFile.there(left):
		var text := FileAccess.get_file_as_string(left)
		var d := _parse(text)
		if d.has("carry") and _give(_take_carry(d, text)):     # unreadable right now: leave it be
			file.drop(left)


func _give(owed: Dictionary) -> bool:
	var profile := get_node_or_null("/root/Profile")
	return profile != null and profile.absorb(owed.carry, owed.carry_id)


## Old saves keep loading: bump VERSION and upgrade here when the save format changes.
func _migrate(d: Dictionary) -> Dictionary:
	if int(d.get("_version", 1)) < 2:
		# Why (Hunter M1): Orb Catch's lives mean nothing in the arena; start at full HP.
		d.erase("lives")
		d["hp"] = 100
		d["_version"] = 2
	if int(d.get("_version", 1)) < 3:
		if not d.has("pews"):
			d["pews"] = {}
		d["_version"] = 3
	if int(d.get("_version", 1)) < 4:
		var pews: Dictionary = d.get("pews", {})
		var carry := {}
		if pews.has("inventory"):
			pews["looted"] = pews.inventory.keys()     # the props stay gone on CONTINUE
		for k in CARRY:
			if pews.has(k):
				carry[k] = pews[k]
				pews.erase(k)
		if not carry.is_empty():
			d["carry"] = carry
		d["where"] = "pews"
		d["_version"] = 4
	if int(d.get("_version", 1)) < 5:
		d["_version"] = 5
	if int(d.get("_version", 1)) < 6:
		if d.has("pews"):
			d["realm"] = d["pews"]
			d.erase("pews")
		d["_version"] = 6
	return d
