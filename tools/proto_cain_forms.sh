#!/bin/sh
# HUNTER-RIG-001 prototype evidence: Cain's four forms on one rig. Runs the rule tests, then the
# real scene with its evidence bot, rendering at the normal gameplay camera (720x1280) into
# docs/renders/cain_forms/. Last line: CAIN FORMS PASS. Needs godot + xvfb-run, like autoplay.sh.
# Usage: tools/proto_cain_forms.sh [shots_dir] [--only=looks|touch|shadow|focus]   (looks = renders only, for art work)
set -e
SHOTS=${1:-$(pwd)/docs/renders/cain_forms}
LOGS=${CAIN_LOGS:-$(mktemp -d)}
godot --headless --path . --script tests/proto/test_cain_forms.gd 2>&1 | tee "$LOGS/rules.log"
grep -q "^CAIN RULES PASS" "$LOGS/rules.log" || { echo "CAIN FORMS FAIL (rules)"; exit 1; }
XDG=$(mktemp -d)
XDG_DATA_HOME=$XDG timeout 600 xvfb-run -a -s "-screen 0 1080x1920x24" godot --path . \
  --rendering-driver opengl3 --resolution 720x1280 res://scenes/proto/cain_forms.tscn -- --cain-check --shots="$SHOTS" $2 2>&1 | tee "$LOGS/forms.log"
rm -rf "$XDG"
[ "$2" = "--only=looks" ] && { grep -q "^CAIN LOOKS DONE" "$LOGS/forms.log" && exit 0 || exit 1; }
case "$2" in --only=touch|--only=shadow|--only=focus|--only=card) grep -q "^CAIN ONLY .* PASS" "$LOGS/forms.log" && exit 0 || exit 1;; esac
grep -q "^CAIN FORMS PASS" "$LOGS/forms.log" && ! grep -qE "^FAIL|SCRIPT ERROR" "$LOGS/forms.log" || { echo "CAIN FORMS FAIL"; exit 1; }
