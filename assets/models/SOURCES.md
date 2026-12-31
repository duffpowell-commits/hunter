# 3D models and animation sources

| File | Source | Licence |
|---|---|---|
| `ual1_standard.glb` | Quaternius, Universal Animation Library (UAL1) "Standard", quaternius.itch.io/universal-animation-library | CC0 (public domain) |
| `ual2_standard.glb` | Quaternius, Universal Animation Library 2 "Standard", root-motion export (`UAL2_Standard_RM.glb`), quaternius.itch.io/universal-animation-library-2 | CC0 (public domain) |

Both share one 65-bone humanoid skeleton (UE5 mannequin names). UAL2 is loaded as clip library
`ual2/` on top of UAL1's mannequin. Neither pack has a kick or side-step strafe clips.
KayKit sources (not shipped, `kaykit_src/` has `.gdignore`):

| File | Source | Licence |
|---|---|---|
| `kaykit_src/Rig_Medium_{CombatMelee,CombatRanged,General,MovementAdvanced,MovementBasic}.glb` | Kay Lousberg, KayKit Character Animations 1.1 (free tier), kaylousberg.itch.io/kaykit-character-animations; fetched from the mirror github.com/series-ai/jam-ready-assets @ b1537f1 (hashes in docs/ANIMATION_RECEIPTS.md) | CC0 (`kaykit_src/License.txt`) |
| `../anim/kaykit_ual.res` | The 76 clips above, retargeted Rig_Medium -> this skeleton by `tools/retarget_kaykit.gd`; loaded as clip library `kaykit/` | CC0 |
| `../anim/cain_moves.res` | Nine clips baked from the packs above by `tools/bake_cain_moves.gd` (guard, hook, knockdown, get-up, dash, block x3, kick); library `cain/` | CC0 sources |

| `cain/cain_{human,horns,demon}.glb` + their `_color`, `_n`, `_mask` textures | Cain, three forms, sculpted and painted by hand in code by Claude for this game from Duff's own pictures and the approved Dec 2 sheet (no image-to-3D service). On this skeleton, with his own bone lengths (`data/people.json`). Duff OK'd him for this public repo on Dec 23, 2026 | 3 Eyed Fox Studios, not CC0 |
| `people/zealot.glb`, `people/choir.glb` + textures | The Pews' congregation, built and painted by hand in code by Claude for this game, on the same skeleton and bone lengths | 3 Eyed Fox Studios, not CC0 |
| `pews/*.glb` + textures | The painted church: floor, walls, pews, altar, piers, candles, pickups, the pipe. Built and painted by hand in code by Claude for this game | 3 Eyed Fox Studios, not CC0 |
| `people/vesper.glb`, `vesper_ring.glb`, `price.glb`, `price_case.glb`, `price_horns.glb` + textures | Brother Vesper and Samael Price, sculpted and painted by hand in code by Claude for this game. Duff OK'd both for this public repo on Dec 23, 2026; new heads Dec 24 (his yes, same day) | 3 Eyed Fox Studios, not CC0 |
| `people/{gus,rook,ines,hollis,loan_shark,dealer,stone_brute,chiseler,duelist,nanny,clerk,security,raider,furfur}.glb` + textures | The rest of the cast (the bosses' and Furfur's heads redone Dec 24, 2026, same method), same skeleton and bone lengths | 3 Eyed Fox Studios, not CC0 |
| `people/grub.glb`, `casino/slot.glb`, `casino/roulette.glb`, `ballroom/chandelier.glb`, `nursery/crib.glb`, `nursery/cribb.glb` + textures | Shapes generated with Meshy (Duff's plan and credits, Dec 23, 2026), then cut down, reshaped and repainted in code by Claude to match the rest | Made with Duff's own Meshy credits |
| `lair/*.glb`, `casino/*.glb`, `quarry/*.glb`, `ballroom/*.glb`, `nursery/*.glb`, `price/*.glb` + textures (all but the Meshy shapes above) | Cain's apartment and the five other realms: rooms, furniture, weapons, pickups, trophies, traps. Built and painted by hand in code by Claude for this game | 3 Eyed Fox Studios, not CC0 |
| `people/ruth.glb`, `cain/cain_hand.glb`, `cain/cain_scars.glb`, `price/{chair,contract,torn_l,torn_r,file,file_open,cuff}.glb` + textures | The endings (Dec 31, 2026): Ruth Vantre, the marks on Cain, what lies on Price's desk. Built and painted by hand in code by Claude for this game | 3 Eyed Fox Studios, not CC0 |

List every new model or clip pack here.

Custom clips on the same skeleton live in `assets/anims/` (listed in `assets/anims/README.md`):
`cain_let_it_out.glb` (Cain_LetItOut, original keyframes on the UAL1 rig, Dec 18, 2026).
