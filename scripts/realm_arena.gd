extends "res://scripts/pews_arena.gd"
## A realm built from data (M6, Dec 16 2026): data/realms/<realm_id>.json over
## data/realms/_defaults.json. The room, the minions, the loot and the boss's powers all come from
## that file, so a new realm is a JSON file plus art (BUILD_SPEC: "content is data").
##
## Why it extends the Pews: pews_arena.gd holds the whole tested hunt (stalk, ambush, boss phases,
## CLEAN/BRUTAL, EAT, voice, portal home, save and resume) behind hooks. The Casino overrode those
## hooks in 465 lines of its own; this class overrides them once, from data, for every later realm.
## `"finale": {"desk": [x, y, z], "reach": m}` (Price & Partners): there is no FINISH or EAT. With the boss down a
## ring lights up at his desk; standing there offers PRICE'S DESK (`finale_reached`; game.gd opens the last pick).
##
## The Pews and the Casino keep their own scripts (they work and are tested); they join through the
## registry (scripts/realms.gd).
##
## A boss power is `boss.moves.<name>` with a `kind`:
##   burst   damage to the hero within `radius` of the boss. `hits` + `gap` repeats it.
##   zone    a patch (`at`: "boss" or "hero") that ticks `damage` every `tick` s for `duration` s.
##   heal    the boss heals `heal`; a hit during the wind-up breaks it when `interrupt` is 1.
##   shots   `count` projectiles in a fan of `spread` degrees: `speed`, `range`, `hit_radius`.
##   charge  the boss runs `distance` at `speed` along where the hero stood; contact = `damage`.
##   slam    marks where the hero stands, then hits that spot (`radius`): walk out of the ring.
##   armor   for `duration` s hits on the boss do `scale` of their damage.
##   grab    within `radius`: `damage` to the hero and the boss heals `heal`.
##   counter a stance for the wind-up: strike him and you take `damage` (COUNTER still works).
##   lull    (M8) within `radius`: adds `amount` to the hero's drowsiness (see the lullaby hazard).
##   objection (M8) for `duration` s the hero's specials are void. With a contract clause read
##           (Furfur's cage), LOOPHOLE on the context button throws it out and staggers him.
##
## A hazard is an entry in `hazards` with a `kind` (M7):
##   rockfall  during the fight, every `every` s a ring marks where the hero stands; `delay` s
##             later rock lands there and hurts whoever is under it: you (`damage`), minions
##             (`foe_damage`), the boss (`boss_damage`). Bait them under it.
##   lullaby   (M8) stand still in the fight and drowsiness fills (`rate` a second; moving drains
##             it at `drain`). At 100 you sleep for `sleep` s: no moving, no striking. A hit wakes you.
##   fine_print (M8) discs at `at` (`radius`): specials are void while you stand in one.
##   mirror    props at `at`. SHATTER near one hurts every enemy within `radius` (`foe_damage`,
##             `boss_damage`) and cuts you (`self_damage`). Each mirror breaks once.

const RealmTuning = preload("res://scripts/realm_tuning.gd")

signal finale_reached

const DESK := "PRICE'S DESK"

var realm_id := ""
var config_data := {}            # tests hand a realm in directly; else it is read from data/realms/
var _cfg := {}
var _zones: Array[Dictionary] = []
var _shots: Array[Dictionary] = []
var _charge := {}
var _flurry := {}
var _slam_mark: Node3D
var _slam_at := Vector3.ZERO
var _armor_time := 0.0
var _armor_scale := 1.0
var _stance := false
var _aim := Vector3.FORWARD
# Counters read by tests and the bots.
var moves_done := {}             # kind -> how many times the boss finished that power
var move_hits := {}              # kind -> how many times it hurt the hero
var charge_hits := 0
var stance_punishes := 0
var _rock_t := -1.0                # seconds to the next rockfall mark (-1 = not started)
var _rocks: Array[Dictionary] = []  # marks on the ground waiting to land
var rockfalls := 0               # rockfalls that landed
var rock_hits := {"hero": 0, "foe": 0, "boss": 0}
var _mirrors: Array[Dictionary] = []   # {"node", "at", "cfg", "broken"}
var _near_mirror := -1
var _mirror_dist := INF
var mirrors_shattered := 0
var drowsy := 0.0                # 0..100 (the lullaby)
var asleep := 0.0                # seconds of sleep left
var sleeps := 0
var _zz: Label3D
var _last_pos := Vector3.INF
var void_time := 0.0             # seconds the hero's specials stay void (OBJECTION)
var objections := 0
var loopholes := 0
var specials_voided := 0         # swipes that did nothing because specials were void
var weapons_spawned := 0         # how many realm weapons have appeared (the table and spots cycle)
var _last_weapon := ""
var copies_spawned := 0
var _copy_t := -1.0
var painted := false                # this realm has painted pieces (assets/models/<realm>/)
var _fine: Array[Dictionary] = []   # fine-print discs: {"at", "radius"}
var _void_cue := 0.0


# ---------------------------------------------------------------- data

## Deep merge: `over` wins; dictionaries merge key by key, everything else is replaced.
static func merged(base: Dictionary, over: Dictionary) -> Dictionary:
	var out := base.duplicate(true)
	for k in over:
		if out.has(k) and typeof(out[k]) == TYPE_DICTIONARY and typeof(over[k]) == TYPE_DICTIONARY:
			out[k] = merged(out[k], over[k])
		else:
			out[k] = over[k].duplicate(true) if typeof(over[k]) in [TYPE_DICTIONARY, TYPE_ARRAY] else over[k]
	return out


## The realm's full configuration. Each foe in `foes` also fills the per-kind minion numbers the
## shared foe code reads (`<kind>_hp`, `<kind>_damage`, and any other `<kind>_<key>` override).
static func build_config(data: Dictionary) -> Dictionary:
	var c := merged(GameData.load_json("realms/_defaults"), data)
	c.erase("_why")
	# Mirror copies are foes too: their numbers sit with the other minions' (M9).
	for h: Dictionary in c.hazards:
		if str(h.get("kind", "")) == "mirror" and h.has("copy_hp"):
			c.minions["copy_hp"] = h.copy_hp
			c.minions["copy_damage"] = h.copy_damage
	for foe: Dictionary in c.foes:
		var key := str(foe.kind).to_lower()
		for k in foe:
			if k in ["kind", "at", "tint", "mark"]:
				continue
			c.minions[key + "_" + str(k)] = foe[k]
	# A thin realm file may leave these out (M6 review: a missing voice id broke BRUTAL and EAT).
	if not c.boss.has("id"):
		c.boss.id = str(c.get("id", "boss"))
	if not c.boss.has("phase_hp") or c.boss.phase_hp.is_empty():
		c.boss.phase_hp = [140, 180]
	if not c.voice.has("id"):
		c.voice.id = str(c.boss.id)
	if not c.voice.has("name"):
		c.voice.name = str(c.boss.get("name", c.boss.id)).to_upper()
	if c.boss.move_order.is_empty():
		c.boss.move_order = c.boss.moves.keys()
	return c


func realm_config() -> Dictionary:
	if _cfg.is_empty():
		_cfg = build_config(config_data if not config_data.is_empty() else GameData.load_json("realms/" + realm_id))
	return _cfg


func boss_short() -> String:
	return str(realm_config().boss.get("short", "Boss"))


func boss_tint() -> Color:
	return Color(str(realm_config().boss.tint))


func add_realm_tuning() -> void:
	# The realm's weapons are tuned with it: the same dictionaries the fight reads (not copies).
	var stats := {}
	for wid in rules.config.get("weapons", {}).get("table", []):
		stats[str(wid)] = weapon_data[str(wid)]
	rules.config["weapon_stats"] = stats
	add_child(RealmTuning.new(str(rules.config.get("id", realm_id)), rules.config))


func push_tune() -> void:
	super.push_tune()
	# The weapon in hand (or on the floor) sets durability and the break hit, not the pipe's sliders.
	var wid := _weapon_id()
	if wid != "" and rules != null and not rules.config.get("weapons", {}).is_empty():
		_last_weapon = wid
		combat.durability_max = int(weapon_data[wid].durability) + durability_bonus
		combat.break_mult = float(weapon_data[wid].break_mult)
	if rig != null and rules != null:
		rig.distance = float(rules.config.field.camera_distance)    # the slider writes rules.config
		dummy.model.scale = Vector3.ONE * float(rules.config.boss.get("scale", 1.0))
		var fine_r := float(_hazard("fine_print").get("radius", 0.0))
		for f in _fine:
			var k := fine_r / maxf(float(f.built), 0.01)
			f.node.scale = Vector3(k, 1.0, k)


func default_camera_distance() -> float:
	return float(realm_config().field.camera_distance)


# ---------------------------------------------------------------- the room

func _build_world() -> void:
	var w: Dictionary = realm_config().world
	var low: bool = get_node("/root/Settings").get_value("low_graphics")
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(str(w.background))
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(str(w.ambient))
	e.ambient_light_energy = float(w.ambient_energy)
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-55), deg_to_rad(-35), 0)   # style guide: key light upper left
	sun.light_energy = 1.2
	sun.shadow_enabled = not low
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 22.0
	add_child(sun)
	var s := float(w.size)
	var wall := Color(str(w.wall))
	painted = ResourceLoader.exists("res://assets/models/%s/floor.glb" % realm_id)
	unseen = painted                       # the boxes below are felt; the painted place is what you see
	_box(Vector3(-s, -1, -s), Vector3(s, 0, s), Color(str(w.floor)))
	_box(Vector3(-s, 0, -s - 0.6), Vector3(s, 2.0, -s), wall)
	_box(Vector3(-s - 0.6, 0, -s), Vector3(-s, 2.0, s), wall)
	_box(Vector3(s, 0, -s), Vector3(s + 0.6, 2.0, s), wall)
	_box(Vector3(-s, 0, s), Vector3(s, 0.6, s + 0.6), wall)     # the near wall stays low: the camera looks over it
	# Hand-drawn crack lines (style guide: flat colours, no noisy textures). Placed by a fixed
	# pattern, not the RNG, so the room is the same every visit.
	for i in int(w.cracks):
		var a := float(i) * 2.399963
		var r := s * (0.25 + 0.6 * fmod(float(i) * 0.618034, 1.0))
		var crack := _box(Vector3(-0.025, 0, -0.9), Vector3(0.025, 0.006, 0.9), Color("0d0c0c"), false)
		crack.position = Vector3(cos(a) * r, 0.003, sin(a) * r)
		crack.rotation.y = a * 1.7
	for b: Dictionary in w.boxes:
		var solid: bool = b.get("solid", true) == true
		var node := _box(_v3(b.a), _v3(b.b), Color(str(b.get("color", w.wall))), solid)
		if b.has("name"):
			node.name = str(b.name)
	unseen = false
	if painted:
		_paint_place(realm_id)
	for l: Dictionary in w.get("labels", []):
		_prop_label(str(l.text), _v3(l.at))


func _prop_label(text: String, at: Vector3) -> void:
	var label := UI.letter(Label3D.new())
	label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	label.text = text
	label.font_size = 44
	label.outline_size = 12
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position = at
	label.add_to_group("place_name")
	add_child(label)


func _ready() -> void:
	super._ready()
	name = "RealmArena_" + str(rules.config.get("id", realm_id))
	rig.distance = default_camera_distance()
	rig.snap()
	_build_boss_prop()
	# Bulk is part of a silhouette (Rook). Only the drawn model grows; the collider stays.
	dummy.model.scale = Vector3.ONE * float(rules.config.boss.get("scale", 1.0))
	# The HP bar and the warning ride above the head, whatever his size, and clear of each other
	# (the two-line warning sat on the bar in the first render).
	var tall := float(rules.config.boss.get("scale", 1.0))
	_boss_bar.position.y = 2.15 * tall
	_warn.position.y = 2.15 * tall + 0.5
	_build_hazards()
	_spawn_realm_weapon()


## The halo is Vesper's silhouette; other bosses get their own prop from data.
func _build_occult_halo() -> void:
	pass


## A boss reads from its outline alone (style guide): a few flat-coloured boxes on a bone.
## `boss.prop`: [{"bone": "Head", "a": [..], "b": [..], "color": "hex"}]. Placeholder art, swappable.
func _build_boss_prop() -> void:
	if boss_body != null:
		return                             # a painted boss wears his own things (data/people.json)
	for part: Dictionary in rules.config.boss.get("prop", []):
		var att := BoneAttachment3D.new()
		att.bone_name = str(part.get("bone", "Head"))
		dummy.skeleton.add_child(att)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		var a := _v3(part.a)
		var b := _v3(part.b)
		bm.size = (b - a).abs()
		mi.mesh = bm
		mi.position = (a + b) * 0.5
		mi.material_override = _toon(Color(str(part.get("color", "2b2a2e"))))
		att.add_child(mi)


func spawn_realm_foes() -> void:
	for foe: Dictionary in rules.config.foes:
		_spawn_foe(str(foe.kind), _v3(foe.at), Color(str(foe.get("tint", "a84c42"))), float(foe.hp))
		# A flat repaint, like the boss gets. Why (Dec 16 render): a tint only multiplies the shared
		# model's orange, so a pale duelist still came out orange. Flat colour is the style guide's rule.
		var actor: Character3D = _foes[-1].actor
		if not actor.skeleton.has_node("PaintedBody"):
			actor._mats = Character3D.apply_toon(actor.model, actor.tint, actor.rim, actor.outline_px)
		if foe.has("mark"):
			_foes[-1].warn.text = str(foe.mark)


func _spawn_realm_props() -> void:
	var accent := Color(str(rules.config.world.accent))
	for item: Dictionary in rules.config.loot:
		var at := _v3(rules.config.field.loot_at.get(str(item.id), [0, 0.12, 0]))
		var prop: Node3D
		if painted:
			prop = _painted_loot(realm_id + "/" + str(item.id), at + Vector3(0, 0.01, 0), at - Vector3(0, 0.1, 0))
		else:
			prop = _box(at - Vector3(0.22, 0.1, 0.22), at + Vector3(0.22, 0.12, 0.22), accent, false)
		prop.name = str(item.id)
		prop.set_meta("loot_id", item.id)
		_loot_nodes.append(prop)
	_nearest_plate = null


# ---------------------------------------------------------------- improvised weapons (M9)

## The realm's own weapon lies in the room instead of the training pipe. Which one, and where the
## next one turns up after a break, follow the realm file's `weapons` table in order.
func _spawn_realm_weapon() -> void:
	var w: Dictionary = rules.config.get("weapons", {})
	var table: Array = w.get("table", [])
	if table.is_empty():
		return
	var id := str(table[weapons_spawned % table.size()])
	var spots: Array = w.get("spots", [])
	_spawn_pickup(id)
	if not spots.is_empty():
		_pickup.position = _v3(spots[weapons_spawned % spots.size()])
	weapons_spawned += 1


func _weapon_id() -> String:
	if combat.weapon != "":
		return combat.weapon
	return str(_pickup.get_meta("weapon")) if _pickup != null else ""


func _break_weapon() -> void:
	var broke := combat.weapon if combat.weapon != "" else _last_weapon
	if _held != null:
		get_node("/root/Feel").burst(_held.global_position, 1.0, self)
		_held.queue_free()
		_held = null
	get_node("/root/Audio").sfx("hit_heavy", 0.7)
	get_node("/root/Subs").cue("[%s breaks]" % str(weapon_data.get(broke, {}).get("name", "weapon")).to_lower())
	weapon_changed.emit("", 0)
	_spawn_realm_weapon()               # another one, somewhere else in the room: go and get it


# ---------------------------------------------------------------- hazards

func _hazard(kind: String) -> Dictionary:
	for h: Dictionary in rules.config.hazards:
		if str(h.get("kind", "")) == kind:
			return h
	return {}


func _build_hazards() -> void:
	var fine := _hazard("fine_print")
	for spot in fine.get("at", []):
		var at := _v3(spot)
		at.y = 0.0
		var disc := _disc(at, float(fine.radius), Color(str(rules.config.world.accent)))
		disc.name = "FinePrint%d" % _fine.size()
		# Faint: it is a floor marking, not the brightest thing on screen (style guide).
		((disc as MeshInstance3D).material_override as StandardMaterial3D).albedo_color.a = 0.22
		if painted:
			((disc as MeshInstance3D).material_override as StandardMaterial3D).albedo_color.a = 0.05
			var writing := PaintedRoom.piece(realm_id + "/fine", {"amb": 0.3, "amb_up": "dce6f0", "amb_dn": "dce6f0", "gain": 0.6})
			writing.position.y = -0.02
			writing.scale = Vector3(float(fine.radius) / 1.9, 1.0, float(fine.radius) / 1.9)
			disc.add_child(writing)
		_prop_label("§ FINE PRINT", at + Vector3(0, 0.6, 0))
		_fine.append({"at": at, "radius": float(fine.radius), "node": disc, "built": float(fine.radius)})
	var mirror := _hazard("mirror")
	for spot in mirror.get("at", []):
		var at := _v3(spot)
		# A tall pale pane against the wall, with a dark frame: reads as a mirror from above.
		var node := Node3D.new()
		node.name = "Mirror%d" % _mirrors.size()
		node.position = at
		add_child(node)
		var along_x: bool = absf(at.x) < absf(at.z)        # which wall it hangs on
		var half := Vector3(0.8, 0, 0.06) if along_x else Vector3(0.06, 0, 0.8)
		var frame := _box(at - half * 1.15, at + half * 1.15 + Vector3(0, 2.2, 0), Color("2b2233"), false)
		var glass := _box(at - half, at + half + Vector3(0, 2.0, 0), Color("cdbfe6"), false)
		glass.name = "Glass%d" % _mirrors.size()
		for part in [frame, glass]:
			remove_child(part)
			node.add_child(part)
			part.position -= at
		if painted:
			frame.visible = false
			(glass as MeshInstance3D).mesh = null
			var turn := (0.0 if at.z < 0.0 else PI) if along_x else (PI / 2.0 if at.x < 0.0 else -PI / 2.0)
			var gilt := PaintedRoom.piece(realm_id + "/mirror", PROP_PAINT)
			gilt.rotation.y = turn
			node.add_child(gilt)
			var pane := PaintedRoom.piece(realm_id + "/glass", {"amb": 0.9, "amb_up": "c8c4e0", "amb_dn": "6a6480"})
			pane.rotation.y = turn
			pane.position.y = -glass.position.y
			glass.add_child(pane)
		_prop_label("◇ MIRROR", at + Vector3(0, 2.5, 0))
		_mirrors.append({"node": node, "glass": glass, "at": at, "broken": false})


## True while a swipe special would do nothing: an OBJECTION is in force, or the hero stands on
## fine print.
func specials_void() -> bool:
	if void_time > 0.0:
		return true
	var radius := float(_hazard("fine_print").get("radius", 0.0))      # read live: the TUNE slider acts (M8 review)
	for f in _fine:
		if Vector2(hero.global_position.x - f.at.x, hero.global_position.z - f.at.z).length() < radius:
			return true
	return false


func _special_move(dir: String) -> Dictionary:
	if encounter_started and not boss_defeated and specials_void():
		specials_voided += 1
		if _void_cue <= 0.0:
			_void_cue = 1.5
			get_node("/root/Subs").cue("[void: no specials here]" if void_time <= 0.0 else "[void: objection sustained]")
		return {}
	return super._special_move(dir)


## Asleep: no strikes. (The stick is zeroed in _process.)
func _input_move(q: Dictionary) -> void:
	if asleep > 0.0:
		return
	super._input_move(q)


func loophole_ready() -> bool:
	if not encounter_started or boss_defeated or hero.dead:
		return false
	var prof := get_node_or_null("/root/Profile")
	if prof == null or int(prof.data.get("clauses_read", 0)) < 1:
		return false
	return void_time > 0.0 or (_kind() == "objection" and _boss_telegraph > 0.0)


## A clause you read in Furfur's cage, thrown back at Price: the objection is out and he reels.
func use_loophole() -> bool:
	if not loophole_ready():
		return false
	loopholes += 1
	var data: Dictionary = {}
	for m in rules.config.boss.moves:
		if str(rules.config.boss.moves[m].get("kind", "")) == "objection":
			data = rules.config.boss.moves[m]
	void_time = 0.0
	if _boss_telegraph > 0.0:
		_cancel_boss_attack()
	dummy.act("hit_chest")
	get_node("/root/Subs").cue("[LOOPHOLE: objection overruled]")
	_damage_dummy({"damage": float(data.get("loophole_damage", 20)), "kind": "hazard"})
	return true


## A hit wakes you, and clears the drowsiness with it. Why (M8 review): only the sleep timer was
## cleared, drowsiness stayed at 100, and the next frame put the hero straight back to sleep, so
## two grubs could keep him asleep until he died.
func _wake() -> void:
	if asleep > 0.0:
		drowsy = 0.0
		get_node("/root/Subs").cue("[the pain wakes you]")
	asleep = 0.0


## Asleep means asleep: no roll, no counter, no context action either (M8 review).
func dodge() -> void:
	if asleep <= 0.0:
		super.dodge()


func dodge_toward(v: Vector2) -> void:
	if asleep <= 0.0:
		super.dodge_toward(v)


func counter() -> void:
	if asleep <= 0.0:
		super.counter()


func counter_ready() -> bool:
	return asleep <= 0.0 and super.counter_ready()


func _tick_sleep(dt: float) -> void:
	void_time = maxf(0.0, void_time - dt)
	_void_cue = maxf(0.0, _void_cue - dt)
	var lull := _hazard("lullaby")
	var fighting := encounter_started and not boss_defeated and not hero.dead
	if not fighting:
		drowsy = 0.0
		asleep = 0.0
	elif asleep > 0.0:
		asleep -= dt
		if asleep <= 0.0:
			drowsy = 0.0
			get_node("/root/Subs").cue("[you wake]")
	else:
		var moved := 0.0 if _last_pos == Vector3.INF else Vector2(hero.global_position.x - _last_pos.x, hero.global_position.z - _last_pos.z).length() / maxf(dt, 0.0001)
		if not lull.is_empty():
			if moved < float(lull.get("still_speed", 0.6)):
				drowsy = minf(100.0, drowsy + float(lull.rate) * dt)
			else:
				drowsy = maxf(0.0, drowsy - float(lull.drain) * dt)
		elif drowsy > 0.0 and moved >= 0.6:
			drowsy = maxf(0.0, drowsy - 12.0 * dt)
		if drowsy >= 100.0:
			sleeps += 1
			asleep = float(lull.get("sleep", 2.5)) if not lull.is_empty() else 2.5
			get_node("/root/Subs").cue("[you fall asleep]")
	_last_pos = hero.global_position
	if _zz == null:
		_zz = Label3D.new()
		_zz.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_zz.font_size = 80
		_zz.outline_size = 24
		_zz.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_zz.no_depth_test = true
		_zz.position = Vector3(0, 2.3, 0)
		hero.add_child(_zz)
	_zz.visible = asleep > 0.0 or drowsy >= 50.0
	_zz.text = "Zzz" if asleep > 0.0 else "z"
	if asleep > 0.0:
		hero.move_input = Vector2.ZERO


func _tick_hazards(dt: float) -> void:
	_tick_sleep(dt)
	_near_mirror = -1
	var mirror := _hazard("mirror")
	if not mirror.is_empty() and encounter_started and not boss_defeated and not hero.dead:
		var best := float(rules.config.field.interact_radius) + 0.6
		for i in _mirrors.size():
			if _mirrors[i].broken:
				continue
			var d := Vector2(hero.global_position.x - _mirrors[i].at.x, hero.global_position.z - _mirrors[i].at.z).length()
			if d < best:
				best = d
				_near_mirror = i
				_mirror_dist = d
	_tick_copies(dt, mirror)
	var rock := _hazard("rockfall")
	if rock.is_empty():
		return
	if not encounter_started or boss_defeated or hero.dead:
		for r in _rocks:
			if is_instance_valid(r.node):
				r.node.queue_free()
		_rocks.clear()
		return
	if _rock_t < 0.0:
		_rock_t = float(rock.every)
	# Land the marks already down first, so a new mark always gets its full warning.
	for i in range(_rocks.size() - 1, -1, -1):
		var r: Dictionary = _rocks[i]
		r.left = float(r.left) - dt
		if r.left <= 0.0:
			r.node.queue_free()
			_rocks.remove_at(i)
			_land_rock(r.at, rock)
	_rock_t -= dt
	if _rock_t <= 0.0:
		_rock_t = float(rock.every)
		var at := hero.global_position
		at.y = 0.0
		var mark := _disc(at, float(rock.radius), UI.key("bad"))
		mark.name = "RockMark"
		_rocks.append({"node": mark, "at": at, "left": float(rock.delay)})
		get_node("/root/Subs").cue("[rock groans overhead: move]")


## Mirror copies of the hero (M9): in the fight one steps out of an unbroken mirror every
## `copy_every` seconds, while fewer than `max_copies` are alive. Shatter its mirror and it dies.
func _tick_copies(dt: float, mirror: Dictionary) -> void:
	if mirror.is_empty() or float(mirror.get("copy_every", 0.0)) <= 0.0:
		return
	if not encounter_started or boss_defeated or hero.dead:
		return
	if _copy_t < 0.0:
		_copy_t = float(mirror.copy_every)
	_copy_t -= dt
	if _copy_t > 0.0:
		return
	_copy_t = float(mirror.copy_every)
	var alive := 0
	for foe in _foes:
		if foe.kind == "Copy" and not foe.dead:
			alive += 1
	var whole: Array[int] = []
	for i in _mirrors.size():
		if not _mirrors[i].broken:
			whole.append(i)
	if alive >= int(mirror.get("max_copies", 2)) or whole.is_empty():
		return
	var from: int = whole[copies_spawned % whole.size()]
	var at: Vector3 = _mirrors[from].at
	var out := at + Vector3(1.2 if at.x < 0.0 else -1.2, 0, 0)
	_spawn_foe("Copy", out, Color("eeeae0"), float(rules.config.minions.copy_hp))
	var actor: Character3D = _foes[-1].actor
	if not actor.skeleton.has_node("PaintedBody"):
		actor._mats = Character3D.apply_toon(actor.model, actor.tint, actor.rim, actor.outline_px)
	_foes[-1].warn.text = "◇"
	_foes[-1]["mirror"] = from
	_foes[-1].aggro = true
	copies_spawned += 1
	get_node("/root/Subs").cue("[your reflection steps out of the mirror]")


## Rock lands: everyone under it is hurt, whichever side they are on.
func _land_rock(at: Vector3, rock: Dictionary) -> void:
	rockfalls += 1
	var radius := float(rock.radius)
	get_node("/root/Feel").impact(at + Vector3(0, 0.3, 0), 0.9, self)
	get_node("/root/Subs").cue("[rockfall]")
	var rubble: Node3D
	if painted:
		rubble = PaintedRoom.piece(realm_id + "/rubble", PROP_PAINT)
		add_child(rubble)
		rubble.position = at
	else:
		rubble = _box(Vector3(-0.5, 0, -0.4), Vector3(0.5, 0.35, 0.4), Color("4a433d"), false)
		rubble.position = at + Vector3(0, 0.17, 0)
	var tw := create_tween()
	tw.tween_interval(2.5)
	tw.tween_callback(rubble.queue_free)
	if Vector2(hero.global_position.x - at.x, hero.global_position.z - at.z).length() < radius:
		if _hurt("rockfall", int(rock.damage), at, 0.8):
			rock_hits.hero += 1
	for i in _foes.size():
		if _foes[i].dead:
			continue
		var fp: Vector3 = _foes[i].actor.global_position
		if Vector2(fp.x - at.x, fp.z - at.z).length() < radius:
			rock_hits.foe += 1
			_foes[i].actor.hit(at + Vector3(0, 1.2, 0), 0.8)
			_damage_foe(i, float(rock.foe_damage))
	if not dummy.dead and Vector2(dummy.global_position.x - at.x, dummy.global_position.z - at.z).length() < radius:
		rock_hits.boss += 1
		dummy.hit(at + Vector3(0, 1.2, 0), 0.6)
		_damage_dummy({"damage": float(rock.get("boss_damage", 0)), "kind": "hazard"})


## SHATTER: every enemy near the mirror is cut, and so are you.
func shatter_mirror(i: int) -> bool:
	if i < 0 or i >= _mirrors.size() or _mirrors[i].broken:
		return false
	var mirror := _hazard("mirror")
	var m: Dictionary = _mirrors[i]
	m.broken = true
	_mirrors[i] = m
	mirrors_shattered += 1
	if is_instance_valid(m.glass):
		m.glass.queue_free()
	get_node("/root/Feel").burst(m.at + Vector3(0, 1.2, 0), 1.0, self)
	get_node("/root/Audio").sfx("hit_heavy", 1.3)
	get_node("/root/Subs").cue("[mirror shatters]")
	var radius := float(mirror.radius)
	for f in _foes.size():
		if _foes[f].dead:
			continue
		if int(_foes[f].get("mirror", -1)) == i:
			kill_foe(f)                 # its mirror is gone, and so is it
			continue
		var fp: Vector3 = _foes[f].actor.global_position
		if Vector2(fp.x - m.at.x, fp.z - m.at.z).length() < radius:
			_foes[f].actor.hit(m.at + Vector3(0, 1.2, 0), 0.6)
			_damage_foe(f, float(mirror.foe_damage))
	if encounter_started and not dummy.dead and Vector2(dummy.global_position.x - m.at.x, dummy.global_position.z - m.at.z).length() < radius:
		dummy.hit(m.at + Vector3(0, 1.2, 0), 0.5)
		_damage_dummy({"damage": float(mirror.get("boss_damage", 0)), "kind": "hazard"})
	# The cut that wins the fight can't also kill you (M7 review).
	if not boss_defeated:
		_hurt("mirror", int(mirror.self_damage), m.at, 0.2)
	return true


## The last boss is down and only the desk is left.
func at_the_end() -> bool:
	return rules != null and boss_defeated and rules.config.has("finale")


func at_desk() -> bool:
	var to := _v3(rules.config.finale.desk) - hero.global_position
	return Vector2(to.x, to.z).length() <= float(rules.config.finale.reach)


## Where to go when there's nothing left to fight (the full-run bot walks here).
func objective_position() -> Variant:
	return _v3(rules.config.finale.desk) if at_the_end() else null


## The ring at his desk: "stand here", like the lair's stations. Comes up when he goes down, and on a save made after.
func _light_desk() -> void:
	if not at_the_end() or has_node("DeskRing"):
		return
	var ring := Paint.ground("loop", 0.8, Color("e8a33d"))
	ring.name = "DeskRing"
	add_child(ring)
	ring.position = _v3(rules.config.finale.desk) + Vector3(0, 0.03, 0)
	var l := UI.letter(Label3D.new())
	l.name = "DeskSign"
	l.text = DESK
	l.font_size = 60
	l.outline_size = 18
	l.modulate = UI.key("warn")
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.add_to_group("place_name")
	l.add_to_group("place_first")
	add_child(l)
	l.position = _v3(rules.config.finale.desk) + Vector3(0, 2.6, 0)


func context_label() -> String:
	if in_kill_scene():
		return ""
	if hero.dead or asleep > 0.0:
		return ""                      # nothing is offered to a corpse (M7 review) or a sleeper (M8 review)
	if at_the_end():
		return DESK if at_desk() else ""
	if loophole_ready():
		return "LOOPHOLE"
	var base := super.context_label()
	# Fight offers (TAKEDOWN, FINISHER, PICK UP) and the hunt's own steps come first.
	# Next to loot and a mirror at once, the nearer one gets the button (M7 review).
	if _near_mirror >= 0 and (base == "" or (base == "SCAVENGE" and _nearest_loot != null
			and _mirror_dist < hero.global_position.distance_to(_nearest_loot.global_position))):
		return "SHATTER"
	return base


func context_action() -> void:
	if context_label() == DESK:
		finale_reached.emit()
		return
	if context_label() == "LOOPHOLE":
		use_loophole()
		return
	if context_label() == "SHATTER":
		shatter_mirror(_near_mirror)
		return
	super.context_action()


## Ground that is about to hurt: lingering zones, a slam mark, rockfall marks. The full-run bot
## steps out of these; a future on-screen warning can read the same list.
func danger_spots() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for z in _zones:
		out.append({"at": z.at, "radius": float(z.radius)})
	if _slam_mark != null and _boss_telegraph > 0.0:
		out.append({"at": _slam_at, "radius": float(_move_data(_boss_move).get("radius", 2.0))})
	var rock := _hazard("rockfall")
	for r in _rocks:
		out.append({"at": r.at, "radius": float(rock.get("radius", 2.0))})
	return out


func save_state() -> Dictionary:
	var state := super.save_state()
	state["mirrors_broken"] = range(_mirrors.size()).filter(func(i): return _mirrors[i].broken)
	return state


func restore_state(state: Dictionary) -> void:
	if state.is_empty():
		return
	super.restore_state(state)
	for v in state.get("mirrors_broken", []):
		var i := int(v)
		if i >= 0 and i < _mirrors.size():
			_mirrors[i].broken = true
			if is_instance_valid(_mirrors[i].glass):
				_mirrors[i].glass.queue_free()


func _on_minion_hit(damage: int) -> void:
	super._on_minion_hit(damage)
	_wake()


func _windup_cue(kind: String) -> String:
	return "[%s winds up]" % kind.to_lower().replace("_", " ")


func status_text() -> String:
	if rules == null:
		return ""
	var who := boss_short().to_upper()
	if portal_ready:
		return "RETURN HOME"
	if at_the_end():
		return "HE'S DOWN. GO TO HIS DESK."
	var extra := ""
	if asleep > 0.0:
		extra = "\nASLEEP"
	elif drowsy >= 1.0:
		extra = "\nDROWSY %d%%: KEEP MOVING" % int(drowsy)
	if encounter_started and not boss_defeated and specials_void():
		extra += "\n§ SPECIALS VOID"
	if not encounter_started:
		return "GOAL: HUNT %s  STUDY %d%%" % [who, int(round(rules.studied))]
	return "%s  PHASE %d  %d HP%s" % [who, rules.boss_phase, int(round(rules.boss_hp)), extra]


## DEV MENU SKIP LEVEL: the boss goes down through every phase he has (the Pews' version knew two).
func debug_defeat() -> void:
	encounter_started = true
	rules.engaged = true
	var guard := 0
	while not boss_defeated and guard < 8:
		guard += 1
		dummy_hp = 0.0
		_ko({})


# ---------------------------------------------------------------- the boss's powers

func _move_data(move_name: String) -> Dictionary:
	return rules.config.boss.moves.get(move_name, {})


func _kind() -> String:
	return str(_move_data(_boss_move).get("kind", ""))


## Which powers a phase uses: `boss.phase_moves` (one list per phase) or `move_order` for all.
func _move_list() -> Array:
	var by_phase: Array = rules.config.boss.get("phase_moves", [])
	if rules.boss_phase - 1 < by_phase.size():
		return by_phase[rules.boss_phase - 1]
	return rules.config.boss.move_order


func _begin_boss_move() -> void:
	var names := _move_list()
	if names.is_empty():
		_boss_cd = 2.0
		return
	_boss_move = str(names[_boss_move_index % names.size()])
	_boss_move_index += 1
	var data := _move_data(_boss_move)
	var kind := str(data.get("kind", "burst"))
	_boss_telegraph = maxf(float(rules.config.boss.min_telegraph), float(data.get("telegraph", 0.8)))
	var to := hero.global_position - dummy.global_position
	to.y = 0.0
	_aim = to.normalized() if to.length() > 0.01 else Vector3(sin(dummy.heading), 0, cos(dummy.heading))
	_stance = kind == "counter"
	# A shape and a word, never colour alone (colourblind rule): "+" heals, "◆" is a stance,
	# "▼" marks the ground, "!" is everything else.
	var healing := kind == "heal"
	# The shape sits on its own line above the name, so a long name ("BATTERING RAM") stays on
	# screen at phone width (it ran off the left edge in the first render, Dec 16).
	_warn.text = "+ HEALING" if healing else ("◆" if _stance else "▼" if kind == "slam" else "§" if kind == "objection" else "!") + "\n" + str(data.get("label", _boss_move.replace("_", " "))).to_upper()
	_warn.font_size = 90 if healing else (76 if _warn.text.length() <= 10 else 62)
	_warn.modulate = UI.key("good") if healing else UI.key("bad")
	_warn.visible = true
	if kind == "slam":
		_slam_at = hero.global_position
		_slam_at.y = 0.0
		_show_slam(float(data.get("radius", 2.0)))
	get_node("/root/Audio").sfx("whoosh", 0.8)
	if healing:
		get_node("/root/Subs").cue(Realms.said(boss_short(), "[%s starts healing: hit {him}]" % boss_short()))
	elif _stance:
		get_node("/root/Subs").cue("[%s takes a stance: don't strike]" % boss_short())
	else:
		get_node("/root/Subs").cue("[%s prepares %s]" % [boss_short(), _boss_move.replace("_", " ")])


func _execute_boss_move() -> void:
	_warn.visible = false
	_stance = false
	var data := _move_data(_boss_move)
	var kind := str(data.get("kind", "burst"))
	dummy.act("enemy_swing")
	match kind:
		"burst":
			_burst(data)
			if int(data.get("hits", 1)) > 1:
				_flurry = {"left": int(data.hits) - 1, "gap": float(data.get("gap", 0.25)), "t": float(data.get("gap", 0.25)), "data": data}
		"zone":
			var at: Vector3 = hero.global_position if str(data.get("at", "boss")) == "hero" else dummy.global_position
			at.y = 0.0
			_zones.append({"node": _disc(at, float(data.radius), Color("302b3d")), "at": at, "radius": float(data.radius),
				"left": float(data.duration), "tick": float(data.get("tick", 1.0)), "t": float(data.get("first_tick", 0.5)),
				"damage": int(data.damage), "kind": kind})
		"heal":
			var healed := rules.heal_boss(float(data.get("heal", 18)))
			hands_healed = healed
			dummy_hp = rules.boss_hp
			get_node("/root/Subs").cue("[%s heals %d]" % [boss_short(), int(healed)])
			_pop_heal(healed)
		"shots":
			var count := int(data.get("count", 3))
			for i in count:
				var offset := (float(i) - float(count - 1) / 2.0)
				var dir := _aim.rotated(Vector3.UP, deg_to_rad(float(data.get("spread", 15.0))) * offset)
				var node := _box(Vector3(-0.15, 0, -0.15), Vector3(0.15, 0.3, 0.15), Color(str(rules.config.world.accent)), false)
				node.position = dummy.global_position + Vector3(0, 0.6, 0)
				_shots.append({"node": node, "dir": dir, "left": float(data.get("range", 8.0)), "speed": float(data.get("speed", 6.0)),
					"hit_radius": float(data.get("hit_radius", 0.6)), "damage": int(data.damage)})
		"charge":
			_charge = {"dir": _aim, "left": float(data.get("distance", 6.0)), "speed": float(data.get("speed", 9.0)),
				"hit_radius": float(data.get("hit_radius", 1.2)), "damage": int(data.damage), "hit": false}
			dummy.strike = _boss_strike()
			if dummy.strike.get("run", false):
				dummy.hide_swing("enemy_swing")
		"slam":
			_hide_slam()
			var flat := hero.global_position - _slam_at
			flat.y = 0.0
			if flat.length() < float(data.get("radius", 2.0)):
				_hurt(kind, int(data.damage), _slam_at)
			get_node("/root/Feel").impact(_slam_at + Vector3(0, 0.2, 0), 0.8, self)
		"armor":
			_armor_time = float(data.get("duration", 4.0))
			_armor_scale = float(data.get("scale", 0.4))
			get_node("/root/Subs").cue("[%s hardens: hits do less]" % boss_short())
		"grab":
			if _flat_dist(dummy) < float(data.get("radius", 2.0)):
				if _hurt(kind, int(data.damage), dummy.global_position):
					var healed := rules.heal_boss(float(data.get("heal", 0)))
					dummy_hp = rules.boss_hp
					_pop_heal(healed)
		"counter":
			pass                       # the stance was the wind-up; it ends here
		"lull":
			if _flat_dist(dummy) < float(data.get("radius", 5.0)):
				drowsy = minf(100.0, drowsy + float(data.get("amount", 40.0)))
				get_node("/root/Subs").cue("[the lullaby pulls at you: keep moving]")
		"objection":
			objections += 1
			void_time = float(data.get("duration", 5.0))
			get_node("/root/Subs").cue("[OBJECTION: your specials are void]")
	moves_done[kind] = int(moves_done.get(kind, 0)) + 1
	_boss_cd = _cooldown_of(data)


func _burst(data: Dictionary) -> void:
	if _flat_dist(dummy) < float(data.get("radius", 3.0)):
		_hurt("burst", int(data.get("damage", 10)), dummy.global_position)


## Boss damage to the hero, counted per power so tests and the bots can see what landed.
func _hurt(kind: String, amount: int, from: Vector3, power := 0.5) -> bool:
	if not _damage_hero(amount, from, power):
		return false
	_wake()                            # a hit wakes you
	move_hits[kind] = int(move_hits.get(kind, 0)) + 1
	return true


func _disc(at: Vector3, radius: float, c: Color) -> Node3D:
	var mi := Paint.ground("mark", radius, Color(c.r, c.g, c.b, 0.92))
	mi.position = at + Vector3(0, 0.04, 0)
	add_child(mi)
	return mi


func _show_slam(radius: float) -> void:
	_hide_slam()
	_slam_mark = _disc(_slam_at, radius, UI.key("bad"))
	_slam_mark.name = "SlamMark"


func _hide_slam() -> void:
	if _slam_mark != null and is_instance_valid(_slam_mark):
		_slam_mark.queue_free()
	_slam_mark = null


func _cancel_boss_attack() -> void:
	dummy.stop_act("enemy_swing")              # no super() here, so the early swing is stopped here too
	# The base reads moves[_boss_move] for the cooldown; a cancel with nothing winding up is a no-op.
	if _boss_telegraph > 0.0 and not _move_data(_boss_move).is_empty():
		_boss_cd = _cooldown_of(_move_data(_boss_move))
	_boss_telegraph = 0.0
	_boss_move = ""
	_stance = false
	_hide_slam()
	_warn.visible = false


## A phase break or the kill clears everything the boss had in the air.
func _clear_flock() -> void:
	super._clear_flock()
	for z in _zones:
		if is_instance_valid(z.node):
			z.node.queue_free()
	_zones.clear()
	for s in _shots:
		if is_instance_valid(s.node):
			s.node.queue_free()
	_shots.clear()
	_charge = {}
	dummy.hang = false
	dummy.run_shown = 0.0
	if not _flurry.is_empty():
		dummy.stop_act("enemy_swing")          # the flurry's next blow may have started already
	_flurry = {}
	_armor_time = 0.0
	_hide_slam()


func break_heal() -> bool:
	if _kind() != "heal" or _boss_telegraph <= 0.0 or int(_move_data(_boss_move).get("interrupt", 1)) <= 0:
		return false
	_cancel_boss_attack()
	heals_broken += 1
	get_node("/root/Subs").cue(Realms.said(boss_short(), "[you break {his} healing]"))
	return true


## A heal set to unbreakable can't be countered either; everything else can.
func _counter_threat() -> Character3D:
	if _kind() == "heal" and int(_move_data(_boss_move).get("interrupt", 1)) <= 0:
		var saved := _boss_telegraph
		_boss_telegraph = 0.0
		var t := super._counter_threat()
		_boss_telegraph = saved
		return t
	return super._counter_threat()


func _boss_pursue(dt: float) -> void:
	if not _charge.is_empty():
		dummy.move_input = Vector2.ZERO
		return
	super._boss_pursue(dt)


func _damage_dummy(r: Dictionary) -> void:
	# A dead hero wins nothing: a rock that kills you can't also finish the boss (M7 review).
	if not encounter_started or boss_defeated or hero.dead or r.get("missed", false):
		return
	# The stance: strike him during the wind-up and you take it instead. COUNTER is the answer.
	# TAKEDOWN and FINISHER are earned and go through (their i-frames swallowed the punish, so the
	# move was spent for nothing: M7 review).
	if _stance and _boss_telegraph > 0.0 and not r.get("kind", "") in ["counter", "hazard", "takedown", "finisher"]:
		stance_punishes += 1
		_hurt("counter", int(_move_data(_boss_move).get("damage", 12)), dummy.global_position)
		_cancel_boss_attack()
		return
	if _armor_time > 0.0:
		r = r.duplicate()
		r.damage = float(r.damage) * _armor_scale
	super._damage_dummy(r)


func _process(dt: float) -> void:
	super._process(dt)
	_tick_powers(dt)
	_tick_hazards(dt)
	_light_desk()


## Looks only. Ines flies in behind the point and it stays out; Rook runs and drops his shoulder for the last stride.
## Either is drawn in front of Cain, not inside him, wherever the charge carries the body the rules know.
func _show_charge() -> void:
	var s: Dictionary = dummy.strike
	var d := _flat_dist(dummy)
	dummy.hang = bool(s.get("hang", false))
	if s.get("run", false):
		var eta := (d - float(_charge.hit_radius)) / float(_charge.speed)
		var ahead: bool = _charge.dir.dot(hero.global_position - dummy.global_position) > 0.0
		dummy.run_shown = 6.0
		if not _charge.hit and ahead and eta < 0.2:
			dummy.show_late("enemy_swing", eta, hero)
	if d < float(s.gap[1]) + 1.0 and not hero.dead:
		dummy.stand_off(hero, float(s.gap[0]), INF, 0.03, float(s.get("most", 0.45)))


## Everything a power leaves in the air: flurries, zones, shots, the charge, armor.
func _tick_powers(dt: float) -> void:
	if hero.dead or boss_defeated:
		if not (_zones.is_empty() and _shots.is_empty() and _charge.is_empty()):
			_clear_flock()
		return
	_armor_time = maxf(0.0, _armor_time - dt)
	if not _flurry.is_empty():
		_flurry.t = float(_flurry.t) - dt
		_wind_up_at_hero(dummy, _boss_strike(int(_flurry.left)), float(_flurry.t))
		if _flurry.t <= 0.0:
			dummy.act("enemy_swing")
			_burst(_flurry.data)
			_flurry.left = int(_flurry.left) - 1
			_flurry.t = float(_flurry.gap)
			if _flurry.left <= 0:
				_flurry = {}
	for i in range(_zones.size() - 1, -1, -1):
		var z: Dictionary = _zones[i]
		z.left = float(z.left) - dt
		z.t = float(z.t) - dt
		if z.t <= 0.0:
			z.t = float(z.tick)
			var flat: Vector3 = hero.global_position - z.at
			flat.y = 0.0
			if flat.length() < float(z.radius):
				_hurt("zone", int(z.damage), z.at, 0.0)
		if z.left <= 0.0:
			z.node.queue_free()
			_zones.remove_at(i)
	for i in range(_shots.size() - 1, -1, -1):
		var s: Dictionary = _shots[i]
		var step := float(s.speed) * dt
		s.node.position += s.dir * step
		s.left = float(s.left) - step
		var d: Vector3 = s.node.position - hero.global_position
		d.y = 0.0
		if d.length() < float(s.hit_radius):
			_hurt("shots", int(s.damage), s.node.position)
			s.left = 0.0
		if s.left <= 0.0:
			s.node.queue_free()
			_shots.remove_at(i)
	if not _charge.is_empty():
		var step := minf(float(_charge.speed) * dt, float(_charge.left))
		var lim := float(rules.config.world.size) - 0.7
		var p: Vector3 = dummy.position + _charge.dir * step
		p.x = clampf(p.x, -lim, lim)
		p.z = clampf(p.z, -lim, lim)
		dummy.position = p
		dummy.heading = atan2(_charge.dir.x, _charge.dir.z)
		dummy.model.rotation.y = dummy.heading
		_charge.left = float(_charge.left) - step
		_show_charge()
		if not _charge.hit and _flat_dist(dummy) < float(_charge.hit_radius):
			_charge.hit = true
			if _hurt("charge", int(_charge.damage), dummy.global_position, 0.9):
				charge_hits += 1
		if _charge.left <= 0.001:
			_charge = {}
			dummy.hang = false
			dummy.run_shown = 0.0
