# Style guide: LOCKED (Duff, Dec 21 2026): hand-painted, on real-time 3D

Duff picked "Same hand-painted look on everything" and "Big solid black shadows", and left every outline option off his answer. That replaces the Nov 20 ink-and-blood look. His "full range of movement" still stands (2D animated stills rejected), so all of it is painted onto real-time 3D models. Lines marked (Claude) are filled in by Claude and Duff can strike them.

References (docs/art/ink-3d/):
- `full_movement_3d_ink_test.mp4`: the approved motion test. Duff: "Excellent". Follow it for movement, not for shading. Stand-in robot model, real 360° run + punches + hit flash + death.
- `ink_sprites_lineup.jpg`: old concept art for the hero, zealot and Gus (Foxboard Forge). Out of date: the hoodie hero is gone, and the zealot and Gus lose their horns.
- `ink_ingame_mockup.png`: screen layout and scale (hero about 1/9 of screen height).

## Rendering rules
- Hand-painted textures carry the form: people, rooms and props all get the same paint. Soft painted light on skin, matte cloth and stone, no plastic shine.
- No outlines. (Claude's reading: outlines were on the card and Duff picked none of them.)
- Big, solid black shadows. No film grain and no fine noise in textures.
- With no outlines, people stand out from dark rooms by light: a warm or cool edge light on them, and a lighter pool of floor under them (Claude).
- Hits: the victim flashes pure white for 3 frames, then yellow spark lines, 60 ms hit-stop, small screen shake.
- Floors and props: dark, desaturated, low-poly, with painted cracks and wear. Characters must be the brightest-reading things on screen.

## Palette
- Base: ink black #0D0C0C, charcoal #2B2A2E, bone white #EEEAE0, blood red #B01818.
- Demon accent: orange #FF6A1A, for Cain's glowing cracks and eyes in the scenes where he shows as the demon. Human Cain has none of it.
- One accent per realm, used sparingly in a dark room: Pews candle gold #D4A028, Casino red #D21E3C, Quarry ember orange #E8641E, Ballroom violet #7A3CC8, Nursery sick yellow #C8C83C, Price & Partners cold white #DCE6F0.
- Gameplay colours still go through `UI.key()` with shape cues (colorblind rule).

## Realms
- Duff's picks, Dec 21: "Normal at the door, worse as you go in", "A real city place leads into each one", "Dark rooms, one color used sparingly".
- The Casino keeps the crimson neon he approved on Nov 27.

## Characters
- One shared skeleton, so the shared animation library drives everyone.
- Triangles, hero (studio Amendment 1, Dec 17): 25,000 to 35,000 for close-ups, 8,000 to 12,000 in play, 1,500 to 3,000 far away. The approved Price and Vesper models use the same close-up and in-play sizes. No far-away version of either is built yet.
- Triangles, everyone else: under ~5k each, as in `docs/BUILD_SPEC.md`.
- Silhouette first: each boss reads at phone size from its shape alone (Vesper's candle ring once his fight turns, Gus's round belly and coin, Rook's iron mask and bulk, Ines's rapier and gown, Hollis's hunch and insect cloud).
- Cain: tall, lean and tired, with messy dark brown curls, a grey T-shirt with a ragged hem, loose dark jeans and worn canvas shoes. Over it, a dark, worn leather jacket with a wide notched collar and big lapels, cut at the thigh. No hoodie, and no horns or glowing veins while he passes as human.
- When Cain looks like the demon: "Big moments only" (Duff, Dec 23). He is human in the hunts, and the demon shows in key scenes that still have to be built. That covers the lair too (Claude's reading). Corruption never changes how he looks.
- Cain has four forms: human, transition, true demon and emotional break. The last three are for those key scenes. The earlier cues stay (Claude's reading of how they fit "Big moments only"): in a key scene stress breaks his disguise, the story wears it down from one key scene to the next, and his horns can show in his shadow and in reflections before that. In the hunts his body stays human.
- Cain is human again for the last fight, and every ending leaves its own mark on him (Duff, Dec 21).
- Bosses, Duff's picks, Dec 21: "They pass as human until the fight turns", "One small thing gives each one away", "Horns only on Cain and Price".
- Samael Price (Duff's yes, Dec 23): warm, well dressed and easy to trust. Broad, mid 50s, silver hair with a side part, trimmed beard, camel three-piece suit, dark red tie, briefcase. His horns show only in his shadow.
- Brother Vesper Lyle (Duff's yes, Dec 23): very old, bald and long-headed, in a bone-white robe with a red hood and stole. No horns. Candle wax runs from his eyes. A ring of real candles lights up behind his head when his fight turns.
- Concept art comes from Foxboard Forge (job ids `dh-*`). Rules: no named IP in prompts, no private info (Forge prompts are public; Duff's likeness is OK since Nov 24). Fixes from tasks/lessons.md: Rook keeps his iron mask, and only Cain and Price ever have horns.

## UI
- 2D, flat, black panels with bone-white text, using `ui.gd` helpers. Voice dialogue boxes show a 2D hand-painted portrait beside the text.

## Not in the game yet (Dec 23, 2026)
This is the target. Until the art pass lands, the game still changes how Cain looks by corruption, still draws outlines, and still shows Price's horns all the time.
