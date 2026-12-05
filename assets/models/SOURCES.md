# 3D models and animation sources

| File | Source | Licence |
|---|---|---|
| `ual1_standard.glb` | Quaternius, Universal Animation Library (UAL1) "Standard", quaternius.itch.io/universal-animation-library | CC0 (public domain) |
| `cain_v5.glb` | Original, HUNTER-RIG-001 prototype (Dec 3, 2026). Built headless in Blender 4.2.23 LTS (free, GPL tool; output is ours) by `tools/blender/build_cain_v5.py`, which is the full recipe: rerun it to rebuild. Body base = the UAL1 mannequin above (CC0), decimated, head removed, outfit pushed out into real geometry. Head, face, ears, amber eyes with lids, brows, teeth, dark wavy hair, collar, cuffs, hem, zip pulls, sleeve pocket: modelled from numbers in that script. No scans, no other meshes, no generated images, no paid tools or credits; worked from the approved v5 text description (the private Drive reference was not downloaded or copied). Skeleton = UAL1's 65 bones, rest unchanged (Godot import matches to 1e-6 m); no animation clips inside. 4,979 tris, one material, shape keys `strained` and `grin`, vertex colour red = outfit zone. | Ours (project asset); CC0 base mesh |
| `ual2_standard.glb` | Quaternius, Universal Animation Library 2 "Standard", root-motion export (`UAL2_Standard_RM.glb`), quaternius.itch.io/universal-animation-library-2 | CC0 (public domain) |

Both share one 65-bone humanoid skeleton (UE5 mannequin names). UAL2 is loaded as clip library
`ual2/` on top of UAL1's mannequin. Neither pack has a kick or side-step strafe clips.
`cain_v5.glb` uses the same skeleton and gets UAL1/UAL2's clips from the hero it is worn on.
List every new model or clip pack here.
