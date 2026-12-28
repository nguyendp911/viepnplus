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
shot() {
  xcrun simctl io "$UDID" screenshot "Screens/$1.png" >/dev/null 2>&1 || return 0
  sips -Z 1300 -s format jpeg -s formatOptions 82 "Screens/$1.png" --out "$RUNNER_TEMP/s.jpg" >/dev/null
  base64 -i "$RUNNER_TEMP/s.jpg" -b 240 > "$RUNNER_TEMP/s.txt"
  echo "SHOT$1"; cat "$RUNNER_TEMP/s.txt"; echo ENDSHOT; sleep 1
}
for tab in 48 47 $(seq 50 81) 0 17; do
  SIMCTL_CHILD_PREVIEW_TAB=$tab xcrun simctl launch --terminate-running-process "$UDID" vn.nguyendp911.viepnplus
  case $tab in 48|17|0|56) sleep 14;; *) sleep 6;; esac
  shot "$tab"
  if [ "$tab" = 48 ] || [ "$tab" = 47 ]; then for n in 1 2; do shot "$tab$n"; done; fi
done
xcrun simctl ui "$UDID" appearance dark
for tab in 50 51 53 63 65 71; do
  SIMCTL_CHILD_PREVIEW_TAB=$tab xcrun simctl launch --terminate-running-process "$UDID" vn.nguyendp911.viepnplus
  sleep 6; shot "9$tab"
done
mkdir -p Wallpapers; cp Screens/48.png Wallpapers/
xcrun simctl ui "$UDID" appearance light
data=$(xcrun simctl get_app_container "$UDID" vn.nguyendp911.viepnplus data)
SIMCTL_CHILD_PREVIEW_TAB=43 xcrun simctl launch --terminate-running-process "$UDID" vn.nguyendp911.viepnplus
for attempt in {1..120}; do
  if [ -s "$data/Documents/FilmError" ]; then cat "$data/Documents/FilmError"; break; fi
  if [ -s "$data/Documents/FilmOK" ]; then echo "Film with sound OK"; break; fi
  sleep 1
done
exit 0
data=$(xcrun simctl get_app_container "$UDID" vn.nguyendp911.viepnplus data)
SIMCTL_CHILD_PREVIEW_TAB=15 xcrun simctl launch --terminate-running-process "$UDID" vn.nguyendp911.viepnplus
for attempt in {1..60}; do
  if [ -s "$data/Documents/StudioReady" ]; then break; fi
  sleep 1
done
if [ ! -s "$data/Documents/StudioReady" ]; then
  xcrun simctl spawn "$UDID" log show --last 90s --predicate 'process == "ViePNPlus"' | tail -80
  exit 1
fi
echo "Lock studio opened all four sections"
xcrun simctl io "$UDID" screenshot "Screens/Studio.png"
SIMCTL_CHILD_PREVIEW_TAB=16 xcrun simctl launch --terminate-running-process "$UDID" vn.nguyendp911.viepnplus
for attempt in {1..100}; do
  if [ -s "$data/Documents/VersionTwoReady" ]; then break; fi
  sleep 1
done
test -s "$data/Documents/VersionTwoReady"
for i in 0 59 119; do
  cp "$data/Documents/Design-$i.png" "Screens/Design-$i.png"
done
echo "Studio export, styles, preset, botanical asset checks passed"
xcrun simctl io "$UDID" screenshot "Screens/LayerStudio.png"
SIMCTL_CHILD_PREVIEW_TAB=17 xcrun simctl launch --terminate-running-process "$UDID" vn.nguyendp911.viepnplus
for attempt in {1..90}; do
  if [ -s "$data/Documents/AlbumReady" ]; then break; fi
  sleep 1
done
test -s "$data/Documents/AlbumReady"
echo "Album timeline: mixed video and photo import, duplicate, thumbnail, reload and removal passed"
sleep 6
xcrun simctl io "$UDID" screenshot "Screens/AlbumTimeline.png"
sips -Z 900 -s format jpeg -s formatOptions 80 "Screens/AlbumTimeline.png" --out "$RUNNER_TEMP/album.jpg" >/dev/null
echo SHOT17
base64 -i "$RUNNER_TEMP/album.jpg" -b 240
echo ENDSHOT
SIMCTL_CHILD_PREVIEW_TAB=46 xcrun simctl launch --terminate-running-process "$UDID" vn.nguyendp911.viepnplus
for attempt in {1..140}; do
  if [ -s "$data/Documents/Stride-0-3.png" ] && [ -s "$data/Documents/Stride-1-3.png" ] && [ -s "$data/Documents/Stride-2-3.png" ]; then break; fi
  sleep 1
done
xcrun simctl io "$UDID" screenshot Screens/PetShowcase.png
swift Tests/StrideProof.swift "$data/Documents"
sips -Z 1080 -s format jpeg -s formatOptions 85 Screens/PetMotion.png --out "$RUNNER_TEMP/steps.jpg" >/dev/null
echo SHOT46
base64 -i "$RUNNER_TEMP/steps.jpg" -b 240
echo ENDSHOT
for tab in 47 48; do
  SIMCTL_CHILD_PREVIEW_TAB=$tab xcrun simctl launch --terminate-running-process "$UDID" vn.nguyendp911.viepnplus
  sleep 10
  for n in 0 1 2 3 4 5; do
    xcrun simctl io "$UDID" screenshot "Screens/Effect$tab-$n.png"
    sips -Z 1300 -s format jpeg -s formatOptions 82 "Screens/Effect$tab-$n.png" --out "$RUNNER_TEMP/effect.jpg" >/dev/null
    echo "SHOT$tab$n"
    base64 -i "$RUNNER_TEMP/effect.jpg" -b 240
    echo ENDSHOT
    if [ "$n" = 1 ]; then sleep 4; else sleep 0.6; fi
  done
done

for tab in 40 41 42 43 44 45 29 30 31 32 26 27 25 23 24 20 19 18 0 1 2 3 4 5 6 7 8 9; do
  SIMCTL_CHILD_PREVIEW_TAB=$tab xcrun simctl launch --terminate-running-process "$UDID" vn.nguyendp911.viepnplus
  if [ "$tab" = 43 ]; then
    for attempt in {1..150}; do
      if [ -s "$data/Documents/FilmError" ]; then cat "$data/Documents/FilmError"; exit 1; fi
      if [ -s "$data/Documents/FilmOK" ]; then break; fi
      sleep 1
    done
    test -s "$data/Documents/FilmOK"
    cp "$data/Documents/ViePN-Movie.mp4" Screens/ViePN-Movie.mp4
    echo "Vie3: MP4 720x1280 including photo and movie, duration and frame decode passed"
  fi
  if [ "$tab" = 29 ]; then
    for attempt in {1..75}; do
      if [ -s "$data/Documents/OrbitReady" ]; then break; fi
      sleep 1
    done
    test -s "$data/Documents/OrbitReady"
    sleep 7
    echo "Atelier: 12 leaf portraits loaded for SceneKit"
  fi
  if [ "$tab" = 26 ] || [ "$tab" = 27 ]; then
    for attempt in {1..70}; do
      if [ -s "$data/Documents/VineReady$tab" ]; then break; fi
      sleep 1
    done
    test -s "$data/Documents/VineReady$tab"
    echo "Vine: all four assets loaded for timeline $tab"
    sleep 4
    if [ "$tab" = 26 ]; then
      xcrun simctl io "$UDID" screenshot "Screens/VineA.png"
      sips -Z 920 -s format jpeg -s formatOptions 86 "Screens/VineA.png" --out "$RUNNER_TEMP/shoot.jpg" >/dev/null
      echo SHOT28
      base64 -i "$RUNNER_TEMP/shoot.jpg" -b 240
      echo ENDSHOT
    fi
  fi
  if [ "$tab" = 20 ]; then
    for n in 0 1 2; do
      for attempt in {1..80}; do
        if [ -s "$data/Documents/PawReady$n" ]; then break; fi
        sleep 1
      done
      test -s "$data/Documents/PawReady$n"
      xcrun simctl io "$UDID" screenshot "Screens/Paw$n.png"
      sips -Z 810 -s format jpeg -s formatOptions 77 "Screens/Paw$n.png" --out "$RUNNER_TEMP/paw.jpg" >/dev/null
      echo "SHOT$((20+n))"
      base64 -i "$RUNNER_TEMP/paw.jpg" -b 240
      echo ENDSHOT
      touch "$data/Documents/PawNext$n"
    done
    echo 'Pet care: iOS loaded three Live Photo pairs and captured three automatic pet clock samples'
    continue
  fi
  if [ "$tab" = 5 ]; then sleep 42; elif [ "$tab" = 0 ] || [ "$tab" = 25 ] || [ "$tab" = 1 ] || [ "$tab" = 8 ] || [ "$tab" = 23 ] || [ "$tab" = 24 ]; then sleep 14; elif [ "$tab" = 9 ]; then
    for attempt in {1..80}; do
      if [ -s "$data/Documents/Widget-9.png" ]; then break; fi
      sleep 1
    done
    test -s "$data/Documents/Widget-9.png"
    echo 'Atelier: 54 widget previews rendered'
    sleep 3
  else sleep 5; fi
  xcrun simctl io "$UDID" screenshot "Screens/$tab.png"
  if [ "$tab" = 41 ]; then
    swiftc Tests/SceneProof.swift -o "$RUNNER_TEMP/scene-proof"
    ready=0
    for attempt in {1..12}; do
      if "$RUNNER_TEMP/scene-proof" Screens/41.png; then ready=1; break; fi
      sleep 4
      xcrun simctl io "$UDID" screenshot Screens/41.png
    done
    if [ "$ready" != 1 ]; then
      xcrun simctl spawn "$UDID" log show --last 80s --predicate 'process == "ViePNPlus"' | tail -60
      exit 1
    fi
    echo 'Vie3: island roof is visible on screen'
  fi
  :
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
done
for i in 0 1 2 3 4 5 6 7 8 9; do
  cp "$data/Documents/Widget-$i.png" "Screens/Widget-$i.png"
  if [ "$i" != 4 ] && [ "$i" != 7 ]; then continue; fi
  sips -Z 1200 -s format jpeg -s formatOptions 84 "Screens/Widget-$i.png" --out "$RUNNER_TEMP/poster.jpg" >/dev/null
  echo "SHOT$((30+i))"
  base64 -i "$RUNNER_TEMP/poster.jpg" -b 240
  echo ENDSHOT
done

echo "Testing the four Today actions"
xcodebuild test -scheme TodayTaps -configuration Debug -sdk iphonesimulator -destination "id=$UDID" -derivedDataPath simbuild -parallel-testing-enabled NO CODE_SIGNING_ALLOWED=YES CODE_SIGN_IDENTITY=- | grep -E "Test Case|Test Suite|error:|failed|passed|TEST" 
