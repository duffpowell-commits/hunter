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
	# Human guise: nothing demonic shows, but the shadow already has horns (owner note).
	var h := Rules.layers(0.0)
	for k in ["crack", "horn", "grin", "maw", "bark", "eyes", "halo", "talons", "mass", "stretch"]:
		check(is_zero_approx(float(h[k])), "human form shows no %s" % k)
	check(float(h.horn_shadow) > 0.2 and is_equal_approx(float(h.hair), 1.0), "human: hair on, horns in the shadow")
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
	# Leaf layout: every bone it rides exists on the shared skeleton; human eyes are always there.
	var names := ["Head", "spine_03", "pelvis"]
	for s in ["_l", "_r"]:
		for b in ["lowerarm", "upperarm", "hand", "thigh", "calf", "foot"]:
			names.append(b + s)
	var lay := Rig.leaf_layout()
	for b in lay:
		check(b in names, "leaf bone %s is on the skeleton" % b)
	var human_eyes := 0
	for dd in lay["Head"]:
		if int(dd.kind) == Rig.Kind.EYE and float(dd.appear) < 0.0:
			human_eyes += 1
	check(human_eyes == 2, "two amber human eyes")
	print("CAIN RULES PASS" if fails == 0 else "CAIN RULES FAIL (%d)" % fails)
	quit(1 if fails > 0 else 0)
