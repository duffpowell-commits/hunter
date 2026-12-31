extends RefCounted
## Puts text in a file so the old one survives anything that goes wrong: write a temp file, read it back, then
## rename it over the old one in one step. Save (the run) and Profile (everything kept) both write through it.
## Why the read-back (Dec 23, Codex on b060e02): when a phone runs out of room halfway, Godot's store_string still
## answers true and get_error stays OK, because the bytes were only waiting to be written. The file is just short.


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


## One rename: it happens whole or not at all, and needs no free space.
func move(from: String, to: String) -> bool:
	return _rename(ProjectSettings.globalize_path(from), ProjectSettings.globalize_path(to)) == OK


## True when it's gone.
func remove(path: String) -> bool:
	return _remove(ProjectSettings.globalize_path(path)) == OK


func _write(to: String, text: String) -> bool:
	var f := FileAccess.open(to, FileAccess.WRITE)
	if f == null:
		return false
	var ok := f.store_string(text)
	f.close()
	return ok


func _rename(from: String, to: String) -> Error:
	return DirAccess.rename_absolute(from, to)


func _remove(path: String) -> Error:
	return DirAccess.remove_absolute(path)
