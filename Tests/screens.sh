#!/bin/bash
set -euo pipefail
UDID=$(xcrun simctl list devices available -j | python3 -c 'import sys,json; print(next(d["udid"] for k,ds in reversed(list(json.load(sys.stdin)["devices"].items())) if ".iOS-" in k for d in ds if d["name"].startswith("iPhone")))') 
xcrun simctl boot "$UDID"
echo "Building simulator target for $UDID"
xcodebuild -quiet -scheme ViePNPlus -configuration Debug -sdk iphonesimulator -destination "id=$UDID" -derivedDataPath simbuild CODE_SIGNING_ALLOWED=NO build
echo "Simulator build complete"
xcrun simctl bootstatus "$UDID" -b
xcrun simctl install "$UDID" simbuild/Build/Products/Debug-iphonesimulator/ViePNPlus.app
mkdir -p Screens
for tab in 0 1 2 3 4 5 6 7 8; do
  SIMCTL_CHILD_PREVIEW_TAB=$tab xcrun simctl launch --terminate-running-process "$UDID" vn.nguyendp911.viepnplus
  if [ "$tab" = 5 ]; then sleep 42; else sleep 5; fi
  xcrun simctl io "$UDID" screenshot "Screens/$tab.png"
  if [ "$tab" != 5 ] && [ "$tab" != 0 ]; then continue; fi
  sips -Z 810 -s format jpeg -s formatOptions 70 "Screens/$tab.png" --out "$RUNNER_TEMP/frame.jpg" >/dev/null
  echo "SHOT$tab"
  base64 -i "$RUNNER_TEMP/frame.jpg" -b 240
  echo ENDSHOT
done

data=$(xcrun simctl get_app_container "$UDID" vn.nguyendp911.viepnplus data)
mkdir -p Wallpapers
for i in 0 1 2 3 4 5 6 7 8 9 10; do
  cp "$data/Documents/Wallpaper-$i.png" "Wallpapers/$i.png"
  sips -g pixelWidth -g pixelHeight "Wallpapers/$i.png"
  if [ "$i" -lt 8 ] && [ "$i" != 0 ] && [ "$i" != 1 ] && [ "$i" != 6 ]; then continue; fi
  sips -Z 860 -s format jpeg -s formatOptions 68 "Wallpapers/$i.png" --out "$RUNNER_TEMP/poster.jpg" >/dev/null
  echo "SHOT$((9+i))"
  base64 -i "$RUNNER_TEMP/poster.jpg" -b 240
  echo ENDSHOT
done
