extends Node
## Autoload "Autoplay": a bot that plays the whole flow with real taps and saves screenshots.
## Off unless the game is started with `-- --autoplay`. Run it (needs a screen, so xvfb):
##   tools/autoplay.sh            -> docs/renders/flow_*.png, prints one PASS line per check
## It ends with "AUTOPLAY PASS" or "AUTOPLAY FAIL <step>"; CI fails without the PASS or on any FAIL line.
## Uses its own settings/save folder (XDG_DATA_HOME in the script), never the player's.
##
## When the game grows, extend `_run()`: drive the real game the way a player would, and add a
## PASS line for each thing that must keep working.

var shots := ""
var clip := ""                          # --clip=DIR: save a gameplay clip's frames there
const KillBlood = preload("res://scripts/blood.gd")
const KillScene = preload("res://scripts/kill_scene.gd")
const EndingRules = preload("res://scripts/ending_rules.gd")
const GameData = preload("res://scripts/game_data.gd")
const UI_ = preload("res://scripts/ui.gd")
const LairRules = preload("res://scripts/lair_rules.gd")
const FurfurRules = preload("res://scripts/furfur_rules.gd")
const CLIP_SECS := 15.0                 # wide 16:9, the way the game is held
var failed := false
var training_arena := false
var _start_ms := 0                      # when game code first runs (engine/driver start-up excluded)


func _ready() -> void:
	_start_ms = Time.get_ticks_msec()
	if not "--autoplay" in OS.get_cmdline_user_args():
		queue_free()
		return
	training_arena = true
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			shots = a.trim_prefix("--shots=")
		if a.begins_with("--clip="):
			clip = a.trim_prefix("--clip=")
	if shots != "":
		DirAccess.make_dir_recursive_absolute(shots)
	get_tree().create_timer(600.0).timeout.connect(func(): _fail("timeout"))
	_run.call_deferred()


# ---------------------------------------------------------------- the run

func _run() -> void:
	await _wait_scene("Boot")
	# Disable the timer in this run so only the tap can dismiss the card.
	get_tree().current_scene.get_node("StudioSplash/DisplayTimer").stop()
	await _shot("studio_splash")
	await _click("Skip splash")
	_check(_find("Skip splash") == null, "STUDIO SPLASH PASS (Skip splash dismisses the publisher card)")
	await _wait_scene("Intro")
	var intro_ms := Time.get_ticks_msec()
	await _frames(10)
	_shot("intro")
	# Nov 26 (8.5 pass): the cold open is the game's own story, ending on the first goal.
	var intro: Node = get_tree().current_scene
	var cards: Array = intro.CARDS
	_check(cards.size() == 4 and str(cards[0][0]).begins_with("You were born") and "VESPER" in str(cards[-1][0])
		and str(intro.text.text) == str(cards[0][0]), "COLD OPEN PASS (%d cards, ends on the goal: Brother Vesper)" % cards.size())
	intro.i = cards.size() - 1
	intro._show()
	await _frames(3)
	_shot("intro_goal")
	var skip_ms := Time.get_ticks_msec()
	await _click("SKIP")
	await _wait_scene("Title")
	# Game start -> intro on screen, plus SKIP -> title. Driver start-up (10 s of ALSA/llvmpipe on a CI
	# box, not a phone) and the bot's own frames and screenshot don't count.
	var boot_ms := (intro_ms - _start_ms) + (Time.get_ticks_msec() - skip_ms)
	_check(boot_ms < 10000, "BOOT PASS (title ready %.1f s after game start)" % (boot_ms / 1000.0))
	# Quality tier: picked on first launch and saved; LOW really lowers; then HIGH for the checks below.
	var Q = preload("res://scripts/quality.gd")
	var st: Node = get_node("/root/Settings")
	var picked: int = st.get_value("tier")
	Q.apply(get_tree(), 0)
	var low_ok: bool = st.get_value("low_graphics") and is_equal_approx(get_tree().root.scaling_3d_scale, 0.7)
	Q.apply(get_tree(), 2)
	var high_ok: bool = not st.get_value("low_graphics") and is_equal_approx(get_tree().root.scaling_3d_scale, 1.0)
	_check(picked >= 0 and Q.last_ms > 0.0 and low_ok and high_ok,
		"TIER PASS (first launch picked %s, test frame %.1f ms; LOW and HIGH apply)" % [Q.NAMES[maxi(picked, 0)], Q.last_ms])
	await _frames(10)
	_shot("title")
	_check(_find("CONTINUE") == null, "TITLE PASS (no save yet)")
	var title_scene := get_tree().current_scene
	_check(title_scene.get_node_or_null("KeyArt") != null and (title_scene.get_node("KeyArt") as TextureRect).texture != null
		and not _has_label("dev"), "TITLE ART PASS (Brother Vesper key art behind the title, no dev label)")
	await _click("SETTINGS")
	await _click("CREDITS")
	_check(_has_label("Published by 3 Eyed Fox Studios"), "PUBLISHER CREDITS PASS")
	_check(_has_label(preload("res://scripts/settings_sheet.gd").FOX_CREDIT), "FOX CREDITS PASS (the CC-BY fox credit is on the CREDITS sheet)")
	await _click("DONE")
	await _click("DONE")
	# Verify the approved title and the wide canvas (Dec 22 2026; it was 720x1280).
	var vp_w: int = ProjectSettings.get_setting("display/window/size/viewport_width")
	var vp_h: int = ProjectSettings.get_setting("display/window/size/viewport_height")
	var name_pic := get_tree().root.find_child("Name", true, false) as TextureRect      # drawn letters since Dec 30 2026
	_check(name_pic != null and name_pic.is_visible_in_tree() and name_pic.texture.resource_path.ends_with("/title.png")
			and vp_w == 1280 and vp_h == 720,
		"HUNTER PASS (title shows THE DEVIL YOU OWE in its own lettering, base canvas %dx%d)" % [vp_w, vp_h])
	await _damaged_profile_check(title_scene)
	await _first_frame_check()
	await _click("NEW GAME")
	# Why (Nov 24 review): Game loads in the background with the title still current; that counts as play.
	var upd: Node = get_node("/root/Updater")
	var mid_load: bool = not get_node("/root/Loader").busy() or upd._in_play()
	await _wait_scene("Game")
	var game := get_tree().current_scene
	# Why (Nov 23 review): the open-app update poll must never cover live play.
	var mine: int = upd.my_code
	upd.my_code = 4
	upd._on_version(HTTPRequest.RESULT_SUCCESS, 200, PackedStringArray(), '{"code": 5}'.to_utf8_buffer())
	var quiet: bool = upd._in_play() and upd.box == null
	# Close the offer the way Android back does (free the sheet): the build must stay put off.
	upd.new_code = 5
	upd._offer()
	var opened: bool = upd.box != null
	upd.UI.close_sheet(upd.box)
	await get_tree().process_frame
	var held: bool = opened and upd.box == null and upd.dismissed == 5 \
		and not upd.should_offer(5, 4, upd.dismissed) and upd.should_offer(6, 4, upd.dismissed)
	# A sheet already up when Game enters is withdrawn, without counting as LATER.
	upd.dismissed = 0
	upd._offer()
	upd._on_scene_changed()
	await get_tree().process_frame
	var withdrawn: bool = upd.box == null and upd.dismissed == 0
	upd.my_code = mine
	upd.new_code = 0
	upd.dismissed = 0
	_check(quiet and held and mid_load and withdrawn, "UPDATER QUIET PASS (no sheet mid-load or mid-play; one already up leaves when Game enters; back on the offer holds that build)")
	var ld: Node = get_node("/root/Loader")
	_check(ld.loads >= 2 and not ld.busy(), "LOAD PASS (%d scenes loaded in the background, %d frames drawn meanwhile)" % [ld.loads, ld.frames_while_loading])

	# Play (Hunter M1): fight the dummy in the arena with real stick drags and pad gestures.
	var start_score: int = game.score
	var bat: Node = get_node("/root/Battery")
	var playing_full: bool = bat.state == "play" and Engine.max_fps == 60
	await _arena_checks(game)
	_check(game.score > start_score, "PLAY PASS (%d knockout, now round %d)" % [game.score, game.level])

	# Checkpoint: every knockout autosaves the round.
	var saved: Dictionary = get_node("/root/Save").read()
	var saved_level: int = int(saved.get("level", 0))
	_check(saved_level == game.level and saved_level >= 2, "AUTOSAVE PASS (round %d saved)" % saved_level)

	# Phone interruption: the app loses focus -> pause + save.
	get_tree().root.propagate_notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	await _frames(10)
	_check(game.paused and _find("RESUME") != null, "INTERRUPT PASS (paused on focus loss)")
	var bg_low: bool = bat.state == "background" and Engine.max_fps == 5
	get_tree().root.propagate_notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	await _frames(3)
	_check(playing_full and bg_low and bat.state == "saver" and Engine.max_fps == 30,
		"BATTERY PASS (play 60 fps, background 5 fps, paused 30 fps)")
	bat.idle_secs = INF                         # the bot plays without input events: don't treat it as idle
	_shot("pause")

	# Settings from the pause menu: bigger text, colorblind, left-handed.
	await _click("SETTINGS")
	await _frames(10)
	_shot("settings")
	await _wide_checks()
	var before := get_tree().root.find_child("text_size", true, false) as Control
	(get_tree().root.find_child("List", true, false) as ScrollContainer).ensure_control_visible(before)
	await _frames(3)
	var row_y := before.global_position.y
	await _click("TEXT SIZE")
	await _frames(8)
	var row := get_tree().root.find_child("text_size", true, false) as Control
	var kept := get_tree().root.find_child("List", true, false) as ScrollContainer
	_check(absf(row.global_position.y - row_y) < 40.0 and kept.get_global_rect().grow(1).encloses(row.get_global_rect()),
		"PLACE PASS (bigger text rebuilt the settings; the row you tapped moved %d and is still there to tap)" % (row.global_position.y - row_y))
	await _click("COLORBLIND")
	await _click("LEFT-HANDED")
	await _frames(10)
	_shot("settings_changed")
	var s: Node = get_node("/root/Settings")
	_check(s.get_value("colorblind") and s.get_value("left_handed") and int(s.get_value("text_size")) == 2,
		"SETTINGS PASS (saved)")
	await _click("DONE")
	await _frames(5)

	# Quit to title, CONTINUE, back where we were.
	await _click("QUIT TO TITLE")
	await _wait_scene("Title")
	await _frames(10)
	_shot("title_continue")
	await _click("CONTINUE")
	await _wait_scene("Game")
	game = get_tree().current_scene
	_check(game.level == saved_level, "RESUME PASS (continued at round %d)" % game.level)
	await _frames(10)
	_shot("game_lefthanded")

	# Android back = pause, back again = resume.
	get_tree().root.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await _frames(5)
	_check(game.paused, "BACK PASS (back button pauses)")
	await _click("RESUME")
	await _frames(5)

	# Stand next to a fast, hard-hitting dummy (TUNE values) until the hero drops: GAME OVER.
	var ar: Node = game.arena
	ar.reset_dummy()
	ar.enemy_attack_every = 0.3
	ar.enemy_telegraph = 0.5
	ar.enemy_damage = 40.0
	_place(ar.hero, ar.dummy.global_position + Vector3(0, 0.05, 1.0), PI)
	Engine.time_scale = 4.0
	var go_until := Time.get_ticks_msec() + 30000
	while not game.over and Time.get_ticks_msec() < go_until:
		if not ar.hero.dead:
			_place(ar.hero, ar.dummy.global_position + Vector3(0, 0.05, 1.0), PI)
		await _frames(5)
	Engine.time_scale = 1.0
	await _frames(10)
	_shot("gameover")
	_check(game.over and _find("TRY AGAIN") != null and not get_node("/root/Save").exists(),
		"GAMEOVER PASS (game over screen, save cleared)")
	await _click("TITLE")
	await _wait_scene("Title")
	await _frames(5)
	_check(_find("CONTINUE") == null, "FLOW PASS (back at title, no stale CONTINUE)")

	await _sheet_touch_checks()

	# Bug report sheet carries the build line.
	await _click("REPORT A BUG")
	await _frames(10)
	_shot("bug_report")
	var txt: String = preload("res://scripts/bug_report.gd").report_text("test", get_tree())
	_check("build:" in txt and "device:" in txt, "BUGREPORT PASS")
	await _click("CLOSE")

	# Debug menu (dev builds): 5 taps on the version number.
	for i in 5:
		await _click_node(get_tree().current_scene.find_child("Version", true, false))
	await _frames(10)
	_check(_find("GOD MODE") != null, "DEBUG PASS (dev menu opens)")
	_shot("debug_menu")

	# 3D character standard (docs/MOVEMENT_3D.md): full range of movement, every system proven.
	await _click("3D CHARACTER TEST")
	await _wait_scene("CharacterTest")
	await _frames(20)
	var coach_was: bool = get_tree().current_scene.has_node("UI/Root/Coach_move")
	await _movement_checks(get_tree().current_scene)
	await _standards_checks(get_tree().current_scene, coach_was)
	await _tune_checks(get_tree().current_scene)
	if clip != "":
		await _record_clip(get_tree().current_scene)
	await _pews_checks()
	await _casino_checks()
	await _realm_checks()

	if not failed:
		print("AUTOPLAY PASS")
	get_tree().quit(1 if failed else 0)


# ---------------------------------------------------------------- Hunter M2: The Pews vertical slice

func _pews_checks() -> void:
	training_arena = false
	await _click("BACK")
	await _wait_scene("Title")
	await _click("NEW GAME")
	await _wait_scene("Game")
	var game := get_tree().current_scene
	var arena = game.arena
	var in_pews: bool = arena.has_method("restore_state")
	_check(in_pews, "PEWS SCENE PASS (NEW GAME opens The Pews)")
	if not in_pews:
		return
	await _frames(25)
	arena.rig.cam.make_current()
	_check(arena.dummy.name == "Vesper" and arena.get_node_or_null("PaintedRoom/Altar") != null
		and arena._foes.size() == 2, "PEWS MAP PASS (church altar, Vesper, Zealot and Choir)")
	# Nov 26 (8.5 pass): the first stretch is safe and the first prompt is up.
	_check(not arena._foes[0].aggro and not arena._foes[1].aggro and arena._foes[0].actor.move_input == Vector2.ZERO
		and arena.hp == arena.max_hp, "SAFE START PASS (no minion jumps you at the spawn)")
	_check(game.get_node_or_null("Coach_hunt_move") != null and game.get_node_or_null("FirstHunt") != null
		and str(arena.status_text()).begins_with("GOAL: HUNT VESPER"),
		"GUIDED HUNT PASS (first prompt %s; HUD goal %s)" % [game.get_node("Coach_hunt_move").text if game.has_node("Coach_hunt_move") else "-", arena.status_text()])
	_check(arena._foes[0].bar.visible and arena._boss_bar.visible, "HP BAR PASS (bars over the minions and Vesper)")
	await _shot("pews_first_prompt")
	var pick_r: Rect2 = game.pick_btn.get_global_rect()
	var pad_r: Rect2 = game.pad.get_global_rect()
	var ring: Vector2 = pad_r.position + game.pad.home()
	_check(not pick_r.grow(80).has_point(ring) and not pick_r.has_point(pad_r.get_center()),
		"PAD CLEAR PASS (the context button sits clear of the attack ring)")
	_place(arena.hero, Vector3(0, 0.05, -2.3), PI)
	arena.rig.snap()
	await _physics(3)
	_check(not arena._occult_halo.is_visible_in_tree(),
		"PEWS EXPLORATION ART PASS (Vesper's occult halo is off during exploration)")
	await _shot("pews_map")

	var stick_point: Vector2 = game.stick.get_global_rect().get_center()
	# Nov 26 free-flow pass: SNEAK is a button (tilting the stick lightly was too hard).
	await _click("SNEAK")
	await _frames(3)
	_check(arena.hero.crouching and arena.sneak and _find("SNEAK: ON") != null, "PEWS SNEAK PASS (the SNEAK button crouches you, no stick needed)")
	await _click("SNEAK")
	await _frames(3)
	_check(not arena.hero.crouching and _find("SNEAK: ON") == null, "PEWS WALK PASS (SNEAK again stands you up)")
	# Demon Sight: a real tap; every enemy gets a marker drawn over walls.
	await _click("SIGHT")
	await _frames(3)
	var marks := 0
	for t in arena._sight_targets():
		var mk: Node3D = t.get_node_or_null("SightMark")
		if mk != null and mk.visible:
			marks += 1
	_check(arena.demon_sight and marks == 3 and game.sight_tint.visible,
		"DEMON SIGHT PASS (SIGHT marks %d of 3 enemies through the walls)" % marks)
	_check(arena.fox.eye_glow() >= float(arena.fox.cfg().eye_sight_glow) - 0.01 and arena.fox.eye.scale.y > 1.0,
		"FOX SIGHT PASS (Demon Sight opens the fox's third eye, glow %.1f)" % arena.fox.eye_glow())
	var fox_d: float = 99.0
	for i in 150:
		fox_d = arena.fox.global_position.distance_to(arena.hero.global_position)
		if fox_d <= arena.fox.follow_distance() + 1.5:
			break
		await _frames(1)
	_check(fox_d <= arena.fox.follow_distance() + 1.5 and not Array(arena._targets()).any(func(target): return target == arena.fox),
		"FOX FOLLOW PASS (the fox is at Cain's heels, %.1f m, and is never a target)" % fox_d)
	await _shot("pews_demon_sight")
	await _click("SIGHT")
	await _frames(2)
	_check(arena.fox.eye_glow() < float(arena.fox.cfg().eye_sight_glow), "FOX EYE CLOSE PASS (SIGHT off: the third eye dims)")
	# Silent kill: sneak (real button) up behind the unaware Zealot and drop it; nobody else turns.
	await _click("SNEAK")
	var zealot: Dictionary = arena._foes[0]
	# Staging: the camera shot at (0, -2.3) above stood within 3.2 m of both minions and woke them.
	# Put them back to sleep at their spawns, so this measures sneaking, not that shot.
	for i in arena._foes.size():
		arena._foes[i].aggro = false
		arena._foes[i].attack_cd = 9.0
		arena._foes[i].actor.move_input = Vector2.ZERO
	_place(zealot.actor, arena._v3(arena.rules.config.minions.zealot_spawn) + Vector3(0, 0.05, 0), 0.0)
	_place(arena._foes[1].actor, arena._v3(arena.rules.config.minions.choir_spawn) + Vector3(0, 0.05, 0), 0.0)
	# Staged next to it from a few sides (a pew may sit on one), then a real tap on the button.
	var near_ok := false
	var diag := ""
	for off: Vector3 in [Vector3(1.3, 0.05, 0), Vector3(-1.3, 0.05, 0), Vector3(0, 0.05, 1.3), Vector3(0, 0.05, -1.3)]:
		_place(arena.hero, zealot.actor.global_position + off, PI)
		arena.rig.snap()
		await _physics(3)
		await _frames(2)
		near_ok = arena._foes[0].aggro != true and _find("SILENT KILL") != null
		diag = "crouch %s, %.1f m, aggro %s, context %s" % [arena.hero.crouching, arena._flat_dist(zealot.actor),
			arena._foes[0].aggro, arena.context_label()]
		if near_ok:
			break
	if near_ok:
		await _click("SILENT KILL")
	await _frames(3)
	_check(near_ok and arena._foes[0].dead and arena.silent_kills == 1 and not arena._foes[1].aggro and not arena.encounter_started,
		"SILENT KILL PASS (sneaked in unseen, dropped the Zealot, the Choir and Vesper never turned; %s)" % diag)
	# He's in Cain's hands on the way down, not falling by himself a metre away (Jan 1, 2027).
	var had_him: bool = zealot.actor.held != null
	var on_him := INF
	for i in 240:
		if zealot.actor.held == null:
			break
		if float(zealot.actor.held.t) > 0.35 and float(zealot.actor.held.t) < 1.2:
			on_him = minf(on_him, arena.hero.bone_at("hand_l").distance_to(zealot.actor.bone_at("Head")))
		await get_tree().process_frame
	_check(had_him and on_him < 0.35 and zealot.actor.held == null,
		"GRAB PASS (Cain's hand came within %.2f m of the middle of his head, and he was let go of on the floor)" % on_him)
	await _shot("pews_silent_kill")
	await _click("SNEAK")
	var tuning: Node = get_tree().get_first_node_in_group("tunable")
	for candidate in get_tree().get_nodes_in_group("tunable"):
		if candidate.get_parent() == arena and candidate.get("sermon_damage") != null:
			tuning = candidate
			break
	var sermon_damage: float = float(arena.rules.config.boss.moves.sermon.damage)
	tuning.set("sermon_damage", sermon_damage + 1.0)
	_check(arena.rules.config.boss.moves.sermon.damage == sermon_damage + 1.0,
		"PEWS TUNE PASS (changes to the sermon slider reach the active rules)")
	tuning.set("sermon_damage", sermon_damage)

	_place(arena.hero, arena.dummy.global_position + Vector3(0, 0.05, 3.7), PI)
	await _physics(3)
	# Real stalking (M2 review: this used to preset study to 99%). Sneak behind Vesper by wiggling a
	# light stick, first from 3.7 m (full study, too far to AMBUSH), then step in to 2.6 m.
	# Staging: the hero is put back on the 3.7 m spot between wiggles; the crouch and the study
	# come from the real stick input.
	var hide_at: Vector3 = arena.hero.position
	await _click("SNEAK")                 # free-flow: the crouch comes from the button now
	var stalk_by := Time.get_ticks_msec() + 12000
	var wiggle := 1.0
	_mouse(stick_point, true)
	_draw(false)
	while arena.rules.studied < 100.0 and Time.get_ticks_msec() < stalk_by:
		wiggle = -wiggle
		_mouse(stick_point + Vector2(22.0 * wiggle, 0), null)
		await _secs(0.22)
		_place(arena.hero, hide_at, PI)
	_draw(true)
	_mouse(stick_point, false)
	await _frames(3)
	var far: float = arena.rules.distance
	_check(arena.rules.studied == 100.0 and far > float(arena.rules.config.stalking.ambush_range) and _find("AMBUSH") == null,
		"PEWS AMBUSH RANGE PASS (study filled by sneaking; at %.1f m AMBUSH stays hidden)" % far)
	_place(arena.hero, arena.dummy.global_position + Vector3(0, 0.05, 2.6), PI)
	var near_by := Time.get_ticks_msec() + 2500
	_draw(false)
	while _find("AMBUSH") == null and Time.get_ticks_msec() < near_by:
		await get_tree().process_frame
	_draw(true)
	_check(arena.rules.studied == 100.0 and _find("AMBUSH") != null,
		"PEWS STALK PASS (study %.1f%% from real sneaking, context %s at %.1f m)" % [arena.rules.studied, arena.context_label(), arena.rules.distance])
	await _click("AMBUSH")
	await _tide_speech(arena)
	_check(arena.encounter_started and arena._ambush_free_special,
		"PEWS AMBUSH PASS (Vesper staggered, first special free)")

	# Stage the normal camera close enough to read the altar and the encounter together.
	_place(arena.hero, Vector3(0, 0.05, -4.65), PI)
	arena.rig.snap()
	await _physics(3)
	await _shot("pews_combat")
	arena._boss_cd = 0.0
	await _frames(2)
	_check(arena._boss_move == "sermon" and arena._warn.visible and arena._occult_halo.is_visible_in_tree(),
		"PEWS OCCULT PASS (the sermon telegraph shows Vesper's halo and warning symbol)")
	await _shot("pews_occult")
	var budget: Dictionary = preload("res://scripts/character_test.gd").BUDGET
	var draws := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var triangles := int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	_check(draws > 0 and draws <= budget.draw_calls and triangles > 0 and triangles <= budget.primitives,
		"PEWS RENDER BUDGET PASS (%d draw calls, %d triangles during the sermon)" % [draws, triangles])
	var sermon_by := Time.get_ticks_msec() + 4000
	_draw(false)
	while arena._boss_telegraph > 0.0 and Time.get_ticks_msec() < sermon_by:
		await get_tree().process_frame
	_draw(true)
	_check(arena._boss_telegraph <= 0.0 and not arena._occult_halo.is_visible_in_tree(),
		"PEWS OCCULT CLEAR PASS (Vesper's halo goes dark after the sermon)")
	await _shot("pews_after_sermon")

	# Keep the encounter deterministic while using stock damage and the real attack pad.
	var debug := get_node("/root/DebugMenu")
	debug.god_mode = true
	arena._boss_cd = 999.0
	await _fight_vesper_phase(game, 1)
	_check(arena.rules.boss_phase == 2 and not arena.boss_defeated,
		"PEWS PHASE PASS (pad attacks break phase one)")
	await _shot("pews_boss")
	await _fight_vesper_phase(game, 2)
	debug.god_mode = false
	_check(arena.boss_defeated and arena.rules.boss_defeated,
		"PEWS BOSS PASS (pad attacks defeat phase two)")
	_place(arena.hero, arena.get_node("CollectionPlate").position + Vector3.UP * 0.05, PI)
	arena.rig.snap()
	await _frames(3)
	await _click("COLLECT PLATE")
	_place(arena.hero, arena.get_node("stained_glass").position + Vector3.UP * 0.05, PI)
	arena.rig.snap()
	await _frames(3)
	await _hold("HOLD: SCAVENGE")
	_check(arena.rules.cash > 0 and arena.rules.heat > 0 and arena.rules.inventory.has("stained_glass"),
		"PEWS SCAVENGE PASS (field buttons collect the plate and realm loot)")
	await _frames(2)
	await _click("FINISH")
	get_tree().root.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await _frames(2)
	_check(_find("CLEAN") == null and not game.paused, "PEWS BACK PASS (Back dismisses the finisher sheet)")
	await _click("FINISH")
	await _click("CLEAN")
	_check(arena.rules.trophies.has("vesper") and arena.rules.corruption == 5,
		"PEWS FINISH PASS (CLEAN choice awards intact trophy and +5 corruption)")
	await _watch_kill(game, "CLEAN")
	await _click("EAT")
	_check(arena.rules.eaten and arena.portal_ready and _has_label("BROTHER VESPER LYLE"),
		"PEWS EAT PASS (EAT opens the voice sheet)")
	_check(arena.hero_body.form == "human", "PEWS SHEET PASS (the moment waits for the voice sheet to close)")
	await _click("CLOSE")
	var from := Time.get_ticks_msec()
	while arena.hero_body.form != "demon" and Time.get_ticks_msec() - from < 60000:
		await get_tree().process_frame
	_check(arena.hero_body.form == "demon", "PEWS DEMON PASS (eating Vesper: he doubles over, horns, then the demon)")
	_shot("pews_demon")
	# CONTINUE mid-hunt keeps the boss, the loot and where the hero stood (M2 review: the door).
	var stood: Vector3 = arena.hero.position
	await _click("PAUSE")
	await _click("QUIT TO TITLE")
	await _wait_scene("Title")
	await _click("CONTINUE")
	await _wait_scene("Game")
	game = get_tree().current_scene
	arena = game.arena
	_check(arena.rules.boss_phase == 2 and arena.rules.boss_defeated
		and arena.rules.eaten and arena.rules.inventory.has("stained_glass")
		and arena.hero.position.distance_to(stood) < 0.5,
		"PEWS CONTINUE PASS (boss, voice, loot and the hero's spot survive the checkpoint)")
	await _click("RETURN HOME")
	await _wait_scene("Game")
	await _lair_checks()
	await _pews_danger_checks()
	await _brutal_and_raid_checks()
	await _furfur_checks()


## Cain's first words (Dec 31 2026): he says his piece before the fight opens. Real taps turn the pages.
func _tide_speech(arena) -> void:
	var opened: bool = arena.in_speech() and not arena.encounter_started
	var shots: int = arena.speech.stage.shots.size() if opened else 0
	var heard := []
	await _secs(0.7)
	var by := Time.get_ticks_msec() + 40000
	while arena.in_speech() and Time.get_ticks_msec() < by:
		var n: int = arena.speech.stage.i
		if arena.speech.words.text != "" and not heard.has(arena.speech.words.text):
			heard.append(arena.speech.words.text)
			if n in [2, 6]:
				await _shot("tide_speech_%d" % (n + 1))
		var mid := get_viewport().get_visible_rect().size / 2.0
		_mouse(mid, true)
		_mouse(mid, false)
		await _frames(2)
	_check(opened and shots == 8 and heard.size() == 10 and heard[-1] == "Okay." and get_node("/root/Profile").data.said.has("tide")
		and arena.hero.visible and arena.rig.cam.current, "TIDE SPEECH PASS (%d lines before the fight opens, a tap a line, then the ambush)" % heard.size())


## The parts of The Pews that hurt, with God mode OFF and Vesper's own timers doing the work.
## Why (Nov 23 fresh-eyes review of PR #20): the fight above runs in God mode with Vesper's
## cooldown parked, so a script error in Flock, Laying of Hands, the Choir buff, the "spotted" path
## or GAME OVER inside the church would still have printed AUTOPLAY PASS. Staging here only places
## actors and zeroes cooldowns; every hit goes through the real telegraph, range and damage code.
func _pews_danger_checks() -> void:
	await _click("PAUSE")
	await _click("QUIT TO TITLE")
	await _wait_scene("Title")
	await _click("NEW GAME")
	await _wait_scene("Game")
	var game := get_tree().current_scene
	var arena = game.arena
	await _frames(25)
	arena.rig.cam.make_current()
	get_node("/root/DebugMenu").god_mode = false
	# M3: NEW GAME is a new hunt, not a new hunter. The profile and the HUD line come along.
	var prof: Dictionary = get_node("/root/Profile").data
	_check(not arena.rules.boss_defeated and int(prof.cash) >= 10 and prof.trophies.has("vesper")
		and prof.voices.has("vesper") and game.profile_label.text.begins_with("$%d" % int(prof.cash))
		and arena.max_hp == 100 + int(GameData.load_json("trophies").trophies.vesper.defence.max_hp),
		"PROFILE PASS (NEW GAME keeps $%d, the trophy, the voice and the perk; HUD: %s)" % [int(prof.cash), game.profile_label.text])
	var cfg: Dictionary = arena.rules.config
	var zealot: Dictionary
	var choir: Dictionary
	for foe in arena._foes:
		if foe.kind == "Zealot":
			zealot = foe
		else:
			choir = foe
	# Park the minions out of chase range so each boss power is measured alone.
	_place(zealot.actor, Vector3(-2.0, 0.05, 40.0), 0.0)
	_place(choir.actor, Vector3(2.0, 0.05, 40.0), 0.0)
	var boss_at: Vector3 = arena.dummy.global_position

	# Walk into Vesper's view cone (he faces the altar): no ambush, the fight starts on his terms.
	_place(arena.hero, boss_at + Vector3(0, 0.05, -1.9), 0.0)
	var by := Time.get_ticks_msec() + 2000
	_draw(false)
	while not arena.encounter_started and Time.get_ticks_msec() < by:
		await get_tree().physics_frame
	_draw(true)
	_check(arena.spotted and arena.encounter_started and not arena.rules.ambush_started
		and not arena._ambush_free_special, "PEWS SPOTTED PASS (walking into Vesper's view starts the fight with no ambush bonus)")

	# Sermon: stand inside its radius and take the hit.
	_place(arena.hero, boss_at + Vector3(0, 0.05, 2.0), PI)
	var hp0: int = arena.hp
	arena._boss_cd = 0.0
	by = Time.get_ticks_msec() + 4000
	_draw(false)
	while arena.hp == hp0 and Time.get_ticks_msec() < by:
		await get_tree().physics_frame
	_draw(true)
	_check(hp0 - arena.hp == int(cfg.boss.moves.sermon.damage),
		"PEWS SERMON PASS (the sermon cost %d HP inside its radius)" % (hp0 - arena.hp))

	# Flock: the shadows appear and a tick lands on a hero who stays close.
	# The sermon's knockback is still carrying the hero: let it finish, then step back in, and
	# again as the shadows appear (a player who holds their ground).
	await _physics(60)
	boss_at = arena.dummy.global_position       # Vesper walks between powers now (M2 review)
	_place(arena.hero, boss_at + Vector3(0, 0.05, 1.6), PI)
	hp0 = arena.hp
	arena._boss_cd = 0.0
	var saw_shadows := false
	by = Time.get_ticks_msec() + 5000
	_draw(false)
	while arena.flock_ticks == 0 and Time.get_ticks_msec() < by:
		if not saw_shadows and arena._flock_node != null and arena._flock_node.get_child_count() == 3:
			saw_shadows = true
			_place(arena.hero, arena._flock_node.global_position + Vector3(0, 0.05, 1.6), PI)
		await get_tree().physics_frame
	_draw(true)
	_check(saw_shadows and arena.flock_ticks >= 1 and hp0 - arena.hp == int(cfg.boss.moves.flock.damage),
		"PEWS FLOCK PASS (three shadows, a tick cost %d HP)" % (hp0 - arena.hp))
	_place(arena.hero, boss_at + Vector3(0, 0.05, 9.0), PI)     # out of the Flock before the next check

	# Laying of Hands: wound Vesper, then his own heal tops him back up, HUD value in sync.
	arena.rules.boss_hp -= 30.0
	arena.dummy_hp = arena.rules.boss_hp
	var boss0: float = arena.rules.boss_hp
	arena._boss_cd = 0.0
	var heal_tell := false
	by = Time.get_ticks_msec() + 5000
	_draw(false)
	while arena.hands_healed == 0.0 and Time.get_ticks_msec() < by:
		if arena._boss_move == "laying_of_hands" and arena._warn.visible and arena._warn.text.contains("HEALING"):
			if not heal_tell:
				heal_tell = true
				await _shot("pews_heal_tell")
		await get_tree().physics_frame
	_draw(true)
	_check(heal_tell, "HEAL TELL PASS (Vesper shows + HEALING before Laying of Hands)")
	_check(arena.hands_healed == float(cfg.boss.moves.laying_of_hands.heal)
		and arena.rules.boss_hp == boss0 + arena.hands_healed and arena.dummy_hp == arena.rules.boss_hp,
		"PEWS HANDS PASS (Vesper healed %d, to %d HP)" % [int(arena.hands_healed), int(arena.rules.boss_hp)])
	arena._boss_cd = 999.0

	# A Zealot with the Choir in buff range (but out of its own chase range) hits harder.
	by = Time.get_ticks_msec() + 5000
	_draw(false)
	while arena._flock_time > 0.0 and Time.get_ticks_msec() < by:
		await get_tree().physics_frame
	_draw(true)
	var spot := Vector3(0, 0.05, 2.0)
	_place(arena.hero, spot, 0.0)
	_place(zealot.actor, spot + Vector3(0, 0, 1.5), PI)
	_place(choir.actor, spot + Vector3(5.2, 0, 1.5), PI)
	zealot.attack_cd = 0.0
	hp0 = arena.hp
	arena.last_minion_hit = 0
	by = Time.get_ticks_msec() + 4000
	_draw(false)
	while arena.last_minion_hit == 0 and Time.get_ticks_msec() < by:
		await get_tree().physics_frame
	_draw(true)
	var boosted := int(cfg.minions.zealot_damage) + int(cfg.minions.choir_bonus_damage)
	_check(arena.last_minion_hit == boosted and hp0 - arena.hp == boosted,
		"PEWS CHOIR BUFF PASS (Zealot hit for %d with the Choir singing)" % arena.last_minion_hit)

	# Dying in the church: GAME OVER, and the run's save is gone.
	arena.hp = 1
	by = Time.get_ticks_msec() + 12000
	_draw(false)
	while not game.over and Time.get_ticks_msec() < by:
		if not arena.hero.dead:
			_place(arena.hero, zealot.actor.global_position + Vector3(0, 0, -1.5), 0.0)
			if zealot.windup <= 0.0:
				zealot.attack_cd = minf(zealot.attack_cd, 0.0)
		await _frames(5)
	_draw(true)
	await _frames(10)
	await _shot("pews_gameover")
	_check(game.over and _find("TRY AGAIN") != null and not get_node("/root/Save").exists(),
		"PEWS GAMEOVER PASS (the minions can kill; game over screen, save cleared)")
	await _click("TITLE")
	await _wait_scene("Title")


# ---------------------------------------------------------------- Hunter M3: the lair

## Stand the hero by a lair station (on the aisle side of it) and let the context button find it.
func _at_station(arena: Node, id: String) -> void:
	var at: Vector3 = GameData.vec3(arena.cfg.layout.stations[id])
	var off := Vector3(0, 0, 1.1) if id == "map_room" else Vector3(-signf(at.x) * 1.1, 0, 0)
	_place(arena.hero, at + off + Vector3(0, 0.05, 0), PI)
	arena.rig.snap()
	await _physics(3)
	await _frames(3)


func _lair_checks() -> void:
	var game := get_tree().current_scene
	var arena = game.arena
	var prof: Dictionary = get_node("/root/Profile").data
	await _frames(20)
	arena.rig.cam.make_current()
	_check(game.where == "lair" and arena.name == "LairArena" and int(prof.nights) == 1 and int(prof.hunts) == 1,
		"LAIR PASS (RETURN HOME opens the lair; a night passed, heat now %d)" % int(prof.heat))
	# First, before the fox: the line is only up for three seconds, and a slow machine (a cloud
	# session draws in software) can spend all of them on the fox and one screenshot (Dec 23).
	_check(game.last_voice_kind == "lair" and game.get_node_or_null("VoiceBox") != null,
		"VOICE LINE PASS (Vesper speaks in the dialogue box on a lair visit)")
	game.get_node("VoiceBox")._left = 60.0     # hold it for the picture and the tap
	await _shot("lair_voice_box")
	# Which line he says is random. One that fills two rows would cover Cain, so it goes to the lowered spot, and down
	# there taps pass through to the stick and STRIKE on purpose (#58). Both are right; this used to fail on a long line.
	var lowered: bool = game.get_node("VoiceBox").low != Vector3.ZERO
	await _click_node(game.get_node("VoiceBox"))
	await _frames(3)
	var gone: bool = game.get_node_or_null("VoiceBox") == null
	_check(gone != lowered, "VOICE BOX TAP PASS (%s)" % ("lowered, it lets the tap through" if lowered else "a tap dismisses the line"))
	if not gone:
		game.get_node("VoiceBox").queue_free()
	# The fox waits at the lair door and runs to greet Cain (Nov 26).
	for i in 240:
		if arena.fox.greeted:
			break
		await _frames(1)
	_check(arena.fox.greeted and arena.fox.global_position.distance_to(arena.hero.global_position) < 2.0,
		"FOX GREET PASS (the fox runs from the lair door to greet Cain)")
	await _shot("lair_fox_greet")
	var Ex = preload("res://scripts/explainer.gd")
	var explained: Array = Ex.LINES.keys().filter(func(id): return Ex.seen(id))
	_check(explained.size() >= 2, "EXPLAINER PASS (first changes explained once: %s)" % [explained])
	_check(arena.band == 0 and arena.hero_body.form == "human", "CORRUPTION HOME PASS (corruption %d: look 1 of 3, Cain is himself)" % int(prof.corruption))
	# The whole room from above for the contact sheet.
	arena.rig.distance = 17.0
	_place(arena.hero, Vector3(0, 0.05, -1.5), PI)
	arena.rig.snap()
	await _physics(3)
	await _shot("lair_overview")
	arena.rig.distance = 7.5

	# Trophy wall: CLEAN hung Vesper's collar on the first (offence) slot. Move it to defence.
	await _at_station(arena, "trophy_wall")
	await _shot("lair_trophy_wall")
	await _click("TROPHY WALL")
	_check(prof.wall[0] == "vesper" and _find("OFFENCE\nVESPER") != null, "LAIR WALL PASS (the CLEAN trophy hangs on the wall)")
	await _click_node(get_tree().root.find_child("Slot2", true, false))
	await _click("VESPER'S COLLAR")
	await _secs(0.7)
	_check(prof.wall[2] == "vesper" and prof.wall[0] == "" and arena.max_hp == 115,
		"LAIR TROPHY PASS (moved to the defence row for free: max HP %d, wall %s)" % [arena.max_hp, prof.wall])
	await _click("CLOSE")

	# Workshop: the stained glass and the parts make a trap.
	await _at_station(arena, "workshop")
	await _click("WORKSHOP")
	await _shot("lair_workshop")
	var parts0 := int(prof.parts)
	await _click("CRAFT GLASS SPIKE TRAP")
	_check(int(prof.inventory.get("glass_trap", 0)) == 1 and int(prof.parts) == parts0 - 4 and not prof.inventory.has("stained_glass"),
		"LAIR CRAFT PASS (glass trap crafted: parts %d -> %d)" % [parts0, int(prof.parts)])
	await _click("CLOSE")

	# Set it on the first spot by the door.
	_place(arena.hero, GameData.vec3(arena.cfg.layout.trap_spots[0]) + Vector3(0, 0.05, 0.3), PI)
	await _physics(3)
	await _frames(3)
	await _click("SET TRAP")
	await _frames(3)
	_check(prof.traps[0] == "glass_trap" and not prof.inventory.has("glass_trap") and arena._trap_nodes[0].has_node("Spikes"),
		"LAIR TRAP SET PASS (glass spikes set by the door)")

	# Voices: Vesper took slot 1 (the UP swipe) when he was eaten. Move him to DOWN and back.
	await _at_station(arena, "voices")
	await _click("VOICES")
	await _secs(0.6)
	_check(arena.moves.specials.up.name == "SERMON", "LAIR VOICE EQUIP PASS (Vesper's SERMON is on the UP swipe)")
	await _click("SLOT 2")
	await _click("VESPER")
	await _secs(0.7)
	var moved: bool = arena.moves.specials.down.name == "SERMON" and arena.moves.specials.up.name != "SERMON"
	await _click("SLOT 1")
	await _click("VESPER")
	await _secs(0.7)
	_check(moved and arena.moves.specials.up.name == "SERMON", "LAIR VOICE SWAP PASS (slot 2 takes DOWN; back to UP)")
	await _shot("lair_voices")
	await _click("CLOSE")

	await _at_station(arena, "cold_room")
	await _click("COLD ROOM")
	_check(_has_label("CASH %d   PARTS %d   HEAT %d   CORRUPTION %d" % [int(prof.cash), int(prof.parts), int(prof.heat), int(prof.corruption)]),
		"LAIR COLD ROOM PASS (stores show the profile)")
	await _click("CLOSE")

	_check(arena.next_marker != null and arena.next_marker.visible and arena.idle()
		and arena.get_node_or_null("Marker_map_room") != null,
		"LAIR READ PASS (a lit ring at each station, NEXT HUNT over the map room)")
	await _at_station(arena, "map_room")
	await _shot("lair_map_room")
	await _click("MAP ROOM")
	_check(_find("HUNT THE PEWS") != null and _find("HUNT THE CELLAR CASINO") != null and _has_any_disabled("LOCKED: THE QUARRY") and _has_any_disabled("LOCKED: THE BALLROOM"),
		"LAIR MAP PASS (Vesper unlocks the Cellar Casino; later realms locked)")
	await _shot("lair_map_sheet")
	await _click("CLOSE")

	# Quit and CONTINUE: back in the lair with the trophy, the trap and the voice where they were.
	await _click("PAUSE")
	await _click("QUIT TO TITLE")
	await _wait_scene("Title")
	_check(_find("CONTINUE  (THE LAIR)") != null, "LAIR SAVE PASS (title offers CONTINUE (THE LAIR))")
	await _click("CONTINUE")
	await _wait_scene("Game")
	game = get_tree().current_scene
	arena = game.arena
	prof = get_node("/root/Profile").data
	await _frames(10)
	_check(game.where == "lair" and prof.wall[2] == "vesper" and prof.traps[0] == "glass_trap"
		and arena._trap_nodes[0].has_node("Spikes") and int(prof.nights) == 1,
		"LAIR CONTINUE PASS (trophy, trap and voice kept; no extra night on CONTINUE) %s %s %s %s %d" % [game.where, prof.wall, prof.traps, arena._trap_nodes[0].get_children().map(func(c): return c.name), int(prof.nights)])
	# Map room -> a fresh hunt, the profile intact.
	await _at_station(arena, "map_room")
	await _click("MAP ROOM")
	await _click("HUNT THE PEWS")
	await _wait_scene("Game")
	game = get_tree().current_scene
	_check(game.where == "pews" and not game.arena.rules.boss_defeated and game.arena.max_hp == 115,
		"LAIR HUNT PASS (the map room opens a fresh Pews hunt, perks on)")


## True when a visible button starting with `prefix` exists but is disabled (locked realms).
func _has_any_disabled(prefix: String) -> bool:
	for b in get_tree().root.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and b.disabled and b.text.begins_with(prefix):
			return true
	return false


## BRUTAL (M2 review: rule tests only), then heat over the line brings a LAIR RAID. God mode OFF:
## the raiders hit for real, the trap fires on its own, the hero clears both waves with pad taps.
func _brutal_and_raid_checks() -> void:
	await _click("NEW GAME")
	await _wait_scene("Game")
	var game := get_tree().current_scene
	var arena = game.arena
	var prof: Dictionary = get_node("/root/Profile").data
	await _frames(25)
	arena.rig.cam.make_current()
	get_node("/root/DebugMenu").god_mode = false
	for foe in arena._foes:
		_place(foe.actor, Vector3(foe.actor.position.x, 0.05, 40.0), 0.0)
	# Staging: Vesper on his last legs in phase 2, his powers parked; heat 64 so the plate (+8)
	# crosses the raid line. The kill, the plate and both choices are real taps.
	prof.heat = 64
	arena.rules.boss_phase = 2
	arena.rules.boss_hp = 6.0
	arena.dummy_hp = 6.0
	arena._boss_cd = 999.0
	_place(arena.hero, arena.dummy.global_position + Vector3(0, 0.05, -1.4), 0.0)
	var by := Time.get_ticks_msec() + 3000
	_draw(false)
	while not arena.encounter_started and Time.get_ticks_msec() < by:
		await get_tree().physics_frame
	_draw(true)
	await _fight_vesper_phase(game, 2)
	var corr0 := int(prof.corruption)
	_place(arena.hero, arena.get_node("CollectionPlate").position + Vector3.UP * 0.05, PI)
	await _frames(3)
	await _click("COLLECT PLATE")
	_place(arena.hero, arena.get_node("candle").position + Vector3.UP * 0.05, PI)
	await _frames(3)
	await _hold("HOLD: SCAVENGE")
	await _frames(2)
	await _click("FINISH")
	await _click("BRUTAL")
	_check(arena.boss_defeated and int(prof.voice_levels.get("vesper", 0)) == 1 and int(prof.corruption) == corr0 + 15
		and not arena.rules.trophies.has("vesper"),
		"PEWS BRUTAL PASS (no trophy, Vesper's voice +1 level, corruption +15)")
	await _watch_kill(game, "BRUTAL")
	await _click("EAT")
	await _click("CLOSE")
	_check(int(prof.heat) >= int(GameData.load_json("lair").heat.raid_at), "HEAT PASS (the plate pushed heat to %d)" % int(prof.heat))
	await _click("RETURN HOME")
	await _wait_scene("Game")
	game = get_tree().current_scene
	arena = game.arena
	prof = get_node("/root/Profile").data
	await _frames(10)
	arena.rig.cam.make_current()
	_check(bool(prof.raid_pending) and _find("FIGHT") != null, "LAIR RAID WARNING PASS (heat %d brought a raid home)" % int(prof.heat))
	_check(arena.band == 1 and arena.hero_body.form == "human",
		"CORRUPTION PASS (corruption %d: the lair turns STAINED, Cain stays himself)" % int(prof.corruption))
	var heat0 := int(prof.heat)
	await _click("FIGHT")
	await _frames(5)
	await _shot("lair_raid")
	var point := _pad_point(game)
	by = Time.get_ticks_msec() + 60000
	_draw(false)
	while arena.raid_active and not game.over and Time.get_ticks_msec() < by:
		var target: Node = arena._attack_target()
		if target == null:
			# Nobody in reach: walk to the nearest raider with the bot stick.
			var near: Node3D = null
			for foe in arena._foes:
				if not foe.dead and (near == null or arena.hero.global_position.distance_to(foe.actor.global_position) < arena.hero.global_position.distance_to(near.global_position)):
					near = foe.actor
			if near != null and arena.hero.global_position.distance_to(near.global_position) > 1.3:
				var to: Vector3 = near.global_position - arena.hero.global_position
				arena.bot_stick = Vector2(to.x, to.z).normalized()
			else:
				arena.bot_stick = Vector2.INF
			await _physics(3)
			continue
		arena.bot_stick = Vector2.INF
		_mouse(point, true)
		_mouse(point, false)
		await _secs(0.35)
	_draw(true)
	arena.bot_stick = Vector2.INF
	await _frames(5)
	_check(not arena.raid_active and int(prof.raids_won) == 1 and arena.traps_fired >= 1 and prof.traps[0] == ""
		and int(prof.heat) < heat0 and _find("CLOSE") != null and arena.hero_hits_taken > 0,
		"LAIR RAID PASS (%d waves cleared, %d trap fired, heat %d -> %d)" % [arena.raid_wave, arena.traps_fired, heat0, int(prof.heat)])
	await _shot("lair_raid_won")
	await _click("CLOSE")
	# HEAL: the candle from this hunt becomes a poultice; the raid's real damage gets healed.
	await _at_station(arena, "workshop")
	await _click("WORKSHOP")
	await _click("CRAFT WAX POULTICE")
	await _click("CLOSE")
	var hp_hurt: int = arena.hp
	await _frames(3)
	await _click("HEAL")
	_check(hp_hurt < arena.max_hp and arena.hp > hp_hurt and not prof.inventory.has("wax_poultice"),
		"HEAL PASS (crafted poultice: HP %d -> %d)" % [hp_hurt, arena.hp])
	# Another raid (staged arrival: heat over the line). Back on the warning can't dodge it, and the
	# map room is shut until it's fought. Then the hero falls: parts lost, no GAME OVER.
	prof.heat = 80
	prof.raid_pending = true
	await _at_station(arena, "map_room")
	await _click("MAP ROOM")
	_check(_has_any_disabled("HUNT THE PEWS"), "RAID LOCK PASS (no hunting while a raid is coming)")
	await _click("CLOSE")
	game._raid_warning()
	await _frames(3)
	get_tree().root.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await _frames(5)
	_check(arena.raid_active and _find("FIGHT") == null, "RAID BACK PASS (Back on the warning starts the raid, it can't dodge it)")
	# Quit mid-raid and CONTINUE: the same raid, same wave, no warning in between (Nov 24 port).
	var wave0: int = arena.raid_wave
	await _click("PAUSE")
	await _click("QUIT TO TITLE")
	await _wait_scene("Title")
	await _click("CONTINUE")
	await _wait_scene("Game")
	game = get_tree().current_scene
	arena = game.arena
	await _frames(10)
	arena.rig.cam.make_current()
	prof = get_node("/root/Profile").data
	_check(arena.raid_active and arena.raid_wave == wave0 and _find("FIGHT") == null and bool(prof.raid_pending),
		"RAID RESUME PASS (CONTINUE picks the raid up at wave %d, no warning)" % arena.raid_wave)
	var parts0 := int(prof.parts)
	var lost0 := int(prof.raids_lost)
	arena.hp = 1
	by = Time.get_ticks_msec() + 20000
	_draw(false)
	while int(prof.raids_lost) == lost0 and Time.get_ticks_msec() < by:
		var near: Node3D = null
		for foe in arena._foes:
			if not foe.dead:
				near = foe.actor
		if near != null and not arena.hero.dead:
			_place(arena.hero, near.global_position + Vector3(0, 0.05, -1.4), 0.0)
		await _frames(5)
	_draw(true)
	await _frames(10)
	_check(int(prof.raids_lost) == lost0 + 1 and int(prof.parts) < parts0 and not game.over
		and get_node("/root/Save").exists() and not arena.hero.dead and _find("CLOSE") != null,
		"LAIR RAID LOST PASS (the hero fell: parts %d -> %d, no GAME OVER, save kept)" % [parts0, int(prof.parts)])
	await _click("CLOSE")
	await _shot("lair_stained")
	# The third look, staged for the render only.
	prof.corruption = 80
	arena.refresh()
	await _frames(5)
	arena.rig.distance = 17.0
	_place(arena.hero, Vector3(0, 0.05, -1.5), PI)
	arena.rig.snap()
	await _physics(3)
	await _shot("lair_hollow")
	_check(arena.band == 2 and arena.place.get_node("Aptb").visible,
		"CORRUPTION LOOKS PASS (all three lair looks build: HOME, STAINED, HOLLOW)")
	arena.rig.distance = 7.5
	await _click("PAUSE")
	await _click("QUIT TO TITLE")
	await _wait_scene("Title")


# ---------------------------------------------------------------- Hunter M4: Furfur Kemp

## Drop any line in the dialogue box: it sits on top and can take a tap meant for a sheet.
func _hush(game: Node) -> void:
	var box := game.get_node_or_null("VoiceBox")
	if box != null:
		box.free()


## The lost hunt (DESIGN): die in the Pews, LIMP HOME, Furfur follows you in, you drop and get back
## up (God mode OFF, his real hits), beat him with pad taps, CHAIN HIM. Then the cage: TALK, a
## mercy for a contract clause, VENT after the real losses, and the new hit at the end of the string.
func _furfur_checks() -> void:
	await _click("NEW GAME")
	await _wait_scene("Game")
	var game := get_tree().current_scene
	var arena = game.arena
	var prof: Dictionary = get_node("/root/Profile").data
	await _frames(25)
	get_node("/root/DebugMenu").god_mode = false
	prof.heat = 0                      # staging: keep a raid out of this run
	var fails0 := int(prof.failures_unvented)
	_check(FurfurRules.stage(prof) == "none" and fails0 >= 1, "FURFUR NOT YET PASS (no Furfur before the lost hunt; %d real loss so far)" % fails0)
	# The hunt goes wrong: a blow Cain can't take (the church's own deaths are checked above).
	arena._damage_hero(arena.hp, arena.hero.global_position + Vector3(0, 0, 1))
	var by := Time.get_ticks_msec() + 5000
	while not game.over and Time.get_ticks_msec() < by:
		await get_tree().process_frame
	await _frames(3)
	_check(game.over and _find("LIMP HOME") != null and int(prof.failures_unvented) == fails0 + 1,
		"FURFUR LOST HUNT PASS (GAME OVER in the Pews offers LIMP HOME; real losses %d)" % int(prof.failures_unvented))
	await _shot("furfur_limp_home")
	await _click("LIMP HOME")
	await _wait_scene("Game")
	game = get_tree().current_scene
	arena = game.arena
	prof = get_node("/root/Profile").data
	await _frames(10)
	arena.rig.cam.make_current()
	_check(game.where == "lair" and FurfurRules.stage(prof) == "invading" and _find("FIGHT") != null
		and arena.hp < arena.max_hp, "FURFUR LIMP HOME PASS (home at %d/%d HP, and he followed the blood)" % [arena.hp, arena.max_hp])
	await _shot("furfur_intro")
	await _click("FIGHT")
	await _frames(5)
	_check(arena.invasion_active and not arena.furfur_foe().is_empty() and str(arena.status_text()).begins_with("FURFUR KEMP")
		and game.last_voice_kind == "furfur_invade", "FURFUR INVASION PASS (he's in the lair: %s)" % arena.status_text())
	# Win ugly: his real hits drop Cain, who gets back up; Furfur heals a little.
	arena.hp = 1
	var f: Dictionary = arena.furfur_foe()
	by = Time.get_ticks_msec() + 15000
	_draw(false)
	while arena.knockdowns == 0 and not game.over and Time.get_ticks_msec() < by:
		f = arena.furfur_foe()
		if not arena.hero.dead and arena.hero.global_position.distance_to(f.actor.global_position) > 1.6:
			_place(arena.hero, f.actor.global_position + Vector3(0, 0.05, -1.4), 0.0)
		await _frames(5)
	_draw(true)
	await _frames(5)
	await _shot("furfur_fight")
	_check(arena.knockdowns == 1 and not game.over and not arena.hero.dead and arena.hp > 1 and arena.invasion_active,
		"FURFUR WIN UGLY PASS (he dropped Cain; back up at %d HP, no GAME OVER)" % arena.hp)
	# Staging: his HP down to a few hits, so the bot's taps finish the fight in seconds.
	var i: int = arena._foes.find(arena.furfur_foe())
	arena._foes[i].hp = 24.0
	var beaten := [false]
	arena.furfur_beaten.connect(func(): beaten[0] = true)
	var point := _pad_point(game)
	by = Time.get_ticks_msec() + 40000
	_draw(false)
	while arena.invasion_active and not beaten[0] and Time.get_ticks_msec() < by:
		f = arena.furfur_foe()
		if f.is_empty() or f.dead:
			break
		if arena.hero.global_position.distance_to(f.actor.global_position) > 1.3:
			var to: Vector3 = f.actor.global_position - arena.hero.global_position
			arena.bot_stick = Vector2(to.x, to.z).normalized()
			await _physics(3)
			continue
		arena.bot_stick = Vector2.INF
		_mouse(point, true)
		_mouse(point, false)
		await _secs(0.35)
	_draw(true)
	arena.bot_stick = Vector2.INF
	await _frames(5)
	# A tap already on its way can land on CHAIN HIM as the sheet pops up (it's under the pad):
	# that is the same choice, so either way he must end up chained.
	_check(beaten[0] and not arena.invasion_active and (_find("CHAIN HIM") != null or FurfurRules.caged(prof)),
		"FURFUR BEATEN PASS (pad taps put him down)")
	await _shot("furfur_beaten")
	if _find("CHAIN HIM") != null:
		await _click("CHAIN HIM")
	await _frames(5)
	_check(FurfurRules.caged(prof) and arena.caged_furfur != null and str(game.last_voice_kind).begins_with("furfur_"),
		"FURFUR CHAIN PASS (he's caged, corruption %d)" % int(prof.corruption))
	_hush(game)
	await _at_station(arena, "cage")
	await _shot("furfur_cage")
	await _click("FURFUR'S CAGE")
	await _click("TALK")
	await _frames(3)
	_hush(game)
	_check(int(prof.furfur_lore) == 1 and _has_any_disabled("HE'S DONE TALKING TONIGHT"),
		"FURFUR TALK PASS (one lore leak a night: %d heard)" % int(prof.furfur_lore))
	var cash0 := int(prof.cash)
	await _click("GIVE ")
	await _frames(3)
	_hush(game)
	_check(int(prof.clauses_read) == 1 and int(prof.cash) == cash0 - int(GameData.load_json("furfur").cage.mercy_cost),
		"FURFUR MERCY PASS (a mercy for $%d: clause read)" % (cash0 - int(prof.cash)))
	await _click("READ YOUR CONTRACT")
	await _shot("furfur_contract")
	_check(_has_label(str(GameData.load_json("furfur").contract.hidden[0])) and _has_label("[ CLAUSE IN SMALL PRINT YOU CAN'T READ ]"),
		"FURFUR CONTRACT PASS (the clause he read is in your contract; the rest stay hidden)")
	await _click("CLOSE")
	await _shot("furfur_talk_menu")
	# VENT, once per real loss.
	var base: int = GameData.load_json("moves").light.size()
	var fails := int(prof.failures_unvented)
	for k in fails:
		await _click("VENT: LEARN")
		await _secs(0.7)
		_hush(game)
		if k < fails - 1:
			await _click("FURFUR'S CAGE")
	await _click("FURFUR'S CAGE")
	_check(int(prof.vent_unlocks) == mini(fails, 3) and int(prof.failures_unvented) == maxi(0, fails - 3)
		and _has_any_disabled("VENT: ONLY AFTER A REAL LOSS") and arena.moves.light.size() == base + int(prof.vent_unlocks),
		"FURFUR VENT PASS (%d real losses, %d VENTs, then it's shut: string now %d hits)" % [fails, int(prof.vent_unlocks), arena.moves.light.size()])
	await _click("CLOSE")
	# The new hit really comes out of the pad: L, L, L, ELBOW. Out in the aisle first: by a station
	# the context button sits over the pad, and a tap there opens the station instead.
	_place(arena.hero, Vector3(0, 0.05, -1.5), PI)
	await _physics(3)
	await _frames(3)
	var ids: Array = []
	for k in base + 1:
		by = Time.get_ticks_msec() + 2000
		while not arena._free() and Time.get_ticks_msec() < by:
			await get_tree().process_frame
		_mouse(point, true)
		_mouse(point, false)
		await _frames(4)
		ids.append(str(arena._move.get("id", "")))
	_check(ids[-1] == "elbow", "VENT STRING PASS (pad taps walk the longer string: %s)" % ", ".join(ids))
	# Quit and CONTINUE: still caged, and he mocks you on the way in.
	await _click("PAUSE")
	await _click("QUIT TO TITLE")
	await _wait_scene("Title")
	await _click("CONTINUE")
	await _wait_scene("Game")
	game = get_tree().current_scene
	arena = game.arena
	await _frames(10)
	prof = get_node("/root/Profile").data
	_check(FurfurRules.caged(prof) and arena.caged_furfur != null and str(game.last_voice_kind).begins_with("furfur_")
		and _find("FIGHT") == null, "FURFUR CAGE PASS (CONTINUE: he's still caged and mocks you: %s)" % game.last_voice_kind)
	await _shot("furfur_mocks")
	await _click("PAUSE")
	await _click("QUIT TO TITLE")
	await _wait_scene("Title")


## Cain behind one quarry pillar and Rook, mid-warning, behind the other, as drawn: with the pillar there each must
## look the same as with it gone, warning included. The control shuts the holes, and then the pillar has to hide
## them (Vig's play of build 176).
func _occluder_check(arena: Node) -> void:
	var room: Node = arena.get_node("PaintedRoom")
	var pillars: Array = room.tall.filter(func(m): return str(m.name).begins_with("Pillar"))
	var was := [arena.hero.global_position, arena.dummy.global_position]
	for turn in 2:
		var who: Node3D = arena.hero if turn == 0 else arena.dummy
		var pillar: MeshInstance3D = pillars[turn]
		var behind := pillar.global_position + Vector3(0, 0.05, -1.4)
		_place(who, behind, 0.0)
		if turn == 1:
			_place(arena.hero, behind + Vector3(-2.6, 0, 1.2), PI)
			arena._warn.visible = true          # held up for the picture: the words are his own from the tell
		arena.rig.snap()
		await _frames(1)
		_place(who, behind, 0.0)
		get_tree().paused = true
		var cam: Camera3D = arena.rig.cam
		var tall := cam.unproject_position(behind).distance_to(cam.unproject_position(behind + Vector3(0, 1.8, 0)))
		var spots := [Rect2(cam.unproject_position(behind + Vector3(0, 1.1, 0)), Vector2.ZERO).grow_individual(tall * 0.2, tall * 0.35, tall * 0.2, tall * 0.35)]
		if turn == 1:
			get_tree().current_scene._clear_names()
			var words: Rect2 = get_tree().current_scene._name_rect(cam, arena._warn)
			words.position += Vector2(arena._warn.offset.x, -arena._warn.offset.y) * get_tree().current_scene._name_scale(cam, arena._warn)
			spots.append(words)
		var seen: Array = arena.seen_people()
		room.see(seen)
		var open := await _picture()
		await _shot("quarry_pillar" if turn == 0 else "quarry_pillar_warning")
		room.see([])
		var shut := await _picture()
		pillar.visible = false
		var gone := await _picture()
		pillar.visible = true
		room.see(seen)
		get_tree().paused = false
		var hidden := spots.map(func(r): return _differs(open, gone, r))
		var control := _differs(shut, gone, spots[0])
		if turn == 0:
			_check(hidden[0] < 0.1 and control > 0.2,
				"OCCLUDER PASS (behind a pillar %.0f%% of Cain is hidden; without the hole %.0f%%)" % [hidden[0] * 100.0, control * 100.0])
		else:
			_check(hidden.max() < 0.1 and control > 0.2 and arena._warn.is_visible_in_tree(),
				"OCCLUDER WARNING PASS (%s: %.0f%% of him and %.0f%% of the warning hidden; without the hole %.0f%% of him)" % [arena._warn.text.replace("\n", " "), hidden[0] * 100.0, hidden[1] * 100.0, control * 100.0])
	_place(arena.hero, was[0], PI)
	_place(arena.dummy, was[1], 0.0)
	arena.rig.snap()
	await _frames(2)


func _picture() -> Image:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	return get_viewport().get_texture().get_image()


## Share of the pixels inside a canvas rectangle that differ between two pictures.
func _differs(a: Image, b: Image, r: Rect2) -> float:
	var k := Vector2(a.get_size()) / get_viewport().get_visible_rect().size
	var n := 0
	var off := 0
	for y in range(int(r.position.y * k.y), int(r.end.y * k.y), 2):
		for x in range(int(r.position.x * k.x), int(r.end.x * k.x), 2):
			if x < 0 or y < 0 or x >= a.get_width() or y >= a.get_height():
				continue
			n += 1
			var p := a.get_pixel(x, y)
			var q := b.get_pixel(x, y)
			if absf(p.r - q.r) + absf(p.g - q.g) + absf(p.b - q.b) > 0.12:
				off += 1
	return float(off) / maxf(n, 1.0)


## Play on without drawing. A software renderer draws a painted fight at 3 to 5 frames a second, so the bot's
## seconds ran out before the game's did (CI run of 3aebcfd, Dec 24). The rules, clocks and taps are the same.
var _dark := 0


func _draw(on: bool) -> void:
	_dark = maxi(0, _dark + (-1 if on else 1))
	RenderingServer.render_loop_enabled = _dark == 0


func _fight_vesper_phase(game: Node, phase: int) -> void:
	_draw(false)
	await _fight_phase(game, phase)
	_draw(true)
	await _frames(2)


func _fight_phase(game: Node, phase: int) -> void:
	var arena: Node = game.arena
	var point := _pad_point(game)
	for attempt in 14:
		if arena.rules.boss_phase != phase or arena.boss_defeated:
			return
		var ready_by := Time.get_ticks_msec() + 2500
		while (not arena._free() or arena.dummy.is_acting("knockback")) and Time.get_ticks_msec() < ready_by:
			await get_tree().process_frame
		await _face_dummy(arena)
		var before: float = arena.dummy_hp
		_mouse(point, true)
		await _secs(0.45)
		_mouse(point, false)
		var hit_by := Time.get_ticks_msec() + 1200
		while arena.dummy_hp == before and Time.get_ticks_msec() < hit_by:
			await get_tree().process_frame


# ---------------------------------------------------------------- 3D movement checks

var _bones := {}


func _snap_bones(sk: Skeleton3D) -> void:
	if not is_instance_valid(sk) or not sk.is_inside_tree():
		return
	var d := {}
	for b in ["foot_l", "foot_r", "pelvis", "Head"]:
		d[b] = sk.global_transform * sk.get_bone_global_pose(sk.find_bone(b)).origin
	d["head_fwd"] = (sk.global_transform.basis * sk.get_bone_global_pose(sk.find_bone("Head")).basis.z).normalized()
	_bones[sk.get_instance_id()] = d


## Bone positions as drawn (after animation, IK and ragdoll), not before the modifiers ran.
func _bone(c: Node, b: String) -> Variant:
	var sk: Skeleton3D = c.skeleton
	if not sk.skeleton_updated.is_connected(_snap_bones.bind(sk)):
		sk.skeleton_updated.connect(_snap_bones.bind(sk))
		await _frames(2)
	await _frames(1)
	return _bones[sk.get_instance_id()][b]


func _place(c: Node, p: Vector3, h: float) -> void:
	c.global_position = p
	c.velocity = Vector3.ZERO
	c.heading = h
	c.model.rotation.y = h
	var sc := get_tree().current_scene
	if sc.has_method("snap_camera") and c == sc.get("hero"):
		sc.snap_camera()                       # cut, don't pan, after a teleport


func _physics(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _ground_gap(c: Node, foot: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(foot + Vector3.UP, foot + Vector3.DOWN * 2.0, 2)
	var r: Dictionary = c.get_world_3d().direct_space_state.intersect_ray(q)
	return foot.y - float(r.position.y) if not r.is_empty() else 99.0


func _movement_checks(ct: Node) -> void:
	var hero: Node = ct.hero
	var dummy: Node = ct.dummy
	# 360 degrees of movement with real limb animation.
	var top_speed := 0.0
	var foot_travel := 0.0
	var last_foot: Vector3 = await _bone(hero, "foot_l")
	var ang := 0.0
	while ang < TAU * 1.15:
		ct.bot_stick = Vector2(cos(ang), sin(ang))
		await _frames(1)
		ang += 0.06
		top_speed = maxf(top_speed, hero.speed())
		var f: Vector3 = _bones[hero.skeleton.get_instance_id()]["foot_l"] - hero.global_position
		foot_travel += f.distance_to(last_foot)
		last_foot = f
		if absf(ang - PI) < 0.03:
			_shot("char_run")
	ct.bot_stick = Vector2.ZERO
	_check(hero.turned > 5.6 and top_speed > 4.0,
		"MOVE360 PASS (turned %.1f rad, top speed %.1f m/s)" % [hero.turned, top_speed])
	_check(foot_travel > 2.0, "LIMBS PASS (left foot travelled %.1f m against the hips: real animation)" % foot_travel)
	# The drawn body follows the skeleton (a stale import can leave a T-pose mesh over a live rig).
	var bound := 0
	var skinned := 0
	for c in [ct.hero, ct.dummy]:
		for m in c.model.find_children("*", "MeshInstance3D", true, false):
			if (m as MeshInstance3D).skin != null:
				skinned += 1
				if m.get_node_or_null(m.skeleton) == c.skeleton:
					bound += 1
	_check(skinned > 0 and bound == skinned, "SKIN PASS (%d of %d body meshes follow their skeleton)" % [bound, skinned])
	# Feet planted on a slope and on stairs (foot IK): both ankles at ankle height over the ground.
	for spot in [["SLOPE", Vector3(5, 1.5, -3), PI], ["STAIRS", Vector3(-3.5, 1.2, 3), -PI / 2]]:
		_place(hero, spot[1], spot[2])
		await _physics(50)
		var gl := _ground_gap(hero, await _bone(hero, "foot_l"))
		var gr := _ground_gap(hero, _bones[hero.skeleton.get_instance_id()]["foot_r"])
		_check(absf(gl - gr) < 0.04 and gl < 0.16 and gr < 0.16,
			"FOOTIK %s PASS (feet %.2f / %.2f m over the ground)" % [spot[0], gl, gr])
		if spot[0] == "STAIRS":
			_shot("char_stairs")
	# Jump: take-off, fall, land.
	_place(hero, Vector3(0, 0.05, 0), 0.0)
	await _physics(10)
	hero.jump()
	var peak := 0.0
	var phases := {}
	for i in 90:
		await _physics(1)
		peak = maxf(peak, hero.global_position.y)
		phases[hero.air_phase] = true
		if i == 20:
			_shot("char_jump")
	_check(peak > 0.6 and phases.has("start") and phases.has("fall") and phases.has("land") and hero.mode == "ground",
		"JUMP PASS (peak %.2f m, start/fall/land)" % peak)
	# Crouch walk.
	ct.toggle_crouch()
	ct.bot_stick = Vector2(1, 0)
	await _physics(30)
	_check(hero.mode == "crouch" and hero.speed() < 2.0 and hero._cap.height < 1.3, "CROUCH PASS (speed %.1f)" % hero.speed())
	_shot("char_crouch")
	ct.bot_stick = Vector2.ZERO
	ct.toggle_crouch()
	# He hears the stick let go on the next drawn frame. Placed before that, a slow machine walks him off his mark.
	await _frames(2)
	# Aim: turn in place, strafe (chest on target, legs sideways), backpedal, head looks at it.
	_place(hero, Vector3(0, 0.05, 2), 0.0)
	await _physics(5)
	var turned0: float = hero.turned
	await _click("AIM")
	await _physics(60)
	for k in 120:                          # a slow machine takes the tap late
		if hero.turned - turned0 > 1.0:
			break
		await _physics(1)
	var start_pos: Vector3 = hero.global_position
	var to_d: Vector3 = (dummy.global_position - hero.global_position).normalized()
	_check(hero.turned - turned0 > 1.0 and start_pos.distance_to(Vector3(0, 0, 2)) < 0.2, "TURN PASS (turned on the spot)")
	var head_fwd: Vector3 = await _bone(hero, "head_fwd")
	_check(Vector2(head_fwd.x, head_fwd.z).normalized().dot(Vector2(to_d.x, to_d.z)) > 0.85, "LOOKAT PASS (head on target)")
	ct.bot_stick = Vector2(1, 0)
	await _physics(25)
	_check(absf(hero.twist.yaw) > 0.5 and hero.speed() > 3.0, "STRAFE PASS (chest twisted %.0f deg)" % rad_to_deg(hero.twist.yaw))
	_shot("char_strafe")
	_place(hero, Vector3(0, 0.05, 1), PI)
	ct.bot_stick = Vector2(0, 1)
	await _physics(25)
	_check(hero.backpedal and hero.speed() > 3.0, "BACKPEDAL PASS")
	ct.bot_stick = Vector2.ZERO
	await _click("AIM")
	# Punch combo: jab, cross, hook (a real tap, then the same function the button calls); the hook
	# knocks the dummy back (root motion).
	_place(hero, dummy.global_position + Vector3(0, 0.05, 1.0), PI)
	await _physics(5)
	await _click("PUNCH")
	await _physics(4)
	_check(hero.is_acting("punch") and dummy.is_acting("hit_chest"), "ACTION PASS (punch lands, dummy flinches)")
	_shot("char_punch")
	await _physics(20)
	ct.punch()
	await _physics(25)
	var d0: Vector3 = dummy.global_position
	_place(hero, dummy.global_position + Vector3(0, 0.05, 1.0), PI)
	ct.punch()
	await _physics(60)
	_check(ct.combo == 3 and dummy.global_position.distance_to(d0) > 0.6, "KNOCKBACK PASS (combo hook threw the dummy %.1f m)" % dummy.global_position.distance_to(d0))
	await _click("DODGE")
	await _physics(4)
	_check(hero.is_acting("dodge"), "DODGE PASS")
	await _physics(60)
	# Climb a 1 m ledge, vault a 0.8 m wall, swim, climb out of the water.
	_place(hero, Vector3(0, 0.05, -6.4), PI)
	await _physics(10)
	await _click("JUMP")
	await _physics(12)
	_shot("char_climb")
	await _physics(60)
	_check(hero.global_position.y > 0.9 and hero.mode == "ground", "CLIMB PASS (on the ledge at %.2f m)" % hero.global_position.y)
	_place(hero, Vector3(9.25, 0.05, 0.9), 0.0)
	await _physics(10)
	await _click("JUMP")
	await _physics(80)
	_check(hero.global_position.z > 2.0 and hero.global_position.y < 0.2, "VAULT PASS (over the wall)")
	_place(hero, Vector3(-6.5, 0.5, -7.5), 0.0)
	await _physics(90)
	_check(hero.mode == "swim", "SWIM PASS")
	_shot("char_swim")
	_place(hero, Vector3(-6.5, -1.6, -5.8), 0.0)
	await _physics(5)
	await _click("JUMP")
	await _physics(90)
	_check(hero.mode == "ground" and hero.global_position.y > -0.1, "SWIMOUT PASS (climbed out of the pool)")
	# Ragdoll death: the body falls under physics, the pelvis ends near the floor.
	ct.reset_dummy()
	_place(hero, Vector3(2, 0.05, 0), 0.0)
	await _physics(10)
	dummy.die(Vector3(0, 3, -8))
	await _physics(150)
	var pel: Vector3 = await _bone(dummy, "pelvis")
	_check(dummy.is_ragdoll() and pel.y < 0.4, "RAGDOLL PASS (pelvis down to %.2f m)" % pel.y)
	_shot("char_ragdoll")
	var inked := true
	for m in hero.model.find_children("*", "MeshInstance3D", true, false):
		for i in (m as MeshInstance3D).mesh.get_surface_count():
			var mat := (m as MeshInstance3D).get_surface_override_material(i) as ShaderMaterial
			inked = inked and mat != null and mat.next_pass != null
	_check(inked, "INK PASS (toon + outline on every surface)")


# ---------------------------------------------------------------- Hunter M1 arena checks
# Why (Hunter M1, Nov 21): BUILD_SPEC M1 "Autoplay: move, light string, special, weapon break",
# plus one PASS line per M1 feature. Real input events on the stick and the pad; real-time waits.

func _secs(t: float) -> void:
	var until := Time.get_ticks_msec() + int(t * 1000.0)
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame


func _mouse(p: Vector2, down: Variant) -> void:
	var w := get_viewport().get_final_transform() * p
	var e: InputEvent
	if down == null:
		var m := InputEventMouseMotion.new()
		m.button_mask = MOUSE_BUTTON_MASK_LEFT
		e = m
	else:
		var b := InputEventMouseButton.new()
		b.button_index = MOUSE_BUTTON_LEFT
		b.pressed = down
		e = b
	e.position = w
	e.global_position = w
	Input.parse_input_event(e)


func _pad_point(game: Node) -> Vector2:
	return game.pad.global_position + game.pad.home()       # the strike ring, where the thumb rests


## Hero 1 m in front of the dummy, facing it; camera cut.
func _face_dummy(a: Node) -> void:
	_place(a.hero, a.dummy.global_position + Vector3(0, 0.05, 1.0), PI)
	a.rig.snap()
	await _physics(3)


## One pad tap; waits up to `t` s for it to land. True if a new hit landed.
func _pad_tap(game: Node, t := 2.0) -> bool:
	var a: Node = game.arena
	var before: int = a.hits_landed
	var p := _pad_point(game)
	# A tap is short even when a software-rendered frame takes longer than a hold.
	_mouse(p, true)
	_mouse(p, false)
	var until := Time.get_ticks_msec() + int(t * 1000.0)
	while a.hits_landed == before and Time.get_ticks_msec() < until:
		await get_tree().process_frame
	return a.hits_landed > before


func _arena_checks(game: Node) -> void:
	var a: Node = game.arena
	var hero: Node = a.hero
	var dummy: Node = a.dummy
	var feel: Node = get_node("/root/Feel")
	a.enemy_attack_every = 999.0             # the dummy holds still until the ENEMY check
	a._enemy_t = 999.0
	await _frames(10)
	# Camera: fixed high three-quarter, about 50 degrees down.
	var look: Vector3 = -a.rig.cam.global_transform.basis.z
	var pitch := rad_to_deg(asin(-look.y))
	_check(absf(pitch - 50.0) < 3.0, "ARENA CAMERA PASS (looking %.0f degrees down)" % pitch)
	_shot("arena")
	# Move: drag the virtual stick in a full circle; the hero runs and turns all the way round.
	var turned0: float = hero.turned
	var p0: Vector3 = hero.global_position
	var top := 0.0
	var c: Vector2 = game.stick.get_global_rect().get_center()
	_mouse(c, true)
	await _frames(2)
	for i in 48:
		var ang := TAU * i / 32.0
		_mouse(c + Vector2(cos(ang), sin(ang)) * 90.0, null)
		await _secs(0.05)
		top = maxf(top, hero.speed())
	_mouse(c, false)
	await _secs(0.3)
	var moved: float = hero.global_position.distance_to(p0)
	_check(top > 3.0 and hero.turned - turned0 > TAU and moved > 0.5,
		"STICK PASS (top speed %.1f m/s, turned %.1f rad, any direction)" % [top, hero.turned - turned0])
	# Light string: three taps in rhythm; the third (hook) knocks back. Hit-stop, shake, counter.
	await _face_dummy(a)
	var shakes0: int = feel.shakes
	var hero_stops0: int = hero.stops
	var dummy_stops0: int = dummy.stops
	var landed: Array[String] = []
	var trauma := 0.0
	var before_hook: Vector3 = dummy.global_position
	for i in 3:
		if i == 2:
			before_hook = dummy.global_position
		if await _pad_tap(game):
			landed.append(str(a._move.get("id", "")))
			trauma = maxf(trauma, a.rig.trauma)
		if i < 2:
			# Wait for recovery in game time. Render stalls can make a wall-clock delay
			# expire the string and land three jabs, each of which still counts as a hit.
			var recover_by := Time.get_ticks_msec() + 2000
			while not a._free() and Time.get_ticks_msec() < recover_by:
				await get_tree().process_frame
	var hook: Dictionary = a.last_hit
	await _frames(2)
	_shot("arena_combo")
	var combo_seen := _has_label("3 HITS")
	var settle_by := Time.get_ticks_msec() + 2500
	while (dummy.time_scale < 1.0 or dummy.is_acting("knockback")) and Time.get_ticks_msec() < settle_by:
		await get_tree().process_frame
	var knockback: float = dummy.global_position.distance_to(before_hook)
	_check(landed == ["jab", "cross", "hook"] and float(hook.get("power", 0)) >= 0.5 and knockback > 0.3,
		"LIGHT STRING PASS (%s, the third knocked the dummy %.1f m)" % [", ".join(landed), knockback])
	_check(combo_seen, "COMBO PASS (counter showed 3 HITS)")
	# Counted, not sampled: on a slow CI box 60 ms is shorter than a frame (Nov 21: it flaked).
	var want: float = 0.06 * feel.stop_scale
	_check(hero.stops - hero_stops0 >= 3 and dummy.stops - dummy_stops0 >= 3
		and is_equal_approx(hero.last_stop, want) and is_equal_approx(dummy.last_stop, want),
		"HITSTOP PASS (attacker and victim froze %d / %d times, %.0f ms each)" % [hero.stops - hero_stops0, dummy.stops - dummy_stops0, want * 1000.0])
	_check(feel.shakes > shakes0 and trauma > 0.0, "SHAKE PASS (camera trauma %.2f per hit)" % trauma)
	# Heavy: hold 0.3 s, release.
	await _face_dummy(a)
	var hp0: float = a.dummy_hp
	var pp := _pad_point(game)
	_mouse(pp, true)
	await _secs(0.45)
	_mouse(pp, false)
	await _secs(0.6)
	_check(a.last_hit.get("kind", "") == "heavy" and is_equal_approx(hp0 - a.dummy_hp, 20.0),
		"HEAVY PASS (hold and release: %.0f damage)" % (hp0 - a.dummy_hp))
	# Special: a light, then a swipe toward the dummy inside the cancel window.
	# Let the heavy's knockback clip finish first: it slides the dummy, and with contact at hit_at
	# (not the first frame) a drifting dummy walks out of jab reach (Nov 21 review fixes).
	a.reset_dummy()
	await _secs(1.0)
	await _face_dummy(a)
	await _secs(0.1)
	var hit_ok := await _pad_tap(game)
	var to: Vector2 = a.rig.cam.unproject_position(dummy.global_position) - a.rig.cam.unproject_position(hero.global_position)
	var sw := pp + to.normalized() * 120.0
	_mouse(pp, true)
	_mouse(sw, null)
	_mouse(sw, false)
	await _secs(0.7)
	_shot("arena_special")
	var sp: Dictionary = a.last_special
	# Review of 95847e0: the cancel is the point of this check, so it's required, with its +25 %.
	var base := float(a.moves.specials.toward.damage)
	_check(hit_ok and sp.get("dir", "") == "toward" and sp.get("cancel", false) and a.last_hit.get("kind", "") == "special"
		and is_equal_approx(float(a.last_hit.get("damage", 0)), base * (1.0 + a.cancel_bonus)),
		"SPECIAL PASS (light, then swipe toward = %s inside the cancel window: %.0f damage, +25%%)" % [sp.get("name", "?"),
		float(a.last_hit.get("damage", 0))])
	# Dodge: a real enemy swing (review of 95847e0: no calling _swing by hand). The hero stands 1.62 m
	# off: past the jab's 1.5 m reach, inside the dummy's 1.7 m. Double-tap late in the telegraph.
	# Use 0.5 s of i-frames for this check so the upcoming swing can land during the roll.
	a.reset_dummy()
	await _secs(1.0)
	_place(hero, dummy.global_position + Vector3(0, 0.05, 1.62), PI)
	a.rig.snap()
	await _secs(0.3)
	var hp_before: int = a.hp
	var dodged0: int = a.dodged
	# Nov 26 free-flow pass: DODGE is its own button; a double-tap on the pad is two strikes.
	var dodge_r: Rect2 = game.dodge_btn.get_global_rect()
	_check(game.dodge_btn.visible and not dodge_r.grow(70).has_point(game.pad.global_position + game.pad.home()),
		"DODGE BUTTON PASS (DODGE sits beside the strike ring, clear of it)")
	a.dodge_iframes = 0.5
	a.enemy_telegraph = 1.0
	a.enemy_attack_every = 0.2
	a._enemy_t = 0.2
	var rolling := false
	var wait_until := Time.get_ticks_msec() + 4000
	while not (a.telegraphing and a._tele_t < 0.35) and Time.get_ticks_msec() < wait_until:
		await get_tree().process_frame
	# One real tap on DODGE, dispatched at once so the wind-up can't finish first.
	var dodge_at := dodge_r.get_center()
	for pressed: bool in [true, false]:
		_mouse(dodge_at, pressed)
		Input.flush_buffered_events()
	wait_until = Time.get_ticks_msec() + 2000
	while a.telegraphing and Time.get_ticks_msec() < wait_until:
		rolling = rolling or hero.is_acting("dodge")      # the roll clip itself, not i-frames (M2 review)
		await get_tree().process_frame
	await _physics(2)
	rolling = rolling or hero.is_acting("dodge")
	a.enemy_attack_every = 999.0
	a._enemy_t = 999.0
	a.enemy_telegraph = float(a.enemy.telegraph)
	a.dodge_iframes = float(a.moves.player.dodge_iframes)
	# The button rolls away from the attacker (free-flow), so the swing either whiffs in the
	# i-frames or the roll has carried you out of its reach; either way it must not land.
	var clear: float = a._flat_dist(dummy)
	_check(rolling and a.hp == hp_before and (a.dodged > dodged0 or clear > float(a.enemy.attack_reach)),
		"DODGE PASS (the DODGE button rolled away from the dummy's own swing: %s, %.1f m off, HP %d)" % [
		"missed in the i-frames" if a.dodged > dodged0 else "out of reach", clear, a.hp])
	await _secs(0.8)
	await _two_thumbs(game)
	# Weapon: pick up the pipe, 4 hits spend it, the 5th snaps it (x2.5, big knockback) and KOs.
	# Since the free-flow pass the pipe lasts 8; the TUNE slider sets 4 here so the break still
	# lands inside one dummy's HP.
	a.pipe_durability = 4.0
	a.reset_dummy()
	_place(hero, a._pickup.global_position + Vector3(0, 0.05, 0.5), PI)
	a.rig.snap()
	await _secs(0.3)
	var can: bool = _find("PICK UP") != null
	await _click("PICK UP")
	await _frames(3)
	_check(can and a.combat.weapon == "pipe" and _has_label("PIPE 4/4"), "PICKUP PASS (PICK UP button, PIPE 4/4)")
	_shot("arena_weapon")
	var kos0: int = a.kos
	var broke := false
	var break_dmg := 0.0
	for i in 8:
		if a.kos > kos0:
			break
		await _face_dummy(a)
		if await _pad_tap(game) and a.last_hit.get("broke", false):
			broke = true
			break_dmg = float(a.last_hit.damage)
			await _frames(2)
			_shot("arena_break")
		await _secs(0.4)
	_check(broke and a.combat.weapon == "" and absf(break_dmg - (8.0 + 4.0) * 2.5) < 0.01,
		"WEAPON BREAK PASS (4 hits spent the pipe, the 5th snapped it for %.0f damage)" % break_dmg)
	_check(a.kos > kos0 and dummy.dead, "KO PASS (dummy down, round %d)" % game.level)
	a.pipe_durability = float(a.weapon_data.pipe.durability)
	await _secs(float(a.enemy.respawn) + 0.5)
	# The dummy fights back: telegraph (red ! + caption) for >= 0.5 s, then a swing that hurts.
	a.enemy_attack_every = 0.3
	a._enemy_t = 0.3
	a.enemy_telegraph = float(a.enemy.telegraph)
	var hp1: int = a.hp
	var hits_before_enemy: int = a.hero_hits_taken
	var tele_seen := false
	var until := Time.get_ticks_msec() + 6000
	while a.hero_hits_taken == hits_before_enemy and Time.get_ticks_msec() < until:
		_place(hero, dummy.global_position + Vector3(0, 0.05, 1.0), PI)
		if a.telegraphing and a._warn.visible:
			if not tele_seen:
				_shot("arena_telegraph")
			tele_seen = true
		await _frames(2)
	_check(tele_seen and a.hero_hits_taken > hits_before_enemy and a.hp < hp1, "ENEMY PASS (red ! telegraph, then the swing took %d HP)" % (hp1 - a.hp))
	await _freeflow_checks(game)
	await _combat_set_checks(a)
	a.enemy_attack_every = float(a.enemy.attack_every)
	a._enemy_t = a.enemy_attack_every


## Dec 17 animation pass: every clip in data/anim_combat_set.json (UAL 1, UAL 2, retargeted
## KayKit) plays on the live hero's rig in the real arena, rendered frames and all, then the hero's
## own AnimationTree takes over again.
func _combat_set_checks(a: Node) -> void:
	var hero: Node = a.hero
	var ap: AnimationPlayer = hero.anim
	var sk: Skeleton3D = hero.skeleton
	var data := GameData.load_json("anim_combat_set")
	data.erase("_why")
	var played := 0
	var missing: Array = []
	var kaykit := 0
	hero.tree.active = false
	hero.set_physics_process(false)        # its tick advances the tree and steers; hold it still
	for role in data:
		for clip in data[role]:
			if not ap.has_animation(clip):
				missing.append(clip)
				continue
			ap.play(clip)
			ap.seek(0.0, true)
			await _frames(1)
			var p0 := _pose(sk)
			ap.seek(ap.get_animation(clip).length * 0.5, true)
			await _frames(1)
			var turn := 0.0
			var p1 := _pose(sk)
			for b in p0.size():
				turn += p0[b].angle_to(p1[b])
			if turn > 0.05 or role == "idle":
				played += 1
				kaykit += 1 if str(clip).begins_with("kaykit/") else 0
			else:
				missing.append(clip + " (still)")
	ap.stop()
	hero.set_physics_process(true)
	hero.tree.active = true
	await _frames(5)
	_check(missing.is_empty() and kaykit >= 10 and data.size() == 10,
		"ANIM COMBAT SET PASS (%d clips in %d roles on the hero, %d retargeted KayKit)%s" % [played, data.size(), kaykit,
		"" if missing.is_empty() else " missing " + str(missing)])


func _pose(sk: Skeleton3D) -> Array[Quaternion]:
	var out: Array[Quaternion] = []
	for b in sk.get_bone_count():
		out.append(sk.get_bone_pose_rotation(b))
	return out


## Nov 26 free-flow pass, with real taps: a strike lunges 4 m, COUNTER on the "!" cancels the
## swing and hits back, and at 5 hits the context button's TAKEDOWN drops the dummy.
func _freeflow_checks(game: Node) -> void:
	var a: Node = game.arena
	var hero: Node = a.hero
	var dummy: Node = a.dummy
	a.enemy_attack_every = 999.0
	a._enemy_t = 999.0
	a.telegraphing = false
	a._warn.visible = false
	await _secs(0.8)
	a.reset_dummy()
	_place(hero, dummy.global_position + Vector3(0, 0.05, 4.0), PI)
	a.rig.snap()
	await _secs(0.3)
	var lunges0: int = a.lunges
	var start: Vector3 = hero.global_position
	var hit := await _pad_tap(game, 3.0)
	var closed: float = start.distance_to(hero.global_position)
	_check(hit and a.lunges > lunges0 and closed > 1.5,
		"LUNGE PASS (one tap from 4 m: dashed %.1f m and the strike landed)" % closed)
	await _shot("freeflow_lunge")
	# Counter: the dummy winds up for real; tap COUNTER while the ! shows.
	await _secs(0.6)
	_place(hero, dummy.global_position + Vector3(0, 0.05, 1.3), PI)
	a.rig.snap()
	await _secs(0.3)
	a.enemy_telegraph = 1.0
	a._enemy_t = 0.05
	a.enemy_attack_every = 0.05
	var by := Time.get_ticks_msec() + 4000
	while _find("COUNTER\n") == null and Time.get_ticks_msec() < by:
		await get_tree().process_frame
	var lit := _find("COUNTER\n") != null
	await _shot("freeflow_counter_ready")
	var hp0: int = a.hp
	var counters0: int = a.counters
	await _click("COUNTER\n")
	a.enemy_attack_every = 999.0
	a._enemy_t = 999.0
	by = Time.get_ticks_msec() + 2000
	while a.last_hit.get("kind", "") != "counter" and Time.get_ticks_msec() < by:
		await get_tree().process_frame
	a.enemy_telegraph = float(a.enemy.telegraph)
	_check(lit and a.counters > counters0 and a.last_hit.get("kind", "") == "counter" and a.hp == hp0,
		"COUNTER PASS (button lit on the !, the swing was cancelled and the counter landed; HP %d)" % a.hp)
	# Takedown: five real strikes build the combo, then the context button offers TAKEDOWN.
	await _secs(0.6)
	a.reset_dummy()
	a.dummy_hp = 999.0
	var hits: int = a.combo_count()
	by = Time.get_ticks_msec() + 12000
	while a.combo_count() < int(a.takedown_at) and Time.get_ticks_msec() < by:
		_place(hero, dummy.global_position + Vector3(0, 0.05, 1.0), PI)
		await _pad_tap(game, 1.5)
		var rec_by := Time.get_ticks_msec() + 1500
		while not a._free() and Time.get_ticks_msec() < rec_by:
			await get_tree().process_frame
	hits = a.combo_count()
	var offered := _find("TAKEDOWN") != null
	await _shot("freeflow_takedown_ready")
	a.dummy_hp = a.takedown_damage - 1.0      # staged: the takedown is the blow that drops it
	var kos0: int = a.kos
	await _click("TAKEDOWN")
	by = Time.get_ticks_msec() + 2500
	while a.kos == kos0 and Time.get_ticks_msec() < by:
		await get_tree().process_frame
	_check(offered and hits >= int(a.takedown_at) and a.takedowns == 1 and a.kos > kos0,
		"TAKEDOWN PASS (%d hits lit TAKEDOWN on the context button; it dropped the dummy)" % hits)
	await _secs(float(a.enemy.respawn) + 0.5)
	# Finisher: the takedown above built a real 5-hit combo, so here the meter is staged to one short
	# of finisher_at and one real strike tips it over; then a real tap on FINISHER.
	a.reset_dummy()
	a.dummy_hp = 999.0
	await _secs(0.5)
	_place(hero, dummy.global_position + Vector3(0, 0.05, 1.0), PI)
	await _physics(2)
	a.combat.combo = int(a.finisher_at) - 1
	a.combat._combo_t = a.combat.combo_gap
	await _pad_tap(game, 1.5)
	hits = a.combo_count()
	await _frames(2)
	var fin_offered := _find("FINISHER") != null
	var before_fin: float = a.dummy_hp
	if fin_offered:
		await _click("FINISHER")
	by = Time.get_ticks_msec() + 2500
	while a.finishers == 0 or (a.dummy_hp == before_fin and Time.get_ticks_msec() < by):
		if Time.get_ticks_msec() > by:
			break
		await get_tree().process_frame
	await _shot("freeflow_finisher")
	_check(fin_offered and hits >= int(a.finisher_at) and a.finishers == 1
		and is_equal_approx(before_fin - a.dummy_hp, a.finisher_damage * a.damage_scale),
		"FINISHER PASS (%d hits lit FINISHER; it hit for %.0f)" % [hits, before_fin - a.dummy_hp])
	a.reset_dummy()


# ---------------------------------------------------------------- house standards (GROK_STANDARDS.md)

func _contrast(img: Image, cam: Camera3D, c: Node) -> float:
	var scale := Vector2(img.get_size()) / get_viewport().get_visible_rect().size
	var lum := func(p: Vector2) -> float:
		var tot := 0.0
		for dx in range(-3, 4, 3):
			for dy in range(-3, 4, 3):
				var q := Vector2i((p * scale) + Vector2(dx, dy))
				q = q.clamp(Vector2i.ZERO, img.get_size() - Vector2i.ONE)
				tot += img.get_pixelv(q).get_luminance()
		return tot / 9.0
	var chest: Vector2 = cam.unproject_position(c.global_position + Vector3(0, 1.15, 0))
	var feet: Vector2 = cam.unproject_position(c.global_position + Vector3(0, 0.05, 0))
	var hips: Vector2 = cam.unproject_position(c.global_position + Vector3(0, 0.95, 0))
	var hero_l: float = (lum.call(chest) + lum.call(hips)) / 2.0
	var floor_l := 0.0
	for o in [Vector2(-90, 0), Vector2(90, 0), Vector2(-90, 40), Vector2(90, 40)]:
		floor_l += lum.call(feet + o) / 4.0
	return (maxf(hero_l, floor_l) + 0.05) / (minf(hero_l, floor_l) + 0.05)


func _standards_checks(ct: Node, coach_was: bool) -> void:
	var hero: Node = ct.hero
	var dummy: Node = ct.dummy
	var feel: Node = get_node("/root/Feel")
	var audio: Node = get_node("/root/Audio")
	var controls: Node = get_node("/root/Controls")
	# 7. First 60 seconds: the move hint showed, and went away once the player moved.
	_check(coach_was and not ct.has_node("UI/Root/Coach_move") and preload("res://scripts/coach.gd").seen("move"),
		"COACH PASS (DRAG TO MOVE shown, learned by doing)")
	# 1 + 10. Game feel: the punches earlier fired every part.
	_check(feel.shakes >= 3 and feel.bursts >= 3 and feel.buzzes >= 3 and feel.sounds >= 3,
		"FEEL PASS (hit-stop, shake x%d, sparks x%d, sound, buzz x%d)" % [feel.shakes, feel.bursts, feel.buzzes])
	# 2. Camera: smooth, never through a wall, frames the target.
	ct.reset_dummy()
	_place(hero, Vector3(0, 0.05, 0), 0.0)
	await _physics(10)
	var last: Vector3 = ct.rig.cam.global_position
	var fastest := 0.0
	ct.bot_stick = Vector2(1, 0)
	# Smooth = the camera glides: never faster than twice the hero's top speed (no jump cuts).
	# Why real time (Hunter, Nov 21): per-frame speed flaked on slow boxes (one hitch frame read as
	# 15 m/s, tasks/lessons.md). Speed over >= 0.1 s of wall-clock time still catches a cut (a cut
	# moves metres at once) but ignores frame-time jitter.
	var last_us := Time.get_ticks_usec()
	var until := Time.get_ticks_msec() + 2000
	while Time.get_ticks_msec() < until:
		await _frames(1)
		var us := Time.get_ticks_usec()
		if us - last_us >= 100000:
			fastest = maxf(fastest, ct.rig.cam.global_position.distance_to(last) / ((us - last_us) / 1000000.0))
			last = ct.rig.cam.global_position
			last_us = us
	ct.bot_stick = Vector2.ZERO
	_check(fastest < hero.max_speed * 2.0, "CAMERA SMOOTH PASS (camera top speed %.1f m/s)" % fastest)
	_place(hero, Vector3(-12, 0.05, 2.2), 0.0)
	await _physics(30)
	var cam: Camera3D = ct.rig.cam
	var see: Dictionary = get_tree().current_scene.get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(cam.global_position, hero.global_position + Vector3(0, 1.2, 0), 1, [hero.get_rid()]))
	_check(ct.rig.blocked and see.is_empty(), "CAMERA WALL PASS (a wall tilts the camera up, the hero stays in sight)")
	_shot("std_camera_wall")
	_place(hero, Vector3(0, 0.05, 4), PI)
	dummy.global_position = Vector3(0, 0, -5)
	ct.toggle_aim()
	await _physics(120)
	var vp := get_viewport().get_visible_rect()
	var both: bool = vp.has_point(cam.unproject_position(hero.global_position + Vector3(0, 1, 0))) \
		and vp.has_point(cam.unproject_position(dummy.global_position + Vector3(0, 1, 0))) \
		and not cam.is_position_behind(dummy.global_position)
	_check(both, "CAMERA FRAME PASS (hero and target both on screen)")
	_shot("std_camera_frame")
	# 6. Music shifts to the combat layer when fighting.
	_check(audio.intensity > 0.9, "MUSIC PASS (combat layer at %d%%)" % int(audio.intensity * 100))
	ct.toggle_aim()
	ct.reset_dummy()
	# 6. Footsteps per surface: stone floor, wooden ramp, grass.
	hero.steps.clear()
	for spot in [[Vector3(-2, 0.05, -1), Vector2(1, 0)], [Vector3(5, 0.05, 0.5), Vector2(0, -1)], [Vector3(-2, 0.1, 8), Vector2(1, 0)]]:
		_place(hero, spot[0], 0.0)
		ct.bot_stick = spot[1] * 0.5
		await _physics(70)
	ct.bot_stick = Vector2.ZERO
	_check(hero.steps.has("stone") and hero.steps.has("wood") and hero.steps.has("grass"),
		"STEPS PASS (%s)" % str(hero.steps))
	# 6. Ducking: check the dip while it happens, before the music recovers.
	feel.impact(hero.global_position, 0.8, ct)
	var duck_by := Time.get_ticks_msec() + 1000
	while audio.duck_db >= -4.0 and Time.get_ticks_msec() < duck_by:
		await get_tree().process_frame
	_check(audio.duck_db < -4.0, "DUCK PASS (music dipped %.0f dB)" % audio.duck_db)
	# 4. Responsive: input buffer, coyote time, dodge cancels anything.
	_place(hero, Vector3(0, 0.05, 2), 0.0)
	await _physics(10)
	hero.jump()
	var buffered := false
	var takeoffs := 0
	var prev_vy := 0.0
	for i in 120:
		await _physics(1)
		if hero.velocity.y > 3.0 and prev_vy <= 3.0:
			takeoffs += 1
		prev_vy = hero.velocity.y
		if not buffered and hero.velocity.y < -2.0 and hero.global_position.y < 0.35:
			hero.jump()                         # pressed before landing: must still jump
			buffered = true
	_check(takeoffs >= 2, "BUFFER PASS (jump pressed in the air fired on landing)")
	_place(hero, Vector3(0, 1.05, -8.0), 0.0)
	await _physics(10)
	ct.bot_stick = Vector2(0, 1)
	var coyote_ok := false
	for i in 90:
		await _physics(1)
		if not hero.is_on_floor() and hero.velocity.y <= 0.0 and hero.global_position.y < 0.98:
			await _physics(2)
			hero.jump()
			await _physics(1)
			coyote_ok = hero.velocity.y > 3.0
			break
	ct.bot_stick = Vector2.ZERO
	_check(coyote_ok, "COYOTE PASS (jumped just after leaving the edge)")
	await _physics(60)
	hero.act("punch")
	await _physics(3)
	hero.act("dodge")
	await _physics(3)
	_check(hero.is_acting("dodge") and not hero.is_acting("punch"), "CANCEL PASS (punch cancelled into a dodge)")
	await _physics(110)
	# 11. Gamepad + remapping, through the real input system.
	_place(hero, Vector3(0, 0.05, 2), 0.0)
	ct.bot_stick = Vector2.INF                # hand control back to the real inputs
	await _physics(5)
	var m := InputEventJoypadMotion.new()
	m.axis = JOY_AXIS_LEFT_X
	m.axis_value = 1.0
	Input.parse_input_event(m)
	await _physics(30)
	var pad_speed: float = hero.velocity.x
	m.axis_value = 0.0
	Input.parse_input_event(m)
	var b := InputEventJoypadButton.new()
	b.button_index = JOY_BUTTON_A
	b.pressed = true
	await _physics(20)
	Input.parse_input_event(b)
	await _frames(3)                           # parsed input is delivered on the next frame
	var pad_jump: bool = hero.mode == "air" or hero.velocity.y > 1.0
	b.pressed = false
	Input.parse_input_event(b)
	_check(pad_speed > 3.0 and pad_jump, "PAD PASS (stick moves %.1f m/s, A jumps)" % pad_speed)
	await _physics(80)
	var k := InputEventKey.new()
	k.physical_keycode = KEY_T
	controls.rebind("jump", k)
	var press := InputEventKey.new()
	press.physical_keycode = KEY_T
	press.pressed = true
	Input.parse_input_event(press)
	await _frames(3)
	var remap_ok: bool = (hero.mode == "air" or hero.velocity.y > 1.0) and FileAccess.file_exists("user://controls.cfg")
	press.pressed = false
	Input.parse_input_event(press)
	controls.reset()
	_check(remap_ok,
		"REMAP PASS (jump moved to T, saved, reset)")
	await _physics(80)
	# Controls legend: hidden for touch players, shows on the first key/pad press, follows remaps,
	# and the Settings toggle hides it.
	var lg: PanelContainer = preload("res://scripts/controls_legend.gd").make(["jump", "pause"])
	lg.top = 225                              # below the scene's own legend
	ct.ui.add_child(lg)
	await _frames(2)
	var hidden_touch := not lg.visible
	var kp := InputEventKey.new()
	kp.physical_keycode = KEY_Z
	kp.pressed = true
	Input.parse_input_event(kp)
	kp.pressed = false
	Input.parse_input_event(kp)
	await _frames(3)
	var shown := lg.visible
	await _frames(2)
	_shot("legend")
	var kt := InputEventKey.new()
	kt.physical_keycode = KEY_T
	controls.rebind("jump", kt)
	lg.refresh()
	var follows: bool = "T" in lg._label.text.split("\n")[0]
	controls.reset()
	var settings: Node = get_node("/root/Settings")
	settings.set_value("show_legend", false)
	var off := not lg.visible
	settings.set_value("show_legend", true)
	_check(hidden_touch and shown and follows and off and ct.legend != null,
		"LEGEND PASS (hidden on touch, shows on key, follows remap, toggle hides)")
	lg.queue_free()
	# 5. The hero reads against the floor, in normal light and in the dark.
	_place(hero, Vector3(-2, 0.05, 0.5), 0.0)
	await _physics(20)
	await RenderingServer.frame_post_draw
	var c1: float = _contrast(get_viewport().get_texture().get_image(), cam, hero)
	ct.sun.light_energy = 0.08
	await _frames(3)
	await RenderingServer.frame_post_draw
	var c2: float = _contrast(get_viewport().get_texture().get_image(), cam, hero)
	_shot("std_dark")
	ct.sun.light_energy = 1.2
	_check(c1 >= 2.0 and c2 >= 2.0, "READ PASS (hero vs floor contrast %.1f lit, %.1f dark)" % [c1, c2])
	# 3. Frame budget: draw calls, triangles, code time with 6 characters running.
	var r: Dictionary = await ct.perf_test(3.0, false)
	_check(r.budget_ok, "PERF PASS (%d draw calls, %dk tris, %.1f ms code; budget %s)" % [
		r.draw_calls, r.primitives / 1000.0, r.cpu_ms, str(ct.BUDGET)])
	# 9. Telemetry stays on the phone unless allowed.
	var tel: Node = get_node("/root/Telemetry")
	_check(not tel.allowed() and tel.events().size() > 0, "TELEMETRY PASS (%d events kept on the phone, nothing sent)" % tel.events().size())


# ---------------------------------------------------------------- 15 s gameplay clip (wide)

## Plays a 15 s scripted fight (run, jump, punch combo, dodge, knockback) and saves every drawn
## frame as JPG in `clip` + fps.txt (frames / real seconds). tools/autoplay.sh turns it into
## gameplay.mp4; CI attaches it to the build. Watch it to see a build without installing it.
func _record_clip(ct: Node) -> void:
	DirAccess.make_dir_recursive_absolute(clip)
	var hero: Node = ct.hero
	var dummy: Node = ct.dummy
	ct.reset_dummy()
	ct.legend.visible = false                   # the clip shows the game, not the key list
	ct.legend.set_process_input(false)
	_place(hero, Vector3(1.5, 0.05, 1.0), PI)
	ct.bot_stick = Vector2.ZERO
	await _physics(10)
	var frames := 0
	var t0 := Time.get_ticks_msec()
	var beats := [   # [seconds from start, what]
		[0.0, "run_circle"], [1.4, "toward"], [1.5, "aim"], [3.0, "punch"], [3.5, "punch"], [4.0, "punch"],
		[4.8, "jump"], [5.6, "dodge"], [6.2, "toward"], [7.2, "punch"], [7.7, "punch"], [8.2, "punch"],
		[9.0, "strafe"], [11.0, "dodge"], [11.6, "toward"], [12.4, "punch"], [12.9, "punch"], [13.4, "punch"],
		[14.2, "back"]]
	var next := 0
	var mode := "stop"
	while true:
		var t := (Time.get_ticks_msec() - t0) / 1000.0
		if t >= CLIP_SECS:
			break
		while next < beats.size() and t >= beats[next][0]:
			var what: String = beats[next][1]
			next += 1
			match what:
				"punch": ct.punch()
				"jump": hero.jump()
				"dodge": hero.act("dodge")
				"aim": hero.aim_at(dummy)
				_: mode = what
		var to_dummy: Vector3 = dummy.global_position - hero.global_position
		match mode:
			"run_circle": ct.bot_stick = Vector2(cos(t * 1.6), sin(t * 1.6)) * 0.9
			"toward": ct.bot_stick = Vector2(to_dummy.x, to_dummy.z).normalized() * 0.8 if Vector2(to_dummy.x, to_dummy.z).length() > 1.1 else Vector2.ZERO
			"back": ct.bot_stick = -Vector2(to_dummy.x, to_dummy.z).normalized() * 0.5
			"strafe": ct.bot_stick = Vector2(-to_dummy.z, to_dummy.x).normalized() * 0.7
			_: ct.bot_stick = Vector2.ZERO
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		img.resize(img.get_width() / 2 * 2, img.get_height() / 2 * 2)   # even size for video
		img.save_jpg(clip.path_join("f%04d.jpg" % frames), 0.85)
		frames += 1
	var secs := (Time.get_ticks_msec() - t0) / 1000.0
	ct.bot_stick = Vector2.INF
	hero.aim_at(null)
	var f := FileAccess.open(clip.path_join("fps.txt"), FileAccess.WRITE)
	f.store_string("%.3f" % (frames / secs))
	f.close()
	_check(frames >= 60 and secs >= CLIP_SECS, "CLIP PASS (%d frames over %.1f s saved for the build video)" % [frames, secs])


# ---------------------------------------------------------------- helpers

## Live tuning (DEV MENU -> TUNE): a slider moves every live node of its kind, and the value sticks.
func _tune_checks(ct: Node) -> void:
	var dm: Node = get_node("/root/DebugMenu")
	var Tune = preload("res://scripts/tune_panel.gd")
	dm.open()
	await _frames(5)
	await _click("TUNE")
	await _frames(10)
	var panel: Node = dm.tune_panel
	var sl: HSlider = panel.find_child("character3d__max_speed", true, false) if panel != null else null
	var cam_sl: HSlider = panel.find_child("camera_rig__distance", true, false) if panel != null else null
	var feel_sl: HSlider = panel.find_child("feel__stop_scale", true, false) if panel != null else null
	var was: float = ct.hero.max_speed
	if sl != null:
		sl.value = was + 1.5
	await _frames(3)
	_shot("tune_panel")
	var moved: bool = sl != null and absf(ct.hero.max_speed - (was + 1.5)) < 0.02
	var kept: bool = Tune.saved("character3d", "max_speed") != null
	var all_kinds: bool = cam_sl != null and feel_sl != null
	var shared: bool = "character3d.max_speed" in "\n".join(Tune.changed_lines(get_tree(), dm.tune_defaults))
	await _click("RESET TO CODE VALUES")
	await _frames(3)
	_check(moved and kept and shared and all_kinds and dm.tune_panel == null
		and is_equal_approx(ct.hero.max_speed, was) and Tune.saved("character3d", "max_speed") == null,
		"TUNE PASS (live sliders for hero, camera, feel; saved, shared, reset)")


## CONTINUE's very first drawn frame is the settled one (Vig, build 155): the camera is on Cain where the save left him,
## and nobody's mesh is still in its rest pose, arms out. At rest every bone the renderer holds is an identity.
func _first_frame_check() -> void:
	var save: Node = get_node("/root/Save")
	var was: String = save.path
	var trained := training_arena
	training_arena = false
	save.path = "user://autoplay_first.json"
	save.write({"where": "pews", "hp": 84, "realm": {"hero_at": [0.0, 0.0, -5.4], "studied": 19.7}})
	get_node("/root/Loader").go("res://scenes/game.tscn")
	while get_tree().current_scene == null or get_tree().current_scene.name != "Game":
		await RenderingServer.frame_pre_draw
	var game: Node = get_tree().current_scene
	var stiff := []
	for who: Node in get_tree().get_nodes_in_group("characters") + [game.arena.fox]:
		if _at_rest(who):
			stiff.append(str(who.name))
	var cam: Camera3D = game.arena.rig.cam
	var first := cam.global_position
	var at := cam.unproject_position(game.arena.hero.global_position) / get_viewport().get_visible_rect().size
	var plate: bool = game.pick_btn.visible
	var fox: Node3D = game.arena.fox
	var fox_far: float = fox.global_position.distance_to(game.arena.hero.global_position)
	var fox_on := cam.unproject_position(fox.global_position) / get_viewport().get_visible_rect().size
	await RenderingServer.frame_post_draw
	var ember := _ember_share(get_viewport().get_texture().get_image(), fox_on)
	await _shot("continue_first_frame")
	await _frames(20)
	var moved: float = cam.global_position.distance_to(first)
	_check(stiff.is_empty() and moved < 0.5 and at.x > 0.3 and at.x < 0.7 and at.y > 0.3 and at.y < 0.8 and not plate and fox_far < 2.0 and ember < 0.02,
		"FIRST FRAME PASS (CONTINUE opens on Cain, everyone posed; the camera then moves %.2f m; stiff: %s; the fox is %.1f m off, orange %.1f%%)" % [moved, stiff, fox_far, ember * 100.0])
	get_tree().change_scene_to_file("res://scenes/title.tscn")
	await _wait_scene("Title")
	await _frames(5)
	save.clear()
	save.path = was
	training_arena = trained
	get_tree().current_scene._build()
	await _frames(3)


## How much of the picture around a point is the rim light's flat orange. The fox once lit up whole.
func _ember_share(im: Image, on: Vector2) -> float:
	var half := im.get_height() / 7
	var mid := Vector2i(on * Vector2(im.get_size()))
	var hit := 0
	var seen := 0
	for y in range(maxi(mid.y - half, 0), mini(mid.y + half, im.get_height()), 2):
		for x in range(maxi(mid.x - half, 0), mini(mid.x + half, im.get_width()), 2):
			var c := im.get_pixel(x, y)
			seen += 1
			if c.r > 0.85 and c.g > 0.4 and c.g < 0.8 and c.b < 0.35:
				hit += 1
	return float(hit) / maxf(seen, 1.0)


func _at_rest(who: Node) -> bool:
	for m: MeshInstance3D in who.find_children("*", "MeshInstance3D", true, false):
		var ref := m.get_skin_reference()
		if ref == null:
			continue
		for i in RenderingServer.skeleton_get_bone_count(ref.get_skeleton()):
			if not RenderingServer.skeleton_bone_get_transform(ref.get_skeleton(), i).is_equal_approx(Transform3D.IDENTITY):
				return false
	return true     # nothing drawn from bones at all is no better


## A damaged profile, by real taps: LATER keeps it, PROGRESS FILE brings the card back, START FRESH twice sets it aside.
func _damaged_profile_check(title: Node) -> void:
	var prof: Node = get_node("/root/Profile")
	var was: String = prof.path
	prof.path = "user://autoplay_damaged.json"
	var f := FileAccess.open(prof.path, FileAccess.WRITE)
	f.store_string("{cut off")
	f.close()
	prof.load_profile()
	title.ProfileSheet.open(title, title._build)
	title._build()
	await get_tree().process_frame
	await _shot("progress_wont_open")
	await _click("LATER")
	var kept: bool = not prof.save() and FileAccess.get_file_as_string(prof.path) == "{cut off"
	await _click("PROGRESS FILE")
	await _click("START FRESH")
	await _shot("start_fresh_sure")
	await _click("TAP AGAIN")
	var aside: bool = FileAccess.get_file_as_string(prof.path + ".damaged") == "{cut off" and prof.save()
	_check(kept and aside and _find("PROGRESS FILE") == null, "DAMAGED PROGRESS PASS (LATER leaves the file as it is, START FRESH twice sets it aside)")
	prof.reset()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(prof.path + ".damaged"))
	prof.path = was
	prof.load_profile()


func _check(ok: bool, line: String) -> void:
	if ok:
		print(line)
	else:
		failed = true
		print("FAIL: " + line)


func _fail(step: String) -> void:
	print("AUTOPLAY FAIL " + step)
	get_tree().quit(1)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _wait_scene(node_name: String) -> void:
	for i in 600:
		var s := get_tree().current_scene
		if s != null and s.name == node_name:
			await _frames(2)
			return
		await _frames(1)
	_fail("scene " + node_name)


func _shot(name: String) -> void:
	if shots == "":
		return
	var dark := _dark
	_dark = 0
	RenderingServer.render_loop_enabled = true
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(shots.path_join("flow_%s.png" % name))
	_dark = dark
	RenderingServer.render_loop_enabled = _dark == 0


# ---------------------------------------------------------------- widescreen (Duff, Dec 22 2026)

## The project opens sideways, the canvas is wide, and a thumb can scroll a list that a wide screen
## is too short for: a real finger drag that starts ON a button moves the list and presses nothing.
func _wide_checks() -> void:
	var size := get_viewport().get_visible_rect().size
	var turned: int = ProjectSettings.get_setting("display/window/handheld/orientation", 0)
	if FileAccess.get_file_as_string("res://GAME_ORIENTATION").strip_edges().to_lower().begins_with("upright"):
		_check(turned in [DisplayServer.SCREEN_PORTRAIT, DisplayServer.SCREEN_SENSOR_PORTRAIT] and size.y > size.x,
			"UPRIGHT PASS (on record in GAME_ORIENTATION, canvas %dx%d)" % [size.x, size.y])
	else:
		_check(turned == DisplayServer.SCREEN_SENSOR_LANDSCAPE and size.x > size.y,
			"WIDE PASS (sensor landscape, canvas %dx%d)" % [size.x, size.y])
	var list := get_tree().root.find_child("List", true, false) as ScrollContainer
	var b := get_tree().root.find_child("vibration", true, false) as Button
	if list == null or b == null:
		_check(false, "THUMB SCROLL PASS (no settings list on screen)")
		return
	list.ensure_control_visible(b)
	await _frames(3)
	var was: String = b.text
	var from := list.scroll_vertical
	Input.emulate_touch_from_mouse = true      # only so Godot counts this computer as having a touchscreen
	await _drag(b.get_global_rect().get_center(), Vector2(0, -120))
	Input.emulate_touch_from_mouse = false
	await _frames(5)
	_check(list.scroll_vertical > from + 40 and b.text == was,
		"THUMB SCROLL PASS (list moved %d, nothing pressed)" % (list.scroll_vertical - from))
	list.scroll_vertical = 0
	await _frames(3)


## Sheets under a real finger, over the title's live menu: a sheet taller than the screen drags all the way to
## its last button, no drag presses anything, the last button works, and nothing behind a sheet ever hears a tap.
## Normal and biggest text, right- and left-handed.
func _sheet_touch_checks() -> void:
	var st: Node = get_node("/root/Settings")
	var keep := [st.get_value("text_size"), st.get_value("left_handed")]
	var title := get_tree().current_scene
	var scrolled := false                      # at least one of the four had to scroll, or this proved nothing
	Input.emulate_touch_from_mouse = true      # only so Godot counts this computer as having a touchscreen
	for text: int in [1, st.TEXT_SCALES.size() - 1]:
		for hand: bool in [false, true]:
			st.set_value("text_size", text)
			st.set_value("left_handed", hand)
			await _frames(4)
			var behind: Array[Button] = []
			var hits: Array[String] = []         # what got pressed behind the sheet
			for b: Button in title.find_children("*", "Button", true, false):
				if b.is_visible_in_tree() and not b.is_queued_for_deletion():
					behind.append(b)
					b.pressed.connect(func(): hits.append(b.text))
			# 1. The tall one: CONTROLS scrolls as a whole (the sheet's own SheetScroll).
			var box: VBoxContainer = preload("res://scripts/settings_sheet.gd").open_controls(title)
			await _frames(6)
			var sheet: Node = box.get_meta("sheet")
			var scroll := box.get_parent() as ScrollContainer
			var pressed: Array[String] = []      # what got pressed on it
			var last: Button = null
			for b: Button in box.find_children("*", "Button", true, false):
				b.pressed.connect(func(): pressed.append(b.text))
				last = b
			var last_name := last.text
			var tall := box.size.y > scroll.size.y + 1.0
			var drags := 0
			while drags < 15 and scroll.scroll_vertical < int(box.size.y - scroll.size.y) - 1:
				var from: Control = null
				for b: Button in box.find_children("*", "Button", true, false):   # start ON a button, low on the sheet
					if scroll.get_global_rect().has_point(b.get_global_rect().get_center()):
						from = b
				await _drag(from.get_global_rect().get_center(), Vector2(0, -150))
				await _frames(12)                  # let the fling run out
				drags += 1
			var reached := scroll.get_global_rect().grow(1).encloses(last.get_global_rect())
			var quiet := pressed.is_empty()
			await _touch(last.get_global_rect().get_center())
			await _frames(3)
			var closed := not is_instance_valid(sheet) or sheet.is_queued_for_deletion()
			# 2. A small one that leaves the menu in plain sight: taps on the menu go nowhere, and a press that
			# slides off its button is a change of mind.
			var small: VBoxContainer = UI_.sheet(title, 200)
			var ok := UI_.button("OK")
			var oks: Array[String] = []
			ok.pressed.connect(func(): oks.append("OK"))
			small.add_child(ok)
			await _frames(4)
			var in_sight := 0
			var panel: Rect2 = small.get_parent().get_parent().get_global_rect()
			for p: Vector2 in behind.map(func(b): return b.get_global_rect().get_center()):
				if not panel.has_point(p):
					in_sight += 1
					await _touch(p)
			if not hits.is_empty() or not is_instance_valid(ok):
				_check(false, "SHEET TOUCH PASS (a tap went through a sheet to %s)" % [hits])
				_fail("sheet lets taps through")       # the menu may have started a game: nothing after this means much
				return
			await _drag(ok.get_global_rect().get_center(), Vector2(0, 170))
			var slid_off := oks.is_empty()
			await _touch(ok.get_global_rect().get_center())
			var taps := oks.size()
			UI_.close_sheet(small)
			await _frames(3)
			scrolled = scrolled or drags > 0
			_check(tall == (drags > 0) and reached and quiet and pressed == ([last_name] as Array[String]) and closed
				and in_sight > 0 and hits.is_empty() and slid_off and taps == 1 and get_tree().current_scene == title,
				"SHEET TOUCH PASS (text %s, %s: %d drags to %s, nothing pressed on the way, %d menu buttons behind stayed quiet)" % [
					st.text_name(), "left-handed" if hand else "right-handed", drags, last_name, in_sight])
	_check(scrolled, "SHEET SCROLL PASS (a sheet taller than the screen was dragged to its end)")
	Input.emulate_touch_from_mouse = false
	st.set_value("text_size", keep[0])
	st.set_value("left_handed", keep[1])
	await _frames(4)


## The round buttons under two real fingers: one holds the stick from start to end, the other presses DODGE, SIGHT (just
## outside its edge), STRIKE and COUNTER.
func _two_thumbs(game: Node) -> void:
	var a: Node = game.arena
	Input.emulate_touch_from_mouse = true      # only so Godot counts this computer as having a touchscreen
	var heard: Array[String] = []
	var hear := func(kind: String, _v: Vector2): heard.append(kind)
	game.pad.gesture.connect(hear)
	var walk: Vector2 = game.stick.global_position + game.stick.home()
	_finger_at(0, walk, true)
	await _frames(2)
	var dodge0: int = a.dodges
	var at: Vector2 = game.dodge_btn.get_global_rect().get_center()
	_finger_at(1, at, true)
	await _frames(1)
	var landed: bool = a.dodges == dodge0 + 1
	await _shot("two_thumbs")
	_finger_at(1, at, false)
	await _secs(0.8)
	var side: Vector2 = game.sight_btn.get_global_rect().get_center() + Vector2(game.sight_btn.radius + 6.0, 0)
	var seen: Array[bool] = []
	for i in 2:
		_finger_at(1, side, true)
		await _frames(2)
		_finger_at(1, side, false)
		await _frames(2)
		seen.append(a.demon_sight)
	_finger_at(1, _pad_point(game), true)
	await _frames(2)
	_finger_at(1, _pad_point(game), false)
	await _frames(2)
	var tried: int = a.counters_tried
	_finger_at(1, game.counter_btn.get_global_rect().get_center(), true)
	await _frames(1)
	var countered: bool = a.counters_tried == tried + 1
	_finger_at(1, game.counter_btn.get_global_rect().get_center(), false)
	await _frames(2)
	var held: bool = game.stick.held()
	_finger_at(0, walk, false)
	Input.emulate_touch_from_mouse = false
	game.pad.gesture.disconnect(hear)
	_check(landed and countered and seen == ([true, false] as Array[bool]) and heard == (["light"] as Array[String]) and held and a.dodges == dodge0 + 1,
		"TWO THUMBS PASS (stick held: DODGE and COUNTER on landing, SIGHT on and off from just outside it, STRIKE heard %s)" % [heard])
	await _secs(0.8)


func _finger_at(finger: int, p: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = finger
	e.position = get_viewport().get_final_transform() * p
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()


## A finger tap, and a finger drag, at canvas points.
func _touch(p: Vector2) -> void:
	var w := get_viewport().get_final_transform() * p
	await _finger(w, true)
	await _finger(w, false)


func _drag(p: Vector2, by: Vector2) -> void:
	var t := get_viewport().get_final_transform()
	await _finger(t * p, true)
	for i in 10:
		var d := InputEventScreenDrag.new()
		d.position = t * (p + by * (i + 1) / 10.0)
		d.relative = t.basis_xform(by / 10.0)
		Input.parse_input_event(d)
		await _frames(1)
	await _finger(t * (p + by), false)


func _finger(p: Vector2, down: bool) -> void:
	var t := InputEventScreenTouch.new()
	t.position = p
	t.pressed = down
	Input.parse_input_event(t)
	await _frames(2)


# Why here (Nov 21 review): above `_find`'s doc comment, not between it and `func _find`.
## True when a visible Label shows exactly this text (Hunter M0: the title check).
func _has_label(text: String) -> bool:
	for l in get_tree().root.find_children("*", "Label", true, false):
		if l.is_visible_in_tree() and l.text == text:
			return true
	return false


## The visible, enabled button whose text starts with `prefix` (topmost sheet wins).
func _find(prefix: String) -> Button:
	var found: Button = null
	for b in get_tree().root.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and not b.disabled and b.text.begins_with(prefix) and not b.is_queued_for_deletion():
			found = b
	return found


func _click(prefix: String) -> void:
	var b := _find(prefix)
	if b == null:
		_fail("no button " + prefix)
		return
	await _click_node(b)


## The kill plays to its end: nothing but the picture on screen, every beat, then the buttons and EAT are back.
func _watch_kill(game: Node, method: String) -> void:
	var arena: Node3D = game.arena
	var k: Node = arena.kill_scene
	_check(k != null and k.cam.current and game.modulate.a == 0.0 and arena.call("context_label") == "",
		"KILL SCENE PASS (%s: the camera cuts in and the buttons step aside)" % method)
	if k == null:
		return
	var seen := {"beats": 0}
	k.over.connect(func(): seen.beats = k.beats_hit)
	var kind: String = k.kind
	var all: int = k.BEATS[kind].size()
	var shot: float = {"snap": 1.0, "hush": 1.4, "slam": 2.52, "heart": 2.5}[kind]
	var got := -1.0                        # stuck = the scene's own clock stands still. CI draws at a crawl, so a
	var until := 0                         # whole kill can take it over half a minute (build 184: 32 s and counting)
	while arena.kill_scene != null and (k.t > got or Time.get_ticks_msec() < until):
		if k.t > got:
			got = k.t
			until = Time.get_ticks_msec() + 30000
		if shot > 0.0 and k.t >= shot:
			shot = -1.0
			_shot("kill_" + kind)
		await get_tree().process_frame
	await _frames(2)
	_check(seen.beats == all and arena.rig.cam.current and game.modulate.a == 1.0 and arena.call("context_label") == "EAT"
		and arena.hero.is_physics_processing() and arena.hero.tree.active, "KILL SCENE OVER PASS (%s, %s: every blow, then EAT)" % [method, kind])
	var pools := arena.get_children().filter(func(n): return n is KillBlood and n.get_child_count() > 0).size()
	_check((pools > 0) == (method == "BRUTAL"), "KILL BLOOD PASS (%s: %s)" % [method, "a pool stays on the floor" if method == "BRUTAL" else "not a drop"])


func _skip_kill(game: Node) -> void:
	await get_tree().create_timer(0.5).timeout
	var was: bool = game.arena.kill_scene != null
	await _tap_at(get_viewport().get_visible_rect().get_center())
	_check(was and game.arena.kill_scene == null and game.arena.call("context_label") == "EAT", "KILL SCENE SKIP PASS (a tap ends it)")


## A real press held on a button until `done` is true (SCAVENGE is a hold since M9).
func _hold(prefix: String, secs := 4.0) -> void:
	var b := _find(prefix)
	if b == null:
		_fail("no button " + prefix)
		return
	var game := get_tree().current_scene
	var before: int = game.searches
	var p := b.get_global_rect().get_center()
	_mouse(p, true)
	var until := Time.get_ticks_msec() + int(secs * 1000.0)
	_draw(false)
	while game.searches == before and Time.get_ticks_msec() < until:
		await get_tree().process_frame
	_draw(true)
	_mouse(p, false)
	await _frames(2)


func _click_node(c: Control) -> void:
	if c == null:
		_fail("no node")
		return
	var sc := c.get_parent()
	while sc != null and not sc is ScrollContainer:
		sc = sc.get_parent()
	if sc != null:
		(sc as ScrollContainer).ensure_control_visible(c)
		await _frames(3)
	await _tap_at(c.get_global_rect().get_center())


## A real tap at a canvas point: converted to window pixels and sent through Input.
func _tap_at(p: Vector2) -> void:
	var w := get_viewport().get_final_transform() * p
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = w
		e.global_position = w
		Input.parse_input_event(e)
		await _frames(2)


# ---------------------------------------------------------------- M7: realms built from data

## One short visit to each data-built realm (docs/FULL_GAME_SCOPE.md, call 12: CI's autoplay stays a
## smoke test; the whole game is tools/fullrun.sh). Real taps on the context button and the sheets.
func _realm_checks() -> void:
	var profile: Node = get_node("/root/Profile")
	for id: String in ["quarry", "ballroom", "nursery", "price"]:
		profile.data.raid_pending = false
		profile.data.heat = 0
		for v in ["vesper", "gus", "rook", "ines", "hollis"].slice(0, {"quarry": 2, "ballroom": 2, "nursery": 4, "price": 5}[id]):
			LairRules.add_voice(profile.data, v)
		profile.save()
		get_node("/root/Save").write({"where": id})
		get_tree().change_scene_to_file("res://scenes/game.tscn")
		await _frames(4)
		await _wait_scene("Game")
		var game := get_tree().current_scene
		var arena = game.arena
		await _frames(12)
		var who: String = arena.boss_short()
		var up := id.to_upper()
		_check(game.where == id and arena.rules.config.boss.id == who.to_lower() and arena.fox != null and arena._foes.size() == arena.rules.config.foes.size(),
			"%s ENTRY PASS (%s, %d minions and Vig, built from data)" % [up, who, arena._foes.size()])
		await _shot(id + "_entry")
		get_node("/root/DebugMenu").god_mode = true
		arena.encounter_started = true
		arena.rules.engaged = true
		# Stand in front of the boss so the screenshot shows his silhouette and a minion.
		_place(arena.hero, arena.dummy.position + Vector3(0.8, 0.05, 2.0), PI)
		arena._foes[1].actor.position = arena.dummy.position + Vector3(-1.6, 0, 1.6)
		arena.rig.snap()
		arena._boss_cd = 0.0
		var until := Time.get_ticks_msec() + 4000
		_draw(false)
		while arena._boss_telegraph <= 0.0 and Time.get_ticks_msec() < until:
			await get_tree().process_frame
		_draw(true)
		_check(arena._boss_telegraph >= 0.5 and arena._warn.visible and arena._warn.text.length() > 2,
			"%s TELL PASS (%s warns with a shape and a name: %s)" % [up, who, arena._warn.text])
		await _shot(id + "_tell")
		if id == "quarry":
			await _occluder_check(arena)
			arena._rock_t = 0.05
			until = Time.get_ticks_msec() + 3000
			_draw(false)
			while arena._rocks.is_empty() and Time.get_ticks_msec() < until:
				await get_tree().process_frame
			_draw(true)
			var marked: bool = arena.get_node_or_null("RockMark") != null
			await _shot("quarry_rock_mark")
			until = Time.get_ticks_msec() + 5000
			_draw(false)
			while arena.rockfalls < 1 and Time.get_ticks_msec() < until:
				await get_tree().process_frame
			_draw(true)
			_check(marked and arena.rockfalls >= 1, "QUARRY ROCKFALL PASS (the ground is marked, then rock lands)")
		elif id == "nursery":
			# Stand still in the fight: drowsiness fills, the HUD warns, and sleep comes at 100.
			arena._boss_cd = 999.0
			arena.drowsy = 80.0
			until = Time.get_ticks_msec() + 5000
			_draw(false)
			while arena.asleep <= 0.0 and Time.get_ticks_msec() < until:
				await get_tree().process_frame
			_draw(true)
			await _frames(3)
			var said: bool = game.profile_label.text.contains("ASLEEP")
			await _shot("nursery_asleep")
			_check(arena.sleeps >= 1 and said, "NURSERY LULLABY PASS (standing still puts the hero to sleep; the HUD says ASLEEP)")
		elif id == "price":
			# OBJECTION voids a real swipe; a clause read in Furfur's cage gives LOOPHOLE on a real tap.
			arena._cancel_boss_attack()
			arena.rules.config.boss.phase_moves = [["objection"], ["objection"], ["objection"]]
			arena._boss_move_index = 0
			arena._boss_cd = 0.0
			until = Time.get_ticks_msec() + 6000
			_draw(false)
			while arena.void_time <= 0.0 and Time.get_ticks_msec() < until:
				await get_tree().process_frame
			_draw(true)
			arena._boss_cd = 999.0
			var voided_before: int = arena.specials_voided
			await _gus_swipe(game, Vector2.UP)
			await _frames(6)
			var voided: bool = arena.specials_voided > voided_before
			await _shot("price_objection")
			profile.data.clauses_read = 1
			arena.void_time = 6.0              # re-armed: a slow runner must not let it lapse before the tap (M8 review)
			await _frames(4)
			var offered: bool = game.pick_btn.visible and game.pick_btn.text == "LOOPHOLE"
			await _click_node(game.pick_btn)
			await _frames(4)
			_check(voided and offered and arena.loopholes == 1 and arena.void_time <= 0.0,
				"PRICE OBJECTION PASS (a real swipe is void; a real tap on LOOPHOLE overrules it)")
		else:
			var at: Vector3 = arena._mirrors[0].at
			_place(arena.hero, at + Vector3(1.3 if at.x < 0 else -1.3, 0.05, 0), PI)
			arena.rig.snap()
			arena._foes[0].actor.position = arena.hero.position + Vector3(0, 0, 1.2)
			await _frames(6)
			var offered: bool = game.pick_btn.visible and game.pick_btn.text == "SHATTER"
			await _shot("ballroom_mirror")
			var hp_before: float = arena._foes[0].hp
			await _click_node(game.pick_btn)
			await _frames(4)
			_check(offered and arena.mirrors_shattered == 1 and (arena._foes[0].dead or arena._foes[0].hp < hp_before),
				"BALLROOM MIRROR PASS (a real tap on SHATTER breaks it and cuts the duelist)")
		arena.debug_defeat()
		await _frames(10)
		if id == "price":
			await _finale_checks(game)
			continue
		await _click_node(game.pick_btn)                 # FINISH
		await _frames(8)
		await _shot(id + "_finish")
		if id == "quarry":
			KillScene._last["CLEAN"] = 0             # the other clean one: Vesper got the first
		await _click("CLEAN")
		if id == "quarry":
			await _watch_kill(game, "CLEAN")     # Rook is a quarter bigger than the clips were made for
		else:
			await _skip_kill(game)
		await _frames(8)
		await _click_node(game.pick_btn)                 # EAT
		await _frames(8)
		await _shot(id + "_voice")
		_check(profile.data.voices.has(who.to_lower()) and profile.data.trophies.has(who.to_lower()) and arena.portal_ready,
			"%s HUNT PASS (%s finished clean and eaten: trophy, voice, portal home)" % [up, who])
		await _click("CLOSE")
		await _frames(6)
	get_node("/root/DebugMenu").god_mode = false


## Price's desk -> the pick -> the ending -> the credits roll -> the title, all by real taps.
func _finale_checks(game: Node) -> void:
	var profile: Node = get_node("/root/Profile")
	var runs := int(profile.data.get("runs_finished", 0))
	profile.data.clauses_read = 3
	_place(game.arena.hero, game.arena.objective_position() + Vector3(0, 0.05, 0), PI)
	game.arena.rig.snap()
	await _frames(6)
	var offered: bool = game.pick_btn.visible and game.pick_btn.text == game.arena.DESK
	await _shot("price_desk")
	await _click_node(game.pick_btn)
	await _frames(6)
	await _shot("price_pick")
	await _click("TEAR IT UP")
	await _frames(6)
	await _shot("price_sure")
	await _click_node(get_tree().get_nodes_in_group("sheet").back().find_child("Yes", true, false))
	await _wait_scene("Ending")
	var ending := get_tree().current_scene
	await _frames(6)
	_check(offered and str(ending.ending.id) == "paid_in_full" and int(profile.data.runs_finished) == runs + 1 and not get_node("/root/Save").exists(),
		"PRICE DESK PASS (walk to the desk, TEAR IT UP, sure: that ending plays; the run is counted and the run save is gone)")
	await _shot("ending_title")
	var guard := 0
	while not ending.in_credits and guard < 12:
		guard += 1
		await _tap_at(Vector2(480, 420))
		await _frames(4)
		if guard == 2:
			await _shot("ending_card")
	await _frames(20)
	var rolling: bool = ending.in_credits and ending.get_node_or_null("Credits") != null
	await _shot("ending_credits")
	await _click("SKIP")
	await _wait_scene("Title")
	_check(rolling and get_tree().current_scene.name == "Title", "ENDING CREDITS PASS (taps go through the cards, the credits roll, SKIP returns to the title)")


func _casino_checks() -> void:
	var profile: Node = get_node("/root/Profile")
	profile.data.raid_pending = false
	profile.data.heat = 0
	LairRules.add_voice(profile.data, "vesper")
	profile.save()
	get_node("/root/Save").write({"where": "casino"})
	await _click("CONTINUE")
	await _wait_scene("Game")
	var game := get_tree().current_scene
	var arena = game.arena
	await _frames(12)
	_check(game.where == "casino" and arena.rules.config.boss.id == "gus" and arena.fox != null, "CASINO ENTRY PASS (Gus and Vig)")
	await _shot("casino_entry")
	get_node("/root/DebugMenu").god_mode = true
	arena.rng.seed = 42
	_place(arena.hero, Vector3(-5.0,0.05,3.0), PI)
	await _frames(5)
	await _click("SPIN SLOT")
	await _frames(4)
	_check(not arena._effect.is_empty() and arena._effect_time > 0, "CASINO SLOT PASS")
	await _shot("casino_slot")
	_place(arena.hero, Vector3(3,0.05,3), PI)
	await _frames(5)
	await _click("PICK UP")
	_check(arena.combat.weapon == "roulette_duster", "CASINO DUSTER PASS")
	await _casino_clear_foes(game)
	_check(arena._foes.all(func(f): return f.dead), "CASINO FOES PASS (real pad taps)")
	arena.encounter_started = true
	arena.rules.engaged = true
	arena._boss_cd = 0.0
	await _frames(3)
	_check(arena._boss_move == "double_or_nothing" and arena._warn.visible, "GUS TELEGRAPH PASS")
	await _shot("casino_gus_tell")
	arena._cancel_boss_attack()
	arena._boss_cd = 999.0
	await _fight_vesper_phase(game, 1)
	_check(arena.rules.boss_phase == 2, "GUS ALL IN PASS (phase one defeated with pad holds)")
	_place(arena.hero, arena.dummy.position + Vector3(0,0.05,3.5), PI)
	var dice_before: int = arena.dice_spawned
	var slots_before: int = arena.slot_rolls
	arena._boss_cd = 0.0
	await _frames(3)
	_check(arena._boss_move == "loaded_dice" and arena._slot_warning, "GUS DICE TELL PASS (phase two warns of slot activation)")
	var until := Time.get_ticks_msec()+5000
	_draw(false)
	while arena._boss_telegraph > 0 and Time.get_ticks_msec() < until:
		await get_tree().process_frame
	_draw(true)
	_check(arena.dice_spawned == dice_before + 3 and arena.slot_rolls == slots_before + 1 and arena._effect_time > 0, "GUS DICE PASS (projectiles and slot effect)")
	await _shot("casino_dice")
	arena._boss_cd = 0.0
	await _frames(3)
	_check(arena._counter_stance, "GUS HOUSE EDGE TELL PASS")
	await _face_dummy(arena)
	var before: float = arena.dummy_hp
	await _pad_tap(game)
	_check(arena.dummy_hp == before, "GUS HOUSE EDGE PASS (strike countered)")
	arena._cancel_boss_attack()
	arena._boss_cd = 999.0
	await _fight_vesper_phase(game, 2)
	await _frames(4)
	_check(arena.boss_defeated and arena.rules.boss_phase == 2, "GUS PHASE PASS")
	await _click("FINISH")
	await _click("CLEAN")
	await _skip_kill(game)
	await _click("EAT")
	await _click("CLOSE")
	_check(profile.data.voices.has("gus") and profile.data.trophies.has("gus"), "GUS REWARDS PASS")
	await _shot("casino_reward")
	await _click("PAUSE")
	await _click("QUIT TO TITLE")
	await _wait_scene("Title")
	_check(_find("CONTINUE  (THE CELLAR CASINO)") != null, "CASINO SAVE TITLE PASS")
	await _click("CONTINUE")
	await _wait_scene("Game")
	game = get_tree().current_scene
	arena = game.arena
	_check(arena.rules.eaten and arena.boss_defeated and profile.data.voices.has("gus"), "CASINO RESUME PASS")
	await _click("RETURN HOME")
	await _wait_scene("Game")
	game = get_tree().current_scene
	_check(game.where == "lair", "CASINO RETURN PASS")
	await _shot("casino_home")
	game.start_hunt("casino")
	await _wait_scene("Game")
	game = get_tree().current_scene
	arena = game.arena
	await _frames(8)
	_check(arena._vault_run and not profile.data.gus_debt_paid, "GUS GRUDGE PASS")
	await _casino_clear_foes(game)
	_check(arena._foes.all(func(f): return f.dead), "GUS VAULT DEFENDERS PASS")
	_place(arena.hero, Vector3(0,0.05,-6.5), PI)
	await _frames(5)
	await _click("ROB VAULT")
	_check(profile.data.gus_debt_paid, "GUS VAULT PASS")
	await _shot("casino_vault")
	LairRules.equip_voice(profile.data, 1, "gus")
	arena._apply_loadout()
	_check(arena.moves.specials.down.id == "voice_gus" and arena.moves.specials.toward.id == "voice_gus_dice" and arena.moves.specials.away.id == "voice_gus_edge", "GUS VOICE MOVES PASS (all three available after debt)")
	profile.save()
	await _click("RETURN HOME")
	await _wait_scene("Game")
	game = get_tree().current_scene
	game.start_hunt("pews")
	await _wait_scene("Game")
	game = get_tree().current_scene
	arena = game.arena
	await _frames(6)
	arena.encounter_started = true
	arena.rules.engaged = true
	arena._boss_cd = 999.0
	await _casino_clear_foes(game)
	# A horizontal target makes DOWN unambiguous, away/toward are target-relative.
	_place(arena.hero, arena.dummy.position + Vector3(1.1,0.05,0), -PI/2)
	arena.rig.snap()
	await _frames(3)
	await _gus_swipe(game,Vector2.DOWN)
	_check(arena.last_special.get("id","") == "voice_gus", "GUS VOICE COIN PASS (real DOWN swipe)")
	await _secs(0.7)
	await _face_dummy(arena)
	var hits_before: int = arena.hits_landed
	await _gus_swipe(game,arena.target_screen_dir().normalized())
	await _secs(0.7)
	_check(arena.last_special.get("id","") == "voice_gus_dice" and arena.hits_landed > hits_before, "GUS VOICE DICE PASS (real toward swipe, hit landed)")
	await _face_dummy(arena)
	await _gus_swipe(game,-arena.target_screen_dir().normalized())
	get_node("/root/DebugMenu").god_mode = false
	arena._iframes = 0.0
	var hp_before: int = arena.hp
	var boss_before: float = arena.dummy_hp
	arena._damage_hero(10,arena.dummy.global_position)
	_check(arena.last_special.get("id","") == "voice_gus_edge" and arena.hp == hp_before and arena.dummy_hp < boss_before, "GUS VOICE EDGE PASS (real away swipe counters incoming damage)")
	await _shot("gus_voice_edge")


func _casino_clear_foes(game: Node) -> void:
	var arena = game.arena
	for i in arena._foes.size():
		var foe: Dictionary = arena._foes[i]
		if foe.dead:
			continue
		# Stage health, then use the real strike pad and combat pipeline.
		foe.hp = 1.0
		var actor: Node3D = foe.actor
		for attempt in 5:
			if foe.dead:
				break
			var until := Time.get_ticks_msec() + 2500
			while not arena._free() and Time.get_ticks_msec() < until:
				await get_tree().process_frame
			_place(arena.hero,actor.position + Vector3(0,0.05,0.9),PI)
			arena.rig.snap()
			await _frames(3)
			await _pad_tap(game)
			foe = arena._foes[i]


func _gus_swipe(game: Node, direction: Vector2) -> void:
	var arena = game.arena
	var until := Time.get_ticks_msec() + 3000
	while not arena._free() and Time.get_ticks_msec() < until:
		await get_tree().process_frame
	var point := _pad_point(game)
	var end := point + direction * 120.0
	_mouse(point,true)
	_mouse(end,null)
	_mouse(end,false)
	await _frames(2)
