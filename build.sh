#!/bin/bash
set -euo pipefail
python3 Tests/generate.py
swiftc -O Shared/Day.swift Shared/DeskModel.swift Shared/AtelierModel.swift Shared/Planning.swift Shared/PlanBoard.swift Shared/LunarDay.swift Shared/LockLogic.swift Shared/CraftLogic.swift App/PremiumLogic.swift App/KinGraph.swift App/TreeCare.swift App/KoreanPhrases.swift App/PawMotion.swift Shared/PetModel.swift App/OfferingLogic.swift App/BackupPack.swift App/FilmMusic.swift App/TetLogic.swift App/TetShow.swift App/LockMotion.swift App/LivePair.swift Shared/LockFilm.swift App/PrintKit.swift App/BookPlan.swift App/TreePlan.swift App/AlarmPlan.swift App/HomeLogic.swift App/StoryLogic.swift App/CapsuleLogic.swift App/FeastLogic.swift App/ClanLogic.swift App/GrowLogic.swift Tests/main.swift -o /tmp/viepn-tests
/tmp/viepn-tests
sips -z 1024 1024 Icon.png --out App/Assets.xcassets/AppIcon.appiconset/Icon.png
swift Tests/Artwork.swift
swiftc -O -parse-as-library App/PawMotion.swift App/LivePair.swift Tests/PetRender.swift -o /tmp/viepn-portraits
/tmp/viepn-portraits
python3 -m venv "$RUNNER_TEMP/paw-build"
"$RUNNER_TEMP/paw-build/bin/python" -m pip install --disable-pip-version-check --quiet 'fonttools==4.61.1'
"$RUNNER_TEMP/paw-build/bin/python" Tests/PawClock.py
"$RUNNER_TEMP/paw-build/bin/python" Tests/LockFilm.py Shared
for art in TetNight WidgetVista; do
  sips -Z 1050 "Shared/Art.xcassets/$art.imageset/vista.png" >/dev/null
done
xcodegen generate
if [ "${1:-}" = prepare ]; then exit 0; fi
xcodebuild -quiet -project ViePNPlus.xcodeproj -scheme ViePNPlus -configuration Release -destination 'generic/platform=iOS' -derivedDataPath build CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO build
mkdir -p Payload
ditto build/Build/Products/Release-iphoneos/ViePNPlus.app Payload/ViePNPlus.app
test -x Payload/ViePNPlus.app/ViePNPlus
test -x Payload/ViePNPlus.app/PlugIns/LichViet.appex/LichViet
test -s Payload/ViePNPlus.app/Viet.json
test -s Payload/ViePNPlus.app/PlugIns/LichViet.appex/Viet.json
test -s Payload/ViePNPlus.app/Assets.car
for file in Cat.vpet Corgi.vpet Rabbit.vpet Props.vpet Cat.jpg Corgi.jpg Rabbit.jpg Studio.hdr House.vhus House.jpg HouseWood.jpg HouseClay.jpg; do
  test -s "Payload/ViePNPlus.app/$file"
done
test -s Payload/ViePNPlus.app/PlugIns/LichViet.appex/Assets.car
for file in App/Sounds/*.wav; do test -s "Payload/ViePNPlus.app/$(basename "$file")"; done
zip -qry ViePNPlus.ipa Payload
zip -qry ViePNPlus-Core.ipa Payload -x 'Payload/ViePNPlus.app/PlugIns/*'
unzip -tq ViePNPlus.ipa
unzip -tq ViePNPlus-Core.ipa

python3 - <<'PY'
import zipfile, plistlib
for file in ['ViePNPlus.ipa','ViePNPlus-Core.ipa']:
 with zipfile.ZipFile(file) as z:
  root='Payload/ViePNPlus.app/'
  info=plistlib.loads(z.read(root+'Info.plist'))
  assert info['CFBundleIdentifier']=='vn.nguyendp911.viepnplus'
  for k in range(3):
   for ext in ['jpg','mov']:
    assert z.getinfo(root+'PawWake'+str(k)+'.'+ext).file_size>10000
  for i in range(3):
   assert z.getinfo(root+'ViePaw'+str(i)+'.ttf').file_size>1000
  films=[s for s in z.namelist() if s.startswith(root+'VieLock') and s.endswith('.ttf')]
  assert len(films)==10
  has_widget=any(s.endswith('.appex/Info.plist') for s in z.namelist())
  assert has_widget==(file=='ViePNPlus.ipa')
  if has_widget:
   for f in films:
    assert z.getinfo(f.replace(root,root+'PlugIns/LichViet.appex/')).file_size==z.getinfo(f).file_size
   for i in range(3):
    assert z.getinfo(root+'PlugIns/LichViet.appex/ViePaw'+str(i)+'.ttf').file_size>1000
   ext=plistlib.loads(z.read(root+'PlugIns/LichViet.appex/Info.plist'))
   assert ext['NSExtension']['NSExtensionPointIdentifier']=='com.apple.widgetkit-extension'
   assert ext['CFBundleIdentifier'].startswith(info['CFBundleIdentifier']+'.')
  print(file,'validated, widget:',has_widget)
PY
