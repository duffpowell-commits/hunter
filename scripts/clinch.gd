extends Node
## A grab that holds: Cain's TAKEDOWN and SILENT KILL on a minion. Both bodies play one matched pair of clips
## (tools/bake_contact.gd, library `touch/`), the man he has is moved with him, his hands stay on the part of him they
## took, and when Cain lets go the ragdoll carries on from there.
## Looks only: the minion was dead by the rules before this began, nobody waits for it, and the bodies the rules know
## stay where they were. Anything that ends Cain's move (a dodge, a hit, his next strike) ends the grab too.
## Why (Jan 1, 2027, Duff: "make the hits and grabs in devil you owe more realistic"): he swung an empty hand and the
## man a metre away fell over.

const Strikes = preload("res://scripts/strikes.gd")

var hero: CharacterBody3D
var foe: CharacterBody3D
var how := {}                          # data/strikes.json "grabs"
var t := 0.0
var _done := false
var _was := Vector3.ZERO               # where his chest was a tick ago, for the speed he leaves with
var _speed := Vector3.ZERO
var _from := Transform3D()             # where he stood when he was taken
var _shook := false
var _alone := false                    # low graphics: Cain let go, the clip finishes by itself


static func take(arena: Node3D, hero_: CharacterBody3D, foe_: CharacterBody3D, id: String) -> Node:
	var c: Node = (load("res://scripts/clinch.gd") as GDScript).new()
	c.name = "Clinch"
	c.hero = hero_
	c.foe = foe_
	c.how = Strikes.grab(id)
	arena.add_child(c)
	return c


func _ready() -> void:
	t = float(how.from)
	foe.held = self
	process_physics_priority = 10          # after Cain has moved


## Called by Character3D.die(): he's on his way down in Cain's hands, not on his own.
func begin() -> void:
	for m in [foe.foot_ik, foe.twist, foe.pose_blend, foe.low_reach, foe.hook_reach, foe.touch, foe.look]:
		if m != null:
			m.active = false
	foe.tree.active = false
	if not foe.anim.has_animation_library("touch"):
		foe.anim.add_animation_library("touch", load(Strikes.LIB))
	foe.anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	foe.anim.active = true
	foe.anim.play(how.foe, 0.0)
	_from = foe.model.global_transform
	_follow(t)
	_was = foe.bone_at("spine_03")


func _physics_process(dt: float) -> void:
	if _done:
		return
	if not is_instance_valid(foe) or not foe.dead or not (_alone or is_instance_valid(hero)):
		_done = true
		queue_free()
		return
	if _alone:
		t += dt
		foe.anim.seek(minf(t, foe.anim.get_animation(how.foe).length), true)
		if t >= foe.anim.get_animation(how.foe).length:
			_done = true
			foe.held = null
			queue_free()
		return
	var sdt := dt * float(hero.time_scale)
	t += sdt
	hero.stand_off(foe, float(how.apart), float(how.apart), float(how.from) + float(how.close) - t)
	_follow(t)
	if sdt > 0.0:
		var at: Vector3 = foe.bone_at("spine_03")
		_speed = _speed.lerp((at - _was) / sdt, 0.5)
		_was = at
	if not _shook and how.has("floor") and t >= float(how.floor):
		_shook = true                      # his back meets the floor
		get_node("/root/Feel").burst(foe.bone_at("spine_03") + Vector3(0, 0.05, 0), 0.4, get_parent())
		get_node("/root/Audio").sfx("hit_heavy", 0.75)
		for rig in get_tree().get_nodes_in_group("camera_rig"):
			rig.add_trauma(0.3 * get_node("/root/Feel").shake_scale)
	if t >= float(how.until) or hero.dead or str(hero.shown_clip) != str(how.cain):
		let_go()


## He's placed from Cain as Cain is drawn, so a step, a turn or a drag takes him along.
func _follow(at: float) -> void:
	var from: Node3D = hero.model
	var turn := Basis(Vector3.UP, from.rotation.y)
	# Cain comes to him (stand_off, below); whatever's left over when the hands close, he's pulled the rest of the way.
	var w := smoothstep(float(how.from), float(how.from) + float(how.close), at)
	foe.model.global_position = _from.origin.lerp(from.global_position + turn * Vector3(0, 0, float(how.apart)), w)
	foe.model.rotation.y = lerp_angle(_from.basis.get_euler().y, from.rotation.y + (PI if bool(how.face) else 0.0), w)
	foe.anim.seek(minf(at, foe.anim.get_animation(how.foe).length), true)
	foe.skeleton.notification(Skeleton3D.NOTIFICATION_UPDATE_SKELETON)      # so Cain's hands find him this frame


func let_go() -> void:
	if _done:
		return
	if is_instance_valid(hero):
		hero.touch.let_go()
	if get_node("/root/Settings").get_value("low_graphics"):
		_alone = true                      # no ragdoll to take over: his clip plays out where he is
		return
	_done = true
	foe.held = null
	foe.fall(_speed.limit_length(4.0))
	queue_free()


func _exit_tree() -> void:
	if not _done and is_instance_valid(foe):
		foe.held = null
