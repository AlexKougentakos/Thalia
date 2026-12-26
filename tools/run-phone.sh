#!/usr/bin/env bash
# Puts the latest Thalia on the connected phone and opens it. T3 Code's "Run on Mobile" button runs this.
#   bash tools/run-phone.sh
# The app shows a page that lives on the TV box, so that page is updated first, then the Android app around it.
set -euo pipefail
cd "$(dirname "$0")/.."
ADB="${ADB:-$LOCALAPPDATA/Android/Sdk/platform-tools/adb.exe}"
PKG=box.tv.phone
APK=private/thalia.apk
die() { echo "run-phone: $*" >&2; exit 1; }

# an emulator may be attached too: pick the one real device
if [ -z "${ANDROID_SERIAL:-}" ]; then
  phones=$("$ADB" devices | tr -d '\r' | awk 'NR>1 && $2=="device" && $1 !~ /^emulator-/ {print $1}')
  if [ "$(echo "$phones" | grep -c .)" = 1 ]; then export ANDROID_SERIAL=$phones
  elif [ -n "$phones" ]; then die "several phones are connected, choose one: ANDROID_SERIAL=<serial> (from 'adb devices')"; fi
fi
"$ADB" get-state >/dev/null 2>&1 || die "no phone found. Plug it in, unlock it, and allow USB debugging if it asks."
echo "== phone: $("$ADB" shell getprop ro.product.model | tr -d '\r')"

echo "== page, to the TV box"
node --check tv-app/core/src/phone_app/app.js || die "the phone page has a mistake in it, nothing was changed"
page=ok
bash tools/page.sh >/dev/null 2>&1 || { page=old; echo "   can't reach the TV box: the app still gets installed, but its page stays as it was"; }

echo "== app"
mkdir -p out
bash phone-app/android/build.sh > out/apk.log 2>&1 || { tail -15 out/apk.log; die "building the app failed"; }

echo "== install (if the phone asks, tap Install)"
before=$("$ADB" shell dumpsys package "$PKG" 2>/dev/null | sed -n 's/.*lastUpdateTime=//p' | head -1)
timeout 90 "$ADB" install -r "$APK" 2>&1 | tail -1 || die "the phone didn't accept the app"
after=$("$ADB" shell dumpsys package "$PKG" | sed -n 's/.*lastUpdateTime=//p' | head -1)
[ -n "$after" ] && [ "$before" != "$after" ] || die "the app wasn't updated (see the line above)"

"$ADB" shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
if [ "$page" = ok ]; then echo "== done: the latest Thalia is open on the phone"
else echo "== half done: the app is new, the page isn't. Turn the TV box on and run this again."; exit 1; fi
