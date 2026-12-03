extends SceneTree
## Rule tests for the CAIN FORMS prototype (HUNTER-RIG-001). Headless, no rendering:
##   godot --headless --path . --script tests/proto/test_cain_forms.gd   -> "CAIN RULES PASS"
## Kept apart from tests/run_tests.gd on purpose: that file is leased to another open PR (#42).

const Rules = preload("res://scripts/proto/cain_forms_rules.gd")
const Rig = preload("res://scripts/proto/cain_rig.gd")

var fails := 0


func check(c: bool, msg: String) -> void:
	if not c:
		fails += 1
		print("FAIL " + msg)


func _initialize() -> void:
	# Four named forms at 0, 1, 2, 3.
	check(Rules.form_name(0.0) == "HUMAN" and Rules.form_name(1.0) == "TRANSITION"
		and Rules.form_name(2.0) == "TRUE DEMON" and Rules.form_name(3.0) == "EMOTIONAL BREAK", "form names")
	# Human guise at rest: nothing demonic shows, and (v5 refinement, Dec 3) the shadow is clean too.
	var h := Rules.layers(0.0)
	for k in ["crack", "horn", "horn_shadow", "grin", "maw", "bark", "eyes", "halo", "talons", "mass", "stretch", "strain", "face_grin"]:
		check(is_zero_approx(float(h[k])), "human form at rest shows no %s" % k)
	check(is_equal_approx(float(h.hair), 1.0), "human: hair on")
	_shadow_tests()
	# Transition: horns, cracks, grin; still his outfit (no bark) and still human-shaped.
	var t := Rules.layers(1.0)
	check(is_equal_approx(float(t.horn), 1.0) and is_equal_approx(float(t.crack), 1.0) and is_equal_approx(float(t.grin), 1.0), "transition: horns, cracks, grin")
	check(float(t.bark) < 0.01 and float(t.mass) < 0.01 and float(t.stretch) < 0.01, "transition keeps the outfit and silhouette")
	# True demon: bark, eyes, halo, talons, swept horns; not yet the break.
	var d := Rules.layers(2.0)
	for k in ["bark", "eyes", "halo", "talons", "sweep", "maw", "stretch"]:
		check(float(d[k]) > 0.99, "true demon has %s" % k)
	check(float(d.mass) < 0.01 and float(d.hair) < 0.01, "true demon: no break mass, hair gone")
	check(is_equal_approx(float(Rules.layers(3.0).mass), 1.0), "break: full mass")
	# Every layer is continuous: a tiny form step is a tiny layer step.
	var worst := 0.0
	var prev := Rules.layers(0.0)
	for i in range(1, 3001):
		var now := Rules.layers(float(i) / 1000.0)
		for k in now:
			worst = maxf(worst, absf(float(now[k]) - float(prev[k])))
		prev = now
	check(worst < 0.01, "layers are smooth in the form (worst step %.4f per 0.001)" % worst)
	# Stress: held builds, released drains, clamped 0..1; form chases at a capped rate.
	check(is_equal_approx(Rules.stress_step(0.5, true, 1.0), 0.8) and is_equal_approx(Rules.stress_step(0.5, false, 1.0), 0.05), "stress rise/fall")
	check(Rules.stress_step(0.99, true, 1.0) == 1.0 and Rules.stress_step(0.01, false, 1.0) == 0.0, "stress clamps")
	check(is_equal_approx(Rules.form_step(0.0, 3.0, 0.1), 0.14), "form moves at most form_rate per second")
	# Outfit zones from the v5 sheet on the mannequin's bind pose.
	check(Rig.zone_of(Vector3(0.0, 1.25, 0.13), "spine_03") == Rig.Zone.TEE, "open bomber shows the grey tee")
	check(Rig.zone_of(Vector3(0.15, 1.30, 0.05), "spine_03") == Rig.Zone.JACKET, "jacket on the chest sides")
	check(Rig.zone_of(Vector3(0.09, 0.5, 0.05), "calf_l") == Rig.Zone.JEANS, "jeans")
	check(Rig.zone_of(Vector3(0.09, 0.01, 0.1), "foot_l") == Rig.Zone.SOLE, "sneaker sole")
	check(Rig.zone_of(Vector3(0.0, 1.80, 0.0), "Head") == Rig.Zone.HAIR, "hair on top")
	check(Rig.zone_of(Vector3(0.0, 1.66, 0.10), "Head") == Rig.Zone.SKIN, "face is skin")
	check(Rig.zone_of(Vector3(0.75, 1.44, 0.0), "hand_l") == Rig.Zone.SKIN, "hands are skin")
	# Horn curve: grows from nothing, ram horns curl back over, demon horns sweep long and back.
	check(Rig.horn_point(1.0, 0.0, 0.0, 1.0).length() < 1e-5, "an ungrown horn has no length")
	var ram := Rig.horn_point(1.0, 1.0, 0.0, 1.0)
	var demon := Rig.horn_point(1.0, 1.0, 1.0, 1.0)
	check(ram.length() < demon.length(), "demon horns reach further than ram horns")
	check(demon.z < -0.1, "demon horns sweep back (z %.2f)" % demon.z)
	check(Rig.horn_point(1.0, 1.0, 0.0, -1.0).x < 0.0 and ram.x > 0.0, "horns mirror per side")
	# Leaf layout: every bone it rides exists on the shared skeleton. The modelled mesh brings its own
	# eyes, hair and mouth, so those leaves exist only for the old mannequin look.
	var names := ["Head", "spine_03", "pelvis"]
	for s in ["_l", "_r"]:
		for b in ["lowerarm", "upperarm", "hand", "thigh", "calf", "foot"]:
			names.append(b + s)
	var lay := Rig.leaf_layout(true)
	for b in lay:
		check(b in names, "leaf bone %s is on the skeleton" % b)
	check(_count(lay, func(dd): return float(dd.appear) < 0.0) == 0, "modelled: no leaf visible at rest (eyes, hair are geometry)")
	check(_count(Rig.leaf_layout(false), func(dd): return int(dd.kind) == Rig.Kind.EYE and float(dd.appear) < 0.0) == 2,
		"mannequin fallback keeps its two leaf eyes")
	_organic_tests(lay)
	_face_layer_tests()
	print("CAIN RULES PASS" if fails == 0 else "CAIN RULES FAIL (%d)" % fails)
	quit(1 if fails > 0 else 0)


func _count(lay: Dictionary, pred: Callable) -> int:
	var n := 0
	for b in lay:
		for dd in lay[b]:
			if pred.call(dd):
				n += 1
	return n


## Shadow horns (v5 refinement): none at rest, they lead the real horns, smoothly, both ways.
func _shadow_tests() -> void:
	var cfg := Rules.DEFAULTS.duplicate()
	check(is_zero_approx(Rules.shadow_horn(0.0, cfg)), "shadow horns: zero at rest by default")
	check(is_zero_approx(Rules.shadow_horn(0.04, cfg)), "shadow horns: a flicker of stress shows nothing")
	check(Rules.shadow_leads(cfg), "shadow horns lead the real horns over the whole range")
	# Positive: while the real horns are still hidden, the shadow already shows them.
	var f := Rules.HORN_FROM - 0.02
	check(is_zero_approx(Rules.layers(f).horn) and Rules.layers(f).horn_shadow > 0.3,
		"at f %.2f: no real horn, shadow %.2f" % [f, Rules.layers(f).horn_shadow])
	var full_at := -1.0
	for i in 301:
		if full_at < 0.0 and Rules.shadow_horn(float(i) / 100.0, cfg) >= 0.999:
			full_at = float(i) / 100.0
	check(full_at > 0.0 and full_at < Rules.HORN_TO - 0.1, "shadow full at f %.2f, before the real horns (%.2f)" % [full_at, Rules.HORN_TO])
	# Smooth: no step in the shadow larger than its smoothstep slope allows.
	var worst := 0.0
	for i in range(1, 3001):
		worst = maxf(worst, absf(Rules.shadow_horn(i / 1000.0, cfg) - Rules.shadow_horn((i - 1) / 1000.0, cfg)))
	check(worst < 0.003, "shadow horns grow smoothly (worst step %.4f per 0.001)" % worst)
	# The TUNE slider still works: a raised rest shows that much at rest and still leads.
	var lifted := cfg.duplicate()
	lifted.shadow_horn_rest = 0.45
	check(is_equal_approx(Rules.shadow_horn(0.0, lifted), 0.45) and Rules.shadow_leads(lifted), "shadow_horn_rest slider lifts the rest")
	# Negative: the validator catches a shadow that lags (no lead) or a wrong resting value.
	var lag := cfg.duplicate()
	lag.shadow_lead = 0.0
	check(not Rules.shadow_leads(lag), "NEG: no lead is rejected")
	var behind := cfg.duplicate()
	behind.shadow_lead = -0.2
	check(not Rules.shadow_leads(behind), "NEG: a shadow behind the horns is rejected")
	# Reversible: the same stress curve down brings the shadow back to exactly zero.
	var s := 0.0
	var form := 0.0
	for i in 600:
		s = Rules.stress_step(s, i < 240, 1.0 / 60.0)
		form = Rules.form_step(form, Rules.form_target(s), 1.0 / 60.0)
	check(is_zero_approx(form) and is_zero_approx(Rules.layers(form).horn_shadow), "shadow horns gone again after release")


## The face shape keys follow stress: strain rises first, then hands over to the grin; both 0..1.
func _face_layer_tests() -> void:
	check(Rules.layers(0.4).strain > 0.5 and Rules.layers(0.4).face_grin < 0.01, "f 0.4: strained, no grin yet")
	check(Rules.layers(1.0).face_grin > 0.99 and Rules.layers(1.0).strain < 0.01, "f 1: full grin, strain gone")
	for i in 31:
		var l := Rules.layers(float(i) / 10.0)
		check(l.strain >= 0.0 and l.strain <= 1.0 and l.face_grin >= 0.0 and l.face_grin <= 1.0
			and l.strain + l.face_grin <= 1.0 + 1e-5, "face keys in range at f %.1f" % (float(i) / 10.0))


## Organic celestial horror (v5 refinement): feathers and bark strands, restrained gold.
func _organic_tests(lay: Dictionary) -> void:
	var feathers := _count(lay, func(dd): return int(dd.kind) == Rig.Kind.BLADE)
	var eyes := _count(lay, func(dd): return int(dd.kind) == Rig.Kind.EYE)
	var maws := _count(lay, func(dd): return int(dd.kind) == Rig.Kind.MAW)
	check(feathers > 50 and eyes > 15 and maws > 4, "demon/break has feathers %d, eyes %d, maws %d" % [feathers, eyes, maws])
	check(Rig.RING_SIZES.size() <= 3, "restrained gold: at most 3 arcs (%d)" % Rig.RING_SIZES.size())
	for r in Rig.RING_SIZES:
		check(float(r[0]) > 0.1 and float(r[0]) <= 0.7, "every arc stays partial (%.2f of a circle)" % float(r[0]))
	# Eyes and maws are integrated: each one's centre sits on a feather or bark strand of its bone
	# (sampled along the strand's real curl), not floating beside it.
	var loose := 0
	for b in lay:
		for dd in lay[b]:
			if b == "Head" and int(dd.kind) == Rig.Kind.MAW:
				continue                                   # the face maw sits on the head itself
			if int(dd.kind) == Rig.Kind.EYE or int(dd.kind) == Rig.Kind.MAW:
				var c: Vector3 = (dd.p as Vector3) + (dd.dir as Vector3).normalized() * float(dd.len) * 0.5
				var near := 99.0
				for ff in lay[b]:
					if int(ff.kind) == Rig.Kind.BLADE or int(ff.kind) == Rig.Kind.BARK:
						for k in 21:
							near = minf(near, Rig.strand_frame(ff, float(k) / 20.0).origin.distance_to(c))
				if near > 0.05:
					loose += 1
	check(loose == 0, "every eye/maw grows on a strand (%d floating)" % loose)
	# NEG: an eye moved off its strand is caught by the same measure.
	var host: Dictionary = lay["spine_03"][0]
	var stray := Rig._on(host, 0.5, 0.05, 0.03, Rig.Kind.EYE, 2.0)
	stray.p = (stray.p as Vector3) + Vector3(0.3, 0, 0)
	var c2: Vector3 = (stray.p as Vector3) + (stray.dir as Vector3) * 0.025
	var n2 := 99.0
	for k in 21:
		n2 = minf(n2, Rig.strand_frame(host, float(k) / 20.0).origin.distance_to(c2))
	check(n2 > 0.05, "NEG: a stray eye is detected (%.2f m off)" % n2)
	# No metal armour, no generic spikes: no hard plates exist, and strands curl (straight spikes don't).
	var straight := _count(lay, func(dd): return (int(dd.kind) == Rig.Kind.BLADE) and absf(float(dd.curl)) < 0.2)
	check(straight == 0, "feathers curl; no straight spikes (%d)" % straight)
	var bark := _count(lay, func(dd): return int(dd.kind) == Rig.Kind.BARK)
	check(bark > 30, "bark strands overlap the feathers (%d)" % bark)
