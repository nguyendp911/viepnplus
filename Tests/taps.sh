#!/bin/bash
set -euo pipefail
UDID=$(xcrun simctl list devices available -j | python3 -c 'import sys,json; print(next(d["udid"] for k,ds in reversed(list(json.load(sys.stdin)["devices"].items())) if ".iOS-" in k for d in ds if d["name"].startswith("iPhone")))')
xcrun simctl boot "$UDID"
xcrun simctl bootstatus "$UDID" -b
echo "Testing the four Today actions"
xcodebuild test -scheme TodayTaps -configuration Debug -sdk iphonesimulator -destination "id=$UDID" -destination-timeout 240 -derivedDataPath simbuild -parallel-testing-enabled NO $(for t in ${ONLY:-}; do echo "-only-testing:TodayUITests/TodayButtons/$t"; done) CODE_SIGNING_ALLOWED=YES CODE_SIGN_IDENTITY=- | grep -E "Test Case|Test Suite|error:|failed|passed|TEST" 
