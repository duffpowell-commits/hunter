extends Node3D
## The scene behind an ending's words, played live by the game's own people in its own rooms (Dec 31 2026;
## docs/FULL_GAME_SCOPE.md M12). Looks only: no rules, no fight, nothing to press. scripts/ending.gd says which shot;
## in a hunt, scripts/speech_scene.gd does, and the hunt's own room is the place (setup's `here`).
##
## data/endings.json "shots", one a card, in order:
##   "place":  "price" (the default) or "lair"; in a hunt always the hunt's own
##   "cam":    [from, to, field of view, from at the end, to at the end, seconds, seconds it waits first]; all but
##             the first three are optional
##   "who":    {name in data/people.json: {"at": [x, z], "face": degrees (0 = toward the camera side), "look": who,
##             "do": [[seconds, clip, {"to": [x, z], "secs": n, "face": degrees, "blend": s, "from": s}], ...],
##             "mark": one of MARKS, "mark_at": seconds}}. Someone named without "at" stays where the last shot left them.
##   "props":  [{"mesh": "price/chair", "at": [x, y, z, yaw]} or {"mesh", "in": [who, bone], "at", "turn"},
##             both with "from" and "until" in seconds when it isn't there the whole time, and "drop": seconds in,
##             it leaves the hand and flutters to the floor]
##   "key":    {"energy", "color", "angle", "at", "to"}: our own light, when the usual one won't do
##   "dim":    how much of the room's own light is left, so ours is the one that throws the shadow
##   "sfx":    [[seconds, sound, pitch], ...]
##   "dark":   seconds in: the picture goes black, and that's the end of the shot
## Clips are the shared library's (scripts/character3d.gd), names as in ACTIONS. Nobody stands still: whoever has no
## clip of their own idles.

const Character3D = preload("res://scripts/character3d.gd")
const PaintedBody = preload("res://scripts/painted_body.gd")
const PaintedRoom = preload("res://scripts/painted_room.gd")
const Paint = preload("res://scripts/paint.gd")
const GameData = preload("res://scripts/game_data.gd")
const Marks = preload("res://scripts/ending_marks.gd")

const PROP_PAINT := {"amb": 0.5, "amb_up": "a4b0bf", "amb_dn": "0a0c0f"}
const DESK_Z := -7.0
const CHAIR_Z := -8.25
const BLEND := 0.3                     # seconds one clip takes to run into the next, when a beat doesn't say
const KEY := {"price": ["e6e2da", 0.75], "lair": ["ffdcae", 1.5], "here": ["d8dcea", 0.7]}      # the light that finds the people
const LAMP := 0.5                      # the desk lamp and the ceiling, dimmed: faces are this close to them only here
const FALL := 0.75                     # m/s a sheet of paper comes down at

var shots: Array = []
var i := -1
var t := 0.0
var cam: Camera3D
var place: Node3D                      # the room that's up
var env: Environment
var actors := {}                       # name -> Character3D
var _rooms := {}
var _acts := {}                        # name -> {"do": beats, "n": next one, "from": Vector3, "to", "t0", "secs", "face0", "face1", "look"}
var _props: Array = []                 # [config, MeshInstance3D]
var _heard := 0
var _key: SpotLight3D
var _low := false


## `here`: a painted room that already stands, with its own air. Left out, the stage builds the place itself.
func setup(ending: Dictionary, low: bool, here: Node3D = null) -> void:
	name = "EndingStage"
	_low = low
	shots = ending.get("shots", [])
	if here != null:
		_rooms["here"] = here
	else:
		var we := WorldEnvironment.new()
		env = Environment.new()
		env.background_mode = Environment.BG_COLOR
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_energy = 0.7
		we.environment = env
		add_child(we)
	cam = Camera3D.new()
	add_child(cam)
	if here == null:
		cam.make_current()
	# One light of our own, from over the camera's shoulder. It throws the shadows that tell the story, so it keeps
	# them on LOW graphics too.
	_key = SpotLight3D.new()
	_key.name = "Key"
	_key.spot_range = 14.0
	_key.spot_angle = 38.0
	_key.spot_attenuation = 0.6
	_key.shadow_enabled = true
	_key.shadow_bias = 0.04
	_key.shadow_normal_bias = 1.4
	_key.shadow_blur = 0.6
	add_child(_key)


## Everyone who is in any shot of this ending, made before the first one so no cut waits for them.
func fill() -> void:
	for s: Dictionary in shots:
		_room(_where(s))
		for who: String in s.get("who", {}):
			_actor(who)


func show_shot(n: int) -> void:
	if n < 0 or n >= shots.size():
		return
	i = n
	t = 0.0
	var s: Dictionary = shots[n]
	var where := _where(s)
	for id: String in _rooms:
		_rooms[id].visible = id == where
	place = _room(where)
	if env != null:
		env.background_color = Color(str(place.cfg.background))
		env.ambient_light_color = Color(str(place.cfg.get("ambient", "6a6058")))
	for pr in _props:
		pr[1].queue_free()
	_props.clear()
	_heard = 0
	var here: Dictionary = s.get("who", {})
	for who: String in actors:
		actors[who].visible = here.has(who)
	for who: String in here:
		_cue(who, here[who])
	for p: Dictionary in s.get("props", []):
		_place_prop(p)
	for l: Light3D in place.find_children("*", "Light3D", true, false):
		if not l.has_meta("energy"):
			l.set_meta("energy", l.light_energy)
		l.light_energy = float(l.get_meta("energy")) * float(s.get("dim", 1.0))
	var k: Array = KEY.get(where, KEY.price)
	_key.light_color = Color(str(s.get("key", {}).get("color", k[0])))
	_key.light_energy = float(s.get("key", {}).get("energy", k[1]))
	_key.spot_angle = float(s.get("key", {}).get("angle", 38.0))
	_step(0.0)


func _where(s: Dictionary) -> String:
	return "here" if _rooms.has("here") else str(s.get("place", "price"))


## A room we were lent goes back lit the way it was.
func give_back() -> void:
	if not _rooms.has("here"):
		return
	for l: Light3D in _rooms.here.find_children("*", "Light3D", true, false):
		if l.has_meta("energy"):
			l.light_energy = float(l.get_meta("energy"))
			l.remove_meta("energy")


func dark() -> bool:
	return i >= 0 and shots[i].has("dark") and t >= float(shots[i].dark)


func _process(dt: float) -> void:
	if i >= 0:
		_step(dt)


func _step(dt: float) -> void:
	t += dt
	var s: Dictionary = shots[i]
	for who: String in s.get("who", {}):
		_act(who, dt)
	for pr in _props:
		pr[1].visible = t >= float(pr[0].get("from", 0.0)) and t < float(pr[0].get("until", INF))
		if t >= float(pr[0].get("drop", INF)):
			_fall(pr, dt)
	for who: String in s.get("who", {}):       # whoever holds something closes a hand on it
		actors[who].skeleton.get_node("PaintedBody").holding = _props.any(func(pr): return pr[1].visible and pr[0].has("in") and pr[0].in[0] == who and t < float(pr[0].get("drop", INF)))
	var sfx: Array = s.get("sfx", [])
	while _heard < sfx.size() and t >= float(sfx[_heard][0]):
		get_node("/root/Audio").sfx(str(sfx[_heard][1]), float(sfx[_heard][2]))
		_heard += 1
	var c: Array = s.cam
	var wait := float(c[6]) if c.size() > 6 else 0.0
	var k := smoothstep(0.0, 1.0, clampf((t - wait) / float(c[5]), 0.0, 1.0)) if c.size() > 5 else 0.0
	cam.fov = float(c[2])
	cam.position = _v(c[0]).lerp(_v(c[3]), k) if c.size() > 5 else _v(c[0])
	var to := _v(c[1]).lerp(_v(c[4]), k) if c.size() > 5 else _v(c[1])
	cam.look_at(to)
	var key: Dictionary = s.get("key", {})
	_key.position = _v(key.at) if key.has("at") else cam.position + cam.basis * Vector3(-1.6, 1.5, 0.6)
	_key.look_at(_v(key.to) if key.has("to") else to)


# ---------------------------------------------------------------- the people

func _actor(who: String) -> Character3D:
	if actors.has(who):
		return actors[who]
	var c := Character3D.new()
	c.name = who.to_pascal_case()
	c.use_ragdoll = false
	add_child(c)
	var body := PaintedBody.dress(c, who)
	if body != null and body.has_method("wear"):
		body.turned = false
	# The clip is all there is here: no tree, no solvers for ground, aim or blows.
	c.set_physics_process(false)
	for m in [c.foot_ik, c.twist, c.pose_blend, c.low_reach, c.hook_reach]:
		if m != null:
			m.active = false
	c.tree.active = false
	c.anim.active = true
	c.anim.play("Idle")
	var eyes := Node3D.new()               # what the others look at: his face, not his shoes
	eyes.name = "Eyes"
	eyes.position.y = 1.5
	c.add_child(eyes)
	c.visible = false
	actors[who] = c
	return c


func _cue(who: String, w: Dictionary) -> void:
	var c := _actor(who)
	if w.has("at"):
		c.position = Vector3(float(w.at[0]), 0.0, float(w.at[1]))
		c.heading = deg_to_rad(float(w.get("face", 0.0)))
		c.model.rotation.y = c.heading
	var beats: Array = w.get("do", [[0.0, "Idle"]])
	_acts[who] = {"do": beats, "n": 0, "secs": 0.0, "look": str(w.get("look", ""))}
	c.look.target_node = c.look.get_path_to(_actor(str(w.look)).get_node("Eyes")) if w.has("look") else NodePath()
	c.look.influence = 1.0 if w.has("look") else 0.0
	Marks.wear(c, str(w.get("mark", "")))
	_act(who, 0.0)


func _act(who: String, _dt: float) -> void:
	var c: Character3D = actors[who]
	var a: Dictionary = _acts[who]
	while a.n < a.do.size() and t >= float(a.do[a.n][0]):
		var b: Array = a.do[a.n]
		var how: Dictionary = b[2] if b.size() > 2 else {}
		c.anim.play(str(b[1]), 0.0 if a.n == 0 else float(how.get("blend", BLEND)), float(how.get("speed", 1.0)))
		if how.has("from"):
			c.anim.seek(float(how.from), true)
		a.t0 = t
		a.secs = float(how.get("secs", 0.0))
		a.from = c.position
		a.to = Vector3(float(how.to[0]), 0.0, float(how.to[1])) if how.has("to") else c.position
		a.face0 = c.model.rotation.y
		var on: Vector3 = a.to - a.from
		a.face1 = deg_to_rad(float(how.face)) if how.has("face") else atan2(on.x, on.z) if on.length() > 0.05 else a.face0
		a.n += 1
	if a.has("t0"):
		var k := clampf((t - float(a.t0)) / maxf(float(a.secs), 0.001), 0.0, 1.0)
		c.position = a.from.lerp(a.to, k)
		c.model.rotation.y = lerp_angle(a.face0, a.face1, clampf((t - float(a.t0)) / 0.45, 0.0, 1.0))
	Marks.step(c, t - float(shots[i].who[who].get("mark_at", 0.0)))


# ---------------------------------------------------------------- the place and what's in it

func _room(id: String) -> Node3D:
	if not _rooms.has(id):
		var r := PaintedRoom.new()
		add_child(r)
		r.build(id, _low)
		r.name = "Room_" + id
		if id == "lair":
			r.set_band(0)
		else:                              # room behind the desk for whoever sits down: it stands nearer than in the fight
			r.get_node("Desk").position.z = DESK_Z
			r.get_node("Chair").position.z = CHAIR_Z
			for n in r.get_children():         # filing cabinets have no backs, and here the camera goes behind the desk
				if str(n.name).begins_with("Cabinet"):
					n.visible = false
				elif n is OmniLight3D:
					n.light_energy *= LAMP
		r.visible = false
		_rooms[id] = r
	return _rooms[id]


func _place_prop(p: Dictionary) -> void:
	var look := PROP_PAINT.duplicate()
	look.merge(p.get("paint", {}), true)
	var mi := PaintedRoom.piece(str(p.mesh), look, "price")
	mi.extra_cull_margin = 0.5
	var at: Array = p.get("at", [0, 0, 0])
	if p.has("in"):
		var att := BoneAttachment3D.new()
		att.bone_name = str(p.in[1])
		actors[p.in[0]].skeleton.add_child(att)
		att.add_child(mi)
		mi.position = _v(at)
		var turn: Array = p.get("turn", [0, 0, 0])
		mi.rotation_degrees = _v(turn)
		_props.append([p, att])
	else:
		add_child(mi)
		mi.position = _v(at)
		mi.rotation.y = deg_to_rad(float(at[3]) if at.size() > 3 else 0.0)
		_props.append([p, mi])


## Paper let go of: down to the floor, swinging a little, and flat when it lands.
func _fall(pr: Array, dt: float) -> void:
	var mi: Node3D = pr[1].get_child(0) if pr[1] is BoneAttachment3D else pr[1]
	if not mi.top_level:
		var was := mi.global_transform
		mi.top_level = true
		mi.global_transform = was
	var floor_y := 0.02
	if mi.global_position.y <= floor_y:
		return
	var age := t - float(pr[0].drop)
	mi.global_position += Vector3(sin(age * 5.0 + mi.global_position.z) * 0.35, -FALL * minf(1.0, age * 2.5), cos(age * 3.7) * 0.2) * dt
	mi.global_position.y = maxf(mi.global_position.y, floor_y)
	var flat := Basis(Vector3.UP, mi.global_basis.get_euler().y)
	mi.global_basis = Basis(mi.global_basis.get_rotation_quaternion().slerp(flat.get_rotation_quaternion(), 1.0 - exp(-dt * 2.2)))


static func _v(a: Array) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2]))
