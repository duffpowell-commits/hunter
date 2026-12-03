extends RefCounted
## Cain's four forms as ONE number (HUNTER-RIG-001 prototype, Dec 3 2026). Rules only, no nodes.
##   f = 0 human guise, 1 transition (emergence), 2 true demon, 3 emotional break.
## Every visual layer is a smoothstep of f, and f moves at a capped rate, so no change can pop.
## Stress drives it (owner notes, Dec 2): hold = stress builds, let go = it drains and Cain pulls
## himself back. It is NOT tied to corruption or morality. Isolated: nothing in the live game reads this.

const FORMS := ["HUMAN", "TRANSITION", "TRUE DEMON", "EMOTIONAL BREAK"]
## Tunable numbers (the prototype's TUNE sliders point at these names on the scene).
const DEFAULTS := {
	"stress_rise": 0.30,        # stress per second while held (0 -> 1 in about 3.3 s)
	"stress_fall": 0.45,        # stress per second drained after letting go
	"form_rate": 1.4,           # most the form may change per second (the no-pop cap)
	"shadow_horn_rest": 0.45,   # how much horn his shadow shows while he looks fully human
}
const LAYERS := ["crack", "horn", "horn_shadow", "sweep", "grin", "maw", "hunch", "bark", "stretch",
	"eyes", "halo", "talons", "mass", "hair", "rim"]


static func stress_step(stress: float, held: bool, dt: float, cfg: Dictionary = DEFAULTS) -> float:
	var rate: float = float(cfg.stress_rise) if held else -float(cfg.stress_fall)
	return clampf(stress + rate * dt, 0.0, 1.0)


## Where the form is heading for a stress level: linear, 0..3.
static func form_target(stress: float) -> float:
	return clampf(stress, 0.0, 1.0) * 3.0


## One frame of the form chasing its target, never faster than form_rate.
static func form_step(f: float, target: float, dt: float, cfg: Dictionary = DEFAULTS) -> float:
	return move_toward(f, target, float(cfg.form_rate) * dt)


## The form's name for HUD text: the nearest whole form.
static func form_name(f: float) -> String:
	return FORMS[clampi(int(round(f)), 0, 3)]


static func _ss(a: float, b: float, x: float) -> float:
	return smoothstep(a, b, x)


## Every visual layer for form f, each 0..1 (horn_shadow too). The rig only reads these.
static func layers(f: float, cfg: Dictionary = DEFAULTS) -> Dictionary:
	var rest := float(cfg.shadow_horn_rest)
	return {
		"crack": _ss(0.25, 1.0, f),                     # gold cracks across face, neck, hands
		"horn": _ss(0.35, 1.0, f),                      # visible horns push out of the hair
		"horn_shadow": lerpf(rest, 1.0, _ss(0.0, 0.6, f)),   # his shadow had horns all along
		"sweep": _ss(1.2, 2.0, f),                      # ram curl -> big back-curving horns
		"grin": _ss(0.5, 1.0, f),                       # too-wide sharp grin
		"maw": _ss(1.3, 2.0, f),                        # the grin becomes the face
		"hunch": _ss(0.3, 1.0, f) * (1.0 - _ss(1.3, 2.0, f)) + 0.6 * _ss(2.2, 3.0, f),
		"bark": _ss(1.1, 1.9, f),                       # body rewoven as thorned bark strands
		"stretch": _ss(1.2, 2.0, f),                    # human proportions, elongated
		"eyes": _ss(1.4, 2.0, f),                       # many amber eyes open across the body
		"halo": _ss(1.55, 2.0, f),                       # thin gold halo arcs
		"talons": _ss(1.3, 2.0, f),                     # taloned feet rooting into the floor
		"mass": _ss(2.15, 2.95, f),                     # the break: feather/blade mass, maws, rings
		"hair": 1.0 - _ss(1.5, 2.0, f),                 # hair sinks into the bark
		"rim": 0.25 + 0.75 * _ss(0.3, 2.0, f),          # warm amber rim grows with him
	}
