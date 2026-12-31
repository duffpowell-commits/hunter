extends Node
## Autoload "Profile": everything the hunter keeps between runs, in its own file
## (user://profile.json). Cash, heat, parts, corruption, the inventory, trophies and where they hang,
## voices and which are equipped, workshop upgrades, set traps, nights, raids.
## Why (Nov 23, M2 review): rewards lived only in the run save's "pews" blob, so NEW GAME and
## GAME OVER wiped them. The run save (Save) now holds only the run in progress; this file is never
## cleared by NEW GAME or a death. The rules that change it live in lair_rules.gd (no nodes).
##
## Old run saves (Save v3) carried the rewards; Save._migrate lifts them out and Save.read() hands
## them to absorb() once, so a player who updates mid-run keeps what they earned.

const LairRules = preload("res://scripts/lair_rules.gd")
const SafeFile = preload("res://scripts/safe_file.gd")

## 1 = Hunter M3 (Nov 23).
const VERSION := 2
var path := "user://profile.json"
## START FRESH's new file, until the damaged one is out of its way. Only ever a blank profile, so a leftover is worth
## nothing: no live file means a blank profile anyway.
const NEW := ".new"
var file := SafeFile.new()
var data: Dictionary = {}
## The file is there but won't open (Vig, build 152). It may still hold everything the player kept, so nothing
## writes over it: data is only a stand-in until it opens again or the player picks START FRESH on the title.
var unreadable := false

signal changed


func _ready() -> void:
	load_profile()


func load_profile() -> void:
	data = LairRules.blank()
	unreadable = false
	_drop_new()
	if not FileAccess.file_exists(path):
		return
	var j := JSON.new()
	if j.parse(FileAccess.get_file_as_string(path)) != OK or typeof(j.data) != TYPE_DICTIONARY:
		unreadable = true
		push_warning("%s won't open; leaving it as it is" % path)
		return
	data = _migrate(j.data)


## Writes through safe_file.gd, like Save, so a kill or a full phone mid-write can't cost the profile.
func save() -> bool:
	if unreadable:
		changed.emit()
		return false
	var d := data.duplicate(true)
	d["_version"] = VERSION
	var ok := file.put(path, JSON.stringify(d))
	changed.emit()
	return ok


## For a step that can't be taken back: the change is made on a copy, and only counts once that copy is safely on the
## phone. False = nothing changed, in the file or here (Codex, Dec 31: a full phone at Price's desk lost the ending).
func commit(change: Callable) -> bool:
	if unreadable:
		return false
	var next := data.duplicate(true)
	change.call(next)
	next["_version"] = VERSION
	if not file.put(path, JSON.stringify(next)):
		return false
	for k in next:
		if not data.has(k) or data[k] != next[k]:
			data[k] = next[k]
	changed.emit()
	return true


## The player's own choice, never ours: the damaged file is set aside under a name nothing else uses. The new file
## is written first, so on a full phone this fails with nothing changed. False = still not done, try again.
func start_fresh() -> bool:
	if not unreadable:
		return true
	var blank := LairRules.blank()
	blank["_version"] = VERSION
	if not file.put(path + NEW, JSON.stringify(blank)):
		return false
	if FileAccess.file_exists(path):
		var aside := path + ".damaged"
		var n := 2
		while FileAccess.file_exists(aside):
			aside = "%s.damaged%d" % [path, n]
			n += 1
		if not file.move(path, aside):
			_drop_new()
			return false
		if not file.move(path + NEW, path):
			file.move(aside, path)     # back where it was; if even that fails, it's still safe under its new name
			_drop_new()
			return false
	elif not file.move(path + NEW, path):
		_drop_new()
		return false
	load_profile()
	changed.emit()
	return not unreadable


func _drop_new() -> void:
	if FileAccess.file_exists(path + NEW):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path + NEW))


## TRY AGAIN: true only when the kept progress opens, or there's none and a new file really saves.
func try_again() -> bool:
	load_profile()
	if unreadable:
		return false
	if not FileAccess.file_exists(path) and not save():
		unreadable = true
		return false
	changed.emit()
	return true


## Tests and the dev menu only. A player never loses the profile.
func reset() -> void:
	data = LairRules.blank()
	unreadable = false
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	changed.emit()


## Rewards from an old run save (Save v3 "pews" blob). Adds, never replaces, and takes each id once. True only
## when they're safely on the phone; false means ask again (they aren't added twice).
func absorb(carry: Dictionary, carry_id: String) -> bool:
	if unreadable:
		return false
	if carry_id in data.carried:
		return save()
	data.carried.append(carry_id)
	LairRules.gain(data, {"cash": int(carry.get("cash", 0)), "heat": int(carry.get("heat", 0)),
		"parts": int(carry.get("parts", 0)), "corruption": int(carry.get("corruption", 0))})
	var inv: Dictionary = carry.get("inventory", {})
	for id in inv:
		data.inventory[id] = int(data.inventory.get(id, 0)) + int(inv[id])
	for t in carry.get("trophies", []):
		LairRules.add_trophy(data, str(t))
	for v in carry.get("unlocked_voices", []):
		LairRules.add_voice(data, str(v))
	var slots: Dictionary = carry.get("extra_special_slots", {})
	for v in slots:
		data.voice_levels[v] = int(data.voice_levels.get(v, 0)) + int(slots[v])
	return save()


func _migrate(d: Dictionary) -> Dictionary:
	# Fill any key a newer build added, so old profiles keep loading.
	var blank := LairRules.blank()
	for k in blank:
		if not d.has(k):
			d[k] = blank[k]
	d["_version"] = VERSION
	return d
