#!/bin/bash
set -euo pipefail
python3 Tests/generate.py
swiftc -O Shared/Day.swift Tests/main.swift -o /tmp/viepn-tests
/tmp/viepn-tests
sips -z 1024 1024 Icon.png --out App/Assets.xcassets/AppIcon.appiconset/Icon.png
xcodegen generate
xcodebuild -quiet -project ViePNPlus.xcodeproj -scheme ViePNPlus -configuration Release -destination 'generic/platform=iOS' -derivedDataPath build CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO build
mkdir -p Payload
ditto build/Build/Products/Release-iphoneos/ViePNPlus.app Payload/ViePNPlus.app
test -x Payload/ViePNPlus.app/ViePNPlus
test -x Payload/ViePNPlus.app/PlugIns/LichViet.appex/LichViet
test -s Payload/ViePNPlus.app/Viet.json
test -s Payload/ViePNPlus.app/PlugIns/LichViet.appex/Viet.json
zip -qry ViePNPlus.ipa Payload
zip -qry ViePNPlus-Core.ipa Payload -x 'Payload/ViePNPlus.app/PlugIns/*'
unzip -tq ViePNPlus.ipa
unzip -tq ViePNPlus-Core.ipa
