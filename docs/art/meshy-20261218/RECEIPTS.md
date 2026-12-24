# Meshy image-to-3D pass, Workstream A (Dec 18, 2026)

Brief: Torque, Dec 17, 2026, at Duff's direction. Six ink pieces from repo @ 17c9ca2a, keyed and
converted with Meshy image-to-3D. GLBs land in `assets/meshy/` (NOT `assets/models/`: the test in
`tests/run_tests.gd` expects every `assets/models/*.glb` to be a skinned model on the shared
skeleton, and these are unrigged statics).

## Prep (done)

`prep/key.py` (numpy + scipy; `python3 key.py SRC DST green|alpha`) keys the backgrounds to alpha.
A rerun reproduces every image pixel for pixel; PNG file bytes can differ, so compare pixels.
- Green pieces: alpha from green spill (`G - max(R,B)`, ramp 40 to 200), despill on the edge band,
  enclosed green pockets keyed too (none of the art uses green), floating specks under 40 px dropped.
- Vesper: `title_vesper.png` already ships its own clean alpha cutout (black RGB under alpha 0), so
  `key.py ... alpha` keeps that alpha and drops nothing but specks. RGB is untouched where opaque.
  (Fix, Dec 24: the first pass keyed border-connected black instead, which cut holes in his face,
  hood, neck and robe and split him into 32 pieces. Review on PR #49 caught it.)
- No hand touch-up was needed. Each body is one connected piece after keying (checked on magenta
  and white, and by counting connected opaque regions). Two pieces carry parts that float in the
  source art and may convert as loose geometry:
  - Gus: the flipped coin (1 piece, about 1,000 px) floats above his hand.
  - Vesper: three halo thorns (about 900 px each) sit apart from the rest of the halo ring.

| Piece | Source (@17c9ca2a) | Source sha256 | Keyed input | Keyed sha256 |
|---|---|---|---|---|
| Gus | assets/art/foxboard/dh-ink-gus-20261120-0.png | `c66db7a002f7a38a` | prep/dh-ink-gus-20261120-0.keyed.png | `21bca7cfb312b0fe` |
| Hero idle | assets/art/foxboard/dh-ink-hero-idle-20261120-0.png | `6a2703eb957381e5` | prep/dh-ink-hero-idle-20261120-0.keyed.png | `d1051d886d0c30c5` |
| Vesper | assets/art/title_vesper.png | `60bffb9ffbf27629` | prep/title_vesper.keyed.png | `87f0083cd3befdce` |
| Fox pet (Vig) | assets/art/foxboard/dh-fox-pet-20261126-0.png | `672697992b06260b` | prep/dh-fox-pet-20261126-0.keyed.png | `ad19908f8bc32787` |
| Rook | docs/art/explore-20261120/rook-0.png | `d4f29b41bdf5f6d8` | prep/rook-0.keyed.png | `a0989e3b830ad072` |
| Zealot | assets/art/foxboard/dh-ink-zealot-20261120-0.png | `01f8293eb919c4ed` | prep/dh-ink-zealot-20261120-0.keyed.png | `66d0f95eaacfe92e` |

Hashes are the first 16 hex of sha256; run `sha256sum` on the paths for the full value.

## Conversion (BLOCKED, not run)

Meshy CLI 0.4.0 could not reach `api.meshy.ai` or `www.meshy.ai`: this cloud session's network
policy refuses both hosts (proxy 403), and no Meshy credential is present. No Meshy job was
submitted and no credits were spent. The table below fills in once conversion runs.

Planned call per piece: `meshy image-to-3d create --image-url <keyed png> --model-type standard
--should-texture true --enable-pbr true --texture-resolution 4k --target-formats glb`.

| Piece | Output GLB | Meshy job id | Credits spent | Output sha256 | Notes |
|---|---|---|---|---|---|
| Gus | assets/meshy/dh-ink-gus-20261120-0.glb | pending | pending | pending | Coin floats above the hand; may come out as a loose piece. |
| Hero idle | assets/meshy/dh-ink-hero-idle-20261120-0.glb | pending | pending | pending | |
| Vesper | assets/meshy/title_vesper.glb | pending | pending | pending | Halo thorns float; check they come out attached or drop them. |
| Fox pet (Vig) | assets/meshy/dh-fox-pet-20261126-0.glb | pending | pending | pending | |
| Rook | assets/meshy/rook-0.glb | pending | pending | pending | |
| Zealot | assets/meshy/dh-ink-zealot-20261120-0.glb | pending | pending | pending | Clawed hands are the known risk; judge them on the result, don't force them. |
