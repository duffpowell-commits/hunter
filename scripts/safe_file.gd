extends RefCounted
## Puts text in a file so the old one survives anything that goes wrong: write a temp file, read it back, then
## rename it over the old one in one step. Save (the run) and Profile (everything kept) both write through it.
## Why the read-back (Dec 23, Codex on b060e02): when a phone runs out of room halfway, Godot's store_string still
## answers true and get_error stays OK, because the bytes were only waiting to be written. The file is just short.

var empties := OS.has_feature("web")


func put(path: String, text: String) -> bool:
	var tmp := path + ".tmp"
	var why := ""
	if not _write(tmp, text):
		why = "can't write"
	elif FileAccess.get_file_as_string(tmp) != text:
		why = "the file came out short"
	elif not move(tmp, path):
		why = "can't put it in place"
	if why == "":
		return true
	push_warning("save failed, kept the last one: %s (%s)" % [why, path])
	if FileAccess.file_exists(tmp):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp))
	return false


## Is there a file here with something in it?
static func there(path: String) -> bool:
	return FileAccess.file_exists(path) and FileAccess.get_size(path) > 0


## Ends a file. In a browser it's emptied instead of removed: the browser copies changed files to its own storage a
## moment later, and one that vanished in between makes that copy fail, so the old one is still kept (Wildmade, Dec 23).
## If it can't be emptied it stays, and this says so. Removing it then would bring the same failure back (Codex, Dec 23).
func drop(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return true
	return _empty(path) if empties else _remove(path)


## One rename: it happens whole or not at all, and needs no free space.
func move(from: String, to: String) -> bool:
	return _rename(ProjectSettings.globalize_path(from), ProjectSettings.globalize_path(to)) == OK


func _write(to: String, text: String) -> bool:
	var f := FileAccess.open(to, FileAccess.WRITE)
	if f == null:
		return false
	var ok := f.store_string(text)
	f.close()
	return ok


func _empty(path: String) -> bool:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.close()
	return f != null and FileAccess.get_size(path) == 0


func _remove(path: String) -> bool:
	return DirAccess.remove_absolute(ProjectSettings.globalize_path(path)) == OK


func _rename(from: String, to: String) -> Error:
	return DirAccess.rename_absolute(from, to)
