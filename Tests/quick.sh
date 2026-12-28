#!/bin/bash
set -euo pipefail
limit() { perl -e 'alarm shift; exec @ARGV' "$@"; }
device() { xcrun simctl list devices available -j | python3 -c 'import sys,json; print(next(d["udid"] for k,ds in reversed(list(json.load(sys.stdin)["devices"].items())) if ".iOS-" in k for d in ds if d["name"].startswith("iPhone")))'; }
case "$1" in
art)
python3 Tests/generate.py
sips -z 1024 1024 Icon.png --out App/Assets.xcassets/AppIcon.appiconset/Icon.png >/dev/null
( swift Tests/Artwork.swift && swiftc -O -parse-as-library App/PawMotion.swift Tests/PetRender.swift -o /tmp/viepn-portraits && /tmp/viepn-portraits
python3 -m venv "$RUNNER_TEMP/paw-build"
"$RUNNER_TEMP/paw-build/bin/python" -m pip install --disable-pip-version-check --quiet 'fonttools==4.61.1'
"$RUNNER_TEMP/paw-build/bin/python" Tests/PawClock.py )
;;
build)
xcodegen generate
date; limit 1500 xcodebuild -quiet -scheme ViePNPlus -configuration Debug -sdk iphonesimulator -destination 'generic/platform=iOS Simulator' ONLY_ACTIVE_ARCH=NO ARCHS=$(uname -m) -derivedDataPath simbuild CODE_SIGNING_ALLOWED=NO build > /tmp/build.log 2>&1 || { grep -E "error:" /tmp/build.log | sort -u | head -40; tail -20 /tmp/build.log; exit 1; }
date; ls -la simbuild/Build/Products/Debug-iphonesimulator/ViePNPlus.app | grep -i "vpet\|hdr\|Cat\|PawWake"
;;
boot)
UDID=$(device); xcrun simctl boot "$UDID"; limit 420 xcrun simctl bootstatus "$UDID" -b; limit 200 xcrun simctl install "$UDID" simbuild/Build/Products/Debug-iphonesimulator/ViePNPlus.app; date
;;
look)
UDID=$(device); mkdir -p Screens
shot() {
  limit 90 xcrun simctl io "$UDID" screenshot "Screens/$1.png" >/dev/null 2>&1 || { echo "no picture $1"; return 0; }
  sips -Z 1400 -s format jpeg -s formatOptions 80 "Screens/$1.png" --out "$RUNNER_TEMP/s.jpg" >/dev/null
  echo "SHOT$1"; base64 -i "$RUNNER_TEMP/s.jpg" -b 240; echo ENDSHOT
}
date; SIMCTL_CHILD_PREVIEW_TAB=$2 limit 120 xcrun simctl launch --terminate-running-process "$UDID" vn.nguyendp911.viepnplus || echo "launch failed"
sleep "$3"; shot "$2"0; sleep 2; shot "$2"1
ps aux | grep -i "ViePNPlus" | grep -v grep | head -3 | cut -c1-120
limit 60 xcrun simctl spawn "$UDID" log show --last 90s --predicate 'process == "ViePNPlus"' > /tmp/app.log 2>/dev/null || true
grep -i "shader\|scenekit\|fatal\|precondition\|compil" /tmp/app.log | head -20 | cut -c1-600 || true
;;
stills)
for k in 0 1 2; do sips -Z 900 -s format jpeg -s formatOptions 80 App/PawWake$k.jpg --out "$RUNNER_TEMP/s.jpg" >/dev/null; echo "SHOT9$k"; base64 -i "$RUNNER_TEMP/s.jpg" -b 240; echo ENDSHOT; done
;;
esac
