extends Node3D
## CAIN FORMS prototype scene (HUNTER-RIG-001, Dec 3 2026). Isolated: reached only from the dev menu
## ("CAIN FORMS (PROTO)") or tools/proto_cain_forms.sh. It never reads or writes a save, and the live
## hero, combat numbers and mechanics are untouched.
## Controls (phone): left thumb = floating stick (walk). Right thumb = HOLD the ember button: stress
## builds and Cain changes (horns -> demon -> break). Let go: he pulls himself back to human.
## Dev chips 1-4 pin a form for looking; AUTO hands it back to stress. Keyboard: WASD, hold Space.

const UI = preload("res://scripts/ui.gd")
const Rules = preload("res://scripts/proto/cain_forms_rules.gd")
const CainRig = preload("res://scripts/proto/cain_rig.gd")
const CameraRig = preload("res://scripts/camera_rig.gd")
const Stick = preload("res://scripts/virtual_stick.gd")
const Check = preload("res://scripts/proto/cain_forms_check.gd")

## Live sliders in DEV MENU -> TUNE (standards/03): the stress feel and the horn length.
const TUNE := {"stress_rise": [0.05, 1.0], "stress_fall": [0.05, 1.5], "form_rate": [0.3, 4.0],
	"shadow_horn_rest": [0.0, 1.0], "shadow_lead": [0.05, 0.6], "horn_len_scale": [0.6, 1.6]}
var stress_rise: float = Rules.DEFAULTS.stress_rise
var stress_fall: float = Rules.DEFAULTS.stress_fall
var form_rate: float = Rules.DEFAULTS.form_rate
var shadow_horn_rest: float = Rules.DEFAULTS.shadow_horn_rest
var shadow_lead: float = Rules.DEFAULTS.shadow_lead
var horn_len_scale := 1.0

var hero: Node3D
var rig: Node
var cam_rig: Node3D
var sun: DirectionalLight3D
var stick: Control
var hold_btn: Button
var meter: ProgressBar
var form_label: Label
var card: VBoxContainer
var stress := 0.0
var form := 0.0
var held := false
var bot_drives := false               # the evidence bot moves Cain itself (true while it runs, except the touch test)
var pinned := -1.0                     # >= 0: a dev chip holds the form here
var hud: CanvasLayer


func _ready() -> void:
	_build_world()
	var C3D: Script = load("res://scripts/character3d.gd")
	hero = C3D.new()
	hero.name = "Cain"
	hero.hero_light = true
	hero.rim = 0.0
	hero.can_swim = false
	hero.use_ragdoll = false
	add_child(hero)
	rig = CainRig.new()
	rig.name = "CainRig"
	add_child(rig)
	rig.setup(hero)
	cam_rig = CameraRig.new()
	cam_rig.pitch_deg = 50.0          # the live game's camera (arena.gd): 50 degrees down, 7.5 m
	cam_rig.distance = 7.5
	cam_rig.follow = hero
	add_child(cam_rig)
	cam_rig.snap()
	face_camera()
	_build_hud()
	add_to_group("tunable")
	var dm := get_node_or_null("/root/DebugMenu")
	if dm != null:
		dm.apply_tune(self)
	if "--cain-check" in OS.get_cmdline_user_args():
		var c: Node = Check.new()
		c.name = "CainCheck"
		bot_drives = true
		add_child(c)
	else:
		show_card()


func rules_cfg() -> Dictionary:
	return {"stress_rise": stress_rise, "stress_fall": stress_fall, "form_rate": form_rate,
		"shadow_horn_rest": shadow_horn_rest, "shadow_lead": shadow_lead}


func _process(dt: float) -> void:
	var cfg := rules_cfg()
	rig.cfg = cfg
	rig.horn_len_scale = horn_len_scale
	var key_hold := Input.is_physical_key_pressed(KEY_SPACE)
	stress = Rules.stress_step(stress, held or key_hold, dt, cfg)
	var target := pinned if pinned >= 0.0 else Rules.form_target(stress)
	form = Rules.form_step(form, target, dt, cfg)
	if not is_equal_approx(form, rig.form):
		rig.set_form(form)
	var mv: Vector2 = stick.vec if stick != null else Vector2.ZERO
	var k := Vector2(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	if k.length() > 0.0:
		mv = k.normalized()
	if not bot_drives:
		hero.move_input = mv
	meter.value = form / 3.0 * 100.0
	form_label.text = Rules.form_name(form) + ("  (PINNED)" if pinned >= 0.0 else "")


# ---------------------------------------------------------------- world

func _build_world() -> void:
	var low: bool = get_node("/root/Settings").get_value("low_graphics")
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("15121a")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("5b5670")           # exploration: cold blue-gray (GOTHIC_INK)
	e.ambient_light_energy = 0.6
	env.environment = e
	add_child(env)
	sun = DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-55), deg_to_rad(-35), 0)
	sun.light_energy = 1.2
	sun.shadow_enabled = not low
	sun.directional_shadow_max_distance = 30.0
	add_child(sun)
	var floor_mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(24, 1, 24)
	floor_mesh.mesh = bm
	floor_mesh.position.y = -0.5
	floor_mesh.material_override = _flat(Color("3a383d"))
	add_child(floor_mesh)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = bm.size
	cs.shape = sh
	cs.position.y = -0.5
	body.add_child(cs)
	add_child(body)
	# A few cracked flagstone strokes and a pillar for scale (no textures, style guide).
	for c in [[Vector3(-1.5, 0, 1.2), 0.5, 2.0], [Vector3(1.8, 0, -0.8), -0.6, 1.6], [Vector3(0.4, 0, -3.0), 1.1, 2.4]]:
		var crack := MeshInstance3D.new()
		var cb := BoxMesh.new()
		cb.size = Vector3(0.05, 0.006, c[2])
		crack.mesh = cb
		crack.material_override = _flat(Color("0d0c0c"))
		crack.position = c[0] + Vector3(0, 0.003, 0)
		crack.rotation.y = c[1]
		add_child(crack)
	var pillar := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(0.8, 3.0, 0.8)
	pillar.mesh = pm
	pillar.position = Vector3(-3.2, 1.5, -2.6)
	pillar.material_override = _flat(Color("2b2a2e"))
	add_child(pillar)


func _flat(c: Color) -> Material:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 1.0
	return m


# ---------------------------------------------------------------- HUD + tutorial card

func _build_hud() -> void:
	hud = CanvasLayer.new()
	hud.layer = 10
	add_child(hud)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UI.theme()
	hud.add_child(root)
	stick = Stick.new()
	stick.set_anchors_preset(Control.PRESET_FULL_RECT)
	stick.anchor_right = 0.5
	stick.anchor_top = 0.35
	root.add_child(stick)
	# Top: what form he's in, and a 4-notch stress meter labelled with the forms.
	var top := VBoxContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 16
	top.offset_right = -16
	top.offset_top = 16
	top.add_theme_constant_override("separation", 6)
	root.add_child(top)
	var title := UI.label("CAIN FORMS  -  PROTOTYPE", 18, UI.DIM)
	top.add_child(title)
	form_label = UI.label("HUMAN", 26, UI.ACCENT)
	top.add_child(form_label)
	meter = ProgressBar.new()
	meter.show_percentage = false
	meter.custom_minimum_size = Vector2(0, 20)
	top.add_child(meter)
	var notches := HBoxContainer.new()
	for n in ["HUMAN", "HORNS", "DEMON", "BREAK"]:
		var l := UI.label(n, 16, UI.DIM)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		notches.add_child(l)
	top.add_child(notches)
	var chips := HBoxContainer.new()
	chips.add_theme_constant_override("separation", UI.GAP)
	chips.alignment = BoxContainer.ALIGNMENT_CENTER
	for i in 4:
		var b := UI.button(str(i + 1), func(): pin(float(i)))
		b.custom_minimum_size = Vector2(UI.MIN_TOUCH, UI.MIN_TOUCH)
		chips.add_child(b)
	var auto := UI.button("AUTO", func(): pin(-1.0))
	auto.custom_minimum_size = Vector2(96, UI.MIN_TOUCH)
	chips.add_child(auto)
	top.add_child(chips)
	# Right thumb: the big HOLD button.
	hold_btn = UI.button("HOLD\nLET IT OUT")
	hold_btn.custom_minimum_size = Vector2(190, 190)
	hold_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	hold_btn.offset_left = -190 - 24
	hold_btn.offset_top = -190 - 40
	hold_btn.offset_right = -24
	hold_btn.offset_bottom = -40
	hold_btn.add_theme_color_override("font_color", UI.key("warn"))
	# Ember ring so the button reads as "the demon one" (shape: the biggest button on screen).
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("2a1a14")
	sb.border_color = Color("ff8a2a")
	sb.set_border_width_all(4)
	sb.set_corner_radius_all(95)
	hold_btn.add_theme_stylebox_override("normal", sb)
	var sp := sb.duplicate()
	sp.bg_color = Color("5a2a12")
	hold_btn.add_theme_stylebox_override("pressed", sp)
	hold_btn.add_theme_stylebox_override("hover", sb)
	hold_btn.button_down.connect(func(): held = true)
	hold_btn.button_up.connect(func(): held = false)
	root.add_child(hold_btn)
	var help := UI.button("?", show_card)
	help.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	help.offset_left = -24 - UI.MIN_TOUCH
	help.offset_right = -24
	help.offset_top = -190 - 40 - UI.GAP - UI.MIN_TOUCH
	help.offset_bottom = -190 - 40 - UI.GAP
	root.add_child(help)
	var hint := UI.label("LEFT THUMB: WALK", 18, UI.DIM)
	hint.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	hint.offset_left = 16
	hint.offset_top = -64
	hint.offset_right = 300
	hint.offset_bottom = -24
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hint)


## Turn Cain toward the camera (start pose; the evidence bot uses it before every shot).
func face_camera() -> void:
	var c: Vector3 = cam_rig.cam.global_position - hero.global_position
	hero.heading = atan2(c.x, c.z)
	hero.model.rotation.y = hero.heading


func pin(f: float) -> void:
	pinned = f
	if f >= 0.0:
		stress = f / 3.0


## The touch tutorial: how the change is triggered here, in four short lines, one button.
func show_card() -> void:
	if card != null:
		return
	card = UI.sheet(hud, 480)
	card.add_child(UI.label("LET IT OUT", 34, UI.key("warn")))
	card.add_child(UI.label("HOLD the round ember button.\nStress builds. Cain changes.", 24))
	card.add_child(UI.label("Keep holding:\nHORNS  >  DEMON  >  BREAK", 24, UI.ACCENT))
	card.add_child(UI.label("LET GO and he pulls himself\nback to human.", 24))
	card.add_child(UI.label("Left thumb: walk.  1-4 pin a form.", 18, UI.DIM))
	card.add_child(UI.button("GOT IT", close_card))


func close_card() -> void:
	UI.close_sheet(card)
	card = null


## The LET IT OUT card is a hint, not a choice, so the first press of any kind closes it: a finger or
## a click anywhere, or Escape / Enter / Space. Why (Torque, Dec 10): on his review build no input
## got past the card and the scene soft-locked. Closing on the press also means a release that never
## arrives (a cancelled touch) can't hold it open.
func _input(e: InputEvent) -> void:
	if card == null:
		return
	var hit: bool = (e is InputEventScreenTouch and e.pressed) \
			or (e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]) \
			or (e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE])
	if hit:
		get_viewport().set_input_as_handled()
		close_card()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		held = false                    # a lost finger can't keep him transformed
		if stick != null and stick.has_method("_release"):
			stick.call("_release")      # and the walking thumb
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_back.call_deferred()


func _back() -> void:
	if card != null:
		close_card()
	else:
		get_node("/root/Loader").go("res://scenes/title.tscn")
