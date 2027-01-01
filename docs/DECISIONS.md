# Decisions log (catch-up file for Claude, Grok and any agent)

## 2027-01-01: hits and grabs that meet the body (Claude; Duff: "do what you can to make the hits and grabs in devil you owe more realistic")

**Looks only. No damage, reach, timing, position or difficulty changed.** `test_contact_changes_only_the_picture` plays the
same fight with and without it, tick for tick. `tools/fullrun.sh` seeds 1 and 2 matched main on every tick too, once the bot's dice
were taken off the random stream it shares with footstep sounds (that sharing is why a plain run's `damage_taken` differs).

What was wrong, measured on main 0bfb3ff: only the jab, cross and hook touched anyone. With empty hands HEAVY, SPIN, TAKEDOWN and
SILENT KILL were sword swings, LUNGE a shield bash, LAUNCHER a throw. Every enemy and boss had one claw swipe, and it stopped 0.3 to
1.7 m short of Cain. Every hit played one chest flinch from any side. A killed man stood still for half a second, then sank.

1. *What a blow looks like and where it lands* is `data/strikes.json`, a line for each move, enemy and boss power: clip, limb, part
   of the body, how far apart. `scripts/strikes.gd` reads it.
2. *Bare-hand clips* and two matched grabs are baked by `tools/bake_contact.gd` (docs/ANIMATION_RECEIPTS.md, Set 6).
3. *Distance*: the drawn body steps in or off (`Character3D.stand_off`, `shown_shift`); the body the rules know stays put, and he
   walks back after. Two people never stand drawn inside each other.
4. *The last centimetres*: `scripts/touch.gd` puts the fist, hands, foot, shoulder or blade on him for the frame the hit counts.
5. *What it does to him*: `scripts/flinch.gd` pushes him the way the blow went, from the part it hit, as hard as it was, feet
   planted, already giving on the frame that freezes. A dead man's ragdoll carries the last blow on. The white hit flash is half as
   strong, so you can see it.
6. *Grabs*: TAKEDOWN and SILENT KILL on a minion hold him (`scripts/clinch.gd`): hands on him from the moment Cain has him until he's
   on the floor. He's dead by the rules when he always was, and any move of Cain's lets go at once. Hollis's embrace closes round Cain.
7. *HUSH*: every boss's head went inside Cain's. He stands a cheek's width off now.
8. *Down on the floor*: a low punch aimed at the pose his clip was about to start, not the one on screen, so a hook that threw him again
   stopped 0.33 m short (on main too). `scripts/low_reach.gd` reads the drawn body now: 0.14 m, and the test holds it under 0.25.

Not done: the finisher still throws everyone within 3.2 m and only meets one of them; a boss survives TAKEDOWN, so he's seized and thrown but
not pinned; grubs are too low to grab; thrown dice, papers and sermons still land without anything touching him.

## 2026-12-31: Cain's tide speech, as the fight with Vesper opens (Claude; Duff, Dec 31)

**Duff's calls:** the shape of a famous promise turned malevolent, "not overtly threatening ... inescapable"; "Love it" on the
words; "All in one hunt"; "Make it early...I think its a good hook". They are Cain's first spoken words. **The words are
his, exactly** (`test_the_tide_speech_is_duffs_words`): a changed line goes back to him.

1. *Where.* The Pews, the moment the fight opens: after the AMBUSH tap, or when Vesper sees him first. Stalking, studying and
   the ambush the first hunt teaches are untouched before it, and the ambush lands right after "Okay." with its free special.
2. *Once per player.* The profile remembers it (`said`, filled in for old profiles). Dying, limping home or a later visit
   never brings it back. An old profile hears it on its next church visit, while three or more of the six are alive; after
   that "when there's two of you left" isn't a promise any more.
3. *Nothing is booked until it's over.* The game doesn't save while he talks, so whoever closes the tab halfway comes back to
   the stalk and hears it then. PAUSE (or a phone call) holds it and RESUME goes on; a kill ends instead.
4. *A tap brings the next line, SKIP ends it.* One tap doesn't end all of it: a player who's hammering STRIKE would lose
   the only time it's played. The first 0.6 s take no tap.
5. *How.* `scripts/speech_scene.gd` plays `data/speeches.json` on the endings' stage (`scripts/ending_stage.gd`), in the room the
   hunt already stands in; its people are made while the hunt loads. The words use the endings' low lettering, now in `UI`.
6. *Subtitles only:* the game has no voice acting.

## 2026-12-31: two phone apps, one without the DEV MENU (Claude; Duff: "Take the dev menu out", then "Yes, make two apps")

The one app CI made was a debug export, so any player could open the DEV MENU (SKIP LEVEL, GOD MODE) with three fingers
or five taps on the version. Three fingers happens by itself when two thumbs are playing.

1. *`hunter.apk` is the players' app now*, a release export. `DebugMenu` only switches on in a debug one, so nothing in the
   game had to change. It kept the name because every app already out there updates itself from that file: the itch
   ones lose the menu with their next update.
2. *`hunter-dev.apk` is Duff's*, the debug export with the menu. Same package, build number and key, so it goes over the
   other and keeps the save. Duff's app before this one also asks for `hunter.apk`, so the dev one has to be put on by
   hand once; from then on it asks for its own kind (`Config.apk_name()`).
3. *CI checks it* with `tools/check_apks.sh`: both apps have our package, this build number, the update permissions and the
   keystone's certificate (`signing/keystone.sha256`, the one every installed app has), and only the dev one is debuggable.
   `tools/test_check_apks.sh` breaks each of those on purpose first. A build with a throwaway key fails now, because
   its app couldn't go over an installed one. (Codex on ecc6ef2: written straight into `build.yml`, a failed signer
   check was hidden by the pipe after it.)

## 2026-12-31: the four endings, picked at Price's desk (Claude; Duff, Dec 31: "Build the endings")

**What decides, and why.** Duff, Dec 21 to 30: his choices pick the ending, with no meter; four endings; each leaves its own
mark (docs/FULL_GAME_SCOPE.md section 4, item 6). So corruption no longer decides anything at the end, and neither do CLEAN or BRUTAL.

1. *The desk.* With Price down a ring lights up at his desk. PRICE'S DESK there opens the last pick (`scripts/desk_sheet.gd`):
   every open ending is a button, a closed one says which clause was never read, the hidden one isn't mentioned until it's
   open. A second sheet quotes the clause and asks again. CLOSE and BACK cost nothing. COLLECT has no needs, so every run can end;
   `test_choices_open_the_endings` walks every mix of clauses, secrets and Furfur. Rules: `scripts/ending_rules.gd`.
2. *Old saves* open as before. One made with Price already down (when COLLECT was all there was) comes back to a lit desk.
3. *The hidden ending costs Furfur for good* (Claude's reading of "It costs VENT and his lore"): his stage becomes `released`,
   the cage stays empty in the next run, no TALK, VENT or mercies. What Cain already learned from VENT stays in his hands,
   and clauses already read stay read, so the next run still has the other three endings.
4. *The scenes are live*, not pictures: the game's people on the shared library's clips, in the game's rooms
   (`scripts/ending_stage.gd`; how to write a shot is at the top of it, the shots are in `data/endings.json`).
   The nine still pictures behind the old cards are gone. The desk stands half a metre nearer than in the fight, so someone can sit behind it.
5. *The marks* (`scripts/ending_marks.gd`): cracks on the hand that signed; a shadow with horns (he casts his transition's);
   two scars at his hairline; Furfur's chain round his wrist. They show in the endings only. A new run starts without them.
6. *New models, all made here, no paid tool*: Ruth Vantre (Cain's own painted face moved into a woman near sixty: his eyes, a
   grey bob to the jaw, a plain dress and a cardigan; no costume, no tell), Price's chair (in the fight too, behind his desk), files,
   the contract whole and torn, the chain. Price's desk was baked again: its paper stacks were bent out of shape close up.
7. *Left as it is*: a mercy costs $10, and only the church's plate and the Casino's slot give cash, so PAID IN FULL takes
   about one extra hunt in the church and KILLING THE UNKILLABLE about two or three.
8. *A pick that can't be saved costs nothing* (Codex on 71a48ab): the ending is written to a copy of the profile first
   (`Profile.commit`). If the phone is full, nothing changes and the sure card says so; the same button tries again. The
   profile also remembers which run ended (`finished_run`, a print of the run's file), so a run file that couldn't be
   deleted is never offered as CONTINUE and an ending can't count twice. New profile key, filled in for old profiles.
The words are drafts: Torque or Blitzo reviews them, Duff sees the lines.

## 2026-12-31: round buttons with room between them, lettered like the title (Claude; Duff: "Buttons need spacing and font love ..think of wrr and how its buttons work without losing the analog strike feature that I like")

Duff right after: "Keep the art style as is and add that specific games fonts and stylings to the buttons please". So the
layout and the behaviour come from Wash, Rinse, Regret, and every bit of the look is this game's own.

1. *Round, in an arc about each thumb.* DODGE, COUNTER and the context button go round STRIKE; SNEAK and SIGHT sit over MOVE.
   Every gap is at least 24 units (COUNTER stood 12 off the ring). `scripts/thumb_button.gd`; the centres are at the foot of
   the layout constants in `scripts/game.gd`; `test_the_thumbs_buttons_have_room` holds the gaps.
2. *STRIKE hasn't changed*: same place, same size, same tap, hold and swipe, same timing. Only its words are lettered.
3. *How WRR's buttons answer:* a finger 8 units outside still counts, the button goes down under the thumb and stays down
   long enough to see, it glows when now is the time (COUNTER on "!"), it's lit while it's on (SNEAK, SIGHT) and dull when it
   would do nothing. DODGE and COUNTER act when the finger lands; before, they waited for it to lift. That's the one change
   to the feel of a fight (Claude's call). The others still act on lifting, so a finger can slide off. The glass between
   the round buttons is STRIKE's, corners of their squares included.
4. *The game's lettering is on every button there is*, menus too (`UI.theme()`), a little bigger than the plain letters were.
   HIGH CONTRAST turns it plain, and the round ones flat black and white.
5. *HP, money and the goal stand on a dark strip*, and STRIKE, MOVE and TAP · HOLD · SWIPE have a dark edge: thin and
   see-through, they were lost over pews and candles. SCAVENGE's hold fills a ring on its button. The strip is measured
   every frame, after the words change: a line can grow without its box growing (Codex on 1d81b2c).

## 2026-12-30: the game's own lettering and its icon (Claude; Duff: "Mix 1 2 and 4", then "1 and the chip")

**Looks only. No rule, timing, number or save changed.** Duff saw four styles, asked for three of them mixed, and picked
the first of three mixes ("More pen"). The small text and where each goes are Claude's calls.

1. *Titles, names and warnings are drawn for this game* by `tools/gen_lettering.py`: every letter is pen strokes in that
   file, none is taken from a font. It writes `assets/fonts/owed_pen.ttf` (small letters print as capitals) and the
   title picture. In code: `UI.title()` for a heading, `UI.letter()` for words in the world.
2. *Everything small is Grenze* (SIL OFL 1.1, notice in `assets/fonts/GRENZE_LICENSE.txt`, named in both credits), cut to
   the letters the game can show. Its numbers are swapped for its level, equally wide ones, so HP doesn't jump about.
3. *HIGH CONTRAST makes every word plain*, the title included, at once and without rebuilding anything (Codex on 4ed5a6d1:
   small text stayed in Grenze, and words already standing in the world kept their drawn letters). Every label shares one
   of two fonts, `UI.small` and `UI.drawn`; `scripts/fonts.gd` changes what's inside them. It has to load after Settings.
   A sheet that's already open (PAUSED under SETTINGS) changes its plates in the same moment (Vig, build 210).
4. *The introduction is lettered like the title* (Duff on build 208: "match the title fonts and keep that same kind of
   design"): `UI.story()` = gold drawn letters, the title's pen stroke, a plain small line. The endings' cards get the same.
   Words never cover a face (Vig, build 210: FIRST NAME ON THE LIST ran over Vesper's). Five pictures were shot again with the
   people higher up. `tools/render_cards.gd` writes where each face is (`assets/art/cards/faces.json`), and a test checks
   every card at every text size.
5. *The icon* is the red and gold casino chip from #41, art unchanged. It's the web page's icon too, which #41 left out.
   #41 can close once this is in.
6. *Cain's title picture was shot again.* Duff on build 208: "it looks like his left shoulder vanished". The model was
   whole: his fighting stance turned that shoulder back, and from the camera his wide collar hid it. `tools/render_title.gd`
   now stands him square with both arms clear, in the picture only, and the title sits below his shoulders.
   Looking for more of the same: Price lay with his head behind his chest in one ending's picture, so he read as headless.
   That one was shot again too.

## 2026-12-24: Cain's four boss kills (Claude; Duff's note of Dec 23, relayed by Torque: "clean kills and brutal kills")

Duff on the first film (Dec 24): "the brutal kill needs blood, gore etc but the animation is cool, he should have more
than one animation for each kill choice I think but brutal should be bloody". So: blood, and a second one of each.
His yes on the new film comes before any merge. Claude's calls, all easy to change:

1. *CLEAN*, never any blood: `snap` = both hands on the kneeling boss's head, one turn, he drops. `hush` = a hand over his
   mouth from behind until he stops, then laid down (a choke came first; the arm vanished in Vesper's cowl).
   *BRUTAL*, always bloody: `slam` = up by the throat, slammed on his back, a fist through him. `heart` = a fist into his
   chest, his heart out, held up, crushed. The two of a sort take turns; which comes first goes by how many voices he has.
   Blood is `scripts/blood.gd`: spray, a wound, a soak down his front, Cain's arm and coat, a pool that stays. Cain's own
   comes off when the scene ends. There's no setting to turn it off yet.
2. *Every boss with a FINISH* gets the same four. Price has no FINISH (his end is COLLECT), so he has none.
3. *Looks only, and since Dec 28 really so* (GPT's review of caed868 found two leaks). The arena is switched off while a
   kill plays, like under PAUSE, and only the drawn models go on stage. Before, Cain's real body went with them (2.6 m in
   the test, and the autosave kept it), and watching used up slot effects and cooldowns that skipping kept.
   Rewards are booked before it starts. A tap skips it, a pause or a call ends it, and a closed tab
   loses nothing. The HUD steps aside and EAT waits for it (3.1 to 4.3 s).
4. *Both bodies play one matched pair of clips* on a shared stage, off one clock, with the ragdoll and every solver
   off. The scene looks for clear floor and a camera nothing drawn stands in front of; a boxed-in kill plays from high up.
   Painted people have their own arms and shoulders, so Cain's hands are set last of all, on the boss as drawn
   (`scripts/kill_grip.gd`); where an arm falls short, his hips go with it and his feet stay planted.
5. *Not done (done Jan 1, 2027, above):* SILENT KILL and TAKEDOWN on minions keep the heavy swing. A short neck snap for SILENT KILL is the
   obvious next one, if Duff wants it.

## 2026-12-23: the whole game painted (Claude; Duff: "Get an art pass on hunter in its own lane please")

**Looks only. No rule, timing, number, collision or save changed.** The look is the one Duff settled on
Dec 21: hand-painted, big black shadows, no outlines, dark rooms with one colour used sparingly.

1. *People are skins on the same skeleton.* `scripts/painted_body.gd` + `data/people.json` hide the mannequin
   and hang a painted mesh on the 65 bones; the pose the rules read isn't touched. Adding someone = a GLB
   and a few lines of data. `test_everyone_is_painted` fails if a foe in the data has no model.
2. *Places are data.* `scripts/painted_room.gd` builds `data/rooms/<id>.json`. The old boxes are still there,
   felt but not drawn (`unseen`), and a test checks that each one has something painted standing on it and
   that nothing painted looks solid without one.
3. *Bosses pass as human until the fight turns* (boss phase 2). Vesper's ring of candles and Price's horns
   show then; before it, Price's horns are in his shadow only. Duff OK'd both models for this repo Dec 23.
4. *The lair* is a lived-in apartment. The third look is HOLLOW: colder and messier. It was HELLMOUTH, in red;
   Duff ruled the red out on Dec 21.
5. *Download size.* Textures of 512 and under are WebP, floors and Cain are Basis Universal
   (`tools/set_texture_imports.sh` says why, with the numbers).
6. *Meshy.* Grub, slot machine, roulette table, chandelier and cribs start from Meshy shapes (Duff's credits),
   cut down and repainted. The Stone Brute was refused there and is hand-built. `assets/models/SOURCES.md`.
7. *Autoplay* checks the lair's voice line before it waits for the fox: the line is up for three seconds and a
   software renderer can spend them all watching the fox run.

8. *Cain stays himself* (Duff, Dec 23: "Big moments only"). Corruption changes the lair, never his body. The demon
   shows when he eats a boss, once the voice sheet closes: he doubles over (`cain_let_it_out.glb`, PR #50), the horns
   break through, the demon comes out on the clip's roar, the horns go last. About five seconds from first horn to
   himself. Beats in `data/anim_events.json`, the rest in `data/people.json` `big_moment`; another moment calls
   `show_demon()` in `scripts/hunt_arena.gd`. The rules don't count it as a move, and walking off ends the clip.
   Duff said yes to the boss moment on Dec 23 (9:04 PM CT). Any other scene is still to be chosen.

9. *Nothing painted hides a fight* (Dec 24, Vig's play of build 176). Pieces taller than 1.3 m use
   `shaders/paint_wall.gdshader` and open a soft hole in front of Cain, the boss and anyone standing
   (`PaintedRoom.see`, fed by `hunt_arena.gd` `seen_people()`). A voice or tip box steps down between the buttons
   while a fighter stands under it (`game.gd` `_step_down`), and lets taps through down there. A boss's warning
   slides off the HP lines and back from the screen's edge (`_off_hud`, `_inside`). In a big moment the camera steps in and a light finds
   Cain while he stands still. All looks only.

10. *The boss heads, second go* (Duff, Dec 24: "The portraits still need work", then "Yes, do the others", then yes to
   putting them in). The first heads had healed and blurred most of Cain's painted face away and put the iris under the
   real eye. These keep the paint, then get their own bones, age, hair in separate locks and one thing that is only
   theirs. 9,500 to 14,000 triangles each in play. Ines's cowl is violet now; the pale one washed out.
11. *A boss's warning always reads* (Dec 24, Vig's play of build 182). It slides to the nearest spot clear of the buttons,
    rings, lines, caption, red bars and a voice's box, keeps a size a phone can read, and a boss winding up off the screen
    warns from the edge nearest him. Before, that warning was off the screen with him. Looks only: the wind-up, the
    ground ring and the hit are as they were. Picture: `docs/renders/art/warnings_clear.jpg`.

11. *The rest of the screens* (Duff, Dec 29: match the art through the entire game in the locked look). Menus, sheets,
    buttons, sliders, scroll bars, captions, STRIKE and MOVE are painted plates and brush rings (`tools/gen_paint_ui.py`
    -> `assets/art/ui/`, put on in `scripts/ui.gd`). HIGH CONTRAST keeps its flat black and white. Slam, rock and
    gas marks are one brushed circle (`Paint.ground`), and the paint ends exactly where the hit does. HP bars are one
    stroke. The bag, workshop, trophy wall and map show pictures of the game's own models (`tools/render_items.gd`), an
    eaten boss speaks with his face, and each ending has pictures from the game's places (`tools/render_cards.gd`).
    `test_everything_has_its_paint` fails when something new has none.
12. *A caption lifts a lowered line* (Dec 29). A voice box that had stepped down between the buttons was covered by
    the next caption. `_step_down` now moves it up. The wound-up finish of a low punch lets go of a target that has
    left the scene (`low_reach.gd`): same hits, no more errors in a full run.

13. *Paint moves nothing the rules measure from* (Dec 29, Codex on 9ab12b5). Painted pickups in the Casino and the
    realms sat 11 to 20 cm lower than the old boxes, so they could be taken from up to 1.5 cm further, and the
    self-play bot's path drifted from there. The node is back where the box's middle was and only the paint lies
    lower. Self-play seeds 1, 2 and 3 (3 with BRUTAL) now match main `e72219f` at every physics tick: where Cain, the
    boss and every minion stand, their HP and the move's clock. `test_paint_keeps_the_reach`.

14. *The hook lands on a man on his feet* (Dec 29). Measured on the painted surfaces, the third punch of every combo
    swung 25 cm wide of Rook from close in when his HP dropped; the clip was made for arm's length. `HookReach`
    (`low_reach.gd` with no lean) pulls the arm alone onto him for the contact. Looks only: the self-play runs still
    match main tick for tick. `test_the_hook_lands_on_a_man_on_his_feet`.

15. *Three slips from Vig's play of build 203* (Dec 30). The STUDY tip names the boss you're hunting, not always Vesper.
    A tip at the top moves down when a slot's timer adds a line above it. The trophy wall lists only what it gives.
    `test_the_words_fit_where_you_are`.

**Still plain:** the training arena and the movement test (tools, not in play), and the letters: the title and
prompts use the engine's own font. No lettering has been picked.

## 2026-12-22: smoother combat moves (Claude; Duff on the combat film: "Fix all seven")

**Rules did not change.** Every hit time, damage, reach, stun, i-frame, roll and lunge number is as it
was. Moves are fitted to those numbers, not the other way round.

1. *Hits land when the fist does.* `Character3D.act(what, hit_in)` starts a clip late and plays its
   wind-up at 0.6x to 1.9x so the blow is out on the tick the rules land it (`CONTACT` holds each
   clip's moment). Enemies start their swing up to 0.4 s before their damage (`lead_in`), inside the
   warning they already had, so the arm arrives with the damage.
2. *One move at a time.* Actions were a fixed stack, so a mashed fourth strike was hidden under an
   older one. Starting a move now stops the others, and `PoseBlend` (new, `scripts/pose_blend.gd`)
   fades the leftover pose out in `move_blend` seconds (TUNE). `is_acting()` now answers from a clock
   with the old clip lengths, so the rules see exactly what they saw.
3. *Fighting stance* while an enemy who has noticed him is within `guard_range` (TUNE, 7 m).
4. *Hook, knockdown, get-up, lunge, roll*: new baked clips, docs/ANIMATION_RECEIPTS.md set 4. The
   get-up is looks only: he can move, dodge or strike the moment the stun ends, as before.
5. *Kick and block* are remade but still have no button. Wiring them in is Duff's call.
6. *One behaviour change to know about:* striking out of a roll now ends the roll's slide. Before, he
   punched while still gliding along the floor.
7. *Sparks* drew in the middle of the room in Godot 4.8 (a burst already emitting when it's added).

8. *A called-off attack leaves nothing* (Codex review of 9f95c91). `stop_act()` also withdraws a start
   the tree hasn't shown yet and a queued press; a knockback ends an enemy's early swing; death clears
   every action. A phase change revives a boss who isn't dead, so there his stun runs on, as before.
   A realm script that overrides `_cancel_boss_attack()` without `super()` must call
   `dummy.stop_act("enemy_swing")` itself: `test_cancelled_swing_leaves_nothing` checks every realm.
9. *Joined with the live widescreen game* (main c4accbb). Vig's play of build 142, which was still
   upright, saw TAP SNEAK TO CROUCH run through the fight's buttons. The widescreen layout had already
   moved the prompt clear of them, so nothing in the layout changed here;
   `test_prompts_keep_off_the_buttons` holds it for every prompt, both hands, all four text sizes and
   four screen shapes.
10. *Low strikes* (Dec 23, from Vig's play of build 146; Duff watched the film and said to
    send them to review). Jab, cross and hook at
    someone on the floor use `cain/LowJab`, `LowCross` and `LowHook`, and `scripts/low_reach.gd` steers the
    fist onto him. Same action, clock, reach, damage and hit frame: only the clip differs (`LOW`,
    `FLOORED` in character3d.gd). Sparks start on him, and a light hit no longer stands him up mid
    get-up; the rules still count the flinch.
    *Who it's for* (Codex review of babe9f4): `_victim()` asks the same question in the same order as
    `_check_hit()` (boss, then minions), so he kneels only over the one who takes the damage, and
    `_re_aim()` asks again every frame of the wind-up. A new arena that changes who a swing hits must
    change `_victim()` with it. Any called-off punch lets go of the body (`LowReach.let_go`).
    *What it does to the rules:* nothing, but for the flinch: with that one line off, ten full-run seeds
    matched #53 on every event and all damage. With it on, the first difference is half a millimetre in how
    far a boss slides when he's thrown down while getting up; the bot's runs drift apart from there.
    Before and after: `docs/renders/low_strikes.gif`. Weapon swings, heavies and specials keep their clip.

**Proof it's as hard as before.** The same scripted inputs in the old and new code: 18 cases, every hit
and hurt on the same frame for the same damage, positions equal to 1 cm. The full-run bot
(seeds 1-6, title to credits) took 44 damage a run on average before and after, no deaths, 4.5 minutes.

## 2026-12-22: The Devil You Owe goes widescreen (Claude)

**Duff's words, Dec 22 2026:** "Also unless specified our games will be made widescreen as a standard", and,
asked which upright games to turn, "The Devil You Owe" (then "Not rush wait wildmade"). Everything below
that isn't in those words is the builder's pick.

- **Base:** stacked on `claude/hunter-full` (PR #48, the full game), not on main. That branch holds every
  screen the game has (six realms, the ending, the credits) and rewrites the same files a widescreen
  change has to touch, so a main-based version would have missed screens and collided with it.
- **Settings:** 1280x720 with the same `stretch/scale` 1.3333, so the UI canvas is 960x540 (1170x540 on
  Duff's phone) and the 72-unit touch rule still means the same size on glass. Orientation 4, sensor
  landscape: opens sideways either way round, also with auto-rotate off.
- **Each thumb has a bottom corner.** Strike side: the ring in the corner, DODGE beside it, COUNTER over
  DODGE, the context button over the ring, HEAL in the top corner, combo and weapon between them. Stick
  side: the stick in the corner, SIGHT, SNEAK and PAUSE in a column over it. LEFT-HANDED mirrors it all.
  `SwipePad.home()` and `VirtualStick.home()` say where the thumbs rest; the whole half still takes
  touches, as before.
- **HP and the profile line sit beside PAUSE,** not top centre. Bosses come at you from the top of the
  screen, and their health bar and "!" were printed over (Vesper, Gus).
- **COUNTER's cue** is "COUNTER" with "> ! <" under it (was "> COUNTER <" on one line, which only fit a
  small button in small letters). HUD buttons shrink their words to fit (`UI.set_fitted`).
- **Voice lines are not also captioned.** The voice box is the line in words; upright, the same words ran
  along the bottom too. There isn't the height to print them twice. Over an open sheet the box speaks
  from the bottom, off the sheet's heading.
- **Sheets:** `UI.sheet` scrolls when it's taller than the screen (from the starter's widescreen change,
  godot-game-starter PR #47). Lair stations keep CLOSE beside the heading and lay buttons side by side.
  The trophy wall is a column per kind (offence, defence, utility); which slot is which did not change.
- **Camera:** same height, angle and lens as before. A Godot camera keeps its up-and-down view, so the
  wide screen shows the same distance ahead and behind and about four times as much to the sides.
  Distance and angle stay on TUNE sliders.
- **Browser build:** an iPhone held upright gets the game turned sideways to fill the screen
  (`web/portrait_rotate.js`, copied from Chaos). Played by touch in Chromium at iPhone size, upright and
  sideways. Not yet on a real iPhone.
- **From Vig's play of build 133 (same day):** the controls list for keys and pads sits in the stick's corner
  (it covered SNEAK and SIGHT) and a finger puts it away; TAP SNEAK goes once SNEAK does, steps aside
  while a minion is on you, and no fight prompt shows after the boss falls; names over stations and props hide while the HUD covers their spot;
  a small DejaVu symbol font ships (`scripts/fonts.gd`, from Chaos), because a browser drew the search dots
  and the shapes over a boss's head as empty boxes. The lock emoji is gone: no font we ship has it.
- **From Vig's play and review of build 134 (same day):** a fight prompt goes when there's nobody left to try
  it on (STRIKE stayed up and kept SNEAK from coming back). A minion you outran no longer counts as hunting you
  once it's past `chase_max`, though it stays angry. Names in the world are now checked last in each
  frame, after the camera and buttons have moved; they were a frame late, which let CAGE and TROPHIES slide
  under buttons. A name slides sideways to stay clear of the HUD, the thumb rings and other names, and hides
  only when half its width isn't enough. The STUDY line goes once Vesper sees you. A prompt hides while
  anyone's "!" is on it. Lair names draw over walls, and keep off the hit and weapon counts too. Changing hand or text size
  mid-game rebuilds the HUD; the old one gives up its names first, or the checks go on watching for nodes that are gone. DejaVu's full LICENSE ships inside both builds (`assets/fonts/*.txt` in the export
  filters). NEW GAME keeping parts and corruption is on purpose: see 2026-11-24, it clears only the run save.
- **Tests:** `test_wide_screens_fit` (every screen in `tests/wide_screens.gd`, two shapes, two text sizes,
  both hands), `test_each_thumb_has_a_corner`, `test_web_build_turns_sideways_when_upright`; autoplay's
  WIDE, THUMB SCROLL, PLACE, SHEET TOUCH and SHEET SCROLL lines. `tools/render_wide.gd` draws every screen.
- **Still to do, in its own PR (rule file, needs Duff's OK):** AGENTS.md's "Base canvas 720x1280" lines.
  Nothing in CI reads the finished APK's launch screen yet: that takes a `build.yml` step, which is
  protected. It was checked by hand with the starter's `tools/check_orientation.py --apk`.

## 2026-12-16: Milestones 7 and 8, the thin run to credits (Claude)

**What was built.** The Quarry (Rook), the Ballroom (Ines), the Nursery (Hollis) and Price &
Partners (Price) as data-built realms; the ending by corruption band; the credits roll. Details:
docs/HANDOFF.md. The full-run bot plays new game to credits.

**Judgment calls (Duff can overrule any of these).**
1. *Hazards, simplest form.* Rockfall marks where you stand and hurts whoever is under it, you or
   them (DESIGN: "bait enemies under"). Mirrors are a SHATTER button that cuts every enemy near
   the mirror and you a little (DESIGN: "cuts you too"); mirror copies of the hero wait for M9.
   The lullaby is a drowsiness number: standing still fills it, moving drains it, 100 = asleep
   until time runs out or something hits you. Fine print is floor discs where specials are void.
2. *A hazard never kills both sides at once.* A rock that kills you does not also finish the boss,
   and the mirror that wins the fight does not also kill you. Why: the review found GAME OVER on
   a won fight.
3. *TAKEDOWN and FINISHER go through Ines's riposte.* They are earned by the combo, and their
   i-frames swallowed the punishment anyway, so the move was being spent for nothing.
4. *Price is not a voice and is not eaten.* DESIGN lists five voices and says of his realm "no
   loot; you're there to collect". The fallen Price offers COLLECT, which ends the run.
5. *The loophole is one clause.* If you have read at least one hidden contract clause in Furfur's
   cage, LOOPHOLE appears on the context button while Price objects (or while the objection is
   in force): it throws the objection out and hurts him. More loopholes tied to specific clauses
   are M11. Without any clause the fight is still winnable with plain strikes.
6. *After credits:* the run save is cleared and the title shows NEW GAME; the profile (voices,
   trophies, corruption) stays, as approved. What a second run should reset is M12.
7. *Trophy perks differ in size, not in kind yet* (Rook +30 HP, Ines +25% special, Hollis -8
   heat). New kinds of perk are M9.
8. *Credits* name the studio, Duff, the CC0 animation library, the fox's CC-BY credit and Godot.
   No AI tools are named (Duff's rule for the studio's games; a test checks).

**For Duff: the endings are not all reachable yet.** Finishing all five bosses CLEAN adds 5 + 10
corruption each, plus 5 for chaining Furfur: 80. So today every run ends in the third band (THE
DEVIL YOU OWE), and BRUTAL only pushes it higher. That matches the approved rule that corruption
falls only through mercy choices, but those choices arrive with the grudge quests (M10), Wren (M11)
and the endings pass (M12). Until then the other two endings can only be seen by a test. If you
want them reachable sooner, the cheapest change is to lower what CLEAN and EAT cost.

**Placeholder writing** (realm files, voices rook/ines/hollis, endings): mine, unreviewed. Torque
or Blitzo reviews it; Duff signs it off.

## 2026-12-16: full-game scope approved; Milestone 6, the spine (Claude)

**What Duff decided.** He approved `docs/FULL_GAME_SCOPE.md` with every default in its section 4
("I approve", Dec 16). That settles, until he says otherwise: Cain is a skip tracer for a collections
agency; Mom is Ruth Vantre, a hunter before he was born, six pages of field notes; Detective Dana
Wren is on his tail and can't be fought; three endings by corruption band plus the hidden Furfur
ending; corruption falls only through mercy choices; re-hunts stay but BRUTAL is capped at level 3;
lair rooms stay open from the start; NEW GAME after credits keeps the profile and Settings gets
ERASE EVERYTHING; the full-run bot stays out of CI and `build.yml` is not edited.

**What M6 built and why.**
- `scripts/realms.gd` + `data/realms.json`: one registry for realm ids, names, arena scripts and
  unlock chains. game.gd, title.gd, the map room and the save read it. A bad or unbuilt id opens
  the Pews. Locked portals now say what opens them ("EAT GUS") or "NOT YET".
- Save v6: the encounter blob is under `realm` (it was `pews` for every arena). v1-v5 migrate.
- `scripts/realm_arena.gd`: a realm built from `data/realms/<id>.json` over `_defaults.json`:
  room, foes, loot, and nine kinds of boss power (burst, zone, heal, shots, charge, slam, armor,
  grab, counter), any number of phases, per-phase move lists. `realm_tuning.gd` gives every number
  in that file a TUNE slider, named `<realm>_<path>`.
- `scripts/fullrun.gd` + `tools/fullrun.sh`: a bot that plays from the title with no god mode.
- Voice grudges are data (`voices/<id>.json` "grudge"); BRUTAL says "voice power" and stops at 3.

**Judgment calls (Duff can overrule any of these).**
1. *The Pews and the Casino keep their own scripts.* The scope said they would move "onto the new
   base". They joined the registry and the new save, but I did not rewrite 1,300 lines of tested
   fight code into data: no player would see a difference and the risk was real. The new base
   extends `pews_arena.gd`, which already held the whole hunt behind hooks. So `pews_arena.gd` is
   in practice the hunt base class with the church in it. Renaming and splitting it is cleanup for
   later, not a blocker.
2. *The bot does not send raw touches.* It calls the handlers the touch controls call (gesture,
   context button, COUNTER, DODGE, HEAL, sheet buttons) and steers through `arena.bot_stick`.
   Why: it runs headless with fixed frame steps, far faster than real time, and the swipe pad
   times taps with the wall clock. Raw-touch coverage stays with `tools/autoplay.sh`.
3. *The bot is a person, not a machine.* It notices 75% of wind-ups and answers after 0.3 s
   (`--notice`, `--reaction`). With instant reactions it took zero damage all run, which proved
   nothing. A control run (`--style passive`) walks up and never fights back; it must die, and does.
4. *Seeding.* Normal play is untouched. With `--seed N` every scene load is seeded and the casino's
   own RNG follows the engine seed, so one seed gives one RESULT line.
5. *Realm unlock chain is in data now*: Quarry and Ballroom need Gus, the Nursery needs Rook and
   Ines, Price & Partners needs Hollis. All four are `built: false` until their milestone.

**Found while building (for Duff, M13 balance).** The bot kills Vesper in about 25 game seconds
and finishes everything built in about 1.2 game minutes of play, taking 0-27 damage. It taps as
fast as the game allows, which a thumb can also do. Bosses probably die too fast under steady
pressure; that is a tuning call for a real phone, not something I changed.

## 2026-11-27 — Cellar Casino (M5): Duff's seven-item approval

- Vesper must be eaten before Casino opens; no later realm unlocks yet.
- The Casino is rotten luxury: crimson neon, black ink, gold inlay, roulette floor and vault. Use existing rigs and free geometry, no paid assets.
- Loan Sharks are slow heavy collectors; Dealers are slippery, ranged card users and reposition around tables.
- Optional cursed slots grant a temporary supernatural blessing or curse; no actual money or purchases. Gus charges them in phase two.
- Gus is a crooked showman at first, desperate debtor in phase two (All In). His named powers are Double or Nothing, Loaded Dice, House Edge.
- CLEAN grants Lucky Coin; BRUTAL grants voice level, EAT grants voice. Chips, wire, slot glass and roulette duster are Casino loot.
- Debt grudge locks Gus's powers until the optional Casino vault return visit. Keep Cain, Vig, existing saves and all approved art. No blind player review or paid assets.
- Implementation judgment calls: use the two equal HP pools (150 each), slot effects last 10 seconds by default, Gus uses his equipped slot plus toward/away swipes, and the vault is defended by the two existing Casino archetypes. Balance remains tunable.

## 2026-11-26: Cain's pet fox (Claude)
- Duff (via the project chat): "we'll make the mascot the main character's pet". He tapped
  "B: upright third eye" on the art card (`docs/art/fox-pet/fox_pet_B_approved.png`).
- Built: `scripts/fox_pet.gd` in the Pews and the lair (added by `hunt_arena.gd`), numbers in
  `data/fox.json`, 20 TUNE sliders (`fox_*` in `lair_tuning.gd`).
- Judgment calls (Duff can change any):
  - Demon Sight = the fox's third eye: the eye flares while SIGHT is on. Story glue, no new button.
  - It never fights and can't be hurt (not a target); it hangs back 4.5 m in a fight so it never
    blocks a swing or the camera.
  - One yip a hunt at an unaware enemy nearby: a small help, not a radar.
  - Lair greet at the door, and the MASCOT.md idea of corruption: at looks 1/2/3 it follows at
    1.2/1.8/2.8 m (warier as Cain turns).
  - Model: free CC0 Khronos fox, recoloured (no Meshy credits spent). It has no sit/sleep clips, so
    it idles with its look-around clip; a custom model is a later Meshy card if Duff wants one.
  - B's two blood-red eyes aren't on the model yet (the texture's eyes are dark); the third eye is.
  - Name: **Vig** (Duff tapped it, Nov 26: the interest on a debt; it ties into the Casino).

## 2026-11-26: free-flow combat + predator stealth (Claude)
Duff, Nov 26 10:00 AM CT: "The fighting isn't very fluid, and most breaks as you go, its too hard to
just tilt the controller, lets get the fight style decided, combat should feel like [a named free-flow brawler] for both stealth options and brawler". Claude wrote an original spec (no names copied) and
Duff tapped **"Buttons + swipe specials"**. Built in one PR; numbers in `data/moves.json` "freeflow".
- **Lunge** (`arena._start`, `Character3D.dash_*`): a strike picks the enemy the stick points at
  (within 70°), else the nearest, up to 6 m; out of reach the hero dashes at 14 m/s and swings on
  arrival. Combo gap 1.2 -> 2.0 s, string gap 0.8 -> 1.2 s, input buffer 0.3 -> 0.45 s.
- **COUNTER** button: any enemy showing its warning (dummy "!", minion wind-up, Vesper's powers)
  within 4.5 m. Cancels the attack, lunges, hits for 14, 0.45 s i-frames. Countering Vesper's prayer
  counts as breaking the heal. A press with nothing to counter locks the button 0.6 s (no mashing).
  The button turns orange and reads "> COUNTER <" when it would work (colour + shape).
- **DODGE** button: roll along the stick, or away from the attacker with no stick. Judgment call: a
  roll, not a vault over the enemy (no vault clip on the shared skeleton yet).
- **Double-tap** on the pad is now a second strike, not a roll.
- **TAKEDOWN / FINISHER** on the context button at 5 / 8 hits; both spend the combo. A takedown drops
  a minion outright; Vesper and Furfur take 40 instead (a takedown can't skip a boss).
- **Pipe** durability 4 -> 8 (BUILD_SPEC said 3-5; raised so a weapon lasts most of a fight). The
  autoplay weapon check sets the TUNE slider to 4 so it still breaks inside one dummy's HP.
- **Stealth**: SNEAK toggle button (the tilt is gone; `sneak_stick_max` slider swapped for
  `minion_sneak_aggro_scale`); the fight starting stands you up. Sneaking, a minion notices you at
  3.2 x 0.35 m; SILENT KILL drops an unaware one within 1.8 m, nobody else turns. Judgment call: from
  any side, not only behind, because idle minions don't patrol or turn yet.
- **Demon Sight** toggle: markers drawn over walls (? unaware info-blue, ! hunting orange, !! red),
  a ring at the feet, a light red screen tint. Free, any time.
- **First hunt** prompts: TAP SNEAK TO CROUCH, TAP COUNTER ON ! (waits for the first warning), TAP
  DODGE TO EVADE replace the tilt and double-tap ones (new ids, so returning players see them).
- Keys/pad (fresh-eyes): COUNTER = U / LB, SNEAK = the CROUCH action (C / Y), DEMON SIGHT = V /
  left-stick click; DODGE = K / B now rolls like the button. An unbreakable prayer
  (`hands_interrupt` 0) can't be countered either.
- For Duff to judge in play: COUNTER cancels every Vesper power within 4.5 m with no cooldown after
  a success; if it makes him too easy, raise `counter_whiff_lock` or shrink `counter_range`.

## 2026-11-26: the 8.5 pass, first-timer fixes before M5 (Claude)
Duff set a new bar (Nov 26): before building more, plan what it takes for a blind first-time player
to score the game 8.5, OK it once, build it in one pass. A blind first-timer played the browser
build for ~30 min and scored it **4.5/10** (no controls, no goal, a camera that dove into the hero,
an ambush at spawn, an unreadable heal, template intro cards, a dark lair). Duff tapped "Build all 8".
1. **Guided first hunt** (`first_hunt.gd`): Coach prompts one at a time, gone once done: DRAG TO
   MOVE, TILT LIGHTLY TO SNEAK, then (once someone's in reach) TAP TO ATTACK, HOLD FOR HEAVY,
   DOUBLE-TAP TO DODGE, SWIPE FOR SPECIAL. Saved in coach.cfg, so a second hunt shows none. The pad
   shows a fist, ATTACK and "TAP · HOLD · 2× TAP · SWIPE"; the stick side shows MOVE.
   Minions stand still until you come within `minions.aggro_radius` (3.2 m), hit them, or Vesper's
   fight starts (base foe AI; the lair raid and Furfur have no aggro_radius, so they're unchanged).
2. **Camera** (`camera_rig.gd`): a wall now tilts the camera up (to `max_pitch` 82) instead of
   pulling it in front of the wall; last resort still never comes within `min_distance` (4 m). It
   looks at the smoothed point it follows, so it never turns.
3. **Fair first boss**: billboard HP bars over minions and Vesper; Laying of Hands shows a green
   "+ HEALING" for 1.4 s (was 0.6 s and a red "!"), a "+18" pops when it lands, and **one hit breaks
   it** (`laying_of_hands.interrupt`, slider). Soft aim: in the fight a swing turns to the nearest
   enemy (Vesper or a minion); `arena.auto_face` 3.0 -> 3.6.
4. **Cold open** (`intro.gd`): four cards (born dying / Mom's deal with Samael Price / you collect
   for him / first name: BROTHER VESPER). The HUD in the Pews reads "GOAL: HUNT VESPER  STUDY n%".
   Writing is placeholder until Duff signs it off.
5. **Lair**: brighter ambient and sun, a lit ring at every station, bigger labels, a bobbing NEXT
   HUNT over the map room when nothing's pending, a one-time MAP ROOM: NEXT HUNT prompt. The context
   button moved from over the middle of the pad to the top of the pad half (it ate attack taps).
6. **Explainers** (`explainer.gd`): the first time $, HEAT, PARTS, CORR, STUDY or weapon wear
   changes, one line explains it, once ever (explain.cfg).
7. **Title**: Brother Vesper key art (docs/art/explore-20261120/vesper-ink-0.png, green keyed out,
   `assets/art/title_vesper.png`), a tagline, the menu anchored to the bottom; local builds say
   "v0.1", not "dev".
8. **Captions**: newest wins; a waiting line cuts in after 0.45 s; cleared on death and GAME OVER.
Also: the fresh-eyes nits from M4 (pipefail on the web export, token via env).
Tests 71/71 (6 new), autoplay adds SAFE START, GUIDED HUNT, HP BAR, PAD CLEAR, HEAL TELL, COLD OPEN,
TITLE ART, EXPLAINER and LAIR READ. Next: a second blind first-timer review, scored against 8.5.

## 2026-11-26: Milestone 4, Furfur Kemp (Claude); hero name Cain Vantre
Duff tapped **Cain Vantre** for the hero (Nov 26). "Cain Mercer" was dropped because it echoes Alex
Mercer of Prototype, a hero whose powers also come from eating enemies. It is in BUILD_SPEC, DESIGN,
QUEUE and the contract sheet ("Bearer: Cain Vantre"). Then Duff said "Go" on M4.

What M4 does (`furfur_rules.gd`, data `furfur.json` + `voices/furfur.json`, sliders in `lair_tuning.gd`):
1. **Lost hunt**: GAME OVER in the Pews now offers **LIMP HOME** (first button). It writes a lair
   arrival at half HP (`limp_hp_fraction`); a night passes like any arrival.
2. **Home invasion**: on that arrival Furfur follows you in (profile `furfur` = "invading"). An intro
   sheet, FIGHT (Back also means FIGHT, like the raid). He's one foe on the shared foe AI: 140 HP,
   12 damage. **You can't lose**: drop and you're back up at 60% HP while he heals 15% ("win ugly").
   Beat him, CHAIN HIM (Back also chains): +5 corruption, he's in the cage by the door for good.
   Quitting mid-fight restarts the fight on CONTINUE.
3. **Cage + talk menu** (station "FURFUR'S CAGE", only once he's caged): TALK = one lore leak a night
   (6, in order: Price & Partners, the buyout, whose debt your kills pay, Mom walked in, the
   unkillable hint). GIVE A MERCY ($10 each: a blanket, water, loosen the chain, a candle) = he reads
   the next hidden clause of Price's contract. READ YOUR CONTRACT shows open clauses plus the ones
   he's read (also from the cold room). He mocks you whenever you come home (worse after a loss).
4. **VENT**: only with a real loss unvented (`failures_unvented`, +1 per death in a hunt). Each VENT
   spends one loss, adds +5 corruption, and adds the next hit to the end of the light string:
   L, L, L, ELBOW, HEADBUTT, HAMMER FIST (3 max, reusing the hook/heavy/launcher clips). Cain
   actually hits him in the cage when you vent.

Judgment calls for Duff (say the word and any of these change):
- **When he comes**: after the first lost hunt, or on the 3rd arrival home if you never lose
  (`after_hunts`), so nobody misses him. The spec only names the lost-hunt path.
- **Raid vs Furfur**: if heat also calls a raid that night, Furfur comes first and the raid follows
  once he's chained.
- **Can't-lose fight**: dropping is never GAME OVER in his fight (DESIGN "you win ugly").
- **VENT costs corruption** (+5), per BUILD_SPEC Corruption ("rises with venting on Furfur").
- **All writing is placeholder**: his lines, the 6 lore leaks and the 4 hidden clauses. Placeholders
  hint at locked story (Price's betrayal, Mom); rewrite freely.
- Furfur's model is the shared skeleton with his own colour, like the raiders; real art waits on
  his character design.

**Browser build (same PR)**: Duff asked for the iPhone link the other games have. New "Web" export
preset (threads off, so GitHub Pages needs no special headers) and a CI `web` job; on main it
publishes https://duffpowell-commits.github.io/hunter/. Checked in Chromium at iPhone 13 size,
upright and sideways (WebGL 2, Compatibility renderer, no errors): sideways plays with a wide view
and smaller text. Autoplay timeout 480 -> 600 s for the Furfur checks.

Tests: 65 (3 new, each seen failing by mutating the code). Autoplay: new FURFUR PASS lines with
God mode off (lost hunt, limp home, invasion, win ugly, beaten, chain, talk, mercy, contract, vent,
the longer string from real pad taps, cage on CONTINUE).

## 2026-11-25: Godot 4.7.x only, enforced in CI
Duff, Nov 25: "Lets only build on 4.7." Hunter was already on 4.7.2. `build.yml` now fails if
`godot --version` isn't 4.7.x or `config/features` isn't "4.7", and downloads retry
(`curl -fsSL --retry 5`). Stale 4.6.3 lines in AGENTS.md, QUEUE.md and BUILD_SPEC.md now say 4.7.x
only. Same change as godot-game-starter's.

## 2026-11-24: Milestone 3, the lair; profile save; M2 review carry-overs (Claude)

What, in the order Duff asked for:
1. **Profile save** (`scripts/profile.gd`, autoload `Profile`, `user://profile.json`): cash, heat, parts,
   corruption, inventory, trophies + wall slots, voices + equipped + BRUTAL levels, upgrades, traps,
   nights/raids, `failures_unvented` (for M4's VENT). NEW GAME and GAME OVER clear only the run save.
   **Save.VERSION 4**: the run save gains `where` ("pews"/"lair"); a v3 run's rewards are lifted out of
   its "pews" blob and handed to the profile once (Save.read rewrites the run without them). The HUD
   shows `$ HEAT PARTS CORR` plus the status line on a full-width row.
2. **M2 review carry-overs, all done**: ROUND/chime/"Round 1, 0 knockouts" gone outside training;
   SKIP LEVEL downs Vesper; the four dummy sliders hidden in the Pews (`tune_spec()`); Flock damage
   sits on the shadows and its knockback is a slider (default 0); AMBUSH needs `ambush_range` (3 m);
   Vesper turns, walks in between powers, phase 2 powers 25% faster, checkpoint at the phase break;
   minions (and Vesper) steer round props; BRUTAL has an autoplay PASS; the stalk check now fills study
   by real sneaking; the M1 dodge check no longer sets `_last_light_landed` or counts i-frames as a
   roll; context button 260 wide; mid-hunt CONTINUE keeps the hero's (and Vesper's) spot.
   Eating a boss now adds +10 corruption (BUILD_SPEC; it was missing). Bodies (+3) and searching (+2)
   add heat.
3. **The lair** (`lair_arena.gd`, `lair_rules.gd`, `lair_sheets.gd`, data `lair/recipes/trophies/realms.json`,
   `voices/vesper.json`): one room scrolling vertically. RETURN HOME lands at the portal; a night passes
   (heat -10). Trophy wall (3 rows x 2: offence +15% special damage, defence +15 HP, utility heat -5/night
   for Vesper's collar), workshop (grip upgrade, glass trap, wax poultice; HEAL button in fights), cold room
   (stores, 24-slot bag), voice shrine (slot 1 = UP swipe, slot 2 = DOWN; Vesper's SERMON, +6 per BRUTAL
   level), map room (The Pews open, the rest locked). Heat 70+ on return = LAIR RAID: 2 waves of 2
   raiders, set traps fire on their own, losing costs 30% of parts and never the save. Corruption picks
   HOME / STAINED / HELLMOUTH looks and tints the hero, with horns. Voice lines (fight, low HP, 5-hit combo,
   kill, lair visit) show in a dialogue box at the top (3 s or tap). `hunt_arena.gd` is the shared base
   (foes, steering, perks, voices). Every number has a slider (`lair_tuning.gd`, `pews_tuning.gd`).

Tests: 61 (10 new), each seen failing by stashing or mutating the code. Autoplay: 120 PASS lines, new
ones with God mode off (raid, BRUTAL, profile, corruption). Autoplay timeout 300 -> 480 s (it runs ~4 min).

Judgment calls for Duff:
- The lair is a 3D room you walk through (stations along the aisle), not a 2D menu.
- All lair rooms are open from the start except Furfur's cage (M4). Re-hunting Vesper is allowed after
  he's eaten: cash and parts farm, trophies and voices don't duplicate, every run's plate adds heat.
- A night passes only on RETURN HOME (no bed to farm heat away). Winning a raid drops heat 25.
- Voice lines and Vesper's portrait (a mauve disc with an initial) are placeholders.
- BRUTAL on a re-hunt adds another voice level each time, uncapped. Cap it or keep it? (fresh-eyes note)
- Fresh-eyes on PR #23 (CHANGES REQUESTED, fixed in the second commit): Back on the raid warning now
  starts the raid and the map room is shut while one is pending; HEAL, losing a raid and Back-on-raid
  got autoplay PASS lines; HEAL moved to the bottom corner (the voice box ate its tap); a v3 save's
  looted props stay looted.
- Quitting (or a killed app) mid-raid restarts the raid from wave 1 on CONTINUE; spent traps stay spent.
  Should a reload count as a lost raid instead? (second fresh-eyes note) **Settled Nov 24 (Duff: "port
  the wave fix"):** CONTINUE now resumes the raid at the wave you left (that wave comes in fresh; beaten
  waves stay beaten, spent traps stay spent), with no warning sheet. `lair_arena.gd` save_state/
  restore_state + `start_raid(from_wave)`; test `test_raid_resumes_at_its_wave` (seen failing on main),
  autoplay `RAID RESUME PASS`.
- Fresh-eyes on PR #21: CHANGES REQUESTED (the update sheet can now pop mid-fight). Not merged.

## 2026-11-23: In-app updates recheck while the game stays open (PR #21, Claude fresh-eyes fixes)

What: the updater polls version.json every 30 s (gate: 120 s since the last check) while the app is open.
The offer never opens in the Game scene (pause screen included: back there resumes play under it),
and a reply that lands there is dropped. LATER or back holds that build until the app restarts.
Why: fresh-eyes review found the first version could cover a Vesper fight with an input-blocking sheet
and re-offered the same build every 2-4 minutes after LATER.
Nov 24: a reply landing while NEW GAME loads the Pews also counts as play, and a sheet already up
when the Game scene enters is withdrawn (not counted as LATER).

## 2026-11-23 — Game title

Duff chose **The Devil You Owe**. The title refers to the soul contract behind the hunts.
Duff confirmed it in the project chat on Nov 23 ("hunter is The Devil You Owe"); merged via PR #22.
The hero still has no name.

## 2026-11-23: Milestone 2 merged through PR #20; fresh-eyes fixes (Claude)

What: The Pews and Vesper (Grok PR #15, ChatGPT PRs #16-#18, Codex integration PR #20) went through a
fresh-context review on f37c8c4. Verdict: CHANGES REQUESTED, three house-rule blockers, no crash or
save-loss bug. Fixed in one push:
- Numbers out of `pews_arena.gd`: sermon radius; flock radius, duration and tick times; minion chase
  band, speed, attack and hit ranges, first attack delay; interact radius; pre-fight target range;
  Vesper's first cooldown and telegraph floor now live in `data/pews.json` with TUNE sliders
  (`pews_tuning.gd`). Spawn points, loot points and the boss move order are data too (no sliders:
  they are layout, not feel). Why: "every gameplay number gets a TUNE slider"; Duff tunes on his phone.
- Autoplay: six new PASS lines with God mode off (SPOTTED, SERMON, FLOCK, HANDS, CHOIR BUFF, GAMEOVER).
  Why: the boss fight ran in God mode with Vesper's cooldown parked, so his powers were never run.
- Renders refreshed from the real NEW GAME flow; the unused `scenes/pews_arena.tscn` deleted.
- Also fixed (cheap, from the notes): Vesper's tint never applied; dead minions came back on CONTINUE
  (`dead_foes` in the pews save, optional key, `Save.VERSION` stays 3); Zealot spawned inside a pew.
- Two new rule tests (51 total), both seen failing against the old files.

Judgment calls for Duff:
- PRs #15, #16 and #17 are superseded by #20 and should be closed, not merged.
- PR #22 (working title "The Devil You Owe") was left out of M2: it is his naming call. Duff confirmed it later the same day (entry above).
- Vesper is now mauve (8b718f, the colour already in the code) instead of the dummy's orange. Still a
  placeholder mannequin until the character designs are approved.
- The rest of the review's notes are in tasks/todo.md "From the M2 review". The big one: rewards only
  live in the run save, so M3 has to start with a profile-level save.

## 2026-11-23 — Studio publisher

Startup shows the approved weathered 3 Eyed Fox Studios logo from the studio Drive folder
during the existing boot. The player can skip the card with the button, Enter, Escape, or
Android Back. Settings → Credits names the publisher.

Newest first. Dates are America/Chicago. Each entry: what changed, why, where the idea came from,
what review found, and what is still open. Add an entry whenever a session changes how agents
work here or settles a design question. AGENTS.md lists this file in its reading order.
Game-design decisions themselves live in docs/DESIGN.md; this file is the "why" and the history.

## 2026-11-21: Milestone 1 review fixes (fresh-eyes CHANGES REQUESTED on 95847e0)
Grok, same branch, no force-push. Every item below has a rule test that I saw fail by breaking the
code on purpose before it passed.

**Blockers**
1. Pad sliders: `game.gd` copies hold_time, swipe_min and double_tap into the pad every frame.
   Before, it copied them once at build time, so dragging the slider did nothing
   (`test_keyboard_reaches_every_special`, "pad sliders act live").
2. Missing TUNE sliders: arena.TUNE now also has dodge_iframes, dodge_cooldown, double_tap,
   string_gap, cancel_bonus, damage_scale (x every move's damage), dummy_max_hp, pipe_durability
   and break_mult. `arena.push_tune()` pushes them into combat every frame (`test_arena_tune_live`).
3. Death escaped through the save. `_on_hero_died` now sets `dying` and clears the save at once.
   `checkpoint()` never writes while the hero is dying, dead, at 0 HP or over. A loaded save with
   hp <= 0 starts a new run. Test: `test_death_cannot_escape_through_save` dies, then runs PAUSE, then QUIT
   (`save_for_quit`), and no save survives. It then plants a 0 HP save and gets a fresh run.
4. Keyboard and pad reach every special: there are new Controls actions HEAVY (I / RB) and SPECIAL (O / RT).
   SPECIAL uses the stick direction through the same `Combat.swipe_dir` as a swipe, so SPIN (away) and
   SWEEP (down) work too. The legend lists HEAVY and SPECIAL (`test_keyboard_reaches_every_special`).

**Non-blocking, also fixed**
- Hit timing: every move has `hit_at` and `recover` in data/moves.json, in seconds of hero time
  (hit-stop pauses them). Contact lands at hit_at, not on the first frame. A new input waits until
  the swing has recovered. One input is buffered, newest wins, if pressed within `arena.input_buffer`
  (0.3 s) of recovery. Earlier presses are dropped, so mashing can't restart swings. A special may still
  cancel a swing that has landed (`test_hit_timing_and_buffer`).
- A special out of a roll gives up the roll's i-frames. A special during a stagger (knockback,
  hit_chest, hit_head) is queued until the stagger ends instead of aborting it (`test_special_rules_in_arena`).
- combat.gd: `special()` only looks. `commit()` spends the cooldown when the move really starts, so a
  refused move costs nothing. The +25 % goes to the first special after each landed light/heavy only
  (`test_special_cancel`).
- Double-tap (judgment call, for Duff): a double-tap is a dodge, unless the tap before it was a light
  that connected. Then it's another light. Why: mashing light in a fight used to alternate light, dodge,
  light, dodge, which threw the hero out of range. A double-tap on empty air (or after a whiff) is still the
  dodge the spec asks for. The window is 0.2 s and is a TUNE slider (`test_double_tap_resolves`).
- Numbers moved to data: pickup radius, auto-face distance, KO knockback, input buffer
  (moves.json `arena`), and the dummy's approach margin and hit power on the hero (enemies.json).
- Autoplay: SPECIAL PASS now requires the cancel and exactly +25 % damage. DODGE PASS uses the dummy's own
  telegraphed swing (hero 1.62 m away: out of jab reach, inside the dummy's) instead of calling `_swing()`.

**Left alone on purpose**
- Judgment call 4 (up/down when the dummy is straight up the screen) stays as it is. The reviewer
  flagged it as Duff's call, and it's in tasks/todo.md.

## 2026-11-21: Milestone 1 built: the 3D test arena (movement and combat feel)
Built by Grok on branch `grok/milestone-1-arena`, on top of PR #13 (M0). docs/BUILD_SPEC.md M1.

**What changed**
- NEW GAME now opens the arena. `scripts/game.gd`'s PLAY section is Hunter: `scripts/arena.gd`
  (the 3D arena) plus `virtual_stick.gd` (left thumb) and `swipe_pad.gd` (right thumb). Pause,
  focus-out save, back button, game over and left-handed mirroring are the starter's.
- Rules live in `scripts/combat.gd` (no nodes, so tests call it directly). Numbers live in
  `data/moves.json`, `data/enemies.json` and `data/weapons.json`, loaded by `scripts/game_data.gd`.
  `export_presets.cfg` now ships `data/*.json` (`test_data_files_ship`).
- `Character3D` got `extra_actions` so a game can add one-shot clips (heavy, specials, pipe swings)
  from the CC0 UAL library without editing ACTIONS. Every clip comes from the library; there's
  no hand-made motion.
- `Save.VERSION` 2: {level = round, score = knockouts, hp}. v1 saves migrate (lives dropped,
  HP full). See `test_save_migrates_v1`.
- 10 new rule tests and 13 new autoplay PASS lines (ARENA CAMERA, STICK, LIGHT STRING, COMBO,
  HITSTOP, SHAKE, HEAVY, SPECIAL, DODGE, PICKUP, WEAPON BREAK, KO, ENEMY). I saw every new test
  fail on purpose before it passed. The arena screenshots are in `docs/renders/flow_arena*.png`.
- Autoplay `CAMERA SMOOTH` now measures over at least 0.1 s of real time instead of per frame. Why: it
  flaked once in three runs on a slow box (one hitch frame read as 15 m/s). A real camera cut still
  fails it: I faked a 4 m cut and it read 34 m/s, FAIL.

**Grok's judgment calls, for Duff to review** (the spec didn't say; each is easy to change)
1. The training dummy fights back. It telegraphs for 0.6 s (red "!" plus a caption), then swings for
   10 damage within 1.7 m, every 2.5 s. Why: dodge i-frames and GAME OVER need something to dodge
   and something that can kill you. Its numbers are in data/enemies.json and TUNE.
2. A round is one knockout. Each KO is a checkpoint (autosave), and HP carries over. Why: the
   starter's checkpoint/CONTINUE flow needs a "level"; M1 has no realms yet.
3. Placeholder specials for the four swipes, until voices own the slots (M2):
   - toward = LUNGE 20
   - away = SPIN 15, hits all round
   - up = LAUNCHER 25
   - down = SWEEP 18 (a slide)
   - cooldowns of 1.2 to 1.5 s
   They're in data/moves.json.
4. Swipe directions: toward/away win when the swipe is within 45 degrees of the dummy's direction
   on screen. Otherwise it's up or down. When the dummy is straight up the screen, "up" means toward.
5. The combo counter shows at 2+ hits. It resets after 1.2 s without a hit, or when you get hit.
   The spec gives no gap.
6. Weapon durability is spent by every hit, specials included. After the pipe breaks, a new one
   appears at its spawn so the test arena can be replayed.
7. Attacks snap the hero to face the dummy when it's within 3 m (touch players can't aim a swing).
8. Keyboard/gamepad: ATTACK = light, HEAVY (I / RB) = heavy, SPECIAL (O / RT) + stick direction =
   the special, read like a swipe (no direction = toward), DODGE = dodge. Changed in the review fixes
   below. The first version reached only LUNGE and LAUNCHER.
9. Look: dark charcoal floor with ink crack lines and dried-blood splats (#6E1212, darker than
   the palette's #B01818 so characters read first). The hero is still the yellow UAL mannequin with
   the orange rim. A black-hoodie model is later work (BUILD_SPEC: never block on models).

**Not in M1 (later milestones or follow-ups)**
- One-time gesture hints ("Swipe toward him: special") and the pause-menu gesture card (BUILD_SPEC
  pipeline rules).
- Voices, stalking, scavenging and realms (M2+).
- The starter's 3D CHARACTER TEST stays in the dev menu, with all its checks.
- Multi-touch: the stick and pad each follow their own finger. That logic is written but has not
  been tried on a phone yet.
- `Character3D.extra_actions` should be copied back to godot-game-starter (it's the master).

## 2026-11-21: Hunter greenlit; Godot 4.6.3; Milestone 0 built (copy of godot-game-starter)
**Decisions (Duff, Nov 21)**
- Hunter is greenlit for building. Duff: "lets move forward to building a small sample of hunter".
  docs/PITCH.md now says so. This settles the open question about PITCH.md vs QUEUE.md and CLAUDE.md.
- Engine: Godot 4.6.3-stable, not 4.5-stable. How it was chosen: Duff asked which version better
  fits what he wants ("Which will provide the capabilities i want better"). Grok recommended 4.6.3:
  it's newer, it matches godot-game-starter and its CI (`GODOT_VERSION`), and it matches the latest
  Godot Android editor he edits on. Duff then confirmed it outright on 2026-11-21: "Yes, lock in
  4.6.3". docs/BUILD_SPEC.md and QUEUE.md are updated.
  Why this wording (fresh-eyes note on 34850aa): the first version of this entry blurred "Duff
  asked" and "Duff picked". QUEUE.md's rule is that only Duff settles open questions, so the
  record shows he confirmed it.

**What changed (Milestone 0)**
- Copied all of godot-game-starter except `.git`, from the head of starter PR #11 (4da9d15), so the
  copy has the same pre-push hook and AGENTS.md layout as this repo's PR #11. This branch starts
  from hunter PR #11's head (8d59ffa) because neither #11 had merged yet.
- Hunter's own files won where names clashed: AGENTS.md, CLAUDE.md, QUEUE.md, docs/DECISIONS.md,
  docs/PITCH.md, docs/style-guide.md. Also kept: tasks/lessons.md and tasks/todo.md, with the
  starter's lessons appended. Why: those hold Hunter's history (Forge and art lessons), and
  overwriting them would have lost it.
- Taken from the starter on purpose: `.claude/hooks/guard.cfg` (turns on the test gate);
  `standards/03` and `standards/12` (the starter is the master, and Hunter's copies were behind:
  TUNE sliders, hooks and fresh-eyes text); docs/FRESH_EYES.md (its house-rule list is about code);
  `.gitignore` (Godot build files).
- AGENTS.md: merged the starter's Commands, standing rules and code layout. CLAUDE.md, QUEUE.md,
  README.md and tasks/todo.md now say M0 is done and M1 is next.
- project.godot: `config/name="Hunter"`, base canvas 720x1280 (it was 540x960), with `canvas_items`
  stretch, `expand` aspect, the Compatibility renderer and `config/features` 4.6.
  - `stretch/scale` 1.3333 was added. **This is Grok's choice, waiting on Duff's review, not a hard
    rule he set.** It means the UI still lays out on about 540x960 logical units: the 720x1280
    base gives the UI no extra density, only 3D benefits. Why: the starter's UI and its touch rule (72 units >= 48 dp) were
    tuned for a 540-wide canvas. Without the scale every screen and button would shrink to 75% on
    the phone and drop under 48 dp.
  - 3D still renders at full window resolution. To make the UI denser later, lower the scale and
    re-check `test_touch_targets`.
- The title shows "HUNTER" (`title.gd` uppercases `config/name`). `config.gd` FALLBACK_REPO is
  duffpowell-commits/hunter. `export_presets.cfg` package is com.duffpowell.hunter (CI stamps it
  from the repo name anyway). `tools/autoplay.sh` records at 720x1280.
- New checks: rule test `test_hunter_project_settings` (watched it fail with the starter's
  settings, then pass), and the autoplay line `HUNTER PASS` (the title shows HUNTER on a
  720x1280 canvas).

- docs/renders/ is committed: the 720x1280 autoplay screenshots (`flow_*.png`), the same way the
  starter commits its own. Why (fresh-eyes note on 34850aa): standards/00-core.md says visual work
  needs screenshots in `docs/renders/` ("Show, don't describe", "Done means"). The first push had
  dropped the starter's 540x960 shots and called renders "not committed" in AGENTS.md, which
  contradicted that standard. The clip `gameplay.mp4` stays ignored (CI posts it to the dev release).
- Signing: Duff added the `KEYSTONE_PASS` Actions secret to this repo on 2026-11-21, so CI APKs are
  signed with the shared keystone (docs/SIGNING.md) and update in place.

**Verified locally (Godot 4.6.3 headless):** SCRIPTS OK, ALL PASS (22), TESTS PASS, AUTOPLAY PASS
with every starter line plus HUNTER PASS, PUSH GUARD PASS, and an Android debug APK export (see
the PR for details). One flaky `CAMERA SMOOTH` failure on a slow sandbox (tasks/lessons.md).

**Still open**
- Duff: confirm or drop `stretch/scale` 1.3333 (above). Until he does it's a Grok default.
- Merge hunter #11 (and starter #11) before this PR. This PR is built on #11.

## 2026-11-21: Pre-push hook for every agent; AGENTS.md is the one rulebook; art-lock docs fixed (PR #11)
Approved by Duff on Nov 21 ("Build the pre-push hook", "Build the shared rulebook and fix the docs").
Same hook and rulebook change as godot-game-starter PR #11 (that repo's docs/DECISIONS.md has the same entry).

**What changed**
- `.githooks/pre-push` runs `.claude/hooks/guard.py --pre-push` (guard.py is the same file as the
  starter's). It blocks force pushes (any push that rewrites a remote branch), pushes to or deleting
  main/master, and secret or plain key files in the pushed commits. The test gate stays off while
  `guard.cfg` `test_cmd` is empty (no code yet). Setup per clone: `git config core.hooksPath .githooks`.
  `tools/test_push_guard.sh` tests it against a local bare remote (14 checks, `PUSH GUARD PASS`).
- AGENTS.md now holds the commands, reading order, Milestone 0 note, house rules, guards and layout.
  CLAUDE.md starts with `@AGENTS.md` and keeps only where things stand plus Claude-only notes.
- docs/DESIGN.md and docs/ART_LOG.md now show the art style as locked: ink and blood on real-time 3D.
- docs/BUILD_SPEC.md Milestone 0: AGENTS.md and docs/DECISIONS.md are on the list of files this repo
  keeps when copying the starter. Take the starter's guard.cfg on purpose to turn on the test gate.
- QUEUE.md: OPEN QUESTIONS section for the two things Duff hasn't decided (below).
- Short "Why" notes were added in every changed file (Duff: "write why in all files for better memory").

**Why**
- Claude Code hooks only fire inside Claude Code. Grok and other agents could push to main or
  force-push without anything stopping them. A Git hook binds every agent. `--no-verify` still
  skips it, so CI and the fresh-eyes gate stay the backstop.
- Claude Code skips AGENTS.md when a CLAUDE.md exists unless CLAUDE.md imports it with `@AGENTS.md`.
  Rules were split between files only some agents read. Now there's one source.
- Art: Duff locked ink and blood on 3D on Nov 20 (docs/style-guide.md; he called the 3D ink test
  "Excellent"). style-guide.md, QUEUE.md, CLAUDE.md and BUILD_SPEC.md already said so, but DESIGN.md
  still listed "Art style lock" as open and ART_LOG.md said no style was picked. Only the stale notes changed.

**Research behind it** (Grok, Nov 21: X, Reddit, dev blogs on AI coding setups)
- Rules that keep getting broken become hooks, not prose (r/ClaudeCode, "corrected twice = a hook").
- AGENTS.md as the shared file, CLAUDE.md importing it:
  https://codexguild.com/blog/claude-md-agents-md-best-practices and Claude Code memory docs
  https://code.claude.com/docs/en/memory (the `@path` import syntax).
- Keep always-loaded files short (under about 200 lines) and point to topic files instead of copying them.
- Skipped: live Godot-editor connectors for AIs. They need a desktop editor, and Duff is phone-only.
- Later, once Hunter has code: a parse check after every script edit, and screenshot comparison in CI.

**Review findings** (fresh-eyes on 49e239a: changes requested)
- Blocking, fixed: BUILD_SPEC's Milestone 0 step kept only CLAUDE.md, QUEUE.md, PITCH.md and
  style-guide.md when copying the starter. Hunter's rules now live in AGENTS.md, so copying the
  starter over it would have lost them. AGENTS.md is now on the keep list (plus DECISIONS.md).
- Non-blocking: merge godot-game-starter #11 first, because BUILD_SPEC now points to the starter's
  AGENTS.md sections. In Claude Code's mode `--force-with-lease` still gets through. AGENTS.md now
  says so, and the Git hook blocks it. Delete-only code pushes skip the test gate (moot while
  `test_cmd` is empty), and the hook lets pushes through if guard.py is missing (on purpose).

**Still open (Duff decides; also in QUEUE.md; don't change until he says)**
- Godot version: docs/BUILD_SPEC.md says 4.5-stable, while standards/00-core.md and the starter use 4.6.3.
- Is Hunter greenlit and the active game? docs/PITCH.md says "Not greenlit for building; Lethemoor
  is the active game", but QUEUE.md and CLAUDE.md say Duff greenlit coding on Nov 20 for Nov 21.

## 2026-11-24: Godot 4.7.2 for every game

- Duff: "Lets go 4.7 for all of our games." 4.7.2 is the latest stable; 4.7 adds a stable Godot Android Build Environment (GABE) for exporting from the phone, HDR output and AreaLight3D. CI `GODOT_VERSION`, `config/features` and the engine lines in AGENTS.md / standards moved from 4.6.3 to 4.7.2. Older entries below keep their original version numbers as history.

## 2026-12-15: Godot 4.8 for every game

- Duff set Godot 4.8 stable as the standard for every game. PR #45 migrated Hunter and its CI to 4.8. PR #46 updates the current documentation and preserves the earlier engine decisions.
