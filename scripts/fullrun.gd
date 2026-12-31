extends Node
## Autoload "Fullrun": a bot that plays the whole game from the title, with no god mode and no
## teleports (M6, Dec 16 2026; docs/FULL_GAME_SCOPE.md). Off unless started with `-- --fullrun`.
##   tools/fullrun.sh --seed 1            -> last line "FULLRUN PASS ..." or "FULLRUN FAIL ..."
## Why a second bot: scripts/autoplay.gd is a staged check list (it places the hero, turns god
## mode on for the Casino and runs on a wall-clock timer); it proves each feature works. This one
## proves the game can be *finished*: it walks, fights, dies, retries, goes home and picks the next
## hunt the way a player would, as far as the game is built.
##
## How it plays: it presses the same handlers the touch controls call (game.gd's gesture, context,
## COUNTER, DODGE and HEAL handlers, and the buttons on every sheet) and steers through
## `arena.bot_stick`, the hook the autoplay bot already uses. It does not send raw touches: the
## swipe pad times taps with the wall clock, and this bot runs faster than real time
## (`--fixed-fps`), so raw-touch coverage stays with autoplay.
## Repeatable: `--seed N` seeds every scene load (scripts/realms.gd) and the run uses fixed frame
## steps, so the same seed should print the same RESULT line.

const Realms = preload("res://scripts/realms.gd")
const GameData = preload("res://scripts/game_data.gd")
const LairRules = preload("res://scripts/lair_rules.gd")
const EndingRules = preload("res://scripts/ending_rules.gd")
const FurfurRules = preload("res://scripts/furfur_rules.gd")

const STEP := 1.0 / 60.0
const PRESS_GAP := 0.4             # seconds between button presses, like a thumb
const SHEET_ORDER := ["CHAIN HIM", "FIGHT", "CLOSE", "OK", "GOT IT", "CONTINUE", "BACK"]

var on := false
var seed_n := 1
var until := "end"                 # stop once this boss's voice is owned and we're home ("end" = as far as built)
var finisher := "CLEAN"
var max_minutes := 60.0            # game time, not wall time
var without := ""                  # a realm the bot may not enter: the control that must NOT pass --until end
var ending := "the_devil_you_owe"  # what it picks at Price's desk; it does what that takes in Furfur's cage first
var first := ""                    # a realm to take first when two are open (Quarry or Ballroom)
var style := "fighter"             # "passive" = walks up and never fights back: the control that must die
var reaction := 0.3                # seconds before the bot answers a wind-up (a person is not instant)
var notice := 0.75                 # share of wind-ups it notices at all
var _threat_t := 0.0
var _threat_seen := false
var retries := 4                   # TRY AGAIN this many times in one hunt, then LIMP HOME

var t := 0.0                       # game seconds played
var deaths := 0
var hunts := 0
var limps := 0
var equips := 0                  # voices the bot equipped itself and saw in the loadout afterwards
var equipped_log: Array[String] = []
var _equip_asked := ""
var crafts := 0                  # things made in the workshop
var damage_taken := 0            # HP the hero lost over the whole run (a bot that is never hit proves little)
var _hp_seen := 0
var log_lines: Array[String] = []
var _press_t := 0.0
var _act_t := 0.0
var _special_t := 0.0
var _dodge_t := 0.0
var _deaths_here := 0
var _last_scene := ""
var _progress_key := ""
var _progress_t := 0.0
var _side := 0.0
var _done := false
var _started := false
var _where_seen := ""
var _in_ending := false
var _search_tries := 0
var _searches_done := 0
var _searches_seen := 0
var credits_seen := false
var _walk_t := 0.0
var _walk_from := Vector3.INF
var _slide := 0.0
var _slide_side := 1.0


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if not "--fullrun" in args:
		queue_free()
		return
	on = true
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in args:
		if a.begins_with("--seed="):
			seed_n = int(a.trim_prefix("--seed="))
		elif a.begins_with("--until="):
			until = a.trim_prefix("--until=").to_lower()
		elif a.begins_with("--without="):
			without = a.trim_prefix("--without=").to_lower()
		elif a.begins_with("--first="):
			first = a.trim_prefix("--first=").to_lower()
		elif a.begins_with("--ending="):
			ending = a.trim_prefix("--ending=").to_lower()
		elif a.begins_with("--reaction="):
			reaction = float(a.trim_prefix("--reaction="))
		elif a.begins_with("--notice="):
			notice = float(a.trim_prefix("--notice="))
		elif a.begins_with("--style="):
			style = a.trim_prefix("--style=")
		elif a.begins_with("--finisher="):
			finisher = a.trim_prefix("--finisher=").to_upper()
		elif a.begins_with("--max-minutes="):
			max_minutes = float(a.trim_prefix("--max-minutes="))
	Realms.run_seed = maxi(1, seed_n)
	seed(hash([Realms.run_seed, "boot"]))
	get_node("/root/DebugMenu").god_mode = false
	# Settings a first launch would ask about: skip the GPU timing, keep the intro.
	var s := get_node("/root/Settings")
	if int(s.get_value("tier")) < 0:
		s.set_value("tier", 0)
	_say("FULLRUN START seed=%d until=%s finisher=%s" % [seed_n, until, finisher])


func _say(line: String) -> void:
	log_lines.append(line)
	print(line)


func _note(what: String) -> void:
	_say("FULLRUN %s t=%.0fs" % [what, t])


func _process(_dt: float) -> void:
	if not on or _done:
		return
	_press_t -= STEP
	_act_t -= STEP
	_special_t -= STEP
	_dodge_t -= STEP
	var scene := get_tree().current_scene
	if scene == null or get_node("/root/Loader").busy():
		return
	t += STEP                      # game time: loading screens don't count
	if t > max_minutes * 60.0:
		_finish(false, "out of time (%.0f game minutes)" % max_minutes)
		return
	var key := _state_key(scene)
	if key != _progress_key:
		_progress_key = key
		_progress_t = t
	elif t - _progress_t > 240.0:
		var where_at := ""
		if scene.get("arena") != null:
			var hp: Vector3 = scene.arena.hero.global_position
			where_at = " hero at (%.1f, %.1f) %s" % [hp.x, hp.z, scene.arena.call("bug_state") if scene.arena.has_method("bug_state") else ""]
		_finish(false, "stuck for 4 game minutes at: " + key + where_at)
		return
	var kind: String = str(scene.get_script().resource_path).get_file() if scene.get_script() != null else str(scene.name)
	if kind != _last_scene:
		_last_scene = kind
	match kind:
		"boot.gd":
			var splash := scene.get_node_or_null("StudioSplash")
			if splash != null and not splash.finished and _ready_to_press():
				splash._dismiss()
		"intro.gd":
			if _ready_to_press():
				scene.next()
		"ending.gd":
			if not _in_ending:
				_in_ending = true
				_note("ENDING %s" % str(scene.ending.get("id", "?")))
			if _ready_to_press():
				if scene.in_credits:
					credits_seen = true
					scene.skip_ahead()      # the roll is checked by a rule test; the bot doesn't wait it out
				else:
					scene.next()
		"title.gd":
			if credits_seen:
				# The only success for --until end: the ending played, the credits rolled, the
				# title came back, and the run did what a run must (equipped a voice it earned).
				if equips < 1:
					_finish(false, "credits rolled but the bot never equipped anything")
				elif not get_node("/root/Profile").data.endings.has(ending):
					_finish(false, "credits rolled but the ending wasn't %s" % ending)
				else:
					_finish(true, "credits rolled")
				return
			if _ready_to_press():
				_press_named(scene, ["NEW GAME"] if not _started else ["CONTINUE", "NEW GAME"])
				_started = true
		"game.gd":
			_play(scene)


## What "progress" means for the stuck check: place, phase, boss HP band, hero HP band, home state.
func _state_key(scene: Node) -> String:
	if scene.get("arena") == null:
		return str(scene.name)
	var a: Node = scene.arena
	var p: Dictionary = get_node("/root/Profile").data
	var rules: Variant = a.get("rules")
	var boss: String = "%d/%d" % [int(rules.boss_phase), int(rules.boss_hp / 10.0)] if rules != null else ""
	return "%s|%s|%s|hp%d|v%d|n%d|d%d|%s|%s" % [scene.where, boss, a.call("context_label") if a.has_method("context_label") else "",
		int(a.hp / 10), p.voices.size(), int(p.nights), deaths, str(a.get("raid_wave")), str(get_tree().get_nodes_in_group("sheet").size())]


func _ready_to_press() -> bool:
	if _press_t > 0.0:
		return false
	_press_t = PRESS_GAP
	return true


func _buttons(under: Node) -> Array[Button]:
	var out: Array[Button] = []
	for n in under.find_children("*", "Button", true, false):
		var b := n as Button
		if b.is_visible_in_tree() and not b.disabled:
			out.append(b)
	return out


## Presses the first enabled button whose text starts with one of `names`, in that order.
func _press_named(under: Node, names: Array) -> bool:
	var bs := _buttons(under)
	for want: String in names:
		for b in bs:
			if b.text.begins_with(want):
				b.pressed.emit()
				return true
	return false


# ---------------------------------------------------------------- in the game scene

func _play(game: Node) -> void:
	var arena: Node = game.arena
	if arena == null:
		return
	var prof: Dictionary = get_node("/root/Profile").data
	if str(game.where) != _where_seen:
		_where_seen = str(game.where)
		_deaths_here = 0 if _where_seen == "lair" else _deaths_here
		_search_tries = 0
		if Realms.is_hunt(_where_seen):
			hunts += 1
		_note("ENTER %s voices=%s hp=%d" % [_where_seen, ",".join(prof.voices), int(arena.hp)])
	if int(game.searches) > _searches_seen:
		_searches_done += int(game.searches) - _searches_seen
	_searches_seen = int(game.searches)
	if int(arena.hp) < _hp_seen:
		damage_taken += _hp_seen - int(arena.hp)
	_hp_seen = int(arena.hp)
	if arena.hero.position.y < -1.0:
		_finish(false, "the hero fell out of %s at (%.1f, %.1f)" % [game.where, arena.hero.position.x, arena.hero.position.z])
		return
	var sheets := get_tree().get_nodes_in_group("sheet")
	if not sheets.is_empty():
		arena.bot_stick = Vector2.ZERO
		if _ready_to_press():
			_answer_sheet(game, sheets.back(), prof)
		return
	if game.over or game.paused:
		return
	if game.where == "lair":
		_lair(game, arena, prof)
	else:
		_hunt(game, arena, prof)


func _answer_sheet(game: Node, sheet: Node, prof: Dictionary) -> void:
	var names: Array = []
	if game.over:
		deaths += 1
		_deaths_here += 1
		if _deaths_here > retries and _press_named(sheet, ["LIMP HOME"]):
			limps += 1
			_deaths_here = 0
			_note("LIMP HOME from %s" % game.where)
			return
		_note("DIED in %s (%d here)" % [game.where, _deaths_here])
		names = ["TRY AGAIN", "LIMP HOME"]
	# A sheet that reopens while its old copy is closing is renamed "Station_voices2", so match
	# the start of the name (the workshop was being closed early for the same reason).
	elif str(sheet.name).begins_with("Station_voices"):
		# Equip the newest usable voice in slot 2, then check the loadout really changed.
		var want := _voice_to_equip(prof)
		if want.is_empty():
			if not _equip_asked.is_empty():
				if prof.equipped.size() > 1 and str(prof.equipped[1]) == _equip_asked:
					equips += 1
					equipped_log.append(_equip_asked)
					_note("EQUIPPED %s in slot 2 (loadout %s)" % [_equip_asked, ",".join(prof.equipped)])
				else:
					_finish(false, "asked to equip %s but the loadout is %s" % [_equip_asked, ",".join(prof.equipped)])
					return
				_equip_asked = ""
			names = ["CLOSE"]
		else:
			var slot: Node = sheet.find_child("VoiceSlot1", true, false)
			if slot is Button:
				(slot as Button).pressed.emit()
			return
	elif _is_voice_pick(sheet):
		var want := _voice_to_equip(prof)
		var short := str(GameData.load_json("voices/" + want).get("short", want)).to_upper()
		_equip_asked = want
		if not _press_named(sheet, [short + ":"]):
			_finish(false, "the voice sheet has no button for %s" % want)
		return
	elif str(sheet.name).begins_with("Station_workshop"):
		# Craft everything the bag allows, then close (the sheet reopens after each craft).
		if _press_named(sheet, ["CRAFT "]):
			crafts += 1
			return
		names = ["CLOSE"]
	elif str(sheet.name).begins_with("Station_cage"):
		names = ["GIVE "] if _wants(prof) == "GIVE" else ["TALK"] if _wants(prof) == "TALK" else ["CLOSE"]
	elif sheet.name == "Desk":
		var e := EndingRules.by_id(ending, GameData.load_json("endings"))
		if not _press_named(sheet, [str(e.pick.button)]):
			_finish(false, "%s isn't on Price's desk" % ending)
		return
	elif sheet.name == "DeskSure":
		_note("PICKED %s" % ending)
		(sheet.find_child("Yes", true, false) as Button).pressed.emit()
		return
	elif str(sheet.name).begins_with("Station_map_room"):
		var next := _next_realm(prof)
		if next.is_empty():
			# Codex review (Dec 16): "nothing left" is never success. With --until end only the
			# credits followed by the title count; with a named boss only that boss eaten.
			_finish(false, "nothing left to hunt and the credits never rolled" if until == "end" else "nothing left to hunt and %s was never eaten" % until)
			return
		names = ["HUNT %s" % Realms.info(next).name]
	else:
		names = [finisher, "CLEAN"] + SHEET_ORDER
	if not _press_named(sheet, names):
		var bs := _buttons(sheet)
		if not bs.is_empty():
			bs.back().pressed.emit()


## The next hunt: the first open realm whose boss isn't eaten yet; else a realm with unfinished
## business (the Casino's vault while Gus's debt is unpaid).
func _next_realm(prof: Dictionary) -> String:
	var open_now: Array[String] = []
	var finale := ""
	for r: Dictionary in Realms.all():
		var id := str(r.id)
		if not Realms.open_for(prof.voices, id) or id == without:
			continue
		if r.get("finale", false) == true:
			finale = id                  # the last stop: after every hunt and every grudge
		elif not prof.voices.has(str(r.boss_short).to_lower()):
			open_now.append(id)
	if open_now.has(first):
		return first                     # --first ballroom: where the order is the player's choice
	if not open_now.is_empty():
		return open_now[0]
	if prof.voices.has("gus") and prof.get("gus_debt_paid", false) != true and Realms.open_for(prof.voices, "casino"):
		return "casino"
	if until != "end" and prof.voices.has(until):
		return ""
	# Mercies cost money and he tells one secret a night. Not enough of either left before Price? Hunt the church again.
	if int(prof.furfur_lore) < int(_needs().get("secrets", 0)) or _short_of_cash(prof):
		return "pews"
	return finale if int(prof.get("runs_finished", 0)) == 0 else ""


## Does the wanted ending still take mercies there's no money for?
func _short_of_cash(prof: Dictionary) -> bool:
	return int(prof.cash) < (int(_needs().get("clauses", 0)) - int(prof.clauses_read)) * int(GameData.load_json("furfur").cage.mercy_cost)


func _needs() -> Dictionary:
	return EndingRules.by_id(ending, GameData.load_json("endings")).get("needs", {})


## What the wanted ending still takes from Furfur that he'd give tonight: "GIVE" (a mercy, for a clause), "TALK" or "".
func _wants(prof: Dictionary) -> String:
	var cfg := GameData.load_json("furfur")
	if int(prof.clauses_read) < int(_needs().get("clauses", 0)) and FurfurRules.mercy_block(prof, cfg).is_empty():
		return "GIVE"
	if int(prof.furfur_lore) < int(_needs().get("secrets", 0)) and FurfurRules.talk_block(prof, cfg).is_empty():
		return "TALK"
	return ""


## The newest voice that is earned, unlocked and not in the loadout ("" = nothing to equip).
## The game fills both slots with the first two voices by itself, so from the third boss on the
## player has to choose; the bot always puts the newest one in slot 2.
func _voice_to_equip(prof: Dictionary) -> String:
	for i in range(prof.voices.size() - 1, -1, -1):
		var id := str(prof.voices[i])
		if LairRules.voice_locked(prof, id):
			continue
		return "" if prof.equipped.has(id) else id
	return ""


## The pick sheet the shrine opens has no name of its own: it is the one with "EMPTY THIS SLOT".
func _is_voice_pick(sheet: Node) -> bool:
	for b in _buttons(sheet):
		if b.text == "EMPTY THIS SLOT":
			return true
	return false


func _can_craft(prof: Dictionary) -> bool:
	var lair := GameData.load_json("lair")
	for r: Dictionary in GameData.load_json("recipes").recipes:
		if LairRules.craft_block(prof, r, lair).is_empty():
			return true
	return false


## Home with the goal met: only for a named boss (--until gus). --until end is never met in the
## lair: its one success is the credits and then the title (see "title.gd" in _process).
func _goal_met(prof: Dictionary) -> bool:
	return until != "end" and prof.voices.has(until)


func _lair(game: Node, arena: Node, prof: Dictionary) -> void:
	if bool(arena.raid_active) or bool(arena.invasion_active):
		_fight(game, arena)
		return
	if _goal_met(prof):
		_finish(true, "home with %s" % until)
		return
	# The voice shrine first, when a newer voice is waiting (M9: the bot equips along the way).
	if not _voice_to_equip(prof).is_empty():
		if arena.call("context_label") == "VOICES":
			arena.bot_stick = Vector2.ZERO
			if _ready_to_press():
				game._context_action()
			return
		_walk(arena, GameData.vec3(arena.cfg.layout.stations.voices))
		return
	if not _wants(prof).is_empty():
		if arena.call("context_label") == "FURFUR'S CAGE":
			arena.bot_stick = Vector2.ZERO
			if _ready_to_press():
				game._context_action()
			return
		_walk(arena, GameData.vec3(arena.cfg.layout.stations.cage))
		return
	# The workshop first, when the bag can make something (M9: the bot crafts along the way).
	if _can_craft(prof):
		if arena.call("context_label") == "WORKSHOP":
			arena.bot_stick = Vector2.ZERO
			if _ready_to_press():
				game._context_action()
			return
		_walk(arena, GameData.vec3(arena.cfg.layout.stations.workshop))
		return
	# Combo offers (TAKEDOWN) can linger a moment after a raid; the map room is the goal.
	var at: Vector3 = GameData.vec3(arena.cfg.layout.stations.map_room)
	if arena.call("context_label") == "MAP ROOM":
		arena.bot_stick = Vector2.ZERO
		if _ready_to_press():
			game._context_action()
		return
	_walk(arena, at)


func _hunt(game: Node, arena: Node, _prof: Dictionary) -> void:
	if arena.call("in_kill_scene") == true:
		arena.bot_stick = Vector2.ZERO
		return
	var label := str(arena.call("context_label"))
	# Unfinished business here (the vault) comes before the portal home.
	var goal: Variant = arena.call("objective_position") if arena.has_method("objective_position") else null
	if arena.has_method("at_the_end") and arena.at_the_end():      # Price is down: his desk, whoever else is standing
		if label != arena.DESK:
			_walk(arena, goal)
			return
		arena.bot_stick = Vector2.ZERO
		if _ready_to_press():
			game._context_action()
		return
	var plate: Node3D = arena.get_node_or_null("CollectionPlate")
	if plate != null and not plate.is_queued_for_deletion() and arena.get("portal_ready") == true and _short_of_cash(_prof):
		if label != "COLLECT PLATE":
			_walk(arena, plate.global_position)
			return
		if _ready_to_press():
			game._context_action()
		return
	if label == "RETURN HOME" and goal != null:
		label = ""
	if label == "RETURN HOME" and goal == null and arena.get("_loot_nodes") != null \
			and not arena.get("_loot_nodes").filter(func(n): return is_instance_valid(n) and not n.is_queued_for_deletion()).is_empty() and _search_tries < 12:
		label = ""                       # loot first
	if label == "SHATTER" and float(arena.hp) < float(arena.max_hp) * 0.35:
		label = ""                       # a mirror cuts you too: not when nearly dead
	if label in ["FINISH", "EAT", "RETURN HOME", "AMBUSH", "TAKEDOWN", "FINISHER", "SILENT KILL", "ROB VAULT", "PICK UP", "SHATTER", "LOOPHOLE"]:
		if _ready_to_press():
			if label in ["EAT", "ROB VAULT"]:
				_note("%s in %s" % [label, game.where])
			game._context_action()
		if label in ["FINISH", "EAT", "RETURN HOME", "ROB VAULT"]:
			arena.bot_stick = Vector2.ZERO
			return
	# The fight is over: search what is left in the room before going home (a hold, like a thumb).
	if arena.get("portal_ready") == true and goal == null and arena.call("realm_combat_active") != true:
		var loot: Array = arena.get("_loot_nodes").filter(func(n): return is_instance_valid(n) and not n.is_queued_for_deletion())
		if not loot.is_empty() and _search_tries < 12:
			if str(arena.call("context_label")) == "SCAVENGE":
				arena.bot_stick = Vector2.ZERO
				if not game.searching:
					_search_tries += 1
					game._search_begin()
					if float(arena.get("search_hold")) <= 0.0:
						game._context_action()
			else:
				_walk(arena, (loot[0] as Node3D).global_position)
			return
		if label == "RETURN HOME" and _ready_to_press():
			game._context_action()
		arena.bot_stick = Vector2.ZERO
		return
	if goal == null and arena.get("portal_ready") == true and arena.call("realm_combat_active") != true:
		arena.bot_stick = Vector2.ZERO
		return
	_fight(game, arena)


# ---------------------------------------------------------------- fighting

func _fight(game: Node, arena: Node) -> void:
	var hero: Node3D = arena.hero
	if hero.dead:
		arena.bot_stick = Vector2.ZERO
		return
	if game.heal_btn != null and game.heal_btn.visible and float(arena.hp) < float(arena.max_hp) * 0.45 and _ready_to_press():
		game.heal()
	if style == "passive":
		var whom := _target(arena)
		if whom != null:
			_walk(arena, whom.global_position)
		return
	# A person needs a moment to see a wind-up, and sometimes misses it altogether. Each new
	# threat gets one roll: noticed (after `reaction` seconds) or not.
	var danger := _danger(arena)
	var threat: bool = arena.counter_ready() or danger != Vector3.INF
	if not threat:
		_threat_t = 0.0
		_threat_seen = false
	else:
		if _threat_t == 0.0:
			_threat_seen = randf() < notice
		_threat_t += STEP
	var reacting := threat and _threat_seen and _threat_t >= reaction
	if reacting and arena.counter_ready() and _act_t <= 0.0:
		_act_t = 0.25
		game._counter()
		return
	if reacting and danger != Vector3.INF:
		# Get out: walk away from it, and roll if it is about to land.
		var away := hero.global_position - danger
		away.y = 0.0
		if away.length() < 0.05:
			away = Vector3(1, 0, 0)
		var v := Vector2(away.x, away.z).normalized()
		arena.bot_stick = v
		if _dodge_t <= 0.0:
			_dodge_t = 1.0
			arena.dodge_toward(v)
		return
	var target := _target(arena)
	if target == null:
		var goal: Variant = arena.call("objective_position") if arena.has_method("objective_position") else null
		if goal != null:
			_walk(arena, goal)
		else:
			arena.bot_stick = Vector2.ZERO
		return
	var to := target.global_position - hero.global_position
	to.y = 0.0
	var d := to.length()
	if _stance(arena, target):
		arena.bot_stick = Vector2.ZERO      # he's waiting for a strike: don't give him one
		return
	if d > 1.7:
		_walk(arena, target.global_position)
	else:
		arena.bot_stick = Vector2.ZERO
	if d < 5.0 and _act_t <= 0.0 and arena._free():
		_act_t = 0.22
		if d < 2.6 and _special_t <= 0.0:
			_special_t = 2.5
			game._on_gesture("swipe", arena.target_screen_dir())
		elif d < 2.6 and int(arena.combo_count()) % 4 == 3:
			game._on_gesture("heavy", Vector2.ZERO)
		else:
			game._on_gesture("light", Vector2.ZERO)


## Who to hit: the nearest thing the game lets a strike reach; before a hunt starts, the boss
## himself (walk up and be seen).
func _target(arena: Node) -> Node3D:
	var best: Node3D = null
	var best_d := INF
	for c: Node3D in arena._targets():
		if c.get("dead") == true:
			continue
		var d: float = arena._flat_dist(c)
		if d < best_d:
			best_d = d
			best = c
	if best == null and arena.get("encounter_started") == false and arena.get("boss_defeated") != true:
		return arena.dummy
	return best


func _stance(arena: Node, target: Node3D) -> bool:
	return target == arena.dummy and arena.get("_stance") == true and float(arena.get("_boss_telegraph")) > 0.0


## Where the hurt is coming from, or Vector3.INF. The boss's wind-up (unless it is a heal, which
## wants hitting), a marked patch of ground, a lingering zone.
func _danger(arena: Node) -> Vector3:
	var hero: Node3D = arena.hero
	var rules: Variant = arena.get("rules")
	if rules == null or arena.get("encounter_started") != true or arena.get("boss_defeated") == true:
		return Vector3.INF
	var here := hero.global_position
	if arena.has_method("danger_spots"):
		for z: Dictionary in arena.danger_spots():
			if Vector2(here.x - z.at.x, here.z - z.at.z).length() < float(z.radius) + 0.5:
				return z.at
	var flock: Variant = arena.get("_flock_node")
	if flock != null and is_instance_valid(flock):
		var fr := float(rules.config.boss.moves.get("flock", {}).get("radius", 2.4))
		if Vector2(here.x - flock.global_position.x, here.z - flock.global_position.z).length() < fr + 0.4:
			return flock.global_position
	if float(arena.get("_boss_telegraph")) <= 0.0:
		return Vector3.INF
	var move_name := str(arena.get("_boss_move"))
	var data: Dictionary = rules.config.boss.moves.get(move_name, {})
	var kind := str(data.get("kind", ""))
	if kind in ["heal", "counter", "armor"] or move_name == "laying_of_hands" or move_name == "house_edge":
		return Vector3.INF
	var boss: Node3D = arena.dummy
	if kind == "slam":
		var mark: Vector3 = arena.get("_slam_at")
		return mark if Vector2(here.x - mark.x, here.z - mark.z).length() < float(data.get("radius", 2.0)) + 0.5 else Vector3.INF
	if kind in ["charge", "shots"] or move_name == "loaded_dice":
		# Step sideways off the line he is aiming down.
		var aim: Vector3 = arena.get("_aim")
		var side := aim.cross(Vector3.UP).normalized()
		return here - side * (1.0 if _side >= 0.0 else -1.0)
	var reach := float(data.get("radius", 3.0)) + 0.6
	return boss.global_position if arena._flat_dist(boss) < reach else Vector3.INF


## Walk toward a point, round solid props (the same steering the minions use).
func _walk(arena: Node, to_point: Vector3) -> void:
	var from: Vector3 = arena.hero.global_position
	var to := to_point - from
	to.y = 0.0
	if to.length() < 0.2:
		arena.bot_stick = Vector2.ZERO
		return
	var dir := to.normalized()
	# Wedged on a prop (no ground covered in a second and a half)? Slide round it the other way.
	_walk_t += STEP
	if _walk_t >= 1.5:
		if from.distance_to(_walk_from) < 0.4:
			_slide = 1.0
			_slide_side = -_slide_side
		_walk_t = 0.0
		_walk_from = from
	if _slide > 0.0:
		_slide -= STEP
		dir = dir.rotated(Vector3.UP, _slide_side * 1.75)
	elif arena.has_method("steer"):
		var way: Array = arena.steer(from, dir, _side, 0.9, 0.45)
		dir = way[0]
		_side = way[1]
	arena.bot_stick = Vector2(dir.x, dir.z)


# ---------------------------------------------------------------- the end

func _finish(ok: bool, why: String) -> void:
	_done = true
	var p: Dictionary = get_node("/root/Profile").data
	# The RESULT line is what two runs of one seed must share: what was reached and what it cost.
	_say("FULLRUN RESULT seed=%d first=%s voices=%s trophies=%s debt_paid=%s nights=%d hunts=%d deaths=%d limps=%d damage_taken=%d scavenged=%d crafts=%d equipped=%s corruption=%d cash=%d parts=%d furfur=%s ending=%s" % [
		seed_n, first if not first.is_empty() else "-", ",".join(p.voices), ",".join(p.trophies), str(p.get("gus_debt_paid", false)), int(p.nights), hunts, deaths, limps, damage_taken, _searches_done, crafts, ",".join(equipped_log) if not equipped_log.is_empty() else "-",
		int(p.corruption), int(p.cash), int(p.parts), str(p.furfur), ",".join(p.get("endings", [])) if not p.get("endings", []).is_empty() else "-"])
	_say("FULLRUN TIME %.1f game minutes" % (t / 60.0))
	_say(("FULLRUN PASS " if ok else "FULLRUN FAIL ") + why)
	get_tree().quit(0 if ok else 1)
