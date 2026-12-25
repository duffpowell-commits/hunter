extends Node
## Autoload "Feel": game feel in one call. Every hit gets all five: hit-stop (Character3D.hit),
## screen shake, a sound, a particle burst and a buzz. Feel.impact(world_pos, power, parent).
## power 0..1: 0.3 = a jab, 0.6 = a heavy hit, 1.0 = a finisher.

const SPARK_COLOR := Color(1.0, 0.85, 0.45)
## Live sliders in DEV MENU -> TUNE (scripts/tune_panel.gd). 1.0 = as coded.
const TUNE := {"stop_scale": [0.0, 3.0], "shake_scale": [0.0, 3.0], "spark_scale": [0.0, 3.0], "buzz_scale": [0.0, 3.0]}

var stop_scale := 1.0                 # hit-stop length (Character3D.hit reads it)
var shake_scale := 1.0                # screen shake per hit
var spark_scale := 1.0                # sparks per hit
var buzz_scale := 1.0                 # vibration length per hit

var shakes := 0                       # counters: the autoplay bot proves each part fires
var bursts := 0
var buzzes := 0
var sounds := 0


func _ready() -> void:
	add_to_group("tunable")


func impact(pos: Vector3, power: float, parent: Node3D) -> void:
	var audio: Node = get_node_or_null("/root/Audio")
	if audio != null:
		audio.sfx("hit_heavy" if power >= 0.5 else "hit", randf_range(0.92, 1.08))
		sounds += 1
	for rig in get_tree().get_nodes_in_group("camera_rig"):
		rig.add_trauma((0.2 + power * 0.45) * shake_scale)
		shakes += 1
	burst(pos, power, parent)
	buzz(int((18 + 30 * power) * buzz_scale))


func buzz(ms: int) -> void:
	if ms <= 0:
		return
	var s: Node = get_node_or_null("/root/Settings")
	if s != null and s.get_value("vibration"):
		Input.vibrate_handheld(ms)
	buzzes += 1


## A one-shot spark burst (CPU particles: work on every phone and on the web).
func burst(pos: Vector3, power: float, parent: Node3D) -> CPUParticles3D:
	var low: bool = get_node_or_null("/root/Settings") != null and get_node("/root/Settings").get_value("low_graphics")
	var p := CPUParticles3D.new()
	# Off until it's in place: in Godot 4.8 a burst that is already emitting when it's added draws at
	# the world origin (Dec 22, 2026: every hit's sparks showed on the floor in the middle of the room).
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = maxi(1, int(((6 if low else 14) + int(power * 12)) * spark_scale))
	p.lifetime = 0.35
	p.direction = Vector3.UP
	p.spread = 80.0
	p.initial_velocity_min = 2.0 + power * 2.0
	p.initial_velocity_max = 4.0 + power * 4.0
	p.gravity = Vector3(0, -12, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.0
	var q := QuadMesh.new()
	q.size = Vector2(0.13, 0.13)           # a soft dot: the bright middle is about what the old square was
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_color = SPARK_COLOR
	m.albedo_texture = _ember()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.vertex_color_use_as_albedo = true
	p.color_ramp = _cooling()
	q.material = m
	p.mesh = q
	parent.add_child(p)
	p.global_position = pos
	p.emitting = true
	get_tree().create_timer(1.0).timeout.connect(p.queue_free)
	bursts += 1
	return p


## A round ember with a hot middle, and how it cools: made once.
static var _dot: GradientTexture2D
static var _cool: Gradient


static func _ember() -> Texture2D:
	if _dot == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 0.75, 0.4, 0.8), Color(1, 0.4, 0.1, 0)])
		_dot = GradientTexture2D.new()
		_dot.gradient = g
		_dot.width = 32
		_dot.height = 32
		_dot.fill = GradientTexture2D.FILL_RADIAL
		_dot.fill_from = Vector2(0.5, 0.5)
		_dot.fill_to = Vector2(1.0, 0.5)
	return _dot


static func _cooling() -> Gradient:
	if _cool == null:
		_cool = Gradient.new()
		_cool.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
		_cool.colors = PackedColorArray([Color(1, 0.95, 0.8), Color(1, 0.6, 0.25), Color(0.6, 0.1, 0.05, 0)])
	return _cool
