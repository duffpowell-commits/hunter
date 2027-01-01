# Animation receipts: Cain's combat set (Dec 17, 2026)

Workstream B of the Meshy + animation pass (Torque, at Duff's direction). Built by Claude on
Godot 4.8 stable (`4.8.stable.official.6b1d9928d`). Every clip below plays on Cain's rig: the
Quaternius universal skeleton (65 bones, UE5 mannequin names) in `assets/models/ual1_standard.glb`.

Contact sheet (each clip frozen near mid-swing on Cain, toon + ink, labelled role / pack / clip):
`docs/renders/anim_combat_set.png`. Regenerate: `xvfb-run -a godot --path . --rendering-driver opengl3
--resolution 240x300 --script tools/render_combat_set.gd -- docs/renders/anim_combat_set.png`.

## Set 1: Quaternius Universal Animation Library 1 ("Standard")
| | |
|---|---|
| Source | quaternius.itch.io/universal-animation-library, already in the repo since Milestone 0 |
| File | `assets/models/ual1_standard.glb`, sha256 `69591853d817488edaa8fd9bf8fc1d821eaeaf789f8627b3cd23b41c4ed67997` |
| License | CC0 1.0 (public domain) |
| Clips | 42 (+ `A_TPose`) |
| Retarget | None. This file *is* Cain's rig; its clips are native. |
| In the combat set | Idle, Sword_Idle, Walk, Jog_Fwd, Sprint, Punch_Jab, Punch_Cross, Sword_Attack, Crouch_Idle, Crouch_Fwd, Roll, Hit_Chest, Hit_Head, Death01, Spell_Simple_Shoot, Spell_Simple_Idle |

## Set 2: Quaternius Universal Animation Library 2 ("Standard", root-motion export)
| | |
|---|---|
| Source | quaternius.itch.io/universal-animation-library-2 (`UAL2_Standard_RM.glb`), already in the repo |
| File | `assets/models/ual2_standard.glb`, sha256 `814eee878f82934992d3ea746c539df25e981487109c591f5efbb8dd03286f99` |
| License | CC0 1.0 (public domain) |
| Clips | 42 (+ `A_TPose`), loaded as library `ual2/` |
| Retarget | None (zero retarget, per BUILD_SPEC): same 65-bone skeleton, tracks land on Cain's bones as-is. |
| In the combat set | Melee_Hook, Sword_Regular_A/B/C, Sword_Heavy_Combo, Sword_Regular_Combo, Sword_Block, Slide_Start, Hit_Knockback |

UAL 1 + 2 were already integrated before this pass (MOVEMENT_3D.md); this pass adds no UAL bytes,
only the combat-set checklist and the proof that each clip plays.

## Set 3: KayKit Character Animations (Rig_Medium), version 1.1
| | |
|---|---|
| Creator / source | Kay Lousberg, kaylousberg.itch.io/kaykit-character-animations (free tier, 1.1, Dec 10 2025) |
| How it was fetched | itch.io is blocked from the build sandbox, so the free-tier glTF files came from the public mirror `github.com/series-ai/jam-ready-assets` @ `b1537f17aae997fb4f6b33fbd1e4a91c56f08b08`, path `kaykit-character-animations/3D/characters/Animations/gltf/Rig_Medium/`. Every file's sha256 matches the mirror's Git LFS pointer. No money spent. |
| License | CC0 1.0. Creator's text kept verbatim in `assets/models/kaykit_src/License.txt` ("free to use in personal, educational and commercial projects"; credit optional: "Kay Lousberg, www.kaylousberg.com"). |
| Sources kept | `assets/models/kaykit_src/` (has `.gdignore`, so it never ships or imports): |
| | `Rig_Medium_CombatMelee.glb` c55e6ec1c79e83ae21d46fe1cd921c1b64be8b9a524a24517e51c6ba99231459 (21 clips) |
| | `Rig_Medium_CombatRanged.glb` 7fef1fc0e7b0feafd34b8e12d23f514c8c1f9d068047a691b854b56f1774dff5 (19) |
| | `Rig_Medium_General.glb` 5f725c0f745f36078c7238968cd5c04843cbc6260689eb6e7f5e2bbd7ffdd7ad (14) |
| | `Rig_Medium_MovementAdvanced.glb` 8b2317cf81e3f24149e4b791c27e1932bebd46cd378ed962e7d27d642fad8c56 (12) |
| | `Rig_Medium_MovementBasic.glb` 11422afd50abf7e8c92ea107e2e0bc94abd38023d6d15f55ad580347efbfa29e (10) |
| Not taken | Simulation (13), Special (14, skeleton-monster clips) and Tools (28): not combat. Rig_Large: other proportions, not needed. The mirror's paid-tier `.blend` sources were not used. |
| Clip count | **76** retargeted (T-Pose dropped from each set), library `kaykit/` |
| Output | `assets/anim/kaykit_ual.res` (AnimationLibrary, compressed), sha256 `7ef5523b166b589e8cf904a47b3f7ac5d26c7372c584a515331c2175ff25414d`. The bake is deterministic: re-running gives the same hash. |
| Retarget | One pass, Rig_Medium -> universal rig: `godot --headless --path . --script tools/retarget_kaykit.gd`. |
| In the combat set | Melee_Unarmed_Idle, Running_Strafe_Left/Right, Walking_Backwards, Melee_Unarmed_Attack_Punch_A, **Melee_Unarmed_Attack_Kick** (UAL has no kick), Melee_1H_Attack_Slice_Diagonal, Melee_1H_Attack_Stab, Melee_2H_Attack_Chop, Melee_1H_Attack_Jump_Chop, Melee_2H_Attack_Spin, Melee_Block, Melee_Blocking, Melee_Block_Hit, Melee_Block_Attack, Sneaking, Crouching, Dodge_Left/Right/Backward/Forward (UAL has no side-steps), Hit_A, Hit_B, Death_A, Death_B, Ranged_Magic_Spellcasting, Ranged_Magic_Shoot, Ranged_Magic_Summon, Ranged_Magic_Raise |

### Retarget notes
- Both rigs rest in a T-pose, Y-up, facing +Z, left arm on +X (checked in engine), so each bone's
  world rotation away from rest transfers directly; no pose-matching step was needed.
- Bone map (KayKit -> UAL): hips->pelvis, spine->spine_01, chest->spine_03, head->Head,
  upperarm/lowerarm->upperarm/lowerarm, wrist->hand, upperleg->thigh, lowerleg->calf, foot->foot,
  toes->ball. KayKit's `hand.*` and `handslot.*` are prop slots and are ignored.
- UAL bones KayKit doesn't have: spine_02 and neck_01 take half of their neighbours' bend;
  clavicles follow the chest. Fingers keep the mannequin's rest (open hand): **KayKit punches show
  open hands, not fists.**
- Hip travel is scaled by leg length (KayKit legs 0.26 m, Cain's 0.81 m, x3.1) and turned into
  the pelvis's parent space (UAL's root bone is Blender Z-up). A per-frame floor guard lifts the
  pelvis when Cain's lowest foot would sink below KayKit's (lying, kneeling): without it Death_A put
  a foot 0.22 m under the floor.

### Known limits (honest flags)
- **Arms read wide.** KayKit is chibi with a broad body, so its arms hang well out from the torso.
  On Cain's slimmer build idles, runs and casts look "gorilla-armed" (contact sheet cells 6, 50-52).
  A shoulder-angle correction is possible later; not done here.
- **KayKit runs bounce.** The x3.1 hip scale makes run/strafe hips bob about 0.3 m (UAL jog: about
  0.07 m). Fine for dodges and hops, too much for gameplay locomotion, so play keeps UAL's loco.
- **No contact fixes.** Hand-to-body and hand-to-weapon contacts aren't re-solved (chibi arms are
  shorter); blocks and 2H chops may not meet a weapon held in the right hand.
- Not hand-tuned per clip and not playtested on a phone. Nothing in normal play uses a KayKit clip
  yet: `data/moves.json` still picks every in-game move. Wiring them in (block, kick, side dodges,
  devil spellcast) is a design call for Duff/Torque.

## Proof (this branch)
- `tools/test.sh` -> `TESTS PASS` (92 tests). `test_combat_set_plays_on_cain`: every clip in
  `data/anim_combat_set.json` is on Cain's AnimationPlayer, every track hits one of his bones,
  the pose moves, stays finite, starts upright and keeps a foot on (not through) the floor; plus the
  KayKit kick runs through Cain's own AnimationTree as an action. Seen red first: removing the
  `kaykit` library fails it, and the pre-fix hip bake fails the floor check.
- `tools/autoplay.sh` -> `ANIM COMBAT SET PASS (54 clips in 10 roles on the hero, 29 retargeted KayKit)`
  then `AUTOPLAY PASS`, in the real training arena on the live hero.

## Set 4: Cain's own moves, baked from the sets above (Dec 22, 2026)
| | |
|---|---|
| Output | `assets/anim/cain_moves.res` (library `cain/`, 12 clips, 60 keys/s), sha256 `0d94f621d2fbd0e282e6c4994c1a7bd1761cb4b0cfa11b2af29d75522463553f`. Re-running the bake gives the same file. |
| Made by | `godot --headless --path . --script tools/bake_cain_moves.gd` |
| Sources | Sets 1-3 only (all CC0). Nothing new downloaded, no money spent. |

| Clip | From | What changed |
|---|---|---|
| Guard | first frame of Punch_Jab | a looping fighting stance: small bounce, feet pinned |
| Hook | ual2/Melee_Hook + ual2/Melee_Hook_Rec | the recovery clip is played at last; hips drop half as far, back straighter |
| Knockdown | ual2/Hit_Knockback into ual2/LayToIdle | same length and same travel; he lands sooner and is pushing up when the stun ends |
| GetUp | ual2/LayToIdle | from there to the guard; anything he does cuts it short |
| Dash | Sprint, flight phase | the lunge as one leap, both feet off the floor |
| Block, BlockHold, BlockHit | guard pose | forearms in front of the face, rocked back by a blow. Not wired to a button |
| Kick | kaykit/Melee_Unarmed_Attack_Kick (legs) | guard arms and fists, planted foot, belt height. Not wired to a button |
| LowJab, LowCross, LowHook | guard pose | down on the front knee, feet pinned, the fist driven into someone on the floor. Dec 23 |

## Set 5: Cain's four boss kills (Dec 24, 2026)
- File: `assets/anim/cain_kills.res` (library `kills/`): `SnapCain`/`SnapBoss` (3.1 s), `HushCain`/`HushBoss`
  (4.1 s), `SlamCain`/`SlamBoss` (3.7 s), `HeartCain`/`HeartBoss` (4.3 s).
- Made by `tools/bake_cain_kills.gd`, all of it posed in code. From Set 1 (Quaternius, CC0) it takes two still poses:
  the first frame of `Idle` and the closed fists of `Punch_Jab`. Nothing downloaded.
- Played only by `scripts/kill_scene.gd`, which also holds the shared timings. Honest limits: made for two bodies of
  one size (`kill_grip.gd` sets the hands on the bodies as drawn), faces don't move, and the boss lands in the same pose every time.

## Set 6: strikes and grabs that meet a body (Jan 1, 2027)
- File: `assets/anim/contact.res` (library `touch/`, 15 clips, 60 keys/s), sha256 `0b6bfb59be503b0d791c24132c0a62f2193deda3c1edea85855459c688e4fb94`. Re-running the bake gives the same file.
- Made by `godot --headless --path . --script tools/bake_contact.gd`. Sources: Sets 1, 2 and 4 (all CC0). Nothing downloaded, no money spent.
- Posed in code: `Heavy` (overhand), `Barge` (shoulder), `Spin` (back fist), `Upper`, `Embrace`, `Thrust`, `Smash`, and two matched
  pairs, `Throw`/`Thrown` and `Choke`/`Choked`. Kept over their own feet: `Hook` (Set 4), `SlashA`, `SlashB`, `SlashC` (ual2/Sword_Regular_*).
- Which move shows which, and when it lands: `data/strikes.json`. Honest limits: made for two bodies of one size (`scripts/touch.gd`
  brings the hands onto the body as drawn), faces don't move, and a thrown man lands the same way every time.
