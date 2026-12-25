# Art source: the scripts that sculpted and painted the game (Dec 23-24 2026)

Not part of the game and not for merging. They were written against one cloud machine, so paths like `/home/user/work` and
`/home/user/art` need changing before anything runs. Python 3 with numpy, scipy, OpenCV and Pillow.

**You rarely need them.** The finished models are `assets/models/people/*.glb`, `assets/models/<realm>/*.glb` and the faces in
`assets/art/faces/`. Any GLB editor can change those. Reinstall a changed one with `tools/name_glb_textures.py`, then
`tools/set_texture_imports.sh`, then `--import`.

- `sculpt/`: people. `folk.py look|bake|close <who>` makes the seven boss heads, on `face2.py` (keeps Cain's paint) and
  `price5.py` (Price). `cast.py` makes the bodies and the minions. **It can't run from this branch alone:** it reads `full.pkl`, a
  191 MB cut of Cain's head and body made by the scripts beside it from his source pictures. Neither is here.
- `rooms/`: places. `pews2.py`, `apt.py` (the lair), `realms.py`, `rooms.py` (lays the pieces out as `data/rooms/*.json`),
  `meshy.py` (repaints raw shapes; the raw shapes aren't here).
- `checks/`: the Rook check for PR #58.
  - `saves/`: three saves the game wrote itself (`rook`, `voicebox`, `eat`), each a `run.json` + `profile.json` for `user://`.
  - `evi.gd` + `evi.sh`: a throwaway autoload that plays them and prints what covers a warning. Add it to a scratch copy's
    `[autoload]`, never to the game. `evi.sh <ram|voice|eat> <save> <0|1 left-handed>`.
  - `watch.py`: copies the saves out of a full-run bot's folder as it plays. `drive.js`: loads a save into the web build in Chrome.
- `close_heads/`: the seven boss heads at full detail, about 44,000 triangles each. The faces in `assets/art/faces/` and card 2
  were shot from these. The game ships the lighter ones in `assets/models/people/`.
