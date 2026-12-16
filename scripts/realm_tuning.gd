extends Node
## TUNE sliders for a data-built realm (M6, Dec 16 2026). pews_tuning.gd lists its sliders by
## hand; this one walks the realm's configuration and offers every number it finds, so a new realm
## needs no tuner of its own (AGENTS.md: every gameplay number gets a TUNE slider).
## Slider names start with the realm id ("quarry_boss_walk_speed"), so tuning one realm never
## moves another.

const TUNE := {}                     # the panel asks tune_spec(); this marks the node as tunable
const SECTIONS := ["stalking", "field", "boss", "minions", "finishers", "voice", "heat", "hazards", "weapon_stats"]

var config: Dictionary
var prefix := ""
var _paths := {}                     # slider name -> path into config
var _spec := {}


func _init(realm_id: String, data: Dictionary) -> void:
	config = data
	prefix = realm_id
	for section in SECTIONS:
		if config.has(section):
			_walk(config[section], [section])


func _walk(value: Variant, path: Array) -> void:
	match typeof(value):
		TYPE_DICTIONARY:
			for k in value:
				if not str(k).begins_with("_"):
					_walk(value[k], path + [k])
		TYPE_ARRAY:
			# Positions ([x, y, z]) are layout, not tuning. Phase HP is a list of numbers that is.
			if str(path.back()) == "phase_hp" or (not value.is_empty() and typeof(value[0]) == TYPE_DICTIONARY):
				for i in value.size():
					_walk(value[i], path + [i])
		TYPE_FLOAT, TYPE_INT:
			var slider := prefix + "_" + "_".join(path.map(func(p): return str(p)))
			var v := float(value)
			var whole := is_equal_approx(v, roundf(v)) and absf(v) >= 4.0
			_paths[slider] = path
			# A number that starts above zero can't be dragged to zero: a speed, an HP or a tick of 0
			# freezes the fight (M6 review). Numbers that start at 0 (a knockback) may stay there.
			var lo := 0.0 if v <= 0.0 else (1.0 if whole else minf(v * 0.25, 0.1))
			_spec[slider] = [lo, maxf(absf(v) * 4.0, 1.0), 1.0] if whole else [lo, maxf(absf(v) * 4.0, 1.0)]


func tune_spec() -> Dictionary:
	return _spec


func _ready() -> void:
	add_to_group("tunable")
	get_node("/root/DebugMenu").apply_tune(self)


func _container(path: Array) -> Variant:
	var value: Variant = config
	for i in range(path.size() - 1):
		value = value[path[i]]
	return value


func _get(property: StringName) -> Variant:
	var path: Array = _paths.get(property, [])
	if path.is_empty():
		return null
	return _container(path)[path.back()]


func _set(property: StringName, value: Variant) -> bool:
	var path: Array = _paths.get(property, [])
	if path.is_empty():
		return false
	_container(path)[path.back()] = float(value)
	return true
