extends Node
## Throwaway autoload: one line per physics tick with everything the rules can see.
var f: FileAccess
var n := 0
func _ready() -> void:
	process_priority = 5000
	process_physics_priority = 5000
	process_mode = Node.PROCESS_MODE_ALWAYS
	f = FileAccess.open(OS.get_environment("TRACE_OUT"), FileAccess.WRITE)
func _v(v: Vector3) -> String: return "%.5f,%.5f,%.5f" % [v.x, v.y, v.z]
func _physics_process(_dt: float) -> void:
	n += 1
	var g: Node = get_tree().current_scene
	if g == null or g.get("arena") == null or not is_instance_valid(g.arena):
		f.store_line("%d -" % n)
		return
	var a: Node = g.arena
	var s := "%d %s" % [n, g.get("where") if g.get("where") != null else a.get("realm_id")]
	s += " H %s r%.5f hp%s" % [_v(a.hero.global_position), a.hero.rotation.y, a.hp]
	s += " M %s %.4f" % [a._move.get("id", a._move.get("action", "-")), a._move_age]
	s += " B %s hp%.2f" % [_v(a.dummy.global_position), float(a.dummy_hp)]
	if a.get("_foes") != null:
		for x in a._foes:
			s += " F %s hp%.2f" % [_v(x.actor.global_position), float(x.hp)]
	f.store_line(s)
