extends "res://scripts/arena.gd"
## Hunter M3 (Nov 23): what The Pews and the lair share on top of the training arena.
##   - Minions (`_foes`): spawn, chase with simple steering round solid props, wind up, hit.
##     Moved here from pews_arena.gd so the lair raid uses the same fight code. Why steering (M2
##     review): minions walked straight at the hero and snagged on pews.
##   - The profile reaches the fight: trophy perks (special damage, max HP), workshop durability,
##     equipped voices on the UP/DOWN swipes (BRUTAL levels add damage), Cain's form by corruption.
##   - Voice moments (fight start, low HP, big combo, boss kill) go out as `voice_moment`;
##     game.gd shows the line of an equipped voice.
##   - tune_spec(): the training dummy's sliders are dropped here (they did nothing; M2 review).

const LairRules = preload("res://scripts/lair_rules.gd")
const FurfurRules = preload("res://scripts/furfur_rules.gd")

signal voice_moment(kind: String)

const Realms = preload("res://scripts/realms.gd")
const KillScene = preload("res://scripts/kill_scene.gd")
var kill_scene: Node = null              # Cain's boss kill while it plays (looks only)
const SpeechScene = preload("res://scripts/speech_scene.gd")
var speech: Node = null                  # a speech still to come as the fight opens, or on now (looks only)

signal speech_began

const DUMMY_ONLY := ["enemy_attack_every", "enemy_telegraph", "enemy_damage", "dummy_max_hp"]

var _foes: Array[Dictionary] = []
var obstacles: Array[AABB] = []          # solid props foes steer round (filled by _box)
var durability_bonus := 0                # workshop upgrades (reinforced grip) + trophy perks
var kill_heal := 0                       # trophy perk (M9): HP back for each minion dropped
var dodge_perk := 0.0                    # trophy perk (M9): share of DODGE's cooldown removed
var low_hp_said := false
var combo_said := false
var search_hold := 1.0                   # seconds SCAVENGE must be held (BUILD_SPEC; 0 = a tap)
var low_hp_at := 0.3                     # share of max HP that triggers the low-HP voice line
var combo_line_at := 5.0                   # hits in a combo that trigger the big-combo voice line
var _equipped_dirs := {}                 # swipe dir -> voice id (read by tests and the HUD)
var silent_kills := 0                    # SILENT KILLs (sneak up on an unaware minion; Nov 26)
var fox: Node3D                          # Cain's pet (fox_pet.gd; Nov 26), in the Pews and the lair


func tune_spec() -> Dictionary:
	var spec: Dictionary = TUNE.duplicate()
	for k in DUMMY_ONLY:
		spec.erase(k)
	spec.merge(EXTRA_TUNE)
	return spec


const EXTRA_TUNE := {"low_hp_at": [0.1, 0.6], "combo_line_at": [2.0, 15.0, 1.0], "search_hold": [0.0, 3.0]}


## Every solid box also becomes an obstacle for foe steering (the floor is ignored: it's low).
func _box(a: Vector3, b: Vector3, c: Color, solid := true) -> Node3D:
	var n := super._box(a, b, c, solid)
	if solid and maxf(a.y, b.y) > 0.3:
		var lo := Vector3(minf(a.x, b.x), minf(a.y, b.y), minf(a.z, b.z))
		var hi := Vector3(maxf(a.x, b.x), maxf(a.y, b.y), maxf(a.z, b.z))
		obstacles.append(AABB(lo, hi - lo))
	return n


## The minion numbers this arena uses (pews.json "minions" or lair.json "raid").
func foe_rules() -> Dictionary:
	return {}


# ---------------------------------------------------------------- the profile in the fight

func _ready() -> void:
	super._ready()
	add_child(preload("res://scripts/lair_tuning.gd").new())
	add_child(preload("res://scripts/gus_tuning.gd").new(GameData.load_json("voices/gus")))
	fox = preload("res://scripts/fox_pet.gd").new()
	fox.setup(self, hero)
	add_child(fox)


## Reads Profile at the start of the scene: full HP at the perk-raised max, the loadout, the look.
## Works without the autoload (tests on a bare arena).
func apply_profile() -> void:
	var prof := get_node_or_null("/root/Profile")
	if prof == null:
		return
	_apply_loadout()
	hp = max_hp


## Voices on the swipes, trophy perks, workshop durability. Re-run twice a second from push_tune so
## the lair_tuning sliders act live.
func _apply_loadout() -> void:
	var prof := get_node_or_null("/root/Profile")
	if prof == null:
		return
	var p: Dictionary = prof.data
	var perk := LairRules.perks(p, GameData.load_json("trophies"))
	# Our own copy: GameData caches moves.json, and the training arena must keep the base kit.
	moves = GameData.load_json("moves").duplicate(true)
	combat.moves = moves
	# M4: every VENT on Furfur adds a hit to the end of the light string (L, L, L, then these).
	moves.light.append_array(FurfurRules.light_extras(p, GameData.load_json("furfur")))
	_equipped_dirs = LairRules.voice_slots(p)
	for dir in _equipped_dirs:
		var id: String = _equipped_dirs[dir]
		var m := LairRules.voice_move(GameData.load_json("voices/" + id), int(p.voice_levels.get(id, 0)))
		if not m.is_empty():
			moves.specials[dir] = m
			# A voice can own more swipes than its slot (Gus: toward and away).
			if true:
				var extra: Dictionary = GameData.load_json("voices/" + id).get("extra_specials", {})
				for other in extra:
					moves.specials[other] = LairRules.voice_move({"special": extra[other]}, int(p.voice_levels.get(id, 0)))
	for dir in moves.specials:
		var s: Dictionary = moves.specials[dir]
		s.damage = float(s.damage) * (1.0 + float(perk.special_damage))
	max_hp = int(moves.player.hp) + int(perk.max_hp)
	hp = mini(hp, max_hp)
	durability_bonus = LairRules.durability_bonus(p, GameData.load_json("recipes")) + int(perk.weapon_durability)
	kill_heal = int(perk.kill_heal)
	dodge_perk = float(perk.dodge_cooldown)


var _moment_t := -1.0                  # seconds into a big moment; below 0 = he's himself


## A big moment: the disguise breaks. Cain doubles over, the horns push through, the demon comes out on the
## clip's roar, then the horns are the last to go and he's himself again (Duff, Dec 23 2026: "Big moments
## only", about five seconds). Looks only: same reach, speed and damage, and he can walk or fight out of it.
func show_demon() -> void:
	_moment_t = 0.0


func in_big_moment() -> bool:
	return _moment_t >= 0.0


## Standing through it, the camera steps in and a light finds him, so the change can be seen in a dark room.
## Walk or fight on, and both let go at once. Looks only.
const MOMENT_CLOSER := 0.62
const MOMENT_LIGHT := 2.6


func _show_moment(on: bool) -> void:
	rig.closer = MOMENT_CLOSER if on else 1.0
	hero.hold_turn = on
	var lamp: OmniLight3D = hero.get_node("HeroLight")
	if not lamp.has_meta("energy"):
		lamp.set_meta("energy", lamp.light_energy)
	lamp.light_energy = float(lamp.get_meta("energy")) * (MOMENT_LIGHT if on else 1.0)


func _tick_big_moment(dt: float) -> void:
	if _moment_t < 0.0:
		return
	_show_moment(hero.move_input == Vector2.ZERO and not hero.is_busy() and not hero.dead)
	if _moment_t == 0.0:
		if hero.is_busy():                     # a roll or a strike under way finishes first
			return
		hero.act("let_it_out")
		if hero.move_input == Vector2.ZERO:    # standing: his body turns to us. His facing for the rules stays
			hero.shown_turn = wrapf(-hero.heading, -PI, PI)
	_moment_t += dt
	var ev: Dictionary = GameData.load_json("anim_events").cain_let_it_out
	var secs: Dictionary = GameData.load_json("people").big_moment
	var out := float(ev.demon[0]) / float(ev.fps)
	if _moment_t < float(ev.horns[0]) / float(ev.fps):
		return
	if _moment_t >= out + float(secs.demon) + float(secs.horns):
		hero_body.wear("human")
		_moment_t = -1.0
		_show_moment(false)
	elif _moment_t < out or _moment_t >= out + float(secs.demon):
		hero_body.wear("horns")
	elif hero_body.form != "demon":
		hero_body.wear("demon")
		get_node("/root/Feel").burst(hero.global_position + Vector3(0, 1.1, 0), 1.0, self)


var _loadout_t := 0.0


func push_tune() -> void:
	super.push_tune()
	_loadout_t -= get_process_delta_time()
	if _loadout_t <= 0.0:
		_loadout_t = 0.5
		_apply_loadout()
	combat.durability_max += durability_bonus


## Cain, the boss and whoever else is on their feet, nearest first: painted walls and pillars open up in front
## of them (scripts/painted_room.gd, see). Looks only.
func seen_people() -> Array:
	var out: Array = [hero]
	if is_instance_valid(dummy) and dummy.is_visible_in_tree():
		out.append(dummy)
	var near := _foes.filter(func(f): return not f.dead and is_instance_valid(f.actor) and f.actor.is_visible_in_tree()).map(func(f): return f.actor)
	near.sort_custom(func(a, b): return a.global_position.distance_squared_to(hero.global_position) < b.global_position.distance_squared_to(hero.global_position))
	return out + near


func _process(dt: float) -> void:
	super._process(dt)
	var room := get_node_or_null("PaintedRoom")
	if room != null:
		room.see(seen_people())
	if get_tree().get_nodes_in_group("sheet").is_empty():
		_tick_big_moment(dt)           # it waits behind an open sheet, so he sees it when the sheet closes
	if not low_hp_said and hp > 0 and float(hp) <= float(max_hp) * low_hp_at:
		low_hp_said = true
		voice_moment.emit("low_hp")
	if not combo_said and combo_count() >= int(combo_line_at):
		combo_said = true
		voice_moment.emit("combo")


# ---------------------------------------------------------------- minions

func _spawn_foe(label: String, at: Vector3, tint: Color, hp_value: float) -> void:
	var clips: Dictionary = moves.clips.duplicate()
	clips.erase("_why")
	var actor := Character3D.new()
	actor.name = label
	actor.tint = tint
	actor.extra_actions = clips
	actor.position = at
	actor.look_target = hero
	actor.can_climb = false
	actor.can_vault = false
	add_child(actor)
	var body := PaintedBody.dress(actor, label.to_lower())
	actor.gives = Strikes.gives(label)
	actor.set_meta("crawls", body != null and body._crawler != null)
	var warning := UI.letter(Label3D.new())
	warning.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	warning.text = "!"
	warning.font_size = 110
	warning.outline_size = 30
	warning.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	warning.no_depth_test = true
	warning.render_priority = 3
	warning.outline_render_priority = 2
	warning.modulate = UI.key("bad")
	warning.position = Vector3(0, 2.2, 0)
	warning.visible = false
	actor.add_child(warning)
	if label == "Choir":
		var aura := MeshInstance3D.new()       # candlelight round the singer: stay out of it
		var ring := QuadMesh.new()
		ring.size = Vector2(2.7, 2.7)
		ring.orientation = PlaneMesh.FACE_Y
		aura.mesh = ring
		var glow := ShaderMaterial.new()
		glow.shader = preload("res://shaders/floor_glow.gdshader")
		aura.material_override = glow
		aura.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		aura.position.y = 0.05
		actor.add_child(aura)
	var bar := hp_bar(actor, 2.0, 0.9)
	_foes.append({"actor": actor, "warn": warning, "hp": hp_value, "max_hp": hp_value, "bar": bar,
		"aggro": float(foe_rules().get("aggro_radius", 0.0)) <= 0.0,
		"attack_cd": float(foe_rules().first_attack_delay), "windup": 0.0, "dead": false, "kind": label, "side": 0.0})


## A billboard HP bar over a character (Nov 26, 8.5 pass: the first-timer couldn't tell who was
## hurt). The camera never turns, so the fill shrinks toward world -x, which is screen-left.
func hp_bar(parent: Node3D, height: float, width: float) -> Node3D:
	var bar := Node3D.new()
	bar.name = "HPBar"
	bar.position = Vector3(0, height, 0)
	bar.set_meta("width", width)
	for part in [["Back", Color(0, 0, 0, 0.8), 0.17, 0], ["Fill", UI.key("bad"), 0.11, 1]]:
		var q := MeshInstance3D.new()
		q.name = part[0]
		var m := QuadMesh.new()
		m.size = Vector2(width + (0.06 if part[3] == 0 else 0.0), part[2])
		q.mesh = m
		var mat := Paint.flat("stroke", part[1], true)
		mat.no_depth_test = true
		mat.render_priority = part[3]
		q.material_override = mat
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bar.add_child(q)
	parent.add_child(bar)
	return bar


static func set_hp_bar(bar: Node3D, ratio: float) -> void:
	if bar == null or not is_instance_valid(bar):
		return
	ratio = clampf(ratio, 0.0, 1.0)
	bar.visible = ratio > 0.0
	var fill := bar.get_node("Fill") as Node3D
	fill.scale.x = maxf(ratio, 0.001)
	fill.position.x = -(1.0 - ratio) * float(bar.get_meta("width")) / 2.0


## True when every minion should fight now (the Pews: once Vesper's fight starts).
func foes_all_aggro() -> bool:
	return false


## A point is blocked when it is inside a solid prop grown by `margin` (top-down, y ignored).
func blocked(p: Vector3, margin: float) -> bool:
	for box in obstacles:
		if p.x > box.position.x - margin and p.x < box.end.x + margin \
				and p.z > box.position.z - margin and p.z < box.end.z + margin:
			return true
	return false


## Which way to walk from `from` when the hero is along `dir` (flat, unit). Straight when clear;
## else the first clear heading turning to `side` (+1 left / -1 right; 0 = pick one and keep it).
## Returns [heading, side] so the foe keeps turning the same way round a pew instead of dithering.
func steer(from: Vector3, dir: Vector3, side: float, probe: float, margin: float) -> Array:
	if not blocked(from + dir * probe, margin):
		return [dir, 0.0]
	var sides := [side] if side != 0.0 else [1.0, -1.0]
	for s: float in sides:
		for step in [0.6, 1.1, 1.57, 2.1]:
			var d := dir.rotated(Vector3.UP, s * float(step))
			if not blocked(from + d * probe, margin):
				return [d, s]
	return [dir.rotated(Vector3.UP, (sides[0] as float) * 1.57), sides[0]]


func _foe_ai(dt: float) -> void:
	var minions := foe_rules()
	var choir_alive := false
	var choir_pos := Vector3.ZERO
	for foe in _foes:
		if foe.kind == "Choir" and not foe.dead:
			choir_alive = true
			choir_pos = foe.actor.global_position
	for i in _foes.size():
		var foe: Dictionary = _foes[i]
		if foe.dead:
			continue
		var key: String = foe.kind.to_lower()
		var tuned_hp := float(minions[key + "_hp"])
		foe.hp = clampf(foe.hp + tuned_hp - foe.max_hp, 1.0, tuned_hp)
		foe.max_hp = tuned_hp
		var actor: Character3D = foe.actor
		set_hp_bar(foe.get("bar"), foe.hp / foe.max_hp)
		var to := hero.global_position - actor.global_position
		to.y = 0.0
		var d := to.length()
		# Nov 26 (8.5 pass): minions wait until you come close, hit them, or the fight starts.
		# Free-flow pass: SNEAK shrinks how close you can get (sneak_aggro_scale).
		if foe.get("aggro", true) != true:
			var notice := float(minions.get("aggro_radius", 0.0))
			if hero.crouching:
				notice *= float(minions.get("sneak_aggro_scale", 1.0))
			if d < notice or foe.hp < foe.max_hp or foes_all_aggro():
				foe.aggro = true
				get_node("/root/Subs").cue("[%s turns on you]" % foe.kind.to_lower())
			else:
				actor.move_input = Vector2.ZERO
				_foes[i] = foe
				continue
		if d > float(minions.get(key + "_chase_min", minions.chase_min)) and d < float(minions.chase_max):
			var way: Array = steer(actor.global_position, to / d, float(foe.get("side", 0.0)),
				float(minions.get("steer_probe", 0.8)), float(minions.get("steer_margin", 0.35)))
			var heading: Vector3 = way[0]
			foe.side = way[1]
			actor.heading = atan2(heading.x, heading.z)
			actor.model.rotation.y = actor.heading
			actor.move_input = Vector2(heading.x, heading.z) * float(minions.get(key + "_chase_speed", minions.chase_speed))
		else:
			actor.move_input = Vector2.ZERO
		if foe.windup > 0.0:
			foe.windup -= dt
			_wind_up_at_hero(actor, Strikes.foe(foe.kind, "", int(foe.get("swings", 0))), foe.windup)
			if foe.windup <= 0.0:
				actor.act("enemy_swing")
				foe.swings = int(foe.get("swings", 0)) + 1      # looks only: those with two take turns
				foe.warn.visible = false
				var boosted: bool = foe.kind == "Zealot" and choir_alive and choir_pos.distance_to(actor.global_position) < float(minions.choir_buff_radius)
				if hero.global_position.distance_to(actor.global_position) < float(minions.get(key + "_hit_range", minions.hit_range)):
					var damage := int(minions[key + "_damage"]) + (int(minions.choir_bonus_damage) if boosted else 0)
					if _damage_hero(damage, actor.global_position):
						_on_minion_hit(damage)
				foe.attack_cd = float(minions.get(key + "_attack_cooldown", minions.attack_cooldown))   # per kind, like its neighbours (M7 review)
		else:
			foe.attack_cd -= dt
			if d < float(minions.get(key + "_attack_range", minions.attack_range)) and foe.attack_cd <= 0.0:
				foe.windup = float(minions.get(key + "_attack_windup", minions.attack_windup))
				foe.warn.visible = true
				get_node("/root/Subs").cue(_windup_cue(foe.kind))
		_foes[i] = foe


func _windup_cue(kind: String) -> String:
	return "[%s winds up]" % kind.to_lower()


func _on_minion_hit(_damage: int) -> void:
	pass


func _on_foe_killed(_foe: Dictionary) -> void:
	pass


## The boss first, then the foes in their list's order: what _check_hit() and _check_foe_hits() do.
func _victim(m: Dictionary) -> Character3D:
	var boss := super._victim(m) if _boss_in_play() else null
	if boss != null:
		return boss
	for foe: Dictionary in _foes:
		if not foe.dead and _in_swing(foe.actor, m):
			return foe.actor
	return null


## Can a plain swing hit the boss at all right now?
func _boss_in_play() -> bool:
	return true


## The swing in progress lands on the first foe in reach and in front (once per swing).
func _check_foe_hits() -> void:
	if _move.is_empty() or _landed or hero.dead or _move.get("id", "") == "voice_gus_edge":
		return
	if not hero.is_acting(_move.action) or _move_age < float(_move.get("hit_at", 0.0)):
		return
	for i in _foes.size():
		var foe: Dictionary = _foes[i]
		if foe.dead:
			continue
		var actor: Character3D = foe.actor
		if not _in_swing(actor, _move):
			continue
		var result := _land_hit(actor)
		_damage_foe(i, float(result.damage))
		return


func _damage_foe(i: int, damage: float) -> void:
	var foe: Dictionary = _foes[i]
	if foe.dead:
		return
	foe.hp = float(foe.hp) - damage
	if foe.hp <= 0.0:
		_foes[i] = foe
		kill_foe(i)
	else:
		_foes[i] = foe


func _foe_index(actor: Node) -> int:
	for i in _foes.size():
		if _foes[i].actor == actor:
			return i
	return -1


func _apply_damage(target: Character3D, r: Dictionary) -> void:
	var i := _foe_index(target)
	if i >= 0:
		_damage_foe(i, float(r.damage))
	else:
		super._apply_damage(target, r)


# ---------------------------------------------------------------- free-flow hooks (Nov 26)

func _sight_targets() -> Array[Character3D]:
	var out := super._sight_targets()
	for foe in _foes:
		if not foe.dead:
			out.append(foe.actor)
	return out


func _counter_threat() -> Character3D:
	var best: Character3D = null
	var best_d := counter_range
	for foe in _foes:
		if foe.dead or float(foe.windup) <= 0.0:
			continue
		var d := _flat_dist(foe.actor)
		if d <= best_d:
			best_d = d
			best = foe.actor
	return best if best != null else super._counter_threat()


func _cancel_threat(t: Character3D) -> void:
	var i := _foe_index(t)
	if i < 0:
		super._cancel_threat(t)
		return
	var foe: Dictionary = _foes[i]
	foe.actor.stop_act("enemy_swing")
	foe.windup = 0.0
	foe.warn.visible = false
	foe.attack_cd = float(foe_rules().get("attack_cooldown", 2.0))
	_foes[i] = foe


func alertness(t: Character3D) -> String:
	var i := _foe_index(t)
	if i < 0:
		return super.alertness(t)
	var foe: Dictionary = _foes[i]
	if float(foe.windup) > 0.0:
		return "attacking"
	return "hunting" if foe.get("aggro", true) == true else "unaware"


## True where sneaking up on minions counts (the Pews before the fight).
func stealth_allowed() -> bool:
	return false


## The unaware minion a SILENT KILL would take (-1 = none): sneaking, within silent_range.
func silent_target() -> int:
	if not stealth_allowed() or not hero.crouching or hero.dead:
		return -1
	var best := -1
	var best_d := silent_range
	for i in _foes.size():
		var foe: Dictionary = _foes[i]
		if foe.dead or foe.get("aggro", true) == true:
			continue
		var d := _flat_dist(foe.actor)
		if d <= best_d:
			best_d = d
			best = i
	return best


## Sneak up on an unaware minion and drop it without a sound: nobody else turns.
func silent_kill() -> bool:
	var i := silent_target()
	if i < 0:
		return false
	var actor: Character3D = _foes[i].actor
	_face(actor.global_position - hero.global_position)
	hero.strike = Strikes.hero({"id": "silent", "action": "heavy"}, 0.0)
	hero.act("heavy")
	_clinch(actor, "choke")
	silent_kills += 1
	get_node("/root/Subs").cue("[silent takedown]")
	kill_foe(i)
	return true


func kill_foe(i: int) -> void:
	var foe: Dictionary = _foes[i]
	foe.dead = true
	foe.warn.visible = false
	set_hp_bar(foe.get("bar"), 0.0)
	foe.windup = 0.0
	foe.actor.move_input = Vector2.ZERO
	foe.actor.die((foe.actor.global_position - hero.global_position).normalized() * 2.0 + Vector3(0, 1.0, 0))
	get_node("/root/Subs").cue("[%s falls]" % foe.kind.to_lower())
	_foes[i] = foe
	if kill_heal > 0 and not hero.dead:
		heal(kill_heal)
	_on_foe_killed(foe)


## Returns true when the hit landed (not dodged, not God mode), so callers can count real hits.
## `power` is the knockback (Flock ticks pass their own, M2 review).
func _damage_hero(amount: int, from_pos: Vector3, power := 0.5) -> bool:
	if amount <= 0 or _iframes > 0.0 or hero.dead or get_node("/root/DebugMenu").god_mode:
		return false
	if _move.get("id", "") == "voice_gus_edge" and _move_age < float(_move.get("recover", 0.0)) and not _landed:
		var attacker: Character3D
		var nearest := float(_move.get("counter_range", 1.0))
		for target in _targets():
			var distance := target.global_position.distance_to(from_pos)
			if distance < nearest and hero.global_position.distance_to(target.global_position) <= float(_move.get("reach",2.5)):
				nearest = distance
				attacker = target
		if is_instance_valid(attacker):
			_apply_damage(attacker, _land_hit(attacker))
			get_node("/root/Subs").cue("[House Edge counter]")
			return false
	hp = maxi(0, hp - amount)
	hero_hits_taken += 1
	combat.drop_combo()
	var from := _who_hit_from(from_pos)
	hero.hit(from_pos + Vector3(0, 1.2, 0), power, _blow_of(from, hero, from.strike) if from != null else {})
	if from != null:
		_press(from, hero)
	get_node("/root/Feel").impact(hero.global_position + Vector3(0, 1.3, 0), maxf(power, 0.2), self)
	hero_hurt.emit(hp)
	if hp <= 0:
		hero.die((hero.global_position - from_pos).normalized() * 3.0 + Vector3(0, 1.5, 0))
		hero_died.emit()
	return true


## Whoever stands where that blow came from and is in the middle of one; null for a thrown thing, a rock, the floor.
func _who_hit_from(at: Vector3) -> Character3D:
	for c: Character3D in [dummy] + _foes.map(func(f): return f.actor):
		if is_instance_valid(c) and not c.dead and c.global_position.distance_to(at) < 0.3 and not c.strike.is_empty() and c.is_acting("enemy_swing"):
			return c
	return null


## DODGE with a trophy's help: the same roll, a shorter wait (M9).
func dodge() -> void:
	var ready := _dodge_cd <= 0.0 and not hero.dead
	super.dodge()
	if ready and dodge_perk > 0.0:
		_dodge_cd = dodge_cooldown * (1.0 - dodge_perk)


func dodge_toward(v: Vector2) -> void:
	var ready := _dodge_cd <= 0.0 and not hero.dead
	super.dodge_toward(v)
	if ready and dodge_perk > 0.0:
		_dodge_cd = dodge_cooldown * (1.0 - dodge_perk)


## A crafted poultice: heals, never past max HP. Returns HP gained.
func heal(amount: int) -> int:
	if hero.dead or amount <= 0:
		return 0
	var before := hp
	hp = mini(max_hp, hp + amount)
	if hp > before:
		low_hp_said = float(hp) <= float(max_hp) * low_hp_at
	return hp - before


func _check_hit() -> void:
	if _move.get("id", "") == "voice_gus_edge":
		return
	if _move.get("id", "") != "voice_gus_dice":
		super._check_hit()
		return
	if _landed or hero.dead or not hero.is_acting(_move.action) or _move_age < float(_move.get("hit_at", 0.0)):
		return
	var forward := Vector3(sin(hero.heading), 0, cos(hero.heading))
	var reach := combat.reach(_move)
	var targets: Array[Character3D] = []
	for target in _targets():
		var delta := target.position - hero.position
		delta.y = 0
		if delta.length() <= reach and forward.dot(delta.normalized()) >= cos(deg_to_rad(float(_move.arc)/2.0)):
			targets.append(target)
	if not targets.is_empty():
		var hit := _land_hit(targets[0])
		_dice_shot_fx(forward, reach)
		for target in targets:
			if target != targets[0]:
				target.hit(hero.global_position + Vector3(0,1.2,0),float(hit.power), _blow_of(hero, target, {}))
			_apply_damage(target, hit)


func _dice_shot_fx(forward: Vector3, reach: float) -> void:
	for offset in [-1.0,0.0,1.0]:
		var die := PaintedRoom.piece("casino/die", PROP_PAINT)
		add_child(die)
		die.position = hero.position + Vector3(0,0.8,0)
		var direction := forward.rotated(Vector3.UP, deg_to_rad(float(_move.arc)*0.4)*offset)
		var tween := create_tween()
		tween.tween_property(die,"position",die.position + direction*reach,float(_move.get("recover",0.5)))
		tween.tween_callback(die.queue_free)


# ---------------------------------------------------------------- the kill

## CLEAN or BRUTAL was picked and paid out: show it. Nothing waits on this but the EAT button.
func play_kill(method: String, kind := "") -> Node:      # kind: which of the two; left out, they take turns
	kill_scene = KillScene.play(self, method, kind)
	kill_scene.over.connect(func(): kill_scene = null)
	return kill_scene


func in_kill_scene() -> bool:
	return kill_scene != null


# ---------------------------------------------------------------- a speech

## This hunt opens with one (scripts/speech_scene.gd). Called while it loads.
func will_say(id: String) -> void:
	speech = SpeechScene.make(id, self, get_node("/root/Settings").get_value("low_graphics"))


## The fight is about to open. True = there's something to be said first, and `then` opens it afterwards: nothing about
## the fight may be booked before that.
func speak_first(then: Callable) -> bool:
	if speech == null or speech.playing:
		return speech != null
	speech.over.connect(func():
		speech = null
		then.call())
	speech.play()
	speech_began.emit()
	return true


func in_speech() -> bool:
	return speech != null and speech.playing


## A picture is on, a kill or a speech: the fight stands still behind it and nothing the player presses reaches it.
func in_scene() -> bool:
	return in_kill_scene() or in_speech()
