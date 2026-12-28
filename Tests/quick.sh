#!/bin/bash
set -euo pipefail
python3 Tests/generate.py
sips -z 1024 1024 Icon.png --out App/Assets.xcassets/AppIcon.appiconset/Icon.png >/dev/null
( swift Tests/Artwork.swift && swiftc -O -parse-as-library App/PawMotion.swift Tests/PetRender.swift -o /tmp/viepn-portraits && /tmp/viepn-portraits
python3 -m venv "$RUNNER_TEMP/paw-build"
"$RUNNER_TEMP/paw-build/bin/python" -m pip install --disable-pip-version-check --quiet 'fonttools==4.61.1'
"$RUNNER_TEMP/paw-build/bin/python" Tests/PawClock.py )
UDID=$(xcrun simctl list devices available -j | python3 -c 'import sys,json; print(next(d["udid"] for k,ds in reversed(list(json.load(sys.stdin)["devices"].items())) if ".iOS-" in k for d in ds if d["name"].startswith("iPhone")))')
xcrun simctl boot "$UDID"
xcodegen generate
xcodebuild -quiet -scheme ViePNPlus -configuration Debug -sdk iphonesimulator -destination "id=$UDID" -derivedDataPath simbuild CODE_SIGNING_ALLOWED=NO build 2>&1 | grep -v "warning:" | head -60
app=simbuild/Build/Products/Debug-iphonesimulator/ViePNPlus.app
ls -la "$app" | grep -i "vpet\|hdr\|Cat\|PawWake"
xcrun simctl bootstatus "$UDID" -b >/dev/null
xcrun simctl install "$UDID" "$app"
mkdir -p Screens
shot() {
  sips -Z "${3:-1400}" -s format jpeg -s formatOptions 80 "$2" --out "$RUNNER_TEMP/s.jpg" >/dev/null
  echo "SHOT$1"; base64 -i "$RUNNER_TEMP/s.jpg" -b 240; echo ENDSHOT
}
data=$(xcrun simctl get_app_container "$UDID" vn.nguyendp911.viepnplus data)
run() { SIMCTL_CHILD_PREVIEW_TAB=$1 xcrun simctl launch --terminate-running-process "$UDID" vn.nguyendp911.viepnplus; }
run 46; sleep 25
for n in 0 1 2; do xcrun simctl io "$UDID" screenshot "Screens/a$n.png"; shot "46$n" "Screens/a$n.png"; sleep 1; done
xcrun simctl spawn "$UDID" log show --last 60s --predicate 'process == "ViePNPlus"' | grep -i "shader\|scenekit\|error\|fatal\|precondition" | head -30 || true
swift Tests/StrideProof.swift "$data/Documents" || true
for tab in 47 41 42 ${PET_TABS:-}; do
  run $tab; sleep 14; xcrun simctl io "$UDID" screenshot "Screens/$tab.png"; shot "$tab" "Screens/$tab.png"
done
ffmpeg -version >/dev/null 2>&1 || true
shot 90 App/PawWake0.jpg 900; shot 91 App/PawWake1.jpg 900; shot 92 App/PawWake2.jpg 900
