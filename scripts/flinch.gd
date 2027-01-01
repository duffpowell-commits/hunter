extends SkeletonModifier3D
## What a blow does to the body that takes it: pushed the way the blow was going, from the part it landed on, as far as
## the blow was heavy. It lays over whatever clip is playing (a flinch, the first moments of a knockdown, a swing he's
## hit out of) with his feet where they were. Looks only.
## Why (Jan 1, 2027): every hit in the game used to play the same third-of-a-second chest flinch, from whatever side and
## however hard, and the 60 ms freeze on the hit showed him standing straight. Now he's already giving when it freezes.
##
## Character3D.hit() calls start(); step() runs every tick (his own time, so a hit-stop holds it).

const Touch = preload("res://scripts/touch.gd")
const SPINE := ["spine_01", "spine_02", "spine_03"]
const AT_ONCE := 0.5                   # how much of it shows on the frame it lands
const PEAK := 0.055                    # s
const OVER := 0.6                      # s
## Degrees at full weight. tip: the spine goes with the blow (+) or folds over it (-), each of three bones. head: the
## neck and the head, each. hips: metres they're driven. up: metres lifted. turn: how far the shoulders turn for a blow
## from the side, each spine bone.
const GIVE := {
	"head": {"tip": 5.0, "head": 17.0, "hips": 0.05, "up": 0.0, "turn": 5.0, "face": 22.0},
	"jaw": {"tip": 7.0, "head": 21.0, "hips": 0.05, "up": 0.05, "turn": 2.0, "face": 6.0},
	"throat": {"tip": 5.0, "head": 10.0, "hips": 0.06, "up": 0.02, "turn": 2.0, "face": 4.0},
	"collar": {"tip": 4.0, "head": -8.0, "hips": 0.08, "up": 0.0, "turn": 2.0, "face": 0.0},
	"chest": {"tip": 6.0, "head": -9.0, "hips": 0.09, "up": 0.0, "turn": 8.0, "face": 0.0},
	"belly": {"tip": -11.0, "head": -7.0, "hips": 0.16, "up": 0.0, "turn": 6.0, "face": 0.0},
	"back": {"tip": -8.0, "head": 10.0, "hips": 0.05, "up": 0.0, "turn": 0.0, "face": 0.0},
	"shins": {"tip": -9.0, "head": -4.0, "hips": 0.12, "up": 0.0, "turn": 3.0, "face": 0.0}}

var _zone := "chest"
var _way := Vector3.ZERO               # where it was going (world, flat)
var _side := 0.0                       # -1..1: how much it came across him, + = toward his left
var _much := 0.0
var _t := INF


## `way` = the direction the blow travels (world); `side` = how much it came round (a hook) rather than straight.
func start(way: Vector3, zone: String, much: float, side := 0.0) -> void:
	way.y = 0.0
	if way.length() < 0.001 or much <= 0.0:
		return
	_way = way.normalized()
	_zone = zone if GIVE.has(zone) else "chest"
	_side = side
	_much = much
	_t = 0.0


func stop() -> void:
	_t = INF


func step(dt: float) -> void:
	_t += dt


## How far he's gone with it, 0..1 (a little past upright on the way back). Tests read this.
func give() -> float:
	if _t >= OVER:
		return 0.0
	if _t < PEAK:
		return lerpf(AT_ONCE, 1.0, _t / PEAK)
	var u := (_t - PEAK) / (OVER - PEAK)
	return (1.0 - u) * (1.0 - u) * cos(u * 5.2) 


func _process_modification() -> void:
	var w := give() * _much
	var sk := get_skeleton()
	if absf(w) < 0.004 or sk == null:
		return
	var inv := sk.global_transform.basis.orthonormalized().inverse()
	var up := (inv * Vector3.UP).normalized()
	var way := (inv * _way).normalized()
	var tip := up.cross(way).normalized()  # turning about this leans him the way the blow went
	var g: Dictionary = GIVE[_zone]
	var scale := sk.global_transform.basis.get_scale().y
	Touch.plant(sk, func():
		var i := sk.find_bone("pelvis")
		var p := sk.get_bone_global_pose(i)
		p.origin += (way * float(g.hips) - up * 0.03 + up * float(g.up) * 2.0) * w / scale
		sk.set_bone_global_pose(i, p))
	for b in SPINE:
		_turn(sk, b, tip, float(g.tip) * w)
		_turn(sk, b, up, float(g.turn) * _side * w)
	for b in ["neck_01", "Head"]:
		_turn(sk, b, tip, float(g.head) * w)
		_turn(sk, b, up, float(g.face) * _side * w)
	# Arms are loose: they lag behind the chest.
	for b in ["upperarm_l", "upperarm_r"]:
		_turn(sk, b, tip, -14.0 * w)


static func _turn(sk: Skeleton3D, bone: String, axis: Vector3, deg: float) -> void:
	if absf(deg) < 0.01:
		return
	var i := sk.find_bone(bone)
	var g := sk.get_bone_global_pose(i)
	sk.set_bone_global_pose(i, Transform3D(Basis(axis, deg_to_rad(deg)) * g.basis, g.origin))
