# HANDOFF: where the build stops and how to pick it up

Any AI (Claude, Grok, Codex, ChatGPT...) can take over from this file. Read it, then AGENTS.md
(rules + commands), then docs/DECISIONS.md (why things are the way they are). Duff asked for this
on Nov 26, 2026: "Continue but keep logs for another ai to build where you stop." **Update this file
in every PR**, not only at the end: the log at the bottom is the running record.

## Studio mascot (Duff, Nov 26)
- **Here the three-eyed fox is Cain's pet**, not the usual cameo (every
  other game gets a rare cameo). Art B approved and the pet built Nov 26 (`scripts/fox_pet.gd`,
  `data/fox.json`). Details: `docs/MASCOT.md`. Its name is **Vig** (Duff, Nov 26).

## Widescreen (Dec 22 2026)
- The game is held sideways now: 1280x720 base, UI canvas 960x540 and wider. Why and how:
  docs/DECISIONS.md, 2026-12-22. Layout numbers: the constants under `_drop` in `scripts/game.gd`.
- A new screen goes in `tests/wide_screens.gd`; the fit test and `tools/render_wide.gd` pick it up.
- Play it at the shape of Duff's phone with `SIZE=1560x720 tools/autoplay.sh`.

## Hits and grabs (Jan 1 2027)
- A new move, enemy or boss power needs a line in `data/strikes.json` (the format is at its top), or it uses the nearest one there is.
  It says what the blow looks like and where on the body it lands. It can't change what the blow does.
- New clip: a function in `tools/bake_contact.gd`, run it, commit `assets/anim/contact.res`. Keep him over his own feet: how far
  apart the two stand is `gap`, not the clip. `test_every_blow_meets_the_body` measures whether it lands.
- Cain's model can stand up to 1.15 m from `global_position` while he strikes (`shown_shift`). Rules read `global_position`, drawing reads `bone_at()`.

## The endings (Dec 31 2026)
- The player picks one at Price's desk; what he did for Furfur decides which are there. Why and how: docs/DECISIONS.md, 2026-12-31.
- A shot is one line in `data/endings.json` "shots"; the format is at the top of `scripts/ending_stage.gd`. Look at it with
  `tools/render_endings.gd` (stills or a film's frames). `test_ending_scenes` plays every shot: everyone moving, no face under words.
- `tools/fullrun.sh --ending new_partner` (or any of the four) plays from NEW GAME, earns it in the cage and picks it.
- Still open from M12: choices that lower corruption, ERASE EVERYTHING.

## A speech in a hunt (Dec 31 2026)
- Cain's tide speech opens the fight with Vesper, once per player. A speech is an entry in `data/speeches.json`; how to write one is at
  the top of `scripts/speech_scene.gd`, why it works as it does in docs/DECISIONS.md, 2026-12-31. Its words are Duff's pick: don't edit them.
- Look at it with `tools/render_speech.gd` (stills or a film's frames). To hear it again on a played profile, take "tide" out of `said`.

## Lettering and icon (Dec 30 2026)
- A story card uses `UI.story()`, a new heading `UI.title()`, a new name or warning in the world
  `UI.letter(Label3D.new())`, all else `UI.label()`.
  A sign the drawn font lacks falls back to typed letters, and `test_the_lettering` fails: add its strokes to `G` in
  `tools/gen_lettering.py` and run it. Why: docs/DECISIONS.md, 2026-12-30.
- The icon is the chip in `assets/launcher/`, on Android and the web page.

## The thumbs' buttons (Dec 31 2026)
- A round fight button = `scripts/thumb_button.gd`, placed by `_round()` in `scripts/game.gd`. Set its words with `say()`,
  its state with `glow`, `lit`, `dull`, `fill`. Moving one: change its centre and run the tests, they measure every gap.
- Don't move STRIKE or change its timing: Duff likes how it feels. Why the rest is as it is: docs/DECISIONS.md, 2026-12-31.

## Current state (updated 2026-12-16)
- Game: **The Devil You Owe**, hero **Cain Vantre**. Godot 4.8 (PR #45, Dec 15), GDScript,
  Compatibility renderer, widescreen 1280x720 since Dec 22 2026 (portrait before). Repo duffpowell-commits/hunter.
- **The plan is `docs/FULL_GAME_SCOPE.md`** (Duff approved it Dec 16 with all its defaults):
  milestones M6-M13 from here to credits, wide first. Work it in order on branch
  `claude/hunter-full`. Decisions and judgment calls: docs/DECISIONS.md, 2026-12-16.
- On main: Milestones 0-5: training arena, the Pews + Vesper, the lair (raids, heat, corruption
  looks), Furfur Kemp, free-flow combat + stealth, Vig, the Cellar Casino + Gus (slots, vault
  grudge, three voice moves).
- On `claude/hunter-full` (not merged, draft PR #48): **M6, the spine**, **M7, the Quarry and the
  Ballroom** and **M8, the Nursery, Price & Partners, the ending and credits** (see below). The game
  can be finished there, and **M9, realm depth**. M10 is next.
- Not built: full voice kits and grudges,
  Mom, Detective Wren, the story between hunts.
- Live builds (from main, by CI): two apps at Releases -> `dev`: `hunter.apk` for players (a release export, no
  DEV MENU) and `hunter-dev.apk` for Duff (a debug export, with it). Each updates itself with its own kind. Browser at
  https://duffpowell-commits.github.io/hunter/.
- Open PRs that are NOT this work (don't merge, don't build on): #43 Cain v5 model prototype,
  #44 its fix round (stacked on #43), #42 lair homecoming, #41 launcher icons, #12 art guide.
  All predate Godot 4.8 and need main merged in plus a fresh-eyes pass. What each needs is in
  docs/FULL_GAME_SCOPE.md section 3.

## The art pass (2026-12-23, Claude, on top of PR #53)
- Every person, place, weapon and pickup in the hunts and the lair is painted. How it works, what is still
  plain and what waits on Duff: docs/DECISIONS.md, 2026-12-23.
- Look at a place: `tools/render_place.gd` (spots, corruption, `full` lair). Faces, opening cards and the title
  are renders: `tools/render_portraits.gd`, `render_cards.gd`, `render_title.gd`; re-import after.
- Menus and marks (Dec 29): the painted plates live in `assets/art/ui/` and only `scripts/ui.gd` and `scripts/paint.gd`
  load them. A new item, recipe or trophy needs a picture: add it to `tools/render_items.gd`. A new ending needs an
  `art` list in `data/endings.json`. `test_everything_has_its_paint` says what's missing.
- A new model: name its textures with `tools/name_glb_textures.py`, import, then `tools/set_texture_imports.sh`.

## Smoother combat moves (2026-12-22, Claude, on top of PR #51)
- Duff watched Cain chain his moves and said "Fix all seven". What and why: docs/DECISIONS.md,
  2026-12-22. New files: `scripts/pose_blend.gd`, `tools/bake_cain_moves.gd`, `assets/anim/cain_moves.res`.
- New strike: give it an entry in `CONTACT` (character3d.gd) and pass `hit_at` to `act()`. New enemy
  attack: call `lead_in("enemy_swing", seconds_left)` every tick of its wind-up, `stop_act` if cancelled.
- Never abort shots on the tree directly: `stop_act()` keeps the rules' clock and the blend right.
- Joined with main c4accbb (widescreen, the full game). A new prompt: add it to `FirstHunt.STEPS` and
  `test_prompts_keep_off_the_buttons` checks it against every button, hand, text size and shape.
- New punch: give it a kneeling twin in `LOW` (character3d.gd) or it goes over a floored enemy's head.
  `test_strikes_go_down_to_a_floored_enemy` checks the three there are.
- `cain/Kick` and `cain/Block*` are ready for `moves.json` "clips"; no button uses them yet.

## Animation pass, Workstream B (2026-12-18, Claude)
- Cain's combat set is in `data/anim_combat_set.json` (idle, locomotion, strike combos, heavy
  finisher, block, sneak, dodge/roll, hit reaction, death, spellcast): UAL 1 + UAL 2 clips (native,
  zero retarget) plus 76 KayKit Character Animations clips retargeted once onto the universal rig
  (`assets/anim/kaykit_ual.res`, library `kaykit/`, regenerate with `tools/retarget_kaykit.gd`).
- Receipts, hashes and honest limits (wide arms, bouncy runs, open-hand punches):
  `docs/ANIMATION_RECEIPTS.md`. Contact sheet: `docs/renders/anim_combat_set.png`.
- Nothing in play uses a KayKit clip yet; `data/moves.json` still chooses moves. Wiring kick,
  block, side dodges and the devil spellcast into combat is the next design call.

## Milestone 6: the spine (2026-12-16, branch `claude/hunter-full`)
No new content; it makes the next four realms cheap and gives a way to prove the game can be finished.
- **Realm registry**: `scripts/realms.gd` + `data/realms.json`. Add a realm = one entry there
  (`built`, `requires`, optional `script`) plus `data/realms/<id>.json`. No edit to game.gd.
- **Data-built realm**: `scripts/realm_arena.gd` (extends `pews_arena.gd`, which holds the whole
  hunt: stalk, ambush, phases, CLEAN/BRUTAL, EAT, voice, portal, save). The file format and the
  nine boss power kinds are listed at the top of that script; shared defaults in
  `data/realms/_defaults.json`; a complete example in `tests/fixtures/realm_fixture.json`.
  `scripts/realm_tuning.gd` makes a TUNE slider for every number in the file.
- **Save v6**: the encounter blob is `realm` (was `pews`). Old saves migrate.
- **Full-run bot**: `tools/fullrun.sh --seed 1` plays title -> Pews -> lair -> Casino -> Gus ->
  vault with no god mode, headless, in about 12 s of wall time. Same seed = same `FULLRUN RESULT`
  line. `--style passive` is the control that must die. It is not in CI (Duff's call 12). With
  `--until end` (the default) the only PASS is "credits rolled"; `--without price` is the control
  that must fail.
- Voice grudges are data (`data/voices/<id>.json` "grudge"). BRUTAL is capped at voice level 3.
- The Pews and the Casino keep their own scripts on purpose (DECISIONS 2026-12-16, call 1).

## Milestone 7: the Quarry and the Ballroom, thin (2026-12-16, branch `claude/hunter-full`)
- Both are data only: `data/realms/quarry.json` (Rook: Bulwark, Battering Ram, Quake; two stone
  brutes; rockfall) and `data/realms/ballroom.json` (Ines: Riposte, Fleche, Thousand Cuts; two
  duelists; mirrors). Voices `data/voices/rook.json`, `ines.json` (one special each; lines are
  placeholder writing for Torque or Blitzo to review). Trophies in `data/trophies.json`.
- Gus opens both at once; the map room takes them in either order.
- Hazards live in `realm_arena.gd`: `rockfall` (marks where you stand, then hurts whoever is under
  it: bait minions and Rook) and `mirror` (context button SHATTER: cuts every enemy near it, and you).
- Thin means: one room each, one enemy type, one voice special, simple hazard. Mirror copies of the
  hero, second enemy types, loot uses and weapons are M9; full voice kits and grudges are M10.
- Checks: 5 rule tests, 8 autoplay lines (`QUARRY ...`, `BALLROOM ...`), and the full-run bot clears
  both in both orders (`tools/fullrun.sh --seed 1` and `--first ballroom`).
- Art is placeholder: the shared mannequin flat-painted per character, boxes for Rook's mask and
  Ines's rapier, flat floors in each realm's accent colour. Swap by replacing models and the
  `world.boxes` list; no code changes.

## Milestone 8: the Nursery, Price & Partners, the ending and credits (2026-12-16)
**The game can be finished.** New game -> six realms -> COLLECT -> an ending -> credits -> title.
- `data/realms/nursery.json` (Hollis: Embrace, Swarm, Lullaby; grubs and a nanny; the lullaby
  hazard: stand still and you fall asleep) and `data/realms/price.json` (Price: three phases,
  OBJECTION voids your specials, Subpoena, Gavel; a clerk and security; fine-print floors).
- LOOPHOLE: with one contract clause read in Furfur's cage, the context button throws out an
  objection and hurts him. Without one the fight is still winnable with plain strikes.
- Price is the finale (`"finale": true`): no FINISH or EAT, he is never a voice. COLLECT calls
  `game.gd _on_finale`: picked the ending by corruption band until Dec 31 (now: his desk, above), records it in the profile (`runs_finished`, `endings`), clears the run
  save and opens `scenes/ending.tscn` (`scripts/ending.gd`: title card, cards, credits roll, title).
- Voice `data/voices/hollis.json`, trophy in `data/trophies.json`. Every trophy and voice special
  now gets TUNE sliders automatically (`lair_tuning.gd generated()`).
- Checks: 8 rule tests for M8, 9 autoplay lines (`NURSERY ...`, `PRICE ...`, `ENDING CREDITS PASS`),
  and `tools/fullrun.sh` reaches credits on seeds 1-5 (seed 1 twice, identical).
- Writing in the realm files, voices and endings is placeholder: Torque or Blitzo reviews it, Duff signs it off.

## Milestone 9: realm depth (2026-12-16)
- Every realm's loot has a name and a use: ten new workshop recipes (`data/recipes.json`), with
  upgrade kinds for max HP, special damage and heat as well as durability (`LairRules.upgrade_bonus`).
- HEAL uses the strongest healing item in the bag; any crafted trap can be set, with its own damage.
- Trophies differ in kind: weapon durability (Rook), faster DODGE (Ines), heal on a minion kill (Hollis).
- The cold room shows the bag as a 24-slot grid; the workshop list scrolls.
- SCAVENGE is a hold (`search_hold`, 1 s, TUNE slider; 0 = a tap). The button reads HOLD: SCAVENGE,
  then SEARCHING with five dots. A hit, moving off or lifting the finger drops the search.
- Each data realm has a weapon table (`weapons` in its file, eight new weapons in
  `data/weapons.json`): one lies in the room, and when it breaks the next appears somewhere else.
- The Quarry has a second enemy (the Chiseler: fast and frail). In the Ballroom a copy of the hero
  steps out of an unbroken mirror every few seconds (two at most); shattering its mirror kills it.
- Every trophy perk, voice special, recipe and realm weapon number gets a TUNE slider automatically.
- The full-run bot now searches what is left in a room after the hunt and crafts everything the
  bag allows before the next one (seed 1: 19 props searched, 15 things crafted, credits reached).
- Left thin on purpose: the Pews and the Casino keep the pipe and the duster; mirror copies and
  the Chiseler have no autoplay line of their own (rule tests cover them).

## Milestone 5 implementation checkpoint (2026-11-27, merged as PR #39)

- Branch `codex/m5-cellar-casino` from `8b3a02c`; AI-nexus task T-020 (registration PR #11, lease held by Codex).
- Duff approved the seven-item card in conversation: Vesper unlocks the Casino; rotten-luxury crimson casino;
  Loan Sharks and Dealers; optional cursed slots (Hot Streak, Bad Beat, Lucky Break, Cold Streak, Jackpot,
  House Tax); Gus the crooked showman turned desperate debtor (two phases, Double or Nothing, Loaded Dice,
  House Edge); Lucky Coin/trophy, loot, roulette duster and Gus voice; debt vault return quest and Vig.
- Code: `scripts/casino_arena.gd` extends the Pews lifecycle without changing the Pews' map; content is
  `data/casino.json`, `data/voices/gus.json`, plus realm/trophy/weapon data. `casino_tuning.gd`,
  `gus_tuning.gd`, `duster_tuning.gd` and the existing lair/camera tuners expose balance data. Gus uses existing humanoid rigs and clips; no purchased or replaced art.
- Save v5 adds Casino as a location and Casino encounter fields (slot state, RNG, vault flag, weapon wear).
  Profile v2 backfills `gus_finisher` and `gus_debt_paid`. The profile is authoritative for rewards/debt.
  Eaten Gus is not resurrected on reload; vault defenders use actual combat, and paid debt unlocks the three
  specials (slot swipe = Double or Nothing, toward = Loaded Dice, away = House Edge).
- Status: local Godot 4.7.2 checks finished: `ALL PASS (91)`, `TESTS PASS`, `AUTOPLAY PASS` and both
  Android (unsigned) and web exports succeeded. Exact PR-head fresh-eyes, rule-lock and CI remain
  merge gates. No blind-player review; Duff cancelled that gate.
- Local Android verification uses unsigned export only because the encrypted studio signing key is not unlocked
  in the sandbox. CI must produce the signed installable dev APK; never generate another key.

## The 8.5 rule (Duff, Nov 26)
Before building another round on a game: get a **blind first-time-player review** (a fresh AI that
plays with no code/docs), write an "8.5 plan" (what it takes to score 8.5/10), get Duff's OK on one
tappable card, build it all in **one pass** (one PR), then re-run the blind review and report the
score against 8.5. No one-fix-per-PR loops.

### Review scores
| Date | Build | Score | Notes |
|---|---|---|---|
| Nov 26 | M4 (main, 2e96a5d) | 4.5/10 | No controls, no goal, camera inside the hero, ambush at spawn, unreadable heal, template intro, dark lair |
| - | PR #30 merged | not run | Duff, Nov 26 7:12 AM CT: "We'll build all of the fixes, cancel the reviews". The second blind review is cancelled; only run one if Duff asks again |

### The 8 items (all built in PR #30)
1. Guided first hunt: `scripts/first_hunt.gd`, pad/stick hints, minions wait (`pews.json minions.aggro_radius`).
2. Camera: `scripts/camera_rig.gd` tilts up over walls, min distance, never yaws.
3. Fair first boss: HP bars (`hunt_arena.gd hp_bar`), "+ HEALING" tell, one hit breaks the heal, soft aim.
4. Cold open: `scripts/intro.gd` four story cards; HUD "GOAL: HUNT VESPER".
5. Readable lair: brighter, station rings, NEXT HUNT marker, context button off the attack pad.
6. Explainers: `scripts/explainer.gd`, once ever per number.
7. Title: key art (Cain in the Pews since Dec 23: `assets/art/title_cain.jpg`).
8. Captions: `scripts/subs.gd` newest wins; dialogue never cut by a cue.

## Next steps, in order
1. **M10, voices and grudges** (docs/FULL_GAME_SCOPE.md section 5): every voice gets its three
   specials (Vesper, Rook, Ines and Hollis have one), five grudge quests that lock a voice's moves
   until done (only Gus has one), each ending in a mercy choice that lowers corruption. That is
   also what makes the first two endings reachable.
2. Then M10 voices and grudges, M11 story, M12 endings, M13 ship pass.
3. Duff's phone notes outrank the list whenever they arrive (feel, performance, difficulty).
4. Left over from earlier rounds: a vault-over dodge clip; Vig sit/sleep clips; Furfur's lines are
   still placeholders waiting on Duff.

## Build and test (cloud sandbox)
- Godot: 4.8-stable Linux zip from GitHub releases -> `/usr/local/bin/godot`; fresh clone:
  `godot --headless --path . --import`. Run `git config core.hooksPath .githooks` once.
- Before every push: `tools/test.sh` -> `TESTS PASS` (129 tests, about 15 s), then `tools/autoplay.sh` ->
  `AUTOPLAY PASS` (about 5 min, needs xvfb; renders land in docs/renders/: commit only the ones
  your change affected), then `tools/fullrun.sh --seed 1` -> `FULLRUN PASS` (about 12 s, headless).
- Local web build: export templates for 4.8 web into `~/.local/share/godot/export_templates/4.8.stable`,
  then `godot --headless --path . --export-release "Web" build/web/index.html`; serve with
  `python3 -m http.server`. Headless Chromium needs `--use-gl=angle --use-angle=swiftshader --enable-unsafe-swiftshader`.
- CI: `gh api repos/duffpowell-commits/hunter/actions/runs?per_page=3` (GraphQL is blocked).

## Gotchas (learned the hard way)
- Non-humanoid models (the fox) live in `assets/pets/`, never `assets/models/`: `test_models_portable`
  requires the shared humanoid skeleton there. Every texture `.import` needs `compress/normal_map`
  set explicitly (`test_texture_imports_explicit`).
- Autoplay taps are real taps: a button sitting over the attack pad eats them (that's how the
  context-button problem was found). Keep `game.gd CONTEXT_TOP` clear of the pad ring.
- `game.gd _build()` frees every HUD child not in group "keep" or "sheet" whenever text size,
  contrast or left-handed changes. Anything you add to the HUD must survive that.
- Texture imports must set `compress/normal_map` explicitly (2 = off) or `test_texture_imports_explicit` fails.
- Coach prompts are 4 words max (asserted). Coach/explainer state lives in user://coach.cfg and
  user://explain.cfg, not the save, so no `Save.VERSION` bump.
- A data-built realm inherits the Pews' code: don't name a boss power `laying_of_hands`, `flock`
  or `sermon` in a realm file (the base treats those names specially); use `kind` instead.
- The full-run bot counts game time in frames, not wall time; a parse error in `scripts/fullrun.gd`
  makes the game idle forever, so run `tools/test.sh` (it parse-checks every script) first.
- A character's `tint` multiplies the shared model's orange. For a true colour, re-apply the toon
  material after the character is in the tree (`Character3D.apply_toon`), as the bosses and the
  data-realm minions do. Nothing may hang over the floor in a realm: the camera looks down through it.
- A lair sheet that reopens while its old copy is closing is renamed (`Station_voices2`): match
  sheet names by their start, never with `==`.
- Never: force push, push to main, `--no-verify`, add the `duff-ok` label, make a signing key,
  put secrets anywhere. Rule-locked files need Duff's tap (AGENTS.md "Rule lock").
- `bool(x)` on a null Variant is a runtime error in Godot 4.8; compare `== true` instead.
- Free-flow: a strike at someone past reach doesn't swing at once: `_move` stays empty while
  `_lunge` runs, and `_free()` is false. Tests that fire several moves in a row must call
  `_end_lunge()` between them, and checks must read `_lunge.move` as well as `_move`.
- The finisher's hits go through `_apply_damage(target, r)`; the Pews' boss sync lives in its
  `_damage_dummy` override. New damage paths should use those, not subtract HP by hand.

## Log (newest first; one line per chunk of work)
- 2026-12-31 Claude: the four endings. A pick at Price's desk in place of the corruption bands, a live scene and a mark for each, Ruth.
- 2026-12-30 Claude: #57 joined with main 46265922 (#58, the painted game). A kill now also switches off `hook_reach`: a new
  solver on Cain's skeleton has to go in both lists in `kill_scene.gd` (`_seat`, `finish`), or it bends him mid-kill. And a
  HUD button held down before a kill is dropped with the thumbs (HEAL fired when it was let go afterwards).
- 2026-12-30 Claude: `ines.glb` and `hollis.glb` had skirt points tied to the arms (up to half), so Ines's skirt folded up
  through itself when she raised her hands. Weights fixed in the files; `test_no_skirt_hangs_from_an_arm` checks every body, so
  a new export with the old weights fails. And a kill is done with bare hands: what either one holds lies on the floor (`_drop`).
- 2026-12-30 Claude: Ines and Hollis are "she" on the finish card, in a kill's captions and in the fight's own (`said` in
  `data/realms.json`, `Realms.said()` fills {he}, {him} and {his}). Ines's line says leather jacket, not hoodie.
- 2026-12-29 Claude (Codex's review of 4b23847): a finger that was already down when a kill starts is forgotten (`pad.let_go()`,
  `stick.let_go()`), and `game.gd _deaf()` turns every button and gesture away while a kill plays. Test:
  `test_kill_scene_lets_go_of_the_buttons` presses every button on the screen, so a new one has to ask `_deaf()` too.
- 2026-12-28 Claude (GPT's review of caed868): a kill changes nothing but the picture. The arena is off while it plays and only
  the models move; Cain's own capsule no longer blocks his stage; a skipped kill's blood lands where a watched one's does; on a
  bigger boss `hush` kneels him lower and the camera steps back. Tests: `test_kill_scene_changes_nothing_but_the_picture`,
  `test_kill_scene_finds_room`. Anything that must move during a kill needs PROCESS_MODE_ALWAYS.
- 2026-12-24 Claude (Duff's note through Torque, Dec 23): Cain's four boss kills. Picking CLEAN or BRUTAL now plays one of its two, in turn (brutal ones bleed: `scripts/blood.gd`)
  (`scripts/kill_scene.gd`; clips `assets/anim/cain_kills.res`, baked by `tools/bake_cain_kills.gd`), then EAT. Looks only:
  the rewards are booked first, a tap or a pause ends it. It picks its own spot and camera from what's drawn in the room.
  `kill_grip.gd` keeps his hands on the boss as drawn, whatever size. Not used yet: SILENT KILL and TAKEDOWN still swing the heavy. DECISIONS 2026-12-24.
- 2026-12-24 Claude (Vig on build 182): nothing covers a boss's warning now. `game.gd _warning_slide` finds the nearest spot
  clear of the edge, the HP lines, every button, both rings, the caption, the red bars and a voice's box, and a boss off the
  screen warns from the edge nearest him. So a voice's line keeps its three seconds in one go. A body has no HP bar after CONTINUE.
- 2026-12-24 Claude (Torque's FIX FIRST on #58): after the hook threw a boss back, the next punches passed over him and still
  hurt (0.81 m off Rook on film). The low strikes from #57 fix it and are part of #53 now; new
  `test_a_punch_after_the_hook_finds_him` covers bodies 0.85, 1.0 and 1.28 (Rook), red without them.
- 2026-12-24 Claude (Codex on eb97cd2): a punch that changed between high and low just before it lands is whole when it does:
  `land_on()` drops what's left of the old steering and pose, or the hit-stop froze it there. `test_a_late_change_is_whole_when_it_lands`
  reads the wrist after every modifier, over real ticks. Gotcha: a switched-off arena takes its floor with it.
- 2026-12-24 Claude (Codex on 16a674c): the punch that shows is always for the one who's hit, right up to the frame it counts.
  `character3d.gd re_aim()` has no cut-off any more, and `land_on()` (called by `arena.gd _land_hit`) has the last word. Looks only.
- 2026-12-24 Claude (Codex on 5b02ea2): a voice's line that's hidden behind a "!" takes no taps (`game.gd _clear_names`). One
  used to close it before it could be read.
- 2026-12-23 Claude: PR #53 joined with main d63be59 (#51 and #50 in). No clash in the fight code. With it: a line in a box
  (`explainer.gd`, `voice_box.gd`) hides while it would cover an enemy's "!" and waits its time out, the fox test starts the fox
  from a known spot, and the move tests run up to 4x faster at the game's own 1/60 s step (`run_tests.gd _hurry`): all tests
  89 s -> 72 s here, and CI stops them at 120 s.
- 2026-12-24 Claude: each build packs three autoplay photos for 3idfoxstudios.com (`tools/pack_site_photos.sh`, PR #59); main puts `hunter_photos.zip` on the `dev` release. Renaming `flow_title`, `flow_pews_combat` or `flow_lair_overview` fails the build on purpose. The fox follow test no longer depends on frame time.
- 2026-12-23 Claude (Vig's play of build 155): CONTINUE's first drawn frame is the settled one. The camera is on Cain where
  the save left him (`game.gd` snaps the rig after `restore_state`), and every mesh is posed: `tree.advance(0.0)` only poses
  the bones, so `character3d.gd` and `fox_pet.gd` also tell the skeleton to update at once. Autoplay: FIRST FRAME PASS.
  START FRESH's card also says a reward still on its way from the last run will arrive.
- 2026-12-23 Claude (Vig's play of build 160): the fox is black from every side. `fox.glb` has no surface normals, so the rim
  light lit his whole body orange in most directions; `fox_pet.gd _with_normals` works them out at load. Now the rim is the thin
  ember edge it was meant to be (`docs/renders/fox_every_facing_before_after.png`). FIRST FRAME PASS also checks his colour and place.
- 2026-12-23 Claude (Vig's play of build 152): a profile file that won't open is never written over. `profile.gd unreadable`
  blocks saves and an old run's rewards wait; the title shows a card (`profile_sheet.gd`): TRY AGAIN, LATER, or START FRESH
  (two taps, sets the file aside as `.damaged`; the new file is written first as `.new`, so a full phone changes nothing;
  a leftover `.new` is blank by definition and is thrown away, never loaded). The run save has no such card: an unreadable run still reads as no run.
- 2026-12-23 Claude (Codex on 6cfcaa5): rewards in a very old run (Save v3) reach the profile once, whichever file fails to
  save. The run keeps carrying them until the profile is saved, and the profile remembers each old run it took (`carried`).
  Cleared too early, the old run waits as `run.json.owed`; if it can't even be moved, its file stays, hidden, until the
  next save carries the rewards on. All in `save_game.gd _hand_over` and `profile.gd absorb`.
- 2026-12-23 Claude (Codex on b060e02): a phone that runs out of room mid-save no longer loses the last good save. The run and
  the profile both write through `scripts/safe_file.gd` (temp file, read back, one rename). Checking `store_string` isn't
  enough: with files capped at 1 KB it still answered true and both saves were lost. A test's stand-in goes in `file`.
- 2026-12-23 Claude (Vig's play of builds 136 and 137): a hunt saves itself every 2 s and the moment you're hit
  (`game.gd _autosave`), a save replaces the old one in one step (`save_game.gd`), and every scene opens with the
  hero on his feet instead of in the falling pose (`character3d.gd _coyote`). The lair still saves at its own moments.
- 2026-12-18 03:50 Claude: LET IT OUT clip (Cain HUMAN -> HORNS -> DEMON, 3.0 s) on a hunter branch, NOT wired into play yet. Clip `assets/anims/cain_let_it_out.glb` (+ FBX in `assets/anims/fbx/`), timing map `data/anim_events.json`, preview `tools/render_let_it_out.gd`, renders `docs/renders/let_it_out_*`. Waits on Duff's look before any merge.
- 2026-12-16 Claude: Codex review of 4cec1e1 (CHANGES REQUESTED), both points fixed. (1) With `--until end` the bot's only PASS is now "credits rolled" (ending, credits, title); "nothing left to hunt" is a FAIL. Controls `--without price` and `--without nursery` fail as they must; `--until gus` still passes. (2) The bot equips the newest voice at the shrine and checks the loadout changed (`equipped=rook,ines,hollis` in the RESULT line); a full run that equips nothing fails. Found on the way: reopened sheets are renamed `Station_workshop2`, so the bot was closing the workshop early.
- 2026-12-16 Claude: M9 finished: realm weapon tables, the Chiseler, mirror copies, and the bot scavenging and crafting. Tests 129, autoplay 197 lines, full run to credits on seeds 1-3 (seed 1 twice, identical). CI green on 67224b6 (test, android, web); that CI web build loads to the title in headless Chromium at 390x844 with real touch taps.
- 2026-12-16 Claude: M9 part 1 (recipes for every realm's parts, new perk kinds, bag grid, hold-to-search) and M8 review fixes (a hit now really wakes a sleeping hero; asleep blocks DODGE, COUNTER and the context button; the fine-print slider acts; autoplay timer 600 s). One of the two M8 reviewers was cut off by a usage limit: the finale and ending path has had no second pair of eyes. Tests 126, autoplay 197 lines, full run to credits on seeds 1-3.
- 2026-12-16 Claude: M8 built: the Nursery (Hollis), Price & Partners (Price, three phases, OBJECTION, LOOPHOLE, fine print), the ending by corruption band and the credits roll. The full-run bot plays new game to credits on seeds 1-5. Tests 120, autoplay 197 lines.
- 2026-12-16 Claude: M7 review (two reviewers, each finding re-checked): 8 confirmed, all fixed with tests (a hazard could kill hero and boss at once; SHATTER hid SCAVENGE; a TAKEDOWN into a riposte was wasted; new trophies and voice specials had no TUNE sliders; per-kind attack cooldown was ignored; loot showed ids).
- 2026-12-16 Claude: M7 built: the Quarry (Rook) and the Ballroom (Ines) from data, rockfall and mirror hazards, voices and trophies. Tests 112, autoplay 188 lines, full run reaches Ines and Rook in both orders with seed 1 repeated identically. Looked at the renders: fixed an overhead slab that hid the floor, orange minions (tints multiply the model's orange; realm minions are flat-painted now) and a warning label that ran off screen.
- 2026-12-16 Claude: M6 review (three fresh-context reviewers, each finding re-checked by a second): 9 confirmed, all fixed with a test seen failing first. The one players could hit on main today: **the hero could fall out of the lair's open south end during the Furfur fight** (the bot found it); the edge is now closed to bodies. Tests 107, autoplay 180 lines, full run seeds 1-3 pass.
- 2026-12-16 Claude: M6 the spine on `claude/hunter-full`: realm registry, data-built realms, Save v6, seeded full-run bot, grudges as data, BRUTAL cap. Tests 101 pass (10 new, six rules broken on purpose to see them fail), autoplay 180 PASS lines, full run seeds 1-5 pass with seed 1 repeated identically.
- 2026-12-16 Claude: audited main on Godot 4.8 (91 tests, autoplay green), wrote docs/FULL_GAME_SCOPE.md; Duff approved it with all defaults.
- 2026-12-15: Godot 4.8 migration merged (#45, #46); Foxboard asset copies (#47).
- 2026-11-27: M5 Cellar Casino merged (#39).
- 2026-11-27 Codex: M5 seven-item design approved by Duff, implemented on `codex/m5-cellar-casino`; fresh-context preflight found and prompted fixes in vault combat, save reconciliation, atomic finisher reward, voice counters and test coverage. Final local checks: 91 rule tests, full autoplay, unsigned Android and web exports passed. Exact-head reviewer found a Pews healing regression on minion-only Loaded Dice; added red-first regression test and fixed the redundant interrupt.
- 2026-11-26 19:45 Claude: handoff refresh: free-flow (#32) and Vig (#34-35) marked merged, Pages live, #21/#22 shown merged, next steps reordered.
- 2026-11-26 18:05 Claude: fox pet merged (PR #34); Duff named it Vig (captions + credit use it).
- 2026-11-26 18:30 Claude: the fox pet (look B) on `claude/hunter-fox-pet`: follows Cain, eye = Demon Sight, lair greet, yip; tests 85 pass (2 new), autoplay FOX SIGHT/FOLLOW/EYE CLOSE/GREET.
- 2026-11-26 17:30 Claude: free-flow combat + predator stealth built on `claude/hunter-freeflow`; tests 82 pass (8 new), autoplay checks for lunge, counter, takedown, DODGE button, SNEAK button, Demon Sight, SILENT KILL.
- 2026-11-26 16:00 Claude: Duff asked for free-flow fighting + stealth; tapped "Buttons + swipe specials".
- 2026-11-26 13:25 Claude: PR #30 merged (CI green, fresh-eyes PASS c6463b1). Duff cancelled the second blind review. Polish PR for the review notes.
- 2026-11-26 13:12 Claude: Duff paused all games, then resumed Hunter a minute later ("build all of the fixes, cancel the reviews").
- 2026-11-26 13:10 Claude: fixed fresh-eyes note (prompts hid behind pause/GAME OVER sheets); wrote this file.
- 2026-11-26 12:55 Claude: fresh-eyes round 2 on 341e1df: no blockers.
- 2026-11-26 12:50 Claude: fresh-eyes round 1 blocker fixed (prompts freed on HUD rebuild); dialogue captions protected; camera pitch cap; tests 73.
- 2026-11-26 12:43 Claude: PR #30 opened with all 8 items; tests 71, autoplay pass; first CI green.
- 2026-11-26 12:22 Claude: Duff tapped "Build all 8" on the 8.5 plan.
- 2026-11-26 06:21 Claude: M4 (Furfur) merged as PR #29; web build job added.
