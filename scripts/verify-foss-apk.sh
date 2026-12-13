#!/usr/bin/env bash
# Inspect the packaged manifest and every DEX, including transitive dependencies.
set -euo pipefail

app_id=io.github.slawa19.audiobook_reader

check_badging() {
  awk -v package="package: name='$app_id'" '
    index($0, package) == 1 { found = 1 }
    /^uses-permission/ { permissions++ }
    /com\.android\.vending\.BILLING|com\.google\.android\.gms\.permission\.AD_ID|ACCESS_ADSERVICES_/ {
      print "Forbidden permission: " $0
      forbidden = 1
    }
    END {
      if (!found || !permissions) { print "Unexpected package or missing permissions: " package; exit 2 }
      if (forbidden) exit 1
    }
  '
}

check_dex() {
  awk '
    /Class descriptor[[:space:]]*:/ { classes++ }
    /Lcom\/(google\/firebase|revenuecat|android\/billingclient|google\/android\/play\/core\/integrity|google\/android\/gms\/(analytics|measurement))\// {
      if (!forbidden) print "Forbidden SDK descriptor: " $0
      forbidden = 1
    }
    END {
      if (!classes) { print "No DEX class descriptors found"; exit 2 }
      if (forbidden) exit 1
    }
  '
}

self_test() {
  local clean="package: name='$app_id'"$'\n'"uses-permission: name='android.permission.INTERNET'"
  local permission sdk status
  check_badging <<< "$clean"
  check_dex <<< "  Class descriptor  : 'Lorg/example/App;'"
  for permission in com.android.vending.BILLING com.google.android.gms.permission.AD_ID; do
    status=0
    check_badging <<< "$clean"$'\n'"uses-permission: name='$permission'" >/dev/null || status=$?
    [[ $status == 1 ]] || { echo "Failed to detect $permission" >&2; exit 1; }
  done
  for sdk in google/firebase revenuecat android/billingclient google/android/play/core/integrity; do
    status=0
    check_dex <<< "  Class descriptor  : 'Lcom/$sdk/Example;'" >/dev/null || status=$?
    [[ $status == 1 ]] || { echo "Failed to detect $sdk" >&2; exit 1; }
  done
  echo "APK scanner self-test passed."
}

if [[ $# == 1 && $1 == --self-test ]]; then
  self_test
  exit 0
fi
if [[ $# == 2 && $2 == --allow-fake ]]; then
  app_id+=.fake
elif [[ $# != 1 ]]; then
  echo "Usage: bash scripts/verify-foss-apk.sh <apk> [--allow-fake] | --self-test" >&2
  exit 2
fi
apk=$1
[[ -s "$apk" && -f "$apk" ]] || { echo "Missing or empty APK: $apk" >&2; exit 2; }

source "$(dirname "${BASH_SOURCE[0]}")/env.sh"
require_android
tools="$ANDROID_HOME/build-tools/$ANDROID_BUILD_TOOLS"
for tool in aapt2 dexdump; do
  [[ -x "$tools/$tool" ]] || { echo "Missing executable: $tools/$tool" >&2; exit 2; }
done

"$tools/aapt2" dump badging "$apk" | check_badging
temp="$(mktemp -d)"
trap 'rm -rf "$temp"' EXIT
unzip -Z1 "$apk" 'classes*.dex' > "$temp/entries"
grep -Fxq 'classes.dex' "$temp/entries" || { echo "Missing classes.dex" >&2; exit 1; }
while IFS= read -r entry; do
  [[ $entry =~ ^classes[0-9]*\.dex$ ]] || { echo "Unexpected DEX entry: $entry" >&2; exit 1; }
  echo "Checking $entry"
  unzip -p "$apk" "$entry" > "$temp/classes.dex"
  "$tools/dexdump" -f "$temp/classes.dex" | check_dex
done < "$temp/entries"
echo "Verified FOSS APK: $apk"
