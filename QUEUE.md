# Queue

## NOW
- Code: the plan is docs/FULL_GAME_SCOPE.md (Duff approved it Dec 16, 2026). Milestones 0-5 are on
  main; M6-M8 are on branch `claude/hunter-full` (draft PR #48): all six realms thin, an ending, credits.
  M9 (realm depth) is there too. **M10 (voices and grudges) is next**.
  State and next steps: docs/HANDOFF.md. Actions minutes are tight: one push per milestone after
  all local checks pass, and never push docs-only commits to a PR.
- Design: the calls that were open (Cain's day life, Mom, the detective, endings) have approved
  defaults in docs/FULL_GAME_SCOPE.md section 4. Duff can change any of them.

## NEXT
- M8-M13 per docs/FULL_GAME_SCOPE.md. Writing drafted for them is reviewed by Torque or Blitzo.

## LATER
- Rename and split `pews_arena.gd` (it is the hunt base class with the church in it).

## OPEN QUESTIONS (Duff decides; don't change these until he does)
Why: when the docs disagree and Duff hasn't picked, no session guesses (docs/DECISIONS.md, Nov 21).
- None open. Godot 4.8 stable for all games (docs/DECISIONS.md, 2026-12-15).
- Waiting on Duff's review (Grok's default until then): `stretch/scale` 1.3333, which keeps the UI on
  about 540x960 logical units so touch targets stay at least 48 dp (docs/BUILD_SPEC.md hard rules).

## IDEAS
- (Nov 20) Lair raids, trophy-wall skill tree, MO-as-build, case board rival. See docs/DESIGN.md.

## CUT
- Combo meter feeding corruption (Duff, Nov 20).
