# assets/anims: custom clips on the shared skeleton

Clips made for Hunter (not found in a free pack), keyed on the Quaternius UAL 65-bone skeleton
(UE5 mannequin names), so they play on every Character3D like the UAL clips. CC0 base rig; the
keyframes are original studio work.

| File | Clip | Length | Made with |
|---|---|---|---|
| `cain_let_it_out.glb` (FBX copy: `fbx/cain_let_it_out.fbx`) | `Cain_LetItOut` | 72 frames @ 24 fps = 3.0 s | Blender 5.0.1, `tools/blender/author_let_it_out.py` (keyed FK spine + IK arms/legs, baked) |

**Timing map** (`data/anim_events.json`): `Cain_LetItOut` @24fps: HUMAN f0-25 | HORNS f26-49 (horns grow f26-40) | DEMON f50-72 (LET IT OUT ember burst on f50 = 2.08 s).

Beats: f0 idle; f8 gut-punch, hands to stomach; f18 doubled over, hands clamp the skull; f26/32/38
shudder side to side as the horns force through; f44 coil (lowest, everything clenched); f50 release:
back arches, head thrown back, arms flung up and wide; f58 hold the roar; f72 drops into a hunched
demon stance, claws low and wide. Feet stay planted the whole clip (test: `test_let_it_out_clip`).

The clip is skeleton motion only. Horns, tint, rim and the ember burst are game-side switches
fired at the mapped frames (same horns as `hunt_arena.gd` `_set_horns`). Preview:
`tools/render_let_it_out.gd` (Hunter camera: pitch 50, fov 45, distance 7.5, 720x1280).

The `fbx/` folder has a `.gdignore` so Godot imports only the GLB (the FBX is the portable fallback,
docs/MOVEMENT_3D.md).

Rebuild: Blender 5.0 as a Python module (`pip install bpy` on Python 3.11), then
`python tools/blender/author_let_it_out.py assets/models/ual1_standard.glb /tmp/out`.
