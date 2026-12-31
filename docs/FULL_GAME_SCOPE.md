# The Devil You Owe: full-game scope contract

Status: **APPROVED by Duff on 2026-12-16** ("I approve", in the build session, with every default in
section 4). Building started the same day with M6; progress is in `docs/HANDOFF.md`. Written by Claude on 2026-12-16 from main at
`17c9ca2`. Where this file and a locked repo decision disagree, the locked decision wins.
Wording updated on 2026-12-30 to Duff's picks of Dec 21, 23 and 30 and to the game on main (`53e1d63`):
the art line in section 2, items 1, 6 and 7 in section 4, and in section 5 the art line, M8 and M12. The four
endings, and Mom's part in the hidden one, are his picks of Dec 30. Nothing else changed.

## 1. The game in one paragraph
A top-down 3D action RPG for Android phones (widescreen since Dec 22 2026, touch) with a browser build. You are Cain
Vantre, half demon because of a deal made at your birth. You hunt demons the way a serial killer
hunts people: stalk the target, kill it, scavenge the scene, take the power home. Fighting uses
Street Fighter-style combos (taps, holds and swipes, never quarter-circles) and only in combat.
Outside combat the game is simple: scavenge, craft, and build a lair that shows what you are
turning into. Every boss you eat becomes a voice in your head and a moveset. Six realms lead to the
lawyer who owns your soul.

## 2. Locked (not changed by this work)
- Mom made the deal to save you when you were dying at birth.
- The lawyer is Samael Price of Price & Partners. "There's always a price to pay." / "Price is always paid."
- The caged immortal demon is Furfur Kemp.
- Bosses and voices: Vesper, Gus, Rook, Ines, Hollis.
- Realms and order: Pews -> Casino -> Quarry and Ballroom (either order) -> Nursery -> Price & Partners.
- Art: hand-painted, on real-time 3D, with big solid black shadows, per `docs/style-guide.md`
  (Duff, Dec 21; it replaces ink and blood). No outlines (Claude's reading: he picked none of the
  outline options). Motion comes from the shared animation library, never from code.
- CUT and staying cut: the combo meter feeding corruption.
- Also already locked in the repo, so not reopened here: the hero's **name is Cain Vantre** (Duff,
  Nov 26), the title, the fox pet Vig, Godot 4.8, GDScript only, Compatibility renderer, one keystone.

## 3. Today's state (checked Dec 16 on Godot 4.8)
Ran on main: `tools/test.sh` -> `ALL PASS (91)`, `TESTS PASS`. `tools/autoplay.sh` -> `AUTOPLAY PASS`
(180 PASS lines, no FAIL, no SCRIPT ERROR). The last 12 CI builds on main are green.

**Built and playable (further than the brief expected):** Milestones 0-5. Title, cold open, guided
first hunt, The Pews and Vesper, the lair (trophy wall, workshop, cold room, voice shrine, map room,
heat, lair raid, three corruption looks), Furfur Kemp (lost hunt, invasion, cage, talk, VENT),
free-flow combat and stealth, Vig, The Cellar Casino and Gus (slots, vault grudge quest, three voice
moves). The engine is already 4.8 (PR #45), so no migration commit is needed.

**Missing:** Quarry/Rook, Ballroom/Ines, Nursery/Hollis, Price & Partners/Price (no code, no data).
No ending, no credits roll, no win state. No Mom, detective, or story beats past the intro cards
and Furfur's lore.

**Half-built:**
- Realms are not data. The Casino is a 465-line subclass of the Pews with about 35 overrides, Pews
  data leaks into `casino.json`, realm ids and boss names are hard-coded in `game.gd` and `title.gd`,
  and every realm saves under the key `pews`. Four more realms built this way would not hold up.
- BRUTAL says "+1 voice slot" but only raises voice damage. The level is uncapped on re-hunts.
- Voices: Vesper has one special, not three. Grudges exist only for Gus, special-cased by id.
- Trophies: two, with identical perks. Recipes: three, all costed in Pews parts; Casino parts have no names.
- Inventory is a text list, not the 24-slot grid. Scavenging is instant, not a hold.
- Weapons: two, fixed spawns, no loot tables. A broken duster is gone for that Casino visit.
- Corruption only goes up and nothing reads it for an ending. The contract is a readable sheet with no effect.
- Lair rooms are all open from the start (a recorded judgment call waiting on Duff).
- The autoplay bot is a staged script, not a seeded run. It uses god mode in the Casino and has
  about 135 s left on its 420 s timer, so it cannot simply grow to cover four more realms.
- Furfur's lines, lore and clauses are placeholders waiting on Duff.

**Broken:** nothing on main that a test or the bot catches.

**Stale docs:** CLAUDE.md, QUEUE.md, tasks/todo.md and parts of HANDOFF.md still say M5 is next,
82 tests, Godot 4.7, "only #12 is open". `data/realms.json` says only the Pews is built.

**Open PRs (none merged or changed by this work):**
| PR | What | Still needs |
|---|---|---|
| #43 | Cain v5 model prototype (draft) | Main merged in and re-run on 4.8 (all its CI was 4.7.2). Fresh-eyes PASS on the head. Duff's yes for its `build.yml` edit. Duff's OK on the visuals and his phone test. Its hair-to-collar check measures nothing for forms 2-4. |
| #44 | Fix round for #43 (draft, stacked on #43's branch) | Same 4.8 re-run. Fresh-eyes PASS. A decision on how it lands (it merges into #43, not main). Real-phone and landscape check. |
| #42 | Lair homecoming (draft) | Main merged in, re-run on 4.8, new fresh-eyes PASS. Fix for Back/Escape with the ledger open (T-050). Duff's four design calls and dialogue OK. |
| #41 | Android launcher icons (draft) | Fresh-eyes review, 4.8 re-run, install/update check on the phone. |
| #12 | Art generation guide | Conflict in CLAUDE.md resolved, fresh-eyes PASS, refresh against later decisions. |

## 4. Open design calls (Duff answers; the default is what gets built if he says "defaults")
All names and lines below are original drafts. Writing I draft is reviewed by Torque or Blitzo.

1. **Cain's look.** Settled by Duff, Dec 21: the man in the style guide (tall, lean, dark brown curls,
   grey T-shirt, loose dark jeans, dark leather jacket cut at the thigh). He passes as human, and
   corruption never changes how he looks. The demon shows in "Big moments only" (Duff, Dec 23): human
   in the hunts, demon in key scenes. One is built: he turns for about five seconds when he eats a
   boss. Still open: which other scenes.
2. **Cain's day life.** Default: he is a **skip tracer for a collections agency**: by day he finds
   people who owe money. It explains why he is good at stalking, it fits the debt theme, and the
   agency turns out to be a Price & Partners client, which is how targets reach him. It appears as
   text between hunts (a work phone in the lair), not as a playable day job.
3. **Mom's name.** Default: **Ruth Vantre**.
4. **Mom's hunter past.** Default: yes, she hunted before you were born. One page of her field notes
   is hidden in each realm (six pages). Each page is lore plus one small permanent perk. After the
   betrayal reveal her voice starts answering the other voices. She is never a boss.
5. **Who is on your tail.** Default: **Detective Dana Wren**, human, homicide. She is the face of
   Heat: after each hunt a card is added to her case board (shown in the lair), and what it says
   depends on how loud you were. She cannot be fought or killed. She confronts you once, before
   Price & Partners, with three answers (lie, confess, threaten) that feed the ending.
6. **Endings.** Settled by Duff: his choices pick the ending, with no meter (Dec 21 and 23), and the
   four below (Dec 30). Cain fights Price as a human. When Price is down, he makes one last pick at
   Price's desk. The mercies he did Furfur in the cage, and the clauses they opened, decide which
   picks are there. Corruption, and CLEAN or BRUTAL kills, never lock an ending. Every ending leaves
   its own mark on him.
   - **THE DEVIL YOU OWE**: just COLLECT. Always there, so every run can end. You cannot free Mom; you
     become her new owner. Mark: the glowing cracks stay on one hand.
   - **NEW PARTNER**: two mercies (clause 7 read), then take Price's chair. Price is gone, Mom is free,
     and other people's contracts are now yours. Mark: his shadow keeps its horns.
   - **PAID IN FULL**: three mercies (clause 9(c) read), then tear up the contract. Mom walks free and
     the voices go quiet. Mark: small scars where the horns were.
   - Hidden, **KILLING THE UNKILLABLE**: all four mercies (clause 12 read) and all six of Furfur's
     secrets, then take his contract and release him from it. That is what lets him die (Claude's
     reading of clause 12). It costs VENT and his lore. Mark: his chain, around Cain's wrist.
     Mom (Duff, Dec 30: "Furfur pays, She takes the chair", then "You can't tell"): Furfur takes her
     debt with him when he dies, so nobody owns her. She sits down in Price's chair anyway, opens the
     first file, and it cuts to black. The game never says why. In NEW PARTNER Cain takes the chair;
     here he doesn't, and she owes nothing when she does.

   Already in the game: the four mercies, the clauses in this order, the six secrets, COLLECT and a card
   for each of the three main endings. New: the pick at the desk, the marks and the hidden ending's
   scene. Until that is built, `scripts/ending_rules.gd` still picks by corruption.
7. **How corruption falls.** Default: only through mercy choices at the end of each grudge quest
   and with Wren (-5 to -10 each). Corruption doesn't pick the ending (item 6).
8. **Re-hunting and BRUTAL.** Default: re-hunts stay (cash and parts only); BRUTAL's bonus is capped
   at level 3 per voice and its label is corrected to say "voice power", not "voice slot".
9. **Lair rooms.** Default: keep all rooms open from the start (your earlier pending call).
10. **Starting over.** Default: after credits, NEW GAME keeps the profile (a second run for another
    ending). Settings gains a guarded ERASE EVERYTHING for a true fresh start.
11. **The other open PRs.** Default: I build from main and stay out of `scripts/proto/` and the
    files #42 owns where I can; whoever lands second merges main. Tell me if #42 should land first,
    because it and Milestone 6 both touch the lair.
12. **CI minutes.** Default: CI's autoplay stays a short smoke test (one PASS line per new realm,
    about a minute more). The full seeded run from new game to credits runs in my sandbox only, not
    in CI. No edit to `build.yml`.

## 5. Milestones, wide first
Numbering continues the repo's (0-5 are done). Every milestone ends with: `tools/test.sh` ->
`TESTS PASS`, `tools/autoplay.sh` -> `AUTOPLAY PASS`, the seeded full-run bot reaching the furthest
point built, one pushed commit batch, and `docs/HANDOFF.md` updated. New tests are seen failing once
first. Every gameplay number gets a TUNE slider. The game is painted now (Dec 30): people, rooms,
menus, lettering and icon. Anything new needs its paint before it ships, in the style guide's look,
and people go on the shared skeleton.

**M6. The spine (no new content).**
Realms become data plus a small script: one base realm class, one `data/realms/<id>.json` shape,
realm ids out of `game.gd`, saves keyed by realm (Save v6 with migration). One seeded RNG for combat
and realm events. A full-run bot (`tools/fullrun.sh`) that plays from a seed through the handlers the
touch controls call (as built: not raw touches; see docs/DECISIONS.md 2026-12-16).
Voice grudges and trophies become data-driven. Stale docs fixed (rule-locked files left alone).
Done when:
- All 91 existing tests and all 180 autoplay lines still pass with the Pews and Casino on the new base.
- A test loads a v5 save and resumes it in the right realm.
- A test builds a realm from a fixture JSON with no realm-specific script.
- `tools/fullrun.sh --seed 1` goes title -> Pews -> lair -> Casino -> Gus eaten, without god mode,
  and two runs with the same seed print the same result line.

**M7. Thin run, part one: Quarry and Ballroom.**
One room each, one enemy type each, the realm's signature hazard in its simplest form (rockfall,
mirror), Rook and Ines as two-phase bosses with their three specials, CLEAN/BRUTAL, EAT, a voice
with one special each, one trophy each. Either order from the map room.
Done when: rule tests for each boss's three moves and each hazard; map-room test for either order;
the seeded bot clears both in both orders; one autoplay PASS line per realm.

**M8. Thin run, part two: Nursery, Price & Partners, credits.**
Nursery and Hollis at the same thin level (lullaby hazard). Price & Partners: one floor, Price with
three phases, "objection" voiding specials, fine-print zones, one loophole counter. One of the
three main ending cards, chosen by the player's choices (built by corruption first; M12 switches it),
then a credits roll (names no AI tools, matching the studio's other games).
Done when: `tools/fullrun.sh --seed N` goes **new game to credits** for three seeds, each
deterministic; a test covers each of the three main ending cards (the hidden one is M12); the web
export loads to the title in headless Chromium; the Android export builds. **This is the first point
the game is completable.**

**M9. Realm depth.**
Second enemy type per realm, full hazards, searchable props and realm loot, one weapon per realm with
loot tables, recipes that use every realm's parts, distinct trophy perks, the 24-slot inventory grid,
hold-to-search.
Done when: a test per enemy, hazard, weapon and recipe; a test that every loot id has a name and a
use; the bot run still reaches credits and now crafts and equips along the way.

**M10. Voices and grudges.**
Every voice has its three specials and a line set (fight start, low HP, big combo, kill, lair).
Five grudge quests, each locking that voice's moves until done and ending in a mercy choice.
Done when: a test per special and per grudge lock/unlock; a test that every voice line id resolves;
the bot completes all five grudge quests.

**M11. Story.**
Price as handler between hunts, the work phone, Mom's six pages, Furfur's leaks tied to progress,
the midgame betrayal reveal, contract clauses that become the loopholes used in the Price fight,
Wren's case board and confrontation.
Done when: a test that each story flag fires once, in order, and survives save and reload; a test
that the Price fight's available loopholes match the clauses found; the bot reaches credits with
every story flag set.

**M12. Endings.**
The last pick at Price's desk, in place of the corruption bands (section 4, item 6). The three main
endings with their own final scenes, the hidden Furfur ending with its own, the mark each of the four
leaves on Cain, corruption-lowering choices,
ERASE EVERYTHING, second-run handling.
Done when: the bot reaches each of the four endings from a seed plus a choice script; a test that
no choice sequence leaves the game without an ending.

**M13. Ship pass.**
Balance from bot numbers (target: a careful bot wins each first boss attempt 60-70% of the time),
first-time hints for every new mechanic, draw-call and triangle budgets asserted per realm, save
migration tests from every earlier version, text-size and left-handed checks on every new screen.
Done when: all budgets and layout tests pass at 960x540 and wider; the three-seed full run passes; then the
draft PR gets its evidence comment and the `needs-codex-review` label.

If time runs out, the stopping order is the milestone order: M8 is a complete (thin) game.

## 6. What I cannot verify myself
- How combat feels on touch: timing, thumb reach, missed swipes, whether combos feel good.
- Performance, heat and battery on a real phone. I can assert draw calls and triangles, not frame rate.
- Android Back and phone-call interruptions on real hardware; signed-APK update over an older build.
- iPhone Safari touch and audio on a real device (I can only load the web build in desktop Chromium).
- Whether the difficulty is fair for a person. A bot's win rate is not a player's.
- Whether the writing is funny or lands, and whether placeholder art reads at arm's length.
- Any review score. No blind-player review is run unless you ask for one.

## 7. Honest length estimate
- After M8 (thin run): about **60-90 minutes** to credits.
- After M13 (full scope above): about **4-6 hours** for a first playthrough, with a second run
  worth playing for a different ending.

These are estimates from content counts (six hunts, five grudge quests, lair time between). The only
measured number today is the bot's, which is not a person. A real number needs your playthrough.
