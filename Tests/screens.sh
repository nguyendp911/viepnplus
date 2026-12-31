#!/bin/bash
set -euo pipefail
UDID=$(xcrun simctl list devices available -j | SYSTEM="${SYSTEM:-}" python3 -c 'import sys,json,os,re
want=os.environ["SYSTEM"]
rows=[([int(n) for n in re.findall(r"\d+",k.split(".iOS-")[1])],ds) for k,ds in json.load(sys.stdin)["devices"].items() if ".iOS-" in k]
rows=[r for r in rows if not want or r[0][0]==int(want.split(".")[0])]
print(next(d["udid"] for _,ds in sorted(rows,key=lambda r:r[0],reverse=True) for d in ds if d["name"].startswith("iPhone")))')
xcrun simctl boot "$UDID"
echo "Building simulator target for $UDID"
xcodebuild -quiet -scheme ViePNPlus -configuration Debug -sdk iphonesimulator -destination "id=$UDID" -derivedDataPath simbuild CODE_SIGNING_ALLOWED=NO build
echo "Simulator build complete"
xcrun simctl bootstatus "$UDID" -b
xcrun simctl install "$UDID" simbuild/Build/Products/Debug-iphonesimulator/ViePNPlus.app
mkdir -p Screens
wait_keepsake() {
  for attempt in {1..150}; do
    if [ -s "$data/Documents/KeepsakeReady" ]; then break; fi
    sleep 1
  done
  grep -q Xong "$data/Documents/KeepsakeReady"
  echo "Keepsake: book, family sheet and A4 tiles written and read back"
}
# A page that closes the app would otherwise only show up as a picture of the home screen.
fallen() {
  local report
  if xcrun simctl spawn "$UDID" launchctl list > "$RUNNER_TEMP/running.txt" && grep -q "UIKitApplication:vn.nguyendp911.viepnplus" "$RUNNER_TEMP/running.txt"; then
    grep -iE "error|fatal|shader|assert" "$RUNNER_TEMP/app.txt" | cut -c1-900 | head -40 || true
    return 0
  fi
  echo "CLOSED page $1"
  broken="${broken:-} $1"
  tail -c 6000 "$RUNNER_TEMP/app.txt" || true
  sleep 15
  xcrun simctl spawn "$UDID" log show --last 2m --style compact --predicate 'eventMessage CONTAINS "viepnplus" AND (process == "SpringBoard" OR process == "runningboardd" OR process == "ReportCrash" OR process == "launchd_sim")' | grep -iE "exit|terminat|crash|signal|kill" | cut -c1-600 | tail -15 || true
  report=$(ls -t "$HOME"/Library/Logs/DiagnosticReports/ViePNPlus*.ips 2>/dev/null | head -1 || true)
  [ -n "$report" ] || return 0
  echo "CRASH on page $1"
  python3 - "$report" <<'PY'
import json,sys
head,body=open(sys.argv[1]).read().split("\n",1);d=json.loads(body);images=d.get("usedImages",[])
print(json.dumps({k:d.get(k) for k in ("exception","termination","asi","lastExceptionBacktrace") if k!="lastExceptionBacktrace"},ensure_ascii=False)[:3000])
def show(frames):
    for f in frames[:32]:print("  ",images[f["imageIndex"]].get("name","?") if f["imageIndex"]<len(images) else "?",f.get("symbol",hex(f.get("imageOffset",0)))[:170],f.get("sourceFile",""),f.get("sourceLine",""))
if d.get("lastExceptionBacktrace"):print("exception:");show(d["lastExceptionBacktrace"])
for t in d.get("threads",[]):
    if t.get("triggered"):print("thread",t.get("queue") or t.get("name"));show(t["frames"])
PY
  xcrun simctl spawn "$UDID" log show --last 2m --style compact --predicate 'process == "ViePNPlus" AND messageType >= 16' | grep -iE "scenekit|fatal|shader|error:" | cut -c1-500 | tail -8 || true
  rm -f "$HOME"/Library/Logs/DiagnosticReports/ViePNPlus*.ips
}
shot() {
  xcrun simctl io "$UDID" screenshot "Screens/$1.png" >/dev/null 2>&1
  sips -Z 1000 -s format jpeg -s formatOptions 62 "Screens/$1.png" --out "$RUNNER_TEMP/frame.jpg" >/dev/null
  echo "SHOT$1"
  base64 -i "$RUNNER_TEMP/frame.jpg" -b 16000
  echo ENDSHOT
}
turn() {
  rm -f "$data/Documents/Walk.txt"
  xcrun simctl spawn "$UDID" notifyutil -p "vn.viepn.$1"
  for attempt in {1..12}; do [ -s "$data/Documents/Walk.txt" ] && break; sleep 0.5; done
  sleep 1.6
}
# The rest of a page down to its end, then its end and its top once more in the dark.
album() {
  local n
  for n in 1 2 3 4 5; do
    turn next
    [ "$(cat "$data/Documents/Walk.txt" 2>/dev/null)" != none ] || break
    shot "$1_$n"
    [ "$(cat "$data/Documents/Walk.txt" 2>/dev/null)" = more ] || break
  done
  xcrun simctl ui "$UDID" appearance dark
  sleep 2
  shot "$1_d9"
  turn top
  shot "$1_d0"
  xcrun simctl ui "$UDID" appearance light
}
if [ -n "${TABS:-}" ]; then
  data=$(xcrun simctl get_app_container "$UDID" vn.nguyendp911.viepnplus data)
  for tab in $TABS; do
    rm -f "$RUNNER_TEMP/app.txt"
    SIMCTL_CHILD_PREVIEW_TAB=$tab xcrun simctl launch --terminate-running-process --stdout="$RUNNER_TEMP/app.txt" --stderr="$RUNNER_TEMP/app.txt" "$UDID" vn.nguyendp911.viepnplus
    touch "$RUNNER_TEMP/app.txt"
    sleep 22
    # Pages with a 3D scene need longer on a slow machine.
    case $tab in 85|9[0-5]|11[0-9]|12[0-9]) sleep 25;; esac
    if [ "$tab" = 99 ]; then wait_keepsake; fi
    # Pages that draw for longer keep this file until they are done.
    for attempt in {1..240}; do [ -e "$data/Documents/ProofBusy" ] || break; sleep 1; done
    if [ -s "$data/Documents/TetFilm.txt" ]; then cat "$data/Documents/TetFilm.txt"; echo; rm "$data/Documents/TetFilm.txt"; fi
    if [ "$tab" = 144 ]; then cat "$data/Documents/StoryReport.txt"; echo; grep -q Xong "$data/Documents/StoryReport.txt"; fi
    xcrun simctl io "$UDID" screenshot "Screens/$tab.png"
    sips -Z 1000 -s format jpeg -s formatOptions 72 "Screens/$tab.png" --out "$RUNNER_TEMP/frame.jpg" >/dev/null
    echo "SHOT$tab"
    base64 -i "$RUNNER_TEMP/frame.jpg" -b 16000
    echo ENDSHOT
    if [ -n "${ALBUM:-}" ]; then album "$tab"; fi
    fallen "$tab"
    # A page may leave more pictures, such as the sheets of a printed book.
    for extra in "$data"/Documents/Proof-*.jpg; do
      [ -s "$extra" ] || continue
      name=$(basename "$extra" .jpg)
      cp "$extra" "Screens/$name.jpg"
      echo "SHOT-$name"
      base64 -i "$extra" -b 16000
      echo ENDSHOT
      rm "$extra"
    done
  done
  if [ -n "${broken:-}" ]; then echo "Pages that closed the app:$broken"; exit 1; fi
  exit 0
fi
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
echo "Old studio designs, stickers and botanical asset checks passed"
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
base64 -i "$RUNNER_TEMP/album.jpg" -b 16000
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
base64 -i "$RUNNER_TEMP/steps.jpg" -b 16000
echo ENDSHOT

# The camera page on its drawn table, a film made there, and the four pages of the welcome.
for tab in 90 91 92 93 94 95; do
  SIMCTL_CHILD_PREVIEW_TAB=$tab xcrun simctl launch --terminate-running-process "$UDID" vn.nguyendp911.viepnplus
  if [ "$tab" = 91 ]; then
    for attempt in {1..120}; do
      if [ -s "$data/Documents/LifeError" ]; then cat "$data/Documents/LifeError"; exit 1; fi
      if [ -s "$data/Documents/LifeReady" ]; then break; fi
      sleep 1
    done
    test -s "$data/Documents/LifeReady"
    cat "$data/Documents/LifeReady"; echo " · pets on the table: picture, film and music passed"
    sleep 3
  else sleep 14; fi
  xcrun simctl io "$UDID" screenshot "Screens/$tab.png"
  sips -Z 900 -s format jpeg -s formatOptions 72 "Screens/$tab.png" --out "$RUNNER_TEMP/frame.jpg" >/dev/null
  echo "SHOT$tab"
  base64 -i "$RUNNER_TEMP/frame.jpg" -b 16000
  echo ENDSHOT
done

# Stories: a recording cut off in the middle is saved, joined with others and written as one file.
SIMCTL_CHILD_PREVIEW_TAB=144 xcrun simctl launch --terminate-running-process "$UDID" vn.nguyendp911.viepnplus
for attempt in {1..150}; do
  if [ -s "$data/Documents/StoryReport.txt" ]; then break; fi
  sleep 1
done
cat "$data/Documents/StoryReport.txt"; echo
grep -q Xong "$data/Documents/StoryReport.txt"

for tab in 170 171 172 173 174 175 176 177 110 112 113 114 115 116 117 118 119 120 121 123 125 126 140 141 142 143 130 131 132 133 134 135 136 137 138 82 83 85 99 96 97 98 100 101 47 48 80 81 77 40 41 42 43 44 45 29 30 31 32 26 27 25 23 24 20 19 18 0 1 2 3 4 5 6 7 8 9; do
  SIMCTL_CHILD_PREVIEW_TAB=$tab xcrun simctl launch --terminate-running-process "$UDID" vn.nguyendp911.viepnplus
  if [ "$tab" = 43 ]; then
    for attempt in {1..150}; do
      if [ -s "$data/Documents/FilmError" ]; then cat "$data/Documents/FilmError"; exit 1; fi
      if [ -s "$data/Documents/FilmOK" ]; then break; fi
      sleep 1
    done
    test -s "$data/Documents/FilmOK"
    cp "$data/Documents/ViePN-Movie.mp4" Screens/ViePN-Movie.mp4
    echo "Vie3: MP4 720x1280 including photo and movie, music track, duration and frame decode passed"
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
      base64 -i "$RUNNER_TEMP/shoot.jpg" -b 16000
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
      base64 -i "$RUNNER_TEMP/paw.jpg" -b 16000
      echo ENDSHOT
      touch "$data/Documents/PawNext$n"
    done
    echo 'Pet care: iOS loaded three Live Photo pairs and captured three automatic pet clock samples'
    continue
  fi
  if [ "$tab" = 99 ]; then
    wait_keepsake
    for extra in "$data"/Documents/Proof-*.jpg; do cp "$extra" Screens/; done
    continue
  fi
  if [ "$tab" = 136 ]; then
    for attempt in {1..90}; do [ -s "$data/Documents/TetFilm.txt" ] && break; sleep 1; done
    cat "$data/Documents/TetFilm.txt"; echo
    grep -q "^Hộp qua Inbox" "$data/Documents/TetFilm.txt"
    rm "$data/Documents/TetFilm.txt" "$data"/Documents/Proof-Hop-*.jpg
    continue
  fi
  if [ "$tab" = 5 ]; then sleep 48; elif [ "$tab" = 85 ]; then sleep 44; elif [ "$tab" -ge 110 ] && [ "$tab" -lt 127 ]; then sleep 40; elif [ "$tab" -ge 47 ]; then sleep 12; elif [ "$tab" = 0 ] || [ "$tab" = 25 ] || [ "$tab" = 1 ] || [ "$tab" = 8 ] || [ "$tab" = 23 ] || [ "$tab" = 24 ]; then sleep 14; elif [ "$tab" = 9 ]; then
    for attempt in {1..80}; do
      if [ -s "$data/Documents/Widget-10.png" ]; then break; fi
      sleep 1
    done
    test -s "$data/Documents/Widget-10.png"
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
  if [ "$tab" -lt 40 ] && [ "$tab" != 29 ] && [ "$tab" != 19 ]; then continue; fi
  sips -Z 810 -s format jpeg -s formatOptions 70 "Screens/$tab.png" --out "$RUNNER_TEMP/frame.jpg" >/dev/null
  echo "SHOT$tab"
  base64 -i "$RUNNER_TEMP/frame.jpg" -b 16000
  echo ENDSHOT
done

data=$(xcrun simctl get_app_container "$UDID" vn.nguyendp911.viepnplus data)
mkdir -p Wallpapers
for i in 0 1 2 3 4 5 6 7 8 9 10 11 12; do
  cp "$data/Documents/Wallpaper-$i.png" "Wallpapers/$i.png"
  sips -g pixelWidth -g pixelHeight "Wallpapers/$i.png"
  case "$i" in 2|3|4|5|11|12) ;; *) continue ;; esac
  sips -Z 1300 -s format jpeg -s formatOptions 82 "Wallpapers/$i.png" --out "$RUNNER_TEMP/wall.jpg" >/dev/null
  echo "SHOT$((150+i))"
  base64 -i "$RUNNER_TEMP/wall.jpg" -b 16000
  echo ENDSHOT
done
for i in 0 1 2 3 4 5 6 7 8 9 10; do
  cp "$data/Documents/Widget-$i.png" "Screens/Widget-$i.png"
  case "$i" in 0|1|2|3|4|7|10) ;; *) continue ;; esac
  sips -Z 1200 -s format jpeg -s formatOptions 84 "Screens/Widget-$i.png" --out "$RUNNER_TEMP/poster.jpg" >/dev/null
  echo "SHOT$((230+i))"
  base64 -i "$RUNNER_TEMP/poster.jpg" -b 16000
  echo ENDSHOT
done
