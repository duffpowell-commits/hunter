# Does the paint change the fight? (hunter #58, Dec 29 2026)

`*.txt.xz`: one line per physics tick of a whole self-play run (`tools/fullrun.sh`), written by `trace.gd` as an extra
autoload: tick, place, Cain (H: position, turn, HP), his move and its clock (M), the boss (B) and every minion (F).
Lines with `-` are menus. `run.sh` makes one, `python3 cmp.py A.txt B.txt` compares two after `unxz -k`.

| Pair | Ticks | Differ |
|---|---|---|
| main-e72219f-seed2 / branch-seed2 | 15,901 | 0 |
| main-e72219f-seed1 / branch-seed1 | 15,895 | 0 |
| main-e72219f-seed3-brutal / branch-seed3-brutal | 16,066 | 0 |
| main-e72219f-seed2 / old-9ab12b5-seed2 (control: the lowered pickups) | 15,900 | 9,109, first at 6,624 |

`fist-to-surface.txt`: six quick strikes on Rook, each skinned mesh baked at the pose the renderer drew
(`fist_surf.gd`), then the distance from the hand and forearm to his painted surface and how much of each is inside it
(`surf_run.py`). On the frame his HP drops the striking fist is 0.0 to 0.1 cm from him in all six. On 827719a the third,
the hook, was 24.8 cm off.
`anchors.gd` prints every position an arena keeps, to compare two checkouts.
