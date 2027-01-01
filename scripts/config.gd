extends RefCounted
## Build facts, read from files CI writes into the export (never edit them by hand):
##   res://build_code.txt  counting build number (GitHub run number), e.g. 42
##   res://build.txt       "<sha> <date> #<run>", shown in bug reports
##   res://repo.txt        "owner/name" of the GitHub repo this build came from
## In the editor none of these exist: build 0, repo unknown, updater off.

## Why hunter (Nov 21): this copy of the starter is Hunter, so editor builds point the updater and
## bug reports here, not at the template.
const FALLBACK_REPO := "duffpowell-commits/hunter"


static func _read(path: String) -> String:
	if FileAccess.file_exists(path):
		return FileAccess.get_file_as_string(path).strip_edges()
	return ""


static func build_code() -> int:
	return _read("res://build_code.txt").to_int()


static func build_info() -> String:
	var b := _read("res://build.txt")
	return b if b != "" else "editor build"


static func repo() -> String:
	var r := _read("res://repo.txt")
	return r if r != "" else FALLBACK_REPO


## The APKs in the dev release are named after the repo: <name>.apk for players, <name>-dev.apk with the DEV MENU
## (Dec 31 2026). Each app updates itself with its own kind, so Duff's keeps the menu and a player's never gets it.
static func apk_name(dev: bool = dev_build()) -> String:
	return repo().get_file() + ("-dev" if dev else "") + ".apk"


static func release_url() -> String:
	return "https://github.com/%s/releases/download/dev/" % repo()


## Why display_title (Nov 23): a custom setting, not Godot's. config/name stays "Hunter" because
## Godot names the save folder after it; the title Duff picked is "The Devil You Owe".
static func game_title() -> String:
	return str(ProjectSettings.get_setting("application/config/display_title", "Hunter"))


## "v0.1.42" in a CI build, "dev" in the editor. Shown on the title screen.
static func version_label() -> String:
	var c := build_code()
	return "v0.1.%d" % c if c > 0 else "v0.1"


## Dev-only tools (debug menu): debug exports (<name>-dev.apk) and the editor. Never a release export.
static func dev_build() -> bool:
	return OS.is_debug_build()
