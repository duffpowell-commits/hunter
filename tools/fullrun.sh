#!/bin/sh
# The full-run bot: plays the game from the title as far as it is built, no god mode, no
# teleports (scripts/fullrun.gd). Headless and faster than real time; needs only godot.
# Usage: tools/fullrun.sh [--seed N] [--until vesper|gus|...|end] [--finisher clean|brutal] [--max-minutes M] [--style passive]
#        [--without REALM]   the bot may not enter that realm: with --until end this must FAIL (the control)
#        [--first quarry|ballroom]   which realm to take first when two are open
#        [--ending the_devil_you_owe|new_partner|paid_in_full|killing_the_unkillable]   the pick at Price's desk; the bot
#                                    does what it takes in Furfur's cage on the way
#        [--reaction SECONDS] [--notice 0..1]   how fast and how often the bot answers a wind-up (0.3 s, 0.75)
# Last line: "FULLRUN PASS ..." or "FULLRUN FAIL ...". With --until end (the default) the only PASS
# is "credits rolled": the ending played, the credits rolled and the title came back. The "FULLRUN RESULT" line is the same for
# the same seed. Not part of CI (docs/FULL_GAME_SCOPE.md, call 12): run it before a push.
cd "$(git rev-parse --show-toplevel)" || exit 1
ARGS=""
LOG=fullrun.log
while [ $# -gt 0 ]; do
  case "$1" in
    --seed) ARGS="$ARGS --seed=$2"; shift 2 ;;
    --until) ARGS="$ARGS --until=$2"; shift 2 ;;
    --finisher) ARGS="$ARGS --finisher=$2"; shift 2 ;;
    --without) ARGS="$ARGS --without=$2"; shift 2 ;;
    --first) ARGS="$ARGS --first=$2"; shift 2 ;;
    --ending) ARGS="$ARGS --ending=$2"; shift 2 ;;
    --style) ARGS="$ARGS --style=$2"; shift 2 ;;
    --reaction) ARGS="$ARGS --reaction=$2"; shift 2 ;;
    --notice) ARGS="$ARGS --notice=$2"; shift 2 ;;
    --max-minutes) ARGS="$ARGS --max-minutes=$2"; shift 2 ;;
    --log) LOG="$2"; shift 2 ;;
    *) echo "unknown option $1"; exit 2 ;;
  esac
done
XDG=$(mktemp -d)
# shellcheck disable=SC2086
XDG_DATA_HOME=$XDG timeout 1500 godot --headless --fixed-fps 60 --path . -- --fullrun $ARGS > "$LOG" 2>&1
RC=$?
rm -rf "$XDG"
grep "^FULLRUN" "$LOG"
if grep -q "SCRIPT ERROR" "$LOG"; then echo "FULLRUN FAIL script error (see $LOG)"; grep -m5 -A3 "SCRIPT ERROR" "$LOG"; exit 1; fi
grep -q "^FULLRUN PASS" "$LOG" || { [ $RC -ne 0 ] && echo "FULLRUN FAIL exit $RC (see $LOG)"; exit 1; }
