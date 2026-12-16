# Cain forms prototype (HUNTER-RIG-001, Dec 3, 2026; v5 visual refinement same day)

Isolated rig prototype: Cain's four forms from the approved v5 concept, on the shared mannequin
skeleton. **Not wired into the game.** No change to the live hero, combat, numbers or saves.
Visual acceptance is Duff's.

The v5 reference sheet stays in Drive ("Hunter - Cain v5 - Approved Celestial Horror Concept.png").
It is not committed because this repo is public.

## How to see it
- Phone (dev APK): open the DEV MENU (tap the version 5 times on the title, or three-finger tap),
  then tap **CAIN FORMS (PROTO)**.
- Controls: left thumb walks (both thumbs at once work; CAIN TOUCH checks it). **Hold the round ember button**: stress builds and Cain changes
  (horns, then demon, then break). **Let go**: he settles back to human. Chips 1-4 pin a form,
  AUTO hands control back to stress, and "?" reopens the tutorial card.
- Proof run: `tools/proto_cain_forms.sh`. The last line is `CAIN FORMS PASS`. Renders go to
  `docs/renders/cain_forms/`.

## The four forms (one number, f 0..3)
| f | Form | What shows |
|---|---|---|
| 0 | HUMAN (guise) | Modelled mesh (`assets/models/cain_v5.glb`): worn brown bomber with a ribbed stand-up collar, cuffs and hem, brass zip edges and a sleeve pocket, open over a grey tee; dark jeans; chunky sneakers; dark wavy hair; amber eyes. **His shadow is clean at rest** and grows horns first as stress rises (before the real horns). |
| 1 | TRANSITION | Same outfit and silhouette. Ram horns curl out of the hair, gold cracks open on his face, neck and hands, a too-wide toothed grin, his spine hunches and his head tips back. |
| 2 | TRUE DEMON | The outfit dissolves into bark strands with gold filaments. The frame elongates (+13% tall). Long back-sweeping horns, a toothed maw for a face, a mantle of overlapping dark feathers and bark strands lying down his back, a swept feather mane, amber eyes opening on the strands, bark wound along the limbs, bark talons and floor roots, two thin partial gold arcs. |
| 3 | EMOTIONAL BREAK | A huge mass of dark feathers with bark strands twisting between them rises from the shoulders and pours from the hips. Five more maws and sixteen more eyes open **on** the feathers. Three thin partial gold arcs, the last tilted like an orbit. The man is barely readable. No metal, no plates, no straight spikes. |

Each visual layer is a smoothstep of f (`scripts/proto/cain_forms_rules.gd` `layers()`), and f
changes at no more than 1.4 per second, so nothing pops. Stress drives the form. Corruption and
morality play no part (owner note, Dec 2).

## Files (all new, except one dev-menu line)
- `scenes/proto/cain_forms.tscn` and `scripts/proto/cain_forms.gd`: the scene, HUD, tutorial card,
  and TUNE sliders (`stress_rise`, `stress_fall`, `form_rate`, `shadow_horn_rest`, `horn_len_scale`).
- `scripts/proto/cain_forms_rules.gd`: rules with no nodes. Stress, form, and every layer curve.
- `scripts/proto/cain_rig.gd`: dresses a `Character3D` as Cain. It bakes vertex-colour outfit
  zones from the bind pose and bone weights into a **new** mesh copy, so other mannequins stay as
  they are. It also builds the horns, bone-parented "leaves" and rings.
- `scripts/proto/cain_posture.gd`: a `SkeletonModifier3D` for hunch, head-back and slump. It runs
  after the clips, foot IK and look-at.
- `shaders/proto/`: body (toon + cracks + bark dissolve), horn + horn ink (vertex-bent tube, house
  3 px outline), leaf (one strip mesh drawn as blade, eye, maw or hair), ring (gold arcs), and
  shared noise and toon light.
- `scripts/proto/cain_forms_check.gd` + `tools/proto_cain_forms.sh`: the evidence bot.
  `tests/proto/test_cain_forms.gd`: rule tests (`CAIN RULES PASS`).
- `scripts/debug_menu.gd`: one button, "CAIN FORMS (PROTO)".

Everything is procedural and free. It uses no paid generation, no new model files and no textures.

## v5 refinement (Dec 3, same task): what changed
- **Shadow horns:** `shadow_horn_rest` default 0 (TUNE slider kept, 0..1). New `shadow_lead` (TUNE,
  default 0.30 form units): the shadow's horns grow over the same window as the real horns, that much
  earlier, so the shadow always shows them first and never less. At rest the shadow casters are
  hidden, so nothing extra is drawn. `Rules.shadow_horn()` / `Rules.shadow_leads()`.
- **Modelled human guise:** `assets/models/cain_v5.glb`, 4,979 tris, one material, built by
  `tools/blender/build_cain_v5.py` in free Blender 4.2 LTS (provenance: `assets/models/SOURCES.md`).
  Original low-poly head with a modelled nose, brow, cheekbones, lips, chin, ears, amber eyes
  (pupil, iris, white) under modelled upper and lower lids, modelled brows (Dec 5: they replaced
  the painted brow band, which read as a smear) and teeth behind the lips. Shape keys `strained` (brows down and in, squint,
  lips pressed, jaw set) and `grin` (too-wide, corners pulled up and back, lips part over teeth). The
  bomber is real geometry now: pushed-out body and sleeves, stand-up collar, cuffs, hem, zip edges,
  sleeve pocket; sneakers have a sole lip. Vertex colour red carries the outfit zone (/15).
- **Same rig:** the mesh is worn on the hero's own `Skeleton3D` (bind poses rebuilt by bone name from
  that skeleton's rest; the GLB's rest matches UAL1 to 1e-6 m). Clips, the AnimationTree, foot IK
  and look-at are the hero's own and untouched. Scale and feet on y = 0 unchanged.
- **Face follows stress:** `strain` rises from f 0.05 and hands over to `face_grin` by f 1. Nothing
  else drives it. Pin an expression with `rig.expression = "neutral" | "strained" | "grin"`.
- **Organic celestial horror:** blade spikes became curled dark feathers (soft barbs, ragged tips, a
  hairline gold shaft) plus a new bark-strand kind (fibrous, twisted, a dim gold groove). Eyes and
  maws are placed on a strand's real curve (`_on()`, `strand_frame()`), so they grow out of the mass.
  Gold arcs cut from four to three, thinner, at most 42% of a circle. Shaders stay matte.
- **Multitouch:** checked, not changed. With the left thumb on the stick (finger 0), a second finger
  presses the HOLD button in Godot 4.7 (red-run Dec 3: the check passed with no extra handler), so the
  button stays a plain Button. CAIN TOUCH guards it.
- **Focus loss** also releases the walking thumb.
- Unchanged: the stress curves, the form rate cap, the four forms' thresholds, reversibility, and no
  link to corruption, morality, damage, abilities or progression.

## Proof (v5 run)
`tools/proto_cain_forms.sh` -> `CAIN FORMS PASS`. New lines: CAIN MODEL (+NEG), CAIN FOCUS (with a
still-holding control), CAIN TOUCH (+NEG), CAIN FACE CLIP, CAIN CLIP skull, CAIN SHADOW rest (pixel
diff 0) and leads (pixel diff > 0), CAIN SAVES NEG, CAIN PERF for the stock mannequin, the Cain mesh
alone and each form. Rule tests add shadow positives/negatives, face-key range, and the organic
layout checks (eyes/maws on strands, NEG stray eye, no straight spikes, arcs partial).
`--only=looks` renders the face sheet and close-ups in ~15 s for art iteration (no checks).
Evidence log: `docs/renders/cain_forms/evidence.txt`. Face views: `face_<neutral|strained|grin>_<front|three_quarter|side>.png`.

## Why the PASS line isn't in autoplay.gd
`scripts/autoplay.gd` and `tests/run_tests.gd` are changed by open PR #42 (another task's lease),
and the `test_cmd` that `tools/test.sh` runs lives in rule-locked `.claude/hooks/guard.cfg`. The
prototype therefore has its own runner. `tools/test.sh` and `tools/autoplay.sh` run unchanged from
main. If this graduates, fold `tests/proto` into `run_tests.gd` and add a CAIN line to autoplay.

## Judgment calls for Duff
- **Canon conflict:** `docs/style-guide.md` and `GOTHIC_INK_ART_DIRECTION.md` describe the live hero
  as a black hoodie with orange forearm veins and an orange rim. The prototype follows v5 (bomber,
  gold cracks, amber rim). The live hero is unchanged. To promote v5, those two docs need updating.
- **Horns in the shadow at rest:** resolved Dec 3: 0 at rest; they lead the real horns (`shadow_lead`).
- **Face:** resolved Dec 3: modelled head with three expressions. Dec 5 refinement (less mannequin):
  smaller eyes set deeper under lids (less white showing), solid brow geometry, firmer nose bridge and
  brow ridge, narrower mouth; body budget 1650 -> 1440 tris to pay for it. Still low-poly; judge it on the phone.
- **Captions (checked Dec 5, not changed here):** a two-line caption (`Subs`, top at 78%) clears every
  button at 390x844 and 360x800 but covers the MOVE / TAP · HOLD · SWIPE pad labels; on a 9:16 phone
  (360x640) it covers the top 6 px of DODGE (input passes through). Shared layout: needs its own fix.
- **Canon:** the two style docs now carry v5 as the *proposed* authoritative design, clearly apart from
  the live hero, which is unchanged until Duff approves.
- **Focus loss** releases the hold, so stress drains and he settles back to human. The prototype
  has nothing to save.
- **Phone budget:** only the chest and hip strand masses cast shadows. Limb and head strands don't,
  which saves a draw per shadow split each.
