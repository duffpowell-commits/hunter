extends Node3D
## Blood for the brutal kills (scripts/kill_scene.gd). Why (Dec 24, 2026, Duff on the film): "the brutal kill needs
## blood, gore etc ... brutal should be bloody". Looks only. Lives in the arena, so what's on the floor stays there.

const SHADER = preload("res://shaders/blood.gdshader")
const FALL := 9.0

var _wet := []                         # [material, how long it takes to come up]
var _n := 0


## Drops thrown from `at` along `dir`: a spurt, thick ones and fine ones.
func spray(at: Vector3, dir: Vector3, power: float) -> void:
	var low: bool = get_node_or_null("/root/Settings") != null and get_node("/root/Settings").get_value("low_graphics")
	for fine in [false, true]:
		var p := CPUParticles3D.new()
		p.emitting = false                     # until it's in place, as in feel.gd
		p.one_shot = true
		p.explosiveness = 0.86
		p.amount = int((34.0 if fine else 18.0) * power * (0.5 if low else 1.0)) + 4
		p.lifetime = 0.8
		p.direction = dir
		p.spread = 34.0 if fine else 20.0
		p.initial_velocity_min = 1.2 * power
		p.initial_velocity_max = (4.6 if fine else 3.4) * power
		p.gravity = Vector3(0, -FALL, 0)
		p.scale_amount_min = 0.25 if fine else 0.7
		p.scale_amount_max = 0.6 if fine else 1.5
		var q := SphereMesh.new()
		q.radius = 0.016
		q.height = 0.05
		q.radial_segments = 6
		q.rings = 3
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.3, 0.008, 0.01)
		m.roughness = 0.2
		q.material = m
		p.mesh = q
		p.particle_flag_align_y = true         # drops stretch the way they fly
		add_child(p)
		p.global_position = at
		p.emitting = true
		get_tree().create_timer(1.6).timeout.connect(p.queue_free)


## On the floor: `secs` short = a splat, long = a pool that spreads.
func splat(at: Vector3, size: float, secs: float) -> void:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	q.orientation = PlaneMesh.FACE_Y
	mi.mesh = q
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.material_override = _mat(true)
	add_child(mi)
	_n += 1
	mi.global_position = at + Vector3(0, 0.012 + 0.002 * _n, 0)
	mi.rotation.y = 2.4 * _n
	_wet.append([mi.material_override, secs])


## Soaks into what someone's wearing, around a point. Returns the material, so the point can follow him.
func stain(c: Node3D, at: Vector3, reach: float, secs: float) -> ShaderMaterial:
	var m := _mat(false)
	m.set_shader_parameter("at", at)
	m.set_shader_parameter("to", at)
	m.set_shader_parameter("reach", reach)
	for mi: MeshInstance3D in c.find_children("*", "MeshInstance3D", true, false):
		if mi.is_visible_in_tree() and mi.skin != null:
			mi.material_overlay = m
	_wet.append([m, secs])
	return m


static func wash(c: Node3D) -> void:
	for mi: MeshInstance3D in c.find_children("*", "MeshInstance3D", true, false):
		mi.material_overlay = null


func _mat(on_floor: bool) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("floor_", on_floor)
	m.set_shader_parameter("seed", 1.7 * _n)
	m.set_shader_parameter("grown", 0.0)
	return m


func _process(dt: float) -> void:
	for w in _wet.duplicate():
		var g: float = float(w[0].get_shader_parameter("grown"))
		g = minf(1.0, g + dt / float(w[1]) * (1.6 - g))
		w[0].set_shader_parameter("grown", g)
		if g >= 1.0:
			_wet.erase(w)


## Skipped: everything's already there.
func settle() -> void:
	for w in _wet:
		w[0].set_shader_parameter("grown", 1.0)
	_wet.clear()
