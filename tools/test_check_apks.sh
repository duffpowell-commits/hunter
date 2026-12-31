#!/usr/bin/env bash
# Self-test for tools/check_apks.sh: good apps pass, and every way of being wrong stops it. No Android SDK needed:
# aapt and apksigner are stand-ins that answer from the environment.
set -uo pipefail
here=$(cd "$(dirname "$0")" && pwd)
tmp=$(mktemp -d); trap 'rm -rf -- "${tmp:?}"' EXIT
KEY=$(printf 'a%.0s' $(seq 64)); OTHER=$(printf 'b%.0s' $(seq 64))
echo p > "$tmp/hunter.apk"; echo d > "$tmp/hunter-dev.apk"; : > "$tmp/empty.apk"
cat > "$tmp/aapt" <<'S'
#!/usr/bin/env bash
v() { case $1 in *-dev.apk) n="DEV_$2";; *) n="PLAYERS_$2";; esac; printf '%s' "${!n-$3}"; }
[ "$(v "$3" AAPT_FAILS 0)" = 1 ] && exit 1
if [ "$2" = badging ]; then
  echo "package: name='$(v "$3" PACKAGE com.x.hunter)' versionCode='$(v "$3" CODE 7)' versionName='0.1.7'"
  case $3 in *-dev.apk) d=1;; *) d=0;; esac
  [ "$(v "$3" DEBUG $d)" = 1 ] && echo application-debuggable
else
  for p in $(v "$3" PERMS "REQUEST_INSTALL_PACKAGES INTERNET VIBRATE"); do echo "uses-permission: name='android.permission$(v "$3" PERM_DOT .)$p'"; done
fi
exit 0
S
cat > "$tmp/apksigner" <<S
#!/usr/bin/env bash
v() { case \$1 in *-dev.apk) n="DEV_\$2";; *) n="PLAYERS_\$2";; esac; printf '%s' "\${!n-\$3}"; }
c=\$(v "\$3" CERT $KEY)
[ -n "\$c" ] && echo "Signer #1 certificate SHA-256 digest: \$c"
exit \$(v "\$3" SIGNER_EXIT 0)
S
chmod +x "$tmp/aapt" "$tmp/apksigner"
fails=0
try() {  # pass|stop WHAT [NAME=VALUE ...] [-- args]
  local want=$1 what=$2 got; shift 2
  local vars=() args=("$tmp/hunter.apk" "$tmp/hunter-dev.apk" com.x.hunter 7 "$KEY")
  while [ $# -gt 0 ] && [ "$1" != -- ]; do vars+=("$1"); shift; done
  [ $# -gt 0 ] && { shift; args=("$@"); }
  out=$(env "AAPT=$tmp/aapt" "APKSIGNER=$tmp/apksigner" "${vars[@]}" bash "$here/check_apks.sh" "${args[@]}" 2>&1) && got=pass || got=stop
  if [ "$got" = "$want" ]; then echo "ok   $what"; else echo "FAIL $what: wanted $want, got $got"; echo "$out"; fails=$((fails + 1)); fi
}
try pass "two good apps"
try pass "the key written with colons and capitals" -- "$tmp/hunter.apk" "$tmp/hunter-dev.apk" com.x.hunter 7 "$(tr a A <<<"$KEY" | sed 's/../&:/g; s/:$//')"
try stop "the players' app is a debug build" PLAYERS_DEBUG=1
try stop "the dev app isn't one" DEV_DEBUG=0
for app in PLAYERS DEV; do
  try stop "$app: the signature doesn't verify" ${app}_SIGNER_EXIT=1
  try stop "$app: it doesn't verify and says nothing" ${app}_SIGNER_EXIT=1 ${app}_CERT=
  try stop "$app: no certificate in the answer" ${app}_CERT=
  try stop "$app: another key" ${app}_CERT="$OTHER"
  try stop "$app: another package" ${app}_PACKAGE=com.x.other
  try stop "$app: a package one letter off, where a dot goes" ${app}_PACKAGE=com.xxhunter
  try stop "$app: a package that only starts the same" ${app}_PACKAGE=com.x.hunter2
  try stop "$app: another build number" ${app}_CODE=70
  try stop "$app: a build number that only ends the same" ${app}_CODE=17
  try stop "$app: can't update itself" ${app}_PERMS="INTERNET VIBRATE"
  try stop "$app: a permission that only starts the same" ${app}_PERMS="REQUEST_INSTALL_PACKAGES INTERNETS VIBRATE"
  try stop "$app: a permission with another letter for a dot" ${app}_PERM_DOT=x
  try stop "$app: aapt can't read it" ${app}_AAPT_FAILS=1
done
try stop "both with the same wrong key" PLAYERS_CERT="$OTHER" DEV_CERT="$OTHER"
try stop "an empty file" -- "$tmp/empty.apk" "$tmp/hunter-dev.apk" com.x.hunter 7 "$KEY"
try stop "a missing file" -- "$tmp/hunter.apk" "$tmp/no-dev.apk" com.x.hunter 7 "$KEY"
try stop "no key to compare with" -- "$tmp/hunter.apk" "$tmp/hunter-dev.apk" com.x.hunter 7 ""
[ $fails = 0 ] && echo "CHECK APKS PASS" || { echo "CHECK APKS FAIL ($fails)"; exit 1; }
