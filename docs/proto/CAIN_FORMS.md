# Cain forms prototype (HUNTER-RIG-001, Dec 3, 2026)

Isolated rig prototype: Cain's four forms from the approved v5 concept, on the shared mannequin
skeleton. **Not wired into the game.** No change to the live hero, combat, numbers or saves.
Visual acceptance is Duff's.

The v5 reference sheet stays in Drive ("Hunter - Cain v5 - Approved Celestial Horror Concept.png").
It is not committed because this repo is public.

## How to see it
- Phone (dev APK): open the DEV MENU (tap the version 5 times on the title, or three-finger tap),
  then tap **CAIN FORMS (PROTO)**.
- Controls: left thumb walks. **Hold the round ember button**: stress builds and Cain changes
  (horns, then demon, then break). **Let go**: he settles back to human. Chips 1-4 pin a form,
  AUTO hands control back to stress, and "?" reopens the tutorial card.
- Proof run: `tools/proto_cain_forms.sh`. The last line is `CAIN FORMS PASS`. Renders go to
  `docs/renders/cain_forms/`.

## The four forms (one number, f 0..3)
| f | Form | What shows |
|---|---|---|
| 0 | HUMAN (guise) | Worn brown bomber with brass zip edges, grey tee, dark jeans, scuffed sneakers, dark wavy hair, amber eyes. **His shadow already has horns.** |
| 1 | TRANSITION | Same outfit and silhouette. Ram horns curl out of the hair, gold cracks open on his face, neck and hands, a too-wide toothed grin, his spine hunches and his head tips back. |
| 2 | TRUE DEMON | The outfit dissolves into thorned bark strands with gold filaments. The frame elongates (+13% tall). Long back-sweeping horns, a toothed maw for a face, amber eyes across the body, thin gold halo arcs, blades along the limbs, taloned hands, and talons and roots on the feet. |
| 3 | EMOTIONAL BREAK | A huge mass of feather and blade strands rises from the shoulders and pours from the hips. It adds five more maws, sixteen more eyes and concentric gold rings, one of them tilted like an orbit. The man is barely readable. |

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

## Why the PASS line isn't in autoplay.gd
`scripts/autoplay.gd` and `tests/run_tests.gd` are changed by open PR #42 (another task's lease),
and the `test_cmd` that `tools/test.sh` runs lives in rule-locked `.claude/hooks/guard.cfg`. The
prototype therefore has its own runner. `tools/test.sh` and `tools/autoplay.sh` run unchanged from
main. If this graduates, fold `tests/proto` into `run_tests.gd` and add a CAIN line to autoplay.

## Judgment calls for Duff
- **Canon conflict:** `docs/style-guide.md` and `GOTHIC_INK_ART_DIRECTION.md` describe the live hero
  as a black hoodie with orange forearm veins and an orange rim. The prototype follows v5 (bomber,
  gold cracks, amber rim). The live hero is unchanged. To promote v5, those two docs need updating.
- **Horns in the shadow at rest:** at f=0 the shadow shows about 45% of the horns
  (`shadow_horn_rest`, TUNE). Set it to 0 to keep the shadow clean until he's stressed.
- **Face:** the mannequin head has no modelled face. The prototype adds amber eyes and the grin or
  maw as overlays. A real head model on the same skeleton is the next art step if v5 goes forward.
- **Focus loss** releases the hold, so stress drains and he settles back to human. The prototype
  has nothing to save.
- **Phone budget:** only the chest and hip strand masses cast shadows. Limb and head strands don't,
  which saves a draw per shadow split each.
