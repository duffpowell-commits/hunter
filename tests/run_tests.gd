extends SceneTree
## Rule tests, headless: godot --headless --path . --script tests/run_tests.gd
## Last line is "ALL PASS (N)" or "FAILED k of N". Add a test_* function for every rule.
## A new test only counts once you've seen it fail (break the code, watch it go red, restore).

const Config = preload("res://scripts/config.gd")
const UI = preload("res://scripts/ui.gd")
const Updater = preload("res://scripts/updater.gd")
const BugReport = preload("res://scripts/bug_report.gd")
const Combat = preload("res://scripts/combat.gd")
const GameData = preload("res://scripts/game_data.gd")
const SwipePad = preload("res://scripts/swipe_pad.gd")
const VirtualStick = preload("res://scripts/virtual_stick.gd")
const Arena = preload("res://scripts/arena.gd")
const C3DScript = preload("res://scripts/character3d.gd")
const Character3D = preload("res://scripts/character3d.gd")

var n := 0
var bad := 0


func _initialize() -> void:
	# With no screen to draw on, Godot sleeps 6.9 ms after every frame. That was most of CI's two minutes, and it made a
	# frame longer than the step _hurry asks for.
	OS.low_processor_usage_mode_sleep_usec = 1
	await process_frame   # autoloads are ready after the first frame
	for m in get_method_list():
		if m.name.begins_with("test_"):
			n += 1
			var before := bad
			await call(m.name)
			print(("ok   " if bad == before else "FAIL ") + m.name)
	print("ALL PASS (%d)" % n if bad == 0 else "FAILED %d of %d" % [bad, n])
	quit(1 if bad > 0 else 0)


func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("  failed: " + what)


func test_save_roundtrip() -> void:
	var save: Node = root.get_node("Save")
	save.path = "user://test_run.json"
	save.clear()
	check(not save.exists(), "no save at start")
	check(save.write({"level": 3, "score": 27, "lives": 1}), "write ok")
	var d: Dictionary = save.read()
	check(int(d.get("level")) == 3 and int(d.get("score")) == 27, "same values back")
	check(int(d.get("_version")) == save.VERSION, "version stamped")
	save.clear()
	check(not save.exists(), "cleared")
	save.path = "user://run.json"


func test_corrupt_save_is_ignored() -> void:
	var save: Node = root.get_node("Save")
	save.path = "user://test_bad.json"
	var f := FileAccess.open(save.path, FileAccess.WRITE)
	f.store_string("{not json")
	f.close()
	check(save.read().is_empty(), "garbage save reads as empty, no crash")
	save.clear()
	save.path = "user://run.json"


func test_settings_defaults_and_persist() -> void:
	var s: Node = root.get_node("Settings")
	s.reset_for_tests()
	for k in ["music", "sfx", "vibration", "gamma", "text_size", "invert_y", "sensitivity",
			"low_graphics", "left_handed", "subtitles", "high_contrast", "colorblind"]:
		check(s.DEFAULTS.has(k), "setting exists: " + k)
	s.set_value("music", 0.25)
	s.values["music"] = 0.9
	s.load_settings()
	check(absf(float(s.get_value("music")) - 0.25) < 0.001, "music volume saved to disk")
	var bus := AudioServer.get_bus_index("Music")
	check(bus > 0, "Music bus exists at boot")
	check(AudioServer.get_bus_index("SFX") > 0, "SFX bus exists at boot")
	check(absf(AudioServer.get_bus_volume_db(bus) - linear_to_db(0.25)) < 0.1, "music slider moves the bus")
	s.reset_for_tests()
	s.save_settings()


func test_text_scale_steps() -> void:
	var s: Node = root.get_node("Settings")
	s.values["text_size"] = 3
	check(UI.font_size(20) > 20, "large text is larger")
	s.values["text_size"] = 1
	check(UI.font_size(20) == 20, "normal is unchanged")


func test_colorblind_swaps_key_colors() -> void:
	var s: Node = root.get_node("Settings")
	s.values["colorblind"] = false
	var a := UI.key("good")
	s.values["colorblind"] = true
	check(UI.key("good") != a, "colorblind palette differs")
	s.values["colorblind"] = false


func test_touch_targets() -> void:
	check(UI.MIN_TOUCH >= 62, "min touch >= 48dp (~62 base units)")
	var b := UI.button("X")
	check(b.custom_minimum_size.y >= UI.MIN_TOUCH, "buttons use the minimum")
	b.free()


func test_updater_compare() -> void:
	check(Updater.is_newer(5, 4), "newer build offered")
	check(not Updater.is_newer(4, 4), "same build not offered")
	check(not Updater.is_newer(9, 0), "editor build (0) never offered")
	check(Updater.should_offer(6, 4, 5), "build newer than the one put off is offered")
	check(not Updater.should_offer(5, 4, 5), "LATER holds for that build")
	check(Updater.should_offer(5, 4, 0), "nothing put off: newer build offered")


func test_config_paths() -> void:
	check(Config.apk_name(false) == "hunter.apk", "a player's app updates itself with the players' app (%s)" % Config.apk_name(false))
	check(Config.apk_name(true) == "hunter-dev.apk" and Config.apk_name() == Config.apk_name(OS.is_debug_build()), "and one with the DEV MENU with its own kind (%s)" % Config.apk_name())
	check(Config.release_url().begins_with("https://github.com/") and Config.release_url().ends_with("/releases/download/dev/"), "release url")


## Hunter M0 (docs/BUILD_SPEC.md hard rules): named Hunter, wide 1280x720 (Dec 22 2026; upright before), canvas_items stretch,
## expand aspect, Compatibility renderer, engine 4.6. Why (Nov 21): these were the copy's only
## edits to the starter's settings, so a later copy or merge must not undo them silently.
func test_hunter_project_settings() -> void:
	var g := func(k: String): return ProjectSettings.get_setting(k)
	check(g.call("application/config/name") == "Hunter", "config/name is Hunter")
	check(int(g.call("display/window/size/viewport_width")) == 1280 and int(g.call("display/window/size/viewport_height")) == 720, "base canvas 1280x720")
	check(int(g.call("display/window/handheld/orientation")) == DisplayServer.SCREEN_SENSOR_LANDSCAPE,
		"sensor landscape: sideways with auto-rotate off, both ways round")
	check(g.call("display/window/stretch/mode") == "canvas_items", "canvas_items stretch")
	check(g.call("display/window/stretch/aspect") == "expand", "expand aspect")
	check(is_equal_approx(float(g.call("display/window/stretch/scale")), 1.3333), "UI scale keeps the UI canvas's short side at 540 (touch rule)")
	check(g.call("rendering/renderer/rendering_method") == "gl_compatibility" and g.call("rendering/renderer/rendering_method.mobile") == "gl_compatibility", "Compatibility renderer")
	check("4.8" in PackedStringArray(g.call("application/config/features")), "engine 4.8")
	check(Config.FALLBACK_REPO == "duffpowell-commits/hunter", "updater points at the hunter repo")


func test_bug_report_text() -> void:
	var t := BugReport.report_text("it broke", self)
	check(t.begins_with("it broke"), "note first")
	check("build:" in t and "device:" in t, "build + device added")
	check(BugReport.issue_url(t).contains("/issues/new?"), "issue link")


# ---------------------------------------------------------------- house standards (GROK_STANDARDS.md)

## 11. Every game action works on keyboard AND gamepad, and remaps survive a restart.
func test_controls_keyboard_and_pad() -> void:
	var c: Node = root.get_node("Controls")
	for a in c.ACTIONS:
		var has_key := false
		var has_pad := false
		for e in InputMap.action_get_events(a):
			has_key = has_key or e is InputEventKey
			has_pad = has_pad or c.is_pad(e)
		check(has_key and has_pad, a + " has a key and a pad input")
	var k := InputEventKey.new()
	k.physical_keycode = KEY_G
	c.rebind("attack", k)
	var fresh: Node = load("res://scripts/controls.gd").new()
	fresh._load()
	check(fresh._custom.has("attack") and (fresh._custom.attack.key as InputEventKey).physical_keycode == KEY_G, "remap saved and loaded")
	fresh.free()
	c.reset()
	check(not InputMap.action_has_event("attack", k), "reset restores defaults")


## 9 + 12. Stats stay on the phone unless the player opts in AND an endpoint is set; a run that
## didn't close cleanly is spotted next launch.
func test_telemetry_offline_and_crash_flag() -> void:
	var t: Node = root.get_node("Telemetry")
	check(not t.allowed(), "nothing is sent by default")
	var before: int = t.events().size()
	t.event("unit_test", {"x": 1})
	check(t.events().size() == before + 1, "event kept locally")
	var f := FileAccess.open(t.RUN_FLAG, FileAccess.WRITE)
	f.store_string("Game v0.1.0")
	f = null
	var fresh: Node = load("res://scripts/telemetry.gd").new()
	root.add_child(fresh)
	check(fresh.crashed_last_run, "unclean exit detected")
	fresh.clean_exit()
	check(not FileAccess.file_exists(t.RUN_FLAG), "clean exit clears the flag")
	fresh.queue_free()
	var http := 0
	for n in root.find_children("*", "HTTPRequest", true, false):
		if t.is_ancestor_of(n):
			http += 1
	check(http == 0, "no network request without consent")


## 8. Portable assets: every model is glTF on the standard humanoid skeleton and listed in SOURCES.
func test_models_portable() -> void:
	var sources := FileAccess.get_file_as_string("res://assets/models/SOURCES.md")
	var d := DirAccess.open("res://assets/models")
	var count := 0
	for f in d.get_files():
		if f.ends_with(".import") or f.ends_with(".md"):
			continue
		count += 1
		check(f.ends_with(".glb") or f.ends_with(".gltf"), f + " is glTF")
		check(f in sources, f + " listed in SOURCES.md")
		var scene: Node = (load("res://assets/models/" + f) as PackedScene).instantiate()
		var sk := scene.find_children("*", "Skeleton3D", true, false)
		check(sk.size() == 1, f + " has one skeleton")
		if sk.size() == 1:
			for b in ["pelvis", "spine_01", "Head", "thigh_l", "calf_l", "foot_l", "upperarm_r", "hand_r"]:
				check((sk[0] as Skeleton3D).find_bone(b) >= 0, f + " has bone " + b)
			_check_model_scale(f, scene as Node3D, sk[0] as Skeleton3D)
		scene.free()
	check(count > 0, "models found")


## Normalised import: 1 unit = 1 m, root scale 1, feet on y = 0, same facing as the mannequin
## (glTF +Z forward; Character3D turns it). Catches 100x centimetre roots and floating feet.
func _check_model_scale(f: String, root: Node3D, sk: Skeleton3D) -> void:
	check(root.scale.is_equal_approx(Vector3.ONE), f + " root scale is 1")
	var xf := Transform3D.IDENTITY
	var n: Node = sk
	while n != null:
		if n is Node3D:
			xf = (n as Node3D).transform * xf
		n = n.get_parent()
	var head := (xf * sk.get_bone_global_rest(sk.find_bone("Head"))).origin
	var foot := (xf * sk.get_bone_global_rest(sk.find_bone("foot_l"))).origin
	var toe_i := sk.find_bone("ball_l")
	var toe := (xf * sk.get_bone_global_rest(toe_i)).origin if toe_i >= 0 else foot
	check(head.y > 1.2 and head.y < 2.2, f + " is human height in metres (head at %.2f)" % head.y)
	check(minf(toe.y, foot.y) > -0.05 and minf(toe.y, foot.y) < 0.12, f + " feet on y = 0 (%.2f)" % minf(toe.y, foot.y))
	check(toe_i < 0 or toe.z > foot.z, f + " faces +Z like the mannequin")


## Texture imports are explicit: colour maps are sRGB and never normal maps; only *_n / *_normal
## files may be normal maps. (Godot's "detect" setting can flip a colour map to a normal map.)
func test_texture_imports_explicit() -> void:
	for path: String in _files("res://assets", [".png.import", ".jpg.import", ".jpeg.import", ".webp.import"]):
		var cfg := ConfigFile.new()
		if cfg.load(path) != OK:
			continue
		var base: String = path.get_file().get_basename().get_basename()
		var is_normal: bool = base.ends_with("_n") or base.ends_with("_normal")
		var nm: int = cfg.get_value("params", "compress/normal_map", 0)
		check(nm == (1 if is_normal else 2), "%s normal_map is %s (set it, don't detect)" % [path, "on" if is_normal else "off"])


func _files(dir: String, ends: Array) -> Array:
	var out := []
	var d := DirAccess.open(dir)
	if d == null:
		return out
	for f in d.get_files():
		for e in ends:
			if f.ends_with(e):
				out.append(dir + "/" + f)
	for sub in d.get_directories():
		out.append_array(_files(dir + "/" + sub, ends))
	return out


## Phone textures: 3D textures import as ETC2/ASTC (the VRAM formats Android phones read directly).
func test_mobile_texture_compression() -> void:
	check(ProjectSettings.get_setting("rendering/textures/vram_compression/import_etc2_astc", false),
		"ETC2/ASTC texture compression is on for phones")


## Atlases: a sheet + json made by tools/pack_atlas.py hands back the right piece.
func test_atlas_regions() -> void:
	var Atlas = preload("res://scripts/atlas.gd")
	var t: AtlasTexture = Atlas.tex("res://tests/fixtures/atlas_demo", "coin")
	check(t != null and t.region == Rect2(26, 0, 16, 16), "coin region read from the json")
	if t != null:
		var c := t.atlas.get_image().get_pixel(26 + 8, 8)
		check(c.r > 0.85 and c.g > 0.7 and c.b < 0.3, "coin pixel is gold (%s)" % c)
	check(Atlas.names("res://tests/fixtures/atlas_demo").size() == 3, "three images in the sheet")
	check(Atlas.tex("res://tests/fixtures/atlas_demo", "coin") == t, "atlas pieces are cached")


## Quality tiers: LOW sets low graphics + a smaller 3D render, HIGH undoes it, the pick is saved.
func test_quality_tiers() -> void:
	var Q = preload("res://scripts/quality.gd")
	var st: Node = root.get_node_or_null("Settings")
	check(st != null, "Settings autoload present")
	if st == null:
		return
	Q.apply(self, 0)
	check(st.get_value("low_graphics") == true and st.get_value("tier") == 0 and is_equal_approx(root.scaling_3d_scale, 0.7), "LOW applies")
	Q.apply(self, 2)
	check(st.get_value("low_graphics") == false and st.get_value("tier") == 2 and is_equal_approx(root.scaling_3d_scale, 1.0), "HIGH applies")
	check(Q.NAMES.size() == 3 and Q.SCALE.size() == 3, "three tiers")


## The rulebook stays split: every standards/ file is listed in the GROK_STANDARDS.md index,
## every link in the index exists, and no topic file grows past 60 lines (load only what you need).
func test_standards_index() -> void:
	var index := FileAccess.get_file_as_string("res://GROK_STANDARDS.md")
	check(index.length() > 0, "GROK_STANDARDS.md index exists")
	var d := DirAccess.open("res://standards")
	check(d != null, "standards/ folder exists")
	if d == null:
		return
	var count := 0
	for f in d.get_files():
		if not f.ends_with(".md"):
			continue
		count += 1
		check(("standards/" + f) in index, f + " is listed in the index")
		var lines := FileAccess.get_file_as_string("res://standards/" + f).split("\n").size()
		check(lines <= 60, "%s is short (%d lines)" % [f, lines])
	check(count >= 10, "topic files present")
	for m in RegEx.create_from_string("\\((standards/[^)]+)\\)").search_all(index):
		check(FileAccess.file_exists("res://" + m.get_string(1)), m.get_string(1) + " exists")


## Your own music: GAME MUSIC off mutes only the Music bus; sound effects keep playing. On iPhone
## the game mixes with other apps' audio. (Android: Godot never grabs audio focus, so Spotify etc.
## keep playing; never add a plugin that does.)
func test_play_your_own_music() -> void:
	var s: Node = root.get_node("Settings")
	var music := AudioServer.get_bus_index("Music")
	var sfx := AudioServer.get_bus_index("SFX")
	s.set_value("game_music", false)
	check(AudioServer.is_bus_mute(music) and not AudioServer.is_bus_mute(sfx), "GAME MUSIC off mutes music only")
	s.set_value("game_music", true)
	check(not AudioServer.is_bus_mute(music), "GAME MUSIC on brings it back")
	check(ProjectSettings.get_setting("audio/general/ios/mix_with_others", false), "iPhone mixes with other apps' music")


## Battery saver: paused/menu/idle = 30 fps, background = 5 fps + low-processor, play = full speed.
func test_battery_saver_states() -> void:
	var b: Node = root.get_node("Battery")
	b.set_state("saver")
	check(Engine.max_fps == 30, "saver caps at 30 fps")
	b.set_state("background")
	check(Engine.max_fps == 5 and OS.low_processor_usage_mode, "background drops to 5 fps, low-processor mode")
	b.set_state("play")
	check(Engine.max_fps == 60 and not OS.low_processor_usage_mode, "play is full speed")


## 7. Coach hints are short (no text walls).
func test_coach_hints_short() -> void:
	var re := RegEx.create_from_string('Coach\\.teach\\([^,]+,\\s*"[^"]+",\\s*"([^"]+)"')
	for f in ["res://scripts/character_test.gd", "res://scripts/game.gd"]:
		if not FileAccess.file_exists(f):
			continue
		for m in re.search_all(FileAccess.get_file_as_string(f)):
			check(m.get_string(1).split(" ", false).size() <= 4, "hint '%s' is 4 words or fewer" % m.get_string(1))


func test_tune_saves_applies_and_reports() -> void:
	var Tune = preload("res://scripts/tune_panel.gd")
	var feel: Node = root.get_node("Feel")
	var dm: Node = root.get_node("DebugMenu")
	Tune.clear()
	check(feel.is_in_group("tunable") and "feel" in Tune.kinds(self), "Feel is tunable")
	check(dm.tune_defaults.get("feel.shake_scale") == 1.0, "code value remembered")
	Tune.save_value("feel", "shake_scale", 2.0)
	feel.shake_scale = 1.0
	Tune.apply(feel)
	check(is_equal_approx(feel.shake_scale, 2.0), "saved value applied")
	var lines: PackedStringArray = Tune.changed_lines(self, dm.tune_defaults)
	check("feel.shake_scale = 2.0 (code 1.0)" in lines, "changed value reported: %s" % [lines])
	check("labels=tuning" in Tune.share_url("x"), "share link files a tuning issue")
	Tune.clear()
	feel.shake_scale = 1.0
	check(Tune.saved("feel", "shake_scale") == null, "reset clears saved values")


# ---------------------------------------------------------------- Hunter M1 (docs/BUILD_SPEC.md)
# Why (Nov 21): one rule test per M1 feature; the autoplay bot proves the same features in play.

func _combat() -> Combat:
	return Combat.new(GameData.load_json("moves"), GameData.load_json("weapons"))


## Tap, tap, tap = the L, L, L string; only the third knocks back (power >= 0.5).
func test_light_string() -> void:
	var c := _combat()
	var a := c.light()
	var b := c.light()
	var h := c.light()
	check(a.index == 0 and b.index == 1 and h.index == 2, "three taps walk the string")
	check(float(a.power) < 0.5 and float(b.power) < 0.5 and float(h.power) >= 0.5, "third hit knocks back")
	check(float(a.damage) == 8.0, "light = 8 damage")
	c.tick(c.string_gap + 0.1)
	check(c.light().index == 0, "a slow tap restarts the string")


## Hold and release = heavy: 20 damage, guard break.
func test_heavy() -> void:
	var h := _combat().heavy()
	check(float(h.damage) == 20.0 and h.get("guard_break", false) and h.kind == "heavy", "heavy = 20, guard break")


## A special swiped within 0.35 s of a landed hit cancels into it for +25 %; specials cool down.
func test_special_cancel() -> void:
	var c := _combat()
	c.land(c.light())
	var s := c.special("toward")
	c.commit(s)
	check(s.cancel and is_equal_approx(float(s.damage), 20.0 * 1.25), "cancel bonus inside the window")
	check(c.special("toward").is_empty(), "cooldown blocks a repeat")
	c.tick(1.0)
	var u := c.special("up")
	check(not u.cancel and float(u.damage) == 25.0, "no bonus outside the window")
	for d in ["up", "down", "toward", "away"]:
		check(c.moves.specials.has(d), "special for swipe " + d)
	# Review of 95847e0: the bonus is for the first special in a window, and asking spends nothing.
	c = _combat()
	c.land(c.light())
	var first := c.special("toward")
	c.commit(first)
	check(first.cancel and not c.special("away").cancel, "only the first special in a window gets +25%")
	c = _combat()
	c.special("down")                       # refused: never committed
	check(not c.special("down").is_empty(), "a refused special doesn't spend its cooldown")
	c.commit(c.special("down"))
	check(c.special("down").is_empty(), "a started special does")


## Every landed hit counts; the counter drops after the gap or when the hero is hit.
func test_combo_counter() -> void:
	var c := _combat()
	for i in 3:
		c.land(c.light())
	check(c.combo == 3, "three hits = 3")
	c.tick(c.combo_gap + 0.05)
	check(c.combo == 0, "resets after the gap")
	c.land(c.light())
	c.drop_combo()
	check(c.combo == 0, "getting hit drops it")


## The pipe: 8 durability (4 until the Nov 26 free-flow pass), each hit costs 1, the next hit at 0 breaks it for x2.5 and a big knockback.
func test_weapon_breaks() -> void:
	var c := _combat()
	check(c.pick_up("pipe") and c.weapon == "pipe", "picked up")
	var w: Dictionary = c.weapons.pipe
	check(int(w.durability) >= 3 and int(w.durability) <= 10, "durability 3-10 (spec, raised Nov 26)")
	check(c.light().action == "slash_a", "armed swings use the weapon clips")
	for i in int(w.durability):
		var r := c.land({"kind": "light", "damage": 8, "power": 0.3})
		check(not r.broke and float(r.damage) == 8.0 + float(w.damage_bonus), "hit %d spends durability" % (i + 1))
	check(c.durability == 0 and c.weapon == "pipe", "spent, still held")
	var last := c.land({"kind": "light", "damage": 8, "power": 0.3})
	check(last.broke and is_equal_approx(float(last.damage), (8.0 + float(w.damage_bonus)) * 2.5) and float(last.power) >= 1.0, "break = x2.5, big knockback")
	check(c.weapon == "", "unarmed after the break")


## Pad gestures and swipe directions, without a screen.
func test_pad_gestures() -> void:
	check(SwipePad.classify(0.1, Vector2(5, 0), 9.0) == "light", "tap = light")
	check(SwipePad.classify(0.1, Vector2.ZERO, 0.15) == "dodge", "double-tap = dodge")
	check(SwipePad.classify(0.4, Vector2(10, 0), 9.0) == "heavy", "hold 0.3 s = heavy")
	check(SwipePad.classify(0.15, Vector2(0, -90), 9.0) == "swipe", "drag = swipe")
	var to := Vector2(0, -200)          # dummy straight up the screen
	check(Combat.swipe_dir(Vector2(0, -80), to) == "toward", "swipe at the target = toward")
	check(Combat.swipe_dir(Vector2(0, 80), to) == "away", "swipe from it = away")
	var side := Vector2(200, 0)         # dummy to the right
	check(Combat.swipe_dir(Vector2(0, -80), side) == "up" and Combat.swipe_dir(Vector2(0, 80), side) == "down", "up / down")


func test_virtual_stick() -> void:
	check(VirtualStick.stick_vector(Vector2(100, 100), Vector2(145, 100)).is_equal_approx(Vector2(0.5, 0)), "half push = 0.5")
	check(is_equal_approx(VirtualStick.stick_vector(Vector2.ZERO, Vector2(0, 500)).length(), 1.0), "capped at 1")


## Content is data, and the data ships in the APK.
func test_data_files_ship() -> void:
	for f in ["moves", "enemies", "weapons"]:
		check(not GameData.load_json(f).is_empty(), "data/%s.json loads" % f)
	var e: Dictionary = GameData.load_json("enemies").dummy
	check(float(e.telegraph) >= 0.5, "enemy telegraph >= 0.5 s (spec)")
	check(int(GameData.load_json("moves").player.hp) == 100, "player HP 100")
	var cfg := ConfigFile.new()
	cfg.load("res://export_presets.cfg")
	check("data/*.json" in str(cfg.get_value("preset.0", "include_filter", "")), "export includes data/*.json")


## Save v1 (Orb Catch) still loads in Hunter.
func test_save_migrates_v1() -> void:
	var save: Node = root.get_node("Save")
	save.path = "user://test_v1.json"
	var f := FileAccess.open(save.path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"level": 3, "score": 7, "lives": 2, "_version": 1}))
	f.close()
	var d: Dictionary = save.read()
	check(int(d.get("_version", 0)) == 6 and int(d.get("hp", 0)) == 100 and not d.has("lives") and int(d.level) == 3 and d.get("realm") == {} and not d.has("pews") and d.get("where") == "pews", "v1 -> v4")
	save.clear()
	save.path = "user://run.json"


func test_save_migrates_v2() -> void:
	var save: Node = root.get_node("Save")
	var base := {"level": 3, "score": 7, "hp": 48, "_version": 2}
	var migrated: Dictionary = save._migrate(base.duplicate())
	check(migrated._version == 6 and migrated.hp == 48 and migrated.level == 3
		and migrated.score == 7 and migrated.get("realm") == {}, "v2 arena save keeps progress")
	base["pews"] = {"phase": 2, "boss_hp": 39}
	migrated = save._migrate(base.duplicate(true))
	check(migrated._version == 6 and migrated.realm == base.pews, "v2 Pews preview keeps encounter")


## The arena: ink look on every surface, the 50-degree camera, the hero's rim, tunable.
func test_arena_setup() -> void:
	var a := Arena.new()
	root.add_child(a)
	await process_frame
	check(is_equal_approx(a.rig.pitch_deg, 50.0), "camera 50 degrees down")
	check(a.hero_body.mesh.is_visible_in_tree() and a.hero_body.form == "human", "Cain wears his own body")
	var inked := 0
	var all := 0
	for m in a.find_children("*", "MeshInstance3D", true, false):
		if m.get_parent() is StaticBody3D:
			all += 1
			var mat := (m as MeshInstance3D).material_override as ShaderMaterial
			if mat != null and mat.shader.resource_path.ends_with("toon.gdshader") and mat.next_pass != null:
				inked += 1
	check(all > 0 and inked == all, "toon + outline on every arena surface (%d/%d)" % [inked, all])
	check(a.is_in_group("tunable") and a.TUNE.has("enemy_telegraph"), "arena numbers are TUNE sliders")
	check(a.hero.actions.has("heavy") and a.hero.actions.has("lunge"), "Hunter clips added to Character3D")
	a.queue_free()
	await process_frame


## Dec 17 animation pass: every clip in data/anim_combat_set.json (UAL 1, UAL 2 and the retargeted
## KayKit set) plays on Cain's rig: every track lands on a real bone, the pose moves, nothing goes
## NaN, and he stays upright and on his feet except where the clip means to fall (death, dodge, hit).
func test_combat_set_plays_on_cain() -> void:
	var set_data := GameData.load_json("anim_combat_set")
	set_data.erase("_why")
	for role in ["idle", "locomotion", "strike_combo", "heavy_finisher", "block", "sneak", "dodge_roll",
			"hit_reaction", "death", "spellcast"]:
		check(set_data.has(role) and (set_data[role] as Array).size() > 0, "combat set has " + role)
	var a := Arena.new()
	root.add_child(a)
	await process_frame
	var cain: Character3D = a.hero
	var ap := cain.anim
	var sk := cain.skeleton
	cain.tree.active = false
	var pelvis := sk.find_bone("pelvis")
	var head := sk.find_bone("Head")
	var foot := sk.find_bone("foot_l")
	var kaykit := 0
	for role in set_data:
		for clip in set_data[role]:
			if not ap.has_animation(clip):
				check(false, "%s: clip %s is on Cain's AnimationPlayer" % [role, clip])
				continue
			if str(clip).begins_with("kaykit/"):
				kaykit += 1
			var anim := ap.get_animation(clip)
			var stray := 0
			for t in anim.get_track_count():
				var path := anim.track_get_path(t)
				var node := ap.get_node(ap.root_node).get_node_or_null(NodePath(path.get_concatenated_names()))
				if node != sk or sk.find_bone(str(path.get_concatenated_subnames())) < 0:
					stray += 1
			check(stray == 0, "%s: all %d tracks of %s hit Cain's bones (%d stray)" % [role, anim.get_track_count(), clip, stray])
			ap.play(clip)
			var poses: Array[Quaternion] = []
			var upright := true
			var finite := true
			var lowest := INF                  # lowest foot over the clip (runs have a flight phase)
			for k in 5:
				ap.seek(anim.length * k / 4.0, true)
				var hp := sk.get_bone_global_pose(head).origin
				var pp := sk.get_bone_global_pose(pelvis).origin
				var arm := sk.get_bone_pose_rotation(sk.find_bone("upperarm_r"))
				poses.append(arm * sk.get_bone_pose_rotation(sk.find_bone("thigh_l")))
				finite = finite and hp.is_finite() and pp.is_finite() and arm.is_finite()
				var low_foot := minf(sk.get_bone_global_pose(foot).origin.y, sk.get_bone_global_pose(sk.find_bone("foot_r")).origin.y)
				lowest = minf(lowest, low_foot)
				if k == 0 and not role in ["death", "dodge_roll", "hit_reaction", "sneak"]:
					upright = upright and hp.y > pp.y + 0.3
			var moved := false
			for k in range(1, poses.size()):
				moved = moved or poses[k].angle_to(poses[0]) > 0.02
			check(finite, "%s: %s gives a finite pose" % [role, clip])
			check(upright, "%s: %s starts upright, head over hips" % [role, clip])
			check(lowest > -0.15 and lowest < 0.25, "%s: %s puts a foot on the ground, not through it (%.2f)" % [role, clip, lowest])
			check(moved or role == "idle", "%s: %s moves Cain's limbs" % [role, clip])
			ap.stop()
	check(kaykit >= 10, "retargeted KayKit clips in the set (%d)" % kaykit)
	a.queue_free()
	await process_frame
	# A KayKit clip also runs through Character3D's own AnimationTree as a one-shot action.
	var c := Character3D.new()
	c.extra_actions = {"kick": "kaykit/Melee_Unarmed_Attack_Kick", "block": "kaykit/Melee_Block"}
	root.add_child(c)
	await process_frame
	c.act("kick")
	# The tree advances in _physics_process, and a fast frame can hold no physics tick at all.
	await physics_frame
	await physics_frame
	check(c.is_acting("kick"), "Cain's tree plays the retargeted kick as an action")
	c.queue_free()
	await process_frame


## Dec 22, 2026 (Duff on the combat film: "Fix all seven"). Real ticks, not render frames.
func _ticks(k: int) -> void:
	for i in k:
		await physics_frame


## The move tests watch real seconds of moves go by. On: up to four times as fast, with the step the game has
## (1/60 s) and never more than one of them in a frame, so nothing they look at is skipped however slow the machine.
## `most`: a test that turns the crank itself (nothing in it reads a frame's real length) can go faster than four.
func _hurry(on: bool, most := 4) -> void:
	var fast := most if on else 1
	Engine.time_scale = fast
	Engine.physics_ticks_per_second = 60 * fast
	Engine.max_physics_steps_per_frame = 1 if on else 8
	root.get_node("Battery").set_process(not on)      # nobody touches the screen here, and its saver would cap this at 30 fps
	Engine.max_fps = 0 if on else ProjectSettings.get_setting("application/run/max_fps", 0)


## Layout tests await a frame so containers settle; nothing in them is timed, so don't wait out the 60 fps cap (CI gives
## every test together two minutes). Say _uncap(false) before the test ends.
func _uncap(on: bool) -> void:
	Engine.max_fps = 0 if on else ProjectSettings.get_setting("application/run/max_fps", 0)


## A real press and release at a canvas point, through the viewport's own input.
func _tap(at: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = at
		e.global_position = at
		root.push_input(e, true)
	await process_frame


## A hero on a floor, ticked by the engine, for the move tests below.
func _fighter() -> Character3D:
	_hurry(true)
	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = 1 | 2
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(60, 1, 60)
	shape.shape = box
	shape.position.y = -0.5
	floor_body.add_child(shape)
	root.add_child(floor_body)
	var c := Character3D.new()
	var clips: Dictionary = GameData.load_json("moves").clips.duplicate()
	clips.erase("_why")
	clips.merge({"kick": "cain/Kick", "block": "cain/Block"})
	c.extra_actions = clips
	root.add_child(c)
	c.set_meta("floor", floor_body)
	return c


func _free_fighter(c: Character3D) -> void:
	_hurry(false)
	c.get_meta("floor").queue_free()
	c.queue_free()
	await process_frame


## A bone of the pose the tree made, from where the body stands, turned so +z is where it faces.
func _bone(c: Character3D, bone: String) -> Vector3:
	var sk := c.skeleton
	return c.model.global_transform.affine_inverse() * (sk.global_transform * sk.get_bone_global_pose(sk.find_bone(bone))).origin


## Fix 1: on the tick a hit counts, the fist (or claw) is out, for every strike in moves.json and for
## an enemy's swing. It used to be still in the guard, up to 0.2 s early.
func test_blow_is_out_when_the_hit_counts() -> void:
	var moves: Dictionary = GameData.load_json("moves")
	var c := _fighter()
	await _ticks(10)
	for m in [[moves.light[0], "hand_l"], [moves.light[1], "hand_r"], [moves.light[2], "hand_r"], [moves.heavy, "hand_r"]]:
		var hit_at := float(m[0].hit_at)
		c.act(m[0].action, hit_at)
		var n_hit := int(ceil(hit_at * 60.0 - 0.001))
		var at_hit := 0.0
		var best := -1.0
		for i in 40:
			await physics_frame
			var z := _bone(c, m[1]).z
			best = maxf(best, z)
			if i + 1 == n_hit or i == n_hit:
				at_hit = maxf(at_hit, z)
		check(at_hit > best * 0.85, "%s: fist out %.2f of %.2f m when it hits" % [m[0].id, at_hit, best])
		c.stop_act(m[0].action)
		await _ticks(30)
	var left := 0.6
	var reach := 0.0
	var claw := -1.0
	while left > 0.0:
		c.lead_in("enemy_swing", left)
		await physics_frame
		left -= 1.0 / 60.0
	reach = _bone(c, "hand_r").z
	c.act("enemy_swing")
	for i in 30:
		claw = maxf(claw, _bone(c, "hand_r").z)
		await physics_frame
	check(reach > claw * 0.8, "enemy swing: arm out %.2f of %.2f m when its damage lands" % [reach, claw])
	await _free_fighter(c)


## Fix 2: a mashed fourth strike shows. The jab used to be hidden under the cross still playing.
func test_mashed_jab_shows() -> void:
	var c := _fighter()
	await _ticks(10)
	c.act("punch", 0.12)
	await _ticks(18)
	c.act("cross", 0.15)
	await _ticks(20)
	c.act("hook", 0.22)
	await _ticks(27)
	c.act("punch", 0.12)
	var best := -1.0
	for i in 14:
		await physics_frame
		best = maxf(best, _bone(c, "hand_l").z)
	check(best > 0.5, "the second jab reaches out (%.2f m)" % best)
	await _free_fighter(c)


## Fix 3: fists up when an enemy who has noticed him is near, hands down when nobody is.
func test_fighting_stance() -> void:
	var a := Arena.new()
	root.add_child(a)
	await process_frame
	a.enemy_attack_every = 99.0
	a._enemy_t = 99.0
	a.dummy.global_position = a.hero.global_position + Vector3(0, 0, -3)
	await _ticks(40)
	check(a.hero.guard and _bone(a.hero, "hand_l").y > 1.25 and _bone(a.hero, "hand_r").y > 1.2, "fists up near an enemy")
	a.dummy.global_position = a.hero.global_position + Vector3(0, 0, -a.guard_range - 2.0)
	await _ticks(60)
	check(not a.hero.guard and _bone(a.hero, "hand_l").y < 1.1, "hands down with nobody near")
	a.queue_free()
	await process_frame


## Fixes 4 and 5: the hook doesn't squat, and nobody springs up off the floor. Hips never rise
## faster than a person can stand (they used to go from lying to standing in 0.15 s).
func test_hook_and_get_up_are_smooth() -> void:
	var c := _fighter()
	c.guard = true
	await _ticks(40)
	c.act("hook", 0.22)
	var low := 9.0
	for i in 70:
		await physics_frame
		low = minf(low, _bone(c, "pelvis").y)
	check(low > 0.6, "hook: hips stay up (%.2f m)" % low)
	c.hit(c.global_position + Vector3(0, 1.2, 1), 0.8)
	var down := 9.0
	var last := _bone(c, "pelvis").y
	var fastest := 0.0
	var stun := 0
	for i in 120:
		await physics_frame
		var y := _bone(c, "pelvis").y
		down = minf(down, y)
		if i > 25:
			fastest = maxf(fastest, (y - last) * 60.0)
		last = y
		stun += 1 if c.is_acting("knockback") else 0
	check(down < 0.2, "a big hit still floors him (%.2f m)" % down)
	check(fastest < 2.6, "he gets up, he doesn't pop up (%.1f m/s)" % fastest)
	check(absi(stun - 52) <= 1, "the stun is as long as it was, hit-stop included (%d ticks)" % stun)
	await _free_fighter(c)


## Fix 6: in the lunge both feet are off the floor, and out of the roll the legs run. The roll still
## counts for its full length: it carries him as far as ever.
func test_dash_and_roll_feet() -> void:
	var c := _fighter()
	await _ticks(10)
	c.dash_velocity = Vector3(0, 0, 14)
	c.dash_t = 0.25
	await _ticks(3)
	var feet := 9.0
	for i in 10:
		await physics_frame
		feet = minf(feet, minf(_bone(c, "foot_l").y, _bone(c, "foot_r").y))
	check(feet > 0.2, "lunge: both feet stay off the floor (%.2f m)" % feet)
	c.dash_t = 0.0
	await _ticks(60)
	var from := c.global_position
	c.act("dodge")
	var stride := 0.0
	for i in 120:
		await physics_frame
		if i > 62 and i < 85:
			stride = maxf(stride, absf(_bone(c, "foot_l").z - _bone(c, "foot_r").z))
	check(stride > 0.6, "roll: he runs out of it (%.2f m stride)" % stride)
	check(absf(c.global_position.distance_to(from) - 6.6) < 0.15, "roll: same distance (%.2f m)" % c.global_position.distance_to(from))
	await _free_fighter(c)


## Fix 7: closed fists and no flailing: both hands stay up through the kick and the block.
func test_kick_and_block_keep_the_guard() -> void:
	var c := _fighter()
	c.guard = true
	await _ticks(40)
	c.act("kick", 0.42)
	var low := 9.0
	var foot := 0.0
	for i in 50:
		await physics_frame
		low = minf(low, minf(_bone(c, "hand_l").y, _bone(c, "hand_r").y))
		foot = maxf(foot, _bone(c, "foot_r").y)
	check(low > 1.1, "kick: hands stay up (%.2f m)" % low)
	check(foot > 0.9, "kick: belt height (%.2f m)" % foot)
	c.act("block")
	await _ticks(14)
	var head := _bone(c, "Head")
	for h in ["hand_l", "hand_r"]:
		var p := _bone(c, h)
		check(p.y > head.y - 0.1 and p.z > head.z + 0.1, "block: %s is in front of his face" % h)
	var sk := c.skeleton
	check(sk.get_bone_pose_rotation(sk.find_bone("index_02_r")).angle_to(sk.get_bone_rest(sk.find_bone("index_02_r")).basis.get_rotation_quaternion()) > 0.6,
		"block: the fist is closed")
	await _free_fighter(c)


## Codex review of 9f95c91: an attack that is called off leaves nothing behind. Every boss (each realm
## script has its own cancel), a minion and the training dummy, called off on the same tick the early
## swing was asked for and again once it shows; the next warning must start a fresh swing.
func test_cancelled_swing_leaves_nothing() -> void:
	_hurry(true)
	var prof := _fresh_profile("test_prof_cancel")
	var arenas := {"arena": Arena.new(), "pews": Realms.make("pews"), "casino": Realms.make("casino")}
	for r: Dictionary in _data_realms():
		arenas[str(r.id)] = Realms.make(str(r.id))
	for id: String in arenas:
		var a: Node = arenas[id]
		root.add_child(a)
		await process_frame
		a.set_process(false)                   # the test runs the warnings itself
		var boss: Character3D = a.dummy
		for late in [false, true]:
			var ways := {"counter": func(): a._cancel_threat(boss)}
			if id != "arena":
				a.encounter_started = true
				a.rules.engaged = true
				ways["cancel"] = func(): a._cancel_boss_attack()
				ways["phase change"] = func():
					a.rules.boss_phase = 1
					a.rules.boss_hp = 1.0
					a.dummy_hp = 0.0
					a._ko({"power": 0.3})
			for way: String in ways:
				if id == "arena":
					a.telegraphing = true
				else:
					a._begin_boss_move()
				boss.lead_in("enemy_swing", 0.35)
				check(boss._led == "enemy_swing", "%s: the swing starts early" % id)
				if late:
					await _ticks(4)
				ways[way].call()
				check(boss._led == "", "%s, %s, late=%s: the early swing is forgotten" % [id, way, late])
				await _ticks(3)
				check(not boss._shot_on("enemy_swing"), "%s, %s, late=%s: and off the screen" % [id, way, late])
				for x in 60:                       # the counter's flinch or a phase stun first
					if not boss._stunned():
						break
					await physics_frame
		if id != "arena" and not a._foes.is_empty():
			var foe: Dictionary = a._foes[0]
			foe.windup = 0.35
			foe.actor.lead_in("enemy_swing", 0.35)
			a._cancel_threat(foe.actor)
			await _ticks(3)
			check(foe.actor._led == "" and not foe.actor._shot_on("enemy_swing"), "%s: a countered minion's swing is gone too" % id)
		a.queue_free()
		await process_frame
	_restore_profile(prof)
	_hurry(false)


## The flurry's next blow starts early too, so clearing the air must stop it.
func test_cleared_flurry_stops_the_swing() -> void:
	var prof := _fresh_profile("test_prof_flurry")
	var arena = _fixture_realm()
	await process_frame
	arena.set_process(false)
	arena._flurry = {"left": 2, "gap": 0.25, "t": 0.25, "data": arena.rules.config.boss.moves.cuts}
	arena.dummy.lead_in("enemy_swing", 0.25)
	arena._clear_flock()
	await _ticks(3)
	check(arena.dummy._led == "" and not arena.dummy._shot_on("enemy_swing"), "no swing left over from a cleared flurry")
	arena.queue_free()
	await process_frame
	_restore_profile(prof)


## The same rules on the character itself: a start not shown yet, a knockback, a death, a queued press.
func test_actions_end_cleanly() -> void:
	var c := _fighter()
	await _ticks(10)
	c.act("punch", 0.12)
	c.stop_act("punch")
	await _ticks(3)
	check(not c._shot_on("punch") and not c.is_acting("punch"), "stopped before it showed: it never shows")
	c.lead_in("enemy_swing", 0.35)
	await _ticks(3)
	c.hit(c.global_position + Vector3(0, 1.2, 1), 0.8)
	check(c._led == "", "a knockback ends an early swing")
	await _ticks(80)
	check(not c._shot_on("enemy_swing"), "and it doesn't come back when he's up")
	c.lead_in("enemy_swing", 0.35)
	check(c._led == "enemy_swing", "the next warning starts a new one")
	c.stop_act("enemy_swing")
	c.act("heavy", 0.35)
	await _ticks(3)
	c.hit(c.global_position + Vector3(0, 1.2, 1), 0.8)
	check(c.is_acting("heavy"), "his own swing still counts in the rules, as it always did")
	await _ticks(100)
	# A press queued while he's knocked back fires the moment he's free. Called off, it never does.
	for off: bool in [false, true]:
		c.hit(c.global_position + Vector3(0, 1.2, 1), 0.8)
		check(c._stunned(), "knocked back, so a press waits")
		for i in 200:
			if not c._stunned():
				break
			c.act("punch")
			if off:
				c.stop_act("punch")
				check(c._buffer.is_empty(), "stop_act() takes the queued press back")
			await _ticks(1)
		await _ticks(3)
		check(c.is_acting("punch") != off, "free again: the queued punch %s" % ("stays off" if off else "comes out"))
		c.stop_act("punch")
		await _ticks(30)
	for rag in [false, true]:
		c.use_ragdoll = rag
		c.act("heavy", 0.35)
		c.lead_in("enemy_swing", 0.35)
		await _ticks(2)
		c.hit(c.global_position + Vector3(0, 1.2, 1), 0.8)
		c.act("punch")                         # stunned: waits in the buffer
		c.die()
		check(c._led == "" and c._acting.is_empty() and c._swing.is_empty() and c._buffer.is_empty(), "death ends it all (ragdoll %s)" % rag)
		await _ticks(5)
		c.revive()
		await _ticks(3)
		var left := c.actions.keys().filter(func(x): return c._shot_on(x) or c.is_acting(x))
		check(left.is_empty(), "nothing left after a revive (ragdoll %s): %s" % [rag, left])
	await _free_fighter(c)


## Codex review of 9f95c91: the real arena, not the character alone. On the frame a strike's damage is
## counted his fist is out, and on the frame he loses HP the enemy's arm is.
func test_damage_and_blow_together() -> void:
	_hurry(true)
	var a := Arena.new()
	root.add_child(a)
	await process_frame
	a.enemy_attack_every = 99.0
	a._enemy_t = 99.0
	a.dummy_max_hp = 9999.0
	a.dummy_hp = 9999.0
	await _ticks(30)                           # past the hitch of building the scene
	var hands := {"jab": "hand_l", "cross": "hand_r", "hook": "hand_r"}
	var full := {"jab": 0.64, "cross": 0.55, "hook": 1.25}
	for id: String in hands:
		a.dummy.global_position = a.hero.global_position + Vector3(0, 0, -1.2)
		a._face(Vector3(0, 0, -1))
		await _until(func(): return a._free(), 120)
		var before: int = a.hits_landed
		a.light()
		await _until(func(): return a.hits_landed > before, 60)
		check(a.hits_landed > before, "the %s's damage counted" % id)      # _until gives up quietly
		check(a.last_hit.get("kind", "") == "light" and a._move.get("id", "") == id, "the %s landed" % id)
		check(_bone(a.hero, hands[id]).z > full[id] * 0.7, "%s: fist out %.2f m on the frame its damage counts" % [id, _bone(a.hero, hands[id]).z])
	await _ticks(100)
	a.dummy.global_position = a.hero.global_position + Vector3(0, 0, -1.4)
	a.dummy.velocity = Vector3.ZERO
	a._enemy_t = 0.0
	var hp: int = a.hp
	await _until(func(): return a.hp < hp, 120)
	check(a.hp < hp and _bone(a.dummy, "hand_r").z > 0.5, "enemy: arm out %.2f m on the frame Cain loses HP" % _bone(a.dummy, "hand_r").z)
	a.queue_free()
	await process_frame
	_hurry(false)


## Dec 23, Vig's play of build 146: the fist went over a floored enemy at head height when the damage counted.
## Now it goes down to him, on the same clock, and a light hit doesn't stand him up.
func test_strikes_go_down_to_a_floored_enemy() -> void:
	_hurry(true)
	const Shown = preload("res://scripts/character3d.gd")
	var a := Arena.new()
	root.add_child(a)
	await process_frame
	a.enemy_attack_every = 99.0
	a._enemy_t = 99.0
	a.dummy_max_hp = 9999.0
	a.dummy_hp = 9999.0
	await _ticks(30)
	var wrist := {}                             # the pose on screen, after every modifier
	a.hero.skeleton.skeleton_updated.connect(func():
		for h in ["hand_l", "hand_r"]:
			wrist[h] = a.hero.skeleton.global_transform * a.hero.skeleton.get_bone_global_pose(a.hero.skeleton.find_bone(h)).origin)
	var low := 0
	for id: String in ["jab", "cross", "hook", "jab", "cross", "hook"]:
		a.dummy.global_position = a.hero.global_position + Vector3(0, 0, -1.0) if low == 0 and id == "jab" else a.dummy.global_position
		await _until(func(): return a._free(), 120)
		var before: int = a.hits_landed
		var down := false
		a.light()
		for i in 60:
			down = a.dummy.floored_in(0.0)
			await physics_frame
			await process_frame
			if a.hits_landed > before:
				break
		check(a.hits_landed > before and a._move.get("id", "") == id, "the %s landed (%s)" % [id, a._move.get("id", "")])
		if not down:
			check(a.hero.low_reach.weight() == 0.0, "the %s at a standing enemy is the usual one" % id)
			continue
		low += 1
		var at: Vector3 = wrist["hand_" + Shown.LOW[a.hero.actions[a._move.action]][1]]
		var near := 9.0
		for part in [["pelvis", "spine_03"], ["calf_l", "thigh_l"], ["calf_r", "thigh_r"]]:
			var ends: Array = part.map(func(b): return a.dummy.skeleton.global_transform * a.dummy.skeleton.get_bone_global_pose(a.dummy.skeleton.find_bone(b)).origin)
			near = minf(near, at.distance_to(Geometry3D.get_closest_point_to_segment(at, ends[0], ends[1])))
		check(near < 0.2, "%s on the floor: the fist is on him (wrist %.2f m from his body)" % [id, near])
	check(low >= 2, "strikes met him on the floor (%d)" % low)
	# The clock is the action's own, high or low.
	var c := _fighter()
	await _ticks(5)
	for m in [["punch", 0.12], ["cross", 0.15], ["hook", 0.22]]:
		var secs := []
		for at: Character3D in [null, a.dummy]:
			a.dummy._down_t = 0.5
			c.act(m[0], m[1], at)
			secs.append(c._acting[m[0]])
			var node := (c.tree.tree_root as AnimationNodeBlendTree).get_node("clip_" + m[0]) as AnimationNodeAnimation
			check((node.animation in ["cain/LowJab", "cain/LowCross", "cain/LowHook"]) == (at != null), "%s: %s" % [m[0], node.animation])
			c.stop_act(m[0])
			await _ticks(3)
		check(secs[0] == secs[1], "%s counts as long, high or low %s" % [m[0], secs])
	# Hit while he pushes himself up: the flinch counts for the rules, and he keeps getting up.
	c.hit(c.global_position + Vector3(0, 1.2, 1), 0.8)
	await _until(func(): return not c._stunned(), 120)
	await _ticks(3)
	c.hit(c.global_position + Vector3(0, 1.2, 1), 0.3)
	await _ticks(2)
	check(c.is_acting("hit_chest") and not c._shot_on("hit_chest") and c._shot_on("getup"), "a light hit doesn't stand him up")
	await _ticks(60)
	c.hit(c.global_position + Vector3(0, 1.2, 1), 0.3)
	await _ticks(2)
	check(c._shot_on("hit_chest"), "on his feet, he flinches as ever")
	await _free_fighter(c)
	a.queue_free()
	await process_frame
	_hurry(false)


## Codex review of babe9f4: a punch goes down only to the one it will really hurt. In a hunt the boss is
## checked first and a minion second, whoever is nearer. Each posture, who takes it, the sparks.
func test_low_strikes_follow_the_one_they_hurt() -> void:
	var prof := _fresh_profile("test_low_victim_profile")
	var a: Node = preload("res://scripts/pews_arena.gd").new()
	root.add_child(a)
	await process_frame
	a.process_mode = Node.PROCESS_MODE_DISABLED
	for i in range(1, a._foes.size()):
		a._foes[i].dead = true
	var boss: Character3D = a.dummy
	var minion: Character3D = a._foes[0].actor
	var lows := ["cain/LowJab", "cain/LowCross", "cain/LowHook"]
	var place := func() -> void:
		a.hero.global_position = Vector3(0, 0.01, 0)
		a._face(Vector3(0, 0, -1))
		minion.global_position = Vector3(0, 0.01, -1.0)
		boss.global_position = Vector3(sin(deg_to_rad(40.0)), 0.0077, -cos(deg_to_rad(40.0))) * 1.3
	var clip := func(what: String) -> String:
		return ((a.hero.tree.tree_root as AnimationNodeBlendTree).get_node("clip_" + what) as AnimationNodeAnimation).animation
	var down := func(c: Character3D, on: bool) -> void:
		c._down_t = 0.55 if on else -1.0
	# [the fight is on, the minion is down, the boss is down, who takes it, low?]
	for row: Array in [[true, true, false, "boss", false], [true, false, true, "boss", true], [true, true, true, "boss", true],
			[false, true, false, "minion", true], [false, false, true, "minion", false]]:
		var what := "fight %s, minion %s, boss %s" % ["on" if row[0] else "not on", "down" if row[1] else "up", "down" if row[2] else "up"]
		a.encounter_started = row[0]
		place.call()
		down.call(minion, row[1])
		down.call(boss, row[2])
		a._landed = false
		var m: Dictionary = a.moves.light[0].merged({"kind": "light"})
		a._start(m)
		var hit: Character3D = boss if row[3] == "boss" else minion
		check(a._victim(m) == hit, "%s: the %s takes it" % [what, row[3]])
		check((clip.call("punch") in lows) == row[4], "%s: %s" % [what, clip.call("punch")])
		a.hero.low_reach.step(0.12)
		check(a.hero.low_reach.is_on(hit) == row[4] and not a.hero.low_reach.is_on(minion if hit == boss else boss), "%s: the fist is on the one it hurts" % what)
		a._move_age = 1.0
		a.hero._acting["punch"] = 0.3
		var before := [a.dummy_hp, a._foes[0].hp]
		a._check_hit()
		check((a.dummy_hp < before[0]) == (row[3] == "boss") and (a._foes[0].hp < before[1]) == (row[3] == "minion"), "%s: and that's who lost HP" % what)
		if row[4]:
			check(a._floor_spot(hit) == a.hero.low_reach.spot and a._floor_spot(minion if hit == boss else boss) != a.hero.low_reach.spot, "%s: sparks on him, not on the other" % what)
		a.hero._clear_actions()
		a._foes[0].hp = 50.0
		a._foes[0].dead = false
	# It can change its mind while he winds up, both ways, and then arrives on the same tick.
	a.encounter_started = true
	for low_first: bool in [true, false]:
		place.call()
		down.call(minion, low_first)
		down.call(boss, not low_first)
		boss.global_position = Vector3(6, 0.01, 0)
		a._landed = false
		var m: Dictionary = a.moves.light[2].merged({"kind": "light"})
		a._start(m)
		check((clip.call("hook") in lows) == low_first, "only the minion in reach: %s" % clip.call("hook"))
		var acting: float = a.hero._acting["hook"]
		a.hero._swing.t = 0.1
		a._move_age = 0.1
		boss.global_position = Vector3(sin(deg_to_rad(40.0)), 0.0077, -cos(deg_to_rad(40.0))) * 1.3
		a._re_aim()
		check((clip.call("hook") in lows) == not low_first, "the boss steps in: %s" % clip.call("hook"))
		check(is_equal_approx(a.hero._swing.contact - a.hero._swing.t, float(m.hit_at) - 0.1) and a.hero._acting["hook"] == acting, "still out when the hit counts, and the rules' clock didn't move")
		a.hero._clear_actions()
	# Codex review of 16a674c: the last tick counts too. The boss steps in with 0.03 s left (time to swing round),
	# on the contact frame itself (no time at all), or walks into a swing that's already out.
	for low_first: bool in [true, false]:
		for left: float in [0.03, 0.0, -0.1]:
			var what := "%s, boss in at %.2f s" % ["low to high" if low_first else "high to low", left]
			place.call()
			down.call(minion, low_first)
			down.call(boss, not low_first)
			boss.global_position = Vector3(6, 0.01, 0)
			if left < 0.0:                          # nobody there when it first counts
				minion.global_position = Vector3(-6, 0.01, 0)
				minion.dead = true
			a._landed = false
			var m: Dictionary = a.moves.light[1].merged({"kind": "light"})
			a._start(m)
			if left < 0.0:                          # it was meant for someone who's out of reach by now
				a._lunge = {}
				a._move = m
				a._face(Vector3(0, 0, -1))
				a.hero.act("cross", float(m.hit_at), minion)
			check((clip.call("cross") in lows) == low_first, "%s: starts %s" % [what, clip.call("cross")])
			a.hero.tree.advance(0.0)
			var at: float = float(m.hit_at) - left
			for i in int(round(at * 60.0)):
				a.hero._tick_actions(1.0 / 60.0)
				a.hero.tree.advance(1.0 / 60.0)
				a.hero.low_reach.step(1.0 / 60.0)
			a._move_age = at
			boss.global_position = Vector3(sin(deg_to_rad(40.0)), 0.0077, -cos(deg_to_rad(40.0))) * 1.3
			if left > 0.0:
				a._re_aim()
				check((clip.call("cross") in lows) == not low_first, "%s: changes in time" % what)
				for i in 2:
					a.hero._tick_actions(left / 2.0)
					a.hero.tree.advance(left / 2.0)
					a.hero.low_reach.step(left / 2.0)
				a._move_age = float(m.hit_at)
			var hp := [a.dummy_hp, a._foes[0].hp]
			a._check_hit()
			check(a.dummy_hp < hp[0] and a._foes[0].hp == hp[1], "%s: the boss takes it" % what)
			check((clip.call("cross") in lows) == not low_first, "%s: and the punch that shows is the one that hits him (%s)" % [what, clip.call("cross")])
			check(a.hero.low_reach.is_on(boss) == not low_first and not a.hero.low_reach.is_on(minion), "%s: no hand left on the other" % what)
			var head := _bone(a.hero, "Head").y
			check(head < 1.35 if not low_first else head > 1.4, "%s: on that very frame he's %s (head at %.2f m)" % [what, "standing" if low_first else "down there", head])
			a.hero._clear_actions()
			a.hero.time_scale = 1.0
			minion.dead = false
	# From one man on the floor to another: the same punch, a new body.
	place.call()
	down.call(minion, true)
	down.call(boss, true)
	boss.global_position = Vector3(6, 0.01, 0)
	a._landed = false
	a._start(a.moves.light[1].merged({"kind": "light"}))
	a.hero.low_reach.step(0.1)
	check(a.hero.low_reach.is_on(minion), "down to the minion")
	boss.global_position = Vector3(sin(deg_to_rad(40.0)), 0.0077, -cos(deg_to_rad(40.0))) * 1.3
	a._move_age = 0.05
	a._re_aim()
	check(a.hero.low_reach.is_on(boss) and clip.call("cross") in lows, "the boss, also down, rolls in: it turns to him")
	a.queue_free()
	await process_frame
	_restore_profile(prof)


## Dec 23: CLEAN and BRUTAL play a kill, two of each since Dec 24. Looks only, so it can end at any moment and nothing
## is lost. Only the brutal ones bleed, and what they spill is there however the scene ends.
func test_kill_scene_hands_meet_him() -> void:
	const Kill = preload("res://scripts/kill_scene.gd")
	var prof := _fresh_profile("test_kill_profile")
	for size: float in [1.0, 1.28]:                 # everyone, and Rook
		for kind: String in Kill.LENGTH:
			var method: String = Kill.SORTS.find_key(Kill.SORTS.values().filter(func(two): return kind in two)[0])
			var a: Node = preload("res://scripts/pews_arena.gd").new()
			root.add_child(a)
			await process_frame
			a.process_mode = Node.PROCESS_MODE_DISABLED
			a.dummy.model.scale = Vector3.ONE * size
			prof.reset()
			a.debug_defeat()
			var got: Dictionary = a.choose_finisher(method)
			var pay: Dictionary = a.rules.config.finishers[method.to_lower()] if a.rules.config.has("finishers") else got
			check(prof.data.trophies.has("vesper") == (method == "CLEAN") and int(prof.data.parts) == int(pay.parts) and int(prof.data.corruption) == int(pay.corruption)
				and int(prof.data.voice_levels.get("vesper", 0)) == (1 if method == "BRUTAL" else 0), "%s: paid out before it starts %s" % [kind, got])
			# As drawn: read once every modifier has run, the painted body's own shape included.
			var drawn := {}
			for c: Character3D in [a.hero, a.dummy]:
				c.skeleton.skeleton_updated.connect(func():
					for b in ["hand_l", "hand_r", "lowerarm_l", "lowerarm_r", "upperarm_l", "upperarm_r", "neck_01", "Head", "spine_03", "pelvis", "foot_l", "foot_r"]:
						drawn[[c, b]] = c.skeleton.get_bone_global_pose(c.skeleton.find_bone(b)).origin)
			for reach in [a.hero.hook_reach, a.hero.low_reach]:      # his last punch still has him by the arm
				reach.start(a.dummy, "r", 0.001)
				reach.step(0.01)
				check(reach.weight() > 0.9, "a pull on his arm (control)")
			var k: Node = a.play_kill(method, kind)
			var what := "%s, size %.2f" % [kind, size]
			check(a.in_kill_scene() and a.context_label() == "" and k.cam.current, what + ": on, and no button under it")
			var at := func(c: Character3D, bone: String) -> Vector3:
				return c.skeleton.global_transform * (drawn[[c, bone]] as Vector3)
			# [when, whose hand, on which bone, how close the wrist is]
			var holds: Array = {"snap": [[Kill.SNAP - 0.1, "hand_l", "Head", 0.3], [Kill.SNAP - 0.1, "hand_r", "Head", 0.3]],
				"hush": [[Kill.LOCK, "hand_r", "Head", 0.28], [Kill.LIMP - 0.1, "hand_r", "Head", 0.28], [Kill.LIMP - 0.1, "hand_l", "Head", 0.3]],
				"slam": [[Kill.GRAB, "hand_r", "neck_01", 0.2], [Kill.HELD, "hand_r", "neck_01", 0.2], [Kill.SLAM, "hand_r", "neck_01", 0.35], [Kill.FIST, "hand_r", "spine_03", 0.25]],
				"heart": [[Kill.STAB, "hand_r", "spine_03", 0.15], [Kill.RIP - 0.2, "hand_r", "spine_03", 0.15], [Kill.STAB, "hand_l", "upperarm_l", 0.25]]}[kind]
			for h: Array in holds:
				k._pose(h[0])
				var d: float = at.call(a.hero, h[1]).distance_to(at.call(a.dummy, h[2]))
				check(d < h[3], "%s: %s on his %s at %.2f s (%.2f m)" % [what, h[1], h[2], h[0], d])
			if kind == "slam":
				k._pose(Kill.HELD + 0.2)
				var foot: float = minf(at.call(a.dummy, "foot_l").y, at.call(a.dummy, "foot_r").y) - a.hero.global_position.y
				# Rook's too big to hang: Cain has him up on his toes.
				check(foot > (0.2 if size == 1.0 else 0.0), "%s: he hangs clear of the floor (%.2f m)" % [what, foot])
			k._pose(float(Kill.LENGTH[kind]))
			for b in ["pelvis", "spine_03", "Head"]:
				var y: float = at.call(a.dummy, b).y - a.hero.global_position.y
				check(y > 0.0 and y < 0.45 * size, "%s: he ends up on the floor, not in it (%s %.2f m)" % [what, b, y])
			check(at.call(a.hero, "Head").y - a.hero.global_position.y > 1.5, what + ": and Cain ends up standing")
			# Played frame by frame, as the game does: his arms stay the length they are.
			var arm := func(s: String) -> float:
				return at.call(a.hero, "upperarm_" + s).distance_to(at.call(a.hero, "lowerarm_" + s)) + at.call(a.hero, "lowerarm_" + s).distance_to(at.call(a.hero, "hand_" + s))
			k._pose(0.0)
			var long := {"l": arm.call("l"), "r": arm.call("r")}
			var stretched := 0.0
			for i in int(float(Kill.LENGTH[kind]) * 60.0):
				k._pose(i / 60.0)
				for s in long:
					stretched = maxf(stretched, absf(arm.call(s) - long[s]))
			check(stretched < 0.005, "%s: his arms don't stretch (%.3f m)" % [what, stretched])
			var over := [0]
			k.over.connect(func(): over[0] += 1)
			k.skip()
			k.skip()
			check(over[0] == 1 and not a.in_kill_scene() and a.context_label() == "EAT", what + ": over once, then EAT")
			var spilled := a.get_children().filter(func(n): return n is Kill.Blood)
			check(spilled.size() == (1 if method == "BRUTAL" else 0) and (method == "CLEAN" or spilled[0].get_child_count() >= 3), what + ": blood on the floor after a brutal one, none after a clean one")
			check(a.hero.find_children("*", "MeshInstance3D", true, false).all(func(m): return m.material_overlay == null), what + ": and none left on Cain's model")
			check(a.hero.skeleton.find_children("*", "SkeletonModifier3D", false, false).all(func(m): return m.active), what + ": everything that steers his pose is back on")
			check(a.hero.tree.active and a.hero.is_physics_processing() and a.hero.pose_blend.active and a.rig.cam.current, what + ": Cain and the camera are back in the player's hands")
			check(a.dummy.dead and not a.dummy.tree.active and at.call(a.dummy, "Head").y < 0.6, what + ": he stays down")
			a.queue_free()
			await process_frame
	_restore_profile(prof)


## Duff, Dec 24: "he should have more than one animation for each kill choice". So it's never the same one twice running.
func test_kill_scene_takes_turns() -> void:
	const Kill = preload("res://scripts/kill_scene.gd")
	for method: String in Kill.SORTS:
		var got := []
		for i in 4:
			got.append(Kill.pick(root, method))
		check(got[0] != got[1] and got[1] != got[2] and got[2] != got[3] and got[0] in Kill.SORTS[method] and got[1] in Kill.SORTS[method], "%s takes turns %s" % [method, got])


## Everything the rules own while a kill plays, as plain data: where everyone is, what's saved, every clock and what's
## waiting to happen, and the profile. (GPT's review of caed868: watching and skipping left different fights behind.)
func _fight_state(a: Node) -> Dictionary:
	var out := {"hero": a.hero.global_position, "heading": a.hero.heading, "boss": a.dummy.global_position, "saved": var_to_str(a.save_state()),
		"profile": var_to_str(root.get_node("Profile").data), "acting": var_to_str(a.hero._acting), "combat": {}}
	for k in ["_dodge_cd", "_iframes", "_counter_lock", "_move_age", "_landed", "hp", "dummy_hp", "hits_landed", "_effect", "_effect_time", "_shield", "sneak", "demon_sight"]:
		if k in a:
			out[k] = a.get(k)
	for k in ["_move", "_queued", "_lunge"]:
		out[k] = var_to_str(a.get(k))
	for k in ["combo", "cooldowns", "_combo_t", "_string_i", "_string_t", "_since_hit"]:
		out.combat[k] = var_to_str(a.combat.get(k))
	return out


func _state_diff(one: Dictionary, two: Dictionary) -> String:
	var out := []
	for k in one:
		if var_to_str(one[k]) != var_to_str(two[k]):
			out.append("%s: %s -> %s" % [k, str(one[k]).left(90), str(two[k]).left(90)])
	return "; ".join(out).replace("\n", " ")


## A kill is a picture. Played to its last frame on its own clock or skipped early, for all four, with things going on:
## a slot effect with two seconds left, a strike waiting, a special cooling down. The fight is the same before, during
## and after, and so is the save; every blow is really played; and the blood ends up in the same place either way.
func test_kill_scene_changes_nothing_but_the_picture() -> void:
	const Kill = preload("res://scripts/kill_scene.gd")
	for kind: String in Kill.LENGTH:
		var method: String = Kill.SORTS.find_key(Kill.SORTS.values().filter(func(two): return kind in two)[0])
		var after := {}
		var pools := {}
		var ways := ["watched", "skipped"] if method == "CLEAN" else ["watched", "skipped", "skipped at the end"]
		for how: String in ways:
			var what := "%s, %s" % [kind, how]
			var prof := _fresh_profile("test_kill_same_profile")
			var a: Node = preload("res://scripts/casino_arena.gd").new()
			root.add_child(a)
			await process_frame
			_hurry(true)
			a.enemy_attack_every = 999.0
			await _ticks(10)
			a.debug_defeat()
			await _ticks(8)
			a.hero.global_position = a.dummy.global_position + Vector3(2.4, 0.0, 1.0)      # not where the boss fell
			await _ticks(8)
			var parts := int(prof.data.parts)
			var got: Dictionary = a.choose_finisher(method)
			check(not got.is_empty() and int(prof.data.parts) == parts + int(got.parts) and prof.data.trophies.has("gus") == (method == "CLEAN"), what + ": paid out before it starts")
			a._effect = "Lucky Break"
			a._effect_time = 2.0
			a._shield = 1
			a.combat.cooldowns["test"] = 9.0
			a._move = a.moves.light[0].merged({"kind": "light"})
			a._queued = a.moves.light[1].merged({"kind": "light"})
			var before := _fight_state(a)
			var k: Node = a.play_kill(method, kind)
			var seen := {"beats": -1}
			k.over.connect(func():
				seen.beats = k.beats_hit
				after[how] = _fight_state(a))
			var stop_at: float = {"watched": 99.0, "skipped": 0.5, "skipped at the end": float(Kill.LENGTH[kind]) - 0.2}[how]
			var during := ""
			Engine.time_scale = 16.0                 # its own clock, only faster
			for i in 4000:
				if not is_instance_valid(k) or k.done:
					break
				if during == "":
					during = _state_diff(before, _fight_state(a))
				if k.t >= stop_at:
					k.skip()
					break
				await process_frame
			_hurry(false)
			check(during == "", "%s: the fight stands still while it plays (%s)" % [what, during])
			check(after.has(how) and _state_diff(before, after[how]) == "", "%s: and is as it was when it ends (%s)" % [what, _state_diff(before, after.get(how, before))])
			if how == "watched":
				check(seen.beats == Kill.BEATS[kind].size(), "%s: every blow was played (%d of %d)" % [what, seen.beats, Kill.BEATS[kind].size()])
			elif how == "skipped":
				check(seen.beats < Kill.BEATS[kind].size(), "%s: and not counted as played when it wasn't (%d)" % [what, seen.beats])
			check(a.choose_finisher(method).is_empty(), what + ": paid out once")
			pools[how] = []
			for b in a.get_children().filter(func(n): return n is Kill.Blood):
				for m in b.get_children().filter(func(n): return n is MeshInstance3D):
					pools[how].append(m.global_position)
			check(a.hero.global_position.distance_to(before.hero) < 0.02 and absf(angle_difference(a.hero.model.rotation.y, a.hero.heading)) < 0.05 and a.hero.model.position.length() < 0.02, what + ": Cain is drawn where he stands")
			await _ticks(3)
			check(a.can_process() and a.hero.is_on_floor(), what + ": and the fight runs again")
			a.queue_free()
			await process_frame
			_restore_profile(prof)
		for how: String in ways.slice(1):
			var off := 0.0
			for i in mini(pools[how].size(), pools.watched.size()):
				off = maxf(off, pools[how][i].distance_to(pools.watched[i]))
			check(pools[how].size() == pools.watched.size() and off < 0.03, "%s, %s: the blood is where it would have been (%d and %d, %.2f m)" % [kind, how, pools[how].size(), pools.watched.size(), off])


## Cain's own body isn't in his way. With floor all round, it plays where he stands, facing the boss; with walls
## close by it turns to where there's room, and nothing solid is ever on the stage.
func test_kill_scene_finds_room() -> void:
	const Kill = preload("res://scripts/kill_scene.gd")
	for kind: String in Kill.LENGTH:
		for walls: int in [0, 1, 3]:
			var a := Arena.new()
			root.add_child(a)
			await process_frame
			for c in a.find_children("*", "StaticBody3D", true, false):
				if c.name != "Floor" and not c.find_children("*", "CollisionShape3D", true, false).any(func(s): return s.shape is WorldBoundaryShape3D):
					c.collision_layer = 0
			a.hero.global_position = Vector3(0, a.hero.global_position.y, 0)
			a.dummy.global_position = a.hero.global_position + Vector3(0, 0, 1.0)
			for i in walls:                          # ahead of him, then left and right too
				var w := StaticBody3D.new()
				var s := CollisionShape3D.new()
				s.shape = BoxShape3D.new()
				s.shape.size = Vector3(4.0, 3.0, 0.3)
				w.add_child(s)
				a.add_child(w)
				w.rotation.y = [0.0, PI / 2.0, -PI / 2.0][i]
				w.position = Vector3(0, 1.5, 1.8).rotated(Vector3.UP, w.rotation.y)
			await _ticks(3)
			var stood: Vector3 = a.hero.global_position
			a.dummy.dead = true
			var k: Node = Kill.play(a, "CLEAN" if kind in Kill.SORTS.CLEAN else "BRUTAL", kind)
			var ahead: Vector3 = k._stage.basis.z
			var what := "%s, %d walls" % [kind, walls]
			check(k._stage.origin.distance_to(stood) < 0.01, "%s: it plays where he stands (%.2f m off)" % [what, k._stage.origin.distance_to(stood)])
			check((ahead.dot(Vector3(0, 0, 1)) > 0.8) == (walls == 0), "%s: towards the boss when there's room, turned away when there isn't %s" % [what, ahead])
			k.skip()
			check(a.hero.global_position.distance_to(stood) < 0.01, "%s: and he hasn't moved" % what)
			await _ticks(3)                          # the room's solids are back
			for d in [0.6, float(Kill.ROOM[kind]) - 0.1]:
				var q := PhysicsPointQueryParameters3D.new()
				q.position = stood + Vector3(0, 1.0, 0) + ahead * d
				q.exclude = [a.hero.get_rid(), a.dummy.get_rid()]
				check(a.get_world_3d().direct_space_state.intersect_point(q).is_empty(), "%s: nothing solid %.1f m ahead" % [what, d])
			a.queue_free()
			await process_frame


## Bare hands: Ines's rapier stood up in front of the hand on her mouth. What either of them holds lies on the floor for
## as long as a kill plays, and is back in the hand after it, exactly where it was.
func test_kill_scene_bare_hands() -> void:
	const Realms = preload("res://scripts/realms.gd")
	var prof := _fresh_profile("test_kill_hands_profile")
	for kind: String in ["hush", "slam"]:
		var a: Node = Realms.make("ballroom")
		root.add_child(a)
		await process_frame
		a.debug_defeat()
		var pipe := BoneAttachment3D.new()
		pipe.bone_name = "hand_r"
		a.hero.skeleton.add_child(pipe)
		var held := MeshInstance3D.new()
		held.mesh = CylinderMesh.new()
		held.mesh.top_radius = 0.02
		held.mesh.bottom_radius = 0.02
		held.mesh.height = 0.8
		held.position = Vector3(0, 0.04, 0.28)
		pipe.add_child(held)
		var things: Array = [held] + a.dummy.skeleton.find_children("rapier", "MeshInstance3D", true, false)
		check(things.size() == 2, "a pipe and a rapier")
		var was := things.map(func(m): return m.transform)
		var k: Node = a.play_kill("CLEAN" if kind == "hush" else "BRUTAL", kind)
		await process_frame
		for m: MeshInstance3D in things:
			var on: AABB = m.global_transform * m.mesh.get_aabb()
			var up: float = on.position.y - a.hero.global_position.y
			check(m.is_visible_in_tree() and up > -0.1 and on.end.y - a.hero.global_position.y < 0.3, "%s: %s lies on the floor (%.2f to %.2f m)" % [kind, m.name, up, on.end.y - a.hero.global_position.y])
		k.skip()
		for i in things.size():
			check(not things[i].top_level and things[i].transform.is_equal_approx(was[i]), "%s: %s is back in the hand" % [kind, things[i].name])
		a.queue_free()
		await process_frame
	_restore_profile(prof)


## A skirt follows the legs. Ines's was tied to her arms at both sides, so part of it folded up through the front whenever
## she raised her hands (seen in a kill, Dec 30 2026; Hollis had a little of it).
func test_no_skirt_hangs_from_an_arm() -> void:
	var seen := 0
	for f in DirAccess.get_files_at("res://assets/models/people"):
		var file := f.trim_suffix(".import").trim_suffix(".remap")
		if not file.ends_with(".glb") or not f.ends_with(".import") or file == "price_case.glb":      # he carries that one
			continue
		var it: Node = load("res://assets/models/people/" + file).instantiate()
		for mi: MeshInstance3D in it.find_children("*", "MeshInstance3D", true, false):
			if mi.skin == null:
				continue
			var arm := []
			for i in mi.skin.get_bind_count():
				var bone := str(mi.skin.get_bind_name(i))
				if bone == "":
					bone = (mi.get_node(mi.skeleton) as Skeleton3D).get_bone_name(mi.skin.get_bind_bone(i))
				if ["hand", "lowerarm", "upperarm", "thumb", "index", "middle", "ring", "pinky"].any(func(w): return w in bone):
					arm.append(i)
			check(arm.size() > 4, "%s has arms (%d)" % [file, arm.size()])
			var got := mi.mesh.surface_get_arrays(0)
			var per: int = got[Mesh.ARRAY_BONES].size() / got[Mesh.ARRAY_VERTEX].size()
			var tied := 0
			for v in got[Mesh.ARRAY_VERTEX].size():
				if got[Mesh.ARRAY_VERTEX][v].y < 0.75:
					var w := 0.0
					for n in per:
						if int(got[Mesh.ARRAY_BONES][v * per + n]) in arm:
							w += got[Mesh.ARRAY_WEIGHTS][v * per + n]
					tied += int(w > 0.02)
			check(tied == 0, "%s: nothing below the hips follows an arm (%d points)" % [file, tied])
			seen += 1
		it.free()
	check(seen >= 18, "every painted body was looked at (%d)" % seen)


## Ines and Hollis are women, and what's on the screen says so: the finish card, what a kill says, and the fight's own
## captions. And Cain wears a leather jacket now, not a hoodie (his Dec 2 look).
func test_what_a_boss_is_called() -> void:
	const Kill = preload("res://scripts/kill_scene.gd")
	var save: Node = root.get_node("Save")
	for row: Array in [["quarry", "Rook", "him", "[he stops fighting]"], ["ballroom", "Ines", "her", "[she stops fighting]"], ["nursery", "Hollis", "her", "[she stops fighting]"]]:
		save.path = "user://test_called.json"
		save.clear()
		save.write({"where": row[0]})
		var prof := _fresh_profile("test_called_profile")
		var g: Control = load("res://scenes/game.tscn").instantiate()
		root.add_child(g)
		await process_frame
		g.arena.debug_defeat()
		g._on_finish_requested()
		var said: Array = g.find_children("*", "Label", true, false).map(func(l): return l.text)
		check("Choose what remains of %s." % row[2] in said, "%s: the card asks what remains of %s" % [row[1], row[2]])
		var k: Node = g.arena.play_kill("CLEAN", "hush")
		check(k.said("[{he} stops fighting]") == row[3], "%s: %s" % [row[1], k.said("[{he} stops fighting]")])
		for beats: Array in Kill.BEATS.values():
			for b: Array in beats:
				var line: String = k.said(b[3])
				check(not "{" in line and (row[2] == "him" or RegEx.create_from_string("\\b(he|him|his)\\b").search(line) == null), "%s: %s" % [row[1], line])
		k.skip()
		g.queue_free()
		await process_frame
		_restore_profile(prof)
		save.clear()
		save.path = "user://run.json"
	for r: Dictionary in _data_realms():
		check(not "hoodie" in JSON.stringify(GameData.load_json("realms/" + str(r.id))), "%s: nobody calls it a hoodie" % r.id)


## Fingers that were already down when a kill starts (Codex's review of 4b23847): one holding STRIKE, one on the stick.
## The dark over the picture only stops new touches, so lifting the old ones used to throw a punch into a fight that's
## standing still. Real touches through the real screen; a tap, a hold and a swipe; and every way a kill can end.
func test_kill_scene_lets_go_of_the_buttons() -> void:
	const Kill = preload("res://scripts/kill_scene.gd")
	var touch := func(finger: int, at: Vector2, down: bool) -> void:
		var e := InputEventScreenTouch.new()
		e.index = finger
		e.position = at
		e.pressed = down
		root.push_input(e, true)
	var n := 0
	# [the kill, how it ends, what lifting the finger would have been, lifted during or after]
	for row: Array in [["snap", "watched", "light", "during"], ["hush", "skipped", "heavy", "during"], ["slam", "paused", "swipe", "during"],
			["heart", "watched", "swipe", "after"], ["snap", "paused", "light", "after"], ["slam", "skipped", "heavy", "after"]]:
		var kind: String = row[0]
		var method: String = Kill.SORTS.find_key(Kill.SORTS.values().filter(func(two): return kind in two)[0])
		var what := "%s %s, a %s let go %s" % row.slice(0, 4)
		var save: Node = root.get_node("Save")
		save.path = "user://test_kill.json"
		save.clear()
		var prof := _fresh_profile("test_kill_touch_profile")
		var g: Control = load("res://scenes/game.tscn").instantiate()
		root.add_child(g)
		await process_frame
		await process_frame
		var a: Node = g.arena
		a.debug_defeat()
		a.combat.cooldowns["test"] = 9.0
		a.hp = 20                                    # hurt, with something to heal it: HEAL is live too
		LairRules.add_item(prof.data, "wax_poultice", 2, GameData.load_json("lair"))
		var heard := []
		g.pad.gesture.connect(func(k: String, _v: Vector2): heard.append(k))
		var strike: Vector2 = g.pad.get_global_transform_with_canvas() * g.pad.home()
		var walk: Vector2 = g.stick.get_global_transform_with_canvas() * g.stick.home()
		# And a finger on a button, a real press as well: HEAL or SIGHT, lifted once it's over.
		g._refresh_hud()
		await process_frame
		var held: Button = [g.heal_btn, g.sight_btn][n % 2]
		n += 1
		var hold := func(down: bool) -> void:
			var e := InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_LEFT
			e.pressed = down
			e.position = held.get_global_transform_with_canvas() * (held.size / 2.0)
			e.global_position = e.position
			root.push_input(e, true)
		hold.call(true)
		check(held.button_pressed or held.is_pressed(), "%s: %s is held down" % [what, held.text])
		touch.call(1, strike, true)
		touch.call(2, walk, true)
		check(g.pad._finger == 1 and g.stick.held(), what + ": both thumbs are down")
		if row[2] == "heavy":
			g.pad._t0 -= 1000                       # held for a second already
		var before := {}
		Kill._last[method] = 1 - (Kill.SORTS[method] as Array).find(kind)
		g._on_finish_requested()
		for b: Button in g.find_children("*", "Button", true, false):
			if b.text == method:
				b.pressed.emit()
				break
		check(a.in_kill_scene() and a.kill_scene.kind == kind, what + ": it plays")
		before = _fight_state(a)
		await process_frame
		var lift := func() -> void:
			touch.call(1, strike + (Vector2(0, -120) if row[2] == "swipe" else Vector2.ZERO), false)
			touch.call(2, walk, false)
		if row[3] == "during":
			lift.call()
			check(_state_diff(before, _fight_state(a)) == "", "%s: lifting them does nothing to the fight (%s)" % [what, _state_diff(before, _fight_state(a))])
		# Nothing else gets through either, whatever is on the screen now or later: every button but PAUSE, and a gesture.
		var pressed := []
		for b: Button in g.find_children("*", "Button", true, false):
			if b != g.pause_btn and not b.is_queued_for_deletion():
				pressed.append(b)
				b.button_down.emit()
				b.pressed.emit()
				b.button_up.emit()
				check(_state_diff(before, _fight_state(a)) == "", "%s: %s does nothing (%s)" % [what, b.text, _state_diff(before, _fight_state(a))])
		check([g.heal_btn, g.pick_btn, g.counter_btn, g.dodge_btn, g.sneak_btn, g.sight_btn].all(func(b): return b in pressed), what + ": and that was all of them")
		for v: Vector2 in [Vector2.ZERO, Vector2(0, -120)]:
			g._on_gesture("light" if v == Vector2.ZERO else "swipe", v)
		await process_frame
		check(a.in_kill_scene() and _state_diff(before, _fight_state(a)) == "", "%s: nothing reaches the fight (%s)" % [what, _state_diff(before, _fight_state(a))])
		check(a.stick == Vector2.ZERO, what + ": and he isn't told to walk")
		var after := {}
		a.kill_scene.over.connect(func(): after.merge(_fight_state(a)))
		match row[1]:
			"skipped": a.kill_scene.skip()
			"paused": g.pause()
			"watched":
				Engine.time_scale = 16.0
				for i in 4000:
					if not a.in_kill_scene():
						break
					await process_frame
				Engine.time_scale = 1.0
		check(not after.is_empty() and _state_diff(before, after) == "", "%s: and the fight is as it was (%s)" % [what, _state_diff(before, after)])
		if row[1] == "paused":
			g.resume()
		await process_frame                          # the dark is gone, and the held button is back under its finger
		var over := _fight_state(a)
		hold.call(false)
		check(_state_diff(over, _fight_state(a)) == "", "%s: letting go of %s after it does nothing (%s)" % [what, held.text, _state_diff(over, _fight_state(a))])
		lift.call()                                  # a second lift of a finger that's gone does nothing
		check(heard.is_empty() and var_to_str(a._queued) == before._queued, "%s: no late punch when it's over %s" % [what, heard])
		touch.call(1, strike, true)
		touch.call(1, strike, false)
		check(heard == ["light"], "%s: a fresh tap is a punch again %s" % [what, heard])
		g.heal_btn.pressed.emit()
		check(a.hp == 50, "%s: and HEAL heals again (%d)" % [what, a.hp])
		g.queue_free()
		await process_frame
		_restore_profile(prof)
		save.clear()
		save.path = "user://run.json"


## A pause (a call, the back button) in the middle of it: the menu has the screen, and the run goes on after.
func test_kill_scene_gives_way_to_pause() -> void:
	var save: Node = root.get_node("Save")
	save.path = "user://test_kill.json"
	save.clear()
	var prof := _fresh_profile("test_kill_pause_profile")
	var g: Control = load("res://scenes/game.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.arena.debug_defeat()
	g.arena.hero.global_position += Vector3(2.0, 0, 1.5)      # not beside the boss
	g.checkpoint()
	var stood: Array = save.read().realm.hero_at
	g._on_finish_requested()
	for b: Button in g.find_children("*", "Button", true, false):
		if b.text == "BRUTAL":
			b.pressed.emit()
			break
	check(g.arena.in_kill_scene() and g.modulate.a == 0.0, "BRUTAL plays it and the HUD steps aside")
	await process_frame
	g.checkpoint()
	check(save.read().realm.hero_at == stood, "a save in the middle of it has Cain where he stood %s %s" % [save.read().realm.hero_at, stood])
	g.pause()
	check(save.read().realm.hero_at == stood, "and so has the one PAUSE makes")
	check(not g.arena.in_kill_scene() and g.modulate.a == 1.0 and g.paused, "PAUSE ends it and the menu can be seen")
	g.resume()
	check(g.arena.context_label() == "EAT" and int(prof.data.voice_levels.get("vesper", 0)) == 1, "then EAT, with BRUTAL's reward")
	g.queue_free()
	await process_frame
	_restore_profile(prof)
	save.clear()
	save.path = "user://run.json"


## Codex review of eb97cd2: a late change has to be whole when it lands. Hero time stops on the hit, so anything left
## of the old punch (the steering letting go, the old pose fading) would hang there for all to see. Real ticks and the
## skeleton's own update; the wrist is read after every modifier has run.
func test_a_late_change_is_whole_when_it_lands() -> void:
	_hurry(true)
	var prof := _fresh_profile("test_late_profile")
	var a: Node = preload("res://scripts/pews_arena.gd").new()
	root.add_child(a)
	await process_frame
	a.process_mode = Node.PROCESS_MODE_DISABLED
	for i in range(1, a._foes.size()):
		a._foes[i].dead = true
	a.encounter_started = true
	a.hero.process_mode = Node.PROCESS_MODE_ALWAYS          # only he moves
	var ground := StaticBody3D.new()                        # the arena's own is switched off with it
	ground.collision_layer = 1 | 2
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(shape)
	root.add_child(ground)
	var boss: Character3D = a.dummy
	var minion: Character3D = a._foes[0].actor
	var near_at := Vector3(0.45, 0.0077, -1.0)
	var seen := {}
	a.hero.skeleton.skeleton_updated.connect(func():
		for b in ["hand_r", "Head"]:
			seen[b] = a.hero.global_transform.affine_inverse() * (a.hero.skeleton.global_transform * a.hero.skeleton.get_bone_global_pose(a.hero.skeleton.find_bone(b)).origin))
	var m: Dictionary = a.moves.light[1].merged({"kind": "light"})
	var ticks := int(round(float(m.hit_at) * 60.0))
	var plain := {}                         # what a cross that was right from the start looks like, high and low
	for row: Array in [[true, -1], [false, -1], [true, 2], [false, 2], [true, 1], [false, 1], [true, 0], [false, 0], [true, -6], [false, -6]]:
		var to_low: bool = not row[0]
		var from_start: bool = row[1] == -1
		var what := "to %s, %s" % ["low" if to_low else "high", "from the start" if from_start else "%d ticks before it lands" % row[1]]
		a.hero._clear_actions()
		a.hero.pose_blend.reset()
		a.hero.time_scale = 1.0
		a.hero.velocity = Vector3.ZERO
		a.hero.global_position = Vector3(0, 0.01, 0)
		a._face(Vector3(0, 0, -1))
		await _ticks(12)
		a.hero.global_position = Vector3(0, 0.01, 0)
		a.dummy_hp = 200.0
		boss.dead = false
		boss._down_t = 0.55 if to_low else -1.0
		minion._down_t = -1.0 if to_low else 0.55
		minion.global_position = Vector3(0, 0.01, -1.0)
		boss.global_position = near_at if from_start else Vector3(6, 0.01, 0)
		a._landed = false
		a._lunge = {}
		a._move = m
		a._move_age = 0.0
		a.hero.act("cross", float(m.hit_at), boss if from_start else minion)
		var n_ticks := ticks + (6 if row[1] == -6 else 0)
		for i in n_ticks:
			if not from_start and row[1] > 0 and i == n_ticks - row[1]:
				boss.global_position = near_at
				a._re_aim()
			await _ticks(1)
			a._move_age += 1.0 / 60.0
		boss.global_position = near_at
		a._move_age = maxf(a._move_age, float(m.hit_at))
		var hp: float = a.dummy_hp
		a._check_hit()
		check(a.dummy_hp < hp, what + ": the boss takes it")
		for wait in [0, 1, 2]:                      # the frame it counts, and on into the hit-stop
			if wait > 0:
				await process_frame
			check(a.hero.low_reach.weight() == (1.0 if to_low else 0.0) or (from_start and to_low), "%s: steering all on or all off (%.2f)" % [what, a.hero.low_reach.weight()])
			check(a.hero.pose_blend.weight() == 0.0 or from_start, "%s: nothing left of the old pose (%.2f)" % [what, a.hero.pose_blend.weight()])
			if from_start:
				plain[to_low] = seen.duplicate()
			else:
				for b: String in seen:
					var off: float = seen[b].distance_to(plain[to_low][b])
					check(off < 0.06, "%s: %s where a plain one has it (%.2f m off, frame %d)" % [what, b, off, wait])
	a.queue_free()
	ground.queue_free()
	await process_frame
	_restore_profile(prof)
	_hurry(false)


## Codex review of babe9f4: calling the punch off has to let go of the body too, or a dodge, a counter's
## dash or a death keeps an arm stretched at someone who's behind him by now.
func test_a_called_off_low_strike_lets_go() -> void:
	var c := _fighter()
	var foe := _fighter()
	foe.global_position = Vector3(0, 0.01, 1.3)
	await _ticks(10)
	var feet := {}
	c.skeleton.skeleton_updated.connect(func():
		for b in ["foot_l", "foot_r"]:
			feet[b] = c.skeleton.global_transform * c.skeleton.get_bone_global_pose(c.skeleton.find_bone(b)).origin)
	var reach := func(what: String, hit_in: float, ticks: int) -> void:
		foe._down_t = 0.4
		c.act(what, hit_in, foe)
		await _ticks(ticks)
	for how: String in ["a dodge", "a dash", "a stop", "a knockback", "a heavy"]:
		await reach.call("cross", 0.15, 9)
		var w: float = c.low_reach.weight()
		check(w > 0.8, "%s: mid-reach first (%.2f)" % [how, w])
		match how:
			"a dodge": c.act("dodge")
			"a dash":                             # COUNTER stops the punch, then dashes before its own blow
				c.stop_act("cross")
				c.dash_t = 0.2
				c.dash_velocity = Vector3(0, 0, -10)
			"a stop": c.stop_act("cross")
			"a knockback": c.hit(Vector3(0, 1.2, 2), 0.8)
			"a heavy": c.act("heavy", 0.35)
		await _ticks(1)
		check(c.low_reach.weight() <= w and not c.low_reach.is_on(foe), "%s: letting go at once" % how)
		await _ticks(10 if how == "a knockback" else 6)          # a blow freezes him for a few ticks first
		check(c.low_reach.weight() == 0.0, "%s: gone a tenth of a second later (%.2f)" % [how, c.low_reach.weight()])
		await _ticks(100)
		c.global_position = Vector3(0, 0.01, 0)
		c.heading = 0.0
		c.model.rotation.y = 0.0
		await _ticks(5)
	# The same action, low then high, gets its own clip and its own arm back.
	var node := (c.tree.tree_root as AnimationNodeBlendTree).get_node("clip_cross") as AnimationNodeAnimation
	await reach.call("cross", 0.15, 9)
	check(node.animation == "cain/LowCross", "low")
	c.act("cross", 0.15)
	await _ticks(9)
	check(node.animation == "Punch_Cross" and c.low_reach.weight() == 0.0 and _bone(c, "hand_r").y > 1.1, "then high: the usual cross (%s, fist at %.2f m)" % [node.animation, _bone(c, "hand_r").y])
	await _ticks(60)
	# All three: the hand on him at the hit, both feet where the clip has them.
	for m: Array in [["punch", 0.12, "hand_l"], ["cross", 0.15, "hand_r"], ["hook", 0.22, "hand_r"]]:
		await reach.call(m[0], m[1], 2)
		var from := feet.duplicate()
		await _ticks(int(round(m[1] * 60.0)) - 1)
		check(c.low_reach.weight() > 0.9, "%s: on him at the hit (%.2f)" % [m[0], c.low_reach.weight()])
		for b: String in feet:
			check(from[b].distance_to(feet[b]) < 0.12, "%s: %s stays planted (%.2f m)" % [m[0], b, from[b].distance_to(feet[b])])
		await _ticks(60)
	# Without a ragdoll nothing ticks a dead body: it can't be left holding on.
	c.use_ragdoll = false
	await reach.call("hook", 0.22, 12)
	check(c.low_reach.weight() > 0.5, "mid-reach again")
	c.die()
	check(c.low_reach.weight() == 0.0 and c._low == "", "death lets go at once")
	await _ticks(3)
	c.revive()
	await _ticks(3)
	check(c.low_reach.weight() == 0.0, "and a revive doesn't bring it back")
	# The hunt ends mid-strike and he's taken out of the scene: there's nobody to reach for (Vig's rejoin, Dec 25).
	c.low_reach.start(foe, "r", 0.2)
	c.low_reach.step(0.2)
	check(c.low_reach.weight() > 0.9, "on him again")
	foe.get_parent().remove_child(foe)
	check(c.low_reach.weight() == 0.0, "gone from the scene: the hand lets go")
	root.add_child(foe)
	await _free_fighter(foe)
	await _free_fighter(c)


func _until(what: Callable, frames: int) -> void:
	for i in frames:
		if what.call():
			return
		await physics_frame
		await process_frame


## A light strike out of a roll: the roll stops carrying him, the punch shows, and the roll's i-frames
## run out on their own clock (only a special gives them up).
func test_light_strike_out_of_a_roll() -> void:
	var a := Arena.new()
	root.add_child(a)
	await process_frame
	a.enemy_attack_every = 99.0
	a._enemy_t = 99.0
	a.dummy.global_position = Vector3(9, 0, 9)
	await _ticks(5)
	a.dodge()
	await _ticks(6)
	var safe: float = a._iframes
	check(safe > 0.0, "rolling: i-frames on")
	a.light()
	check(a._iframes == safe, "the strike leaves the i-frames alone")
	await _ticks(3)
	check(not a.hero.is_acting("dodge") and not a.hero._shot_on("dodge") and a.hero._shot_on("punch"), "the punch replaces the roll")
	await _ticks(15)
	check(a.hero.speed() < 0.5, "and he isn't gliding (%.1f m/s)" % a.hero.speed())
	a.queue_free()
	await process_frame


## The fixes are looks: a cut between any two moves never jumps a hand across the screen in a frame.
func test_moves_run_into_each_other() -> void:
	var c := _fighter()
	c.guard = true
	await _ticks(40)
	for pair in [["heavy", "dodge"], ["cross", "punch"], ["hook", "hit_chest"], ["dodge", "heavy"]]:
		c.act(pair[0], 0.2)
		await _ticks(16)
		var before := _shown_head(c)
		var tick := Engine.get_physics_frames()
		c.act(pair[1], 0.2)
		await _ticks(1)
		await process_frame
		var ticks := maxi(1, Engine.get_physics_frames() - tick)      # a busy machine runs a few in one frame, and he keeps moving
		check(_shown_head(c).distance_to(before) < 0.2 * ticks, "%s into %s: no jump (%.2f m in %d ticks)" % [pair[0], pair[1], _shown_head(c).distance_to(before), ticks])
		await _ticks(100)
	await _free_fighter(c)


var _shown := {}


## The head as drawn (after the skeleton's modifiers), in the hero's own space.
func _shown_head(c: Character3D) -> Vector3:
	if not c.has_meta("watched"):
		c.set_meta("watched", true)
		c.skeleton.skeleton_updated.connect(func(): _shown[c] = c.skeleton.get_bone_global_pose(c.skeleton.find_bone("Head")).origin)
		c.skeleton.force_update_all_bone_transforms()
	return _shown.get(c, c.skeleton.get_bone_global_pose(c.skeleton.find_bone("Head")).origin)


## A hit's sparks start switched off and are only lit once they're in place (Godot 4.8 draws a burst
## that is already emitting when it's added at the world origin).
func test_sparks_start_at_the_hit() -> void:
	var holder := Node3D.new()
	root.add_child(holder)
	var lit_early := []
	holder.child_entered_tree.connect(func(n_): lit_early.append((n_ as CPUParticles3D).emitting))
	var p: CPUParticles3D = root.get_node("Feel").burst(Vector3(5, 2, 0), 0.6, holder)
	check(lit_early == [false], "off while it's being placed")
	check(p.emitting and p.global_position.is_equal_approx(Vector3(5, 2, 0)), "lit at the hit")
	holder.queue_free()
	await process_frame


## Review of 95847e0: every number you feel in a fight is a live TUNE slider and acts at once.
func test_arena_tune_live() -> void:
	var a := Arena.new()
	root.add_child(a)
	await process_frame
	for k in ["dodge_iframes", "dodge_cooldown", "double_tap", "string_gap", "cancel_bonus", "damage_scale",
			"dummy_max_hp", "pipe_durability", "break_mult", "hold_time", "swipe_min", "combo_gap", "cancel_window"]:
		check(a.TUNE.has(k) and k in a, "TUNE slider " + k)
	a.damage_scale = 2.0
	a.cancel_bonus = 0.5
	a.string_gap = 0.4
	a.pipe_durability = 7.0
	a.break_mult = 4.0
	a.dummy_max_hp = 20.0
	await process_frame
	var c: Combat = a.combat
	check(c.damage_scale == 2.0 and c.cancel_bonus == 0.5 and c.string_gap == 0.4, "sliders reach the rules live")
	check(float(c.land(c.light()).damage) == 16.0, "damage_scale doubles a jab")
	check(c.pick_up("pipe") and c.durability == 7, "pipe durability slider")
	check(a.dummy_hp <= 20.0, "dummy HP slider caps the dummy")
	a.dodge_iframes = 0.5
	a.dodge_cooldown = 1.5
	a.dodge()
	check(is_equal_approx(a._iframes, 0.5) and is_equal_approx(a._dodge_cd, 1.5), "dodge sliders")
	a.queue_free()
	await process_frame


## Review of 95847e0: a swing connects at its hit_at, not the first frame, and mashing waits for recover.
func test_hit_timing_and_buffer() -> void:
	var a := Arena.new()
	root.add_child(a)
	await process_frame
	a.dummy.position = a.hero.position + Vector3(0, 0, 1.0)
	a.enemy_attack_every = 99.0
	a._enemy_t = 99.0
	await physics_frame
	a.light()
	check(a._move.get("id", "") == "jab", "jab started")
	a.light()
	check(a._move.id == "jab" and a._queued.get("kind", "") == "light", "a mashed tap waits in the buffer")
	await physics_frame
	await process_frame
	check(a.hits_landed == 0, "no contact on the first frame")
	var t := 0.0
	while a.hits_landed == 0 and t < 1.0:
		await process_frame
		t += a.get_process_delta_time()
	check(a.hits_landed == 1 and a._move_age >= float(a._move.get("hit_at", 9.0)) - 0.001, "jab lands at its hit_at")
	t = 0.0
	while a._move.get("id", "") == "jab" and t < 1.5:
		await process_frame
		t += a.get_process_delta_time()
	check(a._move.get("id", "") == "cross", "the buffered tap becomes the cross after recover")
	a.queue_free()
	await process_frame


## Review of 95847e0: a special cancels a roll's i-frames, and waits out a stagger instead of breaking it.
func test_special_rules_in_arena() -> void:
	var a := Arena.new()
	root.add_child(a)
	await process_frame
	a.enemy_attack_every = 99.0
	a._enemy_t = 99.0
	a.dodge()
	await physics_frame
	await process_frame
	check(a._iframes > 0.0, "the roll gives i-frames")
	a.special("toward")
	check(a._iframes == 0.0 and a.last_special.get("id", "") != "", "a special out of a roll drops the i-frames")
	a.hero.stop_act("lunge")
	a.combat.cooldowns.clear()
	a._move = {}
	a.hero.act("knockback")
	await physics_frame
	await process_frame
	a.last_special = {}
	a.special("away")
	check(a.hero.is_acting("knockback") and a.last_special.is_empty() and a._queued.get("dir", "") == "away",
		"a special during a stagger is queued, the knockback plays on")
	a.queue_free()
	await process_frame


## Review of 95847e0: the double-tap is a dodge unless the tap before it was a light that connected.
func test_double_tap_resolves() -> void:
	var a := Arena.new()
	root.add_child(a)
	await process_frame
	a._last_light_landed = false
	a.double_tap_input()
	check(a._dodge_cd > 0.0, "double-tap after a whiff = dodge")
	a._dodge_cd = 0.0
	a._move = {}
	a._last_light_landed = true
	a.double_tap_input()
	# Free-flow (Nov 26): the dummy is out of reach, so the light starts as a lunge toward it.
	var started: Dictionary = a._move if not a._move.is_empty() else a._lunge.get("move", {})
	check(a._dodge_cd == 0.0 and started.get("kind", "") == "light", "double-tap after a landed light = light")
	a.queue_free()
	await process_frame


## Review of 95847e0: keyboard and pad reach all four specials and the heavy, and the legend shows them.
func test_keyboard_reaches_every_special() -> void:
	var a := Arena.new()
	root.add_child(a)
	await process_frame
	a.dummy.position = a.hero.position + Vector3(2.0, 0, 0)
	await process_frame
	var t: Vector2 = a.target_screen_dir()
	check(t.length() > 1.0, "dummy on screen")
	var got := {}
	for v in [t.normalized(), -t.normalized(), Vector2(0, -1).rotated(0.0), Vector2(0, 1), Vector2.ZERO]:
		a.combat.cooldowns.clear()
		a._move = {}
		a._queued = {}
		a._end_lunge()                 # free-flow: each press starts fresh, not behind the last lunge
		a.last_special = {}
		a.stick_special(v)
		got[a.last_special.get("id", "?")] = true
	for id in ["lunge", "spin", "launcher", "sweep"]:
		check(got.has(id), "keyboard reaches " + id)
	var ctl: Node = root.get_node("Controls")
	for act in ["heavy", "special"]:
		check(InputMap.has_action(act) and ctl.ACTIONS.has(act), "action " + act)
	a.queue_free()
	await process_frame
	var g: Node = load("res://scenes/game.tscn").instantiate()
	root.add_child(g)
	await process_frame
	var text := ""
	for l in g.find_children("*", "Label", true, false):
		text += (l as Label).text + " "
	check("HEAVY" in text and "SPECIAL" in text, "legend lists HEAVY and SPECIAL")
	g.arena.hold_time = 0.55
	g.arena.swipe_min = 99.0
	g.arena.double_tap = 0.33
	await process_frame
	check(g.pad.hold_time == 0.55 and g.pad.swipe_min == 99.0 and g.pad.double_tap == 0.33, "pad sliders act live")
	g.queue_free()
	await process_frame


## Review of 95847e0: dying, then PAUSE -> QUIT -> CONTINUE, must not bring the run back.
func test_death_cannot_escape_through_save() -> void:
	var save: Node = root.get_node("Save")
	save.path = "user://test_death.json"
	save.clear()
	var g: Node = load("res://scenes/game.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.arena.hp = 0
	g.arena.hero.die(Vector3.ZERO)
	g.arena.hero_died.emit()
	g.pause()
	g.save_for_quit()
	check(not save.exists(), "no save survives a death (pause + quit)")
	g.queue_free()
	await process_frame
	save.write({"level": 2, "score": 3, "hp": 0})
	g = load("res://scenes/game.tscn").instantiate()
	root.add_child(g)
	await process_frame
	check(g.arena.hp == g.arena.max_hp and int(g.level) == 1, "a 0 HP save starts a new run")
	g.queue_free()
	await process_frame
	save.clear()
	save.path = "user://run.json"


# ---------------------------------------------------------------- Hunter M2: The Pews domain rules

func test_pews_stalking_rules() -> void:
	var Pews = preload("res://scripts/pews_rules.gd")
	var p = Pews.new()
	var studied := 0.0
	studied = p.tick_stalking(studied, 4.0, PI, false, false, 1.0)
	check(studied > 0.0 and studied < 100.0, "target behind the enemy inside 6m and outside its 60-degree view cone studies")
	var sneaking := p.tick_stalking(0.0, 4.0, PI, true, false, 1.0)
	check(sneaking > studied, "sneaking studies faster")
	var reset := p.tick_stalking(80.0, 4.0, 0.0, false, true, 0.1)
	check(reset == 0.0, "being seen resets stalking")
	var full := p.tick_stalking(99.0, 4.0, PI, false, false, 1.0)
	check(full == 100.0, "studied meter caps at 100")
	var outside := p.tick_stalking(0.0, 7.0, PI, false, false, 1.0)
	check(outside == 0.0, "outside study radius does not fill meter")

func test_pews_boss_two_phases_and_finishers() -> void:
	var Pews = preload("res://scripts/pews_rules.gd")
	var p = Pews.new()
	var first: Dictionary = p.hit_boss(999.0)
	check(first.get("phase_changed", false) and int(first.get("phase", 0)) == 2, "Vesper enters phase two instead of dying after phase one")
	var second: Dictionary = p.hit_boss(999.0)
	check(second.get("defeated", false), "Vesper is defeated only after phase two")
	var clean = Pews.new()
	clean.hit_boss(999.0)
	clean.hit_boss(999.0)
	var clean_result: Dictionary = clean.finish("CLEAN")
	check(clean_result.get("corruption", -1) == 5 and clean_result.get("parts", 0) > 0 and clean_result.get("trophy", false), "CLEAN gives intact trophy, parts and +5 corruption")
	check(clean_result.get("extra_special_slots", 0) == 0, "CLEAN does not grant a brutal slot")
	var trophies: Variant = clean.get("trophies")
	check(trophies is Array and trophies.has("vesper"), "CLEAN permanently records Vesper's intact trophy")
	var brutal = Pews.new()
	brutal.hit_boss(999.0)
	brutal.hit_boss(999.0)
	var brutal_result: Dictionary = brutal.finish("BRUTAL")
	check(brutal_result.get("corruption", -1) == 15 and brutal_result.get("extra_special_slots", 0) == 1, "BRUTAL grants +1 special slot and +15 corruption")
	check(brutal_result.get("parts", 999) < clean_result.get("parts", 0), "BRUTAL yields fewer crafting parts")
	var slots: Variant = brutal.get("extra_special_slots")
	check(slots is Dictionary and int(slots.get("vesper", 0)) == 1, "BRUTAL permanently records Vesper's extra special slot")
	check(brutal.eat().get("voice_unlocked", false), "EAT unlocks Vesper as a voice")
	var voices: Variant = brutal.get("unlocked_voices")
	check(voices is Array and voices.has("vesper"), "EAT permanently records Vesper in the voice collection")
	check(not brutal.eat().get("voice_unlocked", true), "EAT cannot unlock the same voice twice")
	check(brutal.heal_boss(999.0) == 0.0, "defeated boss cannot heal")
	var wounded = Pews.new()
	wounded.hit_boss(30.0)
	check(wounded.heal_boss(999.0) == 30.0, "Laying of Hands heals only missing HP up to the phase cap")
	check(wounded.boss_hp == 140.0, "boss healing cannot exceed current phase maximum")

func test_pews_collection_plate_hazard() -> void:
	var Pews = preload("res://scripts/pews_rules.gd")
	var p = Pews.new()
	var result: Dictionary = p.collect_plate()
	check(result.get("cash", 0) > 0, "collection plate yields cash")
	check(result.get("heat", 0) > 0, "collection plate raises heat")


func test_pews_ambush_and_scavenging() -> void:
	var Pews = preload("res://scripts/pews_rules.gd")
	var p = Pews.new()
	p.tick_stalking(0.0, 4.0, PI, false, false, 20.0)
	check(p.studied == 100.0 and not p.ambush_ready(), "full study from 4 m is not close enough to ambush (M2 review)")
	p.tick_stalking(p.studied, 2.5, PI, false, false, 0.1)
	check(p.ambush_ready(), "full study within ambush_range enables an ambush")
	check(p.start_ambush().get("free_first_special", false), "ambush staggers the target and grants a free opener")
	var loot: Dictionary = p.scavenge("stained_glass")
	check(loot.get("item", "") == "stained_glass" and loot.get("parts", 0) == 2, "scavenge collects realm-specific materials")
	check(not p.scavenge("not_real").has("item"), "unknown loot cannot be collected")


func test_pews_content_is_data_driven() -> void:
	var data: Dictionary = GameData.load_json("pews")
	check(data.get("boss", {}).get("id", "") == "vesper", "Pews boss comes from data")
	check(data.get("boss", {}).get("phase_hp", []).size() == 2, "Vesper has exactly two data-driven phases")
	for move: Dictionary in data.get("boss", {}).get("moves", {}).values():
		check(float(move.get("telegraph", 0.0)) >= 0.5, "every Vesper move has a telegraph of at least half a second")
	check(data.get("loot", []).size() >= 3, "Pews has realm-specific scavenging loot")


## Nov 23 (PR #20 review): Pews numbers must live in data with a slider, not as literals in the scene.
func test_pews_numbers_have_data_and_sliders() -> void:
	var Tuning = preload("res://scripts/pews_tuning.gd")
	var data: Dictionary = GameData.load_json("pews")
	var missing: Array = []
	for key: String in Tuning.PATHS:
		var at: Variant = data
		for step in Tuning.PATHS[key]:
			at = at[step] if (at is Array and int(step) < at.size()) or (at is Dictionary and at.has(step)) else null
			if at == null:
				break
		if at == null or not Tuning.TUNE.has(key):
			missing.append(key)
	check(missing.is_empty(), "every Pews tuning path resolves in data/pews.json and has a slider range %s" % [missing])
	for key in ["sermon_radius", "flock_radius", "flock_duration", "flock_tick", "minion_attack_range",
			"minion_hit_range", "minion_chase_max", "interact_radius", "boss_first_cooldown"]:
		check(Tuning.PATHS.has(key), "Pews slider exists: " + key)
	var src := FileAccess.get_file_as_string("res://scripts/pews_arena.gd")
	for literal in ["distance < 4.0", "_flock_time = 4.0", "_flock_cd = 1.25", "< 2.4", "d < 1.9", "< 2.1", "d < 5.0"]:
		check(not src.contains(literal), "no bare gameplay number left in pews_arena.gd: " + literal)


## Nov 23 (PR #20 review): a mid-fight CONTINUE brought dead minions back, and Vesper kept the dummy's colour.
func test_pews_dead_minions_stay_dead_and_vesper_is_tinted() -> void:
	var PewsArena = preload("res://scripts/pews_arena.gd")
	var a = PewsArena.new()
	root.add_child(a)
	await process_frame
	var painted: Node = a.dummy.skeleton.get_node_or_null("PaintedBody")
	if painted != null:
		check(painted.who == "vesper", "Vesper wears his own body")
	else:                                  # his model isn't in the repo yet: the mannequin, in his colour
		var albedo: Color = a.dummy._mats[0].get_shader_parameter("albedo")
		check(albedo.is_equal_approx(Color("8b718f")), "Vesper's material carries his own tint")
	a._foes[0].dead = true
	var state: Dictionary = a.save_state()
	check(state.get("dead_foes", []) == ["Zealot"], "checkpoint records the dead Zealot")
	var b = PewsArena.new()
	root.add_child(b)
	await process_frame
	b.restore_state(state)
	check(b._foes[0].dead and not b._foes[1].dead, "CONTINUE keeps the Zealot dead and the Choir alive")
	check(not b._foes[0].bar.visible and b._foes[1].bar.visible, "a body has no HP bar over it after CONTINUE")
	var old: Dictionary = state.duplicate()
	old.erase("dead_foes")
	old.erase("dead_foe_ix")              # M6 added the index list; a v3 save has neither
	var c = PewsArena.new()
	root.add_child(c)
	await process_frame
	c.restore_state(old)
	check(not c._foes[0].dead, "a v3 save from before dead_foes still loads")
	for n in [a, b, c]:
		n.queue_free()
	await process_frame


func test_pews_arena_starts_in_the_church() -> void:
	var PewsArena = preload("res://scripts/pews_arena.gd")
	var arena = PewsArena.new()
	root.add_child(arena)
	await process_frame
	check(arena.dummy.name == "Vesper", "Pews arena loads Vesper instead of the training dummy")
	check(arena.rules != null and arena.rules.boss_phase == 1, "Pews arena owns a fresh two-phase boss encounter")
	check(arena.get_node_or_null("PaintedRoom/Altar") != null, "Pews arena builds the church altar")
	arena.queue_free()
	await process_frame


## Scene regression: cumulative hits must transition both boss phases.
func test_pews_cumulative_boss_damage() -> void:
	var PewsArena = preload("res://scripts/pews_arena.gd")
	var a = PewsArena.new()
	root.add_child(a)
	await process_frame
	a.encounter_started = true
	a.rules.engaged = true
	# Simulate a nonlethal parent hit: the inherited controller owns dummy_hp.
	a.dummy_hp = 110.0
	a.rules.boss_hp = a.dummy_hp
	check(is_equal_approx(a.rules.boss_hp, 110.0), "partial damage visible to boss rules")
	a._begin_boss_move()
	check(a._boss_telegraph > 0.0 and a._warn.visible, "Vesper starts a visibly telegraphed move")
	a.dummy_hp = -5.0
	a._ko({"damage": 10.0})
	check(a._boss_telegraph == 0.0 and a._boss_move.is_empty() and not a._warn.visible,
		"phase break cancels the active telegraph and its move")
	check(a.rules.boss_phase == 2 and not a.rules.boss_defeated, "cumulative phase one damage triggers phase two")
	check(a.dummy_hp > 0.0 and is_equal_approx(a.dummy_hp, a.rules.boss_hp), "phase two starts at synchronized HP")
	a.dummy_hp = -2.0
	a._ko({"damage": 12.0})
	check(a.boss_defeated and a.rules.boss_defeated, "cumulative phase two damage defeats Vesper")
	a.queue_free()
	await process_frame


func test_pews_pre_engagement_minion_hit() -> void:
	var PewsArena = preload("res://scripts/pews_arena.gd")
	var a = PewsArena.new()
	root.add_child(a)
	await process_frame
	var foe: Dictionary = a._foes[0]
	a.hero.position = a.dummy.position + Vector3(0, 0, 1)
	foe.actor.position = a.dummy.position + Vector3(0.3, 0, 0)
	a.can_pick_up = true
	a.pick_up()
	a.combat.durability = 0
	var boss_hp: float = a.dummy_hp
	a.light()
	await physics_frame
	await physics_frame
	a._move_age = float(a._move.hit_at)
	a._check_hit()
	check(a.hits_landed == 1 and a.dummy_hp == boss_hp and foe.hp < foe.max_hp and not a.encounter_started,
		"the defensive swing hits the minion without damaging or engaging Vesper")
	check(a.combat.weapon.is_empty() and a._held == null and a._pickup != null,
		"the minion hit breaks and replaces the pipe")
	a.queue_free()
	await process_frame


func test_pews_minions_pursue_and_stand_down() -> void:
	var a = preload("res://scripts/pews_arena.gd").new()
	root.add_child(a)
	await process_frame
	var foe: Dictionary = a._foes[0]
	a.hero.position = foe.actor.position + Vector3(3, 0, 0)
	a._foe_ai(0.0)
	check(foe.actor.move_input.is_equal_approx(Vector2(0.7, 0.0)), "minion pursues on the player's axis")
	foe.warn.visible = true
	a.rules.boss_phase = 2
	a.dummy_hp = 0.0
	a._ko({})
	check(a.boss_defeated and foe.actor.move_input == Vector2.ZERO and not foe.warn.visible,
		"minions stop moving and drop their warning at Vesper's defeat")
	a.queue_free()
	await process_frame


func test_pews_ambush_ignores_existing_cooldown() -> void:
	var a = preload("res://scripts/pews_arena.gd").new()
	root.add_child(a)
	await process_frame
	a._nearest_plate = null
	a._nearest_loot = null
	a.can_pick_up = false
	a.rules.studied = 100.0
	a.rules.distance = 2.0
	a.context_action()
	var move_id: String = a.moves.specials.toward.id
	a.combat.cooldowns[move_id] = 5.0
	a.special("toward")
	check(a.last_special.get("id", "") == move_id and not a._ambush_free_special,
		"ambush starts the same special even while it is cooling down")
	check(not a.combat.cooldowns.has(move_id), "the free opener starts no new cooldown")
	a.queue_free()
	await process_frame


# ---------------------------------------------------------------- Hunter M3: profile + lair

const LairRules = preload("res://scripts/lair_rules.gd")


func _fresh_profile(file: String) -> Node:
	var prof: Node = root.get_node("Profile")
	prof.path = "user://%s.json" % file
	prof.reset()
	return prof


func _restore_profile(prof: Node) -> void:
	prof.reset()
	prof.path = "user://profile.json"
	prof.load_profile()


## M2 review: rewards lived in the run save and NEW GAME wiped them.
func test_profile_survives_new_game_and_death() -> void:
	var save: Node = root.get_node("Save")
	save.path = "user://test_prof_run.json"
	var prof := _fresh_profile("test_prof")
	LairRules.gain(prof.data, {"cash": 30, "heat": 12, "parts": 7, "corruption": 15})
	LairRules.add_trophy(prof.data, "vesper")
	LairRules.add_voice(prof.data, "vesper")
	prof.save()
	save.write({"where": "pews", "hp": 50})
	save.clear()                          # what NEW GAME and GAME OVER do
	prof.load_profile()
	check(int(prof.data.cash) == 30 and int(prof.data.heat) == 12 and int(prof.data.parts) == 7
		and int(prof.data.corruption) == 15 and prof.data.trophies == ["vesper"] and prof.data.voices == ["vesper"],
		"cash, heat, parts, corruption, trophies and voices survive NEW GAME")
	var g: Node = load("res://scenes/game.tscn").instantiate()
	root.add_child(g)
	await process_frame
	await process_frame
	check(g.where == "pews" and g.profile_label.text.begins_with("$30  HEAT 12  PARTS 7  CORR 15"),
		"the HUD shows the profile in the Pews: " + g.profile_label.text)
	check(not g.hud.text.contains("ROUND"), "no training ROUND on the Pews HUD")
	g.queue_free()
	await process_frame
	save.clear()
	save.path = "user://run.json"
	_restore_profile(prof)


## Save v4: an old v3 run's rewards move into the profile exactly once.
func test_save_v3_rewards_move_to_profile_once() -> void:
	var save: Node = root.get_node("Save")
	save.path = "user://test_v3.json"
	var prof := _fresh_profile("test_prof_v3")
	var f := FileAccess.open(save.path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"level": 1, "score": 0, "hp": 80, "_version": 3, "pews": {"phase": 2,
		"cash": 10, "heat": 8, "parts": 8, "corruption": 5, "inventory": {"candle": 1},
		"trophies": ["vesper"], "unlocked_voices": ["vesper"], "extra_special_slots": {"vesper": 1}}}))
	f.close()
	var d: Dictionary = save.read()
	check(d.realm.get("looted", []) == ["candle"], "the v3 run's looted props stay looted")
	check(int(d._version) == 6 and d.where == "pews" and int(d.realm.phase) == 2 and not d.realm.has("cash"),
		"v3 -> v4 keeps the encounter, drops the rewards from the run")
	save.read()
	check(int(prof.data.cash) == 10 and int(prof.data.parts) == 8 and int(prof.data.inventory.candle) == 1
		and prof.data.trophies == ["vesper"] and int(prof.data.voice_levels.vesper) == 1,
		"the old rewards land in the profile once (read twice, cash %d)" % int(prof.data.cash))
	save.clear()
	save.path = "user://run.json"
	_restore_profile(prof)


func test_lair_rules_workshop_and_bag() -> void:
	var p := LairRules.blank()
	var lair := GameData.load_json("lair")
	var rec := GameData.load_json("recipes")
	var trap := LairRules.recipe(rec, "glass_trap")
	check(LairRules.craft_block(p, trap, lair) == "NEED PARTS", "no parts, no trap")
	p.parts = 10
	p.inventory = {"stained_glass": 1}
	check(LairRules.craft(p, trap, lair) and int(p.parts) == 6 and int(p.inventory.glass_trap) == 1
		and not p.inventory.has("stained_glass"), "crafting spends parts and glass, makes a trap")
	var grip := LairRules.recipe(rec, "reinforced_grip")
	p.parts = 100
	p.inventory["censer_chain"] = 9
	for i in 5:
		LairRules.craft(p, grip, lair)
	check(int(p.upgrades.reinforced_grip) == int(grip.max_level) and LairRules.craft_block(p, grip, lair) == "MAXED",
		"upgrades stop at max level")
	check(LairRules.durability_bonus(p, rec) == int(grip.max_level) * int(grip.durability), "grip adds durability")
	var q := LairRules.blank()
	check(LairRules.add_item(q, "candle", 300, lair) == int(lair.inventory.slots) * int(lair.inventory.stack),
		"the bag holds 24 stacks of 9 and no more")
	check(LairRules.slots_used(q, int(lair.inventory.stack)) == int(lair.inventory.slots), "24 slots used")


func test_lair_rules_wall_voices_heat_raid() -> void:
	var tro := GameData.load_json("trophies")
	var lair := GameData.load_json("lair")
	var p := LairRules.blank()
	LairRules.add_trophy(p, "vesper")
	check(p.wall[0] == "vesper" and float(LairRules.perks(p, tro).special_damage) > 0.0, "a new trophy hangs in the offence row")
	check(LairRules.place_trophy(p, 3, "vesper") and p.wall[0] == "" and p.wall[3] == "vesper"
		and int(LairRules.perks(p, tro).max_hp) == int(tro.trophies.vesper.defence.max_hp), "moving it is free and the defence row gives HP")
	LairRules.place_trophy(p, 5, "vesper")
	check(int(LairRules.perks(p, tro).heat_per_night) == int(tro.trophies.vesper.utility.heat_per_night), "utility row: heat falls faster")
	check(not LairRules.place_trophy(p, 1, "rook"), "trophies you don't own can't hang")
	LairRules.add_voice(p, "vesper")
	check(LairRules.voice_slots(p) == {"up": "vesper"}, "an eaten voice takes slot 1 = UP")
	LairRules.equip_voice(p, 1, "vesper")
	check(LairRules.voice_slots(p) == {"down": "vesper"}, "slot 2 = DOWN; a voice sits in one slot")
	var v := GameData.load_json("voices/vesper")
	check(float(LairRules.voice_move(v, 2).damage) == float(v.special.damage) + 2.0 * float(v.special.per_level), "BRUTAL levels add damage")
	# Heat: below the line a night passes; at the line a raid waits.
	p.heat = 30
	var r := LairRules.arrive_home(p, lair, LairRules.perks(p, tro))
	check(not r.raid and int(p.heat) == 30 - int(lair.heat.per_night) - int(tro.trophies.vesper.utility.heat_per_night) and int(p.nights) == 1,
		"a night: heat -10 and the utility perk")
	p.heat = int(lair.heat.raid_at)
	r = LairRules.arrive_home(p, lair, {})
	check(r.raid and p.raid_pending and int(p.nights) == 1, "heat at the raid line: a raid, the night waits")
	p.parts = 20
	r = LairRules.raid_over(p, false, lair, {})
	check(int(r.parts_lost) == int(floor(20 * float(lair.raid.lose_parts_fraction))) and int(p.parts) == 20 - int(r.parts_lost)
		and not p.raid_pending and int(p.raids_lost) == 1, "a lost raid costs some parts, never the save")
	check(LairRules.corruption_band(33, lair) == 0 and LairRules.corruption_band(34, lair) == 1 and LairRules.corruption_band(67, lair) == 2,
		"three corruption looks: 0-33, 34-66, 67-100")


## The raid in the scene: traps fire on their own; dying in a raid isn't GAME OVER.
func test_lair_raid_scene() -> void:
	var save: Node = root.get_node("Save")
	save.path = "user://test_lair_run.json"
	var prof := _fresh_profile("test_prof_lair")
	prof.data.parts = 10
	prof.data.traps = ["glass_trap", "", ""]
	prof.data.heat = 80
	prof.data.raid_pending = true
	prof.save()
	save.write({"where": "lair"})
	var g: Node = load("res://scenes/game.tscn").instantiate()
	root.add_child(g)
	await process_frame
	await process_frame
	var a = g.arena
	check(g.where == "lair" and a.name == "LairArena" and g.find_child("RaidWarning", true, false) != null,
		"a pending raid greets you in the lair")
	a.start_raid()
	var spot: Vector3 = a._trap_nodes[0].global_position
	a._foes[0].actor.global_position = spot
	a._traps()
	check(a.traps_fired == 1 and prof.data.traps[0] == "", "a set trap fires on a raider and is spent")
	a.hp = 0
	a.hero.die(Vector3.ZERO)
	a.raid_failed()
	check(not a.raid_active and not g.over and save.exists() and int(prof.data.parts) < 10 and int(prof.data.raids_lost) == 1
		and not a.hero.dead and a.hp > 0, "losing the raid costs parts, not the save or the run")
	check(int(save.read().get("hp", 0)) == a.hp and a.hp == int(a.max_hp * float(a.cfg.raid.revive_hp_fraction)),
		"the revived HP after a lost raid is what the save holds")
	g.queue_free()
	await process_frame
	save.clear()
	save.path = "user://run.json"
	_restore_profile(prof)


## Second fresh-eyes note on PR #23: quitting mid-raid restarted it from wave 1. CONTINUE now picks
## the raid up at the wave you left, with no warning sheet in between (Duff, Nov 24: port the fix).
func test_raid_resumes_at_its_wave() -> void:
	var save: Node = root.get_node("Save")
	save.path = "user://test_lair_resume.json"
	var prof := _fresh_profile("test_prof_resume")
	prof.data.heat = 80
	prof.data.raid_pending = true
	prof.save()
	save.write({"where": "lair"})
	var g: Node = load("res://scenes/game.tscn").instantiate()
	root.add_child(g)
	await process_frame
	await process_frame
	g.arena.start_raid()
	g.arena._next_wave()                       # wave 2 of the raid is on
	g.save_for_quit()
	check(int(save.read().get("realm", {}).get("raid_wave", 0)) == 2, "quitting mid-raid saves the wave")
	g.queue_free()
	await process_frame
	g = load("res://scenes/game.tscn").instantiate()
	root.add_child(g)
	await process_frame
	await process_frame
	var a = g.arena
	check(a.raid_active and a.raid_wave == 2 and g.find_child("RaidWarning", true, false) == null
		and a._foes.any(func(f): return not f.dead), "CONTINUE resumes the raid at wave 2, raiders in the room")
	g.queue_free()
	await process_frame
	save.write({"where": "lair"})
	g = load("res://scenes/game.tscn").instantiate()
	root.add_child(g)
	await process_frame
	await process_frame
	check(not g.arena.raid_active and g.find_child("RaidWarning", true, false) != null, "a raid not yet started still opens with the warning")
	g.queue_free()
	await process_frame
	save.clear()
	save.path = "user://run.json"
	_restore_profile(prof)


## M2 review leftovers: the Pews has no training-dummy sliders, SKIP LEVEL downs Vesper.
func test_pews_training_leftovers_gone() -> void:
	var a = preload("res://scripts/pews_arena.gd").new()
	root.add_child(a)
	await process_frame
	var Tune = preload("res://scripts/tune_panel.gd")
	var spec: Dictionary = Tune.spec_of(a)
	for k in ["enemy_attack_every", "enemy_telegraph", "enemy_damage", "dummy_max_hp"]:
		check(not spec.has(k), "no dead slider in the Pews: " + k)
	check(spec.has("damage_scale") and spec.has("low_hp_at"), "the live sliders stay")
	a.debug_defeat()
	check(a.boss_defeated and a.rules.boss_phase == 2, "SKIP LEVEL defeats Vesper through both phases")
	a.queue_free()
	await process_frame


## M2 review: COLLECT PLATE and RETURN HOME were wider than the context button. It's round since Dec 31 2026: every word
## it ever says fits inside the circle at a size a phone can read, and none of them makes the button bigger.
func test_context_labels_fit() -> void:
	var g: Node = load("res://scenes/game.tscn").instantiate()
	root.add_child(g)
	await process_frame
	for text in ["COLLECT PLATE", "COLLECT", "RETURN HOME", "HOLD: SCAVENGE", "SEARCHING ●●●○○", "AMBUSH", "SILENT KILL", "TAKEDOWN", "FINISHER",
			"FINISH", "EAT", "PICK UP", "SHATTER", "LOOPHOLE", "ROB VAULT", "SPIN SLOT", "TROPHY WALL", "WORKSHOP", "COLD ROOM", "VOICES", "FURFUR'S CAGE", "MAP ROOM", "SET TRAP"]:
		_words_fit(g.pick_btn, text)
	for text in ["COUNTER", "COUNTER\n> ! <"]:
		_words_fit(g.counter_btn, text)
	_words_fit(g.dodge_btn, "DODGE")
	for text in ["SNEAK", "SNEAK: ON"]:
		_words_fit(g.sneak_btn, text)
	for text in ["SIGHT", "SIGHT: ON"]:
		_words_fit(g.sight_btn, text)
	g.queue_free()
	await process_frame


func _words_fit(b: Button, text: String) -> void:
	b.say(text)
	var ls: PackedStringArray = b.lines()
	var n: int = b.letters(ls)
	check(b._fits(ls, n) and n >= 20, "%s fits its round button at %d (%s)" % [text.replace("\n", " "), n, " / ".join(ls)])
	check(b.get_combined_minimum_size().x <= b.radius * 2.0, "%s doesn't push its button wider" % text)


## Duff, Dec 31 2026: "Buttons need spacing ... think of wrr and how its buttons work without losing the analog strike
## feature that I like". COUNTER stood 12 units off the STRIKE ring and 18 over DODGE. Now everything a thumb presses
## has GAP_ROUND of bare glass round it and is whole on the screen: both hands, the narrowest and the widest phone, a
## tablet. STRIKE stands where it stood, as big as it was.
func test_the_thumbs_buttons_have_room() -> void:
	_uncap(true)
	const Screens = preload("res://tests/wide_screens.gd")
	check(SwipePad.HOME == Vector2(118, 146) and SwipePad.RING == 70.0, "STRIKE is where it was and as big")
	var pad_ := SwipePad.new()
	check([pad_.hold_time, pad_.double_tap, pad_.swipe_min] == [0.3, 0.25, 60.0], "and listens for the same tap, hold and swipe")
	pad_.free()
	var s: Node = root.get_node("Settings")
	var save: Node = root.get_node("Save")
	save.path = "user://test_room.json"
	for size: Vector2i in [Vector2i(960, 540), Vector2i(1170, 540), Vector2i(1200, 540), Vector2i(960, 720)]:
		for n in 2 * s.TEXT_SCALES.size():
			var left: bool = n % 2 == 1
			s.values["left_handed"] = left
			s.values["text_size"] = n / 2
			var v := SubViewport.new()
			v.size = size
			root.add_child(v)
			var g := Screens.crowded(v)
			await process_frame
			await process_frame
			var where := "%dx%d, text %d%s" % [size.x, size.y, n / 2, ", left-handed" if left else ""]
			var round_: Array = [["STRIKE", g.pad.global_position + g.pad.home(), SwipePad.RING], ["MOVE", g.stick.global_position + g.stick.home(), 60.0]]
			for b: Button in [g.pick_btn, g.counter_btn, g.dodge_btn, g.sneak_btn, g.sight_btn]:
				round_.append([b.name, b.get_global_rect().get_center(), b.radius])
			for i in round_.size():
				var a: Array = round_[i]
				check(Rect2(Vector2.ZERO, size).grow(-g.GAP_ROUND + 1.0).encloses(Rect2(a[1], Vector2.ZERO).grow(a[2])), "%s: %s is whole, off the edge of the phone" % [where, a[0]])
				for j in i:
					var b: Array = round_[j]
					var gap: float = a[1].distance_to(b[1]) - a[2] - b[2]
					check(gap >= g.GAP_ROUND, "%s: room between %s and %s (%.0f)" % [where, a[0], b[0], gap])
				for plate: Button in [g.pause_btn, g.heal_btn]:
					check(_circle_clear(plate.get_global_rect(), a[1], a[2] + g.GAP_ROUND), "%s: and between %s and %s" % [where, a[0], plate.text])
				for l: Label in [g.hud, g.profile_label, g.combo_label, g.weapon_label]:
					check(_circle_clear(g._ink(l).grow(-4.0), a[1], a[2]), "%s: no words under %s (%s)" % [where, a[0], l.text])
			v.free()
	save.clear()
	save.path = "user://run.json"
	s.reset_for_tests()
	_uncap(false)


## The dark strip under HP and money follows the words, longer and shorter, whether or not their box changes size
## (Codex on 1d81b2c: from $9 to $10000 it stayed as it was). In a running game, both hands.
func test_the_readouts_strip_follows_its_words() -> void:
	_uncap(true)
	var s: Node = root.get_node("Settings")
	var save: Node = root.get_node("Save")
	save.path = "user://test_strip.json"
	var prof := _fresh_profile("test_strip_profile")
	for left: bool in [false, true]:
		s.values["left_handed"] = left
		save.clear()
		var g: Control = load("res://scenes/game.tscn").instantiate()
		root.add_child(g)
		var wide := []
		for cash: int in [9, 10000000, 9]:
			prof.data.cash = cash
			for i in 4:
				await process_frame
			check(("$%d " % cash) in g.profile_label.text, "the line says $%d (%s)" % [cash, g.profile_label.text])
			for l: Label in [g.hud, g.profile_label]:
				check(g._back_painted.encloses(g._ink(l)), "%s$%d: the painted strip holds %s %s %s" % ["left-handed, " if left else "", cash, l.name, g._back_painted, g._ink(l)])
			wide.append(g._back_painted.size.x)
		check(wide[1] > wide[0] + 30.0 and is_equal_approx(wide[2], wide[0]), "it grew and went back %s" % [wide])
		g.queue_free()
		await process_frame
	_restore_profile(prof)
	save.clear()
	save.path = "user://run.json"
	s.reset_for_tests()
	_uncap(false)


## The round buttons answer like WRR's: a finger just outside still counts, the bare glass between them is still STRIKE's,
## COUNTER and DODGE act the moment the finger lands, and they do it while the other thumb holds the stick.
func test_round_buttons_answer_a_thumb() -> void:
	var save: Node = root.get_node("Save")
	save.path = "user://test_round.json"
	save.clear()
	var g: Control = load("res://scenes/game.tscn").instantiate()
	root.add_child(g)
	await process_frame
	await process_frame
	g.set_process(false)
	g.counter_btn.visible = true
	g.dodge_btn.visible = true
	await process_frame
	var touch := func(finger: int, at: Vector2, down: bool) -> void:
		var e := InputEventScreenTouch.new()
		e.index = finger
		e.pressed = down
		e.position = g.get_global_transform_with_canvas() * at
		root.push_input(e, true)
	var heard := []
	g.pad.gesture.connect(func(k: String, _v: Vector2): heard.append(k))
	var d: Button = g.dodge_btn
	var mid: Vector2 = d.get_global_rect().get_center()
	check(d._has_point(d.size / 2.0 + Vector2(-d.radius - 6.0, 0)) and not d._has_point(d.size / 2.0 + Vector2(-d.radius - 12.0, 0)), "6 outside the circle counts, 12 doesn't")
	check(not d._has_point(Vector2(2, 2)), "and the corners of its square aren't the button")
	# Two fingers from here on: 3 holds the stick the whole time, 1 does the rest.
	var walk: Vector2 = g.stick.global_position + g.stick.home()
	touch.call(3, walk, true)
	check(g.stick.held(), "one thumb is on the stick")
	touch.call(1, mid, true)
	check(g.arena.dodges == 1 and d.is_down(), "DODGE rolls when the other lands (%d)" % g.arena.dodges)
	touch.call(1, mid, false)
	check(g.arena.dodges == 1 and d.is_down(), "once, and a quick tap is still seen going down")
	g.arena._dodge_cd = 0.0
	touch.call(1, mid + Vector2(-d.radius - 6.0, 0), true)
	touch.call(1, mid + Vector2(-d.radius - 6.0, 0), false)
	check(g.arena.dodges == 2, "a near miss rolls too (%d)" % g.arena.dodges)
	var tried: int = g.arena.counters_tried
	var c: Vector2 = g.counter_btn.get_global_rect().get_center()
	touch.call(1, c, true)
	check(g.arena.counters_tried == tried + 1, "COUNTER acts when it lands")
	touch.call(1, c, false)
	check(heard.is_empty(), "and STRIKE heard none of it %s" % [heard])
	var see: Vector2 = g.sight_btn.get_global_rect().get_center()
	touch.call(1, see, true)
	check(not g.arena.demon_sight, "SIGHT waits for the finger to lift")
	touch.call(1, see, false)
	check(g.arena.demon_sight, "then it's on")
	var bare: Vector2 = g.counter_btn.global_position + Vector2(3, 3)      # the corner of its square, outside the circle
	touch.call(1, bare, true)
	touch.call(1, bare, false)
	check(heard == ["light"], "a tap on the glass between them is a strike %s" % [heard])
	touch.call(1, bare, true)
	touch.call(1, bare + Vector2(0, -90), false)
	check(heard == ["light", "swipe"], "and a swipe from there is a special %s" % [heard])
	check(g.arena.counters_tried == tried + 1 and g.stick.held(), "neither pressed COUNTER, and the stick never let go")
	touch.call(3, walk, false)
	check(not g.stick.held(), "till its thumb lifts")
	g.queue_free()
	await process_frame
	save.clear()
	save.path = "user://run.json"


## M2 review: minions walked straight into pews. Blocked straight ahead -> they turn round it.
func test_minions_steer_round_props() -> void:
	var a = preload("res://scripts/pews_arena.gd").new()
	root.add_child(a)
	await process_frame
	var from := Vector3(2.5, 0, -3.8)          # just north of a pew block, hero to the south
	var dir := Vector3(0, 0, 1)
	check(a.blocked(from + dir * 0.8, 0.35), "the pew blocks the straight line")
	var way: Array = a.steer(from, dir, 0.0, 0.8, 0.35)
	check(not a.blocked(from + way[0] * 0.8, 0.35) and way[1] != 0.0, "steering turns to a clear heading and keeps that side")
	a.queue_free()
	await process_frame


## M2 review: Vesper never turned or moved; phase two only had more HP; no checkpoint at the break.
func test_vesper_turns_walks_and_speeds_up() -> void:
	var a = preload("res://scripts/pews_arena.gd").new()
	root.add_child(a)
	await process_frame
	a.encounter_started = true
	a.rules.engaged = true
	a._boss_cd = 999.0
	a.hero.global_position = a.dummy.global_position + Vector3(5, 0, 0)
	var h0: float = a.dummy.heading
	a._boss_pursue(0.2)
	check(not is_equal_approx(a.dummy.heading, h0) and a.dummy.move_input.length() > 0.0, "Vesper turns to the hero and closes in")
	var sermon: Dictionary = a.rules.config.boss.moves.sermon
	var cd1: float = a._cooldown_of(sermon)
	var broke := [false]
	a.phase_changed.connect(func(): broke[0] = true)
	a.dummy_hp = 0.0
	a._ko({})
	check(broke[0] and a._cooldown_of(sermon) < cd1, "phase two: checkpoint signal, faster powers")
	a.queue_free()
	await process_frame


## M3: every lair number resolves in data and has a slider.
func test_lair_numbers_have_sliders() -> void:
	var T = preload("res://scripts/lair_tuning.gd")
	var t = T.new()
	var missing: Array = []
	for key in T.PATHS:
		if t.get(key) == null or not T.TUNE.has(key):
			missing.append(key)
	check(missing.is_empty(), "every lair slider resolves %s" % [missing])
	t.free()
	check(str(ProjectSettings.get_setting("autoload/Profile", "")).ends_with("profile.gd"), "Profile is an autoload")
	var cfg := ConfigFile.new()
	cfg.load("res://export_presets.cfg")
	check("data/voices/*.json" in str(cfg.get_value("preset.0", "include_filter", "")), "voices ship in the APK")


# ---------------------------------------------------------------- M4: Furfur Kemp

const FurfurRules = preload("res://scripts/furfur_rules.gd")


func test_furfur_rules() -> void:
	var cfg := GameData.load_json("furfur")
	var p := LairRules.blank()
	check(FurfurRules.stage(p) == "none" and not FurfurRules.arrive(p, false, cfg), "a good night home: no Furfur yet")
	check(FurfurRules.arrive(p, true, cfg) and FurfurRules.stage(p) == "invading", "limping home from a lost hunt brings him")
	var q := LairRules.blank()
	q.hunts = int(cfg.trigger.after_hunts)
	check(FurfurRules.arrive(q, false, cfg), "a hunter who never loses still meets him after %d arrivals" % int(cfg.trigger.after_hunts))
	check(FurfurRules.talk(p, cfg).is_empty() and FurfurRules.vent(p, cfg).is_empty(), "no talk or VENT before he's caged")
	check(FurfurRules.chain(p, cfg) and FurfurRules.caged(p) and int(p.corruption) == int(cfg.invasion.chain_corruption),
		"CHAIN HIM cages him, corruption +%d" % int(cfg.invasion.chain_corruption))
	check(not FurfurRules.chain(p, cfg), "he can only be chained once")
	check(not FurfurRules.arrive(p, true, cfg) and FurfurRules.caged(p), "once caged, a lost hunt doesn't free him")
	# Talk: one leak a night, in order.
	p.nights = 4
	var first := FurfurRules.talk(p, cfg)
	check(first == str(cfg.lore[0]) and FurfurRules.talk(p, cfg).is_empty() and FurfurRules.talk_block(p, cfg) == "HE'S DONE TALKING TONIGHT",
		"one lore leak a night")
	p.nights = 5
	check(FurfurRules.talk(p, cfg) == str(cfg.lore[1]) and FurfurRules.heard(p, cfg).size() == 2, "the next night, the next leak")
	# Mercy: costs cash, reads the hidden clauses in order.
	check(FurfurRules.mercy(p, cfg).is_empty() and FurfurRules.mercy_block(p, cfg).begins_with("NEED $"), "a mercy costs cash")
	p.cash = int(cfg.cage.mercy_cost) + 3
	var clause := FurfurRules.mercy(p, cfg)
	var cl := FurfurRules.clauses(p, cfg)
	check(clause == str(cfg.contract.hidden[0]) and int(p.cash) == 3 and int(p.clauses_read) == 1
		and cl.size() == cfg.contract.open.size() + cfg.contract.hidden.size()
		and cl[cfg.contract.open.size()][1] and not cl[cfg.contract.open.size() + 1][1],
		"a mercy reads the next hidden clause into the contract; the rest stay hidden")
	# VENT: only with a real failure unvented; one string hit per failure; can't be farmed.
	check(FurfurRules.vent_block(p, cfg) == "ONLY AFTER A REAL LOSS" and FurfurRules.vent(p, cfg).is_empty(), "no VENT without a real loss")
	p.failures_unvented = 1
	var c0 := int(p.corruption)
	var hit := FurfurRules.vent(p, cfg)
	check(hit.get("id", "") == str(cfg.vent.strings[0].id) and int(p.vent_unlocks) == 1 and int(p.failures_unvented) == 0
		and int(p.corruption) == c0 + int(cfg.vent.corruption), "VENT spends the failure: +1 string hit, +corruption")
	check(FurfurRules.vent(p, cfg).is_empty() and int(p.vent_unlocks) == 1, "a second VENT on the same failure unlocks nothing")
	p.failures_unvented = 99
	for i in 10:
		FurfurRules.vent(p, cfg)
	check(int(p.vent_unlocks) == cfg.vent.strings.size() and FurfurRules.vent_block(p, cfg) == "NOTHING LEFT TO LEARN",
		"the string tops out at %d extra hits" % cfg.vent.strings.size())
	check(FurfurRules.light_extras(p, cfg).size() == cfg.vent.strings.size(), "every unlock is a light-string hit")
	check(LairRules.blank().has("furfur") and LairRules.blank().has("vent_unlocks"), "the profile keeps Furfur's state")


## The light string grows by one hit per VENT, in the hunt and in the lair; training keeps the base.
func test_vent_grows_the_light_string() -> void:
	var prof := _fresh_profile("test_prof_vent")
	prof.data.vent_unlocks = 2
	var a = preload("res://scripts/lair_arena.gd").new()
	root.add_child(a)
	await process_frame
	var base: int = GameData.load_json("moves").light.size()
	check(a.moves.light.size() == base + 2 and a.moves.light[base].id == "elbow" and a.moves.light[base + 1].id == "headbutt",
		"two VENTs: L, L, L, ELBOW, HEADBUTT")
	var ids: Array = []
	for i in base + 2:
		ids.append(a.combat.light().id)
	check(ids[-1] == "headbutt" and a.combat.light().id == "jab", "the string walks every hit, then starts over: %s" % [ids])
	check(GameData.load_json("moves").light.size() == base, "the shared moves data keeps the base string")
	a.queue_free()
	await process_frame
	_restore_profile(prof)


## The lost hunt: GAME OVER in the Pews -> LIMP HOME -> he follows you in -> win ugly -> CHAIN HIM.
func test_furfur_lost_hunt_to_cage() -> void:
	var save: Node = root.get_node("Save")
	save.path = "user://test_furfur_run.json"
	var prof := _fresh_profile("test_prof_furfur")
	prof.data.heat = 80                      # a raid is due too: Furfur comes first, the raid waits
	prof.save()
	save.write({"where": "pews"})
	var g: Node = load("res://scenes/game.tscn").instantiate()
	root.add_child(g)
	await process_frame
	await process_frame
	g.game_over()
	check(_button(g, "LIMP HOME") != null, "GAME OVER in a hunt offers LIMP HOME")
	g.write_limp_save()
	var d: Dictionary = save.read()
	check(d.where == "lair" and bool(d.limped) and int(d.hp) < 100 and int(d.hp) > 0, "LIMP HOME saves a hurt arrival in the lair")
	g.queue_free()
	await process_frame
	g = load("res://scenes/game.tscn").instantiate()
	root.add_child(g)
	await process_frame
	await process_frame
	var a = g.arena
	check(FurfurRules.stage(prof.data) == "invading" and g.find_child("FurfurIntro", true, false) != null
		and g.find_child("RaidWarning", true, false) == null and bool(prof.data.raid_pending),
		"he follows you home; the raid waits behind him")
	g._go_back()
	await process_frame
	check(a.invasion_active and not a.furfur_foe().is_empty(), "Back on his intro means FIGHT")
	# Quit mid-fight: CONTINUE starts the fight over (the stage is saved, not the fight).
	g.save_for_quit()
	g.queue_free()
	await process_frame
	g = load("res://scenes/game.tscn").instantiate()
	root.add_child(g)
	await process_frame
	await process_frame
	a = g.arena
	check(g.find_child("FurfurIntro", true, false) != null and not a.invasion_active, "CONTINUE mid-fight: he's waiting again")
	g._go_back()
	await process_frame
	# Drop: you get back up, he heals a little. Never GAME OVER.
	var f: Dictionary = a.furfur_foe()
	var i: int = a._foes.find(f)
	a._foes[i].hp = 40.0
	a.hp = 0
	a.hero.die(Vector3.ZERO)
	a.invasion_knockdown()
	f = a.furfur_foe()
	check(not g.over and not a.hero.dead and a.hp == int(a.max_hp * float(a.furfur_cfg.invasion.revive_hp_fraction))
		and float(f.hp) > 40.0 and a.knockdowns == 1, "dropping in his fight: back up, he heals, no GAME OVER")
	a.kill_foe(a._foes.find(f))
	await process_frame
	check(not a.invasion_active and g.find_child("FurfurBeaten", true, false) != null, "beat him: the CHAIN HIM sheet")
	g._go_back()
	await process_frame
	check(FurfurRules.caged(prof.data) and a.caged_furfur != null and a.furfur_foe().is_empty()
		and g.find_child("RaidWarning", true, false) != null, "chained: he's in the cage, then the raid comes")
	check(a.STATION_NAMES.has("cage"), "the cage is a lair station")
	g.queue_free()
	await process_frame
	save.clear()
	save.path = "user://run.json"
	_restore_profile(prof)


func _button(n: Node, text: String) -> Button:
	for b in n.find_children("*", "Button", true, false):
		if b.text == text:
			return b
	return null


# ---------------------------------------------------------------- Nov 26: the 8.5 pass

## Item 1 + 3: minions wait for you, wear HP bars, and soft aim turns to the nearest enemy.
func test_pews_first_stretch_is_safe_and_readable() -> void:
	var PewsArena = preload("res://scripts/pews_arena.gd")
	var a = PewsArena.new()
	root.add_child(a)
	await process_frame
	var zealot: Dictionary = a._foes[0]
	check(not zealot.aggro and zealot.bar != null, "a minion starts idle, with an HP bar over it")
	for i in 10:
		a._foe_ai(0.1)
	check(zealot.actor.move_input == Vector2.ZERO and not a._foes[0].aggro, "from the spawn, nobody chases the hero")
	a.hero.global_position = zealot.actor.global_position + Vector3(0, 0, 2.0)
	a._foe_ai(0.1)
	check(a._foes[0].aggro, "walking within aggro_radius wakes it")
	a._foes[1].hp -= 5.0
	a._foe_ai(0.1)
	check(a._foes[1].aggro, "hitting a minion wakes it")
	a.set_hp_bar(zealot.bar, 0.5)
	check(is_equal_approx(zealot.bar.get_node("Fill").scale.x, 0.5), "the bar fill follows HP")
	a.encounter_started = true
	a.hero.global_position = zealot.actor.global_position + Vector3(0, 0, 1.0)
	check(a._attack_target() == zealot.actor, "soft aim picks the nearest enemy, not always Vesper")
	check(a._boss_bar != null and a.status_text().begins_with("VESPER"), "Vesper has his own HP bar")
	a.queue_free()
	await process_frame


## Item 3: Laying of Hands shows HEALING and one hit breaks it.
func test_vesper_heal_has_a_tell_and_breaks() -> void:
	var PewsArena = preload("res://scripts/pews_arena.gd")
	var a = PewsArena.new()
	root.add_child(a)
	await process_frame
	a.encounter_started = true
	a._boss_move_index = a.rules.config.boss.move_order.find("laying_of_hands")
	a._begin_boss_move()
	check(a._boss_move == "laying_of_hands" and a._warn.visible and a._warn.text.contains("HEALING"),
		"the heal telegraph says HEALING")
	var hp0: float = a.rules.boss_hp
	var before: int = a.heals_broken
	check(a.break_heal(), "a landed hit during the prayer breaks it")
	check(a.heals_broken == before + 1 and a._boss_move == "" and not a._warn.visible and a.rules.boss_hp == hp0,
		"one hit during the prayer breaks it: no heal")
	a.queue_free()
	await process_frame


## Item 1: the guided prompts fit the coach rule, cover every gesture, and point at the right side.
func test_first_hunt_prompts() -> void:
	var FirstHunt = preload("res://scripts/first_hunt.gd")
	var ids := []
	for s in FirstHunt.STEPS:
		ids.append(s[0])
		check(str(s[1]).split(" ", false).size() <= 4, "prompt is 4 words max: " + str(s[1]))
	for id in ["hunt_move", "hunt_sneak_btn", "hunt_light", "hunt_heavy", "hunt_counter", "hunt_dodge_btn", "hunt_special"]:
		check(ids.has(id), "the first hunt teaches " + id)


## Item 2: a wall makes the camera tilt up, never dive into the hero, and its view never turns.
func test_camera_rises_over_walls() -> void:
	var CameraRig = preload("res://scripts/camera_rig.gd")
	var world := Node3D.new()
	root.add_child(world)
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(20, 6, 0.5)
	shape.shape = box
	wall.add_child(shape)
	wall.position = Vector3(0, 3.0, 2.5)
	world.add_child(wall)
	var hero := Node3D.new()
	world.add_child(hero)
	var rig = CameraRig.new()
	rig.follow = hero
	world.add_child(rig)
	await physics_frame
	await physics_frame
	rig.snap()
	check(rig.blocked and rig._pitch > rig.pitch_deg, "a wall behind the hero tilts the camera up (pitch %.0f)" % rig._pitch)
	check(rig.cam.global_position.distance_to(hero.global_position) >= rig.min_distance,
		"the camera never comes inside min_distance of the hero")
	var look0: Vector3 = -rig.cam.global_transform.basis.z
	hero.position = Vector3(3, 0, -3)
	for i in 30:
		rig._process(1.0 / 60.0)
	var look1: Vector3 = -rig.cam.global_transform.basis.z
	check(absf(look0.x) < 0.01 and absf(look1.x) < 0.01, "the camera never yaws: screen-up stays world-forward")
	world.queue_free()
	await process_frame


## Item 8: captions keep only the newest line.
func test_subs_newest_wins() -> void:
	var subs: Node = root.get_node("Subs")
	var st: Node = root.get_node("Settings")
	var was: bool = st.get_value("subtitles")
	st.set_value("subtitles", true)
	subs.clear()
	subs.say("[one]")
	subs.say("[two]")
	subs.say("[three]")
	subs._process(0.01)
	check(subs.showing() == "[three]" and subs._queue.is_empty(), "three quick cues: only the newest shows")
	subs.say("[four]")
	subs._process(0.1)
	check(subs.showing() == "[three]", "a new line waits for MIN_SHOW")
	subs._process(subs.MIN_SHOW)
	subs._process(0.01)
	check(subs.showing() == "[four]", "then it cuts in")
	subs.clear()
	st.set_value("subtitles", was)


## Item 6: an explainer shows once, the first time a number changes.
func test_explainer_once() -> void:
	var Explainer = preload("res://scripts/explainer.gd")
	Explainer.forget_all()
	var e = Explainer.new()
	root.add_child(e)
	e.watch({"heat": 0, "parts": 0})
	e.watch({"heat": 0, "parts": 0})
	check(e.queue.is_empty(), "no change, no explainer")
	e.watch({"heat": 5, "parts": 0})
	e._process(0.01)
	check(e.visible and e.shown == ["heat"] and Explainer.seen("heat"), "HEAT's first change explains HEAT")
	var f = Explainer.new()
	root.add_child(f)
	f.watch({"heat": 5})
	f.watch({"heat": 9})
	check(f.queue.is_empty(), "never twice")
	Explainer.forget_all()
	e.queue_free()
	f.queue_free()
	await process_frame


## Fresh-eyes (PR #30): a spoken line isn't cut off by a sound cue.
func test_subs_dialogue_runs_its_time() -> void:
	var subs: Node = root.get_node("Subs")
	var st: Node = root.get_node("Settings")
	var was: bool = st.get_value("subtitles")
	st.set_value("subtitles", true)
	subs.clear()
	subs.say("VESPER: Kneel, sinner.")
	subs._process(0.01)
	subs.cue("[zealot turns on you]")
	subs._process(subs.MIN_SHOW + 0.1)
	check(subs.showing() == "VESPER: Kneel, sinner.", "a cue waits for the spoken line")
	subs.clear()
	st.set_value("subtitles", was)


## Fresh-eyes (PR #30): a prompt freed by a HUD rebuild comes back, not skipped.
func test_first_hunt_prompt_survives_rebuild() -> void:
	var Coach = preload("res://scripts/coach.gd")
	Coach.forget_all()
	var PewsArena = preload("res://scripts/pews_arena.gd")
	var FirstHunt = preload("res://scripts/first_hunt.gd")
	var a = PewsArena.new()
	root.add_child(a)
	var ui := Control.new()
	root.add_child(ui)
	var t = FirstHunt.new()
	t.arena = a
	t.ui_parent = ui
	root.add_child(t)
	await process_frame
	await process_frame
	check(ui.has_node("Coach_hunt_move"), "the first prompt shows")
	ui.get_node("Coach_hunt_move").free()
	await process_frame
	await process_frame
	check(ui.has_node("Coach_hunt_move") and not ui.has_node("Coach_hunt_sneak_btn"), "freed by a rebuild, the same prompt comes back")
	Coach.forget_all()
	for n in [t, ui, a]:
		n.queue_free()
	await process_frame


## PR #30 review note: guided prompts hide while a sheet (pause, settings, GAME OVER) is open.
func test_first_hunt_prompt_hides_behind_sheets() -> void:
	var Coach = preload("res://scripts/coach.gd")
	Coach.forget_all()
	var PewsArena = preload("res://scripts/pews_arena.gd")
	var FirstHunt = preload("res://scripts/first_hunt.gd")
	var a = PewsArena.new()
	root.add_child(a)
	var ui := Control.new()
	root.add_child(ui)
	var t = FirstHunt.new()
	t.arena = a
	t.ui_parent = ui
	root.add_child(t)
	await process_frame
	await process_frame
	check(ui.has_node("Coach_hunt_move") and ui.get_node("Coach_hunt_move").visible, "the first prompt shows")
	var sheet: Control = UI.sheet(ui)
	await process_frame
	check(not ui.get_node("Coach_hunt_move").visible, "a sheet hides the prompt")
	UI.close_sheet(sheet)
	await process_frame
	await process_frame
	check(ui.get_node("Coach_hunt_move").visible, "closing the sheet brings it back")
	Coach.forget_all()
	for n in [t, ui, a]:
		n.queue_free()
	await process_frame


# ---------------------------------------------------------------- Nov 26: free-flow combat

## The stick picks who a strike lunges to; no stick = the nearest; nobody past lunge_range.
func test_freeflow_pick_target() -> void:
	var pts := [Vector3(0, 0, 3), Vector3(4, 0, 0), Vector3(0, 0, -9)]
	check(Combat.pick_target(Vector3.ZERO, Vector3.ZERO, pts, 6.0, 70.0) == 0, "no stick: the nearest")
	check(Combat.pick_target(Vector3.ZERO, Vector3(1, 0, 0), pts, 6.0, 70.0) == 1, "stick right: the one on the right, though further")
	check(Combat.pick_target(Vector3.ZERO, Vector3(0, 0, -1), pts, 6.0, 70.0) == 0, "nobody that way in range: the nearest")
	check(Combat.pick_target(Vector3.ZERO, Vector3.ZERO, [Vector3(0, 0, 7)], 6.0, 70.0) == -1, "out of lunge range: nobody")


## A strike at an enemy 4 m off dashes in and lands; the combo carries 2 s between hits.
func test_freeflow_lunge_lands() -> void:
	var a := Arena.new()
	root.add_child(a)
	await process_frame
	a.enemy_attack_every = 999.0
	a._enemy_t = 999.0
	a.dummy.position = a.hero.position + Vector3(0, 0, 4.0)
	await physics_frame
	var before := a.hits_landed
	a.light()
	check(a.lunging() and a.lunges == 1 and a._move.is_empty(), "the strike starts as a lunge, not a swing at air")
	for i in 90:
		await physics_frame
		if a.hits_landed > before:
			break
	check(a.hits_landed > before, "the lunge closed %.1f m and the strike landed" % 4.0)
	check(a.hero.global_position.distance_to(a.dummy.global_position) < 2.2, "the hero ends up next to the target")
	check(is_equal_approx(a.combat.combo_gap, 2.0), "the combo holds 2 s between hits (data)")
	a.queue_free()
	await process_frame


## COUNTER on the "!" cancels the swing and hits back; with nothing to counter it whiffs and locks.
func test_freeflow_counter() -> void:
	var a := Arena.new()
	root.add_child(a)
	await process_frame
	a.dummy.position = a.hero.position + Vector3(0, 0, 2.5)
	await physics_frame
	a.counter()
	check(a.counters == 0 and a.counters_tried == 1 and a._counter_lock > 0.0, "no warning: the counter whiffs and locks out")
	a._counter_lock = 0.0
	a.telegraphing = true
	a._warn.visible = true
	check(a.counter_ready(), "the button lights up while the dummy shows !")
	var hp0 := a.hp
	a.counter()
	check(a.counters == 1 and not a.telegraphing and not a._warn.visible and a._iframes > 0.0,
		"the counter cancels the swing and gives i-frames")
	var landed := false
	for i in 90:
		await physics_frame
		if a.last_hit.get("kind", "") == "counter":
			landed = true
			break
	check(landed and a.hp == hp0, "the counter hit lands and the dummy's swing never did")
	a.queue_free()
	await process_frame


## A minion's wind-up and Vesper's powers can be countered; a countered prayer is broken.
func test_freeflow_counter_in_the_pews() -> void:
	var a = preload("res://scripts/pews_arena.gd").new()
	root.add_child(a)
	await process_frame
	var foe: Dictionary = a._foes[0]
	a.hero.global_position = foe.actor.global_position + Vector3(0, 0, 1.5)
	foe.windup = 0.4
	foe.warn.visible = true
	a._foes[0] = foe
	check(a._counter_threat() == foe.actor and a.alertness(foe.actor) == "attacking", "a winding-up minion is counterable")
	a.counter()
	check(a._foes[0].windup == 0.0 and not a._foes[0].warn.visible, "its swing is cancelled")
	a._end_lunge()
	a._move = {}
	a.encounter_started = true
	a.hero.global_position = a.dummy.global_position + Vector3(0, 0, 2.0)
	a._boss_move = "laying_of_hands"
	a._boss_telegraph = 1.0
	a._counter_lock = 0.0
	var broken: int = a.heals_broken
	check(a._counter_threat() == a.dummy, "Vesper praying is counterable")
	a.counter()
	check(a.heals_broken == broken + 1 and a._boss_telegraph == 0.0, "countering the prayer breaks the heal")
	a.queue_free()
	await process_frame


## TAKEDOWN at takedown_at hits drops a minion outright; FINISHER at finisher_at hits everyone near.
func test_freeflow_takedown_and_finisher() -> void:
	var a = preload("res://scripts/pews_arena.gd").new()
	root.add_child(a)
	await process_frame
	a.encounter_started = true
	a._boss_cd = 999.0
	var foe: Dictionary = a._foes[0]
	a.hero.global_position = foe.actor.global_position + Vector3(0, 0, 1.2)
	a.dummy.global_position = foe.actor.global_position + Vector3(30, 0, 0)
	await physics_frame
	a.combat.combo = 4
	check(a.combo_move() == "", "4 hits: nothing yet")
	a.combat.combo = int(a.takedown_at)
	check(a.combo_move() == "TAKEDOWN" and a.context_label() == "TAKEDOWN", "5 hits: the context button offers TAKEDOWN")
	a.context_action()
	check(a.takedowns == 1 and a.combat.combo == 0, "TAKEDOWN spends the combo")
	for i in 90:
		await physics_frame
		if a._foes[0].dead:
			break
	check(a._foes[0].dead, "the takedown drops the minion outright")
	var choir: Dictionary = a._foes[1]
	a.hero.global_position = choir.actor.global_position + Vector3(0, 0, 1.0)
	await physics_frame
	a._move = {}
	a.combat.combo = int(a.finisher_at)
	check(a.combo_move() == "FINISHER", "8 hits: FINISHER")
	var hp0: float = choir.hp
	a.combo_action()
	for i in 90:
		await physics_frame
		if a._foes[1].hp < hp0:
			break
	check(a.finishers == 1 and a._foes[1].hp <= hp0 - minf(a.finisher_damage, hp0) + 0.01, "the finisher hit for finisher_damage")
	a.queue_free()
	await process_frame


## SNEAK is a button; sneaking lets you reach an unaware minion and SILENT KILL it, nobody turns.
func test_freeflow_sneak_and_silent_kill() -> void:
	var a = preload("res://scripts/pews_arena.gd").new()
	root.add_child(a)
	await process_frame
	a.toggle_sneak()
	await process_frame
	check(a.hero.crouching and a.stealth_allowed(), "SNEAK crouches you before the fight, no stick needed")
	var zealot: Dictionary = a._foes[0]
	a.hero.global_position = zealot.actor.global_position + Vector3(0, 0, 1.5)
	a._foe_ai(0.1)
	check(not a._foes[0].aggro and a.alertness(zealot.actor) == "unaware", "sneaking at 1.5 m, the minion doesn't notice")
	check(a.context_label() == "SILENT KILL", "the context button offers SILENT KILL")
	a.context_action()
	check(a._foes[0].dead and a.silent_kills == 1 and not a._foes[1].aggro and not a.encounter_started,
		"one silent kill: the other minion and Vesper never turn")
	a.toggle_sneak()
	await process_frame
	check(not a.hero.crouching, "SNEAK again stands up")
	a.sneak = true
	a.encounter_started = true
	await process_frame
	check(not a.sneak and not a.hero.crouching and not a.stealth_allowed(), "the fight starting stands you up")
	a.queue_free()
	await process_frame


## Demon Sight marks every enemy through walls, coloured and shaped by how alert it is.
func test_freeflow_demon_sight() -> void:
	var a = preload("res://scripts/pews_arena.gd").new()
	root.add_child(a)
	await process_frame
	a.set_demon_sight(true)
	await process_frame
	var mark: Node3D = a._foes[0].actor.get_node_or_null("SightMark")
	check(mark != null and mark.visible and (mark.get_node("Text") as Label3D).no_depth_test, "a minion gets a marker drawn over walls")
	check((mark.get_node("Text") as Label3D).text == "?" and a.dummy.get_node_or_null("SightMark") != null, "unaware = ?, Vesper is marked too")
	a._foes[0].aggro = true
	await process_frame
	check((mark.get_node("Text") as Label3D).text == "!", "hunting = !")
	a.set_demon_sight(false)
	await process_frame
	check(not mark.visible, "SIGHT off hides the markers")
	a.queue_free()
	await process_frame


## The HUD: COUNTER and DODGE on the pad side, clear of the strike ring; SNEAK and SIGHT on the
## stick side; a double-tap is a second strike now, not a roll.
func test_freeflow_hud() -> void:
	var g: Node = load("res://scenes/game.tscn").instantiate()
	root.add_child(g)
	await process_frame
	await process_frame
	var pad_r: Rect2 = g.pad.get_global_rect()
	var ring: Vector2 = pad_r.position + g.pad.home()
	for b in [g.counter_btn, g.dodge_btn]:
		var r: Rect2 = b.get_global_rect()
		check(pad_r.encloses(r.grow(-1)) and not r.grow(70).has_point(ring), "%s on the pad side, clear of the ring" % b.name)
		check(r.size.y >= UI.MIN_TOUCH, "%s is a full-size button" % b.name)
	check(not g.counter_btn.get_global_rect().intersects(g.pick_btn.get_global_rect()), "COUNTER and the context button don't overlap")
	var stick_r: Rect2 = g.stick.get_global_rect()
	check(stick_r.encloses(g.sight_btn.get_global_rect().grow(-1)), "SIGHT on the stick side")
	var cd0: float = g.arena._dodge_cd
	g._on_gesture("dodge", Vector2.ZERO)
	check(g.arena._dodge_cd == cd0, "a double-tap no longer rolls")
	g._dodge()
	check(g.arena.dodges == 1, "the DODGE button rolls")
	g.queue_free()
	await process_frame


## Fresh-eyes (PR #32): an unbreakable prayer (hands_interrupt 0) can't be countered either, and
## COUNTER, SNEAK (crouch) and DEMON SIGHT have keyboard + pad bindings (standards/06).
func test_freeflow_rules_from_review() -> void:
	var a = preload("res://scripts/pews_arena.gd").new()
	root.add_child(a)
	await process_frame
	a.encounter_started = true
	a.hero.global_position = a.dummy.global_position + Vector3(0, 0, 2.0)
	a._boss_move = "laying_of_hands"
	a._boss_telegraph = 1.0
	var hands: Dictionary = a.rules.config.boss.moves.laying_of_hands
	var was = hands.get("interrupt", 1)
	hands["interrupt"] = 0
	check(a._counter_threat() == null, "an unbreakable prayer isn't counterable")
	hands["interrupt"] = 1
	check(a._counter_threat() == a.dummy, "a breakable one is")
	hands["interrupt"] = was
	a.queue_free()
	await process_frame
	var ctl: Node = root.get_node("Controls")
	for act in ["counter", "crouch", "sight", "dodge"]:
		var keys := 0
		var pads := 0
		for e in InputMap.action_get_events(act):
			if ctl.is_pad(e):
				pads += 1
			else:
				keys += 1
		check(ctl.ACTIONS.has(act) and keys > 0 and pads > 0, "action %s has a key and a pad button" % act)


# ---------------------------------------------------------------- Nov 26: Cain's pet fox

## The fox follows Cain, can't be hurt, keeps clear of fights, slows with SNEAK, and its third eye
## opens with Demon Sight.
func test_fox_pet_follows_and_sees() -> void:
	var a = preload("res://scripts/pews_arena.gd").new()
	root.add_child(a)
	await process_frame
	var fox: Node3D = a.fox
	check(fox != null and fox.get_parent() == a, "the Pews has the fox")
	check(fox.global_position.distance_to(a.hero.global_position) < 2.0, "it starts at Cain's heels")
	for t in a._targets():
		check(not fox.is_ancestor_of(t) and t != fox, "the fox is never a target")
	var idle_glow: float = fox.eye_glow()
	a.set_demon_sight(true)
	await process_frame
	check(fox.eye_glow() > idle_glow and fox.eye.scale.y > 1.0, "SIGHT opens the third eye (%.1f -> %.1f)" % [idle_glow, fox.eye_glow()])
	a.set_demon_sight(false)
	await process_frame
	check(is_equal_approx(fox.eye_glow(), idle_glow), "SIGHT off closes it")
	fox.yipped = true
	fox.place_behind()                     # where a slow first frame let it wander doesn't matter here
	var d0: float = fox.global_position.distance_to(a.hero.global_position)
	fox.global_position = a.hero.global_position      # not wherever a slow first frame let it walk to: 5 m is close to run_at
	a.hero.global_position += Vector3(5.0, 0, 0)
	fox._process(0.1)
	check(fox.clip == "Run" and fox.speed > fox.cfg().walk_speed, "far behind: it runs (clip %s)" % fox.clip)
	for i in 40:
		fox._process(0.1)
	var d1: float = fox.global_position.distance_to(a.hero.global_position)
	check(d1 < d0 + 5.0 - 2.0 and d1 < fox.follow_distance() + 0.5, "it catches up (%.1f m)" % d1)
	check(fox.clip == "Survey", "caught up: it idles")
	a.hero.global_position += Vector3(1.2, 0, 0)
	a.sneak = true
	fox._process(0.1)
	check(fox.clip == "Walk" and fox.speed <= float(fox.cfg().walk_speed) * float(fox.cfg().sneak_speed_scale) + 0.01, "SNEAK: it creeps")
	a.sneak = false
	a.encounter_started = true
	check(fox.follow_distance() == float(fox.cfg().fight_distance), "in a fight it hangs back")
	a.boss_defeated = true
	check(fox.follow_distance() < float(fox.cfg().fight_distance), "Vesper dead: it comes back to Cain's side")
	check(preload("res://scripts/settings_sheet.gd").FOX_CREDIT.contains("CC-BY"), "the fox's CC-BY credit is in the game")
	check(fox.pet_name() == "Vig", "the fox is called Vig (Duff, Nov 26)")
	for m: MeshInstance3D in fox.model.find_children("*", "MeshInstance3D", true, false):
		if m.get_skin_reference() != null:
			var arrays := m.mesh.surface_get_arrays(0)
			check(arrays[Mesh.ARRAY_NORMAL] != null and arrays[Mesh.ARRAY_BONES] != null, "its body has normals (light and rim need them) and still has bones")
	a.hero.global_position += Vector3(40.0, 0, 0)
	fox._process(0.1)
	check(fox.global_position.distance_to(a.hero.global_position) < 6.0, "left far behind, it catches up at once")
	a.queue_free()
	await process_frame


## Cain's own body (Dec 23, 2026) is looks only: his bone lengths show on screen in every form, the
## stored pose the rules read stays the shared clip's, and the last fight is his human self.
func test_cain_wears_his_own_body() -> void:
	var a = preload("res://scripts/pews_arena.gd").new()
	root.add_child(a)
	for i in 4:
		await physics_frame
	var sk: Skeleton3D = a.hero.skeleton
	var arm := sk.find_bone("lowerarm_l")
	var want: Array = a.hero_body.cfg.bones["lowerarm_l"]
	var probe := SkeletonModifier3D.new()
	var gd := GDScript.new()
	gd.source_code = "extends SkeletonModifier3D\nvar at := {}\nfunc _process_modification_with_delta(_d: float) -> void:\n\tfor i in get_skeleton().get_bone_count():\n\t\tat[i] = [get_skeleton().get_bone_pose_position(i), get_skeleton().get_bone_pose_scale(i)]\n"
	gd.reload()
	probe.set_script(gd)
	sk.add_child(probe)                    # last in line: sees the pose that gets drawn
	for form in ["human", "horns", "demon"]:
		a.hero_body.wear(form)
		await physics_frame
		await process_frame
		var shown: Vector3 = probe.at[arm][0]
		check(shown.distance_to(Vector3(want[0], want[1], want[2])) < 0.001, "%s: his own forearm (%.3f m)" % [form, shown.length()])
		check(absf(sk.get_bone_pose_position(arm).length() - float(want[1])) > 0.03, "%s: the stored pose keeps the clip's length" % form)
		check(is_equal_approx(probe.at[0][1].y, float(a.hero_body.forms[form].scale)), "%s: size" % form)
		var drawn := 0
		for m in a.hero.model.find_children("*", "MeshInstance3D", true, false):
			if (m as MeshInstance3D).visible:
				drawn += 1
				check((m as MeshInstance3D).skin.get_bind_count() == 65, "%s: bound to all 65 bones" % form)
		check(drawn == 1, "%s: one body drawn, no mannequin under it (%d)" % [form, drawn])
	a.hero.hit(a.hero.global_position + Vector3(0, 1, 1), 0.2)
	await physics_frame
	await physics_frame
	check(float(a.hero_body.mesh.material_override.get_shader_parameter("flash")) > 0.0, "he still flashes when hit")
	a.free()


## Duff, Dec 23 2026: "Big moments only". Corruption never changes Cain's body; eating a boss does, for a
## few seconds, and the horns are the last of it to go.
func test_the_demon_shows_in_big_moments_only() -> void:
	for look in GameData.load_json("lair").corruption.looks:
		check(not look.has("form"), "%s doesn't pick a body for him" % look.name)
	var prof := _fresh_profile("test_prof_demon")
	prof.data.corruption = 100
	var a = preload("res://scripts/pews_arena.gd").new()
	root.add_child(a)
	await process_frame
	check(a.hero_body.form == "human", "at full corruption he is still himself")
	a.boss_defeated = true
	a.rules.boss_defeated = true
	a.rules.finisher = "clean"
	a.can_pick_up = false
	a._nearest_plate = null                # what lies near the door isn't what this is about
	a._nearest_loot = null
	a.context_action()
	check(a.rules.eaten and a.hero_body.form == "human", "eating the boss starts it: he's still himself on the first frame")
	var ev: Dictionary = GameData.load_json("anim_events").cain_let_it_out
	var secs: Dictionary = GameData.load_json("people").big_moment
	a._tick_big_moment(0.01)
	a.hero._physics_process(0.02)
	a.hero._physics_process(0.02)
	check(a.hero._shot_on("let_it_out") and not a.hero.is_acting("let_it_out"), "his body lets it out, and the rules don't count it as a move")
	check(a.in_big_moment(), "and the one-line tips wait (game.gd), so nothing covers him")
	a._tick_big_moment(0.01)
	check(a.rig.closer < 0.7 and a.hero.get_node("HeroLight").light_energy > 2.0, "standing through it: the camera steps in and a light finds him (Vig, build 176)")
	a._tick_big_moment(float(ev.horns[0]) / float(ev.fps))
	check(a.hero_body.form == "horns", "the horns break through first")
	a._tick_big_moment(float(ev.demon[0] - ev.horns[0]) / float(ev.fps))
	check(a.hero_body.form == "demon", "then the demon, on the clip's own beat")
	a._tick_big_moment(float(secs.demon))
	check(a.hero_body.form == "horns", "the horns go last")
	a._tick_big_moment(float(secs.horns))
	var shown := float(ev.demon[0] - ev.horns[0]) / float(ev.fps) + float(secs.demon) + float(secs.horns)
	check(shown > 4.5 and shown < 5.5, "about five seconds from first horn to himself again (%.1f), as Duff said yes to" % shown)
	check(a.hero_body.form == "human" and not a.in_big_moment(), "and he is himself again")
	check(a.rig.closer == 1.0 and absf(a.hero.get_node("HeroLight").light_energy - 0.9) < 0.01 and not a.hero.hold_turn, "camera, light and facing go back")
	# Looks only: he turns his body to us, but where he's facing for the rules (hits, rolls) stays (Codex, PR #58).
	a.hero.heading = 2.5
	a.hero._physics_process(0.02)
	a.show_demon()
	a._tick_big_moment(0.01)
	a.hero._physics_process(0.02)
	a.hero._physics_process(0.02)
	check(is_equal_approx(a.hero.heading, 2.5), "the moment never turns the rules' facing (%.2f)" % a.hero.heading)
	check(absf(wrapf(a.hero.model.rotation.y, -PI, PI)) < 0.01, "while his body faces us (%.2f)" % a.hero.model.rotation.y)
	var stood: Vector3 = a.hero.global_position
	a.hero.act("dodge")
	for i in 12:
		a.hero._physics_process(0.02)
	var went: Vector3 = (a.hero.global_position - stood).normalized()
	check(went.dot(Vector3(sin(2.5), 0, cos(2.5))) > 0.95, "a roll out of it goes the way he was facing (%s)" % went)
	check(absf(wrapf(a.hero.model.rotation.y - 2.5, -PI, PI)) < 0.01, "and his body is back on it at once")
	# A roll already under way when the sheet closes is the same roll, moment or not (Codex, PR #58).
	while a.hero.is_acting("dodge"):
		a.hero._physics_process(0.02)
	var rolls := []
	for moment in [false, true]:
		a.hero.global_position = stood
		a.hero.velocity = Vector3.ZERO
		a.hero.heading = 2.5
		a.hero.act("dodge")
		for i in 5:
			a.hero._physics_process(0.02)
		if moment:
			a.show_demon()
		var ticks := 0
		while a.hero.is_acting("dodge") and ticks < 200:
			if moment:
				a._tick_big_moment(0.02)
			a.hero._physics_process(0.02)
			ticks += 1
		rolls.append([ticks, a.hero.global_position - stood])
	check(rolls[0][0] > 50 and rolls[1][0] == rolls[0][0], "a roll lasts as long with the moment as without (%d, %d ticks)" % [rolls[0][0], rolls[1][0]])
	check((rolls[1][1] as Vector3).distance_to(rolls[0][1]) < 0.001, "and carries him as far (%s, %s)" % [rolls[0][1], rolls[1][1]])
	a._tick_big_moment(0.02)
	a.hero._physics_process(0.02)
	a.hero._physics_process(0.02)
	check(a.hero._shot_on("let_it_out"), "the moment starts once the roll is done")
	a._moment_t = -1.0
	a.show_demon()
	a._tick_big_moment(0.01)
	a.hero._physics_process(0.02)
	a.hero.move_input = Vector2(1, 0)
	a.hero._physics_process(0.02)
	a.hero._physics_process(0.02)
	check(not a.hero._shot_on("let_it_out"), "walking off ends the clip: it never holds the player")
	a._tick_big_moment(0.01)
	check(a.rig.closer == 1.0 and absf(a.hero.get_node("HeroLight").light_energy - 0.9) < 0.01 and not a.hero.hold_turn, "and the camera, light and facing let go with him mid-moment")
	a.hero.move_input = Vector2.ZERO
	a._tick_big_moment(0.01)
	check(a.rig.closer < 0.7, "standing again, the camera comes back in")
	a.hero.act("dodge")
	a._tick_big_moment(0.01)
	check(a.rig.closer == 1.0 and not a.hero.hold_turn and a.hero.shown_turn == 0.0, "a roll mid-moment lets go too")
	a.free()
	_restore_profile(prof)


## The painted church stands exactly where the unseen solids are: nothing invisible to bump into, and
## nothing knee-high or taller that you can walk through (Dec 23, 2026).
func test_painted_pews_match_their_solids() -> void:
	await _painted_matches_solids(preload("res://scripts/pews_arena.gd").new(), 30)


func test_painted_lair_matches_its_solids() -> void:
	var a = preload("res://scripts/lair_arena.gd").new()
	await _painted_matches_solids(a, 20, false)
	for b in 3:
		a.set_look(b)
		check(a.place.get_node("Apt").visible == (b < 2) and a.place.get_node("Aptb").visible == (b == 2), "look %d hangs its own walls" % b)
	a.free()


## Nobody in a hunt is a mannequin any more: every enemy and boss named in the data has a painted model.
func test_everyone_is_painted() -> void:
	var people: Dictionary = GameData.load_json("people").people
	var who := ["cain", "vesper", "zealot", "choir", "gus", "loan_shark", "dealer", "raider", "furfur", "copy"]
	for id in ["quarry", "ballroom", "nursery", "price"]:
		var realm := GameData.load_json("realms/" + id)
		who.append(str(realm.boss.short).to_lower())
		for foe in realm.foes:
			who.append(str(foe.kind).to_lower())
	for id in who:
		check(people.has(id) and ResourceLoader.exists(str(people[id].human.mesh)), "%s has a painted model" % id)
	# Price and Vesper pass as human until the fight turns (Duff, Dec 21).
	var c = preload("res://scripts/character3d.gd").new()
	root.add_child(c)
	var body = preload("res://scripts/painted_body.gd").dress(c, "price")
	var horns: MeshInstance3D = c.skeleton.get_node("price_horns")
	check(horns.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY, "Price's horns show in his shadow alone")
	body.turned = true
	check(horns.visible and horns.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON, "and for real once his fight turns")
	c.free()


func test_painted_realms_match_their_solids() -> void:
	var casino = preload("res://scripts/casino_arena.gd").new()
	await _painted_matches_solids(casino, 20)
	for id in ["quarry", "ballroom", "nursery", "price"]:
		var a = preload("res://scripts/realm_arena.gd").new()
		a.realm_id = id
		await _painted_matches_solids(a, 18)


func _painted_matches_solids(a: Node, pieces: int, done := true) -> void:
	root.add_child(a)
	await process_frame
	var room: Node = a.get_node("PaintedRoom")
	var tall: Array = room.solids.filter(func(b): return b.end.y > 0.6 and b.position.y < 0.5)
	check(tall.size() >= pieces, "%d tall painted pieces" % tall.size())
	for solid: AABB in a.obstacles:
		if solid.position.y > 0.5:
			continue                       # a pew's back, the cross: over a base already checked
		var c := solid.get_center()
		check(tall.any(func(b: AABB): return b.grow(0.35).has_point(Vector3(c.x, 0.3, c.z))), "something stands on the solid at %.1f, %.1f" % [c.x, c.z])
	for b: AABB in tall:
		var c2 := b.get_center()
		check(a.obstacles.any(func(o: AABB): return o.position.y < 0.5 and o.grow(0.35).intersects(b)), "the piece at %.1f, %.1f stops you" % [c2.x, c2.z])
	for m in a.find_children("*", "MeshInstance3D", true, false):
		if m.is_visible_in_tree() and m.get_parent() is StaticBody3D:
			check(false, "a blockout box still shows (%s)" % m.get_path())
	if done:
		a.free()


## Once a hunt the fox yips at an unaware enemy nearby; in the lair it greets Cain at the door and
## keeps a warier distance as corruption climbs.
func test_fox_pet_yip_and_lair_greet() -> void:
	var a = preload("res://scripts/pews_arena.gd").new()
	root.add_child(a)
	await process_frame
	a.fox.yipped = false
	a.hero.global_position = a._foes[0].actor.global_position + Vector3(0, 0, 3.0)
	a.fox._process(0.05)
	check(a.fox.yipped and a.fox.yip_t > 0.0, "an unaware minion close by: one yip")
	a.fox.yip_t = 0.0
	a.fox.yipped = false
	a._foes[0].aggro = true
	a._foes[1].aggro = true
	a.fox._process(0.05)
	check(not a.fox.yipped, "no yip once they're onto you")
	a.queue_free()
	await process_frame
	var prof := _fresh_profile("test_prof_fox")
	var l = preload("res://scripts/lair_arena.gd").new()
	root.add_child(l)
	await process_frame
	var fox: Node3D = l.fox
	check(fox.state == "greet" and fox.global_position.distance_to(l.hero.global_position) > 3.0, "the fox waits at the door")
	for i in 60:
		fox._process(0.05)
	check(fox.greeted and fox.state == "follow", "it runs to Cain and greets him")
	fox.band = 0
	var warm: float = fox.follow_distance()
	fox.band = 2
	check(fox.follow_distance() > warm, "high corruption: it keeps its distance")
	l.queue_free()
	await process_frame
	_restore_profile(prof)


func test_casino_unlock_checkpoint() -> void:
	var profile := preload("res://scripts/lair_rules.gd").blank()
	var realms: Array = GameData.load_json("realms").realms
	var casino: Dictionary = realms[1]
	check(casino.id == "casino" and casino.get("requires_voice", "") == "vesper", "Casino requires eaten Vesper")
	check(not preload("res://scripts/lair_rules.gd").realm_open(profile, "casino"), "fresh profile cannot enter Casino")
	profile.voices.append("vesper")
	check(preload("res://scripts/lair_rules.gd").realm_open(profile, "casino"), "Vesper unlocks Casino")
	for realm in realms.slice(2):
		check(not realm.open, "later realms remain locked")


func test_casino_runtime() -> void:
	var profile := _fresh_profile("test_prof_casino")
	var casino = preload("res://scripts/casino_arena.gd").new()
	root.add_child(casino)
	await process_frame
	check(casino.rules.config.boss.id == "gus" and casino._foes.size() == 2 and casino.fox != null, "Casino, minions and Vig instantiate")
	casino.rng.seed = 42
	casino._spin_slot()
	var effect: String = casino._effect
	casino.rng.seed = 42
	casino._spin_slot()
	check(casino._effect == effect and casino._effect_time > 0, "seeded slot effect")
	check(casino._slots.size() == 2, "two optional slot machines")
	casino.can_pick_up = true
	casino.pick_up()
	check(casino.combat.weapon == "roulette_duster", "Casino duster pickup")
	casino.combat.weapon = ""
	casino._break_weapon()
	check(casino._pickup == null and casino.save_state().duster_taken, "broken duster does not respawn a pipe")
	var dm: Node = root.get_node("DebugMenu")
	var old_god: bool = dm.god_mode
	dm.god_mode = false
	casino.encounter_started = true
	casino.rules.engaged = true
	casino.hero.position = casino.dummy.position + Vector3(0,0,1)
	casino._shield = 0
	casino._iframes = 0
	var hp0: int = casino.hp
	casino._begin_boss_move()
	check(casino._coin != null and casino._boss_telegraph >= 0.5, "coin toss tell")
	casino._roll_double = true
	casino._execute_boss_move()
	check(casino.hp < hp0, "double strike damages Cain")
	casino._begin_boss_move()
	casino._execute_boss_move()
	check(casino._dice.size() == 3, "loaded dice scatter into projectiles")
	casino._begin_boss_move()
	check(casino._counter_stance, "house edge stance")
	var boss_hp0: float = casino.dummy_hp
	casino._damage_dummy({"damage":5.0,"kind":"light"})
	check(casino.dummy_hp == boss_hp0 and not casino._counter_stance, "house edge counters strike")
	dm.god_mode = old_god
	casino.debug_defeat()
	check(casino.boss_defeated and casino.rules.boss_phase == 2, "Gus has two phases")
	check(casino.choose_finisher("CLEAN").trophy_id == "gus", "Gus trophy")
	check(casino.choose_finisher("CLEAN").is_empty(), "finisher only once")
	casino.context_action()
	check(profile.data.voices.has("gus"), "eat unlocks Gus once")
	casino.queue_free()
	await process_frame
	_restore_profile(profile)


func test_gus_debt_lock() -> void:
	var rules = preload("res://scripts/lair_rules.gd")
	var p: Dictionary = rules.blank()
	rules.add_voice(p, "vesper")
	rules.add_voice(p, "gus")
	check(rules.voice_slots(p) == {"up": "vesper"}, "debt locks Gus specials")
	p.gus_debt_paid = true
	check(rules.voice_slots(p) == {"up": "vesper", "down": "gus"}, "debt paid unlocks Gus")
	var voice := GameData.load_json("voices/gus")
	check(voice.extra_specials.size() == 2 and voice.special.id == "voice_gus", "three Gus specials")


func test_casino_profile_checkpoint_priority() -> void:
	var prof := _fresh_profile("test_prof_casino_resume")
	LairRules.add_voice(prof.data, "gus")
	prof.data.gus_finisher = "CLEAN"
	prof.data.gus_debt_paid = true
	var casino = preload("res://scripts/casino_arena.gd").new()
	root.add_child(casino)
	await process_frame
	casino.restore_state({"vault_run":true, "eaten":false, "boss_defeated":false})
	check(casino.rules.eaten and casino.boss_defeated and casino.portal_ready and not casino._vault_run, "profile wins over stale checkpoint")
	casino.queue_free()
	await process_frame
	_restore_profile(prof)


func test_gus_voice_coin_outcomes() -> void:
	var combat := Combat.new(GameData.load_json("moves").duplicate(true), GameData.load_json("weapons").duplicate(true))
	var coin: Dictionary = GameData.load_json("voices/gus").special.duplicate(true)
	coin.chance = 0.0
	var miss := combat.land(coin)
	check(miss.get("missed",false) and miss.damage == 0.0 and combat.combo == 0, "nothing whiffs without consuming a hit")
	coin.chance = 1.0
	var hit := combat.land(coin)
	check(not hit.get("missed",false) and is_equal_approx(float(hit.damage),float(coin.damage)*float(coin.multiplier)) and combat.combo == 1, "double deals the configured multiplier")


func test_gus_dice_minion_does_not_break_vesper_heal() -> void:
	var a = preload("res://scripts/pews_arena.gd").new()
	root.add_child(a)
	await process_frame
	a.encounter_started = true
	a.rules.engaged = true
	a.dummy.position = Vector3(0,0,-8)
	var foe: Dictionary = a._foes[0]
	foe.actor.position = Vector3(0,0,1)
	a.hero.position = Vector3(0,0,2.1)
	a.hero.heading = PI
	a.hero.model.rotation.y = PI
	a._boss_move_index = a.rules.config.boss.move_order.find("laying_of_hands")
	a._begin_boss_move()
	var move: Dictionary = GameData.load_json("voices/gus").extra_specials.toward.duplicate(true)
	move.kind = "special"
	var before: int = a.hits_landed
	var old_hp: float = foe.hp
	a._begin(move)
	for i in 60:
		await physics_frame
		if a.hits_landed > before:
			break
	check(a.hits_landed > before and a._foes[0].hp < old_hp, "Loaded Dice hit only the nearby minion")
	check(a._boss_move == "laying_of_hands" and a.heals_broken == 0, "a minion-only hit must not interrupt Vesper's prayer")
	a.queue_free()
	await process_frame


## Custom clip (Duff, Dec 17): Cain's LET IT OUT transformation. Same skeleton as the rig Cain plays
## on today (C3DScript.MODEL_DEFAULT): every bone, parent and rest pose matches. One clip of
## 2.5-3.5 s, timing map ordered HUMAN < HORNS < DEMON inside the clip, and both feet stay planted
## on every keyed frame (no lift, no slide). A walk clip must fail the same planted check.
func test_let_it_out_clip() -> void:
	var ev: Dictionary = GameData.load_json("anim_events").get("cain_let_it_out", {})
	check(not ev.is_empty(), "anim_events.json has cain_let_it_out")
	if ev.is_empty():
		return
	var scene: Node = (load(str(ev.file)) as PackedScene).instantiate()
	var rig: Node = (load(C3DScript.MODEL_DEFAULT) as PackedScene).instantiate()
	var sk: Skeleton3D = scene.find_children("*", "Skeleton3D", true, false)[0]
	var sk_rig: Skeleton3D = rig.find_children("*", "Skeleton3D", true, false)[0]
	check(sk.get_bone_count() == sk_rig.get_bone_count(), "let it out: same bone count as Cain's rig")
	var same := true
	for i in sk_rig.get_bone_count():
		var b := sk_rig.get_bone_name(i)
		var j := sk.find_bone(b)
		if j < 0:
			check(false, "let it out: has bone " + b)
			same = false
			continue
		var par := sk_rig.get_bone_parent(i)
		var par_name := sk_rig.get_bone_name(par) if par >= 0 else ""
		var jp := sk.get_bone_parent(j)
		var jp_name := sk.get_bone_name(jp) if jp >= 0 else ""
		if par_name != jp_name or not sk.get_bone_rest(j).is_equal_approx(sk_rig.get_bone_rest(i)):
			check(false, "let it out: %s parent/rest matches Cain's rig" % b)
			same = false
	check(same, "let it out: skeleton hierarchy and rest pose match Cain's rig")
	var ap: AnimationPlayer = scene.find_children("*", "AnimationPlayer", true, false)[0]
	check(ap.has_animation(str(ev.clip)), "let it out: clip " + str(ev.clip))
	if ap.has_animation(str(ev.clip)):
		var len_s := ap.get_animation(str(ev.clip)).length
		check(len_s >= 2.5 and len_s <= 3.5, "let it out: 2.5-3.5 s (%.2f)" % len_s)
		check(absf(len_s - float(ev.frames) / float(ev.fps)) < 0.05, "let it out: frames/fps match the clip")
		var fr := [int(ev.human[0]), int(ev.human[1]), int(ev.horns[0]), int(ev.horns_full), int(ev.horns[1]), int(ev.demon[0]), int(ev.demon[1])]
		var ordered := true
		for k in fr.size() - 1:
			ordered = ordered and fr[k] < fr[k + 1]
		check(ordered and fr[6] == int(ev.frames) and int(ev.ember_burst) == int(ev.demon[0]), "let it out: timing map ordered and inside the clip")
		root.add_child(scene)
		var drift := _feet_drift(ap, sk, str(ev.clip), float(ev.fps))
		check(drift < 0.03, "let it out: both feet planted on every frame (max drift %.3f m)" % drift)
		var walk := _feet_drift(ap, sk, "Walk", float(ev.fps)) if ap.has_animation("Walk") else -1.0
		if walk < 0.0:
			# the clip file carries only its own clip; borrow the rig's walk to prove the check bites
			rig.free()
			rig = (load(C3DScript.MODEL_DEFAULT) as PackedScene).instantiate()
			root.add_child(rig)
			walk = _feet_drift(rig.find_children("*", "AnimationPlayer", true, false)[0],
				rig.find_children("*", "Skeleton3D", true, false)[0], "Walk", float(ev.fps))
			root.remove_child(rig)
		check(walk > 0.10, "planted-feet check catches a walk (drift %.3f m)" % walk)
		root.remove_child(scene)
	scene.free()
	rig.free()


## Largest distance either foot (ankle and toe) moves from where it was on frame 0, in X, Y or Z,
## sampled on every keyed frame of the clip.
func _feet_drift(ap: AnimationPlayer, sk: Skeleton3D, clip: String, fps: float) -> float:
	ap.play(clip)
	var frames := int(round(ap.get_animation(clip).length * fps))
	var start := {}
	var worst := 0.0
	for f in frames + 1:
		ap.seek(f / fps, true)
		for b in ["foot_l", "foot_r", "ball_l", "ball_r"]:
			var p := (sk.global_transform * sk.get_bone_global_pose(sk.find_bone(b))).origin
			if f == 0:
				start[b] = p
			worst = maxf(worst, (p - start[b]).abs()[(p - start[b]).abs().max_axis_index()])
	ap.stop()
	return worst


# ---------------------------------------------------------------- M6: the spine (Dec 16)

const Realms = preload("res://scripts/realms.gd")
const RealmArena = preload("res://scripts/realm_arena.gd")


func _fixture_realm() -> Node:
	var arena = RealmArena.new()
	arena.config_data = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/realm_fixture.json"))
	root.add_child(arena)
	return arena


func test_realm_registry_order_and_locks() -> void:
	var ids: Array = Realms.all().map(func(r): return r.id)
	check(ids == ["pews", "casino", "quarry", "ballroom", "nursery", "price"], "the six realms, in DESIGN.md's order")
	check(Realms.open_for([], "pews") and not Realms.open_for([], "casino"), "only the Pews is open at the start")
	check(Realms.open_for(["vesper"], "casino"), "Vesper opens the Casino")
	# Every realm's requirement is checked on the rule itself, whether or not it is built yet.
	var chain := {"quarry": ["gus"], "ballroom": ["gus"], "nursery": ["rook", "ines"], "price": ["hollis"]}
	for id in chain:
		check(Realms.requires(Realms.info(id)) == chain[id], "%s needs %s" % [id, chain[id]])
	check(Realms.requires(Realms.info("quarry")) == Realms.requires(Realms.info("ballroom")), "Quarry and Ballroom open together (either order)")
	for r: Dictionary in Realms.all():
		if r.get("built", false) != true:
			check(not Realms.open_for(["vesper", "gus", "rook", "ines", "hollis"], str(r.id)), "an unbuilt realm (%s) never opens" % r.id)
			check(Realms.lock_reason([], str(r.id)) == "NOT YET", "an unbuilt realm says NOT YET")
	check(Realms.lock_reason([], "casino") == "EAT VESPER", "a locked portal names who to eat (%s)" % Realms.lock_reason([], "casino"))
	check(not Realms.is_hunt("lair") and Realms.is_hunt("casino"), "the lair is not a hunt")
	check(Realms.boss_short("casino") == "Gus" and Realms.place("pews") == "The Pews", "names come from the registry")


func test_realm_make_falls_back_to_pews() -> void:
	var a: Node = Realms.make("casino")
	check(a.get_script().resource_path == "res://scripts/casino_arena.gd", "the Casino runs its own script")
	a.free()
	for bad in ["nowhere", "price"]:
		if Realms.built(bad):
			continue
		var b: Node = Realms.make(bad)
		check(b.get_script().resource_path == "res://scripts/pews_arena.gd", "a bad or unbuilt realm id (%s) opens the Pews" % bad)
		b.free()


func test_save_v5_resumes_in_its_realm() -> void:
	var save: Node = root.get_node("Save")
	save.path = "user://test_v5.json"
	var f := FileAccess.open(save.path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"level": 1, "score": 0, "hp": 61, "where": "casino", "_version": 5,
		"pews": {"phase": 2, "boss_hp": 77, "slot_effect": "Jackpot"}}))
	f.close()
	var d: Dictionary = save.read()
	check(int(d._version) == 6 and d.where == "casino" and int(d.hp) == 61, "a v5 save keeps its realm and HP")
	check(not d.has("pews") and int(d.realm.phase) == 2 and int(d.realm.boss_hp) == 77 and d.realm.slot_effect == "Jackpot",
		"the v5 encounter blob moves from 'pews' to 'realm' untouched")
	var arena: Node = Realms.make(str(d.where))
	check(arena.get_script().resource_path == "res://scripts/casino_arena.gd", "and CONTINUE builds the Casino for it")
	arena.free()
	save.clear()
	save.path = "user://run.json"


func test_realm_builds_from_data_alone() -> void:
	var prof := _fresh_profile("test_prof_realm")
	var arena = _fixture_realm()
	await process_frame
	check(arena.get_script().resource_path == "res://scripts/realm_arena.gd", "no realm-specific script")
	check(arena.rules.config.boss.id == "testboss" and arena.boss_short() == "Tester" and arena.dummy.name == "Tester", "the boss comes from the file")
	check(is_equal_approx(arena.rules.boss_hp, 50.0) and arena.dummy.tint == Color("708090"), "phase one HP and tint from the file")
	check(arena._foes.size() == 2 and arena._foes[0].kind == "Brute" and is_equal_approx(arena._foes[0].max_hp, 40.0), "foes from the file")
	check(int(arena.rules.config.minions.brute_damage) == 9 and is_equal_approx(float(arena.rules.config.minions.brute_chase_speed), 0.5)
		and is_equal_approx(float(arena.rules.config.minions.chase_speed), 0.7), "per-foe numbers override the shared defaults")
	check(arena._foes[1].warn.text == "♦", "a foe's warning shape comes from the file")
	check(arena._loot_nodes.size() == 2 and arena.get_node_or_null("CollectionPlate") == null, "loot from the file, no Pews plate")
	check(arena.get_node_or_null("Pillar") != null and arena.blocked(Vector3(-3.5, 0, -0.5), 0.1), "world boxes are built and solid")
	check(arena.status_text() == "GOAL: HUNT TESTER  STUDY 0%", "the goal names this boss (%s)" % arena.status_text())
	var spec: Dictionary = {}
	for n in arena.get_children():
		if n.get_script() == preload("res://scripts/realm_tuning.gd"):
			spec = n.tune_spec()
			n.set("fixture_boss_moves_quake_damage", 31.0)
	check(spec.has("fixture_boss_phase_hp_2") and spec.has("fixture_minions_brute_hp") and spec.has("fixture_boss_moves_ram_speed"),
		"every number gets a TUNE slider (%d sliders)" % spec.size())
	check(not spec.keys().any(func(k): return "spawn" in k or "_at_" in k), "positions are layout, not sliders")
	check(is_equal_approx(float(arena.rules.config.boss.moves.quake.damage), 31.0), "a slider writes the live rule")
	arena.queue_free()
	await process_frame
	_restore_profile(prof)


func test_realm_boss_powers() -> void:
	var prof := _fresh_profile("test_prof_realm_moves")
	var dm: Node = root.get_node("DebugMenu")
	var old_god: bool = dm.god_mode
	dm.god_mode = false
	var arena = _fixture_realm()
	await process_frame
	arena.encounter_started = true
	arena.rules.engaged = true
	for i in arena._foes.size():
		arena.kill_foe(i)                  # only the boss's powers may touch the hero here
	# The loadout sets max HP every half second, so the test raises the base it reads.
	arena.moves = arena.moves.duplicate(true)
	var use := func(move_name: String, hero_at: Vector3) -> void:
		arena.max_hp = 1000
		arena.hp = 1000
		arena._iframes = 0.0
		arena._boss_cd = 999.0
		arena.dummy.position = Vector3(0, 0, -4)
		arena.hero.position = hero_at
		arena.rules.config.boss.phase_moves = [[move_name], [move_name], [move_name]]
		arena._boss_move_index = 0
		arena._begin_boss_move()
	# burst: in the radius it hurts, outside it doesn't.
	use.call("shout", Vector3(0, 0, -2))
	check(arena._warn.visible and arena._warn.text == "!\nSHOUT" and arena._boss_telegraph > 0.5, "a power is telegraphed with a shape and its name (%s)" % arena._warn.text)
	arena._execute_boss_move()
	check(arena.hp == 990, "burst hurts inside its radius (hp %d)" % arena.hp)
	use.call("shout", Vector3(0, 0, 5))
	arena._execute_boss_move()
	check(arena.hp == 1000, "burst misses outside its radius")
	# flurry: three hits over time.
	use.call("cuts", Vector3(0, 0, -2))
	arena._execute_boss_move()
	arena._boss_cd = 999.0
	for i in 6:
		arena._iframes = 0.0
		arena._tick_powers(0.21)
	check(arena.hp == 1000 - 12 and arena._flurry.is_empty(), "a burst with hits=3 lands three times (hp %d)" % arena.hp)
	# zone: sits where the hero stood and ticks; walking out stops it.
	use.call("swarm", Vector3(2, 0, 2))
	arena._execute_boss_move()
	arena._tick_powers(0.15)
	check(arena.hp == 995 and arena._zones.size() == 1, "a zone ticks on the hero inside it (hp %d)" % arena.hp)
	arena.hero.position = Vector3(7, 0, 7)
	arena._iframes = 0.0
	arena._tick_powers(0.6)
	check(arena.hp == 995, "a zone does nothing once you walk out")
	arena._tick_powers(2.0)
	check(arena._zones.is_empty(), "a zone ends")
	# heal: lands unless a hit breaks it.
	arena.rules.boss_hp = 20.0
	arena.dummy_hp = 20.0
	use.call("mend", Vector3(0, 0, 5))
	check(arena._warn.text == "+ HEALING", "a heal has its own tell")
	arena._execute_boss_move()
	check(is_equal_approx(arena.rules.boss_hp, 40.0), "heal adds HP (%.0f)" % arena.rules.boss_hp)
	use.call("mend", Vector3(0, 0, 5))
	check(arena.break_heal() and arena._boss_telegraph <= 0.0 and arena.heals_broken == 1, "a hit breaks the heal")
	check(is_equal_approx(arena.rules.boss_hp, 40.0), "a broken heal heals nothing")
	# shots: fly along where the hero stood.
	use.call("volley", Vector3(0, 0, 1))
	arena._execute_boss_move()
	check(arena._shots.size() == 3, "three shots")
	for i in 30:
		arena._tick_powers(0.05)
	check(arena.hp == 994 and arena._shots.is_empty(), "the middle shot hits a hero who stands still; all shots end (hp %d)" % arena.hp)
	use.call("volley", Vector3(0, 0, 1))
	arena._execute_boss_move()
	arena.hero.position = Vector3(6, 0, -6)
	for i in 30:
		arena._tick_powers(0.05)
	check(arena.hp == 1000, "shots miss a hero who moved")
	# charge: runs through where the hero stood.
	use.call("ram", Vector3(0, 0, 1))
	arena._execute_boss_move()
	for i in 20:
		arena._tick_powers(0.05)
	check(arena.hp == 984 and arena.charge_hits == 1 and arena._charge.is_empty(), "a charge hits once on contact (hp %d)" % arena.hp)
	check(arena.dummy.position.z > 1.5, "and carries the boss past (z %.1f)" % arena.dummy.position.z)
	use.call("ram", Vector3(0, 0, 8))
	arena.rules.config.boss.moves.ram.distance = 40.0
	arena._execute_boss_move()
	arena.hero.position = Vector3(7, 0, -7)
	for i in 100:
		arena._tick_powers(0.05)
	check(absf(arena.dummy.position.z) <= 8.31 and arena.hp == 1000, "a charge stops at the wall and misses a hero who stepped aside")
	# slam: the mark stays where you stood.
	use.call("quake", Vector3(2, 0, 2))
	check(arena.get_node_or_null("SlamMark") != null and arena._warn.text.begins_with("▼"), "a slam marks the ground")
	arena._execute_boss_move()
	check(arena.hp == 982, "a slam hits a hero still on the mark (hp %d)" % arena.hp)
	use.call("quake", Vector3(2, 0, 2))
	arena.hero.position = Vector3(6, 0, 2)
	arena._execute_boss_move()
	check(arena.hp == 1000 and arena._slam_mark == null, "walking off the mark dodges it")
	# armor: hits do less while it holds.
	use.call("bulwark", Vector3(0, 0, 5))
	arena._execute_boss_move()
	arena.rules.boss_hp = 40.0
	arena.dummy_hp = 40.0
	arena._damage_dummy({"damage": 10.0, "kind": "light"})
	check(is_equal_approx(arena.dummy_hp, 35.0), "armor halves a hit (%.1f)" % arena.dummy_hp)
	arena._tick_powers(3.1)
	arena._damage_dummy({"damage": 10.0, "kind": "light"})
	check(is_equal_approx(arena.dummy_hp, 25.0), "and wears off")
	# grab: close = hurt and he heals; far = nothing.
	use.call("embrace", Vector3(0, 0, -3))
	arena._execute_boss_move()
	check(arena.hp == 988 and is_equal_approx(arena.rules.boss_hp, 40.0), "a grab drains: -12 to you, +15 to him (hp %d, boss %.0f)" % [arena.hp, arena.rules.boss_hp])
	use.call("embrace", Vector3(0, 0, 4))
	arena._execute_boss_move()
	check(arena.hp == 1000, "a grab misses at range")
	# counter stance: a strike is punished, a COUNTER is not.
	use.call("riposte", Vector3(0, 0, -3))
	check(arena._warn.text.begins_with("◆"), "a stance has its own shape")
	var before: float = arena.dummy_hp
	arena._damage_dummy({"damage": 10.0, "kind": "light"})
	check(arena.hp == 986 and is_equal_approx(arena.dummy_hp, before) and arena.stance_punishes == 1, "striking the stance hurts you, not him")
	use.call("riposte", Vector3(0, 0, -3))
	arena._damage_dummy({"damage": 10.0, "kind": "counter"})
	check(arena.hp == 1000 and arena.dummy_hp < before, "a COUNTER beats the stance")
	check(arena.moves_done.get("burst", 0) >= 3 and arena.moves_done.get("slam", 0) == 2, "finished powers are counted")
	arena.queue_free()
	await process_frame
	dm.god_mode = old_god
	_restore_profile(prof)


func test_realm_three_phases_and_resume() -> void:
	var prof := _fresh_profile("test_prof_realm_phases")
	var arena = _fixture_realm()
	await process_frame
	var r: Variant = arena.rules
	var a: Dictionary = r.hit_boss(50.0)
	check(a.phase_changed and r.boss_phase == 2 and is_equal_approx(r.boss_hp, 60.0), "phase one breaks into two")
	a = r.hit_boss(60.0)
	check(a.phase_changed and not a.defeated and r.boss_phase == 3 and is_equal_approx(r.boss_hp, 70.0), "phase two breaks into three")
	check(arena._move_list() == ["riposte", "embrace"], "each phase has its own powers")
	var blob: Dictionary = arena.save_state()
	a = r.hit_boss(70.0)
	check(a.defeated and r.boss_defeated, "only the last phase kills")
	arena.queue_free()
	await process_frame
	var again = _fixture_realm()
	await process_frame
	again.restore_state(blob)
	check(again.rules.boss_phase == 3 and is_equal_approx(again.rules.boss_hp, 70.0) and not again.boss_defeated, "a phase-three save resumes in phase three")
	again.queue_free()
	await process_frame
	# The Pews is unchanged: two phases.
	var pews := preload("res://scripts/pews_rules.gd").new()
	pews.hit_boss(140.0)
	check(pews.boss_phase == 2 and not pews.boss_defeated and pews.hit_boss(180.0).defeated, "Vesper still has exactly two phases")
	_restore_profile(prof)


func test_realm_hunt_to_voice() -> void:
	var prof := _fresh_profile("test_prof_realm_hunt")
	var arena = _fixture_realm()
	await process_frame
	arena.debug_defeat()
	check(arena.boss_defeated and arena.rules.boss_phase == 3, "the dev skip walks all three phases")
	check(arena.context_label() == "FINISH", "a fallen boss offers FINISH")
	var res: Dictionary = arena.choose_finisher("CLEAN")
	check(res.trophy_id == "testboss" and prof.data.trophies.has("testboss") and int(prof.data.corruption) == 5, "CLEAN: trophy and +5 corruption")
	check(arena.context_label() == "EAT", "then EAT")
	arena.context_action()
	check(prof.data.voices.has("testboss") and int(prof.data.corruption) == 15 and arena.portal_ready, "EAT: the voice, +10 corruption, the portal")
	check(arena.context_label() == "RETURN HOME" and arena.status_text() == "RETURN HOME", "and the way home")
	arena.queue_free()
	await process_frame
	_restore_profile(prof)


func test_brutal_power_is_capped() -> void:
	var p := LairRules.blank()
	var lair := GameData.load_json("lair")
	for i in 6:
		LairRules.raise_voice(p, "vesper", 1, lair)
	check(int(p.voice_levels.vesper) == int(lair.voice_level_cap) and int(lair.voice_level_cap) == 3, "BRUTAL stops at level 3 however often a boss is re-hunted")
	var prof := _fresh_profile("test_prof_cap")
	prof.data.voice_levels["vesper"] = 3
	var pews = preload("res://scripts/pews_arena.gd").new()
	root.add_child(pews)
	await process_frame
	pews.debug_defeat()
	pews.choose_finisher("BRUTAL")
	check(int(prof.data.voice_levels.vesper) == 3, "a BRUTAL finisher in the Pews respects the cap")
	pews.queue_free()
	await process_frame
	_restore_profile(prof)


func test_run_seed_repeats() -> void:
	var old: int = Realms.run_seed
	Realms.run_seed = 0
	check(Realms.seed_scene() == 0, "normal play leaves the engine's seed alone")
	Realms.run_seed = 7
	Realms._loads = 0
	var s1 := Realms.seed_scene()
	var a := [randi(), randf()]
	var s2 := Realms.seed_scene()
	Realms._loads = 0
	check(Realms.seed_scene() == s1 and [randi(), randf()] == a, "the same run seed gives the same rolls")
	check(s1 != s2 and s1 != 0, "each scene load gets its own seed")
	Realms.run_seed = old
	randomize()


func test_voice_grudge_is_data() -> void:
	var p := LairRules.blank()
	LairRules.add_voice(p, "vesper")
	LairRules.add_voice(p, "gus")
	check(not LairRules.voice_locked(p, "vesper") and LairRules.voice_grudge("vesper").is_empty(), "a voice with no grudge is never locked")
	check(LairRules.voice_locked(p, "gus") and LairRules.voice_slots(p) == {"up": "vesper"}, "Gus's moves stay locked while his debt is unpaid")
	check(str(LairRules.voice_grudge("gus").flag) == "gus_debt_paid", "the lock names its profile flag in data")
	p.gus_debt_paid = true
	check(not LairRules.voice_locked(p, "gus") and LairRules.voice_slots(p) == {"up": "vesper", "down": "gus"}, "paying it unlocks him")
	for f in DirAccess.get_files_at("res://data/voices"):
		var v: Dictionary = GameData.load_json("voices/" + f.get_basename())
		if v.has("grudge"):
			for k in ["flag", "locked", "todo", "done"]:
				check(v.grudge.has(k), "%s's grudge has '%s'" % [f, k])
	check(not FileAccess.get_file_as_string("res://scripts/lair_sheets.gd").contains('"gus"')
		and not FileAccess.get_file_as_string("res://scripts/hunt_arena.gd").contains('== "gus"'), "no voice is special-cased by name in the sheets or the loadout")


# M6 review fixes (Dec 16): each of these was a confirmed finding.

func test_lair_south_end_is_closed() -> void:
	var prof := _fresh_profile("test_prof_lair_wall")
	var lair = preload("res://scripts/lair_arena.gd").new()
	root.add_child(lair)
	await process_frame
	await physics_frame
	var s := float(lair.cfg.layout.south) + 2.0
	var hit := lair.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(0, 1.0, s - 1.0), Vector3(0, 1.0, s + 3.0)))
	check(not hit.is_empty(), "something solid stops the hero at the lair's south edge (he fell out there in the Furfur fight)")
	var corner := lair.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(float(lair.cfg.layout.half_width) - 0.3, 1.0, s - 1.0), Vector3(float(lair.cfg.layout.half_width) - 0.3, 1.0, s + 3.0)))
	check(not corner.is_empty(), "and it reaches the corners")
	lair.queue_free()
	await process_frame
	_restore_profile(prof)


func test_same_kind_foes_resume_separately() -> void:
	var prof := _fresh_profile("test_prof_same_kind")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/realm_fixture.json"))
	data.foes = [{"kind": "Brute", "at": [-3, 0, -1.6], "hp": 40, "damage": 9}, {"kind": "Brute", "at": [3, 0, -2], "hp": 40, "damage": 9}]
	var arena = RealmArena.new()
	arena.config_data = data
	root.add_child(arena)
	await process_frame
	arena.kill_foe(1)
	var blob: Dictionary = arena.save_state()
	arena.queue_free()
	await process_frame
	var again = RealmArena.new()
	again.config_data = data
	root.add_child(again)
	await process_frame
	again.restore_state(blob)
	check(again._foes[1].dead and not again._foes[0].dead, "killing one of two same-kind foes leaves the other alive after CONTINUE")
	# An old save (kinds only) still loads the old way.
	again.restore_state({"dead_foes": ["Brute"], "phase": 1})
	check(again._foes[0].dead, "a pre-M6 save's kind list still works")
	again.queue_free()
	await process_frame
	_restore_profile(prof)


func test_realm_config_is_forgiving() -> void:
	var c: Dictionary = RealmArena.build_config({"id": "bare", "boss": {"id": "bareboss", "moves": {"hit": {"kind": "burst", "damage": 5}}}})
	check(str(c.voice.id) == "bareboss" and c.boss.phase_hp.size() >= 1, "a realm file with no voice id or phase HP still gets both")
	var one := preload("res://scripts/pews_rules.gd").new(RealmArena.build_config({"id": "one", "boss": {"id": "oneboss", "phase_hp": [50]}}))
	check(one.hit_boss(50.0).defeated and one.boss_phase == 1, "a one-phase boss dies at the end of that phase, with no phantom second one")
	one.finish("CLEAN")
	check(str(one.eat().voice_id) == "oneboss", "EAT gives that boss's voice, never Vesper's by default")
	for r: Dictionary in Realms.all():
		if r.get("built", false) == true and not r.has("script"):
			var cfg: Dictionary = RealmArena.build_config(GameData.load_json("realms/" + str(r.id)))
			check(str(cfg.voice.id) == str(r.boss_short).to_lower() and str(cfg.boss.id) == str(cfg.voice.id), "%s: voice id, boss id and registry name agree" % r.id)


func test_realm_tuning_floors() -> void:
	var cfg: Dictionary = RealmArena.build_config(JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/realm_fixture.json")))
	var tuner = preload("res://scripts/realm_tuning.gd").new("fixture", cfg)
	var spec: Dictionary = tuner.tune_spec()
	for k in ["fixture_boss_moves_ram_speed", "fixture_boss_moves_volley_speed", "fixture_boss_phase_hp_0", "fixture_minions_brute_hp"]:
		check(float(spec[k][0]) > 0.0, "%s can't be dragged to zero (min %.2f)" % [k, float(spec[k][0])])
	check(is_equal_approx(float(spec["fixture_boss_moves_swarm_first_tick"][0]), 0.025) and float(spec["fixture_boss_moves_ram_damage"][0]) == 1.0, "small numbers keep a small floor, whole numbers a floor of 1")
	tuner.free()


func test_brutal_cap_never_lowers() -> void:
	var p := LairRules.blank()
	var lair := GameData.load_json("lair")
	p.voice_levels["vesper"] = 5           # a profile from before the cap
	LairRules.raise_voice(p, "vesper", 1, lair)
	check(int(p.voice_levels.vesper) == 5, "the cap never takes power away from an old profile")
	check(LairRules.voice_gain(p, "vesper", 1, lair) == 0 and LairRules.voice_gain(LairRules.blank(), "vesper", 1, lair) == 1, "the finisher sheet can tell a full voice from one with room")
	check(preload("res://scripts/lair_tuning.gd").PATHS.has("voice_level_cap"), "the cap has a TUNE slider")


func test_unbuilt_realm_save_opens_a_clean_pews() -> void:
	var d := {"where": "quarry", "realm": {"phase": 2, "boss_hp": 3, "boss_defeated": true}}
	if Realms.built("quarry"):
		d.where = "nowhere"
	var fixed: Dictionary = Realms.sane_save(d)
	check(fixed.where == "pews" and fixed.get("realm", {}).is_empty(), "a save for a realm this build can't open starts the Pews fresh, without the other realm's fight state")
	var ok: Dictionary = Realms.sane_save({"where": "casino", "realm": {"phase": 2}})
	check(ok.where == "casino" and int(ok.realm.phase) == 2, "a good save is left alone")
	check(Realms.sane_save({"where": "lair", "realm": {"raid_wave": 2}}).realm.raid_wave == 2, "so is the lair's")


# ---------------------------------------------------------------- M7: Quarry and Ballroom (Dec 16)

func _data_realms() -> Array:
	return Realms.all().filter(func(r): return r.get("built", false) == true and not r.has("script"))


func test_data_realms_are_complete() -> void:
	check(_data_realms().map(func(r): return r.id) == ["quarry", "ballroom", "nursery", "price"], "the Quarry, the Ballroom, the Nursery and Price & Partners are built from data")
	var kinds := ["burst", "zone", "heal", "shots", "charge", "slam", "armor", "grab", "counter", "lull", "objection"]
	for r: Dictionary in _data_realms():
		var id := str(r.id)
		var c: Dictionary = RealmArena.build_config(GameData.load_json("realms/" + id))
		check(c.boss.phase_hp.size() >= 2 and c.boss.moves.size() == 3, "%s: at least two phases and three powers" % id)
		for m in c.boss.moves:
			check(kinds.has(str(c.boss.moves[m].get("kind", ""))), "%s: power '%s' has a known kind" % [id, m])
			check(float(c.boss.moves[m].get("telegraph", 0.0)) >= 0.5, "%s: '%s' is telegraphed for 0.5 s or more (BUILD_SPEC)" % [id, m])
		var used := {}
		for phase: Array in c.boss.get("phase_moves", []):
			for m in phase:
				used[m] = true
				check(c.boss.moves.has(m), "%s: phase list names a real power (%s)" % [id, m])
		check(used.size() == 3, "%s: every power is used in some phase" % id)
		check(c.foes.size() >= 1 and c.hazards.size() >= 1, "%s: an enemy type and a hazard" % id)
		if r.get("finale", false) == true:
			# Price & Partners: three phases, no loot, no voice (you're there to collect).
			check(c.boss.phase_hp.size() == 3 and c.loot.is_empty() and c.has("finale"), "%s: three phases, no loot, marked as the finale in both files" % id)
			continue
		for item: Dictionary in c.loot:
			check(c.field.loot_at.has(str(item.id)), "%s: loot '%s' has a place in the room" % [id, item.id])
		var voice: Dictionary = GameData.load_json("voices/" + str(c.voice.id))
		check(str(voice.get("id", "")) == str(c.voice.id) and voice.has("special"), "%s: its voice file exists with a special" % id)
		for k in ["lair", "fight", "low_hp", "combo", "kill"]:
			check(not voice.get("lines", {}).get(k, []).is_empty(), "%s: the voice has a '%s' line" % [id, k])
		check(GameData.load_json("trophies").trophies.has(str(c.boss.id)), "%s: its trophy exists" % id)
		check(not str(c.voice.get("dialogue", "")).is_empty(), "%s: the eaten boss says something" % id)
	var q: Dictionary = RealmArena.build_config(GameData.load_json("realms/quarry")).boss.moves
	check(q.bulwark.kind == "armor" and q.battering_ram.kind == "charge" and q.quake.kind == "slam", "Rook: Bulwark, Battering Ram, Quake (DESIGN.md)")
	var b: Dictionary = RealmArena.build_config(GameData.load_json("realms/ballroom")).boss.moves
	check(b.riposte.kind == "counter" and b.fleche.kind == "charge" and b.thousand_cuts.kind == "burst" and int(b.thousand_cuts.hits) > 1, "Ines: Riposte, Fleche, Thousand Cuts (DESIGN.md)")


func test_quarry_and_ballroom_open_in_either_order() -> void:
	check(not Realms.open_for(["vesper"], "quarry") and not Realms.open_for(["vesper"], "ballroom"), "neither opens before Gus is eaten")
	check(Realms.open_for(["vesper", "gus"], "quarry") and Realms.open_for(["vesper", "gus"], "ballroom"), "Gus opens both at once")
	check(Realms.open_for(["vesper", "gus", "ines"], "quarry") and Realms.open_for(["vesper", "gus", "rook"], "ballroom"), "doing one first leaves the other open")
	check(not Realms.open_for(["vesper", "gus", "rook"], "nursery") and not Realms.open_for(["vesper", "gus", "ines"], "nursery"), "the Nursery needs both")
	check(Realms.open_for(["vesper", "gus", "rook", "ines"], "nursery") and not Realms.open_for(["vesper", "gus", "rook", "ines"], "price"), "both open the Nursery; Price & Partners waits for Hollis")
	check(Realms.open_for(["vesper", "gus", "rook", "ines", "hollis"], "price"), "Hollis opens Price & Partners")


func test_realms_build_and_run() -> void:
	var prof := _fresh_profile("test_prof_m7")
	for r: Dictionary in _data_realms():
		var arena: Node = Realms.make(str(r.id))
		root.add_child(arena)
		await process_frame
		check(arena.get_script().resource_path == "res://scripts/realm_arena.gd" and arena.boss_short() == str(r.boss_short), "%s builds from data with its own boss" % r.id)
		check(arena._foes.size() == arena.rules.config.foes.size() and arena._loot_nodes.size() == arena.rules.config.loot.size(), "%s: foes and loot are in the room" % r.id)
		check(not arena.blocked(arena.hero.position, 0.3) and not arena.blocked(arena.dummy.position, 0.3), "%s: nobody spawns inside a prop" % r.id)
		for foe in arena._foes:
			check(not arena.blocked(foe.actor.position, 0.3), "%s: no minion spawns inside a prop" % r.id)
		# Nothing hangs over the floor: the camera looks straight down through it (Dec 16 render).
		for b: Dictionary in arena.rules.config.world.boxes:
			if b.get("solid", true) != true:
				check(maxf(float(b.a[1]), float(b.b[1])) <= 0.5, "%s: no unsolid slab floats over the floor" % r.id)
		arena.debug_defeat()
		if r.get("finale", false) == true:
			var reached := [false]
			arena.finale_reached.connect(func(): reached[0] = true)
			arena.hero.global_position = arena.objective_position()
			check(arena.context_label() == arena.DESK, "%s: the fallen boss leaves his desk, not FINISH or EAT" % r.id)
			arena.context_action()
			check(reached[0] and not prof.data.voices.has("price") and not arena.portal_ready, "%s: the desk ends the run; Price is never a voice" % r.id)
		else:
			arena.choose_finisher("CLEAN")
			arena.context_action()
			check(prof.data.voices.has(str(r.boss_short).to_lower()) and prof.data.trophies.has(str(r.boss_short).to_lower()) and arena.portal_ready, "%s: the hunt ends in a trophy, a voice and the way home" % r.id)
		arena.queue_free()
		await process_frame
	_restore_profile(prof)


func test_rockfall_hurts_whoever_is_under_it() -> void:
	var prof := _fresh_profile("test_prof_rock")
	var dm: Node = root.get_node("DebugMenu")
	var old_god: bool = dm.god_mode
	dm.god_mode = false
	var arena: Node = Realms.make("quarry")
	root.add_child(arena)
	await process_frame
	var rock: Dictionary = arena._hazard("rockfall")
	arena.moves = arena.moves.duplicate(true)
	arena._tick_hazards(float(rock.every) + 1.0)
	check(arena._rocks.is_empty(), "no rock falls before the fight starts")
	arena.encounter_started = true
	arena.rules.engaged = true
	arena._boss_cd = 999.0
	arena.max_hp = 500
	arena.hp = 500
	arena.hero.position = Vector3(0, 0, 3)
	arena._foes[0].actor.position = Vector3(0.8, 0, 3)
	arena._foes[1].actor.position = Vector3(7, 0, 7)
	arena.dummy.position = Vector3(-0.8, 0, 3)
	var boss_before: float = arena.dummy_hp
	arena._tick_hazards(float(rock.every) + 0.01)
	check(arena._rocks.size() == 1 and arena.get_node_or_null("RockMark") != null, "a ring marks the ground first")
	check(arena.danger_spots().size() == 1 and arena.danger_spots()[0].at.distance_to(Vector3(0, 0, 3)) < 0.01, "the mark is where the hero stood")
	check(arena.hp == 500 and arena.rockfalls == 0, "nothing lands during the warning")
	arena._tick_hazards(float(rock.delay) + 0.01)
	check(arena.rockfalls == 1 and arena.hp == 500 - int(rock.damage), "rock hurts a hero who stays (hp %d)" % arena.hp)
	check(is_equal_approx(arena._foes[0].hp, 70.0 - float(rock.foe_damage)) and is_equal_approx(arena._foes[1].hp, 70.0), "it hurts the minion under it and not the one across the pit")
	check(is_equal_approx(arena.dummy_hp, boss_before - float(rock.boss_damage)), "and Rook, if you bait him under it")
	arena.hp = 500
	arena._iframes = 0.0
	arena._tick_hazards(float(rock.every) + 0.01)
	arena.hero.position = Vector3(6, 0, -3)
	arena._tick_hazards(float(rock.delay) + 0.01)
	check(arena.hp == 500 and arena.rockfalls == 2, "walking off the mark avoids it")
	arena.queue_free()
	await process_frame
	dm.god_mode = old_god
	_restore_profile(prof)


func test_mirror_cuts_both_ways() -> void:
	var prof := _fresh_profile("test_prof_mirror")
	var dm: Node = root.get_node("DebugMenu")
	var old_god: bool = dm.god_mode
	dm.god_mode = false
	var arena: Node = Realms.make("ballroom")
	root.add_child(arena)
	await process_frame
	var mirror: Dictionary = arena._hazard("mirror")
	check(arena._mirrors.size() == 2, "two mirrors in the room")
	var at: Vector3 = arena._mirrors[0].at
	var inside := at + Vector3(1.4, 0, 0) if at.x < 0 else at - Vector3(1.4, 0, 0)
	arena.hero.position = inside
	arena._tick_hazards(0.016)
	check(arena.context_label() != "SHATTER", "no SHATTER before the fight (a hunter doesn't announce himself)")
	arena.encounter_started = true
	arena.rules.engaged = true
	arena._boss_cd = 999.0
	arena.moves = arena.moves.duplicate(true)
	arena.max_hp = 500
	arena.hp = 500
	arena._foes[0].actor.position = inside + Vector3(0, 0, 1.0)
	arena._foes[1].actor.position = Vector3(0, 0, 7.5)
	arena.dummy.position = inside + Vector3(0, 0, -1.2)
	var boss_before: float = arena.dummy_hp
	arena._tick_hazards(0.016)
	check(arena.context_label() == "SHATTER", "SHATTER is offered beside a mirror in the fight")
	arena.context_action()
	check(arena._mirrors[0].broken and arena.mirrors_shattered == 1, "it breaks")
	check(arena.hp == 500 - int(mirror.self_damage), "it cuts you too (hp %d)" % arena.hp)
	check(is_equal_approx(arena._foes[0].hp, 34.0 - float(mirror.foe_damage)) and is_equal_approx(arena._foes[1].hp, 34.0), "it cuts the duelist beside it, not the one across the room")
	check(is_equal_approx(arena.dummy_hp, boss_before - float(mirror.boss_damage)), "and Ines when she stands close")
	arena._tick_hazards(0.016)
	check(arena.context_label() != "SHATTER" and not arena.shatter_mirror(0), "a mirror breaks once")
	# A stance never punishes the mirror: only a strike does.
	arena.rules.config.boss.phase_moves = [["riposte"], ["riposte"]]
	arena._boss_move_index = 0
	arena.dummy.position = arena._mirrors[1].at
	arena._begin_boss_move()
	arena.hp = 500
	arena._iframes = 0.0
	arena.shatter_mirror(1)
	check(arena.stance_punishes == 0 and arena.hp == 500 - int(mirror.self_damage), "shattering a mirror on a riposting Ines is not punished as a strike")
	var blob: Dictionary = arena.save_state()
	arena.queue_free()
	await process_frame
	var again: Node = Realms.make("ballroom")
	root.add_child(again)
	await process_frame
	again.restore_state(blob)
	check(again._mirrors[0].broken and again._mirrors[1].broken, "broken mirrors stay broken on CONTINUE")
	again.queue_free()
	await process_frame
	dm.god_mode = old_god
	_restore_profile(prof)


# ---------------------------------------------------------------- M8: Nursery, Price & Partners, the ending (Dec 16)

const EndingRules = preload("res://scripts/ending_rules.gd")


func _fight_ready(id: String) -> Node:
	var arena: Node = Realms.make(id)
	root.add_child(arena)
	return arena


func test_hollis_and_price_powers_match_the_design() -> void:
	var n: Dictionary = RealmArena.build_config(GameData.load_json("realms/nursery")).boss.moves
	check(n.embrace.kind == "grab" and n.swarm.kind == "zone" and n.lullaby.kind == "lull", "Hollis: Embrace, Swarm, Lullaby (DESIGN.md)")
	var c: Dictionary = RealmArena.build_config(GameData.load_json("realms/price"))
	check(c.boss.moves.objection.kind == "objection" and c.boss.phase_hp.size() == 3, "Price: three phases and OBJECTION (BUILD_SPEC)")
	for phase: Array in c.boss.phase_moves:
		check(phase.has("objection"), "Price objects in every phase")
	check(not c.hazards.filter(func(h): return h.kind == "fine_print").is_empty(), "Price & Partners has fine-print floors")


func test_lullaby_sleep() -> void:
	var prof := _fresh_profile("test_prof_lull")
	var dm: Node = root.get_node("DebugMenu")
	var old_god: bool = dm.god_mode
	dm.god_mode = false
	var arena := _fight_ready("nursery")
	await process_frame
	var lull: Dictionary = arena._hazard("lullaby")
	arena._tick_sleep(1.0)
	check(is_zero_approx(arena.drowsy), "no drowsiness before the fight")
	arena.encounter_started = true
	arena.rules.engaged = true
	arena._boss_cd = 999.0
	for i in arena._foes.size():
		arena.kill_foe(i)
	arena._tick_sleep(0.016)
	arena._tick_sleep(1.0)
	check(arena.drowsy >= float(lull.rate) and arena.drowsy < float(lull.rate) * 1.1, "standing still fills it (%.0f after a second)" % arena.drowsy)
	arena.hero.global_position += Vector3(2.0, 0, 0)
	arena._tick_sleep(0.5)
	check(arena.drowsy < float(lull.rate) and arena.asleep <= 0.0, "moving drains it (%.0f)" % arena.drowsy)
	arena.drowsy = 99.9
	arena._tick_sleep(0.5)
	check(arena.asleep > 0.0 and arena.sleeps == 1 and arena.status_text().contains("ASLEEP"), "at 100 you fall asleep, and the HUD says so")
	var before: int = arena.hits_landed
	arena._input_move({"kind": "light"})
	check(arena._move.is_empty() and arena.hits_landed == before, "asleep: a strike does nothing")
	arena.hp = arena.max_hp
	arena._hurt("zone", 5, arena.dummy.global_position)
	arena._tick_sleep(0.016)
	arena._tick_sleep(0.016)
	check(arena.asleep <= 0.0 and arena.drowsy < 50.0, "a hit wakes you, and you stay awake on the next frames (drowsy %.0f)" % arena.drowsy)
	arena.drowsy = 100.0
	arena._tick_sleep(0.016)
	var cd: float = arena._dodge_cd
	arena._dodge_cd = 0.0
	arena.dodge()
	check(arena.asleep > 0.0 and is_zero_approx(arena._dodge_cd) and not arena.counter_ready() and arena.context_label() == "", "asleep: no DODGE, no COUNTER, no context action")
	arena._dodge_cd = cd
	arena._wake()
	arena.drowsy = 100.0
	arena._tick_sleep(0.016)
	arena._tick_sleep(float(lull.sleep) + 0.1)
	check(arena.asleep <= 0.0 and is_zero_approx(arena.drowsy), "otherwise you wake when the sleep runs out, rested")
	# Hollis's Lullaby adds to it.
	arena.drowsy = 0.0
	arena.rules.config.boss.phase_moves = [["lullaby"], ["lullaby"]]
	arena._boss_move_index = 0
	arena.hero.position = arena.dummy.position + Vector3(0, 0, 3)
	arena._begin_boss_move()
	arena._execute_boss_move()
	check(is_equal_approx(arena.drowsy, float(arena.rules.config.boss.moves.lullaby.amount)), "her Lullaby adds drowsiness in its radius (%.0f)" % arena.drowsy)
	arena.queue_free()
	await process_frame
	dm.god_mode = old_god
	_restore_profile(prof)


func test_objection_voids_specials_and_a_loophole_answers() -> void:
	var prof := _fresh_profile("test_prof_objection")
	var arena := _fight_ready("price")
	await process_frame
	arena.encounter_started = true
	arena.rules.engaged = true
	arena._boss_cd = 999.0
	arena.hero.position = Vector3(7, 0, 7)                  # off the fine print
	check(not arena.specials_void() and not arena._special_move("toward").is_empty(), "specials work to begin with")
	arena.combat.cooldowns.clear()
	arena.rules.config.boss.phase_moves = [["objection"], ["objection"], ["objection"]]
	arena._boss_move_index = 0
	arena._begin_boss_move()
	check(arena._warn.text.begins_with("§"), "OBJECTION has its own shape")
	check(not arena.loophole_ready() and arena.context_label() != "LOOPHOLE", "no loophole without a clause read")
	arena._execute_boss_move()
	check(arena.void_time > 0.0 and arena.specials_void() and arena._special_move("toward").is_empty() and arena.specials_voided == 1, "OBJECTION voids specials")
	check(not arena.combat.light().is_empty(), "plain strikes still work")
	check(arena.status_text().contains("SPECIALS VOID"), "the HUD says specials are void")
	arena._tick_sleep(float(arena.rules.config.boss.moves.objection.duration) + 0.1)
	check(not arena.specials_void(), "it runs out")
	# With a clause from Furfur's cage, LOOPHOLE throws it out.
	prof.data.clauses_read = 1
	arena._begin_boss_move()
	check(arena.loophole_ready() and arena.context_label() == "LOOPHOLE", "a clause read makes LOOPHOLE available while he objects")
	var hp_before: float = arena.dummy_hp
	arena.context_action()
	check(arena.loopholes == 1 and arena._boss_telegraph <= 0.0 and arena.void_time <= 0.0 and arena.dummy_hp < hp_before, "LOOPHOLE cancels the objection and hurts him")
	arena._begin_boss_move()
	arena._execute_boss_move()
	check(arena.specials_void() and arena.loophole_ready(), "a loophole also ends an objection already in force")
	arena.use_loophole()
	check(not arena.specials_void(), "specials are back")
	# Fine print.
	var spot: Vector3 = arena._fine[0].at
	arena.hero.position = spot
	arena.hero.global_position = spot
	check(arena._fine.size() == 3 and arena.specials_void() and arena._special_move("toward").is_empty(), "standing on fine print voids specials")
	arena.hero.global_position = spot + Vector3(float(arena._fine[0].radius) + 0.5, 0, 0)
	check(not arena.specials_void(), "stepping off restores them")
	arena._hazard("fine_print").radius = float(arena._fine[0].radius) + 2.0
	check(arena.specials_void(), "the fine-print radius slider acts on the live rule")
	arena.queue_free()
	await process_frame
	_restore_profile(prof)


func test_endings_and_record() -> void:
	var data := GameData.load_json("endings")
	for e: Dictionary in data.endings:
		check(e.shots.size() >= 2 and not e.shots[0].has("say") and not str(e.title).is_empty(), "%s has a title and a scene" % e.id)
		for card: Array in e.shots.slice(1).map(func(x): return x.say):
			check(card.size() == 2 and str(card[0]).length() <= 70, "%s: a card is two short lines" % e.id)
	var credits := JSON.stringify(data.credits)
	for word in ["Claude", "Grok", "ChatGPT", "Codex", "Gemini", "Anthropic", "OpenAI", " AI"]:
		check(not credits.contains(word), "credits name no AI tools (%s)" % word)
	check(credits.contains("3 Eyed Fox Studios") and credits.contains("tomkranis") and credits.contains("CC-BY 4.0"), "credits name the studio and carry the fox's CC-BY credit")
	var p := LairRules.blank()
	check(int(p.runs_finished) == 0 and p.endings == [], "a new profile has finished nothing")
	EndingRules.record(p, "new_partner")
	EndingRules.record(p, "new_partner")
	EndingRules.record(p, "paid_in_full")
	check(int(p.runs_finished) == 3 and p.endings == ["new_partner", "paid_in_full"], "runs are counted; each ending is remembered once")
	var old := {"cash": 5}
	root.get_node("Profile")._migrate(old)
	check(old.has("runs_finished") and old.has("endings"), "an older profile gains the new keys")


## Dec 31 2026: the player's choices open the endings, never corruption. Every mix of clauses, secrets and Furfur
## being there or not leaves something on the desk, and each ending can be reached.
func test_choices_open_the_endings() -> void:
	var data := GameData.load_json("endings")
	var fur := GameData.load_json("furfur")
	var p := LairRules.blank()
	var ids := func() -> Array: return EndingRules.desk(p, data, fur).filter(func(r): return r[1] == "").map(func(r): return r[0].id)
	var seen := {}
	for stage: String in ["none", "invading", "caged", "released"]:
		for c in 5:
			for l in 7:
				for corruption: int in [0, 50, 100]:
					p.furfur = stage
					p.clauses_read = c
					p.furfur_lore = l
					p.corruption = corruption
					var open: Array = ids.call()
					var want := ["the_devil_you_owe"]
					if c >= 2: want.append("new_partner")
					if c >= 3: want.append("paid_in_full")
					if c >= 4 and l >= 6 and stage == "caged": want.append("killing_the_unkillable")
					if open != want:
						check(false, "%s, %d clauses, %d secrets, corruption %d: %s on the desk, not %s" % [stage, c, l, corruption, open, want])
					for id in open: seen[id] = true
	check(seen.size() == 4 and data.endings.size() == 4, "all four can be reached")
	# What the desk says about the ones still closed. Not a word about the hidden one.
	p = LairRules.blank()
	p.clauses_read = 2
	var rows: Array = EndingRules.desk(p, data, fur)
	check(rows.size() == 3 and rows[2][1] == "FURFUR NEVER READ YOU CLAUSE 9(c)", "a closed one names its clause: %s" % rows[2][1])
	check(rows.all(func(r): return r[0].id != "killing_the_unkillable"), "the hidden one isn't mentioned")
	check(EndingRules.clause(EndingRules.by_id("paid_in_full", data), fur).begins_with("9(c)"), "tearing it up quotes the clause that voids it")
	# The hidden one costs Furfur, for good.
	p.furfur = "caged"
	p.clauses_read = 4
	p.furfur_lore = 6
	p.cash = 100
	p.failures_unvented = 1
	p.vent_unlocks = 1
	EndingRules.record(p, "killing_the_unkillable")
	const FR = preload("res://scripts/furfur_rules.gd")
	check(not FR.caged(p) and FR.vent(p, fur).is_empty() and FR.talk(p, fur) == "" and FR.mercy(p, fur) == "", "with Furfur gone: no VENT, no TALK, no mercies")
	check(FR.light_extras(p, fur).size() == 1, "what he already taught Cain stays in his hands")
	p.hunts = 9
	check(not FR.arrive(p, true, fur) and p.furfur == "released", "he never comes back, not after a lost hunt either")
	check(ids.call() == ["the_devil_you_owe", "new_partner", "paid_in_full"], "the next run still has the other three")


## The desk itself: walk there, see what's open, change your mind for free, pick, and the run is over.
func test_price_desk_ends_the_run() -> void:
	var prof := _fresh_profile("test_prof_desk")
	prof.data.clauses_read = 2
	var save: Node = root.get_node("Save")
	save.path = "user://test_desk.json"
	# A save from the last build: Price is down and COLLECT was all there was.
	save.write({"where": "price", "realm": {"phase": 3, "boss_hp": 0.0, "boss_defeated": true, "engaged": true, "hero_at": [3.0, 0.0, 4.0]}})
	var g: Control = load("res://scenes/game.tscn").instantiate()
	root.add_child(g)
	await process_frame
	await process_frame
	var ar: Node = g.arena
	check(ar.at_the_end() and ar.has_node("DeskRing") and ar.context_label() == "" and ar.status_text().contains("DESK"),
		"an older save with Price down opens in his office, with the desk lit: %s" % ar.status_text())
	ar.hero.global_position = ar.objective_position()
	check(ar.context_label() == ar.DESK, "standing at the desk offers it")
	ar.context_action()
	var desk := g.get_node_or_null("Desk")
	check(desk != null, "it opens the last pick")
	if desk == null:
		return
	check(not desk.find_child("Pick_the_devil_you_owe", true, false).disabled and not desk.find_child("Pick_new_partner", true, false).disabled
		and desk.find_child("Pick_paid_in_full", true, false).disabled and desk.find_child("Pick_killing_the_unkillable", true, false) == null,
		"two clauses: two endings to pick, one closed, nothing about the fourth")
	desk.find_child("Pick_new_partner", true, false).pressed.emit()
	g.get_node("DeskSure").find_child("Back", true, false).pressed.emit()
	await process_frame
	check(save.exists() and int(prof.data.runs_finished) == 0 and g.get_node_or_null("DeskSure") == null, "BACK costs nothing")
	desk.find_child("Close", true, false).pressed.emit()
	await process_frame
	check(g.get_node_or_null("Desk") == null and ar.context_label() == ar.DESK, "CLOSE leaves the desk waiting")
	g.end_run("new_partner")
	g.end_run("paid_in_full")
	check(prof.data.endings == ["new_partner"] and int(prof.data.runs_finished) == 1 and not save.exists() and EndingRules.pending == "new_partner",
		"one pick counts, once: %s" % [prof.data.endings])
	while root.get_node("Loader").busy():
		await process_frame
	if current_scene != null and current_scene.name == "Ending":
		current_scene.queue_free()
	EndingRules.pending = ""
	g.queue_free()
	await process_frame
	save.clear()
	save.path = "user://run.json"
	_restore_profile(prof)


## Codex on 71a48ab: a full phone at Price's desk lost the ending and the run with it. Whatever fails, and whenever the
## game is closed, the pick either counts once or leaves everything as it was.
func test_a_pick_that_cannot_save_costs_nothing() -> void:
	var prof := _fresh_profile("test_prof_pick")
	var save: Node = root.get_node("Save")
	var broken := _faulty_storage()
	var files := [save.file, prof.file]
	save.path = "user://test_pick.json"
	var restart := func() -> void:      # what a closed app leaves: only the two files
		prof.load_profile()
		save._owed = {}
		save._cleared = false
	var at_the_desk := func(id: String) -> Array:
		save.file = broken.new()
		prof.file = broken.new()
		prof.reset()
		prof.data.merge({"clauses_read": 4, "furfur_lore": 6, "furfur": "caged", "cash": 7}, true)
		check(prof.save(), "the profile saves")
		save.write({"where": "price", "realm": {"phase": 3, "boss_hp": 0.0, "boss_defeated": true, "engaged": true, "hero_at": [3.0, 0.0, 4.0]}})
		var g: Control = load("res://scenes/game.tscn").instantiate()
		root.add_child(g)
		await process_frame
		g._on_finale()
		g.get_node("Desk").find_child("Pick_" + id, true, false).pressed.emit()
		return [g, g.get_node("DeskSure").find_child("Yes", true, false), g.get_node("DeskSure").find_child("Clause", true, false)]
	var away := func(g: Node) -> void:
		while root.get_node("Loader").busy():
			await process_frame
		if current_scene != null and current_scene.name == "Ending":
			current_scene.queue_free()
		EndingRules.pending = ""
		g.free()
		await process_frame
	for id: String in ["new_partner", "killing_the_unkillable"]:
		for fault: String in ["short", "shut", "swap"]:
			for reopen in [false, true]:
				var what := "%s, %s, %s" % [id, fault, "game closed" if reopen else "same card"]
				var row: Array = await at_the_desk.call(id)
				var kept := FileAccess.get_file_as_string(prof.path)
				var run := FileAccess.get_file_as_string(save.path)
				var before: Dictionary = prof.data.duplicate(true)
				prof.file.fault = fault
				row[1].pressed.emit()
				row[1].pressed.emit()
				check(not row[0].leaving and not root.get_node("Loader").busy() and row[2].text.contains("NOT SAVED"), what + ": still at the desk, and it says why")
				check(prof.data == before and FileAccess.get_file_as_string(prof.path) == kept, what + ": the profile is as it was")
				check(save.exists() and FileAccess.get_file_as_string(save.path) == run, what + ": the run is still there")
				prof.file.fault = ""
				if reopen:
					row[0].free()
					restart.call()
					check(save.exists() and prof.data.furfur == "caged" and prof.data.endings.is_empty(), what + ": CONTINUE is still there")
					var g: Control = load("res://scenes/game.tscn").instantiate()
					root.add_child(g)
					await process_frame
					check(g.arena.at_the_end(), what + ": and opens at the desk")
					row[0] = g
					g.end_run(id)
				else:
					row[1].pressed.emit()
				check(prof.data.endings == [id] and int(prof.data.runs_finished) == 1 and not save.exists() and EndingRules.pending == id, what + ": with room, the same button finishes it, once")
				check(prof.data.furfur == ("released" if id == "killing_the_unkillable" else "caged"), what + ": Furfur's fate goes with it")
				await away.call(row[0])
	# The pick is safe but the run's file can't be deleted, or the game is closed just before it would be.
	for how: String in ["stuck", "closed"]:
		var row: Array = await at_the_desk.call("killing_the_unkillable")
		if how == "stuck":
			save.file.fault = "stuck"
			row[1].pressed.emit()
			check(row[0].leaving and not save.exists(), "stuck: the ending plays and there's no CONTINUE")
		else:
			var run: String = save.id()
			check(prof.commit(func(p): EndingRules.record(p, "killing_the_unkillable", run)), "closed: the pick is safe")
		await away.call(row[0])
		restart.call()
		check(FileAccess.file_exists(save.path) and not save.exists() and save.read().is_empty(), how + ": the old file is still on the phone, and the run is over all the same")
		check(prof.data.endings == ["killing_the_unkillable"] and int(prof.data.runs_finished) == 1 and prof.data.furfur == "released", how + ": counted once, Furfur is gone")
		var t: Control = load("res://scenes/title.tscn").instantiate()
		root.add_child(t)
		check(not t.find_children("*", "Button", true, false).any(func(b): return b.text.begins_with("CONTINUE")), how + ": the title doesn't offer it")
		t.free()
		save.file.fault = ""
		check(save.write({"where": "pews", "hp": 90}) and save.exists() and int(save.read().hp) == 90, how + ": the next run takes its place")
		save.clear()
	# An ended run that still carries an old build's rewards hands them over instead of taking them with it.
	prof.reset()
	var f := FileAccess.open(save.path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"_version": 6, "where": "price", "carry": {"cash": 10}, "carry_id": "old"}))
	f.close()
	prof.data.finished_run = save.id()
	prof.save()
	restart.call()
	check(not save.exists() and save.write({"where": "pews"}) and int(prof.data.cash) == 10, "rewards an ended run was still carrying arrive")
	save.clear()
	save.file = files[0]
	prof.file = files[1]
	save.path = "user://run.json"
	_restore_profile(prof)


func test_ending_scene_reaches_credits_and_title() -> void:
	for id in GameData.load_json("endings").endings.map(func(e): return e.id):
		EndingRules.pending = id
		var scene: Control = (load("res://scenes/ending.tscn") as PackedScene).instantiate()
		var vp := SubViewport.new()
		vp.size = Vector2i(960, 540)
		root.add_child(vp)
		vp.add_child(scene)
		await process_frame
		check(str(scene.ending.id) == id and scene.text.text == str(scene.ending.title), "the ending scene opens on %s's title" % id)
		var taps := 0
		while not scene.in_credits and taps < 20:
			scene.next()
			taps += 1
		check(scene.in_credits and taps == scene.cards().size() + 1, "a tap per card leads to the credits (%d taps)" % taps)
		await process_frame
		var roll: Control = scene.get_node("Credits")
		check(roll.get_child_count() > 6 and roll.position.y > 0.0, "the credits start below the screen")
		var y0: float = roll.position.y
		scene._process(1.0)
		check(roll.position.y < y0, "and roll upward")
		check(scene.get_node("Skip").get_global_rect().size.y >= UI.MIN_TOUCH, "SKIP is a full-size touch target")
		scene.set_process(false)
		vp.queue_free()
		await process_frame
	EndingRules.pending = ""


# M7 review fixes (Dec 16): each was a confirmed finding.

func test_every_realm_boss_power_runs_with_its_own_numbers() -> void:
	var prof := _fresh_profile("test_prof_real_moves")
	var dm: Node = root.get_node("DebugMenu")
	var old_god: bool = dm.god_mode
	dm.god_mode = false
	for r: Dictionary in _data_realms():
		var arena: Node = Realms.make(str(r.id))
		root.add_child(arena)
		await process_frame
		arena.encounter_started = true
		arena.rules.engaged = true
		for i in arena._foes.size():
			arena.kill_foe(i)
		arena.moves = arena.moves.duplicate(true)
		for move_name: String in arena.rules.config.boss.moves:
			var data: Dictionary = arena.rules.config.boss.moves[move_name]
			var kind := str(data.kind)
			arena.max_hp = 1000
			arena.hp = 1000
			arena._iframes = 0.0
			arena.asleep = 0.0
			arena.drowsy = 0.0
			arena.void_time = 0.0
			arena.dummy.position = Vector3(0, 0, -4)
			arena.hero.position = Vector3(0, 0, -2.6)
			arena.hero.global_position = Vector3(0, 0, -2.6)
			arena.rules.config.boss.phase_moves = [[move_name], [move_name], [move_name]]
			arena._boss_move_index = 0
			arena._begin_boss_move()
			check(arena._warn.visible and arena._boss_telegraph >= 0.5, "%s/%s is telegraphed" % [r.id, move_name])
			var boss_hp: float = arena.dummy_hp
			if kind == "counter":
				arena._damage_dummy({"damage": 5.0, "kind": "light"})
				check(arena.hp == 1000 - int(data.damage) and is_equal_approx(arena.dummy_hp, boss_hp), "%s/%s punishes a strike with its own damage" % [r.id, move_name])
				continue
			arena._execute_boss_move()
			arena._boss_cd = 999.0
			for step in 40:
				arena._iframes = 0.0
				arena._tick_powers(0.05)
				arena._tick_hazards(0.0)
			match kind:
				"armor":
					check(is_equal_approx(arena._armor_scale, float(data.scale)), "%s/%s sets its own armor scale" % [r.id, move_name])
					arena._armor_time = float(data.duration)        # the 2 s of ticking above used it up
					var before: float = arena.dummy_hp
					arena._damage_dummy({"damage": 10.0, "kind": "light"})
					check(is_equal_approx(before - arena.dummy_hp, 10.0 * float(data.scale)), "%s/%s cuts a hit to its own scale" % [r.id, move_name])
				"lull":
					check(is_equal_approx(arena.drowsy, float(data.amount)) or arena.asleep > 0.0, "%s/%s adds its own drowsiness" % [r.id, move_name])
				"objection":
					check(arena.objections >= 1, "%s/%s is sustained" % [r.id, move_name])
				"burst":
					check(arena.hp == 1000 - int(data.damage) * int(data.get("hits", 1)), "%s/%s lands %d time(s) for its own damage (hp %d)" % [r.id, move_name, int(data.get("hits", 1)), arena.hp])
				_:
					check(arena.hp < 1000 and (1000 - arena.hp) % int(data.damage) == 0, "%s/%s hurts a hero who stands still, in steps of its own damage (hp %d)" % [r.id, move_name, arena.hp])
		arena.queue_free()
		await process_frame
	dm.god_mode = old_god
	_restore_profile(prof)


func test_hazard_never_kills_both() -> void:
	var prof := _fresh_profile("test_prof_both_dead")
	var dm: Node = root.get_node("DebugMenu")
	var old_god: bool = dm.god_mode
	dm.god_mode = false
	var arena: Node = Realms.make("quarry")
	root.add_child(arena)
	await process_frame
	arena.encounter_started = true
	arena.rules.engaged = true
	arena.rules.boss_phase = 2
	arena.rules.boss_hp = 10.0
	arena.dummy_hp = 10.0
	arena.hp = 5
	arena.hero.global_position = Vector3(0, 0, 3)
	arena.dummy.global_position = Vector3(0.5, 0, 3)
	arena._land_rock(Vector3(0, 0, 3), arena._hazard("rockfall"))
	check(arena.hero.dead and not arena.boss_defeated, "a rock that kills the hero does not also finish Rook")
	check(arena.context_label() == "", "and nothing is offered to a dead hero")
	arena.queue_free()
	await process_frame
	var ball: Node = Realms.make("ballroom")
	root.add_child(ball)
	await process_frame
	ball.encounter_started = true
	ball.rules.engaged = true
	ball.rules.boss_phase = 2
	ball.rules.boss_hp = 20.0
	ball.dummy_hp = 20.0
	ball.hp = 6
	var at: Vector3 = ball._mirrors[0].at
	ball.dummy.global_position = at + Vector3(1.2, 0, 0)
	ball.shatter_mirror(0)
	check(ball.boss_defeated and not ball.hero.dead and ball.hp == 6, "the mirror that wins the fight does not also kill you")
	ball.queue_free()
	await process_frame
	dm.god_mode = old_god
	_restore_profile(prof)


func test_m7_review_small_fixes() -> void:
	var prof := _fresh_profile("test_prof_m7_small")
	var spec: Dictionary = preload("res://scripts/lair_tuning.gd").new().tune_spec()
	for id in GameData.load_json("trophies").trophies:
		for row in ["offence", "defence", "utility"]:
			for key in GameData.load_json("trophies").trophies[id][row]:
				if key != "what":
					check(spec.keys().any(func(k): return str(k).begins_with(str(id) + "_" + row.left(3)) or k == "%s_%s_%s" % [id, row, key]), "%s's %s perk '%s' has a TUNE slider" % [id, row, key])
		if GameData.load_json("voices/" + str(id)).has("special"):
			check(spec.has("%s_voice_damage" % id) and spec.has("%s_voice_cooldown" % id), "%s's voice special has TUNE sliders" % id)
	var tuner = preload("res://scripts/lair_tuning.gd").new()
	var old: float = float(GameData.load_json("voices/rook").special.damage)
	tuner.set("rook_voice_damage", 41.0)
	check(is_equal_approx(float(GameData.load_json("voices/rook").special.damage), 41.0) and is_equal_approx(float(tuner.get("rook_voice_damage")), 41.0), "a generated slider writes the live voice data")
	tuner.set("rook_voice_damage", old)
	tuner.free()
	check(Realms.loot_name("sledge_head") == "SLEDGE HEAD" and Realms.loot_name("chips") == "CHIPS" and Realms.loot_name("no_such_thing") == "NO SUCH THING", "loot shows a real name, never an id with underscores")
	# Per-kind attack cooldown reaches the fight.
	var ball: Node = Realms.make("ballroom")
	root.add_child(ball)
	await process_frame
	check(is_equal_approx(float(ball.rules.config.minions.duelist_attack_cooldown), 1.8), "the Duelist's own cooldown is in its rules")
	check(FileAccess.get_file_as_string("res://scripts/hunt_arena.gd").contains('minions.get(key + "_attack_cooldown", minions.attack_cooldown)'), "and the fight code reads it per kind")
	# Earned combo moves beat a stance; SHATTER yields to nearer loot.
	ball.encounter_started = true
	ball.rules.engaged = true
	ball.rules.config.boss.phase_moves = [["riposte"], ["riposte"]]
	ball._boss_move_index = 0
	ball._begin_boss_move()
	var hp0: float = ball.dummy_hp
	ball._damage_dummy({"damage": 40.0, "kind": "takedown"})
	check(ball.stance_punishes == 0 and ball.dummy_hp < hp0, "a TAKEDOWN goes through a riposte")
	ball._cancel_boss_attack()
	ball._boss_cd = 999.0
	var loot: Node3D = ball._loot_nodes.filter(func(n): return n.name == "rapier_blade")[0]
	ball.hero.global_position = loot.global_position + Vector3(0.2, 0, 0)
	ball._process(0.016)
	check(ball._near_mirror >= 0 and ball.context_label() == "SCAVENGE", "standing on the rapier blade near a mirror, the button scavenges (%s)" % ball.context_label())
	ball.queue_free()
	await process_frame
	_restore_profile(prof)


# ---------------------------------------------------------------- M9: realm depth (Dec 16)

func _all_loot() -> Dictionary:
	var out := {}
	for r: Dictionary in Realms.all():
		for f in ["realms/" + str(r.id), str(r.id)]:
			if FileAccess.file_exists("res://data/%s.json" % f):
				for item: Dictionary in GameData.load_json(f).get("loot", []):
					out[str(item.id)] = str(r.id)
	return out


func test_every_loot_has_a_name_and_a_use() -> void:
	var rec := GameData.load_json("recipes")
	var used := {}
	for r: Dictionary in rec.recipes:
		for k in r.cost:
			used[k] = true
	var loot := _all_loot()
	check(loot.size() >= 16, "sixteen or more kinds of loot across the realms (%d)" % loot.size())
	for id in loot:
		check(used.has(id), "%s (from %s) is used by a recipe" % [id, loot[id]])
		check(Realms.loot_name(id) != "" and not Realms.loot_name(id).contains("_"), "%s has a display name" % id)
	for r: Dictionary in rec.recipes:
		check(["upgrade", "trap", "heal"].has(str(r.kind)) and not str(r.what).is_empty(), "%s: a known kind and a line saying what it does" % r.id)
		for k in r.cost:
			check(k == "parts" or loot.has(k), "%s costs something that exists (%s)" % [r.id, k])
		if r.has("makes"):
			check(rec.items.has(str(r.makes)), "%s makes an item with a name" % r.id)
	for realm in ["casino", "quarry", "ballroom", "nursery"]:
		check(rec.recipes.any(func(r): return r.cost.keys().any(func(k): return loot.get(k, "") == realm)), "the workshop has a recipe from %s parts" % realm)


func test_upgrades_and_new_perks_reach_the_rules() -> void:
	var p := LairRules.blank()
	var rec := GameData.load_json("recipes")
	var tro := GameData.load_json("trophies")
	var base := LairRules.perks(p, tro)
	check(int(base.max_hp) == 0 and is_zero_approx(float(base.special_damage)) and int(base.weapon_durability) == 0 and is_zero_approx(float(base.dodge_cooldown)) and int(base.kill_heal) == 0, "a blank profile has no perks")
	p.upgrades = {"rebar_brace": 2, "loaded_knuckles": 1, "crystal_charm": 1, "chisel_edge": 1, "reinforced_grip": 1}
	var up := LairRules.perks(p, tro)
	check(int(up.max_hp) == 2 * int(LairRules.recipe(rec, "rebar_brace").max_hp), "REBAR BRACE adds max HP per level (%d)" % int(up.max_hp))
	check(is_equal_approx(float(up.special_damage), float(LairRules.recipe(rec, "loaded_knuckles").special_damage)), "LOADED KNUCKLES adds special damage")
	check(int(up.heat_per_night) == int(LairRules.recipe(rec, "crystal_charm").heat_per_night), "CRYSTAL CHARM lowers heat faster")
	check(LairRules.durability_bonus(p, rec) == 2, "two durability upgrades stack")
	# Trophies that do something of their own (M9: perks differed only in size).
	var q := LairRules.blank()
	LairRules.add_trophy(q, "rook")
	check(int(LairRules.perks(q, tro).weapon_durability) > 0, "Rook's mask in the offence row: weapons last longer")
	q = LairRules.blank()
	q.wall = ["", "", "", "", "ines", ""]
	q.trophies = ["ines"]
	check(float(LairRules.perks(q, tro).dodge_cooldown) > 0.0, "Ines's rapier in the utility row: DODGE comes back faster")
	q = LairRules.blank()
	q.wall = ["", "", "hollis", "", "", ""]
	q.trophies = ["hollis"]
	check(int(LairRules.perks(q, tro).kill_heal) > 0, "Hollis's rattle in the defence row: a minion kill heals")
	var kinds := {}
	for id in tro.trophies:
		for row in ["offence", "defence", "utility"]:
			for k in tro.trophies[id][row]:
				if k != "what":
					kinds[k] = true
					check(base.has(k), "%s's %s perk '%s' is one the rules know" % [id, row, k])
	check(kinds.size() >= 6, "trophies give at least six different kinds of perk (%d)" % kinds.size())


func test_heal_items_and_traps_are_generic() -> void:
	var p := LairRules.blank()
	var rec := GameData.load_json("recipes")
	var lair := GameData.load_json("lair")
	check(LairRules.best_heal(p, rec).is_empty() and LairRules.trap_item(p, rec) == "", "nothing to use in an empty bag")
	LairRules.add_item(p, "wax_poultice", 1, lair)
	check(str(LairRules.best_heal(p, rec).id) == "wax_poultice" and int(LairRules.best_heal(p, rec).heal) == 30, "a poultice heals 30")
	LairRules.add_item(p, "needle_tonic", 1, lair)
	check(str(LairRules.best_heal(p, rec).id) == "needle_tonic" and int(LairRules.best_heal(p, rec).heal) == int(LairRules.recipe(rec, "needle_tonic").heal), "HEAL uses the strongest thing in the bag")
	LairRules.add_item(p, "sledge_trap", 1, lair)
	check(LairRules.trap_item(p, rec) == "sledge_trap" and LairRules.set_trap(p, 0, "sledge_trap") and p.traps[0] == "sledge_trap", "any crafted trap can be set")
	check(is_equal_approx(LairRules.trap_damage("sledge_trap", rec, lair), float(LairRules.recipe(rec, "sledge_trap").damage)), "a sledge trap hits with its own damage")
	check(is_equal_approx(LairRules.trap_damage("glass_trap", rec, lair), float(lair.raid.trap_damage)), "the glass trap keeps the lair's number")


func test_perks_act_in_the_fight() -> void:
	var prof := _fresh_profile("test_prof_m9_perks")
	var dm: Node = root.get_node("DebugMenu")
	var old_god: bool = dm.god_mode
	dm.god_mode = false
	prof.data.trophies = ["rook", "hollis", "ines"]
	prof.data.wall = ["rook", "", "hollis", "", "ines", ""]
	prof.data.upgrades = {"rebar_brace": 1}
	var arena: Node = Realms.make("quarry")
	root.add_child(arena)
	await process_frame
	var tro := GameData.load_json("trophies")
	var perk := LairRules.perks(prof.data, tro)
	check(arena.max_hp == int(arena.moves.player.hp) + int(perk.max_hp) and int(perk.max_hp) >= int(LairRules.recipe(GameData.load_json("recipes"), "rebar_brace").max_hp), "max HP includes the brace (%d)" % arena.max_hp)
	check(arena.durability_bonus == int(perk.weapon_durability), "weapon durability includes Rook's mask (%d)" % arena.durability_bonus)
	arena.hp = 50
	arena.kill_foe(0)
	check(arena.hp == 50 + int(perk.kill_heal), "a minion kill heals with Hollis's rattle (hp %d)" % arena.hp)
	arena._dodge_cd = 0.0
	arena.dodge()
	check(is_equal_approx(arena._dodge_cd, arena.dodge_cooldown * (1.0 - float(perk.dodge_cooldown))), "DODGE comes back faster with Ines's rapier (%.2f of %.2f)" % [arena._dodge_cd, arena.dodge_cooldown])
	arena.queue_free()
	await process_frame
	dm.god_mode = old_god
	_restore_profile(prof)


func test_bag_grid() -> void:
	var p := LairRules.blank()
	var lair := GameData.load_json("lair")
	var stack := int(lair.inventory.stack)
	check(int(lair.inventory.slots) == 24, "the bag has 24 slots (BUILD_SPEC)")
	check(LairRules.bag_cells(p, stack).is_empty(), "an empty bag has no cells")
	LairRules.add_item(p, "candle", stack + 2, lair)
	LairRules.add_item(p, "rebar", 1, lair)
	var cells := LairRules.bag_cells(p, stack)
	check(cells.size() == 3 and cells.size() == LairRules.slots_used(p, stack), "one cell per stack, and it agrees with the slot count (%d)" % cells.size())
	check(int(cells[0].count) == stack and int(cells[1].count) == 2 and str(cells[2].id) == "rebar", "a kind with more than a stack spills into the next cell")
	# The cold room draws 24 cells across a wide phone, each a full touch target.
	var prof := _fresh_profile("test_prof_bag")
	prof.data.inventory = p.inventory.duplicate()
	var vp := SubViewport.new()
	vp.size = Vector2i(960, 540)
	root.add_child(vp)
	var host := Control.new()
	host.set_anchors_preset(Control.PRESET_FULL_RECT)
	host.size = Vector2(960, 540)
	vp.add_child(host)
	var sh: VBoxContainer = preload("res://scripts/lair_sheets.gd").open(host, "cold_room")
	await process_frame
	await process_frame
	var bag: GridContainer = sh.find_child("Bag", true, false)
	check(bag != null and bag.get_child_count() == 24, "the cold room shows all 24 slots")
	var first: Button = bag.get_child(0)
	check((first.get_node("Count") as Label).text == "x%d" % stack and not first.disabled and (bag.get_child(5) as Button).disabled, "filled slots show a count; empty ones are blank")
	check(first.size.y >= UI.MIN_TOUCH - 0.5 and bag.size.x <= 860.0, "slots are touch-sized and the grid fits a phone's width (%.0f wide)" % bag.size.x)
	first.pressed.emit()
	check((sh.find_child("Picked", true, false) as Label).text == "CANDLE x%d" % (stack + 2), "tapping a slot names what is in it")
	vp.queue_free()
	await process_frame
	# The workshop list scrolls and keeps CLOSE on screen.
	var vp2 := SubViewport.new()
	vp2.size = Vector2i(960, 540)
	root.add_child(vp2)
	var host2 := Control.new()
	host2.size = Vector2(960, 540)
	vp2.add_child(host2)
	var ws: VBoxContainer = preload("res://scripts/lair_sheets.gd").open(host2, "workshop")
	await process_frame
	await process_frame
	var close: Button = ws.find_child("Close", true, false)
	check(ws.find_child("Recipes", true, false) is ScrollContainer and close.text == "CLOSE" and close.get_global_rect().end.y <= 540.0, "the workshop's recipe list scrolls and CLOSE stays on screen (bottom at %.0f)" % close.get_global_rect().end.y)
	check(ws.find_child("Craft_needle_tonic", true, false) != null, "the last recipe is in the list")
	vp2.queue_free()
	await process_frame
	_restore_profile(prof)


func test_scavenge_is_a_hold() -> void:
	var prof := _fresh_profile("test_prof_hold")
	var save: Node = root.get_node("Save")
	save.path = "user://test_hold.json"
	save.write({"where": "quarry"})
	prof.data.voices = ["vesper", "gus"]
	var game: Control = (load("res://scenes/game.tscn") as PackedScene).instantiate()
	root.add_child(game)
	await process_frame
	await process_frame
	var arena: Node = game.arena
	check(game.where == "quarry" and is_equal_approx(float(arena.search_hold), 1.0) and arena.tune_spec().has("search_hold"), "the hold is 1 s and has a TUNE slider")
	var loot: Node3D = arena._loot_nodes[0]
	var id := str(loot.get_meta("loot_id"))
	arena.hero.global_position = loot.global_position
	arena._process(0.016)
	game._refresh_hud()
	check(arena.context_label() == "SCAVENGE" and game.pick_btn.text == "HOLD: SCAVENGE", "the button says to hold (%s)" % game.pick_btn.text)
	game._context_pressed()
	check(not arena.rules.inventory.has(id) and game.searches == 0, "a tap does not scavenge")
	game._search_begin()
	game._search_tick(0.5)
	game._refresh_hud()
	check(game.searching and game.pick_btn.text.begins_with("SEARCHING") and not arena.rules.inventory.has(id), "half a second in, it is still searching (%s)" % game.pick_btn.text)
	game._search_cancel()
	game._search_tick(1.0)
	check(not arena.rules.inventory.has(id), "letting go early finds nothing")
	game._search_begin()
	arena.hp -= 5
	game._search_tick(0.1)
	check(not game.searching, "a hit breaks the search")
	game._search_begin()
	game._search_tick(0.6)
	game._search_tick(0.5)
	check(arena.rules.inventory.has(id) and game.searches == 1 and int(prof.data.inventory.get(id, 0)) == 1, "a full hold scavenges it into the bag")
	game.queue_free()
	await process_frame
	save.clear()
	save.path = "user://run.json"
	_restore_profile(prof)


func test_realm_weapon_tables() -> void:
	var prof := _fresh_profile("test_prof_weapons")
	var weapons := GameData.load_json("weapons")
	for r: Dictionary in _data_realms():
		var cfg: Dictionary = RealmArena.build_config(GameData.load_json("realms/" + str(r.id)))
		var table: Array = cfg.get("weapons", {}).get("table", [])
		check(table.size() >= 2 and cfg.weapons.spots.size() >= 2, "%s has a table of two or more weapons and places for them" % r.id)
		for wid in table:
			check(weapons.has(str(wid)) and int(weapons[str(wid)].durability) >= 3, "%s: weapon '%s' exists with BUILD_SPEC durability" % [r.id, wid])
	var arena: Node = Realms.make("quarry")
	root.add_child(arena)
	await process_frame
	var first := str(arena.rules.config.weapons.table[0])
	check(arena._pickup != null and str(arena._pickup.get_meta("weapon")) == first, "the Quarry's own weapon lies in the room, not the pipe (%s)" % str(arena._pickup.get_meta("weapon")))
	check(not arena.blocked(arena._pickup.position, 0.2), "it is not inside a prop")
	arena.hero.global_position = arena._pickup.global_position
	arena._process(0.016)
	check(arena.context_label() == "PICK UP", "standing on it offers PICK UP")
	arena.context_action()
	arena.push_tune()
	check(arena.combat.weapon == first and arena.combat.durability == int(weapons[first].durability), "picking it up arms the hero with its own durability (%d)" % arena.combat.durability)
	var spec: Dictionary = {}
	for n in arena.get_children():
		if n.get_script() == preload("res://scripts/realm_tuning.gd"):
			spec = n.tune_spec()
	check(spec.has("quarry_weapon_stats_%s_durability" % first) and spec.has("quarry_weapon_stats_%s_damage_bonus" % first), "the realm's weapons have TUNE sliders")
	arena.combat.weapon = ""
	arena._break_weapon()
	var second := str(arena.rules.config.weapons.table[1])
	check(arena._held == null and arena._pickup != null and str(arena._pickup.get_meta("weapon")) == second, "when it breaks, the next weapon on the table appears (%s)" % second)
	check(arena._pickup.position.distance_to(GameData.vec3(arena.rules.config.weapons.spots[0])) > 1.0, "somewhere else in the room")
	arena.queue_free()
	await process_frame
	_restore_profile(prof)


func test_quarry_has_two_enemy_types() -> void:
	var cfg: Dictionary = RealmArena.build_config(GameData.load_json("realms/quarry"))
	var kinds := {}
	for foe: Dictionary in cfg.foes:
		kinds[str(foe.kind)] = true
	check(kinds.size() >= 2 and float(cfg.minions.chiseler_chase_speed) > float(cfg.minions.stone_brute_chase_speed) and float(cfg.minions.chiseler_hp) < float(cfg.minions.stone_brute_hp), "the Quarry has a slow hard hitter and a fast frail one")
	for r: Dictionary in _data_realms():
		var c: Dictionary = RealmArena.build_config(GameData.load_json("realms/" + str(r.id)))
		var k := {}
		for foe: Dictionary in c.foes:
			k[str(foe.kind)] = true
		check(k.size() >= 2 or c.minions.has("copy_hp"), "%s has two kinds of enemy" % r.id)


func test_mirror_copies() -> void:
	var prof := _fresh_profile("test_prof_copies")
	var arena: Node = Realms.make("ballroom")
	root.add_child(arena)
	await process_frame
	var mirror: Dictionary = arena._hazard("mirror")
	var start: int = arena._foes.size()
	arena._tick_copies(float(mirror.copy_every) + 1.0, mirror)
	check(arena._foes.size() == start, "no copy before the fight")
	arena.encounter_started = true
	arena.rules.engaged = true
	arena._boss_cd = 999.0
	arena._tick_copies(0.01, mirror)
	arena._tick_copies(float(mirror.copy_every), mirror)
	check(arena._foes.size() == start + 1 and arena._foes[-1].kind == "Copy" and int(arena._foes[-1].mirror) == 0, "a copy of the hero steps out of the first mirror")
	check(is_equal_approx(arena._foes[-1].max_hp, float(mirror.copy_hp)) and arena._foes[-1].actor.global_position.distance_to(arena._mirrors[0].at) < 1.5, "with its own HP, next to its mirror")
	arena._tick_copies(float(mirror.copy_every), mirror)
	arena._tick_copies(float(mirror.copy_every), mirror)
	var copies: int = arena._foes.filter(func(f): return f.kind == "Copy" and not f.dead).size()
	check(copies == int(mirror.max_copies), "never more than max_copies alive (%d)" % copies)
	arena._foe_ai(0.016)
	check(arena._foes.filter(func(f): return f.kind == "Copy").all(func(f): return f.aggro), "copies fight at once")
	var from0: Array = arena._foes.filter(func(f): return f.kind == "Copy" and int(f.mirror) == 0)
	arena.hp = arena.max_hp
	arena.shatter_mirror(0)
	check(from0.size() >= 1 and arena._foes.filter(func(f): return f.kind == "Copy" and int(f.mirror) == 0).all(func(f): return f.dead), "shattering a mirror kills the copies that came out of it")
	check(arena._foes.filter(func(f): return f.kind == "Copy" and int(f.mirror) == 1 and not f.dead).size() >= 1, "and not the other mirror's")
	arena.shatter_mirror(1)
	var n: int = arena._foes.size()
	arena._tick_copies(float(mirror.copy_every) + 0.1, mirror)
	check(arena._foes.size() == n, "with every mirror broken, no more copies come")
	arena.queue_free()
	await process_frame
	_restore_profile(prof)


## An iPhone held upright (rotation lock, Messenger's browser) never turns the page, so the web build turns
## the game itself. The preset's head include must carry web/portrait_rotate.js unchanged.
func test_web_build_turns_sideways_when_upright() -> void:
	var cfg := ConfigFile.new()
	check(cfg.load("res://export_presets.cfg") == OK, "export presets load")
	var head: String = cfg.get_value("preset.1.options", "html/head_include", "")
	var js := FileAccess.get_file_as_string("res://web/portrait_rotate.js")
	check(js.length() > 500, "the rotate script exists")
	check(head.contains(js), "the Web preset's head include is web/portrait_rotate.js, unchanged")
	check(cfg.get_value("preset.1.options", "html/canvas_resize_policy", -1) == 2, "canvas follows the window (the script swaps its size)")


## Widescreen (Duff, Dec 22 2026: "unless specified our games will be made widescreen as a standard", then
## "The Devil You Owe"). Every screen in tests/wide_screens.gd fits a wide phone: each button is
## thumb-sized, on screen or whole after scrolling to it, and no two overlap. Checked at 16:9 and at
## 19.5:9 (Duff's phone, iPhone 11), with normal and with the biggest text, for both hands.
func test_wide_screens_fit() -> void:
	const Screens = preload("res://tests/wide_screens.gd")
	var s: Node = root.get_node("Settings")
	# Nothing here is timed, so don't wait out a 60 fps cap between screens: this test alone took half of CI's
	# two minutes for all of them.
	var fps := Engine.max_fps
	Engine.max_fps = 0
	var save: Node = root.get_node("Save")
	save.path = "user://test_wide.json"
	var prof := _fresh_profile("test_wide_profile")
	var screens := Screens.all()
	# 16:9 is the tightest, so it gets both hands at the biggest text; Duff's shape gets the everyday look.
	var mixes := [[Vector2i(960, 540), 1, false], [Vector2i(960, 540), 3, false], [Vector2i(960, 540), 3, true],
		[Vector2i(1170, 540), 1, true]]
	for m: Array in mixes:
		s.values["text_size"] = m[1]
		s.values["left_handed"] = m[2]
		for name: String in screens:
			save.clear()
			prof.reset()
			Screens.rich_profile()
			var v := SubViewport.new()
			v.size = m[0]
			root.add_child(v)
			screens[name].call(v)
			await process_frame
			await process_frame
			Screens.settle(v, name)
			for i in 3:
				await process_frame
			await _check_fits(v, "%s at %dx%d, text %d%s" % [name, m[0].x, m[0].y, m[1], ", left-handed" if m[2] else ""])
			v.free()
	Engine.max_fps = fps
	save.clear()
	save.path = "user://run.json"
	s.reset_for_tests()
	_restore_profile(prof)
	root.get_node("Subs").clear()


func _check_fits(v: SubViewport, where: String) -> void:
	var screen := Rect2(Vector2.ZERO, v.size)
	var sheets := v.find_children("*", "Control", true, false).filter(func(c): return c.is_in_group("sheet"))
	var top: Node = sheets[-1] if sheets.size() > 0 else v      # a sheet covers what's under it
	var seen: Array = []
	for b: Button in top.find_children("*", "Button", true, false):
		if not b.is_visible_in_tree():
			continue
		check(b.size.y >= UI.MIN_TOUCH, "%s: %s is thumb-sized (%d tall)" % [where, b.text, b.size.y])
		# Reachable: scroll every list that holds it, inside out, then it's whole and on screen.
		var lists: Array = []
		var p := b.get_parent()
		while p != null and p != v:
			if p is ScrollContainer:
				lists.append(p)
			p = p.get_parent()
		for l: ScrollContainer in lists:
			l.ensure_control_visible(b)
			await process_frame                # a list inside a list: the inner one settles first
		var r := b.get_global_rect()
		check(screen.encloses(r), "%s: %s can be brought on screen %s" % [where, b.text, r])
		for l: ScrollContainer in lists:
			check(screen.encloses(l.get_global_rect()), "%s: the list holding %s is on screen %s" % [where, b.text, l.get_global_rect()])
			check(l.get_global_rect().grow(1).encloses(r), "%s: %s isn't cut off by its list %s" % [where, b.text, r])
		# Overlaps, measured where scrolling can't fool it: against the innermost list's own content.
		var home: Vector2 = (lists[0] as Control).get_child(0).global_position if lists.size() > 0 else Vector2.ZERO
		var at := Rect2(r.position - home, r.size)
		for o: Array in seen:
			if o[2] == (lists[0] if lists.size() > 0 else null):
				check(not at.grow(-1).intersects(o[1]), "%s: %s and %s don't overlap" % [where, b.text, o[0]])
		seen.append([b.text, at, lists[0] if lists.size() > 0 else null])
	check(seen.size() > 0, where + " has buttons")


## Each thumb has its own corner: the strike ring and its buttons in one bottom corner, the stick in the
## other, nothing of the pad's within reach of the stick's thumb, and captions, voice lines and explainers
## between the two. Both hands, narrowest and widest phone, normal and biggest text.
func test_each_thumb_has_a_corner() -> void:
	_uncap(true)
	const Screens = preload("res://tests/wide_screens.gd")
	const Voice = preload("res://scripts/voice_box.gd")
	var s: Node = root.get_node("Settings")
	var save: Node = root.get_node("Save")
	save.path = "user://test_thumbs.json"
	var subs: Node = root.get_node("Subs")
	for size: Vector2i in [Vector2i(960, 540), Vector2i(1200, 540)]:
		for text: int in [1, 2, 3]:
			for left: bool in [false, true]:
				s.values["text_size"] = text
				s.values["left_handed"] = left
				var v := SubViewport.new()
				v.size = size
				root.add_child(v)
				var g := Screens.crowded(v)
				await process_frame
				var where := "%d wide, text %d, %s" % [size.x, text, "left-handed" if left else "right-handed"]
				var ring: Vector2 = g.pad.global_position + g.pad.home()
				var stick: Vector2 = g.stick.global_position + g.stick.home()
				check((ring.x < 160.0) == left and (ring.x > size.x - 160.0) == not left and ring.y > 360.0, "%s: STRIKE in its bottom corner %s" % [where, ring])
				check((stick.x > size.x - 160.0) == left and (stick.x < 160.0) == not left and stick.y > 360.0, "%s: the stick in the other %s" % [where, stick])
				for b: Button in [g.counter_btn, g.dodge_btn, g.pick_btn]:
					var r := b.get_global_rect()
					check(r.get_center().distance_to(ring) < 260.0, "%s: %s in reach of the strike thumb (%.0f)" % [where, b.name, r.get_center().distance_to(ring)])
					check(not r.grow(8).has_point(ring) and _circle_clear(r, ring, 70.0), "%s: %s off the ring" % [where, b.name])
				for b: Button in [g.sneak_btn, g.sight_btn]:
					check(b.get_global_rect().get_center().distance_to(stick) < 260.0, "%s: %s in reach of the stick thumb" % [where, b.name])
					check(_circle_clear(b.get_global_rect(), stick, 60.0), "%s: %s off the stick" % [where, b.name])
				# What talks to you stays off what you press.
				var box := Voice.make("vesper", "Kneel, little ledger. Let the congregation see what the Devil keeps on his payroll.")
				g.add_child(box)
				subs.say("[Vesper prepares the laying of hands]")
				subs._process(1.0)
				await process_frame
				await process_frame
				for b: Button in g.find_children("*", "Button", true, false):
					if b.is_visible_in_tree():
						check(not b.get_global_rect().intersects(box.get_global_rect()), "%s: the voice line isn't over %s" % [where, b.name])
				# Captions live on the real screen (a CanvasLayer), so compare the room they were given.
				var room := Vector2(subs._bg.offset_left, size.x + subs._bg.offset_right)
				check(room.y - room.x >= 330.0 and (room.x > g.dodge_btn.get_global_rect().end.x if left else room.y < g.dodge_btn.get_global_rect().position.x), "%s: captions fit between the thumbs %s" % [where, room])
				v.free()
				subs.clear()
	save.clear()
	save.path = "user://run.json"
	s.reset_for_tests()
	subs._middle()
	_uncap(false)


## Vig's play of build 142, still upright: TAP SNEAK TO CROUCH ran through the fight's buttons. On the wide
## screen every prompt keeps off every button, both thumbs' rings, HP and the combo: each hand, every text
## size, 16:9 to 20:9 and a 4:3 tablet.
func test_prompts_keep_off_the_buttons() -> void:
	_uncap(true)
	const Screens = preload("res://tests/wide_screens.gd")
	const Coach = preload("res://scripts/coach.gd")
	const Hunt = preload("res://scripts/first_hunt.gd")
	Coach.forget_all()
	var s: Node = root.get_node("Settings")
	var save: Node = root.get_node("Save")
	save.path = "user://test_prompt_room.json"
	for size: Vector2i in [Vector2i(960, 540), Vector2i(1170, 540), Vector2i(1200, 540), Vector2i(960, 720)]:
		for text in s.TEXT_SCALES.size():
			for left: bool in [false, true]:
				s.values["text_size"] = text
				s.values["left_handed"] = left
				var v := SubViewport.new()
				v.size = size
				root.add_child(v)
				var g := Screens.crowded(v)
				g.tutor.set_process(false)
				UI.set_fitted(g.pick_btn, "TAKEDOWN")
				g._fit_weapon()
				for c in g.get_children():
					if c is Coach:
						c.free()
				await process_frame
				await process_frame
				var words := {"lair_map": "MAP ROOM: NEXT HUNT"}
				for st: Array in Hunt.STEPS:
					words[st[0]] = str(st[1]).replace("{stick}", "RIGHT" if left else "LEFT").replace("{pad}", "LEFT" if left else "RIGHT")
				for id: String in words:
					var c := Coach.teach(g, id, words[id], func(): return false)
					var r: Rect2 = g._ink(c)
					var where := "%s at %dx%d, text %d, %s" % [words[id], size.x, size.y, text, "left-handed" if left else "right-handed"]
					check(Rect2(Vector2.ZERO, size).encloses(r), "%s: on screen %s" % [where, r])
					var buttons := 0
					for b: Button in g.find_children("*", "Button", true, false):
						if b.is_visible_in_tree():
							buttons += 1
							check(not r.intersects(b.get_global_rect()), "%s: off %s" % [where, b.text.get_slice("\n", 0)])
					check(buttons == 7, "%s: checked against every button (%d)" % [where, buttons])
					check(_circle_clear(r, g.pad.global_position + g.pad.home(), 70.0) and _circle_clear(r, g.stick.global_position + g.stick.home(), 60.0), "%s: off STRIKE and the stick" % where)
					for l: Label in [g.hud, g.profile_label, g.combo_label, g.weapon_label]:
						check(not r.grow(-4.0).intersects(g._ink(l).grow(-4.0)), "%s: off %s" % [where, l.name])
					c.free()
				v.free()
	Coach.forget_all()
	save.clear()
	save.path = "user://run.json"
	s.reset_for_tests()
	_uncap(false)


## Vig's review of build 133: with a keyboard or a pad the controls list came up over SNEAK and SIGHT. It
## keeps off every button, the ring, a voice line and the captions; both hands, normal and biggest text,
## narrowest and widest phone; and a finger on the glass puts it away.
func test_controls_list_keeps_off_everything() -> void:
	_uncap(true)
	const Screens = preload("res://tests/wide_screens.gd")
	var s: Node = root.get_node("Settings")
	var save: Node = root.get_node("Save")
	save.path = "user://test_legend.json"
	var subs: Node = root.get_node("Subs")
	for size: Vector2i in [Vector2i(960, 540), Vector2i(1200, 540)]:
		for text: int in [1, 3]:
			for left: bool in [false, true]:
				s.values["text_size"] = text
				s.values["left_handed"] = left
				var v := SubViewport.new()
				v.size = size
				root.add_child(v)
				var g := Screens.crowded(v)
				var legend: PanelContainer = g.get_node("Legend")
				check(not legend.visible, "no controls list while thumbs play")
				Screens.press_key(g, left)              # keyboard one way round, gamepad the other
				var box: Control = preload("res://scripts/voice_box.gd").make("vesper", "Kneel, little ledger. Let the congregation see what the Devil keeps on his payroll.")
				g.add_child(box)
				for i in 3:
					await process_frame
				g._fit_captions()
				var where := "%d wide, text %d, %s" % [size.x, text, "left-handed, pad" if left else "right-handed, keyboard"]
				var r := legend.get_global_rect()
				check(legend.visible and Rect2(Vector2.ZERO, size).encloses(r), "%s: the list is up and on screen %s" % [where, r])
				for b: Button in g.find_children("*", "Button", true, false):
					if b.is_visible_in_tree():
						check(not r.intersects(b.get_global_rect()), "%s: the list is off %s" % [where, b.name])
				check(not r.intersects(box.get_global_rect()), "%s: the list is off a voice line %s %s" % [where, r, box.get_global_rect()])
				check(_circle_clear(r, g.pad.global_position + g.pad.home(), 70.0), "%s: the list is off the ring" % where)
				var room := Vector2(subs._bg.offset_left, size.x + subs._bg.offset_right)
				check(room.y - room.x > 220.0 and (r.position.x >= room.y if left else r.end.x <= room.x), "%s: captions start past the list %s" % [where, room])
				check(g.stick.quiet, "%s: the stick's idle hint is under nothing" % where)
				var touch := InputEventScreenTouch.new()
				touch.pressed = true
				legend._input(touch)
				g._fit_captions()
				check(not legend.visible and not g.stick.quiet, "%s: a finger puts the list away" % where)
				v.free()
				subs.clear()
	save.clear()
	save.path = "user://run.json"
	s.reset_for_tests()
	subs._middle()
	_uncap(false)


## Vig's play of build 133: TAP SNEAK TO CROUCH stayed up through both of Vesper's phases and after his
## death, with no SNEAK button on screen. A prompt goes when what it asks for goes.
func test_prompts_go_when_the_button_goes() -> void:
	const Coach = preload("res://scripts/coach.gd")
	Coach.forget_all()
	var save: Node = root.get_node("Save")
	save.path = "user://test_prompts.json"
	save.clear()
	var g: Control = load("res://scenes/game.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.set_process(false)
	var t: Node = g.tutor
	t._learn("hunt_move")
	for c in g.get_children():
		if c is Coach:
			c.free()
	t._process(0.0)
	check(t.current_id() == "hunt_sneak_btn", "the sneak prompt is up while you can sneak (%s)" % t.current_id())
	# A minion on you: not the moment for a sneaking lesson. It steps aside for the fight's prompts, unlearned.
	# The minion's own AI makes up its mind here: the test only moves people. In play a minion you outran keeps
	# its grudge (Vig's review of 3970c71), which a hand-set flag had hidden.
	var hero: Node3D = g.arena.hero
	var home := hero.global_position
	for i in g.arena._foes.size():
		g.arena._foes[i].actor.global_position = home + Vector3(3.0 * i, 0, -20)
	g.arena._foes[0].actor.global_position = home + Vector3(0, 0, -2)
	g.arena._foe_ai(0.016)
	check(g.arena._foes[0].aggro == true and not g.arena.encounter_started, "it turns on you by itself, Vesper unaware")
	t._process(0.0)
	t._process(0.0)
	check(t.current_id() == "hunt_light", "a minion hunting you: the strike prompt, not the sneak one (%s)" % t.current_id())
	# Vig's review of 51c5d26: the strike prompt outlived its target, and SNEAK never came back.
	hero.global_position = home + Vector3(0, 0, 5)
	g.arena._foe_ai(0.016)
	check(g.arena._foes[0].aggro == true and g.arena._foes[0].actor.move_input == Vector2.ZERO, "outrun: it stops, still angry")
	t._process(0.0)
	t._process(0.0)
	check(t.current_id() == "hunt_sneak_btn" and not t._learned.has("hunt_light"), "outrun: SNEAK is back, STRIKE isn't learned (%s)" % t.current_id())
	hero.global_position = home + Vector3(0, 0, 2.7)
	g.arena._foe_ai(0.016)
	check(g.arena._foes[0].actor.move_input != Vector2.ZERO, "back in its reach: it comes for you")
	t._process(0.0)
	check(t.current_id() != "hunt_sneak_btn", "and SNEAK steps aside again (%s)" % t.current_id())
	hero.global_position = home
	t._process(0.0)
	t._process(0.0)
	check(t.current_id() == "hunt_light", "it's back on you: STRIKE again (%s)" % t.current_id())
	hero.global_position = home + Vector3(0, 0, 3)
	t._process(0.0)
	check(t.current_id() == "hunt_light", "a step out of reach doesn't blink it (%s)" % t.current_id())
	for foe in g.arena._foes:
		foe.dead = true
	t._process(0.0)
	t._process(0.0)
	check(t.current_id() == "hunt_sneak_btn", "minions down, Vesper unaware: the sneak prompt is back (%s)" % t.current_id())
	g.arena.encounter_started = true
	t._process(0.0)
	await process_frame
	check(not g.has_node("Coach_hunt_sneak_btn"), "spotted: the sneak prompt goes")
	t._process(0.0)
	check(t.current_id() == "hunt_light" and t._current.visible, "and the fight's own prompt takes over (%s)" % t.current_id())
	g.arena.rules.boss_defeated = true
	t._process(0.0)
	check(not t._current.visible, "Vesper down: no fight prompt over the reward")
	g.queue_free()
	await process_frame
	Coach.forget_all()
	save.clear()
	save.path = "user://run.json"


## Vig's play of build 133: station names ran through the money line and the NEXT HUNT prompt. A name steps
## aside while something on the HUD covers its spot, and comes back when the camera moves on.
func test_place_names_step_aside_for_the_hud() -> void:
	const Screens = preload("res://tests/wide_screens.gd")
	var save: Node = root.get_node("Save")
	save.path = "user://test_names.json"
	var prof := _fresh_profile("test_names_profile")
	for where: String in ["lair", "casino", "price"]:
		var v := SubViewport.new()
		v.size = Vector2i(1170, 540)
		root.add_child(v)
		var g := Screens.game(v, where)
		for i in 3:
			await process_frame
		var cam: Camera3D = g.arena.rig.cam
		var names := get_nodes_in_group("place_name").filter(func(l): return g.is_ancestor_of(l))
		check(names.size() >= 2, "%s has names on things (%d)" % [where, names.size()])
		var l: Label3D = names[0]
		var hud: Rect2 = g._ink(g.profile_label)
		l.global_position = cam.project_position(hud.get_center(), 9.0)
		g._clear_names()
		check(not l.visible, "%s: %s hides behind the money line" % [where, l.text])
		l.global_position = cam.project_position(Vector2(585, 330), 9.0)
		g._clear_names()
		check(l.visible, "%s: %s shows again in the open" % [where, l.text])
		# The frame "3 HITS" comes up it pushes the weapon count down a row, and a name on that row goes with it.
		# GitHub's run of 7d9a183 caught CAGE under a count that had moved after the check.
		g.arena.combat.weapon = "pipe"
		g.arena.combat.durability = 8
		_combo(g, 3)
		await process_frame
		await process_frame
		var low: Rect2 = g._ink(g.weapon_label)
		_combo(g, 0)
		await process_frame
		await process_frame
		check(g._ink(g.weapon_label).position.y < low.position.y - 10.0, "%s: the count sits a row higher without a combo" % where)
		l.top_level = true
		l.global_position = cam.project_position(low.end - Vector2(low.size.x / 2.0, 2.0), 9.0)
		await process_frame
		check(l.visible, "%s: %s shows below the count" % [where, l.text])
		_combo(g, 3)
		await process_frame
		check(not l.visible or not _drawn(cam, l).intersects(g._ink(g.weapon_label)), "%s: %s is off the count on the very frame it moves" % [where, l.text])
		check(not g.arena._warn.is_in_group("place_name"), "%s: a boss's warning never hides" % where)
		v.free()
	save.clear()
	save.path = "user://run.json"
	_restore_profile(prof)
	root.get_node("Subs").clear()


func _combo(g: Control, hits: int) -> void:
	g.arena.combat.combo = hits
	g.arena.combat._combo_t = 9.0


## Vig's play of build 134: at huge text CAGE ran over NEXT HUNT and TROPHIES slid under the Trophy Wall
## button. The names were checked before the camera and the buttons had moved, so each was a frame late.
## This walks past every station and looks at each frame as it's drawn, in both hands.
func test_no_name_under_a_button_on_any_frame() -> void:
	const Screens = preload("res://tests/wide_screens.gd")
	var s: Node = root.get_node("Settings")
	var save: Node = root.get_node("Save")
	save.path = "user://test_walk.json"
	var prof := _fresh_profile("test_walk_profile")
	for left: bool in [true, false]:
		s.reset_for_tests()
		s.set_value("left_handed", not left)
		var v := SubViewport.new()
		v.size = Vector2i(1170, 540)
		root.add_child(v)
		var g := Screens.game(v, "lair")
		await process_frame
		# Picked in SETTINGS mid-game, as a player does: the HUD is rebuilt under the running game, and the new
		# one has to be the one that's watched (Vig's play of build 139: only the hand picked second failed).
		s.set_value("text_size", 3)
		s.set_value("left_handed", left)
		await process_frame
		for part: String in ["Readout", "Tally", "Legend"]:
			check(g.has_node(part) and not g.get_node(part).is_queued_for_deletion(), "the rebuilt HUD's %s keeps its name" % part)
		var cam: Camera3D = g.arena.rig.cam
		g.arena.combat.weapon = "pipe"             # its count is on the HUD too: MAP ROOM ran through PIPE 8/8
		g.arena.combat.durability = 8
		var hits := {}
		var shown := {}
		var stops: Array = g.arena.cfg.layout.stations.values().map(func(st): return GameData.vec3(st))
		for stop: Vector3 in stops:
			g.arena.hero.global_position = Vector3(stop.x, 0.0, stop.z).lerp(Vector3.ZERO, 0.15)
			for i in 14:
				if i == 12:
					for k in 30:
						g.arena.rig._process(0.1)      # and where the camera comes to rest, however fast this machine is
				await process_frame          # emitted before anything moves: what's here is what was drawn
				var rects := {}
				var arrow: Node3D = g.arena.next_marker.get_child(1)
				if arrow.is_visible_in_tree() and Rect2(cam.unproject_position(arrow.global_position), Vector2.ONE).intersects(g._ink(g.profile_label)):
					hits["the arrow on the money line"] = true
				for l: Label3D in get_nodes_in_group("place_name").filter(func(n): return g.is_ancestor_of(n) and n.visible):
					if not cam.is_position_behind(l.global_position):
						rects[l.text] = _drawn(cam, l)
						shown[l.text] = true
				check(g.weapon_label.is_visible_in_tree() or i == 0, "the pipe's count is up")
				for a: String in rects:
					for l: Label in [g.hud, g.profile_label]:
						if rects[a].intersects(g._ink(l).grow(-4.0)):
							hits["%s through %s" % [a, l.name]] = true
					if g.weapon_label.is_visible_in_tree() and rects[a].intersects(g._ink(g.weapon_label)):
						hits["%s through the weapon count" % a] = true
					for ring: Control in [g.stick, g.pad]:
						if rects[a].grow(-2.0).intersects(Rect2(ring.global_position + ring.home(), Vector2.ZERO).grow(60.0)):
							hits["%s through %s's ring" % [a, ring.name]] = true
					for b: Button in g.get_children().filter(func(c): return c is Button and c.visible):
						if rects[a].intersects(b.get_global_rect()):
							hits["%s under %s" % [a, b.name]] = true
					for b: String in rects:
						if a < b and rects[a].intersects(rects[b]):
							hits["%s over %s" % [a, b]] = true
		var hand := "left-handed" if left else "right-handed"
		check(stops.size() >= 6, "%s: walked to every station (%d)" % [hand, stops.size()])
		check(hits.is_empty(), "%s: no name under a button or another name on any frame %s" % [hand, hits.keys()])
		for must in ["NEXT HUNT", "CAGE", "TROPHIES", "WORKSHOP", "COLD ROOM", "VOICES", "MAP ROOM"]:
			check(shown.has(must), "%s: %s still shows somewhere on the walk" % [hand, must])
		v.free()
	s.reset_for_tests()
	save.clear()
	save.path = "user://run.json"
	_restore_profile(prof)
	root.get_node("Subs").clear()


func _alpha(c: CanvasItem) -> float:
	return c.modulate.a * c.self_modulate.a


func _script(source: String) -> GDScript:
	var gd := GDScript.new()
	gd.source_code = source
	gd.reload()
	return gd


## A name's words on screen, measured here on purpose rather than with game.gd's own sum.
func _drawn(cam: Camera3D, l: Label3D) -> Rect2:
	var font: Font = l.font if l.font != null else ThemeDB.fallback_font
	var wide := font.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.font_size) * l.pixel_size
	var at := cam.unproject_position(l.global_position)
	var px := cam.unproject_position(l.global_position + cam.global_basis.x).distance_to(at)
	return Rect2(at - wide * px / 2.0 + Vector2(l.offset.x * l.pixel_size * px, 0), wide * px)


## Vig, build 176: a quarry wall and a pillar hid the fight. Every painted piece tall enough to do that opens up in
## front of Cain, the boss and whoever else is standing. The drawn half is OCCLUDER PASS in autoplay.
func test_walls_open_in_front_of_fighters() -> void:
	const Room = preload("res://scripts/painted_room.gd")
	const Paint = preload("res://scripts/paint.gd")
	for id in ["pews", "lair", "casino", "quarry", "ballroom", "nursery", "price"]:
		var room = Room.new()
		root.add_child(room)
		room.build(id, false)
		var shut := []
		for mi in room.get_children():
			if mi is MeshInstance3D and (mi.transform * mi.get_aabb()).end.y > Room.TALL and mi.material_override.shader != Paint.WALL:
				shut.append(mi.name)
		check(shut.is_empty() and room.tall.size() > 3, "%s: %d tall pieces open up %s" % [id, room.tall.size(), shut])
		room.free()
	var a = preload("res://scripts/pews_arena.gd").new()
	root.add_child(a)
	await process_frame
	a._process(0.0)
	var people: Array = a.seen_people()
	check(people[0] == a.hero and people.has(a.dummy) and people.size() == a._foes.size() + 2, "Cain, Vesper and both minions are kept in sight (%d)" % people.size())
	var m: ShaderMaterial = a.get_node("PaintedRoom").tall[0].material_override
	var at: Vector4 = m.get_shader_parameter("see")[1]
	check(m.get_shader_parameter("see_n") == people.size() and Vector2(at.x, at.z).distance_to(Vector2(a.dummy.global_position.x, a.dummy.global_position.z)) < 0.01, "the walls know where Vesper is")
	a._foes[0].dead = true
	check(a.seen_people().size() == people.size() - 1, "the dead don't open walls")
	a.free()


## Vig, build 182: while Rook charged, BATTERING RAM ran through a red bar and under COUNTER. His warning is swept over
## the whole screen, both hands, with his bar under it and a minion's beside it: every letter stays in the clear.
func test_a_warning_is_never_covered() -> void:
	var save: Node = root.get_node("Save")
	save.path = "user://test_warning.json"
	var settings: Node = root.get_node("Settings")
	var hand: bool = settings.get_value("left_handed")
	for left in [false, true]:
		settings.values["left_handed"] = left
		save.clear()
		save.write({"where": "quarry", "level": 1, "score": 0, "hp": 100})
		var g: Control = load("res://scenes/game.tscn").instantiate()
		var glass := SubViewport.new()          # his 422x195 screen's own shape; the test window is a square
		glass.size = Vector2i(1168, 540)
		root.add_child(glass)
		glass.add_child(g)
		await process_frame
		g.set_process(false)
		g.arena.process_mode = Node.PROCESS_MODE_DISABLED
		for s in g.get_children():
			if s.is_in_group("sheet"):
				s.free()
		check(g.where == "quarry", "Rook's own arena")
		var cam: Camera3D = g.arena.rig.cam
		var warn: Label3D = g.arena._warn
		var boss: Node3D = g.arena.dummy
		var view: Vector2 = g.get_viewport().get_visible_rect().size
		check(view == Vector2(1168, 540), "a wide phone (%s)" % view)
		for b: Button in [g.counter_btn, g.dodge_btn]:
			b.visible = true
		warn.text = "!\nBATTERING RAM"
		warn.font_size = 62
		warn.visible = true
		for i in g.arena._foes.size():
			g.arena._foes[i].actor.global_position = Vector3(0, 0, 60)
		var brute: Node3D = g.arena._foes[0].actor
		var subs: Node = root.get_node("Subs")
		subs.cue("[Rook prepares battering ram]")
		subs._left = 0.0
		subs._process(0.0)
		var caption := Rect2(300, 480, 580, 44)          # a caption up all the while, where a wide phone has it
		subs._bg.global_position = caption.position
		subs._bg.size = caption.size
		check(subs.showing() != "", "a caption is up")
		var covered := 0
		var moved := 0
		var far := 0.0
		var worst := ""
		for spot in 2 * 273:
			var ix := spot % 21
			var iy := (spot / 21) % 13
			var want := Vector2(view.x * (ix + 0.5) / 21.0, view.y * (iy + 0.5) / 13.0)
			# Once at the camera's usual distance, once right under it, where his letters are at their biggest.
			boss.global_position = cam.project_position(want, 11.0 if spot < 273 else 4.0) - Vector3(0, warn.position.y, 0)
			brute.global_position = boss.global_position + cam.global_basis.x * 1.2
			g._clear_names()
			var r: Rect2 = g._name_rect(cam, warn)
			var slid: Vector2 = Vector2(warn.offset.x, -warn.offset.y) * g._name_scale(cam, warn)
			r.position += slid
			moved += 1 if slid.length() > 1.0 else 0
			far = maxf(far, slid.length())
			var under: Array = []
			for c in g.get_children():
				if c is Button and c.visible and c.get_global_rect().intersects(r):
					under.append(c.name)
			for l: Label in [g.hud, g.profile_label]:
				if g._ink(l).intersects(r):
					under.append(l.name)
			for bar: Node3D in [g.arena._boss_bar, g.arena._foes[0].bar]:
				var at := cam.unproject_position(bar.global_position)
				var end := cam.unproject_position(bar.global_position + cam.global_basis.x * float(bar.get_meta("width")) * 0.5)
				if r.intersects(Rect2(at, Vector2.ZERO).grow_individual(end.x - at.x, 2.0, end.x - at.x, 2.0)):
					under.append("a red bar")
			if r.intersects(subs._bg.get_global_rect()):
				under.append("the caption")
			if r.position.x < 0.0 or r.position.y < 0.0 or r.end.x > view.x or r.end.y > view.y:
				under.append("the edge")
			if not under.is_empty():
				covered += 1
				worst = "%s at %s" % [under, want.round()]
		check(covered == 0, "%d of 546 warnings covered, left-handed %s (%s)" % [covered, left, worst])
		# Off the screen on every side: his warning waits at the edge nearest him, and a minion's "!" stays with the minion.
		for out: Vector2 in [Vector2(-300, 270), Vector2(1470, 270), Vector2(584, -200), Vector2(584, 700)]:
			boss.global_position = cam.project_position(out, 11.0) - Vector3(0, warn.position.y, 0)
			g._clear_names()
			var at_edge: Rect2 = g._name_rect(cam, warn)
			at_edge.position += Vector2(warn.offset.x, -warn.offset.y) * g._name_scale(cam, warn)
			var under: bool = g.get_children().any(func(c): return c is Button and c.visible and c.get_global_rect().intersects(at_edge))
			check(Rect2(Vector2.ZERO, view).encloses(at_edge) and not under, "off the screen at %s, he warns from the edge (%s)" % [out, at_edge])
			check(warn.extra_cull_margin >= 20.0, "and the engine still draws it")
			check(at_edge.size.y >= 80.0 and at_edge.size.y <= 132.0, "at a size a phone can read (%.0f)" % at_edge.size.y)
		var small: Label3D = g.arena._foes[0].warn
		small.visible = true
		brute.global_position = cam.project_position(Vector2(-300, 270), 11.0)
		g._clear_names()
		check(small.offset == Vector2.ZERO, "a minion off the screen puts nothing on it")
		small.visible = false
		check(moved > 0, "some had to slide (%d of 546, %.0f at most)" % [moved, far])
		check(warn.render_priority > 1 and g.arena._foes[0].warn.render_priority > 1, "the letters print over a red bar")
		print("  warnings: %d of 546 slid, %.0f units at most" % [moved, far])
		glass.free()
		await process_frame
	settings.values["left_handed"] = hand
	save.clear()
	save.path = "user://run.json"


## Vig, build 176: Vesper's line lay over the fight by the far wall. A line in a box steps down to the strip between
## the buttons while a fighter stands under it, both hands, and never lands on a button.
## Paint moves nothing the rules measure from (Codex, 9ab12b5): a pickup is offered from exactly as far as when it
## was a box, and beside a mirror the nearer of the two still gets the button.
func test_paint_keeps_the_reach() -> void:
	const Wide = preload("res://tests/wide_screens.gd")
	var save: Node = root.get_node("Save")
	save.path = "user://test_reach.json"
	for row: Array in [["casino", 0.10], ["quarry", 0.01], ["ballroom", 0.01], ["nursery", 0.01]]:
		save.clear()
		var host := Control.new()
		root.add_child(host)
		var g: Control = Wide.game(host, row[0])
		var a: Node = g.arena
		await process_frame
		a.process_mode = Node.PROCESS_MODE_DISABLED
		g.set_process(false)
		var reach: float = a.rules.config.field.interact_radius
		check(a._loot_nodes.size() == a.rules.config.loot.size(), "%s: every pickup lies there" % row[0])
		for prop: Node3D in a._loot_nodes:
			var at: Vector3 = GameData.vec3(a.rules.config.field.loot_at[prop.get_meta("loot_id")])
			var from := at + Vector3(0, row[1], 0)      # the middle of the old box, on main at e72219f
			var name_ := "%s %s" % [row[0], prop.get_meta("loot_id")]
			check(prop.global_position.is_equal_approx(from), "%s is measured from %s (%s)" % [name_, from, prop.global_position])
			var flat_ := sqrt(reach * reach - pow(from.y - 0.01, 2.0))
			for far: Array in [[0.002, false], [-0.002, true]]:
				a.hero.global_position = Vector3(at.x - signf(at.x) * (flat_ + far[0]), 0.01, at.z)
				a._process(0.0)
				check((a._nearest_loot == prop) == far[1], "%s: %s at %.3f m" % [name_, "offered" if far[1] else "out of reach", a.hero.global_position.distance_to(prop.global_position)])
			if row[0] == "ballroom" and prop == a._loot_nodes[0]:
				a._nearest_loot = prop
				a._near_mirror = 0
				a.hero.global_position = from + Vector3(1, 0, 0)
				a._mirror_dist = 0.999
				var nearer: String = a.context_label()
				a._mirror_dist = 1.001
				check(nearer == "SHATTER" and a.context_label() == "SCAVENGE", "the nearer one gets the button")
		host.free()
		await process_frame
	save.clear()
	var lair: Node3D = load("res://scripts/lair_arena.gd").new()
	root.add_child(lair)
	for i in lair._trap_nodes.size():
		check(lair._trap_nodes[i].global_position.is_equal_approx(GameData.vec3(lair.cfg.layout.trap_spots[i]) + Vector3(0, 0.01, 0)), "trap %d fires from where it did" % i)
	lair.free()


## The locked look goes all the way through (Duff, Dec 29 2026: "match art throughout the entire game"): whatever
## you can carry, make or hang up has a picture, whoever speaks has a face, every ending has its own pictures, and
## a slam's mark on the floor still shows exactly the ground it hits.
func test_everything_has_its_paint() -> void:
	const UIx = preload("res://scripts/ui.gd")
	const PaintX = preload("res://scripts/paint.gd")
	const Sheets = preload("res://scripts/lair_sheets.gd")
	var book: Dictionary = GameData.load_json("recipes")
	for id: String in book.items:
		check(UIx.picture("items", id) != null, "%s has a picture" % id)
		check(Sheets.short_name(str(book.items[id].name)).split("\n").size() <= 2, "%s fits its slot on two lines" % id)
	for r: Dictionary in book.recipes:
		check(UIx.picture("items", Sheets._shown(r)) != null, "recipe %s has a picture" % r.id)
	for t: String in GameData.load_json("trophies").trophies:
		check(UIx.picture("items", "trophy_" + t) != null, "trophy %s has a picture" % t)
	for v: String in DirAccess.get_files_at("res://data/voices"):
		if v.ends_with(".json"):
			check(UIx.picture("faces", v.get_basename()) != null, "%s has a face" % v.get_basename())
	var ends: Dictionary = GameData.load_json("endings")
	for e: Dictionary in ends.endings:
		for shot: Dictionary in e.shots:
			for who: String in shot.get("who", {}):
				check(ResourceLoader.exists(str(GameData.load_json("people").people[who].human.mesh)), "ending %s: %s is painted" % [e.id, who])
			for p: Dictionary in shot.get("props", []):
				check(ResourceLoader.exists("res://assets/models/%s.glb" % p.mesh), "ending %s: %s is painted" % [e.id, p.mesh])
	for piece: String in PaintX.MARK_EDGE:
		var mark := PaintX.ground(piece, 2.0, Color.WHITE)
		var half: float = (mark.mesh as QuadMesh).size.x / 2.0
		var img: Image = (mark.material_override as StandardMaterial3D).albedo_texture.get_image()
		if img.is_compressed():
			img.decompress()
		var mid := img.get_width() / 2.0
		for way: Vector2 in [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP, Vector2(1, 1).normalized()]:
			var alpha := func(metres: float) -> float:
				var at := Vector2(mid, mid) + way * metres / half * mid
				return img.get_pixelv(Vector2i(at.clamp(Vector2.ZERO, Vector2.ONE * (img.get_width() - 1)))).a
			check(alpha.call(2.06) < 0.1, "%s: no paint beyond what it hits (%s)" % [piece, way])
			check([1.88, 1.92, 1.95].any(func(d): return alpha.call(d) > 0.4), "%s: painted up to its edge (%s)" % [piece, way])
		mark.free()
	for id: String in UIx.THUMBS:
		check(UIx.THUMBS[id] is Texture2D, "%s stays loaded while the thumb is drawn" % id)


func test_lines_step_off_the_fighters() -> void:
	const Voice = preload("res://scripts/voice_box.gd")
	var save: Node = root.get_node("Save")
	save.path = "user://test_lines.json"
	var settings: Node = root.get_node("Settings")
	var hand: bool = settings.get_value("left_handed")
	for left in [false, true]:
		settings.values["left_handed"] = left
		save.clear()
		var g: Control = load("res://scenes/game.tscn").instantiate()
		root.add_child(g)
		await process_frame
		g.set_process(false)
		g.arena.process_mode = Node.PROCESS_MODE_DISABLED
		for s in g.get_children():
			if s.is_in_group("sheet"):
				s.free()
		var box = Voice.make("vesper", "Bow your head. Then take theirs.")
		g.add_child(box)
		await process_frame
		var cam: Camera3D = g.arena.rig.cam
		g.arena.hero.global_position = cam.project_position(Vector2(480, 460), 9.0)
		g.arena.dummy.global_position = g.arena.hero.global_position
		for f in g.arena._foes:
			f.actor.global_position = Vector3(0, 0, 60)
		g._step_down(cam)
		var over := func() -> bool: return g._fighters(cam).any(func(r: Rect2): return r.intersects(box.get_global_rect()))
		check(box.low == Vector3.ZERO, "nobody under it: the line stays on top")
		var mid: Vector2 = box.get_global_rect().get_center()
		g.arena.dummy.global_position = cam.project_position(mid, 14.0) - Vector3(0, 1.0, 0)
		g.arena.hero.global_position = g.arena.dummy.global_position
		check(over.call(), "a fighter under the line (control)")
		g._step_down(cam)
		await process_frame
		check(box.low != Vector3.ZERO and not over.call(), "it steps down, off the fighters (%s)" % box.get_global_rect())
		for c in g.get_children():
			if c is Button and c.visible:
				check(not c.get_global_rect().intersects(box.get_global_rect()), "clear of %s (left-handed %s)" % [str(c.text).replace("\n", " "), left])
		# A caption that starts under the lowered line lifts it; it never prints over his words.
		var subs: Node = root.get_node("Subs")
		subs.clear()                           # a caption still up from before would make this one wait its turn
		subs.say("Vig yips hello, and then he yips again because nobody answered him the first time.")      # in words: no sound cue cuts it short
		subs._process(0.0)
		subs._left = 60.0
		for frame in 8:                        # the game asks every frame; a wrapped caption takes a few to find its height
			g._step_down(cam)
			await process_frame
		check(subs.showing() != "" and subs._bg.size.y > 60.0, "a tall caption is up (control)")
		var top_of_it: float = root.get_visible_rect().end.y - 16.0 - subs._bg.size.y      # it grows up from the bottom edge
		check(box.get_global_rect().end.y <= top_of_it, "a caption never covers the line (%s above %s)" % [box.get_global_rect(), top_of_it])
		subs.clear()
		# A long warning at the side of the screen slides in whole.
		var warn: Label3D = g.arena._warn
		var stood: Vector3 = g.arena.dummy.global_position
		for side: float in [30.0, 930.0]:
			warn.text = "BATTERING RAM"
			warn.visible = true
			warn.global_position = cam.project_position(Vector2(side, 200), 11.0)
			g._clear_names()
			var where: Rect2 = g._name_rect(cam, warn)
			where.position.x += warn.offset.x * g._name_scale(cam, warn)
			check(where.position.x >= 0.0 and where.end.x <= 960.0, "a warning at %d px is whole (%s)" % [int(side), where])
		check(warn.texture_filter == BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS and ((warn.font as FontVariation).base_font as FontFile).generate_mipmaps, "small letters in the world keep their shape (Vig, build 179)")
		warn.global_position = cam.project_position(g.hud.get_global_rect().get_center(), 11.0)
		check(g._name_rect(cam, warn).intersects(g._ink(g.hud)), "a warning over the HP line (control)")
		g._clear_names()
		var low_down: Rect2 = g._name_rect(cam, warn)
		low_down.position += Vector2(warn.offset.x, -warn.offset.y) * g._name_scale(cam, warn)
		for l: Label in [g.hud, g.profile_label]:
			check(not low_down.intersects(g._ink(l)), "it slides below %s (%s)" % [l.name, low_down])
		warn.visible = false
		warn.position = Vector3(0, 2.4, 0)
		g.arena.dummy.global_position = stood
		# Down there the glass belongs to the thumbs: a press on the line still moves or strikes (Codex, 6f73809).
		g._clear_names()
		for x: float in [box.get_global_rect().position.x + 8.0, box.get_global_rect().end.x - 8.0]:
			var at := Vector2(x, box.get_global_rect().get_center().y)
			var half: Control = g.stick if g.stick.get_global_rect().has_point(at) else g.pad
			for down in [true, false]:
				var e := InputEventMouseButton.new()
				e.button_index = MOUSE_BUTTON_LEFT
				e.pressed = down
				e.position = at
				e.global_position = at
				root.push_input(e, true)
				if down:
					check(half._finger != -1, "a press on the lowered line reaches %s (left-handed %s)" % ["the stick" if half == g.stick else "STRIKE", left])
			check(is_instance_valid(box) and not box.is_queued_for_deletion(), "and the line stays up")
		# The fight moves on, under the line's new place: it goes back up, once it has stood a moment.
		var feet: Vector2 = box.get_global_rect().get_center() + Vector2(0, 30)
		g.arena.hero.global_position = cam.project_position(feet, 9.0)
		g.arena.dummy.global_position = g.arena.hero.global_position
		g._step_down(cam)
		check(box.low != Vector3.ZERO, "it doesn't jump back at once")
		box.moved_ms -= 2000
		g._step_down(cam)
		await process_frame
		check(box.low == Vector3.ZERO and not over.call(), "the fight moved under it: back on top")
		g.free()
	settings.values["left_handed"] = hand
	save.clear()


## Vig's play of build 134: the STUDY line told you to watch unseen after Vesper had seen you, and a boss's
## "!" printed through HOLD FOR HEAVY.
func test_hints_give_way_to_the_fight() -> void:
	const Coach = preload("res://scripts/coach.gd")
	const Explainer = preload("res://scripts/explainer.gd")
	Coach.forget_all()
	Explainer.forget_all()
	var save: Node = root.get_node("Save")
	save.path = "user://test_hints.json"
	save.clear()
	var g: Control = load("res://scenes/game.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.set_process(false)
	g.arena.process_mode = Node.PROCESS_MODE_DISABLED
	g._refresh_hud()
	g.arena.rules.studied = 60.0
	g._refresh_hud()
	check(g.explainer.queue == ["study"], "studying Vesper queues the STUDY line %s" % [g.explainer.queue])
	g.arena.encounter_started = true
	g._refresh_hud()
	g.explainer._process(0.0)
	check(not g.explainer.visible and not Explainer.seen("study"), "seen first: the line never comes, and waits for another hunt")
	g.arena.encounter_started = false
	g.arena.rules.studied = 120.0
	g._refresh_hud()
	g.explainer._process(0.0)
	check(g.explainer.visible, "unseen: the STUDY line shows")
	# One real frame, in the engine's own order: Vesper spots you in the arena's turn, after the HUD's.
	var spot := Node.new()
	spot.set_script(_script("extends Node\nvar a\nfunc _process(_d):\n\ta.encounter_started = true\n"))
	spot.a = g.arena
	spot.process_priority = 500
	g.set_process(true)
	g.add_child(spot)
	await process_frame
	check(g.arena.encounter_started and not g.explainer.visible, "seen while it's up: gone before that frame is drawn")
	spot.free()
	g.set_process(false)
	for c in g.get_children():
		if c is Coach:
			c.free()
	var c := Coach.teach(g, "hunt_heavy", "HOLD FOR HEAVY", func(): return false)
	await process_frame
	var cam: Camera3D = g.arena.rig.cam
	g.arena._warn.top_level = true
	g.arena._warn.visible = true
	g.arena._warn.global_position = cam.project_position(g._ink(c).get_center(), 9.0)
	c._process(0.0)
	g._clear_names()
	check(_alpha(c) == 0.0, "a boss's ! on the prompt: the prompt gives way")
	g.arena._warn.visible = false
	c._process(0.0)
	g._clear_names()
	check(_alpha(c) > 0.0, "the warning's gone: the prompt is back")
	# Vig's play of build 135: DODGE learned, then the !. The prompt's goodbye fade ran after the check.
	c.done_when = func(): return true
	g.set_process(true)
	await process_frame
	await process_frame
	g.arena._warn.visible = true
	for i in 4:
		await process_frame
		if is_instance_valid(c):
			check(_alpha(c) == 0.0, "a learned prompt doesn't fade out through the ! (frame %d, %.2f)" % [i, _alpha(c)])
	g.set_process(false)
	# A minion's own ! counts too.
	g.arena._warn.visible = false
	var other := Coach.teach(g, "hunt_special", "SWIPE FOR SPECIAL", func(): return false)
	await process_frame
	var mark: Label3D = g.arena._foes[0].warn
	mark.top_level = true
	mark.visible = true
	mark.global_position = cam.project_position(g._ink(other).get_center(), 9.0)
	g._clear_names()
	check(_alpha(other) == 0.0, "a minion's ! on the prompt: the prompt gives way")
	# Vig's play of build 146: the ! can meet the words. A line in a box covered it outright: the one-line
	# explainers and a voice both sit on that strip.
	other.free()
	mark.visible = false
	g.explainer.queue.clear()
	g.explainer.queue.append("wear")
	g.explainer._left = 0.0
	g.explainer._process(0.0)
	var voice: Control = preload("res://scripts/voice_box.gd").make("vesper", "Kneel, little ledger.")
	for box: Control in [g.explainer, voice]:
		if box == voice:
			g.add_child(voice)
		await process_frame
		await process_frame
		g._clear_names()
		check(box.is_visible_in_tree() and box.modulate.a == 1.0, "%s: up while nothing warns" % box.name)
		for m: Label3D in [g.arena._warn, mark]:
			m.global_position = cam.project_position(box.get_global_rect().get_center(), 9.0)
			m.visible = true
			g._clear_names()
			# Vig, build 182: Rook's warnings came over the line and hid it after two of its three seconds.
			var r: Rect2 = g._name_rect(cam, m)
			r.position += Vector2(m.offset.x, -m.offset.y) * g._name_scale(cam, m)
			check(box.modulate.a == 1.0 and not r.intersects(box.get_global_rect()), "%s: a ! goes round it, so it stays up (%s)" % [box.name, r])
			var full := Button.new()              # no room anywhere to go round
			full.mouse_filter = Control.MOUSE_FILTER_IGNORE
			full.modulate.a = 0.0
			g.add_child(full)
			full.size = g.size
			g._clear_names()
			check(box.modulate.a == 0.0, "%s: gives way to a ! that has nowhere else to go" % box.name)
			var left: float = box._left
			box._process(0.5)
			check(box._left == left, "%s: its seconds wait too, so the line can still be read" % box.name)
			await _tap(box.get_global_rect().get_center())
			check(is_instance_valid(box) and not box.is_queued_for_deletion(), "a tap where the hidden line is doesn't close it")
			if not is_instance_valid(box):
				return
			m.visible = false
			full.free()
			g._clear_names()
			check(box.modulate.a == 1.0, "%s: back once the ! is gone" % box.name)
	await _tap(voice.get_global_rect().get_center())
	check(not is_instance_valid(voice), "back on screen, a tap closes it as before")
	g.queue_free()
	await process_frame
	save.clear()
	save.path = "user://run.json"
	Explainer.forget_all()
	Coach.forget_all()


## Vig's review of 51c5d26: the symbol font went out without its permission and trademark notices.
func test_font_notices_ship() -> void:
	var text := FileAccess.get_file_as_string("res://assets/fonts/DEJAVU_LICENSE.txt")
	for must in ["Copyright (c) 2003 by Bitstream, Inc.", "a trademark of Bitstream, Inc.", "Permission is hereby granted, free of charge",
			"Copyright (c) 2006 by Tavmjong Bah.", "THE FONT SOFTWARE IS PROVIDED \"AS IS\""]:
		check(text.contains(must), "the font's notices say: %s" % must)
	text = FileAccess.get_file_as_string("res://assets/fonts/GRENZE_LICENSE.txt")
	for must in ["The Grenze Project Authors", "SIL OPEN FONT LICENSE Version 1.1", "PERMISSION & CONDITIONS"]:
		check(text.contains(must), "Grenze's notices say: %s" % must)
	check(preload("res://scripts/settings_sheet.gd").FONT_CREDIT.contains("Grenze"), "the credits name it")
	var presets := ConfigFile.new()
	presets.load("res://export_presets.cfg")
	for sec in ["preset.0", "preset.1"]:
		check("assets/fonts/*.txt" in str(presets.get_value(sec, "include_filter", "")), "%s ships the notices" % presets.get_value(sec, "name"))


## Vig's play of build 133 in a browser: the search dots were empty boxes. A browser lends no fonts, so every
## symbol in the scripts' and data's own text has to be in the game's font or its shipped backup.
func test_every_symbol_has_a_glyph() -> void:
	var own: Font = ThemeDB.fallback_font
	var backup: Font = load("res://assets/fonts/symbols_dejavu.ttf")
	check(own.fallbacks.has(backup), "the symbol font backs up the game's own")
	var missing := {}
	for dir: String in ["res://scripts", "res://data", "res://data/realms", "res://data/voices", "res://branding"]:
		for f in DirAccess.get_files_at(dir):
			if not (f.ends_with(".gd") or f.ends_with(".json")):
				continue
			for line in FileAccess.get_file_as_string(dir.path_join(f)).split("\n"):
				if line.strip_edges().begins_with("#") or line.strip_edges().begins_with("\"_why\""):
					continue
				for i in line.length():
					var c := line.unicode_at(i)
					if c > 126 and not own.has_char(c) and not backup.has_char(c):
						missing[String.chr(c)] = f
	check(missing.is_empty(), "symbols no shipped font can draw: %s" % [missing])


## Where a label's own letters are, not its box.
func _ink(l: Label) -> Rect2:
	var r := l.get_global_rect()
	var w := minf(r.size.x, l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x)
	var x := r.position.x
	if l.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER:
		x += (r.size.x - w) / 2.0
	elif l.horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT:
		x += r.size.x - w
	return Rect2(x, r.position.y, w, r.size.y)


## Duff's lettering (Dec 30 2026): titles, names and warnings are drawn letters, never half drawn and half typed;
## everything small is in Grenze, whose numbers stand level and equally wide, so HP doesn't jump about.
func test_the_lettering() -> void:
	_uncap(true)
	const UIx = preload("res://scripts/ui.gd")
	var s: Node = root.get_node("Settings")
	s.reset_for_tests()
	s.set_value("high_contrast", false)
	var drawn: FontFile = load("res://assets/fonts/owed_pen.ttf")
	var small: Font = load("res://assets/fonts/text_grenze.ttf")
	check(ThemeDB.fallback_font == UIx.small and UIx.small.base_font == small, "small text is Grenze")
	check(UIx.drawn.base_font == drawn, "titles are drawn")
	var words := ["THE DEVIL YOU OWE", "PAUSED", "GAME OVER", "THEY RANSACKED THE COLD ROOM", "UPDATE AVAILABLE", "MAP ROOM: NEXT HUNT", "+30", "10 HITS"]
	for dir: String in ["res://data", "res://data/realms", "res://data/voices"]:
		for f in DirAccess.get_files_at(dir):
			if f.ends_with(".json"):
				_names_in(JSON.parse_string(FileAccess.get_file_as_string(dir.path_join(f))), words)
	check(words.size() > 40, "found the names and moves (%d)" % words.size())
	var typed := {}
	for w: String in words:
		for i in w.length():
			if w[i] != " " and not drawn.has_char(w.unicode_at(i)):
				typed[w[i]] = w
	check(typed.is_empty(), "every letter of a name or a warning is drawn: %s" % [typed])
	var wide := {}
	for d in "0123456789":
		wide[snappedf(small.get_string_size(d, HORIZONTAL_ALIGNMENT_LEFT, -1, 100).x, 0.1)] = d
	check(wide.size() == 1, "numbers are equally wide %s" % [wide])
	for card: Array in load("res://scripts/intro.gd").CARDS:
		words.append(str(card[0]).to_upper().replace("\n", " "))
	for l: Array in GameData.load_json("endings").endings.map(func(e): return e.shots.slice(1).map(func(x): return x.say)).reduce(func(a, b): return a + b):
		words.append(str(l[0]).to_upper())
	# The name of the game: a picture, whole on a 960x540 screen and a wide phone, clear of the menu, at every text size.
	for size: Vector2i in [Vector2i(960, 540), Vector2i(1170, 540)]:
		for text: int in [1, 2, 3]:
			s.values["text_size"] = text
			var v := SubViewport.new()
			v.size = size
			root.add_child(v)
			var t: Control = load("res://scenes/title.tscn").instantiate()
			v.add_child(t)
			for i in 3:
				await process_frame
			var logo: TextureRect = t.get_node_or_null("Logo/Name")
			check(logo != null and logo.texture != null, "the title is drawn")
			if logo != null:
				var r := logo.get_global_rect()
				check(Rect2(Vector2.ZERO, size).encloses(r) and r.size.y >= 190.0 and r.position.y > 225.0, "%s text %d: on screen, below his shoulders %s" % [size, text, r])
				for b: Button in t.find_children("*", "Button", true, false):
					check(not b.get_global_rect().intersects(r), "%s text %d: clear of %s" % [size, text, b.text])
			v.free()
	# The story's lines, whole at every size, clear of SKIP and of the TAP TO GO ON line.
	for size: Vector2i in [Vector2i(960, 540), Vector2i(1170, 540)]:
		for text: int in [1, 2, 3]:
			s.values["text_size"] = text
			for scene: String in ["intro", "ending"]:
				var v := SubViewport.new()
				v.size = size
				root.add_child(v)
				var t: Control = load("res://scenes/%s.tscn" % scene).instantiate()
				v.add_child(t)
				for i in (t.CARDS.size() if scene == "intro" else t.cards().size()):
					t.i = i
					t._show()
					for k in 3:
						await process_frame
					var r: Rect2 = t.get_node("Story").get_global_rect()
					var at := "%s %d, %s text %d %s" % [scene, i + 1, size, text, r]
					check(Rect2(Vector2.ZERO, size).encloses(r), "%s: on screen" % at)
					for l: Label in [t.text, t.sub]:
						check(not _ink(l).intersects(_ink(t.dots)), "%s: clear of TAP TO GO ON: %s, %s" % [at, _ink(l), _ink(t.dots)])
					check(t.text.get_theme_font("font") == UIx.drawn, "%s: lettered like the title" % at)
					var ink := t.text.get_theme_font("font").get_multiline_string_size(t.text.text, HORIZONTAL_ALIGNMENT_CENTER, t.text.size.x, t.text.get_theme_font_size("font_size")) as Vector2
					for b: Button in t.find_children("*", "Button", true, false):
						check(not b.get_global_rect().intersects(Rect2(r.get_center().x - ink.x / 2.0, r.position.y, ink.x, r.size.y)), "%s: clear of %s" % [at, b.text])
				v.free()
	root.get_node("Subs").clear()
	s.reset_for_tests()
	# The icon Duff picked, on the phone and the web page.
	var presets := ConfigFile.new()
	presets.load("res://export_presets.cfg")
	for k in ["main_192x192", "adaptive_foreground_432x432", "adaptive_background_432x432", "adaptive_monochrome_432x432"]:
		var at := str(presets.get_value("preset.0.options", "launcher_icons/" + k, ""))
		check(at.begins_with("res://assets/launcher/") and FileAccess.file_exists(at), "the phone's icon: %s" % k)
	check(str(ProjectSettings.get_setting("application/config/icon")) == "res://assets/launcher/app_icon_192.png", "the web page's icon is the same chip")
	_uncap(false)


## Codex's review of 4ed5a6d1: HIGH CONTRAST left small text in Grenze, and words already standing in the world kept
## their drawn letters. It has to turn every word plain, the ones already up included, and back again.
func test_high_contrast_turns_live_words_plain() -> void:
	const UIx = preload("res://scripts/ui.gd")
	var s: Node = root.get_node("Settings")
	s.reset_for_tests()
	s.set_value("high_contrast", false)
	var plain: Font = root.get_node("Fonts").plain
	check(root.get_node("Fonts").get_index() > s.get_index(), "the saved setting is read before the fonts look at it")
	check(plain != null and plain.resource_path != "res://assets/fonts/text_grenze.ttf", "Godot's own letters are kept")
	var line := UIx.label("HP 100/115 HEAT 14", 40)
	var button := UIx.button("CONTINUE")
	var head := UIx.title("BATTERING RAM", 40)
	var sign := UIx.letter(Label3D.new())
	sign.text = "BATTERING RAM"
	for n: Node in [line, button, head, sign]:
		root.add_child(n)
	line.autowrap_mode = TextServer.AUTOWRAP_OFF
	head.autowrap_mode = TextServer.AUTOWRAP_OFF
	await process_frame
	var width := func() -> Array:
		return [line.get_minimum_size().x, button.get_minimum_size().x, head.get_minimum_size().x, sign.get_aabb().size.x]
	var inside := func(c: Object) -> Font:
		return ((c.font if c is Label3D else c.get_theme_font("font")) as FontVariation).base_font
	var lettered: Array = width.call()
	for turn in 2:                         # there and back, twice: nothing is rebuilt in between
		s.set_value("high_contrast", true)
		await process_frame
		for n: Object in [line, button, head, sign]:
			check(inside.call(n) == plain, "turn %d: %s is plain now" % [turn, n.get_class()])
		var now: Array = width.call()
		for i in 4:
			check(absf(now[i] - lettered[i]) > 0.001, "turn %d: word %d is drawn again in the plain letters %s %s" % [turn, i, lettered, now])
		s.set_value("high_contrast", false)
		await process_frame
		check(inside.call(line) != plain and inside.call(button) != plain and inside.call(head) != plain and inside.call(sign) != plain, "turn %d: and back" % turn)
		check(width.call() == lettered, "turn %d: the same as before" % turn)
	for n: Node in [line, button, head, sign]:
		n.free()
	# Vig, build 210: PAUSED was still up in painted plates after HIGH CONTRAST came on over it.
	var over := Control.new()
	root.add_child(over)
	var sheet: VBoxContainer = UIx.sheet(over)
	var resume := UIx.button("RESUME")
	sheet.add_child(resume)
	check(resume.get_theme_stylebox("normal") is StyleBoxTexture, "painted plates")
	s.set_value("high_contrast", true)
	check(resume.get_theme_stylebox("normal") is StyleBoxFlat, "an open sheet's buttons change at once")
	s.set_value("high_contrast", false)
	check(resume.get_theme_stylebox("normal") is StyleBoxTexture, "and back")
	over.free()
	s.reset_for_tests()


## Where a story card's words stand on the screen.
func _story_words(t: Control) -> Array[Rect2]:
	var words: Array[Rect2] = [t.get_node("Story/Stroke").get_global_rect().grow_individual(-290, 0, -290, 0)]
	for l: Label in [t.text, t.sub]:
		if not l.text.is_empty():
			var wide: float = l.get_theme_font("font").get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_CENTER, l.size.x, l.get_theme_font_size("font_size")).x
			words.append(Rect2(l.get_global_rect().get_center().x - wide / 2.0, l.global_position.y, wide, l.size.y))
	return words


## The four endings, played (Dec 31 2026). In every shot, at every moment: whoever is in it is moving (Duff's
## animation standard), nobody floats, sinks or walks through the desk, the lines stay in the bottom quarter and off every face,
## and each ending leaves its own mark.
func test_ending_scenes() -> void:
	_uncap(true)
	const Marks = preload("res://scripts/ending_marks.gd")
	var s: Node = root.get_node("Settings")
	s.reset_for_tests()
	var covered := {}
	var marks := {}
	for e: Dictionary in GameData.load_json("endings").endings:
		for size: Vector2i in [Vector2i(960, 540), Vector2i(1170, 540)]:
			var v := SubViewport.new()
			v.size = size
			root.add_child(v)
			EndingRules.pending = e.id
			var t: Control = load("res://scenes/ending.tscn").instantiate()
			v.add_child(t)
			t.set_process(false)
			t.stage.set_process(false)
			for n in e.shots.size():
				t.i = n - 1
				t._show()
				var shot: Dictionary = e.shots[n]
				for who: String in shot.who:
					if shot.who[who].has("mark"):
						marks[e.id] = marks.get(e.id, []) + [shot.who[who].mark]
						check(who == "cain" and t.stage.actors[who].skeleton.get_children().any(func(k): return k.is_in_group(Marks.GROUP)), "%s: Cain wears the %s" % [e.id, shot.who[who].mark])
				var rects := {}
				for text: int in [1, 2, 3]:
					s.values["text_size"] = text
					t._show()
					UI.low_story([t.text, t.sub] as Array[Label])
					await process_frame
					await process_frame
					rects[text] = _story_words(t)
					check(rects[text].all(func(w): return w.position.y >= size.y * 0.72 and w.end.y <= size.y), "%s shot %d, text %d: the words stay along the bottom" % [e.id, n + 1, text])
				var secs: float = maxf(4.0, float(shot.cam[5]) if shot.cam.size() > 5 else 0.0)
				for moment in 33:
					t.stage._step(secs / 32.0 if moment > 0 else 0.0)
					for who: String in shot.who:
						var c: Node3D = t.stage.actors[who]
						var what := "%s shot %d, %s at %.1f s" % [e.id, n + 1, who, t.stage.t]
						c.anim.advance(secs / 32.0)
						c.skeleton.notification(Skeleton3D.NOTIFICATION_UPDATE_SKELETON)
						check(c.anim.is_playing() or c.anim.assigned_animation in ["Death01", "Sitting_Enter"], what + ": moving")
						check(absf(c.position.y) < 0.01, what + ": on the floor")
						if str(shot.get("place", "price")) == "price":
							check(not Rect2(-1.75, -7.42, 3.5, 0.84).has_point(Vector2(c.position.x, c.position.z)), what + ": not in the desk")
						var head: Transform3D = c.skeleton.global_transform * c.skeleton.get_bone_global_pose(c.skeleton.find_bone("Head"))
						var at: Vector3 = head * Vector3(0, 0.09, 0.05)
						var cam: Camera3D = t.stage.cam
						if cam.is_position_behind(at) or head.basis.z.dot(cam.global_position - at) < 0.0:
							continue                          # his back, or he isn't in it
						var px: Vector2 = cam.unproject_position(at)
						var tall: float = px.distance_to(cam.unproject_position(at + cam.global_basis.y * 0.12))
						var face := Rect2(px - Vector2(tall * 0.75, tall), Vector2(tall * 1.5, tall * 2.0))
						for text: int in rects:
							for w: Rect2 in rects[text]:
								if w.intersects(face):
									covered["%s %d %s %s text %d" % [e.id, n + 1, who, size, text]] = "%d under" % int(face.end.y - w.position.y)
			v.free()
	EndingRules.pending = ""
	s.reset_for_tests()
	check(covered.is_empty(), "no words over a face: %s" % [covered])
	check(marks == {"the_devil_you_owe": marks.the_devil_you_owe, "new_partner": marks.new_partner, "paid_in_full": marks.paid_in_full, "killing_the_unkillable": marks.killing_the_unkillable}
		and marks.values().all(func(m): return m.all(func(x): return x == m[0])) and marks.values().map(func(m): return m[0]) == ["cracks", "shadow", "scars", "chain"], "four endings, four marks: %s" % [marks])
	_uncap(false)


## The hidden one ends in the dark, by itself: no tap, no words, then the names.
func test_the_last_ending_cuts_to_black() -> void:
	_uncap(true)
	EndingRules.pending = "killing_the_unkillable"
	var t: Control = load("res://scenes/ending.tscn").instantiate()
	root.add_child(t)
	await process_frame
	t.set_process(false)
	t.stage.set_process(false)
	for n in t.cards().size():
		t.next()
	t._process(0.1)
	check(not t.black.visible and not t.in_credits, "she's still in the chair")
	t.stage._step(float(t.ending.shots[-1].dark) + 0.01)
	t._process(0.1)
	check(t.black.visible and not t.get_node("Story").visible and not t.skip.visible and not t.in_credits, "black, and nothing is said about why")
	t._process(t.BLACK)
	check(t.in_credits and t.black.visible and t.skip.visible, "then the names, over the black")
	t.queue_free()
	await process_frame
	EndingRules.pending = ""
	_uncap(false)


## Vig's play of build 210: FIRST NAME ON THE LIST ran over Brother Vesper's face. No line of the introduction
## covers a face in the picture behind it, on a 16:9 screen or a wide phone, at any text size. (The endings: test_ending_scenes.)
## tools/render_cards.gd writes down where the faces are.
func test_no_story_line_covers_a_face() -> void:
	_uncap(true)
	var s: Node = root.get_node("Settings")
	s.reset_for_tests()
	s.set_value("high_contrast", false)
	var faces: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/art/cards/faces.json"))
	check(faces.values().any(func(f): return not f.is_empty()), "there are faces to keep off")
	var covered := {}
	for size: Vector2i in [Vector2i(960, 540), Vector2i(1170, 540)]:
		for text: int in [1, 2, 3]:
			s.values["text_size"] = text
			for story: String in ["intro"]:
				var v := SubViewport.new()
				v.size = size
				root.add_child(v)
				var t: Control = load("res://scenes/%s.tscn" % story).instantiate()
				v.add_child(t)
				for i in t.CARDS.size():
					t.i = i
					t._show()
					for k in 3:
						await process_frame
					var card: String = t.picture.texture.resource_path.get_file().get_basename()
					check(faces.has(card), "%s's faces are written down" % card)
					var full: Vector2 = t.picture.texture.get_size()
					var fit := maxf(size.x / full.x, size.y / full.y)
					var words := _story_words(t)
					for f: Array in faces.get(card, []):
						var tall: float = f[2] * full.y * fit
						var at := Vector2(size) / 2.0 + (Vector2(f[0], f[1]) - Vector2(0.5, 0.5)) * full * fit
						var face := Rect2(at - Vector2(tall * 0.75, tall), Vector2(tall * 1.5, tall * 2.0))
						for w: Rect2 in words:
							if w.intersects(face):
								covered["%s %s text %d" % [card, size, text]] = "%d under" % int(face.end.y - w.position.y)
				v.free()
	root.get_node("Subs").clear()
	s.reset_for_tests()
	check(covered.is_empty(), "no words over a face: %s" % [covered])
	_uncap(false)


## Every boss's and voice's name, and every move he shouts, as they're printed.
func _names_in(o: Variant, out: Array) -> void:
	if o is Dictionary:
		for k: String in o:
			if k == "moves" and o[k] is Dictionary:
				for m: String in o[k]:
					out.append(str(o[k][m].get("label", m.replace("_", " ")) if o[k][m] is Dictionary else m.replace("_", " ")).to_upper())
			elif k == "name" and o[k] is String:
				out.append(str(o[k]).to_upper())
			_names_in(o[k], out)
	elif o is Array:
		for x: Variant in o:
			_names_in(x, out)


func _circle_clear(r: Rect2, c: Vector2, radius: float) -> bool:
	return c.clamp(r.position, r.end).distance_to(c) >= radius


## Vig's play of builds 136 and 137: a tab closed mid-hunt came back at the door, 89 HP healed to 100 and the study
## gone. Nothing was saved between the start of a hunt and a kill, a phase or PAUSE. No checkpoint() here on purpose.
func test_a_hunt_saves_itself() -> void:
	var save: Node = root.get_node("Save")
	save.path = "user://test_autosave.json"
	save.clear()
	var g: Control = load("res://scenes/game.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.set_process(false)
	g.arena.process_mode = Node.PROCESS_MODE_DISABLED
	check(is_equal_approx(float(save.read().realm.studied), 0.0), "a hunt starts unstudied")
	g.arena.rules.studied = 19.0
	g.arena.hero.position += Vector3(0.5, 0, -1.0)
	var stood: Vector3 = g.arena.hero.position
	for i in 3:
		g._process(1.0)
	check(roundi(save.read().realm.studied) == 19, "three seconds on, the study is saved (%s)" % save.read().realm.studied)
	g.arena.hp = 89
	g._process(0.016)
	check(int(save.read().hp) == 89, "a hit is saved the moment it lands (%s HP)" % save.read().hp)
	# The tab is gone: no pause, no quit, nothing said goodbye.
	g.leaving = true
	g.free()
	var back: Control = load("res://scenes/game.tscn").instantiate()
	root.add_child(back)
	await process_frame
	check(back.arena.hp == 89 and roundi(back.arena.rules.studied) == 19, "CONTINUE: 89 HP and 19%% studied (%d, %d)" % [back.arena.hp, roundi(back.arena.rules.studied)])
	check(back.arena.hero.position.distance_to(stood) < 0.6, "and where you stood (%s, was %s)" % [back.arena.hero.position, stood])
	# A dead hero is still never saved, and neither is a hunt you've left.
	back.set_process(false)
	back.arena.hp = 0
	for i in 3:
		back._process(1.0)
	check(int(save.read().hp) == 89, "no save at 0 HP (%s)" % save.read().hp)
	back.arena.hp = 50
	back.leaving = true
	for i in 3:
		back._process(1.0)
	check(int(save.read().hp) == 89, "and none on the way out (%s)" % save.read().hp)
	back.free()
	save.clear()
	save.path = "user://run.json"


## The save takes the old one's place in one step. With a hunt saving itself every couple of seconds, a kill between
## "remove the old" and "put the new" would have lost the run.
func test_a_failed_save_keeps_the_last_one() -> void:
	var broken := _faulty_storage()
	for fault: String in ["swap", "short", "shut"]:
		var s: Node = load("res://scripts/save_game.gd").new()
		s.path = "user://test_swap.json"
		s.file = broken.new()
		check(s.write({"hp": 70}), "%s: first save" % fault)
		s.file.set("fault", fault)
		check(not s.write({"hp": 60}), "%s: a save that failed says so" % fault)
		check(int(s.read().get("hp", -1)) == 70, "%s: the last good one is still there (%s)" % [fault, s.read().get("hp", "gone")])
		check(not FileAccess.file_exists(s.path + ".tmp"), "%s: no scrap left behind" % fault)
		s.file.set("fault", "")
		check(s.write({"hp": 50}) and int(s.read().get("hp", -1)) == 50, "%s: and the next one works" % fault)
		s.clear()
		s.free()
		# Same for the profile: cash, trophies and voices must survive it too.
		var p: Node = load("res://scripts/profile.gd").new()
		p.path = "user://test_swap_profile.json"
		p.file = broken.new()
		p.load_profile()
		p.data.cash = 70
		check(p.save(), "%s: first profile save" % fault)
		p.file.set("fault", fault)
		p.data.cash = 60
		check(not p.save(), "%s: a profile save that failed says so" % fault)
		p.load_profile()
		check(int(p.data.cash) == 70, "%s: the last good profile is still there (%s)" % [fault, p.data.cash])
		p.reset()
		p.free()


## A stand-in for the phone's storage: "swap" can't put the new file in place, "short" runs out of room halfway
## and still answers true, as Godot does, "shut" can't open the file at all. `skip` renames work before "swap" bites.
func _faulty_storage() -> GDScript:
	var broken := GDScript.new()
	broken.source_code = "\n".join(["extends \"res://scripts/safe_file.gd\"", "var fault := \"\"", "var skip := 0",
		"func _rename(a: String, b: String) -> Error:", "\tif fault == \"swap\":", "\t\tskip -= 1", "\t\tif skip < 0:",
		"\t\t\treturn ERR_CANT_CREATE", "\treturn super(a, b)",
		"func _write(to: String, text: String) -> bool:", "\tif fault == \"shut\":", "\t\treturn false",
		"\treturn super(to, text.left(text.length() / 2) if fault == \"short\" else text)",
		"func _remove(path: String) -> Error:", "\treturn ERR_CANT_OPEN if fault == \"stuck\" else super(path)", ""])
	check(broken.reload() == OK, "the stand-in compiles")
	return broken


## Codex on 6cfcaa5: an old v3 run hands its rewards to the profile, two files, so either write can fail alone.
## Whatever fails, and whenever the game is closed, they arrive once: never lost, never twice.
func test_old_rewards_arrive_once_whatever_fails() -> void:
	var save: Node = root.get_node("Save")
	var prof := _fresh_profile("test_prof_carry")
	var broken := _faulty_storage()
	var save_file = save.file
	var prof_file = prof.file
	save.path = "user://test_carry.json"
	var restart := func() -> void:      # what a closed app leaves: only the two files
		prof.load_profile()
		save._owed = {}
		save._cleared = false
	# which file fails, then what the player does before closing the game
	for bad_file: String in ["none", "profile", "run", "both"]:
		for then: String in ["close", "play on", "new game"]:
			var what := "%s fails, %s" % [bad_file, then]
			save.file = broken.new()
			prof.file = broken.new()
			prof.reset()
			var f := FileAccess.open(save.path, FileAccess.WRITE)
			f.store_string(JSON.stringify({"level": 1, "score": 0, "hp": 80, "_version": 3, "pews": {"phase": 2,
				"cash": 10, "parts": 8, "inventory": {"candle": 1}, "trophies": ["vesper"], "extra_special_slots": {"vesper": 1}}}))
			f.close()
			if bad_file in ["profile", "both"]:
				prof.file.fault = "short"
			if bad_file in ["run", "both"]:
				save.file.fault = "short"
			var d: Dictionary = save.read()
			check(int(d.get("hp", 0)) == 80 and not d.has("carry"), what + ": the run itself still loads")
			if then == "play on":
				save.write({"where": "pews", "hp": 55})
			elif then == "new game":
				save.clear()
				check(not save.exists(), what + ": NEW GAME still clears the run")
			restart.call()
			save.file.fault = ""
			prof.file.fault = ""
			for i in 2:                 # room again: two more launches
				save.read()
				save.write({"where": "pews", "hp": 50})
				restart.call()
			check(int(prof.data.cash) == 10 and int(prof.data.parts) == 8 and int(prof.data.inventory.get("candle", 0)) == 1
				and prof.data.trophies == ["vesper"] and int(prof.data.voice_levels.get("vesper", 0)) == 1,
				"%s: the old rewards are there once (cash %d, parts %d)" % [what, int(prof.data.cash), int(prof.data.parts)])
			check(not FileAccess.get_file_as_string(save.path).contains("carry"), what + ": and the run stops carrying them")
			save.clear()
			check(not FileAccess.file_exists(save.path + ".owed"), what + ": nothing left over")
	save.file = save_file
	prof.file = prof_file
	save.path = "user://run.json"
	_restore_profile(prof)


## Codex on bc7e1c9: with the profile unsaved and the old run stuck in place, clear() used to delete the only copy.
## A folder sitting where the old run would go makes the phone refuse the move for real.
func test_clear_never_deletes_the_only_copy() -> void:
	var save: Node = root.get_node("Save")
	var prof := _fresh_profile("test_prof_stuck")
	var broken := _faulty_storage()
	var prof_file = prof.file
	prof.file = broken.new()
	save.path = "user://test_stuck.json"
	var left: String = save.path + ".owed"
	var old := JSON.stringify({"level": 1, "score": 0, "hp": 80, "_version": 3, "pews": {"cash": 10, "parts": 8}})
	for blocker: String in ["folder", "another old run"]:
		prof.reset()
		if blocker == "folder":
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(left + "/in_the_way"))
		else:
			var o := FileAccess.open(left, FileAccess.WRITE)
			o.store_string(JSON.stringify({"_version": 3, "hp": 1, "pews": {"cash": 5}}))
			o.close()
		var f := FileAccess.open(save.path, FileAccess.WRITE)
		f.store_string(old)
		f.close()
		prof.file.set("fault", "short")
		save.read()
		check(not save.clear(), blocker + ": clear says it couldn't")
		check(FileAccess.get_file_as_string(save.path).contains("cash"), blocker + ": the old run is still there")
		check(not save.exists() and save.read().is_empty(), blocker + ": but NEW GAME starts a new one")
		if blocker == "folder":
			check(save.write({"where": "pews", "hp": 90}) and int(save.read().get("hp", 0)) == 90, "the new run saves")
		prof.load_profile()          # the game closes
		save._owed = {}
		save._cleared = false
		prof.file.set("fault", "")
		if blocker == "folder":
			DirAccess.remove_absolute(ProjectSettings.globalize_path(left + "/in_the_way"))
			DirAccess.remove_absolute(ProjectSettings.globalize_path(left))
		save.read()
		check(save.clear() and not save.exists(), blocker + ": with room again, it clears")
		prof.load_profile()
		var want := 10 if blocker == "folder" else 15
		check(int(prof.data.cash) == want, "%s: every old reward is there once (cash %d)" % [blocker, int(prof.data.cash)])
		check(not FileAccess.file_exists(left), blocker + ": nothing left over")
	prof.file = prof_file
	save.path = "user://run.json"
	_restore_profile(prof)


## Vig's play of build 152: a damaged profile loaded as a blank one, and the next save wrote over it ($10 and eight
## parts became $5 and none). Its bytes stay as they are until it opens again or the player starts fresh, and an old
## run's rewards wait.
func test_a_damaged_profile_is_never_replaced() -> void:
	var save: Node = root.get_node("Save")
	var prof := _fresh_profile("test_prof_damaged")
	save.path = "user://test_damaged.json"
	save.clear()
	prof.data.cash = 10
	prof.data.parts = 8
	prof.save()
	var good := FileAccess.get_file_as_string(prof.path)
	var put := func(to: String, text: String) -> void:
		var f := FileAccess.open(to, FileAccess.WRITE)
		f.store_string(text)
		f.close()
	var restart := func() -> void:
		save._owed = {}
		save._cleared = false
		prof.load_profile()
	for damaged: String in [good.left(good.length() / 2), "", "[1, 2]"]:
		var what := "'%s...'" % damaged.left(6)
		put.call(prof.path, damaged)
		put.call(save.path, JSON.stringify({"level": 1, "score": 0, "hp": 80, "_version": 3, "pews": {"cash": 5}}))
		for i in 2:
			restart.call()
			check(prof.get("unreadable") == true, what + ": it knows the file won't open")
			save.read()
			save.write({"where": "pews", "hp": 60})
			prof.data.cash = 999
			check(not prof.save(), what + ": a save over it says no")
			check(FileAccess.get_file_as_string(prof.path) == damaged, what + ": the file is byte for byte what it was")
			check(FileAccess.get_file_as_string(save.path).contains("carry"), what + ": the old run still carries its rewards")
		put.call(prof.path, good)          # it opens again
		for i in 2:
			restart.call()
			save.read()
		check(int(prof.data.cash) == 15 and int(prof.data.parts) == 8,
			"%s: everything is back, the old rewards once (cash %d, parts %d)" % [what, int(prof.data.cash), int(prof.data.parts)])
		save.clear()
	save.path = "user://run.json"
	_restore_profile(prof)


## The title says so, and START FRESH takes two taps and sets the damaged file aside instead of erasing it.
func test_title_offers_a_way_past_a_damaged_profile() -> void:
	var prof := _fresh_profile("test_prof_fresh")
	var save: Node = root.get_node("Save")
	save.path = "user://test_fresh_run.json"
	save.clear()
	for n in ["", "2"]:
		if FileAccess.file_exists(prof.path + ".damaged" + n):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(prof.path + ".damaged" + n))
	var button := func(from: Node, starts: String) -> Button:
		for b: Button in from.find_children("*", "Button", true, false):
			if b.text.begins_with(starts) and not b.is_queued_for_deletion():
				return b
		return null
	for round_ in ["", "2"]:
		var f := FileAccess.open(prof.path, FileAccess.WRITE)
		f.store_string("{cut off" + round_)
		f.close()
		prof.load_profile()
		var t: Control = load("res://scenes/title.tscn").instantiate()
		root.add_child(t)
		await process_frame
		check(button.call(t, "TRY AGAIN") != null, "the card is up by itself")
		button.call(t, "TRY AGAIN").pressed.emit()
		check(prof.unreadable, "still damaged, still locked")
		button.call(t, "START FRESH").pressed.emit()
		check(prof.unreadable and FileAccess.get_file_as_string(prof.path) == "{cut off" + round_, "one tap changes nothing")
		button.call(t, "TAP AGAIN").pressed.emit()
		await process_frame
		check(not prof.unreadable and prof.save(), "two taps: progress saves again")
		check(FileAccess.get_file_as_string(prof.path + ".damaged" + round_) == "{cut off" + round_, "the damaged file is kept aside")
		check(button.call(t, "TRY AGAIN") == null and button.call(t, "PROGRESS FILE") == null, "the card and its button are gone")
		t.free()
	check(FileAccess.get_file_as_string(prof.path + ".damaged") == "{cut off", "a second one never replaces the first")
	for n in ["", "2"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(prof.path + ".damaged" + n))
	save.path = "user://run.json"
	_restore_profile(prof)


## Codex on 9bc9342: START FRESH set the damaged file aside, then a full phone couldn't save the new one, and the card
## closed as if it had worked. Whichever step fails, the card stays, the damaged bytes survive, and a second try finishes.
func test_start_fresh_finishes_or_changes_nothing() -> void:
	var prof := _fresh_profile("test_prof_half_fresh")
	var broken := _faulty_storage()
	var prof_file = prof.file
	var aside: String = prof.path + ".damaged"
	var save: Node = root.get_node("Save")
	save.path = "user://test_half_fresh_run.json"
	save.clear()
	var button := func(from: Node, starts: String) -> Button:
		for b: Button in from.find_children("*", "Button", true, false):
			if b.text.begins_with(starts) and not b.is_queued_for_deletion():
				return b
		return null
	for step: Array in [["short", 0], ["shut", 0], ["swap", 0], ["swap", 1], ["swap", 2]]:
		for reopen in [false, true]:
			var what := "%s after %d, %s" % [step[0], step[1], "game closed" if reopen else "same card"]
			for left in [aside, aside + "2", prof.path + ".new"]:
				if FileAccess.file_exists(left):
					DirAccess.remove_absolute(ProjectSettings.globalize_path(left))
			var f := FileAccess.open(prof.path, FileAccess.WRITE)
			f.store_string("{cut off")
			f.close()
			prof.file = broken.new()
			prof.load_profile()
			var t: Control = load("res://scenes/title.tscn").instantiate()
			root.add_child(t)
			await process_frame
			prof.file.fault = step[0]
			prof.file.skip = step[1]
			button.call(t, "START FRESH").pressed.emit()
			button.call(t, "TAP AGAIN").pressed.emit()
			await process_frame
			check(button.call(t, "TRY AGAIN") != null, what + ": the card stays up")
			button.call(t, "TRY AGAIN").pressed.emit()
			await process_frame
			check(button.call(t, "TRY AGAIN") != null, what + ": TRY AGAIN doesn't pretend it worked")
			var bytes := ""
			for at in [prof.path, aside]:
				if FileAccess.file_exists(at) and FileAccess.get_file_as_string(at) == "{cut off":
					bytes = at
			check(bytes != "", what + ": the damaged file is whole somewhere")
			prof.file.fault = ""
			if reopen:
				t.free()
				prof.load_profile()
				t = load("res://scenes/title.tscn").instantiate()
				root.add_child(t)
				await process_frame
				if step[1] == 2:       # both files were already in place but the last move: opening the game finishes it
					check(button.call(t, "TRY AGAIN") == null, what + ": opening the game finished it")
				else:
					check(button.call(t, "TRY AGAIN") != null, what + ": the card is back next time")
					button.call(t, "START FRESH").pressed.emit()
			var again: Button = button.call(t, "TAP AGAIN")
			if again != null:
				again.pressed.emit()
			await process_frame
			check(button.call(t, "TRY AGAIN") == null and not prof.unreadable, what + ": with room, the second try finishes")
			t.free()
			prof.data.cash = 7
			check(prof.save(), what + ": and progress saves")
			prof.load_profile()
			check(not prof.unreadable and int(prof.data.cash) == 7, what + ": and comes back")
			check(FileAccess.get_file_as_string(aside) == "{cut off" and not FileAccess.file_exists(aside + "2"),
				what + ": the damaged file was set aside once")
	for left in [aside, prof.path + ".new"]:
		if FileAccess.file_exists(left):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(left))
	prof.file = prof_file
	save.path = "user://run.json"
	_restore_profile(prof)


## Codex on fed9e0f: START FRESH's new file is only ever a blank one, so a leftover never becomes the profile, with or
## without a live one beside it, and it never costs a backup.
func test_a_leftover_new_file_is_never_the_profile() -> void:
	var prof := _fresh_profile("test_prof_leftover")
	var aside: String = prof.path + ".damaged"
	var put := func(to: String, text: String) -> void:
		var f := FileAccess.open(to, FileAccess.WRITE)
		f.store_string(text)
		f.close()
	for live: String in ["", "{\"_version\": 2, \"cash\": 10}", "{cut off"]:
		for leftover: String in ["{\"_version\": 2, \"cash\": 99}", "{half"]:
			var what := "live '%s', leftover '%s'" % [live.left(8), leftover.left(8)]
			prof.reset()
			if live != "":
				put.call(prof.path, live)
			put.call(prof.path + ".new", leftover)
			put.call(aside, "an older backup")
			prof.load_profile()
			check(int(prof.data.cash) == (10 if live.contains("10") else 0), "%s: only the live file counts (cash %d)" % [what, int(prof.data.cash)])
			check(prof.unreadable == (live == "{cut off"), what + ": and only the live file can be damaged")
			check(not FileAccess.file_exists(prof.path + ".new"), what + ": the leftover is cleared away")
			check(FileAccess.get_file_as_string(aside) == "an older backup", what + ": the backup isn't touched")
			check(live == "" or FileAccess.get_file_as_string(prof.path) == live, what + ": nor is the live file")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(aside))
	_restore_profile(prof)


## Vig's play of build 137: a brief T-pose on CONTINUE. It was the falling pose, arms out: the hero hadn't touched
## the floor yet on his first tick, so every scene opened with him in the air for a moment.
func test_hero_starts_on_his_feet() -> void:
	var save: Node = root.get_node("Save")
	save.path = "user://test_first_frames.json"
	for where: String in ["lair", "pews"]:
		save.write({"where": where})
		var g: Control = load("res://scenes/game.tscn").instantiate()
		root.add_child(g)
		var hero: Node = g.arena.hero
		var sk: Skeleton3D = hero.skeleton
		var l := sk.find_bone("hand_l")
		var r := sk.find_bone("hand_r")
		var spans: Array[float] = []
		var aired := 0
		for i in 40:
			spans.append(sk.get_bone_global_pose(l).origin.distance_to(sk.get_bone_global_pose(r).origin))
			await physics_frame
			aired += 1 if hero.mode == "air" else 0
		var idle := spans[-1]
		check(aired == 0, "%s: never in the air (%d ticks)" % [where, aired])
		check(spans.max() < idle * 1.2, "%s: arms down from the first frame (standing %.2f, widest %.2f)" % [where, idle, spans.max()])
		g.free()
		save.clear()
	save.path = "user://run.json"
	# Off a real ledge he still falls: the benefit of the doubt is only COYOTE long.
	var c: Node = C3DScript.new()
	c.position.y = 30.0
	root.add_child(c)
	for i in 30:
		await physics_frame
	check(c.mode == "air", "nothing under him: he falls (%s)" % c.mode)
	c.queue_free()
	await process_frame


## Torque, Dec 24: "damage from empty air". After the hook throws him back, the next punches went where he had been
## (0.81 m off Rook on film, and the damage counted). Six quick strikes, the way a player taps them, at a boss
## smaller, as big and bigger than Cain (Rook): on the frame a hit counts while he's off his feet, or still getting up,
## the fist is on his body as drawn. (0.85 to 1.11 m off without the low strikes. 0.35 from the middle of him is his
## front, more on a bigger man.)
func test_a_punch_after_the_hook_finds_him() -> void:
	_hurry(true)
	for size: float in [0.85, 1.0, 1.28]:
		var a := Arena.new()
		root.add_child(a)
		await process_frame
		a.enemy_attack_every = 99.0
		a._enemy_t = 99.0
		a.dummy_max_hp = 9999.0
		a.dummy_hp = 9999.0
		a.dummy.model.scale = Vector3.ONE * size
		await _ticks(30)
		a.dummy.global_position = a.hero.global_position + Vector3(0, 0, -1.2)
		var drawn := {}
		for c: Character3D in [a.hero, a.dummy]:
			c.skeleton.skeleton_updated.connect(func():
				for b: String in ["hand_l", "hand_r", "middle_01_l", "middle_01_r", "pelvis", "spine_03", "Head", "calf_l", "thigh_l", "calf_r", "thigh_r", "foot_l", "foot_r"]:
					drawn[[c, b]] = c.skeleton.global_transform * c.skeleton.get_bone_global_pose(c.skeleton.find_bone(b)).origin)
		var thrown := 0
		for id: String in ["jab", "cross", "hook", "jab", "cross", "hook"]:
			await _until(func(): return a._free(), 120)
			var hits: int = a.hits_landed
			var hp: float = a.dummy_hp
			a.light()
			for i in 60:
				await physics_frame
				await process_frame
				if a.hits_landed > hits:
					break
			var near := 9.0
			var side := "l" if id == "jab" else "r"           # the hand that throws it
			for h: String in ["hand_" + side, "middle_01_" + side]:
				for part: Array in [["pelvis", "spine_03"], ["spine_03", "Head"], ["calf_l", "thigh_l"], ["calf_r", "thigh_r"], ["calf_l", "foot_l"], ["calf_r", "foot_r"]]:
					var at: Vector3 = drawn[[a.hero, h]]
					near = minf(near, at.distance_to(Geometry3D.get_closest_point_to_segment(at, drawn[[a.dummy, part[0]]], drawn[[a.dummy, part[1]]])))
			var lying: bool = drawn[[a.dummy, "Head"]].y - a.dummy.global_position.y < 1.25 * size
			thrown += 1 if lying else 0
			check(a.hits_landed == hits + 1 and a.dummy_hp < hp, "size %.2f: the %s counts" % [size, id])
			if lying:
				check(near < 0.25 * maxf(1.0, size), "size %.2f: the fist is on him when the %s counts (%.2f m from his body, head at %.2f m)" % [size, id, near, drawn[[a.dummy, "Head"]].y - a.dummy.global_position.y])
		check(thrown >= 2, "size %.2f: some of them met him off his feet (%d)" % [size, thrown])
		a.queue_free()
		await process_frame
	_hurry(false)


## The hook at a man on his feet lands on him too, from close in as much as at arm's length. The clip alone swung the
## fist 25 cm wide of Rook's painted side when the damage counted (Codex and Vig on #58, measured Dec 29 2026).
func test_the_hook_lands_on_a_man_on_his_feet() -> void:
	_hurry(true)
	for row: Array in [[1.28, Vector3(-0.5, 0, -0.4)], [1.28, Vector3(0.4, 0, -0.5)], [1.0, Vector3(0, 0, -0.65)], [1.0, Vector3(0, 0, -1.2)]]:
		var a := Arena.new()
		root.add_child(a)
		await process_frame
		a.enemy_attack_every = 99.0
		a._enemy_t = 99.0
		a.dummy_max_hp = 9999.0
		a.dummy_hp = 9999.0
		a.dummy.model.scale = Vector3.ONE * float(row[0])
		await _ticks(30)
		a.dummy.global_position = a.hero.global_position + row[1]
		var drawn := {}
		for c: Character3D in [a.hero, a.dummy]:
			c.skeleton.skeleton_updated.connect(func():
				for b: String in ["hand_r", "middle_01_r", "pelvis", "spine_03", "calf_l", "thigh_l", "calf_r", "thigh_r"]:
					drawn[[c, b]] = c.skeleton.global_transform * c.skeleton.get_bone_global_pose(c.skeleton.find_bone(b)).origin)
		for id: String in ["jab", "cross", "hook"]:
			await _until(func(): return a._free(), 120)
			var hits: int = a.hits_landed
			a.light()
			for i in 60:
				await physics_frame
				await process_frame
				if a.hits_landed > hits:
					break
		var near := 9.0
		for h: String in ["hand_r", "middle_01_r"]:
			for part: Array in [["pelvis", "spine_03"], ["calf_l", "thigh_l"], ["calf_r", "thigh_r"]]:
				var at: Vector3 = drawn[[a.hero, h]]
				near = minf(near, at.distance_to(Geometry3D.get_closest_point_to_segment(at, drawn[[a.dummy, part[0]]], drawn[[a.dummy, part[1]]])))
		check(a.hits_landed >= 3, "size %.2f at %s: the hook counts" % row)
		check(near < 0.2 * float(row[0]), "size %.2f at %s: the fist is on him (%.2f m from the middle of him)" % [row[0], row[1], near])
		a.queue_free()
		await process_frame
	_hurry(false)


## Vig's play of 604303d: the STUDY line named Vesper in Rook's quarry, a tip lay on the House Tax timer in the
## Casino, and the trophy wall said "heat -0 more a night".
func test_the_words_fit_where_you_are() -> void:
	const Wide = preload("res://tests/wide_screens.gd")
	const Explainer = preload("res://scripts/explainer.gd")
	const Sheets = preload("res://scripts/lair_sheets.gd")
	var save: Node = root.get_node("Save")
	save.path = "user://test_words.json"
	var settings: Node = root.get_node("Settings")
	var was: int = settings.get_value("text_size")
	for row: Array in [["pews", "Vesper"], ["casino", "Gus"], ["quarry", "Rook"], ["ballroom", "Ines"], ["nursery", "Hollis"], ["price", "Price"]]:
		Explainer.forget_all()
		save.clear()
		var host := Control.new()
		host.size = Vector2(1170, 540)
		root.add_child(host)
		var g: Control = Wide.game(host, row[0])
		await process_frame
		g.set_process(false)
		g.arena.process_mode = Node.PROCESS_MODE_DISABLED
		g._refresh_hud()
		g.arena.rules.studied = 60.0
		g._refresh_hud()
		g.explainer.queue.assign(["study"])
		g.explainer._left = 0.0
		g.explainer._process(0.0)
		check(g.explainer._label.text.contains("watch %s unseen" % row[1]), "%s: the STUDY line names %s (%s)" % [row[0], row[1], g.explainer._label.text])
		if row[0] == "casino":
			for size: int in [1, 2]:
				settings.values["text_size"] = size
				g.explainer.queue.assign(["heat"])
				g.explainer._left = 0.0
				g.explainer._process(0.0)
				check(g.explainer.visible and g.explainer._showing == "heat", "the HEAT line is up (control)")
				g.arena._effect = "House Tax"
				g.arena._effect_time = 10.0
				g._refresh_hud()
				check(g.profile_label.text.contains("House Tax 10s"), "the slot's timer is up (control: %s)" % g.profile_label.text)
				for frame in 4:
					g.explainer._process(0.0)
					await process_frame
				var words: Rect2 = g._ink(g.profile_label)
				check(not g.explainer.get_global_rect().intersects(words), "size %d: the line keeps off the timer (%s, %s)" % [size, g.explainer.get_global_rect(), words])
				g.arena._effect = ""
				g.arena._effect_time = 0.0
				g._refresh_hud()
				await process_frame
			settings.values["text_size"] = was
		host.free()
		await process_frame
	save.clear()
	var none := {"special_damage": 0.0, "max_hp": 0, "heat_per_night": 0, "weapon_durability": 0, "dodge_cooldown": 0.0, "kill_heal": 0}
	check(Sheets.perks_line(none) == "NOW: no perks yet", "an empty wall says so")
	for k: String in none:
		var one := none.duplicate()
		one[k] = 0.25 if one[k] is float else 4
		var line: String = Sheets.perks_line(one)
		check(line != "NOW: no perks yet" and not line.contains(",") and not line.contains("0 ") , "only %s: %s" % [k, line])
	check(Sheets.perks_line({"special_damage": 0.3, "max_hp": 40, "heat_per_night": 8, "weapon_durability": 0, "dodge_cooldown": 0.0, "kill_heal": 0})
		== "NOW: +30% special dmg, +40 max HP, heat -8 more a night", "the usual three read as before")


# ---------------------------------------------------------------- Cain's tide speech (Dec 31 2026)

## Duff's pick, word for word: "Love it" on this text. A changed line goes back to him.
const TIDE := "Wherever one of you makes a hungry kid an offer, I'm by the door. Wherever one of you sleeps sound in a dead man's house, I'm the stair that creaks. And when there's two of you left, laughing because it's over, look for me. I'm not angry. The tide isn't angry. It comes in. You can't outrun it. You can't feed it till it likes you. Men built walls, and it has the walls now. Do you understand? Okay."


func test_the_tide_speech_is_duffs_words() -> void:
	var shots: Array = GameData.load_json("speeches").speeches.tide.shots
	var said: Array = []
	for n in shots.size():
		var lines: Array = shots[n].lines
		for i in lines.size():
			said.append(lines[i][1])
			var gone: float = float(lines[i + 1][0]) if i + 1 < lines.size() else float(shots[n].secs)
			var need: float = 0.9 + 0.22 * str(lines[i][1]).split(" ").size()
			check(gone - float(lines[i][0]) >= need, "shot %d: time to read \"%s\" (%.1f of %.1f s)" % [n + 1, lines[i][1], gone - float(lines[i][0]), need])
	check(" ".join(said) == TIDE, "every word of it, in order: %s" % " ".join(said))
	for last in [-1, -2]:
		check(float(shots[last].lines[0][0]) >= 1.5, "a silence before \"%s\"" % shots[last].lines[0][1])


func _pews_game(prof: Node) -> Control:
	var save: Node = root.get_node("Save")
	save.path = "user://test_speech.json"
	save.clear()
	var g: Control = load("res://scenes/game.tscn").instantiate()
	root.add_child(g)
	await process_frame
	check((g.arena.speech != null) == (not prof.data.said.has("tide")), "a speech is waiting only if it hasn't been said")
	return g


## Behind him, all studied: AMBUSH is there to tap.
func _behind_vesper(g: Control) -> void:
	g.arena.hero.global_position = g.arena.dummy.global_position + Vector3(0, 0.05, 2.4)
	g.arena.rules.studied = 100.0
	g.arena.rules.distance = 2.4
	g.checkpoint()


## Nothing about the fight counts until he's done, and the ambush is worth what it was.
func test_the_speech_comes_before_the_fight_and_once() -> void:
	var prof := _fresh_profile("test_speech_profile")
	var save: Node = root.get_node("Save")
	var g := await _pews_game(prof)
	_behind_vesper(g)
	var stood: Vector3 = g.arena.hero.global_position
	g._context_action()
	var a = g.arena
	check(a.in_speech() and not a.encounter_started and not a.rules.engaged and not a._ambush_free_special, "AMBUSH: he talks first, the fight hasn't opened")
	check(g.modulate.a == 0.0 and a.process_mode == Node.PROCESS_MODE_DISABLED and a.speech.stage.cam.current and a.context_label() == "", "the HUD steps aside and the hunt stands still")
	check(not a.hero.visible and not a.dummy.visible and not a._foes[0].actor.visible and not a.fox.visible, "only the two who play it are in the picture")
	g.checkpoint()
	check(save.read().realm.engaged == false and not prof.data.said.has("tide"), "leaving halfway comes back to the stalk, speech and all")
	a.speech.next()
	check(a.speech.stage.i == 0 and a.speech._line == -1, "the tap that opened it doesn't turn the page")
	a.speech._real = 1.0
	a.speech.next()
	check(a.speech.stage.i == 0 and a.speech.words.text.begins_with("Wherever one of you makes"), "a tap brings the words")
	a.speech.next()
	check(a.speech.stage.i == 1, "and the next one the next shot")
	g.pause()
	check(g.paused and g.modulate.a == 1.0 and not a.speech._ui.visible and a.speech.process_mode == Node.PROCESS_MODE_DISABLED, "PAUSE holds it, and the menu can be seen")
	check(save.read().realm.engaged == false, "and saves nothing of it")
	g.resume()
	check(a.in_speech() and a.speech.stage.i == 1 and a.speech._ui.visible and g.modulate.a == 0.0 and a.process_mode == Node.PROCESS_MODE_DISABLED, "RESUME goes on where he stopped, the hunt still waiting")
	var last: Node = a.speech
	last._shot(last.stage.shots.size() - 1)
	last.next()
	last.next()
	check(not a.in_speech() and a.encounter_started and a.rules.ambush_started and a._ambush_free_special, "after the last word the ambush lands, first special free")
	check(g.modulate.a == 1.0 and a.process_mode == Node.PROCESS_MODE_INHERIT and a.rig.cam.current and a.hero.visible and a.dummy.visible and a._foes[0].actor.visible, "and everything is back")
	check(a.hero.global_position.is_equal_approx(stood), "Cain's where he stood")
	check(save.read().realm.engaged == true and prof.data.said == ["tide"], "saved: the fight, and that he's said it")
	g.free()
	await process_frame
	prof.load_profile()
	g = await _pews_game(prof)           # he died, or came back another night
	_behind_vesper(g)
	g._context_action()
	check(not g.arena.in_speech() and g.arena.encounter_started, "never again: straight into the fight")
	g.free()
	# Seen first, and SKIP.
	prof.data.said = []
	g = await _pews_game(prof)
	a = g.arena
	a.hero.global_position = a.dummy.global_position + Vector3(0, 0.05, -1.9)
	a._enemy(0.016)
	check(a.in_speech() and not a.encounter_started and not a.spotted, "Vesper sees him: he talks first there too")
	(a.speech._ui.get_node("Screen/Skip") as Button).pressed.emit()
	check(not a.in_speech() and a.encounter_started and a.spotted and not a.rules.ambush_started and prof.data.said == ["tide"], "SKIP: the fight, on Vesper's terms, and it counts as said")
	g.queue_free()
	await process_frame
	_restore_profile(prof)
	save.clear()
	save.path = "user://run.json"


## Saves from before the speech open, and hear it while "two of you left" is still a promise.
func test_old_profiles_and_the_speech() -> void:
	const Speech = preload("res://scripts/speech_scene.gd")
	var prof := _fresh_profile("test_speech_old")
	var old: Dictionary = prof.data.duplicate(true)
	old.erase("said")
	old["cash"] = 77
	var f := FileAccess.open(prof.path, FileAccess.WRITE)
	f.store_string(JSON.stringify(old))
	f.close()
	prof.load_profile()
	check(int(prof.data.cash) == 77 and prof.data.said == [] and Speech.due(prof.data, "pews") == "tide", "an old profile opens and is due it")
	check(Speech.due(prof.data, "casino") == "", "in the Pews only")
	prof.data.voices = ["vesper", "gus", "rook"]
	check(Speech.due(prof.data, "pews") == "tide", "three eaten, three left: still to come")
	prof.data.voices = ["vesper", "gus", "rook", "ines"]
	check(Speech.due(prof.data, "pews") == "", "two left already: he keeps it to himself")
	_restore_profile(prof)


## Every shot at every text size: both of them moving and on the floor, the words along the bottom and off their faces.
func test_speech_shots() -> void:
	_uncap(true)
	var s: Node = root.get_node("Settings")
	s.reset_for_tests()
	var prof := _fresh_profile("test_speech_shots")
	var covered := {}
	for size: Vector2i in [Vector2i(960, 540), Vector2i(1170, 540)]:
		var v := SubViewport.new()
		v.size = size
		root.add_child(v)
		root.get_node("Save").path = "user://test_speech.json"
		root.get_node("Save").clear()
		var g: Control = load("res://scenes/game.tscn").instantiate()
		v.add_child(g)
		await process_frame
		g.arena.speak_first(func(): pass)
		var sp = g.arena.speech
		sp.set_process(false)
		sp.stage.set_process(false)
		for n in sp.stage.shots.size():
			var shot: Dictionary = sp.stage.shots[n]
			sp._shot(n)
			var rects: Array[Rect2] = []
			for text: int in [1, 2, 3]:
				s.values["text_size"] = text
				for line in shot.lines.size():
					sp._say(line)
					await process_frame
					await process_frame
					var r: Rect2 = sp.words.get_global_rect()      # set to fit its words, two lines even
					rects.append(r)
					check(r.position.y >= size.y * 0.7 and r.end.y <= size.y and r.position.x >= 0.0 and r.end.x <= size.x, "shot %d line %d text %d %s: along the bottom %s" % [n + 1, line + 1, text, size, r])
			for moment in 33:
				sp.stage._step(float(shot.secs) / 32.0 if moment > 0 else 0.0)
				for who: String in shot.who:
					var c: Node3D = sp.stage.actors[who]
					var what := "shot %d, %s at %.1f s" % [n + 1, who, sp.stage.t]
					c.anim.advance(float(shot.secs) / 32.0)
					c.skeleton.notification(Skeleton3D.NOTIFICATION_UPDATE_SKELETON)
					check(c.anim.is_playing() and absf(c.position.y) < 0.01, what + ": moving, on the floor")
					check(not g.arena.obstacles.any(func(b: AABB): return b.grow(-0.05).has_point(c.position + Vector3(0, 0.4, 0))), what + ": not in a pew")
					var head: Transform3D = c.skeleton.global_transform * c.skeleton.get_bone_global_pose(c.skeleton.find_bone("Head"))
					var at: Vector3 = head * Vector3(0, 0.09, 0.05)
					var cam: Camera3D = sp.stage.cam
					if cam.is_position_behind(at) or head.basis.z.dot(cam.global_position - at) < 0.0:
						continue
					var px: Vector2 = cam.unproject_position(at)
					var tall: float = px.distance_to(cam.unproject_position(at + cam.global_basis.y * 0.12))
					var face := Rect2(px - Vector2(tall * 0.75, tall), Vector2(tall * 1.5, tall * 2.0))
					for w in rects:
						if w.intersects(face):
							covered["%d %s %s" % [n + 1, who, size]] = "%d under" % int(face.end.y - w.position.y)
		v.free()
	check(covered.is_empty(), "no words over a face: %s" % [covered])
	s.reset_for_tests()
	_restore_profile(prof)
	root.get_node("Save").clear()
	root.get_node("Save").path = "user://run.json"
	_uncap(false)

# ---------------------------------------------------------------- hits and grabs (Jan 1, 2027)

const Strikes = preload("res://scripts/strikes.gd")
## Where a body is, for measuring how far a fist is from it: a bone, the next one, how thick (m).
const FLESH := [["pelvis", "spine_03", 0.15], ["spine_03", "Head", 0.12], ["Head", "Head", 0.12], ["upperarm_l", "lowerarm_l", 0.05], ["upperarm_r", "lowerarm_r", 0.05],
	["thigh_l", "calf_l", 0.08], ["calf_l", "foot_l", 0.06], ["thigh_r", "calf_r", 0.08], ["calf_r", "foot_r", 0.06]]
const REACH_WITH := {"l": "middle_01_l", "r": "middle_01_r", "foot_l": "ball_l", "foot_r": "ball_r", "shoulder": "upperarm_l"}


## Every bone of these as it's drawn (world), after everything has shaped it.
func _as_drawn(who: Array) -> Dictionary:
	var out := {}
	for c: Character3D in who:
		c.skeleton.skeleton_updated.connect(func():
			for b: String in ["pelvis", "spine_03", "Head", "neck_01", "upperarm_l", "lowerarm_l", "hand_l", "middle_01_l", "upperarm_r", "lowerarm_r", "hand_r", "middle_01_r", "thigh_l", "calf_l", "foot_l", "ball_l", "thigh_r", "calf_r", "foot_r", "ball_r"]:
				out[[c, b]] = c.skeleton.global_transform * c.skeleton.get_bone_global_pose(c.skeleton.find_bone(b)).origin)
	return out


## How far what strikes is from the skin of him (m; below 0 = pressed in).
func _off_skin(at: Dictionary, who: Node, limb: String, him: Node) -> float:
	var best := INF
	for l: String in (["l", "r"] if limb == "lr" else [limb]):
		var tip: Vector3 = at[[who, REACH_WITH[l]]]
		var near := INF
		for f: Array in FLESH:
			var on: Vector3 = Geometry3D.get_closest_point_to_segment(tip, at[[him, f[0]]], at[[him, f[1]]])
			near = minf(near, tip.distance_to(on) - float(f[2]) * him.model.scale.y)
		best = near if best == INF else maxf(best, near)      # both hands, or it isn't a hold
	return best


## Measured on main (Jan 1, 2027): HEAVY 0.14, LUNGE 0.80, SPIN 0.40, LAUNCHER 0.18, TAKEDOWN 0.82 m off him, and 0.3 to 0.8 m
## for every enemy's swing. Whatever a move strikes with is on the body when the damage counts, near or far, big or small,
## and the two of them aren't drawn inside each other.
func test_every_blow_meets_the_body() -> void:
	_hurry(true)
	for row: Array in [[0.62, 1.0, "human"], [1.25, 1.0, "human"], [0.9, 1.28, "human"], [0.9, 1.0, "demon"]]:      # how far apart, how big he is, which Cain
		var a := Arena.new()
		root.add_child(a)
		await process_frame
		a.enemy_attack_every = 99.0
		a._enemy_t = 99.0
		a.dummy_max_hp = 99999.0
		a.dummy_hp = 99999.0
		a.dummy.model.scale = Vector3.ONE * float(row[1])
		a.lunge_range = 0.0                     # he swings from where he is
		a.hero_body.wear(row[2])
		await _ticks(20)
		var at := _as_drawn([a.hero, a.dummy])
		var moves := {"jab": "l", "cross": "r", "hook": "r", "heavy": "r", "toward": "shoulder", "away": "r", "up": "r", "takedown": "lr", "finisher": "r"}
		for id: String in moves:
			_start_over(a)
			a.dummy.velocity = Vector3.ZERO
			a.hero.velocity = Vector3.ZERO
			a.dummy.global_position = a.hero.global_position + Vector3(0, 0, -float(row[0]))
			a._face(Vector3(0, 0, -1))
			a.combat.cooldowns.clear()
			await _ticks(14)
			var hits: int = a.hits_landed
			match id:
				"jab", "cross", "hook":
					a.combat._string_i = ["jab", "cross", "hook"].find(id)
					a.combat._string_t = 1.0
					a.light()
				"heavy": a.heavy()
				"takedown", "finisher":
					a.combat.combo = 5 if id == "takedown" else 9
					a.combat._combo_t = 2.0
					a.lunge_range = 6.0
					a.combo_action()
					a.lunge_range = 0.0
				_: a.special(id)
			await _until(func(): return a.hits_landed > hits, 90)
			var what := "%s from %.2f m, size %.2f, %s" % [id, row[0], row[1], row[2]]
			check(a.hits_landed == hits + 1, what + ": it counts")
			var off := _off_skin(at, a.hero, moves[id], a.dummy)
			check(off < 0.12 * float(row[1]), "%s: it's on him (%.2f m off)" % [what, off])
			var apart: float = ((at[[a.hero, "pelvis"]] - at[[a.dummy, "pelvis"]]) * Vector3(1, 0, 1)).length()
			check(apart > 0.3, "%s: not inside him (%.2f m)" % [what, apart])
			check(a.hero.global_position.distance_to(a.dummy.global_position) < float(row[0]) + 0.1, what + ": and the rules never moved either of them")
		# His turn.
		for d: float in [0.7, 1.6]:
			_start_over(a)
			a.hp = a.max_hp
			a.dummy.global_position = a.hero.global_position + Vector3(0, 0, -d)
			await _ticks(14)
			a._enemy_t = 0.0
			var hp: int = a.hp
			await _until(func(): return a.hp < hp, 120)
			a._enemy_t = 99.0
			var off := _off_skin(at, a.dummy, "r", a.hero)
			check(a.hp < hp and off < 0.14, "his swing from %.1f m: his hand's on Cain when Cain loses HP (%.2f m off)" % [d, off])
		a.queue_free()
		await process_frame
	_hurry(false)


## Both of them back on their feet with nothing going on: no move, no freeze, nobody half way down.
func _start_over(a: Arena) -> void:
	a._move = {}
	for c: Character3D in [a.hero, a.dummy]:
		c._clear_actions()
		c.time_scale = 1.0
		c.velocity = Vector3.ZERO


## Two fights with the same inputs, one with data/strikes.json and one without: who stands where, who's hurt, and every
## clock the rules read, tick for tick. All of this is paint.
func test_contact_changes_only_the_picture() -> void:
	_hurry(true, 16)
	var data: Dictionary = Strikes.data()
	var kept := {"cain": data.cain, "foes": data.foes}
	var logs := []
	for plain in [true, false]:
		data.cain = {} if plain else kept.cain
		data.foes = {"anyone": {}} if plain else kept.foes
		var a := Arena.new()
		root.add_child(a)
		await process_frame
		a.set_process(false)                    # the test turns the crank, so both get the same ticks
		a.dummy_max_hp = 400.0
		a.dummy_hp = 400.0
		await _ticks(4)
		a.hero.global_position = Vector3(0, 0, 1.0)
		a.dummy.global_position = Vector3(0.2, 0, -2.0)
		for c: Character3D in [a.hero, a.dummy]:
			c.velocity = Vector3.ZERO
			c.set_physics_process(false)
		var out := []
		for i in 900:
			match i % 150:
				5, 30, 52: a.light()
				75: a.heavy()
				110: a.special(["toward", "away", "up"][(i / 150) % 3])
				140: a.dodge_toward(Vector2(1, 0))
			if i % 300 == 290:
				a.combat.combo = 5
				a.combat._combo_t = 1.0
				a.combo_action()
			await physics_frame
			a._process(1.0 / 60.0)
			a.hero._physics_process(1.0 / 60.0)
			a.dummy._physics_process(1.0 / 60.0)
			out.append([a.hero.global_position.snapped(Vector3.ONE * 0.0005), a.dummy.global_position.snapped(Vector3.ONE * 0.0005), a.hp, snappedf(a.dummy_hp, 0.01),
				a.hits_landed, a.hero_hits_taken, a.hero._acting.keys(), a.dummy._acting.keys().filter(func(k): return k != "enemy_swing"), snappedf(a.hero.heading, 0.001)])
		logs.append(out)
		check(a.hits_landed >= 12 and a.hero_hits_taken >= 1, "a real fight (%d hits, %d taken)" % [a.hits_landed, a.hero_hits_taken])
		a.queue_free()
		await process_frame
	data.cain = kept.cain
	data.foes = kept.foes
	var first := -1
	for i in logs[0].size():
		if logs[0][i] != logs[1][i]:
			first = i
			break
	check(first < 0, "the same fight, tick for tick%s" % ("" if first < 0 else " (they part at %d: %s / %s)" % [first, logs[0][first], logs[1][first]]))
	_hurry(false)


## TAKEDOWN and SILENT KILL hold him: from the moment Cain has him until he lets go both hands are on him, he goes down
## with them, and nobody waits for it. A dodge drops him at once.
func test_grabs_hold_him() -> void:
	_hurry(true)
	for id: String in ["takedown", "silent", "dropped"]:
		var a = preload("res://scripts/pews_arena.gd").new()
		root.add_child(a)
		await process_frame
		a._boss_cd = 99.0
		for f in a._foes:
			f.attack_cd = 99.0
		var foe: Character3D = a._foes[0].actor
		foe.global_position = Vector3(0, 0, 2.0)
		a._foes[1].actor.global_position = Vector3(8, 0, 8)
		a.hero.global_position = Vector3(0, 0, 3.5)
		a._face(Vector3(0, 0, -1))
		var at := _as_drawn([a.hero, foe])
		if id == "takedown":
			a.encounter_started = true
			a.rules.engaged = true
			await _ticks(10)
			a.combat.combo = 5
			a.combat._combo_t = 2.0
			a.combo_action()
		else:
			foe.heading = PI
			foe.model.rotation.y = PI
			a.sneak = true
			await _ticks(10)
			check(a.silent_kill(), id + ": he's taken")
		await _until(func(): return foe.held != null and foe.dead, 90)
		check(foe.dead and foe.held != null and not foe.is_ragdoll(), id + ": dead by the rules, and in Cain's hands")
		var grab: Node = foe.held
		await _until(func(): return not is_instance_valid(grab) or grab.t > float(grab.how.from) + float(grab.how.close) + 0.05, 60)
		if id == "dropped":
			a.dodge_toward(Vector2(1, 0))
			await _ticks(3)
			check(foe.held == null and foe.is_ragdoll(), "a dodge lets go of him at once")
		else:
			var worst := 0.0
			var high: float = at[[foe, "Head"]].y
			while foe.held != null:
				if float(grab.t) < (0.62 if id == "takedown" else 1.3):
					worst = maxf(worst, _off_skin(at, a.hero, "lr", foe))
				await physics_frame
				await process_frame
			check(worst < 0.14, "%s: both hands on him all the way down (%.2f m at worst)" % [id, worst])
			check(foe.is_ragdoll() and at[[foe, "Head"]].y < high - 0.8, "%s: down he goes (head from %.2f to %.2f m), then he's let go of" % [id, high, at[[foe, "Head"]].y])
			check(at[[foe, "pelvis"]].y > 0.02, id + ": onto the floor, not into it")
		check(a.hero.global_position.distance_to(Vector3(0, 0, 3.5)) < 3.6 and not a.hero.dead, id + ": Cain's his own man")
		foe.revive()
		check(foe.held == null and foe.model.position == Vector3.ZERO and foe.tree.active and foe.touch.active, id + ": nothing of it is left on him")
		a.queue_free()
		await process_frame
	_hurry(false)


## A blow goes through the man: his head snaps the way the fist was going, he folds over one to the gut, he's already
## giving on the frame that freezes, and his feet stay. And if it was the last one, he goes the way it sent him (on main
## he stood there for a third of a second and then sank).
func test_a_body_goes_with_the_blow() -> void:
	_hurry(true)
	var c := _fighter()
	await _ticks(20)
	var at := _as_drawn([c])
	await _ticks(2)
	for row: Array in [["head", Vector3(0, 0, -1), 0.0], ["head", Vector3(1, 0, 0), 1.0], ["belly", Vector3(0, 0, -1), 0.0]]:
		c._clear_actions()
		await _ticks(40)
		var was := {"Head": at[[c, "Head"]], "pelvis": at[[c, "pelvis"]], "foot_l": at[[c, "foot_l"]]}
		c.flinch.start(row[1], row[0], 1.0, row[2])
		await process_frame
		await process_frame
		var gone := func(b: String) -> float: return (at[[c, b]] - was[b]).dot(row[1])
		check(c.flinch.give() > 0.4, "%s: giving from the first frame" % row[0])
		if row[0] == "head":
			check(gone.call("Head") > 0.05, "his head goes with it (%.2f m)" % gone.call("Head"))
		else:
			check(gone.call("pelvis") > 0.05 and gone.call("pelvis") > gone.call("Head"), "he folds round it: hips %.2f, head %.2f m" % [gone.call("pelvis"), gone.call("Head")])
		check(at[[c, "foot_l"]].distance_to(was.foot_l) < 0.04, "his feet stay (%.3f m)" % at[[c, "foot_l"]].distance_to(was.foot_l))
		await _ticks(50)
		check(c.flinch.give() == 0.0, "and he's himself again")
	for row: Array in [[Vector3(0, 0, -1), 0.3], [Vector3(1, 0, 0), 0.9]]:
		var was: Vector3 = at[[c, "spine_03"]]
		c.hit(c.global_position - row[0] + Vector3(0, 1.2, 0), row[1], {"way": row[0], "zone": "head"})
		c.die(row[0] * 2.0)
		check(c.is_ragdoll(), "down")
		await _ticks(14)
		var went: float = (at[[c, "spine_03"]] - was).dot(row[0])
		check(went > 0.2, "killed by a blow of %.1f, he goes the way it went (%.2f m in a quarter of a second)" % [row[1], went])
		c.revive()
		c.global_position = Vector3.ZERO
		await _ticks(30)
	await _free_fighter(c)
	_hurry(false)


## HUSH pulls the boss's head back against Cain. On main it went inside Cain's own, hair and all, for every boss.
func test_hush_keeps_two_heads() -> void:
	const Kill = preload("res://scripts/kill_scene.gd")
	for size: float in [1.0, 1.28]:
		for kind: String in ["hush"]:
			var a: Node = preload("res://scripts/pews_arena.gd").new()
			root.add_child(a)
			await process_frame
			a.process_mode = Node.PROCESS_MODE_DISABLED
			a.dummy.model.scale = Vector3.ONE * size
			a.debug_defeat()
			var at := _as_drawn([a.hero, a.dummy])
			var k: Node = a.play_kill("CLEAN", kind)
			var near := INF
			var jump := 0.0
			var was: Vector3 = a.hero.model.global_position
			for i in int(float(Kill.LENGTH[kind]) * 30.0):
				k._pose(i / 30.0)
				near = minf(near, at[[a.hero, "Head"]].distance_to(at[[a.dummy, "Head"]]))
				if i > 0:
					jump = maxf(jump, was.distance_to(a.hero.model.global_position))
				was = a.hero.model.global_position
			check(near > 0.28, "%s, size %.2f: a head each (%.2f m apart at the nearest)" % [kind, size, near])
			check(jump < 0.09, "%s, size %.2f: and Cain doesn't jump about to manage it (%.2f m in a frame)" % [kind, size, jump])
			k.skip()
			a.queue_free()
			await process_frame
