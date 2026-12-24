extends RefCounted
## The card the title shows when the profile file won't open (profile.gd `unreadable`). The file stays as it is
## unless the player picks START FRESH, twice, and even then it's only set aside.
##   ProfileSheet.open(title, func(): title._build())

const UI = preload("res://scripts/ui.gd")
const SURE := "TAP AGAIN TO START FRESH"


static func open(parent: Node, on_fixed: Callable) -> VBoxContainer:
	var prof: Node = parent.get_node("/root/Profile")
	var box := UI.sheet(parent, 760)
	UI.heading(box, "YOUR PROGRESS WON'T OPEN", "LATER")
	box.add_child(UI.label("Your cash, trophies and voices are in a file this game can't read right now. It's still here, and nothing will write over it. Until it opens, new cash and trophies won't be kept.", 20))
	var status := UI.label("", 18, UI.DIM)
	var row := UI.columns()
	row.add_child(UI.button("TRY AGAIN", func():
		if not prof.try_again():
			status.text = "It still won't open."
			return
		UI.close_sheet(box)
		on_fixed.call()))
	var fresh: Button = UI.button("START FRESH")
	fresh.pressed.connect(func():
		parent.get_node("/root/Audio").sfx("click")
		if fresh.text != SURE:
			fresh.text = SURE
			status.text = "You'd start with no cash, trophies or voices. The old file is set aside, not erased. A reward still on its way from your last run will arrive."
			return
		if not prof.start_fresh():
			status.text = "That didn't work, and nothing is lost. Your phone may be full. Free some space, then tap again."
			return
		UI.close_sheet(box)
		on_fixed.call())
	row.add_child(fresh)
	box.add_child(row)
	box.add_child(status)
	return box
