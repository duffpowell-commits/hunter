#!/bin/sh
# Packs the three photos the studio site uses, plus build.txt (the commit they came from). Fails if any photo is missing or empty.
# Usage: tools/pack_site_photos.sh <autoplay shots folder> <commit> <new zip>      Self-test: tools/pack_site_photos.sh --test
set -eu
PHOTOS="flow_title.png flow_pews_combat.png flow_lair_overview.png"

if [ "${1:-}" = --test ]; then
  T=$(mktemp -d); mkdir "$T/ok" "$T/missing" "$T/empty"
  for p in $PHOTOS; do for d in ok missing empty; do echo x > "$T/$d/$p"; done; done
  mv "$T/missing/flow_lair_overview.png" "$T/elsewhere.png"; : > "$T/empty/flow_title.png"
  "$0" "$T/ok" abcdef1234 "$T/ok.zip"
  [ "$(unzip -Z1 "$T/ok.zip" | sort | tr '\n' ' ')" = "build.txt flow_lair_overview.png flow_pews_combat.png flow_title.png " ] || { echo "FAIL: wrong files in the zip"; exit 1; }
  [ "$(unzip -p "$T/ok.zip" build.txt)" = abcdef1 ] || { echo "FAIL: wrong build.txt"; exit 1; }
  for d in missing empty; do
    if "$0" "$T/$d" abcdef1234 "$T/$d.zip" || [ -e "$T/$d.zip" ]; then echo "FAIL: packed with a photo $d"; exit 1; fi
  done
  echo "SITE PHOTOS PASS"; exit 0
fi

SHA=$(printf %.7s "$2")
case "$3" in /*) ZIP=$3 ;; *) ZIP=$PWD/$3 ;; esac
[ ! -e "$ZIP" ] || { echo "STOP: $3 already exists"; exit 1; }
cd "$1"
for p in $PHOTOS; do [ -s "$p" ] || { echo "STOP: $p is missing or empty"; exit 1; }; done
echo "$SHA" > build.txt
zip -q -MM "$ZIP" build.txt $PHOTOS
