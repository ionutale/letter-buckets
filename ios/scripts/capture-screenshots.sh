#!/usr/bin/env bash
#
# Capture the 1.0 App Store screenshot matrix:
#   {en-US,it} × {6.9-inch, 6.5-inch, 13-inch} × five screens = 30 PNGs
# into ios/AppStore/screenshots/.
#
# The RO/DE/RU sets are parked: their PNGs stay in the repo untouched and no
# test overwrites them until those languages ship.
#
# Requires the iOS 18.5 simulators named below. The capture launch path hides
# the status bar and home indicator, so the PNGs contain only the app UI and
# no system chrome.
#
#   ./scripts/capture-screenshots.sh
#
# ScreenshotTests skips itself on any other phone size, so a normal test run is
# unaffected. This script is the reproducible way to refresh the store set.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
IOS_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
RUN_OS="${SCREENSHOT_OS:-18-5}"
SIX_NINE_NAME="${SCREENSHOT_69_NAME:-iPhone 16 Pro Max}"
SIX_FIVE_NAME="${SCREENSHOT_65_NAME:-iPhone 11 Pro Max}"
IPAD_NAME="${SCREENSHOT_IPAD_NAME:-iPad Pro 13-inch (M4)}"

find_simulator() {
    local name="$1"
    xcrun simctl list devices available -j | /usr/bin/python3 -c '
import json, sys
name, runtime = sys.argv[1], sys.argv[2]
data = json.load(sys.stdin)
for key, devices in data["devices"].items():
    if f"iOS-{runtime}" not in key:
        continue
    for device in devices:
        if device.get("name") == name and device.get("isAvailable"):
            print(device["udid"])
            raise SystemExit(0)
raise SystemExit(1)
' "$name" "$RUN_OS"
}

SIX_NINE="$(find_simulator "$SIX_NINE_NAME")" \
    || { echo "error: no $SIX_NINE_NAME on iOS ${RUN_OS//-/ }" >&2; exit 1; }
SIX_FIVE="$(find_simulator "$SIX_FIVE_NAME")" \
    || { echo "error: no $SIX_FIVE_NAME on iOS ${RUN_OS//-/ }" >&2; exit 1; }
IPAD="$(find_simulator "$IPAD_NAME")" \
    || { echo "error: no $IPAD_NAME on iOS ${RUN_OS//-/ }" >&2; exit 1; }

for simulator in "$SIX_NINE" "$SIX_FIVE" "$IPAD"; do
    xcrun simctl boot "$simulator" >/dev/null 2>&1 || true
    # The simulator can hold an older runner from this or another worktree.
    # Remove it so the capture always runs the current test bundle.
    xcrun simctl uninstall "$simulator" com.aiu-media.LetterBucketsUITests.xctrunner \
        >/dev/null 2>&1 || true
    xcrun simctl uninstall "$simulator" com.aiu-media.letterbuckets.ios \
        >/dev/null 2>&1 || true
    xcrun simctl status_bar "$simulator" clear >/dev/null 2>&1 || true
done

cd "$IOS_DIR"
for simulator in "$SIX_NINE" "$SIX_FIVE" "$IPAD"; do
    echo "Capturing on ${simulator}..."
    xcodebuild test \
        -project LetterBuckets.xcodeproj \
        -scheme LetterBuckets \
        -destination "platform=iOS Simulator,id=$simulator" \
        -only-testing:LetterBucketsUITests/ScreenshotTests
done

echo "Captured $(find AppStore/screenshots/en-US AppStore/screenshots/it -name '*.png' | wc -l | tr -d ' ') PNGs."
