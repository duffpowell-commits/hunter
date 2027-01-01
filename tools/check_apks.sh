#!/usr/bin/env bash
# CI: is each of the two phone apps what it says it is? Stops at the first thing that's wrong.
#   tools/check_apks.sh PLAYERS.apk DEV.apk PACKAGE BUILD_NUMBER CERT_SHA256
# Both: this package and build number, able to update themselves, signed with the key every installed app has.
# PLAYERS is not a debug build (no DEV MENU); DEV is. AAPT and APKSIGNER name the tools (default: the newest SDK's).
# Why a script (Dec 31 2026, Codex on ecc6ef2): inside build.yml a signer check that failed was hidden by the pipe
# after it. tools/test_check_apks.sh breaks every one of these on purpose.
set -euo pipefail
players=$1 dev=$2 package=$3 code=$4
want=$(printf '%s' "$5" | tr -d ':[:space:]' | tr 'A-F' 'a-f')
bad() { echo "::error::$*"; exit 1; }
[[ $want =~ ^[0-9a-f]{64}$ ]] || bad "the certificate to compare with isn't a SHA-256: '$want'"
if [ -z "${AAPT:-}" ] || [ -z "${APKSIGNER:-}" ]; then
  sdk=$(ls -d "$ANDROID_HOME"/build-tools/*/ | sort -V | tail -1)
  AAPT=${AAPT:-${sdk}aapt} APKSIGNER=${APKSIGNER:-${sdk}apksigner}
fi

check() {  # FILE debug|release
  local badging perms certs signer kind=release
  test -s "$1" || bad "$1 is missing or empty"
  badging=$("$AAPT" dump badging "$1") || bad "$1: aapt can't read it"
  # Letter for letter: in a grep pattern the dots would match anything (Codex on bf2b539).
  [[ $badging == "package: name='$package' versionCode='$code' "* ]] || bad "$1: not $package build $code: $(grep '^package:' <<<"$badging" || true)"
  perms=$("$AAPT" dump permissions "$1") || bad "$1: aapt can't read its permissions"
  for p in android.permission.REQUEST_INSTALL_PACKAGES android.permission.INTERNET android.permission.VIBRATE; do
    grep -qxF "uses-permission: name='$p'" <<<"$perms" || bad "$1: $p is missing"
  done
  certs=$("$APKSIGNER" verify --print-certs "$1") || bad "$1: its signature doesn't verify"
  signer=$(sed -n 's/^.*certificate SHA-256 digest: *\([0-9a-f]\{64\}\).*$/\1/p' <<<"$certs" | sort -u)
  [ -n "$signer" ] || bad "$1: no signer certificate in what apksigner says"
  [ "$signer" = "$want" ] || bad "$1: signed with $signer, but installed apps have $want"
  if grep -qxF "application-debuggable" <<<"$badging"; then kind=debug; fi
  [ "$kind" = "$2" ] || bad "$1 is a $kind build and has to be a $2 one (only a debug build has the DEV MENU)"
  echo "APK PASS $1: $package build $code, $kind, signer $signer, $(stat -c %s "$1") bytes, sha256 $(sha256sum "$1" | cut -d' ' -f1)"
}

check "$players" release
check "$dev" debug
echo "APKS PASS"
